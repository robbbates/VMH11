/* A second ZX81, in plain C, to hold ROM bank 15 against. It knows nothing of zx81.asm: it is made of tools/z80_ref.h
   and of what the ZX81's hardware does, and it runs the ZX81's own ROM and measures time in clock periods of 3.25 MHz.

   What the hardware does, as far as a program can notice it:

     A television line takes 207 clock periods, and a frame 310 lines in Britain.
     OUT ($FE)  from now on every line ends with an NMI. OUT ($FD) stops that.
     HALT       waits for the next NMI.
     An NMI takes 11 periods to come in, and the wait logic holds the Z80 up for the 15 of the line's pulse.
     IN with bit 0 of the address low reads the keys: each of the eight address lines A8 to A15 that is low adds a half row,
                and a key that is down makes its bit 0. Bit 6 is 1 in Britain. Bit 7 is the tape: here, silence.
     EI         comes just before the picture: JP (HL) then "runs" the screen in the top half of memory, where the hardware
                turns the characters into dots and the ends of the lines into interrupts. That is not done dot by dot
                here. The picture is taken from memory in one go, the time it takes goes by, and then things are as the
                last interrupt leaves them: HL is after the last end of a line, and the subroutine returns. */

#define LINE_T 207
static int nmi_on, halted, eis;
static unsigned long long now, tv_line;                 /* the time, and when the line ends */
static uint8_t matrix[8];                               /* for each half row, a bit that is 1 for a key that is down */
static uint8_t picture[24][32];                         /* what is on the screen */
static int width[24];                                   /*   and how many characters of each line there are */
static long pictures, blanks;                           /* how many times a picture was shown, and the lines above or below */

static uint8_t port_in(uint16_t port) {
    uint8_t v = 0;
    if (port & 1) return 0xFF;
    for (int i = 0; i < 8; i++) if (!(port >> (8 + i) & 1)) v |= matrix[i];
    return 0x60 | (~v & 0x1F);
}
static void port_out(uint16_t port) {
    if (!(port & 1)) { if (!nmi_on) tv_line = now + LINE_T; nmi_on = 1; }       /* A0 low */
    else if (!(port & 2)) nmi_on = 0;                                           /* A1 low */
}
static void ei_done(void) { eis = 1; }
#define PORT_IN(port) port_in(port)
#define PORT_OUT(port, v) port_out(port)
#define EI_DONE() ei_done()
#define DI_DONE() ((void)0)
#include "z80_ref.h"

/* EI at $02B8, which always comes from a CALL $02B5. B = how many ends of lines there are to show, and C is how many
   television lines are left of the first one. In FAST the blank lines are B = 1, C = as many as there are */
static void show(void) {
    uint16_t at = R.h << 8 | R.l;
    long lines = R.c + (R.b - 1) * 8L;
    if (R.b == 1) { blanks++; at++; }                           /* only the end of the line at the top or the bottom */
    else {
        pictures++;
        memset(picture, 0, sizeof picture);
        memset(width, 0, sizeof width);
        for (int row = -1, col = 0, left = R.b; left && row < 24; ) {
            uint8_t c = rmem[at++ & 0x7FFF];
            if (c & 0x40) { row++; col = 0; left--; continue; }
            if (row >= 0 && col < 32) { picture[row][col++] = c; width[row] = col; }
            else if (++col > 40) { row++; col = 0; left--; }
        }
        at |= 0x8000;
    }
    setrp(2, at);
    now += lines * LINE_T;
    R.b = 0; R.c = 8;
    R.pc = pop();
}

/* One instruction, or an NMI. The time goes on. Returns the clock periods that the program itself got */
static int zx_step(void) {
    int t;
    if (nmi_on && now >= tv_line) {
        tv_line += LINE_T;
        if (rmem[R.pc] == 0x76) R.pc++;                         /* out of HALT */
        push(R.pc);
        R.pc = 0x66;
        now += 11 + 15;
        return 0;
    }
    if (rmem[R.pc] == 0x76) {
        if (nmi_on) { now = tv_line; return 0; }
        halted = 1; now += 4; return 0;                         /* for ever: nothing will come */
    }
    eis = 0;
    t = ref_step();
    now += t;
    if (eis) show();
    return t;
}

static void zx_reset(const uint8_t *rom8k) {
    memset(&R, 0, sizeof R);
    memset(rmem, 0, sizeof rmem);
    memcpy(rmem, rom8k, 8192);
    nmi_on = halted = 0; now = 0;
}

/* A program from a .P file, put where LOAD would have put it. LOAD comes to $0347 with nothing done yet, and ends at $0207 */
static void zx_load(const uint8_t *p, size_t n) {
    if (n > 0x8000 - 0x4009) n = 0x8000 - 0x4009;
    memcpy(rmem + 0x4009, p, n);
    R.pc = 0x207;
}

/* Which keys are down. The half rows, in the order of A8 to A15; the first key of each is bit 0. ^ is SHIFT, / is
   NEWLINE, _ is SPACE */
static const char zx_keys[] = "^ZXCVASDFGQWERT1234509876POIUY/LKJH_.MNB";
static void zx_key(int c, int down) {
    const char *at = c ? strchr(zx_keys, c) : 0;
    if (!at) return;
    int k = (int)(at - zx_keys);
    if (down) matrix[k / 5] |= 1 << k % 5; else matrix[k / 5] &= ~(1 << k % 5);
}
