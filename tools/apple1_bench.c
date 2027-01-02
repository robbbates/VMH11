/* The test bench for the Apple 1 in ROM bank 11 (6502.asm). tools/test_apple1.py drives it.

   It holds two things: the machine, which is tools/model.c with its steps, its UART and its strict SD card,
   and a second 65C02 in plain C. The second one was written from WDC's data sheet for the W65C02S and from
   Bruce Clark's paper on decimal mode, and knows nothing of the ROM. WAI and STP are no instructions in either.

       cc -O2 -o apple1_bench tools/apple1_bench.c
       apple1_bench ROM.bin CFG [STATS.json] < keys

   How the ROM is checked. Each time the ROM is about to go to an instruction's handler (the last step of
   a DISP that jumps, which the ROM uses for nothing else), the 6502's registers, flags, PC and S are read out
   of the ROM's cells and held against the second 65C02, which then does that one instruction itself, in
   its own 64K. The bytes it stored are looked for in the machine's RAM at the next instruction, and all of
   the memory but page $FE is compared every million instructions and at the end. The keyboard and the screen
   are checked too: the second 65C02 has its own idea of what $D010 to $D013 read, and of what is printed.
   The codes that call the ROM are done by the ROM alone. Afterwards the second 65C02 takes over the
   registers, and nothing else: none of them may touch the RAM.

   Keys. A key is given only when the program is plainly waiting for one: the third time it asks with no
   more than 400 instructions in between. So a program that only looks for Ctrl-C now and then gets none.
   Some bytes among the keys are not keys:
     $FF       power off and on again: RAM full of junk, and a card that has to be started again
     $FE       the reset button
     $FD n     n tenths of a second pass
     $FC       the next key is given the next time that anything asks, however long ago it last did
     $FB       the card is taken out and another put in: the image in MODEL_CARD2
     $FA       from here to the next $FA, the keys are pasted: they come down the serial line at its full speed,
               640 steps each, whether anything waits for them or not. BENCH_MINDS is how many more the terminal
               sends after it is told to stop (0; -1: it never stops). What was lost is counted
     $F9       from now on the card says of every sector that it did not take it. $F8: it takes them again

   In the environment:
     BENCH_LOAD    a file to put in RAM, as "FILE@ADDRESS", in hex, and BENCH_START, where to start: then the ROM does not
                   start as it does at power-on, but at that instruction
     BENCH_TIMED   keys for B8Script's suite: see due_raw
     BENCH_GAP     instead of the 400 instructions above: less, for a program that looks for Ctrl-C at every statement
     BENCH_MINE    a page, in hex, that is not compared: for a ROM made with OWNPAGE
     BENCH_MAX     steps to stop after (4,000,000,000)
     BENCH_SEED    what the junk in RAM comes from
     BENCH_FUZZ    a number of instructions: RAM is filled with defined codes, the 6502 is let loose in it, and every other
                   time it is given an instruction, registers and an address made to be awkward
     BENCH_STOP    an address in hex: the run is over when the 6502 comes there
     BENCH_HIT     a file: how often each byte of the ROM was fetched as an instruction, and for how many steps
     BENCH_DUMP    a file: the 64K of RAM at the end
     BENCH_TRACE   a file: the last 200 instructions before the end

   The KIM-1 in the same ROM has the same 65C02, and it is held against the second one in the same way:
   cc -O2 -DKIM1 -o apple1_bench tools/apple1_bench.c. Then there is no $D010, and what a program reads from a port or a timer
   in page $17 is taken from the ROM. tools/test_kim1.py drives that one.

   CFG is a text file of name=value lines, which tools/test_apple1.py writes from the ROM's names. */
#define main model_main
#include "model.c"
#undef main

static struct { const char *name; long v; } cfg[2000];
static int ncfg;
static long C(const char *name) {
    for (int i = 0; i < ncfg; i++) if (!strcmp(cfg[i].name, name)) return cfg[i].v;
    fprintf(stderr, "the configuration has no %s\n", name); exit(2);
}
static void read_cfg(const char *path) {
    FILE *f_ = fopen(path, "r");
    char line_[200];
    if (!f_) { fprintf(stderr, "cannot read %s\n", path); exit(2); }
    while (fgets(line_, sizeof line_, f_)) {
        char *eq = strchr(line_, '=');
        if (!eq || ncfg == 2000) continue;
        *eq = 0;
        cfg[ncfg].name = strdup(line_);
        cfg[ncfg++].v = strtol(eq + 1, 0, 0);
    }
    fclose(f_);
}

/* ---------------------------------------------------------------- the second 65C02 */
#define FN 0x80
#define FV 0x40
#define FU 0x20
#define FB 0x10
#define FD 0x08
#define FI 0x04
#define FZ 0x02
#define FC 0x01
typedef struct { uint8_t a, x, y, s, p; uint16_t pc; } cpu;
static cpu R;
static uint8_t rmem[65536];
static struct { uint16_t at; uint8_t v; } wrote[4];
static int nwrote;
static unsigned long long own_page;     /* how often a program touched page $FE, which it may not */

/* the Apple 1's interface, as this 6502 sees it */
static int io_key, io_ready;            /* the last key as typed, and: it has not been read */
static int io_unknown;                  /* it read something that depends on the UART's time */
static int line_ready, line_byte;       /* a key that lies in the UART at the start of this instruction */
static uint8_t *rout;                   /* all that should have been printed */
static size_t rout_len, rout_cap;
static void rprint(int c) {
    if (rout_len == rout_cap) rout = realloc(rout, rout_cap = rout_cap ? rout_cap * 2 : 4096);
    rout[rout_len++] = c;
}
static int named;                       /* the instruction gives a whole address: only those see the interface */
static int kbd_code(int k) {            /* what an Apple 1's keyboard would send for it */
    k &= 127;
    if (k == 8 || k == 127) return 0xDF;
    if (k >= 'a' && k <= 'z') k -= 32;
    return k | 0x80;
}
static uint8_t rd(uint16_t at) {
    if (at >> 8 == 0xFE) own_page++;
#ifdef KIM1
    if (named && at >> 8 == 0x17 && ((at & 0xAC) == 0x04 || at == 0x1740)) { io_unknown = 1; return 0; }
    return rmem[at];
#endif
    if (named && at >= 0xD010 && at <= 0xD013) {
        if (at >= 0xD012) return rmem[at];      /* (0, unless a program put something there through a pointer: the screen is never busy) */
        if (slow_uart) io_unknown = 1;
        if (at == 0xD010) { io_ready = 0; return kbd_code(io_key); }
        if (at == 0xD011) {
            if (!io_ready && line_ready) { io_ready = 1; io_key = line_byte; line_ready = 0; }
            return io_ready ? 0x80 : 0;
        }
    }
    return rmem[at];
}
static int changes;                     /* the instruction is one that changes a byte in the memory */
static void wr(uint16_t at, uint8_t v) {
    if (at >> 8 == 0xFE) { own_page++; return; }
#ifndef KIM1
    if (named && at >= 0xD010 && at <= 0xD013) {
        if (at == 0xD012) { rprint(v & 127); if ((v & 127) == 13) rprint(10); }
        return;
    }
#endif
    if (at >> 8 == 0xFF) return;        /* page $FF is ROM */
    rmem[at] = v;
    if (nwrote < 4) { wrote[nwrote].at = at; wrote[nwrote++].v = v; }
}
static void nz(uint8_t v) { R.p = (R.p & ~(FN | FZ)) | (v & FN) | (v ? 0 : FZ); }
static void flag(int bit, int on) { R.p = on ? R.p | bit : R.p & ~bit; }
static void push(uint8_t v) { wr(0x100 | R.s--, v); }
static uint8_t pull(void) { return rd(0x100 | ++R.s); }
static uint16_t word(uint16_t at) { return rd(at) | rd(at + 1) << 8; }
static uint16_t zword(uint8_t at) { return rd(at) | rd((uint8_t)(at + 1)) << 8; }

