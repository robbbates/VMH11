#!/usr/bin/env python3
"""Put VMH11's counters into SIMH's PDP-11, so that a run says what it was made of.

    git clone https://github.com/open-simh/simh        (tried with its commit 87eb7d5e, of July 2026)
    python3 simh-counters.py simh
    make -C simh pdp11 TESTS=0
    VMH_HIST=hist.txt VMH_PC=pc.txt simh/BIN/pdp11 session-eis.ini

Each time the simulator stops (session-*.ini stops it after every job) it adds a block to the file
that VMH_HIST names: "@ n" with the totals so far, then
    T n count           traps, by SIMH's number: 6 is "no such instruction", 10 is TRAP, a system call
    P page count        instructions by PC's high byte
    D address r w       a device register or PS: times read, times written
    I word count        the instruction words that touched one
    word count          every instruction word that came, in octal
The totals: instructions, interrupts taken, WAITs, how often PC ran on over a page (seqcross), jumps
taken and how many of them went backwards, words read from and written to the RK disk, and its
transfers. VMH_PC names a second file, with the instructions by their address, for where.py.
mix.py, cost.py and times.py read the first file.

It changes three of SIMH's files, a few lines each, and nothing about what the simulator does."""
import sys, os

def patch(path, changes):
    s = open(path, newline='').read()               # (SIMH's files end their lines with CR LF: keep that)
    nl = '\r\n' if '\r\n' in s else '\n'
    for old, new in changes:
        old, new = old.replace('\n', nl), new.replace('\n', nl)
        if old not in s: sys.exit('%s is not as this script knows it: %r not found' % (path, old[:60]))
        s = s.replace(old, new, 1)
    open(path, 'w', newline='').write(s)

CPU = [
('''t_stat sim_instr (void)
{
int abortval, i;''',
'''/* ---- VMH11's counters: experiments/unix/simh-counters.py in github.com/robbbates/VMH11 put them here */
unsigned long long vm_hist[65536];              /* by the instruction's word */
unsigned long long vm_pcpage[256];              /* by PC's high byte */
unsigned long long vm_pc[32768];                /* by PC, for the file named by VMH_PC */
unsigned long long vm_insts, vm_traps[64], vm_ints, vm_waits;
unsigned long long vm_seqcross, vm_jumps, vm_backjumps;
unsigned long long vm_rdwords, vm_wrwords, vm_xfers;
unsigned long long vm_ior[4096], vm_iow[4096], vm_ioir[65536];   /* device registers read and written, and by which instruction */
int32 vm_ir;
static int32 vm_prev_pc = -1;
static int vm_dumpno = 0;
static void vm_dump (void)
{
const char *name = getenv ("VMH_HIST");
FILE *f;
int i;
if (name == NULL) return;
f = fopen (name, vm_dumpno ? "a" : "w");
if (f == NULL) return;
fprintf (f, "@ %d insts %llu ints %llu waits %llu seqcross %llu jumps %llu backjumps %llu rdwords %llu wrwords %llu xfers %llu\\n",
    vm_dumpno++, vm_insts, vm_ints, vm_waits, vm_seqcross, vm_jumps, vm_backjumps, vm_rdwords, vm_wrwords, vm_xfers);
for (i = 0; i < 64; i++) if (vm_traps[i]) fprintf (f, "T %d %llu\\n", i, vm_traps[i]);
for (i = 0; i < 256; i++) if (vm_pcpage[i]) fprintf (f, "P %d %llu\\n", i, vm_pcpage[i]);
for (i = 0; i < 4096; i++) if (vm_ior[i] || vm_iow[i]) fprintf (f, "D %06o %llu %llu\\n", 0160000 + 2 * i, vm_ior[i], vm_iow[i]);
for (i = 0; i < 65536; i++) if (vm_ioir[i]) fprintf (f, "I %06o %llu\\n", i, vm_ioir[i]);
for (i = 0; i < 65536; i++) if (vm_hist[i]) fprintf (f, "%06o %llu\\n", i, vm_hist[i]);
fclose (f);
name = getenv ("VMH_PC");                               /* the same blocks, by PC */
if (name == NULL) return;
f = fopen (name, vm_dumpno > 1 ? "a" : "w");
if (f == NULL) return;
fprintf (f, "@ %d\\n", vm_dumpno - 1);
for (i = 0; i < 32768; i++) if (vm_pc[i]) fprintf (f, "%06o %llu\\n", 2 * i, vm_pc[i]);
fclose (f);
}

t_stat sim_instr (void)
{
int abortval, i;'''),
# a trap or an interrupt is taken
('''        wait_state = 0;                                 /* exit wait state */
        STACKFILE[cm] = SP;''',
'''        if (trapnum == TRAP_V_MAX) vm_ints++; else vm_traps[trapnum & 63]++;
        vm_prev_pc = -1;
        wait_state = 0;                                 /* exit wait state */
        STACKFILE[cm] = SP;'''),
# an instruction is fetched
('''    IR = ReadE (PC | isenable);                         /* fetch instruction */
    sim_interval = sim_interval - 1;''',
'''    IR = ReadE (PC | isenable);                         /* fetch instruction */
    vm_ir = IR & 0177777; vm_hist[IR & 0177777]++; vm_insts++; vm_pcpage[(PC >> 8) & 0377]++; vm_pc[(PC >> 1) & 32767]++;
    if (vm_prev_pc >= 0) {
        int32 d = (PC - vm_prev_pc) & 0177777;          /* how far PC went in the last instruction */
        if (d >= 2 && d <= 6) { if ((PC ^ vm_prev_pc) & 0177400) vm_seqcross++; }
        else { vm_jumps++; if (d & 0100000) vm_backjumps++; }
        }
    vm_prev_pc = PC;
    sim_interval = sim_interval - 1;'''),
('''            case 1:                                     /* WAIT */
                wait_state = 1;''',
'''            case 1:                                     /* WAIT */
                vm_waits++;
                wait_state = 1;'''),
# the simulator stops
('''set_r_display (rs, cm);
return reason;
}''',
'''set_r_display (rs, cm);
vm_dump ();
return reason;
}'''),
]

