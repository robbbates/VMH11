#!/usr/bin/env python3
"""Watch the Prolog ROM at work, one DISP at a time.

    python3 tools/prolog_trace.py 'X = f(1).'                       the last question that is typed, up to its answer
    python3 tools/prolog_trace.py -f FILE.PL 'grandparent(anna, W).'  first the file's clauses are typed in
    python3 tools/prolog_trace.py --core 'X = f(1).'                the core's routines too, each time that one begins

It runs on tools/model.c. Each line has the steps since Enter, where the row is that is being followed, the instruction, and what it names. Then:
S, the argument or the word that the head is looking at, or that is being built; whether it compares or builds; and where the heap, the stack and the
newest choice point are. docs/prolog.md says what they are for.
"""
import argparse
import os
import re
import subprocess
import tempfile

import harness_prolog
import places

FOLDER = os.path.dirname(places.rom('prolog.asm'))
SHOW = ['S', 'MODE', 'H', 'SP', 'B']


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('question', nargs='+')
    p.add_argument('-f', '--file', help='clauses that are typed in first')
    p.add_argument('--core', action='store_true')
    p.add_argument('--all', action='store_true', help='on to the next prompt, and not only up to the answer')
    args = p.parse_args()
    keys = ''
    if args.file:
        keys = '[user].\n' + re.sub(r'(?m)^\s*(%.*)?\n', '', open(args.file).read()) + '\nend_of_file.\n'
    keys = (keys + ''.join(q + '\n' for q in args.question)).replace('\n', '\r').encode('latin-1')

    symbols = harness_prolog.SYMBOLS if hasattr(harness_prolog, 'SYMBOLS') else __import__('json').load(open(places.rom('prolog.json')))['symbols']
    source = ''.join(open(os.path.join(FOLDER, f)).read() for f in sorted(os.listdir(FOLDER)) if f.endswith('.asm') and f != 'prolog-library.asm')
    # the byte that DISP jumps by -> the place's name. (A place is 32 bytes after the one before it, in the lower 8K: see DISP in the cheat sheet)
    place = {symbols[n] >> 8 | symbols[n] & 0xE0: n for n in re.findall(r'(?m)^([CIPO]_\w+):', source) if n in symbols}
    routine = {symbols[n]: n for n in re.findall(r'(?m)^(\w+)\s*= HERE', open(os.path.join(FOLDER, 'prolog-core.asm')).read()) if n in symbols and n != 'PG'}

    cells = [symbols[n] + i for n in SHOW for i in ((0,) if n == 'MODE' else (0, 1))]
    with tempfile.TemporaryDirectory() as d:
        os.environ.update(MODEL_TRACE=d + '/t', MODEL_NEXT='disp', MODEL_SHOW=','.join(map(str, cells)))
        screen = harness_prolog.run(keys).decode('latin-1').replace('\r', '')
        lines = [[int(x) for x in line.split()] for line in open(d + '/t')]
        ram = open(d + '/t.ram', 'rb').read()

    def name(word):                                 # an atom, a functor or a small number
        if 0x40 <= word >> 8 < 0x80:
            return str((word & 0x1FFF) - (word & 0x2000))
        at = word & ~1
        text = ram[at + 2] | ram[at + 3] << 8
        return ram[text + 1:text + 1 + ram[text]].decode('latin-1') + (f'/{ram[at + 4]}' if word & 1 else '')

    # the last question begins where the core has read its line: at the last READ2 that $do follows
    do = max(i for i, line in enumerate(lines) if place.get(line[1]) == 'I_EXEC' and name(line[2] | line[3] << 8) == '$do/2')
    enter = max(i for i in range(do) if routine.get(lines[i][0]) == 'READ')
    start = lines[enter][-1]
    names = ['$do/2']
    for line in lines[enter if args.core else do:]:
        mar, op, b1, b2, b3, _, *rest, steps = line
        op = place.get(op, f'${op:02X}')
        if symbols['CORE'] <= mar < symbols['HEAP']:
            if args.core and mar in routine:
                print(f'{steps - start:7}              {routine[mar]}')
            continue
        what = ''
        if op in ('I_CONST', 'I_STRUCT', 'I_EXEC'):
            what = name(b1 | b2 << 8)
        elif op == 'I_CALL':
            what = f'{name(b2 | b3 << 8)}   keeps {b1}'
        elif op in ('I_FIRST', 'I_AGAIN'):
            what = f'slot {b1}'
        if what.startswith('$line') and not args.all:
            break
        words = dict(zip(SHOW, [rest[0] | rest[1] << 8, rest[2]] + [rest[i] | rest[i + 1] << 8 for i in (3, 5, 7)]))
        s = words['S']
        s = f'argument {(s & 255) // 2 + 1}' if s >> 8 == symbols['ARGS'] >> 8 else f'{s:04X}'
        print(f'{steps - start:7}  {mar:04X}  {op:10} {what:24} {"builds" if words["MODE"] else "compares":9} {s:11} heap {words["H"]:04X}  stack {words["SP"]:04X}  choice {words["B"]:04X}')
    print(f'\n{lines[-1][-1] - start:,} steps from Enter to where it waits for a key again. On the screen:\n')
    print(screen[screen.rindex('?- ' + args.question[-1][:20]) if '?- ' + args.question[-1][:20] in screen else -300:])


if __name__ == '__main__':
    main()
