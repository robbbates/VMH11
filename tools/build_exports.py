#!/usr/bin/env python3
"""What somebody needs who builds a VMH11 and has no KiCad:

    python3 tools/build_exports.py

  kicad/NAME/vmh11-NAME-schematic.pdf   each board's schematic, one sheet      (KiCad's own kicad-cli draws it)
  kicad/NAME/vmh11-NAME.net             its netlist, in KiCad's form           (the same)
  kicad/NAME/bom.csv                    its parts, for a spreadsheet or a shop
  docs/netlist.md                       the computer's netlist to read, and to wire a breadboard from

NAME is computer, slots, display or keypad. The parts and the netlist come from tools/kicad_design.py and kicad_boards.py, as the schematics do. Run it after a change there or in gal/."""
import collections
import csv
import os
import re
import subprocess

import kicad_boards
import kicad_design as design

KICAD = os.path.join(design.ROOT, 'kicad')
WHAT = {'U1': 'PCL: the program counter, low half', 'U2': 'PCH: its high half, and the jumps', 'U3': 'SEQ: the sequencer', 'U4': 'CTL: the control lines',
        'U5': 'ALUL: A and the sums, low half', 'U6': 'ALUH: high half', 'U7': 'MARL: the RAM address, low half', 'U8': 'MARH: high half', 'U9': 'The ROM: flash, 512K',
        'U10': 'The RAM', 'U11': 'The UART', 'U12': 'The reset chip', 'U13': 'The MMU, an option', 'X1': 'The clock'}
