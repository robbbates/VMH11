/* The 6809's ROM, 6809.bin, in the machine's model (tools/model.c), held to a second 6809 in plain C
   (tools/m6809_ref.h) at every instruction. tools/test_6809.py builds it and runs it.

       m6809_bench cmd ROM.bin CFG FILE.CMD [STATS.json] < keys
           A FLEX program (a .CMD file) on the ROM's 6809, with five of FLEX's routines as a few bytes of
           6809 code that call the ROM: WARMS (the end), GETCHR, PUTCHR, PSTRNG and PCRLF. What it prints
           goes to stdout. It is for programs that test a 6809, such as W. Schwotzer's CPUTEST
       m6809_bench fuzz ROM.bin CFG SEED COUNT
           COUNT instructions made up at random, each with registers made up at random: see run_fuzz
       m6809_bench flex ROM.bin CFG [STATS.json] < keys
           The machine from power on, with the card in MODEL_CARD: the ROM loads FLEX from drive 0, and the keys
           are typed at it, each when the ROM waits for one. What FLEX prints goes to stdout. Some bytes among the
           keys are not keys:
             $FF    power off and on: RAM full of junk, and a card that has to be started again
             $FE    the reset button
             $FD n  n tenths of a second pass, with the machine waiting
             $FB    the card is taken out and the one in MODEL_CARD2 put in
             $FC    the card is taken out; $FA: it is put back in
             $F9    from here, the keys are typed at a program that looks for one (ROM call 2) as well as at
                    one that waits: until $F8, a look finds the next key there
           MODEL_CARD_OUT has the card written back at the end, as tools/model.c says
           M6809_UNPATCH=1 takes the calls 10 and 11 out of FLEX again, once the ROM has put them in: FLEX reads its
           files with its own code, as on a 6809. M6809_DUMP=FILE writes the 64K of RAM there at the end

   At every instruction: the ROM's registers and flags, read from its cells, must be the reference's, and
   so must every byte that the instruction stored. Every so often all of memory is compared too, but for the
   ROM's own RAM, from PRIVATE to $FF00.

   Where is one instruction done and the next begun? The ROM goes to every instruction with DISP, and to
   nothing else (6809.asm, at its top). So the second step of a DISP that jumps is the start of an
   instruction: the 6809's PC is in the cells PCL and PCH, and MAR is on the code. The ROM's calls, the
   code $01, are not done by the reference: after one, it takes the ROM's registers as they are.

   M6809_PROFILE=FILE writes, for each code met, how many times it was done, its steps and a 6809's cycles, and for
   each postbyte how many times and its instructions' steps: tools/test_6809.py profile reads it.
   MODEL_PROFILE=FILE counts the steps by the ROM's own addresses, as tools/model.c does (only for flex).

   CFG is a text file of name=value lines, which tools/test_6809.py writes from the ROM's names. */
#define KEPT 524288                     /* the card's sectors that the model keeps: 256 MB, past FLEX's four drives */
#define main model_main
#include "model.c"
#undef main
#include "m6809_ref.h"

enum { DISP_LOW = 17 };                 /* the step disp_low, by its number in gal/steps.txt */

/* ---------------------------------------------------------------- what CFG says */
static struct { const char *name; long v; } cfg[4000];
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
        if (ncfg == 4000) { fprintf(stderr, "too many names in %s\n", path); exit(2); }
        *eq = 0;
        cfg[ncfg].name = strdup(line);
        cfg[ncfg++].v = strtol(eq + 1, 0, 0);
    }
    fclose(f);
}

