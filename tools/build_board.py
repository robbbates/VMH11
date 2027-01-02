"""Put the parts on an unrouted board. Called by build_kicad.py NAME --board.

Every board is 3.90 x 3.90 inches, so that it costs least to make (up to 100 x 100 mm), and so that two of them are exactly 4.00 inches apart when a pin header
joins their edges. The places here are a beginning, in which nothing lies on anything else. The real ones are in the board files, and are Robb's.
"""
import os

import pcbnew

import kicad_boards
import kicad_design

FOOTPRINTS = os.environ.get('KICAD_FOOTPRINTS', '/usr/share/kicad/footprints')
OURS = os.path.join(kicad_design.ROOT, 'kicad', 'vmh11.pretty')
IN = 25.4
SIZE = 3.9 * IN
KEY = 19.05                                     # from key to key
HOLE = 0.15 * IN                                # a hole's middle from both edges: then the holes of boards side by side are on one grid

# ---------------------------------------------------------------- where: (x, y, angle[, 'at']). x and y are the top left of the room that the part needs, or with 'at' the part's own origin. Millimetres
CORNERS = {f'H{i + 1}': (x, y, 0, 'at') for i, (x, y) in enumerate(((HOLE, HOLE), (SIZE - HOLE, HOLE), (HOLE, SIZE - HOLE), (SIZE - HOLE, SIZE - HOLE)))}


def computer():
    at = {**CORNERS, 'J5': (SIZE, 50.8, 0, 'at')}
    for i, (ref, cap) in enumerate((('U1', 'C1'), ('U2', 'C2'), ('U7', 'C7'), ('U8', 'C8'), ('U5', 'C5'), ('U6', 'C6'), ('U3', 'C3'), ('U4', 'C4'))):
        at[ref] = (7.45 + 10.5 * i, 2.5, 0)       # as close as their sockets can stand, between two holes
        at[cap] = (10.5 + 10.5 * i, .3, 0)
    for i in range(5):                          # the toggles half an inch apart. The DIP switch SW7 is another way to have the same: it lies over the middle ones
        at[f'SW{6 - i}'] = (24 + 12.7 * i, 92, 0, 'at')
    at.update({
        # the modules: J2 and J3 are as far from the edge as their modules are long, or nearly
        'J2': (11, 33.7, 90), 'J3': (34, 39.9, 90), 'TP1': (28, 33.7, 0), 'JP2': (52, 33.7, 0), 'JP1': (28, 37.6, 0),
        'U10': (.4, 37.6, 0), 'U9': (19, 44.2, 0), 'U11': (38.4, 44.2, 270), 'U13': (63.2, 33.9, 0), 'J4': (88.2, 35.1, 0),
        'C10': (16.2, 83, 0), 'C9': (22, 42, 0), 'C11': (40, 69, 0), 'C13': (63.3, 58.8, 0), 'C14': (69, 58.8, 0),
        'X1': (18.8, 68.8, 0), 'C12': (21, 82.2, 0), 'J1': (0, 80.1, 0),
        'D1': (.5, 8, 90), 'F1': (3.9, 21.4, 90), 'C15': (91.8, 8, 0), 'D2': (92, 15.5, 0), 'R2': (92, 20.5, 90),
        'J6': (74.3, 59.2, 90), 'JP4': (64.5, 61.5, 90), 'RN3': (40.1, 71.6, 0), 'RN2': (40.1, 75.3, 0), 'RN1': (66.6, 71.6, 0), 'SW1': (82.5, 82, 0), 'U12': (66, 79, 0), 'Q1': (74, 79, 0),
        'R1': (40.1, 79, 0), 'R6': (27, 84.5, 0), 'R9': (53, 79, 0), 'R7': (75.5, 66.7, 0), 'R8': (40.1, 82.4, 0), 'JP3': (56, 82.4, 90), 'SW7': (1000, 0, 90)})
    return at


def slots():
    at = {**CORNERS, 'J1': (0, 50.8, 0, 'at'), 'J7': (SIZE, 50.8, 0, 'at')}
    for i in range(5):                          # 0.8 inch apart, and so are the last of this board and the first of the next
        at[f'J{2 + i}'] = ((.35 + .8 * i) * IN - 1.27, 50.8 - 5.5 * 2.54, 0, 'at')
    at.update({'U1': (9, 8, 0), 'U2': (38, 6, 0), 'JP1': (50, 8, 0), 'U3': (60, 6, 0), 'JP2': (72, 8, 0), 'C1': (34.3, 9, 90), 'C2': (34.3, 16, 90), 'C3': (40, 1.5, 0), 'C4': (62, 1.5, 0),
               'RN1': (10, 72, 0), 'J8': (82, 9, 0), 'R2': (80, 26, 0), 'JP3': (10, 78, 90), 'JP4': (40, 72, 90), 'R1': (48, 72, 0), 'J9': (70, 72, 90), 'C5': (80, 71, 0)})
    return at


