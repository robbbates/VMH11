# An Apple 1

ROM bank 11 makes VMH11 an Apple 1: a 65C02, a keyboard, a screen that types, and a monitor. Set the toggles for
bank 11 (+8, +2 and +1 on), press reset, and there is a `\`. Microsoft BASIC, [B8Script](https://github.com/robbbates/B8Script) and Microchess come off the SD card.

What the ROM holds is a 65C02, written in this machine's instructions, and the few things that were hardware on an
Apple 1. The 65C02 is [`65c02.asm`](../banks/shared/65c02.asm), which [the KIM-1](kim1.md) in ROM bank 12 has too. That one had the 6502 before it, and runs the same programs: [what the 65C02 adds](#what-a-65c02-adds) came some years later. The source is [`apple1.asm`](../banks/computers/apple1/apple1.asm), and it is written to be read. The 6502's own programs,
where they came from and their licences are in [`banks/computers/apple1/software/`](../banks/computers/apple1/software).

**None of this has been near the board or a real card.** It runs in `tools/model.c`, against a card that is strict
about how it is driven.

- [On one screen](#on-one-screen)
- [The monitor](#the-monitor), [the card](#the-card), [Microsoft BASIC](#microsoft-basic), [B8Script](#b8script), [Microchess](#microchess), [games](#games)
- [What is not as on an Apple 1](#what-is-not-as-on-an-apple-1)
- [For who writes 6502 code](#for-who-writes-6502-code): [what a 65C02 adds](#what-a-65c02-adds), memory, the screen, [the ROM's own calls](#the-roms-own-calls)
- [How long things take](#how-long-things-take)
- [How a 6502 is made](#how-a-6502-is-made): [one instruction, from its fetch to the next](#one-instruction-from-its-fetch-to-the-next), [a store](#a-store-has-to-borrow), [the flags](#the-flags), [sizes](#sizes)
- [The speed of each instruction](#the-speed-of-each-instruction), and [what the instruction set lacked](#what-the-instruction-set-lacked)
- [Building and testing](#building-and-testing), and [what was not tested](#what-was-not-tested)

## On one screen

The terminal: 115,200 baud, 8 bits, no parity, flow control on (RTS/CTS). What you type is before the arrow.

| Type | |
|---|---|
| reset | `\` : the monitor waits |
| `FF00.FF0F` Enter | the monitor's own first 16 bytes |
| `300: A9 C1 20 EF FF 4C 1F FF` Enter | puts a small program at `$0300` |
| `300R` Enter | runs it: it prints `A` |
| `C100R` Enter, then Enter at the `*` | lists the files of the Apple 1's folder and then B8Script's, three on a line |
| `C100R`, then `BASIC` | loads Microsoft BASIC and says `TYPE BD61R` |
| `BD61R`, then Enter twice | `MEMORY SIZE?` and `TERMINAL WIDTH?` want nothing. Then `OK` |
| `C100R`, `B8SCRIPT`, and `C100R`, `NAME.B8S` | loads B8Script and a program for it, in any order |
| `E000R` | runs the program |
| `C100R`, `CHESS`, then `1000R` | Microchess. `C` sets the board up, and `P` lets the machine move |
| `C100R`, `FARM`, then `300R` | an adventure. [More games](#games) |
| reset, then `0R` | back in BASIC, with the program still there |

A card with all of it on is made by

```
python3 tools/build_apple1.py card CARD.IMG
```

The files are also in [`banks/computers/apple1/software/files/`](../banks/computers/apple1/software/files), to put on a card that has others: [`sd-card.md`](sd-card.md) says how. Without a card reader, [FILES](files.md) in ROM bank 24 takes them over the serial line. Use YMODEM for that:
XMODEM would take a last byte of `$1A` off a program.

## The monitor

It does what WozMon's commands do. It is ours, written from a description of them and not from WozMon's listing.

| Type | |
|---|---|
| `300` | one byte: `0300: A9` |
| `300.31F` | a range, eight on a line |
| `.33F` | on from there |
| `300: A9 1 20` | puts bytes there. It shows what `$0300` held before |
| `: EF FF` | puts more, after the last ones |
| `300R` | shows the byte at `$0300`, and runs what is there |
| `300 310 320.327` | any number of them on a line, up to 127 characters |

Backspace or Delete takes a character back and shows `_`, as an Apple 1 did. Esc, or anything that is none of these, drops the line, and a new `\` says so.
So the old listings from magazines and web pages can be pasted as they are, at full speed: nothing is lost if the terminal minds flow control.

**The real WozMon.** Whoever has it can put its 256 bytes on the card as `WOZMON.A1`, after the four bytes `00 FF 00 FF`. At every reset the ROM looks for that
name and puts it over our monitor. If there is no card, or no such file, nothing is said.

## The card

`C100R` prints `*` and waits for a line. On an Apple 1 the cassette interface stood there, and it worked the same way.

| Type | |
|---|---|
| nothing | lists the files that are of use here: `.A1` and `.B8S` |
| `NAME` | loads `NAME.A1` to where it belongs, and says what to type to run it |
| `NAME.B8S` | loads a B8Script program |
| `300.3FF NAME` | saves those bytes as `NAME.A1`. `R` then runs it at its first byte |

An `.A1` file is two bytes of where it goes, two of where it starts, the low half first in both, and then its bytes. A name has 12 characters at the most, its ending
among them. The card is the one that the other ROMs use. The Apple 1 has [a folder of its own](sd-card.md#the-folders) there, and sees B8Script's too.

| It says | |
|---|---|
| `NO CARD` | None answered |
| `NOT FORMATTED` | There is no directory of ours on it. B8Script's Ctrl-K in ROM bank 0 makes one |
| `NO FILE` | There is none of that name |
| `CARD FULL` | |
| `CANNOT LOAD IT` | It is too long, or belongs where the card's code is, or in page `$FE` |
| `CARD ERROR` | The card stopped answering, or did not take what was written |
| `WHAT?` | The line made no sense |

## Microsoft BASIC

Version 1.1 for the 6502, from the source that Microsoft gave out under the MIT licence in 2025. The numbers have a fraction and nine digits.
These things are not as in others of its family:

- **`SAVE "NAME"` and `LOAD "NAME"`** use the card, and files called `NAME.A1`. The name has nine characters at the most. If the card can't do it, the card's message comes, and then `OK`.
- **Ctrl-C** stops a program, and `CONT` goes on. Another key that is pressed while a program runs is kept for the next `INPUT` or `GET`: only the last one, if there are several.
- **There is no search for the end of memory.** All of it is RAM, so a search would go through BASIC itself. A program has `$0301` to `$9DFF`: 39,679 bytes. At `MEMORY SIZE?` you can ask for less, in decimal.
  More than 40448 is not refused, and strings would then run over BASIC.
- Small letters come in as capitals. `@` drops the line. After a reset, `0R` gets back in.

## B8Script

[B8Script](https://github.com/robbbates/B8Script)'s own interpreter for the 6502: its checked base build, 2,044 bytes. An error stops the program with a letter and a place, such as `Z6535`.

- `E000R` runs the program that the card's code put at `$0500`. Typed again, it runs it again.
- `E003R` prints `>` and takes a program from the keyboard, or pasted. Backspace rubs out, and Ctrl-Z ends it and runs it.
- Ctrl-C stops a program. When one ends, the monitor is back.
- The screen codes are ANSI's, so games look as they do in ROM bank 0. Small letters stay small.

A program and its heap have `$0500` to `$BFFF`.

## Microchess

Peter Jennings's program of 1976, the first chess program that was sold for a microcomputer: 1,501 bytes, with a board that it draws after every key. The source is from [his own page](https://benlo.com/microchess/).

| Key | |
|---|---|
| `C` | Set up the board |
| `P` | The machine moves. It prints a dot for each move that it looks at |
| four digits and Enter | Your move, from and to: `6343` is the square in row 6, column 3, to row 4, column 3. The numbers are at the board's edges |
| `E` | Change sides, and the board turns round |
| `Q` | Back to the monitor |

So `C`, `P`, your move, `P`, your move, `P`. The three numbers under the board are the last move: the piece, from, and to. `FF FF FF` is the machine giving up.
It does not take *en passant* or turn a pawn into a queen. It castles only out of its opening book, says the original manual: then it moves the king two squares, and you move its rook. And it does not mind what you do: a move of yours that is not allowed is made all the same. To castle, move the king and then the rook.

**It thinks for about a minute a move,** and up to 107 seconds in the eight games that were timed: 0.90 of a real Apple 1's speed then, and some 3% more since the machine got `NXD`. The first moves are from its opening book and come at once. Two bytes make it faster, and it plays worse for it. Type them at the monitor, before `1000R`:

| Level | Type | Two moves that took 94 s |
|---|---|---|
| Blitz | `11FF: 0` | 6.5 s |
| Super blitz | `11FF: 0` and `10E8: FF` | 5.3 s |

## Games

Load each with `C100R` and its name. Then type:

| Name | | |
|---|---|---|
| `FARM` | `300R` | The Abandoned Farmhouse Adventure, by Jeff Tranter: find your grandson before it gets dark |
| `CASTLE` | `300R` | Skye's Castle Adventure, which comes after it |
| `PRISONER` | `300R` | The Prisoner Adventure: get out of the Village |
| `BUNKER` | `300R` | Daniel's Diefenbunker Adventure: locked in a museum of the Cold War |
| `YUM` | `300R` | Yum, by Jeff Tranter too: five dice, twelve rounds, up to three players, and any of them can be the computer |
| `WORPLE` | `300R` | Worple, by Jeff Jetton: a word of five letters in six guesses |
| `MANDEL65` | `280R` | Mandelbrot 65, by Fred Stark: a key starts it, and then it goes closer and closer |

In an adventure `HELP` lists the commands, a letter is enough for a direction, and `BACKUP 1` and `RESTORE 1` keep your place while the power is on. To begin again after the end, load it again.
[Whose they are, and what allows them](../banks/computers/apple1/software/README.md#the-seven-programs-by-other-people).

## What is not as on an Apple 1

- **Programs that keep something in page `$FE` can't run.** It is this machine's own: its registers and the UART are there. A real Apple 1 had no RAM there unless a card gave it some, so few do.
- **All of the rest is RAM,** 63.7K of it. An Apple 1 came with 4K or 8K.
- **The screen is the terminal's.** It has no 24 lines of 40, does not wait 1/60 of a second for each character, and small letters that a program prints stay small.
- **The keyboard and the screen are at `$D010` to `$D012` only for instructions that name them whole:** `LDA $D010`, `BIT $D012`, `STA $D012`, and so on with `LDX`, `LDY`, `CMP` and the rest. Through a pointer or an index that place is RAM, and for
  `INC`, `DEC`, `TSB`, `TRB` and the shifts too.
- **The PIA is not all there.** `$D011` says only whether a key waits, and `$D013` is 0. What a program stores in those two is dropped.
- **A CR goes out as CR LF,** for the terminal.
- **There is no interrupt.** `CLI` and `SEI` change the flag, and nothing else.
- **A reset keeps the RAM,** but `$C100` to `$C655` and page `$FF`, where the card's code and the monitor are put anew.
- **A code that is no instruction stops the program.** On an NMOS 6502 it did something strange, and a real 65C02 skips it. Here it prints, as `0300 1B`, where it is and what it is, and the monitor is back. Nine of them are [the ROM's own calls](#the-roms-own-calls). `WAI` and `STP` stop in the same way: they wait for an interrupt or a reset, and there is no interrupt here.
- **A branch on a flag that jumps to its own second byte goes astray.** Its offset is `$FF`, which on a 65C02 is the code of `BBS7`: so it is a trick that somebody could want. `BRA`, `BBR` and `BBS` do it right.

## For who writes 6502 code

It is a 65C02, the one that WDC still makes (W65C02S): 210 instructions, for 151 on the NMOS 6502.

### What a 65C02 adds

| New | |
|---|---|
| `BRA there` | a branch that is always taken |
| `PHX` `PHY` `PLX` `PLY` | X and Y to the stack and back |
| `STZ` zp, zp,X, nn, nn,X | store a zero. A stays as it is |
| `LDA (zp)` | a pointer without Y. Also `STA`, `ADC`, `SBC`, `AND`, `ORA`, `EOR` and `CMP` |
| `INC A` `DEC A` | |
| `TSB` `TRB` zp, nn | the bits that are on in A go on in the byte, or off. The zero flag is that of `A AND` the byte before it changes |
| `BIT` #n, zp,X, nn,X | `BIT #n` changes the zero flag and no other |
| `JMP (nn,X)` | through a table |
| `RMB0`-`RMB7` `SMB0`-`SMB7` zp | one bit of a byte in zero page off, or on |
| `BBR0`-`BBR7` `BBS0`-`BBS7` zp,there | a branch if that bit is off, or on |

