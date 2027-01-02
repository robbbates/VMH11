/* A fast model of VMH11, one step at a time.

   tools/sim.py works the machine out from the fuse files, about 5,000 steps a second.
   This does the same steps from gal/steps.txt, the table that the fuses are made from too,
   about 200 million a second, so that whole programs and test suites can be run.
   tools/compare.py proves the two agree at every step.

   python3 tools/steps.py model         (writes build/steps.h: the table, as C)
   cc -O2 -o build/model tools/model.c

   model trace ROM RAM STEPS TYPED MAR A CARRY
       Run STEPS steps and print PC, MAR, A, carry and the step number after each one.
       RAM is a 64K image to start from, and MAR, A and CARRY are what those registers
       hold at power-on: reset does not set them, so the two must be told the same
       junk. The UART is as simple as tools/sim.py's.

   model run ROM KEY EXIT PROG LOADER START < job
       Run a B8Script program, as B8Script's own test hosts do. The five numbers are
       addresses from the listing: the ROM routine that looks at the keyboard, the
       place the interpreter goes to when the program is over, where in RAM the
       program text is put, the loader, and where a run starts. The program text is
       put in RAM, and when the ROM reaches its loader it is sent on to START, as if
       the loader had just taken the text in. (The text goes into RAM at that moment
       and not before: the editor clears the program at power-on.) With LOADER = 0 the
       loader is left to run, and the text has to be typed at it. The job on standard input, and the answer on standard
       output, are in the form of B8Script's harness_c.c. tools/harness_vmh11.py does it.
       The job's first number is two flags, for testing the editor. With 1, a byte $FF
       among the keys is not a key: it is the reset button. With 2, the program text is
       in RAM from the start, as what RAM happened to wake up holding.

   model paste ROM PROG STEPS [EXTRA] < text
       Press Ctrl-R, wait a little, and send the text at the full speed of the serial
       line, with no gaps: STEPS is how many steps one character takes (640 at 115,200
       baud). It ends with its own Ctrl-Z. Here the UART takes time, both ways. It has
       room for one character that has come in, or for 16 if the ROM turned its FIFOs on.
       When there is no room the character is lost. With EXTRA the terminal minds the
       UART's RTS line, and that is how many characters it still sends after it is told
       to stop (a USB adapter sends a few). Without it the terminal never stops. Prints RAM from PROG up, and the number lost on standard error.

   model run ROM KEY 65535 65535 0 0 lsr EMIT < job
       BASIC. It looks at the keyboard in many places, so here every read of the UART's
       status is a look, and a key that is due arrives at one. The read at EMIT is left
       out: that one only asks whether a character may be sent. KEY is where BASIC waits
       for a line, and the run is over when it waits there with nothing left to type.
       tools/harness_basic.py does it.

   model bursts ROM STEPS [EXTRA] < bursts
       The same UART, for keys. Each burst is two bytes of length, high byte first, and
       then its characters, which come with no gaps. After each one the model waits until
       the line has been quiet for a while: 2,000,000 steps, or MODEL_QUIET. Prints what was
       sent back, and the number lost on standard error.

   model serve ROM [SPEED] [EXTRA]
       The same UART, on standard input and output, for as long as standard input is open: so another
       program can talk to the machine, a real XMODEM program for one. SPEED is how many times as fast as the
       real machine it may go (1). tools/test_files.py does it.

   model talk ROM [EXTRA]
       The same UART, for a conversation: what is to be done comes on standard input, a line each, and for each one there is a line on
       standard output. So a program can look at what has come before it says what to do next.
           type HEX            the terminal sends these characters, with no gaps. It is done when the last has come in
           wait STEPS HEX      until these characters have been sent back, STEPS at the most
           quiet N STEPS       until nothing has come or gone for N steps, STEPS at the most
           reset               the reset button. What was still coming in is lost
       The answer is `yes` or `no` (the STEPS were over), the steps since power-on, how many characters were lost so far, and
       in hex all that the ROM has sent since the last answer, or - if that is nothing. tools/harness_talk.py does it.

   An SD card on J3, in any of these: set MODEL_CARD to an image file to put a card in (an
   empty name is a card with nothing on it), MODEL_CARD_OUT to have the card written back
   to a file at the end, and MODEL_CARD_OPTS to change how the card behaves (see card_start).
   The card is a strict one: what it finds wrong with how it is driven goes to standard
   error, a line each that starts "card:". docs/sd-card.md says what it checks and what it
   leaves out.

   The panel on J5, in any of these: set MODEL_PANEL to 1. It has the TM1638 of tools/test_panel.py, as strict as there: what it finds
   wrong stops the run. tools/kim1_bench.c presses its keys and looks at its lights.

   Where the steps go: with MODEL_PROFILE set to a file's name, model run counts the steps of
   every instruction by its address in the ROM, and how often it was begun, and adds them to
   what that file already holds: 16,384 counts of steps, 16,384 of times, and the number of runs, 8 bytes each.
   A run that its budget of steps stops is not counted: a faster ROM would get further in it.
   tools/profile.py runs programs this way and adds the counts up by routine.

   Two things are faults, whatever the program: a code that no instruction has, which stops the run,
   and a store to the UART by anything but STA and its cell's name (docs/instruction-set.md says why).
   And tools/asm.py works two things out by itself, which model run can watch. MODEL_WATCH names a file with
   what it chose (tools/harness_vmh11.py writes it). Then it is a fault to use MAR after an instruction that
   was made a register's because nobody would look, or to come to a RET whose way back another routine
   has written over. Each fault goes to standard error, on a line that starts "fault:".

   The instruction set is in docs/instruction-set.md. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <time.h>
#include <errno.h>
#include <fcntl.h>
#include <unistd.h>
#include "../build/steps.h"

static uint8_t rom[16384], ram[65536];
#define COUNT(pc) (((pc) + 1) & 0x3FFF)         /* PC is 14 bits */
static unsigned pc, mar, a, cy;
static unsigned s = FETCH, f;           /* the step that the machine is in, by its number in gal/steps.txt, and F0-F2 */
static unsigned page;                   /* the low six bits of the byte that went by in the last step: P0 to P5 keep them */
static unsigned long long steps;

/* The UART: only what the interpreter uses. */
static int speed_mode;                  /* bit 7 of the line control register */
static unsigned lcr;                    /* that register reads back what was stored, and 0 after a reset */
static int rx_ready, rx_byte;           /* a character waiting to be read */
static uint8_t *out;                    /* everything sent */
static size_t out_len, out_cap;
static int sim_uart;                    /* trace mode: the keyboard as tools/sim.py has it */
static uint8_t *typed;
static size_t typed_len, typed_at;

/* model paste and bursts: a UART that takes time, as the chip does */
static int slow_uart;
static unsigned long long char_steps;   /* how long one character takes on the line, either way */
static uint8_t *line;                   /* what the terminal sends, from step line_from on, with no gaps */
static size_t line_len, line_at;
static unsigned long long next_in;     /* when the next character will all have come */
static uint8_t came[16];                /* characters that have come in and are not read yet */
static int ncame, room = 1;             /* room is 16 once the ROM turns the FIFOs on */
static int flow;                        /* the ROM turned flow control on: RTS works by itself */
static int trigger = 1;                 /* with this many waiting, RTS says stop */
static int stop;                        /* what RTS says now. It says go again when all have been read */
static long minds = -1, extra;          /* how many the terminal sends after a stop (-1: it never stops) */
static long lost;
static int to_send;                     /* a character waits behind the one that is going out */
static unsigned long long written_at;   /* when the ROM stored it */
static unsigned long long sent_at;      /* when the one going out has gone */

