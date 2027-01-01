# Benchmarks

How fast VMH11 is, against the machines of its time. Run on 29 to 31 December 2026 on a program that plays the machine step by step (`tools/model.c`), at 7.3728 MHz. It is held against the contents of the logic chips, and takes the same steps. **None of it is from a real board.**

- [The sieve](#the-sieve), [the Mandelbrot set in BASIC](#the-mandelbrot-set-in-basic), [Rugg and Feldman's BASIC benchmarks](#rugg-and-feldmans-basic-benchmarks), [B8Script, the same program everywhere](#b8script-the-same-program-everywhere), [the processors that it plays](#the-processors-that-it-plays)
- [The benchmarks in the machine's own code](#the-benchmarks-in-the-machines-own-code), in ROM bank 25
- [Why it is as fast as it is](#why-it-is-as-fast-as-it-is), and [what these numbers are not](#what-these-numbers-are-not)

## The sieve

Jim Gilbreath's sieve of Eratosthenes, BYTE, September 1981, and again in January 1983: 8,191 flags, ten times round, 1,899 primes. It was made to compare languages, and everybody ran it.

**In machine code:**

| | Clock | Seconds |
|---|---|---|
| 6502 (OSI Superboard, and given for the Apple II too) | 1 MHz | 13.9 |
| Z80 | 4 MHz | 6.8 |
| 6809 | 2 MHz | 5.1 |
| 8088, as in the IBM PC | 5 MHz | 4.0 |
| 8086 | 8 MHz | 1.9 |
| **VMH11** | **7.37 MHz** | **0.82** |
| 68000 | 8 MHz | 0.49 |

**In higher languages, on the same work:**

| | There | VMH11 |
|---|---|---|
| UCSD Pascal | Apple II 516 s, a Z80 239 s, Western Digital's Pascal MicroEngine 54 s | **49.8 s** |
| BASIC, [`SIEVE.BAS`](../banks/languages/basic/programs/SIEVE.BAS) | see below | **63.3 s** |
| [B8Script](https://github.com/robbbates/B8Script) | see [below](#b8script-the-same-program-everywhere) | **28.2 s** |
| [Forth](forth.md#the-sieve) | A 6502 265 s | **13.0 s** |

UCSD Pascal is the fairest line here: it is the same compiler and the same p-code, on another p-machine. The MicroEngine was a chip made to run p-code and nothing else.

**In BASIC,** where most people met it:

| | Seconds | |
|---|---|---|
| TI-99/4A, TI BASIC | 3,960 | 1 hour 6 minutes |
| TRS-80 Model III | 2,880 | 48 minutes |
| TRS-80 Model 100 | 2,820 | 47 minutes |
| Apple II, Applesoft | 2,806 | 47 minutes |
| Apple II, Integer BASIC (whole numbers only) | 2,320 | 39 minutes |
| IBM PC | 1,950 | 33 minutes |
| **VMH11, its BASIC** | **63.3** | 1 minute |

It keeps its flags in an array of whole numbers, `F%`. With an ordinary one, `F`, it takes 63.1 seconds.

## The Mandelbrot set in BASIC

People with old computers and home-made ones time them with one short BASIC program, `ASCIIART.BAS`, which draws the Mandelbrot set in 79 by 25 characters. It is nearly all decimal arithmetic, so a BASIC with whole numbers has no easy way out here.
[`MANDEL.BAS`](../banks/languages/basic/programs/MANDEL.BAS) does the same sums in the same order, and prints the same picture. All of these are interpreters, on real boards:

| Processor | Clock | BASIC | Minutes |
|---|---|---|---|
| 8080 | 2 MHz | NASCOM's, by Microsoft | 10:00 |
| 6809 | 1 MHz | Extended BASIC | 9:11 |
| 65C02 | 1 MHz | OSI's, by Microsoft | 6:50 |
| Z80 | 4 MHz | NASCOM's | 4:53 |
| 8085 | 5 MHz | NASCOM's | 3:58 |
| Z80 | 8 MHz | NASCOM's | 2:30 |
| Z180 | 18.4 MHz | NASCOM's | 1:01 |
| 65C02 | 8 MHz | OSI's | 0:50 |
| 68000 | 16 MHz | EhBASIC | 0:47 |
| Z180 | 33 MHz | Microsoft's MBASIC | 0:32 |
| **VMH11** | **7.37 MHz** | **its own** | **0:29** |

- **It is ten times as fast as a 4 MHz Z80,** with numbers of the same length as Microsoft's: 24 bits, about seven digits.
- **Some of that is the machine, and some the BASIC.** Its arithmetic is written for this machine alone. The others are Microsoft's BASICs of the 1970s, made to be small and to go on any 8080 or 6502.
- `ASCIIART.BAS` itself, typed in as it is published, takes 29.6 seconds here, and `MANDEL.BAS` 29.2.

## Rugg and Feldman's BASIC benchmarks

Seven small programs, Kilobaud, June 1977, each a loop of 1,000 with a little more in it than the last. Seconds:

| | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|
| **VMH11, its BASIC** | **0.04** | **0.12** | **0.35** | **0.62** | **0.67** | **0.91** | **1.37** |
| Apple II, Integer BASIC (whole numbers) | 1.3 | 3.1 | 7.2 | 7.2 | 8.8 | 18.5 | 28.0 |
| BBC Micro, 2 MHz | 0.6 | 3.2 | 8.1 | 8.8 | 9.9 | 14.3 | 21.9 |
| IBM PC | 1.5 | 5.2 | 12.1 | 12.6 | 13.6 | 23.5 | 37.4 |
| VIC-20 | 1.4 | 8.3 | 15.5 | 17.1 | 18.3 | 27.2 | 42.7 |
| Apple II, Applesoft | 1.3 | 8.5 | 16.0 | 17.8 | 19.1 | 28.6 | 44.8 |
| Altair 8800b, 12K Extended BASIC | 1.9 | 7.5 | 20.6 | 20.9 | 22.1 | 37.0 | 58.5 |
| Control Data Cyber 174, a mainframe | 0.08 | 0.07 | 0.15 | 0.15 | 0.24 | 0.80 | 1.04 |

**This BASIC does the same arithmetic as the others here,** and takes 1.37 seconds for number 7, against the IBM PC's 37.4. Its own trick helps: a number stays whole for as long as it can, and most of these are whole.

The same program under Microsoft's BASIC on [this machine's Apple 1](apple1.md) takes 47 seconds for number 7, and the real processor would take 47 too. So with a 6502 played in between, it is an ordinary machine of 1977.

## B8Script, the same program everywhere

The same `.B8S` files on B8Script's own interpreters. The other processors' times are worked out from [their counts of clock cycles](https://github.com/robbbates/B8Script), for the fast builds, which check nothing. VMH11's are for ROM bank 0, which
checks everything as it goes.

| Seconds | VMH11 | Z80, 4 MHz | 8080, 2 MHz | 6502, 1.02 MHz | 6809, 0.89 MHz |
|---|---|---|---|---|---|
| SIEVE, 1 turn | **2.8** | 11.0 | 21.8 | 29.0 | 19.8 |
| PI, 100 digits | **8.7** | 37.2 | | | |
| MANDEL | **4.5** | 16.0 | | | |

## The processors that it plays

Here another processor's instructions are done one at a time by this machine's. What a real one would take is from the count of its own clock cycles.

| ROM bank | Processor | How fast |
|---|---|---|
| 9 | Z80, for CP/M | About a 2 MHz one: 0.66 to 1.17 |
| 10 | 6809, for FLEX | 0.73 to 0.80 of a 1 MHz one, and 1.08 while TSC's assembler works, since the ROM does part of its work with files |
| 11 | 65C02, the Apple 1 | 0.93 to 1.01 of a real Apple 1 |
| 12 | 65C02, the KIM-1 | 0.58 to 0.78 of a real KIM-1, over the 65C02's own test programs. It is the Apple 1's core, 0.6% slower for the ports and the time. A game's pauses take as long as they did |
| 13 | PDP-8, for OS/8 | About 190,000 instructions a second: half of a PDP-8/I. Loops that only wait are done at once, so some programs feel quicker than that |
| 14 | PDP-11/40, for MINI-UNIX | 9 microseconds for an average instruction, over a session of Unix, and 11 if none is done together with others. A real 11/40 took some 2 (remembered, not looked up). Compared by the job it is nearer to the PDP-11/10 that MINI-UNIX was made for: [how fast it is](unix.md#how-fast-it-is) |
| 15 | Z80, for the ZX81 | SLOW is held back to a real one's speed: a `FOR` loop takes 1.03 of its time. FAST runs flat out, at 0.55 of a real one's speed |
| 17 | CHIP-8 | Up to about 59,000 instructions a second. Most games want 420 to 1,800, and leave nine tenths of the time |
| 3 | The p-machine | 75,000 to 115,000 p-codes a second: ten times an Apple II |

The PDP-11's row is from an earlier run, for MINI-UNIX is not in the repository. The machine has become a little faster since, so it can only be on the slow side.

## The benchmarks in the machine's own code

ROM bank 25, [`bench.asm`](../banks/workshop/benchmarks/bench.asm): 1,621 bytes. A key runs one, and it says `DONE`. They do the work the way the other versions do it: each flag of the sieve is set, tested and cleared by itself, and nothing is unrolled.

| Key | | Machine code | In B8Script | |
|---|---|---|---|---|
| `S` | The sieve, ten times | 0.82 s | 28.2 s | 34 times as fast |
| `M` | MANDEL's picture, the same to the character | 0.59 s | 4.5 s | 8 times |
| `P` | 100 digits of pi | 2.95 s | 8.7 s | 3.0 times |

| Key, 100 times | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|
| Seconds | 0.20 | 0.20 | 11.1 | 16.0 | 16.1 | 16.7 | 18.5 |
| So machine code is this many times as fast as BASIC | 18 times | 62 | 3.1 | 3.9 | 4.2 | 5.5 | 7.4 |

- **The sieve gains the most** because its work is adding and storing, and an interpreter spends nearly everything on finding out what to do.
- **Pi gains the least of the three:** it is all multiplying and dividing, and the interpreter does those in machine code already.
- **Rugg and Feldman's 3 to 7 are one division over and over.** `K/2` is a call of a routine that goes round sixteen times, as a plain compiler would have it. BASIC's own division has a shorter way for a divisor below 256, so there it is less far behind.

`python3 tools/test_bench.py --clone B8SCRIPT` checks what each prints, and times it. The ROM bank is there for measuring only. If something wants the room, take it out of `tools/build_roms.sh`.

## Why it is as fast as it is

**It moves a byte in every step,** 7.4 million in a second. The sieve's inner loop is ten instructions in 23 steps, so about 3.2 million instructions in a second. A 6502 at 1 MHz does about a third of a million, and a Z80 at 4 MHz about half a million:
they spend several clocks on each byte they fetch, and much of their time on fetching.

What it lacks is width and registers. It works on eight bits at a time, has one register for sums and one pointer, and a multiplication is a loop. That is where a 68000 leaves it behind.

## What these numbers are not

- **Not from a board.** The model is held against the fuses, step by step, but it has no real chips in it.
- **Not all from the same program.** The machine-code times of 1981 and 1983 are by many hands. Good programmers got a 1 MHz 6502 down to 3.3 seconds, and later to 1.4 to 1.8, with loops written out and tricks. VMH11's sieve has none of those either.
- **Not all measured here.** The other machines' times are quoted.

| From | |
|---|---|
| The sieve | *Apple Assembly Line*, [October 1981](https://www.txbobsc.com/aal/1981/aal8110.html) and [September 1985](https://www.txbobsc.com/aal/1985/aal8509.html), which quote BYTE. [6502.org](https://forum.6502.org/viewtopic.php?t=2097) for the 8088 and 8086. [Wikipedia](https://en.wikipedia.org/wiki/Byte_Sieve) for UCSD Pascal. [Code Archaeology](https://codearchaeology.dev/languages/assembler-motorola-6809/) for the 6809 |
| The sieve in BASIC | *BYTE*, [May 1983](https://www.worldradiohistory.com/Archive-Byte/80s/Byte-1983-05.pdf), for the TRS-80s, Applesoft and the IBM PC. *Apple Assembly Line* for Integer BASIC. [Wikipedia](https://en.wikipedia.org/wiki/TI_BASIC_(TI_99/4A)) for the TI |
| The Mandelbrot set | [Haserin's table](https://haserin09.la.coocan.jp/asciiart.html), in Japanese, of what the boards' owners measured |
| BASIC | [The first article's table](https://www.scribd.com/document/795621881/BASIC-Benchmarks) for the Apple's Integer BASIC, the Altair and the Cyber. [The CPC wiki](https://www.cpcwiki.eu/index.php/BASIC_Benchmark) for the rest |
