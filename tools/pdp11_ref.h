/* A reference PDP-11/40 in plain C, written from DEC's PDP-11/40 Processor Handbook (1972) and not from pdp11.asm.
   tools/pdp11_bench.c holds the ROM's PDP-11 to it, one instruction at a time.

   Every instruction of the 11/40 is here: the basic set, with MARK, RTT, SOB, SXT and XOR, and MUL, DIV, ASH and ASHC (the
   KE11-E option). What needs another option (floating point, memory management) is a code with no instruction, and traps
   through 10: so do MFPI, MTPI, MFPD and MTPD, which came with the memory management. SPL, MFPS, MTPS and MFPT are of
   other PDP-11s.

   Where the handbook leaves something open, this does what SIMH's 11/40 does, for that is what the ROM was measured against:
     - MOV R,(R)+ and the like, the same register twice: the destination's address is worked out first, and then the
       register is read. So what is stored is the register after it moved. (A source in MEMORY is read before that.)
     - JMP (R)+ and JSR R,(R)+ go to where the register pointed before it moved
     - DIV by 0 leaves the registers alone, and C, V and Z on, N off. A quotient that does not fit leaves them alone too:
       V on, C and Z off, N the sign of the true quotient. -2147483648 / -1 leaves only V on
     - ASH and ASHC to the left set V if the sign changed at any time on the way, C is the last bit out. By -32: all
       bits are the sign
     - MUL and DIV into an odd register, and ASHC: the low half is written last, so it is what stays
     - SBC and ADC set V only if C was on
     - After an odd address or one that is not there, the registers that the instruction had moved stay moved, and PC is
       after the last word that was taken
   One thing is open, and SIMH is not followed: the flags in the PS that such a trap pushes. Here they are what they were before
   the instruction (in SIMH a MOV has set them by then), and V MAY BE LOST: lost_v says that it may be either. The ROM
   keeps V as a note that needs the last source, and the new source may be there already
   And these are as this machine has them:
     - Memory is 0 to $DFFF. In the top 8K are device registers, from $FF00: those are the bench's business (dev_read,
       dev_write). Everything else there is not there, and traps through 4. Nothing can be run there
     - A pointer cannot lie in a device's register, as in MOV @(R1)+,R0 with R1 on one: it traps through 4
     - PS has its low byte only. T is kept but makes no trap. (SIMH's 11/40 has the memory management's mode bits)
     - The stack may go below 400 (octal) with no trap, and an odd SP is not caught
     - HALT stops, and ref_step says so */
#include <setjmp.h>

static uint8_t rmem[65536];
static struct { uint16_t r[8], ps; } R;
static struct { uint16_t at; uint8_t v, was; } wrote[70000];
static int nwrote;
static int lost_v;                      /* did the instruction trap through 4 halfway? Then V, in the PS pushed, may be either */
static int touched_dev;                 /* did the instruction read or write a device's register? */
static int touched_high;                /* did a push or pop, which is not checked, come above memory? */
static jmp_buf aborted;                 /* a trap through 4 in the middle of an instruction */
#define TOP 0xE000                      /* memory ends here */
#define REF_HALT (-1)
#define REF_WAIT (-2)

enum { PC_C = 1, PC_V = 2, PC_Z = 4, PC_N = 8 };

static int dev_there(unsigned at);      /* the bench says which registers there are */

static unsigned look(unsigned at, int size) {           /* what an instruction reads as its data */
    at &= 0xFFFF;
    if (size == 2 && at & 1) longjmp(aborted, 4);
    if (at >= TOP) {
        if (!dev_there(at)) longjmp(aborted, 4);
        touched_dev = 1;
    }
    return size == 2 ? rmem[at] | rmem[(at + 1) & 0xFFFF] << 8 : rmem[at];
}
static void store1(unsigned at, uint8_t v) {
    at &= 0xFFFF;
    wrote[nwrote].at = at; wrote[nwrote].was = rmem[at]; wrote[nwrote++].v = v;
    rmem[at] = v;
}
static void store(unsigned at, unsigned v, int size) {
    at &= 0xFFFF;
    if (size == 2 && at & 1) longjmp(aborted, 4);
    if (at >= TOP) {
        if (!dev_there(at)) longjmp(aborted, 4);
        touched_dev = 1;
    }
    store1(at, v);
    if (size == 2) store1(at + 1, v >> 8);
}
static unsigned pointer(unsigned at) {                  /* a word that is an address, or part of the instruction */
    at &= 0xFFFF;
    if (at & 1 || at >= TOP) longjmp(aborted, 4);
    return rmem[at] | rmem[at + 1] << 8;
}
static unsigned next_word(void) {
    unsigned v = pointer(R.r[7]);
    R.r[7] += 2;
    return v;
}
static void push(unsigned v) {
    R.r[6] -= 2;
    if (R.r[6] >= TOP - 1) touched_high = 1;
    store1(R.r[6], v); store1(R.r[6] + 1, v >> 8);
}
static unsigned pop(void) {
    unsigned at = R.r[6];
    if (at >= TOP - 1) touched_high = 1;
    R.r[6] += 2;
    return rmem[at] | rmem[(at + 1) & 0xFFFF] << 8;
}
static void ref_trap(unsigned vector) {
    unsigned pc = rmem[vector] | rmem[vector + 1] << 8, ps = rmem[vector + 2];
    push(R.ps); push(R.r[7]);
    R.r[7] = pc; R.ps = ps;
}

