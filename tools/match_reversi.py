#!/usr/bin/env python3
"""Matches of Reversi's ROM, on the model: which of two is the stronger?

    python3 tools/match_reversi.py FOLDER [--seconds 1] [--openings 24]     this ROM against the one in FOLDER (its reversi.bin and reversi.json)
    python3 tools/match_reversi.py --clone ../B8Script [--seconds 2]        against B8Script's REVERSI, which looks five moves ahead each time

Each opening is eight moves at random, and is played twice, so that each side has it once. Nobody thinks on the other's time here: that
would only make both of them stronger. The machines run at the same speed, so `seconds` are VMH11's.
"""
import argparse
import ctypes
import math
import multiprocessing
import os
import random
import subprocess
import sys

from harness_games import CLOCK, ROOT, Machine
from test_reversi import Game, O, SQUARES, X


class Rom:
    def __init__(self, folder, seconds, second=''):
        self.m = Machine('reversi', folder=folder, second=second)
        assert self.m.until('THINK', most=5 * CLOCK) > 0
        ticks = int(seconds * CLOCK / 16384)
        at = self.m.s['TIMES'] << 8
        self.m.ram[at + 2], self.m.ram[at + 3] = ticks & 255, ticks >> 8
        self.m.set('LEVEL', 1)
        self.depths = []

    def begin(self, seed):
        self.m.set('SEED', seed)

    def move(self, game):
        m = self.m
        at = m.s['HIST'] << 8
        m.ram[at:at + len(game.moves)] = game.moves
        m.set('HN', len(game.moves))
        m.set('YOU', X + O - game.side)
        for name in ('FULL', 'BESTM', 'TM', 'TH', 'AUTO', 'STATE'):
            m.set(name, 0)
        m.jump('TURNUP')
        assert m.until('MYMOVE') > 0
        self.depths.append((game.count(0), m.cell('FULL')))
        return m.cell('BESTM')


