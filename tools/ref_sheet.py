#!/usr/bin/env python3
"""A second spreadsheet, to hold the one in ROM bank 27 against: see tools/test_sheet.py.

It shares no code with the ROM, and no method where another one would do. The sheet is a dict of texts, as they were typed. A number is
Python's Decimal, a formula is read by a parser that calls itself, and every change makes a new dict. Nothing here is quick.

    python3 tools/ref_sheet.py FILE.CSV         work a file out, and show what every cell shows
"""
import csv
import datetime
import io
import math
import re
import sys
from decimal import ROUND_HALF_UP, Context, Decimal, localcontext

import ref_menus

ROWS, COLS = 999, 26
D = Decimal
BIG = Context(prec=60)


class Late(Exception):
    """A formula looks at one that is not worked out yet."""


class Bad(Exception):
    """What comes out is an error. Its name is the argument."""


# ---------------------------------------------------------------- numbers: seven digits of base 100
def fit(x):
    """The number that the ROM can hold: seven pairs of digits, counted from the point. The next pair rounds it."""
    if not x:
        return D(0)
    pair = x.adjusted() // 2                                # the pair that its first digit is in
    step = D(1).scaleb(2 * (pair - 6))
    r = x.quantize(step, ROUND_HALF_UP, BIG)
    if not -63 <= pair <= 63:
        if pair < 0:
            return D(0)
        raise Bad('#NUM!')
    return r


# ---- a look: (kind, decimals or None, commas). Kinds in the order that they win in a sum
PLAIN, PCT, MONEY, DATE, BOOL = range(5)
NOLOOK = (PLAIN, None, False)


class V:
    """A value: kind 'n' a number, 't' a text, 'x' an empty cell, 'b' a block (row, column, row, column), 'e' an error."""
    def __init__(self, kind, val=None, look=NOLOOK):
        self.kind, self.val, self.look = kind, val, look

    def __repr__(self):
        return f'V({self.kind}, {self.val!r}, {self.look})'


def num(x, look=NOLOOK):
    return V('n', fit(D(x)), look)


def boolean(x):
    return V('n', D(1 if x else 0), (BOOL, 0, False))


EPOCH = datetime.date(1899, 12, 30)


def read(text):
    """What was typed, as a value: a number with the look it was typed in, or a text."""
    if upper(text) in ('TRUE', 'FALSE'):
        return boolean(upper(text) == 'TRUE')
    m = re.fullmatch(r'(\d{3,4})-(\d{1,2})-(\d{1,2})', text)      # 2026-12-31 is 12/31/2026
    text0, text = text, f'{m[2]}/{m[3]}/{m[1]}' if m else text
    m = re.fullmatch(r'(\d{1,2})/(\d{1,2})/(\d{1,4})', text)
    if m:
        mo, da, ye = map(int, m.groups())
        ye += 2000 if ye < 100 else 0
        if 1 <= mo <= 12 and 1 <= da <= 31:
            day = (datetime.date(ye, mo, 1) - EPOCH).days + da - 1
            if datetime.date(1900, 3, 1) <= EPOCH + datetime.timedelta(day) and ye < 2079:
                return num(day, (DATE, 0, False))
        return V('t', text0)
    text = text0
    m = re.fullmatch(r'(-?)(\$?)(\d{1,3}(?:,\d{3})+|\d*)(?:\.(\d*))?(%?)', text)
    if m:
        minus, money, whole, part, pct = m.groups()
        commas, whole, part = ',' in whole, whole.replace(',', ''), part or ''
        if whole + part and not re.match(r'0\d', whole) and not (money and pct):
            x = D((whole or '0') + '.' + (part or '0'))
            if fit(x) == x:
                look = (MONEY if money else PCT if pct else PLAIN, len(part) if len(part) < 15 else None, commas)
                return num((-x if minus else x) / (100 if pct else 1), look)
    return V('t', text)


def shown(v, places=10):
    """What a value looks like. places: so many digits at the most, if the look says nothing about decimals. (14: as it was typed)"""
    if v.kind == 'x':
        return ''
    if v.kind != 'n':
        return v.val
    kind, dec, commas = v.look
    x = v.val
    if kind == BOOL:
        return 'TRUE' if x else 'FALSE'
    if kind == DATE and 61 <= x < 65536:
        d = EPOCH + datetime.timedelta(int(x))
        return f'{d.month}/{d.day}/{d.year}'
    if kind == PCT:
        x = x.scaleb(2, BIG)
    if x and x.adjusted() >= 20:
        return '#NUM!'
    if dec is None and kind == MONEY:
        dec = 0 if x == x.to_integral_value() else 2
    if dec is None:
        first = x.adjusted() if x else 0
        s = f'{x.quantize(D(1).scaleb(-min(14, max(0, places - 1 - first))), ROUND_HALF_UP, BIG):f}'
        s = s.rstrip('0').rstrip('.') if '.' in s else s
    else:
        s = f'{x.quantize(D(1).scaleb(-dec), ROUND_HALF_UP, BIG):f}'
    minus = s.startswith('-') and re.search('[1-9]', s)
    whole, point, part = s.lstrip('-').partition('.')
    if commas:
        whole = f'{int(whole):,}'
    return ('-' if minus else '') + ('$' if kind == MONEY else '') + whole + point + part + ('%' if kind == PCT else '')


def typed(text):
    """What is kept of what was typed: a formula in capitals, a number as its look says."""
    if text.startswith('='):
        return ''.join(p if p.startswith('"') else upper(p) for p in re.split(r'("[^"]*(?:"|$))', text))
    v = read(text)
    return shown(v, 14) if v.kind == 'n' else text


