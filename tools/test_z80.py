#!/usr/bin/env python3
"""CP/M on a Z80, in ROM bank 9: z80.bin in the machine's model, with its strict card.

    python3 tools/test_z80.py                 everything but ZEXDOC: a few minutes
    python3 tools/test_z80.py zexdoc          ZEXDOC, all of it: 5.8 billion instructions
    python3 tools/test_z80.py NAME ...        some of the tests: their names are at the end of this file
    --clone ../B8Script                       where a clone of github.com/robbbates/B8Script is

Most of it is tools/test_cpm.py itself, with this ROM in place of ROM bank 8's: the same sessions, typed at the same
card, and checked in the same three ways. The reference is another: a Z80 in plain C, tools/z80_ref.h. What is only here:

    fuzz      instructions made up at random, over all the codes, with numbers that are hard on the flags
    prelim    a short test of a Z80 by Frank Cringle, and zexdoc his long one, which has the answers of a real chip.
              They are under the GPL and not kept here: they are fetched from github.com/superzazu/z80 into banks/computers/cpm-disk/ext/
"""
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import places                                             # noqa: E402
import test_cpm as T                                    # noqa: E402
from test_cpm import at_once, both, say                 # noqa: E402

T.B = os.path.join(places.CPM, 'build', 'z80')
T.ROM = places.rom('z80.bin')
T.FLAGS = ['-DZ80']
T.NAMES += ' GO IXL IXH IYL IYH XONE XTWO AONE ATWO XWHICH AWHICH II RTOP N1 N3 M1 M3'


def fetched(*path):
    """A file of the Z80 tests, which are fetched and not kept."""
    there = os.path.join(T.EXT, 'z80')
    if not os.path.isdir(there):
        os.makedirs(T.EXT, exist_ok=True)
        subprocess.run(['git', 'clone', '--depth', '1', 'https://github.com/superzazu/z80', there], check=True)
    return open(os.path.join(there, *path), 'rb').read()


def fuzz():
    """Instructions made up at random: four rows of them, side by side."""
    env = dict(os.environ, MODEL_CARD=os.path.join(T.B, 'card.img'), MODEL_CARD_OUT=os.devnull)

    def one(seed):
        done = subprocess.run([os.path.join(T.B, 'bench'), 'fuzz', T.ROM, os.path.join(T.B, 'rom.cfg'), str(seed), '2500000'],
                              capture_output=True, env=env, text=True)
        assert done.returncode == 0, done.stderr[:3000]
        return done.stdout
    met = {int(out.split(',')[1].split()[0]) for out in at_once(one, range(1, 5))}
    assert met == {1024 - 4 - 1 - 10}, met               # all but the four prefixes, HALT, and the BIOS's calls
    say('fuzz', f'10 million instructions made up at random, over all {met.pop()} codes, each just as the reference has it')


def prelim():
    out, stats, _ = both('prelim', b'PRELIM\r', card=T.image('prelim0.img', with_file('PRELIM.COM', fetched('roms', 'prelim.com'))), budget=4e9)
    assert 'Preliminary tests complete' in out and out.rstrip().endswith('A>'), out
    say('prelim', 'Preliminary tests complete')


def with_file(name, data, drive='A'):
    card = T.build_cpm.card(T.CLONE)
    card.drive(drive).add(name, data)
    return card


def parts():
    """ZEXDOC's 67 parts have nothing to do with each other: it goes through a table of them. So each can run as a program of its
    own, which is ZEXDOC with that one part in the table."""
    whole, table = fetched('roms', 'zexdoc.cim'), 0x13A - 0x100
    tests = [whole[i:i + 2] for i in range(table, table + 134, 2)]
    assert whole[table + 134:table + 136] == bytes(2) and bytes(2) not in tests, 'it is another ZEXDOC'
    card = T.build_cpm.card(T.CLONE)
    for i, part in enumerate(tests):
        card.drive('B').add(f'ZEX{i}.COM', whole[:table] + part + bytes(2) + whole[table + 4:])
    T.image('zex0.img', card)
    return range(len(tests))


