/* Which number should each step of the machine have, and which code each instruction? A search. README.md, beside this file, says how to run it.

   ./search today                  count the numbers that gal/steps.txt has now, the way tools/steps.py does
   ./search SEED TRIES [FILE]      look for others, from SEED on, with so many swaps. FILE gets what is found

   and between TRIES and FILE, if wanted:
     norule      without the rule for a reset, below. The numbers in the machine were found so
     codes       instructions may change places too. What stays: $00-$0F and $5A, which the free runs (ROM banks 29 to 31 of power-up.bin) are made of, and $70-$7F, for
                 MARL knows those
     wake        ask of WAKE to FETCH, too, that no mixture of the two numbers turns /RD on
     wb=1.5      what it costs if /RD goes up and down twice where it should once. A product costs 1
     from=FILE   go on from what an earlier run found
     t0=0.6      how bold it is when it does so: 0.6 looks close by, and 3 goes far
     mv=0.25     what it costs if a block of eight codes is somewhere else than today

   The steps, their lines and what follows each come from gal/steps.txt by way of table.py (table.h). The sums of
   products are found the way tools/steps.py finds them (shortest() there), so the counts are the same.

   THE RULE FOR A RESET. /RST clears SEQ's six bits at any moment, and they do not all fall at once. So on the way from a
   step's number to 0, CTL sees that number with some of its 1s gone: any of them, in any order. The rule says that none of these may
   turn /WR on, if the step does not write. The machine does without it: /RST has a pin of its own on CTL, and holds /WR off.
   Under the rule, a number that no step has but that lies on such a way must give /WR off, and that is told to the sum of products for WR.

   A STEP THAT CAN GO TWO WAYS by the byte on the bus (block, nxa_store, nxd_store). A bit that is on only if the byte is 0 costs one product: all
   eight lines of the bus are 0. A bit that is on only if it is not 0 costs eight: D0 is 1, or D1 is 1, and so on.
*/
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <stdint.h>
#include "table.h"

enum {ROM_OE, RD, A_OE, A_LD, PC_LD, MARL_LD, MARH_LD, MAR_CNT, WR, PC_IF};
static const char *LNAME[9] = {"ROM_OE", "RD", "A_OE", "A_LD", "PC_LD", "MARL_LD", "MARH_LD", "MAR_CNT", "WR"};
/* how many products each pin of a 22V10 has room for */
static const int CTL_ROOM[9] = {10, 10, 14, 16, 8, 14, 12, 16, 8};     /* pins 22 15 20 19 23 17 16 18 14 */
static const int F_ROOM[3] = {8, 10, 10}, P5_ROOM = 8;                 /* F0 F1 F2: pins 14 15 22. P5: pin 23 */
#define OWN_PAGE 1
#define OPS 0

typedef struct {int care, value;} Cube;
static int P3[10];

/* A set of the values that the names can have: a bit for each, 256 of them for eight names */
typedef struct {uint64_t w[4];} Set;
#define HAS(s, x) ((s).w[(x) >> 6] >> ((x) & 63) & 1)

/* want[x]: 1, 0, or 2 for "either will do". n names, the first being bit 0. Gives how many products, and the products. It does what
   shortest() in tools/steps.py does, in the same order, so that both come to the same number. */
