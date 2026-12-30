#!/usr/bin/env python3
"""As much of MACRO-10 as Microsoft's 6502 BASIC is written in.

In 1976 Microsoft had no 6502 to work on. They wrote BASIC on a PDP-10, with its own assembler, MACRO-10,
and a file of macros that made 6502 bytes of it. So m6502.asm is in no 6502 assembler's
language, and this reads it as it stands. tools/build_apple1.py uses it.

  <...>            a body, or a bracket in a sum: it may run over many lines
  IFE x,<...>      the body, if x is 0. IFN: if it is not. IF1, IF2: on pass 1, on pass 2
  DEFINE N (A),<>  a macro. %X in it is a new name every time
  REPEAT n,<...>
  NAME: NAME::     labels, of which six letters count. NAME=x and NAME==x: x may change later
  LDAI n           the instruction with a number: LDA #n. LDADY n: LDA (n),Y. JMPD n: JMP (n)
  1,2,"A"          bytes. EXP is the same. ADR(x): two, low half first. DC"AB": letters, bit 7 of the last one on
  XWD ^O1000,x     the byte x
  ^O17 ^D15        octal, decimal, whatever RADIX says
"""
import re

MODES = {}


def _table():
    from asm65 import OPS
    return OPS


OPS = _table()
IGNORED = {'TITLE', 'SEARCH', 'SALL', 'SUBTTL', 'PAGE', 'XLIST', 'LIST', 'PRINTX', 'PURGE', '.XCREF', '.CREF'}
WORD = re.compile(r'[A-Za-z$%.][A-Za-z0-9$%.]*')
TOKEN = re.compile(r'''\s*(?:(?P<oct>\^O[0-7]+)|(?P<dec>\^D[0-9]+)|(?P<chr>"[^"]*")|(?P<num>[0-9]+)|(?P<name>[A-Za-z$%.][A-Za-z0-9$%.]*)|(?P<op>[-+*/&!<>()]))''')


class Trouble(Exception):
    pass