def zex(i, rom):
    """One part. Its line, and the counts."""
    out, stats, _ = T.run(f'zex{i}' + ('' if rom else '.ref'), b'B:ZEX%d\r' % i, card='zex0.img', budget=900e9, rom=rom)
    said = [line for line in out.splitlines() if 'OK' in line or 'ERROR' in line]
    print(*said, flush=True)
    assert len(said) == 1 and said[0].endswith('OK') and 'Tests complete' in out, out
    return stats['where']['program']


def zexref():
    """ZEXDOC on the reference: it has the answers of a real chip, so this is a test of tools/z80_ref.h."""
    ran = at_once(lambda i: zex(i, False), parts())
    say('zexref', f'the reference passes all {len(ran)} parts of ZEXDOC: {sum(r[0] for r in ran):,} instructions')


def zexdoc():
    """ZEXDOC on the ROM. The longest parts are first."""
    ran = at_once(lambda i: zex(i, True), sorted(parts(), key=lambda i: i not in LONGEST))
    n, steps, clocks = (sum(r[k] for r in ran) for k in range(3))
    say('zexdoc', f'all {len(ran)} parts: {n:,} instructions, {steps * T.STEP / 3600:.1f} hours on the machine, {clocks / 2e6 / (steps * T.STEP):.2f} of a Z80 at 2 MHz')


# ---------------------------------------------------------------- the software of its own
def own_card(**more):
    return T.build_cpm.card(T.CLONE, z80=True, **more)


def typed(name, keys, card, wants, budget=6e9, gap=1500, **more):
    """A session on the ROM and on the reference alone, with keys given to a program that only asks for them."""
    out, stats, after = both(name, keys, card=card, budget=budget, gap=gap, **more)
    for want in wants:
        assert want in out, f'{name}: no {want!r} in\n{out[-3000:]}'
    return out, stats, after


control = lambda text: bytes(ord(c) & 31 for c in text)
PASCAL = b"""program Sum;
{ all the kinds of thing that a small program has }
type list = array[1..50] of integer;
var a: list; i, j, t: integer; x: real; s: string[20];
procedure Sort(var b: list);
begin
for i := 1 to 49 do for j := i + 1 to 50 do
if b[j] < b[i] then begin t := b[i]; b[i] := b[j]; b[j] := t end;
end;
begin
for i := 1 to 50 do a[i] := (i * 37) mod 101;
Sort(a);
x := 0; for i := 1 to 50 do x := x + sqrt(a[i]);
s := 'sum of roots';
WriteLn(s, ' = ', x:0:5, ' from ', a[1], ' to ', a[50]);
end.
"""


def turbo():
    """Turbo Pascal: edit, compile to memory and run, an error in the source, save, compile to a .COM file, and run that."""
    if not T.build_cpm.turbo():
        return say('turbo', 'NOT RUN: it needs your own TURBO.COM, TURBO.MSG and TURBO.OVR in banks/computers/cpm-disk/ext/turbo/')
    text = PASCAL.replace(b'\n', b'\r')
    wrong = text.replace(b'Sort(a);', b'Sort(q);')
    keys = b'TURBO\r\xfcYWSUM\rE' + text + control('KD') + b'RSOCQCQ\xfcSUM\rTYPE SUM.PAS\r'
    out, stats, card = typed('turbo', keys, T.image('turbo0.img', own_card(with_turbo=True)),
                             ['Terminal: VMH11: ANSI, 80 x 24', 'Compiling  --> A:SUM.COM', '16 lines'])
    line = [line for line in out.splitlines() if 'sum of roots =' in line]
    files = card.drive('A')
    assert len(line) == 2 and line[0] == line[1] and files.files()['SUM.PAS'].split(b'\x1a')[0] == PASCAL.replace(b'\n', b'\r\n'), line
    assert line[0].endswith(answer()), line
    out, stats, card = typed('turbo2', b'TURBO\r\xfcYWBAD\rE' + wrong + control('KD') + b'C\x1b' + control('KD') + b'Q\xfcN',
                             'turbo0.img', ['Error 41: Unknown identifier or syntax error', 'Press <ESC>'])
    say('turbo', f'typed in, compiled to memory and run, saved, compiled to SUM.COM, and run from A>: {line[0].strip()}. '
        'And an unknown name in the source: the editor opens at it')


def answer():
    a = sorted(i * 37 % 101 for i in range(1, 51))
    return f'{sum(x ** 0.5 for x in a):.5f} from {a[0]} to {a[-1]}'


