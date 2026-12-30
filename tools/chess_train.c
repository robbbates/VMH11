/* Where the numbers in chess's ROM come from: this plays chess against itself, and learns what each piece is worth on each square, and what a
   doubled pawn costs, from how the games end. No game of anybody else is used, and at the start it knows only the rules and a rough guess
   (rough_guess below: what every beginner is told).

   cc -O3 -march=native -ffast-math -o build/chess_train tools/chess_train.c -lm

   build/chess_train play GAMES SEED NODES OUT [WEIGHTS]        games against itself. Quiet positions go to OUT, with how their game ended
   build/chess_train fit OUT ROUNDS WITHOUT FILE ...            the weights that fit those positions best. WITHOUT: names of terms to leave out, or -
   build/chess_train match A B PAIRS SEED NODES                 two sets of weights against each other, so many positions looked at for each move
   build/chess_train show WEIGHTS                               what is in them

   In a match each side can have its search changed: SEARCH_A="fut1=200,late1=5" (the names: OPTION below), and SEARCH_B. NODES are of the ROM's time:
   one is as much as a position whose captures are not looked for (C_NODE in chess.asm), and to look for them is as much again (C_CAPS).

   Then:  python3 tools/build_chess.py numbers WEIGHTS

   WHAT WAS DONE for the numbers that are in the ROM, on four cores in an hour and a half:
        round 1: some 14,000 games with the rough guess, 2,500 positions a move:      900,000 positions out of them. What they taught wins 62 of 100
        round 2: some 6,500 games with round 1's numbers, 2,500 positions a move:     425,000 more. With both together: 1 of 100 more, too little to tell
        PULL=30 build/chess_train fit OUT 8 mob,free,ourking,theirking,shelter,bare,open,half,bishops ALL THE FILES
   PULL holds the numbers back to the guess: without it, a square where a king hardly ever stands gets a number out of three games.
   WITHOUT names what was tried and thrown out: it brought less in matches than it costs the ROM to count. See notes/handoff-chess.md.

   THE IDEA. A position is worth the sum of some numbers: one for each piece on its square, one for each doubled pawn, and so on. From the sum
   comes how likely it is that White wins: s(sum) = 1 / (1 + 10^(-sum / 400)), the curve that chess players' ratings use too. Take a position whose
   game White won. The numbers say 0.6. So each number that was added for White was a little too small: raise each by a small part of the
   0.4 that are missing. Do that for millions of positions, some times round.

   Each number is there twice: for the middle of the game and for its end. PHASE says how much of each counts: 8 with most pieces on the board, 0
   with none but kings and pawns. The ROM mixes them once, for the position that it is asked about, and not in the search: so does this. */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* ---- what there is to know about a position */
enum { P = 1, N, B, R, Q, K };
enum { WHITE = 0, BLACK = 8 };
enum { SQUARES = 6 * 32,                                    /* a kind on a square of the left half; the right half is the same */
       DOUBLED = SQUARES, ALONE, BESIDE, PASSED, FREE = PASSED + 8, BISHOPS, OPEN, HALF, SHELTER1, SHELTER2, BARE, OURKING, THEIRKING, MOBN, MOBB, MOBR, MOBQ, MOVE, OURONE, THEIRONE, TERMS };
static const char *NAMES[] = { "doubled", "alone", "beside", "passed1", "passed2", "passed3", "passed4", "passed5", "passed6", "passed7", "passed8", "free", "bishops",
    "open", "half", "shelter1", "shelter2", "bare", "ourking", "theirking", "mobn", "mobb", "mobr", "mobq", "move", "ourone", "theirone" };
typedef struct { float w[TERMS][2]; } Weights;              /* [1]: the middle, [0]: the end */

typedef struct {
    uint8_t b[128];
    uint64_t pawns[2], key, pkey;
    int e;                                                  /* the squares' sum, as White sees it */
    int side, castle, ep, fifty, king[2], phase;
} Pos;
static uint64_t KEY[16][128], EXTRA[256];
static uint64_t seed64;
static uint64_t random64(void) { seed64 ^= seed64 << 13; seed64 ^= seed64 >> 7; seed64 ^= seed64 << 17; return seed64 * 0x2545F4914F6CDD1Dull; }

static int half(int kind, int s) {                          /* the place of a square, as White sees it, among a kind's 32 numbers */
    int f = s & 7;
    return (kind - 1) * 32 + (s >> 4) * 4 + (f < 4 ? f : 7 - f);
}
static uint64_t bit(int s) { return 1ull << ((s >> 4) * 8 + (s & 7)); }
static const uint64_t FILE_A = 0x0101010101010101ull;
static uint64_t files_beside(int f) { return (f ? FILE_A << (f - 1) : 0) | (f < 7 ? FILE_A << (f + 1) : 0); }
static uint64_t ahead(int side, int r) { return side ? (r ? ~0ull >> (64 - 8 * r) : 0) : (r < 7 ? ~0ull << (8 * r + 8) : 0); }
static int far(int a, int b) { int f = abs((a & 7) - (b & 7)), r = abs((a >> 4) - (b >> 4)); return f > r ? f : r; }

static const int JUMP[8] = { 33, 31, 18, 14, -14, -18, -31, -33 }, ROUND[8] = { 1, -1, 16, -16, 15, 17, -15, -17 };

