"""Place the parts on an unrouted board. Called by build_kicad.py --board.

The chips stand in two rows, with pin 1 at the top left of the DIPs. The two that sit in square sockets
are the ROM, and the UART, which is turned with its pin 1 to the right: so the connections cross least, with the
expansion header at the edge and the connectors at the right. CTL is by the oscillator. The order follows the
schematic. The outline is that of the Serpac 17S box (box_outline.py), and no part stands on one of its posts.
python3 tools/build_board.py measures the connections for each way that the two can be turned.
"""
import functools
import os

import pcbnew

import box_outline
import kicad_design as design

FOOTPRINTS = os.environ.get('KICAD_FOOTPRINTS', '/usr/share/kicad/footprints')
BOARD = os.path.join(design.ROOT, 'kicad', 'vmh11.kicad_pcb')
LEFT = 12                                       # mm, like everything here
GAP = 7.4                                       # between one chip's pins and the next chip's: room for tracks
TOP, BOTTOM = 15, 65                            # where pin 1 is, in each row

ROWS = (['U1', 'U2', 'U9', 'U3', 'U4'], ['U5', 'U6', 'U7', 'U8', 'U10', 'U11'])
TURN = {'U9': 0, 'U11': 270}                    # degrees, anticlockwise
LOWER = {'U9': 6, 'U11': 16}                    # these start further down than the rest of their row
SWITCH = 24.8                                   # the first of the five toggles
SQUARE = 1.5                                    # a square socket is wider than its pins: more room on both sides


def load(footprint):
    library, name = footprint.split(':')
    return pcbnew.FootprintLoad(os.path.join(FOOTPRINTS, library + '.pretty'), name)


@functools.lru_cache(None)
def turned(ref, angle):
    """{pin: (x, y)} of a chip that is turned, from the top left corner of the box around its pins,
    and where that corner is from the point that KiCad places the part by."""
    spots = {}
    for pad in load(design.CHIPS[ref][2]).Pads():
        x, y = (pcbnew.ToMM(v) for v in pad.GetPos0())
        spots[pad.GetNumber()] = {0: (x, y), 90: (y, -x), 180: (-x, -y), 270: (-y, x)}[angle]
    left, top = min(x for x, _ in spots.values()), min(y for _, y in spots.values())
    return {n: (x - left, y - top) for n, (x, y) in spots.items()}, (left, top)


def places(turn=TURN):
    """{chip: {pin: (x, y)}} on the board, and {chip: where KiCad is to place it}."""
    pins, spot = {}, {}
    for refs, y in zip(ROWS, (TOP, BOTTOM)):
        x = LEFT
        for ref in refs:
            at, corner = turned(ref, turn.get(ref, 0))
            extra = SQUARE if ref in TURN else 0
            x += extra
            top = y + LOWER.get(ref, 0)
            pins[ref] = {n: (x + a, top + b) for n, (a, b) in at.items()}
            spot[ref] = (x - corner[0], top - corner[1], turn.get(ref, 0))
            x += max(a for a, _ in at.values()) + extra + GAP
    return pins, spot


def length(pins):
    """The sum of half the box around each net: a fair guide to how much track it needs."""
    total = 0
    for net, members in design.nets().items():
        ends = [pins[r][p] for r, p in members if r in pins]
        if net not in ('+5V', 'GND') and len(ends) > 1:
            total += max(x for x, _ in ends) - min(x for x, _ in ends) + max(y for _, y in ends) - min(y for _, y in ends)
    return total


