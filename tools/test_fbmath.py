#!/usr/bin/env python3
"""banks/languages/float-basic/fbmath.asm, the decimal numbers of ROM bank 2's BASIC, held to tools/ref_fbmath.py byte for byte.

    python3 tools/test_fbmath.py            the whole test: about a million sums
    python3 tools/test_fbmath.py 20000      fewer random ones

It assembles fbmtest.asm, which takes requests over the UART, and runs it on the model. Each sum
is checked against the reference, and the reference's + - * / against Fractions: so the ROM's answers
are the nearest. Reading and printing are checked against the reference's way of doing them, and
then how near those come is measured and printed.
"""
import os
import math
import random
import subprocess
import sys
from fractions import Fraction

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import harness_vmh11                    # noqa: E402
import places                                             # noqa: E402
import ref_fbmath as ref                # noqa: E402

ROOT = harness_vmh11.ROOT
ERRS = {ord('O'): 'OV', ord('D'): 'DZ', ord('F'): 'FC'}


def build():
    subprocess.run([sys.executable, os.path.join(HERE, 'asm.py'), places.rom('fbmtest.asm')],
                   check=True, capture_output=True)
    harness_vmh11.build()


def model(requests):
    """Send the requests (bytes), and get back what the ROM answers, with the steps it took."""
    symbols = harness_vmh11.symbols('fbmtest')
    keys = bytes(c for b in requests for c in (65 + (b >> 4), 65 + (b & 15)))   # each byte as two letters
    data = b'0 %d 0\n0 %d\n' % (200_000 * len(requests) + 1_000_000, len(keys)) + keys
    p = subprocess.run([harness_vmh11.MODEL, 'run', places.rom('fbmtest.bin'), str(symbols['KEY']),
                        str(symbols['DONE']), str(0xFFFF), '0', '0', 'lsr', str(symbols['EMIT0'])],
                       input=data, capture_output=True, env=dict(os.environ, **harness_vmh11.watched('fbmtest')))
    if p.returncode or harness_vmh11.faults(p.stderr):
        raise RuntimeError(f'model: exit {p.returncode}: {p.stderr[-300:]!r}')
    head, rest = p.stdout.split(b'\n', 1)
    ended, looks, n, ns = head.split()
    steps = int(next(line for line in p.stderr.split(b'\n') if line.isdigit()))
    return rest[:int(n)], ended, steps


class Reader:
    def __init__(self, data):
        self.data, self.at = data, 0

    def byte(self):
        self.at += 1
        return self.data[self.at - 1]

    def number(self):
        """Four bytes, or an error's name."""
        if self.byte() == 0xEE:
            return ERRS[self.byte()]
        return self.raw()

    def raw(self):
        return tuple(self.byte() for _ in range(4))


def nb(n):
    return bytes(n)


# ---- numbers to test with ----
def rnd_decimal(r, elo=1, ehi=255):
    return (r.randrange(256), r.randrange(256), r.randrange(256), r.randint(elo, ehi))


def rnd_whole(r):
    return ref.whole(r.randrange(65536))


def edges():
    out = [ref.ZERO]
    for v in (1, -1, 2, -2, 3, 10, 100, 255, 256, 257, 1000, 16383, 16384, 32767, -32767, -32768, -32766, 12345, -255, -256):
        out.append(ref.whole(v))
    for e in (1, 2, 3, 127, 128, 129, 130, 152, 153, 230, 253, 254, 255):
        for m in (0x000000, 0x000001, 0x7FFFFF, 0x7FFFFE, 0x400000, 0x555555):
            for s in (0, 0x80):
                out.append((m & 0xFF, m >> 8 & 0xFF, (m >> 16) | s, e))
    for q in (Fraction(1, 2), Fraction(1, 10), Fraction(1, 3), Fraction(2, 3), Fraction(32768), Fraction(-32769), Fraction(65536),
              Fraction(32767, 2), Fraction(-1, 2), Fraction(99999), Fraction(1000000), Fraction(999999), Fraction(9999995, 10)):
        out.append(ref.nearest(q))
    return out


