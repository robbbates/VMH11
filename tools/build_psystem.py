#!/usr/bin/env python3
"""Makes mended.vol, the volume that the p-System starts from here: system.vol with three files changed.

    python3 tools/build_psystem.py              writes banks/languages/pascal/psystem/mended.vol
    python3 tools/build_psystem.py check        says whether it is what this makes, and writes nothing

    SYSTEM.COMPILER   is the one in compiler.vol, which the system made of its own source
    SYSTEM.LIBRARY    is REALS.CODE: what a program that prints or reads reals is linked with
    SYSTEM.PASCAL     has the changes in PASCAL below, so that R(un sees that a program has to be linked

banks/languages/pascal/psystem/README.md says what is wrong with the supplied ones. system.vol itself is read, and stays as it came.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import card as cardfile                                 # noqa: E402
import places                                           # noqa: E402
import psystem                                          # noqa: E402

P = places.PSYSTEM
MENDED = os.path.join(P, 'mended.vol')

# In SYSTEM.PASCAL, the procedure ASSOCIATE (system/syssegs.b.text in Peter Miller's archive). It reads a code file's first block into the
# record SEGTBL and looks at SEGKIND, the marks that say what still has to be linked. This copy was compiled for 32 segments, and the
# files have 16. With 16 the record is 512 bytes and not 736, and what is in it stands elsewhere: SEGKIND at the procedure's word 147 and
# not 243, FILLER at 163 and not 275.
#    (byte of the file, what is there, what goes there)
PASCAL = (
    (5781, 'C7 E0 02', 'C7 00 02'),     # UNITREAD(..., SIZEOF(SEGTBL), ...): 512
    (5826, '1F C8', '0F C8'),           # FOR LSEG := 0 TO MAXSEG: 15
    (5830, 'C6 80 F3', 'C6 80 93'),     #   IF (SEGKIND[LSEG] < LINKED)
    (5842, 'C6 80 F3', 'C6 80 93'),     #   OR (SEGKIND[LSEG] > SEPRTSEG)
    (5854, 'C6 80 F3', 'C6 80 93'),     #     FILLCHAR(SEGKIND,
    (5858, '40', '20'),                 #       SIZEOF(SEGKIND), ...): 32
    (5862, 'C6 81 13', 'C6 80 A3'),     #     FILLCHAR(FILLER, ...)
    (5879, 'C7 E0 02', 'C7 00 02'),     #     UNITWRITE(..., SIZEOF(SEGTBL), ...). This writes to the program's own file: with 736 it would spoil its code
    (5903, '1F C8', '0F C8'),           # FOR LSEG := 0 TO MAXSEG
    (5907, 'C6 80 F3', 'C6 80 93'),     #   IF SEGKIND[LSEG] <> LINKED: then it calls the linker
    (6030, '1F C8', '0F C8'),           # FOR LSEG := 1 TO MAXSEG: which segments there are, and where
)


def read(name):
    with open(os.path.join(P, name), 'rb') as f:
        return f.read()


def pascal(data):
    data = bytearray(data)
    for at, old, new in PASCAL:
        old, new = bytes.fromhex(old), bytes.fromhex(new)
        if data[at:at + len(old)] != old:
            raise SystemExit(f'SYSTEM.PASCAL has {data[at:at + len(old)].hex(" ")} at byte {at}, and not {old.hex(" ")}: it is another one')
        data[at:at + len(new)] = new
    return bytes(data)


def library(data):
    """REALS.CODE without segment 0, which is the empty program that the unit was compiled with."""
    data = bytearray(data)
    data[0:4] = bytes(4)                                # (where it is, and how long)
    data[64:72] = b' ' * 8                              # (its name)
    return bytes(data)


def mended():
    """The volume, as bytes. The same on any day."""
    day, psystem.day = psystem.day, (2026, 12, 29)
    try:
        card = cardfile.Card()
        v, theirs = psystem.Volume(card, 4), psystem.Volume(card, 9)
        v.load(read('system.vol'))
        theirs.load(read('compiler.vol'))
        v.write('SYSTEM.PASCAL', pascal(v.read('SYSTEM.PASCAL')))
        v.write('SYSTEM.COMPILER', theirs.read('SYSTEM.COMPILER'))
        v.write('SYSTEM.LIBRARY', library(read('REALS.CODE')))
        used = {n for _, first, after, _, _ in v.files() for n in range(first, after)}
        for n in range(6, v.blocks):                    # (the old compiler and library are not left lying in the free blocks)
            if n not in used:
                card.put(v.first + n, bytes(512))
        return v.image()
    finally:
        psystem.day = day


if __name__ == '__main__':
    if sys.argv[1:] == ['check']:
        if read('mended.vol') != mended():
            raise SystemExit('banks/languages/pascal/psystem/mended.vol is not what tools/build_psystem.py makes')
        print('banks/languages/pascal/psystem/mended.vol is what tools/build_psystem.py makes')
    elif sys.argv[1:]:
        raise SystemExit(__doc__)
    else:
        with open(MENDED, 'wb') as f:
            f.write(mended())
        print(f'{MENDED}: {os.path.getsize(MENDED):,} bytes')