static void adc(uint8_t m) {
    int c = R.p & FC, sum = R.a + m + c;
    if (R.p & FD) {                     /* Bruce Clark's sequences 1 and 2; N and Z are the answer's */
        int lo = (R.a & 15) + (m & 15) + c;
        if (lo >= 10) lo = ((lo + 6) & 15) + 16;
        int r = (R.a & 0xF0) + (m & 0xF0) + lo;
        int sg = (int8_t)(R.a & 0xF0) + (int8_t)(m & 0xF0) + lo;
        flag(FV, sg < -128 || sg > 127);
        if (r >= 0xA0) r += 0x60;
        flag(FC, r >= 0x100);
        R.a = r; nz(R.a);
        return;
    }
    flag(FC, sum > 255);
    flag(FV, (~(R.a ^ m) & (R.a ^ sum)) & 0x80);
    R.a = sum; nz(R.a);
}
static void sbc(uint8_t m) {
    int c = R.p & FC, d = R.a - m - !c, old = R.a;
    flag(FC, d >= 0);
    flag(FV, ((R.a ^ m) & (R.a ^ d)) & 0x80);
    if (R.p & FD) {                     /* sequence 4, which is the 65C02's own */
        int lo = (old & 15) - (m & 15) - !c;
        if (d < 0) d -= 0x60;
        if (lo < 0) d -= 6;
    }
    R.a = d; nz(R.a);
}
static void cmp(uint8_t r, uint8_t m) { flag(FC, r >= m); nz(r - m); }

enum { IMP, ACC, IMM, ZP, ZPX, ZPY, IZX, IZY, ABS, ABX, ABY, REL, IND, IZP, IAX, ZPR };
enum { BAD, ADC, AND, ASL, BCC, BCS, BEQ, BIT, BMI, BNE, BPL, BRK, BVC, BVS, CLC, CLD, CLI, CLV, CMP, CPX, CPY, DEC, DEX, DEY,
       EOR, INC, INX, INY, JMP, JSR, LDA, LDX, LDY, LSR_, NOP, ORA, PHA, PHP, PLA, PLP, ROL, ROR, RTI, RTS, SBC, SEC, SED, SEI,
       STA, STX, STY, TAX, TAY, TSX, TXA, TXS, TYA,
       BBR, BBS, BRA, PHX, PHY, PLX, PLY, RMB, SMB, STZ, TRB, TSB };
/* each code: the instruction, how it finds its byte, and its clocks. A + in the data sheet (one more if an index crosses a page) is 100 more.
   The codes that the NMOS chip has too keep that one's clocks, for a real Apple 1 had that one, and it is what speeds are held
   against. (The 65C02 has one more in decimal and in JMP (nn), and mostly one less in a shift at nn,X) */
