"""The other three boards, in the same form as the computer's in tools/kicad_design.py. All are 3.90 x 3.90 inches, and options: the computer needs none of them.

    slots      five slots, the timer, and the buffers between them and the computer
    display    eight digits and sixteen lamps, and the chips that serve them and the keypad
    keypad     25 keys, and nothing else but their diodes
"""
import kicad_design as design
from kicad_design import AXIAL, HEADER, JTAG, SIP9, Board, bar, bus, cpld_part, gal_part, pins

CAP = ('Device:C', '100nF', 'Capacitor_THT:C_Disc_D3.0mm_W1.6mm_P2.50mm', {1: '+5V', 2: 'GND'})
BULK = ('Device:C_Polarized', '100uF 16V', 'Capacitor_THT:CP_Radial_D6.3mm_P2.50mm', {1: '+5V', 2: 'GND'})
TWO = 'Connector_Generic:Conn_02x{:02d}_Odd_Even'
HOLES = ['H1', 'H2', 'H3', 'H4']


def decoupled(small, chips):
    """A capacitor for each of these, C1 and on."""
    small.update({f'C{i + 1}': CAP for i in range(len(chips))})
    return {f'C{i + 1}': chip for i, chip in enumerate(chips)}


# ---------------------------------------------------------------- slots
# The computer's side of the buffers has the computer's names. The cards' side has a B in front: BD0, BA0, BIO

def buffer(a, b, direction, enable):
    """A 74AHCT245: pins 2 to 9 are its A side, and 18 to 11 its B side. Direction 1 is from A to B."""
    table = {1: ('DIR', direction, 'input'), 19: ('~{OE}', enable, 'input'), 10: ('GND', 'GND', 'power_in'), 20: ('VCC', '+5V', 'power_in')}
    for i in range(8):
        table[2 + i] = (f'A{i + 1}', a[i], 'passive')               # (which side drives changes, or the other side has a jumper beside it)
        table[18 - i] = (f'B{i + 1}', b[i], 'passive')
    return table


CONTROL = ['A0', 'A1', 'A2', 'A3', 'IO', '~{RD}', '~{WR}', 'CLKD_EXT']
CARDS = ['BA0', 'BA1', 'BA2', 'BA3', 'BIO', '~{BRD}', '~{BWR}', 'BCLKD']
DATA, CARD_DATA = [f'D{i}' for i in range(8)], [f'BD{i}' for i in range(8)]
SIDES_245 = ([2, 3, 4, 5, 6, 7, 8, 9, 0, 1, 19], [18, 17, 16, 15, 14, 13, 12, 11])
DIP20 = 'Package_DIP:DIP-20_W7.62mm_Socket'
chips = {
    'U1': ('ATF1504AS-10JU44', 'SLOTS', 'Package_LCC:PLCC-44_THT-Socket',
           cpld_part('slots', [f'SEL{i}' for i in range(1, 6)] + ['TO_CPU', '/BUF'], [f'D{i}' for i in range(8)] + ['/IRQ'], {'CLKD': 'CLKD_EXT'}), None),
    'U2': ('SN74AHCT245N', 'BUFFER', DIP20, buffer(CARD_DATA, DATA, 'TO_CPU', '~{BUF}'), SIDES_245),
    'U3': ('SN74AHCT245N', 'BUFFER', DIP20, buffer(CONTROL, CARDS, '+5V', 'GND'), SIDES_245),
}
small = {
    'J1': (TWO.format(12), 'FROM THE COMPUTER', 'vmh11:Edge_2x12_Left', bus()),
    # A slot is as J4 on the computer, but that pin 14 is high for this slot alone. So a card made for J4 fits every slot. The holes are J4's too, pin 1 at the left, and take a
    # header or a socket. (KiCad's own footprint for a socket has its two rows the other way round.)
    **{f'J{1 + i}': (TWO.format(12), f'SLOT {i}', HEADER.format('2x12'), bus('BD', 'B', f'SEL{i}', 'BCLKD')) for i in range(1, 6)},
    'J7': (TWO.format(12), 'ONWARD', 'vmh11:Edge_2x12_Right', bus('BD', 'B', 'BIO', 'BCLKD')),
    # Beside each buffer, eight places for a jumper or a wire, for when the buffer is left out
    'JP1': (TWO.format(8), 'NO U2', HEADER.format('2x08'), {**{2 * i + 1: CARD_DATA[i] for i in range(8)}, **{2 * i + 2: DATA[i] for i in range(8)}}),
    'JP2': (TWO.format(8), 'NO U3', HEADER.format('2x08'), {**{2 * i + 1: CONTROL[i] for i in range(8)}, **{2 * i + 2: CARDS[i] for i in range(8)}}),
    'JP3': ('Connector_Generic:Conn_01x02', 'NO U1', HEADER.format('1x02'), {1: 'BIO', 2: 'SEL1'}),       # then slot 1 is what J4 is
    'JP4': ('Connector_Generic:Conn_01x02', 'SECOND BOARD', HEADER.format('1x02'), {1: '+5V', 2: 'SECOND'}),
    'R1': ('Device:R', '10k', AXIAL, {1: 'SECOND', 2: 'GND'}),
    'J8': (TWO.format(5), 'JTAG', HEADER.format('2x05'), JTAG),
    'R2': ('Device:R', '10k', AXIAL, {1: 'TCK', 2: 'GND'}),
    # An empty slot reads $FF, and no line of the cards' side hangs in the air
    'RN1': ('Device:R_Network08', '10k', SIP9, {1: '+5V', **{2 + i: CARD_DATA[i] for i in range(8)}}),
    'J9': ('Connector_Generic:Conn_01x02', '5 V', HEADER.format('1x02'), {1: '+5V', 2: 'GND'}),
    'C5': BULK,
}
SLOTS = Board('slots', 'VMH11: five slots and a timer', chips, small, HOLES, decoupled(small, ['U1', 'U1', 'U2', 'U3']), ['U1', 'U2', 'U3', 'RN1', 'J8', 'R2', 'C1', 'C2', 'C3', 'C4'])

