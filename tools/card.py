#!/usr/bin/env python3
"""Make an SD card's image, put files on it and take them off: our own files, CP/M's drives, and the
UCSD p-System's volumes.

    python3 tools/card.py make CARD.IMG FOLDER      every file in the folder on the PC goes on a new card
    python3 tools/card.py make CARD.IMG             a new card with nothing on it: this formats one
    python3 tools/card.py take CARD.IMG FOLDER      every file on the card comes off it, each folder of the card into one inside FOLDER.
                                                    CARD.IMG CH8/ FOLDER: only that one
    python3 tools/card.py list CARD.IMG             the files, and how long each is: ours, folder by folder, and
                                                    then each of CP/M's drives that has any
    python3 tools/card.py add CARD.IMG FILE ...     files on to a card that is there already
    python3 tools/card.py add CARD.IMG CH8/ FILE ...    the same, into that folder of the card, whatever their endings are
    python3 tools/card.py del CARD.IMG NAME ...     and off it. CH8/NAME: out of that folder

    python3 tools/card.py cpm CARD.IMG              CP/M on to a card: CP/M itself, and a directory
                                                    for each drive that has none. With no such
                                                    file, a new card. Our own files stay
    python3 tools/card.py add CARD.IMG A: FILE ...  files on to a drive, A: to P:
    python3 tools/card.py take CARD.IMG A: FOLDER   every file of a drive goes in the folder
    python3 tools/card.py take CARD.IMG A:PIP.COM FOLDER    or only that one
    python3 tools/card.py del CARD.IMG A:NAME ...   files off a drive
                                                    D1: in place of D: is its user area 1, for all three

    python3 tools/card.py add CARD.IMG 4: SYSTEM.VOL    a volume of the p-System on to a card, as unit 4. The
                                                    same verbs with 4:, 5:, 9: to 12: do the rest:
                                                    tools/psystem.py has them all

    python3 tools/card.py add CARD.IMG 0: DISK.DSK      a FLEX disk's image on to drive 0, 0: to 3:, as it is
    python3 tools/card.py new CARD.IMG 1: NAME [T S]    a new FLEX disk on drive 1: 80 tracks of 72 sectors
    python3 tools/card.py take CARD.IMG 1: DISK.DSK     the image off it again
    python3 tools/card.py add CARD.IMG 1: FILE ...      files on to the disk on drive 1
    python3 tools/card.py take CARD.IMG 1: FOLDER       its files, or with 1:NAME only that one
    python3 tools/card.py del CARD.IMG 1:NAME ...       files off it; del CARD.IMG 1: clears the drive
                                                    tools/flexdisk.py has the rest, and docs/6809.md

    python3 tools/card.py add CARD.IMG RK0: TAPE1.BIN   a PDP-11's disk on to drive 0 of ROM bank 14, RK0: to RK3:
    python3 tools/card.py take CARD.IMG RK0: DISK.RK    and off it. del CARD.IMG RK0: clears the drive.
                                                    tools/rk05.py and docs/unix.md

    python3 tools/card.py add CARD.IMG OS8-0: DISK      a PDP-8's disk, .rk05 or .rk05.gz, on to drive 0 of ROM bank 13. OS8-1: is the other
    python3 tools/card.py take CARD.IMG OS8-0: DISK     and off it. del CARD.IMG OS8-0: clears the drive.
                                                    tools/os8.py and docs/pdp8.md

    python3 tools/cpm65.py card CARD.IMG                CP/M-65 on to a card, for ROM bank 11
    python3 tools/card.py add CARD.IMG CPM65: FILE ...  files on to its drive, and take and del as with A:. That is another computer than
                                                    the one of drives A: to P:, and no program runs on both. So a .COM that is for
                                                    the other one is refused. tools/cpm65.py and docs/cpm65.md

    python3 tools/card.py add CARD.IMG ELFOS: DISK      a disk of Elf/OS, or a packed one, .gz, for ROM bank 8
    python3 tools/card.py take CARD.IMG ELFOS: DISK     and off it. del CARD.IMG ELFOS: clears it. tools/elfos.py and docs/elf.md

An image is the card's sectors from the first one on, up to the last that holds something. It is some 960 MB long, and nearly
all of that is zeros. So give it a name that ends in .gz or .xz, CARD.IMG.gz, and it is packed: all of these commands take one,
and so do Raspberry Pi Imager and balenaEtcher, which put it on a real card. A plain one takes no room for its zeros either, where
the PC's disk can leave them out. Reading the card's first 960 MB back gives an image to take apart.
`make` always writes the whole directories, zeros and all, so that nothing an old card had there is left to be taken for files.
docs/sd-card.md has the layout. In short:

    A folder for each kind of file: B8S, BAS, LSP, FTH, PL, Z, CH8, PTP, A1, P, ST, C, PET, ELF and TXT, which has all that go in no other.
    banks/shared/folders.asm has their numbers. Folder f starts at sector 65,536 f, and there
    sector 0 to 15          is its directory. Each sector has 16 entries of 16 bytes in its first
                            half. Entry 0 of sector 0 is not a file: it starts with the mark, "B1"
    sector 256 n and up     is file n, for n = 1 to 255: the file whose entry is number n, counting
                            through the directory. A byte 0 follows its last byte
    an entry                the name and a 0 (13 bytes: 12 characters at the most), and the length
                            (3 bytes, low one first: a file has room for 128K, and a story for
                            ROM bank 16 can be that long). A first byte of 0: free
    sector 524,288 + 16,384 d   CP/M's drive d, 0 to 15: 256 tracks of 64 sectors, which is 8 MB
        track 0                 kept back. On A: its first 12 sectors are CP/M: the CCP and the
                                BDOS, 11 sectors, and the BIOS's half in 8080 code, 1 sector
        track 1, sectors 0 to 31    the directory: 512 entries of 32 bytes
        from track 1, sector 32     the files, in blocks of 16K
    sector 131,072 + 32,768 v   the p-System's volume v, 0 to 5: units 4, 5, 9, 10, 11 and 12, up to 16 MB each
    sector 327,680 + 32,768 d   FLEX's drive d, 0 to 3: a disk's image, two of its sectors in each of the card's
    sector 458,752 + 8,192 d    the PDP-11's RK05 drive d, 0 to 3: its 4,872 sectors as they are
    sector 491,520 + 8,192 d    the PDP-8's RK05 drive d, 0 and 1: its 6,496 sectors as they are
    sector 507,904              CP/M-65: track 0 with the system, and a drive of 4 MB. tools/cpm65.py says how it differs from a drive of CP/M's
    sector 786,432              Elf/OS's disk, up to 32 MB, as it is

A CP/M drive is an ordinary CP/M 2.2 disk, so anything that reads CP/M disks can read it, given
its numbers: 256 records a track, 16K blocks, 510 blocks, 512 directory entries, 1 track
reserved. (cpmtools' diskdef: seclen 512, tracks 256, sectrk 64, blocksize 16384, maxdir 512,
boottrk 1, and an offset of 524288 + 16384 d sectors.)

A story for Zork's ROM goes on as the ROM wants it: a .zblorb (or .zlb, .blb, .blorb) has its
story taken out of it, and the name is the file's own, 8 letters and digits at the most, in
capitals, and .Z and the story's version, as in JIGSAW.Z5. A story longer than 128K goes on in
parts of 128K: NAME.Z8, then NAME.Z8B, NAME.Z8C and NAME.Z8D. `del` of NAME.Z8 takes its parts
off too.

A file with a name ending in .B8S, .BAS, .LSP, .ST or .TXT is stored as text: every line end becomes
CR LF, which is what both languages store, and on our own part of the card a last line with no
line end is given one. A CP/M drive takes .ASM, .HEX, .SUB, .PRN, .LIB, .DOC, .C, .H, .PAS,
.MAC, .Z80, .FOR and .ALG as text too,
if it is text that they hold: a compiler's library or a WordStar document stays as it is.
There a file is whole records of 128 bytes: a text is filled out with Ctrl-Z, which is how
CP/M marks its end, and comes off the drive without it. Any other file is filled out with
zeros, and comes off as whole records. --raw stores and takes every file as it is. The files
of a drive are those of user 0.

`cpm` assembles CP/M from banks/computers/cpm-disk/: Digital Research's CCP and BDOS, and bios.asm. The text
that lets CP/M be passed on, LICENSE.txt, is written beside the image, as
CARD.IMG.LICENSE.txt. tools/build_cpm.py makes a whole card with a ready drive A:.
"""
import gzip
import lzma
import os
import re
import sys

