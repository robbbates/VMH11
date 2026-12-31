#!/usr/bin/env python3
"""Make gal/CTL.pld and gal/SEQ.pld out of gal/steps.txt, the table of the machine's steps.

    python3 tools/steps.py            write the two files, with a comment on every term
    python3 tools/steps.py check      only look: is the table sound, and are the two files what it gives?
    python3 tools/steps.py model      write build/steps.h: the same table in C, for tools/model.c

gal/steps.txt says what each step turns on and which step comes after it. The work here is to
write that as short sums of products: a GAL's pin has room for 8 to 16 products, no more. Numbers
that no step has, and codes that no instruction has, may give anything, and that makes the
products shorter.

table() and codes() are for other tools: they give the table as Python has it.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TABLE = os.path.join(HERE, '..', 'gal', 'steps.txt')
S = [f'S{i}' for i in range(6)]
D = [f'D{i}' for i in range(8)]


class Step:
    def __init__(self, name, number, talks, lines, then, words):
        self.name, self.number, self.then, self.words = name, number, then, words
        self.ways = [] if then == 'code' else then.split('/')       # "a/b": a is next, or b if the byte on the bus is 0
        self.lines = {{'ROM': 'ROM_OE', 'RAM': 'RD', 'A': 'A_OE'}.get(talks, '-')} | {w for w in lines if w[0] != 'F'}
        self.lines.discard('-')
        self.f = next((w for w in lines if w[0] == 'F'), None)      # F+ : keep it. F=0 : make it 0


class Code:
    def __init__(self, first, last, step, f, written, bytes_, steps):
        self.first, self.last, self.step, self.f, self.written = first, last, step, f, written
        self.bytes, self.steps = bytes_, steps


def table():
    """{name: Step}, in the order of the file."""
    steps = {}
    for line in open(TABLE).read().split('\nSTEPS\n')[1].split('\nCODES\n')[0].split('\n'):
        body, _, words = line.partition(';')
        if body.strip():
            w = body.split()
            then = 'code' if '(the code)' in body else w[-1]
            lines = w[3:-2] if then == 'code' else w[3:-1]
            steps[w[0]] = Step(w[0], int(w[1]), w[2], lines, then, words.strip())
    return steps


def codes():
    """A list of Code, in the order of the file."""
    out = []
    for line in open(TABLE).read().split('\nCODES\n')[1].split('\n'):
        m = re.match(r'\$(\w\w)(?:-\$(\w\w))?\s+(\S+)\s+([f\d-])\s+(.*?)\s{2,}(\S+)\s+(\S+)\s*$', line.partition(' ;')[0])
        if m:
            a, b, step, f, written, n, s = m.groups()
            out.append(Code(int(a, 16), int(b or a, 16), step, f, written, n, s))
    return out


def by_code():
    """256 entries: None for a code that is not used, or (Code, F or None where F does not matter)."""
    all_ = [None] * 256
    for c in codes():
        for i in range(c.first, c.last + 1):
            assert all_[i] is None, f'${i:02X} is there twice'
            all_[i] = c, {'f': i & 7, '-': None}.get(c.f, int(c.f) if c.f.isdigit() else None)
    return all_


# ---- sums of products

def shortest(names, want):
    """want[i] is 1, 0 or None (either will do), for each value i of the names, the first of them
    being bit 0. Gives products as (mask, value): true where i & mask == value.
    Every largest product that covers no 0 is found, and then few of them that cover every 1."""
    n = len(names)
    good = {}
    for care in sorted(range(1 << n), key=lambda m: -bin(m).count('1')):      # from single values up to wide products
        value = care
        while True:
            free = ~care & (1 << n) - 1
            if not free:
                good[care, value] = want[value] != 0
            else:
                b = free & -free
                good[care, value] = good[care | b, value] and good[care | b, value | b]
            if not value:
                break
            value = value - 1 & care
    prime = [(c, v) for (c, v), g in good.items() if g and not any(c >> b & 1 and good[c & ~(1 << b), v & ~(1 << b)] for b in range(n))]
    ones = {i for i, w in enumerate(want) if w == 1}
    cover = {p: {i for i in ones if i & p[0] == p[1]} for p in prime}
    chosen = []
    for i in sorted(ones):                                      # a 1 that only one product reaches
        reach = [p for p in prime if i in cover[p]]
        if len(reach) == 1 and reach[0] not in chosen:
            chosen.append(reach[0])
    left = ones - set().union(*[cover[p] for p in chosen])
    while left:                                                 # and then the one that reaches the most
        best = max(prime, key=lambda p: (len(cover[p] & left), -bin(p[0]).count('1'), -p[0], -p[1]))
        chosen.append(best)
        left -= cover[best]
    for p in list(chosen):                                      # one of the early ones may not be needed any more
        rest = [q for q in chosen if q != p]
        if set().union(*[cover[q] for q in rest]) >= ones:
            chosen = rest
    return chosen


def literals(names, product):
    mask, value = product
    return [('' if value >> i & 1 else '/') + n for i, n in enumerate(names) if mask >> i & 1]


def equation(name, terms):
    """terms: (literals, comment)."""
    width = max([len(' * '.join(t)) for t, _ in terms] + [20])
    lines = []
    for i, (t, comment) in enumerate(terms):
        lines.append(f'{name if not i else "":8}{"=" if not i else "+"} {" * ".join(t):{width}}  ; {comment}')
    return '\n'.join(lines) + '\n'


def few(names, most=5):
    names = list(dict.fromkeys(names))
    return ', '.join(names[:most]) + (f' and {len(names) - most} more' if len(names) > most else '')


# ---- the two chips

LINES = ['ROM_OE', 'RD', 'A_OE', 'A_LD', 'PC_LD', 'MARL_LD', 'MARH_LD', 'MAR_CNT', 'WR']


def ctl(steps):
    at = {s.number: s for s in steps.values()}
    out = []
    for line in LINES:
        names = S + (['T'] if line == 'PC_LD' else [])
        want = [None] * (1 << len(names))
        for number, s in at.items():
            quiet = s.name in ('RESET', 'WAKE')
            for t in range(len(want) // 64):
                on = line in s.lines or (line == 'PC_LD' and 'PC_LD?' in s.lines and t)
                want[number | t << 6] = (0 if line in ('ROM_OE', 'WR', 'RD', 'A_OE') else 1 if line == 'PC_LD' else None) if quiet else int(on)
        terms = []
        for p in shortest(names, want):
            who = [s.name for n, s in at.items() if any(n | t << 6 == (n | t << 6) & ~p[0] | p[1] and want[n | t << 6] for t in range(len(want) // 64))]
            terms.append((literals(names, p) + (['/CLK', '/RST'] if line == 'WR' else []), few(who)))
        out.append((line, terms))
    return out


KNOCK = 'lmpd_marl'         # the step that looks at /IRQ and INTR as it goes on to disp


def seq(steps):
    at = {s.number: s for s in steps.values()}
    fetch, knock = steps['FETCH'], steps[KNOCK]
    all_codes = by_code()
    whole = lambda s: literals(S, (63, s.number))
    out = []
    for b in range(6):
        want = [None] * 64
        for n, s in at.items():
            to = [steps[w].number >> b & 1 for w in s.ways]
            if s is knock:                          # one of two steps, too: see below
                to.append(steps['disp_irq'].number >> b & 1)
            want[n] = int(all(to)) if to else 0     # (a bit that is on in one of two ways only has products of its own, below)
        terms = [(literals(S, p), 'after ' + few([s.name for n, s in at.items() if n & p[0] == p[1] and want[n]])) for p in shortest(S, want)]
        want = [None if c is None else steps[c[0].step].number >> b & 1 for c in all_codes]
        for p in shortest(D, want):
            terms.append((whole(fetch) + literals(D, p), 'code: ' + few([c[0].written for i, c in enumerate(all_codes) if c and i & p[0] == p[1]])))
        for s in steps.values():                    # a step that goes one of two ways, by the byte on the bus
            if len(s.ways) == 2:
                on, if_0 = [steps[w].number >> b & 1 for w in s.ways]
                if if_0 and not on:                 # one product finds out that all eight are 0
                    terms.append((whole(s) + [f'/D{i}' for i in range(7, -1, -1)], f'{s.name}: the byte was 0, so {s.ways[1]} is next'))
                if on and not if_0:                 # and it takes eight to find out that one of them is not
                    terms += [(whole(s) + [f'D{i}'], f'{s.name}: the byte was not 0, so {s.ways[0]} is next') for i in range(7, -1, -1)]
        go, irq = steps['disp'].number, steps['disp_irq'].number
        if (go ^ irq) >> b & 1:                     # the one bit in which the two differ (check() sees to it that it is one)
            if irq >> b & 1:
                terms += [(whole(knock) + ['F0', line], f'disp_irq: F0 is on, and {line} asks. So do not go') for line in ('IRQ', 'INTR')]
            else:
                terms.append((whole(knock) + ['/F0'], 'disp: F0 is off, so it goes whoever asks'))
                terms.append((whole(knock) + ['/IRQ', '/INTR'], 'disp: nobody asks'))
        out.append((f'S{b}.R', terms))
    want = [None] * 64
    for n, s in at.items():
        want[n] = 0 if s is fetch or s.f == 'F=0' else 1 if s.f == 'F+' else None
    hold = shortest(S, want)
    for i in range(3):
        w = [None if c is None or c[1] is None else c[1] >> i & 1 for c in all_codes]
        terms = [(whole(fetch) + literals(D, p), 'code: ' + few([c[0].written for k, c in enumerate(all_codes) if c and c[1] is not None and k & p[0] == p[1]])) for p in shortest(D, w)]
        terms += [(literals(S, p) + [f'F{i}'], 'hold: a later step needs it' if len(hold) < 2 else 'hold, after ' + few([s.name for n, s in at.items() if n & p[0] == p[1] and want[n]])) for p in hold]
        out.append((f'F{i}.R', terms))
    out.append(('P5.R', [(['D5'], 'whatever is on the bus: the sixth bit of a page')]))
    return out


CTL_HEAD = """GAL22V10
CTL

