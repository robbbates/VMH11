#!/usr/bin/env python3
"""CP/M in ROM bank 8: cpm.bin in the machine's model, with its strict card.

    python3 tools/test_cpm.py                 everything but 8080EXM: a minute or two
    python3 tools/test_cpm.py exm             8080EXM, all of it: 2.9 billion instructions (half an hour)
    python3 tools/test_cpm.py NAME ...        some of the tests: their names are at the end of this file. They run
                                              side by side, as many as there are processors
    python3 tools/test_cpm.py speed where use bytes     the numbers in docs/cpm.md
    --clone ../B8Script                       where a clone of github.com/robbbates/B8Script is

It needs a C compiler, and a clone of B8Script beside this repository. The tests of an 8080
(TST8080, 8080PRE, CPUTEST and 8080EXM) are not kept here, because their terms are not clear:
they are fetched from github.com/superzazu/8080 into banks/computers/cpm-disk/ext/ the first time.

Every run is checked three ways. The ROM's 8080 is held against a reference 8080 at every
instruction (tools/cpm_bench.c says how). What CP/M printed must be what the same keys give on
the reference alone, where the BIOS is a few lines of C. And the card afterwards is taken
apart with tools/card.py, and its files looked at.
"""
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import build_cpm                                        # noqa: E402
import card as cardfile                                 # noqa: E402
from asm80 import assemble                              # noqa: E402
import places                                             # noqa: E402
import steps                                            # noqa: E402

B = os.path.join(places.CPM, 'build')
EXT = os.path.join(places.CPM, 'ext')
ROM = places.rom('cpm.bin')
STEP = 1 / 7372800              # seconds
CLONE = os.path.join(ROOT, '..', 'B8Script')
PASSED = []
# tools/test_z80.py runs most of this file for ROM bank 9. These are what it changes, and B and ROM above:
FLAGS = []                      # for the C compiler
NAMES = 'KEYWAIT BOOTKEY HALT PCL PCH SPL SPH AA BB CC DD EE HH LL ZR MK CF HX'


def fetched(*path):
    """A file of the 8080 tests, which are fetched and not kept."""
    there = os.path.join(EXT, '8080')
    if not os.path.isdir(there):
        os.makedirs(EXT, exist_ok=True)
        subprocess.run(['git', 'clone', '--depth', '1', 'https://github.com/superzazu/8080', there], check=True)
    return open(os.path.join(there, *path), 'rb').read()


# A program of our own for the tests: it makes a file, and then for every key writes one record
# to it, until the key is q. So a record can be left waiting in the ROM while the keyboard is asked.
WRTEST = """
bdos    equ     5
        org     100h
        lxi     d,fcb
        mvi     c,22            ; make the file
        call    bdos
loop:   mvi     c,1             ; a key
        call    bdos
        cpi     'q'
        jz      done
        lxi     d,fcb
        mvi     c,21            ; write the next record: the 128 bytes at 80h
        call    bdos
        jmp     loop
done:   lxi     d,fcb
        mvi     c,16            ; close it
        call    bdos
        ret
fcb:    db      0,"WRTEST  DAT",0,0,0,0
        dw      0,0,0,0,0,0,0,0,0,0
"""


def test_files():
    """What the tests put on drive A:, beside what a ready card has."""
    out = [(n, fetched('cpu_tests', n)) for n in ('TST8080.COM', '8080PRE.COM', 'CPUTEST.COM', '8080EXM.COM')]
    out += [('T16K.COM', b'\xC9' + bytes(16383))]       # a program of 16K that returns at once: to time a load
    out += [('WRTEST.COM', assemble(WRTEST)[0])]
    out += [('BIG.ASM', big_source())]
    out += [('TWO.SUB', b'DIR $1\r\nSTAT $1\r\n'), ('DDT.SUB', b'XSUB\r\nDDT HELLO.COM\r\nD100,10F\r\nG0\r\n')]
    return out


def big_source():
    """A long program for CP/M's assembler: HELLO.ASM's lines, and then 600 more of every kind."""
    kinds = ['MOV A,B', 'MVI C,%d', 'LXI H,L%d', 'ADD M', 'CPI %d', 'JNZ L%d', 'CALL L%d', 'PUSH PSW', 'INX D', 'STA L%d',
             'DAD B', 'ANI %d', 'RET', 'XCHG', 'DCR E', 'LDA L%d', 'POP H', 'ORA A', 'SHLD L%d', 'RAL']
    lines = ['        ORG     100H']
    for i in range(600):
        kind = kinds[i % len(kinds)]
        lines.append(f'L{i}:'.ljust(8) + (kind % (i % 200) if '%d' in kind else kind) + f'         ; line {i}')
    return ('\r\n'.join(lines) + '\r\n        END\r\n').encode()


def cfg():
    """What the bench has to know of the ROM, from the assembler's names. And: do the ROM, the
    BIOS and tools/card.py agree where things are?"""
    names = json.load(open(ROM[:-4] + '.json'))['symbols']
    same = dict(CCP=cardfile.CCP, BIOS=cardfile.BIOS, SYSSECS=cardfile.SYSTEM_SECTORS, SDBUF=cardfile.PRIVATE)
    wrong = [k for k, v in same.items() if names[k] != v]
    assert not wrong, f'{ROM[:-4]}.asm and tools/card.py do not agree on {wrong}'
    out = dict(CCP=cardfile.CCP, BDOS=cardfile.BDOS, BIOS=cardfile.BIOS, SYSSECS=cardfile.SYSTEM_SECTORS, PRIVATE=cardfile.PRIVATE)
    out.update({k: names[k] for k in NAMES.split()})
    return out


SECTIONS = [(";  The 8080's instructions", 0), (";  The BIOS's calls", 2), (';  The SD card', 3), (';  Starting', 4)]
CLASSES = ['the instruction itself', 'fetching the next and going to it', "the BIOS's calls, without the card", 'the card', 'starting']


def classes():
    """For every byte of the ROM, what it is for: CLASSES. The listing is in the order of the source,
    so a byte's part of the source says. Fetching is every NEXT, and the two pieces it leads to."""
    listing = json.load(open(ROM[:-4] + '.json'))['listing']
    out, now, piece, fetch = bytearray(16384), 0, '', False
    for i, (at, code, text, kind) in enumerate(listing):
        words = text.split(';')[0].split()
        now = next((c for banner, c in SECTIONS if text.startswith(banner)), now)
        if kind == 'source' and words[:1] in (['PLACE'], ['LOOSE']):
            piece = ''
        if kind == 'source' and words and words[0].endswith(':') and not piece:
            piece = words[0][:-1]
        if words[-2:] == ['INC', 'PCL'] or (words[:1] == ['LDA'] and listing[i + 1][2].split() == ['ADDS', 'PCL']):
            fetch = True
        if code and kind != 'pad':
            out[at:at + len(code)] = bytes([1 if fetch or piece in ('NEXTC', 'GO') else now]) * len(code)
        if words == ['JMP', 'NEXTC']:
            fetch = False
    return bytes(out)