/* All terms but the squares, each as (which, how often) for White less Black. Of the kings only what goes with pawns */
static int terms(const Pos *p, int16_t *which, int8_t *much, int all) {
    int n = 0;
    int16_t sum[TERMS] = { 0 };
    int pieces[2] = { 0, 0 };
    for (int side = 0; side < 2; side++) {
        int sign = side ? -1 : 1, up = side ? -8 : 8;
        uint64_t mine = p->pawns[side], yours = p->pawns[1 - side];
        int first = -1, firstr = 0;                         /* the passed pawn that has come furthest */
        for (uint64_t left = mine; left; left &= left - 1) {
            int i = __builtin_ctzll(left), f = i & 7, r = i >> 3, rr = side ? 7 - r : r;
            uint64_t front = ahead(side, r);
            if (mine & front & FILE_A << f) sum[DOUBLED] += sign;
            if (!(mine & files_beside(f))) sum[ALONE] += sign;
            else if (mine & files_beside(f) & (0xFFull << 8 * r | 0xFFull << (8 * r - up))) sum[BESIDE] += sign;
            if (!(yours & front & (FILE_A << f | files_beside(f))) && !(mine & front & FILE_A << f)) {
                sum[PASSED + rr] += sign;
                int s = r * 16 + f + (side ? -16 : 16);
                if (rr > firstr) { first = s; firstr = rr; }
                sum[OURKING] += sign * far(p->king[side], s);
                sum[THEIRKING] += sign * far(p->king[1 - side], s);
            }
        }
        if (first >= 0) { sum[OURONE] += sign * far(p->king[side], first); sum[THEIRONE] += sign * far(p->king[1 - side], first); }
        int k = p->king[side], f = k & 7, r = k >> 4;
        for (int g = f ? f - 1 : 0; g <= f + 1 && g < 8; g++) {
            uint64_t file = FILE_A << g;
            int r1 = r + (side ? -1 : 1), r2 = r + (side ? -2 : 2);
            if (r1 >= 0 && r1 < 8 && mine >> (r1 * 8 + g) & 1) sum[SHELTER1] += sign;
            if (r2 >= 0 && r2 < 8 && mine >> (r2 * 8 + g) & 1) sum[SHELTER2] += sign;
            if (!(mine & file)) sum[BARE] += sign;
        }
        int bishops = 0;
        for (int r = 0; r < 8; r++) for (int f = 0; f < 8; f++) {
            int s = r * 16 + f, c = p->b[s];
            if (!c || (c >> 3) != side) continue;
            int kind = c & 7;
            if (kind == P || kind == K) continue;
            pieces[side]++;
            if (kind == B) bishops++;
            if (kind == R && !(mine & FILE_A << f)) sum[yours & FILE_A << f ? HALF : OPEN] += sign;
            if (!all) continue;
            int m = 0;
            for (int i = 0; i < 8; i++) {
                if ((kind == B && i < 4) || (kind == R && i >= 4)) continue;
                for (int t = s + (kind == N ? JUMP[i] : ROUND[i]); !(t & 0x88); t += ROUND[i]) {
                    if (p->b[t] && p->b[t] >> 3 == side) break;
                    m++;
                    if (p->b[t] || kind == N) break;
                }
            }
            sum[MOBN + kind - N] += sign * m;
        }
        if (bishops > 1) sum[BISHOPS] += sign;
    }
    for (int side = 0; side < 2; side++) {                  /* a pawn that nobody can stop: the other side has only pawns, and its king comes too late */
        if (pieces[1 - side]) continue;
        uint64_t mine = p->pawns[side], yours = p->pawns[1 - side];
        for (uint64_t left = mine; left; left &= left - 1) {
            int i = __builtin_ctzll(left), f = i & 7, r = i >> 3;
            if (((yours | mine) & ahead(side, r) & FILE_A << f) || (yours & ahead(side, r) & files_beside(f))) continue;
            int goes = side ? r : 7 - r;
            if (goes == 6) goes = 5;
            if (far(p->king[1 - side], (side ? 0 : 0x70) + f) - (p->side >> 3 != side) > goes) { sum[FREE] += side ? -1 : 1; break; }
        }
    }
    sum[MOVE] = p->side ? -1 : 1;
    for (int t = SQUARES; t < TERMS; t++) if (sum[t]) { which[n] = t; much[n++] = sum[t]; }
    return n;
}
static int phase_of(const Pos *p) {
    static const int MUCH[8] = { 0, 0, 1, 1, 2, 4, 0, 0 };
    int n = 0;
    for (int s = 0; s < 128; s++) if (!(s & 0x88)) n += MUCH[p->b[s] & 7];
    return n > 15 ? 8 : n / 2;
}

/* ---- one side's knowledge, mixed for the phase of the position that it is asked about */
/* What can be changed in a side's search. 0 is off, and what is in the ROM is in FIRST:
      null 3          leaving out a move, from this depth on. deepnull 5: from there on one less deep
      late1 4         from this move on one less deep, late2 12: two less, from depth lated 3 on
      fut1, fut2, fut3    what a quiet move may bring at most, 1, 2 and 3 moves before the end. futcheck: unless it gives check
      spare 16        captures that miss A by more than this are left out at the end of a line: 8 is a pawn
      bad             a big piece takes a guarded small one: last. check: one deeper at a check, but not beyond enough / 2 times the depth
      again 3         at the end of a line, from that capture on, only taking back. count: only so many quiet moves near the end
      iid 3           no best move in the table: a short search for one, from this depth on. replace: the table keeps the deeper one of two
      asp 30          the first position expects a score so near the last depth's
      hist 8          quiet moves to squares with this number or more come first. rounds: good or not, and no more; sides: by the square and the side, not by
                      the piece; hmin: from this depth on; still 1: as it was when the depth began, 2: and halved then, 3: halved then, and new ones count at once */
