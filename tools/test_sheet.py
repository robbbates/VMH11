#!/usr/bin/env python3
"""Test the spreadsheet, ROM bank 27, against a second spreadsheet, tools/ref_sheet.py.

    python3 tools/test_sheet.py [PART ...] [--keys N] [--seed N] [--show]

The ROM runs on the fast model (tools/sheet_bench.c), with a serial line that takes its real time.

    system      the half of the program that comes from the card: with it, without it, and with another day's
    keys        random keys by the thousand, and after each few of them: is every cell the same, its value too, and do two
                terminals show what the second spreadsheet says they should?
    menus       every line of every menu
    undo        many steps back, and forward again
    sums        every sign and every function, with numbers of all sizes, against Python's decimal
    functions   FUNCTION.TXT as it is shipped, against Python
    files       files as Google writes them. Saved and opened again: is it the same? Names, the list, no card, too big
    full        999 rows of four words, and what one can do with them
    times       how long after Enter a sheet with 100 formulas is right, and one with 999
    samples     the three sheets that go on the card, and what docs/sheet.md says to do with them. --show prints their screens
    reset       RESET at any moment, and junk in RAM
    likes       * and ? in what COUNTIF looks for
    google      103 questions that Google Sheets has answered: does the ROM say the same?
All of it takes about a minute, for the parts run side by side.
"""
import argparse
import copy
import csv
import ctypes
import math
import multiprocessing
import os
import random
import re
import subprocess
import sys
from decimal import Decimal as D

import harness_vmh11 as harness
import places
import ref_sheet as ref
import test_editor as editor

ROOT = harness.ROOT
CLOCK = 7372800
HEAD = 0xFF00
KEYS = dict(editor.SEQUENCES, copy=[b'\x03'], cut=[b'\x18'], paste=[b'\x16'], undo=[b'\x1a'], redo=[b'\x19'], mark=[b'\x0b'], esc=[b'\x1b'], tab=[b'\t'],
            row_in=[b'/i', b'/I'], row_out=[b'/d', b'/D'], col_in=[b'/+'], col_out=[b'/-'], sort=[b'/s'], sortz=[b'/Z'], heading=[b'/h'])
KEYS.pop('other', None)
KEYS['home'], KEYS['end'] = [b'\x1b[1~', b'\x1b[H', b'\x1bOH'], [b'\x1b[4~', b'\x1b[F', b'\x1bOF']
KEYS['enter'] = [b'\r', b'\r\n']
ASKS = {'find': b'\x06', 'goto': b'\x07', 'only': b'/o'}
LOOKS = {0: ref.PLAIN, 0x20: ref.PCT, 0x40: ref.MONEY, 0x80: ref.DATE, 0xA0: ref.BOOL}


def send(k, rng=random):
    if isinstance(k, tuple):
        return ASKS[k[0]] + k[1].encode('latin-1') + b'\r'
    return k.encode('latin-1') if len(k) == 1 else rng.choice(KEYS[k])


def library():
    harness.build()
    so = os.path.join(ROOT, 'build', 'sheet_bench.so')
    sources = [os.path.join(harness.HERE, f) for f in ('sheet_bench.c', 'edit_bench.c', 'model.c')]
    if not os.path.exists(so) or os.path.getmtime(so) < max(os.path.getmtime(f) for f in sources + [harness.MODEL]):
        subprocess.run(['cc', '-O2', '-shared', '-fPIC', '-o', f'{so}.{os.getpid()}', sources[0]], check=True)
        os.replace(f'{so}.{os.getpid()}', so)
    lib = editor.typed_library(ctypes.CDLL(so))
    lib.sb_wait.argtypes = [ctypes.c_ulonglong]
    lib.sb_until.argtypes = [ctypes.c_uint, ctypes.c_ulonglong]
    lib.sb_wait.restype = lib.sb_until.restype = ctypes.c_longlong
    return lib


def system_file():
    return open(os.path.join(places.folder('sheet'), 'files', 'SHEET.SYS'), 'rb').read()


class Machine(editor.Machine):
    """The ROM, a card, and two terminals."""
    lib = None

    def __init__(self, files, there=True, seed=1, most=100_000_000):
        if not Machine.lib:
            Machine.lib = library()
        self.lib, self.s = Machine.lib, harness.symbols('sheet')
        s = self.s
        assert s['SYSEND'] <= s['SCR'] - 0x480, f'SHEET.SYS goes up to ${s["SYSEND"]:04X}: that leaves too little for FUNCTION.TXT below the page of the screen'
        self.lib.eb_start(places.rom('sheet.bin').encode(), harness.watched('sheet')['MODEL_WATCH'].encode(), seed, s['NEXT'], s['NEXT'], s['POLL'])
        self.lib.sb_start(s['IPL'], s['WAITK'], s['DRAWN'])
        self.ram = ctypes.cast(self.lib.eb_ram(), ctypes.POINTER(ctypes.c_uint8 * 65536)).contents
        self.minds(-1)
        self.card(files, there)
        self.terminals = [editor.Terminal(True), editor.Terminal(False)]
        self.power(most)

    def power(self, most=100_000_000):
        self.lib.eb_reset()
        for t in self.terminals:
            t.held, t.dark = b'', False
        if self.lib.sb_until(self.s['PSTART'], most) < 0:   # (nobody types while power comes on)
            return self.show()                              # there is no SHEET.SYS on the card, and it says so
        self.lib.sb_awake()
        self.wait()

    def card(self, files=None, there=True, system=True):
        """What editor.Machine does, and SHEET.SYS is on every card, behind the others."""
        if isinstance(files, dict) and system:
            files = files | {b'SHEET.SYS': system_file() if system is True else system}
        super().card(files, there)

    def files(self):
        """The card, without SHEET.SYS."""
        c = super().files()
        assert c.read(b'SHEET.SYS') == system_file(), 'SHEET.SYS is not what it was'
        c.delete(b'SHEET.SYS', 'TXT')
        return c

    def wait(self, most=1_000_000_000):
        n = self.lib.sb_wait(most)
        self.sent = self.show()
        assert n >= 0, 'it never came to rest\n' + self.where()
        assert not self.lib.eb_faults(), 'the model found a fault: see above\n' + self.where()
        assert not self.lib.eb_lost(), f'{self.lib.eb_lost()} keys were lost'
        far = self.lib.eb_longest()                         # the UART holds 16 keys, and they come every 640 steps
        assert far < 16 * 640, f'for {far} steps nobody looked for keys, up to {self.label(self.lib.sb_long_ip())}, ${self.lib.eb_longest_at():04X}'
        return n

    def label(self, a):
        """Where a short instruction is: the label before it."""
        n = max(((v, k) for k, v in self.s.items() if self.s['SHORTS'] < v <= min(a, self.s['SHEND'] - 1)), default=(0, '?'))
        return f'{n[1]}+{a - n[0]}'

    def where(self):
        """The last short instructions, for whoever looks for a mistake."""
        return ' '.join(self.label(self.lib.sb_last(39 - i)) for i in range(40)) + '\n' + self.terminals[1].text()

    def cell(self, name):
        return self.ram[0xFE00 + self.s[name]]

    def look(self, b):
        return LOOKS.get(b & 0xE0, f'${b:02X}'), None if b & 15 == 15 else b & 15, bool(b & 0x10)

    def number(self, b):
        """Eight bytes of a number."""
        if not b[0]:
            return D(0)
        n = 0
        for d in b[1:]:
            assert d < 100, f'a digit is {d}: {b}'
            n = n * 100 + d
        x = D(n).scaleb(2 * ((b[0] & 127) - 64 - 6))
        return -x if b[0] & 128 else x

    def cells(self):
        """All that the sheet has: {(row, column): (what was typed, its value)}"""
        ram, out = bytes(self.ram), {}
        for r in range(1, 1000):
            t = self.s['ROWS'] + 2 * r
            p = ram[t] | ram[t + 1] << 8
            last = 0
            while p and ram[p]:
                h, n = ram[p], ram[p + 1]
                body, p, c = ram[p + 2:p + 2 + n], p + 2 + n, h & 31
                assert last < c <= 26, f'column {c} comes behind {last} in row {r}'
                last = c
                if h & 0x40:
                    assert body[-1] == 0
                    out[r, c] = body[10:-1].decode('latin-1'), self.value(body[:10], ram) if h < 128 else None
                elif h & 0x20:
                    v = ref.V('n', self.number(body[1:].ljust(8, b'\0')), self.look(body[0]))
                    out[r, c] = ref.shown(v, 14), v
                else:
                    out[r, c] = body.decode('latin-1'), ref.V('t', body.decode('latin-1'))
        return out

    def value(self, b, ram):
        if b[0] == 0:
            return ref.V('n', self.number(b[2:]), self.look(b[1]))
        if b[0] == 1:
            p = b[2] | b[3] << 8
            return ref.V('t', ram[p:p + b[4]].decode('latin-1'))
        assert b[0] == 2, f'a value is {b}'
        p = self.s['ERRS'] * 256 + b[2]
        return ref.V('e', ram[p:p + 9].split(b'\0')[0].decode())

    def name(self):
        return bytes(self.ram[HEAD + self.s['NAME'] + i] for i in range(13)).split(b'\0')[0].decode('latin-1')

    def compare(self, ed, what=''):
        cells = self.cells()
        same_cells(cells, ed.sheet, what)
        for k, v in ed.sheet.done.items():                  # (of a formula that is wrong in two ways, the screen may name either)
            if v.val == '#ERROR!':
                ed.sheet.done[k] = cells[k][1]
        if ed.typing is None:
            assert (self.word('CURL'), self.cell('CURC')) == (ed.r, ed.c), f'{what}: the cursor is at {self.word("CURL")}, {self.cell("CURC")}, not {ed.r}, {ed.c}'
        assert self.name() == ed.name, what
        widths = [0] + list(self.ram[0x100 + self.s['WID'] + 1:0x100 + self.s['WID'] + 27])
        assert min(widths[1:]) >= 9, f'{what}: {widths}'
        cells, cursor = ed.screen(self.word('TOPL'), self.cell('LEFTC'), widths)
        for t in self.terminals:
            for r in range(24):
                got, want = t.cells[r], cells[r]
                if r == 23:                                 # the message: as much of it as the other one says
                    n = 80 if not ed.message else 1 + len(ed.message)
                    got, want = got[:n], want[:n]
                if got != want:
                    raise AssertionError(f'{what}: {"Picoterm" if t.pico else "the page"} shows in row {r}\n{"".join(got)}\nand not\n{"".join(want)}\n' + self.where())
            assert (t.r, t.c) == cursor, f'{what}: the cursor is shown at {t.r}, {t.c}, not {cursor}'


