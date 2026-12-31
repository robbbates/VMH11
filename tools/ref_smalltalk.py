#!/usr/bin/env python3
"""VMH11's Smalltalk in Python: the second opinion that tools/test_smalltalk.py holds the ROM against, and what makes the library's
image for the card (tools/build_smalltalk.py).

    python3 tools/ref_smalltalk.py                 the sizes of the library
    python3 tools/ref_smalltalk.py "3 + 4" ...     type lines at it, one after the other

It came from experiments/smalltalk/st.py, the study's trial. It keeps all of RAM in one array of 65,536 bytes, each thing at the
address where the ROM puts it, so the two can be compared to the byte. It is written another way than the ROM on purpose: it makes trees out
of the text first and codes out of the trees, where the ROM makes codes while it reads. So a mistake in one is not in the other.

WHAT A THING IS
  a value      16 bits. Odd: a whole number, twice itself and 1. Even: the address of an object. 0 is nil.
  an object    its class's number (a byte), its size (a byte, twice the count), and its fields or its characters. A size byte of
               $FE: too many for a byte, and the count is in the next two.
  a character  an address too, in the page CHARS, where every even byte is Char's number.
  a class      a number from 1 to 255. It is its place among the globals, and in the pages SUPER and KIND.
  a name       (a Symbol) lies in memory as: the next one of its chain (2 bytes), its number (2), and then it is an object like a
               String. The number is that of a message, or of a global if the name begins with a capital. 0: neither yet.
  a piece that stays   every name and method that is made at the prompt has two more bytes before it: 0, and its size and 1. So memory can
               be gone through from BASE on, from one piece to the next. (Those of the library lie below BASE, and need none.)
  a method     its class's number, the next method of the same MESSAGE (2: so a message knows who understands it), where its text is
               on the card (3), and its codes. The first byte of the codes is how many temporaries it has.

THE COLLECTOR
  Bit 0 of an object's size says that it is in use. collect() puts it there for all that can be reached from the stack, the globals and V, and room()
  takes it off again while it goes through memory for free pieces. Nothing is moved. A name and a method always stay.

THE STACK
  has 256 words in the ROM, used round and round. When DEEP of them are in use the older ones go to memory, as an object that looks like a Block,
  and come back when they are needed: see spill().

THE CODES
  V, two registers, is the value just worked out. The rest is on a stack. LD puts something into V and forgets what was there. PU pushes V
  first. A jump that is taken because of a test leaves nil in V, and that is why `x ifTrue: [3]` needs no code to say that it is nil otherwise."""
import collections
import os
import sys
import zlib

import card as cardfile
import copy
import places

# ---- RAM. Pages that are kept in the image
STKL, STKH, KIND, GLOL, GLOH, SUPER, CSEL, CPAG, CMETL, CMETP, SCR, CHARS, SELS = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13
SELPAGES = 4                            # messages: 1,024 at the most. Two pages of RAM for each 256
NAMES = SELS + 2 * SELPAGES             # where each chain of names begins: 128 low bytes, and then 128 high ones
VARS = NAMES + 1                        # the variables that the compiler knows. The first few are always there
ERRS = NAMES + 3                        # (it has to begin at an even page: from here to START the image that a user saves is not taken) What the ROM says when something is wrong: two pages. Each text begins at an even place, and half of that is its number
SHORTS = (ERRS + 2) * 256              # the compiler's short instructions, which the assembler makes: see short.asm
CARD = os.path.join(places.folder('smalltalk'), 'smalltalk.card')
SHORT = open(CARD, 'rb').read() if os.path.exists(CARD) else b''
START = 0x2600                          # the names, the methods and all objects, from here. It stays where it is when the short instructions grow, so that a saved image still fits
assert SHORTS + len(SHORT) <= START, 'the short instructions are too long: START has to be further on, and then no image that somebody saved fits any more'
END = 0xF000                            # the buffers are above
LINE = 0xF700                           # a typed line's codes, if it has no block
TRUE, FALSE = 0x04, 0x08                # objects in page 0, as nil is
VERSION, FREE, NSEL, NGLO, BASE, BACK = 0x0E, 0x10, 0x12, 0x14, 0x16, 0x20      # and page 0 has what the ROM has to know of an image, and the end of a line
ERU, METHOD, TEXTPOS, FITS, TEXTSUM = 0x18, 0x1A, 0x1B, 0x1E, 0x1F     # where the text of a mistake is; whose the method is that was found, and where its text is; see fits(); a sum of all texts
INTERFACE = 3                           # add 1 if a primitive changes, or a cell or a place in page 0 that the library looks at: no image that somebody saved fits then
DEEP = 128                              # words on the stack, until the older ones go to memory. (A method can put some 120 more there, for #(1 2 ..))
STAYS = 48                              #   and at least so many go
LONGEST = 247                           # bytes of codes in a method: so that every jump and every place in it is one byte, and so is the size of what it lies in
SLICE = 64                              # turns of loops until another process may go on
MANY, KEYED = 0x25, 0x26                # in page 0. 1: there are several processes. And the last key that came is not looked at yet: 3 and 15 are Ctrl-C and Ctrl-O, 1 is any other
LINEBLOCK = 0x40                        # a block of a typed line: it takes its codes with it, for the line is gone soon
MAXINT = 16383
LATE = 768                              # A message with a number below 256 is sent 52 steps faster. So those that are first met in these classes, where that does not count,
SELDOM = ('Class', 'Editor', 'File', 'System', 'Process', 'Scheduler')     #   have the last numbers, from LATE on. That leaves some 60 of the fast ones for who writes a program
EARLY = ('new:', 'name')                #   (but not these two of them)


def odd(n):
    return (n << 1 | 1) & 0xFFFF


def signed(v):
    """The number that a value stands for."""
    return ((v ^ 0x8000) - 0x8000) >> 1


# ---- The codes. The compiler in the ROM works a code out by adding, so their order counts. A number after a colon is folded into the code
GROUP = 44                              # LD, PU and ST are three rows of the same 44, so PU's code is LD's and 44
ROW = (['S:-5', 'S:-4', 'S:-3', 'S:-2', 'S:-1', 'SX', 'IX', 'S:2', 'S:3', 'S:4', 'S:5', 'S:6']          # a slot of the frame: 5 and its number.
       + ['I%d:%d' % (n, k) for n in (0, 1, 2) for k in range(4)]                                       # field k of self, in a method of n arguments
       + ['E%d:%d' % (d, k) for d in (0, 1) for k in (1, 2, 3)] + ['EX']                                # a variable that a block shares
       + ['NIL', 'TRUE', 'FALSE', '0', '1', '2', 'B', 'W', 'CHR', 'SYM', 'G', 'STR', 'BLK'])
assert len(ROW) == GROUP
SPECIAL = ['+', '-', '*', '//', '\\\\', '<', '>', '<=', '>=', '=', '~=', '==', 'at:', 'value:',         # messages with a code of their own:
           'size', 'value', 'isNil', 'notNil', 'not', 'new', 'at:put:', 'value:value:']                 #   number n of them has the code SPEC + n
SPECNAMES = 'ADD SUB MUL DIV MOD LT GT LE GE EQ NE ID AT VALUE1 SIZE VALUE0 ISNIL NOTNIL NOT NEW ATPUT VALUE2'.split()
INLINE = ['ifTrue:', 'ifFalse:', 'and:', 'or:', 'timesRepeat:', 'to:do:', 'whileTrue:', 'whileFalse:']  # and those that are written out as jumps
KNOWN = ['doesNotUnderstand:', 'print', 'stopped:', 'start', 'asInteger', 'negated', 'turn', 'run', 'ended']                                                                 # and that the ROM sends by itself
MESSAGES = SPECIAL + INLINE + KNOWN                                                                     # these are numbers 1, 2, 3 ... in every image
COMPARE = ['LT', 'GT', 'LE', 'GE', 'EQ', 'NE', 'ID']                                                    # a comparison and its jump: JNLT and so on.
#   JF and a distance stand behind it. If the two are no whole numbers, the message is sent, and JF looks at the answer
PRIMS = 192                             # primitive p is code 192 + p
CODES = [None] + [w + x if w != 'ST' or x[0] in 'IE' or x in ('SX', 'G') or x[0] == 'S' and x[2:].isdigit() and int(x[2:]) > 1 else None
                  for w in ('LD', 'PU', 'ST') for x in ROW]
CODES += SPECNAMES + ['JN' + c for c in COMPARE] + ['ADDB', 'SUBB']
CODES += ['SEND%d:%d' % (n, p) for n in range(4) for p in (0, 1)] + ['SENDX', 'SUPER', 'JMP', 'JF', 'JT', 'JFK', 'JTK', 'JNIL', 'JNNIL', 'BACK']
CODES += ['RET:0', 'RET:1', 'RET:2', 'RETX', 'RS:0', 'RS:1', 'RS:2', 'RSX']
for extra in ('DUP', 'POP', 'ARR', 'NLR', 'ENVNEW', 'ENVGET', 'HOME', 'HALT', 'FGET', 'FPUT', 'UNSPILL'):          # these take what the row ST does not use
    CODES[CODES.index(None, 1)] = extra
assert len(CODES) <= PRIMS + 1, len(CODES)
CODE = {n: i for i, n in enumerate(CODES) if n}
ALIKE = lambda a, b: CODE[a] + 1 == CODE[b]
assert ALIKE('JF', 'JT') and ALIKE('JFK', 'JTK') and ALIKE('JNIL', 'JNNIL') and ALIKE('ISNIL', 'NOTNIL')
OPERANDS = {'SX': 1, 'IX': 2, 'EX': 2, 'B': 1, 'W': 2, 'CHR': 1, 'SYM': 2, 'G': 1, 'BLK': 2}
MORE = {'SENDX': 3, 'SUPER': 4, 'ADDB': 1, 'SUBB': 1, 'ARR': 1, 'RETX': 1, 'RSX': 1, 'ENVNEW': 2, 'ENVGET': 1, 'NLR': 1, 'BACK': 1, 'FGET': 1, 'FPUT': 1}


def operands(n):
    """How many bytes stand behind a code. (LDSTR's characters are not counted)"""
    if n[:2] in ('LD', 'PU', 'ST') and n[2:] in OPERANDS:
        return OPERANDS[n[2:]]
    if n[:2] == 'JN' and n[2:] in COMPARE:
        return 2
    return MORE.get(n, 1 if n[0] == 'J' or n[:4] == 'SEND' else 0)