def setup():
    os.makedirs(B, exist_ok=True)
    bench, source = os.path.join(B, 'bench'), os.path.join(HERE, 'cpm_bench.c')
    header = steps.write_header()
    if not os.path.exists(bench) or os.path.getmtime(bench) < max(map(os.path.getmtime, (source, os.path.join(HERE, 'z80_ref.h'), os.path.join(HERE, 'model.c'), header))):
        subprocess.run(['cc', '-O3', '-w', *FLAGS, '-o', bench, source], check=True)
    open(os.path.join(B, 'rom.cfg'), 'w').write(''.join(f'{k}={v}\n' for k, v in cfg().items()))
    open(os.path.join(B, 'classes.bin'), 'wb').write(classes())
    open(os.path.join(B, 'rom.watch'), 'w').write(''.join(line + '\n' for line in json.load(open(ROM[:-4] + '.json'))['watch']))
    made = build_cpm.card(CLONE)
    for name in sorted(os.listdir(places.programs('basic'))):       # BASIC's files, on our own part of the card
        made.write(name.encode(), cardfile.as_text(open(os.path.join(places.programs('basic'), name), 'rb').read()))
    for name, data in test_files():
        made.drive('A').add(name, data)
    made.save(os.path.join(B, 'card.img'))
    return made


def image(name, card):
    """Write a card for a test to start with."""
    card.save(os.path.join(B, name))
    return name


def run(name, keys, card='card.img', rom=True, budget=30e9, hits=False, opts=None, card2=None, minds=None, gap=400):
    """Type keys at CP/M. Returns what it printed, the counts, and the card afterwards."""
    env = dict(os.environ, MODEL_CARD=os.path.join(B, card), MODEL_CARD_OUT=os.path.join(B, name + '.img'),
               CPM_MAX=str(int(budget)), CPM_CLASS=os.path.join(B, 'classes.bin'),
               MODEL_WATCH=os.path.join(B, 'rom.watch'), CPM_GAP=str(gap))
    if hits:
        env['CPM_HIT'] = '1'
    if opts:
        env['MODEL_CARD_OPTS'] = opts
    if card2:
        env['MODEL_CARD2'] = os.path.join(B, card2)
    if minds is not None:
        env['CPM_MINDS'] = str(minds)
    stats = os.path.join(B, name + ('.json' if rom else '.ref.json'))
    cmd = [os.path.join(B, 'bench')] + (['rom', ROM] if rom else ['ref']) + [os.path.join(B, 'rom.cfg'), stats]
    done = subprocess.run(cmd, input=keys, capture_output=True, env=env)
    if b'WRONG' in done.stderr or b'fault:' in done.stderr or not (opts or card2) and (done.returncode or b'card:' in done.stderr):     # (a card that comes or goes in the
                                                                # middle of a byte may complain, as in tools/test_card.py)
        sys.exit(f'{name}: {done.stderr.decode()[-1500:]}\n{done.stdout.decode("latin1")[-600:]}')
    return done.stdout.decode('latin1'), json.load(open(stats)), cardfile.Card.load(os.path.join(B, name + '.img'))


def both(name, keys, **more):
    """On the ROM and on the reference alone: what is printed must be the same, and the card too."""
    out, stats, card = run(name, keys, **more)
    less = {k: v for k, v in more.items() if k in ('card', 'card2', 'gap')}
    out2, stats2, card2 = run(name + '.ref', keys, rom=False, budget=more.get('budget', 30e9) / 20, **less)
    assert stats['ended'] == 'needkey', f'{name}: it ended with {stats["ended"]}'
    assert out == out2, f'{name}: the ROM printed\n{out[-2000:]}\nand the reference\n{out2[-2000:]}'
    assert card.sectors == card2.sectors, f'{name}: the two cards differ'
    return out, stats, card


def seconds(stats, first=0, last=None):
    """From one event to another: the steps, as seconds. An event is a key given, or the end."""
    e = stats['events']
    return (e[-1 if last is None else last]['steps'] - e[first]['steps']) * STEP


def speed(stats, where=None):
    """How fast against an 8080 at 2 MHz: its clock periods as seconds, over the steps as seconds."""
    if where:
        n, steps, clocks = stats['where'][where]
    else:
        steps, clocks = sum(w[1] for k, w in stats['where'].items() if k != 'biosrom'), sum(w[2] for w in stats['where'].values())
    return (clocks / 2e6) / (steps * STEP) if steps else 0


def say(name, text):
    print(f'{name:9}{text}', flush=True)
    PASSED.append(name)


def returns(stats):
    """Which events are the Return key."""
    return [i for i, x in enumerate(stats['events']) if x['key'] == 13]


# ---------------------------------------------------------------- what the study tested
def ccp():
    """The CCP's own commands."""
    keys = (b'DIR\rTYPE HELLO.ASM\rREN NEW.ASM=HELLO.ASM\rDIR *.ASM\rERA NEW.ASM\rDIR *.ASM\r'
            b'SAVE 3 MEM.BIN\rDIR *.BIN\rUSER 1\rDIR\rSAVE 1 ONE.BIN\rDIR\rUSER 0\rDIR ONE.BIN\rB:\rDIR\rA:\r')
    out, stats, card = both('ccp', keys)
    assert 'Hello from VMH11' in out and 'A: NEW      ASM' in out and 'A: MEM      BIN' in out
    assert out.count('NO FILE') == 3, out
    f = card.drive('A').files()
    assert len(f['MEM.BIN']) == 768 and 'HELLO.ASM' not in f and 'NEW.ASM' not in f and 'ONE.BIN' not in f
    say('ccp', f'DIR, TYPE, REN, ERA, SAVE and USER: {stats["instr"]:,} instructions, all as the reference has them')


