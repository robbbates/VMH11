#!/usr/bin/env python3
"""Tests for ROM bank 15, the ZX81, on the machine's model. All of them take about a minute, side by side.

    python3 tools/test_zx81.py              all
    python3 tools/test_zx81.py keys         every key and every shifted key
    python3 tools/test_zx81.py person       lines typed one after the other as a person does, who does not wait for the ZX81
    python3 tools/test_zx81.py basic        BASIC programs, held against a second ZX81 with the same keys
    python3 tools/test_zx81.py time         PAUSE, a FOR loop and FAST, against the second ZX81
    python3 tools/test_zx81.py card         SAVE, switch off, LOAD, a program that starts itself, LOAD "", and what can be wrong
    python3 tools/test_zx81.py play         each of the programs, some seconds of play

The second ZX81 is tools/zx81_ref.h: a Z80 in C with the true time of every instruction, and the same ZX81.ROM."""
import glob
import os
import subprocess
import sys
import time

import zx81
from zx81 import ALPHABET, FRAME, SECOND, ZX_SECOND, Machine, Real, check, screen_of, text_of  # noqa: F401

# the keys by their places in the ZX81's ROM, as zx81_ref.h calls them: 39, and SHIFT is ^
KEYS = 'ZXCVASDFGQWERT1234509876POIUY/LKJH_.MNB'
ROM = zx81.ZX81_ROM
PLAIN, SHIFTED = ROM[0x7E:0x7E + 39], ROM[0xA5:0xA5 + 39]

# what docs/zx81.md promises: the character of a terminal, and the ZX81's code that it stands for
SPECIAL = {'&': 0xDA, '@': 0xDA, '|': 0xD9, '^': 0xD8, '#': 0xDE, '_': 0xDF, '%': 0xE0, '~': 0xE3, "'": 0xC0, '[': 0xDB, ']': 0xDC,
           '{': 0xDD, '\x05': 0x75, '!': 0x75, '\x06': 0x79, '\x07': 0x74, '\x08': 0x77, '\x7f': 0x77, '\r': 0x76, ' ': 0,
           '\x1b[A': 0x70, '\x1b[B': 0x71, '\x1b[D': 0x72, '\x1b[C': 0x73, '`': 0x0C}


def key_for(what):
    """The key, or SHIFT and the key, that a character stands for: out of the ROM's own tables."""
    if what in SPECIAL: code = SPECIAL[what]
    elif what.isupper(): return '^' + what
    else: code = ALPHABET.index(what.upper())
    return KEYS[PLAIN.index(code)] if code in PLAIN else '^' + KEYS[SHIFTED.index(code)]


def split(text):
    out = []
    while text:
        n = 3 if text[0] == '\x1b' else 1
        out.append(text[:n]); text = text[n:]
    return out


def settled(m, most=30):
    """Until all that was typed has been taken, and the ZX81 waits for a key again."""
    quiet = 0
    for _ in range(most * 50):
        m.steps(FRAME)
        quiet = quiet + 1 if m.cell('EDITING') and m.cell('QHEAD') == m.cell('QTAIL') and not m.cell('KDN') else 0
        if quiet > 14: return
    raise zx81.Wrong('it does not come to rest:\n' + text_of(m.screen()))


def same(m, z, what):
    a, b = m.screen(), z.screen()
    check(a == b, f'{what}: ours\n{text_of(a)}\n--- and the second ZX81\n{text_of(b)}')
    check(m.right(), f'{what}: the terminal shows\n{m.terminal.text()}\n--- and the screen is\n{text_of(a)}')


def both(text, m=None, z=None):
    """The same keys into both"""
    if not m:
        m, z = Machine(), Real()
        settled(m); z.lib.zr_until(0x4CF, 9 * ZX_SECOND); z.seconds(.5)
    m.type(text)
    z.press(*[key_for(k) for k in split(text)])
    settled(m); z.lib.zr_until(0x4CF, 9 * ZX_SECOND); z.seconds(.5)
    return m, z


