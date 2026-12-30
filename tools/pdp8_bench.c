/* The PDP-8's ROM, pdp8.bin, in the machine's model (tools/model.c), held to a second PDP-8 in plain C (tools/pdp8_ref.h) at every
   instruction. tools/test_pdp8.py builds it and runs it.

       pdp8_bench fuzz ROM.bin CFG SEED COUNT
           COUNT programs made up at random, up to eight instructions each: tools/pdp8_made.h
       pdp8_bench devices ROM.bin CFG SEED COUNT
           COUNT instructions for the devices, each with registers made up, and a card (MODEL_CARD) with anything on it: so the disk reads and
           writes in every field
       pdp8_bench run ROM.bin CFG SESSION [OUT]
           The machine from power on, with the card in MODEL_CARD, and somebody at the terminal who types SESSION: tools/pdp8_type.h.
           What the PDP-8 prints goes to OUT, or to stdout. MODEL_CARD_OUT has the card written back at the end, as tools/model.c says.
           A line for each job goes to stderr. PDP8_PROFILE=FILE counts the instructions and their steps, and MODEL_PROFILE=FILE the
           steps by the ROM's own addresses.
       pdp8_bench ref SESSION DISK [DISK]
           The same session on the second PDP-8 alone, with no ROM: what it prints
       pdp8_bench one ROM.bin CFG FIELD WORD [WORD]
           One instruction at 0400 of FIELD, step by step: each address of the ROM, and how many steps

   Lines of a session that begin with "!" are for the bench: !pull (the card is taken out), !put, !reset (the button), !off (power off and on).

   WHERE DOES AN INSTRUCTION BEGIN? The ROM goes to each with DISP on a word of the PDP-8's memory, below $E000. (It uses DISP on its own
   tables too, but they are above.) And in field 7 it goes to each by way of F7GO. At such a moment the ROM is done with the last one: so
   the reference does that one then, and the two are compared.

   WHAT THE OUTSIDE DOES, a key or a printer that is ready, the reference takes from the ROM: when it read a key, or the printer's flag went
   up, in an instruction, the reference gets it just before the same instruction. The disk both have to do for themselves.

   CFG is a text file of name=value lines, which tools/test_pdp8.py writes from the ROM's names. */
#define KEPT 524288                     /* the card's sectors that the model keeps: 256 MB, past the RK05 drives */
#define main model_main
#include "model.c"
#undef main
#include "pdp8_ref.h"
#include "pdp8_made.h"
#include "pdp8_type.h"

static struct { char *name; unsigned v; } cfg[4000];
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
        if (!eq || ncfg == 4000) continue;
        *eq = 0;
        cfg[ncfg].name = strdup(line); cfg[ncfg++].v = strtol(eq + 1, 0, 0);
    }
    fclose(f);
}
/* The ROM's cells and places, looked up once */
enum { DISP_LOW = 17 };                 /* the step disp_low, by its number in gal/steps.txt */
#define NAMES X(ACL) X(ACH) X(IFB) X(DFB) X(IBB) X(PCL) X(PCH) X(CPH) X(JPH) X(EV) X(MQLO) X(MQHI) X(SCN) X(GTFL) X(SFB) X(SPL) X(FLG) \
    X(IEN) X(TWT) X(KBUF) X(KLEFT) X(RSL) X(RSH) X(RCL) X(RCH) X(RDL) X(RDH) X(RML) X(RMH) X(SDUP) X(COLD) X(PL) X(PH) X(SCR) X(NOJUMP) X(GOTO) X(BOOT) X(F7GO) X(INTGO) X(KEY) X(F_KEY) X(F_PR) X(F_RK)
#define X(n) static unsigned c_##n;
NAMES
#undef X
static void cells(void) {
#define X(n) c_##n = C(#n);
    NAMES
#undef X
}
#define cell(n) ((unsigned)ram[0xFE00 | c_##n])
#define put(n, v) (ram[0xFE00 | c_##n] = (v))

