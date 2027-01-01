#!/usr/bin/env python3
"""The tables of docs/faults.md, out of what tools/break.py found.

    python3 tools/break.py faults.json          break everything (about ten minutes on four processors)
    python3 tools/faults.py faults.json         write docs/faults.md, and print the sums

A fault is NAMED when what docs/power-up.md tells Robb to look at for what he sees holds the fault: the wire
that is broken, or the chip whose leg it is.

    Step 1a, 1c  He goes down the list of lines (ORDER) to the first that is wrong. That wire, or the chip that drives it
    Step 1d     PC13: the page it stops on, or its frequency (TRAPS, JUMPS), or the first line of a shorter list (ORDER_1D)
    Step 1b     First the data lines, which show the ROM's legs PC0 and PC1, then the list
    Steps 2-5   What the terminal says, or the page that PC8 to PC13 show (SIGNS)

It is NARROWED when nothing says which, but it can only be one of the chips that went in at this step. MISLED: he
is sent somewhere else.
"""
import collections
import json
import os
import re
import sys

import bench
from bench import LEGS, NAME, REFS

HERE = os.path.dirname(os.path.abspath(__file__))
P = [f'PC{i}' for i in range(14)]
CLOCKS = ['CLK', 'CLKD', 'RST', 'BANK0', 'BANK1', 'BANK2', 'BANK3', 'BANK4']
DATA, STAGE = [f'D{i}' for i in range(8)], [f'S{i}' for i in range(6)]
CTL = ['ROM_OE', 'RD', 'WR', 'A_OE', 'PC_LD', 'MARL_LD', 'MARH_LD', 'MAR_CNT', 'A_LD']
ORDER = (CLOCKS + DATA + STAGE + CTL + P[:6] + ['PCC'] + P[6:] + ['F0', 'F1', 'F2'] + [f'P{i}' for i in range(6)]
         + [f'A{i}' for i in range(8)] + ['CARRY'] + [f'A{i}' for i in range(8, 16)] + ['H5X', 'IO'])
# Step 1d: PC13 first. If it is right, PC and its jumps are, and it is down this list
ORDER_1D = (STAGE + CTL + ['F0', 'F1', 'F2'] + [f'A{i}' for i in range(16)])
# If it stands still, so do PC8 to PC12, and the six say which page freerun3.asm stopped on
TRAPS = {0x03: 'PC3 D3', 0x04: 'PC4 D4', 0x05: 'PC5 D5', 0x06: 'PC6 D6', 0x07: 'PC7 D7', 0x10: 'PC8 D0', 0x11: 'PC8 D0', 0x20: 'PC9 D1 S1', 0x22: 'PC9 D1',
         0x30: 'PC10 D2', 0x34: 'PC10 D2', 0x14: 'PC11 D3', 0x1C: 'PC11 D3', 0x26: 'PC12 P4 D4 S1', 0x36: 'PC12 P4 D4', 0x0B: 'PC13 P5', 0x2B: 'PC13 P5',
         0x0A: 'PC_LD', 0x00: 'S0 S1 S2 S3 S4 S5'}
# If it moves, but at the wrong rate, in kHz
JUMPS = [(14.7, 'PC_LD', ('U1',)), (273.1, 'D0', ('U1',)), (254.2, 'D1', ('U1',)), (307.2, 'D1', ('U1',)), (223.4, 'D2', ('U1',)), (368.6, 'D2', ('U1',))]
DRIVER = {c.wire[o[0]]: ref for ref, c in zip(REFS, bench.CHIP_LIST) for o in c.outputs} | {f'D{i}': 'U9' for i in range(8)}
NEW = {'1a': ('U1', 'U2', 'U3', 'U4', 'U9'), '1b': ('U1', 'U2', 'U3', 'U4', 'U9'), '1c': ('U7', 'U8'), '1d': ('U1', 'U2', 'U3', 'U4', 'U7', 'U8', 'U9'),
       '2': ('U5', 'U6', 'U11'), '3': ('U10',), '5': ('U11',), 'off': ('U9',)}
