/* scanf and its kin: %d i u x c s and %%, with h hh l ll, a width, and * for what is read and not kept. %f is there if rvcc.py finds one: see printf.c. */
#include <ctype.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>

struct from { FILE *file; const char *at; int count; };
static int next(struct from *s) { int c = s->file ? fgetc(s->file) : *s->at ? (unsigned char)*s->at++ : EOF; if (c != EOF) s->count++; return c; }
static void back(struct from *s, int c) { if (c == EOF) return; s->count--; if (s->file) ungetc(c, s->file); else s->at--; }

static int scan(struct from *s, const char *f, va_list a) {
    int done = 0, c;
    for (; *f; f++) {
        if (isspace(*f)) { while (isspace(c = next(s))) { } back(s, c); continue; }
        if (*f != '%') { if ((c = next(s)) != (unsigned char)*f) { back(s, c); return c == EOF && !done ? EOF : done; } continue; }
        int keep = 1, width = 0, size = 0;
        if (*++f == '*') { keep = 0; f++; }
        while (isdigit(*f)) width = width * 10 + *f++ - '0';
        for (; *f == 'l' || *f == 'h'; f++) size += *f == 'l' ? 1 : -1;
        if (*f == 'n') { *va_arg(a, int *) = s->count; continue; }
        if (*f != 'c') { while (isspace(c = next(s))) { } back(s, c); }
        c = next(s);
        if (c == EOF) return done ? done : EOF;
        if (*f == 'c' || *f == 's') {
            char *to = keep ? va_arg(a, char *) : 0;
            if (!width) width = *f == 'c' ? 1 : 0x7FFFFFFF;
            for (; c != EOF && width && (*f == 'c' || !isspace(c)); width--) { if (to) *to++ = c; c = width > 1 ? next(s) : EOF; }
            back(s, c);
            if (to && *f == 's') *to = 0;
            done += keep;
            continue;
        }
        if (*f == '%') { if (c != '%') { back(s, c); return done; } continue; }
        /* a number: what could be one goes to a row, and strtol makes it of that */
        char row[40]; int n = 0, base = *f == 'x' || *f == 'X' ? 16 : *f == 'i' ? 0 : *f == 'o' ? 8 : 10, real = (*f | 32) >= 'e' && (*f | 32) <= 'g';
        if (!width || width > 39) width = 39;
        while (c != EOF && n < width && (isdigit(c) || ((c == '-' || c == '+') && (!n || (real && (row[n - 1] | 32) == 'e'))) || (base != 10 && (isxdigit(c) || (c | 32) == 'x'))
                || (real && (c == '.' || (c | 32) == 'e')))) { row[n++] = c; c = next(s); }
        back(s, c);
        row[n] = 0;
        char *end;
#ifdef FLOATS
        if (real) {
            double v = strtod(row, &end);
            if (end == row) return done;
            if (keep) { if (size) *va_arg(a, double *) = v; else *va_arg(a, float *) = v; done++; }
            continue;
        }
#endif
        long v = row[0] == '-' ? strtol(row, &end, base) : (long)strtoul(row, &end, base);
        if (end == row) return done;
        if (keep) {
            if (size > 1) *va_arg(a, long long *) = v; else if (size >= 0) *va_arg(a, long *) = v; else if (size == -1) *va_arg(a, short *) = v; else *va_arg(a, char *) = v;
            done++;
        }
    }
    return done;
}
#define WITH(...) struct from s = { __VA_ARGS__ }; va_list a; va_start(a, format); int r = scan(&s, format, a); va_end(a); return r
int scanf(const char *format, ...) { WITH(stdin, 0, 0); }
int fscanf(FILE *f, const char *format, ...) { WITH(f, 0, 0); }
int sscanf(const char *from, const char *format, ...) { WITH(0, from, 0); }
