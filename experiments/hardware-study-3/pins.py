#!/usr/bin/env python3
"""The board's pads against the fuses and the datasheets, pin by pin.

    python3 experiments/hardware-study-3/pins.py

tools/check_kicad.py holds KiCad's files against tools/kicad_design.py, and that file takes the GALs' pins from
the .pld files. So it would not see a pin that the design itself has wrong. This asks from the other side:

  the board   kicad/vmh11.kicad_pcb: each pad's net, read here as text. This is what gets routed
  the GALs    gal/*.jed, through tools/fuses.py: which wire the fuses expect on each pin
  the rest    the tables below, typed in from the datasheets' own pin drawings, with what each pin has to be on

It prints every pad that is on another net than it should be, every pin with nothing on it, and the loads on
each wire that more than two chips share.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import fuses

GALS = dict(U1='PCL', U2='PCH', U3='SEQ', U4='CTL', U5='ALUL', U6='ALUH', U7='MARL', U8='MARH')
D = [f'D{i}' for i in range(8)]


def table(text):
    """'1 A18 BANK4' is pin 1, called A18 by its maker, and it has to be on BANK4. '-' = nothing on it."""
    return {n: (name, net) for n, name, net in (item.split() for item in text.split(','))}


# SST39SF040, 32-pin PLCC (Microchip DS25022, figure 2). /CE is tied on: /OE alone lets the ROM talk
FLASH = table('''1 A18 BANK4, 2 A16 BANK2, 3 A15 BANK1, 4 A12 PC12, 5 A7 PC7, 6 A6 PC6, 7 A5 PC5, 8 A4 PC4, 9 A3 PC3, 10 A2 PC2,
    11 A1 PC1, 12 A0 PC0, 13 DQ0 D0, 14 DQ1 D1, 15 DQ2 D2, 16 VSS GND, 17 DQ3 D3, 18 DQ4 D4, 19 DQ5 D5, 20 DQ6 D6, 21 DQ7 D7,
    22 CE# GND, 23 A10 PC10, 24 OE# ~{ROM_OE}, 25 A11 PC11, 26 A9 PC9, 27 A8 PC8, 28 A13 PC13, 29 A14 BANK0, 30 A17 BANK3,
    31 WE# +5V, 32 VDD +5V''')
# AS6C1008, 32-pin DIP (Alliance, pin configuration). CE# is IO: high turns the RAM off
SRAM = table('''1 NC GND, 2 A16 GND, 3 A14 A14, 4 A12 A12, 5 A7 A7, 6 A6 A6, 7 A5 A5, 8 A4 A4, 9 A3 A3, 10 A2 A2, 11 A1 A1,
    12 A0 A0, 13 DQ0 D0, 14 DQ1 D1, 15 DQ2 D2, 16 VSS GND, 17 DQ3 D3, 18 DQ4 D4, 19 DQ5 D5, 20 DQ6 D6, 21 DQ7 D7, 22 CE# IO,
    23 A10 A10, 24 OE# ~{RD}, 25 A11 A11, 26 A9 A9, 27 A8 A8, 28 A13 A13, 29 WE# ~{WR}, 30 CE2 +5V, 31 A15 A15, 32 VCC +5V''')
# TL16C550C, 44-pin PLCC, "FN" (TI SLLS177, the FN package's drawing)
UART = table('''1 NC -, 2 D0 D0, 3 D1 D1, 4 D2 D2, 5 D3 D3, 6 D4 D4, 7 D5 D5, 8 D6 D6, 9 D7 D7, 10 RCLK BAUD, 11 SIN ?, 12 NC -,
    13 SOUT ?, 14 CS0 IO, 15 CS1 A3, 16 CS2# ?, 17 BAUDOUT# BAUD, 18 XIN UCLK, 19 XOUT -, 20 WR1# ~{WR}, 21 WR2 GND, 22 VSS GND,
    23 NC -, 24 RD1# ~{RD}, 25 RD2 GND, 26 DDIS -, 27 TXRDY# -, 28 ADS# GND, 29 A2 A2, 30 A1 A1, 31 A0 A0, 32 RXRDY# -,
    33 INTRPT -, 34 NC -, 35 OUT2# ?, 36 RTS# ?, 37 DTR# ?, 38 OUT1# ?, 39 MR RESET, 40 CTS# ?, 41 DSR# ?, 42 DCD# ?, 43 RI# ?,
    44 VCC +5V''')
RESET = table('1 RST# ~{RST}, 2 VCC +5V, 3 GND GND')            # DS1813, TO-92
CAN = table('1 NC -, 7 GND GND, 8 OUT CLK, 14 VCC +5V')        # a full-size oscillator can in a 14-pin socket
FET = table('1 source GND, 2 gate ~{RST}, 3 drain RESET')      # 2N7000, TO-92: /RST low lets R5 pull RESET high
OTHERS = dict(U9=('the ROM', FLASH), U10=('the RAM', SRAM), U11=('the UART', UART), U12=('the reset chip', RESET),
              X1=('the oscillator', CAN), Q1=('the transistor that turns /RST over', FET))


def board():
    """{reference: {pad: net}} from the board file."""
    text = open(os.path.join(ROOT, 'kicad', 'vmh11.kicad_pcb')).read()
    out = {}
    for part in text.split('\n  (footprint ')[1:]:
        ref = re.search(r'\(fp_text reference "([^"]+)"|\(property "Reference" "([^"]+)"', part)
        ref = ref.group(1) or ref.group(2)
        pads = out.setdefault(ref, {})
        for m in re.finditer(r'\(pad "([^"]*)" (\w+)(.*?)(?=\n    \(pad |\n  \)|\Z)', part, re.S):
            net = re.search(r'\(net \d+ "([^"]*)"\)', m.group(3))
            if m.group(1):
                pads[m.group(1)] = net.group(1).lstrip('/') if net else None    # KiCad writes a label as /D0
    return out


def loads(net):
    """The pads on one wire, chips first: [(reference, pad)]."""
    on = [(ref, pin) for ref, p in board().items() for pin, n in p.items() if n == net]
    return sorted(on, key=lambda m: (not m[0].startswith('U'), len(m[0]), m))


def same(wire, net):
    """The fuses say RD and the board ~{RD}: the lines that are low when on."""
    return net is not None and wire in (net, net.replace('~{', '').replace('}', ''))


def main():
    pads = board()
    every = {name: fuses.Fuses(name) for name in GALS.values()}

    def reads(wire):
        """Does any GAL have this wire on a pin that it only listens on?"""
        return any(w == wire and pin not in {o[0] for o in f.outputs} for f in every.values() for pin, w in f.wire.items())
    wrong = 0
    print('The GALs: each pin that the fuses use, against the pad')
    for ref, name in GALS.items():
        f = every[name]
        used = dict(f.wire)
        driven = {o[0] for o in f.outputs}
        notes, inner = [], []
        for pin in range(1, 25):
            net = pads[ref].get(str(pin))
            want = 'GND' if pin == 12 else '+5V' if pin == 24 else used.get(pin)
            if want in (None, 'NC'):
                if net:
                    wrong += 1
                notes.append(f'pin {pin} is not used, and on the board it is on {net or "nothing"}')
            elif net is None and pin in driven and not reads(want):
                inner.append(f'{want} ({pin})')
            elif pin == 21 and name == 'CTL':     # CLKD leaves through R1, 33 ohm
                if (net, pads['R1']) != ('CLKD_OUT', {'1': 'CLKD_OUT', '2': 'CLKD'}):
                    wrong += 1
                    notes.append(f'PIN 21 SHOULD REACH CLKD THROUGH R1, AND IS ON {net}')
            elif not same(want, net):
                wrong += 1
                notes.append(f'PIN {pin}: THE FUSES SAY {want}, THE BOARD SAYS {net}')
        if inner:
            notes.append('outputs that only the chip itself reads (a carry on its way up), so no wire: ' + ', '.join(inner))
        print(f'  {ref} {name:<5}' + ''.join('\n      ' + n for n in notes))
    print('\nThe other chips: each pin, against its datasheet')
    for ref, (what, pins) in OTHERS.items():
        notes = []
        for pin, (name, want) in pins.items():
            net = pads[ref].get(pin)
            if want == '?':
                notes.append(f'{name:<9} pin {pin:>2} is on {net}')
            elif want == '-':
                if net:
                    wrong += 1
                    notes.append(f'{name} PIN {pin} SHOULD HAVE NOTHING ON IT, AND IS ON {net}')
            elif net != want:
                wrong += 1
                notes.append(f'{name} PIN {pin}: SHOULD BE ON {want}, THE BOARD SAYS {net}')
        assert set(pads[ref]) == set(pins), (ref, sorted(set(pads[ref]) ^ set(pins)))
        free = [f'{name} ({pin})' for pin, (name, want) in pins.items() if want == '-']
        print(f'  {ref} {what}: {len(pins)} pins' + (f'. Nothing on: {", ".join(free)}' if free else '') + ''.join('\n      ' + n for n in notes))
    print('\nEvery wire that chips share: who is on it')
    nets = {}
    for ref, p in pads.items():
        for pin, net in p.items():
            if net:
                nets.setdefault(net, []).append((ref, pin))
    chips = set(GALS) | set(OTHERS)
    def key(n):
        m = re.match(r'(\D*)(\d*)(.*)', n)
        return m.group(1), int(m.group(2) or 0), m.group(3)
    for net in sorted(nets, key=key):
        if net in ('GND', '+5V'):
            continue
        on = sorted(nets[net], key=lambda m: (not m[0].startswith('U'), len(m[0]), m))
        if sum(m[0] in chips for m in on) >= 1:
            print(f'  {net:<10} {" ".join(f"{r}.{p}" for r, p in on)}')
    print(f'\nPower: GND has {len(nets["GND"])} pads and +5V has {len(nets["+5V"])}')
    for c in sorted((r for r in pads if re.match(r'C\d+$', r)), key=lambda r: int(r[1:])):
        print(f'  {c}: {sorted(set(pads[c].values()), key=str)}', end='')
    print(f'\n\n{wrong} pads are on the wrong net' if wrong else '\n\nNo pad is on a wrong net.')


if __name__ == '__main__':
    main()
