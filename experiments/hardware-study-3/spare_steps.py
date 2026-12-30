#!/usr/bin/env python3
"""The 11 step numbers that no step has, and reset, worked out from the fuses of SEQ and CTL.

    python3 experiments/hardware-study-3/spare_steps.py

No program can reach one of the 11. Noise could, or a register that could not make up its mind. So, for
each of them, with every byte on the bus and every F and T: what do CTL's lines do there, and where
does SEQ go next? And for reset: what do the lines do in RESET and WAKE, and does anything there
look at S4, the one bit in which the two differ?
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'tools'))
import sim
import steps

TABLE = steps.table()
NAME = {s.number: name for name, s in TABLE.items()}
seq, ctl = sim.Chip('SEQ'), sim.Chip('CTL')
S_PIN = {i: next(p for p, w in seq.wire.items() if w == f'S{i}' and p >= 14) for i in range(6)}
F_PIN = {i: next(p for p, w in seq.wire.items() if w == f'F{i}' and p >= 14) for i in range(3)}
P5_PIN = next(p for p, w in seq.wire.items() if w == 'P5' and p >= 14)
LINES = ['ROM_OE', 'RD', 'A_OE', 'WR', 'A_LD', 'PC_LD', 'MARL_LD', 'MARH_LD', 'MAR_CNT']
LOW = {'ROM_OE', 'RD', 'A_OE', 'WR'}           # these pins are low when the line is on


def lines_at(number, t, clk):
    net = dict.fromkeys(set(ctl.wire.values()) | set(seq.wire.values()), False)
    for i in range(6):
        net[f'S{i}'] = bool(number >> i & 1)
    net['T'], net['CLK'] = bool(t), bool(clk)
    ctl.settle(net, ctl.reg)
    return {l for l in LINES if net[l] != (l in LOW)}


def next_steps(number):
    """Every step that can follow, over all 256 bytes, F and P5."""
    out = set()
    for byte in range(256):
        for f in range(8):
            net = dict.fromkeys(seq.wire.values(), False)
            net['RST'] = True                       # the pin /RST is high: no reset
            for i in range(8):
                net[f'D{i}'] = bool(byte >> i & 1)
            reg = dict.fromkeys(range(14, 24), False)
            for i in range(6):
                reg[S_PIN[i]] = bool(number >> i & 1)
            for i in range(3):
                reg[F_PIN[i]] = bool(f >> i & 1)
            new = seq.clock(net, reg)
            out.add(sum(new[S_PIN[i]] << i for i in range(6)))
    return out


def main():
    spare = [n for n in range(64) if n not in NAME]
    print(f'{len(spare)} numbers have no step: {spare}\n')
    print('number  lines on, clock high | more with the clock low | more with T       then')
    for n in spare:
        high = lines_at(n, 0, 1)
        low = lines_at(n, 0, 0) - high
        t = (lines_at(n, 1, 1) | lines_at(n, 1, 0)) - high - low
        talkers = high & {'ROM_OE', 'RD', 'A_OE'}
        then = sorted(next_steps(n))
        print(f'{n:4d}    {" ".join(sorted(high)) or "-":36s} | {" ".join(sorted(low)) or "-":3s} | {" ".join(sorted(t)) or "-":6s}'
              f' {"TWO TALK " if len(talkers) > 1 else ""}-> {", ".join(NAME.get(x, f"{x} (spare)") for x in then)}')
    # how long can it stay among the spare numbers?
    inside = {n: {x for x in next_steps(n) if x in spare} for n in spare}
    stuck = set(spare)
    for _ in range(12):
        stuck = {n for n in stuck if inside[n] & stuck}
    print(f'\ncan stay among the spare numbers for ever: {sorted(stuck) or "none"}')

    print('\nRESET and WAKE:')
    for n in (0, 16):
        for clk in (1, 0):
            for t in (0, 1):
                print(f'  {NAME[n]:5s} clock {"high" if clk else "low "} T={t}: lines on: {" ".join(sorted(lines_at(n, t, clk))) or "-"}')
        print(f'  {NAME[n]} -> {[NAME.get(x, x) for x in sorted(next_steps(n))]}')
    # every used step: does it always go where the table says? (a cross-check of this script)
    wrong = 0
    for name, s in TABLE.items():
        got = {NAME.get(x, x) for x in next_steps(s.number)}
        want = {c.step for c in steps.codes()} if s.then == 'code' else set(s.then.split('/'))
        if name == 'FETCH':
            spare_codes = got - want
            print(f'\nFETCH -> {len(want & got)} first steps of codes, and for bytes that are no code: {sorted(spare_codes, key=str)}')
        elif got != want:
            wrong += 1
            print('  differs:', name, got, want)
    print(f'steps that go elsewhere than gal/steps.txt says: {wrong}')


if __name__ == '__main__':
    main()
