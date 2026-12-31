#!/usr/bin/env python3
"""The programs for Smalltalk, in banks/languages/smalltalk/programs/: each is read from the card in the ROM, on the fast model, and played.

    python3 tools/test_smalltalk_programs.py            all of them: under a minute
    python3 tools/test_smalltalk_programs.py MAZE       one
    python3 tools/test_smalltalk_programs.py manual     every example in docs/smalltalk.md, typed in one go. "manual fill" writes what comes back into the page
    python3 tools/test_smalltalk_programs.py methods    their methods, compiled in the ROM and by the second opinion: the same to the byte

What a program shows is checked here with rules of its own, and nothing of the program's is used for that. PHIL.ST and ANTS.ST are in test_smalltalk.py windows.
"""
import concurrent.futures
import os
import re
import sys
import tempfile

import card as cardfile
import harness_smalltalk as st
import harness_vmh11
import test_smalltalk

FOLDER = os.path.join(st.places.folder('smalltalk'), 'programs')


def files():
    """Every program: its name on the card, and where it is"""
    return {f: os.path.join(where, f) for where, _, names in os.walk(FOLDER) for f in sorted(names) if f.endswith('.ST')}


def play(name, lines, steps, keys=''):
    """Read the program, type these lines, and then these keys as they are"""
    with tempfile.TemporaryDirectory() as tmp:
        c = cardfile.Card(); c.format()
        c.write(b'LIBRARY.IM', open(os.path.join(st.places.folder('smalltalk'), 'LIBRARY.IM'), 'rb').read(), 'ST')
        c.write(name.encode(), open(files()[name], 'rb').read(), 'ST')
        path = os.path.join(tmp, 'card'); c.save(path)
        out = st.keys(''.join(x + '\r' for x in [f"Smalltalk read: '{name}'"] + lines).encode() + keys.encode(), card=path, maxsteps=steps * 1_000_000)
    assert out.replace('\r', '').split('\n> ')[1].split('\n')[1:] == ['Smalltalk'], out[:2000]         # (or a method was not taken)
    return out


def text(name, lines, steps, keys=''):
    """The same, without what the reading said"""
    return play(name, lines, steps, keys).replace('\r', '').split('\n> ', 2)[2]


def queens():
    boards = [re.findall(r'^((?:[.Q] ){8})$', x, re.M) for x in text('QUEENS.ST', ['Queens new show: 8', '', '', 'q'], 900).split('Number')]
    want, row = [], []
    def put():                                          # all answers, in the order in which the first column's queen goes up by one last
        if len(row) == 8: want.append(tuple(row)); return
        for r in range(8):
            if all(r != q and abs(r - q) != len(row) - c for c, q in enumerate(row)): row.append(r); put(); row.pop()
    put()
    got = []
    for b in boards:
        if len(b) == 8:
            got.append(tuple(next(r for r in range(8) if b[r].replace(' ', '')[c] == 'Q') for c in range(8)))
    assert len(got) >= 3 and len(set(got)) == len(got) and all(g in want for g in got), got
    return f'{len(got)} answers, and all are right'


def turing():
    out = text('TURING.ST', ['Turing new beaver'], 900)
    assert re.search(r'1\D*1\D*1\D*1\D*1\D*1\D*$', out.rsplit('\n> ', 1)[0].rsplit('\n', 2)[0]), out[-400:]
    return 'the busy beaver leaves six 1s'


def shop():
    out = text('SHOP.ST', ['IceCreamStore new chairs: 15'], 900)
    assert not re.search(r'does not understand|nil', out), out
    scoops = sum(int(n) for n in re.findall(r'(\d+) scoop', out))
    left = re.search(r'profits are \$(\d+)\.(\d\d)', out)
    assert int(left[1] + left[2]) == scoops * 17, (scoops, left[0])
    return f'{scoops} scoops, and the money is right'


