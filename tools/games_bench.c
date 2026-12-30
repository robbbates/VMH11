/* The model as a library, for tools/test_reversi.py and tools/test_chess.py: it runs a game's ROM.

   cc -O2 -shared -fPIC -o build/games_bench.so tools/games_bench.c

   Everything is tools/model.c's: the machine, and the UART that takes time. This only adds what a test wants to do from
   outside: send keys, run until the ROM comes to an address, look at RAM, and call one routine of the ROM by
   itself. */
#define main model_main
#include "model.c"
#undef main

static uint8_t queue[1 << 16];

void gb_start(const char *path, const char *watch_path, int seed) {
    load_rom(path);
    if (!watch) watch_load(watch_path);
    srand(seed);
    for (unsigned i = 0; i < sizeof ram; i++) ram[i] = rand();
    char_steps = 640;                   /* 115,200 baud */
    slow_uart = 1;
    line = queue;
    line_at = line_len = 0;
    s = FETCH; pc = 0; rx_ready = 0; lcr = 0; ncame = 0; to_send = 0; stop = 0; room = 1; trigger = 1; flow = 0;
    out_len = 0; lost = 0; faults = 0;
}

void gb_send(const uint8_t *p, size_t n) {
    if (line_at == line_len) { line_at = line_len = 0; if (next_in < steps + char_steps) next_in = steps + char_steps; }
    memcpy(queue + line_len, p, n);
    line_len += n;
}

static void go(void) {
    watch_step();
    if (s == FETCH) at = pc;
    step();
}

/* Run until the ROM comes to one of these addresses (at most `most` steps). Gives the steps that took, or -1 */
long long gb_until(const unsigned *address, int n, unsigned long long most) {
    unsigned long long from = steps;
    while (steps - from < most) {
        go();
        if (s == FETCH) for (int i = 0; i < n; i++) if (pc == address[i]) return steps - from;
    }
    return -1;
}

/* Run for so many steps, and on to the end of the instruction */
void gb_steps(unsigned long long n) { while (n--) go(); while (s != FETCH) go(); }

/* Call one routine: its way back is made to lead to an address where nothing is, and it runs until it goes there */
long long gb_call(unsigned routine, unsigned back, unsigned long long most) {
    unsigned long long from = steps;
    while (s != FETCH) go();
    unsigned was = pc;
    ram[0xFE00 + back] = 0x3F; ram[0xFE01 + back] = 0xFF;
    pc = routine;
    while (steps - from < most) { step(); if (s == FETCH && pc == 0x3FFF) { pc = was; return steps - from; } }
    return -1;
}
void gb_jump(unsigned address) { while (s != FETCH) go(); pc = address; }
uint8_t *gb_ram(void) { return ram; }
uint8_t *gb_out(void) { return out; }
size_t gb_out_len(void) { return out_len; }
void gb_out_clear(void) { out_len = 0; }
long gb_lost(void) { return lost; }
long gb_faults(void) { return faults; }
unsigned gb_pc(void) { return pc; }
unsigned gb_a(void) { return a; }
unsigned long long gb_now(void) { return steps; }
/* everything there is, to go back to later: how else can the same moment be tried twice? */
struct all { uint8_t ram[sizeof ram], whose[256]; int moved; unsigned pc, a, cy, mar, page, f, at; int s; };
size_t gb_size(void) { return sizeof(struct all); }
void gb_save(struct all *to) { while (s != FETCH) go(); memcpy(to->ram, ram, sizeof ram); memcpy(to->whose, whose, 256); to->moved = moved; to->at = at; to->pc = pc; to->a = a; to->cy = cy; to->mar = mar; to->page = page; to->f = f; to->s = s; }
void gb_load(const struct all *from) { memcpy(ram, from->ram, sizeof ram); memcpy(whose, from->whose, 256); moved = from->moved; at = from->at; pc = from->pc; a = from->a; cy = from->cy; mar = from->mar; page = from->page; f = from->f; s = from->s;
    line_at = line_len = 0; rx_ready = 0; ncame = 0; to_send = 0; }
/* Where do the steps go? Run on until `address`, and count for each address of the ROM the steps of the instruction there and how often it began */
void gb_profile(unsigned address, unsigned long long *spent, unsigned long long *begun) {
    do {
        unsigned from = pc;
        unsigned long long t = steps;
        do step(); while (s != FETCH);
        spent[from] += steps - t;
        begun[from]++;
    } while (pc != address);
}
