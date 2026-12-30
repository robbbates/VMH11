/* A second PDP-8, in plain C, to hold the ROM of ROM bank 14 against. It has what the ROM has: the basic instructions as a
   PDP-8/E does them, the extended arithmetic of a PDP-8/I (mode A), eight fields of 4,096 words, the console (devices 03 and
   04), and an RK8E with two RK05 drives (device 74).

   Written from DEC's handbook. Where that leaves an answer open it does as SIMH's PDP-8, and tools/pdp8_simh.c holds the two
   together at every instruction. What was open, and what was chosen:

     - The turns that DEC did not define: 7014 (RAL and RAR) is AND with the instruction itself, and 7016 (RTL and RTR) puts the
       address in the page into AC, as a PDP-8/E does.
     - After SHL, ASR and LSR the step counter is 0, and after a DVI that overflowed too.
     - SWAB (7431) and SWBA (7447) change to the arithmetic of a PDP-8/E and back. There is only the PDP-8/I's here, where those
       words are MQL NMI and SCA DVI. SIMH always has both, so tools/pdp8_simh.c is built without its two. (FORTRAN's FRTS tries
       SWAB, sees that nothing came of it, and does without.)
     - An RK8E's transfer is done when the instruction that starts it is. A real one takes some 50 milliseconds.
     - "Write protect" (disk function 2) is taken, and does nothing.

   Names: DEC counts a word's bits from the left, and this from the right, as everybody does today. */
#include <stdint.h>
#include <string.h>

typedef struct {
    unsigned ac, l, pc, mq, sc, gtf;        /* gtf: "greater than", which only GTF, RTF and SGT know of in mode A */
    unsigned ifld, dfld, ib, sf;            /* the fields of the instructions and of the data; the next one of the instructions; and the
                                               two that an interrupt put away */
    unsigned ion, delay, inhibit;           /* interrupts on; not yet, for ION was just now; not before the next jump */
} state;
static state R;
static uint16_t rm[32768];                  /* its memory */

static struct { unsigned at; uint16_t was; } wrote[1024];   /* what the last instruction stored, and what was there */
static int nwrote;
static void ref_put(unsigned at, unsigned v) {
    if (nwrote < 1024) { wrote[nwrote].at = at; wrote[nwrote++].was = rm[at]; }
    rm[at] = v & 07777;
}

/* ---- The devices */
static struct {
    unsigned kf, kbuf, tf, ie;              /* a key is there; which; the printer is ready again; and may the two interrupt */
    int sent;                               /* a character was sent, and the printer is not ready again: see ref_tick */
    unsigned sta, cmd, da, ma;              /* the RK8E's four registers */
} D;
static int ref_dev;                         /* the device that the last instruction spoke to, or -1 */
static void (*ref_print)(int c);
static int (*ref_there)(int drive);                                         /* is there a disk on it? */
static int (*ref_sector)(int write, int drive, int sector, uint16_t *w);    /* 256 words from the disk or to it. 0: it failed */
static long ref_reads, ref_writes;

static void ref_reset_devices(void) { memset(&D, 0, sizeof D); D.ie = 1; }
static int ref_irq(void) { return (D.ie && (D.kf || D.tf)) || ((D.cmd & 0400) && (D.sta & 04177)); }

static void rk_go(void) {                   /* a transfer, done at once */
    unsigned f = D.cmd >> 9 & 7, d = D.cmd >> 1 & 3, sec = (D.cmd & 1) << 12 | D.da, n = D.cmd & 0100 ? 128 : 256, fld = (D.cmd >> 3 & 7) << 12;
    uint16_t w[256] = { 0 };
    if (!ref_there || !ref_there(d)) { D.sta |= 04000 | 0200 | 2; return; }     /* done; not ready; drive status error */
    if (sec >> 5 >= 203) { D.sta |= 04000 | 2; return; }                        /* no such cylinder */
    if (f < 2) {
        if (!ref_sector(0, d, sec, w)) { D.sta |= 04000 | 0200 | 2; return; }
        for (unsigned i = 0; i < n; i++) ref_put(fld | ((D.ma + i) & 07777), w[i]);
        D.ma = (D.ma + n) & 07777; ref_reads++;
    } else if (f == 4 || f == 5) {
        for (unsigned i = 0; i < n; i++) w[i] = rm[fld | ((D.ma + i) & 07777)];
        if (!ref_sector(1, d, sec, w)) { D.sta |= 04000 | 0200 | 2; return; }
        D.ma = (D.ma + n) & 07777; ref_writes++;
    }
    D.sta |= 04000;
}