/* The cells, by their numbers in page $FE. They are looked up once */
static unsigned c_aa, c_bb, c_dp, c_xl, c_xh, c_yl, c_yh, c_ul, c_uh, c_sl, c_sh, c_pcl, c_pch;
static unsigned c_nf, c_zf, c_vf, c_cf, c_hf, c_efi, c_va, c_vb, c_vr, k_sub8, k_16;
static unsigned private_from, go, halt, keywait, keyin, sstat, loadflex;
#define PRIVATE_TO 0xFF00               /* the ROM's own RAM is from PRIVATE to here: $FF00 up is the 6809's again */
static int kept_out(unsigned at) { return at >= private_from && at < PRIVATE_TO; }
static void cells(void) {
    c_aa = C("AA"); c_bb = C("BB"); c_dp = C("DPR"); c_xl = C("XL"); c_xh = C("XH"); c_yl = C("YL"); c_yh = C("YH");
    c_ul = C("UL"); c_uh = C("UH"); c_sl = C("SL"); c_sh = C("SH"); c_pcl = C("PCL"); c_pch = C("PCH");
    c_nf = C("NF"); c_zf = C("ZF"); c_vf = C("VF"); c_cf = C("CF"); c_hf = C("HF"); c_efi = C("EFI");
    c_va = C("VA"); c_vb = C("VB"); c_vr = C("VR"); k_sub8 = C("K_SUB8"); k_16 = C("K_16");
    private_from = C("PRIVATE"); go = C("GO"); halt = C("HALT"); keywait = C("KEYWAIT"); keyin = C("KEYIN"); sstat = C("SSTAT"); loadflex = C("LOADFLEX");
}
#define cell(n) ((unsigned)ram[0xFE00 | (n)])
static void put(unsigned n, uint8_t v) { ram[0xFE00 | n] = v; }

/* ---------------------------------------------------------------- the ROM's 6809, and the reference's */
typedef typeof(R) state;

/* V, as the ROM has it (6809.asm, THE FLAGS): VF is $00 or $80, or it says that V is still to be worked out of the
   note that a subtract, a compare or a sum of 16 bits left in VA, VB and VR: the overflow of a subtract is a sign
   that the two numbers' signs could not give. It is worked out here from what the head of 6809.asm says, apart
   from the ROM's own VSURE. -1: VF is none of those */
static int model_v(void) {
    unsigned vf = cell(c_vf), a = cell(c_va), b = cell(c_vb), r = cell(c_vr);
    if (vf == 0 || vf == 0x80) return vf >> 7;
    if (vf == k_sub8) a = (r + b) & 255;            /* 8 bits: the number before is the answer and the number taken away, added */
    if (vf == k_sub8 || vf == k_16) return ((a ^ b) & (a ^ r)) >> 7 & 1;
    return -1;
}
/* The ROM's registers. Its flags are one to a cell (6809.asm, THE FLAGS): CC is made of them here */
static void model_state(state *m) {
    m->a = cell(c_aa); m->b = cell(c_bb); m->dp = cell(c_dp);
    m->x = cell(c_xl) | cell(c_xh) << 8; m->y = cell(c_yl) | cell(c_yh) << 8;
    m->u = cell(c_ul) | cell(c_uh) << 8; m->s = cell(c_sl) | cell(c_sh) << 8;
    m->pc = cell(c_pcl) | cell(c_pch) << 8;
    m->cc = (cell(c_efi) & (CE | CF | CI)) | (cell(c_hf) & 0x10 ? CH : 0) | (cell(c_nf) & 0x80 ? CN : 0)
          | (cell(c_zf) ? 0 : CZ) | (model_v() > 0 ? CV : 0) | (cell(c_cf) ? CC_ : 0);
}
/* The cells the other way. The bits of a flag's cell that say nothing are made up, so that the ROM is seen to
   look only at the one that does. With junk, V is as often left as a note, of numbers made up that give it, so
   that the ROM is seen to work it out when an instruction asks for it */