static int shortest(int n, const uint8_t *want, Cube *out)
{
    static int8_t good[6561];
    static int care_[9][6561], value_[9][6561];
    static Set reach_[9][6561];                 /* which values each product is true for */
    static char made[9];
    static int prime[6561], chosen[256];
    int N = P3[n], W = 1 << n, words = n > 6 ? 1 << (n - 6) : 1, *care = care_[n], *value = value_[n];
    Set *reach = reach_[n];
    if (!made[n]) {
        made[n] = 1;
        for (int c = 0; c < N; c++) {           /* a product as a number in base 3: 0 the name is 0, 1 it is 1, 2 it is not there */
            int m = 0, v = 0, t = c;
            for (int i = 0; i < n; i++, t /= 3) if (t % 3 < 2) {m |= 1 << i; if (t % 3) v |= 1 << i;}
            care[c] = m; value[c] = v;
            for (int x = 0; x < W; x++) if ((x & m) == v) reach[c].w[x >> 6] |= 1ULL << (x & 63);
        }
    }
    Set zero = {{0}}, one = {{0}};
    for (int x = 0; x < W; x++) {if (want[x] == 0) zero.w[x >> 6] |= 1ULL << (x & 63); if (want[x] == 1) one.w[x >> 6] |= 1ULL << (x & 63);}
    for (int c = 0; c < N; c++) {               /* good: it covers no 0 */
        uint64_t bad = 0;
        for (int k = 0; k < words; k++) bad |= reach[c].w[k] & zero.w[k];
        good[c] = !bad;
    }
    int np = 0;
    Set once = {{0}}, twice = {{0}};            /* what one product reaches, and what more than one do */
    for (int c = 0; c < N; c++) if (good[c]) {  /* prime: good, and no wider one is */
        int t = c, p = 1, widest = 1;
        for (int i = 0; i < n; i++, p *= 3, t /= 3) if (t % 3 < 2 && good[c + (2 - t % 3) * p]) {widest = 0; break;}
        if (!widest) continue;
        prime[np++] = c;
        for (int k = 0; k < words; k++) {twice.w[k] |= once.w[k] & reach[c].w[k]; once.w[k] |= reach[c].w[k];}
    }
    Set left = one; int nc = 0;
#define TAKE(c) do {chosen[nc++] = c; for (int k = 0; k < words; k++) left.w[k] &= ~reach[c].w[k];} while (0)
    for (int k = 0; k < words; k++) for (uint64_t alone = one.w[k] & once.w[k] & ~twice.w[k]; alone; alone &= alone - 1) {      /* a 1 that only one product reaches */
        int x = k * 64 + __builtin_ctzll(alone), c = -1, have = 0;
        for (int i = 0; i < np && c < 0; i++) if (HAS(reach[prime[i]], x)) c = prime[i];
        for (int i = 0; i < nc; i++) have |= chosen[i] == c;
        if (!have) TAKE(c);
    }
    while (left.w[0] | left.w[1] | left.w[2] | left.w[3]) {                             /* then the one that reaches the most, the widest of those */
        int best = -1, bg = -1, bl = 0;
        for (int i = 0; i < np; i++) {
            int g = 0, c = prime[i], l = __builtin_popcount(care[c]);
            for (int k = 0; k < words; k++) g += __builtin_popcountll(left.w[k] & reach[c].w[k]);
            if (g > bg || (g == bg && (l < bl || (l == bl && (care[c] < care[best] || (care[c] == care[best] && value[c] < value[best])))))) {best = c; bg = g; bl = l;}
        }
        TAKE(best);
    }
    for (int i = 0; i < nc; ) {                 /* one of the early ones may not be needed any more */
        Set rest = one;
        for (int j = 0; j < nc; j++) if (j != i) for (int k = 0; k < words; k++) rest.w[k] &= ~reach[chosen[j]].w[k];
        if (rest.w[0] | rest.w[1] | rest.w[2] | rest.w[3]) i++; else {memmove(chosen + i, chosen + i + 1, (nc - i - 1) * sizeof *chosen); nc--;}
    }
    if (out) for (int i = 0; i < nc; i++) out[i] = (Cube){care[chosen[i]], value[chosen[i]]};
    return nc;
}

static int num[NS], who[64];                    /* a step's number, and back (-1: no step has it) */
static int n_code[6];
static int from[256], cs[256], cf[256], codes_move;      /* "codes": instructions may change places. from[c]: the code it has in the table */
static int rule_b, off_by;
static int n_ctl[9], n_s[6], n_hold[3], n_fd[3], n_p5;
static int bounces, split, moved; static double W_BOUNCE = 1.0, W_SPLIT = 3.0, move_cost = 0.25, again = 0.6;
static int flick, at_reset, at_reset_w, fits, wrong_bits, rule_wake;
static uint8_t wr_on[64], rd_on[64]; static uint64_t rd_terms[64];