ALU = ('U5', 'U6')
# the letter that step 2 sends for ever, or stops at without a letter: where docs/power-up.md says to look
SIGNS = {
    0x20: ('J', 'T F0 F1 F2 ZL D0', ALU), 0x21: ('Z', 'ZL A_OE', ALU), 0x22: ('N', 'D7 F0', ('U6',)), 0x23: ('C', 'C1 C2 C3 C4 C5 C6 C7 CY', ALU), 0x24: ('F', 'F0 F1 F2 S0', ALU),
    0x25: ('A', 'C1 C2 C3 C4 C5 C6 C7 CY', ALU), 0x26: ('Y', 'CY', ALU), 0x27: ('S', 'D4 C4', ALU),
    **{0x28 + i: (str(i), f'D{i} A_OE' + (' F0 F1' if i == 0 else ''), ALU) for i in range(8)},
    0x220: ('H', 'S1', ('U2',)), 0x221: ('I', 'S0 F2', ALU), 0x222: ('W', 'A3', ('U11',)),
    0x120: ('R', 'RD IO UART_CS2 JP3', ('U11',)), 0x121: ('L', 'A0 A1 A2', ('U11',)), 0x122: ('T', 'UCLK BAUD', ('U11',)), **{0x123 + i: ('bdhegi8k'[i], f'D{i}', ('U11',)) for i in range(8)}}


def about(fault):
    """What is really broken: ({wires}, {chips})."""
    kind, name = fault['kind'], fault['name'].split()
    if kind == 'stuck':
        return {name[0]}, set()
    if name[0] == 'JP3':
        return {'UART_CS2', 'A4', 'JP3'}, set()
    if name[0].startswith('guest'):
        return set(), {'J4'}
    if kind in ('gone', 'swap'):
        return set(), set(name)
    ref, pins = name[0].split('.')
    return {LEGS[ref, int(p)] for p in pins.split('-')}, {ref}


def words(fault):
    """The fault, in words."""
    kind, name = fault['kind'], fault['name'].split()
    if kind in ('good', 'gone', 'swap'):
        return {'good': fault['name'], 'gone': f'{name[0]} {NAME.get(name[0], "")} is not in'}.get(kind) or f'{NAME[name[0]]} and {NAME[name[1]]} in each other\'s sockets'
    if kind == 'header':
        return HEADER[fault['name']]
    if kind == 'stuck':
        return f'{name[0]} stuck {["low", "high"][int(name[1])]}'
    ref, pins = name[0].split('.')
    pins = [int(p) for p in pins.split('-')]
    if kind == 'cut':
        return f'{ref} pin {pins[0]} ({LEGS[ref, pins[0]]}) cut, reads {name[1]}'
    return f'{ref} pins {pins[0]} and {pins[1]} ({LEGS[ref, pins[0]]}, {LEGS[ref, pins[1]]}) joined, {["low", "high"][int(name[1])]} wins'


def tidy(said):
    said = re.sub(r'[^ -~\n]+', '~', said.replace('\r', ''))
    return re.sub(r'(..?.?.?)\1{4,}', r'\1..', said)


def no_clock(fault):
    """Would CLK or CLKD, which he measures first, be wrong? CTL makes CLKD on pin 21 from CLK on pin 1."""
    kind, name = fault['kind'], fault['name'].split()
    wires, _ = about(fault)
    return (kind == 'stuck' and bool(wires & {'CLK', 'CLKD'}) or kind == 'cut' and name[0] in ('U4.1', 'U4.21')
            or kind == 'join' and 'CLKD' in wires and name[1] == '0' or kind in ('gone', 'swap') and 'U4' in name)


def still(level):
    return level in ('low', 'high')


def near(a, b):
    return not still(a) and not still(b) and abs(a - b) <= b / 20


def listed(seen, right, order=ORDER):
    """The first line of the list that is wrong, and the chip that drives it."""
    first = next((line for line in order if line in seen), None) or next(line for line in ORDER if line in seen)
    how = seen[first] if still(seen[first]) else 'moves, and should not' if still(right[first]) else 'the wrong frequency'
    return f'{first}: {how}', (first,), (DRIVER.get(first),)


