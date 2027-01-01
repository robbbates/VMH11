#!/usr/bin/env python3
"""Test the calculator, ROM bank 28, against tools/ref_calc.py, a second calculator that shares no method with it.

    python3 tools/test_calc.py [PART ...] [--long] [--seed N]

The ROM runs on the fast model (tools/calc_bench.c), with a serial line that takes its real time.

    numbers     + - * / and mod: random numbers, and the nasty ones
    functions   every function at some hundred places: near 0, near 90 degrees, large angles, near 1 for ln, the ends of the range.
                It says how many digits are right at worst
    pro         PRO's whole numbers against Python's: each sign, in 8, 16 and 32 bits, signed and not
    examples    the examples in docs/calculator.md, and some that have to come out whole
    reset       RESET in the middle of anything: M, Ans, the stack, the last sums and the modes are there, as before the last key or after it
    ahead       rows of keys typed ahead as fast as the line goes: none is lost
    times       how long each key takes, until the answer is on the screen
    keys        random keys in each layout, and from one to another: does each of the two terminals show what the second calculator does?
"""
import argparse
import copy
import ctypes
import os
import random
import re
import subprocess
import sys
from decimal import Decimal as D

import harness_vmh11 as harness
import places
import ref_calc as ref
import test_editor as editor

ROOT = harness.ROOT
CLOCK = 7372800
SAID = {1: ref.DOMAIN, 2: ref.BIG, 3: ref.ZERO, 4: ref.DEEP}


def library():
    harness.build()
    so = os.path.join(ROOT, 'build', 'calc_bench.so')
    sources = [os.path.join(harness.HERE, f) for f in ('calc_bench.c', 'edit_bench.c', 'model.c')]
    if not os.path.exists(so) or os.path.getmtime(so) < max(os.path.getmtime(f) for f in sources + [harness.MODEL]):
        subprocess.run(['cc', '-O2', '-shared', '-fPIC', '-o', f'{so}.{os.getpid()}', sources[0]], check=True)
        os.replace(f'{so}.{os.getpid()}', so)
    lib = editor.typed_library(ctypes.CDLL(so))
    lib.cb_call.argtypes = [ctypes.c_uint] * 4 + [ctypes.c_ulonglong]
    lib.cb_call.restype = ctypes.c_longlong
    return lib


