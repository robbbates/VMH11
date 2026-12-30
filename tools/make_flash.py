#!/usr/bin/env python3
"""Join up to 32 ROM images into one file for the flash chip.

    python3 tools/make_flash.py b8script.bin basic.bin

The first goes in ROM bank 0, the second in ROM bank 1, and so on. A - leaves a ROM bank empty.
tools/places.py knows where each of them is. Writes banks/shared/flash.bin: 512K, 32 ROM banks of 16K, which is all of the flash chip.
The five toggles on the board choose one. A ROM of 8K is in the lower half of its ROM bank.
"""
import sys

import places

BANK = 16384            # what PC can reach: 14 bits
BANKS = 32              # what the five toggles can choose from
EMPTY = b'\xff'         # what an erased flash holds
OUT = places.rom('flash.bin')


def join(names):
    if not 1 <= len(names) <= BANKS:
        raise SystemExit(__doc__)
    image = b''
    for number, name in enumerate(names):
        data = b'' if name == '-' else open(places.rom(name), 'rb').read()
        if len(data) > BANK:
            raise SystemExit(f'{name} is {len(data)} bytes, and a ROM bank holds {BANK}')
        image += data.ljust(BANK, EMPTY)
        print(f'ROM bank {number}, from ${number * BANK:05X}: {name if data else "empty"}')
    return image.ljust(BANKS * BANK, EMPTY)


if __name__ == '__main__':
    image = join(sys.argv[1:])
    with open(OUT, 'wb') as f:
        f.write(image)
    print(f'banks/shared/flash.bin: {len(image)} bytes')