enum { O_NULL, O_DEEPNULL, O_LATE1, O_LATE2, O_LATED, O_FUT1, O_FUT2, O_FUT3, O_SPARE, O_BAD, O_CHECK, O_AGAIN, O_FUTCHECK, O_COUNT, O_IID, O_HIST, O_REPLACE, O_ASP, O_ENOUGH, O_ROUNDS, O_SIDES, O_HMIN, O_STILL, OPTIONS };
static const char *OPTION[] = { "null", "deepnull", "late1", "late2", "lated", "fut1", "fut2", "fut3", "spare", "bad", "check", "again", "futcheck", "count", "iid", "hist", "replace", "asp", "enough", "rounds", "sides", "hmin", "still" };
typedef struct { Weights w; int phase, square[16][128], term[TERMS], mobile, o[OPTIONS]; } Mind;
static void options(Mind *m, const char *from) {
    static const int FIRST[OPTIONS] = { 3, 0, 4, 12, 3, 100, 250, 0, 16, 1, 1, 0, 0, 0, 0, 8, 0, 30, 0, 1, 1, 0, 3 };          /* as in the ROM */
    memcpy(m->o, FIRST, sizeof FIRST);
    char *text = strdup(getenv(from) ? getenv(from) : "");
    for (char *w = strtok(text, ","); w; w = strtok(0, ",")) {
        char *eq = strchr(w, '=');
        int i = 0;
        *eq = 0;
        while (i < OPTIONS && strcmp(OPTION[i], w)) i++;
        if (i == OPTIONS) { fprintf(stderr, "no option %s\n", w); exit(2); }
        m->o[i] = atoi(eq + 1);
    }
}
static void mix(Mind *m, int phase) {
    if (m->phase == phase) return;
    m->phase = phase;
    m->mobile = 0;
    for (int kind = P; kind <= K; kind++) for (int s = 0; s < 128; s++) if (!(s & 0x88)) {
        const float *w = m->w.w[half(kind, s)];
        int v = lrintf((w[1] * phase + w[0] * (8 - phase)) / 8);
        m->square[kind][s] = v;
        m->square[BLACK + kind][s ^ 0x70] = -v;
    }
    for (int t = SQUARES; t < TERMS; t++) {
        m->term[t] = lrintf((m->w.w[t][1] * phase + m->w.w[t][0] * (8 - phase)) / 8);
        if (t >= MOBN && t <= MOBQ && m->term[t]) m->mobile = 1;
    }
}
static Mind *mind;
static int score(const Pos *p) {
    int16_t which[TERMS]; int8_t much[TERMS];
    int e = p->e, n = terms(p, which, much, mind->mobile);
    for (int i = 0; i < n; i++) e += mind->term[which[i]] * much[i];
    return p->side ? -e : e;
}

