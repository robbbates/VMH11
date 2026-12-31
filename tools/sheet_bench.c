/* The model as a library, for tools/test_sheet.py: it plays the spreadsheet's ROM key by key.

   cc -O2 -shared -fPIC -o build/sheet_bench.so tools/sheet_bench.c

   The editor's bench does nearly all of it. The spreadsheet's keys are waited for in its short instructions (ops.asm),
   so here "it has nothing left to do" is said by IP and not by PC. */
#include "edit_bench.c"

static unsigned ip_at, wait_at, drawn_at;       /* the cells IP and DRAWN, and where WAITK is */
#define LASTS 4096
static uint16_t lasts[LASTS];                   /* the last short instructions, for whoever looks for a mistake */
static unsigned nlasts, long_ip;                /* long_ip: where IP was after the longest time that nobody looked for keys */

void sb_start(unsigned ip, unsigned wait, unsigned drawn) { ip_at = 0xFE00 + ip; wait_at = wait; drawn_at = 0xFE00 + drawn; }

/* Run until all is typed, all is sent, all is drawn and the ROM waits for a key. Gives the steps that took, or -1 */
long long sb_wait(unsigned long long most) {
    unsigned long long from = steps;
    int seen = 0;                               /* twice: the first time a key may just have come */
    while (steps - from < most) {
        unsigned long long was = longest;
        go();
        if (longest != was) long_ip = ram[ip_at] | ram[ip_at + 1] << 8;
        if (s == FETCH && pc == idle1) {        /* idle1: NEXT, where each short instruction begins */
            unsigned ip = ram[ip_at] | ram[ip_at + 1] << 8;
            lasts[nlasts++ % LASTS] = ip;
            if (ip != wait_at || !ram[drawn_at]) continue;
            slow_uart_catch_up();
            if (line_at == line_len && !ncame && !to_send && steps >= sent_at) { if (++seen == 3) return steps - from; }
            else seen = 0;
        }
    }
    return -1;
}

/* Only until a short instruction is reached. -1: it was not */
long long sb_until(unsigned ip, unsigned long long most) {
    unsigned long long from = steps;
    while (steps - from < most) {
        go();
        if (s == FETCH && pc == idle1) {
            unsigned now = ram[ip_at] | ram[ip_at + 1] << 8;
            lasts[nlasts++ % LASTS] = now;
            if (now == ip) return steps - from;
        }
    }
    return -1;
}

unsigned sb_last(unsigned n) { return n < nlasts && n < LASTS ? lasts[(nlasts - 1 - n) % LASTS] : 0; }
unsigned sb_long_ip(void) { return long_ip; }
unsigned sb_pc(void) { return pc; }

/* Until a byte of RAM changes. Gives the address of the machine code that changed it, or 0 */
unsigned sb_change(unsigned address, unsigned long long most) {
    unsigned long long from = steps;
    uint8_t was = ram[address];
    while (steps - from < most) { go(); if (ram[address] != was) return at; }
    return 0;
}

/* From here on count anew how long nobody looks for keys */
void sb_awake(void) { longest = 0; polled = steps; }

/* One short instruction. Gives the address of the next one */
unsigned sb_step(void) {
    do go(); while (!(s == FETCH && pc == idle1));
    return lasts[nlasts++ % LASTS] = ram[ip_at] | ram[ip_at + 1] << 8;
}