CLK      S0       S1       S2       S3       S4       S5       /RST     NC       NC       T        GND
NC       /WR      /RD      MARH_LD  MARL_LD  MAR_CNT  A_LD     /A_OE    CLKD     /ROM_OE  PC_LD    VCC

; Made by tools/steps.py from gal/steps.txt. Change that table, not this file.
;
; Control: the number of the step in, the control lines out. No registers. Beside each product are
; the steps it is for. gal/steps.txt says what each of them does.
;
; T is ALUH's answer to "does the condition hold?", for a jump.
;
; This chip also passes the clock on. The oscillator comes in at CLK, and the other seven
; GALs take their clock from CLKD. So their clock is late by this chip's delay, and so is
; /WR, which is made from the clock here. A write therefore ends just as the registers
; change, never after: the address and the data cannot move while /WR is still on.
;
; While reset is held, nobody writes. Reset clears SEQ's six bits at once, but not to the nanosecond. In between, S0-S5
; can spell a step that writes. /RST gets here before SEQ's outputs move, so /WR stays off.

"""
# Which pin of SEQ has which bit. The pins have room for 12, 14, 16, 16, 14 and 12 products, 16 to 21, and the bits that need the most of them
# sit in the middle. gal.py stops if one has too many. (docs/wiring.md has the same pins)
SEQ_PINS = ['S5', 'S3', 'S4', 'S1', 'S2', 'S0']                       # pin 16 to pin 21
SEQ_HEAD = f"""GAL22V10
SEQ

