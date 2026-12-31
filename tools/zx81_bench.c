/* ROM bank 15 and a second ZX81 beside it, as a library for tools/zx81.py.

   cc -O2 -shared -fPIC -o bench.so tools/zx81_bench.c

   The machine is tools/model.c: the ROM, step by step, with a UART whose line takes its time both ways, and the strict card.
   The second ZX81 is tools/zx81_ref.h: a Z80 of its own, the ZX81's own ROM and what the hardware does, with the true time of
   every instruction. It knows nothing of the ROM bank.

   zb_ is the machine and zr_ is the reference. */
#define main model_main
#include "model.c"
#undef main
#include "zx81_ref.h"

/* ---------------------------------------------------------------- the machine */
static uint8_t queue[1 << 20];
static unsigned long long prof[16384];

void zb_start(const char *path, int seed) {
    load_rom(path);
    srand(seed);
    for (unsigned i = 0; i < sizeof ram; i++) ram[i] = rand();
    mar = rand() & 0xFFFF; a = rand() & 255; cy = rand() & 1;
    char_steps = 640;                   /* 115,200 baud */
    slow_uart = deep = 1;
    minds = 4;
    line = queue;
    line_at = line_len = 0;
    s = FETCH; pc = 0; speed_mode = 0; rx_ready = 0; lcr = 0;
    ncame = 0; to_send = nout = 0; stop = 0; room = 1; trigger = 1; flow = 0;
    out_len = 0; lost = 0; faults = 0; steps = 0; sent_at = written_at = next_in = 0;
    memset(prof, 0, sizeof prof);
}
void zb_reset(void) { s = FETCH; pc = 0; lcr = 0; speed_mode = 0; ncame = 0; nout = 0; stop = 0; flow = 0; }
void zb_send(const uint8_t *p, size_t n) {
    if (line_at == line_len) { line_at = line_len = 0; if (next_in < steps + char_steps) next_in = steps + char_steps; }
    memcpy(queue + line_len, p, n);
    line_len += n;
}
static void go(void) {
    if (s == FETCH) at = pc;
    prof[at]++;
    step();
}
void zb_steps(unsigned long long n) { while (n--) go(); }
/* Until the ROM comes to an address. Gives the steps, or -1 */
long long zb_until(unsigned address, unsigned long long most) {
    unsigned long long from = steps;
    while (steps - from < most) { go(); if (s == FETCH && pc == address) return steps - from; }
    return -1;
}
uint8_t *zb_ram(void) { return ram; }
uint8_t *zb_out(void) { return out; }
size_t zb_out_len(void) { return out_len; }
long zb_lost(void) { return lost; }
long zb_faults(void) { return faults + card.wrong; }
unsigned long long zb_now(void) { return steps; }
unsigned long long *zb_prof(void) { return prof; }
int zb_line_idle(void) { slow_uart_catch_up(); return !nout && steps >= sent_at; }
unsigned long long zb_gap(void) { return gap; }
unsigned zb_pc(void) { return pc; }
unsigned zb_mar(void) { return mar; }
unsigned zb_a(void) { return a; }

/* the card: the file with it, or 0 for none */
void zb_card(const char *image) {
    for (int i = 0; i < KEPT; i++) if (card.sec[i]) { free(card.sec[i]); card.sec[i] = 0; }
    memset(&card, 0, sizeof card);
    card.there = 1;
    card.in = image != 0;
    card.cs = card.clk = card.mosi = 1;
    card.size = 8388608UL;
    card.ncr = 1; card.tok = 2; card.busy = 20; card.tries = 3;
    card_power();
    if (image) card_load(image);
}
int zb_sector(unsigned long n, uint8_t *to) { if (!card.sec[n]) return 0; memcpy(to, card.sec[n], 512); return 1; }

/* ---------------------------------------------------------------- the reference */
void zr_start(const uint8_t *rom8k) { zx_reset(rom8k); memset(matrix, 0, sizeof matrix); pictures = 0; }
void zr_key(int c, int down) { zx_key(c, down); }
void zr_run(unsigned long long t) { unsigned long long to = now + t; while (now < to) zx_step(); }
/* Until it comes to an address, or the time is over. Gives how long it was */
long long zr_until(unsigned address, unsigned long long most) {
    unsigned long long from = now;
    while (now - from < most) { if (R.pc == address) return now - from; zx_step(); }
    return -1;
}
void zr_load(const uint8_t *p, size_t n) { zx_load(p, n); }
uint8_t *zr_ram(void) { return rmem; }
unsigned zr_pc(void) { return R.pc; }
unsigned long long zr_now(void) { return now; }
long zr_pictures(void) { return pictures; }
