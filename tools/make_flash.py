#!/usr/bin/env python3
"""Join up to 32 ROM images into one file for the flash chip.

    python3 tools/make_flash.py b8script.bin basic.bin
    python3 tools/make_flash.py --power-up test.bin freerun3.bin freerun2.bin freerun.bin

The first goes in ROM bank 0, the second in ROM bank 1, and so on. A - leaves a ROM bank empty.
tools/places.py knows where each of them is. Writes banks/shared/flash.bin: 512K, 32 ROM banks of 16K, which is all of the flash chip.
--power-up writes banks/shared/power-up.bin: flash.bin as it is, but with these in its last ROM banks. That one is for a new
board: only there is any use for the free runs.
The five toggles on the board choose one. A ROM of 8K is in the lower half of its ROM bank.
"""
import os
import sys

import places

BANK = 16384            # what PC can reach: 14 bits
BANKS = 32              # what the five toggles can choose from
EMPTY = b'\xff'         # what an erased flash holds
OUT = places.rom('flash.bin')
NEW = places.rom('power-up.bin')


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
    names, out = sys.argv[1:], OUT
    if names[:1] == ['--power-up']:
        last, out = join(names[1:])[:len(names[1:]) * BANK], NEW
        image = open(OUT, 'rb').read()[:-len(last)] + last
    else:
        image = join(names)
    with open(out, 'wb') as f:
        f.write(image)
    print(f'banks/shared/{os.path.basename(out)}: {len(image)} bytes')
