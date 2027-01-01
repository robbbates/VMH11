/* The ROM of ROM bank 8, elf.bin, in the machine's model (tools/model.c), held to a second 1802 in plain C (tools/elf_ref.h).
   tools/test_elf.py builds it and runs it.

       elf_bench fuzz ROM.bin CFG SEED COUNT MODE
           COUNT programs made up at random, up to eight instructions each. MODE 0: nothing is counted. 1: cycles are counted. 2: NOP's too
       elf_bench times ROM.bin CFG MODE
           The steps of every code

   WHERE DOES AN INSTRUCTION BEGIN? The ROM goes to each with DISP on a byte of the 1802's memory. Its own DISPs are on cells in page $FE. */
#define main model_main
#include "model.c"
#undef main
#include "elf_ref.h"

static struct { char *name; unsigned v; } cfg[6000];
static int ncfg;
static unsigned C(const char *name) {
    for (int i = 0; i < ncfg; i++) if (!strcmp(cfg[i].name, name)) return cfg[i].v;
    fprintf(stderr, "the configuration has no %s\n", name); exit(2);
}
static void read_cfg(const char *path) {
    FILE *f = fopen(path, "r");
    char line[200];
    if (!f) { perror(path); exit(2); }
    while (fgets(line, sizeof line, f)) {
        char *eq = strchr(line, '=');
        if (!eq || ncfg == 6000) continue;
        *eq = 0;
        cfg[ncfg].name = strdup(line); cfg[ncfg++].v = strtol(eq + 1, 0, 0);
    }
    fclose(f);
}
#define NAMES X(DD) X(DF) X(PP) X(PPH) X(XP) X(XPH) X(T) X(R0L) X(TT) X(IE) X(QQ) X(EFS) X(OPC) X(KEYS) X(DIGS) X(NEXT) X(NEXTX) X(NEXT1) X(EVENT) X(MODE) X(R_MODE) \
    X(IDLW) X(IEON) X(SCR) \
    X(GO) X(UI) X(AGAIN) X(LOCK) X(BEGIN) X(VIDEO) X(FACE) X(OLD) X(DIF) X(MISC) X(LATCH) X(REST) X(RUNS)
#define X(n) static unsigned c_##n;
NAMES
#undef X
#define cell(n) ((unsigned)ram[0xFE00 | c_##n])
#define put(n, v) (ram[0xFE00 | c_##n] = (v))

static unsigned long long seed = 88172645463325252ULL;
static unsigned rnd(void) { seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17; return seed >> 20; }

static void to_rom(void) {              /* the reference's registers, as the ROM keeps them */
    for (int i = 0; i < 16; i++) { ram[0xFE00 + c_R0L + 2 * i] = R.r[i]; ram[0xFE01 + c_R0L + 2 * i] = R.r[i] >> 8; }
    put(DD, R.d); put(DF, R.df ? 255 : 0); put(PP, c_R0L + 2 * R.p); put(PPH, c_R0L + 2 * R.p + 1);
    put(XP, c_R0L + 2 * R.x); put(XPH, c_R0L + 2 * R.x + 1); put(TT, R.t); put(IE, R.ie); put(QQ, R.q);
}
static cpu1802 from_rom(int begun) {    /* begun: the program counter has moved on already */
    cpu1802 m;
    for (int i = 0; i < 16; i++) m.r[i] = ram[0xFE00 + c_R0L + 2 * i] | ram[0xFE01 + c_R0L + 2 * i] << 8;
    m.d = cell(DD); m.df = cell(DF) & 1; m.p = (cell(PP) - c_R0L) / 2; m.x = (cell(XP) - c_R0L) / 2; m.t = cell(TT); m.ie = cell(IE); m.q = cell(QQ);
    m.r[m.p] -= begun;
    return m;
}
static void say(const char *who, const cpu1802 *m) {
    fprintf(stderr, "  %-10s P=%X X=%X D=%02X DF=%d T=%02X IE=%d Q=%d ", who, m->p, m->x, m->d, m->df, m->t, m->ie, m->q);
    for (int i = 0; i < 16; i++) fprintf(stderr, " %04X", m->r[i]);
    fprintf(stderr, "\n");
}
static const char *differ(const cpu1802 *m) {
    if (m->d != R.d) return "D"; if (m->df != R.df || (cell(DF) != 0 && cell(DF) != 255)) return "DF"; if (m->p != R.p) return "P"; if (m->x != R.x) return "X";
    if (cell(PPH) != cell(PP) + 1 || cell(XPH) != cell(XP) + 1) return "PPH or XPH";
    if (m->t != R.t) return "T"; if (m->ie != R.ie) return "IE"; if (m->q != R.q) return "Q";
    for (int i = 0; i < 16; i++) if (m->r[i] != R.r[i]) { static char s[8]; sprintf(s, "R%X", i); return s; }
    return 0;
}
/* an instruction begins: DISP is on a byte of the 1802's memory */
static int begins(void) { return s == DISP && jump_taken() && (mar < 0xF900 || mar >= 0xFF00); }
static int begins_x(void) { return s == DISP && jump_taken() && mar == (0xFE00 | c_OPC); }      /* and where NOP is looked for, on a cell that has it */

