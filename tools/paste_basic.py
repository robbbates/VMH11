#!/usr/bin/env python3
"""Paste listings into BASIC at the full speed of the line, and check that nothing is lost.

    python3 tools/paste_basic.py [--rom fbasic]

model bursts (tools/model.c) has a UART that takes time: a character comes every 640 steps
(115,200 baud), sixteen can wait, and the UART tells the terminal to stop when eight are
waiting. Each listing is pasted with its lines ended by CR, by LF and by CR LF, with a
terminal that stops at once and with one that sends 8 more characters first. Then LIST is
typed, and what comes back must be what tools/ref_basic.py lists for the same lines.
--rom fbasic pastes into ROM bank 2's BASIC instead, and tools/ref_fbasic.py says what it lists.
"""
import os
import subprocess
import sys

import harness_vmh11
import places
import ref_basic
import ref_fbasic

ROOT = harness_vmh11.ROOT
CHAR = 640                  # steps a character at 115,200 baud
ROM = sys.argv[sys.argv.index('--rom') + 1] if '--rom' in sys.argv else 'basic'
REF = ref_fbasic if ROM == 'fbasic' else ref_basic


def bursts(texts, extra):
    """Send each text with no gaps, waiting for quiet after each. Returns (lost, all that came back)."""
    harness_vmh11.build()
    job = b''.join(len(t).to_bytes(2, 'big') + t for t in texts)
    p = subprocess.run([harness_vmh11.MODEL, 'bursts', places.rom(ROM + '.bin'), str(CHAR), str(extra)],
                       input=job, capture_output=True)
    return int(p.stderr), p.stdout


def short():
    return [b'%d PRINT "LINE %d":A=A+%d:IF A>100 THEN GOTO %d' % (10 * i, i, i, 10 * i + 10) for i in range(1, 21)]


def long_():
    line = b'%d IF A(%d)<>B THEN PRINT "VALUE";A(%d);TAB(20);LEFT$(N$,3):GOSUB 9000:C=C+%d*2-B/3'
    return [line % (10 * i, i % 10, i % 10, i) for i in range(1, 126)]


def changes():
    """Lines to paste into the long program: new ones at its front and through it, and old ones replaced."""
    return ([b'%d REM NEW LINE %d' % (i, i) for i in range(1, 10)]
            + [b'%d X=X+%d:REM REPLACED' % (100 * i, i) for i in range(1, 13)]
            + [b'%d DATA %d,%d' % (100 * i + 5, i, i * i) for i in range(1, 13)])


def listing(lines):
    """What LIST should show: the reference is given the same lines."""
    keys = b''.join(line + b'\r' for line in lines) + b'LIST\r'
    out = REF.run(keys)
    return out[out.rindex(b'LIST\r\n') + 6:]


if __name__ == '__main__':
    bad = 0
    cases = [('20 lines into an empty program', [short()]), ('125 lines, 10K, into an empty program', [long_()]),
             ('33 lines into that 10K program', [long_(), changes()])]
    print('| Pasted | Line ends | Sent after a stop | Lost | The listing |')
    print('|---|---|---|---|---|')
    for name, pastes in cases:
        want = listing([line for paste in pastes for line in paste])
        for end_name, end in (('CR', b'\r'), ('LF', b'\n'), ('CR LF', b'\r\n')):
            for extra in (0, 8):
                texts = [b''.join(line + end for line in paste) for paste in pastes]
                lost, out = bursts(texts + [b'LIST\r'], extra)
                got = out[out.rindex(b'LIST\r\n') + 6:] if b'LIST\r\n' in out else b''
                right = got == want and b'ERROR' not in out
                bad += lost > 0 or not right
                print(f'| {name}, {sum(map(len, texts[-1:])):,} characters | {end_name} | {extra} | {lost} | {"right" if right else "WRONG"} |', flush=True)
    sys.exit(1 if bad else 0)
