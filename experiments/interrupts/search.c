/* Can the steps have new numbers that keep /WR quiet at a reset? A trial for notes/hardware-study-3.md, fault 1.

   cc -O2 -o search search.c -lm
   ./search today            count today's numbers the way tools/steps.py does, and show what the rules say of them
   ./search SEED TRIES       look for numbers under the new rule. Add "free" to let any pin of SEQ have any bit,
                             "norule" to look without the new rule (next/ uses that: a table with steps more),
                             "stay" to leave every step that has a number today where it is,
                             "wake" to ask of WAKE to FETCH what is asked of every other change of step: no mixture turns /RD on
                             (tools/steps.py does not ask it, and today's numbers keep it anyway), and a file's name for what is found

   The steps, their lines and what follows each come from gal/steps.txt by way of dump.py (table.h). The sums of
   products are found the way tools/steps.py finds them (shortest() there), so the counts are the same.

   THE NEW RULE. /RST clears SEQ's six bits at any moment, and they do not all fall at once. So on the way from a
   step's number to 0, CTL sees that number with some of its 1s gone: any of them, in any order. The rule:

     from a step that does not write    no such number may turn /WR on
     from a step that writes            /WR may go off once, and then stays off

   Numbers that no step has are free today ("either will do"). Under the rule, a free number that lies on such a
   way must give /WR off, and that is told to the sum of products for WR.

   block and FETCH: today block's number has no 1 that FETCH has not, so that "the byte was 0: back to FETCH" needs
   only to turn bits on. Under the rule block (a step that writes) may not lie under FETCH (one that does not). So
   here a bit that block has and FETCH has not is kept on by eight products, "block, and D0 is 1" to "and D7 is 1".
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
static const int S_ROOM[6] = {12, 14, 16, 16, 14, 12};                 /* S0-S5: pins 21 20 19 18 17 16 */
static const int F_ROOM[3] = {8, 10, 10}, P5_ROOM = 8;                 /* F0 F1 F2: pins 14 15 22. P5: pin 23 */
#define SHORT 1
#define OPS 0

typedef struct {int care, value;} Cube;
static int P3[10];

/* want[x]: 1, 0, or 2 for "either will do". n names, the first being bit 0. Gives how many products, and the products. */
static int shortest(int n, const uint8_t *want, Cube *out)
{
    static int8_t good[6561];
    static int care_[9][6561], value_[9][6561];
    static char made[9];
    static int prime[6561], chosen[256];
    int N = P3[n], W = 1 << n, *care = care_[n], *value = value_[n];
    if (!made[n]) {
        made[n] = 1;
        for (int c = 0; c < N; c++) {           /* a product as a number in base 3: 0 the name is 0, 1 it is 1, 2 it is not there */
            int m = 0, v = 0, t = c;
            for (int i = 0; i < n; i++, t /= 3) if (t % 3 < 2) {m |= 1 << i; if (t % 3) v |= 1 << i;}
            care[c] = m; value[c] = v;
        }
    }
    for (int c = 0; c < N; c++) {               /* good: it covers no 0 */
        if (care[c] == W - 1) {good[c] = want[value[c]] != 0; continue;}
        int t = c, p = 1;
        while (t % 3 != 2) {t /= 3; p *= 3;}
        good[c] = good[c - p] && good[c - 2 * p];
    }
    int np = 0;
    for (int c = 0; c < N; c++) if (good[c]) {  /* prime: good, and no wider one is */
        int t = c, p = 1, widest = 1;
        for (int i = 0; i < n; i++, p *= 3, t /= 3) if (t % 3 < 2 && good[c + (2 - t % 3) * p]) {widest = 0; break;}
        if (widest) prime[np++] = c;
    }
    uint8_t left[256]; int nleft = 0, nc = 0, reach[256], one[256];
    for (int x = 0; x < W; x++) {left[x] = want[x] == 1; nleft += left[x]; reach[x] = 0;}
#define COVERS(c, x) (((x) & care[c]) == value[c])
    for (int i = 0; i < np; i++) for (int x = 0; x < W; x++) if (left[x] && COVERS(prime[i], x)) {reach[x]++; one[x] = prime[i];}
    for (int x = 0; x < W; x++) if (want[x] == 1 && reach[x] == 1) {     /* a 1 that only one product reaches */
        int have = 0;
        for (int i = 0; i < nc; i++) have |= chosen[i] == one[x];
        if (!have) chosen[nc++] = one[x];
    }
    for (int i = 0; i < nc; i++) for (int x = 0; x < W; x++) if (left[x] && COVERS(chosen[i], x)) {left[x] = 0; nleft--;}
    while (nleft) {                             /* then the one that reaches the most, the widest of those */
        int best = -1, bg = -1, bl = 0;
        for (int i = 0; i < np; i++) {
            int g = 0, c = prime[i], l = __builtin_popcount(care[c]);
            for (int x = 0; x < W; x++) g += left[x] && COVERS(c, x);
            if (g > bg || (g == bg && (l < bl || (l == bl && (care[c] < care[best] || (care[c] == care[best] && value[c] < value[best])))))) {best = c; bg = g; bl = l;}
        }
        chosen[nc++] = best;
        for (int x = 0; x < W; x++) if (left[x] && COVERS(best, x)) {left[x] = 0; nleft--;}
    }
    for (int i = 0; i < nc; ) {                 /* one of the early ones may not be needed any more */
        int needed = 0;
        for (int x = 0; x < W && !needed; x++) if (want[x] == 1 && COVERS(chosen[i], x)) {
            int other = 0;
            for (int j = 0; j < nc; j++) other |= j != i && COVERS(chosen[j], x);
            needed = !other;
        }
        if (needed) i++; else {memmove(chosen + i, chosen + i + 1, (nc - i - 1) * sizeof *chosen); nc--;}
    }
    if (out) for (int i = 0; i < nc; i++) out[i] = (Cube){care[chosen[i]], value[chosen[i]]};
    return nc;
}

