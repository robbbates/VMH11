/* The PDP-8 of tools/pdp8_ref.h held against SIMH's, instruction by instruction. SIMH's processor is one function, sim_instr in
   PDP8/pdp8_cpu.c. That file is taken in here whole, with one line more at its fetch, so that both are looked at there: PC, AC,
   L, MQ, the step counter, the three fields, and every word that was stored. SIMH's own devices are not used: a device of
   pdp8_ref.h answers both, so this is about the processor. (What the devices do was read in SIMH's source.)

       python3 tools/test_pdp8.py simh FOLDER      builds it and runs it. FOLDER is SIMH's source, or the PiDP-8/I project's src/SIMH

       pdp8_simh fuzz SEED COUNT                   COUNT programs made up at random: pdp8_made.h
       pdp8_simh run SESSION DISK [DISK]           OS/8, with what SESSION types: pdp8_type.h */
#include "sim_defs.h"                   /* (SIMH's) */
#include "pdp8_ref.h"
static void look(int32 sIF, int32 sDF, int32 sIB, uint32 sPC, int32 sLAC, int32 sMQ);
static int our_dev_tab(void);
static int over;
#define LOOK look(IF, DF, IB, PC, LAC, MQ); if (over) { reason = 1; break; }
#include "simh_cpu.c"                   /* pdp8_cpu.c with LOOK at its fetch, and our_dev_tab: test_pdp8.py writes it */
#undef fprintf
#include "pdp8_made.h"
#include "pdp8_type.h"

/* ---- What SIMH's file wants from the rest of SIMH. (Its commands and its panel are never called, and are left unresolved) */
int32 sim_interval = 1 << 30, sim_switches, sim_int_char, sim_idle_enab, tmxr_poll;
volatile t_bool sim_is_running;
uint32 sim_brk_types, sim_brk_dflt, sim_brk_summ;
int32 sim_vm_initial_ips;
const char **sim_clock_precalibrate_commands;
FILE *sim_deb;
DEVICE *sim_devices[] = { NULL };

static unsigned long long done;
static int fuzzing, waiting;            /* waiting: sim_instr was only just entered */
static unsigned before_pc, before_ir;

static void lines(void) {               /* the interrupt line, as pdp8_ref.h has it */
    int_req = ref_irq() ? int_req | INT_TTI : int_req & ~INT_TTI;
}
/* A device's instruction, in SIMH: pdp8_ref.h has done it already, and this is what came of it */
static unsigned dev_ac; static int dev_skip;
static int32 device_of_ours(int32 IR, int32 AC) { lines(); return (int32)dev_ac | (dev_skip ? IOT_SKP : 0); }
static int our_dev_tab(void) {
    memset(dev_tab, 0, sizeof dev_tab);
    dev_tab[3] = dev_tab[4] = dev_tab[074] = device_of_ours;
    return 0;
}
t_stat reset_all(uint32 start) { lines(); return SCPE_OK; }

