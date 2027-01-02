/* printf and its kin. Everything goes through one struct, which is either a place in memory or a file.

   %d i u x X o c s p and %%, with the flags - 0 + space #, a width, a precision, and h hh l ll z t j. %f %e %g are in float.c, and that is a third as long again as all of this:
   so tools/rvcc.py takes it in, with FLOATS, only if one of the program's texts has such a % in it. */
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "file.h"
#include "print.h"

void print_char(struct print *p, char c) {
    if (p->file) fputc(c, p->file);
    else if (p->at < p->end) *p->at++ = c;
    p->count++;
}
__attribute__((noinline)) static void text(struct print *p, const char *s, int n) {
    if (p->file) put_many(p->file, s, n);
    else { size_t room = p->end - p->at, here = (size_t)n < room ? (size_t)n : room; memcpy(p->at, s, here); p->at += here; }
    p->count += n;
}
void print_many(struct print *p, char c, int n) {       /* (blanks or zeros) */
    for (; n > 0; n -= 8) text(p, c == '0' ? "00000000" : "        ", n < 8 ? n : 8);
}

/* A number in the field it was given: the sign or 0x, zeros, the digits, and blanks on one side */
void print_field(struct print *p, const char *sign, const char *digits, int n, int zeros) {
    int signs = strlen(sign), blanks = p->width - signs - zeros - n;
    if (blanks > 0 && p->flags & P_ZERO && !(p->flags & P_LEFT)) { zeros += blanks; blanks = 0; }
    if (!(p->flags & P_LEFT)) print_many(p, ' ', blanks);
    text(p, sign, signs);
    print_many(p, '0', zeros);
    text(p, digits, n);
    if (p->flags & P_LEFT) print_many(p, ' ', blanks);
}

/* 64 bits by 10, 16 or 8, 16 bits at a time as on paper: for that, 32 bits are enough, and no help from the compiler's library is needed */
static unsigned divide(uint64_t *n, unsigned by) {
    uint32_t high = *n >> 32, low = *n, rest, q[4];
    if (!high) { *n = low / by; return low % by; }
    uint32_t part[4] = { high >> 16, high & 0xFFFF, low >> 16, low & 0xFFFF };
    rest = 0;
    for (int i = 0; i < 4; i++) { uint32_t d = rest << 16 | part[i]; q[i] = d / by; rest = d % by; }
    *n = (uint64_t)(q[0] << 16 | q[1]) << 32 | (q[2] << 16 | q[3]);
    return rest;
}
static void number(struct print *p, uint64_t n, int base, int big, const char *sign) {
    char digits[24], *d = digits + sizeof digits;
    int letter = (big ? 'A' : 'a') - 10;
    while (n >> 32) { int c = divide(&n, base); *--d = c + (c < 10 ? '0' : letter); }
    for (uint32_t low = n; low; low /= base) { int c = low % base; *--d = c + (c < 10 ? '0' : letter); }
    int have = digits + sizeof digits - d, zeros = 0;
    if (p->precision >= 0) { p->flags &= ~P_ZERO; zeros = p->precision - have; } else if (!have) zeros = 1;
    if (base == 8 && p->flags & P_HASH && zeros <= 0) zeros = 1;
    print_field(p, sign, d, have, zeros > 0 ? zeros : 0);
}