def turboset():
    """TURBOSET makes the same of a TURBO.COM as it came as tools/build_cpm.py does, and leaves another program alone."""
    card = own_card()
    card.drive('A').add('TURBO.COM', T.build_cpm.read('PIP.COM', T.CLONE))
    out, _, after = typed('turboset', b'TURBOSET\rERA TURBO.COM\rTURBOSET\r', T.image('set0.img', card), ['is not version 3', 'No TURBO.COM here'])
    assert after.drive('A').files()['PIP.COM'] == card.drive('A').files()['PIP.COM']
    if T.build_cpm.turbo():
        raw = open(os.path.join(T.build_cpm.TURBO, 'TURBO.COM'), 'rb').read()
        card.drive('A').delete('TURBO.COM')
        card.drive('A').add('TURBO.COM', raw)
        out, _, after = typed('turboset2', b'TURBOSET\r', T.image('set1.img', card), ['TURBO.COM is set up for 80 by 24, ANSI'])
        assert after.drive('A').files()['TURBO.COM'] == T.build_cpm.turbo_ready(raw) != raw
    say('turboset', 'TURBOSET sets up a TURBO.COM as it came, just as tools/build_cpm.py does, and changes no other program')


def bbc():
    keys = (b'BBCBASIC\r\xfcPRINT PI,SQR(2)\r10 FOR I%=1 TO 5\r20 PRINT I%,SIN(I%)\r30 NEXT\rRUN\rSAVE "T"\rNEW\rLOAD "T"\rLIST\r'
            b'PRINT 1/0\r*BYE\r\xfcDIR T.*\r')
    out, stats, card = typed('bbc', keys, T.image('bbc0.img', own_card()),
                             ['BBC BASIC (Z80) Version 5.00', '3.141592651.41421356', '10.841470985', '5-0.958924275', '   20   PRINT I%,SIN(I%)', 'Division by zero', 'A: T        BBC'])
    say('bbc', 'BBC BASIC: sums, a program typed in, run, saved, loaded and listed')


def b8sz():
    """B8Script for the Z80, plain and with its editor."""
    card = T.image('b8sz0.img', own_card())
    out, stats, _ = typed('b8sz', b'D:\rB8SZ PI.B8S\r\xfc30\r\xfc', card, ['3.1415926535 8979323846'])
    first = T.seconds(stats, -3)
    # the editor: two lines, run, written to a file and listed. Then a mistake, which the checked build finds, and ^X leaves
    keys = b'D:\rB8SE\r\xfc1 1 2+#\r2 "/;hello/;"$\r\x07MINE.B8S\x17\x0c ++\r\x18\xfcB8SZ MINE.B8S\r'
    out, stats, after = typed('b8se', keys, card, ['3\r\nhello', 'Err s @'])
    assert out.count('3\r\nhello') == 2 and after.drive('D').files()['MINE.B8S'].startswith(b'1 2+#\r\n"/;hello/;"$\r\n\x1a'), out
    say('b8sz', f'B8Script for the Z80: 30 digits of pi in {first:.1f} s. With its editor: two lines put in, run, written to a file and run from D>')


def lite():
    """B8Script Lite, in user area 1 of drive D:, with its editor: a program made and saved, and one that is there."""
    card = T.image('lite0.img', own_card())
    keys = b'D:\rUSER 1\rLITE MINE.B8S\r\xfcI\r1 2+#"/M/J"$\r\rL1\rG\rW\r\x03\xfcDIR MINE.*\rLITE PI.B8S\r\xfcG\r30\r\x03\xfc'
    out, stats, after = typed('lite', keys, card, ['D: MINE     B8S', '3.1415926535 8979323846'])
    assert after.drive('D').files()['1:MINE.B8S'].startswith(b'1 2+#"/M/J"$\r\n\x1a')
    say('lite', 'B8Script Lite: a line put in with its editor, listed, run and written to the card, and then 30 digits of pi')


