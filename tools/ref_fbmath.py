#!/usr/bin/env python3
"""The decimal numbers of ROM bank 2's BASIC, in Python: what fbmath.asm must give, byte for byte.

A number is four bytes, L H X E (fbmath.asm says how). Here it is a tuple of the four.
    exact(n)        the number's value, as a Fraction (a whole number as an int)
    nearest(q)      the decimal number nearest to the Fraction q, ties to even: 'OV' if too big.
                    0 is the whole 0
    add sub mul div the sums, each the nearest to the exact answer ('OV', 'DZ')
    cmp toint mkwhole
    tens()          the table of powers of ten, as fbmath.asm's MKTENS makes it
    numtxt(n)       the text that NUMTXT makes for a decimal number: its size, 6 digits at most
    fread(text)     what FREAD reads: (A, how many characters, the number)

numtxt and fread follow the ROM's own way, step by step, so that the ROM can be held to them byte
for byte. How near they come to the true value is measured against Fractions in tools/test_fbmath.py.
"""
from fractions import Fraction

ZERO = (0, 0, 0, 0)


def whole(v):
    """The whole number v, -32768 to 32767."""
    v &= 0xFFFF
    return (v & 0xFF, v >> 8, 0, 0)


def exact(n):
    l, h, x, e = n
    if e == 0:
        v = l | h << 8
        return v - 65536 if v & 0x8000 else v
    m = (x | 0x80) << 16 | h << 8 | l
    q = Fraction(m, 1 << 24) * Fraction(2) ** (e - 128)
    return -q if x & 0x80 else q


def pack(sign, e, m):
    """sign 0 or 1, exponent e, mantissa m of 24 bits with its top bit 1: the four bytes."""
    if e > 255:
        return 'OV'
    if e < 1:
        return ZERO
    return (m & 0xFF, m >> 8 & 0xFF, (m >> 16 & 0x7F) | sign << 7, e)


def nearest(q):
    q = Fraction(q)
    if q == 0:
        return ZERO
    sign = 1 if q < 0 else 0
    q = abs(q)
    # q = f x 2^(e-128) with f from 1/2 up to 1
    e = 128 + q.numerator.bit_length() - q.denominator.bit_length()
    while q >= Fraction(2) ** (e - 128):
        e += 1
    while q < Fraction(2) ** (e - 129):
        e -= 1
    f = q / Fraction(2) ** (e - 128) * (1 << 24)       # 2^23 up to 2^24
    m, rest = divmod(f.numerator, f.denominator)
    rest = Fraction(rest, f.denominator)
    if rest > Fraction(1, 2) or rest == Fraction(1, 2) and m & 1:
        m += 1
    if m == 1 << 24:
        m >>= 1
        e += 1
    return pack(sign, e, m)


def add(w, t):
    return nearest(exact(w) + exact(t))


def sub(w, t):
    return nearest(exact(w) - exact(t))


def mul(w, t):
    return nearest(exact(w) * exact(t))


def div(w, t):
    if exact(t) == 0:
        return 'DZ'
    return nearest(Fraction(exact(w)) / exact(t))


def cmp(w, t):
    a, b = exact(w), exact(t)
    return 1 if a < b else 2 if a == b else 4


def toint(t):
    v = exact(t)
    i = int(v)                      # (int() drops the fraction towards 0)
    if not -32768 <= i <= 32767:
        return 'FC'
    return whole(i)


def mkwhole(t):
    v = exact(t)
    if v == int(v) and -32768 <= v <= 32767:
        return whole(int(v))
    return t


# ---- the powers of ten, made as MKTENS makes them: 32 bits of mantissa, 1.25 x and 2^3 each time ----
def round32(e, m32):
    """A mantissa of 32 bits (top bit 1) rounded to 24 as FPACK rounds it: its guard byte, no sticky bit."""
    m, g = m32 >> 8, m32 & 0xFF
    if g > 0x80 or g == 0x80 and m & 1:
        m += 1
        if m == 1 << 24:
            m >>= 1
            e += 1
    return pack(0, e, m)


