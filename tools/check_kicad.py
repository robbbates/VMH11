#!/usr/bin/env python3
"""Compare the KiCad files of the four boards with their designs, and the computer's design with docs/wiring.md.

    python3 tools/check_kicad.py            all four, or only those that are named: computer, slots, display, keypad

It has KiCad export each schematic's netlist, so it checks what KiCad sees and not what the
drawing script meant. If pcbnew is installed, it checks the board files too.
"""
import os
import re
import subprocess
import sys
import tempfile

import kicad_boards
import kicad_design as design


def files(name):
    """A board's schematic, and its board file."""
    return [os.path.join(design.ROOT, 'kicad', name, f'vmh11-{name}.kicad_{kind}') for kind in ('sch', 'pcb')]


def exported(schematic):
    """{net: set of (reference, pin)} as KiCad reads the schematic."""
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, 'out.net')
        subprocess.run(['kicad-cli', 'sch', 'export', 'netlist', '-o', path, schematic], check=True, capture_output=True)
        text = open(path).read()
    found = {}
    for block in text[text.index('(nets'):].split('(net (code')[1:]:
        name = re.search(r'\(name "([^"]*)"', block)[1]
        found[name.lstrip('/')] = {(r, p) for r, p in re.findall(r'\(node \(ref "([^"]+)"\) \(pin "([^"]+)"', block)}
    return found


def compare(what, got, want):
    got = {n: m for n, m in got.items() if not n.startswith('unconnected-')}
    wrong = [n for n in set(got) | set(want) if got.get(n) != want.get(n)]
    for n in sorted(wrong):
        print(f'  {n}: {what} has {sorted(got.get(n, []))}, the design has {sorted(want.get(n, []))}')
    print(f'{what}: {len(want)} nets, {sum(map(len, want.values()))} pins, {len(wrong)} differences')
    return len(wrong)


def wiring_doc():
    """Every pin that docs/wiring.md lists for the eight GALs, against the design."""
    rows = [re.split(r'\s*\|\s*', line.strip().strip('|').strip()) for line in open(os.path.join(design.ROOT, 'docs', 'wiring.md'))
            if re.match(r'\| (Pin|\d+) \|', line)][:23]
    wrong = 0
    head = rows[0]
    for row in rows[1:]:
        row += [''] * (len(head) - len(row))
        for name, cell in zip(head[1:], row[1:]):
            cell = cell.strip('*')
            want = design.bar(cell.lstrip('/'), cell.startswith('/'))
            _, net, kind = design.CHIPS[design.GAL_REFS[name]][3][int(row[0])]
            label = design.CHIPS[design.GAL_REFS[name]][3][int(row[0])][0]
            have = {'CLKD_OUT': 'CLKD'}.get(net, net)
            if net is None and kind != 'no_connect':
                have = label                                    # used only inside the chip
            if label.startswith('NC'):
                have = ''
            if (have or '') != want:
                wrong += 1
                print(f'  {name} pin {row[0]}: the doc says {want!r}, the design says {have!r}')
    print(f'docs/wiring.md: {wrong} differences')
    return wrong


def on_board(path, pcbnew):
    """{net: set of (reference, pin)} of the pads on a board."""
    got = {}
    for pad in pcbnew.LoadBoard(path).GetPads():
        if pad.GetNetname():
            got.setdefault(pad.GetNetname().lstrip('/'), set()).add((pad.GetParent().GetReference(), pad.GetNumber()))
    return got


if __name__ == '__main__':
    try:
        import pcbnew
    except ImportError:
        pcbnew = None
        print('(pcbnew is not installed, so the boards are not checked)')
    bad = 0
    for name in [n for n in kicad_boards.BOARDS if n in sys.argv] or kicad_boards.BOARDS:
        want = kicad_boards.BOARDS[name].check()
        schematic, board = files(name)
        bad += wiring_doc() if name == 'computer' else 0
        bad += compare(f'{name}, the schematic', exported(schematic), want)
        if pcbnew and os.path.exists(board):
            bad += compare(f'{name}, the board', on_board(board, pcbnew), want)
    sys.exit(bool(bad))
