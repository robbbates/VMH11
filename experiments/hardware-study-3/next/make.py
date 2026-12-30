#!/usr/bin/env python3
"""A trial of the first wish: "the way to the next instruction in one".

    python3 experiments/hardware-study-3/next/make.py DIR [VARIANT]     a copy of this repository in DIR, with the trial in it
    python3 experiments/hardware-study-3/next/make.py search [VARIANT]  try every free number for the new steps, and count products

Nothing in this repository is changed. The copy gets:

    gal/steps.txt        five steps more, and three instructions:  NXT r,#n   NXT i   LMPD
    tools/steps.py       a step may now CHANGE F on the way to the next step (today it can only keep it, or make it 0)
    gal/MARL.pld         the codes $60-$7F name a register too, as $80-$FF do
    tools/model.c, tools/test_gals.py, tools/asm.py      the same three instructions
    cpm.asm, apple1.asm, z80.asm, pascal.asm         their macros NEXT1 and NEXT written with them
    tools/cpm_bench.c, apple1_bench.c, pascal_bench.c    they know the step disp_low, and a p-code's start, by number
                         today. In the copy they take the steps' numbers from the table

VARIANT says how much of it:   lmpd   only LMPD: LMP and DISP as one. Two steps, no change to MARL, and F is never changed
                               one    and NXT r,#n
                               both   and NXT i (what is built if nothing is said)
                               lmp2   LMPD, and LMPA: LMP and LDA M+ as one, in all nine ROMs. Four steps, no change to MARL or F

What the instructions do, in today's words:

    LMPD JNC       LMP ; DISP JNC                        5 steps, where the two take 6
    NXT r,#n       LDA #n ; ADDS r ; LMP ; DISP JNC      8 steps, where the four take 11
    NXT i          INC i ; LMP ; DISP JNZ                7 steps, where the three take 9
    LMPA           LMP ; LDA M+                          4 steps, where the two take 5
"""
import glob
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..', '..'))

# Numbers for the new steps to start from. They do not fit SEQ: "search" shows that no choice among the 11 free numbers does.
# So every step gets a new number: numbers-VARIANT.txt, found by ../renumber/search (the README says how).
NUMBERS = {'nxt_rom': 30, 'cell_nxt': 33, 'nxt_wr': 34, 'nxt_marh': 35, 'nxt_marl': 49, 'lmpa_marh': 51, 'lmpa_marl': 53}

STEPS = '''
; the next instruction of an interpreter (experiments/hardware-study-3/next)
nxt_rom         {nxt_rom}   ROM    A_LD F=ADD             cell_nxt      ; NXT r,#n: the ROM byte to A, and F becomes 4: add
cell_nxt        {cell_nxt}   RAM    A_LD F+                nxt_wr        ; NXT: A + the register to A. NXT i: the register + 1 to A
nxt_wr          {nxt_wr}   A      WR MAR_CNT F=JUMP      nxt_marh      ; A to the register, MAR counts, and F becomes the jump's: JNZ after + 1, JNC after add
nxt_marh        {nxt_marh}   RAM    MARH_LD F+             nxt_marl      ; the cell after the register to MAR high
nxt_marl        {nxt_marl}   A      MARL_LD F+             disp_page     ; A to MAR low. Then DISP's two steps
lmpa_marh       {lmpa_marh}   RAM    MARH_LD F+             lmpa_marl     ; LMPA: the RAM byte to MAR high
lmpa_marl       {lmpa_marl}   A      MARL_LD F+             op_ram+       ; A to MAR low. Then the step of LDA M+
'''
CODES = {
    'lmpd': '$55         nxt_marh      f    LMPD JNC           1   5\n'
            '$56         nxt_marh      3    LMPD JNZ           1   5\n'
            '$57         nxt_marh      0    LMPD               1   5\n',
    'both': '$68-$6F     cell_nxt      0    NXT i              1   7\n',
    'one':  '$70-$7F     nxt_rom       0    NXT r,#n           2   8\n',
    'lmpa': '$5C         lmpa_marh     0    LMPA               1   4\n',
}
PARTS = {'lmpd': ['lmpd'], 'one': ['lmpd', 'one'], 'both': ['lmpd', 'one', 'both'], 'lmp2': ['lmpd', 'lmpa']}
STEPS_OF = {'lmpd': ['nxt_marh', 'nxt_marl'], 'one': ['nxt_rom', 'cell_nxt', 'nxt_wr', 'nxt_marh', 'nxt_marl']}
STEPS_OF['both'] = STEPS_OF['one']
STEPS_OF['lmp2'] = STEPS_OF['lmpd'] + ['lmpa_marh', 'lmpa_marl']
NO_NXT = ('lmpd', 'lmp2')                       # the variants with no NXT: MARL stays as it is, and no step changes F