int print(struct print *p, const char *f, va_list a) {
    for (; *f; f++) {
        if (*f != '%') { const char *from = f; while (*f && *f != '%') f++; text(p, from, f - from); f--; continue; }
        p->flags = p->width = 0;
        for (;;) {
            f++;
            if (*f == '-') p->flags |= P_LEFT; else if (*f == '0') p->flags |= P_ZERO; else if (*f == '+') p->flags |= P_PLUS;
            else if (*f == ' ') p->flags |= P_SPACE; else if (*f == '#') p->flags |= P_HASH; else break;
        }
        if (*f == '*') { p->width = va_arg(a, int); f++; if (p->width < 0) { p->flags |= P_LEFT; p->width = -p->width; } }
        else while ((unsigned)*f - '0' < 10) p->width = p->width * 10 + *f++ - '0';
        p->precision = -1;
        if (*f == '.') {
            f++; p->precision = 0;
            if (*f == '*') { p->precision = va_arg(a, int); f++; }
            else while ((unsigned)*f - '0' < 10) p->precision = p->precision * 10 + *f++ - '0';
        }
        int size = 0;                           /* 1: ll, or j. -1: h. -2: hh. An int and a long are the same here */
        for (;; f++) {
            if (*f == 'l') { if (f[1] == 'l') { size = 1; f++; } } else if (*f == 'j') size = 1; else if (*f == 'h') size--; else if (*f != 'z' && *f != 't') break;
        }
        char c = *f;
        const char *sign = "";
        uint64_t n;
        switch (c) {
        case 'd': case 'i': {
            int64_t v = size > 0 ? va_arg(a, long long) : va_arg(a, int);
            if (size == -1) v = (short)v; else if (size < -1) v = (signed char)v;
            sign = v < 0 ? "-" : p->flags & P_PLUS ? "+" : p->flags & P_SPACE ? " " : "";
            number(p, v < 0 ? -(uint64_t)v : (uint64_t)v, 10, 0, sign);
            break;
        }
        case 'p': p->flags |= P_HASH; size = 0;  /* fall through */
        case 'u': case 'x': case 'X': case 'o':
            n = size > 0 ? va_arg(a, unsigned long long) : va_arg(a, unsigned);
            if (size == -1) n = (unsigned short)n; else if (size < -1) n = (unsigned char)n;
            if (p->flags & P_HASH && n && c != 'o' && c != 'u') sign = c == 'X' ? "0X" : "0x";
            number(p, n, c == 'u' ? 10 : c == 'o' ? 8 : 16, c == 'X', sign);
            break;
        case 'c': { char k = va_arg(a, int); p->flags &= ~P_ZERO; print_field(p, "", &k, 1, 0); break; }
        case 's': {
            const char *s = va_arg(a, const char *);
            if (!s) s = "(null)";
            p->flags &= ~P_ZERO;
            print_field(p, "", s, p->precision >= 0 ? (int)strnlen(s, p->precision) : (int)strlen(s), 0);
            break;
        }
#ifdef FLOATS
        case 'f': case 'F': case 'e': case 'E': case 'g': case 'G': print_float(p, c, va_arg(a, double)); break;
#endif
        case '%': print_char(p, '%'); break;
        case 0: return p->count;
        default: print_char(p, '%'); print_char(p, c);
        }
    }
    return p->count;
}

int vfprintf(FILE *f, const char *format, va_list a) { struct print p = { .file = f }; return print(&p, format, a); }
int vprintf(const char *format, va_list a) { return vfprintf(stdout, format, a); }
int vsnprintf(char *to, size_t size, const char *format, va_list a) {
    struct print p = { .at = to, .end = size ? to + size - 1 : to };
    if (p.end < to) p.end = (char *)-1;         /* (vsprintf: as much as there is) */
    print(&p, format, a);
    if (size) *p.at = 0;
    return p.count;
}
int vsprintf(char *to, const char *format, va_list a) { return vsnprintf(to, 0x7FFFFFFF, format, a); }
#define WITH(CALL) va_list a; va_start(a, format); int r = CALL; va_end(a); return r
int printf(const char *format, ...) { WITH(vfprintf(stdout, format, a)); }
int fprintf(FILE *f, const char *format, ...) { WITH(vfprintf(f, format, a)); }
int sprintf(char *to, const char *format, ...) { WITH(vsnprintf(to, 0x7FFFFFFF, format, a)); }
int snprintf(char *to, size_t size, const char *format, ...) { WITH(vsnprintf(to, size, format, a)); }
