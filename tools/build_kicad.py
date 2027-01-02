#!/usr/bin/env python3
"""Draw the KiCad schematics and symbol libraries of the four boards, and place their parts.

    python3 tools/build_kicad.py                     write the schematics, symbols and projects
    python3 tools/build_kicad.py slots               of one board only: computer, slots, display or keypad
    python3 tools/build_kicad.py slots --board       also write a fresh, unrouted board

--board needs KiCad's own Python module (pcbnew), and the board's name. It OVERWRITES that board, placing and routing
included, so it is only for starting again.
"""
import json
import os
import re
import sys
import uuid

import kicad_boards
import kicad_design

LIBRARIES = os.environ.get('KICAD_SYMBOLS', '/usr/share/kicad/symbols')
FOOTPRINTS = os.environ.get('KICAD_FOOTPRINTS', '/usr/share/kicad/footprints')
G = 2.54


def select(name):
    """From here on, everything is about this board."""
    global design, NAME, HERE, SHEET
    design = kicad_boards.BOARDS[name]
    NAME = 'vmh11-' + name
    HERE = os.path.join(kicad_design.ROOT, 'kicad', name)
    SHEET = uid('sheet')


def uid(*key):
    """The same part always gets the same id, so the board keeps matching the schematic."""
    return str(uuid.uuid5(uuid.NAMESPACE_URL, NAME + '/' + '/'.join(map(str, key))))



def num(v):
    return f'{round(v, 3):g}'


# ---------------------------------------------------------------- symbols

# The sheet is docs/block-diagram.md with every pin: the same blocks in the same places around the data bus. So a chip above the bus has its data
# pins below and its control lines above, and a chip under the bus has them the other way round. What goes to a neighbour stands on that side.
# A name is that of the pin. 0 leaves a gap. Two chips side by side have the same line in the same row, and then it is one straight wire.
def run(name, first, last):
    return [f'{name}{i}' for i in range(first, last + 1)]


ROWS = 17                                       # pins on the left and the right of each of these, so that the rows stand level
SIDES = {                                      # of the computer's eleven
    'U9': dict(top=['~{OE}', 0, 'VCC'], left=[*run('A', 14, 18), 0, 0, '~{CE}', 0, 0, '~{WE}'], right=run('A', 0, 13), bottom=[*run('DQ', 0, 7), 0, 'GND']),
    'U1': dict(top=['PC_LD', '~{ROM_OE}', '~{RD}', 'CLKD', 0, 'VCC'], left=run('PC', 0, 7), right=[0] * 15 + ['P4', 'PCC'], bottom=[*run('D', 0, 7), 0, 'GND']),
    'U2': dict(top=['PC_LD', 'P5', 'S1', '~{RD}', 'CLKD', 0, 'VCC'], left=[*run('PC', 8, 13), *[0] * 9, 'P4', 'PCC'], right=run('P', 0, 3), bottom=[*run('D', 0, 4), 0, 'GND']),
    'U3': dict(top=['P5', 'F2', 'F1', 'F0', 0, 'INTR', '~{IRQ}', '~{RST}', 'CLKD', 0, 'VCC'], left=[], right=[0] * 6 + run('S', 0, 5), bottom=[*run('D', 0, 7), 0, 'GND']),
    'U4': dict(top=['T', '~{RST}', 'CLK', 0, 'CLKD', 'PC_LD', 'MARL_LD', 'MARH_LD', 'MAR_CNT', 'A_LD', '~{A_OE}', '~{ROM_OE}', '~{RD}', '~{WR}', 0, 'VCC'],
               left=[0] * 6 + run('S', 0, 5), right=['NC'], bottom=['GND']),
    'U10': dict(top=[*run('DQ', 0, 7), 0, 'VCC'], left=['NC/A18', 0, 0, 'CE2/A17', 0, 0, 'A16'], right=run('A', 0, 15), bottom=['~{CE}', '~{OE}', '~{WE}', 0, 'GND']),
    'U7': dict(top=[*run('D', 0, 7), 0, 'VCC'], left=run('A', 0, 7), right=['CARRY', 'H5X'], bottom=['MARL_LD', 'MARH_LD', 'MAR_CNT', 'CLKD', 0, 'GND']),
    'U8': dict(top=[*run('D', 0, 7), 0, 'VCC'], left=['CARRY', 'H5X', 0, 0, *run('A', 8, 15)], right=['IO'], bottom=['MARL_LD', 'MARH_LD', 'CLKD', 0, 'GND']),
    'U11': dict(top=[*run('D', 0, 7), 0, 'VCC'], left=['CS0', 0, '~{CS2}', 0, 'A0', 'A1', 'A2', 'CS1'],
                right=['SOUT', 'SIN', '~{RTS}', '~{CTS}', 0, '~{DTR}', '~{DCD}', '~{OUT1}', '~{OUT2}', 0, '~{DSR}', '~{RI}', 0, 'INTR', 0, '~{BAUDOUT}', 'RCLK'],
                bottom=['~{RD1}', '~{WR1}', 'MR', 'XIN', 0, 'RD2', 'WR2', '~{ADS}', 'GND', 0, 'XOUT', 'DDIS', '~{TXRDY}', '~{RXRDY}', 'NC']),
    'U5': dict(top=[*run('D', 0, 4), 0, *run('Q', 0, 3), 0, 'VCC'], left=run('C', 1, 3), right=['C4', 'ZL', 'CY'], bottom=['~{A_OE}', 'A_LD', 'F2', 'F1', 'F0', 'S0', 'CLKD', 0, 'GND']),
    'U6': dict(top=[*run('D', 4, 7), 0, *run('Q', 4, 7), 0, 'VCC'], left=['C4', 'ZL', 'CY'], right=run('C', 5, 7), bottom=['~{A_OE}', 'A_LD', 'F2', 'F1', 'F0', 'S0', 'CLKD', 0, 'T', 0, 'GND']),
}


