"""The PDP-11's disks on a card, for tools/card.py, and a look into a disk of Unix's, for the tests.

A drive of an RK05 has 203 cylinders of 2 tracks of 12 sectors of 512 bytes: 4,872 sectors. On the card they lie one after
another from sector 458,752 + 8,192 d for drive d, just as they do in an image of such a disk (a .rk of SIMH's, or the
.bin files of the archive's MINI-UNIX). An image may be shorter: MINI-UNIX's is 4,000 sectors, and the system uses
the 872 after them for programs that it puts aside, so the whole drive has to be there.
"""
FIRST, APART, SECTORS, DRIVES = 458752, 8192, 4872, 4


def drive_of(arg):
    """0 to 3 for RK0: to RK3:, and None for anything else."""
    arg = arg.upper()
    return int(arg[2]) if len(arg) == 4 and arg[:2] == 'RK' and arg[3] == ':' and arg[2] in '0123' else None


def to_card(card, d, image):
    if len(image) > SECTORS * 512:
        raise ValueError(f'an RK05 has {SECTORS * 512:,} bytes, and this is {len(image):,}')
    for n in range(SECTORS):
        card.sectors.pop(FIRST + d * APART + n, None)
    for n in range(0, len(image), 512):
        sector = image[n:n + 512]
        if any(sector):
            card.put(FIRST + d * APART + n // 512, sector)


def on_card(card, d):
    """The drive's 4,872 sectors, or None if there is nothing on them."""
    image = card.get(FIRST + d * APART, SECTORS)
    return image if any(image) else None


def card_command(card, verb, rest):
    """What card.py's add, take and del do with one of these drives. True: the card was changed."""
    d = drive_of(rest[0])
    if verb == 'add' and len(rest) == 2:
        image = open(rest[1], 'rb').read()
        to_card(card, d, image)
        print(f'RK{d}: {-(-len(image) // 512):,} sectors of {rest[1]}')
        return True
    if verb == 'take' and len(rest) == 2:
        image = on_card(card, d)
        if image is None:
            raise ValueError(f'RK{d}: there is nothing on it')
        open(rest[1], 'wb').write(image)
        print(f'RK{d}: {SECTORS:,} sectors to {rest[1]}')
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
            used = sum(any(image[n:n + 512]) for n in range(0, len(image), 512))
            what = 'it can be started' if image[:2] != b'\0\0' else 'it has no first sector, so it cannot be started'
            out.append(f'RK{d}: a PDP-11 disk, {used:,} of its {SECTORS:,} sectors are not empty; {what}')
    return out


class Unix:
    """The files of a Unix disk of 1975, as the sixth edition and MINI-UNIX lay it out. Sector 1 is the "super block": how many
    sectors of inodes there are, how long the file system is, and the free sectors. An inode is 32 bytes: 16 to a sector, from
    sector 2 on, and number 1 is the root. It has 8 sector numbers: the file's own sectors, or, if the file is "large", sectors
    of 256 more numbers each. A directory is a file of 16-byte entries: an inode's number and a name"""

    def __init__(self, image):
        self.image = image
        self.inodes, self.size = self.words(1)[:2]

    def sector(self, n):
        return self.image[n * 512:n * 512 + 512]

    def words(self, n):
        s = self.sector(n)
        return [s[i] | s[i + 1] << 8 for i in range(0, 512, 2)]

    def inode(self, n):
        """(mode, links, length, the 8 numbers)"""
        at = (n + 31) * 32
        i = self.image[at:at + 32]
        return i[0] | i[1] << 8, i[2], i[5] << 16 | i[6] | i[7] << 8, [i[j] | i[j + 1] << 8 for j in range(8, 24, 2)]

    def sectors(self, n):
        """(the file's own sectors, 0 for one that was never written; those that only hold numbers)"""
        mode, _, length, at = self.inode(n)
        if not mode & 0o10000:
            return at[:-(-length // 512)], []
        own = [x for a in at for x in (self.words(a) if a else [0] * 256)]
        return own[:-(-length // 512)], [a for a in at if a]

    def read(self, n):
        return b''.join(self.sector(s) if s else bytes(512) for s in self.sectors(n)[0])[:self.inode(n)[2]]

    def directory(self, n):
        d = self.read(n)
        return {d[i + 2:i + 16].rstrip(b'\0').decode('latin-1'): d[i] | d[i + 1] << 8 for i in range(0, len(d), 16) if d[i] | d[i + 1]}

    def find(self, path):
        n = 1
        for name in path.strip('/').split('/'):
            n = self.directory(n)[name]
        return n

    def free(self):
        """The free sectors: up to 100 in the super block, and the first of them holds the next 100."""
        out, words = [], self.words(1)
        count, at = words[2], words[3:103]
        while count:
            out += at[:count]
            if not at[0]:
                return [n for n in out if n]
            words = self.words(at[0])
            count, at = words[0], words[1:101]
        return [n for n in out if n]

    def wrong(self):
        """What is wrong with the disk, a line for each thing: a sector in two places or in none, a number that is no sector's, a file whose
        count of names is not right. It is what Unix's own icheck and dcheck look for"""
        first, bad, owner = 2 + self.inodes, [], {}

        def take(n, whose):
            if not first <= n < self.size:
                bad.append(f'{whose} has sector {n}, which is not one for files')
            elif n in owner:
                bad.append(f'sector {n} is in {owner[n]} and {whose}')
            owner[n] = whose
        used = [n for n in range(1, self.inodes * 16 + 1) if self.inode(n)[0] & 0o100000]
        links = dict.fromkeys(used, 0)
        for n in used:
            kind = self.inode(n)[0] & 0o60000
            if kind in (0, 0o40000):                    # (the others are devices)
                own, numbers = self.sectors(n)
                for s in own + numbers:
                    if s:
                        take(s, f'file {n}')
                if kind:
                    for name, to in self.directory(n).items():
                        if to in links:
                            links[to] += 1
                        else:
                            bad.append(f'{name} in directory {n} is file {to}, which is not there')
        for s in self.free():
            take(s, 'the free list')
        bad += [f'file {n} has {links[n]} names and says {self.inode(n)[1]}' for n in used if links[n] != self.inode(n)[1]]
        lost = [s for s in range(first, self.size) if s not in owner]
        return bad + ([f'{len(lost)} sectors are nowhere: {lost[:10]}'] if lost else [])