static void wrong(const char *what, unsigned simh, unsigned ours) {
    fprintf(stderr, "WRONG after instruction %llu, %04o at %o%04o: %s is %o and SIMH has %o\n", done, before_ir, R.ifld, before_pc, what, ours, simh);
    exit(1);
}
static void look(int32 sIF, int32 sDF, int32 sIB, uint32 sPC, int32 sLAC, int32 sMQ) {
    if (!waiting) {
        if ((sPC & 07777) != R.pc) wrong("PC", sPC & 07777, R.pc);         /* (after a JMP SIMH has the field in it too, and masks it later) */
        if (sLAC != (int32)(R.l << 12 | R.ac)) wrong("L and AC", sLAC, R.l << 12 | R.ac);
        if (sMQ != (int32)R.mq) wrong("MQ", sMQ, R.mq);
        if (SC != (int32)R.sc) wrong("the step counter", SC, R.sc);
        if (sIF >> 12 != (int32)R.ifld) wrong("the instructions' field", sIF >> 12, R.ifld);
        if (sDF >> 12 != (int32)R.dfld) wrong("the data field", sDF >> 12, R.dfld);
        if (sIB >> 12 != (int32)R.ib) wrong("the next field", sIB >> 12, R.ib);
        if (SF != (int32)R.sf) wrong("what the interrupt put away", SF, R.sf);
        if (gtf != (int32)R.gtf) wrong("GT", gtf, R.gtf);
        if (!(int_req & INT_ION) != !R.ion) wrong("ION", !!(int_req & INT_ION), R.ion);
        for (int i = 0; i < nwrote; i++) {
            if (ref_dev == 074) M[wrote[i].at] = rm[wrote[i].at];               /* (the disk stored it, and only here) */
            M[wrote[i].at] &= 07777;                                            /* (at an interrupt SIMH stores PC with the field above it) */
            if (M[wrote[i].at] != rm[wrote[i].at]) wrong("a word in memory", M[wrote[i].at], rm[wrote[i].at]);
        }
        if ((done & 0xFFFFF) == 0) for (int i = 0; i < 32768; i++) if (M[i] != rm[i]) wrong("a word somewhere in memory", M[i], rm[i]);
    }
    waiting = 0;
    UB = 0;                                             /* SIMH has time sharing, a mode for users. This PDP-8 has not */
    before_pc = R.pc; before_ir = rm[R.ifld << 12 | R.pc];
    if (over) return;
    if (fuzzing) { if (fuzzing++ > MADE_LONG || not_made(before_ir)) { over = 1; return; } }
    else {
        int c = type_look();
        if (c < 0) { over = 1; return; }
        if (c) { D.kf = 1; D.kbuf = type_capital(c) | 0200; }
    }
    ref_tick();                                         /* (SIMH should see it before its instruction) */
    lines();
    if (ref_step() < 0) { over = 1; return; }
    done++;
    dev_ac = R.ac; dev_skip = ref_skipped;
}

int main(int argc, char **argv) {
    ref_reset_devices();
    static REG none;
    pcq_r = &none;
    cpu_unit.capac = 32768;
    cpu_unit.flags &= ~UNIT_NOEAE;
    if (argc == 4 && !strcmp(argv[1], "fuzz")) {
        made_seed += strtoull(argv[2], 0, 0) * 7919;
        for (int i = 0; i < 100; i++) rnd();
        for (int i = 0; i < 32768; i++) M[i] = rm[i] = rnd() & 07777;
        for (unsigned long long k = 0, n = strtoull(argv[3], 0, 0); k < n; k++) {
            extern void poke(unsigned, unsigned);
            make_test(poke);
            saved_PC = R.ifld << 12 | R.pc; saved_DF = R.dfld << 12; saved_LAC = R.l << 12 | R.ac; saved_MQ = R.mq; SC = R.sc; SF = R.sf; gtf = R.gtf;
            saved_Major_State = FETCH_state;
            UF = UB = emode = 0;
            int_req = INT_NO_ION_PENDING | INT_NO_CIF_PENDING | (R.ion ? INT_ION : 0);
            ref_reset_devices();
            fuzzing = 1; over = 0; waiting = 1;
            sim_instr();
        }
        printf("%llu instructions: SIMH's PDP-8 does the same\n", done);
        return 0;
    }
    if (argc >= 4 && !strcmp(argv[1], "run")) {
        type_start(argv[2], argc - 3, argv + 3);
        memcpy(M, rm, sizeof rm);
        saved_PC = 0; saved_Major_State = FETCH_state;
        int_req = INT_NO_ION_PENDING | INT_NO_CIF_PENDING;
        waiting = 1;
        sim_instr();
        type_end();
        printf("\n%llu instructions: SIMH's PDP-8 does the same\n", done);
        return 0;
    }
    return 2;
}
void poke(unsigned at, unsigned v) { M[at] = rm[at] = v; }