def change(text, old, new, count=1):
    assert text.count(old) == count, (old, text.count(old))
    return text.replace(old, new)


def edit(folder, name, *pairs):
    path = os.path.join(folder, name)
    text = open(path).read()
    for old, new in pairs:
        text = change(text, old, new)
    open(path, 'w').write(text)


def table(text, variant, numbers):
    """gal/steps.txt with the trial's steps and codes."""
    lines = [l for l in STEPS.format(**numbers).split('\n') if not l or l[0] == ';' or l.split()[0] in STEPS_OF[variant]]
    if variant != 'both':                       # with one form only, the jump is always JNC
        lines = [l.replace("F=JUMP", "F=JNC ").replace("the jump's: JNZ after + 1, JNC after add", '5: JNC') for l in lines]
    text = change(text, '\nCODES\n', '\n'.join(lines) + '\nCODES\n')
    return text.rstrip('\n') + '\n' + ''.join(CODES[p] for p in PARTS[variant])


def renumber(text, path):
    """gal/steps.txt with the numbers of a file: a step's name and its new number on each line."""
    numbers = dict(l.split() for l in open(path) if l.strip())
    head, rest = text.split('\nSTEPS\n')
    steps, codes = rest.split('\nCODES\n')
    lines = []
    for line in steps.split('\n'):
        m = re.match(r'(\S+)( +)(\d+)( .*)', line)
        if m and m.group(1) in numbers:
            new = numbers.pop(m.group(1))
            line = m.group(1) + ' ' * (len(m.group(2)) + len(m.group(3)) - len(new)) + new + m.group(4)
        lines.append(line)
    assert not numbers, numbers
    return head + '\nSTEPS\n' + '\n'.join(lines) + '\nCODES\n' + codes


def steps_py(folder):
    """A step may change F. The words, in gal/steps.txt:
         F=ADD    F2 becomes 1. (F was 0: so F is 4, add)
         F=JNC    F0 becomes 1, and F2 stays. (F was 4: so F is 5, the jump JNC)
         F=JUMP   F0 becomes 1, F2 stays, and F1 becomes 1 if F2 is 0. (4 becomes 5, JNC. 0 becomes 3, JNZ)
       Each is one product on one pin of SEQ: the step's whole number, and for the last one also /F2."""
    edit(folder, 'tools/steps.py',
         ("""    want = [None] * 64
    for n, s in at.items():
        want[n] = 0 if s is fetch or s.f == 'F=0' else 1 if s.f == 'F+' else None
    hold = shortest(S, want)
    for i in range(3):
""", """    for i in range(3):
        want = [None] * 64
        for n, s in at.items():                     # keep this bit of F?
            want[n] = 0 if s is fetch or s.f == 'F=0' else 1 if s.f == 'F+' or s.f in ('F=JNC', 'F=JUMP') and i == 2 else None
        hold = shortest(S, want)
"""),
         ("""        out.append((f'F{i}.R', terms))
""", """        for n, s in at.items():                     # make this bit of F 1?
            if (s.f, i) in (('F=ADD', 2), ('F=JNC', 0), ('F=JUMP', 0)):
                terms.append((whole(s), f'{s.name}: F{i} becomes 1'))
            if (s.f, i) == ('F=JUMP', 1):
                terms.append((whole(s) + ['/F2'], f'{s.name}: F1 becomes 1 after + 1, for JNZ, and not after add'))
        out.append((f'F{i}.R', terms))
"""),
         ("""'F_ZERO', 'UNTIL_0', 'SHORT', 'COUNTS', 'LOWER_8K']""", """'F_ZERO', 'UNTIL_0', 'SHORT', 'COUNTS', 'LOWER_8K', 'F_ADD', 'F_JNC', 'F_JUMP']"""),
         ("""['LOWER_8K'] * (s.name == 'disp_page')""", """['LOWER_8K'] * (s.name == 'disp_page') + [s.f.replace('=', '_')] * (s.f in ('F=ADD', 'F=JNC', 'F=JUMP'))"""))
    text = open(os.path.join(folder, 'tools/steps.py')).read()      # (s.f may be None)
    text = change(text, "[s.f.replace('=', '_')] * (s.f in ('F=ADD', 'F=JNC', 'F=JUMP'))", "[(s.f or '').replace('=', '_')] * (s.f in ('F=ADD', 'F=JNC', 'F=JUMP'))")
    open(os.path.join(folder, 'tools/steps.py'), 'w').write(text)


