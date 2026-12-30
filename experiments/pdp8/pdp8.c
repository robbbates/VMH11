/* A PDP-8 in plain C, with counters: what OS/8 asks of a processor. For notes/pdp8-study.md.

     cc -O2 -o pdp8 pdp8.c
     ./pdp8 [-e] [-m fields] [-h counts.txt] session.txt disk.rk05 [disk2.rk05]     (the disks are changed: use copies)

   It has what the ROM would have: the basic instructions, 1 to 8 fields of 4,096 words, the console (03 and 04), one RK8E
   disk (74), interrupts, and with -e the extended arithmetic of a PDP-8/I (mode A). Written from DEC's handbook; where that
   leaves an answer open it does as SIMH's PDP-8.

   The session is the keys to type, a line at a time. A line goes in when the program has nothing to do but wait for a key.
   A line "@name" closes the job before it and names the next, and "~n" lets n million instructions pass first.
   ^C and the like are written with a hat. After each job its counts are added to the file that -h names. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef unsigned short W;
static W M[32768];
static int pc, ac, l, mq, ifld, dfld, ib, sf, ion, iondelay, inhibit, sr;
static int kflag, kbuf, tflag, tdue = -1, kie = 1, eae, sc, gtf;
static int rksta, rkcmd, rkda, rkma, fields = 8;
static FILE *disk[4], *out;
static unsigned long long n, hist[4096], c[32], fieldpc[8], secread, secwrite, touched[8];
enum { INDIR0, INDIRC, AUTO, CROSS, JUMP, JUMPSAMEPAGE, SKIP, SKIPTAKEN, INTS, DFNOTIF, FETCHSTORE, KSF, JMSN, BACK, FIELD7 };
static const char *cname[] = {"indirect through page 0","indirect through this page","auto-index","ran on into the next page",
  "JMP and JMS","of them, to the page they stand in","skips asked","skips taken","interrupts","data in another field","stores near PC",
  "KSF","JMS","JMP backwards","loads and stores in field 7"};
static unsigned char seen[32768];

static void rk(void)                                    /* a transfer, done at once */
{
    int f = (rkcmd >> 9) & 7, d = (rkcmd >> 1) & 3, sec = ((rkcmd & 1) << 12) | rkda, words = (rkcmd & 0100) ? 128 : 256, i;
    int fld = ((rkcmd >> 3) & 7) << 12;
    unsigned char b[512];
    if (!disk[d]) { rksta |= 04000 | 0200 | 2; return; }
    if ((sec >> 5) >= 203) { rksta |= 04000 | 2; return; }
    if (f == 0 || f == 1) {
        memset(b, 0, 512); fseek(disk[d], sec * 512L, SEEK_SET); if (fread(b, 1, 512, disk[d])) {}
        for (i = 0; i < words; i++) { M[fld | rkma] = (b[2*i] | b[2*i+1] << 8) & 07777; rkma = (rkma + 1) & 07777; }
        secread++;
    } else if (f == 4 || f == 5) {
        memset(b, 0, 512);
        for (i = 0; i < words; i++) { b[2*i] = M[fld | rkma]; b[2*i+1] = M[fld | rkma] >> 8; rkma = (rkma + 1) & 07777; }
        fseek(disk[d], sec * 512L, SEEK_SET); fwrite(b, 1, 512, disk[d]);
        secwrite++;
    }
    rksta |= 04000;
}

static int irq(void) { return (kie && (kflag || tflag)) || ((rkcmd & 0400) && (rksta & 04177)); }
static void skip(int yes) { c[SKIP]++; if (yes) { pc = (pc + 1) & 07777; c[SKIPTAKEN]++; } }

