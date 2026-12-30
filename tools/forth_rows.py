#!/usr/bin/env python3
"""Turn the words of Forth's ROM that are written in Forth into rows of bytes.

    python3 tools/forth_rows.py         banks/languages/forth/kernel.fs and the names in forth.asm -> words.asm

The ROM has no compiler before it has its words, so this is one, for the PC. It does what the ROM's own does later: a basic word
is its one byte, any other is CALL and an address, a number is a byte or two after LIT, and IF is a jump (docs/forth.md has the
list). forth.asm says what the basic words are, in the lines that start ";: ". Which byte each one is depends on where the
assembler puts its code, so words.asm has their labels, and the assembler fills the bytes in.

What kernel.fs may use beside : and ; and the words before and after it:

    number CONSTANT NAME        a number with a name
    VARIABLE NAME               two bytes of RAM in the page KVARS, 0 at power-on
    NAME IMMEDIATE  NAME COMPILE-ONLY   (they stand after the ; as always)
    SYNONYM NEW OLD             another name for a basic word
    TOKENS" DUP SWAP"           a text of those basic words' bytes, as S" is one of characters
    BYTES" 7 8 27"              a text of those bytes
    KINDS{ _LIT8 _K1 |_BRANCH _K2 ELSE }    for SEE: a basic word's byte, which row shows what is behind it, and a name
    ERRORS" 3 Full|4 Empty"     a text of rows: how long, the number, and the words
    ( and \\ for comments, S" ." ABORT" ['] [CHAR] POSTPONE RECURSE and all the usual jumps

A name that starts with _ is the ROM's own: it takes no room in the dictionary, and nobody can type it. A word may use one that
comes later: all names are read first.

words.asm has the words as the ROM wants them at power-on (UNP1 in forth.asm): the name's length and flags, the name, and then
the basic word's byte, or the length of the row and the row.
"""
import os
import re
import sys

import places

FOLDER = places.folder('forth')
IMMEDIATE, COMPILE_ONLY, ALIAS = 0x80, 0x40, 0x20


def equates(source):
    """The names that forth.asm gives to numbers."""
    out = {}
    for name, value in re.findall(r'^(\w+)\s*=\s*([$\w]+)', source, re.M):
        try:
            out[name] = int(value.replace('$', '0x'), 0)
        except ValueError:
            pass
    return out


def basic_words(source):
    """[(name, label, compile only, what comes after its byte)], in the order of forth.asm."""
    out, lines = [], source.split('\n')
    for i, line in enumerate(lines):
        m = re.match(r';: (\S+) \((.*?)\)\s*(\S*)\s*$', line)
        if m:
            label = next(re.match(r'(P_\w+):', small)[1] for small in lines[i:] if small.startswith('P_'))
            out.append((m[1], label, m[3] == 'C', m[3] if m[3] != 'C' else '', m[2].strip()))
    return out


class Word:
    def __init__(self, name, flags=0):
        self.name, self.flags, self.row = name, flags, []