import cpm65
import elfos
import flexdisk
import places
import psystem
import os8
import rk05

SECTOR, ENTRIES, MARK = 512, 256, b'B1'
ROOM = 256 * SECTOR                     # what a file has room for: 128K
TEXT = ('.B8S', '.BAS', '.TXT', '.LSP', '.ST', '.C', '.H')
HERE = os.path.dirname(os.path.abspath(__file__))
CPM = places.CPM

# ---- CP/M's part of the card, and where CP/M is in the Z80's memory. z80.asm and
#      bios.asm have these numbers too: tools/test_cpm.py holds the three together
CPM_FIRST = 8 << 16             # the card's sector where drive A: starts: 256 MB into it
DRIVES = 16
LETTERS = 'ABCDEFGHIJKLMNOP'
DRIVE_SECTORS = 16384           # 256 tracks of 256 records: 8 MB, the most CP/M 2.2 can count
TRACK_SECTORS = 64              # track 0 of each drive is kept back
SYSTEM_SECTORS = 12             # CP/M itself, at the start of A:'s track 0
BLOCK = 16384                   # a file grows by this much: 32 sectors
BLOCKS = 510                    # 255 tracks of them
DIR_ENTRIES = 512               # one block
CCP, BDOS, BIOS, PRIVATE = 0xDE00, 0xE600, 0xF400, 0xFB00
CPM_TEXT = TEXT + ('.ASM', '.HEX', '.SUB', '.PRN', '.LIB', '.DOC', '.PAS', '.MAC', '.Z80', '.FOR', '.ALG')
PLAIN = set(range(7, 14)) | {27} | set(range(32, 256))      # what a text is made of: a bell to CR, Escape, and all that prints