static int deep;                        /* the FIFO for what goes out holds 16 here, as in the chip, and each takes its time. For */
static int nout;                        /*   a ROM that takes its time from the line (tools/zx81_bench.c). nout wait behind the one going out */
static unsigned long long gap;          /* steps in which the line had nothing to do */

/* Bit 4 of the modem control register: the UART hears itself. What it sends comes back, and the terminal sees none of it. Its outputs are all
   high then, whatever the register says: so the card is let go, and the terminal has to wait (if it minds RTS) */
static int loop;
static uint8_t round_[16];              /* what was sent in the loop and has not come back yet, */
static unsigned long long back_at[16];  /*   and when each one will have */
static int nround;
static uint8_t heard[16];               /* and for model run, where nothing takes time: what came back and is not read yet */
static int nheard;
static void fault(const char *what);

static void slow_uart_catch_up(void) {
    while (nround && steps >= back_at[0]) {
        if (ncame < room) came[ncame++] = round_[0];
        else { lost++; fault("more came back in the UART's loop than its FIFO holds"); }
        nround--;
        memmove(round_, round_ + 1, nround);
        memmove(back_at, back_at + 1, nround * sizeof *back_at);
    }
    if (deep) for (; nout && steps >= sent_at; nout--) sent_at += char_steps;
    while (line_at < line_len && steps >= next_in) {
        if (stop && minds >= 0 && extra-- <= 0) { extra = 0; next_in = steps + char_steps; break; }
        uint8_t c = line[line_at++];
        if (loop) lost++;               /* (the line in is not joined to anything) */
        else if (ncame < room) came[ncame++] = c;
        else { lost++; if (room == 1) came[0] = c; }    /* without FIFOs the new one replaces the old */
        if (flow && !stop && ncame >= trigger) { stop = 1; extra = minds; }
        next_in += char_steps;
    }
    if (to_send && steps >= sent_at) {  /* it follows on at once, or starts when it was stored */
        to_send = 0;
        sent_at = (sent_at > written_at ? sent_at : written_at) + char_steps;
    }
}

/* Every ROM begins with a clean screen (banks/shared/clean.asm): Escape and c, right after it has set up the UART. Here those two are left out, so that
   a test sees what the ROM has to say. tools/test_clean.js sees to it that they do come. fresh: 1 the UART was just set up, 2 and the Escape has come */
static int fresh;

static void emit(int c) {
    if (fresh == 1 && c == 27) { fresh = 2; return; }
    if (fresh == 2 && c == 'c') { fresh = 0; return; }
    int held = fresh == 2;                          /* it was another command: the Escape belongs to it */
    fresh = 0;
    if (held) emit(27);
    if (out_len == out_cap) out = realloc(out, out_cap = out_cap ? out_cap * 2 : 4096);
    out[out_len++] = (uint8_t)c;
}


/* ---- An SD card on J3, talked to in the simple way (SPI), as the specification's simple
   text has it. Four of the UART's pins, each upside down:
       MCR bit 0, /DTR   data to the card       MCR bit 3, /OUT2   select
       MCR bit 2, /OUT1  clock                  MSR bit 7, /DCD    data from the card
   The card takes a bit as the clock rises and changes its own as the clock falls. ---- */
#define KEPT (30 << 16)                 /* sectors the model keeps: 960 MB, up to the end of the last folder */
static struct {
    int there, in;                      /* a card is used at all; it is in the slot now */
    uint8_t *sec[KEPT];                 /* the sectors that hold something */
    unsigned long size;                 /* how many sectors the card has */
    int cs, clk, mosi;                  /* the pins, 1 = high */
    int kind;                           /* 0 SDHC, 1 SDSC of the second kind, 2 SDSC of the first, 3 MMC */
    int ncr, tok, busy, tries, wfail, floats;   /* how slow it is to answer, and what it gets wrong */
    long pull, back;                    /* taken out after this many clocks, and put back after this many more */
    long clocks;                        /* clocks so far */
    unsigned long long rose;            /* the step the clock last rose at */
    int state;                          /* 0 power, 1 idle, 2 ready */
    int woke;                           /* clocks with select and data high since power: 74 make it listen */
    int app, saw8, left;                /* after command 55; command 8 has come; tries of command 41 left */
    unsigned in_byte, in_bits;          /* the byte coming in */
    int out_cur, out_bit, risen, filler;        /* the byte going out, which bit, a rise since it showed, not from the queue */
    uint8_t q[40000]; int qn, qat;       /* bytes waiting to go out */
    int busy_left;                      /* bytes of 0 still to send after a write */
    uint8_t cmd[6]; int ncmd;           /* a command being taken */
    int writing, gap;                   /* 1 waiting for $FE, 2 taking the sector; idle bytes since the answer */
    unsigned long wsec; uint8_t wbuf[514]; int nw;
    long wrong;                         /* how many things were wrong */
    long reads, writes;
    unsigned long long fastest;         /* the fewest steps from one rise of the clock to the next */
} card;

static void card_wrong(const char *what) {
    if (card.wrong++ < 20) fprintf(stderr, "card: %s (step %llu)\n", what, steps);
}

static unsigned crc7(const uint8_t *p, int n) {
    unsigned c = 0;
    for (int i = 0; i < n; i++)
        for (int b = 7; b >= 0; b--) {
            c <<= 1;
            if (((p[i] >> b) ^ (c >> 7)) & 1) c ^= 9;
            c &= 127;
        }
    return c << 1 | 1;
}

static unsigned crc16(const uint8_t *p, int n) {
    unsigned c = 0;
    for (int i = 0; i < n; i++) {
        c ^= p[i] << 8;
        for (int b = 0; b < 8; b++) c = c & 0x8000 ? (c << 1 ^ 0x1021) & 0xFFFF : c << 1 & 0xFFFF;
    }
    return c;
}

static void card_q(int b) { if (card.qn < (int)sizeof card.q) card.q[card.qn++] = (uint8_t)b; }
static void card_answer(int r1) { for (int i = 0; i < card.ncr; i++) card_q(0xFF); card_q(r1); }

static void card_power(void) {          /* as a card is when it is put in */
    card.state = card.woke = card.app = card.saw8 = card.ncmd = card.writing = card.qn = card.qat = card.busy_left = 0;
    card.in_bits = 0; card.out_cur = 0xFF; card.out_bit = 0;
    card.left = card.tries;
}

