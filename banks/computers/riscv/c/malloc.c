/* malloc and free. Every piece has 8 bytes before it, which say how long it is. The free ones are in a list, in the order of their addresses: so when one comes back it is
   easy to see whether it touches the next one or the one before, and then they become one again. What the list has not got comes from sbrk. */
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

struct piece { struct piece *next; size_t size; };      /* size: with these 8 bytes. next: only while it is free */
static struct piece *list;

void *malloc(size_t n) {
    if (n > 0xFF00) return 0;
    n = ((n + 7) & ~7u) + sizeof(struct piece);
    for (struct piece **at = &list, *p; (p = *at); at = &p->next) {     /* the first one that is large enough */
        if (p->size < n) continue;
        if (p->size - n >= 16) {                        /* the rest stays in the list */
            struct piece *rest = (struct piece *)((char *)p + n);
            rest->next = p->next; rest->size = p->size - n;
            *at = rest;
            p->size = n;
        } else *at = p->next;
        return p + 1;
    }
    unsigned end = (unsigned)sbrk(0);
    if (end & 7 && sbrk(8 - (end & 7)) == (void *)-1) return 0;
    struct piece *p = sbrk(n);
    if (p == (void *)-1) return 0;
    p->size = n;
    return p + 1;
}

void free(void *what) {
    if (!what) return;
    struct piece *p = (struct piece *)what - 1, *before = 0, *after = list;
    while (after && after < p) { before = after; after = after->next; }
    p->next = after;
    if (before) before->next = p; else list = p;
    if (after && (char *)p + p->size == (char *)after) { p->size += after->size; p->next = after->next; }
    if (before && (char *)before + before->size == (char *)p) { before->size += p->size; before->next = p->next; }
}

void *calloc(size_t n, size_t size) {
    if (size && n > 0xFF00 / size) return 0;
    void *p = malloc(n * size);
    __asm__("" : "+r"(p));                       /* (or GCC sees that this is a calloc, and calls this) */
    return p ? memset(p, 0, n * size) : 0;
}
void *realloc(void *what, size_t n) {
    if (!what) return malloc(n);
    size_t has = ((struct piece *)what - 1)->size - sizeof(struct piece);
    if (n <= has) return what;
    void *p = malloc(n);
    if (p) { memcpy(p, what, has); free(what); }
    return p;
}