def block_sides(ref):
    """SIDES with the pins' numbers for their names. Every pin of the chip has to be there, once."""
    table, sides = design.CHIPS[ref][3], {}
    left_over = dict(table)
    for side, names in SIDES[ref].items():
        sides[side] = []
        for name in names:
            found = [n for n in left_over if left_over[n][0] == name]
            if name and not found:
                raise SystemExit(f'{ref} has no pin {name}, which SIDES wants on its {side}')
            for n in found if name == 'NC' else found[:1] or [0]:
                sides[side].append(n)
                left_over.pop(n, None)
    if left_over:
        raise SystemExit(f'SIDES says nothing of these pins of {ref}: {left_over}')
    return sides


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
    outs = [n for n in signals if signals[n][2] in ('output', 'tri_state') and n not in data]
    wired = [n for n in outs if signals[n][1]]
    bus = sorted((n for n in wired if re.fullmatch(r'(PC|A|IR|Q)\d+', signals[n][0])), key=order)
    lines = sorted((n for n in wired if n not in bus), key=order)
    inside = sorted((n for n in outs if not signals[n][1]), key=order)
    right = bus + ([0] if bus and lines else []) + lines + ([0] + inside if inside else [])
    return [n for i, n in enumerate(left) if n or (i and left[i - 1])], right


