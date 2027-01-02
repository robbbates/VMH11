"""The other programs that tools/match_chess.py plays against, each a class with begin(board, seed) and move(board). Nothing of B8Script's is
in this repository: its game and its interpreter come from a clone. Microchess is (docs/apple1.md says why)."""
import ctypes
import os
import re
import subprocess

import chess
from harness_games import CLOCK, ROOT, Machine


class Guest:
    """B8Script's CHESS at its best level, 3: three moves deep, and then captures. It is started afresh for each move. The program has the first
    position as a string in the manner of a FEN: here stands the one that it is to find a move for."""
    FIRST = b'rnbqkbnr.pppppppp.8.8.8.8.PPPPPPPP.RNBQKBNR w KQkq -'

    def __init__(self, clone, number):
        core = os.path.join(clone, 'B8Script-interpreters', 'c', 'src')
        path = os.path.join(ROOT, 'build', f'b8s_guest_{os.getpid()}_{number}.so')
        subprocess.run(['cc', '-O2', '-shared', '-fPIC', '-DCHECKED=0', '-I' + core, '-o', path, os.path.join(ROOT, 'tools', 'b8s_guest.c'),
                        os.path.join(core, 'b8s.c')], check=True)
        self.lib = ctypes.CDLL(path)
        os.remove(path)
        self.lib.bg_out.restype = ctypes.c_void_p
        self.lib.bg_out_len.restype = ctypes.c_size_t
        self.lib.bg_go.argtypes = [ctypes.c_char_p, ctypes.c_int, ctypes.c_long]
        self.program = open(os.path.join(clone, 'games', 'CHESS.B8S'), 'rb').read()
        assert self.program.count(self.FIRST) == 1

    def begin(self, board, seed):
        pass

    def move(self, board):
        where, side, castle, ep = board.fen(en_passant='legal').split()[:4]
        program = self.program.replace(self.FIRST, f'{where.replace("/", ".")} {side} {castle} {ep}'.encode())
        self.lib.bg_start(program, len(program))
        self.lib.bg_go(b'n' if board.turn else b'y', 1, 0)          # do you want White? No: White is to move, and that is its own
        self.lib.bg_go(b'3', 1, 0)
        out = ctypes.string_at(self.lib.bg_out(), self.lib.bg_out_len())
        at = out.index(b'I play ') + 7
        move = chess.Move.from_uci(out[at:at + 4].decode())
        if board.piece_type_at(move.from_square) == chess.PAWN and chess.square_rank(move.to_square) in (0, 7):
            move.promotion = chess.QUEEN
        return move


class Microchess:
    """Peter Jennings's program of 1976 at its best level, on the 6502 of ROM bank 11. It thinks for about a minute of VMH11's time a move. It gets each
    position into its own board: 32 bytes from $50, a square for each piece, $CC for one that was taken. The first 16 are its own, king, queen, rooks, bishops,
    knights, pawns, and it sees its own first rank as 0 and the h file as 0 if it is White.

    It knows no castling, no taking in passing and no pawn that becomes something. So those are done for it: a pawn that it moves to the last rank becomes a
    queen here, and in its board a second queen stands where a rook, a bishop or a knight is missing."""
    PLACES = {chess.KING: [0], chess.QUEEN: [1, 2, 3, 4, 5, 6, 7], chess.ROOK: [2, 3, 1], chess.BISHOP: [4, 5], chess.KNIGHT: [6, 7], chess.PAWN: list(range(8, 16))}

    def __init__(self):
        self.said = b''
        self.m = m = Machine('6502', folder=os.path.join(ROOT, 'banks', 'computers', '6502'), second='guest')       # (a second machine beside the ROM of chess)
        m.show = self.show                                  # (it does not use the codes of a terminal)
        m.steps(CLOCK)
        m.key('1')                                          # the menu: an Apple 1
        m.steps(CLOCK)
        data = open(os.path.join(ROOT, 'banks', 'computers', '6502', 'software', 'apple1', 'files', 'CHESS.A1'), 'rb').read()
        first = data[0] | data[1] << 8
        for i, x in enumerate(data[4:]):
            m.ram[first + i] = x
        m.key('1000R\r')
        self.wait()
        m.key('C')
        self.wait()

    def show(self):
        n = self.m.lib.gb_out_len()
        self.said += ctypes.string_at(self.m.lib.gb_out(), n) if n else b''
        self.m.lib.gb_out_clear()

    def wait(self):
        for _ in range(2000):
            self.m.steps(CLOCK // 4)
            if re.search(rb'07\s+\w\w \w\w \w\w\s+\?$', self.said):
                self.said = b''
                return
        raise AssertionError(f'Microchess does not come back: {self.said[-300:]}')

    def begin(self, board, seed):
        pass

    def move(self, board):
        ours = lambda s: (chess.square_rank(s) << 4 | 7 - chess.square_file(s)) if board.turn else 0x77 - (chess.square_rank(s) << 4 | 7 - chess.square_file(s))
        cells = [0xCC] * 32
        for kind in (chess.KING, chess.ROOK, chess.BISHOP, chess.KNIGHT, chess.PAWN, chess.QUEEN):      # (queens last: they take what is free)
            for side in (board.turn, not board.turn):
                for s in board.pieces(kind, side):
                    free = [p for p in self.PLACES[kind] if cells[p + 16 * (side != board.turn)] == 0xCC]
                    if free:
                        cells[free[0] + 16 * (side != board.turn)] = ours(s)
        for i, x in enumerate(cells):
            self.m.ram[0x50 + i] = x
        self.m.ram[0xDC] = 0xFF                             # no opening out of its book
        self.m.key('P')
        self.wait()
        after = list(self.m.ram[0x50:0x70])
        moved = [i for i in range(16) if after[i] != cells[i]]
        if len(moved) != 1:
            return None                                     # it gives up
        square = {ours(s): s for s in chess.SQUARES}
        move = chess.Move(square[cells[moved[0]]], square[after[moved[0]]])
        if board.piece_type_at(move.from_square) == chess.PAWN and chess.square_rank(move.to_square) in (0, 7):
            move.promotion = chess.QUEEN
        return move