/* ---- The PDP-8's words in the ROM's memory: pdp8.asm says how they lie there */
static unsigned word(unsigned at) {
    unsigned w = at & 07777, h = w >> 7, lo = (w & 127) << 1;
    if (at < 070000) return ram[2 * at + 1] << 7 | ram[2 * at] >> 1;       /* (if junk is in its spare bits, this is no word of 12 bits) */
    return ram[0xE000 | h >> 1 << 8 | lo | (h & 1)] | (ram[0xF000 | h >> 2 << 8 | lo | (h >> 1 & 1)] >> (h & 1 ? 4 : 0) & 15) << 8;
}
static void poke(unsigned at, unsigned v) {
    unsigned w = at & 07777, h = w >> 7, lo = (w & 127) << 1;
    rm[at] = v;
    if (at < 070000) { ram[2 * at] = v << 1; ram[2 * at + 1] = v >> 7; return; }
    ram[0xE000 | h >> 1 << 8 | lo | (h & 1)] = v;
    uint8_t *p = &ram[0xF000 | h >> 2 << 8 | lo | (h >> 1 & 1)];
    *p = h & 1 ? (*p & 0x0F) | (v >> 8 << 4) : (*p & 0xF0) | v >> 8;
}
static uint8_t tables[0x800];                   /* the ROM's tables, as they were when it had made them */
static int all_memory(void) {                   /* -1, or where the two are not the same */
    for (unsigned i = 0; i < 32768; i++) if (word(i) != rm[i]) return i;
    for (unsigned i = 0; i < 0x800; i++) if (i >> 8 != 5 && i >> 8 != 6 && ram[0xF800 + i] != tables[i]) {
        fprintf(stderr, "WRONG: the ROM's table at $%04X was written over\n", 0xF800 + i); exit(1);
    }
    return -1;
}

/* ---- The ROM's registers */
static void rom_state(state *m) {
    int packed = cell(IFB) == 0xE0;
    memset(m, 0, sizeof *m);
    m->ac = (cell(ACH) & 31) << 7 | cell(ACL) >> 1; m->l = cell(ACH) >> 5 & 1;
    m->mq = cell(MQHI) << 7 | cell(MQLO) >> 1; m->sc = cell(SCN); m->gtf = cell(GTFL); m->sf = cell(SFB) >> 1;
    m->ifld = cell(IFB) >> 5; m->dfld = cell(DFB) >> 5; m->ib = cell(IBB) >> 5; m->ion = cell(EV) >> 1;
    m->pc = packed ? (cell(CPH) & 31) << 7 | cell(SPL) >> 1 : (cell(PCH) & 31) << 7 | cell(PCL) >> 1;
}
static const char *wrong_state(const state *m) {
    int packed = cell(IFB) == 0xE0;
    if (cell(ACL) & 1) return "ACL is odd";
    if (m->ac != R.ac) return "AC"; if (m->l != R.l) return "L"; if (m->pc != R.pc) return "PC"; if (m->mq != R.mq) return "MQ";
    if (m->sc != R.sc) return "the step counter"; if (m->gtf != R.gtf) return "GT"; if (m->sf != R.sf) return "the fields put away";
    if (m->ifld != R.ifld) return "the instructions' field"; if (m->dfld != R.dfld) return "the data field";
    if (m->ib != R.ib) return "the next field"; if (m->ion != R.ion) return "ION";
    if (cell(IBB) != cell(IFB) && !(cell(EV) & 1)) return "EV: a CIF is not waiting";
    if (!packed && cell(PCH) >> 5 != R.ifld) return "PCH's field";
    if (cell(CPH) != (packed ? 0xE0 | R.pc >> 7 : cell(PCH))) return "CPH";
    if (!packed && cell(JPH) != (cell(EV) ? c_NOJUMP >> 8 : cell(PCH))) return "JPH";
    return 0;
}
#define twelve(lo, hi) (cell(hi) << 7 | cell(lo) >> 1)
static const char *wrong_device(void) {         /* and the devices' registers */
    unsigned f = cell(FLG);
    if (!(f & c_F_KEY) != !D.kf) return "the keyboard's flag"; if (!(f & c_F_PR) != !D.tf) return "the printer's flag";
    if (!(f & c_F_RK) != !(D.sta & 04177)) return "the disk's flag"; if (cell(KBUF) != D.kbuf) return "the key";
    if (cell(IEN) != (D.ie ? c_F_KEY | c_F_PR : 0) + (D.cmd & 0400 ? c_F_RK : 0)) return "who may interrupt";
    if (twelve(RSL, RSH) != D.sta) return "the disk's status"; if (twelve(RCL, RCH) != D.cmd) return "the disk's command";
    if (twelve(RDL, RDH) != D.da) return "the disk's sector"; if (twelve(RML, RMH) != D.ma) return "the disk's address";
    return 0;
}
static void say_state(const char *who, const state *m) {
    fprintf(stderr, "  %-10s PC=%o%04o L=%o AC=%04o MQ=%04o SC=%02o GT=%o DF=%o IB=%o SF=%02o ION=%o\n",
            who, m->ifld, m->pc, m->l, m->ac, m->mq, m->sc, m->gtf, m->dfld, m->ib, m->sf, m->ion);
}
/* The machine is at a step's end. Does an instruction of the PDP-8 begin? */
static int begins(void) {
    if (s == DISP_LOW && jump_taken() && mar < 0xE000) return 1;
    return s == FETCH && pc == c_F7GO;
}