| Not as on the NMOS 6502 | |
|---|---|
| `JMP ($12FF)` | takes its second byte from `$1300`. The old one took it from `$1200` |
| `ADC` and `SBC` in decimal mode | N and Z are those of the answer. `SBC` of digits above 9 gives other nonsense than the old one |
| `BRK` | puts decimal mode off, once it has pushed the flags as they were |

### Memory, the screen and the keyboard

| Address | |
|---|---|
| `$0000-$00FF` | Zero page. The monitor uses `$24` to `$2B` |
| `$0100-$01FF` | The stack |
| `$0200-$027F` | The monitor's line. Free while your program runs |
| `$0280-$C0FF` | Free |
| `$C100-$C655` | The card's code and its cells. Free if you do not need it: a reset puts it back |
| `$C656-$FDFF` | Free, but for `$D010` to `$D013` |
| `$FE00-$FEFF` | **Not yours** |
| `$FF00-$FFFF` | The monitor, and the vectors at its end |

| | |
|---|---|
| `LDA $D011` / `BPL` | wait for a key |
| `LDA $D010` | take it: its code with bit 7 on, small letters as capitals, Backspace and Delete as `$DF` |
| `JSR $FFEF` | print A (bit 7 does not matter). A, X and Y stay |
| `JSR $FFDC` | print A as two hex digits. `$FFE5` prints one |
| `JMP $FF1F` | back to the monitor. `$FF00` prints its `\` first |

### The ROM's own calls

These codes are no instructions, and a real 65C02 skips them. Here they are how 6502 code asks the ROM for what it can't do itself. X, Y and the flags stay as they are, but where it says so.

| Code | |
|---|---|
| `$03` | print A just as it is |
| `$13` | wait for a key. A = the key as it was typed |
| `$23` | A = a key that waits, or 0. The zero flag does not go with it |
| `$33` | start the card. For this and the next five, the carry is on afterwards if it went wrong |
| `$43` | get ready to read from sector A (high half), X (low half) |
| `$53` | A = the next byte. A sector runs on into the next |
| `$63` | get ready to write there |
| `$73` | A is the next byte |
| `$93` | finish the sector |
| `$A3` | from now on the sectors are those of the card's folder A: `$17` is the Apple 1's own, which it starts with, and `$00` B8Script's |

`$B3` to `$F3` are free. And a program can let the card's code do all of it: the start of [`card.asm`](../banks/computers/apple1/software/card.asm) says how, and BASIC's `SAVE` does it that way.

## How long things take

Counted in steps, at 7.3728 MHz. A real Apple 1 ran at 1.0227 MHz and lost 4 clocks in every 65 to its memory.

| | Here | A real Apple 1 |
|---|---|---|
| Power on or reset, no card, or `WOZMON.A1` on it: `\` | 0.10 s | |
| The same with a formatted card that has no `WOZMON.A1` | up to 0.7 s: all of the directory is looked at | |
| Load BASIC from the card | 1.1 s | |
| BASIC: 100 sines | 3.1 s | 2.9 s |
| 100 square roots | 5.6 s | 5.3 s |
| Rugg and Feldman's benchmark 7, from 1977 | 46.6 s | 47.0 s |
| B8Script: `SIEVE`, one turn | 87 s | 87 s |
| B8Script: `MANDEL` | 129 s | 128 s |
| Paste 15,872 characters into the monitor | 3.8 s | |

| All of a program | Steps for an instruction | Of a real Apple 1's speed |
|---|---|---|
| BASIC, 100 sines and 100 square roots | 28.0 | **0.93** |
| BASIC, Rugg and Feldman's benchmark 7 | 24.9 | **1.01** |
| B8Script: MANDEL, SIEVE and PI | 25.0 to 25.7 | **0.99** |
| Klaus Dormann's test, which is mostly `PHP`, `BVC` and `CMP` | 39.7 | 0.61 |

## How a 6502 is made

Four ideas hold it up.

**1. The 6502's memory is the machine's own RAM, address for address.** Nothing is moved or added. That is why page `$FE`, where the 240 cells and the UART are, can't be the 6502's.

**2. An instruction's code is the address of what does it.** `DISP` takes the byte that MAR points at and jumps to page (byte AND 31), low byte (byte), and `LMPD` points MAR there first. So `$A5` is done at `$05A5`, and there is no table to look in. The price is a ROM in 256 places,
32 bytes apart, each belonging to one code. What does not fit goes on elsewhere, and the assembler sees to that.

**3. MAR is left on the byte after the code.** That is the number in `LDA #$41`, which is then only `LDA M+`.

