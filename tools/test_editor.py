#!/usr/bin/env python3
"""Test the editor, ROM bank 26, against a second editor and two terminals that are written here.

    python3 tools/test_editor.py [PART ...] [--keys N] [--seed N]

The ROM runs on the fast model (tools/edit_bench.c), with a serial line that takes its real time. What it is
held against shares no code and no method with it: Reference keeps the text in one piece, and works the whole
screen out from the start each time.

    keys        random keys by the hundred thousand, and after each few of them: is the text the same, and the
                cursor's line, and does each terminal show what drawing it all afresh would give?
    edges       an empty file, no line end at the end, lines of 79 to 1,000 characters, tabs, LF alone, bytes
                from $80 up, a full buffer
    paste       50K pasted at the line's full speed, and typing while a file is saved and opened
    files       open, save, save under another name, the list with 0 to 255 files, no card, a full card, a file
                that is too big
    pull        the card is pulled out at every stage of a save: the old file or the new one is there, whole
    reset       RESET at any moment: the text comes back, and junk does not
    others      what is saved here loads in B8Script, BASIC and Lisp, and what they save opens here
    times       how long a key takes, and a jump
"""
import argparse
import ctypes
import functools
import os
import random
import subprocess
import sys
import tempfile

import card as cards
import harness_vmh11 as harness
import places

ROOT = harness.ROOT
WIDE, ROWS = 79, 23
CLOCK = 7372800
BUFFER = 4096
ROOM = 50175                            # a letter can be typed while the text is shorter than this. (An Enter is two: so 50,176)


