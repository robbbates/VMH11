/* The RISC-V's ROM, riscv.bin, in the machine's model (tools/model.c), held to a second RISC-V in plain C (tools/riscv_ref.h) at every instruction.
   tools/test_riscv.py builds it and runs it.

       riscv_bench run ROM.bin CFG IMAGE ENTRY CODE0 CODE1
           IMAGE is the program's memory from address 0. Its code is from CODE0 to CODE1. The ROM's loader rewrites it, which has to come out as tools/riscv_load.h does it. It runs until an
           ECALL. On stdout: what is in a0, the instructions, the steps, and then a line for each routine and for each kind of instruction
       riscv_bench fuzz ROM.bin CFG SEED COUNT
           COUNT instructions made up at random, each with registers and memory made up at random
       riscv_bench load ROM.bin CFG SEED COUNT
           the ROM's loader and tools/riscv_load.h on COUNT times 15,000 instructions made up at random

   Where does an instruction begin? The ROM goes to each with DISP (in NXD or LMPD), and uses DISP for nothing else. So the last step of a DISP that jumps is the
   beginning of one. CFG is a text file of name=value lines with the ROM's labels. */
#define main model_main
#include "model.c"
#undef main
#include "riscv_ref.h"
#include "riscv_load.h"

static struct { char name[16]; unsigned v; } cfg[8000];
static int ncfg;
static int find(const char *name) { for (int i = 0; i < ncfg; i++) if (!strcmp(cfg[i].name, name)) return cfg[i].v; return -1; }
static unsigned C(const char *name) { int v = find(name); if (v < 0) { fprintf(stderr, "the ROM has no %s\n", name); exit(2); } return v; }
static int routine(const char *name) {
    unsigned at = C(name);
    if ((at & 31) != at >> 8) { fprintf(stderr, "%s is at no place\n", name); exit(2); }
    return at & 255;
}
static void read_cfg(const char *path) {
    FILE *f = fopen(path, "r");
    char line[200];
    while (f && fgets(line, sizeof line, f)) {
        char *eq = strchr(line, '=');
        if (!eq || eq - line > 15) continue;
        *eq = 0; strcpy(cfg[ncfg].name, line); cfg[ncfg++].v = strtol(eq + 1, 0, 0);
    }
}

static unsigned p_[4], c_pcl, at_stop, at_ill, at_jmp, at_ret;
static uint32_t rom_x(int r) { uint32_t v = 0; for (int k = 0; k < 4; k++) v |= (uint32_t)ram[p_[k] + 0x20 + r] << 8 * k; return v; }
static void put_x(int r, uint32_t v) { for (int k = 0; k < 4; k++) ram[p_[k] + 0x20 + r] = v >> 8 * k; }
static unsigned rom_pc(void) { return ram[0xFE00 | c_pcl] | ram[0xFE01 | c_pcl] << 8; }

static void setup(char **argv) {
    load_rom(argv[2]); read_cfg(argv[3]);
    p_[0] = 0xFE00; p_[1] = C("P1"); p_[2] = C("P2"); p_[3] = C("P3");
    c_pcl = C("PCL"); at_stop = C("ECALL"); at_ill = C("BADOP1"); at_jmp = C("BADJMP"); at_ret = C("BADRET"); vlimit = C("STACK0");
}
static void begin(unsigned at) {                        /* as the loader leaves it: PC, where the code ends, and RUN */
    ram[0xFE00 | c_pcl] = at; ram[0xFE01 | c_pcl] = at >> 8;
    ram[0xFE00 | C("CODEP")] = (vcode1 + 255) >> 8;
    pc = C("RUN"); s = FETCH;
}

/* Runs until the next instruction begins, or the ROM has stopped. What it gives is the same as v_step's */
static int rom_step(void) {
    unsigned long long from = steps;
    for (;;) {
        int was = s;
        step();
        if (s != FETCH) continue;
        if (was == 51 && (f != 5 || !cy)) return X_NONE;    /* 51 is the step disp, and 5 is LMPD JNC: with a carry it does not jump */
        if (pc == at_stop) return X_ENV;
        if (pc == at_ill) return X_ILLEGAL;
        if (pc == at_jmp || pc == at_ret) return X_JUMP;
        if (steps - from > 200000) { fprintf(stderr, "WRONG: the ROM is lost, at $%04X\n", pc); exit(1); }
    }
}

