/* What the loader does with each of a program's instructions: it writes four other bytes in its place, which banks/computers/riscv/riscv.asm can run. The first is the place of the
   routine, and the three others are what stands above that routine in the source. The ROM's own is banks/computers/riscv/load.asm, and it is held to this one. A byte that
   the routine does not look at is __ here: the ROM leaves there what it happens to have.

   routine(NAME) gives the place of a routine, by its label. Everything here is for one instruction w at the address pc. */
static int routine(const char *name);

static const char *load_name;                   /* the routine that was picked, for the counts */
static uint8_t load_used[4];                    /* does the routine look at this byte? */
#define __ 0xBAD
#define OUT(NAME, A, B, C) do { static int p = -1; if (p < 0) p = routine(#NAME); load_name = #NAME; \
        unsigned q[4] = { p, (A) == __ ? __ : (A) & 255, (B) == __ ? __ : (B) & 255, (C) == __ ? __ : (C) & 255 }; \
        for (int k = 0; k < 4; k++) { out[k] = q[k]; load_used[k] = q[k] != __; } return; } while (0)
#define ISX 0x20                                /* x0's address, and the other registers' after it */

static void load_one(uint32_t w, unsigned pc, uint8_t out[4]) {
    unsigned op = w & 127, rd = w >> 7 & 31, f = w >> 12 & 7, r1 = w >> 15 & 31, r2 = w >> 20 & 31, top = w >> 25;
    unsigned D = ISX + rd, A = ISX + r1, B = ISX + r2, n = r2;
    int32_t i = (int32_t)w >> 20;
    unsigned i_hi = (i >> 9 & 7) << 5, i_8 = (i >> 8 & 1) << 7;                 /* a 12-bit number's upper four bits, for above the registers */
#define BIG(NAME, THIRD) OUT(NAME, r1 | i_hi, i, (THIRD) | i_8)                 /* see GETBIG */

    if (rd == 0 && (op == 0x37 || op == 0x17 || (op == 0x13 && f != 1 && f != 5))) OUT(NOP, __, __, __);
    switch (op) {
    case 0x37: {
        if (w >> 16 == 0) OUT(LI, D, 0, w >> 8 & 0xF0);
        if (w & 0x1000) OUT(LUI1, rd | (w >> 8 & 0xE0), w >> 16, w >> 24); else OUT(LUI0, rd | (w >> 8 & 0xE0), w >> 16, w >> 24);
    }
    case 0x17: {
        uint32_t v = pc + (w & 0xFFFFF000);
        if (v >> 16 == 0) OUT(LI, D, v, v >> 8);
        if (v & 0x1000) OUT(AUI1, rd | (v >> 8 & 0xE0), v >> 16, v >> 24); else OUT(AUI0, rd | (v >> 8 & 0xE0), v >> 16, v >> 24);
    }
    case 0x6F: {
        unsigned to = pc + (((int32_t)w >> 31 << 20) | (w & 0xFF000) | (w >> 20 & 1) << 11 | (w >> 21 & 1023) << 1);
        if (rd == 0) OUT(J, to, to >> 8, __);
        if (rd == 1) OUT(CALLR, to, to >> 8, pc + 4);
        OUT(JALR3, D, to, to >> 8);
    }
    case 0x67:
        if (i == 0 && rd == 0 && r1 == 1) OUT(RETR, __, __, __);
        if (i == 0 && rd == 0) OUT(JR, A, __, __);
        if (i == 0 && rd == 1) OUT(CALLRS, A, __, __);
        BIG(JALRN, rd);
    case 0x63: {
        unsigned to = pc + (((int32_t)w >> 31 << 12) | (w >> 7 & 1) << 11 | (w >> 25 & 63) << 5 | (w >> 8 & 15) << 1);
        int near = to >> 8 == pc >> 8;
        if (f == 2 || f == 3) OUT(ILL, __, __, __);
        if (r2 == 0 && near) switch (f) {
            case 0: OUT(BEQZ, A, __, to);  case 1: OUT(BNEZ, A, __, to);  case 4: OUT(BLTZ, A, __, to);  case 5: OUT(BGEZ, A, __, to);
        }
        if (r2 == 0) switch (f) {
            case 0: OUT(BEQZF, A, to, to >> 8);  case 1: OUT(BNEZF, A, to, to >> 8);  case 4: OUT(BLTZF, A, to, to >> 8);  case 5: OUT(BGEZF, A, to, to >> 8);
        }
        if (near) switch (f) {
            case 0: OUT(BEQ, A, B, to);  case 1: OUT(BNE, A, B, to);  case 4: OUT(BLT, A, B, to);
            case 5: OUT(BGE, A, B, to);  case 6: OUT(BLTU, A, B, to); case 7: OUT(BGEU, A, B, to);
        }
        unsigned h = to >> 8, a = r1 | (h & 0xE0), b = r2 | (h & 0x1C) << 3, c = (to & 0xFC) | (h & 3);     /* see GETABF */
        switch (f) {
            case 0: OUT(BEQF, a, b, c);  case 1: OUT(BNEF, a, b, c);  case 4: OUT(BLTF, a, b, c);
            case 5: OUT(BGEF, a, b, c);  case 6: OUT(BLTUF, a, b, c); case 7: OUT(BGEUF, a, b, c);
        }
    }
    case 0x03: {
        int small = i >= 0 && i < 256, minus = i < 0 && i >= -256;
        if (rd == 0) OUT(NOP, __, __, __);                                      /* (a load that nobody wants. Its address is not looked at) */
        if (f == 3 || f > 5) OUT(ILL, __, __, __);
        if (small) switch (f) {
            case 0: OUT(LBP, A, i, D);  case 1: OUT(LHP, A, i, D);  case 2: OUT(LWP, A, i, D);  case 4: OUT(LBUP, A, i, D);  case 5: OUT(LHUP, A, i, D);
        }
        if (minus && f == 2) OUT(LWM, A, i, D);
        if (minus && f == 4) OUT(LBUM, A, i, D);
        switch (f) { case 0: BIG(LBN, rd);  case 1: BIG(LHN, rd);  case 2: BIG(LWN, rd);  case 4: BIG(LBUN, rd);  case 5: BIG(LHUN, rd); }
    }
    case 0x23: {
        i = ((int32_t)w >> 25 << 5) | rd; i_hi = (i >> 9 & 7) << 5; i_8 = (i >> 8 & 1) << 7;
        int small = i >= 0 && i < 256, minus = i < 0 && i >= -256;
        if (small) switch (f) { case 0: OUT(SBP, A, i, B);  case 1: OUT(SHP, A, i, B);  case 2: OUT(SWP, A, i, B); }
        if (minus) switch (f) { case 0: OUT(SBM, A, i, B);  case 2: OUT(SWM, A, i, B); }
        switch (f) { case 0: BIG(SBN, r2);  case 1: BIG(SHN, r2);  case 2: BIG(SWN, r2); }
        OUT(ILL, __, __, __);
    }
    case 0x13: {
        int small = i >= 0 && i < 256, same = rd == r1;
        if (f == 1 || f == 5) {
            if (rd == 0) OUT(NOP, __, __, __);
            if (n == 0) { if (same) OUT(NOP, __, __, __); else OUT(MV, D, A, __); }
            if (f == 1) {
                if (same && n == 1) OUT(SL1S, D, __, __);
                if (same && n == 2) OUT(SL2S, D, __, __);
                switch (n) { case 1: OUT(SL1, D, A, __);  case 2: OUT(SL2, D, A, __);  case 3: OUT(SL3, D, A, __);  case 4: OUT(SL4, D, A, __);
                             case 8: OUT(SL8, D, A, __);  case 16: OUT(SL16, D, A, __);  case 24: OUT(SL24, D, A, __); }
                OUT(SLLI, A, i, D);
            }
            if (top == 0) {
                switch (n) { case 1: OUT(SR1, D, A, __);  case 2: OUT(SR2, D, A, __);  case 3: OUT(SR3, D, A, __);  case 4: OUT(SR4, D, A, __);
                             case 8: OUT(SR8, D, A, __);  case 16: OUT(SR16, D, A, __);  case 24: OUT(SR24, D, A, __);  case 31: OUT(SR31, D, A, __); }
                OUT(SRLI, A, i, D);
            }
            switch (n) { case 1: OUT(SA1, D, A, __);  case 2: OUT(SA2, D, A, __);  case 3: OUT(SA3, D, A, __);
                         case 16: OUT(SA16, D, A, __);  case 24: OUT(SA24, D, A, __);  case 31: OUT(SA31, D, A, __); }
            OUT(SRAI, A, i, D);
        }
        switch (f) {
        case 0:
            if (r1 == 0) { if (i >= 0) OUT(LI, D, i, i >> 8); else OUT(LIM, D, i, i >> 8); }
            if (i == 0) { if (same) OUT(NOP, __, __, __); else OUT(MV, D, A, __); }
            if (same && small) OUT(INCR, D, i, __);
            if (same && i < 0 && i >= -256) OUT(DECR, D, i, __);
            if (small) OUT(ADDP, A, D, i);
            if (i < 0 && i >= -256) OUT(ADDM, A, D, i);
            BIG(ADDI, rd);
        case 2: BIG(SLTI, rd);
        case 3: BIG(SLTIU, rd);
        case 4: if (i == -1) OUT(NOTR, D, A, __); BIG(XORI, rd);
        case 6: BIG(ORI, rd);
        case 7: if (small && same) OUT(ANDR, D, i, __); if (small) OUT(ANDN, A, i, D); BIG(ANDI, rd);
        }
    }
    case 0x33: {
        if (top != 0 && top != 1 && !(top == 0x20 && (f == 0 || f == 5))) OUT(ILL, __, __, __);
        if (rd == 0) OUT(NOP, __, __, __);
        if (top == 1) switch (f) {
            case 0: OUT(MUL3, A, B, D);  case 1: OUT(MULH, A, B, D);  case 2: OUT(MULHSU, A, B, D);  case 3: OUT(MULHU, A, B, D);
            case 4: OUT(DIV, A, B, D);   case 5: OUT(DIVU, A, B, D);  case 6: OUT(REM, A, B, D);     case 7: OUT(REMU, A, B, D);
        }
        if (top == 0x20) {
            if (f == 5) OUT(SRA3, A, B, D);
            if (rd == r2) OUT(RSUB2, D, A, __);
            OUT(SUB3, A, B, D);
        }
        int s = rd == r1 ? (int)B : rd == r2 ? (int)A : -1;                     /* rd is one of the two: then here is the other */
        switch (f) {
        case 0: if (s >= 0) OUT(ADD2, D, s, __); OUT(ADD3, A, B, D);
        case 1: OUT(SLL3, A, B, D);
        case 2: OUT(SLT3, A, B, D);
        case 3: OUT(SLTU3, A, B, D);
        case 4: if (s >= 0) OUT(XOR2, D, s, __); OUT(XOR3, A, B, D);
        case 5: OUT(SRL3, A, B, D);
        case 6: if (s >= 0) OUT(OR2, D, s, __); OUT(OR3, A, B, D);
        case 7: OUT(AND3, A, B, D);
        }
    }
    case 0x0F: OUT(NOP, __, __, __);
    case 0x73: if (w != 0x73) OUT(ILL, __, __, __); OUT(ENV, __, __, __);
    }
    OUT(ILL, __, __, __);
}
