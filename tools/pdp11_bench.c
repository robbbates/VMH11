/* The PDP-11's ROM, pdp11.bin, in the machine's model (tools/model.c), held to a second PDP-11 in plain C
   (tools/pdp11_ref.h) at every instruction. tools/test_pdp11.py builds it and runs it.

       pdp11_bench fuzz ROM.bin CFG SEED COUNT
           COUNT instructions made up at random, each with registers made up at random: see run_fuzz
       pdp11_bench one ROM.bin CFG WORD WORD WORD
           One instruction, from its first step to the next one's: each step's address in the ROM. See run_one
       pdp11_bench run ROM.bin CFG SCRIPT [OUT]
           The machine from power on, with the card in MODEL_CARD, and somebody at the terminal who does what SCRIPT
           says: see run_script. What the PDP-11 prints goes to OUT, or to stdout. MODEL_CARD_OUT has the card
           written back at the end, as tools/model.c says. A line for each job goes to stderr: its instructions, its
           steps, and the card's sectors
           PDP11_PROFILE=FILE counts instruction words and their steps, job by job. MODEL_PROFILE=FILE counts the steps by
           the ROM's own addresses. PDP11_NOREF=1 runs without the reference, twice as fast

   At every instruction: the ROM's registers and flags, read from its cells, must be the reference's, and so must every
   byte that the instruction stored. Every so often all of memory is compared too, up to $DFFF.

   Where is one instruction done and the next begun? The ROM goes to every instruction with DISP, and to nothing else but its
   own made-up instructions in the page SYSP (pdp11.asm). So the second step of a DISP that jumps is the start of an
   instruction: the word's address is in the cells PCL and PCH.

   CFG is a text file of name=value lines, which tools/test_pdp11.py writes from the ROM's names. */
#define KEPT 524288                     /* the card's sectors that the model keeps: 256 MB, past the RK05 drives */
#define main model_main
#include "model.c"
#undef main
#include "pdp11_ref.h"

enum { DISP_LOW = 17 };                 /* the step disp_low, by its number in gal/steps.txt */

/* ---------------------------------------------------------------- what CFG says */
static struct { const char *name; long v; } cfg[6000];
static int ncfg;
static long C(const char *name) {
    for (int i = 0; i < ncfg; i++) if (!strcmp(cfg[i].name, name)) return cfg[i].v;
    fprintf(stderr, "the configuration has no %s\n", name); exit(2);
}
static void read_cfg(const char *path) {
    FILE *f = fopen(path, "r");
    char line[200];
    if (!f) { fprintf(stderr, "cannot read %s\n", path); exit(2); }
    while (fgets(line, sizeof line, f)) {
        char *eq = strchr(line, '=');
        if (!eq) continue;
        if (ncfg == 6000) { fprintf(stderr, "too many names in %s\n", path); exit(2); }
        *eq = 0;
        cfg[ncfg].name = strdup(line);
        cfg[ncfg++].v = strtol(eq + 1, 0, 0);
    }
    fclose(f);
}

/* The cells, by their numbers in page $FE. They are looked up once */
static unsigned c_r[8], c_resl, c_resh, c_tl, c_th, c_cf, c_vf, c_psx, k_sysp, go, halt, wait_, start_at;
static unsigned v_off, v_cmp, v_cmpb, v_dec, v_inc, v_add, v_sub, v_nc, v_incb, v_decb, v_on, v_n, v_nv;
static void cells(void) {
    static const char *names[8] = { "R0L", "R1L", "R2L", "R3L", "R4L", "R5L", "SPL", "PCL" };
    for (int i = 0; i < 8; i++) c_r[i] = C(names[i]);
    c_resl = C("RESL"); c_resh = C("RESH"); c_tl = C("TL"); c_th = C("TH"); c_cf = C("CF"); c_vf = C("VF"); c_psx = C("PSX");
    k_sysp = C("SYSP") >> 8; go = C("GOPC"); halt = C("HALT"); wait_ = C("WAIT"); start_at = C("BOOT");
    v_off = C("V_OFF"); v_cmp = C("V_CMP"); v_cmpb = C("V_CMPB"); v_dec = C("V_DEC"); v_inc = C("V_INC"); v_add = C("V_ADD");
    v_sub = C("V_SUB"); v_nc = C("V_NC"); v_incb = C("V_INCB"); v_decb = C("V_DECB"); v_on = C("V_ON"); v_n = C("V_N"); v_nv = C("V_NV");
}
#define cell(n) ((unsigned)ram[0xFE00 | (n)])
#define cell2(n) (cell(n) | cell((n) + 1) << 8)
static void put(unsigned n, unsigned v) { ram[0xFE00 | n] = v; }
static void put2(unsigned n, unsigned v) { put(n, v); put(n + 1, v >> 8); }

