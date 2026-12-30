/* The plain search that tools/test_chess.py holds the ROM's against: alpha-beta with nothing left out and nothing remembered, one board
   copied for each move. It has the ROM's score and its rules for where a line ends:

   - a check costs no depth,
   - after the last move only captures and pawns that reach the last rank, as long as they are better than standing still,
   - the same position a second time is a draw, and so are 50 moves without a capture or a pawn.

   Squares are 0 to 63, a1 = 0. Pieces are 1 to 6 for White (pawn, knight, bishop, rook, queen, king) and 9 to 14 for Black. */
#include <stdlib.h>
#include <string.h>

typedef struct { unsigned char b[64]; int side, castle, ep, fifty; } Board;     /* side: 0 White, 8 Black. ep: a square, or -1 */
static Board game[1200];                    /* the game, and behind it the line that is looked at */
static int now;
static int worth[16][64];                   /* what each piece is worth on each square, as White sees it */
static long nodes;
enum { PLIES = 52, MATE = 15000 };

static int file(int s) { return s & 7; }
static int rank(int s) { return s >> 3; }
static int step(int s, int df, int dr) {
    int f = file(s) + df, r = rank(s) + dr;
    return f < 0 || f > 7 || r < 0 || r > 7 ? -1 : r * 8 + f;
}
static const int JUMPS[8][2] = {{1, 2}, {2, 1}, {2, -1}, {1, -2}, {-1, -2}, {-2, -1}, {-2, 1}, {-1, 2}};
static const int ROUND[8][2] = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}, {1, 1}, {1, -1}, {-1, 1}, {-1, -1}};

static int attacked(const Board *p, int s, int by) {
    for (int i = 0; i < 8; i++) {
        int t = step(s, JUMPS[i][0], JUMPS[i][1]);
        if (t >= 0 && p->b[t] == by + 2) return 1;
        t = step(s, ROUND[i][0], ROUND[i][1]);
        if (t >= 0 && p->b[t] == by + 6) return 1;
        for (; t >= 0; t = step(t, ROUND[i][0], ROUND[i][1]))
            if (p->b[t]) {
                if (p->b[t] == by + 5 || p->b[t] == by + (i < 4 ? 4 : 3)) return 1;
                break;
            }
    }
    int up = by ? 1 : -1;                   /* a white pawn stands one rank below what it attacks */
    for (int d = -1; d <= 1; d += 2) {
        int t = step(s, d, up);
        if (t >= 0 && p->b[t] == by + 1) return 1;
    }
    return 0;
}
static int in_check(const Board *p, int side) {
    for (int s = 0; s < 64; s++) if (p->b[s] == side + 6) return attacked(p, s, side ^ 8);
    return 0;
}

typedef struct { int from, to, promo; } Move;
static void made(const Board *p, Move m, Board *q) {
    *q = *p;
    int piece = p->b[m.from], kind = piece & 7;
    q->fifty = p->b[m.to] || kind == 1 ? 0 : p->fifty + 1;
    q->b[m.to] = m.promo ? p->side + m.promo : piece;
    q->b[m.from] = 0;
    if (kind == 1 && m.to == p->ep) q->b[m.to + (p->side ? 8 : -8)] = 0;
    q->ep = -1;
    if (kind == 1 && abs(m.to - m.from) == 16)          /* only if a pawn is there that could take it */
        for (int d = -1; d <= 1; d += 2) {
            int t = step(m.to, d, 0);
            if (t >= 0 && p->b[t] == (p->side ^ 8) + 1) q->ep = (m.from + m.to) / 2;
        }
    if (kind == 6 && m.to - m.from == 2) { q->b[m.to + 1] = 0; q->b[m.to - 1] = p->side + 4; }
    if (kind == 6 && m.to - m.from == -2) { q->b[m.to - 2] = 0; q->b[m.to + 1] = p->side + 4; }
    static const struct { int s, bits; } LOSES[6] = {{4, 3}, {7, 1}, {0, 2}, {60, 12}, {63, 4}, {56, 8}};
    for (int i = 0; i < 6; i++) if (m.from == LOSES[i].s || m.to == LOSES[i].s) q->castle &= ~LOSES[i].bits;
    q->side = p->side ^ 8;
}