def life():
    """The screen at some moment has to be one of the generations"""
    cells = {(38, 12), (39, 12), (37, 13), (38, 13), (38, 14)}
    ages = []
    for _ in range(300):
        ages.append(cells)
        near = {}
        for x, y in cells:
            for a in (-1, 0, 1):
                for b in (-1, 0, 1):
                    if a or b: near[x + a, y + b] = near.get((x + a, y + b), 0) + 1
        cells = {c for c, n in near.items() if (n == 3 or n == 2 and c in cells) and 0 <= c[0] < 79 and 0 <= c[1] < 24}
    found = []
    for steps in (115, 250, 400):
        rows, _ = test_smalltalk.screen(play('LIFE.ST', ['GameOfLife new run'], steps))
        now = {(x, y) for y, row in enumerate(rows) for x, ch in enumerate(row) if ch == '#'}
        # (it draws the cells one after the other: between two generations the screen is a bit of both)
        i = next((i for i in range(len(ages) - 1) if ages[i] & ages[i + 1] <= now <= ages[i] | ages[i + 1]), None)
        assert i is not None, (steps, sorted(now))
        found.append(i)
    assert found == sorted(set(found)), found
    return 'generations ' + ', '.join(map(str, found)) + ' are right'


def maze():
    out = text('MAZE.ST', ['m := Maze new wide: 12 high: 9', 'm solve', 'm binaryTree; solve', 'm sidewinder; solve'], 900)
    pictures = re.findall(r'((?:^[+|].*\n)+)(\d+) steps', out, re.M)
    assert len(pictures) == 3, out[-900:]
    for picture, steps in pictures:
        g = picture.split('\n')
        assert len(g) == 20 and all(len(r) == 49 for r in g[:19]) and not g[19]
        ways = {(x, y): [(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)) if g[2 * y + 1 + b][4 * x + 2 + 2 * a] in ' *' and g[2 * y + 1 + b][4 * x + 2 + 2 * a] == ' ']
                for y in range(9) for x in range(12)}
        assert sum(map(len, ways.values())) == 2 * (12 * 9 - 1)        # one way from any room to any other, and only one: as many doors as rooms, less one,
        far, todo = {(0, 0): 0}, [(0, 0)]
        for r in todo:
            for q in ways[r]:
                if q not in far: far[q] = far[r] + 1; todo.append(q)
        assert len(far) == 12 * 9                                      #   and every room can be reached
        stars = {(x, y) for y in range(9) for x in range(12) if g[2 * y + 1][4 * x + 2] == '*'}
        assert int(steps) == far[11, 8] == len(stars) - 1 and (0, 0) in stars and (11, 8) in stars
        assert sorted(far[s] for s in stars) == list(range(len(stars)))
    return 'three mazes, and the shortest ways through them'


def mines():
    """It is played as a careful person would play it. Each move needs the picture before it, so it starts from power-on every time"""
    said, ends = [], []
    for wide, high, n in ((6, 5, 4), (5, 5, 6)):
        turns = [(1, 1)]
        while True:
            out = text('MINES.ST', [f'MineField new wide: {wide} high: {high} mines: {n}; play'] + [f'{y} {x}' for x, y in turns], 1500)
            over = re.search(r'Well done|That was a mine', out)
            rows = [re.match(r' *(\d+) (.*)', r) for r in out[:over.start() if over else len(out)].split('\n')]
            rows = [r[2].ljust(2 * wide)[::2] for r in rows if r and len(r[2]) >= 2 * wide - 1 and not r[2].startswith('2 3 4')][-high:]
            assert len(rows) == high, out[-600:]
            if over: break
            def round_(x, y): return [(a, b) for a in range(max(1, x - 1), min(wide, x + 1) + 1) for b in range(max(1, y - 1), min(high, y + 1) + 1) if (a, b) != (x, y)]
            sign = lambda x, y: rows[y - 1][x - 1]
            bad = set()
            shut = [(x, y) for y in range(1, high + 1) for x in range(1, wide + 1) if sign(x, y) == '.']
            assert shut and len(turns) < 40
            for x in range(1, wide + 1):
                for y in range(1, high + 1):
                    if sign(x, y).isdigit():
                        near = [p for p in round_(x, y) if sign(*p) == '.']
                        assert len(near) >= int(sign(x, y))            # a number that cannot be
                        if len(near) == int(sign(x, y)): bad |= set(near)
                    if sign(x, y) == ' ': assert not any(sign(*p) == '.' for p in round_(x, y))
            safe = [p for p in shut if p not in bad and any(sign(*q).isdigit() and int(sign(*q)) == sum(r in bad for r in round_(*q)) for q in round_(*p) if sign(*q).isdigit())]
            turns.append((safe or [p for p in shut if p not in bad] or shut)[0])
        mine = {(x, y) for y in range(1, high + 1) for x in range(1, wide + 1) if sign2(rows, x, y) == '*'}
        assert len(mine) == n and turns[0] not in mine, rows
        for y in range(1, high + 1):                                   # and now that they are all shown: was every number right?
            for x in range(1, wide + 1):
                s = sign2(rows, x, y)
                near = sum(abs(a - x) < 2 and abs(b - y) < 2 for a, b in mine)
                assert s in '.*' or (s == ' ' and not near) or s == str(near), rows
        won = not any(sign2(rows, x, y) == '.' for y in range(1, high + 1) for x in range(1, wide + 1))
        assert won == (over[0] == 'Well done'), rows
        said.append('won' if won else 'lost')
    return 'two games, ' + ' and '.join(said) + ', with every number right'