def same_value(a, b, near=D('2e-13')):
    if a is None or a.kind != b.kind:
        return False
    if a.kind == 'e' and b.val == '#ERROR!':                # (of a formula that is wrong in two ways, either may be named)
        return True
    if a.kind == 'n':
        return abs(a.val - b.val) <= abs(b.val) * near
    return a.val == b.val


def same_cells(got, sheet, what, near=D('2e-13'), looks=True):
    values = sheet.done if sheet.done is not None else sheet.work_out()
    a, b = {k: t for k, (t, _) in got.items()}, sheet.cells
    if a != b:
        k = min(k for k in a.keys() | b.keys() if a.get(k) != b.get(k))
        raise AssertionError(f'{what}: {chr(64 + k[1])}{k[0]} holds {a.get(k)!r}, not {b.get(k)!r}')
    for k, (t, v) in got.items():
        w = values[k]
        if not same_value(v, w, near) or looks and v.kind == 'n' and t.startswith('=') and v.look != w.look:
            raise AssertionError(f'{what}: {chr(64 + k[1])}{k[0]}, {t}, is {v}, not {w}')


def opened(data=None, name='A.CSV', seed=1, functions=None):
    """A machine with a sheet on its screen, and the second spreadsheet with the same."""
    files = {} if functions is None else {b'FUNCTION.TXT': functions.encode()}
    if data is not None:
        files[name.encode()] = data
    m = Machine(files, seed=seed)
    m.type(b'\r')
    return m, ref.Editor(ref.Sheet.load(data or b'', functions or ''), name if data is not None else '', functions or '')


# ---------------------------------------------------------------- the parts
WORDS = ['Rent', 'Food', 'food', 'Car', 'a longer text than a column', 'x', 'Tea, green', 'say "hi"', 'B', 'mira', 'talo', '\xe9t\xe9', '007', '#1']
NUMBERS = ['5', '12', '0', '-3', '1.5', '2.50', '100', '$5', '$1,234.50', '-$2.25', '12%', '7.5%', '1,000', '12/31/2026', '1/5/26', '01/05/2026', 'TRUE', '0.125', '40000']


def a_ref(rng, r=8, c=6):
    return rng.choice(['', '', '', '$']) + rng.choice('ABCDEFGH'[:c]) + rng.choice(['', '', '', '$']) + str(rng.randint(1, r))


def a_block(rng):
    a, b, c, d = sorted([rng.randint(1, 6), rng.randint(1, 6)]) + sorted([rng.randint(1, 5), rng.randint(1, 5)])
    return f'{chr(64 + c)}{a}:{chr(64 + d)}{b}'


def a_formula(rng, deep=0):
    """Something that a person might type, and that comes out the same however it is rounded."""
    x = rng.random()
    if x < .3 or deep > 2:
        return rng.choice([a_ref(rng), a_ref(rng), rng.choice(['1', '2', '10', '.5', '3.25', '12%'])])
    if x < .55:
        return a_formula(rng, deep + 1) + rng.choice('+-*+-') + a_formula(rng, deep + 1)
    if x < .6:
        return a_formula(rng, deep + 1) + '/' + rng.choice(['2', '4', '5', '8', a_ref(rng)])
    if x < .8:
        return rng.choice(['SUM', 'sum', 'COUNT', 'COUNTA', 'MIN', 'MAX', 'AVERAGE']) + '(' + rng.choice([a_block(rng), a_block(rng) + ',' + a_ref(rng), a_ref(rng)]) + ')'
    if x < .85:
        return f'IF({a_formula(rng, 2)}{rng.choice(["<", ">", "=", "<=", ">=", "<>"])}{a_formula(rng, 2)},{a_formula(rng, 2)},"no")'
    if x < .9:
        return f'({a_formula(rng, deep + 1)})'
    return rng.choice(['ROUND({},2)', 'INT({})', '-{}', 'LEN({})', 'IFERROR({},0)', 'UPPER({})', 'LOWER({})', 'TRIM({})', 'SUBSTITUTE({},"o","00")', '{}&"x"', 'ABS({})']).format(a_ref(rng))


def a_content(rng):
    x = rng.random()
    return rng.choice(WORDS) if x < .35 else rng.choice(NUMBERS) if x < .7 else '=' + a_formula(rng)


def some_file(rng):
    rows = []
    for _ in range(rng.choice([1, 4, 8, 30])):
        row = [a_content(rng) if rng.random() < .6 else '' for _ in range(rng.choice([1, 3, 6]))]
        rows.append(','.join('"' + t.replace('"', '""') + '"' if set(t) & set('",\n') else t for t in row))
    return '\r\n'.join(rows).encode('latin-1')


def a_way(rng, ed):
    """To some line of the menus, and Enter. Sometimes only a part of the way."""
    while True:
        at = rng.randrange(len(ref.MENUS))
        line = rng.randrange(len(ref.MENUS[at][1]))
        if ref.MENUS[at][1][line][3] not in ref.ASKS:
            way = ed.menus.way(at, line, rng.random() < .5)
            return way if rng.random() < .7 else way[:rng.randrange(1, len(way))]


def in_menu(rng, ed):
    """A few keys while a menu is open. Not those that would open a file."""
    out, menu = [], copy.deepcopy(ed.menus)
    for _ in range(rng.choice([1, 2, 5])):
        k = rng.choice(['up', 'down', 'down', 'left', 'right', 'enter', 'esc', 'tab', 'del', 'back', 'pgdn', 'top', 'copy', 'undo', 'redraw', 'q', '7', 'e', 'd', 'u', 't', '+', 'h'])
        there = copy.deepcopy(menu)
        does = there.key(k)
        if does in ref.ASKS:
            continue
        out.append(k)
        menu = there
        if not menu.open:
            break
    return out