static int start_rom(unsigned until) {
    for (unsigned i = 0; i < 65536; i++) ram[i] = rnd();
    mar = rnd() & 0xFFFF; a = rnd() & 255; cy = rnd() & 1;
    pc = speed_mode = rx_ready = lcr = flow = 0;
    s = FETCH;
    for (unsigned long long from = steps; !(s == FETCH && pc == until); step())
        if (steps - from > 5000000) { fprintf(stderr, "WRONG: the ROM does not start\n"); return 0; }
    return 1;
}
static unsigned c_READY;                /* READYN: only in the build for this bench (--set BARE) */
static void set_mode(int mode) {        /* by the ROM's own routine, MODE, with A = what goes into the hooks */
    a = mode ? 0x68 : 0xC4; pc = c_MODE;
    ram[0xFE00 | c_R_MODE] = c_READY >> 8; ram[0xFE00 | (c_R_MODE + 1)] = c_READY;
    for (s = FETCH; !(s == FETCH && pc == c_READY); ) step();
    if (mode == 2) for (int i = 0; i < 3; i++) ram[0xFE00 + (int[]){ 2, 5, 11 }[i]] = 1;
}

enum { TOP = 0xF400 };                  /* programs stay below */
static uint16_t awkward(void) {
    unsigned k = rnd() % 8, v = rnd();
    if (k < 2) v = (v & 0xFF00) | 0xFF; else if (k == 2) v = v & 0xFF00; else if (k == 3) v = (v & 0xFF00) | 0xFE;
    return (v & 0xFFFF) % TOP;
}
static uint8_t inp_v;
static uint8_t port_in(int port) { return port == 4 ? inp_v : 0xFF; }
static int out_port = -1; static uint8_t out_v;
static void port_out(int port, uint8_t v) { out_port = port; out_v = v; }

static int bad_reach(unsigned code) {   /* would it read or write where the ROM has its own pages? */
    unsigned n = code & 15, hi = code >> 4;
    unsigned limit = TOP;
    if (R.r[R.p] >= limit - 4) return 1;
    if (code == 0 || code == 0x68) return 1;
    if ((hi == 0 || hi == 4 || hi == 5) && R.r[n] >= limit) return 1;
    if (hi == 6 && R.r[R.x] >= limit) return 1;
    if (hi == 7 && n < 9 && n != 6 && R.r[R.x] >= limit) return 1;
    if (code == 0x79 && R.r[2] >= limit) return 1;
    if (hi == 15 && n != 6 && n < 8 && R.r[R.x] >= limit) return 1;
    return 0;
}

