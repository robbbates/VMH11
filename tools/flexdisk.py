#!/usr/bin/env python3
"""FLEX disk images: what is on one, files off it and on to it, and a new empty one.

    python3 tools/flexdisk.py list  DISK.DSK                 what is on it
    python3 tools/flexdisk.py get   DISK.DSK NAME.EXT [to]   a file off it, as its bytes are
    python3 tools/flexdisk.py text  DISK.DSK NAME.EXT [to]   a text file off it, as text for this computer
    python3 tools/flexdisk.py put   DISK.DSK file [NAME.EXT] a file on to it (--text: a text file of this computer's)
    python3 tools/flexdisk.py del   DISK.DSK NAME.EXT        delete one
    python3 tools/flexdisk.py new   DISK.DSK [tracks sectors [name]]    a new disk with nothing on it: 80 tracks of 72

tools/card.py puts such an image on a drive of the SD card and takes it off. docs/6809.md says how FLEX is used.

A FLEX disk, in short. TSC's "FLEX Advanced Programmer's Guide" has it in full.

  Sectors are 256 bytes. Tracks count from 0 and the sectors of a track from 1. In the image they stand one after
  another: track 0's sectors, then track 1's, and so on. The disk says itself how many sectors a track has.

  Track 0 belongs to FLEX:
    sectors 1, 2    the boot program. Its bytes 5 and 6 are the track and sector where FLEX.SYS begins (LINK puts them there)
    sector 3        the System Information Record: the disk's name and number, where the chain of free sectors begins
                    and ends and how long it is, a date, and the highest track and the highest sector
    sector 4        not used
    sectors 5 up    the directory: ten entries of 24 bytes in each sector, after 16 bytes of heading

  Every sector but the boot program's begins with four bytes: the track and sector of the next one in its chain
  (0, 0 in the last) and the sector's number in its file, from 1. So a file is a chain of sectors with 252 bytes in
  each, and the free sectors are one more chain.

  A file that programs read here and there ("random") has two more sectors in front, which list where its sectors
  are: three bytes for each run of sectors that follow one another, track, sector and how many.

  A text file has a CR at the end of each line, and a row of spaces may be two bytes: 9 and how many. Zeros in it count
  for nothing: its last sector is filled up with them.

  A program (.CMD, .BIN, .SYS) is a row of records: 2, address (two bytes, high first), count, and so many bytes that go
  there; or $16 and the address to start at.

Some images have fewer sectors on track 0 than on the others, as their disks had: track 0 was written at the lower
density. The image's length tells: it is then shorter than tracks x sectors.
"""
import datetime
import sys

SECTOR = 256
DATA = SECTOR - 4               # bytes of a file in each of its sectors
ENTRY = 24                      # bytes of a directory entry
ENTRIES = 10                    # in a directory sector, after 16 bytes
SIR = 3                         # the System Information Record is track 0, sector 3
DIR = 5                         # the directory begins at track 0, sector 5


class NotFlex(Exception):
    """This is no FLEX disk, or it is a broken one."""


