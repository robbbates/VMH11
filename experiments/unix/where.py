#!/usr/bin/env python3
"""Which routines of the system the instructions were in.

    python3 where.py pc.txt rkmx [phase ...]

pc.txt is the counters' file by PC (VMH_PC), and KERNEL the system's own file with its
symbols in it (MINI-UNIX's /rkmx), which is not kept here: see the readme."""
import sys, struct, collections, bisect

def symbols(path):
    d = open(path, 'rb').read()
    magic, text, data, bss, syms = struct.unpack('<5H', d[:10])
    at = 16 + text + data
    if struct.unpack('<H', d[14:16])[0] == 0: at += text + data       # relocation bits, if they are there
    out = []
    for i in range(at, at + syms, 12):
        name = d[i:i + 8].rstrip(b'\0').decode('ascii', 'replace')
        typ, val = struct.unpack('<HH', d[i + 8:i + 12])
        if (typ & 7) == 2 and not name.startswith('L'): out.append((val, name))   # text symbols
    return sorted(out)

def load(path):
    blocks, cur = {}, None
    for line in open(path):
        f = line.split()
        if f[0] == '@': cur = blocks.setdefault(int(f[1]), {})
        else: cur[int(f[0], 8)] = int(f[1])
    return blocks

if __name__ == '__main__':
    blocks = load(sys.argv[1]); syms = symbols(sys.argv[2])
    addrs = [a for a, _ in syms]
    which = [int(a) for a in sys.argv[3:]] or sorted(blocks)[1:]
    tot = collections.Counter(); n = 0
    for ph in which:
        prev = blocks.get(ph - 1, {})
        for pc, c in blocks[ph].items():
            c -= prev.get(pc, 0)
            if not c: continue
            n += c
            if pc >= 0o60000: tot['(the user\'s program)'] += c
            else:
                i = bisect.bisect_right(addrs, pc) - 1
                tot[syms[i][1] if i >= 0 else '(low)'] += c
    print('phases', which, 'instructions', n)
    acc = 0
    for name, c in tot.most_common(28):
        acc += c
        print('  %-22s %9d  %5.1f%%  (%5.1f%%)' % (name, c, 100 * c / n, 100 * acc / n))