static void card_command(void) {
    uint8_t *c = card.cmd;
    unsigned n = c[0] & 63;
    unsigned long arg = (unsigned long)c[1] << 24 | c[2] << 16 | c[3] << 8 | c[4];
    int idle = card.state < 2, app = card.app;
    card.app = 0;
    if (!(c[5] & 1)) card_wrong("a command's last bit was not 1");
    if (card.state == 0) {              /* it only knows command 0, and only after its 74 clocks */
        if (n != 0) { card_wrong("a command before command 0"); return; }
        if (card.woke < 74) { card_wrong("command 0 before 74 clocks with select and data high"); return; }
        if (crc7(c, 5) != c[5]) { card_wrong("command 0 with a wrong checksum"); return; }
        card.state = 1; card.saw8 = 0; card.left = card.tries;
        card_answer(1);
        return;
    }
    if (n == 0) {
        if (crc7(c, 5) != c[5]) { card_wrong("command 0 with a wrong checksum"); card_answer(9); return; }
        card.state = 1; card.saw8 = 0; card.left = card.tries;
        card_answer(1);
    } else if (n == 8 && card.kind < 2) {
        if (crc7(c, 5) != c[5]) { card_wrong("command 8 with a wrong checksum"); card_answer(8 | idle); return; }
        if (arg >> 12 || (arg >> 8 & 15) != 1) card_wrong("command 8 did not ask for 3.3 volts and nothing else");
        if (!idle) card_wrong("command 8 on a card that has started");
        card.saw8 = 1;
        card_answer(idle); card_q(0); card_q(0); card_q(arg >> 8 & 15); card_q(arg & 255);
    } else if (n == 55 && card.kind < 3) {
        card.app = 1;
        card_answer(idle);
    } else if (n == 41 && app) {
        if (arg & 0xBFFFFFFFUL) card_wrong("command 41 with bits set that should be 0");
        if (card.kind < 2 && !card.saw8) card_wrong("command 41 before command 8");
        if (card.state == 1 && !(card.kind == 0 && (!(arg >> 30 & 1) || !card.saw8)) && card.left-- <= 0) card.state = 2;
        card_answer(card.state < 2);
    } else if (n == 58) {
        card_answer(idle);
        card_q((card.state == 2 ? 0x80 : 0) | (card.state == 2 && card.kind == 0 ? 0x40 : 0)); card_q(0xFF); card_q(0x80); card_q(0);
    } else if ((n == 17 || n == 24) && card.state == 2) {
        unsigned long s = arg;
        if (card.kind) { if (arg & 511) { card_answer(0x20); return; } s = arg >> 9; }
        if (s >= card.size) { card_answer(0x40); return; }
        if (n == 17) {
            static const uint8_t none[512];
            const uint8_t *d = s < KEPT && card.sec[s] ? card.sec[s] : none;
            card_answer(0);
            for (int i = 0; i < card.tok; i++) card_q(0xFF);
            card_q(0xFE);
            for (int i = 0; i < 512; i++) card_q(d[i]);
            card_q(crc16(d, 512) >> 8); card_q(crc16(d, 512) & 255);
            card.reads++;
        } else {
            card_answer(0);
            card.writing = 1; card.gap = 0; card.wsec = s;
        }
    } else {
        if (n == 17 || n == 24) card_wrong("a sector was asked for before the card had started");
        card_answer(4 | idle);          /* a command it does not know */
    }
}

static void card_byte(unsigned b) {     /* a whole byte has come in */
    int was_filler = card.filler;       /* the byte that went out meanwhile was only the line at rest */
    if (card.writing == 2) {
        card.wbuf[card.nw++] = (uint8_t)b;
        if (card.nw == 514) {
            card.writing = 0;
            if (card.wfail) { card_q(0xED); return; }           /* "not written" */
            if (card.wsec < KEPT) {
                if (!card.sec[card.wsec]) card.sec[card.wsec] = malloc(512);
                memcpy(card.sec[card.wsec], card.wbuf, 512);
            } else card_wrong("a sector written beyond what the model keeps");
            card.writes++;
            card_q(0xE5);                                       /* "taken" */
            card.busy_left = card.busy;
        }
        return;
    }
    if (card.writing == 1) {
        if (!was_filler) return;        /* our own answer was still going out */
        if (b == 0xFF) { card.gap++; return; }
        if (b != 0xFE) { card_wrong("something other than $FE where a sector to write should start"); card.writing = 0; return; }
        if (card.gap < 1) card_wrong("no byte's gap between the answer and the $FE of a sector to write");
        card.writing = 2; card.nw = 0;
        return;
    }
    if (card.ncmd == 0) {
        if (b == 0xFF) return;
        if (!was_filler) { card_wrong("a command sent while the card was still answering, or busy"); return; }
        if ((b & 0xC0) != 0x40) { card_wrong("a byte that is no command and not $FF"); return; }
    }
    card.cmd[card.ncmd++] = (uint8_t)b;
    if (card.ncmd == 6) { card.ncmd = 0; card_command(); }
}

static void card_next_out(void) {
    card.out_bit = 0;
    if (card.qat < card.qn) { card.out_cur = card.q[card.qat++]; card.filler = 0; if (card.qat == card.qn) card.qat = card.qn = 0; }
    else if (card.busy_left > 0) { card.busy_left--; card.out_cur = 0; card.filler = 0; }
    else { card.out_cur = 0xFF; card.filler = 1; }
}

static void card_pins(unsigned mcr) {   /* the ROM stored this in the modem control register */
    int cs = !(mcr & 8), clk = !(mcr & 4), mosi = !(mcr & 1);
    if (!card.there) return;
    if (flow && (mcr & 0x32) != 0x22) card_wrong("a store to MCR lost the flow control bits");
    int rise = clk && !card.clk, fall = !clk && card.clk;
    if (rise) {
        card.clocks++;
        if (card.in && card.pull && card.clocks == card.pull) card.in = 0;
        else if (!card.in && card.back && card.clocks == card.pull + card.back) { card.in = 1; card_power(); }
    }
    if (card.in) {
        if (rise && (mosi != card.mosi || cs != card.cs)) card_wrong("data or select changed as the clock rose");
        if (!rise && !fall && clk && !cs && !card.cs && mosi != card.mosi) card_wrong("data changed while the clock was high");
        if (cs != card.cs) {
            if (!card.cs && card.in_bits) card_wrong("the card was let go in the middle of a byte");
            if (cs && (card.qat < card.qn || card.writing)) card_wrong("the card was let go before its answer had been fetched");
            if (cs) { card.qn = card.qat = 0; card.writing = 0; card.ncmd = 0; }
            card.in_bits = 0; card.risen = 0;
            if (!cs) card_next_out();
        }
        if (rise) {
            if (card.state < 2 && card.rose && steps - card.rose < 19) card_wrong("a clock faster than 400 kHz before the card had started");
            if (card.rose && (!card.fastest || steps - card.rose < card.fastest)) card.fastest = steps - card.rose;
            card.rose = steps;
            if (cs) { if (mosi) { if (card.woke < 1000) card.woke++; } }
            else {
                card.in_byte = card.in_byte << 1 | mosi;
                card.risen = 1;
                if (++card.in_bits == 8) { card.in_bits = 0; card_byte(card.in_byte & 255); }
            }
        }
        if (fall && !cs && card.risen) {        /* the next bit, or the next byte, goes on the line */
            card.risen = 0;
            if (++card.out_bit == 8) card_next_out();
        }
    }
    card.cs = cs; card.clk = clk; card.mosi = mosi;
}

static unsigned card_msr(void) {        /* bit 7: the card's line, upside down. With no card it is pulled high */
    int line = 1;
    if (card.there && !card.in && card.floats) line = 0;
    if (card.there && card.in && !card.cs) line = card.out_cur >> (7 - card.out_bit) & 1;
    return line ? 0 : 0x80;
}

/* MODEL_CARD_OPTS is a list like "tok=300,busy=2000":
     kind   0 SDHC (as always, unless said), 1 and 2 the two older kinds that count in bytes, 3 MMC
     ncr    bytes before each answer (1; a card may take 0 to 8)
     tok    bytes before a sector that is read starts (2)
     busy   bytes that the card is busy for after a write (20)
     tries  how many times command 41 says "not yet" (3)
     wfail  1: it says of every sector that it was not written
     pull   the card is taken out after this many clocks; back: and put back this many later
     floats 1: with no card the data line reads low, not high (a module with no pull-up)
     out    1: no card is in at the start (put one in with back) */
