#!/usr/bin/env python3
"""Test the editor, ROM bank 26, against a second editor and two terminals that are written here.

    python3 tools/test_editor.py [PART ...] [--keys N] [--seed N]

The ROM runs on the fast model (tools/edit_bench.c), with a serial line that takes its real time. What it is
held against shares no code and no method with it: Reference keeps the text in one piece, and works the whole
screen out from the start each time.

    keys        random keys by the hundred thousand, and after each few of them: is the text the same, and the
                cursor's line, and does each terminal show what drawing it all afresh would give?
    edges       an empty file, no line end at the end, lines of 79 to 1,000 characters, tabs, LF alone, bytes
                from $80 up, a full buffer
    marks       what is marked: every kind of place for its two ends, more than can be cut, and all of a full text
    menus       every line of every menu, by its letters and by the arrows
    undo        take back all that was done, and do it all again: the text and the cursor at each step, both ways. The log
                full, and changes that are too big for it
    replace     every place shown that it asks about, all the answers, in a block, too much for the log, the text full
    code        each command for code, on all kinds of blocks. The blanks that Enter copies. The other bracket, and to a line
    record      keys recorded and played: once and many times, with questions in them, taken back, too many of them, and Esc
    paste       50K pasted at the line's full speed, and typing while a file is saved and opened
    files       open, save, save under another name, the list with 0 to 255 files, no card, a full card, a file
                that is too big
    pull        the card is pulled out at every stage of a save: the old file or the new one is there, whole
    reset       RESET at any moment: the text comes back, and junk does not
    others      what is saved here loads in B8Script, BASIC and Lisp, and what they save opens here
    times       how long a key takes, and a jump
"""
import argparse
import copy
import ctypes
import functools
import os
import random
import re
import subprocess
import sys
import tempfile

import card as cards
import harness_vmh11 as harness
import places

ROOT = harness.ROOT
WIDE, ROWS = 79, 23
CLOCK = 7372800
BUFFER = 4096
LOG = 4096                              # what is kept of the changes
ROOM = 50175                            # a letter can be typed while the text is shorter than this. (An Enter is two: so 50,176)


class Undone(Exception):
    """It was too much for the log, and the answer was no."""