static int run_fuzz(int argc, char **argv) {
    unsigned long long count = strtoull(argv[5], 0, 0), instr = 0, longest = 0, same = 0, events = 0, total = 0;
    int mode = atoi(argv[6]), wrongs = 0;
    c_READY = C("READYN");
    seed += strtoull(argv[4], 0, 0) * 104729;
    for (int i = 0; i < 100; i++) rnd();
    if (!start_rom(c_READY)) return 1;
    set_mode(mode);
    ref_inp = port_in; ref_out = port_out;
    for (int i = 0; i < 65536; i++) { rm[i] = rnd(); if (i < 0xF400 || i >= 0xFF00) ram[i] = rm[i]; }
    for (unsigned long long k = 0; k < count; k++) {
        for (int i = 0; i < 16; i++) R.r[i] = awkward();
        R.d = rnd(); if (rnd() % 4 == 0) R.d = rnd() & 1 ? 0 : 0xFF;
        R.df = rnd() & 1; R.p = rnd() & 15; R.x = rnd() % 3 ? rnd() & 15 : R.p; R.t = rnd(); R.ie = rnd() & 1; R.q = rnd() & 1;
        for (int i = 0; i < 8; i++) { unsigned at = (R.r[R.p] + i) & 0xFFFF; if (at < TOP) rm[at] = ram[at] = rnd(); }
        same += R.p == R.x;
        ref_flags = rnd() & 15; inp_v = rnd();
        put(EFS, ref_flags); put(KEYS, inp_v);
        to_rom();
        unsigned t_was = rnd() & 255;
        put(T, t_was);
        a = rnd() & 255; cy = 0; mar = rnd() & 0xFFFF;
        if (rm[R.r[R.p]] == 0 || R.r[R.p] >= TOP || (mode == 2 && rm[R.r[R.p]] == 0xC4)) continue;
        pc = mode == 2 ? c_NEXTX : mode ? c_NEXT1 : c_NEXT; s = FETCH;
        while (!begins() && !begins_x()) step();
        for (int i = 0; i < 8; i++) {
            unsigned at0 = R.r[R.p], code = rm[at0];
            if (bad_reach(code)) break;
            cpu1802 was = R;
            out_port = -1;
            int cycles = ref_step(), late = 0;
            unsigned long long t0 = steps;
            if (R.r[R.p] >= TOP) {                          /* it goes where the ROM has its pages: no program does that, and none is held to it */
                for (int j = 0; j < nwrote; j++) if (wrote[j].at < 0xF400) ram[wrote[j].at] = rm[wrote[j].at];
                break;
            }
            do {
                step();
                if (s == FETCH && pc == c_EVENT) { late++; pc = mode == 2 ? c_NEXTX : c_NEXT1; }
                if (steps - t0 > 5000) { fprintf(stderr, "WRONG: %02X at %04X never ends\n", code, at0); return 1; }
            } while (!begins() && !begins_x());
            total += steps - t0;
            if (steps - t0 > longest) longest = steps - t0;
            /* NOPs are never begun in mode 2: the ROM did them, and went on */
            if (mode == 2) while (rm[R.r[R.p]] == 0xC4 && from_rom(1).r[R.p] != R.r[R.p]) { cycles += ref_step(); }
            cpu1802 m = from_rom(1);
            const char *what = differ(&m);
            for (int j = 0; j < nwrote; j++) if (ram[wrote[j].at] != rm[wrote[j].at] && (wrote[j].at < 0xF400)) what = "memory";
            if (out_port == 4 && cell(DIGS) != out_v) what = "OUT 4";
            if (mode) {
                unsigned sum = t_was + cycles - (mode == 1 && code == 0xC4 ? 3 : 0);    /* (1: NOP is not counted) */
                if (cell(T) != (sum & 255) || late != (int)(sum >> 8)) what = "the cycles counted";
                t_was = sum & 255; events += late;
            }
            instr++;
            if (what) {
                fprintf(stderr, "WRONG: %s after %02X %02X %02X at %04X (T %d, cycles %d, late %d)\n", what, code, rm[at0 + 1], rm[at0 + 2], at0, cell(T), cycles, late);
                say("before", &was); say("the ROM", &m); say("reference", &R);
                if (++wrongs == 8) return 1;
                for (int j = 0; j < 65536; j++) if (j < 0xF400 || j >= 0xFF00) ram[j] = rm[j];
                break;
            }
            if (s == DISP && begins() == 0 && begins_x() == 0) break;
        }
    }
    for (int j = 0; j < 0xF400; j++) if (ram[j] != rm[j]) { fprintf(stderr, "WRONG at the end: memory at %04X\n", j); return 1; }
    printf("%llu instructions, %llu programs with P = X, %llu events, the longest took %llu steps, %.1f on average\n", instr, same, events, longest, (double)total / instr);
    return wrongs != 0;
}