/* ---- the rules */
static void sum_up(Pos *p) {
    p->e = 0; p->key = p->pkey = 0; p->pawns[0] = p->pawns[1] = 0;
    for (int s = 0; s < 128; s++) if (!(s & 0x88) && p->b[s]) {
        int c = p->b[s];
        p->e += mind ? mind->square[c][s] : 0;
        p->key ^= KEY[c][s];
        if ((c & 7) == P) p->pawns[c >> 3] |= bit(s);
        if ((c & 7) == K) p->king[c >> 3] = s;
    }
    if (p->side) p->key ^= EXTRA[0];
    p->key ^= EXTRA[16 + p->castle] ^ (p->ep >= 0 ? EXTRA[32 + (p->ep & 7)] : 0);
}
static void start(Pos *p) {
    static const uint8_t BACK[8] = { R, N, B, Q, K, B, N, R };
    memset(p, 0, sizeof *p);
    for (int f = 0; f < 8; f++) { p->b[f] = BACK[f]; p->b[16 + f] = P; p->b[0x60 + f] = BLACK + P; p->b[0x70 + f] = BLACK + BACK[f]; }
    p->castle = 15; p->ep = -1;
    sum_up(p);
}
static int attacked(const Pos *p, int s, int by) {
    for (int i = 0; i < 8; i++) {
        int t = s + JUMP[i];
        if (!(t & 0x88) && p->b[t] == by + N) return 1;
        t = s + ROUND[i];
        if (!(t & 0x88) && p->b[t] == by + K) return 1;
        for (; !(t & 0x88); t += ROUND[i]) if (p->b[t]) {
            if (p->b[t] == by + Q || p->b[t] == by + (i < 4 ? R : B)) return 1;
            break;
        }
    }
    int d = by ? 16 : -16;
    return (!((s + d + 1) & 0x88) && p->b[s + d + 1] == by + P) || (!((s + d - 1) & 0x88) && p->b[s + d - 1] == by + P);
}
typedef struct { uint8_t from, to, promo, order; } Move;
static const uint8_t WORTH[8] = { 0, 8, 24, 25, 40, 72, 0, 0 };
static int put(const Pos *p, Move *l, int n, int from, int to, int pawn) {
    int take = WORTH[p->b[to] & 7];
    if (pawn && to == p->ep) take = 8;
    if (pawn && ((to >> 4) == 0 || (to >> 4) == 7)) {
        l[n++] = (Move){ from, to, Q, take + 72 + 32 };
        l[n++] = (Move){ from, to, N, take + 32 };
        l[n++] = (Move){ from, to, R, 1 }; l[n++] = (Move){ from, to, B, 1 };
        return n;
    }
    l[n] = (Move){ from, to, 0, take ? take + 32 - (p->b[from] & 7) : 0 };
    return n + 1;
}
static int moves(const Pos *p, Move *l, int captures) {
    int n = 0, side = p->side;
    for (int s = 0; s < 120; s++) {
        if (s & 0x88) { s += 7; continue; }
        int c = p->b[s], kind = c & 7;
        if (!c || (c & 8) != side) continue;
        if (kind == P) {
            int up = side ? -16 : 16, t = s + up;
            if (!p->b[t] && (!captures || t < 8 || t >= 0x70)) n = put(p, l, n, s, t, 1);
            if (!p->b[t] && !captures && (s >> 4) == (side ? 6 : 1) && !p->b[t + up]) n = put(p, l, n, s, t + up, 1);
            for (int d = -1; d <= 1; d += 2) {
                t = s + up + d;
                if (!(t & 0x88) && ((p->b[t] && (p->b[t] & 8) != side) || t == p->ep)) n = put(p, l, n, s, t, 1);
            }
            continue;
        }
        for (int i = 0; i < 8; i++) {
            if ((kind == B && i < 4) || (kind == R && i >= 4)) continue;
            for (int t = s + (kind == N ? JUMP[i] : ROUND[i]); !(t & 0x88); t += ROUND[i]) {
                if (p->b[t] ? (p->b[t] & 8) != side : !captures) n = put(p, l, n, s, t, 0);
                if (p->b[t] || kind == N || kind == K) break;
            }
        }
    }
    int k = side ? 0x74 : 4;
    if (!captures && p->castle & (side ? 12 : 3) && !attacked(p, k, side ^ 8)) {
        if (p->castle & (side ? 4 : 1) && !p->b[k + 1] && !p->b[k + 2] && !attacked(p, k + 1, side ^ 8)) n = put(p, l, n, k, k + 2, 0);
        if (p->castle & (side ? 8 : 2) && !p->b[k - 1] && !p->b[k - 2] && !p->b[k - 3] && !attacked(p, k - 1, side ^ 8)) n = put(p, l, n, k, k - 2, 0);
    }
    return n;
}
static void lift(Pos *q, int c, int s) { q->b[s] = 0; q->e -= mind->square[c][s]; q->key ^= KEY[c][s]; if ((c & 7) == P) q->pawns[c >> 3] ^= bit(s); }
static void set(Pos *q, int c, int s) { q->b[s] = c; q->e += mind->square[c][s]; q->key ^= KEY[c][s]; if ((c & 7) == P) q->pawns[c >> 3] ^= bit(s); if ((c & 7) == K) q->king[c >> 3] = s; }
static int LOSES[128];
/* makes the move; 0: the king is left in check */
static int made(const Pos *p, Move m, Pos *q) {
    *q = *p;
    int c = p->b[m.from], kind = c & 7, side = p->side;
    q->fifty = p->b[m.to] || kind == P ? 0 : p->fifty + 1;
    if (p->ep >= 0) q->key ^= EXTRA[32 + (p->ep & 7)];
    q->ep = -1;
    if (p->b[m.to]) lift(q, p->b[m.to], m.to);
    if (kind == P && m.to == p->ep) lift(q, (side ^ 8) + P, m.to ^ 0x10);
    lift(q, c, m.from);
    set(q, m.promo ? side + m.promo : c, m.to);
    if (kind == P && abs(m.to - m.from) == 32)
        for (int d = -1; d <= 1; d += 2)
            if (!((m.to + d) & 0x88) && p->b[m.to + d] == (side ^ 8) + P) { if (q->ep < 0) q->key ^= EXTRA[32 + (m.to & 7)]; q->ep = (m.from + m.to) / 2; }
    if (kind == K && m.to - m.from == 2) { lift(q, side + R, m.to + 1); set(q, side + R, m.to - 1); }
    if (kind == K && m.from - m.to == 2) { lift(q, side + R, m.to - 2); set(q, side + R, m.to + 1); }
    int castle = p->castle & ~LOSES[m.from] & ~LOSES[m.to];
    q->key ^= EXTRA[16 + p->castle] ^ EXTRA[16 + castle] ^ EXTRA[0];
    q->castle = castle;
    q->side = side ^ 8;
    return !attacked(q, q->king[side >> 3], side ^ 8);
}