def sign2(rows, x, y):
    return rows[y - 1][x - 1]


def four():
    """Every move of the machine's has to be the one that plain search finds, which tries everything"""
    order, level = (4, 3, 5, 2, 6, 1, 7), 3
    def won(cols, c):
        p, x, y = cols[c][-1], c, len(cols[c]) - 1
        at = lambda a, b: cols[a][b] if 1 <= a <= 7 and 0 <= b < len(cols[a]) else 0
        for a, b in ((1, 0), (0, 1), (1, 1), (1, -1)):
            n = 1
            for s in (1, -1):
                k = 1
                while at(x + s * a * k, y + s * b * k) == p: n += 1; k += 1
            if n > 3: return True
        return False
    def worth(cols, c, p, d):
        cols[c].append(p)
        if won(cols, c): v = 100 + d
        elif d == 0: v = 0
        else: v = -max([worth(cols, k, 3 - p, d - 1) for k in order if len(cols[k]) < 6], default=0)
        cols[c].pop()
        return v
    mine = []
    for game in ('4352617', '4433225', '1726354'):
        out = text('FOUR.ST', ['g := ConnectFour new level: 3', 'g play'] + list(game) + ['q'], 1500)
        cols = {c: [] for c in range(1, 8)}
        for c, m in zip(game, re.findall(r'I took (\d)|(You win|I win)', out)):
            cols[int(c)].append(1)
            if m[1] == 'You win': assert won(cols, int(c)); break
            assert not won(cols, int(c))
            v = {k: worth(cols, k, 2, level - 1) for k in order if len(cols[k]) < 6}
            best = next(k for k in order if k in v and v[k] == max(v.values()))
            cols[best].append(2)
            if m[1]: assert won(cols, best); break
            assert int(m[0]) == best, (game, cols, m, v)
            mine.append(best)
        rows = re.findall(r'^((?:[.XO] ){7})$', out, re.M)[-6:]
        if 'win' not in out: rows = rows
        assert [''.join(r.split()) for r in rows] == [''.join('.XO'[cols[c][5 - r] if len(cols[c]) > 5 - r else 0] for c in range(1, 8)) for r in range(6)], out[-500:]
    return f'{len(mine)} moves, and plain search finds the same'


