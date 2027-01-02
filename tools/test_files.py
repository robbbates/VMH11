#!/usr/bin/env python3
"""FILES, files.asm: its screen against a second one in Python, and files over the serial line, by the programs that others use.

    python3 tools/test_files.py                     all of it: some two minutes
    python3 tools/test_files.py screen keys         one part, or some: see PARTS at the end
    python3 tools/test_files.py keys --seed 3       other random keys

The screen: the fast model as a library plays the ROM key by key (tools/edit_bench.c, as for the editor), and two kinds of terminal
show what class Files here says.

The transfers: the fast model runs the ROM with a card in it (model serve), and lrzsz's own sx, sb and rx talk to
it: a real XMODEM and a real YMODEM, written by other people. So this needs lrzsz (on Debian and
Ubuntu: apt install lrzsz). Some runs have a bad line: now and then a byte is changed on the way,
or left out. Afterwards the card's image is taken apart by tools/card.py.
"""
import argparse
import ctypes
import os
import random
import select
import subprocess
import sys
import tempfile
import time

import card
import harness_vmh11
import places
import ref_menus
import test_editor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..')
SPEED = 8                           # times as fast as the real machine
fails = 0


class Machine:
    """The ROM in the model, with a card. noise: one byte in so many goes wrong on the way, in both directions."""

    rom, prompt = 'files', None         # (and test_xm.py's CP/M has a prompt)

    def card(self, files):
        c = card.Card()
        c.format()
        for name, data in dict(files).items():
            c.write(name.encode(), data)
        return c

    def __init__(self, files=(), noise=0, seed=1, raw=None, opts=''):
        self.dir = tempfile.TemporaryDirectory()
        self.path = os.path.join(self.dir.name, 'card.img')
        (self.card(files) if raw is None else raw if isinstance(raw, card.Card) else card.Card(raw)).save(self.path)
        self.noise, self.random, self.shown = noise, random.Random(seed), b''
        self.err = open(os.path.join(self.dir.name, 'err'), 'w+')
        env = dict(os.environ, MODEL_CARD=self.path, MODEL_CARD_OUT=self.path, MODEL_CARD_OPTS=opts, **harness_vmh11.watched(self.rom))
        self.p = subprocess.Popen([harness_vmh11.MODEL, 'serve', places.rom(self.rom + '.bin'), str(SPEED)],
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=self.err, bufsize=0, env=env)
        self.ready()

    def ready(self):
        self.until(self.prompt)

    def until(self, what, seconds=30):
        """Read what the machine sends until this has come."""
        got, end = b'', time.time() + seconds
        while what not in got:
            if time.time() > end or not select.select([self.p.stdout], [], [], max(0, end - time.time()))[0]:
                raise RuntimeError(f'{what!r} did not come. What did: {got[-300:]!r}')
            got += os.read(self.p.stdout.fileno(), 65536)
        self.shown += got
        return got

    def type(self, line):
        self.p.stdin.write(line.encode('latin-1') + b'\r')

    def ask(self, line):
        """Type a line. What it prints, up to the next prompt."""
        self.type(line)
        return self.bare(self.until(self.prompt).split(b'\n', 1)[1]).decode('latin-1').strip()

    def bare(self, said):
        """Without the prompt."""
        return said[:-len(self.prompt)]

    def spoil(self, data):
        if not self.noise:
            return data
        out = bytearray()
        for b in data:
            x = self.random.random() * self.noise
            if x < 0.7:
                out.append(b ^ 1 << self.random.randrange(8))
            elif x >= 1:
                out.append(b)
        return bytes(out)

    def with_program(self, line, *program, cwd=None):
        """Type a line, and when the ROM says to start, run a program at the other end of the serial line."""
        self.type(line)
        self.until(b'stops)\r\n')
        q = subprocess.Popen(program, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, bufsize=0, cwd=cwd or self.dir.name)
        end = time.time() + 120
        while q.poll() is None:
            if time.time() > end:
                q.kill()
                raise RuntimeError(f'{program[0]} never ended')
            for f in select.select([self.p.stdout, q.stdout], [], [], 0.05)[0]:
                data = os.read(f.fileno(), 65536)
                try:
                    (q.stdin if f is self.p.stdout else self.p.stdin).write(self.spoil(data))
                except BrokenPipeError:
                    pass
        rest = q.stdout.read()
        if rest:
            self.p.stdin.write(self.spoil(rest))
        said = self.bare(self.until(self.prompt)).replace(b'C', b'').strip(b'\r\n \x06\x15\x18')
        return q.returncode, said.decode('latin-1')

    def stop(self):
        """Switch it off. The card, and what the model found wrong."""
        self.p.stdin.close()
        self.p.wait()
        self.err.seek(0)
        return card.Card.load(self.path), [line.strip() for line in self.err if not line.startswith('steps:')]

    def off(self):
        """The same, but the card's files, and with a look at the 0 that follows each."""
        c, wrong = self.stop()
        files = {}
        for n, name, length in c.files():
            where = (card.FOLDERS[c.find(name)[0]] << 16) + 256 * n
            files[name.decode('latin-1')] = c.get(where, 256)[:length]
            if length < 131072 and c.get(where, 256)[length]:
                wrong.append(f'{name}: no 0 after its last byte')
        return files, wrong


