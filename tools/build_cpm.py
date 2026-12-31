#!/usr/bin/env python3
"""Make a card's image with CP/M on it and a drive A: that is ready to use.

    python3 tools/build_cpm.py --clone ../B8Script [CARD.IMG]

The card is one of ours, empty, so B8Script and BASIC can save on it at once. CP/M's part has
CP/M itself (banks/computers/cpm-disk/: see tools/card.py), sixteen drives, on drive A: CP/M's own programs, and on drive D: B8Script with its programs. One card serves
both of the ROMs that run CP/M: the 8080 of ROM bank 8 and the Z80 of ROM bank 9. What only a Z80 can run is on it too:
a few files more on drives A: and D:, games by other people on B:, a C compiler and more on C:, and B8Script Lite with its programs in user area 1 of drive D:.
Whose the programs on B: and C: are, and what allows them to be here, is in banks/computers/cpm-disk/others/README.md.

Turbo Pascal is Borland's and not kept here. If its three files are in banks/computers/cpm-disk/ext/turbo/ (TURBO.COM, TURBO.MSG, TURBO.OVR), they go on
drive A: too, set up for this terminal as TURBOSET.ASM does it.

Without CARD.IMG it only says what would be on the drive. tools/build_simulator.py takes the
same card for the simulator page, and tools/test_cpm.py for its tests.

Write the image to a real card with any program that copies images (on Linux,
dd if=CARD.IMG of=/dev/sdX). Nearly all of it is zeros: the drives start 256 MB in.
"""
import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import card as cardfile                                 # noqa: E402
from asm80 import assemble                              # noqa: E402
import places                                             # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
# ---- drive A:, and B8Script's on drive D:. Each line: where the file is, and a word on it for the simulator page's list.
#      A name starts in banks/computers/cpm-disk/, or in the clone of B8Script (B8S:)
CPM = [('ASM.COM', 'the assembler: ASM HELLO'), ('LOAD.COM', 'makes a .COM of a hex file: LOAD HELLO'),
       ('DDT.COM', 'the debugger'), ('ED.COM', 'the line editor: ED NAME.TXT'),
       ('PIP.COM', 'copies files: PIP B:=A:*.COM'), ('STAT.COM', 'how much room is left, and how big each file is'),
       ('DUMP.COM', 'a file in hex: DUMP HELLO.COM'), ('SUBMIT.COM', 'runs the commands in a .SUB file'),
       ('XSUB.COM', 'lets SUBMIT type at a program too'), ('HELLO.ASM', 'a first program to assemble'),
       ('XM.COM', 'files from a PC and back, by XMODEM and YMODEM: XM says how'), ('XM.ASM', 'its source')]
B8S = [('B8S:B8Script-interpreters/8080/base/B8S.COM', 'B8Script 1.0 for the 8080: B8S NAME.B8S'),
       ('B8S:B8Script-interpreters/8080/fast/B8SF.COM', 'the same, built for speed: B8SF NAME.B8S')]
PROGRAMS = ['programs/TINYBAS', 'programs/PI', 'programs/SIEVE', 'programs/MANDEL', 'programs/MON', 'programs/B8SCALC',
            'programs/cpm/HEXDUMP', 'programs/cpm/LEDIT',
            'games/SUPERTRK', 'games/WUMPUS', 'games/HANGMAN', 'games/MASTER', 'games/G2048', 'games/MINES', 'games/ROBOTS',
            'games/CONNECT4', 'games/FIFTEEN', 'games/LIGHTS', 'games/MERCHANT', 'games/DUNGEON', 'games/KLONDIKE', 'games/GREED']
# ---- for a Z80 only: ROM bank 9
Z80 = [('B8S:B8Script-interpreters/z80/base/B8S.COM', 'B8SZ.COM', 'B8Script 1.0 for the Z80: B8SZ NAME.B8S'),
       ('B8S:B8Script-interpreters/z80/base/B8SE.COM', 'B8SE.COM', 'the same with its line editor: B8SE NAME.B8S'),
       ('bbcbasic/BBCBASIC.COM', 'BBCBASIC.COM', 'BBC BASIC for the Z80, by R. T. Russell'), ('bbcbasic/BBCBASIC.TXT', 'BBCBASIC.TXT', 'its licence'),
       ('TURBOSET.COM', 'TURBOSET.COM', 'sets up a TURBO.COM of your own for this terminal'), ('TURBOSET.ASM', 'TURBOSET.ASM', 'its source')]
# ---- user area 1 of drive D:, for a Z80 too: B8Script Lite, and what is written for it. The names are the same as in area 0, but the programs are Lite's own
LITE = ['programs/B8SCALC', 'programs/FORM', 'programs/MANDEL', 'programs/MON', 'programs/PI', 'programs/SIEVE', 'programs/TINYBAS',
        'programs/cpm/HEXDUMP', 'programs/cpm/LEDIT',
        'games/BATTLE', 'games/BREAKOUT', 'games/CONNECT4', 'games/DUNGEON', 'games/FIFTEEN', 'games/G2048', 'games/GREED', 'games/HANGMAN',
        'games/IDOL', 'games/INVADERS', 'games/KLONDIKE', 'games/LIFE', 'games/LIGHTS', 'games/MASTER', 'games/MAZE3D', 'games/MERCHANT',
        'games/MINES', 'games/NIBBLE', 'games/QUBIC', 'games/REVERSI', 'games/ROBOTS', 'games/SUPERTRK', 'games/TETRIS', 'games/WUMPUS']