RK = [
('''err = 0;
if (wc && (err == 0)) {                                 /* seek ok? */''',
'''err = 0;
{ extern unsigned long long vm_rdwords, vm_wrwords, vm_xfers;      /* VMH11's counters */
  vm_xfers++;
  if (uptr->FUNC == RKCS_WRITE) vm_wrwords += wc; else if (uptr->FUNC == RKCS_READ) vm_rdwords += wc; }
if (wc && (err == 0)) {                                 /* seek ok? */'''),
]

IO = [
('''t_stat iopageR (int32 *data, uint32 pa, int32 access)
{''',
'''t_stat iopageR (int32 *data, uint32 pa, int32 access)
{
{ extern unsigned long long vm_ior[], vm_ioir[]; extern int32 vm_ir; vm_ior[(pa >> 1) & 4095]++; vm_ioir[vm_ir]++; }   /* VMH11's counters */'''),
('''t_stat iopageW (int32 data, uint32 pa, int32 access)
{''',
'''t_stat iopageW (int32 data, uint32 pa, int32 access)
{
{ extern unsigned long long vm_iow[], vm_ioir[]; extern int32 vm_ir; vm_iow[(pa >> 1) & 4095]++; vm_ioir[vm_ir]++; }   /* VMH11's counters */'''),
]

if __name__ == '__main__':
    if len(sys.argv) != 2: sys.exit(__doc__)
    d = os.path.join(sys.argv[1], 'PDP11')
    patch(os.path.join(d, 'pdp11_cpu.c'), CPU)
    patch(os.path.join(d, 'pdp11_rk.c'), RK)
    patch(os.path.join(d, 'pdp11_io.c'), IO)
    print('SIMH\'s PDP-11 has the counters now: make -C %s pdp11 TESTS=0' % sys.argv[1])