static const struct { uint8_t op, mode, cyc; } T[256] = {
    [0x69] = {ADC, IMM, 2}, [0x65] = {ADC, ZP, 3}, [0x75] = {ADC, ZPX, 4}, [0x6D] = {ADC, ABS, 4}, [0x7D] = {ADC, ABX, 104}, [0x79] = {ADC, ABY, 104}, [0x61] = {ADC, IZX, 6}, [0x71] = {ADC, IZY, 105},
    [0x29] = {AND, IMM, 2}, [0x25] = {AND, ZP, 3}, [0x35] = {AND, ZPX, 4}, [0x2D] = {AND, ABS, 4}, [0x3D] = {AND, ABX, 104}, [0x39] = {AND, ABY, 104}, [0x21] = {AND, IZX, 6}, [0x31] = {AND, IZY, 105},
    [0x0A] = {ASL, ACC, 2}, [0x06] = {ASL, ZP, 5}, [0x16] = {ASL, ZPX, 6}, [0x0E] = {ASL, ABS, 6}, [0x1E] = {ASL, ABX, 7},
    [0x90] = {BCC, REL, 2}, [0xB0] = {BCS, REL, 2}, [0xF0] = {BEQ, REL, 2}, [0x30] = {BMI, REL, 2}, [0xD0] = {BNE, REL, 2}, [0x10] = {BPL, REL, 2}, [0x50] = {BVC, REL, 2}, [0x70] = {BVS, REL, 2},
    [0x24] = {BIT, ZP, 3}, [0x2C] = {BIT, ABS, 4}, [0x00] = {BRK, IMP, 7},
    [0x18] = {CLC, IMP, 2}, [0xD8] = {CLD, IMP, 2}, [0x58] = {CLI, IMP, 2}, [0xB8] = {CLV, IMP, 2}, [0x38] = {SEC, IMP, 2}, [0xF8] = {SED, IMP, 2}, [0x78] = {SEI, IMP, 2},
    [0xC9] = {CMP, IMM, 2}, [0xC5] = {CMP, ZP, 3}, [0xD5] = {CMP, ZPX, 4}, [0xCD] = {CMP, ABS, 4}, [0xDD] = {CMP, ABX, 104}, [0xD9] = {CMP, ABY, 104}, [0xC1] = {CMP, IZX, 6}, [0xD1] = {CMP, IZY, 105},
    [0xE0] = {CPX, IMM, 2}, [0xE4] = {CPX, ZP, 3}, [0xEC] = {CPX, ABS, 4}, [0xC0] = {CPY, IMM, 2}, [0xC4] = {CPY, ZP, 3}, [0xCC] = {CPY, ABS, 4},
    [0xC6] = {DEC, ZP, 5}, [0xD6] = {DEC, ZPX, 6}, [0xCE] = {DEC, ABS, 6}, [0xDE] = {DEC, ABX, 7}, [0xCA] = {DEX, IMP, 2}, [0x88] = {DEY, IMP, 2},
    [0x49] = {EOR, IMM, 2}, [0x45] = {EOR, ZP, 3}, [0x55] = {EOR, ZPX, 4}, [0x4D] = {EOR, ABS, 4}, [0x5D] = {EOR, ABX, 104}, [0x59] = {EOR, ABY, 104}, [0x41] = {EOR, IZX, 6}, [0x51] = {EOR, IZY, 105},
    [0xE6] = {INC, ZP, 5}, [0xF6] = {INC, ZPX, 6}, [0xEE] = {INC, ABS, 6}, [0xFE] = {INC, ABX, 7}, [0xE8] = {INX, IMP, 2}, [0xC8] = {INY, IMP, 2},
    [0x4C] = {JMP, ABS, 3}, [0x6C] = {JMP, IND, 5}, [0x20] = {JSR, ABS, 6},
    [0xA9] = {LDA, IMM, 2}, [0xA5] = {LDA, ZP, 3}, [0xB5] = {LDA, ZPX, 4}, [0xAD] = {LDA, ABS, 4}, [0xBD] = {LDA, ABX, 104}, [0xB9] = {LDA, ABY, 104}, [0xA1] = {LDA, IZX, 6}, [0xB1] = {LDA, IZY, 105},
    [0xA2] = {LDX, IMM, 2}, [0xA6] = {LDX, ZP, 3}, [0xB6] = {LDX, ZPY, 4}, [0xAE] = {LDX, ABS, 4}, [0xBE] = {LDX, ABY, 104},
    [0xA0] = {LDY, IMM, 2}, [0xA4] = {LDY, ZP, 3}, [0xB4] = {LDY, ZPX, 4}, [0xAC] = {LDY, ABS, 4}, [0xBC] = {LDY, ABX, 104},
    [0x4A] = {LSR_, ACC, 2}, [0x46] = {LSR_, ZP, 5}, [0x56] = {LSR_, ZPX, 6}, [0x4E] = {LSR_, ABS, 6}, [0x5E] = {LSR_, ABX, 7}, [0xEA] = {NOP, IMP, 2},
    [0x09] = {ORA, IMM, 2}, [0x05] = {ORA, ZP, 3}, [0x15] = {ORA, ZPX, 4}, [0x0D] = {ORA, ABS, 4}, [0x1D] = {ORA, ABX, 104}, [0x19] = {ORA, ABY, 104}, [0x01] = {ORA, IZX, 6}, [0x11] = {ORA, IZY, 105},
    [0x48] = {PHA, IMP, 3}, [0x08] = {PHP, IMP, 3}, [0x68] = {PLA, IMP, 4}, [0x28] = {PLP, IMP, 4},
    [0x2A] = {ROL, ACC, 2}, [0x26] = {ROL, ZP, 5}, [0x36] = {ROL, ZPX, 6}, [0x2E] = {ROL, ABS, 6}, [0x3E] = {ROL, ABX, 7},
    [0x6A] = {ROR, ACC, 2}, [0x66] = {ROR, ZP, 5}, [0x76] = {ROR, ZPX, 6}, [0x6E] = {ROR, ABS, 6}, [0x7E] = {ROR, ABX, 7}, [0x40] = {RTI, IMP, 6}, [0x60] = {RTS, IMP, 6},
    [0xE9] = {SBC, IMM, 2}, [0xE5] = {SBC, ZP, 3}, [0xF5] = {SBC, ZPX, 4}, [0xED] = {SBC, ABS, 4}, [0xFD] = {SBC, ABX, 104}, [0xF9] = {SBC, ABY, 104}, [0xE1] = {SBC, IZX, 6}, [0xF1] = {SBC, IZY, 105},
    [0x85] = {STA, ZP, 3}, [0x95] = {STA, ZPX, 4}, [0x8D] = {STA, ABS, 4}, [0x9D] = {STA, ABX, 5}, [0x99] = {STA, ABY, 5}, [0x81] = {STA, IZX, 6}, [0x91] = {STA, IZY, 6},
    [0x86] = {STX, ZP, 3}, [0x96] = {STX, ZPY, 4}, [0x8E] = {STX, ABS, 4}, [0x84] = {STY, ZP, 3}, [0x94] = {STY, ZPX, 4}, [0x8C] = {STY, ABS, 4},
    [0xAA] = {TAX, IMP, 2}, [0xA8] = {TAY, IMP, 2}, [0xBA] = {TSX, IMP, 2}, [0x8A] = {TXA, IMP, 2}, [0x9A] = {TXS, IMP, 2}, [0x98] = {TYA, IMP, 2},
    /* what the 65C02 adds */
    [0x12] = {ORA, IZP, 5}, [0x32] = {AND, IZP, 5}, [0x52] = {EOR, IZP, 5}, [0x72] = {ADC, IZP, 5}, [0x92] = {STA, IZP, 5}, [0xB2] = {LDA, IZP, 5}, [0xD2] = {CMP, IZP, 5}, [0xF2] = {SBC, IZP, 5},
    [0x89] = {BIT, IMM, 2}, [0x34] = {BIT, ZPX, 4}, [0x3C] = {BIT, ABX, 104},
    [0x1A] = {INC, ACC, 2}, [0x3A] = {DEC, ACC, 2}, [0x7C] = {JMP, IAX, 6}, [0x80] = {BRA, REL, 2},
    [0x64] = {STZ, ZP, 3}, [0x74] = {STZ, ZPX, 4}, [0x9C] = {STZ, ABS, 4}, [0x9E] = {STZ, ABX, 5},
    [0x04] = {TSB, ZP, 5}, [0x0C] = {TSB, ABS, 6}, [0x14] = {TRB, ZP, 5}, [0x1C] = {TRB, ABS, 6},
    [0xDA] = {PHX, IMP, 3}, [0x5A] = {PHY, IMP, 3}, [0xFA] = {PLX, IMP, 4}, [0x7A] = {PLY, IMP, 4},
    [0x07] = {RMB, ZP, 5}, [0x17] = {RMB, ZP, 5}, [0x27] = {RMB, ZP, 5}, [0x37] = {RMB, ZP, 5}, [0x47] = {RMB, ZP, 5}, [0x57] = {RMB, ZP, 5}, [0x67] = {RMB, ZP, 5}, [0x77] = {RMB, ZP, 5},
    [0x87] = {SMB, ZP, 5}, [0x97] = {SMB, ZP, 5}, [0xA7] = {SMB, ZP, 5}, [0xB7] = {SMB, ZP, 5}, [0xC7] = {SMB, ZP, 5}, [0xD7] = {SMB, ZP, 5}, [0xE7] = {SMB, ZP, 5}, [0xF7] = {SMB, ZP, 5},
    [0x0F] = {BBR, ZPR, 5}, [0x1F] = {BBR, ZPR, 5}, [0x2F] = {BBR, ZPR, 5}, [0x3F] = {BBR, ZPR, 5}, [0x4F] = {BBR, ZPR, 5}, [0x5F] = {BBR, ZPR, 5}, [0x6F] = {BBR, ZPR, 5}, [0x7F] = {BBR, ZPR, 5},
    [0x8F] = {BBS, ZPR, 5}, [0x9F] = {BBS, ZPR, 5}, [0xAF] = {BBS, ZPR, 5}, [0xBF] = {BBS, ZPR, 5}, [0xCF] = {BBS, ZPR, 5}, [0xDF] = {BBS, ZPR, 5}, [0xEF] = {BBS, ZPR, 5}, [0xFF] = {BBS, ZPR, 5},
};
static const char *const names[] = { "???", "ADC", "AND", "ASL", "BCC", "BCS", "BEQ", "BIT", "BMI", "BNE", "BPL", "BRK", "BVC", "BVS", "CLC", "CLD", "CLI", "CLV", "CMP", "CPX", "CPY", "DEC", "DEX", "DEY",
    "EOR", "INC", "INX", "INY", "JMP", "JSR", "LDA", "LDX", "LDY", "LSR", "NOP", "ORA", "PHA", "PHP", "PLA", "PLP", "ROL", "ROR", "RTI", "RTS", "SBC", "SEC", "SED", "SEI",
    "STA", "STX", "STY", "TAX", "TAY", "TSX", "TXA", "TXS", "TYA",
    "BBR", "BBS", "BRA", "PHX", "PHY", "PLX", "PLY", "RMB", "SMB", "STZ", "TRB", "TSB" };
