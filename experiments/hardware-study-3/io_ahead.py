#!/usr/bin/env python3
"""IO, the register that turns RAM off and the UART on, is worked out one step ahead. Is it always right?

    python3 experiments/hardware-study-3/io_ahead.py

From the fuses of MARL and MARH, as C (tools/fuses.py): every address MAR can hold, with every mix of
MARL_LD, MARH_LD and MAR_CNT, and every byte on the bus: 134 million cases. After the clock, IO must be
on exactly when the new address is $FEF0 to $FEFF. tools/sim.py tests the two chips apart, with one
random byte for each case; this is both together, with every byte. It also says what the new address
is, for the six mixes that steps use, against what the instruction set says.
"""
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'tools'))
import fuses

HARNESS = r'''
#include <stdio.h>
#include "gals.c"
static const int LOW[8] = {%(low)s}, HIGH[8] = {%(high)s};
int main(void) {
    static const char *mix[8] = {"none", "MARL_LD", "MARH_LD", "MARL_LD MARH_LD", "MAR_CNT", "MARL_LD MAR_CNT", "MARH_LD MAR_CNT", "all three"};
    for (int lines = 0; lines < 8; lines++) {
        long cases = 0, io_wrong = 0, mar_wrong = 0; int know = lines != 6 && lines != 7;
        for (unsigned mar = 0; mar < 65536; mar++) for (unsigned d = 0; d < 256; d++) {
            unsigned char nl[24] = {0}, nh[24] = {0};
            for (int i = 0; i < 8; i++) { reg[MARL][LOW[i]] = mar >> i & 1; reg[MARH][HIGH[i]] = mar >> (8 + i) & 1; }
            wire[W_D0] = d & 1; wire[W_D1] = d >> 1 & 1; wire[W_D2] = d >> 2 & 1; wire[W_D3] = d >> 3 & 1;
            wire[W_D4] = d >> 4 & 1; wire[W_D5] = d >> 5 & 1; wire[W_D6] = d >> 6 & 1; wire[W_D7] = d >> 7 & 1;
            wire[W_MARL_LD] = lines & 1; wire[W_MARH_LD] = lines >> 1 & 1; wire[W_MAR_CNT] = lines >> 2 & 1;
            settle_MARL(); settle_MARH(); settle_MARL(); settle_MARH();
            clock_MARL(nl); clock_MARH(nh);
            unsigned new = 0, want;
            for (int i = 0; i < 8; i++) new |= nl[LOW[i]] << i | nh[HIGH[i]] << (8 + i);
            int io = nh[%(io)d];
            switch (lines) {
            case 0: want = mar; break;
            case 1: want = (mar & 0xFF00) | d; break;
            case 2: want = (mar & 0xFF) | d << 8; break;
            case 3: want = 0xFE00 | d; break;
            case 4: want = (mar + 1) & 0xFFFF; break;
            case 5: want = d & 0x80 ? 0xFE00 | (d & 15) : mar; break;      /* FETCH */
            default: want = new;
            }
            cases++;
            if (new != want) mar_wrong++;
            if (io != (new >= 0xFEF0 && new <= 0xFEFF)) io_wrong++;
        }
        printf("%%-18s %%ld cases: IO wrong in %%ld, %%s\n", mix[lines], cases, io_wrong,
               know ? (mar_wrong ? "THE ADDRESS IS WRONG in some" : "the new address is right in all") : "(no step uses this mix)");
    }
    return 0;
}
'''


def pins(chip, first):
    f = fuses.Fuses(chip)
    reg = {f.wire[pin]: pin for pin, registered, *_ in f.outputs if registered}
    return [reg[f'A{first + i}'] for i in range(8)], reg.get('IO')


def main():
    low, _ = pins('MARL', 0)
    high, io = pins('MARH', 8)
    with tempfile.TemporaryDirectory() as tmp:
        chips = [fuses.Fuses(name) for name in ('SEQ', 'PCL', 'PCH', 'MARL', 'MARH', 'ALUL', 'ALUH', 'CTL')]
        open(os.path.join(tmp, 'gals.c'), 'w').write(fuses.as_c(chips))
        open(os.path.join(tmp, 'io.c'), 'w').write(HARNESS % dict(low=', '.join(map(str, low)), high=', '.join(map(str, high)), io=io))
        subprocess.run(['cc', '-O2', '-w', '-o', os.path.join(tmp, 'io'), os.path.join(tmp, 'io.c')], check=True)
        subprocess.run([os.path.join(tmp, 'io')], check=True)


if __name__ == '__main__':
    main()