def marl(folder):
    """The codes $60-$7F name a register too. Today the test is D7. Now it is D7, or D6 and D5.
       ($60-$64 are instructions of today that name a cell. MAR goes to a register at their FETCH as well,
       and that does no harm: each of them sets MAR itself in its next step.)"""
    path = os.path.join(folder, 'gal/MARL.pld')
    text = open(path).read()
    for i in range(8):
        hold = re.search(rf'\n        \+ MARL_LD \* MAR_CNT \* /D7 \* A{i} .*', text)[0]
        both = hold.replace('/D7 *', '/D7 * /D6 *').replace('so hold', 'so hold. (No register: D7 is 0, and D6 and D5 are not both 1)') + hold.replace('/D7 *', '/D7 * /D5 *').split(';')[0].rstrip()
        text = change(text, hold, both)
        if i < 4:
            number = re.search(rf'\n        \+ MARL_LD \* D7 \* D{i} .*', text)[0]
            text = change(text, number, number + f"\n        + MARL_LD * MAR_CNT * D6 * D5 * D{i}  ; FETCH: the same for the codes $60-$7F")
    text = change(text, '        + MARL_LD * MAR_CNT * D7                                      ; FETCH, and a register: the high half becomes $FE',
                  '        + MARL_LD * MAR_CNT * D7                                      ; FETCH, and a register: the high half becomes $FE\n'
                  '        + MARL_LD * MAR_CNT * D6 * D5                                 ; the same for the codes $60-$7F')
    text = change(text, '        + MARL_LD * MAR_CNT * /D7 * A4 * A5 * A6 * A7                  ; the same, at a FETCH',
                  '        + MARL_LD * MAR_CNT * /D7 * /D6 * A4 * A5 * A6 * A7            ; the same, at a FETCH\n'
                  '        + MARL_LD * MAR_CNT * /D7 * /D5 * A4 * A5 * A6 * A7')
    open(path, 'w').write(text)


def model_c(folder, variant):
    """tools/model.c: a step that changes F, and the register's number in the codes $60-$7F."""
    edit(folder, 'tools/model.c',
         ('    if (lines & IS_F_ZERO) f = 0;\n',
          '    if (lines & IS_F_ZERO) f = 0;\n'
          '    if (lines & IS_F_ADD) f |= 4;                                       /* NXT r,#n: load becomes add */\n'
          '    if (lines & IS_F_JNC) f |= 1;                                       /* add becomes the jump JNC */\n'
          '    if (lines & IS_F_JUMP) f |= f & 4 ? 1 : 3;                          /* the same, and after + 1 it becomes JNZ */\n'))
    if variant not in NO_NXT:
        edit(folder, 'tools/model.c',
             ('        if (code & 0x80) mar = 0xFE00 | (code & 15);', '        if (code & 0x80 || (code & 0x60) == 0x60) mar = 0xFE00 | (code & 15);'),
             ('        if (rom[pc] & 0x80) moved = 0;', '        if (rom[pc] & 0x80 || (rom[pc] & 0x60) == 0x60) moved = 0;'))