**4. What is rarely asked for is worked out only when it is asked for.** The 6502's flags are not a byte here.

### One instruction, from its fetch to the next

`LDA $12`, two bytes `A5 12` at `$0300`. `$0012` holds `$41`. The `LMPD` before it has just read `$A5` at `$0300`: it jumped to `$05A5`, and MAR is `$0301`.

| Address | Bytes | | Steps | |
|---|---|---|---|---|
| `05A5` | `4E 00` | `LML M+,#0` | 3 | MAR's low half = the byte at MAR, which is `$12`, and its high half = 0. MAR is `$0012` |
| `05A7` | `10` | `LDA M+` | 2 | A = the byte there: `$41` |
| `05A8` | `95` | `STA AA` | 2 | It goes to the cell that is the 6502's A |
| `05A9` | `96` | `STA ZR` | 2 | and to the zero flag: that is on if this byte is 0. It is not |
| `05AA` | `97` | `STA NR` | 2 | and to the negative flag: that is this byte's top bit |
| `05AB` | `08 02` | `LDA #2` | 2 | The instruction was two bytes long |
| `05AD` | `B0` | `ADDS PCL` | 3 | A and PCL = PCL + 2 = `$02`. MAR is left on the next cell, which is PCH |
| `05AE` | `45` | `LMPD JNC` | 4 | MAR's high half = the byte at MAR, PCH: `$03`. Its low half = A. MAR is `$0302`. And no carry: so jump to the place that the code at `$0302` names. MAR is `$0303` |
| | | | **20** | A real one took 3 clocks, and 20 steps are 2.6 of those |

