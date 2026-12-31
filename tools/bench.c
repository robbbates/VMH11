/* The whole board, from the fuses of its eight GALs, with any wire or leg of it broken.

   tools/break.py puts this file after what tools/fuses.py makes of gal/*.jed and after a table of
   every chip's legs, which it takes from tools/kicad_design.py: the same table that draws the
   schematic. So nothing here says what an instruction means, or which pin a wire goes to.

   A NODE is a piece of copper: a net of the board, or one leg that has come away from its net.
   L[chip][pin] is the node a leg is on. Everything that is broken is broken there:
     stuck    the node has one level, whatever drives it
     cut      the leg gets a node of its own, with nothing else on it
     joined   two nets are one node
     swapped  a chip's logic is given the legs of another socket
     absent   nothing drives from it
   A node that nothing drives takes the level it is pulled to by a resistor, if it has one. If
   not, it FLOATS: at 0, at 1, at the level it had (which is what an ATF22V10C's pin keepers
   do), or at random, as each run is told. A node that is driven to both levels at once is a
   FIGHT: low wins, or high wins, as each run is told. A real chip pulls down several times as hard as it
   pulls up, so low is the likely one.

   There are no delays here: every signal has settled before the next edge of the clock.

   The UART is the TL16C550C as its datasheet has it, with every bit on the wire: divisor, word
   length, parity, stop bits, break, FIFOs, the loop inside, flow control. The terminal listens at
   115,200 baud, 8 bits, no parity, whatever the UART does, as a real one would.

   One line in, one line out. The words of a line in are in main(). */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>

enum { ROM = CHIPS, RAM, UART, ALL };
#define IN(chip, pin) v[L[chip][pin]]

static uint8_t rom[524288], ram[131072];
static int bank = 28, fight, floats = 'k', gone[ALL];
static int forced[MAXN];                        /* -1, or the level it is stuck at */
static int pull[MAXN];                          /* -1, or the level a resistor gives it */
static int list[MAXN], nlist;                   /* the nodes with more than one driver, or none, or a fault */
static uint8_t old[MAXN], rnd[MAXN], drivers[MAXN];
static long long now, fights, unsettled;
static uint32_t dice = 1;
static unsigned roll(void) { dice ^= dice << 13; dice ^= dice >> 17; dice ^= dice << 5; return dice; }

static int CLK_, RST_, SIN_;                    /* what comes from outside: the clock, reset, the terminal's line */

/* ------------------------------------------------------------ the UART */
static struct {
    unsigned ier, lcr, mcr, scr, dll, dlm, lsr, delta, was;     /* lsr: only bits 1 to 4 */
    int fifo, trigger;
    uint8_t tx[16], rx[16]; int ntx, nrx;
    int tsr, tbits; long tleft;                 /* the frame going out, how many bits are left, time to the next */
    int rstate, rbits, rsr; long rleft; int wait_high;
    int reading, writing, ra, wa, wd, rts_off;
    unsigned addr; int sel, xin, reset;
} u;

static long bit_time(void) { long d = u.dll | u.dlm << 8; return d ? 16 * d : 0; }
static int word(void) { return 5 + (u.lcr & 3); }
static int parity_of(unsigned c) { if (u.lcr & 0x20) return !(u.lcr & 0x10); int p = __builtin_popcount(c) & 1; return u.lcr & 0x10 ? p : !p; }
static int line_out(void) { return u.tbits ? u.tsr & 1 : 1; }
static int cts_ok(void) { return u.mcr & 0x10 ? u.mcr >> 1 & 1 : !IN(UART, 40); }
static int rts_on(void) { return (u.mcr >> 1 & 1) && !((u.mcr & 0x20) && u.rts_off); }

