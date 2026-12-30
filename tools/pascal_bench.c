/* The test bench for the p-machine in ROM bank 3 (pascal.asm). tools/test_pascal.py drives it.

   It holds the machine (tools/model.c, with its steps, its UART and its strict SD card) and beside it a second
   p-machine (tools/pmachine.c), which knows nothing of the ROM but where things are kept.

       python3 tools/steps.py model         (writes build/steps.h, for tools/model.c)
       cc -O2 -o pascal_bench tools/pascal_bench.c -lm

       pascal_bench ROM.bin CFG [STATS.json] < keys

   The card comes from MODEL_CARD and is written back to MODEL_CARD_OUT. What the ROM sent to the terminal is
   printed. CFG is a file of name=value lines, which tools/test_pascal.py writes from the ROM's names.
   PASCAL_ALONE=1 leaves the second machine out. PASCAL_MAX is the most steps, and PASCAL_COUNT=1 prints, for each p-code,
   how often it came and how many steps it took. PASCAL_WALK=n writes every instruction of the ROM for the nth p-code to walk.txt.

   How the ROM is checked. DISP is what starts every p-code, and the ROM uses it for nothing else. So
   each time a DISP is about to jump, one p-code is done. The second machine then does it too, and the two must agree: the
   program counter, the stack of sums word for word, the frame, the main program's frame, the stack in RAM, the heap, the
   segment and the procedure; every byte that the second machine stored; and every 64 p-codes all of the RAM that a
   program can see. What was printed must be the same bytes. At the end so must the card.

   What the second machine takes from the ROM:
     - SIN and its like: it works them out with the C library, and takes the ROM's result if that is no further off than
       it may be. The greatest distance is printed.
     - How many keys wait, for UNITSTATUS.
     - RAM as it was when the machine woke up. That is junk, and another junk each time.
   The functions that the ROM has as p-code count as part of the p-code that called them.

   Keys are given when the ROM waits for one. Some bytes are not keys:
     $FF  power off and on again.   $FE  the reset button
     $F7  the card is taken out.    $F6  it is put back.   $F5  from now on it refuses every sector.   $F4  no more
   After one of the last four the second machine rests until the next start.
   With PASCAL_PASTE=n the keys come by themselves at the serial line's full speed instead, and the terminal still sends n
   characters after it is told to stop. There $F8 is a moment's rest, as a person takes one who waits for the next picture: 2 million steps. */
#define KEPT (131072 + 6 * 32768)
#define main model_main
#include "model.c"
#undef main
#define PMACHINE_PART
#include "pmachine.c"

static struct { char name[24]; long v; } cfg[256];
static int ncfg;
static long C(const char *name) {
    for (int i = 0; i < ncfg; i++) if (!strcmp(cfg[i].name, name)) return cfg[i].v;
    fprintf(stderr, "the configuration has no %s\n", name); exit(2);
}
static void read_cfg(const char *path) {
    FILE *f = fopen(path, "r");
    if (!f) { fprintf(stderr, "cannot read %s\n", path); exit(2); }
    while (ncfg < 256 && fscanf(f, " %23[^=]=%ld", cfg[ncfg].name, &cfg[ncfg].v) == 2) ncfg++;
    fclose(f);
}

/* ---- the keys. fed: what the ROM was given, for the second machine to read after it */
static uint8_t *keys, *fed;
static long nkeys, key_at, nfed, fed_at;
static int queued[8], nqueued;                  /* a key that became several */

static int next_key(void) {                     /* as the ROM's own KEYIN turns the terminal's keys into the system's */
    for (;;) {
        int c;
        if (nqueued) { c = queued[0]; memmove(queued, queued + 1, sizeof(int) * --nqueued); return c; }
        if (fed_at >= nfed) return -1;
        c = fed[fed_at++];
        if (c == 27 && fed_at < nfed && (fed[fed_at] == '[' || fed[fed_at] == 'O')) {
            fed_at++;
            do c = fed_at < nfed ? fed[fed_at++] : 0; while (c && c < 0x40);
            c = c == 'A' ? CR_UP : c == 'B' ? CR_DOWN : c == 'C' ? CR_RIGHT : c == 'D' ? CR_LEFT : CR_BADCH;
            return g8(c);
        }
        if (c == 127) return g8(CR_CHARDEL);
        if (c == (int)g8(CR_STOP) || c == (int)g8(CR_FLUSH)) continue;
        return c;
    }
}

