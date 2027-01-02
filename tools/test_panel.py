#!/usr/bin/env python3
"""The panel: its GAL from the fuses, and banks/shared/panel.asm, against a TM1638 that is strict.

    python3 tools/test_panel.py         under a minute

The whole machine is run from the fuses of its eight GALs (tools/sim.py), with the panel's GAL on the
expansion header, from its own fuses, and a TM1638 behind that. The TM1638 here is written from its data sheet. It
stops the test if a pulse is too short, if a bit changes as the clock rises, or if a bit is
looked at before the wire has settled. No delays inside the GALs are counted.
"""
import random
import sys

import asm
import places
import sim

STEP_NS = 1e9 / 7_372_800
PLACES = 16

# A ROM that does as RAM says, over and over: light [$0210] at the place [$0211], and put the key at $0212. $0213 counts the rounds.
ROM = """
        CALL PNINIT
        LDA PNON
        LML #$14,#2
        STA M+
LOOP:   LML #$11,#2
        LDA M+
        STA PNP
        LML #$10,#2
        LDA M+
        CALL PNPUT
        CALL PNKEY
        LML #$12,#2
        STA M+
        LML #$13,#2
        LDA M+
        ADD #1
        LML #$13,#2
        STA M+
        JMP LOOP
PNB     = $00
PNN     = $01
PNC     = $02
PNK     = $03
PNP     = $08
PNON    = $10
PNSH    = $20
PNA0    = $C0-PNSH
        RETURNS $30,$3F
"""