def litegames():
    """Every program in user area 1 of drive D: starts, and prints something of its own."""
    card = T.image('games0.img', own_card())
    names = [os.path.basename(where) for where in T.build_cpm.LITE]

    def one(name):
        keys = b'D:\rUSER 1\rLITE %s.B8S\r\xfcG\r' % name.encode() + {'HEXDUMP': b'PI.B8S\r', 'LEDIT': b'X.TXT\r', 'PI': b'9\r', 'SIEVE': b'1\r'}.get(name, b' \r1\r')
        out, stats, _ = T.run('g_' + name, keys, card=card, budget=6e7, gap=1500)
        said = out.split('.B8S\r', 1)[1].split('G\r', 1)[1].strip()
        assert len(said) > 10, out
        return len(said)
    sizes = at_once(one, names)
    say('litegames', f'the {len(names)} programs for Lite, in user area 1 of drive D:, all start')


def others():
    """Every program by other people, on drives B: and C:, does something of its own, from where it lies on the ready card."""
    ready = own_card()
    card = T.image('others0.img', ready)
    # (between two $FC a key is given to a program that only asks for one. budget: Signal Seeker's stars never stand still)
    todo = [('sigseek', b'B:\rSIGSEEK\r\xfc1\xfc', ['a night shift at Relay Station Kettle-7'], 1e8),
            ('light', b'B:\rLIGHT\r \rDOWN\rINVENTORY\r', ['You are in the middle floor of the lighthouse', 'You are not carrying anything'], 6e9),
            ('gorilla', b'B:\rGORILLA VT100\r\xfc\r\r\r\r\xfc', ['Player 1', 'Angle'], 6e9), ('cwordle', b'B:\rCWORDLE\r\xfc \xfcSLOTH\r', ['Guess 2'], 6e9),
            ('ftm', b'B:\rFTM VT100\r\xfc1\xfc', ['Find That Mine'], 6e9), ('guess', b'B:\rGUESS\rIS IT AN ANIMAL?\r', ['\nNO', '\n> '], 6e9),
            ('hitech', b'C:\rC -V HELLO.C\rHELLO\r', ['Hello from C on VMH11, line 5'], 6e9), ('f83', b'C:\rF83\r\xfc: SQ DUP * ; 12 SQ .\rBYE\r\xfc', ['144  ok'], 6e9),
            ('algol', b'C:\rALGOLM LUNAR\rRUNALG LUNAR\r', ['0 ERROR(S) DETECTED', 'LUNAR LANDER MKII'], 6e9), ('te', b'C:\rTE\r\xfcHello\xfc', ['ESC = menu', 'Lin:0000'], 6e9),
            ('ele', b'C:\rRUN EL-E\r\xfc9\r14.2\r\xfc', ['DIPOLE OR HALF WAVE', '31.928'], 6e9)]

    def one(job):
        name, keys, wants, budget = job
        out, stats, _ = T.run('o_' + name, keys, card=card, budget=budget)
        for want in wants:
            assert want in out, f'{name}: no {want!r} in\n{out[-1500:]}'
    at_once(one, todo)
    files = sum(len(ready.drive(d).files()) for d in 'BC')
    say('others', f'the {len(todo)} programs by other people on drives B: and C:, {files} files, all do what they are for')


def across():
    """One card in both machines: what each ROM writes, the other reads."""
    first = T.image('across0.img', own_card())
    keys = {8: b'SAVE 40 FROMZ80.BIN\rPIP B:=A:PIP.COM\rASM HELLO\rREN Z.HEX=HELLO.HEX\r', 2: b'SAVE 40 FROM8080.BIN\rPIP B:=A:STAT.COM\rASM HELLO\rREN I.HEX=HELLO.HEX\r'}
    check = b'DIR FROM*.*\rTYPE %s.HEX\rDIR B:\rB:STAT DSK:\r'
    zfirst, _, a = T.run('across1', keys[8], card=first)
    i8080 = on_8080('across2', keys[2] + check % b'Z', a)
    T.image('across3.img', i8080[1])
    out, _, last = T.run('across4', check % b'I', card='across3.img')
    for said in (i8080[0], out):
        assert 'FROMZ80  BIN' in said and 'FROM8080 BIN' in said and ':10010000' in said, said
    f, was = last.drive('A').files(), own_card().drive('A').files()
    assert f['I.HEX'] == f['Z.HEX'] and len(f['FROMZ80.BIN']) == len(f['FROM8080.BIN']) == 40 * 256
    assert last.drive('B').files() == {**own_card().drive('B').files(), **{n: was[n] for n in ('PIP.COM', 'STAT.COM')}}
    out, stats, _ = T.run('across5', b'LITE\r\x03', card=first)
    say('across', 'one card in both machines: files that each ROM wrote are read by the other, and run')


