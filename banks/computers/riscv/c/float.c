/* Numbers with a point: %f %e %g, and the way back, strtod.

   A double is a whole number of 53 bits, times 2 so many times, or halved so many times. Both can be done on paper, exactly: the number is kept as a row of cells with nine decimal
   digits in each, and the whole row is doubled or halved. So no digit here is ever wrong, and nothing needs the compiler's slow sums with doubles. */
#include <ctype.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "print.h"

#define NINE 1000000000u
#define POINT 36                /* cells before the point, enough for the largest double, 1.8e308. Behind it 120 do, for the smallest */
void print_float(struct print *p, char c, double v) {
    union { double d; uint64_t n; } u = { v };
    uint32_t high = u.n >> 32, low = u.n;
    const char *sign = high >> 31 ? "-" : p->flags & P_PLUS ? "+" : p->flags & P_SPACE ? " " : "";
    int power = high >> 20 & 2047, big = isupper(c);
    high &= 0xFFFFF;
    c |= 32;
    if (power == 2047) {
        p->flags &= ~P_ZERO;
        print_field(p, sign, high | low ? big ? "NAN" : "nan" : big ? "INF" : "inf", 3, 0);
        return;
    }
    if (power) high |= 0x100000; else power = 1;
    uint32_t cell[POINT + 120];
    memset(cell, 0, sizeof cell);
    int first = POINT - 1, last = POINT - 1;    /* the cells that are not 0 are among these */
    cell[first] = high;                         /* the upper 21 bits, and then the lower 32 behind them, two at a time: that is the whole number */
    for (int i = 0; i < 16; i++) {
        uint32_t carry = low >> 30;
        low <<= 2;
        for (int i = last; i >= first; i--) { uint32_t n = cell[i] * 4 + carry; cell[i] = n % NINE; carry = n / NINE; }
        if (carry) cell[--first] = carry;
    }
    power -= 1023 + 52;
    while (power > 0) {                         /* times 4, or 2 */
        uint32_t carry = 0;
        int by = power > 1 ? 2 : 1;
        power -= by;
        for (int i = last; i >= first; i--) { uint32_t n = (cell[i] << by) + carry; cell[i] = n % NINE; carry = n / NINE; }
        if (carry) cell[--first] = carry;
    }
    for (; power < 0; power += 9) {             /* halved up to nine times at once: what is left over goes to the next cell */
        int by = power < -9 ? 9 : -power;
        uint32_t carry = 0, part = NINE >> by;
        for (int i = first; i <= last || carry; i++) {
            uint32_t n = cell[i];
            cell[i] = (n >> by) + carry;
            carry = (n & ((1u << by) - 1)) * part;
            if (i > last) last = i;
        }
        while (first < last && !cell[first]) first++;
    }
    /* The digits, and where the point is among them: behind the first `point` of them. (It can be before them: then it is below 0) */
    static const uint32_t ten[] = { 100000000, 10000000, 1000000, 100000, 10000, 1000, 100, 10, 1 };
#define DIGIT(k) ((k) < 0 || first + (k) / 9 > last ? 0 : cell[first + (k) / 9] / ten[(k) % 9] % 10)
    int zero = !cell[first], lead = 0, point = (POINT - first) * 9;
    while (!zero && !DIGIT(lead)) lead++;
    if (zero) lead = point - 1;
    int want = p->precision < 0 ? 6 : p->precision, general = c == 'g', e = point - lead - 1;
    if (general && !want) want = 1;
    int keep = c == 'f' ? point + want : lead + want + (c == 'e');      /* the digits before this one stay */
    /* Round: up if what goes is more than a half, or is a half and the last digit that stays is odd */
    {
        int d = DIGIT(keep), rest = 0;
        if (d == 5) {
            if (keep >= 0) rest = cell[first + keep / 9] % ten[keep % 9] != 0;
            for (int i = first + (keep < 0 ? 0 : keep / 9 + 1); !rest && i <= last; i++) rest = cell[i] != 0;
            if (!rest) rest = DIGIT(keep - 1) & 1;
        }
        if (d > 5 || (d == 5 && rest)) {
            int k = keep - 1;
            if (k < 0) { cell[--first] = 0; k += 9; keep += 9; lead += 9; point += 9; }
            int i = first + k / 9;
            uint32_t add = ten[k % 9];
            while ((cell[i] += add) >= NINE) { cell[i] -= NINE; add = 1; if (--i < first) { first--; cell[first] = 0; keep += 9; lead += 9; point += 9; } }
            if (lead && DIGIT(lead - 1)) { lead--; e++; if (c != 'f') keep--; }
        }
    }
    int until = keep;
    if (general) {                              /* which of the two is shorter to read? And no zeros at the end */
        if (e >= -4 && e < want) c = 'f'; else c = 'e';
        if (!(p->flags & P_HASH)) { while (until > lead + 1 && !DIGIT(until - 1)) until--; if (c == 'f' && until < point) until = point; }
    }
    int from = c == 'e' ? lead : lead < point - 1 ? lead : point - 1, dot = c == 'e' ? lead + 1 : point;
    int points = until > dot || p->flags & P_HASH, size = (until > dot ? until : dot) - from + points;
    char tail[6]; int t = 0;
    if (c == 'e') {
        int n = e < 0 ? -e : e;
        tail[t++] = big ? 'E' : 'e'; tail[t++] = e < 0 ? '-' : '+';
        if (n > 99) tail[t++] = n / 100 + '0';
        tail[t++] = n / 10 % 10 + '0'; tail[t++] = n % 10 + '0';
    }
    int blanks = p->width - (int)strlen(sign) - size - t;
    if (!(p->flags & (P_LEFT | P_ZERO))) print_many(p, ' ', blanks);
    while (*sign) print_char(p, *sign++);
    if (p->flags & P_ZERO && !(p->flags & P_LEFT)) print_many(p, '0', blanks);
    for (int k = from; k < (until > dot ? until : dot); k++) {
        if (k == dot) print_char(p, '.');
        print_char(p, (k >= until && k >= keep ? 0 : DIGIT(k)) + '0');
    }
    if (points && until <= dot) print_char(p, '.');
    for (int k = 0; k < t; k++) print_char(p, tail[k]);
    if (p->flags & P_LEFT) print_many(p, ' ', blanks);
}

/* The digits as one number, and then times 10, or by 10, as often as it takes. These are the compiler's sums with doubles, and the last digit of 16 can be one off */
double strtod(const char *s, char **end) {
    const char *p = s;
    double n = 0;
    int minus = 0, power = 0, any = 0;
    while (isspace(*p)) p++;
    if (*p == '+' || *p == '-') minus = *p++ == '-';
    for (; isdigit(*p); p++, any = 1) n = n * 10 + (*p - '0');
    if (*p == '.') for (p++; isdigit(*p); p++, any = 1, power--) n = n * 10 + (*p - '0');
    if (!any) { if (end) *end = (char *)s; return 0; }
    if ((*p | 32) == 'e' && (isdigit(p[1]) || ((p[1] == '-' || p[1] == '+') && isdigit(p[2])))) { char *q; power += strtol(p + 1, &q, 10); p = q; }
    double by = 10;
    for (int k = power < 0 ? -power : power; k; k >>= 1, by *= by) if (k & 1) n = power < 0 ? n / by : n * by;
    if (end) *end = (char *)p;
    return minus ? -n : n;
}
double atof(const char *s) { return strtod(s, 0); }