def test_gals(folder, variant):
    """tools/test_gals.py holds the fuses against a plain model of each instruction: the new ones go into that model."""
    edit(folder, 'tools/test_gals.py',
         ("""    if code >= 0x80:                                # a register: MAR is on it, and the rest is an M+ instruction
        mar = 0xFE00 | code & 15
""", ("""    if code & 0x60 == 0x60:                         # the codes $60-$7F name a register too
        mar = 0xFE00 | code & 15
""" if variant not in NO_NXT else '') + """    if code >= 0x80:                                # a register: MAR is on it, and the rest is an M+ instruction
        mar = 0xFE00 | code & 15
"""),
         ("""    elif kind == 'LMP':
""", """    elif kind in ('NXT', 'LMPD'):                   # (experiments/hardware-study-3/next)
        if what == 'NXT r,#n':                      # the register + n to A and to the register. Then LMPD JNC
            a = imm()
            a = alu(4, ram[mar])
            store(a)
            jump = not cy
        elif what == 'NXT i':                       # the register + 1 to A and to the register. Then LMPD JNZ
            a = ram[mar] + 1 & 255
            store(a)
            jump = a != 0
        mar = ram[mar] << 8 | a                     # LMP
        byte = take()                               # DISP
        pc = (byte & 31) << 8 | byte if jump else pc
    elif kind == 'LMPA':                            # LMP, and then LDA M+
        mar = ram[mar] << 8 | a
        a = take()
    elif kind == 'LMP':
"""))


def asm_py(folder):
    """tools/asm.py: NXT cell   NXT cell,#n   LMPD   LMPD JNC   LMPD JNZ. Where the assembler follows a program, they go where DISP goes."""
    edit(folder, 'tools/asm.py',
         ("""        if op in ('INM', 'LMP'):
            return [code_of(op)]
""", """        if op in ('INM', 'LMP'):
            return [code_of(op)]
        if op == 'LMPA':                                    # LMP and LDA M+ as one
            return [code_of('LMPA')]
        if op == 'LMPD':                                    # LMP and DISP as one
            return [CODES[f'LMPD {operand}'.strip()].first]
        if op == 'NXT':                                     # NXT cell: the register + 1.  NXT cell,#n: the register + n
            name, _, number = [part.strip() for part in operand.partition(',')]
            code = register('NXT cell,#n' if number else 'NXT cell', self.cell(name, final))
            if code is None:
                if final:
                    raise SystemExit(f'NXT {operand}: there is no such instruction for this cell')
                code = 0
            return [code, self.byte(number[1:], final, op)] if number else [code]
"""),
         ("if op in ('STI', 'INM', 'DISP', 'LMP') or operand == 'M+'", "if op in ('STI', 'INM', 'DISP', 'LMP', 'LMPD', 'LMPA') or operand == 'M+'"),
         ("to = [] if op == 'RET' or op == 'JMP' or op == 'DISP' and not operand else [i + 1]", "to = [] if op == 'RET' or op == 'JMP' or op in ('DISP', 'LMPD') and not operand else [i + 1]"),
         ("            elif op == 'DISP':\n                to +=", "            elif op in ('DISP', 'LMPD', 'NXT'):\n                to +="),
         ("words[0] == 'DISP' and not operand or", "words[0] in ('DISP', 'LMPD') and not operand or"))


ROMS = {'banks/computers/cpm-8080/cpm.asm': 'PCL', 'banks/computers/cpm-z80/z80.asm': 'PCL', 'banks/computers/apple1/apple1.asm': 'PCL', 'banks/languages/pascal/pascal.asm': 'IPL'}


def benches(folder):
    """The speed tools' C benches. Two of them know the second step of a DISP by its number, 17, and the Pascal one knows the
       start of a p-code by a DISP's code at FETCH. All three now take the two steps of a DISP by name from build/steps.h,
       so that new step numbers, and the new instructions that end in those two steps, are seen the same way."""
    edit(folder, 'tools/steps.py',
         ('enum {{ FETCH = {steps_["FETCH"].number} }};',
          'enum {{ FETCH = {steps_["FETCH"].number}, DISP_PAGE = {steps_["disp_page"].number}, DISP_LOW = {steps_["disp_low"].number} }};'))
    edit(folder, 'tools/cpm_bench.c',
         ('enum { DISP_LOW = 17 };                 /* the step disp_low, by its number in gal/steps.txt */\n', ''))
    edit(folder, 'tools/apple1_bench.c', ('if (s == 17 && jump_taken()) {', 'if (s == DISP_LOW && jump_taken()) {'))
    edit(folder, 'tools/pascal_bench.c',
         ('            if (op >= 0x40 && op < 0x48 && (f = op & 7, jump_taken())) {        /* a p-code is about to begin */\n',
          '            (void)op;\n        }\n'
          '        if (s == DISP_PAGE && jump_taken()) {{       /* a p-code is about to begin: the first step of a DISP that will go */\n'),
         ('                else if (alone && ram[mar] == 214) started = 0;\n            }\n            if (!paste) {\n',
          '                else if (alone && ram[mar] == 214) started = 0;\n            }}\n        if (s == FETCH) {\n            if (!paste) {\n'))


