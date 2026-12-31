#!/usr/bin/env python3
"""Time Rugg and Feldman's seven BASIC benchmarks on basic.bin, and the card's two: BYTE's sieve and the Mandelbrot set.

    python3 tools/bench_basic.py

Each is typed in and run on the fast model. The steps a run takes are the steps of a session
that types the program and RUN, less those of one that only types the program.
"""
import os

import harness_basic
import places

MHZ = 7.3728
HEAD = ['10 K=0', '20 K=K+1']
TAIL = ['500 IF K<1000 THEN 20', '600 END', '700 RETURN']
PROGRAMS = [
    ('1', ['10 FOR K=1 TO 1000', '20 NEXT K']),
    ('2', HEAD + TAIL),
    ('3', HEAD + ['30 A=K/K*K+K-K'] + TAIL),
    ('4', HEAD + ['30 A=K/2*3+4-5'] + TAIL),
    ('5', HEAD + ['30 A=K/2*3+4-5', '40 GOSUB 700'] + TAIL),
    ('6', ['5 DIM M(5)'] + HEAD + ['30 A=K/2*3+4-5', '40 GOSUB 700', '50 FOR L=1 TO 5', '60 NEXT L'] + TAIL),
    ('7', ['5 DIM M(5)'] + HEAD + ['30 A=K/2*3+4-5', '40 GOSUB 700', '50 FOR L=1 TO 5', '55 M(L)=A', '60 NEXT L'] + TAIL),
]


def card(name):
    """One of the programs on the card, line by line."""
    return open(os.path.join(places.programs('basic'), name)).read().split('\n')[:-1]


def steps(lines, run):
    keys = ''.join(line + '\r' for line in lines) + ('RUN\r' if run else '')
    out = harness_basic.run(keys.encode(), maxsteps=3_000_000_000)
    if run and not (out.endswith(b'\r\nOK\r\n') and b'ERROR' not in out.split(b'RUN\r\n')[-1]):
        raise SystemExit(f'the run went wrong: {out[-60:]!r}')
    return harness_basic.last['steps']


if __name__ == '__main__':
    print(f'| Benchmark | Steps | Seconds at {MHZ:g} MHz |')
    print('|---|---|---|')
    for name, lines in PROGRAMS + [('`SIEVE.BAS`, ten turns', card('SIEVE.BAS')), ('`MANDEL.BAS`', card('MANDEL.BAS'))]:
        n = steps(lines, True) - steps(lines, False)
        print(f'| {name} | {n:,} | {n / MHZ / 1e6:.2f} |')