static int ref_skipped;                     /* the last instruction skipped the next */
static void skip(int yes) { if (yes) { R.pc = (R.pc + 1) & 07777; ref_skipped = 1; } }

static void ref_iot(unsigned ir) {
    unsigned dev = ir >> 3 & 077, p = ir & 7, f = dev & 7;
    ref_dev = dev;
    if (dev == 0) switch (p) {
        case 0: skip(R.ion); R.ion = 0; return;                                 /* SKON */
        case 1: R.ion = 1; R.delay = 1; return;                                 /* ION */
        case 2: R.ion = 0; return;                                              /* IOF */
        case 3: skip(ref_irq()); return;                                        /* SRQ */
        case 4: R.ac = R.l << 11 | R.gtf << 10 | ref_irq() << 9 | R.ion << 7 | R.sf; return;    /* GTF */
        case 5: R.gtf = R.ac >> 10 & 1; R.ib = R.ac >> 3 & 7; R.dfld = R.ac & 7; R.l = R.ac >> 11; R.ion = 1; R.inhibit = 1; return;     /* RTF */
        case 6: skip(R.gtf); return;                                            /* SGT */
        case 7: R.ac = R.l = R.gtf = R.ion = 0; ref_reset_devices(); return;    /* CAF */
    }
    if (dev >= 020 && dev < 030) {
        if (p & 4) {
            if (p == 4) switch (f) {
                case 1: R.ac |= R.dfld << 3; break;                             /* RDF */
                case 2: R.ac |= R.ifld << 3; break;                             /* RIF */
                case 3: R.ac |= R.sf; break;                                    /* RIB */
                case 4: R.ib = R.sf >> 3 & 7; R.dfld = R.sf & 7; R.inhibit = 1; break;      /* RMF */
            }
            return;
        }
        if (p & 1) R.dfld = f;                                                  /* CDF */
        if (p & 2) { R.ib = f; R.inhibit = 1; }                                 /* CIF */
        return;
    }
    if (dev == 3) switch (p) {
        case 0: D.kf = 0; return;                                               /* KCF */
        case 1: skip(D.kf); return;                                             /* KSF */
        case 2: D.kf = 0; R.ac = 0; return;                                     /* KCC */
        case 4: R.ac |= D.kbuf; return;                                         /* KRS */
        case 5: D.ie = R.ac & 1; return;                                        /* KIE */
        case 6: D.kf = 0; R.ac = D.kbuf; return;                                /* KRB */
    }
    if (dev == 4) switch (p) {
        case 0: D.tf = 1; return;                                               /* TFL */
        case 1: skip(D.tf); return;                                             /* TSF */
        case 2: D.tf = 0; return;                                               /* TCF */
        case 5: skip(D.ie && (D.kf || D.tf)); return;                           /* SPI */
        case 6: D.tf = 0;                                                       /* TLS is TCF and TPC */ /* fall through */
        case 4: if (ref_print) ref_print(R.ac & 0177); D.sent = 1; return;     /* TPC */
    }
    if (dev == 074) switch (p) {
        case 1: skip(D.sta & 04177); return;                                    /* DSKP: done, or something is wrong */
        case 2:                                                                 /* DCLR. Which, is in AC */
            D.sta = 0;
            if ((R.ac & 3) == 1) D.cmd = D.ma = D.da = 0;
            if ((R.ac & 3) == 2) D.sta = 04000 | (ref_there && ref_there(D.cmd >> 1 & 3) ? 0 : 0202);
            R.ac = 0; return;
        case 3: D.da = R.ac; R.ac = 0; rk_go(); return;                         /* DLAG: the sector, and go */
        case 4: D.ma = R.ac; R.ac = 0; return;                                  /* DLCA */
        case 5:                                                                 /* DRST */
            D.sta &= ~02200;
            if (!ref_there || !ref_there(D.cmd >> 1 & 3)) D.sta |= 0200;
            R.ac = D.sta; return;
        case 6: D.cmd = R.ac; R.ac = 0; D.sta = 0; return;                      /* DLDC */
        case 7: R.ac = 0; return;                                               /* DMAN: for whoever repairs it */
    }
    /* any other device is not there: nothing happens, and no skip */
}