static int num[NS], who[64];                    /* a step's number, and back (-1: no step has it) */
static int rule_b, free_pins, lines_ = 2, off_by;
static int n_ctl[9], n_s[6], n_sd[6], n_blk[6], n_hold[3], n_fd[3], n_p5;
static int flick, at_reset, at_reset_w, fits, wrong_bits, rule_wake;
static uint8_t wr_on[64], rd_on[64];

/* the products of one bit of "FETCH: the instruction's first step". They only hang on that bit of each first step's number */
static int entry_list[NS], n_entry, entry_of[NS];
#define HASH 262144
static uint64_t hkey[HASH]; static int8_t hval[HASH];
static int code_terms(int b)
{
    uint64_t key = 1ULL << 63;
    for (int i = 0; i < n_entry; i++) if (num[entry_list[i]] >> b & 1) key |= 1ULL << i;
    unsigned h = (key * 0x9E3779B97F4A7C15ULL) >> 46;
    while (hkey[h] && hkey[h] != key) h = (h + 1) % HASH;
    if (hkey[h]) return hval[h];
    uint8_t want[256];
    for (int c = 0; c < 256; c++) want[c] = CODE_STEP[c] < 0 ? 2 : num[CODE_STEP[c]] >> b & 1;
    hkey[h] = key;
    return hval[h] = shortest(8, want, 0);
}

