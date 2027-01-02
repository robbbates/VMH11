// Places the cells and inputs of one design in an ATF1504AS (PLCC-44), and routes them through the chip's switches. atf1504.py writes the problem, and runs this.
//
//   place PROBLEM SEED SECONDS WEIGHT      WEIGHT: how much the order of the pins counts beside the routing, 0.15 say
//
// It begins with a place made up at random and makes small changes, at first also for the worse (simulated annealing). The cost: 8 for every broken rule,
// 4 for every signal that finds no way into a block, and a little for pins of a group that are far apart.
#include <bits/stdc++.h>
using namespace std;
// A signal: 0-63 the cell of a function, 64-127 the pin of an input, 128-191 the pin that the cell of a function has, 192 and 193 the two clock pins
struct Fn { bool pin = 0, lend = 0; int borrow = 0; vector<int> need; } fn[64];
int ni; vector<int> opt[4][132], groups[16]; int ng, pin[66]; mt19937 R;
int cell[64], at[64], pad[64];                 // cell[c]: the function there. at[f]: its cell. pad[i]: the cell whose pin input i has, or 64 = C2, 65 = E1
int padsig(int p) { return p < 64 ? 64 + p : p == 64 ? 130 : 131; }
int line(int s) { return s < 64 ? at[s] : s < 128 ? padsig(pad[s - 64]) : s < 192 ? 64 + at[s - 128] : 129 + s - 192; }
int owner[40]; bool seen[40]; int fan[4];
bool way(int b, const vector<int>& s, int i) {
    for (int w : opt[b][s[i]]) if (!seen[w]) { seen[w] = 1; if (owner[w] < 0 || way(b, s, owner[w])) { owner[w] = i; return 1; } }
    return 0;
}
double route() {
    double c = 0;
    for (int b = 0; b < 4; b++) {
        bitset<132> n; for (int m = b * 16; m < b * 16 + 16; m++) for (int s : fn[cell[m]].need) n[line(s)] = 1;
        vector<int> s; for (int i = 0; i < 132; i++) if (n[i]) s.push_back(i);
        fan[b] = s.size(); fill(owner, owner + 40, -1);
        for (size_t i = 0; i < s.size(); i++) { memset(seen, 0, 40); if (!way(b, s, i)) c += 4; }
    }
    return c;
}
double rules() {
    double c = 0; bool lent[64] = {0};
    for (int f = 0; f < 64; f++) {
        if (fn[f].pin && !pin[at[f]]) c += 8;
        for (int j = 1; j <= fn[f].borrow; j++) {          // it borrows products of the cells just before it, in the same half of a block
            int q = at[f] - j; if (q < 0 || q / 8 != at[f] / 8) { c += 8; continue; }
            if (!fn[cell[q]].lend || lent[q]) c += 8; lent[q] = 1;
        }
    }
    for (int i = 0; i < ni; i++) if (pad[i] < 64) { if (!pin[pad[i]]) c += 8; if (fn[cell[pad[i]]].pin) c += 8; }
    return c;
}
double order() {
    double c = 0; auto where = [&](int s) { return pin[s < 64 ? at[s] : pad[s - 64]]; };
    for (int g = 0; g < ng; g++) for (size_t i = 1; i < groups[g].size(); i++) { int d = abs(where(groups[g][i - 1]) - where(groups[g][i])); c += min(d, 44 - d) - 1; }
    return c;
}
int main(int, char** av) {
    ifstream f(av[1]); int n, v;
    for (int b = 0; b < 4; b++) for (int s = 0; s < 40; s++) { f >> n; while (n--) { f >> v; opt[b][v].push_back(s); } }
    for (int i = 0; i < 66; i++) f >> pin[i];
    for (auto& g : fn) { f >> g.pin >> g.lend >> g.borrow >> n; while (n--) { f >> v; g.need.push_back(v); } }
    f >> ni >> ng; for (int g = 0; g < ng; g++) { f >> n; while (n--) { f >> v; groups[g].push_back(v); } }
    R.seed(atoi(av[2])); double secs = atof(av[3]), weight = atof(av[4]);
    iota(cell, cell + 64, 0); shuffle(cell, cell + 64, R); for (int i = 0; i < 64; i++) at[cell[i]] = i;
    vector<int> spots; for (int i = 0; i < 66; i++) if (pin[i]) spots.push_back(i);
    shuffle(spots.begin(), spots.end(), R); for (int i = 0; i < ni; i++) pad[i] = spots[i];
    auto cost = [&] { return rules() + route() + weight * order(); };
    double c = cost(), best = 1e9, T = 3; auto t0 = chrono::steady_clock::now(); string out;
    for (long k = 0;; k++) {
        double el = chrono::duration<double>(chrono::steady_clock::now() - t0).count(); if (el > secs) break;
        T = 3 * pow(0.02, el / secs);
        int a = R() % 64, b = R() % 64, i = -1, j = -1, old = 0, to = 0; bool cells = R() % 10 < 6;
        if (cells) { if (R() % 4 == 0) { int q; do q = R() % 64; while (!fn[q].pin); a = at[q]; } if (a == b) continue; swap(cell[a], cell[b]); at[cell[a]] = a; at[cell[b]] = b; }
        else { i = R() % ni; old = pad[i]; to = spots[R() % spots.size()]; if (to == old) continue; for (int q = 0; q < ni; q++) if (pad[q] == to) j = q; pad[i] = to; if (j >= 0) pad[j] = old; }
        double c2 = cost();
        if (c2 <= c || uniform_real_distribution<double>(0, 1)(R) < exp((c - c2) / T)) {
            c = c2;
            if (c < best - 1e-9) {
                best = c; ostringstream o; double r = rules(), w = route();
                o << "# " << r << " for broken rules, " << w << " for signals with no way in, " << order() << " for the order of the pins. Signals into each block: " << fan[0] << " " << fan[1] << " " << fan[2] << " " << fan[3] << "\n";
                for (int m = 0; m < 64; m++) o << cell[m] << " "; o << "\n"; for (int q = 0; q < ni; q++) o << pad[q] << " "; o << "\n"; out = o.str();
            }
        } else if (cells) { swap(cell[a], cell[b]); at[cell[a]] = a; at[cell[b]] = b; } else { pad[i] = old; if (j >= 0) pad[j] = to; }
    }
    cout << out;
}