# ---- the parts, as one orders them: the references, the part, and what to know. Sockets and jumpers are parts too
PARTS = [
    ('U1-U4, U7, U8', 6, 'ATF22V10C-15PU', 'GAL 22V10, 15 ns, DIP-24', 'Faster is fine'),
    ('U5, U6', 2, 'ATF22V10C-10PU', 'GAL 22V10, 10 ns, DIP-24', 'Or 7 ns. Not 15: the longest path goes through these'),
    ('U9', 1, 'SST39SF040-55-4I-NHE', 'Flash, 512K x 8, 55 ns, PLCC-32', 'For a breadboard: SST39SF040-70-4C-PHE, DIP-32, the same pin numbers'),
    ('U10', 1, 'AS6C1008-55PCN', 'RAM, 128K x 8, 55 ns, DIP-32 (600 mil)', 'Half of it is used. With the MMU, AS6C4008-55PCN (512K) fits too'),
    ('U11', 1, 'TL16C550CFN', 'UART, PLCC-44', 'For a breadboard: TL16C550CN, DIP-40, other pin numbers. Not a PC16550D'),
    ('U12', 1, 'DS1813-5+', 'Reset, 5 V, TO-92', ''),
    ('X1', 1, 'MXO45-3C-7M3728', 'Oscillator, 7.3728 MHz, 5 V', 'Or MXO45HS-3C-7M3728, the half-size can'),
    ('Q1', 1, '2N7000', 'Transistor, TO-92', ''),
    ('C1-C12', 12, '', 'Capacitor, 100 nF, ceramic, 2.5 mm', 'One at each chip and at the oscillator'),
    ('C13, C14', 2, '', 'The same', 'Only with the MMU'),
    ('C15', 1, '', 'Capacitor, 100 uF, 16 V', ''),
    ('R1, R6, R9', 3, '', 'Resistor, 33 ohm, 1/4 W', 'In the clock lines'),
    ('R2', 1, '', 'Resistor, 1k, 1/4 W', 'For the LED'),
    ('R7, R8', 2, '', 'Resistor, 10k, 1/4 W', ''),
    ('RN1, RN2', 2, '4609X-101-103LF', 'Resistor network, 8 x 10k, 9-pin SIP, bussed', ''),
    ('RN3', 1, '4610X-102-222LF', 'Resistor network, 5 x 2.2k, 10-pin SIP, isolated', 'Each resistor by itself: not the bussed kind'),
    ('F1', 1, 'MF-RHT200', 'Resettable fuse, 2 A', ''),
    ('D1', 1, 'P6KE6.8A', 'Transient suppressor, 6.8 V', ''),
    ('D2', 1, '', 'LED, 3 mm', ''),
    ('SW1', 1, '', 'Push button, 6 mm', 'RESET'),
    ('SW2-SW6', 5, 'G12AP', 'Toggle, on-on, NKK', 'Or A12AP. Any small on-on toggle on three wires will do'),
    ('SW7', 1, '', 'DIP switch, 5 positions', 'Instead of the five toggles. Fit one or the other'),
    ('U13', 1, 'ATF1504AS-10JU44', 'CPLD, PLCC-44', 'The MMU, an option. Programmed with gal/cpld/mmu.jed'),
    ('J6', 1, '', 'Pin header, 2 x 5, 2.54 mm', 'To program the MMU'),
    ('J1', 1, '', 'Barrel jack, 2.1 mm', '5 V, regulated, centre positive'),
    ('J2, J3', 2, '', 'Pin header, 1 x 6, 2.54 mm', 'Serial cable, SD card module'),
    ('J4', 1, '', 'Pin header, 2 x 12, 2.54 mm', 'Expansion, by cable. May be left out'),
    ('J5', 1, '', 'Pin header, 2 x 12, 2.54 mm, straight, plastic 2.54 mm high', 'Lies over the edge, to join the next board. May be left out'),
    ('TP1', 1, '', 'A hole for a wire', 'RTS from the side of a USB serial module. May be left out'),
    ('JP1, JP3', 2, '', 'Pin header, 1 x 2, 2.54 mm', 'Both stay open'),
    ('JP2', 1, '', 'Pin header, 2 x 2, 2.54 mm', 'With two jumpers on it'),
    ('JP4', 1, '', 'Pin header, 2 x 3, 2.54 mm', 'With three jumpers on it, or with the MMU none'),
    ('', 8, '', 'Socket, DIP-24, 300 mil', 'For the GALs'),
    ('', 1, '', 'Socket, DIP-32, 600 mil', 'For the RAM'),
    ('', 1, '', 'Socket, PLCC-32, through-hole', 'For the flash'),
    ('', 1, '', 'Socket, PLCC-44, through-hole', 'For the UART. A second one for the MMU'),
    ('', 1, '', 'Socket, 14-pin oscillator', ''),
    ('off the board', 1, 'TTL-232R-5V', 'USB serial cable, 5 V', 'FTDI, with its CTS and RTS wires. Fits J2'),
    ('off the board', 1, '', 'Micro SD card module, 5 V, with its own regulator', 'Fits J3. May be left out'),
    ('off the board', 1, '', 'SD card, 4 GB or more', 'SDHC. An older one of 2 GB or less does not work'),
    ('off the board', 1, '', 'Supply, 5 V, 1.5 A or more', 'Regulated, 2.1 mm plug, centre positive'),
]
# ---- and the other three boards
SOCKET = ('', 1, '', 'Socket, PLCC-44, through-hole', 'For the CPLD')
OTHERS = {
    'slots': [
        ('U1', 1, 'ATF1504AS-10JU44', 'CPLD, PLCC-44', 'Which slot, and the timer. Programmed with gal/cpld/slots.jed'),
        ('U2, U3', 2, 'SN74AHCT245N', 'Bus buffer, DIP-20', 'AHCT, for its speed. Or eight jumpers for each on JP1 and JP2'),
        ('C1-C4', 4, '', 'Capacitor, 100 nF, ceramic, 2.5 mm', ''),
        ('C5', 1, '', 'Capacitor, 100 uF, 16 V', ''),
        ('R1, R2', 2, '', 'Resistor, 10k, 1/4 W', ''),
        ('RN1', 1, '4609X-101-103LF', 'Resistor network, 8 x 10k, 9-pin SIP, bussed', ''),
        ('J1, J7', 2, '', 'Pin header, 2 x 12, 2.54 mm, straight, plastic 2.54 mm high', 'One at each edge where another board goes on'),
        ('J2-J6', 5, '', 'Header or socket, 2 x 12, 2.54 mm', 'The slots: what your cards want'),
        ('JP1, JP2', 2, '', 'Pin header, 2 x 8, 2.54 mm', 'Only without U2 and U3'),
        ('JP3, JP4, J9', 3, '', 'Pin header, 1 x 2, 2.54 mm', ''),
        ('J8', 1, '', 'Pin header, 2 x 5, 2.54 mm', 'To program U1'),
        SOCKET, ('', 2, '', 'Socket, DIP-20, 300 mil', '')],
    'display': [
        ('U1', 1, 'ATF22V10C-15PU', 'GAL 22V10, 15 ns, DIP-24', 'Programmed with gal/panel/PANEL.jed'),
        ('U2', 1, 'TM1638', 'LED driver and key scanner, SOP-28', 'The one part that is not through-hole'),
        ('U3, U4', 2, '3641AS', 'Four digits, 0.36 inch, common cathode, 12 pins', 'Or KW4-361ASA'),
        ('D1-D16', 16, '', 'LED, 3 mm', ''),
        ('C1-C3', 3, '', 'Capacitor, 100 nF, ceramic, 2.5 mm', ''),
        ('C4', 1, '', 'Capacitor, 100 uF, 16 V', ''),
        ('R1-R3', 3, '', 'Resistor, 2.2k, 1/4 W', ''),
        ('J1, J2', 2, '', 'Pin header, 2 x 12, 2.54 mm', 'One of them: J1 lies over the edge, and J2 is for a cable'),
        ('J3, J4', 2, '', 'Pin header, 2 x 8, 2.54 mm', 'One of them, for the keypad: J3 lies over the edge, and J4 is for a cable'),
        ('', 1, '', 'Socket, DIP-24, 300 mil', '')],
    'keypad': [
        ('SW1-SW25', 25, '', 'Key switch, Cherry MX or the like, 5 pins', 'And a cap for each: a uniform profile'),
        ('D1-D24', 24, '1N4148', 'Diode', ''),
        ('J1, J2', 2, '', 'Pin header, 2 x 8, 2.54 mm', 'One of them: J1 lies over the edge, and J2 is for a cable')],
}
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
    return ['U', 'X', 'Q', 'RN', 'R', 'C', 'F', 'D', 'SW', 'JP', 'J', 'TP', 'H'].index(m[1]), int(m[2])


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


