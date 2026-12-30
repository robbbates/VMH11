/* The test bench for the Z-machine in ROM bank 16 (zork.asm). tools/test_zork.py drives it.

   It holds three things:

   1. The machine: tools/model.c, with its steps, its UART and its strict SD card.
   2. A reference Z-machine, versions 3, 4, 5 and 8, in plain C, written from the Z-Machine Standards
      Document 1.1. It knows nothing of the ROM but the two things below.
   3. A runner that types a session at the story and keeps count.

       python3 tools/steps.py model         (writes build/steps.h, for tools/model.c)
       cc -O2 -o zork_bench tools/zork_bench.c

       zork_bench rom ROM.bin CFG STORY [STATS.json] < keys   the ROM in the machine, checked against the reference
       zork_bench rom ROM.bin CFG - [STATS.json] < keys       the ROM alone
       zork_bench ref STORY < lines                           the reference alone: prints the story's text, not wrapped

   Both take the card from MODEL_CARD and write it back to MODEL_CARD_OUT, as tools/model.c does.
   "rom" prints what the ROM sent to the terminal. With MODEL_WATCH the model also watches what
   tools/asm.py worked out by itself: see tools/model.c. With ZORK_TRACE set to a file's name, the
   address and the first bytes of every instruction that the reference does are written there.
   With ZORK_WALK set to a story address in hex, the first time the story's PC is there every
   instruction of the ROM up to the story's next one is written to walk.txt: its address, its
   steps, and MAR, A and the carry after it. docs/zork.md's walk through one instruction is from that.

   How the ROM is checked. Each time the ROM is about to fetch a story instruction (its label
   NEXT), the reference does the instruction that the ROM has just done, and then the two must
   agree: the story's PC, the stack with every frame on it, the random number generator, and
   all of the story's dynamic memory, byte for byte. So every instruction of a whole game is
   checked, and the first one that goes wrong is named.

   The two things the reference takes from the ROM:
     - A line that was typed. The ROM reads the keys, with their backspaces. The reference takes
       the line from the story's text buffer in the machine's RAM, and then splits it into words
       and looks them up itself.
     - How a routine's frame lies on the stack: two words, the PC to come back to and then the
       frame before, and the locals after them. So the two stacks can be held together.
   And they share one random number generator, a 16-bit xorshift, so that a game goes the same
   way in both. (Frotz is given the same one for tools/test_zork.py's games.)

   Keys. A key is given only when the ROM waits for one (its label KEY0), so the ROM never
   finds it has to wait, and nothing stirs its random numbers. Some bytes are not keys:
     $FF       power off and on again: RAM full of junk, and a card that has to be started again
     $FE       the reset button
     $FD n     n tenths of a second pass, with the machine waiting
     $F7       the card is taken out.   $F6   it is put back
     $F5       from now on the card says of every sector that it did not take it.   $F4   it takes them again
   When the screen is full the ROM says [MORE] and waits. The bench presses the space bar then,
   and that is not one of the keys. And when the ROM says "Card? ", because the card went while
   the story ran, the bench puts the card back and presses the space bar.

   CFG is a text file of name=value lines, which tools/test_zork.py writes from the ROM's names. */
#define main model_main
#include "model.c"
#undef main

/* ---------------------------------------------------------------- what CFG says */
static struct { char name[24]; long v; } cfg[64];
static int ncfg;
static long C(const char *name) {
    for (int i = 0; i < ncfg; i++) if (!strcmp(cfg[i].name, name)) return cfg[i].v;
    fprintf(stderr, "the configuration has no %s\n", name); exit(2);
}
static void read_cfg(const char *path) {
    FILE *f = fopen(path, "r");
    if (!f) { fprintf(stderr, "cannot read %s\n", path); exit(2); }
    while (ncfg < 64 && fscanf(f, " %23[^=]=%ld", cfg[ncfg].name, &cfg[ncfg].v) == 2) ncfg++;
    fclose(f);
}

/* ---------------------------------------------------------------- the reference Z-machine
   Versions 3, 4, 5 and 8. Section numbers are the Standard's. */
#define ZMEM 524288                             /* the longest story there is: version 8's 512K */
#define ZDEEP 65536
static uint8_t zfile[ZMEM], zm[ZMEM];           /* the story as it is on the card, and as it is now */
static long zlen;                               /* the file's length */
static int zv;                                  /* the story's version: its first byte */
static unsigned zstatic;                        /* where static memory starts: below it the story may write */
static uint32_t zpc;
static uint16_t zstk[ZDEEP], zseed;
static unsigned zsp, zfp;                       /* the next free word, and the frame's first local */
static unsigned zroom = 256;                    /* how many words the stack has room for */
static struct zframe {                          /* a routine that was called and has not returned */
    uint32_t pc;                                /*   where its caller goes on */
    unsigned fp;                                /*   its caller's frame */
    uint8_t given, quiet;                       /*   how many values it was given, and: its result is thrown away */
} zframes[ZDEEP / 2];
static unsigned znframes;
static uint8_t flags_and = 0xFF, flags_or;      /* version 3: what the interpreter says of itself in header byte 1 */
static char *ztext; static size_t ztext_len, ztext_cap;         /* everything the story printed in the lower window */
static int zquit;
static long zinstr, zobj0, zmaxsp, zbad;
static uint32_t zat;                            /* where the instruction being done began */
static int zop;                                 /* its first byte */

/* 8: the screen, as far as it can be told from the story's memory. And 7: the streams */
static int zwin, zupper;                        /* the window the text goes to (1: the upper one), and the upper one's lines */
static unsigned zrow = 1, zcol = 1;             /* the cursor in the upper window */
static unsigned zlcol;                          /* how many characters stand on the lower window's last line */
static int zfont = 1, zscreen = 1;              /* the font, and: stream 1, the screen, is on */
static struct { unsigned table, n; } zs3[16];   /* stream 3: the tables that text is being written to, one in the other */
static int zns3;
static unsigned zwide = 80;                     /* the screen's width */

static void zprint_char(int c) {
    if (ztext_len == ztext_cap) ztext = realloc(ztext, ztext_cap = ztext_cap ? ztext_cap * 2 : 65536);
    ztext[ztext_len++] = (char)c;
}
static void zwrong(const char *what) {
    if (zbad++ < 10) fprintf(stderr, "reference: %s at $%05X (code $%02X)\n", what, (unsigned)zat, zop);
}
static unsigned rb(uint32_t a) { return zm[a & (ZMEM - 1)]; }
static unsigned rw(uint32_t a) { return rb(a) << 8 | rb(a + 1); }
static void wb(uint32_t a, unsigned v) {
    if (a >= zstatic) { zwrong("a store above dynamic memory"); return; }
    zm[a] = (uint8_t)v;
}
static void ww(uint32_t a, unsigned v) { wb(a, v >> 8); wb(a + 1, v & 255); }
static unsigned pcb(void) { return rb(zpc++); }
static unsigned pcw(void) { unsigned v = rw(zpc); zpc += 2; return v; }
static void zpush(unsigned v) {
    zstk[zsp++] = (uint16_t)v;
    if ((long)zsp > zmaxsp) zmaxsp = zsp;
    if (zsp >= zroom) { zwrong("the stack is full"); zsp = 0; }
}
static unsigned zpop(void) {                    /* 6.3.3: a routine may not take more than it put there */
    if (zsp <= zfp) { zwrong("the stack is empty"); if (!zsp) return 0; }
    return zstk[--zsp];
}

/* 11: what the interpreter says of itself in the header. Byte 1 and the bytes from $1E on are its own to write;
   in the word at $10 it may only take away what it can't do. Whoever runs the reference fills this in. */
static struct { unsigned at, and, or; } zhdr[32];
static int nzhdr;
static void zsays(unsigned at, unsigned and, unsigned or) { zhdr[nzhdr].at = at; zhdr[nzhdr].and = and; zhdr[nzhdr++].or = or; }