def look_1a(seen, fault):
    right = fault['right']['1a']['k']
    if 'the button' in seen:
        return 'RST: the reset button changes nothing', ('RST',), ('U3',)
    if any(c in seen for c in CLOCKS):
        return listed(seen, right)
    if seen.get('ROM_OE') == 'high':                            # no byte ever comes from the ROM
        if all(still(seen.get(s, right[s])) for s in ('S0', 'S1', 'S2', 'S3', 'S4', 'S5')):
            return 'ROM_OE: high, and S0 to S5 all still', ('RST', 'CLKD'), ('U3',)
        return 'ROM_OE: high, and some of S0 to S5 move', ('ROM_OE', 'S1', 'S3', 'S4', 'S5'), ('U4',)
    if near(seen.get('ROM_OE', 'low'), 3) and all(seen.get(d) == 'high' for d in ('D0', 'D2', 'D5', 'D7')):
        return 'ROM_OE: 2.4576 MHz, and all eight data lines high: an empty ROM bank', ('BANK2', 'BANK3', 'BANK4', 'ROM_OE'), ()
    if near(seen.get('PC13', 'low'), 25) and near(seen.get('PC12', 'low'), 25):
        return 'PC13: 294.9 kHz: this is ROM bank 29', ('BANK1',), ()
    if 'ROM_OE' in seen:
        if still(seen['ROM_OE']):
            if all(not still(seen.get(d, 'low')) for d in ('D0', 'D2', 'D5', 'D7')):
                return 'ROM_OE: low, and the data lines move: this is ROM bank 30', ('BANK0',), ()
            if any(s in seen for s in STAGE):
                if 'D1' in seen:
                    return 'ROM_OE: low, S0 to S5 are wrong too, and so is D1', ('D1',), ('U3',)
                return 'ROM_OE: low, S0 to S5 are wrong too, and D1 is high', ('S2',), ('U3',)
            return 'ROM_OE: low, and S0 to S5 are right', ('ROM_OE',), ('U4',)
        wrong = [d for d in DATA if d in seen and still(seen[d])]
        if len(wrong) == 1:
            return f'ROM_OE: the wrong frequency, and {wrong[0]}: {seen[wrong[0]]}', (wrong[0],), ('U9',)
        if not wrong:
            return 'ROM_OE: the wrong frequency, and no data line stands still wrongly', (*DATA, 'S5'), ('U3', 'U9')
    if all(still(seen.get(f'PC{i}')) for i in range(6)):
        return 'PC0 to PC5: all still', ('PC_LD', 'CLKD'), ('U1',)
    first = next((line for line in ORDER if line in seen and line not in DATA), None)
    if first in ('PCC', 'PC7') and all(still(seen.get(f'PC{i}')) for i in range(7, 14)):
        return 'PC7 to PC13: all still', ('PCC', 'PC_LD', 'CLKD'), ('U2',)
    return listed(seen, right)


def look_1b(seen, fault):
    if any(c in seen for c in CLOCKS):
        return listed(seen, fault['right']['1b']['k'])
    wrong = [d for d in DATA if d in seen]
    dead = [d for d in wrong if still(seen[d])]
    if dead and any(near(seen[d], 2) for d in wrong):
        return 'one data line is still, and another twice as fast', ('PC1',), ('U9',)
    if dead:
        return f'{dead[0]}: {seen[dead[0]]}', (dead[0],), ('U9',)
    if wrong:                                                   # (they all move, but not as they should)
        slow = [d for d in wrong if near(seen[d], max(seen[w] for w in wrong))]
        if slow == ['D1', 'D5']:
            return 'D1 and D5: slower than the others, and alike', ('PC0',), ('U9',)
        if len(slow) == 2:
            return f'{slow[0]} and {slow[1]}: slower than the others, and alike', tuple(slow), ()
        if len(wrong) == 8 and len(slow) == 8:
            return 'D0 to D7: all wrong, and all alike', ('S1', 'S3', 'S4', 'S5'), ('U3', 'U4')
        if len(wrong) == 8:
            return 'D0 to D7: all wrong, and some like others', ('D3', 'D4', 'D6'), ()
        return f'{len(wrong)} data lines: the wrong frequency', (*DATA, 'S3'), ('U3',)
    first = next((line for line in ORDER if line in seen), None)
    if first in ('F0', 'F1', 'F2'):
        n = int(first[1])
        if still(seen[first]):
            return f'{first}: {seen[first]}', (first, f'PC{4 - n}'), ('U3',)
        return f'{first}: the wrong frequency', ('D0', 'D1', 'D2', 'F0', 'F1'), ()
    return listed(seen, fault['right']['1b']['k'])


def look_1c(seen, fault):
    what, wires, chips = listed(seen, fault['right']['1c']['k'])
    if wires[0][0] != 'A' and wires[0] not in ('CARRY', 'H5X', 'IO'):
        return f'{wires[0]}: was right in 1a, and is not now', wires, ('U7', 'U8')
    if wires == ('A8',) and not still(seen['A8']):
        return what, ('A8', 'CARRY', 'H5X'), chips
    return what, wires, chips


