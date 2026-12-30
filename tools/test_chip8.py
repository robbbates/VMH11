#!/usr/bin/env python3
"""Tests of ROM bank 17, CHIP-8: chip8.bin on tools/model.c, beside a second CHIP-8 in Python (tools/ref_chip8.py).

    python3 tools/test_chip8.py                 all of it but the suite: some minutes
    python3 tools/test_chip8.py games [NAME]    the 50 games, 20 seconds each, with random keys: every instruction, every dot
    python3 tools/test_chip8.py times           is the ROM's count of its own steps right? And how much time is left over
    python3 tools/test_chip8.py keys            the panel, the keyboard, and the commands
    python3 tools/test_chip8.py list            the list, the card, and what can be wrong with it
    python3 tools/test_chip8.py wrong           games that do what no CHIP-8 can
    python3 tools/test_chip8.py quirks          random programs with all of the quirks, those too that none of the 50 has
    python3 tools/test_chip8.py suite FOLDER    Timendus' test suite, from a folder with its bin/*.ch8. It is under the GPL, so
                                                it is not in this repository: https://github.com/Timendus/chip8-test-suite
"""
import collections
import multiprocessing
import os
import random
import sys
import zlib

import chip8
from chip8 import FRAME, ON_KEYBOARD, Machine, Wrong, check
from ref_chip8 import Chip8

ALL = chip8.lines()


def one_game(data, line, panel=False, seed=1, extra=None):
    """A machine with this one game on its card, and the game begins."""
    m = Machine(panel, chip8.card({'CHIP8.TXT': ('GAME.CH8|' + line + '\n').encode(), 'GAME.CH8': data, **(extra or {})}), seed)
    m.start()
    m.type('\r')
    check(m.lib.cb_until(m.names['GOON'], 5 * 7372800) >= 0, 'the game does not start: ' + m.look().text())
    m.frame()                                           # (the clock starts here)
    return m


def same_picture(m):
    """Stop the game, let everything be sent, and the terminal shows the dots that are in SCR. (follow has seen to it that those are right)"""
    m.type('p')
    m.frames(3)
    check(m.cell('PAUSED') == 1, 'P does not stop it')
    m.quiet()
    check(m.shown() == m.rows(), 'the terminal does not show the dots')
    m.type('p')