/* ---- the search: as the ROM's */
enum { INF = 16000, MATE = 15000, PLIES = 60, PLACES = 1 << 14 };
typedef struct { uint64_t key; int16_t v; uint8_t depth, flag; Move m; } Place;
static Place place[2][PLACES];
static Place *seen;
static Pos line[PLIES + 4];
static uint64_t past[1200];                                 /* the keys of the game, and behind them those of the line */
static int now;
static long nodes, most;
static int stopped;
static Move killer[PLIES + 4][2], best_root;
static int same(Move a, Move b) { return a.from == b.from && a.to == b.to && a.promo == b.promo; }
static void sort(Move *l, int n) {
    for (int i = 1; i < n; i++) { Move x = l[i]; int j = i; for (; j && l[j - 1].order < x.order; j--) l[j] = l[j - 1]; l[j] = x; }
}
static int guarded(const Pos *p, Move m) {                  /* a big piece takes a small one that is guarded */
    int a = WORTH[p->b[m.from] & 7], v = WORTH[p->b[m.to] & 7];
    return !m.promo && v && a > v + 1 && (p->b[m.from] & 7) != K && attacked(p, m.to, p->side ^ 8);
}
static int recapture;                                       /* (the square that was just taken on) */
static int captures(int ply, int a, int b, int deep) {
    Pos *p = &line[ply];
    nodes++;
    int v = score(p);
    if (v >= b || ply >= PLIES) return v >= b ? b : v;
    int least = 0;
    if (v > a) a = v; else { int gap = a - v; least = gap / 16 + gap / 64 + 32 - mind->o[O_SPARE]; if (gap > 1791) return a; }
    nodes++;
    Move l[256];
    int n = moves(p, l, 1);
    sort(l, n);
    for (int i = 0; i < n; i++) {
        if (l[i].order < least || l[i].order == 1) break;
        if (mind->o[O_AGAIN] && deep >= mind->o[O_AGAIN] && l[i].to != recapture) continue;
        if (mind->o[O_BAD] && guarded(p, l[i])) continue;
        if (!made(p, l[i], p + 1)) continue;
        int was = recapture;
        recapture = l[i].to;
        v = -captures(ply + 1, -b, -a, deep + 1);
        recapture = was;
        if (v >= b) return b;
        if (v > a) a = v;
    }
    return a;
}
static int root_depth;                  /* (enough=3: no deeper at a check beyond one and a half times this) */
static int still[16][128];              /* what was in good when this depth began */
static int good[16][128];               /* a piece to a square: how often that was too good for the other side */
static int search(int ply, int depth, int a, int b, int null) {
    Pos *p = &line[ply];
    if (depth <= 0) return captures(ply, a, b, 0);
    nodes++;
    if (nodes > most && best_root.from != best_root.to) { stopped = 1; return 0; }
    past[now + ply] = p->key;
    if (ply) {
        if (p->fifty >= 100) return 0;
        for (int d = 4; d <= p->fifty && d <= now + ply; d += 2) if (past[now + ply - d] == p->key) return 0;
        if (ply >= PLIES) return score(p);
    }
    Place *t = &seen[p->key & (PLACES - 1)];
    Move first = { 0 };
    if (t->key == p->key) {
        first = t->m;
        if (ply && t->depth >= depth) {
            int v = t->v > MATE - 200 ? t->v - ply : t->v < 200 - MATE ? t->v + ply : t->v;
            if (t->flag & 1 && v >= b) return b;
            if (t->flag & 2 && v <= a) return a;
            if (t->flag == 3) return v;
        }
    }
    if (!ply && best_root.from != best_root.to) first = best_root;
    if (mind->o[O_IID] && ply && depth >= mind->o[O_IID] && first.from == first.to) {         /* no best move from before: a look two less deep finds one */
        search(ply, depth - 2, a, b, 1);
        if (stopped) return 0;
        if (t->key == p->key) first = t->m;
    }
    int check = attacked(p, p->king[p->side >> 3], p->side ^ 8), hopeless = 0;
    if (!check) {
        int v = score(p);
        if (depth <= 3 && mind->o[O_FUT1 + depth - 1]) hopeless = v + mind->o[O_FUT1 + depth - 1] <= a;
        if (mind->o[O_NULL] && depth >= mind->o[O_NULL] && !null && ply && v >= b && b < MATE - 200) {
            int piece = 0;
            for (int s = 0; s < 120 && !piece; s++) if (!(s & 0x88) && p->b[s] && (p->b[s] & 8) == p->side && (p->b[s] & 7) != P && (p->b[s] & 7) != K) piece = 1;
            if (piece) {
                Pos *q = p + 1;
                *q = *p; q->side ^= 8; q->key ^= EXTRA[0]; if (p->ep >= 0) q->key ^= EXTRA[32 + (p->ep & 7)]; q->ep = -1; q->fifty = 0;
                v = -search(ply + 1, depth - 3 - (mind->o[O_DEEPNULL] && depth >= mind->o[O_DEEPNULL]), -b, 1 - b, 1);
                if (stopped) return 0;
                if (v >= b) return b;
            }
        }
    }
    Move l[256], best = { 0 };
    int n = moves(p, l, 0), any = 0, flag = 2;
    for (int i = 0; i < n; i++) {
        if (first.from != first.to && same(l[i], first)) l[i].order = 255;
        else if (l[i].order > 1) l[i].order = guarded(p, l[i]) ? 1 : l[i].order + 10;
        else if (!l[i].order) l[i].order = same(l[i], killer[ply][0]) ? 4 : same(l[i], killer[ply][1]) ? 3 : 2;
        if (mind->o[O_HIST]) {                                                  /* the quiet ones among themselves: by how often they were good */
            if (l[i].order == 4) l[i].order = 7;
            else if (l[i].order == 3) l[i].order = 6;
            else if (l[i].order == 2) {
                int h = (mind->o[O_STILL] ? still : good)[mind->o[O_SIDES] ? p->side : p->b[l[i].from]][l[i].to];        /* (sides: by the square alone, a page for each side) */
                l[i].order = depth < mind->o[O_HMIN] ? 2 : mind->o[O_ROUNDS] ? h >= mind->o[O_HIST] ? 5 : 2 :              /* (rounds: only good or not) */
                    h >= 4 * mind->o[O_HIST] ? 5 : h >= 2 * mind->o[O_HIST] ? 4 : h >= mind->o[O_HIST] ? 3 : 2;
            }
        }
    }
    sort(l, n);
    for (int i = 0; i < n; i++) {
        int quiet = !p->b[l[i].to] && !l[i].promo && !((p->b[l[i].from] & 7) == P && l[i].to == p->ep);
        if (hopeless && any && quiet && !mind->o[O_FUTCHECK]) continue;
        Pos *q = p + 1;
        if (!made(p, l[i], q)) continue;
        any++;
        int gives = attacked(q, q->king[q->side >> 3], q->side ^ 8), next = depth - 1 + (gives && mind->o[O_CHECK] && !(mind->o[O_ENOUGH] && 2 * ply >= mind->o[O_ENOUGH] * root_depth)), less = 0, v;
        if (hopeless && any > 1 && quiet && !gives) { nodes++; continue; }
        if (quiet && mind->o[O_COUNT] && depth <= 2 && any > mind->o[O_COUNT] * depth && !check && !gives) continue;
        if (mind->o[O_LATE1] && any >= mind->o[O_LATE1] && depth >= mind->o[O_LATED] && quiet && !check && !gives) less = 1 + (any >= mind->o[O_LATE2] && depth >= mind->o[O_LATED] + 2);
        if (any == 1) v = -search(ply + 1, next, -b, -a, 0);
        else {
            v = -search(ply + 1, next - less, -a - 1, -a, 0);
            if (v > a && less && !stopped) v = -search(ply + 1, next, -a - 1, -a, 0);
            if (v > a && v < b && !stopped) v = -search(ply + 1, next, -b, -a, 0);
        }
        if (stopped) return 0;
        if (v > a) {
            a = v; best = l[i]; flag = 3;
            if (!ply) best_root = best;
            if (v >= b) {
                a = b; flag = 1;
                if (quiet) {
                    int *h = &good[mind->o[O_SIDES] ? p->side : p->b[best.from]][best.to];
                    *h += depth * depth;
                    if (mind->o[O_STILL] > 1) {
                        *h = *h > 127 ? 127 : *h;
                        if (mind->o[O_STILL] == 3 && *h >= mind->o[O_HIST]) still[mind->o[O_SIDES] ? p->side : p->b[best.from]][best.to] = *h;
                    }
                    else if (*h > 255) for (int i = 0; i < 16; i++) for (int j = 0; j < 128; j++) good[i][j] /= 2;
                }
                if (quiet && !same(killer[ply][0], best)) { killer[ply][1] = killer[ply][0]; killer[ply][0] = best; }
                break;
            }
        }
    }
    if (!any) return check ? ply - MATE : 0;
    if (mind->o[O_REPLACE] && t->key != p->key && t->depth > depth + 1 ) { t->depth--; return a; }
    t->key = p->key; t->depth = depth; t->flag = flag; t->m = best.from != best.to ? best : first;
    t->v = a > MATE - 200 ? a + ply : a < 200 - MATE ? a - ply : a;
    return a;
}
/* the best move, with so many positions looked at. *v: what it is worth */
static Move think(const Pos *p, Mind *m, int which, long n, int *v) {
    mind = m;
    mix(m, phase_of(p));
    seen = place[which];
    line[0] = *p;
    sum_up(&line[0]);
    nodes = 0; most = n; stopped = 0;
    memset(&best_root, 0, sizeof best_root);
    memset(good, 0, sizeof good);
    for (int depth = 1; depth < 40 && nodes < most / 2; depth++) {
        root_depth = depth;
        memcpy(still, good, sizeof good);
        if (mind->o[O_STILL] > 1) for (int i = 0; i < 16; i++) for (int j = 0; j < 128; j++) good[i][j] /= 2;       /* what is long ago counts less */
        int w = depth > 2 && mind->o[O_ASP] ? mind->o[O_ASP] : INF;             /* a window round what the last depth said? */
        int got = w == INF ? search(0, depth, -INF, INF, 0) : search(0, depth, *v - w, *v + w, 0);
        if (w != INF && !stopped && (got <= *v - w || got >= *v + w)) got = search(0, depth, -INF, INF, 0);
        if (stopped) break;
        *v = got;
        if (abs(got) > MATE - 200) break;
    }
    return best_root;
}