static void iot(int ir)
{
    int dev = (ir >> 3) & 077, p = ir & 7, t;
    if (dev == 0) switch (p) {
        case 0: skip(ion); ion = 0; return;
        case 1: ion = 1; iondelay = 1; return;
        case 2: ion = 0; return;
        case 3: skip(irq()); return;
        case 4: ac = (l << 11) | (gtf << 10) | (irq() << 9) | (ion << 7) | sf; return;
        case 5: gtf = (ac >> 10) & 1; ib = (ac >> 3) & 7; dfld = ac & 7; l = ac >> 11; ion = 1; inhibit = 1; return;
        case 6: skip(gtf); return;
        case 7: ac = l = gtf = 0; ion = kflag = tflag = 0; kie = 1; rksta = rkcmd = rkda = rkma = 0; return;
    }
    if (dev >= 020 && dev <= 027) {
        if (p >= 1 && p <= 3) { if (p & 1) dfld = dev & 7; if (p & 2) { ib = dev & 7; inhibit = 1; } }
        else if (p == 4) switch (dev & 7) {
            case 1: ac |= dfld << 3; break;
            case 2: ac |= ifld << 3; break;
            case 3: ac |= sf; break;
            case 4: ib = (sf >> 3) & 7; dfld = sf & 7; inhibit = 1; break;
        }
        return;
    }
    if (dev == 3) switch (p) {
        case 0: kflag = 0; return;
        case 1: c[KSF]++; skip(kflag); return;
        case 2: kflag = 0; ac = 0; return;
        case 4: ac |= kbuf; return;
        case 5: kie = ac & 1; return;
        case 6: kflag = 0; ac = kbuf; return;
    }
    if (dev == 4) switch (p) {
        case 0: tflag = 1; return;
        case 1: skip(tflag); return;
        case 2: tflag = 0; return;
        case 5: skip(kie && (kflag || tflag)); return;
        case 6: tflag = 0;      /* fall through */
        case 4: t = ac & 0177; if (t && t != 0177 && out) { putc(t, out); fflush(out); } tdue = 16; return;
    }
    if (dev == 074) switch (p) {
        case 1: skip(rksta & 04177); return;
        case 2: if ((ac & 3) == 1) rkcmd = rkma = rkda = 0; rksta = (ac & 3) == 2 ? 04000 | (disk[(rkcmd >> 1) & 3] ? 0 : 0202) : 0; ac = 0; return;
        case 3: rkda = ac; ac = 0; if (((rkcmd >> 9) & 7) == 2 || ((rkcmd >> 9) & 7) == 3) rksta |= 04000; else rk(); return;
        case 4: rkma = ac; ac = 0; return;
        case 5: ac = (rksta & ~02200) | (disk[(rkcmd >> 1) & 3] ? 0 : 0200); return;
        case 6: rkcmd = ac; ac = 0; rksta = 0; return;
    }
    /* any other device is not there: nothing happens, and no skip */
}

static void group3(int ir)
{
    int t = mq; long v; int k;
    if (ir & 0200) ac = 0;
    if (ir & 020) { mq = ac; ac = 0; }
    if (ir & 0100) ac |= t;
    if (!eae) return;
    if (ir & 040) ac |= sc;
#define ARG (M[ifld << 12 | pc])
#define NEXT (pc = (pc + 1) & 07777)
    switch ((ir >> 1) & 7) {
    case 1: sc = ~ARG & 037; NEXT; break;
    case 2: v = (long)mq * ARG + ac; ac = v >> 12; mq = v & 07777; l = 0; sc = 014; NEXT; break;
    case 3: k = ARG; NEXT;
        if (ac >= k) { l = 1; mq = ((mq << 1) & 07777) | 1; sc = 0; }
        else { v = ((long)ac << 12) | mq; mq = v / k; ac = v % k; l = 0; sc = 015; }
        break;
    case 4: v = ((long)(l << 12 | ac) << 12) | mq;
        for (sc = 0; (v & 017777777) != 0 && (v & 040000000) == ((v << 1) & 040000000); sc++) v <<= 1;
        l = (v >> 24) & 1; ac = (v >> 12) & 07777; mq = v & 07777; sc &= 037; break;
    case 5: k = (ARG & 037) + 1; NEXT; v = ((long)(l << 12 | ac) << 12) | mq; v = k > 25 ? 0 : v << k;
        l = (v >> 24) & 1; ac = (v >> 12) & 07777; mq = v & 07777; sc = 0; break;
    case 6: k = (ARG & 037) + 1; NEXT; l = ac >> 11; v = ((long)ac << 12) | mq; if (l) v |= ~077777777L; v >>= k > 25 ? 25 : k;
        ac = (v >> 12) & 07777; mq = v & 07777; sc = 0; break;
    case 7: k = (ARG & 037) + 1; NEXT; v = ((long)ac << 12) | mq; v = k > 24 ? 0 : v >> k;
        ac = (v >> 12) & 07777; mq = v & 07777; l = 0; sc = 0; break;
    }
}

