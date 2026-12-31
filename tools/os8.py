#!/usr/bin/env python3
"""The PDP-8's disks: a look into one, a file into it or out of it, and the two drives on the card for tools/card.py.

    python3 tools/os8.py dir DISK                       what is on it
    python3 tools/os8.py take DISK NAME FILE            a text from it, to a file here: take my.rk05 RKB:HELLO.BA hello.ba
    python3 tools/os8.py add DISK NAME FILE             a text to it
    python3 tools/os8.py del DISK NAME
    python3 tools/os8.py make OCK-DIST.RK05             banks/computers/pdp8/software/os8.rk05.gz: see the readme there
    python3 tools/os8.py more                           what is not DEC's, and the greeting, on to that same disk again

DISK is an image, .rk05 or .rk05.gz. An RK05 has 203 cylinders of 2 tracks of 16 sectors: 6,496 sectors of 256 words. A word of 12 bits is
two bytes in the image, low one first, as SIMH has it. On the card a drive is just the same, from sector 491,520 + 8,192 d.

OS/8 takes a disk as two, each of 3,248 blocks: on drive 0 RKA0: is the first half, which is SYS: too, and RKB0: the second, which is
DSK: too, where a program looks if no other is named. Here they are called RKA: and RKB:, whichever drive the disk will be in.

A DIRECTORY is in blocks 1 to 6 of a half, one after another as far as they are needed. Each has five words: minus the number of its entries, the
block where its first file begins, the next one of the six (0: no more), a word that only OS/8 needs, and minus the number of words that an entry
has for things like the date. Then the entries, in the order of the files on the disk: four words of name, two characters to a word, those
words, and minus the length in blocks. A place that is free has two words: 0, and minus the length.

A TEXT has three characters in two words: the first two in the low 8 bits of each, and the third in what is left, its upper half first. Each
has bit 7 on, as a Teletype sends it. A line ends with 215 212, and the text with 232 (octal), Ctrl-Z.
"""
import gzip
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import places                                           # noqa: E402

FIRST, APART, SECTORS, DRIVES = 491520, 8192, 6496, 2
HALF = SECTORS // 2


def load(path):
    """An image, unpacked if it is a .gz, and always the whole disk: the project's images end where the last file does."""
    data = open(path, 'rb').read()
    if data[:2] == b'\x1f\x8b':
        data = gzip.decompress(data)
    if len(data) > SECTORS * 512:
        raise ValueError(f'an RK05 has {SECTORS * 512:,} bytes, and this is {len(data):,}')
    return data + bytes(SECTORS * 512 - len(data))


def save(path, data):
    data = bytes(data)
    if path.endswith('.gz'):
        data = gzip.compress(data, 9, mtime=0)          # (no time in it: the same disk makes the same file)
    open(path, 'wb').write(data)


def six(text):
    """Two characters to a word."""
    codes = [ord(c) & 63 for c in text]
    return [codes[i] << 6 | codes[i + 1] for i in range(0, len(codes), 2)]


def unsix(words):
    return ''.join(chr(c | 64 if c < 32 else c) for w in words for c in (w >> 6, w & 63) if c)


