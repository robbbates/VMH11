#!/usr/bin/env python3
"""The volumes of the UCSD p-System: what tools/card.py knows of them. It is used from there:

    python3 tools/card.py list CARD.IMG                 everything on the card, the volumes too
    python3 tools/card.py add  CARD.IMG 4: SYSTEM.VOL   a whole volume (a file named .VOL) on to a card, as unit 4
    python3 tools/card.py take CARD.IMG 4: SYSTEM.VOL   and off it, into one file
    python3 tools/card.py new  CARD.IMG 5: WORK         an empty volume with that name. Its size in blocks may
                                                        follow: 4096, which is 2 MB, if it does not
    python3 tools/card.py del  CARD.IMG 5:              a whole volume off the card
    python3 tools/card.py add  CARD.IMG 5: FILE ...     files on to a volume
    python3 tools/card.py take CARD.IMG 5: FOLDER       every file of a volume goes in the folder
    python3 tools/card.py take CARD.IMG 5:ONE.TEXT FOLDER       or only that one
    python3 tools/card.py del  CARD.IMG 5:NAME ...      files off a volume

A unit is 4, 5, 9, 10, 11 or 12: the p-System's own numbers for its six disks. The first is the
one that it starts from. Unit 4 starts at the card's sector 131,072, and each of the others 32,768 sectors
after the one before it. A block of the p-System's is a sector of the card.

A volume, in blocks of 512 bytes:

    0, 1            kept back. Nothing here uses them
    2 to 5          the directory: 78 entries of 26 bytes. The first is the volume itself
    6 and up        the files, each in one piece. The p-System's own K(runch closes the gaps

    the volume      0  first block, 0       2  the block after the directory, 6     4  kind, 0
                    6  the name: its length, and 7 characters       14  how many blocks there are
                    16  how many files      18  a time              20  the date that was set last
    a file          0  its first block      2  the block after its last             4  kind: 2 code, 3 text, 5 data
                    6  the name: its length, and 15 characters      22  how many bytes of the last block count
                    24  its date: month in bits 0-3, day in 4-8, year in 9-15

A text file (its name ends in .TEXT) starts with two blocks for the editor, and then come pages of
two blocks. No line goes on in the next page: what is left of a page is zeros. A line ends with a
carriage return, and blanks at its start are one byte 16 and one that is 32 more than how many. On the
way to a volume a PC's text is made into that, and on the way back it is made into lines again. A name
that ends in .PAS or .TXT becomes .TEXT. --raw moves every byte as it is.
"""
import struct
import time

SECTOR = 512
FIRST, APART = 131072, 32768            # the card's sector of unit 4, and from one to the next: pascal.asm has these too
UNITS = (4, 5, 9, 10, 11, 12)
KINDS = {1: 'bad', 2: 'code', 3: 'text', 4: 'info', 5: 'data', 6: 'graf', 7: 'foto'}
ENDS = {'.CODE': 2, '.TEXT': 3, '.INFO': 4, '.GRAF': 6, '.FOTO': 7}
# the system's own programs are code without such an end, and it runs nothing that is not marked so
ENDS |= {'SYSTEM.' + n: 2 for n in ('PASCAL', 'COMPILER', 'EDITOR', 'FILER', 'LINKER', 'ASSMBLER', 'LIBRARY', 'STARTUP')}


def to_text(data):
    """A PC's text as the p-System keeps it."""
    lines = data.replace(b'\r\n', b'\n').replace(b'\r', b'\n').expandtabs(8).split(b'\n')
    if lines[-1] == b'':
        lines.pop()
    out, page = bytearray(1024), b''
    for line in lines:
        body = line.lstrip(b' ')
        blanks = len(line) - len(body)
        while blanks > 200:                             # (what two bytes can say)
            body, blanks = b' ' + body, blanks - 1
        line = (bytes([16, 32 + blanks]) if blanks > 1 else b' ' * blanks) + body + b'\r'
        if len(line) > 1023:
            raise ValueError('a line of a text is too long: 1,000 characters are the most')
        if len(page) + len(line) > 1023:                # (a page ends with a 0 at least)
            out += page.ljust(1024, b'\0')
            page = b''
        page += line
    return bytes(out + page.ljust(1024, b'\0'))