static void put_state(const state *m, int junk) {
    put(c_aa, m->a); put(c_bb, m->b); put(c_dp, m->dp);
    put(c_xl, m->x); put(c_xh, m->x >> 8); put(c_yl, m->y); put(c_yh, m->y >> 8);
    put(c_ul, m->u); put(c_uh, m->u >> 8); put(c_sl, m->s); put(c_sh, m->s >> 8);
    put(c_pcl, m->pc); put(c_pch, m->pc >> 8);
    unsigned r = junk ? rand() : 0, nz = junk ? (rand() & 255) | 1 : 1;
    put(c_nf, (m->cc & CN ? 0x80 : 0) | (r & 0x7F));
    put(c_zf, m->cc & CZ ? 0 : nz);
    put(c_vf, m->cc & CV ? 0x80 : 0);
    if (junk && (r >> 7 & 3))
        do {
            put(c_va, rand()); put(c_vb, rand()); put(c_vr, rand());
            put(c_vf, r >> 7 & 2 ? k_16 : k_sub8);
        } while (model_v() != !!(m->cc & CV));
    put(c_hf, (m->cc & CH ? 0x10 : 0) | (r >> 14 & 0xEF));
    put(c_cf, m->cc & CC_ ? 0xFF : 0);
    put(c_efi, m->cc & (CE | CF | CI));
}
/* Is the ROM's state wrong? Its registers, and the two cells that must hold only certain numbers */
static int wrong_state(const state *m) {
    return m->a != R.a || m->b != R.b || m->dp != R.dp || m->cc != R.cc || m->x != R.x || m->y != R.y
        || m->u != R.u || m->s != R.s || m->pc != R.pc
        || (cell(c_cf) != 0 && cell(c_cf) != 0xFF) || (cell(c_efi) & ~(CE | CF | CI)) || model_v() < 0;
}
static void say_state(const char *who, const state *m) {
    fprintf(stderr, "  %-9s PC=%04X A=%02X B=%02X DP=%02X CC=%02X X=%04X Y=%04X U=%04X S=%04X\n",
            who, m->pc, m->a, m->b, m->dp, m->cc, m->x, m->y, m->u, m->s);
}
static void say_cells(void) {
    fprintf(stderr, "  the ROM's flags: NF=%02X ZF=%02X VF=%02X CF=%02X HF=%02X EFI=%02X, and V's note: VA=%02X VB=%02X VR=%02X\n",
            cell(c_nf), cell(c_zf), cell(c_vf), cell(c_cf), cell(c_hf), cell(c_efi), cell(c_va), cell(c_vb), cell(c_vr));
}

/* What kind of code is at an address: for counting what was met. The first page is 0-255, after $10 256-511,
   and after $11 512-767 */
#define KINDS 768
static unsigned kind_at(const uint8_t *m, uint16_t at) {
    unsigned op = m[at];
    return op == 0x10 ? 256 | m[(uint16_t)(at + 1)] : op == 0x11 ? 512 | m[(uint16_t)(at + 1)] : op;
}
/* The postbyte, if the code is an indexed one; or -1 */
static int postbyte_at(const uint8_t *m, uint16_t at) {
    unsigned k = kind_at(m, at), op = k & 255, n = k > 255 ? 2 : 1;
    int idx = (op >= 0x30 && op <= 0x33) || (op & 0xF0) == 0x60 || ((op & 0x30) == 0x20 && op >= 0x80);
    return idx ? m[(uint16_t)(at + n)] : -1;
}

/* ---------------------------------------------------------------- one instruction at a time */
static int pending = 1;                 /* the reference takes its state from the ROM at the next instruction */
static unsigned long long instr, cycles6809;
static unsigned prev_op = 256, prev_pc;
static state before;
static int ref_bad;                     /* the reference found a code that is no instruction */