class TM1638:
    """What the chip does with its three wires. now is in nanoseconds."""

    def __init__(self):
        self.lit = [random.randrange(256) for _ in range(PLACES)]   # it wakes up with junk in it
        self.on = self.fixed = self.reading = self.lights = False
        self.keys = set()                       # the numbers of those that are down, 0 to 23
        self.stb = self.clk = self.dio = True
        self.pulls = False                      # it pulls the data wire low
        self.fell = self.rose = self.let_go = self.chosen = self.settled = -1e9
        self.bits, self.place, self.out, self.asked = [], None, [], -1e9

    def need(self, what, ns, least):
        if ns < least:
            raise SystemExit(f'TM1638: {what} is {ns:.0f} ns, and {least} is the least')

    def wires(self, stb, clk, dio, now):
        if clk != self.clk and not self.stb and not stb:
            if clk:
                self.need('the clock low', now - self.fell, 400)
                if dio != self.dio:
                    raise SystemExit('TM1638: the data changed as the clock rose')
            else:
                self.need('the clock high', now - self.rose, 400)
        if stb != self.stb:
            if stb:
                self.need('from the last clock to the select going high', now - self.rose, 1000)
                self.end()
            else:
                self.need('the select high', now - self.let_go, 1000)
                if clk != self.clk or not clk:
                    raise SystemExit('TM1638: the clock is not high and still as the select goes low')
                self.bits, self.place, self.reading = [], None, False
        elif not stb and clk and not self.clk and not self.reading:
            self.bits.append(dio)
            if len(self.bits) == 8:
                self.byte(sum(b << i for i, b in enumerate(self.bits)), now)
                self.bits = []
        elif not stb and not clk and self.clk and self.reading:
            self.need('from the command to the first key', now - self.asked, 2000)
            if not self.out:
                raise SystemExit('TM1638: more than four bytes of keys were asked for')
            self.pulls = not self.out.pop(0)
            self.settled = now + 400            # 300 to let go of the wire, and 100 for the resistor to pull it up
        if clk != self.clk:
            self.fell, self.rose = (self.fell, now) if clk else (now, self.rose)
        if stb and not self.stb:
            self.let_go = now
        self.stb, self.clk, self.dio = stb, clk, dio

    def end(self):
        if self.bits:
            raise SystemExit(f'TM1638: the select went high after {len(self.bits)} bits of a byte')
        self.pulls = False

    def byte(self, b, now):
        if self.place is not None:              # a byte for the lights
            if not self.lights:
                raise SystemExit('TM1638: a byte for the lights, and the last order was to send the keys')
            self.lit[self.place] = b
            self.place = None if self.fixed else (self.place + 1) % PLACES
        elif b >> 6 == 1:
            self.fixed, self.reading, self.lights = bool(b & 4), bool(b & 2), not b & 2
            self.asked = now
            self.out = [bool((8 * i + bit) in {8 * (k // 6) + (k % 6) + (k % 6 > 2) for k in self.keys}) for i in range(4) for bit in range(8)]
        elif b >> 6 == 3:
            self.place = b & 15
        elif b >> 6 == 2:
            self.on = bool(b & 8)
        else:
            raise SystemExit(f'TM1638: ${b:02X} is no command')


class Machine(sim.Machine):
    def __init__(self, rom, panel=True):
        self.panel = sim.Chip('panel/PANEL') if panel else None
        self.tm = TM1638()
        self.left = 0
        super().__init__('', rom)
        self.settle()

    def settle(self):
        net = self.net
        net['RESET'] = not net['RST']
        if self.panel:
            if self.panel.reset(net, self.panel.reg):
                self.panel.reg = dict.fromkeys(self.panel.reg, False)
            net['PDIO'] = not self.tm.pulls     # the resistor, and whoever pulls
        super().settle()

    def drive_bus(self):
        net = self.net
        super().drive_bus()
        if not net['RD'] and net['IO'] and not net['A3']:
            for i in range(8):                  # nobody drives the bus: it keeps what was on it last
                net[f'D{i}'] = bool(self.left >> i & 1)
        if self.panel:
            net['PDIO'] = not self.tm.pulls
            self.panel.settle(net, self.panel.reg)

    def clock_all(self):
        net, new = self.net, None
        self.left = self.number('D', 8)
        now = self.steps * STEP_NS
        if self.panel:
            if not net['RD'] and net['IO'] and self.number('A', 5) == 0x10 and now < self.tm.settled:
                raise SystemExit('the data wire was read before it had settled')
            if not net['WR']:                   # /WR ends with this edge
                new = self.panel.clock(net, self.panel.reg)
        super().clock_all()
        if new:
            self.panel.reg.update(new)
            self.settle()
            self.tm.wires(net['PSTB'], net['PCLK'], net['PDIO'], now)
            self.settle()


def main():
    source = ROM + open(places.rom('panel.asm')).read()
    a = asm.Assembler(source, folder=places.folder('panel'))
    rom = bytes(a.rom)
    random.seed(11)
    m = Machine(rom)
    if not (m.net['PSTB'] and m.net['PCLK'] and m.net['PDIO']):
        raise SystemExit('a reset does not leave the three wires idle')
    m.ram[0x210:0x212] = [0, 0x20]

    def round_():
        """Let the ROM go round twice, so that one whole round has seen what RAM says now. The steps of the second."""
        took = 0
        for _ in range(2):
            was, start = m.ram[0x213], m.steps
            while m.ram[0x213] == was:
                m.step()
                if m.steps > start + 60_000:
                    raise SystemExit('the ROM has stopped')
            took = m.steps - start
        return took

    round_()
    assert m.ram[0x214] == 0x80, 'the panel was not seen'
    assert m.tm.on and m.tm.lit == [0] * PLACES, f'after PNINIT: {m.tm.lit}'
    print('PNINIT: the panel is there, and everything is out')

    want = [0] * PLACES
    for place in random.sample(range(PLACES), PLACES):
        for byte in (random.randrange(1, 256), random.choice((0, 0x3F, 0xFF))):
            m.ram[0x210:0x212] = [byte, 0x20 + place]
            want[place] = byte
            round_()
            assert m.tm.lit == want, f'place {place}: {m.tm.lit}, and it should be {want}'
    print('PNPUT: every place, two bytes each')

    for key in range(24):
        m.tm.keys = {key}
        round_()
        assert m.ram[0x212] == key, f'key {key} came as {m.ram[0x212]}'
        m.tm.keys = set()
        round_()
        assert m.ram[0x212] == 0xFF, f'no key came as {m.ram[0x212]}'
    for _ in range(12):
        m.tm.keys = set(random.sample(range(24), 2))
        round_()
        assert m.ram[0x212] == min(m.tm.keys), f'keys {m.tm.keys} came as {m.ram[0x212]}'
    assert m.tm.lit == want and m.tm.on, 'reading the keys changed the lights'
    print('PNKEY: all 24 keys, none, and two at once')

    none = Machine(rom, panel=False)
    none.ram[0x210:0x212] = [0x3F, 0x20]
    while none.ram[0x213] not in (1, 2) or none.ram[0x214]:
        none.step()
        assert none.steps < 60_000, 'with no panel, the ROM does not get on'
    was = none.ram[0x213]
    while none.ram[0x213] == was:
        none.step()
    assert none.ram[0x212] == 0xFF
    print('with no panel: it is seen, and nothing waits')

    a = asm.Assembler('        LDA #8\n        STA $FF\n' + source, folder=places.folder('panel'))
    other = Machine(bytes(a.rom))
    was = list(other.tm.lit)
    while other.ram[0x213] not in (1, 2) or other.ram[0x214]:
        other.step()
        assert other.steps < 60_000, 'with a slot chosen, the ROM does not get on'
    assert other.tm.lit == was and other.net['PSTB'] and other.net['PCLK'] and other.net['PDIO'], 'the panel listens to what is meant for a slot'
    print('with a slot chosen: the panel keeps quiet')
    return a


if __name__ == '__main__':
    main()