static void uart_reset(void) {
    unsigned scr = u.scr, dll = u.dll, dlm = u.dlm;
    int xin = u.xin;
    memset(&u, 0, sizeof u);
    u.scr = scr; u.dll = dll; u.dlm = dlm; u.xin = xin; u.trigger = 1;
}
static unsigned msr_now(void) {
    if (u.mcr & 0x10) return (u.mcr & 2) << 3 | (u.mcr & 1) << 5 | (u.mcr & 4) << 4 | (u.mcr & 8) << 4;
    return !IN(UART, 40) << 4 | !IN(UART, 41) << 5 | !IN(UART, 43) << 6 | !IN(UART, 42) << 7;
}
static unsigned uart_value(unsigned r) {
    if (r == 0) return u.lcr & 0x80 ? u.dll : u.rx[0];
    if (r == 1) return u.lcr & 0x80 ? u.dlm : u.ier;
    if (r == 2) return (u.fifo ? 0xC0 : 0) | 1;
    if (r == 3) return u.lcr;
    if (r == 4) return u.mcr;
    if (r == 5) return (u.nrx > 0) | u.lsr | (u.ntx == 0) << 5 | (u.ntx == 0 && !u.tbits) << 6;
    if (r == 6) return msr_now() | u.delta;
    return u.scr;
}
static void uart_was_read(unsigned r) {         /* what a read does to the chip, as it ends */
    if (r == 0 && !(u.lcr & 0x80) && u.nrx) {
        memmove(u.rx, u.rx + 1, 15); u.nrx--;
        if (!u.nrx) u.rts_off = 0;
    }
    if (r == 5) u.lsr = 0;
    if (r == 6) u.delta = 0;
}
static void uart_write(unsigned r, unsigned d) {
    static const int level[4] = {1, 4, 8, 14};
    if (r == 0 && u.lcr & 0x80) u.dll = d;
    else if (r == 0) { if (u.fifo) { if (u.ntx < 16) u.tx[u.ntx++] = d; } else { u.tx[0] = d; u.ntx = 1; } }
    else if (r == 1 && u.lcr & 0x80) u.dlm = d;
    else if (r == 1) u.ier = d & 15;
    else if (r == 2) {
        if ((d & 1) != (unsigned)u.fifo) u.nrx = u.ntx = 0;
        u.fifo = d & 1;
        if (u.fifo) { u.trigger = level[d >> 6]; if (d & 2) u.nrx = u.rts_off = 0; if (d & 4) u.ntx = 0; } else u.trigger = 1;
    } else if (r == 3) u.lcr = d;
    else if (r == 4) u.mcr = d & 0x3F;
    else if (r == 7) u.scr = d;
}
static void uart_receive(int c, int bad) {
    if (u.fifo ? u.nrx == 16 : u.nrx == 1) { u.lsr |= 2; if (!u.fifo) u.rx[0] = c; }
    else u.rx[u.nrx++] = c;
    if (bad) u.lsr |= c ? 8 : 0x18;
    if (u.fifo && u.nrx >= u.trigger) u.rts_off = 1;
}
static void uart_tick(int receiver) {           /* one rise of XIN */
    long t = bit_time();
    if (!t) return;
    if (u.tbits) { if (--u.tleft <= 0) { u.tsr >>= 1; u.tbits--; u.tleft = t; } }
    if (!u.tbits && u.ntx && (!(u.mcr & 0x20) || cts_ok())) {
        unsigned c = u.tx[0] & ((1 << word()) - 1);
        memmove(u.tx, u.tx + 1, 15); u.ntx--;
        int n = 1;
        u.tsr = 0;                              /* the start bit, then the character */
        u.tsr |= c << n; n += word();
        if (u.lcr & 8) u.tsr |= parity_of(c) << n++;
        u.tsr |= 3 << n; n += u.lcr & 4 ? 2 : 1;
        u.tbits = n; u.tleft = t;
    }
    if (!receiver) return;
    int line = u.mcr & 0x10 ? line_out() : IN(UART, 11);
    if (u.wait_high) { if (line) u.wait_high = 0; return; }
    if (!u.rstate) { if (!line) { u.rstate = 1; u.rleft = t / 2; u.rbits = 0; u.rsr = 0; } return; }
    if (--u.rleft > 0) return;
    u.rleft = t;
    if (u.rstate == 1) { u.rstate = line ? 0 : 2; return; }
    int data = word(), all = data + (u.lcr & 8 ? 1 : 0);
    if (u.rbits < all) { u.rsr |= line << u.rbits++; return; }
    uart_receive(u.rsr & ((1 << data) - 1), !line);
    u.rstate = 0; u.wait_high = !line;
}

