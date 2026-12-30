#!/usr/bin/env python3
"""The 6809 in its ROM bank: 6809.bin in the machine's model, held to a second 6809 in C.

    python3 tools/test_6809.py                everything: a minute or so
    python3 tools/test_6809.py NAME ...       some of the tests: their names are at the end of this file. They run
                                              side by side, as many as there are processors
    python3 tools/test_6809.py fuzz N         the random instructions, N million of them on each of four seeds

It needs a C compiler. tools/m6809_bench.c is what runs the ROM: it compares the ROM's registers, flags and
stores with the reference's (tools/m6809_ref.h) at every instruction.

W. Schwotzer's CPUTEST, a FLEX program that tests a 6809, is not kept here: it is on a disk of his flexemu
(github.com/aladur/flexemu, GPL), which is fetched into banks/computers/flex/software/ext/ the first time.
"""
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import flexdisk                                         # noqa: E402
import places                                             # noqa: E402
import steps                                            # noqa: E402

B = os.path.join(places.FLEX, 'build')
EXT = os.path.join(places.FLEX, 'ext')
ROM = places.rom('6809.bin')
STEP = 1 / 7372800              # seconds
PRIVATE = 0xFA00                # from here to $FF00 is the ROM's own RAM: the random instructions keep out of it
PASSED = []
FUZZ = 1                        # million instructions on each seed


def setup():
    os.makedirs(B, exist_ok=True)
    bench, source = os.path.join(B, 'bench'), os.path.join(HERE, 'm6809_bench.c')
    header = steps.write_header()
    parts = (source, os.path.join(HERE, 'm6809_ref.h'), os.path.join(HERE, 'model.c'), header)
    if not os.path.exists(bench) or os.path.getmtime(bench) < max(map(os.path.getmtime, parts)):
        subprocess.run(['cc', '-O3', '-w', '-o', bench, source], check=True)
    names = json.load(open(ROM[:-4] + '.json'))['symbols']
    cfg = dict(names, PRIVATE=PRIVATE)
    open(os.path.join(B, 'rom.cfg'), 'w').write(''.join(f'{k}={v}\n' for k, v in cfg.items()))


def bench(*args, keys=b'', env=None):
    run = subprocess.run([os.path.join(B, 'bench'), *args], input=keys, capture_output=True,
                         env=dict(os.environ, **(env or {})))
    return run.returncode, run.stdout.decode('latin-1'), run.stderr.decode('latin-1')


def say(name, text):
    print(f'{name:10}{text}', flush=True)
    PASSED.append(name)


def flexemu(*path):
    """A file of flexemu's, which is fetched and not kept."""
    there = os.path.join(EXT, 'flexemu')
    if not os.path.isdir(there):
        os.makedirs(EXT, exist_ok=True)
        subprocess.run(['git', 'clone', '--depth', '1', 'https://github.com/aladur/flexemu', there], check=True)
    return open(os.path.join(there, *path), 'rb').read()


def at_once(do, what):
    """Do each of these, as many at a time as there are processors. What each gives, in the same order."""
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        return list(pool.map(do, what))


# ---------------------------------------------------------------- the tests
def fuzz():
    """Instructions made up at random, every code and every postbyte, with registers made up at random."""
    def one(seed):
        rc, out, err = bench('fuzz', ROM, os.path.join(B, 'rom.cfg'), str(seed), str(int(FUZZ * 1e6)))
        assert rc == 0 and not err, f'seed {seed}:\n{out[-3000:]}{err[-2000:]}'
        return out.strip().splitlines()[-1]
    lines = at_once(one, range(1, 5))
    for line in lines:
        assert '268 codes met, 220 postbytes met' in line, line
    say('fuzz', f'{4 * FUZZ} million: ' + lines[0].split(',', 1)[1].strip())