static unsigned long long instr;
static struct { unsigned long long n, steps; } prof[4096];
static state before;
static unsigned prev_ir;
static int interrupted;                 /* the ROM has just let an interrupt in */

static unsigned long long waited;       /* instructions of loops that only wait, which the ROM did in one go */

/* The reference does what the ROM has done, and they are compared */
static int both(int every, int devices) {
    state m;
    int bad = -1;
    before = R; prev_ir = rm[R.ifld << 12 | R.pc];
    int n = ref_exec();
    if (prev_ir >> 8 == 4 && R.pc == ((before.pc + 1) & 07777)) {   /* ISZ X, and JMP back to it: the ROM may have done all its turns */
        unsigned next = R.ifld << 12 | R.pc;
        rom_state(&m);
        if (m.pc == ((before.pc + 2) & 07777) && rm[next] == (05200 | (before.pc & 0177)) && before.pc >> 7 == R.pc >> 7)
            for (int i = 0; R.pc != m.pc && i < 8192; i++) { n = ref_exec(); waited++; type_n++; }
    }
    R.delay = 0; D.sent = 0;
    if (interrupted) {
        if (!R.ion || !ref_irq()) { fprintf(stderr, "WRONG: an interrupt that the reference has no reason for\n"); return 1; }
        ref_int(); interrupted = 0;
    }
    rom_state(&m);
    for (int i = 0; i < nwrote; i++) if (word(wrote[i].at) != rm[wrote[i].at]) bad = wrote[i].at;
    if (bad < 0 && every) bad = all_memory();
    const char *what = wrong_state(&m);
    if (!what && devices) what = wrong_device();
    if (!what && bad < 0 && n >= 0) return 0;
    fprintf(stderr, "WRONG after instruction %llu, %04o at %o%04o: %s\n", instr, prev_ir, before.ifld, before.pc, what ? what : bad >= 0 ? "memory" : "HLT");
    if (bad >= 0) fprintf(stderr, "  the word at %05o is %04o and should be %04o\n", bad, word(bad), rm[bad]);
    say_state("before", &before); say_state("the ROM", &m); say_state("reference", &R);
    if (devices) fprintf(stderr, "  the reference's disk: status %04o, command %04o, sector %04o, address %04o\n", D.sta, D.cmd, D.da, D.ma);
    return 1;
}

static int start_rom(unsigned until) {          /* power on, up to this address */
    for (unsigned i = 0; i < 65536; i++) ram[i] = rand();
    mar = rand() & 0xFFFF; a = rand() & 255; cy = rand() & 1;
    pc = speed_mode = rx_ready = lcr = flow = 0;
    s = FETCH;
    for (unsigned long long from = steps; !(s == FETCH && pc == until); step())
        if (steps - from > 5000000) { fprintf(stderr, "WRONG: the ROM does not start\n"); return 0; }
    memcpy(tables, ram + 0xF800, sizeof tables);
    return 1;
}

