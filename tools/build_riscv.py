#!/usr/bin/env python3
"""Make the .RV of every C program that is in banks/computers/riscv, with tools/rvcc.py.

    python3 tools/build_riscv.py            all of them
    python3 tools/build_riscv.py QR 2048    only these

Each .RV stands beside its source. tools/build_simulator.py takes from here what goes on the page's card."""
import os
import sys

import places
import rvcc

HOME = places.folder('riscv')
OURS, OTHERS = os.path.join(HOME, 'programs'), os.path.join(HOME, 'software')
PROGRAMS = {                                            # the name on the card -> its folder, its sources, and the compiler's options
    'HELLO': (OURS, ['HELLO.C'], []), 'GUESS': (OURS, ['GUESS.C'], []), 'TODO': (OURS, ['TODO.C'], []),
    '2048': (os.path.join(OTHERS, '2048'), ['2048.C'], []), 'QR': (os.path.join(OTHERS, 'qr'), ['QR.C', 'qrcodegen.c'], []),
    'UNZIP': (os.path.join(OTHERS, 'unzip'), ['UNZIP.C', 'puff.c'], []), 'C4': (os.path.join(OTHERS, 'c4'), ['C4.C'], ['-Wno-parentheses', '-Os'])}
NIM = os.path.join(OTHERS, 'c4', 'NIM.C')               # a game of ours that C4 compiles


def made(name):
    """The .RV of one, and the ELF file it came from."""
    folder, sources, options = PROGRAMS[name]
    return rvcc.build([os.path.join(folder, s) for s in sources], options)


def rv(name):
    return os.path.join(PROGRAMS[name][0], name + '.RV')


def text(path):
    """A text as it is on the card: lines end in CR and LF."""
    return open(path, 'rb').read().replace(b'\r', b'').replace(b'\n', b'\r\n')


def files():
    """What the page's card has in its folder C: every program, and the sources of ours."""
    sources = [(name + '.C', text(os.path.join(OURS, name + '.C'))) for name, (folder, _, _) in PROGRAMS.items() if folder == OURS] + [('NIM.C', text(NIM))]
    return [(name + '.RV', open(rv(name), 'rb').read()) for name in PROGRAMS] + sources


if __name__ == '__main__':
    for name in sys.argv[1:] or PROGRAMS:
        data = made(name)[0]
        with open(rv(name), 'wb') as f:
            f.write(data)
        print(f'{name}.RV: {len(data):,} bytes')