static int run_times(int argc, char **argv) {
    int mode = atoi(argv[4]);
    c_READY = C("READYN");
    if (!start_rom(c_READY)) return 1;
    set_mode(mode);
    for (int code = 1; code < 256; code++) {
        if (code == 0x68) continue;
        memset(&R, 0, sizeof R);
        for (int i = 0; i < 16; i++) R.r[i] = 0x2040 + 0x100 * i;
        R.p = 3; R.x = 2; R.d = 1;
        ram[0x2340] = code; ram[0x2341] = 0x80; ram[0x2342] = 0x50; for (int i = 0x43; i < 0x90; i++) ram[0x2300 + i] = 0x80;
        put(EFS, 0); put(T, 0);
        to_rom();
        pc = mode ? c_NEXT1 : c_NEXT; s = FETCH;
        while (!begins()) step();
        unsigned long long t0 = steps;
        do step(); while (!begins() && steps - t0 < 1000);
        printf("%02X %llu\n", code, steps - t0);
    }
    return 0;
}

/* ---- The whole machine from power on, with the card in MODEL_CARD, and somebody who types what is in the file SESSION: the next key as soon as the ROM
   waits for one. \xNN is a byte, and a line that begins with "!" is for the bench: !reset (the button), !wait N (so many million steps with nothing typed) */
static int run_session(int argc, char **argv) {
    static uint8_t text[1 << 20];
    FILE *f = fopen(argv[4], "rb");
    size_t n = f ? fread(text, 1, sizeof text - 1, f) : 0, at = 0;
    unsigned wait1 = C("GETC1"), halt = C("HALT"), menu = C("ASK1"), line_start = 1;
    unsigned long long max = getenv("ELF_MAX") ? strtoull(getenv("ELF_MAX"), 0, 0) : 20000000000ULL, quiet = 0, hold = 0, last = 0, waited = 0;
    const char *trace = getenv("ELF_TRACE");
    size_t shown = 0;
    if (!f) { perror(argv[4]); return 2; }
    card_start();
    for (unsigned i = 0; i < 65536; i++) ram[i] = rnd();
    mar = rnd() & 0xFFFF; a = rnd() & 255; cy = 0; s = FETCH; pc = lcr = rx_ready = 0;
    while (steps < max) {
        if (trace && begins() && mar < 0xF500) fprintf(stderr, "%04X %02X %02X %02X D=%02X RE=%02X%02X RD=%02X%02X RF=%02X%02X R7=%02X%02X\n", mar, ram[mar], ram[mar + 1], ram[mar + 2], cell(DD),
            ram[0xFE00 + c_R0L + 29], ram[0xFE00 + c_R0L + 28], ram[0xFE00 + c_R0L + 27], ram[0xFE00 + c_R0L + 26], ram[0xFE00 + c_R0L + 31], ram[0xFE00 + c_R0L + 30], ram[0xFE00 + c_R0L + 15], ram[0xFE00 + c_R0L + 14]);
        if (s == FETCH && (pc == wait1 || pc == menu) && !rx_ready) {
            if (at >= n) { if (++quiet > 2000) break; }
            else if (steps >= hold) {
                if (line_start && text[at] == '!') {
                    char word[32] = { 0 }; long v = 0;
                    sscanf((char *)text + at + 1, "%31s %ld", word, &v);
                    while (at < n && text[at++] != '\n') ;
                    fwrite(out + shown, 1, out_len - shown, stdout); shown = out_len;
                    if (!strcmp(word, "reset")) { pc = speed_mode = rx_ready = lcr = flow = 0; s = FETCH; card_pins(0); }
                    else if (!strcmp(word, "wait")) hold = steps + v * 1000000ULL;
                    else if (!strcmp(word, "time")) { fprintf(stderr, "%.3f seconds\n", (steps - last - waited) / 7372800.0); last = steps; waited = 0; }
                    else { fprintf(stderr, "what is !%s?\n", word); return 2; }
                    continue;
                }
                int c = text[at++];
                line_start = c == '\n';
                if (c == '\n') c = 13;
                if (c == '\\' && text[at] == 'x') { unsigned v; sscanf((char *)text + at + 1, "%2x", &v); c = v; at += 3; }
                rx_ready = 1; rx_byte = c;
            }
        }
        if (s == FETCH && pc == halt) break;
        step();
    }
    fwrite(out + shown, 1, out_len - shown, stdout);
    if (steps >= max) fprintf(stderr, "out of time: P=%X R%X=%04X\n", (cell(PP) - c_R0L) / 2, (cell(PP) - c_R0L) / 2, ram[0xFE00 + cell(PP)] | ram[0xFE01 + cell(PP)] << 8);
    fprintf(stderr, "%.3f seconds of VMH11's time, %ld sectors read, %ld written\n", steps / 7372800.0, card.reads, card.writes);
    card_end();
    return faults || card.wrong;
}