/* ---------------------------------------------------------------- programs made up at random */
static int run_fuzz(int argc, char **argv) {
    unsigned long long count = strtoull(argv[5], 0, 0), longest = 0, seven = 0, into = 0, ints = 0;
    static unsigned char met[4096];
    int wrongs = 0, words = 0;
    srand(atoi(argv[4]));
    made_seed += strtoull(argv[4], 0, 0) * 7919;
    for (int i = 0; i < 100; i++) rnd();
    if (!start_rom(c_BOOT)) return 1;
    for (int i = 0; i < 32768; i++) poke(i, rnd() & 07777);
    for (unsigned long long k = 0; k < count; k++) {
        make_test(poke);
        ref_reset_devices();
        int asks = rnd() % 4 == 0;                              /* the disk is done, and may interrupt */
        if (asks) { D.cmd = 0400; D.sta = 04000; }
        put(ACL, R.ac << 1); put(ACH, R.ac >> 7 | R.l << 5 | (rnd() & 0xC0));
        put(MQLO, R.mq << 1); put(MQHI, R.mq >> 7); put(SCN, R.sc); put(GTFL, R.gtf); put(SFB, R.sf << 1);
        put(IFB, R.ifld << 5); put(IBB, R.ifld << 5); put(DFB, R.dfld << 5); put(EV, R.ion << 1);
        put(PL, R.pc << 1); put(PH, R.ifld << 5 | R.pc >> 7);
        put(FLG, asks ? c_F_RK : 0); put(IEN, c_F_KEY | c_F_PR | (asks ? c_F_RK : 0)); put(TWT, 0);
        a = rnd() & 255; cy = rnd() & 1;
        pc = c_GOTO; s = FETCH; interrupted = 0;
        while (!begins()) step();
        for (int i = 0; i < MADE_LONG; i++) {
            unsigned ir = rm[R.ifld << 12 | R.pc];
            if (not_made(ir)) break;
            unsigned long long t0 = steps;
            met[ir] = 1; seven += R.ifld == 7;
            do { if (s == FETCH && pc == c_INTGO) { interrupted = 1; ints++; } step(); } while (!begins() && steps - t0 < 20000);
            if (steps - t0 >= 20000) { fprintf(stderr, "WRONG: %04o at %o%04o never ends\n", ir, R.ifld, R.pc); return 1; }
            if (steps - t0 > longest) longest = steps - t0;
            int bad = both(i == 0 && (k & 0xFFF) == 0, 0);
            instr++;
            for (int j = 0; j < nwrote; j++) if (wrote[j].at >> 12 == 7) { into++; break; }
            if (bad) {
                if (++wrongs == 6) return 1;
                for (int j = 0; j < 32768; j++) poke(j, rm[j]);
                break;
            }
        }
    }
    for (int i = 0; i < 4096; i++) words += met[i];
    int bad = all_memory();
    if (bad >= 0) { fprintf(stderr, "WRONG at the end: the word at %05o\n", bad); return 1; }
    printf("%llu instructions, %llu of them in field 7 and %llu that stored into it, %d different ones, %llu interrupts, the longest took %llu steps, %llu waited\n",
           instr, seven, into, words, ints, longest, waited);
    return wrongs != 0;
}