static int taken;                       /* for the counts: did the last branch go? */

static uint8_t shift(int op, uint8_t v) {
    int c = R.p & FC, r;
    switch (op) {
    case ASL: r = v << 1; flag(FC, v & 0x80); break;
    case ROL: r = v << 1 | c; flag(FC, v & 0x80); break;
    case LSR_: r = v >> 1; flag(FC, v & 1); break;
    default: r = v >> 1 | c << 7; flag(FC, v & 1); break;
    }
    nz(r);
    return r;
}

/* One instruction. Returns its clocks */
static int ref_step(void) {
    uint8_t code = rmem[R.pc], op = T[code].op;
    uint16_t next = R.pc + 1, ea = 0, base = 0;
    int cyc = T[code].cyc % 100, crossed = 0, cond;
    nwrote = 0; named = 0; taken = 0;
    changes = op == INC || op == DEC || op == ASL || op == LSR_ || op == ROL || op == ROR || op == TRB || op == TSB;
    if (next >> 8 == 0xFE) own_page++;
    switch (T[code].mode) {
    case IMM: ea = next++; break;
    case ZP: ea = rmem[next++]; break;
    case ZPX: ea = (uint8_t)(rmem[next++] + R.x); break;
    case ZPY: ea = (uint8_t)(rmem[next++] + R.y); break;
    case IZX: ea = zword(rmem[next++] + R.x); break;
    case IZY: base = zword(rmem[next++]); ea = base + R.y; crossed = (ea ^ base) >> 8; break;
    case ABS: ea = word(next); next += 2; named = op != JMP && op != JSR && op != INC && op != DEC && op != ASL && op != LSR_ && op != ROL && op != ROR && op != TRB && op != TSB; break;
    case ABX: base = word(next); next += 2; ea = base + R.x; crossed = (ea ^ base) >> 8; break;
    case ABY: base = word(next); next += 2; ea = base + R.y; crossed = (ea ^ base) >> 8; break;
    case REL: ea = next + 1 + (int8_t)rmem[next]; next++; break;
    case IND: base = word(next); next += 2; ea = word(base); break;
    case IZP: ea = zword(rmem[next++]); break;
    case IAX: base = word(next); next += 2; ea = word(base + R.x); break;
    case ZPR: base = rmem[next++]; ea = next + 1 + (int8_t)rmem[next]; next++; break;
    }
    if (T[code].cyc > 100 && crossed) cyc++;
    switch (op) {
    case LDA: R.a = rd(ea); nz(R.a); break;
    case LDX: R.x = rd(ea); nz(R.x); break;
    case LDY: R.y = rd(ea); nz(R.y); break;
    case STA: wr(ea, R.a); break;
    case STX: wr(ea, R.x); break;
    case STY: wr(ea, R.y); break;
    case ADC: adc(rd(ea)); break;
    case SBC: sbc(rd(ea)); break;
    case AND: R.a &= rd(ea); nz(R.a); break;
    case ORA: R.a |= rd(ea); nz(R.a); break;
    case EOR: R.a ^= rd(ea); nz(R.a); break;
    case CMP: cmp(R.a, rd(ea)); break;
    case CPX: cmp(R.x, rd(ea)); break;
    case CPY: cmp(R.y, rd(ea)); break;
    case BIT: { uint8_t m = rd(ea); flag(FZ, !(m & R.a)); if (T[code].mode == IMM) break; flag(FN, m & 0x80); flag(FV, m & 0x40); break; }
    case ASL: case LSR_: case ROL: case ROR:
        if (T[code].mode == ACC) R.a = shift(op, R.a); else wr(ea, shift(op, rd(ea)));
        break;
    case INC: if (T[code].mode == ACC) { nz(++R.a); break; } { uint8_t v = rd(ea) + 1; wr(ea, v); nz(v); break; }
    case DEC: if (T[code].mode == ACC) { nz(--R.a); break; } { uint8_t v = rd(ea) - 1; wr(ea, v); nz(v); break; }
    case INX: nz(++R.x); break;
    case INY: nz(++R.y); break;
    case DEX: nz(--R.x); break;
    case DEY: nz(--R.y); break;
    case TAX: nz(R.x = R.a); break;
    case TAY: nz(R.y = R.a); break;
    case TXA: nz(R.a = R.x); break;
    case TYA: nz(R.a = R.y); break;
    case TSX: nz(R.x = R.s); break;
    case TXS: R.s = R.x; break;
    case PHA: push(R.a); break;
    case PHP: push(R.p | FB | FU); break;
    case PLA: nz(R.a = pull()); break;
    case PLP: R.p = (pull() & ~FB) | FU; break;
    case CLC: flag(FC, 0); break;
    case SEC: flag(FC, 1); break;
    case CLD: flag(FD, 0); break;
    case SED: flag(FD, 1); break;
    case CLI: flag(FI, 0); break;
    case SEI: flag(FI, 1); break;
    case CLV: flag(FV, 0); break;
    case NOP: break;
    case JMP: next = ea; break;
    case JSR: next--; push(next >> 8); push(next); next = (ea & 0xFF) | rmem[next] << 8; break;     /* (the high half is read after the pushes: it matters in page 1) */
    case RTS: next = pull(); next |= pull() << 8; next++; break;
    case RTI: R.p = (pull() & ~FB) | FU; next = pull(); next |= pull() << 8; break;
    case BRK: next = R.pc + 2; push(next >> 8); push(next); push(R.p | FB | FU); flag(FI, 1); flag(FD, 0); next = word(0xFFFE); break;
    case PHX: push(R.x); break;
    case PHY: push(R.y); break;
    case PLX: nz(R.x = pull()); break;
    case PLY: nz(R.y = pull()); break;
    case STZ: wr(ea, 0); break;
    case TSB: case TRB: { uint8_t m = rd(ea); flag(FZ, !(m & R.a)); wr(ea, op == TSB ? m | R.a : m & ~R.a); break; }
    case RMB: wr(ea, rd(ea) & ~(1 << (code >> 4 & 7))); break;
    case SMB: wr(ea, rd(ea) | 1 << (code >> 4 & 7)); break;
    default:
        cond = op == BRA ? 1 : op == BBR ? !(rd(base) >> (code >> 4 & 7) & 1) : op == BBS ? rd(base) >> (code >> 4 & 7) & 1 : op == BNE ? !(R.p & FZ) : op == BEQ ? R.p & FZ : op == BCC ? !(R.p & FC) : op == BCS ? R.p & FC :
               op == BPL ? !(R.p & FN) : op == BMI ? R.p & FN : op == BVC ? !(R.p & FV) : R.p & FV;
        if (cond) { cyc += 1 + ((ea ^ next) >> 8 != 0); next = ea; taken = 1; }
    }
    R.pc = next;
    return cyc;
}

