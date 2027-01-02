#!/usr/bin/env python3
"""The Apple 1 in ROM bank 11: 6502.bin in the machine's model, with its strict card.

    python3 tools/test_apple1.py              everything, some tests at a time: about a minute
    python3 tools/test_apple1.py NAME ...     some of the tests: their names are at the end of this file
    python3 tools/test_apple1.py speed        the speed of each instruction, as in docs/apple1.md. With names of tests: where
                                              the steps of their last runs went
    --clone ../B8Script                       where a clone of github.com/robbbates/B8Script is

It needs a C compiler. Klaus Dormann's tests of a 6502 and a 65C02 are GPL, so they are not kept here: they are fetched
from github.com/Klaus2m5/6502_65C02_functional_tests into banks/computers/6502/software/apple1/ext/ the first time. What each run
printed goes to banks/computers/6502/software/apple1/build/.

In every run the ROM's 65C02 is held against a second one, written in C from WDC's data sheet, after every
instruction: registers, flags, and what was stored (tools/apple1_bench.c says how). So a test passes
only if the two agreed all the way, and what was printed is right besides.
"""
import contextlib
import io
import json
import math
import os
import random
import re
import subprocess
import sys
import threading
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import card as cardfile                                 # noqa: E402
from asm65 import OPS, assemble                         # noqa: E402
import places                                             # noqa: E402

A1 = places.APPLE1
B = os.path.join(A1, 'build')
EXT = os.path.join(A1, 'ext')
ROM = places.rom('6502.bin')
ASM = [os.path.join(HERE, 'asm.py'), places.rom('6502.asm'), '--set', 'STDISK', '--set', 'STSTREAM']       # as in tools/build_roms.sh
CLONE = os.path.join(ROOT, '..', 'B8Script')
CLOCK = 7372800                 # the machine's steps in a second
REAL = 1022727                  # a real Apple 1's clock, of which it lost 4 in every 65 to its memory: 0.96
MODES = 'imp acc imm zp zpx zpy izx izy abs abx aby rel ind izp iax zpr'.split()


class Wrong(Exception):
    pass


def check(ok, what):
    if not ok:
        raise Wrong(what)


def built(name):
    return os.path.join(B, name)


def setup():
    os.makedirs(B, exist_ok=True)
    source = os.path.join(HERE, 'apple1_bench.c')
    steps = os.path.join(ROOT, 'build', 'steps.h')
    made_of = [os.path.join(HERE, 'steps.py'), os.path.join(ROOT, 'gal', 'steps.txt')]
    if not os.path.exists(steps) or os.path.getmtime(steps) < max(map(os.path.getmtime, made_of)):
        subprocess.run([sys.executable, os.path.join(HERE, 'steps.py'), 'model'], check=True, stdout=subprocess.DEVNULL)
    bench = built('bench')
    if not os.path.exists(bench) or os.path.getmtime(bench) < max(os.path.getmtime(x) for x in (source, os.path.join(HERE, 'model.c'), steps)):
        subprocess.run(['cc', '-O2', '-w', '-o', bench, source], check=True)
    if not os.path.exists(ROM[:-4] + '.json'):
        subprocess.run([sys.executable, *ASM], check=True, stdout=subprocess.DEVNULL)
    names = json.load(open(ROM[:-4] + '.json'))
    open(built('rom.cfg'), 'w').write(''.join(f'{k}={v}\n' for k, v in names['symbols'].items()))
    open(built('rom.watch'), 'w').write('\n'.join(names['watch']) + '\n')


class Ran:
    """One run of the bench: what was printed, and its numbers."""
    def __init__(self, name, keys=b'', card=None, opts=None, seconds=60, **env):
        for old in ('dump', 'json', 'img.out'):
            if os.path.exists(built(f'{name}.{old}')): os.remove(built(f'{name}.{old}'))
        env = {'BENCH_' + k.upper(): str(v) for k, v in env.items()}
        env.update(BENCH_WATCH=built('rom.watch'), BENCH_DUMP=built(name + '.dump'))
        env.setdefault('BENCH_MAX', str(seconds * CLOCK))
        if card is not None:
            env['MODEL_CARD'] = built(name + '.img')
            env['MODEL_CARD_OUT'] = built(name + '.img.out')
            (card if isinstance(card, cardfile.Card) else cardfile.Card(card)).save(env['MODEL_CARD'])
        if opts: env['MODEL_CARD_OPTS'] = opts
        if 'BENCH_CARD2' in env: env['MODEL_CARD2'] = env.pop('BENCH_CARD2')
        keys = keys if isinstance(keys, bytes) else keys.encode('latin-1')
        r = subprocess.run([built('bench'), ROM, built('rom.cfg'), built(name + '.json')], input=keys, capture_output=True, env=dict(os.environ, **env))
        self.raw, self.err = r.stdout, r.stderr.decode()
        open(built(name + '.txt'), 'wb').write(self.raw + b'\n\n' + r.stderr)
        if r.returncode: raise Wrong(self.err.strip())
        self.out = self.raw.decode('latin-1').replace('\r\n', '\n')
        self.stats = json.load(open(built(name + '.json')))
        self.ram = open(built(name + '.dump'), 'rb').read()
        self.ended = self.stats['ended']
        if card is not None: self.card = cardfile.Card.load(env['MODEL_CARD_OUT'])
        self.seconds = (self.stats['steps'] - self.stats['started']) / CLOCK

    def speed(self):
        """Against a real Apple 1: this long, and how long that would have taken."""
        return self.stats['clocks'] / (REAL * 61 / 65) / (self.stats['steps'] / CLOCK)


def dormann():
    there = os.path.join(EXT, '6502_65C02_functional_tests')
    if not os.path.isdir(there):
        os.makedirs(EXT, exist_ok=True)
        subprocess.run(['git', 'clone', '-q', '--depth', '1', 'https://github.com/Klaus2m5/6502_65C02_functional_tests', there], check=True)
    return there


# ---------------------------------------------------------------- the 6502
def functional():
    """Klaus Dormann's functional test: 30.6 million instructions. It ends in one loop if all is well, and in
    another for each thing that can be wrong."""
    there = dormann()
    lst = open(os.path.join(there, 'bin_files', '6502_functional_test.lst'), encoding='latin-1').read()
    good = int(re.search(r'^([0-9a-f]{4}) : 4c\w+ +> +jmp \* +;test passed', lst, re.M).group(1), 16)
    r = Ran('functional', load=os.path.join(there, 'bin_files', '6502_functional_test.bin') + '@0', start='400', max=3 * 10 ** 9)
    check(r.ended == 'loop' and r.stats['pc'] == good, f'it ended at {r.stats["pc"]:04X}')
    return f'{r.stats["instr"]:,} instructions, {r.speed():.2f} of a real Apple 1'


