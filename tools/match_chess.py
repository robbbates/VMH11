#!/usr/bin/env python3
"""Matches of the ROM of chess, on the model: which of two is the stronger?

    python3 tools/match_chess.py FOLDER                 this ROM against the one in FOLDER (its chess.bin and chess.json)
    python3 tools/match_chess.py --clone ../B8Script    against B8Script's CHESS at its best level, on its own C interpreter
    python3 tools/match_chess.py --apple                against Microchess at its best level, in ROM bank 11
    python3 tools/match_chess.py --stockfish ELO        against Stockfish, told to play at about that number (1320 and up), a tenth of a second a move
           [--seconds 1] [--openings 50] [--seed 0] [--off BITS]
                                                        BITS: ideas of the search that the other one has to do without (USE in chess.asm)

Each opening is six moves at random that leave the game about even, and is played twice, so that each side has it once. Nobody thinks on the other's
time here: that would only make both of them stronger. `seconds` are VMH11's.
"""
import argparse
import math
import multiprocessing
import os
import random
import sys

import chess
import chess.engine
from harness_games import CLOCK, Machine
from test_chess import BLACK, WHITE, add, put, unpack


class Rom:
    def __init__(self, folder, seconds, second='', off=0):
        self.m = Machine('chess', folder=folder, second=second)
        assert self.m.until('THINK', most=5 * CLOCK) > 0
        ticks = int(seconds * CLOCK / 16384)
        at = self.m.s['TIMES'] << 8
        self.m.ram[at + 2], self.m.ram[at + 3] = ticks & 255, ticks >> 8
        self.m.set('LEVEL', 1)
        self.off = off
        self.depths = []
        self.score = None

    def begin(self, board, seed):
        m = self.m
        self.first = board.copy()
        put(m, board)
        m.set('USE', 255 ^ self.off)
        m.call('FORGET')
        self.played = 0

    def move(self, board):
        m = self.m
        n = 1 if self.played else len(board.move_stack)
        for x in board.move_stack[len(board.move_stack) - n:]:      # (its own last move is in its list already)
            add(m, x)
        m.set('YOU', BLACK if board.turn else WHITE)
        for name in ('FULL', 'BESTF', 'TM', 'TH', 'AUTO', 'STATE', 'OVER'):
            m.set(name, 0)
        m.jump('TURNUP')
        assert m.until('MYMOVE') > 0
        self.depths.append((len(board.piece_map()), m.cell('FULL')))
        self.score = m.cell('ROOTL') + 256 * m.cell('ROOTH') - 0x8000
        best = unpack(board, m.cell('BESTF'), m.cell('BESTT'))
        assert m.until('FRESH') > 0                                 # it writes its move on the screen, and into its list
        self.played = 1
        return best


class Stockfish:
    def __init__(self, elo):
        self.engine = chess.engine.SimpleEngine.popen_uci('/usr/games/stockfish')
        self.engine.configure({'UCI_LimitStrength': True, 'UCI_Elo': elo, 'Threads': 1})

    def begin(self, board, seed):
        pass

    def move(self, board):
        return self.engine.play(board, chess.engine.Limit(time=.1)).move


def opening(rng):
    """Six half moves that a sane player might make: no piece is lost for nothing at a glance."""
    while True:
        board = chess.Board()
        for _ in range(6):
            board.push(rng.choice(list(board.legal_moves)))
        if board.is_game_over() or board.is_check():
            continue
        if any(board.is_capture(x) and (not board.is_attacked_by(not board.turn, x.to_square) or
               board.piece_type_at(x.to_square) and board.piece_type_at(x.to_square) > board.piece_type_at(x.from_square)) for x in board.legal_moves):
            continue
        return board


def play(first, second, start, seed):
    """1 if `first` wins, who is White, 0 a draw, -1. A game that is clearly won for both is not played to its end."""
    board = chess.Board(start.fen())
    players = {True: first, False: second}
    for p in players.values():
        p.begin(board, seed)
    sure = 0
    while True:
        end = board.outcome(claim_draw=True)
        if end:
            return 0 if end.winner is None else 1 if end.winner else -1
        if len(board.move_stack) > 300:
            return 0
        p = players[board.turn]
        move = p.move(board)
        if move is None:                    # it gives up
            return -1 if board.turn else 1
        assert move in board.legal_moves, (board.fen(), move, p)
        score = getattr(p, 'score', None)
        if score is not None:
            score = score if board.turn else -score
            sure = sure + 1 if sure >= 0 and score > 900 else sure - 1 if sure <= 0 and score < -900 else 0
            if abs(sure) >= 8:
                return 1 if sure > 0 else -1
        board.push(move)


def some(job):
    args, numbers = job
    one = Rom(None, args.seconds)
    if args.stockfish:
        other = Stockfish(args.stockfish)
    elif args.clone or args.apple:
        import match_chess_others as others
        other = others.Guest(args.clone, numbers[0]) if args.clone else others.Microchess()
    else:
        other = Rom(args.folder, args.seconds, 'other', args.off)
    results = []
    for n in numbers:
        rng = random.Random(n + args.seed * 1000)
        start = opening(rng)
        results += [play(one, other, start, n % 256), -play(other, one, start, n % 256)]
    if args.stockfish:
        other.engine.quit()
    return results, one.depths, getattr(other, 'depths', [])


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('folder', nargs='?')
    parser.add_argument('--clone')
    parser.add_argument('--apple', action='store_true')
    parser.add_argument('--stockfish', type=int)
    parser.add_argument('--seconds', type=float, default=1)
    parser.add_argument('--openings', type=int, default=50)
    parser.add_argument('--seed', type=int, default=0)
    parser.add_argument('--off', type=int, default=0)
    args = parser.parse_args()
    Machine('chess')                            # (compile what has to be compiled, once)
    parts = os.cpu_count()
    size = max(1, args.openings // (parts * 4))
    jobs = [(args, list(range(i, min(i + size, args.openings)))) for i in range(0, args.openings, size)]
    results, depths = [], [[], []]
    with multiprocessing.Pool(parts) as pool:
        for got, a, b in pool.imap_unordered(some, jobs):
            results += got
            depths[0] += a
            depths[1] += b
    n = len(results)
    won, lost = sum(r > 0 for r in results), sum(r < 0 for r in results)
    part = (won + (n - won - lost) / 2) / n
    off = math.sqrt(sum(((r + 1) / 2 - part) ** 2 for r in results)) / n
    elo = lambda p: -400 * math.log10(1 / min(max(p, .002), .998) - 1)
    print(f'{n} games: {won} won, {n - won - lost} drawn, {lost} lost: {part * 100:.1f}%, {elo(part):+.0f} Elo ({elo(part - off):+.0f} to {elo(part + off):+.0f})')
    for who, d in zip(('this one', 'the other'), depths):
        middle = [x for pieces, x in d if 12 <= pieces <= 28 and x < 60]
        if middle:
            print(f'{who}: depth {sum(middle) / len(middle):.2f} in the middle of the game')


if __name__ == '__main__':
    sys.exit(main())