def look(w, v):
    """The look of a sum: a date before money before percent before nothing. If they say the same, the more decimals.
    But 0 decimals or 1 say nothing. Commas, if one of them has any, and always for money."""
    k, dec, _ = look_of(w, v)
    return k, None if dec is not None and dec < 2 else dec, w.look[2] or v.look[2] or k == MONEY


def look_of(w, v):
    a, b = w.look, v.look
    rank = lambda k: 1 if k == BOOL else 0                  # (TRUE counts as a plain number: number() has seen to that)
    if a[0] != b[0]:
        return a if a[0] > b[0] else b
    if a[1] is None:
        return b
    return a if b[1] is None or b[1] < a[1] else b


# ---------------------------------------------------------------- formulas
TOKEN = re.compile(r'\s*(?:(?P<text>"[^"]*")|(?P<gone>#REF!)|(?P<num>\d+\.?\d*|\.\d+)|(?P<ref>\$?[A-Z]\$?0*[1-9]\d{0,2}(?![\w.(])|\$?[A-Z](?=:)|(?<=:)\$?[A-Z](?![\w.(]))'
                   r'|(?P<name>[A-Z_][\w.]*(?:\$\w*)?)|(?P<sign><=|>=|<>|[-+*/^&=<>%(),:]))')


def tokens(s):
    out, at = [], 0
    s = s.rstrip()
    while at < len(s):
        m = TOKEN.match(s, at)
        if not m or m.end() == at:
            raise Bad('#ERROR!')
        out.append((m.lastgroup, m[m.lastgroup]))
        at = m.end()
    return out + [('end', '')]


def place(ref):
    m = re.fullmatch(r'\$?([A-Z])\$?(\d*)', ref)
    return int(m[2] or 0), ord(m[1]) - 64


def upper(s):
    """The ROM knows the plain letters only: an e with an accent stays as it is."""
    return ''.join(chr(ord(c) - 32) if 'a' <= c <= 'z' else c for c in s)


def number(v):
    if v.kind == 'e':
        raise Bad(v.val)
    if v.kind == 'x' or v.kind == 't' and not v.val:
        return num(0)
    if v.kind == 't' and v.val:
        r = read(v.val)
        if r.kind == 'n':
            return V('n', r.val, NOLOOK if r.look[0] == BOOL else r.look)
    if v.kind != 'n':
        raise Bad('#VALUE!')
    return V('n', v.val, NOLOOK) if v.look[0] == BOOL else v


def text(v):
    if v.kind == 'e':
        raise Bad(v.val)
    if v.kind == 'b':
        raise Bad('#VALUE!')
    return shown(v, 14)


def plain(v):
    """For &: a number without its look"""
    return text(V('n', v.val, NOLOOK) if v.kind == 'n' and v.look[0] != BOOL else v)


def compare(w, v):
    """-1, 0 or 1. A number is less than any text. An empty cell is 0 or an empty text"""
    a = [(1, upper(x.val)) if x.kind == 't' else (0, x.val) if x.kind == 'n' else None for x in (w, v)]
    for i in 0, 1:
        if a[i] is None:
            a[i] = (1, '') if a[1 - i] and a[1 - i][0] else (0, D(0))
    return (a[0] > a[1]) - (a[0] < a[1])


def like(t, what):
    """Is the text t what the other one says? * is any letters, ? is one, and ~ before one of them, or before a ~, takes it as it is.
    at: after so much of what, how much of t can be used up."""
    t, at = upper(t), {0}
    for p in re.findall(r'~[*?~]|[^\0]', upper(what)):
        if p == '*':
            at = set(range(min(at, default=len(t) + 1), len(t) + 1))
        else:
            at = {i + 1 for i in at if i < len(t) and (p == '?' or t[i] == p[-1])}
    return len(t) in at