def cputest():
    """W. Schwotzer's CPUTEST, from flexemu, on the ROM's 6809."""
    disk = flexdisk.Disk(flexemu('disks', 'source.dsk'))
    cmd = os.path.join(B, 'CPUTEST.CMD')
    open(cmd, 'wb').write(disk.read('CPUTEST.CMD'))
    rc, out, err = bench('cmd', ROM, os.path.join(B, 'rom.cfg'), cmd)
    assert rc == 0 and err.startswith('halt: '), out[-3000:] + err          # (what the bench counted goes to stderr)
    assert 'All Tests succeded' in out and 'rror' not in out, out[-3000:]
    say('cputest', err.strip().split(': ', 1)[1])


# ---------------------------------------------------------------- FLEX from the card
FLEX = places.FLEX
DRIVE0 = 327680                 # the card's sector where drive 0 begins
DRIVE = 32768                   # sectors of the card for each drive


def system_disk(tracks=80, sectors=72, name='SYSTEM'):
    """A FLEX system disk: FLEX itself as FLEX.SYS, linked, every command in banks/computers/flex/software/, and TSC's four if they are here."""
    import build_flex
    return flexdisk.system(FLEX, tracks, sectors, name, more=build_flex.tsc())


def no_tsc(what):
    """Say so and skip it, if TSC's editor, assembler and BASICs are not here: docs/6809.md says where to get them"""
    import build_flex
    if not build_flex.tsc():
        say(what, "left out: TSC's programs are not in banks/computers/flex/software/ext/tsc/")
    return not build_flex.tsc()


def card(path, *disks):
    """A card's image with these disks on drives 0, 1 ...: only what is written is in the file, the rest is a hole."""
    with open(path, 'wb') as f:
        for n, disk in enumerate(disks):
            if disk is not None:
                f.seek((DRIVE0 + n * DRIVE) * 512)
                f.write(bytes(disk.d))
        f.truncate((DRIVE0 + len(disks) * DRIVE) * 512)


def session(name, keys, *disks, card2=None, allow=(), made=None, more=None):
    """FLEX from the card, with the keys typed. What it printed, what the bench counted, and the card after it.
    The model's card says what the ROM did wrong to it on stderr, before the count: allow is what may be said.
    made: a card's image made already, in place of the disks. more: more of the bench's environment"""
    path, out = made or os.path.join(B, name + '.img'), os.path.join(B, name + '.out.img')
    if not made:
        card(path, *disks)
    env = dict(MODEL_CARD=path, MODEL_CARD_OUT=out, **(more or {}))
    if card2:
        env['MODEL_CARD2'] = os.path.join(B, name + '.2.img')
        card(env['MODEL_CARD2'], *card2)
    rc, text, err = bench('flex', ROM, os.path.join(B, 'rom.cfg'), keys=keys, env=env)
    lines = err.splitlines()
    said = [l for l in lines if l.startswith('card: ') and 'things wrong' not in l]
    lines = [l for l in lines if not l.startswith('card: ')]
    assert all(any(a in l for a in allow) for l in said), text[-3000:] + err
    err = '\n'.join(lines)
    assert (rc == 0 or said and rc == 1) and err.startswith('needkey: '), text[-3000:] + err     # (1: the card said)
    return text, err.strip().split(': ', 1)[1], out


def drive(image, n):
    """Drive n of a card's image, as a FLEX disk."""
    with open(image, 'rb') as f:
        f.seek((DRIVE0 + n * DRIVE) * 512)
        data = f.read(DRIVE * 512)
    sir = data[2 * 256:3 * 256]
    return flexdisk.Disk(data[:(sir[38] + 1) * sir[39] * 256])


DATE = b'12,29,26\r'


def boot():
    """FLEX starts from drive 0, asks for the date, runs nothing, and says +++. CAT lists the disk."""
    text, counted, _ = session('boot', DATE + b'CAT\r', system_disk())
    assert 'FLEX 9.1' in text and 'DATE' in text and '+++' in text, text
    for f in ('FLEX.SYS', 'CAT.CMD', 'COPY.CMD'):
        name = f.split('.')[0]
        assert name in text, text
    say('boot', counted)