class Files(Machine):
    """The file manager. A terminal shows what it sends, and what it says is on that one's last line."""

    def ready(self):
        self.terminal = test_editor.Terminal(False)
        self.see()

    def see(self, quiet=0.15, seconds=30):
        """Take what it sends, until nothing has come for a moment. Gives the bottom line."""
        end = time.time() + seconds
        while select.select([self.p.stdout], [], [], quiet)[0]:
            self.terminal.feed(os.read(self.p.stdout.fileno(), 65536).replace(b'\x18', b''))      # ($18: it tells the PC that it gave up)
            assert time.time() < end, 'it goes on and on'
        return self.says()

    def says(self):
        return self.terminal.text().split('\n')[23].strip()

    def key(self, keys):
        self.p.stdin.write(keys.encode('latin-1'))
        return self.see()

    def ask(self, line):
        """Type a letter, and what belongs behind it, and Enter. What it says then."""
        return self.key(line + '\r')

    def here(self):
        """The folder whose name is in the top line."""
        top = self.terminal.text().split('\n')[0]
        return next(f for f, name in CALLED.items() if top.startswith(f'VMH11 FILES    {name}  '))

    def listed(self):
        """All files of this folder, as the screen has them, page by page."""
        out, was = [], None
        self.key('\x1b[1~')
        while was != self.terminal.text():
            was = self.terminal.text()
            for line in was.split('\n')[2:23]:
                out += [(name, int(length)) for name, length in ((line[i + 2:i + 16].rstrip(), line[i + 16:i + 22]) for i in range(0, len(line), 26)) if name]
            self.key('\x1b[6~')
        return list(dict.fromkeys(out))

    def with_program(self, line, *program, cwd=None):
        """Type a line, and when the ROM says to start, run a program at the other end of the serial line. Gives how that one ended, and what the ROM says"""
        self.p.stdin.write(line.encode('latin-1') + b'\r')
        end, over = time.time() + 30, b''
        while not over and (self.says() != 'Start it on the PC (Ctrl-C stops)' or self.terminal.r == 23):
            assert time.time() < end, f'it does not say when to start, but {self.says()!r}'
            if select.select([self.p.stdout], [], [], 0.05)[0]:
                data = os.read(self.p.stdout.fileno(), 65536)
                for i in range(len(data)):                  # the last that it draws is the cursor, which leaves the last line. Behind that comes what the program wants
                    self.terminal.feed(data[i:i + 1])
                    if self.terminal.r != 23 and self.says() == 'Start it on the PC (Ctrl-C stops)':
                        over = data[i + 1:]
                        break
        q = subprocess.Popen(program, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, bufsize=0, cwd=cwd or self.dir.name)
        q.stdin.write(over)
        end, last = time.time() + 120, b''
        while q.poll() is None:
            if time.time() > end:
                q.kill()
                raise RuntimeError(f'{program[0]} never ended')
            for f in select.select([self.p.stdout, q.stdout], [], [], 0.05)[0]:
                data = os.read(f.fileno(), 65536)
                if f is self.p.stdout:
                    last = last[-4096:] + data
                try:
                    (q.stdin if f is self.p.stdout else self.p.stdin).write(self.spoil(data))
                except BrokenPipeError:
                    pass
        rest = q.stdout.read()
        if rest:
            self.p.stdin.write(self.spoil(rest))
        end = time.time() + 30                              # it clears the screen, and that is where the terminal looks again
        while b'\x1b[2J' not in last or select.select([self.p.stdout], [], [], 0.2)[0]:
            assert time.time() < end, f'the list did not come again: {last[-100:]!r}'
            if select.select([self.p.stdout], [], [], 0.2)[0]:
                last += os.read(self.p.stdout.fileno(), 65536)
        self.terminal.feed(b'\x1b[0m' + last[last.rindex(b'\x1b[2J'):])
        return q.returncode, self.says()


