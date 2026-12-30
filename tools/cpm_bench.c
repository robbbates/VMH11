/* The test bench for CP/M in ROM bank 8 (cpm.asm). tools/test_cpm.py drives it.

   Compiled with -DZ80 it is the bench for CP/M on a Z80, in ROM bank 9 (z80.asm), and tools/test_z80.py drives it.
   The reference is then tools/z80_ref.h. What is said below of the 8080 goes for the Z80 too.

   It holds three things:

   1. The machine: tools/model.c, with its steps, its UART and its strict SD card.
   2. A reference 8080 in plain C, with the clock periods that Intel gives for each instruction.
      It knows nothing of the ROM.
   3. A runner that types a session at CP/M and keeps count.

       python3 tools/steps.py model         (writes build/steps.h, for tools/model.c)
       cc -O2 -o cpm_bench tools/cpm_bench.c

       cpm_bench rom ROM.bin CFG [STATS.json] < keys     the ROM in the machine, checked against the reference
       cpm_bench ref CFG [STATS.json] < keys             the reference alone, with the BIOS's calls done in C

       cpm_bench fuzz ROM.bin CFG SEED COUNT             (Z80 only) COUNT instructions, each made up with
                                                         numbers made up for it, on the ROM and on the reference

   They take the card from MODEL_CARD and write it back to MODEL_CARD_OUT, as tools/model.c does.
   The first two print what CP/M sent to the terminal.

   With MODEL_WATCH the model also watches what tools/asm.py worked out by itself: see tools/model.c.

   How the ROM is checked. Each time the ROM is about to go to an instruction's handler (the
   second half of a DISP that jumps, which the ROM uses for nothing else), the 8080's registers,
   flags, PC and SP are read out of the ROM's cells and held against the reference, which then
   does that one instruction itself, in its own 64K. The bytes it stored are looked for in the
   machine's RAM at the next instruction, and all of the 8080's memory is compared every
   million instructions. A BIOS call is done by the ROM alone, and the reference takes over
   the machine's state after it. So every instruction of a whole session is checked, CP/M's
   own code as much as the program's.

   Keys. A key is given only when CP/M waits for one, so that nothing is typed ahead: DIR and
   TYPE stop at a key. Some bytes among the keys are not keys:
     $FF       power off and on again: RAM full of junk, and a card that has to be started again
     $FE       the reset button
     $FD n     n tenths of a second pass, with the machine waiting
     $FC       from here to the next $FC, a key is also given when a program only asks whether
               there is one, once it is plainly waiting (see key_for_asking). B8Script reads its
               keys that way, and never waits.
     $FB       the card is taken out and another put in: the image in MODEL_CARD2
     $FA       from here to the next $FA, the keys are pasted: they come down the serial line
               at its full speed, 640 steps each, whether anything waits for them or not. The
               UART has its 16 places and its flow control, and CPM_MINDS is how many more the
               terminal sends after it is told to stop (-1: it never stops). What was lost is
               counted, and is in the statistics as "lost"
     $F9       from now on the card says of every sector that it did not take it. $F8: it takes them again

   CFG is a text file of name=value lines, which tools/test_cpm.py writes from the ROM's names. */
#define main model_main
#include "model.c"
#undef main

/* ---------------------------------------------------------------- what CFG says */
static struct { const char *name; long v; } cfg[200];
static int ncfg;
static long C(const char *name) {
    for (int i = 0; i < ncfg; i++) if (!strcmp(cfg[i].name, name)) return cfg[i].v;
    fprintf(stderr, "the configuration has no %s\n", name); exit(2);
}
/* The same for the names that are wanted all the time: each is looked up once for each place in this file that has it */
#define NUMBER(name) ({ static long n_ = -1; if (n_ < 0) n_ = C(name); n_; })
static long Copt(const char *name, long dflt) {
    for (int i = 0; i < ncfg; i++) if (!strcmp(cfg[i].name, name)) return cfg[i].v;
    return dflt;
}
static void read_cfg(const char *path) {
    FILE *f = fopen(path, "r");
    char line[200];
    if (!f) { fprintf(stderr, "cannot read %s\n", path); exit(2); }
    while (fgets(line, sizeof line, f)) {
        char *eq = strchr(line, '=');
        if (!eq || ncfg == 200) continue;
        *eq = 0;
        cfg[ncfg].name = strdup(line);
        cfg[ncfg++].v = strtol(eq + 1, 0, 0);
    }
    fclose(f);
}

/* ---------------------------------------------------------------- the reference 8080 */
#ifdef Z80
#include "z80_ref.h"
#define OPS 1024                        /* the statistics: 256 codes each for no prefix, $CB, $ED, and $DD or $FD */
#else
#define OPS 256
static uint8_t rmem[65536];
static struct { uint8_t a, b, c, d, e, h, l, f; uint16_t pc, sp; } R;
static struct { uint16_t at; uint8_t v; } wrote[4];
static int nwrote;
#define FS 0x80
#define FZ 0x40
#define FA 0x10
#define FP 0x04
#define FC 0x01

static const uint8_t cycles[256] = {
    4, 10, 7,  5,  5,  5,  7,  4,  4, 10, 7,  5,  5,  5,  7, 4,
    4, 10, 7,  5,  5,  5,  7,  4,  4, 10, 7,  5,  5,  5,  7, 4,
    4, 10, 16, 5,  5,  5,  7,  4,  4, 10, 16, 5,  5,  5,  7, 4,
    4, 10, 13, 5,  10, 10, 10, 4,  4, 10, 13, 5,  5,  5,  7, 4,
    5, 5,  5,  5,  5,  5,  7,  5,  5, 5,  5,  5,  5,  5,  7, 5,
    5, 5,  5,  5,  5,  5,  7,  5,  5, 5,  5,  5,  5,  5,  7, 5,
    5, 5,  5,  5,  5,  5,  7,  5,  5, 5,  5,  5,  5,  5,  7, 5,
    7, 7,  7,  7,  7,  7,  7,  7,  5, 5,  5,  5,  5,  5,  7, 5,
    4, 4,  4,  4,  4,  4,  7,  4,  4, 4,  4,  4,  4,  4,  7, 4,
    4, 4,  4,  4,  4,  4,  7,  4,  4, 4,  4,  4,  4,  4,  7, 4,
    4, 4,  4,  4,  4,  4,  7,  4,  4, 4,  4,  4,  4,  4,  7, 4,
    4, 4,  4,  4,  4,  4,  7,  4,  4, 4,  4,  4,  4,  4,  7, 4,
    5, 10, 10, 10, 11, 11, 7,  11, 5, 10, 10, 10, 11, 17, 7, 11,
    5, 10, 10, 10, 11, 11, 7,  11, 5, 10, 10, 10, 11, 17, 7, 11,
    5, 10, 10, 18, 11, 11, 7,  11, 5, 5,  10, 4,  11, 17, 7, 11,
    5, 10, 10, 4,  11, 11, 7,  11, 5, 5,  10, 4,  11, 17, 7, 11 };