def sound(disk):
    """Every sector of the disk after track 0 is in one chain: a file's or the free one. The free count is right."""
    owner = {}
    sir = disk.sir
    chains = [('free', (sir[29], sir[30]))] + [(f['name'], f['start']) for f in disk.files()]
    for name, start in chains:
        chain = disk.chain(*start)
        for ts in chain:
            assert ts not in owner, f'{ts} is in {owner[ts]} and {name}'
            owner[ts] = name
        if name == 'free':
            assert len(chain) == disk.free, f'the free chain has {len(chain)} sectors, the SIR says {disk.free}'
            assert not chain or chain[-1] == (sir[31], sir[32]), 'the free chain ends where the SIR does not say'
        else:
            f = disk.find(name)
            assert len(chain) == f['sectors'] and chain[-1] == f['end'], name
    every = {(t, n) for t in range(1, disk.tracks) for n in range(1, disk.sectors + 1)}
    assert set(owner) == every, f'{len(every - set(owner))} sectors are in no chain'


def same(a, b, name):
    assert a.read(name).rstrip(b'\0') == b.read(name).rstrip(b'\0'), name


def copy():
    """COPY 0 1 copies every file to a new disk on drive 1, made by our own tool, and they are the same files."""
    system = system_disk()
    text, counted, out = session('copy', DATE + b'COPY 0 1\r', system, flexdisk.new(80, 72, 'WORK'))
    work = drive(out, 1)
    sound(work)
    names = sorted(f['name'] for f in system.files())
    assert sorted(f['name'] for f in work.files()) == names, text[-2000:]
    for name in names:
        same(system, work, name)
    say('copy', f'{len(names)} files; ' + counted)


def delete():
    """DELETE takes a file off drive 1 when it is answered Y twice, and its sectors are free again."""
    work = flexdisk.new(80, 72, 'WORK')
    work.write_text('NOTES.TXT', 'A FILE TO DELETE\n' * 200)
    work.write_text('KEEP.TXT', 'A FILE TO KEEP\n')
    free = work.free
    text, counted, out = session('delete', DATE + b'DELETE 1.NOTES.TXT\rYY', system_disk(), work)
    after = drive(out, 1)
    sound(after)
    assert [f['name'] for f in after.files()] == ['KEEP.TXT'], text[-2000:]
    assert after.free > free and after.free == free + work.find('NOTES.TXT')['sectors'], text[-2000:]
    say('delete', counted)


def full():
    """COPY 0 1 onto a disk too small for it: FLEX says it is full (its error 7) and goes on. The disk is sound."""
    text, counted, out = session('full', DATE + b'COPY 0 1\rCAT 1\r', system_disk(), flexdisk.new(5, 10, 'SMALL'))
    small = drive(out, 1)
    sound(small)
    assert 'DISK ERROR #7' in text and text.rstrip('\0').endswith('+++'), text[-2000:]     # 7: all space in use
    assert small.free == 0, small.free
    say('full', counted)


def swap():
    """The card is taken out, another put in: CAT lists the other card's disk. Nothing tells the ROM of the new card,
    so its first command fails; the ROM starts the card and tries again. (ESC: each list fills FLEX's page of 22
    lines, and FLEX waits for it to go on)"""
    other = system_disk(name='OTHER')
    other.write_text('OTHER.TXT', 'ON THE OTHER CARD\n')
    text, counted, _ = session('swap', DATE + b'CAT\r\x1B\xFBCAT\r\x1B', system_disk(), card2=[other],
                               allow=['a command before command 0'])       # the ROM cannot know that it is a new card
    cats = text.split('CATALOG OF DRIVE')
    assert len(cats) == 3 and 'DISK: SYSTEM' in cats[1], text[-3000:]
    assert 'DISK: OTHER' in cats[2] and 'OTHER   .TXT' in cats[2], text[-3000:]
    say('swap', counted)