def extended():
    """Klaus Dormann's test of what a 65C02 adds, for WDC's part: with RMB, SMB, BBR and BBS, and without WAI and STP. It takes the
    codes that are no instruction for skips, as the chip does. This ROM says where they are and stops, so that part is jumped over."""
    there = dormann()
    lst = open(os.path.join(there, 'bin_files', '65C02_extended_opcodes_test.lst'), encoding='latin-1').read()
    at = r'(?:(?!\n[0-9a-f]{4} :).)*\n([0-9a-f]{4}) :'             # the next line that has an address
    first = int(re.search(r'\n +nop_test \$02,2' + at, lst, re.S).group(1), 16)
    after = int(re.search(r'\n +nop_test \$fb,1.*?\n +next_test' + at, lst, re.S).group(1), 16)
    good = int(re.search(r'^([0-9a-f]{4}) : 4c\w+ +> +jmp \* +;test passed', lst, re.M).group(1), 16)
    data = bytearray(open(os.path.join(there, 'bin_files', '65C02_extended_opcodes_test.bin'), 'rb').read())
    data[first:first + 3] = 0x4C, after & 255, after >> 8
    open(built('extended.bin'), 'wb').write(data)
    r = Ran('extended', load=built('extended.bin') + '@0', start='400', max=3 * 10 ** 9)
    check(r.ended == 'loop' and r.stats['pc'] == good, f'it ended at {r.stats["pc"]:04X}')
    return f'{r.stats["instr"]:,} instructions, but for {after - first:,} bytes that try codes with no instruction'


def decimal():
    """Bruce Clark's decimal test, as Klaus Dormann keeps it: every two bytes, with and without the carry, and
    all four flags. It is set for a 65C02."""
    asm = assemble(open(os.path.join(dormann(), '6502_decimal_test.a65'), encoding='latin-1').read(), cputype=1, chk_n=1, chk_v=1, chk_z=1)
    first, data = asm.image()
    open(built('decimal.bin'), 'wb').write(data)
    r = Ran('decimal', load=f'{built("decimal.bin")}@{first:X}', start=f'{asm.names["TEST"]:X}', stop=f'{asm.names["DONE"]:X}', max=3 * 10 ** 9)
    check(r.ended == 'stop' and r.ram[asm.names['ERROR']] == 0, 'it found an error')
    return f'{r.stats["instr"]:,} instructions'


def fuzz(seed):
    """Random instructions, with registers and addresses made to be awkward: pages crossed, pointers at $FF, the
    keyboard's addresses, invalid decimal digits."""
    r = Ran(f'fuzz{seed}', fuzz=3000000, seed=seed)
    missing = [i for i in range(256) if r.stats['names'][i][0] != '???' and not r.stats['ops'][i][0] + r.stats['ops'][i][3]]
    check(r.ended == 'stop' and not missing, f'{r.ended}, and codes that never came: {missing}')
    return f'3,000,000 instructions, all {sum(n[0] != "???" for n in r.stats["names"])} codes'


# ---------------------------------------------------------------- the keyboard, the screen, our monitor
def monitor():
    r = Ran('monitor', '300: A9 1 8D\r:12 D0,60\r300\r.305\rZ\r12_3\r300.307 FFEF\r_\r300: FF\x1b300\r\n400:A9 41 20 EF FF 4C 1F FF\r400R\r'
            '12345: 9\r' + '1' * 128 + 'FFFC.FFFD\r')
    want = r'''\
300: A9 1 8D

0300: xx
:12 D0,60

300

0300: A9
.305
 01 8D 12 D0 60
Z
\
12_3

0013: xx
300.307 FFEF

0300: A9 01 8D 12 D0 60 xx xx
FFEF: 8D
_


300: FF\
300

0300: A9
400:A9 41 20 EF FF 4C 1F FF

0400: xx
400R

0400: A9A
12345: 9

2345: xx
''' + '1' * 128 + '''\\
FFFC.FFFD

FFFC: 00 FF
'''
    pattern = re.escape(want).replace('xx', '[0-9A-F]{2}')
    check(re.fullmatch(pattern, r.out), 'what was printed is not what it should be')
    own = Ran('monitor2', 'FF00.FFFF\r')
    bytes_ = bytes(int(x, 16) for line in re.findall(r'^[0-9A-F]{4}:(.*)$', own.out, re.M) for x in line.split())
    check(bytes_ == open(os.path.join(A1, 'monitor.bin'), 'rb').read(), 'the monitor does not show its own bytes')
    return 'every command'


KEYS = r'''
        ORG $300
        CLD
LOOP:   LDA $D011
        BPL LOOP
        LDX $D011
        BPL BAD
        LDA $D010
        STA $FFFF,Y     ; (nothing: Y is 0, and $FFFF is only RAM)
        CMP #$D1        ; Q
        BEQ OUT
        JSR $FFDC
        LDA #$D010/256
        LDX #0
        LDA ($10,X)     ; a pointer at $D010 finds only RAM there
        JMP LOOP
BAD:    LDA #'!'
        JSR $FFEF
OUT:    LDA $D013
        ORA $D012
        BNE BAD
        JMP $FF1F
'''


def typed(asm):
    """A program as WozMon text."""
    first, data = asm.image()
    return ''.join(f'{first + i:X}: {" ".join(f"{b:02X}" for b in data[i:i + 8])}\r' for i in range(0, len(data), 8))


def keyboard():
    """Every key there is, through $D010 and through the ROM's own two calls."""
    prog = assemble(KEYS)
    keys = bytes(k for k in range(1, 127) if k not in (0x51, 0x71))
    r = Ran('keyboard', (typed(prog) + '10: 10 D0\r300R\r').encode() + keys + b'\x7fQ')
    got = re.search(r'300R\n\n0300: D8([0-9A-F!]*)\n', r.out)
    check(got, 'it did not end')
    want = ''.join(f'{0xDF if k in (8, 127) else (k - 32 if 97 <= k <= 122 else k) | 0x80:02X}' for k in keys + b'\x7f')
    check(got.group(1) == want, f'the keys came as {got.group(1)}')
    call = assemble('''
        ORG $300
LOOP:   DB $13
        CMP #'q'
        BEQ OUT
        DB $03
        JMP LOOP
OUT:    DB $23
        BEQ OUT         ; (the flags are not the call's: A is)
        JMP $FF1F
''')
    r = Ran('keyboard2', typed(call) + '300R\rAbCzq')
    check('0300: 13AbCz' in r.out, 'the ROM\'s own calls gave other keys')
    return '126 keys'


