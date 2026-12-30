#!/usr/bin/env python3
"""Type at the Forth of ROM bank 5, on the fast model (tools/model.c), and get back what it prints.

    import harness_forth
    out = harness_forth.run(b'1 2 + .\\r')       # b'... 1 2 + . 3  ok\\r\\n'
    out = harness_forth.run(b'INCLUDE A.FTH\\r', card='build/a.img')

or from a shell: python3 tools/harness_forth.py '1 2 + .' 'WORDS'       each is a line that is typed

Keys come as from a person who types ahead: whenever Forth looks at the keyboard, and it keeps them in its ring. A key in timed,
(n, key), comes as soon as n characters have been printed, whatever Forth is doing: that is how Ctrl-C is pressed. The run ends when
every key has been taken and Forth has waited a long time for another.
"""
import json
import os
import subprocess
import sys

import harness_vmh11
import places

last = {}                           # how the last run went: steps, ended


def run(keys, timed=(), maxsteps=20_000_000_000, rom='forth', card=None, card_out=None, options=None):
    harness_vmh11.build()
    symbols = json.load(open(places.rom(rom + '.json')))['symbols']
    parts = [b'0 %d %d\n' % (maxsteps, len(timed))]
    for n, k in timed:
        k = bytes([k]) if isinstance(k, int) else bytes(k)
        parts += [b'%d %d\n' % (n, len(k)), k]
    parts += [b'0 %d\n' % len(keys), bytes(keys)]
    env = dict(os.environ, **harness_vmh11.watched(rom))
    for name, value in (('MODEL_CARD', card), ('MODEL_CARD_OUT', card_out), ('MODEL_CARD_OPTS', options)):
        if value is not None:
            env[name] = value
    # KEYWAIT is where Forth waits for a key, and EMIT0 where it asks whether it may send. tools/harness_basic.py has the rest
    p = subprocess.run([harness_vmh11.model_for(rom), 'run', places.rom(rom + '.bin'), str(symbols['KEYWAIT']), '65535', '65535', '0', '0',
                        'lsr', str(symbols['EMIT0'])], input=b''.join(parts), capture_output=True, env=env)
    if p.returncode or harness_vmh11.faults(p.stderr):
        raise RuntimeError(f'model: exit {p.returncode}: {p.stderr[-300:]!r}')
    head, rest = p.stdout.split(b'\n', 1)
    ended, looks, n, ns = head.split()
    steps = int(next(line for line in p.stderr.split(b'\n') if line.isdigit()))
    last.update(ended=ended.decode(), steps=steps, stderr=p.stderr.decode())
    return rest[:int(n)]


if __name__ == '__main__':
    out = run(b''.join(line.encode() + b'\r' for line in sys.argv[1:]), card=os.environ.get('CARD'), card_out=os.environ.get('CARD_OUT'),
              maxsteps=int(os.environ.get('MAX', 2_000_000_000)))
    sys.stdout.write(out.decode('latin-1').replace('\r', ''))
    print(f'[{last["ended"]}, {last["steps"]} steps]', file=sys.stderr)