/* An image has some 800 MB, nearly all zeros. They are looked at 1 MB at a time, and written as a hole in the file */
static void card_load(const char *path) {       /* the image in place of whatever is on the card */
    static uint8_t part[1 << 20];
    static const uint8_t none[1 << 20];
    FILE *f = fopen(path, "rb");
    size_t got;
    if (!f) { fprintf(stderr, "cannot read %s\n", path); exit(2); }
    for (long s = 0; s < KEPT; s++) if (card.sec[s]) { free(card.sec[s]); card.sec[s] = 0; }
    for (long s = 0; s < KEPT; s += sizeof part / 512) {
#ifdef __linux__
        long more = lseek(fileno(f), s * 512, 3);                       /* 3, SEEK_DATA: where the next bytes are that are no hole */
        if (more < 0) break;
        s = more / (long)sizeof part * (sizeof part / 512);
        fseek(f, s * 512, SEEK_SET);
#endif
        if (!(got = fread(part, 1, sizeof part, f))) break;
        if (!memcmp(part, none, got)) continue;
        for (long i = 0; i < (long)got / 512 && s + i < KEPT; i++)
            if (memcmp(part + i * 512, none, 512)) { card.sec[s + i] = malloc(512); memcpy(card.sec[s + i], part + i * 512, 512); }
    }
    fclose(f);
}
static void card_save(const char *path) {       /* its sectors up to the last that holds something */
    static const uint8_t none[512];
    FILE *f = fopen(path, "wb");
    long last = -1;
    if (!f) { fprintf(stderr, "cannot write %s\n", path); exit(2); }
    for (long s = 0; s < KEPT; s++) if (card.sec[s]) {
        last = s;
        if (memcmp(card.sec[s], none, 512)) { fseek(f, s * 512, SEEK_SET); fwrite(card.sec[s], 1, 512, f); }
    }
    fseek(f, 0, SEEK_END);
    if (last >= 0 && ftell(f) < (last + 1) * 512) { fseek(f, (last + 1) * 512 - 1, SEEK_SET); fputc(0, f); }
    fclose(f);
}

static void card_start(void) {
    const char *path = getenv("MODEL_CARD"), *opts = getenv("MODEL_CARD_OPTS");
    if (!path) return;
    card.there = card.in = 1;
    card.cs = card.clk = card.mosi = 1;
    card.size = 8388608UL;              /* 4 GB */
    card.ncr = 1; card.tok = 2; card.busy = 20; card.tries = 3;
    for (const char *o = opts; o && *o; ) {
        char name[16]; long v; int n = 0;
        if (sscanf(o, "%15[a-z]=%ld%n", name, &v, &n) < 2) { fprintf(stderr, "MODEL_CARD_OPTS: cannot read %s\n", o); exit(2); }
        if (!strcmp(name, "kind")) card.kind = v; else if (!strcmp(name, "ncr")) card.ncr = v;
        else if (!strcmp(name, "tok")) card.tok = v; else if (!strcmp(name, "busy")) card.busy = v;
        else if (!strcmp(name, "tries")) card.tries = v; else if (!strcmp(name, "wfail")) card.wfail = v;
        else if (!strcmp(name, "pull")) card.pull = v; else if (!strcmp(name, "back")) card.back = v;
        else if (!strcmp(name, "floats")) card.floats = v; else if (!strcmp(name, "out")) card.in = !v;
        else { fprintf(stderr, "MODEL_CARD_OPTS: no such thing as %s\n", name); exit(2); }
        o += n; if (*o == ',') o++;
    }
    card_power();
    if (*path) card_load(path);
}

static void card_end(void) {            /* the card as an image: its sectors up to the last that holds something */
    const char *path = getenv("MODEL_CARD_OUT");
    if (!card.there) return;
    if (card.wrong > 20) fprintf(stderr, "card: and %ld more\n", card.wrong - 20);
    if (getenv("MODEL_CARD_COUNT")) fprintf(stderr, "card= %ld read, %ld written, %ld clocks, %llu steps a clock at the fastest\n", card.reads, card.writes, card.clocks, card.fastest);
    if (!path) return;
    card_save(path);
}

/* ---- The panel: docs/panel.md. A store to $FEF0 sets the three wires (bit 0 data, bit 1 clock, bit 2 select), and a read gives
   the data wire in bit 7. Behind them is a TM1638, which minds its times. One step is 135.6 ns */
static struct {
    int there;
    uint8_t lit[16];                        /* it wakes up with junk in it */
    int on;                                 /* the lights are */
    unsigned keys;                          /* bit n: key n is down */
    int stb, clk, dio;                      /* what our side does with the wires */
    int pulls;                              /* the chip pulls the data wire low */
    int fixed, reading, lights;             /* what the last order was */
    int nbits, byte, place, sent;           /* place: -1 if the next byte is an order. sent: how many bits of the keys */
    double fell, rose, let_go, asked, settled;
    unsigned long long changes;             /* bytes for the lights */
} tm = { .stb = 1, .clk = 1, .dio = 1, .place = -1, .fell = -1e9, .rose = -1e9, .let_go = -1e9, .asked = -1e9, .settled = -1e9 };

static void tm_need(const char *what, double ns, double least) {
    if (ns >= least) return;
    fflush(stdout);
    fprintf(stderr, "TM1638: %s is %.0f ns, and %.0f is the least (step %llu)\n", what, ns, least, steps);
    exit(3);
}
static void tm_wrong(const char *what) { fflush(stdout); fprintf(stderr, "TM1638: %s (step %llu)\n", what, steps); exit(3); }

static void tm_byte(int b, double now) {
    if (tm.place >= 0) {                    /* a byte for the lights */
        if (!tm.lights) tm_wrong("a byte for the lights, and the last order was to send the keys");
        tm.lit[tm.place] = b;
        tm.changes++;
        tm.place = tm.fixed ? -1 : (tm.place + 1) & 15;
    } else if (b >> 6 == 1) { tm.fixed = b >> 2 & 1; tm.reading = b >> 1 & 1; tm.lights = !tm.reading; tm.asked = now; tm.sent = 0; }
    else if (b >> 6 == 3) tm.place = b & 15;
    else if (b >> 6 == 2) tm.on = b >> 3 & 1;
    else tm_wrong("a byte that is no order");
}

static void tm_wires(unsigned v) {
    double now = steps * 1e9 / 7372800.0;
    int stb = v >> 2 & 1, clk = v >> 1 & 1, dio = v & 1;
    if (clk != tm.clk && !tm.stb && !stb) {
        if (clk) {
            tm_need("the clock low", now - tm.fell, 400);
            if (dio != tm.dio) tm_wrong("the data changed as the clock rose");
        } else tm_need("the clock high", now - tm.rose, 400);
    }
    if (stb != tm.stb) {
        if (stb) {
            tm_need("from the last clock to the select going high", now - tm.rose, 1000);
            if (tm.nbits) tm_wrong("the select went high in the middle of a byte");
            tm.pulls = 0;
        } else {
            tm_need("the select high", now - tm.let_go, 1000);
            if (clk != tm.clk || !clk) tm_wrong("the clock is not high and still as the select goes low");
            tm.nbits = tm.byte = tm.reading = 0;
            tm.place = -1;
        }
    } else if (!stb && clk && !tm.clk && !tm.reading) {
        tm.byte |= dio << tm.nbits;
        if (++tm.nbits == 8) { int b = tm.byte; tm.nbits = tm.byte = 0; tm_byte(b, now); }
    } else if (!stb && !clk && tm.clk && tm.reading) {
        tm_need("from the command to the first key", now - tm.asked, 2000);
        if (tm.sent >= 32) tm_wrong("more than four bytes of keys were asked for");
        int bit = tm.sent & 7, down = 0;
        if ((bit & 3) != 3) down = tm.keys >> (6 * (tm.sent >> 3) + bit - (bit > 2)) & 1;
        tm.sent++;
        tm.pulls = !down;
        tm.settled = now + 400;             /* 300 to let go of the wire, and 100 for the resistor to pull it up */
    }
    if (clk != tm.clk) { if (clk) tm.rose = now; else tm.fell = now; }
    if (stb && !tm.stb) tm.let_go = now;
    tm.stb = stb; tm.clk = clk; tm.dio = dio;
}

