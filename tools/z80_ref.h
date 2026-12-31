/* A reference Z80 in plain C, written from Zilog's manual and not from z80.asm. tools/cpm_bench.c takes it
   in place of its 8080 when it is compiled with -DZ80.

   What the manual leaves out and programs use all the same is here too: the halves of IX and IY, SLL, the copies of
   NEG, RETN and IM, and that $DD CB leaves its answer in a register as well. Three things are as this machine has them:
     - Bits 3 and 5 of F are 0 after a sum. Nobody may count on them
     - LDIR and its like are one instruction here, however many bytes they move
     - A $DD or $FD that changes nothing is an instruction of its own that does nothing */

/* What is on the Z80's pins. CP/M's machine has no ports and nothing that interrupts, and that is what is here if nobody
   says anything else. tools/zx81_ref.h does: it defines these four before it takes this file in. A port's address has 16 bits */
#ifndef PORT_IN
#define PORT_IN(port) 0xFF                          /* what is read there */
#define PORT_OUT(port, v) ((void)(port), (void)(v))
#define EI_DONE() ((void)0)                         /* EI was done, */
#define DI_DONE() ((void)0)                         /*   or DI */
#endif

static uint8_t rmem[65536];
static struct { uint8_t a, f, b, c, d, e, h, l; uint16_t ix, iy, pc, sp; uint8_t xa, xf, xb, xc, xd, xe, xh, xl, i, r7; } R;
static struct { uint16_t at; uint8_t v, was; } wrote[65536 + 8];
static int nwrote;
#define FS 0x80
#define FZ 0x40
#define FH 0x10
#define FP 0x04                         /* parity, or overflow */
#define FN 0x02
#define FC 0x01

static uint8_t fmask;                   /* the flags that the manual says something of, for the last instruction */
static int from_r;                      /* the last instruction was LD A,R: A is anything */
static unsigned touched;                /* the highest address that was read or written */

/* The manual's clock periods. A jump, call or return that is not taken; what it takes more is added where it is done */
static const uint8_t cycles[256] = {
    4, 10, 7,  6,  4,  4,  7,  4,  4,  11, 7,  6,  4,  4,  7,  4,
    8, 10, 7,  6,  4,  4,  7,  4,  12, 11, 7,  6,  4,  4,  7,  4,
    7, 10, 16, 6,  4,  4,  7,  4,  7,  11, 16, 6,  4,  4,  7,  4,
    7, 10, 13, 6,  11, 11, 10, 4,  7,  11, 13, 6,  4,  4,  7,  4,
    4, 4,  4,  4,  4,  4,  7,  4,  4,  4,  4,  4,  4,  4,  7,  4,
    4, 4,  4,  4,  4,  4,  7,  4,  4,  4,  4,  4,  4,  4,  7,  4,
    4, 4,  4,  4,  4,  4,  7,  4,  4,  4,  4,  4,  4,  4,  7,  4,
    7, 7,  7,  7,  7,  7,  4,  7,  4,  4,  4,  4,  4,  4,  7,  4,
    4, 4,  4,  4,  4,  4,  7,  4,  4,  4,  4,  4,  4,  4,  7,  4,
    4, 4,  4,  4,  4,  4,  7,  4,  4,  4,  4,  4,  4,  4,  7,  4,
    4, 4,  4,  4,  4,  4,  7,  4,  4,  4,  4,  4,  4,  4,  7,  4,
    4, 4,  4,  4,  4,  4,  7,  4,  4,  4,  4,  4,  4,  4,  7,  4,
    5, 10, 10, 10, 10, 11, 7,  11, 5,  10, 10, 0,  10, 17, 7,  11,
    5, 10, 10, 11, 10, 11, 7,  11, 5,  4,  10, 11, 10, 0,  7,  11,
    5, 10, 10, 19, 10, 11, 7,  11, 5,  4,  10, 4,  10, 0,  7,  11,
    5, 10, 10, 4,  10, 11, 7,  11, 5,  6,  10, 4,  10, 0,  7,  11 };

