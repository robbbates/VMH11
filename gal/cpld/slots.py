#!/usr/bin/env python3
"""The chip of the slots board: slots.v says what it is. This is the same as cells and products, which is what a fuse file is made of.

    python3 gal/cpld/slots.py PRJBUREAU          make the fuses, and try them against slots.v (needs iverilog)
    python3 gal/cpld/slots.py PRJBUREAU --jed FILE    try another fuse file with these pins, such as Microchip's in gal/cpld/microchip
    python3 gal/cpld/slots.py PRJBUREAU --fit    find a place for everything first. THIS MOVES THE PINS: not once the board is routed
"""
import random, re, sys
import atf1504 as A

A.bureau(sys.argv[1])
N = ['N0', 'N1', 'N2', 'N3']; A4 = [f'A{i}' for i in range(4)]; DATA = [f'D{i}' for i in range(8)]; SEL = [f'SEL{i}' for i in range(1, 6)]
m = A.Design('slots', ['IO', *A4, '/RD', 'SECOND'], {'C1': 'CLKD', 'C2': '/WR'}, 'RESET', [DATA, A4, SEL, ['TO_CPU', '/BUF', '/IRQ']])
m.both = {d: 'OUT_' + d for d in DATA}                          # the data pins go both ways: OUT_D0 is what this chip puts on D0
bits = lambda names, n: {s: n >> i & 1 for i, s in enumerate(names)}
ones = lambda names: {s: 1 for s in names}
HERE = {'IO': 1, 'A3': 0}
TIMER = {**HERE, **bits(A4[:3], 1), **bits(N, 0), 'SECOND': 0}  # $FEF1, number 0, first board

for i in range(4): m.register(N[i], {DATA[i]: 1}, clock=1, enable={'IO': 1, **bits(A4, 15)}, clear=True)
for i in range(2): m.register(f'RATE{i}', {DATA[i]: 1}, clock=1, enable=TIMER, clear=True)

# The first 512: a bit turns over when all below it are 1
PRE = [f'PRE{i}' for i in range(9)]; C = [f'COUNT{i}' for i in range(8)]
for i, s in enumerate(PRE): m.register(s, {s: 0}, enable=ones(PRE[:i]) or None, clear=True)
# The rest: the same, but after 255 comes `first`. ALL2 to ALL7: all bits below that one are 1
for i in range(2, 8): m.output(f'ALL{i}', [ones(C[:i])], pin=False)
last = {'ALL7': 1, 'COUNT7': 1}                                 # all eight are 1
first = [{**last, 'RATE1': 1, 'RATE0': 0}] * 4 + [last] + [{**last, 'RATE1': 1, 'RATE0': 1}] * 2 + [None]
for i, s in enumerate(C):
    below = None if i == 0 else 'COUNT0' if i == 1 else f'ALL{i}'
    d = [{s: 0}] if i == 0 else [{s: 1, below: 0}, {s: 0, below: 1}]
    m.register(s, d + [first[i]] * (first[i] is not None), enable=ones(PRE), clear=True)
m.register('TICK', [{**ones(PRE), **last, 'RATE0': 1}, {**ones(PRE), **last, 'RATE1': 1}], clear=True)

# How many wait: 0 to 15, and 15 stays. LOW2: the lower two bits are 1. Where a third product is needed it is the XORed one: no two are on together
W = [f'WAIT{i}' for i in range(4)]; heard = {**TIMER, '/WR': 0}; full = ones(W)
m.output('LOW2', [{W[0]: 1, W[1]: 1}], pin=False)
m.register(W[0], [{W[0]: 0}, full], enable={'TICK': 1}, clear_when=heard)
m.register(W[1], [{W[1]: 1, W[0]: 0}, {W[1]: 0, W[0]: 1}], xor=full, enable={'TICK': 1}, clear_when=heard)
m.register(W[2], [{W[2]: 1, 'LOW2': 0}, {W[2]: 0, 'LOW2': 1}], xor=full, enable={'TICK': 1}, clear_when=heard)
m.register(W[3], [{W[3]: 1}, {W[2]: 1, 'LOW2': 1}], enable={'TICK': 1}, clear_when=heard)
m.output('ASKS', [bits(W, 0), {'RATE0': 0, 'RATE1': 0}], pin=False, low=True)
m.output('/IRQ', [], on={'ASKS': 1})