static unsigned tm_read(void) {
    if (tm.reading && !tm.stb) tm_need("from the clock to the look at the data", steps * 1e9 / 7372800.0 - tm.settled + 400, 400);
    return tm.dio && !tm.pulls ? 0xFF : 0x7F;       /* (the other seven bits mean nothing) */
}

static void tm_wake(void) {                 /* power on */
    for (int i = 0; i < 16; i++) tm.lit[i] = rand();
    tm.on = tm.reading = tm.nbits = tm.byte = tm.pulls = 0;
    tm.stb = tm.clk = tm.dio = 1;
    tm.place = -1;
}

static unsigned long long prof_steps[16384], prof_times[16384];   /* MODEL_PROFILE: by an instruction's address */

static void prof_end(const char *path) {                        /* add them to what the file holds */
    static unsigned long long had[2 * 16384 + 1];                /* (and one more: how many runs are in it) */
    FILE *f = fopen(path, "rb");
    if (f) { if (fread(had, 8, 2 * 16384 + 1, f) != 2 * 16384 + 1) memset(had, 0, sizeof had); fclose(f); }
    for (int i = 0; i < 16384; i++) { had[i] += prof_steps[i]; had[16384 + i] += prof_times[i]; }
    had[2 * 16384]++;
    if (!(f = fopen(path, "wb"))) { fprintf(stderr, "cannot write %s\n", path); exit(2); }
    fwrite(had, 8, 2 * 16384 + 1, f);
    fclose(f);
}

static int key(void);
static unsigned uart_scratch;
static int lsr_looks;                   /* BASIC: every read of the line status register is a look at the keyboard, */
static unsigned emit_at = 0xFFFF, at;   /*   but for the one at EMIT. at = the instruction being done */
static long idle;                       /* looks in a row with nothing to give */

static long faults;
static void fault(const char *what) {
    if (faults++ < 20) fprintf(stderr, "fault: %s, by the instruction at $%04X (step %llu)\n", what, at, steps);
}

static unsigned uart_read(unsigned reg) {
    if (reg == 6) return card_msr();
    if (reg == 3) return lcr;
    if (lsr_looks && reg == 5 && !rx_ready && at != emit_at) {  /* a key that is due arrives now, and waits to be read */
        int k = key();
        if (k) { rx_ready = 1; rx_byte = k; idle = 0; }
    }
    if (sim_uart) {
        if (reg == 5) return 0x20 | (typed_at < typed_len);
        if (reg == 0 && typed_at < typed_len) return typed[typed_at++];
        return 0;
    }
    if (slow_uart) {
        slow_uart_catch_up();
        if (reg == 5 && loop) return (nround > 1 ? 0 : nround ? 0x20 : 0x60) | (ncame > 0);
        if (reg == 5) return ((deep ? nout : to_send) ? 0 : steps >= sent_at ? 0x60 : 0x20) | (ncame > 0);
        if (reg == 0 && !speed_mode && ncame) {
            uint8_t c = came[0];
            memmove(came, came + 1, --ncame);
            if (ncame == 0) stop = 0;
            return c;
        }
    }
    if (reg == 5) return 0x60 | rx_ready | (nheard > 0);    /* ready to send, always */
    if (reg == 0 && !speed_mode && nheard) {
        uint8_t c = heard[0];
        memmove(heard, heard + 1, --nheard);
        return c;
    }
    if (reg == 0 && !speed_mode) { rx_ready = 0; return rx_byte; }
    return 0;
}

static void uart_write(unsigned reg, unsigned v) {
    static const int triggers[4] = {1, 4, 8, 14};
    if (reg == 1 && !speed_mode && v & 15 && !sim_uart) fault("the UART's interrupts turned on: then INTR keeps DISP JNZ and DISP JNC from going");
    if (reg == 7) uart_scratch = v;     /* (SCR: programs keep a byte of their own in it) */
    if (reg == 2) { room = v & 1 ? 16 : 1; trigger = triggers[v >> 6]; }
    if (reg == 4) {
        if (slow_uart && (loop ? nround : to_send || steps < sent_at) && !(v & 16) == loop) fault("the UART's loop switched while a character was on its way");
        loop = v >> 4 & 1;
        card_pins(loop ? 0x22 : v);
        flow = (v & 0x32) == 0x22;
    }
    if (reg == 3) { lcr = v; speed_mode = v & 0x80; if (speed_mode) fresh = 1; }
    else if (reg == 0 && !speed_mode && loop) {
        if (slow_uart) {
            slow_uart_catch_up();
            if (nround == 16) { fault("a character sent with no room in the FIFO"); return; }
            back_at[nround] = (nround ? back_at[nround - 1] : steps) + char_steps;
            round_[nround++] = v;
        } else if (nheard < 16) heard[nheard++] = v;
        else fault("more came back in the UART's loop than its FIFO holds");
    } else if (reg == 0 && !speed_mode) {
        emit(v);
        if (deep) {
            slow_uart_catch_up();
            if (steps >= sent_at) { gap += steps - sent_at; sent_at = steps + char_steps; }
            else if (++nout > 16) { nout = 16; fault("a character sent with no room in the FIFO"); }
        } else if (slow_uart) { to_send = 1; written_at = steps; slow_uart_catch_up(); }
    }
}

static int jump_taken(void) {
    switch (f) {
    case 0: return 1;
    case 1: return cy || a == 0;
    case 2: return a == 0;
    case 3: return a != 0;
    case 4: return cy;
    case 5: return !cy;
    case 6: return a > 127;
    default: return a < 128;
    }
}

/* A card on the expansion header that has all eight addresses, $FEF0 to $FEF7. Only tools/term_bench.c has one: a second UART, with a modem */
#ifndef SLOT_CARD
enum { slot_there = 0 };
static unsigned slot_read(unsigned reg) { (void)reg; return 0xFF; }
static void slot_write(unsigned reg, unsigned v) { (void)reg; (void)v; }
#endif

/* One step that is not FETCH: who talks, who listens, and what comes next. lines, next and if_0 (what comes next if the
   byte that went by was 0) are the step's row of the table. They are known when this is compiled, so of all these ifs only those that
   the step needs are left in each copy (see step). */