static int parity(unsigned v) { v ^= v >> 4; v ^= v >> 2; v ^= v >> 1; return !(v & 1); }
static uint8_t rd(uint16_t at) { if (at > touched) touched = at; return rmem[at]; }
static void wr(uint16_t at, uint8_t v) {
    if (at > touched) touched = at;
    wrote[nwrote].at = at; wrote[nwrote].was = rmem[at]; wrote[nwrote].v = v;
    if (nwrote < 65536) nwrote++;
    rmem[at] = v;
}
static uint8_t sz(uint8_t v) { return (v & FS) | (v ? 0 : FZ); }
static uint8_t szp(uint8_t v) { return sz(v) | (parity(v) ? FP : 0); }
static uint8_t *reg(int n) {
    static uint8_t *const r[8] = { &R.b, &R.c, &R.d, &R.e, &R.h, &R.l, 0, &R.a };
    return r[n];
}
static uint16_t HL(void) { return R.h << 8 | R.l; }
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
static uint8_t imm8(void) { return rd(R.pc++); }
static uint16_t imm16(void) { uint8_t lo = imm8(); return lo | imm8() << 8; }
static uint16_t rd16(uint16_t at) { uint8_t lo = rd(at); return lo | rd(at + 1) << 8; }
static void wr16(uint16_t at, uint16_t v) { wr(at, v); wr(at + 1, v >> 8); }
static void push(uint16_t v) { R.sp -= 2; wr16(R.sp, v); }
static uint16_t pop(void) { uint16_t v = rd16(R.sp); R.sp += 2; return v; }

/* Sums. The overflow is worked out with whole numbers that have a sign, and not with bits */
static uint8_t plus(uint8_t x, uint8_t y, int cin) {
    int u = x + y + cin, s = (int8_t)x + (int8_t)y + cin;
    R.f = sz(u) | ((x & 15) + (y & 15) + cin > 15 ? FH : 0) | (s < -128 || s > 127 ? FP : 0) | (u > 255 ? FC : 0);
    return u;
}
static uint8_t minus(uint8_t x, uint8_t y, int cin) {
    int u = x - y - cin, s = (int8_t)x - (int8_t)y - cin;
    R.f = sz(u) | ((x & 15) - (y & 15) - cin < 0 ? FH : 0) | (s < -128 || s > 127 ? FP : 0) | FN | (u < 0 ? FC : 0);
    return u;
}
static void alu(int k, uint8_t v) {
    switch (k) {
    case 0: R.a = plus(R.a, v, 0); break;
    case 1: R.a = plus(R.a, v, R.f & FC); break;
    case 2: R.a = minus(R.a, v, 0); break;
    case 3: R.a = minus(R.a, v, R.f & FC); break;
    case 4: R.a &= v; R.f = szp(R.a) | FH; break;
    case 5: R.a ^= v; R.f = szp(R.a); break;
    case 6: R.a |= v; R.f = szp(R.a); break;
    default: minus(R.a, v, 0);
    }
}
static uint8_t inc(uint8_t v) { int c = R.f & FC; v = plus(v, 1, 0); R.f = (R.f & ~FC) | c; return v; }
static uint8_t dec(uint8_t v) { int c = R.f & FC; v = minus(v, 1, 0); R.f = (R.f & ~FC) | c; return v; }
static uint16_t add16(uint16_t x, uint16_t y) {
    unsigned s = x + y;
    R.f = (R.f & (FS | FZ | FP)) | ((x & 0xFFF) + (y & 0xFFF) > 0xFFF ? FH : 0) | (s > 0xFFFF ? FC : 0);
    return s;
}
static int cond(int n) {
    static const uint8_t bit[4] = { FZ, FC, FP, FS };
    return !(R.f & bit[n >> 1]) == !(n & 1);
}
static uint8_t shift(int k, uint8_t v) {
    int in = R.f & FC, out = k & 1 ? v & 1 : v >> 7;            /* the odd ones go to the right */
    switch (k) {
    case 0: v = v << 1 | out; break;                            /* RLC */
    case 1: v = v >> 1 | out << 7; break;                       /* RRC */
    case 2: v = v << 1 | in; break;                             /* RL */
    case 3: v = v >> 1 | in << 7; break;                        /* RR */
    case 4: v = v << 1; break;                                  /* SLA */
    case 5: v = v >> 1 | (v & 0x80); break;                     /* SRA */
    case 6: v = v << 1 | 1; break;                              /* SLL */
    default: v = v >> 1;                                        /* SRL */
    }
    R.f = szp(v) | out;
    return v;
}
static uint8_t bits(uint8_t code, uint8_t v) {                  /* what $CB code does to v */
    int n = code >> 3 & 7;
    switch (code >> 6) {
    case 0: return shift(n, v);
    case 1: v &= 1 << n; R.f = (R.f & FC) | FH | (v ? v & FS : FZ | FP); return 0;     /* (S and P/V as on the chip) */
    case 2: return v & ~(1 << n);
    default: return v | 1 << n;
    }
}