class Guest:
    """B8Script's own, started afresh for each move. Its bytes are named in games/REVERSI.TXT."""
    NAMES = {0: 0, X: 1, O: 2}

    def __init__(self, clone, number):
        core = os.path.join(clone, 'B8Script-interpreters', 'c', 'src')
        path = os.path.join(ROOT, 'build', f'b8s_guest_{os.getpid()}_{number}.so')
        subprocess.run(['cc', '-O2', '-shared', '-fPIC', '-DCHECKED=0', '-I' + core, '-o', path, os.path.join(ROOT, 'tools', 'b8s_guest.c'), os.path.join(core, 'b8s.c')], check=True)
        self.lib = ctypes.CDLL(path)
        os.remove(path)
        self.lib.bg_memory.restype = self.lib.bg_out.restype = ctypes.c_void_p
        self.lib.bg_out_len.restype = ctypes.c_size_t
        self.lib.bg_go.argtypes = [ctypes.c_char_p, ctypes.c_int, ctypes.c_long]
        self.program = open(os.path.join(clone, 'games', 'REVERSI.B8S'), 'rb').read()

    def begin(self, seed):
        self.seed = seed

    def cell(self, letter):
        at = 0x100 + 2 * (ord(letter) - 0x41)
        return self.memory[at] | self.memory[at + 1] << 8

    def move(self, game):
        """It looks for an answer to each move that the other side can make. So: the position before the last move, all the time it
        wants, and then that move is typed."""
        if game.moves[-1] == 1:                 # the other side passed. Then its program goes on by a road of its own, one move deep:
            return self.without(game)           #   it gets three here
        before = Game()
        for s in game.moves[:-1]:
            before.play(s)
        self.lib.bg_start(self.program, len(self.program))
        self.memory = (ctypes.c_uint8 * 65536).from_address(self.lib.bg_memory())
        self.lib.bg_go(b'x', 1, self.seed % 50)
        self.lib.bg_go(b'y' if before.side == X else b'n', 1, 0)        # ("do you want to go first?" As O, it has made a move now)
        b = self.cell('b')
        for s in SQUARES:
            self.memory[b + s // 16 * 10 + s % 16] = self.NAMES[before.board[s]]
        self.search(before)
        while self.memory[self.cell('e') + 460] != 2:       # it is ready when it has looked five moves deep
            self.lib.bg_go(b'', 0, 20000)
        last = game.moves[-1]
        self.lib.bg_go(('abcdefgh'[last % 16 - 1] + str(last // 16)).encode(), 2, 0)
        out = ctypes.string_at(self.lib.bg_out(), self.lib.bg_out_len())
        at = out.index(b'I play ') + 7
        return (out[at] | 32) - 0x60 + (out[at + 1] - 0x30) * 16

    def search(self, game):
        """What its word Q does: the search's block for this position, with the other side at the root."""
        e, b = self.cell('e'), self.cell('b')
        m = self.memory

        def put(at, v):
            m[e + at], m[e + at + 1] = v & 255, v >> 8 & 255
        for i in range(100):
            m[e + i], m[e + 360 + i] = m[b + i], 0
        for i in range(24):
            m[e + 888 + i] = 0
        side = {1: 1, 2: -1}
        put(490, sum(side.get(m[b + i], 0) * m[e + 100 + i] for i in range(11, 89)))
        put(492, sum(side.get(m[b + i], 0) for i in range(11, 89)))
        m[e + 460] = m[e + 461] = m[e + 468] = 1
        m[e + 480], m[e + 481], m[e + 488], m[e + 489], m[e + 496], m[e + 497] = self.NAMES[game.side], 0, 0, 0, 2, 0
        for at, v in ((466, e + 498), (482, -32000), (484, 32000), (486, -32000), (494, e + 606), (464, e + 606), (462, e + 480)):
            put(at, v)

    def without(self, game):
        weight = lambda s: 100 if s in (0x11, 0x18, 0x81, 0x88) else 10 if s // 16 in (1, 8) or s % 16 in (1, 8) else 1

        def worth(g, depth):
            moves = g.legal()
            if g.over():
                return 1000 * (g.count(g.side) - g.count(X + O - g.side)), None
            if not depth:
                return sum(weight(s) * ((v == g.side) - (v == X + O - g.side)) for s, v in g.board.items()), None
            best = (-10 ** 9, None)
            for s in moves or [1]:
                after = Game()
                after.board, after.side = dict(g.board), g.side
                after.play(s)
                best = max(best, (-worth(after, depth - 1)[0], s))
            return best
        return worth(game, 3)[1]


def play(first, second, opening, seed):
    """Discs of `first` less those of `second`. first is X."""
    game = Game()
    for s in opening:
        game.play(s)
    players = {X: first, O: second}
    for p in players.values():
        p.begin(seed)
    while not game.over():
        if not game.legal():
            game.play(1)
            continue
        s = players[game.side].move(game)
        assert s in game.legal(), (players[game.side], game.moves, s)
        game.play(s)
    return game.count(X) - game.count(O)


def some(job):
    args, numbers = job
    one = Rom(None, args.seconds)
    other = Guest(args.clone, numbers[0]) if args.clone else Rom(args.folder, args.seconds, 'other')
    results = []
    for n in numbers:
        rng = random.Random(n + args.seed * 1000)
        opening = Game().random_play(rng, 8).moves
        results += [play(one, other, opening, n % 256), -play(other, one, opening, n % 256)]
    return results, one.depths, getattr(other, 'depths', [])


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('folder', nargs='?')
    parser.add_argument('--clone')
    parser.add_argument('--seconds', type=float, default=1)
    parser.add_argument('--openings', type=int, default=24)
    parser.add_argument('--seed', type=int, default=0)
    args = parser.parse_args()
    Machine('reversi')                          # (compile what has to be compiled, once)
    parts = os.cpu_count()
    jobs = [(args, list(range(i, args.openings, parts))) for i in range(parts) if i < args.openings]
    results, depths = [], [[], []]
    with multiprocessing.Pool(parts) as pool:
        for got, a, b in pool.imap_unordered(some, jobs):
            results += got
            depths[0] += a
            depths[1] += b
    n = len(results)
    won, lost = sum(r > 0 for r in results), sum(r < 0 for r in results)
    part = (won + (n - won - lost) / 2) / n
    off = math.sqrt(sum(((r > 0) + (r == 0) / 2 - part) ** 2 for r in results)) / n
    elo = lambda p: -400 * math.log10(1 / min(max(p, .002), .998) - 1)
    print(f'{n} games: {won} won, {n - won - lost} drawn, {lost} lost: {part * 100:.1f}%, {elo(part):+.0f} Elo ({elo(part - off):+.0f} to {elo(part + off):+.0f}). {sum(results) / n:+.1f} discs a game')
    for who, d in zip(('this one', 'the other'), depths):
        middle = [x for empty, x in d if 25 <= empty <= 45 and x < 100]
        if middle:
            print(f'{who}: depth {sum(middle) / len(middle):.2f} in the middle of the game')


if __name__ == '__main__':
    sys.exit(main())
