#!/usr/bin/env python3
"""How many cells of Forth's data stack should be in registers: none, one or two?

    python3 experiments/forth/top.py

Each basic word is written here in the best way found for each of the three, and tools/asm.py says how many steps it takes, with
the way to the next word. A cell in registers saves a fetch where a word uses it, and costs a move where it only pushes it down.
One wins, so that is what banks/languages/forth/forth.asm has. docs/forth.md has the table.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'tools'))
import asm                                              # noqa: E402

CELLS = 'TL=$00;TH=$01;SL=$02;SH=$03;WL=$04;WH=$05;DSP=$08;IPL=$0A;IPH=$0B'     # T is the top cell, S the one below it
NEXT = 'INC IPL;LMP;DISP JNZ'
NEXT2 = 'LDA #2;ADDS IPL;LMP;DISP JNC'                  # after a word with one byte behind it,
NEXT3 = 'LDA #3;ADDS IPL;LMP;DISP JNC'                  # and with two


def push(x):
    return f'LDA {x}H;STA (DSP);INC DSP;LDA {x}L;STA (DSP);INC DSP'


def pop(x):
    return f'POP DSP;STA {x}L;POP DSP;STA {x}H'


def move(a, b):
    return f'LDA {a}L;STA {b}L;LDA {a}H;STA {b}H'


SWAP2 = 'LDA TL;STA WL;LDA SL;STA TL;LDA WL;STA SL;LDA TH;STA WL;LDA SH;STA TH;LDA WL;STA SH'      # T and S change places
FETCH = 'LDA TL+;LMP;LDA M+;STA WL;INC TL;JZ X;LMP;LDA M+;STA TH;LDA WL;STA TL'
STORE1 = 'LDA TH;LML TL,#$FF;STA M+;STA M+'
STORE2 = 'LML TL,#$FF;LMH M+;STA M+'
HI = 'LML DSP,#$03'                                     # with none in registers the high halves are in a page of their own

WAYS = {
    'one': {
        'DUP': [push('T')],
        'DROP': [pop('T')],
        '+': ['POP DSP;ADDS TL;POP DSP;ADCS TH'],
        'OVER': [push('T'), 'SUB #4;LML A;LDA M+;STA TH;LDA DSP;SUB #3;LML A;LDA M+;STA TL'],
        'SWAP': ['POP DSP;STA WL;LDA TL;STA (DSP);LDA WL;STA TL;POP DSP;STA WL;LDA TH;STA (DSP);LDA WL;STA TH;LDA #2;ADDS DSP'],
        '@': [FETCH],
        'a number': ['LDA M+;STA WL', push('T'), 'LDA WL;STA TL;STC TH,#0', NEXT2],
        'IF': ['LDA TL+;OR M+;JZ X', pop('T'), NEXT3],
        '!': [STORE1, 'POP DSP', STORE2, 'INC TL;JZ X;POP DSP', STORE2, pop('T')]},
    'two': {
        'DUP': [push('S'), move('T', 'S')],
        'DROP': [move('S', 'T'), pop('S')],
        '+': ['LDA SL;ADDS TL;LDA SH;ADCS TH', pop('S')],
        'OVER': [push('S'), SWAP2],
        'SWAP': [SWAP2],
        '@': [FETCH],
        'a number': ['LDA M+;STA WL', push('S'), move('T', 'S'), 'LDA WL;STA TL;STC TH,#0', NEXT2],
        'IF': ['LDA TL+;OR M+;JZ X', move('S', 'T'), pop('S'), NEXT3],
        '!': [STORE1, 'LDA SL', STORE2, 'INC TL;JZ X;LDA SH', STORE2, pop('T'), pop('S')]},
    'none': {
        'DUP': ['LML DSP;LDA M+;STA M+', HI, 'LDA M+;STA M+;INC DSP'],
        'DROP': ['DEC DSP'],
        '+': ['POP DSP;INM;ADD M+;STA (DSP)', HI, 'LDA M+;ADC M+', HI, 'STA M+'],
        'OVER': ['POP DSP;INM;INM;STA M+', HI, 'LDA M+;INM;STA M+;LDA #2;ADDS DSP'],
        'SWAP': ['POP DSP;STA WL;LML DSP;INM;LDA M+;STA (DSP);LDA WL;LML DSP;INM;STA M+', HI, 'LDA M+;STA WL;LDA M+', HI,
                 'STA M+;LDA WL', HI, 'INM;STA M+;INC DSP'],
        '@': ['LML DSP;LDA M+;STA TL', HI, 'LDA M+;STA TH;LDA TL+;LMP;LDA M+;STA (DSP);INC TL;JZ X;LMP;LDA M+', HI, 'STA M+'],
        'a number': ['LDA M+;LML DSP;INM;STA M+', HI, 'INM;STI #0;INC DSP', NEXT2],
        'IF': ['LML DSP;LDA M+', HI, 'OR M+;JZ X;DEC DSP', NEXT3],
        '!': ['LML DSP;LDA M+;STA TL', HI, 'LDA M+;LML TL,#$FF;STA M+;STA M+;POP DSP', STORE2, 'INC TL;JZ X', HI, 'LDA M+', STORE2,
              'DEC DSP']}}


def steps(pieces):
    """The steps of a word that does not jump away, with the way to the next."""
    text = ';'.join(pieces)
    if 'DISP' not in text:
        text += ';' + NEXT
    source = CELLS.replace(';', '\n') + '\n' + ''.join(f'        {line}\n' for line in text.split(';')) + 'X:      JMP X\n'
    total = 0
    for entry in asm.Assembler(source).listing:
        if 'JMP X' in str(entry[2]):
            return total
        if entry[1]:
            total += int(str(next(c.steps for c in asm.CODES.values() if c.first <= entry[1][0] <= c.last)).split('-')[0])


if __name__ == '__main__':
    counts = {way: {word: steps(pieces) for word, pieces in words.items()} for way, words in WAYS.items()}
    print(f'{"":<10}' + ''.join(f'{way:>6}' for way in counts))
    for row in list(WAYS['one']) + ['OVER +', 'DUP @']:
        print(f'{row:<10}' + ''.join(f'{sum(c[w] for w in ([row] if row in c else row.split())):>6}' for c in counts.values()))
