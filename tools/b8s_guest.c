/* One of B8Script's games as a guest, for the matches in tools/match_reversi.py and tools/match_chess.py. It is compiled together with
   the C interpreter of a clone of B8Script: nothing of that is in this repository.

   A game of B8Script's thinks in its idle event, which runs each time that it looks for a key and finds none. So who counts its looks
   decides how long it may think. */
#include "b8s.h"
#include <stdio.h>
#include <string.h>

static b8s vm;
static unsigned char keys[256], out[1 << 16];
static int nkeys, at;
static size_t nout;
static long looks;

static void emit(void *c, int k) { (void)c; if (nout < sizeof out) out[nout++] = k; }
static uint32_t ms(void *c) { static uint32_t t; (void)c; return t += 1000000; }
static int key(void *c, int why) {
    (void)c;
    if (why == B8S_POLL) return 0;
    if (at < nkeys) return keys[at++];
    if (--looks < 0) b8s_stop(&vm);
    return 0;
}
int bg_start(const void *program, size_t n) {
    b8s_host h;
    memset(&h, 0, sizeof h);
    memset(&vm, 0, sizeof vm);
    h.emit = emit; h.errc = emit; h.key = key; h.ms = ms;
    b8s_init(&vm, &h);
    nkeys = at = 0; nout = 0;
    return b8s_load(&vm, program, n);
}
/* These keys, and then it may look for a key n times more before it has to stop. Gives 0 when the program has ended */
int bg_go(const void *k, int n, long l) {
    int r;
    memcpy(keys, k, n); nkeys = n; at = 0; looks = l; nout = 0;
    while ((r = b8s_steps(&vm, 1000000)) == B8S_MORE) ;
    return r;
}
uint8_t *bg_memory(void) { return vm.m; }
uint8_t *bg_out(void) { return out; }
size_t bg_out_len(void) { return nout; }
