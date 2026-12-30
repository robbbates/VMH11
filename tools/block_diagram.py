#!/usr/bin/env python3
"""Draws docs/block-diagram.svg: the machine as blocks on one bus.

    python3 tools/block_diagram.py

Change a block, a line or a word in the tables below, and run it again. x and y are in the picture's own units, from its
top left corner. docs/block-diagram.md shows the picture, with what goes with it."""
import os
from html import escape

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'docs', 'block-diagram.svg')
WIDTH, HEIGHT = 1212, 660
TALKS, LISTENS, NEVER = ('#e9defa', '#7a4fc0'), ('#d9f2e0', '#2f8f55'), ('#e6e8ee', '#7a8194')     # a block's fill, its edge
INK = '#1b2030'

# name, x, y, width, colours, the lines of text under the name. Every block is 112 high
BLOCKS = [
    ('PC', 20, 92, 220, LISTENS, ['2 × 22V10, 14 bits', 'Remembers the last byte:', "a jump's page"]),
    ('ROM', 384, 92, 180, TALKS, ['Flash, 16K', 'Five toggles pick', '1 of 32 ROM banks']),
    ('Sequencer (SEQ)', 660, 92, 170, LISTENS, ['1 × 22V10', '6 bits of step,', '3 of function']),
    ('Control (CTL)', 932, 92, 260, NEVER, ['1 × 22V10', 'Step in, control lines out.', 'It remembers nothing']),
    ('ALU', 20, 364, 240, TALKS, ['2 × 22V10, 4 bits each', 'Holds A and the carry']),
    ('RAM', 308, 364, 160, TALKS, ['64K, less the', '16 bytes of IO']),
    ('MAR', 618, 364, 240, LISTENS, ['2 × 22V10, 16 bits', 'Counts up', 'IO: on for $FEF0 to $FEFF']),
    ('UART', 992, 364, 200, TALKS, ['TL16C550C', '$FEF8 to $FEFF', 'Its spare pins: the SD card']),
]
BUS = (20, 268, 1172, 32)
TOP, BOTTOM = 268, 300                                      # the bus's edges

# from (x, y) to (x, y), what is written on it, and whether it points both ways
WIDE = [
    ((240, 148), (384, 148), '14-bit address', False), ((830, 148), (932, 148), 'S5–S0', False),
    ((618, 420), (468, 420), 'A15–A0, IO', False), ((858, 420), (992, 420), 'IO, A3–A0', False),
    ((130, TOP), (130, 204), '', False), ((474, 204), (474, TOP), '', False), ((745, TOP), (745, 204), '', False),
    ((140, 364), (140, BOTTOM), '', True), ((388, 364), (388, BOTTOM), '', True), ((738, BOTTOM), (738, 364), '', False),
    ((1092, 364), (1092, BOTTOM), '', True),
]
# the control lines: x, the name, and 'in' or 'out'. Those of the upper row are above it, those of the lower row below it
ABOVE = [(58, 'PC_LD', 'in'), (129, 'P5, S1', 'in'), (200, '/ROM_OE', 'in'), (474, '/ROM_OE', 'in'), (680, 'P5, S1', 'out'), (745, 'F2–F0, S0', 'out'),
         (812, 'INTR, /IRQ', 'in'), (960, 'T', 'in'), (1020, '/RST', 'in'), (1120, '9 lines, CLKD', 'out')]
BELOW = [(50, '/A_OE', 'in'), (105, 'A_LD', 'in'), (172, 'F2–F0, S0', 'in'), (236, 'T', 'out'), (348, '/RD', 'in'), (428, '/WR', 'in'),
         (654, 'MARL_LD', 'in'), (738, 'MARH_LD', 'in'), (822, 'MAR_CNT', 'in'), (1044, '/RD', 'in'), (1140, '/WR', 'in')]


def text(x, y, words, size=14, anchor='middle', bold=False):
    return f'<text x="{x}" y="{y}" font-size="{size}" text-anchor="{anchor}"{" font-weight=" + chr(34) + "700" + chr(34) if bold else ""}>{escape(words)}</text>'


def line(a, b, width=1.5, both=False):
    return (f'<line x1="{a[0]}" y1="{a[1]}" x2="{b[0]}" y2="{b[1]}" stroke="{INK}" stroke-width="{width}" marker-end="url(#head)"'
            + (' marker-start="url(#head)"' if both else '') + '/>')


def main():
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {WIDTH} {HEIGHT}" font-family="Segoe UI, Helvetica, Arial, sans-serif" fill="{INK}">',
           '<title>VMH11: its blocks, and the bus between them</title>',
           f'<defs><marker id="head" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="10" markerHeight="10" markerUnits="userSpaceOnUse" orient="auto-start-reverse"><path d="M0 0L10 5L0 10z" fill="{INK}"/></marker></defs>',
           f'<rect width="{WIDTH}" height="{HEIGHT}" fill="#ffffff"/>']
    x, y, w, h = BUS
    out.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#ffffff" stroke="{INK}" stroke-width="2"/>')
    out.append(text(x + w // 2, y + 21, '8-bit data bus', 15, bold=True))
    for name, x, y, w, (fill, edge), lines in BLOCKS:
        out.append(f'<rect x="{x}" y="{y}" width="{w}" height="112" rx="10" fill="{fill}" stroke="{edge}" stroke-width="1.5"/>')
        first = y + 56 - 10 * len(lines) + 4
        out.append(text(x + w // 2, first, name, 17, bold=True))
        out += [text(x + w // 2, first + 21 * (i + 1), words) for i, words in enumerate(lines)]
    for a, b, words, both in WIDE:
        out.append(line(a, b, 2.5, both))
        if words:
            out.append(text((a[0] + b[0]) // 2, a[1] - 9, words, 13))
    for x, name, way in ABOVE:
        out.append(line((x, 46), (x, 92)) if way == 'in' else line((x, 92), (x, 46)))
        out.append(text(x, 38, name, 12))
    for x, name, way in BELOW:
        out.append(line((x, 522), (x, 476)) if way == 'in' else line((x, 476), (x, 522)))
        out.append(text(x, 538, name, 12))
    for x, (fill, edge), words in ((20, TALKS, 'Can talk on the bus'), (250, LISTENS, 'Only listens'), (430, NEVER, 'Never on the bus')):
        out.append(f'<rect x="{x}" y="592" width="22" height="22" rx="4" fill="{fill}" stroke="{edge}" stroke-width="1.5"/>')
        out.append(text(x + 32, 608, words, 14, 'start'))
    out.append(text(640, 608, '/ in front of a name: on when it is low. Clock and power are not drawn', 14, 'start'))
    with open(OUT, 'w', encoding='utf-8') as f:
        f.write('\n'.join(out + ['</svg>']) + '\n')
    print('docs/block-diagram.svg')


if __name__ == '__main__':
    main()
