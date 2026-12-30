# Handoff: the PDP-8 in ROM bank 13, for OS/8

The stage is stage-pdp8.md, the study [`pdp8-study.md`](pdp8-study.md). Branch `claude/admiring-euler-3bqz9p`.

## Where it stands, 30 December 2026

| Step | | |
|---|---|---|
| 1 | A PDP-8 that passes a test | **Done** |
| 2 | The dot | **Done.** The study's session, Adventure and all, gives the same screens on the ROM as on the second PDP-8 |
| 3 | As fast as the study said | **Done.** Every one of the study's eight jobs takes as long as it said, or less |
| 4 | The disk, the page, the words | **Done.** [`docs/pdp8.md`](../docs/pdp8.md) says how to use it, how it works, and what was not tested |

**The ROM is 7,486 bytes, and 8,898 are free.** What is left is for Robb: to play with it, and then a real board.

## How it is known to be right

```
SIMH's PDP-8   =   tools/pdp8_ref.h   =   the ROM
```

- **The second PDP-8 against SIMH's**, at every instruction: `python3 tools/test_pdp8.py simh FOLDER`. 86 million made-up instructions, and the session's 207 million.
- **The ROM against the second PDP-8**, at every instruction, registers, devices and stored words: `python3 tools/test_pdp8.py`, 40 seconds. A third of the made-up
  instructions run in field 7.

## Step 3: what each change brought

Every line passed the made-up instructions against the second PDP-8. **Steps** is the average instruction of the session without Adventure and the C compiler.

| | Change | Bytes | Steps | The whole session, seconds |
|---:|---|---:|---:|---:|
| 0 | As it was after step 2 | 7,438 | 40.9 | 1,759 |
| 1 | **With interrupts on, one jump in 32 asks the devices, and not each.** `ION` and `CIF` make the next jump such a one. Only for FORTRAN's programs, FOCAL and Adventure: 60 to 70 steps are 40 to 55 | 7,515 | 40.1 | 1,189 |
| 2 | Rare pieces stand in the page of what jumps to them, and busy ones are not cut in two | 7,414 | 39.2 | |
| 3 | A pointer is read without loading its address again; `JMS`, `AND` | 7,413 | 38.8 | |
| 4 | **A loop that only waits is done in one go** (below) | 7,472 | | 990 |

| Seconds | Study | Now |
|---|---:|---:|
| `DIR` of the whole system disk | 5 | 2.1 |
| FORTRAN IV: compile, link, run | 13 | 13.3 |
| BASIC | 13 | 12.3 |
| Wumpus, until it asks | 17 | 16.1 |
| The assembler, on 92 blocks | 39 | 39.2 |
| Chess, a move | 43 to 70 | 42 (and 107 for a longer one, of 19 million instructions) |
| The C compiler | 121 | 114.8 |
| Adventure's first start: it builds its files | (never played) | 562, which is 9 minutes. After that 28 for the start and six commands |

Why it stopped: change 3 brought 0.8%, and what is left to put right in the layout is 0.36 steps, 0.9%.

### The loop that only waits

`ISZ X`, `JMP .-1`: count to 4,096 and go on. That was **three quarters of the instructions of `HELP`, 43% of `DIR`'s**, and a fifth of Adventure's first start. It is not work, only a way to let time pass.
The ROM sees it where `ISZ`'s low byte runs over, once in 128 counts, so no other instruction pays for it, and makes X 0 at once.

| | |
|---|---|
| **For it** | 59 bytes. `HELP` takes 2.9 seconds and not 10.8, `DIR` 2.1 and not 4.7 |
| **Against it** | A program that measures time by such a loop has it pass at once. The PDP-8's own speed is not kept anyhow. What a program sees in memory and registers is the same |

To take it out: `ISZR` in place of `ISZL`, twice, and nothing else. The first try forgot that a `CIF` can wait, and that then the `JMP` goes to another field. The made-up programs found it.

## Step 4: what was chosen

| | |
|---|---|
| The drives' names for `tools/card.py` | `OS8-0:` and `OS8-1:`. Nobody mixes them up with the PDP-11's `RK0:`. OS/8 itself calls the halves of drive 0 `RKA0:` and `RKB0:` |
| The page | 2.25 MB before, 2.65 MB with OS/8. The PDP-11's drives and the PDP-8's are the same code: a drive is called `r0` to `r3`, or `e0` and `e1` |
| A `.RK05` that lies in no folder of `VMH11-files` | Is the PDP-11's, as before. In `os8` it is the PDP-8's |

`python3 tools/test_card.py pdp8`, `python3 tools/test_simulator.py pdp8` and `node tools/test_page.js --os8` are its tests.

## Found on the way

- **A key that nobody wanted stood in the way of Ctrl-C for ever**, and Ctrl-Q did not go on after Ctrl-S. On a PDP-8 a new key takes the place of the last one. The ROM kept the last one. No test had
  found it, for each types only when the program asks: it came out when the manual's words were tried. Now a key is safe until it was looked at 64 times, `KEYLKS`:

  | Looks | 40 lines pasted into BASIC, into the editor, 3 commands at the dot | Ctrl-C after a stray key, at the longest of four programs |
  |---:|---|---:|
  | 1, as a real PDP-8 | 40, **0, 0** | 0.25 s |
  | 8 | 40, 40, **2** | 0.25 s |
  | **64** | all | **0.3 s** |
  | 128 | all | 0.85 s |
  | 255 | all | 2.45 s |
  | never, as it was | all | **never** |

- **Backspace** did nothing, for OS/8 takes back a character by Delete. The ROM makes one the other.
- **OS/8's calendar ends with 1999.** `DATE 30-DEC-26` is a `BAD DATE`.
- **In the study Adventure never played.** Its typist took a loop for waiting, typed too early, and `^C` ended the program at its fourth question. The new typist
  (`tools/pdp8_type.h`) waits for the right moment. Adventure's first start, when it builds its files, is 138 million instructions and not 51.
- **`experiments/pdp8/pdp8.c` differed from SIMH's** in `NMI`, in the step counter after a shift and after a division that is too big, in `SPI`, and in `DCLR` for a drive that is not
  there. It is put right. Its screen is still the same as the ROM's, but for Adventure and Wumpus's cave (which comes from how long it waited).
- **Not all of `ock-dist.rk05` is DEC's.** `OCOMP` is by D. McGhie and J. Crapuchettes, and `LCSYS UCSYS LCBAS UCBAS.BI` and the greeting are the PiDP-8/I project's. `tools/os8.py make` takes them off,
  and wipes the free blocks, where deleted files still were.
- **FORTRAN asks for the PDP-8/E's arithmetic** (`SWAB`), sees that it is not there, and does without.