read = {**TIMER, '/RD': 0}
for i, s in enumerate(['RATE0', 'RATE1', None, None, *W]): m.output(f'OUT_D{i}', [{s: 1}] if s else [], on=read)
for i in range(1, 6): m.output(f'SEL{i}', [{**HERE, **bits(N, i), 'SECOND': 0}, {**HERE, **bits(N, i + 5), 'SECOND': 1}])
m.output('ZERO', [bits(N, 0)], pin=False)
m.output('THROUGH', [{'SECOND': 0}, {'ZERO': 1}, {'N3': 1}, {'N2': 1, 'N1': 1}], pin=False)
m.output('TO_CPU', [{**HERE, '/RD': 0, 'THROUGH': 1}], xor={**HERE, '/RD': 0, 'THROUGH': 1, 'ZERO': 1, **bits(A4[:3], 1)})       # all reads, and then not the timer's
m.output('/BUF', [{**HERE, '/RD': 0}, {'IO': 1, '/WR': 0}], low=True)
if '--fit' in sys.argv: m.fit(seconds=100)
if A.given(): m.load()
else:
    m.fuses('VMH11 slots board, ATF1504AS-10JU44, made by gal/cpld/slots.py. Not yet tried in a chip')
    m.cupl('Which slot answers, a timer, and the bus buffers.')
    print(len(m.cells), 'of 64 cells; switches used of 40:', m.used)
    print(', '.join(f'{n} {s}' for n, s in sorted(m.pins.items())))

# ---- try it: the fuses and slots.v get the same steps
OUT = [*DATA, *SEL, '/IRQ', 'TO_CPU', '/BUF']; log = []; random.seed(1)
def put(a, rd, wr, d, clkd): chip.set({'IO': int(a >> 4 == 0xFEF), **{f'A{i}': a >> i & 1 for i in range(4)}, '/RD': rd, '/WR': wr, 'SECOND': second, 'CLKD': clkd, **{s: d >> i & 1 for i, s in enumerate(DATA)}})
def look(kind, a, d):
    got = chip.settle(); log.append(f"{kind} {a:04x} {d:02x} {second} {''.join(str(got.get(s, 'z')) for s in reversed(OUT)).rjust(24, '0')}"); return got
def step(kind, a=0, d=0):
    """One step of the machine. kind 0: RESET. 1: a write. 2: a read. 3: neither. What the lines do is looked at with the clock low, in the second half of the step."""
    if kind == 0: chip.set({'RESET': 1}); chip.settle(); chip.set({'RESET': 0}); put(0, 1, 1, 0, 1); log.append(f'0 0000 00 {second} ' + '0' * 24); return
    put(a, int(kind != 2), int(kind != 1), d, 0); got = look(kind, a, d)
    chip.rise('C1')                                             # the clock goes up, and /WR ends: together, in truth. A tick that comes in that very moment may be lost
    if kind == 1: chip.rise('C2')
    return got
REGISTERS = [*PRE, *C, *W, 'RATE0', 'RATE1', 'TICK']
where = dict(m.at)                                              # the cell of each register. Microchip's fitter chose others, and says so in the .fit beside its .jed
if A.given(): where.update((n, 'MC' + c) for n, c in re.findall(r'^(\w+) is placed at feedback node \d+ \(MC (\d+)\)', open(A.given()[:-4] + '.fit').read(), re.M))
def jump(**bits_):
    """Put the chip, and slots.v with it, in the middle of things: a whole tick is 100,000 clocks. What is not said is made up at random."""
    for r in REGISTERS: chip.q[where[r]] = bits_.get(r, random.getrandbits(1))
    log.append(f"5 0000 00 {second} " + ''.join(str(chip.q[where[r]]) for r in reversed(REGISTERS)))
for second in (0, 1):
    chip = A.Chip(m, A.given()); step(0); step(1, 0xFEF1, 0)
    for _ in range(5000):
        a = random.choice([0xFEFF, 0xFEF1, random.randrange(0xFEF0, 0xFF00), random.randrange(65536)]); x = random.random()
        step(0) if x < .005 else step(1 if x < .4 else 2 if x < .9 else 3, a, random.choice([random.getrandbits(8), random.randrange(12)]))
    for _ in range(1200):                                       # just before a count turns over, and just before a tick, and anywhere
        step(1, 0xFEFF, 0); jump(**{p: int(i > 0) for i, p in enumerate(PRE)}, **({c: 1 for c in C} if random.random() < .5 else {}))
        for _ in range(3): step(random.choice([2, 2, 2, 3, 1]), 0xFEF1, random.randrange(4))
A.against('slots', log)

# ---- and how long a tick is, which slots.v alone can tell in no time
import os, subprocess, tempfile
with tempfile.TemporaryDirectory() as tmp:
    subprocess.run(['iverilog', '-g2012', '-DLENGTH', '-o', tmp + '/t', A.HERE + '/slots_test.v', A.HERE + '/slots.v'], check=True)
    print(subprocess.run([tmp + '/t'], check=True, capture_output=True, text=True).stdout.strip())
