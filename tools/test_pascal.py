#!/usr/bin/env python3
"""The UCSD p-System in ROM bank 3: pascal.bin in the machine's model, with its strict card.

    python3 tools/test_pascal.py                everything, several tests at a time: about a minute
    python3 tools/test_pascal.py NAME ...       some of the tests: their names are at the end of this file
    python3 tools/test_pascal.py speed          the numbers in docs/pascal.md

It needs a C compiler and nothing else.

Nearly every run of the ROM is held against a second p-machine, tools/pmachine.c, after each p-code (tools/pascal_bench.c says how):
the program counter, the stack, the frames, what was stored, all of RAM, what was printed, and at the end the card. That one was
written from the p-System's manual and its sources, and not from the ROM. But one person wrote both, and can have read a thing wrongly
twice. So what the eleven programs in banks/languages/pascal/psystem/test/ print is kept too, in banks/languages/pascal/psystem/test/results/. Peter Miller's ucsd-psystem-vm, a
third machine, printed the same; docs/maintaining.md lists where it did not, and why.

Where a card is pulled out or refuses a sector the second machine can't follow. Those runs are judged by what is on the
screen and on the card afterwards.
"""
import concurrent.futures
import contextlib
import io
import json
import multiprocessing
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import build_psystem                                    # noqa: E402
import card as cardfile                                 # noqa: E402
import places                                             # noqa: E402
import psystem                                          # noqa: E402
import steps                                            # noqa: E402

P = places.PSYSTEM
T = os.path.join(P, 'test')
B = os.path.join(P, 'build')
ROM = places.rom('pascal')
BENCH = os.path.join(B, 'pascal_bench')
CLOCK = 7372800
PROGRAMS = 'NUMBERS SETS BIGSETS STRINGS PACK REALS CALLS HEAP FILES SEGMENTS ERRORS'.split()
OURS = 'SIEVE QUEENS WORDS LIFE BENCH'.split()
TEGA = 'ACEYDUCEY AMAZING ANKA BAA BASEBALL BAT BLACKJACK'.split()      # Poya Lo's games
CELLS = 'EP IPL IPH ML MH GL GH SPL SPH NPL NPH SGL SGH JTL JTH QIN QOUT FUNON E0 CONIN2 NOCARD3 SOON1'.split()
COMMAND = 'Command: E(dit, R(un, F(ile, C(omp, L(ink, X(ecute, A(ssem, D(ebug,? [II.0]'
ETX, ESC, UP, DOWN, RIGHT, LEFT = '\x03', '\x1b', '\x1b[A', '\x1b[B', '\x1b[C', '\x1b[D'
REST, POWER, RESET, OUT, IN, REFUSE, TAKE = '\xf8', '\xff', '\xfe', '\xf7', '\xf6', '\xf5', '\xf4'       # (not keys: tools/pascal_bench.c)


class Failed(Exception):
    pass


def fail(what):
    raise Failed(what)


def passed(what):
    print('ok   ', what)


def built():
    os.makedirs(B, exist_ok=True)
    src = [os.path.join(HERE, f) for f in ('pascal_bench.c', 'pmachine.c', 'model.c')] + [steps.write_header()]
    if not os.path.exists(BENCH) or os.path.getmtime(BENCH) < max(map(os.path.getmtime, src)):
        done = subprocess.run(['cc', '-O2', '-w', '-o', BENCH, src[0], '-lm'], capture_output=True, text=True)
        if done.returncode:
            raise SystemExit(done.stderr)
    asm = [ROM + '.asm', places.rom('sd.asm'), os.path.join(HERE, 'asm.py')]
    if not os.path.exists(ROM + '.json') or os.path.getmtime(ROM + '.json') < max(map(os.path.getmtime, asm)):
        done = subprocess.run([sys.executable, asm[2], asm[0]], capture_output=True, text=True)
        if done.returncode:
            raise SystemExit(done.stdout + done.stderr)
    made = json.load(open(ROM + '.json'))
    open(os.path.join(B, 'pascal.cfg'), 'w').write(''.join(f'{k}={made["symbols"][k]}\n' for k in CELLS))
    open(os.path.join(B, 'pascal.watch'), 'w').write(''.join(line + '\n' for line in made['watch']))