static int parity(unsigned v) { v ^= v >> 4; v ^= v >> 2; v ^= v >> 1; return !(v & 1); }
static uint8_t rd(uint16_t at) { return rmem[at]; }
static void wr(uint16_t at, uint8_t v) {
    rmem[at] = v;
    if (nwrote < 4) { wrote[nwrote].at = at; wrote[nwrote++].v = v; }
}
static uint8_t zsp(uint8_t v) { return (v & FS) | (v ? 0 : FZ) | (parity(v) ? FP : 0) | 2; }
static uint8_t *reg(int n) {
    static uint8_t *const r[8] = { &R.b, &R.c, &R.d, &R.e, &R.h, &R.l, 0, &R.a };
    return r[n];
}
static uint16_t HL(void) { return R.h << 8 | R.l; }
static uint8_t get(int n) { return n == 6 ? rd(HL()) : *reg(n); }
static void set(int n, uint8_t v) { if (n == 6) wr(HL(), v); else *reg(n) = v; }
static uint16_t getrp(int n) {
    switch (n) { case 0: return R.b << 8 | R.c; case 1: return R.d << 8 | R.e; case 2: return HL(); default: return R.sp; }
}
static void setrp(int n, uint16_t v) {
    switch (n) {
    case 0: R.b = v >> 8; R.c = v; break;
    case 1: R.d = v >> 8; R.e = v; break;
    case 2: R.h = v >> 8; R.l = v; break;
    default: R.sp = v;
    }
}
static void push(uint16_t v) { R.sp -= 2; wr(R.sp + 1, v >> 8); wr(R.sp, v); }
static uint16_t pop(void) { uint16_t v = rd(R.sp) | rd(R.sp + 1) << 8; R.sp += 2; return v; }
static uint8_t add(uint8_t x, uint8_t y, int cin) {            /* a subtract is an add of the other's complement */
    unsigned t = x + y + cin;
    R.f = zsp(t) | ((x ^ y ^ t) & FA) | (t >> 8 & 1);
    return t;
}
static uint8_t sub(uint8_t x, uint8_t y, int bin) {
    uint8_t t = add(x, ~y, !bin);
    R.f ^= FC;
    return t;
}
static void alu(int k, uint8_t v) {
    switch (k) {
    case 0: R.a = add(R.a, v, 0); break;
    case 1: R.a = add(R.a, v, R.f & FC); break;
    case 2: R.a = sub(R.a, v, 0); break;
    case 3: R.a = sub(R.a, v, R.f & FC); break;
    case 4: { uint8_t t = R.a & v; R.f = zsp(t) | (((R.a | v) & 8) ? FA : 0); R.a = t; break; }
    case 5: R.a ^= v; R.f = zsp(R.a); break;
    case 6: R.a |= v; R.f = zsp(R.a); break;
    default: sub(R.a, v, 0);
    }
}
static int cond(int n) {
    switch (n) {
    case 0: return !(R.f & FZ); case 1: return R.f & FZ;
    case 2: return !(R.f & FC); case 3: return R.f & FC;
    case 4: return !(R.f & FP); case 5: return R.f & FP;
    case 6: return !(R.f & FS); default: return R.f & FS;
    }
}