# ---- What the ROM says. A name for the source, and the text. They are in the image, so they cost the ROM nothing
ERRORS = [('HELLO', 'VMH11 Smalltalk'), ('NUMBER', 'a number is wanted'), ('DIV0', 'division by zero'), ('BOOL', 'true or false is wanted'),
          ('PLACE', 'no such place'), ('COUNT', 'wrong number of arguments for a block'), ('ENDED', 'its method has ended'), ('DEEP', 'too deep'),
          ('MEMORY', 'memory is full, or in pieces that are too small'), ('STOPPED', 'stopped'), ('TEXT', 'a text is wanted'),
          ('READ', 'cannot read this'), ('UNKNOWN', 'unknown name'), ('GIVE', 'this cannot be given a value'), ('LONG', 'too long. Make two methods of it'),
          ('FRACTION', 'no fractions here'), ('VARS', 'too many names'), ('NESTED', 'too many brackets in brackets')]
TEXTS = dict(ERRORS)


class Stop(Exception):
    """An error, with what the prompt says. at: where that text is in memory, and what it is in as an object, or 0"""
    at = 0, 0


class Prompt(Exception):
    """Back to the prompt"""


class Load(Exception):
    """Memory is what is in this file"""


class Mistake(Stop):
    """One that the compiler found."""
    def __init__(self, name):
        super().__init__(TEXTS[name])
        self.at = ERRS * 256 + 2 * errorplaces()[name], 0


# ============================================================
#  Reading: text -> tokens -> trees
# ============================================================
LETTERS = set('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ')
DIGITS = set('0123456789')
MARKS = set('()[].;^:')                 # these stand alone. Any other sign is an operator, alone or with one more


def tokens(text):
    """[(kind, what)]: name, key, set (a name and its arrow), int, str, char, sym, arr, op, and the marks, whose kind is the mark itself."""
    out, i, n = [], 0, len(text)
    at = lambda j: text[j] if j < n else '\0'

    def operator(j):
        two = text[j:j + 2]
        if len(two) == 2 and (two[1] == '=' or two[0] == two[1] and two[0] != '|'):
            return two
        return two[:1]
    while True:
        while at(i) in ' \t\r\n' or at(i) == '"':
            if at(i) == '"':
                i = text.find('"', i + 1)
                if i < 0:
                    raise Mistake('READ')
            i += 1
        c = at(i)
        if c == '\0':
            return out + [('end', '')]
        if c in LETTERS:
            j = i
            while at(j) in LETTERS or at(j) in DIGITS:
                j += 1
            name = text[i:j]
            if at(j) == ':' and at(j + 1) != '=':
                out.append(('key', name + ':')); i = j + 1; continue
            i = j
            while at(j) in ' \t\r\n':
                j += 1
            if text[j:j + 2] in ('<-', ':='):
                out.append(('set', name)); i = j + 2
            else:
                out.append(('name', name))
        elif c in DIGITS:
            j = i
            while at(j) in DIGITS:
                j += 1
            if at(j) == '.' and at(j + 1) in DIGITS:
                raise Mistake('FRACTION')
            out.append(('int', int(text[i:j])) if int(text[i:j]) <= MAXINT else ('big', text[i:j])); i = j
        elif c == "'":
            s, i = '', i + 1
            while at(i) != "'" or at(i + 1) == "'":
                if at(i) == '\0':
                    raise Mistake('READ')
                s += at(i); i += 2 if at(i) == "'" else 1
            out.append(('str', s)); i += 1
        elif c == '$':
            if at(i + 1) == '\0':
                raise Mistake('READ')
            out.append(('char', at(i + 1))); i += 2
        elif c == '#':
            j = i + 1
            if at(j) == '(':
                out.append(('arr', '')); i = j + 1
            elif at(j) in LETTERS:
                while at(j) in LETTERS or at(j) in DIGITS or at(j) == ':':
                    j += 1
                out.append(('sym', text[i + 1:j])); i = j
            else:
                if at(j) == '\0':
                    raise Mistake('READ')
                s = operator(j)             # (#+ or #<= . What makes no sense, as #. , is a name too)
                out.append(('sym', s)); i = j + len(s)
        elif c in MARKS:
            out.append((c, c)); i += 1
        else:
            s = operator(i)
            out.append(('op', s)); i += len(s)


class Method:
    """selector, args, temps, body (a list of trees), and the text it came from"""


class Reader:
    """Trees. A tree is a tuple, and its first word says what it is:
      ('int',n) ('char',c) ('sym',s) ('str',s) ('arr',[..]) ('var',name) ('set',name,e) ('send',receiver,selector,[args]) ('ret',e)
      ('cascade',e,[tree of a message to IT ..]) ('block',[args],[temps],[statements]) ('prim',number,[args])
    ('var','super') as a receiver is a send to super."""
    def __init__(self, text):
        self.t, self.i, self.text = tokens(text), 0, text

    def kind(self):
        return self.t[self.i][0]

    def next(self):
        self.i += 1
        return self.t[self.i - 1]

    def take(self, kind):
        if self.kind() != kind:
            raise Mistake('READ')
        return self.next()[1]

    def isop(self, v):
        return self.t[self.i] == ('op', v)

    def method(self):
        """The text of a method: first what it answers to, as `at: i put: x`"""
        m = Method(); m.text, m.args, m.selector = self.text, [], ''
        if self.kind() == 'key':
            while self.kind() == 'key':
                m.selector += self.next()[1]; m.args.append(self.take('name'))
        elif self.kind() == 'op':
            m.selector = self.next()[1]; m.args.append(self.take('name'))
        else:
            m.selector = self.take('name')
        return self.rest(m)

    def line(self):
        """What is typed at the prompt: the inside of a method"""
        m = Method(); m.text, m.args, m.selector = self.text, [], None
        return self.rest(m)

    def rest(self, m):
        m.temps, m.body = self.temps(), self.body()
        self.take('end')
        return m

    def temps(self):
        out = []
        if self.isop('|'):
            self.next()
            while not self.isop('|'):
                out.append(self.take('name'))
            self.next()
        return out

    def body(self):
        out = []
        while self.kind() not in ('end', ']'):
            if self.kind() == '^':
                self.next(); out.append(('ret', self.expr()))
            else:
                out.append(self.expr())
            if self.kind() != '.':
                break
            self.next()
        return out

    def expr(self):
        if self.kind() == 'set':
            return ('set', self.next()[1], self.expr())
        number = 'big' in (self.kind(), self.isop('-') and self.t[self.i + 1][0])
        first = self.term(); e = self.keyword(first)
        if self.kind() == ';':
            if e[0] != 'send' or self.written_out(e) or number and e is first:      # (a long number is sent asInteger, but nobody has written that)
                raise Mistake('READ')
            rest = []
            while self.kind() == ';':
                self.next()
                got = self.keyword(('it',))             # a message, as sent to a stand-in
                if got == ('it',) or self.written_out(got):
                    raise Mistake('READ')
                rest.append(got)
            e = ('cascade', e, rest)
        return e

    @staticmethod
    def written_out(e):
        """Is it one of those that become jumps? One that has a block where the ROM looks for one"""
        if e[2] in ('ifTrue:', 'ifFalse:', 'and:', 'or:', 'timesRepeat:', 'ifTrue:ifFalse:', 'ifFalse:ifTrue:'):
            return e[3][0][0] == 'block'
        if e[2] == 'to:do:':
            return e[3][1][0] == 'block'
        return e[2] in ('whileTrue:', 'whileFalse:') and e[1][0] == 'block'

    def unary(self, e):
        while self.kind() == 'name':
            e = ('send', e, self.next()[1], [])
        return e

    def binary(self, e):
        e = self.unary(e)
        while self.kind() == 'op':
            op = self.next()[1]
            e = ('send', e, op, [self.unary(self.term())])
        return e

    def keyword(self, e):
        e = self.binary(e)
        if self.kind() == 'key':
            sel, args = '', []
            while self.kind() == 'key':
                sel += self.next()[1]; a = self.term()
                if not (a[0] == 'block' and self.written_out(('', e, sel, args + [a]))):      # (behind a block that is written out there is nothing more)
                    a = self.binary(a)
                args.append(a)
                # what becomes a jump is done when its blocks are: only ifTrue: has a second part
                if self.written_out(('', e, sel, args)) and not (sel in ('ifTrue:', 'ifFalse:') and self.t[self.i] == ('key', 'ifFalse:' if sel == 'ifTrue:' else 'ifTrue:')):
                    if self.kind() == 'key':
                        raise Mistake('READ')
                    break
            e = ('send', e, sel, args)
        return e

    def term(self):
        kind, v = self.next()
        if kind == 'name':
            return ('var', v)
        if kind in ('int', 'char', 'str', 'sym'):
            return (kind, v)
        if kind == 'arr':
            return self.array()
        if kind == 'big' or (kind, v) == ('op', '-'):
            return self.number(kind, v)
        if kind == '(':
            e = self.expr(); self.take(')')
            return e
        if kind == '[':
            args = []
            while self.kind() == ':':
                self.next(); args.append(self.take('name'))
            if args and self.kind() != ']':
                if not self.isop('|'):
                    raise Mistake('READ')
                self.next()
            e = ('block', args, self.temps(), self.body()); self.take(']')
            return e
        if (kind, v) == ('op', '<'):                    # <number args>: a primitive
            n, args = self.take('int'), []
            while not self.isop('>'):
                args.append(self.term())
            self.next()
            return ('prim', n, args)
        raise Mistake('READ')

    def number(self, kind, v):
        """One with a -, or one that is too big for a value: that is a name, which is sent asInteger when the program runs"""
        if kind != 'big' and self.kind() != 'big':
            return ('int', -self.take('int'))
        e = ('send', ('sym', v if kind == 'big' else self.next()[1]), 'asInteger', [])
        return e if kind == 'big' else ('send', e, 'negated', [])

    def array(self):
        out = []
        while self.kind() != ')':
            kind, v = self.next()
            if kind in ('int', 'char', 'str', 'sym'):
                out.append((kind, v))
            elif kind in ('arr', '('):
                out.append(self.array())
            elif kind == 'big' or (kind, v) == ('op', '-'):
                out.append(self.number(kind, v))
            elif kind in ('name', 'key', 'op'):
                out.append(('var', v) if v in ('nil', 'true', 'false') else ('sym', v))
            else:
                raise Mistake('READ')
        self.next()
        return ('arr', out)


def filein(text):
    """A file of classes and methods, in the form that Budd's Little Smalltalk has: [('class', name, super, [variables])] and
    [('method', class, text)], in their order. A line `Class`, or `Methods` and after it methods with | between them and ] at the end."""
    out, lines, i = [], text.replace('\r', '').split('\n'), 0
    while i < len(lines):
        line = lines[i]; i += 1
        w = line.split()
        if not w or w[0].startswith('*'):
            continue
        if w[0] == 'Class':
            out.append(('class', w[1], w[2] if len(w) > 2 else None, w[3:]))
        elif w[0] == 'Methods':
            buf = []
            while True:
                line = lines[i]; i += 1
                if line.rstrip() in ('|', ']'):
                    if '\n'.join(buf).strip():
                        out.append(('method', w[1], '\n'.join(buf) + '\n'))
                    buf = []
                    if line[0] == ']':
                        break
                else:
                    buf.append(line)
        else:
            raise SyntaxError('what is this line? ' + line)
    return out


