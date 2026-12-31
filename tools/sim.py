#!/usr/bin/env python3
"""The board, from the fuses of its eight 22V10s, wired together as docs/wiring.md says.

This is a part for other programs: tools/test_gals.py runs every instruction on it, and
tools/compare.py holds the fast model against it.

Nothing here knows what an instruction means. Each chip is worked out from its .jed file
alone, so this tests the equations, the pin numbers and the wiring together. It checks what
the logic does, not how long it takes: there are no delays here. tools/timing.py counts those.
"""
import os
import random
import re
import sys

import gal
import places
import steps

HERE = os.path.dirname(os.path.abspath(__file__))
CHIPS = ['SEQ', 'PCL', 'PCH', 'MARL', 'MARH', 'ALUL', 'ALUH', 'CTL']

STEP = {s.number: name for name, s in steps.table().items()}      # a step's number -> its name

# Pins whose name differs from the wire they are connected to.
WIRES = {
    'ALUL': {'Q0': 'D0', 'Q1': 'D1', 'Q2': 'D2', 'Q3': 'D3'},
    'ALUH': {'Q4': 'D4', 'Q5': 'D5', 'Q6': 'D6', 'Q7': 'D7'},
}


def read_jedec(path):
    fuses = [0] * 5892
    for address, bits in re.findall(r'\*L(\d+) ([01]+)', open(path).read()):
        for i, bit in enumerate(bits):
            fuses[int(address) + i] = int(bit)
    return fuses


class Chip:
    """A 22V10, turned from fuses into two Python functions: settle and clock."""

    def __init__(self, name):
        base = os.path.join(HERE, '..', 'gal', name)
        fuses = read_jedec(base + '.jed')
        _, pins, _ = gal.parse(open(base + '.pld').read())
        wire = {}
        for i, (pin_name, _) in enumerate(pins):
            wire[i + 1] = WIRES.get(name, {}).get(pin_name, pin_name)
        self.wire = wire
        self.reg = {pin: random.randint(0, 1) for pin in range(14, 24)}

        s0 = {pin: fuses[5808 + 2 * (23 - pin)] for pin in range(14, 24)}
        s1 = {pin: fuses[5809 + 2 * (23 - pin)] for pin in range(14, 24)}
        self.registered = {pin for pin in range(14, 24) if s1[pin] == 0 and any(fuses[gal.FIRST_ROW[pin] * 44:][:44])}
        signal = {}                             # column -> what it carries
        for pin, column in gal.COLUMN.items():
            if pin >= 14 and s1[pin] == 0:
                signal[column] = f'(not reg[{pin}])'        # a register feeds back its complement
            else:
                signal[column] = f'net[{wire[pin]!r}]'

        def term(row):
            f = fuses[row * 44:row * 44 + 44]
            if not any(f):
                return None                     # every fuse connected: never true
            parts = [signal[c - c % 2] if c % 2 == 0 else f'(not {signal[c - 1]})' for c in range(44) if f[c] == 0]
            return ' and '.join(parts) or 'True'

        settle, clock, enables = [], [], {}
        for pin in range(14, 24):
            first = gal.FIRST_ROW[pin]
            terms = [t for t in (term(r) for r in range(first + 1, first + 1 + gal.TERMS[pin])) if t]
            total = ' or '.join(f'({t})' for t in terms) or 'False'
            enable = term(first)
            if enable is None:
                continue                        # never drives its pin: an input or not used
            if s1[pin]:
                line = f'net[{wire[pin]!r}] = {"" if s0[pin] else "not "}({total})'
                settle.append(line if enable == 'True' else f'if {enable}: {line}')
            else:
                clock.append((pin, total))
                enables[pin] = enable
                level = f'reg[{pin}]' if s0[pin] else f'(not reg[{pin}])'
                line = f'net[{wire[pin]!r}] = {level}'
                settle.insert(0, line if enable == 'True' else f'if {enable}: {line}')
        code = 'def settle(net, reg):\n ' + '\n '.join(settle or ['pass'])
        code += '\ndef clock(net, reg):\n return {' + ', '.join(f'{p}: bool({t})' for p, t in clock) + '}'
        reset = term(0)
        code += f'\ndef reset(net, reg):\n return bool({reset or "False"})'
        space = {}
        exec(code, space)
        self.settle, self.clock, self.reset = space['settle'], space['clock'], space['reset']


