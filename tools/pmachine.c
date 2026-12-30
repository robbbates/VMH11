/* A reference p-machine, in plain C: the machine that the UCSD p-System II.0 runs on.

   It is what pascal.asm is checked against (tools/pascal_bench.c takes this file in), and it also runs
   by itself. It was written from the University's own papers: the chapter on the p-machine in the II.0
   manual, the Z80 and PDP-11 interpreters that the University released, and what the volumes'
   own code expects. It takes nothing from the ROM but where things are kept, which is below.

       cc -O2 -o pmachine tools/pmachine.c -lm
       pmachine CARD [CARD.OUT] < keys          a card image (docs/sd-card.md). Prints what goes to the terminal

   The word: 16 bits, low byte first. The volumes were made for a machine that has it so.
   A real: IEEE 754 single precision, low byte first, 0 instead of numbers too small for it. The volumes'
   own constants are so.

   WHERE THINGS ARE. These are this interpreter's own choices, and the ROM's too:
     - The stack that expressions are worked out on is not in the RAM that programs see. It is EMAX words deep,
       and a frame's own. When a procedure is called, the words that wait there (those that are not its
       parameters) go into RAM on top of the caller's frame, and come back when it returns.
     - A frame, from its lowest address up, with MP on the first of the six words:
           -4  the old BASE (only for a procedure at lex level 0 or -1)
           -2  how many bytes of words waited
            0  static link    2  dynamic link    4  the caller's JTAB   6  its SEG
            8  its IPC, as the address of the last byte that was read   10  its SP
           12  the parameters, the last one first, and after them the variables
     - An error in a program is noted as the system wants it, the words that wait are dropped, and
       procedure 2 of segment 0 is called. */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { P_SYSCOM = 0x0100, P_SEGTBL = 0x0160, P_INTSEG = 0x0220, P_HEAP = 0x0780, P_TOP = 0xFE00, EMAX = 53,
       P_VOL0 = 131072, P_VOLSIZE = 32768 };
/* page 0 stays 0: the compiler reads through NIL, and only a 0 there does it no harm */
enum { IORSLT = P_SYSCOM + 0, XEQERR = P_SYSCOM + 2, SYSUNIT = P_SYSCOM + 4, BUGSTATE = P_SYSCOM + 6, GDIRP = P_SYSCOM + 8, BOMBP = P_SYSCOM + 10, STKBASE = P_SYSCOM + 12, LASTMP = P_SYSCOM + 14, SC_JTAB = P_SYSCOM + 16,
       SC_SEG = P_SYSCOM + 18, MEMTOP = P_SYSCOM + 20, BOMBIPC = P_SYSCOM + 22, HLTLINE = P_SYSCOM + 24, BRKPTS = P_SYSCOM + 26, CRTINFO = P_SYSCOM + 74 };
/* (a list of names in one declaration is laid out backwards: the last of them first) */
enum { CR_UP = P_SYSCOM + 78, CR_DOWN, CR_LEFT, CR_RIGHT, CR_EOF, CR_FLUSH, CR_BREAK, CR_STOP, CR_CHARDEL, CR_BADCH };
enum { NILP = 0 };

static uint8_t pm[65536];               /* what programs see: from 0 to P_TOP */
static uint16_t est[EMAX + 4];          /* the expression stack. est[1] to est[ed] */
static int ed;
static uint16_t ipc, mp, base, sp, np, seg, jtab;       /* ipc: the next byte */
static int p_halted;
static unsigned long long p_count;      /* instructions done */
static uint16_t p_at; static uint8_t p_op;              /* the one being done: where, and its code */

/* every store is noted, for the bench */
static uint16_t p_wrote[70000]; static int p_nwrote;
static unsigned g8(unsigned a) { return pm[a & 65535]; }
static unsigned g16(unsigned a) { return g8(a) | g8(a + 1) << 8; }
static void s8(unsigned a, unsigned v) {
    a &= 65535; pm[a] = (uint8_t)v;
    if (p_nwrote < 70000) p_wrote[p_nwrote++] = (uint16_t)a;
}
static void s16(unsigned a, unsigned v) { s8(a, v); s8(a + 1, v >> 8); }
static unsigned selfrel(unsigned a) { return (a - g16(a)) & 65535; }
static unsigned f8(void) { return g8(ipc++); }
static unsigned big(void) { unsigned b = f8(); return b < 128 ? b : (b & 127) << 8 | f8(); }

/* ---- who runs it says how to talk to the world */
static void (*p_putc)(int c);           /* a byte for the terminal */
static void (*p_conread)(int unit, unsigned addr, unsigned len, unsigned ctl);   /* bytes from the keyboard: store them, echo them */
static int (*p_sector)(long n, uint8_t *buf, int write);                         /* 0: done */
static int (*p_keys)(void);             /* how many keys wait: for UNITSTATUS */
static float (*p_func)(int csp, float x);                                       /* sine and so on */

static void p_error(int n);
static int p_failed;                    /* an error came: what is left of the instruction is not done */

