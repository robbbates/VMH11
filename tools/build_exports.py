#!/usr/bin/env python3
"""What somebody needs who builds a VMH11 and has no KiCad:

    python3 tools/build_exports.py

  kicad/vmh11-schematic.pdf   the schematic, one A2 sheet           (KiCad's own kicad-cli draws it)
  kicad/vmh11.net             the netlist, in KiCad's form          (the same)
  kicad/bom.csv               the parts, for a spreadsheet or a shop
  docs/netlist.md             the netlist to read, and to wire a breadboard from

The last two come from tools/kicad_design.py, as the schematic does. Run it after a change there or in gal/."""
import collections
import csv
import os
import re
import subprocess

import kicad_design as design

KICAD = os.path.join(design.ROOT, 'kicad')
WHAT = {'U1': 'PCL: the program counter, low half', 'U2': 'PCH: its high half, and the jumps', 'U3': 'SEQ: the sequencer', 'U4': 'CTL: the control lines',
        'U5': 'ALUL: A and the sums, low half', 'U6': 'ALUH: high half', 'U7': 'MARL: the RAM address, low half', 'U8': 'MARH: high half', 'U9': 'The ROM: flash, 512K',
        'U10': 'The RAM', 'U11': 'The UART', 'U12': 'The reset chip', 'X1': 'The clock'}
# ---- the parts, as one orders them: the references, the part, and what to know. Sockets and jumpers are parts too
PARTS = [
    ('U1-U4, U7, U8', 6, 'ATF22V10C-15PU', 'GAL 22V10, 15 ns, DIP-24', 'Faster is fine'),
    ('U5, U6', 2, 'ATF22V10C-10PU', 'GAL 22V10, 10 ns, DIP-24', 'Or 7 ns. Not 15: the longest path goes through these'),
    ('U9', 1, 'SST39SF040-55-4I-NHE', 'Flash, 512K x 8, 55 ns, PLCC-32', 'For a breadboard: SST39SF040-70-4C-PHE, DIP-32, the same pin numbers'),
    ('U10', 1, 'AS6C1008-55PCN', 'RAM, 128K x 8, 55 ns, DIP-32 (600 mil)', 'Half of it is used'),
    ('U11', 1, 'TL16C550CFN', 'UART, PLCC-44', 'For a breadboard: TL16C550CN, DIP-40, other pin numbers. Not a PC16550D'),
    ('U12', 1, 'DS1813-5+', 'Reset, 5 V, TO-92', ''),
    ('X1', 1, 'MXO45-3C-7M3728', 'Oscillator, 7.3728 MHz, 5 V', 'Or MXO45HS-3C-7M3728, the half-size can'),
    ('Q1', 1, '2N7000', 'Transistor, TO-92', ''),
    ('C1-C12', 12, '', 'Capacitor, 100 nF, ceramic, 2.5 mm', 'One at each chip and at the oscillator'),
    ('C15', 1, '', 'Capacitor, 100 uF, 16 V', ''),
    ('R1, R6, R9', 3, '', 'Resistor, 33 ohm, 1/4 W', 'In the clock lines'),
    ('R2', 1, '', 'Resistor, 1k, 1/4 W', 'For the LED'),
    ('R5, R7, R8', 3, '', 'Resistor, 10k, 1/4 W', ''),
    ('RN1, RN2', 2, '', 'Resistor network, 5 x 10k, 6-pin SIP, bussed', ''),
    ('F1', 1, 'MF-RHT200', 'Resettable fuse, 2 A', ''),
    ('D1', 1, 'P6KE6.8A', 'Transient suppressor, 6.8 V', ''),
    ('D2', 1, '', 'LED, 3 mm', ''),
    ('SW1', 1, '', 'Push button, 6 mm', 'RESET'),
    ('SW2-SW6', 5, 'G12AP', 'Toggle, on-on, NKK', 'Or A12AP. Any small on-on toggle on three wires will do'),
    ('J1', 1, '', 'Barrel jack, 2.1 mm', '5 V, regulated, centre positive'),
    ('J2, J3', 2, '', 'Pin header, 1 x 6, 2.54 mm', 'Serial cable, SD card module'),
    ('J4', 1, '', 'Pin header, 2 x 12, 2.54 mm', 'Expansion. May be left out'),
    ('JP1, JP3', 2, '', 'Pin header, 1 x 2, 2.54 mm', 'Both stay open'),
    ('JP2', 1, '', 'Pin header, 2 x 2, 2.54 mm', 'With two jumpers on it'),
    ('', 8, '', 'Socket, DIP-24, 300 mil', 'For the GALs'),
    ('', 1, '', 'Socket, DIP-32, 600 mil', 'For the RAM'),
    ('', 1, '', 'Socket, PLCC-32, through-hole', 'For the flash'),
    ('', 1, '', 'Socket, PLCC-44, through-hole', 'For the UART'),
    ('', 1, '', 'Socket, 14-pin oscillator', ''),
    ('off the board', 1, 'TTL-232R-5V', 'USB serial cable, 5 V', 'FTDI, with its CTS and RTS wires. Fits J2'),
    ('off the board', 1, '', 'Micro SD card module, 5 V, with its own regulator', 'Fits J3. May be left out'),
    ('off the board', 1, '', 'SD card, 4 GB or more', 'SDHC. An older one of 2 GB or less does not work'),
    ('off the board', 1, '', 'Supply, 5 V, 1.5 A or more', 'Regulated, 2.1 mm plug, centre positive'),
]
# ---- a 16550 in a DIP-40: the pin of each signal, from its data sheet. The board has the PLCC-44
DIP40 = {f'D{i}': i + 1 for i in range(8)}
DIP40.update({'RCLK': 9, 'SIN': 10, 'SOUT': 11, 'CS0': 12, 'CS1': 13, 'CS2': 14, 'BAUDOUT': 15, 'XIN': 16, 'XOUT': 17, 'WR1': 18, 'WR2': 19, 'VSS': 20, 'GND': 20, 'RD1': 21, 'RD2': 22,
              'DDIS': 23, 'TXRDY': 24, 'ADS': 25, 'A2': 26, 'A1': 27, 'A0': 28, 'RXRDY': 29, 'INTRPT': 30, 'INTR': 30, 'OUT2': 31, 'RTS': 32, 'DTR': 33, 'OUT1': 34, 'MR': 35, 'CTS': 36,
              'DSR': 37, 'DCD': 38, 'RI': 39, 'VCC': 40})


