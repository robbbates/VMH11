"""A model of the calculator, ROM bank 28, for tools/test_calc.py: the same keys in, the same screen out.

It is written from the design of the B8SIC's calculator, and not from the ROM. It shares no method with it: here a number is a
Decimal of 40 digits and more, and a sum is worked out anew from what was typed.

A number carries how far off the ROM's may be: the ROM has 17 or 18 digits, and here there are 40. So 1/3*3-1 is 0 here, and 0 or some 1E-17 there. What
is shown has to be right within that, and that is much less than the last of 12 digits, unless a sum took nearly all away.
"""
import decimal
import os
import re
from decimal import Decimal as D

CTX = decimal.Context(prec=60, Emax=99999, Emin=-99999)
decimal.setcontext(CTX)
PI = D('3.14159265358979323846264338327950288419716939937510582097494459230781640628620899862803482534211706798214808651')


class Wrong(Exception):
    """What the screen says: Domain error, Overflow, Divide by zero, Too complex."""


DOMAIN, BIG, ZERO, DEEP = 'Domain error', 'Overflow', 'Divide by zero', 'Too complex'


# ---------------------------------------------------------------- functions, to 50 digits
def series(x, k, sign):
    """x^k/k! and every second term after it."""
    term = D(1)
    for i in range(1, k + 1):
        term = term * x / i
    total, n = term, k
    while term and abs(term) > abs(total) * D('1e-58'):
        term = term * x * x / ((n + 1) * (n + 2)) * sign
        n += 2
        total += term
    return total


def turn(angle):
    """A quarter turn."""
    return {'DEG': D(90), 'RAD': PI / 2, 'GRD': D(100)}[angle]


def reduced(x, angle):
    """How many quarter turns x is, and the rest in radians."""
    with decimal.localcontext() as c:
        c.prec = 200 if angle != 'RAD' else 110
        q = turn(angle)
        n = (x / q).to_integral_value(decimal.ROUND_HALF_EVEN)
        r = x - n * q
        return int(n) % 4, +(r / q * PI / 2)


def sin(x, angle='RAD', more=0):
    n, r = reduced(x, angle)
    n = (n + more) % 4
    v = series(r, n % 2 ^ 1, -1)
    return -v if n >= 2 else v


def cos(x, angle='RAD'):
    return sin(x, angle, 1)


def atan(x):
    """In radians."""
    if abs(x) > 1:
        return (PI / 2).copy_sign(x) - atan(1 / x)
    for _ in range(5):
        x = x / (1 + (1 + x * x).sqrt())
    term, total, n = x, x, 1
    while term and abs(term) > D('1e-59') * abs(total):
        term = -term * x * x
        n += 2
        total += term / n
    return total * 32


def angle_to(x, y, angle):
    if not x:
        a = PI / 2 if y > 0 else -PI / 2 if y < 0 else D(0)
    else:
        a = atan(y / x)
        if x < 0:
            a += -PI if y < 0 else PI
    return a / (PI / 2) * turn(angle)


def ln(x):
    if x <= 0:
        raise Wrong(DOMAIN)
    return x.ln()


def exp(x):
    if x > 300:
        raise Wrong(BIG)
    return x.exp() if x > -400 else D(0)


def sinh(x):
    return series(x, 1, 1) if abs(x) < 1 else (exp(x) - exp(-x)) / 2


def cosh(x):
    return (exp(x) + exp(-x)) / 2


def tanh(x):
    return D(1).copy_sign(x) if abs(x) > 100 else sinh(x) / cosh(x)


def log1p(x):
    """ln(1+x), also if x is small."""
    if abs(x) > D('0.1'):
        return ln(1 + x)
    z = x / (x + 2)
    return 2 * series_odd(z)


def series_odd(z):
    term, total, n = z, z, 1
    while term and abs(term) > D('1e-59') * abs(total):
        term *= z * z
        n += 2
        total += term / n
    return total


def asinh(x):
    a = abs(x)
    return log1p(a + a * a / (1 + (1 + a * a).sqrt())).copy_sign(x) if x else x


def acosh(x):
    if x < 1:
        raise Wrong(DOMAIN)
    t = x - 1
    return log1p(t + (t * (t + 2)).sqrt())


def atanh(x):
    if abs(x) >= 1:
        raise Wrong(DOMAIN)
    return series_odd(x) if abs(x) < D('0.1') else ln((1 + x) / (1 - x)) / 2


def tan(x, angle):
    c = cos(x, angle)
    if angle != 'RAD' and not reduced(x, angle)[1] and reduced(x, angle)[0] % 2:
        raise Wrong(DOMAIN)
    return sin(x, angle) / c


def asin(x, angle):
    if abs(x) > 1:
        raise Wrong(DOMAIN)
    return angle_to(((1 - x) * (1 + x)).sqrt(), x, angle)


def acos(x, angle):
    if abs(x) > 1:
        raise Wrong(DOMAIN)
    return angle_to(x, ((1 - x) * (1 + x)).sqrt(), angle)


def sqrt(x):
    if x < 0:
        raise Wrong(DOMAIN)
    return x.sqrt()


def whole(x):
    return abs(x) >= 10 ** 16 or x == x.to_integral_value()     # (beyond its 17 digits the ROM has nothing behind the point)


def odd(x):
    return x % 2 in (1, -1) if abs(x) < 10 ** 40 else False


