#!/usr/bin/env python3
"""What a run of MINI-UNIX is made of: read the counters' file and say how often each
instruction and each way of addressing came, phase by phase.

    python3 mix.py counts/session-eis.txt.gz             every phase, in short
    python3 mix.py counts/session-eis.txt.gz 4 5 7 9     those phases added up, in full: ls, ls -l, ed and cc

A phase is what ran between two stops of the simulator. In the two files kept here: 0 SIMH before the
boot block, 1 the boot block, 2 to "login:", 3 logging in, 4 ls, 5 ls -l /bin, 6 a file made, 7 ed,
8 hello.c typed, 9 cc, 10 a.out, 11 date, 12 sync, 13 cat to the terminal, 14 cat to a file, 15 sleep 10.
(session-1105's has one block more at the start: add 1.) The file is made by SIMH with simh-counters.py's
counters in it; a name that ends in .gz is read as gzip."""
import sys, collections, gzip

def load(path):
    blocks, cur = [], None
    for line in (gzip.open(path, 'rt') if path.endswith('.gz') else open(path)):
        f = line.split()
        if f[0] == '@':
            cur = {'tot': {f[i]: int(f[i+1]) for i in range(2, len(f), 2)}, 'hist': {}, 'trap': {}, 'page': {},
                   'ior': {}, 'iow': {}, 'ioir': {}}
            blocks.append(cur)
        elif f[0] == 'T': cur['trap'][int(f[1])] = int(f[2])
        elif f[0] == 'P': cur['page'][int(f[1])] = int(f[2])
        elif f[0] == 'D': cur['ior'][int(f[1], 8)] = int(f[2]); cur['iow'][int(f[1], 8)] = int(f[3])
        elif f[0] == 'I': cur['ioir'][int(f[1], 8)] = int(f[2])
        else: cur['hist'][int(f[0], 8)] = int(f[1])
    return blocks

def diff(a, b):                 # what happened between block a and block b
    d = {'tot': {k: b['tot'][k] - a['tot'].get(k, 0) for k in b['tot']}}
    for part in ('hist', 'trap', 'page', 'ior', 'iow', 'ioir'):
        d[part] = {k: v - a[part].get(k, 0) for k, v in b[part].items() if v - a[part].get(k, 0)}
    return d

def add(ds):
    out = {k: collections.Counter() for k in ('tot', 'hist', 'trap', 'page', 'ior', 'iow', 'ioir')}
    for d in ds:
        for part in out: out[part].update(d[part])
    return out

DOUBLE = {1: 'MOV', 2: 'CMP', 3: 'BIT', 4: 'BIC', 5: 'BIS', 6: 'ADD', 0o11: 'MOVB', 0o12: 'CMPB',
          0o13: 'BITB', 0o14: 'BICB', 0o15: 'BISB', 0o16: 'SUB'}
SINGLE = {0o050: 'CLR', 0o051: 'COM', 0o052: 'INC', 0o053: 'DEC', 0o054: 'NEG', 0o055: 'ADC', 0o056: 'SBC',
          0o057: 'TST', 0o060: 'ROR', 0o061: 'ROL', 0o062: 'ASR', 0o063: 'ASL', 0o001: 'JMP', 0o003: 'SWAB',
          0o067: 'SXT', 0o064: 'MARK', 0o065: 'MFPI', 0o066: 'MTPI'}
SINGLEB = {0o1050: 'CLRB', 0o1051: 'COMB', 0o1052: 'INCB', 0o1053: 'DECB', 0o1054: 'NEGB', 0o1055: 'ADCB',
           0o1056: 'SBCB', 0o1057: 'TSTB', 0o1060: 'RORB', 0o1061: 'ROLB', 0o1062: 'ASRB', 0o1063: 'ASLB',
           0o1064: 'MTPS', 0o1067: 'MFPS'}
BRANCH = {0o0004: 'BR', 0o0010: 'BNE', 0o0014: 'BEQ', 0o0020: 'BGE', 0o0024: 'BLT', 0o0030: 'BGT', 0o0034: 'BLE',
          0o1000: 'BPL', 0o1004: 'BMI', 0o1010: 'BHI', 0o1014: 'BLOS', 0o1020: 'BVC', 0o1024: 'BVS',
          0o1030: 'BCC', 0o1034: 'BCS'}
EIS = {0o070: 'MUL', 0o071: 'DIV', 0o072: 'ASH', 0o073: 'ASHC', 0o074: 'XOR'}
MODE = ['R', '(R)', '(R)+', '@(R)+', '-(R)', '@-(R)', 'X(R)', '@X(R)']
def spec(s):                    # the 6 bits of an operand, as a word
    m, r = s >> 3, s & 7
    if r == 7: return {2: '#n', 3: '@#a', 6: 'a', 7: '@a'}.get(m, MODE[m].replace('R', 'PC'))
    if r == 6: return MODE[m].replace('R', 'SP')
    return MODE[m]