def on_8080(name, keys, card):
    """The same bench as tools/test_cpm.py's, on ROM bank 8, in a process of its own."""
    path, after = os.path.join(T.B, name + '.start.img'), os.path.join(T.B, name + '.end.img')
    card.save(path)
    code = ('import sys; sys.path.insert(0, %r); import test_cpm as T; T.CLONE = %r; T.setup()\n'
            'out, _, card = T.run(%r, %r, card=%r); card.save(%r); sys.stdout.write(out)') % (HERE, T.CLONE, name, keys, path, after)
    done = subprocess.run([sys.executable, '-c', code], capture_output=True)
    assert done.returncode == 0, done.stderr.decode()
    return done.stdout.decode('latin1'), T.cardfile.Card.load(after)


# ---------------------------------------------------------------- the numbers in docs/z80.md
WORKPAS = """program Work;
{ What a program of the day does: whole numbers, real ones, an array, a record on the heap, and strings }
const size = 2000;
type link = ^node; node = record key: integer; next: link end;
var flags: array[0..size] of boolean; i, k, prime, count, pass: integer;
    x, sum: real; s, t: string[80]; first, p: link;
function Fib(n: integer): integer;
begin
  if n < 2 then Fib := n else Fib := Fib(n - 1) + Fib(n - 2);
end;
begin
  for pass := 1 to 3 do begin
    count := 0;
    fillchar(flags, sizeof(flags), true);
    for i := 0 to size do if flags[i] then begin
      prime := i + i + 3; k := i + prime;
      while k <= size do begin flags[k] := false; k := k + prime end;
      count := count + 1;
    end;
  end;
  WriteLn(count, ' primes');
  WriteLn(Fib(15), ' is Fib(15)');
  sum := 0; for i := 1 to 100 do begin x := i; sum := sum + 1 / (x * x) end;
  WriteLn(sqrt(6 * sum):0:6, sin(1):10:6, exp(1):10:6);
  first := nil;
  for i := 1 to 300 do begin new(p); p^.key := i * 7 mod 100; p^.next := first; first := p end;
  k := 0; p := first; while p <> nil do begin k := k + p^.key; p := p^.next end;
  WriteLn(k, ' in the list');
  t := '';
  for i := 1 to 200 do begin Str(i, s); t := copy(t + s, length(s), 60) end;
  WriteLn(t, pos('9', t):4);
end.
"""


def long_pas():
    """A long program for Turbo Pascal to compile: WORKPAS's lines, and then 25 procedures of every kind of statement."""
    head, tail = WORKPAS.split('begin\n  for pass', 1)
    more = ''.join(f"""procedure Part{n}(var a: integer; b: real);
var i, j: integer; c: char; word{n}: string[20];
begin
  for i := 1 to {n + 3} do begin
    a := a + i * {n} div 3 - (i mod 2);
    if (a > {n * 100}) and not odd(i) then a := a - {n * 7} else b := b * 1.{n}5 + sqrt(i);
  end;
  j := 0;
  repeat j := j + 1; word{n} := 'part {n}' + chr(j + 64); c := word{n}[j]; until (c = 'x') or (j >= 10);
  case j of 1: a := 1; 2, 3: a := 2; else a := {n}; end;
  if flags[j] then WriteLn(word{n}, a:6, b:8:2);
end;
""" for n in range(1, 26))
    return (head + more + 'begin\n  for pass' + tail).replace('\n', '\r\n').encode()


def work_card():
    """A card with Turbo Pascal, the two programs, and WORK.COM, that Turbo Pascal makes of the first."""
    path = os.path.join(T.B, 'work.img')
    card = own_card(with_turbo=True)
    a = card.drive('A')
    a.add('WORK.PAS', WORKPAS.replace('\n', '\r\n').encode() + b'\x1a')
    a.add('LONG.PAS', long_pas() + b'\x1a')
    a.add('BIG.ASM', T.big_source())
    T.image('work0.img', card)
    out, _, after = T.run('work0', b'TURBO\r\xfcYWWORK\rOCQCQ\xfc', card='work0.img', gap=1500, budget=4e9)
    assert 'WORK.COM' in after.drive('A').files(), out
    after.save(path)
    return 'work.img'