static inline __attribute__((always_inline)) void do_step(unsigned lines, unsigned next, unsigned if_0) {
    unsigned bus = 0;
    int io = mar >= 0xFEF0 && mar <= 0xFEFF;        /* the expansion header, with the panel on it or nothing, and the UART */
    if (lines & IS_ROM_OE) bus = rom[pc];
    else if (lines & IS_A_OE) bus = a;
    else if (lines & IS_RD) bus = !io ? ram[mar] : mar & 8 ? uart_read(mar & 7) : slot_there ? slot_read(mar & 7) : tm.there && mar == 0xFEF0 ? tm_read() : 0xFF;
    if (lines & IS_WR) {
        if (!io) ram[mar] = (uint8_t)bus;
        else if (mar & 8) {
            if (lines & (IS_MAR_CNT | IS_MARL_LD)) fault("a store to the UART while MAR moves");
            uart_write(mar & 7, bus);
        } else if (slot_there) {
            if (lines & (IS_MAR_CNT | IS_MARL_LD)) fault("a store to the card while MAR moves");
            slot_write(mar & 7, bus);
        } else if (tm.there && mar == 0xFEF0) {
            if (lines & (IS_MAR_CNT | IS_MARL_LD)) fault("a store to the panel while MAR moves");
            tm_wires(bus);
        }
    }
    int jump = (lines & IS_PC_LD) || ((lines & IS_PC_LD_IF) && jump_taken());
    if (lines & IS_A_LD) {
        unsigned t;
        int counts = lines & IS_COUNTS;             /* this step is of opS, INC or DEC */
        switch (f) {
        case 0: if (counts) a = (bus + 1) & 255;                        /* INC */
                else if (lines & IS_A_OE) { t = a >> 1 | cy << 7; cy = a & 1; a = t; }      /* LDA A shifts right */
                else a = bus;
                break;
        case 1: a = counts ? (bus - 1) & 255 : a & bus; break;          /* DEC, or AND */
        case 2: a |= bus; break;
        case 3: a ^= bus; break;
        case 4: case 5: t = a + bus + (f == 5 ? cy : 0); a = t & 255; cy = t >> 8; break;
        default: t = a - bus - (f == 7 ? cy : 0); a = t & 255; cy = (t >> 8) & 1; break;
        }
    }
    if (jump) pc = (lines & IS_SHORT ? pc & 0x3F00 : lines & IS_DISP ? (bus & 31) << 8 : page << 8) | bus;      /* (in a short jump PC keeps its page,
                                                                                                                  and a DISP's is in the byte itself) */
    else if (lines & IS_ROM_OE) pc = COUNT(pc);
    if ((lines & IS_MARL_LD) && (lines & IS_MARH_LD)) mar = 0xFE00 | bus;           /* a cell */
    else if (lines & IS_MARL_LD) mar = (mar & 0xFF00) | bus;
    else if ((lines & IS_MARH_LD) && (lines & IS_MAR_CNT)) mar = bus << 8;          /* the walk went over the end of a page: the low half is 0 */
    else if (lines & IS_MARH_LD) mar = (mar & 255) | bus << 8;
    else if (lines & IS_MAR_CNT) mar = (mar + 1) & 0xFFFF;
    if (lines & IS_F_ZERO) f = 0;
    page = bus & 63;
    s = bus ? next : if_0;
}

static void step(void) {
    steps++;
    switch (s) {
    case FETCH: {
        unsigned code = rom[pc];
        if (code_step[code] < 0) {
            fflush(stdout);
            fprintf(stderr, "fault: the byte $%02X at $%04X is no instruction (step %llu)\n", code, pc, steps);
            exit(3);
        }
        pc = COUNT(pc);
        s = code_step[code];
        f = code_f[code];
        page = code & 63;
        if (code & 0x80) mar = 0xFE00 | (code & 15);                    /* it names a register */
        else if (code >= 0x70) mar = 0xFE08 | (code & 7);               /* NXA and NXD name one of 8 to 15 */
        break;
    }
#define DO(number, lines, next, if_0) case number: do_step(lines, next, if_0); break;
    ALL_STEPS
#undef DO
    }
}

/* MODEL_WATCH: what tools/asm.py worked out by itself, held against what happens. */
static struct { uint8_t what; uint8_t routine; } *watch;        /* by an instruction's address */
enum { FORM = 1, CALLS, RETURNS };
static int moved;                       /* after FORM MAR is one further than its line in the source says. That does
                                           no harm if MAR is set again before it is used */
static uint8_t whose[256];              /* by a cell: the routine whose way back CALL last wrote there. SELF: the program stored one
                                           itself, with STI, as Prolog's NATIVE does. So it is for whoever comes to a RET first */
enum { SELF = 255 };
static const unsigned lines_of[64] = {
#define DO(number, lines, next, if_0) [number] = lines,
    ALL_STEPS
#undef DO
};

static void watch_load(const char *path) {
    char what[8], line[80];
    unsigned address, routine;
    FILE *file = fopen(path, "r");
    if (!file) { fprintf(stderr, "cannot read %s\n", path); exit(2); }
    watch = calloc(16384, sizeof *watch);
    while (fgets(line, sizeof line, file)) {
        routine = 0;
        if (sscanf(line, "%7s %u %u", what, &address, &routine) < 2) continue;
        watch[address & 16383].what = !strcmp(what, "form") ? FORM : !strcmp(what, "call") ? CALLS : RETURNS;
        watch[address & 16383].routine = routine;
    }
    fclose(file);
}

static void watch_step(void) {          /* before each step. At a FETCH, at is still the last instruction */
    if (s == FETCH) {
        if (rom[at] == CODE_STI && mar >> 8 == 0xFE) whose[(mar - 1) & 255] = SELF;
        if (rom[at] == CODE_BLOCK && mar >> 8 == 0xFE)        /* block: the bytes up to the first 0, and that one */
            for (int n = 1, last = 0; !last; n++) last = !rom[(at + n) & 16383], whose[(mar - n) & 255] = SELF;
        if (watch[at].what == FORM) moved = 1;
        if (rom[pc] >= 0x70) moved = 0;
        if (watch[pc].what == CALLS) whose[rom[COUNT(pc)]] = watch[pc].routine;
        if (watch[pc].what == RETURNS && whose[rom[COUNT(pc)]] != watch[pc].routine && whose[rom[COUNT(pc)]] != SELF) {
            at = pc;
            fault("a way back was written over by another routine that shares its cells");
        }
        return;
    }
    if (moved && (lines_of[s] & (IS_RD | IS_WR | IS_MAR_CNT))) fault("MAR was used after a register's instruction that the assembler chose");
    if (lines_of[s] & IS_MARL_LD) moved = 0;
}

static void load(const char *path, uint8_t *to, size_t size) {
    FILE *f = fopen(path, "rb");
    if (!f || fread(to, 1, size, f) != size) { fprintf(stderr, "cannot read %s\n", path); exit(2); }
    fclose(f);
}

static void load_rom(const char *path) {    /* 16K, or 8K: then the upper half is as an erased flash is */
    FILE *f = fopen(path, "rb");
    memset(rom, 0xFF, sizeof rom);
    size_t n = f ? fread(rom, 1, sizeof rom, f) : 0;
    if (n != 16384 && n != 8192) { fprintf(stderr, "cannot read %s: a ROM is 16K, or 8K\n", path); exit(2); }
    fclose(f);
}

/* ---- run: a B8Script program, with a keyboard typed at as a person types ---- */

#define GAP 4000        /* steps: two looks at the keyboard closer than this are a program waiting for a key */
#define IDLE 300000     /* looks in a row that find nothing, with nothing left to type: it will wait for ever */

struct timed { long n; uint8_t *keys; long len; } *timed_keys;
static long ntimed, timed_at;
static uint8_t *inp, *pressed;
static long inp_len, inp_at, pressed_len, pressed_at, pressed_cap;
static long long looks, last_look = -GAP;

static int reset_keys, reset_now;        /* flag 1, and: the button was just pressed */

static int key(void) {
    looks++;
    while (timed_at < ntimed && (long)out_len >= timed_keys[timed_at].n) {
        struct timed *t = &timed_keys[timed_at++];
        if (pressed_len + t->len > pressed_cap) pressed = realloc(pressed, pressed_cap = pressed_len + t->len + 64);
        memcpy(pressed + pressed_len, t->keys, t->len);
        pressed_len += t->len;
    }
    int waiting = (long long)steps - last_look < GAP;
    last_look = steps;
    if (pressed_at < pressed_len) return pressed[pressed_at++];     /* pressed while it was busy */
    if (inp_at < inp_len && waiting) {
        if (reset_keys && inp[inp_at] == 0xFF) { inp_at++; reset_now = 1; return 0; }
        return inp[inp_at++];
    }
    return 0;
}

