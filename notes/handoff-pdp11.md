# Handoff: the PDP-11 in ROM bank 14, for MINI-UNIX

The stage is stage-pdp11.md, the study [`unix-study.md`](unix-study.md). Branch `claude/elegant-rubin-k5w3qe`.

## Where it stands, 30 December 2026

| Step | | |
|---|---|---|
| 1 | A PDP-11 that passes a test | **Done.** Every instruction, by one general way |
| 2 | `#` | **Done.** MINI-UNIX comes up from the archive's own disk, and the session's screen is SIMH's, character for character |
| 3 | As fast as the study said | **Done, with 2,162 bytes left over.** An average instruction takes 68 steps, and 83 without `CLEARS`. It was 118 |
| 4 | The rest: the page, `docs/unix.md`, the other two disks | **Done** |

## Step 3: what each change brought

Every line passed 4 million random instructions and the whole session against the reference, with SIMH's screen. **Steps** is the average instruction
over the session (9.5 million); interrupts and the clock are in it, starting the disk and `WAIT` are not. The rest is seconds, all in.

| | Change | Bytes | Steps | `login:` | `ls` | `ls -l /bin` | `ed` | `cc` |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 0 | As it was after step 2 | 11,904 | 117.8 | 28.0 | 4.7 | 38.7 | 26.7 | 44.4 |
| 1 | **The general way:** a place only says which operation it is; `(SP)+`, `X(SP)` and `#n` have no look-up; less for `X(R)` and `a` | 10,964 | 111.5 | 26.8 | 4.5 | 37.1 | 25.7 | 43.3 |
| 2 | PS is read and written without the page of all devices | 11,106 | 106.2 | 26.4 | 4.4 | 35.1 | 24.4 | 41.9 |
| 3 | `JSR`, `RTS PC`, `JMP a` and jumps back go on to the next instruction by themselves | 11,274 | 103.4 | 26.1 | 4.3 | 34.1 | 23.8 | 40.0 |
| 4 | **Forms:** `CMP ADD SUB BIC BIT #n,R`, `CLRB (R)+` | 11,667 | 98.2 | 24.6 | 4.1 | 33.7 | 23.5 | 38.5 |
| 5 | The same, laid out better | 11,663 | 96.6 | 24.1 | 4.0 | 33.5 | 23.4 | 38.0 |
| 6 | `MOV` | 12,168 | 91.4 | 23.6 | 3.9 | 31.4 | 22.0 | 38.5 |
| 7 | `MOV` to memory | 12,493 | 90.3 | 23.4 | 3.9 | 31.3 | 22.1 | 36.4 |
| 8 | `JSR PC,a`; `TST CLR INC DEC R`; `TST (SP)+` | 12,759 | 89.1 | 23.3 | 3.9 | 30.9 | 21.8 | 36.0 |
| 9 | Two tables that find `#n,R` and `CLRB (R)+` with one look; `-(SP)` | 12,765 | 87.6 | 22.9 | 3.8 | 30.6 | 21.6 | 35.5 |
| 10 | Busy pieces in the page of what jumps to them | 12,728 | 85.4 | 22.4 | 3.8 | 30.0 | 21.1 | 34.9 |
| 11 | `MOV x,R` stores at once; `JSR PC,(R)`, `JSR R5,a`, `TST -(SP)`; `ASH`, `DIV` | 12,937 | 84.3 | 22.3 | 3.7 | 29.5 | 20.9 | 34.6 |
| 12 | `#n,a` and PS; `CMP R,R` and `R,#n`; `TST a`, `X(R)`; `MOVB`; `JMP (R)` | 13,416 | 83.4 | 22.1 | 3.7 | 28.4 | 20.8 | 34.4 |
| 13 | `#n,(SP)`, `CLR (R)+`, `ASL R`; the general way has a page to itself | 13,536 | 82.8 | 22.0 | 3.7 | 29.1 | 20.6 | 35.6 |
| 14 | The rest of three forms in their own page | 13,546 | 82.6 | 21.9 | 3.7 | 29.2 | 20.7 | 34.4 |
| 15 | `JSR` asks for the commonest first; `MOV R,X(R)`, `R,a`; `CMP x,R` and `x,#n` | 13,926 | 82.3 | 21.8 | 3.7 | 28.0 | 20.5 | 34.2 |
| 16 | **The clock is right now** (below), and so there are more ticks | 13,926 | 82.9 | 23.4 | 3.8 | 30.1 | 22.6 | 35.9 |
| 17 | `No disk` says what to fetch and where | 14,064 | **82.9** | **23.3** | **3.8** | **29.3** | **22.3** | **34.2** |
| | *The study said* | | *69* | *28* | *4.4* | *23* | *17* | *45* |

The seconds of one job go up and down by one or so with where the disk's and the clock's interrupts happen to fall.

**Why 83 and not the study's 69.** The study counted an instruction by itself. Not in it: that every address in the top 8K has to be told from
memory (4 steps for each operand in memory), that an odd address must trap (4 more), and the ticks and interrupts.

**Why it stopped at 2,320 bytes and not at 300.** Changes 12 to 15 brought 2 steps for 989 bytes. By now only 8.3% of all instructions go the
general way to its end (counted in the session), and they are some forty forms with none above 0.5%. A form's own code saves 12 to 15 steps. So all of them
together would bring **about 1.2 steps, 1.5%, for more bytes than there are.** The list by form: `python3 tools/test_pdp11.py speed` with `PDP11_PROFILE=FILE`.

### A loop done in one go: `CLEARS`