static void push(unsigned v) {
    if (p_failed) return;
    if (ed == EMAX) { p_error(4); return; }
    est[++ed] = (uint16_t)v;
}
static unsigned pop(void) { return ed > 0 ? est[ed--] : (ed--, 0); }
static int16_t popi(void) { return (int16_t)pop(); }
static float popr(void) { uint32_t w = pop(); w |= pop() << 16; float f; memcpy(&f, &w, 4); return f; }
static void pushr(double d) {            /* d is exact, or nearer than any rounding can tell */
    uint32_t w; float f = (float)d;
    if (isnan(f) || isinf(f)) { p_error(12); return; }
    if (fabs(d) < 0x1.ffffffp-127) f = 0;               /* it does not round to the smallest there is */
    if (f == 0) f = 0;                                  /* there is no minus nought */
    memcpy(&w, &f, 4); if (w == 0x80000000u) w = 0;
    push(w >> 16); push(w & 65535);
}

/* ---- procedures */
static unsigned proc_of(unsigned s, unsigned n) { return selfrel(s - 2 * n); }

static int unit_read(int unit, unsigned addr, unsigned len, int block);

static int get_segment(unsigned n) {            /* 0: an error came */
    unsigned e = P_INTSEG + 4 * (n & 31), t = P_SEGTBL + 6 * (n & 31), len, r;
    if (g8(e)) { s8(e, g8(e) + 1); return 1; }
    len = g16(t + 4);
    if (!len) { p_error(2); return 0; }
    if ((int)sp - (int)len - (int)np < 64) { p_error(4); return 0; }
    sp -= len;
    r = unit_read(g16(t), sp, len, g16(t + 2));
    s16(IORSLT, r);
    if (r) { p_error(9); return 0; }
    if (g8(sp + len - 2) != n) { p_error(2); return 0; }
    s8(e, 1); s16(e + 2, sp + len - 2);
    return 1;
}
static void drop_segment(unsigned n) { unsigned e = P_INTSEG + 4 * (n & 31); s8(e, g8(e) - 1); }

enum { LOCAL, GLOBAL, INTERMEDIATE, BASEPROC };
static void call(unsigned newseg, unsigned n, int how, int external, unsigned segno) {
    unsigned j, data, parm, k, wait, ssp = sp, newmp, words;
    int lex;
    if (!external) newseg = seg;
    /* how many parameters there are is written in the segment: so it has to be there first */
    if (external && segno != 0 && !g8(P_INTSEG + 4 * (segno & 31))) {
        /* the segment is not in memory. All that waits goes to RAM first, parameters too, so that the
           segment can be read under it. They are taken back from there */
        unsigned at = sp;
        int all = ed;
        for (int i = 1; i <= ed; i++) { at -= 2; s16(at, est[i]); }
        sp = at;
        if (!get_segment(segno)) return;
        newseg = g16(P_INTSEG + 4 * (segno & 31) + 2);
        j = proc_of(newseg, n);
        if (g8(j) == 0) { drop_segment(segno); p_error(11); return; }
        parm = g16(j - 6); words = parm / 2;
        wait = all - words;
        ssp = at + parm;                        /* the parameters are gone when it returns */
    } else {
        if (external) {
            if (segno == 0) { s8(P_INTSEG, g8(P_INTSEG) + 1); newseg = g16(P_INTSEG + 2); }
            else { get_segment(segno); newseg = g16(P_INTSEG + 4 * (segno & 31) + 2); }
        }
        j = proc_of(newseg, n);
        if (g8(j) == 0) { if (external) drop_segment(segno); p_error(11); return; }   /* another machine's code */
        parm = g16(j - 6); words = parm / 2;
        wait = ed - words;
        for (unsigned i = 1; i <= wait; i++) { ssp -= 2; s16(ssp, est[i]); }
        sp = ssp;
    }
    data = g16(j - 8);
    if ((int)sp - (int)data - (int)parm - (int)np < 80) { if (external) drop_segment(segno); np = P_HEAP; p_error(4); return; }
    newmp = sp - data - parm - 12;
    for (k = 0; k < words; k++) s16(newmp + 12 + 2 * k, est[ed - k]);
    ed = 0;
    s16(newmp + 10, ssp); s16(newmp + 8, ipc - 1); s16(newmp + 6, seg); s16(newmp + 4, jtab); s16(newmp + 2, mp);
    s16(newmp - 2, 2 * wait);
    sp = newmp - 2;
    lex = (int8_t)g8(j + 1);
    if (how == INTERMEDIATE && lex <= 0) how = BASEPROC;
    switch (how) {
    case LOCAL: s16(newmp, mp); break;
    case GLOBAL: s16(newmp, base); break;
    case BASEPROC: s16(newmp - 4, base); s16(newmp, g16(base)); base = newmp; sp -= 2; break;
    default: {
        unsigned m = mp, jt = jtab;             /* up the callers, to the first that is one level out */
        while ((int8_t)g8(jt + 1) != lex - 1) { jt = g16(m + 4); m = g16(m + 2); }
        s16(newmp, m); }
    }
    mp = newmp; seg = newseg; jtab = j; ipc = selfrel(j - 2);
}
static void give_back(unsigned n) {             /* RNP */
    uint16_t r[256]; unsigned wait, s, i;
    for (i = 0; i < n; i++) r[i] = g16(mp + 12 + 2 * i);
    wait = g16(mp - 2) / 2; s = g16(mp + 6);
    sp = g16(mp + 10); jtab = g16(mp + 4); ipc = g16(mp + 8) + 1;
    if (s != seg) { drop_segment(g8(seg)); seg = s; }
    mp = g16(mp + 2);
    ed = 0;
    for (i = 0; i < wait; i++) est[++ed] = g16(sp + 2 * (wait - 1 - i));
    sp += 2 * wait;
    for (i = n; i > 0; i--) push(r[i - 1]);
}
static void p_error(int n) {
    if (p_failed) return;
    s16(XEQERR, n); s16(BOMBIPC, ipc - 1);
    if (n == 4) np = P_HEAP;
    ed = 0; p_failed = 0;
    if (sp > mp - 2) sp = mp - 2;
    call(0, 2, INTERMEDIATE, 1, 0);
    s16(BOMBP, mp);
    s16(LASTMP, mp);
    p_failed = 1;
}

