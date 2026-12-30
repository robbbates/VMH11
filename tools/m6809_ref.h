/* A reference 6809 in plain C, written from Motorola's MC6809-MC6809E Microprocessor Programming Manual (1981) and not
   from 6809.asm. tools/m6809_bench.c holds the ROM's 6809 to it, one instruction at a time.

   Every documented instruction and addressing mode is here. Where the manual says a result is undefined, this machine
   has one answer, and the ROM has the same:
     - H is changed only by ADDA, ADDB, ADCA and ADCB. The instructions whose H the manual calls undefined (NEG, the
       shifts, SUB, SBC, CMP) leave it as it was
     - DAA clears V
     - TFR and EXG between sizes: an 8-bit register read as 16 bits is $FF:A or $FF:B, or CC:CC or DP:DP; a 16-bit
       register written into 8 bits gives its low byte. A register code the manual leaves undefined reads as $FFFF
       and takes nothing written to it. (That is what a real 6809 does.)
   And three things are as this machine has them, since it has no interrupts:
     - SYNC goes on to the next instruction, as if a masked interrupt had come
     - CWAI does its AND, sets E and stacks everything, then goes on as if an interrupt had come whose handler was
       only RTI: the registers are back as they were, with CC's E set
     - A code the manual leaves unused, an unused second byte after $10 or $11, and an unused postbyte, stop the
       machine: ref_step returns BAD and changes nothing */

static uint8_t rmem[65536];
static struct { uint8_t a, b, dp, cc; uint16_t x, y, u, s, pc; } R;
static struct { uint16_t at; uint8_t v, was; } wrote[65536 + 8];
static int nwrote;
/* Was anything read or written from keep_from up to keep_to? (Nothing is kept out unless they are set: the bench keeps the
   instructions it makes up out of the ROM's own RAM) */
static unsigned keep_from = 0x10000, keep_to = 0x10000;
static int strayed;

#define CE 0x80
#define CF 0x40
#define CH 0x20
#define CI 0x10
#define CN 0x08
#define CZ 0x04
#define CV 0x02
#define CC_ 0x01
#define BAD (-1)

/* The manual's cycles for each first byte (Appendix C). Indexed modes add what the postbyte costs; PSHS and PULS
   add one a byte; a taken long branch one more. 0 is a code with no instruction */
static const uint8_t cycles[256] = {
    6, 0, 0, 6, 6, 0, 6, 6, 6, 6, 6, 0, 6, 6, 3, 6,
    0, 0, 2, 4, 0, 0, 5, 9, 0, 2, 3, 0, 3, 2, 8, 6,
    3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3,
    4, 4, 4, 4, 5, 5, 5, 5, 0, 5, 3, 6, 20, 11, 0, 19,
    2, 0, 0, 2, 2, 0, 2, 2, 2, 2, 2, 0, 2, 2, 0, 2,
    2, 0, 0, 2, 2, 0, 2, 2, 2, 2, 2, 0, 2, 2, 0, 2,
    6, 0, 0, 6, 6, 0, 6, 6, 6, 6, 6, 0, 6, 6, 3, 6,
    7, 0, 0, 7, 7, 0, 7, 7, 7, 7, 7, 0, 7, 7, 4, 7,
    2, 2, 2, 4, 2, 2, 2, 0, 2, 2, 2, 2, 4, 7, 3, 0,
    4, 4, 4, 6, 4, 4, 4, 4, 4, 4, 4, 4, 6, 7, 5, 5,
    4, 4, 4, 6, 4, 4, 4, 4, 4, 4, 4, 4, 6, 7, 5, 5,
    5, 5, 5, 7, 5, 5, 5, 5, 5, 5, 5, 5, 7, 8, 6, 6,
    2, 2, 2, 4, 2, 2, 2, 0, 2, 2, 2, 2, 3, 0, 3, 0,
    4, 4, 4, 6, 4, 4, 4, 4, 4, 4, 4, 4, 5, 5, 5, 5,
    4, 4, 4, 6, 4, 4, 4, 4, 4, 4, 4, 4, 5, 5, 5, 5,
    5, 5, 5, 7, 5, 5, 5, 5, 5, 5, 5, 5, 6, 6, 6, 6 };