/* ---------------------------------------------------------------- the whole machine */
enum { FIRST = 491520, APART = 8192 };          /* where the drives are on the card */
static int card_there(int d) { return d < 2; }
static int card_sector(int write, int d, int n, uint16_t *w) {
    static const uint8_t none[512];
    const uint8_t *p = card.sec[FIRST + d * APART + n];
    if (!card.in) return 0;
    if (!p) p = none;
    for (int i = 0; i < 256; i++) {
        unsigned v = p[2 * i] | p[2 * i + 1] << 8;
        if (!write) w[i] = v & 07777;
        else if (v != w[i]) { fprintf(stderr, "WRONG: word %d of sector %d on drive %d is %o on the card, and should be %o\n", i, n, d, v, w[i]); exit(1); }
    }
    return 1;
}
static void put12(unsigned lo, unsigned hi, unsigned v) { ram[0xFE00 | lo] = v << 1; ram[0xFE00 | hi] = v >> 7; }
static int run_devices(int argc, char **argv) {
    static const unsigned kinds[] = { 06000, 06030, 06040, 06740, 06740, 06740 };
    unsigned long long count = strtoull(argv[5], 0, 0);
    int wrongs = 0;
    card_start();
    srand(atoi(argv[4]));
    made_seed += strtoull(argv[4], 0, 0) * 104729;
    for (int i = 0; i < 100; i++) rnd();
    if (!start_rom(c_BOOT)) return 1;
    ref_there = card_there; ref_sector = card_sector;
    for (int i = 0; i < 32768; i++) poke(i, rnd() & 07777);
    for (unsigned long long k = 0; k < count; k++) {
        make_test(poke);
        unsigned at = R.ifld << 12 | R.pc, ir = kinds[rnd() % 6] | (rnd() & 7);
        int key = rnd() & 1, sent = rnd() & 1;
        if (R.pc == 07777) continue;
        poke(at, ir); poke(at + 1, 07000);
        ref_reset_devices();
        D.kf = rnd() & 1; D.kbuf = rnd() & 0377; D.tf = rnd() & 1; D.ie = rnd() & 1;
        if (D.tf) sent = 0;                                     /* (the ROM knows of a character on its way only until the flag is up) */
        D.cmd = rnd() & 07777; if (rnd() % 8) D.cmd &= ~4; if (rnd() % 4) D.cmd &= ~02001;        /* most often a drive that is there, and read or write */
        if (rnd() & 1) D.cmd |= 070;                            /* field 7 */
        D.da = rnd() & 07777; D.ma = rnd() & 1 ? awkward() : rnd() & 07777; D.sta = rnd() & 1 ? 0 : rnd() & 1 ? 04000 : 04202;
        put(ACL, R.ac << 1); put(ACH, R.ac >> 7 | R.l << 5 | (rnd() & 0xC0));
        put(MQLO, R.mq << 1); put(MQHI, R.mq >> 7); put(SCN, R.sc); put(GTFL, R.gtf); put(SFB, R.sf << 1);
        put(IFB, R.ifld << 5); put(IBB, R.ifld << 5); put(DFB, R.dfld << 5); put(EV, R.ion << 1);
        put(PL, R.pc << 1); put(PH, R.ifld << 5 | R.pc >> 7);
        put12(c_RSL, c_RSH, D.sta); put12(c_RCL, c_RCH, D.cmd); put12(c_RDL, c_RDH, D.da); put12(c_RML, c_RMH, D.ma);
        put(KBUF, D.kbuf); put(TWT, 0);
        put(FLG, (D.kf ? c_F_KEY : 0) | (D.tf ? c_F_PR : 0) | (D.sta & 04177 ? c_F_RK : 0));
        put(IEN, (D.ie ? c_F_KEY | c_F_PR : 0) + (D.cmd & 0400 ? c_F_RK : 0));
        rx_ready = 0;
        pc = c_GOTO; s = FETCH;
        while (!begins()) step();
        rx_ready = key; rx_byte = 'a' + rnd() % 26; put(TWT, sent); put(KLEFT, rnd() & 1 ? 0xFF : rnd());
        unsigned was = cell(FLG);
        out_len = 0; scr_len = 0; ref_print = type_print;
        for (unsigned long long t0 = steps; step(), !begins(); ) if (steps - t0 > 40000000) { fprintf(stderr, "WRONG: %04o never ends\n", ir); return 1; }
        if (key && !rx_ready) { D.kf = 1; D.kbuf = (rx_byte - 32) | 0200; }
        if (cell(FLG) & ~was & c_F_PR) D.tf = 1;
        if (both((k & 0xFFF) == 0, 1)) wrongs++;
        else if (out_len != (ir == 06044 || ir == 06046) || (out_len && out[0] != (R.ac & 0177))) { fprintf(stderr, "WRONG: %04o printed something else\n", ir); wrongs++; }
        if (wrongs == 6) return 1;
        if (wrongs) for (int j = 0; j < 32768; j++) poke(j, rm[j]);
        instr++;
    }
    int bad = all_memory();
    if (bad >= 0) { fprintf(stderr, "WRONG at the end: the word at %05o\n", bad); return 1; }
    if (faults || card.wrong) { fprintf(stderr, "card: %ld things wrong\n", card.wrong); return 1; }
    printf("%llu instructions, %ld sectors read and %ld written\n", instr, card.reads, card.writes);
    return wrongs != 0;
}

