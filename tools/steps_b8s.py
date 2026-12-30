#!/usr/bin/env python3
"""How many steps each B8Script command takes: the table in docs/interpreter.md.

    python3 tools/steps_b8s.py                  # the plain build and the ROM
    python3 tools/steps_b8s.py --rom b8script-checked

A command's steps are those of a program that ends with it, less those of the same program
without it. The program before it ends with a space, so that the command is reached from
NEXT as any command is. A number is measured with the space after it, which it hands on.

A run starts by looking through the program for its NUL, and that takes some steps for each
character, whatever the character is. They are measured first and taken off: a word of 200
spaces is called, and one of 100, and the difference is what 100 spaces take to run. Programs
of 200 spaces and of 100 differ by that and by the looking.
"""
import sys

import harness_vmh11

ROWS = [
    ('A space: fetch, dispatch, nothing', ' ', ' '),
    ('A one-digit number', ' ', '1 '),
    ('Each further digit, while the number is below 250', ' 1 ', None, ' 12 '),
    ('Each further digit, past that', ' 30 ', None, ' 300 '),
    ('`x@`', ' ', 'x@'),
    ('`x!`', '1 ', 'x!'),
    ('`x^`', '1 ', 'x^'),
    ('`+`', '1 2 ', '+'),
    ('`:`', '1 ', ':'),
    ('`;`', '1 ', ';'),
    ('`%`', '1 2 ', '%'),
    ('`=`', '1 2 ', '='),
    ('`<` when it is so', '1 2 ', '<'),
    ('`<` when it is not', '2 1 ', '<'),
    ('`@` through an address', 'x ', '@'),
    ('`!` through an address', '1 x ', '!'),
    ('`,`', 'x ', ','),
    ('`*`: 123 times 45', '123 45 ', '*'),
    ('`*`: 45 times 123', '45 123 ', '*'),
    ('`*`: 123 times 1000', '123 1000 ', '*'),
    ('`/`: 100 by 7', '100 7 ', '/'),
    ('`/`: 1000 by 7', '1000 7 ', '/'),
    ('`/`: 10000 by 300', '10000 300 ', '/'),
    ('`/` by 2', '100 2 ', '/'),
    ('A word call and its `]`', '[A] ', 'A'),
    ('`0( 1 2 3 4 )`: a false block, its skip remembered', '[A 0( 1 2 3 4 )] A [B] ', None, '[A 0( 1 2 3 4 )] A [B] A', '[A 0( 1 2 3 4 )] A [B] B'),
    ("`'`", '65 ', "'"),
    ('`#`: print 12345', '12345 ', '#'),
    ('`#`: print 7', '7 ', '#'),
]


def steps(program, rom):
    run = harness_vmh11.Run(program.encode(), b'', maxsteps=50_000_000, rom=rom)
    run.run()
    if run.ended != 'exit':
        raise SystemExit(f'{program!r} on {rom}: it ended with {run.ended}')
    return run.steps


def looking(rom):
    """The steps that the start of a run takes for each character of the program."""
    def called(n):
        word = '[A' + ' ' * n + '] '
        return steps(word + 'A', rom) - steps(word, rom)
    space = (called(200) - called(100)) // 100
    return (steps(' ' * 200, rom) - steps(' ' * 100, rom)) // 100 - space


def table(roms):
    out = []
    look = {rom: looking(rom) for rom in roms}
    for name, before, command, *others in ROWS:
        row = [name]
        for rom in roms:
            if command is not None:
                row.append(steps(before + command, rom) - steps(before, rom) - look[rom] * len(command))
            elif len(others) == 1:                      # the longer of two programs, less the shorter
                row.append(steps(others[0], rom) - steps(before, rom) - look[rom] * (len(others[0]) - len(before)))
            else:                                       # a call of a word, less a call of an empty one
                row.append(steps(others[0], rom) - steps(others[1], rom))
        out.append(row)
    return out


if __name__ == '__main__':
    harness_vmh11.build()
    roms = [sys.argv[sys.argv.index('--rom') + 1]] if '--rom' in sys.argv else ['b8script-plain', 'b8script']
    print('| Command | ' + ' | '.join(roms) + ' |')
    print('|---|' + '---|' * len(roms))
    for name, *counts in table(roms):
        print(f'| {name} | ' + ' | '.join(f'{n:,}' for n in counts) + ' |')