class Disk:
    def __init__(self, data):
        self.d = bytearray(data)
        if len(self.d) < 6 * SECTOR:
            raise NotFlex('too short to be a FLEX disk')
        sir = self.d[2 * SECTOR:3 * SECTOR]
        self.tracks = sir[38] + 1                       # the highest track is written there, and they count from 0
        self.sectors = sir[39]                          # sectors on a track: the highest sector, and they count from 1
        if not self.sectors or sir[38] == 0:
            raise NotFlex('no numbers of tracks and sectors where a FLEX disk has them')
        # track 0 may be shorter than the others: the image's length tells
        whole = self.tracks * self.sectors
        have = len(self.d) // SECTOR
        self.track0 = self.sectors
        if have < whole and whole - have < self.sectors:
            self.track0 = self.sectors - (whole - have)
        if self.track0 < DIR:
            raise NotFlex('track 0 is too short')

    # ---------------------------------------------------------------- sectors
    def at(self, track, sector):
        """Where in the image a sector begins."""
        if track >= self.tracks or not 1 <= sector <= (self.track0 if track == 0 else self.sectors):
            raise NotFlex(f'track {track}, sector {sector}: there is none on this disk')
        n = sector - 1 if track == 0 else self.track0 + (track - 1) * self.sectors + sector - 1
        if (n + 1) * SECTOR > len(self.d):
            raise NotFlex(f'track {track}, sector {sector}: the image ends before it')
        return n * SECTOR

    def sector(self, track, sector):
        at = self.at(track, sector)
        return self.d[at:at + SECTOR]

    def chain(self, track, sector):
        """The sectors of a chain, as (track, sector), from the one given to the last."""
        seen = []
        while (track, sector) != (0, 0):
            if (track, sector) in seen:
                raise NotFlex(f'a chain goes round at track {track}, sector {sector}')
            seen.append((track, sector))
            s = self.sector(track, sector)
            track, sector = s[0], s[1]
        return seen

    # ---------------------------------------------------------------- the System Information Record
    @property
    def sir(self):
        return memoryview(self.d)[2 * SECTOR:3 * SECTOR]

    @property
    def name(self):
        return bytes(self.sir[16:27]).rstrip(b'\0').decode('latin1')

    @property
    def number(self):
        return self.sir[27] << 8 | self.sir[28]

    @property
    def free(self):
        return self.sir[33] << 8 | self.sir[34]

    # ---------------------------------------------------------------- the directory
    def entries(self):
        """Every place in the directory, as (where in the image, its 24 bytes), in order."""
        for track, sector in self.chain(0, DIR):
            at = self.at(track, sector)
            for i in range(ENTRIES):
                e = at + 16 + i * ENTRY
                yield e, self.d[e:e + ENTRY]

    def files(self):
        """The files: a dict for each, in the order of the directory."""
        out = []
        for at, e in self.entries():
            if e[0] == 0:
                break                                   # never used: nothing comes after it
            if e[0] & 0x80:
                continue                                # deleted
            name = bytes(e[0:8]).rstrip(b'\0').decode('latin1') + '.' + bytes(e[8:11]).rstrip(b'\0').decode('latin1')
            out.append(dict(name=name, at=at, start=(e[13], e[14]), end=(e[15], e[16]), sectors=e[17] << 8 | e[18],
                            random=e[19], date=(e[21], e[22], e[23])))
        return out

    def find(self, name):
        for f in self.files():
            if f['name'].upper() == name.upper():
                return f
        raise KeyError(name)

    def read(self, name):
        """A file's bytes, as they are in its sectors: the last sector whole."""
        f = self.find(name)
        chain = self.chain(*f['start'])
        if f['random']:
            chain = chain[2:]                           # the two sectors that list where the others are
        return b''.join(bytes(self.sector(t, s)[4:]) for t, s in chain)

    def read_text(self, name):
        return from_flex_text(self.read(name))

    # ---------------------------------------------------------------- changing a disk
    def take(self, count):
        """Take sectors off the front of the free chain."""
        sir = self.sir
        if count > self.free:
            raise NotFlex(f'the disk is full: {count} sectors are wanted, and {self.free} are free')
        got = []
        track, sector = sir[29], sir[30]
        for _ in range(count):
            got.append((track, sector))
            s = self.sector(track, sector)
            track, sector = s[0], s[1]
        left = self.free - count
        sir[29], sir[30] = (track, sector) if left else (0, 0)
        if not left:
            sir[31], sir[32] = 0, 0
        sir[33], sir[34] = left >> 8, left & 255
        return got

    def write(self, name, data, random=0, date=None, as_given=False):
        """Put a file on the disk, in place of one of that name if there is one. The name is stored in capitals,
        or with as_given as it is given: some disks have names in small letters, which their programs ask for so."""
        base, _, ext = name.upper().partition('.')
        if not 1 <= len(base) <= 8 or len(ext) > 3 or not (base + ext).replace('-', '').replace('_', '').isalnum() or not base[0].isalpha():
            raise NotFlex(f'{name}: a FLEX name is a letter and up to seven more letters, digits, - or _, then a dot and up to three')
        data = bytes(data)
        count = max(1, -(-len(data) // DATA))
        try:                                            # (the old file stays if the new one will not fit)
            old = self.find(name)['sectors']
        except KeyError:
            old = None
        if count + (2 if random else 0) > self.free + (old or 0):
            raise NotFlex(f'the disk is full: {count} sectors are wanted, and {self.free} are free')
        if old is not None:
            self.delete(name)
        slot = next((at for at, e in self.entries() if e[0] == 0 or e[0] & 0x80), None)
        if slot is None:
            raise NotFlex('the directory is full')       # (FLEX itself would make it longer. This does not.)
        got = self.take(count + (2 if random else 0))
        body = got[2:] if random else got
        for i, (track, sector) in enumerate(got):
            at = self.at(track, sector)
            nxt = got[i + 1] if i + 1 < len(got) else (0, 0)
            self.d[at:at + SECTOR] = bytes(SECTOR)
            self.d[at], self.d[at + 1] = nxt
        for i, (track, sector) in enumerate(body):
            at = self.at(track, sector)
            self.d[at + 2], self.d[at + 3] = (i + 1) >> 8, (i + 1) & 255
            piece = data[i * DATA:(i + 1) * DATA]
            self.d[at + 4:at + 4 + len(piece)] = piece
        if random:                                      # the list of where the sectors are: runs that follow one another
            runs = []
            for track, sector in body:
                last = runs[-1] if runs else None
                follows = last and last[2] < 255 and (last[0], last[1] + last[2]) == (track, sector)
                if follows:
                    last[2] += 1
                else:
                    runs.append([track, sector, 1])
            listed = b''.join(bytes(r) for r in runs)
            if len(listed) > 2 * DATA:
                raise NotFlex(f'{name}: it lies in too many pieces for a file of that kind')
            for i in range(2):
                at = self.at(*got[i])
                piece = listed[i * DATA:(i + 1) * DATA]
                self.d[at + 4:at + 4 + len(piece)] = piece
        date = date or today()
        e = bytearray(ENTRY)
        if as_given:
            base, _, ext = name.partition('.')
        e[0:len(base)] = base.encode()
        e[8:8 + len(ext)] = ext.encode()
        e[13], e[14] = got[0]
        e[15], e[16] = got[-1]
        e[17], e[18] = len(got) >> 8, len(got) & 255
        e[19] = 2 if random else 0
        e[21], e[22], e[23] = date
        self.d[slot:slot + ENTRY] = e

    def write_text(self, name, text):
        self.write(name, to_flex_text(text))

    def delete(self, name):
        """Delete a file: its sectors go to the end of the free chain, as FLEX does it."""
        f = self.find(name)
        sir = self.sir
        first, last = f['start'], f['end']
        if self.free:
            at = self.at(sir[31], sir[32])
            self.d[at], self.d[at + 1] = first
        else:
            sir[29], sir[30] = first
        sir[31], sir[32] = last
        left = self.free + f['sectors']
        sir[33], sir[34] = left >> 8, left & 255
        self.d[f['at']] = 0xFF                          # FLEX marks a deleted name: its first byte is $FF

    def link(self, name='FLEX.SYS'):
        """What FLEX's LINK does: write where the file begins into the boot sector, for whatever loads FLEX."""
        f = self.find(name)
        self.d[5], self.d[6] = f['start']


def today():
    t = datetime.date.today()
    return t.month, t.day, t.year % 100


def new(tracks=80, sectors=72, name='VMH11', number=1, date=None):
    """A new disk with nothing on it, as NEWDISK leaves one: all of track 0 the directory, every other sector free."""
    if not 2 <= tracks <= 256 or not DIR + 1 <= sectors <= 255:
        raise NotFlex('a disk has 2 to 256 tracks, and 6 to 255 sectors on each')
    d = bytearray(tracks * sectors * SECTOR)

    def at(track, sector):
        return (track * sectors + sector - 1) * SECTOR
    for sector in range(DIR, sectors):                  # the directory: track 0 from sector 5 to its end, in a chain
        d[at(0, sector)], d[at(0, sector) + 1] = 0, sector + 1
    for track in range(1, tracks):                      # the free chain: every sector of every other track
        for sector in range(1, sectors + 1):
            nxt = (track, sector + 1) if sector < sectors else (track + 1, 1) if track + 1 < tracks else (0, 0)
            d[at(track, sector)], d[at(track, sector) + 1] = nxt
    sir = memoryview(d)[2 * SECTOR:3 * SECTOR]
    label = name.upper().encode()[:11]
    sir[16:16 + len(label)] = label
    sir[27], sir[28] = number >> 8, number & 255
    sir[29], sir[30] = 1, 1
    sir[31], sir[32] = tracks - 1, sectors
    free = (tracks - 1) * sectors
    sir[33], sir[34] = free >> 8, free & 255
    sir[35], sir[36], sir[37] = date or today()
    sir[38], sir[39] = tracks - 1, sectors
    return Disk(d)


def system(folder, tracks=80, sectors=72, name='SYSTEM', date=None, more=()):
    """A FLEX system disk from the folder: FLEX.COR in it as FLEX.SYS, linked, every .CMD and .SYS file, and
    STARTUP.TXT, the command line FLEX runs when it starts, as a FLEX text file. And the files whose paths are in more."""
    import os
    disk = new(tracks, sectors, name, date=date)
    disk.write('FLEX.SYS', open(os.path.join(folder, 'FLEX.COR'), 'rb').read(), date=date)
    for f in sorted(os.listdir(folder)):
        if f.endswith(('.CMD', '.SYS')):
            disk.write(f, open(os.path.join(folder, f), 'rb').read(), date=date)
    for path in more:
        disk.write(os.path.basename(path), open(path, 'rb').read(), date=date)
    if os.path.exists(os.path.join(folder, 'STARTUP.TXT')):
        disk.write('STARTUP.TXT', to_flex_text(open(os.path.join(folder, 'STARTUP.TXT')).read()), date=date)
    disk.link()
    return disk


def from_flex_text(data):
    """A FLEX text file as text: CR ends a line (and CR LF, which some disks have), 9 and a count is so many spaces,
    and zeros are nothing."""
    out, i = [], 0
    while i < len(data):
        c = data[i]
        i += 1
        if c == 9 and i < len(data):
            out.append(' ' * data[i])
            i += 1
        elif c == 13:
            out.append('\n')
            if i < len(data) and data[i] == 10:
                i += 1
        elif c:
            out.append(chr(c))
    return ''.join(out)


def to_flex_text(text):
    """Text as a FLEX text file. Spaces are left as they are: FLEX's own programs pack them, and read both."""
    return text.replace('\r\n', '\n').replace('\n', '\r').encode('latin1')


def records(data):
    """A program file as [(address, bytes)], and the address it starts at (None if it gives none)."""
    out, start, i = [], None, 0
    while i < len(data):
        if data[i] == 2 and i + 4 <= len(data):
            address, count = data[i + 1] << 8 | data[i + 2], data[i + 3]
            out.append((address, bytes(data[i + 4:i + 4 + count])))
            i += 4 + count
        elif data[i] == 0x16 and i + 3 <= len(data):
            start = data[i + 1] << 8 | data[i + 2]
            i += 3
        else:
            i += 1                                      # zeros fill a sector up
    return out, start


def program(pieces, start=None):
    """A program file from [(address, bytes)] and the address it starts at."""
    out = bytearray()
    for address, data in pieces:
        for i in range(0, len(data), 255):
            piece = data[i:i + 255]
            out += bytes([2, (address + i) >> 8, (address + i) & 255, len(piece)]) + piece
    if start is not None:
        out += bytes([0x16, start >> 8, start & 255])
    return bytes(out)


# ---------------------------------------------------------------- FLEX's drives on the SD card
#  tools/card.py hands these the card when a drive is named as 0: to 3:. 6809.asm has the same numbers
CARD_FIRST = 327680             # the card's sector where drive 0 begins: its 160th MB
CARD_DRIVE = 32768              # card sectors for each drive: 16 MB, more than FLEX can count (65,535 sectors)
CARD_SECTOR = 512               # a card sector is two of FLEX's, in the image's own order
CARD_DRIVES = 4


def drive_of(arg):
    """'1:' or '1:NAME' -> (1, 'NAME'), or None if it does not name one of FLEX's drives."""
    head, colon, name = arg.partition(':')
    return (int(head), name) if colon and len(head) == 1 and head.isdigit() and int(head) < CARD_DRIVES else None


def plain(disk):
    """The disk's image with every track as long as the others: a shorter track 0 is filled out with zeros. The ROM
    finds a sector as (track x sectors on a track + sector - 1) x 256 into the image, so it needs this."""
    if disk.track0 == disk.sectors:
        return bytes(disk.d)
    short = disk.track0 * SECTOR
    return bytes(disk.d[:short]) + bytes((disk.sectors - disk.track0) * SECTOR) + bytes(disk.d[short:])


def on_card(card, d):
    """The FLEX disk on drive d of the card, or None if the drive has none."""
    first = CARD_FIRST + d * CARD_DRIVE
    head = card.get(first, 2)                           # track 0's sectors 1 to 4: the SIR is the third
    sir = head[2 * SECTOR:3 * SECTOR]
    if not sir[39] or not sir[38]:
        return None
    length = (sir[38] + 1) * sir[39] * SECTOR
    return Disk(card.get(first, (length + CARD_SECTOR - 1) // CARD_SECTOR)[:length])


def to_card(card, d, image):
    """A disk's image on to drive d, as it is: two of its sectors in each of the card's, from the drive's first.
    Whatever the drive had after it is cleared."""
    first = CARD_FIRST + d * CARD_DRIVE
    if len(image) > CARD_DRIVE * CARD_SECTOR:
        raise NotFlex(f'the image is {len(image):,} bytes, and a drive holds {CARD_DRIVE * CARD_SECTOR:,}')
    for n in [n for n in card.sectors if first <= n < first + CARD_DRIVE]:
        del card.sectors[n]
    card.put(first, image)


TEXT = ('.TXT', '.ASM', '.BAS', '.B8S', '.DOC', '.TEX')     # files that card.py stores as text unless --raw


def card_command(card, verb, rest, raw, read):
    """What card.py's new, add, take and del do when one of FLEX's drives is named. True: the card was changed."""
    import os
    d, name = drive_of(rest[0])
    whole = len(rest) == 2 and not name and rest[1].upper().endswith('.DSK')
    if verb == 'new' and not name and len(rest) in (2, 4):
        tracks, sectors = (int(rest[2]), int(rest[3])) if len(rest) == 4 else (80, 72)
        to_card(card, d, new(tracks, sectors, rest[1].upper()).d)
        return True
    if verb == 'add' and whole:
        disk = Disk(read(rest[1]))
        to_card(card, d, plain(disk))
        if disk.track0 != disk.sectors:
            print(f'{rest[1]}: its track 0 has {disk.track0} sectors and the rest {disk.sectors}: '
                  f'track 0 is filled out with zeros on the card')
        return True
    if verb == 'del' and not name and len(rest) == 1:
        to_card(card, d, b'')
        return True
    disk = on_card(card, d)
    if disk is None:
        raise ValueError(f'drive {d}: has no FLEX disk on it')
    if verb == 'add' and not name and len(rest) > 1:
        for file in rest[1:]:
            data, base = read(file), os.path.basename(file).upper()
            if not raw and base.endswith(TEXT):
                disk.write_text(base, data.decode('latin1'))
            else:
                disk.write(base, data)
        to_card(card, d, bytes(disk.d))
        return True
    if verb == 'take' and whole:
        open(rest[1], 'wb').write(disk.d)
        return False
    if verb == 'take' and len(rest) == 2:
        os.makedirs(rest[1], exist_ok=True)
        for f in [disk.find(name)] if name else disk.files():
            text = not raw and f['name'].endswith(TEXT)
            data = disk.read_text(f['name']).encode('latin1') if text else disk.read(f['name'])
            open(os.path.join(rest[1], f['name']), 'wb').write(data)
            print(f'{d}:{f["name"]:13} {len(data):8}')
        return False
    if verb == 'del':
        for one in rest:
            disk.delete(drive_of(one)[1].upper())
        to_card(card, d, bytes(disk.d))
        return True
    return None


def card_listing(card):
    out = []
    for d in range(CARD_DRIVES):
        disk = on_card(card, d)
        if disk:
            out += [f'{d}:{f["name"]:13} {f["sectors"] * DATA:8}' for f in disk.files()]
            out += [f'{d}: {disk.name or "(no name)"} #{disk.number}, {disk.tracks} tracks of {disk.sectors} sectors, '
                    f'{len(disk.files())} files, {disk.free:,} sectors free']
    return out


def main(argv):
    text = '--text' in argv
    argv = [a for a in argv if a != '--text']
    if len(argv) < 3:
        raise SystemExit(__doc__.split('\n\n')[1])
    what, path = argv[1], argv[2]
    if what == 'new':
        tracks, sectors = (int(argv[3]), int(argv[4])) if len(argv) > 4 else (80, 72)
        open(path, 'wb').write(new(tracks, sectors, argv[5] if len(argv) > 5 else 'VMH11').d)
        return
    disk = Disk(open(path, 'rb').read())
    if what == 'list':
        print(f'{disk.name or "(no name)"} #{disk.number}: {disk.tracks} tracks of {disk.sectors} sectors'
              + (f' ({disk.track0} on track 0)' if disk.track0 != disk.sectors else '') + f', {disk.free} sectors free')
        for f in disk.files():
            print(f'  {f["name"]:<13}{f["sectors"]:5}  {f["date"][0]:02}-{f["date"][1]:02}-{f["date"][2]:02}' + ('  random' if f['random'] else ''))
    elif what in ('get', 'text'):
        data = disk.read_text(argv[3]).encode() if what == 'text' else disk.read(argv[3])
        open(argv[4] if len(argv) > 4 else argv[3], 'wb').write(data)
    elif what == 'put':
        name = argv[4] if len(argv) > 4 else argv[3].replace('\\', '/').split('/')[-1]
        data = open(argv[3], 'rb').read()
        if text:
            disk.write_text(name, data.decode('latin1'))
        else:
            disk.write(name, data)
        open(path, 'wb').write(disk.d)
    elif what == 'del':
        disk.delete(argv[3])
        open(path, 'wb').write(disk.d)
    else:
        raise SystemExit(__doc__.split('\n\n')[1])


if __name__ == '__main__':
    try:
        main(sys.argv)
    except (NotFlex, KeyError) as e:
        raise SystemExit(f'{type(e).__name__}: {e}')