/* ---- the units */
static int unit_volume(int unit) { return unit == 4 || unit == 5 ? unit - 4 : unit >= 9 && unit <= 12 ? unit - 7 : -1; }
static int unit_read(int unit, unsigned addr, unsigned len, int block) {
    uint8_t b[512]; long s = P_VOL0 + (long)unit_volume(unit) * P_VOLSIZE + block;
    if (block & 0x8000) return 17;
    while (len) {
        unsigned k = len < 512 ? len : 512;
        if (p_sector(s++, b, 0)) return 9;
        for (unsigned i = 0; i < k; i++) s8(addr + i, b[i]);
        addr += k; len -= k;
    }
    return 0;
}
static int unit_write(int unit, unsigned addr, unsigned len, int block) {
    uint8_t b[512]; long s = P_VOL0 + (long)unit_volume(unit) * P_VOLSIZE + block;
    if (block & 0x8000) return 17;
    while (len) {
        unsigned k = len < 512 ? len : 512;
        memset(b, 0, 512);
        for (unsigned i = 0; i < k; i++) b[i] = g8(addr + i);
        if (p_sector(s++, b, 1)) return 9;
        addr += k; len -= k;
    }
    return 0;
}
/* The console. The system's settings are for a terminal of one-byte commands, and this one takes ANSI's */
static int con_dle, con_xy, con_x;
static void con_str(const char *s) { while (*s) p_putc(*s++); }
static void con_out(int c, int plain) {
    char t[24];
    if (con_xy == 1) { con_x = c - 32; con_xy = 2; return; }
    if (con_xy == 2) { con_xy = 0; sprintf(t, "\033[%d;%dH", (uint8_t)(c - 31), (uint8_t)(con_x + 1)); con_str(t); return; }
    if (con_dle) { con_dle = 0; for (c = (uint8_t)(c - 32); c > 0; c--) p_putc(' '); return; }
    switch (c) {
    case 16: if (plain) break; con_dle = 1; return;
    case 13: p_putc(13); if (!plain) p_putc(10); return;
    case 11: con_str("\033[J"); return;
    case 12: con_str("\033[H\033[J"); return;
    case 25: con_str("\033[H"); return;
    case 28: con_str("\033[C"); return;
    case 29: con_str("\033[K"); return;
    case 30: con_xy = 1; return;
    case 31: con_str("\033[A"); return;
    }
    p_putc(c);
}
static void unit_io(int write) {
    unsigned ctl = pop(), block = pop(), len = pop(), off = pop(), b = pop(), unit = pop(), r = 0, a = (b + off) & 65535;
    if (unit == 1 || unit == 2) {
        if (write) while (len--) con_out(g8(a++), ctl & 4);
        else p_conread(unit, a, len, ctl);
    } else if (unit < 256 && unit_volume(unit) >= 0) r = write ? unit_write(unit, a, len, block) : unit_read(unit, a, len, block);
    else r = unit >= 3 && unit <= 8 ? 9 : 2;
    s16(IORSLT, r);
}
static unsigned unit_there(unsigned u) { return u == 1 || u == 2 || (u < 256 && unit_volume(u) >= 0) ? 0 : u >= 3 && u <= 8 ? 9 : 2; }