# ---------------------------------------------------------------- the screen: what it should be
NAMES = ['TXT', 'B8S', 'BAS', 'LSP', 'FTH', 'PL', 'Z', 'CH8', 'PTP', 'A1', 'P', 'ST', 'C', 'PET', 'ELF']
ENDINGS = {**{n: n for n in NAMES if n != 'TXT'}, 'FS': 'FTH', 'FB': 'FTH', '4TH': 'FTH', 'SAV': 'Z', 'ROM': 'P', 'IM': 'ST', 'PRG': 'PET', 'RV': 'C', 'H': 'C', 'ST2': 'ELF'}
CALLED = dict(zip(NAMES, ('Texts and others', 'B8Script', 'BASIC', 'Lisp', 'Forth', 'Prolog', 'Zork and others', 'CHIP-8 games', 'KIM-1 tapes', 'Apple 1', 'ZX81', 'Smalltalk', 'C for the RISC-V', 'Commodore PET', 'COSMAC ELF')))
MENUS = [('File', [('R', 'Receive', '', 'r'), ('S', 'Send', '', 's'), ('D', 'Delete', '', 'd'), ('L', 'Look at the card again', '', 'l')]),
         ('Go to folder', [(letter, f'{CALLED[name]:18}.{dict(Z="Z3", PET="PRG").get(name, name)}', '', ('go', name)) for letter, name in zip('T8BLFPZCKAXSRME', NAMES)])]
HELP = 'Esc menu  R receive  S send  D delete  Tab folders'
ASKS = {'r': 'Receive as (nothing: the PC says): ', 's': 'Send: ', 'd': 'Delete: ', 'f': 'Folder: '}
MOVES = {'right': 1, 'left': -1, 'down': 3, 'up': -3, 'pgdn': 63, 'pgup': -63, 'home': -999, 'end': 999}


