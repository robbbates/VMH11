#!/usr/bin/env python3
"""The first count of part 2: which instructions the nine programs run, which follow which, and where the steps go.

    python3 experiments/hardware-study-3/counts.py prepare DIR     a copy of this repository in DIR, whose model counts
    (build the ROMs in DIR: sh tools/build_roms.sh)
    python3 experiments/hardware-study-3/counts.py skips DIR OUT   the waits for a key of each ROM in DIR, as files in OUT
    (run the measuring tools in DIR with COUNT_DIR=a folder for each program, and COUNT_SKIP=OUT)
    python3 experiments/hardware-study-3/counts.py report NAME=FOLDER ...     the tables, as Markdown
    python3 experiments/hardware-study-3/counts.py where NAME=FOLDER ROM.lst [N]   the N busiest routines of one program

The copy's tools/model.c is this repository's with a few lines more. In every step it counts one for the step's
number and one for the address of the instruction the step belongs to. At every FETCH it counts the code, the
code with the one before it, and the code with the two before it. The counts are kept in two files for each
process, so they survive a test that stops its model the hard way. Nothing in this repository is changed.

What the counts are of: everything the model did while the tool ran, but for the waits for a key. A machine that
waits for a key runs the same four instructions round and round, and in BASIC and Lisp that was 89 and 75 of every
100 steps: the tools type the programs in. So "skips" looks up, in each ROM's listing, the routines that only wait
(WAITS below names them), and the model leaves out every instruction that lies in one of them. Such a routine ends at the
next label, or where the listing's bytes stop following one another (a PLACE), whichever comes first: the
interpreters' routines for their codes have no labels, and must not be left out with a wait that stands before
them. The pair and the three start anew after such a wait. The machine starting up, and a program being read in, are still counted.
"""
import glob
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import places                                             # noqa: E402

STEP, CODE, PAIR, ADDR, TIMES, HASH, WORDS = 0, 64, 320, 65856, 82240, 98624, 98626