static uint8_t rd(uint16_t at) { if (at >= keep_from && at < keep_to) strayed = 1; return rmem[at]; }
static void wr(uint16_t at, uint8_t v) {
    if (at >= keep_from && at < keep_to) strayed = 1;
    wrote[nwrote].at = at; wrote[nwrote].was = rmem[at]; wrote[nwrote].v = v;
    if (nwrote < 65536) nwrote++;
    rmem[at] = v;
}
/* The 6809 keeps 16-bit numbers high byte first */
static uint16_t rd16(uint16_t at) { uint8_t hi = rd(at); return hi << 8 | rd((uint16_t)(at + 1)); }
static void wr16(uint16_t at, uint16_t v) { wr(at, v >> 8); wr((uint16_t)(at + 1), v); }
static uint8_t imm8(void) { return rd(R.pc++); }
static uint16_t imm16(void) { uint16_t v = rd16(R.pc); R.pc += 2; return v; }
static uint16_t D(void) { return R.a << 8 | R.b; }
static void setD(uint16_t v) { R.a = v >> 8; R.b = v; }

/* The stacks: a push puts the byte below the pointer */
static void push8(uint16_t *sp, uint8_t v) { wr(--*sp, v); }
static void push16(uint16_t *sp, uint16_t v) { push8(sp, v); push8(sp, v >> 8); }
static uint8_t pull8(uint16_t *sp) { return rd((*sp)++); }
static uint16_t pull16(uint16_t *sp) { uint8_t hi = pull8(sp); return hi << 8 | pull8(sp); }

/* Setting the flags. nz8 and nz16 set N and Z from a result and clear V; each caller then sets V and C as the manual
   says */
static void setcc(uint8_t mask, uint8_t bits) { R.cc = (R.cc & ~mask) | (bits & mask); }
static void nz8(uint8_t r) { setcc(CN | CZ | CV, (r & 0x80 ? CN : 0) | (r ? 0 : CZ)); }
static void nz16(uint16_t r) { setcc(CN | CZ | CV, (r & 0x8000 ? CN : 0) | (r ? 0 : CZ)); }

/* Sums, with the overflow worked out with whole numbers that have a sign, and not with bits */
static uint8_t add8(uint8_t x, uint8_t y, int cin, int half) {
    int u = x + y + cin, s = (int8_t)x + (int8_t)y + cin;
    nz8(u);
    setcc(CV | CC_, (s < -128 || s > 127 ? CV : 0) | (u > 255 ? CC_ : 0));
    if (half) setcc(CH, (x & 15) + (y & 15) + cin > 15 ? CH : 0);
    return u;
}
static uint8_t sub8(uint8_t x, uint8_t y, int cin) {         /* x - y - cin; C is the borrow */
    int u = x - y - cin, s = (int8_t)x - (int8_t)y - cin;
    nz8(u);
    setcc(CV | CC_, (s < -128 || s > 127 ? CV : 0) | (u < 0 ? CC_ : 0));
    return u;
}
static uint16_t add16(uint16_t x, uint16_t y) {
    long u = (long)x + y, s = (long)(int16_t)x + (int16_t)y;
    nz16(u);
    setcc(CV | CC_, (s < -32768 || s > 32767 ? CV : 0) | (u > 65535 ? CC_ : 0));
    return u;
}
static uint16_t sub16(uint16_t x, uint16_t y) {
    long u = (long)x - y, s = (long)(int16_t)x - (int16_t)y;
    nz16(u);
    setcc(CV | CC_, (s < -32768 || s > 32767 ? CV : 0) | (u < 0 ? CC_ : 0));
    return u;
}