/* Does this code mean something else after $DD? It does if it has to do with H, L or the byte that they point to.
   But EX DE,HL and EXX stay as they are, and so do the codes after $ED */
static int has_hl(uint8_t op) {
    int x = op >> 3 & 7, y = op & 7;
    switch (op >> 6) {
    case 0: return y == 1 ? op & 8 || x == 4                    /* ADD HL,rr and LD HL,nn */
                 : y == 2 || y == 3 ? x == 4 || x == 5          /* LD (nn),HL and back, INC HL, DEC HL */
                 : y >= 4 && y <= 6 && x >= 4 && x <= 6;        /* INC, DEC and LD with H, L or (HL) */
    case 1: return op != 0x76 && ((x >= 4 && x <= 6) || (y >= 4 && y <= 6));
    case 2: return y >= 4 && y <= 6;
    default: return op == 0xCB || op == 0xE1 || op == 0xE3 || op == 0xE5 || op == 0xE9 || op == 0xF9;
    }
}

static int step_ed(void) {
    uint8_t op = imm8(), v;
    int x = op >> 3 & 7, y = op & 7, n;
    uint16_t w, hl = HL();
    if (op >= 0x40 && op < 0x80) switch (y) {
    case 0: v = PORT_IN(getrp(0)); if (x != 6) *reg(x) = v; R.f = (R.f & FC) | szp(v); return 12;
    case 1: PORT_OUT(getrp(0), x == 6 ? 0 : *reg(x)); return 12;
    case 2: {
        int cin = R.f & FC, y16 = getrp(x >> 1), sg, u;
        if (x & 1) { u = hl + y16 + cin; sg = (int16_t)hl + (int16_t)y16 + cin; n = (hl & 0xFFF) + (y16 & 0xFFF) + cin > 0xFFF; }
        else { u = hl - y16 - cin; sg = (int16_t)hl - (int16_t)y16 - cin; n = (hl & 0xFFF) - (y16 & 0xFFF) - cin < 0; }
        setrp(2, u);
        R.f = (R.h & FS) | (HL() ? 0 : FZ) | (n ? FH : 0) | (sg < -32768 || sg > 32767 ? FP : 0) | (x & 1 ? 0 : FN) | (u >> 16 ? FC : 0);
        return 15; }
    case 3: w = imm16(); if (x & 1) setrp(x >> 1, rd16(w)); else wr16(w, getrp(x >> 1)); return 20;
    case 4: R.a = minus(0, R.a, 0); return 8;
    case 5: R.pc = pop(); return 14;
    case 6: return 8;
    default: switch (x) {
        case 0: R.i = R.a; return 9;
        case 1: R.r7 = R.a & 0x80; return 9;
        case 2: R.a = R.i; R.f = (R.f & FC) | sz(R.a); return 9;       /* (P/V: no interrupts) */
        case 3: from_r = 1; return 9;
        case 4: v = rd(hl); wr(hl, R.a << 4 | v >> 4); R.a = (R.a & 0xF0) | (v & 15); R.f = (R.f & FC) | szp(R.a); return 18;
        case 5: v = rd(hl); wr(hl, v << 4 | (R.a & 15)); R.a = (R.a & 0xF0) | v >> 4; R.f = (R.f & FC) | szp(R.a); return 18;
        default: return 8;
        }
    }
    if (op >= 0xA0 && op < 0xC0 && y < 4) {
        int by = op & 8 ? -1 : 1, again = op & 0x10, cyc = 0;
        for (;;) {
            int stop;
            hl = HL();
            if (y < 2) {
                uint16_t bc = getrp(0) - 1;
                v = rd(hl);
                setrp(0, bc);
                if (y == 0) { wr(getrp(1), v); setrp(1, getrp(1) + by); R.f = (R.f & (FS | FZ | FC)) | (bc ? FP : 0); stop = !bc; }
                else { int c = R.f & FC; minus(R.a, v, 0); stop = !bc || (R.f & FZ); R.f = (R.f & ~(FC | FP)) | c | (bc ? FP : 0); }
            } else {
                if (y == 2) wr(hl, 0xFF); else rd(hl);
                R.b--;
                R.f = (R.f & ~FZ) | (R.b ? 0 : FZ) | FN;
                fmask = FZ | FN | FC;
                stop = !R.b;
            }
            setrp(2, hl + by);
            cyc += 16;
            if (!again || stop) return cyc;
            cyc += 5;
        }
    }
    return 8;                                                   /* nothing, in two bytes */
}