def keys(args):
    rng = random.Random(args.seed)
    done, run, worst = 0, 0, 0
    while done < args.keys:
        run += 1
        data = some_file(rng)
        m, ed = opened(data, seed=run)
        history = []
        try:
            m.compare(ed, f'run {run}, before any key')
            style = rng.choice(['type', 'block', 'rows', 'all', 'all'])
            for burst in range(60):
                if ed.menus.open:                           # a menu was left open: go on in it, or out of it
                    burst_keys = in_menu(rng, ed) or ['esc']
                elif ed.typing is None and rng.random() < .15:
                    burst_keys = a_way(rng, ed)
                else:
                    burst_keys = [] if ed.typing is None else ['enter']
                for _ in range(rng.choice([1, 1, 1, 2, 4]) if burst_keys in ([], ['enter']) else 0):
                    x = rng.random()
                    if x > .99:                             # longer than the screen is wide. (In the end it is still being typed)
                        burst_keys += (list(rng.choice(['=12' + '+1.25' * 14 + '+5', 'words ' * 12 + 'end'])) + ['back', 'enter', 'up', 'enter', 'home', '1', 'end', 'left', 'left', '2'])[:rng.choice([72, 73, 74, 75, 76, 84, 87, 89])]
                        break
                    elif x < {'type': .5, 'block': .1, 'rows': .1, 'all': .25}[style]:
                        burst_keys += list(a_content(rng).replace('\xe9', 'e')) + [rng.choice(['enter', 'enter', 'tab', 'down', 'right', 'left', 'up', 'esc'])]
                    elif x < .6:
                        burst_keys += rng.choice([['up'], ['down'], ['left'], ['right'], ['home'], ['end'], ['top'], ['bottom'], ['tab'], ['pgdn'], ['pgup'], ['mark'], ['mark'], ['esc', 'esc']])
                    elif x < .8:
                        burst_keys.append(rng.choice(['cut', 'copy', 'copy', 'paste', 'paste', 'paste', 'undo', 'undo', 'redo', 'clear', 'mark', 'del']))
                    elif x < .92:
                        burst_keys.append(rng.choice(['row_in', 'row_out', 'col_in', 'col_out', 'sort', 'sortz', 'heading', 'undo', 'redo']))
                    elif x < .96:
                        burst_keys += ['enter'] + rng.choices(['left', 'right', 'back', 'del', 'home', 'end', '1', '0'], k=3) + ['enter']
                    else:
                        burst_keys.append(rng.choice([('find', rng.choice(['food', '5', 'x', 'zq'])), ('goto', rng.choice(['b3', 'F40', 'A999', 'z1', 'q'])),
                                                      ('only', rng.choice(['food', 'e', '5', ''])), ('only', ''), 'redraw', 'nothing']))
                burst_keys = ['del' if k == 'clear' else k for k in burst_keys]
                does = None                                 # what a menu does at the end of these keys
                if burst_keys[:1] == ['esc'] or ed.menus.open:
                    menu = copy.deepcopy(ed.menus)
                    for k in burst_keys:
                        does = menu.key(k) if menu.open else menu.begin()
                if any(k in ('sort', 'sortz') for k in burst_keys + [does]):     # (where an error goes in a sort is nobody's business)
                    if any(v.kind == 'e' for v in ed.values().values()) or len(burst_keys) > 1 and does is None:
                        continue
                history += burst_keys
                for k in burst_keys:
                    ed.key(k)
                worst = max(worst, m.type(b''.join(send(k, rng) for k in burst_keys)))
                done += len(burst_keys)
                m.compare(ed, f'run {run}, burst {burst}, {burst_keys[-12:]}')
        except AssertionError:
            print(f'seed {args.seed}, run {run}. The file:\n{data!r}\nand the last keys: {history[-60:]}', flush=True)
            raise
    return f'{done} keys in {run} sheets'