/* The instructions that change one byte in place: the low four bits of $00-$0F, $40-$7F */
static int rmw(int k, uint8_t *v) {                          /* returns 0 for a code with nothing */
    uint8_t m = *v, c = R.cc & CC_;
    switch (k) {
    case 0x0: *v = sub8(0, m, 0); break;                                                    /* NEG */
    case 0x3: *v = ~m; nz8(*v); setcc(CC_, CC_); break;                                     /* COM */
    case 0x4: *v = m >> 1; setcc(CN | CZ | CC_, (*v ? 0 : CZ) | (m & 1)); break;            /* LSR */
    case 0x6: *v = m >> 1 | c << 7; setcc(CN | CZ | CC_, (*v & 0x80 ? CN : 0) | (*v ? 0 : CZ) | (m & 1)); break;
    case 0x7: *v = (m >> 1) | (m & 0x80); setcc(CN | CZ | CC_, (*v & 0x80 ? CN : 0) | (*v ? 0 : CZ) | (m & 1)); break;
    case 0x8: *v = m << 1; nz8(*v); setcc(CV | CC_, ((m ^ m << 1) & 0x80 ? CV : 0) | m >> 7); break;     /* ASL */
    case 0x9: *v = m << 1 | c; nz8(*v); setcc(CV | CC_, ((m ^ m << 1) & 0x80 ? CV : 0) | m >> 7); break; /* ROL */
    case 0xA: *v = m - 1; nz8(*v); setcc(CV, m == 0x80 ? CV : 0); break;                    /* DEC */
    case 0xC: *v = m + 1; nz8(*v); setcc(CV, m == 0x7F ? CV : 0); break;                    /* INC */
    case 0xD: nz8(m); break;                                                                /* TST */
    case 0xF: *v = 0; setcc(CN | CZ | CV | CC_, CZ); break;                                 /* CLR */
    default: return 0;
    }
    return 1;
}

/* The indexed modes. Returns the address, and adds what the postbyte costs to *cyc; sets *bad for a postbyte the
   manual leaves unused */
static uint16_t *idxreg(int rr) {
    uint16_t *const r[4] = { &R.x, &R.y, &R.u, &R.s };
    return r[rr];
}
static uint16_t indexed(int *cyc, int *bad) {
    uint8_t pb = imm8();
    uint16_t *r = idxreg(pb >> 5 & 3), ea;
    int ind = pb & 0x10;
    if (!(pb & 0x80)) {                                          /* a 5-bit offset with a sign */
        *cyc += 1;
        return *r + ((pb & 0x10) ? (pb & 0x1F) - 32 : pb & 0x1F);
    }
    switch (pb & 0x0F) {
    case 0x0: if (ind) { *bad = 1; return 0; } ea = (*r)++; *cyc += 2; break;              /* ,R+ */
    case 0x1: ea = *r; *r += 2; *cyc += 3; break;                                          /* ,R++ */
    case 0x2: if (ind) { *bad = 1; return 0; } ea = --*r; *cyc += 2; break;                /* ,-R */
    case 0x3: *r -= 2; ea = *r; *cyc += 3; break;                                          /* ,--R */
    case 0x4: ea = *r; break;                                                              /* ,R */
    case 0x5: ea = *r + (int8_t)R.b; *cyc += 1; break;                                     /* B,R */
    case 0x6: ea = *r + (int8_t)R.a; *cyc += 1; break;                                     /* A,R */
    case 0x8: ea = *r + (int8_t)imm8(); *cyc += 1; break;                                  /* n8,R */
    case 0x9: ea = *r + imm16(); *cyc += 4; break;                                         /* n16,R */
    case 0xB: ea = *r + D(); *cyc += 4; break;                                             /* D,R */
    case 0xC: ea = (int8_t)imm8(); ea += R.pc; *cyc += 1; break;                           /* n8,PC */
    case 0xD: ea = imm16(); ea += R.pc; *cyc += 5; break;                                  /* n16,PC */
    case 0xF: if (!ind) { *bad = 1; return 0; } ea = imm16(); *cyc += 2; break;            /* [n16]: 5 with the 3 */
    default: *bad = 1; return 0;
    }
    if (ind) { ea = rd16(ea); *cyc += 3; }
    return ea;
}

/* The address of the operand of the codes whose bits 5 and 4 say the mode: 01 direct, 10 indexed, 11 extended.
   Immediate (00) is done by each caller, since it may be one byte or two */
static uint16_t address(uint8_t op, int *cyc, int *bad) {
    switch (op >> 4 & 3) {
    case 1: return R.dp << 8 | imm8();
    case 2: return indexed(cyc, bad);
    default: return imm16();
    }
}

static int cond(int n) {                                         /* the branches' conditions, $x0-$xF of $20-$2F */
    int c = R.cc & CC_, z = !!(R.cc & CZ), v = !!(R.cc & CV), nn = !!(R.cc & CN), t;
    switch (n >> 1) {
    case 0: t = 1; break;                                        /* BRA, BRN */
    case 1: t = !(c || z); break;                                /* BHI, BLS */
    case 2: t = !c; break;                                       /* BCC, BCS */
    case 3: t = !z; break;                                       /* BNE, BEQ */
    case 4: t = !v; break;                                       /* BVC, BVS */
    case 5: t = !nn; break;                                      /* BPL, BMI */
    case 6: t = nn == v; break;                                  /* BGE, BLT */
    default: t = !z && nn == v; break;                           /* BGT, BLE */
    }
    return n & 1 ? !t : t;
}

