#!/usr/bin/env python3
"""The PDP-8 in ROM bank 13: pdp8.bin in the machine's model, held to a second PDP-8 in C at every instruction.

    python3 tools/test_pdp8.py                      every test: under a minute
    python3 tools/test_pdp8.py NAME ...             some of them: their names are at the end of this file. They run side by side
    python3 tools/test_pdp8.py fuzz N               the random programs, N thousand of them on each of four seeds
    python3 tools/test_pdp8.py speed                how long each job of the study's session takes
    python3 tools/test_pdp8.py one FIELD WORD ...   one instruction (octal), step by step, with the ROM's own lines
    python3 tools/test_pdp8.py simh FOLDER          the second PDP-8 held to SIMH's. FOLDER is SIMH's source, as the PiDP-8/I project has it
                                                    in src/SIMH

It needs a C compiler. tools/pdp8_bench.c runs the ROM, and tools/pdp8_ref.h is the second PDP-8.

THE STUDY'S SESSION (banks/computers/pdp8/test-session.txt) wants a disk with Adventure, chess, FOCAL and a C compiler, which are not DEC's, and are
not in this repository. It is the PiDP-8/I project's ock.rk05: banks/computers/pdp8/software/README.md says how to build it. The tests look for it in
banks/computers/pdp8/ext/, which git does not see, or in the folder $OS8. Without it they are left out, and the last line says which.
"""
import json
import os
import random
import re
import struct
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import os8                                              # noqa: E402
import places                                           # noqa: E402
import steps                                            # noqa: E402

HOME = places.folder('pdp8')
B = os.path.join(HOME, 'build')
EXT = os.environ.get('OS8', os.path.join(HOME, 'ext'))
ROM = places.rom('pdp8.bin')
CFG = os.path.join(B, 'rom.cfg')
SESSION = os.path.join(ROOT, 'banks', 'computers', 'pdp8', 'test-session.txt')
HERTZ = 7372800
PASSED, LEFT_OUT = [], []
FUZZ = 1000                     # thousand programs on each seed


def setup():
    os.makedirs(B, exist_ok=True)
    parts = [os.path.join(HERE, f) for f in ('pdp8_bench.c', 'pdp8_ref.h', 'pdp8_made.h', 'pdp8_type.h', 'model.c')] + [steps.write_header()]
    bench = os.path.join(B, 'bench')
    if not os.path.exists(bench) or os.path.getmtime(bench) < max(map(os.path.getmtime, parts)):
        subprocess.run(['cc', '-O3', '-w', '-o', bench, parts[0]], check=True)
    names = json.load(open(ROM[:-4] + '.json'))['symbols']
    open(CFG, 'w').write(''.join(f'{k}={v}\n' for k, v in names.items()))


def bench(what, *args, env=None):
    rom = () if what == 'ref' else (ROM, CFG)
    done = subprocess.run([os.path.join(B, 'bench'), what, *rom, *args], capture_output=True, env=dict(os.environ, **(env or {})))
    return done.returncode, done.stdout.decode('latin-1'), done.stderr.decode('latin-1')


def say(name, text):
    print(f'{name:10}{text}', flush=True)
    PASSED.append(name)


def at_once(do, what):
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        return list(pool.map(do, what))


class LeftOut(Exception):
    pass


# ---------------------------------------------------------------- a disk, and somebody at the terminal
def ours():
    return os8.load(os.path.join(places.PDP8, 'os8.rk05.gz'))


def project():
    path = os.path.join(EXT, 'ock.rk05')
    if not os.path.exists(path):
        raise LeftOut()
    return os8.load(path)


def program(words):
    """A disk whose first sector is this program: words in octal, from 0000."""
    w = [int(x, 8) for x in words.split()]
    return struct.pack('<256H', *w, *[0] * (256 - len(w))) + bytes((os8.SECTORS - 1) * 512)