/* ---------------------------------------------------------------- the ROM's PDP-11, and the reference's */
typedef typeof(R) state;

/* The flags, worked out here from what pdp11.asm says of its cells, and apart from the ROM's own VSET. -1: V's note is none
   that there is */
static int model_flags(void) {
    unsigned vf = cell(c_vf), r = cell2(c_resl), s = cell2(c_tl), c = cell(c_cf) != 0, n = r >> 15, z = !r, v, d;
    if (vf == v_off) v = 0;
    else if (vf == v_on) v = 1;
    else if (vf == v_n) { v = 0; n = 1; }
    else if (vf == v_nv) { v = 1; n = 1; }
    else if (vf == v_cmp) { d = s - r; v = ((s ^ d) & (s ^ r)) >> 15 & 1; }
    else if (vf == v_cmpb) { d = s - r; v = ((s ^ d) & (s ^ r)) >> 7 & 1; }
    else if (vf == v_add) { d = r - s; v = (~(s ^ d) & (s ^ r)) >> 15 & 1; }
    else if (vf == v_sub) { d = r + s; v = ((s ^ d) & (d ^ r)) >> 15 & 1; }
    else if (vf == v_dec) v = r == 0x7FFF;
    else if (vf == v_inc) v = r == 0x8000;
    else if (vf == v_decb) v = r >> 8 == 0x7F;
    else if (vf == v_incb) v = r >> 8 == 0x80;
    else if (vf == v_nc) v = n ^ c;
    else return -1;
    return n << 3 | z << 2 | v << 1 | c;
}
static void model_state(state *m) {
    int f = model_flags();
    for (int i = 0; i < 8; i++) m->r[i] = cell2(c_r[i]);
    m->ps = cell(c_psx) | (f < 0 ? 0 : f);
}
/* The cells the other way, with V left as a note, of numbers made up that give it, so that the ROM is seen to work it out */
static unsigned rnd(void) {
    static unsigned long long x = 88172645463325252ULL;
    static int seeded;
    if (!seeded) { seeded = 1; x ^= (unsigned long long)rand() << 20 ^ rand(); }
    x ^= x << 13; x ^= x >> 7; x ^= x << 17;
    return x >> 16;
}
static void put_state(const state *m) {
    for (int i = 0; i < 8; i++) put2(c_r[i], m->r[i]);
    put(c_psx, m->ps & 0xF0);
    put(c_cf, m->ps & PC_C ? 0xFF : 0);
    unsigned want = m->ps & 15;
    if ((want & (PC_N | PC_Z)) == (PC_N | PC_Z)) {
        put2(c_resl, 0); put(c_vf, want & PC_V ? v_nv : v_n); put2(c_tl, rnd());
        return;
    }
    for (int i = 0; i < 50; i++) {
        unsigned kinds[] = { v_off, v_on, v_cmp, v_cmpb, v_dec, v_inc, v_add, v_sub, v_nc, v_incb, v_decb };
        unsigned r = want & PC_Z ? 0 : rnd() % 4 ? (rnd() & 0x7FFF) | 1 : 0x7FFF, k = kinds[rnd() % 11];
        if (want & PC_N) r = rnd() % 4 ? r | 0x8000 : 0x8000;
        if (k == v_cmpb || k == v_incb || k == v_decb) {
            r = want & PC_Z ? 0 : want & PC_N ? 0x80 | (rnd() & 1 ? rnd() & 0x7F : 0) : rnd() & 1 ? (rnd() & 0x7E) + 1 : 0x7F;
            r |= r << 8;
        }
        if (k == v_add || k == v_sub || k == v_cmp || k == v_cmpb) {    /* C and the note must be of one sum */
            unsigned s = rnd() & 0xFFFF, d;
            if (k == v_cmpb) { s &= 255; d = (s - r) & 255; if ((s < d) != !!(want & PC_C)) continue; }
            else if (k == v_cmp) { d = (s - r) & 0xFFFF; if ((s < d) != !!(want & PC_C)) continue; }
            else if (k == v_add) { d = (r - s) & 0xFFFF; if ((s + d > 0xFFFF) != !!(want & PC_C)) continue; }
            else { d = (r + s) & 0xFFFF; if ((d < s) != !!(want & PC_C)) continue; }
            put2(c_tl, s);
        } else put2(c_tl, rnd());
        put2(c_resl, r); put(c_vf, k);
        if (model_flags() == (int)want) return;
    }
    put2(c_resl, want & PC_Z ? 0 : want & PC_N ? 0x8000 : 1);
    put(c_vf, want & PC_V ? v_on : v_off);
}
static int wrong_state(const state *m) {
    for (int i = 0; i < 8; i++) if (m->r[i] != R.r[i]) return 1;
    return m->ps != R.ps || (cell(c_cf) != 0 && cell(c_cf) != 0xFF) || model_flags() < 0;
}
static void say_state(const char *who, const state *m) {
    fprintf(stderr, "  %-9s", who);
    for (int i = 0; i < 8; i++) fprintf(stderr, " %s=%06o", i == 6 ? "SP" : i == 7 ? "PC" : (char[]){ 'R', '0' + i, 0 }, m->r[i]);
    fprintf(stderr, " PS=%03o %s%s%s%s\n", m->ps, m->ps & 8 ? "N" : "-", m->ps & 4 ? "Z" : "-", m->ps & 2 ? "V" : "-", m->ps & 1 ? "C" : "-");
}