WORK = [('turbo', f'Turbo Pascal compiles `LONG.PAS`, {len(long_pas().splitlines())} lines', b'TURBO\r\xfcYWLONG\rC\xfc', 3),
        ('work', '`WORK.COM`, that Turbo Pascal made', b'WORK\r', 1),
        ('b8sz', '`B8SZ PI`, 30 digits', b'D:\rB8SZ PI.B8S\r\xfc30\r\xfc', 3),
        ('sievez', '`B8SZ SIEVE`, 1 pass', b'D:\rB8SZ SIEVE.B8S\r\xfc1\r\xfc', 2),
        ('litepi', '`LITE PI`, 30 digits', b'D:\rUSER 1\rLITE PI.B8S\r\xfcG\r30\r\xfc', 3),
        ('bbcs', 'BBC BASIC, a loop of sines', b'BBCBASIC\r\xfcFOR I%=1 TO 200:A=A+SIN(I%):NEXT:PRINT A\r\xfc', 1),
        ('asm', '`ASM BIG`, for an 8080', b'ASM BIG\r', 1)]


def speeds(names=None):
    """Each piece of work from its last Return (or the last key): {name: (what, instructions, steps, clocks, out, stats)}"""
    card = work_card()
    todo = [w for w in WORK if not names or w[0] in names]

    def one(w):
        name, what, keys, last = w
        whole, stats, _ = T.run('s_' + name, keys, card=card, gap=1500, budget=30e9)
        e = stats['events']
        a = e[-2]
        return name, (what, stats['instr'] - a['instr'], e[-1]['steps'] - a['steps'], stats['clocks'] - a['clocks'], whole, stats)
    return dict(at_once(one, todo))


def speed():
    print('| Program | Instructions | Steps for one | Here | A 2 MHz Z80 | Speed |\n|---|---|---|---|---|---|')
    for name, (what, n, steps, clocks, out, stats) in speeds().items():
        print(f'| {what} | {n / 1e6:.2f} million | {steps / n:.1f} | {steps * T.STEP:.1f} s | {clocks / 2e6:.1f} s | {(clocks / 2e6) / (steps * T.STEP):.2f} |')


def codes():
    """Which codes take the steps, over that work, each piece weighing the same."""
    runs = speeds()
    total = {}
    for what, n, steps, clocks, out, stats in runs.values():
        whole = sum(o[1] for o in stats['ops'])
        for i, (n, st, cl) in enumerate(stats['ops']):
            if n:
                t = total.setdefault(i, [0, 0, 0])
                t[0] += n / stats['instr'] / len(runs)
                t[1] += st / whole / len(runs)
                t[2] += cl / stats['instr'] / len(runs)
    allsteps = sum(sum(o[1] for o in r[5]['ops']) / r[5]['instr'] for r in runs.values()) / len(runs)
    for i, (n, st, cl) in sorted(total.items(), key=lambda x: -x[1][1])[:60]:
        print(f'{["", "CB ", "ED ", "DD "][i >> 8]}{i & 255:02X}  {100 * st:5.2f}% of the steps  {100 * n:5.2f}% of the instructions  {st * allsteps / n:6.1f} steps  {cl / n:5.1f} clocks')


LONGEST = ()
OWN = dict(fuzz=fuzz, prelim=prelim, zexref=zexref, zexdoc=zexdoc, turbo=turbo, turboset=turboset, bbc=bbc, b8sz=b8sz, lite=lite,
           litegames=litegames, others=others, across=across, speed=speed, codes=codes)

if __name__ == '__main__':
    args = sys.argv[1:]
    if '--clone' in args:
        T.CLONE = args.pop(args.index('--clone') + 1)
        args.remove('--clone')
    todo = args or ['tinybas', 'paste', 'b8s', 'fulldrive', 'games', 'asm', 'drives', 'fuzz', 'turbo', 'litegames', 'others', 'across',      # (the longest first)
                    'prelim', 'turboset', 'bbc', 'b8sz', 'lite', 'ccp', 'pip', 'power', 'reset', 'nocard', 'pulled', 'own', 'ed', 'ddt', 'submit', 'stat', 'fulldir', 'swap', 'lost', 'slow']
    T.START = T.setup()
    at_once(lambda name: OWN.get(name, getattr(T, name, None))(), todo)
    print(f'{len(T.PASSED)} passed')