def card(path, *disks):
    with open(path, 'wb') as f:
        for d, image in enumerate(disks):
            f.seek((os8.FIRST + d * os8.APART) * 512)
            f.write(image)
        f.truncate((os8.FIRST + os8.DRIVES * os8.APART) * 512)


def drive(path, d):
    with open(path, 'rb') as f:
        f.seek((os8.FIRST + d * os8.APART) * 512)
        return f.read(os8.SECTORS * 512).ljust(os8.SECTORS * 512, b'\0')


def run(name, session, *disks, allow=(), env=None):
    """The machine from power on, with these disks, and session typed at it: tools/pdp8_type.h. What was printed, what the bench counted, and
    the card after it. The bench compares registers, devices and memory at every instruction, and stops at the first that is wrong."""
    at = lambda end: os.path.join(B, name + end)
    card(at('.img'), *disks)
    open(at('.txt'), 'w').write(session if session.startswith('@') else '@start\n' + session + '@end\n')
    rc, text, err = bench('run', at('.txt'), env=dict(MODEL_CARD=at('.img'), MODEL_CARD_OUT=at('.out.img'), **(env or {})))
    said = [line for line in err.splitlines() if line.startswith('card: ') and 'things wrong' not in line]
    assert all(any(a in line for a in allow) for line in said), text[-2000:] + err
    assert rc == 0 or said and 'WRONG' not in err and 'fault' not in err, text[-2000:] + err
    return text, err, at('.out.img')


def alone(name, session, *disks):
    """The same session on the second PDP-8, without the ROM."""
    at = lambda end: os.path.join(B, name + end)
    open(at('.txt'), 'w').write(session if session.startswith('@') else '@start\n' + session + '@end\n')
    for d, image in enumerate(disks):
        open(at(f'.{d}.rk05'), 'wb').write(image)
    rc, text, err = bench('ref', at('.txt'), *[at(f'.{d}.rk05') for d in range(len(disks))])
    assert rc == 0, err
    return text


def screen(text):
    return text.replace('\0', '').replace('\x7f', '')


def same(ours_, ref, name):
    if screen(ours_) != screen(ref):
        for a, b in zip(screen(ours_).split('\n'), screen(ref).split('\n')):
            assert a == b, f'{name}: the ROM printed {a!r}, and the second PDP-8 {b!r}'
        raise AssertionError(f'{name}: one screen is longer')


# ---------------------------------------------------------------- the tests
def fuzz():
    """Programs made up at random, with registers and memory made up at random: a third of it in field 7."""
    def one(seed):
        rc, out, err = bench('fuzz', str(seed), str(int(FUZZ * 1000)))
        assert rc == 0, f'seed {seed}:\n{out[-3000:]}{err[-2000:]}'
        return [int(x) for x in re.findall(r'\d+', out)]
    n = at_once(one, range(1, 5))
    say('fuzz', f'{sum(x[0] for x in n):,} instructions, {sum(x[1] for x in n):,} of them in field 7, {sum(x[5] for x in n):,} interrupts')


def devices():
    """Every instruction of the console and the disk, with registers made up, and sectors read and written in every field."""
    r = random.Random(8)
    disk = lambda: bytes(b & (15 if i & 1 else 255) for i, b in enumerate(r.randbytes(os8.SECTORS * 512)))
    path = os.path.join(B, 'devices.img')
    card(path, disk(), disk())

    def one(seed):
        rc, out, err = bench('devices', str(seed), '100000', env=dict(MODEL_CARD=path))
        assert rc == 0, f'seed {seed}:\n{out[-3000:]}{err[-2000:]}'
        return [int(x) for x in re.findall(r'\d+', out)]
    n = at_once(one, range(1, 5))
    say('devices', f'{sum(x[0] for x in n):,} instructions, {sum(x[1] for x in n):,} sectors read and {sum(x[2] for x in n):,} written')