def stray():
    """A code that is no instruction: where it was and what it is, and back to the monitor with the RAM as it was."""
    r = Ran('stray', '300: EA EA 1B\r300R\r300.302\rC200: 0\rFF00: 0\r302R\rC200\rFF00\r')
    check(r.out.count('\n0302 1B\\\n') == 2, 'it was not reported')
    check(r.out.count('0300: EA EA 1B') == 1, 'the RAM was lost')
    check(r.out.endswith(f'C200: {r.ram[0xC200]:02X}\nFF00\n\nFF00: D8\n'), 'the ROM did not put its own code back')
    calls = [h << 4 | 3 for h in (0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10)]
    none = [i for i, (name, _) in enumerate(r.stats['names']) if name == '???' and i not in calls]          # WAI and STP too
    check(len(none) == 256 - 210 - len(calls) and {0xCB, 0xDB} < set(none), 'which codes there are')
    r = Ran('stray2', ''.join(f'300: EA {i:02X}\r300R\r' for i in none))
    for i in none: check(f'\n0301 {i:02X}\\\n' in r.out, f'code ${i:02X} was not reported')
    return f'{len(none)} codes reported'


def reset():
    """The reset button keeps the RAM. Power off and on does not."""
    r = Ran('reset', b'300: 12 34 56 78 9A BC DE F0\rD010: 5\r1000: 7\r\xfe300.307\r1000\r0.FF\r\xff300.307\r')
    parts = r.out.split('\\\n')
    check(len(parts) == 4 and '0300: 12 34 56 78 9A BC DE F0' in parts[2] and '1000: 07' in parts[2], 'reset lost something')
    check('0300: 12 34 56' not in parts[3], 'the junk of a power-up is no junk')
    r = Ran('reset2')
    return f'the \\ comes {r.stats["steps"] / CLOCK:.2f} s after a reset with no card'


def paste():
    """4K of a program as WozMon text, at the line's full speed, with CR and with CR LF."""
    random.seed(3)
    data = bytes(random.randrange(256) for _ in range(4096))
    for eol in (b'\r', b'\r\n'):
        for minds in (0, 7):
            text = eol.join(f'{0x1000 + i:04X}: {" ".join(f"{b:02X}" for b in data[i:i + 8])}'.encode() for i in range(0, 4096, 8)) + eol
            r = Ran(f'paste{len(eol)}{minds}', b'\xfa' + text + b'\xfa', minds=minds)
            check(r.stats['lost'] == 0 and r.ram[0x1000:0x2000] == data, f'{r.stats["lost"]} characters lost, or something else')
    return f'{len(text):,} characters in {r.seconds:.1f} s'


# ---------------------------------------------------------------- the card
HI = assemble('''
        ORG $300
        DW 0
START:  LDA #'!'
        JSR $FFEF
        JMP $FF1F
''')


def a1(asm, start):
    first, data = asm.image()
    v = asm.names[start]
    return bytes((first & 255, first >> 8, v & 255, v >> 8)) + data


def new_card(**files):
    c = cardfile.Card()
    c.format()
    for name, data in files.items():
        c.write(name.replace('_', '.').encode(), data)
    return c


def noise(n, seed=1):
    r = random.Random(seed)
    return bytes(r.randrange(256) for _ in range(n))


def files():
    """Load, list and save."""
    big = noise(3000)
    c = new_card(hi_a1=a1(HI, 'START'), BIG_A1=b'\0\x20\0\x20' + big, GAME_B8S=b'"HELLO"\r\n', X_BAS=b'10 END\r\n', BAD_A1=b'\0',
                 EMPTY_A1=b'', OVER_A1=b'\0\xC0\0\xC0' + big[:700], OWN_A1=b'\0\xFD\0\xFD' + big[:700])
    r = Ran('files', 'C100R\rhi\r302R\rC100R\r*BIG\rC100R\rGAME.B8S\r'
            'C100R\rBAD\rC100R\rEMPTY\rC100R\rOVER\rC100R\rOWN\rC100R\rNONE\rC100R\rX.BAS\rC100R\r300.2FF T\rC100R\r300.300 VERYLONGNAME\rC100R\r300.300 T.B8S\r'
            'C100R\r300.3FF TWO\rC100R\r* 2000.2800 BIG\r300:0 0 0 0 0\rC100R\rTWO\rC100R\r2000.21FB SECTOR\rC100R\r\rC100R\r\x1bNONX_E\r', c)
    after = re.findall(r'\n\*(.*)\n+(.*)', r.out)
    want = [('HI', 'TYPE 0302R'), ('*BIG', 'TYPE 2000R'), ('GAME.B8S', 'TYPE E000R'), ('BAD', 'CANNOT LOAD IT'), ('EMPTY', 'CANNOT LOAD IT'),
            ('OVER', 'CANNOT LOAD IT'), ('OWN', 'CANNOT LOAD IT'), ('NONE', 'NO FILE'), ('X.BAS', 'WHAT?'), ('300.2FF T', 'WHAT?'),
            ('300.300 VERYLONGNAME', 'WHAT?'), ('300.300 T.B8S', 'WHAT?'), ('300.3FF TWO', 'SAVED'), ('* 2000.2800 BIG', 'SAVED'),
            ('TWO', 'TYPE 0300R'), ('2000.21FB SECTOR', 'SAVED')]
    check([(a.upper(), b) for a, b in after[:len(want)]] == want, f'{after}')
    check('302R\n\n0302: A9!\n' in r.out, 'HI.A1 does not run')
    three = lambda *names: ''.join(n.ljust(13) for n in names) + '\n'        # three on a line of 40
    check('\n*\n\n' + three('HI.A1', 'BIG.A1', 'BAD.A1') + three('EMPTY.A1', 'OVER.A1', 'OWN.A1') + three('TWO.A1', 'SECTOR.A1', 'GAME.B8S') in r.out, 'the list')
    check(r.out.endswith('\n*\n*NONX_E\n\nNO FILE\n'), 'Esc and rubout')
    check(r.ram[0x2000:0x2000 + 3000] == big and r.ram[0x500:0x50A] == b'"HELLO"\r\n\0', 'what was loaded')
    check(r.ram[0x300:0x30A] == HI.image()[1][:10], 'TWO.A1 did not come back')
    check(r.card.read(b'BIG.A1') == b'\0\x20\0\x20' + big[:0x801] and r.card.read(b'TWO.A1')[:4] == b'\0\3\0\3' and len(r.card.read(b'TWO.A1')) == 260
          and r.card.read(b'SECTOR.A1') == b'\0\x20\0\x20' + big[:0x1FC], 'what was saved')
    for name in (b'GAME.B8S', b'X.BAS', b'OVER.A1', b'hi.a1'):
        check(r.card.read(name) == c.read(name), f'{name} was changed')
    many = new_card(**{f'F{i}_A1': noise(5 + i * 7, i) for i in range(40)})
    r = Ran('files2', 'C100R\r1000.1234 F20\rC100R\r1000.1010 LAST\rC100R\r1000.1013 F39\r', many)
    check(r.out.count('SAVED') == 3 and [len(r.card.read(x)) for x in (b'F20.A1', b'LAST.A1', b'F39.A1')] == [0x239, 21, 24], 'files far into the directory')
    check(all(r.card.read(f'F{i}.A1'.encode()) == many.read(f'F{i}.A1'.encode()) for i in range(39) if i != 20), 'another file was changed')
    return 'loaded, listed and saved'