/* most sums come up again and again, for a swap changes few of them: each is worked out once and remembered, by a number made of what it wants */
#define HASH 4194304
static uint64_t hkey[HASH]; static int8_t hval[HASH];
static int cached(int n, const uint8_t *want)
{
    uint64_t key = 1469598103934665603ULL + n;
    for (int c = 0; c < 1 << n; c++) key = (key ^ want[c]) * 1099511628211ULL;
    key |= 1;
    unsigned h = (key * 0x9E3779B97F4A7C15ULL) >> 42;
    while (hkey[h] && hkey[h] != key) h = (h + 1) % HASH;
    if (hkey[h]) return hval[h];
    static int used; if (++used > HASH / 2) {memset(hkey, 0, sizeof hkey); used = 0; h = (key * 0x9E3779B97F4A7C15ULL) >> 42;}
    hkey[h] = key;
    return hval[h] = shortest(n, want, 0);
}
/* the products of one bit of "FETCH: the instruction's first step". They only hang on that bit of each first step's number */
static int code_terms(int b)
{
    uint8_t want[256];
    for (int c = 0; c < 256; c++) want[c] = cs[c] < 0 ? 2 : num[cs[c]] >> b & 1;
    return cached(8, want);
}
static void f_terms(void)
{
    uint8_t want[256];
    for (int i = 0; i < 3; i++) {
        for (int c = 0; c < 256; c++) want[c] = cf[c] < 0 ? 2 : cf[c] >> i & 1;
        n_fd[i] = cached(8, want);
    }
}

static int below(int m, int n) {return (m & ~n) == 0;}

/* blocks that keep their codes: op A and op #n, the one with INM in it, NXA and NXD */
#define STAYS(c) ((c) < 0x10 || (c) == 0x58 || (c) == 0x70 || (c) == 0x78)