/* AC and MQ as one number of 24 bits, with L above them */
static uint32_t lacmq(void) { return R.l << 24 | R.ac << 12 | R.mq; }
static void set_lacmq(uint32_t v) { R.l = v >> 24 & 1; R.ac = v >> 12 & 07777; R.mq = v & 07777; }
static unsigned next_word(void) { unsigned w = rm[R.ifld << 12 | R.pc]; skip(1); return w; }

static void ref_group3(unsigned ir) {
    unsigned t = R.mq, k;
    uint32_t v;
    if (ir & 0200) R.ac = 0;                                                    /* CLA */
    if (ir & 020) { R.mq = R.ac; R.ac = 0; }                                    /* MQL */
    if (ir & 0100) R.ac |= t;                                                   /* MQA: with MQL the two change places */
    R.gtf = 0;
    if (ir & 040) R.ac |= R.sc;                                                 /* SCA */
    switch (ir >> 1 & 7) {
    case 1: R.sc = ~next_word() & 037; return;                                  /* SCL */
    case 2: v = R.mq * next_word() + R.ac; set_lacmq(v); R.sc = 014; return;    /* MUY */
    case 3:                                                                     /* DVI */
        k = next_word();
        if (R.ac >= k) { R.l = 1; R.mq = (R.mq << 1 | 1) & 07777; R.sc = 0; return; }
        v = R.ac << 12 | R.mq;
        R.l = 0; R.mq = v / k; R.ac = v % k; R.sc = 015;
        return;
    case 4:                                                                     /* NMI: up, until the two top bits of AC differ */
        v = lacmq();
        for (R.sc = 0; (v & 017777777) && (v >> 23 & 1) == (v >> 22 & 1); R.sc++) v <<= 1;
        set_lacmq(v); return;
    case 5: k = (next_word() & 037) + 1; set_lacmq(k > 25 ? 0 : lacmq() << k); R.sc = 0; return;        /* SHL */
    case 6:                                                                     /* ASR: AC's sign comes in at the top, and into L */
        k = (next_word() & 037) + 1;
        R.l = R.ac >> 11;
        set_lacmq((uint32_t)((int32_t)(R.l ? lacmq() | 0xFF000000 : lacmq()) >> (k > 25 ? 25 : k)));
        R.sc = 0; return;
    case 7: k = (next_word() & 037) + 1; R.l = 0; set_lacmq(k > 24 ? 0 : lacmq() >> k); R.sc = 0; return;       /* LSR */
    }
}