class Disk:
    def __init__(self, data):
        self.words = list(struct.unpack(f'<{SECTORS * 256}H', data))

    def bytes(self):
        return struct.pack(f'<{SECTORS * 256}H', *self.words)

    def block(self, half, n):
        """Where block n of a half begins among the words."""
        assert 0 <= n < HALF
        return (half * HALF + n) * 256

    def segments(self, half):
        """For each part of the directory: its number, and its entries as [name or None, words between, first block, length]."""
        n, out = 1, []
        while n:
            if n > 6 or n in [s[0] for s in out]:
                raise ValueError('this is no directory of OS/8')
            at = self.block(half, n)
            w = self.words[at:at + 256]
            count, start, more = -w[0] & 4095, w[1], -w[4] & 4095
            if not 0 < count < 126 or more > 20 or start >= HALF:
                raise ValueError('this is no directory of OS/8')
            entries, i = [], 5
            for _ in range(count):
                if w[i] == 0:
                    name, between, i = None, [], i + 1
                else:
                    name = unsix(w[i:i + 3]).rstrip('@') + '.' + unsix(w[i + 3:i + 4])
                    between, i = w[i + 4:i + 4 + more], i + 4 + more
                length = -w[i] & 4095
                entries.append([name, between, start, length])
                start, i = start + length, i + 1
            out.append((n, entries))
            n = w[2]
        return out

    def store(self, half, n, entries):
        """Part n of the directory again, with other entries. Free places that touch become one."""
        at = self.block(half, n)
        joined = []
        for e in entries:
            if e[0] is None and joined and joined[-1][0] is None:
                joined[-1][3] += e[3]
            elif e[3] or e[0] is not None:
                joined.append(list(e))
        words = []
        for name, between, _, length in joined:
            if name is None:
                words += [0, -length & 4095]
            else:
                stem, _, end = name.partition('.')
                words += six(stem.ljust(6, '@')) + six(end.ljust(2, '@')) + between + [-length & 4095]
        if len(words) > 251:
            raise ValueError('the directory is full')
        self.words[at] = -len(joined) & 4095
        self.words[at + 5:at + 256] = words + [0] * (251 - len(words))

    def files(self, half):
        return [(e[0], e[2], e[3]) for _, part in self.segments(half) for e in part if e[0]]

    def free(self, half):
        return sum(e[3] for _, part in self.segments(half) for e in part if not e[0])

    def split(self, name):
        dev, _, name = name.upper().rpartition(':')
        if dev not in ('RKA', 'RKB'):
            raise ValueError('a name begins with RKA: or RKB:, as in RKB:HELLO.BA')
        return int(dev == 'RKB'), name if '.' in name else name + '.'

    def read(self, name):
        half, name = self.split(name)
        for n, start, length in self.files(half):
            if n == name:
                at = self.block(half, start)
                return self.words[at:at + 256 * length]
        raise ValueError(f'there is no {name}')

    def text(self, name):
        words, out = self.read(name), []
        for a, b in zip(words[::2], words[1::2]):
            for c in (a & 127, b & 127, (a >> 8 << 4 | b >> 8) & 127):
                if c == 26:
                    return ''.join(out).replace('\r\n', '\n')
                if c:
                    out.append(chr(c))
        return ''.join(out).replace('\r\n', '\n')

    def delete(self, name):
        half, name = self.split(name)
        for n, entries in self.segments(half):
            for e in entries:
                if e[0] == name:
                    e[0], e[1] = None, []
                    self.store(half, n, entries)
                    return True
        return False

    def add(self, name, text):
        self.add_bytes(name, [ord(c) | 128 for c in text.replace('\r', '').replace('\n', '\r\n')])

    def add_bytes(self, name, codes):
        """Bytes, as from a paper tape. Ctrl-Z comes after the last one, for that is how OS/8 knows where they end."""
        codes = [*codes, 0o232]
        codes += [0] * (-len(codes) % 384)
        words = []
        for a, b, c in zip(codes[::3], codes[1::3], codes[2::3]):
            words += [a | c >> 4 << 8, b | (c & 15) << 8]
        self.add_words(name, words)

    def add_words(self, name, words):
        """Whole blocks, in the first free place that is big enough. A file of the same name goes first."""
        self.delete(name)
        half, name = self.split(name)
        stem, _, end = name.partition('.')
        if not (0 < len(stem) <= 6 and len(end) <= 2 and (stem + end).isalnum()):
            raise ValueError('a name has up to six letters or digits, and up to two after the dot')
        need = len(words) // 256
        for n, entries in self.segments(half):
            more = -self.words[self.block(half, n) + 4] & 4095
            for i, e in enumerate(entries):
                if e[0] is None and e[3] >= need:
                    entries[i:i + 1] = [[name, [0] * more, e[2], need], [None, [], e[2] + need, e[3] - need]]
                    self.store(half, n, entries)
                    at = self.block(half, e[2])
                    self.words[at:at + len(words)] = words
                    return
        raise ValueError(f'there are not {need} free blocks in one piece')

    def wipe(self):
        """0 in every block that is free: what was deleted is still there."""
        for half in (0, 1):
            for _, entries in self.segments(half):
                for name, _, start, length in entries:
                    if name is None:
                        at = self.block(half, start)
                        self.words[at:at + 256 * length] = [0] * (256 * length)

    def wrong(self):
        """What a look at the two directories finds wrong: '' if nothing. The files follow each other, up to the end of the half."""
        for half in (0, 1):
            try:
                at = None
                for n, entries in self.segments(half):
                    if at not in (None, entries[0][2]):
                        return f'RK{"AB"[half]}: part {n} begins at block {entries[0][2]}, and the last one ended at {at}'
                    at = entries[-1][2] + entries[-1][3]
                if at != HALF:
                    return f'RK{"AB"[half]}: the last file ends at block {at}'
            except ValueError as e:
                return f'RK{"AB"[half]}: {e}'
        return ''


# ---------------------------------------------------------------- the card, for tools/card.py
def drive_of(arg):
    """0 or 1 for OS8-0: and OS8-1:, and None for anything else."""
    return {'OS8-0:': 0, 'OS8-1:': 1}.get(arg.upper())


