#!/usr/bin/env python3
"""Draw the KiCad schematic and symbol library, and place the parts on the board.

    python3 tools/build_kicad.py            write the schematic, symbols and project
    python3 tools/build_kicad.py --board    also write a fresh, unrouted board

--board needs KiCad's own Python module (pcbnew). It OVERWRITES the board, routing
included, so it is only for starting again.
"""
import json
import os
import re
import sys
import uuid

import kicad_design as design

HERE = os.path.join(design.ROOT, 'kicad')
NAME = 'vmh11'
LIBRARIES = os.environ.get('KICAD_SYMBOLS', '/usr/share/kicad/symbols')
FOOTPRINTS = os.environ.get('KICAD_FOOTPRINTS', '/usr/share/kicad/footprints')
G = 2.54


def uid(*key):
    """The same part always gets the same id, so the board keeps matching the schematic."""
    return str(uuid.uuid5(uuid.NAMESPACE_URL, NAME + '/' + '/'.join(map(str, key))))


SHEET = uid('sheet')


def num(v):
    return f'{round(v, 3):g}'


# ---------------------------------------------------------------- symbols

def layout(ref):
    """Which pins are on the left and on the right of a chip's symbol, top to bottom.
    A 0 leaves a gap."""
    table, sides = design.CHIPS[ref][3], design.CHIPS[ref][4]
    if sides:
        return sides
    left, right = [], []
    signals = {n: v for n, v in table.items() if v[2] != 'power_in'}
    order = lambda n: [int(t) if t.isdigit() else t for t in re.split(r'(\d+)', signals[n][0].strip('~{}'))]
    clock = [n for n in signals if signals[n][0] in ('CLK', 'CLKD') and signals[n][2] == 'input']
    data = sorted((n for n in signals if re.fullmatch(r'D\d', signals[n][0])), key=order)
    reset = [n for n in signals if signals[n][0] in ('RESET', '~{RST}') and signals[n][2] == 'input']
    unused = [n for n in signals if signals[n][2] in ('no_connect', 'passive')]
    others = [n for n in signals if signals[n][2] == 'input' and n not in clock + data + reset]
    left = clock + reset + [0] + data + [0] + others + ([0] + unused if unused else [])
    outs = [n for n in signals if signals[n][2] in ('output', 'tri_state')]
    wired = [n for n in outs if signals[n][1]]
    bus = sorted((n for n in wired if re.fullmatch(r'(PC|A|IR|Q)\d+', signals[n][0])), key=order)
    lines = sorted((n for n in wired if n not in bus), key=order)
    inside = sorted((n for n in outs if not signals[n][1]), key=order)
    right = bus + ([0] if bus and lines else []) + lines + ([0] + inside if inside else [])
    return [n for i, n in enumerate(left) if n or (i and left[i - 1])], right


