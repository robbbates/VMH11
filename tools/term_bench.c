/* The model as a library, for tools/test_term.py: the terminal's ROM, with a second UART on the expansion header.

   cc -O2 -shared -fPIC -o build/term_bench.so tools/term_bench.c

   The computer, its UART and the SD card are tools/model.c's. This adds the card with the second TL16C550C. What the modem says is put in a queue, and what it is told
   is in a buffer: the modem itself is played in Python. Both lines take their time, and each FIFO has 16 places. */
#define SLOT_CARD
static int slot_there;
static unsigned slot_read(unsigned reg);
static void slot_write(unsigned reg, unsigned v);
#define main model_main
#include "model.c"
#undef main

static struct {
    uint8_t scr, lcr, mcr, dll, dlm;
    int trigger, deep;
    uint8_t came[16]; int ncame;
    int nout;                           /* waiting behind the one that is going out */
    unsigned long long sent_at, next_in;
    int stop;                           /* /RTS says stop */
    int dcd, cts;                       /* 1: there is a call. 1: the modem takes bytes */
    uint8_t in[1 << 22]; size_t in_at, in_len;
    uint8_t out[1 << 20]; size_t out_len;
    long lost, minds, extra;            /* minds: how many bytes the modem still sends after a stop */
    int speed;                          /* the modem's own: what comes at another one is rubbish, both ways */
} m2;
static uint8_t slot_wanted = 1;

static unsigned long long m2_char(void) {
    unsigned d = m2.dll | m2.dlm << 8;
    return (d ? d : 1) * 160ULL;        /* 16 clocks a bit, 10 bits */
}

static void m2_catch_up(void) {
    unsigned long long c = m2_char();
    for (; m2.nout && m2.cts + !(m2.mcr & 0x20) && steps >= m2.sent_at; m2.nout--) m2.sent_at += c;
    if (m2.nout && steps >= m2.sent_at) m2.sent_at = steps;     /* /CTS holds it */
    while (m2.in_at < m2.in_len && steps >= m2.next_in) {
        if (m2.stop && m2.extra-- <= 0) { m2.extra = 0; m2.next_in = steps + c; break; }
        uint8_t b = m2.in[m2.in_at++];
        if (m2_char() != (unsigned long long)m2.speed) b = b * 7 + 0x85;
        if (m2.ncame < (m2.deep ? 16 : 1)) m2.came[m2.ncame++] = b;
        else m2.lost++;
        if (m2.ncame >= m2.trigger && m2.mcr & 0x20 && !m2.stop) { m2.stop = 1; m2.extra = m2.minds; }
        m2.next_in += c;
    }
}

static unsigned slot_read(unsigned reg) {
    if (reg == 7) return m2.scr;
    if (reg == 3) return m2.lcr;
    if (reg == 4) return m2.mcr;
    if (reg == 6) return (m2.dcd ? 0x80 : 0) | (m2.cts ? 0x10 : 0);
    m2_catch_up();
    if (reg == 5) return (m2.nout ? 0 : steps >= m2.sent_at ? 0x60 : 0x20) | (m2.ncame > 0);
    if (m2.lcr & 0x80) return reg ? m2.dlm : m2.dll;
    if (reg == 0 && m2.ncame) {
        uint8_t b = m2.came[0];
        memmove(m2.came, m2.came + 1, --m2.ncame);
        if (!m2.ncame) m2.stop = 0;
        return b;
    }
    return 0;
}

static void slot_write(unsigned reg, unsigned v) {
    static const int triggers[4] = {1, 4, 8, 14};
    if (uart_scratch != slot_wanted) { fault("a store to the card before its slot was chosen"); return; }
    if (reg == 7) m2.scr = v;
    else if (reg == 3) m2.lcr = v;
    else if (reg == 4) m2.mcr = v;
    else if (reg == 2) { m2.deep = v & 1; m2.trigger = triggers[v >> 6]; if (v & 2) m2.ncame = m2.stop = 0; if (v & 4) m2.nout = 0; }
    else if (m2.lcr & 0x80) { if (reg == 0) m2.dll = v; else if (reg == 1) m2.dlm = v; }
    else if (reg == 1) { if (v & 15) fault("the card's interrupts turned on"); }
    else if (reg == 0) {
        m2_catch_up();
        uint8_t b = v;
        if (m2_char() != (unsigned long long)m2.speed) b = b * 7 + 0x85;
        if (m2.out_len < sizeof m2.out) m2.out[m2.out_len++] = b;
        if (steps >= m2.sent_at && !m2.nout) m2.sent_at = steps + m2_char();
        else if (++m2.nout > 16) { m2.nout = 16; fault("a character for the modem with no room in the FIFO"); }
    }
}

static uint8_t queue[1 << 20];
static unsigned idle1, idle2;

