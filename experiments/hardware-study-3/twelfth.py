#!/usr/bin/env python3
"""What a twelfth chip could save on the machine as it is now: the most, from the pairs of instructions that programs run.

    python3 experiments/hardware-study-3/twelfth.py DIR NAME ...     DIR has a folder of counts for each NAME (see counts.py)

Overlap: a FETCH can go into the last step of the instruction before it if the ROM is silent in that step and PC is not
loaded. "any" is every such FETCH. "no register" leaves out the instructions that name a register, codes $80 and up: their
FETCH also gives MAR the register's number, over the bus, and in an overlap the bus is busy.

A spare register: LDA r+, LMP is 5 steps and would be 4. A store of A at an address in two registers is 14 steps by way of
page SCR (PLANT, ATPLANT) and would be 6. The second is counted where LML r,#p is followed by LMH M+, which is a little too often.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', '..', 'tools')]
import counts
import places
import steps

table, codes = steps.table(), steps.by_code()


def last(code):
    step = table[codes[code][0].step]
    while 'FETCH' not in step.then:
        step = table[step.then]
    return step


known = [c for c in range(256) if codes[c]]
silent = [c for c in known if 'ROM_OE' not in last(c).lines and not any('PC_LD' in line for line in last(c).lines)]
print('% of all steps saved   overlap, any   overlap, no register   spare register')
for name in sys.argv[2:]:
    rom = counts.fnv(open(places.rom(name + '.bin'), 'rb').read())
    total = counts.read(os.path.join(sys.argv[1], name), rom)[0]
    every = float(total[counts.STEP:counts.STEP + 64].sum())
    pair = lambda a, b: int(total[counts.PAIR + a * 256 + b])
    any_ = sum(pair(a, b) for a in silent for b in known)
    plain = sum(pair(a, b) for a in silent for b in known if b < 0x80)
    spare = sum(pair(a, 0x54) for a in range(0x80, 0x90)) + 8 * sum(pair(a, 0x52) for a in range(0xC0, 0xD0))
    print(f'{name:<22} {100 * any_ / every:>12.1f} {100 * plain / every:>22.1f} {100 * spare / every:>16.1f}')