static void zinit(void) {                       /* at the start, and at restart. The random numbers go on */
    unsigned kept = zm[0x11] & 3;               /* 6.1.3: printing and the fixed-pitch wish outlive a restart */
    memcpy(zm, zfile, sizeof zm);
    zv = zm[0];
    if (zv == 3) zm[1] = (zm[1] & flags_and) | flags_or;
    else {
        zm[0x11] = (zm[0x11] & ~3) | kept;
        for (int i = 0; i < nzhdr; i++) zm[zhdr[i].at] = (zm[zhdr[i].at] & zhdr[i].and) | zhdr[i].or;
    }
    zstatic = rw(0x0E);
    zpc = rw(0x06);
    zsp = zfp = znframes = 0;
    zwin = zupper = zns3 = 0;
    zrow = zcol = 1; zfont = zscreen = 1;
    zquit = 0;
}

/* 6.3.4: seven instructions name a variable by a number. For those the stack is read and written in place. */
static unsigned getvar(unsigned v, int inplace) {
    if (v == 0) return inplace ? zstk[(zsp - 1) % ZDEEP] : zpop();
    if (v < 16) return zstk[(zfp + v - 1) % zroom];
    return rw(rw(0x0C) + 2 * (v - 16));
}
static void putvar(unsigned v, unsigned x, int inplace) {
    x &= 0xFFFF;
    if (v == 0) { if (inplace) zstk[(zsp - 1) % ZDEEP] = (uint16_t)x; else zpush(x); }
    else if (v < 16) zstk[(zfp + v - 1) % zroom] = (uint16_t)x;
    else ww(rw(0x0C) + 2 * (v - 16), x);
}
static void store(unsigned x) { putvar(pcb(), x, 0); }

/* 6.4: routines. How a call lies on the stack is the one thing here that is not the Standard's: two words that
   the ROM puts there, and then the routine's locals. What the two words hold is the ROM's business, and zlink
   says it over, so that the two stacks can be held together word for word. The reference itself goes by zframes. */
static void zlink(const struct zframe *f, uint16_t w[2]) {
    w[0] = f->pc & 0xFFFF;
    if (zv == 3) w[1] = (f->pc < 0x10000 ? 0xFF00 : 0) | (uint8_t)(f->fp + 15);
    else {                                      /* the ROM keeps the last byte it read: for a quiet call, the call's own */
        uint32_t p = f->quiet ? f->pc - 1 : f->pc;
        w[0] = p & 0xFFFF;
        w[1] = (p >> 16) << 12 | f->given << 9 | f->quiet << 8 | ((zsp + 2 - zfp) & 255);     /* and how far the frame moves */
    }
}
static uint32_t packed(unsigned a) { return zv < 4 ? 2 * a : zv < 8 ? 4 * a : 8 * a; }       /* 1.2.3 */
static void zcall(unsigned n, const unsigned *a, int quiet) {
    uint16_t w[2];
    if (a[0] == 0) { if (!quiet) store(0); return; }            /* 6.4.3 */
    struct zframe *f = &zframes[znframes++];
    f->pc = zpc; f->fp = zfp; f->given = (uint8_t)(n - 1); f->quiet = (uint8_t)quiet;
    zlink(f, w);
    zpush(w[0]); zpush(w[1]);
    zfp = zsp;
    zpc = packed(a[0]);
    unsigned locals = pcb();
    if (locals > 15) { zwrong("a routine with more than 15 locals"); locals = 15; }
    for (unsigned i = 0; i < locals; i++) {                     /* 5.2.1: from version 5 on they start at 0 */
        unsigned v = zv < 5 ? pcw() : 0;
        zpush(i + 1 < n ? a[i + 1] : v);
    }
}
static int zleave(void) {                       /* the routine's frame goes. 0: there is none */
    if (!znframes) { zwrong("a return from no routine"); zquit = 1; return 0; }
    const struct zframe *f = &zframes[--znframes];
    zsp = zfp - 2; zfp = f->fp; zpc = f->pc;
    return 1;
}
static void zret(unsigned v) {
    int quiet = znframes ? zframes[znframes - 1].quiet : 1;
    if (zleave() && !quiet) store(v);
}
static void branch(int yes) {                   /* 4.7 */
    unsigned b = pcb();
    int off;
    if (b & 0x40) off = b & 0x3F;
    else { off = (b & 0x3F) << 8 | pcb(); if (off & 0x2000) off -= 0x4000; }
    if (!!yes != !!(b & 0x80)) return;
    if (off == 0 || off == 1) zret(off);
    else zpc = (zpc + off - 2) & (ZMEM - 1);
}

/* 12: objects. Up to version 3 an object is 9 bytes: 4 of attributes, its parent, sibling and child a byte each,
   and its properties' address. From version 4 it is 14: 6 of attributes, and the three are words. */
static uint32_t oaddr(unsigned o) {
    if (o == 0) zobj0++;
    return zv < 4 ? rw(0x0A) + 62 + 9 * (o - 1) : rw(0x0A) + 126 + 14 * (o - 1);
}
static unsigned orel(unsigned o, int which) {   /* which: 0 the parent, 1 the sibling, 2 the child */
    return zv < 4 ? rb(oaddr(o) + 4 + which) : rw(oaddr(o) + 6 + 2 * which);
}
static void set_orel(unsigned o, int which, unsigned to) {
    if (zv < 4) wb(oaddr(o) + 4 + which, to); else ww(oaddr(o) + 6 + 2 * which, to);
}
#define parent(o) orel(o, 0)
#define sibling(o) orel(o, 1)
#define child(o) orel(o, 2)
static void unlink_obj(unsigned o) {
    unsigned p = parent(o);
    if (!p) return;
    if (child(p) == o) set_orel(p, 2, sibling(o));
    else {
        unsigned c = child(p);
        while (c && sibling(c) != o) c = sibling(c);
        if (!c) { zwrong("an object is not among its parent's children"); return; }
        set_orel(c, 1, sibling(o));
    }
    set_orel(o, 0, 0); set_orel(o, 1, 0);
}
static uint32_t oprops(unsigned o) { return rw(oaddr(o) + (zv < 4 ? 7 : 12)); }
static uint32_t first_prop(unsigned o) { uint32_t p = oprops(o); return p + 1 + 2 * rb(p); }
/* 12.4: a property begins with a size byte, or from version 4 with two if the first one's top bit is on */
static unsigned prop_num(uint32_t p) { return rb(p) & (zv < 4 ? 31 : 63); }
static unsigned prop_len(uint32_t p) {
    unsigned s = rb(p);
    if (zv < 4) return (s >> 5) + 1;
    if (!(s & 0x80)) return s & 0x40 ? 2 : 1;
    return rb(p + 1) & 63 ? rb(p + 1) & 63 : 64;                /* 12.4.2.1.1: a length of 0 means 64 */
}
static uint32_t prop_data(uint32_t p) { return p + (zv >= 4 && (rb(p) & 0x80) ? 2 : 1); }
static uint32_t find_prop(unsigned o, unsigned n) {     /* the address of its size byte, or 0 */
    uint32_t p = first_prop(o);
    for (;;) {
        unsigned num = prop_num(p);
        if (num <= n) return num == n && n ? p : 0;
        p = prop_data(p) + prop_len(p);
    }
}