HELLO = r'''DIR
EXE HELLO.PA
EXE HELLO.FT
R BASIC
OLD
HELLO.BA
RUN
NEW
A.BA
10 PRINT 6*7
20 END
SAVE
BYE
CREATE B.TX
A
A LINE IN SMALL letttx^H^Hers
^LE
TYPE B.TX
R TECO
IMADE WITH TECO^[2J^[T^[^[
EX^[^[
'''


def hello():
    """The disk of this repository: its own three programs, a file from BASIC, the editor and TECO. The screen is the second PDP-8's."""
    text, err, out = run('hello', HELLO, ours())
    same(text, alone('hello-ref', HELLO, ours()), 'hello')
    for want in ('HELLO FROM PAL8', 'HELLO FROM FORTRAN', '  5   2.23607', 'HELLO FROM BASIC', 'A LINE IN SMALL LETTERS'):
        assert want in text, f'{want}\n{text}'
    disk = os8.Disk(drive(out, 0))
    assert not disk.wrong(), disk.wrong()
    assert '6*7' in disk.text('RKB:A.BA') and disk.text('RKB:B.TX').startswith('A LINE IN SMALL LETTERS')
    say('hello', err.splitlines()[-1])


def more():
    """What is not DEC's on the disk: Clash opens and answers from its book, and goes back to the dot. E8 writes a program, and BASIC runs it."""
    text, err, out = run('more', 'EXE CLASH.BN\nPB\nE2E4\n^C\\n\nR E8\n10 PRINT "MADE WITH E8"\n20 END\n^X^S\\n\nE.BA\n^Z\\n\nEXE E.BA\n', ours())
    for want in ('B> e7e5', 'MADE WITH E8'):
        assert want in text, f'{want}\n{text[-3000:]}'
    assert os8.Disk(drive(out, 0)).text('RKB:E.BA').startswith('10 PRINT')
    text, _, _ = run('games', 'EXE SPACWR.BA\n1\n^C\\n\n~2\nEXE KING.BA\nNO\n100\n40000\n800\n10\n^C\\n\n', ours())
    for want in ('YOU MUST DESTROY', 'QUADRANT', 'RALLODS IN THE TREASURY', 'YOU HARVESTED'):
        assert want in text, f'{want}\n{text[-3000:]}'
    say('more', 'chess answers a move, a program written with E8 is saved and runs, and so do Star Trek and King')


def halves():
    """The study's session as two, each from a fresh disk, so that they can run side by side: Adventure's first start is a third of it all."""
    text = open(SESSION).read()
    at = text.index('@adventure-first')
    return text[:at] + '@end\n', text[at:]


def session():
    """The study's session, Adventure and all. The screens are the second PDP-8's."""
    disk = project()
    (one_, two) = halves()
    done = at_once(lambda way: way[0](*way[1:]), [(run, 'session1', one_, disk), (run, 'session2', two, disk),
                                                  (alone, 'session1-ref', one_, disk), (alone, 'session2-ref', two, disk)])
    for i, wants in enumerate((('671.4605', 'A WUMPUS', '6.714629462E+02', 'B1-C3'), ('small brick building', 'Taken.', 'It is now pitch dark', 'Fib #17 = 1597'))):
        text, err, out = done[i]
        same(text, done[2 + i], 'session')
        for want in wants:
            assert want in text, f'{want}\n{text}'
        assert not os8.Disk(drive(out, 0)).wrong()
        say('session', err.splitlines()[-1])
    PASSED.pop()


def nodisk():
    """No card; a card with no disk on it; and then one with a disk. A key each time."""
    no = 'No card. Put one in and press a key'
    text, _, _ = run('nocard', '!pull\n!reset\nX\\n\n!put\nY\\n\nDIR\n', ours(), allow=['a command before command 0'])
    assert text.count(no) == 2 and 'HELLO .BA' in text, text
    text, _, _ = run('nodisk', 'X\\n\n')
    assert text.count('No PDP-8 disk on the card.') == 2, text
    say('nodisk', 'each is said, and a key tries again')


