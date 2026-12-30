# Could it run Unix? The study

For the stage stage-unix-study.md, 29 December 2026. Nothing was built for the machine: one trial was assembled and run, and MINI-UNIX was run on a PC. The trials are in [`experiments/unix/`](../experiments/unix/README.md).

## The answer

**Yes.** MINI-UNIX, the disk that Bell Labs sent out in 1976, can run on the 11 chips as they are, with the SD card as its disk. Nothing is added to the machine.

- **It fits.** It wants the memory from 0 to `$DFFF`, and its devices in the last 256 bytes. This machine has exactly that free. The ROM is counted at about 11K of the 16K.
- **It would be about as fast as the PDP-11/10 it was written for.** `ls` in 4 seconds, `cc` of a program that says hello in 45, `login:` 30 seconds after the system's name is typed.
- **Why it is not slower.** This machine would do 98,000 PDP-11 instructions in a second, about half of a real one. But a real PDP-11/10 could not multiply, divide or shift by several places, and MINI-UNIX did those for it, some 120 instructions each time. The ROM would do them itself. So the same job is 1.5 to 4.9 times fewer instructions here (measured).
- **Half of the time is the card.** Every command is four swaps of the shell, about 70 sectors.
- **The clock: count, do not build.** Counting at jumps backwards and at calls costs 1.5% of the speed and is right to about a tenth while a program runs. At the prompt it is exact. A card can come later, for 30 bytes of ROM.
- **May it be passed on?** The archive that keeps it says yes. Caldera's letter does not name it. And Unix need not be in the repository at all: the ROM starts the disk as it is.
- **Would I want to use it?** For what it is, yes: a real Unix of 1976, with `ed`, `cc` and a dozen languages, at the speed of 1976, on a machine one person can understand. For work, no: CP/M on this same machine answers at once.

## How sure each number is

| Word | Means |
|---|---|
| **measured** | Run and counted: MINI-UNIX in SIMH with counters put in, or the trial ROM in `tools/model.c` |
| **counted** | Worked out on paper from measured pieces |
| **remembered** | From DEC's handbooks as I know them, and not checked here: `bitsavers.org`, which has the handbooks, turned the request away |
| **guessed** | A judgment |

## What was run

1. **MINI-UNIX itself,** from the Unix Heritage Society's `tape1.bin`, in SIMH. Counters were put into SIMH's PDP-11 ([`simh-counters.py`](../experiments/unix/simh-counters.py)): every instruction word, every disk transfer, every touch of a device register. One session ran twice, once on a PDP-11/05 and once on a PDP-11 that can multiply: boot, log in, `ls`, `ls -l /bin`, `ed` on a file of 100 lines, `cc hello.c`, `a.out`, `date`, `cat`, `sleep 10`.
2. **A trial ROM,** [`pdp11-trial.asm`](../experiments/unix/pdp11-trial.asm): 16 PDP-11 instructions in this machine's own code, 864 bytes. It ran a PDP-11 program of 95 instructions in `tools/model.c`, and every register came out as a PDP-11 written in Python has it. Its steps are the measured ones below.

---

## 1. May it be passed on?

**For:**

- The archive's own notice, [`www.tuhs.org/Archive/COPYRIGHTS`](https://www.tuhs.org/Archive/COPYRIGHTS), by Warren Toomey, names it: "Novell owns the copyright on these versions of UNIX (as well as others): 1st, 2nd, 3rd, 4th, 5th, 6th & 7th Editions, PWB/UNIX, Mini UNIX, and 32V. In 2002, Caldera provided a BSD-style source license for these systems."
- MINI-UNIX is Version 6's own source, cut down by the same owner. Of 17 of the system's files, 13 keep more than half of Version 6's lines as they are, and 7 keep more than four in five (measured with `diff`).
- The archive has had it in the open for more than twenty years: its files there are dated 1996 and 2001. A port of LSX is on GitHub (`sergev/bkunix`) under the same reading: "The source files of the V6 Unix operating system have been released under the BSD license by Caldera International, Inc."
- For LSX there is one thing more. The man who found its disks wrote: "I wrote an e-mail to Dr. Heinz Lycklama, and he has responded with his permission to release the LSX images to include them in the PUPS archives."