def to_card(card, d, image):
    for n in range(SECTORS):
        card.sectors.pop(FIRST + d * APART + n, None)
    for n in range(0, len(image), 512):
        if any(image[n:n + 512]):
            card.put(FIRST + d * APART + n // 512, image[n:n + 512])


def on_card(card, d):
    """The drive's 6,496 sectors, or None if there is nothing on them."""
    image = card.get(FIRST + d * APART, SECTORS)
    return image if any(image) else None


def card_command(card, verb, rest):
    """What card.py's add, take and del do with one of these drives. True: the card was changed."""
    d = drive_of(rest[0])
    if verb == 'add' and len(rest) == 2:
        to_card(card, d, load(rest[1]))
        print(f'OS8-{d}: {rest[1]}')
        return True
    if verb == 'take' and len(rest) == 2:
        image = on_card(card, d)
        if image is None:
            raise ValueError(f'OS8-{d}: there is nothing on it')
        save(rest[1], image)
        print(f'OS8-{d}: {SECTORS:,} sectors to {rest[1]}')
        return False
    if verb == 'del' and len(rest) == 1:
        to_card(card, d, b'')
        return True
    return None


def card_listing(card):
    out = []
    for d in range(DRIVES):
        image = on_card(card, d)
        if image:
            disk = Disk(image)
            what = 'no disk of OS/8' if disk.wrong() else f'{len(disk.files(0)) + len(disk.files(1))} files, {disk.free(0)} and {disk.free(1)} blocks free'
            out.append(f'OS8-{d}:  a PDP-8 disk, {what}')
    return out


# ---------------------------------------------------------------- the disk of this repository
SOFTWARE = places.PDP8
NOT_DECS = ['RKA:OCOMP.SV', 'RKB:OCOMP.HL',                                             # by D. McGhie and J. Crapuchettes
            'RKA:LCSYS.BI', 'RKA:UCSYS.BI', 'RKA:LCBAS.BI', 'RKA:UCBAS.BI',             # the PiDP-8/I project's
            'RKB:INIT.CM', 'RKB:INIT.TX']
OURS = {'INIT.CM': 'init.cm', 'INIT.TX': 'init.tx', 'HELLO.BA': 'hello.ba', 'HELLO.FT': 'hello.ft', 'HELLO.PA': 'hello.pa'}


def make(dist):
    disk = Disk(load(dist))
    for name in NOT_DECS:
        if not disk.delete(name):
            raise ValueError(f'{name} is not on {dist}: is it another one?')
    more(disk)
    keep(disk)


def more(disk):
    """Our own files, two programs by others, and the games of 1973: the readmes beside them say whose they are."""
    for name, file in OURS.items():
        disk.add('RKB:' + name, open(os.path.join(places.programs('pdp8'), file)).read())
    disk.add_bytes('RKB:CLASH.BN', open(os.path.join(SOFTWARE, 'clash', 'CLASH.BN'), 'rb').read())        # Chris Peters's chess
    games = os.path.join(SOFTWARE, 'games')
    for file in sorted(f for f in os.listdir(games) if f.endswith('.BA')):
        disk.add('RKB:' + file, open(os.path.join(games, file)).read())
    editor = open(os.path.join(SOFTWARE, 'e8', 'E8.SV'), 'rb').read()                                     # Bill Silver's editor
    disk.add_words('RKA:E8.SV', list(struct.unpack(f'<{len(editor) // 2}H', editor)))


def keep(disk):
    disk.wipe()
    assert not disk.wrong(), disk.wrong()
    path = os.path.join(SOFTWARE, 'os8.rk05.gz')
    save(path, disk.bytes())
    print(f'{path}: {os.path.getsize(path):,} bytes')


def main(args):
    if args[:1] == ['make'] and len(args) == 2:
        return make(args[1])
    if args == ['more']:
        disk = Disk(load(os.path.join(SOFTWARE, 'os8.rk05.gz')))
        more(disk)
        return keep(disk)
    if len(args) < 2 or args[0] not in ('dir', 'take', 'add', 'del'):
        sys.exit(__doc__)
    disk = Disk(load(args[1]))
    if args[0] == 'dir':
        for half in (0, 1):
            print(f'RK{"AB"[half]}:  {disk.free(half)} blocks free')
            for name, _, length in disk.files(half):
                print(f'    {name:10}{length:4}')
    elif args[0] == 'take' and len(args) == 4:
        open(args[3], 'w').write(disk.text(args[2]))
    elif args[0] == 'add' and len(args) == 4:
        disk.add(args[2], open(args[3]).read())
        save(args[1], disk.bytes())
    elif args[0] == 'del' and len(args) == 3:
        if not disk.delete(args[2]):
            raise ValueError(f'there is no {args[2]}')
        save(args[1], disk.bytes())
    else:
        sys.exit(__doc__)


if __name__ == '__main__':
    try:
        main(sys.argv[1:])
    except (ValueError, OSError) as e:
        sys.exit(str(e))