def sums(args):
    rng = random.Random(args.seed)

    def a_number():
        digits = rng.choice([1, 2, 3, 5, 8, 12, 13])
        n = rng.randrange(10 ** digits)
        return rng.choice([str(n), f'{n}.{rng.randrange(100):02}' if digits < 11 else str(n), f'0.{n}', f'.{rng.randrange(10 ** 6):06}', '1', '9', '99', '100'])
    lines = []
    for op in '+-*/' * 60:
        lines.append(f'={rng.choice(["", "-"])}{a_number()}{op}{a_number()}')
    for a in ('0', '1', '99', '100', '0.01', '9999999999999', '-1', '-99.99', '5E'):
        for b in ('0', '1', '99.5', '0.0001', '-1'):
            for op in ('+', '-', '*', '/', '=', '<', '>=', '<>', '&') + (() if '.' in b else ('^',)):
                lines.append(f'={a.replace("E", "")}{op}{b}')
    for _ in range(40):
        x, y = rng.choice(['2', '1.05', '10', '0.5', '3', '-2', '99']), rng.choice(['2', '3', '10', '-1', '17', '0'])
        lines.append(f'={x}^{y}')
    for f in ('ROUND({},{})',):
        for x in ('2.5', '-2.5', '1234.5678', '0.005', '99.995', '-0.4', '1.005'):
            for n in ('0', '1', '2', '3', '-1', '-2', '-3'):
                lines.append('=' + f.format(x, n))
    for x in ('2.5', '-2.5', '3', '-3', '0', '0.1', '-0.1', '123456789.99', '-100'):
        lines += [f'=INT({x})', f'=ABS({x})', f'=ROUND({x})']
    lines += '''=LEN("")|=LEN("abc")|=LEN(12.50)|=MID("abcdef",2,3)|=MID("abc",3,9)|=MID("abc",9,1)|=MID("abc",0,1)|=FIND("c","abcabc")|=FIND("c","abcabc",4)
=FIND("z","abc")|=FIND("","abc")|=UPPER("Tea 1z")|=UPPER(5)|="a"&1&TRUE|=1&2|="5"+1|="x"+1|="$5"+1|=""+1|=TRUE+1|=-"3"|=1=1|="a"="A"|="a"<"b"|="b"<"a"|=1<"a"|="ab"<"abc"
=LOWER("Tea @[`{1Z")|=LOWER(5)|=LOWER("")|=TRIM("  a  b c   ")|=TRIM("    ")|=TRIM("ab")|=TRIM("")|=TRIM(" a")|=TRIM("a ")|=TRIM(12)|=SUBSTITUTE("banana","an","XY")|=SUBSTITUTE("banana","a","")|=SUBSTITUTE("banana","a","-",2)
=SUBSTITUTE("banana","a","-",9)|=SUBSTITUTE("banana","","-")|=SUBSTITUTE("","a","-")|=SUBSTITUTE("aaaa","aa","b")|=SUBSTITUTE("aaaa","aa","aaa")|=SUBSTITUTE("Banana","b","-")|=SUBSTITUTE("a","a","b",0)|=SUBSTITUTE(1225,2,"x")|=SUBSTITUTE("1,000",",","")+1
=SUBSTITUTE("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","a","1234567")|=SUBSTITUTE("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","a","123456")|=SUBSTITUTE("abc","abc","")|=SUBSTITUTE("abc","c","dd")|=SUBSTITUTE("abc","b")|=TRIM()|=LOWER(1/0)
=DATE(2026,12,31)|=DATE(2024,2,29)|=DATE(2026,13,1)|=DATE(1900,3,1)|=DATE(2026,1,0)|=YEAR(DATE(2026,12,31))|=MONTH(DATE(2024,2,29))|=DAY(DATE(2024,2,29))|=DATE(2027,1,1)-DATE(2026,1,1)
=DATE(2026,12,31)+1|=YEAR(60)|=YEAR(-1)|=TEXT(1234.5,"$#,##0.00")|=TEXT(0.125,"0.0%")|=TEXT(DATE(2026,1,2),"m/d/yyyy")|=TEXT(5,"0.00")|=TEXT(1234567,"#,##0")|=TEXT(-5.555,"0.00")
=VALUE("12.5%")|=VALUE("1,234")|=VALUE("x")|=VALUE("12/31/2026")|=IF(1,2,3)|=IF(0,2,3)|=IF(0,2)|=IF("x",1,2)|=IF(1/0,1,2)|=IFERROR(1/0,"n")|=IFERROR(5,"n")|=IFERROR(1/0)
=AND(1,1)|=AND(1,0)|=OR(0,0)|=OR(0,1)|=NOT(0)|=AND(TRUE,2>1)|=1/0|=0/5|=0*5|=FOO(1)|=FOO|=SUM(|=)|=1+|=(1|=1)|=SUM(1,2|=2 3|="a|=*2|=MID("a")|=LN(0)|=LN(-1)|=SUM()|=SUM(1,,2)|=1 + 2 * 3|=(1+2)*3|=2^3^2|=-2^2|=10-4-3|=100/10/5|=1+2&3+4|=2*-3|=--3|=5%|=200*10%|=+5
=MAX(1,5,3)|=MIN(4,2,9)|=MAX("a")|=COUNT(1,"a",TRUE)|=COUNTA(1,"a",TRUE)|=AVERAGE(1,2,4)|=AVERAGE("a")|=SUM("5",1)|=1/3*3|=1/7|=2/3|=0.1+0.2|=0.1+0.2=0.3|=1-0.9|=99999999999999+1|=1/99999999999999'''.replace('\n', '|').split('|')
    column = lambda some: b''.join(b'"' + t.replace('"', '""').encode() + b'"\r\n' for t in some)
    for i in range(0, len(lines), 900):
        m, ed = opened(column(lines[i:i + 900]))
        same_cells(m.cells(), ed.sheet, 'sums')
    close = []
    for x in ('0.0001', '0.5', '1', '2', '2.5', '3', '9.99', '10', '100', '12345.678', '0.9', '1.1', '7'):
        close += [f'=LN({x})', f'=SQRT({x})', f'=ATAN({x})', f'=ATAN(-{x})', f'={x}^0.5', f'={x}^-1.5', f'={x}^(1/3)']
    for x in range(1, 100, 4):
        close += [f'=SQRT({x * x})-{x}', f'={x ** 3}^(1/3)-{x}']        # (this has to be 0)
    for x in ('0', '1', '-1', '0.001', '2.3', '2.4', '10', '-20', '50', '100'):
        close += [f'=EXP({x})', f'=SIN({x})', f'=SIN(-{x})', f'=SIN({x}/7)']
    m, ed = opened(column(close))                           # (a row of terms is added up here: 11 digits. A sine has them behind the point)
    for k, (t, v) in m.cells().items():
        w = ed.sheet.done[k]
        assert t == ed.sheet.cells[k] and v.kind == w.kind and (v.kind != 'n' or abs(v.val - w.val) <= max(abs(w.val) * D('1e-11'), D('3e-11') if 'SIN' in t else D('3e-13'))), f'{t} is {v}, not {w}'
    # and those that look at cells
    table = [['5', 'Rent', '$800', '1/5/2026'], ['7', 'food', '$55.50', '2/5/2026'], ['7', 'Car', '$20', '3/5/2026'], ['', 'Food', '$14.50', 'TRUE'], ['12', '', '-$5', 'x']]
    more = '''SUM(A1:A5)|SUM(C1:C5)|AVERAGE(C1:C5)|COUNT(A1:D5)|COUNTA(A1:D5)|MIN(A1:A5)|MAX(C1:C5)|SUM(A1:A5,1,C1)|COUNTIF(A1:A5,7)|COUNTIF(A1:A5,">5")|COUNTIF(B1:B5,"food")|COUNTIF(B1:B5,"<>food")
COUNTIF(A1:A5,"<=7")|COUNTIF(A1:A5,"<>7")|SUMIF(B1:B5,"food",C1:C5)|SUMIF(C1:C5,">20")|SUMIF(A1:A5,">=7",C1:C5)|SUMIF(B1:B5,B4,C1:C5)|VLOOKUP("food",B1:C5,2,FALSE)|VLOOKUP("food",B1:C5,2,0)|VLOOKUP(7,A1:C5,3,0)
VLOOKUP(8,A1:C5,3)|VLOOKUP(8,A1:C5,3,0)|VLOOKUP(5,A1:C5,4,0)|VLOOKUP(1,A1:C5,2)|MATCH(7,A1:A5,0)|MATCH(9,A1:A5)|MATCH("CAR",B1:B5,0)|MATCH("Car",A2:D2,0)|MATCH("x",A5:D5,0)|INDEX(B1:B5,3)|INDEX(A1:D5,2,3)|INDEX(A1:D5,9,1)
INDEX(A1:D5,1,5)|INDEX(B1:C5,MATCH("Car",B1:B5,0),2)|D1+1|D2-D1|YEAR(D1)|C1/C2|C1*2|C1*1.075|C1/3|A4|A4+1|A4&"x"|B1&C1|A4=0|A4=""|D4+1|AND(D4,A1)|D4|Z9|A1:A5|A1:A5+1|SUM(A:A)|SUM(C:C)|COUNTA(A:D)|LEN(C2)|SUM(F1:G1)
IF(B5="","empty","not")|SUM(D1:D5)|MAX(D1:D3)|H60|SUM(H60,1)|B1+1|IFERROR(B1+1,-1)|IFERROR(VLOOKUP("no",B1:C5,2,0),"none")|SUMIF(D1:D3,">2/1/2026",C1:C3)|ROUND(C2/3,2)|INT(C2)|INT(A1/2)
COUNTIF(B1:B5,"f*")|COUNTIF(B1:B5,"*o*")|COUNTIF(B1:B5,"*")|COUNTIF(B1:B5,"?ar")|COUNTIF(B1:B5,"????")|COUNTIF(B1:B5,"<>*o*")|COUNTIF(A1:C5,"*")|COUNTIF(A1:A5,"*")|COUNTIF(A1:A5,"<>*")|SUMIF(B1:B5,"?oo*",C1:C5)|COUNTIF(B1:B5,">f*")
VLOOKUP("r*",B1:C5,2,0)|VLOOKUP("*d",B1:C5,2,0)|MATCH("?a*",B1:B5,0)|MATCH("f*",B1:B5)|VLOOKUP("z*",B1:C5,2,0)|COUNTIF(B1:B5,"~*")|COUNTIF(B1:B5,"f~ood")|COUNTIF(B1:B5,"*?*d")|COUNTIF(B1:B5,"**o**d*")'''.replace('\n', '|').split('|')
    rows = [','.join(r) for r in table] + [''] * 4 + [',,,,,,,"=' + f.replace('"', '""') + '"' for f in more]
    rows[59] += ',"=I60"'                                   # (two that look at each other,
    rows[60] += ',=I60'                                     #   one at itself, and one at that)
    m, ed = opened('\r\n'.join(rows).encode())
    same_cells(m.cells(), ed.sheet, 'looking at cells')
    return f'{len(lines) + len(close) + len(more)} formulas'


# What Google writes: one of each kind. It ends its lines with CR LF, but not the last one, and what it writes is UTF-8
GOOGLE = [
    b'Item,Price,Tax,Date,Paid\r\nTea,"$1,234.50",12.5%,12/31/2026,TRUE\r\n"Milk, fresh",-$5.00,8%,1/1/2027,FALSE\r\n,,,,\r\n"He said ""hi""","$1,229.50",,,',
    b'word,meaning\r\nmira,sea\r\n"two\nlines",x\r\n\xc3\xa9t\xc3\xa9,summer\r\n',
    b'1,2,=A1+B1\n3,4,"=IF(A2>2,""yes, more"",""no"")"\n5,,=SUM(A1:B3)',
    b'1E3,1.5e-3,"1,234,567",0.1,-0.25,.5,007,+5,5-,1/2,12/31/26,13/1/2026,2/30/2026,2/29/2024,$,%,-,"1,23",$-5,($5.00)',
    b'\r\n\r\n,,last',
    b'"",a,"""",",",""""""',
    b'=SUM(,=,==1,\'=1,=A1:B2,=" a, b ",#REF!,=#REF!+1',
]


