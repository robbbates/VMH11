# The third hardware study

A close look at the finished design, before the board is routed: is anything wrong with it, and can it be faster without a chip more? It is written for somebody who knows the machine: [`hardware.md`](../docs/hardware.md) first.

> **What came of it.** `/RST` has its track to CTL, and `/WR` is off while reset is held (fault 1). The UART's interrupt line and `/IRQ` go to SEQ, and not to CTL as it says here. `LMP` that runs on waits for a real board. `NXT` was turned down. The first two studies were of earlier machines, and are only in git's history.

Dec 29, 2026. The trials are in
[`experiments/hardware-study-3/`](../experiments/hardware-study-3/README.md). Nothing of the machine was changed: no ROM, no GAL file, no board, no document.

## The short answer

**Route it. No pad is on a wrong wire, part 1 found no fault that stops the board, and nothing in part 2 needs a wire.**

**Before routing,** four things are cheaper to settle now than after. The first three are part 1's:

1. **One track to think about: `/RST` to a spare input of CTL** (fault 1 below). On paper, the reset button can put a sliver of a pulse on `/WR`, and RAM
   is what reset is meant to keep. I would be surprised to see it on a real board. The track costs nothing if it is never used.
2. **Two routing rules.** The seven branches of `CLKD` about the same length (within 20 cm of each other is plenty). And nothing heavy on `/WR`: it is the
   one line whose lateness eats a margin (fault 3).
3. **Two things to buy right.** An oscillator whose sheet says 45% to 55% duty, and a 5 V supply good for 2 A.
4. **A second track, only if you want the door left open for interrupts:** the UART's `INTRPT` (pin 33) to another spare input of CTL (section 6). It
   is the one piece of that question that is copper. A wire soldered on later does the same.

**Part 2 in five lines.** All of it is fuses and ROMs, so none of it has to be decided before a board runs.

- **The count.** Fetching the code is 38 to 42 of every 100 steps in every program, and pointing MAR is 12 to 24. Both are the price of one bus and one
  address register, and no instruction takes them away.
- **One idea is worth keeping: `LMP` that runs on** into the instruction that nearly always follows it. Two instructions, four steps, no new rule.
  Measured: 1.6 to 4.5% fewer steps in each of the eight programs that can be measured (option 2).
- **`NXT`, the whole way to the next instruction in one,** gives CP/M, the Z80 and the Apple 1 another 3 to 4%, and the other programs nothing. It costs
  27 of the 32 free codes, new fuses for MARL and a new rule (option 3).
- **Wishes two and three, and the push, cannot be had.** They are one lack: a byte has one place to wait, and that is A. The cure is a latch, which is
  a chip (section 5).
- **Interrupts: no true ones,** for the same lack. **Timers: none,** and the steps themselves are an exact clock (section 6).

**Recommendation:** build the board with today's fuses, which have every long test behind them. Take up `LMP` that runs on when a program is slower
than you like, and not before. I would leave `NXT`.

| | Checked | Found |
|---|---|---|
| The board's pads against the fuses and the datasheets' pin drawings | every pad of the eight GALs, the ROM, the RAM, the UART, the reset chip, the oscillator and the transistor | No pad on a wrong wire |
| `IO`, worked out a step ahead | 134 million cases, from the fuses | Right in every one |
| What the nine programs do at the UART | their own tests, on a model that counts | Every read and store is the safe kind, bar BASIC's `PEEK` |
| Lines that flicker | all 142 changes of step, from CTL's fuses | `/RD` is as `tools/steps.py` says. `/WR` is clean while running, and not at a reset |
| The steps no instruction uses | all 11, from the fuses | None has two talkers. All are back in a real step within two |
| The ends of a write, a UART read, hold | the sheets' least and most | Four margins that hold on usual numbers and not on the sheets' worst |
| Where the steps go | eight programs' own measuring runs, every step counted | Section 3 |
| `LMP` that runs on, and `NXT` | each built from its fuses, and run on the programs it changes | Section 4 |

## 1. How it was done, and how far to trust it

**The datasheets were not read as the makers' own PDFs.** This session's network refused `ww1.microchip.com`, `www.ti.com`, `www.alliancememory.com`,
`www.analog.com` and `www.mouser.com`, also after Robb allowed them (a change of that kind does not always reach a session that is already running). Every number here came through a
fetch that reads a stored copy of the sheet and answers questions about it. I asked for each number twice in different words, and they agreed, but that is not the same as
reading the table. **If Robb attaches the five PDFs, the numbers in `ends.py` and `pins.py` can be held against them in a few minutes.**

| Sheet | Numbers taken |
|---|---|
| ATF22V10C (Microchip doc 0735), -15 and -10 | tPD, tCO, tS, tH, tEA, tER, tAP, tAR, their least values, power-up reset, pin capacitance, ICC |
| SST39SF040 (Microchip DS25022), -55 | TAA, TCE, TOE, TOLZ, TOHZ, TOH, capacitance, IDD, pins of the PLCC-32 |
| AS6C1008 (Alliance), -55 | tAA, tOE, tOLZ, tOHZ, tOH, tAS, tWP, tWR, tDW, tDH, capacitance, ICC, pins of the DIP-32 |
| TL16C550C (TI SLLS177), 5 V | strobe widths, address and data set-up and hold for read and write, read delay and float, the gap between accesses, pins of the FN-44 |
| DS1813-5 (Analog Devices) | trip voltage, reset time, the 5.5k pull-up, the push-button, pins |

**`tools/timing.py` agrees with the sheets in every number it has.** What it has are the *most* a part may take: so it answers "is a step long enough?", and the answer
stands: 133.3 ns needed, 135.6 there. What it does not ask is what happens at the *ends* of things, where the *least* a part may take is what matters: hold times,
how soon a talker lets go, how soon the address moves after a write. `experiments/hardware-study-3/ends.py` asks those, with each sheet's least and most. Its three columns:

