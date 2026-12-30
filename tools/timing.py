#!/usr/bin/env python3
"""Work out how fast VMH11 can be clocked, from datasheet delays.

    python3 tools/timing.py

A step must be long enough for the slowest thing that can happen in one. Every path
below starts at a clock edge, when registers change, and ends at the next edge, when a
register must already have its new value waiting (its setup time).

tools/sim.py has no delays in it, so this is the only place they are counted. It is
arithmetic on the worst case from each part's datasheet, not a measurement.

  GAL    Microchip ATF22V10C.  pd: any input to an output.  co: clock to an output.
         s: how long before the clock an input must be ready
  ROM    Microchip SST39SF040-55, in a PLCC: 55 ns from address
  UART   TI TL16C550C: 45 ns from /RD to its data
  RAM    Alliance AS6C1008-55: 55 ns from address or chip enable, 30 ns from /OE, and
         /WR low for 45 ns. (From memory of its datasheet. Check before buying.)
"""
GAL = {'15 ns': dict(pd=15, co=8, s=10), '10 ns': dict(pd=10, co=6.5, s=4.5), '7.5 ns': dict(pd=7.5, co=5.5, s=3.5)}
ROM = 55
RAM = dict(address=55, enable=55, oe=30, write=45)
UART = 45
CARRIES = 4             # C2, C4, C6, C7: the signals in a row that the last bit of an add waits for


BOARD = ('15 ns', '10 ns')        # what is on the board: six GALs of the first, and the two ALU chips of the second
MHZ = 7.3728                    # and its oscillator
DUTY = 0.45                     # the clock is low for at least this much of a step (CTS MXO45: 45% to 55%)


def paths(rest, alu):
    """Each path's name and its length in ns. rest is the speed of the PC, MAR, SEQ and CTL chips."""
    pd, co, s = rest['pd'], rest['co'], rest['s']
    add = CARRIES * alu['pd'] + alu['s']
    ram = co + max(RAM['address'], RAM['enable'], pd + RAM['oe'])   # IO is a register: it is ready with the address
    return {
        'Add a number: PC, ROM, bus, four carries, A': co + ROM + add,
        'Add a cell: MAR, RAM, bus, four carries, A': ram + add,
        'The next UART select, or a register: ROM, bus, H5X or CARRY, MARH': co + ROM + pd + s,
        'A jump from RAM, as DISP: MAR, RAM, bus, PC': ram + s,
        'Fetch: PC, ROM, bus, SEQ': co + ROM + s,
        'Read the UART: MAR, /RD, UART, bus, A': co + pd + UART + alu['s'],
        'A jump that looks at A: A, ZL, T, PC_LD, PCC, PC': alu['co'] + 2 * alu['pd'] + 2 * pd + s,
        'A write: the clock must be low this long': RAM['write'] + pd,
    }


if __name__ == '__main__':
    kinds = {'all 15 ns': ('15 ns', '15 ns'), 'as built': BOARD, 'all 10 ns': ('10 ns', '10 ns')}
    table = {kind: paths(GAL[a], GAL[b]) for kind, (a, b) in kinds.items()}
    print(f"{'Path, in ns':66}" + ''.join(f'{kind:>12}' for kind in table))
    for name in table['as built']:
        print(f'{name:66}' + ''.join(f'{table[kind][name]:12.1f}' for kind in table))
    print()
    step = 1000 / MHZ
    for kind, sums in table.items():
        *whole, write = sums                    # the write has only the low part of the clock
        longest = max(whole, key=sums.get)
        shortest = max(sums[longest], sums[write] / DUTY)
        print(f'{kind}: a step can be {shortest:.1f} ns, which is {1000 / shortest:.1f} MHz.')
    print(f'as built: {MHZ} MHz is a step of {step:.1f} ns, and the clock is low for at least {DUTY * step:.1f} ns of it.')
    sums = table['as built']
    assert max(sums[n] for n in whole) <= step and sums[write] <= DUTY * step, 'the board is too fast for its parts'
