#!/usr/bin/env python3
"""Test chess, ROM bank 18, against python-chess (pip install chess), which is only needed here.

    python3 tools/test_chess.py [PART ...] [--seed N]

    perft       five positions with their known counts of moves: every line of moves to depth 3, by the ROM's own MAKE and UNMAKE
    search      with every idea that leaves something out turned off, a search to a fixed depth gives the same score as a plain one in C
                (chess_ref.c); with the table of positions alone turned on nearly always; and mates are found
    games       whole games on the screen: it must keep to the rules, show every piece where it stands, and say why a game is over
    keys        keys at thousands of moments of a search: each is in the line at once, and the search comes out the same
    commands    everything that can be typed, and things that cannot
    rules       positions of random games by the thousand: is the list of moves right, does each give check or not, is the score the sum of
                the pieces, has a position always the same key, is the game over and why
"""
import argparse
import ctypes
import os
import random
import subprocess

import chess
from harness_games import CLOCK, ROOT, Machine

WHITE, BLACK = 0x40, 0x80
SQUARES = [0x20 + 16 * r + f for r in range(8) for f in range(8)]
ours = lambda s: SQUARES[s]                                 # python-chess counts from 0 to 63
theirs = {q: i for i, q in enumerate(SQUARES)}
KINDS = {1: chess.PAWN, 2: chess.KNIGHT, 3: chess.BISHOP, 4: chess.ROOK, 5: chess.QUEEN, 6: chess.KING}
POSITIONS = [                                               # B8Script's five, and how many lines of moves each has, by depth
    ('the start', 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1', [20, 400, 8902]),
    ('Kiwipete', 'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1', [48, 2039, 97862]),
    ('position 3', '8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1', [14, 191, 2812, 43238]),
    ('position 4', 'r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1', [6, 264, 9467]),
    ('position 5', 'rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8', [44, 1486, 62379]),
]


def fresh(seed=1):
    m = Machine('chess', seed)
    assert m.until('THINK', most=5 * CLOCK) > 0, m.terminal.text()
    return m


def put(m, board):
    """This position, with no moves before it."""
    base = m.s['BASE'] << 8
    for i, q in enumerate(SQUARES):
        p = board.piece_at(i)
        m.ram[base + q] = (WHITE if p.color else BLACK) + p.piece_type if p else 0
    m.ram[base] = WHITE if board.turn else BLACK
    m.ram[base + 1] = sum(b for b, k in ((1, chess.H1), (2, chess.A1), (4, chess.H8), (8, chess.A8)) if board.castling_rights & chess.BB_SQUARES[k])
    ep = board.ep_square if board.has_pseudo_legal_en_passant() else None
    m.ram[base + 2] = ours(ep) if ep is not None else 0
    m.ram[base + 3] = min(board.halfmove_clock, 255)
    m.set('HN', 0)
    if 'INBOOK' in m.s:                                     # (this is no opening. An older ROM has none)
        m.set('INBOOK', 0)


def pack(move):
    bits = {None: 0, chess.QUEEN: 0, chess.KNIGHT: 1, chess.BISHOP: 2, chess.ROOK: 3}[move.promotion]
    return ours(move.from_square) | (bits >> 1) << 3, ours(move.to_square) | (bits & 1) << 3


def unpack(board, f, t):
    bits = (f >> 3 & 1) * 2 + (t >> 3 & 1)
    a, b = theirs[f & 0xF7], theirs[t & 0xF7]
    last = board.piece_type_at(a) == chess.PAWN and chess.square_rank(b) in (0, 7)
    return chess.Move(a, b, (chess.QUEEN, chess.KNIGHT, chess.BISHOP, chess.ROOK)[bits] if last else None)


def add(m, move):
    n = m.cell('HN')
    m.ram[(m.s['HF'] << 8) + n], m.ram[(m.s['HT'] << 8) + n] = pack(move)
    m.set('HN', n + 1)


def listed(m, board):
    m.call('LISTM')
    n = m.cell('NMOVES')
    f, t = m.page('MVF', n), m.page('MVT', n)
    return [unpack(board, a, b) for a, b in zip(f, t)]


def state(m):
    """Everything that UNMAKE has to bring back."""
    lists = m.page('LIST', 64)
    return (bytes(m.page('BOARD', 192)), bytes(lists[:lists.index(255) + 1]), bytes(lists[32:33 + lists.index(255, 32) - 32]),
            [m.ram[(m.s['SLOT'] << 8) + q] for q in SQUARES if m.ram[(m.s['BOARD'] << 8) + q]],
            [m.cell(c) for c in ('EL', 'EH', 'KEY1', 'KEY2', 'KEY3', 'KEY4', 'PK1', 'PK2', 'PK3', 'CAS', 'EP', 'F50')])


def on_board(m, board):
    want = {q: 0 for q in SQUARES}
    for i, p in board.piece_map().items():
        want[ours(i)] = (WHITE if p.color else BLACK) + p.piece_type
    b = m.page('BOARD', 256)
    return all(b[q] == v for q, v in want.items())


def make(m, move):
    """The ROM makes one move at PLY, as its search does, and it is the other side's turn at the next ply."""
    m.set('FROM', ours(move.from_square))
    m.set('TO', ours(move.to_square))
    m.set('PROMO', move.promotion or 0)
    ply = m.cell('PLY')
    m.ram[(m.s['P_FROM'] << 8) + ply], m.ram[(m.s['P_TO'] << 8) + ply] = ours(move.from_square), ours(move.to_square)
    m.call('KEEPKEY')
    m.call('MAKE')
    m.call('REKEY')


def perft(seed, deepest=3):
    said = []
    m = fresh(seed)
    for name, fen, counts in POSITIONS:
        board = chess.Board(fen)
        put(m, board)
        m.call('SETUP')

        def count(depth):
            moves = listed(m, board)
            if depth == 1:
                return len(moves)
            before = state(m)
            check = m.cell('INCHK')
            n = 0
            for move in moves:
                make(m, move)
                m.call('CHECKS')
                m.set('INCHK', m.cell('GIVES'))
                m.call('SWAP')
                m.set('PLY', m.cell('PLY') + 1)
                board.push(move)
                n += count(depth - 1)
                board.pop()
                m.set('PLY', m.cell('PLY') - 1)
                m.call('SWAP')
                m.set('INCHK', check)
                m.call('UNMAKE')
                m.call('UNKEY')
                assert state(m) == before, (board.fen(), move)
            return n

        for depth, want in enumerate(counts[:deepest], 1):
            got = count(depth)
            assert got == want, f'{name}: {got} lines of {depth} moves, and there are {want}'
        said.append(f'{name} {want:,}')
    return f'lines of {deepest} moves: ' + ', '.join(said)


def worth(m, board):
    """The score, by the ROM's own tables."""
    e = 0
    for i, p in board.piece_map().items():
        b = (WHITE if p.color else BLACK) + p.piece_type
        e += m.ram[(b << 8) + ours(i)] + m.ram[(m.s['KPL'] << 8) + b] + 256 * m.ram[(m.s['KPH'] << 8) + b]
    return e & 0xFFFF


def static(m):
    """EVAL: what the position is worth to the side to move, without a search."""
    m.call('EVAL')
    return m.cell('VL') + 256 * m.cell('VH') - 0x8000


def few(rng):
    while True:
        board = chess.Board(None)
        where = rng.sample(range(64), 7)
        for i, k in zip(where, [6, 14] + [rng.choice([1, 2, 3, 4, 5, 9, 10, 11, 12, 13]) for _ in range(rng.randrange(1, 6))]):
            board.set_piece_at(i, chess.Piece(k & 7, k < 8))
        board.turn = rng.random() < .5
        if board.is_valid():
            return board


def rules(seed, n=2000):
    rng = random.Random(seed)
    m = fresh(seed)
    ref = Reference()
    seen, over, positions = {}, {}, 0
    while positions < n:
        kind = rng.random()                                 # from the start, from one of the five, or a few pieces anywhere: those games end soon
        board = chess.Board() if kind < .5 else chess.Board(rng.choice(POSITIONS)[1]) if kind < .7 else few(rng)
        put(m, board)
        start = board.fen()
        wild = rng.random() < .5                            # half of the games take whatever they can: they come to an end
        for _ in range(230):
            m.call('SETUP')
            moves = listed(m, board)
            assert on_board(m, board), (start, board.move_stack)
            legal = list(board.legal_moves)
            assert len(moves) == len(legal) and set(moves) == set(legal), (board.fen(), set(map(str, moves)) ^ set(map(str, legal)))
            assert bool(m.cell('INCHK')) == board.is_check(), board.fen()
            assert m.cell('EL') + 256 * m.cell('EH') == worth(m, board), (board.fen(), m.cell('EL') + 256 * m.cell('EH'), worth(m, board))
            ref.start(m, board)
            assert static(m) == ref.lib.ref_score(), (board.fen(), static(m), ref.lib.ref_score())
            key = tuple(m.cell(f'KEY{i}') for i in (1, 2, 3, 4))
            this = (board.board_fen(), board.turn, board.castling_rights, board.ep_square if board.has_pseudo_legal_en_passant() else None)
            assert seen.setdefault(this, key) == key, board.fen()
            m.call('ENDED')
            why = ''
            if m.lib.gb_a():
                at = m.cell('SPL') + 256 * m.cell('SPH')
                why = bytes(m.ram[at:at + 60]).split(b'\0')[0].decode()
            want = ('Mate: ' if board.is_checkmate() else 'A draw: stalemate.' if board.is_stalemate() else
                    'A draw: nobody has enough left to win.' if board.is_insufficient_material() else
                    'A draw: 50 moves without a capture or a pawn.' if board.halfmove_clock >= 100 else
                    'A draw: the third time the same position.' if board.is_repetition(3) else '')
            assert why == want, (board.fen(), why, want)
            positions += 1
            if why:
                over[why] = over.get(why, 0) + 1
                break
            takes = [x for x in legal if board.is_capture(x)]
            back = [x for x in legal if len(board.move_stack) > 1 and x.from_square == board.move_stack[-2].to_square and x.to_square == board.move_stack[-2].from_square]
            move = rng.choice(takes if wild and takes else back if back and rng.random() < .15 else legal)
            before = state(m)
            make(m, move)
            m.call('CHECKS')
            assert bool(m.cell('GIVES')) == board.gives_check(move), (board.fen(), move)
            m.call('UNMAKE')
            m.call('UNKEY')
            assert state(m) == before, (board.fen(), move)
            board.push(move)
            add(m, move)
    keys = {}
    for this, key in seen.items():
        assert keys.setdefault(key, this) == this, 'two positions have one key'
    return f'{positions} positions, {len(seen)} different. Games over: ' + ', '.join(f'{k.strip(" :.")} {v}' for k, v in sorted(over.items()))


class Reference:
    """chess_ref.c, with the ROM's own numbers for what a piece is worth on a square."""

    def __init__(self):
        path = os.path.join(ROOT, 'build', f'chess_ref_{os.getpid()}.so')
        subprocess.run(['cc', '-O2', '-shared', '-fPIC', '-o', path, os.path.join(ROOT, 'tools', 'chess_ref.c')], check=True)
        self.lib = ctypes.CDLL(path)
        os.remove(path)
        self.lib.ref_nodes.restype = ctypes.c_long
        self.without = ()

    def start(self, m, board, moves=()):
        """`board` is where the game began, and `moves` what was played since. The ROM's tables are those of the position after them."""
        for black in (0, 8):
            for kind in range(1, 7):
                b = (BLACK if black else WHITE) + kind
                add = m.ram[(m.s['KPL'] << 8) + b] + 256 * m.ram[(m.s['KPH'] << 8) + b]
                for i, q in enumerate(SQUARES):
                    v = m.ram[(b << 8) + q] + add & 0xFFFF
                    self.lib.ref_worth(black + kind, i, v - 65536 if v > 32767 else v)
        for i in range(m.s['NUMBERS'] - m.s['N_DOUB']):
            name = m.s['N_DOUB'] + i
            self.lib.ref_number(i, m.ram[(m.s['NUMS'] << 8) + name] - (m.s['FARMORE'] if name >= m.s['N_THEIRK'] else 128) if name not in self.without else 0)
        self.lib.ref_phase(m.cell('PHASE'), m.s['FEWMEN'], m.s['NOSTOP'], {0: 0, WHITE: 1, BLACK: -1}[m.cell('ALLONE')])
        cells = bytes((0 if p.color else 8) + p.piece_type if p else 0 for p in map(board.piece_at, range(64)))
        castle = sum(b for b, k in ((1, chess.H1), (2, chess.A1), (4, chess.H8), (8, chess.A8)) if board.castling_rights & chess.BB_SQUARES[k])
        self.lib.ref_start(cells, 0 if board.turn else 8, castle, board.ep_square if board.has_pseudo_legal_en_passant() else -1, board.halfmove_clock)
        for x in moves:
            self.lib.ref_move(x.from_square, x.to_square, x.promotion or 0)

    def search(self, depth):
        return self.lib.ref_search(depth)


def root(m, depth, use=None):
    """The ROM's search of the position that is set up, to this depth. (score, move as PF and PT)"""
    if use is not None:
        m.set('USE', use)
    m.set('MINE', 0)
    m.set('ID', depth)
    m.set('FULL', 0)
    m.set('BESTF', 0)
    m.jump('START')
    assert m.until('ROOTE0', most=3000 * CLOCK) >= 0
    p = m.s['PLY0']
    return m.cell('VL') + 256 * m.cell('VH') - 0x8000, m.ram[(m.s['P_BF'] << 8) + p], m.ram[(m.s['P_BT'] << 8) + p]


MATES = [                               # (position, moves until mate, or the move that has to be found)
    ('6k1/5ppp/8/8/8/8/8/K2R4 w - - 0 1', 1), ('k7/8/1K6/8/8/8/8/7R w - - 0 1', 1), ('8/8/8/8/8/5k2/6q1/7K b - - 0 1', 0),
    ('r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4', 1), ('7k/8/5K2/8/8/8/8/6Q1 w - - 0 1', 1),
    ('8/8/8/8/8/2k5/1r6/K7 b - - 0 1', 0), ('kbK5/pp6/1P6/8/8/8/8/R7 w - - 0 1', 2), ('2bqkbn1/2pppp2/np2N3/r3P1p1/p2N2B1/5Q2/PPPPKPP1/RNB2r2 w - - 0 1', 2),
    ('8/8/8/8/3k4/8/4q3/6K1 b - - 0 1', 3),
]


def walk(rng, n):
    """A position from a random game: where it began and its moves."""
    kind = rng.random()
    board = chess.Board() if kind < .4 else chess.Board(rng.choice(POSITIONS)[1]) if kind < .6 else few(rng)
    begin = board.copy()
    moves = []
    for _ in range(rng.randrange(n)):
        legal = list(board.legal_moves)
        if not legal:
            break
        back = [x for x in legal if len(moves) > 1 and x.from_square == moves[-2].to_square and x.to_square == moves[-2].from_square]
        moves.append(rng.choice(back if back and rng.random() < .4 else legal))
        board.push(moves[-1])
    return begin, moves, board


def search(seed, n=250):
    rng = random.Random(seed)
    m = fresh(seed)
    ref = Reference()
    table = done = 0
    while done < n:
        begin, moves, board = walk(rng, 40)
        if board.is_game_over():
            continue
        put(m, begin)
        for x in moves:
            add(m, x)
        m.call('SETUP')
        ref.start(m, begin, moves)
        pieces = len(board.piece_map())
        depth = rng.choice([1, 2, 2, 3] if pieces > 20 else [1, 2, 3] if pieces > 8 else [2, 3, 4, 4])
        want = ref.search(depth)
        before = state(m)
        m.call('FORGET')
        got = root(m, depth, 0)
        assert got[0] == want, f'{board.fen()} after {[str(x) for x in moves]}, depth {depth}: {got[0]}, and it is {want}'
        assert state(m) == before, 'the position is not what it was'
        assert unpack(board, *got[1:]) in board.legal_moves
        m.call('FORGET')
        table += root(m, depth, m.s['U_SEEN'])[0] == want
        m.call('FORGET')
        for _ in range(rng.randrange(6)):                   # some squares are good ones already
            m.ram[(m.s['GOOD'] << 8) + rng.randrange(256)] = rng.randrange(128)
        aim = want + rng.choice([-900, -200, -31, -30, -29, 0, 29, 30, 31, 200, 900])       # a narrow window round something else: the same score comes out
        m.set('ROOTL', aim & 255)
        m.set('ROOTH', (aim + 0x8000) >> 8)
        got = root(m, depth, m.s['U_NEAR'] + m.s['U_GOOD'])                                 # (and the order of the quiet moves changes nothing either)
        assert got[0] == want and state(m) == before and unpack(board, *got[1:]) in board.legal_moves, (board.fen(), depth, aim, got, want)
        done += 1
    assert table > n * .95, (table, n)
    for fen, moves in MATES:
        board = chess.Board(fen)
        put(m, board)
        m.call('SETUP')
        if not list(board.legal_moves):
            continue
        m.call('FORGET')
        for depth in range(1, 2 * moves + 3):           # one deeper each time, with everything on, as in a game. (Leaving things out costs a few
            got = root(m, depth, 255 if moves < 2 else 255 - m.s['U_FUT'] - m.s['U_LATE'])  #   moves of depth here and there)
            m.call('SETUP')
            if got[0] > 14900:
                break
        assert got[0] == 15000 - (2 * moves - 1) or not moves, (fen, got[0])
    return f'{n} positions, all as they should be. With the table on {table} were still the same. {len(MATES)} mates'


PICTURES = ' PNBRQK'


def screen(m, board):
    """The board on the terminal is this one, from your side, and the last move is in brackets."""
    lines = m.terminal.text().split('\n')
    white = m.cell('YOU') == WHITE
    last = board.move_stack[-1] if board.move_stack else None
    for r in range(8):
        row = lines[2 * r + 2]
        rank = 7 - r if white else r
        assert row[2] == str(rank + 1), row
        for c in range(8):
            f = c if white else 7 - c
            q = chess.square(f, rank)
            cell = row[5 + 6 * c:10 + 6 * c]
            shade = ' ' if (f + rank) % 2 else ':'
            p = board.piece_at(q)
            marked = last and q in (last.from_square, last.to_square)
            want = p.symbol() if p else shade
            want = f'[{want}]' if marked else f' {want} ' if p else 3 * shade
            assert cell == shade + want + shade, (row, cell, shade + want + shade)
    assert lines[18].split() == list('abcdefgh' if white else 'hgfedcba'), lines[18]
    return lines


def history(m):
    """The game's moves. While it thinks on your time it puts one of your moves behind them, for as long as SETUP takes: so this
    waits until that is over."""
    m.until('GO', 'LOOP')
    n = m.cell('HN')
    return list(zip(m.page('HF', n), m.page('HT', n)))


def follow(m, board):
    """What the machine played since goes on the board too."""
    hist = history(m)
    mine = [pack(x) for x in board.move_stack]
    while len(mine) > len(hist) or mine and len(hist) > 60 and hist[:len(mine)] != mine:        # (a long game: it forgets the first 64 moves)
        mine = mine[64:]
    assert hist[:len(mine)] == mine, (hist, mine)
    for f, t in hist[len(mine):]:
        x = unpack(board, f, t)
        assert x in board.legal_moves, (board.fen(), x)
        board.push(x)


def settle(m, most=100):
    """Run until it is your turn, or the game is over, and all has been sent."""
    for _ in range(most * 20):
        m.steps(CLOCK // 20)
        if not m.cell('MINE') and m.cell('STATE') in (0, 1) and m.cell('RIN') == m.cell('ROUT'):
            m.steps(CLOCK // 5)
            if not m.cell('MINE'):
                return
    raise AssertionError('it never came to an end:\n' + m.terminal.text())


def why(board):
    if board.is_checkmate():
        return 'Mate: ' + ('Black wins.' if board.turn else 'White wins.')
    return ('A draw: stalemate.' if board.is_stalemate() else 'A draw: nobody has enough left to win.' if board.is_insufficient_material() else
            'A draw: 50 moves without a capture or a pawn.' if board.halfmove_clock >= 100 else 'A draw: the third time the same position.' if board.is_repetition(3) else '')


def games(seed, n=5):
    rng = random.Random(seed)
    m = fresh(seed)
    said, slowest = [], 0
    for i in range(n):
        board = chess.Board()
        if i:
            m.key('n')
            m.steps(CLOCK // 2)
            if m.cell('ASK'):
                m.key('y')
                m.steps(CLOCK // 2)
        if (m.cell('YOU') == WHITE) == bool(i & 1):
            m.key('s')
        hurry = i % 3 != 0
        while True:
            was = m.lib.gb_now()
            if hurry:
                m.steps(CLOCK // 10)
                m.key(b'\x1b')
            settle(m)
            slowest = max(slowest, m.lib.gb_now() - was)
            follow(m, board)
            lines = screen(m, board)
            if why(board):
                break
            assert not m.cell('OVER') and board.turn == (m.cell('YOU') == WHITE), board.fen()
            x = rng.choice(list(board.legal_moves))
            board.push(x)
            text = x.uci()
            if text[4:] == 'q' and rng.random() < .5:
                text = text[:4]
            m.key(rng.choice([text, text.upper()]) + '\r')
        assert lines[19] == why(board), (lines[19], why(board))
        said.append(lines[19].split(':')[0] + f' after {len(board.move_stack)}')
    return f'{n} games against somebody who plays anything: ' + ', '.join(said) + f'. {slowest / CLOCK:.1f} s for a move and its answer at the most'


def keys(seed, n=2000):
    """The search must not notice that somebody types. What it finds, one depth after the other, is written down once without a key
    and then with keys at all moments: it has to be the same, to the last bit of its clock."""
    rng = random.Random(seed)
    m = fresh(seed)
    m.key('e2e4\r')
    settle(m)
    worst = done = compared = 0
    for mine in True, False:
        if mine:
            m.key('4s')                                     # it has a minute, on your side now. (The whole board is drawn again: 0.2 s)
            m.steps(CLOCK // 2)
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
                    if m.until('ROOTE0', 'TIMEUP', most=end - m.lib.gb_now()) < 0:
                        break
                    p = m.s['PLY0']
                    out.append(tuple(m.cell(k) for k in ('ID', 'VL', 'VH', 'PICK', 'TL', 'TM', 'TH', 'PLY')) + (m.ram[(m.s['P_BF'] << 8) + p], m.ram[(m.s['P_BT'] << 8) + p]))
                    m.steps(1)

            while len(out) < count and not (typing and done >= most):
                if not typing:
                    go(CLOCK // 10)
                    continue
                go(rng.randrange(1, rng.choice([3000, 30000, 300000])))
                key = b'e' if not m.cell('FLDN') else rng.choice([b'2', b'\x7f', b'\x7f', b'x', b'\x08'])
                had = m.cell('FLDN')
                was = m.lib.gb_now()
                m.key(key)
                want = had - 1 if key in b'\x7f\x08' else min(8, had + 1)
                if want == had:
                    go(5000)
                while m.cell('FLDN') != want:
                    go(100)
                    assert m.lib.gb_now() - was < CLOCK // 20, (key, had, want, hex(m.lib.gb_pc()), m.cell('RIN'), m.cell('ROUT'), m.cell('PLY'), m.cell('ID'))
                worst = max(worst, m.lib.gb_now() - was)
                done += 1
            return out

        count = 5 if mine else 60
        plain = trail(count, False)
        most = n // 2 if mine else n
        while done < most:
            got = trail(count, True)
            compared += len(got)
            for a, b in zip(plain, got):
                assert a == b, f'the search was not the same with keys: {a} without, {b} with (ID V V PICK TL TM TH PLY move)'
        m.key(b'\x7f' * 8 + b'\x1b')
        m.steps(CLOCK)
        assert m.terminal.text().split('\n')[22] == 'Your move:'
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
        board = chess.Board()
        if m.cell('YOU') == BLACK:
            key('s')
        settle(m)
        follow(m, board)
        for _ in range(rng.randrange(3, 10)):               # some moves
            if why(board):
                break
            m.key(rng.choice(list(board.legal_moves)).uci() + '\r' + '\x1b')
            m.steps(CLOCK // 5)
            settle(m)
            had = len(board.move_stack)
            follow(m, board)
            assert len(board.move_stack) - had in (1, 2), said()[19]
        if why(board):
            continue
        bad = rng.choice([a + b for a in chess.SQUARE_NAMES for b in chess.SQUARE_NAMES if not any(x.uci().startswith(a + b) for x in board.legal_moves)])
        key(bad + '\r')
        assert said()[19] == 'You cannot go there.', said()[19]
        for junk in ('e', 'e2', 'e2e', 'e9e4', 'e2e0', 'i2i4', 'e2e4k', 'e2e4qq', 'eeee', '2222', 'e2;4', 'eeeeeeeeeeee'):
            key(junk + '\r')
            assert history(m) == [pack(x) for x in board.move_stack] and m.cell('FLDN') == 0, junk
        key('zZ;*?0597\t\x01\xff')                       # nothing of that means anything
        key(b'\x1b[A\x1b[5~\x1b[15;2~')
        assert history(m) == [pack(x) for x in board.move_stack] and m.cell('FLDN') == 0
        screen(m, board)
        key(rng.choice('1234'))
        level = m.cell('LEVEL')
        assert f'Level {level}: {[2, 5, 15, 60][level - 1]} seconds' in said()[4], said()[4]
        key('1')
        while board.move_stack:                             # take back, as far as it goes
            key('t')
            settle(m)
            board.pop()
            board.pop()
            assert history(m) == [pack(x) for x in board.move_stack]
            screen(m, board)
        # play a little, change sides, give up, play itself
        key('e2e4\r\x1b')
        settle(m)
        follow(m, board)
        key('s\x1b')
        settle(m)
        follow(m, board)
        assert m.cell('YOU') == BLACK and 'You are Black' in said()[3]
        screen(m, board)
        if i % 2:
            key('r')
            assert said()[19] == 'Give up? (Y or N)'
            key('y')
            assert said()[19] == 'You give up: I win.' and m.cell('OVER')
            key('e7e5\r')
            assert history(m) == [pack(x) for x in board.move_stack]
        else:
            key('p')
            for _ in range(rng.randrange(5, 15)):
                key(b'\x1b', 0.2)
                follow(m, board)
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
                    follow(m, board)
            follow(m, board)
            screen(m, board)
            assert m.cell('OVER') == bool(why(board)) and (not why(board) or said()[19] == why(board)), said()[19]
    return f'{n} games, with everything that can be typed'


PARTS = {'perft': perft, 'rules': rules, 'search': search, 'games': games, 'keys': keys, 'commands': commands}

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('parts', nargs='*')
    parser.add_argument('--seed', type=int, default=1)
    a = parser.parse_args()
    for part in a.parts or PARTS:
        print(part + ': ', end='', flush=True)
        print(PARTS[part](a.seed), flush=True)