_tens = None


def tens():
    global _tens
    if _tens is None:
        e, m = 129, 1 << 31
        _tens = []
        for n in range(39):
            _tens.append(round32(e, m))
            m += m >> 2
            if m >> 32:
                m >>= 1
                e += 1
            e += 3
    return _tens


def scale(t, dexp):
    """T x 10^dexp, as SCALE does it: 38 powers at most each time, each sum rounded."""
    while dexp:
        if dexp > 0:
            n = min(dexp, 38)
            dexp -= n
            t = mul(t, tens()[n])
        else:
            n = min(-dexp, 38)
            dexp += n
            t = div(t, tens()[n])
        if t == 'OV':
            return 'OV'
    return t


def fread(text):
    """text: bytes. (A, characters read, the number), as FREAD reads them."""
    i, m, dexp, dcnt, point, seen = 0, 0, 0, 0, False, False

    def at(j):
        return text[j] if j < len(text) else 0
    while True:
        c = at(i)
        if c == ord('.'):
            if point:
                break
            point = True
            i += 1
            continue
        if not ord('0') <= c <= ord('9'):
            break
        d = c - 48
        i += 1
        seen = True
        if dcnt == 0 and d == 0:
            if point and dexp != -128:
                dexp -= 1
            continue
        if dcnt < 9:
            dcnt += 1
            m = m * 10 + d
            if point and dexp != -128:
                dexp -= 1
        elif not point and dexp != 100:
            dexp += 1
    if not seen:
        return (1, 0, None)
    if at(i) == ord('E'):
        j, plus = 1, True
        if at(i + 1) == ord('+'):
            j = 2
        elif at(i + 1) == ord('-'):
            j, plus = 2, False
        if ord('0') <= at(i + j) <= ord('9'):
            i += j
            b = 0
            while ord('0') <= at(i) <= ord('9'):
                if b < 10:
                    b = b * 10 + at(i) - 48
                i += 1
            dexp = dexp + b if plus else dexp - b
            dexp = max(-128, min(127, dexp))
    if m == 0:
        return (0, i, ZERO)
    # M x 2^32 as a 32-bit mantissa: shift it up until its top bit is 1
    e, mm = 160, m
    while not mm >> 31:
        mm <<= 1
        e -= 1
    t = round32(e, mm)
    t = scale(t, dexp)
    if t == 'OV':
        return (0, i, 'OV')
    return (0, i, mkwhole(t))


def numtxt(t):
    """The text of the decimal number t's size (bytes), as NUMTXT makes it, or 'OV'."""
    l, h, x, e = t
    t = (l, h, x & 0x7F, e)
    adj = 0
    if e < 32:
        t = mul(t, tens()[38])
        adj = -38
    x0 = t
    u = t[3] - 1
    k = ((77 * u + 384) >> 8) - 39
    while True:
        n = 6 - k
        y = mul(x0, tens()[n]) if n >= 0 else div(x0, tens()[-n])
        ye = y[3]
        if ye >= 152:
            k += 1
            continue
        mm = (y[2] | 0x80) << 16 | y[1] << 8 | y[0]
        s = 152 - ye
        big = (mm >> (s - 1)) + 1 >> 1          # down s bits, and up by the last bit out
        if big < 100000:
            k -= 1
            continue
        if big > 1000000:
            k += 1
            continue
        if big == 1000000:
            big = 100000
            k += 1
        break
    k += adj
    d = str(big)
    d = d.rstrip('0')
    if -1 <= k <= 6:
        if k >= len(d):
            out = d + '0' * (k - len(d))
        elif k > 0:
            out = d[:k] + '.' + d[k:]
        else:
            out = '.' + '0' * -k + d
    else:
        ex = k - 1
        out = d[0] + ('.' + d[1:] if len(d) > 1 else '') + 'E' + ('+' if ex >= 0 else '-') + '%02d' % abs(ex)
    return out.encode()


