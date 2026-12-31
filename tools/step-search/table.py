#!/usr/bin/env python3
"""Write table.h for search.c: gal/steps.txt as C has it, read with tools/steps.py's own reader.

    python3 tools/step-search/table.py > /tmp/search/table.h
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import steps

LINES = steps.LINES + ['PC_LD?']
t = steps.table()
names = list(t)
at = {n: i for i, n in enumerate(names)}


def then(s, way):
    """The number of the step after s, or -1. way 1 is where it goes if the byte on the bus is 0, for a step that has two ways."""
    return at[s.ways[way]] if way < len(s.ways) else -1


print('/* Made by table.py from gal/steps.txt. */')
print(f'#define NS {len(names)}')
print('static const char *NAME[NS] = {' + ', '.join(f'"{n}"' for n in names) + '};')
print('static const int LINE[NS] = {' + ', '.join(str(sum(1 << i for i, l in enumerate(LINES) if l in s.lines)) for s in t.values()) + '};')
print('static const int THEN[NS] = {' + ', '.join(str(then(s, 0)) for s in t.values()) + '};')
print('static const int THEN2[NS] = {' + ', '.join(str(then(s, 1)) for s in t.values()) + '};      /* if the byte on the bus is 0 */')
# F on the way to the next step. 0: either will do. 1: it is kept. 2: it is made 0
print('static const int FKIND[NS] = {' + ', '.join(str({'F+': 1, 'F=0': 2}.get(s.f, 0)) for s in t.values()) + '};')
print('static const int TODAY[NS] = {' + ', '.join(str(s.number) for s in t.values()) + '};')
print('static const int CELL[NS] = {' + ', '.join(str(int(n.startswith('cell_'))) for n in names) + '};')
print('static const int KNOCK[NS] = {' + ', '.join(str(int(n == steps.KNOCK)) for n in names) + '};      /* from here it may go to disp_irq in place of disp */')
print('enum {' + ', '.join(f'I_{n} = {at[n]}' for n in ('FETCH', 'RESET', 'WAKE', 'jump_short', 'disp', 'disp_irq', 'c_op', 'op_ram')) + '};')
codes = steps.by_code()
print('static const int CODE_STEP[256] = {' + ','.join(str(-1 if c is None else at[c[0].step]) for c in codes) + '};')
print('static const int CODE_F[256] = {' + ','.join(str(-1 if c is None or c[1] is None else c[1]) for c in codes) + '};')
