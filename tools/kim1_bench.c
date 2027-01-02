/* The test bench for the KIM-1 in ROM bank 11 (6502.asm): fingers and eyes. tools/kim1.py drives it.

   It holds the machine, which is tools/model.c with its steps, its UART, its strict SD card and its strict
   TM1638, and does what the lines on standard input say. Each line gets one line of answer.

       cc -O2 -o kim1_bench tools/kim1_bench.c
       kim1_bench ROM.bin < lines

       panel N       N = 1: there is a panel, 0: there is none. Before power
       power         RAM full of junk, and go. The answer to this and to all that let time pass is "ok"
       reset         the round button
       run N         N microseconds pass
       down N        the panel's key N goes down, and
       up            all of them go up
       type HEX      these characters come from the terminal, at the line's full speed
       digits        what the eight digits show, as 16 hex digits: the segments. And how many bytes went to the lights so far
       said          what was sent to the terminal since the last "said", in hex
       peek AT N     N bytes of RAM, in hex. (AT is in hex)
       poke AT HEX   put these there
       steps         how many steps so far, and how many 6502 instructions, and how many characters were lost
       meet AT N     run until the 6502 is about to do the instruction at AT, or N microseconds are over: "yes" or "no"
       watch N       run for N microseconds, and say for each of the six digits for what share of them it was lit, in thousandths

   A step is 1/7,372,800 of a second. */
#define main model_main
#include "model.c"
#undef main

static uint8_t sent[1 << 20];
static unsigned long long instr;
static size_t said;
static unsigned long long since[8], litfor[8];

static unsigned chosen = 0xFFFF;        /* where the ROM has asked which computer, and starts it. The tests see nothing of the menu, nor of the clean screen behind it */
static void one(void) {
    if (s == FETCH && pc == chosen) { out_len = said; fresh = 1; }
    if (watch) watch_step();
    if (s == FETCH) at = pc;
    if (s == DISP && jump_taken()) instr++;           /* the last step of a DISP that jumps: an instruction of the 6502 begins */
    step();
}
static unsigned long long until_us(double us) { return steps + (unsigned long long)(us * 7.3728 + 0.5); }
static void go(double us) { for (unsigned long long end = until_us(us); steps < end;) one(); }
static void restart(void) {
    pc = 0; s = FETCH; speed_mode = lcr = 0; ncame = 0; stop = 0; flow = 0; to_send = 0; room = 1;
    card_pins(0);
    if (tm.there) { tm.stb = tm.clk = tm.dio = 1; tm.nbits = tm.byte = tm.pulls = tm.reading = 0; tm.place = -1; }
}

int main(int argc, char **argv) {
    static char text[1 << 21], word_[16];
    if (argc < 2) { fprintf(stderr, "kim1_bench ROM.bin\n"); return 2; }
    load_rom(argv[1]);
    card_start();
    slow_uart = 1;
    char_steps = 640;
    minds = 4;
    line = sent;
    srand(getenv("BENCH_SEED") ? atoi(getenv("BENCH_SEED")) : 1);
    if (getenv("BENCH_CHOSEN")) chosen = atoi(getenv("BENCH_CHOSEN"));
    if (getenv("MODEL_WATCH")) watch_load(getenv("MODEL_WATCH"));
    while (fgets(text, sizeof text, stdin)) {
        char *rest = text;
        if (sscanf(text, "%15s", word_) != 1) continue;
        rest += strlen(word_);
        double number = atof(rest);
        if (!strcmp(word_, "panel")) { tm.there = number != 0; puts("ok"); }
        else if (!strcmp(word_, "power")) {
            for (unsigned i = 0; i < sizeof ram; i++) ram[i] = rand();
            mar = rand() & 0xFFFF; a = rand() & 255; cy = rand() & 1;
            if (tm.there) tm_wake();
            restart();
            puts("ok");
        } else if (!strcmp(word_, "reset")) { restart(); puts("ok"); }
        else if (!strcmp(word_, "run")) { go(number); puts("ok"); }
        else if (!strcmp(word_, "down")) { tm.keys |= 1u << (int)number; puts("ok"); }
        else if (!strcmp(word_, "up")) { tm.keys = 0; puts("ok"); }
        else if (!strcmp(word_, "type")) {
            unsigned v;
            if (line_at == line_len) { line_at = line_len = 0; next_in = steps + char_steps; }
            for (rest++; sscanf(rest, "%2x", &v) == 1 && line_len < sizeof sent; rest += 2) sent[line_len++] = v;
            puts("ok");
        } else if (!strcmp(word_, "digits")) {
            for (int i = 0; i < 8; i++) printf("%02X", tm.there && tm.on ? tm.lit[2 * i] : 0);
            printf(" %llu\n", tm.changes);
        } else if (!strcmp(word_, "said")) {
            for (; said < out_len; said++) printf("%02X", out[said]);
            puts("");
        } else if (!strcmp(word_, "peek")) {
            unsigned where, n;
            sscanf(rest, "%x %u", &where, &n);
            while (n--) printf("%02X", ram[where++ & 0xFFFF]);
            puts("");
        } else if (!strcmp(word_, "poke")) {
            unsigned where, v;
            int used;
            sscanf(rest, "%x %n", &where, &used);
            for (rest += used; sscanf(rest, "%2x", &v) == 1; rest += 2) ram[where++ & 0xFFFF] = v;
            puts("ok");
        } else if (!strcmp(word_, "steps")) printf("%llu %llu %ld\n", steps, instr, lost);
        else if (!strcmp(word_, "meet")) {
            unsigned where;
            sscanf(rest, "%x %lf", &where, &number);
            unsigned long long end = until_us(number);
            int met = 0;
            while (steps < end && !met) {
                met = s == DISP && jump_taken() && (ram[0xFE08] | ram[0xFE09] << 8) == where    /* PCL, PCH: 65c02.asm */;
                if (!met) one();
            }
            puts(met ? "yes" : "no");
            if (met) one();
        } else if (!strcmp(word_, "watch")) {
            unsigned long long end = until_us(number), from = steps;
            memset(litfor, 0, sizeof litfor);
            while (steps < end) { one(); for (int i = 0; i < 6; i++) litfor[i] += (tm.lit[2 * i] & 127) != 0; }
            for (int i = 0; i < 6; i++) printf("%llu ", litfor[i] * 1000 / (steps - from));
            puts("");
        } else puts("what?");
        fflush(stdout);
    }
    if (faults > 20) fprintf(stderr, "fault: and %ld more\n", faults - 20);
    card_end();
    return 0;
}