def pulled():
    """The card is taken out: CAT says the drive is not ready, and FLEX goes on. Put back, it works again."""
    text, counted, _ = session('pulled', DATE + b'\xFCCAT\r\xFACAT\r\x1B', system_disk())
    out, back = text.split('CAT', 2)[1:]
    assert 'NOT READY' in out and 'CAT' not in out.split('NOT READY')[1].split('+++')[0], text[-3000:]
    assert 'COPY' in back and back.rstrip('\0').endswith('+++'), text[-3000:]
    say('pulled', counted)


def power():
    """COPY to drive 1, the power goes off and on: FLEX starts again, and the copy is still on drive 1."""
    text, counted, out = session('power', DATE + b'COPY 0.CAT.CMD 1.CAT.CMD\r\xFF' + DATE + b'CAT 1\r',
                                 system_disk(), flexdisk.new(80, 72, 'WORK'))
    assert text.count('FLEX 9.1') == 2 and 'CAT' in text.split('FLEX 9.1')[-1], text[-3000:]
    work = drive(out, 1)
    sound(work)
    same(system_disk(), work, 'CAT.CMD')
    say('power', counted)


def cardtool():
    """tools/card.py makes the card: the system disk on drive 0, a new disk on drive 1 and a text file on it. FLEX
    lists the file and copies it; card.py takes the copy off, and the system disk off drive 0, and both are as they went on."""
    tool = lambda *a: subprocess.run([sys.executable, os.path.join(HERE, 'card.py'), *a], check=True, capture_output=True)
    path, dsk, txt, back = (os.path.join(B, f) for f in ('cardtool.img', 'cardtool.dsk', 'HI.TXT', 'cardtool'))
    for f in (path, txt):
        if os.path.exists(f):
            os.remove(f)
    open(dsk, 'wb').write(bytes(system_disk().d))
    open(txt, 'w').write('HELLO FROM THE PC\nAND A SECOND LINE\n')
    tool('add', path, '0:', dsk)
    tool('new', path, '1:', 'WORK')
    tool('add', path, '1:', txt)
    text, counted, out = session('cardtool', DATE + b'LIST 1.HI.TXT\rCOPY 1.HI.TXT 1.BACK.TXT\r', made=path)
    assert 'HELLO FROM THE PC' in text and 'AND A SECOND LINE' in text, text[-3000:]
    tool('take', out, '1:BACK.TXT', back)
    assert open(os.path.join(back, 'BACK.TXT')).read() == open(txt).read()
    tool('take', out, '0:', os.path.join(back, 'SYSTEM.DSK'))
    assert open(os.path.join(back, 'SYSTEM.DSK'), 'rb').read() == open(dsk, 'rb').read()
    sound(drive(out, 1))
    say('cardtool', counted)


def languages():
    """TSC's BASIC, Extended BASIC, assembler and editor, from drive 0, each with a little work to do on drive 1."""
    if no_tsc('languages'):
        return
    work = flexdisk.new(80, 72, 'WORK')
    work.write_text('HI.ASM', ' NAM HI\n ORG $1000\nSTART LDX #MSG\n JSR $CD1E\n JMP $CD03\nMSG FCC /HELLO FROM ASMB/\n FCB 4\n'
                    ' END START\n')
    keys = (DATE + b'BASIC\r10 PRINT "SIX TIMES NINE IS";6*9\r20 FOR I=1 TO 5:PRINT I*I;:NEXT I\rRUN\rSAVE "1.SQ"\rFLEX\r'
            b'XBASIC\rPRINT SQR(2)\rFLEX\r'
            b'ASMB 1.HI.ASM 1.HI.BIN +LS\r1.HI.BIN\r'
            b'EDIT 1.NEW.TXT\rFIRST LINE\rSECOND LINE\r#\r1\rC/FIRST/THE FIRST/\rSTOP\rLIST 1.NEW.TXT\r')
    text, counted, out = session('languages', keys, system_disk(), work)
    text = text.replace('\0', '').replace('\r', '')
    for seen in ('SIX TIMES NINE IS 54', ' 1  4  9  16  25', ' 1.414213562373', '0 ERROR(S) DETECTED', '+++1.HI.BIN\nHELLO FROM ASMB',
                 '+++LIST 1.NEW.TXT\nTHE FIRST LINE\nSECOND LINE'):
        assert seen in text, f'{seen!r} is not in:\n{text[-3000:]}'
    after = drive(out, 1)
    sound(after)
    assert sorted(f['name'] for f in after.files()) == ['HI.ASM', 'HI.BIN', 'NEW.TXT', 'SQ.BAS'], after.files()
    say('languages', counted)