/* ---- IDSEARCH. The numbers are the compiler's own, in the order its SYMBOL and OPERATOR are declared */
static const struct { const char *name; uint8_t sy, op; } p_word[] = {
    {"AND",39,2},{"ARRAY",44,15},{"BEGIN",19,15},{"CASE",21,15},{"CONST",28,15},{"DIV",39,3},{"DO",6,15},{"DOWNTO",8,15},
    {"ELSE",13,15},{"END",9,15},{"EXTERNAL",53,15},{"FILE",46,15},{"FOR",24,15},{"FORWARD",34,15},{"FUNCTION",32,15},{"GOTO",26,15},
    {"IF",20,15},{"IMPLEMEN",52,15},{"IN",41,14},{"INTERFAC",51,15},{"LABEL",27,15},{"MOD",39,4},{"NOT",38,15},{"OF",11,15},{"OR",40,7},
    {"PACKED",43,15},{"PROCEDUR",31,15},{"PROGRAM",33,15},{"RECORD",45,15},{"REPEAT",22,15},{"SEGMENT",33,15},{"SEPARATE",54,15},
    {"SET",42,15},{"THEN",12,15},{"TO",7,15},{"TYPE",29,15},{"UNIT",50,15},{"UNTIL",10,15},{"USES",49,15},{"VAR",30,15},{"WHILE",23,15},{"WITH",25,15}};
