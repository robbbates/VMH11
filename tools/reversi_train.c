/* Where the numbers in Reversi's ROM come from: this plays Reversi against itself, and learns what each row of squares is
   worth from how the games end. No game of anybody else is used, and nothing is known at the start but the rules and a rough
   guess: corners are good, and so is it to have many moves.

   cc -O3 -march=native -ffast-math -o build/reversi_train tools/reversi_train.c -lm

   build/reversi_train play GAMES SEED DEPTH OUT [WEIGHTS]     games against itself. Each position goes to OUT, with how its game ended
   build/reversi_train fit OUT ROUNDS FILE ...                 the weights that fit those positions best

   Then:  python3 tools/build_reversi.py rows OUT

   THE IDEA. A position is worth the sum of its 38 rows, and a row's worth is looked up by what stands on it. So there are 7,431
   numbers to find (a row from its other end is worth the same, and with the colours changed the opposite). Take a position whose
   game ended 12 discs ahead for X. The numbers say 8. So each of the 38 that were added was a little too small: raise each
   by a very small part of the 4 that are missing. Do that for some millions of positions, a few times round. That is all of it.

   Then play new games with the new numbers. They are better games, so what they say is more worth knowing. The tables in the ROM
   came out of four such rounds, and a fifth brought nothing more:

     1  play  20000 at depth 2, without weights          -> fit: beats the guess 9 games of 10
     2  play  36000 at depth 3, with those               -> 108 Elo more
     3  play 100000 at depth 3, with those               -> 60 more
     4  play 100000 at depth 4, with those, and fit to the games of 3 and 4 together   -> some 40 more
     5  play 150000 at depth 4: the same strength, or a little less

   (The first three rounds were fitted with a step seven times as large. This program has only the last one's.) */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* ---- the board: row and column are the digits of a square's number, as in the ROM. Around it is a border */
enum { EMPTY, X, O, BORDER = 4 };
typedef struct { uint8_t at[256]; int count[3]; } Board;
static const int WAYS[8] = { -17, -16, -15, -1, 1, 15, 16, 17 };

static void start(Board *b) {
    memset(b->at, BORDER, 256);
    for (int r = 1; r <= 8; r++) for (int c = 1; c <= 8; c++) b->at[16 * r + c] = EMPTY;
    b->at[0x44] = b->at[0x55] = O;
    b->at[0x45] = b->at[0x54] = X;
    b->count[X] = b->count[O] = 2; b->count[EMPTY] = 60;
}
static int turned(const Board *b, int s, int me, uint8_t *list) {       /* the discs that a move turns */
    int n = 0;
    for (int w = 0; w < 8; w++) {
        int at = s + WAYS[w], before = n;
        while (b->at[at] == 3 - me) { list[n++] = at; at += WAYS[w]; }
        if (b->at[at] != me) n = before;
    }
    return n;
}
static int can_move(const Board *b, int me) {
    uint8_t list[32];
    for (int s = 0x11; s <= 0x88; s++) if (!b->at[s] && turned(b, s, me, list)) return 1;
    return 0;
}

/* ---- the 38 rows. Ten kinds: the edges, the rows beside them, the two in the middle, and the slanted ones by their length.
   What stands on a row is a number in base 3, with 0 for an empty square, 1 for X and 2 for O */
#define KINDS 10
#define MOST 6561                       /* 3 to the 8th */
static const int THREE[9] = { 1, 3, 9, 27, 81, 243, 729, 2187, 6561 };
static struct { int kind, squares, square[8]; } rows[38];
static int nrows;
static struct { int row, place; } through[256][4];                      /* the rows through a square */
static int nthrough[256];

