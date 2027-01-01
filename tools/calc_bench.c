/* The model as a library, for tools/test_calc.py: it plays the calculator's ROM key by key.

   cc -O2 -shared -fPIC -o build/calc_bench.so tools/calc_bench.c

   The editor's bench does nearly all of it. This adds one thing: to run one routine of the ROM, with the numbers that the test puts
   into its cells. So a sine can be tried at some thousand places without a key for each digit. */
#include "edit_bench.c"

/* Run the routine at entry, whose way back is in the cells from r on, until it comes back, to address home. Gives the steps that took, or -1 if it went to fail */
long long cb_call(unsigned entry, unsigned r, unsigned home, unsigned fail, unsigned long long most) {
    unsigned long long from = steps;
    ram[0xFE00 + r] = home >> 8;
    ram[0xFE01 + r] = home & 255;
    s = FETCH; pc = entry;
    while (steps - from < most) {
        step();
        if (s == FETCH && pc == home) return steps - from;
        if (s == FETCH && pc == fail) { step(); while (s != FETCH) step(); return -1; }
    }
    return -2;
}
