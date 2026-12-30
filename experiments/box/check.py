#!/usr/bin/env python3
"""The three trial GALs of notes/box-plan.md, run from their fuses.

    python3 experiments/box/check.py
"""
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'tools'))
import sim                                              # noqa: E402

PINS = ['A0', 'A1', 'A2', 'A3', 'A4']


class Part:
    """One chip and what is on its wires."""

    def __init__(self, name):
        self.chip = sim.Chip(f'../experiments/box/{name}')
        self.net = dict.fromkeys(PINS + [f'D{i}' for i in range(8)] + ['IO', 'SEL', 'RESET', 'Q12'], False)
        self.net.update(WR=True, RD=True, CWR=True, CRD=True, PDIO=True, IRQ=True)
        self.look()

    def look(self, **wires):
        self.net.update(wires)
        self.chip.settle(self.net, self.chip.reg)
        return self.net

    def clock(self, **wires):
        """The wires stand so as the clock rises."""
        self.look(**wires)
        self.chip.reg.update(self.chip.clock(self.net, self.chip.reg))
        self.look()


def bits(name, n, value):
    return {f'{name}{i}': bool(value >> i & 1) for i in range(n)}


def panel():
    p = Part('PANEL')
    p.chip.reg = dict.fromkeys(p.chip.reg, False)       # after a reset
    wires = lambda: tuple(p.net[w] for w in ('PDIO', 'PCLK', 'PSTB'))
    chosen = lambda: [n for n in (1, 2, 3) if p.net[f'SEL{n}']]

    def write(address, byte):
        """WR is the clock: the chip takes the byte as it rises."""
        p.look(**bits('A', 5, address), IO=address >> 4 == 0xFEF, **bits('D', 8, byte), WR=False, PDIO=True)
        strobe = p.net['CWR']
        assert strobe != (0xFEF0 <= address <= 0xFEF7), f'CWR at ${address:04X}'
        p.clock(PDIO=True)
        p.look(WR=True, PDIO=True)
    p.look(PDIO=True)
    assert wires() == (True, True, True) and not chosen()
    slot, three = 0, 7
    for _ in range(20000):
        address = random.choice((0xFEF0, 0xFEFF, 0xFEF0 + random.randrange(16), random.randrange(0x10000)))
        byte = random.randrange(256)
        write(address, byte)
        if address == 0xFEFF:
            slot = byte & 3
        if address == 0xFEF0 and slot == 0:
            three = byte & 7
        assert chosen() == ([slot] if slot else []), (hex(address), byte, slot, chosen())
        assert wires() == tuple(bool(three >> i & 1) for i in range(3)), (hex(address), byte, slot)
        p.look(D7=False, PDIO=True)
        p.look(**bits('A', 5, 0xFEF0), IO=True, RD=False, PDIO=True)
        assert not p.net['CRD'] and p.net['D7'] == (slot == 0 and bool(three & 1)), 'a read of $FEF0'
        p.look(RD=True, IO=False)
    print('PANEL: 20,000 writes. The panel hears $FEF0 only while no card is chosen, and $FEFF chooses')


def sound():
    p = Part('SOUND')
    byte = we = None
    for _ in range(5000):
        d, sel, cwr, a0, half = random.randrange(256), random.random() < .5, random.random() < .5, random.random() < .5, p.net.get('HALF')
        p.clock(**bits('D', 8, d), SEL=sel, CWR=cwr, A0=a0)
        if sel and not cwr:
            byte, we = (byte, bool(d & 1)) if a0 else (d, we)
        assert byte is None or byte == sum(p.net[f'Q{i}'] << i for i in range(8))
        assert we is None or we == p.net['WE']
        assert half is None or half != p.net['HALF']
    print('SOUND: 5,000 clocks. It keeps the byte and /WE, and halves the clock')


def timer():
    p = Part('TIMER')
    p.chip.reg = dict.fromkeys(p.chip.reg, False)
    count, ticks, idle = 0, [], dict(SEL=False, CWR=True, CRD=True)
    asked = next(k for k in p.chip.reg if k in (21, '21', 'D7'))              # the tick's register is behind pin 21

    def pulse():
        """One round of the 74HC4040's last output, made short: 12 clocks and not 4,096."""
        nonlocal count
        for i in range(12):
            before = p.chip.reg[asked]
            p.clock(**idle, Q12=i < 6)
            if p.chip.reg[asked] and not before:
                ticks.append(count)
        count += 1
    p.clock(SEL=True, CWR=False, A0=True, D0=True, CRD=True, Q12=False)         # on
    for _ in range(300):
        pulse()
        if p.chip.reg[asked]:
            p.look(IRQ=True)
            assert not p.net['IRQ'], 'it does not ask'
            p.look(SEL=True, CRD=False, D7=False)
            assert p.net['D7'], 'a read does not show the tick'
            p.look(**idle)
            p.clock(SEL=True, CWR=False, A0=False)                              # heard
            p.look(**idle, IRQ=True)
            assert not p.chip.reg[asked] and p.net['IRQ']
    assert len(ticks) == 10 and {b - a for a, b in zip(ticks, ticks[1:])} == {30}, ticks
    print('TIMER: a tick at every 30th round, it asks, is read, and is quiet again when it was heard')


if __name__ == '__main__':
    random.seed(11)
    panel()
    sound()
    timer()