/* ---------------------------------------------------------------- the keys */
static uint8_t *keys;
static long nkeys, key_at;
static int pasting, at_once;
static unsigned long long instr, clocks, wait_steps, asked_at;
static int asked, starved;
static const char *power_or_reset;

static void junk(void) {                /* power on: nothing is known but that PC is 0 and the UART is reset */
    for (unsigned i = 0; i < 65536; i++) ram[i] = rand();
    mar = rand() & 0xFFFF; a = rand() & 255; cy = rand() & 1;
}
static long menu_from;                  /* what is printed from here on is the menu's */
static void restart(void) { menu_from = out_len; pc = 0; s = FETCH; speed_mode = rx_ready = lcr = 0; ncame = 0; flow = 0; card_pins(0); }
static void card_swap(void) {
    const char *path = getenv("MODEL_CARD2");
    if (!path) { fprintf(stderr, "MODEL_CARD2: there is no second card\n"); exit(2); }
    card_load(path);
    card_pins(0x22);
    card_power();
}
static void paste_start(void) {
    long end = key_at;
    while (end < nkeys && keys[end] != 0xFA) end++;
    line = keys + key_at; line_len = end - key_at; line_at = 0;
    key_at = end < nkeys ? end + 1 : end;
    char_steps = 640; slow_uart = pasting = 1;
    next_in = steps + char_steps; sent_at = steps;
    minds = getenv("BENCH_MINDS") ? atol(getenv("BENCH_MINDS")) : 0;
}

/* The program asks for a key, by reading $D011 or by a code of the ROM's. Is one due? 1: the machine has been
   started again, and this instruction is not to be done */
/* With BENCH_LOAD and BENCH_TIMED, for B8Script's own suite, whose keys may be any byte. BENCH_TIMED is "n:hex,n:hex": when n
   characters have been printed those keys are given at once, one at each look. The other keys, on stdin, are given to a program that
   waits: one that looks twice within 1,000 instructions. The run is over when 20,000 looks have found nothing */
static const char *timed;
static uint8_t given[4096];
static int ngiven, given_at;
static int due_raw(void) {
    static size_t was_out;
    static int idle;
    int waiting = instr - asked_at < 1000 && asked;
    asked_at = instr; asked = 1; looks++;
    if (rx_ready || ram[0xFE00 | C("KR")]) return 0;
    while (*timed) {
        char *end;
        if (out_len < strtoul(timed, &end, 10)) break;
        for (timed = end + 1; *timed && *timed != ','; timed += 2) { unsigned k; sscanf(timed, "%2x", &k); given[ngiven++ & 4095] = k; }
        if (*timed) timed++;
    }
    if (out_len != was_out) { was_out = out_len; idle = 0; }
    if (given_at < ngiven) { rx_ready = 1; rx_byte = given[given_at++ & 4095]; idle = 0; }
    else if (key_at < nkeys) { if (waiting) { rx_ready = 1; rx_byte = keys[key_at++]; idle = 0; } }
    else if (++idle > 20000) starved = 1;
    return 0;
}
static int due(void) {
    if (timed) return due_raw();
    static int gap;
    if (!gap) gap = getenv("BENCH_GAP") ? atoi(getenv("BENCH_GAP")) : 400;
    if (instr - asked_at > gap) asked = 0;
    asked_at = instr;
    asked++;
    if (pasting) {
        if (line_at < line_len || ncame || asked < 3000) return 0;
        slow_uart = pasting = 0; ncame = 0; stop = 0; to_send = 0;
    }
    while (key_at < nkeys && keys[key_at] == 0xFC) { at_once = 1; key_at++; }
    if (rx_ready || ram[0xFE00 | C("KR")] || (asked < 3 && !at_once)) return 0;
    if (key_at >= nkeys) { if (asked > 50) starved = 1; return 0; }
    unsigned k = keys[key_at++];
    at_once = 0;
    switch (k) {
    case 0xFF: junk(); restart(); card_power(); power_or_reset = "power"; return 1;
    case 0xFE: restart(); power_or_reset = "reset"; return 1;
    case 0xFD: { unsigned long long n = keys[key_at++] * 737280ULL; steps += n; wait_steps += n; return 0; }
    case 0xFB: card_swap(); return 0;
    case 0xFA: paste_start(); return 0;
    case 0xF9: card.wfail = 1; return 0;
    case 0xF8: card.wfail = 0; return 0;
    }
    rx_ready = 1; rx_byte = k;
    return 0;
}

