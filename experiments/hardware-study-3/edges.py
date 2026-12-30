#!/usr/bin/env python3
"""What CTL's lines do while the step's number changes, worked out from CTL's fuses.

    python3 experiments/hardware-study-3/edges.py

The six bits S0-S5 leave SEQ's registers a few ns apart. While they change, CTL sees some mixture of
the old number and the new one. tools/steps.py asks about /RD only, and from its own equations. This
asks about every line that is not looked at only when the clock rises (/RD, /ROM_OE, /A_OE, /WR),
from the fuses, over every change of step there is: every step to the one after it, FETCH to each
code's first step, the block store to itself and to FETCH, RESET to WAKE to FETCH, and any step to
RESET (the reset button, which clears SEQ at once, in the middle of a step).

For each line and each change it says one of:

    quiet      it has the same level at both ends and at every mixture, and one product term holds
               it on all the way (or none is ever on)
    hands on   on at both ends and at every mixture, but no one product term stays on: one lets go
               as another takes hold, and the pin may dip for a moment
    pulse      the same at both ends, but some mixture has the other level
    clean      it changes once
    bounce     it changes, and some order of the bits makes it change, go back, and change again
"""
import os
import sys
from itertools import product

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'tools'))
import fuses
import steps

ctl = fuses.Fuses('CTL')
PIN = {wire: pin for pin, wire in ctl.wire.items()}
S_PINS = [PIN[f'S{i}'] for i in range(6)]
TABLE = steps.table()
NAME = {s.number: name for name, s in TABLE.items()}
NUMBER = {name: s.number for name, s in TABLE.items()}


def terms_of(wire):
    """The line's product terms, as dicts {pin: level}. A line is on when any term is true."""
    for pin, registered, high, terms, enable in ctl.outputs:
        if ctl.wire[pin] == wire:
            assert not registered and enable == []
            return [{p: level for p, _, level in t} for t in terms], high
    raise KeyError(wire)


def inputs(number, t, clk):
    values = {pin: bool(number >> i & 1) for i, pin in enumerate(S_PINS)}
    values[PIN['T']] = bool(t)
    values[PIN['CLK']] = bool(clk)
    return values


def true_terms(terms, values):
    return [i for i, term in enumerate(terms) if all(values[p] == level for p, level in term.items())]


def mixtures(a, b):
    differ = a ^ b
    some = differ
    out = [a]
    while some:
        out.append(a ^ some)
        some = some - 1 & differ
    return out


def ways():
    out = {}
    for name, s in TABLE.items():
        for then in s.then.split('/'):
            if then == 'code':
                for c in steps.codes():
                    out[(NUMBER[name], NUMBER[c.step])] = 'runs'
            else:
                out[(NUMBER[name], NUMBER[then])] = 'runs'
    for name in TABLE:
        if name != 'RESET':
            out.setdefault((NUMBER[name], 0), 'reset button')
    return out


def judge(terms, a, b, t, clk):
    on = lambda m: bool(true_terms(terms, inputs(m, t, clk)))
    mix = mixtures(a, b)
    if on(a) == on(b):
        if any(on(m) != on(a) for m in mix):
            return 'pulse'
        if on(a):
            held = set(true_terms(terms, inputs(a, t, clk)))
            for m in mix:
                held &= set(true_terms(terms, inputs(m, t, clk)))
            return 'quiet' if held else 'hands on'
        return 'quiet'
    for m in mix:                       # m is reached, with the new level: can a later mixture have the old one?
        if on(m) == on(b) and any(on(x) != on(b) for x in mixtures(m, b)):
            return 'bounce'
    return 'clean'


def main():
    all_ways = ways()
    print(f'{len(all_ways)} changes of step: {sum(v == "runs" for v in all_ways.values())} that a program makes, '
          f'and {sum(v != "runs" for v in all_ways.values())} by the reset button')
    for wire in ('RD', 'ROM_OE', 'A_OE', 'WR'):
        terms, high = terms_of(wire)
        print(f'\n/{wire}: {len(terms)} product terms, the pin is {"high" if high else "low"} when on')
        for clk in ((1,) if wire != 'WR' else (1, 0)):
            count = {}
            shown = []
            for (a, b), why in sorted(all_ways.items()):
                verdicts = {judge(terms, a, b, t, clk) for t in (0, 1)}
                for v in verdicts:
                    count[(why, v)] = count.get((why, v), 0) + 1
                    if v in ('pulse', 'bounce', 'hands on'):
                        shown.append(f'    {v:9s} {NAME[a]} ({a}) to {NAME[b]} ({b}), {why}')
            print(f'  clock {"high" if clk else "low"}: ' + ', '.join(f'{n} {v} ({why})' for (why, v), n in sorted(count.items())))
            print('\n'.join(shown))
    # does T or the clock reach a line it should not?
    print()
    for pin, registered, high, terms, enable in ctl.outputs:
        used = sorted({ctl.wire[p] for t in terms for p, _, _ in t})
        print(f'{ctl.wire[pin]:8s} pin {pin}: {len(terms)} terms, looks at {" ".join(used)}')


if __name__ == '__main__':
    main()