/* ------------------------------------------------------------ the terminal */
static uint8_t *said; static long nsaid, room;
static const uint8_t *keys; static long nkeys, akey; static long long key_at; static int kbits, ksr;
static struct { int on; long t; int c, n; } ear;
static long long last_said;
static void say(int c) { if (nsaid == room) said = realloc(said, room = room ? room * 2 : 4096); said[nsaid++] = c; last_said = now; }
static void terminal(void) {
    int line = v[N_SOUT];
    if (!ear.on) { if (!line) { ear.on = 1; ear.t = 32; ear.n = -1; ear.c = 0; } }
    else if (ear.on == 2) { if (line) ear.on = 0; }
    else if (--ear.t <= 0) {
        ear.t = 64;
        if (ear.n < 0) { if (line) ear.on = 0; else ear.n = 0; }
        else if (ear.n < 8) ear.c |= line << ear.n++;
        else { if (line) say(ear.c); else say(0xFF); ear.on = line ? 0 : 2; }           /* no stop bit: a terminal shows junk */
    }
    if (kbits) { if (now >= key_at) { SIN_ = ksr & 1; ksr >>= 1; kbits--; key_at += 64; } }
    else if (akey < nkeys && now >= key_at && !v[N_RTS]) {
        if (keys[akey] == 0xFD) { if (nsaid > 2 && said[nsaid - 1] == ' ' && said[nsaid - 2] == '>' && now > last_said + 500) akey++; }  /* wait for the menu */
        else if (keys[akey] == 0xFE) { akey++; key_at = now + 2000000; }     /* a pause */
        else { ksr = 1 << 9 | keys[akey++] << 1; kbits = 10; key_at = now; }
    }
}

/* ------------------------------------------------------------ the board */
static void byte_out(int chip, const int *pins, unsigned b) { for (int i = 0; i < 8; i++) ADD(L[chip][pins[i]], b >> i & 1); }
static unsigned byte_in(int chip, const int *pins, int n) { unsigned b = 0; for (int i = 0; i < n; i++) b |= (unsigned)IN(chip, pins[i]) << i; return b; }
static const int MA[17] = {12, 11, 10, 9, 8, 7, 6, 5, 27, 26, 23, 25, 4, 28, 3, 31, 2};         /* RAM's address legs */
static const int FA[19] = {12, 11, 10, 9, 8, 7, 6, 5, 27, 26, 23, 25, 4, 28, 29, 3, 2, 30, 1};  /* the flash's */
static const int MD[8] = {13, 14, 15, 17, 18, 19, 20, 21}, UD[8] = {2, 3, 4, 5, 6, 7, 8, 9};

static int selected(void) { return IN(UART, 14) && IN(UART, 15) && !IN(UART, 16); }     /* CS0, CS1, /CS2 */
static int asked(void) { return u.sel && (!IN(UART, 24) || IN(UART, 25)); }             /* /RD1, RD2 */
static int told(void) { return u.sel && (!IN(UART, 20) || IN(UART, 21)); }              /* /WR1, WR2 */

/* A chip on the header, J4, that keeps hold of the bus: when it should not, or always */
static int guest, guest_says;                   /* 0: nothing on it. 1: never lets go. 2: talks whenever /RD is low.
                                                   3: talks at all 16 addresses of IO, and not only at its own eight */
static int guest_talks(void) { return guest == 1 || guest >= 2 && !v[node[N_RD]] && (guest == 2 || v[node[N_IO]]); }

/* plain=1: the UART as tools/sim.py and tools/model.c's trace have it. It takes no time */
static int plain; static unsigned plain_lcr;
static unsigned plain_value(unsigned r) { return r == 5 ? 0x20 | (akey < nkeys) : r == 3 ? plain_lcr : r == 0 && akey < nkeys ? keys[akey] : 0; }