Had the sum carried, the program would have gone into its next page. `LMPD JNC` then points MAR and does not jump, and the jump after it goes to put PCH right. So that test costs no steps.

Nearly half of it, 9 steps, is the way to the next instruction. An instruction of one byte has 6: `NXD PCL` adds one to PC, all 16 bits of it, points MAR there and jumps. Once in 256 bytes PC comes to a new page. `NXD` has no step left to jump
then, so it goes on with the instruction behind it, which does.

**Why not for `LDA $12` too?** `NXA` could fetch the `$12` and `NXD` end it: 6 steps and 6. `LDA M+`, which takes the byte that MAR is on anyway, and `LDA #2`, `ADDS PCL`, `LMPD JNC` are 2 and 9. **But an address of two bytes** has to be put away byte by byte, and each time MAR leaves the program. There `NXA`, `NXA`,
`NXD` save 4 steps: `STA $1234`, `LDA $1234,X` and the like go that way. So does a branch that is taken, for PC has to go to the offset anyway: it saves 3.

### A store has to borrow

To store A at an address, MAR has to have both halves of the address while A holds the byte. The low half can come from a cell. The high half can come only from A, from the ROM, or from the RAM byte that MAR points at. In zero page and
in the stack it is a number, so the ROM has it. For any other address it has to lie in RAM, in a page that the ROM can name, at the place that the low half names.