/* One instruction. Returns its clock periods. */
static int ref_step(void) {
    uint8_t op = rd(R.pc++);
    int cyc = cycles[op], x = op >> 3 & 7, y = op & 7;
    uint16_t w, t;
    nwrote = 0;
#define IMM8 rd(R.pc++)
#define IMM16 (R.pc += 2, rd(R.pc - 2) | rd(R.pc - 1) << 8)
    if (op >= 0x40 && op < 0x80) {
        if (op == 0x76) { R.pc--; return cyc; }                /* HLT: it stays here */
        set(x, get(y));
    } else if (op >= 0x80 && op < 0xC0) {
        alu(x, get(y));
    } else switch (op) {
    case 0x01: case 0x11: case 0x21: case 0x31: w = IMM16; setrp(op >> 4, w); break;
    case 0x02: case 0x12: wr(getrp(op >> 4), R.a); break;
    case 0x0A: case 0x1A: R.a = rd(getrp(op >> 4)); break;
    case 0x03: case 0x13: case 0x23: case 0x33: setrp(op >> 4, getrp(op >> 4) + 1); break;
    case 0x0B: case 0x1B: case 0x2B: case 0x3B: setrp(op >> 4 & 3, getrp(op >> 4 & 3) - 1); break;
    case 0x09: case 0x19: case 0x29: case 0x39: {
        unsigned s = HL() + getrp(op >> 4 & 3);
        setrp(2, s); R.f = (R.f & ~FC) | (s >> 16 & 1); break; }
    case 0x04: case 0x0C: case 0x14: case 0x1C: case 0x24: case 0x2C: case 0x34: case 0x3C: {
        uint8_t v = get(x) + 1;
        R.f = (R.f & FC) | zsp(v) | ((v & 15) == 0 ? FA : 0); set(x, v); break; }
    case 0x05: case 0x0D: case 0x15: case 0x1D: case 0x25: case 0x2D: case 0x35: case 0x3D: {
        uint8_t v = get(x) - 1;
        R.f = (R.f & FC) | zsp(v) | ((v & 15) != 15 ? FA : 0); set(x, v); break; }
    case 0x06: case 0x0E: case 0x16: case 0x1E: case 0x26: case 0x2E: case 0x36: case 0x3E: set(x, IMM8); break;
    case 0x07: R.a = R.a << 1 | R.a >> 7; R.f = (R.f & ~FC) | (R.a & 1); break;
    case 0x0F: R.f = (R.f & ~FC) | (R.a & 1); R.a = R.a >> 1 | R.a << 7; break;
    case 0x17: t = R.a >> 7; R.a = R.a << 1 | (R.f & FC); R.f = (R.f & ~FC) | t; break;
    case 0x1F: t = R.a & 1; R.a = R.a >> 1 | (R.f & FC) << 7; R.f = (R.f & ~FC) | t; break;
    case 0x22: w = IMM16; wr(w, R.l); wr(w + 1, R.h); break;
    case 0x2A: w = IMM16; R.l = rd(w); R.h = rd(w + 1); break;
    case 0x32: w = IMM16; wr(w, R.a); break;
    case 0x3A: w = IMM16; R.a = rd(w); break;
    case 0x27: {
        int cy = R.f & FC, fix = 0, lo = R.a & 15, hi = R.a >> 4;
        if ((R.f & FA) || lo > 9) fix = 6;
        if (cy || hi > 9 || (hi >= 9 && lo > 9)) { fix += 0x60; cy = 1; }
        R.a = add(R.a, fix, 0);
        R.f = (R.f & ~FC) | cy; break; }
    case 0x2F: R.a = ~R.a; break;
    case 0x37: R.f |= FC; break;
    case 0x3F: R.f ^= FC; break;
    case 0xC3: case 0xCB: R.pc = IMM16; break;                 /* (the codes an 8080 has no name for do what it does) */
    case 0xC2: case 0xCA: case 0xD2: case 0xDA: case 0xE2: case 0xEA: case 0xF2: case 0xFA:
        w = IMM16; if (cond(x)) R.pc = w; break;
    case 0xCD: case 0xDD: case 0xED: case 0xFD: w = IMM16; push(R.pc); R.pc = w; break;
    case 0xC4: case 0xCC: case 0xD4: case 0xDC: case 0xE4: case 0xEC: case 0xF4: case 0xFC:
        w = IMM16; if (cond(x)) { push(R.pc); R.pc = w; cyc += 6; } break;
    case 0xC9: case 0xD9: R.pc = pop(); break;
    case 0xC0: case 0xC8: case 0xD0: case 0xD8: case 0xE0: case 0xE8: case 0xF0: case 0xF8:
        if (cond(x)) { R.pc = pop(); cyc += 6; } break;
    case 0xC7: case 0xCF: case 0xD7: case 0xDF: case 0xE7: case 0xEF: case 0xF7: case 0xFF:
        push(R.pc); R.pc = op & 0x38; break;
    case 0xC5: case 0xD5: case 0xE5: push(getrp(op >> 4 & 3)); break;
    case 0xF5: push(R.a << 8 | R.f); break;
    case 0xC1: case 0xD1: case 0xE1: setrp(op >> 4 & 3, pop()); break;
    case 0xF1: w = pop(); R.a = w >> 8; R.f = (w & 0xD5) | 2; break;
    case 0xC6: case 0xCE: case 0xD6: case 0xDE: case 0xE6: case 0xEE: case 0xF6: case 0xFE: alu(x, IMM8); break;
    case 0xE9: R.pc = HL(); break;
    case 0xF9: R.sp = HL(); break;
    case 0xEB: t = R.d; R.d = R.h; R.h = t; t = R.e; R.e = R.l; R.l = t; break;
    case 0xE3: w = rd(R.sp) | rd(R.sp + 1) << 8; wr(R.sp, R.l); wr(R.sp + 1, R.h); setrp(2, w); break;
    case 0xDB: (void)IMM8; R.a = 0xFF; break;               /* no ports: an input reads $FF */
    case 0xD3: (void)IMM8; break;
    default: break;                                         /* NOP, DI, EI, and the codes that an 8080 takes for NOP */
    }
    (void)y;
    return cyc;
}
#endif

/* ---------------------------------------------------------------- the keys, and what is kept count of */
static uint8_t *keys;
static long nkeys, key_at;
static int pasting;                     /* between two $FA: the keys come at the line's own pace */
static int asking;                      /* between two $FC: a key is given to a program that asks if there is one */
static void marks(void) { while (key_at < nkeys && keys[key_at] == 0xFC) { asking = !asking; key_at++; } }
static FILE *stats;
static unsigned long long instr, clocks, wait_steps;
/* Is a program that only asks really waiting for a key? B8Script asks in two ways. While it waits it asks
   again and again, 70 to 200 instructions apart. While it runs a program it asks now and then, 1,400
   instructions apart or more, to see whether Ctrl-C was pressed: it holds one key that it finds that way,
   and a second is lost, on the real machine as here. So: the third time running that it asks, with no
   other call to the BIOS between and no more than 400 instructions since the time before. (Other programs
   wait another way: CPM_GAP is the number for them) */
static int asked, starved;              /* starved: it waits that way, and there are no keys left: the session is over */
static unsigned long long asked_at, gap = 400;
static int key_for_asking(unsigned op) {    /* called for every call to the BIOS */
    if (op != 0x08 && op != 0x09) { asked = 0; return 0; }
    if (instr - asked_at > gap) asked = 0;
    asked_at = instr;
    if (++asked < 3) return 0;
    if (key_at >= nkeys) starved = 1;
    return asking && key_at < nkeys && keys[key_at] < 0xF8;
}
static unsigned long long opn[OPS], opsteps[OPS], opclocks[OPS];
static unsigned long long where_n[5], where_steps[5], where_clocks[5];  /* program, CCP, BDOS, BIOS in 8080 code, BIOS in ROM */
static unsigned long long class_steps[16];
static unsigned long long *hit;         /* how many times each ROM address was fetched, if asked for */
static uint8_t classmap[16384];
static int first_event = 1;

static void event(const char *what, int key) {
    if (!stats) return;
    fprintf(stats, "%s{\"what\":\"%s\",\"key\":%d,\"steps\":%llu,\"out\":%zu,\"instr\":%llu,\"clocks\":%llu,\"reads\":%ld,\"writes\":%ld}",
            first_event ? "" : ",\n  ", what, key, steps - wait_steps, out_len, instr, clocks, card.reads, card.writes);
    first_event = 0;
}