static unsigned good(unsigned at, int size) {           /* the address of a number: is there one? */
    at &= 0xFFFF;
    if ((size == 2 && at & 1) || (at >= TOP && !dev_there(at))) longjmp(aborted, 4);
    return at;
}

/* The address that six bits of an instruction name. Never called for a register itself (mode 0) */
static unsigned place_of(unsigned spec, int size) {
    unsigned n = spec & 7, at, step = size == 2 || n >= 6 ? 2 : 1;
    switch (spec >> 3) {
    case 1: return R.r[n];
    case 2: at = R.r[n]; R.r[n] += step; return at;
    case 3: at = R.r[n]; R.r[n] += 2; return pointer(at);
    case 4: return R.r[n] -= step;
    case 5: return pointer(R.r[n] -= 2);
    case 6: at = next_word(); return (at + R.r[n]) & 0xFFFF;
    default: at = next_word(); return pointer(at + R.r[n]);
    }
}
static unsigned address(unsigned spec, int size) { return good(place_of(spec, size), size); }
static unsigned get(unsigned spec, unsigned at, int size) {
    return spec < 8 ? size == 2 ? R.r[spec] : R.r[spec] & 255 : look(at, size);
}
static void set(unsigned spec, unsigned at, unsigned v, int size) {
    if (spec >= 8) store(at, v, size);
    else if (size == 2) R.r[spec] = v;
    else R.r[spec] = (R.r[spec] & 0xFF00) | (v & 255);
}
static void flags(int n, int z, int v, int c) {
    R.ps = (R.ps & ~15) | (n ? PC_N : 0) | (z ? PC_Z : 0) | (v ? PC_V : 0) | (c ? PC_C : 0);
}

/* The instructions with two operands: op is 1 to 6, as MOV CMP BIT BIC BIS ADD, and 7 is SUB */
static void two(unsigned op, unsigned src, unsigned dst, int size) {
    unsigned top = size == 2 ? 0x8000 : 0x80, all = size == 2 ? 0xFFFF : 0xFF;
    unsigned s = 0, d, r, at = 0, c = R.ps & PC_C;
    if (src >= 8) s = look(address(src, size), size);
    if (dst >= 8) at = address(dst, size);
    if (src < 8) s = R.r[src] & all;
    if (op == 1) {
        flags(s & top, !s, 0, c);
        if (dst < 8 && size == 1) R.r[dst] = s & 0x80 ? s | 0xFF00 : s;       /* MOVB into a register: the sign goes on */
        else set(dst, at, s, size);
        return;
    }
    d = get(dst, at, size);
    switch (op) {
    case 2: r = (s - d) & all; flags(r & top, !r, (s ^ d) & (s ^ r) & top, s < d); return;
    case 3: r = s & d; flags(r & top, !r, 0, c); return;
    case 4: r = d & ~s; flags(r & top, !r, 0, c); break;
    case 5: r = d | s; flags(r & top, !r, 0, c); break;
    case 6: r = (s + d) & all; flags(r & top, !r, ~(s ^ d) & (s ^ r) & top, s + d > all); break;
    default: r = (d - s) & all; flags(r & top, !r, (s ^ d) & (d ^ r) & top, d < s); break;
    }
    set(dst, at, r, size);
}