No page is the ROM's own but `$FE`, and there the cells are. So a byte of the 6502's page `$D0` is borrowed, for `STA $1234`:

1. keep the byte at `$D034` in a cell;
2. put `$12` there;
3. A = the 6502's A. MAR = `$D034`, then its high half = the byte there: MAR is `$1234`;
4. store A;
5. put the borrowed byte back.

That is 37 steps of the 59. With a page of the ROM's own there is nothing to keep and put back. Page `$D1` stays with the programs all the same, for it gains little. Who wants to see: `python3 tools/asm.py banks/computers/apple1/apple1.asm --set OWNPAGE` makes a ROM that keeps page `$D1`:

| | As it is | With a page of its own |
|---|---|---|
| `STA $1234` | 64 steps | 48 |
| `STA $1234,X` | 73 | 46 |
| `STA ($12),Y` | 77 | 52 |
| BASIC, 100 sines | 0.880 of a real one | 0.882 |
| B8Script, MANDEL | 0.952 | 0.964 |
| RAM that programs can't have | page `$FE` | pages `$FE` and `$D1` |

(Measured before `NXA` and `NXD`. They take 5 to 10 steps off the first two rows in both columns, and one off the third.)

### The flags

| | |
|---|---|
| Zero, negative | The last answer, in two cells. They are two only for `BIT`, `PLP` and `RTI`, after which a 6502 can have both on |
| Carry | A cell, upside down: 0 is on. This machine has a borrow after a subtraction where a 6502 has a carry, so there it is stored as it is |
| Overflow | Three bytes: the number that was added, the sum, and the carry before it. `BVC`, `BVS` and `PHP` work the flag out from them. Programs almost never ask |
| Decimal, interrupts | A cell each |

