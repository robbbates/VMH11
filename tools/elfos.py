#!/usr/bin/env python3
"""Look into a disk of Elf/OS, and put files on it. Mike Riley's Elf/OS runs in ROM bank 8.

    python3 tools/elfos.py DISK                         what is on it
    python3 tools/elfos.py DISK get /sub/file FILE      a file from it to the PC
    python3 tools/elfos.py DISK put FILE /sub/file      and one from the PC on it
    python3 tools/elfos.py DISK check                   does everything on it hang together?
    python3 tools/elfos.py DISK new MEGABYTES           an empty disk, without the system

DISK is the disk's image by itself, as elfos.disk.gz is (banks/computers/elf/software), or a whole card's image.
tools/card.py puts a disk on a card and takes it off: it is called ELFOS: there.

HOW A DISK IS LAID OUT. Everything is in clusters of 8 sectors, 4K, which Riley calls AUs.
    sector 0            the program that starts the system, and from byte 256 on what the disk is like
    sectors 1 to 16     the kernel
    sector 17 on        a word for each AU: which one is next in its file. $FEFE: none, it is the last. 0: it is free. $FFFF: it is not for files
    then                the files. A directory is one too: 32 bytes for each that is in it
An entry: its first AU (4 bytes), how much of its last AU is used (2), flags, date and time (4), a 0, and its name, which ends with a 0.
All numbers have their high half first.
"""
import gzip
import os
import struct
import sys

FIRST, SECTORS = 0x0C0000, 0x10000                      # where the disk is on the card, in sectors, and the most that it can have: 32 MB
AU = 4096
DIRECTORY, EXECUTABLE, WRITE, HIDDEN = 1, 2, 4, 8


def boot_program():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import asm1802
    import places
    return asm1802.assemble(os.path.join(places.ELF, 'boot.a18')).image(0x100)[1]


class Wrong(Exception):
    pass


