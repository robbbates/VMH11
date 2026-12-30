#!/usr/bin/env python3
"""Type at the Prolog in prolog.bin, on the fast model (tools/model.c), and get back what it prints.

    import harness_prolog
    out = harness_prolog.run(b'X is 2+3.\\r')         # b'VMH11 Prolog\\r\\n\\r\\n?- X is 2+3.\\r\\nX = 5.' and so on

Keys are typed as a person types them: the next one comes when Prolog looks at the keyboard,
which it does while it waits for a line and also while a program runs. A key in timed,
(n, key), comes instead as soon as n characters have been printed.

The run ends when every key has been taken and Prolog has waited a long time for another.
With card, a file's name, an SD card with that image is in the slot, and what is on it
afterwards is written back to card_out, if that is given.
"""
import json
import os
import subprocess

import harness_vmh11
import places

ROOT = harness_vmh11.ROOT
last = {}                           # how the last run went: steps, ended, and what the card found wrong


def symbols(rom='prolog'):
    return json.load(open(places.rom(rom + '.json')))['symbols']


def run(keys, timed=(), maxsteps=4_000_000_000, rom=os.environ.get('PROLOG_ROM', 'prolog'), card=None, card_out=None, opts=None):
    harness_vmh11.build()
    s = symbols(rom)
    parts = [b'0 %d %d\n' % (maxsteps, len(timed))]
    for n, k in timed:
        k = bytes([k]) if isinstance(k, int) else bytes(k)
        parts += [b'%d %d\n' % (n, len(k)), k]
    parts += [b'0 %d\n' % len(keys), bytes(keys)]
    env = dict(os.environ)
    for name, value in (('MODEL_CARD', card), ('MODEL_CARD_OUT', card_out), ('MODEL_CARD_OPTS', opts), ('MODEL_CARD_COUNT', '1' if card is not None else None)):
        env.pop(name, None)
        if value is not None:
            env[name] = value
    path = places.rom(rom + '.bin')
    # KEYWAIT is where Prolog waits for a key. All of RAM wakes up as junk, and everything goes in through
    # the keyboard. 'lsr': a key arrives whenever the ROM reads the UART's status, except at EMIT0,
    # which reads it only to see whether it may send.
    p = subprocess.run([harness_vmh11.model_for(rom), 'run', path, str(s['KEYWAIT']), str(0xFFFF), str(0xFFFF), '0', '0', 'lsr', str(s['EMIT0'])],
                       input=b''.join(parts), capture_output=True, env=dict(env, **harness_vmh11.watched(rom)))
    if p.returncode or harness_vmh11.faults(p.stderr):
        raise RuntimeError(f'model: exit {p.returncode}: {p.stderr[-300:]!r}')
    head, rest = p.stdout.split(b'\n', 1)
    ended, looks, n, ns = head.split()
    said = p.stderr.decode(errors='replace').split('\n')
    counts = next((line.split() for line in said if line.startswith('card=')), None)       # card= R read, W written, C clocks, ...
    last.update(ended=ended.decode(), steps=next(int(line.split()[0]) for line in said if line[:1].isdigit()), card=[line for line in said if line.startswith('card:')],
                clocks=int(counts[5]) if counts else 0)
    return rest[:int(n)]


if __name__ == '__main__':
    import sys
    text = sys.stdin.buffer.read().replace(b'\n', b'\r')
    sys.stdout.write(run(text).decode('latin-1').replace('\r', ''))
    print(f'\n[{last["ended"]}, {last["steps"]:,} steps]')
