/* A second RCA 1802 in plain C, written from RCA's User Manual for the CDP1802 (MPM-201) and not from the ROM: what 1802.asm is held against.
   It does one instruction, and says how many machine cycles that took. The outside (Q, the flags, the ports) is the bench's. */
#include <stdint.h>

typedef struct { uint16_t r[16]; uint8_t d, df, p, x, t, ie, q; } cpu1802;
static cpu1802 R;
static uint8_t rm[65536];                       /* its memory */
static struct { uint16_t at; } wrote[4];        /* what the last instruction stored */
static int nwrote;
static uint8_t ref_flags;                       /* EF1 is bit 0. 1: the line is low, which RCA calls EF = 1 */
static int ref_idle;                            /* the last one was IDL */
static uint8_t (*ref_inp)(int port);
static void (*ref_out)(int port, uint8_t v);

static int (*ref_rom)(unsigned at);              /* is that address one that cannot be written? */

static void ref_store(unsigned at, unsigned v) { if (ref_rom && ref_rom(at & 0xFFFF)) return; wrote[nwrote++].at = at; rm[at & 0xFFFF] = v; }

static void ref_add(unsigned a, unsigned b, unsigned c) { unsigned s = a + b + c; R.d = s; R.df = s >> 8; }

/* an interrupt: X and P go to T, and then P = 1, X = 2. One cycle, S3 */
static void ref_interrupt(void) { R.t = R.x << 4 | R.p; R.p = 1; R.x = 2; R.ie = 0; ref_idle = 0; }

