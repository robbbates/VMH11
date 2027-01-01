#!/usr/bin/env python3
"""Test the terminal, ROM bank 29, against a second VT100 that is written here, and three terminals to show it on.

    python3 tools/test_term.py [PART ...] [--long] [--seed N]

The ROM runs on the fast model with a second UART (tools/term_bench.c), and both lines take their real time. The modem is played here: Modem does what Zimodem's source says.

Three things are held against each other after each piece of what the other side says:
    Host        what a VT100 would show: a plain one, written from the list in docs/terminal.md, that knows nothing of how the ROM does it
    the copy    what the ROM has in its RAM
    Shown       what our own terminal shows, from the bytes that the ROM sent to it: a Picoterm with its 30 rows and without a part that scrolls, the simulator page's
                with 24, and a window on a PC with 40 rows of 100. Each accepts only what it knows: anything else is an error

    start       no card, no modem, a modem at 1,200 baud, no SD card, no phone book, RESET during a call
    orders      every order by itself, in many places of the screen
    random      orders and letters by the thousand, in any order, cut anywhere
    letters     CP437 and UTF-8 in, and plain ASCII, CP437 and UTF-8 out
    telnet      what is asked and answered, and $FF twice
    keys        every key goes to the other side
    book        the phone book, dialing, hanging up, the networks
    menus       the menus over a screen with colors, and the same screen again
    sessions    vi, less and top, as tools/sessions/ has them, and a screen in CP437 with everything in it
    lookback    the rows that have gone by
    capture     what goes by, written to the card, and nothing on the screen is different for it
    transfers   XMODEM and YMODEM both ways, against lrzsz, which other people wrote: through Telnet and without it, with a modem that stops and goes on, and with a bad line
    web         a file from the web, as Zimodem passes it on
    speed       bytes a second: plain, in color, and when a part scrolls
"""
import argparse
import ctypes
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile
import time

import card as cards
import harness_vmh11 as harness
import places

ROOT = harness.ROOT
CLOCK = 7372800
PLAIN = (32, 0x99, 0)
CP437 = bytes(range(256)).decode('cp437')
GLYPHS = ' ☺☻♥♦♣♠•◘○◙♂♀♪♫☼►◄↕‼¶§▬↨↑↓→←∟↔▲▼'
UNI = {**{i: GLYPHS[i] for i in range(32)}, **{i: chr(i) for i in range(32, 127)}, 127: '⌂', **{i: CP437[i] for i in range(128, 256)}}
LINES = dict(zip(range(0x5F, 0x7F), [32, 4, 0xB1, 63, 63, 63, 63, 0xF8, 0xF1, 63, 63, 0xD9, 0xBF, 0xDA, 0xC0, 0xC5, 0xC4, 0xC4, 0xC4, 0xC4, 0xC4, 0xC3, 0xB4, 0xC1, 0xC2, 0xB3, 0xF3, 0xF2, 0xE3, 61, 0x9C, 0xFA]))


# ---------------------------------------------------------------- what the other side thinks it talks to
class Host:
    """A VT100 with the VT102's edits. utf8: what it says is UTF-8, else CP437."""
    def __init__(self, utf8=False):
        self.utf8 = utf8
        self.cells = [[PLAIN] * 80 for _ in range(24)]
        self.said = b''                                     # its answers
        self.gone = []                                      # the rows that have gone by
        self.reset()

    def reset(self):
        self.r = self.c = 0
        self.wrap = False
        self.top, self.bot = 0, 23
        self.fg, self.bg, self.sty = 9, 9, 0
        self.sets, self.shift = [False, False], 0
        self.origin = self.insert = self.lnm = self.ckm = False
        self.awm = self.seen = True
        self.tabs = {c for c in range(0, 80, 8)}
        self.saved = (0, 0, 9, 9, 0, [False, False], 0, False)
        self.state, self.args, self.utf = None, '', b''

    def feed(self, data):
        for b in data:
            self.byte(b)

    def byte(self, b):
        s = self.state
        if s in ('word', 'word-esc'):
            if s == 'word-esc':
                if b == 92:
                    self.state = None
                    return
                self.state = 'esc'
            elif b == 7:
                self.state = None
                return
            else:
                self.state = 'word-esc' if b == 27 else 'word'
                return
        s = self.state
        if s is not None and b < 32:
            if b in (24, 26):
                self.state = None
            elif b == 27:
                self.state = 'esc'
            elif 7 <= b <= 13:
                self.control(b)
            return
        if s is None:
            if b < 32:
                self.utf = b''if b != 27 else self.utf
                self.control(b)
            elif b == 127:
                pass
            elif b < 127:
                dec = self.sets[self.shift]
                self.show(LINES[b] if dec and b in LINES else b)
            elif not self.utf8:
                self.show(b)
            else:
                self.utf8_byte(b)
        elif s == 'esc':
            self.escape(chr(b))
        elif s == 'skip':
            self.state = None
        elif s in '()':
            self.sets['()'.index(s)] = b == 48
            self.state = None
        elif s == '#':
            self.state = None
            if b == 56:
                self.cells = [[(69, self.look(), self.sty)] * 80 for _ in range(24)]
                self.r = self.c = 0
                self.wrap = False
        elif 64 <= b:
            self.state = None
            self.order(self.args, chr(b))
        else:
            self.args += chr(b)

    need = 0

    def utf8_byte(self, b):
        if b & 0xC0 == 0x80:
            if not self.need:
                self.show(63)
                return
            self.utf += bytes([b])
            self.need -= 1
            if not self.need:
                self.unicode(self.utf)
        else:
            self.need = 1 if b < 0xE0 else 2 if b < 0xF0 else 3
            self.utf = bytes([b])

    def unicode(self, raw):
        if len(raw) == 4:
            self.show(63)
            self.show(63)
            return
        u = raw[0] & (0x1F if len(raw) == 2 else 0x0F)
        for b in raw[1:]:
            u = u << 6 | b & 63
        for w in letter(u):
            self.show(w)

    def look(self):
        return self.bg << 4 | self.fg

    def blank(self):
        return (32, self.bg << 4 | 9, 0)

    def show(self, code):
        if self.wrap:
            self.c, self.wrap = 0, False
            self.down()
        row = self.cells[self.r]
        if self.insert:
            row.insert(self.c, None)
            row.pop()
        row[self.c] = (code, self.look(), self.sty)
        if self.c < 79:
            self.c += 1
        else:
            self.wrap = self.awm

    def down(self):
        if self.r == self.bot:
            self.up_by(self.top, 1)
        elif self.r < 23:
            self.r += 1

    def up_by(self, top, n):
        for _ in range(min(n, self.bot - top + 1)):
            row = self.cells.pop(top)
            if top == 0 and self.bot == 23:
                self.gone.append(row)
            self.cells.insert(self.bot, [self.blank()] * 80)

    def down_by(self, top, n):
        for _ in range(min(n, self.bot - top + 1)):
            self.cells.pop(self.bot)
            self.cells.insert(top, [self.blank()] * 80)

    def control(self, b):
        if b == 27:
            self.state = 'esc'
        elif b == 13:
            self.c, self.wrap = 0, False
        elif b in (10, 11, 12):
            self.wrap = False
            self.down()
            if self.lnm:
                self.c = 0
        elif b == 8:
            self.wrap = False
            self.c = max(0, self.c - 1)
        elif b == 9:
            self.wrap = False
            self.c = min([t for t in self.tabs if t > self.c], default=79)
        elif b == 7 or b == 0:
            pass
        elif not self.utf8:
            self.show(b)
        elif b in (14, 15):
            self.shift = 15 - b

    def escape(self, c):
        self.state = None
        if c == '[':
            self.state, self.args = '[', ''
        elif c in ']PX^_':
            self.state = 'word'
        elif c in '()#':
            self.state = c
        elif c == '7':
            self.saved = (self.r, self.c, self.fg, self.bg, self.sty, list(self.sets), self.shift, self.origin)
        elif c == '8':
            self.r, self.c, self.fg, self.bg, self.sty, sets, self.shift, self.origin = self.saved
            self.sets, self.wrap = list(sets), False
        elif c == 'D':
            self.wrap = False
            self.down()
        elif c == 'E':
            self.wrap, self.c = False, 0
            self.down()
        elif c == 'M':
            self.wrap = False
            if self.r == self.top:
                self.down_by(self.top, 1)
            elif self.r:
                self.r -= 1
        elif c == 'H':
            self.tabs.add(self.c)
        elif c == 'Z':
            self.said += b'\x1b[?1;2c'
        elif c == 'c':
            self.reset()
            self.erase(0, 24)
        elif c < '0':
            self.state = 'skip'

    def erase(self, top, end):
        if top == 0 and end == 24:
            self.gone += self.cells
        for r in range(top, end):
            self.cells[r] = [self.blank()] * 80

    def order(self, args, what):
        own = re.fullmatch(r'\?([\d;:]*)', args)
        if own and what in 'hl':
            for n in own[1].split(';'):
                self.mode(int(n or 0), what == 'h')
            return
        if not re.fullmatch(r'[\d;:]*', args):
            return
        nums = [min(int(x or 0), 255) for x in args.replace(':', ';').split(';')][:16]
        n = nums[0] or 1
        r, c = self.r, self.c
        if what == 'm':
            self.sgr(nums)
            return
        if what in 'su':
            self.escape('7' if what == 's' else '8')
            return
        if what in 'ABeEFCaDGfHd`JKXLMP@STr':
            if what not in 'rLMST':
                self.wrap = False
        inside = self.top <= r <= self.bot
        if what in 'AF':
            self.r = max(r - n, self.top if r >= self.top else 0)
        elif what in 'BeE':
            self.r = min(r + n, self.bot if r <= self.bot else 23)
        elif what in 'Ca':
            self.c = min(c + n, 79)
        elif what == 'D':
            self.c = max(c - n, 0)
        elif what in 'G`':
            self.c = min(n, 80) - 1
        elif what in 'Hf':
            self.c = min((nums + [0])[1] or 1, 80) - 1
            self.row(n)
        elif what == 'd':
            self.row(n)
        elif what == 'r':
            top, bot = n - 1, min((nums + [0])[1] or 24, 24) - 1
            if top < bot:
                self.top, self.bot, self.c, self.wrap = top, bot, 0, False
                self.row(1)
        elif what == 'K':
            a, b = {0: (c, 80), 1: (0, c + 1), 2: (0, 80)}.get(nums[0], (0, 0))
            self.cells[r][a:b] = [self.blank()] * (b - a)
        elif what == 'X':
            b = min(80, c + n)
            self.cells[r][c:b] = [self.blank()] * (b - c)
        elif what == 'J':
            if nums[0] == 2 or nums[0] == 0 and r == c == 0:
                self.erase(0, 24)
            elif nums[0] == 0:
                self.cells[r][c:] = [self.blank()] * (80 - c)
                self.erase(r + 1, 24)
            elif nums[0] == 1:
                self.erase(0, r)
                self.cells[r][:c + 1] = [self.blank()] * (c + 1)
        elif what in 'LM' and inside:
            self.c, self.wrap = 0, False
            (self.down_by if what == 'L' else self.up_by)(r, n)
        elif what == 'S':
            self.up_by(self.top, n)
        elif what == 'T':
            self.down_by(self.top, n)
        elif what == 'P':
            self.cells[r] = (self.cells[r][:c] + self.cells[r][c + n:] + [self.blank()] * n)[:80]
            self.cells[r] += [self.blank()] * (80 - len(self.cells[r]))
        elif what == '@':
            self.cells[r] = (self.cells[r][:c] + [self.blank()] * n + self.cells[r][c:])[:80]
        elif what in 'hl':
            if nums[0] == 4:
                self.insert = what == 'h'
            elif nums[0] == 20:
                self.lnm = what == 'h'
        elif what == 'g':
            if nums[0] == 0:
                self.tabs.discard(c)
            elif nums[0] == 3:
                self.tabs = set()
        elif what == 'c':
            self.said += b'\x1b[?1;2c'
        elif what == 'n':
            if nums[0] == 5:
                self.said += b'\x1b[0n'
            elif nums[0] == 6:
                self.said += b'\x1b[%d;%dR' % (max(r - (self.top if self.origin else 0), 0) + 1, c + 1)
        if what in 'EF':
            self.c = 0

    def row(self, n):
        self.wrap = False
        self.r = min(n - 1 + (self.top if self.origin else 0), self.bot if self.origin else 23)

    def mode(self, n, on):
        if n == 1:
            self.ckm = on
        elif n == 7:
            self.awm = on
            self.wrap = self.wrap and on
        elif n == 25:
            self.seen = on
        elif n == 6:
            self.origin, self.c = on, 0
            self.row(1)
        elif n == 3:
            self.erase(0, 24)
            self.top, self.bot, self.c, self.wrap = 0, 23, 0, False
            self.row(1)

    def sgr(self, nums):
        i = 0
        while i < len(nums):
            n = nums[i]
            i += 1
            if n == 0:
                self.fg, self.bg, self.sty = 9, 9, 0
            elif n in (1, 4, 5, 7):
                self.sty |= {1: 1, 4: 2, 5: 4, 7: 8}[n]
            elif n in (22, 24, 25, 27):
                self.sty &= ~{22: 1, 24: 2, 25: 4, 27: 8}[n]
            elif 30 <= n < 38 or n == 39:
                self.fg, self.sty = n - 30, self.sty & ~16
            elif 40 <= n < 48 or n == 49:
                self.bg = n - 40
            elif 90 <= n < 98:
                self.fg, self.sty = n - 90, self.sty | 16
            elif 100 <= n < 108:
                self.bg = n - 100
            elif n in (38, 48):
                rest = nums[i:] + [0] * 5
                if rest[0] == 5:
                    c, light = eight(rest[1])
                    i += 2
                elif rest[0] == 2:
                    c, light = sum((v > 127) << k for k, v in enumerate(rest[1:4])), False
                    i += 4
                else:
                    i += 1
                    continue
                if n == 48:
                    self.bg = c
                else:
                    self.fg, self.sty = c, self.sty & ~16 | 16 * light


