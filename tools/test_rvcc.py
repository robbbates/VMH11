#!/usr/bin/env python3
"""Programs in C for the RISC-V: the compiler's helper rvcc.py, the C library, and the ROM that runs what they make. test_riscv.py has the processor itself.

    python3 tools/test_rvcc.py              every test, in less than a minute
    python3 tools/test_rvcc.py NAME ...     only these

  library   printf, malloc, files and all the rest: the same program with the PC's own C library and with ours, in rvcc.py --run. They have to print the same
  gcc       the same with GCC in place of zig, if there is one
  wrong     a mistake of each kind, and what --run says to it
  rom       the same programs from the card, on the ROM in the model: the list, the arrows, a program's end, Ctrl-C, and the files that they leave
  programs  each program of tools/build_riscv.py is used: 2048 is played, QR codes are compared with the PC's, a .ZIP is unpacked, and so on
  help      the page that Esc shows, and its numbers
  card      no card, one that is not ours, a full folder, files that are no programs
  xmodem    a program straight from the PC, by sx and sb (apt install lrzsz)
  banks     a list of 100 programs

It needs a C compiler for the PC, and: pip install ziglang unicorn pyelftools.
"""
import io
import os
import random
import re
import select
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE]
import build_riscv                                      # noqa: E402
import card                                             # noqa: E402
import harness_talk                                     # noqa: E402
import harness_vmh11                                    # noqa: E402
import places                                           # noqa: E402
import rvcc                                             # noqa: E402

HOME = places.folder('riscv')
TESTS, PROGRAMS = os.path.join(HOME, 'tests'), os.path.join(HOME, 'programs')
WORK = tempfile.TemporaryDirectory()
made = {}


def rv(name, gcc=False):
    """The .RV of one of the tests or the programs."""
    if (name, gcc) not in made:
        source = next(p for p in (os.path.join(d, name + '.C') for d in (TESTS, PROGRAMS)) if os.path.exists(p))
        made[name, gcc] = rvcc.build([source], [], gcc)
    return made[name, gcc]


def on_pc(name, typed='', keys=b'', gcc=False):
    """Run it with --run, in a folder of its own. What it prints, what rvcc.py says to it, and the folder."""
    folder = tempfile.mkdtemp(dir=WORK.name)
    open(os.path.join(folder, name + '.RV'), 'wb').write(rv(name, gcc)[0])
    run = subprocess.run([sys.executable, os.path.join(HERE, 'rvcc.py'), name + '.RV', '--run', *typed.split()], input=keys, capture_output=True, cwd=folder)
    return run.stdout.decode('latin-1'), run.stderr.decode(), folder


def pcs_own(name):
    exe, folder = os.path.join(WORK.name, name), tempfile.mkdtemp(dir=WORK.name)
    subprocess.run(['cc', '-x', 'c', '-w', '-o', exe, os.path.join(TESTS, name + '.C'), '-lm'], check=True)
    return subprocess.run([exe], capture_output=True, cwd=folder).stdout.decode('latin-1')


def same(what, got, want):
    if got != want:
        a, b = got.split('\n'), want.split('\n')
        n = next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
        raise AssertionError(f'{what}, line {n + 1}:\n  {a[n:n + 1]}\nand not\n  {b[n:n + 1]}')


def library(gcc=False):
    for name in 'LIBTEST', 'REALS':
        got, says, _ = on_pc(name, gcc=gcc)
        same(name, got, pcs_own(name))
        assert '\nIt ended with ' + {'LIBTEST': '7', 'REALS': '0'}[name] in says, says
    return 'as the PC has it'


def gcc():
    if not any(shutil.which(g) for g in rvcc.GCCS):
        return 'left out: there is no GCC for RISC-V here'
    return library(True)


WRONG = {1: r'writes 4 bytes to \$0000: a null pointer', 2: "that is the program's code", 3: 'the ROM rewrites it', 4: r'outside the program.s memory, which ends at \$F900', 5: r'jumps to \$8000, where no code is',
         6: 'the stack is full', 7: "nobody's memory", 8: r'writes 1 byte to \$0000', 9: r'asks to copy 8 bytes to \$0000', 10: 'no such instruction', 11: r'\$12345678: outside', 13: 'no such instruction'}