static int region(unsigned at8080) {
    if (at8080 >= (unsigned)NUMBER("BIOS")) return 3;
    if (at8080 >= (unsigned)NUMBER("BDOS")) return 2;
    if (at8080 >= (unsigned)NUMBER("CCP")) return 1;
    return 0;
}

static void write_stats(const char *ended) {
    static const char *names[5] = { "program", "ccp", "bdos", "bios8080", "biosrom" };
    if (!stats) return;
    event(ended, -1);
    fprintf(stats, "],\n \"ended\":\"%s\",\"steps\":%llu,\"instr\":%llu,\"clocks\":%llu,\"lost\":%ld,\n \"where\":{", ended, steps - wait_steps, instr, clocks, lost);
    for (int i = 0; i < 5; i++)
        fprintf(stats, "%s\"%s\":[%llu,%llu,%llu]", i ? "," : "", names[i], where_n[i], where_steps[i], where_clocks[i]);
    fprintf(stats, "},\n \"class\":[");
    for (int i = 0; i < 16; i++) fprintf(stats, "%s%llu", i ? "," : "", class_steps[i]);
    fprintf(stats, "],\n \"ops\":[");
    for (int i = 0; i < OPS; i++) fprintf(stats, "%s[%llu,%llu,%llu]", i ? "," : "", opn[i], opsteps[i], opclocks[i]);
    fprintf(stats, "]");
    if (hit) {
        fprintf(stats, ",\n \"hit\":[");
        for (int i = 0; i < 16384; i++) fprintf(stats, "%s%llu", i ? "," : "", hit[i]);
        fprintf(stats, "]");
    }
    fprintf(stats, "}\n");
    fclose(stats);
}

/* The BIOS's calls: codes that the 8080 leaves out. cpm.asm and bios.asm have the same numbers. */
static int is_trap(unsigned op) { return op == 0x08 || op == 0x10 || op == 0x18 || op == 0x20 || op == 0x28 || op == 0x30; }
/* Which call is at pc? 0 if it is none. The Z80's ROM has them at $ED $80 to $ED $89: here they go by the 8080's codes, and
   $11 is a key with all of its eight bits, $19 a character out and INC HL, and $09 and $1A are $08 and $18 with no RET. And which instruction is it, for the statistics? */
static unsigned trap_at(const uint8_t *m, uint16_t at) {
#ifdef Z80
    static const uint8_t is[10] = { 0x08, 0x10, 0x18, 0x20, 0x28, 0x30, 0x11, 0x19, 0x09, 0x1A };
    unsigned second = m[(uint16_t)(at + 1)];
    return m[at] == 0xED && second >= 0x80 && second < 0x8A ? is[second - 0x80] : 0;
#else
    return is_trap(m[at]) ? m[at] : 0;
#endif
}
static unsigned op_index(const uint8_t *m, uint16_t at) {
#ifdef Z80
    unsigned op = m[at], group = op == 0xCB ? 1 : op == 0xED ? 2 : op == 0xDD || op == 0xFD ? 3 : 0;
    return group ? group << 8 | m[(uint16_t)(at + 1)] : op;
#else
    return m[at];
#endif
}

/* ---------------------------------------------------------------- the ROM, checked */
#define cell(name) ((unsigned)ram[0xFE00 | NUMBER(name)])      /* the cells are in page $FE */

#ifdef Z80
static uint8_t flags_of(unsigned zr, unsigned note, unsigned hx, unsigned cf) {
    /* The flags, from the ROM's notes: z80.asm says at MK what they mean */
    unsigned mk = note & ~0x20, f;
    if (!mk) f = (hx & 0xBE) | (zr ? 0 : FZ);
    else {
        int two = (mk & 0xC0) == 0x40, sum = mk & 0xC0, sub = mk & 2;
        unsigned ans = two ? cell("M3") : zr, num = mk & 0x80 && mk & 8 ? 1 : hx, cin = !two && mk & 0x40 ? 1 : 0;
        unsigned was = two ? cell("M1") : (sub ? ans + num + cin : ans - num - cin) & 255;
        unsigned over = sub ? (was ^ num) & (was ^ ans) : (was ^ ans) & (num ^ ans);
        f = sz(zr) | (sub ? FN : 0);
        f |= sum ? (was ^ num ^ ans) & FH : mk & FH;
        f |= (mk & 0x90) == 0x90 || (!sum && mk & 8) ? mk & FP : sum ? over & 0x80 ? FP : 0 : parity(zr) ? FP : 0;
    }
    if (note & 0x20) {
        unsigned n1 = cell("N1"), n3 = cell("N3");
        f = (f & ~(FH | FN)) | (n1 == 0xFF && n3 == 0xEF ? FH | FN : (n1 ^ n3) & FH);
    }
    return f | (cf ? FC : 0);
}

static void model_state(typeof(R) *m) {
    m->pc = cell("PCL") | cell("PCH") << 8;
    m->sp = cell("SPL") | cell("SPH") << 8;
    m->a = cell("AA"); m->b = cell("BB"); m->c = cell("CC"); m->d = cell("DD");
    m->e = cell("EE"); m->h = cell("HH"); m->l = cell("LL");
    m->ix = cell("IXL") | cell("IXH") << 8;
    m->iy = cell("IYL") | cell("IYH") << 8;
    m->f = flags_of(cell("ZR"), cell("MK"), cell("HX"), cell("CF"));
    const uint8_t *x = ram + 0xFE00 + (cell("XWHICH") ? NUMBER("XTWO") : NUMBER("XONE"));      /* the other set is in one of two places */
    m->xc = x[NUMBER("CC")]; m->xb = x[NUMBER("BB")]; m->xe = x[NUMBER("EE")]; m->xd = x[NUMBER("DD")];
    m->xl = x[NUMBER("LL")]; m->xh = x[NUMBER("HH")];
    x = ram + 0xFE00 + (cell("AWHICH") ? NUMBER("ATWO") : NUMBER("AONE"));
    m->xa = x[0]; m->xf = flags_of(x[2], x[3], x[1], x[4]);
    m->i = cell("II"); m->r7 = cell("RTOP") & 0x80;
}

