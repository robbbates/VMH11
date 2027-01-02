#!/usr/bin/env python3
"""Where each pin is, on the side of the board that is soldered: read from kicad/computer/vmh11-computer.kicad_pcb.

    python3 tools/pads.py               a map of the underside of U9 and of U11, for docs/power-up.md
    python3 tools/pads.py U9            one of them, with the wire on each pin too

A PLCC socket's holes are in two rows on each side, and its numbers go to and fro between them. So which pad is
pin 20 can't be counted off, and which two pads a drop of solder can join isn't pin n and pin n + 1.
"""
import math
import os
import re
import sys

import kicad_design

BOARD = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'kicad', 'computer', 'vmh11-computer.kicad_pcb')
PITCH = 2.54


def pads(ref):
    """{pin: (x, y)} in steps of 2.54 mm, as seen from above, x to the right and y down."""
    for part in re.split(r'\n\s*\(footprint ', open(BOARD).read())[1:]:
        if re.search(rf'"Reference" "{ref}"|\(fp_text reference "?{ref}"?[ \n]', part):
            break
    else:
        raise SystemExit(f'{ref} is not on the board')
    turn = math.radians(float((re.search(r'\(at ([^)]*)\)', part)[1].split() + ['0', '0'])[2]))
    out = {}
    for pin, x, y in re.findall(r'\(pad "(\d+)" thru_hole \w+[^\n]*?\n?\s*\(at (\S+) ([^ )]+)', part):
        x, y = float(x) / PITCH, float(y) / PITCH
        out[int(pin)] = round(x * math.cos(turn) + y * math.sin(turn)), round(y * math.cos(turn) - x * math.sin(turn))
    left, top = min(x for x, _ in out.values()), min(y for _, y in out.values())
    return {pin: (x - left, y - top) for pin, (x, y) in out.items()}


def neighbours(ref):
    """Every two pins whose pads are 2.54 mm apart: what a drop of solder can join."""
    where = pads(ref)
    return sorted((a, b) for a in where for b in where
                  if a < b and abs(where[a][0] - where[b][0]) + abs(where[a][1] - where[b][1]) == 1)


def underside(ref, names=False):
    """The pads, as he sees them when the board is turned over like the page of a book: left and right change places."""
    where = pads(ref)
    across, down = max(x for x, _ in where.values()), max(y for _, y in where.values())
    pin_at = {(across - x, y): pin for pin, (x, y) in where.items()}
    nets = {pin: (net or '-').strip('~{}') if names else '' for pin, (_, net, _) in kicad_design.CHIPS[ref][3].items()}
    cell = lambda at: (f'{pin_at[at]:>2} {nets[pin_at[at]]}' if names else f'{pin_at[at]:>2}') if at in pin_at else ''
    width = max(len(cell(at)) for at in pin_at) + 2
    return '\n'.join(''.join(cell((x, y)).ljust(width) for x in range(across + 1)).rstrip() for y in range(down + 1))


if __name__ == '__main__':
    for ref in sys.argv[1:] or ['U9', 'U11']:
        print(f'{ref}, {kicad_design.CHIPS[ref][1]}: the solder side, turned over like a page, with the top of the board still at the top\n')
        print(underside(ref, True), '\n')