static const char *kind(uint32_t w) {
    static const char *b[] = { "beq", "bne", "?", "?", "blt", "bge", "bltu", "bgeu" }, *l[] = { "lb", "lh", "lw", "?", "lbu", "lhu", "?", "?" }, *st[] = { "sb", "sh", "sw", "?", "?", "?", "?", "?" },
        *i[] = { "addi", "slli", "slti", "sltiu", "xori", "srli", "ori", "andi" }, *r[] = { "add", "sll", "slt", "sltu", "xor", "srl", "or", "and" },
        *m[] = { "mul", "mulh", "mulhsu", "mulhu", "div", "divu", "rem", "remu" };
    int f = w >> 12 & 7, sub = w >> 30 & 1;
    switch (w & 127) {
    case 0x37: return "lui"; case 0x17: return "auipc"; case 0x6F: return "jal"; case 0x67: return "jalr"; case 0x63: return b[f]; case 0x03: return l[f]; case 0x23: return st[f];
    case 0x13: return f == 5 && sub ? "srai" : i[f];
    case 0x33: return w >> 25 == 1 ? m[f] : sub ? f ? "sra" : "sub" : r[f];
    case 0x0F: return "fence"; case 0x73: return "ecall";
    }
    return "?";
}
struct tally { const char *name; unsigned long long n, steps, least, most; };
static struct tally by_form[300], by_kind[100];
static void count(struct tally *t, const char *name, unsigned long long took) {
    while (t->name && strcmp(t->name, name)) t++;
    if (!t->name) { t->name = name; t->least = ~0ull; }
    t->n++; t->steps += took;
    if (took < t->least) t->least = took;
    if (took > t->most) t->most = took;
}
static void tell(const char *what, struct tally *t) { for (; t->name; t++) printf("%s %s %llu %llu %llu %llu\n", what, t->name, t->n, t->steps, t->least, t->most); }

static void say(const char *what, uint32_t w, unsigned at, uint32_t *before) {
    fprintf(stderr, "WRONG: %s\n  at %04X: %08X %s (%s), routine %s\n", what, at, w, kind(w), "rd rs1 rs2", load_name);
    unsigned r[3] = { w >> 7 & 31, w >> 15 & 31, w >> 20 & 31 };
    for (int i = 0; i < 3; i++) fprintf(stderr, "  x%-2u was %08X, should be %08X, is %08X\n", r[i], before[r[i]], V.x[r[i]], rom_x(r[i]));
    fprintf(stderr, "  PC should be %08X, is %04X\n", V.pc, rom_pc());
}
static int same_x(void) { for (int r = 0; r < 32; r++) if (rom_x(r) != V.x[r]) return 0; return 1; }

/* The ROM rewrites vmem's code in ram, and load_one does too: are they the same? */
static unsigned long long rom_load(const char **names) {
    unsigned r = C("R_REWRITE");
    ram[0xFE00 | C("CEL")] = vcode1; ram[0xFE00 | C("CEH")] = vcode1 >> 8;
    ram[0xFE00 | r] = at_ill >> 8; ram[0xFE01 | r] = at_ill;                    /* the way back: to a place where nothing else goes */
    unsigned long long from = steps;
    for (pc = C("REWRITE"), s = FETCH; s != FETCH || pc != at_ill; ) { step(); if (steps - from > 100000000) { fprintf(stderr, "WRONG: the loader is lost, at $%04X\n", pc); exit(1); } }
    for (unsigned at = vcode0; at < vcode1; at += 4) {
        uint8_t want[4];
        uint32_t w = v_word(at);
        load_one(w, at, want);
        if (names) names[at / 4] = load_name;
        if (!names && !strcmp(load_name, "ILL") && ((w & 127) == 0x33)) continue;   /* (an extension that no compiler is asked for here) */
        if (!names && (w & 127) == 0x13 && (w >> 12 & 3) == 1 && w >> 25 & 0x5F) continue;      /* (the same: a shift with bits set that are 0 in every shift) */
        for (int k = 0; k < 4; k++) if (load_used[k] && want[k] != ram[at + k]) {
            fprintf(stderr, "WRONG: the loader at %04X: %08X, routine %s, should be %02X %02X %02X %02X and is %02X %02X %02X %02X\n", at, w, load_name,
                    want[0], want[1], want[2], want[3], ram[at], ram[at + 1], ram[at + 2], ram[at + 3]);
            exit(1);
        }
    }
    return steps - from;
}