void tb_start(const char *path, const char *watch_path, int seed, unsigned i1, unsigned i2, int there) {
    load_rom(path);
    free(watch);
    watch_load(watch_path);
    srand(seed);
    for (unsigned i = 0; i < sizeof ram; i++) ram[i] = rand();
    char_steps = 640;
    slow_uart = 1; deep = 1;
    line = queue; line_at = line_len = 0;
    nout = 0; sent_at = 0;
    memset(&m2, 0, sizeof m2);
    m2.cts = 1; m2.speed = 640; m2.trigger = 1;
    slot_there = there;
    idle1 = i1; idle2 = i2;
    out_len = 0; lost = 0; faults = 0;
}
void tb_reset(void) {
    s = FETCH; pc = 0; speed_mode = 0; rx_ready = 0; lcr = 0;
    line_at = line_len = 0; ncame = 0; to_send = 0; nout = 0; stop = 0; room = 1; trigger = 1; flow = 0;
    uart_scratch = 0x3C;
    m2.lcr = m2.mcr = 0; m2.deep = 0; m2.ncame = m2.nout = 0; m2.stop = 0;
    if (card.there) { long had = card.wrong; card.wrong = 1000; card_pins(0); card.wrong = had; }
}
static void put(uint8_t *to, size_t *at, size_t *len, size_t most, unsigned long long *next, unsigned long long c, const uint8_t *p, size_t n) {
    if (*at == *len) { *at = *len = 0; if (*next < steps + c) *next = steps + c; }
    if (*len + n > most) { fprintf(stderr, "too much at once\n"); exit(3); }
    memcpy(to + *len, p, n);
    *len += n;
}
void tb_keys(const uint8_t *p, size_t n) { put(queue, &line_at, &line_len, sizeof queue, &next_in, char_steps, p, n); }
void tb_says(const uint8_t *p, size_t n) { put(m2.in, &m2.in_at, &m2.in_len, sizeof m2.in, &m2.next_in, m2_char(), p, n); }
void tb_says_now(void) { m2.in_at = m2.in_len; m2.ncame = 0; }

/* Until nothing is left to do: 1. (At idle2, in a list or a menu, nobody reads what the modem says.) Or the modem has been told something, or our terminal was asked where its cursor is: 2. Or so many steps are over: 0. With stop_at_modem = 2 only the last counts */
int tb_run(unsigned long long most, int stop_at_modem) {
    unsigned long long from = steps;
    int seen = 0;
    size_t told = m2.out_len, shown = out_len;
    while (steps - from < most) {
        watch_step();
        if (s == FETCH) at = pc;
        step();
        if (s != FETCH) continue;
        if (out_len != shown) {         /* ESC [ 6 n: the terminal answers at once */
            shown = out_len;
            if (stop_at_modem == 1 && shown > 1 && out[shown - 1] == 'n' && out[shown - 2] == '6') return 2;
        }
        if (stop_at_modem == 1 && m2.out_len != told && !m2.nout) return 2;
        if (pc == idle1 || pc == idle2) {
            slow_uart_catch_up(); m2_catch_up();
            if (line_at == line_len && !ncame && !nout && steps >= sent_at && !m2.nout && (pc == idle2 || (m2.in_at == m2.in_len && !m2.ncame))) { if (++seen == 2 && stop_at_modem < 2) return 1; }
            else seen = 0;
        }
    }
    return 0;
}
uint8_t *tb_ram(void) { return ram; }
uint8_t *tb_out(void) { return out; }
size_t tb_out_len(void) { return out_len; }
void tb_out_clear(void) { out_len = 0; }
uint8_t *tb_told(void) { return m2.out; }
size_t tb_told_len(void) { return m2.out_len; }
void tb_told_clear(void) { m2.out_len = 0; }
void tb_call(int on) { m2.dcd = on; }
void tb_cts(int on) { m2.cts = on; }
void tb_speed(int s_) { m2.speed = s_; }
void tb_minds(long a, long b) { minds = a; m2.minds = b; }
long tb_lost(void) { return lost + m2.lost; }
long tb_faults(void) { return faults + card.wrong; }
unsigned long long tb_now(void) { return steps; }
unsigned tb_pc(void) { return pc; }

void tb_card(const char *image, int there) {
    for (int i = 0; i < KEPT; i++) if (card.sec[i]) { free(card.sec[i]); card.sec[i] = 0; }
    memset(&card, 0, sizeof card);
    card.there = 1; card.in = there;
    card.cs = card.clk = card.mosi = 1;
    card.size = 8388608UL;
    card.ncr = 1; card.tok = 2; card.busy = 20; card.tries = 3;
    card_power();
    if (image) card_load(image);
}
int tb_card_sector(long n, uint8_t *to) {
    if (!card.sec[n]) { memset(to, 0, 512); return 0; }
    memcpy(to, card.sec[n], 512);
    return 1;
}
/* The modem holds its /CTS: it takes no more */
void tb_hold(int on) { m2_catch_up(); m2.cts = !on; }