SBUG = """ ORG $1000
* SBUG's table, as a program made for SWTPC's computers calls it
START LDX #ONE
 JSR [$F80C]  PDATA: AB
 JSR [$F80E]  PCRLF
 LDX #TWO
 JSR [$F810]  PSTRNG: CR LF, then CD
 LDA #'E
 JSR [$F80A]  OUTCH
 JSR [$F804]  INCH: the key x, not sent back
 JSR [$F80A]  and sent here
 JSR [$F806]  INCHE: the key y, sent back
 JSR [$F808]  INCHEK: no key has come, so Z is on
 BNE WRONG
 LDA #'N
 JSR [$F80A]
 JMP [$F800]  MONITR: there is none, so FLEX's prompt
WRONG JMP $CD03
ONE FCC /AB/
 FCB 4
TWO FCC /CD/
 FCB 4
 END START
"""
LRA = """ ORG $1000
* LRA, which cannot be done here: FLEX's prompt, and the W is never sent
START LDX #$1234
 JSR [$F812]
 LDA #'W
 JSR $D376
 JMP $CD03
 END START
"""


def sbug():
    """SBUG's table at $F800: each of its ten addresses does its job, and $F814 and what cannot be done go back to
    FLEX's prompt."""
    import asm09
    work = flexdisk.new(80, 72, 'WORK')
    for name, text in (('SBUG.CMD', SBUG), ('LRA.CMD', LRA)):
        ours = asm09.assemble(text)
        work.write(name, flexdisk.program(ours.runs(), ours.start))
    keys = DATE + b'1.SBUG\rxy1.LRA\r1.SBUG\rxy'
    text, counted, _ = session('sbug', keys, system_disk(), work)
    text = text.replace('\0', '')
    seen = '+++1.SBUG\rAB\r\n\r\nCDExyN\r\n+++1.LRA\r\r\n+++1.SBUG\rAB\r\n\r\nCDExyN\r\n+++'
    assert seen in text, f'{seen!r} is not in:\n{text[-3000:]!r}'
    say('sbug', counted)


def free():
    """The free programs' disk, as the page's drive 2 has it (tools/build_flex.py): SWEEP lists drive 0 and goes back
    to FLEX, and Small C starts. A FLEX text with CR LF, as KERMIT.TXT had, reads as one line end."""
    import build_flex
    assert flexdisk.from_flex_text(b'A\r\nB\rC\t\x03D\0') == 'A\nB\nC   D'
    keys = DATE + b'1.SWEEP\rX1.SMALLC\r'
    text, counted, _ = session('free', keys, system_disk(), build_flex.free_disk())
    text = text.replace('\0', '').replace('\r', '')
    for seen in ('X - Exit back to FLEX', 'Disk: SYSTEM', 'Exit\n\n\n+++1.SMALLC', "Ron Cain's Small-C V1.1"):
        assert seen in text, f'{seen!r} is not in:\n{text[-3000:]}'
    say('free', counted)


CLONE = os.environ.get('B8SCRIPT') or next((p for p in (os.path.join(ROOT, '..', n) for n in ('B8Script', 'b8script')) if os.path.isdir(p)),
                                          os.path.join(ROOT, '..', 'B8Script'))     # a clone of B8Script


