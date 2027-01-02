#!/usr/bin/env python3
"""CP/M-65, David Given's CP/M for the 6502, for ROM bank 11: its disk, and files on and off it.

    python3 tools/cpm65.py card CARD.IMG            CP/M-65 and its programs on to a card. A new card if there is none. Files of your own stay
    python3 tools/card.py add CARD.IMG CPM65: FILE ...      files on to its drive
    python3 tools/card.py take CARD.IMG CPM65: FOLDER       every file of it, or with CPM65:NAME that one
    python3 tools/card.py del CARD.IMG CPM65:NAME ...       and off it
    python3 tools/cpm65.py rom                      software/cpm65/boot.bin, which the ROM puts into page $FF
    python3 tools/cpm65.py fetch CLONE              the files of software/cpm65/disk/ once more, out of a clone of davidgiven/cpm65 that has been built

THIS IS NOT THE CP/M OF ROM BANK 9. That one runs on a Z80, and the programs of the one mean nothing to the processor of the other, though both are called
.COM. So this drive is no letter of that CP/M, and neither of the two systems can see the other's. And no program gets on to the wrong one: see is_6502.

WHERE IT IS. One drive of 4 MB, from the card's sector 507,904 ($07C000) on: in the 8 MB between the PDP-8's last disk and the Z80's drive A:. It is laid out as those
drives are, but its blocks have 2K and not 16K,
and its directory 256 entries and not 512. card.py's class Drive reads it. In front of its directory is track 0, and there, to the first 32K, is CP/M itself: our BIOS, bios.asm, and behind it
the BDOS, moved to the place where it is to run.
"""
import glob
import os
import sys

import places

FILES = os.path.join(places.CPM65, 'disk')              # what goes on the drive
MARK = 0x4C                                             # a program's fifth byte: a JMP to the BDOS. The two bytes of its address are 0, until the CCP fills them in
LOOKS = 251                                             # bios.asm's SOON: so many looks for a key are a hundredth of a second (measured)


def assembled(name, **names):
    import asm65
    a = asm65.Assembler(open(os.path.join(places.CPM65, name)).read(), names)
    a.run()
    low, high = min(a.mem), max(a.mem)
    return bytes(a.mem.get(x, 0) for x in range(low, high + 1)), a.names


def moved(program, page, zero):
    """A program as it has to be to stand at that page of memory, and to have its part of page $00 from zero on. bios.asm's RELOC does the same."""
    out, at = bytearray(program), program[2] | program[3] << 8
    for more in zero, page:
        where = 0
        for half in (h for b in program[at:] for h in (b >> 4, b & 15)):
            if half == 15: break
            where += half
            if half != 14: out[where] = out[where] + more & 255
        while True:                                     # the next list begins with a byte of its own
            at += 1
            if 15 in (program[at - 1] >> 4, program[at - 1] & 15): break
    return bytes(out)


def system():
    """CP/M itself, as boot.asm reads it: whole sectors. And the names in bios.asm."""
    bdos = open(os.path.join(places.CPM65, 'BDOS.SYS'), 'rb').read()
    _, names = assembled('bios.asm', TOPAGE=0, LOOKS=LOOKS)
    at = names['BDOS']
    pages = (at - 0x200 + len(bdos) + 511) // 512 * 2   # (boot.asm stops where a page ends, and that has to be where a sector does)
    bios, _ = assembled('bios.asm', TOPAGE=2 + pages, LOOKS=LOOKS)
    return (bios.ljust(at - 0x200, b'\0') + moved(bdos, at >> 8, names['FREEZP'])).ljust(pages * 256, b'\0'), names


def is_6502(name, data):
    """Is this a program for CP/M-65? Then its header says so. A program for the other CP/M has 8080 code there. None: it is no program at all."""
    return None if not name.upper().endswith('.COM') else len(data) > 7 and data[4:7] == bytes([MARK, 0, 0]) and data[2] | data[3] << 8 < len(data) + 128


def drive(card):
    import card as cardfile

    class Drive(cardfile.Drive):
        ENTRIES, BLOCK, BLOCKS = 256, 2048, 2040        # bios.asm has the same, and says why
    d = Drive(card, -1)                                 # one drive's length before the Z80's A:
    d.letter = 'CPM65'
    return d


def there(card):
    d = drive(card)
    return card.get(d.first - cardtrack())[0] == MARK and d.formatted()


def cardtrack():
    import card as cardfile
    return cardfile.TRACK_SECTORS


def files():
    return {name: open(os.path.join(FILES, name), 'rb').read() for name in sorted(os.listdir(FILES))}