static void row(int s, int way, int squares, int kind) {
    rows[nrows].kind = kind; rows[nrows].squares = squares;
    for (int i = 0; i < squares; i++) {
        int at = s + way * i;
        rows[nrows].square[i] = at;
        through[at][nthrough[at]].row = nrows;
        through[at][nthrough[at]++].place = i;
    }
    nrows++;
}
static void all_rows(void) {
    for (int r = 1; r <= 8; r++) row(16 * r + 1, 1, 8, r <= 4 ? r - 1 : 8 - r);
    for (int c = 1; c <= 8; c++) row(16 + c, 16, 8, c <= 4 ? c - 1 : 8 - c);
    for (int k = -5; k <= 5; k++) row(16 * (k < 0 ? 1 - k : 1) + (k < 0 ? 1 : 1 + k), 17, 8 - abs(k), 4 + abs(k));
    for (int k = -5; k <= 5; k++) row(16 * (k < 0 ? 1 - k : 1) + (k < 0 ? 8 : 8 - k), 15, 8 - abs(k), 4 + abs(k));
}
static float weight[KINDS][MOST];                                       /* in discs, for X */
static int have_weights;

/* ---- play */
static uint32_t state;
static uint32_t chance(void) { state ^= state << 13; state ^= state >> 17; state ^= state << 5; return state; }
static int now[38];                                                     /* what stands on each row */
static const int GUESS[8][8] = {
    { 30, -8, 4, 3, 3, 4, -8, 30 }, { -8, -15, -1, -1, -1, -1, -15, -8 }, { 4, -1, 1, 0, 0, 1, -1, 4 }, { 3, -1, 0, 0, 0, 0, -1, 3 },
    { 3, -1, 0, 0, 0, 0, -1, 3 }, { 4, -1, 1, 0, 0, 1, -1, 4 }, { -8, -15, -1, -1, -1, -1, -15, -8 }, { 30, -8, 4, 3, 3, 4, -8, 30 } };
static const int LIKELY[8][8] = {                                       /* which squares to try first */
    { 0, 7, 2, 3, 3, 2, 7, 0 }, { 7, 9, 5, 5, 5, 5, 9, 7 }, { 2, 5, 2, 4, 4, 2, 5, 2 }, { 3, 5, 4, 4, 4, 4, 5, 3 },
    { 3, 5, 4, 4, 4, 4, 5, 3 }, { 2, 5, 2, 4, 4, 2, 5, 2 }, { 7, 9, 5, 5, 5, 5, 9, 7 }, { 0, 7, 2, 3, 3, 2, 7, 0 } };
static int order[60];

static void look(const Board *b) {
    for (int i = 0; i < nrows; i++) {
        now[i] = 0;
        for (int j = rows[i].squares; j--;) now[i] = now[i] * 3 + b->at[rows[i].square[j]];
    }
}
static void change(int s, int by) { for (int i = 0; i < nthrough[s]; i++) now[through[s][i].row] += by * THREE[through[s][i].place]; }
static float worth(const Board *b, int me) {
    float sum = 0;
    if (have_weights) for (int i = 0; i < nrows; i++) sum += weight[rows[i].kind][now[i]];
    else {
        uint8_t list[32];
        for (int s = 0x11; s <= 0x88; s++) {
            if (b->at[s] == X) sum += GUESS[s / 16 - 1][s % 16 - 1];
            if (b->at[s] == O) sum -= GUESS[s / 16 - 1][s % 16 - 1];
            if (!b->at[s]) sum += 2 * !!turned(b, s, X, list) - 2 * !!turned(b, s, O, list);
        }
    }
    return me == X ? sum : -sum;
}
static float search(Board *b, int me, int depth, float alpha, float beta, int passed, int to_the_end) {
    uint8_t list[32];
    int any = 0;
    if (!to_the_end && depth <= 0) return worth(b, me);
    for (int k = 0; k < 60; k++) {
        int s = order[k], n = b->at[s] ? 0 : turned(b, s, me, list);
        if (!n) continue;
        any = 1;
        b->at[s] = me;
        for (int i = 0; i < n; i++) b->at[list[i]] = me;
        b->count[me] += n + 1; b->count[3 - me] -= n; b->count[EMPTY]--;
        if (!to_the_end) { change(s, me); for (int i = 0; i < n; i++) change(list[i], me == X ? -1 : 1); }
        float v = -search(b, 3 - me, depth - 1, -beta, -alpha, 0, to_the_end);
        if (!to_the_end) { change(s, -me); for (int i = 0; i < n; i++) change(list[i], me == X ? 1 : -1); }
        b->at[s] = EMPTY;
        for (int i = 0; i < n; i++) b->at[list[i]] = 3 - me;
        b->count[me] -= n + 1; b->count[3 - me] += n; b->count[EMPTY]++;
        if (v > alpha) alpha = v;
        if (alpha >= beta) break;
    }
    if (any) return alpha;
    if (passed) return b->count[me] - b->count[3 - me];
    return -search(b, 3 - me, depth, -beta, -alpha, 1, to_the_end);
}
/* A game begins with 8 to 21 moves at random, so that no two are alike. Then the best move that the search finds, and now and then one
   at random. The last ten squares are played without a mistake. A position goes to the file as 64 squares, how many discs X
   had more in the end, and whose turn it was */
