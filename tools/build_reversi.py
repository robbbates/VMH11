#!/usr/bin/env python3
"""Write the two parts of Reversi's ROM that a program has to write: banks/games/reversi/turn.asm and rows.asm.

    python3 tools/build_reversi.py turn                 turn.asm: the 64 pieces of code, one for each square
    python3 tools/build_reversi.py rows WEIGHTS         rows.asm: what each row of squares is worth, out of the file
                                                        that tools/reversi_train.c wrote

The ROM's program unpacks rows.asm into its tables when the power comes on (UNPACK, in reversi.asm). A row and the same
row read from its other end are worth the same, and with the colours changed it is worth as much to the other side. So of
the four only the first is in the ROM, in the order of their numbers. Each is five bits, a number from -15 to 15, times a
step that each kind of row has. Three of them are two bytes, and neither byte is ever 0: so all of them are one block.
"""
import os
import struct
import sys

import places

STARTS = {'R': 'the rows', 'C': 'the columns'}
SQUARES = [16 * r + c for r in range(1, 9) for c in range(1, 9)]
HERE = places.folder('reversi')


def lines():
    """Every row of three squares or more: its name in reversi.asm, its table, and its squares."""
    out = []
    kind = lambda n: f'T_R{min(n, 9 - n)}'
    for n in range(1, 9):
        out.append((f'R{n}', kind(n), [16 * n + c for c in range(1, 9)]))
    for n in range(1, 9):
        out.append((f'C{n}', kind(n), [16 * r + n for r in range(1, 9)]))
    for k in range(-5, 6):
        r, c, long = 1 + max(0, -k), 1 + max(0, k), 8 - abs(k)
        out.append((('A' if k <= 0 else 'B') + str(abs(k)), f'T_A{abs(k)}', [16 * (r + i) + c + i for i in range(long)]))
    for k in range(-5, 6):
        r, c, long = 1 + max(0, -k), 8 - max(0, k), 8 - abs(k)
        out.append((('Q' if k <= 0 else 'W') + str(abs(k)), f'T_A{abs(k)}', [16 * (r + i) + c - i for i in range(long)]))
    return out


def turn():
    out = ["""; ============================================================
;  What to do when a square changes. Made by tools/build_reversi.py, and taken in by reversi.asm.
;
;  THE NUMBER OF A SQUARE IS THE ADDRESS OF ITS CODE. DISP jumps by one byte of RAM: that byte is the low half of
;  the address, and its last five bits are the page. STK holds the squares that are to be turned, and so
;  "DISP" with MAR on STK goes straight to the code of the square itself. d3 is $34, and its code is at $1434.
;
;  Each piece adds to the rows that go through its square what the square counts there. The four or fewer additions
;  need no loop and no table, for the piece is only ever for this one square. Then it puts the disc on BOARD.
;  D1 to D81 and COL were set before (TURN), so the same code turns a disc to X, to O, and back again.
; ============================================================"""]
    names = {0: 'D1', 1: 'D3', 2: 'D9', 3: 'D27', 4: 'D81', 5: 'D1', 6: 'D3', 7: 'D9'}
    for s in SQUARES:
        out.append(f"        PLACE ${s:02X}               ; {'abcdefgh'[s % 16 - 1]}{s // 16}")
        out.append(f'SQ{s:02X}:')
        for name, _, squares in lines():
            if s in squares:
                at = squares.index(s)
                out += [f'        LDA {names[at]}', f"        ADDS {name}{'+1' if at > 4 else ''}"]
        out += ['        LDA COL', f'        LML #${s:02X},#BOARD', '        STA M+', '        JMP TURNED']
    open(os.path.join(HERE, 'turn.asm'), 'w').write('\n'.join(out) + '\n')


# ---- the tables. Training has 0 for an empty square, 1 for X and 2 for O. The ROM has 1, 2 and 0
LENGTHS = [8, 8, 8, 8, 8, 7, 6, 5, 4, 3]
NAMES = ['T_R1', 'T_R2', 'T_R3', 'T_R4', 'T_A0', 'T_A1', 'T_A2', 'T_A3', 'T_A4', 'T_A5']


def digits(x, long):
    out = []
    for _ in range(long):
        out.append(x % 3)
        x //= 3
    return out


def number(ds):
    return sum(d * 3 ** i for i, d in enumerate(ds))


def firsts(kind):
    """The patterns of a kind of row that the ROM holds, in their order."""
    long = LENGTHS[kind]
    for x in range(3 ** long):
        ds = digits(x, long)
        if kind in (3, 4) and 1 in ds[3:5]:             # the four squares in the middle are never empty
            continue
        back = number(ds[::-1])
        if x <= min(back, 3 ** long - 1 - x, 3 ** long - 1 - back):
            yield x, ds


def rows(path):
    """WEIGHTS has 10 x 6,561 numbers in discs, and then how often each pattern came up in the games that they were learned from."""
    data = open(path, 'rb').read()
    both = struct.unpack(f'<{len(data) // 4}f', data)
    weight, often = both[:65610], both[65610:]
    fives, steps = [], []
    for kind, long in enumerate(LENGTHS):
        at = [kind * 6561 + number([(2, 0, 1)[d] for d in ds]) for _, ds in firsts(kind)]
        def tried(step):
            """How far off are the numbers with this step? One that comes up often counts more."""
            worth = [(q, (abs(q) * step >> 1) / (4 if q > 0 else -4)) for q in range(-15, 16)]          # in discs, as UNP works it out
            best = [min((abs(w - weight[i]), q) for q, w in worth) for i in at]
            return sum(off * off * (often[i] + 1) for (off, _), i in zip(best, at)), step, [q for _, q in best]
        _, step, q = min(tried(step) for step in range(1, 9))
        fives += [v + 16 for v in q]
        steps.append(step)
    while len(fives) % 3:
        fives.append(16)
    packed = []
    for a, b, c in zip(*[iter(fives)] * 3):
        packed += [a << 3 | b >> 2, (b & 3) << 6 | c]
    out = [f"""; ============================================================
;  What each row of squares is worth. Made by tools/build_reversi.py from what tools/reversi_train.c found, and taken
;  in by reversi.asm. {len(fives):,} numbers of five bits, three in two bytes, and UNPACK there says in which order.
; ============================================================
{chr(10).join(f'S_{i}     = {step}             ; the step of table {NAMES[i]}, in eighths of a disc' for i, step in enumerate(steps))}
        MACRO ROWS"""]
    out += ['        BYTES ' + ','.join(map(str, packed[i:i + 24])) for i in range(0, len(packed), 24)]
    out += ['        STI #0', '        ENDM']
    open(os.path.join(HERE, 'rows.asm'), 'w').write('\n'.join(out) + '\n')
    print(f'{len(packed)} bytes, steps {steps}')


if __name__ == '__main__':
    turn() if sys.argv[1] == 'turn' else rows(sys.argv[2])