static int put(Move *l, int n, int from, int to, int pawn) {
    if (pawn && (rank(to) == 0 || rank(to) == 7)) {
        for (int k = 5; k >= 2; k--) l[n++] = (Move){from, to, k};
        return n;
    }
    l[n] = (Move){from, to, 0};
    return n + 1;
}
/* All moves, or only captures and pawns that become something; a king may be left in check */
static int moves(const Board *p, Move *l, int captures) {
    int n = 0, side = p->side;
    for (int s = 0; s < 64; s++) {
        int piece = p->b[s], kind = piece & 7;
        if (!piece || (piece & 8) != side) continue;
        if (kind == 1) {
            int up = side ? -1 : 1, t = step(s, 0, up);
            if (!p->b[t] && (!captures || rank(t) == 0 || rank(t) == 7)) n = put(l, n, s, t, 1);
            if (!p->b[t] && !captures && rank(s) == (side ? 6 : 1) && !p->b[t + 8 * up]) n = put(l, n, s, t + 8 * up, 1);
            for (int d = -1; d <= 1; d += 2)
                if ((t = step(s, d, up)) >= 0 && ((p->b[t] && (p->b[t] & 8) != side) || t == p->ep)) n = put(l, n, s, t, 1);
            continue;
        }
        for (int i = 0; i < 8; i++) {
            if ((kind == 3 && i < 4) || (kind == 4 && i >= 4)) continue;
            const int *d = kind == 2 ? JUMPS[i] : ROUND[i];
            for (int t = step(s, d[0], d[1]); t >= 0; t = step(t, d[0], d[1])) {
                if (p->b[t] ? (p->b[t] & 8) != side : !captures) n = put(l, n, s, t, 0);
                if (p->b[t] || kind == 2 || kind == 6) break;
            }
        }
    }
    int k = side ? 60 : 4;
    if (!captures && p->castle & (side ? 12 : 3) && !attacked(p, k, side ^ 8)) {
        if (p->castle & (side ? 4 : 1) && !p->b[k + 1] && !p->b[k + 2] && !attacked(p, k + 1, side ^ 8)) n = put(l, n, k, k + 2, 0);
        if (p->castle & (side ? 8 : 2) && !p->b[k - 1] && !p->b[k - 2] && !p->b[k - 3] && !attacked(p, k - 1, side ^ 8)) n = put(l, n, k, k - 2, 0);
    }
    return n;
}