class Manager:
    """The file manager once more, without its transfers: a key, and what the screen shows after it."""

    def __init__(self, folders):
        self.folders = {name: list(folders.get(name, [])) for name in NAMES}          # each a list of (name, length), in the card's order
        self.here, self.at, self.top, self.says = 'TXT', 0, 0, HELP
        self.asks, self.typed, self.own = None, '', False
        self.menus = ref_menus.Menus(MENUS)

    @property
    def files(self):
        return self.folders[self.here]

    def pick(self):
        """The list of the folders opens at this one, and a letter means a line."""
        self.menus.at, self.menus.line = 1, NAMES.index(self.here)
        self.menus.begin()
        self.menus.open = 'line'

    def go(self, at):
        self.at = max(0, min(at, len(self.files) - 1))
        self.top = self.at // 63 * 63

    def key(self, k):
        if self.menus.open:
            k = self.menus.key('down' if k == 'tab' else k)
            if k is None or k == 'esc':
                return
            if k == 'menu':
                return
        elif self.asks:
            return self.answer(k)
        if k == 'nothing':
            return
        self.says = HELP
        if isinstance(k, tuple):
            self.here = k[1]
            self.go(0)
        elif k in ('esc', 'enter'):
            self.menus.begin()
        elif k == 'tab':
            self.pick()
        elif k in MOVES:
            self.go(self.at + MOVES[k])
        elif k == 'del' or k.lower() in ASKS:
            self.asks = 'd' if k == 'del' else k.lower()
            self.own = self.asks in 'sd' and bool(self.files)
            self.typed = self.files[self.at][0] if self.own else ''

    def answer(self, k):
        if k in ('esc', 'copy'):
            self.asks = None
        elif k in ('back', 'del'):
            self.typed, self.own = self.typed[:-1], False
        elif k == 'enter':
            self.done(self.asks, self.typed)
        elif len(k) == 1:
            if self.own:
                self.typed, self.own = '', False
            if (k != ' ' or self.typed) and len(self.typed) < 12:
                self.typed += k.upper()

    def done(self, what, name):
        self.asks = None
        if what == 'f':
            if not name:
                self.pick()
            elif name in NAMES or name in ENDINGS:
                self.here = ENDINGS.get(name, name)
                self.go(0)
            else:
                self.says = 'Not found'
            return
        if not name:
            self.says = 'Needs a name'
            return
        folder = self.here if self.own else self.where(name)
        found = next((f for f in self.folders[folder] if f[0] == name), None)
        if not found:
            self.says = 'Not found'
        else:
            assert what == 'd', 'a transfer is not for this test'
            self.folders[folder].remove(found)
            self.says = 'Done'
            self.go(self.at)

    def where(self, name):
        end = name.split('.', 1)[1] if '.' in name else ''
        return 'Z' if end[:1] == 'Z' else ENDINGS.get(end, self.here)

    def screen(self):
        rows = [list(f'VMH11 FILES    {CALLED[self.here]:21}{len(self.files):3} of 255 files'.ljust(80)), [' '] * 80]
        cursor = 0, 0
        for r in range(21):
            line = ''
            for i in range(self.top + 3 * r, min(self.top + 3 * r + 3, len(self.files))):
                if i == self.at:
                    cursor = r + 2, len(line)
                line += f"{'>' if i == self.at else ' '} {self.files[i][0]:14}{self.files[i][1]:6}    "
            rows.append(list(line.ljust(80)))
        says = ' ' + (ASKS[self.asks] + self.typed if self.asks else self.says)
        if self.asks:
            cursor = 23, len(says)
        rows.append(['~' + c for c in says.ljust(79)] + [' '])
        return self.menus.over(rows) if self.menus.open else (rows, cursor)


class Bench(test_editor.Machine):
    """The ROM in the model as a library: keys go in, and it runs until it waits for the next."""

    def __init__(self, on_card, there=True, seed=1):
        if not test_editor.Machine.lib:
            test_editor.Machine.lib = test_editor.library()
        self.lib, self.s = test_editor.Machine.lib, harness_vmh11.symbols('files')
        idle = self.s['IDLE']
        self.lib.eb_start(places.rom('files.bin').encode(), harness_vmh11.watched('files')['MODEL_WATCH'].encode(), seed, idle, idle, idle)
        self.ram = ctypes.cast(self.lib.eb_ram(), ctypes.POINTER(ctypes.c_uint8 * 65536)).contents
        self.minds(4)
        self.put(on_card, there)
        self.terminals = [test_editor.Terminal(True), test_editor.Terminal(False)]
        self.lib.eb_reset()
        self.wait()

    def wait(self, most=200_000_000):
        n = self.lib.eb_wait(most)
        self.sent = self.show()
        assert n >= 0, 'it never came to rest'
        assert not self.lib.eb_faults(), 'the model found a fault: see above'
        assert not self.lib.eb_lost(), 'keys were lost'
        return n

    def compare(self, ref, what):
        rows, cursor = ref.screen()
        for t in self.terminals:
            for r in range(24):
                assert t.cells[r] == rows[r], f'{what}: {"Picoterm" if t.pico else "the page"} shows in row {r}\n{"".join(t.cells[r])}\nand not\n{"".join(rows[r])}'
            assert (t.r, t.c) == cursor, f'{what}: the cursor is shown at {t.r}, {t.c}, not {cursor}'