def build():
    import build_kicad
    board = pcbnew.NewBoard(BOARD)
    point = lambda x, y: pcbnew.VECTOR2I(pcbnew.FromMM(x), pcbnew.FromMM(y))
    pins, spot = places()
    box = {ref: (min(x for x, _ in at.values()), min(y for _, y in at.values()), max(x for x, _ in at.values()), max(y for _, y in at.values())) for ref, at in pins.items()}
    ctl = box['U4'][0]
    spot.update({
        # the clock beside CTL with its output nearest, then R1 for CLKD, R9 for the header's branch of it, and R6 for the UART's
        'X1': (ctl + 29.84, TOP, 180), 'R1': (ctl + 10.84, 31, 0), 'R6': (ctl + 10.84, 37, 0), 'R9': (ctl + 10.84, 34, 0),
        # power in at the top right, below the box's corner post
        'J1': (146.6, 17.5, 180), 'F1': (143, 28, 0), 'D1': (142, 35, 0), 'C15': (146.5, 41, 0), 'R2': (139.5, 48, 0), 'D2': (153, 48, 0),
        # serial, the SD card and reset at the right
        'J2': (156, 62, 0), 'JP1': (149, 62, 0), 'JP2': (147.7, 72.2, 0), 'J3': (156, 87, 0),
        'RN1': (127, 63, 270), 'R7': (124, 82, 0),
        'U12': (127, 91, 0), 'SW1': (139, 104, 0), 'Q1': (127, 101, 0), 'R5': (124.5, 104.9, 0),
        # the UART's usual address is ~{CS2} held low by R8, with nothing on JP3
        'JP3': (100, 70, 90), 'R8': (107, 70, 0),
        # the expansion header at the front edge, between two of the box's posts
        'J4': (98.3, 112.8, 90),
        # the ROM bank switches at the front edge, pin 1 (+5V) lowest, all five between two posts. They read as a binary number
        **{ref: (SWITCH + 7.62 * i, 108.5, 180) for i, ref in enumerate(('SW6', 'SW5', 'SW4', 'SW3', 'SW2'))}, 'RN2': (33.9, 113.5, 0),
        # box_outline.py puts these on four of the box's bosses
        **{ref: (0, 0, 0) for ref in design.HOLES}})
    for cap, chip in design.DECOUPLES.items():              # each beside its chip's power pin
        if chip[0] == 'X':
            spot[cap] = (spot[chip][0], TOP + 13.2, 180)
            continue
        x, y = pins[chip][next(str(n) for n, pin in design.CHIPS[chip][3].items() if pin[1] == '+5V' and pin[2] == 'power_in')]
        if chip == 'U11':                                   # its power pin is at the right
            spot[cap] = (box[chip][2] + 6, y, 270)
        else:
            spot[cap] = (x, box[chip][1] - (5.5 if chip in TURN else 4.3), 180)

    parts = {ref: (footprint, part, {str(n): net for n, (_, net, _) in table.items()}) for ref, (part, _, footprint, table, _) in design.CHIPS.items()}
    parts.update({ref: (footprint, value, {str(n): net for n, net in table.items()}) for ref, (_, value, footprint, table) in design.SMALL.items()})
    parts.update({ref: ('MountingHole:MountingHole_3.2mm_M3', 'M3', {}) for ref in design.HOLES})
    netinfo = {}
    for net in sorted(design.nets()):
        name = net if net in ('+5V', 'GND') else '/' + net  # KiCad puts the sheet's path before a label's name
        netinfo[net] = pcbnew.NETINFO_ITEM(board, name)
        board.Add(netinfo[net])
    for ref, (footprint, value, table) in parts.items():
        library, name = footprint.split(':')
        part = load(footprint)
        part.SetFPID(pcbnew.LIB_ID(library, name))
        part.SetReference(ref)
        part.SetValue(value)
        part.SetPath(pcbnew.KIID_PATH('/' + build_kicad.uid(ref)))
        board.Add(part)
        x, y, angle = spot[ref]
        part.SetPosition(point(x, y))
        part.SetOrientationDegrees(angle)
        for pad in part.Pads():
            net = table.get(pad.GetNumber())
            if net:
                pad.SetNet(netinfo[net])
        if ref in design.HOLES:
            part.Reference().SetVisible(False)
        if ref[0] == 'C' and ref != 'C15':                  # its number beside it, not under the chip's edge
            part.Reference().SetPosition(point(x - 6, y) if angle in (0, 180) else point(x, y + 5.5))
            part.Reference().SetTextSize(pcbnew.VECTOR2I(pcbnew.FromMM(0.9), pcbnew.FromMM(0.9)))
        if ref in ('RN2', 'R5'):                            # beside it: above it there is another part
            part.Reference().SetPosition(point(x - 4, y))
        if ref in design.CHIPS and ref[0] == 'U' and ref != 'U12':
            part.Reference().SetPosition(part.GetBoundingBox(False, False).Centre())

    def silk(words, x, y, size=1.5, angle=0, justify=None):
        text = pcbnew.PCB_TEXT(board)
        text.SetText(words)
        text.SetLayer(pcbnew.F_SilkS)
        text.SetPosition(point(x, y))
        text.SetTextSize(pcbnew.VECTOR2I(pcbnew.FromMM(size), pcbnew.FromMM(size)))
        text.SetTextThickness(pcbnew.FromMM(size * 0.15))
        text.SetTextAngleDegrees(angle)
        if justify:
            text.SetHorizJustify(justify)
        board.Add(text)
    for ref, (part, name, _, table, _) in design.CHIPS.items():
        if ref in box:                                      # its name, under it, where the chip won't hide it
            low = 5.5 if ref in TURN else 4
            aside = 6 if ref == 'U10' else 0            # the box's middle post is under the RAM
            silk(name, (box[ref][0] + box[ref][2]) / 2 + aside, box[ref][3] + low)
    label_parts(silk)
    board.GetTitleBlock().SetTitle('VMH11')
    board.GetTitleBlock().SetRevision('5')
    pcbnew.SaveBoard(BOARD, board, True)                    # True: the project's settings are build_kicad.py's
    box_outline.main(BOARD)
    print('board written, unrouted')


def label_parts(silk):
    right = pcbnew.GR_TEXT_H_ALIGN_RIGHT
    silk('VMH11', 125, 36, 4)
    silk('VIRTUAL MACHINE HYBRID', 125, 40.5, 1)
    for words, x, y, justify in (
            ('5V DC, CENTRE +', 151.5, 24.4, None), ('USB', 153.7, 66, right), ('SERIAL', 153.7, 68, right), ('GND', 153.7, 62, right),
            ('CABLE', 146.5, 62.5, right), ('POWER', 146.5, 64.5, right),
            ('FLOW', 145.2, 72.5, right), ('CONTROL', 145.2, 74.5, right), ('WIDE IO', 101.3, 73, None),
            ('SD CARD', 153.7, 84.2, right), *((name, 153.7, 87 + 2.54 * i, right) for i, name in enumerate(('GND', 'VCC', 'MISO', 'MOSI', 'SCK', 'CS'))),
            ('RESET', 142.3, 113, None), ('EXPANSION', 112, 107.6, None), ('GND', 98.3, 107.6, None), ('+5V', 98.3, 115.4, None), ('/IRQ', 126.2, 115.4, None),
            ('ROM BANK', SWITCH + 15.24, 98.8, None), *((f'+{16 >> i}', SWITCH + 7.62 * i, 100.7, None) for i in range(5))):
        silk(words, x, y, 1, 0, justify)


if __name__ == '__main__':
    found = sorted((length(places({'U9': a, 'U11': b})[0]), a, b) for a in (0, 90, 180, 270) for b in (0, 90, 180, 270))
    print(f'as it is: {length(places()[0]):.0f} mm between the chips alone')
    for mm, a, b in found[:6]:
        print(f'{mm:.0f} mm with the ROM turned by {a} and the UART by {b}')