**Against:**

- The letter of 23 January 2002 names what it covers, and stops there: "The source code for which Caldera International, Inc. grants rights are limited to the following UNIX Operating Systems that operate on the 16-Bit PDP-11 CPU and early versions of the 32-Bit UNIX Operating System, with specific exclusion of UNIX System III and UNIX System V and successor operating systems: 32-bit 32V UNIX, 16 bit UNIX Versions 1, 2, 3, 4, 5, 6, 7". MINI-UNIX and LSX are not in the list.
- MINI-UNIX's own words say the opposite, as all Unix of 1976 did. Its documents: "supplied in accordance with the Software Agreement you have with the Western Electric Company". The system, each time it starts: "RESTRICTED RIGHTS / USE, DUPLICATION OR DISCLOSURE IS SUBJECT TO RESTRICTIONS STATED IN YOUR CONTRACT WITH WESTERN ELECTRIC COMPANY, INC."
- Lycklama wrote LSX and did not own it. His yes is an author's blessing, not a licence.

**The doubt about Caldera.** Caldera bought the Unix business that Novell had sold to the Santa Cruz Operation in 1995. When Caldera's successor, the SCO Group, went to court, a judge in 2007 and a jury in 2010 found that the copyrights had stayed with Novell (remembered). The archive's notice says "Novell owns" now, and an older copy of it, in `dspinellis/unix-history-repo`, says "Caldera owns". So the letter was written by a company that may not have owned what it gave. Nobody has tested that. Novell and its heirs have not objected in 24 years, and everything built on the old Unix sources rests on the same letter.

**Where that leaves us:**

| Choice | Risk | Gain |
|---|---|---|
| **A. Keep Unix out of the repository.** The ROM is ours. The user fetches `tape1.bin` from the archive and puts it on a card with `tools/card.py` | None. Nothing of Unix is passed on by us | The simulator page cannot have Unix in it |
| B. Put the three disks in the repository and on the page, with Caldera's letter beside them | The same as the archive's and as `bkunix`'s | It runs on the page with one click |

`CLAUDE.md` asks for the author's own words that let a program be passed on. For MINI-UNIX there are none that name it. **I recommend A.** (Robb took it, 29 December 2026.) It costs the page, and nothing else.

## 2. What does it need from the machine?

### Memory

**It is really 56K, at 0.** From its own `param.h` (measured: read from the disk):

```
#define TOPSYS  12*2048        the system: 0 to 057777, 24K
#define TOPUSR  28*2048        a program: 060000 to 157777, 32K
```

| PDP-11 address | VMH11 | What |
|---|---|---|
| 000000-054765 | `$0000`-`$59F5` | The system: 15,768 bytes of code, 682 of data, 6,580 cleared. 23,030 in all, and 522 are left below the next row |
| 056000-057777 | `$5C00`-`$5FFF` | What the system knows of the program that is in memory. It is swapped with it |
| 060000-157777 | `$6000`-`$DFFF` | One program, always here. Its stack comes down from the top |
| 160000-176777 | `$E000`-`$FDFF` | On a PDP-11, devices that this one does not have. **7.5K for the ROM's own tables** |
| 177000-177377 | `$FE00`-`$FEFF` | The machine's cells and the UART |
| 177400-177777 | `$FF00`-`$FFFF` | **The PDP-11's disk, console, clock and PS: plain RAM on VMH11** |

Every device register that MINI-UNIX touched in the session is in the last 256 bytes (measured): the disk at 177400, the clock at 177546, the console at 177560, the switches at 177570, PS at 177776. That page is ordinary RAM here. So the top 8K falls out as if it had been planned.

The ROM needs of its 7.5K: three tables of 256 bytes, a page that stores go round by, and nothing for a sector, which goes straight into the PDP-11's memory. About 1K.

### Instructions