def slash(name):
    """~{RD} as /RD"""
    return re.sub(r'~\{(\w+)\}', r'/\1', name)


def order(ref):
    m = re.match(r'([A-Z]+)(\d+)', ref)
    return ['U', 'X', 'Q', 'RN', 'R', 'C', 'F', 'D', 'SW', 'JP', 'J', 'H'].index(m[1]), int(m[2])


def refs(text):
    """'U1-U4, U7' as U1 U2 U3 U4 U7"""
    out = []
    for part in filter(None, text.split(', ')):
        a, _, b = part.partition('-')
        if b:
            m, n = re.match(r'([A-Z]+)(\d+)', a), int(re.sub(r'\D', '', b))
            out += [f'{m[1]}{i}' for i in range(int(m[2]), n + 1)]
        else:
            out.append(a)
    return out


def bom():
    here = [r for text, *_ in PARTS if not text.startswith('off') for r in refs(text)]
    on_board = set(design.CHIPS) | set(design.SMALL)
    assert set(here) == on_board and len(here) == len(on_board), (set(here) ^ on_board, 'the list of parts and tools/kicad_design.py differ')
    for text, count, *_ in PARTS:
        assert not refs(text) or text.startswith('off') or len(refs(text)) == count, text
    with open(os.path.join(KICAD, 'bom.csv'), 'w', newline='') as f:
        w = csv.writer(f, lineterminator='\n')
        w.writerow(['Reference', 'Quantity', 'Part number', 'What it is', 'Note'])
        w.writerows(PARTS)


def pin(ref, number):
    """A pin in words: U3 14 F0. For the UART, the DIP-40's number too"""
    if ref not in design.CHIPS:
        return f'{ref} {number}'
    label = design.CHIPS[ref][3][int(number)][0]
    if ref == 'U11':
        plain = re.sub(r'[~{}/]', '', label)
        assert plain in DIP40, label
        return f'U11 {number} [{DIP40[plain]}] {slash(label)}'
    return f'{ref} {number} {slash(label)}'