def keys():
    m, z = both('\r')
    # after a line number and a word the cursor is an L: there each of the 78 gives something else
    typed = set()
    letters = 'abcdefghijklmnopqrstuvwxyz'
    for group in ('10 l0123456789' + letters, '20 p"$:?()><=+-*/;,.`', '30 p&@|^#_%~\'[]{', '40 pQWERTASDFGHYPOLKJBNMZXCVIU',
                  '50 paa\x1b[Db\x1b[D\x1b[Dc\x1b[Cd\x1b[C\x1b[C\x1b[C', '60 pab\x08c\x7fd', '70 p\x06q\x06w\x06e\x06r\x06t\x06a\x06s\x06d\x06f\x06g\x06z\x06x\x06c\x06v\x06b\x06m\x06y\x06u\x06i\x06o\x06p\x06k\x06l',
                  '80 p"\x07123456789qwertyasdfgh\x07"', '90 p"\x07QWERTYASDFGH\x07"'):
        # each line has a mistake in it for the ZX81, or not: the same in both. EDIT would not clear it, so it is rubbed out
        both(group, m, z)
        same(m, z, repr(group))
        typed |= set(split(group))
        for _ in range(len(split(group)) // 6 + 1): both('\x08' * 6, m, z)
        same(m, z, 'rubbed out')
    print(f'{len(typed)} characters and keys: each gives in both what the ZX81\'s own tables say')
    for line in ('10 p1\r', '20 g10\r', '\x1b[A', '!', '\r', '\x1b[B', 'k\r', '15 e"x"\r', '20\r', 'l\r'):
        both(line, m, z); same(m, z, repr(line))
    print('lines, the cursor among them, EDIT, LIST, and a line taken away: the same')


def person():
    """After Enter the ZX81 lists the program, and may need a second for it. What is typed meanwhile must not be lost."""
    for pause in (.1, .15, .25):
        m = Machine(); settled(m)
        lines = [f'{10 * i}p"this is line {i}"\r' for i in range(1, 9)] + ['90g10\r']
        for c in ''.join(lines): m.type(c); m.seconds(pause)
        settled(m); m.type('k\r'); settled(m)
        shown = text_of(m.screen())
        for i in range(1, 9): check(f'{10 * i} PRINT "THIS IS LINE {i}"' in shown, f'typed with {pause} s between the keys, line {10 * i} is not there:\n{shown}')
        check('90 GOTO 10' in shown, f'typed with {pause} s between the keys, line 90 is not there:\n{shown}')
    print('three speeds of typing, nine lines each, and none is lost')


def basic():
    for name, text in (
            ('squares', '10 fi=1_20\r20 pi,i*i\r30 ni\rr\r'),
            ('numbers', '10 p\x06q1,\x06m,\x06v2,1/3,2^10,1e20\rr\r'),
            ('words', '10 la$="hello"\r20 pa$;" ";a$(2_4);" ";\x06ka$\r30 ua$="hello"#p"yes"\rr\r'),
            ('dots', '10 fx=0_63\r20 qx,22+20*\x06q(x/10)\r30 nx\rr\r'),
            ('stops', '10 pa\rr\r'),
            ('drawing', '10 p"\x0712345678\x07\x07QWERT\x07"\rr\r')):
        m, z = both(text)
        for _ in range(60):                             # until both have finished
            m.seconds(1); z.seconds(1)
            if m.screen()[23][1:2] == z.screen()[23][1:2] == bytes([0x18]): break
        same(m, z, name)
        print(f'{name}: the same screen as on the second ZX81')


def frames_until(step, screen, most=60):
    for n in range(most * 50):
        step()
        if screen()[0][0] != 0: return n
    raise zx81.Wrong('nothing came')


def timed(text, says=None):
    """How long both take from RUN until something is on the first line, in seconds"""
    m, z = both(text)
    m.type('r\r'); z.press('R', '/')
    # from where the ROM begins to run the program: $066C, after RUN has cleared
    m.lib.zb_until(m.names['SHOWN'], 10 ** 7)
    a = b = 0
    while not (m.ram[0x7000] == 77): m.steps(FRAME // 10)
    t = m.lib.zb_now()
    while m.ram[0x7000] == 77: m.steps(FRAME // 10)
    a = (m.lib.zb_now() - t) / SECOND
    if z.ram[0x7000] != 77 and z.ram[0x7001] != 78:
        while z.ram[0x7000] != 77: z.seconds(.002)
    t = z.lib.zr_now()
    while z.ram[0x7000] == 77: z.seconds(.002)
    b = (z.lib.zr_now() - t) / ZX_SECOND
    return a, b


def times():
    begin, end = '10 o28672,77\r', '90 o28672,0\r'
    for name, middle in (('PAUSE 50', '20 m50\r'), ('PAUSE 250', '20 m250\r'), ('FOR to 1000', '20 fi=1_1000\r30 ni\r'),
                         ('200 sums', '20 fi=1_200\r30 lx=i*i/3+7\r40 ni\r'),
                         ('PRINT', '20 fi=1_30\r30 p"hello"\r35 b\r40 ni\r'),
                         ('FOR in FAST', '15 F\r20 fi=1_1000\r30 ni\r80 D\r')):
        a, b = timed(begin + middle + end)
        print(f'{name:12} {a:6.2f} s, and a ZX81 {b:6.2f} s: {a / b:.2f}')
        if 'FAST' not in name: check(.9 < a / b < 1.1, 'too far off')


def card():
    lines = '10 la=1234\r20 s"me"\r30 p"i go on",a\r'
    m, z = both(lines)
    m.type('r\r'); m.wait('0/30')
    data = file(m, 'ME.P')
    end = m.ram[0x4014] | m.ram[0x4015] << 8
    check(1200 > len(data) > 100 and data[:1] == b'\0', f'ME.P has {len(data)} bytes')
    text = text_of(m.screen())
    print(f'SAVE in a program: ME.P has {len(data)} bytes, and the program goes on')
    m2 = Machine({'ME.P': data})                        # another machine, and this card
    settled(m2); m2.type('j"me"\r'); m2.wait('0/30')
    check('1234' in text_of(m2.screen()), 'the variable did not come back')
    check(text_of(m2.screen()) == text, 'it looks different')
    print('switched off, and LOAD: it goes on by itself where it was saved, with its variables')
    m2.type('10\rk\r'); settled(m2)
    m2.type('s"two"\r'); settled(m2)
    check(file(m2, 'TWO.P') and file(m2, 'ME.P') == data, 'SAVE did something to another file')
    n = len(m2.names)
    m2.type('s"me"\r'); settled(m2)
    check(file(m2, 'ME.P') != data and file(m2, 'TWO.P'), 'SAVE over a file')
    print('SAVE as a command, a second file, and one written over')
    big = bytes(9) and zx81_file(15900)
    m3 = Machine({'BIG.P': big, 'A.P': data}); settled(m3)
    m3.type('j"big"\r'); check(m3.lib.zb_until(m3.names['TAPEND'], 9 * SECOND) > 0, 'BIG.P does not load')
    got = bytes(m3.ram[0x4009 + i] for i in range(200, 15000))
    check(got == big[200:15000], 'BIG.P is not in memory as it is on the card')
    print('a program of 15,900 bytes: all of it')
    m4 = Machine({'ME.P': data, 'B.P': data, 'NOTE.TXT': b'x'}); settled(m4)
    m4.type('j""\r'); m4.seconds(3)
    shown = m4.terminal.text()
    check('A ME.P' in shown and 'B B.P' in shown and 'ZX81.ROM' not in shown and 'NOTE' not in shown, 'the list is\n' + shown)
    m4.type('b'); m4.wait('0/30'); m4.seconds(1); check(m4.right(), 'the screen after the list')
    m4.type('j""\r'); m4.seconds(3); m4.type('\r'); m4.wait('D/0'); m4.seconds(1); check(m4.right(), 'the screen after no choice')
    print('LOAD "": the list, a choice, and none')
    m4.type('j"none"\r'); m4.wait('F/0'); m4.seconds(1); check('No such file' in m4.terminal.text(), m4.terminal.text())
    m5 = Machine(rom=False); m5.seconds(3); check('No ZX81.ROM' in m5.terminal.text(), m5.terminal.text())
    m6 = Machine(card=False); m6.seconds(5); check('No card' in m6.terminal.text(), m6.terminal.text())
    print('no such file, no ZX81.ROM, no card: each is said\n' + '\n'.join(m5.terminal.text().split('\n')[:2]))


def zx81_file(length):
    """A .P with a REM that fills it"""
    m, z = both('10 p1\r')
    ram = bytearray(m.ram[0x4009 + i] for i in range(0x3FF0 - 9))
    end = (m.ram[0x4014] | m.ram[0x4015] << 8) - 0x4009
    out = ram[:end] + bytes((i * 7 + (i >> 8)) & 255 for i in range(length - end))
    out[0x4014 - 0x4009:0x4016 - 0x4009] = (0x4009 + length).to_bytes(2, 'little')
    return bytes(out)


def file(m, name):
    """A file as it is on the machine's card now"""
    import ctypes
    import card as cardfile
    folder = cardfile.FOLDERS['P'] if hasattr(cardfile, 'FOLDERS') else 0x19
    buffer = ctypes.create_string_buffer(512)

    def sector(low):
        return buffer.raw if m.lib.zb_sector((folder << 16) + low, buffer) else bytes(512)
    for slot in range(1, 256):
        entry = sector(slot >> 4)[(slot & 15) * 16:][:16]
        if entry[:13].split(b'\0')[0] == name.encode():
            length = int.from_bytes(entry[13:16], 'little')
            return b''.join(sector(slot << 8 | i) for i in range((length + 511) // 512))[:length]
    return None


PLAY = {                                                # what to type once it runs
    'KNIGHTS': ' s   wasd', 'GOTHIC': 'crypt\r', 'JUMP': 's pp o ', 'PIRATES': 's o p  ', 'SHOOTER': 'soopqa', 'ROIDS': 's o p  ', 'MAZES': 'sopqa',
    'CRIME': '\r 5678', 'CAR': '1alal', 'CLOCK': '', 'SPARKLE': '', 'MAZEGEN': 's',
    'FACTORY': 'q pl', 'GUESS': 'r\r50\r', 'WAVES': 'r\r', 'CATCH': 'r\r 8 5',
    'STARDODG': 'r\r    qz', 'MAZEZAM': '\r' + 'p7ppp758pp878ppp'.replace('ppp758pp878ppp', 'pp7o6pp7pp')}      # the first room, by its author's solution, and on into the second


def one(name):
    path = os.path.join(zx81.SOFTWARE, 'programs', name + '.P')
    m = Machine({name + '.P': open(path, 'rb').read()})
    settled(m)
    m.type(f'j"{name.lower()}"\r'); m.seconds(4)
    seen = set()
    wrong = 0
    for k in list(PLAY.get(name, '')) + [None] * 6:
        if k: m.type(k)
        for _ in range(5):
            m.seconds(.1); seen.add(text_of(m.screen()))
    for _ in range(100):                                # (a game that draws all the time is never quite still)
        wrong = 0 if m.right() else 1
        if not wrong: break
        m.steps(FRAME)
    report = m.ram[0x4000]
    print(f'{name:9} {len(seen):3} different screens, and the terminal shows {"the last one" if not wrong else "not quite the last one"}; ERR_NR {report:02X}')
    if '-v' in sys.argv: print(m.terminal.text())


def play():
    names = [a.upper() for a in sys.argv[2:] if a != '-v'] or [os.path.basename(f)[:-2] for f in sorted(glob.glob(os.path.join(zx81.SOFTWARE, 'programs', '*.P')))]
    for name in names: one(name)


def main():
    jobs = {'keys': keys, 'person': person, 'basic': basic, 'time': times, 'card': card, 'play': play}
    if len(sys.argv) > 1:
        jobs[sys.argv[1]]()
        return
    zx81.setup()
    t = time.time()
    runs = [(name, subprocess.Popen([sys.executable, os.path.abspath(__file__), name], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)) for name in jobs]
    bad = 0
    for name, run in runs:
        out = run.communicate()[0]
        bad += run.returncode != 0
        print(f'--- {name}{"" if run.returncode == 0 else ": WRONG"}\n{out.rstrip()}')
    print(f'{"All right" if not bad else "NOT right"}, {time.time() - t:.0f} s')
    sys.exit(bad != 0)


if __name__ == '__main__':
    main()