CLKD     INTR     /RST     D7       D6       D5       D4       D3       D2       D1       D0       GND
/IRQ     F0       F1       {'       '.join(SEQ_PINS)}       F2       P5       VCC

; Made by tools/steps.py from gal/steps.txt. Change that table, not this file.
;
; The sequencer: which step is next? S0-S5 are the number of the step that the machine is in.
; Each line below says when a bit of the NEXT number is 1. It has four kinds of product:
;   after ...            this step alone says what comes next
;   code: ...            this step is FETCH, and the instruction is on the bus. Its first step is next
;   the byte was 0       this step can go two ways, and the byte on the bus says which: one product with all eight
;                        lines of the bus in it is on only for a 0. The block of bytes ends so, and NXA and NXD find out so that they
;                        went over the end of a page
;   /IRQ, INTR           the step before a DISP, in an LMPD
;
; INTR is the UART's interrupt line, and /IRQ the expansion header's. An LMPD JNZ or LMPD JNC (F0 is on) looks at both in its second step.
; If one of them asks, the step that follows is disp_irq and not disp, and PC stays. Nobody asks today:
; every ROM leaves the UART's interrupts off, and a resistor holds /IRQ high. It is there for a timer on a card.
; They come here and not to CTL, for they change at any moment. A register looks once, at the clock's edge. The two steps that can
; follow differ in one bit, so whatever it caught is one of the two.
;
; F0-F2 are the function for the ALU, or the condition of a jump. They are taken at a FETCH too.
; They are mostly the last three bits of the code. For a register's instruction they are what
; gal/steps.txt says.
;
; P5 is not of the sequencer's. It is the sixth bit of a jump's page, remembered for one step for PCH, which
; has no pin to take D5 in by.