/* TFR and EXG: a register by its code */
static uint16_t getr(int n) {
    switch (n) {
    case 0: return D(); case 1: return R.x; case 2: return R.y; case 3: return R.u; case 4: return R.s; case 5: return R.pc;
    case 8: return 0xFF00 | R.a; case 9: return 0xFF00 | R.b; case 10: return R.cc << 8 | R.cc; case 11: return R.dp << 8 | R.dp;
    default: return 0xFFFF;
    }
}
static void setr(int n, uint16_t v) {
    switch (n) {
    case 0: setD(v); break; case 1: R.x = v; break; case 2: R.y = v; break; case 3: R.u = v; break;
    case 4: R.s = v; break; case 5: R.pc = v; break;
    case 8: R.a = v; break; case 9: R.b = v; break; case 10: R.cc = v; break; case 11: R.dp = v; break;
    }
}

/* PSHS, PSHU, PULS and PULU. other is the stack pointer that is pushed in the place of the one in use */
static int pushes(uint16_t *sp, uint16_t other, uint8_t m) {
    int n = 0;
    if (m & 0x80) { push16(sp, R.pc); n += 2; }
    if (m & 0x40) { push16(sp, other); n += 2; }
    if (m & 0x20) { push16(sp, R.y); n += 2; }
    if (m & 0x10) { push16(sp, R.x); n += 2; }
    if (m & 0x08) { push8(sp, R.dp); n++; }
    if (m & 0x04) { push8(sp, R.b); n++; }
    if (m & 0x02) { push8(sp, R.a); n++; }
    if (m & 0x01) { push8(sp, R.cc); n++; }
    return n;
}
static int pulls(uint16_t *sp, uint16_t *other, uint8_t m) {
    int n = 0;
    if (m & 0x01) { R.cc = pull8(sp); n++; }
    if (m & 0x02) { R.a = pull8(sp); n++; }
    if (m & 0x04) { R.b = pull8(sp); n++; }
    if (m & 0x08) { R.dp = pull8(sp); n++; }
    if (m & 0x10) { R.x = pull16(sp); n += 2; }
    if (m & 0x20) { R.y = pull16(sp); n += 2; }
    if (m & 0x40) { *other = pull16(sp); n += 2; }
    if (m & 0x80) { R.pc = pull16(sp); n += 2; }
    return n;
}
static void stack_all(void) { R.cc |= CE; pushes(&R.s, R.u, 0xFF); }

/* $10 and $11: the second byte is op. Returns the cycles, or BAD */
static int step_long(int page, uint8_t op) {
    int cyc = cycles[op] + 1, bad = 0;
    uint16_t ea, v, w;
    if (page == 2 && op >= 0x21 && op <= 0x2F) {                 /* the long branches; $1020 is no instruction */
        w = imm16();
        if (cond(op & 15)) { R.pc += w; cyc = 6; } else cyc = 5;
        return cyc;
    }
    if (op == 0x3F) {                                            /* SWI2 and SWI3: I and F as they were */
        stack_all();
        R.pc = rd16(page == 2 ? 0xFFF4 : 0xFFF2);
        return 20;
    }
    int lo = op & 0x0F, mode = op >> 4 & 3, b = op & 0x40;
    if (op < 0x80) return BAD;
    if (!b && (lo == 0x3 || lo == 0xC)) {                        /* CMPD, CMPY on page 2; CMPU, CMPS on page 3 */
        v = mode == 0 ? imm16() : rd16(address(op, &cyc, &bad));
        if (bad) return BAD;
        w = page == 2 ? (lo == 3 ? D() : R.y) : (lo == 3 ? R.u : R.s);
        sub16(w, v);
        return cyc;
    }
    if (page != 2) return BAD;
    if (lo == 0xE) {                                             /* LDY ($8E-$BE), LDS ($CE-$FE) */
        v = mode == 0 ? imm16() : rd16(address(op, &cyc, &bad));
        if (bad) return BAD;
        if (b) R.s = v; else R.y = v;
        nz16(v);
        return cyc;
    }
    if (lo == 0xF && mode != 0) {                                /* STY, STS */
        ea = address(op, &cyc, &bad);
        if (bad) return BAD;
        v = b ? R.s : R.y;
        wr16(ea, v); nz16(v);
        return cyc;
    }
    return BAD;
}