def halt():
    """HLT says where, in field 0 and in field 7, and a key starts the disk again."""
    text, _, _ = run('halt', 'X\\n\n', program('7001 5203 0 7402'))
    assert text.count('HLT at 00003') == 2, text
    # CDF 70; TAD 5; DCA I 6; CIF 70; JMP I 6, and the words 5 and 6
    text, _, _ = run('halt7', 'X\\n\n', program('6271 1005 3406 6272 5406 7402 3456'))
    assert text.count('HLT at 73456') == 2, text
    say('halt', 'HLT at 00003, and at 73456')


PULLED = ['a command before command 0',           # the ROM cannot know that the card was out,
          'let go in the middle of a byte']       #   and it was put back in the middle of one


def pulled():
    """The card is taken out at the dot, and DIR typed. OS/8 can do nothing. Then it is put back."""
    text, err, out = run('pulled', 'DIR\n!pull\nDIR SYS:\n!put\n^C\\n\nDIR HELLO.*\n', ours(), allow=PULLED)
    assert text.rstrip().endswith('.') and text.count('HELLO .FT') == 2, text
    assert not os8.Disk(drive(out, 0)).wrong()
    say('pulled', err.splitlines()[-1])


def power():
    """A file is written. The power goes off and on, and then the reset button: the file is there each time."""
    text, err, out = run('power', 'COPY A.BA<HELLO.BA\n!off\nDIR A.BA\n!reset\nTYPE A.BA\n', ours())
    assert text.count('ELEVEN CHIPS') == 3 and 'A     .BA   1' in text and text.count('HELLO FROM BASIC') == 1, text
    say('power', err.splitlines()[-1])


