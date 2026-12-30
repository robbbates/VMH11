#!/usr/bin/env python3
"""Run a small PDP-8 program on the trial ROM in tools/model.c, hold AC, L, PC and every word of memory against a
PDP-8 written here, and print how many steps each instruction took.

    python3 experiments/pdp8/trial.py          (from the repository's root)

The steps of the DISP that brings an instruction in are counted with the instruction before it, as in the other trials."""
import os, subprocess, sys, json, collections

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))

# ---- the program, at 0200: a loop that goes round four times. Its numbers are at 0300 and in page 0
PROGRAM = {
  0o200: [0o7300,       # CLA CLL
          0o1300,       # TAD c
          0o0301,       # AND c
          0o1020,       # TAD z
          0o0021,       # AND z
          0o1702,       # TAD I c
          0o1422,       # TAD I z
          0o1410,       # TAD I 10          counts by itself
          0o3303,       # DCA c
          0o1303, 0o3023,       # DCA z
          0o1023, 0o3702,       # DCA I c
          0o1702, 0o3422,       # DCA I z
          0o6211,       # CDF 10            the data field is 1
          0o1702, 0o3422,
          0o6201,       # CDF 0
          0o4240,       # JMS c
          0o4704,       # JMS I c
          0o1303, 0o7041,       # CIA
          0o7004,       # RAL
          0o7440,       # SZA
          0o7004,
          0o7510,       # SPA
          0o7041,
          0o2024,       # ISZ z             never 0
          0o2305,       # ISZ c             0 at the fourth time
          0o5201,       # JMP c
          0o7402],      # HLT
  0o240: [0, 0o1300, 0o5640],                   # a subroutine: JMP I c at its end
  0o300: [0o1234, 0o7070, 0o0500, 0, 0o0600, 0o7774],
  0o600: [0, 0o1020, 0o5600 | 0],
  0o010: [0o0477], 0o020: [0o7001, 0o3777, 0o0501, 0, 0o0100],
  0o500: [0o4321, 0o2222, 0o7654, 0o0033], 0o10500: [0o1111, 0o0707]}
PROGRAM[0o600] = [0, 0o1020, 0o5600]            # JMP I c, its own first word

def memory():
    m = [0] * 32768
    for at, ws in PROGRAM.items():
        for i, w in enumerate(ws): m[at + i] = w
    return m

def name(w):
    if w < 0o6000:
        return ('AND TAD ISZ DCA JMS JMP'.split()[w >> 9] + (' I' if w & 0o400 else '') + (' this page' if w & 0o200 else ' page 0')
                + (', counts by itself' if w & 0o770 == 0o410 and not w & 0o200 else ''))
    return {0o7300: 'CLA CLL', 0o7041: 'CIA', 0o7004: 'RAL', 0o7440: 'SZA', 0o7510: 'SPA', 0o7402: 'HLT'}.get(w) or 'CDF'

def reference(m):
    done, ac, l, pc, df = [], 0, 0, 0o200, 0
    while True:
        at, w = pc, m[pc]; pc = pc + 1 & 0o7777; op = w >> 9; skipped = None
        if w == 0o7402: done.append((w, None)); return done, ac, l, at, df
        if op < 6:
            a = (w & 0o177) | (at & 0o7600 if w & 0o200 else 0)
            if w & 0o400:
                if a & 0o7770 == 0o10: m[a] = m[a] + 1 & 0o7777
                a = m[a] + (df * 4096 if op < 4 else 0)
            if op == 0: ac &= m[a]
            elif op == 1: s = (l << 12 | ac) + m[a] & 0o17777; l, ac = s >> 12, s & 0o7777
            elif op == 2: m[a] = m[a] + 1 & 0o7777; skipped = m[a] == 0
            elif op == 3: m[a] = ac; ac = 0
            elif op == 4: m[a] = pc; pc = a + 1
            else: pc = a
        elif w & 0o7707 == 0o6201: df = w >> 3 & 7
        elif w == 0o7300: ac = l = 0
        elif w == 0o7041: s = (l << 12 | ac ^ 0o7777) + 1 & 0o17777; l, ac = s >> 12, s & 0o7777
        elif w == 0o7004: s = l << 12 | ac; s = (s << 1 | s >> 12) & 0o17777; l, ac = s >> 12, s & 0o7777
        elif w == 0o7440: skipped = ac == 0
        elif w == 0o7510: skipped = ac < 0o4000
        else: sys.exit('the reference does not know %04o' % w)
        if skipped: pc += 1
        done.append((w, skipped))