static void take_over(void) {
    model_state(&R);
    memcpy(rmem, ram, 65536);
    nwrote = 0;
}
static void compare_all(const char *when) {
    for (unsigned x = 0; x < 65536; x++)
        if (!kept_out(x) && rmem[x] != ram[x]) {
            fprintf(stderr, "WRONG %s: memory at %04X is %02X, and the reference has %02X (instruction %llu)\n",
                    when, x, ram[x], rmem[x], instr);
            exit(1);
        }
}
/* M6809_PROFILE=FILE: for each code (and the code after $10 or $11), how many times, its steps and its cycles */
static struct { unsigned long long n, steps, cycles; } prof[768];
static unsigned long long prof_pb[256], prof_pbs[256];  /* and how many times each postbyte, and their instructions' steps */
static int prof_pbk = -1;
static unsigned long long prof_mk[1024], prof_mks[1024];  /* PSHS, PULS, PSHU and PULU: by the registers they take */
static int prof_mkk = -1;
static int prof_key = -1;
static unsigned long long prof_from;
static void profile_end(void) {
    if (!getenv("M6809_PROFILE")) return;
    FILE *f = fopen(getenv("M6809_PROFILE"), "w");
    for (int k = 0; k < 768; k++)
        if (prof[k].n) fprintf(f, "%s%02X %llu %llu %llu\n", k < 256 ? "" : k < 512 ? "10" : "11", k & 255, prof[k].n, prof[k].steps, prof[k].cycles);
    for (int k = 0; k < 256; k++)
        if (prof_pb[k]) fprintf(f, "postbyte %02X %llu %llu\n", k, prof_pb[k], prof_pbs[k]);
    for (int k = 0; k < 1024; k++)
        if (prof_mk[k]) fprintf(f, "mask %02X%02X %llu %llu\n", 0x34 + k / 256, k & 255, prof_mk[k], prof_mks[k]);
    fclose(f);
}
/* The ROM is at the start of an instruction: the code op, at PC */
static void boundary(unsigned op) {
    state m;
    if (prof_key >= 0) prof[prof_key].steps += steps - prof_from;
    if (prof_pbk >= 0) prof_pbs[prof_pbk] += steps - prof_from;
    if (prof_mkk >= 0) prof_mks[prof_mkk] += steps - prof_from;
    prof_pbk = prof_mkk = -1;
    prof_from = steps;
    model_state(&m);
    if (pending) { take_over(); pending = 0; }
    else {
        if (wrong_state(&m)) {
            fprintf(stderr, "WRONG after instruction %llu, code %02X at %04X:\n", instr, prev_op, prev_pc);
            say_state("before", &before); say_state("the ROM", &m); say_state("reference", &R); say_cells();
            exit(1);
        }
        for (int i = 0; i < nwrote; i++)
            if (!kept_out(wrote[i].at) && ram[wrote[i].at] != rmem[wrote[i].at]) {
                fprintf(stderr, "WRONG after instruction %llu, code %02X at %04X: memory at %04X is %02X and should be %02X\n",
                        instr, prev_op, prev_pc, wrote[i].at, ram[wrote[i].at], rmem[wrote[i].at]);
                say_state("before", &before);
                exit(1);
            }
        if ((instr & 0xFFFFF) == 0) compare_all("on the way");
    }
    if (rmem[R.pc] != op) {
        fprintf(stderr, "WRONG at instruction %llu: the ROM fetched %02X at %04X, and the reference has %02X there\n",
                instr, op, R.pc, rmem[R.pc]);
        exit(1);
    }
    before = R;
    prev_op = op; prev_pc = R.pc;
    instr++;
    prof_key = op == 0x10 ? 256 + rmem[(R.pc + 1) & 0xFFFF] : op == 0x11 ? 512 + rmem[(R.pc + 1) & 0xFFFF] : op;
    if (op == 0x01) { prof[prof_key].n++; pending = 1; return; }
    if (postbyte_at(rmem, R.pc) >= 0) prof_pb[prof_pbk = postbyte_at(rmem, R.pc)]++;            /* a call to the ROM */
    if (op >= 0x34 && op <= 0x37) prof_mk[prof_mkk = (op - 0x34) * 256 + rmem[(R.pc + 1) & 0xFFFF]]++;
    int n = ref_step();
    if (n == BAD) { ref_bad = 1; pending = 1; return; }
    cycles6809 += n;
    prof[prof_key].n++; prof[prof_key].cycles += n;
}

/* ---------------------------------------------------------------- a FLEX program */
/* FLEX's routines, as the program finds them: a few bytes of 6809 code each, which call the ROM.
   $01 $00 sends A, $01 $01 waits for a key and puts it in A, and $01 $0F stops */
static const struct { uint16_t at; uint8_t n, code[16]; } flex_stubs[] = {
    { 0xCD03, 2, { 0x01, 0x0F } },                                      /* WARMS: the end */
    { 0xCD15, 3, { 0x01, 0x01, 0x39 } },                                /* GETCHR */
    { 0xCD18, 3, { 0x01, 0x00, 0x39 } },                                /* PUTCHR */
    { 0xCD1E, 3, { 0x7E, 0xCE, 0x00 } },                                /* PSTRNG: JMP $CE00 */
    { 0xCD24, 13, { 0x34, 0x02, 0x86, 0x0D, 0x01, 0x00, 0x86, 0x0A,     /* PCRLF: PSHS A  LDA #$0D  (send) */
                    0x01, 0x00, 0x35, 0x02, 0x39 } },                   /*   LDA #$0A  (send)  PULS A  RTS */
    { 0xCE00, 14, { 0xBD, 0xCD, 0x24, 0xA6, 0x80, 0x81, 0x04, 0x27,     /* JSR PCRLF  LDA ,X+  CMPA #4  BEQ +4 */
                    0x04, 0x01, 0x00, 0x20, 0xF6, 0x39 } },             /*   (send)  BRA back to LDA  RTS */
    { 0xCE20, 7, { 0x10, 0xCE, 0xC0, 0x7F, 0x7E, 0, 0 } },              /* the start: LDS #$C07F, JMP to the program */
};

