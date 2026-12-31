#!/usr/bin/env python3
"""A reference model of a BASIC of whole numbers, made from its manual and not from machine code. tools/ref_basic.py
changes its numbers and adds to it, and is then the reference for the BASIC in ROM bank 1.

    import ref_basic_core
    out = ref_basic_core.run(keys, timed=(), have=None)

keys is what is typed, timed is (n, key) pairs pressed once n bytes have been printed, and the
result is every byte the terminal is sent, echo and all. The session ends when a key is needed
and none is left.

DONE:     steps 1 to 4, and from steps 5 and 6: XOR, SWAP, SQR, STRING$, LINE INPUT, TRON, TROFF.
NOT DONE: WHILE WEND, two-dimensional and string arrays, INSTR, &H, HEX$, DEF FN,
          RENUM, DELETE, AUTO, EDIT, error messages in words.

`have` is the set of keyword names the ROM has. A keyword not in it is not a keyword at all.
<= >= <> are always there. One thing that is not a keyword hangs on it: two-character names
are on only if the word NAME2 is in `have`: the ROM does not have them.

Choices that neither the manual nor the brief settles are marked CHOICE below.
"""

# ---- limits -------------------------------------------------------------------------------
STACK_FULL = 232                # one stack for GOSUB and FOR: nothing more goes on at this height
GOSUB_BYTES = 5
FOR_BYTES = 12
ARRAY_BYTES = 30000             # CHOICE: room for arrays; only DIM A(32767) should be relied on
LINE_MAX = 250                  # characters of a typed line
TEXT_MAX = 250                  # bytes of a line once crunched, not counting the 0 that ends it
FREE_BYTES = 30000              # FRE: the machine's own number differs, so tests must not print it
MAX_STATEMENTS = 200000         # the reference gives up: a test that does not end
MAX_OUTPUT = 200000

# ---- keywords -----------------------------------------------------------------------------
STATEMENTS = ('PRINT ? LET GOTO IF INPUT END REM RUN LIST NEW CLEAR GOSUB RETURN FOR NEXT DIM STOP CONT '
              'DATA READ RESTORE ON CLS LOCATE POKE PAUSE RANDOMIZE LINE SWAP TRON TROFF').split()
OTHER_WORDS = 'THEN TO STEP ELSE AND OR XOR NOT MOD'.split()
FUNCTIONS = 'ABS SGN RND LEN ASC CHR$ LEFT$ RIGHT$ MID$ STR$ VAL INKEY$ PEEK FRE SQR STRING$ TAB( SPC('.split()
RELATIONS = ['<=', '>=', '<>']
ALL_KEYWORDS = STATEMENTS + OTHER_WORDS + FUNCTIONS + RELATIONS
# Step 5 and 6 words not modelled yet. They are not keywords here until they are.
NOT_DONE = 'WHILE WEND INSTR HEX$ DEF FN RENUM DELETE AUTO EDIT'.split()
WORDS = set(STATEMENTS + OTHER_WORDS)       # listed with spaces round them

PREC = {'XOR': 1, 'OR': 2, 'AND': 3, '=': 5, '<>': 5, '<': 5, '>': 5, '<=': 5, '>=': 5,
        '+': 6, '-': 6, 'MOD': 7, '*': 8, '/': 8}
NOT_LEVEL = 4


class Made(bytes):
    """A string that an expression has made. page says which of the eight pages it is in."""


class BasicError(Exception):
    def __init__(self, code):
        super().__init__(code)
        self.code = code


class Break(Exception):
    """Ctrl-C seen at a look, or while INPUT waits."""
    def __init__(self, in_input=False):
        super().__init__()
        self.in_input = in_input


class EndOfKeys(Exception):
    pass


class Halt(Exception):
    """END, NEW, STOP and running off the end."""
    def __init__(self, stopped=False):
        super().__init__()
        self.stopped = stopped


class RefLimit(Exception):
    """The reference gave up: the session does not end."""


def s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def is_letter(t):
    return t is not None and t[0] == 'c' and 'A' <= t[1] <= 'Z'