def b8script():
    """B8Script's own 6809 build under FLEX: a program run by B8S, B8SF and B8SUF, FLEX's prompt again after each and
    FLEX as it was, and TSC's assembler making of B8S.ASM the same bytes as tools/asm09.py does."""
    import asm09
    import build_flex
    asmb = bool(build_flex.tsc())                 # (without it, the last part is left out)
    keys = (DATE + b'B8S SIEVE\r\xF91\r\xF8CAT B8S\rB8SF 0.SIEVE.B8S\r\xF92\r\xF8'
            b'B8SUF SIEVE\r\xF93\r\xF8' + (b'ASMB B8S.ASM 1.B8S.BIN +LS\r' if asmb else b''))
    text, counted, out = session('b8script', keys, build_flex.system_disk(CLONE), flexdisk.new(80, 72, 'WORK'))
    text = text.replace('\0', '').replace('\r', '')
    for seen in ('+++B8S SIEVE\nSIEVE: the BYTE benchmark.\nIterations? 1\n1 iterations\n\n1899 primes\n\n+++CAT B8S\n',
                 '+++B8SF 0.SIEVE.B8S\nSIEVE: the BYTE benchmark.\nIterations? 2\n2 iterations\n\n1899 primes\n\n+++B8SUF',
                 '+++B8SUF SIEVE\nSIEVE: the BYTE benchmark.\nIterations? 3\n3 iterations\n\n1899 primes\n\n+++',
                 *(['+++ASMB', '0 ERROR(S) DETECTED'] if asmb else [])):
        assert seen in text, f'{seen!r} is not in:\n{text[-3000:]}'
    if asmb:
        pieces, start = flexdisk.records(drive(out, 1).read('B8S.BIN'))
        ours = asm09.assemble(open(os.path.join(places.FLEX, 'B8S.ASM'), encoding='latin-1').read())
        assert image(pieces) == image(ours.runs()) and start == ours.start, 'ASMB and asm09 differ'
    say('b8script', counted)


def image(pieces):
    """{address: byte} of a program's pieces"""
    return {a + i: b for a, data in pieces for i, b in enumerate(data)}


JOBS = [('ASMB', b'ASMB B8S.ASM 1.B8S.BIN +LS\r'),
        ('BASIC', b'BASIC\r10 FOR I=1 TO 2000:X=X+I*2:NEXT I\r20 PRINT X\rRUN\rFLEX\r'),
        ('XBASIC', b'XBASIC\r10 FOR I=1 TO 2000:X=X+I*2:NEXT I\r20 PRINT X\rRUN\rFLEX\r'),
        ('B8S SIEVE', b'B8S SIEVE\r\xF91\r\xF8'), ('B8SF SIEVE', b'B8SF SIEVE\r\xF91\r\xF8'),
        ('B8SUF SIEVE', b'B8SUF SIEVE\r\xF91\r\xF8')]


def job(name, keys, more=None):
    """One of JOBS in a FLEX session, from the date typed. What the bench counted: steps and a 6809's cycles."""
    import build_flex
    _, counted, _ = session('speed-' + name.replace(' ', '-'), DATE + keys, build_flex.system_disk(CLONE),
                            flexdisk.new(80, 72, 'WORK'), more=more)
    words = counted.split()
    return int(words[0]), int(words[4])


def timed(name, keys):
    """A job's steps on VMH11, with the ROM's calls 10 and 11 in FLEX and without them (M6809_UNPATCH: FLEX's own
    code), and the 1 MHz 6809's cycles. The cycles come from the run without them, for the reference counts no cycles
    for a call to the ROM, and a real 6809 runs FLEX's own code."""
    own = dict(M6809_UNPATCH='1')
    if not BASE:                                  # FLEX's start and the date, once each way: taken off every job
        BASE.extend((job('base', b''), job('base', b'', more=own)))
    calls = job(name, keys)[0] - BASE[0][0]
    steps_own, cycles = (a - b for a, b in zip(job(name, keys, more=own), BASE[1]))
    return calls, steps_own, cycles


