/* Runs a FLEX program (a .CMD file) on the reference 6809 in tools/m6809_ref.h, with FLEX's console routines done
   here, by this program. It is for trying the reference on programs that check a 6809, such as W. Schwotzer's
   CPUTEST, which he checked on a real 6809 (it is on flexemu's disk source.dsk).

       cc -O2 -o /tmp/m6809_cmd tools/m6809_cmd.c
       python3 tools/flexdisk.py get source.dsk CPUTEST.CMD /tmp/CPUTEST.CMD
       /tmp/m6809_cmd /tmp/CPUTEST.CMD

   FLEX's routines that are done here: WARMS (the end), GETCHR (reads this computer's input), PUTCHR, PSTRNG, PCRLF,
   OUTHEX, OUTDEC and OUT2HS. A jump to any other address in $CD00-$CDFF stops it, with the address named. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include "m6809_ref.h"

static void putch(int c) { if (c == '\r') putchar('\n'); else if (c != '\n' && c != 0) putchar(c); }
static void crlf(void) { putch('\r'); }
static void rts(void) { R.pc = pull16(&R.s); }

int main(int argc, char **argv) {
    if (argc < 2) { fprintf(stderr, "usage: m6809_cmd FILE.CMD [most instructions]\n"); return 2; }
    long most = argc > 2 ? atol(argv[2]) : 100000000;
    FILE *f = fopen(argv[1], "rb");
    if (!f) { perror(argv[1]); return 2; }
    /* A .CMD is records: $02, the address (two bytes), the count, the bytes; $16 and the address to start at */
    int c, start = -1;
    while ((c = getc(f)) != EOF) {
        if (c == 0x02) {
            int hi = getc(f), lo = getc(f), n = getc(f);
            for (int at = hi << 8 | lo; n-- > 0; at++) rmem[at & 0xFFFF] = getc(f);
        } else if (c == 0x16) {
            int hi = getc(f), lo = getc(f);
            start = hi << 8 | lo;
        }
    }
    fclose(f);
    if (start < 0) { fprintf(stderr, "no address to start at\n"); return 2; }
    R.pc = start; R.s = 0xC07F; R.dp = 0; R.cc = CI | CF;
    long done = 0, cycles = 0;
    while (done < most) {
        if ((R.pc & 0xFF00) == 0xCD00) {
            switch (R.pc) {
            case 0xCD03: printf("\n[WARMS after %ld instructions, %ld cycles]\n", done, cycles); return 0;
            case 0xCD15: c = getchar(); R.a = c == EOF ? 0x0D : c == '\n' ? 0x0D : c; rts(); continue;    /* GETCHR */
            case 0xCD18: putch(R.a & 0x7F); rts(); continue;                                         /* PUTCHR */
            case 0xCD1E: crlf(); for (uint16_t at = R.x; rmem[at] != 4; at++) putch(rmem[at] & 0x7F); rts(); continue;
            case 0xCD24: crlf(); rts(); continue;                                                    /* PCRLF */
            case 0xCD36: printf("%02X", rmem[R.x]); rts(); continue;                                 /* OUTHEX */
            case 0xCD39: printf(R.b ? "%5u" : "%u", rd16(R.x)); rts(); continue;                     /* OUTDEC */
            case 0xCD3C: printf("%02X ", rmem[R.x]); R.x++; rts(); continue;                         /* OUT2HS */
            default: printf("\n[a FLEX routine that is not done here: $%04X]\n", R.pc); return 1;
            }
        }
        int n = ref_step();
        if (n == BAD) {
            printf("\n[no such instruction at $%04X: %02X %02X %02X]\n", R.pc, rmem[R.pc], rmem[(uint16_t)(R.pc + 1)],
                   rmem[(uint16_t)(R.pc + 2)]);
            return 1;
        }
        done++; cycles += n;
    }
    printf("\n[stopped after %ld instructions]\n", done);
    return 1;
}