static int below(int m, int n) {return (m & ~n) == 0;}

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
        n_ctl[l] = shortest(n, want, cube);
        total += n_ctl[l];
        if (l == WR || l == RD) for (int x = 0; x < 64; x++) {
            int on = 0;
            for (int k = 0; k < n_ctl[l]; k++) on |= (x & cube[k].care) == cube[k].value;
            (l == WR ? wr_on : rd_on)[x] = on;
        }
        if (show && l == WR) {printf("  WR ="); for (int k = 0; k < n_ctl[l]; k++) {printf("%s", k ? " +" : ""); for (int b = 0; b < 6; b++) if (cube[k].care >> b & 1) printf(" %sS%d", cube[k].value >> b & 1 ? "" : "/", b);} puts("");}
    }
    /* SEQ: the next number */
    int F = num[I_FETCH], B = num[I_block];
    for (int b = 0; b < 6; b++) {
        for (int x = 0; x < 64; x++) {
            int i = who[x];
            want[x] = i < 0 ? 2 : i == I_FETCH ? 0 : i == I_block ? (B >> b & 1) && (F >> b & 1) : num[THEN[i]] >> b & 1;
        }
        /* DISP looks at /IRQ (and INTR) as it leaves disp_page. disp_irq has to be one bit from disp_low */
        int L = num[I_disp_low] >> b & 1, Q = num[I_disp_irq] >> b & 1, more = 0;
        if (Q && !L) more = lines_;                                 /* a product for each line turns it on */
        if (L && !Q) want[num[I_disp_page]] = 0, more = 2;          /* on if F0 is 0; on if no line asks */
        n_s[b] = shortest(6, want, 0) + more;
        n_sd[b] = code_terms(b);
        n_blk[b] = (F >> b & 1) && !(B >> b & 1) ? 1 : (B >> b & 1) && !(F >> b & 1) ? 8 : 0;
        total += n_s[b] + n_sd[b] + n_blk[b];
    }
    static const int *FKIND[3] = {FKIND0, FKIND1, FKIND2};
    for (int f = 0; f < 3; f++) {
        for (int x = 0; x < 64; x++) {int i = who[x]; want[x] = i < 0 ? 2 : i == I_FETCH || FKIND[f][i] == 2 ? 0 : FKIND[f][i] == 1 ? 1 : 2;}
        n_hold[f] = shortest(6, want, 0);
        total += n_hold[f] + n_fd[f] + F_SET[f];
    }
    for (int x = 0; x < 64; x++) want[x] = 2;
    want[num[I_jump_page]] = want[num[I_call_to_page]] = want[num[I_ret_page]] = 1; want[num[I_disp_page]] = 0;
    n_p5 = shortest(6, want, 0);
    total += n_p5;
    /* does every pin have room? */
    fits = 0;
    for (int l = 0; l < 9; l++) if (n_ctl[l] > CTL_ROOM[l]) fits += n_ctl[l] - CTL_ROOM[l];
    int s[6];
    for (int b = 0; b < 6; b++) s[b] = n_s[b] + n_sd[b] + n_blk[b];
    if (!free_pins) {for (int b = 0; b < 6; b++) if (s[b] > S_ROOM[b]) fits += s[b] - S_ROOM[b];}
    else {              /* any bit on any of the six pins: the most products on the widest pin */
        int a[6], room[6] = {16, 16, 14, 14, 12, 12};
        memcpy(a, s, sizeof a);
        for (int i = 0; i < 6; i++) for (int j = i + 1; j < 6; j++) if (a[j] > a[i]) {int t = a[i]; a[i] = a[j]; a[j] = t;}
        for (int i = 0; i < 6; i++) if (a[i] > room[i]) fits += a[i] - room[i];
    }
    for (int i = 0; i < 3; i++) if (n_fd[i] + n_hold[i] + F_SET[i] > F_ROOM[i]) fits += n_fd[i] + n_hold[i] + F_SET[i] - F_ROOM[i];
    if (n_p5 > P5_ROOM) fits += n_p5 - P5_ROOM;
    /* the bits that other chips look at, and the way out of a reset */
    wrong_bits = 0;
    for (int i = 0; i < NS; i++) {
        if ((LINE[i] >> PC_LD & 1) || (LINE[i] >> PC_IF & 1)) wrong_bits += (num[i] >> SHORT & 1) != (i == I_jump_short);
        if (LINE[i] >> A_LD & 1) wrong_bits += (num[i] >> OPS & 1) != CELL[i];
    }
    if (__builtin_popcount(num[I_WAKE]) != 1) wrong_bits += 5;
    off_by = __builtin_popcount(num[I_disp_low] ^ num[I_disp_irq]); wrong_bits += off_by - 1;
    /* /RD between two steps: tools/steps.py, flickers() */
    flick = 0;
    static uint64_t seen[64];
    memset(seen, 0, sizeof seen);
    for (int q = 0; q < NS + 256; q++) {
        int a, b;
        if (q < NS) {if (q == I_RESET || (q == I_WAKE && !rule_wake) || THEN[q] == -1) continue; a = num[q]; b = num[THEN[q] == -2 ? I_block : THEN[q]];}
        else {if (CODE_STEP[q - NS] < 0) continue; a = F; b = num[CODE_STEP[q - NS]];}
        if (seen[a] >> b & 1) continue;
        seen[a] |= 1ULL << b;
        if (rd_on[a] || rd_on[b]) continue;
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
    for (int i = 0; i < NS; i++) {
        int n = num[i], writes = LINE[i] >> WR & 1, bad = 0;
        for (int m = n; ; m = (m - 1) & n) {
            if (!writes && wr_on[m]) bad = 1;
            if (writes && wr_on[m]) for (int b = 0; b < 6; b++) if ((n & ~m) >> b & 1 && !wr_on[m | 1 << b]) bad = 1;   /* it was off above here: on again */
            if (!m) break;
        }
        if (writes) at_reset_w += bad; else at_reset += bad;
        if (show && bad) printf("  at a reset, from %s (%d): %s\n", NAME[i], n, writes ? "/WR goes off and comes on again" : "/WR comes on");
    }
    return total + 40.0 * fits + 100.0 * wrong_bits + 30.0 * flick + (rule_b ? 300.0 * (at_reset + clash) + 2.0 * at_reset_w : 0);
}