SENDS = {**test_editor.SEQUENCES, 'tab': [b'\t'], 'enter': [b'\r', b'\r\n']}
send_key = lambda k, rng: rng.choice(SENDS[k]) if k in SENDS else k.encode()


def some_card(rng, most):
    """A card with files in its folders, and what the second file manager wants to know of it."""
    c, known = card.Card(), {}
    c.format()
    for folder in NAMES:
        files = known[folder] = []
        for i in range(rng.choice([0, 1, 2, 5, 40, most])):
            end = f'{i}' + rng.choice(['', '.' + folder, '.BIN'])[:4]
            name = rng.choice(['A', 'LONGNAMELONG', 'GAME', 'X-'])[:12 - len(end)] + end
            data = b'x' * rng.choice([0, 1, 9, 10, 99, 512, 1000, 5000])
            c.write(name.encode(), data, folder)
            files.append((name, len(data)))
    if known['TXT']:                                        # and one as long as a file can be, though not all of it is written
        known['TXT'][0] = (known['TXT'][0][0], 131072)
        sector, at = c.entry(1, 'TXT')
        c.sectors[sector][at + 13:at + 16] = (131072).to_bytes(3, 'little')
    return c, known


def screen(args):
    """Every line of every menu, by its letters and by the arrows. No card, a card that is not ours, and one that comes later."""
    n = 0
    for at, (_, lines) in enumerate(MENUS):
        for line, (_, words, _, does) in enumerate(lines):
            for letters in (True, False):
                rng = random.Random(n)
                c, known = some_card(rng, 100)
                m, ref = Bench(c), Manager(known)
                m.compare(ref, 'at first')
                for k in ['pgdn', *ref.menus.way(at, line, letters), *(['esc', 'esc'] if does in ('r', 's', 'd') else ['esc', 'down', 'up', 'esc'])]:
                    m.type(send_key(k, rng))
                    ref.key(k)
                    m.compare(ref, f'{words}: {k}')
                n += 1
    c, known = some_card(random.Random(5), 9)
    for on, there, says in ((c, False, 'No card.  L: look again'), (None, True, 'Not formatted')):
        m = Bench(on, there)
        line = lambda i: m.terminals[1].text().split('\n')[i].strip()
        assert line(23) == says and line(0).endswith('0 of 255 files'), m.terminals[1].text()
        for k in (b'd', b'x\r', b'l', b'\tt', b'\x1b', b'gt'):
            m.type(k)
        assert line(23) == says and line(2) == '', m.terminals[1].text()
        m.put(c)
        m.type(b'l')
        ref = Manager(known)
        m.compare(ref, 'the card is there now')
    print(f'the screen: {n} ways through the menus, and three cards')


