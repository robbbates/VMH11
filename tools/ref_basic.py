#!/usr/bin/env python3
"""A reference model of the BASIC in ROM bank 1 (basic.asm).

    import ref_basic
    out = ref_basic.run(keys, timed=(), have=None)

It is in two files. tools/ref_basic_core.py has a BASIC of whole numbers: the statements, the strings, the listing, the
errors. This one changes its numbers and adds the rest, and everything that is not said here is as there. The numbers are tools/ref_fbmath.py's: four bytes, L H X E,
kept here as a tuple of the four. E = 0 is a whole number from -32768 to 32767, and any other
is decimal. docs/basic.md says what a program sees; here is what that comes to:

  + - *     two whole numbers give the whole answer, or, if it is too big to be whole, the
            decimal number nearest to it. Anything else: ref_fbmath's add, sub, mul.
  /         two whole numbers that divide exactly give the whole answer (-32768/-1 is the
            decimal 32768). Anything else: ref_fbmath's div, the nearest to the true answer.
  MOD AND OR XOR NOT
            work on whole numbers: MOD drops a fraction, and the others round down (-1.5 is
            -2). Anything outside -32768 to 32767 is then ?FC.
  ^         by squaring if the power is whole, else EXP(y LOG(x)): see power().
  INT SQR SIN COS TAN ATN LOG EXP
            ref_fbmath's, which fbmath.asm is held to byte for byte.
  RND       Microsoft's: see the function.
  = < > ...  compare the true values. True is -1, false is 0.
  -         a decimal number's sign turns over. -(-32768) is the decimal 32768.
  numbers typed in a line: digits alone, 0 to 65535, are kept as two bytes (and from
            32768 on they are decimal when used). Any other is kept as its four bytes and its
            text. LIST shows each as it was typed.
  INPUT, READ and VAL read a number as the crunch does, after a - or a + .
  A line number (GOTO, GOSUB, RUN, THEN), an address (PEEK, POKE) and PAUSE and RANDOMIZE
            take 0 to 65535, or -32768 to -1 for 32768 up.
  Every other number a statement or a function takes is made whole first, as MOD's are.
  GOSUB and FOR share a stack of 37 entries.
  Arrays and string variables share $B000 to $FDFF: an array takes 4 bytes an element and 4
            more, a string variable a page (256 bytes) when it is first given a value.
"""
from fractions import Fraction
import sys

import ref_basic_core
import ref_fbmath as F
from ref_basic_core import (BasicError, Break, EndOfKeys, Halt, Made, RefLimit, STATEMENTS,  # noqa: F401
                       OTHER_WORDS, FUNCTIONS, RELATIONS, ALL_KEYWORDS, NOT_DONE, WORDS, PREC,
                       NOT_LEVEL, LINE_MAX, TEXT_MAX, FREE_BYTES, MAX_STATEMENTS, MAX_OUTPUT,
                       is_letter, take_field, s16)

BANNER = b'VMH11 BASIC\r\n'
STACK_ENTRIES = 37              # GOSUB and FOR together
HEAP_TOP = 0xFE00               # arrays and string variables grow down from here, as far as the program
PROGRAM = 0x6500                # where the program starts: each line takes 4 bytes and its text
TMP_PAGES = 5                   # pages for strings being made
ZERO = F.ZERO


# ---- numbers ---------------------------------------------------------------------------------
def is_num(v):
    return isinstance(v, tuple)


def check(r):
    if r == 'OV':
        raise BasicError('OV')
    if r == 'DZ':
        raise BasicError('/0')
    if r == 'FC':
        raise BasicError('FC')
    return r


MATH = 'INT SIN COS TAN ATN LOG EXP'.split()     # the functions fbmath.asm does, after STRING$
FUNCTIONS = FUNCTIONS + MATH + ['INSTR']
OWN_WORDS = ['DEF', 'FN', 'GO TO', 'WHILE', 'WEND', 'INSTR']               # what else ref_basic_core's has not
WORDS = WORDS | {'DEF', 'GO TO', 'WHILE', 'WEND'}            # DEF is listed with spaces round it, and FN without
PREC = dict(PREC, **{'^': 9})                    # ^ is done before anything else, - in front too