WOZ = assemble('''
        ORG $FF00
        LDA #'W'
        JSR $FFEF
HERE:   LDA $D011
        BPL HERE
        LDA $D010
        JMP HERE
        ORG $FFEF
        STA $D012
        RTS
        ORG $FFFA
        DW 0,$FF00,0
''')


def wozmon():
    """A WOZMON.A1 on the card takes our monitor's place at every reset, and touches nothing else."""
    c = new_card(OTHER_A1=b'12345', WOZMON_A1=a1(WOZ, 'HERE'))
    r = Ran('wozmon', b'A\xfeB', c)
    check(r.out == 'WW' and r.ram[0xFF00:] == WOZ.image()[1], f'it printed {r.out!r}')
    return f'{r.stats["started"] / CLOCK:.3f} s, and {r.seconds:.2f} s for two resets'


def bad_cards():
    """No card, one that is not ours, a full one, one that is taken out, and those that do as they should not."""
    keys = 'C100R\r\rC100R\rHI\rC100R\r300.3FF NEW\r'
    out = []
    def said(name, card, want, opts=None, keys=keys, **env):
        r = Ran('bad_' + name, keys, card, opts, **env)
        got = [b for a, b in re.findall(r'\n\*(.*)\n+(.*)', r.out)]
        check(r.out.startswith('\\\n') and got == want, f'{name}: {got}')
        out.append(f'{name} {r.seconds:.1f} s')
        return r
    r = said('none', None, ['NO CARD'] * 3)
    first = Ran('bad_wait', '')
    check(first.seconds < 0.3, f'an empty slot costs {first.seconds:.2f} s at a reset')
    said('blank', bytes(512 * 40), ['NOT FORMATTED'] * 3)
    other = noise(512 * 40)
    r = said('other', other, ['NOT FORMATTED'] * 3)
    check(r.card == cardfile.Card(other), 'it wrote on a card that is not ours')
    full = cardfile.Card(); full.format()
    for i in range(255): full.write(f'F{i}.A1'.encode(), b'\0\3\0\3' + bytes([i]))
    r = said('full', full, ['F0.A1        F1.A1        F2.A1        ', 'NO FILE', 'CARD FULL'])
    check(r.card == full, 'the full card was changed')
    last = cardfile.Card(); last.format()
    for i in range(255): last.write(f'F{i}.A1'.encode(), b'\0\3\0\3' + bytes([i]))
    last.delete(b'F254.A1')
    r = said('last', last, ['F0.A1        F1.A1        F2.A1        ', 'NO FILE', 'SAVED'])
    check(len(r.card.read(b'NEW.A1')) == 260, 'the last place of the directory')
    ours = new_card(HI_A1=a1(HI, 'START'))
    said('ours', ours, ['HI.A1        ', 'TYPE 0302R', 'SAVED'])
    keys = b'C100R\rHI\r\xf9C100R\r300.3FF NEW\r\xf8C100R\r300.3FF NEW\r'
    said('refuses', ours, ['TYPE 0302R', 'CARD ERROR', 'SAVED'], keys=keys)
    new_card(TWO_A1=a1(HI, 'START')).save(built('second.img'))
    said('swapped', ours, ['HI.A1        ', 'TWO.A1       '], keys=b'C100R\r\r\xfbC100R\r\r', card2=built('second.img'))
    return ', '.join(out)


# ---------------------------------------------------------------- numbers


# ---------------------------------------------------------------- Microsoft BASIC and B8Script
def nines(*numbers):
    """What BASIC prints for these numbers: nine digits, and the ways it writes small and large ones."""
    out = []
    for x in numbers:
        if x == 0: out.append(' 0 '); continue
        m, e = f'{abs(x):.8e}'.split('e')
        digits, e = m.replace('.', '').rstrip('0'), int(e)
        if not -3 < e < 9: t = digits[0] + ('.' + digits[1:] if digits[1:] else '') + f'E{e:+03d}'
        elif e < 0: t = '.' + '0' * (-e - 1) + digits
        elif len(digits) <= e + 1: t = digits.ljust(e + 1, '0')
        else: t = digits[:e + 1] + '.' + digits[e + 1:]
        out.append((' ' if x > 0 else '-') + t + ' ')
    return ''.join(out)