# ============================================================ step 3: the functions
# Each is written as the ROM is to do it: one sum at a time, each rounded as add, sub, mul and div
# round. The ways and the coefficients are Cephes's single-precision ones (Stephen Moshier), which
# were made for this very arithmetic (24 bits, rounded to nearest), but for TAN's other half and
# the low parts of pi/4 and pi/2 in ATN, made here so that each stays within 2 in the last place.
# How near each comes is measured in tools/test_fbmath.py, which holds fbmath.asm to these to the byte.

import math


def K(s):
    """The number nearest to the decimal text s."""
    return nearest(Fraction(s))


ONE = whole(1)
HALF = K('0.5')
_PI = Fraction('3.14159265358979323846264338327950288')
FOPI = K('1.27323954473516')                    # 4/pi
DP1, DP2, DP3 = K('0.78515625'), K('2.4187564849853515625e-4'), K('3.77489497744594108e-8')   # pi/4, in 3 parts
SINC = [K('-1.9515295891E-4'), K('8.3321608736E-3'), K('-1.6666654611E-1')]
COSC = [K('2.443315711809948E-005'), K('-1.388731625493765E-003'), K('4.166664568298827E-002')]
TANC = [K(s) for s in ('9.38540185543E-3', '3.11992232697E-3', '2.44301354525E-2', '5.34112807005E-2',
                       '1.33387994085E-1', '3.33331568548E-1')]
COTC = [K(s) for s in ('0.0002504576057629127', '0.0020938044055227724', '0.022227342610609747',
                       '0.3333329719531859')]          # cot z = (1 - z^2 R(z^2)) / z, fitted here
L2E, C1, C2 = K('1.44269504088896341'), K('0.693359375'), K('-2.12194440e-4')   # ln 2 = C1 + C2
EXPC = [K(s) for s in ('1.9875691500E-4', '1.3981999507E-3', '8.3334519073E-3', '4.1665795894E-2',
                       '1.6666665459E-1', '5.0000001201E-1')]
LOGC = [K(s) for s in ('7.0376836292E-2', '-1.1514610310E-1', '1.1676998740E-1', '-1.2420140846E-1',
                       '1.4249322787E-1', '-1.6668057665E-1', '2.0000714765E-1', '-2.4999993993E-1',
                       '3.3333331174E-1')]
SQRTH = K('0.707106781186547524')
ATNC = [K('8.05374449538e-2'), K('-1.38776856032E-1'), K('1.99777106478E-1'), K('-3.33329491539E-1')]
T3P8, TP8 = K('2.414213562373095'), K('0.4142135623730950')        # tan 3pi/8, tan pi/8
P4H = nearest(_PI / 4)
P4L = nearest(_PI / 4 - exact(P4H))
P2H = nearest(_PI / 2)
P2L = nearest(_PI / 2 - exact(P2H))


def neg(v):
    if v[3]:
        return (v[0], v[1], v[2] ^ 0x80, v[3])
    return nearest(-exact(v)) if exact(v) == -32768 else whole(-exact(v))


def fabs(v):
    return neg(v) if exact(v) < 0 else v


def poly(z, cs):
    y = cs[0]
    for c in cs[1:]:
        y = add(mul(y, z), c)
    return y


def fint(v):
    """INT: the whole number at or below v."""
    import math
    return mkwhole(nearest(math.floor(exact(v))))


def _octant(x):
    """j and y = j, x x 4/pi dropped to a whole number and made even (Cephes)."""
    if x[3] >= 145:
        return 'FC', None
    j = int(exact(mul(FOPI, x)))
    if j & 1:
        j += 1
    if j >= 65536:
        return 'FC', None                       # (x 51472 or more: none of its fraction would be left)
    return j, nearest(j)


def _reduce(x, y):
    return sub(sub(sub(x, mul(y, DP1)), mul(y, DP2)), mul(y, DP3))