def near(r, n):
    """A number a few bits from n: to make the subtraction cancel, and the sums tie."""
    if n[3] == 0:
        return ref.whole((ref.exact(n) + r.randint(-3, 3)) % 65536)
    m = (n[2] & 0x7F) << 16 | n[1] << 8 | n[0]
    m = (m + r.randint(-4, 4)) & 0x7FFFFF
    e = n[3]
    if r.random() < 0.3:
        e = max(1, min(255, e + r.randint(-25, 25)))
    return (m & 0xFF, m >> 8 & 0xFF, (m >> 16) | (n[2] & 0x80) ^ (r.randrange(2) << 7), e)


def pairs(r, count):
    ed = edges()
    for a in ed:
        for b in ed:
            yield a, b
    for _ in range(count):
        kind = r.randrange(6)
        if kind == 0:
            yield rnd_whole(r), rnd_whole(r)
        elif kind == 1:
            yield rnd_decimal(r), rnd_decimal(r)
        elif kind == 2:
            a = rnd_decimal(r, 100, 160)
            yield a, near(r, a)
        elif kind == 3:
            yield rnd_whole(r), rnd_decimal(r, 110, 150)
        elif kind == 4:
            a = rnd_decimal(r, 120, 140)
            yield a, rnd_decimal(r, a[3] - 26, a[3] - 22)        # half a bit down, and near it
        else:
            yield r.choice(ed), rnd_decimal(r)


# ---- the tests ----
def run_batches(requests, answer, check, size=30000):
    """requests: a list of (bytes, what to check). Sent in batches, read back by answer(reader, what)."""
    bad = 0
    steps = 0
    for at in range(0, len(requests), size):
        batch = requests[at:at + size]
        out, ended, s = model(b''.join(q for q, _ in batch) + b'\0')
        steps += s
        rd = Reader(out)
        for q, what in batch:
            got = answer(rd, what)
            if not check(what, got):
                bad += 1
                if bad <= 10:
                    print('  wrong:', what, got)
    return bad, steps


def test_tens():
    out, _, _ = model(b'\x0a\0')
    rd = Reader(out)
    got = [rd.raw() for _ in range(39)]
    want = ref.tens()
    nearest = [ref.nearest(10 ** n) for n in range(39)]
    print(f'powers of ten: {sum(g == w for g, w in zip(got, want))} of 39 as the reference makes them, '
          f'{sum(w == n for w, n in zip(want, nearest))} of 39 the nearest')
    return got == want and want == nearest


OPS = [(1, ref.add, '+'), (2, ref.sub, '-'), (3, ref.mul, '*'), (4, ref.div, '/')]


def test_sums(r, count):
    ok = True
    ps = list(pairs(r, count))
    for code, fn, name in OPS:
        reqs = [(bytes([code]) + nb(a) + nb(b), (a, b, fn(a, b))) for a, b in ps]
        bad, steps = run_batches(reqs, lambda rd, w: rd.number(), lambda w, g: g == w[2])
        print(f'W {name} T: {len(reqs)} sums, {bad} wrong, {steps / len(reqs):.0f} steps each with the UART')
        ok = ok and not bad
    reqs = [(bytes([5]) + nb(a) + nb(b), (a, b, ref.cmp(a, b))) for a, b in ps]
    bad, _ = run_batches(reqs, lambda rd, w: rd.byte(), lambda w, g: g == w[2])
    print(f'compare: {len(reqs)}, {bad} wrong')
    return ok and not bad