# ---------------------------------------------------------------- the second editor
@functools.lru_cache(200000)
def lay(line, ended):
    """Lay out one line of text, given with its line end: a list of rows, each (first, cells, goes on), where a cell is
    (which byte, what is shown). ended: the line has an end; else it is the text's last."""
    body = line[:-1] if ended else line
    if ended and body.endswith(b'\r'):
        body = body[:-1]
    rows, cells, first, i = [], [], 0, 0
    while i < len(body):
        if len(cells) == WIDE:                              # no place for this one
            blank = max((k for k in range(1, WIDE) if cells[k][1] == ' '), default=WIDE - 1)
            rest = cells[blank + 1:]
            rows.append((first, cells[:blank + 1], True))
            first = rest[0][0] if rest else i
            cells = rest
            continue
        c = body[i]
        if c == 9:
            to = min(WIDE, len(cells) // 8 * 8 + 8)
            cells = cells + [(i, ' ')] * (to - len(cells))
        else:
            cells = cells + [(i, shown(c))]
        i += 1
    rows.append((first, cells, False))
    return rows


def shown(c):
    if c < 32:
        return '~' + chr(c + 64)                            # (~: dark on light)
    if 127 <= c < 160:
        return '~?'
    return chr(c)


# The menus: (name, [(letter, words, the key that does the same, or its name if it has none)])
KEY_SHOWN = {'open': '^O', 'save': '^S', 'save as': '^A', 'undo': '^Z', 'redo': '^Y', 'cut': '^X', 'copy': '^C', 'paste': '^V', 'mark': '^K', 'find': '^F', 'replace': '^R', 'go': '^G', 'other bracket': '^E', 'top': '^T', 'bottom': '^B', 'play': '^P'}
MENUS = [('File', [('N', 'New text', 'new'), ('O', 'Open', 'open'), ('S', 'Save', 'save'), ('A', 'Save as', 'save as'), ('P', 'Put a file in here', 'get'), ('B', 'Save the block', 'save block')]),
         ('Edit', [('U', 'Undo', 'undo'), ('R', 'Redo', 'redo'), ('X', 'Cut', 'cut'), ('C', 'Copy', 'copy'), ('V', 'Paste', 'paste'), ('K', 'Mark', 'mark'), ('A', 'Mark all', 'mark all')]),
         ('Search', [('F', 'Find', 'find'), ('R', 'Replace', 'replace'), ('G', 'Go to line', 'go'), ('O', 'Other bracket', 'other bracket'), ('T', 'Top', 'top'), ('B', 'Bottom', 'bottom')]),
         ('Code', [('I', 'Indent', 'indent'), ('L', 'Less indent', 'less'), ('P', 'Put before each line', 'front'), ('T', 'Take that away again', 'off'),
                   ('C', 'CAPITALS', 'capitals'), ('S', 'small letters', 'small'), ('K', 'Keep the indent', 'keep')]),
         ('Keys', [('R', 'Record or stop', 'record'), ('P', 'Play', 'play'), ('M', 'Many times', 'times')])]
MENU_ONLY = {k: (3, n) for n, k in enumerate(['indent', 'less', 'front', 'off', 'capitals', 'small', 'keep'])}
MENU_ONLY.update({'mark all': (1, 6), 'record': (4, 0), 'times': (4, 2)})
ASKS = {'new', 'open', 'save', 'save as', 'find', 'replace', 'go', 'front', 'off', 'get', 'save block', 'times'}           # these ask something, or need the card: the random keys leave them out


class Reference:
    _at = 0

    @property
    def at(self):
        return self._at

    @at.setter
    def at(self, n):                                        # wherever the cursor moves, what is typed there is a new step
        self.moved |= n != self._at
        self._at = n

    hold = False
    if_asked, typed_answers = [], []                        # what is typed if a command asks whether it is not too much. And what was typed
    folder = 'TXT'
    asked = None                                            # what Replace asks at a place, while it does
    seen = None                                             # or a list, and then every text that there ever was goes into it
    menu_at, line_at, menu = 0, 0, None                     # where the menus were last, and None, or 'menu' or 'line': what a letter means

    # what is recorded: a list of keys, and what of each the ROM keeps: one byte, or two for a command without a key
    record, recording, played = [], False, False            # played: the last key played something
    stream, times, playing, start_of_play = [], 0, False, 0
    dropped = 0

    def __init__(self, text=b'', name=b''):
        self.new(text, name)
        self.clip, self.chain, self.needle = b'', False, b''
        self.lines_cut = True                               # what was cut or copied is whole lines
        self.keeps, self.drawn = True, True                 # Enter copies the blanks of the line above, but only if the screen was drawn since the key before
        self.message = None

    def new(self, text, name):
        self.moved = True
        self.text, self.name, self.at = text, name, 0
        self.saved = True
        self.goal = None
        self.mark = None
        self.forget()

    # ---- Ctrl-Z and Ctrl-Y. Here a step is the whole text before it and after it. But the ROM keeps them in 4096 bytes, so how many
    #      of them there are has to be reckoned as it does it: a step takes 1 byte, and 4 for each 63 letters of one kind in a row, and the letters
    def forget(self):
        self.steps, self.ahead = [], []                     # each {'was': (text, cursor), 'is': the same, 'rows': [[kind, letters, the text, the cursor]], 'size'}
        self.fresh, self.moved, self.unkept, self.waits = True, True, False, None

    def typed(self):
        """Letters that follow each other are one step, up to 1K."""
        if self.moved or not self.playing and self.steps[-1]['size'] > 1024:
            self.fresh = True

    def log(self, kind, change):
        """Do this change of one letter, and keep it."""
        if self.unkept:
            change()
            return
        self.ahead = []
        step = self.steps[-1] if self.steps else None
        if self.fresh or self.moved or step['rows'][-1][0] != kind or step['rows'][-1][1] == 63:
            part = self.fresh and self.playing and self.start_of_play < self.written()      # (all that is played at once is one step, of parts)
            while sum(s['size'] for s in self.steps) + 68 >= LOG:           # (there has to be room for all of a new row)
                if (part or not self.fresh) and all(s['part'] for s in self.steps[1:]):         # one step fills it all: it asks
                    if self.answer('yYnN', True) not in (ord('y'), ord('Y')):
                        self.stop()
                        self.back_to(self.steps[0]['was'])
                        self.steps = []
                        raise Undone
                    self.forget()
                    self.unkept = True
                    change()
                    return
                self.dropped += self.steps.pop(0)['size']
                while self.steps and self.steps[0]['part']:
                    self.dropped += self.steps.pop(0)['size']
            if self.fresh:
                step = {'was': (self.text, self.at), 'rows': [], 'size': 1, 'part': part}
                if not part:
                    self.start_of_play = self.written()
                self.steps.append(step)
                self.fresh = False
            step['rows'].append([kind, 0, self.text, self.at])
            step['size'] += 4
        step['rows'][-1][1] += 1
        step['size'] += 1
        change()
        self.moved = False
        step['is'] = (self.text, self.at)

    def written(self):
        return self.dropped + sum(s['size'] for s in self.steps)

    def stop(self):
        self.stream, self.times, self.playing, self.fresh = [], 0, False, True

    def ask(self, n, *command):
        """Is this too much for the log? Then the command waits for a Y or an N."""
        if n >= 3840 and not self.unkept:
            self.waits = command
        return self.waits if not self.unkept else None

    def passes(self, step):
        """For RESET: the texts between the rows of a step, on the way through it. But if some letters came for others that went, there is
        nothing between those two."""
        if self.seen is not None:
            self.seen += [b[2] for a, b in zip(step['rows'], step['rows'][1:]) if (a[0], b[0]) != ('in', 'del')]

    def back_to(self, moment):
        self.set(*moment)
        self.fresh = True
        self.snap()

    # ---- what the text looks like
    def lines(self):
        """[(where it starts, the line with its end)]"""
        out, at = [], 0
        for line in self.text.split(b'\n'):
            out.append((at, line + b'\n'))
            at += len(line) + 1
        out[-1] = (out[-1][0], out[-1][1][:-1])
        return out

    def rows(self):
        """[(first byte, cells, goes on, where the row's end is for the cursor)]"""
        out = []
        lines = self.lines()
        for n, (at, line) in enumerate(lines):
            ended = n < len(lines) - 1
            end = at + len(line) - (0 if not ended else 2 if line.endswith(b'\r\n') else 1)
            for first, cells, more in lay(line, ended):
                out.append((at + first, [(at + i, c) for i, c in cells], more, end))
        return out

    def where(self, rows, at=None):
        """The row and column of a place."""
        at = self.at if at is None else at
        r = max(i for i, row in enumerate(rows) if row[0] <= at)
        return r, sum(1 for i, _ in rows[r][1] if i < at)

    def place(self, rows, r, goal):
        first, cells, more, end = rows[r]
        col = min(goal, len(cells) - 1 if more else len(cells))
        return cells[col][0] if col < len(cells) else end

    def line_no(self):
        return self.text.count(b'\n', 0, self.at) + 1

    def start(self):
        return self.text.rfind(b'\n', 0, self.at) + 1

    def end(self):
        e = self.text.find(b'\n', self.at)
        return len(self.text) if e < 0 else e

    def block(self):
        """What is marked: from where to where. None if it is nothing."""
        return None if self.mark in (None, self.at) else (min(self.mark, self.at), max(self.mark, self.at))

    def pair(self, sure=False):
        """Where the bracket is that belongs to the one at the cursor, or None. With something marked none is shown,
        but Ctrl-E goes there (sure)."""
        if self.block() and not sure:
            return None
        t = self.text
        opens, shuts = b'([{', b')]}'
        for at, kinds in ((self.at, opens + shuts), (self.at - 1, shuts)):
            if not (0 <= at < len(t) and t[at] in kinds):
                continue
            up = t[at] in opens
            me = t[at]
            other = (shuts if up else opens)[(opens if up else shuts).index(me)]
            deep, i = 0, at
            while 0 <= i < len(t):
                deep += (t[i] == me) - (t[i] == other)
                if deep == 0:
                    return i
                if deep == 256:
                    return None
                i += 1 if up else -1
            return None
        return None

    # ---- changes
    def put(self, b):
        for c in b:
            self.log('in', lambda c=c: self.set(self.text[:self.at] + bytes([c]) + self.text[self.at:], self.at + 1))

    def set(self, text, at):
        self.text, self.at, self.saved, self.mark = text, at, False, None
        if self.seen is not None and not self.hold:
            self.seen.append(text)

    def instead(self, n, new):
        """n letters after the cursor go and new comes, all at once for a RESET."""
        self.hold = True
        try:
            self.put(new)
            for _ in range(n):
                self.take_after()
        finally:
            self.hold = False
        if self.seen is not None:
            self.seen.append(self.text)

    def full(self, more=0):
        if len(self.text) + more > ROOM - 1:
            self.message = 'The text is full'
            return True
        return False

    def take_before(self):
        self.log('back', lambda: self.set(self.text[:self.at - 1] + self.text[self.at:], self.at - 1))

    def take_after(self):
        self.log('del', lambda: self.set(self.text[:self.at] + self.text[self.at + 1:], self.at))

    def erase(self, a, b):
        """What is marked goes."""
        self.fresh = True
        take = self.take_before if self.at == b else self.take_after
        for _ in range(b - a):
            take()
        self.end_step()

    def end_step(self):
        self.fresh = True
        self.snap()

    def answer(self, which, live=False):
        """The next answer that counts. If there are no more of them, Esc is typed. What plays answers too, but not when it asks if it is not too much."""
        while True:
            if self.playing and not live:
                if self.stream:
                    a = self.stream.pop(0)
                    if a == 'esc' or isinstance(a, int) and chr(a) in which:
                        return a
                    continue
                self.stop_asking()
            answers = self.if_asked if self.playing else self.answers
            a = answers.pop(0) if answers else 'esc'
            self.typed_answers.append(a)
            if self.recording and not live:
                self.record.append(a)
            if a == 'esc' or isinstance(a, int) and chr(a) in which:
                return a

    def stop_asking(self):
        """It asks, and no more keys are recorded: from here on he answers himself."""
        self.stream, self.times, self.playing = [], 0, False

    def replace(self, old, new, answers, places=10**9):
        """It goes from the top down, through what is marked if anything is. answers: what is typed at each place, one after the other.
        places: at so many of them it still asks when this is done."""
        self.answers = list(answers)
        self.needle = old
        start, end = self.block() or (0, len(self.text))
        self.fresh, everything, count = True, False, 0
        self.message = None
        at = start
        try:
            while True:
                at = self.text.find(old, at, end)
                if at < 0:
                    break
                self.at = at
                if not everything:
                    places -= 1
                    if not places:
                        self.mark, self.asked = at + len(old), 'Replace this one? Y, N, A: all the rest, Esc: stop'
                        return
                    a = self.answer('yYnNaA')
                    if a == 'esc':
                        break
                    if chr(a) in 'nN':
                        at += len(old)
                        continue
                    everything = chr(a) in 'aA'
                if self.full(len(new)):
                    break
                self.instead(len(old), new)
                count += 1
                at += len(new)
                end += len(new) - len(old)
        except Undone:
            return
        finally:
            self.unkept = self.unkept and self.playing      # (once he has said yes, that goes for all that is played)
        self.mark = None
        self.message = self.message or f'Replaced: {count}'
        self.end_step()

    def big_command(self, what):
        """Do this command, which may ask if it is too much for the log."""
        self.answers = list(self.if_asked)
        self.fresh, self.message = True, None
        try:
            what()
        except Undone:
            return
        finally:
            self.unkept = self.unkept and self.playing      # (once he has said yes, that goes for all that is played)
        self.end_step()

    def each_line(self, new, times, take):
        """For each marked line, or for this one."""
        block = self.block()
        at, end = block or (self.at, self.at)
        self.at = first = self.text.rfind(b'\n', 0, at) + 1
        while True:
            if self.text[self.at:self.at + 1] not in (b'', b'\r', b'\n'):
                for _ in range(times):
                    if not take:
                        if self.full(len(new)):
                            break
                        self.instead(0, new)
                        end += len(new)
                    elif self.text.startswith(new, self.at):
                        self.instead(len(new), b'')
                        end -= len(new)
                    else:
                        break
                if self.message:
                    break
            if not block:
                break
            nl = self.text.find(b'\n', self.at)
            self.at = nl + 1 if nl >= 0 else len(self.text)
            if self.at >= end:
                break
        self.mark = first if block else None

    def case(self, small):
        block = self.block()
        at, end = block or (self.start(), self.end())
        self.at = at
        while self.at < end:
            old = self.text[self.at:min(end, self.at + 60)]
            new = old.lower() if small else old.upper()     # (of bytes these change only A to Z)
            if old == new:
                self.at += len(old)
            elif self.full(len(new)):
                break
            else:
                self.instead(len(old), new)
        self.mark = at if block else None

    def go(self, n):
        starts = [at for at, _ in self.lines()]
        if self.folder == 'BAS':
            def number(at):
                digits = re.match(rb'[0-9]*', self.text[at:])[0]
                return int(digits or b'0') & 65535
            self.at = next((at for at in starts if number(at) >= n), len(self.text))
        else:
            self.at = starts[max(n, 1) - 1] if n <= len(starts) else len(self.text)

    def snap(self):
        if self.at and self.text[self.at - 1:self.at + 1] == b'\r\n':
            self.at -= 1

    def line_end(self):
        """Does a line end here have a CR?"""
        s = self.start()
        if s:
            return self.text[s - 2:s - 1] == b'\r' if s > 1 else False
        e = self.text.find(b'\n', self.at)
        if e < 0:
            return True
        return e > self.at and self.text[e - 1:e] == b'\r'

    # ---- the keys. self.top is the ROM's own first row: which rows are shown is its choice, within limits
    def key(self, k, top=None):
        """k is a letter as an int, or a key's name."""
        self.typed_answers, self.played = [], False
        if k == 'nothing':
            return
        self.message = None
        self.was_drawn, self.drawn = self.drawn, False
        if self.waits:                                      # it has asked: Y or N?
            if k in (ord('y'), ord('Y')):
                self.forget_all_but(self.waits)
                self.go_on()
            elif k in (ord('n'), ord('N'), 'esc'):
                self.waits = None
                self.stop()
            return
        if self.menu:
            k = self.in_menu(k)
            if k is None:
                return
        elif k == 'esc':
            self.menu = 'menu'
            return
        if self.recording and k not in ('record', 'play') and not (isinstance(k, tuple) and k[0] == 'times'):
            self.record += elements(k)
        self.press(k)

    def press(self, k):
        chain, self.chain = self.chain, False
        goal, self.goal = self.goal, None
        block = self.block()
        if isinstance(k, int):
            if self.full():
                self.stop()
                return
            self.typed()
            try:
                self.put(bytes([k]))
            except Undone:
                pass
            return
        self.command(k, chain, goal, block)

    def play(self, times):
        if not self.record:
            self.message = 'Nothing is recorded'
            return
        self.played, self.playing, self.times, self.stream = True, True, times - 1, list(self.record)
        self.fresh, self.start_of_play = True, self.written()
        self.go_on()

    def go_on(self):
        """Play, until it is done or asks him something."""
        while self.playing and not self.waits:
            if not self.stream:
                if not self.times:
                    self.stop()
                    break
                self.times -= 1
                self.stream = list(self.record)
            k = self.stream.pop(0)
            self.message = None
            if k == 'esc':                                  # (it was an answer)
                self.chain, self.goal = False, None
                continue
            if isinstance(k, tuple) and k[0] == 'ask':
                words = []
                for _ in range(2 if k[1] == 'replace' else 1):
                    n = self.stream.index('enter')
                    words.append(bytes(self.stream[:n]))
                    del self.stream[:n + 1]
                k = (k[1], int(words[0])) if k[1] == 'go' else (k[1], *words) + ((),) * (k[1] == 'replace')
            elif isinstance(k, tuple) and k[0] == 'unmark':
                k = 'esc'
            self.was_drawn, self.drawn = True, False
            self.press(k)
        if not self.playing:
            self.unkept, self.fresh = False, True

    def forget_all_but(self, k):
        """Yes, do it, though it can not be taken back."""
        self.forget()
        self.unkept = True
        self.command(*k)
        self.unkept, self.fresh = self.playing, True

    def command(self, k, chain, goal, block):
        what = k[0] if isinstance(k, tuple) else k
        if what in MENU_ONLY and not self.playing:          # (so this menu was open)
            self.menu_at, self.line_at = MENU_ONLY[what]
        if self.playing and (k == 'enter' and self.full() or k == 'paste' and self.clip and self.full(len(self.clip))):
            self.stop()
        elif k == 'record':
            self.recording = not self.recording
            if self.recording:
                self.record = []
            else:
                self.message = 'Recorded. Ctrl-P plays it'
        elif k == 'play' or what == 'times':
            if self.recording:
                self.recording, self.message = False, 'Recorded. Ctrl-P plays it'
            elif k == 'play' or k[1]:
                self.play(1 if k == 'play' else min(k[1], 255))
        elif k == 'enter':
            if not self.full():
                self.fresh = True
                blanks = re.match(rb'[ \t]*', self.text[self.start():self.at])[0]
                for b in (b'\r\n' if self.line_end() else b'\n'):
                    self.put(bytes([b]))
                for b in blanks if self.keeps and self.was_drawn else b'':
                    if self.full():
                        break
                    self.put(bytes([b]))
                self.fresh = True
        elif k in ('back', 'del') and block:
            if self.ask(block[1] - block[0], k, chain, goal, block):
                return
            self.erase(*block)
        elif k in ('cut', 'copy') and block:
            a, b = block
            if b - a > BUFFER - 2:
                self.message = 'Too much: it holds 4096 letters'
                return
            if k == 'cut' and self.ask(b - a, k, chain, goal, block):
                return
            self.clip, self.lines_cut = self.text[a:b], False
            if k == 'cut':
                self.erase(a, b)
            else:
                self.message, self.mark = 'Copied', None
        elif k == 'mark':
            self.mark = self.at
        elif k == 'mark all':
            self.mark, self.at = 0, len(self.text)
        elif k == 'esc':                                    # (out of the menu)
            self.mark = None
        elif k in ('back', 'left'):
            n = 0 if not self.at else 2 if self.text[max(0, self.at - 2):self.at] == b'\r\n' else 1
            if k == 'left':
                self.at -= n
            elif n:
                self.typed()
                for _ in range(n):
                    self.take_before()
                self.snap()
        elif k in ('del', 'right'):
            n = 0 if self.at == len(self.text) else 2 if self.text[self.at:self.at + 2] == b'\r\n' else 1
            if k == 'right':
                self.at += n
            elif n:
                self.typed()
                for _ in range(n):
                    self.take_after()
                self.snap()
        elif k in ('up', 'down', 'pgup', 'pgdn'):
            rows = self.rows()
            r, c = self.where(rows)
            self.goal = c if goal is None else goal
            r += {'up': -1, 'down': 1, 'pgup': -22, 'pgdn': 22}[k]
            if 0 <= r < len(rows) or k in ('pgup', 'pgdn'):
                self.at = self.place(rows, max(0, min(len(rows) - 1, r)), self.goal)
        elif k == 'home':
            self.at = self.start()
        elif k == 'end':
            e = self.end()
            self.at = e - 1 if e < len(self.text) and e > self.at and self.text[e - 1:e] == b'\r' else e
        elif k == 'top':
            self.at = 0
        elif k == 'bottom':
            self.at = len(self.text)
        elif k in ('cut', 'copy'):
            self.mark = None
            if k == 'copy' and chain and self.at == len(self.text):
                self.chain = True
                return
            self.at = self.start()
            e = min(self.end() + 1, len(self.text))
            line = self.text[self.at:e]
            if not line:
                self.chain = chain
                return
            if len(line) + (len(self.clip) if chain else 0) > BUFFER - 2:
                self.message = 'Too much: it holds 4096 letters'
                return
            if k == 'cut' and self.ask(len(line), k, chain, goal, block):
                return
            self.clip, self.lines_cut = (self.clip if chain else b'') + line, True
            if not line.endswith(b'\n'):
                self.clip += b'\r\n' if self.line_end() else b'\n'
            self.chain = True
            if k == 'copy':
                self.at = e
            else:
                self.fresh = True
                for _ in line:
                    self.take_after()
                self.end_step()
        elif k == 'paste':
            if not self.clip:
                self.message = 'Nothing cut or copied yet'
            elif not self.full(len(self.clip)) and not self.ask(len(self.clip), k, chain, goal, block):
                if self.lines_cut:
                    self.at = self.start()
                self.fresh = True
                self.put(self.clip)
                self.fresh = True
                self.snap()
        elif k == 'undo':
            self.moved = True
            if not self.steps:
                self.message = 'Nothing to undo'
                return
            while True:
                self.ahead.append(self.steps.pop())
                step = self.ahead[-1]
                self.passes(step)
                self.back_to(step['was'])
                if self.playing or not step['part']:
                    break
        elif k == 'redo':
            self.moved = True
            if not self.ahead:
                self.message = 'Nothing to do again'
                return
            while True:
                self.steps.append(self.ahead.pop())
                self.passes(self.steps[-1])
                self.back_to(self.steps[-1]['is'])
                if self.playing or not self.ahead or not self.ahead[-1]['part']:
                    break
        elif isinstance(k, tuple) and k[0] == 'find':
            self.needle = k[1]
            hay, n = self.text.upper(), k[1].upper()        # (bytes.upper changes a to z only)
            at = hay.find(n, self.at + 1)
            if at < 0 and not self.playing:
                at = hay.find(n)
                self.message = 'Found, from the top again' if 0 <= at < self.at else 'This is the only one'
            if at < 0:
                self.message = 'Not found'
                self.stop()
            else:
                self.at = at
        elif isinstance(k, tuple) and k[0] == 'replace':
            self.replace(*k[1:])
        elif k in ('indent', 'less'):
            self.big_command(lambda: self.each_line(b' ', 2, k == 'less'))
        elif k in ('capitals', 'small'):
            self.big_command(lambda: self.case(k == 'small'))
        elif isinstance(k, tuple) and k[0] in ('front', 'off'):
            self.big_command(lambda: self.each_line(k[1], 1, k[0] == 'off'))
        elif isinstance(k, tuple) and k[0] == 'go':
            self.go(k[1])
        elif k == 'keep':
            self.keeps = not self.keeps
            self.message = 'Enter keeps the indent' if self.keeps else 'Enter does not indent'
        elif k == 'other bracket':
            pair = self.pair(True)
            if pair is None:
                self.message = 'No bracket here'
            else:
                self.at = pair
        elif k != 'redraw':
            raise ValueError(k)

    def picks(self, k):
        """What a key does while a menu is open, and nothing is changed by asking: (which menu, which line, is it done)."""
        lines = MENUS[self.menu_at][1]
        if k == 'enter':
            return self.menu_at, self.line_at, True
        if k in ('up', 'down'):
            return self.menu_at, max(0, min(len(lines) - 1, self.line_at + (1 if k == 'down' else -1))), False
        if k in ('left', 'right'):
            return (self.menu_at + (1 if k == 'right' else -1)) % len(MENUS), 0, False
        if isinstance(k, int):
            c = bytes([k]).upper().decode('latin-1')        # (bytes.upper changes a to z only)
            titles = [name[0] for name, _ in MENUS]
            if self.menu == 'menu' and c in titles:
                return titles.index(c), 0, False
            for n, line in enumerate(lines):
                if line[0] == c:
                    return self.menu_at, n, True
        return None

    def in_menu(self, k):
        """A key while a menu is open. Gives the key that has to be worked off after it, or None."""
        if k in ('back', 'del', 9):
            return None
        if k == 'esc' or not isinstance(k, int) and k not in ('enter', 'up', 'down', 'left', 'right'):
            self.menu = None
            return k
        picked = self.picks(k)
        if picked:
            self.menu_at, self.line_at, do = picked
            if do:
                self.menu = None
                return MENUS[self.menu_at][1][self.line_at][2]
            self.menu = 'line'
        return None

    # ---- the screen, afresh
    def screen(self, first):
        """24 rows of 80 cells, the first one being the row that starts at the byte first, and the cursor's place."""
        rows = self.rows()
        starts = [r[0] for r in rows]
        top = max(i for i, s in enumerate(starts) if s == first) if first in starts else -1
        assert top >= 0, f'the first row is at {first}, and no row starts there'
        r, c = self.where(rows)
        assert top <= r < top + ROWS, f'the cursor is in row {r}, and rows {top} to {top + ROWS - 1} are shown'
        pair = self.pair()
        a, b = self.block() or (0, 0)
        out, pair_seen = [], False
        self.plain = {}                                     # how a letter would look if it were not marked
        for row in rows[top:top + ROWS]:
            cells = []
            for i, ch in row[1]:
                if a <= i < b:
                    self.plain[len(out), len(cells)] = ch
                    ch = '~' + ch[-1]
                if i == pair:
                    ch, pair_seen = '~' + ch, True
                cells.append(ch)
            cells += [' '] * (80 - len(cells))
            if row[2]:
                cells[79] = '~\\'
            out.append(cells)
        while len(out) < ROWS:
            out.append([' '] * 80)
        line = [' '] * 79
        def put(at, s):
            line[at:at + len(s)] = list(s)[:79 - at]
        put(1, ''.join('?' if 127 <= b < 160 else chr(b + 64) if b < 32 else chr(b) for b in self.name) or '(no name)')
        put(14, 'saved' if self.saved else 'not saved')
        put(25, f'Line {self.line_no() & 65535}')
        put(36, f'Col {self.at - self.start() + 1}')
        if self.message:
            put(46, self.message)
        elif b:
            put(46, f'{b - a} letters marked. Esc menu')
        elif pair is not None and not pair_seen:
            put(46, f'Its {chr(self.text[pair])} is in line {self.text.count(10, 0, pair) + 1}')
        else:
            put(46, 'Recording. Esc K R ends it' if self.recording else 'Esc menu')
        if self.asked:
            line = [' '] * 79
            put(1, self.asked)
        assert len(line) == 79, line
        out.append(['~' + ch for ch in line] + [' '])
        if self.menu:
            return self.menu_over(out, [row[2] for row in rows[top:top + ROWS]])
        return out, (r - top, c)

    def menu_over(self, out, more):
        """The menu lies over the text."""
        names = [name for name, _ in MENUS]
        out[0] = list((' ' + '   '.join(names)).ljust(80))
        at = sum(len(name) + 3 for name in names[:self.menu_at])
        for c in range(at, at + len(names[self.menu_at]) + 2):
            out[0][c] = '~' + out[0][c]
        for n, (letter, words, does) in enumerate(MENUS[self.menu_at][1]):
            row = out[n + 1]
            row = [self.plain.get((n + 1, i), ch) for i, ch in enumerate(row)]      # (what is marked is not dark beside the menu)
            box = list(f' {letter}  {words}'.ljust(25) + f'{KEY_SHOWN.get(does, ""):2} ')
            if n != self.line_at:
                box = ['~' + ch for ch in box]
            row[at:at + 28] = box
            out[n + 1] = row
        out[23] = ['~' + ch for ch in ' The letter of a menu, and then of a line. Or arrows, and Enter.  Esc: back'.ljust(79)] + [' ']
        return out, (self.line_at + 1, at + 1)


# ---------------------------------------------------------------- the two terminals
class Terminal:
    """What the editor sends, and no more: anything else is an error. pico: Robb's, Picoterm, which has 30 rows and goes to the next
    row as soon as the last column is written. Else the page's: 24 rows, and it waits there."""
    def __init__(self, pico):
        self.pico, self.high = pico, 30 if pico else 24
        self.cells = [['junk'] * 80 for _ in range(self.high)]
        self.r = self.c = 0
        self.dark = False
        self.held = b''

    def feed(self, data):
        data, self.held = self.held + data, b''
        i = 0
        while i < len(data):
            b = data[i]
            if b == 27:
                j = i + 2
                while j < len(data) and not 64 <= data[j] < 127:
                    j += 1
                if j >= len(data):
                    self.held = data[i:]
                    return
                assert data[i + 1] == 91, data[i:i + 10]
                self.code(data[i + 2:j].decode(), chr(data[j]))
                i = j + 1
                continue
            assert 32 <= b < 127 or b >= 160, f'${b:02X} was sent'
            if self.c == 80:                                # (the page's: it waited)
                self.c = 0
                self.down()
            self.cells[self.r][self.c] = ('~' if self.dark else '') + chr(b)
            self.c += 1
            if self.c == 80 and self.pico:
                self.c = 0
                self.down()
            i += 1

    def down(self):
        if self.r == self.high - 1:
            self.cells = self.cells[1:] + [[' '] * 80]
        else:
            self.r += 1

    def code(self, args, what):
        n = [int(x) if x else 0 for x in args.split(';')]
        if what == 'H':
            assert len(n) == 2 and 1 <= n[0] <= 24 and 1 <= n[1] <= 80, n
            self.r, self.c = n[0] - 1, n[1] - 1
        elif what == 'K':
            assert args == '' and not self.dark
            c = min(self.c, 79)
            self.cells[self.r][c:] = [' '] * (80 - c)
        elif what == 'J':
            assert args == '2' and not self.dark
            self.cells = [[' '] * 80 for _ in range(self.high)]
            if self.pico:
                self.r = self.c = 0
        elif what == 'L':
            assert args == '' and not self.dark
            self.cells = (self.cells[:self.r] + [[' '] * 80] + self.cells[self.r:])[:self.high]
        elif what == 'M':
            assert args == '' and not self.dark
            self.cells = self.cells[:self.r] + self.cells[self.r + 1:] + [[' '] * 80]
        elif what == 'm':
            assert args in ('0', '7'), args
            self.dark = args == '7'
        else:
            raise AssertionError(f'ESC [ {args} {what} was sent')

    def text(self):
        return '\n'.join(''.join(c[-1] for c in row).rstrip() for row in self.cells[:24])


# ---------------------------------------------------------------- the machine
SEQUENCES = {'up': [b'\x1b[A', b'\x1bOA'], 'down': [b'\x1b[B', b'\x1bOB'], 'right': [b'\x1b[C', b'\x1bOC'], 'left': [b'\x1b[D', b'\x1bOD'],
             'home': [b'\x1b[1~', b'\x1b[H', b'\x1b[7~', b'\x1bOH'], 'end': [b'\x1b[4~', b'\x1b[F', b'\x1b[8~', b'\x1bOF'],
             'pgup': [b'\x1b[5~'], 'pgdn': [b'\x1b[6~'], 'del': [b'\x1b[3~'], 'back': [b'\x08', b'\x7f'], 'enter': [b'\r', b'\r\n', b'\n'],
             'cut': [b'\x18'], 'copy': [b'\x03'], 'paste': [b'\x16'], 'undo': [b'\x1a'], 'redo': [b'\x19'], 'other bracket': [b'\x05'], 'top': [b'\x14'], 'bottom': [b'\x02'],
             'indent': [b'\x1bci'], 'less': [b'\x1bcl'], 'capitals': [b'\x1bcc'], 'small': [b'\x1bcs'], 'keep': [b'\x1bck'],
             'mark': [b'\x0b'], 'mark all': [b'\x1bea'], 'esc': [b'\x1b'],
             'record': [b'\x1bkr'], 'play': [b'\x10'], 'redraw': [b'\x0c'], 'nothing': [b'\x1b[2~', b'\x1b[15~', b'\x1b[1;5P', b'\0']}


def elements(k):
    """The keys that the ROM records for one of these."""
    if isinstance(k, tuple):
        out = [('ask', k[0])]
        for word in [b'%d' % k[1]] if k[0] == 'go' else k[1:3] if k[0] == 'replace' else k[1:2]:
            out += list(word) + ['enter']
        return out                                          # (and Replace's answers come when they are given)
    return [('unmark',) if k == 'esc' else k]


def send(k, rng=random):
    """The bytes a terminal sends for a key."""
    if isinstance(k, int):
        return bytes([k])
    if isinstance(k, tuple) and k[0] == 'replace':
        return b'\x12' + k[1] + b'\r' + k[2] + b'\r' + b''.join(send(a) for a in k[3])
    if isinstance(k, tuple) and k[0] == 'times':
        return b'\x1bkm%d\r' % k[1]
    if isinstance(k, tuple) and k[0] == 'go':
        return b'\x07%d\r' % k[1]
    if isinstance(k, tuple) and k[0] in ('front', 'off'):
        return b'\x1b' + (b'cp' if k[0] == 'front' else b'ct') + k[1] + b'\r'
    if isinstance(k, tuple):
        return b'\x06' + k[1] + b'\r'
    return rng.choice(SEQUENCES[k])


class Machine:
    lib = None

    def __init__(self, seed=1, files=None, there=True):
        if not Machine.lib:
            Machine.lib = library()
        self.lib, self.s = Machine.lib, harness.symbols('edit')
        assert self.s['TXTEND'] <= self.s['SDBUF'] and self.s['MENUEND'] <= self.s['REC'], 'what the ROM says is longer than its place in RAM'
        self.lib.eb_start(places.rom('edit.bin').encode(), harness.watched('edit')['MODEL_WATCH'].encode(), seed, self.s['IDLE'], self.s['IDLE2'], self.s['POLL'])
        self.ram = ctypes.cast(self.lib.eb_ram(), ctypes.POINTER(ctypes.c_uint8 * 65536)).contents
        self.minds(-1)
        self.card(files, there)
        self.terminals = [Terminal(True), Terminal(False)]
        self.lib.eb_reset()
        self.wait()

    def minds(self, n):
        self.lib.eb_minds(n)

    def card(self, files=None, there=True):
        """files: a dict of names and bytes, or a Card, or None for a card that is not formatted."""
        c = files
        if isinstance(files, dict):
            c = cards.Card()
            c.format()
            for name, data in files.items():
                c.write(name, data, 'TXT')              # (the folder that the editor starts in)
        self.put(c, there)

    def put(self, c, there=True):
        """This card goes in, or one with nothing on it."""
        with tempfile.NamedTemporaryFile(suffix='.img') as f:
            (c or cards.Card()).save(f.name)
            self.lib.eb_card(f.name.encode(), there)

    def files(self):
        c = cards.Card()
        one = (ctypes.c_uint8 * 512)()
        for folder, first in cards.FOLDERS.items():
            for n in range(16):
                if self.lib.eb_card_sector((first << 16) + n, one):
                    c.sectors[(first << 16) + n] = bytearray(one)
            for n, _, length in c.files(folder):
                for i in range((first << 16) + n * 256, (first << 16) + n * 256 + length // 512 + 1):
                    if self.lib.eb_card_sector(i, one):
                        c.sectors[i] = bytearray(one)
        return c

    def reset(self):
        self.lib.eb_reset()
        self.show()
        for t in self.terminals:
            t.held, t.dark = b'', False

    def type_other(self, data):
        """Keys for another ROM, which is in the machine for a while. What it says is not looked at."""
        self.lib.eb_send(data, len(data))
        self.lib.eb_steps(30_000_000)
        self.lib.eb_out_clear()

    def show(self):
        n = self.lib.eb_out_len()
        data = ctypes.string_at(self.lib.eb_out(), n) if n else b''
        self.lib.eb_out_clear()
        for t in self.terminals:
            t.feed(data)
        return data

    def wait(self, most=200_000_000):
        n = self.lib.eb_wait(most)
        self.sent = self.show()
        assert n >= 0, 'it never came to rest'
        assert not self.lib.eb_faults(), 'the model found a fault: see above'
        far = self.lib.eb_longest()                         # the UART holds 16 keys, and they come every 640 steps
        assert far < 16 * 640, f'for {far} steps nobody looked for keys, from ${self.lib.eb_longest_from():04X} to ${self.lib.eb_longest_at():04X}'
        return n

    def type(self, data, most=200_000_000):
        self.lib.eb_send(bytes(data), len(data))
        return self.wait(most)

    def word(self, name):
        a = 0xFE00 + self.s[name]
        return self.ram[a] | self.ram[a + 1] << 8

    def text(self):
        gs, ge = self.word('GSL'), self.word('GEL')
        r = bytes(self.ram)
        return r[self.s['BUF']:gs] + r[ge:self.s['END']]

    def at(self):
        return self.word('GSL') - self.s['BUF']

    def offset(self, address):
        """An address in the text, as how many bytes are before it."""
        gs, ge = self.word('GSL'), self.word('GEL')
        assert self.s['BUF'] <= address <= gs or ge <= address <= self.s['END'], f'${address:04X} is not in the text'
        return address - self.s['BUF'] - (ge - gs if address >= ge else 0)

    def name(self):
        return bytes(self.ram[0xFF00 + self.s['NAME'] + i] for i in range(13)).split(b'\0')[0]

    def compare(self, ref, what=''):
        """The text, the cursor, and both screens."""
        ref.drawn = True
        text = self.text()
        if text != ref.text:
            n = next((i for i, (a, b) in enumerate(zip(text, ref.text)) if a != b), min(len(text), len(ref.text)))
            raise AssertionError(f'{what}: the text is different from byte {n} on: {text[max(0, n - 20):n + 20]!r}, not {ref.text[max(0, n - 20):n + 20]!r}')
        assert self.at() == ref.at, f'{what}: the cursor is at {self.at()}, not {ref.at}'
        assert self.name() == ref.name, f'{what}: the name is {self.name()}'
        if ref.waits:                                       # (how much of the screen was drawn before it asked depends on how fast the keys came)
            for t in self.terminals:
                says = t.text().split('\n')[23]
                assert says == ' Too much to undo later. Do it? (Y or N)', f'{what}: it does not ask: {says!r}'
                assert (t.r, t.c) == (23, 78), f'{what}: the cursor is shown at {t.r}, {t.c} while it asks'
            return
        cells, cursor = ref.screen(self.offset(self.word('TOPL')))
        for t in self.terminals:
            for r in range(24):
                if t.cells[r] != cells[r]:
                    raise AssertionError(f'{what}: {"Picoterm" if t.pico else "the page"} shows in row {r}\n{t.cells[r]}\nand not\n{cells[r]}')
            assert (t.r, t.c) == cursor, f'{what}: the cursor is shown at {t.r}, {t.c}, not {cursor}'
        assert not self.lib.eb_lost(), f'{what}: {self.lib.eb_lost()} keys were lost'


def library():
    harness.build()
    so, source = os.path.join(ROOT, 'build', 'edit_bench.so'), os.path.join(harness.HERE, 'edit_bench.c')
    if not os.path.exists(so) or os.path.getmtime(so) < max(os.path.getmtime(f) for f in (source, os.path.join(harness.HERE, 'model.c'), harness.MODEL)):
        subprocess.run(['cc', '-O2', '-shared', '-fPIC', '-o', f'{so}.{os.getpid()}', source], check=True)
        os.replace(f'{so}.{os.getpid()}', so)               # (several of these tests may run at once)
    return typed_library(ctypes.CDLL(so))


def typed_library(lib):
    """Tell ctypes what the functions of tools/edit_bench.c take and give. (tools/sheet_bench.c has them too)"""
    lib.eb_start.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_int, ctypes.c_uint, ctypes.c_uint, ctypes.c_uint]
    lib.eb_send.argtypes = [ctypes.c_char_p, ctypes.c_size_t]
    lib.eb_wait.argtypes = [ctypes.c_ulonglong]
    lib.eb_until.argtypes = [ctypes.c_uint, ctypes.c_ulonglong]
    lib.eb_steps.argtypes = [ctypes.c_ulonglong]
    lib.eb_card.argtypes = [ctypes.c_char_p, ctypes.c_int]
    lib.eb_minds.argtypes = lib.eb_card_pull.argtypes = [ctypes.c_long]
    lib.eb_card_sector.argtypes = lib.eb_card_set.argtypes = [ctypes.c_long, ctypes.c_void_p]
    lib.eb_wait.restype = lib.eb_until.restype = ctypes.c_longlong
    lib.eb_now.restype = lib.eb_longest.restype = ctypes.c_ulonglong
    lib.eb_ram.restype = lib.eb_out.restype = ctypes.c_void_p
    for f in ('eb_out_len', 'eb_lost', 'eb_faults', 'eb_card_clocks', 'eb_card_writes'):
        getattr(lib, f).restype = ctypes.c_long
    return lib


def opened(text=None, name=b'A.TXT', seed=1):
    """A machine with a text on its screen, and the reference with the same."""
    if text is None:
        m = Machine(seed, {})
        m.type(b'\r')                                       # "(new text)"
        return m, Reference()
    m = Machine(seed, {name: text})
    m.type(b'\r')
    return m, Reference(text, name)


# ---------------------------------------------------------------- the parts
def some_text(rng, n, end=b'\r\n'):
    """A text with something of everything in it."""
    words = [b'LET', b'A', b'=', b'(B+C)', b'print', b'[1,2]', b'{', b'}', b'a longer word', b'\t', b'x' * 30, b'((', b'))', b'\xe9t\xe9', b'', b'  ', b'\x01', b'\x85']
    out = b''
    while len(out) < n:
        line = b' '.join(rng.choice(words) for _ in range(rng.choice([0, 1, 3, 5, 8, 12, 30, 60])))
        out += line + end
    out = out[:n]
    return out[:-1] if out.endswith(b'\r') else out


MOVES = ['up', 'down', 'left', 'right', 'home', 'end', 'pgup', 'pgdn', 'top', 'bottom']


def keys(args):
    rng = random.Random(args.seed)
    done, worst = 0, 0
    run = 0
    while done < args.keys:
        run += 1
        n = rng.choice([None, 0, 1, 100, 500, 2000, 3000])
        text = None if n is None else some_text(rng, n, rng.choice([b'\r\n', b'\r\n', b'\n']))
        m, ref = opened(text, seed=run)
        m.compare(ref, f'run {run}, before any key')
        style = rng.choice(['type', 'move', 'cut', 'all', 'all'])
        history, last, last_key = [], b'\r', None
        for burst in range(120):
            burst_keys = []
            for _ in range(1 if args.single else rng.choice([1, 1, 1, 2, 5, 20])):
                x = rng.random()
                if style == 'type' and x < .7 or style != 'type' and x < .3:
                    k = rng.choice(b'abcdefgh ABC     ()[]{}((()))xxyz.,;"\t\xe9\x80\xa0~')
                    if k == 91 and last_key == 'esc':       # (Esc and [ at full speed is the beginning of an arrow)
                        k = 97
                elif x > .93 and style != 'type':
                    k = rng.choice(['mark', 'mark', 'mark', 'esc'])
                elif style == 'move' and x < .9 or x < .6:
                    k = rng.choice(MOVES)
                elif style == 'cut' and x < .9 or x < .72:
                    k = rng.choice(['cut', 'cut', 'copy', 'paste', 'undo', 'undo', 'undo', 'redo', 'redo'])
                elif x < .95:
                    k = rng.choice(['enter', 'back', 'back', 'back', 'del', 'del', 'undo', 'undo', 'redo'])
                else:
                    k = rng.choice(['redraw', 'nothing', ('find', rng.choice([b'a', b'let', b'x', b'b+c', b'\xe9', b'zq', b'  '])),
                                    'other bracket', 'other bracket', 'other bracket', ('go', rng.choice([0, 1, 2, 7, 30, 40000])),
                                    ('front', rng.choice([b'; ', b'REM ', b' '])), ('off', rng.choice([b'; ', b'REM ', b' ', b'a'])),
                                    ('replace', rng.choice([b'a', b'x', b'X', b'le', b' ', b'(', b'e l']), rng.choice([b'', b'aa', b'x', b'some more']), [rng.choice([121, 121, 89, 110, 78, 97, 65, 'esc', 122, 'up']) for _ in range(rng.choice([1, 3, 10]))])])
                if len(ref.text) > 6000 and k == 'paste':
                    k = 'undo'
                if last_key == 'esc' and rng.random() < .7:  # mostly something for the menu follows
                    k = rng.choice(['up', 'down', 'left', 'right', 'enter', 'esc'] + [ord(c) for c in 'FESCesctTXCVKABDOILtxcvkabdoilq'])
                if rng.random() < .05:
                    k = rng.choice(['record', 'record', 'play', 'play', 'play', ('times', rng.choice([0, 1, 2, 3, 10]))])
                burst_keys.append(k)
                last_key = k
            data, late = b'', []
            for n, k in enumerate(burst_keys):
                if ref.menu and k not in ('esc', 'back', 'del') and (isinstance(k, tuple) or k in ASKS or k == 'record' or (picked := ref.picks(k)) and picked[2] and MENUS[picked[0]][1][picked[1]][2] in ASKS):
                    k = burst_keys[n] = 'right'
                if ref.waits:                               # (it has asked)
                    k = burst_keys[n] = rng.choice([121, 110, 89, 78, 'esc', 97, 'up'])
                if k in (91, 79) and data[-1:] == b'\x1b':  # (the same again: a Replace may have ended with Esc)
                    k = burst_keys[n] = 97
                if ref.recording and (len(ref.record) > 100 or isinstance(k, tuple) and k[0] == 'times'):      # (that would only end it, and ask nothing)
                    k = burst_keys[n] = 'play'
                ref.if_asked = [rng.choice([121, 110, 'esc'])]
                ref.key(k)                                  # (first here, to know if it asks something, and how often)
                if isinstance(k, tuple) and k[0] == 'replace':
                    k = burst_keys[n] = k[:3] + (ref.typed_answers,)
                d = send(k, rng)
                if d[:1] == b'\n' and last == b'\r':         # (a LF there would not be an Enter)
                    d = b'\r'
                late = [send(a) for a in ref.typed_answers] if ref.played else []
                if not isinstance(k, tuple) and not ref.played:
                    d += b''.join(send(a) for a in ref.typed_answers)
                last = d[-1:]
                data += d
                if ref.played or len(ref.text) > 8000 and ref.recording:       # what comes while it plays waits, but an Esc would end it. So nothing comes
                    del burst_keys[n + 1:]
                    break
            if len(data) > 200:
                m.minds(4)
            history = (history + burst_keys)[-60:]
            try:
                m.type(data)
                for answer in late:
                    m.type(answer)
                m.compare(ref, f'run {run}, burst {burst}')
            except AssertionError:
                print(f'--seed {args.seed}: run {run}, style {style}, the last keys: {history}')
                raise
            done += len(burst_keys)
    return f'{done:,} random keys, in {run} texts'


def edges(args):
    long = b'the quick brown fox jumps over (the) lazy dog and [so] on ' * 30
    texts = {
        'empty': b'', 'one letter': b'x', 'one LF': b'\n', 'one CR LF': b'\r\n', 'a CR and no LF': b'abc\r', 'only a CR': b'\r',
        'CR CR LF': b'a\r\r\nb\r\r\n', 'LF CR': b'a\n\rb\n\r', 'no line end at the end': b'one\r\ntwo', 'empty lines': b'\r\n' * 60,
        'LF alone': b'one\ntwo\n\nthree\n' * 20, 'both kinds': b'one\r\ntwo\nthree\r\nfour', 'tabs': b'\tone\t\ttwo\n1234567\t8\n12345678\t9\n\t\t\t\t\t\t\t\t\t\t\tx\n' * 4,
        'a tab at the edge': b'x' * 77 + b'\ty\n' + b'x' * 78 + b'\ty\n' + b'x' * 79 + b'\ty\n' + b'x' * 72 + b' \ty z\n',
        'bytes from $80 up': bytes(range(128, 256)) * 3 + b'\n' + bytes(range(128, 256)), 'control characters': bytes(range(32)) * 5 + b'\x7f',
        'all bytes': bytes(range(256)) * 8, 'spaces': b' ' * 500 + b'\n' + b' ' * 79 + b'\n' + b' ' * 80, 'a space first': b' ' + b'x' * 200,
        'brackets': b'((([[[{{{\r\n' * 30 + b'}}}]]])))\r\n' * 30, '300 deep': b'(' * 300 + b')' * 300}
    for n in (77, 78, 79, 80, 81, 157, 158, 159, 160, 237, 1000):
        texts[f'{n} letters'] = b'x' * n
        texts[f'{n} letters and an end'] = b'x' * n + b'\r\n' + b'y' * n + b'\r\nz'
        texts[f'{n} letters of words'] = long[:n] + b'\n' + long[:n]
    for what, text in texts.items():
        m, ref = opened(text)
        m.compare(ref, what)
        size = len(ref.rows())
        for go, back, n in (('down', 'up', size + 1), ('pgdn', 'pgup', size // 22 + 2), ('right', 'left', min(len(text), 170) + 1)):
            for k in [go] * n + [back] * n + [go] * 3 + ['bottom'] + [back] * (n // 2) + ['top']:
                ref.key(k)
                m.type(send(k))
                m.compare(ref, f'{what}, {k}')
        for k in [97, 'end', 98, 'bottom', 99, 'enter', 'up', 'end', 'left', 'enter', 'undo', 'undo', 'home', 'del', 'del', 'back', 'cut', 'cut', 'paste', 'paste', 'undo', 'bottom', 'copy', 'cut', 'paste']:
            ref.key(k)
            m.type(send(k))
            m.compare(ref, f'{what}, and then {k}')
    # a line that is typed until it is far too long for the screen, and taken away again
    m, ref = opened()
    for b in long[:400]:
        ref.key(b)
        m.type(bytes([b]))
        m.compare(ref, 'a long line, typed')
    for k in ['back'] * 402 + ['undo'] * 4:
        ref.key(k)
        m.type(send(k))
        m.compare(ref, 'a long line, rubbed out')
    # a full buffer
    full = (b'x' * 60 + b'\r\n') * 900
    for size in (ROOM - 1, ROOM, ROOM + 1):
        m, ref = opened(full[:size - 1] + b'!')
        m.compare(ref, f'{size} bytes')
        for k in [97, 'enter', 97, 'back', 98, 'enter', 'down', 'copy', 'paste', 'bottom', 97, 'del', 'back', 'back', 'enter', 98, 'top', 'cut', 'cut', 'paste', 'paste', 'undo', 'undo', ('find', b'!')]:
            ref.key(k)
            m.type(send(k))
            m.compare(ref, f'{size} bytes, {k}')
    # the most that can be cut: 4,094 bytes, and one more; and a change that is bigger than what is kept of it
    for n in (4092, 4093, 4094):
        m, ref = opened(b'a' * n + b'\r\nb\r\n' + b'c' * n + b'\n' + b'd' * n)
        for k in ['cut', 'undo', 'undo', 'undo', 'cut', 'cut', 'paste', 'down', 'cut', 'bottom', 'cut', 'copy', 'copy', 'copy', 'paste']:
            ref.key(k)
            m.type(send(k))
            m.compare(ref, f'a line of {n}, {k}')
    m, ref = opened()
    m.minds(4)
    text = long[:58] * 90
    for b in text:
        ref.key(b)
    m.type(text)
    m.compare(ref, '5,220 letters in one line')
    for k in ['undo', 'undo', 'undo', 'top', 'undo']:
        ref.key(k)
        m.type(send(k))
        m.compare(ref, f'5,220 letters in one line, {k}')
    return f'{len(texts)} texts, and the buffer full'


def do(m, ref, what, *keys_):
    """Press these keys on both, and compare after each. What it says afterwards is in ref.message."""
    for k in keys_:
        ref.key(k)
        m.type((b'\r' if k == 'enter' else send(k)) + (b'' if isinstance(k, tuple) and k[0] == 'replace' else b''.join(send(a) for a in ref.typed_answers)))
        m.compare(ref, f'{what}, {k}')


def marks(args):
    text = b'one two\r\n\tthree (four)\r\n\r\n' + b'a long line, ' * 14 + b'\r\n\x01\x85 five\r\nsix'
    ends = [i for i in range(0, len(text) + 1) if text[i - 1:i + 1] != b'\r\n' and (i < 40 or i % 7 == 0 or i > len(text) - 12)]
    n = 0
    for a in ends[::3]:                                     # from any letter to any letter, both ways, and what Backspace, Ctrl-X and Ctrl-C make of it
        for b in ends[a % 5::5]:
            m, ref = opened(text, seed=n)
            m.minds(4)
            for place, k in ((a, 'mark'), (b, ['back', 'del', 'cut', 'copy'][n % 4])):
                way = b''
                while ref.at != place:
                    way += send('right' if ref.at < place else 'left')
                    ref.key('right' if ref.at < place else 'left')
                m.type(way)
                m.compare(ref, f'from {a} to {b}')
                do(m, ref, f'from {a} to {b}', k)
            do(m, ref, f'from {a} to {b}, then', 'undo', 'paste', 'home', 'paste')
            n += 1
    for size in (4093, 4094, 4095, 5000, 50000):            # more than can be cut is refused, and stays marked. Delete takes it
        m, ref = opened((b'some words here\r\n' * 3000)[:size - 1] + b'.')
        do(m, ref, f'{size} bytes marked', 'mark', 'bottom', 'cut')
        if ref.waits:                                       # (yes, though it is too much to be taken back)
            do(m, ref, f'{size} bytes marked', 121)
        assert (ref.message is None) == (size <= 4094) and (ref.text == b'') == (size <= 4094)
        if ref.text:
            do(m, ref, f'{size} bytes marked', 'copy', 'left', 'right', 'del', 121)
            assert ref.text == b''
    m, ref = opened(b'x' * 200 + b'\n' + b'y' * 200)          # typing takes the mark away, and nothing else
    do(m, ref, 'typing', 'mark', 'down', 97, 'mark', 'left', 'enter', 'mark', 'bottom', 'undo', 'esc', 'mark', 'top', 'esc')
    return f'{n} blocks'


def menus(args):
    text = b'one (two) three\r\nfour five\r\n' * 20
    n = 0
    asks = {'open': (0, 'VMH11 EDITOR'), 'save': (23, 'A.TXT        saved'), 'save as': (23, 'Esc: back.  Save as: A.TXT'), 'new': (23, '(no name)')}
    for which, (name, lines) in enumerate(MENUS):
        for line, (letter, words, does) in enumerate(lines):
            for how in ('letters', 'arrows', 'all at once'):
                m, ref = opened(text)
                do(m, ref, 'before', 'down', 'cut', 'mark', 'down')
                keys_ = [ord(name[0]), ord(letter.lower())] if how != 'arrows' else ['right'] * which + ['down'] * line + ['enter']
                if does in ASKS:
                    m.type(b'\x1b' + b''.join(send(k) for k in keys_))
                    r, says = asks[does] if does in asks else (23, None)
                    if does == 'new':                       # (the text is not saved: it asks)
                        assert row(m, 23) == 'This text is not saved. Lose it? (Y or N)', row(m, 23)
                        m.type(b'n')
                        assert m.text() == ref.text
                        m.type(b'\x1bfny')
                    if does == 'open':
                        m.type(b'y')
                    assert says is None and '?' not in row(m, 23) or says and says in row(m, r), (does, m.terminals[0].text())
                elif how == 'all at once':
                    for k in ['esc'] + keys_:
                        ref.key(k)
                    m.type(b'\x1b' + b''.join(send(k) for k in keys_))
                    m.compare(ref, f'{name}, {words}, at once')
                else:
                    do(m, ref, f'{name}, {words}, by {how}', 'esc', *keys_)
                    do(m, ref, f'{name}, {words}, and once more', 'esc', 'enter')
                n += 1
    m, ref = opened(text)                                   # a key that stands beside a line works while the menu is open, and at both ends the light line stays
    do(m, ref, 'a key in the menu', 'esc', 'up', 'right', 'right', 'down', 'down', 'down', 'down', 'left', 'left', 'left', 'esc', 'esc', 'cut', 'esc', 'esc', 'esc', 'bottom', 'esc', 'back', 'del', 9, 'undo')
    return f'{n} ways'


def undo(args):
    rng = random.Random(args.seed)
    most = 0
    for run in range(40):
        m, ref = opened(some_text(rng, rng.choice([0, 300, 2500])), seed=run)
        m.minds(4)
        kinds = rng.choice([['type'], ['type', 'back', 'del'], ['cut', 'paste', 'back', 'enter'], ['type', 'back', 'del', 'enter', 'cut', 'paste', 'block', 'undo', 'redo']])
        data = b''
        for _ in range(rng.choice([5, 40, 150])):
            kind, k = rng.choice(kinds), []
            if kind == 'type':
                k = [rng.choice(b'abc xyz\t') for _ in range(rng.choice([1, 10, 62, 63, 64, 200, 700]))]
            elif kind == 'block':
                k = ['mark'] + [rng.choice(['left', 'up', 'right', 'down'])] * rng.randrange(9) + [rng.choice(['del', 'back', 'cut'])]
            else:
                k = [kind] * rng.choice([1, 1, 2, 5])
            if rng.random() < .5:
                k.append(rng.choice(['up', 'home', 'left', 'top', 'down', 'end']))
            for one in k:
                if len(ref.text) > 20000 and one == 'paste' or ref.waits:
                    one = 'undo'
                ref.key(one)
                data += send(one) if one != 'enter' else b'\r'
        m.type(data)
        m.compare(ref, f'run {run}, after the changes')
        for ways in (('undo', 'redo'), ('undo', 'redo')):
            for way in ways:
                n = 0
                while ref.message is None or n == 0:
                    ref.key(way)
                    m.type(send(way))
                    m.compare(ref, f'run {run}, {way} {n}')
                    n += 1
                most = max(most, n - 1)
    # a change that is too big: asked first, and nothing has been done by then. No: it is all as before, and what was done before can still be
    # taken back. Yes: it is done, and nothing can be
    line = b'z' * 3837 + b'\r\n'
    for size, asks in ((3839, False), (3840, True)):
        text = (b'x' * 60 + b'\r\n') * 100
        for how in (['cut'], ['del'], ['back']):
            for answer in (110, 'esc', 121):
                m, ref = opened(text)
                m.minds(4)
                do(m, ref, f'{size} bytes marked', 97, 'mark')
                way = b''                                
                while ref.at < size + 1:
                    k = 'down' if size + 1 - ref.at > 62 else 'right'
                    ref.key(k)
                    way += send(k)
                m.type(way)
                do(m, ref, f'{size} bytes, {how}', *how)
                assert bool(ref.waits) == asks
                if asks:
                    do(m, ref, f'{size} bytes, {how}, {answer}', 'up', 98, answer)
                do(m, ref, f'{size} bytes, {how}, {answer}, then', 'undo', 'undo', 'redo', 'redo', 'paste', 121, 'undo', 98, 'undo', 'undo')
    m, ref = opened(line[:-1] + b'z\r\nend')               # a line of 3,840, cut and put in again
    do(m, ref, 'a long line', 'cut', 'nothing', 110, 'cut', 121, 'undo', 'paste', 110, 'paste', 89, 'undo', 98, 'undo', 'redo')
    return f'40 texts there and back twice, up to {most} steps'


def replace(args):
    rng = random.Random(args.seed)
    n = 0
    texts = [b'', b'x', b'x = x + 1\r\nX = xx\r\n', b'aaa a aa\r\naaaa', b'let x = 1\r\n' * 60, b'\rx\n x\r\nxx x', b'one\r\n' * 40 + b'x' * 300 + b'\r\n' + b'x (x)']
    for run in range(140):
        text = rng.choice(texts)
        old, new = rng.choice([b'x', b'x', b'a', b'aa', b'xx', b'let x', b'X', b'x\xe9']), rng.choice([b'', b'x', b'aa', b'a', b'xx', b'yes', b'x x', b'a long word for it, ' * 2])
        m, ref = opened(text, seed=run)
        if run % 5:                                         # here only in what is marked, from one side or the other
            a, b = sorted(rng.sample(range(len(text) + 1), 2)) if text else (0, 0)
            for k in rng.choice([[a, b], [b, a]]):
                way = b''
                while ref.at != k and (run != 5 or ref.at < k):
                    k_ = 'right' if ref.at < k else 'left'
                    was = ref.at
                    ref.key(k_)
                    way += send(k_)
                    if abs(ref.at - was) == 2 and min(ref.at, was) < k < max(ref.at, was):
                        break
                m.minds(4)
                m.type(way)
                if ref.mark is None:
                    do(m, ref, 'the block', 'mark')
        m.compare(ref, f'run {run}, before')
        answers = [rng.choice([121, 121, 89, 110, 78, 122, 'up'] + [97, 65, 'esc'] * (run % 3 == 0)) for _ in range(12)]
        before = copy.deepcopy(ref)
        m.type(b'\x12' + old + b'\r' + new + b'\r')
        ref.key(('replace', old, new, answers))
        given = ref.typed_answers
        places = 0
        for i in range(len(given) + 1):                     # after each answer: is the place shown that is asked about?
            if i:
                m.type(send(given[i - 1]))
            if i == 0 or given[i - 1] not in (122, 'up'):
                places += 1
            now = copy.deepcopy(before)
            now.message = None
            now.replace(old, new, given[:i], places)
            m.compare(now if now.asked else ref, f'run {run}, {old} to {new}, after the answers {given[:i]}')
            n += 1
        assert not now.asked
        do(m, ref, f'run {run}, {old} to {new}', 'undo', 'redo', 98, 'undo', 'undo')
        assert ref.text == before.text, 'a Replace is one step'
    # back at one of its two questions: nothing happens
    m, ref = opened(b'x y x')
    for keys_ in (b'\x12\x1b', b'\x12\r', b'\x12x\r\x1b', b'\x12x\ry\x1b'):
        m.type(keys_)
        m.compare(ref, f'{keys_}')
    # more than the log holds: no, and it is all as before; yes, and it goes on to the end, but there is no way back
    text = b'let x = x + 1\r\n' * 1500
    for answer in (110, 'esc', 121):
        m, ref = opened(text)
        do(m, ref, 'in thousands of places', 33, ('replace', b'x', b'why', [97, answer]))
        assert (ref.text == b'!' + text.replace(b'x', b'why')) == (answer == 121) and (ref.text == b'!' + text) == (answer != 121)
        do(m, ref, 'in thousands of places, and then', 'undo', 'redo', 99, 'undo')
    m, ref = opened((b'x' * 60 + b'\r\n') * 780 + b'e' * 200)     # until the text is full
    do(m, ref, 'until it is full', ('replace', b'e', b'forty letters, forty letters, forty lett', [97]), 'undo', 'redo')
    assert ref.text.count(b'forty') > 20
    return f'140 times, with {n} screens'


def code(args):
    rng = random.Random(args.seed)
    text = b'for\r\n  one\r\n\r\n one blank\r\n\ttab [x (y) z]\r\n   \r\nREM remark\r\nREAD\r\nREREM \xe9\x80\r\nlast'
    ends = [i for i in range(len(text) + 1) if text[i - 1:i + 1] != b'\r\n']
    commands = ['indent', 'less', 'capitals', 'small', ('front', b'REM '), ('off', b'REM '), ('off', b'RE'), ('front', b'\x7e' * 38)]
    n = 0
    m, ref = opened(text)
    m.minds(4)

    def go_to(a):
        way = [k for k in ['left' if ref.at > a else 'right'] for _ in range(200)]
        data = b''
        for k in way:
            if ref.at == a:
                break
            ref.key(k)
            data += send(k)
        m.type(data)
        m.compare(ref, f'to {a}')
        assert ref.at == a

    def press(what, *keys_):
        for k in keys_:
            ref.key(k)
            m.type(b'\r' if k == 'enter' else send(k))         # (a LF after a CR would not be another one)
            m.compare(ref, f'{what}, {k}')
    for a in ends:                                          # from any letter to some others, both ways, and once without a mark
        for b in [a] + rng.sample(ends, 4):
            go_to(a)
            press(f'from {a}', 'mark')
            go_to(b)
            k = commands[n % len(commands)]
            press(f'from {a} to {b}', k, k)
            press(f'from {a} to {b}, {k} twice, then', 'undo', 'undo', 'redo', 'undo', 'esc', 'esc')
            assert ref.text == text
            n += 1
    # Enter copies the blanks, but not in the middle of something that is pasted, nor when it is switched off
    for at in ends:
        go_to(at)
        press(f'Enter at {at}', 'enter', 'enter', 'undo', 'undo')
        assert ref.text == text
    m2, ref2 = opened(b'    in\n')
    do(m2, ref2, 'Enter', 'end', 'enter', 98, 'enter', 'enter', 'undo')
    assert ref2.text == b'    in\n    b\n    \n'
    m, ref = opened(b'    in\n')
    press('the switch', 'end', 'enter', 'keep', 'enter', 'keep', 'enter')
    m, ref = opened(b'    in\n')
    m.type(b'\r\r    two\r    three\rx')                    # (at the line's full speed)
    assert m.text() == b'\n\n    two\n    three\nx    in\n', m.text()
    # brackets, near and far, with a mark and without
    far = b'(' + b'x [y] {z}\r\n' * 3000 + b')'
    m, ref = opened(far)
    do(m, ref, 'far away', *['other bracket'] * 3, 'mark', 'other bracket', 'copy', 'bottom', 'other bracket', 'down', 'other bracket')
    m.type(b'\x14\x05\x05!')                                # (keys that are waiting do not stop it)
    ref.command('top', False, None, None), ref.put(b'!')
    ref.message = None
    m.compare(ref, 'the other bracket, with more keys behind it')
    # to a line
    for name, folder in ((b'A.TXT', 'TXT'), (b'A.BAS', 'BAS')):
        numbers = b''.join(b'%d PRINT "%d"\r\n' % (i, i) for i in range(10, 1500, 10)) + b'REM\r\n' + b'30000 END'
        m, ref = Machine(3, None), None
        c = cards.Card()
        c.format()
        c.write(name, numbers, folder)
        m.card(c)
        m.reset()
        m.wait()
        while name.decode() not in row(m, 2):
            m.type(b'\t')
        m.type(b'\r')
        ref = Reference(numbers, name)
        ref.folder = folder
        for line in (1, 2, 10, 15, 100, 149, 150, 151, 152, 1490, 1491, 30000, 30001, 0, 700, 99999):
            do(m, ref, f'{folder}: to line {line}', ('go', line & 65535) if line < 65536 else ('go', line - 65536), 'right')
        do(m, ref, 'a mark, and to a line', 'mark', ('go', 40), 'cut')
    return f'{n} blocks'


def recorded(args):
    text = b'10 GOTO 100\r\n  20 goto 200 : x = 1\r\n30 PRINT "a"\r\n40 GOTO 40\r\nend\r\n'
    line = ['record', ('find', b'goto'), 'end', *b' : REM jump', 'enter', *b'next', 'down', 'home', 'record']
    m, ref = opened(text)                                   # Robb's own command: behind each GOTO a remark
    do(m, ref, 'a remark', 'play', ('times', 3), *line, 'play', 'play', 'undo', 'undo', 'undo', 'redo', 'redo', 'top', ('times', 0), ('times', 2), 'undo', 'redo', ('times', 200))
    assert ref.message == 'Not found' and ref.text.count(b'REM jump') == 5, ref.text
    do(m, ref, 'and then', 'undo', 97, 'undo', 'undo', 'undo', 'undo')
    # the ways to end it, and what Esc leaves in a record
    for stop in ('record', 'play', ('times', 3)):
        m, ref = opened(text)
        do(m, ref, 'before', 'record', 'mark', 'down', 'copy', 'esc', 'down', 'mark', 'right', 'esc', 'esc')
        if isinstance(stop, tuple):
            ref.key('record')
            m.type(b'\x1bkm')
            m.compare(ref, 'ended by many times')
        else:
            do(m, ref, f'ended by {stop}', stop)
        do(m, ref, f'ended by {stop}', 'play', 'paste', 'play', ('times', 4), 'undo')
    # questions: one that is recorded with its answers, and played where there are more places, or fewer
    for more in range(5):
        m, ref = opened((b'a b\r\n' * 3 + b'\r\n') * 2)
        do(m, ref, 'Replace recorded', 'record', 'mark', 'down', 'down', 'down', ('replace', b'a', b'cd', [110, 'up', 121, 121]), *b'na', 'record')
        do(m, ref, 'Replace', 'top')
        for k in ['down'] * more + ['play']:
            ref.key(k)
            m.type(send(k))
            for a in ref.typed_answers:
                m.type(send(a))
            m.compare(ref, f'Replace played {more} lines further down')
        do(m, ref, 'Replace', 'undo', 'redo', 'undo', 'undo', 'undo')
    # too much to be taken back. Each time one more, until it asks. It asks once only, however long it goes on
    for answers in ([121], [110], ['esc'], [120, 'up', 89]):
        m, ref = opened(b'x')
        ref.if_asked = list(answers)
        do(m, ref, 'much is typed', 98, 'record', *b'0123456789' * 9, 'enter', 'record')
        ref.key(('times', 100))
        m.type(send(('times', 100)))
        assert row(m, 23) == 'Too much to undo later. Do it? (Y or N)', row(m, 23)
        for a in answers:
            m.type(send(a))
        m.compare(ref, f'100 times, and then {answers}')
        assert len(ref.text) == (94 if answers[-1] in (110, 'esc') else 9294), len(ref.text)
        do(m, ref, '100 times, and then', 'undo', 'undo', 'redo', 'redo', 97, 'undo', 'play', 'undo')
    for answer in (121, 110):                               # and the same for a command that asks before it does anything
        m, ref = opened(b'y' * 3850)
        do(m, ref, 'a big cut', 97, 'record', 98, 'mark all', 'cut', 110, 'esc', 'esc', 99, 'record', 'top', 'play')
        assert ref.waits
        do(m, ref, f'a big cut, {answer}', answer, 'undo', 'undo', 'undo', 'redo')
    # 253 keys at the most. A command without a key takes two
    for n in (251, 252, 253, 254):
        for last in (97, 'down', 'mark all'):
            m, ref = opened(text)
            m.type(b'\x1bkr' + b'z' * (n - 1) + send(last))
            size = n - 1 + (2 if last == 'mark all' else 1)
            for k in ['record', *b'z' * (n - 1), last]:
                ref.key(k)
            if size >= 253:
                ref.recording, ref.message = False, 'Recorded. It holds no more' if n < 254 else None      # (one key more, and it is gone)
                if last == 'mark all' and n - 1 == 252:
                    ref.record = ref.record[:252]           # (its place is taken by one that does nothing)
                elif size > 253:
                    ref.record = ref.record[:253]
            assert m.ram[0xFE00 + m.s['RECN']] == min(255, 2 + size), (n, last)
            m.compare(ref, f'{n} keys, {last}')
    # Esc ends it at any moment, and what was done until then is one step. Another key waits, an arrow too, though it begins with an Esc
    rng = random.Random(args.seed)
    for run in range(60):
        m, ref = opened(b'.' * 50 + b'\r\n')
        do(m, ref, 'many times', 97, 'record', 98, 'right', 'record')
        data = send(('times', 200))
        m.lib.eb_send(data, len(data))
        m.lib.eb_steps(rng.randrange(20_000, 200_000))
        other = run % 3 == 0
        m.type(b'\x1b[H!' if other else b'\x1b')
        n = m.text().count(b'b') - 1
        assert (n == 200) if other else 0 <= n < 200, n
        ref.key(('times', n))
        if n == 0:
            ref.message = None
        for k in ('home', 33) if other else ():
            ref.key(k)
        m.compare(ref, f'many times, and {"another key" if other else "Esc"} after {n}')
        do(m, ref, f'{n} times, and then', 'undo', 'undo', 'undo', 'redo', 'redo')
    # a file command in it: save, and that keeps the text's name
    m, ref = opened(b'one')
    m.type(b'\x1bkra\x13b\x10')
    m.type(b'\x10')
    assert m.text() == b'ababone' and m.files().read(b'A.TXT') == b'abaone', (m.text(), m.files().read(b'A.TXT'))
    # at the end of what fits it stops
    m, ref = opened(b'x' * (ROOM - 6))
    do(m, ref, 'full', 'record', 97, 'record', ('times', 20), 'undo', 'redo', 'play')
    assert ref.message == 'The text is full'
    return f'once and many times, with Esc at {run + 1} moments'


def paste(args):
    program = b''.join(b'%d PRINT "line %d"; (A+B)*[C]\r' % (i, i) for i in range(1600))[:ROOM - 1700]
    letter = b''.join(b'This is a letter, with lines as people write them, of all lengths up to a few hundred characters.' [:7 + i * 37 % 91] * (1 + i % 4) + b'\r' for i in range(400))
    says = []
    for what, text, before in (('a program', program, b''), ('a letter', letter[:ROOM - 1000], b''), ('a program into the middle of 20,000 bytes', program[:29000], b'some text\r\n' * 1818)):
        for minds in (4, -1):                               # a terminal that stops when it is told to, and Picoterm, which does not
            m, ref = opened(before) if before else opened()
            m.minds(minds)
            where = 11 * 900 if before else 0
            if before:                                      # (to line 901)
                for _ in range(900):
                    ref.key('down')
                    m.type(send('down'))
            start = m.lib.eb_now()
            m.type(text, 2_000_000_000)
            took = m.lib.eb_now() - start
            t = text.replace(b'\r', b'\r\n')
            ref.text = ref.text[:where] + t + ref.text[where:]
            ref.at = where + len(t)
            ref.saved = False
            m.compare(ref, f'{what}, pasted')
        says.append(f'{len(text):,} characters in {took / CLOCK:.1f} s, where the line alone takes {len(text) * 640 / CLOCK:.1f}')
    # typing while the card works: all that comes while a file is saved goes into the text after it
    old = b'some text\r\n' * 2000
    for minds, n in ((-1, 250), (4, 3000)):
        m, ref = opened(old)
        m.minds(minds)
        typed = b'typed (at) full speed\r' * 200
        m.type(b'!')
        m.type(b'\x13' + typed[:n], 2_000_000_000)
        assert m.files().read(b'A.TXT') == b'!' + old, 'typing while a file is saved: it is not what was there when Ctrl-S was pressed'
        ref.text = b'!' + typed[:n].replace(b'\r', b'\r\n') + old
        ref.at = 1 + len(typed[:n].replace(b'\r', b'\r\n'))
        ref.saved = False
        m.compare(ref, 'typing while a file is saved')
        m, ref = opened(old)                                # and while one is opened
        m.minds(minds)
        m.type(b'\x0f')
        m.type(b'\r' + typed[:n], 2_000_000_000)
        ref.text = typed[:n].replace(b'\r', b'\r\n') + old
        ref.at = len(typed[:n].replace(b'\r', b'\r\n'))
        ref.saved = False
        m.compare(ref, 'typing while a file is opened')
    return '; '.join(says)


def row(m, r):
    """A row of the screen, as words. Both terminals must show the same."""
    a, b = (''.join(c[-1] for c in t.cells[r][:79]).rstrip() for t in m.terminals)
    assert a == b, f'row {r}: Picoterm shows {a!r}, and the page {b!r}'
    return a.strip()


def files(args):
    rng = random.Random(args.seed)
    sizes = [0, 1, 511, 512, 513, 1023, 1024, 1025, 5000, 25000, 50174, ROOM, ROOM + 1]
    for n in sizes:                                         # open it, save it, and it is the same; and nothing else on the card has changed
        text = some_text(rng, n) if n < 6000 else (some_text(rng, 5000) * 11)[:n]
        text = text[:-1] + b'x' if text.endswith(b'\r') else text
        m, ref = opened(text)
        m.compare(ref, f'{len(text)} bytes, opened')
        before = m.files()
        m.type(b'\x13', 2_000_000_000)
        assert m.files().files() != before.files() and m.files().read(b'A.TXT') == text and len(m.files().files()) == 1, f'{n} bytes: not saved'
        ref.message = 'Saved'
        m.compare(ref, f'{len(text)} bytes, saved')
        data = m.files().get(m.files().files()[0][0] * 256, 256)
        assert not any(data[len(text):(len(text) // 512 + 1) * 512]), 'what follows the last byte is not 0'
        if len(text) < ROOM:
            m.type(b'q\x13', 2_000_000_000)
            assert m.files().read(b'A.TXT') == b'q' + text
    # too big: it is refused, with its size, and the text that was there stays
    for n in (ROOM + 2, 65535, 65536, 70000, 131072):
        m = Machine(1, {b'SMALL': b'small', b'BIG.TXT': b'x' * n})
        m.type(b'\x1b[D\r')
        m.type(b'keep me')
        m.type(b'\x13KEEP\r')
        m.type(b'\x0f')
        m.type(b'\x1b[C\r')
        assert m.text() == b'keep me' and f'Too big (room: {ROOM + 1}): {n}' in row(m, 23), row(m, 23)
    # a new text gets a name when it is saved; small letters that are typed become capitals
    m, ref = opened()
    m.type(b'hello\x13')
    assert row(m, 23) == 'Esc: back.  Save as:', row(m, 23)
    m.type(b'new.b8s')
    assert row(m, 23) == 'Esc: back.  Save as: NEW.B8S', row(m, 23)
    m.type(b'\r')
    assert m.files().read(b'NEW.B8S') == b'hello' and row(m, 23).startswith('NEW.B8S      saved'), row(m, 23)
    m.type(b'!\x13')
    assert m.files().read(b'NEW.B8S') == b'hello!'
    m.type(b'\x01' + b'\x08' * 20 + b'a much too long name\r')      # save as: 12 letters at the most
    assert {f[1] for f in m.files().files()} == {b'NEW.B8S', b'A MUCH TOO L'}, m.files().files()
    m.type(b'2\x01new.b8s\r')                               # there is one of that name
    assert row(m, 23) == 'There is a file of that name. Write over it? (Y or N)', row(m, 23)
    m.type(b'n')
    assert m.files().read(b'NEW.B8S') == b'hello!' and m.name() == b'A MUCH TOO L' and b'2' in m.text()
    m.type(b'\x01new.b8s\ry')
    assert m.files().read(b'NEW.B8S') == b'hello!2' and len(m.files().files()) == 2 and m.name() == b'NEW.B8S'
    m.type(b'3\x01\x1b')                                    # Esc
    assert m.files().read(b'NEW.B8S') == b'hello!2' and m.text() == b'hello!23'
    m.type(b'\x01' + b'\x08' * 12 + b'\r')                  # no name at all
    assert len(m.files().files()) == 2
    # a name with small letters stays as it is
    m, ref = opened(b'abc', b'small.txt')
    m.type(b'\x01\r')
    m.type(b'1\x13')
    assert [(f[1], m.files().read(f[1])) for f in m.files().files()] == [(b'small.txt', b'1abc')]
    # unsaved: Ctrl-O asks first. N and Esc: nothing happens
    m, ref = opened(b'abc')
    m.type(b'1')
    for answer in (b'n', b'N', b'\x1b', b'xz\rn'):
        m.type(b'\x0f')
        assert row(m, 23) == 'This text is not saved. Lose it? (Y or N)'
        m.type(answer)
        assert m.text() == b'1abc'
    m.type(b'\x0f')
    m.type(b'y')
    assert m.text() == b'1abc' and row(m, 0).startswith('VMH11 EDITOR')
    m.type(b'\x1b')                                         # and out of the list too the text is as it was
    ref.key(ord('1'))
    m.compare(ref, 'back from the list')
    m.type(b'\x0fy\r')
    m.compare(Reference(b'abc', b'A.TXT'), 'opened again')
    # the list, with any number of files
    for n in (0, 1, 4, 5, 103, 104, 105, 106, 211, 255):
        names = [b'F%03d.TXT' % i for i in range(n)]
        m = Machine(1, {name: name for name in names})
        shown_names = ['(new text)'] + [name.decode() for name in names]
        at = 1 if n else 0
        for step in range(60):
            first = at // 105 * 105
            for t in m.terminals:
                want = [[' '] * 80 for _ in range(23)]
                want[0][:32] = list('VMH11 EDITOR    Texts and others')
                for i, name in enumerate(shown_names[first:first + 105]):
                    want[2 + i // 5][i % 5 * 16 + 2:i % 5 * 16 + 2 + len(name)] = list(name)
                r, c = 2 + (at - first) // 5, (at - first) % 5 * 16
                want[r][c] = '>'
                assert t.cells[:23] == want, f'the list of {n}, at {at}:\n{t.text()}'
                assert (t.r, t.c) == (r, c + 2)
            assert row(m, 23) == 'Arrows: choose  Enter: open  Tab: another folder  Esc: back to the text'
            k = rng.choice(['right', 'left', 'up', 'down', 'pgup', 'pgdn', 'home', 'end', 'right', 'down'])
            by = {'right': 1, 'left': -1, 'up': -5, 'down': 5, 'pgup': -105, 'pgdn': 105, 'home': -999, 'end': 999}[k]
            at = max(0, min(n, at + by))
            m.type(send(k))
        m.type(b'\r')
        m.compare(Reference(names[at - 1], names[at - 1]) if at else Reference(), f'the list of {n}: number {at}')
    # a card with holes in its directory
    c = cards.Card()
    c.format()
    for i in range(255):
        c.write(b'F%03d.TXT' % i, b'%d' % i)
    for i in range(255):
        if i % 7:
            c.delete(b'F%03d.TXT' % i)
    m = Machine(1, c)
    m.type(b'\x1b[C' * 9 + b'\r')
    assert (m.name(), m.text()) == (b'F063.TXT', b'63'), (m.name(), m.text())
    # a full card
    c = {b'F%03d.TXT' % i: b'%d' % i for i in range(255)}
    m = Machine(1, c)
    m.type(b'\r')
    m.type(b'x\x13')
    assert row(m, 23) == 'Folder full: write over the old file? Pulled out now, it is lost. (Y or N)', row(m, 23)
    m.type(b'n')
    assert {f[1]: m.files().read(f[1]) for f in m.files().files()} == c and 'not saved' in row(m, 23)
    m.type(b'\x13y')
    assert {f[1]: m.files().read(f[1]) for f in m.files().files()} == {**c, **{b'F000.TXT': b'x0'}}
    m.type(b'\x01other\r')
    assert row(m, 23).endswith('Folder full: 255 files. NOT saved'), row(m, 23)
    m.type(b'\x01f009.txt\ryy')                             # another file's name: it asks both things
    assert {f[1]: m.files().read(f[1]) for f in m.files().files()} == {**c, **{b'F000.TXT': b'x0', b'F009.TXT': b'x0'}}
    # no card, one that is not ours, an old one, one that will not write
    for what, card, there, says in (('no card', {}, False, 'No card'), ('a card that is not ours', None, True, 'The card is not formatted')):
        m = Machine(1, card, there)
        assert m.text() == b'' and row(m, 23).endswith(says), row(m, 23)
        m.type(b'typed')
        m.type(b'\x13a\r')
        assert m.text() == b'typed' and row(m, 23).endswith(says) and 'not saved' in row(m, 23), row(m, 23)
        m.put(cards_image({}))      # put one in, and all is well
        m.type(b'\x13a\r')
        assert m.files().read(b'A') == b'typed'
    m, ref = opened(b'abc')
    m.type(b'x')
    m.lib.eb_card_wfail(1)
    m.type(b'\x13')
    assert row(m, 23).endswith('Card error: NOT saved') and 'not saved' in row(m, 23) and m.text() == b'xabc'
    m.lib.eb_card_wfail(0)
    m.type(b'\x13')
    assert m.files().read(b'A.TXT') == b'xabc'
    # the file has gone from the card since the list was made
    m = Machine(1, {b'A': b'a'})
    m.card({b'B': b'b'})
    m.put(cards_image({}))
    m.type(b'\r')
    assert row(m, 23).endswith('That file is gone')
    # Ctrl-O in the list reads the card again
    m = Machine(1, {b'A': b'a'})
    m.put(cards_image({b'B': b'b'}))
    m.type(b'\x0f')
    m.type(b'\r')
    assert (m.name(), m.text()) == (b'B', b'b')
    # a card with CP/M and the rest on it: only our own part is written
    m, ref = opened(b'abc')
    for n in (65536, 70000, 100000):
        m.lib.eb_card_set(n, bytes([n & 255]) * 512)
    m.type(b'x\x13')
    one = (ctypes.c_uint8 * 512)()
    for n in (65536, 70000, 100000):
        m.lib.eb_card_sector(n, one)
        assert bytes(one) == bytes([n & 255]) * 512
    # a file is put in at the cursor, and what is marked is saved as a file
    body = b'one\r\ntwo (and more)\r\nthree'
    others_ = {b'E0': b'', b'E1': b'!', b'E511': b'e' * 511, b'E512': b'f\n' * 256, b'E513': b'g' * 513, b'E3839': b'some\r\n' * 639 + b'enden', b'E3840': b'x' * 3840, b'E20000': b'long line\r\n' * 1818, b'BIG.TXT': b'z' * 50170, b'HUGE.TXT': b'z' * 70000}

    def put_in(m, name, *more):
        m.type(b'\x1bfp')
        assert row(m, 0).startswith('VMH11 EDITOR'), row(m, 0)
        while '> ' + name.decode() not in m.terminals[0].text().replace('\n', ' ') + ' ':
            m.type(b'\x1b[C')
        m.type(b'\r')
        for k in more:
            m.type(k)
    for name, data in others_.items():
        for answer in (b'n', b'y'):
            m, ref = opened(body)
            c = cards_image({b'A.TXT': body, **others_})
            m.put(c)
            do(m, ref, 'before', 'right', 'right', 33, 'mark', 'right')
            fits = len(ref.text) + len(data) <= ROOM - 1
            asks = len(data) >= 3840 and fits
            put_in(m, name, *[answer] * asks)
            ref.menu_at, ref.line_at, ref.message = 0, 4, None
            if len(data) > 65535:
                ref.message = f'Too big (room: 50176): {len(data)}'
            elif not fits:
                ref.message = 'The text is full'
            elif not asks or answer == b'y':
                ref.fresh = True
                if asks:
                    ref.forget()
                    ref.set(ref.text[:ref.at] + data + ref.text[ref.at:], ref.at + len(data))
                else:
                    ref.put(data)
                ref.fresh = True
            m.compare(ref, f'{name}, {len(data)} bytes, put in')
            do(m, ref, f'{name} put in, and then', 'undo', 'redo', 98, 'undo', 'undo', 'undo', 'undo')
    m, ref = opened(body)                                   # out of the list again, and "new text" there: nothing happens
    do(m, ref, 'before', 98, 'mark', 'right')
    for keys_ in (b'\x1b', b'\x1b[H\r'):
        m.type(b'\x1bfp' + keys_)
        ref.menu_at, ref.line_at = 0, 4
        m.compare(ref, 'nothing put in')
    for a, b in ((0, 1), (3, len(body)), (0, len(body)), (len(body), 5), (7, 2)):
        m, ref = opened(body * 60)
        do(m, ref, 'the block', 120, 'top')
        for k in ['right'] * a + ['mark'] + (['right'] * (b - a) + ['bottom'] * (b == len(body)) if b > a else ['left'] * (a - b)):
            ref.key(k)
            m.type(send(k))
        first, last = ref.block()
        m.type(b'\x1bfbpart.b8s\r')
        ref.menu_at, ref.line_at, ref.message = 0, 5, 'The block is saved'
        m.compare(ref, 'the block saved')
        assert m.files().read(b'PART.B8S') == ref.text[first:last] and m.files().read(b'A.TXT') == body * 60
        m.type(b'\x1bfbpart.b8s\r')
        assert row(m, 23) == 'There is a file of that name. Write over it? (Y or N)', row(m, 23)
        m.type(b'y')
        m.compare(ref, 'the block saved again')
        assert m.files().read(b'PART.B8S') == ref.text[first:last] and len(m.files().files()) == 2
        do(m, ref, 'after the block', 'cut', 'undo')
        m.type(b'\x13')
        assert m.files().read(b'A.TXT') == ref.text
    m.type(b'\x1b\x1b\x1bfb')
    ref.key('esc'), ref.key('esc')
    ref.saved, ref.message = True, 'Nothing is marked'
    ref.menu_at, ref.line_at = 0, 5
    m.compare(ref, 'no block to save')
    # what was cut stays when another file is opened
    m = Machine(1, {b'A': b'from one\r\nfile\r\n', b'B': b'to the other\r\n'})
    m.type(b'\r\x18\x13\x0f')
    while '> B' not in m.terminals[0].text():
        m.type(b'\x1b[C')
    m.type(b'\r\x02\x16')
    assert m.text() == b'to the other\r\nfrom one\r\n', m.text()
    return f'{len(sizes)} sizes, lists of up to 255 files'


def cards_image(what):
    c = cards.Card()
    c.format()
    for name, data in what.items():
        c.write(name, data)
    return c


def pull(args):
    """At every sector of a save, and at many places within each: the old file is there or the new one, whole."""
    rng = random.Random(args.seed)
    n = 0
    for size, where in ((100, 0), (1300, 0), (5000, 20)):
        old = some_text(rng, size)
        rest = {b'OTHER%d' % i: b'other %d' % i for i in range(where + 2)}
        have = {**dict(list(rest.items())[:where]), b'A.TXT': old, **dict(list(rest.items())[where:])}
        def fresh():
            m = Machine(1, have)
            m.type(b'\x1b[H' + b'\x1b[C' * (where + 1) + b'\r')
            assert m.text() == old
            m.type(b'new ')
            return m
        m = fresh()
        start = m.lib.eb_card_clocks()
        m.type(b'\x13')
        clocks = m.lib.eb_card_clocks() - start
        places_ = sorted(set(range(1, clocks + 50, 2003)) | {rng.randrange(1, clocks) for _ in range(60)} | set(range(max(1, clocks - 14000), clocks, 499)))
        seen = set()
        for at in places_:
            m = fresh()
            m.lib.eb_card_pull(at)
            m.type(b'\x13', 400_000_000)
            c = m.files()
            said = row(m, 23)
            m.lib.eb_card_in()
            found = [c.get((cards.FOLDERS['TXT'] << 16) + n * 256, length // 512 + 1)[:length] for n, name, length in c.files('TXT') if name == b'A.TXT']
            assert found and all(f in (old, b'new ' + old) for f in found), f'pulled after {at} clocks: {len(found)} files, {[len(f) for f in found]}'
            assert {name: c.read(name) for name in rest} == rest, f'pulled after {at} clocks: another file has changed'
            saved = 'not saved' not in said
            assert not saved or b'new ' + old in found, f'pulled after {at} clocks: it says {said!r}, and it is not so'
            seen.add((len(found), b'new ' + old in found, saved))
            assert m.text() == b'new ' + old
            m.type(b'2\x13', 400_000_000)                   # the card is back: save again, and there is one, and whole
            c = m.files()
            assert [length for _, name, length in c.files() if name == b'A.TXT'] == [len(old) + 5] and c.read(b'A.TXT') == b'new 2' + old, f'pulled after {at} clocks, and saved again'
            assert {name: c.read(name) for name in rest} == rest
            n += 1
        assert {(1, False, False), (2, True, False), (1, True, True)} <= seen, seen
    # and while a file is opened, or the list is read: nothing hangs, and there is no half of a text
    old = some_text(rng, 3000)
    for at in list(range(1, 60000, 2111)):
        m = Machine(1, {b'A.TXT': old})
        m.lib.eb_card_pull(at)
        m.type(b'\r', 400_000_000)
        assert m.text() in (b'', old), f'pulled after {at} clocks of an open'
        assert m.text() == old and m.name() == b'A.TXT' or m.name() == b''
        m.type(b'still works')
        assert m.text().startswith(b'still works')
        n += 1
    return f'{n} times'


def reset(args):
    rng = random.Random(args.seed)
    # any moment: what comes back is the text as it was before or after one of the keys
    back = 0
    for run in range(args.keys // 100):
        big = rng.random() < .15
        text = (some_text(rng, 3000, b'\n') * 16)[:45000] if big else some_text(rng, rng.choice([10, 300, 2000]), b'\n')
        m, ref = opened(text, seed=run)
        ref.key(ord('!'))
        m.type(b'!')
        states, data = [ref.text], b''                      # (a change of many letters is done one by one, and taken back through the same texts)
        ref.seen = states
        for _ in range(rng.choice([1, 3, 10, 40])):
            k = rng.choice([97, 40, 'back', 'del', 'enter', 'undo', 'undo', 'redo', 'top', 'bottom', 'up', 'pgdn', 'pgup', 'left', 'cut', 'paste'] if not big else ['top', 'bottom', 98, 'top', 'bottom', 'pgdn'])
            if not big and rng.random() < .2:               # a long one, and perhaps taken back
                k = ('replace', rng.choice([b'a', b' ', b'e', b'let']), rng.choice([b'', b'aa', b'yes']), [97])
            elif not big and rng.random() < .2:             # or a command for code, in a block that is often all of it
                k = rng.choice(['mark all', 'mark', 'indent', 'indent', 'less', 'capitals', 'small', ('front', b'REM '), ('off', b'REM ')])
            if not big and rng.random() < .15:              # or recorded keys
                k = 'play' if ref.recording else rng.choice(['record', 'play', ('times', rng.choice([2, 5, 20]))])
            ref.if_asked = [121]
            ref.key(k)
            data += send(k[:3] + (ref.typed_answers,)) if isinstance(k, tuple) and k[0] == 'replace' else send(k) + b''.join(send(a) for a in ref.typed_answers) if k != 'enter' else b'\r'
            if ref.played:                                  # (an Esc would end it)
                break
        m.lib.eb_send(data, len(data))
        m.lib.eb_steps(int(rng.random() * (len(data) * 700 + (3_000_000 if big else 600_000 if ref.played or b'\x12' in data or b'\x1b' in data else 60000))))
        m.reset()
        m.wait()
        got = m.text()
        ok = got in states
        assert ok, f'run {run}: a text came back that never was, after {data!r}: {len(got)} bytes, and there were {sorted({len(t) for t in states})}, from {text[:60]!r}: {got[:60]!r}'
        assert 'From before the RESET: not saved!' in row(m, 23), row(m, 23)
        assert m.name() == b'A.TXT'
        r = Reference(got, b'A.TXT')
        r.at, r.saved, r.message = m.at(), False, 'From before the RESET: not saved!'
        m.compare(r, f'run {run}, after RESET')
        for k in ['enter', 97, 'down', 'cut', 'undo', 'undo', 'bottom', 'back', 'top']:     # and it goes on as ever
            r.key(k)
            m.type(send(k) if k != 'enter' else b'\r')
            m.compare(r, f'run {run}, after RESET, {k}')
        back += 1
    # and in the middle of a save: the text comes back, and on the card is the old file or the new one
    for _ in range(100):
        old = some_text(rng, 3000)
        m, ref = opened(old)
        m.type(b'x')
        m.lib.eb_send(b'\x13', 1)
        m.lib.eb_steps(rng.randrange(3_500_000))
        came = m.ram[0xFF00 + m.s['MODF']]
        m.reset()
        m.wait()
        found = {m.files().read(b'A.TXT')} | {data for data in [m.files().read(name) for _, name, _ in m.files().files()]}
        assert found <= {old, b'x' + old} and (m.text() == b'x' + old if came else found == {b'x' + old}), 'RESET in the middle of a save'
        if came:
            m.type(b'\x13')
            assert m.files().read(b'A.TXT') == b'x' + old and len(m.files().files()) == 1
    # a text that is saved is not offered, and neither is junk
    m, ref = opened(b'abc')
    m.type(b'x\x13')
    m.reset()
    m.wait()
    assert row(m, 0).startswith('VMH11 EDITOR')
    for seed in range(300):
        m = Machine(seed, {})
        assert row(m, 0).startswith('VMH11 EDITOR'), f'junk {seed} was taken for a text'
    # one byte that has changed, anywhere in the text or in what is kept of it: not offered
    wrong = 0
    for run in range(150):
        m, ref = opened(some_text(rng, 2000), seed=run)
        m.type(b'x\x02y')
        gs, buf = m.word('GSL'), m.s['BUF']
        which = m.ram[0xFF00 + m.s['WHICH']]
        spot = rng.choice([rng.randrange(buf, gs), 0xFF00 + rng.randrange(8), 0xFF00 + m.s['SLOT0'] + which + rng.randrange(8)])
        was = m.ram[spot]
        m.ram[spot] = was ^ rng.randrange(1, 256)
        m.reset()
        m.wait()
        assert row(m, 0).startswith('VMH11 EDITOR'), f'${spot:04X} was {was:02X} and is {m.ram[spot]:02X}, and nobody saw'
        wrong += 1
    # the toggles set to another ROM bank and back. If the text is offered it must be the same one, and FILES leaves it alone
    kept = []
    for other in ('files', 'b8script', 'basic', 'lisp', 'zork', 'z80', 'pascal', '6809', '6502', 'bench', 'test'):
        m, ref = opened((some_text(rng, 3000) * 16)[:45000] + b'.', seed=5)
        m.type(b'x')
        text = m.text()
        m.lib.eb_other(places.rom(other + '.bin').encode(), 30_000_000)
        m.type_other(b'L\r' if other == 'files' else b'10 PRINT 1\r')
        m.lib.eb_other(places.rom('edit.bin').encode(), 0)
        m.reset()
        m.wait()
        came = 'From before the RESET' in row(m, 23)
        assert not came or m.text() == text, f'{other}: another text came back'
        assert came or other != 'files', f'{other}: the text was lost'
        kept += [other] * came
    return f'{back} times at any moment, 300 kinds of junk, {wrong} texts with one byte wrong; the text is still there after {", ".join(kept)}'


ORDER = ['TXT'] + [f for f in cards.FOLDERS if f != 'TXT']       # as the list of the folders has them
CALLED = dict(zip(ORDER, ('Texts and others', 'B8Script', 'BASIC', 'Lisp', 'Forth', 'Prolog', 'Zork and others', 'CHIP-8 games', 'KIM-1 tapes', 'Apple 1', 'ZX81', 'Smalltalk', 'C for the RISC-V', 'Commodore PET', 'COSMAC ELF')))
LETTER = dict(zip(ORDER, (letter.encode() for letter in 't8blfpzckaxsrme')))


def folders(args):
    """The fifteen folders: Tab shows a list of them, a file is saved in its own, and a name that is typed can say another."""
    rng = random.Random(args.seed)
    c = cards.Card()
    c.format()
    for f in ORDER:
        c.write(b'IN_' + f.encode(), b'of ' + f.encode(), f)
        c.write(b'SAME', b'same of ' + f.encode(), f)
    c.write(b'CHIP8.TXT', b'games', 'CH8')
    m = Machine(1, None)
    m.put(c)
    m.type(b'\x0f')
    for turn in range(2):
        for f in ORDER:
            m.type(b'\t')
            n = ORDER.index(f)
            assert row(m, 0).split() == ['Folders'] and [row(m, 1 + i)[:28].split('  ')[1].strip() for i in range(len(CALLED))] == list(CALLED.values()), m.terminals[0].text()
            # by its letter, and the second time by the arrows from the one that was open, with Tab as one down
            m.type(LETTER[f] if not turn else b'\r' if not n else rng.choice([b'\t', b'\x1b[B']) + b'\r')
            assert row(m, 0) == f'VMH11 EDITOR    {CALLED[f]}', row(m, 0)
            assert f'IN_{f} ' in row(m, 2) and 'SAME' in row(m, 2) + row(m, 3), row(m, 2)
            m.type(b'\t' + rng.choice([b'\x1b', b'\x1b[C\x1b[D\x1b']))             # Esc: nothing has changed
            assert row(m, 0) == f'VMH11 EDITOR    {CALLED[f]}' and f'IN_{f} ' in row(m, 2), row(m, 0)
        m.type(b'\tt')
    want = {(f, name): m.files().read(name, f) for f in ORDER for _, name, _ in m.files().files(f)}
    def same():
        got = {(f, name): m.files().read(name, f) for f in ORDER for _, name, _ in m.files().files(f)}
        assert got == want, {k: (got.get(k), want.get(k)) for k in {*got, *want} if got.get(k) != want.get(k)}
    # the file of folder BAS, looked for by its name's neighbour: opened, changed, and saved while the list shows another
    m.type(b'\tb')
    m.type(b'\r')
    assert (m.name(), m.text()) == (b'IN_BAS', b'of BAS')
    m.type(b'x')
    m.type(b'\x0fy' + b'\tl' + b'\x1b')
    m.minds(4)
    m.type(b'\x13')
    want['BAS', b'IN_BAS'] = b'xof BAS'
    same()
    # saved under a name with an ending: into that folder. There it may meet one of the same name, and then it asks
    for name, folder in ((b'new.lsp', 'LSP'), (b'new.fs', 'FTH'), (b'new.4th', 'FTH'), (b'new.fb', 'FTH'), (b'new.sav', 'Z'), (b'new.z5', 'Z'), (b'new.a1', 'A1'), (b'new.p', 'P'), (b'new.st', 'ST'), (b'new.prg', 'PET'), (b'new.pet', 'PET'), (b'new.im', 'ST'), (b'new.c', 'C'), (b'new.h', 'C'), (b'new.rv', 'C'), (b'new.elf', 'ELF'), (b'new.st2', 'ELF'),
                         (b'new.b8s', 'B8S'), (b'new.pl', 'PL'), (b'new.ch8', 'CH8'), (b'new.ptp', 'PTP'), (b'new.bas', 'BAS')):
        m.type(b'\x01' + b'\x7f' * 12 + name + b'\r')
        want[folder, name.upper()] = b'xof BAS'
        same()
    # one with no ending, or an ending that no folder has, stays where the text is: in BAS now
    for name in (b'plain', b'new.xyz', b'new.txt', b'new.basic', b'new.b8'):
        m.type(b'\x01' + b'\x7f' * 12 + name + b'\r')
        want['BAS', name.upper()] = b'xof BAS'
        same()
    # a new text belongs to the folder that the list shows
    m.type(b'\x0f')
    m.type(b'\tc')
    assert 'CHIP-8 games' in row(m, 0), row(m, 0)
    m.type(b'\x1b[H\r')
    m.type(b'mine\x01chip8.txt\r')
    assert 'Write over it?' in row(m, 23), row(m, 23)
    m.type(b'y')
    want['CH8', b'CHIP8.TXT'] = b'mine'
    same()
    # and after a RESET the text still knows its folder
    m.type(b'!')
    m.reset()
    m.wait()
    m.type(b'\x13')
    want['CH8', b'CHIP8.TXT'] = b'mine!'
    same()
    return f'{len(ORDER)} folders, each saved in and read'


def others(args):
    """A file saved here loads in the other languages, and theirs opens here."""
    import harness_lisp
    import test_card
    done = []
    def edit(name, text, image=None):
        """The card after that text has been typed here and saved under that name."""
        m = Machine(1, None)
        image = image or cards_image({})
        m.put(image)
        m.reset()
        m.wait()
        m.type(b'\x1b[H\r')
        m.minds(4)
        m.type(text.replace(b'\r\n', b'\r'), 2_000_000_000)
        m.type(b'\x13' + name + b'\r', 2_000_000_000)
        return m.files()
    def see(name, image):
        """What this editor finds in a file."""
        m = Machine(1, None)
        m.put(image)
        m.reset()
        m.wait()
        m.type(b'\t' + LETTER[cards.folder_of(name)])
        for _ in range(20):
            m.type(b'\r')
            if m.name() == name:
                return m.text()
            m.type(b'\x0f' + b'\x1b[C' * (_ + 1))
        raise AssertionError(f'{name} is not in the list')
    # B8Script: Ctrl-O loads it, and Ctrl-W prints it
    text = b''.join(b'%d "line (%d)"$ [x]\r\n' % (i, i) for i in range(300))
    keys_, want = test_card.b8_load(b'T.B8S')
    run = test_card.Run('b8script', keys_, edit(b't.b8s', text))
    assert run.out == want(text), run.out[-200:]
    run = test_card.Run('b8script', test_card.b8_save(text, b'U'), cards_image({}))
    assert see(b'U.B8S', run.image) == text
    done.append('B8Script')
    # BASIC
    for rom in ('basic',):
        lines = b''.join(b'%d PRINT "LINE";%d*(2+3)\r\n' % (i * 10, i) for i in range(1, 200)) 
        test_card.BASIC = rom
        run = test_card.Run('basic', b'LOAD "T.BAS"\rLIST\r', edit(b't.bas', lines))
        assert test_card.basic_listing(run.out).replace(b' ', b'') == lines.replace(b' ', b''), run.out[-300:]
        run = test_card.Run('basic', b'LOAD "T.BAS"\rSAVE "U"\r', run.image)
        assert see(b'U.BAS', run.image).replace(b' ', b'') == lines.replace(b' ', b'')
        done.append(rom)
    # Lisp
    text = b'; a comment\r\n(define (square x)\r\n  (* x x))\r\n(define y (square 12))\r\n'
    in_ = os.path.join(test_card.TMP, 'l.img')
    edit(b't.lsp', text).save(in_)
    out_ = os.path.join(test_card.TMP, 'l2.img')
    said = harness_lisp.run(b'(load "T.LSP")\r(square y)\r(save "U.LSP")\r', card=in_, card_out=out_)
    assert b'20736' in said, said
    assert b'square' in see(b'U.LSP', cards.Card.load(out_))
    done.append('Lisp')
    return ', '.join(done)


def times(args):
    """How long things take, in thousandths of a second of the real machine."""
    says = []
    text = (b'The quick brown fox jumps over the lazy dog, (again) and again.\r\n' * 800)[:50000]
    for what, before, data in (('a letter at the end of a line', b'\x02\x1b[A\x1b[A\x1b[F', b'x'), ('a letter in the middle of a line', b'\x1b[F\x1b[D\x1b[D\x1b[D\x1b[D\x1b[D\x1b[D\x1b[D', b'x'),
                               ('an arrow', b'', b'\x1b[C'), ('Enter in the middle of the screen', b'\x1b[B' * 10, b'\r'), ('Down at the bottom of the screen', b'\x1b[B' * 22, b'\x1b[B'),
                               ('Page Down', b'', b'\x1b[6~'), ('from the top of 50,000 bytes to the end', b'', b'\x02'), ('and back', b'\x02', b'\x14'),
                               ('to find a word at the end of 50,000 bytes', b'\x06zebra', b'\r')):
        m, ref = opened(text + b'\r\nzebra')
        m.type(before)
        m.lib.eb_send(data, len(data))
        m.lib.eb_steps(640 * len(data))
        t0 = m.lib.eb_now()
        t1 = m.lib.eb_until(m.s['DRAW'], 100_000_000)       # the text has been changed,
        m.wait()                                            #   and all is on the screen
        says.append(f'    {what}: {1000 * t1 / CLOCK:.1f} ms, and {1000 * (m.lib.eb_now() - t0) / CLOCK:.0f} ms with the screen, {len(m.sent)} bytes sent')
    m, ref = opened(text)
    for what, data in (('to save 50,000 bytes', b'\x13'), ('to open them', b'\x0f\r')):
        says.append(f'    {what}: {m.type(data, 2_000_000_000) / CLOCK:.1f} s')
    return '\n' + '\n'.join(says)


PARTS = {'keys': keys, 'edges': edges, 'marks': marks, 'menus': menus, 'undo': undo, 'replace': replace, 'code': code, 'record': recorded, 'paste': paste, 'files': files, 'pull': pull, 'reset': reset, 'folders': folders, 'others': others, 'times': times}


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('part', nargs='*')
    p.add_argument('--keys', type=int, default=100000)
    p.add_argument('--seed', type=int, default=1)
    p.add_argument('--single', action='store_true', help='compare after every key')
    args = p.parse_args()
    for name in args.part or PARTS:
        print(f'{name}: {PARTS[name](args)}', flush=True)


if __name__ == '__main__':
    main()