static void others(void) {                      /* everything on the board that is not a GAL */
    ADD(N_RST, RST_);
    ADD(N_RESET, !v[N_RST]);
    for (int i = 0; i < 5; i++) ADD(N_BANK0 + i, bank >> i & 1);
    ADD(N_SIN, SIN_); ADD(N_CTS, 0);
    if (!gone[ROM] && !IN(ROM, 22) && !IN(ROM, 24)) byte_out(ROM, MD, rom[byte_in(ROM, FA, 19)]);
    if (!gone[RAM] && !IN(RAM, 22) && IN(RAM, 30) && !IN(RAM, 24) && IN(RAM, 29)) byte_out(RAM, MD, ram[byte_in(RAM, MA, 17)]);
    if (guest && guest_talks()) for (int i = 0; i < 8; i++) ADD(node[N_D0 + i], guest_says >> i & 1);
    if (gone[UART]) return;
    if (!IN(UART, 28)) { u.addr = IN(UART, 31) | IN(UART, 30) << 1 | IN(UART, 29) << 2; u.sel = selected(); }
    if (asked()) byte_out(UART, UD, plain ? plain_value(u.addr) : uart_value(u.addr));
    else if (plain && IN(UART, 14) && !IN(UART, 24)) byte_out(UART, UD, 0xFF);          /* (the header's addresses) */
    int loop = u.mcr >> 4 & 1;
    ADD(L[UART][13], loop ? 1 : u.lcr & 0x40 ? 0 : line_out());
    ADD(L[UART][36], loop || !rts_on());
    ADD(L[UART][37], loop || !(u.mcr & 1));
    ADD(L[UART][38], loop || !(u.mcr & 4));
    ADD(L[UART][35], loop || !(u.mcr & 8));
    ADD(L[UART][33], !plain && (u.ier & 1 && u.nrx >= (u.fifo ? u.trigger : 1) || u.ier & 2 && !u.ntx || u.ier & 4 && u.lsr || u.ier & 8 && u.delta));    /* (a DISP with F0 on looks at it) */
}
static void resolve(void) {
    for (int i = 0; i < nlist; i++) {
        int n = list[i];
        if (forced[n] >= 0) v[n] = forced[n];
        else if (lo[n] && hi[n]) { v[n] = fight; fights++; }
        else if (lo[n]) v[n] = 0;
        else if (hi[n]) v[n] = 1;
        else if (pull[n] >= 0) v[n] = pull[n];
        else if (floats == 'r') v[n] = rnd[n];
        else if (floats != 'k') v[n] = floats - '0';
    }
}
#define EACH(F) F(SEQ) F(ALUL) F(ALUH) F(CTL) F(PCL) F(PCH) F(MARL) F(MARH)
static uint8_t leaf[MAXN];                      /* a change here changes nothing before the next edge: only chips' clocks and such are on it */
static void settle(void) {
    for (int turn = 0; turn < 40; turn++) {
        memcpy(old, v, MAXN);
        for (int i = 0; i < nlist; i++) lo[list[i]] = hi[list[i]] = 0;
        ADD(N_CLK, CLK_); ADD(N_UCLK, CLK_);
#define F(c) if (!gone[c] && reset_##c()) memset(reg[c], 0, 24);
        EACH(F)
#undef F
#define F(c) if (!gone[c]) settle_##c();
        EACH(F)
        others();
        long long before = fights;
        resolve();
        if (!memcmp(old, v, MAXN)) return;      /* (only a fight that is there when all is settled counts) */
        fights = before;
        int more = 0;
        for (int n = 0; n < MAXN; n++) more |= (old[n] ^ v[n]) & (leaf[n] ^ 1);
        if (!more) return;
        F(ALUL) F(ALUH) F(MARL)                 /* the byte on the bus has only now come to these: it saves a turn */
#undef F
    }
    unsettled++;
}
static void strobes(void) {                     /* RAM is written for as long as /WE is low. The UART takes a byte as its strobe ends */
    if (!gone[RAM] && !IN(RAM, 22) && IN(RAM, 30) && !IN(RAM, 29)) ram[byte_in(RAM, MA, 17)] = byte_in(RAM, MD, 8);
    if (gone[UART]) return;
    int rd = asked(), wr = told();
    if (plain) {
        if (u.writing && !wr && u.wa == 3) plain_lcr = u.wd;
        if (u.reading && (!rd || CLK_) && u.ra == 0 && akey < nkeys) akey++;     /* (each step is a read, as in the other two. Only random bytes do DISP here) */
        u.writing = u.reading = 0;
        if (wr) { u.writing = 1; u.wa = u.addr; u.wd = byte_in(UART, UD, 8); }
        if (rd) { u.reading = 1; u.ra = u.addr; }
        return;
    }
    if (IN(UART, 39)) { uart_reset(); return; }
    if (u.writing && (!wr || u.wa != (int)u.addr)) { uart_write(u.wa, u.wd); u.writing = 0; }
    if (u.reading && (!rd || u.ra != (int)u.addr)) { uart_was_read(u.ra); u.reading = 0; }
    if (wr) { u.writing = 1; u.wa = u.addr; u.wd = byte_in(UART, UD, 8); }
    if (rd) { u.reading = 1; u.ra = u.addr; }
    int x = IN(UART, 18);
    if (x && !u.xin) uart_tick(rclk_ok);
    u.xin = x;
    if (u.mcr & 0x20) u.delta &= ~1u;
    unsigned m = msr_now();
    u.delta |= (m ^ u.was) >> 4 & 11; if (u.was & ~m & 0x40) u.delta |= 4;
    u.was = m;
}
static void step(void) {
    static uint8_t next[CHIPS][24];
    uint8_t before[CHIPS];
#define F(c) if (!gone[c]) { memcpy(next[c], reg[c], 24); clock_##c(next[c]); }
    EACH(F)
#undef F
    for (int c = 0; c < CHIPS; c++) before[c] = IN(c, 1);
    if (floats == 'r') for (int i = 0; i < MAXN; i++) rnd[i] = roll() >> 7 & 1;
    CLK_ = 1; settle();
    int rose = 0;
    for (int c = 0; c < CHIPS; c++) if (c != CTL && !gone[c] && !before[c] && IN(c, 1)) { memcpy(reg[c], next[c], 24); rose = 1; }
    if (rose) settle();
    strobes();
    CLK_ = 0; settle();
    strobes();
    terminal();
    now++;
}
static unsigned pc(void) {                      /* where the program is, as a probe on the ROM's own address legs would have it */
    static const int PCN[14] = {W_PC0, W_PC1, W_PC2, W_PC3, W_PC4, W_PC5, W_PC6, W_PC7, W_PC8, W_PC9, W_PC10, W_PC11, W_PC12, W_PC13};
    unsigned a = 0;
    for (int i = 0; i < 14; i++) a |= (unsigned)v[NODE_OF(PCN[i])] << i;
    return a;
}