def keys(args):
    """Random keys, in bursts."""
    rng, n = random.Random(args.seed), 0
    end = time.time() + 25
    runs = 0
    while runs < 6 or time.time() < end and runs < 40:
        c, known = some_card(rng, rng.choice([3, 63, 64, 150, 255]))
        m, ref = Bench(c, seed=runs), Manager(known)
        history = []
        for burst in range(60):
            some = []
            for _ in range(rng.choice([1, 1, 1, 4, 12])):
                name = rng.choice(rng.choice([f for f in ref.folders.values() if f] or [[('NOBODY', 1)]]))[0]
                do = rng.choice([['down'], ['up'], ['left'], ['right'], ['pgdn'], ['pgup'], ['home'], ['end'], ['tab'], ['esc'], ['esc'], ['enter'], ['redraw'], ['l'], ['L'], ['d'], ['del', 'enter'], ['d', ' ', *name.lower(), 'enter'],
                                 ['f', *rng.choice(NAMES + ['NIL', 'FS']).lower(), 'enter'], ['f', 'enter'], ['s', 'x', 'enter'], ['s', ' ', 'enter'], ['back'], ['q'], ['r', *'abcdefghijklmno', 'back', 'back', 'esc'], ['s', 'back', 'copy'], ['8'], ['b'], ['nothing']])
                for k in do:                                # (Enter may not begin a transfer. So first look what it would do)
                    if ref.asks in ('r', 's') and k == 'enter' and (ref.asks == 'r' or any(f[0] == ref.typed for f in ref.folders[ref.here if ref.own else ref.where(ref.typed)])):
                        k = 'esc'
                    ref.key(k)
                    some.append(k)
            history = (history + some)[-40:]
            m.type(b''.join(b'' if k == 'copy' and False else send_key(k, rng) for k in some))
            m.compare(ref, f'run {runs}, burst {burst}, the last keys: {history}')
            n += len(some)
        got = m.files()
        for folder in NAMES:
            assert [(name.decode(), length) for _, name, length in got.files(folder)] == ref.folders[folder], f'{folder} is not what it should be'
        runs += 1
    print(f'keys: {n} random keys on {runs} cards')


def editor(args):
    """A text that was not saved is in the editor, as long as one can be, and somebody comes here, uses everything, and goes back: it is there again."""
    rng = random.Random(args.seed)
    c, known = some_card(rng, 200)
    for i in range(255 - len(known['TXT'])):
        c.write(b'MORE%d' % i, b'x', 'TXT')
    m, _ = test_editor.opened((test_editor.some_text(rng, 3000) * 16)[:45000] + b'.', seed=5)
    m.put(c)
    m.type(b'x')
    text = m.text()
    m.lib.eb_other(places.rom('files.bin').encode(), 30_000_000)
    m.lib.eb_card_in()                                      # (eb_other took it out)
    for k in (b'l', b'\x1b[4~', b'\x1b[1~', b'\x1b', b'\x1b[C', b'b', b'\t', b'\t', b't', b'd more1\r', b'd\r', b'r new\r', b'\x03', b's\r', b'\x03', b'l'):
        m.type_other(k)
    m.lib.eb_other(places.rom('edit.bin').encode(), 0)
    m.reset()
    m.wait()
    check('the editor says', 'From before the RESET' in m.terminals[0].text().split('\n')[23], True)
    check('the text in the editor', m.text() == text, True)
    names = [name for _, name, _ in m.files().files('TXT')]
    check('two files were deleted', (b'MORE1' in names, len(names)), (False, 253))
    print('the text in the editor is still there after a visit here')


def times(args):
    ms = lambda steps: f'{steps / 7372.8:.0f} ms'
    c = card.Card()
    c.format()
    for i in range(255):
        c.write(b'FILE%d.TXT' % i, b'x' * (i * 7), 'TXT')
    m = Bench(c)
    print('times, with the last byte on the screen: an arrow', ms(m.type(b'\x1b[B')), ' PgDn', ms(m.type(b'\x1b[6~')), ' the menu', ms(m.type(b'\x1b')), ' a folder of 255 files read', ms(m.type(b'\x1b\x1bl')))


def check(what, got, want):
    global fails
    if got != want:
        fails += 1
        show = lambda x: {n: len(d) for n, d in x.items()} if isinstance(x, dict) else x
        print(f'  FAIL {what}: {show(got)!r}, not {show(want)!r}')


def text(r, n):
    return bytes(r.choice(b'abcdefgh ijkl\r\n0123456789') for _ in range(max(0, n - 1))) + b'!' * (n > 0)


def receive(args):
    r, n = random.Random(1), 0
    sizes = [1, 127, 128, 129, 511, 512, 513, 1023, 1024, 1025, 4096, 5000, 20000]
    m, want = Files(), {}
    for size in sizes:
        for flag in ((), ('-k',)):
            data, name = text(r, size), f'T{size}{"K" if flag else ""}.TXT'
            open(os.path.join(m.dir.name, 'x'), 'wb').write(data)
            check(f'sx {flag} of {size} bytes', m.with_program('r ' + name.lower(), 'sx', *flag, 'x'), (0, 'Done'))
            want[name] = data
            n += 1
    files, wrong = m.off()
    check('what sx sent', files, want)
    check('the model says', wrong, [])
    print(f'XMODEM to the card: {n} files, in blocks of 128 and of 1,024')