/* ---------------------------------------------------------------- the devices, as far as the reference has to know */
static int dev_there(unsigned at) {
    unsigned x = at & 0xFF;
    return at >= 0xFF00 && (x < 0x10 || x == 0x66 || x == 0x67 || (x >= 0x70 && x < 0x7A) || x >= 0xFE);
}

/* An instruction may leave PC where nothing can be run: an odd address, or one in the top 8K. The next one then traps before
   it has begun, and the ROM does that as part of the jump. 0: it traps for ever */
static int ref_go(void) {
    int n = ref_step(), traps = 0;
    if (n < 0) return n;
    while (R.r[7] & 1 || R.r[7] >= TOP) {
        if (++traps > 3) return -3;
        ref_trap(4);
    }
    return 0;
}

static unsigned long long instr;
static struct { unsigned long long n, steps; } prof[65536];

/* CLRB (R)+ in the loop CMP #n,R - BLOS - CLRB (R)+ - BR may have gone on to clear more, up to a page's end, without coming back:
   see CLRL in pdp11.asm. So the reference goes round the loop, four instructions a byte, until its R is where the ROM's is. If
   the ROM did something else than the loop would, they never meet, or do not agree afterwards */
static void more_clears(unsigned word, const state *m) {
    if ((word & 0177770) != 0105020 || (word & 7) > 5) return;
    for (int k = 0; k < 256 && m->r[word & 7] != R.r[word & 7]; k++)
        for (int i = 0; i < 4; i++) {
            unsigned at = R.r[7];
            if (at & 1 || at >= TOP) return;
            prof[rmem[at] | rmem[at + 1] << 8].n++;
            instr++;
            if (ref_go() < 0 || touched_dev || touched_high) return;
        }
}

/* ---------------------------------------------------------------- instructions made up at random */
/* Each test: registers and flags made up, with numbers that are hard on the flags; three words of code at an address made up,
   often near the end of a page so that PC's high half moves, or at the end of memory. The reference does it first. If it
   halts or waits, touches a device's register, uses the stack above memory, or stores into its own three words, it is taken
   back and another is made up. Then the ROM's cells are set, the ROM starts at GOPC, and at the second instruction that
   it goes to, everything is compared */