DECLARE = r'''
/* ---- experiments/hardware-study-3/counts.py: count steps, codes, pairs and threes */
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>
enum { CNT_STEP = 0, CNT_CODE = 64, CNT_PAIR = 320, CNT_ADDR = 65856, CNT_TIMES = 82240, CNT_HASH = 98624, CNT_WORDS = 98626 };
static unsigned long long *cnt;
static unsigned *cnt3, cnt_1 = 0x5C, cnt_2 = 0x5C, cnt_at, cnt_off;
static unsigned char cnt_skip[16384];
static void *cnt_file(const char *dir, const char *end, size_t size) {
    char name[1024];
    int fd;
    void *p;
    if (!dir) return calloc(1, size);
    snprintf(name, sizeof name, "%s/%ld.%s", dir, (long)getpid(), end);
    if ((fd = open(name, O_RDWR | O_CREAT, 0644)) < 0 || ftruncate(fd, size)) return calloc(1, size);
    p = mmap(0, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    return p == MAP_FAILED ? calloc(1, size) : p;
}
static void __attribute__((constructor)) cnt_open(void) {
    cnt = cnt_file(getenv("COUNT_DIR"), "bin", CNT_WORDS * sizeof *cnt);
    cnt3 = cnt_file(getenv("COUNT_DIR"), "tri", (1 << 24) * sizeof *cnt3);
}
'''
AT_FETCH = r'''        if (!cnt[CNT_HASH + 1]) {
            unsigned long long h = 1469598103934665603ULL; char name[1024]; FILE *sk; unsigned lo, hi;
            for (int i = 0; i < 8192; i++) h = (h ^ rom[i]) * 1099511628211ULL;
            cnt[CNT_HASH] = h; cnt[CNT_HASH + 1] = 1;
            snprintf(name, sizeof name, "%s/%016llx", getenv("COUNT_SKIP") ? getenv("COUNT_SKIP") : ".", h);
            if (getenv("COUNT_SKIP") && (sk = fopen(name, "r"))) { while (fscanf(sk, "%x %x", &lo, &hi) == 2) for (; lo < hi && lo < 16384; lo++) cnt_skip[lo] = 1; fclose(sk); }
        }
        cnt_off = cnt_skip[pc];                                  /* an instruction that only waits for a key is not counted */
        if (cnt_off) cnt_1 = cnt_2 = 0x5C;                       /* ($5C is no instruction: what follows a wait follows nothing) */
        else {
            cnt_at = pc; cnt[CNT_TIMES + pc]++; cnt[CNT_CODE + code]++; cnt[CNT_PAIR + cnt_1 * 256 + code]++;
            cnt3[cnt_2 << 16 | cnt_1 << 8 | code]++; cnt_2 = cnt_1; cnt_1 = code;
        }
'''
EACH_STEP = '    if (s == FETCH ? !cnt_skip[pc] || !cnt[CNT_HASH + 1] : !cnt_off) { cnt[CNT_STEP + s]++; cnt[CNT_ADDR + (s == FETCH ? pc : cnt_at)]++; }\n'
PATCHES = [                                                     # (the line that has this, put before it, put after it)
    ('static unsigned s = FETCH, f;', None, DECLARE),
    ('        pc = COUNT(pc);\n        s = code_step[code];\n', AT_FETCH, None),
    ('static void step(void) {\n    steps++;\n', None, None),   # the second line of this one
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
        elif after:
            end = text.index('\n', at) + 1
            text = text[:end] + after + text[end:]
        else:
            text = text[:at + len(anchor)] + EACH_STEP + text[at + len(anchor):]
    open(path, 'w').write(text)
    print(f'{to}: a copy, with a model that counts. Build its ROMs (sh tools/build_roms.sh), and run its tools with COUNT_DIR set.')


def fnv(data):
    h = 1469598103934665603
    for b in data[:8192].ljust(8192, b'\0'):
        h = ((h ^ b) * 1099511628211) & (1 << 64) - 1
    return h


def read(folder, rom=None):
    """The counts of every process that left files in the folder, added up. rom: only those that ran this ROM."""
    import numpy
    total, three, runs, others = numpy.zeros(WORDS, numpy.uint64), numpy.zeros(1 << 24, numpy.uint64), 0, set()
    for path in sorted(glob.glob(os.path.join(folder, '*.bin'))):
        one = numpy.fromfile(path, numpy.uint64)
        if len(one) != WORDS or not one[HASH + 1]:
            continue
        if rom is not None and int(one[HASH]) != rom:
            others.add(int(one[HASH]))
            continue
        total += one
        three += numpy.fromfile(path[:-3] + 'tri', numpy.uint32)
        runs += 1
    return total, three, runs, others


def instructions():
    """For each code: the name of its instruction (one name for a whole row of the table), and its steps."""
    import steps
    return [(None, 0) if c is None else (c[0].written, c[0].steps) for c in steps.by_code()]


def short(code, names):
    """A code as the report writes it: the instruction, and for the ALU's rows which of the eight."""
    name = names[code][0]
    if name is None:
        return f'${code:02X}?'
    ops = ['LDA', 'AND', 'OR', 'XOR', 'ADD', 'ADC', 'SUB', 'SBB']
    stores = ['INC', 'DEC', 'ORS', 'XORS', 'ADDS', 'ADCS', 'SUBS', 'SBBS']
    jumps = ['JMP', 'JZ', 'JNZ', 'JC', 'JNC', 'J5', 'J6', 'J7']
    if name.startswith('op '):
        return ops[code & 7] + name[2:]
    if name.startswith('opS '):
        return stores[code & 7] + name[3:]
    if name.startswith('Jcc'):
        return ('J' if code & 7 else 'JMP') + ('cc' if code & 7 else '') + (' short' if 'short' in name else '')
    return name


def table(head, rows):
    print('| ' + ' | '.join(head) + ' |')
    print('|' + '---|' * len(head))
    for r in rows:
        print('| ' + ' | '.join(str(x) for x in r) + ' |')
    print()


def report(args):
    import steps
    names = instructions()
    tab = steps.table()
    by_number = {s.number: s for s in tab.values()}
    roms = {fnv(open(p, 'rb').read()): os.path.basename(p)[:-4] for p in glob.glob(os.path.join(places.BANKS, '*', '*', '*.bin'))}
    progs = []
    for a in args:
        name, _, folder = a.partition('=')
        want = fnv(open(places.rom(name.split('-')[0] + '.bin'), 'rb').read()) if os.path.exists(places.rom(name.split('-')[0] + '.bin')) else None
        total, three, runs, others = read(folder, want)
        progs.append((name, total, three, runs))
        print(f'{name}: {runs} runs of the model, {int(total[STEP:STEP + 64].sum()):,} steps, {int(total[CODE:CODE + 256].sum()):,} instructions'
              + (f' (left out: runs of {", ".join(sorted(roms.get(h, "another ROM") for h in others))})' if others else ''))
    print()
    head = [''] + [p[0] for p in progs]
    pct = lambda x, of: f'{100 * x / of:.1f}' if of else '-'

    print('### Steps for an instruction, and how many of the steps are a FETCH\n')
    rows = [['steps for an instruction'] + [f'{p[1][STEP:STEP + 64].sum() / max(1, p[1][CODE:CODE + 256].sum()):.2f}' for p in progs],
            ['FETCH, % of steps'] + [pct(p[1][STEP + tab['FETCH'].number], p[1][STEP:STEP + 64].sum()) for p in progs]]
    table(head, rows)

    print('### Where the steps go: by instruction, % of all steps (its FETCH counted with it)\n')
    share = []
    for name, total, three, runs in progs:
        s, all_ = {}, float(total[STEP:STEP + 64].sum())
        for code in range(256):
            n = int(total[CODE + code])
            if n:
                w = short(code, names)
                steps_ = names[code][1]
                steps_ = int(steps_) if steps_.isdigit() else 2          # block: the bytes are counted below
                s[w] = s.get(w, 0) + n * steps_
        block = int(total[STEP + tab['block'].number])
        if block:
            s['block'] = int(total[CODE + 0x5D]) + block
        share.append({w: 100 * v / all_ for w, v in s.items()})
    order = sorted({w for s in share for w in s}, key=lambda w: -max(s.get(w, 0) for s in share))
    table(['Instruction'] + head[1:] + ['most'], [[w] + [f'{s[w]:.1f}' if w in s else '' for s in share] + [f'{max(s.get(w, 0) for s in share):.1f}'] for w in order if max(s.get(w, 0) for s in share) >= 1.0])

    print('### By kind, % of all steps\n')
    kinds = {'load, logic and sums into A': lambda w: w.split()[0] in ('LDA', 'AND', 'OR', 'XOR', 'ADD', 'ADC', 'SUB', 'SBB'),
             'sums into a cell, INC, DEC, POP': lambda w: w.split()[0] in ('INC', 'DEC', 'ORS', 'XORS', 'ADDS', 'ADCS', 'SUBS', 'SBBS', 'POP'),
             'stores (STA, STI, STC, block)': lambda w: w.split()[0] in ('STA', 'STI', 'STC', 'block'),
             'pointing MAR (LML, LMH, LDM, LMP, INM)': lambda w: w.split()[0] in ('LML', 'LMH', 'LDM', 'LMP', 'INM'),
             'jumps': lambda w: w[0] == 'J',
             'DISP': lambda w: w == 'DISP',
             'CALL and RET': lambda w: w.split()[0] in ('CALL', 'RET')}
    table(['Kind'] + head[1:], [[k] + [f'{sum(v for w, v in s.items() if test(w)):.1f}' for s in share] for k, test in kinds.items()])

    print('### What each block of the machine does, % of all steps\n')
    busy = {'the ROM talks (PC counts)': lambda l: 'ROM_OE' in l, 'RAM or the UART talks': lambda l: 'RD' in l, 'A talks': lambda l: 'A_OE' in l,
            'nobody talks': lambda l: not l & {'ROM_OE', 'RD', 'A_OE'},
            'RAM is written': lambda l: 'WR' in l, 'RAM is neither read nor written': lambda l: not l & {'RD', 'WR'},
            'the ALU makes a new A': lambda l: 'A_LD' in l, 'the ALU does nothing': lambda l: 'A_LD' not in l,
            'MAR is loaded or counts': lambda l: bool(l & {'MARL_LD', 'MARH_LD', 'MAR_CNT'}), 'MAR stands still': lambda l: not l & {'MARL_LD', 'MARH_LD', 'MAR_CNT'},
            'PC counts or is loaded': lambda l: bool(l & {'ROM_OE', 'PC_LD', 'PC_LD?'}), 'PC stands still': lambda l: not l & {'ROM_OE', 'PC_LD', 'PC_LD?'},
            'RAM is idle and the ALU is idle': lambda l: not l & {'RD', 'WR', 'A_LD'},
            'RAM is idle and MAR stands still': lambda l: not l & {'RD', 'WR', 'MARL_LD', 'MARH_LD', 'MAR_CNT'}}
    rows = []
    for k, test in busy.items():
        rows.append([k] + [pct(sum(int(p[1][STEP + n]) for n, s in by_number.items() if test(s.lines)), p[1][STEP:STEP + 64].sum()) for p in progs])
    table(['In a step'] + head[1:], rows)

    print('### The steps themselves, % of all steps\n')
    order = sorted(tab.values(), key=lambda s: -max(p[1][STEP + s.number] / p[1][STEP:STEP + 64].sum() for p in progs))
    table(['Step'] + head[1:], [[s.name] + [pct(p[1][STEP + s.number], p[1][STEP:STEP + 64].sum()) for p in progs] for s in order
                                 if max(p[1][STEP + s.number] / p[1][STEP:STEP + 64].sum() for p in progs) >= 0.005])

    for name, total, three, runs in progs:
        import numpy
        all_ = float(total[STEP:STEP + 64].sum())
        pair = total[PAIR:PAIR + 65536]
        pairs, threes = {}, {}
        for i in numpy.nonzero(pair)[0]:
            i = int(i)
            if names[i >> 8][0] and names[i & 255][0]:
                k = f'{short(i >> 8, names)} ; {short(i & 255, names)}'
                pairs[k] = pairs.get(k, 0) + int(pair[i])
        for j in numpy.argsort(three)[::-1][:4000]:
            j = int(j)
            if three[j] and names[j >> 16][0] and names[j >> 8 & 255][0] and names[j & 255][0]:
                k = f'{short(j >> 16, names)} ; {short(j >> 8 & 255, names)} ; {short(j & 255, names)}'
                threes[k] = threes.get(k, 0) + int(three[j])
        print(f'### {name}: the pairs and threes that come most\n')
        print('The number is the steps that would go if the pair, or the three, were one instruction with one FETCH, in % of all')
        print('the steps of this program: one step for each time a pair comes, two for a three. Pairs lie over each other, so the')
        print('numbers can\'t be added up.\n')
        top, top3 = sorted(pairs.items(), key=lambda kv: -kv[1])[:16], sorted(threes.items(), key=lambda kv: -kv[1])[:16]
        table(['Pair', '%', 'Three', '%'], [[k, f'{100 * v / all_:.1f}', k3, f'{200 * v3 / all_:.1f}'] for (k, v), (k3, v3) in zip(top, top3)])


def labels_of(listing):
    import re
    labels = {}
    for line in open(listing, errors='replace'):
        m = re.match(r'([0-9A-F]{4})  (?:[0-9A-F]{2} )* +([A-Za-z_][\w.]*):', line)
        if m:
            labels.setdefault(int(m.group(1), 16), []).append(m.group(2))
    return labels


WAITS = {'b8script': 'KEY KEY1 WAIT1 WAIT2 WAIT3 WAIT4', 'basic': 'GETKEY GETK1 GETK2 RDL1 KEY', 'lisp': 'GETKEY GETKEY1 GETKEY2 RDL1',
         'zork': 'KEY KEY0', 'cpm': 'KEYWAIT BOOTKEY', 'z80': 'KEYWAIT BOOTKEY'}


def end_of(listing, start):
    """Where the piece of code that begins at start ends: at the next label, or where the listing's bytes stop following
       one another, whichever comes first. (A routine with no label of its own may lie right behind: an interpreter's
       routines for its codes stand at places that DISP can reach, and have none.)"""
    import re
    at, labels = None, labels_of(listing)
    for line in open(listing, errors='replace'):
        m = re.match(r'([0-9A-F]{4})  ((?:[0-9A-F]{2} )+)', line)
        if not m:
            continue
        a, n = int(m.group(1), 16), len(m.group(2).split())
        if at is None:
            if a == start:
                at = a + n
        elif a != at or a in labels:
            return at
        else:
            at = a + n
    return at


def skips(root, out):
    """For each ROM in root that has routines which only wait for a key: a file of their addresses, for COUNT_SKIP."""
    os.makedirs(out, exist_ok=True)
    for name, waits in WAITS.items():
        for listing in glob.glob(os.path.join(root, 'banks', '*', '*', name + '*.lst')):
            labels = labels_of(listing)
            lines = [f'{a:04X} {end_of(listing, a):04X}  {" ".join(labels[a])}' for a in sorted(labels) if set(labels[a]) & set(waits.split())]
            h = fnv(open(listing[:-4] + '.bin', 'rb').read())
            open(os.path.join(out, f'{h:016x}'), 'w').write(''.join(l[:9] + '\n' for l in lines))    # two numbers a line, and nothing else: the model reads them with fscanf
            print(os.path.basename(listing), len(lines), 'pieces:', '; '.join(lines))


def where(arg, listing, top=25):
    """The busiest routines: steps by the label an instruction stands under, from the ROM's listing."""
    import re
    name, _, folder = arg.partition('=')
    rom = fnv(open(listing[:-4] + '.bin', 'rb').read())
    total, three, runs, others = read(folder, rom)
    labels = {a: n[0] for a, n in labels_of(listing).items()}
    by, cur = {}, '(start)'
    all_ = float(total[ADDR:ADDR + 16384].sum())
    for a in range(16384):
        cur = labels.get(a, cur)
        if total[ADDR + a]:
            by.setdefault(cur, [0, 0])
            by[cur][0] += int(total[ADDR + a])
            by[cur][1] += int(total[TIMES + a])
    print(f'{name}: {runs} runs, {all_:,.0f} steps')
    for label, (s, t) in sorted(by.items(), key=lambda kv: -kv[1][0])[:top]:
        print(f'  {label:<16} {100 * s / all_:6.2f}% of steps  {t:>14,} instructions')


if __name__ == '__main__':
    if sys.argv[1:2] == ['prepare'] and len(sys.argv) == 3:
        prepare(sys.argv[2])
    elif sys.argv[1:2] == ['report'] and len(sys.argv) > 2:
        report(sys.argv[2:])
    elif sys.argv[1:2] == ['skips'] and len(sys.argv) == 4:
        skips(sys.argv[2], sys.argv[3])
    elif sys.argv[1:2] == ['where'] and len(sys.argv) >= 4:
        where(sys.argv[2], sys.argv[3], *[int(x) for x in sys.argv[4:5]])
    else:
        sys.exit(__doc__)