/* 3: text. 3.5.3: the three alphabets, and 3.5.5: from version 5 a story may bring its own */
static const char A0[] = "abcdefghijklmnopqrstuvwxyz", A1[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
static const char A2[] = " \r0123456789.,!?_#'\"/\\-:()";       /* characters 6 and 7 are not from the table */
static unsigned alphabet(int row, int i) {
    if (zv >= 5 && rw(0x34)) return row == 2 && i == 1 ? 13 : rb(rw(0x34) + 26 * row + i);   /* (A2's second is always a new line, as in Frotz) */
    return (unsigned char)(row == 0 ? A0 : row == 1 ? A1 : A2)[i];
}
/* 3.8.5.3: ZSCII 155 to 223 are these letters of Unicode, unless the story brings its own table (3.8.5.2). This
   machine's terminal has plain ASCII, so each is printed as the Standard's table 1 writes it in plain letters. */
static const uint16_t EXTRA[69] = {
    0xE4, 0xF6, 0xFC, 0xC4, 0xD6, 0xDC, 0xDF, 0xBB, 0xAB, 0xEB, 0xEF, 0xFF, 0xCB, 0xCF, 0xE1, 0xE9, 0xED, 0xF3, 0xFA, 0xFD,
    0xC1, 0xC9, 0xCD, 0xD3, 0xDA, 0xDD, 0xE0, 0xE8, 0xEC, 0xF2, 0xF9, 0xC0, 0xC8, 0xCC, 0xD2, 0xD9, 0xE2, 0xEA, 0xEE, 0xF4,
    0xFB, 0xC2, 0xCA, 0xCE, 0xD4, 0xDB, 0xE5, 0xC5, 0xF8, 0xD8, 0xE3, 0xF1, 0xF5, 0xC3, 0xD1, 0xD5, 0xE6, 0xC6, 0xE7, 0xC7,
    0xFE, 0xF0, 0xDE, 0xD0, 0xA3, 0x153, 0x152, 0xA1, 0xBF };
static const char *const PLAIN[69] = {
    "ae", "oe", "ue", "Ae", "Oe", "Ue", "ss", ">>", "<<", "e", "i", "y", "E", "I", "a", "e", "i", "o", "u", "y",
    "A", "E", "I", "O", "U", "Y", "a", "e", "i", "o", "u", "A", "E", "I", "O", "U", "a", "e", "i", "o",
    "u", "A", "E", "I", "O", "U", "a", "A", "o", "O", "a", "n", "o", "A", "N", "O", "ae", "AE", "c", "C",
    "th", "th", "Th", "Th", "L", "oe", "OE", "!", "?" };
static const char *plain(unsigned unicode) {    /* a letter of Unicode in plain letters, or "?" */
    static char one[2];
    if (unicode >= 32 && unicode <= 126) { one[0] = (char)unicode; return one; }
    for (int i = 0; i < 69; i++) if (EXTRA[i] == unicode) return PLAIN[i];
    static const unsigned MORE[8] = { 0x20AC, 0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026 };
    static const char *const MORE_PLAIN[8] = { "EUR", "-", "--", "'", "'", "\"", "\"", "..." };
    for (int i = 0; i < 8; i++) if (MORE[i] == unicode) return MORE_PLAIN[i];
    return "?";
}
static unsigned unicode_of(unsigned c) {        /* of a ZSCII character from 155 on */
    unsigned ext = zv >= 5 ? rw(0x36) : 0, table = ext && rw(ext) >= 3 ? rw(ext + 6) : 0;
    if (table) return c - 155 < rb(table) ? rw(table + 1 + 2 * (c - 155)) : '?';
    return c - 155 < 69 ? EXTRA[c - 155] : '?';
}
static void lower_char(int c) {                 /* to the lower window */
    if (c == '\n') zlcol = 0; else zlcol++;
    zprint_char(c);
}
static void zout(unsigned c) {                  /* 7: one ZSCII character goes out */
    if (zns3) {                                 /* 7.1.2.2: while a table takes the text, nothing else gets it */
        if (c) { wb(zs3[zns3 - 1].table + 2 + zs3[zns3 - 1].n, c); zs3[zns3 - 1].n++; }
        return;
    }
    if (!zscreen) return;
    if (zwin) {                                 /* the upper window: only where its cursor goes is kept here */
        if (c == 13) { zrow++; zcol = 1; }
        else if (c >= 32 && c <= 126) { if (zcol <= zwide) zcol++; }
        else if (c >= 155 && c <= 251)          /* the screen shows its plain letters, and the cursor moves by them */
            for (const char *p = plain(unicode_of(c)); *p; p++) if (zcol <= zwide) zcol++;
        return;
    }
    if (c == 13) lower_char('\n');
    else if (c >= 32 && c <= 126) lower_char((int)c);
    else if (c >= 155 && c <= 251) for (const char *p = plain(unicode_of(c)); *p; p++) lower_char(*p);
}
static uint32_t print_z(uint32_t a, int abbr_ok) {
    int shift = 0, abbr = 0, esc = 0, hi = 0;
    for (;;) {
        unsigned w = rw(a);
        a += 2;
        for (int i = 10; i >= 0; i -= 5) {
            int c = (w >> i) & 31, alpha = shift;
            shift = 0;
            if (abbr) { if (abbr_ok) print_z(2 * rw(rw(0x18) + 2 * (32 * (abbr - 1) + c)), 0); abbr = 0; }
            else if (esc == 1) { hi = c; esc = 2; }
            else if (esc == 2) { zout(hi << 5 | c); esc = 0; }
            else if (c == 0) zout(' ');
            else if (c <= 3) abbr = c;
            else if (c <= 5) shift = c - 3;
            else if (alpha == 2 && c == 6) esc = 1;
            else if (alpha == 2 && c == 7) zout(13);
            else zout(alphabet(alpha, c - 6));
        }
        if (w & 0x8000) return a;
    }
}
static void print_num(int v) { char t[8]; sprintf(t, "%d", (int16_t)v); for (char *p = t; *p; p++) zout(*p); }

/* 13: the dictionary, and 15: read. 3.7: a word is 6 Z-characters in 4 bytes, and from version 4 it is 9 in 6 */
static unsigned zwordlen(void) { return zv < 4 ? 4 : 6; }
static void encode(const uint8_t *s, int n, uint8_t out[6]) {
    int z[16], k = 0, most = zv < 4 ? 6 : 9;
    for (int i = 0; i < n && k < most; i++) {
        int c = s[i], row = -1, at = 0;
        for (int r = 0; r < 3 && row < 0; r++)
            for (int j = r == 2 ? 2 : 0; j < 26; j++) if ((int)alphabet(r, j) == c) { row = r; at = j; break; }
        if (row > 0) z[k++] = 3 + row;
        if (row >= 0) z[k++] = at + 6;
        else { z[k++] = 5; z[k++] = 6; z[k++] = c >> 5; z[k++] = c & 31; }
    }
    while (k < most) z[k++] = 5;
    for (int i = 0; i < most / 3; i++) {
        unsigned w = z[3 * i] << 10 | z[3 * i + 1] << 5 | z[3 * i + 2] | (i == most / 3 - 1 ? 0x8000 : 0);
        out[2 * i] = w >> 8; out[2 * i + 1] = w & 255;
    }
}
static unsigned lookup(const uint8_t *s, int n, uint32_t d) {
    uint8_t e[6];
    unsigned nsep = rb(d), len = rb(d + nsep + 1), count = rw(d + nsep + 2);
    if (count & 0x8000) count = 0x10000 - count;        /* 13.2: a dictionary that is not in order says so with a count below 0 */
    encode(s, n, e);
    d += nsep + 4;
    for (unsigned i = 0; i < count; i++, d += len) {
        unsigned k = 0;
        while (k < zwordlen() && rb(d + k) == e[k]) k++;
        if (k == zwordlen()) return d;
    }
    return 0;
}
/* 13.6. The typed line is in the text buffer: up to version 4 from its byte 1 to a 0, and from version 5 its
   byte 1 says how many characters and they begin at byte 2. dict is the story's own dictionary if it is 0.
   With keep on, a word that is not in the dictionary leaves its place in the parse buffer as it was. */
static void tokenise(unsigned text, unsigned parse, unsigned dict, int keep) {
    uint32_t d = dict ? dict : rw(0x08);
    unsigned nsep = rb(d), max = rb(parse), words = 0, i, first = zv < 5 ? 1 : 2;
    uint8_t line[256];
    int n = 0;
    if (zv < 5) while (rb(text + 1 + n) && n < 255) { line[n] = rb(text + 1 + n); n++; }
    else for (; n < (int)rb(text + 1); n++) line[n] = rb(text + 2 + n);
    for (i = 0; (int)i < n; ) {
        unsigned start = i, issep = 0;
        if (line[i] == ' ') { i++; continue; }
        for (unsigned k = 0; k < nsep; k++) if (rb(d + 1 + k) == line[i]) issep = 1;
        if (issep) i++;
        else for (; (int)i < n && line[i] != ' '; i++) {
            int stop = 0;
            for (unsigned k = 0; k < nsep; k++) if (rb(d + 1 + k) == line[i]) stop = 1;
            if (stop) break;
        }
        if (words < max) {
            uint32_t at = parse + 2 + 4 * words;
            unsigned found = lookup(line + start, i - start, d);
            if (found || !keep) {
                ww(at, found);
                wb(at + 2, i - start);
                wb(at + 3, start + first);
            }
            words++;
        }
    }
    wb(parse + 1, words);
}

/* What is asked of whoever runs the reference */
static int (*z_line)(unsigned text);            /* put the typed line in the text buffer. 0: there is none. Else the key that ended it */
static int (*z_key)(void);                      /* a key for read_char. 0: there is none */
static int (*z_save)(void), (*z_restore)(void); /* 1: done */
static void (*z_cursor)(unsigned *row, unsigned *col);          /* where the lower window's cursor is */
static int zstuck;                              /* the instruction could not be done: nothing more to type */

/* A game as it stands: what save and save_undo keep */
struct snap { char name[80]; uint8_t *dyn; uint16_t *stk; struct zframe *frames; unsigned sp, fp, nframes; uint32_t pc; };
static void snap_drop(struct snap *s) { free(s->dyn); free(s->stk); free(s->frames); s->dyn = 0; s->stk = 0; s->frames = 0; }
static void snap_take(struct snap *s) {
    s->dyn = malloc(zstatic + 1); s->stk = malloc(sizeof zstk[0] * (zsp + 1)); s->frames = malloc(sizeof zframes[0] * (znframes + 1));
    memcpy(s->dyn, zm, zstatic); memcpy(s->stk, zstk, sizeof zstk[0] * zsp); memcpy(s->frames, zframes, sizeof zframes[0] * znframes);
    s->sp = zsp; s->fp = zfp; s->nframes = znframes; s->pc = zpc;
}
static void snap_put(const struct snap *s) {    /* 6.1.2: all of it but Flags 2, the word at $10, which stays as it is */
    uint8_t flags2[2] = { zm[0x10], zm[0x11] };
    memcpy(zm, s->dyn, zstatic);
    zm[0x10] = flags2[0]; zm[0x11] = flags2[1];
    if (zv > 3) for (int i = 0; i < nzhdr; i++) zm[zhdr[i].at] = (zm[zhdr[i].at] & zhdr[i].and) | zhdr[i].or;      /* 6.1.2.2 */
    memcpy(zstk, s->stk, sizeof zstk[0] * s->sp); memcpy(zframes, s->frames, sizeof zframes[0] * s->nframes);
    zsp = s->sp; zfp = s->fp; znframes = s->nframes; zpc = s->pc;
}
static struct snap zundo;                       /* what save_undo kept: one game, gone back to once, as in Frotz with one level. A restore and a restart forget it */
static int zhas_undo;
static void zforget_undo(void) { if (zhas_undo) snap_drop(&zundo); zhas_undo = 0; }
/* A save says how it went: up to version 3 by a branch, after that by a value. A game that was restored goes on
   after its save, and there the story is told so: the branch is taken, or the value is 2. */
static void zsaved(int ok) { if (zv < 4) branch(ok); else store(ok); }
static void zrestored(void) { zforget_undo(); if (zv < 4) branch(1); else store(2); }

static FILE *ztrace;                            /* ZORK_TRACE: each instruction's address and bytes go to this file */

#define FROM(v) if (zv < (v)) { zwrong("no such instruction"); break; }
enum { OP2, OP1, OP0, VAR, EXT };

static void zstep(void) {
    unsigned op, a[8] = {0, 0, 0, 0, 0, 0, 0, 0}, types, n = 0, code, kind;
    zat = zpc; zinstr++;
    if (ztrace) fprintf(ztrace, "%05X: %02X %02X %02X %02X %02X %02X %02X %02X\n", (unsigned)zpc, rb(zpc), rb(zpc + 1), rb(zpc + 2), rb(zpc + 3), rb(zpc + 4), rb(zpc + 5), rb(zpc + 6), rb(zpc + 7));
    zop = op = pcb();
    /* 4.3 to 4.5: the instruction's form says how many operands and of what kinds: two bits for each, 3 for no more */
    if (op == 0xBE && zv >= 5) { kind = EXT; code = pcb(); types = pcb() << 8 | 0xFF; }
    else if (op < 0x80) { kind = OP2; code = op & 31; types = (op & 0x40 ? 0x8000 : 0x4000) | (op & 0x20 ? 0x2000 : 0x1000) | 0x0FFF; }
    else if (op < 0xC0) { kind = (op & 0x30) == 0x30 ? OP0 : OP1; code = op & 15; types = (op & 0x30) << 10 | 0x3FFF; }
    else {
        kind = op < 0xE0 ? OP2 : VAR; code = op & 31; types = pcb() << 8 | 0xFF;
        if (kind == VAR && (code == 12 || code == 26)) types = (types & 0xFF00) | pcb();       /* 4.4.3.1: two calls take up to 8 */
    }
    for (int i = 14; i >= 0; i -= 2) {
        unsigned t = (types >> i) & 3;
        if (t == 3) break;
        a[n++] = t == 0 ? pcw() : t == 1 ? pcb() : getvar(pcb(), 0);
    }
    int16_t s0 = (int16_t)a[0], s1 = (int16_t)a[1];
    if (kind == OP2) switch (code) {
    case 1: branch(a[0] == a[1] || (n > 2 && a[0] == a[2]) || (n > 3 && a[0] == a[3])); break;
    case 2: branch(s0 < s1); break;
    case 3: branch(s0 > s1); break;
    case 4: { int16_t v = (int16_t)(getvar(a[0], 1) - 1); putvar(a[0], v, 1); branch(v < s1); break; }
    case 5: { int16_t v = (int16_t)(getvar(a[0], 1) + 1); putvar(a[0], v, 1); branch(v > s1); break; }
    case 6: branch(parent(a[0]) == a[1]); break;
    case 7: branch((a[0] & a[1]) == a[1]); break;
    case 8: store(a[0] | a[1]); break;
    case 9: store(a[0] & a[1]); break;
    case 10: branch(rb(oaddr(a[0]) + (a[1] >> 3)) & (0x80 >> (a[1] & 7))); break;
    case 11: { uint32_t at = oaddr(a[0]) + (a[1] >> 3); wb(at, rb(at) | (0x80 >> (a[1] & 7))); break; }
    case 12: { uint32_t at = oaddr(a[0]) + (a[1] >> 3); wb(at, rb(at) & ~(0x80 >> (a[1] & 7))); break; }
    case 13: putvar(a[0], a[1], 1); break;
    case 14: unlink_obj(a[0]); set_orel(a[0], 1, child(a[1])); set_orel(a[1], 2, a[0]); set_orel(a[0], 0, a[1]); break;
    case 15: store(rw((a[0] + 2 * a[1]) & 0xFFFF)); break;
    case 16: store(rb((a[0] + a[1]) & 0xFFFF)); break;
    case 17: {
        uint32_t p = find_prop(a[0], a[1]);
        if (!p) store(rw(rw(0x0A) + 2 * (a[1] - 1)));
        else store(prop_len(p) == 1 ? rb(prop_data(p)) : rw(prop_data(p)));
        break;
    }
    case 18: { uint32_t p = find_prop(a[0], a[1]); store(p ? prop_data(p) : 0); break; }
    case 19: {
        uint32_t p = a[1] ? find_prop(a[0], a[1]) : first_prop(a[0]);
        if (a[1]) { if (!p) { zwrong("get_next_prop of a property that is not there"); store(0); break; } p = prop_data(p) + prop_len(p); }
        store(prop_num(p));
        break;
    }
    case 20: store(a[0] + a[1]); break;
    case 21: store(a[0] - a[1]); break;
    case 22: store(a[0] * a[1]); break;
    case 23: if (!s1) { zwrong("a division by 0"); store(0); } else store((unsigned)(s0 / s1)); break;
    case 24: if (!s1) { zwrong("a division by 0"); store(0); } else store((unsigned)(s0 % s1)); break;
    case 25: FROM(4) zcall(n, a, 0); break;                                     /* call_2s */
    case 26: FROM(5) zcall(n, a, 1); break;                                     /* call_2n */
    case 27: FROM(5) break;                                                     /* set_colour: nothing of it is in memory */
    case 28: FROM(5)                                                            /* throw: back to the routine that did the catch, and out of it */
        {                                       /* catch's value names the frame: where its locals start, and 15 */
            unsigned k = znframes, fp = zfp;
            while (k && fp + 15 != a[1]) fp = zframes[--k].fp;
            if (!k) { zwrong("a throw to a routine that has returned"); break; }
            while (zfp + 15 != a[1]) zleave();
            zret(a[0]);
        }
        break;
    default: zwrong("no such instruction");
    } else if (kind == OP1) switch (code) {
    case 0: branch(a[0] == 0); break;
    case 1: store(sibling(a[0])); branch(sibling(a[0]) != 0); break;
    case 2: store(child(a[0])); branch(child(a[0]) != 0); break;
    case 3: store(parent(a[0])); break;
    case 4:                                                                     /* get_prop_len: of the property whose data is here */
        if (!a[0]) store(0);
        else if (zv < 4) store((rb(a[0] - 1) >> 5) + 1);
        else if (!(rb(a[0] - 1) & 0x80)) store(rb(a[0] - 1) & 0x40 ? 2 : 1);
        else store(rb(a[0] - 1) & 63 ? rb(a[0] - 1) & 63 : 64);
        break;
    case 5: putvar(a[0], getvar(a[0], 1) + 1, 1); break;
    case 6: putvar(a[0], getvar(a[0], 1) - 1, 1); break;
    case 7: print_z(a[0], 1); break;
    case 8: FROM(4) zcall(n, a, 0); break;                                      /* call_1s */
    case 9: unlink_obj(a[0]); break;
    case 10: { uint32_t p = oprops(a[0]); if (rb(p)) print_z(p + 1, 1); break; }       /* 12.4: a name of no words */
    case 11: zret(a[0]); break;
    case 12: zpc = (zpc + s0 - 2) & (ZMEM - 1); break;
    case 13: print_z(packed(a[0]), 1); break;
    case 14: store(getvar(a[0], 1)); break;
    case 15: if (zv < 5) store(~a[0]); else zcall(n, a, 1); break;              /* not, and from version 5 call_1n */
    default: zwrong("no such instruction");
    } else if (kind == OP0) switch (code) {
    case 0: zret(1); break;
    case 1: zret(0); break;
    case 2: zpc = print_z(zpc, 1); break;
    case 3: zpc = print_z(zpc, 1); zout(13); zret(1); break;
    case 4: break;
    case 5: if (zv > 4) { zwrong("no such instruction"); break; } zsaved(z_save()); break;
    case 6: if (zv > 4) { zwrong("no such instruction"); break; } if (z_restore()) zrestored(); else zsaved(0); break;
    case 7: zforget_undo(); zinit(); break;
    case 8: zret(zpop()); break;
    case 9: if (zv < 5) zpop(); else store(zfp + 15); break;                    /* pop, and from version 5 catch */
    case 10: zquit = 1; break;
    case 11: zout(13); break;
    case 12: break;                                                             /* show_status: after version 3 it does nothing */
    case 13: {
        unsigned sum = 0;
        long len = (long)rw(0x1A) * (zv < 4 ? 2 : zv < 8 ? 4 : 8);
        for (long i = 0x40; i < len && i < ZMEM; i++) sum += zfile[i];
        branch((sum & 0xFFFF) == rw(0x1C));
        break;
    }
    case 15: FROM(5) branch(1); break;                                          /* piracy: the story is genuine */
    default: zwrong("no such instruction");
    } else if (kind == VAR) switch (code) {
    case 0: zcall(n, a, 0); break;
    case 1: ww((a[0] + 2 * a[1]) & 0xFFFF, a[2]); break;
    case 2: wb((a[0] + a[1]) & 0xFFFF, a[2] & 255); break;
    case 3: {
        uint32_t p = find_prop(a[0], a[1]);
        if (!p) { zwrong("put_prop of a property that is not there"); break; }
        if (prop_len(p) == 1) wb(prop_data(p), a[2] & 255); else ww(prop_data(p), a[2]);
        break;
    }
    case 4: {                                                                   /* read. There is no timer: 15, read, says what then */
        int end = z_line(a[0]);
        if (!end) { zstuck = 1; zpc = zat; zinstr--; break; }
        if (zv < 5 || a[1]) tokenise(a[0], a[1], 0, 0);
        if (zv >= 5) store((unsigned)end);
        break;
    }
    case 5: zout(a[0]); break;
    case 6: print_num(a[0]); break;
    case 7:
        if (s0 <= 0) { if (s0) zseed = (uint16_t)-s0; store(0); break; }
        zseed ^= (uint16_t)(zseed << 7); zseed ^= zseed >> 9; zseed ^= (uint16_t)(zseed << 8);
        store((zseed & 0x7FFF) % a[0] + 1);
        break;
    case 8: zpush(a[0]); break;
    case 9: putvar(a[0], zpop(), 1); break;
    case 10:                                                                    /* split_window. 8.7.2.1 */
        if (zv < 4) break;
        zupper = (int)a[0];
        if ((int)zrow > zupper) zrow = zcol = 1;
        break;
    case 11:                                                                    /* set_window. 8.7.2: the upper one's cursor goes to its corner */
        if (zv < 4) break;
        zwin = a[0] != 0;
        if (zwin) zrow = zcol = 1;
        break;
    case 12: FROM(4) zcall(n, a, 0); break;                                     /* call_vs2 */
    case 13: FROM(4)                                                            /* erase_window. -1 makes it one window again */
        if (s0 == -1) { zupper = 0; zwin = 0; }
        if (s0 == -1 || s0 == -2 || s0 == 1) zrow = zcol = 1;
        break;
    case 14: FROM(4) break;                                                     /* erase_line */
    case 15: FROM(4) if (zwin) { zrow = a[0]; zcol = a[1]; } break;             /* set_cursor: 8.7.2.3: only in the upper window */
    case 16: FROM(4) {                                                          /* get_cursor */
        unsigned row = zrow, col = zcol;
        if (!zwin) z_cursor(&row, &col);
        ww(a[0], row); ww(a[0] + 2, col);
        break;
    }
    case 17: FROM(4) break;                                                     /* set_text_style */
    case 18: FROM(4) break;                                                     /* buffer_mode */
    case 19:                                                                    /* output_stream. 7.1 */
        if (zv < 4) break;
        if (s0 == 1) zscreen = 1;
        else if (s0 == -1) zscreen = 0;
        else if (s0 == 3) {
            if (zns3 == 16) { zwrong("output_stream 3 more than 16 deep"); break; }
            zs3[zns3].table = a[1]; zs3[zns3++].n = 0;
        }
        else if (s0 == -3 && zns3) { zns3--; ww(zs3[zns3].table, zs3[zns3].n); }
        break;
    case 20: case 21: break;                                                    /* input_stream, sound_effect: taken, and nothing done */
    case 22: FROM(4) {                                                          /* read_char */
        int key = z_key();
        if (!key) { zstuck = 1; zpc = zat; zinstr--; break; }
        store((unsigned)key);
        break;
    }
    case 23: FROM(4) {                                                          /* scan_table. Its form: bit 7 for words, and each entry's length */
        unsigned form = n > 3 ? a[3] : 0x82, at = a[1], found = 0;
        for (unsigned i = 0; i < a[2] && !found; i++, at += form & 0x7F)
            if ((form & 0x80 ? rw(at) : rb(at)) == a[0]) found = at;
        store(found); branch(found != 0);
        break;
    }
    case 24: FROM(5) store(~a[0]); break;                                       /* not */
    case 25: FROM(5) zcall(n, a, 1); break;                                     /* call_vn */
    case 26: FROM(5) zcall(n, a, 1); break;                                     /* call_vn2 */
    case 27: FROM(5) tokenise(a[0], a[1], n > 2 ? a[2] : 0, n > 3 && a[3]); break;
    case 28: FROM(5) {                                                          /* encode_text */
        uint8_t word[16], e[6];
        for (unsigned i = 0; i < a[1] && i < 16; i++) word[i] = (uint8_t)rb(a[0] + a[2] + i);
        encode(word, a[1] < 16 ? (int)a[1] : 16, e);
        for (unsigned i = 0; i < 6; i++) wb(a[3] + i, e[i]);
        break;
    }
    case 29: FROM(5)                                                            /* copy_table */
        if (a[1] == 0) for (unsigned i = 0; i < a[2]; i++) wb(a[0] + i, 0);
        else if ((int16_t)a[2] < 0) for (int i = 0; i < -(int16_t)a[2]; i++) wb(a[1] + i, rb(a[0] + i));      /* from the front, come what may */
        else if (a[0] > a[1]) for (unsigned i = 0; i < a[2]; i++) wb(a[1] + i, rb(a[0] + i));
        else for (unsigned i = a[2]; i-- > 0; ) wb(a[1] + i, rb(a[0] + i));
        break;
    case 30: FROM(5) {                                                          /* print_table: a rectangle, down from where the cursor is */
        unsigned at = a[0], high = n > 2 ? a[2] : 1, skip = n > 3 ? a[3] : 0, left = zwin ? zcol : zlcol;
        for (unsigned r = 0; r < high; r++, at += skip) {
            if (r && zwin && !zns3) { zrow++; zcol = left; }
            else if (r) { zout(13); for (unsigned i = 0; i < left && !zns3; i++) zout(' '); }
            for (unsigned i = 0; i < a[1]; i++) zout(rb(at++));
        }
        break;
    }
    case 31: FROM(5) branch(znframes && a[0] <= zframes[znframes - 1].given); break;    /* check_arg_count */
    default: zwrong("no such instruction");
    } else switch (code) {                                                      /* 14: the instructions after $BE */
    case 0: if (n) store(0); else zsaved(z_save()); break;                      /* save. A part of memory as a file of its own: no */
    case 1: if (n || !z_restore()) store(0); else zrestored(); break;
    case 2: store(s1 >= 16 || s1 <= -16 ? 0 : s1 >= 0 ? a[0] << s1 : a[0] >> -s1); break;      /* log_shift */
    case 3: store(s1 >= 16 ? 0 : s1 >= 0 ? a[0] << s1 : s1 <= -16 ? (s0 < 0 ? 0xFFFF : 0) : (unsigned)(s0 >> -s1)); break;      /* art_shift */
    case 4:                                                                     /* set_font: 1 and 4 are the terminal's one font */
        if (a[0] == 0) store((unsigned)zfont);
        else if (a[0] == 1 || a[0] == 4) { store((unsigned)zfont); zfont = (int)a[0]; }
        else store(0);
        break;
    case 9:                                                                     /* save_undo */
        if (zhas_undo) snap_drop(&zundo);
        snap_take(&zundo); zhas_undo = 1;
        store(1);
        break;
    case 10:                                                                    /* restore_undo */
        if (!zhas_undo) { store(0); break; }
        snap_put(&zundo); snap_drop(&zundo); zhas_undo = 0;
        store(2);
        break;
    case 11: for (const char *p = plain(a[0]); *p; p++) zout((unsigned char)*p); break;        /* print_unicode */
    case 12: store(a[0] >= 32 && a[0] <= 126 ? 3 : 0); break;                   /* check_unicode: 1 it can be printed, 2 it can be typed */
    case 13: break;                                                             /* set_true_colour */
    default: zwrong("no such instruction");
    }
}

static void load_story(const char *path) {
    FILE *f = fopen(path, "rb");
    if (!f) { fprintf(stderr, "cannot read %s\n", path); exit(2); }
    zlen = (long)fread(zfile, 1, sizeof zfile, f);
    fclose(f);
}

/* ---------------------------------------------------------------- the reference alone
   It says of itself what dumb Frotz says with a screen of 80 by 255, so that the two can be given the same lines
   and print the same text. A line is a typed line. Where the story waits for one key, a line is keys: an empty
   one is the Return key, and of any other one each character is a key. */
static struct snap *snaps;
static int nsnaps;
static uint8_t keys_left[256];
static int nkeys_left, key_next;

static int stdin_line(uint8_t *to, int max) {
    int c, n = 0;
    while ((c = getchar()) != EOF && c != '\n') if (c != '\r' && n < max) to[n++] = (uint8_t)c;
    to[n] = 0;
    return c != EOF || n;
}
static int alone_line(unsigned text) {
    uint8_t line[256];
    int room = zv < 5 ? (int)rb(text) - 1 : (int)rb(text), had = zv < 5 ? 0 : (int)rb(text + 1), n = 0;
    nkeys_left = key_next = 0;
    if (!stdin_line(line, room - had < 250 ? room - had : 250)) return 0;
    for (; line[n]; n++) wb(text + (zv < 5 ? 1 : 2) + had + n, line[n] >= 'A' && line[n] <= 'Z' ? line[n] + 32 : line[n]);
    if (zv < 5) wb(text + 1 + n, 0); else wb(text + 1, had + n);
    lower_char('\n');
    return 13;
}
static int alone_key(void) {
    if (key_next == nkeys_left) {
        if (!stdin_line(keys_left, 255)) return 0;
        nkeys_left = (int)strlen((char *)keys_left); key_next = 0;
        if (!nkeys_left) return 13;
    }
    return keys_left[key_next++];
}
static void alone_cursor(unsigned *row, unsigned *col) { *row = 255; *col = zlcol + 1; }
static struct snap *snap_new(void) {
    snaps = realloc(snaps, (nsnaps + 1) * sizeof *snaps);
    memset(&snaps[nsnaps], 0, sizeof *snaps);
    return &snaps[nsnaps++];
}
static int alone_save(void) {
    uint8_t name[80];
    stdin_line(name, 79);
    struct snap *s = 0;
    for (int i = 0; i < nsnaps; i++) if (!strcmp(snaps[i].name, (char *)name)) s = &snaps[i];
    if (!s) { s = snap_new(); strcpy(s->name, (char *)name); }
    else snap_drop(s);
    snap_take(s);
    return 1;
}
static int alone_restore(void) {
    uint8_t name[80];
    stdin_line(name, 79);
    for (int i = 0; i < nsnaps; i++) if (!strcmp(snaps[i].name, (char *)name)) { snap_put(&snaps[i]); return 1; }
    return 0;
}
static int run_ref(int argc, char **argv) {
    if (argc < 3) return 2;
    load_story(argv[2]);
    zseed = 0x2B67;
    zroom = ZDEEP - 1;
    z_line = alone_line; z_key = alone_key; z_save = alone_save; z_restore = alone_restore; z_cursor = alone_cursor;
    zsays(0x01, 0x00, 0x1C);            /* bold, underlined and fixed-pitch text, and no timer */
    zsays(0x10, 0xFE, 0); zsays(0x11, 0x57, 0);         /* no pictures, mouse, sounds or menus */
    zsays(0x1E, 0, 1); zsays(0x1F, 0, 'F');
    zsays(0x20, 0, 255); zsays(0x21, 0, 80);
    zsays(0x22, 0, 0); zsays(0x23, 0, 80); zsays(0x24, 0, 0); zsays(0x25, 0, 255);
    zsays(0x26, 0, 1); zsays(0x27, 0, 1);
    zsays(0x32, 0, 1); zsays(0x33, 0, 1);
    zinit();
    while (!zquit && !zstuck) zstep();
    fwrite(ztext, 1, ztext_len, stdout);
    fprintf(stderr, "%s: %ld instructions, the stack %ld words at its deepest, object 0 used %ld times, %ld things wrong\n",
            zquit ? "quit" : "no more lines", zinstr, zmaxsp, zobj0, zbad);
    return zbad ? 1 : 0;
}

/* ---------------------------------------------------------------- the ROM, checked */
static unsigned cell(const char *name) { return ram[0xFE00 | C(name)]; }       /* the cells are in page $FE */
static unsigned dyn_at, stkl_at, stkh_at;
static uint8_t is_next[65536];                  /* NEXT, and its copies in the ROM: NEXTA, NEXTB ... */
static uint8_t *keys;
static long nkeys, key_at;
static int checking, started, pending_power;
static unsigned long long wait_steps, turn_from, slowest;
static FILE *stats;
static long nturns, mores;
static size_t asked_at;

static uint32_t rom_pc(void) {                  /* the ROM's PC stands on the last byte it read, not on the next one */
    return ((((cell("PCX") + 1) & 255) << 16 | cell("PCH") << 8 | cell("PCL")) + 1) & (ZMEM - 1);       /* X is the 64K less 1 */
}
static unsigned spill_at;
/* From version 5 the stack is longer than the ROM's window of 256 words: below the window, 128 words at a time
   are in pages of their own (SPILLIT in zork.asm). SPN pages are out, so the window's word 0 is word SPN × 128. */
static unsigned rom_below(void) { return zv == 3 ? 0 : cell("SPN") * 128; }
static unsigned rom_sp(void) { return rom_below() + cell("SP"); }
static unsigned rom_fp(void) {
    if (zv == 3) return (uint8_t)(cell("FB") - 15);
    return rom_sp() - ((cell("SP") - cell("FB") + 15) & 255);  /* the frame is less than the window below SP */
}
static unsigned rom_word(unsigned i) {
    unsigned below = rom_below();
    if (i >= below) return ram[stkh_at + i - below] << 8 | ram[stkl_at + i - below];
    unsigned at = spill_at + (i / 128) * 256 + i % 128;
    return ram[at + 128] << 8 | ram[at];
}

static int rom_line(unsigned text) {            /* the line is what the ROM left in the story's text buffer */
    if (zv > 4) {                               /* from version 5: its length, then the letters */
        unsigned n = zm[text + 1] = ram[dyn_at + text + 1];
        for (unsigned i = 0; i < n; i++) zm[text + 2 + i] = ram[dyn_at + text + 2 + i];
        lower_char('\n');
        return 13;
    }
    for (int i = 1; i < 256; i++) {
        zm[text + i] = ram[dyn_at + text + i];
        if (!zm[text + i]) break;
    }
    lower_char('\n');
    return 13;
}
static int same_as_rom(int say) {
    int ok = 1;
    if (zpc != rom_pc()) { ok = 0; if (say) fprintf(stderr, "  PC: the ROM has $%05X, the reference $%05X\n", (unsigned)rom_pc(), (unsigned)zpc); }
    if (zsp != rom_sp()) { ok = 0; if (say) fprintf(stderr, "  the stack: the ROM has %u words, the reference %u\n", rom_sp(), zsp); }
    if (zfp != rom_fp()) { ok = 0; if (say) fprintf(stderr, "  the frame: the ROM has it at %u, the reference at %u\n", rom_fp(), zfp); }
    if (zseed != (cell("SEEDH") << 8 | cell("SEEDL"))) { ok = 0; if (say) fprintf(stderr, "  the random numbers: the ROM has $%04X, the reference $%04X\n", cell("SEEDH") << 8 | cell("SEEDL"), zseed); }
    for (unsigned i = 0; i < zsp && i < rom_sp(); i++) {
        unsigned w = rom_word(i);
        if (w != zstk[i]) { ok = 0; if (say) fprintf(stderr, "  the stack's word %u: the ROM has $%04X, the reference $%04X\n", i, w, zstk[i]); break; }
    }
    if (memcmp(ram + dyn_at, zm, zstatic)) {
        ok = 0;
        for (unsigned i = 0; say && i < zstatic; i++) if (ram[dyn_at + i] != zm[i]) {
            fprintf(stderr, "  memory at $%04X: the ROM has $%02X, the reference $%02X\n", i, ram[dyn_at + i], zm[i]);
            if (say++ > 8) break;
        }
    }
    return ok;
}
static void fail(const char *why) {
    fprintf(stderr, "THE ROM AND THE REFERENCE DIFFER %s\n  after instruction %ld, at $%05X: code $%02X\n", why, zinstr, (unsigned)zat, zop);
    same_as_rom(1);
    fwrite(out, 1, out_len, stdout);
    exit(3);
}
/* save and restore, when the ROM has just done one: the reference cannot see the card, so it is
   told by what the ROM did. A save was done or not: the ROM's PC shows which. A restore brought
   back a state that the reference saved, and it must be one of them, to the byte. */
static int rom_key(void) { return cell("KC"); }                 /* the key the ROM read */
static void rom_cursor(unsigned *row, unsigned *col) { *row = cell("LROW"); *col = cell("COL") + 1; }
static int rom_save(void) { return 2; }
static int rom_restore(void) { return 2; }
static void rom_did_save(void) {
    uint32_t at = zpc;
    struct snap *s = snap_new();
    snap_take(s);
    zsaved(1);
    if (same_as_rom(0)) return;
    snap_drop(s); nsnaps--;
    zpc = at; zsaved(0);
}
static void rom_did_restore(void) {
    struct snap now;
    uint32_t at = zpc;
    zforget_undo();
    snap_take(&now);
    for (int i = nsnaps - 1; i >= 0; i--) {
        snap_put(&snaps[i]);
        if (zv < 4) branch(1); else store(2);   /* (the PC is the save's, on its branch or store byte) */
        if (same_as_rom(0)) { snap_drop(&now); return; }
    }
    snap_put(&now); snap_drop(&now);
    zpc = at; zsaved(0);
}
/* What the ROM says of itself in the header, from version 4: whatever it changed in the story's first 64 bytes
   before the story's first instruction, so that a restart in the reference does the same */
static void rom_header(void) {
    nzhdr = 0;
    if (zfile[0] == 3) return;
    for (unsigned i = 1; i < 64; i++) {
        unsigned f = zfile[i], r = ram[dyn_at + i];
        if (f != r) zsays(i, ~(f & ~r) & 255, r & ~f);
    }
}
static void zstep_with_rom(void) {
    uint32_t at = zpc;
    unsigned op = rb(at);
    if (zv == 3 && op == 0xB5) { zat = at; zop = op; zinstr++; zpc++; rom_did_save(); }
    else if (zv == 3 && op == 0xB6) { zat = at; zop = op; zinstr++; zpc++; rom_did_restore(); }
    else if (zv > 3 && op == 0xBE && rb(at + 1) == 0 && rb(at + 2) == 0xFF) { zat = at; zop = op; zinstr++; zpc += 3; rom_did_save(); }
    else if (zv > 3 && op == 0xBE && rb(at + 1) == 1 && rb(at + 2) == 0xFF) { zat = at; zop = op; zinstr++; zpc += 3; rom_did_restore(); }
    else zstep();
}

static void junk(void) {                /* power on: nothing is known but that PC is 0 and the UART is reset */
    for (unsigned i = 0; i < 65536; i++) ram[i] = rand();
    mar = rand() & 0xFFFF; a = rand() & 255; cy = rand() & 1;
    pc = speed_mode = rx_ready = lcr = 0;
    s = FETCH;
}

static int run_rom(int argc, char **argv) {
    if (argc < 5) return 2;
    load_rom(argv[2]);
    read_cfg(argv[3]);
    card_start();
    checking = strcmp(argv[4], "-") != 0;
    if (checking) load_story(argv[4]);
    if (argc > 5) { stats = fopen(argv[5], "w"); fprintf(stats, "{\"turns\":["); }
    unsigned keywait = C("KEY0"), halt = C("HALT");
    for (int i = 0; i < ncfg; i++)
        if (!strncmp(cfg[i].name, "NEXT", 4)) is_next[cfg[i].v] = 1;
    dyn_at = C("DYN"); stkl_at = C("STKL"); stkh_at = C("STKH"); spill_at = C("SPILL");
    if (checking && zfile[0] != 3) zroom = 1024;        /* the window and six pages below it */
    flags_and = (uint8_t)C("FLAGAND"); flags_or = (uint8_t)C("FLAGOR");
    unsigned long long max = getenv("ZORK_MAX") ? strtoull(getenv("ZORK_MAX"), 0, 0) : 40000000000ULL;
    const char *profile = getenv("ZORK_PROFILE");
    FILE *walk = getenv("ZORK_WALK") ? fopen("walk.txt", "w") : 0;
    uint32_t walk_pc = walk ? strtoul(getenv("ZORK_WALK"), 0, 16) : 0;
    unsigned walk_at = 0; int walking = 0; unsigned long long walk_from = 0;
    long walk_n = getenv("ZORK_WALK_N") ? atol(getenv("ZORK_WALK_N")) : 1;       /* which time the PC is there: the first, unless said */
    srand(getenv("ZORK_SEED") ? atoi(getenv("ZORK_SEED")) : 1);
    junk();
    z_line = rom_line; z_save = rom_save; z_restore = rom_restore; z_key = rom_key; z_cursor = rom_cursor;
    zseed = 0x2B67;
    if (getenv("MODEL_WATCH")) watch_load(getenv("MODEL_WATCH"));
    const char *ended = "budget";
    unsigned cur = 0;
    while (steps - wait_steps < max) {
        if (watch) watch_step();
        if (s == FETCH) {
            at = pc;
            if (walking && walk_at) fprintf(walk, "%04X %llu %04X %02X %u\n", walk_at - 1, steps - walk_from, mar, a, cy);
            if (is_next[pc]) {                        /* ZORK_WALK: every instruction of the ROM, for one of the story's */
                if (walking) { fclose(walk); walk = 0; walking = 0; }
                else if (walk && rom_pc() == walk_pc && --walk_n == 0) walking = 1;
            }
            walk_at = pc + 1; walk_from = steps;
            cur = pc;
            if (profile) prof_times[cur]++;
            if (pc == halt) { ended = "halt"; break; }
            if (is_next[pc] && checking) {
                if (!started) { rom_header(); zinit(); started = 1; }
                else zstep_with_rom();
                if (!same_as_rom(0)) fail("");
                if (zbad > 10) fail("(the reference found too much wrong with the story)");
            }
            if (pc == keywait && !rx_ready) {
                if (turn_from) {
                    unsigned long long t = steps - turn_from;
                    if (stats) fprintf(stats, "%s%llu", nturns++ ? "," : "", t);
                    if (t > slowest) slowest = t;
                    turn_from = 0;
                }
                if (out_len >= 6 && !memcmp(out + out_len - 6, "[MORE]", 6)) { rx_ready = 1; rx_byte = ' '; mores++; goto go; }
                if (out_len >= 6 && !memcmp(out + out_len - 6, "Card? ", 6) && asked_at != out_len) {
                    card.in = 1; card_power(); card.pull = 0;
                    rx_ready = 1; rx_byte = ' '; asked_at = out_len; goto go;
                }
                if (key_at >= nkeys) { ended = "needkey"; break; }
                unsigned k = keys[key_at++];
                if (k == 0xFF) { junk(); flow = 0; card_pins(0); card_power(); started = 0; zseed = 0x2B67; continue; }
                if (k == 0xFE) { pc = speed_mode = rx_ready = lcr = 0; flow = 0; card_pins(0); started = 0; zseed = 0x2B67; continue; }
                if (k == 0xFD) {
                    unsigned long long n = (unsigned long long)keys[key_at++] * 737280, to = steps + n;
                    while (steps < to) { if (watch) watch_step(); if (s == FETCH) at = pc; step(); }
                    wait_steps += n;
                    started = 0; checking = 0;          /* (the ROM's random numbers have been stirred) */
                    continue;
                }
                if (k == 0xF7) { card.in = 0; continue; }
                if (k == 0xF6) { card.in = 1; card_power(); continue; }
                if (k == 0xF5 || k == 0xF4) { card.wfail = k == 0xF5; continue; }
                rx_ready = 1; rx_byte = k;
                if (k == 13) turn_from = steps;
            }
        }
    go: step();
        if (profile) prof_steps[cur]++;
    }
    (void)pending_power;
    fwrite(out, 1, out_len, stdout);
    if (stats) {
        fprintf(stats, "],\n\"ended\":\"%s\",\"steps\":%llu,\"instructions\":%ld,\"stack\":%ld,\"object0\":%ld,\"wrong\":%ld,\"faults\":%ld,"
                "\"read\":%ld,\"written\":%ld,\"cardwrong\":%ld,\"slowest\":%llu,\"mores\":%ld}\n",
                ended, steps - wait_steps, zinstr, zmaxsp, zobj0, zbad, faults, card.reads, card.writes, card.wrong, slowest, mores);
        fclose(stats);
    }
    if (getenv("ZORK_TEXT")) { FILE *f = fopen(getenv("ZORK_TEXT"), "wb"); fwrite(ztext, 1, ztext_len, f); fclose(f); }
    if (getenv("ZORK_RAM")) { FILE *f = fopen(getenv("ZORK_RAM"), "wb"); fwrite(ram, 1, 65536, f); fclose(f); }
    fprintf(stderr, "%s: %llu steps, %ld instructions checked, %ld sectors read, %ld written\n",
            ended, steps - wait_steps, checking ? zinstr : 0L, card.reads, card.writes);
    if (faults > 20) fprintf(stderr, "fault: and %ld more\n", faults - 20);
    if (card.wrong) fprintf(stderr, "card: %ld things wrong\n", card.wrong);
    if (profile) prof_end(profile);
    card_end();
    return card.wrong || zbad || faults ? 1 : 0;
}

int main(int argc, char **argv) {
    if (getenv("ZORK_TRACE")) ztrace = fopen(getenv("ZORK_TRACE"), "w");
    if (argc > 1 && !strcmp(argv[1], "ref")) return run_ref(argc, argv);
    if (argc > 1 && !strcmp(argv[1], "rom")) {
        size_t cap = 1 << 16;
        keys = malloc(cap);
        for (int c; (c = getchar()) != EOF; ) {
            if ((size_t)nkeys == cap) keys = realloc(keys, cap *= 2);
            keys[nkeys++] = (uint8_t)c;
        }
        return run_rom(argc, argv);
    }
    fprintf(stderr, "zork_bench rom ROM.bin CFG STORY|- [STATS.json] < keys\nzork_bench ref STORY < lines\n");
    return 2;
}