class Machine:
    def __init__(self, typed, rom):
        """rom is the name of an image in banks/, or the bytes themselves."""
        if isinstance(rom, str):
            rom = open(places.rom(rom + '.bin'), 'rb').read()
        self.rom = bytes(rom).ljust(16384, b'\xff')
        self.ram = [random.randrange(256) for _ in range(65536)]        # RAM wakes up full of junk
        self.typed = [ord(c) for c in typed]
        self.screen, self.speed_mode, self.steps, self.waiting = '', False, 0, 0
        self.lcr = 0                            # the UART's line control register: 0 after a reset
        self.chips = {name: Chip(name) for name in CHIPS}
        names = 'CLK CLKD RST INTR IRQ CARRY H5X IO T CY C1 C2 C3 C4 C5 C6 C7 ZL PCC P0 P1 P2 P3 P4 P5 PC_LD MARL_LD MARH_LD MAR_CNT A_LD F0 F1 F2'
        self.net = {n: False for n in names.split()}
        for prefix, count in (('D', 8), ('A', 16), ('PC', 14), ('S', 6)):
            self.net.update({f'{prefix}{i}': False for i in range(count)})
        self.net.update({n: True for n in ('ROM_OE', 'RD', 'WR', 'A_OE', 'NC', 'IRQ')})     # (IRQ is the pin /IRQ: high, nobody asks. INTR is low)
        self.power_on()

    def power_on(self):
        """Reset, let go at a random moment. That may be just as the clock rises, so each
        register may or may not catch that edge. It must not matter: see RESET and WAKE in gal/steps.txt."""
        self.settle()
        self.apply_reset()                      # /RST is low
        self.settle()
        for _ in range(random.randrange(4)):    # the clock runs on meanwhile
            assert self.where()[::2] == ('RESET', 'silent')
            self.clock_all()
            self.apply_reset()
            self.settle()
        assert self.where()[::2] == ('RESET', 'silent')
        self.net['RST'] = True                  # /RST ends
        self.settle()
        before = {name: dict(self.chips[name].reg) for name in ('SEQ', 'PCL', 'PCH')}
        self.clock_all()
        for name, old in before.items():        # some registers missed that edge
            self.chips[name].reg.update({pin: old[pin] for pin in old if random.random() < 0.5})
        self.settle()
        for _ in range(2):                      # the ROM says nothing until FETCH
            if self.where()[0] != 'FETCH':
                assert self.where()[0] in ('RESET', 'WAKE') and self.where()[2] == 'silent' and self.net['WR'], self.where()
                self.clock_all()
                self.settle()
        assert self.where() == ('FETCH', 0, 'talking'), self.where()

    def where(self):
        """The step, PC, and what the ROM is doing."""
        return STEP.get(self.number('S', 6)), self.number('PC', 14), 'silent' if self.net['ROM_OE'] else 'talking'

    def clock_all(self):
        """The rising edge: every register at once."""
        new = {name: chip.clock(self.net, chip.reg) for name, chip in self.chips.items()}
        for name, chip in self.chips.items():
            chip.reg.update(new[name])

    def apply_reset(self):
        for chip in self.chips.values():
            if chip.reset(self.net, chip.reg):
                chip.reg = dict.fromkeys(chip.reg, False)

    def number(self, prefix, count):
        net = self.net
        return sum(net[f'{prefix}{i}'] << i for i in range(count))

    def settle(self):
        """Let every signal ripple through until nothing changes."""
        net = self.net
        for _ in range(30):
            before = dict(net)
            for chip in self.chips.values():
                chip.settle(net, chip.reg)
            self.drive_bus()
            if net == before:
                return
        raise SystemExit('the signals never settled')

    def drive_bus(self):
        """ROM, RAM and the UART. (A drives the bus from inside the ALU chips.)"""
        net = self.net
        if not net['ROM_OE']:
            byte = self.rom[self.number('PC', 14)]
        elif not net['RD']:
            address = self.number('A', 16)
            byte = self.uart_read(address & 7) if net['IO'] and address & 8 else 0xFF if net['IO'] else self.ram[address]
        else:
            return
        for i in range(8):
            net[f'D{i}'] = bool(byte >> i & 1)

    def uart_read(self, register):
        if register == 5:
            return 0x20 | bool(self.typed)
        if register == 3:
            return self.lcr                     # it reads back what was stored
        return self.typed[0] if register == 0 and self.typed else 0

    def step(self):
        net = self.net
        net['CLK'] = True                       # first half of the cycle
        self.settle()
        if not net['CLKD']:
            raise SystemExit('CLKD, the clock CTL passes on, does not follow CLK')
        talking = [n for n in ('ROM_OE', 'RD', 'A_OE') if not net[n]]
        if len(talking) != 1:
            raise SystemExit(f'step {self.steps}: {talking or "nobody"} on the bus')
        if not net['WR']:
            raise SystemExit('/WR is on in the first half of the cycle')
        net['CLK'] = False                      # second half: /WR may turn on
        self.settle()
        if net['CLKD']:
            raise SystemExit('CLKD, the clock CTL passes on, does not follow CLK')
        address, byte = self.number('A', 16), self.number('D', 8)
        if not net['WR']:
            self.write(address, byte)
        if not net['RD'] and net['IO'] and address & 8:
            if address & 7 == 0 and self.typed:
                self.typed.pop(0)
            if address & 7 == 5 and not self.typed:
                self.waiting += 1               # it is asking for a key that will not come
        self.clock_all()
        self.steps += 1

    def write(self, address, byte):
        if not self.net['IO']:
            self.ram[address] = byte
        elif not address & 8:
            pass                                # $FEF0 to $FEF7: the header, with nothing on it
        elif address & 7 == 3:
            self.lcr, self.speed_mode = byte, bool(byte & 0x80)
        elif address & 7 == 0 and not self.speed_mode:
            self.screen += chr(byte)
            self.waiting = 0

    def run(self, limit=2_000_000):
        # Printing also reads the UART's status, but only once before each character.
        while self.waiting < 5 and self.steps < limit:
            self.step()
        return self.screen


def pin_of(chip, wire):
    return next(p for p, w in chip.wire.items() if w == wire and p in chip.registered)
