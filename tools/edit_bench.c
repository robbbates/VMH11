/* The model as a library, for tools/test_editor.py: it plays the editor's ROM key by key.

   cc -O2 -shared -fPIC -o build/edit_bench.so tools/edit_bench.c

   Everything is tools/model.c's: the machine, the UART that takes time, and the card. This only adds
   what a test wants to do from outside: send keys, wait until the ROM has nothing left to do, press
   RESET at any step, pull the card, and look at RAM. */
#define main model_main
#include "model.c"
#undef main

static int other;                       /* another ROM is in: what the editor's listing says is not about it */
static uint8_t queue[1 << 22];
static unsigned idle1, idle2;           /* where the ROM comes by when it has nothing to do */
static unsigned poll_at;                /* its routine that looks for keys, */
static unsigned long long polled, longest;      /*   when it did so last, and the longest time that it did not */
static unsigned longest_at, longest_from, polled_at;    /* (what looked then, and what looked before that) */

void eb_start(const char *path, const char *watch_path, int seed, unsigned i1, unsigned i2, unsigned poll) {
    load_rom(path);
    free(watch);                        /* (tools/test_files.py has two ROMs in one run, and each has a listing of its own) */
    watch_load(watch_path);
    srand(seed);
    for (unsigned i = 0; i < sizeof ram; i++) ram[i] = rand();
    char_steps = 640;                   /* 115,200 baud */
    slow_uart = 1;
    line = queue;
    line_at = line_len = 0;
    idle1 = i1; idle2 = i2; poll_at = poll; polled = steps;
    out_len = 0; lost = 0; faults = 0; other = 0; longest = 0;
}

void eb_reset(void) {                   /* the button: PC goes to 0, and RAM, MAR and A stay */
    polled = steps;
    s = FETCH; pc = 0; speed_mode = 0; rx_ready = 0; lcr = 0;
    line_at = line_len = 0;             /* (and nobody types on) */
    ncame = 0; to_send = 0; stop = 0; room = 1; trigger = 1; flow = 0;
    if (card.there) {                   /* (in the middle of a byte that is no fault of the ROM's) */
        long had = card.wrong;
        card.wrong = 1000;
        card_pins(0);
        card.wrong = had;
    }
}

void eb_other(const char *path, unsigned long long n) { /* the toggles are set to another ROM bank, RESET, and it runs */
    load_rom(path);                     /* (n = 0: it is the editor that comes back) */
    other = n > 0;
    eb_reset();
    if (other) card.in = 0;             /* (what it does with a card is not what is tested here) */
    while (n--) step();
    out_len = 0;
}

void eb_minds(long n) { minds = n; }    /* -1: a terminal that never stops when it is told to */

void eb_send(const uint8_t *p, size_t n) {
    if (line_at == line_len) { line_at = line_len = 0; if (next_in < steps + char_steps) next_in = steps + char_steps; }
    memcpy(queue + line_len, p, n);
    line_len += n;
}

static void go(void) {
    if (!other) watch_step();
    if (s == FETCH) {
        if (pc == poll_at && !other) { if (steps - polled > longest) { longest = steps - polled; longest_at = at; longest_from = polled_at; } polled = steps; polled_at = at; }
        at = pc;
    }
    step();
}

/* Run until all is typed, all is sent and the ROM waits for a key. Gives the steps that took, or -1 */
long long eb_wait(unsigned long long most) {
    unsigned long long from = steps;
    int seen = 0;                       /* twice: the first time a key may just have come */
    while (steps - from < most) {
        go();
        if (s == FETCH && (pc == idle1 || pc == idle2)) {
            slow_uart_catch_up();
            if (line_at == line_len && !ncame && !to_send && steps >= sent_at) { if (++seen == 2) return steps - from; }
            else seen = 0;
        }
    }
    return -1;
}

/* Only until the ROM comes to an address. -1: it did not */
long long eb_until(unsigned address, unsigned long long most) {
    unsigned long long from = steps;
    while (steps - from < most) { go(); if (s == FETCH && pc == address) return steps - from; }
    return -1;
}

void eb_steps(unsigned long long n) { while (n--) go(); }
uint8_t *eb_ram(void) { return ram; }
uint8_t *eb_out(void) { return out; }
size_t eb_out_len(void) { return out_len; }
void eb_out_clear(void) { out_len = 0; }
long eb_lost(void) { return lost; }
long eb_faults(void) { return faults + card.wrong; }
unsigned long long eb_longest(void) { return longest; }
unsigned eb_longest_at(void) { return longest_at; }
unsigned eb_longest_from(void) { return longest_from; }
void eb_longest_clear(void) { longest = 0; }
unsigned long long eb_now(void) { return steps; }

/* ---- the card. image: the file with it, or 0. there = 0: no card at all */
void eb_card(const char *image, int there) {
    for (int i = 0; i < KEPT; i++) if (card.sec[i]) { free(card.sec[i]); card.sec[i] = 0; }
    memset(&card, 0, sizeof card);
    card.there = 1;
    card.in = there;
    card.cs = card.clk = card.mosi = 1;
    card.size = 8388608UL;
    card.ncr = 1; card.tok = 2; card.busy = 20; card.tries = 3;
    card_power();
    if (image) card_load(image);
}
void eb_card_pull(long clocks) { card.pull = clocks ? card.clocks + clocks : 0; }       /* out, after so many clocks from now */
void eb_card_out(void) { card.in = 0; }
void eb_card_in(void) { card.pull = 0; card.in = 1; card_power(); }
void eb_card_wfail(int on) { card.wfail = on; }
void eb_card_busy(int n) { card.busy = n; }
long eb_card_clocks(void) { return card.clocks; }
long eb_card_writes(void) { return card.writes; }
int eb_card_is_in(void) { return card.in; }
int eb_card_sector(long n, uint8_t *to) {
    if (!card.sec[n]) { memset(to, 0, 512); return 0; }
    memcpy(to, card.sec[n], 512);
    return 1;
}
void eb_card_set(long n, const uint8_t *from) {
    if (!card.sec[n]) card.sec[n] = malloc(512);
    memcpy(card.sec[n], from, 512);
}