# ---- tokens: ('k', name) ('n', 0..65535) ('s', bytes, closed) ('c', char) ('t', bytes) ----

def tokenise(line, keywords):
    """line is bytes of printable characters. CHOICE: a keyword or a number must be typed
    without spaces inside it: GO TO is not GOTO, and 1 2 is two numbers."""
    text = line.decode('latin-1')
    upper = ''.join(c.upper() if 'a' <= c <= 'z' else c for c in text)
    by_length = sorted(keywords, key=len, reverse=True)
    toks, i, n = [], 0, len(text)
    while i < n:
        c = upper[i]
        if c == ' ':
            i += 1
            continue
        if c == '"':
            j = text.find('"', i + 1)
            closed = j >= 0
            if not closed:
                j = n
            toks.append(('s', text[i + 1:j].encode('latin-1'), closed))
            i = j + 1
            continue
        kw = next((k for k in by_length if upper.startswith(k, i)), None)
        if kw:
            i += len(kw)
            toks.append(('k', 'PRINT' if kw == '?' else kw))
            if kw in ('REM', 'DATA'):
                rest = text[i:].lstrip(' ')
                if rest:
                    toks.append(('t', rest.encode('latin-1')))
                break
            continue
        if '0' <= c <= '9':
            j = i
            while j < n and '0' <= text[j] <= '9':
                j += 1
            toks.append(('n', int(text[i:j]) & 0xFFFF))
            i = j
            continue
        toks.append(('c', c))
        i += 1
    return toks


def crunched_size(toks):
    """How many bytes the machine needs for a line's text: a token or a plain character is one,
    a number three, a string its length and two, and the text after REM or DATA its length."""
    size = 0
    for t in toks:
        if t[0] == 'n':
            size += 3
        elif t[0] == 's':
            size += 2 + len(t[1])
        elif t[0] == 't':
            size += len(t[1])
        else:
            size += 1                       # (a two-character relation is one token)
    return size


def list_text(toks):
    """What follows the line number: the space after it too, unless the line starts with a colon."""
    out, owed = '', True          # owed: a space is wanted before whatever comes next
    for t in toks:
        word = t[0] == 'k' and t[1] in WORDS
        if t[0] == 'n':
            text = str(t[1])
        elif t[0] == 's':
            text = '"' + t[1].decode('latin-1') + '"'     # closed, even if it was typed open
        elif t[0] == 't':
            text = t[1].decode('latin-1')
        else:
            text = t[1]
        space = owed and not text.startswith(':')
        if space:
            out += ' '
        if word and not space and out and out[-1] not in ' :':
            out += ' '
        out += text
        owed = word
    return out.encode('latin-1')


def parse_number(field):
    """A number field of INPUT or DATA. None if it is not a number."""
    s = field.strip(b' ')
    if not s:
        return 0
    minus = s[:1] == b'-'
    if minus:
        s = s[1:]
    if not s or not s.isdigit():
        return None
    v = int(s) & 0xFFFF
    return s16(-v if minus else v)


def take_field(data, at, string):
    """The field of data that starts at `at`: (field, start of the next one or None)."""
    if string:
        while at < len(data) and data[at:at + 1] == b' ':
            at += 1
        if data[at:at + 1] == b'"':
            j = data.find(b'"', at + 1)
            if j < 0:
                return data[at + 1:], None
            comma = data.find(b',', j + 1)          # CHOICE: junk after the quote is dropped
            return data[at + 1:j], (comma + 1 if comma >= 0 else None)
    comma = data.find(b',', at)
    if comma < 0:
        return data[at:], None
    return data[at:comma], comma + 1


