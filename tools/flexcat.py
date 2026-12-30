#!/usr/bin/env python3
"""A catalogue of the programs on a folder of FLEX disks: each one listed once, however many disks hold it.

    python3 tools/flexcat.py FOLDER [OUT.TSV]

FOLDER holds .DSK images, such as the FLEX Software Archive's (docs/6809.md says where it is; it is not in this
repository). A program is a file whose name ends .CMD or .BIN (a FLEX binary), .BAS (BASIC's text) or .BAC (Extended
BASIC's). Two files with the same name are the same program if they are for the same CPU: its versions are the
different contents. A 6800 COPY.CMD and a 6809 COPY.CMD are two.

Each line of OUT.TSV (or the screen) is one program, the one found on most disks first:

  name       the file's name
  disks      on how many disks, and versions: how many different contents
  bytes      the commonest version's size: what it loads, for a binary; the file's bytes, for BASIC
  cpu        6809 or 6800, for a binary: which FLEX's calls it names ($CDxx is 6809 FLEX's, $ADxx 6800 FLEX's)
  chips      the addresses outside RAM and FLEX that it names, as a CPU's chips would be: $E000-$EFFF, where
             SWTPC's ports are; $F000-$F7FF, a monitor's ROM. SBUG's table at $F800 is left out, for VMH11 has
             it, and so is $FF00 up, where the vectors and too many data bytes look like addresses. The three
             named most, with how often
  source     the disks' text files with the same first name, such as NAME.TXT beside NAME.CMD
  about      the first line of words of a text file beside it that is its document (.DOC, .HLP, .MAN or .TXT)
  where      the first three disks that hold it

What the catalogue says of chips and the CPU is read from the bytes and is a guess: data can look like an address."""
import collections
import hashlib
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import flexdisk                                         # noqa: E402

PROGRAM = ('.CMD', '.BIN', '.BAS', '.BAC')
SOURCE = ('.TXT', '.ASM', '.SRC', '.C', '.PAS', '.BAS', '.FTH', '.4TH', '.LSP', '.PL9', '.A09')
DOCUMENT = ('.DOC', '.HLP', '.MAN', '.TXT')
# the 6809's and the 6800's codes whose operand is an address of 16 bits: JMP, JSR, loads, stores and the like
EXTENDED = {0x7E, 0xBD, 0xB6, 0xF6, 0xB7, 0xF7, 0xFC, 0xFD, 0xBE, 0xBF, 0xFE, 0xFF, 0x7D, 0x7F, 0x7C, 0x7A, 0x73,
            0xB1, 0xF1, 0xB4, 0xF4, 0xB5, 0xF5, 0xBA, 0xFA, 0xBB, 0xFB}


def chips(pieces):
    """{a block of addresses: how often} that the program's code names outside RAM and FLEX"""
    seen = collections.Counter()
    for _, data in pieces:
        for i in range(len(data) - 2):
            if data[i] in EXTENDED:
                at = data[i + 1] << 8 | data[i + 2]
                if 0xE000 <= at < 0xF800:
                    seen[f'${at & 0xFFF0:04X}'] += 1
    return seen


def cpu(pieces):
    """6809 or 6800: which FLEX's entry points the code calls, $CD00-$CD4F or $AD00-$AD4F"""
    count = collections.Counter()
    for _, data in pieces:
        for i in range(len(data) - 2):
            if data[i] in (0x7E, 0xBD) and data[i + 2] < 0x50 and data[i + 1] in (0xCD, 0xAD):
                count[data[i + 1]] += 1
    if not count:
        return '?'
    return '6809' if count[0xCD] >= count[0xAD] else '6800'


def first_words(text):
    """The first line of a text that has a few words in it"""
    for line in text.splitlines():
        line = line.strip(' *;\t')
        if len(re.findall(r'[A-Za-z]{3,}', line)) >= 3:
            return line[:100]
    return ''


def catalogue(folder):
    """[a dict for each program], the one on most disks first"""
    found = collections.defaultdict(lambda: dict(versions=collections.Counter(), disks=[], source=set(), about=''))
    contents, kinds = {}, {}
    for name in sorted(os.listdir(folder)):
        if not name.upper().endswith('.DSK'):
            continue
        try:
            disk = flexdisk.Disk(open(os.path.join(folder, name), 'rb').read())
            files = disk.files()
        except Exception:                   # not a FLEX disk, or one too damaged to read
            continue
        names = {f['name'] for f in files}
        for f in files:
            stem, ext = os.path.splitext(f['name'])
            if ext not in PROGRAM:
                continue
            try:
                data = disk.read(f['name'])
            except Exception:
                continue
            key = hashlib.md5(data).hexdigest()
            if key not in contents:
                contents[key] = data
                kinds[key] = cpu(flexdisk.records(data)[0]) if ext in ('.CMD', '.BIN') else ''
            entry = found[f['name'], kinds[key]]
            entry['versions'][key] += 1
            if name[:-4] not in entry['disks']:
                entry['disks'].append(name[:-4])
            for other in names:
                o_stem, o_ext = os.path.splitext(other)
                if o_stem == stem and other != f['name'] and o_ext in SOURCE:
                    entry['source'].add(other)
                if o_stem == stem and o_ext in DOCUMENT and not entry['about']:
                    try:
                        entry['about'] = first_words(disk.read_text(other))
                    except Exception:
                        pass
    rows = []
    for (name, kind), entry in found.items():
        common = contents[entry['versions'].most_common(1)[0][0]]
        row = dict(name=name, disks=len(entry['disks']), versions=len(entry['versions']), bytes=len(common.rstrip(b'\0')),
                   cpu=kind, chips='', source=' '.join(sorted(entry['source'])), about=entry['about'],
                   where=' '.join(entry['disks'][:3]))
        if name.endswith(('.CMD', '.BIN')):
            try:
                pieces, _ = flexdisk.records(common)
            except Exception:
                pieces = []
            row['bytes'] = sum(len(d) for _, d in pieces) or row['bytes']
            row['chips'] = ' '.join(f'{k}x{v}' for k, v in chips(pieces).most_common(3))
        rows.append(row)
    rows.sort(key=lambda r: (-r['disks'], r['name']))
    return rows


COLUMNS = ['name', 'disks', 'versions', 'bytes', 'cpu', 'chips', 'source', 'about', 'where']

if __name__ == '__main__':
    if len(sys.argv) not in (2, 3):
        raise SystemExit(__doc__)
    rows = catalogue(sys.argv[1])
    lines = ['\t'.join(COLUMNS)] + ['\t'.join(str(r[c]) for c in COLUMNS) for r in rows]
    if len(sys.argv) == 3:
        open(sys.argv[2], 'w').write('\n'.join(lines) + '\n')
        print(f'{len(rows)} programs, {sum(r["cpu"] == "6809" for r in rows)} of them for the 6809: {sys.argv[2]}')
    else:
        print('\n'.join(lines))