static unsigned number(const int *wires, int n) { unsigned a = 0; for (int i = 0; i < n; i++) a |= (unsigned)v[NODE_OF(wires[i])] << i; return a; }
static unsigned stage(void) { static const int S[6] = {W_S0, W_S1, W_S2, W_S3, W_S4, W_S5}; return number(S, 6); }
static unsigned mar(void) { static const int A[16] = {W_A0, W_A1, W_A2, W_A3, W_A4, W_A5, W_A6, W_A7, W_A8, W_A9, W_A10, W_A11, W_A12, W_A13, W_A14, W_A15}; return number(A, 16); }
static void write_state(FILE *g) {              /* (A does not show on its legs unless it talks: so out of the registers) */
    unsigned a = 0;
    for (int i = 0; i < 8; i++) a |= (unsigned)reg[i < 4 ? ALUL : ALUH][A_LEG[i]] << i;
    fprintf(g, "%03X %04X %02X %d %d\n", pc(), mar(), a, v[N_CY], stage());
}

static void quoted(const uint8_t *s, long n) {
    putchar('"');
    for (long i = 0; i < n; i++) {
        if (s[i] == '"' || s[i] == '\\') printf("\\%c", s[i]);
        else if (s[i] < 32 || s[i] > 126) printf("\\u%04x", s[i]);
        else putchar(s[i]);
    }
    putchar('"');
}