`PHP` puts the byte together, in 74 to 89 steps. `SBC` is an `ADC` of the byte upside down, as it is on the chip.

**The 16 registers** are the cells whose instructions are a byte and a step shorter. They went to what programs use most: PC, the flags, the 6502's A, X, Y and S, the address being put together, and the store's two. The source lists them with the reasons.

### Sizes

6,911 bytes of 16,384, with 9,473 free. The busy instructions stand whole in their places as before. What does not fit goes above `$2000`.

| | Bytes |
|---|---|
| Loads | 397 |
| Stores | 463 |
| `AND`, `ORA`, `EOR`, `BIT` | 736 |
| `ADC`, `SBC` | 546 |
| Decimal mode | 137 |
| Compares | 367 |
| Shifts | 410 |
| `INC`, `DEC` and theirs | 177 |
| Branches | 140 |
| Jumps, `BRK`, the stack, the flags, transfers | 478 |
| `STZ`, `TSB`, `TRB`, `RMB`, `SMB`, `BBR`, `BBS`, which are the 65C02's own | 638 |
| **The 65C02** | **4,489** |
| The keyboard and the screen | 177 |
| Codes that are no instruction, and printing them | 160 |
| The ROM's own calls, and the card a byte at a time | 437 |
| Starting the card | 134 |
| Starting up, with the 6502 code that is put into RAM: 1,329 bytes of it | 1,780 |
| **All** | **7,177** |

1,329 bytes in RAM cost 1,708 in the ROM because ROM can't be read as data: each byte is stored by an instruction, in rows of 21.

(The table is from before `LMPA` and `LMPD`. They took 225 bytes off, and `NXA` and `NXD` 205 more, one here and one there, most of them in loads, stores and sums.)

## The speed of each instruction

Steps, and beside them the speed against a real Apple 1, where 7.7 steps are one clock. Each was measured by itself (`python3 tools/test_apple1.py speed`).

| | `#n` | zp | zp,X | nn | nn,X | (zp),Y | (zp,X) | (zp) |
|---|---|---|---|---|---|---|---|---|
| `LDA`, `LDX`, `LDY` | 17: 0.90 | 20: 1.15 | 25: 1.23 | 27: 1.14 | 38: 0.81 | 38: 1.01 | 42: 1.10 | 33: 1.16 |
| `STA` |  | 20: 1.15 | 23: 1.34 | 59: 0.52 | 63: 0.61 | 76: 0.61 | 73: 0.63 | 70: 0.55 |
| `STZ` |  | 14: 1.65 | 19: 1.62 | 68: 0.45 | 73: 0.53 |  |  |  |
| `EOR`, `ORA` (`AND`: 1 more) | 19: 0.81 | 22: 1.05 | 27: 1.14 | 29: 1.06 | 40: 0.77 | 40: 0.96 | 44: 1.05 | 35: 1.10 |
| `BIT` | 16: 0.96 | 26: 0.89 | 31: 0.99 | 33: 0.93 | 44: 0.70 |  |  |  |
| `CMP` | 26: 0.59 | 29: 0.79 | 34: 0.90 | 36: 0.85 | 47: 0.65 | 47: 0.82 | 51: 0.90 | 42: 0.91 |
| `ADC` | 41: 0.37 | 44: 0.52 | 53: 0.58 | 54: 0.57 | 65: 0.47 | 66: 0.58 | 70: 0.66 | 61: 0.63 |
| `SBC` | 43: 0.36 | 46: 0.50 | 55: 0.56 | 56: 0.55 | 68: 0.45 | 68: 0.56 | 72: 0.64 | 62: 0.62 |
| `INC`, `DEC` |  | 19: 2.02 | 24: 1.92 | 21: 2.19 | 39: 1.38 |  |  |  |
| `ASL` |  | 34: 1.13 | 37: 1.25 | 88: 0.52 | 90: 0.60 |  |  |  |
| `LSR` |  | 37: 1.04 | 40: 1.15 | 90: 0.51 | 92: 0.58 |  |  |  |
| `ROL` |  | 38: 1.01 | 41: 1.12 | 92: 0.50 | 94: 0.57 |  |  |  |
| `ROR` |  | 39: 0.98 | 42: 1.10 | 92: 0.50 | 94: 0.57 |  |  |  |
| `TSB`, `TRB` |  | 31: 1.24, 37: 1.04 |  | 84: 0.55, 87: 0.53 |  |  |  |  |
| `SMB`, `RMB` |  | 17: 2.26, 25: 1.54 |  |  |  |  |  |  |