def path():
    """A command that is not where you are is looked for in area 0: on drive A:, or on the drive that was named. It runs where you are."""
    start = build_cpm.card(CLONE)
    start.drive('C').add('DUMPC.COM', start.drive('A').files()['DUMP.COM'])
    keys = (b'USER 3\rSAVE 1 HERE.BIN\rSTAT *.*\rDUMP HERE.BIN\r \rNOSUCH\rDIR\r'            # from area 3 of A:
            b'B:\rSAVE 2 THERE.BIN\rSTAT *.*\rC:DUMPC THERE.BIN\r \rB:STAT\rDUMPC\rDIR\r'       # from area 3 of B:. STAT is not on B:, and DUMPC is not on A:
            b'USER 0\rDIR\rSTAT\rA:\rDIR *.BIN\r')
    out, stats, card = both('path', keys, card=image('path0.img', start), budget=8e9)
    assert out.count('Bytes Remaining') == 2 and 'HERE.BIN' in out and 'THERE.BIN' in out, out
    assert [line for line in out.replace('\r', '').split('\n') if line.endswith('?')] == ['NOSUCH?', 'B:STAT?', 'DUMPC?'], out
    assert out.count('0000 ') == 2 and 'A: HERE     BIN' in out and 'B: THERE    BIN' in out and out.count('NO FILE') == 2, out
    say('path', 'from area 3 of drives A: and B:, STAT and DUMP run off A:, area 0, and see the files that are where you are. C:NAME finds one in area 0 of C:. What is nowhere is said')


def tests():
    """Three tests of an 8080."""
    for name, wants in (('TST8080', 'CPU IS OPERATIONAL'), ('8080PRE', '8080 Preliminary tests complete'), ('CPUTEST', 'CPU TESTS OK')):
        out, stats, _ = both(name.lower(), name.encode() + b'\r', budget=4e9)
        assert wants in out and out.rstrip().endswith('A>'), out
        say(name.lower(), f'{wants}: {stats["instr"]:,} instructions, {seconds(stats, 1):.1f} s, '
            f'{speed(stats, "program"):.2f} of an 8080 at 2 MHz')


def exm():
    """8080EXM, all of it. Its 25 parts have nothing to do with each other: it goes through a table of them. So each
    runs as a program of its own, which is 8080EXM with that one part in the table, as many at a time as there are processors."""
    whole, table = fetched('cpu_tests', '8080EXM.COM'), 0x13A - 0x100
    parts = [whole[i:i + 2] for i in range(table, table + 50, 2)]
    assert whole[table + 50:table + 52] == bytes(2) and bytes(2) not in parts, 'it is another 8080EXM'
    card = build_cpm.card(CLONE)
    for i, part in enumerate(parts):
        card.drive('B').add(f'EXM{i}.COM', whole[:table] + part + bytes(2) + whole[table + 4:])
    image('exm0.img', card)

    def one(i):
        out, stats, _ = run(f'exm{i}', b'B:EXM%d\r' % i, card='exm0.img', budget=400e9)
        said = [line for line in out.splitlines() if 'crc' in line]
        print(*said, flush=True)                        # (each as it is done, for the longest takes half an hour)
        assert len(said) == 1 and 'PASS!' in said[0] and 'ERROR' not in out and 'Tests complete' in out, out
        return stats['where']['program']
    longest = 2                                         # sums with a register: five sixths of it all. So it starts first
    ran = at_once(one, sorted(range(25), key=lambda i: i != longest))
    n, steps, clocks = (sum(counts[k] for counts in ran) for k in range(3))
    say('8080exm', f'all 25 parts: {n:,} instructions, {steps * STEP / 3600:.2f} hours on the machine, {clocks / 2e6 / (steps * STEP):.2f} of an 8080 at 2 MHz')


PI = '3.14159265358979323846264338327'


def b8s():
    """Robb's own CP/M program, B8Script, runs two of its programs from files."""
    out, stats, _ = both('pi', b'D:\rB8S PI.B8S\r\xfc30\r\xfc', budget=4e9)
    digits = ''.join(c for c in out.split('30\r')[-1] if c.isdigit())
    assert digits.startswith(PI.replace('.', '')[:30]), out
    say('b8s pi', f'30 digits of pi, right: {stats["where"]["program"][0]:,} instructions, {seconds(stats, -3):.1f} s, '
        f'{speed(stats, "program"):.2f} of an 8080 at 2 MHz')
    out, stats, _ = both('sieve', b'D:\rB8S SIEVE.B8S\r\xfc1\r\xfc', budget=20e9)
    assert '1899 primes' in out, out
    say('b8s sieve', f'1 pass, 1899 primes: {stats["where"]["program"][0]:,} instructions, {seconds(stats, -3):.1f} s, '
        f'{speed(stats, "program"):.2f} of an 8080 at 2 MHz')


def pip():
    """Copy files with PIP: to another name, and to another drive. Each copy is the same byte for byte."""
    out, stats, card = both('pip', b'PIP COPY.COM=PIP.COM\rPIP B:=A:ASM.COM\rPIP B:TEST.ASM=A:BIG.ASM[V]\rDIR B:\r', budget=8e9)
    a, b, was = card.drive('A').files(), card.drive('B').files(), START.drive('A').files()
    assert a['COPY.COM'] == was['PIP.COM'] and b['ASM.COM'] == was['ASM.COM'] and b['TEST.ASM'] == was['BIG.ASM'], 'a copy is not the same'
    first = returns(stats)[0]
    say('pip', f'three files copied, each the same byte for byte. PIP.COM, 7,424 bytes, in {seconds(stats, first, first + 1):.1f} s')


def asm():
    """Assemble a program with CP/M's own assembler, load it, and run it."""
    out, stats, card = both('asm', b'ASM HELLO\rLOAD HELLO\rHELLO\rASM BIG\rLOAD BIG\rDUMP HELLO.COM\r', budget=40e9)
    assert 'Hello from VMH11' in out and out.count('END OF ASSEMBLY') == 2 and '0000 0E 09 11 09 01 CD 05 00 C9 48 65 6C 6C 6F' in out, out
    assert card.drive('A').take('BIG.HEX').count(b'\n') > 60 and len(card.drive('A').files()['BIG.COM']) >= 1024
    cr = returns(stats)
    say('asm', f'ASM, LOAD, run and DUMP. HELLO.ASM assembles in {seconds(stats, cr[0], cr[0] + 1):.1f} s, '
        f'and BIG.ASM, {len(big_source()):,} bytes with its listing, in {seconds(stats, cr[3], cr[3] + 1):.0f} s')


def power():
    """Files are kept over a power-off, and a warm start (Ctrl-C) comes back to the prompt."""
    out, stats, card = both('power', b'SAVE 2 KEEP.BIN\rERA HELLO.ASM\r\xffDIR KEEP.BIN\rDIR HELLO.ASM\r\x03DIR KEEP.BIN\r')
    assert out.count('CP/M 2.2') == 2 and out.count('A: KEEP     BIN') == 2 and 'NO FILE' in out, out
    say('power', 'a file saved before the power went off is there after it, and one erased is not')