/* ---------------------------------------------------------------- the ROM, checked */
static unsigned c_[16];
enum { PCL, PCH, AA, XX, YY, SP, ZR, NR, CF, DF, IFL, VM, VR, VC, KB, KR };
static const char *const cells[16] = { "PCL", "PCH", "AA", "XX", "YY", "SP", "ZR", "NR", "CF", "DF", "IFL", "VM", "VR", "VC", "KB", "KR" };
#define CELL(x) ram[0xFE00 | c_[x]]
static cpu model_state(void) {
    cpu m = { CELL(AA), CELL(XX), CELL(YY), CELL(SP), FU, CELL(PCL) | CELL(PCH) << 8 };
    if (CELL(NR) & 0x80) m.p |= FN;
    if (!CELL(ZR)) m.p |= FZ;
    if (!CELL(CF)) m.p |= FC;
    m.p |= CELL(DF) | CELL(IFL);
    if (CELL(VC) == 1) m.p |= CELL(VM) & FV;
    else {
        int before = (CELL(VR) - CELL(VM) - !CELL(VC)) & 255;
        if (~(before ^ CELL(VM)) & (before ^ CELL(VR)) & 0x80) m.p |= FV;
    }
    return m;
}
static void say(const char *who, cpu *m) {
    fprintf(stderr, "  %-9s PC=%04X A=%02X X=%02X Y=%02X S=%02X P=%c%c%c%c%c%c\n", who, m->pc, m->a, m->x, m->y, m->s,
            m->p & FN ? 'N' : '-', m->p & FV ? 'V' : '-', m->p & FD ? 'D' : '-', m->p & FI ? 'I' : '-', m->p & FZ ? 'Z' : '-', m->p & FC ? 'C' : '-');
}
static int same(cpu *x, cpu *y) { return x->a == y->a && x->x == y->x && x->y == y->y && x->s == y->s && x->p == y->p && x->pc == y->pc; }

static int pending = 2;                 /* 2: the second 65C02 takes over everything at the next instruction. 1: the registers only */
static unsigned prev_op = 256, prev_pc;
static int prev_taken;
static unsigned long long last_steps, last_clocks;
static cpu before;
static struct { cpu r; uint8_t b[3]; } trail[256];
static unsigned long long opn[256][2], opsteps[256][2], opclocks[256][2];
static const char *ended = "budget";
static int start_done;                  /* the ROM has come to its first instruction since power-on or reset */
static unsigned long long started_at;

static unsigned mine = 0xFE;           /* the page that the ROM keeps for itself */
static void compare_all(const char *when) {
    for (unsigned x = 0; x < 65536; x++)
        if (rmem[x] != ram[x] && x >> 8 != 0xFE && x >> 8 != mine) {
            fprintf(stderr, "WRONG %s: memory at %04X is %02X, and the reference has %02X (instruction %llu)\n", when, x, ram[x], rmem[x], instr);
            exit(1);
        }
}
static void compare_out(void) {
    if (pasting || slow_uart) return;
    if (rout_len != out_len || memcmp(rout, out, out_len)) {
        size_t i = 0;
        while (i < rout_len && i < out_len && rout[i] == out[i]) i++;
        fprintf(stderr, "WRONG: what was printed differs from the reference at character %zu (instruction %llu, %zu and %zu characters)\n", i, instr, out_len, rout_len);
        exit(1);
    }
}
#ifdef KIM1
static int is_call(unsigned op) { return 0; }       /* (after any code that calls the ROM, the second one takes over all the RAM too) */
#else
static int is_call(unsigned op) { return (op & 15) == 3 && op <= 0xA3 && op != 0x83; }
#endif

#ifdef KIM1
#define IO_PAGE 0x17
#else
#define IO_PAGE 0xD0
#endif
/* The random run. fuzz_ready makes the next instruction ready and says 1 if the ROM has to fetch again */
static long long fuzz;
static uint8_t legal[256];
static int nlegal;
static uint8_t odd_byte(void) {
    static const uint8_t odd[] = { 0, 1, 0xFF, 0xFE, 0x7F, 0x80, 0x0F, 0x10, 0x11, 0x12, 0x13, IO_PAGE, 0x99, 0x9A, 0xA0, 0xFD };
    int r = rand();
    return r & 0x100 ? odd[r & 15] : r >> 9;
}
static void both(uint16_t at_, uint8_t v) { if (at_ >> 8 != 0xFE) rmem[at_] = ram[at_] = v; }
static int fuzz_ready(void) {
    int again = 0, tries = 0;
    if (rand() & 1) goto make;
    for (;;) {
        cpu was = R;
        unsigned long long was_own = own_page;
        int was_key = io_key, was_ready = io_ready;
        size_t was_out = rout_len;
        if (R.pc < 0xFDFD || R.pc > 0xFEFF) {
            if (T[rmem[R.pc]].op != BAD) {
                uint8_t stack[3] = { rmem[0x100 | R.s], rmem[0x100 | (uint8_t)(R.s - 1)], rmem[0x100 | (uint8_t)(R.s - 2)] };
                static uint8_t all[65536];
                /* do it once to see whether it goes near page $FE, and take back what it stored */
                int op = T[rmem[R.pc]].op;
                int stores = op == STA || op == STX || op == STY || op == INC || op == DEC || op == ASL || op == LSR_ || op == ROL || op == ROR || op == STZ || op == TRB || op == TSB || op == RMB || op == SMB;
                if (stores) memcpy(all, rmem, 65536);
                ref_step();
                if (stores) memcpy(rmem, all, 65536);
                for (int i = 0; i < 3; i++) if (!stores) rmem[0x100 | (uint8_t)(was.s - i)] = stack[i];
                cpu then = R;
                R = was; io_key = was_key; io_ready = was_ready; rout_len = was_out; nwrote = 0;
                int bad = own_page != was_own || (T[rmem[was.pc]].mode == REL && op != BRA && rmem[(uint16_t)(was.pc + 1)] == 0xFF) ||     /* (see BACK in the ROM) */ (then.pc >= 0xFDFD && then.pc <= 0xFEFF);
                own_page = was_own;
                if (!bad) return again;
            }
        }
make:
        again = 1;
        if (++tries > 1000) { fprintf(stderr, "the random run is stuck\n"); exit(2); }
        if (rand() % 3 == 0) {
            R.a = odd_byte(); R.x = odd_byte(); R.y = odd_byte(); R.s = odd_byte();
            R.p = (rand() & (FC | FD | FI | FN)) | FU;
            uint8_t z = odd_byte();
            if (z == 0) R.p |= FZ;
            CELL(AA) = R.a; CELL(XX) = R.x; CELL(YY) = R.y; CELL(SP) = R.s;
            CELL(NR) = R.p & FN ? odd_byte() | 0x80 : odd_byte() & 0x7F; CELL(ZR) = z;
            CELL(CF) = R.p & FC ? 0 : 0xFF; CELL(DF) = R.p & FD; CELL(IFL) = R.p & FI;
            R.p = model_state().p;      /* (V is what the last sum made it, or so) */
        }
        if (tries > 1 || rand() % 4 == 0) { do R.pc = odd_byte() << 8 | odd_byte(); while (R.pc >= 0xFDFD && R.pc <= 0xFEFF); }
        CELL(PCL) = R.pc; CELL(PCH) = R.pc >> 8;
        uint8_t lo = odd_byte(), hi = odd_byte();
        both(R.pc, legal[rand() % nlegal]); both(R.pc + 1, lo); both(R.pc + 2, hi);
        for (int i = 0; i < 2; i++) {                               /* what (zp,X) and (zp),Y find */
            uint8_t at0 = i ? lo + R.x : lo;
            if ((uint16_t)(at0 - R.pc) > 2) both(at0, odd_byte());
            if ((uint16_t)((uint8_t)(at0 + 1) - R.pc) > 2) both((uint8_t)(at0 + 1), odd_byte());
        }
    }
}