# ---------------------------------------------------------------- display
# The pins of a TM1638 and of a 3641AS (KW4-361, 0.36 inch, common cathode) are from their data sheets
SEG = [f'KS{i}' for i in range(1, 9)]                               # a segment's line scans the keys too: a to g, and the point
TM1638 = {1: ('K1', 'K1', 'input'), 2: ('K2', 'K2', 'input'), 3: ('K3', 'K3', 'input'), 4: ('VDD', '+5V', 'power_in'), **{5 + i: (f'SEG{i + 1}/KS{i + 1}', SEG[i], 'output') for i in range(8)},
          13: ('SEG9', 'SEG9', 'output'), 14: ('SEG10', 'SEG10', 'output'), 15: ('VDD', '+5V', 'power_in'), 18: ('GND', 'GND', 'power_in'), 25: ('GND', 'GND', 'power_in'),
          **{n: (f'GRID{g}', f'GRID{g}', 'output') for n, g in ((16, 8), (17, 7), (19, 6), (20, 5), (21, 4), (22, 3), (23, 2), (24, 1))},
          26: ('DIO', 'PDIO', 'tri_state'), 27: ('CLK', 'PCLK', 'input'), 28: ('STB', 'PSTB', 'input')}


def digits(first):
    """Four of the eight. first: the grid of the one at the left."""
    table = {n: (name, SEG['ABCDEFG.'.index(name)], 'passive') for n, name in ((11, 'A'), (7, 'B'), (4, 'C'), (2, 'D'), (1, 'E'), (10, 'F'), (5, 'G'), (3, '.'))}
    table.update({n: (f'DIG{i + 1}', f'GRID{first + i}', 'passive') for i, n in enumerate((12, 9, 8, 6))})
    return {n: ('DP' if v[0] == '.' else v[0], *v[1:]) for n, v in table.items()}


