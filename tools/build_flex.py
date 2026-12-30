#!/usr/bin/env python3
"""FLEX's system disk with B8Script on it: what the simulator page's drive 0 is, and what a card can be given.

    python3 tools/build_flex.py --clone ../B8Script [OUT.DSK]

The disk is tools/flexdisk.py's system disk (FLEX and every command in banks/computers/flex/software/), and from a clone of B8Script:

  B8S.CMD    B8Script's own 6809 interpreter (the base build, checked), with B8S.ASM around it
  B8SF.CMD   the same with the fast build
  B8SUF.CMD  the fast build unchecked: faster still, but a wrong program is not stopped and told what is wrong
  B8S.ASM    the source of what is around it, as a FLEX text file
  NAME.B8S   the programs and games, as the CP/M card has them

The interpreters are B8Script's files as they are built there, byte for byte: B8S.ASM only puts them under FLEX
(it says how).

free_disk() is the page's drive 2: the programs in banks/computers/flex/software/free/, whose notices let them be passed on. A .CMD there is
the file as it was on its disk; any other file is kept as plain text, and goes on the disk as a FLEX text file."""
import argparse
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import asm09                                            # noqa: E402
import flexdisk                                         # noqa: E402
import places                                             # noqa: E402

SOURCE = os.path.join(places.FLEX, 'B8S.ASM')
# ---- the three commands: the name, B8Script's file, and where it starts
BUILDS = [('B8S.CMD', 'B8Script-interpreters/6809/base/b8s-6809-base-rom-F000.bin', 0xF000),
          ('B8SF.CMD', 'B8Script-interpreters/6809/fast/b8s-6809-fast-rom-E000.bin', 0xE000),
          ('B8SUF.CMD', 'B8Script-interpreters/6809/fast/b8s-6809-fast-rom-unchecked-E000.bin', 0xE000)]
# ---- the programs: every game and program B8Script has, but for those made for CP/M
def programs(clone):
    return [os.path.join(where, name[:-4]) for where in ('programs', 'games')
            for name in sorted(os.listdir(os.path.join(clone, where))) if name.endswith('.B8S')]
WORDS = {'B8S.CMD': 'B8Script 1.0 for the 6809: B8S NAME, to run NAME.B8S',
         'B8SF.CMD': 'the same, built for speed: B8SF NAME',
         'B8SUF.CMD': 'the fast build, unchecked: B8SUF NAME, for a program that is known to work',
         'B8S.ASM': 'the source of what puts B8Script under FLEX'}


def command(clone, where, rom):
    """B8S.CMD, B8SF.CMD or B8SUF.CMD: B8S.ASM assembled for an interpreter at rom, and the interpreter's bytes."""
    asm = asm09.assemble(open(SOURCE, encoding='latin-1').read(), ROM=rom)
    interpreter = open(os.path.join(clone, where), 'rb').read()
    pieces = asm.runs() + [(rom, interpreter)]
    used = sorted((a, a + len(d)) for a, d in pieces)
    for (_, end), (start, _) in zip(used, used[1:]):
        assert end <= start, f'{where}: the interpreter and B8S.ASM overlap at ${start:04X}'
    assert used[-2][1] <= 0xFA00 or used[-1][0] >= 0xFF00, 'the ROM keeps $FA00-$FEFF for itself'
    return flexdisk.program(pieces, asm.start)


def files(clone):
    """[(the name on the disk, its bytes)], in the order they go on."""
    out = [(name, command(clone, where, rom)) for name, where, rom in BUILDS]
    out.append(('B8S.ASM', flexdisk.to_flex_text(open(SOURCE, encoding='latin-1').read())))
    for p in programs(clone):
        out.append((os.path.basename(p) + '.B8S', open(os.path.join(clone, p + '.B8S'), 'rb').read()))
    return out


FREE = os.path.join(places.FLEX, 'free')


def free_files():
    """[(the name on the disk, its bytes)] for banks/computers/flex/software/free/, one folder for each program, in the order they go on."""
    out = []
    for folder in sorted(os.listdir(FREE)):
        if not os.path.isdir(os.path.join(FREE, folder)):
            continue
        for name in sorted(os.listdir(os.path.join(FREE, folder))):
            path = os.path.join(FREE, folder, name)
            if name.endswith('.CMD'):
                out.append((name, open(path, 'rb').read()))
            else:
                out.append((name, flexdisk.to_flex_text(open(path, encoding='latin-1').read())))
    return out


def free_disk(tracks=40, sectors=72, name='FREE', date=None):
    """The free programs' disk."""
    disk = flexdisk.new(tracks, sectors, name, date=date)
    for f, data in free_files():
        disk.write(f, data, date=date)
    return disk


# ---- TSC's editor, assembler and two BASICs are not in the repository: nobody has said that they may be passed on. Whoever has them puts
#      them in this folder, which git leaves alone, and then they are on the disk too. docs/6809.md says where they are found
TSC = os.path.join(places.FLEX, 'ext', 'tsc')


def tsc():
    """The paths of TSC's four, if they are here"""
    there = [os.path.join(TSC, n + '.CMD') for n in ('ASMB', 'BASIC', 'EDIT', 'XBASIC')]
    return there if all(map(os.path.exists, there)) else []


def system_disk(clone=None, tracks=80, sectors=72, name='SYSTEM', date=None, own=True):
    """FLEX's system disk, and with a clone of B8Script, B8Script on it too. own: with TSC's four, if they are here."""
    disk = flexdisk.system(places.FLEX, tracks, sectors, name, date=date, more=tsc() if own else ())
    for f, data in files(clone) if clone else []:
        disk.write(f, data, date=date)
    return disk


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--clone', required=True, help='a clone of github.com/robbbates/B8Script')
    ap.add_argument('image', nargs='?')
    args = ap.parse_args()
    disk = system_disk(os.path.abspath(args.clone))
    for f in disk.files():
        print(f"{f['name']:13}{f['sectors']:5} sectors")
    print(f'{disk.free} sectors free')
    if args.image:
        open(args.image, 'wb').write(bytes(disk.d))
        print(f'{args.image}: {len(disk.d):,} bytes')
