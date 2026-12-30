#!/usr/bin/env python3
"""Put the assembled ROM and its listing into the stepper page.

    python3 tools/asm.py banks/languages/b8script/b8script.asm
    python3 tools/build_stepper.py

Reads stepper/template.html, and gal/steps.txt for the steps, and writes stepper/index.html, which opens in any browser.
"""
import json
import os
import re

import asm
import places
import steps

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
rom = json.load(open(places.rom('b8script-plain.json')))      # the build with the plain loader
source = open(places.rom('b8script.asm')).read()

# Names for the cells in page $FE, taken from lines such as  TL = $02
ALIASES = ('STACK', 'DIGITS', 'BUFEND', 'S_CLS', 'S_EOL', 'S_SHOW', 'S_HIDE', 'S_CSI')     # constants that are not cells
cells = {int(value, 16): name for name, value in re.findall(r'^(\w+)\s*=\s*\$([0-9A-F]{2})\b', source, re.M)
         if name not in ALIASES}
# (the bytes that a PLACE leaves unused are not shown: they are never run)
listing = [[address, '' if kind == 'pad' else ' '.join(f'{b:02X}' for b in code), text, 'source' if kind == 'pad' else kind]
           for address, code, text, kind in rom['listing']]
symbols = {name: rom['symbols'][name] for name in ('NEXT', 'LOAD1', 'DSP', 'START', 'PROG', 'STACK', 'TL', 'TH', 'IPL', 'IPH')}
# the table of steps, by number, and the first step and F of each code: see the page's script
table = steps.table()
rows = {step.number: [step.name, sorted(step.lines), step.f, step.then, step.words] for step in table.values()}
codes = [[table[c[0].step].number, c[1], c[0].written] if c else 0 for c in steps.by_code()]

page = open(os.path.join(ROOT, 'stepper', 'template.html')).read()
for mark, data in (('ROM', rom['rom']), ('LST', listing), ('SYM', symbols), ('CELL', cells), ('STEP', rows), ('CODE', codes),
                   ('JCC', [next(name for name, f in asm.CONDITION.items() if f == i) for i in range(8)])):
    page = page.replace(f'/*{mark}*/', json.dumps(data, separators=(',', ':')).replace('</', '<\\/'))
open(os.path.join(ROOT, 'stepper', 'index.html'), 'w').write(page)
print('stepper/index.html written')