static const char *names[16384];                        /* the routine picked for each word of the code */
static int run_program(char **argv) {
    setup(argv);
    FILE *f = fopen(argv[4], "rb");
    for (int i = 0; i < 65536; i++) ram[i] = rand();
    unsigned long n = fread(vmem, 1, 65536, f), entry = strtol(argv[5], 0, 0);
    if (n > vlimit) { fprintf(stderr, "the program is too long\n"); return 1; }
    vcode0 = strtol(argv[6], 0, 0); vcode1 = strtol(argv[7], 0, 0);
    memcpy(ram, vmem, n);
    memcpy(vmem + n, ram + n, 65536 - n);
    unsigned long long took = rom_load(names);
    V.pc = entry;
    for (int r = 0; r < 32; r++) put_x(r, V.x[r] = r == 2 ? vlimit : 0);
    begin(entry);
    steps = 0;
    rom_step();
    unsigned long long all = 0, t0 = steps, t1;
    for (;;) {
        uint32_t w = v_word(V.pc), before[32];
        unsigned at = V.pc;
        memcpy(before, V.x, sizeof before);
        load_name = names[at / 4];
        int want = v_step(), got = rom_step();
        t1 = steps;
        if (want != got) { char t[80]; sprintf(t, "it ended with %d and not with %d", got, want); say(t, w, at, before); return 1; }
        if (want == X_ENV) break;
        if (want) { say("the program itself goes wrong", w, at, before); return 1; }
        all++;
        count(by_form, load_name, t1 - t0); count(by_kind, kind(w), t1 - t0);
        t0 = t1;
        if (!same_x() || rom_pc() != V.pc) { say("registers", w, at, before); return 1; }
        if (vstored && memcmp(vmem + vstore, ram + vstore, vstored)) { say("the store", w, at, before); return 1; }
        if (all % 100000 == 0 && (memcmp(vmem, ram, vcode0) || memcmp(vmem + vcode1, ram + vcode1, vlimit - vcode1))) { say("memory", w, at, before); return 1; }
    }
    if (memcmp(vmem, ram, vcode0) || memcmp(vmem + vcode1, ram + vcode1, vlimit - vcode1)) { fprintf(stderr, "WRONG: memory at the end\n"); return 1; }
    printf("a0 %u\ninstructions %llu\nsteps %llu\nloading %llu\n", V.x[10], all, t0, took);
    tell("form", by_form); tell("kind", by_kind);
    return 0;
}

