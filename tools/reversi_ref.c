/* A plain Reversi search, for tools/test_reversi.py: what Reversi's ROM is held against.

   cc -O2 -shared -fPIC -o build/reversi_ref.so tools/reversi_ref.c

   It has nothing of what makes the ROM's search fast: no table of positions, no order of moves, no rows that are
   kept up to date. It is alpha-beta as the books have it, over the same evaluation, so it has to come to the
   same scores. The tables come from tools/test_reversi.py, which works them out from rows.asm by itself. */
#include <stdint.h>
#include <string.h>

#define X 0x40
#define O 0x80
static uint8_t board[256];
static int8_t table[10][6561];
static struct { int kind, long_, sq[8]; } row[38];
static int rows;
long long nodes;

void ref_table(int kind, const int8_t *from) { memcpy(table[kind], from, 6561); }
void ref_row(int kind, int n, const uint8_t *sq) { row[rows].kind = kind; row[rows].long_ = n; for (int i = 0; i < n; i++) row[rows].sq[i] = sq[i]; rows++; }

static int play(int s, int me, uint8_t *turned) {
    static const int way[8] = { -17, -16, -15, -1, 1, 15, 16, 17 };
    int n = 0;
    if (board[s]) return 0;
    for (int w = 0; w < 8; w++) {
        int at = s + way[w], from = n;
        while (board[at] == X + O - me) { turned[n++] = at; at += way[w]; }
        if (board[at] != me) n = from;
    }
    return n;
}

static int count(int me) {
    int d = 0;
    for (int s = 0x11; s < 0x89; s++) if (board[s]) d += board[s] == me ? 1 : -1;
    return d;
}

static int eval(int me) {               /* 128 is even, 2 is a disc: see EVAL */
    int sum = 0;
    for (int i = 0; i < rows; i++) {
        int x = 0;
        for (int j = row[i].long_; j--;) { int b = board[row[i].sq[j]]; x = x * 3 + (b == X ? 2 : b == O ? 0 : 1); }
        sum += table[row[i].kind][x];
    }
    int v = 128 + ((sum + 1) >> 1);
    v = v < 2 ? 2 : v > 254 ? 254 : v;
    return me == X ? v : 256 - v;
}

static int end(int me) {                /* the game is over */
    int d = count(me), empty = 0;
    for (int r = 1; r < 9; r++) for (int c = 1; c < 9; c++) empty += !board[16 * r + c];
    if (d > 0) d += empty;
    if (d < 0) d -= empty;
    d = 128 + 2 * d;
    return d < 1 ? 1 : d > 255 ? 255 : d;
}

static int search(int me, int depth, int alpha, int beta, int passed) {
    uint8_t turned[32];
    int any = 0;
    nodes++;
    if (!depth) return eval(me);
    for (int r = 1; r < 9; r++) for (int c = 1; c < 9; c++) {
        int s = 16 * r + c, n = play(s, me, turned);
        if (!n) continue;
        any = 1;
        board[s] = me;
        for (int i = 0; i < n; i++) board[turned[i]] = me;
        int v = 256 - search(X + O - me, depth - 1, 256 - beta, 256 - alpha, 0);
        board[s] = 0;
        for (int i = 0; i < n; i++) board[turned[i]] = X + O - me;
        if (v > alpha) alpha = v;
        if (alpha >= beta) return alpha;
    }
    if (any) return alpha;
    if (passed) return end(me);
    return 256 - search(X + O - me, depth, 256 - beta, 256 - alpha, 1);
}

int ref_search(const uint8_t *from, int me, int depth, int alpha, int beta) {
    memcpy(board, from, 256);
    nodes = 0;
    return search(me, depth, alpha, beta, 0);
}