def test_whole(r, count):
    ns = edges() + [rnd_decimal(r, 100, 150) for _ in range(count)] + [rnd_whole(r) for _ in range(count // 10)]
    ns += [ref.nearest(Fraction(r.randint(-40000, 40000), r.choice((1, 2, 4, 10)))) for _ in range(count)]
    # the edges of TOINT's range, and sizes past it whose low 16 bits look small
    ns += [ref.nearest(Fraction(v, d)) for v in (32767, 32768, 32769, 65535, 65536, 65537, 65314, 98304)
           for d in (1, 2) for v in (v, -v)]
    ok = True
    for code, fn, name in ((6, ref.toint, 'TOINT'), (7, ref.mkwhole, 'MKWHOLE')):
        reqs = [(bytes([code]) + nb(n), (n, fn(n))) for n in ns]
        bad, _ = run_batches(reqs, lambda rd, w: rd.number(), lambda w, g: g == w[1])
        print(f'{name}: {len(reqs)}, {bad} wrong')
        ok = ok and not bad
    return ok


def text_of(rd):
    n = rd.byte()
    return bytes(rd.byte() for _ in range(n))


def six(q):
    """The true value q to 6 digits, as the text NUMTXT would make if it never erred: for counting."""
    q = abs(q)
    s = '%.5e' % q                      # (floats have 53 bits: plenty for 6 digits of a 24-bit number,
    d, ex = s.split('e')                #   but '%.5e' rounds the float's ties its own way)
    d = d.replace('.', '').rstrip('0') or '0'
    k = int(ex) + 1
    if -1 <= k <= 6:
        if k >= len(d):
            return (d + '0' * (k - len(d))).encode()
        if k > 0:
            return (d[:k] + '.' + d[k:]).encode()
        return ('.' + '0' * -k + d).encode()
    e = k - 1
    return (d[0] + ('.' + d[1:] if len(d) > 1 else '') + 'E' + ('+' if e >= 0 else '-') + '%02d' % abs(e)).encode()


def test_print(r, count):
    ns = [n for n in edges() if n[3]] + [rnd_decimal(r) for _ in range(count)]
    ns += [ref.nearest(Fraction(r.randint(1, 10 ** 7), 10 ** r.randint(0, 12))) for _ in range(count)]
    ns += [ref.nearest(Fraction(r.randint(1, 999999)) * Fraction(10) ** r.randint(-38, 32)) for _ in range(count)]
    ns = [n for n in ns if n != 'OV' and n[3]]
    reqs = [(bytes([8]) + nb(n), (n, ref.numtxt(n))) for n in ns]
    bad, steps = run_batches(reqs, lambda rd, w: text_of(rd), lambda w, g: g == w[1])
    off = sum(ref.numtxt(n) != six(ref.exact(n)) for n in ns)
    print(f'printing: {len(reqs)}, {bad} not as the reference, {steps / len(reqs):.0f} steps each; '
          f'{off} ({100 * off / len(ns):.2f}%) not the true value to 6 digits')
    return not bad


def texts(r, count):
    yield from (b'0', b'1', b'1.0', b'.5', b'2.5', b'32767', b'32768', b'-1', b'1E38', b'1.7E38', b'1.70141E38', b'1E39',
                b'1E-38', b'2.9E-39', b'1E-40', b'0.0001', b'123456789', b'1234567890123', b'.1E1', b'1E', b'1E+', b'1E-',
                b'1.5E+2X', b'.', b'..5', b'1..5', b'00012.34000', b'9' * 30, b'.' + b'0' * 50 + b'1', b'1E99', b'1E-99',
                b'3.14159265', b'6.02E23', b'1.6E-19', b'16777216', b'16777217', b'65535', b'65536')
    for _ in range(count):
        digits = ''.join(r.choice('0123456789') for _ in range(r.randint(1, 12)))
        p = r.randint(0, len(digits))
        s = digits[:p] + ('.' if r.random() < 0.7 else '') + digits[p:]
        if r.random() < 0.4:
            s += 'E' + r.choice(['', '+', '-']) + str(r.randint(0, 45))
        yield s.encode()


def test_read(r, count):
    ts = [t for t in texts(r, count) if len(t) < 250]
    reqs = [(bytes([9, len(t)]) + t, (t, ref.fread(t))) for t in ts]

    def answer(rd, w):
        a = rd.byte()
        if a == 0xEE:                   # too big: the error comes at once
            return (0, w[1][1], ERRS[rd.byte()])
        i = rd.byte()
        n = rd.number()
        return (a, i, n)

    def check(w, g):
        a, i, n = w[1]
        return g[0] == a and (a == 1 or g[1] == i and g[2] == n) and (a == 0 or g[1] == 0)
    bad, steps = run_batches(reqs, answer, check)
    # how near the reading comes: the number it reads against the nearest to the text's true value
    off = [0, 0, 0]
    for t in ts:
        a, i, n = ref.fread(t)
        if a or n == 'OV':
            continue
        q = Fraction(t[:i].decode().replace('E', 'e')) if i else 0
        best = ref.mkwhole(ref.nearest(q)) if q <= ref.exact((255, 255, 127, 255)) else 'OV'
        if best == 'OV' or n == best:
            off[0] += 1
            continue
        u = ulps(n, best)
        off[min(u, 2)] += 1
    print(f'reading: {len(reqs)}, {bad} not as the reference, {steps / len(reqs):.0f} steps each; '
          f'the nearest {off[0]}, one bit off {off[1]}, more {off[2]}')
    return not bad


def ulps(a, b):
    """How many of the last bit a and b are apart (decimal or whole, the same sign)."""
    def key(n):
        if n[3] == 0:
            n = ref.nearest(ref.exact(n))
        if n == ref.ZERO:
            return 0
        v = n[3] << 23 | (n[2] & 0x7F) << 16 | n[1] << 8 | n[0]
        return -v if n[2] & 0x80 else v
    return abs(key(a) - key(b))


FUNCS = [(11, ref.fint, 'INT'), (12, ref.sqr, 'SQR'), (13, ref.sin, 'SIN'), (14, ref.cos, 'COS'),
         (15, ref.tan, 'TAN'), (16, ref.atn, 'ATN'), (17, ref.log, 'LOG'), (18, ref.exp, 'EXP')]


def args(r, count):
    """Numbers to try a function of one number on."""
    out = edges()
    for _ in range(count):
        kind = r.randrange(4)
        out.append(rnd_decimal(r) if kind == 0 else rnd_whole(r) if kind == 1 else
                   rnd_decimal(r, 120, 160) if kind == 2 else rnd_decimal(r, 128, 152))
    return out


# the true values, to count how near the functions come: Python's own, in 53 bits, are near
# enough to tell the 24-bit ones apart
TRUE = {'SIN': math.sin, 'COS': math.cos, 'TAN': math.tan, 'ATN': math.atan, 'LOG': math.log, 'EXP': math.exp}


def nearness(name, x, got):
    """How many of the last bit got is from the true value, or None if there is no true one."""
    if isinstance(got, str) or name not in TRUE:
        return None
    try:
        true = TRUE[name](float(ref.exact(x)))
    except (ValueError, OverflowError):
        return None
    want = ref.nearest(Fraction(true))
    return None if isinstance(want, str) else ulps(got, want)


def test_funcs(r, count):
    """Each function against the reference, to the byte. (The reference is the same sums in the
    same order, so the ROM must match it exactly.) And how near the answers come to the true
    values: for SIN, COS and TAN up to 8192, and above"""
    ok = True
    for op, fn, name in FUNCS:
        xs = args(r, count)
        worst = {}
        def check(x, g):
            d = nearness(name, x, g)
            if d is not None:
                part = 'above 8192' if name in ('SIN', 'COS', 'TAN') and abs(ref.exact(x)) > 8192 else 'worst'
                worst[part] = max(worst.get(part, 0), d)
            return g == fn(x)
        bad, steps = run_batches([(bytes([op]) + bytes(x), x) for x in xs], lambda rd, x: rd.number(), check)
        near = ''.join(f', {k} {v} off' for k, v in sorted(worst.items(), key=lambda kv: kv[0] != 'worst'))
        print(f'{name}: {len(xs)} numbers, {bad} wrong, {steps // len(xs)} steps each{near}')
        ok = ok and not bad
    return ok


def test_round_trip(r, count):
    """A number printed, and the text read again, prints the same."""
    ns = [rnd_decimal(r, 2, 254) for _ in range(count)]
    bad = 0
    for n in ns:
        t = ref.numtxt(n)
        a, i, m = ref.fread(t)
        if a or i != len(t) or m == 'OV' or (ref.numtxt(m) if m[3] else ('%d' % abs(ref.exact(m))).encode()) != t:
            bad += 1
            if bad < 5:
                print('  round trip:', n, t, m)
    print(f'printed and read again: {len(ns)} numbers, {bad} that print differently the second time')
    return not bad


def main():
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 150000
    build()
    r = random.Random(1)
    ok = test_tens()
    ok = test_sums(r, count) and ok
    ok = test_whole(r, count // 5) and ok
    ok = test_print(r, count // 5) and ok
    ok = test_read(r, count // 2) and ok
    ok = test_round_trip(r, count // 5) and ok
    ok = test_funcs(r, count // 10) and ok
    print('all pass' if ok else 'FAILED')
    sys.exit(0 if ok else 1)


if __name__ == '__main__':
    main()
