#!/usr/bin/env python3
"""The two board outlines for a Serpac 17S box: the computer's, and a panel board under the sloped lid.

    python3 tools/box_outline.py                        kicad/serpac-17s.kicad_pcb: the two outlines, and nothing else
    python3 tools/box_outline.py kicad/vmh11.kicad_pcb  the same two in place of that board's outline. No part moves
                                                        but H1 to H4, which go to four of the box's own bosses.
                                                        tools/build_board.py does this for every new board

Close KiCad first. Needs KiCad's own Python module, pcbnew.

Every number is from Serpac's drawing of the 17S (7/29/2014, all +/- 0.010 inch), in inches, but where it says
otherwise. Both boards are seen from above, with the box's low front at the bottom of the screen.
"""
import math
import os
import sys

import pcbnew

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
LIBRARY = '/usr/share/kicad/footprints/MountingHole.pretty'
INCH = 25.4

# The posts. Six long ones take the screws that hold the box together, eight short ones on the floor carry the
# computer, and eight under the lid carry the panel. All 22 stand on the same two lines, 4.12 apart.
APART = 4.12 / 2
SCREWS = (-3.06, 0, 3.06)
BOSSES = (-2.25, -0.625, 0.625, 2.25)
SPARE = 0.5                                     # mm of air around a screw post

# The lid is at 12 degrees and its posts are upright. So on the panel the two lines are 4.12 / cos 12 = 4.21 apart,
# a round post makes a hole that is a little long, and halfway through the board it is 0.17 mm nearer the front.
TILT = math.radians(12)
THICK = 1.6                                     # mm, a board
LEAN = THICK / 2 * math.tan(TILT)

COMPUTER = dict(
    name='COMPUTER', centre=(76.5, 57.5),
    half=168.4 / 2,                             # mm. Robb measured 6.65 x 4.65 as the most that goes in. This is
    back=117.6 / 2, front=117.6 / 2,            # 6.63 x 4.63, which is also what the drawing gives at the bosses' height
    line=APART * INCH, lean=0,
    post=0.32 / 2 * INCH, cut=0.32 / 2 * INCH + SPARE, hole='MountingHole_3.2mm_M3')
PANEL = dict(
    name='PANEL', centre=(262.3, 57.5),
    half=163.2 / 2,                             # mm. The ends of the lid lean in, and at the back there is 6.47 inch of room
    back=APART / math.cos(TILT) * INCH + 2.9,   # the back wall is right behind the posts: 3.27 mm from their middle
    front=APART / math.cos(TILT) * INCH + 5.0,  # at the front there are 6.3 mm
    line=APART / math.cos(TILT) * INCH, lean=LEAN,
    post=0.25 / 2 * INCH, cut=0.25 / 2 * INCH / math.cos(TILT) + LEAN + SPARE, hole='MountingHole_3.7mm')


def point(x, y):
    return pcbnew.VECTOR2I(pcbnew.FromMM(round(x, 4)), pcbnew.FromMM(round(y, 4)))


class Drawer:
    def __init__(self, board, spec):
        self.board, self.spec = board, spec
        self.x, self.y = spec['centre']

    def shape(self, kind, layer, width):
        s = pcbnew.PCB_SHAPE(self.board, kind)
        s.SetLayer(layer)
        s.SetWidth(pcbnew.FromMM(width))
        self.board.Add(s)
        return s

    def line(self, a, b, layer=pcbnew.Edge_Cuts, width=0.1):
        s = self.shape(pcbnew.SHAPE_T_SEGMENT, layer, width)
        s.SetStart(point(self.x + a[0], self.y + a[1]))
        s.SetEnd(point(self.x + b[0], self.y + b[1]))

    def arc(self, a, mid, b):
        s = self.shape(pcbnew.SHAPE_T_ARC, pcbnew.Edge_Cuts, 0.1)
        s.SetArcGeometry(*(point(self.x + p[0], self.y + p[1]) for p in (a, mid, b)))

    def circle(self, x, y, r):
        s = self.shape(pcbnew.SHAPE_T_CIRCLE, pcbnew.Dwgs_User, 0.15)
        s.SetCenter(point(self.x + x, self.y + y))
        s.SetEnd(point(self.x + x + r, self.y + y))

    def text(self, words, y, size=2):
        t = pcbnew.PCB_TEXT(self.board)
        t.SetText(words)
        t.SetLayer(pcbnew.Dwgs_User)
        t.SetPosition(point(self.x, self.y + y))
        t.SetTextSize(pcbnew.VECTOR2I(pcbnew.FromMM(size), pcbnew.FromMM(size)))
        t.SetTextThickness(pcbnew.FromMM(size * 0.15))
        self.board.Add(t)