# ---------------------------------------------------------------- the card
class Card(cardfile.Card):
    """A card whose image is a file with holes: 160 MB, and next to nothing on it."""

    @classmethod
    def load(cls, path):
        card = cls()
        with open(path, 'rb') as f:
            end, at = f.seek(0, 2), 0
            while at < end:
                try:
                    at = f.seek(at, os.SEEK_DATA)
                except OSError:
                    break
                hole = f.seek(at, os.SEEK_HOLE)
                f.seek(at - at % 512)
                for n in range(at // 512, -(-hole // 512)):
                    s = f.read(512)
                    if any(s):
                        card.sectors[n] = bytearray(s.ljust(512, b'\0'))
                at = hole
        return card

    def save(self, path):
        with open(path, 'wb') as f:
            for n, s in sorted(self.sectors.items()):
                f.seek(n * 512)
                f.write(s)

    def unit(self, n):
        return psystem.Volume(self, n)


def volume(name):
    return open(os.path.join(P, name), 'rb').read()


def new_card(supplied=False, blocks=2000, files=(), system=True):
    """The p-System on a card, and an empty volume WORK: as unit 9. The system is mended.vol, or with supplied
    system.vol, as it came (banks/languages/pascal/psystem/README.md says why there are two)."""
    card = Card()
    if system:
        card.unit(4).load(volume('system.vol' if supplied else 'mended.vol'))
        card.unit(5).load(volume('utility.vol'))
    if blocks:
        card.unit(9).format('WORK', blocks)
        for name, text in files:
            card.unit(9).add(name, text)
    return card


def program(name):
    return open(os.path.join(T, name + '.TEXT'), 'rb').read()


# ---------------------------------------------------------------- one run
class Run:
    def __init__(self, name, card, keys, alone=False, opts='', seed=1, paste=0, most=4 * 10 ** 9, card_in=True):
        at = os.path.join(B, name)
        env = dict(os.environ, MODEL_WATCH=os.path.join(B, 'pascal.watch'), PASCAL_SEED=str(seed), PASCAL_MAX=str(most))
        if card is not None:
            card.save(at + '.in')
            env.update(MODEL_CARD=at + '.in', MODEL_CARD_OUT=at + '.out', MODEL_CARD_OPTS=opts)
        if alone:
            env['PASCAL_ALONE'] = '1'
        if paste:
            env['PASCAL_PASTE'] = str(paste)
        for old in ('.json', '.out'):
            if os.path.exists(at + old):
                os.remove(at + old)
        done = subprocess.run([BENCH, ROM + '.bin', os.path.join(B, 'pascal.cfg'), at + '.json'], input=keys.encode('latin-1'), env=env,
                              capture_output=True, cwd=B)
        self.name, self.rc, self.err = name, done.returncode, done.stderr.decode('latin-1')
        self.raw = done.stdout.decode('latin-1')
        self.stats = json.load(open(at + '.json')) if os.path.exists(at + '.json') else {}
        self.card = Card.load(at + '.out') if os.path.exists(at + '.out') else None
        for old in ('.in', '.out'):
            if os.path.exists(at + old):
                os.remove(at + old)
        self.text = re.sub(r'\x1b\[[0-9;]*[A-Za-z]', '\n', self.raw).replace('\r\n', '\n').replace('\x07', '')

    def ok(self, all_=True):
        """The ROM and the second machine agreed all the way, no cell was overwritten, and the card has nothing to say."""
        s = self.stats
        if self.rc or s.get('ended') != 'needkey' or s['faults'] or s['cardwrong'] or s['lost'] or (all_ and s['checked'] != s['codes']):
            fail(f'{self.name}: {self.rc} {s} {self.err[-1500:]}')
        return self

    def screen(self):
        """What the terminal shows at the end: 24 lines."""
        rows, x, y, i = [[' '] * 80 for _ in range(24)], 0, 0, 0
        t = self.raw
        while i < len(t):
            c = t[i]
            i += 1
            m = re.match(r'\[([0-9;]*)([A-Za-z])', t[i:i + 12]) if c == '\x1b' else None
            if m:
                i += m.end()
                n = [int(v) if v else 1 for v in m[1].split(';')] if m[1] else []
                if m[2] == 'H':
                    y, x = (n + [1, 1])[0] - 1 if n else 0, (n + [1, 1])[1] - 1 if n else 0
                elif m[2] == 'J':
                    rows[y][x:] = [' '] * (80 - x)
                    rows[y + 1:] = [[' '] * 80 for _ in range(23 - y)]
                elif m[2] == 'K':
                    rows[y][x:] = [' '] * (80 - x)
                elif m[2] in 'ABCD':
                    k = n[0] if n else 1
                    x, y = x + k * (m[2] == 'C') - k * (m[2] == 'D'), y + k * (m[2] == 'B') - k * (m[2] == 'A')
                else:
                    fail(f'{self.name}: the terminal was sent ESC {m[0]}')
            elif c == '\r':
                x = 0
            elif c == '\n':
                y += 1
            elif c == '\b':
                x -= x > 0
            elif c >= ' ':
                rows[y][min(x, 79)] = c
                x += 1
            x, y = min(max(x, 0), 80), max(y, 0)
            if y > 23:
                rows, y = rows[1:] + [[' '] * 80], 23
        return [''.join(r).rstrip() for r in rows]


def compile_(name):
    return f'FP#9:\rQC{name}\r{name}\r'


# ---------------------------------------------------------------- the tests
def test_layout():
    """What the assembler can't know: that the functions end before the heap starts, and that page 0 is left alone."""
    n = json.load(open(ROM + '.json'))['symbols']
    if n['FUNSEND'] > n['HEAP'] or n['SYSCOM'] < 256:
        fail(f'layout: the functions end at ${n["FUNSEND"]:04X}, the heap starts at ${n["HEAP"]:04X}, SYSCOM is at ${n["SYSCOM"]:04X}')
    passed('where things are in RAM: page 0 is free, and the functions end before the heap')


def test_program(name):
    """A program of banks/languages/pascal/psystem/test/ is compiled and run, and prints what is in banks/languages/pascal/psystem/test/results/."""
    c = Run(name + '-c', new_card(files=[(name + '.TEXT', program(name))]), compile_('#9:' + name), seed=3).ok()
    if 'lines\n' not in c.text or 'error' in c.text:
        fail(f'{name} was not compiled: {c.text[-600:]}')
    keys = ''.join(f'X#9:{name}\r{k} ' for k in 'ABCDEFGHIJKLN') if name == 'ERRORS' else f'X#9:{name}\r '
    r = Run(name + '-r', c.card, keys, seed=5).ok()
    said = r.text[r.text.index('Execute what file? ') + 19:]
    path = os.path.join(T, 'results', name + '.txt')
    if os.environ.get('KEEP') == name:                  # (after the results were looked at)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, 'w').write(said)
    if open(path).read() != said:
        fail(f'{name} printed something else than banks/languages/pascal/psystem/test/results/{name}.txt: {said[:3000]}')
    if name == 'REALS' and max(r.stats['worst']) > 2:
        fail(f'REALS: SIN to SQRT are off by {r.stats["worst"]} units in the last place')
    more = '. SIN, COS, LOG, ATAN, LN, EXP, SQRT: off by at most ' + ', '.join(map(str, r.stats['worst'])) + ' units in the last place' if name == 'REALS' else ''
    passed(f'{name}: compiled, {c.stats["codes"]:,} p-codes, and run, {r.stats["codes"]:,}. Each did what the second machine did{more}')


def test_programs():
    """The programs in banks/languages/pascal/programs."""
    all_ = OURS + TEGA
    files = [(n + '.TEXT', open(os.path.join(places.programs('pascal'), n + '.TEXT'), 'rb').read()) for n in all_]
    c = Run('programs-c', new_card(files=files), 'FP#9:\rQ' + ''.join(f'C{n}\r{n}\r' for n in all_)).ok()
    r = Run('programs-r', c.card, 'FP#9:\rQXQUEENS\rXWORDS\rWORDS.TEXT\rXLIFE\r3\rXSIEVE\rXBENCH\r'
            'XACEYDUCEY\r77\r50\r-1\rXAMAZING\r5\r20 20\rXANKA\r3\r\r1\r4\r0\r0\rXBAA\r5\r123\r456\r\rXBASEBALL\r123\r'
            'XBAT\r9\r1\r\rXBLACKJACK\r2\r42\r10\r20\rS\rS\r\r').ok()
    for want in ('\n92 WAYS', '79 lines, 256 words, 90 different', 'LIFE  TURN 3', '\n1899 PRIMES', 'THIS IS LINE 100\n', 'Sorry, you lose.', 'I  I     I        I        I        I           I        I  I',
                 '#### P2,T1 .. > 5', '0A 2B', 'H  1  2  0  0  0  1  0  0  2  6 14  2  2  0', '21 objects\nI take 1\n', 'Dealer\'s total = -30'):
        if want not in r.text:
            fail(f'programs: {want!r} did not come: {r.text[-1500:]!r}')
    # what the compiler made of them is kept beside them, for the simulator page's card
    changed = []
    for n in all_:
        kept, made = os.path.join(places.programs('pascal'), n + '.CODE'), c.card.unit(9).read(n + '.CODE')
        if not os.path.exists(kept) or open(kept, 'rb').read() != made:
            open(kept, 'wb').write(made)
            changed.append(n + '.CODE')
    if changed:
        fail(f'programs: in banks/languages/pascal/programs, {" ".join(changed)} was not what the compiler makes of its .TEXT. It is now: commit it, and build the simulator page again')
    passed(f'the programs in banks/languages/pascal/programs are compiled and run: {r.stats["codes"]:,} p-codes. Each did what the second machine did')


def test_link():
    """The volume as it was supplied: a program that prints and reads reals is linked by hand, with REALS.CODE (banks/languages/pascal/psystem/README.md)."""
    source = b"""PROGRAM R;\nVAR X: REAL;\nBEGIN\n  X := 2;\n  WRITELN(SQRT(X));\n  WRITELN(X / 3:10:4, -1.5E20);\n  READLN(X); WRITELN(X * 2:8:2)\nEND.\n"""
    card = new_card(supplied=True, files=[('R.TEXT', source)])
    card.unit(5).write('REALS.CODE', open(os.path.join(P, 'REALS.CODE'), 'rb').read())
    r = Run('link', card, 'FG#9:R\rQC' + 'L\r#5:REALS\r\r\r*SYSTEM.WRK.CODE\r' + 'R12.25\r' + 'FSYQX#9:R\r-7E-3\r').ok()
    for want in ('Copying proc FWRITERE', '\n 1.41421\n    0.6667-1.50000E20\n12.25\n   24.50\n', '\n-7E-3\n   -0.01\n'):
        if want not in r.text:
            fail(f'link: {want!r} did not come: {r.text[-900:]!r}')
    passed('on the supplied volume a program that prints and reads reals is linked by hand with REALS.CODE, runs, and is filed')


def pas(name, head, *lines):
    return name + '.TEXT', '\n'.join([f'PROGRAM {name};', head, 'BEGIN', *lines, 'END.', '']).encode()


# Programs for R(un on mended.vol: their text, is it linked, what is typed for it, and what it prints
RUNS = {
    # reals: printed in every form, read from the keys, worked out
    'RL': (pas('RL', 'VAR X, Y: REAL; I: INTEGER;', "  X := 2; WRITELN(SQRT(X)); WRITELN(X / 3:10:4, -1.5E20);", "  FOR I := 1 TO 3 DO WRITELN(I, 1 / I:8:3);",
               "  READLN(X, Y); WRITELN(X * Y:8:2)"), True, '12.25 -2\r', '\n 1.41421\n    0.6667-1.50000E20\n1   1.000\n2   0.500\n3   0.333\n12.25 -2\n  -24.50\n'),
    # reals in a SEGMENT PROCEDURE, which is a segment of its own that the linker has to take along
    'SG': (pas('SG', 'SEGMENT PROCEDURE S(X: REAL); BEGIN WRITELN(X:7:3) END; PROCEDURE P(X: REAL); BEGIN WRITELN(X:9:1) END;', '  S(2.5); P(1000); S(-0.125)'),
           True, '', '\n  2.500\n   1000.0\n -0.125\n'),
    # several files at once, in the program and in a procedure, and no reals
    'FL': (pas('FL', 'VAR A, B, C: TEXT; N: FILE OF INTEGER; S: STRING; I, J: INTEGER;\n'
               "PROCEDURE COPYIT; VAR F, G: TEXT; T: STRING; BEGIN RESET(F, '#9:A.TEXT'); REWRITE(G, '#9:D.TEXT[8]');\n"
               "  WHILE NOT EOF(F) DO BEGIN READLN(F, T); WRITELN(G, T, '!') END; CLOSE(F); CLOSE(G, LOCK) END;",
               "  REWRITE(A, '#9:A.TEXT[8]'); REWRITE(B, '#9:B.TEXT[8]'); REWRITE(N, '#9:N.DATA[8]');",
               "  FOR I := 1 TO 20 DO BEGIN WRITELN(A, 'A', I); WRITELN(B, 'B', I * I); N^ := I * 3; PUT(N) END;",
               '  CLOSE(A, LOCK); CLOSE(B, LOCK); CLOSE(N, LOCK); COPYIT;',
               "  RESET(C, '#9:D.TEXT'); RESET(B, '#9:B.TEXT'); RESET(N, '#9:N.DATA'); J := 0;",
               "  WHILE NOT EOF(N) DO BEGIN READLN(C, S); WRITE(S); READLN(B, S); WRITE(S, ' '); J := J + N^; GET(N) END; WRITELN; WRITELN(J)"),
           False, '', '\n' + ''.join(f'A{i}!B{i * i} ' for i in range(1, 21)) + '\n630\n'),
    # several files with reals written to them and read from them
    'FR': (pas('FR', 'VAR A, B: TEXT; N: FILE OF REAL; X, Y, S: REAL; I: INTEGER;',
               "  REWRITE(A, '#9:X.TEXT[8]'); REWRITE(B, '#9:Y.TEXT[8]'); REWRITE(N, '#9:R.DATA[8]');",
               '  FOR I := 1 TO 10 DO BEGIN WRITELN(A, I / 4:8:2); WRITELN(B, I * 1.0E3); N^ := I / 8; PUT(N) END;',
               "  CLOSE(A, LOCK); CLOSE(B, LOCK); CLOSE(N, LOCK); RESET(A, '#9:X.TEXT'); RESET(B, '#9:Y.TEXT'); RESET(N, '#9:R.DATA'); S := 0;",
               '  FOR I := 1 TO 10 DO BEGIN READLN(A, X); READLN(B, Y); S := S + X * 4 + Y / 1000 + N^; GET(N) END; WRITELN(S:9:3)'),
           True, '', '\n  116.875\n'),
    # neither. And reals that are only worked with need no linking
    'NO': (pas('NO', 'VAR I, J: INTEGER;', "  J := 0; FOR I := 1 TO 10 DO J := J + I; WRITELN('SUM ', J, TRUNC(SQRT(J) * 100):6)"), False, '', '\nSUM 55   741\n'),
}


def test_run(name):
    """R(un on the mended volume: it links a program that needs it, by itself and once, and leaves the others alone. Then it is filed, and runs after the power was off."""
    (file, text), links, typed, prints = RUNS[name]
    r = Run('run-' + name, new_card(files=[(file, text)]), f'FG#9:{name}\rQR{typed}R{typed}FSYQ' + POWER + f'X#9:{name}\r{typed}').ok()
    if r.text.count(prints) != 3 or r.text.count('Linking...') != links or r.text.count('Compiling...') != 1 or 'undefined' in r.text:
        fail(f'run-{name}: {r.text[-2500:]!r}')
    passed(f'R on {name}: ' + ('compiled, linked by itself, run' if links else 'compiled and run, with no linker') + ', run again without either, filed, and run after the power was off')


def test_mended():
    """banks/languages/pascal/psystem/mended.vol is what tools/build_psystem.py makes, and only three files of it are not the supplied ones. What L(ink and X(ecute say there. And X(ecute
    does no harm to a program with a mark that the system does not know, as later libraries have: the change in SYSTEM.PASCAL has to be whole for that."""
    if volume('mended.vol') != build_psystem.mended():
        fail('mended: mended.vol is not what tools/build_psystem.py makes')
    old, new = (new_card(supplied=s).unit(4) for s in (True, False))
    differ = sorted(f[0] for f in old.files() if old.read(f[0]) != new.read(f[0]))
    if differ != ['SYSTEM.COMPILER', 'SYSTEM.LIBRARY', 'SYSTEM.PASCAL'] or len(old.files()) != len(new.files()):
        fail(f'mended: {differ}')
    file, text = RUNS['RL'][0]
    r = Run('mended', new_card(files=[(file, text), ('HEAP.TEXT', program('HEAP'))]),
            'C#9:RL\r#9:RL\rX#9:RL\rL#9:RL\r*\r\r\r#9:RL.CODE\rX#9:RL\r3 4\rC#9:HEAP\r#9:HEAP\r').ok()
    if 'Must L(ink first' not in r.text or '\n   12.00\n' not in r.text:
        fail(f'mended: {r.text[-2500:]!r}')
    code = bytearray(r.card.unit(9).read('HEAP.CODE'))
    code[200] = 6                                       # the mark of segment 4
    r.card.unit(9).write('HEAP.CODE', bytes(code))
    said = [r.text[r.text.index('Execute what file? #9:HEAP'):] for r in [Run('mended', r.card, 'X#9:HEAP\r ').ok()] if r.card.unit(9).read('HEAP.CODE')[512:] == code[512:]]
    if not said or '*STK OFLOW*' not in said[0]:        # (which is how HEAP ends)
        fail(f'mended: a program with an unknown mark: {said}')
    passed('mended.vol is what its tool makes of the supplied files. X says that a program has to be linked, L does it with *, and an unknown mark costs a program nothing')


def test_robb():
    """From power-on: E, a program, Q, U, R. Then it is filed, and the power goes off and on."""
    text = "PROGRAM HELLO;\rVAR I: INTEGER;\rBEGIN\r  FOR I := 1 TO 3 DO\rWRITELN('HELLO ',I)\rEND.\r"
    keys = 'E\rI' + text + ETX + 'QUR' + 'FS#9:HELLO\rN' + 'L#9:\rQ' + POWER + 'X#9:HELLO\r' + 'E' + 'QE'
    r = Run('robb', new_card(), keys).ok()
    if r.text.count('HELLO 1\nHELLO 2\nHELLO 3\n') != 2:
        fail(f'robb: {r.text[-2500:]}')
    files = [f[0] for f in r.card.unit(9).files()]
    if files != ['HELLO.TEXT', 'HELLO.CODE']:
        fail(f'robb: on the volume there is {files}')
    passed('a program is typed in the editor, compiled by R(un, runs, is filed, and runs again after the power was off')


def test_editor():
    """Arrow keys, insert, delete, exchange, find and replace, copy, a jump and a page: held against the second machine, and the text that comes out."""
    lines = [f'LINE {i:02} OF THE TEXT' for i in range(1, 41)]
    card = new_card(files=[('T.TEXT', '\n'.join(lines).encode() + b'\n')])
    keys = ('E#9:T\r' + DOWN * 3 + RIGHT * 5 + 'XZZ' + ETX                       # line 4: LINE ZZ
            + DOWN + 'D' + RIGHT * 3 + ETX                                       # line 5 loses three letters
            + UP * 2 + LEFT * 2 + 'IMORE \b\b, ' + ETX                           # and typed, with two taken back
            + 'JE' + UP * 2 + 'P' + 'JB' + '/F/ZZ/' + 'JB' + '2R/OF//--/' + 'JB' + 'QW#9:U\rE')
    r = Run('editor', card, keys).ok()
    got = r.card.unit(9).take('U.TEXT').decode().split('\n')[:-1]
    want = open(os.path.join(T, 'results', 'editor.txt')).read().split('\n')[:-1] if 'KEEP' not in os.environ else got
    if os.environ.get('KEEP') == 'editor':
        open(os.path.join(T, 'results', 'editor.txt'), 'w').write('\n'.join(got) + '\n')
    if got != want:
        fail(f'editor: {got}')
    passed('the editor: arrow keys, insert, delete, exchange, find, replace, jump. The text that it writes is right')


def test_itself():
    """The compiler compiles itself, from compiler.vol, and comes out as it was."""
    card = new_card(blocks=0)
    card.unit(9).load(volume('compiler.vol'))
    r = Run('itself', card, compile_('#9:MAIN').replace('\r#9:MAIN\r', '\r#9:COMP\r').replace('C#9:COMP', 'C#9:MAIN')).ok()
    if r.card.unit(9).read('COMP.CODE') != r.card.unit(9).read('SYSTEM.COMPILER'):
        fail('itself: the compiler that the compiler made of itself is another one')
    s = r.stats
    passed(f'the compiler compiles itself, 6,577 lines, and comes out the same to the byte: {s["codes"]:,} p-codes, each held against the second machine. '
           f'{s["steps"]:,} steps, {s["steps"] / CLOCK / 60:.1f} minutes, {6577 / (s["steps"] / CLOCK / 60):,.0f} lines a minute')


def test_cards():
    """Slow cards, old cards, other junk in RAM at power-on."""
    card = new_card(files=[('HEAP.TEXT', program('HEAP'))])
    for opts in ('tok=400,busy=3000', 'ncr=8', 'ncr=3,tries=60', 'ncr=0,tok=0,busy=0'):
        r = Run('cards', card, compile_('#9:HEAP'), opts=opts, seed=len(opts)).ok()
        if '14 lines' not in r.text:
            fail(f'cards: with {opts}: {r.text[-300:]}')
    passed('a program is compiled with four other kinds of card, and other junk in RAM each time')


def test_nocard():
    for name, card, keys, opts, want in (
            ('none', new_card(), IN + ' ', 'out=1', 'Card?'), ('empty', Card(), OUT + IN + ' ', '', 'Card?|No SYSTEM.PASCAL'),
            ('nosystem', new_card(system=False), ' ', '', 'Card?|No SYSTEM.PASCAL')):
        r = Run('nocard-' + name, card, keys, alone=True, opts=opts, most=3 * 10 ** 8)
        if r.rc or r.stats.get('ended') != 'needkey' or not re.search(want.replace('?', r'\?'), r.text) or (COMMAND in r.text) != (name == 'none'):
            fail(f'nocard: {name}: {r.rc} {r.stats} {r.text[-400:]!r}')
    passed('started with no card, with an empty one, and with one that has no system on it: it says so and waits. With the card put in and a key pressed it starts')


def test_pulled():
    """The card is pulled out at some moments of a compilation, some in the middle of a read, some of a write. The system says what is wrong. What was on
    the card before is there afterwards, and with the card back the machine starts again."""
    card = new_card(files=[('HEAP.TEXT', program('HEAP')), ('CALLS.TEXT', program('CALLS'))])
    before = card.unit(9).take('CALLS.TEXT')
    keys = compile_('#9:HEAP')
    whole = Run('pulled', card, keys, alone=True)
    started = Run('pulled', card, '', alone=True).stats['clocks']
    end = whole.stats['clocks']
    # the last writes are what is dangerous: the code file, and then the directory
    moments = [int(started + (end - started) * (i + 0.37) / 16) for i in range(16)] + [end - k * 1031 for k in range(1, 25)]

    def pulled(at):
        return at, Run(f'pulled-{at}', card, keys + ' ' * 20 + RESET + IN + ' ' * 3, alone=True, opts=f'pull={at}', most=4 * 10 ** 8)
    with concurrent.futures.ThreadPoolExecutor(2) as pool:
        runs = list(pool.map(pulled, moments))
    said = set()
    for at, r in runs:
        if r.rc or r.stats.get('ended') != 'needkey' or r.stats['faults'] or COMMAND not in r.text[-400:]:
            fail(f'pulled at clock {at}: {r.rc} {r.stats} {r.err[-300:]} {r.text[-600:]!r}')
        said |= set(re.findall(r'IO error: [a-z ]*|Card\?|not found|No file [^\n]*|Can.t find[^\n]*|error reading[^\n]*', r.text))
        v = r.card.unit(9)
        if not v.there() or v.take('CALLS.TEXT') != before or v.take('HEAP.TEXT') != card.unit(9).take('HEAP.TEXT'):
            fail(f'pulled at clock {at}: the volume was harmed: {v.listing() if v.there() else "no directory"}')
    if not said:
        fail('pulled: nobody said anything')
    passed(f'the card pulled out at {len(moments)} moments of a compilation, reading and writing. It says so ({", ".join(sorted(said))}), '
           'what was on the card is still there, and with the card back it starts again')


def test_refused():
    """A card that refuses to be written to, and a sector that is lost, from inside a program."""
    card = new_card(files=[('HEAP.TEXT', program('HEAP'))])
    r = Run('refused', card, 'FP#9:\rQ' + REFUSE + 'C#9:HEAP\r#9:HEAP\r' + ' ' * 6 + TAKE + 'X\r' + 'C#9:HEAP\r#9:HEAP\r', alone=True, most=10 ** 9)
    names = [f[0] for f in r.card.unit(9).files()]
    if r.rc or r.stats['ended'] != 'needkey' or not re.search(r"Can't open #9:HEAP.CODE", r.text) or names != ['HEAP.TEXT', 'HEAP.CODE']:
        fail(f'refused: {r.rc} {r.stats} {names} {r.text[-900:]!r}')
    passed('a card that refuses every sector: the system says so, and when it takes them again the next compilation is stored')


def test_full():
    """The filer copies a file onto the same volume, onto another, and onto a full one. A unit that has no volume."""
    r = Run('copy', new_card(files=[('CALLS.TEXT', program('CALLS'))]), 'FT#9:CALLS.TEXT\r#9:AGAIN.TEXT\r T#9:=\r#5:=\r')
    r.ok()
    if any(r.card.unit(u).take(n) != program('CALLS') for u, n in ((9, 'AGAIN.TEXT'), (5, 'AGAIN.TEXT'), (5, 'CALLS.TEXT'))):
        fail(f'full: copying: {r.text[-900:]!r}')
    card = new_card(blocks=20, files=[('HEAP.TEXT', program('HEAP'))])
    v = card.unit(9)
    v.write('FILL.DATA', b'x' * 512 * (v.blocks - v.files()[-1][2]))
    r = Run('full', card, 'C#9:HEAP\r#9:HEAP\r ' + 'FT#9:HEAP.TEXT\r#9:MORE.TEXT\r L#9:\rL#11:\rL#6:\rQX#12:NOTHING\r').ok()
    if [f[0] for f in r.card.unit(9).files()] != ['HEAP.TEXT', 'FILL.DATA']:
        fail(f'full: {r.card.unit(9).listing()}')
    for want in ('Insert destination disk', 'No room on vol', 'No directory on vol', 'Bad unit number', 'No file #12:NOTHING.CODE'):
        if want.lower() not in r.text.lower():
            fail(f'full: nobody said {want}: {r.text[-1500:]!r}')
    passed('a full volume: "No room on vol", and it stays as it was. A unit with no volume: "No directory on vol"')


def test_keys():
    """^S stops what is printed and starts it again, ^F drops it until a key is read, ^@ breaks a program off, and keys typed ahead are kept."""
    src = b"PROGRAM P;\nVAR I: INTEGER;\nBEGIN\n  FOR I := 1 TO 400 DO WRITELN('NUMBER ',I);\n  WRITELN('LAST')\nEND.\n"
    r = Run('keys', new_card(files=[('P.TEXT', src)]), compile_('#9:P') + 'X#9:P\r').ok()
    card = r.card
    # typed ahead at the line's full speed, long before the system asks for them. No second machine: when a key comes is not its affair
    r = Run('ahead', card, 'X#9:P\rX#9:P\rFL#9:\rQ', alone=True, paste=1)
    if r.text.count('NUMBER 400\nLAST') != 2 or 'WORK:' not in r.text:
        fail(f'keys: typed ahead: {r.text[-900:]!r}')
    r = Run('break', card, 'X#9:P\r' + REST * 2 + '\0' + ' ' + 'FL#9:\rQ', alone=True, paste=1)
    if 'Program interrupted by user' not in r.text or 'LAST' in r.text or COMMAND not in r.text[-300:]:
        fail(f'keys: break: {r.text[-900:]!r}')
    r = Run('flush', card, 'X#9:P\r' + REST * 2 + '\x06' + REST * 9 + ' ', alone=True, paste=1)
    if 'NUMBER 1\n' not in r.text or 'LAST' in r.text or COMMAND not in r.text[-300:] or r.stats['ended'] != 'needkey':
        fail(f'keys: flush: {r.text[-900:]!r}')
    r = Run('stop', card, 'X#9:P\r' + REST * 2 + '\x13' + REST * 3 + '\x13', alone=True, paste=1)
    s = Run('stopped', card, 'X#9:P\r' + REST * 2 + '\x13', alone=True, paste=1, most=3 * 10 ** 8)
    if 'LAST' not in r.text or 'NUMBER 1\n' not in s.text or 'LAST' in s.text or s.stats['ended'] != 'budget':
        fail(f'keys: stop: {r.text[-300:]!r} {s.stats} {s.text[-300:]!r}')
    passed('keys typed ahead are kept. ^S holds the printing until the next ^S, ^F drops it, ^@ breaks the program off')


def test_paste():
    """A program pasted into the editor at the line's full speed. The terminal still sends 4 characters after it was told to stop, as USB ones do."""
    body = ''.join(f"  WRITELN('THIS IS LINE {i} OF A LONG PROGRAM'); X := X + {i} * (Y - {i}); (* AND SO ON *)\r" for i in range(1, 61))
    text = 'PROGRAM PASTED;\rVAR X,Y: INTEGER;\rBEGIN\r' + body + 'END.\r'
    r = Run('paste', new_card(), 'E\rSEAF I' + text + ETX + 'QW#9:PASTED\rE', alone=True, paste=4)
    if r.stats.get('ended') != 'needkey' or r.stats['lost']:
        fail(f'paste: {r.stats} {r.text[-500:]!r}')
    got = r.card.unit(9).take('PASTED.TEXT').decode()
    want = text.replace('\r', '\n')
    if [line.strip() for line in got.rstrip().split('\n')] != [line.strip() for line in want.rstrip().split('\n')]:
        fail(f'paste: {got[:1500]!r}')
    passed(f'{len(text):,} characters pasted into the editor at 115,200 baud: none is lost. It takes them in at {len(text) / (r.stats["steps"] / CLOCK):,.0f} a second, start and all')


TESTS = [('layout', test_layout), ('robb', test_robb), ('editor', test_editor), ('itself', test_itself), ('cards', test_cards), ('nocard', test_nocard),
         ('programs', test_programs), ('link', test_link), ('mended', test_mended), ('pulled', test_pulled), ('refused', test_refused), ('full', test_full), ('keys', test_keys), ('paste', test_paste)]
TESTS += [(name.lower(), lambda name=name: test_program(name)) for name in PROGRAMS]
TESTS += [('run-' + name.lower(), lambda name=name: test_run(name)) for name in RUNS]


def one(name):
    """One test, in a process of its own: (its name, what it printed, did it pass)."""
    said, ok = io.StringIO(), True
    with contextlib.redirect_stdout(said):
        try:
            dict(TESTS)[name]()
        except Failed as e:
            ok = False
            print('FAILED', e)
        except Exception as e:
            ok = False
            print('FAILED', name, repr(e))
    return name, said.getvalue(), ok


def speed():
    """The numbers in docs/pascal.md."""
    files = [(n + '.TEXT', open(os.path.join(places.programs('pascal'), n + '.TEXT'), 'rb').read()) for n in OURS]
    ready = Run('speed', new_card(files=files), 'FP#9:\rQ' + ''.join(f'C{n}\r{n}\r' for n in OURS)).ok().card
    source = new_card(blocks=0)
    source.unit(9).load(volume('compiler.vol'))
    whole = Card()
    whole.sectors = {n: bytearray(s) for n, s in source.sectors.items()}
    main_text = source.unit(9).take('MAIN.TEXT')
    assert main_text.count(b'$S+') == 1
    whole.unit(9).delete('MAIN.TEXT')
    whole.unit(9).add('MAIN.TEXT', main_text.replace(b'$S+', b'$S-'))
    itself = compile_('#9:MAIN').replace('\r#9:MAIN\r', '\r#9:COMP\r')
    jobs = {'start': (ready, ''), 'bench': (ready, 'X#9:BENCH\r', 1), 'sieve': (ready, 'X#9:SIEVE\r'), 'queens': (ready, 'X#9:QUEENS\r'),
            'edit': (ready, 'E#9:LIFE\r'), 'life': (ready, 'C#9:LIFE\r#9:LIFE\r'), 'swap': (source, itself), 'whole': (whole, itself)}
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        made = dict(zip(jobs, pool.map(lambda n: Run('speed-' + n, jobs[n][0], jobs[n][1], alone=True, paste=(*jobs[n], 0)[2]), jobs)))
    s = {n: r.stats for n, r in made.items()}
    begin = s['start']['steps']
    secs = {n: (r['steps'] - begin) / CLOCK for n, r in s.items()}
    print(f'from power-on to the command line: {begin / CLOCK:.1f} s')
    for n, what in (('edit', 'the editor, with LIFE.TEXT in it'), ('sieve', 'SIEVE, 10 turns, from X to its end'), ('queens', 'QUEENS, all 92 ways')):
        print(f'{what}: {secs[n]:.1f} s')
    lines = files[OURS.index('LIFE')][1].count(b'\n')
    print(f'compiling LIFE, {lines} lines: {secs["life"]:.1f} s, {lines / secs["life"] * 60:,.0f} lines a minute')
    for n, what in (('swap', 'as its source is'), ('whole', 'with $S- in place of $S+')):
        r = s[n]
        print(f'the compiler, 6,577 lines, compiling itself, {what}: {secs[n]:.0f} s, {6577 / secs[n] * 60:,.0f} lines a minute, {r["read"]:,} sectors, '
              f'{r["codes"]:,} p-codes, {r["codes"] / secs[n]:,.0f} a second')
    r = s['sieve']
    print(f'SIEVE: {(r["codes"] - s["start"]["codes"]) / secs["sieve"]:,.0f} p-codes a second')
    names = re.findall(r'^(\d+ .*?) +(\d+) TIMES', made['bench'].text, re.M)
    marks = s['bench']['marks']
    for (name, times), a, b in zip(names, marks[::2], marks[1::2]):
        print(f'| {name} | {int(times):,} | {(b - a) / CLOCK:.2f} s | {(b - a) / int(times):,.0f} |')


def main(args):
    built()
    if args == ['speed']:
        return speed()
    known = [name for name, _ in TESTS]
    wanted = args or known
    bad = [name for name in wanted if name not in known]
    if bad:
        raise SystemExit(f'no test called {bad[0]}: there are {", ".join(known)}')
    failed, count = [], 0
    wanted = sorted(wanted, key=lambda n: n not in ('programs', 'itself', 'pulled', 'reals', 'paste'))          # (the longest first)
    with multiprocessing.Pool(min(len(wanted), os.cpu_count() or 1)) as pool:
        for name, said, ok in pool.imap_unordered(one, wanted):
            print(said, end='', flush=True)
            count += said.count('ok    ')
            if not ok:
                failed.append(name)
    if failed:
        raise SystemExit(f'{len(failed)} failed: {" ".join(failed)}')
    print(f'{count} passed')


if __name__ == '__main__':
    main(sys.argv[1:])