def chip_symbol(ref):
    """Text of the symbol, its pins' ends {number: (x, y, side)}, and its half height and width."""
    part, name, footprint, table, _ = design.CHIPS[ref]
    left, right = layout(ref)
    rows = max(len(left), len(right))
    half = (rows + 3) // 2 * G
    longest = max([len(re.sub(r'[~{}]', '', table[n][0])) for n in left if n] or [0]) + \
        max([len(re.sub(r'[~{}]', '', table[n][0])) for n in right if n] or [0])
    width = max(4, -(-(longest * 1.1 + 6) // (2 * G))) * G          # half the width
    ends, text = {}, []

    def pin(number, x, y, angle):
        label, _, kind = table[number]
        ends[str(number)] = (x, y, {0: 'left', 180: 'right', 270: 'top', 90: 'bottom'}[angle])
        text.append(f'(pin {kind} line (at {num(x)} {num(y)} {angle}) (length {num(G)}) (name "{'~' if kind == 'power_in' else label}" (effects (font (size 1.27 1.27)))) '
                    f'(number "{number}" (effects (font (size 1.27 1.27)))))')
    for side, x, angle in ((left, -width - G, 0), (right, width + G, 180)):
        for i, number in enumerate(side):
            if number:
                pin(number, x, half - 2 * G - i * G, angle)
    for number, (label, net, kind) in table.items():
        if kind == 'power_in':
            pin(number, 0, half + G if net == '+5V' else -half - G, 270 if net == '+5V' else 90)
    assert len(ends) == len(table), (ref, set(map(str, table)) - set(ends))
    symbol = 'GAL_' + name if part.startswith('ATF') else name.replace(' ', '_')
    font = '(effects (font (size 1.27 1.27)))'
    body = (f'(symbol "{{lib}}{symbol}" (pin_names (offset 1.016)) (in_bom yes) (on_board yes)\n'
            f'(property "Reference" "{re.sub(chr(92) + "d", "", ref)}" (at {num(-width)} {num(half + 1.27)} 0) {font})\n'
            f'(property "Value" "{part}" (at {num(-width)} {num(-half - 1.27)} 0) {font})\n'
            f'(property "Footprint" "{footprint}" (at 0 0 0) (effects (font (size 1.27 1.27)) hide))\n'
            f'(property "Datasheet" "" (at 0 0 0) (effects (font (size 1.27 1.27)) hide))\n'
            f'(symbol "{symbol}_0_1" (rectangle (start {num(-width)} {num(half)}) (end {num(width)} {num(-half)}) '
            f'(stroke (width 0.254) (type default)) (fill (type background)))\n'
            f'(text "{name}" (at 0 {num(half - 1.6)} 0) (effects (font (size 1.8 1.8) bold))))\n'
            f'(symbol "{symbol}_1_1" ' + '\n'.join(text) + '))')
    return symbol, body, ends, half, width


def library_block(library, name):
    """A symbol's text from KiCad's own libraries."""
    text = open(os.path.join(LIBRARIES, library + '.kicad_sym')).read()
    start = text.index(f'(symbol "{name}"')
    depth, quoted, i = 0, False, start
    while True:
        c = text[i]
        if c == '"' and text[i - 1] != '\\':
            quoted = not quoted
        if not quoted:
            depth += (c == '(') - (c == ')')
        i += 1
        if depth == 0:
            return text[start:i]


def library_symbol(lib_id):
    library, name = lib_id.split(':')
    block = library_block(library, name)
    ends = {}
    for x, y, angle, number in re.findall(r'\(pin \w+ \w+\s*\(at ([-\d.]+) ([-\d.]+) (\d+)\).*?\(number "([^"]+)"', block, re.S):
        ends[number] = (float(x), float(y), {'0': 'left', '180': 'right', '270': 'top', '90': 'bottom'}[angle])
    return block.replace(f'(symbol "{name}"', f'(symbol "{lib_id}"', 1), ends


# ---------------------------------------------------------------- the drawing

class Drawing:
    def __init__(self):
        self.items, self.library, self.count, self.placed = [], {}, 0, {}

    def add(self, text):
        self.items.append(text)

    def wire(self, x1, y1, x2, y2):
        self.count += 1
        self.add(f'(wire (pts (xy {num(x1)} {num(y1)}) (xy {num(x2)} {num(y2)})) (stroke (width 0) (type default)) (uuid {uid("wire", self.count)}))')

    def text(self, words, x, y, size=1.27, bold=False):
        self.count += 1
        words = words.replace('"', '\\"').replace('\n', '\\n')
        self.add(f'(text "{words}" (at {num(x)} {num(y)} 0) (effects (font (size {size} {size}){" bold" if bold else ""}) (justify left bottom)) (uuid {uid("text", self.count)}))')

    def box(self, x1, y1, x2, y2, title):
        self.count += 1
        self.add(f'(rectangle (start {num(x1)} {num(y1)}) (end {num(x2)} {num(y2)}) (stroke (width 0.2) (type dash)) (fill (type none)) (uuid {uid("box", self.count)}))')
        self.text(title, x1 + 2, y1 + 5, 2.5, True)

    def label(self, net, x, y, side):
        self.count += 1
        angle, justify = {'left': (180, 'right'), 'right': (0, 'left'), 'top': (90, 'left'), 'bottom': (270, 'right')}[side]
        self.add(f'(label "{net}" (at {num(x)} {num(y)} {angle}) (effects (font (size 1.27 1.27)) (justify {justify} bottom)) (uuid {uid("label", self.count)}))')

    def symbol(self, lib_id, ref, value, x, y, rotation=0, footprint='', fields=None, fitted=True, numbers=()):
        if ref.startswith('#'):
            hide_ref, hide_value = True, 'FLG' in ref
        else:
            hide_ref, hide_value = False, False
        (rx, ry, rj), (vx, vy, vj) = fields or ((0, -5, ''), (0, 5, ''))

        def effects(justify, hide):
            return f'(effects (font (size 1.27 1.27)){f" (justify {justify})" if justify else ""}{" hide" if hide else ""})'
        text_angle = 0 if rotation in (0, 180) else 90      # fields turn with the symbol: turn them back
        pins = ' '.join(f'(pin "{n}" (uuid {uid(ref, "pin", n)}))' for n in numbers)
        self.add(f'(symbol (lib_id "{lib_id}") (at {num(x)} {num(y)} {rotation}) (unit 1) (in_bom {"no" if ref[0] in "#H" else "yes"}) (on_board yes) (dnp {"no" if fitted else "yes"})\n'
                 f' (uuid {uid(ref)})\n'
                 f' (property "Reference" "{ref}" (at {num(x + rx)} {num(y + ry)} {text_angle}) {effects(rj, hide_ref)})\n'
                 f' (property "Value" "{value}" (at {num(x + vx)} {num(y + vy)} {text_angle}) {effects(vj, hide_value)})\n'
                 f' (property "Footprint" "{footprint}" (at {num(x)} {num(y)} 0) (effects (font (size 1.27 1.27)) hide))\n'
                 f' (property "Datasheet" "" (at {num(x)} {num(y)} 0) (effects (font (size 1.27 1.27)) hide))\n'
                 f' {pins}\n'
                 f' (instances (project "{NAME}" (path "/{SHEET}" (reference "{ref}") (unit 1)))))')

    def power(self, net, x, y, side):
        """A +5V or GND symbol whose pin is at x, y, pointing away from the part."""
        name = net
        self.use('power:' + name)
        self.count += 1
        turn = {'+5V': {'top': 0, 'left': 90, 'bottom': 180, 'right': 270}, 'GND': {'bottom': 0, 'right': 90, 'top': 180, 'left': 270}}[net][side]
        dx, dy = {'left': (-5, 0), 'right': (5, 0), 'top': (0, -4), 'bottom': (0, 5)}[side]
        self.symbol('power:' + name, f'#PWR{self.count:04d}', name, x, y, turn, fields=((0, 0, ''), (dx, dy, '')), numbers=['1'])

    def use(self, lib_id):
        if lib_id not in self.library:
            self.library[lib_id] = library_symbol(lib_id)
        return self.library[lib_id][1]

    def connect(self, net, x, y, side, reach=G, clear=True):
        """Take a pin's end outwards on a short wire, to a label, a power symbol, or a cross."""
        self.count += 1
        if net is None:
            self.add(f'(no_connect (at {num(x)} {num(y)}) (uuid {uid("nc", self.count)}))')
            return
        dx, dy = {'left': (-1, 0), 'right': (1, 0), 'top': (0, -1), 'bottom': (0, 1)}[side]
        if net in ('+5V', 'GND') and dx and clear:
            reach = 4 * G                               # clear of the labels above and below
        x2, y2 = x + dx * reach, y + dy * reach
        self.wire(x, y, x2, y2)
        if net in ('+5V', 'GND'):
            self.power(net, x2, y2, side)
        else:
            self.label(net, x2, y2, side)

    def chip(self, ref, x, y):
        part, name, footprint, table, _ = design.CHIPS[ref]
        symbol, body, ends, half, width = chip_symbol(ref)
        self.library[f'{NAME}:{symbol}'] = (body.replace('{lib}', NAME + ':'), ends)
        self.symbol(f'{NAME}:{symbol}', ref, part, x, y, 0, footprint, ((-width, -half - 1.27, 'left'), (1.5, half + 1.8, 'left')),
                    ref not in design.NOT_FITTED, sorted(ends, key=int))
        for number, (px, py, side) in ends.items():
            self.connect(table[int(number)][1], x + px, y - py, side)

    def small(self, ref, x, y, rotation=0, fields=None, reach=G, flat=None):
        """A part from KiCad's libraries. Rotation is anticlockwise, in degrees."""
        lib_id, value, footprint, table = design.SMALL[ref]
        ends = self.use(lib_id)
        self.symbol(lib_id, ref, value, x, y, rotation, footprint, fields, True, sorted(ends))
        turned = {0: lambda a, b: (a, b), 90: lambda a, b: (-b, a), 180: lambda a, b: (-a, -b), 270: lambda a, b: (b, -a)}[rotation]
        order = ['left', 'bottom', 'right', 'top']              # anticlockwise from the left
        for number, (px, py, side) in ends.items():
            qx, qy = turned(px, py)
            self.connect(table[int(number)], x + qx, y - qy, order[(order.index(side) + rotation // 90) % 4], reach, ref[0] == 'J')


def draw():
    d = Drawing()
    g = lambda v: round(v / G) * G                              # keep to the 2.54 grid
    row1, row2 = g(82), g(205)
    d.box(12, 24, 292, 148, 'PROGRAM: PC and ROM')
    d.box(296, 24, 580, 148, 'INSTRUCTION: the sequencer and control')
    d.box(12, 152, 192, 266, 'ALU: A, carry, and the jump test')
    d.box(196, 152, 384, 266, 'ADDRESS: MAR')
    d.box(388, 152, 580, 266, 'MEMORY AND UART')
    d.box(12, 270, 152, 396, 'POWER')
    d.box(156, 270, 292, 396, 'RESET AND CLOCKS')
    d.box(296, 270, 452, 396, 'SERIAL, AND THE SD CARD')
    d.box(456, 270, 580, 314, 'EXPANSION')
    d.box(456, 317, 580, 373, 'ROM BANK SWITCHES')
    for ref, x, y in (('U1', 52, row1), ('U2', 138, row1), ('U9', 236, row1 + G), ('U3', 384, row1), ('U4', 506, row1),
                      ('U5', 58, row2), ('U6', 148, row2), ('U7', 240, row2), ('U8', 334, row2), ('U10', 432, row2 + G), ('U11', 530, row2 + G)):
        d.chip(ref, g(x), g(y))
    beside = lambda dx=2.5: ((dx, -1.3, 'left'), (dx, 1.3, 'left'))
    # power
    d.small('J1', g(32), g(296), 0, ((0, -8, ''), (0, 8, '')))
    d.small('F1', g(70), g(290), 90, ((0, -4, ''), (0, 4, '')))
    d.small('D1', g(92), g(296), 270, beside(3))
    d.small('C15', g(112), g(296), 0, beside(3))
    d.small('R2', g(130), g(292), 0, beside())
    d.small('D2', g(130), g(322), 90, ((-4, 0, ''), (5, 0, '')))
    for i in range(len(design.DECOUPLES)):
        x, y = g(24 + (i % 6) * 21), g(342 + (i // 6) * 26)
        d.small(f'C{i + 1}', x, y, 0, beside())
        d.text(design.DECOUPLES[f'C{i + 1}'], x + 2.5, y + 5, 1.2)
    d.text('One capacitor at each chip\'s power pin.\nF1 and D1 guard against a wrong or reversed supply.', 16, 392, 1.5)
    for n, (net, x) in enumerate((('+5V', 66), ('GND', 78), ('VIN', 48))):
        d.use('power:PWR_FLAG')
        x, y = g(x), g(314)
        d.symbol('power:PWR_FLAG', f'#FLG{n + 1}', 'PWR_FLAG', x, y, 0, fields=((0, 0, ''), (0, -4, '')), numbers=['1'])
        d.wire(x, y, x, y + G)
        if net == 'VIN':
            d.label(net, x, y + G, 'right')
        else:
            d.power(net, x, y + G, 'bottom')
    # reset and clocks
    d.chip('U12', g(184), g(296))
    d.small('SW1', g(236), g(296), 0, ((0, -5, ''), (0, 4, '')))
    d.small('R5', g(262), g(324), 0, beside())
    d.small('Q1', g(262), g(352), 0, ((5.5, -1.3, 'left'), (5.5, 1.3, 'left')))
    for ref, x, y in (('SW6', 478, 332), ('SW5', 516, 332), ('SW4', 554, 332), ('SW3', 478, 353), ('SW2', 516, 353)):
        d.small(ref, g(x), g(y), 0, ((0, -6, ''), (0, 6, '')))
    d.small('RN2', g(560), g(350), 0, ((9, -1.3, 'left'), (9, 1.3, 'left')))
    d.text('A switch at +5V counts what it says: +16, +8, +4, +2, +1. Hold RESET, set them, let go.\n'
           'With no switches fitted, RN2 chooses ROM bank 0.', 460, 371.5, 1.5)
    d.chip('X1', g(184), g(330))
    d.small('R1', g(240), g(330), 90, ((0, -3, ''), (0, 3, '')))
    d.small('R9', g(240), g(340), 90, ((0, -3, ''), (0, 3, '')))
    d.small('R6', g(240), g(350), 90, ((0, -3, ''), (0, 3, '')))
    d.text('CLK goes to CTL, and through R6 to the UART. CTL passes it on, late by the same delay\nas /WR, through R1 to the other seven GALs: route CLKD first, and keep it short. R9 is for J4 alone.', 160, 392, 1.5)
    # serial
    d.small('J2', g(336), g(296), 180, ((0, -11, ''), (0, 11, '')))
    d.small('JP1', g(392), g(294), 0, ((3, -1.3, 'left'), (3, 1.3, 'left')))
    d.small('JP2', g(388), g(318), 0, ((1.27, -5, ''), (1.27, 7.5, '')))
    d.small('J3', g(336), g(344), 180, ((0, -11, ''), (0, 11, '')))
    d.small('R7', g(376), g(350), 0, beside())
    d.small('RN1', g(410), g(350), 0, ((9, -1.3, 'left'), (9, 1.3, 'left')))
    d.text('J2 fits a TTL-232R-5V cable, black wire on pin 1. Fit CABLE POWER only with low-power GALs,\n'
           'a 6.144 MHz clock and no other supply. FLOW CONTROL: fit both jumpers, 1-2 and 3-4.\n'
           'J3 fits the common micro SD module: GND, VCC, MISO, MOSI, SCK, CS. It must be one for 5 V.', 300, 392, 1.5)
    # expansion
    d.small('J4', g(484), g(294), 0, ((1.27, -14.5, ''), (1.27, 18, '')))
    d.small('JP3', g(530), g(280), 0, ((3, -1.3, 'left'), (3, 1.3, 'left')))
    d.small('R8', g(546), g(290), 90, ((0, -3, ''), (0, 3, '')))
    d.text('A chip here is at $FEF0 to $FEF7: IO high and A3 low.\nWIDE IO stays off. It is for GALs that make IO\n32 addresses wide.', 508, 304.5, 1.5)
    for i, ref in enumerate(design.HOLES):
        d.use('Mechanical:MountingHole')
        d.symbol('Mechanical:MountingHole', ref, 'M3', g(515 + i * 16), g(309), 0, 'MountingHole:MountingHole_3.2mm_M3', ((4, -1, ''), (4, 1.5, '')), numbers=[])
    title = (f'(title_block (title "VMH11") (date "2026-12-28") (rev "5") (company "Robb Bates")\n'
             f'(comment 1 "Virtual Machine Hybrid: Von Neumann, Move, Harvard, on 11 chips") (comment 2 "Drawn by tools/build_kicad.py from the GAL sources"))')
    library = '\n'.join(text for text, _ in d.library.values())
    sheet = (f'(kicad_sch (version 20230121) (generator eeschema)\n(uuid {SHEET})\n(paper "A2")\n{title}\n(lib_symbols\n{library}\n)\n'
             + '\n'.join(d.items) + '\n(sheet_instances (path "/" (page "1")))\n)\n')
    write(NAME + '.kicad_sch', sheet)
    mine = '\n'.join(text.replace(NAME + ':', '', 1) for lib_id, (text, _) in d.library.items() if lib_id.startswith(NAME))
    write(NAME + '.kicad_sym', f'(kicad_symbol_lib (version 20220914) (generator kicad_symbol_editor)\n{mine}\n)\n')
    write('sym-lib-table', f'(sym_lib_table\n  (version 7)\n  (lib (name "{NAME}")(type "KiCad")(uri "${{KIPRJMOD}}/{NAME}.kicad_sym")(options "")(descr "Chips of VMH11"))\n)\n')


def write(name, text):
    os.makedirs(HERE, exist_ok=True)
    with open(os.path.join(HERE, name), 'w') as f:
        f.write(text)


def project():
    """Net classes and design rules. A board house's ordinary two-layer rules, with room to spare."""
    def netclass(name, track, clearance, via, drill, colour):
        return {'name': name, 'track_width': track, 'clearance': clearance, 'via_diameter': via, 'via_drill': drill, 'pcb_color': colour,
                'schematic_color': 'rgba(0, 0, 0, 0.000)', 'bus_width': 12, 'wire_width': 6, 'line_style': 0, 'microvia_diameter': 0.3,
                'microvia_drill': 0.1, 'diff_pair_gap': 0.25, 'diff_pair_via_gap': 0.25, 'diff_pair_width': 0.2}
    data = {
        'board': {'design_settings': {'rules': {'min_clearance': 0.2, 'min_track_width': 0.2, 'min_copper_edge_clearance': 0.5,
                                                'min_hole_to_hole': 0.25, 'min_through_hole_diameter': 0.3, 'min_via_diameter': 0.6, 'min_via_annular_width': 0.13},
                                      'track_widths': [0.0, 0.25, 0.4, 0.8, 1.5], 'via_dimensions': [{'diameter': 0.0, 'drill': 0.0}, {'diameter': 0.8, 'drill': 0.4}]}},
        'meta': {'filename': NAME + '.kicad_pro', 'version': 1},
        'net_settings': {'classes': [netclass('Default', 0.25, 0.2, 0.8, 0.4, 'rgba(0, 0, 0, 0.000)'),
                                     netclass('Power', 0.8, 0.25, 1.0, 0.5, 'rgba(200, 40, 40, 0.8)'),
                                     netclass('Clock', 0.3, 0.3, 0.8, 0.4, 'rgba(230, 150, 0, 0.8)')],
                         'meta': {'version': 3}, 'net_colors': None, 'netclass_assignments': None,
                         'netclass_patterns': [{'netclass': 'Power', 'pattern': p} for p in ('+5V', 'GND', '/VIN', '/CABLE_5V')]
                         + [{'netclass': 'Clock', 'pattern': p} for p in ('/CLK', '/CLKD', '/CLKD_OUT', '/UCLK', '/~{WR}')]},
        'schematic': {'meta': {'version': 1}}, 'sheets': [[SHEET, '']], 'text_variables': {}}
    write(NAME + '.kicad_pro', json.dumps(data, indent=2) + '\n')


if __name__ == '__main__':
    design.check()
    draw()
    project()
    print('schematic, symbols and project written')
    if '--board' in sys.argv:
        import build_board
        build_board.build()
        project()                       # KiCad's module writes settings of its own over ours