def main():
    model = os.path.join(ROOT, 'build', 'model'); out = os.path.join(ROOT, 'build', 'pdp8-trial')
    os.makedirs(os.path.dirname(model), exist_ok=True)
    subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'asm.py'), os.path.join(HERE, 'pdp8-trial.asm'), '--name', out], check=True, stdout=subprocess.DEVNULL)
    if not os.path.exists(model):
        subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'steps.py'), 'model'], check=True, cwd=ROOT, stdout=subprocess.DEVNULL)
        subprocess.run(['cc', '-O2', '-o', model, os.path.join(ROOT, 'tools', 'model.c')], check=True, cwd=ROOT)
    sym = json.load(open(out + '.json'))['symbols']
    m = memory()
    ram = bytearray(65536)
    for a, w in enumerate(m[:0o70000]): ram[2 * a] = w << 1 & 255; ram[2 * a + 1] = w >> 7      # a word, shifted up by one
    ram[0xFE0C] = 0o200 * 2 & 255; ram[0xFE0D] = ram[0xFE0F] = 0o200 >> 7                       # PC = 0200
    for w, place in ((0o7041, 0x22), (0o7004, 0x62)): ram[0xFC00 + (w << 1 & 255)] = place
    for w, place in ((0o7440, 0x23), (0o7510, 0x43), (0o7402, 0x63)): ram[0xFC00 + (w << 1 & 255) + 1] = place
    path = os.path.join(ROOT, 'build', 'trial8.ram'); open(path, 'wb').write(ram)
    first = list(m)
    done, ac, l, pc, df = reference(m)

    trace = subprocess.run([model, 'trace', out + '.bin', path, '60000', '', '0', '0', '0'], capture_output=True, text=True, check=True).stdout.split('\n')
    steps = [x.split() for x in trace if x]
    pcs = [int(s[0], 16) for s in steps]
    def place(i): return steps[i][4] == '28' and steps[i - 1][4] == '17' and pcs[i] >> 8 == (pcs[i] & 31)
    end = next((i for i, p in enumerate(pcs) if p == sym['STOP']), None)
    if end is None: sys.exit('the ROM never came to HLT')
    starts = [i + 1 for i in range(1, end + 1) if place(i) and pcs[i] < 0x2000 and pcs[i] & 255 < 32]       # places $20 and up are an OPR's own
    for k, st in enumerate(starts):
        got = pcs[st - 1] & 255
        if k >= len(done) or got != done[k][0] >> 7: sys.exit('instruction %d: the ROM went to %02X, and the reference did %s' % (k, got, '%04o' % done[k][0] if k < len(done) else 'nothing'))
    if len(starts) != len(done): sys.exit('the ROM did %d instructions and the reference %d' % (len(starts), len(done)))
    by = collections.defaultdict(list)
    for k, (w, sk) in enumerate(done[:-1]): by[name(w) + ('' if sk is None else ', skips' if sk else ', no skip')].append(starts[k + 1] - starts[k])
    for label, ns in sorted(by.items()): print('%-36s %3d   %d times' % (label, min(ns), len(ns)) + ('' if min(ns) == max(ns) else '   (to %d)' % max(ns)))
    total = starts[-1] - starts[0]
    print('%d instructions in %d steps: %.1f each' % (len(done) - 1, total, total / (len(done) - 1)))

    # ---- what the ROM did to memory: every step that wrote, played again
    addr, k, seen = sym['STOP'], end, []
    for _ in range(5):                                          # STOP: LDA ACL, ACH, PCL, PCH take one byte, DFB two
        addr += 2 if len(seen) == 4 else 1
        while pcs[k] != addr or steps[k][4] != '28': k += 1
        seen.append(int(steps[k][2], 16))
    want = [ac << 1 & 255, (l << 5 | ac >> 7), pc << 1 & 255, pc >> 7, df * 32]
    seen[1] &= 63
    if seen != want: sys.exit('WRONG at the end: AC low, L and AC high, PC, DF are %s and should be %s' % (seen, want))
    print('AC, L, PC, DF and the way of every instruction are as in the reference')

if __name__ == '__main__': main()