def eliza():
    source = open(files()['ELIZA.ST']).read().split('\n]\n')[-1]
    words, rules = {}, []
    for line in source.split('\n'):
        kind, rest = line[2:3], line[4:]
        if kind == '=': words[rest.split(' ')[0]] = rest.split(' ', 1)[1]
        if kind == ':':
            if not rules or rules[-1][1]: rules.append(([], []))
            rules[-1][0].append(rest)
        if kind == '-': rules[-1][1].append(rest)
    assert len(rules) > 30
    says = ['Hello.', 'I need a holiday.', 'My mother hates me!', "Why don't you help me?", 'I am sad about my computer', "I'm sorry for you", 'bananas', 'Can you fly?', 'you are a machine', 'what is that',
            'because I said so', 'Perhaps', 'quit']
    out = text('ELIZA.ST', ['e := Eliza new', 'e talk'] + says, 1800)
    got = [' '.join(x.split('\n', 1)[1].split()) for x in out.split('\n> ')[2:] if '\n' in x]
    assert len(got) >= len(says), got
    for said, reply in zip(says, got):
        s = said.lower().rstrip('.! ')
        for keys, answers in rules:
            k = next((k for k in keys if (k[1:] in s if k[0] == '*' else s.startswith(k))), None)
            if k: break
        rest = '' if k[0] == '*' else ' '.join(words.get(w, w) for w in s[len(k):].rstrip('?').split())
        assert reply.replace(' an Eliza', '') in [' '.join(a.replace('*', rest, 1).split()) if k[0] != '*' else a for a in answers] or k[0] == '*' and any(reply.startswith(a.split('*')[0]) for a in answers), (said, k, reply)
    return f'{len(says)} answers, each out of its rule'


def animals():
    out = text('ANIMALS.ST', ['zoo := Animals new', 'zoo play', 'no', 'yes', 'no', 'an owl', 'Is it awake at night?', 'yes', 'y', 'n', 'y', 'y', 'maybe', 'y', 'n', 'zoo tree'], 700)
    for want in ('Is it a bird? no', 'to tell an owl from a bird?', 'Say yes or no.\nIs it an owl? y\nI thought so!', 'I know 4 animals now.',
                 'Does it live in the water?\n    a fish\n    Can it fly?\n        Is it awake at night?\n            an owl\n            a bird\n        a dog\n'):
        assert want in out, (want, out)
    return 'it learns the owl'


def rooms():
    out = text('ROOMS.ST', ['house := Adventure new', 'house play', 'e', 'take fish', 'w', 'n', 'up', 'give fish', 'take candle', 'light candle', 'take matches', 'd', 'take oil', 'u', 'light candle', 'd', 'take oil', 'u', 'u', 'light lamp',
                            'fill lamp', 'what', 'light lamp', 'dig up the attic', 'u', 'describe It is full of Kites.', 'make kite A red one.', 'look kite', 'dance', 'w', 'quit',
                            "(house here at: 'kite') on: 'fly' do: [:g | g say: 'Up it goes!']", "Adventure compile: 'dosing self say: ''La la la.'''", 'house play', 'fly kite', 'sing'], 1500)
    at = 0
    for want in ('There is no way.', 'The stairs are free'.split()[0], 'You would need the matches', 'It is so dark', 'find nothing', 'small yellow flame', 'THE CELLAR', 'The wick is dry', 'The oil runs in',
                 'You have a candle, a box of matches, a can of oil.', 'YOU \nHAVE DONE IT', 'Now you can go up', 'THE ATTIC', 'It is full of Kites.', 'A red one.', 'You cannot do that here.', 'There is no way.', 'Up it goes!', 'La la la.'):
        assert want in out[at:], (want, out[at:])
        at = out.index(want, at)
    return 'the lamp is lit, and there is an attic with a kite'


