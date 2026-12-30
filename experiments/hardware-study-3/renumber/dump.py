#!/usr/bin/env python3
"""Write table.h for search.c: gal/steps.txt as C has it, read with tools/steps.py's own reader.

    python3 dump.py > table.h
    python3 dump.py DIR > table.h      the table of a copy of the repository in DIR (next/make.py makes such copies)
"""
import os
import sys

sys.path.insert(0, os.path.join(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'), 'tools'))
import steps

LINES = steps.LINES + ['PC_LD?']
t = steps.table()
names = list(t)
at = {n: i for i, n in enumerate(names)}
then = lambda s: -1 if s.then == 'code' else -2 if s.then == 'block/FETCH' else at[s.then]
print('/* Made by dump.py from gal/steps.txt. */')
print(f'#define NS {len(names)}')
print(f'#define N_OLD {sum(not n.startswith(("nxt_", "lmpa_")) and n != "cell_nxt" for n in names)}      /* the steps that the machine has today come first */')
print('static const char *NAME[NS] = {' + ', '.join(f'"{n}"' for n in names) + '};')
print('static const int LINE[NS] = {' + ', '.join(str(sum(1 << i for i, l in enumerate(LINES) if l in s.lines)) for s in t.values()) + '};')
print('static const int THEN[NS] = {' + ', '.join(str(then(s)) for s in t.values()) + '};')
# what a step does to each bit of F on the way to the next step. 0: either will do. 1: it is kept. 2: it is made 0.
# (A step that makes a bit 1 does so with one product more, whatever the numbers are: F_SET counts those.)
kept = lambda s, i: 1 if s.f == 'F+' or s.f in ('F=JNC', 'F=JUMP') and i == 2 else 2 if s.f == 'F=0' else 0
for i in range(3):
    print(f'static const int FKIND{i}[NS] = {{' + ', '.join(str(kept(s, i)) for s in t.values()) + '};')
sets = [sum((s.f, i) in (('F=ADD', 2), ('F=JNC', 0), ('F=JUMP', 0), ('F=JUMP', 1)) for s in t.values()) for i in range(3)]
print('static const int F_SET[3] = {' + ', '.join(map(str, sets)) + '};')
print('static const int TODAY[NS] = {' + ', '.join(str(s.number) for s in t.values()) + '};')
print('static const int CELL[NS] = {' + ', '.join(str(int(n.startswith('cell_'))) for n in names) + '};')
print('enum {' + ', '.join(f'I_{n} = {at[n]}' for n in ('FETCH', 'RESET', 'WAKE', 'block', 'jump_short', 'jump_page', 'call_to_page', 'ret_page', 'disp_page', 'c_op', 'op_ram')) + '};')
codes = steps.by_code()
print('static const int CODE_STEP[256] = {' + ','.join(str(-1 if c is None else at[c[0].step]) for c in codes) + '};')
print('static const int CODE_F[256] = {' + ','.join(str(-1 if c is None or c[1] is None else c[1]) for c in codes) + '};')