def display():
    at = {**CORNERS, 'J1': (0, 50.8, 0, 'at'), 'J3': (SIZE / 2, SIZE, 90, 'at'), 'U3': (18.5, 12, 0), 'U4': (50, 12, 0)}
    for i in range(16):                         # two under each digit
        at[f'D{i + 1}'] = ((22.6 + 7.5 * (i // 2) + (.75 if i > 7 else 0)) - .2, 29 + 6.2 * (i % 2), 0)
    at.update({'J2': (8, 35, 0), 'U1': (24, 45, 0), 'C1': (26, 41.8, 0), 'U2': (47, 46, 0), 'C2': (62, 48, 90), 'C3': (62, 56, 90), 'R1': (68, 46, 0), 'R2': (68, 51, 0), 'R3': (68, 56, 0),
               'J4': (39, 84, 90), 'C4': (72, 64, 0)})
    return at


def keypad():
    first = (SIZE - 4 * KEY) / 2                # the middle of the first key, across. Downwards they stand 1 mm lower, clear of the pads at the edge
    at = {'J1': (SIZE / 2, 0, 90, 'at'), 'J2': (1000, 20, 90)}
    for i, cap in enumerate(kicad_boards.CAPS):
        x, y = first + KEY * (i % 5), first + 1 + KEY * (i // 5)
        n = 25 if cap == 'RST' else kicad_boards.NUMBER[cap] + 1
        at[f'SW{n}'] = (x + 2.54, y - 5.08, 0, 'at')        # (the footprint's origin is its first pin)
        if n < 25:
            at[f'D{n}'] = (x - 3.81, y + 8.2, 0, 'at')
    for i, (c, r) in enumerate(((0, 0), (3, 0), (0, 3), (3, 3))):       # the holes are between four keys
        at[f'H{i + 1}'] = (first + KEY * (c + .5), first + 1 + KEY * (r + .5), 0, 'at')
    return at


PLACES = {'computer': computer, 'slots': slots, 'display': display, 'keypad': keypad}


def load(footprint):
    library, name = footprint.split(':')
    part = pcbnew.FootprintLoad(OURS if library == 'vmh11' else os.path.join(FOOTPRINTS, library + '.pretty'), name)
    part.SetFPID(pcbnew.LIB_ID(library, name))
    return part


def point(x, y):
    return pcbnew.VECTOR2I(pcbnew.FromMM(float(x)), pcbnew.FromMM(float(y)))


def room(part):
    """The box that the part needs: (left, top, right, bottom)."""
    outline = part.GetCourtyard(pcbnew.F_CrtYd)
    box = outline.BBox() if outline.OutlineCount() else part.GetBoundingBox(False, False)
    return tuple(pcbnew.ToMM(v) for v in (box.GetLeft(), box.GetTop(), box.GetRight(), box.GetBottom()))


def build(design, name, folder, uid):
    path = os.path.join(folder, name + '.kicad_pcb')
    board = pcbnew.NewBoard(path)
    parts = {ref: (footprint, part, {str(n): net for n, (_, net, _) in table.items()}) for ref, (part, _, footprint, table, _) in design.CHIPS.items()}
    parts.update({ref: (footprint, value, {str(n): net for n, net in table.items()}) for ref, (_, value, footprint, table) in design.SMALL.items()})
    hole = 'MountingHole:MountingHole_' + ('2.7mm_M2.5' if design.name == 'keypad' else '3.2mm_M3')
    parts.update({ref: (hole, hole.split('_')[-1], {}) for ref in design.HOLES})
    netinfo = {}
    for net in sorted(design.nets()):
        netinfo[net] = pcbnew.NETINFO_ITEM(board, net if net in ('+5V', 'GND') else '/' + net)      # KiCad puts the sheet's path before a label's name
        board.Add(netinfo[net])
    places, left_over = PLACES[design.name](), []
    for ref, (footprint, value, table) in parts.items():
        part = load(footprint)
        part.SetReference(ref)
        part.SetValue(value)
        part.SetPath(pcbnew.KIID_PATH('/' + uid(ref)))
        board.Add(part)
        for pad in part.Pads():
            net = table.get(pad.GetNumber())
            if net:
                pad.SetNet(netinfo[net])
        if ref in design.HOLES:
            part.Reference().SetVisible(False)
        x, y, angle, *how = places.get(ref, (None, None, 0))
        part.SetOrientationDegrees(angle)
        if x is None or max(x, y) >= 1000:
            left_over.append((ref, part))
        elif how:
            part.SetPosition(point(x, y))
        else:
            box = room(part)
            part.Move(point(x - box[0], y - box[1]))
    # What has no place of its own stands to the right of the board, in rows, to be taken from there
    x, y, high = SIZE + 15, 0, 0
    for ref, part in sorted(left_over, key=lambda p: p[0]):
        box = room(part)
        if x + box[2] - box[0] > SIZE + 80:
            x, y, high = SIZE + 15, y + high + 3, 0
        part.Move(point(x - box[0], y - box[1]))
        x, high = x + box[2] - box[0] + 3, max(high, box[3] - box[1])

    def shape(kind, a, b, middle=None):
        s = pcbnew.PCB_SHAPE(board, kind)
        s.SetLayer(pcbnew.Edge_Cuts)
        s.SetWidth(pcbnew.FromMM(0.1))
        if middle:
            s.SetArcGeometry(point(*a), point(*middle), point(*b))
        else:
            s.SetStart(point(*a))
            s.SetEnd(point(*b))
        board.Add(s)
    r, k, e = 1.5, 1.5 * (1 - .5 ** .5), SIZE   # corners of 1.5 mm
    for a, b in (((r, 0), (e - r, 0)), ((e, r), (e, e - r)), ((e - r, e), (r, e)), ((0, e - r), (0, r))):
        shape(pcbnew.SHAPE_T_SEGMENT, a, b)
    for a, m, b in (((0, r), (k, k), (r, 0)), ((e - r, 0), (e - k, k), (e, r)), ((e, e - r), (e - k, e - k), (e - r, e)), ((r, e), (k, e - k), (0, e - r))):
        shape(pcbnew.SHAPE_T_ARC, a, b, m)
    board.GetTitleBlock().SetTitle(design.title)
    board.GetTitleBlock().SetRevision('6' if design.name == 'computer' else '1')
    pcbnew.SaveBoard(path, board, True)         # True: the project's settings are build_kicad.py's
    print(f'{design.name}: board written, unrouted. Beside it: {" ".join(ref for ref, _ in left_over) or "nothing"}')