def reset():
    """The reset button starts CP/M again."""
    out, stats, card = run('reset', b'DIR *.BIN\r\xfeDIR *.ASM\r')
    assert out.count('CP/M 2.2') == 2 and 'HELLO    ASM' in out
    say('reset', 'the reset button starts CP/M again')


def nocard():
    """With no card in, the ROM says so and waits. With one in, any key starts CP/M."""
    out, stats, card = run('nocard', b' DIR *.ASM\r', opts='out=1,back=40000')
    assert out.startswith('\r\nCard?') and 'CP/M 2.2' in out and 'HELLO    ASM' in out, out
    ours = cardfile.Card()                              # and a card of ours with no CP/M on it is no better
    ours.format()
    ours.write(b'A.BAS', b'10 REM\r\n')
    out, stats, card = run('nocpm', b' ', card=image('ours.img', ours), budget=1e9)
    assert out.count('Card?') == 2 and 'CP/M' not in out and card.read(b'A.BAS') == b'10 REM\r\n', out
    say('nocard', 'no card at power-on, or a card with no CP/M: "Card?", and with the right card in, a key starts CP/M')


def pulled():
    """The card is pulled out while CP/M reads the directory, and put back. CP/M says Bad Sector; Ctrl-C starts it again."""
    boot = run('pulled0', b'')[1]['events'][-1]
    clocks = boot['reads'] * 514 * 8                # the clocks so far, near enough: pull it a few sectors into what follows
    out, stats, card = run('pulled', b'SAVE 1 X.BIN\r\x03SAVE 1 X.BIN\r\x03DIR X.BIN\r', opts=f'pull={clocks + 12 * 4200},back=3000')
    assert 'Bad Sector' in out and out.rstrip().endswith('A>') and 'A: X        BIN' in out.split('Bad Sector')[1], out
    assert len(card.drive('A').files()['X.BIN']) == 256 and len(card.drive('A').files()) == len(START.drive('A').files()) + 1
    say('pulled', 'the card pulled out in the middle: "Bdos Err On A: Bad Sector", and after Ctrl-C all is well')


def own():
    """B8Script's and BASIC's files are on the same card, and CP/M has left them alone."""
    ours = lambda card: {n: s for n, s in card.sectors.items() if n >> 16 in cardfile.FOLDERS.values() and any(s)}
    before = cardfile.Card.load(os.path.join(B, 'card.img'))
    out, stats, card = run('own', b'PIP B:=A:*.COM\rERA D:*.B8S\r')
    assert before.ours() and ours(before) == ours(card) and len(before.files()) == 6
    say('own', f'the card has BASIC\'s {len(before.files())} files in our own folders, and they are as they were after CP/M copied to B: and erased on D:')


# ---------------------------------------------------------------- what the study left
def ed():
    """CP/M's editor: a new file, and then a change to it."""
    keys = (b'ED TEST.TXT\ri\rline one\rline two\rline three\r\x1ae\rTYPE TEST.TXT\r'
            b'ED TEST.TXT\r#a\rb\r2l\rk\ri\rLINE THREE\r\x1ab#t\re\rTYPE TEST.TXT\rDIR TEST.*\r')
    out, stats, card = both('ed', keys, budget=8e9)
    f = card.drive('A')
    assert f.take('TEST.TXT') == b'line one\r\nline two\r\nLINE THREE\r\n' and f.take('TEST.BAK').split(b'\x1a')[0] == b'line one\r\nline two\r\nline three\r\n', out
    assert 'NEW FILE' in out
    say('ed', 'ED makes a file of three lines, and then changes one: TEST.TXT and TEST.BAK are right')


def ddt():
    """CP/M's debugger: list, dump, trace (which is RST 7, the code at the ROM's last byte), set and go."""
    keys = b'ASM HELLO.AAZ\rLOAD HELLO\rDDT HELLO.COM\rl100,108\rd100,11f\rt3\rx\rs100\r3e\r\r.\rl100,101\rg0\rDIR HELLO.*\r'
    out, stats, card = both('ddt', keys, budget=8e9)
    assert 'DDT VERS 2.2' in out and 'MVI  C,09' in out and 'CALL 0005' in out and 'MVI  A,' in out, out
    assert stats['ops'][0xFF][0] >= 3, 'DDT did not trace with RST 7'
    say('ddt', f'DDT lists, dumps, traces three instructions with RST 7 ({stats["ops"][0xFF][0]} of them), changes a byte and leaves')


def submit():
    """SUBMIT runs the commands of a file, and XSUB lets it type at a program."""
    out, stats, card = both('submit', b'ASM HELLO.AAZ\rLOAD HELLO\rSUBMIT TWO *.ASM\rSUBMIT DDT\r', budget=8e9)
    assert 'A>DIR *.ASM' in out and 'A>STAT *.ASM' in out and 'HELLO    ASM' in out and 'Bytes Remaining' in out, out
    assert '(xsub active)' in out and '0100 0E 09 11' in out and '$$$.SUB' not in card.drive('A').files(), out
    say('submit', 'SUBMIT runs a file of two commands with a parameter, and with XSUB a session of DDT')


def stat():
    """STAT: the room on a drive, the sizes of files, the drive's numbers, and read-only."""
    keys = (b'STAT\rSTAT *.COM\rSTAT DSK:\rSTAT B:\rSTAT VAL:\rSTAT DEV:\rSTAT HELLO.ASM $R/O\rERA HELLO.ASM\r \r'
            b'STAT HELLO.ASM $R/W\rERA HELLO.ASM\rDIR HELLO.ASM\rSTAT B:=R/O\rSAVE 1 B:X.BIN\r \rSAVE 1 B:X.BIN\rDIR B:\r')
    out, stats, card = both('stat', keys, budget=8e9)
    assert 'A: R/W, Space: ' in out and '65280: 128 Byte Record Capacity' in out and ' 8160: Kilobyte Drive  Capacity' in out, out
    assert '  512: 32  Byte Directory Entries' in out and '  256: Sectors/ Track' in out and '    1: Reserved Tracks' in out, out
    assert 'Bdos Err On A: File R/O' in out and 'Bdos Err On B: R/O' in out and 'NO FILE' in out, out
    assert list(card.drive('B').files()) == ['X.BIN']
    say('stat', 'STAT has the drive\'s numbers right: 8,160K, 512 entries, 256 records a track, one track kept back. Read-only works, for a file and for a drive')