static int ref_step(void) {
    unsigned code = rm[R.r[R.p]++], n = code & 15, v;
    nwrote = 0;
    ref_idle = 0;
    switch (code >> 4) {
    case 0x0: if (n) R.d = rm[R.r[n]]; else ref_idle = 1; return 2;
    case 0x1: R.r[n]++; return 2;
    case 0x2: R.r[n]--; return 2;
    case 0x3: {
        int yes = (n & 7) == 0 ? 1 : (n & 7) == 1 ? R.q : (n & 7) == 2 ? R.d == 0 : (n & 7) == 3 ? R.df : ref_flags >> (n & 3) & 1;
        if (yes != (n >> 3)) R.r[R.p] = (R.r[R.p] & 0xFF00) | rm[R.r[R.p]];
        else R.r[R.p]++;
        return 2;
    }
    case 0x4: R.d = rm[R.r[n]++]; return 2;
    case 0x5: ref_store(R.r[n], R.d); return 2;
    case 0x6:
        if (n == 0) R.r[R.x]++;
        else if (n < 8) { v = rm[R.r[R.x]++]; if (ref_out) ref_out(n, v); }
        else if (n > 8) { R.d = ref_inp ? ref_inp(n - 8) : 0xFF; ref_store(R.r[R.x], R.d); }
        return 2;
    case 0x7:
        switch (n) {
        case 0x0: case 0x1: v = rm[R.r[R.x]++]; R.x = v >> 4; R.p = v & 15; R.ie = n == 0; return 2;
        case 0x2: R.d = rm[R.r[R.x]++]; return 2;
        case 0x3: ref_store(R.r[R.x]--, R.d); return 2;
        case 0x4: ref_add(rm[R.r[R.x]], R.d, R.df); return 2;
        case 0x5: ref_add(rm[R.r[R.x]], R.d ^ 255, R.df); return 2;
        case 0x6: v = R.d | R.df << 8; R.df = v & 1; R.d = v >> 1; return 2;
        case 0x7: ref_add(R.d, rm[R.r[R.x]] ^ 255, R.df); return 2;
        case 0x8: ref_store(R.r[R.x], R.t); return 2;
        case 0x9: R.t = R.x << 4 | R.p; ref_store(R.r[2], R.t); R.x = R.p; R.r[2]--; return 2;
        case 0xA: R.q = 0; return 2;
        case 0xB: R.q = 1; return 2;
        case 0xC: ref_add(rm[R.r[R.p]++], R.d, R.df); return 2;
        case 0xD: ref_add(rm[R.r[R.p]++], R.d ^ 255, R.df); return 2;
        case 0xE: v = R.d << 1 | R.df; R.df = v >> 8; R.d = v; return 2;
        default:  ref_add(R.d, rm[R.r[R.p]++] ^ 255, R.df); return 2;
        }
    case 0x8: R.d = R.r[n]; return 2;
    case 0x9: R.d = R.r[n] >> 8; return 2;
    case 0xA: R.r[n] = (R.r[n] & 0xFF00) | R.d; return 2;
    case 0xB: R.r[n] = (R.r[n] & 0x00FF) | R.d << 8; return 2;
    case 0xC: {
        int yes;
        switch (n) {
        case 0x0: yes = 1; break;       case 0x1: yes = R.q; break;     case 0x2: yes = !R.d; break;    case 0x3: yes = R.df; break;    /* LBR LBQ LBZ LBDF */
        case 0x9: yes = !R.q; break;    case 0xA: yes = R.d; break;     case 0xB: yes = !R.df; break;                                   /* LBNQ LBNZ LBNF */
        case 0x4: return 3;                                                                                                             /* NOP */
        case 0x5: if (!R.q) R.r[R.p] += 2; return 3;                                                                                    /* LSNQ */
        case 0x6: if (R.d) R.r[R.p] += 2; return 3;                                                                                     /* LSNZ */
        case 0x7: if (!R.df) R.r[R.p] += 2; return 3;                                                                                   /* LSNF */
        case 0x8: R.r[R.p] += 2; return 3;                                                                                              /* LSKP */
        case 0xC: if (R.ie) R.r[R.p] += 2; return 3;                                                                                    /* LSIE */
        case 0xD: if (R.q) R.r[R.p] += 2; return 3;                                                                                     /* LSQ */
        case 0xE: if (!R.d) R.r[R.p] += 2; return 3;                                                                                    /* LSZ */
        default:  if (R.df) R.r[R.p] += 2; return 3;                                                                                    /* LSDF */
        }
        if (yes) { unsigned at = R.r[R.p]; R.r[R.p] = rm[at] << 8 | rm[(at + 1) & 0xFFFF]; }
        else R.r[R.p] += 2;
        return 3;
    }
    case 0xD: R.p = n; return 2;
    case 0xE: R.x = n; return 2;
    default:
        switch (n) {
        case 0x0: R.d = rm[R.r[R.x]]; return 2;
        case 0x1: R.d |= rm[R.r[R.x]]; return 2;
        case 0x2: R.d &= rm[R.r[R.x]]; return 2;
        case 0x3: R.d ^= rm[R.r[R.x]]; return 2;
        case 0x4: ref_add(rm[R.r[R.x]], R.d, 0); return 2;
        case 0x5: ref_add(rm[R.r[R.x]], R.d ^ 255, 1); return 2;
        case 0x6: R.df = R.d & 1; R.d >>= 1; return 2;
        case 0x7: ref_add(R.d, rm[R.r[R.x]] ^ 255, 1); return 2;
        case 0x8: R.d = rm[R.r[R.p]++]; return 2;
        case 0x9: R.d |= rm[R.r[R.p]++]; return 2;
        case 0xA: R.d &= rm[R.r[R.p]++]; return 2;
        case 0xB: R.d ^= rm[R.r[R.p]++]; return 2;
        case 0xC: ref_add(rm[R.r[R.p]++], R.d, 0); return 2;
        case 0xD: ref_add(rm[R.r[R.p]++], R.d ^ 255, 1); return 2;
        case 0xE: R.df = R.d >> 7; R.d <<= 1; return 2;
        default:  ref_add(R.d, rm[R.r[R.p]++] ^ 255, 1); return 2;
        }
    }
}