static double cost(int show)
{
    uint8_t want[256];
    static Cube cube[64];
    int total = 0;
    /* CTL */
    uint8_t under[64] = {0};                    /* numbers on the way from a step that does not write to 0 */
    int clash = 0;
    if (rule_b) for (int i = 0; i < NS; i++) if (!(LINE[i] >> WR & 1)) for (int m = 0; m < 64; m++) if (below(m, num[i])) under[m] = 1;
    for (int l = 0; l < 9; l++) {
        int n = l == PC_LD ? 7 : 6;
        for (int x = 0; x < 1 << n; x++) {
            int i = who[x & 63], t = x >> 6;
            if (i < 0) want[x] = l == WR && under[x & 63] ? 0 : 2;
            else if (i == I_RESET || i == I_WAKE) want[x] = l == ROM_OE || l == WR || l == RD || l == A_OE ? 0 : l == PC_LD ? 1 : 2;
            else want[x] = (LINE[i] >> l & 1) || (l == PC_LD && (LINE[i] >> PC_IF & 1) && t);
            if (l == WR && want[x] == 1 && under[x]) clash++;
        }
        int products = l == RD || (l == WR && (rule_b || show));        /* are they wanted themselves, and not only how many? */
        n_ctl[l] = products ? shortest(n, want, cube) : cached(n, want);
        total += n_ctl[l];
        if (products) for (int x = 0; x < 64; x++) {
            int on = 0;
            for (int k = 0; k < n_ctl[l]; k++) on |= (x & cube[k].care) == cube[k].value;
            (l == WR ? wr_on : rd_on)[x] = on;
            if (l == RD) {rd_terms[x] = 0; for (int k = 0; k < n_ctl[l]; k++) if ((x & cube[k].care) == cube[k].value) rd_terms[x] |= 1ULL << k;}
        }
        if (show && l == WR) {printf("  WR ="); for (int k = 0; k < n_ctl[l]; k++) {printf("%s", k ? " +" : ""); for (int b = 0; b < 6; b++) if (cube[k].care >> b & 1) printf(" %sS%d", cube[k].value >> b & 1 ? "" : "/", b);} puts("");}
    }
    /* SEQ: the next number */
    int F = num[I_FETCH];
    for (int b = 0; b < 6; b++) {
        int more = 0;
        for (int x = 0; x < 64; x++) {
            int i = who[x];
            if (i < 0) {want[x] = 2; continue;}
            if (i == I_FETCH) {want[x] = 0; continue;}
            int nz = num[THEN[i]] >> b & 1;
            want[x] = nz;
            if (THEN2[i] >= 0) {                    /* two ways, by the byte on the bus */
                int z = num[THEN2[i]] >> b & 1;
                if (z && !nz) more += 1;            /* "this step, and the byte is 0" */
                if (nz && !z) {want[x] = 0; more += 8;}     /* "this step, and D0 is 1" to "and D7 is 1" */
            }
            if (KNOCK[i]) {                         /* disp, or disp_irq if somebody asks */
                int go = num[I_disp] >> b & 1, irq = num[I_disp_irq] >> b & 1;
                if (irq && !go) more += 2;          /* a product for each line turns it on */
                if (go && !irq) {want[x] = 0; more += 2;}   /* on if F0 is 0; on if no line asks */
            }
        }
        n_code[b] = code_terms(b);
        n_s[b] = cached(6, want) + n_code[b] + more;
        total += n_s[b];
    }
    for (int f = 0; f < 3; f++) {
        for (int x = 0; x < 64; x++) {int i = who[x]; want[x] = i < 0 ? 2 : i == I_FETCH || FKIND[i] == 2 ? 0 : FKIND[i] == 1 ? 1 : 2;}
        n_hold[f] = cached(6, want);
        total += n_hold[f] + n_fd[f];
    }
    n_p5 = 1;                                   /* P5 is just D5 */
    total += n_p5;
    /* does every pin have room? */
    fits = 0;
    for (int l = 0; l < 9; l++) if (n_ctl[l] > CTL_ROOM[l]) fits += n_ctl[l] - CTL_ROOM[l];
    int a[6], room[6] = {16, 16, 14, 14, 12, 12};       /* any bit on any of SEQ's pins 16 to 21: the most products on the widest pin */
    memcpy(a, n_s, sizeof a);
    for (int i = 0; i < 6; i++) for (int j = i + 1; j < 6; j++) if (a[j] > a[i]) {int t = a[i]; a[i] = a[j]; a[j] = t;}
    for (int i = 0; i < 6; i++) if (a[i] > room[i]) fits += a[i] - room[i];
    for (int i = 0; i < 3; i++) if (n_fd[i] + n_hold[i] > F_ROOM[i]) fits += n_fd[i] + n_hold[i] - F_ROOM[i];
    if (n_p5 > P5_ROOM) fits += n_p5 - P5_ROOM;
    /* the bits that other chips look at, and the way out of a reset */
    wrong_bits = 0;
    for (int i = 0; i < NS; i++) {
        if ((LINE[i] >> PC_LD & 1) || (LINE[i] >> PC_IF & 1)) {
            wrong_bits += (num[i] >> OWN_PAGE & 1) != (i == I_jump_short || i == I_disp);
        }
        if (LINE[i] >> A_LD & 1) wrong_bits += (num[i] >> OPS & 1) != CELL[i];
    }
    if (__builtin_popcount(num[I_WAKE]) != 1) wrong_bits += 5;
    off_by = __builtin_popcount(num[I_disp] ^ num[I_disp_irq]); wrong_bits += off_by - 1;
    /* /RD between two steps: tools/steps.py, flickers() */
    flick = 0; bounces = 0;
    static uint64_t seen[64];
    memset(seen, 0, sizeof seen);
    for (int q = 0; q < 3 * NS + 256; q++) {    /* a step to the one after it; to its other way; to disp_irq; FETCH to a first step */
        int a, b;
        if (q < NS) {if (q == I_RESET || (q == I_WAKE && !rule_wake) || THEN[q] == -1) continue; a = num[q]; b = num[THEN[q]];}
        else if (q < 2 * NS) {if (THEN2[q - NS] < 0) continue; a = num[q - NS]; b = num[THEN2[q - NS]];}
        else if (q < 3 * NS) {if (!KNOCK[q - 2 * NS]) continue; a = num[q - 2 * NS]; b = num[I_disp_irq];}
        else {if (cs[q - 3 * NS] < 0) continue; a = F; b = num[cs[q - 3 * NS]];}
        if (seen[a] >> b & 1) continue;
        seen[a] |= 1ULL << b;
        if (rd_on[a] && rd_on[b]) {              /* both read: does one product hold it all the way? */
            uint64_t held = rd_terms[a] & rd_terms[b];
            for (int m = a ^ b; m; m = (m - 1) & (a ^ b)) held &= rd_terms[a ^ m];
            bounces += !held; continue;
        }
        if (rd_on[a] != rd_on[b]) {
            int d = a ^ b, bad = 0;
            for (int m = d; m && !bad; m = (m - 1) & d) {int x = a ^ m, d2 = x ^ b; if (rd_on[x] == rd_on[b]) for (int k = d2; k; k = (k - 1) & d2) if (rd_on[x ^ k] != rd_on[b]) {bad = 1; break;}}
            bounces += bad; continue;
        }
        int d = a ^ b, bad = 0;
        for (int m = d; m; m = (m - 1) & d) bad |= rd_on[a ^ m];
        flick += bad;
    }
    int way[2][2] = {{num[I_c_op], num[I_op_ram]}, {num[I_op_ram], F}};
    for (int w = 0; w < 2; w++) {
        int a = way[w][0], b = way[w][1], d = a ^ b, bad = 0;
        for (int m = d; ; m = (m - 1) & d) {    /* a ^ m: a mixture. From it, on towards b */
            int x = a ^ m, d2 = x ^ b;
            if (rd_on[x] == rd_on[b]) for (int k = d2; ; k = (k - 1) & d2) {if (rd_on[x ^ k] != rd_on[b]) bad = 1; if (!k) break;}
            if (!m) break;
        }
        flick += bad;
    }
    /* /WR at a reset */
    at_reset = at_reset_w = 0;
    if (rule_b || show) for (int i = 0; i < NS; i++) {
        int n = num[i], writes = LINE[i] >> WR & 1, bad = 0;
        for (int m = n; ; m = (m - 1) & n) {
            if (!writes && wr_on[m]) bad = 1;
            if (writes && wr_on[m]) for (int b = 0; b < 6; b++) if ((n & ~m) >> b & 1 && !wr_on[m | 1 << b]) bad = 1;   /* it was off above here: on again */
            if (!m) break;
        }
        if (writes) at_reset_w += bad; else at_reset += bad;
        if (show && bad && rule_b) printf("  at a reset, from %s (%d): %s\n", NAME[i], n, writes ? "/WR goes off and comes on again" : "/WR comes on");
    }
    /* a row of sixteen registers is easier to read in one piece */
    split = 0;
    for (int c = 0x80; c < 256; c += 16) split += cs[c] >= 0 && (from[c] ^ from[c + 8]) != 8;
    /* and an instruction that keeps its code is one less to learn again */
    moved = 0;
    for (int c = 0; c < 0x48; c += 8) moved += from[c] != c;
    for (int c = 0x80; c < 256; c += 8) moved += from[c] != c;
    double mv = moved * move_cost;
    for (int c = 0x48; c < 0x70; c++) mv += 0.1 * (from[c] != c);
    return mv + total + W_BOUNCE * bounces + W_SPLIT * split + 40.0 * fits + 100.0 * wrong_bits + 45.0 * flick + (rule_b ? 300.0 * (at_reset + clash) + 2.0 * at_reset_w : 0);
}