**A third of all instructions are one loop of Unix's.** When it starts a program it clears the memory for it, a byte at a time:
`CMP #n,R2`, `BLOS`, `CLRB (R2)+`, `BR`. That is about 180 steps a byte. The source has an option, `CLEARS`. **Robb had it turned on, 29 December 2026.** With it `CLRB (R)+` looks if
it stands in that loop. If so it clears up to `n`, or to the page's end, at 6 steps a byte, and the loop's own `BR` goes on from there.

| | Bytes | Steps an instruction | `login:` | `ls` | `ls -l /bin` | `ed` | `cc` |
|---|---:|---:|---:|---:|---:|---:|---:|
| Off | 14,064 | 82.9 | 23.3 | 3.8 | 29.3 | 22.3 | 34.2 |
| On | 14,222 | 67.8 | 17.7 | 3.0 | 28.4 | 19.1 | 30.5 |

(With it on, the loop's turns are still counted as the four instructions that they stand for.) **For it:** 158 bytes bring as much as changes 6 to 17 together.
**Against it:** it is no longer one instruction after another: the ROM knows a piece of Unix. What a program sees is the same, and `test_pdp11.py` holds
it to the reference as the rest is. `tools/build_roms.sh` turns it on, with `--set CLEARS`. The table of changes above and the sizes below are without it.

### The clock

The ROM has no clock to ask: it counts words of jumping back, calls, sectors and turns of `WAIT`. How long each is was reckoned before. Now it is measured,
by `python3 tools/test_pdp11.py clock`: `T_TICK` was 3700 and is 6950, `T_SECT` 180 and is 188, `T_WAIT` 32 and is 24. **So Unix's clock went at about half speed
while it worked.** Now, by Unix's own `date`: 66 seconds for 63 (`sleep 60`), 17 for 18 (`cat`), 61 for 67 (`ls -l`), 20 for 22 (`sum`), 15 for 14 (`sort`), and **93 for 126 (`od`):** a loop is
counted by its length and not by its steps, so a program whose loops are short and slow makes the clock lag.

### Tried and not kept

- `ADD #n,(SP)` with its own code: 130 steps, and the general way takes 126. And it made `ADD #n,(R)` 8 slower.
- `MOV (R)+,(R)+` in one piece, counted on paper: 7 steps of 156, for about 100 bytes.

### The size

| | Bytes |
|---|---:|
| The core: the general way, and the forms with their own code | 9,414 |
| `MUL DIV ASH ASHC` | 702 |
| Traps, and codes with no instruction | 389 |
| The top 8K: PS, the console, the clock | 756 |
| The disk, an RK11 | 998 |
| The card | 1,342 |
| The start, the tables and the texts | 463 |
| **Together** | **14,064** |

## What there is

| | |
|---|---|
| `banks/computers/pdp11/pdp11.asm` | The ROM. "THE LONG WAY" is the core; then the top 8K, time, the disk, the card |
| `tools/pdp11_ref.h` | A second PDP-11 in C. Its head lists what the handbook leaves open, and what was chosen |
| `tools/pdp11_bench.c` | Runs the ROM against it: `fuzz`, and `run` with a script of what is typed. `PDP11_PROFILE` counts forms |
| `tools/test_pdp11.py` | The tests. `speed` gives the jobs, `simh PROGRAM` makes SIMH's screen again |
| `tools/asm11.py`, `programs/` | A small PDP-11 assembler, and two programs of ours: `hello.s`, and `devices.s`, which tries every device |
| `tools/rk05.py`, `tools/card.py` | `RK0:` to `RK3:` on a card, and a check of a Unix disk, as `icheck` and `dcheck` do it |
| `tools/asm.py` | A macro may now hold labels, `PLACE` and `LOOSE`. Every other ROM comes out the same to the byte |

**The tests that want Unix** look for `tape1.bin` in `banks/computers/pdp11/ext/`, which git does not see, or in `$MINIUNIX`. Without it they say that
they were left out. The session's screen has Unix's source in it, so only its SHA-256 is in the test.

## What was found on the way

- `SHR` brings the carry in. The card's sector number was worked out with whatever carry there was, and was wrong now and then:
  Unix came up all the same, and `devices.s` showed it.
- With the card out for a minute Unix loses the programs it had put aside, and goes wild. Then a trap came with SP where there is no memory, and
  the ROM wrote over its own cells. Now it halts.
- MINI-UNIX says nothing when a disk is full or fails. SIMH's is as silent when the disk is full.

## Step 4: the page

- **Unix is not in it.** ROM bank 14 is there, and the menu has ten things to type at Unix's prompt, which are ours. `tools/build_simulator.py` has them: `UNIX`.
- **A disk in `VMH11-files/unix` goes on a drive by itself,** the first by name on drive 0. One that is picked for a drive is remembered. Only the sectors that
  Unix changed are kept in the browser, as for FLEX. A file that is opened by hand is kept whole, and that is 2.4 MB: a browser keeps some 7,500 sectors for a page, so
  one such disk fits. If it does not fit the page says so. Before, it said nothing, for the other drives too.
- **The page types only at a prompt** (`toUnix` in `template.html`), and half a second after it: what is typed as `login:` is being written, `login` throws away.
- `start.ps1` makes a folder that is missing each time it runs, and not only when `VMH11-files` is new: else `unix` would not be made for someone who has that folder.

## What was tested

Everything to its end, on 30 December 2026: `tools/test_pdp11.py` (all twelve: with `disks`, which has the two other disks, `mount`, `nroff`, and three programs with decimals),
`tools/test_asm.py`, `tools/test_card.py`, `tools/test_simulator.py`, `tools/test_page.js`. Each of the last two has a part for the PDP-11, which does its work with our own small disks
if Unix is not there. `flash.bin` differs from `main`'s in ROM bank 14 only.

**Not tested:** [the list in `docs/unix.md`](../docs/unix.md#what-was-not-tested). First of all: a real board, a real card, and `start.cmd` on Windows.