# ---------------------------------------------------------------- the second editor
@functools.lru_cache(200000)
def lay(line, ended):
    """Lay out one line of text, given with its line end: a list of rows, each (first, cells, goes on), where a cell is
    (which byte, what is shown). ended: the line has an end; else it is the text's last."""
    body = line[:-1] if ended else line
    if ended and body.endswith(b'\r'):
        body = body[:-1]
    rows, cells, first, i = [], [], 0, 0
    while i < len(body):
        if len(cells) == WIDE:                              # no place for this one
            blank = max((k for k in range(1, WIDE) if cells[k][1] == ' '), default=WIDE - 1)
            rest = cells[blank + 1:]
            rows.append((first, cells[:blank + 1], True))
            first = rest[0][0] if rest else i
            cells = rest
            continue
        c = body[i]
        if c == 9:
            to = min(WIDE, len(cells) // 8 * 8 + 8)
            cells = cells + [(i, ' ')] * (to - len(cells))
        else:
            cells = cells + [(i, shown(c))]
        i += 1
    rows.append((first, cells, False))
    return rows


def shown(c):
    if c < 32:
        return '~' + chr(c + 64)                            # (~: dark on light)
    if 127 <= c < 160:
        return '~?'
    return chr(c)


class Reference:
    def __init__(self, text=b'', name=b''):
        self.new(text, name)
        self.clip, self.chain, self.needle = b'', False, b''
        self.message = None

    def new(self, text, name):
        self.text, self.name, self.at = text, name, 0
        self.saved = True
        self.goal = None
        self.change = None                                  # [where, put in, taken out]
        self.fresh = True

    # ---- what the text looks like
    def lines(self):
        """[(where it starts, the line with its end)]"""
        out, at = [], 0
        for line in self.text.split(b'\n'):
            out.append((at, line + b'\n'))
            at += len(line) + 1
        out[-1] = (out[-1][0], out[-1][1][:-1])
        return out

    def rows(self):
        """[(first byte, cells, goes on, where the row's end is for the cursor)]"""
        out = []
        lines = self.lines()
        for n, (at, line) in enumerate(lines):
            ended = n < len(lines) - 1
            end = at + len(line) - (0 if not ended else 2 if line.endswith(b'\r\n') else 1)
            for first, cells, more in lay(line, ended):
                out.append((at + first, [(at + i, c) for i, c in cells], more, end))
        return out

    def where(self, rows, at=None):
        """The row and column of a place."""
        at = self.at if at is None else at
        r = max(i for i, row in enumerate(rows) if row[0] <= at)
        return r, sum(1 for i, _ in rows[r][1] if i < at)

    def place(self, rows, r, goal):
        first, cells, more, end = rows[r]
        col = min(goal, len(cells) - 1 if more else len(cells))
        return cells[col][0] if col < len(cells) else end

    def line_no(self):
        return self.text.count(b'\n', 0, self.at) + 1

    def start(self):
        return self.text.rfind(b'\n', 0, self.at) + 1

    def end(self):
        e = self.text.find(b'\n', self.at)
        return len(self.text) if e < 0 else e

    def pair(self):
        """Where the bracket is that belongs to the one at the cursor, or None."""
        t = self.text
        opens, shuts = b'([{', b')]}'
        for at, kinds in ((self.at, opens + shuts), (self.at - 1, shuts)):
            if not (0 <= at < len(t) and t[at] in kinds):
                continue
            up = t[at] in opens
            me = t[at]
            other = (shuts if up else opens)[(opens if up else shuts).index(me)]
            deep, i = 0, at
            while 0 <= i < len(t):
                deep += (t[i] == me) - (t[i] == other)
                if deep == 0:
                    return i
                if deep == 256:
                    return None
                i += 1 if up else -1
            return None
        return None

    # ---- changes
    def record(self):
        c = self.change
        if self.fresh or c is None or c[0] + len(c[1]) != self.at or len(c[1]) + len(c[2]) >= BUFFER:
            self.change = [self.at, b'', b'']
        self.fresh = False
        return self.change

    def put(self, b):
        self.record()[1] += b
        self.text = self.text[:self.at] + b + self.text[self.at:]
        self.at += len(b)
        self.saved = False

    def full(self, more=0):
        if len(self.text) + more > ROOM - 1:
            self.message = 'The text is full'
            return True
        return False

    def take_before(self):
        c = self.record()
        b = self.text[self.at - 1:self.at]
        if c[1]:
            c[1] = c[1][:-1]
        else:
            c[0] -= 1
            c[2] = b + c[2]
        self.text = self.text[:self.at - 1] + self.text[self.at:]
        self.at -= 1
        self.saved = False

    def take_after(self):
        self.record()[2] += self.text[self.at:self.at + 1]
        self.text = self.text[:self.at] + self.text[self.at + 1:]
        self.saved = False

    def snap(self):
        if self.at and self.text[self.at - 1:self.at + 1] == b'\r\n':
            self.at -= 1

    def line_end(self):
        """Does a line end here have a CR?"""
        s = self.start()
        if s:
            return self.text[s - 2:s - 1] == b'\r' if s > 1 else False
        e = self.text.find(b'\n', self.at)
        if e < 0:
            return True
        return e > self.at and self.text[e - 1:e] == b'\r'

    # ---- the keys. self.top is the ROM's own first row: which rows are shown is its choice, within limits
    def key(self, k, top=None):
        """k is a letter as an int, or a key's name."""
        if k == 'nothing':
            return
        self.message = None
        chain, self.chain = self.chain, False
        goal, self.goal = self.goal, None
        if isinstance(k, int):
            if not self.full():
                self.put(bytes([k]))
            return
        if k == 'enter':
            if not self.full():
                self.fresh = True
                for b in (b'\r\n' if self.line_end() else b'\n'):
                    self.put(bytes([b]))
                self.fresh = True
        elif k in ('back', 'left'):
            n = 0 if not self.at else 2 if self.text[max(0, self.at - 2):self.at] == b'\r\n' else 1
            if k == 'left':
                self.at -= n
            elif n:
                for _ in range(n):
                    self.take_before()
                self.snap()
        elif k in ('del', 'right'):
            n = 0 if self.at == len(self.text) else 2 if self.text[self.at:self.at + 2] == b'\r\n' else 1
            if k == 'right':
                self.at += n
            elif n:
                for _ in range(n):
                    self.take_after()
                self.snap()
        elif k in ('up', 'down', 'pgup', 'pgdn'):
            rows = self.rows()
            r, c = self.where(rows)
            self.goal = c if goal is None else goal
            r += {'up': -1, 'down': 1, 'pgup': -22, 'pgdn': 22}[k]
            if 0 <= r < len(rows) or k in ('pgup', 'pgdn'):
                self.at = self.place(rows, max(0, min(len(rows) - 1, r)), self.goal)
        elif k == 'home':
            self.at = self.start()
        elif k == 'end':
            e = self.end()
            self.at = e - 1 if e < len(self.text) and e > self.at and self.text[e - 1:e] == b'\r' else e
        elif k == 'top':
            self.at = 0
        elif k == 'bottom':
            self.at = len(self.text)
        elif k in ('cut', 'copy'):
            if k == 'copy' and chain and self.at == len(self.text):
                self.chain = True
                return
            self.at = self.start()
            e = min(self.end() + 1, len(self.text))
            line = self.text[self.at:e]
            if not line:
                self.chain = chain
                return
            if len(line) + (len(self.clip) if chain else 0) > BUFFER - 2:
                self.message = 'Too much: it holds 4096 letters'
                return
            self.clip = (self.clip if chain else b'') + line
            if not line.endswith(b'\n'):
                self.clip += b'\r\n' if self.line_end() else b'\n'
            self.chain = True
            if k == 'copy':
                self.at = e
            else:
                for _ in line:
                    self.take_after()
        elif k == 'paste':
            if not self.clip:
                self.message = 'Nothing cut or copied yet'
            elif not self.full(len(self.clip)):
                self.at = self.start()
                self.fresh = True
                self.put(self.clip)
                self.fresh = True
        elif k == 'undo':
            c = self.change
            if c is None or not (c[1] or c[2]):
                self.message = 'Nothing to take back'
                return
            assert self.text[c[0]:c[0] + len(c[1])] == c[1]
            self.text = self.text[:c[0]] + c[2] + self.text[c[0] + len(c[1]):]
            self.change = [c[0], c[2], c[1]]
            self.at = c[0] + len(c[2])
            self.fresh = True
            self.saved = False
            self.snap()
        elif isinstance(k, tuple) and k[0] == 'find':
            self.needle = k[1]
            hay, n = self.text.upper(), k[1].upper()        # (bytes.upper changes a to z only)
            at = hay.find(n, self.at + 1)
            if at < 0:
                at = hay.find(n)
                self.message = 'Found, from the top again' if 0 <= at < self.at else 'This is the only one'
            if at < 0:
                self.message = 'Not found'
            else:
                self.at = at
        elif k not in ('redraw', 'other'):
            raise ValueError(k)

    # ---- the screen, afresh
    def screen(self, first):
        """24 rows of 80 cells, the first one being the row that starts at the byte first, and the cursor's place."""
        rows = self.rows()
        starts = [r[0] for r in rows]
        top = max(i for i, s in enumerate(starts) if s == first) if first in starts else -1
        assert top >= 0, f'the first row is at {first}, and no row starts there'
        r, c = self.where(rows)
        assert top <= r < top + ROWS, f'the cursor is in row {r}, and rows {top} to {top + ROWS - 1} are shown'
        pair = self.pair()
        out, pair_seen = [], False
        for row in rows[top:top + ROWS]:
            cells = []
            for i, ch in row[1]:
                if i == pair:
                    ch, pair_seen = '~' + ch, True
                cells.append(ch)
            cells += [' '] * (80 - len(cells))
            if row[2]:
                cells[79] = '~\\'
            out.append(cells)
        while len(out) < ROWS:
            out.append([' '] * 80)
        line = [' '] * 79
        def put(at, s):
            line[at:at + len(s)] = list(s)[:79 - at]
        put(1, ''.join('?' if 127 <= b < 160 else chr(b + 64) if b < 32 else chr(b) for b in self.name) or '(no name)')
        put(14, 'saved' if self.saved else 'not saved')
        put(25, f'Line {self.line_no() & 65535}')
        put(36, f'Col {self.at - self.start() + 1}')
        if self.message:
            put(46, self.message)
        elif pair is not None and not pair_seen:
            put(46, f'Its {chr(self.text[pair])} is in line {self.text.count(10, 0, pair) + 1}')
        else:
            put(46, '^S save ^O open ^F find ^Z undo')
        assert len(line) == 79, line
        out.append(['~' + ch for ch in line] + [' '])
        return out, (r - top, c)


# ---------------------------------------------------------------- the two terminals
class Terminal:
    """What the editor sends, and no more: anything else is an error. pico: Robb's, Picoterm, which has 30 rows and goes to the next
    row as soon as the last column is written. Else the page's: 24 rows, and it waits there."""
    def __init__(self, pico):
        self.pico, self.high = pico, 30 if pico else 24
        self.cells = [['junk'] * 80 for _ in range(self.high)]
        self.r = self.c = 0
        self.dark = False
        self.held = b''

    def feed(self, data):
        data, self.held = self.held + data, b''
        i = 0
        while i < len(data):
            b = data[i]
            if b == 27:
                j = i + 2
                while j < len(data) and not 64 <= data[j] < 127:
                    j += 1
                if j >= len(data):
                    self.held = data[i:]
                    return
                assert data[i + 1] == 91, data[i:i + 10]
                self.code(data[i + 2:j].decode(), chr(data[j]))
                i = j + 1
                continue
            assert 32 <= b < 127 or b >= 160, f'${b:02X} was sent'
            if self.c == 80:                                # (the page's: it waited)
                self.c = 0
                self.down()
            self.cells[self.r][self.c] = ('~' if self.dark else '') + chr(b)
            self.c += 1
            if self.c == 80 and self.pico:
                self.c = 0
                self.down()
            i += 1

    def down(self):
        if self.r == self.high - 1:
            self.cells = self.cells[1:] + [[' '] * 80]
        else:
            self.r += 1

    def code(self, args, what):
        n = [int(x) if x else 0 for x in args.split(';')]
        if what == 'H':
            assert len(n) == 2 and 1 <= n[0] <= 24 and 1 <= n[1] <= 80, n
            self.r, self.c = n[0] - 1, n[1] - 1
        elif what == 'K':
            assert args == '' and not self.dark
            c = min(self.c, 79)
            self.cells[self.r][c:] = [' '] * (80 - c)
        elif what == 'J':
            assert args == '2' and not self.dark
            self.cells = [[' '] * 80 for _ in range(self.high)]
            if self.pico:
                self.r = self.c = 0
        elif what == 'L':
            assert args == '' and not self.dark
            self.cells = (self.cells[:self.r] + [[' '] * 80] + self.cells[self.r:])[:self.high]
        elif what == 'M':
            assert args == '' and not self.dark
            self.cells = self.cells[:self.r] + self.cells[self.r + 1:] + [[' '] * 80]
        elif what == 'm':
            assert args in ('0', '7'), args
            self.dark = args == '7'
        else:
            raise AssertionError(f'ESC [ {args} {what} was sent')

    def text(self):
        return '\n'.join(''.join(c[-1] for c in row).rstrip() for row in self.cells[:24])


# ---------------------------------------------------------------- the machine
SEQUENCES = {'up': [b'\x1b[A', b'\x1bOA'], 'down': [b'\x1b[B', b'\x1bOB'], 'right': [b'\x1b[C', b'\x1bOC'], 'left': [b'\x1b[D', b'\x1bOD'],
             'home': [b'\x1b[1~', b'\x1b[H', b'\x1b[7~', b'\x1bOH'], 'end': [b'\x1b[4~', b'\x1b[F', b'\x1b[8~', b'\x1bOF'],
             'pgup': [b'\x1b[5~'], 'pgdn': [b'\x1b[6~'], 'del': [b'\x1b[3~'], 'back': [b'\x08', b'\x7f'], 'enter': [b'\r', b'\r\n', b'\n'],
             'cut': [b'\x18'], 'copy': [b'\x03'], 'paste': [b'\x16'], 'undo': [b'\x1a'], 'top': [b'\x14'], 'bottom': [b'\x02'],
             'redraw': [b'\x0c'], 'nothing': [b'\x1b[2~', b'\x1b[15~', b'\x1b[1;5P', b'\0'], 'other': [b'\x11', b'\x0b', b'\x0e']}


def send(k, rng=random):
    """The bytes a terminal sends for a key."""
    if isinstance(k, int):
        return bytes([k])
    if isinstance(k, tuple):
        return b'\x06' + k[1] + b'\r'
    return rng.choice(SEQUENCES[k])


class Machine:
    lib = None

    def __init__(self, seed=1, files=None, there=True):
        if not Machine.lib:
            Machine.lib = library()
        self.lib, self.s = Machine.lib, harness.symbols('edit')
        self.lib.eb_start(places.rom('edit.bin').encode(), harness.watched('edit')['MODEL_WATCH'].encode(), seed, self.s['IDLE'], self.s['IDLE2'], self.s['POLL'])
        self.ram = ctypes.cast(self.lib.eb_ram(), ctypes.POINTER(ctypes.c_uint8 * 65536)).contents
        self.minds(-1)
        self.card(files, there)
        self.terminals = [Terminal(True), Terminal(False)]
        self.lib.eb_reset()
        self.wait()

    def minds(self, n):
        self.lib.eb_minds(n)

    def card(self, files=None, there=True):
        """files: a dict of names and bytes, or a Card, or None for a card that is not formatted."""
        c = files
        if isinstance(files, dict):
            c = cards.Card()
            c.format()
            for name, data in files.items():
                c.write(name, data, 'TXT')              # (the folder that the editor starts in)
        self.put(c, there)

    def put(self, c, there=True):
        """This card goes in, or one with nothing on it."""
        with tempfile.NamedTemporaryFile(suffix='.img') as f:
            (c or cards.Card()).save(f.name)
            self.lib.eb_card(f.name.encode(), there)

    def files(self):
        c = cards.Card()
        one = (ctypes.c_uint8 * 512)()
        for folder, first in cards.FOLDERS.items():
            for n in range(16):
                if self.lib.eb_card_sector((first << 16) + n, one):
                    c.sectors[(first << 16) + n] = bytearray(one)
            for n, _, length in c.files(folder):
                for i in range((first << 16) + n * 256, (first << 16) + n * 256 + length // 512 + 1):
                    if self.lib.eb_card_sector(i, one):
                        c.sectors[i] = bytearray(one)
        return c

    def reset(self):
        self.lib.eb_reset()
        self.show()
        for t in self.terminals:
            t.held, t.dark = b'', False

    def type_other(self, data):
        """Keys for another ROM, which is in the machine for a while. What it says is not looked at."""
        self.lib.eb_send(data, len(data))
        self.lib.eb_steps(30_000_000)
        self.lib.eb_out_clear()

    def show(self):
        n = self.lib.eb_out_len()
        data = ctypes.string_at(self.lib.eb_out(), n) if n else b''
        self.lib.eb_out_clear()
        for t in self.terminals:
            t.feed(data)
        return data

    def wait(self, most=200_000_000):
        n = self.lib.eb_wait(most)
        self.sent = self.show()
        assert n >= 0, 'it never came to rest'
        assert not self.lib.eb_faults(), 'the model found a fault: see above'
        far = self.lib.eb_longest()                         # the UART holds 16 keys, and they come every 640 steps
        assert far < 16 * 640, f'for {far} steps nobody looked for keys, up to ${self.lib.eb_longest_at():04X}'
        return n

    def type(self, data, most=200_000_000):
        self.lib.eb_send(bytes(data), len(data))
        return self.wait(most)

    def word(self, name):
        a = 0xFE00 + self.s[name]
        return self.ram[a] | self.ram[a + 1] << 8

    def text(self):
        gs, ge = self.word('GSL'), self.word('GEL')
        r = bytes(self.ram)
        return r[self.s['BUF']:gs] + r[ge:self.s['END']]

    def at(self):
        return self.word('GSL') - self.s['BUF']

    def offset(self, address):
        """An address in the text, as how many bytes are before it."""
        gs, ge = self.word('GSL'), self.word('GEL')
        assert self.s['BUF'] <= address <= gs or ge <= address <= self.s['END'], f'${address:04X} is not in the text'
        return address - self.s['BUF'] - (ge - gs if address >= ge else 0)

    def name(self):
        return bytes(self.ram[0xFF00 + self.s['NAME'] + i] for i in range(13)).split(b'\0')[0]

    def compare(self, ref, what=''):
        """The text, the cursor, and both screens."""
        text = self.text()
        if text != ref.text:
            n = next((i for i, (a, b) in enumerate(zip(text, ref.text)) if a != b), min(len(text), len(ref.text)))
            raise AssertionError(f'{what}: the text is different from byte {n} on: {text[max(0, n - 20):n + 20]!r}, not {ref.text[max(0, n - 20):n + 20]!r}')
        assert self.at() == ref.at, f'{what}: the cursor is at {self.at()}, not {ref.at}'
        assert self.name() == ref.name, f'{what}: the name is {self.name()}'
        cells, cursor = ref.screen(self.offset(self.word('TOPL')))
        for t in self.terminals:
            for r in range(24):
                if t.cells[r] != cells[r]:
                    raise AssertionError(f'{what}: {"Picoterm" if t.pico else "the page"} shows in row {r}\n{t.cells[r]}\nand not\n{cells[r]}')
            assert (t.r, t.c) == cursor, f'{what}: the cursor is shown at {t.r}, {t.c}, not {cursor}'
        assert not self.lib.eb_lost(), f'{what}: {self.lib.eb_lost()} keys were lost'


def library():
    harness.build()
    so, source = os.path.join(ROOT, 'build', 'edit_bench.so'), os.path.join(harness.HERE, 'edit_bench.c')
    if not os.path.exists(so) or os.path.getmtime(so) < max(os.path.getmtime(f) for f in (source, os.path.join(harness.HERE, 'model.c'), harness.MODEL)):
        subprocess.run(['cc', '-O2', '-shared', '-fPIC', '-o', f'{so}.{os.getpid()}', source], check=True)
        os.replace(f'{so}.{os.getpid()}', so)               # (several of these tests may run at once)
    return typed_library(ctypes.CDLL(so))


def typed_library(lib):
    """Tell ctypes what the functions of tools/edit_bench.c take and give. (tools/sheet_bench.c has them too)"""
    lib.eb_start.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_int, ctypes.c_uint, ctypes.c_uint, ctypes.c_uint]
    lib.eb_send.argtypes = [ctypes.c_char_p, ctypes.c_size_t]
    lib.eb_wait.argtypes = [ctypes.c_ulonglong]
    lib.eb_until.argtypes = [ctypes.c_uint, ctypes.c_ulonglong]
    lib.eb_steps.argtypes = [ctypes.c_ulonglong]
    lib.eb_card.argtypes = [ctypes.c_char_p, ctypes.c_int]
    lib.eb_minds.argtypes = lib.eb_card_pull.argtypes = [ctypes.c_long]
    lib.eb_card_sector.argtypes = lib.eb_card_set.argtypes = [ctypes.c_long, ctypes.c_void_p]
    lib.eb_wait.restype = lib.eb_until.restype = ctypes.c_longlong
    lib.eb_now.restype = lib.eb_longest.restype = ctypes.c_ulonglong
    lib.eb_ram.restype = lib.eb_out.restype = ctypes.c_void_p
    for f in ('eb_out_len', 'eb_lost', 'eb_faults', 'eb_card_clocks', 'eb_card_writes'):
        getattr(lib, f).restype = ctypes.c_long
    return lib


def opened(text=None, name=b'A.TXT', seed=1):
    """A machine with a text on its screen, and the reference with the same."""
    if text is None:
        m = Machine(seed, {})
        m.type(b'\r')                                       # "(new text)"
        return m, Reference()
    m = Machine(seed, {name: text})
    m.type(b'\r')
    return m, Reference(text, name)


# ---------------------------------------------------------------- the parts
def some_text(rng, n, end=b'\r\n'):
    """A text with something of everything in it."""
    words = [b'LET', b'A', b'=', b'(B+C)', b'print', b'[1,2]', b'{', b'}', b'a longer word', b'\t', b'x' * 30, b'((', b'))', b'\xe9t\xe9', b'', b'  ', b'\x01', b'\x85']
    out = b''
    while len(out) < n:
        line = b' '.join(rng.choice(words) for _ in range(rng.choice([0, 1, 3, 5, 8, 12, 30, 60])))
        out += line + end
    out = out[:n]
    return out[:-1] if out.endswith(b'\r') else out


MOVES = ['up', 'down', 'left', 'right', 'home', 'end', 'pgup', 'pgdn', 'top', 'bottom']


def keys(args):
    rng = random.Random(args.seed)
    done, worst = 0, 0
    run = 0
    while done < args.keys:
        run += 1
        n = rng.choice([None, 0, 1, 100, 500, 2000, 3000])
        text = None if n is None else some_text(rng, n, rng.choice([b'\r\n', b'\r\n', b'\n']))
        m, ref = opened(text, seed=run)
        m.compare(ref, f'run {run}, before any key')
        style = rng.choice(['type', 'move', 'cut', 'all', 'all'])
        history, last = [], b'\r'
        for burst in range(120):
            burst_keys = []
            for _ in range(1 if args.single else rng.choice([1, 1, 1, 2, 5, 20])):
                x = rng.random()
                if style == 'type' and x < .7 or style != 'type' and x < .3:
                    k = rng.choice(b'abcdefgh ABC     ()[]{}((()))xxyz.,;"\t\xe9\x80\xa0~')
                elif style == 'move' and x < .9 or x < .6:
                    k = rng.choice(MOVES)
                elif style == 'cut' and x < .9 or x < .72:
                    k = rng.choice(['cut', 'cut', 'copy', 'paste', 'undo', 'undo'])
                elif x < .95:
                    k = rng.choice(['enter', 'back', 'back', 'back', 'del', 'del', 'undo'])
                else:
                    k = rng.choice(['redraw', 'nothing', 'other', ('find', rng.choice([b'a', b'let', b'x', b'b+c', b'\xe9', b'zq', b'  ']))])
                if len(ref.text) > 6000 and k == 'paste':
                    k = 'undo'
                burst_keys.append(k)
            data = b''
            for k in burst_keys:
                d = send(k, rng)
                if d[:1] == b'\n' and last == b'\r':             # (a LF there would not be an Enter)
                    d = b'\r'
                last = d[-1:]
                data += d
                ref.key(k)
            if len(data) > 200:
                m.minds(4)
            history = (history + burst_keys)[-60:]
            try:
                m.type(data)
                m.compare(ref, f'run {run}, burst {burst}')
            except AssertionError:
                print(f'--seed {args.seed}: run {run}, style {style}, the last keys: {history}')
                raise
            done += len(burst_keys)
    return f'{done:,} random keys, in {run} texts'


def edges(args):
    long = b'the quick brown fox jumps over (the) lazy dog and [so] on ' * 30
    texts = {
        'empty': b'', 'one letter': b'x', 'one LF': b'\n', 'one CR LF': b'\r\n', 'a CR and no LF': b'abc\r', 'only a CR': b'\r',
        'CR CR LF': b'a\r\r\nb\r\r\n', 'LF CR': b'a\n\rb\n\r', 'no line end at the end': b'one\r\ntwo', 'empty lines': b'\r\n' * 60,
        'LF alone': b'one\ntwo\n\nthree\n' * 20, 'both kinds': b'one\r\ntwo\nthree\r\nfour', 'tabs': b'\tone\t\ttwo\n1234567\t8\n12345678\t9\n\t\t\t\t\t\t\t\t\t\t\tx\n' * 4,
        'a tab at the edge': b'x' * 77 + b'\ty\n' + b'x' * 78 + b'\ty\n' + b'x' * 79 + b'\ty\n' + b'x' * 72 + b' \ty z\n',
        'bytes from $80 up': bytes(range(128, 256)) * 3 + b'\n' + bytes(range(128, 256)), 'control characters': bytes(range(32)) * 5 + b'\x7f',
        'all bytes': bytes(range(256)) * 8, 'spaces': b' ' * 500 + b'\n' + b' ' * 79 + b'\n' + b' ' * 80, 'a space first': b' ' + b'x' * 200,
        'brackets': b'((([[[{{{\r\n' * 30 + b'}}}]]])))\r\n' * 30, '300 deep': b'(' * 300 + b')' * 300}
    for n in (77, 78, 79, 80, 81, 157, 158, 159, 160, 237, 1000):
        texts[f'{n} letters'] = b'x' * n
        texts[f'{n} letters and an end'] = b'x' * n + b'\r\n' + b'y' * n + b'\r\nz'
        texts[f'{n} letters of words'] = long[:n] + b'\n' + long[:n]
    for what, text in texts.items():
        m, ref = opened(text)
        m.compare(ref, what)
        size = len(ref.rows())
        for go, back, n in (('down', 'up', size + 1), ('pgdn', 'pgup', size // 22 + 2), ('right', 'left', min(len(text), 170) + 1)):
            for k in [go] * n + [back] * n + [go] * 3 + ['bottom'] + [back] * (n // 2) + ['top']:
                ref.key(k)
                m.type(send(k))
                m.compare(ref, f'{what}, {k}')
        for k in [97, 'end', 98, 'bottom', 99, 'enter', 'up', 'end', 'left', 'enter', 'undo', 'undo', 'home', 'del', 'del', 'back', 'cut', 'cut', 'paste', 'paste', 'undo', 'bottom', 'copy', 'cut', 'paste']:
            ref.key(k)
            m.type(send(k))
            m.compare(ref, f'{what}, and then {k}')
    # a line that is typed until it is far too long for the screen, and taken away again
    m, ref = opened()
    for b in long[:400]:
        ref.key(b)
        m.type(bytes([b]))
        m.compare(ref, 'a long line, typed')
    for k in ['back'] * 402 + ['undo'] * 4:
        ref.key(k)
        m.type(send(k))
        m.compare(ref, 'a long line, rubbed out')
    # a full buffer
    full = (b'x' * 60 + b'\r\n') * 900
    for size in (ROOM - 1, ROOM, ROOM + 1):
        m, ref = opened(full[:size - 1] + b'!')
        m.compare(ref, f'{size} bytes')
        for k in [97, 'enter', 97, 'back', 98, 'enter', 'down', 'copy', 'paste', 'bottom', 97, 'del', 'back', 'back', 'enter', 98, 'top', 'cut', 'cut', 'paste', 'paste', 'undo', 'undo', ('find', b'!')]:
            ref.key(k)
            m.type(send(k))
            m.compare(ref, f'{size} bytes, {k}')
    # the most that can be cut: 4,094 bytes, and one more; and a change that is bigger than what is kept of it
    for n in (4092, 4093, 4094):
        m, ref = opened(b'a' * n + b'\r\nb\r\n' + b'c' * n + b'\n' + b'd' * n)
        for k in ['cut', 'undo', 'undo', 'undo', 'cut', 'cut', 'paste', 'down', 'cut', 'bottom', 'cut', 'copy', 'copy', 'copy', 'paste']:
            ref.key(k)
            m.type(send(k))
            m.compare(ref, f'a line of {n}, {k}')
    m, ref = opened()
    m.minds(4)
    text = long[:58] * 90
    for b in text:
        ref.key(b)
    m.type(text)
    m.compare(ref, '5,220 letters in one line')
    for k in ['undo', 'undo', 'undo', 'top', 'undo']:
        ref.key(k)
        m.type(send(k))
        m.compare(ref, f'5,220 letters in one line, {k}')
    return f'{len(texts)} texts, and the buffer full'


def paste(args):
    program = b''.join(b'%d PRINT "line %d"; (A+B)*[C]\r' % (i, i) for i in range(1600))[:ROOM - 1700]
    letter = b''.join(b'This is a letter, with lines as people write them, of all lengths up to a few hundred characters.' [:7 + i * 37 % 91] * (1 + i % 4) + b'\r' for i in range(400))
    says = []
    for what, text, before in (('a program', program, b''), ('a letter', letter[:ROOM - 1000], b''), ('a program into the middle of 20,000 bytes', program[:29000], b'some text\r\n' * 1818)):
        for minds in (4, -1):                               # a terminal that stops when it is told to, and Picoterm, which does not
            m, ref = opened(before) if before else opened()
            m.minds(minds)
            where = 11 * 900 if before else 0
            if before:                                      # (to line 901)
                for _ in range(900):
                    ref.key('down')
                    m.type(send('down'))
            start = m.lib.eb_now()
            m.type(text, 2_000_000_000)
            took = m.lib.eb_now() - start
            t = text.replace(b'\r', b'\r\n')
            ref.text = ref.text[:where] + t + ref.text[where:]
            ref.at = where + len(t)
            ref.saved = False
            m.compare(ref, f'{what}, pasted')
        says.append(f'{len(text):,} characters in {took / CLOCK:.1f} s, where the line alone takes {len(text) * 640 / CLOCK:.1f}')
    # typing while the card works: all that comes while a file is saved goes into the text after it
    old = b'some text\r\n' * 2000
    for minds, n in ((-1, 250), (4, 3000)):
        m, ref = opened(old)
        m.minds(minds)
        typed = b'typed (at) full speed\r' * 200
        m.type(b'!')
        m.type(b'\x13' + typed[:n], 2_000_000_000)
        assert m.files().read(b'A.TXT') == b'!' + old, 'typing while a file is saved: it is not what was there when Ctrl-S was pressed'
        ref.text = b'!' + typed[:n].replace(b'\r', b'\r\n') + old
        ref.at = 1 + len(typed[:n].replace(b'\r', b'\r\n'))
        ref.saved = False
        m.compare(ref, 'typing while a file is saved')
        m, ref = opened(old)                                # and while one is opened
        m.minds(minds)
        m.type(b'\x0f')
        m.type(b'\r' + typed[:n], 2_000_000_000)
        ref.text = typed[:n].replace(b'\r', b'\r\n') + old
        ref.at = len(typed[:n].replace(b'\r', b'\r\n'))
        ref.saved = False
        m.compare(ref, 'typing while a file is opened')
    return '; '.join(says)


def row(m, r):
    """A row of the screen, as words. Both terminals must show the same."""
    a, b = (''.join(c[-1] for c in t.cells[r][:79]).rstrip() for t in m.terminals)
    assert a == b, f'row {r}: Picoterm shows {a!r}, and the page {b!r}'
    return a.strip()


def files(args):
    rng = random.Random(args.seed)
    sizes = [0, 1, 511, 512, 513, 1023, 1024, 1025, 5000, 25000, 50174, ROOM, ROOM + 1]
    for n in sizes:                                         # open it, save it, and it is the same; and nothing else on the card has changed
        text = some_text(rng, n) if n < 6000 else (some_text(rng, 5000) * 11)[:n]
        text = text[:-1] + b'x' if text.endswith(b'\r') else text
        m, ref = opened(text)
        m.compare(ref, f'{len(text)} bytes, opened')
        before = m.files()
        m.type(b'\x13', 2_000_000_000)
        assert m.files().files() != before.files() and m.files().read(b'A.TXT') == text and len(m.files().files()) == 1, f'{n} bytes: not saved'
        ref.message = 'Saved'
        m.compare(ref, f'{len(text)} bytes, saved')
        data = m.files().get(m.files().files()[0][0] * 256, 256)
        assert not any(data[len(text):(len(text) // 512 + 1) * 512]), 'what follows the last byte is not 0'
        if len(text) < ROOM:
            m.type(b'q\x13', 2_000_000_000)
            assert m.files().read(b'A.TXT') == b'q' + text
    # too big: it is refused, with its size, and the text that was there stays
    for n in (ROOM + 2, 65535, 65536, 70000, 131072):
        m = Machine(1, {b'SMALL': b'small', b'BIG.TXT': b'x' * n})
        m.type(b'\x1b[D\r')
        m.type(b'keep me')
        m.type(b'\x13KEEP\r')
        m.type(b'\x0f')
        m.type(b'\x1b[C\r')
        assert m.text() == b'keep me' and f'Too big: {n}. Room: {ROOM + 1}' in row(m, 23), row(m, 23)
    # a new text gets a name when it is saved; small letters that are typed become capitals
    m, ref = opened()
    m.type(b'hello\x13')
    assert row(m, 23) == 'Esc: back.  Save as:', row(m, 23)
    m.type(b'new.b8s')
    assert row(m, 23) == 'Esc: back.  Save as: NEW.B8S', row(m, 23)
    m.type(b'\r')
    assert m.files().read(b'NEW.B8S') == b'hello' and row(m, 23).startswith('NEW.B8S      saved'), row(m, 23)
    m.type(b'!\x13')
    assert m.files().read(b'NEW.B8S') == b'hello!'
    m.type(b'\x01' + b'\x08' * 20 + b'a much too long name\r')      # save as: 12 letters at the most
    assert {f[1] for f in m.files().files()} == {b'NEW.B8S', b'A MUCH TOO L'}, m.files().files()
    m.type(b'2\x01new.b8s\r')                               # there is one of that name
    assert row(m, 23) == 'There is a file of that name. Write over it? (Y or N)', row(m, 23)
    m.type(b'n')
    assert m.files().read(b'NEW.B8S') == b'hello!' and m.name() == b'A MUCH TOO L' and b'2' in m.text()
    m.type(b'\x01new.b8s\ry')
    assert m.files().read(b'NEW.B8S') == b'hello!2' and len(m.files().files()) == 2 and m.name() == b'NEW.B8S'
    m.type(b'3\x01\x1b')                                    # Esc
    assert m.files().read(b'NEW.B8S') == b'hello!2' and m.text() == b'hello!23'
    m.type(b'\x01' + b'\x08' * 12 + b'\r')                  # no name at all
    assert len(m.files().files()) == 2
    # a name with small letters stays as it is
    m, ref = opened(b'abc', b'small.txt')
    m.type(b'\x01\r')
    m.type(b'1\x13')
    assert [(f[1], m.files().read(f[1])) for f in m.files().files()] == [(b'small.txt', b'1abc')]
    # unsaved: Ctrl-O asks first. N and Esc: nothing happens
    m, ref = opened(b'abc')
    m.type(b'1')
    for answer in (b'n', b'N', b'\x1b', b'xz\rn'):
        m.type(b'\x0f')
        assert row(m, 23) == 'This text is not saved. Open another, and lose it? (Y or N)'
        m.type(answer)
        assert m.text() == b'1abc'
    m.type(b'\x0f')
    m.type(b'y')
    assert m.text() == b'1abc' and row(m, 0).startswith('VMH11 EDITOR')
    m.type(b'\x1b')                                         # and out of the list too the text is as it was
    ref.key(ord('1'))
    m.compare(ref, 'back from the list')
    m.type(b'\x0fy\r')
    m.compare(Reference(b'abc', b'A.TXT'), 'opened again')
    # the list, with any number of files
    for n in (0, 1, 4, 5, 103, 104, 105, 106, 211, 255):
        names = [b'F%03d.TXT' % i for i in range(n)]
        m = Machine(1, {name: name for name in names})
        shown_names = ['(new text)'] + [name.decode() for name in names]
        at = 1 if n else 0
        for step in range(60):
            first = at // 105 * 105
            for t in m.terminals:
                want = [[' '] * 80 for _ in range(23)]
                want[0][:37] = list('VMH11 EDITOR. The files in folder TXT')
                for i, name in enumerate(shown_names[first:first + 105]):
                    want[2 + i // 5][i % 5 * 16 + 2:i % 5 * 16 + 2 + len(name)] = list(name)
                r, c = 2 + (at - first) // 5, (at - first) % 5 * 16
                want[r][c] = '>'
                assert t.cells[:23] == want, f'the list of {n}, at {at}:\n{t.text()}'
                assert (t.r, t.c) == (r, c + 2)
            assert row(m, 23) == 'Arrows: choose  Enter: open  Tab: another folder  Esc: back to the text'
            k = rng.choice(['right', 'left', 'up', 'down', 'pgup', 'pgdn', 'home', 'end', 'right', 'down'])
            by = {'right': 1, 'left': -1, 'up': -5, 'down': 5, 'pgup': -105, 'pgdn': 105, 'home': -999, 'end': 999}[k]
            at = max(0, min(n, at + by))
            m.type(send(k))
        m.type(b'\r')
        m.compare(Reference(names[at - 1], names[at - 1]) if at else Reference(), f'the list of {n}: number {at}')
    # a card with holes in its directory
    c = cards.Card()
    c.format()
    for i in range(255):
        c.write(b'F%03d.TXT' % i, b'%d' % i)
    for i in range(255):
        if i % 7:
            c.delete(b'F%03d.TXT' % i)
    m = Machine(1, c)
    m.type(b'\x1b[C' * 9 + b'\r')
    assert (m.name(), m.text()) == (b'F063.TXT', b'63'), (m.name(), m.text())
    # a full card
    c = {b'F%03d.TXT' % i: b'%d' % i for i in range(255)}
    m = Machine(1, c)
    m.type(b'\r')
    m.type(b'x\x13')
    assert row(m, 23) == 'Folder full: write over the old file? Pulled out now, it is lost. (Y or N)', row(m, 23)
    m.type(b'n')
    assert {f[1]: m.files().read(f[1]) for f in m.files().files()} == c and 'not saved' in row(m, 23)
    m.type(b'\x13y')
    assert {f[1]: m.files().read(f[1]) for f in m.files().files()} == {**c, **{b'F000.TXT': b'x0'}}
    m.type(b'\x01other\r')
    assert row(m, 23).endswith('Folder full: 255 files. NOT saved'), row(m, 23)
    m.type(b'\x01f009.txt\ryy')                             # another file's name: it asks both things
    assert {f[1]: m.files().read(f[1]) for f in m.files().files()} == {**c, **{b'F000.TXT': b'x0', b'F009.TXT': b'x0'}}
    # no card, one that is not ours, an old one, one that will not write
    for what, card, there, says in (('no card', {}, False, 'No card'), ('a card that is not ours', None, True, 'The card is not formatted')):
        m = Machine(1, card, there)
        assert m.text() == b'' and row(m, 23).endswith(says), row(m, 23)
        m.type(b'typed')
        m.type(b'\x13a\r')
        assert m.text() == b'typed' and row(m, 23).endswith(says) and 'not saved' in row(m, 23), row(m, 23)
        m.put(cards_image({}))      # put one in, and all is well
        m.type(b'\x13a\r')
        assert m.files().read(b'A') == b'typed'
    m, ref = opened(b'abc')
    m.type(b'x')
    m.lib.eb_card_wfail(1)
    m.type(b'\x13')
    assert row(m, 23).endswith('Card error: NOT saved') and 'not saved' in row(m, 23) and m.text() == b'xabc'
    m.lib.eb_card_wfail(0)
    m.type(b'\x13')
    assert m.files().read(b'A.TXT') == b'xabc'
    # the file has gone from the card since the list was made
    m = Machine(1, {b'A': b'a'})
    m.card({b'B': b'b'})
    m.put(cards_image({}))
    m.type(b'\r')
    assert row(m, 23).endswith('That file is gone')
    # Ctrl-O in the list reads the card again
    m = Machine(1, {b'A': b'a'})
    m.put(cards_image({b'B': b'b'}))
    m.type(b'\x0f')
    m.type(b'\r')
    assert (m.name(), m.text()) == (b'B', b'b')
    # a card with CP/M and the rest on it: only our own part is written
    m, ref = opened(b'abc')
    for n in (65536, 70000, 100000):
        m.lib.eb_card_set(n, bytes([n & 255]) * 512)
    m.type(b'x\x13')
    one = (ctypes.c_uint8 * 512)()
    for n in (65536, 70000, 100000):
        m.lib.eb_card_sector(n, one)
        assert bytes(one) == bytes([n & 255]) * 512
    return f'{len(sizes)} sizes, lists of up to 255 files'


def cards_image(what):
    c = cards.Card()
    c.format()
    for name, data in what.items():
        c.write(name, data)
    return c


def pull(args):
    """At every sector of a save, and at many places within each: the old file is there or the new one, whole."""
    rng = random.Random(args.seed)
    n = 0
    for size, where in ((100, 0), (1300, 0), (5000, 20)):
        old = some_text(rng, size)
        rest = {b'OTHER%d' % i: b'other %d' % i for i in range(where + 2)}
        have = {**dict(list(rest.items())[:where]), b'A.TXT': old, **dict(list(rest.items())[where:])}
        def fresh():
            m = Machine(1, have)
            m.type(b'\x1b[H' + b'\x1b[C' * (where + 1) + b'\r')
            assert m.text() == old
            m.type(b'new ')
            return m
        m = fresh()
        start = m.lib.eb_card_clocks()
        m.type(b'\x13')
        clocks = m.lib.eb_card_clocks() - start
        places_ = sorted(set(range(1, clocks + 50, 2003)) | {rng.randrange(1, clocks) for _ in range(60)} | set(range(max(1, clocks - 14000), clocks, 499)))
        seen = set()
        for at in places_:
            m = fresh()
            m.lib.eb_card_pull(at)
            m.type(b'\x13', 400_000_000)
            c = m.files()
            said = row(m, 23)
            m.lib.eb_card_in()
            found = [c.get((cards.FOLDERS['TXT'] << 16) + n * 256, length // 512 + 1)[:length] for n, name, length in c.files('TXT') if name == b'A.TXT']
            assert found and all(f in (old, b'new ' + old) for f in found), f'pulled after {at} clocks: {len(found)} files, {[len(f) for f in found]}'
            assert {name: c.read(name) for name in rest} == rest, f'pulled after {at} clocks: another file has changed'
            saved = 'not saved' not in said
            assert not saved or b'new ' + old in found, f'pulled after {at} clocks: it says {said!r}, and it is not so'
            seen.add((len(found), b'new ' + old in found, saved))
            assert m.text() == b'new ' + old
            m.type(b'2\x13', 400_000_000)                   # the card is back: save again, and there is one, and whole
            c = m.files()
            assert [length for _, name, length in c.files() if name == b'A.TXT'] == [len(old) + 5] and c.read(b'A.TXT') == b'new 2' + old, f'pulled after {at} clocks, and saved again'
            assert {name: c.read(name) for name in rest} == rest
            n += 1
        assert {(1, False, False), (2, True, False), (1, True, True)} <= seen, seen
    # and while a file is opened, or the list is read: nothing hangs, and there is no half of a text
    old = some_text(rng, 3000)
    for at in list(range(1, 60000, 2111)):
        m = Machine(1, {b'A.TXT': old})
        m.lib.eb_card_pull(at)
        m.type(b'\r', 400_000_000)
        assert m.text() in (b'', old), f'pulled after {at} clocks of an open'
        assert m.text() == old and m.name() == b'A.TXT' or m.name() == b''
        m.type(b'still works')
        assert m.text().startswith(b'still works')
        n += 1
    return f'{n} times'


def reset(args):
    rng = random.Random(args.seed)
    # any moment: what comes back is the text as it was before or after one of the keys
    back = 0
    for run in range(args.keys // 100):
        big = rng.random() < .15
        text = (some_text(rng, 3000, b'\n') * 16)[:45000] if big else some_text(rng, rng.choice([10, 300, 2000]), b'\n')
        m, ref = opened(text, seed=run)
        ref.key(ord('!'))
        m.type(b'!')
        states, data = [ref.text], b''
        for _ in range(rng.choice([1, 3, 10, 40])):
            k = rng.choice([97, 40, 'back', 'del', 'enter', 'undo', 'top', 'bottom', 'up', 'pgdn', 'pgup', 'left', 'cut', 'paste'] if not big else ['top', 'bottom', 98, 'top', 'bottom', 'pgdn'])
            d = send(k) if k != 'enter' else b'\r'
            states += between(ref, k)
            ref.key(k)
            data += d
            states.append(ref.text)
        m.lib.eb_send(data, len(data))
        m.lib.eb_steps(int(rng.random() * (len(data) * 700 + (3_000_000 if big else 60000))))
        m.reset()
        m.wait()
        got = m.text()
        ok = got in states
        assert ok, f'run {run}: a text came back that never was, after {data!r}: {len(got)} bytes, and there were {sorted({len(t) for t in states})}, from {text[:60]!r}: {got[:60]!r}'
        assert 'From before the RESET: not saved!' in row(m, 23), row(m, 23)
        assert m.name() == b'A.TXT'
        r = Reference(got, b'A.TXT')
        r.at, r.saved, r.message = m.at(), False, 'From before the RESET: not saved!'
        m.compare(r, f'run {run}, after RESET')
        for k in ['enter', 97, 'down', 'cut', 'undo', 'undo', 'bottom', 'back', 'top']:     # and it goes on as ever
            r.key(k)
            m.type(send(k) if k != 'enter' else b'\r')
            m.compare(r, f'run {run}, after RESET, {k}')
        back += 1
    # and in the middle of a save: the text comes back, and on the card is the old file or the new one
    for _ in range(100):
        old = some_text(rng, 3000)
        m, ref = opened(old)
        m.type(b'x')
        m.lib.eb_send(b'\x13', 1)
        m.lib.eb_steps(rng.randrange(3_500_000))
        came = m.ram[0xFF00 + m.s['MODF']]
        m.reset()
        m.wait()
        found = {m.files().read(b'A.TXT')} | {data for data in [m.files().read(name) for _, name, _ in m.files().files()]}
        assert found <= {old, b'x' + old} and (m.text() == b'x' + old if came else found == {b'x' + old}), 'RESET in the middle of a save'
        if came:
            m.type(b'\x13')
            assert m.files().read(b'A.TXT') == b'x' + old and len(m.files().files()) == 1
    # a text that is saved is not offered, and neither is junk
    m, ref = opened(b'abc')
    m.type(b'x\x13')
    m.reset()
    m.wait()
    assert row(m, 0).startswith('VMH11 EDITOR')
    for seed in range(300):
        m = Machine(seed, {})
        assert row(m, 0).startswith('VMH11 EDITOR'), f'junk {seed} was taken for a text'
    # one byte that has changed, anywhere in the text or in what is kept of it: not offered
    wrong = 0
    for run in range(150):
        m, ref = opened(some_text(rng, 2000), seed=run)
        m.type(b'x\x02y')
        gs, buf = m.word('GSL'), m.s['BUF']
        which = m.ram[0xFF00 + m.s['WHICH']]
        spot = rng.choice([rng.randrange(buf, gs), 0xFF00 + rng.randrange(8), 0xFF00 + m.s['SLOT0'] + which + rng.randrange(8)])
        was = m.ram[spot]
        m.ram[spot] = was ^ rng.randrange(1, 256)
        m.reset()
        m.wait()
        assert row(m, 0).startswith('VMH11 EDITOR'), f'${spot:04X} was {was:02X} and is {m.ram[spot]:02X}, and nobody saw'
        wrong += 1
    # the toggles set to another ROM bank and back. If the text is offered it must be the same one, and FILES leaves it alone
    kept = []
    for other in ('files', 'b8script', 'basic', 'lisp', 'zork', 'z80', 'pascal', '6809', 'apple1', 'kim1', 'bench', 'test'):
        m, ref = opened((some_text(rng, 3000) * 16)[:45000] + b'.', seed=5)
        m.type(b'x')
        text = m.text()
        m.lib.eb_other(places.rom(other + '.bin').encode(), 30_000_000)
        m.type_other(b'L\r' if other == 'files' else b'10 PRINT 1\r')
        m.lib.eb_other(places.rom('edit.bin').encode(), 0)
        m.reset()
        m.wait()
        came = 'From before the RESET' in row(m, 23)
        assert not came or m.text() == text, f'{other}: another text came back'
        assert came or other != 'files', f'{other}: the text was lost'
        kept += [other] * came
    return f'{back} times at any moment, 300 kinds of junk, {wrong} texts with one byte wrong; the text is still there after {", ".join(kept)}'


def between(ref, k):
    """The texts that there are while a key does its work: the ones that change many bytes do it one by one."""
    t, at = ref.text, ref.start()
    if k == 'cut':
        end = min(ref.end() + 1, len(t))
        return [t[:at] + t[i:] for i in range(at, end)]
    if k == 'paste':
        return [t[:at] + ref.clip[:i] + t[at:] for i in range(len(ref.clip))]
    if k == 'undo' and ref.change:
        at, put, taken = ref.change
        return [t[:at] + some + t[at + len(put):] for part in (put, taken) for some in (part[:i] for i in range(len(part) + 1))]
    return []


ORDER = ['TXT'] + [f for f in cards.FOLDERS if f != 'TXT']       # as Tab goes through them


def folders(args):
    """The eleven folders: Tab shows the next, a file is saved in its own, and a name that is typed can say another."""
    c = cards.Card()
    c.format()
    for f in ORDER:
        c.write(b'IN_' + f.encode(), b'of ' + f.encode(), f)
        c.write(b'SAME', b'same of ' + f.encode(), f)
    c.write(b'CHIP8.TXT', b'games', 'CH8')
    m = Machine(1, None)
    m.put(c)
    m.type(b'\x0f')
    for turn in range(2):
        for f in ORDER:
            assert row(m, 0).startswith(f'VMH11 EDITOR. The files in folder {f}'), row(m, 0)
            assert f'IN_{f} ' in row(m, 2) and 'SAME' in row(m, 2) + row(m, 3), row(m, 2)
            m.type(b'\t')
    want = {(f, name): m.files().read(name, f) for f in ORDER for _, name, _ in m.files().files(f)}
    def same():
        got = {(f, name): m.files().read(name, f) for f in ORDER for _, name, _ in m.files().files(f)}
        assert got == want, {k: (got.get(k), want.get(k)) for k in {*got, *want} if got.get(k) != want.get(k)}
    # the file of folder BAS, looked for by its name's neighbour: opened, changed, and saved while the list shows another
    m.type(b'\t' * ORDER.index('BAS'))
    m.type(b'\r')
    assert (m.name(), m.text()) == (b'IN_BAS', b'of BAS')
    m.type(b'x')
    m.type(b'\x0fy' + b'\t\t' + b'\x1b')
    m.minds(4)
    m.type(b'\x13')
    want['BAS', b'IN_BAS'] = b'xof BAS'
    same()
    # saved under a name with an ending: into that folder. There it may meet one of the same name, and then it asks
    for name, folder in ((b'new.lsp', 'LSP'), (b'new.fs', 'FTH'), (b'new.4th', 'FTH'), (b'new.fb', 'FTH'), (b'new.sav', 'Z'), (b'new.z5', 'Z'), (b'new.a1', 'A1'), (b'new.p', 'P'),
                         (b'new.b8s', 'B8S'), (b'new.pl', 'PL'), (b'new.ch8', 'CH8'), (b'new.ptp', 'PTP'), (b'new.bas', 'BAS')):
        m.type(b'\x01' + b'\x7f' * 12 + name + b'\r')
        want[folder, name.upper()] = b'xof BAS'
        same()
    # one with no ending, or an ending that no folder has, stays where the text is: in BAS now
    for name in (b'plain', b'new.xyz', b'new.txt', b'new.basic', b'new.b8'):
        m.type(b'\x01' + b'\x7f' * 12 + name + b'\r')
        want['BAS', name.upper()] = b'xof BAS'
        same()
    # a new text belongs to the folder that the list shows
    m.type(b'\x0f')
    m.type(b'\t' * (ORDER.index('CH8') - ORDER.index('BAS')))
    assert 'folder CH8' in row(m, 0), row(m, 0)
    m.type(b'\x1b[H\r')
    m.type(b'mine\x01chip8.txt\r')
    assert 'Write over it?' in row(m, 23), row(m, 23)
    m.type(b'y')
    want['CH8', b'CHIP8.TXT'] = b'mine'
    same()
    # and after a RESET the text still knows its folder
    m.type(b'!')
    m.reset()
    m.wait()
    m.type(b'\x13')
    want['CH8', b'CHIP8.TXT'] = b'mine!'
    same()
    return 'eleven folders, thirteen endings'


def others(args):
    """A file saved here loads in the other languages, and theirs opens here."""
    import harness_lisp
    import test_card
    done = []
    def edit(name, text, image=None):
        """The card after that text has been typed here and saved under that name."""
        m = Machine(1, None)
        image = image or cards_image({})
        m.put(image)
        m.reset()
        m.wait()
        m.type(b'\x1b[H\r')
        m.minds(4)
        m.type(text.replace(b'\r\n', b'\r'), 2_000_000_000)
        m.type(b'\x13' + name + b'\r', 2_000_000_000)
        return m.files()
    def see(name, image):
        """What this editor finds in a file."""
        m = Machine(1, None)
        m.put(image)
        m.reset()
        m.wait()
        m.type(b'\t' * ORDER.index(cards.folder_of(name)))
        for _ in range(20):
            m.type(b'\r')
            if m.name() == name:
                return m.text()
            m.type(b'\x0f' + b'\x1b[C' * (_ + 1))
        raise AssertionError(f'{name} is not in the list')
    # B8Script: Ctrl-O loads it, and Ctrl-W prints it
    text = b''.join(b'%d "line (%d)"$ [x]\r\n' % (i, i) for i in range(300))
    keys_, want = test_card.b8_load(b'T.B8S')
    run = test_card.Run('b8script', keys_, edit(b't.b8s', text))
    assert run.out == want(text), run.out[-200:]
    run = test_card.Run('b8script', test_card.b8_save(text, b'U'), cards_image({}))
    assert see(b'U.B8S', run.image) == text
    done.append('B8Script')
    # BASIC
    for rom in ('basic',):
        lines = b''.join(b'%d PRINT "LINE";%d*(2+3)\r\n' % (i * 10, i) for i in range(1, 200)) 
        test_card.BASIC = rom
        run = test_card.Run('basic', b'LOAD "T.BAS"\rLIST\r', edit(b't.bas', lines))
        assert test_card.basic_listing(run.out).replace(b' ', b'') == lines.replace(b' ', b''), run.out[-300:]
        run = test_card.Run('basic', b'LOAD "T.BAS"\rSAVE "U"\r', run.image)
        assert see(b'U.BAS', run.image).replace(b' ', b'') == lines.replace(b' ', b'')
        done.append(rom)
    # Lisp
    text = b'; a comment\r\n(define (square x)\r\n  (* x x))\r\n(define y (square 12))\r\n'
    in_ = os.path.join(test_card.TMP, 'l.img')
    edit(b't.lsp', text).save(in_)
    out_ = os.path.join(test_card.TMP, 'l2.img')
    said = harness_lisp.run(b'(load "T.LSP")\r(square y)\r(save "U.LSP")\r', card=in_, card_out=out_)
    assert b'20736' in said, said
    assert b'square' in see(b'U.LSP', cards.Card.load(out_))
    done.append('Lisp')
    return ', '.join(done)


def times(args):
    """How long things take, in thousandths of a second of the real machine."""
    says = []
    text = (b'The quick brown fox jumps over the lazy dog, (again) and again.\r\n' * 800)[:50000]
    for what, before, data in (('a letter at the end of a line', b'\x02\x1b[A\x1b[A\x1b[F', b'x'), ('a letter in the middle of a line', b'\x1b[F\x1b[D\x1b[D\x1b[D\x1b[D\x1b[D\x1b[D\x1b[D', b'x'),
                               ('an arrow', b'', b'\x1b[C'), ('Enter in the middle of the screen', b'\x1b[B' * 10, b'\r'), ('Down at the bottom of the screen', b'\x1b[B' * 22, b'\x1b[B'),
                               ('Page Down', b'', b'\x1b[6~'), ('from the top of 50,000 bytes to the end', b'', b'\x02'), ('and back', b'\x02', b'\x14'),
                               ('to find a word at the end of 50,000 bytes', b'\x06zebra', b'\r')):
        m, ref = opened(text + b'\r\nzebra')
        m.type(before)
        m.lib.eb_send(data, len(data))
        m.lib.eb_steps(640 * len(data))
        t0 = m.lib.eb_now()
        t1 = m.lib.eb_until(m.s['DRAW'], 100_000_000)       # the text has been changed,
        m.wait()                                            #   and all is on the screen
        says.append(f'    {what}: {1000 * t1 / CLOCK:.1f} ms, and {1000 * (m.lib.eb_now() - t0) / CLOCK:.0f} ms with the screen, {len(m.sent)} bytes sent')
    m, ref = opened(text)
    for what, data in (('to save 50,000 bytes', b'\x13'), ('to open them', b'\x0f\r')):
        says.append(f'    {what}: {m.type(data, 2_000_000_000) / CLOCK:.1f} s')
    return '\n' + '\n'.join(says)


PARTS = {'keys': keys, 'edges': edges, 'paste': paste, 'files': files, 'pull': pull, 'reset': reset, 'folders': folders, 'others': others, 'times': times}


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('part', nargs='*')
    p.add_argument('--keys', type=int, default=100000)
    p.add_argument('--seed', type=int, default=1)
    p.add_argument('--single', action='store_true', help='compare after every key')
    args = p.parse_args()
    for name in args.part or PARTS:
        print(f'{name}: {PARTS[name](args)}', flush=True)


if __name__ == '__main__':
    main()