def eight(n):
    """Color n of 256 as one of eight, and whether it is a light one."""
    if n < 16:
        return n & 7, n > 7
    if n < 232:
        n -= 16
        return sum((v >= 3) << k for k, v in enumerate((n // 36, n // 6 % 6, n % 6))), False
    return (7 if n >= 244 else 0), False


NEAR = {0xA0: 0xFF, 0xA4: 'o', 0xA6: '|', 0xA8: '"', 0xA9: 'c', 0xAD: '-', 0xAE: 'r', 0xAF: '-', 0xB3: '3', 0xB4: "'", 0xB8: ',', 0xB9: '1', 0xBE: '?', 0xD0: 'D', 0xD7: 'x', 0xD8: 'O',
        0xDD: 'Y', 0xDE: 'P', 0xF0: 'd', 0xF8: 0xED, 0xFD: 'y', 0xFE: 'p'}
NEAR.update({ord(c): p for p, cs in {'A': 'ÀÁÂÃ', 'E': 'ÈÊË', 'I': 'ÌÍÎÏ', 'O': 'ÒÓÔÕ', 'U': 'ÙÚÛ', 'a': 'ã', 'o': 'õ'}.items() for c in cs})
NEAR.update({ord(c): p for p, cs in {0xC4: '━┄┅┈┉', 0xB3: '┃┆┇┊┋', 0xDA: '┏╭', 0xBF: '┓╮', 0xC0: '┗╰', 0xD9: '┛╯', 0xC3: '┣', 0xB4: '┫', 0xC2: '┳', 0xC1: '┻'}.items() for c in cs})
CODES = {ord(UNI[i]): i for i in list(range(128, 256)) + list(range(1, 32))}


def letter(u):
    """Which codes a letter of Unicode is shown as: one, or two if it is a wide one, or none."""
    if u < 128 or 0x300 <= u < 0x370 or 0xFE00 <= u < 0xFF00 or 0x200B <= u < 0x2010:
        return [] if u >= 128 else [63 if u < 0xA0 else u]
    if u in CODES:
        return [CODES[u]]
    if u in NEAR:
        return [NEAR[u] if isinstance(NEAR[u], int) else ord(NEAR[u])]
    if 0x2500 <= u < 0x2600:
        return [0xC5 if u < 0x2580 else 0xFE]
    if 0x2000 <= u < 0x200B:
        return [32]
    if 0x2010 <= u < 0x2016:
        return [45]
    if u in (0x2018, 0x2019):
        return [39]
    if u in (0x201C, 0x201D, 0x201E, 0x201F):
        return [34]
    return [63, 63] if 0x3000 <= u < 0xE000 else [63]


ASCII = {**dict(enumerate(b" @@vo+^.#o#mf&&*><|!PS-|^v><L-^v")), 127: 94, **dict(enumerate(
    b'CueaaaaceeeiiiAA' b'EaAooouuyOUcLYPf' b'aiounNao?--??!<>' b'###|+++++|++++++' b'++++-++++++++-++' b'+++++++++++#####' b'abGpEsutFTOd8fen' b'=+><()/~o..vn2# ', 128))}


# ---------------------------------------------------------------- what our terminal shows
class Shown:
    """kind: 'pico', 'page' or 'pc'. ours: 0 plain ASCII, 1 CP437, 2 UTF-8, as it was last told by ESC F and as we know."""
    def __init__(self, kind):
        self.kind = kind
        self.high, self.wide = {'pico': (30, 80), 'page': (24, 80), 'pc': (40, 100)}[kind]
        self.cells = [[PLAIN] * self.wide for _ in range(self.high)]
        self.r = self.c = 0
        self.top, self.bot = 0, self.high - 1
        self.fg, self.bg, self.sty = 9, 9, 0
        self.awm, self.seen, self.cp437, self.utf8 = True, True, False, False
        self.held, self.said, self.bells = b'', b'', 0
        self.fresh = False                                  # it was switched on just now, and nobody has told it anything

    def feed(self, data):
        data, self.held = self.held + data, b''
        i = 0
        while i < len(data):
            b = data[i]
            if b == 27:
                m = re.compile(rb'\x1b(?:\[([?\d;]*)([@-~])|([^\[]))', re.S).match(data, i)
                if not m:
                    assert len(data) - i < 12, data[i:i + 20]
                    self.held = data[i:]
                    return
                if m[3]:
                    assert m[3] in b'FG', m[0]
                    self.cp437 = m[3] == b'F'
                else:
                    self.code(m[1].decode(), m[2].decode(), m[0])
                i = m.end()
                continue
            i += 1
            if b == 13:
                self.c = 0
            elif b == 10:
                if self.r == self.bot:
                    self.cells.insert(self.bot + 1, self.empty())
                    self.cells.pop(self.top)
                elif self.r < self.high - 1:
                    self.r += 1
            elif b == 8:
                self.c = max(0, self.c - 1)
            elif b == 7:
                self.bells += 1
            else:
                assert b >= 32 and b != 127, f'${b:02X} was sent'
                if b >= 128:
                    if self.cp437:
                        u = UNI[b]
                    else:
                        assert self.utf8, f'${b:02X} was sent to a terminal with plain ASCII'
                        n = 2 if b < 0xE0 else 3
                        if len(data) < i - 1 + n:
                            self.held = data[i - 1:]
                            return
                        u = data[i - 1:i - 1 + n].decode()
                        i += n - 1
                else:
                    u = chr(b)
                assert not self.awm or self.fresh, 'it may wrap by itself'
                self.cells[self.r][self.c] = (u, self.bg << 4 | self.fg, self.sty)
                if self.c < self.wide - 1:
                    self.c += 1

    def empty(self):
        return [(32, self.bg << 4 | 9, self.sty & 14)] * self.wide      # (the worst that a terminal may do)

    def code(self, args, what, raw):
        pico = self.kind == 'pico'
        if args.startswith('?'):
            assert what in 'hl' and args in ('?7', '?25'), raw
            if args == '?7':
                self.awm = what == 'h'
            else:
                self.seen = what == 'h'
            return
        nums = [int(x or 0) for x in args.split(';')]
        n = nums[0] or 1
        if what == 'm':
            assert len(nums) <= 5, raw                      # (a Picoterm reads no more)
            for v in nums:
                if v == 0:
                    self.fg, self.bg, self.sty = 9, 9, 0
                elif v in (1, 4, 5, 7):
                    self.sty |= {1: 1, 4: 2, 5: 4, 7: 8}[v]
                elif 30 <= v < 40:
                    self.fg = v - 30
                else:
                    assert 40 <= v < 50, raw
                    self.bg = v - 40
        elif what == 'H':
            self.r, self.c = min(n, self.high) - 1, min((nums + [1])[1] or 1, self.wide) - 1
            assert len(nums) < 3, raw
        elif what == 'r':
            assert nums == [1, 24], raw
            if not pico:
                self.top, self.bot, self.r, self.c = 0, 23, 0, 0
        elif what == 'J':
            if nums == [2]:
                self.cells = [self.empty() for _ in range(self.high)]
                if pico:
                    self.r = self.c = 0
            else:
                assert args == '', raw
                self.cells[self.r][self.c:] = self.empty()[self.c:]
                self.cells[self.r + 1:] = [self.empty() for _ in range(self.high - self.r - 1)]
        elif what == 'K':
            assert args == '', raw
            self.cells[self.r][self.c:] = self.empty()[self.c:]
        elif what in 'LM':
            assert self.r <= 23 and self.c == 0, raw
            for _ in range(n):
                if what == 'L':
                    self.cells.pop(self.bot)
                    self.cells.insert(self.r, self.empty())
                else:
                    self.cells.insert(self.bot + 1, self.empty())
                    self.cells.pop(self.r)
        elif what == 'S':
            for _ in range(n):
                self.cells.insert(self.bot + 1, self.empty())
                self.cells.pop(self.top)
        elif what == 'n':
            assert nums == [6], raw
            self.said += b'\x1b[%d;%dR' % (self.r + 1, self.c + 1)
        else:
            raise AssertionError(f'{raw} was sent')

    def check(self, cells, ours):
        """Is this what it shows? cells: 24 rows of 80."""
        for r, row in enumerate(self.cells):
            for c, (u, look, sty) in enumerate(row):
                if r < 24 and c < 80:
                    code, look2, sty2 = cells[r][c]
                    want = (chr(ASCII.get(code, code)) if ours == 0 or ours == 1 and (code < 32 or code == 127) else UNI[code], look2, sty2 & 14 | bool(sty2 & 17))
                else:
                    want = (' ', 0x99, 0)
                have = (' ' if u == 32 else u, look, sty)
                if have != want:
                    return f'{self.kind}: row {r}, column {c}: it shows {have}, and it should be {want}'
        return None

    def text(self):
        return '\n'.join(''.join(' ' if u == 32 else u for u, _, _ in row).rstrip() for row in self.cells[:24])


# ---------------------------------------------------------------- the modem
class Modem:
    """Zimodem, as far as the ROM talks to it. (Read in its source: a534e51.)"""
    def __init__(self, m, speed=115200, echo=True, there=True):
        self.m, self.speed, self.there = m, speed, there
        self.echo, self.telnet, self.flow = echo, True, 4
        self.line, self.call, self.sent, self.kept = b'', False, b'', False
        self.numbers, self.dialed, self.commands = {}, None, []
        self.nets = [b'HOME (-52)*', b'CAFE (-71)', b'Two Words (-80)*']
        self.joined = None
        m.lib.tb_speed(CLOCK // speed * 10)

    def set_speed(self, n):
        self.speed = n
        self.m.lib.tb_speed(CLOCK // n * 10)

    def says(self, text):
        self.m.lib.tb_says(text, len(text))

    def hang(self, words=True):
        self.call = False
        self.m.lib.tb_call(0)
        if words:
            self.says(b'\r\nNO CARRIER\r\n')

    def told(self, data):
        if not self.there:
            return
        if self.call:
            self.sent += data
            now, self.last = self.m.lib.tb_now(), getattr(self, 'now', 0)
            if data[:1] != b'+' or not self.sent[:-len(data)].endswith(b'+'):
                self.still = now - self.last > .95 * CLOCK  # (a + counts only if nothing came before it for a second)
            self.now = now
            if self.sent.endswith(b'+++') and self.still:
                self.sent = self.sent[:-3]
                self.online, self.call = True, False
                self.says(b'\r\nOK\r\n')
            return
        for b in data:
            if self.echo:
                self.says(bytes([b]))
            if b in (10, 13):
                line, self.line = self.line, b''
                if line.strip():
                    self.command(line.strip())
            else:
                self.line += bytes([b])

    def command(self, line):
        self.commands.append(line)
        if line[:2].upper() != b'AT':
            return self.says(b'\r\nERROR\r\n')
        line = line[2:]
        if m := re.fullmatch(rb'D"([^"]*)"', line):
            self.dialed = m[1]
            self.sent = b''
            if self.numbers.get(m[1], True):
                self.call = True
                self.m.lib.tb_call(1)
                return self.says(b'\r\nCONNECT %d\r\n' % self.speed)
            return self.says(b'\r\nNO ANSWER\r\n')
        if line == b'H':
            self.m.lib.tb_call(0)
            return self.says(b'\r\nOK\r\n')
        if line == b'W':
            return self.says(b'\r\n' + b''.join(n + b'\r\n' for n in self.nets) + b'\r\nOK\r\n')
        if m := re.fullmatch(rb'W"([^,]*),([^"]*)"', line):
            self.joined = m[1], m[2]
            return self.says(b'\r\nOK\r\n' if m[2] != b'wrong' else b'\r\nERROR\r\n')
        if line == b'&W':
            self.kept = True
            return self.says(b'\r\nOK\r\n')
        if line == b'I0':
            return self.says(b'\r\nZimodem, as it is played here\r\nOK\r\n')
        faster = None
        while line:
            m = re.match(rb'([EQVXFB]|S62=)(\d*)', line)
            if not m:
                return self.says(b'\r\nERROR\r\n')
            k, v = m[1], int(m[2] or 0)
            if k == b'E':
                self.echo = bool(v)
            elif k == b'F':
                self.flow = v
            elif k == b'B':
                faster = v
            elif k == b'S62=':
                self.telnet = bool(v)
            line = line[m.end():]
        self.says(b'\r\nOK\r\n')
        if faster:
            self.m.run(200000)                              # (its answer is still at the old speed)
            self.set_speed(faster)


# ---------------------------------------------------------------- the machine
BOOK = b'''; a book for the tests
# First
Alpha BBS                            cp437 alpha.example:23
Beta                                 utf8  beta.example:2323

# Second
Gamma Ray Computer Club of Nowhere In Particular     gamma.example:23
delta.example:7000
'''


class Machine:
    lib = None

    def __init__(self, kind='pico', files=None, sd=True, card=True, seed=1, modem=True, **how):
        if not Machine.lib:
            Machine.lib = library()
        lib, self.s = self.lib, harness.symbols('term')
        lib.tb_start(places.rom('term.bin').encode(), harness.watched('term')['MODEL_WATCH'].encode(), seed, self.s['LIVE5'], self.s['IDLE'], card)
        self.ram = ctypes.cast(lib.tb_ram(), ctypes.POINTER(ctypes.c_uint8 * 65536)).contents
        lib.tb_minds(4, 1)
        self.put({'PHONE.TXT': BOOK} if files is None else files, sd)
        self.shown = [Shown(k) for k in (('pico',) if kind == 'pico' else ('page', 'pc'))]
        self.modem = Modem(self, there=modem, **how)
        self.ours, self.host = 0, None
        self.raw = b''
        self.any_speed = 'speed' in how                     # (what a modem says at another speed may get lost)
        lib.tb_reset()
        self.settle()

    def put(self, files, there=True):
        c = cards.Card()
        c.format()
        for name, data in files.items():
            c.write(name.encode(), data, 'TXT')
        with tempfile.NamedTemporaryFile(suffix='.img') as f:
            c.save(f.name)
            self.lib.tb_card(f.name.encode(), there)

    def files(self):
        c = cards.Card()
        one = (ctypes.c_uint8 * 512)()
        first = cards.FOLDERS['TXT'] << 16
        for n in list(range(16)) + [256 * k + i for k in range(1, 12) for i in range(256)]:
            if self.lib.tb_card_sector(first + n, one):
                c.sectors[first + n] = bytes(one)
        return {n.decode(): c.read(n, 'TXT') for _, n, _ in c.files('TXT')}

    def cell(self, name):
        return self.ram[0xFE00 + self.s[name]]

    def run(self, steps):
        """So many steps, or until the modem has been told something, or there is nothing to do."""
        how = self.lib.tb_run(steps, 1)
        self.collect()
        return how

    def collect(self):
        out = ctypes.string_at(self.lib.tb_out(), self.lib.tb_out_len())
        self.lib.tb_out_clear()
        self.raw += out
        for t in self.shown:
            t.utf8 = self.ours == 2
            t.feed(out)
        if said := self.shown[0].said:
            for t in self.shown:
                assert t.said == said, 'the page and a PC answer differently'
                t.said = b''
            self.lib.tb_keys(said, len(said))
        told = ctypes.string_at(self.lib.tb_told(), self.lib.tb_told_len())
        self.lib.tb_told_clear()
        if told:
            self.modem.told(told)
        assert not self.lib.tb_faults(), 'the model found a fault: see above'
        assert self.any_speed or not self.lib.tb_lost(), f'{self.lib.tb_lost()} bytes were lost'

    def settle(self, most=600_000_000):
        """Until nobody has anything to do."""
        start = self.lib.tb_now()
        calm = 0
        while calm < 2:
            n = self.lib.tb_out_len()
            how = self.run(20_000_000)
            calm = calm + 1 if how == 1 else 0
            if self.lib.tb_now() - start > most:
                raise AssertionError('it does not come to rest: PC $%04X\n%s' % (self.lib.tb_pc(), self.shown[0].text()))
        return self.lib.tb_now() - start

    def keys(self, data, settle=True):
        data = data.encode() if isinstance(data, str) else data
        self.lib.tb_keys(data, len(data))
        if settle:
            self.settle()

    def slowly(self, *parts):
        for p in parts:
            self.keys(p)

    # ---- a call, with a VT100 beside it that hears the same
    def call(self, utf8=False):
        self.keys(b'B\r' if utf8 else b'A\r')
        assert self.cell('CONN') == 1, self.shown[0].text()
        self.host = Host(utf8)
        self.host.feed(b'Ctrl-] opens the menus\r\n')
        self.compare('at the start')

    def says(self, data, steps=None):
        twice = data.replace(b'\xff', b'\xff\xff')         # (as Telnet wants it)
        self.lib.tb_says(twice, len(twice))
        self.host.feed(data)
        took = self.settle()
        if self.host.said:
            assert self.modem.sent.endswith(self.host.said), (self.modem.sent, self.host.said)
            self.host.said = b''
        return took

    def hang(self):
        """The other side hangs up, and a key brings the phone book."""
        self.gone()
        self.keys(' ')
        assert self.cell('CONN') == 0 and self.cell('VIEW') == 1

    def gone(self):
        self.modem.hang()
        for _ in range(4000):                               # (it waits for a while, for the modem may still have something to say)
            self.run(1_000_000)
            if not self.cell('CONN'):
                break
        self.settle()

    def copy(self):
        base, rows = self.cell('RBASE'), []
        for r in range(24):
            p = self.ram[self.s['ROWT'] + (base + r & 255)] << 8
            page = bytes(self.ram[p:p + 240])
            rows.append(list(zip(page[:80], page[80:160], page[160:])))
        return rows

    def compare(self, what=''):
        """The copy, the cursor, and each of our terminals: as the VT100 has it."""
        h, copy_ = self.host, self.copy()
        for r in range(24):
            for c in range(80):
                if copy_[r][c] != h.cells[r][c]:
                    raise AssertionError(f'{what}: the copy, row {r}, column {c}: {copy_[r][c]}, and it should be {h.cells[r][c]}')
        for t in self.shown:
            wrong = t.check(h.cells, self.ours)
            assert not wrong, f'{what}: {wrong}'
            assert (t.r, t.c) == (h.r, h.c) or t.c >= 79 and h.c == 79 and t.r == h.r, f'{what}: {t.kind}: the cursor is at {t.r},{t.c}, and it should be at {h.r},{h.c}'
            assert t.seen == h.seen, f'{what}: the cursor is seen, or not'


def library():
    so = os.path.join(ROOT, 'build', 'term_bench.so')
    source = [os.path.join(ROOT, 'tools', n) for n in ('term_bench.c', 'model.c')] + [harness.steps.write_header()]
    if not os.path.exists(so) or os.path.getmtime(so) < max(os.path.getmtime(s) for s in source):
        subprocess.run(['cc', '-O2', '-shared', '-fPIC', '-o', so, source[0]], check=True)
    lib = ctypes.CDLL(so)
    lib.tb_start.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_int, ctypes.c_uint, ctypes.c_uint, ctypes.c_int]
    lib.tb_run.argtypes = [ctypes.c_ulonglong, ctypes.c_int]
    for name in ('tb_ram', 'tb_out', 'tb_told'):
        getattr(lib, name).restype = ctypes.c_void_p
    for name in ('tb_out_len', 'tb_told_len'):
        getattr(lib, name).restype = ctypes.c_size_t
    for name in ('tb_keys', 'tb_says'):
        getattr(lib, name).argtypes = [ctypes.c_char_p, ctypes.c_size_t]
    for name in ('tb_lost', 'tb_faults'):
        getattr(lib, name).restype = ctypes.c_long
    lib.tb_minds.argtypes = [ctypes.c_long, ctypes.c_long]
    lib.tb_hold.argtypes = [ctypes.c_int]
    lib.tb_card.argtypes = [ctypes.c_char_p, ctypes.c_int]
    lib.tb_card_sector.argtypes = [ctypes.c_long, ctypes.c_void_p]
    lib.tb_now.restype = ctypes.c_ulonglong
    return lib


# ---------------------------------------------------------------- the tests
def both():
    return 'pico', 'pc'


def fill(m, rng):
    """A screen with something in every place, in colors."""
    m.says(b'\x1b[r\x1b[?6l\x1b[4l\x1b[?7h\x1b[m' + b''.join(b'\x1b[%d;1H\x1b[%d;%dm%s' % (r + 1, rng.choice([0, 1, 4, 7, 37]), rng.choice([39, 49, 31, 44]),
           bytes(rng.randrange(33, 127) for _ in range(80))) for r in range(24)) + b'\x1b[m')
    m.compare('a full screen')


def one_order(rng):
    n = lambda most: rng.choice([b'', b'0', b'1', b'%d' % rng.randrange(1, most + 1), b'%d' % rng.randrange(1, most + 1), b'%d' % rng.randrange(1, 300)])
    what = rng.choice('ABCDEFG`dHfJKXLMP@STrmmmmhlsucngBCae78DMEHcZ()#=>]P_' + '\r\n\b\t\x0b\x0c\x0e\x0f')
    c = what.encode()
    if what in '\r\n\b\t\x0b\x0c\x0e\x0f':
        return c * rng.choice([1, 1, 1, 3])
    if what in '78DMEH=>':
        return b'\x1b' + c * (1 if what != 'M' else 1)
    if what == 'c' and rng.random() < .1 or what == 'Z':
        return b'\x1b' + c
    if what in '()':
        return b'\x1b' + c + rng.choice([b'0', b'B', b'A', b'0'])
    if what == '#':
        return b'\x1b#' + rng.choice([b'8', b'3', b'6'])
    if what in ']P_':
        return b'\x1b' + c + b'0;some words' + rng.choice([b'\x07', b'\x1b\\'])
    if what in 'Hfr':
        return b'\x1b[' + n(24) + rng.choice([b'', b';' + n(24 if what == 'r' else 80)]) + c
    if what == 'm':
        return b'\x1b[' + b';'.join(rng.choice([b'0', b'1', b'4', b'5', b'7', b'22', b'24', b'25', b'27', b'39', b'49', b'%d' % rng.randrange(30, 38), b'%d' % rng.randrange(40, 48),
               b'%d' % rng.randrange(90, 98), b'%d' % rng.randrange(100, 108), b'38;5;%d' % rng.randrange(256), b'48;5;%d' % rng.randrange(256),
               b'38;2;%d;%d;%d' % tuple(rng.randrange(256) for _ in range(3)), b'48;2;%d;%d;%d' % tuple(rng.randrange(256) for _ in range(3)), b'', b'99']) for _ in range(rng.choice([1, 1, 1, 2, 3]))) + b'm'
    if what in 'hl':
        return b'\x1b[' + rng.choice([b'4', b'20', b'?1', b'?6', b'?7', b'?25', b'?25', b'?3', b'?1049', b'?6;7', b'99']) + c
    if what in 'JKg':
        return b'\x1b[' + rng.choice([b'', b'0', b'1', b'2', b'3']) + c
    if what == 'n':
        return b'\x1b[' + rng.choice([b'5', b'6']) + c
    if what in 'GC`aDP@X':
        return b'\x1b[' + n(80) + c
    return b'\x1b[' + n(24) + c


def text(rng, utf8):
    t = ''.join(rng.choice('abcdefghij klmnop QRS 0123 ()_~`xqlkmj') for _ in range(rng.choice([1, 3, 10, 30, 90]))).encode()
    if rng.random() < .3:
        odd = [UNI[rng.choice([rng.randrange(128, 255), rng.randrange(1, 32)])] for _ in range(rng.randrange(1, 9))] + (['—', '“', '…', '漢', '😀', 'À', '╭', '\u0301', '\u200b', '€', '\uffff'] if utf8 else [])
        rng.shuffle(odd)
        if utf8:
            t += ''.join(odd).encode()
        else:
            t += bytes(b for b in (rng.randrange(1, 256) for _ in odd) if b not in (27, 24, 26))
    return t


def orders(args):
    """Each by itself: from some places of a full screen, with a part that scrolls and without."""
    rng = random.Random(args.seed)
    nums = [b'', b'0', b'1', b'2', b'5', b'23', b'24', b'79', b'80', b'255', b'999']
    what = [b'\x1b[' + n + c for c in (b'A', b'B', b'C', b'D', b'E', b'F', b'G', b'd', b'J', b'K', b'X', b'L', b'M', b'P', b'@', b'S', b'T', b'e', b'a', b'`', b'g', b'c') for n in nums]
    what += [b'\n', b'\r', b'\b', b'\t', b'\x0b', b'\x1bM', b'\x1bD', b'\x1bE', b'\x1b7\x1b[H\x1b8', b'\x1b[6n', b'\x1b[5n', b'\x1b#8', b'\x1b[4hab\x1b[4l', b'\x1b[?3h', b'\x1b[20h\n\x1b[20l', b'AB', b'\x1b[2;5H', b'\x1b[99;99H', b'\x1b[;7f',
             b'\x1b[3;9r', b'\x1b[9;3r', b'\x1b[r', b'\x1b[?6h\x1b[2;2HX\x1b[?6l', b'\x1b[1\x18Z', b'\x1b[1\r0C', b'\x1b(0lqk\x1b(B', b'\x1b)0\x0ex\x0fx', b'\x1b[?7lABC\x1b[?7h']
    if not args.long:
        what = [w for w in what if rng.random() < .5]
    for kind in both():
        m = Machine(kind)
        m.call()
        for w in what:
            fill(m, rng)
            part = rng.choice([b'\x1b[r', b'\x1b[5;20r', b'\x1b[1;23r', b'\x1b[2;24r'])
            at = rng.choice([(1, 1), (24, 80), (24, 1), (5, 40), (20, 79), (12, 80), (3, 3)])
            before = part + b'\x1b[%d;%dH' % at + rng.choice([b'', b'x', b'\x1b[44m', b'\x1b[7m'])
            m.says(before)
            m.says(w)
            m.compare(f'{before} and then {w}')
            m.says(b'Z')
            m.compare(f'{before} and then {w} and a letter')


def randomly(args):
    for kind in both():
        for k in range(20 if args.long else 4):
            rng = random.Random(args.seed * 1000 + k)
            m = Machine(kind)
            m.call(utf8=bool(k % 2))
            m.ours = 0
            done = []
            for n in range(300 if args.long else 100):
                data = b''.join(one_order(rng) if rng.random() < .55 else text(rng, k % 2) for _ in range(rng.choice([1, 2, 5, 20])))
                done.append(data)
                m.says(data)
                try:
                    m.compare(f'seed {args.seed * 1000 + k}, piece {n}')
                except AssertionError:
                    print(f'   {kind}: the last pieces were {done[-2:]}')
                    raise


def start(args):
    at = harness.symbols('term')
    for page in ('TXT', 'TX2', 'TX3', 'TX4', 'TX5', 'TX6', 'TX7', 'MENUTAB'):
        assert at[page + 'E'] - 1 | 255 == at[page] | 255, f'the texts in {page} are longer than a page'
    m = Machine()
    assert m.shown[0].text().startswith(' VMH11 TERMINAL') and 'Enter: call' in m.shown[0].text()
    assert m.modem.flow == 0 and not m.modem.telnet and not m.modem.echo and not m.modem.kept
    m = Machine(speed=1200)
    assert m.modem.speed == 115200 and m.modem.kept and m.cell('MODEM') == 2, m.shown[0].text()
    m.call()
    m = Machine(card=False)
    assert 'needs the card' in m.shown[0].text() and 'Alpha' in m.shown[0].text()
    m.keys('A\r')
    assert 'needs the card' in m.shown[0].text()
    m = Machine(modem=False)
    assert 'does not answer' in m.shown[0].text()
    m.modem.there = True                                    # it is switched on now
    m.call()
    m.says(b'Hello')                                        # RESET during a call: it is still there
    m.lib.tb_reset()
    m.shown = [Shown('pico')]
    m.settle()
    assert m.cell('CONN') == 1 and b'AT' not in m.modem.sent
    m = Machine(sd=False)
    assert 'No SD card' in m.shown[0].text()
    m = Machine(files={})
    assert 'No PHONE.TXT' in m.shown[0].text()
    m.slowly('\x1b', 'c', 'd', 'utf8 pi.example:23', '\r')
    assert m.modem.dialed == b'pi.example:23' and m.cell('CSET') == 1


def letters(args):
    """All of CP437 in each of our three, and the letters of Unicode."""
    rng = random.Random(args.seed)
    cp437 = b'\x1b[2J\x1b[H' + b''.join(b'\x1b[%d;%dH' % (b // 16 + 1, b % 16 * 3 + 1) + bytes([b]) for b in range(1, 256) if b not in (7, 8, 9, 10, 11, 12, 13, 24, 26, 27, 127))
    every = [u for u in range(0xA0, 0x10000) if not 0xD800 <= u < 0xE000]
    some = every if args.long else sorted({u for u in every if u < 0x180 or 0x2000 <= u < 0x2030 or 0x2500 <= u < 0x2600} | set(rng.sample(every, 2000)) | set(CODES))
    for kind in both():
        for ours, key in enumerate('pcu'):
            m = Machine(kind)
            m.slowly('\x1b', 's', 't', key)
            m.ours = ours
            assert m.cell('OURS') == ours
            assert m.files()['TERM.SET'] == b'PCU'[ours:ours + 1] + b'\r\n'
            m.call()
            m.says(cp437)
            m.compare(f'CP437, ours {ours}')
            m.hang()
            m.call(utf8=True)
            for k in range(0, len(some), 700 if ours == 0 or args.long else 1900):
                m.says(b'\x1b[H' + ''.join(map(chr, some[k:k + 700])).encode())
                m.compare(f'Unicode from U+{some[k]:04X}, ours {ours}')
        m.lib.tb_reset()                                    # the card has kept it
        m.shown, m.ours = [Shown(t.kind) for t in m.shown], 0
        m.lib.tb_call(0)
        m.settle()
        assert m.cell('OURS') == 2


def telnet(args):
    m = Machine()
    m.call()
    IAC, DO, DONT, WILL, WONT, SB, SE = b'\xff', b'\xfd', b'\xfe', b'\xfb', b'\xfc', b'\xfa', b'\xf0'
    size = IAC + SB + b'\x1f\0\x50\0\x18' + IAC + SE
    for asked, answer in [(DO + b'\x18', WILL + b'\x18'), (DO + b'\x03', WILL + b'\x03'), (DO + b'\x1f', WILL + b'\x1f' + size), (DO + b'\x01', WONT + b'\x01'), (DO + b'\x22', WONT + b'\x22'),
                          (WILL + b'\x01', DO + b'\x01'), (WILL + b'\x03', DO + b'\x03'), (WILL + b'\x05', DONT + b'\x05'), (DO + b'\0', WILL + b'\0'), (WILL + b'\0', DO + b'\0'),
                          (WONT + b'\x05', None), (DONT + b'\x22', None), (b'\xf1', None), (b'\xf9', None)]:
        m.modem.sent = b''
        m.lib.tb_says(IAC + asked, 1 + len(asked))
        m.settle()
        assert m.modem.sent == (IAC + answer if answer else b''), (asked, m.modem.sent)
    m.modem.sent = b''
    m.lib.tb_says(IAC + SB + b'\x18\x01' + IAC + SE, 6)
    m.settle()
    assert m.modem.sent == IAC + SB + b'\x18\0vt100' + IAC + SE, m.modem.sent
    m.says(b'$FF is a letter too: \xff. \x1b[3\xffm')
    m.compare('after Telnet\'s questions')
    m.lib.tb_says(b'\x1b[3' + IAC + b'\xf1' + b'1mred', 11)    # one in the middle of an order
    m.host.feed(b'\x1b[31mred')
    m.settle()
    m.compare('a Telnet command in the middle of an order')


def keys(args):
    m = Machine()
    m.call()
    def typed(data, want=None):
        m.modem.sent = b''
        m.keys(data)
        assert m.modem.sent == (data if want is None else want), (data, m.modem.sent)
    for b in range(128):
        if b != 29:
            typed(bytes([b]))
    for k in 'ABCD':
        typed(f'\x1b[{k}'.encode())
        typed(f'\x1bO{k}'.encode(), f'\x1b[{k}'.encode())
    for k, n in (('H', 1), ('F', 4), ('1~', 1), ('4~', 4), ('7~', 1), ('8~', 4), ('3~', 3), ('5~', 5), ('6~', 6)):
        typed(f'\x1b[{k}'.encode(), b'\x1b[%d~' % n)
    typed(b'\x1b[15~')                                      # F5: nobody here knows it, and it goes on as it came
    typed(b'\x1bOP')
    typed('größe'.encode())
    m.says(b'\x1b[?1h')
    typed(b'\x1b[A', b'\x1bOA')
    typed(b'\x1b[5~')
    m.says(b'\x1b[?1l\x1b[20h')
    typed(b'\r', b'\r\n')
    m.says(b'\x1b[20l')
    typed(b'\x1d\x1d', b'\x1d')                             # our key twice: one goes to the other side
    m.compare('after Ctrl-] twice')
    typed(b'A long line that was pasted, and it is a good deal longer than the sixteen places in a UART. ' * 3)
    # The other side talks without an end, and somebody types. And then it does not listen for a while
    m.modem.sent = b''
    m.lib.tb_says(b'talk ' * 2000, 10000)
    m.host.feed(b'talk ' * 2000)
    m.keys(b'and so do I')
    assert m.modem.sent == b'and so do I'
    m.compare('both talk')
    m.lib.tb_cts(0)
    m.modem.sent = b''
    m.lib.tb_keys(b'x' * 60, 60)
    m.lib.tb_says(b'still talking ' * 50, 700)
    m.host.feed(b'still talking ' * 50)
    for _ in range(4):
        m.run(5_000_000)
    m.lib.tb_cts(1)
    m.settle()
    assert m.modem.sent == b'x' * 60, m.modem.sent
    m.compare('it does not listen, and it talks')


def book(args):
    m = Machine()
    lines = m.shown[0].text().split('\n')
    assert lines[1].strip() == 'First' and lines[4].strip() == 'Second' and lines[2].split() == ['Alpha', 'BBS', 'alpha.example:23'], lines
    for where, name, number, utf8 in (('a', b'Alpha BBS', b'alpha.example:23', 0), ('b', b'Beta', b'beta.example:2323', 1), ('g', b'Gamma Ray Computer Club of Nowh', b'gamma.example:23', 0),
                                      ('d', b'delta.example:7000', b'delta.example:7000', 0), ('\x1b[H\x1b[B\x1b[B', b'Gamma Ray Computer Club of Nowh', b'gamma.example:23', 0),
                                      ('\x1b[F\x1b[A\x1b[A', b'Beta', b'beta.example:2323', 1), ('\x1b[H\x1b[A', b'Alpha BBS', b'alpha.example:23', 0)):
        m.keys(where + '\r')
        assert m.modem.dialed == number and m.cell('CSET') == utf8 and m.cell('CONN') == 1, (where, m.modem.dialed)
        who = bytes(m.ram[m.s['WHO']:]).split(b'\0')[0]
        assert who == name[:30] or who == name, who
        m.hang()
    m.modem.numbers[b'beta.example:2323'] = False
    m.keys('b\r')
    assert 'The modem says: NO ANSWER' in m.shown[0].text() and m.cell('CONN') == 0
    for typed, number, utf8 in (('host.example:99', b'host.example:99', 0), ('utf8 pi:23', b'pi:23', 1), ('My own  cp437   a.b:1', b'a.b:1', 0), ('xx\b\b\x7fhost:5', b'host:5', 0)):
        m.slowly('\x1b', 'c', 'd', typed + '\r')
        assert m.modem.dialed == number and m.cell('CSET') == utf8 and m.cell('CONN') == 1, m.modem.dialed
        m.hang()
    # the other side ends the call
    m.keys('a\r')
    m.modem.says(b'Goodbye')
    m.gone()
    assert 'The call has ended' in m.shown[0].text() and 'Goodbye' in m.shown[0].text(), m.shown[0].text()
    m.keys(' ')
    assert 'The phone book' in m.shown[0].text()
    # the networks
    m.slowly('\x1b', 'm', 'w')
    assert 'HOME' in m.shown[0].text() and 'Two Words' in m.shown[0].text(), m.shown[0].text()
    m.slowly('h\r', 'secret\r')
    assert m.modem.joined == (b'HOME', b'secret') and 'Joined' in m.shown[0].text(), m.shown[0].text()
    m.slowly('\x1b', 'm', 'w', 't\r', 'wrong\r')
    assert 'ERROR' in m.shown[0].text(), m.shown[0].text()
    m.slowly('\x1b', 'm', 'w', 'c\r')
    assert m.modem.joined[0] in (b'CAFE', b'Two Words'), m.modem.joined
    # by hand
    m = Machine()
    m.slowly('\x1b', 'm', 'i')
    assert 'Zimodem, as it is played here' in m.shown[0].text(), m.shown[0].text()
    m.slowly('ATI0\r', '\x1d', 'c', 'p')
    assert 'The phone book' in m.shown[0].text() and m.cell('CONN') == 0 and not m.modem.echo
    m.keys('a\r')
    assert m.cell('CONN') == 1
    # a long book: 250 lines, and to each of the ends
    m = Machine(files={'PHONE.TXT': b''.join(b'# Part %d\nBoard %d   host%d.example:23\n' % (n, n, n) for n in range(140))})
    for k in ('\x1b[6~',) * 9 + ('\x1b[5~',) * 9 + ('\x1b[F', '\x1b[H', '\x1b[B', '\x1b[B', '\x1b[F', '\x1b[A'):
        m.keys(k)
        row = m.shown[0].cells[1 + m.cell('LK') - m.cell('LTOP')]
        assert 'Board' in ''.join(str(u) for u, _, _ in row) and row[2][2] & 8, (k, m.cell('LK'), m.cell('LTOP'), m.shown[0].text())


def menus(args):
    rng = random.Random(args.seed)
    for how, minutes in (('nothing comes', 2), ('the other side talks', 1), ('a menu is open', 2)):      # the time of a call
        m = Machine()
        m.call()
        first = m.lib.tb_now()
        if 'menu' in how:
            m.keys('\x1d')
        if 'talks' in how:
            m.says(b'And so it goes on and on. ' * 24000)
        m.lib.tb_run(minutes * 60 * CLOCK - (m.lib.tb_now() - first), 2)
        have = (m.cell('CK1') + 256 * m.cell('CK2')) * 256 / (178 * 65536) * 60 + 60 * m.cell('MINS')
        print(f'   {how}: {minutes * 60} seconds, and it says {have:.0f}', flush=True)
        assert abs(have - minutes * 60) < 6 * minutes
    for kind in both():
        m = Machine(kind)
        m.call(utf8=True)
        for n in range(6):
            fill(m, rng)
            m.says(b'\x1b[%d;%dH' % (rng.randrange(1, 25), rng.randrange(1, 81)) + rng.choice([b'', b'\x1b[?25l', b'\x1b[?25h', b'\x1b[33;44m', b'\x1b[3;9r']))
            m.keys('\x1d')
            text_ = m.shown[0].text().split('\n')
            assert 'Beta' in text_[22] and '0:0' in text_[22] and 'UTF-8' in text_[22] and 'Esc: back' in text_[23], text_
            m.keys(rng.choice(['s', 'm', 'c', '\x1b[C\x1b[B', 's\x1b[D\x1b[D']))
            assert '|' in m.shown[0].text()
            m.lib.tb_says(b'This comes while the menu is there. ' * 5, 180)
            m.host.feed(b'This comes while the menu is there. ' * 5)
            m.settle()
            m.keys('\x1b')
            m.keys('\x1b' if m.cell('VIEW') == 0 and m.cell('BARS') == 2 else '')
            m.compare(f'after menu {n}')
        for t in m.shown:                                   # the terminal was switched off and on: draw it anew
            t.__init__(t.kind)
            t.fresh = True
        m.slowly('\x1d', 's', 'l')
        m.compare('drawn anew')
        m.slowly('\x1d', 'c', 'h')
        assert m.cell('CONN') == 0 and not m.modem.call and 'The call has ended' in m.shown[0].text()


def ansi_screen():
    """A screen as the BBSs of that time had them: all colors, blocks, boxes, bold, blinking, and the cursor going here and there."""
    out = b'\x1b[0m\x1b[2J\x1b[H'
    for r in range(3):
        out += b'\x1b[%d;%dm' % (r % 2, 31 + r) + b'\xb0\xb1\xb2\xdb' * 19 + b'\r\n'
    out += b'\x1b[0;1;37;44m\xc9' + b'\xcd' * 40 + b'\xbb\x1b[0m\r\n'
    for r in range(6):
        out += b'\x1b[1;37;44m\xba\x1b[%d;%d;4%dm' % (r % 2, 30 + r, 6 - r) + bytes(range(0x80 + 20 * r, 0x94 + 20 * r)) * 2 + b'\x1b[0;1;37;44m\xba\x1b[0m\r\n'
    out += b'\x1b[1;37;44m\xc8' + b'\xcd' * 40 + b'\xbc\x1b[0m'
    for bg in range(8):
        out += b'\x1b[%d;46H' % (4 + bg) + b''.join(b'\x1b[%d;%d;%dm%c' % (fg >> 3, 30 + (fg & 7), 40 + bg, 0xDC + fg % 4) for fg in range(16)) + b'\x1b[0m'
    out += b'\x1b[14;5H\x1b[5;33mblinking\x1b[0m \x1b[7mreverse\x1b[0m\x1b[3D\x1b[1;36m<\x1b[s\x1b[20;1Hfar away\x1b[uback\x1b[15;1H\x1b[K' + bytes([1, 2, 3, 4, 5, 6, 14, 15, 16, 17, 30, 31])
    return out + b'\x1b[24;1H\x1b[0;30;47m' + b' ' * 79 + b'\x1b[24;3HYour choice: \x1b[0m'


def sessions(args):
    """What vi, less and top really said, in the pieces that it may come in. The screen is held against the VT100's some 40 times in each. And vttest, if it is here."""
    folder = os.path.join(ROOT, 'tools', 'sessions')
    said = {n: open(os.path.join(folder, n), 'rb').read() for n in sorted(os.listdir(folder))}
    said['a CP437 screen'] = ansi_screen()
    if shutil.which('vttest'):
        import record_term
        host = Host(True)

        def answer(data):
            host.said = b''
            host.feed(data)
            return host.said
        # 1: the cursor, 2: the screen, 3: letters, 8: VT102. In each menu Enter goes on to the next screen
        for n, menu in (('1', ['1\r'] + ['\r'] * 6), ('2', ['2\r'] + ['\r'] * 15), ('8', ['8\r'] + ['\r'] * 14)):
            host.__init__(True)
            said['vttest ' + n] = record_term.record(['vttest', '24x80.80'], menu, answer=answer, quiet=.3)
    rng = random.Random(args.seed)
    for name, data in said.items():
        for kind in both():
            m = Machine(kind)
            m.call(utf8=name != 'a CP437 screen')
            at = 0
            while at < len(data):
                n = rng.randrange(1, len(data) // 20 + 2)
                m.says(data[at:at + n])
                at += n
                m.compare(f'{name}, up to byte {at}')
        print(f'   {name}: {len(data)} bytes', flush=True)


def back_rows(m):
    return [bytes(c[0] for c in row).decode('latin1').rstrip() for row in m.host.gone]


def lookback(args):
    for kind in both():
        m = Machine(kind)
        m.call()
        m.says(b''.join(b'\x1b[3%dmLine %d\r\n' % (n % 8, n) for n in range(300)))
        m.says(b'\x1b[0m\x1b[2J\x1b[HA new page')
        rows = m.host.gone + m.host.cells
        m.slowly('\x1d', 's', 'b')

        def look(back):
            at = len(rows) - 24 - back
            want = rows[at:at + 23] + [None]
            for t in m.shown:
                for r in range(23):
                    have = ''.join(' ' if u == 32 else u for u, _, _ in t.cells[r]).rstrip()
                    good = bytes(c[0] for c in want[r]).decode().rstrip()
                    assert have == good, f'{t.kind}: {back} rows back, row {r}: it shows {have!r}, and it should be {good!r}'
        look(0)
        for keys, back in (('\x1b[A', 1), ('\x1b[5~', 23), ('\x1b[B', 22), ('\x1b[H', 134), ('\x1b[A', 134), ('\x1b[6~', 112), ('\x1b[F', 0), ('\x1b[B', 0), ('\x1b[5~', 22), ('\x1b[6~', 0)):
            m.keys(keys)
            look(back)
        m.lib.tb_says(b' and more', 9)                      # (it waits until somebody reads again)
        m.host.feed(b' and more')
        m.keys('\x1b[H')
        look(134)
        m.keys('\x1b')
        m.compare('after looking back')
        m.hang()
        m.slowly('\x1b', 's', 'b')                          # and when the call is over
        assert 'A new page' in m.shown[0].text() and 'Esc: back' in m.shown[0].text()
        m.keys('\x1b')
        assert 'The phone book' in m.shown[0].text() and 'Alpha BBS' in m.shown[0].text()


def as_text(rows):
    """What the capture makes of rows: plain ASCII, no blanks at the end, and several empty rows are one."""
    out, empty = b'', False
    for row in rows:
        codes = bytes(c[0] for c in row).rstrip(b' ')        # (CP437 has a second blank, $FF. That one counts as a letter)
        line = bytes(ASCII.get(c, c) for c in codes)
        if not line:
            empty = True
            continue
        out += (b'\r\n' if empty else b'') + line + b'\r\n'
        empty = False
    return out


def capture(args):
    rng = random.Random(args.seed)
    for kind in both():
        m = Machine(kind)
        m.call()
        m.says(b'This was there before\r\n')
        for n, name in enumerate(('notes.txt', 'PHONE2', 'notes.txt')):
            m.slowly('\x1d', 'f', 'c', name + '\r')
            assert m.cell('CAP') == 1, m.shown[0].text()
            m.compare('the capture has begun')
            m.keys('\x1d')
            assert 'Capture' in m.shown[0].text()
            m.keys('\x1b')
            m.host.gone = []
            for k in range(60 if args.long else 25):
                m.says(b''.join(one_order(rng) if rng.random() < .3 else text(rng, False) + b'\r\n' * rng.choice([0, 1, 1, 3]) for _ in range(20)))
                m.compare(f'capture {n}, piece {k}')
            m.says(b'\x1b[r')
            want = as_text(m.host.gone + m.host.cells)
            if n < 2:
                m.slowly('\x1d', 'f', 'c')
                assert 'on the card' in m.shown[0].text(), m.shown[0].text()
                m.keys(' ')
                m.compare('the capture is over')
            else:
                m.gone()                                    # (and the end of the call is the end of it. The modem's own last words are on the screen then)
                m.keys(' ')
                m.host.feed(b'\r\nNO CARRIER\r\n')
                want = as_text(m.host.gone + m.host.cells)
            have = m.files()[name.upper()]
            assert have == want, f'{name}: {len(have)} bytes, and it should be {len(want)}: ' + next((f'byte {i}: {have[i - 20:i + 20]} and {want[i - 20:i + 20]}' for i in range(min(len(have), len(want))) if have[i] != want[i]), '')
        assert m.files()['PHONE.TXT'] == BOOK


class Line:
    """Between the ROM and a program of lrzsz: what a modem and a BBS do with the bytes. telnet: $FF goes twice, and a word of Telnet comes in between now and then."""
    def __init__(self, m, command, telnet, rng, stops=0, bad=0):
        self.m, self.telnet, self.rng, self.stops, self.bad = m, telnet, rng, stops, bad
        self.dir = tempfile.mkdtemp()
        self.command = command
        self.iac = 0
        m.modem.told = self.told
        self.back = b''

    def told(self, data):
        for b in data:
            if self.telnet:
                if self.iac == 1:
                    self.iac = 0
                    if b != 255:
                        self.iac = 2
                        continue
                elif self.iac == 2:
                    self.iac = 0
                    continue
                elif b == 255:
                    self.iac = 1
                    continue
            self.back += bytes([b])

    def run(self, until):
        import fcntl
        import select
        p = subprocess.Popen(self.command, cwd=self.dir, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, bufsize=0)
        fcntl.fcntl(p.stdout, fcntl.F_SETFL, os.O_NONBLOCK)
        m, over, t0 = self.m, 0, time.time()
        held = rounds = 0
        while over < 40:
            assert time.time() - t0 < (60 if self.bad else 20), f'{self.command}: it takes too long\n' + m.shown[0].text()
            if self.stops:                                  # the modem holds /CTS for a while, and once for 0.6 seconds. (rb gives a block up after a second without a byte)
                held = max(held - 1, 0) if held else 15 if (rounds := rounds + 1) == 12 else self.rng.randrange(1, 4) if self.rng.random() < self.stops else 0
                m.lib.tb_hold(held > 0)
            m.lib.tb_run(300_000, 1)
            m.collect()
            busy = bool(self.back)
            if self.back and p.poll() is None:
                data, self.back = self.back, b''
                if self.bad and self.rng.random() < self.bad / 15:      # (these come 16 at a time, and a block of 1,024 is 64 of them)
                    data = bytes([data[0] ^ 4]) + data[1:]
                try:
                    p.stdin.write(data)
                except BrokenPipeError:
                    pass
            ready = select.select([p.stdout], [], [], .002 if busy else .04)[0]         # (rb waits a second here and there by a real clock, so when nothing goes on the model may not run ahead of it)
            data = (p.stdout.read(4096) or b'') if ready else b''
            if data:
                if self.bad and self.rng.random() < self.bad:
                    i = self.rng.randrange(len(data))
                    data = data[:i] + bytes([data[i] ^ 16]) + data[i + 1:]
                if self.telnet:
                    data = data.replace(b'\xff', b'\xff\xff')
                    if self.rng.random() < .1:
                        data = b'\xff\xfd\x00' + data + b'\xff\xfb\x00'
                m.lib.tb_says(data, len(data))
            if p.poll() is not None and until in m.shown[0].text():
                over += 20
        m.lib.tb_hold(0)
        m.settle()
        p.stdin.close()
        p.stdout.close()
        return p.returncode


def transfer_setup(args):
    r = random.Random(args.seed)
    hard = bytes([255, 255, 13, 0, 13, 10, 24, 24, 26, 255, 240, 255, 0]) * 30
    files = {'small.txt': b'one line\r\n', 'ff.bin': b'\xff' * 3000 + hard, 'game.bas': hard + r.randbytes(5000) + b'\xff', 'k.bin': r.randbytes(4096), 'empty.txt': b'', 'big.z5': r.randbytes(100_000 if args.long else 20_000) + b'!'}
    card = {'PHONE.TXT': BOOK, **{n.upper(): d for n, d in files.items() if n != 'game.bas' and n != 'big.z5'}}

    def machine(kind, telnet):
        m = Machine(kind, files=card if telnet is not None else None)
        m.call()
        if telnet:
            m.lib.tb_says(b'\xff\xfb\x01\xff\xfd\x18', 6)
            m.settle()
        m.says(b'Ready.\r\n\x1b[1;33mAt your service\x1b[0m \xb0\r\n')
        m.compare('before')
        m.modem.sent = b''
        return m

    def whole(m):
        """All of the card, in all its folders."""
        c = cards.Card()
        one = (ctypes.c_uint8 * 512)()
        found = {}
        for folder, first in cards.FOLDERS.items():
            for n in list(range(16)) + [256 * k + i for k in range(1, 12) for i in range(256)]:
                if m.lib.tb_card_sector((first << 16) + n, one):
                    c.sectors[(first << 16) + n] = bytes(one)
        for folder in cards.FOLDERS:
            try:
                for _, n, _ in c.files(folder):
                    found[folder, n.decode()] = c.read(n, folder)
            except (KeyError, ValueError):
                pass
        return found
    place = lambda n: 'BAS' if n.endswith('.bas') else 'Z' if n.endswith('.z5') else 'TXT'
    return files, card, machine, whole, place


def transfer_run(how_):
    args, (telnet, stops, bad), way = how_
    files, card, machine, whole, place = transfer_setup(args)
    r, done = random.Random(args.seed), 0
    names = list(files) if not bad or args.long else ['ff.bin', 'game.bas']
    what = f'telnet {telnet}, stops {stops}, bad {bad}'
    # to VMH11: all at once by YMODEM, and one by XMODEM
    for how, some in () if way else (('sb', names), ('sb -k', names if args.long else ['big.z5']), ('sx', ['game.bas']), ('sx -k', ['ff.bin'])):
        m = machine('pico', telnet)
        line = Line(m, [*how.split(), '-q', *some], telnet, r, stops, bad)
        for n in some:
            open(os.path.join(line.dir, n), 'wb').write(files[n])
        m.slowly('\x1d', 'f', 'r')
        m.keys(('' if 'sb' in how else some[0]) + '\r', settle=False)
        code = line.run('Any key')
        shutil.rmtree(line.dir)
        assert ' Done.' in m.shown[0].text(), f'{how}, {what}: {m.shown[0].text()[-80:]}'
        assert code == 0, f'{how}, {what}: it says {code}'
        have = whole(m)
        for n in some:
            got = have.get((place(n), n.upper()))
            assert got == (files[n] if 'sb' in how else files[n].rstrip(b'\x1a')), f'{how}, {what}: {n} is {None if got is None else len(got)} bytes long, or others'
        m.keys(' ')
        m.compare(f'{how}: after it')
        m.says(b'And the call goes on\r\n')
        m.compare(f'{how}: the call goes on')
        done += len(some)
    # from VMH11
    for how, key, some in () if not way else (('rb', 'y', names), ('rx', 'x', ['ff.bin']), ('rx -c', 'x', ['k.bin'])):
        for n in some:
            if n.upper() not in card:
                continue
            m = machine('pc', telnet)
            line = Line(m, [*how.split(), '-q', *(['out.bin'] if 'rx' in how else [])], telnet, r, stops, bad)
            m.slowly('\x1d', 'f', 's', n + '\r')
            m.keys(key, settle=False)
            code = line.run('Any key')
            assert ' Done.' in m.shown[0].text(), f'{how}, {what}, {n}: {m.shown[0].text()[-80:]}'
            assert code == 0, f'{how}, {what}, {n}: it says {code}'
            there = os.listdir(line.dir)
            assert [x.upper() for x in there] == ['OUT.BIN' if 'rx' in how else n.upper()], (how, what, n, there)      # (rb makes small letters of a name that is all capitals)
            got = open(os.path.join(line.dir, there[0]), 'rb').read()
            shutil.rmtree(line.dir)
            want = files[n] if how == 'rb' else files[n] + b'\x1a' * (-len(files[n]) % 128)
            assert got == want, f'{how}, {what}: {n} came as {len(got)} bytes, and it should be {len(want)}'
            m.keys(' ')
            m.compare(f'{how}: after it')
            done += 1
    print(f'   {"from" if way else "to"} VMH11, {what}: right', flush=True)
    return done


def transfers(args):
    if not shutil.which('sb'):
        print('   lrzsz is not here: apt install lrzsz')
        return
    import multiprocessing
    library()                                               # (built once, before the eight want it)
    with multiprocessing.Pool(8) as pool:                   # (most of the time each waits for lrzsz's clock, so eight at once are no load)
        done = sum(pool.map(transfer_run, [(args, how, way) for how in ((True, 0, .03), (True, .1, 0), (True, 0, 0), (False, 0, 0)) for way in (1, 0)], 1))
    files, card, machine, whole, place = transfer_setup(args)
    # what goes wrong: Esc, the end of the call, no such file, no card, no name
    for name, do in (('Stopped', lambda m: m.keys('\x1b')), ('It broke off', lambda m: m.modem.hang(False))):
        m = machine('pico', True)
        m.slowly('\x1d', 'f', 'r')
        m.keys('\r', settle=False)
        m.run(20_000_000)
        do(m)
        m.settle()
        assert name in m.shown[0].text(), m.shown[0].text()
    m = machine('pico', True)
    m.slowly('\x1d', 'f', 's', 'nothere.txt\r', 'x')
    assert 'No such file' in m.shown[0].text()
    m.keys(' ')
    m.compare('no such file')
    m.put({}, False)
    m.slowly('\x1d', 'f', 's', 'small.txt\r', 'x')
    assert 'No SD card' in m.shown[0].text(), m.shown[0].text()
    m.keys(' ')
    m.compare('no card')
    print(f'   {done} files')


def web(args):
    r = random.Random(args.seed)
    pages = {b'example.com/a.txt': b'A small one\r\n', b'http://example.com/game.bas': bytes(range(256)) * 40, b'https://example.com/x': r.randbytes(512 * 9), b'example.com/0': b'', b'big': r.randbytes(140_000), b'broken': r.randbytes(3000)}
    m = Machine('pc')
    plain, asked = m.modem.command, []

    def command(line):
        g = re.fullmatch(rb'AT&G"([^"]*)"', line)
        if re.fullmatch(rb'ATS45=\d', line):
            m.modem.bin = int(line[-1:])
            return m.modem.says(b'\r\nOK\r\n')
        if not g:
            return plain(line)
        assert m.modem.bin == 3
        data = pages.get(g[1])
        asked.append(g[1])
        if not data:
            return m.modem.says(b'\r\n\r\nERROR\r\n')
        head = b'[ 0 %d ]\r\n' % len(data)
        m.modem.says(head + (data[:1000] if g[1] == b'broken' else data + b'\r\n\r\nOK\r\n'))
    m.modem.command = command
    for n, (address, data) in enumerate(pages.items()):
        name = {1: 'GAME.BAS'}.get(n, f'WEB{n}.TXT')
        m.slowly('\x1b', 'f', 'w', address + b'\r')
        m.keys(name.lower() + '\r', settle=False)
        want = {b'example.com/0': 'could not get it', b'big': 'Too big', b'broken': 'broke off'}.get(address, 'Done.')
        for _ in range(3000):
            m.run(1_000_000)
            if 'Any key' in m.shown[0].text():
                break
        m.settle()
        assert want in m.shown[0].text(), f'{address}: {m.shown[0].text()[-80:]}'
        assert asked[-1] == address
        m.keys(' ')
        assert 'Alpha BBS' in m.shown[0].text() and m.cell('MODEM') == 2, m.shown[0].text()
        if n != 1:
            assert m.files().get(name) == (data if want == 'Done.' else None), f'{address}: the file is not the same'
        assert m.modem.bin == 0
    m.call()                                                # and a call works as before
    m.says(b'Hello')
    m.compare('a call after it')


def speed(args):
    """Bytes a second that the ROM takes in, with a line at 115,200 baud: that is 11,520 a second at the most."""
    words = b'The quick brown fox jumps over the lazy dog. 0123456789 and so on to the end.\r\n'
    color = b''.join(b'\x1b[%d;%dm%s' % (n % 2, 30 + n % 8, b'word%d ' % n) for n in range(12)) + b'\r\n'
    for kind in both():
        for name, before, data in (('plain letters, no end of line', b'', b'abcdefg ' * 3000), ('lines of 79 letters, and the screen scrolls', b'\x1b[24H', words * 300),
                                   ('lines of 10 letters', b'\x1b[24H', b'ten a line\r\n' * 1500), ('only ends of lines', b'\x1b[24H', b'\r\n' * 3000), ('a new color at every word', b'\x1b[24H', color * 150),
                                   ('a new color at every letter', b'\x1b[24H', b''.join(b'\x1b[3%dm%c' % (n % 8, 65 + n % 26) for n in range(4000))),
                                   ('rows 2 to 23 scroll, lines of 79 letters', b'\x1b[2;23r\x1b[23H', words * 200), ('rows 2 to 23 scroll, only ends of lines', b'\x1b[2;23r\x1b[23H', b'\r\n' * 1500),
                                   ('rows 2 to 23 scroll back', b'\x1b[2;23r\x1b[2H', b'\x1bM' * 1000), ('a letter goes in at the left end of a full row', b'\x1b[H' + b'x' * 80 + b'\x1b[4h', b'\x1b[Hy' * 500),
                                   ('the CP437 screen of this test', b'', ansi_screen() * 10)):
            m = Machine(kind)
            m.call()
            m.says(before)
            took = m.says(data)
            m.compare(name)
            print(f'   {kind:4} {len(data) * CLOCK / took:6.0f} bytes a second: {name}', flush=True)


PARTS = {'start': start, 'orders': orders, 'random': randomly, 'letters': letters, 'telnet': telnet, 'keys': keys, 'book': book, 'menus': menus, 'sessions': sessions, 'lookback': lookback, 'capture': capture, 'transfers': transfers, 'web': web, 'speed': speed}


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('parts', nargs='*', choices=[[], *PARTS], metavar='PART')
    p.add_argument('--long', action='store_true')
    p.add_argument('--seed', type=int, default=1)
    args = p.parse_args()
    for name in args.parts or PARTS:
        t = time.time()
        PARTS[name](args)
        print(f'{name}: right ({time.time() - t:.1f} s)', flush=True)


if __name__ == '__main__':
    main()
