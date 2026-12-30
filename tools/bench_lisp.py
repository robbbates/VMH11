#!/usr/bin/env python3
"""How fast is the Lisp ROM? The speed table of docs/lisp.md, in steps.

    python3 tools/bench_lisp.py                     # banks/languages/lisp/lisp.bin
    python3 tools/bench_lisp.py --rom NAME          # another build, NAME.bin
    python3 tools/bench_lisp.py --keep FILE         # and keep the numbers
    python3 tools/bench_lisp.py --against FILE      # and hold them against the numbers that were kept

Each row is a line typed at the prompt. It is run twice, once without that line and once with it, and the
row is the difference: the keys, their echo, reading, working out and printing, up to the next prompt.
The total is of the rows marked *. They are the programs. The others are too small, or are part of them.
What is printed is kept too, and has to be the same: a fast wrong answer is no good.
"""
import argparse
import json
import multiprocessing
import os

import harness_lisp
import places

SECOND = 7_372_800                  # steps
FIB = '(define (fib n) (if (< n 2) n (+ (fib (- n 1)) (fib (- n 2)))))\n'
LOOP = '(define (loop n) (if (= n 0) nil (loop (- n 1))))\n'
HOLD = '(define (hold n l) (if (= n 0) l (hold (- n 1) (cons n l))))\n(define held (hold %d nil))\n'
MAP = '(define (upto n) (if (= n 0) nil (cons n (upto (- n 1)))))\n(define l (upto 100))\n'


def program(name):
    return open(os.path.join(places.programs('lisp'), name + '.LSP')).read()


ROWS = [                            # what it is called, in the total?, what is typed first, and the line that is measured
    ('(+ 1 2)', '', '', '(+ 1 2)'),
    ('a loop, 1,000 times round', '*', LOOP, '(loop 1000)'),
    ('(fib 15)', '*', FIB, '(fib 15)'),
    ('HANOI: (moves 10)', '*', program('HANOI'), '(moves 10)'),
    ('HANOI: (hanoi 5)', '*', program('HANOI'), '(hanoi 5)'),
    ('QUEENS: (queens 6)', '', program('QUEENS'), '(queens 6)'),
    ('QUEENS: (queens 8)', '*', program('QUEENS'), '(queens 8)'),
    ('DERIV: 3xx + 5x', '*', program('DERIV'), "(deriv '(+ (* 3 (* x x)) (* 5 x)) 'x)"),
    ('EVAL: (fact 5), in the Lisp written in Lisp', '*', program('EVAL') + '(lisp)\n(define fact (lambda (n) (if (= n 0) 1 (* n (fact (- n 1))))))\n', '(fact 5)'),
    ('(fact 5) in the ROM', '', '(define (fact n) (if (= n 0) 1 (* n (fact (- n 1)))))\n', '(fact 5)'),
    ('mapcar, append, reverse and equal, on 100', '*', MAP, '(equal (reverse (append l l)) (mapcar (lambda (x) (* x x)) l))'),
    ('a loop, 1,000 times round, 7,500 cells held', '*', HOLD % 3750 + LOOP, '(loop 1000)'),
    ('pp of a long function', '*', program('QUEENS') + program('CHASE'), '(pp chase)'),
]


def steps(job):
    text, rom = job
    said = harness_lisp.run(text.replace('\n', '\r').encode(), rom=rom)
    if harness_lisp.last['ended'] != 'needkey':
        raise SystemExit(f'it ended with {harness_lisp.last["ended"]}: {text[-60:]!r}')
    return harness_lisp.last['steps'], said.decode('latin-1')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--rom', default='lisp')
    ap.add_argument('--keep')
    ap.add_argument('--against')
    args = ap.parse_args()
    harness_lisp.run(b'', rom=args.rom)                         # (builds the model)
    jobs = [('', args.rom)]
    for _, _, before, line in ROWS:
        jobs += [(before, args.rom), (before + line + '\n', args.rom)]
    with multiprocessing.Pool() as pool:
        got = pool.map(steps, jobs, chunksize=1)
    now = {'power-on, and the wait for a key': got[0][0]}
    for i, (name, _, _, _) in enumerate(ROWS):
        now[name] = got[2 * i + 2][0] - got[2 * i + 1][0]
    now['All of the *'] = sum(now[name] for name, counts, _, _ in ROWS if counts)
    old = json.load(open(args.against)) if args.against else {}
    stars = {name for name, counts, _, _ in ROWS if counts}
    for name, n in now.items():
        line = f'{"*" if name in stars else " "} {name:46}{n:>14,}{n / SECOND:>9.3f} s'
        if name in old:
            line += f'{old[name]:>14,}{100 * (n - old[name]) / old[name]:>+8.1f}%'
        print(line)
    said = {name: got[2 * i + 2][1] for i, (name, _, _, _) in enumerate(ROWS)}
    for name in said:
        if name in old.get('printed', {}) and said[name] != old['printed'][name]:
            print(f'{name}: IT PRINTS SOMETHING ELSE\n{said[name][-300:]!r}\nand not\n{old["printed"][name][-300:]!r}')
    now['printed'] = said
    if args.keep:
        json.dump(now, open(args.keep, 'w'), indent=1)


if __name__ == '__main__':
    main()