def from_text(data):
    out = bytearray()
    for i in range(1024, len(data), 1024):
        page, j = data[i:i + 1024], 0
        while j < len(page):
            if page[j] == 16 and j + 1 < len(page):
                out += b' ' * max(0, page[j + 1] - 32)
                j += 1
            elif page[j] == 13:
                out += b'\n'
            elif page[j]:
                out.append(page[j])
            j += 1
    return bytes(out)


day = None                              # (year, month, day) that goes into a directory: today, if it is None


def date_word():
    t = day or time.localtime()
    return t[1] | t[2] << 4 | t[0] % 100 << 9


class Volume:
    """One of the p-System's six on a card."""

    def __init__(self, card, unit):
        if unit not in UNITS:
            raise ValueError(f'{unit}: is none of the p-System\'s disks: they are {", ".join(f"{u}:" for u in UNITS)}')
        self.card, self.unit = card, unit
        self.first = FIRST + UNITS.index(unit) * APART
        self.dir = bytearray(card.get(self.first + 2, 4))

    def there(self):
        h = self.dir
        return h[0:2] == b'\0\0' and h[2:4] in (b'\6\0', b'\12\0') and h[4] & 15 == 0 and 0 < h[6] < 8 and h[16] <= 77

    @property
    def name(self):
        return self.dir[7:7 + self.dir[6]].decode('latin-1')

    @property
    def blocks(self):
        return struct.unpack_from('<H', self.dir, 14)[0]

    def entries(self):
        return [bytes(self.dir[26 * i:26 * i + 26]) for i in range(1, struct.unpack_from('<H', self.dir, 16)[0] + 1)]

    def files(self):
        """[(name, first block, the block after its last, kind, bytes)]"""
        out = []
        for e in self.entries():
            a, b, kind = struct.unpack_from('<3H', e)
            out.append((e[7:7 + min(e[6], 15)].decode('latin-1'), a, b, kind & 15, (b - a - 1) * 512 + struct.unpack_from('<H', e, 22)[0]))
        return out

    def store(self, entries):
        self.dir[26:] = b''.join(entries).ljust(2048 - 26, b'\0')
        struct.pack_into('<H', self.dir, 16, len(entries))
        self.card.put(self.first + 2, bytes(self.dir))

    def clear(self):
        """Every sector of the volume's place on the card."""
        for n in [n for n in self.card.sectors if self.first <= n < self.first + APART]:
            del self.card.sectors[n]
        self.dir = bytearray(2048)

    def format(self, name, blocks=4096):
        name = name.upper().rstrip(':')
        if not 0 < len(name) <= 7 or any(c in name for c in ' :,=$?#*[') or not name.isascii():
            raise ValueError(f'{name} is no name for a volume: 1 to 7 letters and digits')
        if not 10 <= blocks <= 32767:
            raise ValueError('a volume is 10 to 32,767 blocks')
        self.clear()
        struct.pack_into('<3H', self.dir, 0, 0, 6, 0)
        self.dir[6:14] = bytes([len(name)]) + name.encode().ljust(7, b'\0')
        struct.pack_into('<4H', self.dir, 14, blocks, 0, 0, date_word())
        self.store([])

    def load(self, image):
        if len(image) > APART * SECTOR:
            raise ValueError('a volume is 32,768 blocks at the most: 16 MB')
        self.clear()
        self.card.put(self.first, image)
        self.dir = bytearray(self.card.get(self.first + 2, 4))
        if not self.there():
            self.clear()
            raise ValueError('that file is no volume of the p-System')

    def image(self):
        return self.card.get(self.first, self.blocks)

    def read(self, name):
        for found, a, b, kind, length in self.files():
            if found == name.upper():
                return self.card.get(self.first + a, b - a)[:length]
        raise KeyError(name)

    def delete(self, name):
        keep = [e for e, f in zip(self.entries(), self.files()) if f[0] != name.upper()]
        if len(keep) == len(self.entries()):
            raise KeyError(name)
        self.store(keep)

    def write(self, name, data, kind=None):
        """Store a file, in place of one of that name if there is one: in the smallest gap that has room."""
        name = name.upper()
        if not 0 < len(name) <= 15 or any(c in name for c in ' :,=$?#*[') or not name.isascii():
            raise ValueError(f'{name} is no name for a file of the p-System: 15 letters, digits and dots at the most')
        if name in [f[0] for f in self.files()]:
            self.delete(name)
        entries, need = self.entries(), max(1, -(-len(data) // SECTOR))
        if len(entries) == 77:
            raise ValueError(f'{name}: volume {self.name}: has 77 files, and no volume has more')
        edges = [struct.unpack_from('<H', self.dir, 2)[0]] + [f[2] for f in self.files()], [f[1] for f in self.files()] + [self.blocks]
        gaps = [(b - a, a, i) for i, (a, b) in enumerate(zip(*edges)) if b - a >= need]
        if not gaps:
            raise ValueError(f'{name}: volume {self.name}: has no room for it in one piece: K(runch it, in the filer')
        _, at, i = min(gaps)
        if kind is None:
            kind = next((k for end, k in ENDS.items() if name.endswith(end)), 5)
        entry = (struct.pack('<3H', at, at + need, kind) + bytes([len(name)]) + name.encode().ljust(15, b'\0')
                 + struct.pack('<2H', len(data) - (need - 1) * SECTOR, date_word()))
        self.card.put(self.first + at, data.ljust(need * SECTOR, b'\0'))
        self.store(entries[:i] + [entry] + entries[i:])

    # ---- a file from a PC, and back
    def add(self, name, data, raw=False):
        name = name.upper()
        if not raw:
            for end in ('.PAS', '.TXT'):
                if name.endswith(end):
                    name = name[:-4] + '.TEXT'
            if name.endswith('.TEXT'):
                data = to_text(data)
        self.write(name, data)

    def take(self, name, raw=False):
        data = self.read(name)
        return from_text(data) if name.upper().endswith('.TEXT') and not raw else data

    def listing(self):
        out = [f'{self.unit}:{f[0]:16} {f[4]:8}  {KINDS.get(f[3], "?")}' for f in self.files()]
        used = sum(f[2] - f[1] for f in self.files())
        return out + [f'{self.unit}: {self.name}: {len(self.files())} files, {self.blocks - 6 - used:,} of its {self.blocks:,} blocks free']


def unit_of(arg):
    """'5:' or '5:NAME' -> (5, 'NAME'), or None if it does not start with a number and a colon"""
    head, colon, name = arg.partition(':')
    return (int(head), name) if colon and head.isdigit() else None


def command(card, verb, rest, raw, read):
    """What card.py's add, take, del and new do when a unit is named. True: the card was changed."""
    import os
    unit, name = unit_of(rest[0])
    v = Volume(card, unit)
    whole = len(rest) == 2 and not name and rest[1].upper().endswith('.VOL')
    if verb == 'new' and not name and len(rest) in (2, 3):
        v.format(rest[1], int(rest[2]) if len(rest) == 3 else 4096)
        return True
    if verb == 'add' and whole:
        v.load(read(rest[1]))
        return True
    if not v.there():
        raise ValueError(f'unit {unit}: has no volume on it')
    if verb == 'add' and not name and len(rest) > 1:
        for file in rest[1:]:
            v.add(os.path.basename(file), read(file), raw)
        return True
    if verb == 'take' and whole:
        open(rest[1], 'wb').write(v.image())
        return False
    if verb == 'take' and len(rest) == 2:
        os.makedirs(rest[1], exist_ok=True)
        for one in [name.upper()] if name else [f[0] for f in v.files()]:
            data = v.take(one, raw)
            open(os.path.join(rest[1], os.path.basename(one)), 'wb').write(data)
            print(f'{unit}:{one:16} {len(data):8}')
        return False
    if verb == 'del':
        if not name:
            v.clear()
        for one in rest if name else ():
            Volume(card, unit_of(one)[0]).delete(unit_of(one)[1])
        return True
    return None


if __name__ == '__main__':
    print(__doc__)