static void say_state(const char *who, typeof(R) *m) {
    fprintf(stderr, "  %-9s PC=%04X SP=%04X A=%02X F=%02X BC=%02X%02X DE=%02X%02X HL=%02X%02X IX=%04X IY=%04X  A'=%02X F'=%02X "
            "BC'=%02X%02X DE'=%02X%02X HL'=%02X%02X I=%02X\n", who, m->pc, m->sp, m->a, m->f, m->b, m->c, m->d, m->e, m->h, m->l,
            m->ix, m->iy, m->xa, m->xf, m->xb, m->xc, m->xd, m->xe, m->xh, m->xl, m->i);
}
static void read_r(uint8_t v) { R.a = v; R.f = (R.f & FC) | sz(v); }    /* LD A,R: any number, but with the top bit as it was put there */
static int wrong_state(typeof(R) *m) {
    if (from_r) read_r(R.r7 | (m->a & 0x7F));
    typeof(R) x = *m, y = R;
    x.f &= fmask; y.f &= fmask;
    if (memcmp(&x, &y, sizeof x)) return 1;
    R.f = m->f;                         /* what the manual says nothing of goes on as the ROM has it */
    return 0;
}
#else
static void model_state(typeof(R) *m) {
    m->pc = cell("PCL") | cell("PCH") << 8;
    m->sp = cell("SPL") | cell("SPH") << 8;
    m->a = cell("AA"); m->b = cell("BB"); m->c = cell("CC"); m->d = cell("DD");
    m->e = cell("EE"); m->h = cell("HH"); m->l = cell("LL");
    /* The flags, as cpm.asm notes them down (see THE FLAGS and HALF there): ZR is the answer, MK says what was
       done and HX with which number. MK = 0 is what POP PSW leaves for flags that no answer has: they are in HX */
    unsigned zr = cell("ZR"), mk = cell("MK"), hx = cell("HX"), sp = mk ? zr : hx, half;
    if (!mk) half = hx & FA;
    else if (mk & 0x80) half = (zr & 15) < ((hx ^ mk) & 15) + (mk >> 6 & 1) ? FA : 0;
    else half = (zr & 15) < (mk & 31) ? FA : 0;
    m->f = (sp & FS) | (zr ? 0 : FZ) | half | (mk ? parity(zr) ? FP : 0 : hx & FP) | 2 | (cell("CF") ? FC : 0);
}

static void say_state(const char *who, typeof(R) *m) {
    fprintf(stderr, "  %-9s PC=%04X SP=%04X A=%02X F=%02X B=%02X C=%02X D=%02X E=%02X H=%02X L=%02X\n",
            who, m->pc, m->sp, m->a, m->f, m->b, m->c, m->d, m->e, m->h, m->l);
}
static int wrong_state(typeof(R) *m) { return memcmp(m, &R, sizeof *m) != 0; }
#endif

static int pending = 1;                 /* the reference takes its state from the machine at the next instruction */
static unsigned prev_op = 256, prev_pc, prev_ix, prev_trap;
static unsigned long long last_steps, last_clocks;
static typeof(R) before;
static int checked_all;
static unsigned private_from;           /* addresses from here up are the ROM's own RAM */

static void take_over(void) {
    typeof(R) m;
    model_state(&m);
    R = m;
    memcpy(rmem, ram, 65536);
    nwrote = 0;
}

static void compare_all(const char *when) {
    for (unsigned x = 0; x < private_from; x++)
        if (rmem[x] != ram[x]) {
            fprintf(stderr, "WRONG %s: memory at %04X is %02X, and the reference has %02X (instruction %llu)\n",
                    when, x, ram[x], rmem[x], instr);
            exit(1);
        }
}

static void boundary(unsigned op) {
    typeof(R) m;
    model_state(&m);
    if (prev_op < 256) {
        unsigned long long d = steps - wait_steps - last_steps, c = clocks - last_clocks;
        int w = prev_trap ? 4 : region(prev_pc);
        opn[prev_ix]++; opsteps[prev_ix] += d; opclocks[prev_ix] += c;
        where_n[w]++; where_steps[w] += d; where_clocks[w] += c;
    }
    last_steps = steps - wait_steps; last_clocks = clocks;
    if (pending) { take_over(); pending = 0; }
    else {
        if (wrong_state(&m)) {
            fprintf(stderr, "WRONG after instruction %llu, code %02X at %04X:\n", instr, prev_op, prev_pc);
            say_state("before", &before); say_state("the ROM", &m); say_state("reference", &R);
            exit(1);
        }
        for (int i = 0; i < nwrote; i++)
            if (wrote[i].at < private_from && ram[wrote[i].at] != rmem[wrote[i].at]) {
                fprintf(stderr, "WRONG after instruction %llu, code %02X at %04X: memory at %04X is %02X and should be %02X\n",
                        instr, prev_op, prev_pc, wrote[i].at, ram[wrote[i].at], rmem[wrote[i].at]);
                say_state("before", &before);
                exit(1);
            }
        if ((instr & 0xFFFFF) == 0) { compare_all("on the way"); checked_all++; }
    }
    if (rmem[R.pc] != op) {
        fprintf(stderr, "WRONG at instruction %llu: the ROM fetched %02X at %04X, and the reference has %02X there\n", instr, op, R.pc, rmem[R.pc]);
        exit(1);
    }
    before = R;
    prev_op = op; prev_pc = R.pc; prev_ix = op_index(rmem, R.pc); prev_trap = trap_at(rmem, R.pc);
    instr++;
    if (prev_trap) pending = 1;
    else clocks += ref_step();
    if (prev_trap && key_for_asking(prev_trap) && !rx_ready && !pasting) {       /* console status */
        event("key", keys[key_at]);
        rx_ready = 1; rx_byte = keys[key_at++];
        marks();
    }
}

static void card_swap(void) {           /* the card is taken out, and the one in MODEL_CARD2 put in */
    const char *path = getenv("MODEL_CARD2");
    uint8_t one[512];
    FILE *f = path ? fopen(path, "rb") : 0;
    if (!f) { fprintf(stderr, "MODEL_CARD2: there is no second card\n"); exit(2); }
    for (unsigned long n = 0; n < KEPT; n++) { free(card.sec[n]); card.sec[n] = 0; }
    for (unsigned long n = 0; n < KEPT && fread(one, 1, 512, f) == 512; n++) {
        int used = 0;
        for (int i = 0; i < 512; i++) used |= one[i];
        if (used) { card.sec[n] = malloc(512); memcpy(card.sec[n], one, 512); }
    }
    fclose(f);
    card_pins(0x22);                    /* (it is let go, whatever the ROM was doing) */
    card_power();
}