BASE = []


def speed():
    """How long the jobs take, from the command typed to FLEX's prompt again: on VMH11 (its steps, at 7,372,800 a
    second) and on a 6809 at 1 MHz (the reference's cycles). Disk time is in the first, not in the second."""
    lines = []
    for name, keys in JOBS:
        steps_, _, cycles = timed(name, keys)
        lines.append(f'{name:11}{steps_ * STEP:7.1f} s on VMH11, {cycles / 1e6:6.2f} s on a 1 MHz 6809: '
                     f'{cycles / 1e6 / (steps_ * STEP):.2f} of its speed')
    say('speed', '\n'.join(lines))


LOADS = [('CAT', b'CAT\r\x1B\x1B\x1B'), ('BASIC', b'BASIC\rFLEX\r'), ('XBASIC', b'XBASIC\rFLEX\r'),
         ('COPY', b'COPY 0.BASIC.CMD 1.BASIC.CMD\r')]


def loads():
    """How long FLEX takes to load and read files: CAT (the whole list, with Escape at each page), BASIC and XBASIC
    up to their prompt and out again, and a copy of BASIC.CMD from drive 0 to drive 1. On VMH11 with FLEX's own code
    and with the ROM's calls 10 and 11, and on a 6809 at 1 MHz."""
    lines = []
    for name, keys in LOADS:
        calls, own, cycles = timed(name, keys)
        lines.append(f"{name:8}{own * STEP:6.1f} s on VMH11 with FLEX's own code, "
                     f'{calls * STEP:5.1f} s with the calls '
                     f'({own:,} and {calls:,} steps), {cycles / 1e6:5.2f} s on a 1 MHz 6809')
    say('loads', '\n'.join(lines))


def profile():
    """Where the time goes in the jobs: the codes, postbytes and registers pushed and pulled that take the most
    steps. Each job's shares are worked out, and the table is their mean, so that no job counts for more."""
    share = {}
    for name, keys in JOBS:
        out = os.path.join(B, 'profile.txt')
        job(name, keys, more=dict(M6809_PROFILE=out))
        rows = [line.split() for line in open(out)]
        total = sum(int(w[2]) for w in rows if len(w) == 4)
        for w in rows:
            kind, key = (w[0], w[1]) if len(w) == 4 and w[0] in ('postbyte', 'mask') else ('code', w[0])
            n, steps_ = (int(w[2]), int(w[3])) if kind != 'code' else (int(w[1]), int(w[2]))
            had = share.setdefault((kind, key), [0, 0, 0])
            had[0] += steps_ / total / len(JOBS)
            had[1] += n
            had[2] += steps_
    lines = []
    for kind, title in (('code', 'code'), ('postbyte', 'postbyte'), ('mask', 'push or pull')):
        rows = sorted(((v, k[1]) for k, v in share.items() if k[0] == kind), reverse=True)
        lines.append(f'{title}: {100 * sum(v[0] for v, _ in rows):.0f}% of the steps')
        for (part, n, steps_), key in rows[:15 if kind == 'code' else 10]:
            lines.append(f'  {key:5} {100 * part:4.1f}%  {n:10,} times, {steps_ / n:5.0f} steps')
    say('profile', '\n'.join(lines))


OWN = dict(b8script=b8script, sbug=sbug, free=free, fuzz=fuzz, cputest=cputest, boot=boot, languages=languages, copy=copy, delete=delete, full=full, swap=swap, pulled=pulled,
           power=power, cardtool=cardtool)
MEASURES = dict(speed=speed, loads=loads, profile=profile)          # run only when named

if __name__ == '__main__':
    args = sys.argv[1:]
    if args[:1] == ['fuzz'] and len(args) == 2:
        FUZZ = float(args.pop())
    todo = args or list(OWN)
    OWN.update(MEASURES)
    setup()
    at_once(lambda name: OWN[name](), todo)
    print(f'{len(PASSED)} passed')