class Parser:
    """It works a formula out while it reads it."""
    def __init__(self, sheet, s, names=None):
        self.sheet, self.toks, self.i, self.names = sheet, tokens(s), 0, names or {}

    def next(self):
        self.i += 1
        return self.toks[self.i - 1]

    def sign(self, *signs):
        if self.toks[self.i][0] == 'sign' and self.toks[self.i][1] in signs:
            return self.next()[1]

    def all(self):
        v = self.level(0)
        if self.toks[self.i][0] != 'end':
            raise Bad('#ERROR!')
        return v

    LEVELS = [('=', '<>', '<', '>', '<=', '>='), ('&',), ('+', '-'), ('*', '/'), ('^',)]

    def level(self, n):
        if n == 5:
            return self.unary()
        w = self.level(n + 1)
        while True:
            s = self.sign(*self.LEVELS[n])
            if not s:
                return w
            v = self.level(4 if s == '^' else n + 1)            # (2^3^2 is 2^(3^2))
            w = self.do(s, w, v)

    def do(self, s, w, v):
        """An error in a sum is no exception yet: the rest has to be read, and IFERROR wants it."""
        if w.kind == 'e':
            return w
        try:
            if s not in self.LEVELS[0] and s != '&':
                w = number(w)                               # (what is wrong on the left side goes first)
            if v.kind == 'e':
                return v
            if s == '&':
                r = plain(w) + plain(v)
                return V('t', r)
            if s in self.LEVELS[0]:
                if 'b' in (w.kind, v.kind):
                    raise Bad('#VALUE!')
                c = compare(w, v)
                return boolean({'=': c == 0, '<>': c != 0, '<': c < 0, '>': c > 0, '<=': c <= 0, '>=': c >= 0}[s])
            return self.sums(s, w, number(v))
        except Bad as e:
            return V('e', str(e))

    def sums(self, s, w, v):
        x, y = w.val, v.val
        if s == '^':
            return power(x, y)
        special = (MONEY, DATE) if s == '/' else (DATE,)
        if s in '-/' and w.look[0] == v.look[0] and v.look[0] in special:
            w, v = num(0), num(0)
        how = look(w, v)
        if s == '/' and not y:
            raise Bad('#DIV/0!')
        r = {'+': lambda: BIG.add(x, y), '-': lambda: BIG.subtract(x, y), '*': lambda: BIG.multiply(x, y), '/': lambda: BIG.divide(x, y)}[s]()
        return V('n', fit(r), how)

    def unary(self):
        if self.sign('+'):
            return self.unary()
        if self.sign('-'):
            v = self.unary()
            if v.kind == 'e':
                return v
            try:
                v = number(v)
            except Bad as e:
                return V('e', str(e))
            return V('n', -v.val if v.val else v.val, v.look)
        v = self.primary()
        while self.sign('%'):
            if v.kind != 'e':
                v = number(v)
                v = V('n', v.val / 100, v.look)
        return v

    def primary(self):
        kind, t = self.next()
        if kind == 'text':
            return V('t', t[1:-1])
        if kind == 'gone':
            raise Bad('#REF!')
        if kind == 'num':
            return num(t)
        if kind == 'ref':
            if self.sign(':'):
                kind, u = self.next()
                if kind != 'ref':
                    raise Bad('#REF!')
                (a, b), (c, d) = place(t), place(u)
                return V('b', (a or 1, b, c or ROWS, d))
            r, c = place(t)
            if not r:
                raise Bad('#ERROR!')
            return self.sheet.value(r, c)
        if t == '(':
            v = self.level(0)
            if not self.sign(')'):
                raise Bad('#ERROR!')
            return v
        if kind == 'name' and self.sign('('):
            args = []
            if not self.sign(')'):
                while True:
                    args.append(self.level(0))
                    if self.sign(')'):
                        break
                    if not self.sign(','):
                        raise Bad('#ERROR!')
            return self.sheet.call(t, args)
        if kind == 'name' and t in self.names:
            return self.names[t]
        if t in ('TRUE', 'FALSE'):
            return boolean(t == 'TRUE')
        raise Bad('#NAME?' if kind == 'name' else '#ERROR!')


def power(x, y):
    if y == y.to_integral_value() and abs(y) < 65536:
        with localcontext(BIG):
            r = D(1)
            for _ in range(int(abs(y))):
                r *= x
                if r and r.adjusted() > 130:
                    raise Bad('#NUM!')
            if y < 0:
                if not r:
                    raise Bad('#DIV/0!')
                r = 1 / r
            return num(r)
    if not x:
        return num(0)
    if x < 0:
        raise Bad('#NUM!')
    with localcontext(BIG):
        return digits11((y * x.ln()).exp())


def digits11(x):
    """11 digits of it, for the ROM has no more of a root."""
    return num(round_to(x, 10 - x.adjusted()))


def round_to(x, n):
    return x.quantize(D(1).scaleb(-n), ROUND_HALF_UP, BIG) if x and n < 40 else x