design.WIRES['PANEL'] = {'WR': '~{WR}', 'RD': '~{RD}'}
design.INSIDE.update({'LOW', 'CHOSEN'})
DIGITS = ([11, 7, 4, 2, 1, 10, 5, 3], [12, 9, 8, 6])
KEYS = {**{i + 1: SEG[i] for i in range(8)}, 9: 'K1', 10: 'K2', 11: 'K3', 12: 'GND', 13: '~{RST}', 14: 'GND', 15: 'GND', 16: 'GND'}       # between display and keypad
chips = {
    'U1': ('ATF22V10C-15PU', 'PANEL', design.DIP24, gal_part('PANEL', 'gal/panel'), None),
    'U2': ('TM1638', 'TM1638', 'Package_SO:SOIC-28W_7.5x17.9mm_P1.27mm', TM1638, ([26, 27, 28, 0, 1, 2, 3], [5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 0, 24, 23, 22, 21, 20, 19, 17, 16])),
    'U3': ('3641AS', 'DIGITS', 'vmh11:Digits_4x0.36in', digits(1), DIGITS),
    'U4': ('3641AS', 'DIGITS', 'vmh11:Digits_4x0.36in', digits(5), DIGITS),
}
small = {
    'J1': (TWO.format(12), 'FROM THE COMPUTER', 'vmh11:Edge_2x12_Left', bus()),
    'J2': (TWO.format(12), 'THE SAME, BY CABLE', HEADER.format('2x12'), bus()),
    'J3': (TWO.format(8), 'KEYPAD', 'vmh11:Edge_2x08_Left', KEYS),
    'J4': (TWO.format(8), 'KEYPAD, BY CABLE', HEADER.format('2x08'), KEYS),
    # The data wire is only ever pulled low. The other two want 3.5 V for a 1, and the GAL promises 2.4
    **{f'R{i + 1}': ('Device:R', '2.2k', AXIAL, {1: '+5V', 2: net}) for i, net in enumerate(('PDIO', 'PCLK', 'PSTB'))},
    # Sixteen lamps: two at each grid. A lamp's anode is on SEG9 or SEG10
    **{f'D{2 * g + s + 1}': ('Device:LED', f'{2 * g + s}', 'LED_THT:LED_D3.0mm', {1: f'GRID{g + 1}', 2: f'SEG{9 + s}'}) for g in range(8) for s in range(2)},
    'C4': BULK,
}
DISPLAY = Board('display', 'VMH11: digits and lamps', chips, small, HOLES, decoupled(small, ['U1', 'U2', 'U2']), [])

# ---------------------------------------------------------------- keypad
# As they lie, five rows of five. docs/panel.md says what each is for, and its number: key n is between KS(n / 3 + 1) and K3, K2 or K1
CAPS = ['RST', 'S', 'R', 'P', 'G',
        'C', 'D', 'E', 'F', 'N',
        '8', '9', 'A', 'B', 'V',
        '4', '5', '6', '7', '+',
        '0', '1', '2', '3', '-']
NUMBER = {**{f'{n:X}': n for n in range(16)}, 'N': 16, 'V': 17, '+': 18, 'G': 19, 'P': 20, 'S': 21, 'R': 22, '-': 23}
MX = 'Button_Switch_Keyboard:SW_Cherry_MX_1.00u_PCB'
small = {'J1': (TWO.format(8), 'DISPLAY', 'vmh11:Edge_2x08_Right', KEYS), 'J2': (TWO.format(8), 'DISPLAY, BY CABLE', HEADER.format('2x08'), KEYS),
         'SW25': ('Switch:SW_Push', 'RST', MX, {1: '~{RST}', 2: 'GND'})}
for cap, n in NUMBER.items():
    small[f'SW{n + 1}'] = ('Switch:SW_Push', cap, MX, {1: f'KEY_{n}', 2: f'K{3 - n % 3}'})
    # The scan line is high while it looks. Without the diodes, two keys held down would join two segments
    small[f'D{n + 1}'] = ('Device:D', '1N4148', 'Diode_THT:D_DO-35_SOD27_P7.62mm_Horizontal', {1: f'KEY_{n}', 2: f'KS{n // 3 + 1}'})
KEYPAD = Board('keypad', 'VMH11: 24 keys, and RESET', {}, small, HOLES, {})

BOARDS = {b.name: b for b in (design.COMPUTER, SLOTS, DISPLAY, KEYPAD)}