static void show(void)
{
    double c = cost(1);
    int t = 0;
    printf("  CTL:");
    for (int l = 0; l < 9; l++) {printf(" %s %d", LNAME[l], n_ctl[l]); t += n_ctl[l];}
    printf("  = %d\n  SEQ:", t); t = 0;
    for (int b = 0; b < 6; b++) {printf(" S%d %d", b, n_s[b]); t += n_s[b];}
    for (int i = 0; i < 3; i++) {printf(" F%d %d", i, n_fd[i] + n_hold[i]); t += n_fd[i] + n_hold[i];}
    printf("\n  of which for the codes:"); for (int b = 0; b < 6; b++) printf(" S%d %d", b, n_code[b]); printf("  F: %d %d %d codes, %d hold each", n_fd[0], n_fd[1], n_fd[2], n_hold[0]);
    printf(" P5 %d  = %d\n", n_p5, t + n_p5);
    printf("  products past a pin's room: %d.  /RD could flicker in %d changes.  bits with a second job wrong: %d. /RD twice: %d. split rows: %d. blocks moved: %d\n", fits, flick, wrong_bits, bounces, split, moved);
    printf("  at a reset: /WR comes on from %d steps that do not write; goes off and on again from %d that do\n", at_reset, at_reset_w);
    printf("  cost %.0f\n  numbers:", c);
    for (int i = 0; i < NS; i++) printf(" %s=%d", NAME[i], num[i]);
    puts("");
}