def chip_symbol(ref):
    """Text of the symbol, its pins' ends {number: (x, y, side)}, and its half height and width."""
    part, name, footprint, table, _ = design.CHIPS[ref]
    sides = block_sides(ref) if design.name == 'computer' and ref in SIDES else None
    left, right = (sides['left'], sides['right']) if sides else layout(ref)
    rows = ROWS if sides else max(len(left), len(right))
    half = (rows + 5) // 2 * G if sides else (rows + 3) // 2 * G
    longest = max([len(re.sub(r'[~{}]', '', table[n][0])) for n in left if n] or [0]) + \
        max([len(re.sub(r'[~{}]', '', table[n][0])) for n in right if n] or [0])
    width = max(4, -(-(longest * 1.1 + 6) // (2 * G))) * G          # half the width
    if sides:                                                       # the names of the pins above and below must not meet those at the sides
        across = max(len(sides['top']), len(sides['bottom']))
        beside = max(len(re.sub(r'[~{}]', '', table[n][0])) for n in left + right + [next(iter(table))] if n)
        width = -(-(across * G / 2 + beside * 1.1 + 1) // G) * G
    ends, text = {}, []

    def pin(number, x, y, angle):
        label, _, kind = table[number]
        ends[str(number)] = (x, y, {0: 'left', 180: 'right', 270: 'top', 90: 'bottom'}[angle])
        text.append(f'(pin {kind} line (at {num(x)} {num(y)} {angle}) (length {num(G)}) (name "{'~' if kind == 'power_in' and not sides else label}" (effects (font (size 1.27 1.27)))) '
                    f'(number "{number}" (effects (font (size 1.27 1.27)))))')
    for side, x, angle in ((left, -width - G, 0), (right, width + G, 180)):
        for i, number in enumerate(side):
            if number:
                pin(number, x, half - (3 if sides else 2) * G - i * G, angle)
    for side, y, angle in (('top', half + G, 270), ('bottom', -half - G, 90)) if sides else ():
        for i, number in enumerate(sides[side]):
            if number:
                pin(number, (i - len(sides[side]) // 2) * G, y, angle)
    for supply in ('+5V', 'GND') if not sides else ():
        row = [n for n, v in table.items() if v[2] == 'power_in' and v[1] == supply]
        for i, number in enumerate(row):
            pin(number, (i - len(row) // 2) * 2 * G, half + G if supply == '+5V' else -half - G, 270 if supply == '+5V' else 90)
    assert len(ends) == len(table), (ref, set(map(str, table)) - set(ends))
    symbol = 'GAL_' + name if part.startswith('ATF22') else name.replace(' ', '_')
    font = '(effects (font (size 1.27 1.27)))'
    body = (f'(symbol "{{lib}}{symbol}" (pin_names (offset 1.016)) (in_bom yes) (on_board yes)\n'
            f'(property "Reference" "{re.sub(chr(92) + "d", "", ref)}" (at {num(-width)} {num(half + 1.27)} 0) {font})\n'
            f'(property "Value" "{part}" (at {num(-width)} {num(-half - 1.27)} 0) {font})\n'
            f'(property "Footprint" "{footprint}" (at 0 0 0) (effects (font (size 1.27 1.27)) hide))\n'
            f'(property "Datasheet" "" (at 0 0 0) (effects (font (size 1.27 1.27)) hide))\n'
            f'(symbol "{symbol}_0_1" (rectangle (start {num(-width)} {num(half)}) (end {num(width)} {num(-half)}) '
            f'(stroke (width 0.254) (type default)) (fill (type background)))\n'
            f'(text "{name}" (at 0 {num(0 if sides else half - 1.6)} 0) (effects (font (size {"3 3" if sides else "1.8 1.8"}) bold))))\n'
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
        grounds = sum(v[1] == 'GND' and v[2] == 'power_in' for v in table.values())
        self.symbol(f'{NAME}:{symbol}', ref, part, x, y, 0, footprint, ((-width, -half - 1.27 - (4 if grounds > 1 else 0), 'left'), (1.5 + (grounds - 1) // 2 * 2 * G, half + 1.8, 'left')),
                    True, sorted(ends, key=int))
        for number, (px, py, side) in ends.items():
            self.connect(table[int(number)][1], x + px, y - py, side)

    def bus(self, *points):
        """A thick line from point to point."""
        for (x1, y1), (x2, y2) in zip(points, points[1:]):
            self.count += 1
            self.add(f'(bus (pts (xy {num(x1)} {num(y1)}) (xy {num(x2)} {num(y2)})) (stroke (width 0.5) (type default)) (uuid {uid("bus", self.count)}))')

    def junction(self, x, y):
        self.count += 1
        self.add(f'(junction (at {num(x)} {num(y)}) (diameter 0) (color 0 0 0 0) (uuid {uid("junction", self.count)}))')

    def onto_bus(self, net, x, y, side, at, turn):
        """From a pin's end to a bus: a wire with the net's name on it, and a slanted piece. at: where the bus is, its y for a pin above or below
        and its x for one at the side. turn: which way the slant goes, along the bus."""
        dx, dy = {'left': (-1, 0), 'right': (1, 0), 'top': (0, -1), 'bottom': (0, 1)}[side]
        self.label(net, x + dx * G / 2, y + dy * G / 2, side)       # (clear of the pin's number)
        self.count += 1
        along = {'left': -1, 'right': 1, 'top': -1, 'bottom': 1}[side] * G
        if side in ('top', 'bottom'):
            self.wire(x, y, x, at - along)
            start, size = (x, at - along), (turn * G, along)
        else:
            self.wire(x, y, at - along, y)
            start, size = (at - along, y), (along, turn * G)
        self.add(f'(bus_entry (at {num(start[0])} {num(start[1])}) (size {num(size[0])} {num(size[1])}) (stroke (width 0) (type default)) (uuid {uid("entry", self.count)}))')

    def block(self, ref, x, y, buses, straight=()):
        """One of the eleven. buses: {the beginning of a net's name: (where its bus is, which way the slant goes)}. straight: nets whose pins at the sides are left
        open here. They come back as {(net, side): (x, y)}, and a wire goes from one chip to the next."""
        part, name, footprint, table, _ = design.CHIPS[ref]
        symbol, body, ends, half, width = chip_symbol(ref)
        self.library[f'{NAME}:{symbol}'] = (body.replace('{lib}', NAME + ':'), ends)
        self.symbol(f'{NAME}:{symbol}', ref, part, x, y, 0, footprint, ((0, -4.5, ''), (0, 4.5, '')), True, sorted(ends, key=int))
        open_ends, grounds = {}, []
        for number, (px, py, side) in ends.items():
            net, px, py = table[int(number)][1], x + px, y - py
            bus = buses.get(re.sub(r'\d+$', '', net or ''))
            if bus and net[-1].isdigit():
                self.onto_bus(net, px, py, side, *bus)
            elif net in straight and side in ('left', 'right'):
                open_ends[net, side] = (px, py)
            elif net == 'GND' and side == 'bottom':
                grounds.append((px, py))
            else:
                self.connect(net, px, py, side)
        grounds.sort()
        for i, (px, py) in enumerate(grounds):                  # those that stand side by side share one symbol
            self.wire(px, py, px, py + G)
            if i + 1 < len(grounds):
                self.wire(px, py + G, grounds[i + 1][0], py + G)
                if i:
                    self.junction(px, py + G)
            else:
                self.power('GND', px, py + G, 'bottom')
        return open_ends

    def finish(self, paper, what):
        """Write the schematic, the symbols that are not KiCad's, and where KiCad finds both those and our footprints."""
        title = (f'(title_block (title "{design.title}") (date "2027-01-01") (rev "{"6" if design.name == "computer" else "1"}") (company "Robb Bates")\n'
                 f'(comment 1 "{what}") (comment 2 "Drawn by tools/build_kicad.py"))')
        library = '\n'.join(text for text, _ in self.library.values())
        write(NAME + '.kicad_sch', f'(kicad_sch (version 20230121) (generator eeschema)\n(uuid {SHEET})\n{paper}\n{title}\n(lib_symbols\n{library}\n)\n'
              + '\n'.join(self.items) + '\n(sheet_instances (path "/" (page "1")))\n)\n')
        mine = '\n'.join(text.replace(NAME + ':', '', 1) for lib_id, (text, _) in self.library.items() if lib_id.startswith(NAME))
        write(NAME + '.kicad_sym', f'(kicad_symbol_lib (version 20220914) (generator kicad_symbol_editor)\n{mine}\n)\n')
        write('sym-lib-table', f'(sym_lib_table\n  (version 7)\n  (lib (name "{NAME}")(type "KiCad")(uri "${{KIPRJMOD}}/{NAME}.kicad_sym")(options "")(descr "Chips of this board"))\n)\n')
        write('fp-lib-table', '(fp_lib_table\n  (version 7)\n  (lib (name "vmh11")(type "KiCad")(uri "${KIPRJMOD}/../vmh11.pretty")(options "")(descr "The connectors at the edges, and the digits"))\n)\n')

    def straight(self, net, a, b):
        """One straight wire from chip to chip, with its name on it."""
        assert abs(a[1] - b[1]) < .01, (net, a, b)
        self.wire(*a, *b)
        self.label(net, min(a, b)[0] + G, a[1], 'right')

    def small(self, ref, x, y, rotation=0, fields=None, reach=G):
        """A part from KiCad's libraries. Rotation is anticlockwise, in degrees."""
        lib_id, value, footprint, table = design.SMALL[ref]
        ends = self.use(lib_id)
        self.symbol(lib_id, ref, value, x, y, rotation, footprint, fields, True, sorted(ends))
        turned = {0: lambda a, b: (a, b), 90: lambda a, b: (-b, a), 180: lambda a, b: (-a, -b), 270: lambda a, b: (b, -a)}[rotation]
        order = ['left', 'bottom', 'right', 'top']              # anticlockwise from the left
        for number, (px, py, side) in ends.items():
            qx, qy = turned(px, py)
            self.connect(table[int(number)], x + qx, y - qy, order[(order.index(side) + rotation // 90) % 4], reach, ref[0] == 'J')


def draw_computer():
    d = Drawing()
    g = lambda v: round(v / G) * G                              # keep to the 2.54 grid
    d.box(12, 270, 152, 396, 'POWER')
    d.box(156, 270, 292, 396, 'RESET AND CLOCKS')
    d.box(296, 270, 452, 396, 'SERIAL, AND THE SD CARD')
    d.box(456, 270, 580, 314, 'EXPANSION')
    d.box(456, 317, 580, 396, 'THE NEXT BOARD')
    d.box(12, 402, 234, 522, 'MMU: AN OPTION')
    d.box(238, 402, 466, 522, 'ROM BANK SWITCHES')
    # The eleven chips stand as in docs/block-diagram.md: ROM, PC, SEQ and CTL over the data bus, and RAM, MAR, the UART and the ALU under it
    upper, data, lower = g(80), g(139), g(198)
    far_up, far_down = g(34), g(242)                            # where the address buses run past a chip
    wide = lambda ref: chip_symbol(ref)[4] + G                  # from a chip's middle to the end of its pins at the side
    reach = 6 * G                                               # from there to a bus
    first = g(98)                                               # the buses between ROM and PC, and between RAM and MAR
    spot = {'U9': first - reach - wide('U9'), 'U1': first + reach + wide('U1'), 'U10': first - reach - wide('U10'), 'U7': first + reach + wide('U7')}
    pair = spot['U7'] + wide('U7') + 3 * G + reach + wide('U8')         # PCH and MARH, close behind PCL and MARL: a bus and the two wires fit between
    spot.update(U2=pair, U8=pair, U3=g(304), U11=g(304), U4=g(466), U5=g(428), U6=g(505))
    pch, marh = spot['U2'] - wide('U2') - reach, spot['U8'] - wide('U8') - reach
    uart = spot['U11'] - wide('U11') - reach
    edge = [12, first - 1.5, first + 1.5, uart - 1.5, uart + 1.5, g(360), g(363), 580]
    for n, title in enumerate(('ROM', 'PC', 'SEQUENCER (SEQ)', 'CONTROL (CTL)')):
        d.box(edge[2 * n], 24, edge[2 * n + 1], data - 4, title)
    for n, title in enumerate(('RAM', 'MAR', 'UART', 'ALU')):
        d.box(edge[2 * n], data + 4, edge[2 * n + 1], 262, title)
    down, up = (data, 1), (data, 1)
    left = d.block('U9', spot['U9'], upper, {'D': down, 'PC': (first, -1)})
    left = d.block('U1', spot['U1'], upper, {'D': down, 'PC': (first, -1)}, ('P4', 'PCC'))
    right = d.block('U2', spot['U2'], upper, {'D': down, 'PC': (pch, -1)}, ('P4', 'PCC'))
    for net in ('P4', 'PCC'):
        d.straight(net, left[net, 'right'], right[net, 'left'])
    left = d.block('U3', spot['U3'], upper, {'D': down}, run('S', 0, 5))
    right = d.block('U4', spot['U4'], upper, {}, run('S', 0, 5))
    for net in run('S', 0, 5):
        d.straight(net, left[net, 'right'], right[net, 'left'])
    d.block('U10', spot['U10'], lower, {'D': up, 'A': (first, 1)})
    left = d.block('U7', spot['U7'], lower, {'D': up, 'A': (first, 1)}, ('CARRY', 'H5X'))
    right = d.block('U8', spot['U8'], lower, {'D': up, 'A': (marh, 1)}, ('CARRY', 'H5X', 'IO'))
    for net in ('CARRY', 'H5X'):
        d.straight(net, left[net, 'right'], right[net, 'left'])
    left = right
    right = d.block('U11', spot['U11'], lower, {'D': up, 'A': (uart, 1)}, ('IO',))
    d.straight('IO', left['IO', 'right'], right['IO', 'left'])
    left = d.block('U5', spot['U5'], lower, {'D': up}, ('C4', 'ZL', 'CY'))
    right = d.block('U6', spot['U6'], lower, {'D': up}, ('C4', 'ZL', 'CY'))
    for net in ('C4', 'ZL', 'CY'):
        d.straight(net, left[net, 'right'], right[net, 'left'])
    # the buses themselves
    d.bus((14, data), (580, data))
    d.label('D[0..7]', g(338), data, 'right')
    d.text('8-BIT DATA BUS', g(362), data - 0.8, 2, True)
    row = lambda y, n: y - 8 * G + n * G                        # where row n of a chip's sides is
    d.bus((first, row(upper, 13)), (first, far_up), (pch, far_up), (pch, row(upper, 5)))
    d.label('PC[0..13]', first + 2 * G, far_up, 'right')
    d.bus((first, row(lower, 0)), (first, far_down), (marh, far_down), (uart, far_down), (uart, row(lower, 4)))
    d.bus((marh, row(lower, 4)), (marh, far_down))
    d.junction(marh, far_down)
    d.label('A[0..15]', first + 2 * G, far_down, 'right')
    # power
    d.small('J1', g(32), g(296), 0, ((0, -8, ''), (0, 8, '')))
    d.small('F1', g(70), g(290), 90, ((0, -4, ''), (0, 4, '')))
    d.small('D1', g(92), g(296), 270, beside(3))
    d.small('C15', g(112), g(296), 0, beside(3))
    d.small('R2', g(130), g(289.5), 0, beside())
    d.small('D2', g(130), g(317.5), 90, ((-4, 0, ''), (5, 0, '')))
    for i in range(len(design.DECOUPLES)):
        x, y = g(24 + (i % 7) * 18), g(342 + (i // 7) * 26)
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
    d.small('Q1', g(262), g(352), 0, ((5.5, -1.3, 'left'), (5.5, 1.3, 'left')))
    for n, ref in enumerate(('SW6', 'SW5', 'SW4', 'SW3', 'SW2')):
        d.small(ref, g(262), g(418 + 17 * n), 0, ((0, -6, ''), (0, 6, '')))
    d.small('SW7', g(326), g(440), 0, ((0, -10, ''), (0, 10, '')))
    d.small('RN3', g(376), g(440), 0, ((0, -6.5, ''), (0, -4.2, '')))
    d.small('RN2', g(430), g(440), 0, ((0, -6.5, ''), (0, -4.2, '')))
    d.text('Five toggles, or the DIP switch in the same place. A switch at +5V counts what it says: +16, +8, +4, +2, +1.\n'
           'Hold RESET, set them, let go. With none fitted, RN2 chooses ROM bank 0.\n'
           'RN3 lets the MMU overrule them: a program can then go to another ROM bank,\nand RESET goes back to the one that the switches say.', 300, 508, 1.5)
    # the MMU, and what stands in for it
    d.chip('U13', g(70), g(452))
    d.small('JP4', g(142), g(424), 0, ((1.27, -6, ''), (1.27, 7.5, '')))
    d.small('J6', g(142), g(458), 0, ((1.27, -8.5, ''), (1.27, 10, '')))
    d.text('Without U13: fit all three jumpers of JP4, and RN1 and RN2 hold the RAM\'s top lines. With it: none.\nA 128K RAM (AS6C1008) and a 512K one (AS6C4008) both fit U10, with or without U13.\n'
           'J6 programs U13 where it sits. gal/cpld/mmu.v says what it does.', 120, 508, 1.5)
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
    d.small('RN1', g(410), g(350), 0, ((13, -1.3, 'left'), (13, 1.3, 'left')))
    d.text('J2 fits a TTL-232R-5V cable, black wire on pin 1. Fit CABLE POWER only with low-power GALs,\n'
           'a 6.144 MHz clock and no other supply. FLOW CONTROL: fit both jumpers, 1-2 and 3-4.\n'
           'J3 fits the common micro SD module: GND, VCC, MISO, MOSI, SCK, CS. It must be one for 5 V.', 300, 392, 1.5)
    # expansion
    d.small('J4', g(484), g(294), 0, ((1.27, -17, ''), (1.27, 18, '')))
    d.small('J5', g(484), g(350), 0, ((1.27, -17, ''), (1.27, 18, '')))
    d.text('J5 is J4 once more, as pads on the edge:\ntwelve above and twelve below. A straight\n2 x 12 header lies over the edge, and the\nnext board is soldered to its other side.', 514, 345, 1.5)
    d.small('TP1', g(366), g(369), 180, ((-3, -3, ''), (-3, 3, '')))
    d.small('JP3', g(530), g(280), 0, ((3, -1.3, 'left'), (3, 1.3, 'left')))
    d.small('R8', g(546), g(290), 90, ((0, -3, ''), (0, 3, '')))
    d.text('A chip here is at $FEF0 to $FEF7: IO high and A3 low.\nWIDE IO stays off. It is for GALs that make IO\n32 addresses wide.', 508, 304.5, 1.5)
    for i, ref in enumerate(design.HOLES):
        d.use('Mechanical:MountingHole')
        d.symbol('Mechanical:MountingHole', ref, 'M3', g(515 + i * 16), g(309), 0, 'MountingHole:MountingHole_3.2mm_M3', ((4, -1, ''), (4, 1.5, '')), numbers=[])
    d.finish('(paper "User" 594 546)', 'Virtual Machine Hybrid: Von Neumann, Move, Harvard, on 11 chips')


def beside(dx=2.5):
    """Where the name and the value of an upright part go."""
    return (dx, -1.3, 'left'), (dx, 1.3, 'left')


def holes(d, x, y):
    for i, ref in enumerate(design.HOLES):
        d.use('Mechanical:MountingHole')
        size = '2.7mm_M2.5' if design.name == 'keypad' else '3.2mm_M3'
        d.symbol('Mechanical:MountingHole', ref, size.split('_')[1], x + 16 * i, y, 0, 'MountingHole:MountingHole_' + size, ((4, -1, ''), (4, 1.5, '')), numbers=[])


def flags(d, x, y):
    """They tell KiCad's rules check that power comes in here."""
    for n, net in enumerate(('+5V', 'GND')):
        d.use('power:PWR_FLAG')
        d.symbol('power:PWR_FLAG', f'#FLG{n + 1}', 'PWR_FLAG', x + 12 * n, y, 0, fields=((0, 0, ''), (0, -4, '')), numbers=['1'])
        d.wire(x + 12 * n, y, x + 12 * n, y + G)
        d.power(net, x + 12 * n, y + G, 'bottom')


def draw_slots():
    d = Drawing()
    g = lambda v: round(v / G) * G
    header = ((1.27, -17, ''), (1.27, 18, ''))
    d.box(12, 14, 104, 120, 'FROM THE COMPUTER')
    d.box(108, 14, 408, 120, 'FIVE SLOTS, AND ONWARD')
    d.box(12, 124, 148, 284, 'WHICH SLOT, AND THE TIMER')
    d.box(152, 124, 300, 284, 'BUFFERS')
    d.box(304, 124, 408, 250, 'POWER')
    d.small('J1', g(56), g(60), 0, header)
    d.text('Pads on the left edge. A straight 2 x 12 header\nlies over this edge and the computer\'s, and is\nsoldered to both.', 16, 114, 1.5)
    for i in range(6):
        d.small(f'J{2 + i}', g(136 + 48.3 * i), g(60), 0, header)
    d.text('A slot is as J4 on the computer, but that pin 14 is high for this slot alone. So a card made for J4 fits every slot.\n'
           'J7 is pads on the right edge: a second board of slots, or the display board, goes on there.', 112, 112, 1.5)
    d.chip('U1', g(62), g(188))
    d.small('J8', g(124), g(150), 0, ((1.27, -8.5, ''), (1.27, 10, '')))
    d.small('R2', g(124), g(178), 0, beside())
    d.small('JP4', g(120), g(206), 0, ((3, -1.3, 'left'), (3, 1.3, 'left')))
    d.small('R1', g(124), g(226), 0, beside())
    d.small('JP3', g(120), g(246), 0, ((3, -1.3, 'left'), (3, 1.3, 'left')))
    d.text('JP4, SECOND BOARD: its slots are 6 to 10, and its timer is off.\nJP3 only without U1: then slot 1 is what J4 is, and the other four are never chosen.\n'
           'J8 programs U1 where it sits. gal/cpld/slots.v says what it does.', 16, 280, 1.5)
    d.chip('U2', g(186), g(160))
    d.small('JP1', g(246), g(160), 0, ((1.27, -12, ''), (1.27, 13, '')))
    d.chip('U3', g(186), g(224))
    d.small('JP2', g(246), g(224), 0, ((1.27, -12, ''), (1.27, 13, '')))
    d.small('RN1', g(282), g(190), 0, ((0, 17, ''), (0, 19.5, '')))
    d.text('U2 needs U1, which turns it round. Without U2 or U3: eight jumpers on the header beside it, or eight wires.', 156, 280, 1.5)
    for i in range(4):
        d.small(f'C{i + 1}', g(316 + 20 * i), g(150), 0, beside())
        d.text(design.DECOUPLES[f'C{i + 1}'], g(316 + 20 * i) + 2.5, 155, 1.2)
    d.small('C5', g(316), g(180), 0, beside(3))
    d.small('J9', g(356), g(180), 0, ((3, -1.3, 'left'), (3, 1.3, 'left')))
    flags(d, g(384), g(178))
    holes(d, g(320), g(212))
    d.text('J9 gives 5 V to a hungry card\'s own wires. It is no second way in for power.', 308, 245, 1.5)
    d.finish('(paper "A3")', 'An option: five slots, a timer of 60, 64 or 100 ticks a second, and bus buffers')


def draw_display():
    d = Drawing()
    g = lambda v: round(v / G) * G
    header, keys = ((1.27, -17, ''), (1.27, 18, '')), ((1.27, -11, ''), (1.27, 13, ''))
    d.box(12, 14, 120, 120, 'FROM THE COMPUTER')
    d.box(124, 14, 280, 120, 'THE PANEL\'S TWO CHIPS')
    d.box(284, 14, 408, 120, 'EIGHT DIGITS')
    d.box(12, 124, 120, 240, 'TO THE KEYPAD')
    d.box(124, 124, 300, 284, 'SIXTEEN LAMPS')
    d.box(304, 124, 408, 250, 'POWER')
    d.small('J1', g(40), g(60), 0, header)
    d.small('J2', g(92), g(60), 0, header)
    d.text('J1 is pads on the left edge, and J2 is the same by a flat cable. Use one of them.\nWith a slots board, this board goes behind it.', 16, 112, 1.5)
    d.chip('U1', g(156), g(62))
    for i in range(3):
        d.small(f'R{i + 1}', g(192 + 10 * i), g(98), 0, beside(1.5))
    d.chip('U2', g(238), g(62))
    d.chip('U3', g(318), g(60))
    d.chip('U4', g(376), g(60))
    d.small('J3', g(40), g(170), 0, keys)
    d.small('J4', g(92), g(170), 0, keys)
    d.text('J3 is pads on the lower edge, and J4 is the same by a flat cable. Use one of them.', 16, 232, 1.5)
    for i in range(16):
        d.small(f'D{i + 1}', g(140 + 20 * (i % 8)), g(160 + 56 * (i // 8)), 90, ((-3.5, 0, ''), (4, 0, '')))
    d.text('Two at each digit: the first row is on SEG9, and the second on SEG10.', 128, 280, 1.5)
    for i in range(3):
        d.small(f'C{i + 1}', g(316 + 20 * i), g(150), 0, beside())
        d.text(design.DECOUPLES[f'C{i + 1}'], g(316 + 20 * i) + 2.5, 155, 1.2)
    d.small('C4', g(376), g(150), 0, beside(3))
    flags(d, g(320), g(182))
    holes(d, g(320), g(212))
    d.finish('(paper "A3")', 'An option: eight digits and sixteen lamps, and the chips for them and the keypad')


def draw_keypad():
    d = Drawing()
    g = lambda v: round(v / G) * G
    keys = ((1.27, -11, ''), (1.27, 13, ''))
    d.box(12, 14, 300, 250, 'THE KEYS, AS THEY LIE')
    d.box(304, 14, 408, 250, 'TO THE DISPLAY BOARD')
    for i, cap in enumerate(kicad_boards.CAPS):
        x, y = g(42 + 56 * (i % 5)), g(40 + 44 * (i // 5))
        if cap == 'RST':
            d.small('SW25', x, y, 0, ((0, -5, ''), (0, 4, '')))
            continue
        n = kicad_boards.NUMBER[cap] + 1
        d.small(f'SW{n}', x, y, 0, ((0, -5, ''), (0, 4, '')))
        d.small(f'D{n}', x, y + 7 * G, 0, ((0, -3, ''), (0, 3.5, '')))
    d.small('J1', g(334), g(60), 0, keys)
    d.small('J2', g(384), g(60), 0, keys)
    d.text('J1 is pads on the upper edge, and J2 is the same\nby a flat cable. Use one of them.\n\nRST is a real reset: it joins /RST to ground.\n'
           'Each of the others is between a scan line, KS1 to KS8,\nand one of K1 to K3. docs/panel.md has their numbers.', 308, 112, 1.5)
    holes(d, g(320), g(180))
    d.finish('(paper "A3")', 'An option: 16 hex digits, eight commands, and RESET')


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
                         + [{'netclass': 'Clock', 'pattern': p} for p in ('/CLK', '/CLKD', '/CLKD_OUT', '/CLKD_EXT', '/BCLKD', '/UCLK', '/~{WR}', '/~{BWR}')]},
        'schematic': {'meta': {'version': 1}}, 'sheets': [[SHEET, '']], 'text_variables': {}}
    write(NAME + '.kicad_pro', json.dumps(data, indent=2) + '\n')


DRAW = {'computer': draw_computer, 'slots': draw_slots, 'display': draw_display, 'keypad': draw_keypad}


if __name__ == '__main__':
    names = [n for n in DRAW if n in sys.argv] or list(DRAW)
    if '--board' in sys.argv and not set(names) & set(sys.argv):
        raise SystemExit('which board? It is made from nothing, and what has been placed and routed on it is lost')
    for name in names:
        select(name)
        design.check()
        DRAW[name]()
        project()
        print(name + ': schematic, symbols and project written')
        if '--board' in sys.argv:
            import build_board
            build_board.build(design, NAME, HERE, uid)
            project()                       # KiCad's module writes settings of its own over ours