def menus(args):
    """Every line of every menu, by its letters, by the arrows, and with all of these keys at once."""
    data = b'Rent,5,=B1*2\r\nFood,7,=B2*2\r\nCar,3,=B3*2\r\n'
    asks = {'new': (23, 'This sheet is not saved. Lose it? (Y or N)'), 'open': (23, 'This sheet is not saved. Lose it? (Y or N)'), 'save': (23, 'Saved'), 'save_as': (0, 'Save as:'), 'functions': (23, 'A.CSV        not saved  Esc menu'),
            'find': (0, 'Find:'), 'goto': (0, 'Go to:'), 'only': (0, 'Only rows with:')}
    assert set(asks) == ref.ASKS
    n = 0
    for at, (name, lines) in enumerate(ref.MENUS):
        for line, (letter, words, _, does) in enumerate(lines):
            for how in ('letters', 'arrows', 'all at once'):
                m, ed = opened(data)
                for k in ('down', 'mark', 'down', 'right', 'copy', '9', 'enter', 'up', 'undo'):
                    ed.key(k)
                    m.type(send(k))
                way = ed.menus.way(at, line, how != 'arrows')
                if does in asks:
                    m.type(b''.join(send(k) for k in way))
                    row, want = asks[does]
                    assert m.terminals[0].text().split('\n')[row].strip().startswith(want), f'{words}: {m.terminals[0].text()}'
                    if does == 'new':
                        m.type(b'y')
                        assert not m.cells() and m.name() == '' and 'not saved' not in says(m), m.terminals[0].text()
                elif how == 'all at once':
                    for k in way:
                        ed.key(k)
                    m.type(b''.join(send(k) for k in way))
                    m.compare(ed, f'{name}, {words}, at once')
                else:
                    for k in way + ['esc', 'enter']:        # (and once more: the light line is where it was)
                        ed.key(k)
                        m.type(send(k))
                        m.compare(ed, f'{name}, {words}, by {how}: {k}')
                n += 1
    m, ed = opened(data)                                    # a key that stands beside a line works while the menu is open, and at both ends the light line stays
    for k in ('mark', 'esc', 'up', 'right', 'right', 'down', 'down', 'down', 'down', 'down', 'left', 'left', 'left', 'esc', 'down', 'esc', 'copy', 'esc', 'esc', 'bottom', 'esc', 'esc', 'back', 'tab', 'del', 'top', 'esc', 'end'):
        ed.key(k)
        m.type(send(k))
        m.compare(ed, f'a key in the menu: {k}')
    return f'{n} ways'


def undo(args):
    """More than one step back, and forward again: up to 128 rows of them, and a change that is larger than that."""
    rng = random.Random(args.seed)
    n = 0
    for rows in (6, 40, 200):
        data = '\r\n'.join(f'{rng.randrange(1000)},{rng.choice(WORDS[:4])},=A{r}*2' for r in range(1, rows + 1)).encode()
        m, ed = opened(data)
        for burst in range(12):
            some = []
            for _ in range(rng.choice([1, 3, 40])):
                some += rng.choice([[*'7', 'enter'], [*'x', 'down'], ['pgdn'], ['top'], ['right'], ['home'], ['cut'], ['paste'], ['mark', 'pgdn', 'copy'], ['del'], ['sort'] if len(some) == 0 else ['up'], ['row_in'], ['row_out'],
                                    ['bottom', 'mark', 'top', 'del'], ['undo'], ['redo']])
            some += ['undo'] * rng.choice([0, 1, 5, 60, 150]) + ['redo'] * rng.choice([0, 1, 5, 60, 150])
            for i in range(0, len(some), 20):
                part = some[i:i + 20]
                for k in part:
                    ed.key(k)
                m.type(b''.join(send(k, rng) for k in part))
                n += len(part)
                m.compare(ed, f'{rows} rows, burst {burst}, {part}')
    return f'{n} keys'


def reset(args):
    """RESET at any moment: the sheet is there again, whole, as it was before the last key or after it. And junk, or a sheet with one byte wrong, is not taken for one."""
    rng = random.Random(args.seed)
    kept, older, gone = 0, 0, 0
    text = lambda sheet: dict(sheet.cells)

    def after(m, stop=None):
        """Press RESET, and give what is there then: the cells, or None if it shows the list."""
        m.power()
        if m.terminals[0].text().startswith('VMH11 SHEET.'):
            return None
        assert says(m) == 'This is from before the RESET. It is not saved', m.terminals[0].text()
        return {k: t for k, (t, _) in m.cells().items()}
    for run in range(5):
        data = some_file(rng)
        m, ed = opened(data, seed=args.seed * 100 + run)
        assert after(m) is None, 'a sheet that is saved is offered again'
        for name, value in (('type', ['9', 'enter']), ('row_in', ['row_in']), ('sort', ['sort']), ('col_out', ['col_out']), ('paste', ['mark', 'down', 'copy', 'right', 'paste']), ('undo', ['undo'])):
            for wait in [None] + [rng.randrange(1, 400_000) for _ in range(4)] + [rng.randrange(1, 30_000) for _ in range(3)]:
                m, ed = opened(data, seed=args.seed * 100 + run)
                for k in ['down', '8', 'enter', 'right', '=', 'A', '2', 'tab']:
                    ed.key(k)
                    m.type(send(k))
                before = text(ed.sheet)
                if name == 'sort' and any(v.kind == 'e' for v in ed.values().values()):
                    break                                   # (where an error goes in a sort is nobody's business)
                keys_ = b''.join(send(k) for k in value)
                for k in value:
                    ed.key(k)
                if wait is None:
                    m.type(keys_)
                    m.compare(ed, name)
                else:
                    m.lib.eb_send(keys_, len(keys_))
                    m.lib.eb_steps(wait)
                    m.show()
                got = after(m)
                assert wait is not None or got == text(ed.sheet), f'{name}: {got}, not {text(ed.sheet)}'
                if got is None:
                    gone += 1
                    continue
                assert got in (before, text(ed.sheet)), f'{name}, RESET after {wait} steps: {got}, not {before}, nor {text(ed.sheet)}'
                kept, older = kept + 1, older + (got == before)
                if wait is None:                            # and it goes on from there: every sum is right, and the screen
                    new = ref.Editor(ref.Sheet(text(ed.sheet)), ed.name)
                    new.changed, new.message = True, 'This is from before the RESET'
                    m.compare(new, f'{name}, after a RESET')
                    for k in ['1', 'enter', 'row_in', 'cut', 'paste', 'undo', 'undo']:
                        new.key(k)
                        m.type(send(k))
                        m.compare(new, f'{name}, after a RESET, {k}')
                    m.type(b'\x13')
                    assert m.name() and says(m) == 'Saved', says(m)
    assert gone <= 3, f'{gone} sheets were lost'
    n = 0                                                   # one byte of a row, or of the table, is another one
    m, ed = opened(b'Rent,5,=B1*2\r\nFood,7,=B2*2\r\n')
    m.type(b'x\r')
    ram = bytes(m.ram)
    top, table = m.word('HTL'), m.s['ROWS']
    live = [ram[table + 2 * r] | ram[table + 2 * r + 1] << 8 for r in (1, 2)]
    good = {k: t for k, (t, _) in m.cells().items()}
    for i in range(120):
        ctypes.memmove(m.ram, ram, 0xFE00)
        at = rng.choice([table + 2 + rng.randrange(4), table + rng.randrange(2000), live[0] - 2 + rng.randrange(20), live[1] - 2 + rng.randrange(20), 0xFF00 + rng.randrange(4)])
        m.ram[at] ^= 1 << rng.randrange(8)
        got = after(m)
        assert got is None or got == good or got == {**good, (1, 1): 'Rent'}, f'${at:04X} was changed, and it says {got}'
        n += got is None
    for i in range(40):                                     # junk in all of RAM, but our mark is there
        for a in range(0x3000, 0xFE00):
            m.ram[a] = rng.randrange(256) if i % 2 else 0
        for a, b in zip((0xFF00, 0xFF01, 0xFF02, 0xFF03, 0xFF00 + m.s['MODF']), b'SHT1\x01'):
            m.ram[a] = b
        assert after(m) in (None, {}), i
    return f'{kept} sheets were there again, {older} of them as before the last key, and {gone} were not. {n} of 120 with a byte wrong were not offered'


def says(m):
    return m.terminals[0].text().split('\n')[23].strip()


# cells as long as they may be: 230 letters. Every loop over a cell's letters has to look for keys
LONG = ['x' * 230, '"' * 230, 'a, b' * 57, '=' + '+'.join(['A5'] * 76), '=A5&"' + 'y' * 224 + '"', '=SUM(' + ','.join(['$A$5:$B$6'] * 22) + ')', '=' + '(' * 14 + 'A5' + ')' * 14, '=IF(A5,' + '"q"&' * 53 + '"q",2)']