/* The instructions with one: which is bits 6 to 9, 0 to 13 octal */
static void one(unsigned which, unsigned dst, int size) {
    unsigned top = size == 2 ? 0x8000 : 0x80, all = size == 2 ? 0xFFFF : 0xFF;
    unsigned at = dst >= 8 ? address(dst, size) : 0, c = R.ps & PC_C, v = 0, d, r;
    d = which ? get(dst, at, size) : 0;
    switch (which) {
    case 0: r = 0; c = 0; break;                                        /* CLR */
    case 1: r = ~d & all; c = 1; break;                                 /* COM */
    case 2: r = (d + 1) & all; v = r == top; break;                     /* INC */
    case 3: r = (d - 1) & all; v = r == top - 1; break;                 /* DEC */
    case 4: r = -d & all; v = r == top; c = r != 0; break;              /* NEG */
    case 5: r = (d + c) & all; v = c && r == top; c = c && r == 0; break;       /* ADC */
    case 6: r = (d - c) & all; v = c && r == top - 1; c = c && r == all; break; /* SBC */
    case 7: r = d; c = 0; break;                                        /* TST */
    case 8: r = d >> 1 | (c ? top : 0); c = d & 1; v = !!(r & top) ^ c; break;  /* ROR */
    case 9: r = (d << 1 | c) & all; c = !!(d & top); v = !!(r & top) ^ c; break;        /* ROL */
    case 10: r = d >> 1 | (d & top); c = d & 1; v = !!(r & top) ^ c; break;     /* ASR */
    default: r = (d << 1) & all; c = !!(d & top); v = !!(r & top) ^ c; break;   /* ASL */
    }
    flags(r & top, !r, v, c);
    if (which != 7) set(dst, at, r, size);
}

/* MUL, DIV, ASH and ASHC: n is the register, src the other number */
static void eis(unsigned which, unsigned n, unsigned src) {
    int s = (int16_t)get(src, src >= 8 ? address(src, 2) : 0, 2);
    unsigned c = 0, v = 0;
    if (which == 0) {                                                   /* MUL */
        int p = (int16_t)R.r[n] * s;
        R.r[n] = p >> 16; R.r[n | 1] = p;
        flags(p < 0, !p, 0, p > 32767 || p < -32768);
    } else if (which == 1) {                                            /* DIV */
        int32_t d = (uint32_t)R.r[n] << 16 | R.r[n | 1];
        long long q;
        if (!s) { flags(0, 1, 1, 1); return; }
        if (d == INT32_MIN && s == -1) { flags(0, 0, 1, 0); return; }
        q = (long long)d / s;
        if (q > 32767 || q < -32768) { flags(q < 0, 0, 1, 0); return; }
        R.r[n] = q; R.r[n | 1] = d - q * s;
        flags(q < 0, !q, 0, 0);
    } else {                                                            /* ASH and ASHC: one bit at a time */
        int wide = which == 3, count = s & 63;
        uint32_t top = wide ? 0x80000000u : 0x8000, all = wide ? 0xFFFFFFFFu : 0xFFFF;
        uint32_t x = wide ? (uint32_t)R.r[n] << 16 | R.r[n | 1] : R.r[n], sign = x & top;
        if (count < 32)
            for (; count; count--) { c = !!(x & top); x = (x << 1) & all; if ((x & top) != sign) v = 1; }
        else
            for (count = 64 - count; count; count--) { c = x & 1; x = x >> 1 | sign; }
        if (wide) { R.r[n] = x >> 16; R.r[n | 1] = x; } else R.r[n] = x;
        flags(!!(x & top), !x, v, c);
    }
}

static int branch(unsigned op) {                        /* op: the branch's high byte. Does it jump? */
    int n = !!(R.ps & PC_N), z = !!(R.ps & PC_Z), v = !!(R.ps & PC_V), c = !!(R.ps & PC_C), yes;
    switch (op & 0x86) {
    case 0x00: yes = 0; break;                          /* (BR is $01: "not never") */
    case 0x02: yes = !z; break;
    case 0x04: yes = !(n ^ v); break;
    case 0x06: yes = !(z || (n ^ v)); break;
    case 0x80: yes = !n; break;
    case 0x82: yes = !(c || z); break;
    case 0x84: yes = !v; break;
    default: yes = !c; break;
    }
    return yes ^ (op & 1);
}