static void step(void)
{
    int here, ir, op, a, f, t;
    if (tdue >= 0 && tdue-- == 0) tflag = 1;
    if (ion && !iondelay && !inhibit && irq()) {
        sf = ifld << 3 | dfld; ifld = ib = dfld = 0; ion = 0; M[0] = pc; pc = 1; c[INTS]++;
    }
    iondelay = 0;
    here = ifld << 12 | pc; ir = M[here]; n++; hist[ir]++; fieldpc[ifld]++; seen[here] = 1;
    if ((pc & 0177) == 0177) c[CROSS]++;
    pc = (pc + 1) & 07777; op = ir >> 9;
    if (op < 6) {
        a = (ir & 0177) | ((ir & 0200) ? here & 07600 : 0); f = ifld;
        if (ir & 0400) {
            c[(ir & 0200) ? INDIRC : INDIR0]++;
            t = f << 12 | a;
            if ((a & 07770) == 010) { M[t] = (M[t] + 1) & 07777; c[AUTO]++; }
            a = M[t]; if (op < 4) { f = dfld; if (dfld != ifld) c[DFNOTIF]++; }
        }
        t = f << 12 | a;
        if (op < 4 && f == 7) c[FIELD7]++;
        if (t < fields << 12) seen[t] = 1;
#define RD(x) ((x) < fields << 12 ? M[x] : 0)
#define WR(x, v) do { if ((x) < fields << 12) M[x] = (v); } while (0)
        switch (op) {
        case 0: ac &= RD(t); break;
        case 1: ac += RD(t); if (ac > 07777) { ac &= 07777; l ^= 1; } break;
        case 2: WR(t, (RD(t) + 1) & 07777); c[SKIP]++; if (RD(t) == 0) { pc = (pc + 1) & 07777; c[SKIPTAKEN]++; } break;
        case 3: WR(t, ac); ac = 0; break;
        case 4: ifld = ib; inhibit = 0; WR(ifld << 12 | a, pc); c[JUMP]++; c[JMSN]++; if ((a >> 7) == ((here & 07777) >> 7)) c[JUMPSAMEPAGE]++;
                pc = (a + 1) & 07777; break;
        case 5: ifld = ib; inhibit = 0; c[JUMP]++; if ((a >> 7) == ((here & 07777) >> 7)) c[JUMPSAMEPAGE]++; if (a <= (here & 07777)) c[BACK]++;
                pc = a; break;
        }
    } else if (op == 6) iot(ir);
    else if (!(ir & 0400)) {                            /* group 1 */
        if (ir & 0200) ac = 0;
        if (ir & 0100) l = 0;
        if (ir & 040) ac ^= 07777;
        if (ir & 020) l ^= 1;
        if (ir & 1) { ac++; if (ac > 07777) { ac = 0; l ^= 1; } }
        t = l << 12 | ac;
        switch ((ir >> 1) & 7) {
        case 1: ac = ((ac << 6) | (ac >> 6)) & 07777; break;                                    /* BSW */
        case 2: t = ((t << 1) | (t >> 12)) & 017777; l = t >> 12; ac = t & 07777; break;        /* RAL */
        case 3: t = ((t << 2) | (t >> 11)) & 017777; l = t >> 12; ac = t & 07777; break;        /* RTL */
        case 4: t = ((t >> 1) | (t << 12)) & 017777; l = t >> 12; ac = t & 07777; break;        /* RAR */
        case 5: t = ((t >> 2) | (t << 11)) & 017777; l = t >> 12; ac = t & 07777; break;        /* RTR */
        }
    } else if (!(ir & 1)) {                             /* group 2 */
        t = ((ir & 0100) && (ac & 04000)) || ((ir & 040) && ac == 0) || ((ir & 020) && l);
        if (ir & 010) t = !t;
        if (ir & 0170) skip(t);
        if (ir & 0200) ac = 0;
        if (ir & 4) ac |= sr;
        if (ir & 2) { printf("\n[halted at %o%04o]\n", ifld, (pc - 1) & 07777); exit(2); }
    } else group3(ir);
}

