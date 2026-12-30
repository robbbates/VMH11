#!/usr/bin/env python3
"""The ends of things: what tools/timing.py does not ask. Every number is a datasheet's, least and most.

    python3 experiments/hardware-study-3/ends.py

tools/timing.py asks one question of every path: is the data there before the clock? It uses each part's slowest
number, and that is the right number for that question. Here are the other questions, where the FASTEST number of
one part meets the slowest of another:

  1  the end of a write: does /WR let go before the address moves?
  2  the start of a write, its length, and the data's set-up
  3  the UART's own rules for a store and for a read
  4  between two steps: how long can two parts talk at once, and how long can nobody talk?
  5  hold: does a register's input stay long enough after the clock?
  6  the loads on a data line and on CLKD, and the current

Times are in ns. "Sheet" is the worst that the datasheets' limits allow, each part at its own extreme.
"One chip" takes two outputs of the same GAL, switched by the same edge, to be within SAME ns of each other:
no datasheet gives that number, and it is the only thing here that is taken on trust. "Usual" is with each
part in the middle of its range.
"""

# ---- the datasheets (least, most). None = the sheet does not say
G15 = dict(pd=(3, 15), co=(2, 8), s=10, h=0, on=(3, 15), off=(3, 15))            # ATF22V10C-15: SEQ CTL PCL PCH MARL MARH
G10 = dict(pd=(3, 10), co=(2, 6.5), s=4.5, h=0, on=(3, 10), off=(3, 9))          # ATF22V10C-10: ALUL ALUH
ROM = dict(taa=55, toe=35, on=(0, 35), off=(0, 20), toh=0)                       # SST39SF040-55, by /OE
RAM = dict(taa=55, tce=55, toe=30, on=(5, 30), off=(0, 20), toh=10,              # AS6C1008-55, by /OE
           tas=0, twp=45, twr=0, tdw=25, tdh=0)
UART = dict(on=(0, 45), off=(0, 20),                                             # TL16C550C at 5 V
            wr_width=40, rd_width=40, d_setup=15, d_hold=5, a_hold_wr=10, a_hold_rd=20, cs_hold_rd=10,
            a_setup=7, gap=40)
PERIOD = 1000 / 7.3728
LOW = (0.45 * PERIOD, 0.55 * PERIOD)        # the oscillator: 45 to 55% is what tools/timing.py takes. Some cans are 40 to 60
R1 = (0.8, 1.6)                             # CLKD_OUT to CLKD: 33 ohm into seven clock pins (5 to 8 pF each) and the track
SAME = 2                                    # two outputs of one GAL, same edge: within this of each other (taken on trust)
MID = lambda r: sum(r) / 2


def row(what, need, sheet, one, usual):
    flag = lambda v: '' if v is None else f'{v - need:+6.1f}'
    print(f'  {what:<58} {need:>5}  {flag(sheet):>7} {flag(one):>8} {flag(usual):>7}')


def head(title):
    print(f'\n{title}\n  {"":<58} {"needs":>5}  {"sheet":>7} {"one chip":>8} {"usual":>7}     (the last three: how much is to spare)')