def files(args):
    rng = random.Random(args.seed)
    more = [some_file(rng) for _ in range(12)]
    quoted = ['"' + t.replace('"', '""') + '"' for t in LONG]
    more += ['\r\n'.join(quoted).encode(), ','.join(quoted[2:]).encode()]
    for data in GOOGLE + more:
        m, ed = opened(data)
        m.compare(ed, f'{data!r}, opened')
        saved = ed.sheet.save()
        before = m.files().files()
        m.type(b'\x13')
        assert says(m) == 'Saved', says(m)
        there = m.files()
        assert len(there.files()) == 1 and there.files() != before, there.files()   # (it was written to another place)
        assert there.read(b'A.CSV') == saved, f'saved is {there.read(b"A.CSV")!r}, not {saved!r}'
        m2, ed2 = opened(saved)                             # and it is the same sheet still
        m2.compare(ed2, f'{saved!r}, opened again')
        assert ed2.sheet.cells == ed.sheet.cells
        m2.type(b'\x13')
        assert m2.files().read(b'A.CSV') == saved
    # a new sheet gets a name when it is saved: eight letters and .CSV
    m, ed = opened()
    m.type(b'5\r=A1*2\r\x13')
    assert m.terminals[0].text().startswith('Save as:'), m.terminals[0].text()[:40]
    m.type(b'new\r')
    assert (says(m), m.name()) == ('Saved', 'NEW.CSV') and m.files().read(b'NEW.CSV') == b'5\r\n=A1*2\r\n'
    m.type(b'7\r\x13')
    assert m.files().read(b'NEW.CSV') == b'5\r\n=A1*2\r\n7\r\n'
    m.type(b'\x01amuchtoolong.name\r')
    assert {f[1] for f in m.files().files()} == {b'NEW.CSV', b'AMUCHTOO.CSV'}, m.files().files()
    m.type(b'8\r\x01new\r')                                # there is one of that name
    assert says(m) == 'There is a file of that name. Write over it? (Y or N)', says(m)
    m.type(b'n')
    assert m.name() == 'AMUCHTOO.CSV' and b'8' not in m.files().read(b'NEW.CSV')
    m.type(b'\x01new.csv\ry')
    assert m.name() == 'NEW.CSV' and m.files().read(b'NEW.CSV') == b'5\r\n=A1*2\r\n7\r\n8\r\n' and len(m.files().files()) == 2
    for keys in (b'\x01\x1b', b'\x01\r'):                   # Esc, and no name at all
        m.type(keys)
        assert len(m.files().files()) == 2 and m.name() == 'NEW.CSV'
    # not saved: Ctrl-O asks first
    m, ed = opened(b'1,2')
    m.type(b'9\r')
    for answer in (b'n', b'\x1b', b'\r'):
        m.type(b'\x0f')
        assert says(m) == 'This sheet is not saved. Lose it? (Y or N)', says(m)
        m.type(answer)
        assert m.cells()[1, 1][0] == '9'
    m.type(b'\x0fy')
    assert m.terminals[0].text().startswith('VMH11 SHEET.')
    m.type(b'\x1b')                                         # out of the list the sheet is as it was
    for k in '9', 'enter':
        ed.key(k)
    m.compare(ed, 'back from the list')
    m.type(b'\x0fy\r')
    m.compare(ref.Editor(ref.Sheet.load(b'1,2'), 'A.CSV'), 'opened again')
    # the list shows the CSV files only, with any number of them
    for n in (0, 1, 20, 21, 22, 23, 60, 254):
        there = {(b'F%03d.CSV' if i % 3 else b'F%03d.TXT') % i: b'%d' % i for i in range(n)}
        names = ['(new sheet)'] + [name.decode() for name in there if name.endswith(b'CSV')]
        m = Machine(there)
        at = 1 if len(names) > 1 else 0
        for _ in range(25):
            rows = [row.rstrip() for row in m.terminals[0].text().split('\n')]
            shown_names = [row.strip() for row in rows[1:23] if row]
            assert set(shown_names) <= set(names) and names[at] in shown_names and len(shown_names) == min(22, len(names)), f'{n}, at {at}: {shown_names}'
            assert all(t.r == 1 + shown_names.index(names[at]) for t in m.terminals), f'{n}, at {at}: {[t.r for t in m.terminals]}'
            k = rng.choice(['up', 'down', 'pgup', 'pgdn', 'down', 'other'])
            at = max(0, min(len(names) - 1, at + {'up': -1, 'down': 1, 'pgup': -20, 'pgdn': 20, 'other': 0}[k]))
            m.type(rng.choice(editor.SEQUENCES['pgup' if k == 'pgup' else k]) if k != 'other' else b'x')
        m.type(b'\r')
        assert m.name() == (names[at] if at else '') and (not at or m.cells() and m.cells()[1, 1][0] == str(int(names[at][1:4]))), m.name()
    # a full folder, no card, one that is not ours, one that will not write
    c = {b'F%03d.CSV' % i: b'%d' % i for i in range(254)}      # (and SHEET.SYS)
    m = Machine(c)
    m.type(b'\r')
    m.type(b'x\r\x13')
    assert says(m) == 'Folder full: 255 files. NOT saved' and {f[1]: m.files().read(f[1]) for f in m.files().files()} == c, says(m)
    for card, there, what in (({}, False, 'No card'), (None, True, 'The card is not formatted')):
        m = Machine({})
        m.card(card, there)
        m.type(b'\x1b')
        m.type(b'\x0f')
        assert says(m) == what and not m.cells(), says(m)
        m.type(b'typed\r')
        m.type(b'\x13a\r')
        assert m.cells()[1, 1][0] == 'typed' and says(m) == what, says(m)
        m.card({})                                          # put one in, and all is well
        m.type(b'\x13a\r')
        assert says(m) == 'Saved' and m.files().read(b'A.CSV') == b'typed\r\n', says(m)
    m, ed = opened(b'abc')
    m.type(b'x\r')
    m.lib.eb_card_wfail(1)
    m.type(b'\x13')
    assert says(m) == 'Card error' and m.cells()[1, 1][0] == 'x' and m.files().read(b'A.CSV') == b'abc', says(m)
    m.type(b' ')
    m.type(b'\x1b')
    assert 'not saved' in says(m), says(m)
    m.lib.eb_card_wfail(0)
    m.type(b'\x13')
    assert m.files().read(b'A.CSV') == b'x\r\n'
    # too big: it is refused, with its size
    for what, data in (('70,000 bytes', b'x' * 69 + b'\n'), ('27 columns', b','.join([b'1'] * 27)), ('1000 rows', b'1\n' * 1000), ('too many texts', b'\n'.join([b','.join([b'some more words'] * 5)] * 800))):
        data = data * 1000 if what == '70,000 bytes' else data
        m = Machine({b'BIG.CSV': data})
        m.type(b'\r')
        assert says(m) == f'Too big for the sheet: {len(data)}' and not m.cells() and m.name() == '', f'{what}: {says(m)}'
        m.type(b'5\r')
        assert m.cells()[1, 1][0] == '5'
    return f'{len(GOOGLE) + len(more)} files, and lists of up to 255'


def system(args):
    """SHEET.SYS is on the card, or it is not, or it is another one."""
    good, n = system_file(), 0
    for what, there, sys_, says_ in (({}, False, True, 'No card'), (None, True, True, 'The card is not formatted'), ({b'A.CSV': b'1'}, True, False, 'There is no SHEET.SYS in the folder TXT of the card'),
                                     ({}, True, bytes([good[0] ^ 1]) + good[1:], 'SHEET.SYS on the card is for another version of this ROM'), ({}, True, good[:1] + bytes([good[1] ^ 128]) + good[2:], 'SHEET.SYS on the card is for another version of this ROM')):
        m = Machine({})
        m.card(what, there, sys_)
        m.terminals = [Plain(), Plain()]
        m.power(60_000_000)
        out = m.terminals[0].out
        assert out.startswith(says_ + '\r\nThe spreadsheet is half in the ROM') and out.endswith('Enter tries again '), out
        m.lib.eb_send(b'xyz\r', 4)                         # still not
        m.lib.eb_steps(60_000_000)
        m.show()
        assert m.terminals[0].out.count(says_) == 2, m.terminals[0].out
        m.card({b'A.CSV': b'7'})                            # and now it is
        m.lib.eb_send(b'\r', 1)
        m.terminals = [editor.Terminal(True), editor.Terminal(False)]
        assert m.lib.sb_until(m.s['PSTART'], 60_000_000) >= 0
        m.lib.eb_out_clear()
        m.lib.sb_awake()
        m.wait()
        m.type(b'\r')
        assert m.cells()[1, 1][0] == '7'
        n += 1
    return f'{n} ways not to have it'


