"""What is on the board: every part, and which net each of its pins is on.

The GALs' pins are read from gal/*.pld, so the schematic can't disagree with the chips.
tools/build_kicad.py draws this. Net names in ~{...} are active when low.
"""
import os
import re

import gal

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')

# Pins whose name in the .pld file differs from the wire they are on.
WIRES = {
    'CTL': {'CLKD': 'CLKD_OUT'},                    # its own CLKD is one side of R1, and everybody else's the other
    'ALUL': {f'Q{i}': f'D{i}' for i in range(4)},   # A's outputs are on the data bus
    'ALUH': {f'Q{i}': f'D{i}' for i in range(4, 8)},
}
INSIDE = {'P0', 'P1', 'P2', 'P3', 'C1', 'C2', 'C3', 'C5', 'C6', 'C7'}     # used only inside a chip

GAL_REFS = {'PCL': 'U1', 'PCH': 'U2', 'SEQ': 'U3', 'CTL': 'U4', 'ALUL': 'U5', 'ALUH': 'U6', 'MARL': 'U7', 'MARH': 'U8'}


def bar(name, low):
    return '~{' + name + '}' if low else name


def gal_part(name):
    """{pin number: (pin name, net or None, kind)} for one GAL."""
    _, pins, equations = gal.parse(open(os.path.join(ROOT, 'gal', name + '.pld')).read())
    outputs = {e[1] for e in equations}
    pinout = {}
    for i, (label, low) in enumerate(pins):
        wire = WIRES.get(name, {}).get(label, label)
        kind = 'output' if label in outputs else 'input'
        if re.fullmatch(r'Q\d', label):
            kind = 'tri_state'
        if label == 'GND' or label == 'VCC':
            wire, kind = {'GND': 'GND', 'VCC': '+5V'}[label], 'power_in'
        net = None if label == 'NC' or label in INSIDE else bar(wire, low)
        pinout[i + 1] = (bar(label, low) if label != 'NC' else 'NC', net, 'no_connect' if label == 'NC' else kind)
    return pinout


def pins(text):
    """'1 A16 GND in, 2 ...' to {1: ('A16', 'GND', 'input')}.  A net of - means not connected."""
    kinds = {'in': 'input', 'out': 'output', 'io': 'bidirectional', 'z': 'tri_state', 'p': 'power_in', 'x': 'passive', 'nc': 'no_connect'}
    table = {}
    for item in text.split(','):
        number, label, net, kind = item.split()
        table[int(number)] = (label, None if net == '-' else net, kinds[kind])
    return table


# In a PLCC-32 this flash has the pin numbers that it has in a DIP. The three smaller address bits of
# the SST39SF010A and 020A are on the same pins, and pin 30 or 1 or both do nothing there: they fit too.
FLASH = pins('''1 A18 BANK4 in, 2 A16 BANK2 in, 3 A15 BANK1 in, 4 A12 PC12 in, 5 A7 PC7 in, 6 A6 PC6 in, 7 A5 PC5 in, 8 A4 PC4 in,
 9 A3 PC3 in, 10 A2 PC2 in, 11 A1 PC1 in, 12 A0 PC0 in, 13 DQ0 D0 z, 14 DQ1 D1 z, 15 DQ2 D2 z, 16 GND GND p, 17 DQ3 D3 z,
 18 DQ4 D4 z, 19 DQ5 D5 z, 20 DQ6 D6 z, 21 DQ7 D7 z, 22 ~{CE} GND in, 23 A10 PC10 in, 24 ~{OE} ~{ROM_OE} in, 25 A11 PC11 in,
 26 A9 PC9 in, 27 A8 PC8 in, 28 A13 PC13 in, 29 A14 BANK0 in, 30 A17 BANK3 in, 31 ~{WE} +5V in, 32 VCC +5V p''')

SRAM = pins('''1 NC/A18 RESET x, 2 A16 GND in, 3 A14 A14 in, 4 A12 A12 in, 5 A7 A7 in, 6 A6 A6 in, 7 A5 A5 in, 8 A4 A4 in, 9 A3 A3 in,
 10 A2 A2 in, 11 A1 A1 in, 12 A0 A0 in, 13 DQ0 D0 io, 14 DQ1 D1 io, 15 DQ2 D2 io, 16 GND GND p, 17 DQ3 D3 io, 18 DQ4 D4 io,
 19 DQ5 D5 io, 20 DQ6 D6 io, 21 DQ7 D7 io, 22 ~{CE} IO in, 23 A10 A10 in, 24 ~{OE} ~{RD} in, 25 A11 A11 in, 26 A9 A9 in,
 27 A8 A8 in, 28 A13 A13 in, 29 ~{WE} ~{WR} in, 30 CE2 +5V in, 31 A15 A15 in, 32 VCC +5V p''')