# ---------------------------------------------------------------- a number in RAM
def ten(x):
    """Its ten bytes: the sign and the power of 100, and nine digits of 100."""
    if not x:
        return bytes(10)
    p = x.adjusted() // 2
    n = int(ref.rounded(abs(x), 18).scaleb(16 - 2 * p).to_integral_value())
    return bytes([(128 if x < 0 else 0) + 64 + p] + [n // 100 ** (8 - i) % 100 for i in range(9)])


def number(b):
    b = bytes(b)
    if not b[0]:
        assert not any(b), f'a 0 is {b.hex()}'
        return D(0)
    assert b[1] and max(b[1:]) < 100, f'a number is {b.hex()}'
    n = 0
    for d in b[1:]:
        n = n * 100 + d
    v = D(n).scaleb(2 * ((b[0] & 127) - 64) - 16)
    return -v if b[0] & 128 else v


SENT = {'up': '\x1b[A', 'del': '\x1b[3~', 'f5': '\x1b[15~'}     # keys that are more than one byte, and do nothing


class Terminal(editor.Terminal):
    """The editor's two, and they know bold: one that doesn't, as Picoterm, shows the same letters."""
    def __init__(self, pico):
        super().__init__(pico)
        self.cells = [[' '] * 80 for _ in range(self.high)]
        self.bold, self.heavy = False, set()

    def feed(self, data):
        super().feed(data)

    def code(self, args, what):
        if what == 'm':
            if args == '1':
                assert not self.dark
                self.bold = True
                return
            self.bold = False
        super().code(args, what)


class Machine:
    """The ROM, and two terminals."""
    lib = None

    def __init__(self, seed=1):
        if not Machine.lib:
            Machine.lib = library()
        self.lib, self.s = Machine.lib, harness.symbols('calc')
        s = self.s
        self.lib.eb_start(places.rom('calc.bin').encode(), harness.watched('calc')['MODEL_WATCH'].encode(), seed, s['IDLE'], s['IDLE'], s['POLL'])
        self.ram = ctypes.cast(self.lib.eb_ram(), ctypes.POINTER(ctypes.c_uint8 * 65536)).contents
        self.lib.eb_reset()
        self.terminals = [Terminal(True), Terminal(False)]
        assert self.lib.eb_wait(100_000_000) > 0, 'it did not start'
        self.lib.eb_longest_clear()                         # (the 5 ms before its first screen don't count: nobody types then)
        self.wait()

    def wait(self, most=200_000_000):
        """Until all that was typed is done and shown. Gives the steps."""
        n = self.lib.eb_wait(most)
        out = ctypes.string_at(self.lib.eb_out(), self.lib.eb_out_len())
        self.lib.eb_out_clear()
        for t in self.terminals:
            t.feed(out.replace(b'\x1bc', b''))
        self.sent = len(out)
        assert n >= 0, 'it never came to rest'
        assert not self.lib.eb_faults(), 'the model found a fault: see above'
        assert not self.lib.eb_lost(), f'{self.lib.eb_lost()} keys were lost'
        far = self.lib.eb_longest()                         # the UART holds 16 keys, and they come every 640 steps
        assert far < 16 * 640, f'for {far} steps nobody looked for keys: ${self.lib.eb_longest_from():04X} to ${self.lib.eb_longest_at():04X}'
        return n

    def keys(self, k):
        b = b''.join(SENT.get(c, c).encode('latin-1') for c in k)
        self.lib.eb_send(b, len(b))
        return self.wait()

    def compare(self, calc, what):
        want = calc.screen()
        for t in self.terminals:
            for r in range(24):
                if t.cells[r] != want[r] and not (''.join(t.cells[r][1:3]) == '..' and t.cells[r][20:] == want[r][20:]):      # (a very long sum has lost its beginning)
                    raise AssertionError(f'{what}: {"Picoterm" if t.pico else "the page"} shows in row {r}\n{"".join(t.cells[r])}\nand not\n{"".join(want[r])}')

    def call(self, routine, v, w=D(0), angle=None):
        """One routine of the ROM: V and W in, V out, or what is wrong. 'X/Y' is X, entered at Y. And the steps that it took."""
        name, _, entry = routine.partition('/')
        s = self.s
        for cell, x in ((s['FA'], v), (s['FB'], w)):
            for i, b in enumerate(ten(x)):
                self.ram[0xFE00 + cell + i] = b
        if angle:
            self.ram[0xFE00 + s['ANG']] = s[{'DEG': 'K_90', 'RAD': 'K_PI2', 'GRD': 'K_100'}[angle]]
        n = self.lib.cb_call(s[entry or name], s['R_' + name], s['IDLE'], s['FAIL'], 100_000_000)
        assert n != -2, f'{routine} of {w} and {v} never came back'
        assert not self.lib.eb_faults(), 'the model found a fault: see above'
        if n == -1:
            return SAID[self.ram[0xFE00 + s['MSG']]], 0
        return number(self.ram[0xFE00 + s['FA']:0xFE00 + s['FA'] + 10]), n


# ---------------------------------------------------------------- the numbers and the functions
def typed(rng, low=-12, high=12, sign=False):
    """A number as somebody would type it: 1 to 12 digits."""
    n = rng.choice([1, 2, 3, 4, 6, 9, 12])
    x = D(rng.randrange(1, 10 ** n)).scaleb(rng.randint(low, high) - n + 1)
    return -x if sign and rng.random() < .5 else x


def inner(rng, low=-12, high=12, sign=False):
    """One that came out of something: all 17 digits."""
    x = D(rng.randrange(10 ** 16, 10 ** 17)).scaleb(rng.randint(low, high) - 16)
    return -x if sign and rng.random() < .5 else x


def both(*args, **kw):
    return lambda rng: (typed if rng.random() < .6 else inner)(rng, *args, **kw)


def ends(x):
    """Just beside x, on both sides."""
    return [x + s * D(10) ** -k * d for k in range(1, 12) for d in (1, 3) for s in (1, -1)] + [x]


def places_of(name):
    """Where to try a function: (random places, the nasty ones)."""
    angles = [D(a) + D(d).scaleb(-k) for a in (0, 30, 45, 60, 90, 180, 270, 360, 50, 100, 200, 720) for d in (1, -1) for k in range(1, 10)] + \
        [D(a) for a in range(0, 721, 15)] + [D(10) ** k for k in range(0, 16)] + [D('1e12') + 7, D('123456789012'), D('1e50'), D('9.99e99')]
    radians = [ref.rounded(ref.PI * k / 4, n) for k in range(1, 40) for n in (3, 6, 10, 12, 17)] + [D(k) for k in (1, 2, 3, 10, 22, 355, 1000, 10 ** 9, 10 ** 15)] + [D(10) ** -k for k in range(0, 60, 7)]
    tiny = [D(10) ** -k * d for k in (1, 2, 3, 8, 20, 49, 99) for d in (1, -1, 3)]
    return {
        'angle': (both(-3, 3, True), angles + [-a for a in angles[:20]] + tiny),
        'radian': (both(-3, 2, True), radians + [-a for a in radians[:20]] + tiny),
        'unit': (both(-6, -1, True), ends(D(1))[:0] + [x for x in ends(D(1)) + ends(D(-1)) + ends(D('.5')) + ends(D(0)) if abs(x) <= 1] + tiny),
        'any': (both(-60, 60, True), tiny + ends(D(1)) + [D('9.99999999999e99'), D('-1e-99')]),
        'plus': (both(-60, 60), [abs(x) for x in tiny] + ends(D(1)) + ends(D(10)) + ends(D(100)) + ends(D('1.25')) + ends(D('.75')) + [D('9.99999999999e99'), D(2), D(1000), D('1e50')]),
        'power': (both(-5, 1, True), ends(D(1)) + ends(D(0)) + [D(x) for x in (99, '99.5', '99.9999999999', -98, '-98.7', 50, 64, '.5')]),
        'small': (both(-5, 1, True), ends(D(1)) + ends(D(0)) + tiny + [D(x) for x in (2, 25, 24, 26, 100, 200, -200)]),
        'one': (both(0, 30), [x for x in ends(D(1)) if x >= 1] + [D('1e10'), D('1e11'), D('9e9'), D('1e99')]),
    }[name]


FUNCTIONS = [  # (name, the routine, where, what is right), with the angle's unit if it has one
    ('sqrt', 'FSQRT', 'plus', ref.sqrt), ('cbrt', 'FCBRT', 'any', ref.cbrt), ('log', 'FLOGU/FLOG', 'plus', ref.log10), ('ln', 'FLNU/FLN', 'plus', ref.ln),
    ('10^', 'FEXPE/FEXP', 'power', lambda x: ref.exp(x * D(10).ln())), ('e^', 'FEXPE', 'small', ref.exp),
    ('sinh', 'FSINH', 'small', ref.sinh), ('cosh', 'FCOSH', 'small', ref.cosh), ('tanh', 'FTANH', 'small', ref.tanh),
    ('asinh', 'FASINH', 'any', ref.asinh), ('acosh', 'FACOSH', 'one', ref.acosh), ('atanh', 'FATANH', 'unit', ref.atanh)]
for a in ('DEG', 'RAD', 'GRD'):
    for f, r in (('sin', 'FCOS/FSIN'), ('cos', 'FCOS'), ('tan', 'FTAN')):
        FUNCTIONS.append((f'{f} {a}', r, 'radian' if a == 'RAD' else 'angle', lambda x, f=f, a=a: getattr(ref, f)(x, a), a))


for a in ('DEG', 'RAD', 'GRD'):                             # (these three begin in works.asm, and end as every key does: at EVAL's end)
    for f, e, where in (('asin', 'EVAL/E_ASIN', 'unit'), ('acos', 'EVAL/E_ACOS', 'unit'), ('atan', 'EVAL/E_ATAN', 'any')):
        FUNCTIONS.append((f'{f} {a}', e, where, lambda x, f=f, a=a: ref.ANGLED[f](x, a), a))


def pairs(name, rng):
    """Two numbers for a key that takes two: y and x."""
    small = lambda: D(rng.choice([1, 2, 3, 4, 5, 7, 10, 12, 31, 64, 100, 255, 256, 300])) * rng.choice([1, 1, -1])
    if name == 'x^y':
        return rng.choice([(both(-3, 3)(rng), both(-3, 1, True)(rng)), (both(-3, 3, True)(rng), small()), (1 + both(-9, -3, True)(rng), both(2, 6, True)(rng))])
    if name == 'root':
        return rng.choice([(both(-2, 2, True)(rng), both(-20, 20)(rng)), (small(), both(-60, 60, True)(rng))])
    if name in ('nPr', 'nCr'):
        k = D(rng.randint(0, 40))
        return (k + rng.choice([0, 1, 5, 60, 1000, 123456]), k)
    return both(-5, 5, True)(rng), both(-5, 5, True)(rng)


TWO = [('x^y', 'E_POW', ref.power), ('root', 'E_ROOT', ref.root), ('nPr', 'E_NPR', ref.npr), ('nCr', 'E_NCR', ref.ncr), ('chg%', 'E_CHG', ref.change), ('>P', 'E_TOP', lambda y, x: (x * x + y * y).sqrt()),
       ('>R', 'E_TOR', lambda t, r: r * ref.cos(t, 'DEG'))]


def digits_right(got, want):
    """How many digits of got are right: 12.3 is the same as a part of 10^-12.3 that is wrong."""
    return 99. if got == want else float(-(abs(got - want) / abs(want)).log10()) if want else 0.


class Last:
    """The last of the 12 digits that are shown. If what is right lies nearly in the middle between two such numbers, a tiny error in the 17th
    digit decides which of them is shown: so now and then it is the neighbour. That can't be helped, but it is counted. Two away is wrong."""
    def __init__(self):
        self.all = self.off = 0

    def look(self, got, want, what):
        a, b = ref.rounded(got), ref.rounded(want)
        self.all += 1
        self.off += a != b
        assert abs(a - b) <= D(10) ** (want.adjusted() - 11), f'{what}: {got}, and not {want}'

    def __str__(self):
        return f'last digit off by one: {self.off} of {self.all}'


def test_numbers(m, rng, n):
    big = [D(x) for x in ('1', '-1', '0.1', '99', '100', '0.01', '9.9999999999999999', '99.999999999999999', '1e49', '1e-49', '3', '7', '0')]
    for i in range(n):
        x, y = (rng.choice(big) if rng.random() < .2 else rng.choice([typed, inner])(rng, -20, 20, True) for _ in 'xy')
        if rng.random() < .3 and y:
            x = y * (1 + D(rng.randint(-9, 9)).scaleb(-rng.randint(1, 16)))
        x, y = ref.rounded(x, 17), ref.rounded(y, 17)
        for name, want in (('FSUB', x - y), ('FSUB/FADD', x + y), ('FMUL', x * y)):
            got, _ = m.call(name, y, x)
            slack = D('1.1e-16') * (abs(want) if name == 'FMUL' else max(abs(x), abs(y)))
            assert abs(got - want) <= slack, f'{name} of {x} and {y}: {got}, and not {want}'
        if y:
            got, want = m.call('FDIV', y, x)[0], x / y
            assert abs(got - want) <= D('1.1e-16') * abs(want), f'{x} / {y}: {got}, and not {want}'
            got, want = m.call('FMOD', y, x)[0], ref.mod(x, y)
            assert abs(got - want) <= D('1e-17') * abs(want), f'{x} mod {y}: {got}, and not {want}'
    return f'{n} pairs of numbers, and + - * / mod of each'


def test_functions(m, rng, n):
    say = []
    for name, routine, where, right, *angle in FUNCTIONS:
        rand, nasty = places_of(where)
        worst, at, longest, slow, last = 99., None, 0, None, Last()
        for x in nasty + [rand(rng) for _ in range(n)]:
            x = ref.rounded(x, 17)
            try:
                want = right(x)
            except ref.Wrong as e:
                want = e.args[0]
            got, steps = m.call(routine, x, angle=angle[0] if angle else None)
            if name == 'tan RAD' and got == ref.DOMAIN and abs(ref.cos(x)) < abs(x) * D('1e-14'):
                continue
            if isinstance(want, str) or isinstance(got, str):
                if isinstance(got, str) and not isinstance(want, str) and abs(want) >= D('1e99') and got == ref.BIG:
                    continue
                if got == want or isinstance(want, str) and not isinstance(got, str) and want == ref.BIG and got >= D('1e100'):
                    continue
                raise AssertionError(f'{name}({x}): {got}, and not {want}')
            if steps > longest:
                longest, slow = steps, x
            if abs(want) < D('1e-99'):
                assert abs(got) < D('1.01e-99'), f'{name}({x}): {got}, and not {want}'
                continue
            if name.endswith('RAD') and abs(want) < abs(x) * D('1e-14'):        # (a multiple of pi, as near as it can be typed: there 0 is meant)
                assert abs(got) <= abs(x) * D('1e-14'), f'{name}({x}): {got}, and not {want}'
                continue
            good = digits_right(got, want)
            if good < worst:
                worst, at = good, x
            last.look(got, want, f'{name}({x})')
        say.append(f'{name:8} {worst:5.1f} digits at {at}   {longest / CLOCK * 1000:4.0f} ms at {slow}   {last}')
    for name, place, right in TWO:
        worst, at, longest, slow, last = 99., None, 0, None, Last()
        for _ in range(3 * n):
            y, x = (ref.rounded(v, 17) for v in pairs(name, rng))
            try:
                want = right(y, x)
                if abs(want) >= D('9.9999999999999e99'):
                    want = ref.BIG
                elif abs(want) < D('1e-99'):
                    want = D(0)
            except ref.Wrong as e:
                want = e.args[0]
            got, steps = m.call('EVAL/' + place, x, y, angle='DEG')
            if isinstance(want, str) or isinstance(got, str) or not want:
                assert got == want, f'{y} {name} {x}: {got}, and not {want}'
                continue
            if steps > longest:
                longest, slow = steps, (str(y), str(x))
            good = digits_right(got, want)
            if good < worst:
                worst, at = good, (str(y), str(x))
            last.look(got, want, f'{y} {name} {x}')
        say.append(f'{name:8} {worst:5.1f} digits at {at}   {longest / CLOCK * 1000:4.0f} ms at {slow}   {last}')
    return '\n    '.join(say)


# ---------------------------------------------------------------- keys
NUMBERS = ['7', '12', '0.5', '30', '45', '60', '90', '144', '27', '1e3', '2.5e-3', '100', '3', '2', '1', '0', '.25', '7.1e6', '50e-12', 'ui', 'jkl', '4n', '6en2', '123456789012345', '5\b6', '00', '0.0001']


def some_keys(rng, layout):
    """A few keys that somebody would press in this layout, and now and then any at all."""
    n = rng.random()
    if n < .35:
        return rng.choice(NUMBERS) if layout != 'pro' else ''.join(rng.choice('0123456789ABCDEFabcdef01uiojklm') for _ in range(rng.choice([1, 2, 3, 4, 8, 9, 20])))
    if n < .6:
        return rng.choice('+=-*/;p') if layout != 'pro' else rng.choice('+-*/?&|^')
    if layout == 'rpn' and n < .7:
        return rng.choice(['\r', '\r', 'v', 'V', 'x', 'a', '\b'])
    if n < .68:
        return rng.choice('()()\r')
    if n < .72:
        return rng.choice('[]{}')
    if n < .95:
        return rng.choice('sctSCTrgbGB&|^RwW$zZD@#f!%yqQanhdE' if layout != 'pro' else '~n,.<>wshtgy')
    if n < .97:
        return rng.choice('~`' if layout != 'pro' else '`')
    return rng.choice(['\x1b', '\x1b\x1b', '\b', 'up', 'del', 'f5', '"', 'H', 'N', 'F', 'P'] + [chr(c) for c in range(32, 127)])


def test_keys(m, rng, n):
    """n rows of keys. After each few of them the whole screen is held against the second calculator's."""
    count = left = 0
    for i in range(n):
        m = Machine(rng.randrange(1 << 30))
        calc, done = ref.Calculator(), []
        first = ['', '', '~', '`'][i % 4]
        try:
            for j in range(rng.choice([5, 10, 30, 60])):
                k = first if first else some_keys(rng, calc.layout)
                first = ''
                done.append(k)
                k = [k] if k in SENT else list(k)
                if k == ['\x1b', '\x1b']:
                    k = ['\x1b']
                try:
                    for c in k:
                        if c not in SENT:
                            calc.key(c)
                    calc.screen()
                except ref.Unsure:
                    left += 1
                    break
                m.keys(k)
                count += len(k)
                m.compare(calc, f'after {"".join(done)!r}')
        except AssertionError as e:
            raise AssertionError(f'{e}\nkeys: {done}') from None
    return f'{count} keys in {n} rows, and the screen was right after each few of them. ({left} rows were left where the answer hangs on a digit that nobody sees)'


def reading(m, row, left=38):
    """The number at the right end of a row."""
    return ''.join(m.terminals[0].cells[row][left:78]).strip()


def test_pro(m, rng, n):
    nasty = [0, 1, 2, 3, 7, 0x7F, 0x80, 0x81, 0xFF, 0x7FFF, 0x8000, 0xFFFF, 0x10000, 0x7FFFFFFF, 0x80000000, 0x80000001, 0xFFFFFFFF, 0xFFFFFFFE, 10, 100]
    count = 0
    for bits in (32, 8, 16):
        for signed in (True, False):
            m = Machine()
            m.keys('`h' + {32: '', 8: 'w', 16: 'ww'}[bits] + ('' if signed else 's'))

            def check(typed, want):
                nonlocal count
                count += 1
                got = [reading(m, r) for r in range(1, 6)]
                right = [f'{want:,}', f'{ref.signed(want, bits):,}', *(ref.pro_shown(want, b, bits) for b in (16, 8, 2))]
                assert got == right, f'{bits} bits, {"" if signed else "un"}signed, {typed!r}: {got}, and not {right}'
            for _ in range(n):
                y, x = (rng.choice(nasty) % (1 << bits) if rng.random() < .4 else rng.getrandbits(rng.randint(1, bits)) for _ in 'yx')
                for key, name in zip('+-*/?&|^', ('+', '-', '*', '/', 'mod', 'AND', 'OR', 'XOR')):
                    if x or name not in ('/', 'mod'):
                        k = f'{y:X}{key}{x:X}\r'
                        m.keys(k)
                        check(k, ref.pro_two(name, y, x, bits, signed))
                for key, name in zip('~n,.<>', ('NOT', '-', 'SHL', 'SHR', 'ROL', 'ROR')):
                    k = f'{y:X}{key}\r'
                    m.keys(k)
                    check(k, ref.pro_one(name, y, bits, signed))
    return f'{count} sums, each in four bases and with its sign'


WHOLE = [  # what a person expects to be whole, or exact
    ('.1+.2\r', '0.3'), ('s30\r', '0.5'), ('c90\r', '0'), ('c60\r', '0.5'), ('t45\r', '1'), ('10^3\r', '1000'), ('g1000\r', '3'), ('r144\r', '12'), ('&27\r', '3'),
    ('1/3*3-1\r', '0'), ('r2)@\r', '2'), ('2^10\r', '1024'), ('3R8\r', '2'), ('G3\r', '1000'), ('bQ\r', '1'), ('S.5\r', '30'), ('C.5\r', '60'), ('T1\r', '45'), ('5!\r', '120'),
    ('2q*3\r', '18.8495559215'), ('200+5%\r', '210'), ('100$110\r', '10'), ('5wm2\r', '20'), ('-2^2\r', '-4'), ('2^3^2\r', '512'), ('10^-3\r', '0.001'), ('7?3\r', '1'), ('n7?3\r', '-1'),
    ('12.5D', '12.3'), ('12.3hD', '12.5'), ('20D', '20'), ('1/3\rD', '0.2'), ('69!\r', '1.71122452428e98'), ('70!', ref.BIG), ('r-1\r', ref.DOMAIN), ('1/0\r', ref.ZERO),
    ('1e99*10\r', ref.BIG), ('1e-99/10\r', '0'), ('e99*9.99999999999\r', '9.99999999999e99'), ('2.5e-6*1e+3\r', '0.0025'), (16 * '(', ref.DEEP), ('dsq\r', '0'), ('dcq/2\r', '0'), ('hs0\r', '0')]


def test_examples(m, rng, n):
    of = list(ref.examples())
    assert len(of) >= 10
    for layout, what, keys, answer in of + [('sci', 'whole', k, v) for k, v in WHOLE]:
        m = Machine()
        m.keys({'sci': '', 'rpn': '~', 'pro': '`'}[layout] + keys)
        got = reading(m, *{'sci': (6, 46), 'rpn': (5, 47), 'pro': (3, 38)}[layout])
        assert got == answer, f'{what}: {keys!r} gives {got}, and not {answer}'
    return f'{len(of)} examples of the manual, and {len(WHOLE)} that have to be whole'


def test_reset(m, rng, n):
    between = 0
    for i in range(n):
        m, calc, done = Machine(rng.randrange(1 << 30)), ref.Calculator(), []
        try:
            for j in range(rng.choice([3, 10, 25])):
                k = ['', '', '~', '`'][i % 4] if not j else some_keys(rng, calc.layout)
                if k in SENT:
                    continue
                done.append(k)
                for c in k:
                    was = copy.deepcopy(calc)
                    calc.key(c)
                    last = c
                    calc.screen()
                m.keys(list(k))
            if not done or not done[-1]:
                continue
            # the last key once more, and RESET somewhere on the way
            was = copy.deepcopy(calc)
            calc.key(last)
            calc.screen()
            m.lib.eb_send(last.encode('latin-1'), 1)
            at = rng.choice([700, 3000, 20000, 200000, 1000000])
            at = rng.randrange(at)
            m.lib.eb_steps(at)
            s = m.s                                         # (for 3 thousandths of a second after each key the copy is being made, and is not whole: RESET just then is like switching on)
            whole = sum(m.ram[(s[p] << 8) + i] for p in ('KEPT', 'KEPT2') for i in range(240)) + 1 & 0xFFFF == m.ram[(s['KEPT2'] << 8) + 240] | m.ram[(s['KEPT2'] << 8) + 241] << 8
            m.lib.eb_reset()
            m.terminals = [Terminal(True), Terminal(False)]
            m.lib.eb_out_clear()
            m.lib.eb_wait(100_000_000)
            m.lib.eb_longest_clear()
            m.wait()
            if not whole:
                was = calc = ref.Calculator()
                between += 1
            was.reset()
            calc.reset()
            try:
                m.compare(was, 'before')
            except AssertionError:
                m.compare(calc, f'RESET {at} steps into the last of {done!r}')
        except ref.Unsure:
            continue
    return f'{n} times. ({between} of them came while the copy was being made)'


def test_ahead(m, rng, n):
    for i in range(n):
        m, calc, row = Machine(rng.randrange(1 << 30)), ref.Calculator(), ''
        try:
            for j in range(40):
                k = some_keys(rng, calc.layout)
                if k not in SENT and '\x1b' not in k and len(row) + len(k) < 200:
                    row += k
                    for c in k:
                        calc.key(c)
            calc.screen()
        except ref.Unsure:
            continue
        m.keys(row)
        m.compare(calc, f'after {row!r}, all at once')
    return f'{n} rows of up to 200 keys'


def test_times(m, rng, n):
    """From the key to the last byte on the screen, with numbers that have all their digits."""
    say = []
    for layout, what, before, key in [
            ('sci', 'a digit', '12', '3'), ('sci', '+', '12.3456789012', '+'), ('sci', 'another layout', '', '~'), ('sci', 'PRO', '', '`'),
            *(('rpn', name, '1.23456789012\r9.87654321098', k) for name, k in (('+', '+'), ('-', '-'), ('*', '*'), ('/', '/'), ('mod', '?'), ('x^y', '^'), ('root', 'R'), ('chg%', '$'), ('>P', 'z'), ('>R', 'Z'))),
            *(('rpn', name, '0.723456789012', k) for name, k in (('sin', 's'), ('cos', 'c'), ('tan', 't'), ('asin', 'S'), ('acos', 'C'), ('atan', 'T'), ('sinh', 'hs'), ('cosh', 'hc'), ('tanh', 'ht'), ('asinh', 'hS'), ('atanh', 'hT'),
                                                              ('sqrt', 'r'), ('cbrt', '&'), ('1/x', 'f'), ('x^2', '@'), ('x^3', '#'), ('log', 'g'), ('10^x', 'G'), ('ln', 'b'), ('e^x', 'B'), ('DMS', 'D'), ('DEG', 'hD'), ('Rnd', 'y'), ('RAN', 'Y'))),
            ('rpn', 'acosh', '1.723456789012', 'hC'), ('rpn', '69!', '69', '!'), ('rpn', '200 nCr 100', '200\r100', 'W'), ('rpn', '50 nPr 40', '50\r40', 'w'), ('rpn', 'nCr, the longest', '336\r168', 'W'),
            ('pro', '*', 'hFFFFFFFF*FFFFFFF7', '\r'), ('pro', '/', 'hFFFFFFF5/FFFFFFF7', '\r'), ('pro', 'HEX', '', 'h')]:
        m = Machine()
        m.keys({'sci': '', 'rpn': '~', 'pro': '`'}[layout] + before)
        m.keys(key[:-1])
        say.append(f'{layout} {what:18} {m.keys(key[-1]) / CLOCK * 1000:5.0f} ms, {m.sent:4} bytes')
    return '\n    '.join([''] + say)


PARTS = {'numbers': (test_numbers, 400, 10000), 'functions': (test_functions, 60, 2000), 'pro': (test_pro, 12, 1000), 'examples': (test_examples, 1, 1),
         'reset': (test_reset, 150, 5000), 'ahead': (test_ahead, 60, 1000), 'times': (test_times, 1, 1), 'keys': (test_keys, 200, 6000)}


def main():
    p = argparse.ArgumentParser()
    p.add_argument('parts', nargs='*')
    p.add_argument('--long', action='store_true')
    p.add_argument('--seed', type=int, default=1)
    a = p.parse_args()
    for name in a.parts or PARTS:
        test, short, long = PARTS[name]
        m = Machine(a.seed)
        print(f'{name}: {test(m, random.Random(a.seed), long if a.long else short)}', flush=True)


if __name__ == '__main__':
    main()