`STX nn` and `STY nn` are 69. `LDA (zp),Y` that comes to the next page is 70: 0.66. An instruction that ends in the next page is about 10 more.
One that names a whole address ending in `$00` to `$03` or `$10` to `$13` is a few more, because the ROM has to look whether it is the keyboard's.
What the NMOS 6502 had too is held against that one's clocks, for a real Apple 1 had that one. What is new is held against the 65C02's.

| | |
|---|---|
| `INX`, `INY`, `DEX`, `DEY`, `INC A`, `DEC A`, `TAX` and the like | 13 or 14: 1.18 or 1.10 |
| `CLC`, `SEC`, `NOP` | 8: 1.92, and 6: 2.56 |
| `ASL A`, `LSR A`, `ROL A`, `ROR A` | 21 to 26: 0.73 to 0.59 |
| A branch that is not taken | 13: 1.18 |
| A branch that is taken, and `BRA` | 21: 1.10, and 13: 1.77 |
| `BBR`, `BBS` | 18 or 19 if not taken, 31 or 32 if taken: 1.4 to 2.1 |
| `BVC`, `BVS` | 32 or 40 if there was no sum before, and nearly 60 if there was: 0.27 to 0.6. The flag has to be worked out |
| `JMP`, `JSR`, `RTS` | 24: 0.96 (33 to an address that ends in `$00`), 49: 0.94, 26: 1.77 |
| `JMP (nn)`, `JMP (nn,X)` | 39: 0.98, 47: 0.98 |
| `PHA`, `PLA`, and those of X and Y | 17: 1.36, 20: 1.54 |
| `PHP`, `PLP` | 74 to 89: about 0.29, 61: 0.50 |
| Decimal `ADC`, `SBC` | 84 to 90 more, and 41 to 51 more |

## What the instruction set lacked

Counted in four programs: BASIC, and B8Script's MANDEL, SIEVE and PI. An instruction takes 28 to 30 steps in them. The last column is reckoned from the counts, and nothing was built to try it.

| What is not there | How often it was wanted | What it costs now | It would save, of all steps |
|---|---|---|---|
| **The way to the next instruction in one:** PC = PC + n, MAR = PC, `DISP` | 77% to 79% of instructions | 8 or 10 steps, in two or three instructions, and it needs A | 9%, if it were 6 for all of them |
| **An answer to two cells at once,** or a flag that keeps itself | 49% to 54%: whatever sets zero and negative | 2 steps | 3.5% |
| **The carry to a cell and back** | 17% to 25% keep it, and as many ask for it | 4 steps to keep it | 2.5% to 3.5% |
| **MAR = a pair of cells, with A left alone** | 0.6% to 2%: every store outside zero page and the stack | 37 steps in place of about 8 | 0.6% to 2% |
| **A second pointer.** The first byte of an address has to be put away, and that moves MAR off the second | 1.3% to 7%: `LDA nn,X`, `STA nn` and the like | 9 steps to point MAR there again | 0.4% to 2% |
| **Reading ROM as data** | once, at a reset | 379 bytes: 1,708 in place of 1,329 | |

