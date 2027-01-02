/* Takes the files out of a .ZIP that is in the card's folder C.
      unzip GAMES.ZIP           takes them all out
      unzip GAMES.ZIP list      only says what is in it
   Mark Adler's puff does the unpacking: puff.c. This finds the files in the .ZIP, and writes them. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <fcntl.h>
#include <unistd.h>
#include "puff.h"
#include "vmh11.h"

static int zip, out;                    /* the two files */
static unsigned long left;              /* how many packed bytes of this one have not been read */
static int full;                        /* the card took less than it was given */
static unsigned long sum, table[256];   /* the checksum that the .ZIP has for each file, CRC-32, and a table that makes it quick */

static void fill_table(void) {
    for (int i = 0; i < 256; i++) {
        unsigned long c = i;
        for (int bit = 0; bit < 8; bit++) c = c & 1 ? c >> 1 ^ 0xEDB88320 : c >> 1;
        table[i] = c;
    }
}

/* ---- what puff reads and writes with */
int puff_take(unsigned char *to, int room) {
    int n = read(zip, to, left < (unsigned)room ? left : (unsigned)room);
    if (n > 0) left -= n;
    return n;
}
void puff_give(const unsigned char *from, int n) {
    for (int i = 0; i < n; i++) sum = sum >> 8 ^ table[(sum ^ from[i]) & 255];
    if (!full && write(out, from, n) != n) full = 1;
    putchar('.');                       /* so that one sees it work */
    fflush(stdout);
}
static int as_it_is(void) {             /* some files are in there without being packed */
    static unsigned char piece[512];
    int n;
    while (left && (n = puff_take(piece, sizeof piece)) > 0) puff_give(piece, n);
    return left ? 2 : 0;
}

/* ---- numbers in a .ZIP have their lowest byte first, and lie at any address */
static unsigned two(const unsigned char *p) { return p[0] | p[1] << 8; }
static unsigned long four(const unsigned char *p) { return two(p) | (unsigned long)two(p + 2) << 16; }

/* The name as the card can have it: no folders, capitals, 8 letters, a dot and 3 more */
static void for_card(const char *name, char *to) {
    const char *slash = strrchr(name, '/'), *dot;
    if (slash) name = slash + 1;
    dot = strrchr(name, '.');
    if (!dot || dot == name) dot = name + strlen(name);
    int n = 0;
    for (const char *p = name; p < dot && n < 8; p++) if (isalnum((unsigned char)*p) || *p == '-' || *p == '_') to[n++] = toupper((unsigned char)*p);
    if (!n) to[n++] = '_';
    if (*dot) {
        to[n++] = '.';
        for (int i = 1; i <= 3 && dot[i]; i++) to[n++] = isalnum((unsigned char)dot[i]) ? toupper((unsigned char)dot[i]) : '_';
    }
    to[n] = 0;
}

static int all;                         /* "a" was the answer: write over whatever is there */
static int may_write(const char *name) {
    int f = open(name, O_RDONLY), key;
    if (f < 0) return 1;
    close(f);
    if (all) return 1;
    printf("there already. Write over it? y, n, or a for all: ");
    do key = tolower(key_get()); while (key != 'y' && key != 'n' && key != 'a');
    printf("%c  ", key);
    if (key == 'a') all = 1;
    return key != 'n';
}

static int take_out(const unsigned char *entry, const char *name) {     /* gives 1 if it is on the card now */
    unsigned char head[30];
    int method = two(entry + 10), wrong;
    unsigned long length = four(entry + 24);
    if (two(entry + 8) & 1) { printf("has a password\n"); return 0; }
    if (method != 0 && method != 8) { printf("packed in another way, number %d\n", method); return 0; }
    if (length >= 0x20000) { printf("too long: the card has room for 128K in each file\n"); return 0; }
    if (!may_write(name)) { printf("\n"); return 0; }
    lseek(zip, four(entry + 42), SEEK_SET);                             /* in front of the file is its name once more */
    if (read(zip, head, 30) != 30 || four(head) != 0x04034B50) { printf("the .ZIP is damaged\n"); return 0; }
    lseek(zip, two(head + 26) + two(head + 28), SEEK_CUR);
    out = open(name, O_WRONLY | O_CREAT | O_TRUNC);
    if (out < 0) { printf("no room in the card's folder\n"); return 0; }
    left = four(entry + 20);
    sum = 0xFFFFFFFF;
    full = 0;
    wrong = method ? puff() : as_it_is();
    close(out);
    if (wrong || full || (sum ^ 0xFFFFFFFF) != four(entry + 16)) {
        printf(full ? " the card did not take it\n" : " damaged\n");
        unlink(name);
        return 0;
    }
    printf(" good\n");
    return 1;
}

int main(int argc, char **argv) {
    static unsigned char end[22 + 256], entry[46];
    static char name[256], ours[13];
    if (argc < 2) { printf("unzip NAME.ZIP           takes its files out\nunzip NAME.ZIP list      says what is in it\n"); return 1; }
    zip = open(argv[1], O_RDONLY);
    if (zip < 0) { printf("No %s in the folder C\n", argv[1]); return 1; }
    /* The list of its files is at the end, and the last 22 bytes say where. A remark can stand behind them: up to 256 bytes of one are looked through */
    long length = lseek(zip, 0, SEEK_END), at = length > (long)sizeof end ? length - (long)sizeof end : 0;
    lseek(zip, at, SEEK_SET);
    int n = read(zip, end, sizeof end) - 22;
    while (n >= 0 && four(end + n) != 0x06054B50) n--;
    if (n < 0) { printf("That is no .ZIP, or a part of it is missing\n"); return 1; }
    int files = two(end + n + 10), good = 0, seen = 0, list = argc > 2 && !strcmp(argv[2], "list");
    at = four(end + n + 16);
    fill_table();
    for (int i = 0; i < files; i++) {
        lseek(zip, at, SEEK_SET);
        if (read(zip, entry, 46) != 46 || four(entry) != 0x02014B50) { printf("Its list is damaged\n"); return 1; }
        unsigned letters = two(entry + 28), some = letters < sizeof name ? letters : sizeof name - 1;
        read(zip, name, some);
        name[some] = 0;
        at += 46 + letters + two(entry + 30) + two(entry + 32);
        if (!some || name[some - 1] == '/') continue;                   /* a folder */
        seen++;
        for_card(name, ours);
        printf("%-12s %7lu  ", ours, four(entry + 24));
        if (list) printf("%s\n", name); else good += take_out(entry, ours);
    }
    close(zip);
    if (list) printf("%d files\n", seen); else printf("%d of %d files are on the card\n", good, seen);
    return !list && good != seen;
}