static int up(int c) { c &= 127; return c >= 96 ? c - 32 : c; }
static void idsearch(void) {
    unsigned buf = pop(), cur = pop(), a = buf + g16(cur), i, n = 0, c;
    char id[9] = "        ";
    for (c = up(g8(a)); ; c = up(g8(++a))) {
        if (c != '_' || !n) {
            if (n && !((c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9'))) break;
            if (n < 8) id[n] = c;
            n++;
        }
    }
    s16(cur, a - 1 - buf);
    for (i = 0; i < sizeof p_word / sizeof *p_word; i++) {
        char w[9]; sprintf(w, "%-8s", p_word[i].name);
        if (!memcmp(w, id, 8)) { s16(cur + 2, p_word[i].sy); s16(cur + 4, p_word[i].op); return; }
    }
    s16(cur + 2, 0);
    for (i = 0; i < 8; i++) s8(cur + 6 + i, id[i]);
}
static void treesearch(void) {
    unsigned target = pop(), found = pop(), root = pop();
    int r, i;
    for (;;) {
        for (i = 0; i < 8 && g8(target + i) == g8(root + i); i++) ;
        if (i == 8) { r = 0; break; }
        unsigned next = g16(root + (g8(target + i) > g8(root + i) ? 8 : 10));
        if (next == NILP) { r = g8(target + i) > g8(root + i) ? 1 : -1; break; }
        root = next;
    }
    s16(found, root); push(r);
}

/* ---- sets: a set of n words is n on top, and under it the words, the first word next */
typedef struct { unsigned n; uint16_t w[256]; } Set;
/* A set is its words and on top of them how many there are. One of more than SMAX words would not go into the ROM's
   window, so it is on the stack in RAM, first word lowest, and in its words' place is its address */
#define SMAX 16
static int long_sets;                   /* one was used: what is under the stack need not be the same any more */
static int take(unsigned bytes) {       /* 0: no room */
    if ((int)sp - (int)bytes - (int)np < 64) { p_error(4); return 0; }
    sp -= bytes; return 1;
}
static unsigned osp;                    /* where the stack was before the sets that were popped */
static void pop_set(Set *s) {
    unsigned i, a;
    memset(s, 0, sizeof *s); s->n = pop() & 255;
    if (s->n > SMAX) {
        a = pop(); osp = a + 2 * s->n; long_sets = 1;
        for (i = 0; i < s->n; i++) s->w[i] = g16(a + 2 * i);
    } else for (i = 0; i < s->n; i++) s->w[i] = pop();
}
static void push_words(const Set *s) {
    unsigned i;
    sp = osp;
    if (s->n > SMAX) {
        long_sets = 1; sp -= 2 * s->n;
        for (i = 0; i < s->n; i++) s16(sp + 2 * i, s->w[i]);
        push(sp);
    } else for (i = s->n; i > 0; i--) push(s->w[i - 1]);
}
/* the ROM puts the short one of two sets on the stack too, if the other is long */
static void two_sets(Set *s, Set *t) {
    osp = sp;
    pop_set(t); pop_set(s);
    if ((t->n > SMAX) != (s->n > SMAX)) {
        unsigned was = sp;
        if (take(2 * (t->n > SMAX ? s->n : t->n))) sp = was;
    }
}

static int str_cmp(unsigned a, unsigned b, int an, int bn) {
    for (int i = 0; i < an && i < bn; i++) if (g8(a + i) != g8(b + i)) return (int)g8(a + i) - (int)g8(b + i);
    return an - bn;
}
static unsigned relation(int op, int c) {       /* c: below, at or above 0 */
    switch (op) { case 175: return c == 0; case 176: return c >= 0; case 177: return c > 0; case 180: return c <= 0; case 181: return c < 0; default: return c != 0; }
}
static void compare(int op) {
    unsigned type = f8(), n = type >= 10 ? big() : 0, a, b;
    int c = 0;
    switch (type) {
    case 2: { float y = popr(), x = popr(); c = x < y ? -1 : x > y; break; }
    case 4: {
        uint8_t s1[256], s2[256];
        b = pop(); a = pop();
        if (b < 256) { s2[0] = 1; s2[1] = b; } else for (int i = 0; i <= (int)g8(b); i++) s2[i] = g8(b + i);
        if (a < 256) { s1[0] = 1; s1[1] = a; } else for (int i = 0; i <= (int)g8(a); i++) s1[i] = g8(a + i);
        int m = s1[0] < s2[0] ? s1[0] : s2[0];
        c = memcmp(s1 + 1, s2 + 1, m); if (!c) c = s1[0] - s2[0];
        break; }
    case 6: b = pop() & 1; a = pop() & 1; c = (int)a - (int)b; break;
    case 8: {
        Set y, x; two_sets(&x, &y); if (p_failed) return; sp = osp;
        int sub = 1, sup = 1;
        for (int i = 0; i < 256; i++) { if (x.w[i] & ~y.w[i]) sub = 0; if (y.w[i] & ~x.w[i]) sup = 0; }
        push(op == 175 ? sub && sup : op == 183 ? !(sub && sup) : op == 180 ? sub : sup);
        return; }
    case 10: b = pop(); a = pop(); c = str_cmp(a, b, n, n); break;
    case 12: b = pop(); a = pop(); c = str_cmp(a, b, 2 * n, 2 * n); break;
    default: p_error(11); return;
    }
    push(relation(op, c));
}

static void p_exit(void) {
    unsigned p = pop(), s = pop(), m = mp, j, sys = g16(base);
    ipc = selfrel(jtab - 4);
    if (g8(jtab) == (p & 255) && g8(seg) == (s & 255)) return;
    for (;;) {
        if (m == sys) { p_error(3); return; }
        j = g16(m + 4);
        s16(m + 8, selfrel(j - 4) - 1);
        if (g8(j) == (p & 255) && g8(g16(m + 6)) == (s & 255)) return;
        m = g16(m + 2);
    }
}
static void drop_dir(void) { if (g16(GDIRP) != NILP) { np = g16(GDIRP); s16(GDIRP, NILP); } }

static float p_pot(int n) {             /* 10 to the n, as the ROM gets it: ten, squared again and again */
    volatile float r = 1, b = 10;
    for (;;) {
        if (n & 1) r = r * b;
        if (!(n >>= 1)) return r;
        b = b * b;
    }
}

static void standard(int n) {
    unsigned a, b, c, d; int k, i; float f;
    switch (n) {
    case 0: if (g16(IORSLT)) p_error(10); break;
    case 1: drop_dir(); a = pop(); b = pop(); s16(b, np);
            if ((np + 2 * a) > 65535u || (int)sp - (int)(np + 2 * a) < 64) { p_error(4); break; }
            np += 2 * a; break;
    case 2: case 3: k = popi(); a = popi(); b = pop(); c = popi(); d = pop();
            if (k > 0 && n == 2) for (i = 0; i < k; i++) s8(b + a + i, g8(d + c + i));
            if (k > 0 && n == 3) for (i = k - 1; i >= 0; i--) s8(b + a + i, g8(d + c + i));
            break;
    case 4: p_exit(); break;
    case 5: unit_io(0); break;
    case 6: unit_io(1); break;
    case 7: idsearch(); break;
    case 8: treesearch(); break;
    case 9: a = pop(); b = pop(); s16(a, 0); s16(b, 0); break;                  /* there is no clock */
    case 10: c = pop(); k = popi(); a = popi(); b = pop(); for (i = 0; i < k; i++) s8(b + a + i, c); break;
    case 11: pop(); a = pop(); a += pop(); c = pop() & 255; d = pop() & 1; k = popi();
            for (i = 0; i != k && (g8(a + i) == c) == (int)d; i += k < 0 ? -1 : 1) ;
            push(i); break;
    case 12: pop(); a = pop(); a += pop(); b = pop(); s16(IORSLT, unit_there(b)); s16(a, b == 1 || b == 2 ? p_keys() : 0); break;
    case 21: a = pop(); get_segment(a & 31); break;
    case 22: a = pop() & 31; drop_segment(a); if (!g8(P_INTSEG + 4 * a)) sp = g16(P_INTSEG + 4 * a + 2) + 2; break;
    case 23: f = popr(); if (fabsf(f) >= 32768.0f) p_error(5); else push((int)f); break;
    case 24: { double y = popr(); y = y < 0 ? ceil(y - 0.5) : floor(y + 0.5); if (fabs(y) >= 32768) p_error(5); else push((int)y); break; }
    case 25: case 26: case 27: case 28: case 29: case 30: case 31:
            f = popr(); if (((n == 27 || n == 29) && f <= 0) || (n == 31 && f < 0)) p_error(12);
            else if (n < 27 && fabs(f * 0.636619772f) >= 32767.5) p_error(5);       /* (too many quarter turns to count) */
            else pushr(p_func(n, f)); break;
    case 32: drop_dir(); s16(pop(), np); s16(LASTMP, mp); break;
    case 33: np = g16(pop()); s16(GDIRP, NILP); break;
    case 34: push(g16(IORSLT)); break;
    case 35: pop(); push(0); break;
    case 36: k = popi(); if (k < 0 || k > 38) p_error(1); else pushr(p_pot(k)); break;
    case 37: pop(); break;
    case 38: s16(IORSLT, unit_there(pop())); break;
    case 39: p_error(14); break;
    case 40: a = g16(GDIRP); if (a == NILP) a = np; push((uint16_t)(sp - a) >> 1); break;
    default: p_error(11);
    }
}

static unsigned up_links(unsigned n) { unsigned m = mp; while (n--) m = g16(m); return m; }
static void jump(int yes) {
    int d = (int8_t)f8();
    if (!yes) return;
    ipc = d >= 0 ? ipc + d : selfrel(jtab + d);
}
#define ADDR(m, n) ((m) + 10 + 2 * (n))

static void p_step(void) {
    unsigned a, b, c, n, op; int16_t x, y, z; float f, g; Set s, t;
    p_at = ipc; p_failed = 0; p_count++;
    p_op = op = f8();
    if (op < 128) { push(op); return; }
    if (op >= 248) { push(g16(pop() + 2 * (op - 248))); return; }
    if (op >= 232) { push(g16(ADDR(base, op - 231))); return; }
    if (op >= 216) { push(g16(ADDR(mp, op - 215))); return; }
    switch (op) {
    case 128: x = popi(); push(x < 0 ? -x : x); break;
    case 129: pushr(fabsf(popr())); break;
    case 130: a = pop(); push(pop() + a); break;
    case 131: f = popr(); pushr((double)popr() + f); break;
    case 132: a = pop(); push(pop() & a); break;
    case 133: two_sets(&s, &t); if (p_failed) break; for (n = 0; n < s.n; n++) s.w[n] &= ~t.w[n]; push_words(&s); push(s.n); break;
    case 134: y = popi(); x = popi(); if (!y) p_error(6); else push(x / y); break;
    case 135: f = popr(); g = popr(); if (f == 0) p_error(12); else pushr((double)g / f); break;
    case 136: z = popi(); y = popi(); x = popi(); if (x < y || x > z) p_error(1); else push(x); break;
    case 137: f = popr(); x = popi(); pushr(x); pushr(f); break;
    case 138: x = popi(); pushr(x); break;
    case 139: osp = sp; pop_set(&s); sp = osp; a = pop(); if (a >= 4080) p_error(1); else push(a < 16 * s.n ? s.w[a >> 4] >> (a & 15) & 1 : 0); break;
    case 140: two_sets(&s, &t); if (p_failed) break; for (n = 0; n < s.n; n++) s.w[n] &= t.w[n]; push_words(&s); push(s.n); break;
    case 141: a = pop(); push(pop() | a); break;
    case 142: y = popi(); x = popi(); if (!y) p_error(6); else push(x % y); break;
    case 143: a = pop(); push(pop() * a); break;
    case 144: f = popr(); pushr((double)popr() * f); break;
    case 145: push(-popi()); break;
    case 146: pushr(-popr()); break;
    case 147: push(~pop()); break;
    case 148: a = pop(); b = pop();
        if (a >= 4080 || b >= 4080) { p_error(1); break; }
        memset(&s, 0, sizeof s);
        if (b <= a) { s.n = a / 16 + 1; if (s.n > SMAX && !take(2 * s.n)) break; if (s.n > SMAX) sp += 2 * s.n; for (n = b; n <= a; n++) s.w[n >> 4] |= 1 << (n & 15); }
        osp = sp; push_words(&s); push(s.n); break;
    case 149: a = pop(); push(pop() - a); break;
    case 150: f = popr(); pushr((double)popr() - f); break;
    case 151: a = pop(); if (a >= 4080) { p_error(1); break; }
        memset(&s, 0, sizeof s); s.n = a / 16 + 1; if (s.n > SMAX && !take(2 * s.n)) break;
        osp = s.n > SMAX ? sp + 2 * s.n : sp; s.w[a >> 4] = 1 << (a & 15); push_words(&s); push(s.n); break;
    case 152: a = pop(); push(a * a); break;
    case 153: f = popr(); pushr((double)f * f); break;
    case 154: a = pop(); s16(pop(), a); break;
    case 155: a = pop(); if (!a || a > g8(est[ed])) p_error(1); else push(a); break;
    case 156: two_sets(&s, &t); if (p_failed) break; if (t.n > s.n) s.n = t.n; for (n = 0; n < s.n; n++) s.w[n] |= t.w[n]; push_words(&s); push(s.n); break;
    case 158: standard(f8()); break;
    case 159: push(NILP); break;
    case 160: n = f8(); osp = sp; pop_set(&s);
        if (n > SMAX || s.n > SMAX) {
            unsigned was = sp;
            if (s.n <= SMAX && !take(2 * s.n)) break;
            if (n > s.n && !take(2 * n)) break;
            sp = was;
        }
        for (b = n; b < s.n; b++) s.w[b] = 0;
        s.n = n; push_words(&s); if (p_failed) break;
        if (n > SMAX && g8(ipc) != 189) { ipc++; p_error(11); }         /* a parameter: that would have to be in the window */
        break;
    case 161: jump(!(pop() & 1)); break;
    case 162: a = big(); push(pop() + 2 * a); break;
    case 163: a = big(); push(g16(pop() + 2 * a)); break;
    case 164: a = big(); b = pop(); push(pop() + 2 * a * b); break;
    case 165: a = big(); push(ADDR(base, a)); break;
    case 166: push(ipc); ipc += 1 + g8(ipc); break;
    case 168: n = big(); b = pop(); a = pop(); for (c = 0; c < n; c++) s16(a + 2 * c, g16(b + 2 * c)); break;
    case 169: a = big(); push(g16(ADDR(base, a))); break;
    case 170: n = f8(); b = pop(); a = pop();
        if (b < 256) { if (n < 1) p_error(13); else { s8(a, 1); s8(a + 1, b); } }
        else if (g8(b) > n) p_error(13);
        else { n = g8(b); for (c = 0; c <= n; c++) s8(a + c, g8(b + c)); }
        break;
    case 171: a = big(); s16(ADDR(base, a), pop()); break;
    case 172: ipc = (ipc + 1) & ~1; x = g16(ipc); y = g16(ipc + 2); ipc += 4; z = popi();
        if (z >= x && z <= y) ipc = selfrel(ipc + 2 + 2 * (uint16_t)(z - x)); break;
    case 173: give_back(f8()); break;
    case 193: n = f8(); base = g16(mp - 4); give_back(n); break;
    case 174: call(0, f8(), INTERMEDIATE, 0, 0); break;
    case 194: call(0, f8(), BASEPROC, 0, 0); break;
    case 206: call(0, f8(), LOCAL, 0, 0); break;
    case 207: call(0, f8(), GLOBAL, 0, 0); break;
    case 205: a = f8(); n = f8(); call(0, n, INTERMEDIATE, a != g8(seg), a); break;
    case 175: case 176: case 177: case 180: case 181: case 183: compare(op); break;
    case 178: b = f8(); a = big(); push(ADDR(up_links(b), a)); break;
    case 182: b = f8(); a = big(); push(g16(ADDR(up_links(b), a))); break;
    case 184: b = f8(); a = big(); s16(ADDR(up_links(b), a), pop()); break;
    case 179: n = f8(); ipc = (ipc + 1) & ~1;
        if (n > SMAX) { if (!take(2 * n)) break; long_sets = 1; while (n--) { s16(sp + 2 * n, g16(ipc)); ipc += 2; } push(sp); break; }
        while (n--) { ipc += 2; push(g16(ipc - 2)); if (p_failed) return; } break;
    case 185: jump(1); break;
    case 186: c = pop(); b = pop(); a = pop(); push(g16(a) >> c & ((1u << b) - 1)); break;
    case 187: n = pop(); c = pop(); b = pop(); a = pop(); b = ((1u << b) - 1) << c; s16(a, (g16(a) & ~b) | (n << c & b)); break;
    case 188: n = f8();
        if (n > SMAX) { if (!take(2 * n)) break; long_sets = 1; a = pop(); for (c = 0; c < n; c++) s16(sp + 2 * c, g16(a + 2 * c)); push(sp); break; }
        a = pop(); while (n--) push(g16(a + 2 * n)); break;
    case 189: n = f8();
        if (n > SMAX) { b = pop(); a = pop(); sp = b + 2 * n; for (c = 0; c < n; c++) s16(a + 2 * c, g16(b + 2 * c)); break; }
        a = est[ed - n]; for (c = 0; c < n; c++) s16(a + 2 * c, pop()); pop(); break;
    case 190: a = pop(); push(g8(pop() + a)); break;
    case 191: c = pop(); a = pop(); s8(pop() + a, c); break;
    case 192: n = f8(); b = f8(); a = pop(); push(pop() + 2 * (a / n)); push(b); push(a % n * b); break;
    case 195: y = popi(); x = popi(); push(x == y); break;
    case 196: y = popi(); x = popi(); push(x >= y); break;
    case 197: y = popi(); x = popi(); push(x > y); break;
    case 198: a = big(); push(ADDR(mp, a)); break;
    case 199: a = f8(); push(a | f8() << 8); break;
    case 200: y = popi(); x = popi(); push(x <= y); break;
    case 201: y = popi(); x = popi(); push(x < y); break;
    case 202: a = big(); push(g16(ADDR(mp, a))); break;
    case 203: y = popi(); x = popi(); push(x != y); break;
    case 204: a = big(); s16(ADDR(mp, a), pop()); break;
    case 208: n = f8(); push(ipc); ipc += n; break;
    case 211: a = pop(); jump(pop() != a); break;
    case 212: a = pop(); jump(pop() == a); break;
    case 213: s16(HLTLINE, a = big());
        for (n = g16(BUGSTATE) >= 3, b = 0; b < 4; b++) if (g16(BRKPTS + 2 * b) == a) n = 1;
        if (n) p_error(15); break;
    case 214: p_halted = 1; break;
    case 215: break;
    default: p_error(11);
    }
}

/* ---- starting. 0: it runs */
static int p_boot(void) {
    uint8_t d[2048], b[512]; long v = P_VOL0; int i, at = -1;
    unsigned len;
    memset(pm, 0, P_HEAP); p_halted = 0; ed = 0;
    con_dle = con_xy = 0;
    for (i = 0; i < 4; i++) if (p_sector(v + 2 + i, d + 512 * i, 0)) return 1;
    for (i = 1; i < 78 && at < 0; i++) if (!memcmp(d + 26 * i + 6, "\15SYSTEM.PASCAL", 14)) at = d[26 * i] | d[26 * i + 1] << 8;
    if (at < 0) return 2;
    if (p_sector(v + at, b, 0)) return 1;
    for (i = 0; i < 16; i++) {
        unsigned bl = b[4 * i] | b[4 * i + 1] << 8, e = P_SEGTBL + 6 * i;
        s16(e, 4); s16(e + 2, bl + at); s16(e + 4, b[4 * i + 2] | b[4 * i + 3] << 8);
    }
    np = P_HEAP; len = g16(P_SEGTBL + 4);
    if (unit_read(4, P_TOP - len, len, g16(P_SEGTBL + 2))) return 1;
    seg = P_TOP - 2; jtab = proc_of(seg, 1); ipc = selfrel(jtab - 2);
    s8(P_INTSEG, 1); s16(P_INTSEG + 2, seg);
    s16(SYSUNIT, 4); s16(MEMTOP, seg);
    mp = P_TOP - len - g16(jtab - 8) - 2 - 12;
    s16(mp + 12, P_SYSCOM); s16(mp, mp); s16(mp + 2, mp); s16(mp + 4, jtab); s16(mp + 6, seg);
    base = mp; sp = mp - 2;
    return 0;
}

/* sine and the rest, as this computer's own library has them */
static float libm_func(int n, float x) {
    double y = x;
    switch (n) { case 25: y = sin(y); break; case 26: y = cos(y); break; case 27: y = log10(y); break; case 28: y = atan(y); break;
                 case 29: y = log(y); break; case 30: y = exp(y); break; default: y = sqrt(y); }
    return (float)y;
}

#ifndef PMACHINE_PART
/* ---- by itself */
static FILE *card; static long card_len; static uint8_t *card_img; static long card_cap;
static int file_sector(long n, uint8_t *b, int write) {
    if ((n + 1) * 512 > card_cap) return 1;
    if (write) memcpy(card_img + n * 512, b, 512); else memcpy(b, card_img + n * 512, 512);
    return 0;
}
static void out(int c) { putchar(c); }
static int eof_seen;
static int nokeys(void) { return 0; }
static void typed(int unit, unsigned a, unsigned len, unsigned ctl) {
    while (len) {
        int c = getchar();
        if (c == EOF) { eof_seen = 1; p_halted = 1; return; }
        if (c == 10) c = 13;
        if (!(ctl & 4) && c == (int)g8(CR_EOF)) {
            if (unit == 1) while (len--) s8(a++, 0); else s8(a, c);
            return;
        }
        s8(a++, c); len--;
        if (unit == 1) con_out(c, 0);
    }
}
int main(int argc, char **argv) {
    static unsigned long uses[256];
    if (argc < 2 || !(card = fopen(argv[1], "rb"))) { fprintf(stderr, "pmachine CARD [CARD.OUT] < keys\n"); return 2; }
    card_cap = (P_VOL0 + 6L * P_VOLSIZE) * 512; card_img = calloc(card_cap, 1);
    card_len = fread(card_img, 1, card_cap, card); fclose(card);
    p_putc = out; p_conread = typed; p_sector = file_sector; p_keys = nokeys; p_func = libm_func;
    int r = p_boot();
    if (r) { fprintf(stderr, "it does not start: %d\n", r); return 1; }
    unsigned long long most = getenv("PMAX") ? strtoull(getenv("PMAX"), 0, 0) : 20000000000ull;
    FILE *tr = getenv("PTRACE") ? fopen(getenv("PTRACE"), "w") : 0;
    while (!p_halted && p_count < most) {
        p_nwrote = 0; p_step(); uses[p_op]++;
        if (tr) fprintf(tr, "%u.%u+%u op %u  ed %d top %04X %04X sp %04X np %04X\n", g8(seg), g8(jtab), p_at - selfrel(jtab - 2), p_op, ed, ed > 0 ? est[ed] : 0, ed > 1 ? est[ed - 1] : 0, sp, np);
    }
    fflush(stdout);
    fprintf(stderr, "\n%llu instructions\n", p_count);
    if (getenv("PCOUNT")) for (int i = 0; i < 256; i++) if (uses[i]) fprintf(stderr, "%d %lu\n", i, uses[i]);
    if (argc > 2) { FILE *f = fopen(argv[2], "wb"); card_len = card_cap; while (card_len > 512 && !card_img[card_len - 1]) card_len--; fwrite(card_img, 1, (card_len + 511) / 512 * 512, f); fclose(f); }
    return 0;
}
#endif