def drives():
    """Drives C: and D:, and the last ones: E:, L:, M: and P:, which are in other 65,536s of the card's sectors."""
    keys = (b'PIP C:=A:*.COM\rC:\rDIR\rSTAT\rA:PIP D:X.COM=C:PIP.COM[V]\rD:\rX A:Y.COM=D:X.COM\rERA C:ASM.COM\rDIR C:ASM.COM\r'
            b'A:\rSTAT C:\rSTAT D:\rPIP E:=STAT.COM\rPIP L:=E:STAT.COM\rPIP M:=L:STAT.COM\rPIP P:=M:STAT.COM\rP:\rSTAT P:\rDIR\rSAVE 3 L:Z.BIN\rQ:\r \r')
    out, stats, card = both('drives', keys, budget=40e9)
    a, c, d, e, l, m, p = (card.drive(x).files() for x in 'ACDELMP')
    was = START.drive('A').files()
    coms = {n: f for n, f in was.items() if n.endswith('.COM')}
    assert {**c, 'ASM.COM': was['ASM.COM']} == coms and 'ASM.COM' not in c, sorted(c)
    assert d == {**START.drive('D').files(), 'X.COM': was['PIP.COM']} and a['Y.COM'] == was['PIP.COM']
    assert e == m == p == {'STAT.COM': was['STAT.COM']} and set(l) == {'STAT.COM', 'Z.BIN'} and l['STAT.COM'] == was['STAT.COM'], (list(e), list(l), list(m), list(p))
    assert out.count('Bdos Err On Q: Select') == 1 and 'P: STAT     COM' in out and not any(card.drive(x).files() for x in 'BFGHIJKNO'), out
    say('drives', f'C: and D:: {len(c) + 1} programs copied to C:, PIP run from D:, and a copy from D: back to A:. Every one is the same byte for byte. And from A: to E:, L:, M: and P:, where it runs')


def kinds():
    """Which files are texts? The name has to say so, and what is in them. tools/card.py and the page (simulator/machine.js) agree,
    and a file that is no text goes on a drive to the byte."""
    texts = {'A.ASM': b'\tORG 100H\n', 'P.H': b'#define A 1\n', 'M.LIB': b'FOO MACRO\n ENDM\n', 'NOTE.TXT': 'caf\u00e9\n'.encode(), 'OLD.DOC': b'text\r\n\x1aleft over', 'E.TXT': b''}
    others = {'LIBC.LIB': b'\x0a\0lib\x1a' + bytes(range(256)), 'WS.DOC': b'Hell\xef wor\xec\xe4\x8d\nsoft\r\n\x1a', 'BOLD.DOC': b'\x02bold\x02\n\x1a',
              'MS.BAS': b'\xff\x10\x80\x0a\0\x91\x1a\0', 'P.COM': b'\n\x1a\n'}
    drive, files = cardfile.Card(), {**texts, **others}
    drive.format(), drive.put_cpm()
    for name, data in files.items():
        assert cardfile.is_text(name, data) == (name in texts), name
        drive.drive('A').add(name, data)
        got = drive.drive('A').files()[name]
        assert got == (data if name in others else cardfile.as_text(data.split(b'\x1a')[0], last=False)).ljust(len(got), b'\0' if name in others else b'\x1a'), name
    js = """const { Card } = require(process.argv[1]), files = JSON.parse(process.argv[2]), c = new Card(), out = {}; c.format(); c.cpmFormat(0);
        for (const n in files) { c.cpmAdd(0, n, Uint8Array.from(Buffer.from(files[n], 'hex'))); out[n] = Buffer.from(c.cpmTake(0, n)).toString('hex'); }
        console.log(JSON.stringify(out))"""
    done = subprocess.run(['node', '-e', js, os.path.join(HERE, '..', 'simulator', 'machine.js'), json.dumps({n: d.hex() for n, d in files.items()})],
                          capture_output=True, text=True, check=True)
    page = {n: bytes.fromhex(d) for n, d in json.loads(done.stdout).items()}
    assert page == {n: drive.drive('A').take(n) for n in files}
    say('kinds', f'{len(texts)} texts and {len(others)} files that only have a text\'s name, on a drive and off it, by the tool and by the page')


def fulldir():
    """A directory with every one of its 512 entries taken."""
    start = build_cpm.card(CLONE)
    b = start.drive('B')
    for i in range(506):
        b.add(f'F{i:03}.TXT', b'file %d\r\n' % i if i < 400 else b'')          # (a file with nothing in it takes no block, and there are only 509)
    keys = b'B:\r' + b''.join(b'SAVE 1 N%d.BIN\r' % i for i in range(8)) + b'DIR N*.*\rTYPE F249.TXT\rERA F1??.TXT\rSAVE 1 N9.BIN\rA:STAT B:\r'
    out, stats, card = both('fulldir', keys, card=image('fulldir0.img', start), budget=20e9)
    files = card.drive('B').files()
    assert out.count('NO SPACE') == 2 and 'file 249' in out and len(files) == 506 - 100 + 6 + 1, (out.count('NO SPACE'), len(files))
    assert all(files[f'F{i:03}.TXT'].startswith(b'file %d\r\n' % i) for i in range(400) if not 100 <= i < 200)
    assert card.drive('B').free()[1] == 512 - 413
    say('fulldir', 'a directory of 512 entries: 506 files from the PC and 6 more from CP/M fill it, the next two get "NO SPACE", and erasing makes room')


def fulldrive():
    """A drive with no room left. One big file takes all but one block, and files with nothing in them
    all but one of the directory's entries."""
    start = build_cpm.card(CLONE)
    d = start.drive('E')
    filler = (bytes(range(251)) * 33300)[:16384 * 508]          # 8,128K, in 64 entries
    d.write('FILL.BIN', filler)
    empty = {f'E{i:03}': b'' for i in range(447)}
    for name in empty:
        d.write(name, b'')
    assert d.free() == (1, 1)
    keys = (b'STAT E:\rPIP E:=A:DUMP.COM\rSTAT E:\rPIP E:=A:LOAD.COM\rERA E:DUMP.COM\rPIP E:=A:XM.ASM\rSTAT E:\rDIR E:X*.*\r'
            b'ERA E:*.$$$\rPIP E:=A:XSUB.COM\rDIR E:X*.*\r')
    out, stats, card = both('fulldrive', keys, card=image('fulldrive0.img', start), budget=40e9)
    files, was = card.drive('E').files(), START.drive('A').files()
    assert 'Bytes Remaining On E: 16k' in out and 'Bytes Remaining On E: 0k' in out and 'NO DIRECTORY SPACE' in out and 'DISK WRITE ERROR' in out, out
    assert files == {**empty, 'FILL.BIN': filler, 'XSUB.COM': was['XSUB.COM']} and card.drive('E').free() == (0, 0)
    say('fulldrive', 'a drive with one block and one directory entry left: a file of one block fits, the next gets "NO DIRECTORY SPACE", '
        'one of two blocks "DISK WRITE ERROR" (PIP leaves its empty XM.$$$ behind, as it always did), and the 8 MB that were there are untouched')