/* ---- games. Each begins with a few moves at random */
static int legal(const Pos *p, Move *l) {
    Move all[256];
    int n = moves(p, all, 0), k = 0;
    Pos q;
    for (int i = 0; i < n; i++) if (made(p, all[i], &q)) l[k++] = all[i];
    return k;
}
static int random_start(Pos *p, Mind *m, int n) {
    for (;;) {
        mind = m; mix(m, 8);
        start(p);
        int ok = 1;
        for (int i = 0; i < n && ok; i++) {
            Move l[256];
            int k = legal(p, l);
            if (!k) { ok = 0; break; }
            Pos q;
            made(p, l[random64() % k], &q);
            *p = q;
        }
        if (!ok) continue;
        int v = 0;
        think(p, m, 0, 3000, &v);
        if (abs(v) < 120) return 1;
    }
}
static int few(const Pos *p) {
    int small = 0;
    for (int s = 0; s < 128; s++) if (!(s & 0x88) && p->b[s]) {
        int kind = p->b[s] & 7;
        if (kind == P || kind == R || kind == Q) return 0;
        if (kind != K) small++;
    }
    return small < 2;
}
/* 1 White wins, 0 a draw, -1 */
static int game(Pos p, Mind *minds[2], long n, FILE *out) {
    static uint64_t keys[1200];
    static uint8_t kept[600][70];
    int k = 0, result = 0, sure = 0;
    memset(place, 0, sizeof place);
    memset(killer, 0, sizeof killer);
    for (int i = 0;; i++) {
        Move l[256];
        int all = legal(&p, l);
        int check = attacked(&p, p.king[p.side >> 3], p.side ^ 8);
        if (!all) { result = check ? (p.side ? 1 : -1) : 0; break; }
        if (p.fifty >= 100 || few(&p) || i >= 400) break;
        keys[i] = p.key;
        int twice = 0;
        for (int j = i - 4; j >= 0 && j >= i - p.fifty; j -= 2) twice += keys[j] == p.key;
        if (twice >= 2) break;
        now = i;
        memcpy(past, keys, (i + 1) * sizeof *keys);
        int v = 0;
        int w = p.side >> 3;
        Move m = think(&p, minds[w], minds[0] == minds[1] ? 0 : w, n, &v);
        int white = p.side ? -v : v;
        sure = sure >= 0 && white > 1000 ? sure + 1 : sure <= 0 && white < -1000 ? sure - 1 : 0;
        if (abs(sure) >= 6) { result = sure > 0 ? 1 : -1; break; }
        if (out && !check && !p.b[m.to] && !m.promo && abs(v) < 1000 && i >= 2 && k < 600) {     /* quiet: nothing to take that helps */
            line[0] = p; sum_up(&line[0]);
            int s = score(&line[0]);
            nodes = 0;
            if (captures(0, -INF, INF, 0) == s) {
                uint8_t *r = kept[k++];
                for (int a = 0, b = 0; a < 128; a++) if (!(a & 0x88)) r[b++] = p.b[a];
                r[64] = p.side; r[65] = 0;
            }
        }
        Pos q;
        made(&p, m, &q);
        p = q;
        sum_up(&p);
    }
    if (out) for (int i = 0; i < k; i++) { kept[i][65] = result + 1; fwrite(kept[i], 66, 1, out); }
    return result;
}