static unsigned awkward(void) {
    static const uint16_t v[] = { 0, 0, 1, 2, 0x7F, 0x80, 0xFF, 0x100, 0x7FFF, 0x8000, 0x8000, 0x8001, 0xFFFE, 0xFFFF, 0xFFFF, 0xFF00 };
    return rnd() & 1 ? v[rnd() % 16] : rnd() & 0xFFFF;
}
static unsigned place(void) {                           /* an address, most of them good, and often at the end of a page */
    unsigned x = rnd() % 0xE0 << 8 | (rnd() & 1 ? (0xFA + rnd() % 12) & 255 : rnd() & 255);
    if (rnd() % 12) x &= ~1;
    if (rnd() % 40 == 0) x = 0xDFF8 + rnd() % 16;
    if (rnd() % 60 == 0) x = 0xE000 + rnd() % 0x1F00;
    return x;
}

static int run_fuzz(int argc, char **argv) {
    load_rom(argv[2]);
    read_cfg(argv[3]);
    cells();
    srand(atoi(argv[4]));
    unsigned long long count = strtoull(argv[5], 0, 0), done = 0, longest = 0, lost = 0, total = 0;
    static unsigned long long met[256], forms[65536];
    int wrongs = 0;
    for (unsigned i = 0; i < 65536; i++) ram[i] = rand();
    pc = mar = a = cy = speed_mode = rx_ready = lcr = 0;        /* power on, so that the ROM makes its tables */
    s = FETCH;
    while (!(s == FETCH && pc == start_at)) if (step(), steps > 2000000) { fprintf(stderr, "WRONG: the ROM does not start\n"); return 1; }
    memcpy(rmem, ram, 65536);
    for (; done < count; done++) {
        state start;
        uint8_t code[10], old[10];
        unsigned at;
        int len, skip;
        for (;;) {
            for (int i = 0; i < 6; i++) R.r[i] = rnd() & 1 ? place() : awkward();
            R.r[6] = (rnd() % 0xDF00 + 0x40) & ~1;
            if (rnd() & 1) R.r[6] = (R.r[6] & 0xFF00) | ((0xFC + rnd() % 8) & 0xFE);
            R.ps = rnd() & 0xEF;
            at = rnd() % 0xE0 << 8 | (rnd() & 1 ? 0xFA + rnd() % 6 : rnd() & 255);
            at &= ~1;
            if (at > 0xDFFA) at = 0xDFFA + (rnd() % 3) * 2;
            for (int i = 0; i < 3; i++) {
                unsigned w = i == 0 ? rnd() : rnd() % 3 ? place() : awkward();
                if (i && rnd() & 1) w = (w - at) & 0xFFFF;
                if (i && rnd() % 4 == 0) w = (w - R.r[rmem[at] & 7]) & 0xFFFF;
                code[2 * i] = w; code[2 * i + 1] = w >> 8;
            }
            if (rnd() % 8 == 0) code[1] &= 0x8F;                /* more of those with one operand or none, */
            if (rnd() % 16 == 0) code[1] = 0;
            if (rnd() % 8 == 0) code[1] = 0x70 | (code[1] & 0xF);       /*   and of the long ones */
            if (rnd() % 8 == 0) {                               /* and two registers that are the same */
                unsigned w = code[0] | code[1] << 8;
                w = (w & 0xFE3F) | (w & 7) << 6;
                code[0] = w; code[1] = w >> 8;
            }
            for (int v = 0; v < 0x40; v += 4) {                 /* the vectors lead somewhere */
                unsigned w = place() & ~1; if (w >= 0xE000) w = 0x4000;
                if (v == at || v + 2 == at) continue;
                rmem[v] = ram[v] = w; rmem[v + 1] = ram[v + 1] = w >> 8; ram[v + 2] = rmem[v + 2] &= 0xEF; ram[v + 3] = rmem[v + 3];
            }
            len = 6; skip = 0;
            if (rnd() % 16 == 0) {                              /* the loop that clears memory, from its CLRB */
                unsigned r = rnd() % 6, n = rnd() & 1 ? R.r[r] + rnd() % 300 : rnd() % 4 ? place() : R.r[r] - rnd() % 300;
                if (at > 0xDFF6) at = 0xDFF6;
                unsigned w[5] = { 022700 | r, n, 0101400 | (rnd() & 0x7F), 0105020 | r, 000773 };
                if (rnd() % 8 == 0) w[rnd() % 5] ^= 1 << rnd() % 16;                /* (or nearly) */
                for (int i = 0; i < 5; i++) { code[2 * i] = w[i]; code[2 * i + 1] = w[i] >> 8; }
                len = 10; skip = 6;
            }
            R.r[7] = at + skip;
            start = R;
            for (int i = 0; i < len && at + i < 0xE000; i++) { old[i] = rmem[at + i]; rmem[at + i] = code[i]; }
            nwrote = 0;
            int n = ref_go(), ok = n >= 0 && !touched_dev && !touched_high;
            for (int i = 0; i < nwrote && ok; i++) ok = (unsigned)(wrote[i].at - at) >= len && wrote[i].at < TOP;
            if (ok) break;
            while (nwrote) { nwrote--; rmem[wrote[nwrote].at] = wrote[nwrote].was; }
            for (int i = 0; i < len && at + i < 0xE000; i++) rmem[at + i] = old[i];
        }
        for (int i = 0; i < len && at + i < 0xE000; i++) ram[at + i] = code[i];
        put_state(&start);
        unsigned word = code[skip] | code[skip + 1] << 8;
        met[word >> 8]++; forms[word]++;
        unsigned long long t0 = steps;
        pc = go; s = FETCH;
        a = rnd() & 255; cy = rnd() & 1;
        for (int n = 0; ; step()) {
            if (s == DISP_LOW && jump_taken() && cell(c_r[7] + 1) != k_sysp && ++n == 2) break;
            if ((s == FETCH && pc == halt) || steps - t0 > 100000) {
                fprintf(stderr, "WRONG: %06o %06o %06o at %06o never ends\n", word, code[skip ? 0 : 2] | code[skip ? 1 : 3] << 8, code[skip ? 2 : 4] | code[skip ? 3 : 5] << 8, at);
                say_state("before", &start); say_state("reference", &R);
                return 1;
            }
        }
        if (steps - t0 > longest) longest = steps - t0;
        total += steps - t0;
        state m;
        model_state(&m);
        more_clears(word, &m);
        unsigned bad_at = 0x10000;
        if (lost_v) {                                           /* V in the PS that was pushed: whichever the ROM has */
            unsigned at_ps = wrote[0].at;
            if ((ram[at_ps] ^ rmem[at_ps]) == PC_V) { rmem[at_ps] ^= PC_V; lost++; }
        }
        for (int i = 0; i < nwrote; i++) if (ram[wrote[i].at] != rmem[wrote[i].at]) bad_at = wrote[i].at;
        if ((done & 0xFF) == 0) for (unsigned x = 0; x < TOP; x++) if (ram[x] != rmem[x]) { bad_at = x; break; }
        if (wrong_state(&m) || bad_at < 0x10000 || mar != (R.r[7] | 1)) {
            fprintf(stderr, "WRONG in test %llu, code %06o %06o %06o at %06o:\n", done,
                    word, code[skip ? 0 : 2] | code[skip ? 1 : 3] << 8, code[skip ? 2 : 4] | code[skip ? 3 : 5] << 8, at);
            if (bad_at < 0x10000) fprintf(stderr, "  memory at %06o is %03o and should be %03o\n", bad_at, ram[bad_at], rmem[bad_at]);
            if (mar != (R.r[7] | 1)) fprintf(stderr, "  the ROM went to the code at %06o\n", mar & ~1);
            say_state("before", &start); say_state("the ROM", &m); say_state("reference", &R);
            fprintf(stderr, "  the ROM's cells: RES=%04X T=%04X CF=%02X VF=%02X\n", cell2(c_resl), cell2(c_tl), cell(c_cf), cell(c_vf));
            if (++wrongs == 8) return 1;
            memcpy(rmem, ram, 65536);                           /* go on from what the ROM has: there may be more */
        }
    }
    int codes = 0, words = 0;
    for (int i = 0; i < 256; i++) codes += met[i] != 0;
    for (int i = 0; i < 65536; i++) words += forms[i] != 0;
    printf("%llu instructions, %d high bytes met, %d different words, the longest took %llu steps, %.0f on average\n",
           done, codes, words, longest, (double)total / done);
    return wrongs != 0;
}