/* The ROM is about to go to the handler of op. 1: it is not to (the machine was started again), or the run is over */
static int boundary(unsigned op) {
    static long stop_at = -2;
    if (stop_at == -2) stop_at = getenv("BENCH_STOP") ? strtol(getenv("BENCH_STOP"), 0, 16) : -1;
    cpu m = model_state();
    if (prev_op < 256) {
        opn[prev_op][prev_taken]++;
        opsteps[prev_op][prev_taken] += steps - last_steps;
        opclocks[prev_op][prev_taken] += clocks - last_clocks;
    }
    if (pending == 2) { R = m; memcpy(rmem, ram, 65536); rout_len = 0; for (size_t i = 0; i < out_len; i++) rprint(out[i]); io_ready = CELL(KR); io_key = CELL(KB);
        if (!start_done) { start_done = 1; started_at = steps; } }
    else if (pending == 1) {
        if (m.x != R.x || m.y != R.y || m.s != R.s || m.pc != (uint16_t)(R.pc + 1) && !((prev_op == 0x13 || prev_op == 0x93) && m.pc == R.pc))    /* (those two do themselves again until they are done) */ {
            fprintf(stderr, "WRONG: code %02X at %04X changed a register that it may not\n", prev_op, prev_pc);
            say("before", &before); say("the ROM", &m);
            exit(1);
        }
        R = m; io_ready = CELL(KR); io_key = CELL(KB);
    } else {
        if (io_unknown) { R.a = m.a; R.x = m.x; R.y = m.y; R.p = m.p; io_ready = CELL(KR); io_key = CELL(KB); }
        if (!same(&m, &R)) {
            fprintf(stderr, "WRONG after instruction %llu, code %02X (%s) at %04X:\n", instr, prev_op, names[T[prev_op].op], prev_pc);
            say("before", &before); say("the ROM", &m); say("reference", &R);
            exit(1);
        }
        for (int i = 0; i < nwrote; i++)
            if (ram[wrote[i].at] != wrote[i].v) {
                fprintf(stderr, "WRONG after instruction %llu, code %02X (%s) at %04X: memory at %04X is %02X and should be %02X\n",
                        instr, prev_op, names[T[prev_op].op], prev_pc, wrote[i].at, ram[wrote[i].at], wrote[i].v);
                say("before", &before);
                exit(1);
            }
        if ((instr & 0xFFFFF) == 0) { compare_all("on the way"); compare_out(); }
    }
    if (changes) memcpy(rmem + 0xFF00, ram + 0xFF00, 256);      /* INC, and some others that change a byte, do reach page $FF: no program has a use for that */
    pending = 0; io_unknown = 0;
    if (rmem[R.pc] != op) {
        fprintf(stderr, "WRONG at instruction %llu: the ROM fetched %02X at %04X, and the reference has %02X there\n", instr, op, R.pc, rmem[R.pc]);
        exit(1);
    }
    if (fuzz) {
        if (instr >= fuzz) { ended = "stop"; return 1; }
        if (prev_op != 256 && fuzz_ready()) { pc = C("GO"); s = FETCH; prev_op = 256; last_steps = steps; return 1; }
        op = rmem[R.pc];
    }
    if (R.pc == stop_at) { ended = "stop"; return 1; }
    int waits = op == 0x13 || op == 0x23 || (rmem[(uint16_t)(R.pc + 1)] == 0x11 && rmem[(uint16_t)(R.pc + 2)] == 0xD0 && T[op].mode == ABS);
    if (waits) {
        if (due()) { pending = 2; prev_op = 256; start_done = 0; last_steps = steps; return 1; }
        if (starved) { ended = "needkey"; return 1; }
    }
    line_ready = rx_ready; line_byte = rx_byte;
    before = R;
    trail[instr & 255].r = R;
    for (int i = 0; i < 3; i++) trail[instr & 255].b[i] = rmem[(uint16_t)(R.pc + i)];
    last_steps = steps; last_clocks = clocks;
    prev_op = op; prev_pc = R.pc;
    instr++;
    if (is_call(op)) { pending = 1; prev_taken = 0; if (op == 0x03) rprint(R.a); }
    else if (T[op].op == BAD) { pending = 2; prev_op = 256; }
    else {
        clocks += ref_step();
        prev_taken = taken;
        if (!fuzz && R.pc == prev_pc && T[op].op != RTS && T[op].op != RTI) { ended = "loop"; }
    }
    return 0;
}