The first is the one that mattered, and it came in two pieces. `LMPD` was the last two of the three in one. `NXD` is all three, for n = 1. (When this was counted the way took 9 or 11 steps. It is 6 or 9 now.) **`NXA` is the fifth row,** without a second pointer: it goes back to the program by itself.

What it had from the start that carried this: `DISP`, `LMP`, `LMPD`, `LML x,#p`, `ADDS` that leaves MAR on the next cell, and `INC` that leaves the carry alone.

## On the simulator page

[`simulator/index.html`](../simulator/index.html) runs this ROM at the machine's own speed, in ROM bank 11: the +8, +2 and +1 toggles. BASIC, B8Script and Microchess are on its card from the start.
Its list types what a person would type at the monitor: BASIC, a sine wave in BASIC, a program of eight bytes in the monitor, and eight of B8Script's programs. An old listing can be pasted.
An `.A1` or `.B8S` file that is opened, or dropped on the screen, goes on the card. `tools/test_simulator.py` holds the page's machine against the model with this ROM too.

## Building and testing

```
sh tools/build_roms.sh                                       the ROM, and into banks/shared/flash.bin as ROM bank 11
python3 tools/build_apple1.py basic                          banks/computers/apple1/software/files/BASIC.A1
python3 tools/build_apple1.py b8s --clone ../B8Script        banks/computers/apple1/software/files/B8SCRIPT.A1
python3 tools/build_apple1.py chess                          banks/computers/apple1/software/files/CHESS.A1
python3 tools/test_apple1.py --clone ../B8Script             every test, in half a minute
python3 tools/test_apple1.py speed                           the speed of each instruction, from the last run
```

In every test a second 65C02, written in C from WDC's data sheet, does the same program beside the ROM's, and the two are compared **after every instruction**: registers, flags, what was stored, and now and then all of memory.

| Test | |
|---|---|
| `functional` | Klaus Dormann's test: 30.6 million instructions |
| `extended` | Klaus Dormann's test of what a 65C02 adds, for WDC's: 22 million instructions. **A part is left out:** it tries the codes that are no instruction and takes them for skips. Here they stop |
| `decimal` | Bruce Clark's: every two bytes in decimal mode, with all four flags as a 65C02 has them |
| `fuzz1` to `fuzz4` | 12 million instructions at random, of all 210, with awkward numbers and addresses |
| `monitor`, `keyboard`, `stray`, `reset` | Every command; all 126 keys; every code that is no instruction; the RAM kept |
| `paste` | 15,872 characters at 115,200 baud, and up to 7 more after the terminal is told to stop: none lost |
| `files`, `wozmon`, `bad_cards` | Load, list, save. A card that is not there, blank, somebody else's, full, that refuses, and that is changed for another |
| `basic` | 16 programs with decimal numbers. Of 129 numbers 120 are Python's to the last digit, and 9 are one or two out in it. Errors, `INPUT`, `GET`, Ctrl-C, `CONT`, `LOAD`, `SAVE`, and a listing pasted |
| `b8s`, `b8s_card` | B8Script's own suite, all 268 programs. Loading, typing and pasting one |
| `chess` | Microchess opens, takes a move, answers it, changes sides and ends. (Once, by hand: eight games against moves at random. An independent chess library found all 80 of its moves legal, and it won three by checkmate) |
| `yours` | WozMon and Integer BASIC, if they are in `banks/computers/apple1/software/ext/` |

To see that the bench notices, 13 faults were put into the 65C02's new parts, one at a time, such as a wrong bit for `RMB7`. The random test saw every one. Before that, 300 bits of the ROM were turned over, one at a time, when the NMOS 6502 was first complete. It noticed 293. Five of the others change nothing that can be seen, and two only a longer run or the keyboard's test finds.

### What was not tested

- The board, a real card, a real terminal. All of it has run in the model only.
- **WozMon and Integer BASIC themselves.** Neither was here. A stand-in for `WOZMON.A1` was loaded and ran.
- The reference is by the same hand as the ROM. The public tests are what it was held against.
- Of old Apple 1 programs from elsewhere only BASIC and Microchess have been run. The [games](#games) are new ones.