def look_1d(seen, fault):
    high = [f'PC{i}' for i in range(8, 14)]
    if all(still(seen.get(p)) for p in high):
        page = sum((seen[p] == 'high') << i for i, p in enumerate(high))
        return f'PC13: still. Page ${page:02X}', tuple(TRAPS.get(page, '').split()), ('U1', 'U2') if page in TRAPS else ()
    if 'PC13' not in seen:
        return listed(seen, fault['right']['1d']['k'], ORDER_1D)
    if still(seen['PC13']):
        return listed(seen, fault['right']['1d']['k'], high)
    rate = 7372.8 / seen['PC13']
    for khz, wires, chips in JUMPS:
        if abs(rate - khz) <= khz / 25:
            return f'PC13: {khz} kHz', tuple(wires.split()), chips
    if rate < 1:
        if 'A0' in seen and not still(seen['A0']) and abs(seen['A0'] - 4) < .1:
            return 'PC13: 225 Hz, and A0: 1.8432 MHz', ('BANK1',), ()
        return f'PC13: under 1 kHz: it never jumps', ('PC_LD', 'S3', 'S4'), ('U4', 'U3')
    return f'PC13: {rate:.1f} kHz', (), ()


FREE = {'1a': look_1a, '1b': look_1b, '1c': look_1c, '1d': look_1d}


def look(fault):
    """(what he sees, the wires to look at, the chips to look at). No wires and no chips: nothing says where."""
    at, steps = fault['at'], fault['steps']
    if at in ('none', 'later'):
        return 'nothing: all good', (), ()
    if at == 'off':
        return 'all of that is good, but with every toggle off there is no `>`', ('BANK2', 'BANK3', 'BANK4'), ()
    if at[0] == '1':
        seen = dict(steps[at])
        if no_clock(fault):                                     # (the bench has no level for a clock: it is worked out here)
            line = 'CLK' if fault['name'].startswith('CLK ') else 'CLKD'
            return f'{line}: does not move, or not as it should', (line,), (DRIVER.get(line),)
        return FREE[at](seen, fault)
    r = steps['3' if at in '57' else at]
    said, page = r['said'], r['low'] >> 4 if r['high'] >> 4 == r['low'] >> 4 or r['high'] - r['low'] < 16 else None
    if at == '5':
        after = tidy(said).rpartition('All good')[2].count('>')
        return 'the menu does not hear a key' if after < 2 or '\0' in said else 'letters are lost, typed or pasted fast', ('SIN', 'RTS', 'CTS'), ('U11',)
    lines = [l for l in tidy(said).split('\n') if l.strip()]
    for line in reversed(lines):
        m = re.search(r'3 RAM: (D\d) bad', line)
        if m:
            return line, (m[1],), ('U10',)
        if re.search(r'3 RAM: (A\d+) (stuck|joined to (A\d+))', line):
            hit = [m.groups() for l in lines for m in [re.search(r'3 RAM: (A\d+) (?:stuck|joined to (A\d+))', l)] if m]
            wires = {w for h in hit for w in h if w}
            if len(hit) >= 6:
                return f'3 RAM: {hit[0][0]} to {hit[-1][0]}, all of them', ('MARH_LD', 'MARL_LD', 'CARRY', 'CLKD', 'H5X'), ('U7', 'U8')
            return line, tuple(wires), ('U10', 'U7', 'U8')
        m = re.search(r'Note: (/CTS|/DCD|/DSR)', line)
        if m:
            return line, {'/CTS': ('CTS',), '/DCD': ('DCD',), '/DSR': ('DSR', 'RI', 'OUT1')}[m[1]], ('U11',)
        if re.search(r'5 The serial line: ', line):
            return line, ('BAUD', 'SIN'), ('U11',)
        if '3 INC or DEC is wrong' in line:
            return line, ('S0',), ALU
        if at == '3' and '3 No RAM' in line:
            return '3 No RAM, with U10 in', ('IO', 'RD', 'WR'), ('U10',)
        if re.search(r'(3 RAM: \$|3 RAM: cell)', line):
            return line, (), ('U10',)
        if '4 The machine: LMPD' in line:
            return line, ('INTR', 'IRQ'), ()
        if '4 The machine: NX' in line:
            return line, ('MARH_LD',), ()
        if '4 The machine: DISP' in line:
            return line, ('D4',), ()
        if re.search(r'4 The (ALU|machine): ', line):
            return line, (), ()
    if page in SIGNS and r['why'] in ('repeats', 'waits', 'steps'):
        letter, wires, chips = SIGNS[page]
        tail = (tidy(said).replace('\n', ' ').strip() or ' ').split(' ')[-1]
        shown = f'{letter} again and again' if said.rstrip('\r\n')[-3:] == letter * 3 else 'one letter, wrong, for ever' if len(tail) > 1 else 'nothing'
        return f'{shown}; stops on page ${page >> 4:02X}, PC7-4 = {page & 15:X}', tuple(wires.split()), chips
    what = 'nothing on the terminal' if len(said.strip()) < 3 else 'U, and then a mess' if 'VMH11' not in said else 'words, and then a mess'
    if page is not None and r['why'] in ('repeats', 'waits'):
        what += f'; stops at ${page:03X}x'
    elif r['why'] == 'steps' or r['why'] == 'talks':
        what += ', round and round'
    return what, (), ()