# ---- drives B: and C:, by other people: every file of these folders of banks/computers/cpm-disk/others/, but for licences, which README.TXT names
OTHERS = {'B': ['signal-seeker', 'gorilla', 'cwordle', 'lighthouse', 'ftm', 'guess'], 'C': ['hitech', 'f83', 'algol', 'te', 'el-e']}
TURBO = os.path.join(places.CPM, 'ext', 'turbo')
OURS = [('programs/LANDER.BAS', 'a moon landing for Tiny BASIC: B8S BASIC.B8S LANDER.BAS'),
        ('programs/TREK.BAS', 'a small Star Trek for Tiny BASIC: B8S BASIC.B8S TREK.BAS')]


def read(where, clone):
    if where.startswith('B8S:'):
        return open(os.path.join(clone, where[4:]), 'rb').read()
    if where in ('XM.COM', 'TURBOSET.COM'):             # ours, and made of their source
        return assemble(open(os.path.join(places.CPM, where[:-4] + '.ASM')).read())[0]
    data = open(os.path.join(places.CPM, where), 'rb').read()
    return cardfile.as_text(data) if where in ('TURBOSET.ASM', 'bbcbasic/BBCBASIC.TXT') else data


def files(clone):
    """[(the name on drive A:, its bytes)], in the order they go on."""
    return [(os.path.basename(where), read(where, clone)) for where, _ in CPM]


def basic(clone):
    """BASIC.B8S: Tiny BASIC as it is in B8Script's repository, with a part in front that reads a listing from a file. programs/FROMFILE.TXT says how."""
    sys.path.insert(0, os.path.join(clone, 'B8Script-interpreters', 'testing'))
    from b8strip import strip
    front, tiny = strip(read('programs/FROMFILE.TXT', clone)).decode(), read('B8S:programs/TINYBAS.B8S', clone).decode()
    for was, now in (('1(0?:a!', '1(K:a!'), ('2_;994_v!', 'l@2_!996_v!d@v@994+!')):
        assert tiny.count(was) == 1, f'TINYBAS.B8S has changed: {was}'
        tiny = tiny.replace(was, now)
    return (front + tiny).encode()


def b8script(clone):
    """The same for drive D:: B8Script for CP/M, and its programs."""
    wanted = [w for w, _ in B8S] + [f'B8S:{p}.B8S' for p in PROGRAMS] + [w for w, _ in OURS]
    return [(os.path.basename(where), read(where, clone)) for where in wanted] + [('BASIC.B8S', basic(clone))]


def others(letter):
    """[(name, bytes)] for drive B: or C:. Its README.TXT comes first."""
    there = os.path.join(places.CPM, 'others')
    out = [('README.TXT', open(os.path.join(there, f'drive-{letter.lower()}.txt'), 'rb').read())]
    for folder in OTHERS[letter]:
        out += [(name, open(os.path.join(there, folder, name), 'rb').read()) for name in sorted(os.listdir(os.path.join(there, folder))) if name not in ('LICENSE', 'source')]
    return out


def turbo_ready(data):
    """TURBO.COM as TURBOSET leaves it. The table of what goes where is in TURBOSET's own source."""
    code, origin, names = assemble(open(os.path.join(places.CPM, 'TURBOSET.ASM')).read())
    at, data = names['table'] - origin, bytearray(data)
    assert data[0x0F:0x1F] == code[names['mark'] - origin:][:16], 'this TURBO.COM is not version 3 for CP/M-80'
    while code[at + 2]:
        where, n = code[at] + 256 * code[at + 1] - 0x100, code[at + 2]
        data[where:where + n] = code[at + 3:at + 3 + n]
        at += 3 + n
    return bytes(data)


def turbo():
    """Turbo Pascal's files, if they are there: [(name, bytes)]."""
    if not os.path.isdir(TURBO):
        return []
    out = [(name, open(os.path.join(TURBO, name), 'rb').read()) for name in ('TURBO.COM', 'TURBO.MSG', 'TURBO.OVR')]
    return [(name, turbo_ready(data) if name == 'TURBO.COM' else data) for name, data in out]


def card(clone, z80=False, with_turbo=False):
    """The card: ours, empty, with CP/M and the ready drive A:. With z80 it has what only a Z80 runs, too."""
    made = cardfile.Card()
    made.format()
    made.put_cpm()
    for name, data in files(clone):
        made.drive('A').add(name, data)
    for name, data in b8script(clone):
        made.drive('D').add(name, data)
    if z80:
        for where, name, _ in Z80:
            made.drive('D' if where.startswith('B8S:') else 'A').add(name, read(where, clone))
        made.drive('D').add('1:LITE.COM', read('B8S:B8Script-interpreters/z80/lite/LITE.COM', clone))
        for where in LITE:
            made.drive('D').add('1:' + os.path.basename(where) + '.B8S', read(f'B8S:lite/{where}.B8S', clone))
        for letter in OTHERS:                           # (far: the page keeps the files that a person put there before these came)
            for name, data in others(letter):
                made.drive(letter).add(name, data, far=True)
    if with_turbo:
        for name, data in turbo():
            made.drive('A').add(name, data)
    return made


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--clone', required=True, help='a clone of github.com/robbbates/B8Script')
    ap.add_argument('image', nargs='?')
    args = ap.parse_args()
    made = card(os.path.abspath(args.clone), z80=True, with_turbo=True)
    print('\n'.join(cardfile.listing(made)))
    if args.image:
        print(f'{args.image}: {cardfile.save(args.image, made):,} bytes. {args.image}.LICENSE.txt goes with it')
