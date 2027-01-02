#!/usr/bin/env python3
"""The MMU: mmu.v says what it is. This is the same as cells and products, which is what a fuse file is made of.

    python3 gal/cpld/mmu.py PRJBUREAU          make the fuses, and try them against mmu.v (needs iverilog)
    python3 gal/cpld/mmu.py PRJBUREAU --jed FILE    try another fuse file with these pins, such as Microchip's in gal/cpld/microchip
    python3 gal/cpld/mmu.py PRJBUREAU --fit    find a place for everything first. THIS MOVES THE PINS: not once the board is routed
"""
import random, sys
import atf1504 as A

A.bureau(sys.argv[1])
D = [f'D{i}' for i in range(6)]; A4 = [f'A{i}' for i in range(4)]; H = [f'A{i}' for i in range(10, 16)]
m = A.Design('mmu', ['IO', *A4, *H, *D, 'D7'], {'C1': '/WR'}, 'RESET',
             [[*D, 'D7'], A4, H, [f'RA{i}' for i in range(13, 19)], [f'BA{i}' for i in range(14, 19)]])
bits = lambda names, n: {s: n >> i & 1 for i, s in enumerate(names)}
at = lambda n: {'IO': 1, **bits(A4, n)}                         # a write to $FEF0 + n
for p in range(8):                                              # for each page of 8K: which 8K of the RAM it shows
    for k in range(6): m.register(f'P{p}_{k}', {D[k]: 1}, enable={**at(7), **bits(['PAGE0', 'PAGE1', 'PAGE2'], p)})
for i in range(3): m.register(f'PAGE{i}', {D[i]: 1}, enable=at(6), clear=True)
m.register('MAP_ON', {'D7': 1}, enable=at(6), clear=True)
m.register('BANK_ON', {'D7': 1}, enable=at(5), clear=True)
for i in range(5): m.register(f'BA{14 + i}', {D[i]: 1}, enable=at(5), pin=True, on={'BANK_ON': 1}, slow=True)
for k in range(6):
    page = lambda p: bits(H[3:], p)
    t = [{'MAP_ON': 1, f'P{p}_{k}': 1, **page(p)} for p in range(7)] + [{'MAP_ON': 1, f'P7_{k}': 1, **page(7), h: 0} for h in H[:3]]
    if k < 3: t += [{'MAP_ON': 0, H[3 + k]: 1}, {h: 1 for h in H}]      # the map is off, or it is the top 1K
    m.output(f'RA{13 + k}', t, low=k == 4)                      # A17 goes out upside down: mmu.v says why
if '--fit' in sys.argv: m.fit(seconds=150)
if A.given(): m.load()
else:
    m.fuses('VMH11 MMU, ATF1504AS-10JU44, made by gal/cpld/mmu.py. Not yet tried in a chip')
    m.cupl('The map of memory, and the ROM bank by software.')
    print('switches used of 40:', m.used)
    print(', '.join(f'{n} {s}' for n, s in sorted(m.pins.items())))

# ---- try it: the fuses and mmu.v get the same writes and reads, made up at random
OUT = [*(f'RA{i}' for i in range(13, 19)), *(f'BA{i}' for i in range(14, 19))]
random.seed(1); log = []
def go(kind, a=0, d=0):
    """kind 0: RESET. 1: a write. 2: look at the lines."""
    chip.set({'IO': int(a >> 4 == 0xFEF), **{f'A{i}': a >> i & 1 for i in (*range(4), *range(10, 16))}, **{f'D{i}': d >> i & 1 for i in (*range(6), 7)}})
    if kind == 0: chip.set({'RESET': 1}); chip.settle(); chip.set({'RESET': 0})
    if kind == 1: chip.rise('C1')
    got = chip.settle() if kind == 2 else {}
    log.append(f"{kind} {a:04x} {d:02x} {''.join(str(got.get(s, 'z')) for s in reversed(OUT))}")
for run in range(30):
    chip = A.Chip(m, A.given()); go(0)
    for p in range(8): go(1, 0xFEF6, p); go(1, 0xFEF7, random.getrandbits(6))       # what the map wakes up with is not known
    go(1, 0xFEF5, 0)
    for _ in range(1200):
        x = random.random()
        if x < .01: go(0)
        elif x < .6: go(1, random.choice([0xFEF5, 0xFEF6, 0xFEF7, random.randrange(0xFEF0, 0xFF00), random.randrange(65536)]), random.getrandbits(8))
        go(2, random.choice([random.randrange(65536), random.randrange(0xF800, 0x10000)]), random.getrandbits(8))
A.against('mmu', log)