def power(y, x):
    """y to the x."""
    if not y:
        if x < 0:
            raise Wrong(ZERO)
        return D(0) if x else D(1)
    if y < 0 and not whole(x):
        raise Wrong(DOMAIN)
    v = exp(x * ln(abs(y))) if not whole(x) or abs(x) > 400 else abs(y) ** int(x)
    return -v if y < 0 and odd(x) else v


def root(n, y):
    """The n-th root of y."""
    if not n:
        raise Wrong(ZERO)
    if not y:
        if n < 0:
            raise Wrong(ZERO)
        return D(0)
    if y < 0 and not (whole(n) and odd(n)):
        raise Wrong(DOMAIN)
    return exp(ln(abs(y)) / n).copy_sign(y)


def cbrt(y):
    return root(D(3), y)


def log10(x):
    if x <= 0:
        raise Wrong(DOMAIN)
    return x.log10()


def divide(y, x):
    if not x:
        raise Wrong(ZERO)
    return y / x


def mod(y, x):
    if not x:
        raise Wrong(ZERO)
    with decimal.localcontext() as c:
        c.prec = 300
        return y % x                                        # (Decimal's has the sign of y, as this calculator's)


def count(x):
    if x < 0 or not whole(x):
        raise Wrong(DOMAIN)
    return int(x)


def factorial(x):
    n = count(x)
    if n > 69:
        raise Wrong(BIG)
    v = 1
    for i in range(2, n + 1):
        v *= i
    return D(v)


def npr(n, r):
    n, r = count(n), count(r)
    if r > n:
        return D(0)
    v = D(1)
    for i in range(r):
        v *= n - i
        if v >= D('1e100'):
            raise Wrong(BIG)
    return v


def ncr(n, r):
    n, r = count(n), count(r)
    if r > n:
        return D(0)
    v = 1
    for i in range(1, min(r, n - r) + 1):
        v = v * (n - i + 1) // i
        if v >= 10 ** 100:
            raise Wrong(BIG)
    return D(v)


def change(y, x):
    return divide((x - y) * 100, y)


def rounded(x, n=12):
    """To n digits, half up."""
    with decimal.localcontext() as c:
        c.prec, c.rounding = n, decimal.ROUND_HALF_UP
        return +x


def whole_part(x):
    return x.to_integral_value(decimal.ROUND_DOWN)


def dms(x):
    """12.5 is 12.3000: degrees become d.mmss"""
    s = abs(rounded(x * 3600))
    d = whole_part(s / 3600)
    s -= d * 3600
    m, s = divmod(s, 60)
    return (d + m / 100 + s / 10000).copy_sign(x)


def deg(x):
    s = abs(rounded(x * 10000))
    d = whole_part(s / 10000)
    s -= d * 10000
    m, s = divmod(s, 100)
    return (d + m / 60 + s / 3600).copy_sign(x)


# ---------------------------------------------------------------- numbers that know how far off the ROM's may be
class Unsure(Exception):
    """The answer hangs on digits that the ROM doesn't have: is 1E-17 whole, or 0? The test leaves such a row of keys."""


class Num:
    def __init__(self, v, e=D(0)):
        self.v, self.e = v, e