/* ---- the second machine's world */
static uint8_t *pcard[KEPT];                    /* its card: the sectors that hold something */
static long echoed;                             /* how much of the ROM's output has been held against its own */
static int print_wrong;
static void b_putc(int c) {
    if (echoed >= (long)out_len || out[echoed] != (uint8_t)c) { if (!print_wrong) print_wrong = 1 + (c & 255); }
    echoed++;
}
static int b_sector(long n, uint8_t *b, int write) {
    if (n >= KEPT) return 1;
    if (write) { if (!pcard[n]) pcard[n] = malloc(512); memcpy(pcard[n], b, 512); }
    else if (pcard[n]) memcpy(b, pcard[n], 512); else memset(b, 0, 512);
    return 0;
}
static int no_key;
static void b_conread(int unit, unsigned a, unsigned len, unsigned ctl) {
    while (len) {
        int c = next_key();
        if (c < 0) { no_key = 1; return; }
        if (!(ctl & 4) && c == (int)g8(CR_EOF)) {
            if (unit == 1) while (len--) s8(a++, 0); else s8(a, c);
            return;
        }
        s8(a++, c); len--;
        if (unit == 1) con_out(c, 0);
    }
}
static unsigned c_[64];
enum { EP, IPL, IPH, ML, MH, GL, GH, SPL, SPH, NPL, NPH, SGL, SGH, JTL, JTH, QIN, QOUT, FUNON, NCELLS };
static const char *cell_names[] = {"EP", "IPL", "IPH", "ML", "MH", "GL", "GH", "SPL", "SPH", "NPL", "NPH", "SGL", "SGH", "JTL", "JTH", "QIN", "QOUT", "FUNON"};
static unsigned cell(int n) { return ram[0xFE00 | c_[n]]; }
static unsigned word(int lo) { return cell(lo) | cell(lo + 1) << 8; }
static unsigned window;                         /* the first byte of the stack of sums */
static int b_keys(void) { return (cell(QIN) - cell(QOUT)) & 31; }
static float worst[32]; static float worst_at[32];
static float b_func(int n, float x) {
    double y = x;
    switch (n) { case 25: y = sin(y); break; case 26: y = cos(y); break; case 27: y = log10(y); break; case 28: y = atan(y); break;
                 case 29: y = log(y); break; case 30: y = exp(y); break; default: y = sqrt(y); }
    uint32_t w; float r;
    unsigned e = 0xFE00 | cell(EP);
    if (y > 3.4028235e38) return INFINITY;
    w = ram[e - 2] | ram[e - 1] << 8 | (uint32_t)ram[e - 4] << 16 | (uint32_t)ram[e - 3] << 24;
    memcpy(&r, &w, 4);
    float unit = nextafterf(fabsf((float)y), INFINITY) - fabsf((float)y);
    if (n <= 26 && unit < 6e-8f * (1 + fabsf(x))) unit = 6e-8f * (1 + fabsf(x));     /* a sine near 0 can't be nearer than its angle is */
    if ((n == 27 || n == 29) && unit < 6e-8f && fabs(y) > 1e-3) unit = 6e-8f;
    float off = (float)(fabs(r - y) / unit);
    if (off > worst[n]) { worst[n] = off; worst_at[n] = x; }
    return off < 4 || (n == 30 && fabs(y) < 1.5e-38) ? r : (float)y;
}