def programs():
    """(program, what it has to print). The numbers come from Python. A number in a list may be a unit out in its last place,
    for BASIC's have 32 bits and its sines and logarithms are sums of a few terms."""
    m = math
    det = [[2.5, -1.25, 3], [.5, 4.75, -2], [1.5, 2, 6.25]]
    data = [3.25, -1.5, 8.125, 4, -7.75, .0625, 2.5, 100.5]
    balance, loan = 1000.0, []
    for _ in range(5):
        balance *= 1.0575
        loan.append(balance)
    return [
        ('10 PRINT .1+.2;1/3;2/3;-1/7;10/4;1E10;1E-3;.01;123456789;1234567890;0\n', [.3, 1 / 3, 2 / 3, -1 / 7, 2.5, 1e10, 1e-3, .01, 123456789, 1234567890, 0]),
        ('10 FOR I=1 TO 12:PRINT SQR(I);:NEXT\n', [m.sqrt(i) for i in range(1, 13)]),
        ('10 FOR X=-3 TO 3 STEP .75:PRINT SIN(X);COS(X);ATN(X);:NEXT\n', [f(-3 + .75 * i) for i in range(9) for f in (m.sin, m.cos, m.atan)]),
        ('10 FOR X=-1.5 TO 1.5 STEP .5:PRINT TAN(X);EXP(X);LOG(X+2);:NEXT\n', [f for i in range(7) for x in [-1.5 + .5 * i] for f in (m.tan(x), m.exp(x), m.log(x + 2))]),
        ('10 PRINT 2^.5;1.5^7;10^-6;2^32;(-2)^3;9^(1/3);\n', [2 ** .5, 1.5 ** 7, 1e-6, 2 ** 32, -8, 9 ** (1 / 3)]),
        ('10 B=1000:R=5.75\n20 FOR Y=1 TO 5:B=B*(1+R/100):PRINT B;:NEXT Y\n', loan),
        ('10 P=16*ATN(1/5)-4*ATN(1/239):PRINT P;\n20 X=1:FOR I=1 TO 6:X=(X+P/X)/2:NEXT:PRINT X;X*X-P<1E-7;\n', [m.pi, m.sqrt(m.pi), -1]),
        ('10 DIM A(7):FOR I=0 TO 7:READ A(I):S=S+A(I):Q=Q+A(I)*A(I):NEXT\n20 M=S/8:PRINT S;M;SQR(Q/8-M*M);\n'
         '30 DATA 3.25,-1.5,8.125,4,-7.75,.0625,2.5,100.5\n', [sum(data), sum(data) / 8, m.sqrt(sum(x * x for x in data) / 8 - (sum(data) / 8) ** 2)]),
        ('10 DIM A(7):FOR I=0 TO 7:READ A(I):NEXT\n20 F=0:FOR I=0 TO 6:IF A(I)<=A(I+1) THEN 40\n30 T=A(I):A(I)=A(I+1):A(I+1)=T:F=1\n'
         '40 NEXT:IF F THEN 20\n50 FOR I=0 TO 7:PRINT A(I);:NEXT\n60 DATA 3.25,-1.5,8.125,4,-7.75,.0625,2.5,100.5\n', sorted(data)),
        ('10 FOR I=1 TO 3:FOR J=1 TO 3:READ A(I,J):NEXT J,I:D=1\n20 FOR K=1 TO 3:D=D*A(K,K):IF K=3 THEN 60\n30 FOR I=K+1 TO 3:F=A(I,K)/A(K,K)\n'
         '40 FOR J=K TO 3:A(I,J)=A(I,J)-F*A(K,J):NEXT J,I\n60 NEXT K:PRINT D;\n70 DATA 2.5,-1.25,3,.5,4.75,-2,1.5,2,6.25\n',
         [sum(det[0][i] * (det[1][(i + 1) % 3] * det[2][(i + 2) % 3] - det[1][(i + 2) % 3] * det[2][(i + 1) % 3]) for i in range(3))]),
        ('10 FOR X=-2.5 TO 2.5 STEP 1.25:PRINT INT(X);ABS(X);SGN(X);:NEXT:PRINT 7-INT(7/3)*3;INT(12.3456*100+.5)/100;\n',
         [f for i in range(5) for x in [-2.5 + 1.25 * i] for f in (m.floor(x), abs(x), (x > 0) - (x < 0))] + [1, 12.35]),
        ('10 A$="3.14159":PRINT VAL(A$)*2;LEN(STR$(1/8));VAL(MID$("X-2.5E3Y",2,6));ASC("A")+.5;\n', [6.28318, 5, -2500, 65.5]),
        ('10 DEF FN C(F)=(F-32)*5/9:FOR F=0 TO 212 STEP 53:PRINT FN C(F);:NEXT\n20 A%=7.9:PRINT A%;A%/2;5 AND 6;5 OR 6;NOT 1;\n',
         [(f - 32) * 5 / 9 for f in range(0, 213, 53)] + [7, 3.5, 4, 7, -2]),
        ('10 N=27:C=0\n20 IF N=1 THEN PRINT C;:END\n30 IF N/2=INT(N/2) THEN N=N/2:GOTO 50\n40 N=3*N+1\n50 C=C+1:GOTO 20\n', [111]),
        ('10 A$="HELLO":FOR I=LEN(A$) TO 1 STEP -1:PRINT MID$(A$,I,1);:NEXT:PRINT TAB(10);LEFT$(A$,2)+RIGHT$(A$,3)+CHR$(33)\n', 'OLLEH     HELLO!\n'),
        ('10 PRINT "A","B":PRINT 1/0\n', 'A             B\n\n?/0 ERROR IN  10\n'),
    ]


def basic_card(**files):
    import build_apple1
    first, data, asm = build_apple1.basic()
    start = asm.names['INIT']
    return new_card(BASIC_A1=bytes((first & 255, first >> 8, start & 255, start >> 8)) + data, **files), f'C100R\rBASIC\r{start:X}R\r\r\r', asm