def work(f, *nums, loss=D(0)):
    """f of some numbers, and how far off the ROM's answer may be: what its numbers were off already, what this way costs, as a part of the answer, and the last digit."""
    if f in (factorial, npr, ncr, power, root) and any(n.e and abs(n.v - n.v.to_integral_value()) <= n.e for n in nums):
        raise Unsure                                        # is it whole?
    def at(values):
        try:
            return f(*values)
        except Wrong as w:
            return w.args[0]
    values = [n.v for n in nums]
    v, e = at(values), D(0)
    for i, n in enumerate(nums):
        for d in (n.e, -n.e):
            if not d:
                continue
            w = at(values[:i] + [n.v + d] + values[i + 1:])
            if isinstance(v, str) or isinstance(w, str):
                if v != w:
                    raise Unsure
            else:
                e = max(e, abs(w - v)) if i == 0 else e + abs(w - v)
    if isinstance(v, str):
        raise Wrong(v)
    return tidy(v, e + abs(v) * loss + (D(1).scaleb(v.adjusted() // 2 * 2 - 16) * 2 if v else 0))


def tidy(v, e):
    """Beyond 1E100 is Overflow, and below 1E-99 is 0. And if there is nothing in the 15th digit and behind it but what was lost on the way, it goes."""
    if v:
        v = v.quantize(D(1).scaleb(v.adjusted() - 45)).normalize()
        digit = D(1).scaleb(v.adjusted() // 2 * 2 - 12)   # the 13th or 14th digit
        short = v.quantize(digit)
        off, room = abs(v - short), digit * D('0.005')
        if off + e < room:
            v, e = short, D(0)
        elif off - e < room:
            e += off + room                                 # (the ROM's may be this one or that one)
    if abs(v) + e >= D('1e100'):
        if abs(v) - e < D('1e100'):
            raise Unsure
        raise Wrong(BIG)
    if v and abs(v) - e < D('1e-99'):
        if abs(v) + e >= D('1e-99'):
            raise Unsure
        return Num(D(0))
    return Num(v, e)


ANGLED = {'sin': sin, 'cos': cos, 'tan': tan, 'asin': asin, 'acos': acos, 'atan': lambda x, a: angle_to(D(1), x, a)}
PLAIN = {'sinh': sinh, 'cosh': cosh, 'tanh': tanh, 'asinh': asinh, 'acosh': acosh, 'atanh': atanh, 'sqrt': sqrt, 'cbrt': cbrt, 'log': log10,
         '10^': lambda x: power(D(10), x) if x < 100 else exp(D(999)), 'ln': ln, 'e^': exp, 'abs': abs}
ATONCE = {'^2': lambda x: x * x, '^3': lambda x: x ** 3, '^-1': lambda x: divide(D(1), x), '!': factorial, '%': lambda x: x / 100, 'Rnd': rounded,
          'DMS': dms, 'DEG': deg, '-': lambda x: -x}
TWOS = {'+': lambda y, x: y + x, '-': lambda y, x: y - x, '*': lambda y, x: y * x, '/': divide, 'mod': mod, '^': power, 'root': root, 'nPr': npr,
        'nCr': ncr, 'chg%': change}
RANK = {'OR': 3, 'XOR': 4, 'AND': 5, '+': 6, '-': 6, '*': 7, '/': 7, 'mod': 7, 'nPr': 8, 'nCr': 8, 'chg%': 8, '>P': 8, '>R': 8, 'sign': 9, '^': 10, 'root': 10}


# ---------------------------------------------------------------- PRO's whole numbers
def signed(n, bits, yes=True):
    return n - (1 << bits) if yes and n >> (bits - 1) else n


def pro_two(name, y, x, bits, s):
    y, x = signed(y % (1 << bits), bits, s), signed(x, bits, s)
    if name in ('/', 'mod'):
        if not x:
            raise Wrong(ZERO)
        q = abs(y) // abs(x)
        r = abs(y) % abs(x)
        v = (-q if (y < 0) != (x < 0) else q) if name == '/' else -r if y < 0 else r
    else:
        v = {'+': y + x, '-': y - x, '*': y * x, 'AND': y & x, 'OR': y | x, 'XOR': y ^ x}[name]
    return v % (1 << bits)


def pro_one(name, x, bits, s):
    top, all_ = 1 << (bits - 1), (1 << bits) - 1
    return {'NOT': ~x, '-': -x, 'SHL': x << 1, 'SHR': signed(x, bits, s) >> 1, 'ROL': x << 1 | x >> (bits - 1), 'ROR': x >> 1 | (x & 1) * top}[name] & all_


def grouped(t, n, by):
    return t if len(t) <= n else grouped(t[:-n], n, by) + by + t[-n:]


def based(n, base):
    return {10: f'{n:d}', 16: f'{n:X}', 8: f'{n:o}', 2: f'{n:b}'}[base]


def pro_shown(n, base, bits):
    t = based(n, base)
    if base == 16:
        return grouped(t.zfill(bits // 4), 4, ' ')
    if base == 2:
        return grouped(t.zfill(bits), 4, ' ')
    return grouped(t, 3, ',' if base == 10 else ' ')


# ---------------------------------------------------------------- how a number is written
def written(v, mode):
    """NORM, SCI, ENG or SI, with 12 digits at the most."""
    if not v:
        return '0'
    v = rounded(v)
    sign, digits, _ = v.as_tuple()
    digits = ''.join(map(str, digits)).rstrip('0')
    e = v.adjusted()
    shown = 0 if mode == 'NORM' and -4 <= e < 12 else e - e % 3 if mode in ('ENG', 'SI') else e
    before = e - shown + 1                                  # how many digits stand before the point
    if before <= 0:
        t = '0.' + '0' * -before + digits
    else:
        digits = digits.ljust(before, '0')
        t = digits[:before] + ('.' + digits[before:] if digits[before:] else '')
    if shown:
        letter = {9: 'G', 6: 'M', 3: 'k', -3: 'm', -6: 'u', -9: 'n', -12: 'p'}.get(shown) if mode == 'SI' else None
        t += letter or f'e{shown}'
    return '-' * sign + t


# ---------------------------------------------------------------- the sum
class Operand:
    """A number that stands in the sum, with its text. rank: the last thing that was done in it was a sign of this rank, and nothing is around it, as in 2+3.
    tail: a name stands behind it, or a power, so a ^ behind that would be read wrong."""
    def __init__(self, text, num, rank=None, tail=False):
        self.text, self.num, self.rank, self.tail = text, num, rank, tail

    def bracketed(self):
        return Operand(f'({self.text})', self.num)

    def for_power(self):
        return self.bracketed() if self.tail or self.text[:1] == '-' else self


class Level:
    """What stands behind one parenthesis that is open: [(the number, the sign behind it)], and the number that is there now, or None."""
    def __init__(self, name=''):
        self.name, self.waits, self.now = name, [], None


def spaced(sign):
    return f' {sign} ' if sign[0].isalpha() or sign[0] == '>' else sign


class Calculator:
    PAD = dict(zip('uiojklm', '4561230'))

    def __init__(self):
        self.layout, self.back, self.angle, self.mode, self.hyp = 'sci', 'sci', 'DEG', 'NORM', False
        self.base, self.bits, self.signs = 10, 32, True
        self.m, self.ans = Num(D(0)), Num(D(0))
        self.pm, self.pm_set = 0, False
        self.before, self.done = [], None                   # the sums that were, and the one that still stands there
        self.stack, self.lastx, self.lift = [Num(D(0)) for _ in range(4)], Num(D(0)), True     # X Y Z T
        self.second = self.wrong = None
        self.clear()
        self.fresh = 'bare'

    # ---- what there is
    @property
    def x(self):
        return self.stack[0]

    @x.setter
    def x(self, n):
        self.stack[0] = n

    def clear(self):
        """A new sum begins."""
        if self.done:
            self.before = (self.before + [self.done])[-5:]
        self.done = None
        self.levels = [Level()]
        self.typing = None                                  # the number that is being typed, as text
        self.fresh = ''                                     # 'result': = was just pressed. 'bare': the number has no text. 'settled': the next digit begins anew
        self.ended = ''                                     # the text of a sum that is done
        self.second = None

    def text(self):
        if self.ended:
            return self.ended
        t = ''
        for level in self.levels:
            t += level.name
            for operand, sign in level.waits:
                t += (operand.text + spaced(sign)) if operand else '-'
            t += level.now.text if level.now else ''
        return t + (self.typing or '')

    def zero(self):
        return 0 if self.layout == 'pro' else Num(D(0))

    def show(self, n):
        if self.layout == 'pro':
            return based(n, self.base)
        t = written(n.v, self.mode)
        if n.e and (written(n.v + n.e, self.mode) != t or written(n.v - n.e, self.mode) != t):
            raise Unsure                                    # (it lies just between two numbers of 12 digits, or nearly all of it was taken away)
        return t

    # ---- a key
    def key(self, k):
        """k: one character. '\r' is Enter, '\x1b' Esc, '\b' Backspace."""
        self.wrong = None
        what = self.find(k) or (self.find(k.swapcase()) if k.isalpha() else None)
        if not what:
            return
        try:
            what()
        except Wrong as w:
            self.wrong = w.args[0]
            if self.layout != 'rpn':
                self.clear()
                self.x = self.zero()
            self.typing, self.lift = None, True

    def find(self, k):
        """What the button with this key does."""
        rpn, pro = self.layout == 'rpn', self.layout == 'pro'
        if k in self.PAD:
            k = self.PAD[k]
        if k in '0123456789' or pro and k in 'ABCDEFabcdef':
            return lambda: self.digit(k.upper())
        both = {'\x1b': self.clr, '\b': self.backspace, '\r': self.enter, '[': lambda: self.memory('STO'), '{': lambda: self.memory('M+'), '}': lambda: self.memory('M-'),
                ']': lambda: self.constant('M', self.pm if pro else self.m), '/': lambda: self.two('/'), '*': lambda: self.two('*'), 'p': lambda: self.two('*'), '-': lambda: self.two('-'),
                ';': lambda: self.two('-'), '=': lambda: self.two('+'), '+': lambda: self.two('+'), '?': lambda: self.two('mod'), '`': self.to_pro}
        if not rpn:
            both |= {'(': lambda: self.function(''), ')': self.close}
        if pro:
            both |= {c: lambda b=b: self.set_base(b) for c, b in zip('htgy', (16, 10, 8, 2))}
            both |= {'&': lambda: self.two('AND'), '|': lambda: self.two('OR'), '^': lambda: self.two('XOR'), 'w': self.word, 's': self.sign_mode}
            both |= {c: lambda f=f: self.at_once(f) for c, f in zip('~n,.<>', ('NOT', '-', 'SHL', 'SHR', 'ROL', 'ROR'))}
            return both.get(k)
        both |= {c: lambda f=f: self.function(f) for c, f in zip('sctSCTrgbGB&|', ('sin', 'cos', 'tan', 'asin', 'acos', 'atan', 'sqrt', 'log', 'ln', '10^', 'e^', 'cbrt', 'abs'))}
        both |= {c: lambda f=f: self.two(f) for c, f in zip('^RwW$zZ', ('^', 'root', 'nPr', 'nCr', 'chg%', '>P', '>R'))}
        both |= {c: lambda f=f: self.at_once(f) for c, f in zip('D@#f!%yY', ('DMS', '^2', '^3', '^-1', '!', '%', 'Rnd', 'RAN'))}
        both |= {'q': lambda: self.constant('pi', tidy(PI, D('1e-17'))), 'Q': lambda: self.constant('e', tidy(D(1).exp(), D('1e-16'))), 'h': self.toggle_hyp, 'd': self.drg, 'E': self.next_mode,
                 '.': self.point, 'e': self.exponent, 'n': self.sign, '~': self.to_rpn}
        if rpn:
            both |= {'a': lambda: self.constant('', self.lastx), 'v': lambda: self.roll(1), 'V': lambda: self.roll(-1), 'x': self.swap}
        else:
            both |= {'a': lambda: self.constant('Ans', self.ans)}
        return both.get(k)

    # ---- the modes
    def toggle_hyp(self):
        self.hyp = not self.hyp

    def drg(self):
        self.angle = {'DEG': 'RAD', 'RAD': 'GRD', 'GRD': 'DEG'}[self.angle]

    def next_mode(self):
        self.mode = {'NORM': 'SCI', 'SCI': 'ENG', 'ENG': 'SI', 'SI': 'NORM'}[self.mode]

    def sign_mode(self):
        self.signs = not self.signs

    def set_base(self, b):
        self.settle()
        self.base = b

    def word(self):
        self.settle()
        self.bits = {8: 16, 16: 32, 32: 8}[self.bits]
        cut = self.pm % (1 << self.bits)
        self.pm_set |= cut != self.pm
        self.pm = cut
        self.x %= 1 << self.bits
        if self.levels[-1].now:
            self.levels[-1].now.num %= 1 << self.bits
        if self.fresh in ('settled', 'result'):
            self.clear()
            self.fresh = 'bare'

    def to_rpn(self):
        self.leave()
        self.layout = 'rpn' if self.layout == 'sci' else 'sci'

    def to_pro(self):
        self.leave()
        if self.layout != 'pro':
            self.back, self.layout = self.layout, 'pro'
            self.pm, self.pm_set = self.as_whole(self.m), False
            self.x = self.as_whole(self.x)
        else:
            self.layout = self.back
            if self.pm_set:
                self.m = Num(D(signed(self.pm, self.bits, self.signs)))
            self.x = Num(D(signed(self.x, self.bits, self.signs)))

    def as_whole(self, n):
        if n.e and int(n.v + n.e) != int(n.v - n.e):
            raise Unsure
        return int(n.v) % (1 << self.bits)

    def leave(self):
        """What is under way is done first, and the value goes along."""
        self.equals()
        self.clear()
        self.fresh, self.lift = 'bare', True

    # ---- a number that is being typed
    def begin(self):
        if self.typing is None:
            self.operand_begins()
            self.typing = ''

    def operand_begins(self):
        if self.layout == 'rpn':
            self.end_typing()
            if self.lift:
                self.stack = [self.stack[0]] + self.stack[:3]
            self.lift = True
            return
        self.end_typing()
        if self.fresh:
            self.clear()
        if self.levels[-1].now:
            self.sign_key('*')                              # 2 pi

    def digit(self, d):
        if self.layout == 'pro':
            if int(d, 16) >= self.base:
                return
            self.begin()
            t = (self.typing if self.typing != '0' else '') + d
            if int(t, self.base) < 1 << self.bits:
                self.typing = t
                self.x = int(t, self.base)
            return
        self.begin()
        t = self.typing
        mantissa, e, tens = t.partition('e')
        if e:
            if len(tens.lstrip('-')) < 2:
                self.typing = t + d
            return
        plain = mantissa.lstrip('-').replace('.', '')
        if len(plain.lstrip('0')) >= 12 or len(plain) >= 20:
            return
        self.typing = (t[:-1] if t.lstrip('-') == '0' else t) + d

    def point(self):
        self.begin()
        if '.' not in self.typing and 'e' not in self.typing:
            self.typing += '.' if self.typing.lstrip('-') else '0.'

    def exponent(self):
        self.begin()
        if 'e' not in self.typing:
            self.typing += 'e' if self.typing else '1e'

    def backspace(self):
        if self.typing is not None:
            self.typing = self.typing[:-1]
            if self.typing in ('', '-'):
                self.no_number()
            elif self.layout == 'pro':
                self.x = int(self.typing, self.base)
        elif self.layout == 'rpn':
            self.stack = self.stack[1:] + [self.stack[3]]
            self.lift = True

    def no_number(self):
        self.typing, self.lift = None, False
        self.x = self.zero()

    def end_typing(self):
        if self.typing is None:
            return
        t, self.typing, self.lift = self.typing, None, True
        if self.layout == 'pro':
            n = int(t, self.base)
        else:
            mantissa, _, tens = t.partition('e')
            try:
                n = tidy(D(mantissa) * D(10) ** int(tens if tens.lstrip('-') else 0), D(0))
            except Wrong:
                self.levels[-1].now = None
                raise
            n.e = D(0)
        self.x = n
        if self.layout != 'rpn':
            self.levels[-1].now = Operand(t, n)

    def settle(self):
        """The number that is there is ready. If nothing waits for it, the next digit begins a new sum."""
        self.end_typing()
        if self.layout != 'rpn' and not self.fresh and len(self.levels) == 1 and not self.levels[0].waits and self.levels[0].now:
            self.fresh = 'settled'

    def first(self):
        """Nothing was done yet, and a 0 is shown: a minus is the sign of the number that comes."""
        if self.fresh == 'bare' and not (self.x.v if isinstance(self.x, Num) else self.x):
            self.clear()

    def sign(self):
        if self.typing is not None:
            mantissa, e, tens = self.typing.partition('e')
            if e:
                self.typing = mantissa + e + (tens[1:] if tens[:1] == '-' else '-' + tens)
            else:
                self.typing = mantissa[1:] if mantissa[:1] == '-' else '-' + mantissa
        elif self.layout == 'rpn':
            self.x = Num(-self.x.v, self.x.e)
        elif self.first() or not self.levels[-1].now and not self.fresh:
            self.minus()
        else:
            self.at_once('-')

    # ---- the sum with parentheses
    def operand(self):
        """The number that a sign or an x^2 works on, or None if one is still expected."""
        self.end_typing()
        if self.fresh:
            how = self.fresh
            if how == 'settled':
                self.fresh = ''
            else:
                self.clear()
                self.levels[0].now = Operand('Ans' if how == 'result' else self.show(self.x), self.x)
        return self.levels[-1].now

    def minus(self):
        """A sign before a number. A second one takes it away."""
        waits = self.levels[-1].waits
        if waits and waits[-1][0] is None:
            waits.pop()
        else:
            self.room()
            waits.append((None, 'sign'))

    def take_back(self, level):
        """The last sign goes. The number before it is there again, if it had one. In PRO it may be too long by now."""
        now, _ = level.waits.pop()
        if now:
            if self.layout == 'pro':
                now.num %= 1 << self.bits
            self.x = now.num
        return now

    def room(self):
        if sum(len(v.waits) for v in self.levels) + len(self.levels) - 1 >= 15:
            raise Wrong(DEEP)

    def apply(self, name, y, x):
        """A sign, or a sign before a number, or >P: its first answer."""
        self.second = None
        if name == 'sign':
            return pro_one('-', x, self.bits, self.signs) if self.layout == 'pro' else Num(-x.v, x.e)
        if self.layout == 'pro':
            return pro_two(name, y, x, self.bits, self.signs)
        if name == '>P':                                    # y is the left one, and x the right one
            r = work(lambda y, x: (x * x + y * y).sqrt(), y, x)
            self.second = 'Angle:', work(lambda y, x: angle_to(x, y, self.angle), y, x)
            return r
        if name == '>R':                                    # the angle and the distance
            self.near('sin', y)
            v = work(lambda t, r: r * self.angled('cos', t), y, x, loss=D('1e-15'))
            self.second = 'y:', work(lambda t, r: r * self.angled('sin', t), y, x, loss=D('1e-15'))
            return v
        loss = D(0)
        if name in ('^', 'root'):
            loss = D('2e-14') + (abs(x.v) * 1 if name == '^' and abs(x.v) < 10 ** 6 else D(1)) * D('1e-15') * 3
        if name == 'root' and y.v:
            loss += D('1e-14') / abs(y.v)
        if name == '^' and not whole(x.v):
            loss += D('1e-15') * 300
        if name in ('nCr', 'nPr'):
            loss = D('4e-15')
        return work(TWOS[name], y, x, loss=loss)

    def collapse(self, rank):
        """All that goes before a sign of this rank is done: the last one first."""
        level = self.levels[-1]
        while level.waits:
            left, sign = level.waits[-1]
            if RANK[sign] < rank or RANK[sign] == rank == 10:
                return
            n = self.apply(sign, left and left.num, level.now.num)
            level.now = Operand((left.text + spaced(sign) if left else '-') + level.now.text, n, RANK[sign])
            level.waits.pop()
            self.x = n

    def two(self, sign):
        if self.typing and self.typing[-1] == 'e' and sign in '+-':      # 2.5e-6 and 2.5e+6
            if sign == '-':
                self.sign()
            return
        if self.layout == 'rpn':
            self.end_typing()
            y, x = self.stack[1], self.stack[0]
            v = self.apply(sign, y, x)
            self.lastx, self.lift = x, True
            if self.second:
                self.stack[:2] = [v, self.second[1]]
            elif sign == 'chg%':
                self.x = v
            else:
                self.stack = [v] + self.stack[2:] + [self.stack[3]]
            self.second = None
            return
        if sign == '-' and not self.first() and self.typing is None and not self.fresh and not self.levels[-1].now:
            return self.minus()
        self.sign_key(sign)

    def sign_key(self, sign):
        now = self.operand()
        level = self.levels[-1]
        while not now:
            if not level.waits:
                if len(self.levels) > 1:
                    return                                  # an open parenthesis: the key does nothing
                now = Operand(self.show(self.x), self.x)
            else:
                now = self.take_back(level)                 # another sign in its place
        rank = RANK[sign]
        if now.rank and now.rank < rank:
            now = now.bracketed()
        if rank == 10:
            now = now.for_power()
        level.now = now
        self.collapse(rank)
        self.room()
        level.waits.append((level.now, sign))
        level.now = None

    def function(self, name):
        rpn = self.layout == 'rpn'
        if not rpn:
            self.operand_begins()
        if self.hyp and name in ('sin', 'cos', 'tan', 'asin', 'acos', 'atan'):
            name, self.hyp = name + 'h', False
        if rpn:
            self.end_typing()
            v = self.one(name, self.x)
            self.lastx, self.x, self.lift = self.x, v, True
            return
        self.room()
        self.levels.append(Level(name + '('))

    def one(self, name, x):
        self.second = None
        if name in ANGLED:
            self.near(name, x)
            return work(lambda v: self.angled(name, v), x, loss=D('1e-15'))
        return work(PLAIN[name], x, loss=D('2e-14'))

    def near(self, name, angle):
        if name in ('sin', 'cos', 'tan') and angle.e > D('0.1'):
            raise Unsure                                    # (of an angle as large as that nobody knows how far round it goes)

    def angled(self, name, v):
        """What is a multiple of a quarter turn, as near as it can be typed, is one."""
        if self.angle == 'RAD' and name in ('sin', 'cos', 'tan') and v:
            if abs(v) >= D('1e16'):
                raise Wrong(DOMAIN)
            n, r = reduced(v, 'RAD')
            if abs(r) < abs(v) * D('1e-13'):
                if abs(r) > abs(v) * D('1e-16'):
                    raise Unsure
                v = (v / (PI / 2)).to_integral_value()
                return ANGLED[name](v * 90, 'DEG')
        return ANGLED[name](v, self.angle)

    def close(self):
        self.end_typing()
        if self.fresh or len(self.levels) == 1 or not self.levels[-1].now:
            return
        self.close_one()

    def close_one(self):
        self.collapse(0)
        level = self.levels.pop()
        now, self.second = level.now, None
        if level.name != '(':
            now = Operand('', self.one(level.name[:-1], now.num))
        self.x = now.num
        self.levels[-1].now = Operand(f'{level.name}{level.now.text})', now.num, tail='^' in level.name)

    def equals(self):
        if self.layout == 'rpn':
            return self.end_typing()
        if self.fresh in ('result', 'bare'):
            return
        self.operand()
        while True:
            level = self.levels[-1]
            if level.now:
                if len(self.levels) == 1:
                    break
                self.close_one()
            elif level.waits:                               # a sign with nothing behind it goes
                level.now = self.take_back(level)
            elif len(self.levels) > 1:
                self.levels.pop()
            else:
                return
        self.collapse(0)
        self.ended = self.text() + '='
        self.fresh = 'result'
        if self.layout == 'sci':
            self.ans = self.x
            self.done = self.ended, self.show(self.x)

    def at_once(self, name):
        if self.hyp and name == 'DMS':
            name, self.hyp = 'DEG', False
        if self.layout == 'rpn':
            self.end_typing()
            x = self.x
            v = work(lambda y, x: y * x / 100, self.stack[1], x) if name == '%' else self.at_once_of(name, x)
            self.lastx, self.x, self.lift = x, v, True
            return
        now = self.operand() or Operand(self.show(self.x), self.x)
        waits, self.second = self.levels[-1].waits, None
        if self.layout == 'pro':
            n = pro_one(name, now.num, self.bits, self.signs)
        elif name == '%' and waits and waits[-1][1] in ('+', '-'):
            n = work(lambda y, x: y * x / 100, waits[-1][0].num, now.num)
        else:
            n = self.at_once_of(name, now.num)
        self.x = n
        if name[0] in '^!%':
            self.levels[-1].now = Operand(now.for_power().text + name, n, tail=True)
        else:
            self.levels[-1].now = Operand(f'{name}({now.text})', n)

    def at_once_of(self, name, x):
        self.second = None
        if name == 'RAN':
            raise Unsure
        if name == '-':
            return Num(-x.v, x.e)
        if name == 'Rnd':
            r = {rounded(x.v), rounded(x.v + x.e), rounded(x.v - x.e)}
            if len(r) > 1:
                raise Unsure
            return tidy(rounded(x.v), D(0))
        if name in ('DMS', 'DEG') and x.e:
            k = 3600 if name == 'DMS' else 10000
            if len({rounded((x.v + d) * k) for d in (0, x.e, -x.e)}) > 1:
                raise Unsure
        return work(ATONCE[name], x, loss=D('4e-15') if name == '!' else D('6e-16'))

    def constant(self, name, n):
        self.operand_begins()
        self.x = n
        if self.layout != 'rpn':
            self.levels[-1].now = Operand(name, n)

    def memory(self, what):
        self.settle()
        if self.layout == 'pro':
            x = self.x if what != 'M-' else -self.x
            self.pm = x if what == 'STO' else (self.pm + x) % (1 << self.bits)
            self.pm_set = True
        else:
            self.m = self.x if what == 'STO' else work(lambda y, x: y + x if what == 'M+' else y - x, self.m, self.x)
        self.lift = True

    def enter(self):
        if self.layout == 'rpn':
            self.end_typing()
            self.stack = [self.stack[0]] + self.stack[:3]
            self.lift = False
        else:
            self.equals()

    def clr(self):
        if self.typing is not None:
            return self.no_number()
        self.clear()
        self.stack = [self.zero()] + ([Num(D(0)) for _ in range(3)] if self.layout == 'rpn' else self.stack[1:])
        self.lift = False

    def roll(self, n):
        self.end_typing()
        self.stack = self.stack[n:] + self.stack[:n]
        self.lift = True

    def swap(self):
        self.end_typing()
        self.stack[:2] = self.stack[1::-1]
        self.lift = True

    def reset(self):
        """RESET: the sum is gone, and the rest is there."""
        self.clear()
        self.typing = self.wrong = None
        self.fresh, self.lift, self.hyp = 'bare', True, False

    # ------------------------------------------------------------ the screen: 24 rows of 80, and '~' before a letter that is dark on light
    def value(self):
        return self.wrong or self.typing or self.show(self.x)

    def screen(self):
        cells = [[' '] * 80 for _ in range(24)]

        def put(r, c, t, dark=False):
            for i, ch in enumerate(t):
                cells[r][c + i] = ('~' if dark else '') + ch

        def right(r, end, t):
            put(r, end - len(t) + 1, t)
        rpn, pro = self.layout == 'rpn', self.layout == 'pro'
        top = ['CALCULATOR'] + (['PRO', f'{self.bits} BITS', 'SIGNED' if self.signs else 'UNSIGNED'] if pro else
                                ['RPN'] * rpn + [self.angle, self.mode] + ['HYP'] * self.hyp + ['M'] * bool(self.m.v))
        put(0, 0, (' ' + '   '.join(top)).ljust(80), True)
        put(23, 0, ('  The marked line is what you type in      ` back' if pro else "  Shift: the upper one of two      ~ with parentheses   ` programmer's" if rpn else
                    "  Shift: the upper one of two      ~ RPN      ` programmer's").ljust(80), True)
        put(8, 0, '-' * 80)
        if pro:
            rows = [('DEC', 10), ('+/-', 0), ('HEX', 16), ('OCT', 8), ('BIN', 2)]
            for i, (name, base) in enumerate(rows):
                put(1 + i, 31, ('>' if base == self.base else ' ') + name)
                if self.wrong and base == self.base:
                    right(1 + i, 77, self.wrong)
                elif base:
                    right(1 + i, 77, pro_shown(self.x, base, self.bits))
                else:
                    right(1 + i, 77, f'{signed(self.x, self.bits):,}')
            if self.pm:
                put(2, 1, 'M')
                right(2, 24, pro_shown(self.pm, 16 if self.base == 2 else self.base, self.bits))
            self.put_sum(right, 7, 77)
        elif rpn:
            if self.m.v:
                put(2, 1, 'M')
                right(2, 40, self.show(self.m))
            put(3, 1, 'LASTx')
            right(3, 40, self.show(self.lastx))
            for i, name in enumerate('TZYX'):
                put(2 + i, 46, name)
                right(2 + i, 77, self.value() if name == 'X' else self.show(self.stack[3 - i]))
        else:
            put(1, 1, 'Before')
            for i, (t, v) in enumerate(self.before, 7 - len(self.before)):
                room = 39 - len(v)
                put(i, 1, t if len(t) <= room else t[:room - 2] + '..')
                right(i, 40, v)
            if self.m.v:
                put(2, 46, 'M')
                right(2, 77, self.show(self.m))
            if self.second:
                put(4, 46, self.second[0])
                right(4, 77, self.show(self.second[1]))
            self.put_sum(right, 5, 36)
            right(6, 77, self.value())
        self.buttons(put)
        return cells

    def put_sum(self, right, row, room):
        t = self.text()
        t = t[:-1] if t.endswith(' ') else t
        right(row, 77, t if len(t) <= room else '..' + t[2 - room:])

    def buttons(self, put):
        """As the screens have them that Robb approved."""
        left, last = {
            'sci': ((FUNCTIONS[0], FUNCTIONS[1], FUNCTIONS[2], FUNCTIONS[3].replace('LASTx', 'Ans'), '[STO ]RCL {M+ }M- ~RPN `PRO'), ('CLR', '<--', '(', ')')),
            'rpn': ((FUNCTIONS[0], FUNCTIONS[1], FUNCTIONS[2], FUNCTIONS[3], '[STO ]RCL {M+ }M- ~(_) `PRO'), ('CLR', '<--:DROP', 'vRdn:Rup', 'xx<>y')),
            'pro': (('hHEX tDEC gOCT yBIN wBITS sS/U', '&AND |OR ^XOR ~NOT nNEG ?mod', ',SHL .SHR <ROL >ROR', ' A  B  C  D  E  F'.replace('  ', ' ').strip(), '[STO ]RCL {M+ }M- - `SCI'), ('CLR', '<--', '(', ')'))}[self.layout]
        pro = self.layout == 'pro'

        def button(row, col, label, key='', wide=5, dark=True, shown=None):
            name, _, upper = label.partition(':')
            at = 1 + 7 * col + (col > 5)
            put(10 + 3 * row, at, (' ' * ((wide - len(name)) // 2) + name).ljust(wide if wide == 5 else 18), dark) if dark else put(10 + 3 * row, at + (wide - len(name)) // 2, name)
            put(10 + 3 * row, at + (wide if wide == 5 else 18), key)
            put(9 + 3 * row, at + (wide - len(upper)) // 2, upper)
        for r, line in enumerate(left):
            for c, b in enumerate(line.split(' ')):
                if pro and r == 3:
                    button(r, c, b, dark=10 + c < self.base)
                elif b != '-':
                    b = b.replace('_', ' ')
                    button(r, c, b[1:] if b != '%' else b, b[0] if b != '%' else '')
        for r, line in enumerate(('789/', '456*', '123-', '0.e+')):
            for c, b in enumerate(line):
                upper = {v: ':' + k for k, v in self.PAD.items()}.get(b, '')
                if b.isdigit():
                    button(r, 6 + c, b + upper, dark=not pro or int(b) < self.base)
                elif b == 'e' or b == '.':
                    if not pro:
                        button(r, 6 + c, 'EXP' if b == 'e' else b, 'e' if b == 'e' else '')
                else:
                    button(r, 6 + c, b, {'*': 'p', '-': ';', '+': '='}.get(b, ''))
        for r, b in enumerate(last):
            button(r, 10, b[1:] if b[0] in 'vx' else b, b[0] if b[0] in 'vx' else ['Esc', 'BS', '', ''][r])
        if not pro:
            button(4, 6, '+/-', 'n')
            button(4, 7, 'mod', '?')
        button(4, 8, 'ENTER' if self.layout == 'rpn' else '=', 'Ent', 19)


FUNCTIONS = ('hhyp ssin:asin ccos:acos ttan:atan dDRG DDMS', 'rsqrt:root ^x^y f1/x glog:10^x bln:e^x qpi:e', '@x^2 #x^3 &cbrt !x! wnPr:nCr ||x|', '% $chg% z>P:>R yRnd:RAN aLASTx EMODE')


# ---------------------------------------------------------------- the manual's examples
def examples():
    """(layout, what, keys, answer) of each example in the manual. tools/build_simulator.py has them for the page's list."""
    text = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'docs', 'calculator.md')).read()
    text = text[text.index('\n## Examples'):text.index('\n## How exact')]
    for title, part in re.findall(r'\n\*\*(With parentheses|RPN|PRO)\*\*\n(.*?)(?=\n\*\*(?:RPN|PRO)\*\*\n|$)', text, re.S):
        for what, keys, answer in re.findall(r'^\| (\*\*.*?) \| `(.*?)` \| (.*?) \|$', part, re.M):
            yield {'With parentheses': 'sci', 'RPN': 'rpn', 'PRO': 'pro'}[title], what, keys.replace('⏎', '\r'), answer