def swap():
    """One card is taken out and another put in, at the prompt. CP/M must not write what it knows of the first card on to the second."""
    other = build_cpm.card(CLONE)
    a = other.drive('A')
    for name in list(a.files()):
        if name.endswith('.ASM'):
            a.delete(name)
    a.add('OTHER.TXT', b'the other card\r\n')
    was = other.drive('A').files()
    keys = b'DIR *.TXT\rSAVE 1 A.BIN\r\xfbDIR *.TXT\r\x03DIR *.TXT\rSAVE 1 B.BIN\rTYPE OTHER.TXT\r'
    out, stats, card = run('swap', keys, card2=image('other.img', other), budget=8e9)
    now = card.drive('A').files()
    assert 'Bad Sector' in out and 'the other card' in out and 'A.BIN' not in now, out
    assert {n: f for n, f in now.items() if n != 'B.BIN'} == was and len(now['B.BIN']) == 256
    # and with a file half written: the record that waits must not go to the card that was put in
    keys = b'WRTEST\rab\xfbc\r\x03DIR WRTEST.*\r'
    out, stats, card = run('swap2', keys, card2='other.img', budget=8e9)
    assert 'Not written' in out and card.drive('A').files() == was, out
    say('swap', 'a card changed for another: the first read says "Bad Sector", Ctrl-C starts the new card, and it has only its own files. '
        'A record that was waiting is not written to it: "Not written"')


def paste():
    """A program from the PC with the terminal alone: the text of a hex file is pasted at PIP at the line's
    full speed, 115,200 baud, and LOAD makes the program. The UART's flow control holds the terminal back."""
    _, _, card = both('paste0', b'ASM BIG\rLOAD BIG\r', budget=20e9)
    hexfile, program = card.drive('A').take('BIG.HEX'), card.drive('A').files()['BIG.COM']
    for minds in (0, 4):                                # the terminal stops at once, or sends 4 more first, as a USB adapter does
        out, stats, card = both(f'paste{minds}', b'PIP NEW.HEX=CON:\r\xfa' + hexfile + b'\x1a\xfaLOAD NEW\rDIR NEW.*\r', budget=20e9, minds=minds)
        f = card.drive('A')
        assert stats['lost'] == 0 and f.take('NEW.HEX') == hexfile and f.files()['NEW.COM'] == program, stats['lost']
    paste_at = next(i for i, e in enumerate(stats['events']) if e['what'] == 'paste')
    took = seconds(stats, paste_at, paste_at + 1)
    out, stats, _ = run('paste-1', b'PIP NEW.HEX=CON:\r\xfa' + hexfile + b'\x1a\xfa\x03', budget=20e9, minds=-1)
    assert stats['lost'] > 0
    say('paste', f'a hex file of {len(hexfile):,} characters pasted at PIP at 115,200 baud, and LOAD: nothing lost, in {took:.0f} s, '
        f'{len(hexfile) / took:.0f} characters a second. (With a terminal that does not mind the UART, {stats["lost"]:,} are lost)')


def lost():
    """A changed sector that cannot be written: the card says of every sector, from a moment on, that it did not take it."""
    out, stats, card = run('lost', b'WRTEST\rab\xf9c\xf8dq' + b'DIR WRTEST.*\r', budget=8e9)
    assert out.count('Not written') == 1 and 'Bad Sector' not in out and 'WRTEST   DAT' in out, out
    out, stats, card = run('lost2', b'WRTEST\rab\xf9cq\r\xf8\x03DIR\r', budget=8e9)
    assert out.count('Not written') == 1 and 'Bdos Err On A: Bad Sector' in out and out.rstrip().endswith('A>'), out
    out, stats, card = run('lost3', b'\xf9SAVE 1 X.BIN\r\x03\xf8SAVE 1 Y.BIN\rDIR ?.BIN\r', budget=8e9)
    assert 'Bdos Err On A: Bad Sector' in out and 'Y        BIN' in out and 'Not written' not in out, out
    out, stats, card = run('lost4', b'PIP B:=A:PIP.COM\r\xf9PIP B:X.COM=A:PIP.COM\r\x03\xf8DIR B:\r', budget=8e9)
    assert 'Bdos Err On B: Bad Sector' in out and card.drive('B').files()['PIP.COM'] == START.drive('A').files()['PIP.COM'], out
    say('lost', 'a card that stops taking sectors: a record that was waiting when the keyboard was asked gives "Not written", '
        'and anything written to the disk after that "Bad Sector"')


def slow():
    """A big card may be busy for half a second after it took a sector. The ROM's wait is counted in bytes, so a ROM that is
    made faster waits a shorter time: this card is busy for 17,000 bytes, 0.52 seconds. And a card may take a second to
    start: one that is never ready must have been asked for longer than that before the ROM gives up."""
    out, stats, card = run('slow', b'SAVE 1 Y.BIN\rDIR Y.*\r', opts='busy=17000', budget=8e9)
    assert 'Bad Sector' not in out and 'Y        BIN' in out and card.drive('A').files()['Y.BIN'][:3], out
    out, stats, _ = run('never', b'', opts='tries=1000')
    took = stats['steps'] * STEP
    assert 'Card?' in out and 1.1 < took < 2, took
    say('slow', f'a card that is busy for half a second after every sector it is given: a file is saved all the same. One that is never ready is given up after {took:.1f} s')


def tinybas():
    """B8Script runs Tiny BASIC, and TREK.BAS is typed into that and played."""
    trek = open(os.path.join(places.CPM, 'programs', 'TREK.BAS'), 'rb').read().replace(b'\r\n', b'\r')
    keys = b'D:\rB8S TINYBAS.B8S\r\xfc' + b'PRINT 6*7\r' + trek + b'LIST 100\rRUN\r3\r1\r2\r3\r2\r50\r1\r4\r4\r3\r\x03\x03\xfc'
    out, stats, _ = both('tinybas', keys, budget=120e9)
    assert '42' in out and 'MAKING A GALAXY' in out and out.count('QUADRANT') >= 3 and '1 WARP  2 PHASERS  3 MAP' in out, out[-3000:]
    assert out.rstrip().endswith('D>'), out[-300:]
    say('tinybas', f'B8S TINYBAS.B8S, TREK.BAS typed in, {len(trek):,} characters, listed, run and played: '
        f'{stats["instr"]:,} instructions, {stats["steps"] * STEP / 60:.1f} minutes of the machine\'s time')


