# ROM bank 13: a PDP-8, and OS/8

The machine becomes a PDP-8 with all the memory that one could have: 32K words of 12 bits. It has DEC's extended arithmetic, a terminal, and two RK05 disk drives on the SD
card. It starts **OS/8**, DEC's system of the 1970s, with BASIC, FORTRAN IV, an assembler and two editors, and with chess and a screen editor by others. **OS/8 is in this repository, and on the page.**

The PDP-8 came in 1965 and was the first small computer that sold by the ten thousand. It has eight instructions and one register. CP/M and MS-DOS look the way they do because
people had used DEC's systems: `DIR`, a name with an ending, and a device with a colon come from there.

The source is [`pdp8.asm`](../banks/computers/pdp8/pdp8.asm), 7,872 bytes. **None of this has been near the board or a real card.** It runs in `tools/model.c` and on
[the simulator page](../simulator/index.html).

- [Start it](#start-it), [the dot](#the-dot), [BASIC](#basic) and [its games](#games-of-1973), [FORTRAN](#fortran), [the PDP-8's own language](#the-pdp-8s-own-language), [the editor](#the-editor), [E8, a screen editor](#e8-an-editor-that-shows-what-you-do), [TECO](#teco)
- [Chess](#chess)
- [A second drive, and other disks](#a-second-drive-and-other-disks), [how fast it is](#how-fast-it-is)
- [DEC's words](#decs-words), [how it works inside](#how-it-works-inside), and [one instruction from its fetch to the next](#one-instruction-from-its-fetch-to-the-next)
- [Testing it](#testing-it), and [what was not tested](#what-was-not-tested)

## Start it

**New here?** [Esc](start-pages.md), as the very first key, shows a page that says how to begin, and starts programs by a digit. The card needs the text `OS8.TXT` for that.

| | |
|---|---|
| **On the page** | Set the toggles for ROM bank 13 (+8, +4 and +1 on). OS/8 is on drive 0 already. The list types the first commands for you |
| **On a card** | `python3 tools/card.py add CARD.IMG OS8-0: banks/computers/pdp8/software/os8.rk05.gz`. [`sd-card.md`](sd-card.md) says how an image gets on to a real card |

A second later a few lines come, and then a dot. That is OS/8 asking for a command.

| If it says | |
|---|---|
| `No card. Put one in and press a key` | There is none, or it does not answer |
| `No PDP-8 disk on the card.` ... | Drive 0 is empty. It says what to put there |
| `HLT at 23456` | A program stopped the PDP-8 at that address, in octal: field 2, word 3456. A key starts it again |

What is written on the disk is there at once. You can switch off whenever the dot is there.

## The dot

| Type | |
|---|---|
| `DIR` | The files that are yours. `DIR *.BA` only BASIC's, `DIR SYS:` DEC's own |
| `TYPE HELLO.BA` | A file on the screen |
| `COPY NEW.BA<HELLO.BA` | A copy. **The new name comes first,** and the arrow points at it |
| `RENAME OLD.BA<NEW.BA`, `DEL OLD.BA` | |
| `EXE HELLO.FT` | "Execute": the ending says which compiler, and then the program runs |
| `R BASIC` | "Run" a program from SYS: |
| `HELP`, `HELP DIR` | DEC's help: what there is, and one thing of it |
| `DATE 5-JAN-85` | New files get the date. **OS/8's calendar ends with 1999.** Without a date it does not mind |
| `SET TTY WIDTH=80` | Lines of 80 characters and not 72. It stays so on the disk |

| Key | |
|---|---|
| Backspace | Takes back a character |
| Ctrl-U | Takes back the line |
| **Ctrl-C** | Back to the dot, from nearly everything. From a program that runs in BASIC, back to BASIC's `READY` |
| Ctrl-S, Ctrl-Q | Hold a long listing, and go on |

**Names** have six characters and an ending of two: `HELLO.BA`. Small letters that you type become capital ones, for OS/8 knows no others.

**Two halves.** OS/8 cannot count to 6,496 blocks, so it takes a drive as two disks. Of drive 0 `RKA0:` is the first, also called `SYS:`, with the system. `RKB0:` is the second, `DSK:`, with your
files: 3,185 free blocks of 384 characters. A name without a device means `DSK:`.

**Type when it asks.** OS/8 keeps no keys for later. While a program works it looks at the keyboard only for Ctrl-C, and what else you type then may be lost. A text that you paste is not: in the model 40 lines went into BASIC and into the editor at
the serial line's full speed, whole.

| Ending | |
|---|---|
| `.BA` `.FT` `.PA` | A program in BASIC, FORTRAN, PAL8 |
| `.TX` | A text |
| `.SV` | A program that is ready: `R` and its name |
| `.BN` `.LD` `.RL` | What the assembler, FORTRAN's loader and its compiler make. `DEL *.LD` if they are in the way |

## BASIC

```
.R BASIC
NEW OR OLD--NEW
FILE NAME--SUM.BA

READY
10 LET S=0
20 FOR I=1 TO 10
30 LET S=S+I
40 NEXT I
50 PRINT "SUM";S
60 END
RUN
```

`LIST` shows the program, and a line with its number changes it. `SAVE` puts it on the disk, `OLD` takes another, `BYE` leaves. **The last line has to be `END`.** Without it BASIC says `ME`,
"missing end": its complaints are two letters each. It has decimal numbers of six digits, strings and functions. `EXE SUM.BA` runs one from the dot.

BASIC compiles at `RUN`: it is not an interpreter, as most later ones were.

### Games of 1973

*101 BASIC Computer Games* was DEC's own book, and fifteen of its games are on the disk in OS/8's BASIC. `EXE SPACWR.BA` is Star Trek, `EXE KING.BA` an island to rule, `EXE ROCKET.BA` a landing on the Moon. [All fifteen, and whose they are](../banks/computers/pdp8/software/games/README.md).
A game takes 5 to 20 seconds to start, for BASIC compiles it first, and Star Trek 29. Star Trek always begins in the same galaxy: command `8` makes another one. They were made for paper, so some leave many empty lines. Ctrl-C ends one.

## FORTRAN

`TYPE HELLO.FT` shows a program, and `EXE HELLO.FT` runs it: 13 seconds. In that time DEC's compiler makes assembler of it, the assembler makes code, the loader adds what the program
needs from a library, and it runs. The rules are those of cards:

- A number for a line is in columns 1 to 5, and the statement begins in column 7. A `C` in column 1 is a remark.
- `WRITE(4,10)`: unit 4 is the terminal, and 10 the line that says how, `FORMAT`. The first character of each line that is written is for the printer's paper: `1X` leaves it empty.
- Names that begin with I to N are whole numbers, and the others decimal ones.

## The PDP-8's own language

`TYPE HELLO.PA` explains itself, a remark on every line. `EXE HELLO.PA` runs it. `PAL HELLO-LS` makes `HELLO.LS`, a listing with every word. DEC's *Introduction to Programming* taught it to a whole generation. It is on [bitsavers.org](http://bitsavers.org/pdf/dec/pdp8/).

## The editor

It was made for paper, so it shows nothing unless asked. `#` is its prompt. You are either giving commands or typing text, and **Ctrl-L ends the text.**

| Type | |
|---|---|
| `CREATE LETTER.TX` at the dot | A new file. `EDIT LETTER.TX` for one that is there: then `R` reads it in |
| `A` | Text follows, up to Ctrl-L |
| `L`, `2L` | List all, or line 2 |
| `2I`, `2C`, `2D` | Insert before line 2, change it, delete it. After `I` and `C` text follows, up to Ctrl-L |
| `E` | Write the file, and back to the dot. Ctrl-C leaves without writing |

## E8, an editor that shows what you do

`R E8`: a screen editor in the manner of EMACS, by Bill Silver, 2020. The arrow keys work, and what you type is written where the cursor is.

| Key | |
|---|---|
| Ctrl-X Ctrl-F | Open a file: it asks for the name. A new one if there is none |
| Ctrl-X Ctrl-S | Save |
| Ctrl-X Ctrl-W | Save under another name |
| Ctrl-K | Takes away the rest of the line |
| Ctrl-@, Ctrl-W, Ctrl-Y | Mark one end, take away what is between it and the cursor, put it back |
| Ctrl-S | Search, letter by letter. (Ctrl-S holds the output everywhere else) |
| **Ctrl-Z** | Leave. If something is not saved it asks: `Y` or `N` |

A text may have 24,576 characters. [All of its keys](https://tangentsoft.com/e8/doc/trunk/doc/manual.md) are in its manual. So: `R E8`, type a BASIC program, Ctrl-X Ctrl-S, `GAME.BA`, Ctrl-Z, `EXE GAME.BA`.

## Chess

`EXE CLASH.BN`: Clash, by Chris Peters, of September 2026. It uses what fifty years have taught about chess, on a machine of 1965, with 16K words.

| Type | |
|---|---|
| `PB`, `PW` | Clash plays black, or white. `PN`: nobody |
| `E2E4` | Your move. `E7E8Q` makes a queen |
| `BM`, `TM` | Quick, or careful. At `BM` a move takes some 20 seconds here, and otherwise 2 to 3 minutes. The first moves come from a book, at once |
| `KB` | Shows what it is thinking |
| `PO` | It goes on thinking while you do, and this puts that off |
| `BD`, `RE` | The board; start again |
| Ctrl-C | Back to the dot |

## TECO

The other editor, of 1962. In the 1970s people wrote so many macros for it that they were given a name, Editor MACroS, and that was EMACS. Each command is a letter or two, and Escape ends a text. **Two Escapes do what you have typed.** It
shows Escape as `$`.

```
.MAKE NOTE.TX
*IONE LINE
TWO LINES
$EX$$                                I and a text puts it in. EX writes the file, and leaves
.TECO NOTE.TX
*HT$$                                show all
*STWO$-3DITHREE$HT$$                 look for TWO, delete the 3 characters before the pointer, put THREE in, show all
*EX$$
```

`J` goes to the beginning, `3L` three lines down, `5C` five characters on, `K` deletes to the end of the line. Ctrl-C at the `*` goes back to the dot.

## A second drive, and other disks

| | |
|---|---|
| **An empty one** | `ZERO RKA1:` and `ZERO RKB1:`, and drive 1 has some 6,480 free blocks. No answer is good news. `COPY RKB1:<*.BA` puts your BASIC programs there. **`ZERO` empties what it is told, and does not ask** |
| **One of your own, on the page** | Put it in `VMH11-files\os8`, and start the page with `simulator/start.cmd`. It is on drive 0 in place of the page's, and a second one on drive 1. `.RK05`, `.RK` or `.DSK`, also as `.gz`. Or "Open a file", with ROM bank 13 chosen |
| Back to a PC | "Save the image" by the card, or `python3 tools/card.py take CARD.IMG OS8-0: FILE` |
| Single files | `python3 tools/os8.py`: a listing of a disk, a text off it, on to it |

What the page writes stays in the browser, sector by sector, and your own file is never changed. "Format" gives back the disk as it was.

A disk image has two bytes to a word, low byte first: SIMH's and the PiDP-8/I's are so. **The PiDP-8/I project's own disk, `ock.rk05`, has much more on it:** FOCAL, the chess of 1974, Adventure, games in BASIC, a C compiler.
They are by many people, and I found no words of all of them that let the programs be passed on. So they are not here. [The readme of the disk](../banks/computers/pdp8/software/README.md) says how to build it, in some five minutes. All these programs were
played on this ROM.

## How fast it is

About 190,000 instructions a second, **half of a real PDP-8/I** of 1968. The disk is faster than DEC's was.

| | Seconds |
|---|---:|
| `DIR SYS:` | 2 |
| FORTRAN: compile, link, run | 13 |
| BASIC: load a program, run it | 12 |
| The assembler, for a program of 92 blocks | 39 |
| Chess, a move | 42 and more |
| Adventure, the first time: it builds its files | 562, some 9 minutes |
| Adventure, every other time, and six commands | 28 |


## DEC's words

| Word | |
|---|---|
| **Word** | 12 bits. There are no bytes. Two of them hold three characters on the disk |
| **Octal** | Numbers with the digits 0 to 7. One digit is three bits, so a word is four of them: 0000 to 7777. All addresses in DEC's books are octal |
| **AC** | The accumulator, the one register. Everything is done there |
| **L** | The link: one bit above AC, a carry. An addition that runs over turns it over |
| **MQ** | A second register, only for putting AC aside, and for multiplying |
| **Page** | 128 words. An instruction can only name a word of its own page, or of page 0 |
| **Field** | 32 pages, 4,096 words: as far as 12 bits can count. There are eight, and `CIF` and `CDF` choose the ones for the program and for the data |
| **By a pointer** (I, "indirect") | The word that is named holds the address of the one that is meant. That is how to get out of a page |

The eight instructions:

| Octal | | What it does |
|---|---|---|
| 0 | `AND` | AC = AC and the word |
| 1 | `TAD` | "Two's complement add": AC = AC + the word. There is no "load": clear AC, and add |
| 2 | `ISZ` | "Increment and skip if zero": the word + 1, and if that is 0, one instruction is left out. That is how a loop counts |
| 3 | `DCA` | "Deposit and clear": AC to the word, and AC = 0 |
| 4 | `JMS` | "Jump to subroutine": the way back is written into the word that it jumps to, and the program goes on after it |
| 5 | `JMP` | Jump. By a pointer, it is the way back from a subroutine |
| 6 | IOT | "In-out transfer": the devices. Nine bits say which, and what it is to do |
| 7 | OPR | "Operate": no address, but a bit for each small thing to do with AC and L. `CLA CLL IAC` is one word, and three things |

There is no subtraction (turn AC over with `CIA`, and add), no "or", and no stack.

## How it works inside

**1. A word is kept in two bytes, shifted up by one.** This is the idea that all the rest stands on:

```
        low byte   w6 w5 w4 w3 w2 w1 w0 0          high byte   0 0 0 w11 w10 w9 w8 w7
```

| The word is | and then |
|---|---|
| an instruction | The high byte is the operation, "by a pointer" and "in this page": 32 kinds. `DISP` jumps by five bits. So **one `DISP` finds the operation and the way of addressing** |
| | The low byte is the operand's place in its page, times two: that is the byte's address as it stands. A page of the PDP-8 is one page of the RAM |
| a pointer | The high byte is the page within the field, and the low byte the place in it. The field is put above it with one `XOR` |
| a number | It adds as two bytes do. What falls out at the top is bit 5 of the high byte, and there L is kept: so the carry turns L over by itself |

Nothing has to be shifted or masked on the way. The straight way, 8 bits in one byte and 4 in the other, would shift at every instruction.

**2. Field 7 is packed.** 32K words of two bytes are 64K, all of the RAM, and the ROM needs some for itself. So the last field's words take a byte and a half each: 6K and not 8K. A word there costs some 70 steps more. Fields 0 to 6 do not pay for it:
whether a pointer goes to field 7 is looked at only if it goes to field 4 or higher, which one `JN` finds. OS/8 itself has only a small piece there. A *program* in field 7 can't be fetched as the others are. Each instruction is unpacked into a cell of the ROM's, PC is pointed at that cell, and
behind it stands a made-up instruction that brings PC on. So the same code does it, and never knows.

**3. Pointers that count.** Words 10 to 17 (octal) of page 0 go up by one each time that a pointer is taken from them. The ROM sees them by `SUB #$20` on the low byte, 4 steps.

**4. Operate** has 512 forms, and programs use few of them. Four tables in RAM, one for each quarter of them, say by the low byte where the instruction is done. The common ones have a place of their own: `IAC` is 26 steps in all. The others go the general way, bit after bit in DEC's order. The devices' instructions are found so too.

**5. What only happens at a jump.** A real PDP-8 looks for an interrupt after each instruction. That would cost every one of them. Here it is looked at in jumps, for a program that waits goes round a loop. A jump within its page, one instruction in ten, takes 11 steps, and does not look at anything: it takes its page from a
cell. If interrupts are on, the ROM puts the number of another page into that cell, where every byte sends `DISP` to the careful way. So **a jump finds out for nothing that there is something to look at.** With interrupts on, one jump in 32 then asks the keyboard, the printer and the disk.

**6. One loop is done in one go.** `ISZ X`, `JMP .-1` counts to 4,096 and does nothing else: a way to let time pass. That was three quarters of the instructions of `HELP`. When `ISZ` runs over in its low byte, once in 128 counts, the ROM looks whether the next instruction is the jump back, and if so, X is 0 at once.
The program sees the same registers and memory. **But a program that measures time by such a loop finds that none has passed.** To take it out, put `ISZR` in place of `ISZL` in `pdp8.asm`, twice.

**7. The disk** is an RK8E, DEC's controller for the PDP-8. A sector of a drive is a sector of the card, 256 words. The whole transfer is done within the instruction that starts it. If the card was pulled out, the ROM starts it again and tries again.

**8. The terminal.** Its keys come with their eighth bit on, as from a Teletype. Small letters are made capital ones, and Backspace is made Delete, which is what OS/8 takes back a character by. **A new key takes the place of the last one,** as on a PDP-8. OS/8 needs that: a program that works looks at the key now and then,
and takes it only if it is Ctrl-C. If a key that nobody wants stayed there, no Ctrl-C would ever come through. But a paste comes faster than a program works. So here a key is safe until it was looked at 64 times. That was tried: with 8 a paste lost
something, and with 255 Ctrl-C took two seconds. With 64 it takes a third of one.

### Where things are in the RAM

| | |
|---|---|
| `$0000`-`$DFFF` | Fields 0 to 6, `$2000` each |
| `$E000`-`$F7FF` | Field 7: the low 8 bits of its words, and from `$F000` on the high 4 |
| `$F800`-`$FCFF`, `$FF00` | Six tables, for operate and the devices, in the even bytes. The odd ones of `$F800` are the page of 5. above |
| `$FD00` | Where a page is planted before a store: see the source |
| `$FE00` | The registers and cells, and the UART's eight |

## One instruction from its fetch to the next

`TAD I 0250`: add the word whose address is in word 50 (octal) of this page. In octal it is 1650, and in the RAM `$07` and `$50`. The last instruction's `DISP` has jumped to the place of `$07`, and `$50` is in A. The pointer is not one that counts, and goes to a field below 4.

| Steps | What | Why |
|---:|---|---|
| 5 | `STA CL+`, `LMP` | The low byte is the pointer's place in the page: the page is in the cell after it, so `CL` and `CPH` are a pointer. MAR is on the word now |
| 4 | `SUB #$20`, `JC` | One of the words that count? A is still the low byte |
| 8 | `INM`, `LDA M+`, `XOR DFB`, `STA PH` | The pointer's **high** byte first, and the data field put above it: the page in RAM |
| 2 | `JN` | Field 4 or more? The sign bit says |
| 8 | `LDA CL+`, `LMPA`, `STA PL+` | Back to its low byte |
| 4 | `LMPA` | MAR goes to the operand, and its low byte to A |
| 3 | `ADDS ACL` | Low bytes added |
| 7 | `INC PL`, `LMPA` | On to the high one. (`INC` leaves the carry) |
| 3 | `ADCS ACH` | High bytes, with the carry. L is in there, and has turned over if it had to |
| 12 | `LDA #2`, `ADDS PCL`, `LMPA`, `DISP` | PC + 1 word, MAR there, its low byte in A, and off by the high one. If the page is at its end, `JNC` in the `DISP` goes to `NEXTC` |
| **56** | | 7.6 microseconds. DEC's PDP-8/I: 4.5 |

| Others | Steps |
|---|---:|
| `JMP` in its page | 11 |
| `ISZ` | 24 |
| `IAC` and its like | 26 |
| `TAD` of a word in the page | 31 |
| `JMP I`, the way back from a subroutine | 42 |
| `AND` of a word in page 0 | 42 |
| `DCA` in page 0, in this page | 41, 50 |
| `JMS` | 68, and by a pointer 83 |

To see any instruction so: `python3 tools/test_pdp8.py one 0 1650`. The 0 is the field, and more words may follow.

## Testing it

```
python3 tools/test_pdp8.py                  everything: 40 seconds
python3 tools/test_pdp8.py simh FOLDER      the second PDP-8 against SIMH's, whose source is in FOLDER
python3 tools/test_simulator.py pdp8        the page's machine against the model, Ctrl-C, Ctrl-S, and a paste
python3 tools/test_card.py pdp8             the drives on a card, by tools/card.py
NODE_PATH=$(npm root -g) node tools/test_page.js --os8       the page in a browser
```

There is a second PDP-8, written in C apart from the ROM: `tools/pdp8_ref.h`. SIMH's PDP-8 and this one were held against each other at every instruction, 86 million made up at random and a session of 207 million. The ROM is held against
the second one in the same way: registers, devices, and each word that is stored.

| Test | |
|---|---|
| `hello` | OS/8 starts, and BASIC, FORTRAN, the assembler, both editors are used |
| `fuzz` | 29 million instructions made up at random, a third of them in field 7, with interrupts |
| `devices` | The same with the devices' instructions, the disk's too |
| `session` | 15 jobs, from `DIR` to chess and Adventure. It needs `ock.rk05` in `banks/computers/pdp8/ext/`, which is not in git, and is left out without it |
| `second` | Drive 1 |
| `full` | A disk with no room left |
| `power`, `pulled`, `nodisk`, `halt` | Power off and on, the card out and in again, what the ROM says |

## What was not tested

- **Anything on the board or with a real card.**
- A paste over a real serial line. In the model the PC stops sending when the UART says so. A real one has to be told to: "hardware flow control" on.
- `start.cmd` on Windows with the new folder `os8`: its script was changed, and there is no Windows here to run it on.
- Of what is on the disk: MACREL, `LINK`, `SABR`, `BATCH`, `CREF`, `FUTIL` and some others. Nothing was found that does not run, but these were not looked at.
- Other systems for the PDP-8 than OS/8.
- Hours of work without a stop. The longest run was some eleven minutes of the machine's time.