def play(file, seconds, seed, panel):
    speed, quirks, title, author, keys = ALL[file]
    m = one_game(chip8.game(file), f'{speed}|{quirks}|{title}|{author}|{keys}', panel, seed)
    ref = Chip8(chip8.game(file), quirks.replace('H', ''))
    r = random.Random(seed)
    steps = short = most = 0
    left = []
    held = 0
    for f in range(int(seconds * 60)):
        if panel and f % 9 == 0:                        # none, one or two keys, for 9 frames
            down = r.sample(range(16), r.choice((0, 1, 1, 1, 2)))
            m.press(*(f'{k:X}' for k in down))
            held = sum(1 << k for k in down)
        elif not panel and f % 25 == 0: m.type(ON_KEYBOARD[r.randrange(16)].lower())
        waits = ref.waits
        n, count, rested = m.follow(ref, held if panel else None)
        steps += n
        left.append(rested)
        short += count < speed and not ('V' in quirks and ref.drawn) and ref.waits is None and waits is None
        m.look()
    if panel: m.press(); m.follow(ref, 0)
    same_picture(m)
    m.done()
    left.sort()
    return steps / (seconds * 60), short, left[0], left[len(left) // 2]


def games(name=None):
    print('50 games, each beside the reference: every register before every instruction, memory and dots in every frame, and the terminal at the end')
    print(f'{"":14}steps in a frame   left over: least, usually   frames with too few instructions')
    jobs = [(file, 20, k + 1, panel) for k, file in enumerate(ALL) if not name or name.upper() in file for panel in (False, True)]
    chip8.setup()
    bad = 0
    with multiprocessing.Pool() as pool:
        for (file, _, _, panel), said in zip(jobs, pool.imap(played, jobs)):
            bad += isinstance(said, str)
            if not isinstance(said, str):
                mean, short, least, usual = said
                said = f'{mean:9.0f}   {least / FRAME:6.0%} {usual / FRAME:6.0%}   {short or ""}'
            print(f'{file:13}{"panel" if panel else "typed":6}{said}', flush=True)
    if bad: raise SystemExit(f'{bad} went wrong')


def played(job):
    try:
        return play(*job)
    except Wrong as e:
        return ' ' + str(e)


# ---- Timendus' suite. Each picture was looked at once, and every line of it had its tick: these are the sums of those pictures
SUITE = [('1-chip8-logo', '', 4, 0x1b4f3b58),
         ('2-ibm-logo', '', 3, 0x38ce2800),
         ('3-corax+', '', 5, 0x938b60da),
         ('4-flags', '', 8, 0x25bc318e),
         ('5-quirks', '1', 30, 0x06140b09),
         ('6-keypad', '1', 5, 0x56a0255f),
         ('6-keypad', '2', 5, 0x9685ce6f),
         ('6-keypad', '3', 5, 0xcb025eb2),
         ('7-beep', '', 3, 0x2e08bed3)]


def suite(folder):
    for name, key, seconds, right in SUITE:
        data = open(os.path.join(folder, 'bin', name + '.ch8'), 'rb').read()
        m, ref = one_game(data, '15|CVL|t|a|k', True), Chip8(data, 'CVL')
        for f in range(seconds * 60):
            if f == 60 and key: m.press(key)            # (the test's menu)
            if f == 66: m.press()
            if name == '6-keypad' and f == 150: m.press('5')
            if name == '6-keypad' and key == '3' and f == 170: m.press()
            m.follow(ref)
        picture = zlib.crc32(ref.picture().encode())
        print(f'{name:14}{key:2} {"as it should be" if picture == right else f"another picture: {picture:#x}"}')
        if picture != right: print(ref.picture()); raise SystemExit(1)
        if name == '7-beep': check(m.look().bells > 10, 'no sound')
        m.done()


# ---- the time
def timed(job):
    k, file = job
    speed, quirks, *_ = ALL[file]
    m, ref, r = one_game(chip8.game(file), f'{speed}|{quirks}|t|a|k', False, k), Chip8(chip8.game(file), quirks.replace('H', '')), random.Random(k)
    m.costs = []
    for f in range(400):
        if f % 25 == 0: m.type(ON_KEYBOARD[r.randrange(16)])
        m.follow(ref)
    return [(kind, real, counted, rows) for kind, real, counted, rows in m.costs if counted < 512 and real < counted + 400]


def times():
    """The ROM says after each piece of work how long it took. Here is how right it is, for the pieces with no tick in them"""
    chip8.setup()
    took = collections.defaultdict(list)
    with multiprocessing.Pool() as pool:
        for costs in pool.imap(timed, enumerate(ALL)):
            for kind, real, counted, rows in costs: took[kind].append((real, counted))
    print('instruction   how many   steps: least, usual   counted, on average   how far off')
    for kind in sorted(took):
        all_ = sorted(took[kind])
        n = len(all_)
        usual, off = all_[n // 2][0], sum(real - counted for real, counted in all_) / n
        print(f'{kind:12}{n:10}{all_[0][0]:12}{usual:8}{sum(c for _, c in all_) / n:16.0f}{off:18.1f}')
        check(n < 30 or abs(off) < 0.08 * usual + 5, f'{kind} is counted wrongly')


# ---- the keys
def pressed(m):
    return m.cell('PK0') | m.cell('PK1') << 8 | (m.cell('PK2') & 0x17) << 16


def how_long(m, text, frames=80):
    """Type it, and say which frames a key is down in: [(from, to)]"""
    m.type(text)
    out, down = [], None
    for f in range(frames):
        m.frame()
        now = pressed(m) != 0
        if now and down is None: down = f
        if not now and down is not None: out.append((down, f)); down = None
    return out + ([(down, frames)] if down is not None else [])


STILL = bytes((0x12, 0x00))                             # a game that does nothing: go to where you are


def keys():
    m = one_game(STILL, '15|-|t|a|k')
    order = [1 << 8 * (k // 6) + k % 6 + (k % 6 > 2) for k in range(16)]
    for k, c in enumerate(ON_KEYBOARD):                 # each key, in both cases
        for c in (c, c.lower()):
            m.type(c); m.frames(4)
            check(pressed(m) == order[k], f'{c} is not key {k:X}')
            m.type(' '); m.frames(3)
            check(pressed(m) == 0, 'space does not let go')
    for c, k in ('A', 5), ('B', 8), ('C', 9), ('D', 7):
        m.type(f'\x1b[{c}'); m.frames(4)
        check(pressed(m) == order[k], f'arrow {c} is not key {k}')
        m.type(' '); m.frames(3)
    m.frames(20)
    spans = how_long(m, 'w')
    check(len(spans) == 1 and spans[0][1] - spans[0][0] == 8, f'a typed key is down in frames {spans}, not for 8')
    m.type('w'); m.frames(4); m.type('a'); m.frames(3)
    check(pressed(m) == order[7], 'another key does not take its place')
    print('typed keys: each of the 16, the arrows, space, one after the other: right')

    m = one_game(STILL, '15|H|t|a|k')                   # a held key, as Picoterm sends it: half a second, and then every 50 ms
    spans = how_long(m, 'w')
    check(len(spans) == 1 and spans[0][1] - spans[0][0] == 36, f'in a game with H it is down in frames {spans}, not for 36')
    down = 0
    m.type('w')
    for f in range(120):
        if f >= 30 and f % 3 == 0: m.type('w')
        m.frame()
        down += pressed(m) != 0
    check(down >= 118, f'a held key was down in {down} frames of 120')
    left = 0
    while pressed(m): m.frame(); left += 1
    check(left <= 8, f'a key that is let go stays down for {left} frames')
    print(f'a held key in a game with H: down all the time, and up {left} frames after the last repeat')

    for panel in (False, True):                         # the commands
        m = one_game(chip8.game('BR8KOUT.CH8'), '7|H|t|a|k', panel)
        def give(typed, key):
            if panel: m.press(key); m.frames(3); m.press(); m.frames(3)
            else: m.type(typed); m.frames(6)
        speed = lambda: m.cell('SPEEDL') + 256 * m.cell('SPEEDH')
        m.frames(100)
        give('p', 'P'); check(m.cell('PAUSED') == 1, 'P does not stop it')
        at = m.bytes(0xFE00, 0x30)[0x10:0x26]
        m.frames(30); check(m.bytes(0xFE00, 0x30)[0x10:0x26] == at, 'it runs while it stands still')
        give('p', 'P'); check(m.cell('PAUSED') == 0, 'P does not let it go on')
        said = [speed()]
        for _ in range(30): give('+', '+'); said.append(speed())
        check(said[:4] == [7, 9, 12, 16] and said[-1] == 2047 and said == sorted(said), f'faster: {said}')
        for _ in range(45): give('-', '-'); said.append(speed())
        check(said[-1] == 1 and said[31:] == sorted(said[31:], reverse=True), f'slower: {said}')
        look = [tuple(m.bytes(0xFE00 + m.names['LOOK'], 4))]
        for n in range(3):
            give('p', 'P'); give('\t', 'N'); m.quiet()
            look.append(tuple(m.bytes(0xFE00 + m.names['LOOK'], 4)))
            check(m.shown() == m.rows(), f'other characters, {look[-1]}: not the same dots')
            check(m.terminal.all256 == (look[-1][1] > 127), 'ESC F and ESC G')
            give('p', 'P')
        check(len(set(look)) == 3 and look[0] == look[3], f'the characters: {look}')
        give('p', 'P'); give('\r', 'G'); m.frames(20)
        check(m.cell('PAUSED') == 0 and speed() == 1, 'again: it still stands still, or the speed has changed')
        check(not m.terminal.cursor, 'the cursor is on in a game')
        give('\x1b', 'S'); m.frames(10); m.quiet()
        check(m.cell('MODE') == 1 and 'Arrows choose' in m.look().text() and m.terminal.cursor and not m.terminal.all256, 'no way back to the list')
        m.done()
        print('commands from the', 'panel' if panel else 'keyboard', 'and three kinds of dots: right')


# ---- the list
def chosen(m):
    row = [line for line in m.look().text().split('\n') if line.startswith('>')]
    check(len(row) == 1, f'{len(row)} lines are marked')
    return row[0][2:24].strip()


def first_five():
    """The ROM's own list, from the source: [(speed, quirks, title, author, keys)]"""
    import re
    source = open(chip8.ROM[:-4] + '.asm').read()
    return [line.split('|') for line in re.findall(r'TEXT "\*\d\|(.*?)\\n', source)], re.findall(r'GAME\d:  TEXT software/(\S+)', source)


def the_list():
    lines, files = first_five()
    for line, file in zip(lines, files):                # the ROM's own games are the files, and its lines say what CHIP8.TXT says
        speed, quirks, title, author, about = ALL[file]
        check((int(line[0]), line[1].replace('-', ''), line[2].lower(), *line[3:]) == (speed, quirks, title.lower(), author, about), f'{file}: the ROM says {line}')
    m = Machine()                                       # no card
    m.start()
    for name, page in ('M_PLAIN1', 'TXT'), ('M_NOT', 'TXTB'):       # each page's last text ends in it: SAY finds them by the low byte
        at = m.names[name]
        check(at + m.bytes(at, 256).index(0) < m.names[page] + 256, f'the texts in page {page} are too long')
    for k, file in enumerate(files):
        check(chosen(m).lower() == ALL[file][2].lower(), f'the list has {chosen(m)}')
        check(all(x in m.look().text() for x in (ALL[file][3], f'{ALL[file][0]}/frame')), 'who made it, and how fast')
        m.type('\r'); m.frames(12)
        data = chip8.game(file)
        check(m.bytes(m.names['COPY'], 3584) == data.ljust(3584, b'\0'), f'{file} is not the one in the ROM')
        m.type('\x1b'); m.frames(12); m.quiet()
        m.type('\x1b[B'); m.quiet()
    check(chosen(m).lower() == ALL[files[-1]][2].lower(), 'down goes past the last')
    m.done()
    print('no card: five games, and they are the files')

    image = {file: chip8.game(file) for file in ALL}
    image['CHIP8.TXT'] = open(os.path.join(chip8.places.CHIP8, 'CHIP8.TXT'), 'rb').read()
    extra = {'MINE.CH8': STILL, 'A.CH8': STILL, 'NOTES.TXT': b'hello', 'ABCDEFGH.CH8': STILL, 'X.CH80': STILL, 'CH8': STILL}
    m = Machine(card=chip8.card({**image, **extra}))
    m.start()
    want = [line[2] for line in ALL.values()] + sorted(f for f in extra if f.endswith('.CH8'))
    seen = []
    for _ in want:
        seen.append(chosen(m)); m.type('\x1b[B'); m.quiet()
    check(seen[:50] == [t[:22] for t in want[:50]] and sorted(seen[50:]) == want[50:], f'the list is {seen}')
    for _ in range(3): m.type('\x1b[D'); m.quiet()
    check(chosen(m) == seen[0], 'a page back')
    m.type('\x1b[C'); m.quiet(); check(chosen(m) == seen[19], 'a page on')
    m.type('\x1b[A'); m.quiet(); check(chosen(m) == seen[18], 'up, to the page before')
    m.type('\x1b[D'); m.quiet()
    for _ in range(18): m.type('\x1b[A'); m.quiet()
    for file in ALL:                                    # each comes off the card as it is
        m.type('\r'); m.frames(4)
        check(m.lib.cb_until(m.names['FRAME'], 7372800) >= 0 and m.cell('MODE') == 0, f'{file} does not start')
        check(m.bytes(m.names['COPY'], 3584) == image[file].ljust(3584, b'\0'), f'{file} is not what is on the card')
        m.type('\x1b'); m.frames(12); m.quiet(); m.type('\x1b[B'); m.quiet()
    m.type('\r'); m.frames(30)
    check(m.cell('SPEEDL') == 15 and m.cell('QCLIP') and m.cell('QWAIT') and m.cell('QLOGIC') and not m.cell('QSHIFT'), 'a file that the list does not know')
    m.done()
    print('a card with the 50, and three that its list does not know: the list, its pages, and every game as it is on the card')

    def says(card, text, *typed):
        m = Machine(card=card)
        m.start()
        for t in typed:
            if t == 'pull': m.lib.cb_card_out()
            else: m.type(t); m.frames(30); m.quiet()
        check(text in m.look().text(), f'"{text}" is not on the screen:\n{m.look().text()}')
        m.type('\x1b[B'); m.quiet()                     # and it goes on
        m.done()
    line = b'GAME.CH8|15|-|A game|me|its keys\n'
    says(chip8.card({'CHIP8.TXT': line}), 'This is not on the card', '\r')
    says(chip8.card({'CHIP8.TXT': line, 'GAME.CH8': bytes(3585)}), 'Too big', '\r')
    says(chip8.card({'CHIP8.TXT': line, 'GAME.CH8': bytes(70000)}), 'Too big', '\r')
    says(chip8.card({'CHIP8.TXT': line, 'GAME.CH8': STILL}), 'No card', 'pull', '\r')
    says(chip8.card({'CHIP8.TXT': b'; ' + bytes([65]) * 16000}), 'Too big')
    says(b'junk' * 1000, 'Not formatted')
    says(chip8.card({'CHIP8.TXT': b''}), 'CHIP-8')
    says(chip8.card({'CHIP8.TXT': b'\r\n;x\r\n\r\nGAME.CH8|12\r\n', 'GAME.CH8': STILL}), 'P pause', '\r')
    big = chip8.card({'CHIP8.TXT': line, 'GAME.CH8': b'\x12\x00' + bytes(range(1, 256)) * 14 + bytes(12)})
    says(big, 'P pause', '\r')
    says(chip8.card({'CHIP8.TXT': b''.join(b'G%d.CH8|1|-|%d|a|k\n' % (n, n) for n in range(300))}), 'CHIP-8', '\x1b[A')
    says(chip8.card({f'G{n}.CH8': STILL for n in range(200)}), 'Slippery Slope by', '\r')
    print('no such file, too big, no card, a card of another kind, and strange lists: right')


# ---- games that are wrong
def wrong():
    for program, text in ((b'\x00\x00', 'no instruction of a CHIP-8 at 200'), (b'\x60\x01\xF0\x99', 'no instruction of a CHIP-8 at 202'),
                          (b'\x80\x08', 'at 200'), (b'\x51\x21', 'at 200'), (b'\x91\x2F', 'at 200'), (b'\xE0\x00', 'at 200'), (b'\x01\x23', 'at 200'),
                          (b'\x00\xEE', 'nothing had called at 200'), (b'\x22\x00', 'More than 16 calls deep at 200')):
        m = one_game(program, '15|-|t|a|k')
        m.frames(3); m.quiet()
        check(text in m.look().text(), f'{program.hex()}: "{text}" is not on the screen:\n{m.look().text()}')
        m.type('p'); m.frames(10)
        check(m.cell('PAUSED') != 0, 'a broken game goes on after P')
        m.type('\r'); m.frames(12); m.quiet()
        check(text in m.look().text(), 'again is not the same')
        m.type('\x1b'); m.frames(12); m.quiet()
        check(m.cell('MODE') == 1, 'no way out')
        m.done()
    # 16 calls and back; a pointer that runs over the end of memory; any rubbish at all does no harm to the ROM
    program = b''.join(bytes((0x22, 2 * n + 2)) for n in range(16)) + b'\x12\x20'
    m, ref = one_game(program, '15|-|t|a|k'), Chip8(program)
    for _ in range(5): m.follow(ref)
    check(len(ref.stack) == 16, '16 calls')
    r = random.Random(7)
    for k in range(60):
        data = bytes(r.randrange(256) for _ in range(600))
        m, ref = one_game(data, f'{r.choice((7, 200))}|{r.choice(("-", "SIJCVL", "SJ", "IL"))}|t|a|k', seed=k), None
        m.type('p')
        m.frames(20)
        m.type('p')
        m.type('\x1b'); m.frames(12); m.quiet()
        check(m.cell('MODE') == 1, 'no way out of rubbish')
        m.done()
    print('games that are wrong: each says so, and where. And rubbish does no harm')


def quirks():
    """S, I and J: none of the 50 has them. Programs of random sums, jumps and stores, beside the reference"""
    r = random.Random(3)
    for k in range(40):
        q = ''.join(c for c in 'SIJCVL' if r.random() < .5)
        code = []
        for _ in range(200):
            x, y = r.randrange(16), r.randrange(16)
            code.append(r.choice((0x6000 | x << 8 | r.randrange(256), 0x8000 | x << 8 | y << 4 | r.choice((0, 1, 2, 3, 4, 5, 6, 7, 14)), 0x7000 | x << 8 | r.randrange(256),
                                  0x3000 | x << 8 | r.randrange(256), 0x5000 | x << 8 | y << 4, 0x9000 | x << 8 | y << 4)))
            if r.random() < .3:                         # I somewhere above the program, and something done with it there
                code += [0xA000 | r.randrange(0x900, 0xF00), r.choice((0xF01E, 0xF029)) | x << 8]
                code += [r.choice((0xF033 | y << 8, 0xF055 | y << 8, 0xF065 | y << 8, 0xD000 | x << 8 | y << 4 | r.randrange(1, 16))) for _ in range(3)]
        table = 512 + 2 * (len(code) + 3)               # BNNN: with V0 = 0 it goes to the first of eight jumps, and with J and V2 to V7 further on
        code += [0x6000, 0x6000 | (table >> 8) << 8 | 6, 0xB000 | table] + [0x1200] * 8
        data = b''.join(c.to_bytes(2, 'big') for c in code)
        m, ref = one_game(data, f'100|{q or "-"}|t|a|k', seed=k), Chip8(data, q)
        for _ in range(60): m.follow(ref)
        same_picture(m)
        m.done()
    print('40 random programs with random quirks: right')


def main():
    what = sys.argv[1:] or ['games', 'times', 'keys', 'list', 'wrong', 'quirks']
    if sys.argv[1:] and what[0] in ('games', 'suite'): globals()[what[0]](*what[1:])
    else:
        for part in what: globals()['the_list' if part == 'list' else part]()
    print('all is well')


if __name__ == '__main__':
    main()