static void report(const char *name, const char *file)
{
    static int no; int i; FILE *f;
    unsigned long long used = 0;
    for (i = 0; i < 32768; i++) if (seen[i]) { touched[i >> 12]++; }
    if (file && n) {
        f = fopen(file, no++ ? "a" : "w");
        fprintf(f, "@ %s: %llu instructions, %llu sectors read, %llu written\n", name, n, secread, secwrite);
        for (i = 0; i < 15; i++) fprintf(f, "C %llu %s\n", c[i], cname[i]);
        for (i = 0; i < 8; i++) if (touched[i]) fprintf(f, "F %d %llu instructions, %llu words touched\n", i, fieldpc[i], touched[i]);
        for (i = 0; i < 4096; i++) if (hist[i]) fprintf(f, "%04o %llu\n", i, hist[i]);
        fclose(f);
    }
    (void)used;
    n = secread = secwrite = 0; memset(hist, 0, sizeof hist); memset(c, 0, sizeof c); memset(fieldpc, 0, sizeof fieldpc);
    memset(touched, 0, sizeof touched); memset(seen, 0, sizeof seen);
}

int main(int argc, char **argv)
{
    char line[256], name[256] = "start", *k = 0; const char *hf = 0; FILE *s; int i = 1, d = 0;
    int low = 4096, high = 0;
    unsigned long long quiet = 0, lastksf = 0, limit = 0, total = 0;
    out = stdout;
    for (; i < argc && argv[i][0] == '-'; i++) {
        if (argv[i][1] == 'e') eae = 1;
        if (argv[i][1] == 'm') fields = atoi(argv[++i]);
        if (argv[i][1] == 'h') hf = argv[++i];
    }
    if (!(s = fopen(argv[i++], "r"))) return 1;
    for (; i < argc; i++) if (!(disk[d++] = fopen(argv[i], "r+b"))) { perror(argv[i]); return 1; }
    rk(); pc = 0; rksta = 04000;                        /* the first sector to 0, and start there: as the key on the panel did */
    rkma = 0;
    for (;;) {
        /* waiting for a key: in the last 1000 instructions 120 KSFs, or, with interrupts on, never out of the same 40 words */
        if (pc < low) low = pc;
        if (pc > high) high = pc;
        if (!kflag && total - quiet >= 1000) {
            int idle = (c[KSF] - lastksf >= 120 || (ion && high - low < 40)) && tdue < 0;
            low = 4096; high = 0;
            quiet = total; lastksf = c[KSF];
            if (total < limit) idle = 0;
            if (idle) {
                while (!k || !*k) {
                    if (!fgets(line, sizeof line, s)) { report(name, hf); printf("\n"); return 0; }
                    k = line;
                    if (*line == '#') { k = 0; continue; }
                    if (*line == '@') { report(name, hf); lastksf = 0; line[strcspn(line, "\n")] = 0; strcpy(name, line + 1); k = 0; continue; }
                    if (*line == '~') { limit = total + atoi(line + 1) * 1000000ULL; k = 0; break; }
                }
                if (k) {
                    int ch = *k++;
                    if (ch == '\n') ch = '\r';
                    if (ch == '^' && *k) ch = *k++ & 037;
                    if (ch == '\\' && *k == 'n') { k++; if (*k == '\n') k++; continue; }     /* no Return at the end of this line */
                    kbuf = ch | 0200; kflag = 1; quiet = total;
                }
            }
        }
        step(); total++;
        if (total > 600000000ULL) { printf("\n[too long]\n"); report(name, hf); return 3; }
    }
}
