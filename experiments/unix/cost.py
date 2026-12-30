#!/usr/bin/env python3
"""How many steps the whole mixture would take: every instruction word of a run (the counters' file
that mix.py reads), each given the steps that this machine would need for it.

    python3 cost.py counts/session-eis.txt.gz 4 5 7 9       those phases, added up: ls, ls -l, ed and cc

The numbers come from the pieces of pdp11-trial.asm, whose steps trial.py measures: the next
instruction, a table look-up for a register, a word read from memory, a word stored there. A form
that the trial has is given what was measured. Every other form is counted from the same pieces,
as the comments say: counted, not run. The table at the end says how much of the mixture
is of each kind."""
import sys, collections
import mix

NEXT = 13               # PC + 2, MAR there, the low byte, DISP
PLACE = 5               # STA IRL, and a jump from the place to the code: every handler but a branch's
PTR = 7                 # a register's cell, out of a table
FORM = 8                # finding out which form it is: two compares of the low byte, on average
WORD = 10               # MAR at the number after the instruction
PLANT = 5               # an address's high byte into SCR, so that A is free for the byte to store

# ---- a word FROM somewhere into TL and TH, by how it is addressed and on which register (measured: #n in
#      CMP, (R)+, -(R), X(R), (SP)+)
def source(spec, byte=False):
    m, r = spec >> 3, spec & 7
    one = 9 if byte else 0              # a byte is pointed at once, not twice: about 9 steps less
    if m == 0: return PTR + (4 if byte else 10)
    if r == 7:
        if m == 2: return (14 if byte else 25)                  # #n
        if m == 3: return 35 - one                              # @#a: the number is the address, by LMP
        if m == 6: return 62 - one                              # a: X + PC, 16 bits
        if m == 7: return 76 - one                              # @a
        return 40
    ptr = 0 if r == 6 else PTR                                  # SP is two registers of the machine
    base = {1: 24, 2: 33, 3: 42, 4: 29, 5: 40, 6: 52, 7: 68}[m]  # X(R): 63 as the trial has it, 52 with the short
    return ptr + base - one - (6 if r == 6 and m in (2, 4) else 0)   #   way for an X of 8 bits, which is not built

# ---- the word in TL and TH stored TO somewhere (measured: R, -(SP), (R)+, -(R))
def store(spec, byte=False):
    m, r = spec >> 3, spec & 7
    one = 12 if byte else 0
    if m == 0: return PTR + (14 if byte else 17)                # (MOVB to a register fills its high byte too)
    if r == 7:
        if m == 3: return 15 + PLANT + 24 - one
        if m == 6: return 62 - 20 + PLANT + 24 - one
        if m == 7: return 76 - 20 + PLANT + 24 - one
        return 60
    ptr = 0 if r == 6 else PTR
    base = {1: 41, 2: 48, 3: 62, 4: 46, 5: 60, 6: 72, 7: 88}[m]
    return ptr + base - one - (8 if r == 6 and m in (2, 4) else 0)

# ---- an operand that is read, worked on, and written back where it was: the address is found once
def modify(spec, byte=False):
    m = spec >> 3
    if m == 0: return PTR + (8 if byte else 14)
    return source(spec, byte) + PLANT + (11 if byte else 24)

CHECK = 4               # asking if an address is in the top 8K: once for each operand that a register points to

