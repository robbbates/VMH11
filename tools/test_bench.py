#!/usr/bin/env python3
"""The benchmarks in the machine's own instructions, bench.asm: do they do the work, and how long does each take?

    python3 tools/test_bench.py [--clone B8SCRIPT]

The sieve has to find 1899 primes. The Mandelbrot set has to be the picture that MANDEL.B8S draws, to the
character, and the digits those of pi: with a clone of B8Script both are held against its own reference.
Rugg and Feldman's print what came out at the end: K is 1000, K/K*K+K-K is 1000, and K/2*3+4-5 is 1499.
A time is the steps from the key to DONE, at 7.3728 MHz, with the terminal at 115,200 baud never in the way.
"""
import json
import os
import subprocess
import sys

import harness_vmh11
import places

ROOT, MHZ = harness_vmh11.ROOT, 7.3728
PI = ('3.1415926535 8979323846 2643383279 5028841971 6939937510 5820974944 5923078164 0628620899 8628034825 342117067')
NAMES = dict(S='BYTE\'s sieve, 10 times', M='Mandelbrot, 78 x 22', P='pi, 100 digits',
             **{str(i): f'Rugg and Feldman {i}, 100 times' for i in range(1, 8)})


def run(keys, path=places.rom('bench')):
    """What it prints, and the steps it took."""
    names = json.load(open(path + '.json'))['symbols']
    p = subprocess.run([harness_vmh11.model_for('bench'), 'run', path + '.bin', str(names['MAIN1']), str(0xFFFF), str(0xFFFF), '0', '0', 'lsr', str(names['TX1'])],
                       input=b'0 4000000000 0\n0 %d\n' % len(keys) + keys, capture_output=True)
    if p.returncode or harness_vmh11.faults(p.stderr):
        sys.exit(f'model: exit {p.returncode}: {p.stderr[-300:]!r}')
    head, rest = p.stdout.split(b'\n', 1)
    return rest[:int(head.split()[2])].decode(), int(next(line for line in p.stderr.split(b'\n') if line.isdigit()))


def theirs(clone):
    """The picture that MANDEL.B8S draws in ROM bank 0. None with no clone: then it is only timed."""
    path = os.path.join(clone, 'programs', 'MANDEL.B8S')
    if not os.path.exists(path):
        print('(no clone of B8Script: the picture was held against nothing)')
        return None
    return harness_vmh11.Run(open(path, 'rb').read().strip()).run().decode().replace('\r\n', '\n').rstrip('\n')


def main():
    harness_vmh11.build()
    clone = os.path.abspath(sys.argv[sys.argv.index('--clone') + 1]) if '--clone' in sys.argv else os.path.join(ROOT, '..', 'B8Script')
    idle = run(b'')[1]
    good = True
    for key, name in NAMES.items():
        text, steps = run(key.encode())
        said = text.split('> ' + key + '\r\n')[1].split(' DONE')[0].replace('\r\n', '\n')
        want = {'S': '10 iterations\n1899 primes', 'P': PI.replace('6939937510 ', '6939937510\n'), 'M': theirs(clone)}.get(key, '1000' if key in '123' else '1499')
        ok = want is None or said.rstrip('\n') == want
        good &= ok
        print(f'{"ok   " if ok else "WRONG"} {name:32} {steps - idle:>12,} steps {(steps - idle) / MHZ / 1e6:8.2f} s')
        if not ok:
            print(repr(said[:300]))
    return good


if __name__ == '__main__':
    sys.exit(0 if main() else 1)