def listing():
    """BASIC.B8S, which is Tiny BASIC in B8Script with a part in front, reads a listing from a file and runs it. With no name it is Tiny BASIC as ever."""
    burns = [0, 0, 0, 0, 20, 0, 10, 30, 30, 5, 5, 5, 5, 5, 5]
    keys = (b'D:\rB8S BASIC.B8S LANDER.BAS\r\xfc' + b''.join(b'%d\r' % b for b in burns) + b'0\rLIST 20\r\x03\x03\xfc'
            b'B8S BASIC.B8S\r\xfc10 PRINT 6*7\rRUN\r\x03\x03\xfcB8S BASIC.B8S NOSUCH.BAS\r\xfcPRINT 9*9\r\x03\x03\xfc')
    out, stats, _ = both('listing', keys, budget=60e9)
    steps = [e['steps'] for e in stats['events']]
    wait = max(b - a for a, b in zip(steps, steps[1:])) * STEP              # (from the command to the first key that the game asks for)
    assert out.count('DOWN AT 5') == 1 and 'A PERFECT LANDING' in out and '>LIST 20\r\n20 H=500:V=50:F=120' in out, out
    assert '\r\n42\r\n' in out and 'No such file.' in out and '\r\n81\r\n' in out and out.rstrip().endswith('D>'), out
    say('listing', f'B8S BASIC.B8S LANDER.BAS: the listing comes off the drive and runs, {wait:.0f} s after the command, and lands. With no name, and with a wrong one, Tiny BASIC is at its prompt')


def games():
    """Super Star Trek, in B8Script: a few commands."""
    out, stats, _ = both('supertrk', b'D:\rB8S SUPERTRK.B8S\r\xfc hlg qn\xfc', budget=120e9)
    assert out.rstrip().endswith('D>'), out[-600:]
    say('supertrk', f'B8S SUPERTRK.B8S: help, a long-range scan, the map and quit, {stats["steps"] * STEP:.0f} s of the machine\'s time')


# ---------------------------------------------------------------- the numbers in docs/cpm.md
WORK = [('pi', 'B8Script, `PI`, 30 digits', b'D:\rB8S PI.B8S\r\xfc30\r\xfc', 4e9),
        ('sieve', 'B8Script, `SIEVE`, 1 pass', b'D:\rB8S SIEVE.B8S\r\xfc1\r\xfc', 20e9),
        ('cputest', '`CPUTEST`', b'CPUTEST\r', 4e9),
        ('asm', f'`ASM BIG`, {len(big_source()):,} bytes of source', b'ASM BIG\r', 40e9),
        ('pip', '`PIP`, a copy of 7,424 bytes', b'PIP COPY.COM=PIP.COM\r', 4e9),
        ('ccp', "The CCP's commands", b'DIR\rTYPE HELLO.ASM\rREN NEW.ASM=HELLO.ASM\rERA NEW.ASM\rSAVE 3 MEM.BIN\rDIR\r', 4e9)]


def at_once(do, what):
    """Do each of these, as many at a time as there are processors. What each gives, in the same order."""
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        return list(pool.map(do, what))


def all_runs(names=None):
    todo = [w for w in WORK if not names or w[0] in names]
    return dict(zip([w[0] for w in todo], at_once(lambda w: (w[1], run('m_' + w[0], w[2], budget=w[3])[1]), todo)))


def speed_table():
    """Whole programs: instructions, seconds, against an 8080 at 2 MHz. The card's time is not in them."""
    print('| Program | 8080 instructions | Steps for one | Here | A 2 MHz 8080 | Speed |\n|---|---|---|---|---|---|')
    per, fast = [], []
    for name, (what, s) in all_runs().items():
        n = sum(w[0] for k, w in s['where'].items() if k != 'biosrom')
        steps = sum(w[1] for k, w in s['where'].items() if k != 'biosrom')
        clocks = sum(w[2] for w in s['where'].values())
        print(f'| {what} | {n / 1e6:.1f} million | {steps / n:.1f} | {steps * STEP:.1f} s | {clocks / 2e6:.1f} s | {speed(s):.2f} |')
        per.append(steps / n)
        fast.append(speed(s))
    print(f'over the six, each weighing the same: {sum(per) / len(per):.1f} steps for an instruction, {sum(fast) / len(fast):.2f} of an 8080 at 2 MHz')


GROUPS = [('MOV r,r', lambda o: 0x40 <= o < 0x80 and o & 7 != 6 and o >> 3 & 7 != 6),
          ('MOV r,M', lambda o: 0x40 <= o < 0x80 and o & 7 == 6 and o != 0x76),
          ('MOV M,r', lambda o: 0x70 <= o < 0x78 and o != 0x76),
          ('MVI', lambda o: o & 0xC7 == 0x06),
          ('LXI', lambda o: o & 0xCF == 0x01),
          ('INX, DCX', lambda o: o & 0xC7 == 0x03),
          ('INR, DCR', lambda o: o & 0xC6 == 0x04),
          ('DAD', lambda o: o & 0xCF == 0x09),
          ('ADD to CMP, with a register', lambda o: 0x80 <= o < 0xC0 and o & 7 != 6),
          ('ADD to CMP, with memory', lambda o: 0x80 <= o < 0xC0 and o & 7 == 6),
          ('ADI to CPI', lambda o: o & 0xC7 == 0xC6),
          ('The rotates, CMA, STC, CMC, DAA', lambda o: o < 0x40 and o & 7 == 7),
          ('LDA, LHLD', lambda o: o in (0x2A, 0x3A)),
          ('STA, SHLD', lambda o: o in (0x22, 0x32)),
          ('LDAX, STAX', lambda o: o in (0x02, 0x12, 0x0A, 0x1A)),
          ('JMP', lambda o: o == 0xC3),
          ('Jump on a flag', lambda o: o & 0xC7 == 0xC2),
          ('CALL, and on a flag', lambda o: o == 0xCD or o & 0xC7 == 0xC4),
          ('RET, and on a flag', lambda o: o == 0xC9 or o & 0xC7 == 0xC0),
          ('PUSH', lambda o: o & 0xCF == 0xC5),
          ('POP', lambda o: o & 0xCF == 0xC1),
          ('XCHG, XTHL, PCHL, SPHL', lambda o: o in (0xEB, 0xE3, 0xE9, 0xF9))]