static void paste_start(void) {
    long end = key_at;
    while (end < nkeys && keys[end] != 0xFA) end++;
    line = keys + key_at; line_len = end - key_at; line_at = 0;
    key_at = end < nkeys ? end + 1 : end;
    char_steps = 640; slow_uart = pasting = 1;
    next_in = steps + char_steps;
    minds = getenv("CPM_MINDS") ? atol(getenv("CPM_MINDS")) : 0;
}
static void paste_end(void) { slow_uart = pasting = 0; ncame = 0; stop = 0; }

enum { DISP_LOW = 17 };                 /* the step disp_low, by its number in gal/steps.txt */
static void junk(void) {                /* power on: nothing is known but that PC is 0 and the UART is reset */
    for (unsigned i = 0; i < 65536; i++) ram[i] = rand();
    mar = rand() & 0xFFFF; a = rand() & 255; cy = rand() & 1;
    pc = speed_mode = rx_ready = lcr = 0;
    s = FETCH;
}

static int run_rom(int argc, char **argv) {
    load_rom(argv[2]);
    read_cfg(argv[3]);
    card_start();
    if (argc > 4) { stats = fopen(argv[4], "w"); fprintf(stats, "{\"events\":[\n  "); }
    if (getenv("CPM_HIT")) hit = calloc(16384, sizeof *hit);
    if (getenv("MODEL_WATCH")) watch_load(getenv("MODEL_WATCH"));
    if (getenv("CPM_CLASS")) load(getenv("CPM_CLASS"), classmap, 16384);
    unsigned keywait = C("KEYWAIT"), bootkey = C("BOOTKEY"), halt = C("HALT");
    unsigned long long max = getenv("CPM_MAX") ? strtoull(getenv("CPM_MAX"), 0, 0) : 4000000000ULL;
    private_from = C("PRIVATE");
    srand(getenv("CPM_SEED") ? atoi(getenv("CPM_SEED")) : 1);
    junk();
    const char *ended = "budget";
    unsigned cls = 0;
    event("power", -1);
    marks();
    while (steps - wait_steps < max) {
        if (starved) { ended = "asking"; break; }
        if (watch) watch_step();
        if (s == FETCH) {
            at = pc;
            cls = classmap[pc];
            if (hit) hit[pc]++;
            if (pc == halt) { ended = "halt"; break; }
            if (pasting && line_at == line_len && !ncame && pc == keywait) paste_end();
            if ((pc == keywait || pc == bootkey) && !rx_ready && !pasting) {    /* CP/M waits for a key, or the ROM does, with no card */
                if (key_at >= nkeys) { ended = "needkey"; break; }
                unsigned k = keys[key_at++];
                if (k == 0xFB) { event("swap", -1); card_swap(); continue; }
                if (k == 0xFA) { event("paste", -1); paste_start(); continue; }
                if (k == 0xF9 || k == 0xF8) { card.wfail = k == 0xF9; continue; }
                if (k == 0xFF) {
                    event("power", -1);
                    junk(); flow = 0; card_pins(0); card_power(); pending = 1; prev_op = 256;
                    continue;
                }
                if (k == 0xFE) {
                    event("reset", -1);
                    pc = speed_mode = rx_ready = lcr = 0; flow = 0; card_pins(0); pending = 1; prev_op = 256;
                    continue;
                }
                if (k == 0xFD) {        /* time passes: the machine goes round its waiting loop, and none of it is counted */
                    unsigned long long n = (unsigned long long)keys[key_at++] * 737280, to = steps + n;
                    while (steps < to) { if (watch) watch_step(); if (s == FETCH) at = pc; step(); }
                    wait_steps += n;
                    continue;
                }
                event("key", k);
                rx_ready = 1; rx_byte = k;
                marks();
            }
        }
        if (s == DISP_LOW && jump_taken()) boundary(ram[mar]);      /* the second half of a DISP */
        step();
        class_steps[cls]++;
    }
    fwrite(out, 1, out_len, stdout);
    if (!strcmp(ended, "needkey") && !pending) compare_all("at the end");
    write_stats(ended);
    fprintf(stderr, "%s: %llu steps, %llu instructions, %llu clocks, %ld sectors read, %ld written, %d whole compares\n",
            ended, steps - wait_steps, instr, clocks, card.reads, card.writes, checked_all + 1);
    if (faults > 20) fprintf(stderr, "fault: and %ld more\n", faults - 20);
    if (card.wrong) fprintf(stderr, "card: %ld things wrong\n", card.wrong);
    card_end();
    return card.wrong || faults ? 1 : 0;
}

/* ---------------------------------------------------------------- the reference alone */
static uint8_t *card_sector(unsigned long n, int make) {
    static uint8_t none[512];
    if (n >= KEPT) return none;
    if (!card.sec[n] && make) card.sec[n] = calloc(1, 512);
    return card.sec[n] ? card.sec[n] : none;
}

static void ref_load(void) {            /* CP/M from the card: what the ROM does at power-on and at a warm start */
    unsigned at = C("CCP");
    for (int i = 0; i < C("SYSSECS"); i++) memcpy(rmem + at + 512 * i, card_sector(65536 + i, 0), 512);
#ifdef Z80
    /* The Z80's ROM puts its own calls over the BIOS's: which jump of the BIOS leads there, how far on, the old code, the new one */
    static const uint8_t calls[7][4] = { { 0, 12, 0x18, 0x87 }, { 1, 0, 0x31, 0x85 }, { 2, 0, 0x08, 0x80 }, { 3, 0, 0x10, 0x81 },
                                         { 4, 0, 0x18, 0x82 }, { 13, 3, 0x20, 0x83 }, { 14, 3, 0x28, 0x84 } };
    for (int i = 0; i < 7; i++) {
        unsigned jump = C("BIOS") + 3 * calls[i][0], to = (rmem[jump + 1] | rmem[jump + 2] << 8) + calls[i][1];
        if (rmem[to] != calls[i][2]) { fprintf(stderr, "the BIOS on the card is one that the Z80's ROM does not know\n"); exit(1); }
        rmem[to] = 0xED; rmem[to + 1] = calls[i][3];
    }
#endif
}