static int started, checking;
static unsigned long long checked;
static int ram_same(int say) {
    int ok = 1;
    for (unsigned i = 0; i < P_TOP; i++) {
        if (i == 0x2A0) i = P_HEAP;              /* (the ROM's own tables) */
        if (long_sets && i == np) i = sp;       /* (nobody's: what is left there of a long set may differ) */
        if (ram[i] != pm[i]) { ok = 0; if (say) { fprintf(stderr, "  RAM $%04X: the ROM has $%02X, the reference $%02X\n", i, ram[i], pm[i]); if (say++ > 12) break; } else break; }
    }
    return ok;
}
static int same_as_rom(int say) {
    int ok = 1;
#define HOLD(what, r, p) do { unsigned r_ = (r) & 65535, p_ = (p) & 65535; if (r_ != p_) { ok = 0; if (say) fprintf(stderr, "  %s: the ROM has $%04X, the reference $%04X\n", what, r_, p_); } } while (0)
    HOLD("the program counter", mar, ipc);
    HOLD("IPL and IPH", word(IPL), ipc);
    HOLD("the frame", word(ML) - 10, mp);
    HOLD("the main program's frame", word(GL) - 10, base);
    HOLD("the stack in RAM", word(SPL), sp);
    HOLD("the heap", word(NPL), np);
    HOLD("the segment", word(SGL), seg);
    HOLD("the procedure", word(JTL), jtab);
    HOLD("words on the stack of sums", (cell(EP) - window) / 2, ed);
    for (int i = 1; i <= ed; i++) {
        unsigned at = 0xFE00 + window + 2 * (i - 1), w = ram[at] | ram[at + 1] << 8;
        if (w != est[i]) { ok = 0; if (say) fprintf(stderr, "  word %d of %d there: the ROM has $%04X, the reference $%04X\n", i, ed, w, est[i]); }
    }
    for (int i = 0; i < p_nwrote; i++) if (ram[p_wrote[i]] != pm[p_wrote[i]]) {
        ok = 0;
        if (say) { fprintf(stderr, "  stored at $%04X: the ROM has $%02X, the reference $%02X\n", p_wrote[i], ram[p_wrote[i]], pm[p_wrote[i]]); if (i > 8) break; }
    }
    if (print_wrong || (checking && echoed != (long)out_len)) { ok = 0; if (say) fprintf(stderr, "  what is printed: the ROM sent %ld characters, the reference %ld%s\n", (long)out_len, echoed, print_wrong ? ", and they are not the same" : ""); }
    if (no_key) { ok = 0; if (say) fprintf(stderr, "  the reference wants a key that the ROM did not take\n"); }
    return ok;
}
static uint16_t last_at[16]; static uint8_t last_op[16];
static void differ(const char *why) {
    fwrite(out, 1, out_len, stdout); fflush(stdout);
    fprintf(stderr, "\nTHE ROM AND THE REFERENCE DIFFER%s\n  after p-code %llu, at $%04X: %d, step %llu. Before it:", why, p_count, p_at, p_op, steps);
    for (int i = 1; i <= 8; i++) fprintf(stderr, " %d", last_op[(p_count - i) & 15]);
    fprintf(stderr, "\n  segment %u, procedure %u, place %d\n", g8(seg), g8(jtab), p_at - (int)selfrel(jtab - 2));
    same_as_rom(1); ram_same(1);
    exit(3);
}

static void junk(void) {                /* power on: nothing is known but that PC is 0 and the UART is reset */
    for (unsigned i = 0; i < 65536; i++) ram[i] = rand();
    mar = rand() & 0xFFFF; a = rand() & 255; cy = rand() & 1;
    pc = speed_mode = rx_ready = lcr = 0; flow = 0;
    s = FETCH;
}
static void card_write_out(const char *path) {
    FILE *f = fopen(path, "wb"); long last = -1;
    if (!f) { fprintf(stderr, "cannot write %s\n", path); exit(2); }
    for (long i = 0; i < KEPT; i++) if (card.sec[i]) { fseek(f, i * 512, SEEK_SET); fwrite(card.sec[i], 1, 512, f); last = i; }
    (void)last; fclose(f);
}