static void play(int games, int seed, int depth, const char *out) {
    FILE *f = fopen(out, "wb");
    int n = 0;
    state = seed * 7919 + 1;
    for (int p = 0; p < 10; p++) for (int r = 0; r < 8; r++) for (int c = 0; c < 8; c++)
        if (LIKELY[r][c] == p && !(r >= 3 && r <= 4 && c >= 3 && c <= 4)) order[n++] = 0x11 + 16 * r + c;
    while (games--) {
        static Board kept[64]; static int side[64];
        Board b;
        int me = X, moves = 0, nkept = 0, at_random = 8 + chance() % 14;
        start(&b);
        for (;; moves++) {
            uint8_t list[32]; int may[40], nmay = 0, best = 0;
            float most = -1e9;
            if (!can_move(&b, me)) { me = 3 - me; if (!can_move(&b, me)) break; }
            for (int k = 0; k < 60; k++) if (!b.at[order[k]] && turned(&b, order[k], me, list)) may[nmay++] = order[k];
            if ((moves < at_random || chance() % 30 == 0) && b.count[EMPTY] > 10) best = may[chance() % nmay];
            else for (int i = 0; i < nmay; i++) {
                Board after = b;
                int k = turned(&b, may[i], me, list), end = b.count[EMPTY] <= 10;
                after.at[may[i]] = me;
                for (int j = 0; j < k; j++) after.at[list[j]] = me;
                after.count[me] += k + 1; after.count[3 - me] -= k; after.count[EMPTY]--;
                if (!end) look(&after);
                float v = -search(&after, 3 - me, depth - 1, -1e9, -most, 0, end);
                if (!end) v += chance() % 100 * 0.002f;                 /* (of two that are as good, not always the same) */
                if (v > most) { most = v; best = may[i]; }
            }
            int k = turned(&b, best, me, list);
            b.at[best] = me;
            for (int j = 0; j < k; j++) b.at[list[j]] = me;
            b.count[me] += k + 1; b.count[3 - me] -= k; b.count[EMPTY]--;
            me = 3 - me;
            if (moves >= 8) { side[nkept] = me; kept[nkept++] = b; }
        }
        int ahead = b.count[X] - b.count[O];
        ahead += ahead > 0 ? b.count[EMPTY] : ahead < 0 ? -b.count[EMPTY] : 0;
        for (int i = 0; i < nkept; i++) if (kept[i].count[EMPTY] >= 6) {
            int8_t line[66];
            for (int a = 0; a < 64; a++) line[a] = kept[i].at[0x11 + 16 * (a / 8) + a % 8];
            line[64] = ahead; line[65] = side[i];
            fwrite(line, 66, 1, f);
        }
    }
    fclose(f);
}