def wrong():
    for number, words in WRONG.items():
        _, says, _ = on_pc('BAD', str(number))
        assert re.search(r'\nAt \$\w{4}:\n    .*' + words, says), f'BAD {number}: {says}'
    # With the source it knows the function and the line, and who called it if it is in the library. At every -O, for what the linker leaves out is another heap each time
    source, lines = os.path.join(TESTS, 'BAD.C'), open(os.path.join(TESTS, 'BAD.C')).read().split('\n')
    small = os.path.join(WORK.name, 'SMALL.C')
    open(small, 'w').write('#include <string.h>\nint main(int c, char **v) {\n    strcpy(0, v[0]);\n    return 0;\n}\n')
    line = lambda text: f'BAD.C, line {next(i for i, t in enumerate(lines, 1) if text in t)}'
    for gcc in [False] + [True] * any(shutil.which(g) for g in rvcc.GCCS):
        for how in '-O0', '-O2', '-Os':
            data, elf = rvcc.build([source], [how, '-w'], gcc)
            def says(number):
                m = rvcc.Machine(data, f'BAD {number}', elf)
                m.out = io.BytesIO()
                m.run()
                return f'{m.where(m.wrong[0])}|{m.whose(m.wrong[0])}'
            for number, wants in {8: r', in strcpy \(string.c, line \d+\)\|    main called strcpy \(' + line('case 8:'), 16: r', in qsort \(stdlib.c, line \d+\)\|    main called qsort \(' + line('case 16:'),
                                  14: r', in \w+ \(\w+.c, line \d+\)\|    main called v?f?i?printf \(BAD.C', 15: r', in \w+ \(\w+.c, line \d+\)\|    show called puts \(' + line('void show'),
                                  **({1: r', in main \(' + line('case 1:') + r'\)\|$'} if how == '-O0' else {})}.items():
                got = says(number)
                assert re.search(wants, got), f'BAD {number}, {how}{" with GCC" * gcc}: {got}'
            # A small program is the hard case: its functions lie so low that the lines of those that were left out, which are counted from 0, cover them
            data, elf = rvcc.build([small], [how, '-w'], gcc)
            got = says(0)
            assert re.search(r', in strcpy \(string.c, line \d+\)\|    main called strcpy \(SMALL.C, line 3\)', got), f'SMALL, {how}{" with GCC" * gcc}: {got}'
            # and the first instruction of every function of the library lies in the file that the function is in
            m = rvcc.Machine(data, '', elf)
            for at, _, name in m.names:
                file = os.path.join(rvcc.LIBRARY, m.source(at).split(',')[0])
                if file.endswith('.c') and os.path.exists(file):
                    assert re.search(rf'\b{name}\(', open(file).read()), f'{name} is not in {m.source(at)}'
    return f'{len(WRONG)} mistakes, each found at its place'


# ------------------------------------------------------------ the ROM
class Board(harness_talk.Talk):
    """VMH11 with this ROM, and a card with these files in the folder C."""
    def __init__(self, files=None, more=None):
        self.path = None
        if files is not None:
            c = card.Card()
            c.format()
            for name, data in files.items():
                c.write(name.encode(), data, 'C')
            if more:
                more(c)
            self.path = os.path.join(tempfile.mkdtemp(dir=WORK.name), 'CARD.IMG')
            card.save(self.path, c)
        super().__init__('riscv', card=self.path, card_out=self.path)

    def list(self):
        """The list is there, and waits."""
        said = self.wait('\x1b[24;1H> ').decode('latin-1')
        return said + self.quiet(.05).decode('latin-1')

    def run(self, line, seconds=300):
        """Type it, and give all that the program prints. Then back to the list."""
        said = self.type(line + '\r').wait('A key goes on', seconds).decode('latin-1').rpartition('\x1bc')[2].replace('\r\n', '\n')
        self.type(' ')
        self.list()
        return said

    def off(self):
        bad = self.end()
        assert not bad, bad
        return card.Card.load(self.path) if self.path else None


def ended(text, code=0):
    return text + '\nEnded' + (f', with {code}' if code else '') + '. A key goes on'