static int run(int argc, char **argv) {
    if (argc < 8) { fprintf(stderr, "run ROM KEY EXIT PROG LOADER START\n"); return 2; }
    load_rom(argv[2]);
    card_start();
    unsigned key_at = strtoul(argv[3], 0, 0), exit_at = strtoul(argv[4], 0, 0), prog_at = strtoul(argv[5], 0, 0);
    unsigned loader_at = strtoul(argv[6], 0, 0), start_at = strtoul(argv[7], 0, 0);
    long flags, plen;
    unsigned long long maxsteps;
    if (scanf("%ld %llu %ld", &flags, &maxsteps, &ntimed) != 3) return 2;
    timed_keys = calloc(ntimed + 1, sizeof *timed_keys);
    for (long i = 0; i < ntimed; i++) {
        struct timed *t = &timed_keys[i];
        if (scanf("%ld %ld", &t->n, &t->len) != 2) return 2;
        getchar();
        t->keys = malloc(t->len + 1);
        if (fread(t->keys, 1, t->len, stdin) != (size_t)t->len) return 2;
    }
    if (scanf("%ld %ld", &plen, &inp_len) != 2) return 2;
    getchar();
    srand(1);
    /* The interpreter's own RAM wakes up full of junk, so that nothing can count on it.
       From the program text up it is 0, as in B8Script's other test hosts: one of its
       tests reads a byte past the system cells and expects 0 there. */
    for (unsigned i = 0; i < prog_at; i++) ram[i] = rand();
    uint8_t *text = malloc(plen + 1);
    if (prog_at + plen + 1 > 65536 || fread(text, 1, plen, stdin) != (size_t)plen) return 2;
    text[plen] = 0;
    reset_keys = flags & 1;
    if (flags & 2) memcpy(ram + prog_at, text, plen + 1);
    inp = malloc(inp_len + 1);
    if (fread(inp, 1, inp_len, stdin) != (size_t)inp_len) return 2;

    /* For finding a fault: MODEL_TRACE=file, MODEL_NEXT=address of the inner loop, and MODEL_SHOW=cells, as
       "0,1,2,3,6": each time it comes there, a line with what they hold, and the steps so far. MODEL_NEXT=disp
       is every DISP and LMPD: the line begins with where MAR is, the byte there and the next four. And in the end RAM goes
       into MODEL_TRACE's file with .ram behind its name. tools/prolog_trace.py uses that */
    FILE *debug = getenv("MODEL_TRACE") ? fopen(getenv("MODEL_TRACE"), "w") : 0;
    int disp = debug && getenv("MODEL_NEXT") && !strcmp(getenv("MODEL_NEXT"), "disp");
    unsigned debug_at = getenv("MODEL_NEXT") ? strtoul(getenv("MODEL_NEXT"), 0, 0) : 0;
    const char *show = getenv("MODEL_SHOW") ? getenv("MODEL_SHOW") : "0,1,2,3,6";
    if (getenv("MODEL_WATCH")) watch_load(getenv("MODEL_WATCH"));
    const char *ended = "budget";
    lsr_looks = argc > 8 && !strcmp(argv[8], "lsr");
    if (argc > 9) emit_at = strtoul(argv[9], 0, 0);
    const char *profile = getenv("MODEL_PROFILE");
    struct timespec t0, t1;
    clock_gettime(CLOCK_MONOTONIC, &t0);
    while (steps < maxsteps) {
        if (profile) prof_steps[s == FETCH ? pc : at]++;
        if (watch) watch_step();
        if (debug && (disp ? s == DISP && jump_taken() : s == FETCH && pc == debug_at)) {
            if (disp) for (int i = -1; i < 5; i++) fprintf(debug, "%u ", i < 0 ? mar : ram[(mar + i) & 0xFFFF]);
            for (const char *c = show; c; c = strchr(c, ',') ? strchr(c, ',') + 1 : 0) fprintf(debug, "%u ", ram[0xFE00 + strtoul(c, 0, 0)]);
            fprintf(debug, "%llu\n", steps);
        }
        if (s == FETCH) {
            if (profile) prof_times[pc]++;
            at = pc;
            if (pc == exit_at) { ended = "exit"; break; }
            if (loader_at && pc == loader_at) {                     /* the loader's work is done for it */
                memcpy(ram + prog_at, text, plen + 1);
                pc = start_at;
            }
            if (lsr_looks) {                        /* BASIC: KEY is where it waits for a line to be typed */
                if (pc == key_at && !rx_ready && inp_at >= inp_len && pressed_at >= pressed_len && ++idle > IDLE) {
                    ended = "needkey";
                    break;
                }
            } else if (pc == key_at && !nheard) {       /* (what the ROM typed itself comes first) */
                int k = key();
                rx_ready = k != 0;
                rx_byte = k;
                if (k) idle = 0;
                else if (inp_at >= inp_len && ++idle > IDLE) { ended = "needkey"; break; }
                if (reset_now) {        /* reset: PC and the UART start again. MAR, A and RAM stay as they are */
                    reset_now = 0;
                    pc = speed_mode = rx_ready = lcr = 0;
                    card_pins(0);               /* the UART's pins all go high */
                    continue;
                }
            }
        }
        step();
    }
    clock_gettime(CLOCK_MONOTONIC, &t1);
    long long ns = (t1.tv_sec - t0.tv_sec) * 1000000000LL + (t1.tv_nsec - t0.tv_nsec);
    printf("%s %lld %zu %lld\n", ended, looks, out_len, ns);
    fwrite(out, 1, out_len, stdout);
    for (size_t i = 0; i < out_len; i++) putchar('o');
    fprintf(stderr, "%llu\n", steps);
    if (faults > 20) fprintf(stderr, "fault: and %ld more\n", faults - 20);
    card_end();
    if (disp) {
        char name[1024];
        snprintf(name, sizeof name, "%s.ram", getenv("MODEL_TRACE"));
        FILE *f = fopen(name, "wb");
        if (f) { fwrite(ram, 1, sizeof ram, f); fclose(f); }
        fclose(debug);
    }
    if (profile && strcmp(ended, "budget")) prof_end(profile);     /* (how far a run gets in its budget depends on the ROM) */
    return 0;
}

static int paste(int argc, char **argv) {
    if (argc < 5) { fprintf(stderr, "paste ROM PROG STEPS\n"); return 2; }
    static uint8_t text[65536], ctrl_r = 18;
    load_rom(argv[2]);
    unsigned prog_at = strtoul(argv[3], 0, 0);
    char_steps = strtoull(argv[4], 0, 0);
    size_t len = fread(text, 1, sizeof text, stdin);
    slow_uart = 1;
    srand(1);
    for (unsigned i = 0; i < sizeof ram; i++) ram[i] = rand();
    if (argc > 5) minds = atol(argv[5]);
    line = &ctrl_r; line_len = 1; next_in = 400000;                 /* by then the machine has started */
    while (steps < 900000) step();
    line = text; line_len = len; line_at = 0; next_in = steps + char_steps;
    unsigned long long end = steps + (len + 200) * char_steps * 2;
    while (steps < end) step();
    fprintf(stderr, "%ld", lost);
    fwrite(ram + prog_at, 1, sizeof ram - prog_at, stdout);
    return 0;
}

static int bursts(int argc, char **argv) {
    if (argc < 4) { fprintf(stderr, "bursts ROM STEPS\n"); return 2; }
    static uint8_t text[65536];
    load_rom(argv[2]);
    card_start();
    char_steps = strtoull(argv[3], 0, 0);
    slow_uart = 1;
    srand(1);
    for (unsigned i = 0; i < sizeof ram; i++) ram[i] = rand();
    if (argc > 4) minds = atol(argv[4]);
    while (steps < 900000) step();                                  /* by then the machine has started */
    int high, low;
    /* how long the line must be quiet for. A card takes longer than that with nothing said: MODEL_QUIET */
    unsigned long long wait = getenv("MODEL_QUIET") ? strtoull(getenv("MODEL_QUIET"), 0, 0) : 2000000;
    while ((high = getchar()) != EOF && (low = getchar()) != EOF) {
        line = text; line_at = 0; next_in = steps + char_steps;
        line_len = fread(text, 1, high << 8 | low, stdin);
        size_t sent = out_len;
        unsigned long long quiet = steps;                           /* since when nothing has come or gone */
        while (steps < quiet + wait + 20 * char_steps) {
            step();
            if (line_at < line_len || out_len != sent) { sent = out_len; quiet = steps; }
        }
    }
    fprintf(stderr, "%ld", lost);
    fwrite(out, 1, out_len, stdout);
    card_end();
    return 0;
}