/* The words of a line in, in any order:
     bank=N       what the toggles say                      steps=N     stop after so many
     until=HEX    stop when this text has been said         most=N      or so many letters
     quiet=N      stop when nothing has been said for so many, and PC has stayed in 16 bytes for the last 60,000
     dead=N       stop when nothing has been said for so many, whatever PC does
     gone=C       chip C is not in its socket               swap=C,D    GAL C's logic is in D's socket, and D's in C's
     stuck=N:X    node N is at X                             cut=C.P     leg P of chip C is off the board
     join=N,M     two nodes are one                          float=X     0, 1, k (keeps) or r (random)
     giveup=N     stop when so many steps did not settle: an output feeds itself upside down, and the wire is neither high nor low
     fight=X      which level wins                           seed=N      what RAM and the registers wake up holding
     keys=HEX     what is typed. FE is a pause of 2,000,000 steps. FD: wait until "> " has been said
     count=N      measure for so many steps, after the first skip=N (100): how often each node rises
     guest=M:HEX  a chip on the header that keeps hold of the bus, in way M (see guest), and always says this byte
     plain=1      the UART takes no time and has no line: as tools/sim.py has it. With states:
     ram=FILE     what RAM holds at the start, 64K        states=FILE  PC, MAR, A, carry and the step's number after each step, as tools/model.c's
                  trace writes them. The first line is how it woke up: when the first FETCH begins
     trace=1      every address at which the program took an instruction, to standard error
   Out: a line of JSON. */