/* cmd and fuzz run the 6809 without FLEX: when the ROM, from a reset, is about to load FLEX from the card,
   it starts the 6809 at its reset vector instead, as a ROM with no FLEX would */
static void no_flex(void) {
    if (s == FETCH && pc == loadflex) {
        put(c_pch, ram[0xFFFE]); put(c_pcl, ram[0xFFFF]);
        pc = go;
    }
}

static int run_cmd(int argc, char **argv) {
    load_rom(argv[2]);
    read_cfg(argv[3]);
    cells();
    static uint8_t keys[1 << 16];
    long nkeys = fread(keys, 1, sizeof keys, stdin), key_at = 0;
    unsigned long long max = getenv("M6809_MAX") ? strtoull(getenv("M6809_MAX"), 0, 0) : 20000000000ULL;
    srand(1);
    for (unsigned i = 0; i < 65536; i++) ram[i] = rand();       /* power on: RAM is anything */
    FILE *f = fopen(argv[4], "rb");
    if (!f) { perror(argv[4]); return 2; }
    int c, start = -1;
    while ((c = getc(f)) != EOF) {                              /* records: $02, the address, the count, the bytes; */
        if (c == 0x02) {                                        /*   $16 and the address to start at */
            int hi = getc(f), lo = getc(f), n = getc(f);
            for (int at = hi << 8 | lo; n-- > 0; at++) ram[at & 0xFFFF] = getc(f);
        } else if (c == 0x16) {
            int hi = getc(f), lo = getc(f);
            start = hi << 8 | lo;
        }
    }
    fclose(f);
    if (start < 0) { fprintf(stderr, "%s: no address to start at\n", argv[4]); return 2; }
    for (unsigned i = 0; i < sizeof flex_stubs / sizeof *flex_stubs; i++)
        memcpy(ram + flex_stubs[i].at, flex_stubs[i].code, flex_stubs[i].n);
    ram[0xCE25] = start >> 8; ram[0xCE26] = start;
    ram[0xFFFE] = 0xCE; ram[0xFFFF] = 0x20;                     /* the reset vector */
    pc = mar = a = cy = speed_mode = rx_ready = lcr = 0;
    s = FETCH;
    const char *ended = "budget";
    while (steps < max) {
        no_flex();
        if (s == FETCH) {
            at = pc;
            if (pc == halt) { ended = "halt"; break; }
            if (pc == keyin && !rx_ready) {
                if (key_at >= nkeys) { ended = "needkey"; break; }
                rx_ready = 1; rx_byte = keys[key_at++];
            }
        }
        if (s == DISP_LOW && jump_taken()) boundary(ram[mar]);
        step();
    }
    fwrite(out, 1, out_len, stdout);
    if (!pending) compare_all("at the end");
    double seconds = steps / 7372800.0;
    fprintf(stderr, "%s: %llu steps, %llu instructions, %llu cycles of a 6809: %.1f steps a cycle, as a %.3f MHz 6809%s\n",
            ended, steps, instr, cycles6809, (double)steps / (cycles6809 ? cycles6809 : 1), cycles6809 / seconds / 1e6,
            ref_bad ? "; the reference found a code that is no instruction" : "");
    if (faults) fprintf(stderr, "fault: %ld\n", faults);
    if (argc > 5) {
        FILE *st = fopen(argv[5], "w");
        fprintf(st, "{\"ended\":\"%s\",\"steps\":%llu,\"instr\":%llu,\"cycles\":%llu}\n", ended, steps, instr, cycles6809);
        fclose(st);
    }
    return strcmp(ended, "halt") || faults || ref_bad ? 1 : 0;
}

/* ---------------------------------------------------------------- FLEX from the card */
static void junk(void) {                /* power on: nothing is known but that PC is 0 and the UART is reset */
    for (unsigned i = 0; i < 65536; i++) ram[i] = rand();
    mar = rand() & 0xFFFF; a = rand() & 255; cy = rand() & 1;
    pc = speed_mode = rx_ready = lcr = 0;
    s = FETCH;
}
static void card_swap(void) {           /* the card is taken out, and the one in MODEL_CARD2 put in */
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
    card_pins(0x22);                    /* (it is let go, whatever the ROM was doing) */
    card_power();
}

