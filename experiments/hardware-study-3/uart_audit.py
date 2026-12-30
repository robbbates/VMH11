#!/usr/bin/env python3
"""What do the nine programs really do at the UART's addresses? Every access, by the step that made it.

    python3 experiments/hardware-study-3/uart_audit.py prepare DIR     a copy of this repository in DIR, whose model counts
    (run any of the tests in DIR/tools with AUDIT_DIR=some/folder set: one folder for each program)
    python3 experiments/hardware-study-3/uart_audit.py report FOLDER ...
    python3 experiments/hardware-study-3/uart_audit.py listings        the same question put to banks/*/*/*.lst: which lines name a cell $F0-$FF

The copy's tools/model.c is this repository's with a few lines more: in every step that reads or stores while
MAR is $FEF0 to $FEFF it counts one, under (read or store, the address, this step, the step before, and whether
the step before read at these addresses too). The counts are kept in a file for each process, so they
survive a test that stops its model the hard way. Nothing in this repository is changed.

The report puts each count under what the datasheet of the TL16C550C makes of it:

  ok        a read by op_ram or a store by a_ram: MAR is set a whole step before, and stays through the next FETCH
  moves     the step itself moves MAR. The address then changes 3 to 21 ns BEFORE /RD lets go (the sheet asks
            20 ns after), or, in a store, at the same edge as /WR
  twice     the step before read here too: /RD may stay on from one to the next
  empty     $FEF0 to $FEF7, where nothing is: a read gives what the bus floats at
"""
import os
import shutil
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import places                                             # noqa: E402

SIZE = 2 * 16 * 64 * 64 * 2

DECLARE = r'''
/* ---- experiments/hardware-study-3/uart_audit.py: count what is done at $FEF0-$FEFF */
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>
#define AUDIT_SIZE (2 * 16 * 64 * 64 * 2)
static unsigned long long *audit_n;
static unsigned audit_prev = 28, audit_prev_read;
static void __attribute__((constructor)) audit_open(void) {
    const char *dir = getenv("AUDIT_DIR");
    char name[1024];
    int fd;
    audit_n = calloc(AUDIT_SIZE, sizeof *audit_n);
    if (!dir) return;
    snprintf(name, sizeof name, "%s/%ld.bin", dir, (long)getpid());
    if ((fd = open(name, O_RDWR | O_CREAT, 0644)) < 0 || ftruncate(fd, AUDIT_SIZE * sizeof *audit_n)) return;
    void *p = mmap(0, AUDIT_SIZE * sizeof *audit_n, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    if (p != MAP_FAILED) audit_n = p;
}
'''
COUNT = r'''
    if (io && (lines & (IS_RD | IS_WR)))
        audit_n[((((lines & IS_WR ? 16 : 0) + (mar & 15)) * 64 + s) * 64 + audit_prev) * 2 + audit_prev_read]++;
    audit_prev_read = io && (lines & IS_RD);
    audit_prev = s;
'''
PATCHES = [
    ('static unsigned s = FETCH, f;', None, DECLARE),                       # after the line that has this
    ('    int io = mar >= 0xFEF0 && mar <= 0xFEFF;', None, COUNT),
    ('        s = code_step[code];\n', '        audit_prev = 28; audit_prev_read = 0;\n', None),     # before: FETCH
]


def prepare(to):
    if os.path.exists(to):
        sys.exit(f'{to} is there already')
    shutil.copytree(ROOT, to, ignore=shutil.ignore_patterns('.git', 'build', 'ext'))
    path = os.path.join(to, 'tools', 'model.c')
    text = open(path).read()
    for anchor, before, after in PATCHES:
        assert text.count(anchor) == 1, anchor
        at = text.index(anchor)
        if before:
            text = text[:at] + before + text[at:]
        else:
            end = text.index('\n', at) + 1
            text = text[:end] + after + text[end:]
    open(path, 'w').write(text)
    print(f'{to}: a copy, with a model that counts. Run its tests with AUDIT_DIR set.')


def report(folders):
    import steps
    name = {s.number: s.name for s in steps.table().values()}
    lines = {s.number: set(s.lines) for s in steps.table().values()}
    for folder in folders:
        total = [0] * SIZE
        files = [f for f in os.listdir(folder) if f.endswith('.bin')]
        for f in files:
            data = open(os.path.join(folder, f), 'rb').read()
            for i, n in enumerate(struct.unpack(f'<{SIZE}Q', data)):
                if n:
                    total[i] += n
        rows = {}
        for i, n in enumerate(total):
            if not n:
                continue
            again, rest = i & 1, i >> 1
            prev, rest = rest & 63, rest >> 6
            step, rest = rest & 63, rest >> 6
            reg, store = rest & 15, rest >> 4
            moves = lines[step] & {'MAR_CNT', 'MARL_LD', 'MARH_LD'}
            kind = 'empty' if reg < 8 else 'moves' if moves else 'twice' if again else 'ok'
            if kind == 'ok' and name[step] not in ('op_ram', 'a_ram'):
                kind = 'other'
            key = (kind, 'store' if store else 'read', name[step], name[prev], again)
            rows.setdefault(key, [0, set()])
            rows[key][0] += n
            rows[key][1].add(reg)
        print(f'{os.path.basename(os.path.normpath(folder))}: {len(files)} runs of the model')
        for (kind, what, step, prev, again), (n, regs) in sorted(rows.items(), key=lambda r: (r[0][0] != 'ok', r[0])):
            where = ' '.join(f'${0xF0 + r:02X}' for r in sorted(regs))
            print(f'  {kind:<6} {what:<5} in {step:<14} after {prev:<14}{" (which read here too)" if again else ""} {n:>14,}  at {where}')
        if not rows:
            print('  nothing at $FEF0-$FEFF')


def listings():
    """Which lines of the ROMs' sources name a cell from $F0 up, and with which instruction."""
    import glob
    import re
    import steps
    codes = steps.by_code()
    for path in sorted(glob.glob(os.path.join(places.BANKS, '*', '*', '*.lst'))):
        seen = {}
        for line in open(path, errors='replace'):
            m = re.match(r'([0-9A-F]{4})  ((?:[0-9A-F]{2} )+) +(\S.*)', line)
            if not m:
                continue
            b = [int(x, 16) for x in m.group(2).split()]
            text = m.group(3).split(';')[0]
            text = text.lstrip('+ ')                              # a line that a macro made
            text = text.split(':', 1)[1] if text.split() and ':' in text.split()[0] else text
            c = codes[b[0]]
            if c is None or len(b) < 2 or not c[0].step.startswith('c_') or b[1] < 0xF0:
                continue
            if re.match(r'\s*(DB|DW|DS|BYTE|WORD|TEXT|PLACE)\b', text.strip(), re.I):
                continue
            key = (c[0].step, text.split()[0].upper() if text.split() else '?', b[1])
            seen[key] = seen.get(key, 0) + 1
        forms = {}
        for (step, word, cell), n in sorted(seen.items()):
            forms.setdefault(f'{word} cell ({step})', []).append(f'${cell:02X} x{n}')
        print(os.path.basename(path))
        for form, cells in forms.items():
            print(f'  {form:<24} {"  ".join(cells)}')
        if not seen:
            print('  none')


if __name__ == '__main__':
    if len(sys.argv) >= 3 and sys.argv[1] == 'prepare':
        prepare(sys.argv[2])
    elif len(sys.argv) >= 3 and sys.argv[1] == 'report':
        report(sys.argv[2:])
    elif sys.argv[1:] == ['listings']:
        listings()
    else:
        sys.exit(__doc__)
