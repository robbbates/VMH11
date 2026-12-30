/* Somebody at the PDP-8's terminal, for tools/pdp8_bench.c and tools/pdp8_simh.c: types what a session says, and keeps what is
   printed. type_look is called before every instruction.

   A key comes when the program can only be waiting for one. That is told from what the program does and not from the time, so that
   a fast PDP-8 and a slow one get the same key at the same point of the program. (Games make their random numbers from how
   long they waited.) There are two ways to wait:

     - It asks "is there a key?" (KSF, 6031) a hundred times, never with more than 40 instructions between, and prints nothing.
     - With interrupts on, it is in the same 40 words for 4,000 instructions. (FORTRAN waits in a loop of two, and leaves it for a moment every 8,192).

   A session is a text:   a line is typed, with the return key after it. ^C is Ctrl-C and ^[ is Escape. \n at a line's end: no return
     # ...       a remark                @NAME       the job before ends here, and this one begins
     ~N          the next line waits until N million instructions have gone by since the return key of the last
     !DO ...     something for the bench: type_do                                                        */
static uint16_t *type_disk[2];                  /* the disks, for a PDP-8 that has no card: 6,496 sectors of 256 words */
static FILE *type_file;
static char type_line[400], type_job[200], *type_at;
static unsigned long long type_n, type_ksf, type_from, type_until, type_job_n;
static int type_ksfs, type_low = 4096, type_high;
static char *scr; static size_t scr_len, scr_cap;       /* what was printed */
static void (*type_done)(const char *job);              /* a job is over */
static int (*type_do)(char *what);                      /* a line with "!". 1: ask again at the next instruction, and the line is done when it says 0 */

static void type_print(int c) {
    if (!c || c == 0177) return;
    if (scr_len == scr_cap) scr = realloc(scr, scr_cap = scr_cap ? 2 * scr_cap : 65536);
    scr[scr_len++] = c;
}
static int type_there(int d) { return d < 2 && type_disk[d]; }
static int type_sector(int write, int d, int s, uint16_t *w) {
    memcpy(write ? type_disk[d] + 256 * s : w, write ? w : type_disk[d] + 256 * s, 512);
    return 1;
}
static void type_open(const char *session) {
    if (!(type_file = fopen(session, "r"))) { perror(session); exit(2); }
}
static void type_start(const char *session, int n, char **disks) {
    type_open(session);
    for (int d = 0; d < n && d < 2; d++) {
        FILE *f = fopen(disks[d], "rb");
        if (!f) { perror(disks[d]); exit(2); }
        type_disk[d] = calloc(6496, 512);
        if (!fread(type_disk[d], 1, 6496 * 512, f)) exit(2);
        fclose(f);
        for (int i = 0; i < 6496 * 256; i++) type_disk[d][i] &= 07777;
    }
    ref_print = type_print; ref_there = type_there; ref_sector = type_sector;
    ref_reset_devices();
    memset(rm, 0, sizeof rm); memset(&R, 0, sizeof R);
    memcpy(rm, type_disk[0], 512);              /* what the key on the panel did: the first sector to 0, and start there */
}

static int type_next(void) {                    /* what comes next in the session. 0: not yet, or a line that is no key */
    if (type_n < type_until) return 0;
    while (!type_at || !*type_at) {
        type_at = 0;
        if (!fgets(type_line, sizeof type_line, type_file) || *type_line == '@') {
            if (*type_job && type_done) type_done(type_job);
            if (feof(type_file)) return -1;
            type_line[strcspn(type_line, "\n")] = 0;
            strcpy(type_job, type_line + 1);
            type_job_n = type_n;
            continue;
        }
        if (*type_line == '#') continue;
        type_at = type_line;
    }
    if (type_at == type_line && *type_at == '!') { if (type_do && type_do(type_at + 1)) return 0; type_at = 0; return 0; }
    int c = *type_at++;
    type_ksfs = 0; type_from = type_n;
    if (c == '\n') {
        int next = fgetc(type_file);                    /* a wait counts from here, and not from when the program wants the next key */
        if (next == '~') { if (fgets(type_line, sizeof type_line, type_file)) type_until = type_n + strtoull(type_line, 0, 0) * 1000000; *type_line = 0; type_at = 0; }
        else ungetc(next, type_file);
        return '\r';
    }
    if (c == '^' && *type_at) return *type_at++ & 037;
    if (c == '\\' && *type_at == 'n') { type_at = 0; return 0; }
    return c;
}
static int type_look(void) {                    /* 0, or a key, or -1: the session is over */
    unsigned ir = rm[R.ifld << 12 | R.pc];
    int idle = 0;
    type_n++;
    if (ir == 06046 || ir == 06044) { type_ksfs = 0; type_from = type_n; type_low = 4096; type_high = 0; }
    if (ir == 06031 && !D.kf) {
        if (type_n - type_ksf > 40) type_ksfs = 0;
        type_ksf = type_n;
        idle = ++type_ksfs >= 100;
    }
    if (R.ion) {
        if ((int)R.pc < type_low) type_low = R.pc;
        if ((int)R.pc > type_high) type_high = R.pc;
        if (type_n - type_from >= 4000) { idle = type_high - type_low < 40 && !D.kf; type_from = type_n; type_low = 4096; type_high = 0; }
    } else { type_from = type_n; type_low = 4096; type_high = 0; }
    return idle || (type_at == type_line && *type_at == '!') ? type_next() : 0;
}
/* The ROM makes capital letters of small ones, and Delete of Backspace, and so do the others */
static int type_capital(int c) { return c == 8 ? 0177 : c >= 'a' && c <= 'z' ? c - 32 : c; }
static void type_end(void) { fwrite(scr, 1, scr_len, stdout); }
