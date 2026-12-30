/* The model as a library, for tools/chip8.py: it runs CHIP-8's ROM bank a frame at a time, and writes down
   what every instruction of the game did, and how many steps it took.

   cc -O2 -shared -fPIC -o bench.so tools/chip8_bench.c

   Everything is tools/model.c's: the machine, the UART that takes time, the strict card and the strict panel. */
#define main model_main
#include "model.c"
#undef main

static uint8_t queue[1 << 20];
static unsigned at_step, at_frame, at_rest;    /* addresses in the ROM: the next instruction is got, a frame begins, it rests */
static unsigned c_v, c_il, c_pcl, c_time, c_tick, c_rc, c_waitk;        /* and cells */

/* one for each instruction of the game: how things stood before it */
struct note { uint16_t pc, i; uint8_t v[16], rc, waitk; uint32_t steps, counted; };
static struct note notes[1 << 16];
static int n_notes;
static unsigned long long rest_at;

void cb_start(const char *path, const char *watch_path, int seed, int panel) {
    load_rom(path);
    if (!watch) watch_load(watch_path);
    srand(seed);
    for (unsigned i = 0; i < sizeof ram; i++) ram[i] = rand();
    mar = rand() & 0xFFFF; a = rand() & 255; cy = rand() & 1;
    char_steps = 640;                   /* 115,200 baud */
    slow_uart = 1;
    minds = 4;
    line = queue;
    line_at = line_len = 0;
    s = FETCH; pc = 0; speed_mode = 0; rx_ready = 0; lcr = 0;
    ncame = 0; to_send = 0; stop = 0; room = 1; trigger = 1; flow = 0;
    out_len = 0; lost = 0; faults = 0; steps = 0; sent_at = written_at = next_in = 0;
    memset(&tm, 0, sizeof tm);
    tm.there = panel;
    if (panel) tm_wake();
}
void cb_names(const unsigned *n) {
    at_step = n[0]; at_frame = n[1]; at_rest = n[2];
    c_v = n[3]; c_il = n[4]; c_pcl = n[5]; c_time = n[6]; c_tick = n[7]; c_rc = n[8]; c_waitk = n[9];
}
void cb_send(const uint8_t *p, size_t n) {
    if (line_at == line_len) { line_at = line_len = 0; if (next_in < steps + char_steps) next_in = steps + char_steps; }
    memcpy(queue + line_len, p, n);
    line_len += n;
}
void cb_keys(unsigned mask) { tm.keys = mask; }
void cb_minds(long n) { minds = n; }

static void go(void) {
    watch_step();
    if (s == FETCH) at = pc;
    step();
}
void cb_steps(unsigned long long n) { while (n--) go(); }

/* Until the ROM comes to an address. Gives the steps, or -1 */
long long cb_until(unsigned address, unsigned long long most) {
    unsigned long long from = steps;
    while (steps - from < most) { go(); if (s == FETCH && pc == address) return steps - from; }
    return -1;
}

#define CELL(n) ram[0xFE00 + (n)]
/* On to the start of the next frame, with a note for each instruction. Gives how many steps the frame had */
long long cb_frame(unsigned long long most) {
    unsigned long long from = steps;
    n_notes = 0;
    rest_at = 0;
    while (steps - from < most) {
        go();
        if (s != FETCH) continue;
        if (pc == at_step && n_notes < 65536) {
            struct note *n = &notes[n_notes++];
            n->pc = CELL(c_pcl) | CELL(c_pcl + 1) << 8;
            n->i = CELL(c_il) | CELL(c_il + 1) << 8;
            for (int i = 0; i < 16; i++) n->v[i] = CELL(c_v + i);
            n->rc = CELL(c_rc);
            n->waitk = CELL(c_waitk);
            n->steps = steps - from;
            n->counted = CELL(c_tick) * 512 + CELL(c_time) * 2;
        }
        if (pc == at_rest && !rest_at) rest_at = steps;
        if (pc == at_frame) return steps - from;
    }
    return -1;
}
struct note *cb_notes(void) { return notes; }
int cb_n_notes(void) { return n_notes; }
long long cb_rested(void) { return rest_at ? (long long) (steps - rest_at) : 0; }       /* how much of the frame was left over */
uint8_t *cb_ram(void) { return ram; }
uint8_t *cb_out(void) { return out; }
size_t cb_out_len(void) { return out_len; }
long cb_lost(void) { return lost; }
long cb_faults(void) { return faults + card.wrong; }
unsigned long long cb_now(void) { return steps; }
int cb_quiet(void) { slow_uart_catch_up(); return line_at == line_len && !ncame && !to_send && steps >= sent_at; }

/* ---- the card. there = 0: no card at all */
void cb_card(const uint8_t *image, size_t n, int there) {
    for (int i = 0; i < KEPT; i++) if (card.sec[i]) { free(card.sec[i]); card.sec[i] = 0; }
    memset(&card, 0, sizeof card);
    card.there = 1;
    card.in = there;
    card.cs = card.clk = card.mosi = 1;
    card.size = 8388608UL;
    card.ncr = 1; card.tok = 2; card.busy = 20; card.tries = 3;
    card_power();
    for (size_t i = 0; i * 512 < n; i++) {
        int used = 0;
        for (int j = 0; j < 512; j++) used |= image[i * 512 + j];
        if (used) { card.sec[i] = malloc(512); memcpy(card.sec[i], image + i * 512, 512); }
    }
}
void cb_card_out(void) { card.in = 0; }