int main(int argc, char **argv)
{
    P3[0] = 1; for (int i = 1; i < 10; i++) P3[i] = P3[i - 1] * 3;
    for (int c = 0; c < 256; c++) {from[c] = c; cs[c] = CODE_STEP[c]; cf[c] = CODE_F[c];}
    f_terms();
    memset(who, -1, sizeof who);
    for (int i = 0; i < NS; i++) {num[i] = TODAY[i]; who[num[i]] = i;}
    if (argc > 1 && !strcmp(argv[1], "today")) {
        puts("the numbers in gal/steps.txt:"); show();
        return 0;
    }
    if (argc < 3) {puts("search today | search SEED TRIES [norule] [codes] [wake] [wb=COST] [mv=COST] [from=FILE] [t0=HEAT] [FILE]"); return 1;}
    srand(atoi(argv[1]));
    int tries = atoi(argv[2]);
    rule_b = 1;
    for (int i = 3; i < argc; i++) {if (!strcmp(argv[i], "norule")) rule_b = 0; if (!strcmp(argv[i], "wake")) rule_wake = 1; if (!strcmp(argv[i], "codes")) codes_move = 1; if (!strncmp(argv[i], "wb=", 3)) W_BOUNCE = atof(argv[i] + 3); if (!strncmp(argv[i], "mv=", 3)) move_cost = atof(argv[i] + 3); if (!strncmp(argv[i], "t0=", 3)) again = atof(argv[i] + 3);}
    double t0 = 4.0;
    for (int i = 3; i < argc; i++) if (!strncmp(argv[i], "from=", 5)) {     /* go on from numbers that an earlier run found, and not so hot */
        FILE *f = fopen(argv[i] + 5, "r"); char w[64]; int a, b;
        memset(who, -1, sizeof who);
        while (fscanf(f, "%63s %d", w, &a) == 2) {
            if (!strcmp(w, "code")) {if (fscanf(f, "%d", &b) != 1) break; from[a] = b; cs[a] = CODE_STEP[b]; cf[a] = CODE_F[b];}
            else for (int k = 0; k < NS; k++) if (!strcmp(w, NAME[k])) {num[k] = a; who[a] = k;}
        }
        fclose(f); f_terms(); t0 = again;
    }
    double e = cost(0), best = e;
    int keep[NS], keepfrom[256]; memcpy(keep, num, sizeof keep); memcpy(keepfrom, from, sizeof keepfrom);
    for (int it = 0; it < tries; it++) {
        double T = t0 * pow(0.02, (double)it / tries);
        if (codes_move && rand() % 4 == 0) {     /* two instructions change places: two blocks of eight codes, or two single codes */
            int n = 8, x, y;
            if (rand() % 2) {                    /* two blocks. Below $70: any two. From $80: two with the same bit 3, so v stays v and i stays i */
                x = rand() % 32 * 8; y = rand() % 32 * 8;
                if (x == y || STAYS(x) || STAYS(y) || (x < 0x80) != (y < 0x80) || (x >= 0x80 && ((x ^ y) & 8))) continue;
            } else if (rand() % 3 == 0) {n = 16; x = 0x80 + rand() % 8 * 16; y = 0x80 + rand() % 8 * 16; if (x == y) continue;
            } else {                             /* two codes that are not of a block: in the table they stand from $48 on */
                n = 1; x = rand() % 0x70; y = rand() % 0x70;
                if (x == y || x == 0x5A || y == 0x5A || from[x] < 0x48 || from[y] < 0x48) continue;
            }
#define SWAPC for (int k = 0; k < n; k++) {int t; t = cs[x + k]; cs[x + k] = cs[y + k]; cs[y + k] = t; t = cf[x + k]; cf[x + k] = cf[y + k]; cf[y + k] = t; t = from[x + k]; from[x + k] = from[y + k]; from[y + k] = t;}
            SWAPC; f_terms();
            double v = cost(0);
            if (v <= e || rand() / (RAND_MAX + 1.0) < exp((e - v) / T)) e = v; else {SWAPC; f_terms();}
            if (e < best) {best = e; memcpy(keep, num, sizeof keep); memcpy(keepfrom, from, sizeof keepfrom);}
            continue;
        }
        int a = 1 + rand() % 63, b = 1 + rand() % 63, x = who[a], y = who[b];
        if (a == b || (x < 0 && y < 0)) continue;
        who[a] = y; who[b] = x; if (x >= 0) num[x] = b; if (y >= 0) num[y] = a;
        double v = cost(0);
        if (v <= e || rand() / (RAND_MAX + 1.0) < exp((e - v) / T)) e = v;
        else {who[a] = x; who[b] = y; if (x >= 0) num[x] = a; if (y >= 0) num[y] = b;}
        if (e < best) {best = e; memcpy(keep, num, sizeof keep); memcpy(keepfrom, from, sizeof keepfrom);}
    }
    for (int c = 0; c < 256; c++) {from[c] = keepfrom[c]; cs[c] = CODE_STEP[from[c]]; cf[c] = CODE_F[from[c]];}
    f_terms();
    memcpy(num, keep, sizeof num);
    memset(who, -1, sizeof who);
    for (int i = 0; i < NS; i++) who[num[i]] = i;
    printf("seed %s, %d tries%s:\n", argv[1], tries, rule_b ? "" : ", without the rule for a reset");
    show();
    for (int i = 3; i < argc; i++) if (strcmp(argv[i], "norule") && strcmp(argv[i], "wake") && strcmp(argv[i], "codes") && strncmp(argv[i], "from=", 5) && strncmp(argv[i], "wb=", 3) && strncmp(argv[i], "mv=", 3) && strncmp(argv[i], "t0=", 3)) {
        FILE *f = fopen(argv[i], "w");
        for (int k = 0; k < NS; k++) fprintf(f, "%s %d\n", NAME[k], num[k]);
        for (int c = 0; c < 256; c++) if (from[c] != c) fprintf(f, "code %d %d\n", c, from[c]);      /* code c does what code from[c] does in the table */
        fclose(f);
    }
    return 0;
}