def decode(w):
    """(name, source or None, destination or None, class)"""
    top = w >> 12
    if top in DOUBLE: return DOUBLE[top], (w >> 6) & 0o77, w & 0o77, 'double'
    if (w >> 6) in SINGLE: return SINGLE[w >> 6], None, w & 0o77, 'single'
    if (w >> 6) in SINGLEB: return SINGLEB[w >> 6], None, w & 0o77, 'single'
    if (w >> 6) & ~3 in BRANCH and (w & 0o074000) == 0 and (w >> 8): return BRANCH[(w >> 6) & ~3], None, None, 'branch'
    if (w >> 9) == 0o004: return 'JSR', None, w & 0o77, 'jsr'
    if (w >> 3) == 0o00020: return 'RTS', None, None, 'rts'
    if (w >> 9) in EIS: return EIS[w >> 9], None, w & 0o77, 'eis'
    if (w >> 9) == 0o077: return 'SOB', None, None, 'sob'
    if (w >> 8) == 0o210: return 'EMT', None, None, 'trap'
    if (w >> 8) == 0o211: return 'TRAP', None, None, 'trap'
    if w < 8: return ['HALT', 'WAIT', 'RTI', 'BPT', 'IOT', 'RESET', 'RTT', '?7'][w], None, None, 'misc'
    if 0o240 <= w <= 0o277: return 'CCC/SCC', None, None, 'misc'
    if (w >> 12) == 0o17: return 'FP', None, None, 'fp'
    return 'other %06o' % w, None, None, 'other'

def report(d, full):
    n = sum(d['hist'].values())
    t = d['tot']
    print('  instructions %d   disk: %d transfers, %d blocks read, %d written   interrupts %d   WAITs %d' % (
        n, t['xfers'], t['rdwords'] // 256, t['wrwords'] // 256, t['ints'], t['waits']))
    sys_n = sum(v for k, v in d['page'].items() if k < 0x60)
    print('  in the system (PC below 060000): %.0f%%   PC over a page by running on: 1 in %.0f   jumps taken: %.1f%%, backwards %.1f%%' % (
        100 * sys_n / n, n / max(1, t['seqcross']), 100 * t['jumps'] / n, 100 * t['backjumps'] / n))
    print('  traps:', dict(d['trap']))
    if not full: return
    by_name, by_form, src, dst, klass, words = [collections.Counter() for _ in range(6)]
    memops = 0
    for w, c in d['hist'].items():
        name, s, dd, k = decode(w)
        by_name[name] += c; klass[k] += c
        form = name + ('' if s is None else ' ' + spec(s)) + ('' if dd is None else (',' if s is not None else ' ') + spec(dd))
        by_form[form] += c
        extra = 0
        for o in (s, dd):
            if o is None: continue
            if (o >> 3) >= 6 or o in (0o27, 0o37): extra += 1
            if (o >> 3) != 0 and o != 0o27: memops += c
        if s is not None: src[spec(s)] += c
        if dd is not None: dst[spec(dd)] += c
        words[1 + extra] += c
    def show(title, ctr, k):
        print('\n  ' + title)
        acc = 0
        for name, c in ctr.most_common(k):
            acc += c
            print('    %-22s %6.2f%%   (%5.1f%% so far)' % (name, 100 * c / n, 100 * acc / n))
    show('by class', klass, 12)
    show('by name', by_name, 30)
    show('by name and addressing', by_form, 45)
    show('the source of a two-operand instruction', src, 20)
    show('the destination, of one or two operands', dst, 20)
    names = {0o177776: 'PS', 0o177560: 'console: has a key come', 0o177562: 'console: the key', 0o177564: 'console: may one be sent',
             0o177566: 'console: send', 0o177546: 'clock', 0o177570: 'switches', 0o177400: 'disk: drive status', 0o177402: 'disk: error',
             0o177404: 'disk: command', 0o177406: 'disk: word count', 0o177410: 'disk: memory address', 0o177412: 'disk: disk address'}
    print('\n  device registers and PS: read, written')
    for a in sorted(set(d['ior']) | set(d['iow'])):
        print('    %06o %-26s %8d %8d' % (a, names.get(a, ''), d['ior'].get(a, 0), d['iow'].get(a, 0)))
    io = collections.Counter()
    for w, c in d['ioir'].items():
        name, s_, dd, k = decode(w)
        io[name + ('' if s_ is None else ' ' + spec(s_)) + ('' if dd is None else (',' if s_ is not None else ' ') + spec(dd))] += c
    print('  by the instructions (an instruction that reads and writes one counts twice):')
    for name, c in io.most_common(14): print('    %-22s %8d' % (name, c))
    print('\n  words in an instruction: ' + ', '.join('%d: %.1f%%' % (k, 100 * v / n) for k, v in sorted(words.items())))
    print('  operands in memory, for each instruction: %.2f' % (memops / n))

if __name__ == '__main__':
    blocks = load(sys.argv[1])
    phases = [diff(blocks[i - 1], blocks[i]) if i else blocks[0] for i in range(len(blocks))]
    if len(sys.argv) > 2:
        which = [int(a) for a in sys.argv[2:]]
        print('phases', which)
        report(add([phases[i] for i in which]), True)
    else:
        for i, p in enumerate(phases):
            print('phase %d' % i); report(p, False)
