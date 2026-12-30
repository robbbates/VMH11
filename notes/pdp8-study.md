# Could it be a PDP-8? The study

29 December 2026. The trials are in [`experiments/pdp8`](../experiments/pdp8/README.md), and can all be run again.

## The answer

**Yes, and it fits as if the two had been made for each other.**

| | |
|---|---|
| **Speed** | About 180,000 instructions a second: half of a real PDP-8/I. The PDP-11 of ROM bank 14 does a fifth of what its original did |
| **ROM** | 16K is plenty. The trial's memory instructions take 735 bytes |
| **Memory** | 32K words of 12 bits, all that a PDP-8 can have. The last 4K are packed |
| **System** | OS/8, from a disk on the card, as it is |
| **May it be passed on?** | **OS/8, yes,** if it is not commercial. So it can be in this repository, unlike Unix and RT-11 |
| **Chips** | None. No card, and no clock |

## Why it fits: a word shifted up by one

A PDP-8's word has 12 bits, and takes two bytes. So four bits are free, and it matters where they are. Put the word one bit up:

| High byte | Low byte |
|---|---|
| `0 0 0 w11 w10 w9 w8 w7` | `w6 w5 w4 w3 w2 w1 w0 0` |

| The word as | What this gives |
|---|---|
| **An instruction** | Its high byte is the operation (3 bits), "indirect", and "this page or page 0". `DISP` jumps by five bits. **So one `DISP` finds the operation and the way of addressing** |
| **An address in the page** | A PDP-8's page is 128 words: 256 bytes, one page of the RAM. The low byte is the operand's address in it, as it stands |
| **A pointer** | The high byte is the page, and the low byte the place in it. Field f begins at page `$20` x f, so the pointer needs one sum |
| **A number** | It adds as two bytes do. What falls out of its top is bit 5 of the high byte. L is kept there, above AC, and `TAD`'s carry turns it over by itself, as DEC wanted it |