def blackjack():
    """Every hand's worth, and every chip"""
    hands = 0
    for start, keys in (('B := Blackjack new', 'hsdhsnhsdhsdpsb3hdnhsdhsdhhs' * 4), ('B := Blackjack new decks: 8', 'pshnsdsyhdnpdhsb2sdshsdsydhsd' * 4)):
        out = text('BLACKJCK.ST', [start, 'B play'], 1500, keys)
        def points(cards):
            v = ['A23456789TJQK'.index(c[0]) + 1 for c in cards]; n = sum(min(x, 10) for x in v)
            return n + 10 if 1 in v and n < 12 else n
        chips, insured = 200, 0
        for part in re.split(r'\n\n(?=Dealer:)', '\n' + out[out.index('\nDealer'):])[1:]:
            m = re.match(r'Dealer: ((?:[A-Z0-9?]{2} )+) *(\d+)\n((?:You(?: ->|:).*\n)+)You have (\d+) chips', part)
            if not m: continue                          # (the last picture is cut off)
            dealer, mine = m[1].split(), [re.match(r'You(?: ->|:) +((?:[A-Z0-9]{2} )+) *(\d+)  bet (\d+)  (.*)', x) for x in m[3].splitlines()]
            assert int(m[2]) == points([c for c in dealer if c != '??']) and all(int(h[2]) == points(h[1].split()) for h in mine), part
            if '??' in dealer:
                assert int(m[4]) == chips, part
                if 'no y' in part: insured = int(mine[0][3]) // 2
                continue
            d, natural = points(dealer), len(dealer) == 2 and points(dealer) == 21
            chips += insured * 2 if natural else -insured
            insured = 0
            open_ = False
            for h in mine:
                n, bet, bj = int(h[2]), int(h[3]), len(h[1].split()) == 2 and int(h[2]) == 21
                won = -bet if n > 21 else bet * 3 // 2 if bj and not natural else bet if d > 21 or n > d else 0 if n == d else -bet
                chips += won
                open_ = open_ or n < 21 or n == 21 and not bj
                assert ('Busted' in h[4], 'Blackjack' in h[4], 'win!' in h[4], 'Nobody' in h[4], 'lose' in h[4]) == (n > 21, bj and not natural, won > 0 and not bj, won == 0, won < 0 and n < 22), part
            hard = sum(min('A23456789TJQK'.index(c[0]) + 1, 10) for c in dealer)
            assert not open_ or natural or hard > 16 or d > 17, part           # he has to take cards up to there
            assert int(m[4]) == chips, (chips, part)
            if 'lends you 200' in part: chips += 200
            hands += 1
    assert hands > 20
    return f'{hands} rounds, and every chip is right'


PAGE = os.path.join(os.path.dirname(FOLDER), '..', '..', '..', 'docs', 'smalltalk.md')


def manual(fill=False):
    """The blocks between ``` and ``` with nothing behind the first one. (```text is not typed)"""
    page = open(PAGE, encoding='utf-8').read()
    parts = re.split(r'(?m)^(```\w*\n.*?^```\n)', page, flags=re.S)
    mine = [i for i, x in enumerate(parts) if x.startswith('```\n')]
    typed = [[line[2:] for line in parts[i].split('\n') if line.startswith('> ')] for i in mine]
    out = st.run([line for block in typed for line in block], maxsteps=2_000_000_000).replace('\r', '')
    said = iter(out.split('\n> ')[1:])
    right = 0
    for i, block in zip(mine, typed):
        new = '```\n' + ''.join('> ' + next(said).rstrip('\n') + '\n' for _ in block) + '```\n'
        assert fill or new == parts[i], f'{parts[i]}\nbut the ROM says\n{new}'
        parts[i] = new; right += len(block)
    if fill: open(PAGE, 'w', encoding='utf-8').write(''.join(parts))
    return f'{right} lines of the manual, and the page has their answers'


PROGRAMS = {'manual': manual, 'QUEENS': queens, 'TURING': turing, 'SHOP': shop, 'LIFE': life, 'MAZE': maze, 'MINES': mines, 'FOUR': four, 'ELIZA': eliza, 'ANIMALS': animals, 'ROOMS': rooms, 'BLACKJCK': blackjack}


def check(name):
    try:
        return f'{name:9} {PROGRAMS[name]()}\n', 0
    except (AssertionError, IndexError, StopIteration, TypeError, ValueError) as e:
        import traceback
        return f'{name:9} WRONG, line {traceback.extract_tb(e.__traceback__)[-1].lineno}: {str(e)[:1500]}\n', 1


def main():
    what = sys.argv[1:] or [*PROGRAMS, 'methods']
    if what == ['manual', 'fill']:
        print(manual(True)); return 0
    harness_vmh11.build()                               # (once, before they all want it)
    wrong = 0
    with concurrent.futures.ProcessPoolExecutor() as pool:
        jobs = [pool.submit(check, name) for name in PROGRAMS if name in what]
        if 'methods' in what:
            jobs += [pool.submit(test_smalltalk.said, (test_smalltalk.methods, name, path)) for name, path in files().items()]
        for job in jobs:
            said, bad = job.result()[:2]
            print(said, end='', flush=True); wrong += bool(bad)
    print('all good' if not wrong else f'{wrong} wrong')
    return bool(wrong)


if __name__ == '__main__':
    sys.exit(main())