# ============================================================
#  Compiling: trees -> codes
# ============================================================
class Fn:
    """A method, or a block that is a real one: something with a frame of its own"""
    def __init__(self, outer, args):
        self.outer, self.shared, self.usesenv = outer, [], False
        self.args = [Var(a, self) for a in args]
        self.me, self.way = Var('self', self), Var('^', self)          # (of a method. A block has them from around it)

    def home(self):
        return self.outer.home() if self.outer else self


class Var:
    """A variable: whose, and where in the frame. If blocks share it, it is in fn.shared too"""
    def __init__(self, name, fn):
        self.name, self.fn, self.slot = name, fn, None


CONST = ('nil', 'true', 'false')


class Compiler:
    def __init__(self, image):
        self.im = image

    # ---- 1. Which variable does each name mean, and which does a block share with what is around it? The tree comes back with Var, ivar numbers
    #         and globals in place of the names. In the order of the text, for that is how the shared ones are counted
    def meant(self, name, scope, given=False):
        """given: it is given a value here. In a typed line a new name with a small letter is made then, as a global. The number behind the name d is that of
        the message d, so the global's name is D and a blank behind it, which no text can have"""
        for names in reversed(scope):
            if name in names:
                return names[name]
        if 'A' <= name[0] <= 'Z':
            return ('global', name)
        if name in self.ivars:
            return ('field', self.ivars.index(name))
        own = name[0].upper() + name[1:] + ' '
        if self.line and given:
            self.given.add(own)
        if self.line and (own in self.im.symbols or own in self.given):
            return ('global', own)
        raise Mistake('UNKNOWN')

    def use(self, v, fn):
        """A block that uses what belongs around it: it is shared"""
        if v.fn is not fn:
            if v not in v.fn.shared:
                v.fn.shared.append(v)
            while fn is not v.fn:
                fn.usesenv = True; fn = fn.outer

    def var(self, v, fn):
        if isinstance(v, Var):
            self.use(v, fn)
        elif v[0] == 'field':
            self.use(fn.home().me, fn)
        return v

    def look(self, e, fn, scope):
        k = e[0]
        again = lambda x: self.look(x, fn, scope)
        if k == 'var':
            if e[1] in CONST:
                return ('const', e[1])
            if e[1] in ('self', 'super'):
                return ('var', self.var(fn.home().me, fn), e[1] == 'super')
            return ('var', self.var(self.meant(e[1], scope), fn), False)
        if k == 'set':
            if e[1] in CONST + ('self', 'super'):
                raise Mistake('GIVE')
            v = self.meant(e[1], scope, True)
            if isinstance(v, Var) and v in v.fn.args:
                raise Mistake('GIVE')
            e = again(e[2])
            return ('set', self.var(v, fn), e)
        if k == 'arr':
            return ('arr', [again(x) for x in e[1]])
        if k == 'prim':
            return ('prim', e[1], [again(x) for x in e[2]])
        if k == 'ret':
            value = again(e[1])
            if fn.outer:
                self.use(fn.home().way, fn)
            return ('ret', value)
        if k == 'cascade':
            return ('cascade', again(e[1]), [again(x) for x in e[2]])
        if k == 'block':
            f = Fn(fn, e[1])
            temps = [Var(t, f) for t in e[2]]
            inside = scope + [{v.name: v for v in f.args}, {v.name: v for v in temps}]
            return ('block', f, temps, [self.look(s, f, inside) for s in e[3]])
        if k == 'send':
            if e[1] != ('it',) and Reader.written_out(e):
                return ('jumps', e[2], *self.look_out(e, fn, scope))
            return ('send', again(e[1]), e[2], [again(x) for x in e[3]])
        return e

    def look_out(self, e, fn, scope):
        """The receiver and arguments of a message that is written out as jumps. Its blocks are ('inside', argument, temporaries, statements)"""
        def inside(b, args=0):
            if b[0] != 'block':
                return self.look(b, fn, scope)
            if len(b[1]) != args:
                raise Mistake('COUNT')
            vs = [Var(v, fn) for v in b[1]]
            temps = [Var(v, fn) for v in b[2]]
            here = scope + [{v.name: v for v in vs}, {v.name: v for v in temps}]
            return ('inside', vs, temps, [self.look(s, fn, here) for s in b[3]])
        receiver = inside(e[1]) if e[2][:5] == 'while' else self.look(e[1], fn, scope)
        if e[2] == 'to:do:':
            return receiver, [self.look(e[3][0], fn, scope), inside(e[3][1], 1)]
        return receiver, [inside(b) for b in e[3]]

    # ---- 2. The codes
    def out(self, name, *ops):
        self.code.append(CODE[name] if isinstance(name, str) else name); self.code += [o & 255 for o in ops]
        assert not isinstance(name, str) or len(ops) == operands(name), name

    def jump(self, name, label):
        self.out(name, 0); label.append(len(self.code) - 1)

    def here(self, label):
        for at in label:
            self.code[at] = len(self.code) - at - 1 & 255       # (a method that is too long is refused at its end)

    def slot(self, w, k):
        if '%sS:%d' % (w, k) in CODE:
            self.out('%sS:%d' % (w, k))
        else:
            self.out(w + 'SX', k)

    def shared(self, w, depth, k):
        if depth < 2 and k < 4:
            self.out('%sE%d:%d' % (w, depth, k))
        else:
            self.out(w + 'EX', depth, k)

    def access(self, w, v, fn):
        """w is LD, PU or ST. For ST the value is in V"""
        if isinstance(v, Var):
            if v in v.fn.shared and not (v.name == 'self' and v.fn is fn):
                depth, f = 0, fn
                while f is not v.fn:
                    depth += bool(f.shared); f = f.outer
                self.shared(w, depth, v.fn.shared.index(v) + 1)
            else:
                self.slot(w, v.slot)
        elif v[0] == 'global':
            self.out(w + 'G', self.im.globl(v[1]))
        elif fn.outer:                                  # a field, inside a block: by way of self
            self.access('PU' if w == 'ST' else w, fn.home().me, fn)
            self.out('FPUT' if w == 'ST' else 'FGET', v[1])
        elif len(fn.args) < 3 and v[1] < 4:
            self.out('%sI%d:%d' % (w, len(fn.args), v[1]))
        else:
            self.out(w + 'IX', -1 - len(fn.args), v[1])

    def expr(self, e, fn, live):
        """Leave e's value in V. live: V holds something now that is still needed"""
        k, w, im = e[0], 'PU' if live else 'LD', self.im
        if k == 'var':
            self.access(w, e[1], fn)
        elif k == 'const':
            self.out(w + e[1].upper())
        elif k == 'int':
            if 0 <= e[1] <= 2:
                self.out(w + str(e[1]))
            elif 0 <= e[1] < 256:
                self.out(w + 'B', e[1])
            else:
                self.out(w + 'W', odd(e[1]), odd(e[1]) >> 8)
        elif k == 'char':
            self.out(w + 'CHR', 2 * ord(e[1]))
        elif k == 'sym':
            s = im.symbol(e[1]); self.out(w + 'SYM', s, s >> 8)
        elif k == 'str':
            self.code += [CODE[w + 'STR'], len(e[1])] + [ord(c) for c in e[1]]
        elif k == 'arr':
            for a in e[1]:
                self.expr(a, fn, live); live = True
            if not e[1]:
                self.out(w + 'NIL')
            self.out('ARR', len(e[1]))
        elif k == 'set':
            if not isinstance(e[1], Var) and e[1][0] == 'global':
                im.globl(e[1][1])
            self.expr(e[2], fn, live); self.access('ST', e[1], fn)
        elif k == 'prim':
            for a in e[2]:
                self.expr(a, fn, live); live = True
            if not e[2]:
                self.out(w + 'NIL')
            self.out(PRIMS + e[1])
        elif k == 'cascade':
            # each message goes to the thing that the one before it was sent to, and the last answer counts
            whole = [e[1]] + e[2]
            self.expr(e[1][1], fn, live)
            for i, m in enumerate(whole):
                if i:
                    self.it(m[1], fn)
                if i < len(whole) - 1:
                    self.out('DUP')
                self.message(m, fn)
                if i < len(whole) - 1:
                    self.out('POP')
        elif k == 'block':
            self.block(e, fn, w)
        elif k == 'jumps':
            self.jumps(e, fn, live)
        else:
            self.expr(e[1], fn, live); self.message(e, fn)

    def it(self, e, fn):
        """What stands before the last message of a cascade's part. IT, what the cascade is sent to, is in V already"""
        if e != ('it',):
            self.it(e[1], fn); self.message(e, fn)

    def message(self, e, fn):
        """The receiver is in V, and the message is e's"""
        _, receiver, sel, args = e
        if sel[-1] not in ':' and sel[0] not in LETTERS:
            self.im.selector(sel)                       # (the ROM looks up an operator's number before it reads on)
        sup = receiver[0] == 'var' and receiver[2]
        if len(args) == 1 and not sup and sel in ('+', '-') and args[0][0] == 'int' and 0 <= args[0][1] < 128:
            return self.out('ADDB' if sel == '+' else 'SUBB', 2 * args[0][1])
        for a in args:
            self.expr(a, fn, True)
        s, n = self.im.selector(sel), len(args)
        if sup:
            self.out('SUPER', n, s >> 8, s, self.im.super[self.cls])
        elif s <= len(SPECIAL):
            self.out(SPECNAMES[s - 1])
        elif n < 4 and s < 512:
            self.out('SEND%d:%d' % (n, s >> 8), s)
        else:
            self.out('SENDX', n, s >> 8, s)

    def test(self, e, fn, live, when, label, keep=False):
        """Work e out, and go to the label if it is not `when`. Then V is free. keep: then V is still the answer, for and: and or:
        `a and: [b]` inside a test: each half goes to where the whole would go"""
        if e[0] == 'ret':                               # (`a and: [^b]`: nobody comes to the jump)
            self.ret(e, fn); return self.jump({True: 'JF', False: 'JT'}[when] + 'K' * keep, label)
        if e[0] == 'jumps' and e[1] in ('and:', 'or:'):
            both, skip = e[1] == 'and:', []
            self.test(e[2], fn, live, both, label if both == when else skip, True)
            self.temps(e[3][0][2], fn)
            for s in e[3][0][3][:-1]:
                self.statement(s, fn)
            self.test(e[3][0][3][-1] if e[3][0][3] else ('const', 'nil'), fn, False, when, label, keep)
            return self.here(skip)
        self.expr(e, fn, live)
        last = self.last(e)
        if keep:
            return self.jump('JFK' if when else 'JTK', label)
        if last in ('isNil', 'notNil'):
            self.code.pop(); return self.jump('JNIL' if (last == 'isNil') == when else 'JNNIL', label)
        if last in SPECIAL and SPECNAMES[SPECIAL.index(last)] in COMPARE and when:
            self.code[-1] = CODE['JN' + SPECNAMES[SPECIAL.index(last)]]
        self.jump('JF' if when else 'JT', label)

    def leave_nil(self, label):
        """All that go to this label because of a test: and: and or: have jumps among them that leave the answer in V. Now those leave nil too"""
        for at in label:
            if self.code[at - 1] in (CODE['JFK'], CODE['JTK']):
                self.code[at - 1] -= 2

    @staticmethod
    def last(e):
        """The message that is sent last of all in e"""
        while e[0] == 'cascade':
            e = e[2][-1]
        return e[2] if e[0] == 'send' and not (e[1][0] == 'var' and e[1][2]) else None

    def temps(self, vs, fn):
        for v in vs:
            v.slot = fn.nslots; fn.nslots += 1

    def statement(self, s, fn):
        if s[0] == 'ret':
            self.ret(s, fn)
        else:
            self.expr(s, fn, False)

    def inside(self, b, fn):
        """A block that is written out where it stands. Returns True if it always leaves by ^. If it is no block, it is a thing that is asked for its value"""
        if b[0] != 'inside':
            self.expr(b, fn, False); self.out('VALUE0'); return False
        self.temps(b[2], fn)
        for s in b[3]:
            self.statement(s, fn)
        if not b[3]:
            self.out('LDNIL')
        return bool(b[3]) and b[3][-1][0] == 'ret'

    def jumps(self, e, fn, live):
        _, sel, receiver, args = e
        no, end = [], []
        if sel[:2] == 'if':
            self.test(receiver, fn, live, sel.startswith('ifTrue'), no); self.leave_nil(no)
            gone = self.inside(args[0], fn)
            if len(args) == 2:
                if not gone:
                    self.jump('JMP', end)
                self.here(no); self.inside(args[1], fn); self.here(end)
            else:
                self.here(no)
        elif sel in ('and:', 'or:'):
            self.test(receiver, fn, live, sel == 'and:', end, True)
            self.inside(args[0], fn); self.here(end)
        elif sel[:5] == 'while':
            if live:
                self.out('DUP')                         # (a loop inside a sum: what V holds is still needed)
            top = len(self.code)
            self.temps(receiver[2], fn)
            for s in receiver[3][:-1]:
                self.statement(s, fn)
            self.test(receiver[3][-1] if receiver[3] else ('const', 'nil'), fn, False, sel == 'whileTrue:', end); self.leave_nil(end)
            self.inside(args[0], fn)
            self.back(top); self.here(end)
        else:
            self.expr(receiver, fn, live)
            if sel == 'to:do:':
                self.expr(args[0], fn, True)
                limit = fn.nslots; fn.nslots += 1
                self.slot('ST', limit); self.out('POP')
                self.temps(args[1][1], fn); i = args[1][1][0]
                self.access('ST', i, fn)
                top = len(self.code)
                self.access('LD', i, fn); self.slot('PU', limit); self.out(CODE['JNLE']); self.jump('JF', end)
                self.inside(args[1], fn)
                self.access('LD', i, fn); self.out('ADDB', 2); self.access('ST', i, fn)
            else:
                i = fn.nslots; fn.nslots += 1
                self.slot('ST', i)
                top = len(self.code)
                self.slot('LD', i); self.out('PU0'); self.out(CODE['JNGT']); self.jump('JF', end)
                self.inside(args[0], fn)
                self.slot('LD', i); self.out('SUBB', 2); self.slot('ST', i)
            self.back(top); self.here(end)

    def back(self, top):
        self.out('BACK', top - len(self.code))          # (what the ROM has to add to IP's low byte, so that it need not take away)

    def ret(self, e, fn):
        n = len(fn.args)
        if fn.outer:
            self.expr(e[1], fn, False); self.access('PU', fn.home().way, fn); self.out('NLR', len(fn.home().args))
        elif e[1][0] == 'var' and e[1][1] is fn.me and n < 5:
            self.leave('RS', n)
        else:
            self.expr(e[1], fn, False); self.leave('RET', n)

    def leave(self, how, n):
        if n < 3:
            self.out('%s:%d' % (how, n))
        else:
            self.out(how + 'X', n)

    def begin(self, fn):
        """The start of a method or a block. The frame: what got the message, the arguments, then where FP points: the way back (2 words), then the
        address of a row of shared variables if there is one, then the temporaries. Returns where the count of those goes"""
        n = len(fn.args)
        fn.me.slot = -1 - n
        for i, a in enumerate(fn.args):
            a.slot = i - n
        self.code.append(0); at = len(self.code) - 1
        fn.nslots = 3 if fn.shared or fn.usesenv else 2
        if fn.shared:
            self.out('ENVNEW', len(fn.shared) + 1, -1 - n if fn.outer else 0)
            for v in [fn.me, fn.way] + fn.args:
                if v in fn.shared:
                    if v is fn.way:
                        self.out('HOME')
                    else:
                        self.slot('LD', v.slot)
                    self.shared('ST', 0, fn.shared.index(v) + 1)
        elif fn.usesenv:
            self.out('ENVGET', -1 - n)
        return at

    def block(self, e, fn, w):
        f = e[1]
        self.out(w + 'BLK', len(f.args) | (128 if f.usesenv else 0) | (LINEBLOCK if self.line else 0), 0); at = len(self.code) - 1
        self.whole(f, e[2], e[3], True)
        self.code[at] = len(self.code) - at - 1 & 255

    def whole(self, fn, temps, body, value):
        """All of a method or a block. value: it answers its last statement, as a block does. A method answers self"""
        t = self.begin(fn)
        self.temps(temps, fn)
        for s in body:
            self.statement(s, fn)
        if not body and value:
            self.out('LDNIL')
        if not body or body[-1][0] != 'ret':
            if value:
                self.leave('RET', len(fn.args))
            else:
                self.leave('RS', len(fn.args))
        self.code[t] = fn.nslots - 2

    def compile(self, cls, m, value=False):
        """A method's codes. cls: its class's number. value: it is a typed line, and answers its last statement"""
        self.cls, self.ivars, self.code, self.line = cls, self.im.allvars(cls), [], value
        self.given = set()                              # what this line makes
        fn = Fn(None, m.args)
        temps = [Var(t, fn) for t in m.temps]
        body = [self.look(s, fn, [{v.name: v for v in fn.args}, {v.name: v for v in temps}]) for s in m.body]
        self.whole(fn, temps, body, value)
        if len(self.code) >= LONGEST:
            raise Mistake('LONG')
        return bytes(self.code)