def power(a, b):
    """a ^ b, as O_POW does it: by squaring if b is whole (or decimal with a whole value), else
    EXP(b LOG(a))."""
    y = F.mkwhole(b)
    if y[3] == 0:
        n = F.exact(y)
        base = check(F.div(F.ONE, a)) if n < 0 else a
        m, r = abs(n), F.ONE
        while True:
            if m & 1:
                r = check(F.mul(r, base))
            m >>= 1
            if not m:
                break
            base = check(F.mul(base, base))
        return F.mkwhole(r)
    x = F.exact(a)
    if x == 0:
        if F.exact(y) < 0:
            raise BasicError('/0')
        return ZERO
    if x < 0:
        raise BasicError('FC')
    return check(F.exp(check(F.mul(check(F.log(a)), y))))


def num(i):
    """The number i (an int, or a Fraction): whole if it can be, else the nearest decimal."""
    if i == int(i) and -32768 <= i <= 32767:
        return F.whole(int(i))
    return check(F.nearest(Fraction(i)))


def value(v):
    return F.exact(v)


def ival(v):
    """v as a whole number, -32768 to 32767, its fraction dropped. ?FC if it is outside."""
    r = F.toint(v)
    if r == 'FC':
        raise BasicError('FC')
    return F.exact(r)


def adr(v):
    """v as an address or a line number, 0 to 65535. -32768 to -1 stand for 32768 up."""
    if v[3] == 0:
        return v[0] | v[1] << 8
    if v[2] & 0x80:
        return ival(v) & 0xFFFF
    i = int(F.exact(v))
    if i >= 65536:
        raise BasicError('FC')
    return i


def text(v):
    """The digits PRINT and STR$ show for v, after its sign."""
    if v[3] == 0:
        return b'%d' % abs(F.exact(v))
    return F.numtxt(v)


def sign(v):
    return b'-' if F.exact(v) < 0 else b' '


def unsigned(n):
    """A typed number of digits alone, 0 to 65535."""
    return num(n)


# ---- tokens: as ref_basic_core's, and ('f', number, text) for any other typed number, and
#      ('n', d, 'raw') for a digit that is a name's second character ----
def fread_at(text_bytes, i):
    """(characters, the number) of the number that starts at i. ?OV if it is too big."""
    a, n, v = F.fread(text_bytes[i:])
    if v == 'OV':
        raise BasicError('OV')
    return n, v


def tokenise(line, keywords):
    text_ = line.decode('latin-1')
    upper = ''.join(c.upper() if 'a' <= c <= 'z' else c for c in text_)
    raw = upper.encode('latin-1')
    by_length = sorted(keywords, key=len, reverse=True)
    toks, i, n = [], 0, len(text_)
    nm = -1                     # where a name's next character would be: just after the last one
    while i < n:
        c = upper[i]
        if c == ' ':
            i += 1
            continue
        if c == '"':
            j = text_.find('"', i + 1)
            closed = j >= 0
            if not closed:
                j = n
            toks.append(('s', text_[i + 1:j].encode('latin-1'), closed))
            i = j + 1
            continue
        if '0' <= c <= '9' and len(toks) == nm:
            toks.append(('n', ord(c) - 48, 'raw'))
            nm = len(toks)
            i += 1
            continue
        if '0' <= c <= '9' or c == '.' and i + 1 < n and '0' <= upper[i + 1] <= '9':
            count, v = fread_at(raw, i)
            typed = raw[i:i + count]
            if typed.isdigit() and int(typed) <= 65535:
                toks.append(('n', int(typed)))
            else:
                toks.append(('f', v, typed))
            i += count
            continue
        if c == "'":                            # ' is :REM
            toks += [('c', ':'), ('k', 'REM')]
            rest = text_[i + 1:].lstrip(' ')
            if rest:
                toks.append(('t', rest.encode('latin-1')))
            break
        kw = next((k for k in by_length if upper.startswith(k, i)), None)
        if kw:
            i += len(kw)
            toks.append(('k', 'PRINT' if kw == '?' else kw))
            if kw in ('REM', 'DATA'):
                i = n - len(text_[i:].lstrip(' '))
                end, quoted = i, False
                while end < n and (quoted or text_[end] != ':' or kw == 'REM'):
                    quoted ^= text_[end] == '"'     # DATA's text ends at a colon that is not in quotes
                    end += 1
                if end > i:
                    toks.append(('t', text_[i:end].encode('latin-1')))
                i = end
            continue
        if 'A' <= c <= 'Z':
            nm = len(toks) + 1
        toks.append(('c', c))
        i += 1
    return toks