static int talk(int argc, char **argv) {
    if (argc < 3) { fprintf(stderr, "talk ROM [EXTRA]\n"); return 2; }
    static char order[200000];
    static uint8_t text[65536];
    load_rom(argv[2]);
    card_start();
    minds = argc > 3 ? atol(argv[3]) : 4;
    char_steps = 640;                                               /* 115,200 baud */
    slow_uart = 1;
    srand(getenv("MODEL_SEED") ? atoi(getenv("MODEL_SEED")) : 1);
    for (unsigned i = 0; i < sizeof ram; i++) ram[i] = rand();
    if (getenv("MODEL_WATCH")) watch_load(getenv("MODEL_WATCH"));
    const char *profile = getenv("MODEL_PROFILE");
    size_t told = 0;                                                /* how much of what was sent is in an answer already */
    while (fgets(order, sizeof order, stdin)) {
        char what[16] = "", *hex = strrchr(order, ' ');
        unsigned long long n = 0, most = ~0ULL;
        size_t len = 0, sent = out_len;
        sscanf(order, "%15s %llu %llu", what, &n, &most);
        int ok = 0;
        if (hex) for (unsigned b; sscanf(hex + 1 + 2 * len, "%2x", &b) == 1; len++) text[len] = b;
        if (!strcmp(what, "peek")) {                                /* so many bytes of RAM from an address on */
            printf("yes %llu %ld ", steps, lost);
            for (unsigned i = 0; i < most; i++) printf("%02x", ram[n + i & 65535]);
            putchar('\n');
            fflush(stdout);
            continue;
        }
        if (!strcmp(what, "reset")) {
            pc = speed_mode = lcr = ncame = nround = to_send = flow = stop = loop = 0;
            s = FETCH; room = 1; line_len = line_at = 0; sent_at = steps;
            card_pins(0);                                           /* the UART's pins all go high */
            ok = 1;
        } else if (!strcmp(what, "type")) {
            line = text; line_len = len; line_at = 0; next_in = steps + char_steps; most = 400000000;
        } else if (!strcmp(what, "wait")) most = n;
        unsigned long long from = steps, quiet = steps;
        size_t looked = told;                                       /* how far the text was looked for */
        while (!ok && steps - from < most) {
            if (watch) watch_step();
            if (s == FETCH) at = pc;
            if (profile) prof_steps[at]++;
            step();
            if (*what == 't') { if (line_at == line_len) ok = 1; if (!(steps & 255)) slow_uart_catch_up(); }
            else if (out_len != sent) {
                sent = out_len; quiet = steps;
                if (*what == 'w') for (; !ok && looked + len <= out_len; looked++) ok = !memcmp(out + looked, text, len);
            } else if (*what == 'q' && steps - quiet >= n) ok = 1;
        }
        printf("%s %llu %ld ", ok ? "yes" : "no", steps, lost);
        if (told == out_len) putchar('-');
        for (; told < out_len; told++) printf("%02x", out[told]);
        putchar('\n');
        fflush(stdout);
    }
    if (profile) prof_end(profile);
    card_end();
    return 0;
}

static int serve(int argc, char **argv) {
    if (argc < 3) { fprintf(stderr, "serve ROM [SPEED] [EXTRA]\n"); return 2; }
    load_rom(argv[2]);
    card_start();
    double speed = argc > 3 ? atof(argv[3]) : 1;
    minds = argc > 4 ? atol(argv[4]) : 4;
    char_steps = 640;                                               /* 115,200 baud */
    slow_uart = 1;
    srand(1);
    for (unsigned i = 0; i < sizeof ram; i++) ram[i] = rand();
    if (getenv("MODEL_WATCH")) watch_load(getenv("MODEL_WATCH"));
    fcntl(0, F_SETFL, fcntl(0, F_GETFL) | O_NONBLOCK);
    static uint8_t queue[1 << 20];                                  /* what the other side has sent and has not come in yet */
    line = queue;
    struct timespec t0, t;
    clock_gettime(CLOCK_MONOTONIC, &t0);
    size_t shown = 0;
    for (;;) {
        if (line_at == line_len) line_at = line_len = 0;
        ssize_t n = line_len < sizeof queue ? read(0, queue + line_len, sizeof queue - line_len) : 0;
        if (n > 0) {
            if (line_at == line_len && next_in < steps + char_steps) next_in = steps + char_steps;
            line_len += n;
        } else if (n == 0 && line_len < sizeof queue) break;        /* it has gone */
        else if (n < 0 && errno != EAGAIN) break;
        for (int i = 0; i < 5000; i++) {
            if (watch) watch_step();
            if (s == FETCH) at = pc;
            step();
        }
        if (out_len > shown) {
            fwrite(out + shown, 1, out_len - shown, stdout);
            fflush(stdout);
            shown = out_len;
        }
        for (;;) {                                                  /* no faster than SPEED */
            clock_gettime(CLOCK_MONOTONIC, &t);
            double ahead = steps / 7372800.0 / speed - (t.tv_sec - t0.tv_sec) - (t.tv_nsec - t0.tv_nsec) / 1e9;
            if (ahead <= 0) break;
            struct timespec nap = {0, ahead > 0.002 ? 2000000 : (long)(ahead * 1e9)};
            nanosleep(&nap, 0);
        }
    }
    if (lost) fprintf(stderr, "lost: %ld characters\n", lost);
    fprintf(stderr, "steps: %llu\n", steps);
    card_end();
    return 0;
}

int main(int argc, char **argv) {
    if (getenv("MODEL_PANEL")) { tm.there = 1; tm_wake(); }
    if (argc >= 9 && !strcmp(argv[1], "trace")) {
        load_rom(argv[2]);
        load(argv[3], ram, 65536);
        unsigned long long n = strtoull(argv[4], 0, 0);
        sim_uart = 1;
        typed = (uint8_t *)argv[5];
        typed_len = strlen(argv[5]);
        mar = strtoul(argv[6], 0, 0);
        a = strtoul(argv[7], 0, 0);
        cy = strtoul(argv[8], 0, 0);
        while (steps < n) {
            step();
            printf("%03X %04X %02X %u %u\n", pc, mar, a, cy, s);
        }
        return 0;
    }
    if (argc >= 2 && !strcmp(argv[1], "run")) return run(argc, argv);
    if (argc >= 2 && !strcmp(argv[1], "paste")) return paste(argc, argv);
    if (argc >= 2 && !strcmp(argv[1], "bursts")) return bursts(argc, argv);
    if (argc >= 2 && !strcmp(argv[1], "serve")) return serve(argc, argv);
    if (argc >= 2 && !strcmp(argv[1], "talk")) return talk(argc, argv);
    fprintf(stderr, "model trace ROM RAM STEPS TYPED MAR A CARRY\nmodel run ROM KEY EXIT PROG LOADER START < job\nmodel paste ROM PROG STEPS [EXTRA] < text\nmodel bursts ROM STEPS [EXTRA] < bursts\nmodel serve ROM [SPEED] [EXTRA]\nmodel talk ROM [EXTRA] < orders\n");
    return 2;
}
