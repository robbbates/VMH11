# The third hardware study: its trials

The report is [`notes/hardware-study-3.md`](../../notes/hardware-study-3.md). Nothing here changes a ROM, a GAL file, the board or a document of the machine. Each
trial reads the repository as it is, and prints what it finds. All of them run from the repository's top folder, with Python 3 and a C compiler, and nothing else.

## Part 1: trying to break it

| Trial | What it asks | Reads | Takes |
|---|---|---|---|
| `python3 experiments/hardware-study-3/pins.py` | Is every pad of every chip on the wire it should be on? | `kicad/vmh11.kicad_pcb`, the fuses, pin tables typed from the datasheets | 1 s |
| `python3 experiments/hardware-study-3/ends.py` | The ends of a write, a UART read, two talkers at once, hold, loads, current: with the sheets' least and most | Numbers typed from the datasheets, the board's pads | 1 s |
| `python3 experiments/hardware-study-3/edges.py` | In every change of step: can `/RD`, `/ROM_OE`, `/A_OE` or `/WR` flicker? | CTL's fuses, `gal/steps.txt` | 1 s |
| `python3 experiments/hardware-study-3/spare_steps.py` | What do the 11 step numbers that no instruction uses do, and where do they go? | SEQ's and CTL's fuses | 1 s |
| `python3 experiments/hardware-study-3/io_ahead.py` | Is `IO`, which MARH works out a step ahead, right for every address MAR can be given? | MARL's and MARH's fuses, 134 million cases | 7 s |
| `python3 experiments/hardware-study-3/uart_audit.py listings` | Which instructions in the ROMs name a UART cell? | `banks/*/*/*.lst` | 1 s |
| `python3 experiments/hardware-study-3/uart_audit.py prepare DIR`, then tests, then `report` | What the nine programs really do at `$FEF0`-`$FEFF`, by step | A copy of the repository whose model counts | see below |

**What each is not.** `pins.py` and `ends.py` hold pin numbers and times that were typed in from the datasheets. A wrong number typed in is a wrong answer:
the report says which sheets were read as the maker's own PDF and which were not. `tools/check_kicad.py` (KiCad's own netlist against the design) needs
`kicad-cli`, and was not run for this study.

### The counted run

```
python3 experiments/hardware-study-3/uart_audit.py prepare /tmp/vmh11-audit
cd /tmp/vmh11-audit && sh tools/build_roms.sh          # the tests want NAME.json, which the assembler writes
AUDIT_DIR=/tmp/audit/basic python3 tools/test_basic.py # ... and so on, one folder for each program
cd - && python3 experiments/hardware-study-3/uart_audit.py report /tmp/audit/*
```

