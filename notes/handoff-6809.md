# Handoff: the 6809 with FLEX

Its pull requests go into `main`. PR 46 (rungs 1-4 and 6), PR 48 (the
twenty disks) and PR 49 (SBUG's table, the catalogue, the picks, the free programs on the page's drive 2) are merged.
The fourth, from branch `claude/project-thread-n5f026`, makes FLEX load and read files faster (the ROM's calls 10 and
11, short ways for `ANDCC` and `ORCC`), sets `DP=22`, and puts `B8SUF.CMD` on the system disk. That one is merged
too. The fifth, PR 55 from branch `claude/clever-mendel-u4j4ck`, is the stage stage-6809-core.md:
the core laid out anew, a quarter to a third faster and 1,700 bytes smaller ([below](#the-core-laid-out-anew)).

## Where it stands

| Rung | | |
|---|---|---|
| 1 | What is there | **Done.** Below. |
| 2 | A plain 6809, held against a second one | **Done.** `6809.asm`, `tools/m6809_ref.h`, `tools/m6809_bench.c`, `tools/test_6809.py`. |
| 3 | `+++` | **Done**, but for one check: FLEX 9.1 starts from drive 0; CAT, COPY, DELETE, a full disk, a card swapped, a card pulled and put back, power off and on; `tools/card.py` puts disks and files on the card's drives; the simulator page runs FLEX and is held to the model (`tools/test_simulator.py flex`). flexemu's `dsktool` (built here from its source) finds every disk of the picks sound and reads the same files off them. flexemu itself was not built: it needs Qt, which is not here. The page's own test in a browser (`tools/test_page.js`) cannot run here: Playwright's browser is not installed. |
| 4 | Languages and editors | **Done for what is in hand.** TSC's EDIT, ASMB, BASIC and XBASIC are in `banks/computers/flex/software/` and tested (`languages`). B8Script's own 6809 build runs under FLEX unchanged: `B8S.CMD`, `B8SF.CMD` and every game and program on drive 0 (`b8script`). FLEX starts with `STARTUP.TXT`: `TTYSET WD=80,NL=0,BE=08,DP=22`. No screen program needs telling about the terminal yet: none is in hand (they are on the library's disks, rung 5). |
| 5 | Other people's disks | **Done.** Twenty disks at random: 13 run, 5 run in part, 2 do not, and none stopped for a fault in this 6809 (`docs/6809.md`, Twenty disks from the archive). None of the disks is in the repository or on the page: Robb picks from the list of what may be passed on (Open questions). |
| After 5 | SBUG's table, the catalogue, the picks | **Done.** SBUG's table at `$F800`-`$F81F` (`docs/6809.md`, SBUG's table; the `sbug` test). `tools/flexcat.py` catalogues every disk's programs. About 30 programs tried for real; the list for Robb is [`6809-picks.md`](6809-picks.md). He took them all: `tools/flexpicks.py` makes their disks, and the three free ones are in `banks/computers/flex/software/free/` and on the page's drive 2 (the `free` test). |
| 6 | Faster | **Done.** CPUTEST runs at 0.52 of a 1 MHz 6809, and the six jobs at 0.54 to 0.88 (`docs/6809.md`, How fast). |
| After 6 | The core laid out anew | **Done.** CPUTEST at 0.74, the six jobs at 0.69 to 1.04; 2,497 bytes free ([below](#the-core-laid-out-anew)). |

**On the branch:** `banks/computers/flex/software/` (FLEX, its commands, TSC's four programs, `STARTUP.TXT`, `B8S.ASM`), `tools/flexdisk.py`
(reads, writes and makes FLEX disk images), `tools/card.py` (FLEX's drives on a card), `tools/asm09.py` (a small 6809
assembler in ASMB's syntax, for `B8S.ASM`), `tools/build_flex.py` (FLEX's system disk with B8Script, from a clone),
`6809.asm` and its `.bin` and `.lst` (in `tools/build_roms.sh`), the reference 6809 `tools/m6809_ref.h`, the bench
`tools/m6809_bench.c`, the tests `tools/test_6809.py`, and the simulator page with FLEX in it.

**The checks**, `python3 tools/test_6809.py` (about fifteen minutes: `b8script` runs SIEVE twice), all pass on the
branch's last ROM. The tests that use B8Script take a clone at `../b8script` or `$B8SCRIPT`.
`python3 tools/test_6809.py speed` gives the table in `docs/6809.md`; `profile JOB` says where the steps go, by ROM
address (`MODEL_PROFILE`) or by code, postbyte and mask (`M6809_PROFILE`).

Also passing: `python3 tools/test_card.py`, `python3 tools/test_simulator.py flex --clone ../b8script`.
`tools/build_roms.sh` rebuilt `flash.bin`: only ROM bank 10 differs from `main`'s, so no other ROM moved.
**Not run:** the other ROMs' tests, the whole of `tools/test_simulator.py`, the whole of `tools/test_page.js`. Its
FLEX part (`--flex`) was run in the core's stage, where a browser was there, and passes.

**`DP=22` with the picks' programs.** Tried by hand on the bench: Hamurabi, Eliza, Wumpus 2, Othello's
instructions, SPACEWAR's Star Trek and DynaCalc (a sheet loaded and worked out, and out to FLEX) behave as with
`DP=0`; a BASIC program that prints 30 lines waits after 21 and goes on with Escape. Some of `BASIC.DSK`'s games stop
the same way with `DP=0` and `DP=22`, so not for this: AMAZIN and BANNER open `0.PRINT` (a printer, error 4),
MANDBROT stops with error 51, CALENDAR with error 50, and TREK's command 7 with DISK ERROR #4. Each is for another
BASIC or a printer, not looked into.

## Rung 6: what was made faster, and what was not

*The stage after it took all of this up again, and what is "not done" here is done there: [The core laid out
anew](#the-core-laid-out-anew).*

Measured first: the five jobs are ASMB on `B8S.ASM`, a sum in BASIC and in XBASIC, B8Script's SIEVE in both builds.

- **Each indexed mode written out for each register** (`PLUS`, `MINUS`, `TAKE`, `DONE` macros), and the 5-bit
  offsets in their places: the biggest gain, since half the steps are in indexed instructions.
- **Pushes and pulls written out** by `PUSH8`, `PUSH16`, `PULL8`, `PULL16`, one routine for each of `PSHS`, `PULS`,
  `PSHU`, `PULU`, skipping a half of the mask with nothing in it.
- **U in the registers, Y in the cells.** The registers hold 16 cells, read in 2 steps where a cell takes 3. Counted
  over the five jobs, postbytes used U 6.3 million times, X 2.5, S 1.6, Y 1.5: TSC's BASICs keep their numbers'
  stack in U, and B8Script its data stack. So U took Y's place.
- **Not done:** V kept as a note and worked out only when read (at most 6% to gain, and every instruction that reads
  or sets V alone harder to follow); direct and extended modes back in their own handlers (about 3 steps on each,
  750 bytes). Both are in `docs/6809.md`.

## The core laid out anew

The stage stage-6809-core.md, 29 December 2026. Everything of `6809.asm` before "The code $01"
was written again; FLEX's calls, the card and the reset are as they were. [`docs/6809.md`](../docs/6809.md#how-it-works-inside)
says how the core works now and follows `LDA 5,X` through its 57 steps; the four layouts that were weighed on paper
first are in [`experiments/6809-speed/core-layouts.md`](../experiments/6809-speed/core-layouts.md).

**Measured first.** Over the five jobs (ASMB, BASIC, XBASIC, B8Script's SIEVE, LIFE) the old core took 55 to 86 steps
an instruction. Of those the instruction's own work was a third. The rest: four instructions in ten had a postbyte
and those took more than half of all steps, a fifth went on moving PC and going to the next instruction, a tenth on
flags that nobody read. So the gain had to come from the way round an instruction, not from any one handler.

**What each change brought,** in seconds of the bench's 6809 time, and LIFE in steps an instruction:

| | ASMB | BASIC | XBASIC | B8S SIEVE | B8SF SIEVE | B8SUF SIEVE | LIFE |
|---|---|---|---|---|---|---|---|
| `main` | 9.3 | 21.6 | 52.1 | 106.5 | 90.8 | 35.1 | 55.5 |
| 1. The new core: 16 bytes for each postbyte, the address handed over in A and EL, PC moved once, V as a note, `INM` for a pair's second byte, calls and returns written out | 8.4 | 18.0 | 42.3 | 95.1 | 82.9 | 31.0 | 49.0 |
| 2. The table `T10` for the codes after `$10`, branches with the taken path in place, `PSHU` and `PULU` of D and X alone | 8.0 | 17.3 | 40.6 | 89.3 | 77.9 | 27.3 | 46.3 |
| 3. `LOOSE WHOLE`: the busy pieces are not cut | 7.9 | 17.0 | 39.5 | 88.6 | 77.1 | 27.0 | 46.0 |
| 4. `BRA` reads its offset at once, `BBACK`'s twins in the busy pages, short jumps to the modes' helpers | 7.9 | 16.9 | 39.4 | 87.3 | 76.5 | 26.9 | 45.3 |
| 5. `SBB A` makes a byte of the carry, A is the last register with the note's cells after it, `ADDD`'s note by `M+` | 7.8 | 16.7 | 38.8 | 85.5 | 76.3 | 26.7 | 44.3 |

As shares of a 1 MHz 6809 the six jobs went from 0.88, 0.60, 0.54, 0.55, 0.59, 0.56 to **1.04, 0.77, 0.73, 0.69, 0.70,
0.73**, and CPUTEST from 0.52 to 0.74. LIFE takes 8.4 s a generation with `B8S`, 7.2 with `B8SF`, 2.7 with `B8SUF`
(10.4, 8.5, 3.5 before). BASIC starts in 1.3 s (1.4). The ROM is 13,887 bytes with 2,497 free (15,574 and 810).

**Tried, measured, and not kept:**

| | What it brought |
|---|---|
| X among the registers in S's place, S a cell | 0.2% slower over the five jobs: BASIC and XBASIC call too much |
| Y in S's place | 0.6% slower |
| X and S both registers, B a cell | 0.2% faster: nothing |
| The postbyte's place reached by `DISP` (layout C) | Counted on paper as 2% faster, and counted properly a loss: the instruction has to say where to go on (`STC R_IDX`) before the `DISP`, which moves MAR off the postbyte, and pointing it back costs more than `RET J` does |

**Counted on paper and left out,** each for too little against what it would cost to read:

| | Would bring | Costs |
|---|---|---|
| `PSHS` and `PULS` of one register written out, as `PSHU`'s D and X are | 0.5% in BASIC | 840 bytes |
| N and Z in one cell | 2 steps on a load, and 3 more on every `BEQ` after a 16-bit one | a rule with an exception in every 16-bit handler |
| C as bit 0, or kept in the machine's own carry | 1 to 2 steps on an add | every instruction between has to leave the carry alone, and none does |
| A "hot page" for the bodies, so that `RET IDX` needs one cell | 0.7% | 2 registers, and the busiest code tied to 256 bytes |
| Pairs done as one (`CMPA #` with the `BNE` after it) | 3% in LIFE, nothing in BASIC | a second copy of each, and a boundary that the bench cannot see |
| `CMPX`'s note through `M+` like `ADDD`'s | 0.6% in LIFE | 12 bytes; it is the next thing to do if anything is |
| The prefix `$10` without its move of PC | 0.4% in LIFE | every handler after `$10` reads its operand a byte further on than its twin |
| `JSR [n,R]` with a handler of its own | under 0.3% | 60 bytes |

**The wall now.** Over the five jobs the steps go: the instructions' own work 33%, to the next instruction 16%, to
the postbyte's place and on 14%, the postbyte's address 11%, flags 10%, the ROM's work for FLEX 9%, the set-up of a
store 6%, the assembler's jumps 0.6%. The next instruction is 11 steps (`LDA #2`, `ADDS PCL`, `LMP`, `DISP JNC`), and
9 after an instruction of one byte: no shorter way was found. A postbyte is 16 steps to its place and 4 on to the
instruction, and its address 6 steps for `,U`, 10 for `5,U`, 23 for an offset of 8 bits. What is left to take is in single steps in single handlers, a percent at a time. The two
things that would move it are not in the instruction set, and were counted and not built (`docs/6809.md`, What the
instruction set lacked): an add of 2 to a cell in one instruction, about 2%, and a `DISP` that reaches the upper 8K,
about 1.5% here.

**What changed in the tools,** and must stay as it is for this ROM:

- `tools/asm.py`: `PREFIX n,page,mask` (the third number, for places 16 bytes apart); `LOOSE WHOLE`; the ROM's last
  place may run on to `$0000`. All in [`docs/instruction-set.md`](../docs/instruction-set.md). The other ROMs
  assemble to the same bytes.
- `tools/m6809_bench.c` reads V as the ROM keeps it: `model_v()` works it out of the note, and the fuzz test starts
  three states in four with a note in place of a plain VF, so `VSURE` is tried from every instruction.
- `experiments/6809-speed/shares.py` is for this source: it goes by the labels' names (`NEXT`, `MX...`, `VSURE`).
- `sh tools/build_roms.sh` takes 21 s.

**What was not tested:** nothing ran on a card or a board. The other ROMs' own tests were not run: `flash.bin`
differs from `main`'s in ROM bank 10 only. Of the page, the FLEX parts (`test_simulator.py flex`, `test_page.js
--flex`). A program that reads `$FA00` to `$FAFF` now finds the table there and one that writes there breaks the codes
after `$10`: the ROM kept that page before too, but nothing was in it.

**If the ROM is changed again:** the source is `6809.asm` itself (it was made by a script once, which is gone).
After a change run `fuzz` first: it finds a wrong flag in seconds. Then `speed`, and look in `6809.lst` for `JMP
ON` on a busy path: a cut is 3 steps that no profile of the 6809's codes will show.

## Loading and reading a file faster

Robb finds FLEX slow to use. Counted on 29 December 2026, 85% of starting `BASIC` was FLEX's own code doing each of
14,000 bytes by itself, some 2,600 steps a byte: the loader (`$D1D4`), the file manager's door (`$D47B`), and the
byte out of the sector in memory (`$D5B5`, `$D5F6`). Two things were done:

- **`ANDCC` and `ORCC` have short ways** for the masks that clear or set one flag, or the two interrupt masks:
  `ANDCC #$FE` (CLC) went from 134 steps to a few. FLEX does it twice a byte.
- **The ROM's calls 10 and 11** do the loader's loop and a byte read or written in the sector in hand, as FLEX's own
  code does. `LOADFLEX` writes them into FLEX in memory (`FPATCH`), only when the four pieces they stand for add up
  to FLEX 9.1's sum (`$A441`). Anything else (a new sector, the end of a file, every other job) goes on in FLEX's
  code. `docs/6809.md`, Loading a program, and a byte of a file.

| Command | `main` before | ANDCC, ORCC | And the calls |
|---|---|---|---|
| `CAT` (the whole list) | 1.1 s | 1.1 s | 0.9 s |
| `BASIC`, up to its prompt, and out again | 5.2 s | 4.8 s | 1.4 s |
| `XBASIC`, the same | 7.4 s | 6.7 s | 2.0 s |
| `COPY 0.BASIC.CMD 1.BASIC.CMD` | 14.2 s | 13.8 s | 7.4 s |

`python3 tools/test_6809.py loads` makes the last two columns again (FLEX's own code by `M6809_UNPATCH=1`).
Where the rest of the time goes now was not counted. `CAT` is mostly FLEX's directory code (`$D868` copies each
entry), which the calls do not touch; `COPY` is mostly sectors read and written.

**The ROM was nearly full, and the assembler cut what did not fit.** *(As it was before the core's stage. Now 2,497
bytes are free, the busy pieces say `LOOSE WHOLE`, and the jumps that the assembler puts in take 0.6% of the steps.)*
With the calls in, 810 bytes are free, all of them
holes of 3 to 5 bytes between the PLACEd handlers. The assembler then cut hot LOOSE pieces into those holes, with a
`JMP` between the parts, and B8Script's SIEVE went from 106.9 s to 112.4 s with no change of its own. Eight hot pieces
(`M16_U`, `M16_S`, `ADDB_X`, `LDD_X`, `LDX_X`, `STD_X`, `CMPD_X`, `LDY_X`) now say `LOOSE $34`, which the assembler places
first and whole; SIEVE is 106.5 s again. What is cut now is cold for these jobs, but CPUTEST, which does every
instruction a few times, went from 2,280,942 steps to 2,496,433. The next stage that adds bytes should look again: a
profile by address (`MODEL_PROFILE=FILE` on a FLEX job) against the `made` lines of `6809.json` shows which cut
pieces are run often. The head of `6809.asm` says the same.

**How it was checked.** `/tmp`'s compare script is gone with the container, but it was this: each job run twice on the
bench, with the calls and with `M6809_UNPATCH=1`, and `M6809_DUMP=FILE` writing the 64 KB at the end. In sixteen jobs
(loading, `LIST`, `COPY`, `APPEND`, `ASMB`, BASIC's `SAVE`, the B8Script builds, a file not there) the screen and the
card were the same, and memory too but for the two calls' bytes (and their copies in the B8Script jobs, which keep
FLEX at `$6000`) and three of the ROM's cells. The bench's reference 6809 does not check a call to the ROM itself: after
`$01 n` it takes the ROM's registers and memory as they are.

## B8Script under FLEX

The interpreter is B8Script's file as built there (`base/b8s-6809-base-rom-F000.bin` for `B8S.CMD`,
`fast/b8s-6809-fast-rom-E000.bin` for `B8SF.CMD`, both checked builds), copied byte for byte into the command at its
own address. `B8S.ASM` is what is around it: the command at `$C100` reads `NAME.B8S` through FLEX's FMS into
`$8300` and puts a 0 after it, copies FLEX (`$C000`-`$DFFF`) to `$6000` because the heap may grow over it, sends CR
LF and starts the interpreter. Its seven addresses at `$FF03` are JMPs to `$F600` up: ROM calls 0, 1 and 2 for the
console, ANSI sequences for the four screen routines, and EXIT puts FLEX back and goes to FLEX's warm start. So the
date and TTYSET's settings are kept.

- `tools/asm09.py` assembles `B8S.ASM`; the `b8script` test has TSC's ASMB assemble it on FLEX too and holds the two
  to the same bytes. asm09 knows only what ASMB's manual says and `B8S.ASM` uses: it has no test of its own beyond that.
- The bench learned one key code: `$F9` to `$F8`, keys a program finds by looking (ROM call 2), as B8Script's `KEY`
  does. Before, a key was typed only when the ROM waited for one.
- The CR LF at the start is sent by the ROM, not FLEX's `PCRLF`: FLEX's looks at the keyboard for a pause and ate
  the first key typed at the program.
- B8Script's `n?` (milliseconds) is timed by `MSLOOP` for another clock: under FLEX here it is not milliseconds.
  `docs/6809.md` says so.

## Rung 1: what is there

### May FLEX be passed on? Yes

Dave Shirk, as FLEX's copyright holder, told the FLEX User Group in 1997 to "do what you please" with it:
[`banks/computers/flex/software/LICENSE.txt`](../banks/computers/flex/software/LICENSE.txt) has the words and where they stand (the group's newsletter, Volume 1,
Number 4). So FLEX is kept in the repository and the stage did not stop.

Three things to know about those words:

- They were said to the FLEX User Group, with one request: to be told of what is done.
- They name FLEX. TSC also sold an editor, an assembler, BASIC and Extended BASIC, apart from FLEX. Robb has decided
  that those may be in the repository too (2026-12-29), and they are.
- The group's page of "Copyright Clearances" could not be read from here (`flexusergroup.com` is refused, and the
  page's copy at `evenson-consulting.com` too). The newsletters could. Their list of others who gave leave: Bud Pass,
  Tom Crosley (PIE) and Chuck Eaker (a Forth) as public domain; Graham Trott (MACE, XMACE, ASM05, PL/9); Dale
  Puckett; Robert Reimiller (OmegaSoft Pascal); John Spray (Whimsical); Richard Pennington (Introl-C); Windrush with
  a condition. None of these is in the repository yet: each needs its words read first.

TSC's manuals carry a notice of 1980 that forbids copying. `docs/6809.md` is to link to them, not copy from them.

### Which FLEX

TSC's general FLEX 9.1 for the 6809, with both of its packages empty: `banks/computers/flex/software/FLEX.COR`.
[`banks/computers/flex/software/README.md`](../banks/computers/flex/software/README.md) says how that is known, and where each file came from.

### The library

The FLEX Software Archive (<https://www.swcprivacy.com/flex>: one download of 1,378 disk images, no licence stated).

- 1,235 of them have FLEX's information sector. 817 hold 6809 programs, 195 hold 6800 programs (which a 6809 does not
  run), 175 hold no programs, 48 are unclear.
- **Shapes** (tracks × sectors): 35 × 10 on 331 disks, 40 × 10 on 206, 77 × 52 on 119, 80 × 36 on 115, 40 × 36 on 83,
  40 × 20 on 82, 77 × 15 on 67, 35 × 18 on 54, and a tail of others. 1,170 are plain (every track as long as the
  rest). **65 are not:** their track 0 is shorter, as on a real floppy written at single density. `tools/flexdisk.py`
  knows them from the file's length. How such a disk sits on the card is not settled (see below).
- 3,395 different 6809 programs. The ones on the most disks, by name: `COPY` 570, `DIR` 437, `CAT` 339, `C` 122,
  `ASMB` 101, `BASIC` 78, `XBASIC` 75, `EDIT` 71, `DEBUG` 60, `XPC` 60, `FEDIT` 54, `CC` 53, `DYNAMITE` 45, `ED` 36,
  `DYNACALC` 29, `STYLO` 29, `PC` 26, `CBASIC` 24, `PL9` 23, `ADVENTUR` 13, `CHESS` 9, `XFORTH` 8.
- **What they expect of the terminal.** Most are teletype programs: they print lines and read lines, and FLEX's
  `TTYSET` is all the setting up there is. The screen programs each bring their own way to be told about the terminal:
  `SETUP.CMD` (66 disks), `INSTALL.CMD` (28), `CRTSET.CMD` (23), `GOTOXY.SYS`, and Stylograph's `.TRM` files. The
  terminals they know are the ADM-3A and the TeleVideo; ANSI is rare (`ANSI.TRM` on 2 disks). So rung 4 needs
  something like `TURBOSET`, or the files those set-up programs write.
- **What they expect of the machine besides FLEX:**
  - About 183 programs name the serial chip at `$E004`/`$E005` (SWTPC's ACIA): terminal programs (`MODEM`, `KERMIT`,
    `UNITERM`), and some that poll the keyboard there (`EDDI`, `SCAN`, `VIEW`, some builds of BASIC). VMH11 cannot
    catch a read of a RAM address, so these cannot work that way. An honest list, unless rung 5 shows a cheap way.
  - About 176 name the monitor ROM's table at `$F800`-`$F81F` (SBUG: `$F804` key, `$F80A` print, ...). The commonest
    `XBASIC` and `BASIC` name `$F814` once. This one is cheap: the ROM can keep a small table there in RAM.
  - `FORMAT` and `NEWDISK` name the disk controller (`$E018`). `tools/flexdisk.py new` makes a disk instead.

The list of programs worth having, each run, is [`6809-picks.md`](6809-picks.md); `tools/flexcat.py` makes the
catalogue it was picked from. With SBUG's table in RAM, the `$F800` programs now work; the `$E004` ones still do not,
and are in the list's group for a second serial port.

### Interrupts

FLEX uses a timer interrupt for one thing: printing in the background (`PRINT`, `QCHECK`, and `SWI3` inside it). With
no printer nothing else in FLEX asks for an interrupt. TSC's guide says what the terminal package does without one:
`TMINT`, `TMON` and `TMOFF` are an `RTS`, `IHNDLR` is an `RTI`.

### B8Script's own 6809 build

`B8Script-interpreters/6809` is made for a plain 6809 machine, not for FLEX: the interpreter is one piece at `$F000`
(`$E000` for the fast build), the program's text stands at `$8300`, its stacks at `$8000`, its heap runs up to the
interpreter (over FLEX's `$C000`-`$DFFF`), and it reaches the console by `JSR` to seven addresses at `$FF03`-`$FF17`.
It runs without a change to that repository: "B8Script under FLEX" above. For that, this ROM keeps out of
`$E000`-`$F9FF` and `$FF00`-`$FFFF`.

### Websites refused from here

`flexusergroup.com`, `evenson-consulting.com` (some pages), `swtpc.com`, `deramp.com`, `simonwynn.com`,
`bitsavers.org`, `colorcomputerarchive.com`, `archive.org`. GitHub and the archive's download worked.

Not in hand because of that: **Motorola's MC6809 Programming Manual** itself. What is in hand instead is flexemu's
`doc/6x09_Instruction_Sets.pdf` and the 6809 emulators' sources. Robb attached the manual's page of sections (a saved web page, not
the manual's text); the reference was written from flexemu's PDF and the emulators' sources, and is held to flexemu's
`CPUTEST` as well as to the ROM.

In hand (all fetched again by a new session, none in the repository): TSC's *6809 FLEX Adaptation Guide* and
*Advanced Programmer's Guide* (flexemu's `doc/`), `github.com/nealcrook/multicomp6809`, `github.com/aladur/flexemu`
(its `disks/source.dsk` has a `CPUTEST`), an `exec09` 6809 emulator in C, and the archive.

## Decisions taken

- FLEX is in the repository, and TSC's editor, assembler, BASIC and Extended BASIC (Robb, 2026-12-29).
- The ROM keeps `$FA00`-`$FEFF`, not all of `$E000`-`$FFFF`: `$E000`-`$F9FF` and `$FF00`-`$FFFF` stay free for
  B8Script's interpreter and a table at `$F800` for programs that call the monitor.
- A swapped card cannot be seen coming (VMH11 has no card-detect pin): its first command fails, and the ROM starts
  it and tries again. The model's card calls that first command wrong; the test allows it.
- Each command in `banks/computers/flex/software/` is the version found on the most disks of the archive, not Neal Crook's where his differs
  (`COPY`, `DATE`, `EXEC`, `ERRORS.SYS`): his are changed for his machine.
- `NEWDISK`, `P`, `PRINT` and `QCHECK` are left out (`banks/computers/flex/software/README.md` says why).
- B8Script and its games go on FLEX's system disk (drive 0), not a disk of their own: `B8S NAME` works with no
  drive named. They are made from the clone at build time, as CP/M's card is.
- The terminal is set up by `STARTUP.TXT` (FLEX's own way, which the user can LIST, change or delete), not by
  changing the defaults inside `FLEX.SYS`. `DP=22`: FLEX waits after 22 lines, Escape goes on and Enter stops
  (Robb, 2026-12-29, after first choosing 0). Tests that list drive 0 type Escape at each wait: three for `CAT`.
- `B8SUF.CMD`, B8Script's fast build unchecked, goes on the system disk beside `B8S` and `B8SF` (Robb, 2026-12-29).
- FLEX's loading and byte reading and writing are done by the ROM's calls in memory; `FLEX.SYS` on the disk is not
  changed (Robb, 2026-12-29).
- SBUG's table goes at `$F800`-`$F81F`, in RAM, each entry on FLEX's or the ROM's own calls; an entry that cannot be
  done goes back to FLEX's warm start (Robb, 2026-12-29).
- Disks with a short track 0 are stored as they are; `tools/flexdisk.py` pads track 0 when a disk goes on the card
  (Robb, 2026-12-29).
- Robb took every program in `6809-picks.md` (2026-12-29). The free ones (Small C, SWEEP, Rowland's Kermit) go in
  `banks/computers/flex/software/free/` and on the page's drive 2; the rest are disks for his own card, made by `tools/flexpicks.py`, and sent
  to him as a zip with a card image.
- A free program's text files are kept in `banks/computers/flex/software/free/` as plain text, and become FLEX text files on the disk.
- The search keeps programs for a second serial port, as a group of their own, not run: Robb may build one (Robb,
  2026-12-29).

## Open questions for Robb

1. For a second serial port: change each program's source for the 16C550, or have the ROM show the 6809 a 6850 at
   the address each program expects. The second costs a check on every load and store the 6809 makes. Not urgent:
   it waits on the expansion card.

## For the session that picks this up

**Next, in order:**

1. Set up for ANSI the picks that draw for another terminal: PIE (its source is on `PIESRC`) and RAMEDIT (its
   source is with it), as `6809-picks.md` does for DynaCalc.
2. Small C's run-time is for the MACE assembler: changed for TSC's ASMB, Small C's output would assemble and run.
3. The serial programs wait on the second serial port (Open questions).

**How the ROM is built, in short** (the rest is in `6809.asm`'s head):

- PC stays on the code being done; each handler ends with `NEXT n`, which moves PC on by the instruction's length
  and goes to the next one. A postbyte's place moves PC past its own extra bytes, so `NEXT 2` is right for all.
- The flags are kept one to a cell (NF, ZF, VF, CF, HF, EFI); CCGET and CCPUT make and take apart the 6809's CC.
  VF is `$00`, `$80`, or a note that V is still to be worked out: `VSURE` does it for whatever reads V.
- A postbyte is an address: page `$30` + (postbyte AND 15), low byte the postbyte, 16 bytes each. Its place gives the
  address back with the low byte in EL and the high byte in A, by `RET IDX`.
- Codes after `$10` go through the table `T10` at `$FA00`, which `COLD` fills: the page of each code's place, or 0
  for no instruction. `$11` checks its 9 codes itself.
- Direct and extended instructions that only read have handlers of their own; those that store or change memory
  make their address as a postbyte's place would and go into the indexed handler (`E_DIR`, `E_EXT`).
- The code `$01` with a byte after it is a call to the ROM: 0 send, 1 key without echo, 2 status, 3 key with echo,
  4 READ, 5 WRITE, 6 nothing (VERIFY, INIT, SEEK), 7 DRIVE and RESTORE, 8 WARM, 9 CHKRDY and QUICK, 10 the loader's
  loop (`LDLOOP`), 11 the file manager's door (`FMSGO`, with `FBYTE` and `FWRITE`), 15 stop. 12-14 are free.
- The 16 registers at `$FE00`: VF CF NF ZF BB JH JL SL SH EL EH PCL PCH UL UH AA. The cells after them start VB, VR,
  VA (V's note, so that `LDA AA+`, `SUB M+`, `STA M+` writes it), then X, Y, DP, HF, EFI and the rest.
- The ROM's RAM is `$FA00`-`$FEFF`: `T10` at `$FA00`, `SDBUF` at `$FB00` (one card sector), `SCR` at `$FD00`, the cells at `$FE00`.
- `LOADFLEX` reads the boot sector's bytes 5 and 6, loads `FLEX.SYS`'s records, writes the two packages over it
  ($D370 the six-byte stubs, $D3E5 the terminal's table, $DE00 the disks' table), and starts FLEX at its address.
- `GETSEC` starts the card when it has failed or is new (`SDUP` 0), and tries twice: so a card swapped or put back
  works on the next command. FLEX's WARM, after every command, forgets the disks' shapes.
- The bench's keys that are not keys: `$FF` power off and on, `$FE` reset, `$FD n` wait, `$FB` swap for
  `MODEL_CARD2`, `$FC` card out, `$FA` card in. `M6809_WATCH=hex` prints the cells at that ROM address.

**What the tries showed, worth knowing:**

- **XBASIC's own bug:** when `LOAD` (or a program named on XBASIC's command line) is the first command, XBASIC
  sometimes does `LBEQ $6C1D` at `$37CC`, past its own end, and stops with "Bad code at 6C21". The reference 6809 does
  the same, so it is XBASIC's, from a byte that nothing set. Typing any command first (`PRINT 1`) avoids it.
- FLEX 9.1 never calls `DWARM` (`$DE18`): the ROM's entry for it is never reached.
- Small C's run-time (`RUN9.ASM`) is written for the MACE assembler (`:1` labels), which TSC's ASMB rejects.
- PL/9's own editor takes none of the bench's keys; `SETPL9` sets its I/O and was not tried.
- X-FORTH 1.1 (`FORTH.CMD` on `X4TH09M`, `XFORTH` on `GFLX_33`) stops after its banner; 1.2 (`XFORTH.CMD`) works.
- Programs that look for keys while they print (FLEX's `PUTCHR` does, for its pause) lose keys typed at the bench
  after `$F9`: the keys have to be spaced out with `$F8` bytes, as many as the looks in between.

**Bugs met that are worth knowing** (each fixed): `STA cell` and `LDA cell` move MAR to the cell, so a byte read
through MAR must be stored before MAR is set again (PLANT and ATPLANT do it); `INC cell` leaves the new value in A;
`SDINIT` uses `C1` to `C4`, the sector's number.

**What was fetched and is not on the branch** (a new session fetches it again; keep each in a folder of its own and
run none of the programs or scripts in them):

- `git clone https://github.com/nealcrook/multicomp6809`: `banks/computers/flex/software/multicomp09_flex.dsk` is the system disk
  `FLEX.COR` came from. It also has TSC's editor, assembler and BASICs, for `banks/computers/flex/software/ext/`. Its
  `multicomp09_flex_sd.asm` and `_io.asm` are another machine's two packages, worth reading.
- `git clone https://github.com/aladur/flexemu`: `doc/` has TSC's guides and `6x09_Instruction_Sets.pdf`;
  `disks/source.dsk` has `CPUTEST`.
- The archive: the download link is on <https://www.swcprivacy.com/flex>. The counts above came from small scripts
  over it that used `tools/flexdisk.py`; they were not kept. Rung 5's twenty came from a stricter count, 701 disks: a
  command or binary loaded at `$C100`-`$C6FF`, where 6809 FLEX keeps them, against `$A100`-`$A6FF`, the 6800's. Each disk
  went on drive 1 of a card with `tools/flexdisk.py`, beside the system disk, and ran on `tools/m6809_bench.c` in mode
  `flex` with typed keys (`ASN S=1` to take commands from drive 1). `banks/computers/flex/software/README.md`'s table was made the same way: each
  command's program records compared across all the disks, the commonest taken. The picks' catalogue is
  `tools/flexcat.py`'s, and is kept.

**Facts worked out that are in no file of the repository:**

- The first-byte codes a 6809 has no instruction for: `01 02 05 0B 14 15 18 1B 38 3E 41 42 45 4B 4E 51 52 55 5B 5E
  61 62 65 6B 71 72 75 7B 87 8F C7 CD CF`. Their `DISP` places are free for ROM calls and postbyte routines.
- FLEX's addresses, from TSC's guide. Terminal: `INCHNE $D3E5`, `IHNDLR $D3E7`, `SWIVEC $D3E9`, `IRQVEC $D3EB`,
  `TMOFF $D3ED`, `TMON $D3EF`, `TMINT $D3F1`, `MONITR $D3F3`, `TINIT $D3F5`, `STAT $D3F7`, `OUTCH $D3F9`,
  `INCH $D3FB`; the package's code goes at `$D370` up. Disks, 3 bytes each from `$DE00`: READ, WRITE, VERIFY,
  RESTORE, DRIVE, CHKRDY, QUICK, INIT, WARM, SEEK. READ and WRITE get the buffer in X, the track in A, the sector
  in B, and give back B = the error bits with Z on for none. Cold start `$CD00`, warm start `$CD03`.
- `FLEX.COR` has no start address of its own and no packages: on its own it cannot be booted by a real loader. That
  is why the ROM loads `FLEX.SYS` (or `FLEX.COR`) and then writes the packages itself.
- B8Script's seven console addresses: `CONOUT $FF03`, `KEY $FF06`, `EXIT $FF09`, `CONCLS $FF0C`, `CONEOL $FF0F`,
  `CONCUR $FF12`, `CONAT $FF15`; it starts at the interpreter's first byte.
- A 1 MHz 6809's cycle is 7.4 steps' time. A postbyte costs 20 steps beside its sum (16 to its place, 4 on to the
  instruction); the next fetch 9 or 11.