class Sheet:
    """The cells, and what the keys do to them."""
    def __init__(self, cells=None, functions=''):
        self.cells = dict(cells or {})                      # (row, column): what was typed
        self.functions = {}
        for line in functions.splitlines():
            m = re.match(r'\s*([A-Z_][\w.]*)\s*\(([^)]*)\)\s*=([^;]*)', line, re.I)
            if m:
                self.functions.setdefault(upper(m[1]), ([upper(a.strip()) for a in m[2].split(',') if a.strip()], typed('=' + m[3])[1:]))
        self.deep = 0
        self.done = None

    # ---- what comes out
    def work_out(self):
        """The values of all cells. A formula that looks at one that is not there yet is tried again later: those that are left when nothing
        moves any more are in a circle."""
        self.done = {k: read(t) for k, t in self.cells.items() if not t.startswith('=')}
        left = [k for k, t in self.cells.items() if t.startswith('=')]
        while left:
            again = []
            for k in left:
                try:
                    self.done[k] = self.formula(self.cells[k][1:])
                except Late:
                    again.append(k)
            if len(again) == len(left):
                self.done.update({k: V('e', '#REF!') for k in left})
                break
            left = again
        return self.done

    def formula(self, s):
        self.deep = 0
        try:
            v = Parser(self, s).all()
        except Bad as e:
            return V('e', str(e))
        return num(0) if v.kind == 'x' else V('e', '#VALUE!') if v.kind == 'b' else v

    def value(self, r, c):
        if (r, c) not in self.cells:
            return V('x')
        if (r, c) not in self.done:
            raise Late
        return self.done[r, c]

    def block(self, b):
        """The cells of a block that hold something: (row, column, value), row by row."""
        for r, c in sorted(k for k in self.cells if b[0] <= k[0] <= b[2] and b[1] <= k[1] <= b[3]):
            yield r, c, self.value(r, c)

    # ---- the functions
    def call(self, name, args):
        try:
            f = getattr(self, 'f_' + name.lower(), None)
            if f:
                return f(*args)
            if name in self.functions:
                names, body = self.functions[name]
                if len(args) < len(names):                  # (one that is not used does not matter to the ROM. It does here)
                    raise Bad('#N/A')
                self.deep += 1
                if self.deep > 20:
                    raise Bad('#ERROR!')
                v = Parser(self, body, dict(zip(names, args))).all()
                self.deep -= 1
                return v
            raise Bad('#NAME?')
        except TypeError as e:
            if 'argument' in str(e):
                return V('e', '#N/A')
            raise
        except Bad as e:
            return V('e', str(e))

    def every(self, args):
        for a in args:
            if a.kind == 'b':
                yield from (v for _, _, v in self.block(a.val))
            elif a.kind != 'x':
                yield a

    def numbers(self, args):
        for v in self.every(args):
            if v.kind == 'e':
                raise Bad(v.val)
            if v.kind == 'n' and v.look[0] != BOOL:
                yield v

    def f_sum(self, *args):
        t = None
        for v in self.numbers(args):
            t = v if t is None else V('n', fit(t.val + v.val), look(t, v))
        return t or num(0)

    def f_average(self, *args):
        vs = list(self.numbers(args))
        if not vs:
            raise Bad('#DIV/0!')
        t = self.f_sum(*vs)
        return V('n', fit(BIG.divide(t.val, D(len(vs)))), look(t, num(0)))

    def f_max(self, *args):
        t = None
        for v in self.numbers(args):
            t = v if t is None or v.val > t.val else t
        return t or num(0)

    def f_min(self, *args):
        t = None
        for v in self.numbers(args):
            t = v if t is None or v.val < t.val else t
        return t or num(0)

    def f_count(self, *args):
        return num(sum(1 for v in self.every(args) if v.kind == 'n' and v.look[0] != BOOL))

    def f_counta(self, *args):
        for v in self.every(args):
            if v.kind == 'e':
                raise Bad(v.val)
        return num(sum(1 for v in self.every(args)))

    def truths(self, args):
        for v in self.every(args):
            if v.kind == 'e':
                raise Bad(v.val)
            if v.kind == 'n':
                yield v.val != 0

    def f_and(self, *args):
        return boolean(all(self.truths(args)))

    def f_or(self, *args):
        return boolean(any(self.truths(args)))

    def f_not(self, x):
        return boolean(not number(x).val)

    def f_abs(self, x):
        x = number(x)
        return V('n', abs(x.val), x.look if x.val < 0 else look(x, num(0)))

    def f_if(self, x, yes, no=None):
        return yes if number(x).val else no if no is not None else boolean(False)

    def f_iferror(self, x, y=None):
        return x if x.kind != 'e' else y if y is not None else V('x')

    def whole(self, x):
        x = number(x).val
        if x < 0 or x >= 65536:
            raise Bad('#NUM!')
        return int(x)

    def f_int(self, x):
        x = number(x)
        return V('n', D(math.floor(x.val)), x.look)

    def f_round(self, x, n=None):
        n = number(n).val if n is not None else 0
        n = -int(-n) if n < 0 else int(n)
        x = number(x)
        return V('n', fit(round_to(x.val, n)), (x.look[0], n, x.look[2]) if 2 <= n <= 8 else x.look)

    def f_value(self, x):
        x = number(x)
        return V('n', x.val, look(x, num(0)))               # (as X+0 has it)

    def f_len(self, x):
        return num(len(text(x)))

    def f_upper(self, x):
        return V('t', upper(text(x)))

    def f_mid(self, x, at, n):
        at, n = self.whole(at), min(255, self.whole(n))
        if not at:
            raise Bad('#NUM!')
        return V('t', text(x)[at - 1:at - 1 + n])

    def f_find(self, what, inside, at=None):
        at = self.whole(at) if at is not None else 1
        if not at:
            raise Bad('#NUM!')
        inside, what = text(inside), text(what)
        i = inside.find(what, at - 1)
        if i < 0:
            raise Bad('#VALUE!')
        return num(i + 1)

    def f_lower(self, x):
        return V('t', ''.join(chr(ord(c) + 32) if 'A' <= c <= 'Z' else c for c in text(x)))

    def f_trim(self, x):
        return V('t', re.sub(' +', ' ', text(x)).strip(' '))

    def f_substitute(self, x, old, new, which=None):
        t, a, b = text(x), text(old), text(new)
        parts = t.split(a) if a else [t]
        if which is None:
            t = b.join(parts)
        else:
            n = self.whole(which)
            if not n:
                raise Bad('#NUM!')
            t = a.join(parts[:n]) + (b + a.join(parts[n:]) if len(parts) > n else '')
        if len(t) > 255:
            raise Bad('#VALUE!')
        return V('t', t)

    def f_text(self, x, how):
        how, x = text(how), number(x)
        point = how.partition('.')
        dec = sum(ch in '0#?' for ch in point[2])
        kind = DATE if '/' in how else MONEY if '$' in how else PCT if '%' in how else PLAIN
        return V('t', shown(V('n', x.val, (kind, dec, ',' in how)), 14))

    def day(self, x):
        n = self.whole(x)
        if n < 61:
            raise Bad('#NUM!')
        return EPOCH + datetime.timedelta(n)

    def f_year(self, x):
        return num(self.day(x).year)

    def f_month(self, x):
        return num(self.day(x).month)

    def f_day(self, x):
        return num(self.day(x).day)

    def f_date(self, y, m, d):
        y, m, d = (int(number(a).val) for a in (y, m, d))
        y, m = y + (m - 1) // 12, (m - 1) % 12 + 1
        return num((datetime.date(y, m, 1) - EPOCH).days + d - 1, (DATE, None, False))

    # ---- looking things up
    def f_countif(self, block, what, _=None):
        return num(sum(1 for _ in self.hits(block, what)))

    def f_sumif(self, block, what, add=None):
        t = num(0)
        for r, c in self.hits(block, what):
            v = self.value(r, c) if add is None else self.value(add.val[0] + r - block.val[0], add.val[1] + c - block.val[1])
            if v.kind == 'n':
                t = V('n', fit(t.val + v.val), look(t, v))
        return t

    def hits(self, block, what):
        if block.kind != 'b':
            raise Bad('#N/A')
        sign = '='
        if what.kind == 't':
            m = re.match('(<=|>=|<>|<|>|=|)(.*)', what.val, re.S)
            sign, rest = m[1] or '=', m[2]
            what = read(rest) if rest else V('t', '')
            if what.kind == 'n':
                what = V('n', what.val)
        a, b, c, d = block.val
        for r, c in ((r, c) for r in range(a, c + 1) for c in range(b, d + 1)):
            v = self.value(r, c)
            if v.kind == 'x' and what.kind != 'x':          # (an empty cell is "", and it is <>"food". It is not "<>", and not <>5)
                hit = what.kind == 't' and (sign == '<>' if what.val else sign == '=')
            elif v.kind == 'e':
                hit = sign == '<>'
            elif v.kind != ('n' if what.kind == 'x' else what.kind):
                hit = sign == '<>'
            elif what.kind == 't' and sign in ('=', '<>'):
                hit = like(v.val, what.val) == (sign == '=')
            else:
                k = compare(v, what)
                hit = {'=': k == 0, '<>': k != 0, '<': k < 0, '>': k > 0, '<=': k <= 0, '>=': k >= 0}[sign]
            if hit:
                yield r, c

    def find(self, what, block, is_sorted):
        if what.kind == 'e':
            raise Bad(what.val)
        best = None
        for r, c, v in self.block(block):
            if v.kind != what.kind:
                continue
            k = compare(v, what)
            if not is_sorted and v.kind == 't':
                k = 0 if like(v.val, what.val) else 1
            if k == 0:
                best = r, c
                if not is_sorted:
                    break
            elif is_sorted:
                if k > 0:
                    break
                best = r, c
        if best is None:
            raise Bad('#N/A')
        return best

    def f_vlookup(self, what, block, col, is_sorted=None):
        col = self.whole(col)
        if not col:
            raise Bad('#NUM!')
        a, b, c, d = block.val
        if b + col - 1 > d:
            raise Bad('#REF!')
        r, _ = self.find(what, (a, b, c, b), is_sorted is None or bool(number(is_sorted).val))
        return self.value(r, b + col - 1)

    def f_match(self, what, block, is_sorted=None):
        r, c = self.find(what, block.val, is_sorted is None or bool(number(is_sorted).val))
        return num(r - block.val[0] + c - block.val[1] + 1)

    def f_index(self, block, row, col=None):
        row, col = self.whole(row), self.whole(col) if col is not None else 1
        if block.kind != 'b':
            raise Bad('#REF!')
        a, b, c, d = block.val
        if not (1 <= row <= c - a + 1 and 1 <= col <= d - b + 1):
            raise Bad('#REF!')
        return self.value(a + row - 1, b + col - 1)

    # ---- logarithms and angles
    def f_exp(self, x):
        return num(number(x).val.exp(BIG))

    def f_ln(self, x):
        x = number(x).val
        if x <= 0:
            raise Bad('#NUM!')
        return num(round_to(x.ln(BIG), 13))

    def f_sqrt(self, x):
        return power(number(x).val, D('.5'))

    def f_sin(self, x):
        return num(D(math.sin(number(x).val)))

    def f_atan(self, x):
        return num(round_to(D(math.atan(number(x).val)), 13))

    # ---- files
    @classmethod
    def load(cls, data, functions=''):
        cells = {}
        for r, row in enumerate(csv.reader(io.StringIO(data.decode('latin-1'), newline='')), 1):
            for c, t in enumerate(row, 1):
                if t:
                    cells[r, c] = typed(t)
        return cls(cells, functions)

    def save(self):
        out = ''
        for r in range(1, max((r for r, _ in self.cells), default=0) + 1):
            last = max((c for q, c in self.cells if q == r), default=0)
            row = [self.cells.get((r, c), '') for c in range(1, last + 1)]
            out += ','.join('"' + t.replace('"', '""') + '"' if re.search('[\x00-\x1f",]', t) else t for t in row) + '\r\n'
        return out.encode('latin-1')