class Compiler:
    def __init__(self, asm, text):
        self.names = equates(asm)
        self.basic = {name: label for name, label, *_ in basic_words(asm)}
        self.words = [Word(name, ALIAS | (COMPILE_ONLY if only else 0)) for name, _, only, _, _ in basic_words(asm)]
        for w in self.words:
            w.row = [f'@{self.basic[w.name]}']
        self.rows, self.numbers = {}, {}
        self.at = self.names['KVARS'] + 18              # the search order comes first
        self.immediate = set()
        self.called = set()
        self.text, self.i = text, 0
        self.lines = [m.start() for m in re.finditer('\n', text)]
        self.compile()

    def fail(self, why):
        raise SystemExit(f'kernel.fs, line {sum(1 for x in self.lines if x < self.i)}: {why}')

    def word(self):
        m = re.compile(r'\s*(\S+)').match(self.text, self.i)
        if not m:
            return None
        self.i = m.end()
        return m[1]

    def upto(self, end):
        """The text after one blank, up to a character."""
        j = self.text.index(end, self.i)
        out = self.text[self.i + 1:j]
        self.i = j + 1
        return out

    def token(self, name):
        return f'@{self.basic[name]}'

    def compile(self):
        stack = []
        while True:
            w = self.word()
            if w is None:
                return
            if w == '\\':
                self.i = self.text.find('\n', self.i)
            elif w == '(':
                self.upto(')')
            elif w == ':':
                self.colon(self.word())
            elif w == 'CONSTANT':
                name = self.word()
                self.numbers[name] = stack.pop()
                if not name.startswith('_'):
                    n = self.numbers[name]
                    self.add(Word(name), [self.token('_DOCON'), n & 255, n >> 8 & 255])
            elif w == '_+':                             # (a cell of forth.asm's, in page $FE)
                stack.append(stack.pop() + stack.pop())
            elif w == 'VARIABLE':
                name = self.word()
                self.numbers[name] = self.at
                if not name.startswith('_'):
                    self.add(Word(name), [self.token('_DOCON'), self.at & 255, self.at >> 8])
                self.at += 2
            elif w == 'IMMEDIATE':
                self.words[-1].flags |= IMMEDIATE
                self.immediate.add(self.words[-1].name)
            elif w == 'COMPILE-ONLY':
                self.words[-1].flags |= COMPILE_ONLY
            elif w == 'SYNONYM':
                new, old = self.word(), self.word()
                self.basic[new] = self.basic[old]
                self.words.append(Word(new, next(x.flags for x in self.words if x.name == old)))
                self.words[-1].row = [self.token(old)]
            else:
                n = self.number(w)
                if n is None:
                    self.fail(f'{w}?')
                stack.append(n)

    def add(self, word, row):
        if word.name in self.rows or word.name in self.basic:
            self.fail(f'{word.name} is there twice')
        word.row = row
        self.words.append(word)
        self.rows[word.name] = word

    def number(self, w):
        if w in self.numbers:
            return self.numbers[w]
        if re.fullmatch(r"'.'", w):
            return ord(w[1])
        m = re.fullmatch(r'(-?)(\$?)([0-9A-Fa-f]+)', w)
        if m and (m[2] or m[3].isdigit()):
            return int(m[1] + m[3], 16 if m[2] else 10) & 0xFFFF
        if w.startswith('=') and w[1:] in self.names:      # =DICT: a name of forth.asm's
            return self.names[w[1:]]
        return None

    def literal(self, n):
        small = {0: '0', 1: '1', 2: '2', 32: 'BL', 0xFFFF: 'TRUE'}
        if n in small:
            return [self.token(small[n])]
        if n >> 8 == 0xFE:
            return [self.token('_CELL'), n & 255]
        if n >> 8 == self.names['KVARS'] >> 8:
            return [self.token('_VAR'), n & 255]
        return [self.token('_LIT8'), n] if n < 256 else [self.token('_LIT'), n & 255, n >> 8]

    def colon(self, name):
        row, self.control, self.leaves = [], [], []
        put = row.extend

        def ahead(kind):
            """A jump ahead. IF and ELSE have one byte for how far here (THEN in kernel.fs says why they have two in RAM)."""
            put([self.token(kind), None] + ([] if kind in ('_BRANCH', '_0SKIP') else [None]))
            return len(row)

        def land(end):
            """A jump ahead comes down here."""
            if row[end - 2] in (self.token('_BRANCH'), self.token('_0SKIP')):
                row[end - 1] = len(row) - (end - 2)
            else:
                row[end - 2], row[end - 1] = ('here', len(row), 0), ('here', len(row), 1)

        def back(to, near, far):
            by = to - len(row)
            put([self.token(near), by + 256] if near and -256 <= by < 0 else [self.token(far), ('here', to, 0), ('here', to, 1)])

        def text(s):
            put([self.token('_SLIT'), len(s)] + [ord(c) for c in s])

        def call(n):
            put([self.token('_ROW'), ('number', n, 0)])
            self.called.add(n)

        def one(n):
            if n in self.basic:
                put([self.token(n)])
            else:
                call(n)
        while True:
            w = self.word()
            c = self.control
            if w is None:
                self.fail(f'{name} has no end')
            if w == ';':
                put([self.token('EXIT')])
                break
            if w == '\\':
                self.i = self.text.find('\n', self.i)
            elif w == '(':
                self.upto(')')
            elif w in ('S"', '."', 'ABORT"'):
                text(self.upto('"'))
                if w != 'S"':
                    one('TYPE' if w == '."' else '_ABORT"')
            elif w == 'TOKENS"':
                names = self.upto('"').split()
                put([self.token('_SLIT'), len(names)] + [self.token(n) for n in names])
            elif w == 'BYTES"':
                out = [int(n) for n in self.upto('"').split()]
                put([self.token('_SLIT'), len(out)] + out)
            elif w == 'KINDS{':
                out = []
                for one_ in self.upto('}').split('|'):
                    of, how, *shown = one_.split()
                    shown = [ord(ch) for ch in (shown[0] if shown else '')]
                    if shown and shown[-1] != ord('"'):
                        shown.append(32)
                    self.called.add(how)
                    out += [1 + len(shown), self.token(of), ('number', how, 0)] + shown
                put([self.token('_SLIT'), len(out)] + out)
            elif w == 'ERRORS"':
                out = []
                for one_ in self.upto('"').split('|'):
                    n, _, words = one_.partition(' ')
                    out += [len(words), int(n)] + [ord(ch) for ch in words]
                put([self.token('_SLIT'), len(out)] + out)
            elif w == "[']":
                n = self.word()
                put([self.token('_LIT8'), self.token(n)] if n in self.basic else [self.token('_LIT'), ('row', n, 0), ('row', n, 1)])
            elif w == '[CHAR]':
                put(self.literal(ord(self.word()[0])))
            elif w == 'POSTPONE':
                n = self.word()
                if n in self.immediate:
                    call(n)
                else:
                    put([self.token('_LIT8'), self.token(n)] if n in self.basic else [self.token('_LIT'), ('row', n, 0), ('row', n, 1)])
                    one('COMPILE,')
            elif w == 'DOES>':
                call('_DOES>')
            elif w == 'RECURSE':
                call(name)
            elif w == 'IF':
                c.append(ahead('_0SKIP'))
            elif w == 'ELSE':
                there = ahead('_BRANCH')
                land(c.pop())
                c.append(there)
            elif w == 'THEN':
                land(c.pop())
            elif w == 'BEGIN':
                c.append(len(row))
            elif w == 'WHILE':
                there = ahead('_0SKIP')
                c.insert(len(c) - 1, there)
            elif w == 'REPEAT':
                back(c.pop(), '_BACK', '_JUMP')
                land(c.pop())
            elif w == 'AGAIN':
                back(c.pop(), '_BACK', '_JUMP')
            elif w == 'UNTIL':
                back(c.pop(), '_0BACK', '_0JUMP')
            elif w in ('DO', '?DO'):
                c.append(self.leaves)
                self.leaves = []
                if w == 'DO':
                    put([self.token('_DO')])
                else:
                    self.leaves.append(ahead('_?DO'))
                c.append(len(row))
            elif w == 'LEAVE':
                put([self.token('UNLOOP')])
                self.leaves.append(ahead('_JUMP'))
            elif w in ('LOOP', '+LOOP'):
                back(c.pop(), *(('_LOOP', '_LOOPJ') if w == 'LOOP' else (None, '_+LOOP')))
                for hole in self.leaves:
                    land(hole)
                self.leaves = c.pop()
            elif w == 'CASE':
                c.append(None)
            elif w == 'OF':
                c.append(ahead('_OF'))
            elif w == 'ENDOF':
                there = ahead('_BRANCH')
                land(c.pop())
                c.append(there)
            elif w == 'ENDCASE':
                put([self.token('DROP')])
                while (hole := c.pop()) is not None:
                    land(hole)
            elif self.number(w) is not None and w not in self.basic and w not in self.rows:
                put(self.literal(self.number(w)))
            elif w in self.numbers:
                put(self.literal(self.numbers[w]))
            else:
                one(w)
        if self.control:
            self.fail(f'{name}: a jump is open')
        if len(row) > 255:
            self.fail(f'{name} is {len(row)} bytes long, and 255 is the most')
        self.add(Word(name), row)

    def place(self):
        """Where each row will be in RAM. A word is its length and flags, its list, a link, its name, and its row."""
        at, self.where = self.names['DICT'], {}
        self.words.sort(key=lambda w: not w.flags & ALIAS and w.name not in self.called)     # the rows that others call come first
        self.numbered = [w.name for w in self.words if not w.flags & ALIAS]
        if len(self.called) > 255:
            raise SystemExit('kernel.fs: more than 255 words are called by others')
        for w in self.words:
            named = not w.name.startswith('_')
            at += 4 + len(w.name) if named else 0
            if w.flags & ALIAS:
                at += 2 if named else 0
            else:
                self.where[w.name] = at
                at += len(w.row)
        return at

    def write(self):
        end = self.place()

        def byte(b, start):
            if isinstance(b, tuple):
                what, to, half = b
                if what == 'number' and to in self.numbered:
                    return str(self.numbered.index(to))
                if what != 'here' and to not in self.where:
                    raise SystemExit(f'kernel.fs: there is no word {to}')
                address = self.where[to] if what == 'row' else start + to
                return str(address >> 8 if half else address & 255)
            return str(b)

        def letter(ch):
            return f"'{ch}'" if ch.isalnum() else str(ord(ch))
        out = ['; Made by tools/forth_rows.py from kernel.fs and forth.asm. Change those, not this.']
        out += [f'X_{name} = ${at:04X}' for name, at in self.where.items() if re.fullmatch(r'\w+', name)]
        for w in self.words:
            named = not w.name.startswith('_')
            if not named and w.flags & ALIAS:
                continue
            bytes_ = [str(len(w.name) | w.flags)] + [letter(ch) for ch in w.name] if named else ['0']
            if not w.flags & ALIAS:
                bytes_.append(str(len(w.row)))
            bytes_ += [byte(b, self.where.get(w.name)) for b in w.row]
            out.append(f'; {w.name}' + ('' if w.flags & ALIAS else f' at ${self.where[w.name]:04X}'))
            out += ['        BYTES ' + ','.join(bytes_[i:i + 20]) for i in range(0, len(bytes_), 20)]
        out += ['        BYTES 0,0', f'; The dictionary goes on at ${end:04X}', '']
        if self.at > self.names['KVARS'] + 256:
            raise SystemExit('too many variables')
        open(os.path.join(FOLDER, 'words.asm'), 'w').write('\n'.join(out))
        return end


def main():
    asm = open(os.path.join(FOLDER, 'forth.asm')).read()
    c = Compiler(asm, open(os.path.join(FOLDER, 'kernel.fs')).read())
    end = c.write()
    named = [w for w in c.words if not w.name.startswith('_')]
    names = sum(len(w.name) + 1 for w in named)
    rows = sum(len(w.row) + (0 if w.flags & ALIAS else 1) for w in c.words)
    print(f'{len(named)} words. Names {names} bytes, rows {rows} bytes. The dictionary goes on at ${end:04X}')


if __name__ == '__main__':
    main()
