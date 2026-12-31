#!/usr/bin/env python3
"""The eight GALs, from their fuses, on programs of random bytes, against a plain model.

    python3 tools/test_gals.py              20,000 instructions, and 300 power-ups (20 seconds)
    python3 tools/test_gals.py 200000 7     so many, from another seed

After every instruction these must be what the model says: PC, A, the carry, MAR, IO, all 64K of
RAM, and the number of steps. In every step exactly one block may talk. The model, model() below,
is the instruction set in plain Python, and knows nothing of steps or lines but how many steps an
instruction takes. All of RAM is RAM here: the UART is left out.

In three instructions of ten, /IRQ or the UART's INTR asks. That may change what an LMPD with F0 on does, and nothing else.
Half of the NXA and NXD are given a pointer to the last byte of a page, so that they have to carry.

And while /RST is low, no number that S0-S5 can spell may write.
"""
import collections
import random
import sys

import sim
import steps

F = ['LDA', 'AND', 'OR', 'XOR', 'ADD', 'ADC', 'SUB', 'SBB']
CODES = steps.by_code()


class Board(sim.Machine):
    def __init__(self):
        super().__init__('', bytes(16384))
        self.rom = bytearray(random.randrange(256) for _ in range(16384))
        self.settle()
        self.a_pins = sorted((int(w[1]), c, p) for c in ('ALUL', 'ALUH') for p, w in self.chips[c].wire.items()
                             if p in self.chips[c].registered and w[0] == 'D')
        assert [b for b, _, _ in self.a_pins] == list(range(8))

    def drive_bus(self):
        net = self.net
        byte = self.rom[self.number('PC', 14)] if not net['ROM_OE'] else self.ram[self.number('A', 16)] if not net['RD'] else None
        if byte is not None:
            for i in range(8):
                net[f'D{i}'] = bool(byte >> i & 1)

    def write(self, address, byte):
        self.ram[address] = byte

    def registers(self):
        a = sum(int(self.chips[c].reg[p]) << b for b, c, p in self.a_pins)
        return self.number('PC', 14), a, int(self.net['CY']), self.number('A', 16)