static void ref_group1(unsigned ir, unsigned at) {
    unsigned t;
    if (ir & 0200) R.ac = 0;                                                    /* CLA */
    if (ir & 0100) R.l = 0;                                                     /* CLL */
    if (ir & 040) R.ac ^= 07777;                                                /* CMA */
    if (ir & 020) R.l ^= 1;                                                     /* CML */
    t = R.l << 12 | R.ac;
    if (ir & 1) t = (t + 1) & 017777;                                           /* IAC */
    switch (ir >> 1 & 7) {
    case 1: t = (t & 010000) | (t >> 6 & 077) | (t & 077) << 6; break;          /* BSW */
    case 2: t = (t << 1 | t >> 12) & 017777; break;                             /* RAL */
    case 3: t = (t << 2 | t >> 11) & 017777; break;                             /* RTL */
    case 4: t = (t >> 1 | t << 12) & 017777; break;                             /* RAR */
    case 5: t = (t >> 2 | t << 11) & 017777; break;                             /* RTR */
    case 6: t &= ir | 010000; break;
    case 7: t = (t & 010000) | (at & 07600) | (ir & 0177); break;
    }
    R.l = t >> 12; R.ac = t & 07777;
}

enum { REF_HALT = -1 };
/* The instruction at PC. REF_HALT: it was HLT */
static int ref_exec(void) {
    unsigned here = R.pc, ir = rm[R.ifld << 12 | here], op = ir >> 9, a, t;
    ref_dev = -1; nwrote = 0; ref_skipped = 0;
    R.pc = (R.pc + 1) & 07777;
    if (op < 6) {
        a = (ir & 0177) | (ir & 0200 ? here & 07600 : 0);
        t = R.ifld << 12 | a;
        if (ir & 0400) {
            if ((a & 07770) == 010) ref_put(t, rm[t] + 1);
            a = rm[t];
            t = R.dfld << 12 | a;
        }
        switch (op) {
        case 0: R.ac &= rm[t]; break;
        case 1: a = (R.l << 12 | R.ac) + rm[t]; R.ac = a & 07777; R.l = a >> 12 & 1; break;
        case 2: ref_put(t, rm[t] + 1); skip(rm[t] == 0); break;
        case 3: ref_put(t, R.ac); R.ac = 0; break;
        case 4: R.ifld = R.ib; R.inhibit = 0; ref_put(R.ifld << 12 | a, R.pc); R.pc = (a + 1) & 07777; break;
        case 5: R.ifld = R.ib; R.inhibit = 0; R.pc = a; break;
        }
    } else if (op == 6) ref_iot(ir);
    else if (!(ir & 0400)) ref_group1(ir, here);
    else if (ir & 1) ref_group3(ir);
    else {                                                                      /* group 2 */
        t = ((ir & 0100) && (R.ac & 04000)) || ((ir & 040) && R.ac == 0) || ((ir & 020) && R.l);    /* SMA, SZA, SNL */
        skip(ir & 010 ? !t : t);                                                /* the other way round: SPA, SNA, SZL, and SKP */
        if (ir & 0200) R.ac = 0;                                                /* CLA */
        if (ir & 2) return REF_HALT;                                            /* HLT. (OSR, 4: the switches are all down) */
    }
    return 0;
}

/* An interrupt: PC goes to word 0 of field 0, and the program there goes on at 1 */
static void ref_int(void) {
    R.sf = R.ifld << 3 | R.dfld;
    R.ifld = R.ib = R.dfld = R.ion = 0;
    ref_put(0, R.pc);
    R.pc = 1;
}

/* This PDP-8 by itself. The printer is ready again as soon as the program looks: that is, before an instruction that asks, and before a
   jump if interrupts are on. The ROM does it so too, and then a program that counts how long it waited counts the same on both.
   An interrupt comes as soon as it may. (The ROM looks for interrupts only at a jump. So there the bench says when one comes) */
static void ref_tick(void) {
    unsigned ir = rm[R.ifld << 12 | R.pc];
    if (D.sent && (ir == 06041 || ir == 06045 || ir == 06003 || ir == 06004 || (R.ion && (ir >> 9 == 4 || ir >> 9 == 5)))) { D.tf = 1; D.sent = 0; }
}
static int ref_step(void) {
    int n;
    ref_tick();
    n = ref_exec();
    if (R.ion && !R.delay && !R.inhibit && ref_irq()) { int d = ref_dev; ref_int(); ref_dev = d; }
    R.delay = 0;
    return n;
}