static unsigned long long job_steps, job_instr, disk_steps, job_disk, wait_steps, job_wait;
static long job_reads, job_writes;
static int pending = 1;                         /* the ROM has just started: the reference starts now too */
static FILE *pf;
static void job_done(const char *job) {
    fprintf(stderr, "job %s: %llu instructions, %llu steps, %llu of them the disk's, %ld sectors read, %ld written\n",
            job, instr - job_instr, steps - job_steps, disk_steps - job_disk, card.reads - job_reads, card.writes - job_writes);
    if (pf) {
        fprintf(pf, "job %s\n", job);
        for (int i = 0; i < 4096; i++) if (prof[i].n) fprintf(pf, "%04o %llu %llu\n", i, prof[i].n, prof[i].steps);
    }
    memset(prof, 0, sizeof prof);
    job_steps = steps; job_instr = instr; job_reads = card.reads; job_writes = card.writes; job_disk = disk_steps;
}
static int bench_do(char *what) {
    what[strcspn(what, "\n")] = 0;
    if (!strcmp(what, "pull")) card.in = 0;
    else if (!strcmp(what, "put")) { card.in = 1; card_power(); }
    else if (!strcmp(what, "reset") || !strcmp(what, "off")) {
        if (*what == 'o') { for (unsigned i = 0; i < 65536; i++) ram[i] = rand(); card_power(); mar = rand() & 0xFFFF; }
        pc = speed_mode = rx_ready = lcr = flow = 0; s = FETCH; card_pins(0); pending = 1;
    } else { fprintf(stderr, "what is !%s?\n", what); exit(2); }
    return 0;
}

static int run_session(int argc, char **argv) {
    const char *by_address = getenv("MODEL_PROFILE"), *profile = getenv("PDP8_PROFILE");
    unsigned long long from = 0, last = 0, max = getenv("PDP8_MAX") ? strtoull(getenv("PDP8_MAX"), 0, 0) : 20000000000ULL, key_steps = 0;
    unsigned flags = 0;
    size_t seen = 0;
    int rc = 0, rx_was = 0;                     /* rx_was: a key was waiting as the instruction began */
    card_start();
    srand(1);
    if (profile) pf = fopen(profile, "w");
    type_open(argv[4]);
    type_done = job_done; type_do = bench_do;
    ref_there = card_there; ref_sector = card_sector;
    for (unsigned i = 0; i < 65536; i++) ram[i] = rand();
    mar = rand() & 0xFFFF; a = rand() & 255; cy = rand() & 1;
    pc = 0; s = FETCH;
    for (;;) {
        if (s == FETCH) {
            at = pc;
            if (pc == c_INTGO) interrupted = 1;
            if (pc == c_COLD) pending = 1;
            if (pc == c_KEY && !rx_ready && steps - key_steps > 100000) {      /* the ROM itself waits for a key */
                int k = (key_steps = steps, type_n += 100000, type_next());
                if (k < 0) break;
                if (k) { rx_ready = 1; rx_byte = k; }
                continue;
            }
        }
        if (begins()) {
            if (pending) {                                                      /* the first instruction of all */
                uint16_t w[256];
                state m;
                memset(&R, 0, sizeof R); memset(rm, 0, sizeof rm); ref_reset_devices();
                if (card_sector(0, 0, 0, w)) memcpy(rm, w, sizeof w);
                memcpy(tables, ram + 0xF800, sizeof tables);
                rom_state(&m);
                const char *what = wrong_state(&m);
                int bad = all_memory();
                if (what || bad >= 0) { fprintf(stderr, "WRONG at the start: %s %05o\n", what ? what : "memory", bad); say_state("the ROM", &m); exit(1); }
                pending = interrupted = 0;
            } else {
                unsigned up = cell(FLG) & ~flags;
                if (rx_was && !rx_ready) { D.kf = 1; D.kbuf = type_capital(rx_byte) | 0200; }
                if (up & c_F_PR) D.tf = 1;
                if (both((instr & 0xFFFFF) == 0, 1)) { rc = 1; break; }
                prof[prev_ir].n++; prof[prev_ir].steps += steps - from;
                if (ref_dev == 074) disk_steps += steps - from;
                instr++;
            }
            from = steps; flags = cell(FLG);
            if (out_len != seen) { seen = out_len; last = steps; }
            int k = type_look();
            if (k < 0) break;
            if (k) {
                if (rx_ready) { fprintf(stderr, "WRONG: the last key was never read\n"); rc = 1; break; }
                rx_ready = 1; rx_byte = k; last = steps;
            }
            rx_was = rx_ready;
            if (steps - last > max && type_n > type_until) { fprintf(stderr, "WRONG: nothing happens any more\n"); say_state("the ROM", &R); rc = 1; break; }
        }
        if (by_address) { prof_steps[s == FETCH ? pc : at]++; if (s == FETCH) prof_times[pc]++; }
        step();
    }
    FILE *f = argc > 5 ? fopen(argv[5], "wb") : stdout;
    fwrite(out, 1, out_len, f);
    if (argc > 5) fclose(f);
    fprintf(stderr, "all: %llu instructions, and %llu of loops that only wait, %llu steps, %ld sectors read, %ld written\n", instr, waited, steps, card.reads, card.writes);
    if (faults) fprintf(stderr, "fault: %ld\n", faults);
    if (card.wrong) fprintf(stderr, "card: %ld things wrong\n", card.wrong);
    if (pf) fclose(pf);
    card_end();
    if (by_address) prof_end(by_address);
    return rc || faults || card.wrong;
}