The copy's `tools/model.c` has a dozen lines more than this repository's: they count every read and store at the UART's addresses. The ROMs the copy builds
are byte for byte the ones in `banks/`. Run for the study: `profile.py b8s`, `test_card.py b8s keys`, `test_basic.py` (and `--programs`),
`test_card.py basic driver both`, `test_lisp.py`, `test_cpm.py`, `test_zork.py`, `test_apple1.py`, `test_z80.py`, `test_pascal.py`. The tests that take
`--clone` were given a copy of [`robbbates/B8Script`](https://github.com/robbbates/B8Script). **FILES was not run by its own tests:** `test_files.py` and `test_xm.py` need `sx` (lrzsz), which is
not installed here. It was driven by hand through `build/model bursts` with `tools/EMPTY.IMG` as the card: list, receive, send, delete.

## Fault 1's option B: new step numbers against the reset sliver

`renumber/` asks whether the steps can be given numbers such that no half-cleared number is a step that writes, and whether SEQ and CTL still fit.

```
python3 experiments/hardware-study-3/renumber/dump.py > experiments/hardware-study-3/renumber/table.h    # gal/steps.txt as C
cc -O2 -o /tmp/b_search experiments/hardware-study-3/renumber/search.c -lm
/tmp/b_search today                  # the numbers of today, counted by the search's own rule: the check that it counts as tools/steps.py does
/tmp/b_search 23 1500000             # SEQ's pins as they are: does not fit
/tmp/b_search 23 1500000 free        # any of U3's six step pins for any step bit: fits
```

`found.out` and `fixed-pins.out` are what those two runs printed. **The numbers found were not built:** no `gal/steps.txt` with them was run through
`tools/steps.py`, the assembler of fuses or `tools/test_gals.py`. The search minimises products in its own way, which agrees with the repository's tool on
today's numbers pin for pin.

## Part 2: the count

`counts.py` makes a second copy whose model counts, in every step, the step's number and the address of its instruction, and at every FETCH the code, the
pair and the three. Waits for a key are left out (the script's head says how and why).

```
python3 experiments/hardware-study-3/counts.py prepare /tmp/vmh11-count
cd /tmp/vmh11-count && sh tools/build_roms.sh
python3 /path/to/experiments/hardware-study-3/counts.py skips /tmp/vmh11-count /tmp/count/skip
export COUNT_SKIP=/tmp/count/skip
COUNT_DIR=/tmp/count/b8script python3 tools/profile.py b8s --clone B8SCRIPT
COUNT_DIR=/tmp/count/basic    python3 tools/bench_basic.py
COUNT_DIR=/tmp/count/lisp     python3 tools/bench_lisp.py
COUNT_DIR=/tmp/count/cpm      python3 tools/test_cpm.py speed where use --clone B8SCRIPT
COUNT_DIR=/tmp/count/zork     python3 tools/test_zork.py speed where
COUNT_DIR=/tmp/count/apple1   python3 tools/test_apple1.py basic b8s --clone B8SCRIPT
COUNT_DIR=/tmp/count/z80      python3 tools/test_z80.py speed --clone B8SCRIPT
COUNT_DIR=/tmp/count/pascal   python3 tools/test_pascal.py speed
python3 experiments/hardware-study-3/counts.py report b8script=/tmp/count/b8script basic=/tmp/count/basic ...
```

Three things differ from the prompt's list, and the report says so where it matters:

- **Apple 1:** `test_apple1.py speed --clone` stops on its own arguments, so the count is of `basic b8s`, the same programs run as tests.
- **Z80:** `test_z80.py speed` wants Turbo Pascal's three files, which are Robb's and not in the repository. The count is of the run without Turbo Pascal:
  in the copy, two lines of that tool were changed to leave it out.
- **FILES** has no measuring tool: size only.

The tables this made are in [`counts.md`](counts.md). `counts.py where NAME=FOLDER NAME.lst` names a program's busiest routines; it names them by the
label before them, so an interpreter's routines for its codes, which have no labels, are counted to whatever label stands before them.

## Part 2: the first wish, "the way to the next instruction in one"

`next/make.py DIR [VARIANT]` makes a copy of the repository with three instructions more, and the four interpreters' `NEXT` macros written with them. The
head of the script says what goes into the copy. Nothing in this repository is changed.

| Variant | Instructions | New steps | What else changes |
|---|---|---|---|
| `lmpd` | `LMPD`, `LMPD JNC`, `LMPD JNZ`: `LMP` and `DISP` as one | 2 | nothing |
| `one` | and `NXT r,#n` | 5 | MARL: `$60`-`$7F` name a register too. A step may change F |
| `both` | and `NXT i` | 5 | the same |
| `lmp2` | `lmpd`, and `LMPA`: `LMP` and `LDA M+` as one, in every ROM | 4 | nothing |

**The new steps do not fit SEQ on any of the 11 free numbers** (`make.py search` tries them all). So every step gets a new number, and no wire moves. The
numbers are in `next/numbers-VARIANT.txt`. This is how they were found, here for `both`:

```
python3 experiments/hardware-study-3/next/make.py /tmp/nx both --old-numbers       # the trial's table, on today's numbers
mkdir /tmp/nxs && cp experiments/hardware-study-3/renumber/search.c /tmp/nxs
python3 experiments/hardware-study-3/renumber/dump.py /tmp/nx > /tmp/nxs/table.h    # that table as C
cd /tmp/nxs && cc -O2 -o search search.c -lm
./search 1 1500000 norule numbers-both.txt        # lmpd: seed 1, 300,000 tries.  one: seed 2, 1,500,000
```

`norule` leaves out fault 1's rule for a reset: these numbers are no better at a reset than today's.

The numbers of `both`, `one` and `lmpd` move WAKE from 16 to 1, and `edges.py` then finds one sliver that today's numbers do not have: `/RD` can pulse
once after each reset, on the way from WAKE to FETCH, where neither step reads. The search takes `wake` as one more word, to rule that out. For `both`
it then found no numbers that fit: from today's numbers (seeds 1 and 2, 1,500,000 tries each), from the found ones (400,000 tries, which stayed where
they were), from the found ones with WAKE changed with the step on 2, 4, 8, 16 or 32 (none fits as it stands), and from the last of those with WAKE on 16
(seed 3, 1,500,000 tries: one product past a pin's room). **The numbers of `lmp2` keep RESET, WAKE and FETCH where they are today** (seed 1, 600,000 tries, without
`wake`), and move 21 of today's 53 steps: `edges.py` finds no such sliver on them.

**Built and run from the fuses** (`both` and `lmpd`; `one` only as far as the fit):

```
python3 experiments/hardware-study-3/next/make.py /tmp/nx both && cd /tmp/nx
python3 tools/steps.py && python3 tools/gal.py gal/*.pld      # SEQ.pld and CTL.pld from the table, then all eight GALs' fuses
python3 tools/timing.py                                       # unchanged: a step can be 133.3 ns
python3 tools/test_gals.py                                    # the eight GALs from their fuses, 20,000 instructions, 300 power-ups
python3 experiments/hardware-study-3/spare_steps.py           # part 1's trials again, on the copy's fuses
python3 experiments/hardware-study-3/edges.py
python3 experiments/hardware-study-3/io_ahead.py              # its own rule for a register's code is today's: see below
```

`io_ahead.py` knows a register's code as "bit 7 is on". In the trial `$60`-`$7F` are register codes too, so on the copy it calls some addresses wrong at
FETCH. With the trial's rule written into the copy's script it finds none wrong.

**Measured** on a counting copy of the trial (`counts.py prepare`, as above), with the four interpreters' own measuring runs. Every one of those runs
compares the ROM with its reference as it goes (CP/M and the Z80 instruction by instruction, the Apple 1 by its 16 BASIC programs and B8Script's own
suite of 268, Pascal by its reference interpreter), and all pass on the trial.

```
cd /tmp/nx && python3 experiments/hardware-study-3/counts.py prepare /tmp/nxc && cd /tmp/nxc && sh tools/build_roms.sh
python3 experiments/hardware-study-3/counts.py skips /tmp/nxc /tmp/nxm/skip && export COUNT_SKIP=/tmp/nxm/skip
COUNT_DIR=/tmp/nxm/cpm    python3 tools/test_cpm.py speed where use --clone B8SCRIPT
COUNT_DIR=/tmp/nxm/pascal python3 tools/test_pascal.py speed
COUNT_DIR=/tmp/nxm/apple1 python3 tools/test_apple1.py basic b8s --clone B8SCRIPT
COUNT_DIR=/tmp/nxm/z80    python3 tools/test_z80.py speed --clone B8SCRIPT        # without Turbo Pascal, as in the count
```

**What the copy needed beside the table,** which a real change would need too: three of the C test benches know the step `disp_low` as the number 17, and
Pascal's knows the start of a p-code as "a `DISP` code at FETCH". With new numbers and a `DISP` inside another instruction they lose their place. In the copy
they take the numbers from the table (`make.py`, `benches`).

**`lmp2`: built and measured the same way, on all eight programs that have a measuring run.** `make.py` writes `LMPA` wherever a ROM's source has `LMP`
and then `LDA M+` on the next line, with no label on the `LDA` (a rule of thumb for the trial: 0 to 79 places a ROM). From the fuses: all eight GALs
fit (SEQ 103 products, its fullest pin 12 of 12; CTL 38), `tools/timing.py` is unchanged, `tools/test_gals.py` says "20,000 instructions, 64,476 steps,
300 power-ups: all right. 228 of 228 codes". Part 1's trials on its fuses: `spare_steps.py` 0 steps that go elsewhere, `io_ahead.py` `IO` wrong in 0,
`edges.py` `/WR` quiet with the clock high and `/RD` with one pulse, the one it has today (`disp_page` to `disp_low`). Beside the four runs above:

```
COUNT_DIR=/tmp/nxm/b8script python3 tools/profile.py b8s --clone B8SCRIPT
COUNT_DIR=/tmp/nxm/basic    python3 tools/bench_basic.py
COUNT_DIR=/tmp/nxm/lisp     python3 tools/bench_lisp.py
COUNT_DIR=/tmp/nxm/zork     python3 tools/test_zork.py speed where
```

Lisp's and Zork's runs hold what is printed against their references; BASIC's and B8Script's do not, so their own tests were run on the trial too:
`tools/test_basic.py` (850 passed, 0 failed, 3 skipped), `tools/test_lisp.py` (all passed) and `tools/run_b8s.py suite` (PASS). FILES has two places
that change and no measuring run, and its tests want `sx`, which this session did not have: it was built, and not run.

**Not done:** the other five ROMs were not changed (they have no use for these instructions) and their tests were not run on the trial's machine. The
long suites (ZEXDOC, 8080EXM, `tools/break.py`) were not run. The assembler's, the cheat sheet's and the stepper's tables were not made again.

## What a twelfth chip could save

`python3 experiments/hardware-study-3/twelfth.py /tmp/count b8script basic lisp zork cpm pascal`, after a counted run, prints the table in the report's section 12.