**Half of all instructions are MOV, CMP and their like with two operands. A quarter are branches** (measured, over `ls`, `ls -l`, `ed` and `cc`: 5.18 million instructions).

| | % |
|---|---|
| Two operands (MOV 30.7, CMP 9.8, ADD, BIC, BIS, BIT, SUB, and on bytes) | 49.9 |
| Branches | 24.2 |
| One operand (CLR, TST, DEC, INC, shifts, JMP) | 16.0 |
| JSR and RTS | 7.7 |
| SOB, multiply, divide, shifts by a count | 1.9 |
| The rest: RTI, WAIT, traps | 0.3 |

- **An instruction is 1.38 words long** on average: 66% have one word, 30% two, 4% three.
- **0.56 operands are in memory** for each instruction. The others are registers or a number in the instruction.
- **82% of the instructions are in the system,** not in the program. One loop takes much of that: see "What takes the time" below.
- **It does need multiply and divide.** The C compiler writes `mul`, `div`, `ash`, `ashc` and `sob`. A PDP-11/05 has none of them, and MINI-UNIX brings its own way: the instruction traps, and `emul.s` in the system does its work, in some 120 instructions. In `ls -l` that happened 55,748 times (measured). **The ROM should do them itself.** Then the trap never comes, and the system's own code for it is never used.
- **Floating point: 19 instructions in the whole session,** all trapped as on a PDP-11 without that option. Programs with decimals bring a library that does them after the trap. Not tried.

### Devices

| Device | What MINI-UNIX does with it | Touched (measured: the whole session, 9.64 million instructions) |
|---|---|---|
| Console, KL11 | One interrupt for each character out, one for each key | 7,306 sent, 223 keys |
| Disk, RK11 | Writes the address, the count and the command. The disk answers with an interrupt | 1,010 transfers |
| Clock, KW11-L | An interrupt 60 times a second | 2,401 |
| PS, at 177776 | Read and written like memory, to hold interrupts off | **331,467: one instruction in 30** |

**Play the real one, or change the driver?**

| | Play the real devices | Change the drivers to call the ROM |
|---|---|---|
| The disk from the archive | Starts as it is | Needs a new system, compiled |
| Speed | 2% slower: an address has to be looked at (question 3) | No look at all |
| ROM (guessed) | About 700 bytes: the console, the disk with its multiply by 12 for cylinders and sectors, the clock | About 300 |
| Whose Unix | Bell Labs' own, to the byte | Ours |
| Other PDP-11 software | Runs, if it wants a console and an RK05 | Does not |
| A character to the terminal | 260 instructions (measured) | Perhaps 80 (guessed) |

**I recommend the real devices first.** The first `#` then comes from the archive's own disk, with no compiler in between. Changing the drivers is a later step, if the speed is wanted: MINI-UNIX compiles itself, and SIMH can do that on a PC in a minute.

### Swapping

