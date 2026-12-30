#!/usr/bin/env python3
"""Where the bytes of the Lisp ROM go: the table in docs/lisp.md.

    python3 tools/lisp_sizes.py             (after tools/build_roms.sh)

Each part is counted from where it is written in lisp.asm, wherever the assembler put
its LOOSE pieces: a part is everything under one of the source's headings. What power-on
stores in RAM is counted by what it is: the messages, each page of the core, the ROM's own
names, the library.
"""
import json
import os
import re

import places

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')


def sections():
    """{a label of lisp.asm: the heading it stands under}"""
    where, title, lines = {}, 'The inner loop', open(places.rom('lisp.asm')).read().split('\n')
    for i, line in enumerate(lines):
        if line.startswith('; =====') and i + 1 < len(lines) and lines[i + 1].startswith(';  '):
            title = lines[i + 1][3:].strip()
        label = re.match(r'^(\w+):', line)
        if label:
            where[label[1]] = title
    for line in open(places.rom('sd.asm')):
        label = re.match(r'^(\w+):', line)
        if label:
            where[label[1]] = 'The card: sd.asm, which BASIC and B8Script use too'
    return where


def main():
    listing = json.load(open(places.rom('lisp.json')))['listing']
    where = sections()
    sizes, order, part, stored = {}, [], 'Power on, and the jump to it', None
    page = 0
    for address, code, text, kind in listing:
        code_text = text.split(';')[0]
        label = re.match(r'^(\w+):', text)
        if kind == 'pad':
            name = 'Not used, at the ends of the ten busy pages' if 'ORG' in code_text else 'Not used, before the places that DISP jumps to'
        else:
            if stored == '' and label and where.get(label[1], 'Power on') != 'Power on':
                stored = None                           # power on is over: the LOOSE pieces that found no gap come after it
            if label and label[1] in where and stored is None:
                part = where[label[1]]
            if label and label[1] == 'RESET':
                part, stored = 'Power on: the UART, the cells, the heap, and making symbols of the names', ''
            at = re.match(r'\s*AT\s+(\S+)', code_text)
            if at:
                page += at[1].startswith('CORE')
                stored = {'MSGS+2': 'The messages', 'ERRS': 'The messages', 'BOOTTAB': "The ROM's own names: 46 of them, each with where its code is",
                          'PRELUDE': 'The library: PRELUDE.MIN'}.get(at[1], f'The core, page {page}')
            if label and label[1] == 'BOOT0' or 'UNBOUND,' in code_text and stored:       # the tables BACKS and SAVES, and all that comes last
                stored = ''
            name = stored or part
        if code:
            if name not in sizes:
                order.append(name)
            sizes[name] = sizes.get(name, 0) + len(code)
    total = sum(sizes.values())
    written = list(dict.fromkeys(where.values()))               # the headings, in the order of the source
    first = list(order)
    order.sort(key=lambda name: written.index(name) if name in written else len(written) + first.index(name))
    print('| Part | Bytes |\n|---|---|')
    for name in order:
        print(f'| {name} | {sizes[name]:,} |')
    print(f'| **All of it** | **{total:,}** |\n| After it, free | {16384 - total:,} |')


if __name__ == '__main__':
    main()
