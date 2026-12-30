#!/usr/bin/env python3
"""Run a small PDP-11 program on the trial ROM in tools/model.c, hold every register against a
PDP-11 written here, and print how many steps each instruction took.

    python3 experiments/unix/trial.py          (from the repository's root)

It assembles pdp11-trial.asm into build/, builds the model if build/model is not there, and needs nothing else.
The steps of the DISP that brings an instruction in are counted with the instruction before it,
as docs/6809.md counts them."""
import os, subprocess, sys, json, collections

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
CELL = {0: 0x10, 1: 0x12, 2: 0x14, 3: 0x16, 4: 0x18, 5: 0x1A, 6: 0x0A, 7: 0x1E}   # where the ROM keeps R0 to R7

# ---- the program: every form that the trial ROM has, in a loop that goes round five times
START = 0o1040
PROGRAM = [                 # a label, or an instruction's word and what follows it
    'loop',
    (0o010102,),            # mov r1,r2
    (0o010546,),            # mov r5,-(sp)
    (0o012023,),            # mov (r0)+,(r3)+
    (0o014405,),            # mov -(r4),r5
    (0o016002, 4),          # mov 4(r0),r2
    (0o010345,),            # mov r3,-(r5)
    (0o012604,),            # mov (sp)+,r4
    (0o105023,),            # clrb (r3)+
    (0o105023,),            # clrb (r3)+       (so that r3 stays even)
    (0o004767, 'sub'),      # jsr pc,sub
    (0o022702, 0o1234),     # cmp $1234,r2
    (0o101401,),            # blos .+4
    (0o010203,),            # mov r2,r3        (skipped when blos goes)
    (0o005301,),            # dec r1
    (0o001001,),            # bne .+4
    (0o000000,),            # halt
    (0o001401,),            # beq .+4          (never taken: r1 is not 0 here)
    (0o000400,),            # br .+2
    (0o000400, 'loop'),     # br loop
    'sub',
    (0o010400,),            # mov r4,r0
    (0o000207,),            # rts pc
]

def words():
    """The program as words. A label after JSR's word becomes the distance to it, and after BR's the offset."""
    at, n = {}, 0
    for ins in PROGRAM:
        if isinstance(ins, str): at[ins] = n
        else: n += 1 if ins[0] == 0o400 and len(ins) == 2 else len(ins)
    out = []
    for ins in PROGRAM:
        if isinstance(ins, str): continue
        if len(ins) == 2 and isinstance(ins[1], str):
            if ins[0] == 0o400: out.append(0o400 | (at[ins[1]] - len(out) - 1) & 255)
            else: out += [ins[0], 2 * (at[ins[1]] - len(out) - 2)]
        else: out.extend(ins)
    return out

def name(w):
    if w >> 12 == 1:
        m = ['R', '(R)', '(R)+', '@(R)+', '-(R)', '@-(R)', 'X(R)', '@X(R)']
        def spec(s): return m[s >> 3].replace('R', 'SP') if s & 7 == 6 and s >> 3 else m[s >> 3]
        return 'MOV %s,%s' % (spec((w >> 6) & 0o77), spec(w & 0o77))
    if w >> 12 == 2: return 'CMP #n,R'
    if w >> 6 == 0o1050: return 'CLRB (R)+'
    if w >> 6 == 0o0053: return 'DEC R'
    if w >> 9 == 0o004: return 'JSR PC,a'
    if w == 0o207: return 'RTS PC'
    if w == 0: return 'HALT'
    b = {1: 'BR', 2: 'BNE', 3: 'BEQ', 0x83: 'BLOS'}[w >> 8]
    return b