/* ---- learning */
static void rough_guess(Weights *w) {
    static const int V[7] = { 0, 100, 320, 330, 500, 950, 0 };
    memset(w, 0, sizeof *w);
    for (int kind = P; kind <= K; kind++) for (int r = 0; r < 8; r++) for (int f = 0; f < 4; f++) {
        int middle = f * 2 + (r < 4 ? r : 7 - r) * 2 - 6, v = V[kind];
        float *x = w->w[(kind - 1) * 32 + r * 4 + f];
        if (kind == P) { x[1] = v + (f == 3 ? r * 5 : 0); x[0] = v + r * 8; if (r == 0 || r == 7) x[0] = x[1] = 0; continue; }
        x[0] = v + (kind == N ? middle * 4 : kind == K ? middle * 5 : middle);
        x[1] = v + (kind == N ? middle * 4 : kind == K ? -middle * 5 - r * 10 : middle);
    }
}
typedef struct { int n; int16_t which[72]; int8_t much[72]; uint8_t phase; float result; } Case;
static double fit(Weights *w, const Case *c, long n, int rounds, const uint8_t *off) {
    static float m1[TERMS][2], m2[TERMS][2];                /* (Adam: each number has a step of its own, by how surely it is pushed one way) */
    long t = 0;
    double loss = 0;
    const float k = logf(10) / 400;
    const Weights guess = *w;                               /* what hardly ever happens stays near the guess: one game says little */
    const float pull = (getenv("PULL") ? atof(getenv("PULL")) : 3) / n;
    for (int round = 0; round < rounds; round++) {
        loss = 0;
        float rate = 2.0f * (round < rounds * 2 / 3 ? 1 : .2f);
        for (long at = 0; at + 4096 <= n; at += 4096) {
            float g[TERMS][2];
            memset(g, 0, sizeof g);
            for (long i = 0; i < 4096; i++) {
                const Case *x = &c[(at + i * 7919) % n];
                float e = 0, mid = x->phase / 8.f, end = 1 - mid;
                for (int j = 0; j < x->n; j++) e += x->much[j] * (w->w[x->which[j]][1] * mid + w->w[x->which[j]][0] * end);
                float s = 1 / (1 + expf(-k * e)), d = s - x->result;
                loss += d * d;
                for (int j = 0; j < x->n; j++) { g[x->which[j]][1] += d * x->much[j] * mid; g[x->which[j]][0] += d * x->much[j] * end; }
            }
            t++;
            for (int i = 0; i < TERMS; i++) for (int p = 0; p < 2; p++) {
                if (off[i]) { w->w[i][p] = 0; continue; }
                float x = g[i][p] / 4096 + pull * (w->w[i][p] - guess.w[i][p]);
                m1[i][p] = .9f * m1[i][p] + .1f * x;
                m2[i][p] = .999f * m2[i][p] + .001f * x * x;
                w->w[i][p] -= rate * (m1[i][p] / (1 - powf(.9f, t))) / (sqrtf(m2[i][p] / (1 - powf(.999f, t))) + 1e-7f);
            }
        }
        loss /= n / 4096 * 4096;
        fprintf(stderr, "round %d: %.6f\n", round + 1, loss);
    }
    return loss;
}
static void read_weights(const char *path, Weights *w) {
    FILE *f = fopen(path, "rb");
    if (!f || fread(w, 1, sizeof *w, f) < 8 * MOVE) { fprintf(stderr, "cannot read %s\n", path); exit(2); }
    fclose(f);
}
static void show(const Weights *w) {
    for (int kind = P; kind <= K; kind++) for (int p = 1; p >= 0; p--) {
        printf("%c, the %s\n", " PNBRQK"[kind], p ? "middle" : "end");
        for (int r = 7; r >= 0; r--) { for (int f = 0; f < 4; f++) printf("%6.0f", w->w[(kind - 1) * 32 + r * 4 + f][p]); puts(""); }
    }
    for (int t = SQUARES; t < TERMS; t++) printf("%-10s %6.1f %6.1f\n", NAMES[t - SQUARES], w->w[t][1], w->w[t][0]);
}

