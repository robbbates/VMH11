#!/usr/bin/env python3
"""The files that go with ROM bank 17, CHIP-8.

    python3 tools/build_chip8.py card CARD.IMG      an SD card with the 50 games and their list
    python3 tools/build_chip8.py check ARCHIVE      are our files the CHIP-8 Archive's, and does CHIP8.TXT say what it says of
                                                    each? ARCHIVE is a clone of https://github.com/JohnEarnest/chip8Archive

The list, banks/games/chip8/software/CHIP8.TXT, is written by hand: speeds, quirks, titles and authors are the archive's, and
the last field of each line, its keys and what it is about, is ours. banks/games/chip8/software/README.md says whose they are."""
import json
import os
import sys

import card as cardfile
import places

FOLDER = places.CHIP8
# What the archive calls the quirks that the 50 use, and our letters for them
QUIRKS = dict(S='shiftQuirks', I='loadStoreQuirks', J='jumpQuirks', C='clipQuirks', V='vBlankQuirks', L='logicQuirks')


def files():
    """What goes on the card: {name: bytes}, the list first."""
    names = sorted(f for f in os.listdir(FOLDER) if f.endswith('.CH8'))
    return {name: open(os.path.join(FOLDER, name), 'rb').read() for name in ['CHIP8.TXT'] + names}


def lines():
    """CHIP8.TXT: {file: [instructions in a frame, quirks, title, author, keys]}."""
    rows = [line.split('|') for line in files()['CHIP8.TXT'].decode().splitlines() if line and line[0] != ';']
    return {row[0]: row[1:] for row in rows}


def new_card(more=None):
    card = cardfile.Card()
    card.format()
    for name, data in {**files(), **(more or {})}.items(): card.write(name.encode(), data)
    return card


def check(archive):
    known = json.load(open(os.path.join(archive, 'programs.json')))
    theirs = {k: p for k, p in known.items() if p.get('platform') == 'chip8'}
    by_bytes = {open(os.path.join(archive, 'roms', k + '.ch8'), 'rb').read(): k for k in theirs}
    ours = lines()
    if set(ours) != set(files()) - {'CHIP8.TXT'}: raise SystemExit('CHIP8.TXT and the folder do not have the same files')
    for name, (speed, quirks, title, author, _) in ours.items():
        k = by_bytes.pop(files()[name], None)
        if not k: raise SystemExit(f'{name} is none of the archive\'s, or it is twice here')
        p = theirs[k]
        options = p.get('options', {})
        letters = ''.join(q for q, key in QUIRKS.items() if options.get(key) in (True, 1, '1', 'true'))
        want = (str(options.get('tickrate', 15)), letters, p['title'].lower(), ', '.join(p['authors']))      # (mato8 has none: its readme says 900 a second)
        have = (speed, quirks.replace('H', '').replace('-', ''), title.lower(), author)
        if want != have: raise SystemExit(f'{name}, {k}: the archive says {want}, and CHIP8.TXT {have}')
        print(f'{name:13}{k}')
    if by_bytes: raise SystemExit(f'not here: {sorted(by_bytes.values())}')
    print(f'{len(ours)} games: the same bytes, speeds, quirks, titles and authors')


if __name__ == '__main__':
    if sys.argv[1:2] == ['card'] and len(sys.argv) == 3: open(sys.argv[2], 'wb').write(new_card().image())
    elif sys.argv[1:2] == ['check'] and len(sys.argv) == 3: check(sys.argv[2])
    else: raise SystemExit(__doc__)