/* ---------------------------------------------------------------- made up at random */
static unsigned long long seed;
static uint32_t rnd(void) { seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17; return seed >> 16; }
static uint32_t awkward(void) {                         /* numbers that are hard: at the edges of bytes and signs, small ones, and any */
    static const uint32_t v[] = { 0, 1, 2, 3, 0x7F, 0x80, 0xFF, 0x100, 0x7FFF, 0x8000, 0xFFFF, 0x10000, 0xFFFFFF, 0x1000000, 0x7FFFFFFF, 0x80000000, 0x80000001, 0xFFFFFFFF, 0xFFFFFFFE, 0xFFFFFF00, 0xFFFF0000 };
    switch (rnd() & 7) {
    case 0: case 1: return v[rnd() % 21];
    case 2: return rnd() & 0xFF;
    case 3: return -(rnd() & 0xFF);
    case 4: return rnd() & 0xFFFF;
    case 5: return 1u << rnd() % 32;
    default: return rnd();
    }
}
static uint32_t made_up(void) {
    static const uint8_t ops[] = { 0x13, 0x13, 0x13, 0x33, 0x33, 0x33, 0x33, 0x03, 0x03, 0x23, 0x23, 0x63, 0x63, 0x6F, 0x67, 0x37, 0x17, 0x0F };
    uint32_t w = rnd() & ~127u | ops[rnd() % 18];
    unsigned op = w & 127, f = w >> 12 & 7;
    if (rnd() % 200 == 0) return rnd();                                         /* anything at all */
    if (op == 0x33) w = w & 0x01FFFFFF | (rnd() % 3 == 0 ? 1u : rnd() % 3 == 0 && (f == 0 || f == 5) ? 0x20u : 0) << 25;
    if (op == 0x13 && (f == 1 || f == 5)) w = w & 0x01FFFFFF | (f == 5 && rnd() & 1 ? 0x20u : 0) << 25;
    else if (op == 0x13 || op == 0x03 || op == 0x67) { int k = rnd() & 3; if (k) w = w & 0xFFFFF | (k == 1 ? rnd() & 255 : k == 2 ? -(rnd() & 255) : rnd() % 3 - 1) << 20; }
    if (op == 0x23 && rnd() & 1) w &= 0x0FFFFFFF;
    if (op == 0x67) w &= ~0x7000u;
    if (rnd() % 4 == 0) w = w & ~(31u << 7) | (w >> 15 & 31) << 7;              /* rd = rs1, */
    if (rnd() % 8 == 0) w = w & ~(31u << 7) | (w >> 20 & 31) << 7;              /*   rd = rs2, */
    if (rnd() % 12 == 0) w = w & ~(31u << 20) | (w >> 15 & 31) << 20;           /*   rs2 = rs1, */
    if (op == 0x63 && rnd() & 1) w &= ~(31u << 20);                             /*   and with x0 */
    return w;
}
static int fuzz(char **argv) {
    setup(argv);
    seed = 88172645463325252ULL ^ strtoull(argv[4], 0, 0) * 0x9E3779B97F4A7C15ULL;
    unsigned long long todo = strtoull(argv[5], 0, 0), ends[5] = { 0 };
    for (int i = 0; i < 65536; i++) ram[i] = vmem[i] = rnd();
    vcode0 = 0; vcode1 = 0xA000;                                                /* big, so that every branch and most JALs go somewhere */
    for (unsigned long long k = 0; k < todo; k++) {
        unsigned at = vcode0 + rnd() % (vcode1 - vcode0) & ~3u;
        uint32_t w = made_up(), before[32];
        unsigned op = w & 127, r1 = w >> 15 & 31;
        if (rnd() & 1) at = at & 0xFF00 | (rnd() & 1 ? 0xFC : 0);               /* the first and last of a page */
        if (op == 0x6F && rnd() & 7) { int d = (int)(rnd() % 0x8000) - 0x4000 & ~3; w = w & 0xFFF | (d >> 20 & 1u) << 31 | (d & 0x7FE) << 20 | (d & 0x800) << 9 | (d & 0xFF000); }
        if (op == 0x63 && rnd() & 15) w &= ~0x100u;                             /* (mostly to multiples of 4) */
        V.x[0] = 0;
        for (int r = 1; r < 32; r++) V.x[r] = awkward();
        int32_t i = op == 0x23 ? ((int32_t)w >> 25 << 5) | (w >> 7 & 31) : (int32_t)w >> 20;
        if (r1 && (op == 0x03 || op == 0x23) && rnd() & 15) V.x[r1] = (vcode1 + rnd() % (vlimit - vcode1)) - (rnd() & 7 ? i : 0);
        if (r1 && op == 0x67 && rnd() & 7) V.x[r1] = (vcode0 + rnd() % (vcode1 - vcode0) & ~(rnd() & 7 ? 3 : 0)) - i;
        for (int r = 0; r < 32; r++) put_x(r, V.x[r]);
        memcpy(before, V.x, sizeof before);
        /* the instruction goes into both memories for this one time. A store into the code is not tried: the ROM does not notice it, and has other bytes there */
        uint8_t old[4]; memcpy(old, vmem + at, 4);
        for (int j = 0; j < 4; j++) vmem[at + j] = w >> 8 * j;
        load_one(w, at, ram + at);
        V.pc = at;
        vstored = 0;
        struct { uint32_t x[32], pc; } keep; memcpy(&keep, &V, sizeof keep);
        uint32_t sa = V.x[r1] + i;
        if (op == 0x23 && sa < vlimit && sa + 3 >= vcode0 && sa < vcode1) { memcpy(vmem + at, old, 4); memcpy(ram + at, old, 4); k--; continue; }
#define LEAVE { memcpy(vmem + at, old, 4); memcpy(ram + at, old, 4); continue; }
        /* A load of the instruction's own bytes brings what the loader wrote there. That is known, and constants lie apart from code for it */
        if (op == 0x03 && sa + 3 >= at && sa < at + 4) LEAVE
        /* Nobody looks whether an address is the program's own: rvcc.py --run does, on the PC */
        if ((op == 0x03 || op == 0x23) && (sa >= vlimit || sa + 3 >= vlimit)) LEAVE
        /* JALR without a number refuses an odd address, where the specification says that bit 0 does not count: no compiler makes one */
        if (op == 0x67 && i == 0 && V.x[r1] & 1) LEAVE
        int want = v_step(), got;
        if (want == X_JUMP && (op == 0x6F || op == 0x63)) { memcpy(&V, &keep, sizeof keep); LEAVE }     /* a linker sets those, and the loader does not look */
        if (want == X_ILLEGAL && strcmp(load_name, "ILL")) LEAVE                /* the same for codes of extensions */
        begin(at);
        rom_step();
        unsigned long long t0 = steps;
        got = rom_step();
        ends[want]++;
        if (want != got) { char t[80]; sprintf(t, "it ended with %d and not with %d", got, want); say(t, w, at, before); return 1; }
        if (!want && rom_pc() != V.pc || !same_x() || vstored && memcmp(vmem + vstore, ram + vstore, vstored)) { say("registers, PC or the store", w, at, before); return 1; }
        if (got == 0) count(by_form, load_name, steps - t0);
        memcpy(vmem + at, old, 4); memcpy(ram + at, old, 4);
        if (vstored || k % 1000 == 0) {                                         /* is everything else as it was? */
            if (memcmp(vmem, ram, vlimit)) { say("memory", w, at, before); return 1; }
        }
    }
    printf("ends %llu %llu %llu %llu %llu\n", ends[0], ends[1], ends[2], ends[3], ends[4]);
    tell("form", by_form);
    return 0;
}

static int load_random(char **argv) {
    setup(argv);
    seed = 88172645463325252ULL ^ strtoull(argv[4], 0, 0) * 0x9E3779B97F4A7C15ULL;
    unsigned long long took = 0; int n = atoi(argv[5]);
    vcode0 = 0x100; vcode1 = 0x100 + 4 * 15000;
    for (int k = 0; k < n; k++) {
        for (unsigned at = vcode0; at < vcode1; at += 4) { uint32_t w = made_up(); if ((w & 127) == 0x63) w &= ~0x100u;    /* (to a multiple of 4) */
            for (int j = 0; j < 4; j++) vmem[at + j] = ram[at + j] = w >> 8 * j; }
        took += rom_load(0);
    }
    printf("steps %llu\n", took / n / 15000);
    return 0;
}

int main(int argc, char **argv) {
    if (argc == 8 && !strcmp(argv[1], "run")) return run_program(argv);
    if (argc == 6 && !strcmp(argv[1], "fuzz")) return fuzz(argv);
    if (argc == 6 && !strcmp(argv[1], "load")) return load_random(argv);
    fprintf(stderr, "see the top of riscv_bench.c\n");
    return 2;
}
