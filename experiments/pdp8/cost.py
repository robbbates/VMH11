#!/usr/bin/env python3
"""What the measured session would take on VMH11: each instruction's steps, from trial.py where it was run and reckoned
from the same pieces where it was not, times how often it came.

    python3 experiments/pdp8/cost.py experiments/pdp8/counts.txt [-v]"""
import sys, collections
STEP = 135.6e-9
# steps by the high byte's five bits: operation, I, this page. Run in the trial, but for AND I, ISZ I, JMS and JMP through page 0
MEM = {0o0:41, 0o1:41, 0o2:73, 0o3:64,   0o4:35, 0o5:35, 0o6:67, 0o7:58,   0o10:26, 0o11:26, 0o12:58, 0o13:49,
       0o14:55, 0o15:55, 0o16:90, 0o17:81,   0o20:59, 0o21:59, 0o22:95, 0o23:86,   0o24:17, 0o25:17, 0o26:51, 0o27:42}
SECTOR = 94000                          # a sector: the 12 ms that ROM bank 14 takes, and a word every 20 steps to shift it
def cost(ir):
    op = ir >> 9
    if op < 6: return MEM[ir >> 7] + (16 if op < 6 and ir & 0o770 == 0o410 and not ir & 0o200 else 0)
    if op == 6:
        if ir & 0o7707 == 0o6201: return 24                 # CDF
        if ir & 0o7700 == 0o6200: return 75                 # CIF: it, and the slow jump after it
        return 45                                           # the devices: a second DISP, by the device
    if not ir & 0o400: return 26 + 5 * bin(ir & 0o376).count('1') + (6 if ir & 1 else 0)
    if not ir & 1: return 26 + (6 if ir & 0o200 else 0) + 4 * max(0, bin(ir & 0o160).count('1') - 1)
    return {0o7405: 420, 0o7407: 700}.get(ir & 0o7417, 150 if ir & 0o16 else 32)
def main():
    jobs, name = collections.OrderedDict(), None
    for l in open(sys.argv[1]):
        w = l.split()
        if l[0] == '@': name = w[1].rstrip(':'); jobs[name] = [int(w[2]), int(w[4]), int(w[7]), collections.Counter()]
        elif l[0] not in 'CF': jobs[name][3][int(w[0], 8)] += int(w[1])
    allh = collections.Counter(); tot = 0
    print('%-18s %11s %8s %8s %9s %9s %9s' % ('job', 'instructions', 'sectors', 'steps', 'cpu s', 'disk s', 'together'))
    for n, (ins, r, wr, h) in jobs.items():
        s = sum(cost(i) * c for i, c in h.items()); k = sum(h.values()); allh += h; tot += s
        if k: print('%-18s %11d %8d %8.1f %9.1f %9.1f %9.1f' % (n, k, r + wr, s / k, s * STEP, (r + wr) * SECTOR * STEP, (s + (r + wr) * SECTOR) * STEP))
    k = sum(allh.values()); print('%-18s %11d %8s %8.1f' % ('all', k, '', tot / k))
    names = 'AND TAD ISZ DCA JMS JMP IOT OPR'.split(); g = collections.Counter(); gs = collections.Counter()
    for i, c in allh.items():
        key = names[i >> 9] + (' I' if i >> 9 < 6 and i & 0o400 else '')
        if i >> 9 == 7: key = 'OPR ' + ('1' if not i & 0o400 else '2' if not i & 1 else '3')
        g[key] += c; gs[key] += c * cost(i)
    for a, c in g.most_common(): print('  %-7s %5.1f %% of the instructions, %5.1f %% of the steps' % (a, 100 * c / k, 100 * gs[a] / tot))
main()