# The FN package, a PLCC-44: the numbers are from the pin table of TI's datasheet, SLLS177I. They are not the DIP's.
# It answers where IO and A3 are on: $FEF8 to $FEFF. ~{CS2} is held low by R8, unless JP3 joins it to A4.
UART = pins('''1 NC - nc, 2 D0 D0 io, 3 D1 D1 io, 4 D2 D2 io, 5 D3 D3 io, 6 D4 D4 io, 7 D5 D5 io, 8 D6 D6 io, 9 D7 D7 io, 10 RCLK BAUD in,
 11 SIN SIN in, 12 NC - nc, 13 SOUT SOUT out, 14 CS0 IO in, 15 CS1 A3 in, 16 ~{CS2} ~{UART_CS2} in, 17 ~{BAUDOUT} BAUD out, 18 XIN UCLK in,
 19 XOUT - out, 20 ~{WR1} ~{WR} in, 21 WR2 GND in, 22 GND GND p, 23 NC - nc, 24 ~{RD1} ~{RD} in, 25 RD2 GND in, 26 DDIS - out,
 27 ~{TXRDY} - out, 28 ~{ADS} GND in, 29 A2 A2 in, 30 A1 A1 in, 31 A0 A0 in, 32 ~{RXRDY} - out, 33 INTR INTR out, 34 NC - nc,
 35 ~{OUT2} ~{OUT2} out, 36 ~{RTS} ~{RTS} out, 37 ~{DTR} ~{DTR} out, 38 ~{OUT1} ~{OUT1} out, 39 MR RESET in,
 40 ~{CTS} ~{CTS} in, 41 ~{DSR} ~{DSR} in, 42 ~{DCD} ~{DCD} in, 43 ~{RI} ~{RI} in, 44 VCC +5V p''')

SUPERVISOR = pins('1 ~{RST} ~{RST} x, 2 VCC +5V p, 3 GND GND p')


def oscillator(net):
    return pins(f'1 EN - nc, 7 GND GND p, 8 OUT {net} out, 14 VCC +5V p')


DIP24 = 'Package_DIP:DIP-24_W7.62mm_Socket'

# reference: (part, name on the board, footprint, pins, and how the symbol lists them: left | right)
FAST = {'ALUL', 'ALUH'}                             # the carries go through these: see tools/timing.py
CHIPS = {ref: ('ATF22V10C-10PU' if name in FAST else 'ATF22V10C-15PU', name, DIP24, gal_part(name), None) for name, ref in GAL_REFS.items()}
CHIPS.update({
    'U9': ('SST39SF040-55-4I-NHE', 'ROM', 'Package_LCC:PLCC-32_THT-Socket', FLASH,
           ([12, 11, 10, 9, 8, 7, 6, 5, 27, 26, 23, 25, 4, 28, 0, 29, 3, 2, 30, 1, 0, 22, 24, 31], [13, 14, 15, 17, 18, 19, 20, 21])),
    'U10': ('AS6C1008-55PCN', 'RAM', 'Package_DIP:DIP-32_W15.24mm_Socket', SRAM,
            ([12, 11, 10, 9, 8, 7, 6, 5, 27, 26, 23, 25, 4, 28, 3, 31, 2, 1, 0, 22, 30, 24, 29], [13, 14, 15, 17, 18, 19, 20, 21])),
    'U11': ('TL16C550CFN', 'UART', 'Package_LCC:PLCC-44_THT-Socket', UART,
            ([2, 3, 4, 5, 6, 7, 8, 9, 0, 31, 30, 29, 0, 14, 15, 16, 24, 25, 20, 21, 28, 0, 39, 18, 10],
             [13, 11, 0, 36, 40, 37, 41, 42, 43, 38, 35, 0, 17, 19, 26, 27, 32, 33, 0, 1, 12, 23, 34])),
    'U12': ('DS1813-5+', 'RESET', 'Package_TO_SOT_THT:TO-92_Inline_Wide', SUPERVISOR, ([], [1])),
    'X1': ('7.3728 MHz, 5 V, half or full can', 'CLOCK', 'Oscillator:Oscillator_DIP-14', oscillator('CLK'), ([1], [8])),
})
NOT_FITTED = set()                                  # every part on the board is fitted