def main():
    pd, co = G15['pd'], G15['co']
    # A step starts when CLK rises at CTL's pin 1: that is time 0. The seven other GALs see it at E.
    # /WR rises a pd after time 0, and falls a pd after CLK falls. CLKD is CTL's too: E = pd + R1.
    print(__doc__.split('\n\n')[0])

    head('1  The end of a write. /WR rises pd(CTL) after CLK; the address moves pd(CTL) + R1 + co(MAR) after CLK')
    gap = lambda skew, r1, c: skew + r1 + c                     # the address's move, after /WR has risen
    sheet, one, usual = gap(pd[0] - pd[1], R1[0], co[0]), gap(-SAME, R1[0], co[0]), gap(0, MID(R1), MID(co))
    row('RAM: address and IO after /WR (tWR)', RAM['twr'], sheet, one, usual)
    row('RAM: data from the ROM after /WR (tDH), in STC and STI', RAM['tdh'], sheet, one, usual)
    a_off = lambda skew, r1, c, p, off: skew + r1 + c + p + off  # A lets go: SEQ, then CTL, then the ALU's pins
    row('RAM: data from A after /WR (tDH)', RAM['tdh'], a_off(pd[0] - pd[1], R1[0], co[0], pd[0], G10['off'][0]),
        a_off(-SAME, R1[0], co[0], pd[0], G10['off'][0]), a_off(0, MID(R1), MID(co), MID(pd), MID(G10['off'])))
    rom_on = lambda skew, r1, c, p, on: skew + r1 + c + p + on   # the next talker, the ROM in FETCH, comes on
    row('UART: data after /WR. A lets go, or the ROM comes on', UART['d_hold'],
        rom_on(pd[0] - pd[1], R1[0], co[0], pd[0], ROM['on'][0]), rom_on(-SAME, R1[0], co[0], pd[0], ROM['on'][0]),
        rom_on(0, MID(R1), MID(co), MID(pd), 10))
    row('UART: address and IO after /WR (they stay all FETCH long)', UART['a_hold_wr'], PERIOD - 15, PERIOD - 15, PERIOD)

    head('2  The start of a write, and its length. /WR falls pd(CTL) after CLK falls')
    e = pd[1] + R1[1]                                           # the latest E
    high = PERIOD - LOW[1]                                      # the shortest time that the clock is high
    row('RAM: address before /WR falls (tAS)', RAM['tas'], high + pd[0] - (e + co[1]), None, PERIOD / 2 - MID(co))
    row('UART: address and IO before /WR falls', UART['a_setup'], high + pd[0] - (e + co[1]), None, PERIOD / 2 - MID(co))
    row('RAM: how long /WR is low (tWP)', RAM['twp'], LOW[0] - (pd[1] - pd[0]), LOW[0] - SAME, PERIOD / 2)
    row('UART: how long /WR is low', UART['wr_width'], LOW[0] - (pd[1] - pd[0]), LOW[0] - SAME, PERIOD / 2)
    a_on = e + co[1] + pd[1] + G10['on'][1]                     # A on the bus at the latest
    rom_data = e + co[1] + max(ROM['taa'], pd[1] + ROM['toe'])  # the ROM's byte at the latest
    row('RAM: data from A before /WR rises (tDW)', RAM['tdw'], PERIOD + pd[0] - a_on, None, PERIOD - 30)
    row('RAM: data from the ROM before /WR rises (tDW)', RAM['tdw'], PERIOD + pd[0] - rom_data, None, PERIOD - 55)
    row('UART: data from A before /WR rises', UART['d_setup'], PERIOD + pd[0] - a_on, None, PERIOD - 30)

    head('3  A read of the UART (LDA cell). The address and IO come co(MAR) after E, /RD co(SEQ) + pd(CTL) after E')
    row('UART: address and IO before /RD falls', UART['a_setup'], co[0] + pd[0] - co[1], None, MID(pd))
    row('UART: address and IO after /RD rises (they stay all FETCH long)', UART['a_hold_rd'], PERIOD - 23, PERIOD - 23, PERIOD)
    row('UART: how long /RD is low', UART['rd_width'], PERIOD - (pd[1] - pd[0]) - (co[1] - co[0]), PERIOD - SAME, PERIOD)
    row('UART: from one access to the next (never two steps in a row)', UART['gap'], PERIOD - 23, PERIOD - 23, PERIOD)

    print('\n4  Between two steps. All three "talk" lines are CTL\'s and change together: one lets go as the other takes hold.')
    print('   How long both can drive the bus (the old one\'s slowest let-go less the new one\'s fastest take-hold,')
    print(f'   and {SAME} ns for CTL), and how long nobody can (the other way round). ns')
    talkers = dict(ROM=(ROM['on'], ROM['off']), RAM=(RAM['on'], RAM['off']), UART=(UART['on'], UART['off']), A=(G10['on'], G10['off']))
    print(f'   {"old, then new":<16}{"both, at most":>14}{"nobody, at most":>17}')
    for old in talkers:
        for new in talkers:
            if old == new or {old, new} == {'RAM', 'UART'}:
                continue
            both = talkers[old][1][1] - talkers[new][0][0] + SAME
            nobody = talkers[new][0][1] - talkers[old][1][0] + SAME
            print(f'   {old + " then " + new:<16}{both:>14.0f}{nobody:>17.0f}')

    head('5  Hold. Every register takes its inputs on E, and asks that they stay 0 ns after it')
    row('a register in one GAL to a register in another (S0, S1, F, CY)', 0, co[0], None, MID(co))
    row('through CTL: a line to a register (PC_LD, A_LD, MARL_LD ...)', 0, co[0] + pd[0], None, MID(co) + MID(pd))
    row('the bus to a register, RAM talking (address moves, tOH)', 0, co[0] + RAM['toh'], None, MID(co) + 15)
    row('the bus to a register, ROM talking (PC counts, tOH)', 0, co[0] + ROM['toh'], None, MID(co) + 10)
    print('   So CLKD may reach one GAL up to 2 ns later than another: 30 cm of track. Any board does that.')

    print('\n6  Loads')
    import pins                             # the board's pads: who is on each wire
    PF = dict(U9=12, U10=8, U11=20)         # at most, from the sheets: the ROM, the RAM, the UART (its outputs)
    print('   wire     GAL pins   other chips        pF at most, with 15 for the header and the track')
    worst = 0
    for wire in [f'D{i}' for i in range(8)] + ['~{WR}', '~{RD}', 'CLKD', 'IO', 'A0']:
        on = pins.loads(wire)
        gals = sum(ref in pins.GALS for ref, _ in on)
        rest = [ref for ref, _ in on if ref in PF]
        total = 8 * gals + sum(PF[ref] for ref in rest) + 15
        if wire.startswith('D'):
            worst = max(worst, total)
        print(f'   {wire:<9}{gals:>5}      {" ".join(rest):<18}{total:>5}' + ('   and J4' if any(ref == 'J4' for ref, _ in on) else ''))
    print(f'   The ROM and the RAM are timed into 30 pF and the UART into 75. At some 0.05 ns for a pF more, the ROM and the')
    print(f'   RAM are up to {0.05 * (worst - 30):.0f} ns slower on a data line than their sheets say. The tightest path has 26 ns to spare.')
    clkd = 8 * sum(ref in pins.GALS for ref, _ in pins.loads('CLKD')) + 10
    print(f'   CLKD behind R1, 33 ohm: {33 * clkd / 1000:.1f} ns (RC). /WR does not pass R1: each 100 pF hung on it at J4 makes it some')
    print('   2.5 ns later, and the end of a write has 1 to 6 ns to spare (table 1).')
    print('\n   Current, mA at 5 V          usual   at most')
    parts = [('six ATF22V10C-15', 6 * 65, 6 * 115), ('two ATF22V10C-10', 2 * 85, 2 * 140), ('SST39SF040, reading', 15, 25),
             ('AS6C1008', 30, 60), ('TL16C550C', 5, 10), ('the oscillator', 20, 40), ('the LED and the pull-ups', 10, 15)]
    for name, typ, most in parts:
        print(f'   {name:<26}{typ:>6}{most:>10}')
    print(f'   {"all":<26}{sum(p[1] for p in parts):>6}{sum(p[2] for p in parts):>10}')


if __name__ == '__main__':
    main()