def verdict(fault):
    if fault['at'] == 'none':
        return 'not found'
    if fault['at'] == 'later':
        return 'later'
    if fault['kind'] == 'header':                               # (it was well before the thing on J4 went in: so that is what is wrong)
        return 'named'
    _, wires, chips = look(fault)
    broken, at = about(fault)
    if broken & set(wires) or at & set(chips):
        return 'named'
    if not wires and not any(chips):
        near = at if fault['kind'] == 'cut' else at | {ref for (ref, _), w in LEGS.items() if w in broken}
        return 'narrowed' if near & set(NEW[fault['at']]) else 'misled'
    return 'misled'


STEP = {'1a': '1a', '1b': '1b', '1c': '1c', '1d': '1d', '2': '2', '3': '3-5', '5': 'k, f', 'off': 'Every toggle off', '7': '7, the header', 'none': 'Not at all'}
KINDS = {'stuck': 'A wire stuck low or high', 'cut': 'A leg cut, and what floats reads 0, or 1', 'join': 'Two pins side by side joined, and low wins, or high',
         'gone': 'A chip left out', 'swap': "Two GALs in each other's sockets", 'header': 'Something wrong on the header'}
HEADER = {'JP3 0': 'WIDE IO (JP3) is fitted',
          **{f'guest{way} {fight}': f'a chip on J4 {what}, {["low", "high"][fight]} wins' for fight in (0, 1) for way, what in
             ((1, 'never lets go of the bus'), (2, 'talks whenever /RD is low'), (3, 'talks at all 16 addresses of the IO window'))}}

PAGE = """# Every fault, and what it looks like

Made by `tools/faults.py` from what `tools/break.py` finds, so don't change it by hand. [`power-up.md`](power-up.md) is the guide, and
has the short list. This is the long one, for when you want to know what a certain wire would do.

Every wire, stuck low and stuck high. Every leg of every chip, cut. Every two pins that are side by side, joined, and every two pads of the PLCC sockets and of J4
that are next to each other. Every chip left out, and every two GALs in each other's sockets. WIDE IO fitted, and a chip on the header that doesn't let go of the bus. **One at a time, on the board as the eight fuse files make it.** Each climbs the ladder of the guide, and stops at the first
step that isn't right.

@@SUMS@@

- **Named:** what the guide says to look at for that sign holds the fault: the wire that is broken, or the chip whose leg it is.
- **Narrowed,** marked (?): nothing says which, but it is right to look at the chips that went in at that step.
- **Misled,** marked **wrong place**: the guide sends you to something else first. [What they are](power-up.md#what-nothing-here-finds).
- **Not found:** the machine passes everything. [Why, and what does find them](power-up.md#what-nothing-here-finds).

**The joined pins are counted as if step 0 had been left out.** The meter, from pin to pin on the empty sockets, finds every one that is on the board, and names it.

**A chip turned round in its socket is not here,** for the simulator can't do that. A PLCC doesn't go in turned. A DIP that is turned has its power the wrong way round, and gets hot: look at the current.

@@STEPS@@

**How the untidy things are treated.** A leg that is cut reads 0 in one run and 1 in the other, and stays there. The bus keeps its last level while nobody drives it.
Where two outputs fight, low wins in one run and high in the other. A real chip can do either, and change its mind, so what you see may be a
mixture of the two columns. There are no delays: a chip that is too slow is not here at all.

**How to read it:** the step where it is first seen, in bold, and what is seen there. In step 1 that is the first line of the guide's list that is wrong. In step 2 it is the letter that
comes for ever, and where the program stops: the page on `PC8` to `PC13`, and `PC7` to `PC4`.

## A wire stuck

@@STUCK@@

## A leg cut

@@CUT@@

## Two pins joined

@@JOIN@@

## A chip left out

@@GONE@@

## Two GALs swapped

@@SWAP@@

## The header

@@HEADER@@
"""