static int run_flex(int argc, char **argv) {
    load_rom(argv[2]);
    read_cfg(argv[3]);
    cells();
    card_start();
    static uint8_t keys[1 << 16];
    long nkeys = fread(keys, 1, sizeof keys, stdin), key_at = 0;
    unsigned long long max = getenv("M6809_MAX") ? strtoull(getenv("M6809_MAX"), 0, 0) : 20000000000ULL, waited = 0;
    srand(1);
    junk();
    unsigned watch = getenv("M6809_WATCH") ? strtoul(getenv("M6809_WATCH"), 0, 16) : 0, watched = 0;
    const char *ended = "budget";
    int looked = 0;                     /* between $F9 and $F8: a look for a key finds one */
    const char *by_address = getenv("MODEL_PROFILE");     /* the steps by the ROM's own addresses, as tools/model.c counts them */
    unsigned unpatch = getenv("M6809_UNPATCH") ? C("FPATCH1") : 0;
    while (steps - waited < max) {
        if (s == FETCH) {
            at = pc;
            if (pc == halt) { ended = "halt"; break; }
            if ((pc == keyin || pc == sstat) && !rx_ready && key_at < nkeys && keys[key_at] >= 0xF8 && keys[key_at] <= 0xF9) {
                looked = keys[key_at++] == 0xF9;
                continue;
            }
            if (pc == sstat && looked && !rx_ready && key_at < nkeys && keys[key_at] < 0xF8) {
                rx_ready = 1; rx_byte = keys[key_at++];
            }
            if (pc == keyin && !rx_ready) {
                if (key_at >= nkeys) { ended = "needkey"; break; }
                unsigned k = keys[key_at++];
                if (k == 0xFF) { junk(); flow = 0; card_pins(0); card_power(); pending = 1; continue; }
                if (k == 0xFE) { pc = speed_mode = rx_ready = lcr = 0; flow = 0; card_pins(0); pending = 1; continue; }
                if (k == 0xFB) { card_swap(); continue; }
                if (k == 0xFC) { card.in = 0; continue; }                     /* the card is taken out */
                if (k == 0xFA) { card.in = 1; card_power(); continue; }       /*   and put back in */
                if (k == 0xFD) {        /* time passes: the machine goes round its waiting loop, and none of it is counted */
                    unsigned long long n = (unsigned long long)keys[key_at++] * 737280, to = steps + n;
                    while (steps < to) { if (s == FETCH) at = pc; step(); }
                    waited += n;
                    continue;
                }
                rx_ready = 1; rx_byte = k;
            }
        }
        if (unpatch && s == FETCH && pc == unpatch) {     /* FLEX as its own code reads files: the calls 10 and 11 taken out */
            ram[0xD1D4] = 0x8D; ram[0xD1D5] = 0x0D; ram[0xD47B] = 0x7D; ram[0xD47C] = 0xCC;
        }
        if (s == DISP_LOW && jump_taken()) boundary(ram[mar]);
        if (by_address) { prof_steps[s == FETCH ? pc : at]++; if (s == FETCH) prof_times[pc]++; }
        if (watch && s == FETCH && pc == watch && watched++ < 4000)
            fprintf(stderr, "watch: A=%02X TRK=%02X SEC=%02X HP=%02X LP=%02X\n", a, cell(C("TRK")), cell(C("SEC")), cell(C("HP")), cell(C("LP")));
        step();
    }
    fwrite(out, 1, out_len, stdout);
    if (!pending) compare_all("at the end");
    if (getenv("M6809_DUMP")) { FILE *d = fopen(getenv("M6809_DUMP"), "wb"); fwrite(ram, 1, 65536, d); fclose(d); }
    fprintf(stderr, "%s: %llu steps, %llu instructions, %llu cycles of a 6809, %ld sectors read, %ld written%s\n",
            ended, steps - waited, instr, cycles6809, card.reads, card.writes,
            ref_bad ? "; the reference found a code that is no instruction" : "");
    if (faults) fprintf(stderr, "fault: %ld\n", faults);
    if (!strcmp(ended, "budget")) fprintf(stderr, "the ROM was at $%04X\n", at);
    if (card.wrong) fprintf(stderr, "card: %ld things wrong\n", card.wrong);
    if (argc > 4) {
        FILE *st = fopen(argv[4], "w");
        fprintf(st, "{\"ended\":\"%s\",\"steps\":%llu,\"instr\":%llu,\"cycles\":%llu,\"reads\":%ld,\"writes\":%ld}\n",
                ended, steps - waited, instr, cycles6809, card.reads, card.writes);
        fclose(st);
    }
    card_end();
    profile_end();
    if (by_address) prof_end(by_address);
    return strcmp(ended, "needkey") || faults || ref_bad || card.wrong ? 1 : 0;
}