int main(int argc, char **argv) {
    static uint8_t buf[1 << 20];
    static unsigned long long hit[16384], hit_steps[16384];
    if (argc < 3) { fprintf(stderr, "apple1_bench ROM.bin CFG [STATS.json] < keys\n"); return 2; }
    nkeys = fread(buf, 1, sizeof buf, stdin);
    keys = buf;
    load_rom(argv[1]);
    read_cfg(argv[2]);
    for (int i = 0; i < 16; i++) c_[i] = C(cells[i]);
    card_start();
    unsigned long long max = getenv("BENCH_MAX") ? strtoull(getenv("BENCH_MAX"), 0, 0) : 4000000000ULL;
    srand(getenv("BENCH_SEED") ? atoi(getenv("BENCH_SEED")) : 1);
    junk();
    restart();
    if (getenv("BENCH_MINE")) mine = strtoul(getenv("BENCH_MINE"), 0, 16);
    if (getenv("BENCH_WATCH")) watch_load(getenv("BENCH_WATCH"));
    if (getenv("BENCH_LOAD")) {
        char *name = strdup(getenv("BENCH_LOAD")), *at_ = strrchr(name, '@');
        unsigned to = strtoul(at_ + 1, 0, 16), start = strtoul(getenv("BENCH_START"), 0, 16);
        *at_ = 0;
        FILE *f_ = fopen(name, "rb");
        if (!f_) { fprintf(stderr, "cannot read %s\n", name); return 2; }
        for (int k; to < 65536 && (k = fgetc(f_)) != EOF; to++) if (to >> 8 != 0xFE) ram[to] = k;     /* (page $FE stays the ROM's own) */
        fclose(f_);
        if (!(timed = getenv("BENCH_TIMED"))) nkeys = 0;
        CELL(PCL) = start; CELL(PCH) = start >> 8;
        CELL(DF) = 0; CELL(IFL) = 4; CELL(CF) = 0; CELL(VC) = 1; CELL(KR) = 0;
        lcr = 3; pc = C("GO");
    }
    if (getenv("BENCH_FUZZ")) {
        fuzz = atoll(getenv("BENCH_FUZZ"));
        for (int i = 0; i < 256; i++) if (T[i].op != BAD) legal[nlegal++] = i;
        for (int i = 0; i < 65536; i++) ram[i] = legal[rand() % nlegal];
        CELL(PCL) = 0; CELL(PCH) = 3; CELL(CF) = 0; CELL(DF) = 0; CELL(IFL) = 4; CELL(VC) = 1; CELL(KR) = 0; CELL(KB) = 0x41;
        lcr = 3; pc = C("GO"); nkeys = 0;
    }
    if (getenv("BENCH_LOAD") || getenv("BENCH_FUZZ")) {             /* the page at the start is over */
        ram[0xFE00 + C("SDFLD")] = ram[0xFE00 + C("STQR")] = ram[0xFE00 + C("STON")] = 0;
        ram[0xFE00 + C("IOP")] = IO_PAGE;       /* and the menu too */
        ram[0xD012] = ram[0xD013] = 0;
    }
#ifdef KIM1
    if (getenv("BENCH_LOAD") || getenv("BENCH_FUZZ")) {             /* the ROM's own cells, as after a start */
        memset(ram + 0xFE00 + C("T"), 0, C("SIG1") - C("T"));
        ram[0xFE00 + C("VKEY")] = 0xFF; ram[0xFE00 + C("TTY")] = 1; CELL(KR) = 0;
    }
#endif
    int hits = getenv("BENCH_HIT") != 0;
    unsigned now = 0, menu = C("ASK"), chosen = C("AGAIN1");
    while (steps - wait_steps < max) {
        if (s == DISP && jump_taken()) {
            if (boundary(ram[mar])) { if (s == FETCH) continue; break; }
            if (!strcmp(ended, "loop")) break;
        }
        if (watch) watch_step();
        if (s == FETCH && pc == menu && !rx_ready) { rx_ready = 1; rx_byte = IO_PAGE == 0x17 ? '2' : '1'; }      /* the ROM's menu: which computer? */
        if (s == FETCH && pc == chosen) { if (menu_from >= 0) out_len = menu_from; menu_from = -1; fresh = 1; }     /* the tests see nothing of the menu, nor of the clean screen behind it */
        if (s == FETCH) { at = now = pc; if (hits) hit[now]++; }
        if (hits) hit_steps[now]++;
        step();
        if (faults) { ended = "fault"; break; }
    }
    if (!pending && strcmp(ended, "loop") && strcmp(ended, "budget")) { compare_all("at the end"); compare_out(); }
    fwrite(out, 1, out_len, stdout);
    if (argc > 3) {
        FILE *f_ = fopen(argv[3], "w");
        fprintf(f_, "{\"ended\":\"%s\",\"pc\":%u,\"steps\":%llu,\"instr\":%llu,\"clocks\":%llu,\"lost\":%ld,\"started\":%llu,\"own_page\":%llu,\"looks\":%lld,\n \"ops\":[", ended, R.pc, steps - wait_steps, instr, clocks, lost, started_at, own_page, looks);
        for (int i = 0; i < 256; i++) fprintf(f_, "%s[%llu,%llu,%llu,%llu,%llu,%llu]", i ? "," : "", opn[i][0], opsteps[i][0], opclocks[i][0], opn[i][1], opsteps[i][1], opclocks[i][1]);
        fprintf(f_, "],\n \"names\":[");
        for (int i = 0; i < 256; i++) fprintf(f_, "%s[\"%s\",%d]", i ? "," : "", names[T[i].op], T[i].mode);
        fprintf(f_, "]}\n");
        fclose(f_);
    }
    if (hits) {
        FILE *f_ = fopen(getenv("BENCH_HIT"), "wb");
        fwrite(hit, 8, 16384, f_); fwrite(hit_steps, 8, 16384, f_);
        fclose(f_);
    }
    if (getenv("BENCH_DUMP")) { FILE *f_ = fopen(getenv("BENCH_DUMP"), "wb"); fwrite(ram, 1, 65536, f_); fclose(f_); }
    if (getenv("BENCH_TRACE")) {
        FILE *f_ = fopen(getenv("BENCH_TRACE"), "w");
        for (unsigned long long i = instr > 200 ? instr - 200 : 0; i < instr; i++) {
            cpu *r = &trail[i & 255].r;
            fprintf(f_, "%04X  %02X %02X %02X  %s  A=%02X X=%02X Y=%02X S=%02X P=%02X\n", r->pc, trail[i & 255].b[0], trail[i & 255].b[1], trail[i & 255].b[2],
                    names[T[trail[i & 255].b[0]].op], r->a, r->x, r->y, r->s, r->p);
        }
        fclose(f_);
    }
    fprintf(stderr, "%s at %04X: %llu steps, %llu instructions, %llu clocks, %ld sectors read, %ld written, %ld lost\n",
            ended, R.pc, steps - wait_steps, instr, clocks, card.reads, card.writes, lost);
    if (own_page) fprintf(stderr, "page $FE was touched %llu times\n", own_page);
    if (card.wrong) fprintf(stderr, "card: %ld things wrong\n", card.wrong);
    card_end();
    return card.wrong || faults ? 1 : 0;
}
