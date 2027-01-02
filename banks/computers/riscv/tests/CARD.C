/* The services for files, without the C library between: tools/test_rvcc.py runs this with --run and on the ROM, and both have to print the same. */
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "vmh11.h"

static unsigned char buffer[3000], piece[700];
static unsigned seed = 3;
static unsigned any(unsigned n) { seed = seed * 1103515245u + 12345u; return (seed >> 8) % n; }
static unsigned sum(const unsigned char *p, int n) { unsigned s = 0; while (n-- > 0) s = s * 31 + *p++; return s; }

static void row(const char *name) {             /* a file from its start to its end, by pieces of all lengths */
    int f = open(name, O_RDONLY), n, all = 0; unsigned s = 0;
    if (f < 0) { printf("%s: %d\n", name, errno); return; }
    while ((n = read(f, buffer, any(3000) + 1)) > 0) { all += n; for (int i = 0; i < n; i++) s = s * 31 + buffer[i]; }
    printf("%s: %d bytes, %x\n", name, all, s);
    close(f);
}

int main(void) {
    int a = open("ONE.BIN", O_RDWR | O_CREAT | O_TRUNC), b = open("TWO.BIN", O_RDWR | O_CREAT | O_TRUNC);
    printf("%d %d\n", a, b);
    for (int i = 0; i < 60; i++) {              /* two files at once, so that the sector in memory changes hands all the time */
        int n = any(700) + 1;
        for (int k = 0; k < n; k++) piece[k] = any(256);
        int w = write(i & 1 ? a : b, piece, n);
        if (w != n) printf("wrote %d of %d\n", w, n);
    }
    for (int i = 0; i < 60; i++) {              /* anywhere in them: read, and write over */
        int f = any(2) ? a : b, end = lseek(f, 0, SEEK_END), at = any(end), n = any(700) + 1;
        printf("%d ", (int)lseek(f, at, SEEK_SET));
        int r = read(f, buffer, n);
        printf("%d %x ", r, sum(buffer, r));
        if (any(2)) { lseek(f, -(int)any(at + r), SEEK_CUR); for (int k = 0; k < n; k++) piece[k] = k; printf("w%d ", (int)write(f, piece, n)); }
        printf("%d\n", (int)lseek(f, 0, SEEK_CUR));
    }
    printf("%d ", (int)lseek(a, 1, SEEK_END)); printf("%d ", errno); printf("%d ", (int)lseek(a, -1, SEEK_SET)); printf("%d\n", errno);
    printf("%d %d\n", close(a), close(b)); printf("%d ", close(a)); printf("%d\n", errno);
    row("ONE.BIN"); row("TWO.BIN"); row("one.bin"); row("NOT.THERE");
    a = open("BIG.BIN", O_WRONLY | O_CREAT | O_TRUNC);                          /* 128K and no more */
    for (int i = 0, n = 2500, all = 0; n == 2500; i++) { memset(buffer, i, 2500); n = write(a, buffer, 2500); all += n; if (n != 2500) printf("all %d, the last %d\n", all, n); }
    close(a);
    row("BIG.BIN");
    a = open("BIG.BIN", O_RDONLY); printf("%d %d ", (int)lseek(a, 65530, SEEK_SET), (int)read(a, buffer, 20)); printf("%x\n", sum(buffer, 20)); close(a);
    a = open("ONE.BIN", O_WRONLY | O_APPEND); write(a, "end", 3); close(a); row("ONE.BIN");
    a = open("ONE.BIN", O_WRONLY | O_TRUNC); close(a); row("ONE.BIN");
    for (int i = 0; i < 7; i++) { a = open("TWO.BIN", O_RDONLY); printf("%d ", a); } printf("%d\n", errno);
    for (int i = 3; i < 9; i++) close(i);
    a = open("A.LONG.NAME.X", O_CREAT); printf("%d %d\n", a, errno);
    printf("%d ", unlink("ONE.BIN")); printf("%d ", unlink("ONE.BIN")); printf("%d\n", errno);
    a = open("512.BIN", O_RDWR | O_CREAT | O_TRUNC); write(a, buffer, 512); close(a); row("512.BIN");    /* (its end is a sector's end) */
    a = open("LEFT.BIN", O_RDWR | O_CREAT | O_TRUNC); write(a, "nobody closes this one", 22);
    struct folder_entry e; int n = 0;
    for (int i = 1; i < 256; i++) if (folder_entry(i, &e) == 1 && strstr(e.name, ".BIN") && ++n) printf("%s %d\n", e.name, e.length[0] | e.length[1] << 8 | e.length[2] << 16);
    return n;
}