/* One instruction at $1000, with R0 = $2000, R1 = $2100, and so on, and every word of memory holding the number $4000. Prints the
   ROM's address at every step, a line for each instruction of the ROM: address and steps. test_pdp11.py puts the listing's lines to them */
static int run_one(int argc, char **argv) {
    load_rom(argv[2]);
    read_cfg(argv[3]);
    cells();
    pc = mar = a = cy = speed_mode = rx_ready = lcr = 0;
    s = FETCH;
    while (!(s == FETCH && pc == start_at)) if (step(), steps > 2000000) return 1;
    for (unsigned i = 0; i < 0xE000; i++) ram[i] = i & 1 ? 0x40 : 0;
    for (int i = 0; i < 3; i++) { unsigned w = strtoul(argv[4 + i], 0, 8); ram[0x1000 + 2 * i] = w; ram[0x1001 + 2 * i] = w >> 8; }
    state m = { 0 };
    for (int i = 0; i < 7; i++) m.r[i] = 0x2010 + 0x100 * i;
    m.r[7] = 0x1000;
    put_state(&m);
    put2(c_resl, 1); put(c_vf, v_off); put(9, 0x80);
    pc = go; s = FETCH;
    int on = 0, at = 0, n = 0;
    for (;; step()) {
        if (s == FETCH) { if (on && n) printf("%04X %d\n", at, n); at = pc; n = 0; }
        n++;
        if (s == DISP_LOW && jump_taken() && cell(c_r[7] + 1) != k_sysp) { if (on) { printf("%04X %d\n", at, n); return 0; } on = 1; n = -1; }
        if (steps > 3000000) return 1;
    }
}