# ---------------------------------------------------------------- references that move
def moved(s, to):
    """A formula, with every reference in it given to the function to: (row, column, row has a $, column has a $, which end of a
    block it is: 0 none, 1 the first, 2 the last) -> row and column, or None."""
    out, at = '', 0
    s2 = s
    pattern = re.compile(r'"[^"]*"?|(?<![\w.$])(\$?)([A-Z])(\$?)(0*[1-9]\d{0,2}|)(?![\w.(])')
    for m in pattern.finditer(s2):
        out += s2[at:m.start()]
        at = m.end()
        end = 1 if s2[m.end():m.end() + 1] == ':' else 2 if s2[m.start() - 1:m.start()] == ':' else 0
        if m[0].startswith('"') or not m[4] and not end:
            out += m[0]
            continue
        t = to(int(m[4] or 0), ord(m[2]) - 64, bool(m[3]), bool(m[1]), end)
        if t is None or not 1 <= t[1] <= COLS or t[0] > ROWS or (t[0] < 1 and m[4]):
            out += '#REF!'
        else:
            out += m[1] + chr(64 + t[1]) + m[3] + (str(t[0]) if m[4] else '')
    return out + s2[at:]


def as_copy(t, dr, dc):
    if not t.startswith('='):
        return t
    return moved(t, lambda r, c, fr, fc, end: (r if fr or not r else r + dr, c if fc else c + dc))