def sincos(v, cosine):
    x = fabs(v)
    minus = exact(v) < 0 and not cosine
    j, y = _octant(x)
    if j == 'FC':
        return 'FC'
    j &= 7
    if j > 3:
        minus = not minus
        j -= 4
    if cosine and j > 1:
        minus = not minus
    x = _reduce(x, y)
    z = mul(x, x)
    if (j in (1, 2)) != cosine:
        y = add(sub(mul(mul(poly(z, COSC), z), z), mul(HALF, z)), ONE)
    else:
        y = add(mul(mul(poly(z, SINC), z), x), x)
    return neg(y) if minus else y


def sin(v):
    return sincos(v, False)


def cos(v):
    return sincos(v, True)


def tan(v):
    x = fabs(v)
    j, y = _octant(x)
    if j == 'FC':
        return 'FC'
    z = _reduce(x, y)
    zz = mul(z, z)
    if j & 2:
        y = div(sub(mul(zz, poly(zz, COTC)), ONE), z)            # -cot z
    else:
        y = add(mul(mul(poly(zz, TANC), zz), z), z)
    return neg(y) if exact(v) < 0 else y


def exp(v):
    import math
    if abs(exact(v)) >= 128:
        return ZERO if exact(v) < 0 else 'OV'
    n = math.floor(exact(add(mul(L2E, v), HALF)))
    if n > 128:
        return 'OV'
    if n < -128:
        return ZERO
    z = nearest(n)
    x = sub(sub(v, mul(z, C1)), mul(z, C2))
    y = add(add(mul(poly(x, EXPC), mul(x, x)), x), ONE)
    if y[3] == 0:
        y = nearest(exact(y))                   # (EXP(0) comes out as the whole number 1)
    e = y[3] + n
    if e > 255:
        return 'OV'
    if e < 1:
        return ZERO
    return (y[0], y[1], y[2], e)


def log(v):
    if exact(v) <= 0:
        return 'FC'
    if v[3] == 0:
        v = nearest(exact(v))
    l, h, x, e = v
    e -= 128
    x = (l, h, x, 128)                          # the mantissa, 1/2 to 1
    if cmp(x, SQRTH) == 1:
        e -= 1
        x = sub(add(x, x), ONE)
    else:
        x = sub(x, ONE)
    z = mul(x, x)
    y = mul(mul(poly(x, LOGC), x), z)
    fe = whole(e)
    if e:
        y = add(y, mul(C2, fe))
    y = sub(y, mul(HALF, z))
    y = add(x, y)
    if e:
        y = add(y, mul(C1, fe))
    return y


def atn(v):
    x = fabs(v)
    if cmp(x, T3P8) == 4:
        y, lo, x = P2H, P2L, neg(div(ONE, x))
    elif cmp(x, TP8) == 4:
        y, lo, x = P4H, P4L, div(sub(x, ONE), add(x, ONE))
    else:
        y = lo = ZERO
    z = mul(x, x)
    c = mul(mul(poly(z, ATNC), z), x)
    if lo != ZERO:
        c = add(c, lo)
    y = add(y, add(c, x))
    return neg(y) if exact(v) < 0 else y


def sqr(v):
    """SQR: the nearest to the true square root."""
    q = exact(v)
    if q < 0:
        return 'FC'
    if q == 0:
        return ZERO
    q = Fraction(q)
    # the root to 30 bits more than needed, then nearest: there is never a tie. q x 4^s is
    # made a whole number of 120 bits or more, and its root is taken
    s = 0
    while q * (1 << 2 * s) < (1 << 120):
        s += 1
    n = q * (1 << 2 * s)
    n = n.numerator // n.denominator          # (a number this big drops nothing that counts)
    lo = math.isqrt(n)
    r = Fraction(lo, 1 << s)
    return mkwhole(nearest(r if lo * lo == q * (1 << 2 * s) else r + Fraction(1, 1 << (s + 2))))
