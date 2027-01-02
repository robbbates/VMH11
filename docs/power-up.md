# Power-up

The page to have on the bench when the board is soldered and has never run. It takes the machine from an empty board to a
sector read from an SD card, one step at a time, and says at each step what right looks like, as a number, and where to look if you don't
see it.

**The rule: each step leans only on what the step before it has proved.** So don't skip one, and don't go on past
one that isn't right. The chips go in a few at a time for the same reason: what has just gone in is what to look at.

**None of this has been near a board.** The numbers are worked out from the fuses in `gal/*.jed`, and the symptoms are what the
simulator shows with that one thing broken: 1,474 faults, one at a time. [`faults.md`](faults.md) has every one of them.

- [What you need](#what-you-need), [the chips, programmed and checked](#the-chips-programmed-and-checked), and [the two PLCCs](#the-two-plccs)
- The ladder: [0. No chips](#0-no-chips) · [1. The free runs](#1-the-free-runs) · [2. The first letter](#2-the-first-letter) ·
  [3, 4 and 5. Everything](#3-4-and-5-everything) · [6. The SD card](#6-the-sd-card) · [7. The expansion header](#7-the-expansion-header) ·
  [8. The everyday flash](#8-the-everyday-flash)
- [If you see this, look there](#if-you-see-this-look-there), [a machine that is only just too slow](#a-machine-that-is-only-just-too-slow),
  and [what nothing here finds](#what-nothing-here-finds)
- [How the ROMs work](#how-the-roms-work)
- [The page to print](#the-page-to-print)

**The first five minutes, if all is well.** You turn the board on with five chips in it and every toggle on, and nothing seems to happen: the LED is lit, and that is all. But a probe on U2 pin 17 moves up and down 225 times a second. That is the machine, alive.
Two toggles and two chips later it still says nothing, and every number is right. Then three more chips go in, and the terminal fills with `U`, and then with words.

## What you need

| | For |
|---|---|
| **A multimeter** | Step 0, and every joint you doubt afterwards. One that reads Hz is worth having |
| **A supply of 5 V, 1.5 A or more,** regulated, centre positive | The machine takes about 0.7 A. A bench supply with a current limit is better: each step says what to set |
| **The USB serial cable,** a TTL-232R-5V, on J2, and a terminal at 115,200 baud, 8 bits, no parity, RTS/CTS flow control | From step 2 on. **Leave CABLE POWER (JP1) off.** Fit both FLOW CONTROL jumpers (JP2) |
| **A programmer** that lists the ATF22V10C and the SST39SF040, and an adapter from PLCC-32 to DIP-32 if its socket is a DIP | The eight GALs and the flash |
| **A PLCC puller** | U9 and U11. See [below](#the-two-plccs) |
| **A scope, or a frequency counter** | Step 1. See below for doing without |
| Something to lift a DIP with, and a way to mark one | |

**What a scope is needed for, and what will do instead:**

| To see | A scope | A logic probe | A meter |
|---|---|---|---|
| A line that is stuck | Yes | Yes | Yes. A line that moves half of the time reads about half of what a still, high line does |
| Which line of a counter is wrong | Yes | It shows only that a line moves | Yes, if it reads Hz: `PC13` is 225 Hz and `PC5` is 57.6 kHz. The faster ones may be too fast for it |
| Two lines joined | Yes: the same wave on both | No | With the power off: ohms from one to the other |
| Two outputs fighting | **Only a scope:** a level that is neither high nor low | It may show nothing | No |
| A slow edge, ringing on `CLKD`, a write that is too short | **Only a scope,** 50 MHz or more, with the ground clip close by | No | No |
| Where the program stopped | Yes | Yes: six pins that stand still | Yes |

So a logic probe and a meter get you through the ladder, and a scope is for the fault that they can't explain.

- **The scope's ground clip goes on J4,** the expansion header: pins 2 and 22 are ground, near its two ends. J4 has `D0` to `D7`, `A0` to `A4`, `IO`, `/RD` and `/WR` on it too, so many of the lines below can be
  looked at there with a wire that stays put.
- **An earphone works.** `PC13` in the free run is 225 Hz, and `PC12` 450 Hz, close to the A that an orchestra tunes to. Through 1k and 100 nF, from U2 pin 18 to ground, the machine hums before it can speak.

**Probe on the chip's own leg, not on the socket or the joint.** A leg that is bent under the chip looks perfect from the
socket. When a line is right on the leg that drives it and wrong on the leg that listens, the fault is between them. On the two PLCCs you can't: see below.

## The chips, programmed and checked

| Chips | File | Note |
|---|---|---|
| U1 PCL, U2 PCH, U3 SEQ, U4 CTL, U7 MARL, U8 MARH | `gal/PCL.jed` and so on | 15 ns |
| U5 ALUL, U6 ALUH | `gal/ALUL.jed`, `gal/ALUH.jed` | **10 ns or 7 ns.** Mark these two before anything else |
| U9 | [`power-up.bin`](../banks/shared/power-up.bin), 524,288 bytes | **The flash for a new board:** every ROM bank, and the test ROM and the three free runs in the last four. [When all is good](#8-the-everyday-flash) it gives way to `flash.bin` |

1. **Label each GAL before it goes into the programmer,** not after. Eight chips that look the same are the easiest way to go wrong, and
   the test ROM can't help with it before step 2.
2. Pick the part as your programmer lists it. The `.jed` files have 5,892 fuses, with the chip's 64-bit label in them. If the
   programmer has two entries for the ATF22V10C, one of them with "UES", that is the one. If it says that the file is the wrong
   size, try the other.
3. Erase, program, **verify.** Leave the security fuse alone: with it blown the chip can't be read back, and you will want to.
4. Read each GAL back and compare it with its file. That is also how to find out which chip you are holding when a label has come off.
5. The flash the same way: erase, program, verify. A ROM bank is 16K, so bank n begins at n times `$4000`:

   | At | Is | Begins with |
   |---|---|---|
   | `$70000` | ROM bank 28, the test ROM | `08 83 50 FB` |
   | `$74000` | 29, the third free run | `1D C8 00 06` |
   | `$78000` | 30, the second | `08 AA 08 55` |
   | `$7C000` | 31, the first | `5A 5A 5A 5A` |

   With `08 83 50 FB` at `$7C000`, and not `5A 5A 5A 5A`, you have `flash.bin`, which is for later.
6. **The RAM and the UART can't be programmed, so they can't be checked this way.** Some programmers have a test for a
   128K x 8 static RAM (it may be listed as 628128). It finds a dead one. It says nothing about its speed.

## The two PLCCs

U9, the flash, and U11, the UART, are PLCCs: flat, with legs that curl under on all four sides, in a socket that holds them by springs. U11 is square. U9 is a little longer than it is wide.

**Which way in.** One corner of the chip is cut off, and one corner of the socket too. They go together. Pin 1 is in the middle of a side, with a dot on the chip and an arrow in the socket, and the numbers go
**against the clock** from it, seen from above: the cut corner is between pins 4 and 5 on U9, and between 6 and 7 on U11. The two sockets are not turned the same way on this board. The chip lies loose on top until you press: thumb in the middle, straight down, until it clicks and its top is level with
the socket's rim. **If it wants force, it is turned.** Look again.

A chip that is turned can be pushed in by somebody who means to. A DIP goes in back to front with no force at all, and then has its power the wrong way round. Either gets hot, and is probably dead: so look at each notch, and at the current, before anything else.

**Out again: with the puller, and nothing else.** Its two hooks go into the slots at two opposite corners of the socket. Squeeze, and pull straight up. A screwdriver under one corner breaks the socket, or bends the springs so that the next chip only seems to be in.

**Getting at a pin.** From above there is nothing to hold a probe on. So:

1. **Look at the wire somewhere else.** Nearly everything on these two chips is on a DIP as well, and that is where the tables below send you:

   | | U9, the flash | Also on |
   |---|---|---|
   | `PC0`-`PC7` | 12, 11, 10, 9, 8, 7, 6, 5 | U1 pins 14 to 21 |
   | `PC8`-`PC13` | 27, 26, 23, 25, 4, 28 | U2 pins 22, 21, 20, 19, 18, 17 |
   | `D0`-`D7` | 13, 14, 15, 17, 18, 19, 20, 21 | U3 pins 11, 10, 9, 8, 7, 6, 5, 4. J4 pins 3, 5, 7, 9, 11, 13, 15, 17 |
   | `/ROM_OE` | 24 | U4 pin 22 |
   | Toggles +1, +2, +4, +8, +16 | 29, 3, 2, 30, 1 | The middle pin of each toggle |

   | | U11, the UART | Also on |
   |---|---|---|
   | `D0`-`D7` | 2 to 9 | As above |
   | `A0`, `A1`, `A2`, `A3` | 31, 30, 29, 15 | U7 pins 14, 15, 16, 17. J4 pins 4, 6, 8, 10 |
   | `IO` | 14 | U8 pin 14. J4 pin 14 |
   | `/RD`, `/WR` | 24, 20 | U4 pins 15, 14. J4 pins 16, 18 |
   | `RESET` | 39 | J4 pin 20 |
   | Its clock | 18 | R6 |
   | `SOUT`, `SIN` | 13, 11 | J2 pins 5, 4 |
   | `/RTS`, `/CTS` | 36, 40 | JP2 |
   | `/CS2` | 16 | JP3, R8 |
   | `/BAUDOUT` | 17 and 10 | Nowhere: only on the underside |

2. **On the underside of the board, at the socket's own joints.** That shows the wire as it comes to the socket. The numbers there do not go round: each side has two rows, and they go to and fro between them. Here are both sockets **as you see them with the board turned over like a page,**
   the top still at the top:

```
U9: the cut corner is at the top right

    30  32   2   4
29  31   1   3   6   5
27  28           8   7
25  26          10   9
23  24          12  11
21  22  19  17  15  13
    20  18  16  14

U11: the cut corner is at the top left

     7   9  11  13  15  17
 6   8  10  12  14  16  19  18
 4   5                  21  20
 2   3                  23  22
44   1                  25  24
42  43                  27  26
40  41  38  36  34  32  30  28
    39  37  35  33  31  29
```

3. **Is the leg touching its spring?** That is the one thing which the underside can't show: a spring that is bent, or a leg with flux on it, looks right there. Two ways: press the chip down with a finger while the
   fault is there, and see if it goes. Or, with the power off, one lead of the ohmmeter on the joint and a needle on the leg, which can be reached from above, where it goes down into the socket. 0 ohms. Above 5 it isn't touching.

`python3 tools/pads.py` prints these maps from the board's own file, and `python3 tools/pads.py U9` with the wire on each pin.

## 0. No chips

Nothing in any socket. The oscillator is out too, if it is in one. All five toggles off. **Nothing on J3 or J4, and no jumper on JP3 (WIDE IO). All three jumpers on JP4 (NO MMU), and U13 empty. The power is off.**

**With a meter, on ohms:**

| From | To | Right |
|---|---|---|
| +5V: J4 pin 1, red lead | GND: J4 pin 2, black lead | It climbs, as C15 charges, to well over 1k. Nothing on the board joins the two but the LED. **Below 100 ohms is a short: don't switch on** |
| The same, leads the other way round | | About the drop of a diode: D1. Not a short |
| Each chip's power pin: pin 24 on the eight GALs, 30 and 32 on U10, 14 on X1; underneath, 31 and 32 on U9 and 44 on U11 | +5V | 0 ohms |
| Each chip's ground pin: 12 on the GALs, 16 on U10, 7 on X1; underneath, 16 and 22 on U9, and 21, 22, 25, 28 on U11 | GND | 0 ohms |
| `/CS2`: JP3 pin 1 | GND | 10k: that is R8. **Not 0, and not open** |

**Then every two pins that are next to each other, on every socket.** It is dull, and it takes half an hour, and it finds every
solder bridge between two pins there is. On the DIPs, go down each row. On U9 and U11 do it underneath, by the maps: each joint with the ones to its left and right, above and below. J4 the same. **Only four pairs should beep:**

| | Pins | Because |
|---|---|---|
| U9 | 31 and 32 | `/WE` and power |
| U10 | 1 and 2 | 1 has nothing inside, and is on `RESET`. 2 is A16, on ground |
| U11 | 21 and 22 | `WR2` and ground |

**Now power,** with a limit of 100 mA if you have one. The LED lights.

| Measure | On | Right |
|---|---|---|
| +5V | The power pin of every socket | 4.75 to 5.25 V, and the same on all of them |
| `/RST` | U3 pin 3, U4 pin 8 | High. Low while RESET is pressed, and for about 0.15 s after. **It goes to no other GAL** |
| `RESET` | J4 pin 20, and U11 pin 39 underneath | The other way round: low, and high while the button is pressed |
| The toggles | U9 pins 29 (+1), 3 (+2), 2 (+4), 30 (+8), 1 (+16), underneath | 0 V with the toggle off, and a little over 4 V with it on: there is 2.2k between. **One at a time, and look at all five each time:** nothing later can tell that two of them are joined |

Power off, put the oscillator in, power on:

| `CLK` | U4 pin 1 | 7.3728 MHz, low for at least 61 ns of each 135.6 |
|---|---|---|
| The UART's clock | R6, both ends; U11 pin 18 | The same |

**If it isn't right:** 5 V before F1 and none after it: F1 has opened, so there is a short or the plug is the wrong way round. `/RST` always
low: U12, or the button. `RESET` always high: Q1 is the wrong way round, or RN1 pin 7 and Q1 are not on the same line.

## 1. The free runs

**Put in, with the power off:** U1 PCL, U2 PCH, U3 SEQ, U4 CTL, U9 the ROM. Five chips. **All five toggles on:** ROM bank 31.
The current is about 0.3 A: set a limit of 0.5.

Every byte of this ROM bank is the same instruction, one that does nothing. So PC counts, round and round. It needs no jump, no RAM,
no ALU and no UART, and it is the first sign of life.

### 1a. ROM bank 31: all five toggles on, five chips

**First these four, in this order.** Every other line hangs on them, and one fault up here upsets all the rest at once.

| | Line | On | Right |
|---|---|---|---|
| ☐ | `CLK` | U4 pin 1 | 7.3728 MHz |
| ☐ | `CLKD` | Pin 1 of U1, U2, U3, U5, U6, U7, U8 | 7.3728 MHz, on every one of them. It comes from U4 pin 21, through R1 |
| ☐ | `/RST` | U3 pin 3 | High. **And hold the button down: `PC0`, U1 pin 14, has to stand still.** If it goes on, `/RST` doesn't get into U3 |
| ☐ | **`/ROM_OE`** | U4 pin 22 | **3.6864 MHz** |

**If `/ROM_OE` is wrong,** the machine isn't doing the one instruction that there is. Look at the step's number, `S0` to `S5`, on U3 pins 21, 19, 20, 17, 18 and 16. **They are not in the order of the pins:**

| `/ROM_OE` | And | Look at |
|---|---|---|
| High | `S0` to `S5` all stand still | SEQ is held in its first step: `/RST` at U3 pin 3, `CLKD` at U3 pin 1 |
| High | Some of them move | `S1`, U3 pin 19 to U4 pin 3. `S3`, pin 17 to pin 5. `S4`, pin 18 to pin 6. `S5`, pin 16 to pin 7. `/ROM_OE` itself, stuck: pull U9 and look again. Then U4 |
| Low | All six as in the list below | `/ROM_OE` itself, or U4 |
| Low | They aren't, and `D1` isn't high as it should be | `D1`: low for ever, or cut at U9 pin 14. Or joined to `D0` or `D2`, its neighbours. Then U3 pin 10 |
| Low | They aren't, and `D1` is high | `S2`, U3 pin 20 to U4 pin 4. Then U3: is it SEQ? |
| Low | `D0`, `D2`, `D5` and `D7` move | This is ROM bank 30: the +1 toggle, U9 pin 29 |
| 2.4576 MHz | All eight data lines high | An empty ROM bank: +16, +8 or +4 doesn't get through, U9 pins 1, 30, 2. Or pin 24 of U9, `/ROM_OE` itself, doesn't touch |
| 589.8 kHz | `PC13` at 294.9 kHz | This is ROM bank 29: the +2 toggle, U9 pin 3 |
| Another frequency | One data line stands still at the wrong level | That line |
| Another frequency | No line does | U3 gets another byte than `$5A`. Its own legs 4 to 11. Then `S5`, U3 pin 16 to U4 pin 7 |

**Then go down this list, and stop at the first line that is wrong. That wire, or the chip that drives it, is where to look.**

| | Line | On | Driven by | Right |
|---|---|---|---|---|
| ☐ | `D1` `D3` `D4` `D6` | U3 pins 10, 8, 7, 5 | U9 | High, and it looks odd: see below |
| ☐ | `D0` `D2` `D5` `D7` | U3 pins 11, 9, 6, 4 | U9 | Low, the same way |
| ☐ | `S0` `S1` `S2` `S5` | U3 pins 21, 19, 20, 16 | U3 | 3.6864 MHz |
| ☐ | `S3` `S4` | U3 pins 17, 18 | U3 | High |
| ☐ | `/RD`, `MARL_LD` | U4 pins 15, 17 | U4 | 3.6864 MHz |
| ☐ | `/WR`, `/A_OE`, `MAR_CNT` | U4 pins 14, 20, 18 | U4 | High |
| ☐ | `PC_LD`, `MARH_LD`, `A_LD` | U4 pins 23, 16, 19 | U4 | Low |
| ☐ | `PC0` to `PC5` | The table below | U1 | Each half of the one before |
| ☐ | `PCC` | U1 pin 22 | U1 | A short pulse, 14,400 times a second |
| ☐ | `PC6` to `PC13` | The table below | U1, and U2 from `PC8` on | Each half of the one before |
| ☐ | `F1` `F2`, `F0` | U3 pins 15, 22, 14 | U3 | Low, low, 3.6864 MHz |
| ☐ | `P4` | U1 pin 23 | U1 | High |
| ☐ | `P0` `P1` `P2` `P3` | U2 pins 23, 16, 15, 14 | U2 | Low, high, low, high. They only go round inside U2, so nothing else is on them |
| ☐ | `P5` | U3 pin 23 | U3 | Low |

The ROM is on the bus in every other step. In the steps between, nobody is: that byte is asked of the RAM, which isn't in. A data line then floats, and drifts from the level that it had.
A meter is fine with that. A logic probe may show it moving.

| Line | On | At U9 | ROM bank 31 | ROM bank 30 |
|---|---|---|---|---|
| `PC0` | U1 pin 14 | 12 | **1.8432 MHz** | 3.6864 MHz |
| `PC1` | U1 pin 15 | 11 | 921.6 kHz | 1.8432 MHz |
| `PC2` | U1 pin 16 | 10 | 460.8 kHz | 921.6 kHz |
| `PC3` | U1 pin 17 | 9 | 230.4 kHz | 460.8 kHz |
| `PC4` | U1 pin 18 | 8 | 115.2 kHz | 230.4 kHz |
| `PC5` | U1 pin 19 | 7 | 57.6 kHz | 115.2 kHz |
| `PC6` | U1 pin 20 | 6 | 28.8 kHz | 57.6 kHz |
| `PC7` | U1 pin 21 | 5 | 14.4 kHz | 28.8 kHz |
| `PC8` | U2 pin 22 | 27 | 7,200 Hz | 14.4 kHz |
| `PC9` | U2 pin 21 | 26 | 3,600 Hz | 7,200 Hz |
| `PC10` | U2 pin 20 | 23 | 1,800 Hz | 3,600 Hz |
| `PC11` | U2 pin 19 | 25 | 900 Hz | 1,800 Hz |
| `PC12` | U2 pin 18 | 4 | 450 Hz | 900 Hz |
| `PC13` | U2 pin 17 | 28 | **225 Hz** | 450 Hz |

- **`PC13` at 225 Hz says that all of them count.** If it is right, the thirteen before it are too, but for two that are joined.
- **`PC0` to `PC5` all still:** U1. Is it PCL? Then `CLKD` and `PC_LD` at its pins 1 and 2.
- **`PC0` to `PC7` right and the rest still:** the carry between the chips, `PCC`, U1 pin 22 to U2 pin 3. Then `CLKD` and `PC_LD` at U2 pins 1 and 4. Is it PCH?
- **Two lines with the same wave** are joined.

### 1b. ROM bank 30: +1 off, the same five chips

**A data line that is stuck at the level it already has can't be seen in ROM bank 31,** because there every byte is the same. Here every line
goes up and down, and no two of them do it together. Hold RESET, switch +1 off, let go.

| | Line | Right |
|---|---|---|
| ☐ | `D0` to `D7`, on U3 pins 11, 10, 9, 8, 7, 6, 5, 4 | **All eight the same: 1.8432 MHz** |
| ☐ | `F2` `F1` `F0`, U3 pins 22, 15, 14 | **921.6, 460.8 and 230.4 kHz** |
| ☐ | `/ROM_OE`, U4 pin 22 | Low |
| ☐ | `S2` `S3` `S5`, U3 pins 20, 17, 16 | 3.6864 MHz |
| ☐ | `S4`; `S0` `S1` | High; low |
| ☐ | `MARL_LD` `MAR_CNT` `A_LD`, U4 pins 17, 18, 19 | 3.6864 MHz |
| ☐ | `PC0` to `PC13` | Twice what they were: the right-hand column above |

On a meter, `D4` to `D7` read about one quarter of what a still, high line reads, `D0` to `D2` about half, and `D3` about three quarters. All or nothing is a fault. So this
one needs no scope. **Do it on the data pins of the empty sockets too:** the chips that go in next hang on those joints.

| If | It is |
|---|---|
| One data line stands still | That line: stuck, or cut at U9 |
| One stands still, and another is twice as fast, 3.6864 MHz | `PC1` at U9 pin 11: the ROM doesn't see it |
| Two are slower than the others, and the same | Those two are joined. But if they are `D1` and `D5`, it is `PC0` at U9 pin 12: the ROM doesn't see it |
| All eight stand still, or all but `D3`, or all have the same wrong frequency | A line of the step's number: `S1`, U3 pin 19 to U4 pin 3. `S3`, pin 17 to pin 5. `S4`, pin 18 to pin 6. `S5`, pin 16 to pin 7 |
| All eight are wrong, in two groups or more | `D3` and `D4` are joined, somewhere. Then U3's own legs for `D4` and `D6`, pins 7 and 5 |
| Some are wrong, and some right | `S3`, U3 pin 17 to U4 pin 5. Then a data leg of U3: pins 4 to 8 |
| `F0` stands still | `PC4` at U9 pin 8. **This is the first time that it matters which byte the ROM gives.** Then U3 pin 14 |
| `F1` stands still | `PC3` at U9 pin 9. Then U3 pin 15 |
| `F2` stands still | `PC2` at U9 pin 10. Then U3 pin 22 |
| One of the three has another frequency | Two of `D0`, `D1`, `D2` are joined. Or `F0` and `F1` are: U3 pins 14 and 15, U6 pins 6 and 7 |

### 1c. ROM bank 31 again, and MARL and MARH

**Power off. Put in U7 MARL and U8 MARH.** All five toggles on again. The current is about 0.45 A.

| | Line | On | Right |
|---|---|---|---|
| ☐ | `PC13` | U2 pin 17 | 225 Hz still. **If not, or if anything that was right in 1a is wrong now, it is one of the two new chips:** take U7 out, and see. Then U8. Is it the right GAL? Is something joined at its socket? |
| ☐ | `A0` to `A7` | U7 pins 14 to 21 | 1.8432 MHz, 921.6, 460.8, 230.4, 115.2, 57.6, 28.8 and 14.4 kHz |
| ☐ | `CARRY` | U7 pin 23 | Mostly low, with a short pulse 14,400 times a second |
| ☐ | `A8` to `A15` | U8 pins 18, 17, 15, 16, 22, 19, 20, 21 | 7,200, 3,600, 1,800, 900, 450, 225, 112.5 and 56.25 Hz. **They are not in the order of the pins** |
| ☐ | `H5X` | U7 pin 22 | As `CARRY` |
| ☐ | `IO` | U8 pin 14 | A short pulse, 56 times a second. On a meter it is low |

`A8` moves, but at the wrong rate, and `A0` to `A7` are right: `CARRY`, U7 pin 23 to U8 pin 11, and `H5X`, U7 pin 22 to U8 pin 2.

The same lines on the RAM's socket, U10, are `A0` to `A7` on pins 12, 11, 10, 9, 8, 7, 6, 5, and `A8` to `A15` on
27, 26, 23, 25, 4, 28, 3 and 31. **Look there too:** it is the joints that you are testing.

### 1d. ROM bank 29: +2 off, the same seven chips

So far PC has only counted. This ROM bank jumps to and fro between two places, `$1555` and `$2AAA`, and points MAR at `$5AA5` and at `$A55A`. In each pair every bit is 0 once and 1 once. It still needs no ALU, RAM or
UART.

**Measure `PC13` first,** U2 pin 17: **294.9 kHz.** Then these:

| | Lines | Right |
|---|---|---|
| ☐ | `PC3` to `PC13` | **All 294.9 kHz** |
| ☐ | `S0` to `S5`, U3 pins 21, 19, 20, 17, 18, 16 | 2.06, 2.36, 0.59, 1.47, 1.47 and 1.18 MHz |
| ☐ | `/ROM_OE`, `/RD`, `/WR`, `/A_OE`, U4 pins 22, 15, 14, 20 | 589.8 kHz, 294.9 kHz, 1.47 MHz and 294.9 kHz |
| ☐ | `PC_LD`, `A_LD`, U4 pins 23, 19 | 589.8 and 294.9 kHz |
| ☐ | `MARL_LD`, `MARH_LD`, `MAR_CNT`, U4 pins 17, 16, 18 | 2.06, 1.47 and 2.36 MHz |
| ☐ | `F0`, `F1`, `F2` | 1.18 MHz, 294.9 kHz, 1.47 MHz |
| ☐ | `A0`, `A1` | 1.18 MHz, 589.8 kHz |
| ☐ | `A2` to `A15` | **All 294.9 kHz** |
| ☐ | `CARRY`, `H5X`, `IO` | Low, still |

These are uneven waves: a counter reads them, and a scope shows a row of pulses that comes again every 3.4 µs.

**`PC13` is right:** then so are PC and its jumps. Go down the list to the first line that is wrong.
One address line that is wrong is one data leg of its chip: `A0` to `A7` have theirs on U7 pins 11, 10, 9, 8, 7, 6, 5, 4, and `A8` to `A15` on U8 pins 10, 9, 8, 7, 6, 5, 4, 3. All eight of a chip are its load line: U7 pin 2, U8 pin 13 or 23.

**`PC13` stands still.** Then a jump went wrong and the program is caught in a trap, whose page says which line it was. `PC8` to `PC13` all stand still. **Read them,** on U2 pins 22, 21, 20, 19, 18, 17, as six bits, `PC13` first:

| `PC13`-`PC8` | Page | The line | The ROM's leg | Where a jump gets it |
|---|---|---|---|---|
| 000011 | `$03` | `PC3` | U9 pin 9 | `D3`, U1 pin 8 |
| 000100 | `$04` | `PC4` | U9 pin 8 | `D4`, U1 pin 7 |
| 000101 | `$05` | `PC5` | U9 pin 7 | `D5`, U1 pin 6 |
| 000110 | `$06` | `PC6` | U9 pin 6 | `D6`, U1 pin 5 |
| 000111 | `$07` | `PC7` | U9 pin 5 | `D7`, U1 pin 4 |
| 01000x | `$10`, `$11` | `PC8` | U9 pin 27 | `D0`, U2 pin 11 |
| 1000x0 | `$20`, `$22` | `PC9` | U9 pin 26 | `D1`, U2 pin 10 |
| 110x00 | `$30`, `$34` | `PC10` | U9 pin 23 | `D2`, U2 pin 9 |
| 01x100 | `$14`, `$1C` | `PC11` | U9 pin 25 | `D3`, U2 pin 8 |
| 1x0110 | `$26`, `$36` | `PC12` | U9 pin 4 | `D4`, U1 pin 7; or `P4`, U1 pin 23 to U2 pin 2 |
| x01011 | `$0B`, `$2B` | `PC13` | U9 pin 28 | `P5`, U3 pin 23 to U2 pin 13 |
| 001010 | `$0A` | All of the page | | `PC_LD`, U2 pin 4 |
| 000000 | `$00` | All of the page | | `S1`, U2 pin 5. Or a line of the step's number, `S0` to `S5`, at U4 pins 2 to 7 |

Page `$20` or `$26`, and the legs in its row are good: `S1`, from U3 pin 19 to U4 pin 3 and U2 pin 5. **A page that is not in the table:** `S0` to `S5` again.

**`PC13` moves, but at another rate:**

| `PC13` | Look at |
|---|---|
| 14.7 kHz | `PC_LD` at U1 pin 2: a jump's low byte never goes in |
| 273 kHz | `D0`, U1 pin 11 |
| 254 or 307 kHz | `D1`, U1 pin 10 |
| 223 or 369 kHz | `D2`, U1 pin 9 |
| 225 Hz, and `A0` is 1.8432 MHz | This is ROM bank 31: the +2 toggle, U9 pin 3 |
| 225 Hz, or anything under 1 kHz | It never jumps. `PC_LD`, U4 pin 23. `S3` and `S4`, U4 pins 5 and 6. Then U3 pins 4, 7, 8 and 9: `D7`, `D4`, `D3` and `D2` |

## 2. The first letter

**Power off. Put in U5 ALUL, U6 ALUH and U11, the UART. U10, the RAM, stays out.** Look at the UART's cut corner before you press.
**Toggles +2 and +1 off, the other three on: ROM bank 28.** The cable on J2, and the terminal open. **No jumper on JP3.** The current is about 0.65 A, so raise the limit to 0.9 first.

**Right looks like this,** over and over, about 70 times a second:

```
UUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUU

VMH11 test ROM
2 Good so far, with no RAM
3 No RAM. Right for step 2. If U10 is in: pins 22 24 29 30
```

**That is ten chips, talking.** A `U` is `01010101`, so on a scope `SOUT`, J2 pin 5, is a square wave of 57.6 kHz: 4.9 thousandths of a second of it
at the start of each round. If the wave is there and the terminal is blank, the fault is after the UART: J2, the cable, the terminal's port or its
speed.

**When it is not right,** there are two things to read, and they say the same:

1. **The terminal.** A test that fails sends one letter, for ever.
2. **`PC8` to `PC13`, with a probe,** which needs no UART. A test that fails stays in a loop of a few bytes, so these six stand still,
   and the number they make is the part that failed. `PC4` to `PC7` say which test.

| `PC13`-`PC8` | Page | It is |
|---|---|---|
| 000010 | `$02` | **A jump or the ALU.** U5 or U6 |
| 010010 | `$12` | **The UART.** U11 |
| 100010 | `$22` | **One of three new lines:** `S1` at U2, `S0` at U5 and U6, `A3` at U11 |
| 000011 | `$03` | The RAM. U10 |
| 000100 | `$04` | Step 4: an instruction |
| 000101 | `$05` | Step 5: the serial line |
| 000111 | `$07` | Nothing is wrong: it waits for a key |
| They move | | It is running, or lost |

`PC13` to `PC8` are U2 pins 17, 18, 19, 20, 21, 22. `PC7` to `PC4` are U1 pins 21, 20, 19, 18.

**The letters.** Those on page `$12` mean that the program ran, and that one thing it tried of the UART was wrong.

| Letter | Page, and `PC7`-`PC4` | Look at |
|---|---|---|
| `J` | `$02`, 0 | A jump that should go doesn't. `T`: U6 pin 19 to U4 pin 11. Then `ZL`: U5 pin 23 to U6 pin 2. Then `F0`, `F1`, `F2` at U6 pins 7, 6, 3, and `D0` at U5 pin 8 |
| `Z` | `$02`, 1 | Zero, or not: `/A_OE` at U5 pin 2, and `ZL`, U5 pin 23 to U6 pin 2 |
| `N` | `$02`, 2 | The sign: `D7` at U6 pins 4 and 16, and `F0` at U6 pin 7 |
| `C` | `$02`, 3 | A jump on the carry: `CY`, U6 pin 15 to U5 pin 13. `C1` or `CY` joined to its neighbour on U5 or U6 |
| `F` | `$02`, 4 | XOR, AND, OR: `F0`, `F1`, `F2` at U5 pins 10, 7, 5 and U6 pins 7, 6, 3. Then `S0`, U6 pin 10 |
| `A` | `$02`, 5 | An add: a carry that never comes, or is always there. `C4`, U5 pin 19 to U6 pin 11. Then `C1` to `C3` on U5 pins 22, 18, 15, and `C5` to `C7` on U6 pins 22, 18, 14: those six go nowhere else, so only something that touches them does it |
| `Y` | `$02`, 6 | The carry that is kept: `CY`, U6 pin 15 to U5 pin 13 |
| `S` | `$02`, 7 | Shift right, which passes a bit from chip to chip: `D4` at U5 pin 3, `C4` at U6 pin 11 |
| `0` to `7` | `$02`, 8 to F | That data line at the ALU chip which has it: `D0` to `D3` at U5 pins 8, 9, 6, 4 and 17, 16, 20, 21. `D4` to `D7` at U6 pins 9, 8, 5, 4 and 20, 17, 21, 16. **`0`, and all eight could be it:** `/A_OE`, U4 pin 20 to U6 pin 23; `F0` and `F1` at U5 pins 10 and 7 |
| `H` | `$22`, 0 | A short jump leaves its page: `S1` at U2 pin 5 |
| `I` | `$22`, 1 | `LDA` is an `INC`: `S0` at U5 pin 14 or U6 pin 10. Then `F2` at U5 pin 5 |
| `W` | `$22`, 2 | The UART answers where the expansion header should: `A3` at U11 pin 15 |
| `R` | `$12`, 0 | Nothing can be read from the UART: `/RD`, U11 pin 24. Or `/CS2`, pin 16, is high: **is there a jumper on JP3?** Or it isn't in. No letter comes if it is one of the last two |
| `L` | `$12`, 1 | One register for another: `A0`, `A1`, `A2` at U11 pins 31, 30, 29 |
| `T` | `$12`, 2 | It never says that it has sent: its clock, U11 pin 18, through R6. No letter comes, of course |
| `b` `d` `h` `e` `g` `i` `8` `k` | `$12`, 3 to A | `D0` to `D7` at the UART, U11 pins 2 to 9. The letter itself comes with that bit wrong, or as a mess: the page is what to trust |

**When there is no letter and nothing stands still,** the first `U` wasn't sent, or the program is lost. It says nothing about which wire, but it can only be
one of the three chips that have just gone in, or a joint of theirs: everything else was proved in step 1. On U5's and U6's own legs, and on the underside for U11, probe:

| | Line | On | Right |
|---|---|---|---|
| 1 | `CLKD` | U5 pin 1, U6 pin 1 | It moves |
| 2 | `RESET`, `/CS2`, the UART's clock | U11 pins 39, 16, 18 | Low; low; 7.3728 MHz |
| 3 | `IO`, `A3`, `/WR`, `/RD` | U11 pins 14, 15, 20, 24 | They move |
| 4 | `D0` to `D7` | U5 pins 8, 9, 6, 4, 3. U6 pins 9, 8, 5, 4. U11 pins 2 to 9 | They move, on every leg |
| 5 | `A0`, `A1`, `A2` | U11 pins 31, 30, 29 | They move |
| 6 | `F0`, `F1`, `F2` | U5 pins 10, 7, 5. U6 pins 7, 6, 3 | They move |
| 7 | `S0`, `/A_OE`, `A_LD` | U5 pins 14, 2, 11. U6 pins 10, 23, 13 | They move |
| 8 | `ZL`, `C4`, `CY`, `T` | U5 pins 23, 19, 13. U6 pins 2, 11, 15, 19. U4 pin 11 | They move, and are the same on both ends |
| 9 | `SOUT` | U11 pin 13, then J2 pin 5 | It moves |

A leg that stands still where the same wire moves on another chip is the fault. **If all of U11's joints are right, press U11 down with a finger.** Then take it out, look at the springs, and put it back.

## 3, 4 and 5. Everything

**Power off. Put in U10, the RAM.** The same toggles. The current is about 0.7 A: leave the limit at 0.9.

**Right,** 1.7 seconds after RESET:

```
UUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUUU

VMH11 test ROM
2 Good so far, with no RAM
3 RAM: lines and cells good
3 RAM .... good.
4 The machine good.
5 The serial line good.
All good

r RAM  m machine  s serial  a all, for ever
k keys  f flow control  u U for ever  h header
p the card's pins  c card  w write to it

>
```

It stops at the first fault, with a line that says what and where. After a line that begins with `3 RAM: D`, `A` or `cell`, or `3 INC`, only RESET starts it again. After any other, a key brings the menu.

| It says | Look at |
|---|---|
| `3 No RAM. Right for step 2. If U10 is in: pins 22 24 29 30` | U10: is it in, the right way round, no leg bent? Pin 22 is `IO`, 24 is `/RD`, 29 is `/WR`, 30 is +5V |
| `3 RAM: D3 bad. U10 pin 17` | That joint. The other end of `D3` is good: step 2 used it |
| `3 RAM: A9 stuck. U10 pin 26, U8 pin 17` | Those two joints, and the wire between them. Did 1c see `A9` on U10's own pin? |
| `3 RAM: A9 joined to A8. ...` | A bridge between the two |
| All of `A8` to `A15`, or all eight of `A0` to `A7` | Not eight wires, but the one line they share: `MARH_LD`, `MARL_LD`, `CARRY`, or `CLKD` at that chip |
| `3 RAM: cell FE.. bad` | The lines are good, and one byte is not: a bad RAM chip |
| `3 INC or DEC is wrong. S0: U5 pin 14, U6 pin 10` | `S0` doesn't get into one of the two, so an `INC` there is a `LDA` |
| `3 RAM: $5A3C holds $41, not $43` | A bad RAM chip, or a RAM or a machine that is [too slow](#a-machine-that-is-only-just-too-slow) |
| `4 The ALU, U5 or U6: ADD` | Every function was tried with 8,192 pairs of numbers. Step 2 has shown that the wires are good: so the chip, its fuses, or its speed |
| `4 The machine: LMPD. U3, U4` | First two lines that must be quiet: `INTR`, U3 pin 2, low, and `/IRQ`, U3 pin 13, high. If one of them asks all the time, no `LMPD JNZ` goes. Then U3 and U4 |
| `4 The machine: NXD. U3, U4`, or `NXA` | First `/MARH_LD` at U7 pin 13: only these two need it there. Then U3 and U4 |
| `4 The machine: DISP. U3, U4` | First `D4` at U2 pin 7: it goes straight to PCH, and only for this. Then U3 and U4 |
| `4 The machine: ...`, anything else | The kind of instruction, and the chips that make it. A fuse in one of them, or speed |
| `5 The serial line: nothing comes back` | U11 pin 17 to pin 10, `/BAUDOUT` to `RCLK`: the UART can't hear without it. This is its own loop inside the chip: neither the cable nor J2 is in it |
| `5 The serial line: the FIFOs` | It is not a TL16C550C, or it is a bad one. A plain 16450 has none |
| `Note: /CTS is high...` | Not a fault yet: JP2 is fitted and the cable is not holding it low. Is the terminal open, with RTS/CTS on? Or R7 |
| `Note: /DCD is low...` | The SD card would not be heard. J3 pin 3 should be high at rest: RN1, U11 pin 42. Or a card module that holds the line low when nobody asks it |
| `Note: /DSR or /RI is low...` | Nothing here minds it, unless it is `/OUT1`, the card's clock, joined to `/DSR`: U11 pins 38 and 41 |

**Then by hand:**

| | Key | Right |
|---|---|---|
| ☐ | `k`, and type | Each letter comes back with its code: `A41`. Esc ends. **Nothing comes back:** `SIN`, U11 pin 11, J2 pin 4 |
| ☐ | `f`, and paste a page of text | All of it, and no `#`. **`#`: a letter was lost.** `/RTS`: U11 pin 36, JP2, or the terminal's flow control is off |
| ☐ | `a`, and leave it overnight | `Pass 19000, faults 00000`, or so. Any key stops it |

A round of `a` takes about 1.5 seconds. Each has some thousands of adds in it, many of them with a carry through all eight bits. That is the longest path in the machine, so
this is also the test of its speed. Feel the chips: warm is right, too hot to keep a finger on is not.

**Now every toggle off, and RESET.** There is [B8Script](https://github.com/robbbates/B8Script)'s `>`, and the machine is yours. This is a test as well: until now +16, +8 and +4 have always been on.

| | See | Look at |
|---|---|---|
| ☐ | `>` | |
| | Nothing, or a clean screen without it | One of those three is always high, so this is another ROM bank: U9 pins 1, 30 and 2. Is one of them joined to pin 31 or 32, which are +5V? |

## 6. The SD card

J3 comes now, with a module for 5 V: [`sd-card.md`](sd-card.md#wiring-a-module-to-j3) says what to buy. **Power off to plug it in, and look twice that GND and
VCC are the right way round.**

**First with no module at all,** a meter on J3, black lead on pin 1:

| | | Right |
|---|---|---|
| ☐ | Pin 2 | 5 V |
| ☐ | `p` | `4 5 6 all high. 3 MISO reads high`, and they are |
| ☐ | Any key | `4 MOSI low, 5 6 high`, then `5 SCK low, 4 6 high`, then `6 CS low, 4 5 high`. **Each time the one pin that the screen names is low, and the other two are not** |
| ☐ | Join pin 3 to pin 1 with a wire, and a key | `3 MISO reads low` |

**Then the module, and a card in it.** `c` starts the card and shows every answer, and writes nothing:

```
0: 01
8: 01 00 00 01 AA
41: 00 after $04 tries
58: 00 C0 FF 80 00
Sector 0: 42 31 00 00 00 00 00 00 00 00 00 00 00 00 00 00
As the other ROMs do it: good, and it is ours
```

| Line | Right | If not |
|---|---|---|
| `0:` | `01`: it is awake | `FF`: nobody answers. The module's power, CS, or the card is not in. Try `c` again: some cards are said to want this command twice, and the ROMs send it once |
| `8:` | `01`, and the last two `01` and the byte that was sent | `05`: a card of the first kind, too old |
| `41:` | `00`, after some tries | The count is up to 255, about a second. A card that is slower than that will not start in any ROM |
| `58:` | The second byte is `C0`: it counts in sectors | `80`: 2 GB or less. The other ROMs say `Old card` |
| `Sector 0:` | 16 bytes of it. `42 31` at the start is a card of ours | All zeros, or `EB` or `33` first: a card from a PC. **Nothing here will write to it** |
| The last line | `good, and it is ours` | `not ours: format it`, with `tools/card.py` on a PC, or with `FORMAT.BAS` from BASIC |

**`w` writes, and it asks first.** It takes only a card that is ours, only one sector, and only sectors 16 to 255, which no ROM uses. It
reads the sector back and compares.

**The list from [`sd-card.md`](sd-card.md#untested-and-what-to-check-first-on-the-bench), and which of these shows each:**

| | | How |
|---|---|---|
| ☐ | 1. The pins at rest | `p` |
| ☐ | 2. The clock | A scope on J3 pin 5 while `c` runs: 205 kHz, low for 0.7 µs in each 4.9 |
| ☐ | 3. `No card` with the slot empty | `c`. If it says anything else, the module's data line floats: does `p` read high with the slot empty? |
| ☐ | 4. Command 0 | `c`, the first line. Pull the card out, put it back, and do it ten times |
| ☐ | 5, 6, 7. Select stays low, the clock rests high, command 8's check byte | If the first line is right and a later one is `FF`, these are the first three things to change in `sd.asm` |
| ☐ | 8. How long it takes to start | `c`: the number of tries |
| ☐ | 9. Power | A meter on J3 pin 2 while `w` writes: 4.75 V or more |
| ☐ | 10. A card put in while it runs | Do it at the menu, five times. If the `U`s come, the 5 V dipped and it was reset |
| ☐ | 11. The pins with flow control on | `f` shows flow control, and `c` afterwards the card. Then in B8Script: save, load, and paste |
| ☐ | 12. Command 58 after every sector | Only Zork does it. ROM bank 16: if it says `Card?` again and again, this is it |

## 7. The expansion header

J4 comes last, when `a` has run a night without a fault. What you plug in there is on the machine's own bus, with nothing between: a board that doesn't let go of it stops everything.

**Power off, plug it in. JP3, WIDE IO, stays off:** it is for GALs that make the window 32 addresses wide, and with these it turns the UART off. The header's eight addresses are `$FEF0` to `$FEF7`: a chip there is selected by `IO` with `A3` low.

| | Do | Right |
|---|---|---|
| ☐ | Power on, toggles +16, +8 and +4 | `All good`, as before. On its way there it reads `$FEF7` once, to see that the UART is silent there, and writes to none of the eight |
| ☐ | `a`, for some minutes | No faults |
| ☐ | `h` | `FEF0:`, and what is read at each of the eight addresses. **With nothing on J4 nobody answers, and the numbers mean nothing.** With a chip there, they are what its datasheet says that its registers wake up with |

**If the machine is dead with the board on J4 and well without it,** the board holds on to the bus. How it does it shows:

| On the terminal | The board talks | Look at |
|---|---|---|
| Nothing, and in ROM bank 30 the data lines are wrong | All the time | Its output enable: `/RD`, J4 pin 16. Its power: is it on at all? |
| `U`s without end, or `b` for ever | Whenever `/RD` is low, or at the UART's addresses too | Its select. `IO`, J4 pin 14, has to be high for it to talk, and `A3`, J4 pin 10, low |
| Nothing, and `PC13` to `PC8` are 010010 | Not at all: JP3 is fitted | JP3 |
| All is well, but `a` counts faults | Now and then | Its wires: how long are they? A scope on `CLKD` with it on and off |

Two outputs that fight get hot. Don't leave it like that while you think.

## 8. The everyday flash

**Program U9 once more, with [`flash.bin`](../banks/shared/flash.bin).** Power off, pull it with the PLCC puller, and erase, program and verify as before. Look at the cut corner when it goes back.

It is the same but for its last four ROM banks. The free runs are gone, for they have done what they are for, and the test ROM has moved to **ROM bank 31: all five toggles on.**

| | Do | Right |
|---|---|---|
| ☐ | All five toggles on | `All good` |
| ☐ | Every toggle off | `>` |

Keep `power-up.bin`, or a second flash chip with it. If the board ever stops and the test ROM says nothing, step 1 is where to begin.

## If you see this, look there

Every step above has its own list. This is the short way in.

| What you see | What it is | Go to |
|---|---|---|
| Nothing at all, and the LED is off | Power | [Step 0](#0-no-chips) |
| Over 1 A, or a chip too hot to touch | **Switch off.** A chip the wrong way round, a GAL in the wrong socket, or two outputs that fight | The labels, then step 0's pairs of pins |
| Everything in step 1 is wrong at once | `CLKD`, then `/RST`, then a GAL in the wrong socket, then a bent leg at U3 or U4: those two make every line that the others wait for | [1a](#1a-rom-bank-31-all-five-toggles-on-five-chips) |
| `PC0` to `PC7` right, and the rest stands still | `PCC` | 1a |
| One data line stands still in ROM bank 30 | It is stuck, or cut at U9 | [1b](#1b-rom-bank-30-1-off-the-same-five-chips) |
| Two lines do the same thing | They are joined | A meter, with the power off |
| Right in ROM banks 31 and 30, and `PC13` stands still in 29 | A jump went wrong, and the page is the name of the line | [1d](#1d-rom-bank-29-2-off-the-same-seven-chips) |
| Step 1 is right and the terminal is blank | Is `SOUT`, J2 pin 5, a wave of 57.6 kHz? If it is: J2, the cable, the port | [Step 2](#2-the-first-letter) |
| Blank, and `SOUT` stands still | Where do `PC8` to `PC13` stand? | Step 2's two tables |
| Blank, and they say 010010 | The UART never answers. **A jumper on JP3 does that** | Step 2 |
| Another ROM's text, or a mess, in place of the `U`s | **The toggles:** U9 pins 29 and 3 low, and 2, 30 and 1 high | Step 0 |
| Letters, but a mess from the first one | The speed: 115,200 at the terminal, and 7.3728 MHz on R6 | |
| `U`s, and then a mess, round and round | A data line, or `F0`, `F1`, `F2`, `S0` or `C4`, at U5, U6 or U11 | Step 2's last table |
| One letter for ever | It is the name of the fault | Step 2's letters |
| The same words over and over, with `3 No RAM` | Step 2 is right. If U10 is in: its pins 22, 24, 29, 30 | [Step 3](#3-4-and-5-everything) |
| Words, and then it stops | It says what | Step 3's table |
| It changes when you press on U9 or U11 | A leg that doesn't touch its spring | [The two PLCCs](#the-two-plccs) |
| `All good`, and no key does anything | `SIN`, U11 pin 11; or `/RTS`, U11 pin 36, never lets the terminal send | Step 3 |
| `All good`, and a paste loses letters | `/RTS`, JP2, or the terminal's flow control | Step 3 |
| `All good`, and another ROM bank doesn't start | A toggle's line that is always high: `All good` has +16, +8 and +4 on, and can't tell. U9 pins 1, 30 and 2, one at a time | Step 0 |
| `All good` until something is on J4 | That | [Step 7](#7-the-expansion-header) |
| It works, and then it doesn't | Warm? | [Just too slow](#a-machine-that-is-only-just-too-slow) |
| It starts again by itself | The 5 V dips, or RESET bounces | A scope on U3 pin 3 |

## A machine that is only just too slow

**The simulator has no delays, so nothing here has been tried.** This is worked out.

The longest path is **an add:** PC changes, the flash finds the byte, and the sum goes through four carries into A. Or MAR changes, and RAM finds it. By the datasheets that is 107.5
ns of the 135.6 that a step has. The next longest leaves 47 ns: [Timing](hardware.md#timing).

**What it looks like:**

- It **comes and goes.** A broken wire does the same thing each time, and stops at the same place each time. This one does not.
- It is an **add that is wrong in the high bits,** where the carry comes last: `4 The ALU, U5 or U6: ADD`, or step 2's `A`, or `a` counting a fault now and
  then. The logic functions, which have no carries, stay good.
- **Warm is worse,** and so is a low 5 V. CMOS gets slower with both. So it is good for a minute after power on, and then not. A hair dryer on U5, U6 and U9 brings it on.

**How to tell for certain: a slower oscillator.** Power off, and put a **3.6864 MHz** can into X1's socket, with the terminal at 57,600 baud. Every step
is twice as long, and every frequency in this guide is half. If the faults are gone, it was speed. If they are the same, it is not, and it is a joint or a chip. Buy one with the parts: it is
the cheapest instrument on the bench.

**Then which chip:**

| | |
|---|---|
| Are U5 and U6 the fast ones? | With a -15 in both, an add takes 133 ns. That leaves 2.6 for all the board's wires: the likeliest of all |
| Is U9 a -70? | That is 15 ns more, of the 28 that there are |
| Is the 5 V 5.0, at U5's own pins, while it runs? | Under 4.75 nobody promises anything |
| `3 RAM: $.... holds` and never `ADD` | Not this path: the RAM is slower than -55, or `/WR` is too short. A scope on U10 pin 29: low for 60 ns or more. An oscillator that is not even, high for longer than it is low, does that |

## What nothing here finds

Of the 1,474 ways to break the board, the ladder finds 1,406, and for 1,262 of those the first place that this guide sends you to is the right one.
For 121 it says only which chips. For 23 it sends you to the wrong place first. That is counted with nothing done in step 0 but the clock, which leaves out its meter: that finds all 355 pairs of joined pins by itself.

**The 23:**

- **Eleven are one leg that is cut on its way in, at a chip that seemed good in step 1:** `D7` at U3 pin 4, `S3` and `T` at U4 pins 5 and 11, `D1` and `/RD` at U1 pins 10 and 13, `S1`, `/RD` and `D4` at U2 pins 5, 6 and 7, `D1` at U7 pin 10. The
  machine is lost, and something else shows it. **So if a wire is good, and so are the chips that have just gone in, probe the legs of the chips from step 1 next,** U3 and U4 first.
- Ten are pins joined, and step 0 finds those too. Two are two GALs swapped, where it isn't the chip in the way that shows it.

**The 68 that nothing finds,** with everything saying `All good`:

| What | Does it matter? | What finds it |
|---|---|---|
| `INTR`, `/IRQ`: stuck, cut, or joined to a neighbour | `INTR` low for ever, or `/IRQ` high: only to a program that uses interrupts, which then never hears one. The other way the test ROM finds it: `4 The machine: LMPD`. A leg that floats can do either | Step 0: 10k from U3 pin 13 to +5V, and U3 pin 2 to U11 pin 33 |
| `/RST` at U4 pin 8, cut and reading high | Hardly: a reset could then, once in a very long time, spoil a byte of RAM. Reading low, step 1d finds it: `/WR` never moves | Step 0: `/RST` on U4 pin 8 |
| `/DTR`, `/OUT1`, `/OUT2`: stuck, cut, or joined to each other, to `/RTS` or to `INTR` | Only to the SD card | `p`, with a meter on J3 |
| `/DCD` high for ever, cut, or joined to `/RI`, `/DSR` or +5V | Only to the SD card: it is never heard | `p`: join J3 pin 3 to pin 1, and see if the screen says so |
| `C1` to `C3` and `C5` to `C7`: the leg cut | No. Those pins go nowhere: the chip reads its own output inside | |
| `RESET` low for ever, joined to ground, or its leg at U11 cut | Perhaps. The ROM sets every register that it uses, but a real UART is meant to be reset | Step 0: press the button, and J4 pin 20 goes high |
| `/CTS` low for ever, or that leg cut and reading low | Only when the terminal says stop | Hold a long listing with the terminal: it should stop |
| `/CS2` low for ever, or that leg cut and reading low | No: low is right. But a leg that floats may not stay low | Step 0: 10k from JP3 pin 1 to ground |
| `/DSR`, `/RI` high for ever, cut, or joined to each other | No. Nothing uses them | |
| `BANK4` and `BANK2` joined, U9 pins 1 and 2 | Yes. In all of these tests both are on, or both off | Step 0: one toggle at a time. Or ROM bank 16: Zork doesn't start |
| `/RD` at U1 pin 13, cut and reading low | It does no harm like that. But a leg that floats can also read high, and then the machine is lost at step 3 | Look at U1's legs |

And what no simulator can know: edges that ring, a supply that dips, a joint that opens when the board is warm, a leg that touches its spring only on some days, how much a floating input really
picks up, and whether a real card minds any of the things above.

**A chip that is turned round isn't in those numbers.** This is worked out: a DIP that is back to front has its power the wrong way round, for ground and +5V are at opposite corners of all of them. It takes a great deal of current, and the supply's limit or F1 stops it. The board should come to no harm. The chip probably does.

## How the ROMs work

**The free runs** are three small ROMs of their own. [`freerun.asm`](../banks/workshop/test/freerun.asm) is one byte, 16,384 times: `$5A`, which reads RAM, tells nobody, and moves MAR on.
[`freerun2.asm`](../banks/workshop/test/freerun2.asm) is the eight instructions `$08` to `$0F`, each of which fetches a number for the ALU, over and over. With no ALU chips nobody takes that number, so it
may be anything, and which of the eight it is goes by the ROM's address. [`freerun3.asm`](../banks/workshop/test/freerun3.asm) is a loop with two halves, at `$1555` and `$2AAA`, so that in each jump
every bit of PC changes. Everywhere that a jump with one wrong bit can land there is a trap.

### Why there are three free runs

One is enough to see that the machine is alive. But it can only show what it uses:

| | The first | So this isn't seen |
|---|---|---|
| The data bus | Every byte is the same | A data line that is stuck or cut at the level it has anyway. Two that are joined |
| The ROM's address | Any address gives the same byte | Each of the ROM's address pins, and the toggles' |
| PC | Only counts | A jump that goes wrong: every data pin of U1 and U2, `PC_LD`, `S1`, `P4`, `P5` |
| MAR | Only counts | The data pins of U7 and U8, and their load lines |
| CTL and SEQ | One instruction, two steps | Half of their outputs never move |

Without the other two, those faults come out at step 2, where three new chips have just gone in and most of them look the same: a blank terminal. With them, 239 of the 1,474
faults are seen in step 1, by these two. They need three ROM banks of the 32, and only until the board is good. So they are in `power-up.bin` and not in `flash.bin`.

### The test ROM

[`test.asm`](../banks/workshop/test/test.asm) is written to be read beside the board. What makes it unlike the other ROMs is what it can't use:

| It wants | But | So |
|---|---|---|
| A variable, or a register | A cell is RAM, and so is a register | Until RAM is proved there is only A, and where the program is |
| A routine | `CALL` keeps its way back in RAM | Until then everything is written out, by macros |
| A jump | `JMP` asks the ALU chips whether to go | `GO` is a `CALL` that never comes back. Its way back is stored in RAM that may not be there, and nobody reads it |
| A short jump | It needs one more line, `S1` at U2 | They are all long ones, until that has been tried |
| To wait for the UART | That reads the UART, and jumps on the answer | The first `U`s are sent blind: a count of instructions apart |
| A counter in the RAM test | | The UART's spare register, `SCR`, which holds any byte, and `IER`, which holds four bits |
| A string | It is in ROM, and only instructions can say what is in ROM | Before RAM: a store to the UART for each letter. After: a block store puts it in RAM, and a routine prints it |

**What each part leans on:**

| Part | It uses | Which chips | Proved by |
|---|---|---|---|
| 1a, 1b | One instruction, then eight | U1 U2 U3 U4 U9 | Your probe |
| 1c, 1d | No condition, and nothing read back | and U7 U8 | Your probe |
| 2: a letter | `LDA #`, `STA cell` to the UART, `GO` | and U5 U6 as a place to keep A, and U11 | 1 |
| 2: the jumps and the ALU | `JMP` and the seven jumps with a condition, all with `GO` behind them. The short jump. Then each ALU function once, seen with `JZ` | The same | The letter |
| 2: words | `LDA cell` from the UART | The same | The jumps |
| 3: lines | A pointer, a store, a load. The counter is in the UART | and U10 | 2 |
| 3: the 240 cells, `INC` and `DEC` | The same | | The lines |
| 3: 64K, and all after it | Cells, `CALL` and `RET`, block stores | All 11 | The cells |
| 4 | **Every one of the 244 instructions.** Each ALU function with every A and 16 other numbers, with and without a carry: 8,192 each, and all the answers summed. And MAR, counting from each page to the next | All 11 | 3 |
| 5 | The UART's loop, inside the chip | All 11 | 4 |
| 6 | `sd.asm`, as the other ROMs have it | And the module | 5 |

`tools/test_rom.js` holds this table against the ROM: it runs it an instruction at a time, and fails if a part touches a chip that it may not lean on, or if one of the 244 codes has not run when it says `All good`.

**The test of the address lines** writes 1 to 16 to the addresses that have one bit, and 0 to address 0, and then looks who has whose. A line that is stuck makes its address the same as address 0. Two that are joined make
two addresses the same. So it can say which, and it goes on to look at all sixteen before it stops.

**The test of all 64K** fills it with the low half of each byte's own address and reads it all, and then with the high half. Then both again with each bit the other way. So
every bit is seen as 0 and as 1, and a byte that landed at the wrong address is seen too. Page `$FE` is left out: the cells and the UART are there.

**Where the program stops is part of its answer.** Each `S_` label in the listing is a loop of its own on a page of its own kind: that is all there is to the page numbers above. A program that is lost
goes round the ROM, and starts again: `U`, and a mess, again and again.

**Breaking it.** `tools/bench.py` is the board, from the eight `.jed` files, with every leg of every chip as a wire of its own, and `tools/break.py` breaks one at a time and climbs the ladder. Two
things that real chips do untidily are done tidily there, twice each:

| | In the simulator | On the board |
|---|---|---|
| **A floating input** | 0 in one run, 1 in the next. The bus, when nobody drives it, keeps its last level | Either, and it can change with a finger near it. A CMOS input that floats may also draw current and get warm |
| **Two outputs that fight** | Low wins in one run, high in the next | A level in between, which two chips may read differently, and both get hot. Low often wins, but not always |

## The page to print

| | Step | Chips in | Toggles | Right | Mine |
|---|---|---|---|---|---|
| ☐ | GALs labelled, programmed, verified, read back. U5 and U6 are the fast ones | | | 8 | |
| ☐ | Flash programmed and verified | | | `$7C000`: `5A 5A 5A 5A` | |
| ☐ | **0** Ohms, +5V to GND: J4 pins 1 and 2 | None | | Over 1k | |
| ☐ | Every pin to its neighbour | None | | U9 31-32, U11 21-22, no others | |
| ☐ | JP3 has no jumper. JP3 pin 1 to GND | None | | 10k | |
| ☐ | 5 V at every power pin | None | | 4.75 to 5.25 | |
| ☐ | `/RST` U3.3 and `RESET` J4.20, with the button | None | | Opposite | |
| ☐ | Toggles one at a time: U9 pins 29, 3, 2, 30, 1 | None | Each | 0 V, 4.1 V | |
| ☐ | `CLK` U4.1, and R6 | X1 | | 7.3728 MHz | |
| ☐ | **1a** `CLKD` on pin 1 of seven GALs | + U1 U2 U3 U4 U9 | All five | 7.3728 MHz | |
| ☐ | `/ROM_OE` U4.22 | | | 3.6864 MHz | |
| ☐ | `PC0` U1.14, and with the button held | | | 1.8432 MHz, and still | |
| ☐ | `PC6` U1.20 | | | 28.8 kHz | |
| ☐ | `PC7` U1.21 | | | 14.4 kHz | |
| ☐ | **`PC13` U2.17** | | | **225 Hz** | |
| ☐ | **1b** `D0`-`D7`, U3 pins 11 to 4 | The same | All but +1 | All eight 1.8432 MHz | |
| ☐ | The same at the empty sockets | | | The same | |
| ☐ | `F2` `F1` `F0`, U3 pins 22, 15, 14 | | | 921.6, 460.8, 230.4 kHz | |
| ☐ | **1c** `PC13` again | + U7 U8 | All five | 225 Hz | |
| ☐ | `A0` U10.12 | | | 1.8432 MHz | |
| ☐ | `A7` U10.5, `A8` U10.27 | | | 14.4 kHz, 7,200 Hz | |
| ☐ | `A15` U10.31 | | | 56.25 Hz | |
| ☐ | **1d** `PC13` | The same | All but +2 | 294.9 kHz. Still: read `PC13`-`PC8` | |
| ☐ | `PC3`-`PC12`, `A2`-`A15` | | | All 294.9 kHz | |
| ☐ | U4 pins 14 to 23 | | | All move | |
| ☐ | **2** Terminal: 115,200, 8N1, RTS/CTS. JP2 on, JP1 off | + U5 U6 U11 | +16 +8 +4 | `U`s, and `2 Good so far, with no RAM` | |
| ☐ | `SOUT` J2.5 | | | Bursts of 57.6 kHz | |
| ☐ | **3-5** | + U10 | +16 +8 +4 | `All good`, after 1.7 s | |
| ☐ | `k` | | | A key comes back with its code | |
| ☐ | `f` and a paste | | | All of it, no `#` | |
| ☐ | `a`, overnight | | | Faults 00000. Passes: | |
| ☐ | Current, and 5 V at U5.24, while it runs | | | About 0.7 A, over 4.75 | |
| ☐ | **6** `p`, no module | | | One pin of J3 low at a time | |
| ☐ | `c`, slot empty | + the module | | `No card` | |
| ☐ | `c`, a card | | | `0: 01`, tries: | |
| ☐ | `w`, on a card of ours | | | `Written, read back, and the same` | |
| ☐ | **Every toggle off** | | None | `>`: B8Script | |
| ☐ | The other ROM banks: 1, 2, 3, 9, 10, 11, 16, 24 | | +1, +2, +2 +1, +8 +1, +8 +2, +8 +2 +1, +16, +16 +8 | Each starts | |
| ☐ | **7** `a` and `h`, with a board on J4 | + J4 | +16 +8 +4 | `All good`, no faults | |
| ☐ | **8** `flash.bin` in U9 | | All five | `All good` | |