def basic():
    """Microsoft BASIC off the card: programs with decimal numbers, whose results Python knows; errors, INPUT and GET;
    Ctrl-C and CONT; reset and 0R; LOAD and SAVE, and what they say when they cannot; a listing pasted at full speed."""
    card, keys, asm = basic_card(JUNK_A1=b'\x00\x20\x00\x20' + noise(300))
    todo = programs()
    for text, _ in todo: keys += 'NEW\r' + text.replace('\n', '\r') + 'RUN\r'
    r = Ran('basic', keys, card, seconds=120, gap=50)
    check('39679 BYTES FREE\n\nBASIC V1.1 FOR AN APPLE 1\nCOPYRIGHT 1978 MICROSOFT\n\nOK\n' in r.out, 'it did not start')
    results = [x.split('RUN\n', 1)[1].rsplit('OK\n', 1)[0] for x in r.out.split('NEW\n')[1:]]
    check(len(results) == len(todo), 'not every program ran')
    exact = out_by = 0
    for (text, want), got in zip(todo, results):
        if isinstance(want, str):
            check(got == want or got == want + '\n', f'{text!r} printed {got!r}')
            continue
        words = got.split()
        check(len(words) == len(want), f'{text!r} printed {got!r}')
        for g, w in zip(words, want):
            if g == nines(w).strip(): exact += 1
            else:
                check(abs(float(g) - w) <= max(abs(w), 1e-3) * 3e-8, f'{g} for {w!r} in {text!r}')
                out_by += 1

    r = Ran('basic2', basic_card()[1] + '10 INPUT "HOW MANY";N,A$:PRINT N*1.5;A$\r20 GET K$:PRINT ASC(K$)\rRUN\rTEN\r4,abc\r?'    # small letters come as capitals
            '30 FOR I=1 TO 9999:NEXT:PRINT "NO"\rRUN 30\r\xfc\r\xfc\x03PRINT I>=1\rCONT\r\xfc\r\xfc\x03\xfe' '0R\rLIST 30\r'
            'SAVE "TEN"\rNEW\rLOAD "NINE"\rLOAD "TEN"\rLIST\rLOAD "JUNK"\rNEW\rSAVE ""\rSAVE "TOOLONGANAME1"\rLOAD\rPRINT 1.5;_;2\r', card, seconds=120)
    said = r.out.split('OK\n', 1)[1]
    listing = ' 10 INPUT "HOW MANY";N,A$:PRINT N*1.5;A$\n 20 GET K$:PRINT ASC(K$)\n 30 FOR I=1 TO 9999:NEXT:PRINT "NO"\n'
    for want in ('HOW MANY? TEN\n?REDO FROM START\nHOW MANY? 4,ABC\n 6 ABC\n 63 \n', '\nBREAK IN  30\nOK\n\nPRINT I>=1\n-1 \n', 'CONT\n\nBREAK IN  30\nOK\n\n\\\n0R\n\n0000: 4C\nOK\nLIST 30\n\n 30 FOR',
                 'SAVE "TEN"\n\nSAVED\nOK\n', '\nNO FILE\nOK\n', '\nLOADED\nLIST\n\n' + listing + 'OK\n', '\nNOT A BASIC PROGRAM\nOK\n',
                 'SAVE ""\n\n?SN ERROR', 'NAME1"\n\n?SN ERROR', 'LOAD\n\n?SN ERROR', '\n 1.5  2 \n'):
        check(want in said, f'not there: {want!r}')
    check(any(name == b'TEN.A1' for _, name, _ in r.card.files()), 'it did not save')
    r = Ran('basic3', keys.split('NEW')[0] + 'LIST\r' + 'PRINT 1\r', None, seconds=30)                                          # (no card: the monitor says so)
    check('NO CARD' in r.out, 'no card')

    lines = [f'{10 * i} PRINT {i}*1.5;"LINE {i}":REM {"X" * (i % 30)}' for i in range(1, 121)]
    r = Ran('basic4', (basic_card()[1] + '\xfa' + '\r'.join(lines) + '\r\xfaLIST\r').encode('latin-1'), card, seconds=120, minds=7)
    check(r.stats['lost'] == 0 and r.out.endswith('LIST\n\n' + ''.join(f' {x}\n' for x in lines) + 'OK\n'), f'pasted: {r.stats["lost"]} lost')
    return f'{len(todo)} programs, {exact} numbers right to the last digit and {out_by} out by one or two in it'


class B8Run:
    """The Run of B8Script's own suite (testing/harness_6502.py), on this machine."""
    def __init__(self, image, names, prog, inp=b'', timed=(), maxsteps=6 * 10 ** 9):
        self.args = image, names, prog, inp, timed, maxsteps

    def run(self):
        image, names, prog, inp, timed, maxsteps = self.args
        name = f'b8s.{threading.get_ident()}'
        ram = bytearray(image)
        ram[names['PROG']:names['PROG'] + len(prog) + 1] = prog + b'\0'
        open(built(name + '.bin'), 'wb').write(ram)
        at = ','.join(f'{n}:{bytes(k if isinstance(k, (bytes, list, tuple)) else [k]).hex()}' for n, k in timed)
        r = Ran(name, inp, load=built(name + '.bin') + '@0', start=f'{names["START"]:X}', stop=f'{names["EXIT"]:X}', timed=at, max=maxsteps)
        self.ended = {'stop': 'exit', 'budget': 'timeout'}.get(r.ended, r.ended)
        self.steps = r.stats['steps']
        self.looks = r.stats['looks']
        return r.raw


def b8s_image(checked=1):
    import build_apple1
    first, data, asm = build_apple1.b8s(CLONE, checked)
    image = bytearray(65536)
    image[first:first + len(data)] = data
    image[0xFF00:] = open(os.path.join(A1, 'monitor.bin'), 'rb').read()
    return image, {k.upper(): v for k, v in asm.names.items()}


def b8s():
    """B8Script's own suite, on the build that goes on the card."""
    testing = os.path.join(CLONE, 'B8Script-interpreters', 'testing')
    if not os.path.isdir(testing): return 'NOT RUN: no clone of B8Script here (--clone)'
    sys.path.append(testing)
    import run_tests
    import tests
    tests.MC['6502'] = [('mcdouble', b'8_:d! `06022603 ; 21 d@` #', b'', b'42'),                  # as in its run_6502.py
                        ('mcpush', b'20_:d! `CAA5029D0002A5039D0003A9078502A9008503 ; 5 d@` # #', b'', b'75')]
    image, names = b8s_image()

    # the suite runs its programs one after another. So it is gone through twice: once to see what they are, and
    # then, when all have been run, some at a time, once more to check what they printed
    class Done: looks = 0
    runs = {}

    def runner(prog, inp, timed=None):
        key = prog, inp, repr(timed)
        if key not in todo:
            todo[key] = prog, inp, timed or ()
            if runs: one(key)                                       # (a few are made from what others printed)
        runner.last, out, ended = runs.get(key, (Done, b'', 'exit'))
        return out, ended

    def one(key):
        run = B8Run(image, names, *todo[key])
        out = run.run()
        runs[key] = run, out, run.ended
    todo = {}
    plat = dict(prog_at=names['PROG'], let=names['LET'], linebuf=names['LINEBUF'], heaplim=names['HEAPLIM'] << 8, vcell=names['VFLAGS'], short=True)
    with contextlib.redirect_stdout(io.StringIO()):
        run_tests.check(runner, 'B8Script', '6502', False, True, 0x60, games=True, plat=plat)
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        list(pool.map(one, list(todo)))
    said = io.StringIO()
    with contextlib.redirect_stdout(said):
        fails = run_tests.check(runner, 'B8Script', '6502', False, True, 0x60, games=True, plat=plat)
    check(not fails, said.getvalue())
    return f'its own suite: {len(todo)} programs'


