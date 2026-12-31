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
    ('ROM', 20, 92, 214, TALKS, ['Flash, 16K', 'Five toggles pick', '1 of 32 ROM banks']),
    ('PC', 339, 92, 214, LISTENS, ['2 × 22V10, 14 bits', 'Remembers the last byte:', "a jump's page"]),
    ('Sequencer (SEQ)', 659, 92, 214, LISTENS, ['1 × 22V10', '6 bits of step,', '3 of function']),
    ('Control (CTL)', 978, 92, 214, NEVER, ['1 × 22V10', 'Step in, control lines out.', 'It remembers nothing']),
    ('RAM', 20, 364, 214, TALKS, ['64K, less the', '16 bytes of IO']),
    ('MAR', 339, 364, 214, LISTENS, ['2 × 22V10, 16 bits', 'Counts up', 'IO: on for $FEF0 to $FEFF']),
    ('UART', 659, 364, 214, TALKS, ['TL16C550C', '$FEF8 to $FEFF', 'Its spare pins: the SD card']),
    ('ALU', 978, 364, 214, TALKS, ['2 × 22V10, 4 bits each', 'Holds A and the carry']),
]
BUS = (20, 268, 1172, 32)
TOP, BOTTOM = 268, 300                                      # the bus's edges

# from (x, y) to (x, y), what is written on it, and whether it points both ways
WIDE = [
    ((339, 148), (234, 148), '14-bit address', False), ((873, 148), (978, 148), 'S5–S0', False),
    ((339, 420), (234, 420), 'A15–A0, IO', False), ((553, 420), (659, 420), 'IO, A3–A0', False),
    ((127, 204), (127, TOP), '', False), ((446, TOP), (446, 204), '', False), ((766, TOP), (766, 204), '', False),
    ((127, 364), (127, BOTTOM), '', True), ((446, BOTTOM), (446, 364), '', False), ((766, 364), (766, BOTTOM), '', True),
    ((1085, 364), (1085, BOTTOM), '', True),
]
# the control lines: x, the name, and 'in' or 'out'. Those of the upper row are above it, those of the lower row below it
ABOVE = [(127, '/ROM_OE', 'in'), (376, 'PC_LD', 'in'), (446, 'P5, S1', 'in'), (520, '/ROM_OE, /RD', 'in'), (690, 'P5, S1', 'out'), (762, 'F2–F0, S0', 'out'),
         (838, 'INTR, /IRQ', 'in'), (1008, 'T', 'in'), (1060, '/RST', 'in'), (1140, '9 lines, CLKD', 'out')]
BELOW = [(80, '/RD', 'in'), (174, '/WR', 'in'), (374, 'MARL_LD', 'in'), (446, 'MARH_LD', 'in'), (518, 'MAR_CNT', 'in'), (719, '/RD', 'in'), (813, '/WR', 'in'),
         (1000, '/A_OE', 'in'), (1051, 'A_LD', 'in'), (1114, 'F2–F0, S0', 'in'), (1172, 'T', 'out')]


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
