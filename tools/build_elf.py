#!/usr/bin/env python3
"""The 1802 code that ROM bank 8 has in it and puts into RAM, and our own programs for the ELF. tools/build_roms.sh calls this first.

    python3 tools/build_elf.py                      all of it
    python3 tools/build_elf.py card CARD.IMG        an SD card with our programs, the Studio II's games, and Elf/OS's disk

software/bios.a18 becomes bios.low, which goes to $F500, and bios.top, from $FF00 on. What is in between is the machine's own.
software/console.a18, what a Studio II's game needs, becomes console.low, which goes to $0000, and console.dig, which goes to $0210.
software/elf/NAME.a18 becomes NAME.ELF: just its bytes, as they go to $0000 and on. The games are in software/studio2/.
"""
import gzip
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asm1802                                          # noqa: E402
import card as cardfile                                 # noqa: E402
import elfos                                            # noqa: E402
import places                                           # noqa: E402


def files():
    """What goes on the card, into its folder TXT: {name: bytes}"""
    return {name: open(os.path.join(places.ELF, folder, name), 'rb').read() for folder, ending in (('elf', '.ELF'), ('studio2', '.ST2'))
            for name in sorted(os.listdir(os.path.join(places.ELF, folder))) if name.endswith(ending)}


def new_card():
    card = cardfile.Card()
    card.format()
    for name, data in files().items():
        card.write(name.encode(), data)
    card.put(elfos.FIRST, gzip.open(os.path.join(places.ELF, 'elfos.disk.gz')).read())
    return card


def main():
    if sys.argv[1:2] == ['card']:
        return new_card().save(sys.argv[2])
    at, code = asm1802.assemble(os.path.join(places.ELF, 'bios.a18')).image()
    low, top = code[:0xFE00 - at].rstrip(b'\0'), code[0xFF00 - at:]
    # (console.low ends with a branch to $00, and that 0 belongs to it)
    code = asm1802.assemble(os.path.join(places.ELF, 'console.a18')).image()[1]
    for name, part in (('bios.low', low), ('bios.top', top), ('console.low', code[:0x200].rstrip(b'\0') + b'\0'), ('console.dig', code[0x210:])):
        open(os.path.join(places.ELF, name), 'wb').write(part)
        print(f'{len(part):6} {name}')
    folder = os.path.join(places.ELF, 'elf')
    for source in sorted(f for f in os.listdir(folder) if f.endswith('.a18')):
        name = source[:-4].upper() + '.ELF'
        code = asm1802.assemble(os.path.join(folder, source)).image()[1]
        open(os.path.join(folder, name), 'wb').write(code)
        print(f'{len(code):6} {name}')


if __name__ == '__main__':
    main()