TRAPS = (0x08, 0x10, 0x18, 0x20, 0x28, 0x30)


def where():
    """Where the steps go: by kind of instruction, and by part of the ROM."""
    runs = {k: s for k, (_, s) in all_runs(('pi', 'sieve', 'cputest', 'asm')).items()}
    ops = [[sum(s['ops'][o][k] / s['instr'] for s in runs.values()) / len(runs) for k in range(3)] for o in range(256)]
    print('| Instructions | Of all | Steps each | 8080 clocks | Against 2 MHz |\n|---|---|---|---|---|')
    left, rows = set(range(256)) - set(TRAPS), []
    for name, has in GROUPS:
        which = [o for o in left if has(o)]
        left -= set(which)
        n, st, cl = (sum(ops[o][k] for o in which) for k in range(3))
        if n:
            rows.append((n, name, st / n, cl / n))
    n, st, cl = (sum(ops[o][k] for o in left) for k in range(3))
    rows.append((n, 'The rest', st / n if n else 0, cl / n if n else 0))
    for n, name, st, cl in sorted(rows, reverse=True):
        print(f'| {name} | {100 * n:.1f}% | {st:.0f} | {cl:.1f} | {(cl / 2e6) / (st * STEP):.2f} |')
    print()
    for name, s in runs.items():
        total = sum(s['class'])
        print(f'{name}: ' + ', '.join(f'{100 * c / total:.0f}% {what}' for c, what in zip(s['class'], CLASSES) if c))


def use():
    """Everyday things, timed from the key to the next prompt."""
    sessions = [('b8s', b'D:\rB8S MANDEL.B8S\r'), ('asm', b'ASM BIG\r'), ('type', b'TYPE BIG.ASM\r'), ('stat', b'STAT\r'), ('asm2', b'ASM HELLO\r'),
                ('load2', b'ASM HELLO\rLOAD HELLO\r'), ('pip', b'PIP COPY.COM=PIP.COM\r'), ('boot', b''), ('warm', b'\x03'), ('dir', b'DIR\r'), ('load', b'T16K\r')]
    ran = dict(zip([name for name, _ in sessions], at_once(lambda s: run('u_' + s[0], s[1], budget=200e9)[1], sessions)))

    def timed(name, at=-2):
        s = ran[name]
        e = s['events']
        return (e[-1]['steps'] - e[at]['steps']) * STEP, s, e
    t, s, e = timed('boot', at=0)
    print(f'power-on to A>: {t:.2f} s, of which the card takes {s["class"][3] * STEP:.2f} ({e[-1]["reads"]} sectors)')
    t, s, e = timed('warm')
    print(f'Ctrl-C to A>: {t:.2f} s ({e[-1]["reads"] - e[-2]["reads"]} sectors read)')
    t, s, e = timed('dir')
    print(f'DIR, {len(START.drive("A").files())} files: {t:.2f} s ({e[-1]["reads"] - e[-2]["reads"]} sectors read, {e[-1]["out"] - e[-2]["out"]} characters)')
    t, s, e = timed('load')
    print(f'load a program of 16K, and back to A>: {t:.2f} s ({e[-1]["reads"] - e[-2]["reads"]} sectors read)')
    t, s, e = timed('type')
    print(f'TYPE a file of {len(big_source()):,} characters: {t:.1f} s, {len(big_source()) / t:.0f} characters a second')
    t, s, e = timed('asm')
    print(f'ASM BIG ({len(big_source()):,} bytes of source): {t:.0f} s, {e[-1]["reads"] - e[-2]["reads"]} sectors read and {e[-1]["writes"] - e[-2]["writes"]} written')
    t, s, e = timed('asm2')
    print(f'ASM HELLO: {t:.1f} s')
    t, s, e = timed('load2')
    print(f'LOAD HELLO: {t:.1f} s')
    t, s, e = timed('pip')
    print(f'PIP a copy of 7,424 bytes: {t:.1f} s, {e[-1]["reads"] - e[-2]["reads"]} sectors read and {e[-1]["writes"] - e[-2]["writes"]} written')
    t, s, e = timed('stat')
    print(f'STAT: {t:.1f} s ({e[-1]["reads"] - e[-2]["reads"]} sectors read)')
    t, s, e = timed('b8s')
    print(f'B8S MANDEL.B8S, from its name to A> again: {t:.0f} s')
    one = run('u_sec', b'DIR\r', hits=True)[1]
    reads = one['events'][-1]['reads']
    print(f'a sector read: {one["class"][3] * STEP / reads * 1000:.1f} ms, near enough ({reads} of them, and starting the card)')


def bytes_table():
    """Where the ROM's bytes go."""
    listing = json.load(open(ROM[:-4] + '.json'))['listing']
    kinds, unused, cuts = classes(), 0, 0
    used = bytearray(16384)
    for at, code, text, kind in listing:
        if kind == 'pad':
            unused += len(code)
        elif code:
            used[at:at + len(code)] = b'\x01' * len(code)
            cuts += kind == 'made' and text.startswith('JMP ON')
    print('| Bytes | |\n|---|---|')
    for c, what in enumerate(CLASSES):
        print(f'| {sum(1 for i in range(16384) if used[i] and kinds[i] == c):,} | {what} |')
    print(f'| **{sum(used):,}** | {unused} are free. {cuts} jumps were put in, from one piece of a routine to the next: {3 * cuts} of the bytes |')


if __name__ == '__main__':
    args = sys.argv[1:]
    if '--clone' in args:
        CLONE = args.pop(args.index('--clone') + 1)
        args.remove('--clone')
    todo = args or ['tinybas', 'tests', 'paste', 'b8s', 'fulldrive', 'games', 'listing', 'asm', 'drives',      # (the longest first)
                    'ccp', 'path', 'pip', 'power', 'reset', 'nocard', 'pulled', 'own', 'ed', 'ddt', 'submit', 'stat', 'kinds', 'fulldir', 'swap', 'lost', 'slow']
    START = setup()
    tables = dict(speed=speed_table, where=where, use=use, bytes=bytes_table)
    at_once(lambda name: globals()[name](), [name for name in todo if name not in tables])     # (no two use the same files)
    for name in todo:
        if name in tables:
            tables[name]()
    if PASSED:
        print(f'{len(PASSED)} passed')