class Plain:
    """What is sent before there is a screen."""
    def __init__(self):
        self.out, self.held, self.dark = '', b'', False

    def feed(self, data):
        self.out += data.decode('latin-1')


def functions(args):
    """FUNCTION.TXT as it is on the card, against Python's own math, and own functions that are wrong."""
    text = open(os.path.join(ROOT, 'banks', 'workshop', 'sheet', 'files', 'FUNCTION.TXT'), newline='').read()
    deg = math.pi / 180
    table = {'MOD(7,3)': 1, 'MOD(-7,3)': 2, 'MOD(7.5,2)': 1.5, 'MOD(1,0)': '#DIV/0!', 'TRUNC(-2.5)': -2, 'TRUNC(2.5)': 2, 'POWER(2,10)': 1024, 'POWER(2,-1)': .5, 'PI()': math.pi,
             'RADIANS(180)': math.pi, 'DEGREES(1)': 1 / deg, 'ASIN(1)': '#DIV/0!', 'LOG(8,2)': 3, 'LOG(1000,10)': 3, 'LOG10(1000)': 3, 'LOG10(2)': math.log10(2), 'LOG10(0)': '#NUM!',
             'LEFT("hello",2)': 'he', 'RIGHT("hello",3)': 'llo', 'RIGHT("ab",5)': 'ab', 'CONCAT("a",1)': 'a1', 'SEARCH("B","abc")': 2, 'SEARCH("z","abc")': '#VALUE!',
             'ISNUMBER(5)': 'TRUE', 'ISNUMBER("5")': 'FALSE', 'WEEKDAY(DATE(2026,12,31))': 5, 'WEEKDAY(DATE(2027,1,3))': 1, 'EOMONTH(DATE(2026,12,31),2)': '2/28/2027',
             'PMT(0,12,1200)': -100, 'PMT(.01,12,1000)': -1000 * .01 / (1 - 1.01 ** -12), 'PV(.01,12,-100)': 100 * (1 - 1.01 ** -12) / .01, 'FV(.01,12,-100,-500)': 100 * (1.01 ** 12 - 1) / .01 + 500 * 1.01 ** 12,
             'DAYNAME(DATE(2026,12,31))': 'Thu', 'CELSIUS(212)': 100, 'mod(7, 3)': 1, 'MOD(7)': '#N/A', 'NOBODY(1)': '#NAME?', 'SQRT(MOD(20,16))*2': 4}
    for x in (0, 1, -1, .5, 2, 100, 30 * deg, 45 * deg, 60 * deg, 90 * deg, 180 * deg):
        t = f'{x:.12f}'
        table |= {f'SIN({t})': math.sin(x), f'COS({t})': math.cos(x), f'EXP({t})': math.exp(x)}
        if abs(math.cos(x)) > .001:
            table[f'TAN({t})'] = math.tan(x)
        if abs(x) < 1:
            table |= {f'ASIN({t})': math.asin(x), f'ACOS({t})': math.acos(x)}
    m = Machine({b'A.CSV': b'\r\n'.join(b'"=' + f.replace('"', '""').encode() + b'"' for f in table), b'FUNCTION.TXT': text.encode()})
    m.type(b'\r')
    got = m.cells()
    for r, (f, want) in enumerate(table.items(), 1):
        v = got[r, 1][1]
        fine = ref.shown(v) == want if isinstance(want, str) else v.kind == 'n' and abs(float(v.val) - want) <= max(3e-11, abs(want) * 1e-11)
        assert fine, f'={f} is {ref.shown(v, 14)}, not {want}'
    for name in re.findall(r'(?m)^(\w+)\(', text):
        assert any(re.search(rf'\b{name}\(', f) for f in table), f'{name} is not tested'
    # some of one's own, and how they can be wrong
    own = 'twice ( x ) = x*2 ; doubles it\n\n   \n; only a remark\nTWICE(X)=X*3\nSAY(T) = "a ; b "&T\nROUND(X,Y)=5\nSELF(X)=SELF(X)+1\nA(X)=B(X)\nB(X)=A(X)\nNOTHING\nBAD(X)=X+\nOUTER(X,Y)=TWICE(Y)+TWICE(X)*TWICE(TWICE(1))\nLAST(X)=X+A1'
    want = {'TWICE(4)': '8', 'SAY("c")': 'a ; b c', 'ROUND(2.25,1)': '2.3', 'SELF(1)': '#ERROR!', 'A(1)': '#ERROR!', 'NOTHING(1)': '#NAME?', 'BAD(1)': '#ERROR!', 'OUTER(1,2)': '12', 'LAST(1)': '9', 'IFERROR(SELF(1),3)': '#ERROR!'}
    for ends in '\n', '\r\n':
        m = Machine({b'A.CSV': b'\n'.join(b'"=' + f.replace('"', '""').encode() + b'"' for f in want), b'FUNCTION.TXT': own.replace('\n', ends).encode()})
        m.type(b'\r')
        for r, (f, w) in enumerate(want.items(), 1):
            assert ref.shown(m.cells()[r, 1][1]) == w, f'={f} is {ref.shown(m.cells()[r, 1][1])}, not {w}'
    m.card({b'FUNCTION.TXT': b'TWICE(X)=X*4'})              # / F reads it again
    m.type(b'/f')
    assert ref.shown(m.cells()[1, 1][1]) == '16' and ref.shown(m.cells()[2, 1][1]) == '#NAME?', m.cells()
    m = Machine({b'A.CSV': b'"=MOD(1,2)"', b'FUNCTION.TXT': b'F(X)=X+1\r\n' * 5000})  # far too many: those that fit are there
    m.type(b'\r')
    m.type(b'=F(1)\r')
    assert ref.shown(m.cells()[1, 1][1]) == '2', m.cells()
    return f'{len(table)} formulas'