int main(int n, char **arg) {
    seed64 = 88172645463325252ull;
    for (int c = 0; c < 16; c++) for (int s = 0; s < 128; s++) KEY[c][s] = random64();
    for (int i = 0; i < 256; i++) EXTRA[i] = random64();
    LOSES[4] = 3; LOSES[7] = 1; LOSES[0] = 2; LOSES[0x74] = 12; LOSES[0x77] = 4; LOSES[0x70] = 8;
    static Mind a, b;
    a.phase = b.phase = -1;
    options(&a, "SEARCH_A"); options(&b, "SEARCH_B");
    if (n >= 6 && !strcmp(arg[1], "play")) {
        if (n > 6) read_weights(arg[6], &a.w); else rough_guess(&a.w);
        seed64 += 1000003ull * atoll(arg[3]) * 2654435761ull;
        FILE *out = fopen(arg[5], "wb");
        Mind *both[2] = { &a, &a };
        for (int i = 0; i < atoi(arg[2]); i++) { Pos p; random_start(&p, &a, 6 + random64() % 5); game(p, both, atol(arg[4]) * (75 + random64() % 50) / 100, out); }
        fclose(out);
    } else if (n >= 6 && !strcmp(arg[1], "fit")) {
        static uint8_t off[TERMS];
        char *text = strdup(arg[4]);
        for (char *w = strtok(text, ","); w; w = strtok(0, ",")) for (int t = SQUARES; t < TERMS; t++) if (!strncmp(NAMES[t - SQUARES], w, strlen(w))) off[t] = 1;
        for (int r = 0; r < 8; r += 7) for (int f = 0; f < 4; f++) off[r * 4 + f] = 1;
        for (int i = 0; i < 1; i++) off[PASSED] = off[PASSED + 7] = 1;
        long all = 0, room = 0;
        Case *c = 0;
        for (int i = 5; i < n; i++) {
            FILE *f = fopen(arg[i], "rb");
            uint8_t r[66];
            while (f && fread(r, 66, 1, f) == 1) {
                if (all == room) c = realloc(c, (room = room * 2 + 100000) * sizeof *c);
                Case *x = &c[all++];
                Pos p;
                memset(&p, 0, sizeof p);
                for (int a = 0, b = 0; a < 128; a++) if (!(a & 0x88)) p.b[a] = r[b++];
                p.side = r[64]; p.ep = -1;
                mind = 0;
                sum_up(&p);
                x->n = 0; x->phase = phase_of(&p); x->result = r[65] / 2.f;
                for (int s = 0; s < 128; s++) if (!(s & 0x88) && p.b[s]) {
                    int side = p.b[s] >> 3;
                    x->which[x->n] = half(p.b[s] & 7, side ? s ^ 0x70 : s);
                    x->much[x->n++] = side ? -1 : 1;
                }
                x->n += terms(&p, x->which + x->n, x->much + x->n, 1);
            }
            if (f) fclose(f);
        }
        fprintf(stderr, "%ld positions\n", all);
        for (long i = all - 1; i > 0; i--) { long j = random64() % (i + 1); Case x = c[i]; c[i] = c[j]; c[j] = x; }
        rough_guess(&a.w);
        fit(&a.w, c, all, atoi(arg[3]), off);
        FILE *f = fopen(arg[2], "wb");
        fwrite(&a.w, sizeof a.w, 1, f);
        fclose(f);
    } else if (n == 7 && !strcmp(arg[1], "match")) {
        if (strcmp(arg[2], "-")) read_weights(arg[2], &a.w); else rough_guess(&a.w);
        if (strcmp(arg[3], "-")) read_weights(arg[3], &b.w); else rough_guess(&b.w);
        seed64 += 1000003ull * atoll(arg[5]) * 2654435761ull;
        int won = 0, drawn = 0, lost = 0;
        for (int i = 0; i < atoi(arg[4]); i++) {
            Pos p;
            random_start(&p, &a, 6 + random64() % 5);
            for (int k = 0; k < 2; k++) {
                Mind *both[2] = { k ? &b : &a, k ? &a : &b };
                int r = game(p, both, atol(arg[6]), 0) * (k ? -1 : 1);
                won += r > 0; drawn += !r; lost += r < 0;
            }
        }
        printf("%d %d %d\n", won, drawn, lost);
    } else if (n == 3 && !strcmp(arg[1], "show")) {
        read_weights(arg[2], &a.w);
        show(&a.w);
    } else { fprintf(stderr, "see the top of tools/chess_train.c\n"); return 2; }
    return 0;
}
