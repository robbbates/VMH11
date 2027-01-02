/* <stdlib.h>, but for malloc, which is in malloc.c, and the numbers with a point, in float.c. */
#include <ctype.h>
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

void abort(void) { exit(134); }
void assert_failed(const char *what, const char *file, int line) { fprintf(stderr, "%s, line %d: not so: %s\n", file, line, what); abort(); }

int abs(int n) { return n < 0 ? -n : n; }
long labs(long n) { return n < 0 ? -n : n; }

/* Numbers by chance: each is the last one times a large number, and one more. The lower bits of such a number go round soon, so the upper ones are given */
static unsigned long seed = 1;
void srand(unsigned s) { seed = s; }
int rand(void) { seed = seed * 1103515245 + 12345; return seed >> 16 & RAND_MAX; }

unsigned long strtoul(const char *s, char **end, int base) {
    const char *p = s, *last = s;
    unsigned long n = 0;
    int minus = 0, over = 0;
    while (isspace(*p)) p++;
    if (*p == '+' || *p == '-') minus = *p++ == '-';
    if ((base == 0 || base == 16) && *p == '0' && (p[1] | 32) == 'x' && isxdigit(p[2])) { p += 2; base = 16; }
    if (!base) base = *p == '0' ? 8 : 10;
    for (;; p++) {
        int d = isdigit(*p) ? *p - '0' : isalpha(*p) ? (*p | 32) - 'a' + 10 : 99;
        if (d >= base) break;
        if (n > (ULONG_MAX - d) / base) over = 1;
        n = n * base + d;
        last = p + 1;
    }
    if (end) *end = (char *)last;
    if (over) { errno = ERANGE; return ULONG_MAX; }
    return minus ? -n : n;
}
long strtol(const char *s, char **end, int base) {
    const char *p = s;
    while (isspace(*p)) p++;
    int minus = *p == '-', before = errno;
    errno = 0;
    unsigned long n = strtoul(s, end, base), size = minus ? -n : n;
    int over = errno == ERANGE || size > (unsigned long)LONG_MAX + minus;
    errno = over ? ERANGE : before;
    return over ? minus ? LONG_MIN : LONG_MAX : (long)n;
}
long atol(const char *s) { return strtol(s, 0, 10); }
int atoi(const char *s) { return strtol(s, 0, 10); }

/* Shell's sort: as with cards in the hand, but first among those that are far apart. It needs no memory, and no stack that grows */
static void swap(char *a, char *b, size_t n) { while (n--) { char c = *a; *a++ = *b; *b++ = c; } }
void qsort(void *base, size_t n, size_t size, int (*compare)(const void *, const void *)) {
    char *b = base;
    size_t gap = 1;
    while (gap < n / 3) gap = gap * 3 + 1;
    for (; gap; gap /= 3)
        for (size_t i = gap; i < n; i++)
            for (size_t j = i; j >= gap && compare(b + (j - gap) * size, b + j * size) > 0; j -= gap)
                swap(b + (j - gap) * size, b + j * size, size);
}
void *bsearch(const void *key, const void *base, size_t n, size_t size, int (*compare)(const void *, const void *)) {
    const char *b = base;
    while (n) {
        const char *middle = b + n / 2 * size;
        int c = compare(key, middle);
        if (!c) return (void *)middle;
        if (c > 0) { b = middle + size; n -= n / 2 + 1; } else n /= 2;
    }
    return 0;
}
