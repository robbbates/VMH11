#!/usr/bin/env python3
"""The footprints that KiCad's own libraries do not have: kicad/vmh11.pretty.

    python3 tools/build_footprints.py

AN EDGE CONNECTOR joins two boards side by side. It is pads on both faces at the edge of each board. A straight two-row pin header lies over the edges, one row above and one below:
its short pins are soldered to one board and its long ones to the other, and its plastic, 0.1 inch, stands between them. Boards of 3.90 inches are then exactly 4.00 apart.
Odd pins are on the front and even ones on the back. Left and Right are mirror images, and pin 1 is at the top of both, so that a Right of one board fits the Left of the next.
For a lower edge turn a Left by 90 degrees, and for an upper edge a Right: then pin 1 is at the left of both.
"""
import os

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'kicad', 'vmh11.pretty')
LONG, WIDE, BACK = 3.5, 1.7, 0.5                # a pad, and how far it stays back from the edge


def text(kind, words, x, y, layer, size=1, hide=''):
    return f'  (fp_text {kind} "{words}" (at {x:g} {y:g}) (layer "{layer}"){hide} (effects (font (size {size} {size}) (thickness {size * .15:g}))))'


def line(x1, y1, x2, y2, layer, width):
    return f'  (fp_line (start {x1:g} {y1:g}) (end {x2:g} {y2:g}) (stroke (width {width}) (type solid)) (layer "{layer}"))'


def box(x1, y1, x2, y2, layer, width):
    return [line(x1, y1, x2, y1, layer, width), line(x2, y1, x2, y2, layer, width), line(x2, y2, x1, y2, layer, width), line(x1, y2, x1, y1, layer, width)]


def write(name, what, kind, lines):
    os.makedirs(HERE, exist_ok=True)
    with open(os.path.join(HERE, name + '.kicad_mod'), 'w') as f:
        f.write(f'(footprint "{name}" (version 20221018) (generator build_footprints)\n  (layer "F.Cu")\n  (descr "{what}")\n  (attr {kind})\n' + '\n'.join(lines) + '\n)\n')


def edge(rows, side):
    """(0, 0) is the middle of the connector, on the board's edge."""
    into = -1 if side == 'Right' else 1         # the way into the board
    half = rows * 2.54 / 2
    out = [text('reference', 'REF**', into * 6, 0, 'F.SilkS'), text('value', f'Edge_2x{rows:02d}_{side}', into * 8, 0, 'F.Fab')]
    out += [text('user', '1', into * 5, -half + 1.27, 'F.SilkS'), text('user', '2', into * 5, -half + 1.27, 'B.SilkS').replace('(thickness 0.15))', '(thickness 0.15)) (justify mirror)')]
    out += [line(0, -half, 0, half, 'Dwgs.User', 0.1)] + box(0, -half - .25, into * (BACK + LONG + .25), half + .25, 'F.CrtYd', 0.05) + box(0, -half - .25, into * (BACK + LONG + .25), half + .25, 'B.CrtYd', 0.05)
    for i in range(rows):
        for n, face in ((2 * i + 1, 'F'), (2 * i + 2, 'B')):
            out.append(f'  (pad "{n}" smd rect (at {into * (BACK + LONG / 2):g} {(i - (rows - 1) / 2) * 2.54:g}) (size {LONG} {WIDE}) (layers "{face}.Cu" "{face}.Mask"))')
    write(f'Edge_2x{rows:02d}_{side}', f'Pads at the {side.lower()} edge of a board, for a 2 x {rows} pin header that lies over the edge. Origin: the middle, on the edge', 'smd exclude_from_pos_files exclude_from_bom', out)


def digits():
    """Four digits of 0.36 inch in one body, 30 x 14 mm: 3641AS, KW4-361ASA and others. Pins 1 to 6 are below, from the left, and 7 to 12 above, from the right."""
    out = [text('reference', 'REF**', 0, -8, 'F.SilkS'), text('value', 'Digits_4x0.36in', 0, 8, 'F.Fab')]
    out += box(-15.1, -7.1, 15.1, 7.1, 'F.SilkS', 0.12) + box(-15, -7, 15, 7, 'F.Fab', 0.1) + box(-15.35, -7.35, 15.35, 7.35, 'F.CrtYd', 0.05) + [text('user', '1', -8.3, 5.08, 'F.SilkS')]
    for n in range(1, 13):
        x, y = (-6.35 + 2.54 * (n - 1), 5.08) if n < 7 else (6.35 - 2.54 * (n - 7), -5.08)
        out.append(f'  (pad "{n}" thru_hole {"rect" if n == 1 else "circle"} (at {x:g} {y:g}) (size 1.6 1.6) (drill 0.8) (layers "*.Cu" "*.Mask"))')
    write('Digits_4x0.36in', 'Four 7-segment digits of 0.36 inch, 12 pins in two rows 10.16 mm apart', 'through_hole', out)


if __name__ == '__main__':
    for rows in (12, 8):
        for side in ('Left', 'Right'):
            edge(rows, side)
    digits()
    print('footprints written')