HEADER = 'Connector_PinHeader_2.54mm:PinHeader_{}_P2.54mm_Vertical'
# reference: (library symbol, value, footprint, {pin: net})
SMALL = {
    'J1': ('Connector:Barrel_Jack_Switch', '5V regulated, centre +', 'Connector_BarrelJack:BarrelJack_Horizontal', {1: 'VIN', 2: 'GND', 3: 'GND'}),
    'F1': ('Device:Polyfuse', 'MF-RHT200 (2 A)', 'Fuse:Fuse_Bourns_MF-RHT200', {1: 'VIN', 2: '+5V'}),
    'D1': ('Device:D_Zener', 'P6KE6.8A', 'Diode_THT:D_DO-15_P10.16mm_Horizontal', {1: '+5V', 2: 'GND'}),
    'C15': ('Device:C_Polarized', '100uF 16V', 'Capacitor_THT:CP_Radial_D6.3mm_P2.50mm', {1: '+5V', 2: 'GND'}),
    'R2': ('Device:R', '1k', 'Resistor_THT:R_Axial_DIN0207_L6.3mm_D2.5mm_P10.16mm_Horizontal', {1: '+5V', 2: 'LED_A'}),
    'D2': ('Device:LED', 'POWER', 'LED_THT:LED_D3.0mm', {1: 'GND', 2: 'LED_A'}),
    'SW1': ('Switch:SW_Push', 'RESET', 'Button_Switch_THT:SW_PUSH_6mm', {1: '~{RST}', 2: 'GND'}),
    # The UART wants its reset active high: while /RST is low, Q1 is off and R5 pulls RESET up.
    'Q1': ('Transistor_FET:2N7000', '2N7000', 'Package_TO_SOT_THT:TO-92_Inline_Wide', {1: 'GND', 2: '~{RST}', 3: 'RESET'}),
    'R5': ('Device:R', '10k', 'Resistor_THT:R_Axial_DIN0207_L6.3mm_D2.5mm_P10.16mm_Horizontal', {1: '+5V', 2: 'RESET'}),
    # Five toggles pick one of 32 ROM banks of 16K. Open is 0: RN2 holds the line low, and the
    # switch joins it to +5V. So a board with no switches fitted runs ROM bank 0.
    'SW2': ('Switch:SW_SPDT', 'ROM BANK +1', HEADER.format('1x03'), {1: '+5V', 2: 'BANK0', 3: None}),
    'SW3': ('Switch:SW_SPDT', 'ROM BANK +2', HEADER.format('1x03'), {1: '+5V', 2: 'BANK1', 3: None}),
    'SW4': ('Switch:SW_SPDT', 'ROM BANK +4', HEADER.format('1x03'), {1: '+5V', 2: 'BANK2', 3: None}),
    'SW5': ('Switch:SW_SPDT', 'ROM BANK +8', HEADER.format('1x03'), {1: '+5V', 2: 'BANK3', 3: None}),
    'SW6': ('Switch:SW_SPDT', 'ROM BANK +16', HEADER.format('1x03'), {1: '+5V', 2: 'BANK4', 3: None}),
    'RN2': ('Device:R_Network05', '10k', 'Resistor_THT:R_Array_SIP6',
            {1: 'GND', 2: 'BANK0', 3: 'BANK1', 4: 'BANK2', 5: 'BANK3', 6: 'BANK4'}),
    'R1': ('Device:R', '33', 'Resistor_THT:R_Axial_DIN0207_L6.3mm_D2.5mm_P10.16mm_Horizontal', {1: 'CLKD_OUT', 2: 'CLKD'}),
    # The expansion header has a branch of CLKD to itself, so that a long wire there can't disturb the seven GALs' clock.
    'R9': ('Device:R', '33', 'Resistor_THT:R_Axial_DIN0207_L6.3mm_D2.5mm_P10.16mm_Horizontal', {1: 'CLKD_OUT', 2: 'CLKD_EXT'}),
    # The UART's branch of the clock is long. This keeps its echoes away from CTL.
    'R6': ('Device:R', '33', 'Resistor_THT:R_Axial_DIN0207_L6.3mm_D2.5mm_P10.16mm_Horizontal', {1: 'CLK', 2: 'UCLK'}),
    'RN1': ('Device:R_Network05', '10k', 'Resistor_THT:R_Array_SIP6',
            {1: '+5V', 2: 'SIN', 3: '~{IRQ}', 4: '~{DSR}', 5: '~{DCD}', 6: '~{RI}'}),
    # /CTS low means "go on, send". It is held low, so that the machine still talks with the FLOW
    # CONTROL jumpers off, or with a cable that has no such wire.
    'R7': ('Device:R', '10k', 'Resistor_THT:R_Axial_DIN0207_L6.3mm_D2.5mm_P10.16mm_Horizontal', {1: '~{CTS}', 2: 'GND'}),
    'J2': ('Connector_Generic:Conn_01x06', 'USB SERIAL', HEADER.format('1x06'),
           {1: 'GND', 2: 'CABLE_~{CTS}', 3: 'CABLE_5V', 4: 'SIN', 5: 'SOUT', 6: 'CABLE_~{RTS}'}),
    'JP1': ('Connector_Generic:Conn_01x02', 'CABLE POWER', HEADER.format('1x02'), {1: 'CABLE_5V', 2: '+5V'}),
    'JP2': ('Connector_Generic:Conn_02x02_Odd_Even', 'FLOW CONTROL', HEADER.format('2x02'),
            {1: 'CABLE_~{CTS}', 2: '~{RTS}', 3: 'CABLE_~{RTS}', 4: '~{CTS}'}),
    # An SD card, on four of the UART's spare pins. The order is that of the common micro SD module.
    # (/DSR and /RI, the other spare inputs, are only held high, by RN1.)
    'J3': ('Connector_Generic:Conn_01x06', 'SD CARD', HEADER.format('1x06'),
           {1: 'GND', 2: '+5V', 3: '~{DCD}', 4: '~{DTR}', 5: '~{OUT1}', 6: '~{OUT2}'}),
    # For a chip of your own at $FEF0 to $FEF7: a byte's worth of bus, and what it takes to use it.
    # The data is on one side in order, so that a flat cable or a small board has it so too. In a flat cable the clock has
    # ground beside it, between it and ~{IRQ}, which only a 10k resistor in RN1 holds high.
    'J4': ('Connector_Generic:Conn_02x12_Odd_Even', 'EXPANSION', HEADER.format('2x12'),
           {1: '+5V', 2: 'GND', 3: 'D0', 4: 'A0', 5: 'D1', 6: 'A1', 7: 'D2', 8: 'A2', 9: 'D3', 10: 'A3', 11: 'D4', 12: 'A4',
            13: 'D5', 14: 'IO', 15: 'D6', 16: '~{RD}', 17: 'D7', 18: '~{WR}', 19: 'GND', 20: 'RESET',
            21: 'CLKD_EXT', 22: 'GND', 23: '~{IRQ}', 24: 'GND'}),
    # Off, which is the usual place, R8 holds ~{CS2} low. On, the UART answers only where A4 is 0: that is for
    # GALs that make IO 32 addresses wide.
    'JP3': ('Connector_Generic:Conn_01x02', 'WIDE IO', HEADER.format('1x02'), {1: '~{UART_CS2}', 2: 'A4'}),
    'R8': ('Device:R', '10k', 'Resistor_THT:R_Axial_DIN0207_L6.3mm_D2.5mm_P10.16mm_Horizontal', {1: '~{UART_CS2}', 2: 'GND'}),
}
CAPPED = ['U1', 'U2', 'U3', 'U4', 'U5', 'U6', 'U7', 'U8', 'U9', 'U10', 'U11', 'X1']      # a capacitor at each of these
for i, chip in enumerate(CAPPED):
    SMALL[f'C{i + 1}'] = ('Device:C', '100nF', 'Capacitor_THT:C_Disc_D3.0mm_W1.6mm_P2.50mm', {1: '+5V', 2: 'GND'})