def reference(mem, reg):
    """The same program on a PDP-11 written from DEC's handbook: only what PROGRAM uses.
    Returns the instructions that were done, each with whether its branch was taken."""
    done = []
    res, c = 1, 0                       # the last answer, and C
    def rd(a): return mem[a] | mem[a + 1] << 8
    def wr(a, v): mem[a] = v & 255; mem[a + 1] = v >> 8 & 255
    def src(spec, pc):                  # the value, and PC after any number that was taken
        m, r = spec >> 3, spec & 7
        if m == 0: return reg[r], pc
        if m == 2: a = reg[r]; reg[r] = (a + 2) & 0xFFFF; return rd(a), pc
        if m == 4: reg[r] = (reg[r] - 2) & 0xFFFF; return rd(reg[r]), pc
        if m == 6: x = rd(pc); return rd((reg[r] + x) & 0xFFFF), pc + 2
        raise ValueError(spec)
    pc = reg[7]
    while True:
        w = rd(pc); at = pc; pc += 2; taken = None
        if w == 0: done.append((w, None)); reg[7] = at; break
        if w >> 12 == 1:                # MOV
            v, pc = src((w >> 6) & 0o77, pc)
            m, r = (w >> 3) & 7, w & 7
            if m == 0: reg[r] = v
            elif m == 2: wr(reg[r], v); reg[r] = (reg[r] + 2) & 0xFFFF
            elif m == 4: reg[r] = (reg[r] - 2) & 0xFFFF; wr(reg[r], v)
            else: raise ValueError(w)
            res = v
        elif w >> 12 == 2:              # CMP #n,R: the number - the register
            n = rd(pc); pc += 2
            d = n - reg[w & 7]; c = 1 if d < 0 else 0; res = d & 0xFFFF
        elif w >> 6 == 0o1050:          # CLRB (R)+
            r = w & 7; mem[reg[r]] = 0; reg[r] = (reg[r] + 1) & 0xFFFF; res = 0; c = 0
        elif w >> 6 == 0o0053:          # DEC R
            r = w & 7; reg[r] = (reg[r] - 1) & 0xFFFF; res = reg[r]
        elif w >> 9 == 0o004:           # JSR PC,a
            x = rd(pc); pc += 2
            reg[6] = (reg[6] - 2) & 0xFFFF; wr(reg[6], pc); pc = (pc + x) & 0xFFFF
        elif w == 0o207:                # RTS PC
            pc = rd(reg[6]); reg[6] = (reg[6] + 2) & 0xFFFF
        else:                           # a branch
            off = w & 255
            if off > 127: off -= 256
            taken = {1: True, 2: res != 0, 3: res == 0, 0x83: bool(c) or res == 0}[w >> 8]
            if taken: pc = (pc + 2 * off) & 0xFFFF
        done.append((w, taken))
    return done, res, c

