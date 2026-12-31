#!/usr/bin/env python3
"""The stepper page's machine (stepper/index.html) against tools/model.c.

    python3 tools/test_stepper.py               (needs node and a C compiler)

The page takes its steps from gal/steps.txt, as the model does. What each control line does is written out once more there,
so that it can say what happens.
Here its ROM runs from power-on in both, with a program typed at the loader, and after every
step PC, MAR, A, the carry and the step number must be the same.
"""
import json
import os
import re
import subprocess
import sys
import tempfile

import places
import steps

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
STEPS = 150_000
PROGRAMS = ['2 3+#', '[F :1>( :1-F* 0)] 5F#', '1i! 1( i@# " "$ i@1+:i! 6<)', '7~ 2/# 300 300*# 5x! 3x^#']

# The page's script, with just enough of a browser around it to start
SHELL = '''
const el = () => new Proxy(function () {}, { get: (t, k) => k === 'value' ? process.argv[3] : k === Symbol.toPrimitive ? () => '' : el(),
                                              set: () => true, apply: () => el() });
globalThis.document = { getElementById: el, createElement: el };
globalThis.window = {}; globalThis.self = globalThis; globalThis.addEventListener = () => {};
globalThis.setInterval = () => 0; globalThis.clearInterval = () => {};
eval(require('fs').readFileSync(process.argv[2], 'utf8'));
const t = self.__t;
t.load(process.argv[3], true);
t.S.ram.fill(0);
t.tick(); t.tick();                     // RESET and WAKE: the model starts at the first FETCH
let out = '';
for (let i = 0; i < +process.argv[4]; i++) {
  t.tick();
  const S = t.S, h = (v, n) => v.toString(16).toUpperCase().padStart(n, '0');
  out += `${h(S.pc, 3)} ${h(S.mar, 4)} ${h(S.a, 2)} ${S.c ? 1 : 0} ${S.s}\\n`;
}
require('fs').writeSync(1, out);
'''


def main():
    page = open(os.path.join(ROOT, 'stepper', 'index.html')).read()
    script = re.findall(r'<script>(.*?)</script>', page, re.S)[-1]
    rom = bytes(json.load(open(places.rom('b8script-plain.json')))['rom']).ljust(16384, b'\xff')
    with tempfile.TemporaryDirectory() as tmp:
        path = lambda name: os.path.join(tmp, name)
        steps.write_header()                    # (the model takes the table from there)
        subprocess.run(['cc', '-O2', '-o', path('model'), os.path.join(HERE, 'model.c')], check=True)
        for name, data in (('page.js', script.encode()), ('shell.js', SHELL.encode()), ('rom', rom), ('ram', bytes(65536))):
            open(path(name), 'wb').write(data)
        total = 0
        for program in PROGRAMS:
            typed = program + '\x1a'
            model = subprocess.run([path('model'), 'trace', path('rom'), path('ram'), str(STEPS), typed, '0', '0', '0'],
                                   check=True, stdout=subprocess.PIPE, text=True).stdout.split('\n')
            js = subprocess.run(['node', path('shell.js'), path('page.js'), program, str(STEPS)],
                                check=True, stdout=subprocess.PIPE, text=True).stdout.split('\n')
            for i in range(STEPS):
                if model[i] != js[i]:
                    sys.exit(f'{program!r}, step {i + 1}: the model has {model[i]}, the page {js[i]}. (PC MAR A carry step)')
            total += STEPS
        print(f'the stepper: {total:,} steps the same as the model, on {len(PROGRAMS)} programs')


if __name__ == '__main__':
    main()