static char line[1 << 20];
int main(int argc, char **argv) {
    FILE *f = argc > 1 ? fopen(argv[1], "rb") : 0;
    if (!f || fread(rom, 1, sizeof rom, f) != sizeof rom) { fprintf(stderr, "bench FLASH.BIN < what to do\n"); return 2; }
    fclose(f);
    while (fgets(line, sizeof line, stdin)) {
        long long steps = 1000000, quiet = 0, dead = 0, count = 0; int seed = 1, trace = 0, nend = 0; long long giveup = 0; long most = 0; static uint8_t ending[256]; long long skip = 100;
        static uint8_t typed[1 << 16];
        int spare = NETS; const char *states, *image;
        memcpy(L, WIRED, sizeof L);
        memset(gone, 0, sizeof gone); memset(cx, 0, sizeof cx); memset(drivers, 0, sizeof drivers);
        for (int i = 0; i < MAXN; i++) forced[i] = pull[i] = -1, node[i] = i;
        pull[N_DSR] = pull[N_DCD] = pull[N_RI] = pull[N_SIN] = pull[N_IRQ] = 1; pull[N_CTS] = pull[N_UART_CS2] = 0;
        floats = 'k'; fight = 0; bank = 28; guest = plain = 0; plain_lcr = 0; states = 0; image = 0; nkeys = akey = 0; rclk_ok = 1;
        for (char *w = strtok(line, " \n"); w; w = strtok(0, " \n")) {
            char *x = strchr(w, '='); int a = 0, b = 0;
            if (!x) continue;
            *x++ = 0;
            if (!strcmp(w, "bank")) bank = atoi(x); else if (!strcmp(w, "steps")) steps = atoll(x);
            else if (!strcmp(w, "quiet")) quiet = atoll(x); else if (!strcmp(w, "dead")) dead = atoll(x);
            else if (!strcmp(w, "gone")) gone[atoi(x)] = 1;
            else if (!strcmp(w, "float")) floats = *x; else if (!strcmp(w, "fight")) fight = atoi(x);
            else if (!strcmp(w, "seed")) seed = atoi(x); else if (!strcmp(w, "count")) count = atoll(x);
            else if (!strcmp(w, "guest")) { guest = atoi(x); guest_says = strchr(x, ':') ? strtol(strchr(x, ':') + 1, 0, 16) : 0; }
            else if (!strcmp(w, "plain")) plain = atoi(x);
            else if (!strcmp(w, "ram")) image = x; else if (!strcmp(w, "states")) states = x;
            else if (!strcmp(w, "skip")) skip = atoll(x);
            else if (!strcmp(w, "trace")) trace = 1;
            else if (!strcmp(w, "giveup")) giveup = atoll(x);
            else if (!strcmp(w, "most")) most = atol(x);
            else if (!strcmp(w, "until")) for (; x[0] && x[1] && nend < 256; x += 2) { char h[3] = {x[0], x[1], 0}; ending[nend++] = strtol(h, 0, 16); }
            else if (!strcmp(w, "keys")) { for (; x[0] && x[1]; x += 2) { char h[3] = {x[0], x[1], 0}; typed[nkeys++] = strtol(h, 0, 16); } keys = typed; }
            else if (sscanf(x, "%d%*[.,:]%d", &a, &b) == 2) {
                if (!strcmp(w, "stuck")) forced[a] = b;
                else if (!strcmp(w, "cut")) { if (L[a][b] == N_BAUD) rclk_ok = 0; L[a][b] = spare++; }
                else if (!strcmp(w, "swap")) { uint8_t t[45]; memcpy(t, L[a], 45); memcpy(L[a], L[b], 45); memcpy(L[b], t, 45); }
                else if (!strcmp(w, "join")) {
                    if (a == N_BAUD || b == N_BAUD) rclk_ok = 0;
                    if (b == N_GND || b == N_VCC) { int t = a; a = b; b = t; }
                    for (int c = 0; c < ALL; c++) for (int p = 0; p < 45; p++) if (L[c][p] == b) L[c][p] = a;
                    for (int i = 0; i < MAXN; i++) if (node[i] == b) node[i] = a;
                    if (pull[a] < 0) pull[a] = pull[b];
                    drivers[a] = 2;
                } else { fprintf(stderr, "bench: %s?\n", w); return 2; }
            }
        }
        dice = seed * 2654435761u | 1;
        forced[N_GND] = 0; forced[N_VCC] = 1;
        if (forced[N_BAUD] >= 0) rclk_ok = 0;
        /* which nodes have just one driver that always drives? Those need no working out */
        for (int c = 0; c < CHIPS; c++) if (!gone[c]) for (int p = 14; p < 24; p++) if (DRIVES[c][p]) drivers[L[c][p]] += DRIVES[c][p];
        int outside[] = {N_CLK, N_UCLK, N_RST, N_RESET, N_BANK0, N_BANK0 + 1, N_BANK0 + 2, N_BANK0 + 3, N_BANK0 + 4, N_SIN, N_CTS};
        for (unsigned i = 0; i < sizeof outside / sizeof *outside; i++) drivers[node[outside[i]]]++;
        if (!gone[UART]) for (int i = 35; i < 39; i++) drivers[L[UART][i]]++;
        if (!gone[UART]) drivers[L[UART][13]]++;
        nlist = 0;
        for (int i = 0; i < spare; i++) if (node[i] == i && (drivers[i] != 1 || forced[i] >= 0)) { cx[i] = 1; list[nlist++] = i; }
        memset(leaf, 0, sizeof leaf);
        const int leaves[] = {N_CLK, N_UCLK, N_CLKD, N_WR, N_SOUT, N_RTS, N_DTR, N_OUT1, N_OUT2};
        for (unsigned i = 0; i < sizeof leaves / sizeof *leaves; i++) if (!cx[leaves[i]] && node[leaves[i]] == leaves[i]) leaf[leaves[i]] = 1;
        for (int i = 0; i < 131072; i++) ram[i] = roll() >> 5;
        for (int c = 0; c < CHIPS; c++) for (int p = 0; p < 24; p++) reg[c][p] = roll() >> 9 & 1;
        for (int i = 0; i < MAXN; i++) v[i] = roll() >> 6 & 1, rnd[i] = roll() >> 6 & 1;
        memset(&u, 0, sizeof u); u.scr = roll() & 255; u.dll = roll() & 255; u.dlm = roll() & 255; uart_reset();
        memset(&ear, 0, sizeof ear); nsaid = 0; now = fights = unsettled = 0; last_said = 0; kbits = 0; key_at = 0; SIN_ = 1;
        if (image) { FILE *g = fopen(image, "rb"); if (!g || fread(ram, 1, 65536, g) != 65536) { fprintf(stderr, "bench: cannot read %s\n", image); return 2; } fclose(g); }
        CLK_ = 0; RST_ = 0; settle(); strobes();
        for (int i = 0; i < 40; i++) step();
        RST_ = 1; settle();
        memset(&ear, 0, sizeof ear); nsaid = 0; now = fights = unsettled = 0; last_said = 0;
        long rises[MAXN] = {0}; uint8_t was[MAXN], ones[MAXN] = {0};
        long long window = 0; unsigned low = 0x3FFF, high = 0, all1 = 0x3FFF, all0 = 0x3FFF, first = 0x3FFF, last = 0;
        if (count) { for (long long i = 0; i < skip; i++) step(); memcpy(was, v, MAXN); steps = count; }
        else key_at = 100;
        const char *why = "steps";
        if (states) {
            FILE *g = fopen(states, "w");
            if (!g) { fprintf(stderr, "bench: cannot write %s\n", states); return 2; }
            for (int i = 0; i < 4 && stage() != FETCH; i++) step();
            write_state(g);
            for (long long i = 0; i < steps; i++) { step(); write_state(g); }
            fclose(g); steps = 0;
        }
        for (long long i = 0; i < steps; i++) {
            step();
            if (giveup && unsettled > giveup) { why = "oscillates"; break; }
            if (count) { for (int n = 0; n < NETS; n++) { rises[n] += v[n] > was[n]; ones[n] |= v[n]; } memcpy(was, v, MAXN); continue; }
            unsigned p = pc();
            if (trace && stage() == FETCH) fprintf(stderr, "%u\n", p);
            if (p < low) low = p;
            if (p > high) high = p;
            all1 &= p; all0 &= ~p;
            if (nend && nsaid >= nend && last_said == now - 1 && !memcmp(said + nsaid - nend, ending, nend)) { why = "until"; break; }
            if (most && nsaid >= most) { why = "talks"; break; }
            if (++window == 60000) {            /* has it been in one small place for the whole of this time? */
                first = low; last = high;
                if (quiet && high - low < 16 && now - last_said > quiet) { why = "waits"; break; }
                if (quiet && high - low < 16 && nsaid > 100) {   /* or in one small place, sending one letter for ever? */
                    int same = 1;
                    for (long k = nsaid - 60; k < nsaid; k++) same &= said[k] == said[nsaid - 1];
                    if (same) { why = "repeats"; break; }
                }
                window = 0; low = 0x3FFF; high = 0; all1 = all0 = 0x3FFF;
                if (dead && now - last_said > dead) { why = "silent"; break; }
            }
        }
        printf("{\"why\":\"%s\",\"steps\":%lld,\"low\":%u,\"high\":%u,\"high_bits\":%u,\"low_bits\":%u,\"fights\":%lld,\"unsettled\":%lld,\"said\":",
               why, now, why[0] == 's' ? first : low, why[0] == 's' ? last : high, all1, all0, fights, unsettled);
        quoted(said, nsaid);
        if (count) {
            printf(",\"rises\":[");
            for (int n = 0; n < NETS; n++) printf("%s%ld", n ? "," : "", node[n] == n ? rises[n] : rises[node[n]]);
            printf("],\"levels\":[");
            for (int n = 0; n < NETS; n++) printf("%s%d", n ? "," : "", rises[node[n]] ? 2 : was[node[n]]);
            printf("]");
        }
        printf("}\n"); fflush(stdout);
    }
    return 0;
}