def as_put_in(t, n, at, by):
    """n: 0 rows move from at on, 1 columns do. by 1: one was put in. -1: one was taken out."""
    if not t.startswith('='):
        return t

    def to(r, c, fr, fc, end):
        x = (r, c)[n]
        if not x or x < at:
            return r, c
        if x == at and by < 0:
            if end == 0:
                return None
            if end == 1:
                return r, c
        x += by
        return (x, c) if n == 0 else (r, x)
    return moved(t, to)


# ---------------------------------------------------------------- the whole thing, with its keys and its screen
# the menus: a letter, its words, the key that is shown, and the name of what it does
MENUS = [('File', [('N', 'New sheet', '', 'new'), ('O', 'Open', '^O', 'open'), ('S', 'Save', '^S', 'save'), ('A', 'Save as', '^A', 'save_as'), ('F', 'FUNCTION.TXT again', '', 'functions')]),
         ('Edit', [('U', 'Undo', '^Z', 'undo'), ('R', 'Redo', '^Y', 'redo'), ('X', 'Cut', '^X', 'cut'), ('C', 'Copy', '^C', 'copy'), ('V', 'Paste', '^V', 'paste'), ('K', 'Mark', '^K', 'mark'),
                   ('E', 'Erase (Delete)', '', 'del')]),
         ('Search', [('F', 'Find', '^F', 'find'), ('G', 'Go to cell', '^G', 'goto'), ('O', 'Only rows with ...', '', 'only'), ('T', 'Top', '^T', 'top'), ('B', 'Bottom', '^B', 'bottom')]),
         ('Table', [('I', 'Insert a row', '', 'row_in'), ('D', 'Delete the row', '', 'row_out'), ('+', 'Insert a column', '', 'col_in'), ('-', 'Delete the column', '', 'col_out'),
                    ('S', 'Sort A to Z', '', 'sort'), ('Z', 'Sort Z to A', '', 'sortz'), ('H', 'Heading stays in sight', '', 'heading')])]
ASKS = {'new', 'open', 'save', 'save_as', 'functions', 'find', 'goto', 'only'}         # these ask something, or need the card
LOG = 128                                                   # so many rows of changes can be undone


