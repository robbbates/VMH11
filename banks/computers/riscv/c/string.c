/* <string.h>. Long copies go by the ROM's own service, 249: 31 steps a byte, where a loop of RISC-V instructions takes some 90 with words and 300 with bytes. */
#include <errno.h>
#include <stdlib.h>
#include <string.h>
#include "vmh11.h"

/* The lowest byte first, one after the other */
static inline void copy(void *to, const void *from, size_t n) { vmh11_call(249, (long)to, (long)from, n); }

void *memcpy(void *to, const void *from, size_t n) {
    char *t = to; const char *f = from;
    if (n < 4) { while (n--) { *t++ = *f++; __asm__(""); } }            /* (the empty asm: or the compiler would see a memcpy here, and call this) */
    else copy(to, from, n);
    return to;
}
void *memmove(void *to, const void *from, size_t n) {
    char *t = to; const char *f = from;
    if (t <= f || t >= f + n) return memcpy(to, from, n);
    while (n) {                                 /* They overlap, and the last byte has to go first: so in pieces, from the end, by way of another place */
        char piece[64];
        size_t m = n < sizeof piece ? n : sizeof piece;
        n -= m;
        copy(piece, f + n, m);
        copy(t + n, piece, m);
    }
    return to;
}
void *memset(void *to, int c, size_t n) {
    char *t = to;
    if (!n) return to;
    *t = c;
    if (n > 1) copy(t + 1, t, n - 1);           /* each byte is copied from the one before it, which has just been written */
    return to;
}
int memcmp(const void *a, const void *b, size_t n) {
    const unsigned char *p = a, *q = b;
    for (; n; n--, p++, q++) if (*p != *q) return *p - *q;
    return 0;
}
void *memchr(const void *s, int c, size_t n) {
    for (const unsigned char *p = s; n; n--, p++) if (*p == (unsigned char)c) return (void *)p;
    return 0;
}
size_t strlen(const char *s) { const char *p = s; while (*p) { p++; __asm__(""); } return p - s; }
size_t strnlen(const char *s, size_t n) { size_t k = 0; while (k < n && s[k]) k++; return k; }
char *strcpy(char *to, const char *from) { char *t = to; while ((*t++ = *from++)) { } return to; }
char *strncpy(char *to, const char *from, size_t n) { size_t k = strnlen(from, n); memcpy(to, from, k); memset(to + k, 0, n - k); return to; }
char *strcat(char *to, const char *from) { strcpy(to + strlen(to), from); return to; }
char *strncat(char *to, const char *from, size_t n) { char *t = to + strlen(to); size_t k = strnlen(from, n); memcpy(t, from, k); t[k] = 0; return to; }
int strcmp(const char *a, const char *b) { while (*a && *a == *b) a++, b++; return (unsigned char)*a - (unsigned char)*b; }
int strncmp(const char *a, const char *b, size_t n) {
    for (; n; n--, a++, b++) if (*a != *b || !*a) return (unsigned char)*a - (unsigned char)*b;
    return 0;
}
static int low(char c) { return (unsigned)c - 'A' < 26 ? c + 32 : (unsigned char)c; }
int strncasecmp(const char *a, const char *b, size_t n) {
    for (; n; n--, a++, b++) if (low(*a) != low(*b) || !*a) return low(*a) - low(*b);
    return 0;
}
int strcasecmp(const char *a, const char *b) { return strncasecmp(a, b, -1); }
char *strchr(const char *s, int c) { for (;; s++) { if (*s == (char)c) return (char *)s; if (!*s) return 0; } }
char *strrchr(const char *s, int c) { const char *at = 0; for (;; s++) { if (*s == (char)c) at = s; if (!*s) return (char *)at; } }
char *strstr(const char *s, const char *what) {
    size_t n = strlen(what);
    if (!n) return (char *)s;
    for (; (s = strchr(s, *what)); s++) if (!strncmp(s, what, n)) return (char *)s;
    return 0;
}
size_t strspn(const char *s, const char *set) { size_t n = 0; while (s[n] && strchr(set, s[n])) n++; return n; }
size_t strcspn(const char *s, const char *set) { size_t n = 0; while (s[n] && !strchr(set, s[n])) n++; return n; }
char *strpbrk(const char *s, const char *set) { s += strcspn(s, set); return *s ? (char *)s : 0; }
char *strtok(char *s, const char *set) {
    static char *next;
    if (!s) s = next;
    if (!s) return 0;
    s += strspn(s, set);
    if (!*s) { next = 0; return 0; }
    char *end = s + strcspn(s, set);
    next = *end ? end + 1 : 0;
    *end = 0;
    return s;
}
char *strdup(const char *s) { size_t n = strlen(s) + 1; char *p = malloc(n); return p ? memcpy(p, s, n) : 0; }
char *strerror(int number) {
    switch (number) {
    case 0: return "no error";
    case ENOENT: return "no such file";
    case EIO: return "card error";
    case EBADF: return "no such open file";
    case ENOMEM: return "no memory left";
    case ENODEV: return "no card";
    case EMFILE: return "too many open files";
    case ENOSPC: return "card full";
    case ENAMETOOLONG: return "name too long";
    }
    return "error";
}