def model(rom, ram, pc, a, cy, mar, asks=False):
    """One instruction. Gives PC, A, the carry and MAR after it, and how many steps it takes. asks: /IRQ is low, or INTR is high."""
    def imm():
        nonlocal pc
        byte = rom[pc]
        pc = pc + 1 & 16383
        return byte

    def alu(f, d, itself=False):
        nonlocal cy
        if f == 0 and itself:                       # LDA A: shift right through the carry
            out, cy = a >> 1 | cy << 7, a & 1
            return out
        if f < 4:
            return [d, a & d, a | d, a ^ d][f]
        carry = cy if f & 1 else 0
        out = a + d + carry if f < 6 else a - d - carry
        cy = int(not 0 <= out <= 255)
        return out & 255

    def store(byte):
        nonlocal mar
        ram[mar] = byte
        mar = mar + 1 & 65535

    def take():
        nonlocal mar
        byte = ram[mar]
        mar = mar + 1 & 65535
        return byte

    code = imm()
    c, f = CODES[code]
    f = code & 7 if f is None else f
    what, count = c.written, c.steps
    jump = [1, cy or a == 0, a == 0, a != 0, cy, not cy, a >> 7, not a >> 7][f]
    if what[:2] == 'NX':                            # NXA and NXD: add 1 to the pointer in register i, and read what it points at. It has 8 codes, for 8 to 15
        mar = 0xFE08 | code & 7
        a = ram[mar] + 1 & 255                      # the low half
        store(a)
        crossed = not a
        if crossed:                                 # it was the last byte of a page: 1 for the high half too
            a = ram[mar] + 1 & 255
            ram[mar] = a
            mar = a << 8
        else:
            mar = ram[mar] << 8 | a
        byte = take()
        if what == 'NXD i' and not crossed:
            pc = (byte & 31) << 8 | byte            # NXD goes there, as LMPD does, and A is the low half
        else:
            a = byte                                # NXA, and an NXD that crossed: A = the byte
        return pc, a, cy, mar, int(count)
    if code >= 0x80:                                # a register: MAR is on it, and the rest is an M+ instruction
        mar = 0xFE00 | code & 15
        what = {'LDA r': 'op M+', 'XOR v': 'op M+', 'STA r': 'STA M+', 'STC v,#n': 'STI #n', 'LML i': 'LML M+', 'LML r,#p': 'LML M+,#p',
                'INC r': 'INC M+', 'ADDS r': 'opS M+', 'ADCS v': 'opS M+', 'POP i': 'POP cell', 'STA (i)': 'STA (cell)'}[what]
    elif 'cell' in what or what in ('CALL X', 'RET X'):
        mar = 0xFE00 | imm()
    kind = what.split()[0]
    if what == 'op A':
        a = alu(f, a, True)
    elif what == 'op #n':
        a = alu(f, imm())
    elif what == 'op M+':
        a = alu(f, take())
    elif what == 'op cell':
        a = alu(f, ram[mar])
    elif kind == 'INC':
        a = ram[mar] + 1 & 255
        store(a)
    elif kind in ('DEC', 'POP'):
        a = ram[mar] = ram[mar] - 1 & 255
        mar = mar & 0xFF00 | a
        if kind == 'POP':
            a = ram[mar]
    elif kind == 'opS':
        a = alu(f, ram[mar])
        store(a)
    elif what == 'Jcc label':
        page, low = imm(), imm()
        pc = (page & 63) << 8 | low if jump else pc
    elif what == 'Jcc label (short)':
        page = pc >> 8                              # the page that its second byte is in
        low = imm()
        pc = page << 8 | low if jump else pc
    elif kind in ('DISP', 'LMPD'):
        if kind == 'LMPD':                          # LMP, and then DISP
            mar = ram[mar] << 8 | a
        if not (asks and f & 1 and kind == 'LMPD'): # (if somebody asks, one with F0 on does nothing. MAR does not count either)
            byte = take()
            pc = (byte & 31) << 8 | byte if jump else pc
    elif kind == 'LMPA':                            # LMP, and then LDA M+
        mar = ram[mar] << 8 | a
        a = take()
    elif kind == 'LML':
        source = what[4:].split(',')[0]
        mar = mar & 0xFF00 | (a if source == 'A' else imm() if source == '#n' else ram[mar])
        if what.endswith('#p'):
            mar = imm() << 8 | mar & 255
    elif kind == 'LMH':
        mar = (a if what[4:] == 'A' else imm() if what[4:] == '#n' else ram[mar]) << 8 | mar & 255
    elif kind == 'LMP':
        mar = ram[mar] << 8 | a
    elif what == 'STA M+':
        store(a)
    elif what == 'STA cell':
        ram[mar] = a
    elif what == 'STA (cell)':
        mar = mar & 0xFF00 | ram[mar]
        ram[mar] = a
    elif what in ('STI #n', 'STC cell,#n'):
        store(imm())
    elif what == 'STC cell,#a,#b':
        store(imm())
        store(imm())
    elif kind == 'block':
        count = 1
        while True:
            byte = imm()
            store(byte)
            count += 1
            if not byte:
                break
    elif kind == 'INM':
        take()
    elif kind == 'RET':
        page, low = take(), take()
        pc = (page & 63) << 8 | low
    elif kind == 'CALL':
        store(imm())
        store(imm())
        page, low = imm(), imm()
        pc = (page & 63) << 8 | low
    else:
        assert what == 'LDM cell', what
    return pc, a, cy, mar, int(count)


def quiet_in_reset():
    """While /RST is low nothing may write, whatever number S0-S5 spell: reset clears them one after another."""
    ctl, writes = sim.Chip('CTL'), set()
    for bits in range(1 << 9):
        names = [f'S{i}' for i in range(6)] + ['CLK', 'T', 'RST']
        net = {n: bool(bits >> i & 1) for i, n in enumerate(names)}
        ctl.settle(net, {})
        if not net['WR']:
            if not net['RST']:
                sys.exit(f'WRONG: /WR is on in reset, with step {bits & 63}')
            writes.add(bits & 63)
    return len(writes & {s.number for s in steps.table().values()})


