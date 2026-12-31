#!/usr/bin/env python3
"""Make banks/workshop/sheet/files/SHEET.SYS, the half of the spreadsheet that comes from the card.

    python3 tools/build_sheet.py        after tools/asm.py has assembled sheet.asm

It is what stands between CARD and ENDS in sheet.asm, and a sum of two bytes in front of it. The ROM has the same sum in it, so it knows its own file. It goes on the card,
into the folder TXT:  python3 tools/card.py add CARD.IMG banks/workshop/sheet/files/SHEET.SYS"""
import os
import zlib

import places


def main():
    folder = places.folder('sheet')
    card = open(os.path.join(folder, 'sheet.card'), 'rb').read()
    data = (zlib.crc32(card) & 0xFFFF).to_bytes(2, 'little') + card         # (as CARDSUM in tools/asm.py)
    open(os.path.join(folder, 'files', 'SHEET.SYS'), 'wb').write(data)
    print(f'SHEET.SYS: {len(data)} bytes')


if __name__ == '__main__':
    main()