"""


def files():
    steps = table()
    c = CTL_HEAD + '\n'.join(equation(n, t) for n, t in ctl(steps)) + '\nCLKD    = CLK                   ; the clock for every other GAL\n'
    c += '\nDESCRIPTION\n   1  CLK      from the oscillator\n   2  S0       S0-S5: the step, from SEQ\n   8  /RST     from the reset chip: no write while it is low\n  11  T        from ALUH: the condition holds\n  21  CLKD     the clock for the other seven GALs\n'
    s = SEQ_HEAD + '\n'.join(equation(n, t) for n, t in seq(steps))
    s += '\n; Reset clears all ten: that is step 0, RESET, where the ROM is silent and PC is cleared. /RST may end at any moment, even\n'
    s += '; just as the clock rises. The step after it, WAKE, differs in one bit only. So this chip is\n; in one or in the other, whatever it caught of that edge, and the ROM first talks at the FETCH that follows.\n\nAR = RST\n'
    s += f'\nDESCRIPTION\n   1  CLKD     the clock, from CTL\n   2  INTR     from the UART: high when it asks\n   3  /RST     from the reset chip\n   4  D7       D7-D0: the bus, for the instruction, and for the 0 that ends a block\n  13  /IRQ     from the expansion header: low when a card asks\n  14  F0       F0-F2 to the ALU, and to nobody else\n  16  {SEQ_PINS[0]}       S0-S5 to CTL. S0 and S1 go on: see docs/wiring.md\n  23  P5       to PCH\n'
    return {'CTL': c, 'SEQ': s}


def check():
    """The rules in the head of gal/steps.txt, and that bytes and steps are what the steps come to."""
    steps = table()
    bit = lambda n, b: steps[n].number >> b & 1
    assert len({s.number for s in steps.values()}) == len(steps), 'two steps have one number'
    assert steps['RESET'].number == 0 and bin(steps['WAKE'].number).count('1') == 1
    low = ['jump_low', 'jump_short', 'disp', 'call_to_low', 'ret_low']
    assert {n for n, s in steps.items() if s.lines & {'PC_LD', 'PC_LD?'}} == set(low)
    assert all(bit(n, OWN_PAGE) == (n in ('jump_short', 'disp')) for n in low)
    for n, s in steps.items():
        if 'A_LD' in s.lines:
            assert bit(n, OPS) == n.startswith('cell_'), n
        assert not {'MARL_LD', 'MAR_CNT'} <= s.lines or n == 'FETCH', n
        assert len(s.lines & {'ROM_OE', 'RD', 'A_OE'}) == (n not in ('RESET', 'WAKE')), n
    assert bin(steps['disp'].number ^ steps['disp_irq'].number).count('1') == 1, 'disp_irq has to be one bit from disp'
    assert steps[KNOCK].then == 'disp' and steps['disp_irq'].lines == {'RD'}
    for c in codes():
        if c.step == 'block':
            continue
        for way in (0, -1):                         # where a step can go two ways, both have to be as long
            path, s = [steps['FETCH']], steps[c.step]
            while s.name != 'FETCH':
                path.append(s)
                s = steps[s.ways[way]]
            rom = sum('ROM_OE' in p.lines for p in path)
            assert (rom, len(path)) == (int(c.bytes), int(c.steps)), (c.written, rom, len(path))
    assert not flickers(), f'/RD could flicker: {", ".join(flickers())}'


def flickers():
    """Changes of step in which /RD could go low for a moment though it should not.

    The six bits of the number do not all arrive at once. While they change, CTL sees some mixture of the
    old number and the new one, and answers to that. The other lines may do as they like then: they are
    only looked at when the clock rises. But the UART hands over a character, and forgets it, each time
    /RD goes low and high again. So of all the mixtures between two steps:

      both without /RD      none may turn it on
      from off to on        once on, it stays on
      from on to off        once off, it stays off

    The last two are asked only where MAR can be on the UART: a cell read by its name, before and after."""
    steps_ = table()
    n = {name: s.number for name, s in steps_.items()}
    products = [(sum(1 << S.index(x.strip('/')) for x in t), sum(1 << S.index(x) for x in t if x[0] != '/')) for t, _ in dict(ctl(steps_))['RD']]
    on = [any(x & care == value for care, value in products) for x in range(64)]
    ways = {(n[a], n[w]) for a, s in steps_.items() for w in s.ways if a not in ('RESET', 'WAKE')} | {(n['FETCH'], n[c.step]) for c in codes()} | {(n[KNOCK], n['disp_irq'])}

    def between(a, b):
        """a, and every mixture on the way to b."""
        differ, some = a ^ b, a ^ b
        while some:
            yield a ^ some
            some = some - 1 & differ
        yield a
    bad = [(a, b) for a, b in ways if not on[a] and not on[b] and any(on[m] for m in between(a, b))]
    for a, b in ((n['c_op'], n['op_ram']), (n['op_ram'], n['FETCH'])):
        if any(on[m] == on[b] and on[after] != on[b] for m in between(a, b) for after in between(m, b)):
            bad.append((a, b))
    names = {number: name for name, number in n.items()}
    return [f'{names[a]} to {names[b]}' for a, b in sorted(bad)]


# Two bits of the number that other chips look at. S1 is on in a jump with only one byte, and S0 where a cell is worked on
OWN_PAGE, OPS = 1, 0


def header():
    """The table as C, for tools/model.c: a line for each step, and each code's first step and its F."""
    steps_ = table()
    c = '/* Made by tools/steps.py from gal/steps.txt, for tools/model.c. */\n'
    c += 'enum { ' + ', '.join(f'IS_{n} = {1 << i}' for i, n in enumerate(LINES + ['PC_LD_IF', 'F_ZERO', 'SHORT', 'DISP', 'COUNTS'])) + ' };\n'
    c += '/* (disp is for the test benches: an interpreter goes to its next instruction in it, by DISP, LMPD or NXD) */\n'
    c += 'enum { ' + ', '.join(f'{n.upper()} = {steps_[n].number}' for n in ('FETCH', 'disp')) + ' };\n'
    first = {x.written: x.first for x in codes()}
    c += '/* (and two codes that model.c has to know when it watches a program) */\n'
    c += f'enum {{ CODE_STI = {first["STI #n"]}, CODE_BLOCK = {first["block"]} }};\n'
    c += '/* DO(number, lines, the step after it, the step after it if the byte on the bus is 0). SHORT and COUNTS are the two bits of the number that\n'
    c += '   have a second job. DISP is SHORT with RAM talking */\n#define ALL_STEPS'
    for s in steps_.values():
        if s.then == 'code' or s.name in ('RESET', 'WAKE', 'disp_irq'):       # (nobody pulls /IRQ in the model, so it never gets to disp_irq)
            continue
        lines = ['PC_LD_IF' if l == 'PC_LD?' else l for l in s.lines] + ['F_ZERO'] * (s.f == 'F=0')
        lines += ['SHORT'] * (s.name == 'jump_short') + ['DISP'] * (s.name == 'disp') + ['COUNTS'] * s.name.startswith('cell_')
        c += f' \\\n    DO({s.number}, {" | ".join("IS_" + l for l in sorted(lines)) or 0}, {steps_[s.ways[0]].number}, {steps_[s.ways[-1]].number})   /* {s.name} */'
    c += '\n/* each code: its first step (-1: no instruction has it), and F (0 where it does not matter) */\n'
    all_ = by_code()
    c += 'static const signed char code_step[256] = {' + ','.join(str(-1 if x is None else steps_[x[0].step].number) for x in all_) + '};\n'
    c += 'static const unsigned char code_f[256] = {' + ','.join(str(0 if x is None or x[1] is None else x[1]) for x in all_) + '};\n'
    return c


def write_header():
    """build/steps.h, beside the tools/ that this file is in. It is written only if it would change."""
    path = os.path.join(HERE, '..', 'build', 'steps.h')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if not os.path.exists(path) or open(path).read() != header():
        open(path, 'w').write(header())
    return path


if __name__ == '__main__' and sys.argv[1:] == ['model']:
    check()
    write_header()
elif __name__ == '__main__':
    check()
    for name, text in files().items():
        path = os.path.join(HERE, '..', 'gal', name + '.pld')
        if sys.argv[1:] == ['check']:
            assert open(path).read() == text, f'gal/{name}.pld is not what gal/steps.txt gives'
        else:
            open(path, 'w').write(text)
        print(f'{name}: {sum(t.count(chr(10) + "        +") for t in [text]) + sum(" = " in l and l[0] not in "; " for l in text.split(chr(10)))} products')