def b8s_card():
    """B8Script off the card: a program from the card, one that is typed and one that is pasted; the ends."""
    import build_apple1
    first, data, asm = build_apple1.b8s(CLONE)
    card = new_card(B8SCRIPT_A1=bytes((first & 255, first >> 8) * 2) + data, HELLO_B8S=b'"hello, "$ 0?# " small"$')
    keys = ('C100R\rB8SCRIPT\rC100R\rHELLO.B8S\rE000R\rqE003R\r"typex\x08d "$\rx\r\x08\x08 6 7*#\x1aE000R\r'
            'E003R\r1( 1)\x1a\xfc\x03E003R\r"b"$\n"c"$\r\n"d"$\x1a')
    r = Ran('b8s_card', keys, card)
    want = ('TYPE E000R\nE000R\n\nE000: 4Chello, 113 small\nE003R\n\nE003: 4C>"typex\x08 \x08d "$\nx\n 6 7*#typed 42\nE000R\n\nE000: 4Ctyped 42\n'
            'E003R\n\nE003: 4C>1( 1)\nB4\nE003R\n\nE003: 4C>"b"$\n"c"$\n"d"$bcd\n')
    check(r.out.endswith(want), f'it printed {r.out!r}')
    # a game's source, pasted at full speed
    text = open(os.path.join(CLONE, 'games', 'LIFE.TXT'), 'rb').read().replace(b'\r\n', b'\n').replace(b'\n', b'\r')
    r = Ran('b8s_paste', b'C100R\rB8SCRIPT\rE003R\r\xfa' + text + b'\xfa', card, minds=7)
    check(r.stats['lost'] == 0 and r.ram[0x500:0x500 + len(text) + text.count(b'\r')] == text.replace(b'\r', b'\r\n'), 'pasted: something was lost')
    return f'from the card, typed, and {len(text):,} characters pasted'


def chess():
    """Microchess: it is what its source makes, and it opens, takes a move, answers it, turns the board round, and ends."""
    import build_apple1
    first, data, _ = build_apple1.chess()
    kept = open(os.path.join(A1, 'files', 'CHESS.A1'), 'rb').read()
    check(kept == bytes((first & 255, first >> 8) * 2) + data, 'banks/computers/6502/software/apple1/files/CHESS.A1 is not what its source makes')
    start = 'C100R\rCHESS\r1000R\r'

    def after(name, keys):
        """the display, and the board: 16 of ours and 16 of the other side's"""
        r = Ran('chess_' + name, start + keys + 'q', new_card(CHESS_A1=kept), gap=2000)
        check(r.out.endswith('?\\\n'), 'Q does not come back to the monitor')
        return r, bytes(r.ram[x] for x in (0xFB, 0xFA, 0xF9)), r.ram[0x50:0x70]
    r, shows, board = after('c', 'C')
    check('TYPE 1000R' in r.out and shows == b'\xCC' * 3 and sorted(board[:16]) == [*range(8), *range(16, 24)] and sorted(board[16:]) == [*range(0x60, 0x68), *range(0x70, 0x78)], 'C')
    _, shows, one = after('cp', 'CP')
    check(shows == bytes((0x0F, 0x13, 0x33)) and sum(a != b for a, b in zip(board, one)) == 1, 'its first move')
    _, _, two = after('move', 'CP6343\r')
    check(sum(a != b for a, b in zip(one, two)) == 1 and 0x43 in two[16:] and 0x63 not in two, 'our move')
    _, _, three = after('reply', 'CP6343\rP')
    check(three[16:] == two[16:] and sum(a != b for a, b in zip(two, three)) == 1, 'its answer')
    _, _, turned = after('e', 'CPE')
    check(turned == bytes(0x77 - x for x in one[16:] + one[:16]), 'E')
    return 'it opens, takes a move, answers, turns round, and ends'


def games():
    """The games by other people: each is on the card, starts, and answers. That the adventures say what they say on a PC was checked when they came."""
    for name, start, keys, wanted in (
            ('FARM', '300', 'LOOK\rN\rI\r', ('You are in the driveway near your car.', 'You are in the driveway.', 'flashlight')),
            ('CASTLE', '300', 'LOOK\rTAKE KEY\rI\r', ('great-great-grandfather', 'front door of the castle', 'You are carrying:')),
            ('PRISONER', '300', 'LOOK\rI\r', ('"the Village"', 'No. 6 Private', 'cigarettes')),
            ('BUNKER', '300', 'LOOK\rQUIT\rY\rN\rFF1F\r', ('Decontamination', 'Game over after', 'play again', 'FF1F: ')),
            ('YUM', '300', 'N\r0\r2\r' + '\r' * 60, ('Welcome to YUM!', 'Score after 12 of 12 rounds', 'Total')),
            ('WORPLE', '300', 'N\rCRANE\rSLOTH\r', ('WORPLE!', 'GUESS #1: CRANE', 'GUESS #3:'))):
        r = Ran('games_' + name, f'C100R\r{name}\r{start}R\r{keys}', new_card(**{name + '_A1': open(os.path.join(A1, 'files', name + '.A1'), 'rb').read()}))
        at = 0
        for want in wanted:
            check(want in r.out[at:], f'{name}: no {want!r}')
            at = r.out.index(want, at)
    return 'four adventures, Yum and Worple start and answer'


def yours():
    """WozMon and Apple's Integer BASIC, which may not be kept here: run if somebody has put them in banks/computers/6502/software/apple1/ext/."""
    done = []
    woz, integer = (os.path.join(EXT, x) for x in ('WOZMON.A1', 'INTBASIC.A1'))
    if os.path.exists(woz):
        data = open(woz, 'rb').read()
        r = Ran('yours_woz', '\xfeFF00.FF0F\r300:A9 C1 20 EF FF 60\r300.305\r300R\r', new_card(WOZMON_A1=data))
        check(r.ram[0xFF00:] == data[4:260], 'WozMon is not in its place')
        for want in (f'FF00: {data[4:12].hex(" ").upper()}\n', '0300: A9 C1 20 EF FF 60\n', '0300: A9A'): check(want in r.out, f'WozMon: no {want!r}')
        done.append('WozMon')
    if os.path.exists(integer):
        r = Ran('yours_int', 'C100R\rINTBASIC\rE000R\r10 FOR I=1 TO 5\r20 PRINT I*I\r30 NEXT I\r40 END\rRUN\rPRINT 6*7\r', new_card(INTBASIC_A1=open(integer, 'rb').read()))
        check('1\n4\n9\n16\n25\n' in r.out.replace(' ', '') and '42\n' in r.out, 'Integer BASIC did not run')
        done.append('Integer BASIC')
    return ' and '.join(done) or 'NOT RUN: neither is in banks/computers/6502/software/apple1/ext/'


