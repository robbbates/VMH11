#!/usr/bin/env python3
"""Make what Prolog's ROM holds as text: its names, its operators and its library.

    python3 tools/prolog_strip.py banks/languages/prolog

It reads prolog-names.txt and LIBRARY.PL in that folder, and writes prolog-library.asm, which prolog.asm takes in. tools/build_roms.sh runs it first.

1. STRIP. What a reader does not need is left out of the library: comments, line ends, and a space that parts nothing. A space is kept only between two things that
   would run together without it. In each clause the first variable becomes A, the second B, and so on: what comes often is packed best. What
   is in quotes stays as it is.
2. NAMES. In front of the library come the names, each with a digit after it: how many arguments, and 5 more if the table BOOTTAB says where its code is. Then the
   operators: 1 if the operator is the first of a new group, for which BOOTTAB has two bytes more, and otherwise 0. A digit with no name ends each list.
The assembler packs all of it: see SQUEEZE in tools/asm.py.
"""
import os
import re
import sys

# a comment, a thing in quotes, a character's number, a word, a number, signs, or one character by itself
WORDS = re.compile(r"""\s+|%[^\n]*|/\*.*?\*/|0'(?:\\.|''|.)|'(?:[^'\\]|\\.|'')*'|"(?:[^"\\]|\\.|"")*"|[$a-z][$\w]*|[A-Z_]\w*|\d+|[-+*/\\^<>=~:.?@#&]+|.""", re.S)
TYPES = dict(xfx=0x00, xfy=0x10, yfx=0x20, fy=0x40, fx=0x50)


def kind(c):
    """Two characters of the same kind run together."""
    return 'letter' if c.isalnum() or c in '_$' else 'sign' if c in '-+*/\\^<>=~:.?@#&' else c


def strip(text):
    out, names, apart = [], {}, False
    for word in WORDS.findall(text):
        if word[0].isspace() or word[0] == '%' or word.startswith('/*'):
            apart = True
            continue
        if re.match(r'[A-Z]|_\w', word):
            word = names.setdefault(word, chr(65 + len(names)))
            assert len(names) <= 26
        if out and (kind(out[-1][-1]) == kind(word[0]) in ('letter', 'sign') or apart and word == '(' and out[-1] not in ('(', '[', '{', ',', '|', ' ')):
            out.append(' ')                             # (f(X) has something with parts in it, and \\+ (X) an operator)
        apart = False
        out.append(word)
        if word == '.':                                 # the end of a clause
            out.append(' ')
            names = {}
    return ''.join(out)


def names_of(lines):
    """The names and operators as text, and the bytes of BOOTTAB."""
    text, table, count = '', [], 0
    lines = [line.split() for line in lines if line.strip() and not line.startswith('# ')]
    for name, args, *code in (line for line in lines if line[0] != 'op'):
        assert not re.search(r'\d', name) and int(args) < 5, name
        text += name + str(int(args) + 5 * bool(code))
        if code and code[0][0] == '@':
            table += ['#' + code[0], '#' + (code[1] if code[1:] else '0')]
        elif code:
            table += ['#<' + code[0], '#>' + code[0]]
        if name == '+' and args == '2':
            assert count == 32, 'the sums have to begin after the first 32 names, for SUMS in prolog-boot.asm counts from there'
        count += 1
    text += '0'
    for _, loose, type_, *names in (line for line in lines if line[0] == 'op'):
        table += [f'#{int(loose) & 255}', f'#{int(loose) >> 8 | TYPES[type_]}']
        text += ''.join(name + '01'[i == 0] for i, name in enumerate(names))
    return text + '0', table


def main(folder):
    text, places = names_of(open(os.path.join(folder, 'prolog-names.txt'), encoding='ascii').read().split('\n'))
    library = strip(open(os.path.join(folder, 'LIBRARY.PL'), encoding='ascii').read())
    text += library
    out = ['; Made by tools/prolog_strip.py out of prolog-names.txt and LIBRARY.PL. Change those, not this']

    def row(at, bytes_):
        out.append(f'        AT   {at}')
        out.extend(f'        STI  {b}' for b in bytes_)
    row('BOOTTAB', places)
    row('LIBTEXT', [f'#{ord(c)}' for c in text] + ['#0'])
    with open(os.path.join(folder, 'prolog-library.asm'), 'w', encoding='ascii', newline='') as f:
        f.write('\n'.join(line for line in out) + '\n')
    print(f'{len(library)} characters of library and {len(text) - len(library)} of names')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    main(sys.argv[1])