/* ---------------------------------------------------------------- the machine, and somebody at the terminal */
static int pending = 1;                 /* the reference takes its state from the ROM at the next instruction */
static unsigned long long ints, taken_over;
static state before;
static unsigned prev_word;
static unsigned long long prof_from;

static void boundary(void) {            /* the ROM is at the start of an instruction */
    state m;
    unsigned at = mar & ~1;
    prof[prev_word].steps += steps - prof_from;
    prof_from = steps;
    model_state(&m);
    if (pending) { R = m; memcpy(rmem, ram, 65536); pending = 0; taken_over++; }
    else {
        more_clears(prev_word, &m);
        if (lost_v && (ram[wrote[0].at] ^ rmem[wrote[0].at]) == PC_V) rmem[wrote[0].at] ^= PC_V;
        int bad_at = -1;
        for (int i = 0; i < nwrote; i++) if (ram[wrote[i].at] != rmem[wrote[i].at]) bad_at = wrote[i].at;
        if ((instr & 0xFFFF) == 0) for (unsigned x = 0; x < TOP; x++) if (ram[x] != rmem[x]) { bad_at = x; break; }
        if (bad_at >= 0 || wrong_state(&m) || at != R.r[7]) {
            fprintf(stderr, "WRONG after instruction %llu, %06o:\n", instr, prev_word);
            if (bad_at >= 0) fprintf(stderr, "  memory at %06o is %03o and should be %03o\n", bad_at, ram[bad_at], rmem[bad_at]);
            say_state("before", &before); say_state("the ROM", &m); say_state("reference", &R);
            exit(1);
        }
    }
    before = R;
    prev_word = ram[at] | ram[at + 1] << 8;
    prof[prev_word].n++;
    instr++;
    nwrote = 0;
    int n = ref_go();
    if (touched_dev || touched_high || n == REF_HALT || n == -3 || prev_word == 5) pending = 1;   /* (5 is RESET) */
}

/* SCRIPT has a line for each thing to do:
       type TEXT       TEXT is typed. \r is the return key, \t the tab, \d Ctrl-D and \x the delete key. Each key comes when the PDP-11 has nothing to do, or after a third
                       of a second
       wait TEXT       until the PDP-11 has printed TEXT, after what it had printed at the last wait
       job NAME        the job before ends here, and this one begins
       pass N          N tenths of a second go by
       off, reset      power off and on, or the button
       pull, put, swap the card is taken out; it is put back; the one in MODEL_CARD2 is put in
   At the end of SCRIPT the machine is stopped */