/* ---- The ELF and the Studio II, with a second picture chip beside them, written from the data sheet of the CDP1861: each frame, when the ROM has done it, the
   second 1802 does it too, cycle for cycle, and then all registers, all memory and all 32 rows of the picture have to be the same.
       elf_bench play ROM.bin CFG SCRIPT FOLDER
   SCRIPT has a command in each line:
       key TEXT            typed, as fast as the line goes. \xNN is a byte
       hold TEXT N         the key, again every 2 frames, N frames long: as a keyboard that repeats
       wait N              frames of 1/60 second
       screen NAME         all that has gone to the terminal until now goes to FOLDER/NAME.raw, and the picture as the ROM thinks it is to FOLDER/NAME.dots
       mem FROM COUNT      is printed
       panel MASK N        the panel's keys, one bit each, for N frames
       lit                 what the panel's digits show is printed
       reset               the button
       times               the frames since the last one: how long they took */
static struct { long cyc; int ln, left, video, face, lock, latch; uint8_t pads[16]; int rows_ok; uint8_t pic[256]; uint16_t last; long frames, lines; } P;
static void tm_hold(unsigned keys) { tm.keys = keys; }
static void tm_say(void) { for (int i = 0; i < 16; i++) printf("%02X%c", tm.lit[i], i == 15 ? '\n' : ' '); }
static void p_out(int port, uint8_t v) {
    if (port == 1) P.video = 0;
    if (port == 2 && P.face == 1) {
        int m = P.pads[v & 15];
        ref_flags = (ref_flags & 3) | ((m & 5) ? 4 : 0) | ((m & 10) ? 8 : 0);
    }
}
static uint8_t p_in(int port) { if (port == 1) P.video = 1; return port == 4 ? inp_v : 0xFF; }
/* which memory is ROM: on the Studio II all but its two pages, and on the ELF what is VMH11's own, or all of it if it is locked */
static int p_rom(unsigned at) { return P.face == 1 ? at >> 9 != 4 : at >= 0xF400 || P.lock; }
static const char *p_frame(void) {      /* from the start of a frame to the start of the next */
    int on = P.video, intw = on, line = 0, slow = 0, after = 0;
    /* (the ROM looks whether the picture is on when a frame begins, and for EF1 once more at its end) */
    for (long guard = 0; ; guard++) {
        if (guard > 100000) return "the reference never ends";
        long due = on && line < 128 ? 29 + 14 * line : slow == 0 ? 3640 : 3668;
        if (intw && R.ie && P.cyc < 29) { ref_interrupt(); P.cyc++; intw = 0; continue; }
        if (!after && P.cyc >= (on ? 1821 : 29)) { after = 1; ref_flags &= ~1; }
        if (P.cyc >= due || ref_idle) {
            if (P.cyc < due) P.cyc = due;
            if (on && line < 128) {
                intw = 0;
                if (line == 0) ref_flags &= ~1;
                uint16_t from = R.r[0];
                for (int i = 0; i < 8; i++) {
                    uint8_t b = rm[R.r[0]++], *to = &P.pic[line / 4 * 8 + i];
                    if (line % 4 == 0) *to = b; else *to |= b;
                }
                P.cyc += 8; ref_idle = 0;
                if (++line == 125) ref_flags |= 1;
                if (line == 128) P.lines++;
            } else if (slow == 0) { slow = after = 1; ref_flags &= ~1; if (P.video) ref_flags |= 1; }
            else { P.cyc -= 3668; P.frames++; return 0; }
            continue;
        }
        int nop = rm[R.r[R.p]] == 0xC4, exact = on && !after && P.face != 1;
        int c = ref_step();
        P.cyc += nop && !exact ? 0 : c;
    }
}
static void screen(const char *folder, const char *name) {
    char path[500];
    snprintf(path, sizeof path, "%s/%s.raw", folder, name);
    FILE *f = fopen(path, "wb"); if (!f) { perror(path); exit(2); }
    fwrite(out, 1, out_len, f); fclose(f);
    snprintf(path, sizeof path, "%s/%s.dots", folder, name);
    f = fopen(path, "wb"); fwrite(ram + (c_OLD << 8), 1, 256, f); fclose(f);
}
static size_t unescape(const char *from, uint8_t *to) {
    size_t n = 0;
    for (; *from; from++) {
        unsigned v;
        if (*from == '\\' && from[1] == 'x' && sscanf(from + 2, "%2x", &v) == 1) { to[n++] = v; from += 3; } else to[n++] = *from;
    }
    return n;
}
static int run_play(int argc, char **argv) {
    enum { FRAME = 122880 };
    FILE *f = fopen(argv[4], "r");
    static uint8_t keys[1 << 16];
    size_t kn = 0, ka = 0;
    char line[400];
    unsigned long long until = 0, hold_end = 0, hold_next = 0, panel_end = 0, last_begin = 0, next_key = 0;
    uint8_t hold_key = 0;
    int fresh = 1, wrongs = 0;
    struct { double sum, most; long n, over, w; double work, workmost, least; } F = { 0 };
    unsigned long long went = 0;
    unsigned long long went0 = 0;
    const char *why = getenv("ELF_WHY");                /* what each frame's time went into */
    const char *trace = getenv("ELF_TRACE");            /* every name that the ROM comes to */
    if (!f) { perror(argv[4]); return 2; }
    card_start();
    if (getenv("MODEL_PANEL")) { tm.there = 1; tm_wake(); }
    for (unsigned i = 0; i < 65536; i++) ram[i] = rnd();
    mar = rnd() & 0xFFFF; a = rnd() & 255; cy = 0; s = FETCH; pc = lcr = rx_ready = 0;
    ref_inp = p_in; ref_out = p_out; ref_rom = p_rom;
    for (;;) {
        if (panel_end && steps >= panel_end) { tm_hold(0); panel_end = 0; until = steps + 2 * FRAME; }
        if (steps >= until && steps >= hold_end && steps >= panel_end && ka == kn && !rx_ready) {
            if (!fgets(line, sizeof line, f)) break;
            char word[32] = { 0 }, arg[300] = { 0 }; long n = 0;
            line[strcspn(line, "\n")] = 0;
            sscanf(line, "%31s %299s %ld", word, arg, &n);
            if (!*word || *word == '#') continue;
            if (!strcmp(word, "key")) { kn = unescape(line + 4, keys); ka = 0; }
            else if (!strcmp(word, "hold")) { uint8_t k[300]; unescape(arg, k); hold_key = *k; hold_next = steps; hold_end = steps + n * FRAME; }
            else if (!strcmp(word, "wait")) until = steps + atol(arg) * FRAME;
            else if (!strcmp(word, "panel")) { tm_hold(strtoul(arg, 0, 0)); panel_end = steps + n * FRAME; }
            else if (!strcmp(word, "lit")) tm_say();
            else if (!strcmp(word, "screen")) screen(argv[5], arg);
            else if (!strcmp(word, "mem")) { unsigned at = strtoul(arg, 0, 16); for (long i = 0; i < n; i++) printf("%02X%c", ram[(at + i) & 0xFFFF], i == n - 1 ? '\n' : ' '); }
            else if (!strcmp(word, "reset")) { pc = speed_mode = rx_ready = lcr = flow = 0; s = FETCH; card_pins(0); fresh = 1; }
            else if (!strcmp(word, "times")) {
                if (F.n) printf("%ld frames, %.0f steps each on average, %.0f the longest, %ld longer than 1%% too long. The 1802 and the lines %.0f to %.0f, %.0f on average\n", F.n, F.sum / F.n, F.most, F.over, F.least, F.workmost, F.work / F.w);
                memset(&F, 0, sizeof F);
            } else { fprintf(stderr, "what is %s?\n", word); return 2; }
            continue;
        }
        if (steps < hold_end && steps >= hold_next && !rx_ready) { rx_ready = 1; rx_byte = hold_key; hold_next = steps + 2 * FRAME; }
        if (ka < kn && !rx_ready && steps >= next_key) { rx_ready = 1; rx_byte = keys[ka++]; next_key = steps + 640; }
        if (s == FETCH) {
            if (trace) for (int i = 0; i < ncfg; i++) if (cfg[i].v == pc && cfg[i].v > 255 && strncmp(cfg[i].name, "R_", 2)) { fprintf(stderr, "%llu %s A=%02X\n", steps, cfg[i].name, a); break; }
            if (pc == c_UI || pc == c_AGAIN) fresh = 1;      /* (a program or a game begins: the reference starts from there) */
            if (pc == c_REST && why && last_begin) printf("%llu before, %llu for what is sent: %d characters, %d rows, %d cycles slept\n", last_begin - went0, steps - last_begin,
                (uint8_t)(ram[0xFE00 + C("HEAD")] - ram[0xFE00 + C("HEADS")]), ram[0xFE00 + C("BUSY")], ram[0xFE00 + C("SLEPT")] | ram[0xFE01 + C("SLEPT")] << 8);
            if (pc == c_BEGIN && !fresh) {
                went0 = went;
                if (last_begin) { double t = steps - last_begin; F.n++; F.sum += t; if (t > F.most) F.most = t; F.over += t > FRAME * 1.01; }
                last_begin = steps;
                double w = steps - went; F.work += w; F.w++; if (F.w == 1 || w < F.least) F.least = w; if (w > F.workmost) F.workmost = w;
                int on = P.video;
                const char *what = p_frame();
                cpu1802 m = from_rom(0);
                if (!what) what = differ(&m);
                if (!what && cell(VIDEO) != P.video) what = "whether the picture is on";
                if (!what) for (int i = 0; i < 0xF400; i++) if (ram[i] != rm[i]) { what = "memory"; fprintf(stderr, "at %04X: %02X, and %02X in the reference\n", i, ram[i], rm[i]); break; }
                if (!what && on) for (int i = 0; i < 256; i++) if ((ram[(c_OLD << 8) + i] ^ ram[(c_DIF << 8) + i]) != P.pic[i]) { what = "the picture"; break; }
                if (what) {
                    fprintf(stderr, "WRONG: %s, in frame %ld\n", what, P.frames);
                    say("the ROM", &m); say("reference", &R);
                    if (++wrongs == 3) return 1;
                    fresh = 1;
                }
            }
            if (pc == c_GO) {
                went = steps;
                if (fresh) { R = from_rom(0); memcpy(rm, ram, 65536); P.cyc = cell(T); P.frames = 0; fresh = 0; last_begin = 0; ref_idle = 0; ref_flags = 0; }
                ref_flags = (ref_flags & 1) | (cell(EFS) & 14);
                inp_v = cell(KEYS); P.video = cell(VIDEO); P.face = cell(FACE); P.lock = cell(LOCK);
                memcpy(P.pads, ram + (c_MISC << 8), 16);
            }
        }
        step();
        if (faults) { fprintf(stderr, "a fault of the model's\n"); return 1; }
    }
    card_end();
    fprintf(stderr, "%.3f seconds of VMH11's time, %ld sectors read, %ld written. %ld frames held to the reference, %ld with a picture\n", steps / 7372800.0, card.reads, card.writes, P.frames, P.lines);
    return wrongs || faults || card.wrong;
}

int main(int argc, char **argv) {
    if (argc < 5) return 2;
    load_rom(argv[2]); read_cfg(argv[3]);
#define X(n) c_##n = C(#n);
    NAMES
#undef X
    if (!strcmp(argv[1], "fuzz")) return run_fuzz(argc, argv);
    if (!strcmp(argv[1], "times")) return run_times(argc, argv);
    if (!strcmp(argv[1], "play") && argc > 5) return run_play(argc, argv);
    if (!strcmp(argv[1], "run")) return run_session(argc, argv);
    return 2;
}