def crunched_size(toks):
    size = 0
    for t in toks:
        if t[0] == 'n':
            size += 1 if len(t) > 2 else 3
        elif t[0] == 'f':
            size += 6 + len(t[2])
        elif t[0] == 's':
            size += 2 + len(t[1])
        elif t[0] == 't':
            size += len(t[1])
        else:
            size += 1
    return size


def list_text(toks):
    out, owed = '', True
    for t in toks:
        word = t[0] == 'k' and t[1] in WORDS
        if t[0] == 'n':
            text_ = str(t[1])
        elif t[0] == 'f':
            text_ = t[2].decode('latin-1')
        elif t[0] == 's':
            text_ = '"' + t[1].decode('latin-1') + '"'
        elif t[0] == 't':
            text_ = t[1].decode('latin-1')
        else:
            text_ = t[1]
        space = owed and not text_.startswith(':')
        if space:
            out += ' '
        if word and not space and out and out[-1] not in ' :':
            out += ' '
        out += text_
        owed = word
    return out.encode('latin-1')


def parse(s):
    """A number as INPUT, READ and VAL read it (PARSEN): spaces, a - or a +, and the number.
    (the number, what is left), or None if a sign has no digits after it."""
    i = 0
    while s[i:i + 1] == b' ':
        i += 1
    minus = s[i:i + 1] == b'-'
    signed = minus or s[i:i + 1] == b'+'
    i += signed
    a, count, v = F.fread(s[i:])
    if a:                       # no digits
        if signed:
            return None
        v = ZERO
    if v == 'OV':
        raise BasicError('OV')
    if minus:
        v = negate(v)
    i += count
    while s[i:i + 1] == b' ':
        i += 1
    return v, s[i:]


def parse_number(field):
    """A number field of INPUT or DATA. None if it is not a number."""
    r = parse(field)
    if r is None or r[1]:
        return None
    return r[0]


def negate(v):
    if v[3]:
        return (v[0], v[1], v[2] ^ 0x80, v[3])
    return num(-F.exact(v))