- **sheet:** every part at its worst corner, also two outputs of the same GAL at opposite corners. No real chip does that.
- **one chip:** two outputs of one GAL, on the same edge, taken to be within 2 ns of each other. **No datasheet gives this number.** It is my assumption, and the usual one.
- **usual:** every part at the middle of its range.

**What was measured, and what was reckoned.** Measured from the fuses or by running: the pin check, `IO`, the flicker table, the spare steps, the UART counts.
Reckoned from datasheet numbers: everything in fault 1 to fault 4 about nanoseconds. Only a real board can turn those into fact: the list is in section 10.

**Part 2 was measured on a model that counts.** `counts.py` makes a copy of the repository whose model writes down, at every step, the step's number and
the address of its instruction. Each program then did its own measuring run on it: [B8Script](https://github.com/robbbates/B8Script)'s eight speed runs and its games, BASIC's and Lisp's
benchmarks, CP/M's six programs, Zork's walk through the game, the Apple 1's BASIC programs and B8Script suite, the Z80's programs (without Turbo Pascal,
which is not in the repository), Pascal's benchmarks. The steps a program spends waiting for a key are left out. **FILES is not in the count:** it has no
measuring run, and its time is the serial line's.

**A trial is called "measured" here only if all of this was done:** its steps and codes written into a copy of `gal/steps.txt`, SEQ and CTL made from that
and all eight GALs assembled to fuses, the products counted, `tools/timing.py` run, `tools/test_gals.py` run on the fuses, the ROMs written for it, and
their measuring runs passed. Everything else is called reckoned. The long suites (ZEXDOC, 8080EXM, `tools/break.py`) were not run on any trial.

**Everything was measured on `revision-5` as it stood at `2623cc8`.** The branch has that revision's later commits merged in. They change no GAL, no ROM
source and no board file. They do change Pascal's measuring run (`tools/test_pascal.py`), so Pascal's step counts here are those of the run as it was.

## 2. Faults, worst first

### Fault 1. The reset button can, on paper, put a sliver on `/WR`

**What happens.** `/RST` clears SEQ's six step registers at once, whatever the clock is doing: that is what "asynchronous" means. "At once" is not exact. Each
register clears a little before or after its neighbours, so for a moment the step number is something in between. CTL turns step numbers into control lines, and it
is not clocked, so it sees the in-between number.

FETCH is step 28: S4, S3 and S2 on. If S3 clears first, the number is 20 for a moment, and 20 is `block`, a step that writes. If S2 clears first it is 24,
`a_ram_ptr`, which writes too. Only if S4 clears first is it harmless. `/WR` is these steps AND "the clock is low". So:

**a reset that arrives while the clock is low, in FETCH or one of nine other steps, shows CTL a write step for as long as two of SEQ's registers differ in
clearing.** MAR is wherever the last instruction left it, and the ROM is talking. If the sliver were a real write, one byte of RAM would take the next instruction's byte.

| | |
|---|---|
| Steps where it can happen | FETCH, `jump_low`, `jump_short`, `rom_marl`, `rom_marl_p`, `a_marl`, `a_marl_p`, `jump_page`, `ram_marh_lmp`, `ret_page`: 10 of 53 |
| How often a press finds one, with the clock low | About one in six: FETCH alone is about a third of all steps (part 2 will count it) |
| How long the sliver is | The difference between two registers of one chip clearing: under a nanosecond or two. No sheet gives it |
| What a write needs | 45 ns by the RAM's sheet. CTL itself takes 3 to 15 ns to pass anything on, and swallows what is much shorter |
| While running, with no reset | **Cannot happen.** The step number changes only just after the clock goes high, and `/WR` needs it low. `edges.py` shows all 90 changes quiet |

**How sure.** That the in-between numbers are write steps: certain, it is read from CTL's fuses (`edges.py`). That a pulse comes out of CTL: I think not,
and cannot show it from any sheet. That a pulse that short writes a RAM cell: less likely still. But a reset is meant to keep RAM: B8Script's editor counts
on it. And a wrong byte once in some thousand presses would be very hard to find afterwards. That is why it is first.

**The same in-between numbers reach `/RD`, `/ROM_OE` and `/A_OE`.** Those do no harm: a read of RAM changes nothing, the UART is being reset at that moment, and two
talkers for a nanosecond is less than every change of step has anyway.

| | What it is | Cost | Gain |
|---|---|---|---|
| **A. Leave it** | Trust that CTL swallows it. Test on the first board: fill RAM, reset a few thousand times from a pin of the serial cable, compare | Nothing now. If the test fails, B or a bodge wire | - |
| **B. New step numbers** | Give the write steps numbers that are not "inside" any other step's number, so no order of clearing passes through one. SEQ and CTL change, and `gal/steps.txt`. No track | **Tried: it fits, but not with SEQ's pins as they are** (below). Three of SEQ's six step bits change places on U3, which is a change to the schematic. SEQ has 6 products to spare afterwards where it has 8 today | Cured for good, with no input of CTL spent |
| **C. `/RST` to CTL** | One track: `/RST` to pin 8, 9, 10 or 13 of U4. Then, when wanted, three terms of `/WR` get one more input: "and not in reset". No product term more | One track. One of CTL's four spare inputs. One sentence to explain: *while reset is held, nobody writes* | Cured for certain: `/RST` reaches CTL at least 3 ns before SEQ's outputs begin to move |

A write that is really going on when reset arrives is cut short in all three. That cell may hold anything. But the program was writing it, and is being stopped.

**B was tried** ([`renumber/`](../experiments/hardware-study-3/README.md)). The search gives every step a number, and counts what `tools/steps.py` counts: the
products of each pin of SEQ and CTL, and the changes of step in which `/RD` could flicker. It got one rule more: *from no step may clearing some of the bits
that are on give the number of a step that writes*. On today's numbers it counts the same products as the repository's own tool, pin for pin, and finds the same
ten steps as `edges.py`.

| | Tries | Result |
|---|---|---|
| Step bits on the pins they have today | 1.5 million, two starts | **Does not fit.** The best is 3 products past one pin's room (S1 wants 17, its pin has 14) |
| Step bits on any of U3's six step pins | 1.5 million, two starts | **Fits, both times.** No write step under any other step, `/RD` quiet, every pin within its room. CTL 43 products (37 today), SEQ 89 (88 today) |

What it costs to take B: S0, S1 and S2 change places on U3, because S1 now wants 16 products and S0 wants 14, and their pins have 14 and 12 (free now, since nothing is routed). 43 of the 53 steps get new numbers, so `gal/steps.txt`, SEQ and CTL are
made again, and the tools and tests that name step numbers follow. No ROM changes: a ROM never sees a step number. `block` loses its place under FETCH and
pays for it with 8 products that are there to pay. **It was found by my search and not built:** no fuses were made from it and `tools/test_gals.py` has not run it.
The numbers are in `renumber/found.out`.

**Recommendation:** C, as before. Route the one track to whichever spare pin of U4 is nearest, and change no GAL file. An input that the fuses do not look at does
nothing. Then test as in A on the first board. If the test ever fails, the cure is three words in `CTL.pld`. B does the same with no track, but it moves three
pins, renumbers the machine and leaves SEQ two products poorer, all to save one of CTL's four spare inputs. I would keep B in the drawer for the day those four
inputs are all wanted.

### Fault 2. A read of the UART: the address arrives 7 ns ahead only on usual numbers

**What happens.** In `LDA cell`, MAR takes the UART's address at a clock edge, and `/RD` comes on in the step that begins at that same edge. The address and `IO`
are there one GAL's clock-to-output after the edge. `/RD` is there SEQ's clock-to-output plus CTL's delay after it. The UART asks for the address and its select 7 ns
before `/RD`. By the sheets that gap is anything from 3 ns the wrong way to 21 ns the right way. On usual numbers it is 9.

**If it bit:** for a few ns the UART would see `/RD` with `IO` on and the low address bits not yet settled, which is a sliver of a read of another register. Only one
such read does anything: of the receive register, which takes a character out of the FIFO.

**How sure.** The numbers: as sure as the sheets. That it bites: I doubt it. Three chips of one family on one board are never at opposite corners, and a 16550 does not act on a
strobe of a few ns. **A real board answers it:** paste a long text at full speed and compare what arrives.

**Smallest cure, if a board shows it: software only.** Read the UART as `LDM cell` then `LDA M`. Then the address is there a whole step before `/RD`. One byte
and one step more for each read of the UART, in about ten places of each ROM. No GAL, no wire.

### Fault 3. The end of a write to RAM has 1 to 6 ns to spare

**What happens.** The RAM asks that the address stays until `/WR` has risen (tWR, 0 ns). `/WR` rises one CTL delay after the oscillator's edge. The address moves one
CTL delay (for `CLKD`), R1, and one clock-to-output after it. So the margin is R1's delay plus the least clock-to-output: about 3 ns, less whatever the two CTL outputs
differ by. **One chip: +0.8 ns. Usual: +6.2 ns.** The same holds for the data in `STI` and `STC`, where the ROM's next byte follows.

This is how most small machines of this kind write, and they work, because a RAM's own address path is slower than its write line. R1 is what makes it sound here: it
puts `CLKD` deliberately after `/WR`.

**Two things follow, and neither is a change:**

- **`/WR` should not be made late.** It goes to J4. Each 100 pF hung on it there costs about 2.5 ns of this margin. A card on J4 should take `/WR` into one gate
  input and no more. This belongs in the notes on J4 in `docs/wiring.md`.
- **R1 is the trim.** A bigger R1 moves every register later against `/WR`, and so widens this margin: about 0.7 ns for each 10 ohm. It costs nothing else until the clock's
  edges get slow, somewhere past 100 ohm. If a board ever shows a wrong byte in RAM under a memory test, R1 from 33 to 68 ohm is the first thing to try.

**How sure.** Fairly. It hangs on the 2 ns I assumed between two outputs of CTL.

### Fault 4. A store to the UART: the data stays 5 ns only on usual numbers

The UART asks that the data stays 5 ns after `/WR` rises. By the sheets' least numbers A can let go of the bus, or the ROM come on, before `/WR` has risen.
Sheet: 11 ns short. One chip: 1 ns short. Usual: 20 ns to spare. **In practice the bus keeps its level by itself:** over 100 pF, and the GALs' pin-keepers, hold it until the ROM drives
the next instruction byte. For a real board to show. If it did: nothing cheap cures it, but nothing suggests it will.

### Smaller things

| | What | What to do |
|---|---|---|
| **The oscillator's duty** | `/WR` is as long as the clock is low. `timing.py` takes 45% at worst, and the write then has 1 ns to spare (60 needed, 61 there). The parts list names no oscillator. A can of 40% to 60% gives 54 ns | Buy one whose sheet says 45/55. Most 7.3728 MHz cans do |
| **Current** | The six -15 GALs take 65 mA each as a rule and up to 115, the two -10s 85 and up to 140. With the rest: **640 mA usual, 1,120 mA at the most.** `kicad/README.md` says about 600 before memory and UART, which fits. The reset chip trips at 4.50 to 4.75 V | A 5 V supply for 2 A, and a short thick cable. Never the serial cable's 5 V (JP1) |
| **Two talkers between steps** | Each pair, worst corner: the two can both drive for 6 to 22 ns, or nobody for 12 to 47 ns (table 4 of `ends.py`). On usual numbers both are near nothing | Nothing. Every bus with three-state parts does this. The decoupling capacitors are there for it: one each, all 12 found on the board |
| **`CLKD` to the seven GALs** | A register in one GAL feeds a register in another with 2 ns of hold to spare by the sheets (5 usual). So `CLKD` may arrive 2 ns apart: 30 cm of track | Route `CLKD`'s branches about alike. A star from R1, or one run past all seven |
| **Loads** | A data line has 6 to 8 GAL pins, the ROM, the RAM, the UART and J4: 103 to 119 pF at the most. The memories are timed into 30 pF, so they are about 4 ns slower than their sheets. The tightest path has 26 ns to spare | Nothing |
| **A byte that is no instruction** | The model stops with a fault. The real machine goes to step 35, then 27, then on as `op A`: step 27 **stores whatever the bus floats at** into the cell MAR is on, and the program carries on | Nothing: no ROM has such a byte in its path. Worth a line in `docs/hardware.md` |
| **MAR at a reset** | The model keeps MAR. The fuses say the RESET step loads MAR's low byte from a bus nobody drives | Nothing: all nine ROMs name a cell before they use M. Worth making the model do what the fuses do |
| **`PEEK` at the UART, in BASIC** | BASIC's `PEEK` reads with `LDA M+`, which moves MAR as `/RD` lets go. The UART asks that the address stays 20 ns. `FORMAT.BAS` does it 7,200 times, at the modem status register: harmless there. A `PEEK` of `$FEF7` could take a character | A line in the BASIC manual, or `PEEK` by `LDA M` for page `$FE`, as `POKE` already does |
| **SEQ's products** | `tools/steps.py check` counts 89 for SEQ. The docs say 88 | A number to correct |

## 3. The count: where the steps go

The whole of it is in [`experiments/hardware-study-3/counts.md`](../experiments/hardware-study-3/counts.md): every instruction, every step, and each
program's commonest pairs and threes. Three small tables say most of it. All numbers are % of a program's steps.

**By kind of instruction** (an instruction's FETCH is counted with it):

| | B8Script | BASIC | CP/M | Lisp | Zork | Apple 1 | Z80 | Pascal |
|---|---|---|---|---|---|---|---|---|
| Loads, logic and sums into A | 31.4 | 30.9 | 26.9 | 37.2 | 34.8 | 27.1 | 28.2 | 31.1 |
| Sums into a cell, `INC`, `DEC`, `POP` | 19.1 | 9.7 | 13.9 | 6.8 | 12.1 | 16.5 | 14.9 | 21.0 |
| Stores | 11.1 | 18.0 | 19.6 | 14.8 | 16.6 | 19.4 | 19.1 | 19.0 |
| Pointing MAR | 15.8 | 22.2 | 24.2 | 23.7 | 14.7 | 22.5 | 20.8 | 11.7 |
| Jumps | 14.8 | 13.6 | 4.0 | 11.7 | 15.4 | 3.8 | 5.9 | 11.2 |
| `DISP` | 5.2 | 2.5 | 11.3 | 1.6 | 2.1 | 10.5 | 10.0 | 2.5 |
| `CALL` and `RET` | 2.6 | 3.0 | 0.2 | 4.2 | 4.3 | 0.2 | 1.2 | 3.5 |

**What the blocks do:**

| | B8Script | BASIC | CP/M | Lisp | Zork | Apple 1 | Z80 | Pascal |
|---|---|---|---|---|---|---|---|---|
| Steps for an instruction | 2.46 | 2.45 | 2.37 | 2.41 | 2.50 | 2.43 | 2.43 | 2.64 |
| The step is a FETCH | 40.7 | 40.8 | 42.2 | 41.5 | 40.0 | 41.1 | 41.2 | 37.9 |
| The ROM talks | 58.7 | 64.2 | 49.3 | 62.8 | 64.3 | 51.4 | 52.6 | 58.6 |
| RAM or the UART talks | 26.1 | 23.4 | 31.4 | 24.4 | 20.0 | 27.9 | 28.8 | 23.9 |
| A talks | 15.2 | 12.4 | 19.4 | 12.9 | 15.7 | 20.7 | 18.6 | 17.4 |
| RAM is neither read nor written | 62.6 | 64.8 | 54.4 | 65.8 | 68.2 | 57.2 | 57.2 | 61.2 |
| The ALU does nothing | 77.6 | 82.8 | 82.1 | 80.0 | 80.2 | 81.6 | 81.4 | 78.3 |
| RAM idle and the ALU idle, both | 57.6 | 62.1 | 51.4 | 59.9 | 62.1 | 52.6 | 52.8 | 55.9 |

**Pairs and threes in a row:** what would be saved if the pair were one instruction with one FETCH. A blank means the pair is not among that program's 32
commonest, so under about 1.

| | B8Script | BASIC | CP/M | Lisp | Zork | Apple 1 | Z80 | Pascal |
|---|---|---|---|---|---|---|---|---|
| `LMP ; DISP` | | | 3.8 | | | 3.5 | 3.3 | 0.8 |
| `LMP ; LDA M+` | 2.3 | 1.5 | | 4.5 | 1.9 | | 0.8 | 1.3 |
| `LDA M+ ; STA r` | | 2.8 | 3.2 | 1.9 | 1.7 | 2.7 | 2.4 | |
| `STA r ; LDA r` | 0.9 | 0.6 | 3.0 | 1.3 | | 1.3 | 1.8 | 0.9 |
| `SUB #n ; Jcc` | 2.5 | | | | | | | |
| `INC r ; Jcc` | 2.2 | 1.0 | | | 1.5 | | 0.7 | |
| `LDA #n ; ADDS r` | | | 1.2 | | | 2.3 | 1.7 | |
| `STA (i) ; INC r`, the push | 1.1 | | | | | | | 1.0 |
| `INC r ; LMP ; DISP` | | | 3.4 | | | 1.8 | 2.7 | 1.4 |
| `ADDS r ; LMP ; DISP` | | | 2.1 | | | 4.4 | 3.0 | |
| `Jcc ; LMP ; LDA M+` | 4.1 | 2.6 | | | 2.8 | | | |

**What the count says.**

- **There is no hot spot.** The commonest pair in any program is under 5%. Nothing here is a third of the steps waiting to be found.
- **Two taxes are everywhere, and they are the machine's shape.** Four steps in ten fetch a code. Another 12 to 24 in a hundred point MAR. Both come
  from one bus and one address register: a byte's address has to be brought before the byte can be. An instruction can be made longer, so that one FETCH
  serves more work, and that is all that fuses can do about it.
- **`LMP` is the one instruction with a tail.** It is followed by `DISP` or by `LDA M+` nearly every time, in every program: MAR was pointed in
  order to read there. That is options 2 and 3.
- **The idle blocks cannot be given work.** RAM and the ALU both idle in more than half of the steps, and that looks like waste. But whatever they
  did would have to come and go by the one bus, and the bus is busy in every step. What can be done beside a talker is counting and loading, and the
  machine does that already: PC counts while the ROM talks, and MAR is pointed at a register during its FETCH.
- **Six instructions are never run,** and five of them cost nothing: `AND A`, `OR A`, `XOR A`, `SUBS M+` and `SBBS M+` fall out of the regular
  coding. `POP cell` has a code and a step of its own that no ROM uses.

## 4. The options

Three, where five were allowed. All are fuses and ROMs: none moves a wire, and each can be taken after the board is built.

### Option 1. Leave it as it is

The fuses that are in the repository have every long test behind them: ZEXDOC, 8080EXM, all the faults of `tools/break.py`, every program's suite.
Nothing in part 2 is a fault. The largest gain on offer is 7.5% for one program and under 5% for the rest, which nobody will see without a stopwatch.

**Cost:** none. **Recommendation:** this, for the first board.

### Option 2. `LMP` that runs on

`LMP` points MAR by a pointer, and then goes back to FETCH for an instruction that is nearly always `DISP` or `LDA M+`. Two new instructions go
straight on into that instruction's steps: `LMPD` is `LMP ; DISP` in 5 steps where the two take 6, and `LMPA` is `LMP ; LDA M+` in 4 where the
two take 5. They do nothing that the pair does not do, so a ROM changes by swapping two lines for one.

| | Steps today | With `LMPD` and `LMPA` | Saved | Places changed | How it was checked |
|---|---|---|---|---|---|
| B8Script | 3,668,808,455 | 3,573,182,649 | **2.61%** | 5 | measured; its suite passes |
| BASIC | 19,200,191 | 18,884,621 | **1.64%** | 36 | measured; its 850 tests pass |
| CP/M (8080) | 5,077,455,979 | 4,917,113,946 | **3.16%** | 3, and `NEXT` | measured; each instruction held against the reference |
| Lisp | 88,519,989 | 84,498,522 | **4.54%** | 79 | measured; its tests pass |
| Zork | 1,093,975,077 | 1,070,147,640 | **2.18%** | 55 | measured; the game's text held against the reference |
| Apple 1 (6502) | 2,835,711,798 | 2,734,111,388 | **3.58%** | 10, and `NEXT` | measured; its BASIC programs and B8Script suite pass |
| Z80 | 1,275,546,269 | 1,230,361,096 | **3.54%** | 7, and `NEXT` | measured; each instruction held against the reference |
| Pascal | 3,445,696,189 | 3,372,599,923 | **2.12%** | 35, and `NEXT` | measured; held against its reference interpreter |
| FILES | no measuring run | | reckoned: nothing to notice | 2 | built, not run: its tests want a program this session did not have |

`LMPD` alone gives CP/M 2.74%, the Apple 1 3.22%, the Z80 2.97% and Pascal 1.03%, and the other programs nothing. `LMPA` is what makes it an idea for
all of them. In CP/M's own measure, a 2 MHz 8080 is 1.14 times as fast as the VMH11 today, and 1.18 times with this.

**Measured, from the fuses.** All eight GALs assemble and fit. SEQ goes from 89 products to 103, and its fullest pin has 12 of 12. CTL stays at 38.
`tools/timing.py` is unchanged: a step can be 133.3 ns. `tools/test_gals.py` passes on the fuses: 20,000 instructions, 300 power-ups, all 228 codes.
Part 1's trials on the new fuses: `IO` is right in every case, `/WR` is quiet while the clock is high in all 152 changes of step, the steps no
instruction uses all lead back to real ones, and `/RD` does what it does today. RESET, WAKE and FETCH keep their numbers, so fault 1 is neither
better nor worse.

**Cost.**

| | |
|---|---|
| GALs | New fuses for SEQ and CTL. **The four new steps fit on no free number, so 21 of the 53 steps get a new number** (a search finds them: `numbers-lmp2.txt`). No pin moves |
| Wires | None |
| Room used | 4 of the 11 free step numbers, 4 of the 32 free codes (`$55`, `$56`, `$57`, `$5C`), 14 of SEQ's 31 free products |
| ROMs | All nine assembled again. The changes are one line for two, 232 places in all, and the four `NEXT` macros. No ROM gets bigger |
| Tools | The assembler, the model, the fuse test, the cheat sheet and the stepper take their tables from `gal/steps.txt` again. Three C test benches know steps by number (`disp_low` is 17) and have to take them from the table |
| Tests | The long suites again, once: ZEXDOC, 8080EXM, `tools/break.py`. They were not run on the trial |
| To understand | One sentence: "`LMP` need not go back to FETCH: `LMPD` runs on into `DISP`, `LMPA` into `LDA M+`." No new rule, and no step does anything that a step does not do today |

**Not measured:** the long suites; FILES; and the trial changed only the places a simple rule finds (`LMP`, and `LDA M+` on the next line), so a hand
that knows each ROM may find a few more.

**Recommendation:** the one change I would make, if any. It is one idea, it helps every program, and it brings no new rule. But it is worth 2 to 5%, and
it can be taken any day after the board runs. I would not hold the board for it.

### Option 3. `NXT`: the whole way to the next instruction in one

This is the first wish as it was written. `NXT i` is `INC i ; LMP ; DISP` in 7 steps where the three take 9, for an interpreter that steps its pointer
by one. `NXT r,#n` is `LDA #n ; ADDS r ; LMP ; DISP` in 8 steps where the four take 11, for one that steps by the length of what it just ran. It comes
on top of `LMPD`, and was built and measured without `LMPA`.

| | Steps today | With `LMPD` and `NXT` | Saved | With `LMPA` too | How it was checked |
|---|---|---|---|---|---|
| CP/M (8080) | 5,077,455,979 | 4,746,421,241 | **6.52%** | about 6.9% | measured; each instruction held against the reference |
| Apple 1 (6502) | 2,835,711,798 | 2,622,407,979 | **7.52%** | about 7.9% | measured |
| Z80 | 1,275,546,269 | 1,183,878,557 | **7.19%** | about 7.8% | measured |
| Pascal | 3,445,696,189 | 3,375,292,218 | **2.04%** | about 3.1% | measured |
| B8Script, BASIC, Lisp, Zork, FILES | | no change: they have no use for it | 0 | as option 2 | not run |

The column "with `LMPA` too" is reckoned: option 2's gain from `LMPA` added on. The three together were not built.

**Measured, from the fuses:** all eight GALs fit, `tools/timing.py` is unchanged, `tools/test_gals.py` passes, `IO` is right.

**Cost,** beside all of option 2's:

| | |
|---|---|
| GALs | New fuses for MARL as well: the codes `$60` to `$7F` name a register, as `$80` to `$FF` do today |
| Room used | 5 step numbers (7 with `LMPA`), and **27 of the 32 free codes**, 28 with `LMPA`: 4 would be left for everything that comes after |
| An open end | The numbers the search found move WAKE from 16 to 1, and then `/RD` can pulse once after each reset, between WAKE and FETCH. Searches that rule this out found no numbers that fit, after some five million tries. More searching may find them. It is not known that they exist |
| To understand | A new rule: **a step may change F** on its way to the next. Today a step keeps F or clears it. `NXT` needs F to become "add", and then "jump". That is more than a few sentences, and I name it as a cost |
| ROMs | The four interpreters' `NEXT` macros, beside option 2's places |

**Recommendation:** leave it. It spends nearly all the codes that are left on three programs, it brings the one new rule of the whole study, and its
numbering has an open end. If CP/M's speed comes to matter more than everything else, it is here, built, and can be taken up again.

## 5. Wishes two and three, and the push: one lack

**A byte has exactly one place to wait from which it can be put back on the bus, and that is A.**

RAM holds bytes too, but only the cell that MAR is on can talk, and MAR is the very thing these wishes want to change. MAR, PC, F and the page bits
hold bits and have no way to the bus: they can be loaded, and never read.

**Wish two: store A at an address of 16 bits.** That needs three bytes held at once: the data, the address's high half and its low half. The data
sits in A. Each half of the address is in a RAM cell, and to read a cell MAR has to be on it.

| Order | What happens |
|---|---|
| Low half first | MAR goes to the cell with the low half, and takes it. MAR is now on `$FE`:low. The high half has to come from somewhere: A (no, it holds the data), the ROM (only if it is a constant), or the cell MAR is now on (only if the program put the high half there beforehand) |
| High half first | MAR is now on high:something, out in the guest's memory, and the low half's cell cannot be reached without losing the high half |

So it works only when the data is a constant from the ROM (`STI`, `STC`), when half the address is a constant (`LML r,#p`), or when the program
has planted the address beforehand. The programs do that last one today, with `PLANT` and `ATPLANT` in page `SCR`. It is the best that can be had.

Four ways round were tried on paper, and each one fails:

| Way round | Why not |
|---|---|
| Swap A and a cell by three XORs | A sum into a cell changes A too. There is no swap |
| PC as the seat: jump into a table in the ROM that gives the byte back | PC then no longer knows where the program was |
| The UART's scratch register | It is a cell like any other: MAR has to be on it |
| `LMH r`: load only MAR's high half from a register | Pointing MAR at the register moves MAR's low half |

**Wish three: put A into a register and leave MAR alone.** A register is a RAM cell. MAR has to go there and then come back, and its 16 bits
have no seat while it is away: A holds the data. It is the same lack, seen from the other side.

**The push,** `STA (i) ; INC r` as one. It can be had as an instruction, by giving the cell's number a second time as a ROM byte. That is 6 steps, and
the two take 6 today. No gain.

**A `CALL` that saves PC, and a true interrupt,** fail on the same lack: PC has no way to the bus, so nothing can save it.

**The cure is a latch,** eight flip-flops with an output enable that sit on the bus. That is a twelfth chip. And all eight GALs' outputs are spent, so
no GAL can be one. This is the wall of the 11 chips, and I think it is a good wall: it is what "one bus, one address register" means.

## 6. Interrupts and timers

**What the programs spend on it today.** A program that wants to know whether a key has come asks the UART: `LDA LSR`, a test and a jump, 7 to 8 steps.

| | B8Script | BASIC | CP/M | Lisp | Zork | Apple 1 | Z80 | Pascal |
|---|---|---|---|---|---|---|---|---|
| Asking the UART, % of steps | 0.42 | 1.77 | 0.01 | 0.42 | 0.36 | 0.06 | 0.00 | 0.06 |

**A true interrupt: no.** An interrupt breaks into a program and later goes back to where it was. "Where it was" is PC, and PC cannot be saved:
section 5. Nor can MAR. And A could only be saved into a cell, which needs MAR. No number of fuses changes that.

**What could be had,** with one track from the UART's `INTRPT` (pin 33, open today) to a spare input of CTL:

| | What it is | Gain | Cost |
|---|---|---|---|
| A. Nothing | Programs ask the UART, as today | | |
| B. A jump on the line | "Jump if the UART wants something": 2 to 3 steps, and A is kept | Under about 1.2% in BASIC, under 0.3% elsewhere. Reckoned | The track, a code, one or two steps |
| C. A `DISP` that looks at the line | An interpreter's `NEXT` goes to its own handler instead of the next guest instruction, when the line is up. The guest (an 8080, a 6502, a Z80) gets real interrupts, at no cost in steps | A thing no program can do today. Nobody has asked for it | The track, a code, a step. Reckoned, not built |

Two things about B and C that are not on paper yet. The line changes on the UART's own time. The UART runs on the same oscillator, so the line most
likely always changes at the same point in a step, but no number in its sheet says where. If it changed just as PC looked, PCL and PCH could
disagree about whether to jump. A real board would have to show that, before a program leans on it. And part 1 would like one of CTL's four spare
inputs for `/RST`. That leaves three.

**The track is the only part that is copper.** A wire soldered from pin 33 to CTL's pin does the same, later.

**Timers.** There is none, and none can be made from what is there. The UART has no timer a program can set. No GAL has an output left for one. A
divider is a chip. A timer on a card at J4 could only be asked, like the UART. What the machine does have is exact time: every step is 135.6 ns, so a
loop of known length is a clock, and that is how the programs wait today. One idea in software is untried: the UART's transmitter takes exactly one
character's time to send, so a program that is sending nothing could send NULs and count them. It would put NULs on the serial line.

**Recommendation:** A. Add the `INTRPT` track only if it routes without trouble. No fuses for it until a program wants C.

## 7. The gut feeling

**Is there a plainly better way to share out the work, or something that is there and not needed? No. I looked for one, and this is why I think so.**

**The three pairs are as dense as through-hole gets.** PC with the page bits, MAR with `IO`, and A with the ALU are each two GALs. A 22V10 has ten pins that can be outputs,
and all sixty of the three pairs are spent: on register bits, on the carries between the halves, and in the ALU on the carry from bit to bit. A counter
that loads is the best thing a 22V10 can be. Done in 74-series, each pair would be more chips, not fewer.

**The limit is pins, not logic.** CTL uses 38 of its 120 products, and every one of its ten outputs. SEQ uses 89 of 120, and every output. Eight
inputs are free on the whole board, and an input without an output leads nowhere. So moving work from one GAL to another frees nothing: there is
logic to spare everywhere and no pin to bring it out on.

**The two taxes cannot be shared out differently.** The FETCH and the pointing of MAR (section 3) are what one bus and one address register cost.
The machine already overlaps what can be overlapped: PC counts while the ROM talks, and MAR is pointed at a register during the FETCH of the code
that names it. The next overlap would be fetching the next code while this one works. That needs the code held somewhere while the bus does something
else: the latch again.

**The idle blocks are not waste that can be collected.** Section 3.

**What is there and not needed:** `POP cell`, one code and one step. That is all. The five other instructions that no program runs cost nothing.

**One thing I had not expected.** The step numbers were grown, one stage after another, and each new step went where it fitted. A search over all the
numbers at once finds room for four or five more steps with no wire moved, where the free numbers as they stand have room for none. So the sequencer
is not full, as it looks. That matters only if steps are wanted, and the only steps I would want are option 2's.

**So:** the hunch that found a third of the steps twice before has, I think, nothing left to find here. What is left is 2 to 7%, in options 2 and 3. The
machine is at its wall, and the wall is the chip count.

## 8. What part 1 did, item by item

| The prompt's item | What I did | Found | How sure |
|---|---|---|---|
| 1. Datasheets | Section 1 | `timing.py`'s numbers are the sheets'. Faults 2, 3 and 4 are what it does not ask | The numbers came by a paraphrase: see section 1 |
| 2. Two talkers | `ends.py`, table 4: each pair, the old one's slowest let-go against the new one's fastest take-hold | 6 to 22 ns at worst, near nothing as a rule | Sure of the sums. A scope shows the truth |
| 3. The ends of a write | `ends.py`, tables 1 and 2: both ends, RAM and UART, least and most mixed | Faults 3 and 4. The start of a write and its length are sound: 4 ns to spare at worst | Fairly |
| 4. Lines that flicker | `edges.py`: all 142 changes of step from CTL's fuses, 90 that a program makes and 52 that the reset button makes, each line, both halves of the clock | `tools/steps.py`'s check of `/RD` is right, and enough for a running program: no change of step between two steps that do not read can pulse `/RD`. It leaves out `block` to itself, which is quiet. `/ROM_OE` and `/A_OE` only ever overlap a little. T comes late, and only PC_LD looks at it, and PC takes it at the clock: harmless. **`/WR`: fault 1** | Sure: read from the fuses |
| 5. Reset | `spare_steps.py` and `edges.py` | SEQ cannot come out in a step that does not exist: RESET is 0, WAKE is 16, one bit apart, and the fuses agree. A GAL powers up with its registers clear, so SEQ is in RESET before `/RST` is even low. The 11 unused numbers: none has two talkers, and each is back in a real step within two. The flash cannot be written: its `/WE` is on +5V. The UART comes out of reset up to 0.3 µs after SEQ does, and the soonest store to it in any ROM is 0.7 µs after: all right | Sure of the logic. The 0.3 µs is reckoned from the pull-up and the transistor's threshold |
| 6. The UART | `io_ahead.py`; `uart_audit.py`, by listing and by running every program's tests on a counting model | `IO` is right for every address MAR can be given, in all 134 million cases. Every program reads the UART by `LDA cell` and stores by `STA cell`, at `$FEF8` to `$FEFE` only. Nobody touches `$FEF0` to `$FEF7`. Never two accesses in two steps running: the gap is 72 ns at least where 40 is asked. The two exceptions are both `FORMAT.BAS`: its `POKE`s are as good as `STA cell`, its `PEEK`s are the row above. **And fault 2** | Sure of the counts. FILES was driven by hand, not by its own tests: they need a program that is not installed here |
| 7. Schematic against fuses and sheets | `pins.py`: every pad of `kicad/vmh11.kicad_pcb` against the fuses' pins, and against pin tables typed from the datasheets | **No pad on a wrong wire.** Power and ground on every chip. The unused inputs (CTL 8, 9, 10, 13; SEQ 2, 13; PCL 13; MARL 13) are open, which is right for this GAL: it has pin-keepers. The UART's unused inputs are all tied. Loads, capacitors, current and R1: above | Sure for the board file. `tools/check_kicad.py` wants KiCad itself, which is not here, so the schematic file was not held against the board file |

## 9. Looked at and dropped

| | Why |
|---|---|
| A reset that is clocked in instead of asynchronous | For one step the six registers could disagree about whether reset had come, and the step number would be anything, for a whole step. Worse than a sliver |
| Slowing `/WR` or the address with a capacitor | It moves one margin into another. R1 already does it properly |
| A resistor in `/WR` at J4 | It would cure a heavy card, and the card can do that itself |
| The bank switches moving while it runs | The ROM's address changes under the program. That is what a switch is for; the docs say reset afterwards |
| **Part 2.** A second `DISP`, to 256 places more | One step and one code would do it. Only the Z80 wants it, and its author reckons 3 to 4%. Not built. Worth another look only if the Z80 is the program that matters |
| An answer to two cells at once | One step. Only the Apple 1, 2.8% at the most, and only where the two cells are neighbours |
| The carry to a cell and back | It needs a function of the ALU, and the ALU is full |
| `LDA M+ ; STA r` as one | A common pair in six of the programs, and no gain: a register's code points MAR during its FETCH, which is why it is quick. Joined, the register would be a ROM byte, and that is 4 steps, as today |
| Test and jump in one | Turned down before. The count gives no new ground: the two commonest forms are 2.5% and 2.2% in B8Script, and 1.5% or less elsewhere |
| A store of a constant that leaves MAR alone, clocked like the card's clock | Reckoned at 3.4% for Pascal and 2.8% for Zork, under 1% elsewhere. It would give the UART less hold than fault 4 does |
| A store through a planted pointer as one instruction | Under about 1% |
| Taking out the instructions nobody runs | It frees one code and one step (`POP cell`). Not worth a change by itself |
| `NXT r,#n` alone, without `NXT i` | Numbers were found that fit. Its gain lies between `LMPD`'s and option 3's, and it brings the same new rule |
| `NXT` with fewer codes | If all four interpreters kept the guest's PC in the same registers, `NXT` could do with a few codes instead of 24. Reckoned, not tried. It would not take away the new rule |
| A tick from the UART's transmitter | Section 6. Untried, and it puts NULs on the line |

## 10. What only a real board can tell

| Question | How |
|---|---|
| Does a reset ever change a byte of RAM? (fault 1) | A test ROM fills RAM and checks it after each reset. Reset it some thousand times, from a spare line of the serial cable or a 555, not by hand. A scope on `/WR`, triggered by `/RST` |
| Does a read of the UART ever take a character it should not? (fault 2) | Paste a long text at full speed, many times, and compare |
| The end of a write (fault 3) | A memory test with a pattern that changes the address's every bit after each store, warm and cold, at 4.75 and 5.25 V. Then the same with R1 at 22 ohm, to see how much room there is |
| A store to the UART (fault 4) | Set the scratch register, read it back, a million times |
| How long two talkers really overlap | A scope on +5V at the ROM's pin, and on a data line |
| The clock's shape at the seven GALs, and its duty | A scope at the far end of `CLKD` |
| The current | A meter. Before the first chips go in, by the steps in `docs/power-up.md` |
| Option 2 or 3, if one is taken | Nothing new for option 2: its steps are kinds of step the machine has today. For option 3, the pulse on `/RD` after a reset, with a scope, unless numbers are found without it |
| Whether a jump can look at the UART's `INTRPT` line safely (section 6) | A test ROM that jumps on the line some millions of times while characters come in, and counts a jump that went wrong |

## 11. To run it all again

[`experiments/hardware-study-3/README.md`](../experiments/hardware-study-3/README.md) has each trial, what it reads and how long it takes. Part 1's trials take seconds, bar the counted run. Part 2's count takes about an hour, and a trial with its measuring
runs about as long again.


## 12. What a twelfth chip would give, on this machine

Added by the hardware session on 29 December 2026, because Robb asked. **No chip is being added.** The 21 to 29% that the second study had for
overlap was measured on the instruction set before revision 5, and does not hold any more. Revision 5 took much of the same waste out with fuses. [`twelfth.py`](../experiments/hardware-study-3/twelfth.py)
counts the pairs of instructions again. Each number is **the most** that could go, in % of all steps:

| | B8Script | BASIC | Lisp | Zork | CP/M | Pascal |
|---|---|---|---|---|---|---|
| Overlap: a buffer between the ROM and the bus | 14.4 | 15.8 | 20.0 | 16.6 | 20.0 | 16.2 |
| The same, if MAR could also hear the ROM directly | 24.2 | 24.2 | 26.9 | 25.0 | 32.4 | 27.1 |
| A spare register on the bus | 0.5 | 0.8 | 6.6 | 1.7 | 4.7 | 4.8 |

- **Overlap has lost its easy fit.** A register's instruction gives MAR the register's number during its FETCH, over the bus, and in an overlap the bus is busy. MARL has no pin left
  to hear the ROM another way, so the second row wants more than one chip. The first row also needs a line that tells PC to count when the ROM is not on the bus, and CTL and SEQ have no output left.
  Nobody has tried to fit it.
- **The spare register** wants two control lines, to load it and to let it talk, and there are none. A 22V10 could work both out for itself from `/ROM_OE`, `/RD` and `/A_OE`. Reckoned, not built.
- **A stack pointer** would save some 6 or 7% in B8Script and Pascal, and nothing in the rest. Reckoned from how often `POP i` and `STA (i) ; INC r` come.
- **For comparison:** a clock of 9.216 MHz, with a fast RAM, is worth 20% of the time in every program, and no chip is added.