def bom(name, parts):
    """A board's list of parts. It has to have every part of the design, and no other."""
    board = kicad_boards.BOARDS[name]
    here = [r for text, *_ in parts if not text.startswith('off') for r in refs(text)]
    on_board = set(board.CHIPS) | set(board.SMALL)
    assert set(here) == on_board and len(here) == len(on_board), (name, set(here) ^ on_board, 'the list of parts and the design differ')
    for text, count, *_ in parts:
        assert not refs(text) or text.startswith('off') or len(refs(text)) == count, text
    with open(os.path.join(KICAD, name, 'bom.csv'), 'w', newline='') as f:
        w = csv.writer(f, lineterminator='\n')
        w.writerow(['Reference', 'Quantity', 'Part number', 'What it is', 'Note'])
        w.writerows(parts)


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
    group = collections.OrderedDict([('Power', []), ('The data bus', []), ('The program counter, to the ROM', []), ('The RAM address', []), ('The clock and reset', []), ('ROM bank switches', []),
                                     ('Control, between the chips', []), ('The UART, the serial cable and the SD card', []), ('To program the MMU', [])])
    for net, pins in nets.items():
        n = slash(net)
        if net in ('+5V', 'GND', 'VIN', 'LED_A'): g = 'Power'
        elif re.fullmatch(r'D\d', n): g = 'The data bus'
        elif re.fullmatch(r'PC\d+', n): g = 'The program counter, to the ROM'
        elif re.fullmatch(r'R?A\d+', n): g = 'The RAM address'
        elif n in ('CLK', 'CLKD', 'CLKD_OUT', 'CLKD_EXT', 'UCLK', '/RST', 'RESET'): g = 'The clock and reset'
        elif n.startswith(('BANK', 'SWITCH')): g = 'ROM bank switches'
        elif n in ('TCK', 'TMS', 'TDI', 'TDO'): g = 'To program the MMU'
        elif any(r in ('J2', 'J3', 'RN1') for r, _ in pins) or n in ('/UART_CS2', 'BAUD', '/CTS', '/RTS'): g = 'The UART, the serial cable and the SD card'
        else: g = 'Control, between the chips'
        group[g].append((n, sorted(pins, key=lambda p: (order(p[0]), int(p[1])))))
    natural = lambda n: [int(x) if x.isdigit() else x for x in re.split(r'(\d+)', n[0].lstrip('/'))]
    out = ['# The netlist', '', '<!-- tools/build_exports.py makes this page -->', '',
           f'Every connection of the machine: {len(nets)} wires, and the pins that each one joins. For wiring a breadboard, or for following a line with a probe. [`wiring.md`](wiring.md) has the same by chip, and says why. '
           'KiCad\'s own form of it is [`vmh11-computer.net`](../kicad/computer/vmh11-computer.net), and the drawing is [`vmh11-computer-schematic.pdf`](../kicad/computer/vmh11-computer-schematic.pdf).', '',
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


def drawn(name):
    folder = os.path.join(KICAD, name)
    sheet = os.path.join(folder, f'vmh11-{name}.kicad_sch')
    subprocess.run(['kicad-cli', 'sch', 'export', 'pdf', '-o', os.path.join(folder, f'vmh11-{name}-schematic.pdf'), sheet], check=True, capture_output=True)
    net = os.path.join(folder, f'vmh11-{name}.net')
    subprocess.run(['kicad-cli', 'sch', 'export', 'netlist', '-o', net, sheet], check=True, capture_output=True)
    text = open(net).read()                             # without the day and this computer's folders: the same file from the same schematic
    text = re.sub(rf'\(source "[^"]*/kicad/{name}/', '(source "', text)
    text = re.sub(rf'\(uri "[^"]*/kicad/{name}/', '(uri "', text)
    text = re.sub(r'\n +\(date "\w{3} \w{3} [^"]*"\)', '', text, count=1)
    open(net, 'w').write(text)


if __name__ == '__main__':
    for name, parts in {'computer': PARTS, **OTHERS}.items():
        bom(name, parts)
        drawn(name)
    print(netlist(), 'wires in the computer')