/* One instruction. 0, or the trap's vector if it trapped, or REF_HALT or REF_WAIT */
static int ref_step(void) {
    unsigned op, hi, lo, n, at;
    int size, trap;
    touched_dev = touched_high = lost_v = 0;                    /* (nwrote is for the bench to set to 0) */
    if ((trap = setjmp(aborted))) { lost_v = 1; ref_trap(trap); return trap; }
    op = next_word(); hi = op >> 8; lo = op & 255;
    size = op & 0x8000 ? 1 : 2;
    n = op >> 12 & 7;
    if (n && n != 7) {
        if (op >> 12 == 14) two(7, op >> 6 & 63, op & 63, 2);          /* SUB */
        else two(n, op >> 6 & 63, op & 63, size);
        return 0;
    }
    if (n == 7) {
        if (op & 0x8000) goto none;
        n = op >> 6 & 7;
        switch (op >> 9 & 7) {
        case 0: case 1: case 2: case 3: eis(op >> 9 & 7, n, op & 63); return 0;
        case 4: {                                                       /* XOR */
            unsigned d, dst = op & 63;
            at = dst >= 8 ? address(dst, 2) : 0;
            d = get(dst, at, 2) ^ R.r[n];
            flags(d & 0x8000, !d, 0, R.ps & PC_C);
            set(dst, at, d, 2);
            return 0;
        }
        case 7: if (--R.r[n]) R.r[7] -= (op & 63) * 2; return 0;       /* SOB */
        }
        goto none;
    }
    if (hi == 0x88) { ref_trap(030); return 030; }                      /* EMT */
    if (hi == 0x89) { ref_trap(034); return 034; }                      /* TRAP */
    if ((hi & 0x7F) < 8 && hi) {                                        /* the branches */
        if (branch(hi)) R.r[7] += 2 * (int8_t)lo;
        return 0;
    }
    if (hi == 8 || hi == 9) {                                           /* JSR */
        if ((op & 63) < 8) longjmp(aborted, 4);
        at = place_of(op & 63, 2);
        n = op >> 6 & 7;
        R.r[6] -= 2;
        { unsigned v = R.r[n]; R.r[6] += 2; push(v); }
        R.r[n] = R.r[7]; R.r[7] = at;
        return 0;
    }
    if ((hi & 0x7F) >= 0x0A && (hi & 0x7F) <= 0x0C) { one((op >> 6) - 050 & 15, op & 63, size); return 0; }
    if (hi == 0x0D && lo < 0x40) {                                      /* MARK */
        R.r[6] = R.r[7] + 2 * lo; R.r[7] = R.r[5]; R.r[5] = pop();
        return 0;
    }
    if (hi == 0x0D && lo >= 0xC0) {                                     /* SXT */
        at = (op & 63) >= 8 ? address(op & 63, 2) : 0;
        n = R.ps & PC_N;
        flags(n, !n, 0, R.ps & PC_C);
        set(op & 63, at, n ? 0xFFFF : 0, 2);
        return 0;
    }
    if (hi) goto none;
    if (lo >= 0xC0) {                                                   /* SWAB */
        unsigned d;
        at = (op & 63) >= 8 ? address(op & 63, 2) : 0;
        d = get(op & 63, at, 2);
        d = (d >> 8 | d << 8) & 0xFFFF;
        flags(d & 0x80, !(d & 255), 0, 0);
        set(op & 63, at, d, 2);
        return 0;
    }
    if (lo >= 0xA0) {                                                   /* CLC ... SCC */
        if (lo & 16) R.ps |= lo & 15; else R.ps &= ~(lo & 15);
        return 0;
    }
    if (lo >= 0x40 && lo < 0x80) {                                      /* JMP */
        if (lo < 0x48) longjmp(aborted, 4);
        R.r[7] = place_of(lo & 63, 2);
        return 0;
    }
    if (lo >= 0x80 && lo < 0x88) {                                      /* RTS */
        n = lo & 7;
        R.r[7] = R.r[n];
        at = pop();
        R.r[n] = at;
        return 0;
    }
    switch (lo) {
    case 0: return REF_HALT;
    case 1: return REF_WAIT;
    case 2: case 6: { unsigned pc = pop(); R.ps = pop() & 255; R.r[7] = pc; return 0; }        /* RTI, RTT */
    case 3: ref_trap(014); return 014;                                  /* BPT */
    case 4: ref_trap(020); return 020;                                  /* IOT */
    case 5: return 0;                                                   /* RESET: the devices are the bench's */
    }
none:
    ref_trap(010);
    return 010;
}