# ---- The folders of our own files: a name, and the high byte of the sector where it starts. The ROMs have them from the same file
FOLDERS = {name: int(number, 16) for name, number in
           re.findall(r'^F_(\w+)\s*=\s*\$(\w\w)', open(os.path.join(HERE, '..', 'banks', 'shared', 'folders.asm')).read(), re.M)}
ALSO = {'FS': 'FTH', 'FB': 'FTH', '4TH': 'FTH', 'SAV': 'Z', 'ROM': 'P', 'IM': 'ST', 'PRG': 'PET', 'RV': 'C', 'H': 'C', 'ST2': 'ELF'}    # endings that go in a folder of another name


def folder_of(name):
    """The folder that a file of this name goes in, by its ending. The file manager and the editor have the same rule: folder-of.asm."""
    name = (name.decode('latin-1') if isinstance(name, bytes) else name).upper()
    if re.fullmatch(r'PET.*\.(ROM|SYS)', name): return 'PET'       # what makes the 6502 a PET, and a PET's own ROMs. (The two ROMs don't know this one)
    ending = name.partition('.')[2]
    return 'Z' if ending[:1] == 'Z' else ending if ending in FOLDERS else ALSO.get(ending, 'TXT')


STORY = ('.Z1', '.Z2', '.Z3', '.Z4', '.Z5', '.Z6', '.Z7', '.Z8', '.ZBLORB', '.ZLB', '.BLB', '.BLORB')
PARTS = 4                               # a story has 4 parts of 128K at the most: 512K, which is version 8's most


def blorb_story(data):
    """The story in a Blorb file: its chunk ZCOD. A Blorb is an IFF file, FORM and IFRS, and then chunks: an id
    of 4 letters, a length of 4 bytes, high byte first, and the chunk, made even with a byte if it is odd."""
    if data[:4] != b'FORM' or data[8:12] != b'IFRS':
        raise ValueError('it is not a Blorb file: it does not start with FORM and IFRS')
    at = 12
    while at + 8 <= len(data):
        kind, length = data[at:at + 4], int.from_bytes(data[at + 4:at + 8], 'big')
        if kind == b'ZCOD':
            return data[at + 8:at + 8 + length]
        at += 8 + length + (length & 1)
    raise ValueError('the Blorb file has no story in it: no chunk ZCOD')


def story_files(name, data):
    """A story as it goes on the card: [(name, bytes)], one for each part of 128K. The name is the file's own,
    8 letters and digits at the most, in capitals, and .Z and the version: NAME.Z5. Parts after the first add
    a letter: NAME.Z8B, NAME.Z8C, NAME.Z8D."""
    stem = os.path.basename(name).rpartition('.')[0]
    if data[:4] == b'FORM':                         # (some files named .zblorb are a story, as it is)
        data = blorb_story(data)
    if not data or not 1 <= data[0] <= 8:
        raise ValueError(f'{name}: it is not a story: its first byte should be its version, 1 to 8')
    stem = ''.join(c for c in stem.upper() if c.isascii() and (c.isalnum() or c in '_-'))[:8] or 'STORY'
    first = f'{stem}.Z{data[0]}'
    parts = [data[i:i + ROOM] for i in range(0, len(data), ROOM)]
    if len(parts) > PARTS:
        raise ValueError(f'{name}: a story is {PARTS * ROOM // 1024}K at the most, in {PARTS} parts, and this one is {len(data) // 1024}K')
    return [(first + ('' if i == 0 else chr(ord('A') + i)), part) for i, part in enumerate(parts)]


def as_card_files(name, data, raw=False):
    """[(name, bytes)]: what a file from the PC is on our part of the card. A story as story_files makes it, a text
    with its line ends as as_text makes them, and anything else as it is."""
    if name.upper().endswith(STORY):
        return [(n.encode('latin-1'), d) for n, d in story_files(name, data)]
    return [(name.encode('latin-1'), data if raw or not name.upper().endswith(TEXT) else as_text(data))]


def is_text(name, data):
    """Is this a text on a CP/M drive? Its name has to say so, AND what is in it. Names alone are not enough: a .LIB can be a C
    compiler's library, a .BAS a program as Microsoft's BASIC keeps it, and WordStar's .DOC has marks of its own at the ends of
    lines. Such a file has to stay as it is, to the byte. simulator/machine.js has the same rule: Card.cpmText."""
    text, _, rest = data.partition(b'\x1a')              # after Ctrl-Z: what was left over in the last record, or filling
    if not name.upper().endswith(CPM_TEXT) or not PLAIN.issuperset(text) or len(rest) >= 128 and rest.strip(b'\x1a\0'):
        return False
    try:
        text.decode('utf-8')                            # WordStar puts 128 on some letters, which is never good UTF-8
        return True
    except UnicodeDecodeError:
        return False