Field 7, the last of the eight, is the exception: [below](#memory). The words are shifted when a sector is read, and shifted back when it is written. A disk image stays as everybody else has it.

## The steps, run and not reckoned

| | To address the operand | Steps | A PDP-8/I, in steps of ours |
|---|---|---:|---:|
| `TAD`, add | directly | 35 | 22 |
| | by a pointer in this page | 58 | 33 |
| | by one that counts by itself | 83 | 33 |
| `DCA`, store and clear | directly | 55 | 22 |
| | by a pointer in this page | 81 | 33 |
| `ISZ`, count and skip | directly | 26 | 22 |
| `JMP` | directly | 17 | 11 |
| | by a pointer | 42 | 22 |
| `JMS`, call | directly | 59 | 22 |
| | by a pointer | 86 | 33 |
| `CLA CLL` | | 22 | 11 |
| `SZA`, skip if AC is 0 | | 25 | 11 |

13 of the steps are always the way to the next instruction. The trial's program does 132 instructions, and at the end AC, L, PC and the data field are right, and so was the way through it. DEC's machine takes 1.5 microseconds for each time it goes to memory: that is the last column.

**A store costs most.** To store, A has to hold the byte, and MAR gets its address through A. So the page is written down in a spare page first, and picked up from there. It is what the 6809 and the PDP-11 do too.

## What OS/8 asks for

A PDP-8 in C ran a session: 15 jobs, 124 million instructions, each counted. **40.4 steps an instruction on the average,** 5.5 microseconds. A PDP-8/I would take 2.7 for the same mixture.

| Job | Instructions | On VMH11, seconds |
|---|---:|---:|
| Start, until the dot | 0.1 million | 1.5 |
| `DIR` of the whole system disk | 1.3 | 5 |
| FORTRAN IV: compile, link and run a small program | 1.6 | 13 |
| BASIC: a loop of 1,000, with a square root and a sine | 2.1 | 13 |
| Wumpus, until it asks for the first number | 2.7 | 17 |
| The assembler, on 92 blocks of source | 6.6 | 39 |
| Chess: one move | 8 to 12 | 43 to 70 |
| The C compiler: compile, link and run Fibonacci | 17.7 | 121 |

The seconds are the steps times the counts, with 12.7 ms for a sector. Most programs print more slowly than they think. DEC's own machine took "20 seconds to 2 minutes" for a chess move, as the program's manual says.

- **The forms by how often they come:** direct `TAD` 18%, the first kind of `OPR` 14%, `DCA` 12%, the second kind of `OPR` 11%, `JMP` 9%, `ISZ` 8%.
- **By their steps:** `DCA` and direct `TAD` 16% each, `OPR` 11%, `TAD` by a pointer 11%, `JMS` by a pointer 9%. There lies what can still be won.

### Found on the way

- **The extended arithmetic is needed.** U/W FOCAL is built for it, and says 2+2 is 0 without. So: multiply, divide and the shifts of a PDP-8/I.
- **Interrupts are needed.** Chess takes its keys by them, and so do FORTRAN's programs. As with the PDP-11, it is enough to look at a jump: a program that waits goes round a loop.
- **`CIF` waits.** It changes the field of the instructions only at the next `JMP` or `JMS`. So every jump looks at one cell, `EV`, for this and for interrupts: 6 steps, and they are in the table above.
- **A program may wait in its own way.** Wumpus turns its random numbers while it waits for a key.

## Memory

**All 32K words fit.** They are 48K bytes if they are packed, and 64K if each has two bytes of its own.

| | |
|---|---|
| **All of it packed** | Two words share a byte for their high nibbles. That byte is at half the word's address, odd or even says which half, and a store must not hurt the neighbour: read, put together, write. And an instruction is no longer its own jump and its own address: each fetch would take some 40 steps in place of 13. Two or three times slower, by a guess |
| **None of it** | 32K words are the whole RAM to the last byte, and the ROM needs its cells and tables |
| **The last field only** | 6K bytes in place of 8K. **What it leaves is all that the ROM needs** |

| RAM | |
|---|---|
| `$0000-$DFFF` | Fields 0 to 6, a word in two bytes, shifted up by one |
| `$E000-$EFFF` | Field 7: the low 8 bits of its 4,096 words |
| `$F000-$F7FF` | Field 7: the high 4 bits, two words to a byte |
| `$F800-$FDFF`, `$FF00-$FFFF` | The ROM's tables, and the spare page for stores |
| `$FE00-$FEFF` | Cells |

**How often field 7 is touched,** counted in the session:

| Job | Loads and stores there, of all instructions |
|---|---:|
| BASIC | 2.1% |
| Wumpus, playing | 1.4% |
| Adventure, playing | 0.4% |
| FORTRAN | 0.1% |
| The assembler, FOCAL, chess, the C compiler | none, but for a look whether it is there |

If each takes 60 steps more (a guess: nobody has written it), BASIC gets 3% slower, and the rest less. Only Adventure ran instructions there: 352 of 51 million. They may be slow, but they have to be right.

**Adventure needs it:** it uses 30K words. With seven fields it stops, and Wumpus comes out in another room. Everything else gives the same screens.

(The first version of this study left field 7 out. Robb did not believe that there was no better way, and was right.)

## The words it may be passed on under

| | |
|---|---|
| **OS/8 with BASIC, FORTRAN II and IV, the assemblers, TECO** | DEC's own [licence](https://github.com/tangentsoft/pidp8i/blob/master/media/os8/LICENSE.md): to "reproduce, modify, use and distribute" it "solely for non-commercial uses". **It can be here, with the licence beside it** |
| The BASIC games, FOCAL, chess, Adventure, the editor E8, the music | From DEC's users and their society. I found no words that say yes. Not here. They are on the disk that the PiDP-8/I project builds |
| The C compiler | GPL 3. It could be here with its source. Left out of the first disk, to keep it one licence |

I am not a lawyer. A repository that somebody sells something with would be another matter.

## How sure each number is

| | |
|---|---|
| The steps in the table | Counted in the model, on real code |
| The instructions of each job | Counted, on a PDP-8 of my own that runs OS/8. It was not compared with SIMH step by step |
| The average of 40.4 | Those two together. What the trial does not have, `OPR`'s other forms, the devices and `CIF`, is reckoned: 30% of the instructions. A tenth more or less |
| A sector's 12.7 ms | The PDP-11's, and 20 steps a word for shifting |
| 60 steps more for a word in field 7 | A guess |
| 16K is enough | A guess, but the PDP-11 fits, and it is much the bigger |