static uint8_t *unescape(const char *p, size_t *n) {
    uint8_t *q = malloc(strlen(p) + 1);
    for (*n = 0; *p && *p != '\n'; p++)
        if (*p == '\\' && p[1]) { p++; q[(*n)++] = *p == 'r' ? 13 : *p == 'n' ? 10 : *p == 't' ? 9 : *p == 'd' ? 4 : *p == 'x' ? 0177 : *p; }
        else q[(*n)++] = *p;
    return q;
}
static void junk(void) {                /* power on: nothing is known but that PC is 0 and the UART is reset */
    for (unsigned i = 0; i < 65536; i++) ram[i] = rand();
    mar = rand() & 0xFFFF; a = rand() & 255; cy = rand() & 1;
    pc = speed_mode = rx_ready = lcr = flow = 0;
    s = FETCH; pending = 1;
}
static void card_swap(void) {
    const char *path = getenv("MODEL_CARD2");
    uint8_t one[512];
    FILE *f = path ? fopen(path, "rb") : 0;
    if (!f) { fprintf(stderr, "MODEL_CARD2: there is no second card\n"); exit(2); }
    for (unsigned long n = 0; n < KEPT; n++) { free(card.sec[n]); card.sec[n] = 0; }
    for (unsigned long n = 0; n < KEPT && fread(one, 1, 512, f) == 512; n++) {
        int used = 0;
        for (int i = 0; i < 512; i++) used |= one[i];
        if (used) { card.sec[n] = malloc(512); memcpy(card.sec[n], one, 512); }
    }
    fclose(f);
}