def steps(w):
    """(steps, kind): kind is 'measured' for a form that pdp11-trial.asm has"""
    name, s, d, k = mix.decode(w)
    byte = name.endswith('B') and name not in ('SWAB', 'SOB')
    io = 0
    for o in (s, d):
        if o is not None and (o >> 3) in (1, 2, 3, 4, 5, 6, 7) and (o & 7) < 6: io += CHECK
    if k == 'branch':
        if name == 'BR': return 23, 'measured'
        # of the conditional branches 4 in 10 are taken (from the run: jumps taken, less the others)
        cost = {'BNE': 0.4 * 32 + 0.6 * 25, 'BEQ': 0.4 * 32 + 0.6 * 19, 'BLOS': 0.4 * 32 + 0.6 * 24}.get(name)
        if cost: return cost, 'measured'
        v = 14 if name in ('BGE', 'BLT', 'BGT', 'BLE', 'BVC', 'BVS') else 0     # V has to be worked out of its note
        return 0.4 * 32 + 0.6 * 22 + v, 'counted'
    if k == 'double':
        op = name.rstrip('B') if byte else name
        if op == 'MOV':
            if name == 'MOV' and (s >> 3, d >> 3) in ((0, 0),): return 63 + io, 'measured'
            if name == 'MOV' and s >> 3 == 0 and d == 0o46: return 86 + io, 'measured'
            if name == 'MOV' and s == 0o26 and d >> 3 == 0: return 83 + io, 'measured'
            if name == 'MOV' and (s >> 3, d >> 3) in ((2, 2), (4, 0), (6, 0)) and s & 7 < 6 and d & 7 < 6:
                return {(2, 2): 128, (4, 0): 90, (6, 0): 124 - 11}[(s >> 3, d >> 3)] + io, 'measured'
            return NEXT + PLACE + FORM + source(s, byte) + store(d, byte) + 2 + io, 'counted'
        if op in ('CMP', 'BIT'):
            if name == 'CMP' and s == 0o27 and d >> 3 == 0: return 68 + 4, 'measured'       # + 4: V's note, which the trial leaves out
            return NEXT + PLACE + FORM + source(s, byte) + source(d, byte) + (8 if byte else 14) + io, 'counted'
        return NEXT + PLACE + FORM + source(s, byte) + modify(d, byte) + (6 if byte else 12) + io, 'counted'   # BIC BIS ADD SUB
    if k == 'single':
        if name == 'DEC' and d >> 3 == 0: return 49, 'measured'
        if name == 'CLRB' and d >> 3 == 2: return 52 + io, 'measured'
        if name == 'JMP': return NEXT + PLACE + FORM + source(d) - 20 + 6, 'counted'          # the address, not what is there
        if name in ('CLR', 'CLRB'): return NEXT + PLACE + FORM + store(d, byte) - (10 if not byte else 4) + io, 'counted'   # STI stores a 0 without A
        if name in ('TST', 'TSTB'): return NEXT + PLACE + FORM + source(d, byte) + 6 + io, 'counted'
        if name in ('MTPS', 'MFPS'): return NEXT + PLACE + FORM + source(d, True) + 30, 'counted'
        extra = 16 if name in ('ROR', 'ROL', 'ASR', 'ASL', 'RORB', 'ROLB', 'ASRB', 'ASLB', 'SWAB', 'NEG', 'NEGB', 'SXT') else 8
        return NEXT + PLACE + FORM + modify(d, byte) + extra + io, 'counted'
    if k == 'jsr':
        if w == 0o004767: return 101, 'measured'
        return NEXT + PLACE + FORM + source(d) - 20 + 55, 'counted'               # the address, a push, and PC or a register set
    if k == 'rts': return (52, 'measured') if w == 0o207 else (70, 'counted')
    if k == 'sob': return 50, 'counted'                           # as DEC R and a branch back
    if k == 'eis':                                              # loops of 16 rounds, as bench.asm's MUL and DIV have them
        return {'MUL': 450, 'DIV': 750, 'ASH': 140, 'ASHC': 220, 'XOR': 70}[name], 'counted'
    if k == 'trap': return 160, 'counted'                         # PS made of the flags, two pushes, two words fetched
    if k == 'misc': return (120 if name in ('RTI', 'RTT') else 40), 'counted'
    return 200, 'counted'

PS = 30                 # the flags made into PS, or taken out of it: when an instruction reads or writes 177776

if __name__ == '__main__':
    blocks = mix.load(sys.argv[1])
    phases = [mix.diff(blocks[i - 1], blocks[i]) if i else blocks[0] for i in range(len(blocks))]
    d = mix.add([phases[int(a)] for a in sys.argv[2:]])
    n = sum(d['hist'].values())
    total = collections.Counter(); count = collections.Counter(); by = collections.Counter(); cnt = collections.Counter()
    for w, c in d['hist'].items():
        st, kind = steps(w)
        total[kind] += st * c; count[kind] += c
        nm, s, dd, k = mix.decode(w)
        form = nm + ('' if s is None else ' ' + mix.spec(s)) + ('' if dd is None else (',' if s is not None else ' ') + mix.spec(dd))
        by[form] += st * c; cnt[form] += c
    all_steps = sum(total.values())
    ps = (d['ior'].get(0o177776, 0) + d['iow'].get(0o177776, 0)) * PS
    ints = d['tot']['ints'] * 160
    print('instructions %d' % n)
    for kind in ('measured', 'counted'):
        print('  %-9s %5.1f%% of the instructions, %5.1f steps each' % (kind, 100 * count[kind] / n, total[kind] / count[kind]))
    print('  the instructions themselves: %.1f steps each' % (all_steps / n))
    print('  PS read or written %d times, %d steps each time: + %.2f' % (ps // PS, PS, ps / n))
    print('  interrupts taken: %d, 160 steps each: + %.2f' % (d['tot']['ints'], ints / n))
    avg = (all_steps + ps + ints) / n
    print('  ALL: %.1f steps an instruction: %.0f instructions a second at 7.3728 MHz' % (avg, 7372800 / avg))
    print('\n  where the steps go, by form:')
    acc = 0
    for form, st in by.most_common(25):
        acc += st
        print('    %-20s %5.2f%% of instr  %6.1f steps  %5.1f%% of all steps (%5.1f%%)' % (
            form, 100 * cnt[form] / n, st / cnt[form], 100 * st / all_steps, 100 * acc / all_steps))