def roms(folder, variant):
    """The four interpreters' way to the next instruction, written with the new instructions. In each it is two macros:
           NEXT1    INC PCL ; LMP ; DISP JNZ ; JMP NEXTC              becomes  NXT PCL ; JMP NEXTC
           NEXT n   LDA #n ; ADDS PCL ; LMP ; DISP JNC ; JMP NEXTC    becomes  NXT PCL,#n ; JMP NEXTC
       The Apple 1's PCL is register 0, and NXT with no number is for registers 8 to 15: it says NXT PCL,#1.
       With lmpd, only the two in the middle become one: LMPD JNZ, LMPD JNC.
       And wherever else LMP stands just before DISP, DISP JNC or DISP JNZ, in all four, the two become LMPD."""
    if variant == 'lmp2':                           # LMP with LDA M+ on the next line, in every ROM: LMPA. LMP may have a label, LDA M+ none
        for path in sorted(glob.glob(os.path.join(folder, 'banks/*/*/*.asm'))):
            text, count = re.subn(r'\n((?:\.?\w+:)?[ \t]+)LMP([ \t]*;[^\n]*)?\n[ \t]+LDA[ \t]+M\+(?=[ \t]*(;[^\n]*)?\n)', lambda m: f'\n{m[1]}LMPA', open(path).read())
            open(path, 'w').write(text)
            print(f'{os.path.relpath(path, folder)}: LMP with LDA M+ after it at {count} places')
    for name, pcl in ROMS.items():
        path = os.path.join(folder, name)
        text = open(path).read()
        one = re.search(rf'( +)INC {pcl}\n +LMP\n +DISP JNZ.*\n', text)
        more = re.search(rf'( +)LDA #\\1\n +ADDS {pcl}.*\n +LMP.*\n +DISP JNC.*\n', text)
        assert one and more, name
        pad = one[1]
        if variant in NO_NXT:
            text = change(text, one[0], f'{pad}INC {pcl}\n{pad}LMPD JNZ\n')
            text = change(text, more[0], f'{pad}LDA #\\1\n{pad}ADDS {pcl}\n{pad}LMPD JNC\n')
        else:
            first = f'NXT {pcl}' if variant == 'both' and name != 'banks/computers/apple1/apple1.asm' else f'NXT {pcl},#1'
            text = change(text, one[0], f'{pad}{first}\n')
            text = change(text, more[0], f'{pad}NXT {pcl},#\\1\n')
        text, count = re.subn(r'\n( +)LMP( *;.*)?\n +DISP( JN[CZ])?( *;.*)?\n', lambda m: f'\n{m[1]}LMPD{m[3] or ""}\n', text)
        open(path, 'w').write(text)
        print(f'{name}: the two macros, and LMP with DISP after it at {count} places more')


def copy(folder):
    if os.path.exists(folder):
        raise SystemExit(f'{folder} is there already')
    os.makedirs(folder)
    subprocess.run(f'git -C "{ROOT}" archive HEAD | tar -x -C "{folder}"', shell=True, check=True)


def room(folder):
    """The products of SEQ and CTL as the copy's tools/steps.py makes them: {pin's name: (products, room)}."""
    code = ("import sys, json; sys.path.insert(0, 'tools'); import steps, gal\n"
            "t = steps.table(); steps.check()\n"
            "print(json.dumps({'SEQ': [(n, len(x)) for n, x in steps.seq(t)], 'CTL': [(n, len(x)) for n, x in steps.ctl(t)]}))")
    return subprocess.run([sys.executable, '-c', code], cwd=folder, capture_output=True, text=True)


