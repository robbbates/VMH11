#!/usr/bin/env python3
"""Test Reversi, ROM bank 19, against a plain Reversi written here and a plain search in C (tools/reversi_ref.c).

    python3 tools/test_reversi.py [PART ...] [--seed N]

    rules       positions of random games by the thousand: which discs does each square turn, what are the rows' numbers, the
                keys, the chain of empty squares, after a move and after taking it back
    tables      what UNPACK makes of rows.asm, and what EVAL makes of a position
    search      the score of a search with everything on, against plain alpha-beta with the same evaluation, and the end of
                the game against plain counting
    keys        a key at thousands of moments: how long until it shows, and is the search afterwards as if it had not come?
    games       whole games over the serial line, at the first level: every move is a move, the screen is what it should be, and the
                result is right
    commands    take back, change sides, marks, give up, levels, passes, junk
"""
import argparse
import ctypes
import os
import random
import subprocess

import build_reversi
from harness_games import CLOCK, ROOT, Machine

X, O = 0x40, 0x80
SQUARES = [16 * r + c for r in range(1, 9) for c in range(1, 9)]
WAYS = [-17, -16, -15, -1, 1, 15, 16, 17]
name = lambda s: 'abcdefgh'[s % 16 - 1] + str(s // 16)


# ---------------------------------------------------------------- the plain Reversi
class Game:
    def __init__(self):
        self.board = {s: 0 for s in SQUARES}
        self.board[0x44] = self.board[0x55] = O
        self.board[0x45] = self.board[0x54] = X
        self.side, self.moves = X, []

    def turned(self, s, side):
        out = []
        if self.board.get(s) != 0:
            return out
        for way in WAYS:
            run, at = [], s + way
            while self.board.get(at) == X + O - side:
                run.append(at)
                at += way
            if run and self.board.get(at) == side:
                out += run
        return out

    def legal(self, side=None):
        return [s for s in SQUARES if self.turned(s, side or self.side)]

    def play(self, s):
        """s = 1 is a pass, as in the ROM's HIST."""
        self.moves.append(s)
        if s != 1:
            for t in self.turned(s, self.side) + [s]:
                self.board[t] = self.side
        self.side = X + O - self.side

    def over(self):
        return not self.legal(X) and not self.legal(O)

    def count(self, side):
        return sum(v == side for v in self.board.values())

    def random_play(self, rng, n):
        for _ in range(n):
            if self.over():
                break
            moves = self.legal()
            self.play(rng.choice(moves) if moves else 1)
        return self


def fresh(seed=1):
    m = Machine('reversi', seed)
    assert m.until('THINK', most=5 * CLOCK) > 0, m.terminal.text()
    return m


def setup(m, game):
    """The ROM sets up this game by itself, from its moves."""
    at = m.s['HIST'] << 8
    m.ram[at:at + len(game.moves)] = game.moves
    m.set('HN', len(game.moves))
    m.call('SETUP')


def rows_of(board):
    count = {O: 0, 0: 1, X: 2}
    return {row: sum(count[board[s]] * 3 ** i for i, s in enumerate(squares)) for row, _, squares in build_reversi.lines()}


def state(m):
    """What a move changes: the board, the rows, the chain. The rows as numbers."""
    board = {s: m.ram[(m.s['BOARD'] << 8) + s] for s in SQUARES}
    rows = {}
    for row, table, squares in build_reversi.lines():
        n = m.cell(row)
        if len(squares) > 5:
            n += 243 * (m.ram[0xFE00 + m.s[row] + 1] - m.s[table])
        rows[row] = n
    chain, at = [], 0
    while True:
        at = m.ram[(m.s['NEXT'] << 8) + at]
        if not at or len(chain) > 64:
            break
        chain.append(at)
    back, at = [], 0
    while True:
        at = m.ram[(m.s['PREV'] << 8) + at]
        if not at or len(back) > 64:
            break
        back.append(at)
    return board, rows, chain, back[::-1]


# ---------------------------------------------------------------- the parts
def rules(seed, n=1500):
    rng = random.Random(seed)
    m = fresh(seed)
    keys = {}
    for i in range(n):
        g = Game().random_play(rng, rng.randrange(61))
        setup(m, g)
        board, rows, chain, back = state(m)
        assert board == g.board and m.cell('ME') == g.side, (g.moves, m.cell('ME'))
        assert rows == rows_of(g.board), (g.moves, {r: (rows[r], n) for r, n in rows_of(g.board).items() if rows[r] != n})
        empty = [s for s in SQUARES if not g.board[s]]
        assert sorted(chain) == empty and chain == back and m.cell('EMPTYN') == len(empty), g.moves
        key = tuple(m.cell(k) for k in ('KEY1', 'KEY2', 'KEY3', 'KEY4'))
        what = tuple(g.board.values()), g.side
        assert keys.setdefault(key, what) == what, 'two positions have the same key'
        m.call('COUNT')
        assert (m.cell('DIFF') + 128) % 256 - 128 == g.count(g.side) - g.count(X + O - g.side)
        for s in SQUARES:
            if g.board[s]:
                continue
            m.set('S', s)
            m.set('LP', 0)
            m.set('LB', 0)
            m.call('FLIPS')
            got = m.page('STK', m.cell('LP'))
            assert sorted(got) == sorted(g.turned(s, g.side)), (g.moves, name(s), got)
        moves = g.legal()
        if not moves:
            continue
        s = rng.choice(moves)
        before = state(m), key
        for name_, value in (('S', s), ('LP', 0), ('LB', 0)):
            m.set(name_, value)
        m.call('FLIPS')
        for r in ('REKEY', 'TURN', 'UNLINK'):
            m.call(r)
        g.play(s)
        board, rows, chain, back = state(m)
        assert board == g.board and rows == rows_of(g.board) and chain == back and s not in chain, (g.moves, name(s))
        after = tuple(m.cell(k) for k in ('KEY1', 'KEY2', 'KEY3', 'KEY4'))
        lp = m.cell('LP')
        m.call('RELINK')
        m.call('UNTURN', back='TURN')
        assert state(m) == before[0], (g.moves, name(s))
        setup(m, g)
        assert after == tuple(m.cell(k) for k in ('KEY1', 'KEY2', 'KEY3', 'KEY4')), 'the key of a move is not the key of the position'
    m.right()
    return f'{n} positions, {len(keys)} keys'


def tables_of():
    """What the tables should hold, worked out from rows.asm alone: quarters of a disc, for X."""
    import re
    text = open(os.path.join(build_reversi.HERE, 'rows.asm')).read()
    steps = [int(x) for x in re.findall(r'^S_\d+ += (\d+)', text, re.M)]
    packed = [int(b) for line in re.findall(r'BYTES ([\d,]+)', text) for b in line.split(',')]
    fives = []
    for a, b in zip(packed[::2], packed[1::2]):
        fives += [a >> 3, (a & 7) << 2 | b >> 6, b & 31]
    out, at = [], 0
    for kind, long in enumerate(build_reversi.LENGTHS):
        table = {}
        for x, ds in build_reversi.firsts(kind):
            q = fives[at] - 16
            at += 1
            v = (abs(q) * steps[kind] >> 1) * (1 if q > 0 else -1)
            back = build_reversi.number(ds[::-1])
            top = 3 ** long - 1
            for y, w in ((x, v), (top - x, -v), (back, v), (top - back, -v)):
                table[y] = w
        out.append(table)
    return out


def tables(seed, n=1500):
    rng = random.Random(seed)
    m = fresh(seed)
    want = tables_of()
    for kind, table in enumerate(want):
        for x, v in table.items():
            got = m.ram[(m.s[build_reversi.NAMES[kind]] << 8) + (x // 243 << 8) + x % 243]
            assert got == v + 64, (build_reversi.NAMES[kind], x, got, v + 64)
    worst = 0
    for i in range(n):
        g = Game().random_play(rng, rng.randrange(61))
        setup(m, g)
        m.set('NOISE', 0)
        steps = m.call('EVAL')
        worst = max(worst, steps)
        total = sum(want[build_reversi.NAMES.index(table)].get(rows_of(g.board)[row], 0) for row, table, _ in build_reversi.lines())
        score = max(2, min(254, 128 + (total + 1 >> 1)))
        if g.side == O:
            score = 256 - score
        assert m.cell('V') == score, (g.moves, total, score, m.cell('V'))
    return f'all patterns, {n} positions, {worst} steps at the most'


def reference():
    """tools/reversi_ref.c, with the tables in it."""
    source, path = os.path.join(ROOT, 'tools', 'reversi_ref.c'), os.path.join(ROOT, 'build', 'reversi_ref.so')
    subprocess.run(['cc', '-O2', '-shared', '-fPIC', '-o', f'{path}.{os.getpid()}', source], check=True)
    os.replace(f'{path}.{os.getpid()}', path)
    lib = ctypes.CDLL(path)
    for kind, table in enumerate(tables_of()):
        lib.ref_table(kind, (ctypes.c_int8 * 6561)(*[table.get(x, 0) for x in range(6561)]))
    for _, table, squares in build_reversi.lines():
        lib.ref_row(build_reversi.NAMES.index(table), len(squares), bytes(squares))
    return lib


def look(m, game, depth, most=600 * CLOCK):
    """One search of the ROM's, from its start to its end. depth 100 and 101 are the end of the game, as in ID."""
    setup(m, game)
    m.set('NOISE', 0)
    m.set('MINE', 0)
    m.set('ID', depth)
    m.set('ROOTV', 128 if depth != 101 else m.cell('ROOTV'))
    was = m.lib.gb_now()
    m.jump('START')
    assert m.until('ROOTED', 'TIMEUP', most=most) >= 0, (game.moves, depth)
    m.steps(30)
    return m.cell('ROOTV'), m.cell('ROOTM'), m.lib.gb_now() - was


def search(seed, n=300):
    rng = random.Random(seed)
    ref = reference()
    m = fresh(seed)
    m.call('FORGET')
    boards = lambda g: bytes(g.board.get(s, 0) for s in range(256))
    said = []
    for depth in 1, 2, 3, 4, 5:
        for i in range(n // depth):
            g = Game().random_play(rng, rng.randrange(8, 56))
            m.call('FORGET')
            for d in range(1, depth + 1):                   # (as THINK does it: each depth with what the last one left)
                v, move, steps = look(m, g, d)
            want = ref.ref_search(boards(g), g.side, depth, 1, 255)
            assert v == want, (g.moves, depth, v, want)
            assert (move in g.legal()) if g.legal() else not move, (g.moves, depth, move)
    said.append(f'{sum(n // d for d in range(1, 6))} searches')
    for i in range(n // 3):
        while True:
            g = Game().random_play(rng, rng.randrange(50, 62))
            if len([s for s in SQUARES if not g.board[s]]) <= 10:
                break
        m.call('FORGET')
        want = ref.ref_search(boards(g), g.side, 60, 1, 255)
        v, move, steps = look(m, g, 100)
        assert (v > 128) == (want > 128) and (v < 128) == (want < 128), (g.moves, v, want)
        if v != 128:
            v, move, steps = look(m, g, 101)
            assert v == want, (g.moves, v, want)
    said.append(f'{n // 3} ends')
    return ', '.join(said)


# ---------------------------------------------------------------- as a person plays it
def screen(m, g, marks=None):
    """Is what the terminal shows this game? marks: the squares with a dot, if that is known."""
    cells = m.terminal.cells
    last = next((s for s in g.moves[::-1] if s != 1), 0)
    for s in SQUARES:
        r, c = 2 * (s // 16), 6 * (s % 16) - 1
        got = [cells[r][c + i] for i in range(5)]
        v = g.board[s]
        want = {X: '~X', O: 'O', 0: '.' if marks is not None and s in marks else ' '}[v]
        if v or marks is not None:
            assert got[2] == want, (g.moves, name(s), got, m.terminal.text())
        if s == last:
            assert got[1][-1] + got[3][-1] == '[]', (name(s), got)
        elif v:
            assert got[1][-1] + got[3][-1] == '  ', (name(s), got)
    text = m.terminal.text().split('\n')
    assert text[6][57:].split() == ['X', str(g.count(X)), 'O', str(g.count(O))], text[6]
    assert text[0] == '' and text[1].startswith('    +-----+') and text[2].startswith('  1 |'), text[:3]
    return text


def history(m):
    """The game's moves. While it thinks on your time it puts one of your moves behind them, for as long as SETUP takes: so this
    waits until that is over."""
    m.until('GO', 'LOOP')
    return list(m.page('HIST', m.cell('HN')))


def follow(m, g):
    """Take in what the ROM did since: its moves and passes, each of which has to be one."""
    hist = history(m)
    assert hist[:len(g.moves)] == g.moves, (g.moves, list(hist))
    for s in hist[len(g.moves):]:
        assert (s in g.legal()) if s != 1 else (not g.legal() and g.legal(X + O - g.side)), (g.moves, s)
        g.play(s)


def settle(m, most=100):
    """Run until it is your turn, or the game is over, and all has been sent."""
    for _ in range(most * 20):
        m.steps(CLOCK // 20)
        if not m.cell('MINE') and m.cell('STATE') in (0, 1) and m.cell('RIN') == m.cell('ROUT'):
            m.steps(CLOCK // 5)
            if not m.cell('MINE'):
                return
    raise AssertionError('it never came to an end:\n' + m.terminal.text())


def games(seed, n=6):
    rng = random.Random(seed)
    m = fresh(seed)
    won = 0
    slowest = 0
    for i in range(n):
        g, you = Game(), X
        if i:
            m.key('n')
            m.steps(CLOCK // 2)
            if m.cell('ASK'):
                m.key('y')
                m.steps(CLOCK // 2)
        if (m.cell('YOU') == X) == bool(i & 1):
            m.key('s')
        you = O if i & 1 else X
        hurry = i % 3 == 2
        while True:
            was = m.lib.gb_now()
            if hurry:
                m.steps(CLOCK // 10)
                m.key(b'\x1b')
            settle(m)
            slowest = max(slowest, m.lib.gb_now() - was)
            follow(m, g)
            assert m.cell('YOU') == you
            if g.over():
                break
            assert g.side == you, g.moves
            screen(m, g, g.legal())
            s = rng.choice(g.legal())
            g.play(s)
            m.key(rng.choice([name(s), name(s).upper()]) + '\r')
        text = screen(m, g, [])
        mine, yours = g.count(X + O - you), g.count(you)
        said = 'The game is over: ' + ('I win.' if mine > yours else 'you win.' if yours > mine else 'a draw.')
        assert text[19] == said, (text[19], said)
        won += mine > yours
    return f'{n} games against somebody who plays anything, {won} won, {slowest / CLOCK:.1f} s for a move and its answer at the most'


def keys(seed, n=2500):
    """The search must not notice that somebody types. What it finds, one depth after the other, is written down once without a key
    and then with keys at all moments: it has to be the same, to the last bit of its clock."""
    rng = random.Random(seed)
    m = fresh(seed)
    m.key('d3\r')
    settle(m)
    worst = done = compared = 0
    for mine in True, False:
        kept = None
        g = Game()
        g.moves = history(m)
        if mine:
            m.key('4s')                                     # it has a minute, on your side now
            m.steps(CLOCK // 10)
        else:
            m.key(b'\x1b')
            settle(m)
        kept = m.keep()

        def trail(count, typing):
            nonlocal worst, done
            out = []
            m.back(kept)

            def go(n):                                      # so many steps, and note each search that ends in them
                end = m.lib.gb_now() + n
                while m.lib.gb_now() < end:
                    if m.until('ROOTED', 'TIMEUP', most=end - m.lib.gb_now()) < 0:
                        break
                    out.append(tuple(m.cell(k) for k in ('ID', 'V', 'PICK', 'TL', 'TM', 'TH', 'PLY')) + (m.ram[(m.s['P_BM'] << 8) + m.s['PLY0']],))
                    m.steps(1)

            while len(out) < count and not (typing and done >= most):
                if not typing:
                    go(CLOCK // 10)
                    continue
                go(rng.randrange(1, rng.choice([3000, 30000, 300000])))
                key = b'd' if not m.cell('FLDN') else rng.choice([b'3', b'\x7f', b'\x7f', b'x', b'\x08'])
                had = m.cell('FLDN')
                was = m.lib.gb_now()
                m.key(key)
                want = had - 1 if key in b'\x7f\x08' else min(8, had + 1)
                if want == had:
                    go(5000)
                while m.cell('FLDN') != want:
                    go(100)
                    assert m.lib.gb_now() - was < CLOCK // 20, (key, had, want)
                worst = max(worst, m.lib.gb_now() - was)
                done += 1
            return out

        count = 4 if mine else 16
        plain = trail(count, False)
        most = n // 2 if mine else n
        while done < most:
            got = trail(count, True)
            compared += len(got)
            for a, b in zip(plain, got):
                assert a == b, f'the search was not the same with keys: {a} without, {b} with (ID V PICK TL TM TH PLY move)'
        settled = [m.key(b'\x7f' * 8 + b'\x1b'), m.steps(CLOCK)] and m.terminal.text().split('\n')
        assert settled[22] == 'Your move:', settled[22]
        settle(m)
    return f'{done} keys in {compared} searches that came out the same, and each was in the line after {worst / CLOCK * 1000:.1f} ms at the most (one alone takes 0.09 on the line)'


def commands(seed, n=6):
    rng = random.Random(seed)
    m = fresh(seed)
    said = lambda: m.terminal.text().split('\n')

    def key(k, secs=0.3):
        m.key(k)
        m.steps(secs * CLOCK)

    for i in range(n):
        key('n')
        if m.cell('ASK'):
            assert said()[19] == 'A new game? (Y or N)'
            key('q')                                        # not a Y: nothing happens
            assert m.cell('ASK') == 0 and said()[19] == ''
            key('N')
            key('y')
        g = Game()
        if m.cell('YOU') == O:
            key('s')
        settle(m)
        follow(m, g)
        for _ in range(rng.randrange(3, 12)):               # some moves
            if g.over():
                break
            m.key(name(rng.choice(g.legal())) + '\r' + '\x1b')
            m.steps(CLOCK // 5)
            settle(m)
            follow(m, g)
        if g.over():
            continue
        bad = rng.choice([s for s in SQUARES if s not in g.legal()])
        key(name(bad) + '\r')
        assert said()[19] == 'You cannot go there.' and history(m) == g.moves
        for junk in ('d', 'd9', 'h0', 'd33', 'a', 'dd', 'e;', 'dddddddddddd'):
            key(junk + '\r')
            assert history(m) == g.moves and m.cell('FLDN') == 0, junk
        key('zZ;*?0597\t\x01\xff')                         # nothing of that means anything
        key(b'\x1b[A\x1b[5~\x1b[15;2~')
        assert history(m) == g.moves and m.cell('FLDN') == 0
        key('m')
        screen(m, g, [])
        key('m')
        screen(m, g, g.legal())
        key(rng.choice('1234'))
        level = m.cell('LEVEL')
        assert f'Level {level}: {[2, 5, 15, 60][level - 1]} seconds' in said()[4], said()[4]
        key('1')
        # take back, as far as it goes
        while True:
            had = list(g.moves)
            key('t')
            settle(m)
            hist = history(m)
            yours = [k for k, s in enumerate(had) if s != 1 and k % 2 == 0]
            if not yours:
                break
            assert hist[:yours[-1]] == had[:yours[-1]], (had, hist)
            assert len(hist) == yours[-1], (had, hist)
            g = Game()
            for s in hist:
                g.play(s)
            screen(m, g, g.legal())
        # play a little, change sides, give up, play itself
        key(name(rng.choice(g.legal())) + '\r\x1b')
        settle(m)
        follow(m, g)
        key('s\x1b')
        settle(m)
        follow(m, g)
        assert m.cell('YOU') == O and 'You are O' in said()[3]
        if i % 2:
            key('r')
            assert said()[19] == 'Give up? (Y or N)'
            key('y')
            assert said()[19] == 'You give up: I win.' and m.cell('OVER')
            key('d3\r')
            assert history(m) == g.moves
        else:
            key('p')
            for _ in range(rng.randrange(5, 15)):
                key(b'\x1b', 0.2)
            key(b'd', 0.2)                                   # a letter for the line does not stop it
            key(b'\x7f', 0.2)
            assert m.cell('AUTO')
            if i % 4:
                key('x')
                assert not m.cell('AUTO')
                settle(m)
            else:
                while m.cell('AUTO'):
                    key(b'\x1b', 0.2)
                assert said()[19].startswith('The game is over: ')
            follow(m, g)
            screen(m, g)
    return f'{n} games, with everything that can be typed'


PARTS = dict(rules=rules, tables=tables, search=search, games=games, keys=keys, commands=commands)

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('part', nargs='*', default=list(PARTS))
    parser.add_argument('--seed', type=int, default=1)
    a = parser.parse_args()
    for part in a.part:
        print(f'{part}: ', end='', flush=True)
        print(PARTS[part](a.seed), flush=True)