class Disk:
    def __init__(self, image):
        self.d = bytearray(image)
        total, kind, self.master = struct.unpack('>IBH', self.d[0x100:0x107])
        if kind != 1 or self.d[0x10A] != 8:
            raise Wrong('this is no disk of Elf/OS, or one with 32-bit AUs, which this program does not know')
        self.count = struct.unpack('>H', self.d[0x10B:0x10D])[0]
        self.root = struct.unpack('>I', self.d[0x12C:0x130])[0]

    @staticmethod
    def new(sectors):
        """An empty disk. (Its numbers are as Riley's own program for a PC makes them)"""
        d = bytearray(sectors * 512)
        count = sectors // 8
        table = count // 256 + 1
        master = 17 + table + 7 & ~7                    # the first AU for files starts at a whole AU
        boot = boot_program()
        d[:len(boot)] = boot
        d[0x100:0x114] = struct.pack('>IBHB2xBHxxxI', sectors, 1, master, 2, 8, count, master)[:20]
        root = master // 8
        d[0x12C:0x13A] = struct.pack('>IHBBBBB3s', root, 0xFFF, 5, 0, 0, 0, 0, b'MD\0')
        words = [0xFFFF if i < root or i >= count else 0 for i in range((master - 17) * 256)]
        words[root] = 0xFEFE
        d[17 * 512:master * 512] = struct.pack(f'>{len(words)}H', *words)
        c = 0xFF                                        # a checksum that some of his programs look at
        for b in d[:511]:
            c = c + b & 255
            c = (c << 1 | c >> 7) & 255
        d[511] = c
        return Disk(d)

    # ---- the table
    def link(self, au):
        at = 17 * 512 + 2 * au
        return self.d[at] << 8 | self.d[at + 1]

    def set_link(self, au, to):
        self.d[17 * 512 + 2 * au:17 * 512 + 2 * au + 2] = struct.pack('>H', to)

    def chain(self, au):
        out = []
        while au != 0xFEFE:
            if au in out or not self.root <= au < self.count:
                raise Wrong(f'the chain of AUs goes wrong at {au:#x}')
            out.append(au)
            au = self.link(au)
        return out

    def free(self):
        return [au for au in range(self.root, self.count) if self.link(au) == 0]

    def take(self):
        au = next((au for au in range(self.root, self.count) if self.link(au) == 0), None)
        if au is None:
            raise Wrong('the disk is full')
        self.set_link(au, 0xFEFE)
        self.d[au * AU:au * AU + AU] = bytes(AU)
        return au

    # ---- directories
    def entries(self, au):
        """(where it is, first AU, bytes in the last, flags, date, time, name)"""
        for a in self.chain(au):
            for at in range(a * AU, a * AU + AU, 32):
                first, last, flags, date, time, _, name = struct.unpack('>IHBHHB20s', self.d[at:at + 32])
                if first:
                    yield at, first, last, flags, date, time, name.split(b'\0')[0].decode('latin-1')

    def find(self, path):
        """The entry of a path, or None. '/' itself is (None, root, ...)"""
        here = (None, self.root, 0xFFF, DIRECTORY, 0, 0, '')
        for part in [p for p in path.split('/') if p]:
            if not here[3] & DIRECTORY:
                return None
            here = next((e for e in self.entries(here[1]) if e[6] == part), None)
            if here is None:
                return None
        return here

    def read(self, path):
        e = self.find(path)
        if e is None:
            raise Wrong(f'{path} is not there')
        aus = self.chain(e[1])
        data = b''.join(self.d[a * AU:a * AU + AU] for a in aus)
        return bytes(data[:(len(aus) - 1) * AU + e[2]])

    def _add(self, path, au, last, flags, when):
        where, _, name = path.strip('/').rpartition('/')
        folder = self.find(where)
        if folder is None:
            raise Wrong(f'there is no directory {where}')
        if not 0 < len(name) < 20:
            raise Wrong(f'{name}: a name has 1 to 19 letters')
        y, m, d, hh, mm, ss = when
        entry = struct.pack('>IHBHHB20s', au, last, flags, y - 1972 << 9 | m << 5 | d, hh << 11 | mm << 5 | ss // 2, 0, name.encode())
        while True:
            for a in self.chain(folder[1]):
                for at in range(a * AU, a * AU + AU, 32):
                    if self.d[at:at + 4] == bytes(4):
                        self.d[at:at + 32] = entry
                        return
            self.set_link(self.chain(folder[1])[-1], self.take())

    def mkdir(self, path, when=(2027, 1, 1, 0, 0, 0)):
        self._add(path, self.take(), 0xFFF, DIRECTORY, when)

    def write(self, path, data, flags=0, when=(2027, 1, 1, 0, 0, 0)):
        if self.find(path):
            self.delete(path)
        aus = [self.take() for _ in range(len(data) // AU + 1)]
        for i, a in enumerate(aus):
            piece = data[i * AU:i * AU + AU]
            self.d[a * AU:a * AU + len(piece)] = piece
            if i:
                self.set_link(aus[i - 1], a)
        self._add(path, aus[0], len(data) % AU, flags, when)

    def delete(self, path):
        e = self.find(path)
        for a in self.chain(e[1]):
            self.set_link(a, 0)
        self.d[e[0]:e[0] + 32] = bytes(32)

    def kernel(self, data):
        if len(data) > 16 * 512:
            raise Wrong('the kernel has more than 16 sectors')
        self.d[512:17 * 512] = data.ljust(16 * 512, b'\0')

    # ---- the whole disk
    def walk(self, au=None, path=''):
        for e in self.entries(self.root if au is None else au):
            yield path + '/' + e[6], e
            if e[3] & DIRECTORY:
                yield from self.walk(e[1], path + '/' + e[6])

    def check(self):
        """A list of what is wrong. Empty: every AU belongs to one file, or is free"""
        wrong, owner = [], {}
        for path, first in [('/', self.root)] + [(p, e[1]) for p, e in self.walk()]:
            try:
                for a in self.chain(first):
                    if a in owner:
                        wrong.append(f'AU {a:#x} is in {owner[a]} and in {path}')
                    owner[a] = path
            except Wrong as e:
                wrong.append(f'{path}: {e}')
        for a in range(self.root, self.count):
            if self.link(a) not in (0, 0xFFFF) and a not in owner:
                wrong.append(f'AU {a:#x} is taken, and no file has it')
        return wrong


def when(date, time):
    return f'{(date >> 9) + 1972}-{date >> 5 & 15:02}-{date & 31:02} {time >> 11:02}:{time >> 5 & 63:02}'


def load(path):
    """(the image's bytes, and how to write them back)"""
    at = FIRST * 512
    if os.path.getsize(path) > at:                      # a whole card
        with open(path, 'rb') as f:
            f.seek(at)
            head = f.read(512)
            f.seek(at)
            size = struct.unpack('>I', head[0x100:0x104])[0] * 512
            data = f.read(size).ljust(size, b'\0')            # (a card's image may end before its disk does)

        def save(d):
            with open(path, 'r+b') as f:
                f.seek(at)
                f.write(d)
        return data, save
    if path.endswith('.gz'):
        return gzip.open(path).read(), lambda d: open(path, 'wb').write(gzip.compress(bytes(d), 9, mtime=0))
    return open(path, 'rb').read(), lambda d: open(path, 'wb').write(d)


# ---- What tools/card.py does with the disk. It is called ELFOS: there
def drive_of(arg):
    return 0 if arg.upper() == 'ELFOS:' else None


def to_card(card, image):
    for n in [n for n in card.sectors if FIRST <= n < FIRST + SECTORS]:
        del card.sectors[n]
    for n in range(0, len(image), 512):
        if any(image[n:n + 512]):
            card.put(FIRST + n // 512, image[n:n + 512])


def on_card(card):
    """The disk's image, or None if none is there. Its first sector says how long it is"""
    size = struct.unpack('>I', card.get(FIRST, 1)[0x100:0x104])[0]
    return card.get(FIRST, size) if 0 < size <= SECTORS else None


def card_command(card, verb, rest):
    """True: the card was changed"""
    if verb == 'add' and len(rest) == 2:
        data, _ = load(rest[1])
        if len(data) > SECTORS * 512:
            raise ValueError(f'{rest[1]} is bigger than the 32 MB that there are for it')
        to_card(card, data)
        print(f'ELFOS: {rest[1]}')
        return True
    if verb == 'take' and len(rest) == 2:
        image = on_card(card)
        if image is None:
            raise ValueError('ELFOS: there is nothing on it')
        open(rest[1], 'wb').write(gzip.compress(image, 9, mtime=0) if rest[1].endswith('.gz') else image)
        print(f'ELFOS: {len(image) // 512:,} sectors to {rest[1]}')
        return False
    if verb == 'del' and len(rest) == 1:
        to_card(card, b'')
        return True
    return None


def card_listing(card):
    image = on_card(card)
    if not image:
        return []
    disk = Disk(image)
    return [f'ELFOS:  a disk of Elf/OS, {sum(not e[3] & DIRECTORY for _, e in disk.walk())} files, {len(disk.free()) * 4:,}K free']


def main(args):
    if not args:
        sys.exit(__doc__)
    what = args[1] if len(args) > 1 else 'dir'
    if what == 'new':
        open(args[0], 'wb').write(Disk.new(int(args[2]) * 2048).d)
        return
    data, save = load(args[0])
    disk = Disk(data)
    if what == 'dir':
        for path, e in disk.walk():
            size = '' if e[3] & DIRECTORY else len(disk.read(path))
            print(f'{size:>7} {when(e[4], e[5])} {"d" if e[3] & 1 else "-"}{"x" if e[3] & 2 else "-"}{"w" if e[3] & 4 else "-"}{"h" if e[3] & 8 else "-"} {path}')
        print(f'{len(disk.free()) * 4}K free')
    elif what == 'get':
        open(args[3], 'wb').write(disk.read(args[2]))
    elif what == 'put':
        disk.write(args[3], open(args[2], 'rb').read())
        save(disk.d)
    elif what == 'check':
        wrong = disk.check()
        print('\n'.join(wrong) or 'Everything on it hangs together.')
        sys.exit(bool(wrong))
    else:
        sys.exit(__doc__)


if __name__ == '__main__':
    try:
        main(sys.argv[1:])
    except Wrong as e:
        sys.exit(str(e))