/* ---------------------------------------------------------------- instructions made up at random */
/* Each test: registers and flags made up, with numbers that are hard on the flags; six bytes of code at an
   address made up, often near the end of a page so that PC's high half moves. The reference does it first.
   If it is no instruction, or a call to the ROM, or goes near the ROM's own RAM, or stores into its own six
   bytes, it is taken back and another is made up. Then the ROM's cells are set, the ROM starts at GO, and at
   the second instruction that it goes to, everything is compared.
   One in sixteen of the codes that are no instruction is given to the ROM too, which must stop at HALT. */
static unsigned rnd(void) {
    static unsigned long long x = 88172645463325252ULL;
    static int seeded;
    if (!seeded) { seeded = 1; x ^= (unsigned long long)rand() << 20 ^ rand(); }
    x ^= x << 13; x ^= x >> 7; x ^= x << 17;
    return x >> 16;
}
static uint8_t awkward(void) {
    static const uint8_t v[] = { 0, 0, 1, 2, 6, 9, 0x0A, 0x0F, 0x10, 0x66, 0x7F, 0x80, 0x80, 0x81, 0x99, 0x9A, 0xF0, 0xFE, 0xFF, 0xFF };
    return rnd() & 1 ? v[rnd() % sizeof v] : rnd();
}
static uint16_t awkward16(void) {
    switch (rnd() % 4) {
    case 0: return awkward() << 8 | awkward();
    case 1: return (rnd() % 0xF0) << 8 | awkward();
    default: return rnd() % 0xF000;                             /* most of them where the ROM's RAM is not */
    }
}