/* One instruction. Returns its cycles, or BAD for a code with no instruction (and then nothing is changed) */
static int ref_step(void) {
    uint16_t pc0 = R.pc;
    uint8_t op = imm8(), v, t;
    int cyc = cycles[op], bad = 0, n;
    uint16_t ea, w;
    nwrote = 0;
    if (op == 0x10 || op == 0x11) {
        n = step_long(op == 0x10 ? 2 : 3, imm8());
        if (n == BAD) goto bad;
        return n;
    }
    if (op < 0x10 || (op >= 0x40 && op < 0x80)) {               /* the instructions on one byte */
        int k = op & 0x0F;
        if (k == 0xE) {                                          /* JMP */
            if (op < 0x40 || op >= 0x60) ea = op < 0x10 ? (uint16_t)(R.dp << 8 | imm8()) : op >= 0x70 ? imm16() : indexed(&cyc, &bad);
            else goto bad;
            if (bad) goto bad;
            R.pc = ea;
            return cyc;
        }
        if (op >= 0x40 && op < 0x60) {
            uint8_t *r = op < 0x50 ? &R.a : &R.b;
            if (!rmw(k, r)) goto bad;
            return cyc;
        }
        ea = op < 0x10 ? (uint16_t)(R.dp << 8 | imm8()) : op >= 0x70 ? imm16() : indexed(&cyc, &bad);
        if (bad) goto bad;
        v = rd(ea);
        if (!rmw(k, &v)) goto bad;
        if (k != 0xD) wr(ea, v);
        return cyc;
    }
    if (op >= 0x20 && op < 0x30) {                               /* the short branches */
        v = imm8();
        if (cond(op & 15)) R.pc += (int8_t)v;
        return cyc;
    }
    if (op >= 0x80) {
        int lo = op & 0x0F, mode = op >> 4 & 3, isb = op & 0x40;
        uint8_t *acc = isb ? &R.b : &R.a;
        int wide = lo == 0x3 || lo >= 0xC;                       /* the 16-bit ones, and BSR and JSR */
        if (op == 0x8D) {                                        /* BSR */
            v = imm8(); push16(&R.s, R.pc); R.pc += (int8_t)v;
            return cyc;
        }
        if (mode == 0 && (lo == 0x7 || lo == 0xD || lo == 0xF)) goto bad;      /* nothing is stored to an immediate */
        if (lo == 0xD && !isb) {                                 /* JSR */
            ea = address(op, &cyc, &bad); if (bad) goto bad;
            push16(&R.s, R.pc); R.pc = ea;
            return cyc;
        }
        if (lo == 0x7 || lo == 0xD || lo == 0xF) {               /* the stores */
            ea = address(op, &cyc, &bad); if (bad) goto bad;
            if (lo == 0x7) { wr(ea, *acc); nz8(*acc); return cyc; }
            w = lo == 0xD ? D() : isb ? R.u : R.x;
            wr16(ea, w); nz16(w);
            return cyc;
        }
        if (wide) {
            uint16_t m16 = mode == 0 ? imm16() : rd16(address(op, &cyc, &bad));
            if (bad) goto bad;
            switch (lo) {
            case 0x3: setD(isb ? add16(D(), m16) : sub16(D(), m16)); break;    /* ADDD, SUBD */
            case 0xC: if (isb) { setD(m16); nz16(m16); } else sub16(R.x, m16); break;  /* LDD, CMPX */
            case 0xE: if (isb) R.u = m16; else R.x = m16; nz16(m16); break;    /* LDU, LDX */
            }
            return cyc;
        }
        v = mode == 0 ? imm8() : rd(address(op, &cyc, &bad));
        if (bad) goto bad;
        switch (lo) {
        case 0x0: *acc = sub8(*acc, v, 0); break;                                /* SUB */
        case 0x1: sub8(*acc, v, 0); break;                                       /* CMP */
        case 0x2: *acc = sub8(*acc, v, R.cc & CC_); break;                       /* SBC */
        case 0x4: *acc &= v; nz8(*acc); break;                                   /* AND */
        case 0x5: nz8(*acc & v); break;                                          /* BIT */
        case 0x6: *acc = v; nz8(v); break;                                       /* LD */
        case 0x8: *acc ^= v; nz8(*acc); break;                                   /* EOR */
        case 0x9: *acc = add8(*acc, v, R.cc & CC_, 1); break;                    /* ADC */
        case 0xA: *acc |= v; nz8(*acc); break;                                   /* OR */
        case 0xB: *acc = add8(*acc, v, 0, 1); break;                             /* ADD */
        }
        return cyc;
    }
    switch (op) {                                                /* $12-$1F, $30-$3F */
    case 0x12: return cyc;                                       /* NOP */
    case 0x13: return cyc;                                       /* SYNC: no interrupt will come */
    case 0x16: w = imm16(); R.pc += w; return cyc;               /* LBRA */
    case 0x17: w = imm16(); push16(&R.s, R.pc); R.pc += w; return cyc;   /* LBSR */
    case 0x19: {                                                 /* DAA */
        uint8_t lsn = R.a & 15, msn = R.a >> 4, cf = 0;
        int c = R.cc & CC_;
        if ((R.cc & CH) || lsn > 9) cf |= 0x06;
        if (c || msn > 9 || (msn > 8 && lsn > 9)) cf |= 0x60;
        w = R.a + cf;
        R.a = w;
        nz8(R.a);
        setcc(CC_, (c || w > 255) ? CC_ : 0);
        return cyc;
    }
    case 0x1A: R.cc |= imm8(); return cyc;                       /* ORCC */
    case 0x1C: R.cc &= imm8(); return cyc;                       /* ANDCC */
    case 0x1D: t = R.cc & CV; R.a = R.b & 0x80 ? 0xFF : 0; nz16(D()); R.cc |= t; return cyc;     /* SEX: V as it was */
    case 0x1E: v = imm8(); w = getr(v >> 4); setr(v >> 4, getr(v & 15)); setr(v & 15, w); return cyc;   /* EXG */
    case 0x1F: v = imm8(); setr(v & 15, getr(v >> 4)); return cyc;               /* TFR */
    case 0x30: case 0x31:                                        /* LEAX, LEAY: Z only */
        ea = indexed(&cyc, &bad); if (bad) goto bad;
        if (op == 0x30) R.x = ea; else R.y = ea;
        setcc(CZ, ea ? 0 : CZ);
        return cyc;
    case 0x32: case 0x33:                                        /* LEAS, LEAU: no flags */
        ea = indexed(&cyc, &bad); if (bad) goto bad;
        if (op == 0x32) R.s = ea; else R.u = ea;
        return cyc;
    case 0x34: return cyc + pushes(&R.s, R.u, imm8());           /* PSHS */
    case 0x35: return cyc + pulls(&R.s, &R.u, imm8());           /* PULS */
    case 0x36: return cyc + pushes(&R.u, R.s, imm8());           /* PSHU */
    case 0x37: return cyc + pulls(&R.u, &R.s, imm8());           /* PULU */
    case 0x39: R.pc = pull16(&R.s); return cyc;                  /* RTS */
    case 0x3A: R.x += R.b; return cyc;                           /* ABX */
    case 0x3B:                                                   /* RTI */
        R.cc = pull8(&R.s);
        if (R.cc & CE) { pulls(&R.s, &R.u, 0xFE); return 15; }
        R.pc = pull16(&R.s);
        return 6;
    case 0x3C:                                                   /* CWAI */
        R.cc &= imm8();
        stack_all();
        R.s += 12;                                               /* the handler that is only RTI */
        return cyc;
    case 0x3D:                                                   /* MUL */
        w = R.a * R.b; setD(w);
        setcc(CZ | CC_, (w ? 0 : CZ) | (w & 0x80 ? CC_ : 0));
        return cyc;
    case 0x3F: stack_all(); R.cc |= CI | CF; R.pc = rd16(0xFFFA); return cyc;     /* SWI */
    }
bad:
    for (n = nwrote; n-- > 0;) rmem[wrote[n].at] = wrote[n].was;  /* a bad postbyte may have moved R first */
    nwrote = 0;
    R.pc = pc0;
    return BAD;
}