DECOUPLES = {f'C{i + 1}': chip for i, chip in enumerate(CAPPED)}
HOLES = ['H1', 'H2', 'H3', 'H4']


def nets():
    """{net: set of (reference, pin number as text)}, from the tables above."""
    out = {}
    for ref, (_, _, _, table, _) in CHIPS.items():
        for number, (_, net, _) in table.items():
            if net:
                out.setdefault(net, set()).add((ref, str(number)))
    for ref, (_, _, _, table) in SMALL.items():
        for number, net in table.items():
            if net:
                out.setdefault(net, set()).add((ref, str(number)))
    return out


def check():
    """The mistakes KiCad's electrical rules check would look for."""
    kinds = {}
    for ref, (_, _, _, table, _) in CHIPS.items():
        for number, (label, net, kind) in table.items():
            if net:
                kinds.setdefault(net, []).append((kind, ref, label))
            elif kind == 'input':
                raise SystemExit(f'{ref} pin {number} ({label}) is an input with nothing on it')
    everything = nets()
    for net, members in everything.items():
        if len(members) < 2:
            raise SystemExit(f'{net} has only one pin on it: {members}')
        drivers = [k for k in kinds.get(net, []) if k[0] == 'output']
        shared = [k for k in kinds.get(net, []) if k[0] in ('tri_state', 'bidirectional')]
        if len(drivers) > 1 or drivers and shared:
            raise SystemExit(f'{net} is driven twice: {drivers + shared}')
        listening = [k for k in kinds.get(net, []) if k[0] == 'input']
        small = [m for m in members if m[0] in SMALL]
        if listening and not drivers and not shared and not small and net not in ('+5V', 'GND', '~{RST}'):
            raise SystemExit(f'nothing drives {net}')
    return everything