/* One instruction. Returns its clock periods */
static int ref_step(void) {
    uint8_t op = rd(R.pc++);
    int cyc = cycles[op], x = op >> 3 & 7, y = op & 7;
    uint16_t w, t, *xy = 0, m;
    uint8_t half[2], v;
    nwrote = 0; fmask = 0xD7; from_r = 0;
    if (op == 0xDD || op == 0xFD) {
        uint8_t second = rd(R.pc);
        if (!has_hl(second)) return 4;
        xy = op == 0xDD ? &R.ix : &R.iy;
        op = second; R.pc++;
        x = op >> 3 & 7; y = op & 7;
        cyc = cycles[op] + 4;
        if (op == 0xCB) {
            m = *xy + (int8_t)imm8();
            op = imm8();
            v = bits(op, rd(m));
            if (op >> 6 == 1) return 20;
            wr(m, v);
            if ((op & 7) != 6) *reg(op & 7) = v;
            return 23;
        }
    }
    if (op == 0xCB) {
        op = imm8(); y = op & 7;
        v = bits(op, y == 6 ? rd(HL()) : *reg(y));
        if (op >> 6 != 1) { if (y == 6) wr(HL(), v); else *reg(y) = v; }
        return y != 6 ? 8 : op >> 6 == 1 ? 12 : 15;
    }
    if (op == 0xED) return step_ed();

    /* From here on hl is HL or the pair that takes its place, and m the address of the byte in memory. If there is
       a byte in memory, H and L themselves are meant beside it, and not the halves of IX */
    int mem = (op >= 0x40 && op < 0xC0 && op != 0x76 && (y == 6 || (op < 0x80 && x == 6))) || op == 0x34 || op == 0x35 || op == 0x36;
    uint16_t hl = xy ? *xy : HL();
    m = hl;
    if (xy && mem) { m = hl + (int8_t)imm8(); cyc += op == 0x36 ? 5 : 8; }
    half[0] = hl >> 8; half[1] = hl;
    int whole = !xy || mem;
#define GET(n) ((n) == 6 ? rd(m) : ((n) == 4 || (n) == 5) && !whole ? half[(n) - 4] : *reg(n))
#define SET(n, to) do { uint8_t v_ = (to); \
        if ((n) == 6) wr(m, v_); \
        else if (((n) == 4 || (n) == 5) && !whole) { half[(n) - 4] = v_; *xy = half[0] << 8 | half[1]; } \
        else *reg(n) = v_; } while (0)