def alone(name, mode='CLD', x=4, y=5):
    """Every instruction 16 times over, each in half a page of its own, so that nothing but itself is in its number:
    {(instruction, how it names its byte, taken): (steps, a real one's clocks)}."""
    how = dict(imp='', acc=' A', imm=' #$37', zp=' $40', zpx=' $40,X', zpy=' $40,Y', izx=f' (${0x10 - x & 255:02X},X)', izy=' ($10),Y',
               abs=' PLACE', abx=' PLACE,X', aby=' PLACE,Y', ind=' ($50)', izp=' ($10)', iax=' ($50,X)', zpr=' $40,*+3')
    turned = dict(BPL=('LDA #1', 'LDA #$80'), BMI=('LDA #$80', 'LDA #1'), BVC=('CLV', 'BIT V'), BVS=('BIT V', 'CLV'),
                  BCC=('CLC', 'SEC'), BCS=('SEC', 'CLC'), BNE=('LDA #1', 'LDA #0'), BEQ=('LDA #0', 'LDA #1'), BRA=('NOP', 'NOP'))
    first = dict(TXS='LDX #$F0', PLA='PHA', PLP='PHP', PLX='PHA', PLY='PHA')
    text = ['PLACE EQU $0420', ' ORG $10', ' DW PLACE', ' ORG $1000', 'START: CLD']
    place = 0x2000
    for op in OPS:
        for m in OPS[op]:
            if op in ('BRK', 'RTI', 'RTS') or mode == 'SED' and op not in ('ADC', 'SBC'): continue
            text += [f' JMP ${place:04X}', f' ORG ${place:04X}', f' LDX #{x}', f' LDY #{y}', ' LDA #$25', f' {mode}']
            for i in range(7 if op in ('JSR', 'JMP') else 16):
                if m == 'zpr': text += [f' {("RMB", "SMB")[(op[2] == "S") ^ (i & 1)]}{op[3]} $40', f' {op}{how[m]}']
                elif m == 'rel': text += [f' {turned[op][i & 1]}', f' {op} *+2']
                elif op == 'JSR': text.append(' JSR SUB')
                elif op == 'JMP' and m == 'abs': text.append(' JMP *+3')
                elif op == 'JMP':
                    at = 0x50 + (x if m == 'iax' else 0)
                    text += [f' LDA #<{m}{i}', f' STA {at}', f' LDA #>{m}{i}', f' STA {at + 1}', f' JMP{how[m]}', f'{m}{i}: NOP']
                else: text += [' ' + first.get(op, 'NOP')] + [f' {op}{how[m]}']
            text += [' CLD'] + [' LDX #$FF', ' TXS'] * (op == 'TXS')
            place += 0x80
    text += [' JMP DONE', 'DONE: NOP', 'SUB: RTS', 'V: DB $40', ' ORG $0400', ' DS $300,$41']
    asm = assemble('\n'.join(text))
    low, data = asm.image()
    open(built(name + '.bin'), 'wb').write(data)
    r = Ran(name, load=f'{built(name + ".bin")}@{low:X}', start=f'{asm.names["START"]:X}', stop=f'{asm.names["DONE"]:X}')
    check(r.ended == 'stop', r.err)
    out = {}
    for i, ((op, m), o) in enumerate(zip(r.stats['names'], r.stats['ops'])):
        if op in ('RMB', 'SMB', 'BBR', 'BBS'): op += str(i >> 4 & 7)
        for taken in (0, 1):
            n, steps, clocks = o[3 * taken:3 * taken + 3]
            if n: out[op, MODES[m], taken] = steps / n, clocks / n
    return out


def speed():
    """The speed of each instruction, in docs/apple1.md. With the names of tests: where their steps went."""
    if not sys.argv[2:]:
        usual, far, tens = alone('alone'), alone('alone_far', x=0xF0, y=0xF1), alone('alone_tens', 'SED')
        for title, d in (('Usual', usual), ('With an index that comes to the next page', {k: v for k, v in far.items() if abs(v[0] - usual[k][0]) > 0.5}), ('Decimal', {k: v for k, v in tens.items() if k[0] in ('ADC', 'SBC')})):
            print(title)
            for op, m, taken in sorted(d):
                steps, clocks = d[op, m, taken]
                print(f'  {op} {m:<4}{"taken" if taken else "":<6}{steps:>6.1f} steps {clocks:>4.1f} clocks {clocks * CLOCK / steps / (REAL * 61 / 65):>6.2f}')
        return
    rows = {}
    for name in sys.argv[2:]:
        d = json.load(open(built(name + '.json')))
        for i in range(256):
            n, s, c, tn, ts, tc = d['ops'][i]
            if n: rows.setdefault((name, d['names'][i][0], MODES[d['names'][i][1]]), []).append((n, s, c))
            if tn: rows.setdefault((name, d['names'][i][0] + ' taken', MODES[d['names'][i][1]]), []).append((tn, ts, tc))
    total = sum(s for r in rows.values() for n, s, c in r)
    for key, r in sorted(rows.items(), key=lambda x: -sum(s for n, s, c in x[1])):
        n, s, c = (sum(x[i] for x in r) for i in range(3))
        print(f'{key[0]:<12}{key[1]:<10}{key[2]:<4}{n:>12,}{s / n:>8.1f} steps{c / n:>6.1f} clocks {c * CLOCK / s / (REAL * 61 / 65):>6.2f}{100 * s / total:>6.1f}%')


TESTS = {
    'functional': functional, 'extended': extended, 'decimal': decimal, 'fuzz1': lambda: fuzz(1), 'fuzz2': lambda: fuzz(2), 'fuzz3': lambda: fuzz(3), 'fuzz4': lambda: fuzz(4),
    'monitor': monitor, 'keyboard': keyboard, 'stray': stray, 'reset': reset, 'paste': paste,
    'files': files, 'wozmon': wozmon, 'bad_cards': bad_cards, 'basic': basic, 'b8s': b8s, 'b8s_card': b8s_card, 'chess': chess, 'games': games, 'yours': yours,
}


def main():
    global CLONE
    args = sys.argv[1:]
    if '--clone' in args:
        i = args.index('--clone')
        CLONE = args[i + 1]
        del args[i:i + 2]
    setup()
    if args[:1] == ['speed']: return speed()
    names = args or list(TESTS)
    if set(names) & {'functional', 'extended', 'decimal'}: dormann()

    def one(name):
        try:
            return name, True, TESTS[name]()
        except Wrong as e:
            return name, False, str(e)
        except Exception as e:
            return name, False, repr(e)
    bad = 0
    out = sys.stdout            # (a test that sends its own output elsewhere does that to every thread, and results would go with it)
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        for name, ok, what in pool.map(one, names):
            print(f'{name:<12}{"ok   " if ok else "WRONG"}  {what}', flush=True, file=out)
            bad += not ok
    print(f'{len(names) - bad} of {len(names)} passed', file=out)
    return bad


if __name__ == '__main__':
    sys.exit(main())