class Editor:
    def __init__(self, sheet=None, name='', functions=''):
        self.functions = functions
        self.menus = ref_menus.Menus(MENUS)
        self.open(sheet or Sheet(functions=functions), name)
        self.clip, self.cut, self.needle = None, False, ''

    def open(self, sheet, name):
        self.sheet, self.name = sheet, name
        self.r = self.c = 1
        self.mark = None
        self.ids, self.count = {}, 0                        # each row that is not empty has a number, and a new one when it is written anew: so it is seen what a change touches
        self.touch(r for r, _ in sheet.cells)
        self.past, self.future, self.fresh = [], [], False  # what can be undone: (cells, ids, how many rows of the log it takes). fresh: the last one is not in the log yet
        self.frozen, self.only, self.tab = False, '', 0
        self.changed = False
        self.typing = None                                  # [the text, where the cursor is in it, the arrows move in it]
        self.message = ''
        self.sheet.work_out()

    # ---- changes
    def touch(self, rows):
        """These rows are written anew."""
        there = {r for r, _ in self.sheet.cells}
        for r in set(rows):
            self.ids.pop(r, None)
            if r in there:
                self.count += 1
                self.ids[r] = self.count

    def snap(self):
        """The last change goes into the log. The oldest ones that have no place there go, and all of them if it is too large itself."""
        if self.fresh:
            self.fresh = False
            while sum(n for _, _, n in self.past) > LOG:
                self.past.pop(0)

    def change(self, cells, rows, ids=None):
        """rows: those that are written anew. ids: the others' numbers, if rows have moved."""
        self.snap()
        old, was = self.sheet.cells, self.ids
        self.ids = dict(self.ids if ids is None else ids)
        self.show_sheet(cells)
        self.touch(rows)
        n = sum(was.get(r) != self.ids.get(r) for r in was.keys() | self.ids.keys())
        self.future = []
        if n:                                               # (a change that changes nothing cannot be undone)
            self.past.append((old, was, n))
            self.fresh = True

    def back(self, past, future):
        cells, ids, n = past.pop()
        future.append((self.sheet.cells, self.ids, n))
        self.show_sheet(cells)
        self.ids = ids

    def show_sheet(self, cells):
        self.sheet = Sheet(cells)
        self.sheet.functions = self.functions_there()
        self.changed = True

    def functions_there(self):
        return Sheet(functions=self.functions).functions

    def values(self):
        if self.sheet.done is None:
            self.sheet.work_out()
        return self.sheet.done

    def corners(self):
        if not self.mark:
            return self.r, self.c, self.r, self.c
        (a, b), (c, d) = self.mark, (self.r, self.c)
        return min(a, c), min(b, d), max(a, c), max(b, d)

    def shows(self, r, c):
        return shown(self.values()[r, c])

    def has(self, r, word):
        return any(upper(word) in upper(self.shows(q, c)) for q, c in self.sheet.cells if q == r)

    def visible(self, r):
        return not self.only or r == self.r or self.has(r, self.only)

    # ---- keys. k: a letter, or a key's name, or ('find', text) and the like
    def key(self, k):
        self.message = ''
        if self.menus.open:
            k = self.menus.key(k)
            if k is None:
                return
            if k == 'esc':
                self.mark = None
                return
        if self.typing is not None:
            if self.type(k):
                return
            t, self.typing = self.typing[0], None
            if k == 'esc':
                return
            cells = dict(self.sheet.cells)
            cells.pop((self.r, self.c), None)
            if t:
                cells[self.r, self.c] = typed(t)
            self.change(cells, [self.r])
            if k == 'enter':
                self.c = self.tab or self.c
                k = 'down'
        if len(k) == 1:
            self.typing = [k, 1, False]
        elif isinstance(k, tuple):
            getattr(self, 'k_' + k[0])(*k[1:])
        else:
            getattr(self, 'k_' + k)()

    def type(self, k):
        t, at, arrows = self.typing
        if len(k) == 1:
            if len(t) < 230:
                t, at = t[:at] + k + t[at:], at + 1
        elif k == 'back':
            t, at = t[:max(0, at - 1)] + t[at:], max(0, at - 1)
        elif k == 'del':
            t = t[:at] + t[at + 1:]
        elif arrows and k in ('left', 'right', 'home', 'end'):
            at = {'left': max(0, at - 1), 'right': min(len(t), at + 1), 'home': 0, 'end': len(t)}[k]
        else:
            return False
        self.typing = [t, at, arrows]
        return True

    def k_nothing(self):
        pass

    k_redraw = k_nothing

    def k_enter(self):
        t = self.sheet.cells.get((self.r, self.c), '')
        self.typing = [t, len(t), True]

    def step(self, by, n):
        r = self.r
        for _ in range(n):
            q = r + by
            while 1 <= q <= ROWS and not self.visible(q):
                q += by
            if not 1 <= q <= ROWS:
                break
            r = q
            self.r = r
        self.tab = 0

    def k_up(self):
        self.step(-1, 1)

    def k_down(self):
        self.step(1, 1)

    def k_pgup(self):
        self.step(-1, 20)

    def k_pgdn(self):
        self.step(1, 20)

    def to(self, r, c):
        self.r, self.c, self.tab = r, min(COLS, max(1, c)), 0

    def k_left(self):
        self.to(self.r, self.c - 1)

    def k_right(self):
        self.to(self.r, self.c + 1)

    def k_home(self):
        self.to(self.r, 1)

    def k_end(self):
        self.to(self.r, max((c for r, c in self.sheet.cells if r == self.r), default=1))

    def k_top(self):
        self.to(1, self.c)

    def last(self):
        return max((r for r, _ in self.sheet.cells), default=0)

    def k_bottom(self):
        self.to(self.last() or 1, self.c)

    def k_tab(self):
        self.tab = self.tab or self.c
        self.c = min(COLS, self.c + 1)

    def k_goto(self, t):
        m = re.fullmatch(r'\$?([A-Z])\$?(0*\d{1,3})', upper(t))
        if m and int(m[2]):
            self.to(int(m[2]), ord(m[1]) - 64)
        else:
            self.message = 'Not found'

    def k_heading(self):
        self.frozen = not self.frozen

    def k_mark(self):
        self.mark = self.r, self.c
        self.message = 'Marked'

    def k_esc(self):
        self.menus.begin()

    def k_copy(self, cut=False):
        a, b, c, d = self.corners()
        self.clip = {(r - a, q - b): t for (r, q), t in self.sheet.cells.items() if a <= r <= c and b <= q <= d}, (a, b, c, d)
        self.cut = cut
        if cut:
            self.k_clear()
        self.mark = None

    def k_cut(self):
        self.k_copy(True)

    def k_clear(self):
        a, b, c, d = self.corners()
        self.change({(r, q): t for (r, q), t in self.sheet.cells.items() if not (a <= r <= c and b <= q <= d)}, [r for r in self.ids if a <= r <= c])
        self.mark = None

    k_back = k_del = k_clear

    def k_paste(self):
        if not self.clip:
            self.message = 'Nothing copied yet'
            return
        cells, (a, b, c, d) = self.clip
        high, wide = c - a + 1, d - b + 1
        p, q, r, s = self.corners()
        r, s = min(ROWS, max(r, p + high - 1)), min(COLS, max(s, q + wide - 1))
        new = {k: t for k, t in self.sheet.cells.items() if not (p <= k[0] <= r and q <= k[1] <= s)}
        for i in range(p, r + 1):
            for j in range(q, s + 1):
                u, v = (i - p) % high, (j - q) % wide
                if (u, v) in cells:
                    t = cells[u, v]
                    new[i, j] = t if self.cut else as_copy(t, i - a - u, j - b - v)
        self.change(new, range(p, r + 1))
        self.mark = None

    def k_undo(self):
        big = self.fresh and self.past[-1][2] > LOG         # (it is not in the log: nothing before it can be undone)
        self.past = self.past[-1:] if big else self.past
        if not big:
            self.snap()
        self.fresh = False
        if not self.past:
            self.message = 'Nothing to undo'
            return
        self.back(self.past, self.future)

    def k_redo(self):
        if not self.future:
            self.message = 'Nothing to redo'
            return
        self.fresh = self.future[-1][2] > LOG
        self.back(self.future, self.past)

    def put_in(self, n, by):
        self.mark = None
        at = (self.r, self.c)[n]
        end = (ROWS, COLS)[n]
        self.changed = True
        cells = self.sheet.cells
        if by > 0 and any(k[n] == end for k in cells):
            self.message = 'No room there'
            self.snap()
            self.future = []
            return
        new = {}
        for k, t in cells.items():
            x = k[n]
            if x == at and by < 0:
                continue
            x += by if x >= at else 0
            new[(x, k[1]) if n == 0 else (k[0], x)] = as_put_in(t, n, at, by)
        ids = self.ids if n else {r + by if r >= at else r: i for r, i in self.ids.items() if r != at or by > 0}
        self.change(new, self.ids if n else [r for (r, _), t in new.items() if t.startswith('=')], ids)

    def k_row_in(self):
        self.put_in(0, 1)

    def k_row_out(self):
        self.put_in(0, -1)

    def k_col_in(self):
        self.put_in(1, 1)

    def k_col_out(self):
        self.put_in(1, -1)

    def k_sort(self, down=False):
        import functools
        a, _, c, _ = self.corners()
        if not self.mark:
            a, c = 1 + self.frozen, self.last()
        vals = self.values()
        there = [r for r in range(a, c + 1) if (r, self.c) in self.sheet.cells]
        rest = [r for r in range(a, c + 1) if (r, self.c) not in self.sheet.cells]
        up = functools.cmp_to_key(lambda p, q: compare(vals[p, self.c], vals[q, self.c]) * (-1 if down else 1))
        order = sorted(there, key=up) + rest
        to = {r: a + i for i, r in enumerate(order)}
        new = {(to.get(r, r), q): as_copy(t, to.get(r, r) - r, 0) for (r, q), t in self.sheet.cells.items()}
        self.change(new, [r for (r, _), t in new.items() if a <= r <= c and t.startswith('=')], {to.get(r, r): i for r, i in self.ids.items()})
        self.mark = None

    def k_sortz(self):
        self.k_sort(True)

    def k_only(self, t):
        self.only = t[:31]
        self.k_top()

    def k_find(self, t):
        self.needle = t[:31] or self.needle
        places = sorted(self.sheet.cells)
        after = [k for k in places if k > (self.r, self.c)]
        for k in after + places:
            if upper(self.needle) in upper(self.shows(*k)):
                self.to(*k)
                return
        self.message = 'Not found'

    # ---- the screen: which rows and columns are shown, and how wide they are, is the ROM's choice. All the rest is not
    def screen(self, top, left, widths):
        """24 rows of 80 cells, a ~ before what is dark on light, and where the cursor is."""
        out = []
        wide = 79

        def put(row, at, s, end=wide):
            for ch in s:
                if at >= end:
                    break
                row[at] = ch if ' ' <= ch <= '~' else '?'
                at += 1
            return at

        blank = lambda: [' '] * 80
        row = blank()
        put(row, 0, f'{chr(64 + self.c)}{self.r}')
        cursor = None
        if self.typing:
            t, at, _ = self.typing
            skip = max(0, 6 + at - 78)
            put(row, 6, t[skip:])
            cursor = 0, 6 + at - skip
        else:
            put(row, 6, self.sheet.cells.get((self.r, self.c), ''))
        out.append(row)
        cols, at = [], 4
        for c in range(left, COLS + 1):
            if at + widths[c] > wide:
                break
            cols.append((c, at, at + widths[c]))
            at += widths[c] + 1
        assert self.c in [c for c, _, _ in cols], f"column {self.c} is not shown: from {left}, {widths}"
        row = blank()
        for c, a, b in cols:
            row[a + (b - a) // 2] = chr(64 + c)
        out.append(['~' + ch for ch in row[:wide]] + [' '])
        lines = [1] if self.frozen else []
        r = max(top, 2) if self.frozen else top
        while len(lines) < 21:
            lines.append(r if r <= ROWS else 0)
            r += 1
            while r <= ROWS and not self.visible(r):
                r += 1
        assert self.r in lines, f'row {self.r} is not shown: {lines}'
        p, q, s, t = self.corners()
        for r in lines:
            row = blank()
            if r:
                put(row, 3 - len(str(r)), str(r))
                for c, a, b in cols:
                    if (r, c) not in self.sheet.cells:
                        continue
                    v, text = self.values()[r, c], self.shows(r, c)
                    row[a - 1:wide] = [' '] * (wide - a + 1)
                    if v.kind == 'n':
                        assert len(text) <= b - a, f'{text} does not fit into {b - a}'
                        a = b - len(text)
                    put(row, a, text)
                if p <= r <= s:
                    for c, a, b in cols:
                        if q <= c <= t:
                            row[a:b] = ['~' + ch for ch in row[a:b]]
            if r == self.r and cursor is None:
                cursor = len(out), next(a for c, a, _ in cols if c == self.c)
            out.append(row)
        row = blank()
        if self.message:
            put(row, 1, self.message)
        else:
            put(row, 1, self.name)
            if self.changed:
                put(row, 14, 'not saved')
            put(row, 25, 'Esc menu   ^S save   ^C copy   ^V paste   ^Z undo')
        out.append(['~' + ch for ch in row[:wide]] + [' '])
        return self.menus.over(out) if self.menus.open else (out, cursor)


if __name__ == '__main__':
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    s = Sheet.load(open(sys.argv[1], 'rb').read())
    for (r, c), v in sorted(s.work_out().items()):
        print(f'{chr(64 + c)}{r}\t{shown(v)}\t{s.cells[r, c]}')