def as_text(data, last=True):
    """Every line end as CR LF, and one after the last line."""
    data = data.replace(b'\r\n', b'\n').replace(b'\r', b'\n')
    if last and data and not data.endswith(b'\n'):
        data += b'\n'
    return data.replace(b'\n', b'\r\n')


class Card:
    """A card's image, as a dict of the sectors that hold something."""

    def __init__(self, image=b''):
        self.sectors = {}
        self.more(0, image)

    def more(self, first, image):
        """Bytes from sector first on. A stretch of zeros is passed over quickly."""
        for at in range(0, len(image), 1 << 20):
            part = image[at:at + (1 << 20)]
            if part.count(0) < len(part):
                for i in range(0, len(part) - SECTOR + 1, SECTOR):
                    sector = part[i:i + SECTOR]
                    if any(sector):
                        self.sectors[first + (at + i) // SECTOR] = bytearray(sector)

    @classmethod
    def load(cls, path):
        """An image from a file: plain, or packed by gzip or xz."""
        card, first = cls(), 0
        with open(path, 'rb') as f:
            kind = f.read(6)
        with (gzip.open if kind[:2] == b'\x1f\x8b' else lzma.open if kind == b'\xfd7zXZ\0' else open)(path, 'rb') as f:
            while True:
                if kind[:2] != b'\x1f\x8b' and kind != b'\xfd7zXZ\0' and hasattr(os, 'SEEK_DATA'):       # over a hole in the file at once
                    try:
                        first = os.lseek(f.fileno(), first * SECTOR, os.SEEK_DATA) // SECTOR
                    except OSError:
                        break
                    f.seek(first * SECTOR)
                part = f.read(1 << 20)
                if not part:
                    break
                card.more(first, part)
                first += len(part) // SECTOR
        return card

    def end(self):
        """How many sectors the image has: up to the last that holds something."""
        return max((n for n, s in self.sectors.items() if any(s)), default=-1) + 1

    def save(self, path, sectors=0):
        """The image to a file, of so many sectors at least. .gz and .xz are packed. In a plain one the zeros are left out where the disk can."""
        end = max(self.end(), sectors)
        there = sorted(n for n, s in self.sectors.items() if any(s))
        packed = gzip.open if path.lower().endswith('.gz') else lzma.open if path.lower().endswith('.xz') else None
        with (packed or open)(path, 'wb') as f:
            at = 0
            for n in there:
                if packed:
                    for i in range(at, n, 2048):
                        f.write(bytes(min(2048, n - i) * SECTOR))
                else:
                    f.seek(n * SECTOR)
                f.write(self.sectors[n])
                at = n + 1
            if packed:
                for i in range(at, end, 2048):
                    f.write(bytes(min(2048, end - i) * SECTOR))
            else:
                f.truncate(end * SECTOR)
        return end * SECTOR

    def __eq__(self, other):
        """Two cards are the same if the sectors that hold something are."""
        return ({n: bytes(s) for n, s in self.sectors.items() if any(s)} == {n: bytes(s) for n, s in other.sectors.items() if any(s)}
                if isinstance(other, Card) else NotImplemented)

    def copy(self):
        card = Card()
        card.sectors = {n: bytearray(s) for n, s in self.sectors.items()}
        return card

    def sector(self, n):
        return self.sectors.setdefault(n, bytearray(SECTOR))

    def get(self, n, count=1):
        """So many sectors from n on, as bytes."""
        return b''.join(bytes(self.sectors.get(n + i, bytes(SECTOR))) for i in range(count))

    def put(self, n, data):
        """Bytes from sector n on. The last sector is filled out with zeros."""
        for i in range(0, len(data), SECTOR):
            self.sectors[n + i // SECTOR] = bytearray(data[i:i + SECTOR].ljust(SECTOR, b'\0'))

    def ours(self, folder='B8S'):
        return bytes(self.sectors.get(FOLDERS[folder] << 16, b'')[:2]) == MARK

    def format(self):
        """A new card of ours: every folder is there, and empty. What CP/M and the others have on it stays."""
        self.sectors = {n: s for n, s in self.sectors.items() if n >> 16 not in FOLDERS.values()}
        for f in FOLDERS.values():
            self.sectors[f << 16] = bytearray(MARK.ljust(SECTOR, b'\0'))

    def entry(self, n, folder='B8S'):
        """Entry n of a folder's directory, as (sector, where in it)."""
        return (FOLDERS[folder] << 16) + n // 16, n % 16 * 16

    def files(self, folder=None):
        """[(entry number, name, length)] of one folder, or of all of them, one after the other"""
        if folder is None:
            return [file for f in FOLDERS for file in self.files(f)]
        out = []
        for n in range(1, ENTRIES):
            s, at = self.entry(n, folder)
            e = bytes(self.sectors.get(s, bytes(SECTOR))[at:at + 16])
            if e[0]:
                out.append((n, e[:13].split(b'\0')[0], e[13] | e[14] << 8 | e[15] << 16))
        return out

    def find(self, name, folder=None):
        """(folder, entry number, length). With no folder given: the one that its ending says, and then the others."""
        for f in [folder] if folder else sorted(FOLDERS, key=lambda f: f != folder_of(name)):
            for n, found, length in self.files(f):
                if found == name:
                    return f, n, length
        raise KeyError(name)

    def read(self, name, folder=None):
        f, n, length = self.find(name, folder)
        return self.get((FOLDERS[f] << 16) + n * 256, length // SECTOR + 1)[:length]

    def write(self, name, data, folder=None):
        """Store a file, in place of one of that name in its folder if there is one."""
        folder = folder or folder_of(name)
        if not 0 < len(name) <= 12 or b'\0' in name:
            raise ValueError(f'{name!r}: a name is 1 to 12 characters')
        if len(data) > ROOM:
            raise ValueError(f'{name!r}: a file is {ROOM:,} bytes at the most')
        used = {found: n for n, found, _ in self.files(folder)}
        n = used.get(name) or next((n for n in range(1, ENTRIES) if n not in used.values()), None)
        if n is None:
            raise ValueError(f'the folder {folder} is full: 255 files')
        self.put((FOLDERS[folder] << 16) + n * 256, (data + b'\0')[:ROOM])      # a 0 follows the file's last byte, if there is room for one
        s, at = self.entry(n, folder)
        self.sector(s)[at:at + 16] = name.ljust(13, b'\0') + bytes([len(data) & 255, len(data) >> 8 & 255, len(data) >> 16])

    def delete(self, name, folder=None):
        f, n, _ = self.find(name, folder)
        s, at = self.entry(n, f)
        self.sector(s)[at] = 0
        self.sector(s)[at + 15] = 0                     # B8Script and BASIC do not store this byte when they save here

    # ---- CP/M
    def has_cpm(self):
        """Is CP/M on the card? Its first byte there is a jump: the ROM looks for that too."""
        return self.get(CPM_FIRST)[0] == 0xC3

    def put_cpm(self):
        """CP/M itself, and a directory for each drive that has none."""
        image, _ = system()
        self.put(CPM_FIRST, image)
        for d in range(DRIVES):
            drive = Drive(self, d)
            if not drive.formatted():
                drive.format()

    def drive(self, letter):
        if len(letter) != 1 or letter.upper() not in LETTERS:
            raise ValueError(f'{letter}: is no drive: they are A: to {LETTERS[-1]}:')
        return Drive(self, LETTERS.index(letter.upper()))


class Drive:
    """One of CP/M's drives on a card: an ordinary CP/M 2.2 disk. A file of another user area than 0 has its number in front of its name: 1:LITE.COM.
    tools/cpm65.py has another kind of these, with smaller blocks and fewer entries: so that is asked here, and not taken from above"""
    PER_ENTRY = 8                       # blocks that one directory entry names: 16 bytes, two for each
    ENTRIES, BLOCK, BLOCKS = DIR_ENTRIES, BLOCK, BLOCKS

    def __init__(self, card, d):
        self.card, self.d = card, d
        self.letter = LETTERS[d]
        self.first = CPM_FIRST + d * DRIVE_SECTORS + TRACK_SECTORS      # its directory, and block 0
        self.dir_sectors = self.ENTRIES * 32 // SECTOR
        self.dir_blocks = -(-self.ENTRIES * 32 // self.BLOCK)
        self.per_entry = self.PER_ENTRY * self.BLOCK // 128             # so many records does an entry hold: 1,024 with blocks of 16K, which is 128K

    def formatted(self):
        """Has it a directory? An entry's first byte is a user's number, 0 to 15, or $E5 for none."""
        return all(e[0] == 0xE5 or e[0] < 32 for e in self.entries()) and any(self.card.get(self.first, self.dir_sectors))

    def format(self):
        self.card.put(self.first, b'\xE5' * (self.ENTRIES * 32))

    def entries(self):
        raw = self.card.get(self.first, self.dir_sectors)
        return [raw[i:i + 32] for i in range(0, len(raw), 32)]

    def block(self, b):
        return self.first + b * (self.BLOCK // SECTOR)

    @staticmethod
    def name_of(e):
        name = bytes(b & 127 for b in e[1:9]).decode('latin-1').rstrip()
        kind = bytes(b & 127 for b in e[9:12]).decode('latin-1').rstrip()
        return name + ('.' + kind if kind else '')

    @staticmethod
    def parts(name):
        """A name as CP/M keeps it: 8 characters and 3, in capitals."""
        stem, _, kind = name.upper().rpartition(':')[2].partition('.')
        if not 0 < len(stem) <= 8 or len(kind) > 3 or any(c in ' <>.,;:=?*[]' or not 32 < ord(c) < 127 for c in stem + kind):
            raise ValueError(f'{name} is not a name for CP/M: 8 characters, a dot, and 3')
        return stem.ljust(8).encode() + kind.ljust(3).encode()

    @staticmethod
    def area(name):
        """The user area that a name says, 1 for 1:LITE.COM."""
        number = name.rpartition(':')[0] or '0'
        if not number.isdigit() or int(number) > 15:
            raise ValueError(f'{name}: the user areas are 0 to 15')
        return int(number)

    def files(self):
        """{name: its bytes, in whole records}"""
        found = {}
        for e in self.entries():
            if e[0] > 15:
                continue
            extent = (e[14] & 63) * 32 + (e[12] & 31)   # an entry holds some extents of 16K, eight or two, and says which is its last
            records = (extent & self.per_entry // 128 - 1) * 128 + e[15]
            blocks = [e[16 + 2 * i] | e[17 + 2 * i] << 8 for i in range(self.PER_ENTRY)]
            data = b''.join(self.card.get(self.block(b), self.BLOCK // SECTOR) for b in blocks if b)
            found.setdefault((f'{e[0]}:' if e[0] else '') + self.name_of(e), []).append((extent, data[:records * 128]))
        return {name: b''.join(data for _, data in sorted(parts)) for name, parts in found.items()}

    def free(self):
        """(blocks, directory entries) that are free."""
        entries = self.entries()
        used = {e[16 + 2 * i] | e[17 + 2 * i] << 8 for e in entries if e[0] != 0xE5 for i in range(self.PER_ENTRY)}
        return self.BLOCKS - self.dir_blocks - len(used - set(range(self.dir_blocks))), sum(e[0] == 0xE5 for e in entries)

    def delete(self, name):
        want, area, entries = self.parts(name), self.area(name), self.entries()
        if not any(e[0] == area and bytes(b & 127 for b in e[1:12]) == want for e in entries):
            raise KeyError(name)
        entries = [b'\xE5' + e[1:] if e[0] == area and bytes(b & 127 for b in e[1:12]) == want else e for e in entries]
        self.card.put(self.first, b''.join(entries))

    def write(self, name, data, far=False):
        """Store a file, in place of one of that name if there is one. data is whole records of 128 bytes.
        far: in the second half of the directory and of the drive. CP/M itself, and a person's own files, fill both from the front."""
        want = self.parts(name)
        if len(data) % 128:
            raise ValueError(f'{name}: a file on a CP/M drive is whole records of 128 bytes')
        try:
            self.delete(name)
        except KeyError:
            pass
        entries = self.entries()
        used = {e[16 + 2 * i] | e[17 + 2 * i] << 8 for e in entries if e[0] != 0xE5 for i in range(self.PER_ENTRY)}
        free = [b for b in range(self.dir_blocks, self.BLOCKS) if b not in used]
        slots = [i for i, e in enumerate(entries) if e[0] == 0xE5]
        if far:
            free, slots = [b for b in free if b >= self.BLOCKS // 2], [i for i in slots if i >= self.ENTRIES // 2]
        records = len(data) // 128
        need = max(1, -(-records // self.per_entry))
        if need > len(slots):
            raise ValueError(f'{name}: the directory of {self.letter}: is full')
        if -(-len(data) // self.BLOCK) > len(free):
            raise ValueError(f'{name}: drive {self.letter}: is full')
        for i in range(need):
            n = min(self.per_entry, records - self.per_entry * i)
            extent = self.per_entry // 128 * i + max(0, n - 1) // 128
            blocks = [free.pop(0) for _ in range(-(-n // (self.BLOCK // 128)))]
            for j, b in enumerate(blocks):
                self.card.put(self.block(b), data[self.per_entry * i * 128 + j * self.BLOCK:][:self.BLOCK].ljust(self.BLOCK, b'\0'))
            entries[slots[i]] = (bytes([self.area(name)]) + want + bytes([extent & 31, 0, extent >> 5, n - 128 * (max(0, n - 1) // 128)])
                                 + b''.join(bytes([b & 255, b >> 8]) for b in blocks).ljust(16, b'\0'))
        self.card.put(self.first, b''.join(entries))

    # ---- a file from a PC, and back
    def add(self, name, data, raw=False, far=False):
        text = not raw and is_text(name, data)
        if text:
            data = as_text(data.split(b'\x1a')[0], last=False)
        self.write(name, data.ljust(-(-len(data) // 128) * 128, b'\x1a' if text else b'\0'), far)

    def take(self, name, raw=False):
        data = self.files()[name.upper()]
        return data.split(b'\x1a')[0] if not raw and is_text(name, data) else data


def system():
    """CP/M as the ROM loads it: the CCP, the BDOS and the BIOS's 8080 code, 12 sectors. And the BIOS's names."""
    from asm80 import assemble

    def source(name):
        return open(os.path.join(CPM, name), encoding='latin-1').read()
    ccp, at, names = assemble(f'origin\tequ\t{CCP}\n' + source('ccp.asm'), {'origin': 1})
    assert at == CCP and names['bptr'] < BDOS, 'the CCP has run into the BDOS'      # (its last variable: they are not in the bytes)
    bdos, at, names = assemble(f'origin\tequ\t{BDOS}\n' + source('bdos.asm'), {'origin': 1})
    assert at == BDOS and len(bdos) <= BIOS - BDOS and names['bios'] == BIOS
    bios, at, names = assemble(source('bios.asm'))
    same = dict(bios=BIOS, bdos=BDOS, ccp=CCP, private=PRIVATE, ndrives=DRIVES, blocks=BLOCKS, dirents=DIR_ENTRIES)
    wrong = [name for name, value in same.items() if names[name] != value]
    if wrong or at != BIOS or names['top'] > PRIVATE or len(bios) > SECTOR:
        sys.exit(f'banks/computers/cpm-disk/bios.asm and tools/card.py do not agree: {wrong or "the BIOS is too long, or in the wrong place"}')
    image = ccp.ljust(BDOS - CCP, b'\0') + bdos.ljust(BIOS - BDOS, b'\0') + bios
    return image.ljust(SYSTEM_SECTORS * SECTOR, b'\0'), names


def licence():
    return open(os.path.join(CPM, 'LICENSE.txt')).read()


def save(path, card):
    last = max(FOLDERS.values()) << 16
    size = card.save(path, last + 16 if card.ours() else 0)     # the whole directory of the last folder, too
    if card.has_cpm():
        open(path + '.LICENSE.txt', 'w').write(licence())
    return size


def listing(card):
    out = []
    if card.ours():
        for folder in FOLDERS:
            files = card.files(folder)
            if files:
                out += [f'{folder + "/" + name.decode("latin-1"):18} {length:8}' for _, name, length in files]
                out += [f'{folder}/ {len(files)} files, and {ENTRIES - 1 - len(files)} more fit']
    empty = []
    for d in range(DRIVES if card.has_cpm() else 0):
        drive = Drive(card, d)
        if drive.formatted():
            files = sorted(drive.files().items())
            if not files:
                empty.append(drive.letter + ':')
                continue
            blocks, entries = drive.free()
            out += [f'{drive.letter}:{name:12} {len(data):8}' for name, data in files]
            out += [f'{drive.letter}: {len(files)} files, {blocks * BLOCK // 1024:,}K and {entries} directory entries free']
    if empty:
        out += [f'{" ".join(empty)} nothing on them']
    out += flexdisk.card_listing(card)
    out += rk05.card_listing(card)
    out += os8.card_listing(card)
    out += cpm65.card_listing(card)
    out += elfos.card_listing(card)
    for unit in psystem.UNITS:
        volume = psystem.Volume(card, unit)
        if volume.there():
            out += volume.listing()
    return out


def main(args):
    raw = '--raw' in args
    args = [a for a in args if a != '--raw']
    verb, path, rest = (args + ['', ''])[0], (args + ['', ''])[1], args[2:]
    drive, area, one = None, '', ''                       # A: or A:NAME, or with a user area, D1: or D1:NAME
    if rest and re.match(r'[A-Za-z]\d*:', rest[0]):
        drive, area, one = re.match(r'([A-Za-z])(\d*):(.*)', rest[0]).groups()
        area = f'{int(area)}:' if int(area or 0) else ''
    if verb == 'make' and path and len(rest) < 2:
        card = Card()
        card.format()
        for folder in [None, *FOLDERS] if rest else ():         # the folder's own files go where their endings say. What is in a
            where = os.path.join(rest[0], folder or '')         #   folder inside it that has the name of one of ours goes into that one
            for name in sorted(os.listdir(where)) if os.path.isdir(where) else ():
                file = os.path.join(where, name)
                if os.path.isfile(file):
                    for there, data in as_card_files(name, open(file, 'rb').read(), raw):
                        card.write(there, data, folder)
        print(f'{path}: {len(card.files())} files, {save(path, card):,} bytes')
        return
    if verb == 'cpm' and path and not rest:
        card = Card.load(path) if os.path.exists(path) else Card()
        card.put_cpm()
        print(f'{path}: CP/M 2.2 and its {DRIVES} drives, {save(path, card):,} bytes. {path}.LICENSE.txt goes with it')
        return
    if rest and flexdisk.drive_of(rest[0]) and path and (os.path.exists(path) or verb in ('new', 'add')):
        card = Card.load(path) if os.path.exists(path) else Card()
        try:
            changed = flexdisk.card_command(card, verb, rest, raw, lambda file: open(file, 'rb').read())
        except (KeyError, ValueError, flexdisk.NotFlex) as e:
            sys.exit(f'{path} has no file {e.args[0]}' if isinstance(e, KeyError) else str(e))
        if changed is None:
            sys.exit(__doc__)
        if changed:
            save(path, card)
        return
    disks = next((module for module in (rk05, os8, elfos, cpm65) if rest and module.drive_of(rest[0]) is not None), None)
    if disks and path and (os.path.exists(path) or verb == 'add'):
        card = Card.load(path) if os.path.exists(path) else Card()
        try:
            changed = disks.card_command(card, verb, rest)
        except ValueError as e:
            sys.exit(str(e))
        if changed is None:
            sys.exit(__doc__)
        if changed:
            save(path, card)
        return
    if rest and psystem.unit_of(rest[0]) and path and (os.path.exists(path) or verb in ('new', 'add')):
        card = Card.load(path) if os.path.exists(path) else Card()
        try:
            changed = psystem.command(card, verb, rest, raw, lambda file: open(file, 'rb').read())
        except (KeyError, ValueError) as e:
            sys.exit(f'{path} has no file {e.args[0]}' if isinstance(e, KeyError) else str(e))
        if changed is None:
            sys.exit(__doc__)
        if changed:
            save(path, card)
        return
    if verb not in ('take', 'list', 'add', 'del') or not path or not os.path.exists(path):
        sys.exit(__doc__)
    card = Card.load(path)
    inside = re.fullmatch(r'(\w+)/(.*)', rest[0]) if rest else None          # CH8/ or CH8/NAME
    folder = inside[1].upper() if inside and inside[1].upper() in FOLDERS and (verb == 'del' or not inside[2]) else None
    try:
        if drive and not card.has_cpm():
            sys.exit(f'{path} has no CP/M on it: python3 tools/card.py cpm {path}')
        if not drive and not card.ours() and (verb != 'list' or not listing(card)):
            sys.exit(f'{path} does not start with the mark, "B1": it is not one of our cards')
        if verb == 'list' and not rest:
            print('\n'.join(listing(card)))
        elif verb == 'take' and drive and len(rest) == 2:
            d, one = card.drive(drive), one.upper()
            os.makedirs(rest[1], exist_ok=True)
            for name in sorted(n for n in d.files() if d.area(n) == int(area[:-1] or 0)) if not one else [area + one]:
                data = d.take(name, raw)
                open(os.path.join(rest[1], name.rpartition(':')[2]), 'wb').write(data)
                print(f'{d.letter}:{name:12} {len(data):8}')
        elif verb == 'take' and len(rest) == (2 if folder else 1):
            for f in [folder] if folder else FOLDERS:           # each of the card's folders becomes one on the PC, and `make` takes them back
                for n, name, length in card.files(f):
                    os.makedirs(os.path.join(rest[-1], f), exist_ok=True)
                    print(f'{f + "/" + name.decode("latin-1"):18} {length:8}')
                    open(os.path.join(rest[-1], f, os.path.basename(name.decode('latin-1'))), 'wb').write(card.read(name, f))
        elif verb == 'add' and drive and not one and len(rest) > 1:
            for file in rest[1:]:
                if cpm65.is_6502(file, open(file, 'rb').read()):
                    sys.exit(f'{file} is a program for CP/M-65, and this drive belongs to a Z80: add {path} CPM65: {file}')
                card.drive(drive).add(area + os.path.basename(file), open(file, 'rb').read(), raw)
            save(path, card)
        elif verb == 'add' and rest and not drive:
            for file in rest[1:] if folder else rest:
                for there, data in as_card_files(os.path.basename(file), open(file, 'rb').read(), raw):
                    card.write(there, data, folder)
                    print(f'{(folder or folder_of(there)) + "/" + there.decode("latin-1"):18} {len(data):8}')
            save(path, card)
        elif verb == 'del' and rest:
            for name in rest:
                if drive:
                    letter, number, one = re.fullmatch(r'([A-Za-z])(\d*):(.*)', name).groups()
                    card.drive(letter).delete((f'{int(number)}:' if int(number or 0) else '') + one.upper())
                else:
                    f, _, one = name.rpartition('/')
                    card.delete(one.encode('latin-1'), f.upper() if f.upper() in FOLDERS else None)
                    if name.upper().endswith(STORY[:8]):           # a story's other parts go with it
                        for letter in 'BCD':
                            if any(found == (name + letter).encode('latin-1') for _, found, _ in card.files()):
                                card.delete((name + letter).encode('latin-1'))
            save(path, card)
        else:
            sys.exit(__doc__)
    except KeyError as e:
        sys.exit(f'{path} has no file {e.args[0] if isinstance(e.args[0], str) else e.args[0].decode("latin-1")}')
    except ValueError as e:
        sys.exit(str(e))


if __name__ == '__main__':
    main(sys.argv[1:])