def netlist():
    nets = design.check()
    group = collections.OrderedDict([('Power', []), ('The data bus', []), ('The program counter, to the ROM', []), ('The RAM address', []), ('The clock and reset', []), ('ROM bank toggles', []),
                                     ('Control, between the chips', []), ('The UART, the serial cable and the SD card', [])])
    for net, pins in nets.items():
        n = slash(net)
        if net in ('+5V', 'GND', 'VIN', 'LED_A'): g = 'Power'
        elif re.fullmatch(r'D\d', n): g = 'The data bus'
        elif re.fullmatch(r'PC\d+', n): g = 'The program counter, to the ROM'
        elif re.fullmatch(r'A\d+', n): g = 'The RAM address'
        elif n in ('CLK', 'CLKD', 'CLKD_OUT', 'CLKD_EXT', 'UCLK', '/RST', 'RESET'): g = 'The clock and reset'
        elif n.startswith('BANK'): g = 'ROM bank toggles'
        elif any(r in ('J2', 'J3', 'RN1') for r, _ in pins) or n in ('/UART_CS2', 'BAUD', '/CTS', '/RTS'): g = 'The UART, the serial cable and the SD card'
        else: g = 'Control, between the chips'
        group[g].append((n, sorted(pins, key=lambda p: (order(p[0]), int(p[1])))))
    natural = lambda n: [int(x) if x.isdigit() else x for x in re.split(r'(\d+)', n[0].lstrip('/'))]
    out = ['# The netlist', '', '<!-- tools/build_exports.py makes this page -->', '',
           f'Every connection of the machine: {len(nets)} wires, and the pins that each one joins. For wiring a breadboard, or for following a line with a probe. [`wiring.md`](wiring.md) has the same by chip, and says why. '
           'KiCad\'s own form of it is [`vmh11.net`](../kicad/vmh11.net), and the drawing is [`vmh11-schematic.pdf`](../kicad/vmh11-schematic.pdf).', '',
           '- **`U3 14 F0`** is pin 14 of chip U3, whose data sheet or `.pld` file calls it F0. A `/` in front of a name means that it is active when low.',
           '- **`U11 16 [14] /CS2`:** the UART has two numbers. 16 is its pin in the PLCC-44 that the board has, and **[14] in the DIP-40** that goes on a breadboard. Those are from the data sheet, and no DIP-40 has been tried: compare them with yours.',
           '- The flash has the same pin numbers in a PLCC-32 and in a DIP-32.',
           '- A pin that is in none of the lists stays open.', '',
           '| Chip | |', '|---|---|'] + [f'| {r} | {t} |' for r, t in WHAT.items()] + ['']
    for g, wires in group.items():
        out += [f'## {g}', '', '| Wire | Joins |', '|---|---|']
        out += [f'| `{n}` | {" · ".join(pin(*p) for p in pins)} |' for n, pins in sorted(wires, key=natural)] + ['']
    open(os.path.join(design.ROOT, 'docs', 'netlist.md'), 'w').write('\n'.join(out))
    return len(nets)


def drawn():
    sheet = os.path.join(KICAD, 'vmh11.kicad_sch')
    subprocess.run(['kicad-cli', 'sch', 'export', 'pdf', '-o', os.path.join(KICAD, 'vmh11-schematic.pdf'), sheet], check=True, capture_output=True)
    net = os.path.join(KICAD, 'vmh11.net')
    subprocess.run(['kicad-cli', 'sch', 'export', 'netlist', '-o', net, sheet], check=True, capture_output=True)
    text = open(net).read()                             # without the day and this computer's folders: the same file from the same schematic
    text = re.sub(r'\(source "[^"]*/kicad/', '(source "', text)
    text = re.sub(r'\(uri "[^"]*/kicad/', '(uri "', text)
    text = re.sub(r'\n +\(date "\w{3} \w{3} [^"]*"\)', '', text, count=1)
    open(net, 'w').write(text)


if __name__ == '__main__':
    bom()
    print(netlist(), 'wires')
    drawn()