static int run_ref(int argc, char **argv) {
    read_cfg(argv[2]);
    card_start();
    if (argc > 3) { stats = fopen(argv[3], "w"); fprintf(stats, "{\"events\":[\n  "); }
    unsigned long long max = getenv("CPM_MAX") ? strtoull(getenv("CPM_MAX"), 0, 0) : 4000000000ULL;
    const char *ended = "budget";
    srand(1);
    for (unsigned i = 0; i < 65536; i++) rmem[i] = rand();
    ref_load();
    R.pc = C("BIOS");
    event("power", -1);
    marks();
    while (instr < max) {
        unsigned op = trap_at(rmem, R.pc), ix = op_index(rmem, R.pc);
        int w = op ? 4 : region(R.pc);
        instr++; opn[ix]++; where_n[w]++;
        if (ix == 0x76) { ended = "halt"; break; }
        if (!op) {
            int c = ref_step();
            clocks += c; opclocks[ix] += c; where_clocks[w] += c;
#ifdef Z80
            if (from_r) read_r(R.r7 | (instr & 0x7F));
#endif
            continue;
        }
        R.pc++;
#ifdef Z80
        R.pc++;
#endif
        int give = key_for_asking(op);
        if (starved) { ended = "asking"; break; }
        if (op == 0x08 || op == 0x09) R.a = give ? 0xFF : 0;                  /* console status: nothing is typed ahead */
        else if (op == 0x10 || op == 0x11) {
            for (;;) {
                if (key_at >= nkeys) { ended = "needkey"; goto done; }
                unsigned k = keys[key_at++];
                if (k == 0xFD) { key_at++; continue; }
                if (k == 0xFA || k == 0xF9 || k == 0xF8) continue;      /* pasted keys are keys like any others here */
                if (k == 0xFB) { event("swap", -1); card_swap(); continue; }
                if (k == 0xFF || k == 0xFE) {
                    event(k == 0xFF ? "power" : "reset", -1);
                    if (k == 0xFF) for (unsigned i = 0; i < 65536; i++) rmem[i] = rand();
                    ref_load(); R.pc = C("BIOS");
                    break;
                }
                event("key", k);
                R.a = k;
#ifdef Z80
                if (op == 0x10) R.a &= 0x7F;
#endif
                marks();
                break;
            }
        } else if (op == 0x18 || op == 0x19 || op == 0x1A) emit(R.c);
        else if (op == 0x30) ref_load();
        else {                                                  /* a record, to or from the card: see bios.asm */
            unsigned long sec = 65536 + (R.h << 8 | R.l);
            unsigned q = (R.b & 1) * 256 + (R.a & 0x80), dma = R.d << 8 | R.e;
            if (op == 0x20) { for (int i = 0; i < 128; i++) rmem[(dma + i) & 0xFFFF] = card_sector(sec, 0)[q + i]; card.reads++; }
            else { for (int i = 0; i < 128; i++) card_sector(sec, 1)[q + i] = rmem[(dma + i) & 0xFFFF]; card.writes++; }
            R.a = 0;
        }
#ifdef Z80                              /* the ROM's calls do the RET that they stand on, and the warm start its LD SP */
        if (op == 0x08 || op == 0x18 || op == 0x20 || op == 0x28) R.pc = pop();
        if (op == 0x19) setrp(2, HL() + 1);
        if (op == 0x30) { R.sp = 0x100; R.pc += 2; }
#endif
    }
done:
    fwrite(out, 1, out_len, stdout);
    write_stats(ended);
    fprintf(stderr, "%s: %llu instructions, %llu clocks\n", ended, instr, clocks);
    card_end();
    return 0;
}

#ifdef Z80
/* ---------------------------------------------------------------- instructions made up at random
   Each test is one instruction with registers of its own. The reference does it first. If it wants memory that the ROM keeps for
   itself, or stores into its own four bytes, it is taken back and another is made up. Then the ROM's cells are set, the ROM starts
   at GO, and at the second instruction that it goes to, everything is compared. The notes on the flags stay in their cells from one
   test to the next: so every kind of note meets every instruction that reads one. */
static unsigned rnd(void) {
    static unsigned long long x = 88172645463325252ULL;
    static int seeded;
    if (!seeded) { seeded = 1; x ^= (unsigned long long)rand() << 20 ^ rand(); }
    x ^= x << 13; x ^= x >> 7; x ^= x << 17;
    return x >> 16;
}
static uint8_t awkward(void) {
    static const uint8_t v[] = { 0, 0, 1, 2, 6, 9, 0x0A, 0x0F, 0x10, 0x66, 0x7F, 0x80, 0x80, 0x81, 0x99, 0x9A, 0xF0, 0xFE, 0xFF, 0xFF };
    return rnd() & 1 ? v[rnd() % sizeof v] : rnd();
}
static uint16_t awkward16(void) { return rnd() % 3 ? awkward() << 8 | awkward() : (rnd() % 0xF0) << 8 | awkward(); }
static void put(const char *name, uint8_t v) { ram[0xFE00 | C(name)] = v; }
static void put16(const char *lo, const char *hi, uint16_t v) { put(lo, v); put(hi, v >> 8); }

