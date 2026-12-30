#!/usr/bin/env python3
"""Type at the BASIC in basic.bin, on the fast model (tools/model.c), and get back what it prints.

    import harness_basic
    out = harness_basic.run(b'PRINT 2+3\\r')        # b'PRINT 2+3\\r\\n 5 \\r\\nOK\\r\\n' and so on

Keys are typed as a person types them: the next one comes when BASIC is ready for it. A key
in timed, (n, key), comes instead as soon as n characters have been printed, whatever BASIC is
doing: that is how Ctrl-C is pressed in the middle of a run.

The run ends when every key has been taken and BASIC has waited a long time for another.
"""
import json
import os
import subprocess

import harness_vmh11
import places

ROOT = harness_vmh11.ROOT
last = {}                           # how the last run went: steps, ended


def run(keys, timed=(), maxsteps=2_000_000_000, rom=os.environ.get('BASIC_ROM', 'basic')):
    harness_vmh11.build()
    symbols = json.load(open(places.rom(rom + '.json')))['symbols']
    parts = [b'0 %d %d\n' % (maxsteps, len(timed))]
    for n, k in timed:
        k = bytes([k]) if isinstance(k, int) else bytes(k)
        parts += [b'%d %d\n' % (n, len(k)), k]
    parts += [b'0 %d\n' % len(keys), bytes(keys)]
    path = places.rom(rom + '.bin')
    # KEY is where BASIC waits for a line to be typed. No exit address, no program put in RAM, no
    # loader: all of RAM wakes up as junk, and everything goes in through the keyboard. 'lsr':
    # a key arrives whenever BASIC reads the UART's status, wherever in its code that is, except
    # at EMIT, which reads it only to see whether it may send.
    p = subprocess.run([harness_vmh11.model_for(rom), 'run', path, str(symbols['KEY']), str(0xFFFF), str(0xFFFF), '0', '0', 'lsr',
                        str(symbols['EMIT0'])],           # (EMIT0 is where EMIT reads the status)
                       input=b''.join(parts), capture_output=True, env=dict(os.environ, **harness_vmh11.watched(rom)))
    if p.returncode or harness_vmh11.faults(p.stderr):
        raise RuntimeError(f'model: exit {p.returncode}: {p.stderr[-300:]!r}')
    head, rest = p.stdout.split(b'\n', 1)
    ended, looks, n, ns = head.split()
    steps = int(next(line for line in p.stderr.split(b'\n') if line.isdigit()))
    last.update(ended=ended.decode(), steps=steps)
    return rest[:int(n)]