def batch(args):
    r, m = random.Random(2), Files({'OLD.TXT': b'as it was', 'SAME.BIN': b'older'})
    sent = {'same.bin': r.randbytes(700), 'Zeros.bin': bytes(600), 'endz.bin': b'x' * 100 + b'\x1a' * 500, 'empty.txt': b'', 'averylongname.b8s': b'1 2+#', 'big.z3': r.randbytes(131072 - 512)}
    for name, data in sent.items():
        open(os.path.join(m.dir.name, name), 'wb').write(data)
    check('sb', m.with_program('r', 'sb', '-k', *sent), (0, 'Done'))
    check('one more, with a name that was typed', m.with_program('r other.bin', 'sb', 'same.bin'), (0, 'Done'))
    listed = m.listed()
    for folder in ('b8s', 'z'):                             # (these have folders of their own)
        m.ask('f ' + folder)
        listed += m.listed()
    want = {name.upper()[:12]: data for name, data in sent.items()}
    want.update({'OLD.TXT': b'as it was', 'OTHER.BIN': sent['same.bin']})
    check('the list', sorted(listed), sorted((name, len(data)) for name, data in want.items()))
    files, wrong = m.off()
    check('what sb sent', files, want)
    check('the model says', wrong, [])
    print(f'YMODEM to the card: {len(sent)} files in a row, by their own names and to the byte')


def send(args):
    r, files = random.Random(3), {}
    for size in (0, 1, 127, 128, 129, 512, 513, 5000, 70000):
        files[f'S{size}.BIN'] = r.randbytes(size)
    m = Files(files)
    for name, data in files.items():
        for flag in (('-c',), ()):
            got = os.path.join(m.dir.name, 'got')
            check(f'rx {flag} of {name}', m.with_program('s ' + name, 'rx', *flag, 'got'), (0, 'Done'))
            check(f'what rx {flag} got of {name}', open(got, 'rb').read(), data + b'\x1a' * (-len(data) % 128))
            os.remove(got)
    after, wrong = m.off()
    check('the card, after sending', after, files)
    check('the model says', wrong, [])
    print(f'XMODEM from the card: {len(files)} files, with a CRC and with a sum')


def noise(args):
    r = random.Random(4)
    for seed in range(6):
        data = text(r, 9000)
        m = Files({'A.TXT': b'as it was', 'OUT.TXT': data}, noise=3000, seed=seed)
        open(os.path.join(m.dir.name, 'x'), 'wb').write(data)
        code, said = m.with_program('r a.txt', 'sx', *(['-k'] if seed & 1 else []), 'x')
        code2, _ = m.with_program('s out.txt', 'rx', '-c', 'got')
        got = open(os.path.join(m.dir.name, 'got'), 'rb').read() if code2 == 0 else data
        files, wrong = m.off()
        check(f'line {seed}: the card, after {said!r}', files, {'A.TXT': data if said.endswith('Done') else b'as it was', 'OUT.TXT': data})
        check(f'line {seed}: rx', got.rstrip(b'\x1a'), data)
        check(f'line {seed}: the model says', wrong, [])
        print(f'  a bad line, {seed}: sx ended with {code} and {said[-20:]!r}, rx with {code2}')


