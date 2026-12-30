#!/usr/bin/env python3
"""Write the two parts of the ROM of chess that a program has to write: banks/games/chess/numbers.asm and book.asm.

    python3 tools/build_chess.py numbers WEIGHTS        what a piece is worth on each square, and what the pawns' faults cost: out of the file that
                                                        tools/chess_train.c wrote
    python3 tools/build_chess.py book                   the openings below (needs python-chess, which finds typing errors)
"""
import os
import re
import struct
import sys

import places

HERE = places.folder('chess')
KINDS = 'PNBRQK'
TERMS = ('doubled alone beside passed1 passed2 passed3 passed4 passed5 passed6 passed7 passed8 free bishops open half shelter1 shelter2 bare '
         'ourking theirking mobn mobb mobr mobq move ourone theirone').split()

# ---- the openings: what everybody knows who has played for a while. A line goes on where the one before it has the same moves
LINES = """
e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7 Re1 b5 Bb3 d6 c3 O-O
e4 e5 Nf3 Nc6 Bb5 Nf6 O-O Nxe4 d4
e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d3 d6
e4 e5 Nf3 Nc6 Bc4 Nf6 d3 Bc5
e4 e5 Nf3 Nc6 d4 exd4 Nxd4 Nf6 Nxc6 bxc6
e4 e5 Nf3 Nf6 Nxe5 d6 Nf3 Nxe4 d4 d5 Bd3
e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6 Be2 e5
e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 g6 Be3 Bg7
e4 c5 Nf3 Nc6 d4 cxd4 Nxd4 Nf6 Nc3 d6
e4 c5 Nf3 e6 d4 cxd4 Nxd4 Nc6 Nc3
e4 c5 c3 Nf6 e5 Nd5 d4 cxd4
e4 e6 d4 d5 Nc3 Nf6 Bg5 Be7 e5 Nfd7
e4 e6 d4 d5 e5 c5 c3 Nc6 Nf3
e4 e6 d4 d5 exd5 exd5 Nf3 Nf6
e4 c6 d4 d5 Nc3 dxe4 Nxe4 Bf5 Ng3 Bg6
e4 c6 d4 d5 e5 Bf5 Nf3 e6
e4 d5 exd5 Qxd5 Nc3 Qa5 d4 Nf6
e4 d6 d4 Nf6 Nc3 g6 Nf3 Bg7
d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7 e3 O-O Nf3
d4 d5 c4 c6 Nf3 Nf6 Nc3 dxc4 a4 Bf5
d4 d5 c4 dxc4 Nf3 Nf6 e3 e6 Bxc4 c5
d4 d5 Nf3 Nf6 c4
d4 Nf6 c4 e6 Nc3 Bb4 e3 O-O Bd3 d5
d4 Nf6 c4 e6 Nf3 b6 g3 Bb7 Bg2 Be7
d4 Nf6 c4 g6 Nc3 Bg7 e4 d6 Nf3 O-O Be2 e5
d4 Nf6 c4 g6 Nc3 d5 cxd5 Nxd5
c4 e5 Nc3 Nf6 Nf3 Nc6
c4 Nf6 Nc3 e6 e4
Nf3 d5 g3 Nf6 Bg2
Nf3 Nf6 c4 g6
"""


def book():
    import chess
    square = lambda s: 0x20 + 16 * (s >> 3) + (s & 7)
    out, before, moves = [], [], 0
    rows = []
    for text in LINES.strip().split('\n'):
        board, line = chess.Board(), []
        for san in text.split():
            line.append(board.push_san(san))
        same = 0
        while same < min(len(before), len(line)) and before[same] == line[same]:
            same += 1
        assert same < len(line), text
        row = [str(same + 1)] if before else []
        board = chess.Board()
        names = []
        for k, m in enumerate(line):
            san = board.san(m)
            board.push(m)
            if k >= same:
                row += [f'${square(m.from_square):02X}', f'${square(m.to_square):02X}']
                names.append(san)
                moves += 1
        rows.append((row, ' '.join(names)))
        before = line
    text = ['; Made by tools/build_chess.py book, out of the lines in it, and taken in by chess.asm. Each move is two squares, from and to. A number below $20 is no',
            ';   square: it says that the next move is that one of the game, counted from 1, and that all before it are as in the line above',
            '        MACRO LINES']
    for row, names in rows:
        text.append(f'        BYTES {",".join(row)}'.ljust(110) + f'; {names}')
    text += ['        STI #0', '        ENDM']
    open(os.path.join(HERE, 'book.asm'), 'w').write('\n'.join(text) + '\n')
    size = sum(len(r) for r, _ in rows) + 1
    print(f'{len(rows)} lines, {moves} moves, {size} bytes of RAM and {2 * size} of ROM')


def numbers(path):
    """Each number is there for the middle of the game and for its end. In the ROM a piece's number on a square is a byte, 128 more than it is, and beside what
    the piece is worth at all (V_N and so on). So V_... is chosen in the middle of its numbers, and none is more than 127 away."""
    data = open(path, 'rb').read()
    count = 6 * 32 + len(TERMS)
    assert len(data) == 8 * count
    flat = struct.unpack(f'<{2 * count}f', data)
    end, middle = flat[0::2], flat[1::2]
    byte = lambda x: max(0, min(255, round(x) + 128))
    out = ['; Made by tools/build_chess.py numbers, from what tools/chess_train.c has learned, and taken in by chess.asm.']
    parts = {'MIDDLES': [], 'ENDINGS': []}
    for k, kind in enumerate(KINDS):
        both = [x for half in (middle, end) for x in half[32 * k + (4 if kind == 'P' else 0):32 * k + (28 if kind == 'P' else 32)]]
        base = 0 if kind == 'K' else round((max(both) + min(both)) / 2)
        far = max(abs(x - base) for x in both)
        if far > 127:
            print(f'{kind}: a number is {far:.0f} away from {base}, and is cut off')
        out.append(f'V_{kind}     = {base}')
        for name, half in (('MIDDLES', middle), ('ENDINGS', end)):
            for r in range(8):
                row = half[32 * k + 4 * r:32 * k + 4 * r + 4]
                parts[name].append((', '.join(f'{byte(x - base) if kind != "P" or 0 < r < 7 else 128}' for x in row).replace(' ', ''),
                                    f'{kind}, the files a to d, from the first rank up' if not r else ''))
    for name, half in (('MIDDLES', middle), ('ENDINGS', end)):
        term = lambda name: half[192 + TERMS.index(name)]
        for some in (TERMS[:3], TERMS[3:11]):
            parts[name].append((','.join(str(byte(term(t))) for t in some), ' '.join(some)))
        parts[name].append((','.join(str(byte(term('ourone') * d)) for d in range(8)), 'how far my king is from my passed pawn,'))
        parts[name].append((','.join(str(max(0, min(255, round(term('theirone') * d) + 48))) for d in range(8)), '  and how far the other one is'))
    for name, rows in parts.items():
        out.append(f'        MACRO {name}')
        out += [f'        BYTES {row}'.ljust(40) + (f'; {text}' if text else '') for row, text in rows]
        out.append('        ENDM')
    open(os.path.join(HERE, 'numbers.asm'), 'w').write('\n'.join(line.rstrip() for line in out) + '\n')


if __name__ == '__main__':
    if sys.argv[1:] == ['book']:
        book()
    elif len(sys.argv) == 3 and sys.argv[1] == 'numbers':
        numbers(sys.argv[2])
    else:
        sys.exit(__doc__)