static void show(void)
{
    double c = cost(1);
    int t = 0;
    printf("  CTL:");
    for (int l = 0; l < 9; l++) {printf(" %s %d", LNAME[l], n_ctl[l]); t += n_ctl[l];}
    printf("  = %d\n  SEQ:", t); t = 0;
    for (int b = 0; b < 6; b++) {int s = n_s[b] + n_sd[b] + n_blk[b]; printf(" S%d %d", b, s); t += s;}
    for (int i = 0; i < 3; i++) {printf(" F%d %d", i, n_fd[i] + n_hold[i] + F_SET[i]); t += n_fd[i] + n_hold[i] + F_SET[i];}
    printf(" P5 %d  = %d\n", n_p5, t + n_p5);
    printf("  products past a pin's room: %d.  /RD could flicker in %d changes.  bits with a second job wrong: %d\n", fits, flick, wrong_bits);
    printf("  at a reset: /WR comes on from %d steps that do not write; goes off and on again from %d that do\n", at_reset, at_reset_w);
    printf("  cost %.0f\n  numbers:", c);
    for (int i = 0; i < NS; i++) printf(" %s=%d", NAME[i], num[i]);
    puts("");
}

int main(int argc, char **argv)
{
    P3[0] = 1; for (int i = 1; i < 10; i++) P3[i] = P3[i - 1] * 3;
    memset(entry_of, -1, sizeof entry_of);
    for (int c = 0; c < 256; c++) if (CODE_STEP[c] >= 0 && entry_of[CODE_STEP[c]] < 0) {entry_of[CODE_STEP[c]] = n_entry; entry_list[n_entry++] = CODE_STEP[c];}
    for (int i = 0; i < 3; i++) {
        uint8_t want[256];
        for (int c = 0; c < 256; c++) want[c] = CODE_F[c] < 0 ? 2 : CODE_F[c] >> i & 1;
        n_fd[i] = shortest(8, want, 0);
    }
    memset(who, -1, sizeof who);
    for (int i = 0; i < NS; i++) {num[i] = TODAY[i]; who[num[i]] = i;}
    if (argc > 1 && !strcmp(argv[1], "today")) {
        puts("today's numbers, by today's rules:"); show();
        rule_b = 1; puts("today's numbers, with the new rule told to WR:"); show();
        return 0;
    }
    if (argc < 3) {puts("search today | search SEED TRIES [free] [norule] [stay] [wake] [FILE]"); return 1;}
    srand(atoi(argv[1]));
    int tries = atoi(argv[2]);
    int stay = 0;
    rule_b = 1;
    for (int i = 3; i < argc; i++) {if (!strcmp(argv[i], "free")) free_pins = 1; if (!strcmp(argv[i], "norule")) rule_b = 0; if (!strcmp(argv[i], "stay")) stay = 1; if (!strcmp(argv[i], "wake")) rule_wake = 1; if (!strcmp(argv[i], "one")) lines_ = 1;}
    static char old[64];                        /* the numbers that the steps of today have */
    for (int i = 0; i < NS; i++) if (i < N_OLD) old[num[i]] = 1;
    double e = cost(0), best = e;
    int keep[NS]; memcpy(keep, num, sizeof keep);
    for (int it = 0; it < tries; it++) {
        double T = 4.0 * pow(0.02, (double)it / tries);
        int a = 1 + rand() % 63, b = 1 + rand() % 63, x = who[a], y = who[b];
        if (a == b || (x < 0 && y < 0)) continue;
        if (stay && (old[a] || old[b])) continue;
        who[a] = y; who[b] = x; if (x >= 0) num[x] = b; if (y >= 0) num[y] = a;
        double v = cost(0);
        if (v <= e || rand() / (RAND_MAX + 1.0) < exp((e - v) / T)) e = v;
        else {who[a] = x; who[b] = y; if (x >= 0) num[x] = a; if (y >= 0) num[y] = b;}
        if (e < best) {best = e; memcpy(keep, num, sizeof keep);}
    }
    memcpy(num, keep, sizeof num);
    memset(who, -1, sizeof who);
    for (int i = 0; i < NS; i++) who[num[i]] = i;
    printf("seed %s, %d tries%s%s%s:\n", argv[1], tries, free_pins ? ", any bit on any pin of SEQ" : "", rule_b ? "" : ", without the rule for a reset", stay ? ", the steps of today keep their numbers" : "");
    show();
    for (int i = 3; i < argc; i++) if (strcmp(argv[i], "free") && strcmp(argv[i], "norule") && strcmp(argv[i], "stay") && strcmp(argv[i], "wake") && strcmp(argv[i], "one")) {
        FILE *f = fopen(argv[i], "w");
        for (int k = 0; k < NS; k++) fprintf(f, "%s %d\n", NAME[k], num[k]);
        fclose(f);
    }
    return 0;
}