def words(rng, rows=999, letters=8):
    """A list of words: an invented one, its meaning, what it is, and a remark. Each about so many letters."""
    one = lambda: ''.join(rng.choice('ptkmnslr') + rng.choice('aeiou') for _ in range(rng.randint(letters // 2 - 1, letters // 2 + 1)))
    return [[one(), one(), rng.choice(['noun', 'verb', 'adjective']) if letters < 8 else one(), one()] for _ in range(rows)]


def full(args):
    """999 rows of four words. Does it fit, how much room is left, and does each key still do what it should?"""
    rng = random.Random(args.seed)
    rows = words(rng)
    data = '\r\n'.join(','.join(r) for r in rows).encode()
    m, ed = opened(data)
    m.compare(ed, 'opened')
    room = m.s['END'] + 1 - m.word('HTL')
    said, seconds = [f'{len(data)} bytes, {room} free'], lambda n: f'{n / CLOCK:.1f} s'
    for what, keys_ in (('a word', ['z', 'u', 'enter']), ('undo', ['undo']), ('sort', ['sort']), ('undo', ['undo']), ('the other way', ['sortz']), ('a row in', ['row_out', 'down', 'row_in']),
                        ('find', [('find', rows[700][1])]), ('only', [('only', 'mira')]), ('all again', [('only', '')]), ('the last row', ['bottom']),
                        ('VLOOKUP', ['top', 'home'] + ['right'] * 4 + list(f'=VLOOKUP("{rows[998][0]}",A:D,2,0)') + ['enter']), ('COUNTIF', list('=COUNTIF(C:C,"*")') + ['enter']), ('a column out', ['col_out'])):
        for k in keys_:
            ed.key(k)
        n = m.type(b''.join(send(k) for k in keys_), 4_000_000_000)
        m.compare(ed, what)
        said.append(f'{what} {seconds(n)}')
    # so many changes that the rows have to be pushed together again and again
    m, ed = opened(data)
    slowest = 0
    for i in range(120):
        at = f'{rng.choice("ABCD")}{rng.randint(1, 999)}'
        keys_ = [('goto', at)] + list(rng.choice(['new', 'another', '12', '=LEN(A1)'])) + ['enter']
        for k in keys_:
            ed.key(k)
        slowest = max(slowest, m.type(b''.join(send(k) for k in keys_)))
        if i % 10 == 9:
            m.compare(ed, f'change {i}')
    said.append(f'120 changes, the slowest {seconds(slowest)}')
    # and until there is no room at all. What was typed last is not taken then, and all else is as it was
    more = 0
    while 'full' not in says(m):
        at = more + 1
        assert at < 999, 'it is never full'
        m.type(b'/gE%d\r' % at + b'some more words\r')
        more += 1
    got = {k: t for k, (t, _) in m.cells().items()}
    want = dict(ed.sheet.cells)
    want |= {(r, 5): 'some more words' for r in range(1, more)}
    assert got == want, f'full after {more}: {sorted(set(got.items()) ^ set(want.items()))[:5]}'
    m.type(b'\x13')
    assert says(m) == 'Saved' and m.files().read(b'A.CSV') == ref.Sheet(want).save()
    said.append(f'full after {more} more')
    return ', '.join(said)


def samples(args):
    """The sheets that go on the card, and what docs/sheet.md says to do with them."""
    folder = os.path.join(places.folder('sheet'), 'files')
    read = lambda name: open(os.path.join(folder, name), 'rb').read()
    said = []
    for name, keys_ in (('BUDGET.CSV', [('goto', 'C3'), *'$512', 'enter']),
                        ('PARTS.CSV', [('goto', 'E7'), *'$2.50', 'enter', ('only', 'socket'), ('only', '')]),
                        ('WORDS.CSV', [('goto', 'B2'), *'orro', 'enter', *'moon', 'enter', ('goto', 'A8'), 'mark', 'bottom', 'sort', ('only', 'verb'), ('only', '')])):
        m, ed = opened(read(name), name, functions=read('FUNCTION.TXT').decode('ascii'))
        m.compare(ed, name)
        if args.show:
            print(m.terminals[0].text())
        bad = {k: ed.shows(*k) for k in ed.sheet.cells if ed.shows(*k).startswith('#')}
        assert not bad and ed.sheet.save() == read(name), f'{name}: {bad}'
        for k in keys_:
            ed.key(k)
            m.type(send(k))
            m.compare(ed, f'{name}, {k}')
        if args.show:
            print(m.terminals[0].text())
        said.append(name)
    return ', '.join(said)


# where it differs from Google Sheets, and may
NOT_AS_GOOGLE = {f'COUNTIF({cell},{what})' for cell, what in [('I4', '"<>2"'), ('I6', '"<>2"'), ('I1', '"<>noun"'), ('H6', '"<>noun"'), ('H7', '"<>noun"'), ('I6', '"<3"'), ('I6', '0'),
                                                              ('I6', '"<=0"'), ('I4', '">2"'), ('I4', '"<>"')]}         # one cell is no block here: #N/A
NOT_AS_GOOGLE |= {'COUNTIF(H1:H7,"<>")', 'COUNTIF(H1:H7,"=")',      # a formula that gives "" is as good as an empty cell here
                  'VALUE("TRUE")', 'TRUE=1',
                  # typed: 2/30/2026 is 3/2 here. $-5, (5.00), 1/2, 00.5, 1e3, 007 and 5-Jan-2026 stay texts
                  *(f'ISNUMBER(K{n})' for n in (3, 4, 5, 6, 8, 10, 11, 14))}


def likes(args):
    """* and ? in what COUNTIF looks for, against Python's own: short texts of few letters, so that much of it fits, and nearly fits."""
    rng = random.Random(args.seed)
    n = 0
    for run in range(6):
        some = lambda letters, most: ''.join(rng.choice(letters) for _ in range(rng.randint(1, most)))
        texts = [some('abAB', 9) if rng.random() < .8 else some('ab*?~', 7) for _ in range(60)] + ['ab' * 100 + 'a', 'a' * 229]
        whats = [some('ab**?', 7) if rng.random() < .7 else some('ab*?~~', 6) for _ in range(60)] + ['*a*b*a*a*a', '*ab*ab*ab*b', '*' * 30 + 'b', 'a' * 200 + '*?']
        rows = [f'{t},"=COUNTIF(A$1:A$62,""{sign}{w}"")"' for t, w, sign in zip(texts + [''] * 9, whats, [rng.choice(['', '', '=', '<>']) for _ in whats])]
        m, ed = opened('\r\n'.join(rows).encode())
        same_cells(m.cells(), ed.sheet, 'likes')
        n += len(whats)
    return f'{n} times 62 texts'


def google(args):
    """Does the ROM say what Google Sheets said? Robb asked it on 31 December 2026: tools/google_answers.csv has its answers in column A, and the questions in B and C."""
    with open(os.path.join(harness.HERE, 'google_answers.csv'), 'rb') as f:
        m = Machine({b'A.CSV': f.read(), b'FUNCTION.TXT': open(os.path.join(places.folder('sheet'), 'files', 'FUNCTION.TXT'), 'rb').read()})
    m.type(b'\r')
    cells, rows = m.cells(), list(csv.reader(open(os.path.join(harness.HERE, 'google_answers.csv'))))
    for i, row in enumerate(rows):
        v = cells[i + 1, 3][1]
        ours = v.val if v.kind in 'te' else ref.shown(v, 14)
        try:
            same = abs(float(ours) - float(row[0])) <= 1e-10 * max(1, abs(float(row[0])))
        except ValueError:
            same = ours == row[0]
        assert same != (row[1] in NOT_AS_GOOGLE), f'={row[1]} is {ours}, and Google Sheets says {row[0]}'
    return f'{len(rows)} answers of Google Sheets, and {len(NOT_AS_GOOGLE)} are known to differ'


def times(args):
    """After Enter, how long until all of the screen is right? A price list: every row has a formula, and there is a sum below."""
    said = []
    for n in (10, 100, 998):
        for kind, formula in (('a row', '=A{0}*B{0}'), ('a chain', '=C{1}+A{0}')):
            lines = ['1.25,3,' + formula.format(r, r - 1) for r in range(2, n + 1)]
            m, ed = opened('\r\n'.join(['1,1,1'] + lines + [f',,=SUM(C1:C{n})']).encode())
            m.compare(ed, f'{n} formulas')
            for k in '2', '7', 'enter':
                ed.key(k)
            m.type(b'27')
            steps = m.type(b'\r')
            m.compare(ed, f'{n} formulas, changed')
            said.append(f'{n} {kind}: {steps / CLOCK:.2f} s')
    return ', '.join(said)


PARTS = dict(system=system, keys=keys, menus=menus, undo=undo, sums=sums, functions=functions, files=files, full=full, times=times, samples=samples, google=google, reset=reset, likes=likes)


def run_part(job):
    name, args = job
    try:
        return name, True, PARTS[name.split('-')[0]](args)
    except Exception as e:                                  # (the others go on)
        import traceback
        return name, False, traceback.format_exc() if not isinstance(e, AssertionError) else str(e)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('part', nargs='*')
    p.add_argument('--keys', type=int, default=1500)
    p.add_argument('--seed', type=int, default=1)
    p.add_argument('--show', action='store_true', help="samples: print each sheet's screen")
    args = p.parse_args()
    library()
    harness.watched('sheet')                                # (made once, before several want it)
    jobs = []
    for name in args.part or PARTS:
        for n in range(3 if name == 'keys' else 1):
            one = argparse.Namespace(**vars(args))
            one.seed += 100 * n
            jobs.append((f'{name}-{n}' if name == 'keys' else name, one))
    good = True
    with multiprocessing.Pool(min(len(jobs), os.cpu_count() or 1)) as pool:
        for name, fine, said in pool.imap_unordered(run_part, jobs):
            print(f'{name}: {said}' if fine else f'{name}: WRONG\n{said}', flush=True)
            good &= fine
    sys.exit(not good)


if __name__ == '__main__':
    main()