class Session(ref_basic_core.Session):
    def __init__(self, keys, timed=(), have=None):
        super().__init__(keys, timed, have)
        self.keywords += [k for k in MATH + OWN_WORDS if have is None or k in have]

    def session(self):
        self.emit(BANNER)
        return super().session()

    def clear(self):
        super().clear()
        self.hb = HEAP_TOP
        self.paged = set()          # string variables that have their page
        self.reading = 0            # inside an expression's value: a string is not given a page
        self.sizes = {}             # an array's sizes, one for each dimension
        self.blocks = {}            # how many characters an element of an array of strings has room for
        self.fns = {}               # DEF FN: a name's (argument's name, the DEF's tokens, where its = is)

    def make(self, s):
        """A new string, in the next of the five pages at TMPPG (ref_basic_core has eight)."""
        if self.pages == TMP_PAGES:
            raise BasicError('OM')
        return super().make(s)

    tokenise = staticmethod(tokenise)
    crunched_size = staticmethod(crunched_size)
    list_text = staticmethod(list_text)
    parse_number = staticmethod(parse_number)

    def command(self, line):
        try:
            super().command(line)
        except BasicError as e:         # a number too big, met as the line is crunched:
            self.line = None            #   the line is not kept, and not run
            self.cont = None
            self.report(b'?' + e.code.encode() + b' ERROR')

    def jump(self, number):
        return super().jump(adr(number) if is_num(number) else number)

    # ---- names and variables --------------------------------------------------------------
    def name(self):
        """A name. A! is A; A% is a name of its own, a whole number: self.suffix says which came."""
        t = self.take()
        if not is_letter(t):
            raise BasicError('SN')
        n = t[1]
        while is_letter(self.peek()) or (self.peek() is not None and self.peek()[2:] == ('raw',)):
            n += str(self.take()[1])            # (any after the second do not count)
        n = n[:2]
        if len(n) > 1:
            self.used.add('NAME2')
        t = self.peek()
        if t is not None and t[0] == 'f':
            raise BasicError('SN')
        self.suffix = ''
        if t in (('c', '!'), ('c', '%')):
            self.pos += 1
            self.suffix = t[1]
            if t[1] == '%':
                n += '%'
        return n

    def target(self):
        start = self.pos
        n = self.name()
        if self.suffix and self.peek() != ('c', '('):
            return ('n', n)                     # (a $ after A! or A% is not part of it)
        if not self.suffix and self.toks[self.pos:self.pos + 2] == [('c', '$'), ('c', '(')]:
            self.pos += 2
            return ('$', (n + '$', self.element(n + '$', self.numbers())))
        if self.accept(('c', '(')):
            return ('a', (n, self.element(n, self.numbers())))
        self.pos = start
        t = super().target()
        if t[0] == '$' and not self.reading and t[1] not in self.paged:
            page = (self.hb >> 8) - 1          # the page below the arrays' bottom
            if page << 8 < self.floor():
                raise BasicError('OM')
            self.hb = page << 8
            self.paged.add(t[1])
        return t

    def numbers(self):
        """The numbers in an array's brackets, the closing one stepped over too."""
        args = [self.expr()]
        while self.accept(('c', ',')):
            args.append(self.expr())
        self.expect(('c', ')'))
        if any(isinstance(v, bytes) for v in args):
            raise BasicError('TM')
        return args

    def element(self, name, args):
        """Which of an array's elements the numbers in its brackets name. They are looked at from the
        last back to the first."""
        last = ival(args[-1])
        if name not in self.arrays:
            self.make_array(name, [11] * len(args))
        sizes = self.sizes[name]
        if len(sizes) != len(args):
            raise BasicError('BS')
        at = 0
        for size, v in zip(reversed(sizes), [last] + args[-2::-1]):
            i = v if isinstance(v, int) else ival(v)
            if not 0 <= i < size:
                raise BasicError('BS')
            at = at * size + i
        return at

    def st_dim(self):
        while True:
            name = self.name()
            if not self.suffix and self.accept(('c', '$')):
                name += '$'
            self.expect(('c', '('))
            args = self.numbers()
            ival(args[-1])
            if name in self.arrays:
                raise BasicError('DD')
            count, sizes = 1, []
            for v in reversed(args):
                top = ival(v)
                if top < 0:
                    raise BasicError('FC')
                sizes.insert(0, top + 1)
                count *= top + 1
                if count > 32767:
                    raise BasicError('OM')
            self.make_array(name, sizes)
            if not self.accept(('c', ',')):
                return None

    def peek(self):
        t = super().peek()
        return ('k', 'GOTO') if t == ('k', 'GO TO') else t

    def st_clear(self):
        self.clear()                            # CLEAR 1000: the number does nothing
        if self.peek() is not None and self.peek()[0] == 'n':
            self.pos += 1

    def statement(self):
        for word in ('WHILE', 'WEND'):
            if self.accept(('k', word)):
                return getattr(self, 'st_' + word.lower())()
        if self.peek() == ('k', 'DEF'):
            self.pos += 1
            return self.st_def()
        return super().statement()

    def st_def(self):
        """DEF FNA(X)=expression: the function is noted, and the expression is stepped over."""
        if self.line is None:
            raise BasicError('ID')              # (in a typed line it would be gone before FN came)
        self.expect(('k', 'FN'))
        name = self.name()
        if self.suffix:
            raise BasicError('SN')
        self.expect(('c', '('))
        arg = self.name()
        if self.suffix == '%':
            raise BasicError('SN')
        self.fns[name] = (arg, self.toks, self.pos, self.line)
        if self.peek() in (('c', '$'), ('c', '(')):
            raise BasicError('SN')              # the argument is a number's name
        self.expect(('c', ')'))
        self.expect(('c', '='))
        while self.peek() not in (None, ('c', ':'), ('k', 'ELSE')):
            self.pos += 1
        return None

    def call_fn(self):
        """FNA(n): the argument is n while the DEF's expression is worked out, and then as it was."""
        self.pos += 1
        name = self.name()
        if self.suffix or self.peek() != ('c', '('):
            raise BasicError('SN')
        if name not in self.fns:
            raise BasicError('UF')
        self.pos += 1
        v = self.expr()
        if isinstance(v, bytes):
            raise BasicError('TM')
        self.expect(('c', ')'))
        arg, toks, pos, line = self.fns[name]
        old = self.vars.get(arg, ZERO)
        self.vars[arg] = v
        here = self.toks, self.pos, self.line
        self.toks, self.pos = toks, pos + 2     # (after the argument's ) and =)
        self.line = line                        # an error in it names the DEF's line
        v = self.expr()
        if self.peek() not in (None, ('c', ':'), ('k', 'ELSE')):
            raise BasicError('SN')
        if isinstance(v, bytes):
            raise BasicError('TM')
        self.vars[arg] = old
        self.toks, self.pos, self.line = here
        return v

    def data_fields(self):
        """Every DATA that READ can see, wherever it stands in its line: (line number, token
        index, text). Its text runs to a colon that is not in quotes, or to the end of the line."""
        for n in sorted(self.prog):
            toks = self.prog[n]
            for i, t in enumerate(toks):
                if t == ('k', 'DATA'):
                    text = toks[i + 1][1] if toks[i + 1:] and toks[i + 1][0] == 't' else b''
                    yield n, i, text            # CHOICE: an empty DATA holds one empty value

    def st_data(self):
        """Nothing is done. What comes after its text, and a colon, is the next statement."""
        if self.peek() is not None and self.peek()[0] == 't':
            self.pos += 1

    def program_end(self):
        return PROGRAM + sum(crunched_size(toks) + 4 for toks in self.prog.values())

    def floor(self):
        """The start of the first page above the one the program ends in: the lowest an array may lie."""
        return (self.program_end() | 0xFF) + 1

    def make_array(self, name, sizes):
        """An array is four bytes, then the sizes if there are two or more, and the elements: four
        bytes each, or two for a % name. The sizes have the room of two elements for each comma."""
        elements = 1
        for size in sizes:
            elements *= size
            if elements > 32767:
                raise BasicError('OM')
        count = elements + 2 * (len(sizes) - 1)
        size = 4 * (count + 1)
        if name.endswith('%'):
            size = (2 * count + 6) & ~3     # (a multiple of 4)
        if count > 32767 or size > 0xFFFF or size > self.hb - self.floor():
            raise BasicError('OM')
        self.hb -= size
        if name.endswith('$'):
            self.hb &= ~0xFF                # (an array of strings starts at the start of a page)
        self.arrays[name] = [b'' if name.endswith('$') else ZERO] * elements
        self.sizes[name] = sizes

    def put(self, target, value):
        kind, key = target
        if kind == '$' and isinstance(key, tuple):      # an element of an array of strings
            if not isinstance(value, bytes):
                raise BasicError('TM')
            held = self.blocks.get(key, 0)              # its block holds so many characters
            if len(value) > held:
                held = next(n for n in (15, 31, 63, 127, 255) if n >= len(value))
                hb = (self.hb - 1 - held) & ~held       # (a block's address is a multiple of its size)
                if hb < self.floor():
                    raise BasicError('OM')
                self.hb = hb
                self.blocks[key] = held
            self.arrays[key[0]][key[1]] = value
            return
        name = key if kind == 'n' else key[0] if kind == 'a' else ''
        if name.endswith('%') and not isinstance(value, bytes):
            value = F.whole(ival(value))        # (the fraction dropped towards 0; ?FC if too big)
        super().put(target, value)

    def get(self, target):
        kind, key = target
        if kind == 'n':
            return self.vars.get(key, ZERO)
        if kind == '$' and isinstance(key, tuple):
            return self.arrays[key[0]][key[1]]
        return super().get(target)

    # ---- expressions ----------------------------------------------------------------------
    def operator(self):
        t = self.peek()
        if t is not None and t[0] in 'kc' and t[1] in PREC:
            return t[1]
        return None

    def expr(self, level=1):          # ref_basic_core's, with this PREC
        if self.depth == 0:
            self.pages = 0
        self.depth += 1
        try:
            left = self.operand()
            while True:
                op = self.operator()
                if op is None or PREC[op] < level:
                    return left
                self.pos += 1
                right = self.expr(PREC[op] + 1)
                left = self.apply(op, left, right)
        finally:
            self.depth -= 1

    def apply(self, op, a, b):
        if isinstance(a, bytes) != isinstance(b, bytes):
            raise BasicError('TM')
        if isinstance(a, bytes):
            if op == '^':
                raise BasicError('TM')
            r = super().apply(op, a, b)
            return F.whole(r) if isinstance(r, int) else r
        if op == '^':
            return power(a, b)
        if PREC[op] == 5:
            x, y = F.exact(a), F.exact(b)
            r = {'=': x == y, '<>': x != y, '<': x < y, '>': x > y, '<=': x <= y, '>=': x >= y}[op]
            return F.whole(-1 if r else 0)
        whole = a[3] == 0 and b[3] == 0
        if op in ('+', '-', '*'):
            if whole:
                x, y = F.exact(a), F.exact(b)
                return num(x + y if op == '+' else x - y if op == '-' else x * y)
            return check({'+': F.add, '-': F.sub, '*': F.mul}[op](a, b))
        if op == '/':
            if whole:
                x, y = F.exact(a), F.exact(b)
                if y == 0:
                    raise BasicError('/0')
                if x % y == 0:
                    return num(x // y)
            return check(F.div(a, b))
        if op != 'MOD':             # AND OR XOR round both sides down first
            a, b = F.fint(a), F.fint(b)
        y = ival(b)                 # MOD drops their fractions
        x = ival(a)
        if op == 'MOD':
            if y == 0:
                raise BasicError('/0')
            r = abs(x) % abs(y)
            return F.whole(-r if x < 0 else r)
        if op == 'AND':
            return F.whole(x & y)
        if op == 'OR':
            return F.whole(x | y)
        return F.whole(x ^ y)

    def operand(self):
        t = self.peek()
        if t is None:
            raise BasicError('SN')
        if t == ('k', 'FN'):
            return self.call_fn()
        if is_letter(t):
            self.reading += 1
            try:
                v = self.get(self.target())
            finally:
                self.reading -= 1
            return bytes(v) if isinstance(v, bytes) else v
        self.pos += 1
        if t[0] == 'n':
            return unsigned(t[1])
        if t[0] == 'f':
            return t[1]
        if t[0] == 's':
            return t[1]
        if t == ('c', '('):
            v = self.expr()
            self.expect(('c', ')'))
            return v
        if t == ('c', '+'):
            return self.operand()               # (a plus sign in front does nothing)
        if t == ('c', '-'):
            v = self.expr(PREC['^'])            # (-2^2 is -4)
            if isinstance(v, bytes):
                raise BasicError('TM')
            return negate(v)
        if t == ('k', 'NOT'):
            return F.whole(~ival(F.fint(self.number(NOT_LEVEL + 1))))
        if t[0] == 'k' and t[1] in FUNCTIONS:
            return self.function(t[1])
        raise BasicError('SN')

    def function(self, f):
        if f == 'INKEY$':
            self.look()
            k = self.next_key()
            return self.make(b'' if k is None else bytes([k]))
        if f in ('TAB(', 'SPC('):
            raise BasicError('SN')
        self.expect(('c', '('))
        args = [self.expr()]
        while self.accept(('c', ',')):
            args.append(self.expr())
        self.expect(('c', ')'))
        wants_string = f in ('LEN', 'ASC', 'VAL', 'INSTR')
        if isinstance(args[-1], bytes) != wants_string or f == 'INSTR' and len(args) == 1:
            raise BasicError('TM')
        counts = {'LEFT$': (2,), 'RIGHT$': (2,), 'MID$': (2, 3), 'STRING$': (2,), 'INSTR': (2, 3)}.get(f, (1,))
        if len(args) not in counts:
            raise BasicError('SN')
        if f in ('LEFT$', 'RIGHT$', 'MID$'):
            if not isinstance(args[0], bytes) or any(isinstance(x, bytes) for x in args[1:]):
                raise BasicError('TM')
            last = ival(args[-1])
            if len(args) == 3:
                start, count = ival(args[1]), last
            elif f == 'MID$':
                start, count = last, None
            else:
                count = last
            s = args[0]
            if f == 'LEFT$':
                return self.make(s[:max(count, 0)])
            if f == 'RIGHT$':
                return self.make(s[len(s) - min(max(count, 0), len(s)):])
            if start < 1:
                raise BasicError('FC')
            rest = s[start - 1:]
            return self.make(rest if count is None else rest[:max(count, 0)])
        if f == 'INSTR':
            first, a, b = args if len(args) == 3 else (F.whole(1), *args)
            if isinstance(first, bytes) or not isinstance(a, bytes):
                raise BasicError('TM')
            first = ival(first)
            if not 1 <= first <= 255:
                raise BasicError('FC')
            return F.whole(a.find(b, first - 1) + 1 if first <= len(a) else 0)
        if f == 'LEN':
            return F.whole(len(args[0]))
        if f == 'ASC':
            if not args[0]:
                raise BasicError('FC')
            return F.whole(args[0][0])
        if f == 'VAL':
            r = parse(args[0])
            return ZERO if r is None else r[0]
        if f == 'STRING$':
            if isinstance(args[0], bytes):
                raise BasicError('TM')
            code = ival(args[1])
            n = ival(args[0])
            if not 0 <= n <= 255:
                raise BasicError('FC')
            return self.make(bytes([code & 255]) * n)
        v = args[0]
        if f == 'ABS':
            return negate(v) if F.exact(v) < 0 else v
        if f == 'SGN':
            x = F.exact(v)
            return F.whole((x > 0) - (x < 0))
        if f == 'RND':                  # Microsoft's: see F_RND
            n = F.exact(v)
            if n < 0:
                self.rnd = adr(v) or 1
            if n != 0:
                x = self.rnd
                x = (x ^ (x << 7)) & 0xFFFF
                x ^= x >> 9
                x = (x ^ (x << 8)) & 0xFFFF
                self.rnd = x
            return F.nearest(Fraction(self.rnd, 65536))
        if f == 'CHR$':
            return self.make(bytes([ival(v) & 255]))
        if f == 'STR$':
            return self.make(sign(v) + text(v))
        if f == 'PEEK':
            return F.whole(self.memory.get(adr(v), 0))
        if f == 'FRE':          # what is left between the program and the arrays
            return num(self.hb - self.program_end())
        if f == 'SQR':
            return check(F.sqr(v))
        if f in MATH:
            r = {'INT': F.fint, 'SIN': F.sin, 'COS': F.cos, 'TAN': F.tan, 'ATN': F.atn,
                 'LOG': F.log, 'EXP': F.exp}[f](v)
            return check(r)
        raise BasicError('SN')

    # ---- statements -----------------------------------------------------------------------
    def st_print(self):
        newline = True
        while not self.at_end():
            t = self.peek()
            newline = True
            if t == ('c', ';'):
                self.pos += 1
                newline = False
            elif t == ('c', ','):
                self.pos += 1
                newline = False
                self.emit(b' ')
                while self.col % 14:
                    self.emit(b' ')
            elif t in (('k', 'TAB('), ('k', 'SPC(')):
                self.pos += 1
                n = ival(self.number()) & 255
                self.expect(('c', ')'))
                if t[1] == 'SPC(':
                    self.spaces(n)
                else:
                    while self.col < n - 1:
                        self.emit(b' ')
            else:
                v = self.expr()
                if isinstance(v, bytes):
                    self.emit(v)
                else:
                    self.emit(sign(v) + text(v) + b' ')
        if newline:
            self.emit(b'\r\n')

    def push(self, entry):
        if len(self.stack) >= STACK_ENTRIES:
            raise BasicError('OM')
        self.stack.append(entry)

    def gosub(self, n):
        back = (self.line, self.pos)
        self.push(('G', back))          # (the room is looked for before the line)
        return self.jump(n)

    def st_if(self):
        v = self.number()
        true = F.exact(v) != 0
        if self.accept(('k', 'GOTO')):
            if true:
                return self.st_goto()
        elif self.accept(('k', 'THEN')):
            if true:
                return self.branch()
        elif true:
            return 'start'
        depth = 0
        while self.pos < len(self.toks):
            t = self.take()
            if t == ('k', 'IF'):
                depth += 1
            elif t == ('k', 'ELSE'):
                if not depth:
                    return self.branch()
                depth -= 1
        return 'start'

    def st_for(self):
        start = self.pos
        name = self.name()
        if self.peek() == ('c', '(') or name.endswith('%'):
            self.pos = start
            self.target()
            raise BasicError('SN')
        if self.peek() == ('c', '$'):
            raise BasicError('SN')
        self.expect(('c', '='))
        self.put(('n', name), self.number())
        self.expect(('k', 'TO'))
        limit = self.number()
        step = F.whole(1)
        if self.accept(('k', 'STEP')):
            step = self.number()
        for i in range(len(self.stack) - 1, -1, -1):
            if self.stack[i][0] == 'G':
                break
            if self.stack[i][1] == name:
                del self.stack[i:]
                break
        self.push(('F', name, limit, step, (self.line, self.pos)))

    def st_while(self):
        """True: on the stack, for WEND to come back to. Not true: on after its own WEND."""
        start, start_line = self.pos - 1, self.line
        self.push(('W', None, (self.line, start)))
        for i in range(len(self.stack) - 2, -1, -1):
            if self.stack[i][0] == 'G':
                break
            if self.stack[i] == self.stack[-1]:     # it was left with GOTO, and is open still
                del self.stack[i + 1:]
                break
        if F.exact(self.number()) != 0:
            return None
        self.stack.pop()
        depth = 0
        later = [] if self.line is None else [n for n in sorted(self.prog) if n > self.line]
        while True:
            while self.pos < len(self.toks):
                t = self.take()
                if t == ('k', 'WHILE'):
                    depth += 1
                elif t == ('k', 'WEND'):
                    if not depth:
                        return None
                    depth -= 1
            if not later:
                self.set_place((start_line, start))      # (the error names the WHILE's line)
                raise BasicError('WE')
            self.set_place((later.pop(0), 0))

    def st_wend(self):
        while self.stack and self.stack[-1][0] != 'G':
            e = self.stack.pop()
            if e[0] == 'W':
                self.set_place(e[2])
                return 'start'
        raise BasicError('WE')

    def st_next(self):
        while True:
            name = self.name() if is_letter(self.peek()) else None
            i = len(self.stack) - 1
            while i >= 0 and (self.stack[i][0] == 'W'
                              or self.stack[i][0] == 'F' and name is not None and self.stack[i][1] != name):
                i -= 1
            if i < 0 or self.stack[i][0] != 'F':
                raise BasicError('NF')
            del self.stack[i + 1:]
            _, var, limit, step, place = self.stack[i]
            v = self.apply('+', self.vars.get(var, ZERO), step)
            self.vars[var] = v
            x, lim = F.exact(v), F.exact(limit)
            if not (x > lim if F.exact(step) >= 0 else x < lim):
                self.set_place(place)
                return None
            self.stack.pop()
            if not self.accept(('c', ',')):
                return None
            if not is_letter(self.peek()):
                raise BasicError('SN')

    def st_list(self):
        low, high = 0, 0xFFFF
        ranges = 'GOSUB' in self.keywords
        t = self.peek()
        if ranges and t is not None and t[0] == 'n' and len(t) == 2:
            low = high = t[1]
            self.pos += 1
        if ranges and self.accept(('c', '-')):
            high = 0xFFFF
            t = self.peek()
            if t is not None and t[0] == 'n' and len(t) == 2:
                high = t[1]
                self.pos += 1
        for n in sorted(self.prog):
            if low <= n <= high:
                self.look()
                self.emit(b'%d' % n + list_text(self.prog[n]) + b'\r\n')

    def st_on(self):
        v = ival(self.number())
        t = self.take()
        if t not in (('k', 'GOTO'), ('k', 'GOSUB')):
            raise BasicError('SN')
        lines = []
        while True:
            n = self.take()
            if n is None or n[0] != 'n' or len(n) > 2:
                raise BasicError('SN')
            lines.append(n[1])
            if not self.accept(('c', ',')):
                break
        if not 1 <= v <= len(lines):
            return None
        if t[1] == 'GOTO':
            return self.jump(lines[v - 1])
        return self.gosub(lines[v - 1])

    def st_locate(self):
        row = ival(self.number()) & 0xFFFF
        self.emit(b'\x1b[%d;' % row)
        self.expect(('c', ','))
        col = ival(self.number()) & 0xFFFF
        self.emit(b'%dH' % col)
        self.col = (col - 1) & 255

    def st_poke(self):
        address = adr(self.number())
        self.expect(('c', ','))
        self.memory[address] = ival(self.number()) & 255

    def st_pause(self):
        if adr(self.number()):
            self.look()

    def st_randomize(self):
        self.rnd = (1 if self.at_end() else adr(self.number())) or 1


def run(keys, timed=(), have=None):
    return Session(keys, timed, have).session()


if __name__ == '__main__':
    sys.stdout.buffer.write(run(sys.stdin.buffer.read().replace(b'\n', b'\r')))