SEQ_ROOM = {'F0.R': 8, 'F1.R': 10, 'S5.R': 12, 'S4.R': 14, 'S3.R': 16, 'S2.R': 16, 'S1.R': 14, 'S0.R': 12, 'F2.R': 10, 'P5.R': 8}     # pins 14 to 23
CTL_ROOM = {'WR': 8, 'RD': 10, 'MARH_LD': 12, 'MARL_LD': 14, 'MAR_CNT': 16, 'A_LD': 16, 'A_OE': 14, 'ROM_OE': 10, 'PC_LD': 8}


def try_one(job):
    """One choice of numbers: how many products too many, how many in all, and each pin's."""
    folder, variant, numbers, base = job
    sys.path.insert(0, os.path.join(folder, 'tools'))
    import steps
    path = os.path.join(folder, f'table-{os.getpid()}.txt')
    open(path, 'w').write(table(base, variant, numbers))
    steps.TABLE = path
    t = steps.table()
    seq = {n: len(x) for n, x in steps.seq(t)}
    over = sum(max(0, seq[n] - SEQ_ROOM[n]) for n in seq)
    flicker = ''
    if not over:
        ctl = {n: len(x) for n, x in steps.ctl(t)}
        over += sum(max(0, ctl[n] - CTL_ROOM[n]) for n in ctl)
        try:
            steps.check()
        except AssertionError as e:
            flicker = str(e) or 'a rule of the table'
    return over, sum(seq.values()), flicker, numbers, seq


def search(variant):
    """Every way to give the new steps numbers that no step has. The steps of today keep theirs."""
    import itertools
    import multiprocessing
    import tempfile
    folder = os.path.join(tempfile.mkdtemp(), 'copy')
    copy(folder)
    steps_py(folder)
    base = open(os.path.join(folder, 'gal/steps.txt')).read()
    sys.path.insert(0, os.path.join(folder, 'tools'))
    import steps
    free = sorted(set(range(64)) - {s.number for s in steps.table().values()})
    names = STEPS_OF[variant]
    jobs = []
    for chosen in itertools.permutations(free, len(names)):
        numbers = dict(NUMBERS, **dict(zip(names, chosen)))
        if variant not in NO_NXT and (numbers['nxt_rom'] & 1 or not numbers['cell_nxt'] & 1):      # the rule for S0: see gal/steps.txt
            continue
        jobs.append((folder, variant, numbers, base))
    print(f'{variant}: the free numbers are {free}. {len(jobs)} ways to give them out', flush=True)
    with multiprocessing.Pool() as pool:
        found = sorted(pool.imap_unordered(try_one, jobs, 50), key=lambda f: (f[0], bool(f[2]), f[1], sorted(f[3].items())))
    fits = [f for f in found if not f[0] and not f[2]]
    print(f'{len(fits)} of them fit both chips and break no rule of the table')
    for over, total, flicker, numbers, seq in found[:5]:
        print(f'  {over} too many, SEQ {total} products in all{", but " + flicker if flicker else ""}: {" ".join(f"{n}={numbers[n]}" for n in names)}')
        print('     ' + '  '.join(f'{n[:-2]} {seq[n]}/{SEQ_ROOM[n]}' for n in ('S0.R', 'S1.R', 'S2.R', 'S3.R', 'S4.R', 'S5.R', 'F0.R', 'F1.R', 'F2.R', 'P5.R')))


if __name__ == '__main__' and sys.argv[1:2] == ['search']:
    search((sys.argv[2:] + ['both'])[0])
elif __name__ == '__main__' and len(sys.argv) > 1:
    folder, variant = os.path.abspath(sys.argv[1]), (sys.argv[2:] + ['both'])[0]
    copy(folder)
    steps_py(folder)
    path = os.path.join(folder, 'gal/steps.txt')
    text = table(open(path).read(), variant, NUMBERS)
    numbers = os.path.join(HERE, f'numbers-{variant}.txt')
    if '--old-numbers' not in sys.argv:
        text = renumber(text, numbers)
    open(path, 'w').write(text)
    model_c(folder, variant)
    test_gals(folder, variant)
    asm_py(folder)
    benches(folder)
    if variant not in NO_NXT:
        marl(folder)
    roms(folder, variant)
    print(room(folder).stdout)