/* ---- what the pawns are worth: counted afresh from the board each time. The ROM has the numbers in the same order */
enum { DOUBLED, ALONE, BESIDE, PASSED, OURKING = PASSED + 8, THEIRKING = OURKING + 8, TERMS = THEIRKING + 8 };
static int number[TERMS];
static int is(const Board *p, int f, int r, int piece) { return f >= 0 && f < 8 && r >= 0 && r < 8 && p->b[r * 8 + f] == piece; }
static int far(int a, int b) { int f = abs(file(a) - file(b)), r = abs(rank(a) - rank(b)); return f > r ? f : r; }
static int phase, no_stop, few_men, near_king;                         /* (the phase of the first position) */
static int one_side(const Board *p, int side) {
    int e = 0, up = side ? -1 : 1, mine = side + 1, yours = 9 - side, king = 0, other = 0, furthest = 0, at = 0;
    int on[10] = { 0 };                                     /* pawns on each file, from 1 */
    for (int s = 0; s < 64; s++) {
        if (p->b[s] == side + 6) king = s;
        if (p->b[s] == (side ^ 8) + 6) other = s;
        if (p->b[s] == mine) on[file(s) + 1]++;
    }
    for (int s = 0; s < 64; s++) {
        int f = file(s), r = rank(s);
        if (p->b[s] != mine) continue;
        int before = 0, passed = 1;
        for (int q = r + up; q >= 0 && q < 8; q += up) {
            if (is(p, f, q, mine)) before = 1;
            if (is(p, f - 1, q, yours) || is(p, f, q, yours) || is(p, f + 1, q, yours)) passed = 0;
        }
        if (before) e += number[DOUBLED];
        if (!on[f] && !on[f + 2]) e += number[ALONE];
        else if (is(p, f - 1, r, mine) || is(p, f + 1, r, mine) || is(p, f - 1, r - up, mine) || is(p, f + 1, r - up, mine)) e += number[BESIDE];
        int come = side ? 7 - r : r;
        if (passed && !before) {
            e += number[PASSED + come];
            if (come * 8 + f > furthest) { furthest = come * 8 + f; at = s + 8 * up; }     /* (of two on one rank the one on the right) */
        }
    }
    if (furthest) {
        e += number[OURKING + far(king, at)] + number[THEIRKING + far(other, at)];
        int needs = side ? rank(at) + 1 : 8 - rank(at), pieces = 0;     /* can nobody stop it? */
        if (needs == 6) needs = 5;
        for (int s = 0; s < 64; s++) if (p->b[s] > (side ^ 8) + 1 && p->b[s] < (side ^ 8) + 6) pieces = 1;
        if (phase < few_men && !pieces && far(other, (side ? 0 : 56) + file(at)) > needs + (p->side != side)) e += no_stop;
    }
    return e;
}
static int score(const Board *p) {
    int e = one_side(p, 0) - one_side(p, 8), king[2] = { 0, 0 };
    for (int s = 0; s < 64; s++) {
        e += worth[p->b[s]][s];
        if ((p->b[s] & 7) == 6) king[p->b[s] >> 3] = s;
    }
    e += near_king * 16 * (7 - far(king[0], king[1]));      /* one side had only its king: the other one's has to come near */
    return p->side ? -e : e;
}
static int same(const Board *p, const Board *q) {
    return !memcmp(p->b, q->b, 64) && p->side == q->side && p->castle == q->castle && p->ep == q->ep;
}

static int search(int ply, int depth, int a, int b) {
    Board *p = &game[now + ply];
    Move l[256];
    nodes++;
    if (ply == PLIES) return score(p);
    if (!depth) {
        int v = score(p);
        if (v >= b) return b;
        if (v > a) a = v;
    } else if (ply) {
        if (p->fifty >= 100) return 0;
        for (int back = 4; back <= p->fifty && back <= now + ply; back += 2) if (same(p, p - back)) return 0;
    }
    int n = moves(p, l, !depth), any = 0;
    for (int i = 1; i < n; i++) {           /* the biggest captures first, by the smallest piece: this changes nothing but the time */
        Move x = l[i];
        int j = i;
        #define WINS(x) ((p->b[(x).to] & 7) * 8 + (x).promo * 8 - (p->b[(x).from] & 7) * (p->b[(x).to] > 0))
        for (; j && WINS(l[j - 1]) < WINS(x); j--) l[j] = l[j - 1];
        l[j] = x;
    }
    for (int i = 0; i < n; i++) {
        made(p, l[i], p + 1);
        if (in_check(p + 1, p->side)) continue;
        any = 1;
        int check = in_check(p + 1, p->side ^ 8);
        int v = -search(ply + 1, depth ? depth - 1 + check : 0, -b, -a);
        if (v >= b) return b;
        if (v > a) a = v;
    }
    if (depth && !any) return in_check(p, p->side) ? ply - MATE : 0;
    return a;
}

void ref_worth(int piece, int square, int v) { worth[piece][square] = v; }
void ref_number(int which, int v) { number[which] = v; }
void ref_phase(int now_, int few, int stop, int near) { phase = now_; few_men = few; no_stop = stop; near_king = near; }
int ref_score(void) { return score(&game[now]); }
void ref_start(const unsigned char *b, int side, int castle, int ep, int fifty) {
    now = 0;
    memcpy(game[0].b, b, 64);
    game[0].side = side; game[0].castle = castle; game[0].ep = ep; game[0].fifty = fifty;
}
void ref_move(int from, int to, int promo) {
    made(&game[now], (Move){from, to, promo}, &game[now + 1]);
    now++;
}
int ref_search(int depth) { nodes = 0; return search(0, depth, -16000, 16000); }
long ref_nodes(void) { return nodes; }