int main(int argc, char **argv) {
    static unsigned long long times[256], took[256];
    if (argc < 3) { fprintf(stderr, "pascal_bench ROM.bin CFG [STATS.json] < keys\n"); return 2; }
    load_rom(argv[1]); read_cfg(argv[2]);
    size_t cap = 1 << 16;
    keys = malloc(cap);
    for (int c; (c = getchar()) != EOF; ) { if ((size_t)nkeys == cap) keys = realloc(keys, cap *= 2); keys[nkeys++] = (uint8_t)c; }
    fed = malloc(nkeys + 1);
    for (int i = 0; i < NCELLS; i++) c_[i] = C(cell_names[i]);
    window = C("E0");
    card_start();
    int alone = getenv("PASCAL_ALONE") != 0, count = getenv("PASCAL_COUNT") != 0;
    if (!alone) for (long i = 0; i < KEPT; i++) if (card.sec[i]) { pcard[i] = malloc(512); memcpy(pcard[i], card.sec[i], 512); }
    p_putc = b_putc; p_conread = b_conread; p_sector = b_sector; p_keys = b_keys; p_func = b_func;
    unsigned wait1 = C("CONIN2"), wait2 = C("NOCARD3"), soon = C("SOON1");
    unsigned long long max = getenv("PASCAL_MAX") ? strtoull(getenv("PASCAL_MAX"), 0, 0) : 60000000000ULL;
    const char *profile = getenv("PASCAL_PROFILE"), *ended = "budget", *paste = getenv("PASCAL_PASTE");
    long long walk_n = getenv("PASCAL_WALK") ? atoll(getenv("PASCAL_WALK")) : -1;
    FILE *walk = walk_n >= 0 ? fopen("walk.txt", "w") : 0; int walking = 0;
    unsigned long long codes = 0, code_from = 0, idle_steps = 0, wait_from = 0; int code_now = -1;
    unsigned long long marks[64]; int nmarks = 0; size_t seen = 0;     /* when a bell was sent: tools/test_pascal.py speed */
    unsigned cur = 0, walk_at = 0; unsigned long long walk_from = 0;
    srand(getenv("PASCAL_SEED") ? atoi(getenv("PASCAL_SEED")) : 1);
    junk();
    if (paste) { slow_uart = 1; char_steps = 640; minds = atol(paste); line = keys; line_len = 0; }
    if (getenv("MODEL_WATCH")) watch_load(getenv("MODEL_WATCH"));
    checking = !alone;
    while (steps < max) {
        if (watch) watch_step();
        if (s == FETCH) {
            unsigned op = rom[pc];
            if (walking && walk_at) fprintf(walk, "%04X %llu %04X %02X %u\n", walk_at - 1, steps - walk_from, mar, a, cy);
            at = cur = pc; walk_at = pc + 1; walk_from = steps;
            if (profile) prof_times[cur]++;
            if (op >= 0x40 && op < 0x48 && (f = op & 7, jump_taken())) {        /* a p-code is about to begin */
                if (!started) {
                    started = 1;
                    if (!alone) {
                        checking = 1; echoed = out_len; print_wrong = 0; fed_at = nfed; nqueued = 0;
                        memcpy(pm, ram, 65536);
                        int r = p_boot();
                        if (r) { fprintf(stderr, "the reference does not start: %d\n", r); return 3; }
                        p_nwrote = 0;
                        if (!same_as_rom(0) || !ram_same(0)) differ(" at the start");
                    }
                    code_now = -1;
                } else if (cell(FUNON) == 0) {
                    if (count && code_now >= 0) { times[code_now]++; took[code_now] += steps - code_from; }
                    codes++;
                    if (checking) {
                        p_nwrote = 0; p_step(); checked++;
                        last_at[p_count & 15] = p_at; last_op[p_count & 15] = p_op;
                        if (!same_as_rom(0)) differ("");
                        if ((checked & 63) == 0 && !ram_same(0)) differ(" in RAM");
                    }
                    code_now = -1;
                }
                if (cell(FUNON) == 0) {
                    code_from = steps; if (code_now < 0) code_now = ram[mar];
                    if (walking) { fclose(walk); walk = 0; walking = 0; }
                    if (walk && (long long)codes == walk_n) walking = 1;
                }
                if (p_halted) { started = 0; p_halted = 0; }
                else if (alone && ram[mar] == 214) started = 0;
            }
            if (!paste) {
                if ((pc == wait1 || pc == wait2) && !rx_ready && cell(QIN) == cell(QOUT)) {
                    if (key_at >= nkeys) { ended = "needkey"; break; }
                    if (!wait_from) wait_from = steps;
                    unsigned k = keys[key_at++];
                    if (k == 0xFF || k == 0xFE) {
                        if (k == 0xFF) { junk(); card_pins(0); card_power(); } else { pc = speed_mode = rx_ready = lcr = 0; flow = 0; card_pins(0); }
                        started = 0; checking = 0; continue;
                    }
                    if (k >= 0xF4 && k <= 0xF7) {
                        if (k == 0xF7) card.in = 0; else if (k == 0xF6) { card.in = 1; card_power(); } else card.wfail = k == 0xF5;
                        checking = 0; continue;
                    }
                    rx_ready = 1; rx_byte = k; fed[nfed++] = k; wait_from = 0;
                } else if (pc == soon && !rx_ready && key_at < nkeys && nfed) {     /* the rest of an arrow key's sequence */
                    if (fed[nfed - 1] == 27 ? keys[key_at] == '[' || keys[key_at] == 'O' : 1) { rx_ready = 1; rx_byte = keys[key_at++]; fed[nfed++] = rx_byte; }
                }
            } else if (pc == wait1 && !line_len) { line_len = nkeys; next_in = steps + char_steps; memcpy(fed, keys, nkeys); nfed = nkeys; fed_at = 0; }
            else if (line_at < line_len && (uint8_t)line[line_at] == 0xF8) { line_at++; next_in = steps + 2000000; }       /* a moment's rest */
            else if (line_at < line_len && steps >= next_in) slow_uart_catch_up();      /* (it only looks when the ROM does, and would run on over a rest) */
            else if (pc == wait1 && line_at >= line_len && !ncame && cell(QIN) == cell(QOUT) && ++idle_steps > 100000) { ended = "needkey"; break; }
        }
        step();
        if (out_len != seen) { seen = out_len; if (out[seen - 1] == 7 && nmarks < 64) marks[nmarks++] = steps; }
        if (profile) prof_steps[cur]++;
    }
    fwrite(out, 1, out_len, stdout);
    fflush(stdout);
    int bad = 0;
    if (checking) {
        if (!ram_same(0)) differ(" in RAM at the end");
        for (long i = 131072; i < KEPT; i++) {
            static const uint8_t none[512];
            if (memcmp(card.sec[i] ? card.sec[i] : none, pcard[i] ? pcard[i] : none, 512)) { if (bad++ < 5) fprintf(stderr, "the card: sector %ld is not the reference's\n", i); }
        }
    }
    if (count) for (int i = 0; i < 256; i++) if (times[i]) fprintf(stderr, "%3d %9llu %6.1f %12llu\n", i, times[i], (double)took[i] / times[i], took[i]);
    if (argc > 3) {
        FILE *j = fopen(argv[3], "w");
        fprintf(j, "{\"ended\":\"%s\",\"steps\":%llu,\"codes\":%llu,\"checked\":%llu,\"faults\":%ld,\"read\":%ld,\"written\":%ld,\"cardwrong\":%ld,\"clocks\":%ld,\"lost\":%ld,\"worst\":[",
                ended, steps, codes, checked, faults, card.reads, card.writes, card.wrong, card.clocks, lost);
        for (int i = 25; i < 32; i++) fprintf(j, "%s%.2f", i > 25 ? "," : "", worst[i]);
        fprintf(j, "],\"marks\":[");
        for (int i = 0; i < nmarks; i++) fprintf(j, "%s%llu", i ? "," : "", marks[i]);
        fprintf(j, "]}\n"); fclose(j);
    }
    fprintf(stderr, "\n%s: %llu steps, %llu p-codes, %llu held against the reference, %ld sectors read, %ld written\n", ended, steps, codes, checked, card.reads, card.writes);
    if (faults > 20) fprintf(stderr, "fault: and %ld more\n", faults - 20);
    if (profile) prof_end(profile);
    if (getenv("MODEL_CARD_OUT")) card_write_out(getenv("MODEL_CARD_OUT"));
    return card.wrong || faults || bad ? 1 : 0;
}