def full():
    """There are 60 blocks left. A file of 73 has no room, and OS/8 says so. One of 55 has, and what was there before is still there."""
    disk = os8.Disk(ours())
    disk.add('RKB:LARGE.TX', 'LARGE\n' * ((disk.free(1) - 60) * 384 // 7))
    was = disk.free(1)
    text, err, out = run('full', 'COPY B.RL<SYS:FORLIB.RL\nCOPY C.SV<SYS:LINK.SV\nCOPY D.SV<SYS:LINK.SV\nDIR\n', disk.bytes())
    after = os8.Disk(drive(out, 0))
    assert not after.wrong(), after.wrong()
    assert 55 < was < 73 and after.free(1) == was - 55, (was, after.free(1), text)
    assert after.text('RKB:HELLO.PA') == disk.text('RKB:HELLO.PA') and after.read('RKB:C.SV') == disk.read('RKA:LINK.SV'), text
    assert text.count('NO ROOM') == 2 or text.upper().count('ROOM') == 2, text
    say('full', err.splitlines()[-1])


def second():
    """A disk in the second drive: files go there and back."""
    text, err, out = run('second', 'DIR RKB1:\nCOPY RKB1:Z.BA<HELLO.BA\nCOPY Y.BA<RKB1:Z.BA\nTYPE Y.BA\n', ours(), ours())
    a, b = os8.Disk(drive(out, 0)), os8.Disk(drive(out, 1))
    assert not a.wrong() and not b.wrong() and a.text('RKB:Y.BA') == b.text('RKB:Z.BA') == a.text('RKB:HELLO.BA'), text
    say('second', err.splitlines()[-1])


# ---------------------------------------------------------------- not tests
def jobs(err):
    out = []
    for m in re.finditer(r'job (.*): (\d+) instructions, (\d+) steps, (\d+) of them the disk', err):
        if m[1] != 'end':
            out.append((m[1], *map(int, m.groups()[1:])))
    return out


def speed():
    disk = project()
    done = at_once(lambda way: jobs(run(*way, disk)[1]), [(f'speed{i}', text) for i, text in enumerate(halves())])
    print(f'{"":18}{"instructions":>13}{"steps each":>12}{"seconds":>9}{"of them the disk":>18}')
    all_ = [j for part in done for j in part if j[0] != 'start']
    for name, n, all_steps, card_ in all_ + [('all', *(sum(x[i] for x in all_) for i in (1, 2, 3)))]:
        print(f'{name:18}{n:13,}{(all_steps - card_) / n:12.1f}{all_steps / HERTZ:9.1f}{card_ / HERTZ:18.1f}')


def one(field, *words):
    source = {}
    for line in open(ROM[:-4] + '.lst'):
        m = re.match(r'([0-9A-F]{4})  (.{20})?(.*)', line)
        if m:
            source.setdefault(m[1], line[25:].rstrip())
    rc, out, err = bench('one', field, *words)
    for line in out.splitlines():
        at, n = line.split()
        print(f'{n:>4}  {at if at != "all" else "all "}  {source.get(at, "")}')


def simh(folder):
    """SIMH's processor is one function. It is copied with one line more at its fetch, its own table of devices left out, and without the
    two instructions that change to a PDP-8/E's extended arithmetic: this PDP-8 has only the PDP-8/I's."""
    text = open(os.path.join(folder, 'PDP8', 'pdp8_cpu.c')).read()
    for old, new in (('MA = IF | PC & 07777;                                   /* form PC */', 'LOOK MA = IF | PC & 07777;'),
                     ('if (build_dev_tab ())', 'if (our_dev_tab ())'), ('if (IR == 07431)', 'if (0)'), ('if (IR == 07447)', 'if (0)')):
        assert text.count(old) == 1, f'SIMH is another one than expected: {old}'
        text = text.replace(old, new)
    open(os.path.join(B, 'simh_cpu.c'), 'w').write(text)
    program_ = os.path.join(B, 'simh')
    subprocess.run(['cc', '-O2', '-w', '-fcommon', '-Wl,--unresolved-symbols=ignore-all', '-I' + B, '-I' + HERE, '-I' + folder,
                    '-I' + os.path.join(folder, 'PDP8'), '-o', program_, os.path.join(HERE, 'pdp8_simh.c')], check=True)
    open(os.path.join(B, 'ours.rk05'), 'wb').write(ours())
    open(os.path.join(B, 'ours.txt'), 'w').write('@start\n' + HELLO + '@end\n')
    ways = [['fuzz', str(n), '3000000'] for n in range(1, 5)] + [['run', os.path.join(B, 'ours.txt'), os.path.join(B, 'ours.rk05')]]
    if os.path.exists(os.path.join(EXT, 'ock.rk05')):
        ways.append(['run', SESSION, os.path.join(EXT, 'ock.rk05')])

    def do(way):
        done = subprocess.run([program_, *way], capture_output=True)
        return way[0] + ' ' + os.path.basename(way[1]) + ': ' + (done.stdout.decode('latin-1').splitlines() or [''])[-1] + done.stderr.decode('latin-1')
    print('\n'.join(at_once(do, ways)))


ALL = [session, fuzz, devices, hello, more, full, power, pulled, second, nodisk, halt]


def main(args):
    global FUZZ
    setup()
    if args[:1] == ['speed']:
        return speed()
    if args[:1] == ['one']:
        return one(*args[1:])
    if args[:1] == ['simh']:
        return simh(args[1])
    if args[:1] == ['fuzz'] and len(args) == 2:
        FUZZ = float(args.pop())
    tests = [t for t in ALL if not args or t.__name__ in args]
    if len(tests) != (len(args) or len(ALL)):
        sys.exit(__doc__)

    def do(test):
        try:
            test()
        except LeftOut:
            LEFT_OUT.append(test.__name__)
        except AssertionError as e:
            print(f'{test.__name__}: WRONG\n{e}', flush=True)
    at_once(do, tests)
    print(f'{len(PASSED)} of {len(tests)} passed' + (f'. Left out, for the disk is not here: {", ".join(LEFT_OUT)}' if LEFT_OUT else ''))
    sys.exit(len(PASSED) + len(LEFT_OUT) != len(tests))


if __name__ == '__main__':
    main(sys.argv[1:])
