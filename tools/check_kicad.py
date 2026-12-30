#!/usr/bin/env python3
"""Compare the KiCad files with the design, and the design with docs/wiring.md.

    python3 tools/check_kicad.py

It has KiCad export the schematic's netlist, so it checks what KiCad sees and not what the
drawing script meant. If the board file is there and pcbnew is installed, it checks that too.
"""
import os
import re
import subprocess
import sys
import tempfile

import kicad_design as design

KICAD = os.path.join(design.ROOT, 'kicad')
SCHEMATIC = os.path.join(KICAD, 'vmh11.kicad_sch')


def exported():
    """{net: set of (reference, pin)} as KiCad reads the schematic."""
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, 'out.net')
        subprocess.run(['kicad-cli', 'sch', 'export', 'netlist', '-o', path, SCHEMATIC], check=True, capture_output=True)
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


if __name__ == '__main__':
    want = design.check()
    bad = wiring_doc() + compare('the schematic', exported(), want)
    board = os.path.join(KICAD, 'vmh11.kicad_pcb')
    if os.path.exists(board):
        try:
            import pcbnew
        except ImportError:
            print('(pcbnew is not installed, so the board was not checked)')
        else:
            got = {}
            for pad in pcbnew.LoadBoard(board).GetPads():
                if pad.GetNetname():
                    got.setdefault(pad.GetNetname().lstrip('/'), set()).add((pad.GetParent().GetReference(), pad.GetNumber()))
            bad += compare('the board', got, want)
    sys.exit(bool(bad))