static int run_ref(int argc, char **argv) {
    type_start(argv[2], argc - 3, argv + 3);
    for (;; instr++) {
        int k = type_look();
        if (k < 0) break;
        if (k) { D.kf = 1; D.kbuf = type_capital(k) | 0200; }
        if (ref_step() < 0) { fprintf(stderr, "HLT at %o%04o\n", R.ifld, R.pc - 1); break; }
    }
    type_end();
    fprintf(stderr, "%llu instructions\n", instr);
    return 0;
}

/* One instruction at 0400. Every word of memory is 0500, but those that count by themselves are 0477. AC is 1234, and the data field is 1 */
static int run_one(int argc, char **argv) {
    if (!start_rom(c_BOOT)) return 1;
    unsigned f = atoi(argv[4]);
    for (int i = 0; i < 32768; i++) poke(i, (i & 07770) == 010 ? 0477 : 0500);
    for (int i = 5; i < argc; i++) poke(f << 12 | (0400 + i - 5), strtoul(argv[i], 0, 8));
    put(ACL, 01234 << 1); put(ACH, 01234 >> 7); put(IFB, f << 5); put(IBB, f << 5); put(DFB, 0x20); put(EV, 0); put(FLG, 0); put(IEN, 3); put(TWT, 0);
    put(PL, 0); put(PH, f << 5 | 2);
    pc = c_GOTO; s = FETCH;
    while (!begins()) step();
    unsigned long long t0 = steps, was = steps;
    int where = -1;
    do {
        if (s == FETCH) { if (where >= 0) printf("%04X %llu\n", where, steps - was); where = pc; was = steps; }
        step();
    } while (!begins() && steps - t0 < 20000);
    printf("%04X %llu\nall %llu\n", where, steps - was, steps - t0);
    return 0;
}

int main(int argc, char **argv) {
    if (argc >= 4 && !strcmp(argv[1], "ref")) return run_ref(argc, argv);
    if (argc < 5) { fprintf(stderr, "see the head of tools/pdp8_bench.c\n"); return 2; }
    load_rom(argv[2]); read_cfg(argv[3]); cells();
    if (!strcmp(argv[1], "fuzz") && argc >= 6) return run_fuzz(argc, argv);
    if (!strcmp(argv[1], "devices") && argc >= 6) return run_devices(argc, argv);
    if (!strcmp(argv[1], "run")) return run_session(argc, argv);
    if (!strcmp(argv[1], "one") && argc >= 6) return run_one(argc, argv);
    return 2;
}