static int run_fuzz(int argc, char **argv) {
    load_rom(argv[2]);
    read_cfg(argv[3]);
    cells();
    keep_from = private_from; keep_to = PRIVATE_TO;
    srand(atoi(argv[4]));
    unsigned long long count = strtoull(argv[5], 0, 0), done = 0, longest = 0, bads = 0;
    static unsigned long long met[KINDS], pbmet[256];
    int wrongs = 0;
    for (unsigned i = 0; i < 65536; i++) ram[i] = rand();
    pc = mar = a = cy = speed_mode = rx_ready = lcr = 0;        /* power on, so that the ROM sets its UART */
    s = FETCH;
    while (!(s == DISP_LOW && jump_taken())) if (no_flex(), step(), steps > 2000000) { fprintf(stderr, "WRONG: the ROM does not start\n"); return 1; }
    memcpy(rmem, ram, 65536);
    for (; done < count; done++) {
        state start;
        uint8_t code[6], old[6];
        unsigned at;
        int bad;
        for (;;) {
            R.a = awkward(); R.b = awkward(); R.dp = rnd() & 1 ? awkward() : rnd();
            R.cc = rnd();
            R.x = awkward16(); R.y = awkward16(); R.u = awkward16(); R.s = awkward16();
            at = (rnd() % 0xF8) << 8 | (rnd() & 1 ? 0xFA + rnd() % 6 : rnd() & 255);
            for (int i = 0; i < 6; i++) code[i] = awkward();
            code[0] = rnd();
            if (rnd() % 3 == 0) code[1] = rnd();
            if (rnd() % 4 == 0) { code[0] = 0x10 + (rnd() & 1); code[1] = rnd(); }
            start = R;
            start.pc = R.pc = at;
            for (int i = 0; i < 6; i++) { old[i] = rmem[at + i]; rmem[at + i] = code[i]; }
            strayed = 0;
            int n = code[0] == 0x01 ? 0 : ref_step();
            bad = n == BAD;
            int ok = !bad && code[0] != 0x01 && !strayed && !kept_out(R.pc);
            for (int i = 0; i < nwrote && ok; i++) ok = (uint16_t)(wrote[i].at - at) >= 6;
            if (ok || (bad && rnd() % 16 == 0)) break;
            while (nwrote) { nwrote--; rmem[wrote[nwrote].at] = wrote[nwrote].was; }
            for (int i = 0; i < 6; i++) rmem[at + i] = old[i];
        }
        for (int i = 0; i < 6; i++) ram[at + i] = code[i];
        put_state(&start, 1);
        if (!bad) { met[kind_at(ram, at)]++; int p = postbyte_at(ram, at); if (p >= 0) pbmet[p]++; }
        unsigned long long t0 = steps;
        pc = go; s = FETCH;
        a = rnd() & 255; cy = rnd() & 1;
        int halted = 0;
        for (int n = 0; ; step()) {
            if (s == FETCH && pc == halt) { halted = 1; break; }
            if (s == DISP_LOW && jump_taken() && ++n == 2) break;
            if (steps - t0 > 2000000) {
                fprintf(stderr, "WRONG: %02X %02X %02X %02X %02X %02X at %04X never ends\n", code[0], code[1], code[2], code[3], code[4], code[5], at);
                return 1;
            }
        }
        if (bad) {                                              /* it must have stopped, and said so */
            bads++;
            for (int i = 0; i < 6; i++) rmem[at + i] = ram[at + i] = old[i];
            R = start;
            if (!halted) {
                fprintf(stderr, "WRONG in test %llu: %02X %02X %02X at %04X is no instruction, and the ROM went on\n", done, code[0], code[1], code[2], at);
                if (++wrongs == 10) return 1;
            }
            out_len = 0;
            continue;
        }
        if (steps - t0 > longest) longest = steps - t0;
        state m;
        model_state(&m);
        unsigned bad_at = 0x10000;
        for (int i = 0; i < nwrote; i++) if (ram[wrote[i].at] != rmem[wrote[i].at]) bad_at = wrote[i].at;
        if ((done & 0xFF) == 0) for (unsigned x = 0; x < 65536; x++) if (!kept_out(x) && ram[x] != rmem[x]) { bad_at = x; break; }
        if (halted || wrong_state(&m) || bad_at < 0x10000 || mar != R.pc) {
            fprintf(stderr, "WRONG in test %llu, code %02X %02X %02X %02X %02X %02X at %04X:%s\n", done,
                    code[0], code[1], code[2], code[3], code[4], code[5], at, halted ? " the ROM stopped" : "");
            if (bad_at < 0x10000) fprintf(stderr, "  memory at %04X is %02X and should be %02X\n", bad_at, ram[bad_at], rmem[bad_at]);
            if (mar != R.pc) fprintf(stderr, "  the ROM went to the code at %04X\n", mar);
            say_state("before", &start); say_state("the ROM", &m); say_state("reference", &R); say_cells();
            if (++wrongs == 10) return 1;       /* go on from what the ROM has: there may be more */
            R = m;
            memcpy(rmem, ram, 65536);
        }
        nwrote = 0;
    }
    int codes = 0, pbs = 0;
    for (int i = 0; i < KINDS; i++) codes += met[i] != 0;
    for (int i = 0; i < 256; i++) pbs += pbmet[i] != 0;
    printf("%llu instructions, %d codes met, %d postbytes met, %llu that are none, the longest took %llu steps\n",
           done - bads, codes, pbs, bads, longest);
    return wrongs != 0;
}

int main(int argc, char **argv) {
    if (argc >= 5 && !strcmp(argv[1], "cmd")) return run_cmd(argc, argv);
    if (argc >= 6 && !strcmp(argv[1], "fuzz")) return run_fuzz(argc, argv);
    if (argc >= 4 && !strcmp(argv[1], "flex")) return run_flex(argc, argv);
    fprintf(stderr, "m6809_bench cmd ROM.bin CFG FILE.CMD [STATS.json] < keys\nm6809_bench fuzz ROM.bin CFG SEED COUNT\n"
                    "m6809_bench flex ROM.bin CFG [STATS.json] < keys\n");
    return 2;
}