def rom():
    names = ['LIBTEST', 'REALS', 'BAD', 'CARD', 'HELLO', 'GUESS']
    v = Board({n + '.RV': rv(n)[0] for n in names})
    first = v.list()
    assert all(f' {n}\x1b' in first for n in names), first
    for name, code in ('LIBTEST', 7), ('REALS', 0), ('CARD', 3):
        want, _, folder = on_pc(name)
        if name == 'CARD':
            code = len([f for f in os.listdir(folder) if f.endswith('.BIN')])
            want = re.sub(r'(?m)^\w+\.BIN \d+\n', '', want)                     # (the folder's list: each in its own order)
        t = v.steps
        got = v.run(name.lower())
        took = (v.steps - t) / harness_talk.CLOCK
        if name == 'CARD':
            listed = sorted(re.findall(r'(?m)^(\w+\.BIN) (\d+)$', got))
            assert listed == sorted((f, str(os.path.getsize(os.path.join(folder, f)) if f != 'LEFT.BIN' else 0)) for f in os.listdir(folder) if f.endswith('.BIN')), listed
            got, files = re.sub(r'(?m)^\w+\.BIN \d+\n', '', got), {f: open(os.path.join(folder, f), 'rb').read() for f in os.listdir(folder) if f.endswith('.BIN')}
        same(name + ' on the ROM', got, ended(want, code))
        print(f'            {name}: {took:.0f} seconds')
    # the arrows: REALS is the second, BAD the third. What is typed after a space is the program's
    v.type('\x1b[B').quiet(.05), v.type('\x1b[A').quiet(.05)
    assert 'jump to 00008000, where no code is' in v.run('ba 5')
    assert 'No such instruction' in v.run('bad 10')
    v.type('bad 12\r').wait('\x1bc')
    v.quiet(.5)
    v.type('\x03').wait('Stopped, PC=')
    v.wait('goes on')
    v.type('\r').wait('> ')
    v.quiet(.05)
    # a line that is typed, with a mistake in it
    v.type('hello\r').wait('name? ')
    assert 'Hello, Ann!' in v.type('Anm\x08n\r').wait('goes on').decode()
    v.type('\r').wait('> ')
    v.quiet(.05)
    v.type('gu\r').wait('begin.')
    v.type('x').wait('guess? ')
    low, high, tries = 1, 100, 0
    while True:
        tries += 1
        said = v.type(f'{(low + high) // 2}\r').wait('? ').decode()
        if 'Yes' in said:
            break
        low, high = ((low + high) // 2 + 1, high) if 'more' in said else (low, (low + high) // 2 - 1)
    assert tries < 8
    v.type('n').wait('Ended. A key')
    c = v.off()
    on = {n.decode(): c.read(n, 'C') for _, n, _ in c.files('C') if n.endswith(b'.BIN')}
    assert on == files, {n: (len(on.get(n, b'')), len(files.get(n, b''))) for n in {*on, *files}}
    return f'{len(names)} programs from the card, and {len(files)} files as --run leaves them'


def help():
    text = open(os.path.join(places.BANKS, 'shared', 'start', 'RISCV.TXT'), 'rb').read()
    page = text.split(b'~\n')[1].split(b'~1')[0]
    assert all(len(line) < 80 for line in text.split(b'\n')) and page.count(b'\n') < 23
    v = Board({'GUESS.RV': rv('GUESS')[0], 'HELLO.RV': rv('HELLO')[0]}, lambda c: c.write(b'RISCV.TXT', card.as_text(text), 'TXT'))
    v.list()
    for key, comes in ('1', 'What is your name? '), ('2', 'Press a key when I may begin.'), ('\x1b', '> '):
        said = v.type('\x1b').wait('list: ').decode()
        assert page.decode().replace('\n', '\r\n') in said, said
        v.type(key).wait(comes)
        if key != '\x1b':
            v.type('\x03').wait('goes on')
            v.type(' ')
            v.list()
    v.off()
    return 'the page, and its numbers'


def cards():
    v = Board()
    assert 'No card' in v.list() and 'No programs on the card' in v.before.decode() + v.said.decode()
    v.type('\x1b')
    assert 'No card' in v.list()
    v.type('\r')
    v.quiet(.05)
    v.off()
    v = Board({})
    assert 'No programs on the card' in v.list()
    v.type('\x1b')
    assert 'No RISCV.TXT' in v.list()
    v.off()
    raw = os.path.join(WORK.name, 'RAW.IMG')
    open(raw, 'wb').write(b'photo' * 1000)
    v = harness_talk.Talk('riscv', card=raw, card_out=raw)
    v.wait('Not formatted, or no folder C')
    v.end()
    hello = rv('HELLO')[0]
    head = lambda *n: b'RV' + b''.join(x.to_bytes(2, 'little') for x in n) + bytes(6)
    v = Board({'NOT.RV': b'hello', 'BIG.RV': head(256, 0xF000, 0x900, 0), 'ZERO.RV': head(256, 16, 0, 0xF7F0), 'HELLO.RV': hello, 'NOTES.TXT': b'x', 'a.rv': rv('BAD')[0]})
    first = v.list()
    assert 'NOTES' not in first and ' a\x1b' in first
    for name, says in ('not', 'no program for here'), ('big', 'Too big'), ('zero', 'Too big'):
        v.type(name + '\r').wait(says)
        v.quiet(.05)
    v.type('hello\r').wait('name? ')
    v.type('\x03').wait('goes on')
    v.type(' ')
    v.list()
    v.off()
    # a folder with 255 files has no room for one more
    v = Board({'CARD.RV': rv('CARD')[0], **{f'F{i}': b'' for i in range(254)}})
    v.list()
    assert v.run('card').startswith('-1 -1\n')
    v.off()
    return 'no card, a strange one, a full one, and files that are no programs'


def banks():
    """A hundred programs: two pages of them."""
    data = rv('BAD')[0]
    v = Board({f'P{i}.RV': data for i in range(100)})
    first = v.list()
    assert ' P89\x1b' in first and 'P90' not in first
    said = v.type('p95').wait('> p95').decode('latin-1')
    assert ' P95\x1b' in said and ' P89\x1b' not in said
    assert v.run('p95 3') .endswith('A key goes on')
    v.type('\x1b[D' * 5)
    assert ' P0\x1b' in v.wait('\x1b[K').decode('latin-1') + v.quiet().decode('latin-1')
    v.off()
    return 'a list of two pages'


def xmodem():
    if not shutil.which('sb'):
        return 'left out: there is no sb here (apt install lrzsz)'
    harness_vmh11.build()
    folder = tempfile.mkdtemp(dir=WORK.name)
    for name in 'HELLO', 'REALS':
        open(os.path.join(folder, name + '.RV'), 'wb').write(rv(name)[0])
    open(os.path.join(folder, 'NO.RV'), 'wb').write(b'nothing' * 50)
    want = on_pc('REALS')[0]
    for program in (['sx', 'HELLO.RV'], ['sx', '-k', 'HELLO.RV'], ['sb', 'HELLO.RV'], ['sb', '-k', 'REALS.RV'], ['sx', 'NO.RV']):
        p = subprocess.Popen([harness_vmh11.MODEL, 'serve', places.rom('riscv.bin'), '8'], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, bufsize=0,
                             env={k: d for k, d in os.environ.items() if k != 'MODEL_CARD'})

        def until(what, seconds=60):
            got, end = b'', time.time() + seconds
            while what not in got:
                assert time.time() < end, f'{program}: {what!r} did not come. What did: {got[-300:]!r}'
                if select.select([p.stdout], [], [], .1)[0]:
                    got += os.read(p.stdout.fileno(), 65536)
            return got
        until(b'> ')
        p.stdin.write(b'\x12')
        rest = until(b'stops\r\n').partition(b'stops\r\n')[2]
        q = subprocess.Popen(program, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, bufsize=0, cwd=folder)
        q.stdin.write(rest)
        end = time.time() + 60
        while q.poll() is None:
            assert time.time() < end, f'{program[0]} never ended'
            for f in select.select([p.stdout, q.stdout], [], [], .05)[0]:
                data = os.read(f.fileno(), 65536)
                try:
                    (q.stdin if f is p.stdout else p.stdin).write(data)
                except BrokenPipeError:
                    pass
        assert q.returncode == 0, program
        if 'HELLO.RV' in program:
            until(b'name? ')
            p.stdin.write(b'Ann\r')
            until(b'Hello, Ann!')
        elif 'REALS.RV' in program:
            got = until(b'goes on', 120).decode('latin-1').rpartition('\x1bc')[2].replace('\r\n', '\n')
            same('REALS by sb', got, ended(want))
        else:
            until(b'no program for here')
        p.stdin.close()
        p.wait()
    return 'three programs, in blocks of 128 and 1,024'


def screen(data, rows=24, columns=80):
    """What a terminal shows after these bytes: only the commands that docs/editor.md allows, and the one that empties it."""
    empty = lambda: [bytearray(b' ' * columns) for _ in range(rows)]
    shown, r, c, i = empty(), 0, 0, 0
    while i < len(data):
        x, i = data[i], i + 1
        if x == 27 and data[i] == ord('c'):
            shown, r, c, i = empty(), 0, 0, i + 1
        elif x == 27:
            m = re.compile(rb'\[(\??[\d;]*)([A-Za-z])').match(data, i)
            i, to = m.end(), m[2]
            if to == b'H':
                r, c = (int(n) - 1 for n in m[1].split(b';')) if m[1] else (0, 0)
            elif to == b'J':
                shown = empty()
            elif to == b'K':
                shown[r][c:] = b' ' * (columns - c)
            else:
                assert (m[1], to) in ((b'?25', b'h'), (b'?25', b'l'), (b'0', b'm')), m[0]
        elif x == 13:
            c = 0
        elif x == 10:
            r += 1
            if r == rows:
                shown, r = shown[1:] + [bytearray(b' ' * columns)], r - 1
        else:
            if c == columns:
                r, c = r + 1, 0
            shown[r][c] = x
            c += 1
    return [bytes(line) for line in shown]


def pushed(line):
    """2048's rule for one row, pushed to its beginning."""
    tiles, out = [n for n in line if n], []
    while tiles:
        n = tiles.pop(0)
        if tiles and tiles[0] == n:
            n += tiles.pop(0)
        out.append(n)
    return out + [0] * (4 - len(out))


def game(v):
    """2048 with 120 keys by chance. After each the board is as the rules say, and one tile more, if anything moved."""
    dice = random.Random(1)
    assert 'All 13 tests executed successfully' in v.run('2048 test')
    data, moved, keys = v.type('2048\r').wait('the end') + v.quiet(.1), 0, 0
    data = data[data.rindex(b'\x1b[2J'):]
    board = lambda: [[int(cell) if cell.strip() else 0 for cell in line[24:].split(b'|')[1:5]] for line in screen(data)[5:21:4]]
    now, turn = board(), lambda b: [list(row) for row in zip(*b)]
    while keys < 120:
        way, keys = dice.choice('ABCD'), keys + 1
        data += v.type('\x1b[' + way).quiet(.5)
        back = way in 'BC'
        b = turn(now) if way in 'AB' else now
        b = [pushed(row[::-1])[::-1] if back else pushed(row) for row in b]
        b, new = turn(b) if way in 'AB' else b, board()
        more = [(y, x) for y in range(4) for x in range(4) if b[y][x] != new[y][x]]
        assert not more if b == now else len(more) == 1 and b[more[0][0]][more[0][1]] == 0 and new[more[0][0]][more[0][1]] in (2, 4), (way, now, b, new)
        moved, now = moved + (b != now), new
        if b'GAME OVER' in b''.join(screen(data)):
            break
    else:
        v.type('q').quiet(.1)
        v.type('y')
    v.wait('goes on')
    v.type(' ')
    v.list()
    return moved


def codes(v):
    """The QR code's squares, in all three kinds of letters, against what the same library draws on the PC."""
    folder, exe = build_riscv.PROGRAMS['QR'][0], os.path.join(WORK.name, 'qr')
    open(exe + '.c', 'w').write('''#include <stdio.h>
#include "qrcodegen.h"
int main(int c, char **v) {
    static uint8_t a[4000], b[4000];
    if (!qrcodegen_encodeText(v[1], a, b, qrcodegen_Ecc_LOW, 1, 6, qrcodegen_Mask_0, true)) return 1;
    for (int y = 0; y < qrcodegen_getSize(b); y++, puts("")) for (int x = 0; x < qrcodegen_getSize(b); x++) putchar(qrcodegen_getModule(b, x, y) ? '#' : '.');
    return 0;
}''')
    subprocess.run(['cc', '-O2', '-I' + folder, '-o', exe, exe + '.c', os.path.join(folder, 'qrcodegen.c')], check=True)
    for text in 'HELLO', 'https://robbbates.github.io/VMH11/', 'z' * 126:
        want = subprocess.run([exe, text], capture_output=True, text=True).stdout.split()
        size = len(want)
        v.type('qr\r').wait('say? ')
        said = v.type(text + '\r').wait('the end', 60) + v.quiet(.1)
        for kind in range(3):
            if kind:
                said = v.type('\t').quiet(.4)
            shown = screen(said[said.rindex(b'\x1b[2J'):])
            if kind == 2:
                if size > 22:
                    assert b'Too large' in b''.join(shown)
                    continue
                got = [''.join({b'##': '.', b'  ': '#'}[row[2 * x + 4:2 * x + 6]] for x in range(size)) for row in shown[1:1 + size]]
            else:
                upper, lower, both = ((0xDF, 0xDC, 0xDB), (0x95, 0xA2, 0xA0))[kind]
                edge = min(4, (48 - size) // 2)
                half = [''.join('.' if x in (which, both) else '#' for x in row[:size + 2 * edge]) for row in shown for which in (upper, lower)]
                got = [row[edge:-edge] for row in half[edge:edge + size]]
                assert all(set(row) == {'.'} for row in half[:edge] + half[edge + size:min(48, size + 2 * edge)]), 'its border is not light'
            assert got == want, '\n'.join(got)
        v.type('\r').wait('goes on')
        v.type(' ')
        v.list()


def a_zip():
    """A .ZIP with a file of each kind, and what has to come out of it."""
    dice, whole = random.Random(2), io.BytesIO()
    noise = lambda n: bytes(dice.randrange(256) for _ in range(n))
    inside = {'sub/lisp.md': open(os.path.join(HERE, '..', 'docs', 'lisp.md'), 'rb').read()[:50000], 'a long name.text': b'x' * 40000, 'noise.dat': noise(3000), 'little.c': b'int a;\n', 'empty': b''}
    with zipfile.ZipFile(whole, 'w', zipfile.ZIP_DEFLATED) as z:
        z.mkdir('sub')
        for name, data in inside.items():
            z.writestr(name, data)
        z.writestr(zipfile.ZipInfo('stored.bin'), noise(2000))
        z.writestr('huge', bytes(140000))
        z.comment = b'a remark'
        inside['stored.bin'] = z.read('stored.bin')
    return whole.getvalue(), {n: inside[k] for n, k in (('LISP.MD', 'sub/lisp.md'), ('ALONGNAM.TEX', 'a long name.text'), ('NOISE.DAT', 'noise.dat'), ('LITTLE.C', 'little.c'), ('EMPTY', 'empty'), ('STORED.BIN', 'stored.bin'))}


def unzip(v, out):
    said = v.run('unzip t.zip list')
    assert '7 files\n' in said and 'sub/lisp.md' in said, said
    began = v.steps
    said = v.run('unzip t.zip')
    took = (v.steps - began) / harness_talk.CLOCK
    assert '6 of 7 files are on the card' in said and 'too long: the card has room for 128K' in said, said
    v.type('unzip t.zip\r').wait('Write over it?')
    v.type('n').wait('Write over it?')
    assert said.count('good') == 6 and v.type('a').wait('goes on').decode().count('good') == 5
    v.type(' ')
    v.list()
    for name, says in ('half.zip', 'no .ZIP'), ('qr.rv', 'no .ZIP'), ('none.zip', 'No none.zip'):
        said = v.run('unzip ' + name)
        assert says in said, said
    return took


def unzip_bad(v):
    """One byte of the first file is wrong: that file is not left on the card, and the others come out."""
    v.type('unzip bad.zip\r').wait('Write over it?')
    said = v.type('a').wait('goes on', 300).decode()
    assert said.count('damaged') == 1 and said.count('good') == 5, said


def todo(v):
    assert 'Nothing to do!' in v.run('todo')
    for n, what in enumerate(('buy a battery', 'sleep', 'solder U7'), 1):
        assert f'Number {n}\n' in v.run('todo ' + what)
    assert 'Done: sleep\n' in v.run('todo -2') and 'There is no line 3\n' in v.run('todo -3')
    assert '  1  buy a battery\n  2  solder U7\n\nEnded' in v.run('todo')


def c4(v):
    """C4 compiles here, and what it says to a mistake."""
    assert v.run('c4 fib') == ended('610 ok\n', 3)
    assert '4: semicolon expected' in v.run('c4 err.c') and 'could not open(nothing)' in v.run('c4 nothing') and 'no more room for code' in v.run('c4 long')
    v.type('c4\r')                                                      # without a name it shows what there is, and asks
    said = v.wait('ends this: ').decode()
    assert 'NIM.C' in said and 'FIB.C' in said and '.RV' not in said, said
    v.type('nim\r')
    _nim(v)
    v.type('nim.c\r')                                                   # and from the list, by its own name
    _nim(v)
    assert v.run('fib.c') == ended('610 ok\n', 3)


def _nim(v):
    for _ in range(30):
        said = v.wait('take? ' if _ == 0 else '\n', 30) + v.quiet(.5)
        if b'goes on' in said:
            break
        v.type('1')
    assert b'You win' in said or b'I have the last' in v.said + v.before + said
    v.type(' ')
    v.list()


def programs():
    """Every program of tools/build_riscv.py, used."""
    whole, out = a_zip()
    bad = bytearray(whole)
    bad[1000] ^= 1
    files = {n + '.RV': open(build_riscv.rv(n), 'rb').read() for n in build_riscv.PROGRAMS}
    files.update({'T.ZIP': whole, 'BAD.ZIP': bytes(bad), 'HALF.ZIP': whole[:20000], 'NIM.C': build_riscv.text(build_riscv.NIM)})
    files.update({'FIB.C': b'/* two lines\r\n of remarks */\r\nint fib(int n) { if (n < 2) return n; return fib(n-1) + fib(n-2); }\r\nint main() { printf("%d %s\\n", fib(15), "ok"); return 3; }\r\n',
                  'ERR.C': b'int main() {\r\n int i;\r\n i = 3\r\n return i; }\r\n', 'LONG.C': b'int main() { int a; a = 1;\r\n' + b'a=a*2+3-(a&7);\r\n' * 400 + b'return 0; }\r\n'})
    v = Board(files)
    v.list()
    moved = game(v)
    codes(v)
    todo(v)
    c4(v)
    took = unzip(v, out)
    v.quiet(.1)
    c = v.off()
    for name, data in out.items():
        assert c.read(name.encode(), 'C') == data, name + ' came out of the .ZIP with other bytes'
    v = Board({'UNZIP.RV': files['UNZIP.RV'], 'BAD.ZIP': files['BAD.ZIP'], 'LISP.MD': b'old'})
    v.list()
    unzip_bad(v)
    left = {n.decode() for _, n, _ in v.off().files('C')}
    assert left == {'UNZIP.RV', 'BAD.ZIP', *out} - {'LISP.MD'}, left
    assert c.read(b'TODO.TXT', 'C') == b'buy a battery\r\nsolder U7\r\n'
    return f'{len(build_riscv.PROGRAMS)} programs are used. 2048 moved {moved} times, and {sum(map(len, out.values())):,} bytes came out of a .ZIP in {took:.0f} seconds'


PARTS = {'library': library, 'gcc': gcc, 'wrong': wrong, 'rom': rom, 'programs': programs, 'help': help, 'card': cards, 'banks': banks, 'xmodem': xmodem}
if __name__ == '__main__':
    for what in sys.argv[1:] or PARTS:
        began = time.time()
        says = PARTS[what]()
        print(f'{what:10}{says} ({time.time() - began:.0f} s)', flush=True)