class Macro10:
    def __init__(self, text):
        self.text = text.replace('\r\n', '\n')
        self.fixed = {}             # names from the first pass, for what is used before it is given

    def key(self, name):
        return name.upper()[:6]

    # ------------------------------------------------ sums. & and ! come before * and /, and those before + and -
    def value(self, text):
        toks, at = [], 0
        text = text.strip()
        while at < len(text):
            m = TOKEN.match(text, at)
            if not m:
                raise Trouble(f'cannot read {text!r}')
            toks.append((m.lastgroup, m.group(m.lastgroup)))
            at = m.end()
        self.unknown = False
        v, rest = self.sum(toks, 0)
        if rest != len(toks):
            raise Trouble(f'cannot read {text!r}')
        return v

    def sum(self, t, i):
        v, i = self.product(t, i)
        while i < len(t) and t[i][1] in '+-' and t[i][0] == 'op':
            w, j = self.product(t, i + 1)
            v, i = (v + w if t[i][1] == '+' else v - w), j
        return v, i

    def product(self, t, i):
        v, i = self.logic(t, i)
        while i < len(t) and t[i][1] in '*/' and t[i][0] == 'op':
            w, j = self.logic(t, i + 1)
            v, i = (v * w if t[i][1] == '*' else v // w), j
        return v, i

    def logic(self, t, i):
        v, i = self.one(t, i)
        while i < len(t) and t[i][1] in '&!' and t[i][0] == 'op':
            w, j = self.one(t, i + 1)
            v, i = (v & w if t[i][1] == '&' else v | w), j
        return v, i

    def one(self, t, i):
        if i >= len(t):
            raise Trouble('a sum ends too soon')
        kind, s = t[i]
        if kind == 'op':
            if s in '<(':
                v, i = self.sum(t, i + 1)
                if i >= len(t) or t[i][1] not in '>)':
                    raise Trouble('a bracket is not closed')
                return v, i + 1
            if s == '-':
                v, i = self.one(t, i + 1)
                return -v, i
            raise Trouble(f'{s} in the wrong place')
        i += 1
        if kind == 'oct': return int(s[2:], 8), i
        if kind == 'dec': return int(s[2:]), i
        if kind == 'num':
            if self.radix == 8 and re.search('[89]', s): self.odd.append((s, self.last))
            v = 0
            for c in s: v = v * self.radix + int(c)      # (an 8 in octal: MACRO-10 takes it for what it says)
            return v, i
        if kind == 'chr': return ord(s[1]), i
        if s == '.': return self.pc, i
        k = self.key(s)
        if k in self.names: return self.names[k], i
        self.unknown = True
        if k in self.fixed: return self.fixed[k], i
        if self.passed == 2: raise Trouble(f'{s} is not known')
        return 0, i

    # ------------------------------------------------ the text
    def body(self, text, at):
        """The text inside the bracket that opens at `at`, and where it goes on after it."""
        if text[at] != '<':
            raise Trouble('a < is missing')
        deep = 0
        for i in range(at, len(text)):
            if text[i] == '<': deep += 1
            elif text[i] == '>':
                deep -= 1
                if not deep: return text[at + 1:i], i + 1
        raise Trouble('a < is not closed')

    def upto(self, text, at, stops):
        """The text up to one of `stops`, which do not count in quotes or brackets."""
        deep, quote, i = 0, False, at
        while i < len(text):
            c = text[i]
            if quote: quote = c != '"' and c != '\n'
            elif c == '"': quote = True
            elif c in '<(': deep += 1
            elif c in '>)': deep -= 1
            elif c == '\n' or (c in stops and deep <= 0): break
            i += 1
        return text[at:i], i

    def run(self):
        for self.passed in (1, 2):
            self.names, self.macros, self.pc, self.radix, self.mem, self.fresh, self.done = {}, {}, 0, 10, {}, 0, False
            self.places, self.odd = [], []
            self.go(self.text)
            self.fixed = self.names
        return self

    def go(self, text, deep=0):
        at, end = 0, len(text)
        while at < end and not self.done:
            c = text[at]
            if c in ' \t\n,\f':
                at += 1
            elif c == ';':
                while at < end and text[at] != '\n': at += 1
            else:
                was = at
                if not deep: self.last = text.count('\n', 0, at) + 1
                try:
                    at = self.statement(text, at, deep)
                except (Trouble, IndexError) as e:
                    if deep: raise
                    raise SystemExit(f'line {text.count(chr(10), 0, was) + 1}: {text[was:].splitlines()[0]}\n  {e}')

    def statement(self, text, at, deep):
        m = WORD.match(text, at)
        if m:
            name, i = m.group(), m.end()
            up, k = name.upper(), self.key(name)
            if text[i:i + 1] == ':':                    # a label
                self.places.append((self.pc, name))
                self.names[k] = self.pc
                while text[i:i + 1] in (':', '!'): i += 1
                return i
            j = i
            while text[j:j + 1] in (' ', '\t') and j < len(text): j += 1
            if text[j:j + 1] == '=':
                while text[j] in '=': j += 1
                what, i = self.upto(text, j, ';,')
                self.names[k] = self.value(what)
                return i
            if up in self.macros: return self.call(up, text, i, deep)
            if up == 'DEFINE': return self.define(text, i)
            if up in ('IFE', 'IFN', 'IF1', 'IF2', 'REPEAT', 'IFNDEF'): return self.condition(up, text, i, deep)
            if up in ('DT', 'DC', 'EXP', 'ADR', 'BLOCK', 'XWD', 'ORG', 'RADIX', 'COMMENT', 'END') or up in IGNORED or self.opcode(up):
                return self.operator(up, text, i)
        what, i = self.upto(text, at, ';,')              # bytes
        self.emit(self.value(what))
        return i

    def condition(self, up, text, i, deep):
        if up in ('IF1', 'IF2'):
            n, on = 1, up == f'IF{self.passed}'
            while text[i] in ' \t,': i += 1
        else:
            what, i = self.upto(text, i, ',')
            i += 1
            while text[i] in ' \t': i += 1
            if up == 'IFNDEF': n, on = 1, self.key(what.strip()) not in self.names
            else:
                n = self.value(what)
                on = n == 0 if up == 'IFE' else n != 0
        if text[i] != '<':                               # REPEAT 4,NOP
            raise Trouble('a < is missing')
        inside, i = self.body(text, i)
        for _ in range(n if up == 'REPEAT' else 1):
            if on: self.go(inside, deep + 1)
        return i

    def define(self, text, i):
        m = re.compile(r'\s*([A-Za-z0-9]+)\s*(?:\(([^)]*)\))?\s*,?\s*').match(text, i)
        name, args = m.group(1).upper(), [a.strip() for a in (m.group(2) or '').split(',') if a.strip()]
        inside, i = self.body(text, m.end())
        if name not in ('DT', 'DC'): self.macros[name] = args, inside
        return i

    def call(self, up, text, i, deep):
        names, inside = self.macros[up]
        rest = ''
        if names: rest, i = self.upto(text, i, ';')
        rest = rest.strip()
        if rest[:1] == '(' and rest[-1:] == ')': rest = rest[1:-1]
        got, at = [], 0
        while at < len(rest):
            a, at = self.upto(rest, at, ',')
            a = a.strip()
            if a[:1] == '<' and self.body(a, 0)[1] == len(a): a = a[1:-1]
            got.append(a)
            at += 1
        swap = dict(zip(names, got))
        if '%' in inside:
            self.fresh += 1
            swap.update({w: f'.{self.fresh:04}' for w in re.findall(r'%[A-Z]+', inside)})
        self.go(re.sub(r'%?[A-Za-z][A-Za-z0-9]*', lambda m: swap.get(m.group(), m.group()), inside) if swap else inside, deep + 1)
        return i

    def opcode(self, up):
        """(instruction, form that its name gives)"""
        if up in OPS: return up, ''
        for tail in ('DY', 'I', 'D'):
            if up.endswith(tail) and up[:-len(tail)] in OPS: return up[:-len(tail)], tail
        return None

    def operator(self, up, text, i):
        if up in IGNORED:
            return self.upto(text, i, '')[1] if up != 'SUBTTL' else text.index('\n', i)
        if up == 'COMMENT':
            while text[i] in ' \t': i += 1
            return text.index(text[i], i + 1) + 1
        if up == 'END':
            self.done = True
            return i
        what, i = self.upto(text, i, ';')
        what = what.strip()
        if up in ('DT', 'DC'):
            s = what.strip('()').strip()[1:-1].encode('latin-1')
            for n, b in enumerate(s): self.emit(b | (128 if up == 'DC' and n == len(s) - 1 else 0))
        elif up == 'EXP':
            for x in what.split(',') if '"' not in what else [what]: self.emit(self.value(x))
        elif up == 'ADR':
            v = self.value(what); self.emit(v); self.emit(v >> 8)
        elif up == 'BLOCK': self.pc += self.value(what)
        elif up == 'XWD': self.emit(self.value(what.split(',')[1]))
        elif up == 'ORG': self.pc = self.value(what)
        elif up == 'RADIX': self.radix = int(what)
        else: self.instruction(*self.opcode(up), what)
        return i

    def emit(self, v):
        self.mem[self.pc] = v & 255
        self.pc += 1

    def instruction(self, op, form, what):
        codes = OPS[op]
        what = what.rstrip(', \t')
        if 'imp' in codes:
            if what: raise Trouble(f'{op} takes nothing')
            return self.emit(codes['imp'])
        if form == 'I':
            self.emit(codes['imm'])
            return self.emit(self.value(what))
        if form == 'DY':
            self.emit(codes['izy'])
            return self.emit(self.value(what))
        if 'acc' in codes and what.upper() in ('A', ''): return self.emit(codes['acc'])
        index = ''
        if what[-2:-1] == ',' and what[-1].upper() in 'XY': what, index = what[:-2], what[-1].lower()
        v = self.value(what)
        if 'rel' in codes:
            d = v - self.pc - 2
            if self.passed == 2 and not -128 <= d <= 127: raise Trouble(f'the branch is {d} away')
            self.emit(codes['rel'])
            return self.emit(d)
        if form == 'D':
            self.emit(codes['ind'])
        elif 0 <= v < 256 and not self.unknown and 'zp' + index in codes:
            self.emit(codes['zp' + index])
            return self.emit(v)
        else:
            if 'ab' + (index or 's') not in codes: raise Trouble(f'{op} has no such form')
            self.emit(codes['ab' + (index or 's')])
        self.emit(v)
        self.emit(v >> 8)


def assemble(text):
    return Macro10(text).run()