/* ---- fit */
static void fit(const char *out, int rounds, char **files, int nfiles) {
    static int first[KINDS][MOST]; static float sign[KINDS][MOST], often[KINDS][MOST];
    int8_t *all = 0;
    long n = 0;
    for (int i = 0; i < nfiles; i++) {
        FILE *f = fopen(files[i], "rb");
        fseek(f, 0, SEEK_END); long more = ftell(f) / 66; rewind(f);
        all = realloc(all, (n + more) * 66);
        n += fread(all + n * 66, 66, more, f);
        fclose(f);
    }
    /* of the four patterns that are worth the same, or the opposite, only the first has a number of its own */
    for (int k = 0; k < KINDS; k++) {
        int squares = k < 4 ? 8 : 12 - k;
        for (int x = 0; x < THREE[squares]; x++) {
            int back = 0, other = 0, other_back = 0;
            for (int i = 0, y = x; i < squares; i++, y /= 3) {
                int d = y % 3, e = d ? 3 - d : 0;
                back = back * 3 + d; other += THREE[i] * e; other_back = other_back * 3 + e;
            }
            int a = x < back ? x : back, b = other < other_back ? other : other_back;
            first[k][x] = a < b ? a : b;
            sign[k][x] = a < b ? 1 : a > b ? -1 : 0;                    /* (0: it is its own opposite, so it is worth nothing) */
        }
    }
    int *at = malloc(n * nrows * sizeof *at);
    for (long i = 0; i < n; i++) for (int l = 0; l < nrows; l++) {
        int x = 0;
        for (int j = rows[l].squares; j--;) { int s = rows[l].square[j]; x = x * 3 + all[i * 66 + (s / 16 - 1) * 8 + s % 16 - 1]; }
        at[i * nrows + l] = x;
        often[rows[l].kind][first[rows[l].kind][x]]++;
    }
    float tempo = 0;                                                    /* what it is worth to be the one to move. The ROM does without: it changes nothing between two moves */
    for (int e = 0; e < rounds; e++) {
        float step = 0.0006f * (e < rounds / 2 ? 1 : e < rounds * 3 / 4 ? 0.4 : 0.12);
        double off = 0;
        for (long z = 0; z < n; z++) {
            long i = (z * 245489 + e * 1237) % n;                       /* (all of them, but not one game after the other) */
            int side = all[i * 66 + 65] == X ? 1 : -1, *x = at + i * nrows;
            float goal = all[i * 66 + 64], sum = side * tempo;
            goal = goal > 40 ? 40 : goal < -40 ? -40 : goal;            /* a rout says less than it seems to */
            for (int l = 0; l < nrows; l++) { int k = rows[l].kind; sum += sign[k][x[l]] * weight[k][first[k][x[l]]]; }
            float missing = goal - sum;
            off += missing * missing;
            tempo += step * missing * side * 0.1f;
            for (int l = 0; l < nrows; l++) { int k = rows[l].kind; weight[k][first[k][x[l]]] += step * missing * sign[k][x[l]]; }
        }
        fprintf(stderr, "round %d: %.2f discs off\n", e + 1, sqrt(off / n));
    }
    /* what was seldom seen is not known well: such a number is made smaller. And how often each was seen goes along, for build_reversi.py */
    static float full[KINDS][MOST], seen[KINDS][MOST];
    for (int k = 0; k < KINDS; k++) for (int x = 0; x < THREE[k < 4 ? 8 : 12 - k]; x++) {
        int a = first[k][x];
        full[k][x] = sign[k][x] * weight[k][a] * often[k][a] / (often[k][a] + 20);
        seen[k][x] = often[k][a];
    }
    FILE *f = fopen(out, "wb");
    fwrite(full, sizeof full, 1, f);
    fwrite(seen, sizeof seen, 1, f);
    fclose(f);
}

int main(int argc, char **argv) {
    all_rows();
    if (argc >= 6 && !strcmp(argv[1], "play")) {
        if (argc > 6) {
            FILE *f = fopen(argv[6], "rb");
            have_weights = f && fread(weight, sizeof weight, 1, f) == 1;
            if (!have_weights) { fprintf(stderr, "cannot read %s\n", argv[6]); return 1; }
            fclose(f);
        }
        play(atoi(argv[2]), atoi(argv[3]), atoi(argv[4]), argv[5]);
    } else if (argc >= 5 && !strcmp(argv[1], "fit")) fit(argv[2], atoi(argv[3]), argv + 4, argc - 4);
    else { fprintf(stderr, "reversi_train play GAMES SEED DEPTH OUT [WEIGHTS], or fit OUT ROUNDS FILE ...\n"); return 1; }
    return 0;
}