static int run_fuzz(int argc, char **argv) {
    load_rom(argv[2]);
    read_cfg(argv[3]);
    card_start();
    unsigned long long count = strtoull(argv[5], 0, 0), done = 0, longest = 0;
    unsigned go = C("GO");
    int wrongs = 0;
    private_from = C("PRIVATE");
    srand(atoi(argv[4]));
    junk();
    while (!(s == DISP_LOW && jump_taken())) if (step(), steps > 20000000) { fprintf(stderr, "WRONG: CP/M does not start\n"); return 1; }    /* until CP/M starts: then the ROM's tables are there */
    model_state(&R);
    memcpy(rmem, ram, 65536);
    for (; done < count; done++) {
        typeof(R) start;
        uint8_t code[4];
        unsigned at;
        for (;;) {
            start = R;
            touched = 0;
            uint8_t *r8[] = { &R.a, &R.b, &R.c, &R.d, &R.e, &R.h, &R.l, &R.i };
            for (int i = 0; i < 8; i++) if (rnd() % 3) *r8[i] = awkward();
            uint16_t v[6];
            for (int i = 0; i < 6; i++) v[i] = awkward16();
            if (rnd() % 3) { R.b = v[0] >> 8; R.c = v[0]; }
            if (rnd() % 3) { R.d = v[1] >> 8; R.e = v[1]; }
            if (rnd() % 3) { R.h = v[2] >> 8; R.l = v[2]; }
            R.sp = v[3]; R.ix = v[4]; R.iy = v[5];
            R.r7 = rnd() & 0x80;
            at = (rnd() % 0xF8) << 8 | (rnd() & 1 ? 0xFC + rnd() % 4 : rnd() & 255);
            for (int i = 0; i < 4; i++) code[i] = awkward();
            code[0] = rnd();
            if (rnd() % 8 == 0) {                               /* those that want all of the flags, or P/V, or the sign */
                static const uint8_t asks[] = { 0xF5, 0xF5, 0xF5, 0x08, 0x27, 0xE2, 0xEA, 0xF2, 0xFA, 0xE0, 0xE8, 0xE4, 0xEC };
                code[0] = asks[rnd() % sizeof asks];
            } else if (rnd() & 1) {
                static const uint8_t prefix[6] = { 0xCB, 0xED, 0xED, 0xDD, 0xFD, 0xDD };
                int which = rnd() % 6;
                code[0] = prefix[which];
                code[1] = which == 5 ? 0xCB : which == 1 ? 0xA0 | (rnd() & 0x1B) : rnd();
                if (which == 5) { code[0] = rnd() & 1 ? 0xDD : 0xFD; code[3] = rnd(); }
            }
            typeof(R) chosen = R;
            uint8_t old[4];
            for (int i = 0; i < 4; i++) { old[i] = rmem[at + i]; rmem[at + i] = code[i]; }
            chosen.pc = R.pc = at;
            if (code[0] != 0x76 && !trap_at(rmem, at)) {
                int bad, block = code[0] == 0xED && (code[1] & 0xF4) == 0xB0 && !(code[1] & 2);
                if (block && rnd() % 200) { R.b = 0; if (rnd() & 1) R.c &= 15; chosen.b = R.b; chosen.c = R.c; }
                clocks += ref_step();
                bad = touched >= private_from || R.pc >= private_from;
                for (int i = 0; i < nwrote && !bad; i++) bad = (uint16_t)(wrote[i].at - at) < 4;
                if (!bad) { start = chosen; break; }
                while (nwrote) { nwrote--; rmem[wrote[nwrote].at] = wrote[nwrote].was; }
            }
            for (int i = 0; i < 4; i++) rmem[at + i] = old[i];
            R = start;
        }
        for (int i = 0; i < 4; i++) ram[at + i] = code[i];
        put("AA", start.a); put16("CC", "BB", start.b << 8 | start.c); put16("EE", "DD", start.d << 8 | start.e);
        put16("LL", "HH", start.h << 8 | start.l); put16("SPL", "SPH", start.sp); put16("PCL", "PCH", at);
        put16("IXL", "IXH", start.ix); put16("IYL", "IYH", start.iy); put("II", start.i); put("RTOP", start.r7 | (rnd() & 0x7F));
        typeof(R) from;
        model_state(&from);
        opn[op_index(ram, at)]++;
        unsigned long long t0 = steps;
        pc = go; speed_mode = 0; s = FETCH;
        a = rnd(); cy = rnd() & 1;
        for (int n = 0; ; step()) {
            if (s == DISP_LOW && jump_taken() && ++n == 2) break;
            if (steps - t0 > 9000000) { fprintf(stderr, "WRONG: %02X %02X %02X %02X at %04X never ends\n", code[0], code[1], code[2], code[3], at); return 1; }
        }
        if (steps - t0 > longest) longest = steps - t0;
        typeof(R) m;
        model_state(&m);
        unsigned bad_at = 0x10000;
        for (int i = 0; i < nwrote; i++) if (ram[wrote[i].at] != rmem[wrote[i].at]) bad_at = wrote[i].at;
        if ((done & 0xFFF) == 0) for (unsigned x = 0; x < private_from; x++) if (ram[x] != rmem[x]) bad_at = x;
        int bad = wrong_state(&m);
        if (bad || bad_at < 0x10000 || mar != R.pc || ram[mar] != rmem[R.pc]) {
            fprintf(stderr, "WRONG in test %llu, code %02X %02X %02X %02X at %04X:\n", done, code[0], code[1], code[2], code[3], at);
            if (bad_at < 0x10000) fprintf(stderr, "  memory at %04X is %02X and should be %02X\n", bad_at, ram[bad_at], rmem[bad_at]);
            say_state("before", &from); say_state("the ROM", &m); say_state("reference", &R);
            fprintf(stderr, "  (F is compared where %02X has a 1)\n", fmask);
            if (++wrongs == 10) return 1;       /* go on from what the ROM has: there may be more */
            R = m;
            memcpy(rmem, ram, 65536);
        }
    }
    int met = 0;
    for (int i = 0; i < OPS; i++) met += opn[i] != 0;
    printf("%llu instructions, %d codes met, the longest took %llu steps\n", done, met, longest);
    return wrongs != 0;
}
#endif

int main(int argc, char **argv) {
    static uint8_t buf[1 << 20];
#ifdef Z80
    if (argc >= 6 && !strcmp(argv[1], "fuzz")) return run_fuzz(argc, argv);
#endif
    nkeys = fread(buf, 1, sizeof buf, stdin);
    keys = buf;
    if (getenv("CPM_GAP")) gap = atoi(getenv("CPM_GAP"));
    if (argc >= 4 && !strcmp(argv[1], "rom")) return run_rom(argc, argv);
    if (argc >= 3 && !strcmp(argv[1], "ref")) return run_ref(argc, argv);
    fprintf(stderr, "cpm_bench rom ROM.bin CFG [STATS.json] < keys\ncpm_bench ref CFG [STATS.json] < keys\n");
    return 2;
}