if __name__ == '__main__':
    data = json.load(open(sys.argv[1]))
    faults = [dict(f, right=data['right'], at='7' if f['kind'] == 'header' and f['at'] != 'none' else f['at']) for f in data['faults'] if f['kind'] != 'good']
    verdicts = [(f, verdict(f)) for f in faults]
    if '--print' in sys.argv:
        for f, v in verdicts:
            if v in sys.argv[3:]:
                print(v, '|', f['at'], '|', words(f), '|', look(f)[0])
    table = {k: collections.Counter() for k in KINDS}
    for f, v in verdicts:
        table[f['kind']][v] += 1
        table[f['kind']][f['at']] += 1
    total = sum(table.values(), collections.Counter())
    names = ('named', 'narrowed', 'misled', 'not found')
    sums = ['| | Tried | Found | Named | Narrowed | Misled | Not found |', '|---|---|---|---|---|---|---|']
    for k, t in [*table.items(), ('', total)]:
        n = sum(t[v] for v in names)
        row = [KINDS.get(k, 'All'), *(f'{x:,}' for x in (n, n - t['not found'], *(t[v] for v in names)))]
        sums.append('| ' + ' | '.join(f'**{x}**' if not k else x for x in row) + ' |')
    print('\n'.join(sums))
    steps = ['| Step | First seen there |', '|---|---|'] + [f'| {STEP[k]} | {total[k]} |' for k in STEP]

    def cell(f, v):
        what = look(f)[0].replace('|', '/')
        what = f'**{STEP[f["at"]]}** {what}' if f['at'] != 'none' else 'not found'
        return what + {'narrowed': ' (?)', 'misled': ' (**wrong place**)'}.get(v, '')
    pairs = collections.defaultdict(dict)                       # {(kind, what is broken): {the first way, the second}}
    for f, v in verdicts:
        what, _, way = f['name'].rpartition(' ') if f['kind'] in ('stuck', 'cut', 'join', 'header') else (f['name'], '', '0')
        pairs[f['kind'], what][way] = cell(f, v)

    def rows(kind, head):
        out = [f'| {" | ".join(head)} |', '|' + '---|' * len(head)]
        for (k, what), ways in pairs.items():
            if k != kind:
                continue
            if kind == 'stuck':
                first = f'`{what}`'
            elif kind == 'gone':
                first = f'{what} {NAME.get(what, "")}'
            elif kind == 'header':
                first = HEADER[what + ' 0'].replace(', low wins', '')
            elif kind == 'swap':
                first = ' and '.join(NAME[r] for r in what.split())
            else:
                ref, pins = what.split('.')
                first = f'{ref} {pins}, ' + ' and '.join(f'`{LEGS[ref, int(p)]}`' for p in pins.split('-'))
            both = [ways['0']] if kind in ('gone', 'swap') else [ways['0'], '-'] if '1' not in ways else [ways['0'], 'the same' if ways['1'] == ways['0'] else ways['1']]
            out.append(f'| {first} | {" | ".join(both)} |')
        return '\n'.join(out)

    text = PAGE
    for key, value in dict(SUMS='\n'.join(sums), STEPS='\n'.join(steps), STUCK=rows('stuck', ['Wire', 'Stuck low', 'Stuck high']), CUT=rows('cut', ['Leg', 'It reads 0', 'It reads 1']),
                           JOIN=rows('join', ['Pins', 'Low wins', 'High wins']), GONE=rows('gone', ['Left out', 'What he sees']), SWAP=rows('swap', ['Swapped', 'What he sees']),
                           HEADER=rows('header', ['On J4', 'Low wins', 'High wins'])).items():
        text = text.replace(f'@@{key}@@', value)
    open(os.path.join(HERE, '..', 'docs', 'faults.md'), 'w').write(text)