def one_bit():
    """/IRQ and INTR change when they like. So wherever SEQ looks at them, it may only be to choose between two steps that differ in one
    bit. Every step number, with random bytes on the bus and random F: gives the steps in which they make a difference."""
    seq, looks = sim.Chip('SEQ'), set()
    pin = {w: p for p, w in seq.wire.items()}
    for number in range(64):
        for _ in range(400):
            reg = {p: random.random() < 0.5 for p in range(14, 24)}
            reg.update({pin[f'S{i}']: bool(number >> i & 1) for i in range(6)})
            net = {n: random.random() < 0.5 for n in [f'D{i}' for i in range(8)] + ['CLKD']} | {'RST': True}
            after = [seq.clock(dict(net, INTR=a, IRQ=b), reg) for a in (False, True) for b in (False, True)]
            differ = {p for p in after[0] if len({x[p] for x in after}) > 1}
            if len(differ) > 1:
                sys.exit(f'WRONG: after step {number} INTR or /IRQ changes {len(differ)} registers')
            if differ:
                looks.add(number)
    return [s.name for s in steps.table().values() if s.number in looks] + sorted(looks - {s.number for s in steps.table().values()})


def main(count=20000, seed=1):
    steps.check()
    print(f'{quiet_in_reset()} steps write, and none of them while /RST is low')
    random.seed(seed)
    looks = one_bit()
    if looks != [steps.KNOCK]:
        sys.exit(f'WRONG: SEQ looks at /IRQ and INTR in {looks}')
    print(f'SEQ looks at /IRQ and INTR in {steps.KNOCK} only, and they change one bit')
    for _ in range(300):
        Board()
    board, seen = Board(), collections.Counter()
    ram, used = list(board.ram), [i for i, c in enumerate(CODES) if c]
    others = [i for i in used if i < 128]
    walks = [i for i in used if CODES[i][0].written[:2] == 'NX']
    stayed = crossed = 0
    for n in range(count):
        before = board.registers()
        code = random.choice(random.choice((used, others, walks) if n % 4 == 0 else (used, others)))
        board.rom[before[0]] = code
        if random.random() < 0.3:                   # bytes where things happen: ends of pages, 0, the UART's addresses
            board.rom[before[0] + random.randrange(1, 4) & 16383] = random.choice((0, 1, 255, 254, 0xEF, 0xF0, 0xF7))
        if code in walks and random.random() < 0.5:
            ram[0xFE08 | code & 7] = board.ram[0xFE08 | code & 7] = 255
        crossed += code in walks and ram[0xFE08 | code & 7] == 255
        irq, intr = random.choice(((False, False), (False, True), (True, True))) if random.random() < 0.3 else (True, False)
        board.net['IRQ'], board.net['INTR'] = irq, intr         # the pins' levels: /IRQ asks when it is low, INTR when it is high
        asks = not irq or intr
        stayed += asks and CODES[code][0].step == 'lmpd_marh' and (code & 7 if CODES[code][1] is None else CODES[code][1]) & 1
        want, took = model(board.rom, ram, *before, asks), 0
        while True:
            board.step()
            board.settle()
            took += 1
            if board.where()[0] == 'FETCH':
                break
            if took > (want[4] if want[4] > 6 else 6):
                sys.exit(f'WRONG: instruction {n}, ${code:02X} {CODES[code][0].written}, does not end')
        got = board.registers() + (took,)
        if got != want or ram != board.ram or board.net['IO'] != (0xFEF0 <= want[3] <= 0xFEFF):
            sys.exit(f'WRONG: instruction {n}, ${code:02X} {CODES[code][0].written}\n  PC A CY MAR {before}\n  got  {got}, steps last\n  want {want}\n'
                     f'  RAM {"the same" if ram == board.ram else "differs"}, IO {board.net["IO"]}')
        seen[code] += 1
    print(f'{count:,} instructions, {board.steps:,} steps, 300 power-ups: all right. {len(seen)} of {len(used)} codes, each {min(seen.values())} times or more')
    print(f'{stayed} times an LMPD with F0 on met a line that asked, and stayed. {crossed} times NXA or NXD went over the end of a page')


if __name__ == '__main__':
    main(*[int(a) for a in sys.argv[1:]])