def edge(d, side, edge_y):
    """The back edge (side -1) or the front one (1), from left to right, going round three posts."""
    s, r = d.spec, d.spec['cut']
    y = side * s['line'] + s['lean']                    # where the posts stand
    corner, slant = SCREWS[2] * INCH, r * math.sqrt(0.5)
    for end in (-1, 1):                                 # a corner post takes the whole corner of the board with it
        d.line((end * s['half'], y - side * r), (end * corner, y - side * r))
        d.arc((end * corner, y - side * r), (end * (corner - slant), y - side * slant), (end * (corner - r), y))
        d.line((end * (corner - r), y), (end * (corner - r), edge_y))
        d.line((end * (corner - r), edge_y), (end * r, edge_y))
        d.line((end * r, edge_y), (end * r, y))         # the middle post has a slot
    d.arc((-r, y), (0, y - side * r), (r, y))
    return y - side * r


def outline(board, spec, holes):
    d = Drawer(board, spec)
    top, bottom = edge(d, -1, -spec['back']), edge(d, 1, spec['front'])
    for end in (-1, 1):
        d.line((end * spec['half'], top), (end * spec['half'], bottom))
    for side in (-1, 1):
        y = side * spec['line'] + spec['lean']
        for x in SCREWS:
            d.circle(x * INCH, y, spec['post'])
        for x in BOSSES:
            d.circle(x * INCH, y, 0.25 / 2 * INCH)
            f = holes.pop(0)
            f.SetPosition(point(d.x + x * INCH, d.y + y))
    d.text(f"{spec['name']} BOARD, SERPAC 17S", -spec['back'] - 5)
    d.text('BACK OF THE BOX', -spec['back'] - 2, 1.5)
    d.text('FRONT', spec['front'] + 2.5, 1.5)


def new_hole(board, name, ref):
    """A hole that is on the board only. KiCad leaves such a one alone when it updates the board from the schematic."""
    f = pcbnew.FootprintLoad(LIBRARY, name)
    f.SetReference(ref)
    f.Reference().SetVisible(False)                     # its number is not printed on the board
    f.SetAttributes(f.GetAttributes() | pcbnew.FP_BOARD_ONLY | pcbnew.FP_EXCLUDE_FROM_BOM | pcbnew.FP_EXCLUDE_FROM_POS_FILES)
    board.Add(f)
    return f


def main(path=None):
    if path:
        board = pcbnew.LoadBoard(path)
        for s in [s for s in board.GetDrawings() if s.GetLayer() == pcbnew.Edge_Cuts]:
            board.Delete(s)
    else:
        path = os.path.join(ROOT, 'kicad', 'serpac-17s.kicad_pcb')
        board = pcbnew.CreateEmptyBoard()
    known = {f.GetReference(): f for f in board.GetFootprints()}
    first = [known.get(f'H{n}') or new_hole(board, COMPUTER['hole'], f'H{n}') for n in range(1, 9)]
    second = [known.get(f'H{n}') or new_hole(board, PANEL['hole'], f'H{n}') for n in range(9, 17)]
    outline(board, COMPUTER, first)
    outline(board, PANEL, second)
    pcbnew.SaveBoard(path, board, True)                 # True: leave the project's settings (.kicad_pro) alone
    text = open(path, encoding='utf-8').read()          # the two boards side by side need a wider sheet
    open(path, 'w', encoding='utf-8').write(text.replace('(paper "A4")', '(paper "A3")'))
    for s in (COMPUTER, PANEL):
        w, h = 2 * s['half'], s['back'] + s['front']
        print(f"{s['name']}: {w:.1f} x {h:.1f} mm, {w / INCH:.2f} x {h / INCH:.2f} inch. Its middle is at {s['centre']}")
    print(os.path.relpath(path, ROOT), 'written')


if __name__ == '__main__':
    main(*sys.argv[1:])