static int run_script(int argc, char **argv) {
    load_rom(argv[2]);
    read_cfg(argv[3]);
    cells();
    unsigned intgo = C("INTGO");
    card_start();
    FILE *script = fopen(argv[4], "r");
    if (!script) { perror(argv[4]); return 2; }
    char text[4000], job[200] = "";
    uint8_t *keys = 0, *want = 0;
    size_t nkeys = 0, key_at = 0, nwant = 0, from = 0;
    unsigned long long max = getenv("PDP11_MAX") ? strtoull(getenv("PDP11_MAX"), 0, 0) : 3000000000ULL;     /* steps for one line */
    unsigned long long since = 0, last_key = 0, job_steps = 0, job_instr = 0, pass_to = 0, idle_steps = 0, job_idle = 0;
    long job_reads = 0, job_writes = 0;
    unsigned waits = 0, mem = 0;
    int have = 0, noref = getenv("PDP11_NOREF") != 0, stuck = 0;
    const char *by_address = getenv("MODEL_PROFILE"), *profile = getenv("PDP11_PROFILE");
    FILE *pf = profile ? fopen(profile, "w") : 0;
    srand(1);
    junk();
    for (;; ) {
        if (s == FETCH) {
            at = pc;
            if (pc == wait_) {
                static unsigned long long last;
                if (steps - last < 200) { idle_steps += steps - last; waits++; } else waits = 0;
                last = steps;
            }
            if (pc == intgo) { ints++; if (!pending) { nwrote = 0; ref_trap(a); } waits = 0; }
            while (!have) {
                if (!fgets(text, sizeof text, script)) strcpy(text, "end");
                char *arg = strchr(text, ' ');
                if (arg) *arg++ = 0; else arg = "";
                text[strcspn(text, "\n")] = 0;
                since = steps;
                if (!*text || *text == '#') continue;
                if (!strcmp(text, "type")) { keys = unescape(arg, &nkeys); key_at = 0; have = 1; waits = 0; last_key = steps; }
                else if (!strcmp(text, "wait")) { want = unescape(arg, &nwant); have = 2; }
                else if (!strcmp(text, "pass")) { pass_to = steps + (unsigned long long)atoi(arg) * 737280; have = 3; }
                else if (!strcmp(text, "off")) { junk(); card_pins(0); card_power(); from = out_len; at = pc; }
                else if (!strcmp(text, "reset")) { pc = speed_mode = rx_ready = lcr = flow = 0; card_pins(0); pending = 1; from = out_len; }
                else if (!strcmp(text, "pull")) card.in = 0;
                else if (!strcmp(text, "put")) { card.in = 1; card_power(); }
                else if (!strcmp(text, "swap")) { card_swap(); card.in = 1; card_power(); }
                else if (!strcmp(text, "job") || !strcmp(text, "end")) {
                    if (*job) {
                        fprintf(stderr, "job %s: %llu instructions, %llu steps, %llu of them waiting, %ld sectors read, %ld written\n",
                                job, instr - job_instr, steps - job_steps, idle_steps - job_idle, card.reads - job_reads, card.writes - job_writes);
                        if (pf) {
                            fprintf(pf, "job %s\n", job);
                            for (int i = 0; i < 65536; i++) if (prof[i].n) fprintf(pf, "%06o %llu %llu\n", i, prof[i].n, prof[i].steps);
                        }
                    }
                    memset(prof, 0, sizeof prof);
                    snprintf(job, sizeof job, "%.*s", (int)strcspn(arg, "\n"), arg);
                    job_steps = steps; job_instr = instr; job_reads = card.reads; job_writes = card.writes; job_idle = idle_steps;
                    if (!strcmp(text, "end")) goto done;
                } else { fprintf(stderr, "SCRIPT: what is %s?\n", text); return 2; }
            }
            if (have == 1 && !rx_ready && ((waits > 50 && steps - last_key > 20000) || steps - last_key > 2500000)) {
                if (key_at == nkeys) have = 0;
                else { rx_ready = 1; rx_byte = keys[key_at++]; last_key = steps; waits = 0; }
            }
            if (have == 2 && out_len >= from + nwant) {
                static size_t seen;
                if (seen < from) seen = from;
                for (; seen + nwant <= out_len; seen++) if (!memcmp(out + seen, want, nwant)) { have = 0; from = seen + nwant; break; }
            }
            if (have == 3 && steps >= pass_to) have = 0;
            if (steps - since > max) { fprintf(stderr, "WRONG: nothing comes of \"%s\"\n", text); stuck = 1; break; }
        }
        if (s == DISP_LOW && jump_taken() && cell(c_r[7] + 1) != k_sysp) { if (noref) instr++; else boundary(); }
        if (by_address) { prof_steps[s == FETCH ? pc : at]++; if (s == FETCH) prof_times[pc]++; }
        step();
    }
done:;
    FILE *f = argc > 5 ? fopen(argv[5], "wb") : stdout;
    fwrite(out, 1, out_len, f);
    if (argc > 5) fclose(f);
    if (stuck) {
        state m; model_state(&m); say_state("the ROM", &m);
        fprintf(stderr, "the ROM is at $%04X, after %llu instructions; it printed \"...%.*s\"\n", at, instr, (int)(out_len > 60 ? 60 : out_len), out + (out_len > 60 ? out_len - 60 : 0));
    }
    fprintf(stderr, "all: %llu instructions, %llu interrupts, %llu times the reference was set by the ROM, %ld sectors read, %ld written\n",
            instr, ints, taken_over, card.reads, card.writes);
    if (faults) fprintf(stderr, "fault: %ld\n", faults);
    if (card.wrong) fprintf(stderr, "card: %ld things wrong\n", card.wrong);
    if (getenv("PDP11_DUMP")) { FILE *d = fopen(getenv("PDP11_DUMP"), "wb"); fwrite(ram, 1, 65536, d); fclose(d); }
    if (pf) fclose(pf);
    card_end();
    if (by_address) prof_end(by_address);
    (void)mem;
    return stuck || faults || card.wrong;
}

int main(int argc, char **argv) {
    if (argc >= 5 && !strcmp(argv[1], "run")) return run_script(argc, argv);
    if (argc >= 6 && !strcmp(argv[1], "fuzz")) return run_fuzz(argc, argv);
    if (argc >= 7 && !strcmp(argv[1], "one")) return run_one(argc, argv);
    fprintf(stderr, "pdp11_bench fuzz ROM.bin CFG SEED COUNT\npdp11_bench run ROM.bin CFG SCRIPT [OUT]\n");
    return 2;
}