def put(card):
    """CP/M-65 on to the card, and its programs on to the drive."""
    d = drive(card)
    card.put(d.first - cardtrack(), system()[0])
    if not d.formatted(): d.format()
    for name, data in files().items(): d.write(name, data.ljust(-(-len(data) // 128) * 128, b'\0'))


# ---- What tools/card.py does with it
def drive_of(arg):
    return 0 if arg.upper().startswith('CPM65:') else None


def card_command(card, verb, rest):
    """True: the card was changed"""
    d, one = drive(card), rest[0].partition(':')[2].upper()
    if not there(card): raise ValueError('CPM65: there is no CP/M-65 on this card: python3 tools/cpm65.py card CARD.IMG')
    try:
        if verb == 'add' and not one and len(rest) > 1:
            for path in rest[1:]:
                name, data = os.path.basename(path), open(path, 'rb').read()
                if is_6502(name, data) is False:
                    raise ValueError(f'{name} is not for CP/M-65: it is a program for an 8080 or a Z80. The drives for those are A: to P:')
                d.add(name, data)
                print(f'CPM65:{name}')
            return True
        if verb == 'take' and len(rest) == 2:
            os.makedirs(rest[1], exist_ok=True)
            for name in [one] if one else sorted(d.files()):
                data = d.take(name)
                open(os.path.join(rest[1], name.rpartition(':')[2]), 'wb').write(data)
                print(f'CPM65:{name:12} {len(data):8}')
            return False
        if verb == 'del' and one:
            for name in rest: d.delete(name.partition(':')[2])
            return True
    except KeyError as e:
        raise ValueError(f'CPM65: has no file {e.args[0]}')
    return None


def card_listing(card):
    if not there(card): return []
    d = drive(card)
    blocks, entries = d.free()
    return [f'CPM65:{name:12} {len(data):8}' for name, data in sorted(d.files().items())] + [f'CPM65: {len(d.files())} files, {blocks * 2:,}K and {entries} directory entries free']


# ---- From a clone that has been built: {its name on the drive: where it is, under .obj}
WANTED = {
    'CCP.SYS': 'src/+ccp/ccp',
    **{f'{n.upper()}.COM': f'apps/+{n}/*' for n in 'asm attr bedit capsdrv cls copy cpuinfo devices dinfo dump kbdtest life ls more objdump qe scrntest stat submit'.split()},
    'ATBASIC.COM': 'third_party/altirrabasic/+altirrabasic/third_party/altirrabasic/*.com', 'DS.COM': 'third_party/dwarfstar/+dwarfstar/dwarfstar',
    'LBFORTH.COM': 'third_party/lbforth/+lbforth/lbforth', 'Z65.COM': 'third_party/z65/+z65/z65',
    'PINT.COM': 'third_party/pascal-m/+pint/pint', 'PLOAD.COM': 'third_party/pascal-m/+loader/loader', 'PASC.OBB': 'third_party/pascal-m/+pasc-obb/out.obb'}
TEXTS = ['apps/bedit.asm', 'apps/cls.asm', 'apps/dump.asm', 'apps/ls.asm', 'apps/cpm65.inc', 'apps/drivers.inc', 'cpmfs/asm.txt', 'cpmfs/atbasic.txt', 'cpmfs/bedit.txt',
         'cpmfs/demo.sub', 'cpmfs/hello.asm', 'cpmfs/hello.pas', 'cpmfs/triangle.frt', 'third_party/dwarfstar/ds.txt']


def text(data):
    """As CP/M has one: CR LF, and filled up with Ctrl-Z."""
    data = data.replace(b'\r', b'').replace(b'\n', b'\r\n')
    return data.ljust((len(data) // 128 + 1) * 128, b'\x1a')


def fetch(clone):
    found = {}
    for name, where in {**WANTED, 'BDOS.SYS': 'src/bdos/+bdos/bdos'}.items():
        one = [p for p in glob.glob(os.path.join(clone, '.obj', where)) if os.path.isfile(p) and not p.endswith(('.elf', '.sh', '.sym', '.map'))]
        if len(one) != 1: raise SystemExit(f'{name}: {one or "not built"}')
        found[name] = open(one[0], 'rb').read()
    for where in TEXTS: found[os.path.basename(where).upper()] = text(open(os.path.join(clone, where), 'rb').read())
    os.makedirs(FILES, exist_ok=True)
    for name, data in found.items(): open(os.path.join(places.CPM65 if name == 'BDOS.SYS' else FILES, name), 'wb').write(data)
    print(f'{len(found)} files, {sum(map(len, found.values())):,} bytes')


def main(args):
    import card as cardfile
    if args == ['rom']:
        open(os.path.join(places.CPM65, 'boot.bin'), 'wb').write(assembled('boot.asm')[0])
    elif args[:1] == ['fetch'] and len(args) == 2:
        fetch(args[1])
    elif args[:1] == ['card'] and len(args) == 2:
        card = cardfile.Card.load(args[1]) if os.path.exists(args[1]) else cardfile.Card()
        if not card.ours(): card.format()
        put(card)
        cardfile.save(args[1], card)
        open(args[1] + '.CPM65-LICENSE.txt', 'w').write(open(os.path.join(places.CPM65, 'LICENSE.txt')).read())
        print('\n'.join(card_listing(card)[-1:]))
    else:
        raise SystemExit(__doc__)


if __name__ == '__main__':
    main(sys.argv[1:])