# ============================================================
#  Memory
# ============================================================
class Image:
    """64K of RAM with a library in it"""
    def __init__(self):
        self.mem = bytearray(65536)
        self.free, self.end = START, END                                # the free memory that is given out now. And ...
        self.sealed, self.machine, self.collections = False, None, 0    # ... once the library is there, objects are freed too
        self.unknown = bytearray(65536)                                 # 1: a byte that need not be the same in the ROM
        self.top = START                                                # and how far memory was ever used
        self.super, self.vars, self.names = {0: 0}, {0: []}, {}         # the compiler's own view of the classes, by number
        self.selectors, self.symbols, self.globals = {}, {}, {}
        self.used, self.count = collections.Counter(), collections.Counter()
        self.lengths = []
        self.texts = []                 # [(a method of the library, its text)], and all that as it goes on the card, behind the image
        self.textfile, self.card = b'', None
        self.late, self.lates = False, 0
        self.asleep = {}                # the stacks of processes that stand still: {the address of the part of the stack that it is in the ROM: all that Machine has of it}
        self.comp = Compiler(self)

    def take(self, n, what):
        """n bytes for a part of the library, or for a class, a name or a method that is made later"""
        n = n + 1 & ~1
        self.used[what] += n; self.count[what] += 1
        if self.sealed and what != 'classes':           # a piece that stays
            at = self.room(n + 2)
            self.mem[at], self.mem[at + 1] = 0, n | 1
            return at + 2
        return self.room(n)

    def seal(self, base=None):
        """The names and methods of the library are there. Now its classes, which are objects like any other, and from there on memory can be gone through"""
        self.free = max(self.free, base or 0)           # (a test can say where: so that there is little memory left)
        self.w(BASE, self.free)
        self.sealed = True
        self.finish_classes()
        for name, cls in (('Smalltalk', 'System'), ('Processor', 'Scheduler'), ('Transcript', 'Terminal')):      # each the one object of its class
            n = len(self.allvars(self.globals[cls]))
            o = self.take(2 + 2 * n, 'classes'); self.header(o, cls, n); self.setglobal(self.globals[name], o)

    def placetexts(self):
        """The methods' texts go on the card in the same file, from its next sector on. Each ends at a line with | alone. A method knows the sector, the byte in it,
        and whether it has a text: 2 in this file, 6 in CHANGES.ST. (Bit 0 is the place's ninth bit)"""
        first, data = self.free + 511 >> 9, bytearray()
        for at, text in self.texts:
            self.mem[at + 3:at + 6] = bytes((first + (len(data) >> 9), len(data) & 255, len(data) >> 8 & 1 | 2))
            lines = [(line[1:] if line[:1] == '\t' else line).replace('\t', '    ') for line in text.strip('\n').split('\n')]
            assert not any(line[:1] in ('|', ']') for line in lines[1:]), text
            data += '\r\n'.join(lines + ['|', '']).encode('latin1')
        self.textfile = bytes(first * 512 - self.free) + bytes(data)
        self.mem[TEXTSUM] = zlib.crc32(data) & 255                  # (so a saved image can tell whether the library on the card is still its own)

    def room(self, n):
        """n bytes, all 0. The free memory that is given out is one run, from free to end. If it is too short the next one is looked for"""
        collected = False
        while self.free + n > self.end:
            while self.end < END and not self.mem[self.end + 1] & 1:    # everything without a mark, up to the next thing that has one, joins the run
                self.end += self.piece(self.end)
            if self.free + n <= self.end:
                break
            for at in range(self.free, self.end, 2):    # too short. It is filled with small dead objects, so that memory can still be gone through
                self.mem[at], self.mem[at + 1] = 1, 0
                self.unknown[at] = self.unknown[at + 1] = 0
            if self.end < END:
                if self.mem[self.end]:                  # the thing with a mark loses it. (What stays has a 0 here, and keeps it)
                    self.mem[self.end + 1] &= 0xFE
                self.end += self.piece(self.end); self.free = self.end
            elif collected or not self.sealed:
                self.free = self.end
                raise Mistake('DEEP' if self.machine and self.machine.bot >> 8 >= 32 else 'MEMORY')
            else:
                self.collect(); collected = True
                self.free = self.end = self.r(BASE)
        at = self.free; self.free += n; self.top = max(self.top, self.free)
        self.mem[at:at + n] = bytes(n); self.unknown[at:at + n] = bytes(n)
        return at

    def ready(self):
        """For saving: all that is free becomes small dead objects, no mark is left, and what lies behind the last thing in use is one run"""
        for at in range(self.free, self.end, 2):
            self.mem[at], self.mem[at + 1] = 1, 0
        at = self.end                                   # (what has a mark still from the last time loses it)
        while at < END:
            if self.mem[at] and self.mem[at + 1] & 1:
                self.mem[at + 1] &= 0xFE
            at += self.piece(at)
        self.collect()
        at = last = self.r(BASE)
        while at < END:
            n = self.piece(at)
            if self.mem[at + 1] & 1:
                if self.mem[at]:
                    self.mem[at + 1] &= 0xFE
                last = at + n
            else:
                self.mem[at:at + n] = b'\1\0' * (n // 2); self.unknown[at:at + n] = bytes(n)
            at += n
        self.free, self.end, self.top = last, END, END
        self.w(FREE, last)

    def wake(self, f):
        """What <51> made ready is in this file. The compiler's part and the errors' texts stay"""
        self.__dict__.update(copy.deepcopy(self.card.saved[f]))
        data = b''.join(self.card.get((cardfile.FOLDERS['ST'] << 16) + 256 * f + n) for n in range(128))
        self.free = data[FREE] | data[FREE + 1] << 8; data = data[:self.free]
        self.end, self.top, self.machine = END, self.free, None
        self.mem[:ERRS * 256], self.mem[START:self.free] = data[:ERRS * 256], data[START:]
        self.unknown = bytearray(len(self.mem))

    def piece(self, at):
        """How many bytes the piece of memory at this address has"""
        s = self.mem[at + 1] & 0xFE
        n, head = (self.r(at + 2), 4) if s == 0xFE else (s >> 1, 2)
        return head + (n + 2 & ~1 if self.mem[KIND * 256 + self.mem[at]] else 2 * n)

    def collect(self):
        """Mark everything that can still be reached"""
        self.collections += 1
        m, mem = self.machine, self.mem
        todo = [self.getglobal(g) for g in range(256)]
        if m:
            todo += [m.V] + [v for v in m.st if isinstance(v, int)] + [c[0] for c in m.chunks]
        p = self.getglobal(self.globals['Processor'])
        while p:                                        # the processes hang together by their second fields, and the first is a stack
            p = self.r(p + 4)
            if p and self.r(p + 2):
                st, _, _, _, chunks = self.asleep[self.r(p + 2)]
                todo += [v for v in st if isinstance(v, int)] + [c[0] for c in chunks]
        while todo:
            v = todo.pop()
            if v & 1 or mem[v + 1] & 1:
                continue
            mem[v + 1] |= 1
            if mem[KIND * 256 + mem[v]]:
                continue
            if self.sealed and mem[v] == self.globals['Block']:        # of its fields only the row of variables can be an object. Its codes may be in it too
                todo.append(self.r(v + 4))
            else:
                n = self.piece(v)
                todo += [self.r(a) for a in range(v + (4 if mem[v + 1] & 0xFE == 0xFE else 2), v + n, 2)]

    def w(self, at, v):
        self.mem[at] = v & 255; self.mem[at + 1] = v >> 8 & 255

    def r(self, at):
        return self.mem[at] | self.mem[at + 1] << 8

    @staticmethod
    def chain(s):
        """Which of the 128 chains a name is in"""
        h = 0
        for c in s:
            h = (2 * h + ord(c)) & 255
        return h & 127

    def symbol(self, s):
        """The address of a name, as an object. A new one is made if there is none"""
        if s not in self.symbols:
            if len(s) > 126:
                raise Mistake('LONG')
            at, h = self.take(7 + len(s), 'names'), NAMES * 256 + self.chain(s)     # (a 0 is behind it, as behind every text)
            self.mem[at], self.mem[at + 1] = self.mem[h], self.mem[h + 128]
            self.mem[h], self.mem[h + 128] = at & 255, at >> 8
            self.mem[at + 2:at + 6] = bytes((0, 0, self.globals.get('Symbol', 0), 2 * len(s)))
            self.mem[at + 6:at + 6 + len(s)] = s.encode('latin1')
            self.symbols[s] = at + 4
        return self.symbols[s]

    def number(self, s, table, cell):
        if s not in table:
            at = self.symbol(s)
            if self.late and cell == NSEL and s not in EARLY:
                self.lates += 1; table[s] = LATE + self.lates - 1
            else:
                table[s] = self.r(cell) or 1; self.w(cell, table[s] + 1)
            self.w(at - 2, table[s])
        return table[s]

    def selector(self, s):
        if not s or 'A' <= s[0] <= 'Z':                 # no message begins with a capital: that is a name for a thing
            raise Mistake('READ')
        return self.number(s, self.selectors, NSEL)

    def globl(self, name):
        return self.number(name, self.globals, NGLO)

    def getglobal(self, g):
        return self.mem[GLOL * 256 + g] | self.mem[GLOH * 256 + g] << 8

    def setglobal(self, g, v):
        self.mem[GLOL * 256 + g] = v & 255; self.mem[GLOH * 256 + g] = v >> 8

    def allvars(self, c):
        return self.allvars(self.super[c]) + self.vars[c] if c else []

    def klass(self, name, sup, vs):
        """A class, as the library's own are made. At the prompt they are made by a message"""
        c = self.globl(name)
        self.names[c], self.super[c], self.vars[c] = name, self.globals[sup] if sup else 0, vs
        self.mem[SUPER * 256 + c] = self.super[c]
        self.mem[KIND * 256 + c] = name == 'ByteArray' or self.mem[KIND * 256 + self.super[c]]     # 1: its objects have bytes and not values
        for v in vs:
            self.symbol(v)

    def finish_classes(self):
        for c, name in self.names.items():
            if self.getglobal(c):
                continue
            vs, a = self.vars[c], 0
            if vs:
                a = self.take(2 + 2 * len(vs), 'classes'); self.header(a, 'Array', len(vs))
                for i, v in enumerate(vs):
                    self.w(a + 2 + 2 * i, self.symbols[v])
            k = self.take(12, 'classes'); self.header(k, 'Class', 5)
            for i, v in enumerate([self.symbol(name), odd(self.super[c]) if self.super[c] else 0, odd(c), odd(len(self.allvars(c))), a]):
                self.w(k + 2 + 2 * i, v)
            self.setglobal(c, k)

    def header(self, at, cls, n):
        self.mem[at] = self.globals[cls]; self.mem[at + 1] = 2 * n

    def method(self, c, text):
        """Compile a method for class number c. The new one is the first of its message's chain, so it is found before an old one of the same class"""
        m = Reader(text).method()
        s = self.selector(m.selector)
        code = self.comp.compile(c, m)
        at = self.take(6 + len(code), 'methods')
        self.lengths.append((len(code), self.names[c] + '>>' + m.selector, len(text)))
        head = SELS + 2 * (s >> 8) << 8 | s & 255
        self.mem[at], self.mem[at + 1], self.mem[at + 2] = c, self.mem[head], self.mem[head + 256]
        self.mem[at + 3:at + 6] = self.mem[TEXTPOS:TEXTPOS + 3]
        if not self.sealed:
            self.texts.append((at, text))
        self.mem[at + 6:at + 6 + len(code)] = code
        self.mem[head], self.mem[head + 256] = at & 255, at >> 8
        return at

    def start(self, items):
        """The fixed pages, and the library's classes"""
        mem = self.mem
        for x in items:                                 # (names first: a class can be the class of its own parts)
            if x[0] == 'class':
                self.klass(*x[1:])
        for name in ('Smalltalk', 'Trap', 'Processor', 'Transcript'):
            self.globl(name)
        for at in self.symbols.values():
            mem[at] = self.globals['Symbol']
        for s in MESSAGES:
            self.selector(s)
        assert [self.selectors[s] for s in MESSAGES] == list(range(1, len(MESSAGES) + 1))
        for a, c in ((0, 'UndefinedObject'), (TRUE, 'True'), (FALSE, 'False')):
            self.header(a, c, 0)
        for i in range(0, 256, 2):
            mem[CHARS * 256 + i] = self.globals['Char']
        mem[SHORTS:SHORTS + len(SHORT)] = SHORT
        self.w(VERSION, zlib.crc32(SHORT) & 0xFFFF)     # (as tools/asm.py works CARDSUM out)
        mem[FITS] = fits()
        mem[BACK:BACK + 5] = bytes((CODE['SEND0:0'], self.selectors['print'], CODE['HALT'], CODE['UNSPILL'], CODE['RS:0']))   # where a typed line goes back to, a method whose caller is in memory, and turn
        at = VARS * 256                                 # the names that are always there: size, number, slot, whose, and the name
        for name, no, slot, fn in ENTRIES:
            mem[at:at + 4 + len(name)] = bytes((4 + len(name), no, slot, fn)) + name.encode(); at += 4 + len(name)
        for (name, text), at in zip(ERRORS, errorplaces().values()):
            mem[ERRS * 256 + 2 * at:ERRS * 256 + 2 * at + len(text) + 1] = text.encode() + b'\0'

    def load(self, text):
        """A file of classes and methods"""
        items = filein(text)
        if not self.names:
            self.start(items)
        else:
            for x in items:
                if x[0] == 'class':
                    self.klass(*x[1:])
        for x in items:
            if x[0] == 'method':
                self.late = x[1] in SELDOM
                try:
                    self.method(self.globals[x[1]], x[2])
                except Stop as e:
                    raise SystemExit('%s: %s\n%s' % (x[1], e, x[2]))

    def file(self):
        """The image as it goes on the card"""
        self.w(FREE, self.free)
        self.placetexts()
        return bytes(self.mem[:self.free]) + self.textfile


# The compiler's page VARS begins with these. The slot of nil, true and false is their place in the row of codes; self's and an argument's have
# 128 in them, less how many arguments there are; whose: 0 is the method, 255 nobody
ENTRIES = [('nil', 255, ROW.index('NIL'), 255), ('true', 255, ROW.index('TRUE'), 255), ('false', 255, ROW.index('FALSE'), 255),
           ('super', 0, 0x7F, 255), ('self', 0, 0x7F, 0), ('^', 1, 0, 0)]


def errorplaces():
    """{an error's name: its number}. The first two bytes are nobody's: the checksum behind a saved image's sector goes there"""
    out, at = {}, 2
    for name, text in ERRORS:
        out[name] = at >> 1; at += len(text) + 2 & ~1
    assert at <= 512, at
    return out


def version():
    """A byte that is another one for every change of the codes and the errors. The short instructions begin with it, and the sum over them is what the ROM looks at:
    so it finds an image that does not fit it, whether the codes are others or a routine of the ROM lies somewhere else"""
    h = 0
    for i, n in enumerate(CODES + MESSAGES + [e[1] for e in ERRORS]):
        for c in n or '-':
            h = (h * 5 + ord(c) + i) % 251
    return h


def fits():
    """A byte that is another one if an image that somebody saved does not go with this ROM any more: other codes, other first messages, another place in memory.
    It is 128 at least, which no character of a text is: so a text that somebody loads is never taken for an image"""
    h = INTERFACE
    for i, n in enumerate(CODES + MESSAGES + [str(START)]):
        for c in n or '-':
            h = (h * 7 + ord(c) + i) % 251
    return h | 128


# ============================================================
#  Running
# ============================================================
class Machine:
    """Runs the codes on an image, and counts"""
    def __init__(self, image):
        self.im, self.mem = image, image.mem
        image.machine, self.bot, self.chunks = self, 2, []              # bot: how many words of the stack are in memory. (It begins at word 2: frame 0 is no frame)
        self.n, self.codes = collections.Counter(), collections.Counter()
        self.out, self.st, self.fp, self.ip, self.V = [], [], 0, 0, 0
        self.chance = 1234                              # (in the ROM it also counts while it waits for a key. The tests type at once)
        self.cache = {}
        self.tick, self.typed, self.kbuf = 0, [], []                    # as the ROM's cell TICK. typed: keys that will come while something runs, and kbuf those that have
        self.trouble, self.keys = 1, []                                 # trouble: 0 if nil is to be told of mistakes. keys: that will be pressed
        self.table = [(n.partition(':')[0], int(n.partition(':')[2]) if ':' in n else None, n) if n else None for n in CODES]

    def r(self, a):
        return self.mem[a] | self.mem[a + 1] << 8

    def w(self, a, v):
        self.mem[a] = v & 255; self.mem[a + 1] = v >> 8 & 255

    def cls(self, v):
        return self.im.globals['Integer'] if v & 1 else self.mem[v]

    def isa(self, v, name):
        return not v & 1 and self.mem[v] == self.im.globals[name]

    def size(self, o):
        s = self.mem[o + 1] & 0xFE
        return self.r(o + 2) if s == 0xFE else s >> 1

    def data(self, o):
        return o + (4 if self.mem[o + 1] & 0xFE == 0xFE else 2)

    def isbytes(self, o):
        return not o & 1 and self.mem[KIND * 256 + self.mem[o]] == 1

    def make(self, c, n):
        """A new object of class c with n fields or bytes, all nil or 0"""
        big = n >= 127
        need = ((n + 2 & ~1) if self.mem[KIND * 256 + c] else 2 * n) + (4 if big else 2)      # (there is always a 0 behind a text)
        self.n['objects made'] += 1; self.n['bytes made'] += need
        o = self.im.room(need)
        self.mem[o], self.mem[o + 1] = c, 0xFE if big else 2 * n
        if big:
            self.w(o + 2, n)
        return o

    # ---- a message
    def lookup(self, c, s, sup=False):
        h = c ^ s & 255
        if not sup and self.cache.get(h, (0,))[:2] == (c, s):
            return self.cache[h][2]
        k, head = c, SELS + 2 * (s >> 8) << 8 | s & 255
        while k:
            m = self.mem[head] | self.mem[head + 256] << 8
            while m:
                if self.mem[m] == k:
                    if not sup:
                        self.cache[h] = c, s, m
                    return m
                m = self.r(m + 1)
            k = self.mem[SUPER * 256 + k]
        return 0

    def enter(self, at):
        self.st += [('ip', self.ip), ('fp', self.fp)]
        self.fp = len(self.st) - 2
        self.ip = at + 1
        self.st += [0] * self.mem[at]
        self.n['calls'] += 1; self.n['deepest'] = max(self.n['deepest'], len(self.st))
        if len(self.st) - self.bot >= DEEP and not self.trouble:
            self.spill()

    def spill(self):
        """The older part of the stack goes to memory. Up to where? Go down the frames as long as enough is left below the next one. That one is the lowest
        that stays, with the 16 words before it: more than it can have arguments. When it comes back to its caller, the rest has to be there again"""
        f = self.fp
        while self.st[f + 1][1] - self.bot >= STAYS:
            f = self.st[f + 1][1]
        n = f - 16 - self.bot
        at = self.im.room(8 + 2 * n)
        self.mem[at], self.mem[at + 1] = self.im.globals['Block'], 6 + 2 * n
        self.w(at + 4, self.chunks[-1][0] if self.chunks else 0)
        self.im.unknown[at + 2:at + 4] = b'\1\1'; self.im.unknown[at + 6:at + 8 + 2 * n] = b'\1' * (2 + 2 * n)       # (the words themselves are still in st)
        self.chunks.append((at, self.bot, f)); self.bot += n; self.n['spills'] += 1

    def unspill(self):
        self.bot = self.chunks.pop()[1]

    def send(self, s, nargs, sup=None):
        """V is the last thing, not pushed yet"""
        self.st.append(self.V)
        self.sent(s, nargs, sup)

    def sent(self, s, nargs, sup=None):
        if isinstance(s, str):
            s = self.im.selectors[s]
        receiver = self.st[-1 - nargs]
        m = self.lookup(sup or self.cls(receiver), s, sup is not None)
        if m:
            return self.enter(m + 6)
        if s == self.im.selectors['doesNotUnderstand:']:
            raise Mistake('READ')
        if nargs:
            del self.st[-nargs:]                        # nobody: then it is told so, with the message's name. Its arguments go
        self.V = self.im.symbols[next(k for k, v in self.im.selectors.items() if v == s)]
        self.send('doesNotUnderstand:', 1)

    def value(self, nargs, always=False):
        b = self.st[-nargs] if nargs else self.V
        if self.isa(b, 'Block'):
            if self.r(b + 6) != odd(nargs):
                raise Mistake('COUNT')
            self.st.append(self.V)
            self.enter(self.r(b + 2))
        else:
            self.send(('value', 'value:', 'value:value:')[nargs], nargs)

    def leave(self, n):
        fp = self.fp
        if self.chunks and self.chunks[-1][2] == fp:
            self.unspill()
        self.ip = self.st[fp][1]; self.fp = self.st[fp + 1][1]
        del self.st[fp - n - 1:]

    def boolean(self, x):
        return TRUE if x else FALSE

    def env(self, d):
        e = self.st[self.fp + 2]
        for _ in range(d):
            e = self.r(e + 2)
        return e

    def run(self):
        """Until the line is done. A mistake: nil gets the message stopped: with its text, or with nil if it is one of the ROM's own"""
        while True:
            try:
                return self.steps()
            except Prompt:
                if not self.mem[MANY]:
                    raise
                self.ended()
            except Stop as e:
                if self.trouble:
                    raise
                self.trouble = 1
                self.w(ERU, e.at[0]); self.st.append(0); self.V = e.at[1]
                self.send('stopped:', 1)

    def line(self, text):
        """A typed line is run as a method of nil's without a name. Its codes lie in a page of their own"""
        tree = Reader(text).line()
        if tokens(text) == [('end', '')]:
            raise Prompt
        code = self.im.comp.compile(self.im.globals['UndefinedObject'], tree, True)
        self.mem[LINE:LINE + len(code)] = code
        self.st.append(0); self.enter(LINE)

    # ---- several processes
    def frame(self):
        """As if V got a message without arguments here"""
        self.st += [self.V, ('ip', self.ip), ('fp', self.fp)]; self.fp = len(self.st) - 2

    def look(self):
        """What the ROM does at the end of every so many turns of loops"""
        if self.typed:
            k = self.typed.pop(0)
            if k not in (3, 15): self.kbuf.append(k)
            self.mem[KEYED] = k if k in (3, 15) else self.mem[KEYED] or 1
        if self.mem[MANY]:
            self.tick = SLICE
            if not self.trouble:
                self.frame(); self.ip = BACK + 4
                self.V = self.im.getglobal(self.im.globals['Processor']); self.send('turn', 0)

    def fresh(self, message):
        """V gets a message, and nothing else is under way"""
        self.st, self.fp, self.ip, self.bot, self.chunks = [0, 0], 0, BACK + 2, 2, []
        self.send(message, 0)

    def ended(self):
        self.trouble = 0
        self.im.setglobal(self.im.globals['Trap'], 0)
        self.V = self.im.getglobal(self.im.globals['Processor']); self.fresh('ended')

    def goon(self, old, new):
        """<50>: old stands still from here on, and new goes on"""
        im = self.im
        self.trouble = 0
        self.st += [old]; self.V = new; self.frame()
        if old:
            n = len(self.st) - self.bot
            at = im.room(8 + 2 * n)
            self.mem[at], self.mem[at + 1] = im.globals['Block'], 6 + 2 * n
            self.w(at + 4, self.chunks[-1][0] if self.chunks else 0)
            im.unknown[at + 2:at + 4] = b'\1\1'; im.unknown[at + 6:at + 8 + 2 * n] = b'\1' * (2 + 2 * n)
            im.asleep[at] = self.st, self.fp, self.ip, self.bot, self.chunks
            self.w(old + 2, at)
        at = self.r(new + 2)
        self.w(new + 2, 0)
        if not at:
            return self.fresh('run')
        self.st, self.fp, self.ip, self.bot, self.chunks = im.asleep.pop(at)
        self.leave(1)

    def word(self, i):
        """What the ROM has in its stack at i: that goes round, and has 256 words"""
        k = len(self.st) - 1 - (len(self.st) - 1 - i) % 256
        v = self.st[k] if k >= 0 else 0
        if isinstance(v, int):
            return v
        if v[0] == 'fp':
            return v[1] & 255
        return BACK + 2 if self.chunks and self.chunks[-1][2] == k else v[1] - 1

    def peek(self, page, i):
        if page in (STKL, STKH):
            return self.word(i) >> 8 * (page == STKH) & 255
        if page == 254:
            return {11: self.fp & 255, 17: self.tick, 111: self.trouble, 31: len(self.kbuf)}.get(i, 0)     # (31 and 30 are alike if no key is waiting)
        return self.mem[page << 8 | i]

    def who(self, at):
        """The name of the message whose method has this address in it, or 0"""
        im, best = self.im, (0, 0)
        for s in sorted(im.selectors.values()):
            head = SELS + 2 * (s >> 8) << 8 | s & 255
            m = self.mem[head] | self.mem[head + 256] << 8
            while m:
                if m <= at:
                    best = max(best, (m, s))
                m = self.r(m + 1)
        m, s = best
        base = self.r(BASE)
        if at >= base and (m < base or at - m > self.mem[m - 1]):
            return 0
        self.mem[METHOD] = self.mem[m]
        return im.symbols[next(k for k, v in im.selectors.items() if v == s)]

    def sector(self, where, f, n, how):
        """A sector of a file in the folder ST, there or back"""
        card, number = self.im.card, (cardfile.FOLDERS['ST'] << 16) + 256 * f + n
        if where & 1:
            at = (where >> 1 & 255) << 8
        else:
            self.bytes(where)
            at = self.data(where)
        if how == 7 and where & 1 and not at:           # it is being saved. What Python knows of it goes along
            self.im.saved = {k: copy.deepcopy(v) for k, v in vars(self.im).items() if k not in ('machine', 'card', 'mem', 'unknown', 'comp', 'saved')}
            card.saved = {**getattr(card, 'saved', {}), f: self.im.saved}
        if how == 7:
            card.put(number, bytes(self.mem[at:at + 512]))
        else:
            self.mem[at:at + 514] = card.get(number) + self.checksum(card.get(number))

    @staticmethod
    def checksum(data):
        """The two bytes that a card sends behind a sector"""
        c = 0
        for b in data:
            c ^= b << 8
            for _ in range(8):
                c = (c << 1 ^ 0x1021 if c & 0x8000 else c << 1) & 0xFFFF
        return bytes((c >> 8, c & 255))

    def steps(self, limit=10 ** 8):
        mem, spec = self.mem, dict(zip(SPECNAMES, SPECIAL))
        for _ in range(limit):
            b = mem[self.ip]; at = self.ip
            if b > PRIMS:
                self.codes['PRIM'] += 1
                self.ip += 1; self.prim(b - PRIMS); continue
            base, k, name = self.table[b]
            self.ip += 1 + operands(name)
            self.codes[name] += 1
            st, fp, w, x = self.st, self.fp, base[:2], base[2:]
            byte = lambda i: mem[at + i] - 256 if mem[at + i] > 127 else mem[at + i]
            if w in ('LD', 'PU'):
                if w == 'PU':
                    st.append(self.V)
                if x in ('S', 'SX'):
                    self.V = st[fp + (k if x == 'S' else byte(1))]
                elif x[0] == 'I':
                    o, f = (byte(1), mem[at + 2]) if x == 'IX' else (-1 - int(x[1]), k)
                    self.V = self.r(st[fp + o] + 2 + 2 * f)
                elif x[0] == 'E':
                    d, f = (mem[at + 1], mem[at + 2]) if x == 'EX' else (int(x[1]), k)
                    self.V = self.r(self.env(d) + 2 + 2 * f)
                elif x in ('NIL', 'TRUE', 'FALSE'):
                    self.V = {'NIL': 0, 'TRUE': TRUE, 'FALSE': FALSE}[x]
                elif x in ('0', '1', '2'):
                    self.V = odd(int(x))
                elif x == 'B':
                    self.V = odd(mem[at + 1])
                elif x in ('W', 'SYM'):
                    self.V = self.r(at + 1)
                elif x == 'CHR':
                    self.V = CHARS * 256 + mem[at + 1]
                elif x == 'G':
                    self.V = self.im.getglobal(mem[at + 1])
                elif x == 'STR':
                    n = mem[at + 1]
                    self.V = self.string(bytes(mem[at + 2:at + 2 + n])); self.ip = at + 2 + n
                elif x == 'BLK':
                    n = mem[at + 2] + 1 & ~1 if mem[at + 1] & LINEBLOCK else 0
                    o = self.make(self.im.globals['Block'], 3 + n // 2)
                    mem[o + 8:o + 8 + n] = mem[at + 3:at + 3 + n]
                    self.w(o + 2, o + 8 if n else at + 3); self.w(o + 4, st[fp + 2] if mem[at + 1] & 128 else 0); self.w(o + 6, odd(mem[at + 1] & 63))
                    self.V = o; self.ip = at + 3 + mem[at + 2]
            elif w == 'ST':
                if x in ('S', 'SX'):
                    st[fp + (k if x == 'S' else byte(1))] = self.V
                elif x[0] == 'I':
                    o, f = (byte(1), mem[at + 2]) if x == 'IX' else (-1 - int(x[1]), k)
                    self.w(st[fp + o] + 2 + 2 * f, self.V)
                elif x[0] == 'E':
                    d, f = (mem[at + 1], mem[at + 2]) if x == 'EX' else (int(x[1]), k)
                    self.w(self.env(d) + 2 + 2 * f, self.V)
                elif x == 'G':
                    self.im.setglobal(mem[at + 1], self.V)
            elif base == 'FGET':
                self.V = self.r(self.V + 2 + 2 * mem[at + 1])
            elif base == 'FPUT':
                o = self.V; self.V = st.pop(); self.w(o + 2 + 2 * mem[at + 1], self.V)
            elif base in ('ADD', 'SUB', 'MUL', 'DIV', 'MOD', 'LT', 'GT', 'LE', 'GE', 'EQ', 'NE', 'ID'):
                a, v = st[-1], self.V
                r = self.arith(base, a, v) if a & v & 1 or base == 'ID' else None
                if r is not None:
                    st.pop(); self.V = r
                else:                                   # no numbers, or an answer that is too big: the library does it
                    self.send(spec[base], 1)
            elif base in ('ADDB', 'SUBB'):
                v = mem[at + 1] | 1
                r = self.arith(base[:3], self.V, v) if self.V & 1 else None
                if r is not None:
                    self.V = r
                else:
                    st.append(self.V); self.V = v; self.send('+' if base == 'ADDB' else '-', 1)
            elif w == 'JN' and x in COMPARE:
                a, v = st[-1], self.V
                if a & v & 1 or x == 'ID':
                    st.pop()
                    if self.arith(x, a, v) == FALSE:
                        self.ip += mem[at + 2]; self.V = 0
                else:
                    self.ip = at + 1; self.send(spec[x], 1)
            elif base == 'JMP':
                self.ip += mem[at + 1]
            elif base in ('JNIL', 'JNNIL'):
                if (self.V != 0) == (base == 'JNIL'):
                    self.ip += mem[at + 1]; self.V = 0
            elif base in ('JF', 'JT', 'JFK', 'JTK'):
                if self.V not in (TRUE, FALSE):
                    raise Mistake('BOOL')
                if (self.V == TRUE) == (base[1] == 'T'):
                    self.ip += mem[at + 1]
                    if len(base) == 2:
                        self.V = 0
            elif base == 'BACK':
                self.ip = at + mem[at + 1] - 256
                self.tick = self.tick - 1 & 255
                if not self.tick:
                    self.look()
            elif base == 'SENDX':
                self.send(mem[at + 2] << 8 | mem[at + 3], mem[at + 1])
            elif base[:4] == 'SEND':
                self.send(k << 8 | mem[at + 1], int(base[4]))
            elif base == 'SUPER':
                self.send(mem[at + 2] << 8 | mem[at + 3], mem[at + 1], mem[at + 4])
            elif base in ('RET', 'RETX'):
                self.leave(k if base == 'RET' else mem[at + 1])
            elif base in ('RS', 'RSX'):
                n = k if base == 'RS' else mem[at + 1]
                self.V = st[fp - 1 - n]; self.leave(n)
            elif base[:5] == 'VALUE':
                self.value(int(base[5]))
            elif base == 'AT':
                a, v = st[-1], self.V
                if v & 1 and (self.isa(a, 'Array') or self.isa(a, 'String')) and 1 <= signed(v) <= self.size(a):
                    st.pop(); self.V = self.get(a, signed(v))
                else:
                    self.send('at:', 1)
            elif base == 'ATPUT':
                a, i, v = st[-2], st[-1], self.V
                if i & 1 and self.isa(a, 'Array') and 1 <= signed(i) <= self.size(a):
                    st.pop(); st.pop(); self.put(a, signed(i), v)
                else:
                    self.send('at:put:', 2)
            elif base == 'SIZE':
                if self.isa(self.V, 'Array') or self.isa(self.V, 'String'):
                    self.V = odd(self.size(self.V))
                else:
                    self.send('size', 0)
            elif base == 'ISNIL':
                self.V = self.boolean(self.V == 0)
            elif base == 'NOTNIL':
                self.V = self.boolean(self.V != 0)
            elif base == 'NOT':
                if self.V in (TRUE, FALSE):
                    self.V = TRUE + FALSE - self.V
                else:
                    self.send('not', 0)
            elif base == 'NEW':
                self.send('new', 0)
            elif base == 'DUP':
                st.append(self.V)
            elif base == 'POP':
                self.V = st.pop()
            elif base == 'ARR':
                c = mem[at + 1]; o = self.make(self.im.globals['Array'], c)
                for i in range(c - 1, -1, -1):
                    self.w(self.data(o) + 2 * i, self.V)
                    if i:
                        self.V = st.pop()
                self.V = o
            elif base == 'ENVNEW':
                o = self.make(self.im.globals['Env'], mem[at + 1])
                self.w(o + 2, self.r(st[fp + byte(2)] + 4) if mem[at + 2] else 0); st[fp + 2] = o
            elif base == 'ENVGET':
                st[fp + 2] = self.r(st[fp + byte(1)] + 4)
            elif base == 'HOME':
                self.V = odd(fp)
            elif base == 'NLR':
                home = self.V >> 1; self.V = st.pop(); f = self.fp
                while f != home:                        # is its method still under way? Then its frame is one of those above
                    if not f:
                        raise Mistake('ENDED')
                    if self.chunks and self.chunks[-1][2] == f:
                        self.unspill()
                    f = st[f + 1][1]
                self.fp = home; self.leave(mem[at + 1])
            elif base == 'HALT':
                if not self.mem[MANY]:
                    return self.V
                self.ended()
        raise Mistake('STOPPED')

    def get(self, a, i):
        d = self.data(a)
        if self.isbytes(a):
            v = self.mem[d + i - 1]
            return odd(v) if self.isa(a, 'ByteArray') else CHARS * 256 + (2 * v & 255)
        return self.r(d + 2 * i - 2)

    def put(self, a, i, v):
        d = self.data(a)
        if self.isbytes(a):
            self.mem[d + i - 1] = v >> 1 & 0xFF       # a number, or a character's
        else:
            self.w(d + 2 * i - 2, v)

    def arith(self, op, a, v):
        same = a == v                                   # (as they are: false is 8, and 4 is 9)
        a, v = signed(a), signed(v)
        if op in ('DIV', 'MOD') and v == 0:
            raise Mistake('DIV0')
        if op in ('ADD', 'SUB', 'MUL', 'DIV', 'MOD'):
            r = a + v if op == 'ADD' else a - v if op == 'SUB' else a * v if op == 'MUL' else a // v if op == 'DIV' else a % v
            return odd(r) if -MAXINT - 1 <= r <= MAXINT else None
        return self.boolean({'LT': a < v, 'GT': a > v, 'LE': a <= v, 'GE': a >= v, 'EQ': same, 'NE': not same, 'ID': same}[op])

    def bytes(self, o):
        """A text's characters"""
        if not self.isbytes(o):
            raise Mistake('TEXT')
        d = self.data(o)
        return bytes(self.mem[d:d + self.size(o)])

    def text(self, o):
        """The same up to the first 0, as the ROM shows and compares them"""
        return self.bytes(o).split(b'\0')[0]

    def string(self, s):
        o = self.make(self.im.globals['String'], len(s)); d = self.data(o); self.mem[d:d + len(s)] = s
        return o

    TAKES = {59: 5, 62: 3, 3: 1, 4: 1, 5: 2, 6: 3, 7: 2, 8: 2, 9: 3, 10: 2, 11: 1, 12: 2, 13: 1, 14: 3, 18: 2, 21: 1, 22: 1, 23: 2, 26: 2, 27: 2, 28: 2, 29: 1, 30: 1,
             39: 2, 40: 2, 41: 2, 42: 2, 43: 1, 44: 1, 46: 1, 47: 2, 48: 3, 49: 4, 50: 2, 51: 0, 58: 1, 52: 0, 53: 4, 54: 0, 55: 2, 56: 1, 57: 1, 60: 0, 61: 1, 2: 1}

    def prim(self, p):
        """The primitives. The last argument is V, and the ones before it are on the stack"""
        im, st = self.im, self.st
        n = self.TAKES.get(p)
        if n is None:
            raise Mistake('READ')
        args = st[len(st) - (n - 1):] + [self.V] if n > 1 else [self.V]
        if n > 1:
            del st[len(st) - (n - 1):]
        x, y, z = (args + [0, 0])[:3]
        if p == 50:                                     # one process stands still, and another goes on
            if len(st) + 1 - self.bot >= 100:
                st.append(x); self.spill(); st.pop()
            return self.goon(x, y)
        if p == 58:                                     # a text, run like a line that was typed
            return self.line(self.text(x).decode('latin1'))

        def number(v):
            if not v & 1:
                raise Mistake('NUMBER')
            return signed(v)
        if p == 2:                                      # hash: its bits, as a number
            v = x & 0x7FFF | 1
        elif p == 3:                                    # class
            v = im.getglobal(self.cls(x))
        elif p == 4:                                    # how many fields or characters
            v = odd(0 if x & 1 else self.size(x))
        elif p in (5, 6):                               # one of them, and putting one
            if x & 1 or not y & 1 or not 1 <= signed(y) <= self.size(x):
                raise Mistake('PLACE')
            v = self.get(x, signed(y)) if p == 5 else (self.put(x, signed(y), z), z)[1]
        elif p == 7:                                    # class, #name: does it understand it?
            name = im.name_at(y)                        # (no message begins with a capital: that is the name of a global)
            m = 0 if 'A' <= name[:1] <= 'Z' else self.lookup(self.r(x + 6) >> 1, im.selector(name), True)
            v = self.boolean(m)
            if m:
                self.mem[METHOD] = self.mem[m]; self.mem[TEXTPOS:TEXTPOS + 3] = self.mem[m + 3:m + 6]
        elif p in (8, 9):                               # send it
            s = im.selector(im.name_at(y))
            st.append(x)
            if p == 9:
                self.V = z
            else:
                self.V = st.pop()
            return self.send(s, p - 8)
        elif p == 10:                                   # class, count: a new object
            if number(y) < 0:
                raise Mistake('PLACE')
            v = self.make(self.r(x + 6) >> 1, signed(y))
        elif p == 11:                                   # send a character to the screen, by its number
            self.out.append(chr(number(x) & 255)); v = x
        elif p == 12:                                   # an error
            e = Stop(self.text(y).decode('latin1')); e.at = self.data(y), y
            raise e
        elif p == 13:                                   # the class with this number
            v = im.getglobal(x >> 1 & 255)
        elif p == 14:                                   # the class's object, its name, the class above: enter it. Its number is in the object
            g = im.r(y - 2)
            if not g:
                g = im.globl(im.name_at(y))
            sup = self.r(z + 6) >> 1
            self.mem[SUPER * 256 + g] = sup; self.mem[KIND * 256 + g] = self.mem[KIND * 256 + sup]
            im.setglobal(g, x)
            v = odd(g)
            im.super[g], im.names[g] = sup, im.name_at(y)
            self.cache.clear()
        elif p == 18:                                   # class, text: compile a method
            c = self.r(x + 6) >> 1
            im.vars = {k: self.classvars(k) for k in im.names}
            im.method(c, self.text(y).decode('latin1'))
            self.cache.clear()
            v = x
        elif p == 21:
            v = odd((x & 255) >> 1)
        elif p == 22:
            v = CHARS * 256 + (number(x) & 127) * 2
        elif p == 23:                                   # a number as a text, to a base
            a, b, s = signed(x), signed(y), ''
            m = abs(a)
            while True:
                s = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ'[m % b] + s; m //= b
                if not m:
                    break
            v = self.string(('-' + s if a < 0 else s).encode())
        elif p == 26:                                   # two texts in one
            v = self.string(self.bytes(x) + self.bytes(y))
        elif p == 27:                                   # the same text?
            v = self.boolean(self.isbytes(y) and self.text(x) == self.text(y))
        elif p == 28:                                   # before it in the dictionary?
            v = self.boolean(self.text(x) < self.text(y))
        elif p == 29:                                   # a text's hash
            v = odd(sum(self.text(x)) & 0xFF)
        elif p == 30:                                   # it must be a number
            number(x); v = x
        elif p == 39:
            v = x & y | 1
        elif p == 40:
            v = x | y | 1
        elif p == 41:
            v = x ^ y | 1
        elif p == 42:                                   # shift: up, or down if below 0
            s = signed(y)
            v = odd((x >> 1) << min(s, 16) if s >= 0 else (x >> 1) >> min(-s, 16))
        elif p == 43:                                   # a text's symbol
            v = im.symbol(self.text(x).decode('latin1'))
        elif p == 44:                                   # show a text
            self.out.append(self.text(x).decode('latin1')); v = x
        elif p == 46:                                   # a copy of a text, as a String
            v = self.string(self.bytes(x))
        elif p == 47:                                   # a byte of RAM
            v = odd(self.peek(x >> 1 & 255, y >> 1 & 255))
        elif p == 48:                                   # and putting one there
            if x >> 1 & 255 == 254:
                assert y >> 1 & 255 in (111, 17)
                if y >> 1 & 255 == 17:
                    self.tick = z >> 1 & 255
                else:
                    self.trouble = z >> 1 & 255
            else:
                self.mem[(x >> 1 & 255) << 8 | y >> 1 & 255] = z >> 1 & 255
            v = x
        elif p == 59:                                   # a, i, b, j, n: n bytes of the text a, from i on, go into b, from j on
            i, j, n = y >> 1, args[3] >> 1, args[4] >> 1
            assert self.isbytes(x) and self.isbytes(z) and i + n <= self.size(x) and j + n <= self.size(z), 'the library copies too much'
            a, b = self.data(x), self.data(z)
            self.mem[b + j:b + j + n] = self.mem[a + i:a + i + n]; v = x
        elif p == 62:                                   # a, i, c: where is the next byte c in a, from i on? None: how many bytes a has
            i = self.bytes(x).find(z >> 1 & 255, y >> 1)
            v = odd(i if i >= 0 else self.size(x))
        elif p == 49:                                   # where, file, sector, how: a sector from the card, or to it
            self.sector(x, y >> 1 & 255, z >> 1 & 255, args[3] >> 1 & 255); v = x
        elif p == 51:                                   # everything ready for saving
            im.ready(); v = x
        elif p == 52:                                   # a key
            v = odd((self.kbuf or self.keys).pop(0))
        elif p == 54:
            raise Prompt
        elif p == 55:                                   # whose method is at this address?
            v = self.who((x >> 1 & 255) << 8 | y >> 1 & 255)
        elif p == 56:                                   # the global with this name
            g = im.r(x - 2)
            v = im.getglobal(g) if g else 0
        elif p == 57:                                   # memory is what is in this file
            raise Load(x >> 1 & 255)
        elif p == 53:                                   # a block and three things
            st += args[:3]; self.V = args[3]
            if self.r(x + 6) != odd(3):
                raise Mistake('COUNT')
            st.append(self.V)
            return self.enter(self.r(x + 2))
        elif p == 60:                                   # a random number to begin with, and the next one
            v = odd(self.chance)
            self.chance = (self.chance + 128) & 0x3FFF
        elif p == 61:
            v = odd(((x >> 1) * 109 + 853) & 0x3FFF)
        self.V = v

    def classvars(self, c):
        a = self.r(self.im.getglobal(c) + 10)
        return [self.bytes(self.r(a + 2 + 2 * i)).decode('latin1') for i in range(self.size(a))] if a else []


def name_at(self, at):
    return next(k for k, v in self.symbols.items() if v == at)


Image.name_at = name_at


class Session:
    """Lines typed at the prompt, one after the other"""
    def __init__(self, image, card=None):
        """card: with the library on it, if none is given. The library gets the message start, as at power-on"""
        self.im = image
        data = image.file()
        if not card:
            card = cardfile.Card(); card.format(); card.write(b'LIBRARY.IM', data, 'ST')
        image.card = card
        m = self.machine = Machine(image)
        m.st, m.ip = [0, 0], BACK + 2
        m.send('start', 0)
        self.said = self.go(m)

    def go(self, m):
        """Run, and what the screen shows then"""
        try:
            m.run()
        except Prompt:
            pass
        except Load as e:
            self.im.wake(e.args[0])
        except Stop as e:
            m.out.append('? ' + str(e) + '\r\n')
        self.im.setglobal(self.im.globals['Trap'], 0)
        return ''.join(m.out)

    def line(self, text):
        """What the screen shows for a line, behind the line itself"""
        m = self.machine = Machine(self.im)
        try:
            m.st, m.ip = [0, 0], BACK
            m.line(text)
        except Prompt:                                          # nothing, or only a remark
            return ''
        except Stop as e:
            return '? ' + str(e) + '\r\n'
        m.trouble = 0
        return self.go(m)


def library(*files, base=None):
    """An image with the library in it, and other files' classes if any are given. base: where memory begins, for tests with little of it"""
    im = Image()
    for f in (os.path.join(places.folder('smalltalk'), 'LIBRARY.ST'),) + files:
        im.load(open(f, encoding='latin1').read())
    im.seal(base)
    return im


def main():
    im = library()
    if len(sys.argv) > 1:
        s = Session(im)
        for line in sys.argv[1:]:
            print('> ' + line); print(s.line(line).replace('\r', ''), end='')
        return
    print('%d classes, %d methods, %d messages, %d names, %d globals. The longest method: %s' % (
        len(im.names), len(im.lengths), len(im.selectors), len(im.symbols), len(im.globals), max(im.lengths)))
    for k, v in im.used.most_common():
        print('  %-22s %6d bytes %5d' % (k, v, im.count[k]))
    print('  from $%04X to $%04X. Up to $%04X there are %d' % (START, im.free, END, END - im.free))


if __name__ == '__main__':
    main()