#define SETHL(to) do { uint16_t w_ = (to); if (xy) *xy = w_; else setrp(2, w_); } while (0)
#define PAIR(n) ((n) == 2 ? hl : getrp(n))
#define SETPAIR(n, to) do { uint16_t p_ = (to); if ((n) == 2) SETHL(p_); else setrp(n, p_); } while (0)

    switch (op >> 6) {
    case 1:
        if (op == 0x76) { R.pc--; return cyc; }                 /* HALT: it stays here */
        v = GET(y); SET(x, v);
        return cyc;
    case 2:
        alu(x, GET(y));
        return cyc;
    case 0: switch (y) {
        case 0:
            if (x == 0) return cyc;
            if (x == 1) { t = R.a; R.a = R.xa; R.xa = t; t = R.f; R.f = R.xf; R.xf = t; return cyc; }
            v = imm8();
            if (x == 2 ? --R.b != 0 : x == 3 || cond(x - 4)) { R.pc += (int8_t)v; if (x != 3) cyc += 5; }
            return cyc;
        case 1:
            if (x & 1) SETHL(add16(hl, PAIR(x >> 1))); else { w = imm16(); SETPAIR(x >> 1, w); }
            return cyc;
        case 2: switch (x) {
            case 0: case 2: wr(getrp(x >> 1), R.a); return cyc;
            case 1: case 3: R.a = rd(getrp(x >> 1)); return cyc;
            case 4: wr16(imm16(), hl); return cyc;
            case 5: SETHL(rd16(imm16())); return cyc;
            case 6: wr(imm16(), R.a); return cyc;
            default: R.a = rd(imm16()); return cyc;
            }
        case 3: SETPAIR(x >> 1, PAIR(x >> 1) + (x & 1 ? -1 : 1)); return cyc;
        case 4: v = inc(GET(x)); SET(x, v); return cyc;
        case 5: v = dec(GET(x)); SET(x, v); return cyc;
        case 6: v = imm8(); SET(x, v); return cyc;
        default: switch (x) {
            case 0: case 1: case 2: case 3: {                   /* the shifts of A: S, Z and P/V stay */
                int keep = R.f & (FS | FZ | FP);
                R.a = shift(x, R.a); R.f = keep | (R.f & FC); return cyc; }
            case 4: {                                           /* DAA */
                int fix = 0, c = R.f & FC, n = R.f & FN, a = R.a;
                if ((a & 15) > 9 || (R.f & FH)) fix = 6;
                if (a > 0x99 || c) { fix |= 0x60; c = FC; }
                R.a = n ? a - fix : a + fix;
                R.f = szp(R.a) | (n ? (R.f & FH) && (a & 15) < 6 : (a & 15) > 9 ? 1 : 0) * FH | n | c;
                return cyc; }
            case 5: R.a = ~R.a; R.f |= FH | FN; return cyc;
            case 6: R.f = (R.f & (FS | FZ | FP)) | FC; return cyc;
            default: R.f = (R.f & (FS | FZ | FP)) | (R.f & FC ? FH : FC); return cyc;
            }
        }
    }
    switch (y) {
    case 0: if (cond(x)) { R.pc = pop(); cyc += 6; } return cyc;
    case 1:
        if (!(x & 1)) { w = pop(); if (x == 6) { R.a = w >> 8; R.f = w; } else SETPAIR(x >> 1, w); return cyc; }
        if (x == 1) R.pc = pop();
        else if (x == 3) {
#define SWAP(p, q) (t = p, p = q, q = t)
            SWAP(R.b, R.xb); SWAP(R.c, R.xc); SWAP(R.d, R.xd); SWAP(R.e, R.xe); SWAP(R.h, R.xh); SWAP(R.l, R.xl);
        } else if (x == 5) R.pc = hl;
        else R.sp = hl;
        return cyc;
    case 2: w = imm16(); if (cond(x)) R.pc = w; return cyc;
    case 3: switch (x) {
        case 0: R.pc = imm16(); return cyc;
        case 2: v = imm8(); PORT_OUT(R.a << 8 | v, R.a); return cyc;
        case 3: v = imm8(); R.a = PORT_IN(R.a << 8 | v); return cyc;
        case 4: w = rd16(R.sp); wr16(R.sp, hl); SETHL(w); return cyc;
        case 5: t = R.d; R.d = R.h; R.h = t; t = R.e; R.e = R.l; R.l = t; return cyc;
        case 6: DI_DONE(); return cyc;
        default: EI_DONE(); return cyc;
        }
    case 4: w = imm16(); if (cond(x)) { push(R.pc); R.pc = w; cyc += 7; } return cyc;
    case 5:
        if (x & 1) { w = imm16(); push(R.pc); R.pc = w; return cyc; }     /* CALL: the prefixes are behind us */
        push(x == 6 ? R.a << 8 | R.f : PAIR(x >> 1));
        return cyc;
    case 6: alu(x, imm8()); return cyc;
    default: push(R.pc); R.pc = op & 0x38; return cyc;
    }
}
