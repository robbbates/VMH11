#!/usr/bin/env python3
"""The session's jobs, in seconds on VMH11: the instructions of each by what they would take
(cost.py), and its disk blocks at 30 thousandths of a second each.

    python3 times.py counts/session-eis.txt.gz counts/session-1105.txt.gz

The first file is the run on a PDP-11 that has multiply and divide, as the ROM would be. The second, if it
is given, is the same session on a PDP-11/05, where MINI-UNIX does those by a trap: the count of its
instructions is put beside the other."""
import sys, collections
import mix, cost

JOBS = ['from the system\'s name to "login:"', 'logging in', 'ls', 'ls -l /bin (71 files)', '(a file of 100 lines made)',
        'ed: 100 lines read, printed, changed, searched, written', '(hello.c typed in)', 'cc hello.c', 'a.out', 'date',
        'sync', 'cat of 1,656 characters to the terminal', 'the same to a file', 'sleep 10']
SECTOR = 0.030          # seconds for one sector of the card: docs/sd-card.md
STEP = 1 / 7372800

def phases(path):
    b = mix.load(path)
    ph = [mix.diff(b[i - 1], b[i]) if i else b[0] for i in range(len(b))]
    first = next(i for i, p in enumerate(ph) if p['tot']['xfers'] == 1 and p['tot']['rdwords'] == 512)   # the boot block
    return ph[first + 1:]

def cpu(p):
    st = sum(cost.steps(w)[0] * c for w, c in p['hist'].items())
    st += (p['ior'].get(0o177776, 0) + p['iow'].get(0o177776, 0)) * cost.PS + p['tot']['ints'] * 160
    return st

if __name__ == '__main__':
    a = phases(sys.argv[1])
    b = phases(sys.argv[2]) if len(sys.argv) > 2 else None
    print('%-58s %9s %6s %7s %6s %6s %6s %8s %8s' % ('job', 'instr', 'steps', 'blocks', 'CPU s', 'card s', 'all s', 'back j.', 'page x.'))
    for i, name in enumerate(JOBS):
        p = a[i]; n = sum(p['hist'].values()); st = cpu(p)
        blocks = (p['tot']['rdwords'] + p['tot']['wrwords']) // 256
        line = '%-58s %9d %6.1f %7d %6.1f %6.1f %6.1f %8.0f %8.0f' % (name, n, st / n, blocks, st * STEP, blocks * SECTOR,
               st * STEP + blocks * SECTOR, st / max(1, p['tot']['backjumps']), st / max(1, p['tot']['seqcross']))
        if b: line += '   on an 11/05: %9d instr, %.1f times' % (sum(b[i]['hist'].values()), sum(b[i]['hist'].values()) / n)
        print(line)
    print('steps: for each instruction. back j., page x.: steps for each jump backwards that is taken, and for each time PC runs on over a page')
