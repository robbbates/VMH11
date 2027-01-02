# CP/M-65, a CP/M for the 6502

ROM bank 11, number 4 on [its menu](6502.md): a 6502 with 57K for programs, a terminal, a drive of 4 MB, and David Given's [CP/M-65](https://github.com/davidgiven/cpm65) on it. CP/M is of 1974 and for the 8080. This one is from 2022, and does the same on the processor of the Apple, the PET and the Atari: an assembler, a BASIC, a Forth, a Pascal compiler and two editors, all of them running on the machine itself.

**It is not the CP/M of [ROM bank 9](cpm.md).** That is a Z80's. Both call their programs `.COM`, and neither processor can run the other's. So [they have nothing in common but the card](#two-cpms-on-one-card), and no tool puts a program on the wrong one.

**It needs the card,** with CP/M-65 on it. The simulator's card has it from the start, and for a real one see [below](#files-and-the-pc). After pressing 4 the prompt is there in less than a second.

**None of this has been near the board, a real card or a real terminal.** It runs in `tools/model.c`, and on the simulator's page.

- [A first session](#a-first-session), [the programs](#the-programs), [files and the PC](#files-and-the-pc), [two CP/Ms on one card](#two-cpms-on-one-card)
- [A program of your own](#a-program-of-your-own), in assembler or in C
- [What is not as elsewhere](#what-is-not-as-elsewhere)
- [How it works](#how-it-works), [how fast it is](#how-fast-it-is)
- [Building and testing](#building-and-testing), and [what was not tested](#what-was-not-tested)

## A first session

[Esc](start-pages.md), as the very first key after the 4, shows a page with the beginning of this. Small letters do as well as capitals.

| Type, and Enter | |
|---|---|
| `DIR` | The files. `LS` says how long each is, too, and `LS *.COM` only those |
| `STAT` | How much room is left |
| `TYPE HELLO.ASM` | A text. This one is a program for the assembler |
| `ASM HELLO.ASM H.COM` | The assembler makes `H.COM` of it, in 7 seconds |
| `H` | And it runs |
| `DS HELLO.ASM` | An editor. Change what the program says, then Ctrl-K `X`: saved, and back at `A>`. Assemble it once more |
| `REN NEW.COM=H.COM`, `ERA NEW.COM` | Another name, and gone. They ask nothing |
| `COPY HELLO.ASM MINE.ASM` | A copy. **First the old one, and then the new.** That is the other way round than `PIP` has it in ROM bank 9 |

**Ctrl-C** at the prompt starts CP/M afresh. **RESET** stops anything and brings the menu back. What is on the card stays there: before the computer waits for a key, all that was written has gone to the card.

## The programs

| | | Leave it with |
|---|---|---|
| `ATBASIC` | Altirra BASIC, by Avery Lee: a BASIC for which Atari's was the model. `SAVE "NAME.BAS"`, `LOAD "NAME.BAS"`, without the `D:` that an Atari wants: that would be drive D. It throws away what you type while it prints or works, for it looks for Ctrl-C then. So no listing can be pasted into it: `ENTER "NAME.TXT"` reads one | `DOS` |
| `LBFORTH` | A Forth, by Leif Bruder and Henrik Löfgren. `LBFORTH TRIANGLE.FRT` starts with that file. It is a small one and slow, for it was made to be understood: a thousand rounds of an empty loop take 12 seconds. [ROM bank 5](forth.md) has a quick one | `BYE` |
| `PINT`, `PLOAD`, `PASC.OBB` | Pascal-M, by Niklaus Wirth, Mark Rustad and Hans Otten. Three steps: `PINT PASC.OBB HELLO.PAS H.OBP` compiles, `PLOAD H.OBP H.OBB` makes it ready, `PINT H.OBB` runs it. `HELLO.PAS` takes 13 seconds to compile. [ROM bank 3](pascal.md) has a big one | |
| `ASM` | The assembler. `ASM.TXT` is its manual, and `LS.ASM`, `DUMP.ASM`, `CLS.ASM` and `BEDIT.ASM` are programs to learn from | |
| `DS` | DwarfStar, an editor with WordStar's keys, by Ivo van Poorten. `DS.TXT` has them all | Ctrl-K `X` saves, Ctrl-K `Q` does not |
| `QE` | An editor with a few of vi's keys | `:wq` saves, `:q!` does not |
| `BEDIT` | An editor by lines, with numbers, like a BASIC's | `quit` |
| `LIFE` | Conway's Life. `W A S D` move, `T` puts a cell, `G` goes | `Q` |
| `Z65` | Stories for the Z-machine, version 3, by Henrik Löfgren: [below](#a-story-for-z65) | |
| `SUBMIT` | Types a file of commands for you: `SUBMIT DEMO` | |
| `DIR`, `TYPE`, `REN`, `ERA`, `USER`, `FREE` | The prompt knows these itself, and needs no file for them | |
| `LS`, `STAT`, `COPY`, `MORE`, `DUMP`, `ATTR`, `OBJDUMP`, `CLS`, `DINFO`, `DEVICES`, `CAPSDRV`, `CPUINFO`, `SCRNTEST`, `KBDTEST` | Small tools. `DUMP` shows a file's bytes, `OBJDUMP` a program's instructions, and `DINFO` what CP/M thinks of the drive | |

[`banks/computers/6502/software/cpm65`](../banks/computers/6502/software/cpm65/) has all of it, and says whose each is. **Every one of them may be passed on,** and [`LICENSE.txt`](../banks/computers/6502/software/cpm65/LICENSE.txt) has the words that say so.

### A story for Z65

There is none on the card. [ROM bank 16](zork.md) is the one for stories, and much quicker. But if you want to see one under CP/M, put a `.Z3` on the drive, and type `Z65 ZORK1.Z3`. Zork I runs, and takes 10 to 25 seconds for a move, for most of it is read from the card each time. Another one stopped with "Non-implemented opcode".

## Files, and the PC

A name has eight characters and an ending of three, and a file is as long as a number of records of 128 bytes. The drive has room for 3.8 MB more, in up to 256 files of 16K. A longer one takes the place of two or more.

On a PC, with [`tools/card.py`](../tools/card.py):

```
python3 tools/cpm65.py card CARD.IMG                 CP/M-65 and its programs on to a card. Files of your own stay
python3 tools/card.py add CARD.IMG CPM65: NOTES.TXT  a file on to its drive
python3 tools/card.py take CARD.IMG CPM65: FOLDER    all of its files, into a folder of the PC's
python3 tools/card.py del CARD.IMG CPM65:NOTES.TXT   and one off it
```

`CPM65:` is that drive's name there. `tools/cpm65.py card` also puts the licences beside the image: whoever passes the card on passes those on too.

On [the simulator's page](../simulator/index.html) a file that you drop on the screen goes on the drive while CP/M-65 is running. The list of the card has "CP/M-65's drive", with Open, Save, Delete and Format: that one puts it back as it was at the start. A folder `cpm65` in [your own folder](../simulator/README.md) is on the drive, too.

## Two CP/Ms on one card

| | ROM bank 9 | ROM bank 11, number 4 |
|---|---|---|
| Processor | Z80, and so 8080 programs too | 6502, 65C02 |
| Drives | `A:` to `P:`, 8 MB each | One, `A:`, of 4 MB |
| For `card.py` | `A:` to `P:` | `CPM65:` |
| On the card, from sector | [524,288](sd-card.md) on | 507,904 on |
| Its programs | C, BBC BASIC, WordStar's kind, and thirty years of `.COM` files | The ones above, and what you make |

So they can't see each other's files, and nothing that one of them does can hurt the other. And a `.COM` of the wrong kind is refused, by `card.py` and by the page. They can tell, because every program for CP/M-65 has the same byte at its beginning: a `JMP`, whose address is still empty. On the page, a `.COM` that you drop starts the CP/M that can run it.

A text is a text. `card.py take` it from one and `add` it to the other.

## A program of your own

**In assembler, on the machine itself:** `HELLO.ASM` is the smallest, and [CP/M-65's own pages](https://github.com/davidgiven/cpm65) say what the BDOS does. A program calls it at `start - 3`, with the number in `Y` and an address in `A` (low) and `X` (high).

**In C, on a PC,** with [llvm-mos](https://llvm-mos.org), which has CP/M-65 as one of its computers:

```
mos-cpm65-clang -Os hello.c -o HELLO.COM
python3 tools/card.py add CARD.IMG CPM65: HELLO.COM
```

That was tried, with `printf` and a loop: 5.5K, and it runs.

A program is loaded wherever there is room, and not at a fixed address. At its end stands which of its bytes are parts of an address, and the BIOS adds the place to those. So one and the same file runs on a Commodore 64, a BBC Micro and here, if it uses nothing but CP/M.

## What is not as elsewhere

| On other computers with CP/M-65 | Here |
|---|---|
| Several drives | One. `B:` is no drive: there are no files on it, and none can be written |
| Real 6502 at 1 to 3 MHz | [0.6 to 0.9 of one at 1 MHz](#how-fast-it-is) |
| An NMOS 6502's codes that are none | They start CP/M afresh, and the address and the code are printed: `1A09 EB`. `CPUINFO` ends like this. It looks for a 65816 in that way |
| The screen has 80 x 24 and wraps as it likes | The same, and a program that uses the screen needs a VT100 or a Picoterm. On a terminal with more lines `Z65` may put its text in the wrong place |
| Sound, colours, joysticks, a second serial line | None |

`MBROT`, `edit205` and the story that come with CP/M-65 are not here. [Why](../banks/computers/6502/software/cpm65/README.md).

## How it works

CP/M has always had three parts, so that only one of them has to be written for a new computer:

| | What it does | Whose | Where it is in memory |
|---|---|---|---|
| CCP | Prints `A>`, and reads the line | David Given's | On top of the free memory. A program may lie over it, and then it is loaded again |
| BDOS | Knows what files are | David Given's, and [we put four mistakes right](../banks/computers/6502/software/cpm65/README.md#what-we-changed) | `$0A00`, 4K |
| BIOS | Knows the computer: print a character, read record 1,234 | Ours: [`bios.asm`](../banks/computers/6502/software/cpm65/bios.asm) | `$0200`, 2K |

Programs have the rest, up to `$FDFF`. Page `$FE` is [the machine's own](6502.md#memory).

**What is in the ROM: 84 bytes and the menu's line.** They are [`boot.asm`](../banks/computers/6502/software/cpm65/boot.asm), 6502 code that the ROM puts into page `$FF`. It reads 6K from the card, and jumps there. All the rest is on the card, and could be changed without a programmer for the chip.

**How does 6502 code reach the card?** [The Apple 1's way](apple1.md#the-roms-own-calls): nine codes that are no instructions of the 6502's ask the ROM for a byte, for a key, or to print. The card has no ports that an emulated processor would have to shake by hand. This is why the cell `IOP`, the page of a computer's ports, is `$FF` here: [there are none](6502.md#how-one-rom-can-be-four-computers).

**A sector has 512 bytes, and a record 128.** The BIOS keeps one sector. Most records are only a copy from it, and a sector that was changed is written when another one is wanted, when it belongs to the directory, or before the computer waits for a key. So whoever sees the prompt may press RESET, switch off or pull the card out. After a wait the sector is read again, and the card is started again if it has to be: you may have had it in a PC.

**The drive** is [4 MB from sector 507,904 on](sd-card.md), in the gap between the PDP-8's second disk and the Z80's drive `A:`:

| Sectors, from there | |
|---|---|
| 0 to 63 | The system: BIOS and BDOS, as they stand in memory. Its first byte is a `JMP`, `$4C`, and if it is not, `boot.asm` says that there is no CP/M-65 on the card |
| 64 to 79 | The directory: 256 entries of 32 bytes, laid out as CP/M 2.2 has them. They are blocks 0 to 3 |
| 80 to 8,223 | The files, in blocks of 2K: 4 to 2,039 |

The Z80's drives have blocks of 16K. Here they are smaller, because this BDOS can't count with 16K, and gives wrong lengths for files when an entry has more than 16K of a file. And the directory has 256 entries, and not 512, because the BDOS reads all of it every time it starts.

## How fast it is

| | Seconds |
|---|---|
| `DIR`, `LS`, `STAT` | 0.6, 1.4, 1.9 |
| Copy a file of 50K | 25 |
| Read a file | 6K in a second |
| `ASM HELLO.ASM`, and `LS.ASM` | 7, and 18 |
| Compile `HELLO.PAS` | 13 |

How many of a 6502's clocks go by in a second, against one of 1 MHz:

| | |
|---|---|
| ATBASIC: an empty loop, strings, sines | 0.85, 0.88, 0.61 |
| LBFORTH | 0.79 |
| `ASM`, `LS`, `PINT` | 0.67, 0.69, 0.62 |

While the card is being read, these count the 6502's own instructions only.

## Building and testing

```
sh tools/build_roms.sh                            boot.bin, and the ROM
python3 tools/cpm65.py card CARD.IMG              a card with CP/M-65. bios.asm is assembled for it
python3 tools/test_cpm65.py                       15 seconds. Files, the languages, the editors, and that no wrong .COM gets in
NODE_PATH=$(npm root -g) node tools/test_page.js --cpm65
```

How the programs were built: [`README.md`](../banks/computers/6502/software/cpm65/README.md#how-these-were-made) beside them. Nobody needs to do it again to use them.

## What was not tested

- The board, a real card, a real terminal or Picoterm.
- `BEDIT`, `MORE`, `OBJDUMP`, `ATTR`, `CAPSDRV` and `CLS`, more than that they start.
- Saving and going on in `Z65`, and more than two stories.
- A drive that is full, and `USER` areas other than 0.
- Programs in C bigger than that one.