def main():
    asm = os.path.join(ROOT, 'tools', 'asm.py')
    model = os.path.join(ROOT, 'build', 'model')
    os.makedirs(os.path.dirname(model), exist_ok=True)
    out = os.path.join(ROOT, 'build', 'pdp11-trial')            # the .bin, .lst and .json go into build/, which git leaves alone
    subprocess.run([sys.executable, asm, os.path.join(HERE, 'pdp11-trial.asm'), '--name', out], check=True, stdout=subprocess.DEVNULL)
    if not os.path.exists(model):
        subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'steps.py'), 'model'], check=True, cwd=ROOT, stdout=subprocess.DEVNULL)
        subprocess.run(['cc', '-O2', '-o', model, os.path.join(ROOT, 'tools', 'model.c')], check=True, cwd=ROOT)
    sym = json.load(open(out + '.json'))['symbols']

    # ---- the RAM as a whole ROM would have made it at reset: the three tables, and the PDP-11's registers
    ram = bytearray(65536)
    for low in range(256):
        ram[0xFC00 + low] = CELL[low >> 6]              # TSRC0: the register 0 to 3 in bits 6 and 7
        ram[0xFB00 + low] = CELL[4 + (low >> 6)]        # TSRC1: 4 to 7
        ram[0xFA00 + low] = CELL[low & 7]               # TDST: the register in bits 0 to 2
    reg = [0o2000, 5, 0, 0o3000, 0o2010, 0o2020, 0o10100, START]
    for i in range(0, 0o100, 2):                        # some words for the program to move
        ram[0o2000 + i] = (i * 37 + 1) & 255; ram[0o2001 + i] = (i * 11 + 3) & 255
    for i, w in enumerate(words()):
        ram[START + 2 * i] = w & 255; ram[START + 2 * i + 1] = w >> 8
    mem = bytearray(ram)
    for r in range(6): ram[0xFE00 + CELL[r]] = reg[r] & 255; ram[0xFE00 + CELL[r] + 1] = reg[r] >> 8
    ram[0xFE0A] = reg[6] & 255; ram[0xFE0B] = reg[6] >> 8
    ram[0xFE0C] = reg[7] & 255; ram[0xFE0D] = reg[7] >> 8
    ram[0xFE00] = 1                                     # the last answer was not 0
    path = os.path.join(ROOT, 'build', 'trial.ram')
    open(path, 'wb').write(ram)

    done, res, c = reference(mem, reg)
    trace = subprocess.run([model, 'trace', out + '.bin', path, '40000', '', '0', '0', '0'],
                           capture_output=True, text=True, check=True).stdout.split('\n')
    steps = [l.split() for l in trace if l]
    # an instruction begins where a DISP has just jumped: the step before was DISP's second (17), the
    # machine is at a FETCH (28), and PC is at a place (its page is its low byte's last five bits).
    # A DISP JNC that did not jump, because PC's low byte came round, is at no place
    def place(i):
        pc = int(steps[i][0], 16)
        return steps[i][4] == '28' and steps[i - 1][4] == '17' and pc >> 8 == (pc & 31)
    starts = [i + 1 for i in range(1, len(steps)) if place(i)]
    stop = sym['STOP']
    end = next(i for i, s in enumerate(steps) if int(s[0], 16) == stop)
    starts = [s for s in starts if s <= end]
    for k, st in enumerate(starts):         # each instruction began at the place of its high byte
        place = int(steps[st - 1][0], 16) & 255
        if k >= len(done) or place != done[k][0] >> 8:
            sys.exit('instruction %d: the ROM went to the place %02X, and the PDP-11 in Python did %s'
                     % (k, place, '%06o' % done[k][0] if k < len(done) else 'nothing more'))
    if len(starts) != len(done):
        sys.exit('the ROM did %d instructions and the PDP-11 in Python %d' % (len(starts), len(done)))
    by = collections.defaultdict(list)
    for k, (w, taken) in enumerate(done[:-1]):
        n = starts[k + 1] - starts[k]
        label = name(w) + ('' if taken is None else (' taken' if taken else ' not taken'))
        if (w >> 8) in (1, 2, 3, 0x83) and taken: label += ', back' if w & 0x80 else ', forward'
        by[label].append(n)
    print('%-28s %5s   %s' % ('instruction', 'steps', 'times'))
    for label, ns in sorted(by.items(), key=lambda kv: kv[0]):
        span = str(ns[0]) if min(ns) == max(ns) else '%d to %d' % (min(ns), max(ns))
        print('%-28s %5s   %d' % (label, span, len(ns)))
    total = starts[-1] - starts[0]
    print('%d instructions in %d steps: %.1f each' % (len(done) - 1, total, total / (len(done) - 1)))

    # ---- the registers: STOP sends each through A
    want = []
    for r in range(6): want += [reg[r] & 255, reg[r] >> 8]
    want += [reg[6] & 255, reg[6] >> 8, reg[7] & 255, reg[7] >> 8, res & 255, res >> 8, 255 if c else 0]
    names = ['R%d %s' % (r, h) for r in range(6) for h in ('low', 'high')] + ['SP low', 'SP high', 'PC low', 'PC high', 'answer low', 'answer high', 'C']
    a_after = []
    pcs = [int(s[0], 16) for s in steps]
    k = end
    # the bytes after STOP: 12 LDA of two bytes, then 7 more. A is right when PC has passed each one
    addr = stop
    lens = [2] * 12 + [2] * 7
    for n in lens:
        addr += n
        while pcs[k] != addr or steps[k][4] != '28': k += 1
        a_after.append(int(steps[k][2], 16))
    bad = [(nm, w, g) for nm, w, g in zip(names, want, a_after) if w != g]
    if bad:
        for nm, w, g in bad: print('WRONG: %s is %02X and should be %02X' % (nm, g, w))
        sys.exit(1)
    print('every register, SP, PC, the last answer and C are as the PDP-11 in Python has them')

if __name__ == '__main__':
    main()