class Session:
    # How a line is crunched and listed, and how INPUT and DATA read a number: a model of
    # tools/ref_basic.py puts its own here.
    tokenise = staticmethod(tokenise)
    crunched_size = staticmethod(crunched_size)
    list_text = staticmethod(list_text)
    parse_number = staticmethod(parse_number)

    def __init__(self, keys, timed=(), have=None):
        self.keys = bytes(keys)
        self.key_at = 0
        self.timed = [(n, bytes([k]) if isinstance(k, int) else bytes(k)) for n, k in timed]
        self.timed_at = 0
        self.pending = []           # pressed keys due and not yet looked at
        self.typeahead = []         # pressed keys looked at and not yet read
        self.keywords = [k for k in ALL_KEYWORDS if have is None or k in have or k in RELATIONS]
        self.two = have is None or 'NAME2' in have
        self.used = set()           # keywords met in command lines (for the test runner)
        self.lines_seen = []        # token lists of command lines (for the test runner)
        self.out = bytearray()
        self.col = 0
        self.prog = {}              # line number -> tokens
        self.rnd = 1
        self.memory = {}
        self.tron = False
        self.statements = 0
        self.line = None            # line being run, None for a direct line
        self.toks = []
        self.pos = 0
        self.start = (None, 0)      # where the statement being run began
        self.direct = []
        self.clear()

    def clear(self):
        self.vars = {}
        self.strs = {}
        self.arrays = {}
        self.stack = []             # ('G', (line, pos)) or ('F', name, limit, step, (line, pos))
        self.data_at = None         # (line number, token index, offset) of the next value
        self.cont = None

    # ---- the terminal ---------------------------------------------------------------------
    def emit(self, b):
        for c in b:
            self.out.append(c)
            if c == 13:
                self.col = 0
            elif c != 10:
                self.col = (self.col + 1) & 255
        if len(self.out) > MAX_OUTPUT:
            raise RefLimit('too much output')

    def fresh(self):
        if self.col:
            self.emit(b'\r\n')

    def press(self):
        while self.timed_at < len(self.timed) and len(self.out) >= self.timed[self.timed_at][0]:
            self.pending.extend(self.timed[self.timed_at][1])
            self.timed_at += 1

    def look(self):
        self.press()
        while self.pending:
            k = self.pending.pop(0)
            if k == 3:
                raise Break()
            self.typeahead.append(k)

    def next_key(self):
        """The next key of the input stream, or None."""
        if self.typeahead:
            return self.typeahead.pop(0)
        if self.key_at < len(self.keys):
            self.key_at += 1
            return self.keys[self.key_at - 1]
        return None

    def wait_key(self):
        if self.typeahead:
            return self.typeahead.pop(0)
        self.press()
        if self.pending:
            return self.pending.pop(0)
        k = self.next_key()
        if k is None:
            raise EndOfKeys()
        return k

    def read_line(self):
        """A line, or None for Ctrl-C."""
        buf = bytearray()
        quoted = False                  # inside quotes: flips at every " typed or taken back
        while True:
            k = self.wait_key()
            if 32 <= k <= 126:
                if len(buf) < LINE_MAX:
                    if k == 34:
                        quoted = not quoted
                    elif not quoted and 97 <= k <= 122:
                        k -= 32
                    buf.append(k)
                    self.emit(bytes([k]))
            elif k in (8, 127):
                if buf:
                    if buf.pop() == 34:
                        quoted = not quoted
                    self.emit(b'\x08 \x08')
            elif k == 13:
                self.emit(b'\r\n')
                return bytes(buf)
            elif k == 3:
                self.emit(b'\r\n')
                return None

    # ---- the session ----------------------------------------------------------------------
    def session(self):
        self.emit(b'OK\r\n')
        try:
            while True:
                line = self.read_line()
                if line is not None:
                    self.command(line)
        except EndOfKeys:
            pass
        return bytes(self.out)

    def command(self, line):
        s = line.lstrip(b' ')
        if not s:
            return
        number = None
        j = 0
        while j < len(s) and 48 <= s[j] <= 57:
            j += 1
        if j:
            number = int(s[:j]) & 0xFFFF
            s = s[j:]
        toks = self.tokenise(s, self.keywords)
        spelled = self.tokenise(s, [k for k in self.keywords if k != '?'])
        self.used.update(t[1] for t in toks if t[0] == 'k')
        if toks != spelled:
            self.used.add('?')
        self.lines_seen.append(toks)
        if self.crunched_size(toks) > TEXT_MAX:          # too long once crunched: not stored, not run
            self.line = None
            self.cont = None
            self.report(b'?OM ERROR')
            return
        if number is not None:
            if toks:
                self.prog[number] = toks
            else:
                self.prog.pop(number, None)     # CHOICE: no such line: nothing is said
            self.clear()
            return
        # Every GOSUB and FOR is forgotten, unless a stopped program is waiting for CONT.
        if self.cont is None:
            self.stack = []
        self.direct = toks
        self.line, self.toks, self.pos = None, toks, 0
        try:
            self.execute()
        except BasicError as e:
            self.report(b'?' + e.code.encode() + b' ERROR')
            if e.code == 'TM':
                self.used.add('LEN')            # only a build with strings checks types
            self.cont = None
        except Break as e:
            if e.in_input:
                self.cont = None
            elif self.line is not None:
                self.cont = (self.start, 'start')
            self.report(b'BREAK')
        except Halt as h:
            if h.stopped:
                self.report(b'BREAK')
            else:
                self.fresh()
                self.emit(b'OK\r\n')

    def report(self, what):
        self.fresh()
        self.emit(what)
        if self.line is not None:
            self.emit(b' IN %d' % self.line)
        self.emit(b'\r\n')
        self.emit(b'OK\r\n')

    # ---- running --------------------------------------------------------------------------
    def peek(self):
        return self.toks[self.pos] if self.pos < len(self.toks) else None

    def take(self):
        t = self.peek()
        self.pos += 1
        return t

    def accept(self, t):
        if self.peek() == t:
            self.pos += 1
            return True
        return False

    def expect(self, t):
        if not self.accept(t):
            raise BasicError('SN')

    def at_end(self):
        return self.peek() in (None, ('c', ':'), ('k', 'ELSE'))

    def need_end(self):
        if not self.at_end():
            raise BasicError('SN')

    def set_place(self, place):
        line, pos = place
        self.line = line
        self.toks = self.direct if line is None else self.prog[line]
        self.pos = pos

    def enter(self, line):
        """Start a program line."""
        self.set_place((line, 0))
        if self.tron:
            self.emit(b'[%d]' % line)

    def jump(self, number):
        number &= 0xFFFF
        if number not in self.prog:
            raise BasicError('UL')
        self.enter(number)
        return 'start'

    def next_line(self):
        if self.line is None:
            raise Halt()
        later = [n for n in self.prog if n > self.line]
        if not later:
            raise Halt()
        self.enter(min(later))

    def execute(self):
        mode = 'start'
        while True:
            t = self.peek()
            if t is None:
                self.next_line()
                mode = 'start'
            elif t == ('c', ':'):
                self.pos += 1
                mode = 'start'
            elif t == ('k', 'ELSE'):            # CHOICE: ELSE reached, with or without IF
                self.pos = len(self.toks)
            elif mode == 'end':
                raise BasicError('SN')
            else:
                self.statements += 1
                if self.statements > MAX_STATEMENTS:
                    raise RefLimit('too many statements')
                self.start = (self.line, self.pos)
                self.look()
                mode = self.statement() or 'end'

    def statement(self):
        t = self.peek()
        if is_letter(t):
            return self.st_let()
        if t[0] != 'k' or t[1] not in STATEMENTS:
            raise BasicError('SN')
        self.pos += 1
        return getattr(self, 'st_' + t[1].lower())()

    # ---- names ----------------------------------------------------------------------------
    def name(self):
        """A name, without $ or (."""
        t = self.take()
        if not is_letter(t):
            raise BasicError('SN')
        name = t[1]
        if self.two:
            t = self.peek()
            if is_letter(t):
                name += t[1]
                self.pos += 1
                self.used.add('NAME2')
            elif t is not None and t[0] == 'n' and t[1] < 10:
                name += str(t[1])
                self.pos += 1
                self.used.add('NAME2')
            t = self.peek()
            if is_letter(t) or (t is not None and t[0] == 'n'):
                raise BasicError('SN')
        return name

    def target(self):
        """Something that can be given a value: (kind, key). kind is 'n', '$' or 'a'."""
        name = self.name()
        if self.accept(('c', '$')):
            if self.peek() == ('c', '('):
                raise BasicError('SN')          # string arrays are step 5
            return ('$', name)
        if self.accept(('c', '(')):
            i = self.number()
            self.expect(('c', ')'))
            return ('a', (name, self.element(name, i)))
        return ('n', name)

    def element(self, name, i):
        if name not in self.arrays:
            self.make_array(name, 10)
        if not 0 <= i < len(self.arrays[name]):
            raise BasicError('BS')
        return i

    def make_array(self, name, top):
        if sum(len(a) for a in self.arrays.values()) * 2 + (top + 1) * 2 > ARRAY_BYTES:
            raise BasicError('OM')
        self.arrays[name] = [0] * (top + 1)

    def get(self, target):
        kind, key = target
        if kind == 'n':
            return self.vars.get(key, 0)
        if kind == '$':
            return self.strs.get(key, b'')
        return self.arrays[key[0]][key[1]]

    def put(self, target, value):
        kind, key = target
        if (kind == '$') != isinstance(value, bytes):
            raise BasicError('TM')
        if kind == 'n':
            self.vars[key] = value
        elif kind == '$':
            self.strs[key] = value
        else:
            self.arrays[key[0]][key[1]] = value

    # ---- expressions ----------------------------------------------------------------------
    def number(self, level=1):
        v = self.expr(level)
        if isinstance(v, bytes):
            raise BasicError('TM')
        return v

    def string(self):
        v = self.expr()
        if not isinstance(v, bytes):
            raise BasicError('TM')
        return v

    pages = 0       # how many of the eight pages for strings being made are in use
    depth = 0       # how deep in expr() we are: an expression starts with no page in use

    def make(self, s):
        """A new string, in the next of the eight pages. Error OM if there is no ninth."""
        if self.pages == 8:
            raise BasicError('OM')
        if len(s) > 255:
            raise BasicError('LS')
        made = Made(s)
        made.page = self.pages
        self.pages += 1
        return made

    def operator(self):
        t = self.peek()
        if t is not None and t[0] in 'kc' and t[1] in PREC:
            return t[1]
        return None

    def expr(self, level=1):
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
        if PREC[op] == 5:
            r = {'=': a == b, '<>': a != b, '<': a < b, '>': a > b, '<=': a <= b, '>=': a >= b}[op]
            return -1 if r else 0
        if isinstance(a, bytes):
            if op != '+':
                raise BasicError('TM')
            if isinstance(a, Made):         # the answer is made in the left side's own page,
                self.pages = a.page         #   and every page after it is free again
            return self.make(a + b)
        if op in ('/', 'MOD'):
            if b == 0:
                raise BasicError('/0')
            q = abs(a) // abs(b)
            if (a < 0) != (b < 0):
                q = -q
            return s16(q if op == '/' else a - q * b)
        if op == '+':
            return s16(a + b)
        if op == '-':
            return s16(a - b)
        if op == '*':
            return s16(a * b)
        if op == 'AND':
            return s16(a & b)
        if op == 'OR':
            return s16(a | b)
        return s16(a ^ b)

    def operand(self):
        t = self.peek()
        if t is None:
            raise BasicError('SN')
        if is_letter(t):
            v = self.get(self.target())
            return bytes(v) if isinstance(v, bytes) else v     # (a variable's string is not in the eight pages)
        self.pos += 1
        if t[0] == 'n':
            return s16(t[1])
        if t[0] == 's':
            return t[1]
        if t == ('c', '('):
            v = self.expr()
            self.expect(('c', ')'))
            return v
        if t == ('c', '-'):
            v = self.operand()
            if isinstance(v, bytes):
                raise BasicError('TM')
            return s16(-v)
        if t == ('k', 'NOT'):
            return s16(~self.number(NOT_LEVEL + 1))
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
        # The last thing must be of the right kind, then there must be the right number of
        # things, then LEFT$, RIGHT$ and MID$ must have a string first and numbers after it.
        wants_string = f in ('LEN', 'ASC', 'VAL')
        if isinstance(args[-1], bytes) != wants_string:
            raise BasicError('TM')
        counts = {'LEFT$': (2,), 'RIGHT$': (2,), 'MID$': (2, 3), 'STRING$': (2,)}.get(f, (1,))
        if len(args) not in counts:
            raise BasicError('SN')
        if f in ('LEFT$', 'RIGHT$', 'MID$'):
            if not isinstance(args[0], bytes) or any(isinstance(x, bytes) for x in args[1:]):
                raise BasicError('TM')
        if f in ('LEN', 'ASC', 'VAL', 'LEFT$', 'RIGHT$', 'MID$'):
            s = args[0]
            n = args[1] if len(args) > 1 else None
            m = args[2] if len(args) > 2 else None
            if f == 'LEN':
                return len(s)
            if f == 'ASC':
                if not s:
                    raise BasicError('FC')
                return s[0]
            if f == 'VAL':
                i = 0
                while s[i:i + 1] == b' ':
                    i += 1
                minus = s[i:i + 1] == b'-'
                i += minus
                v = 0
                while s[i:i + 1].isdigit():
                    v = v * 10 + s[i] - 48
                    i += 1
                return s16(-v if minus else v)
            if f == 'LEFT$':
                return self.make(s[:max(n, 0)])
            if f == 'RIGHT$':
                return self.make(s[len(s) - min(max(n, 0), len(s)):])
            if n < 1:
                raise BasicError('FC')
            rest = s[n - 1:]
            return self.make(rest if m is None else rest[:max(m, 0)])   # CHOICE: m < 1: empty
        if f == 'STRING$':
            if isinstance(args[0], bytes):
                raise BasicError('TM')
            if not 0 <= args[0] <= 255:
                raise BasicError('FC')
            return self.make(bytes([args[1] & 255]) * args[0])
        v = args[0]
        if f == 'ABS':
            return s16(abs(v))
        if f == 'SGN':
            return (v > 0) - (v < 0)
        if f == 'RND':
            if v < 1:
                raise BasicError('FC')
            x = self.rnd
            x = (x ^ (x << 7)) & 0xFFFF
            x ^= x >> 9
            x = (x ^ (x << 8)) & 0xFFFF
            self.rnd = x
            return x % v + 1
        if f == 'CHR$':
            return self.make(bytes([v & 255]))
        if f == 'STR$':
            return self.make(b'%s%d' % (b'-' if v < 0 else b' ', abs(v)))
        if f == 'PEEK':
            return self.memory.get(v & 0xFFFF, 0)
        if f == 'FRE':
            return FREE_BYTES
        if f == 'SQR':
            if v < 0:
                raise BasicError('FC')
            return int(v ** 0.5)
        raise BasicError('SN')

    # ---- statements -----------------------------------------------------------------------
    def st_let(self):
        target = self.target()
        self.expect(('c', '='))
        self.put(target, self.expr())

    def spaces(self, n):
        for _ in range(n):
            self.emit(b' ')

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
                n = self.number() & 255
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
                    self.emit(b'%s%d ' % (b'-' if v < 0 else b' ', abs(v)))
        if newline:
            self.emit(b'\r\n')

    def st_goto(self):
        return self.jump(self.number())     # what follows is not looked at

    def height(self, stack):
        return sum(GOSUB_BYTES if e[0] == 'G' else FOR_BYTES for e in stack)

    def push(self, entry):
        if self.height(self.stack) >= STACK_FULL:
            raise BasicError('OM')
        self.stack.append(entry)

    def gosub(self, n):
        back = (self.line, self.pos)
        if (n & 0xFFFF) not in self.prog:
            raise BasicError('UL')
        self.push(('G', back))
        return self.jump(n)

    def st_gosub(self):
        return self.gosub(self.number())

    def st_return(self):
        while self.stack:
            e = self.stack.pop()
            if e[0] == 'G':
                self.set_place(e[1])
                return None
        raise BasicError('RG')

    def st_if(self):
        v = self.number()
        if self.accept(('k', 'GOTO')):
            if v:
                return self.st_goto()
        elif self.accept(('k', 'THEN')):
            if v:
                return self.branch()
        elif v:
            return 'start'          # no THEN: what follows is run as a statement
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

    def branch(self):
        """After THEN or ELSE: a line number, or statements."""
        t = self.peek()
        if t is not None and t[0] == 'n':
            return self.st_goto()
        return 'start'

    def st_for(self):
        start = self.pos
        name = self.name()
        if self.peek() == ('c', '('):
            self.pos = start
            self.target()                       # CHOICE: an element outside its array is BS first
            raise BasicError('SN')
        if self.peek() == ('c', '$'):
            raise BasicError('SN')
        self.expect(('c', '='))
        self.put(('n', name), self.number())
        self.expect(('k', 'TO'))
        limit = self.number()
        step = 1
        if self.accept(('k', 'STEP')):
            step = self.number()
        for i in range(len(self.stack) - 1, -1, -1):
            if self.stack[i][0] == 'G':
                break
            if self.stack[i][1] == name:
                del self.stack[i:]
                break
        self.push(('F', name, limit, step, (self.line, self.pos)))

    def st_next(self):
        while True:
            name = self.name() if is_letter(self.peek()) else None
            i = len(self.stack) - 1
            # CHOICE: NEXT does not look beyond the newest GOSUB
            while i >= 0 and self.stack[i][0] == 'F' and name is not None and self.stack[i][1] != name:
                i -= 1
            if i < 0 or self.stack[i][0] != 'F':
                raise BasicError('NF')
            del self.stack[i + 1:]
            _, var, limit, step, place = self.stack[i]
            full = self.vars.get(var, 0) + step
            v = s16(full)
            self.vars[var] = v
            if v == full and not (v > limit if step >= 0 else v < limit):
                self.set_place(place)
                return None
            self.stack.pop()
            if not self.accept(('c', ',')):
                return None
            if not is_letter(self.peek()):
                raise BasicError('SN')

    def input_prompt(self, question):
        t = self.peek()
        if t is not None and t[0] == 's':   # the prompt: a string expression that starts with a string
            v = self.expr()
            if not isinstance(v, bytes):
                raise BasicError('TM')
            self.emit(v)
            if not (self.accept(('c', ';')) or self.accept(('c', ','))):
                raise BasicError('SN')
        self.emit(question)

    def st_input(self, question=b'? ', raw=False):
        first = self.pos
        while True:
            self.pos = first
            self.input_prompt(question)
            if self.input_values(raw):
                return None
            self.emit(b'?REDO\r\n')

    def st_line(self):
        """LINE INPUT: nothing is printed after the prompt, and a string takes the whole line."""
        self.expect(('k', 'INPUT'))
        return self.st_input(b'', True)

    def input_line(self):
        line = self.read_line()
        if line is None:
            raise Break(in_input=True)
        return line

    def input_values(self, raw):
        line, at = self.input_line(), 0
        while True:
            target = self.target()
            if at is None:
                self.emit(b'?? ')
                line, at = self.input_line(), 0
            if raw and target[0] == '$':
                field, at = line[at:], None
            else:
                field, at = take_field(line, at, target[0] == '$')
            if target[0] != '$':
                field = self.parse_number(field)
                if field is None:
                    return False
            self.put(target, field)
            if not self.accept(('c', ',')):
                return True

    def st_end(self):
        raise Halt()

    def st_stop(self):
        if self.line is not None:       # CHOICE: a direct STOP leaves CONT as it was
            self.cont = ((self.line, self.pos), 'end')
        raise Halt(stopped=True)

    def st_cont(self):
        if self.cont is None:
            raise BasicError('CN')
        place, mode = self.cont
        self.set_place(place)
        return mode

    def st_rem(self):
        self.pos = len(self.toks)

    st_data = st_rem

    def st_run(self):
        n = None
        if not self.at_end():
            n = self.number()
        self.clear()
        if n is not None:
            return self.jump(n)
        if not self.prog:
            raise Halt()
        self.enter(min(self.prog))
        return 'start'

    def st_list(self):
        low, high = 0, 0xFFFF
        ranges = 'GOSUB' in self.keywords    # LIST with line numbers comes with step 2
        t = self.peek()
        if ranges and t is not None and t[0] == 'n':
            low = high = t[1]
            self.pos += 1
        if ranges and self.accept(('c', '-')):
            high = 0xFFFF
            t = self.peek()
            if t is not None and t[0] == 'n':
                high = t[1]
                self.pos += 1
        for n in sorted(self.prog):
            if low <= n <= high:
                self.look()
                self.emit(b'%d' % n + self.list_text(self.prog[n]) + b'\r\n')

    def st_new(self):
        self.prog = {}
        self.clear()
        self.line = None
        raise Halt()

    def st_clear(self):
        self.clear()

    def st_dim(self):
        while True:
            name = self.name()
            self.expect(('c', '('))
            top = self.number()
            self.expect(('c', ')'))
            if name in self.arrays:
                raise BasicError('DD')
            if top < 0:
                raise BasicError('FC')
            self.make_array(name, top)
            if not self.accept(('c', ',')):
                return None

    def data_fields(self):
        """Every DATA that READ can see, the first statement of its line: (line number, 0, text)."""
        for n in sorted(self.prog):
            toks = self.prog[n]
            if toks[0] == ('k', 'DATA'):
                text = toks[1][1] if len(toks) > 1 else b''
                yield n, 0, text                # CHOICE: an empty DATA holds one empty value

    def st_read(self):
        while True:
            target = self.target()
            found = None
            for n, i, text in self.data_fields():
                if self.data_at is None or (n, i) >= self.data_at[:2]:
                    at = self.data_at[2] if self.data_at and (n, i) == self.data_at[:2] else 0
                    if at is not None:
                        found = n, i, text, at
                        break
            if found is None:
                raise BasicError('OD')
            n, i, text, at = found
            field, after = take_field(text, at, target[0] == '$')
            self.data_at = (n, i, after)
            if target[0] != '$':
                field = self.parse_number(field)
                if field is None:
                    raise BasicError('SN')
            self.put(target, field)
            if not self.accept(('c', ',')):
                return None

    def st_restore(self):
        self.data_at = None

    def st_on(self):
        v = self.number()
        t = self.take()
        if t not in (('k', 'GOTO'), ('k', 'GOSUB')):
            raise BasicError('SN')
        lines = []
        while True:
            n = self.take()
            if n is None or n[0] != 'n':        # CHOICE: only plain numbers in the list
                raise BasicError('SN')
            lines.append(n[1])
            if not self.accept(('c', ',')):
                break
        if not 1 <= v <= len(lines):
            return None
        if t[1] == 'GOTO':
            return self.jump(lines[v - 1])
        return self.gosub(lines[v - 1])

    def st_cls(self):
        self.emit(b'\x1b[2J\x1b[H')
        self.col = 0

    def st_locate(self):
        row = self.number() & 0xFFFF            # CHOICE: each is sent as it is, as 0 to 65535
        self.emit(b'\x1b[%d;' % row)            # CHOICE: the row is sent before the rest is read
        self.expect(('c', ','))
        col = self.number() & 0xFFFF
        self.emit(b'%dH' % col)
        self.col = (col - 1) & 255

    def st_poke(self):
        address = self.number() & 0xFFFF
        self.expect(('c', ','))
        self.memory[address] = self.number() & 255

    def st_pause(self):
        if self.number() & 0xFFFF:
            self.look()                         # nothing is printed while it waits

    def st_randomize(self):
        # CHOICE: without n the machine's seed cannot be known; the reference uses 1
        self.rnd = (1 if self.at_end() else self.number() & 0xFFFF) or 1     # 0 would stick

    def st_swap(self):
        a = self.target()
        self.expect(('c', ','))
        b = self.target()
        if (a[0] == '$') != (b[0] == '$'):
            raise BasicError('TM')
        x, y = self.get(a), self.get(b)
        self.put(a, y)
        self.put(b, x)

    def st_tron(self):
        self.tron = True

    def st_troff(self):
        self.tron = False


def run(keys, timed=(), have=None):
    return Session(keys, timed, have).session()


if __name__ == '__main__':
    import sys
    sys.stdout.buffer.write(run(sys.stdin.buffer.read().replace(b'\n', b'\r')))