**Every command is two swaps out and two in** (read in the system's `slp.c`, and the blocks counted agree). One program is in memory. The shell forks: the child is written to the disk. The shell waits: it is written out, and the child read in. The command ends: the shell is read in again.

| Job | Blocks read | Blocks written | On the card, at 30 ms each |
|---|---|---|---|
| `ls` | 52 | 35 | 2.6 s |
| `date` | 42 | 35 | 2.3 s |
| `cc hello.c` (six programs, one after another) | 570 | 305 | 26 s |
| From the system's name to `login:` | 293 | 160 | 13.6 s |

Only what a program uses is swapped, not its whole 32K: the shell is 17 blocks. Each swap is one transfer to the disk, so a real RK05 does it in about a tenth of a second, and the card in half a second.

### What takes the time (measured, by the system's own routines)

| | Instructions | |
|---|---|---|
| **`exec` clears all 32K of the program's memory, a byte at a time** | 131,600 each time | 60% of `ls`, 40% of `cc` |
| A character to the terminal | 260 | `ls -l /bin` sends 4,000 |
| A tick of the clock | About 60 while a program runs (counted from the profile), 135 while the system waits (measured) | 4% of the speed at 60 a second |

The clearing loop is four instructions, 32,768 times: 0.8 seconds here. A system of our own would clear with one call to the ROM, or clear only what the program needs. That is for the day the drivers are changed.

### LSX

**Not needed: MINI-UNIX fits.** LSX is the smaller one, for an LSI-11 with floppy disks: the system in 16K, 40K in all, one user, three processes (Lycklama, "UNIX on a Microprocessor"). MINI-UNIX is the later and fuller one. LSX was not run here.

## 3. How the PDP-11 would be made

The trial has all of this in code that runs: [`pdp11-trial.asm`](../experiments/unix/pdp11-trial.asm).

### From the fetch to the work

An instruction is two bytes, low byte first. **The high byte goes to `DISP`.**

| Instruction | Its high byte holds | So its place knows |
|---|---|---|
| A branch | All of the operation. The low byte is the offset | Everything. One `DISP` and it is at work |
| MOV, CMP, ADD and the rest with two operands | The operation, how the source is addressed, and the top bit of the source's register | All but the two registers and the destination |
| CLR, DEC, TST and the rest with one | Which four of them | The low byte says which one, and the operand |

The next instruction, 13 steps:

```
        LDA #2          ; 2
        ADDS PCL        ; 3   PC + 2. MAR is on PCH
        LMP             ; 3   MAR at the instruction
        LDA M+          ; 2   its low byte, into A
        DISP JNC        ; 3   and its high byte is the place. (If PC's low byte came round, go on below)
```

Then, for an instruction with two operands:

1. **Which register?** Two or three bits of the low byte. A table of 256 bytes in RAM gives the cell that the register is in: `LML A,#>TSRC0`, `LDA M+`, `STA SRP`, 7 steps. Three tables, one for each place a register's number can stand.
2. **Which form?** The place compares the low byte with the forms it has code for: `AND #$38`, `JZ`, 4 steps for the first, 4 for each more. What it does not know goes to general code.
3. **The work,** through the pointers `SRP` and `DRP`.

**All 256 of `DISP`'s places go to the high byte.** A second `DISP` for the low byte would be 6 steps and save much. There is no place left for it. That is the tightest thing in the design.

### Where the registers are

| | |
|---|---|
| PC and SP | Four of the machine's 16 registers. PC is used by every instruction, and SP by one in seven |
| R0 to R5 | Twelve cells. They are reached through a pointer, so a register of the machine would gain them nothing |
| The other 12 registers | The instruction's low byte, the two pointers, a word on its way, the last answer, C and V |

**PC stays on the word last taken:** the instruction, or a number after it. So the next instruction is always "add 2", and a number after the instruction is reached the same way, in 10 steps.

### The condition codes

| Flag | How |
|---|---|
| N and Z | **Not worked out.** The answer's two bytes are kept, `RESL` and `RESH`: 2 stores. A branch looks there |
| C | A cell, 0 or `$FF`, made at once: `SBB A`, `STA CF`, 4 steps |
| V | A note of the numbers, worked out when a branch asks. That is the 6809's way. 1.4% of instructions ask (measured) |
| PS as a whole | Made of these when an instruction reads 177776, and taken apart when one writes it: about 30 steps (counted), on one instruction in 30 |

65% of instructions set N and Z, and 16% read them (measured). So keeping the answer costs a branch 2 steps and saves the others 3.

### An address in the top 8K

**It is asked, but only where a general register points.** Three things make that cheap:

1. **`JN` is the question.** An address below `$8000` has bit 7 of its high byte off: 2 steps, and A is not changed. The system and its data are all below `$6000`. Only an address above `$8000` is looked at again: `ADD #$20`, `JC`, and `SUB #$20` to have the byte back, which is 6 steps more.
2. **SP and PC are never asked.** A stack in the top 8K is a broken program.
3. **A number in the instruction is asked for nothing:** `@#177776` is known when it is fetched.

One of R0 to R5 points 29 times in 100 instructions (measured). At 2 to 4 steps for a low address and 6 more for a high one, that is **about 2% of all steps** (counted). An address from `$E000` to `$FEFF` then traps as it would on a PDP-11 with nothing there. One from `$FF00` up goes to the device's code.

With drivers of our own there is nothing to ask, and a stray store there is not caught. On MINI-UNIX no store is caught anyway: a program can write into the system.

### The ten commonest instructions

Measured in `tools/model.c`, with the 3 steps of the `DISP` that brings each one in counted with the one before. The shares are of the 5.18 million.

| Instruction | Of all | Steps | Millionths of a second |
|---|---|---|---|
| `CMP #n,R` | 7.1% | 68 | 9.2 |
| `BR` | 7.1% | 23 | 3.1 |
| `BNE` | 5.9% | 32 taken, 25 not | 4.3, 3.4 |
| `BLOS` | 5.8% | 32 taken, 24 not | 4.3, 3.3 |
| `CLRB (R)+` | 5.8% | 52 | 7.1 |
| `MOV R,-(SP)` | 4.9% | 86 | 11.7 |
| `MOV R,R` | 3.8% | 63 | 8.5 |
| `MOV -(R),R` | 3.7% | 90 | 12.2 |
| `RTS PC` | 2.7% | 52 | 7.1 |
| `MOV (R)+,(R)+` | 2.4% | 128 | 17.4 |

And five more that the trial has: `JSR PC,a` 101, `MOV (SP)+,R` 83, `MOV X(R),R` 124, `DEC R` 49, `BEQ` 32 or 19.

An LSI-11 does `MOV R,R` in 3.5 millionths (remembered). So on registers this is at 0.4 of one. A branch is as fast here as there.

**`MOV R,R`, line by line:**

```
        PLACE $10               ; MOV, the source is one of R0 to R3
        STA IRL                 ; 2   the low byte, for the destination
        LML A,#>TSRC0           ; 3   the table: which cell is the source's register in?
        LDA M+                  ; 2
        STA SRP                 ; 2
        JMP MOVR                ; 3
MOVR:   LDA IRL                 ; 2
        AND #$38                ; 2   how is the destination addressed?
        JZ  MOVRR               ; 2   0: it is a register
MOVRR:  LML IRL,#>TDST          ; 3   which cell is it in?
        LDA M+                  ; 2
        STA DRP                 ; 2
        LML SRP                 ; 2
        LDA M+                  ; 2   the low byte,
        STA (DRP)               ; 3     stored,
        STA RESL                ; 2     and kept for N and Z
        LML SRP                 ; 2
        INM                     ; 2
        LDA M+                  ; 2   the high byte
        STA RESH                ; 2
        LML DRP                 ; 2
        INM                     ; 2
        STA M+                  ; 2
        STC VF,#0               ; 2   V off
        NEXT                    ; 13
```

63 steps. Of those 13 go to the next instruction, 14 find the two registers, 6 find the form, 23 move two bytes, and 6 are flags.

### Over the real mixture

**75 steps for an average instruction: 98,000 instructions in a second** (counted, [`cost.py`](../experiments/unix/cost.py)).

| | Of the instructions | Steps each |
|---|---|---|
| Forms that the trial has | 61.6% | 59.5, measured |
| Every other form | 38.4% | 96.7, counted from the trial's pieces |
| PS read or written, and interrupts taken | | + 1.5 |

By job it is 54 to 84: `ls` is cheap instructions in a loop, and `ls -l` is the C library's.

**This is a first layout, not a tuned one.** The 6809's ROM was a quarter to a third faster after its core was laid out anew. I would guess 10 to 15% here, from more forms with code of their own, and not promise it.

### Bytes

About **10,700 of 16,384** (counted on paper, from the trial's 864 bytes for 16 forms):

| Bytes | |
|---|---|
| 2,000 | The 256 places: each keeps the low byte, looks the register up, and goes on |
| 1,100 | The source: eight ways of addressing, for a word and for a byte, and SP's and PC's own |
| 1,500 | The destination: to store, and to read, change and store |
| 2,200 | The operations: 12 with two operands, 26 with one, 15 branches, JSR, RTS, JMP, SOB, RTI, the traps |
| 1,250 | The 25 commonest forms, with code of their own |
| 450 | Multiply, divide, the two shifts by a count, XOR, SXT, SWAB |
| 450 | PS made and taken apart, V worked out, an interrupt taken |
| 700 | The console, the disk, the clock, and the look at the top 8K |
| 300 | Reset: the three tables, the boot block read, a message |
| 627 | The card, as in the 6809's ROM |
| 150 | The clock's count, and WAIT |

| ROM | Bytes |
|---|---|
| The p-machine | 15,691 |
| Zork | 15,518 |
| 6809 | 13,887 |
| Z80 | 11,821 |
| **PDP-11, counted** | **10,700** |
| 65C02 | 7,343 |
| 8080 | 4,906 |

A PDP-11 has few operations and eight ways of addressing that all work alike. A 6809 has 268 codes and 220 postbytes. So it comes out smaller.

## 4. The clock

### What a tick costs, whoever makes it

**About 60 instructions of the system for each tick, while a program runs** (counted from the profile of `sleep 10`). At 60 ticks a second that is 4% of the speed. It is the same on a real PDP-11, where it is under 2%.

### A. The ROM counts

Measured over the 14 jobs of the session: how even is each count, as a measure of time?

| Count | Steps for one count, lowest to highest job | Spread | Costs |
|---|---|---|---|
| Every instruction | 54 to 84 | 1.6 times | 5 steps on every instruction: **7% slower** |
| Every instruction, each with its own length added | exact to 3% (guessed) | | 7 steps: **9% slower** |
| Jumps backwards | 206 to 709 | 3.4 times | 5 steps on 15 in 100: 1% |
| PC over a page | 9,070 to 60,043 | 6.6 times | Nothing: the ROM stops there already |
| **Jumps backwards, and 3.5 for each JSR and RTS** | **153 to 188** | **1.23 times** | 5 steps on 23 in 100: **1.5%** |

- **PC over a page is no clock.** The loop that clears memory goes round 32,768 times inside one page: 1.3 seconds in which no time would pass.
- **Jumps backwards alone are too uneven:** a tight loop makes time run three times too fast.
- **Jumps backwards together with calls** is the find. A program that does not loop calls. The weight 3.5 was fitted to these 14 jobs, so another program may be further out than they are.

### B. A counter on a card

**Costs nothing while nobody asks, and is exact.** The ROM's `DISP JNC` is one of those that look at `/IRQ`, and the code after it is the code for "PC's low byte came round": one more jump there says which of the two it was.

It has a second way, with today's fuses: **the ROM reads the card's flag where it would have counted.** That is the same 1.5%, and exact too.

### Compared

| | A. Count: jumps back and calls | B. Card, read at the same places | B. Card, with the new step |
|---|---|---|---|
| Speed | 1.5% slower | 1.5% slower | Nothing |
| ROM (guessed) | 60 bytes | 70 bytes | 90 bytes |
| Cells (guessed) | 3 | 2 | 2 |
| Right while a program runs | To about a tenth | Exact | Exact |
| During a sector | The ROM adds what a sector takes: it is its own loop, 1.8 ticks | The same: the card has one flip-flop, and a swap is 2 seconds | The same |
| At the prompt | **Exact:** the ROM waits in a loop whose steps it knows | Exact | Exact |
| `date` after an hour at the terminal | Under a minute out, if a tenth of the hour was work (guessed) | Right | Right |
| The same run twice | **The same to the step** | Not the same | Not the same |
| Parts | None | A card of two chips | The card, and SEQ and CTL burned again |

**What else needs the clock, and does it mind an uneven one?**

| | Minds? |
|---|---|
| `date`, and the times on files | Yes: this is the only one |
| `sleep`, `alarm` | No. A second too long or short |
| Taking turns: every 2 seconds, when more than one program wants to run | No |
| Delays for a slow terminal | No. None is set unless `stty` asks |

**Waiting.** A PDP-11 stops in `WAIT` until an interrupt comes. The ROM would loop there: look for a key, count its own steps, and give the tick when 122,880 have gone. So at the prompt time is exact in every column, and that is where the machine is nearly all the time that a person types.

**Nothing keeps time when the power is off.** `date` has to be typed at every start, as FLEX asks for it. A clock that is a minute out after an hour is in keeping with that.

### Which

**A, counted at jumps backwards and at calls.** It needs nothing built, it is good enough for everything but `date`, and a test that runs twice gives the same answer twice, which is how every ROM here is tested.

**And the ROM can use a card when it finds one.** Write the count as one routine, `TICK`. With a card it reads the card's flag there instead: about 30 bytes more, and a look at reset to see if a card answers. Nothing else changes. So the card can wait, and is worth building only together with its other uses in [`interrupts.md`](interrupts.md).

### The other interrupts

They come out of the ROM, in both ways, and **cost no step on an ordinary instruction.**

| | How |
|---|---|
| The disk | The store that writes "go" into the disk's command is caught (question 3). The ROM moves the sectors there and then, sets "done", and asks for the disk's interrupt |
| A character out | The store into the console's register sends it. The UART has room for 16, and Unix sends one in 20,000 steps. Then the ROM asks for the console's interrupt |
| A key | Looked for at each tick, and in WAIT. The UART holds 16, and stops the terminal by itself when it is full |
| When it is taken | **An interrupt can only become due at two moments:** when a device asks, and when PS is written with a lower priority. Both are in the ROM's own code already. So nothing is asked at the end of each instruction |
| Taking one | PS and PC pushed, two words fetched: about 160 steps (counted) |

## 5. How fast is it?

**VMH11:** instructions by their steps, and blocks at 30 thousandths of a second (counted from measured counts, [`times.py`](../experiments/unix/times.py)).

| Job | Instructions | Blocks | Processor | Card | **In all** |
|---|---|---|---|---|---|
| From the system's name to `login:` | 1,889,000 | 453 | 14.4 s | 13.6 s | **28 s** |
| Logging in | 391,000 | 42 | 3.1 s | 1.3 s | **4.3 s** |
| `ls` | 221,000 | 87 | 1.8 s | 2.6 s | **4.4 s** |
| `ls -l /bin`, 71 files | 1,763,000 | 111 | 20.0 s | 3.3 s | **23 s** |
| `ed`: 100 lines read, printed, changed, searched, written | 1,193,000 | 132 | 12.6 s | 4.0 s | **17 s** |
| `cc hello.c` | 2,001,000 | 875 | 18.4 s | 26.2 s | **45 s** |
| `a.out` | 169,000 | 74 | 1.2 s | 2.2 s | **3.4 s** |
| A character to the terminal | 260 | | 2.7 ms | | **360 in a second** |

From RESET the boot block's `@` comes at once. Then it is the time to type `rkmx`, and the first row.

**A PDP-11/10 with an RK05,** which is what MINI-UNIX was made for. Its instructions were counted in the same session (measured). The time is guessed: 5 millionths of a second for an average instruction, 45 thousandths for a disk transfer and 3.3 for each block (remembered: the handbook's times for the processor and the drive).

| Job | Instructions there | Times as many as here | There, guessed | Here |
|---|---|---|---|---|
| To `login:` | 2,867,000 | 1.5 | 24 s | 28 s |
| `ls` | 401,000 | 1.8 | 3.3 s | 4.4 s |
| `ls -l /bin` | 8,624,000 | 4.9 | 46 s | 23 s |
| `ed`, the same work | 2,683,000 | 2.2 | 17 s | 17 s |
| `cc hello.c` | 5,618,000 | 2.8 | 50 s | 45 s |

**An LSI-11 with LSX and floppy disks** was not run. Lycklama's own word for it: "The response to most programs is only a factor of four or so slower than on the conventional mini-computers. This is due mainly to the slow secondary storage devices". His floppies moved 6,656 to 49,152 bytes in a second at best. The card moves 17,000.

### Would you want to use it?

**Yes, as what it is. No, as a tool.**

- It is the real thing: the shell, `ed`, the C compiler that compiles itself, the assembler, `bas`, Fortran, `yacc`, SNOBOL, `nroff`, `chess`, and the manual, all on the disk.
- You wait as people waited in 1976. Four seconds for `ls`. A full screen of text takes five seconds to print. Most of an edit is typing, and `ed` should answer a short command in under a second (guessed).
- On this same machine CP/M lists a disk at once and Turbo Pascal compiles in seconds. Nobody would choose Unix here to get something done.

**Three things would make it faster,** each counted and none tried:

| | Gain |
|---|---|
| `exec` clears with one call to the ROM | 0.8 s off every command: `ls` 1.8 s of processor becomes 1.0, and `cc` 18 becomes 14 |
| The card's bit loop written out eight times: 21 steps a bit for 36 | A sector in perhaps 20 ms: `cc` 26 s of card becomes 17 |
| The console's driver calls the ROM | A screen in under two seconds |

The first and third need a system of our own. The second is the ROM's alone.

## 6. What else would the PDP-11 bring?

From memory, and not searched. **With MINI-UNIX come a dozen languages** that this machine has no other way to: C, the assembler, Fortran, `bas`, SNOBOL, `yacc`, `m6`, TMG, `bc` and `dc`, Ratfor, all on its three disks and all under the same terms as the system. **LSX** would run on the same ROM. **The first edition of Unix,** of 1971, is named in Caldera's letter and was put together again from a printed listing in 2008; it wants a PDP-11/20's fixed disk and its arithmetic box, whose registers would lie in this machine's page of cells. **fig-FORTH for the PDP-11** was given to the public by its authors. **DEC's own systems,** RT-11 above all, run on just this kind of machine with an RK05, but their licence is for hobby use on an emulator and does not let them be passed on. Version 7 and the Berkeley systems need memory management, and so a PDP-11 that this is not.

---

## What the 6809's core taught, and what helped here

| From the 6809 | Here |
|---|---|
| PC stays put until the instruction is done | PC stays on the word last taken: a number after the instruction is then one add away, and the end is always "add 2" |
| An address is handed over, low byte in a register and high byte in A | The same, and for a pointer in two cells `LDA low+`, `LMP` is the whole of it |
| A store goes round by a page of RAM, because A has the byte | The same page |
| V is a note | And N and Z are too: the answer is kept, and nothing is worked out |
| The busy pieces are not cut, and a jump inside a page is a step shorter | To do, when there is a ROM |
| **The wall: MAR is the only way into RAM, and A the only way to move a byte** | **Twice as high here.** A word is two bytes, and A holds one. So MAR is pointed at every word in memory twice: 9 to 12 steps more, on 0.56 operands an instruction |

**What a new step or instruction would bring** (counted in the trial's run of 6,401 steps, not built):

| | Gain | Wants |
|---|---|---|
| Add 2 to a register in one instruction of 3 steps, where `LDA #2`, `ADDS` are 5 | 4.5% | A new instruction. The 6809's study counted the same idea at 2% |
| `LMP` that runs on into the next instruction | 2.9% | Fuses only: it is waiting for a board |
| The step that looks at `/IRQ` | The clock's 1.5%, and an exact clock | Fuses, and the card |
| A second `DISP` table, for the low byte | 10 steps or so on half of all instructions (guessed) | 256 more places: not in this machine |
| A second register beside A | The wall above | A chip. No |

## What was not done

- **No PDP-11 was written.** The trial has 16 forms of the hundreds. Its steps are measured. The 75 is counted, and 38% of it rests on forms that never ran.
- **The times of a real PDP-11/10 and LSI-11 are remembered,** not read from the handbooks.
- **LSX was not run.** Its disks are in the archive, with a page that says how.
- **The card's 30 ms is the stage's number.** The faster bit loop is on paper.
- **Programs with decimal numbers, a second disk, `mount`, several users:** not tried.
- **Nothing on a board,** as with everything else here.

## If it is built

The prompt is stage-pdp11.md, in four steps. The first ends with a PDP-11 that passes a test, and the second with `#`.