def folders(args):
    """F goes to a folder. A name's ending can say another one, whatever that is: for R, S and D, and for each file that YMODEM brings."""
    m = Files()
    check('no such folder', (m.ask('f nil'), m.here()), ('Not found', 'TXT'))
    sent = {name: name.encode() * 40 for name in ('a.b8s', 'b.bas', 'c.lsp', 'd.fth', 'e.fs', 'f.4th', 'g.fb', 'h.pl', 'i.z5', 'j.z8b', 'k.sav', 'l.ch8', 'm.ptp', 'n.a1', 'r.p', 'zx81.rom', 's.st', 't.im', 'o.txt', 'p.bin', 'q')}
    for name, data in sent.items():
        open(os.path.join(m.dir.name, name), 'wb').write(data)
    check('F PL', (m.ask('f pl'), m.here()), (HELP, 'PL'))
    check('sb', m.with_program('r', 'sb', *sent), (0, 'Done'))
    check('it is still in PL', m.here(), 'PL')
    check('one by XMODEM', m.with_program('r x.bas', 'sx', 'b.bas'), (0, 'Done'))
    check('one with no ending', m.with_program('r y', 'sx', 'q'), (0, 'Done'))
    check('D', m.ask('d l.ch8'), 'Done')
    check('S', m.with_program('s n.a1', 'rx', '-c', 'got'), (0, 'Done'))
    check('what rx got', open(os.path.join(m.dir.name, 'got'), 'rb').read().rstrip(b'\x1a'), sent['n.a1'])
    c, wrong = m.stop()
    want = {name.upper(): 'PL' if name in ('o.txt', 'p.bin', 'q') else card.folder_of(name) for name in sent if name != 'l.ch8'}
    want.update({'X.BAS': 'BAS', 'Y': 'PL'})
    got = {name.decode(): folder for folder in card.FOLDERS for _, name, _ in c.files(folder)}
    check('where they are', got, want)
    check('and whole', {n: c.read(n.encode()) for n in got if n not in ('X.BAS', 'Y')}, {n.upper(): d for n, d in sent.items() if n != 'l.ch8'})
    check('the model says', wrong, [])
    print(f'folders: {len(sent)} files in a row find their own')


def talk(args):
    m = Files({'A.TXT': b'a', 'B.TXT': b'b'})
    for line, want in (('d a.txt', 'Done'), ('d a.txt', 'Not found'), ('s nobody', 'Not found'), ('s\x08\x08\x08\x08\x08', 'Needs a name'), ('d\x7f\x7f\x7f\x7f\x7f', 'Needs a name')):
        check(line, m.ask(line), want)
    check('the list', m.listed(), [('B.TXT', 1)])
    m.ask('r c.txt')
    check('Ctrl-C', m.key('\x03'), 'Stopped')
    open(os.path.join(m.dir.name, 'x'), 'wb').write(b'x' * 300)
    check('no name', m.with_program('r', 'sx', 'x')[1], 'Needs a name')
    check('Enter alone sends the chosen file', m.with_program('s', 'rx', '-c', 'got'), (0, 'Done'))
    check('and that is what comes', open(os.path.join(m.dir.name, 'got'), 'rb').read(), b'b' + b'\x1a' * 127)
    files, wrong = m.off()
    check('the card', files, {'B.TXT': b'b'})
    check('the model says', wrong, [])
    m = Files({f'F{i}': b'x' for i in range(255)})
    check('a full card', m.ask('r new'), 'Card full')
    m.off()
    m = Files(raw=b'\xEB' * 8192)
    check('a card that is not ours', m.key('l'), 'Not formatted')
    m.p.stdin.close()
    m.p.wait()
    check('it was not written to', set(card.Card.load(m.path).get(0, 16)), {0xEB})
    m = Files(opts='out=1')
    check('no card', m.key('l'), 'No card.  L: look again')
    m.off()
    print('the commands, and what can be wrong with them')


PARTS = {'screen': screen, 'keys': keys, 'editor': editor, 'times': times, 'talk': talk, 'folders': folders, 'receive': receive, 'batch': batch, 'send': send, 'noise': noise}

if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('parts', nargs='*', help=' '.join(PARTS))
    p.add_argument('--seed', type=int, default=1)
    args = p.parse_args()
    harness_vmh11.build()
    for part in args.parts or PARTS:
        PARTS[part](args)
    print('PASS' if not fails else f'{fails} FAILED')
    sys.exit(bool(fails))
