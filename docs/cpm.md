# CP/M 2.2

ROM bank 9 makes VMH11 a Z80 that runs CP/M 2.2 from the SD card. Set the toggles for bank 9,
put in a card with CP/M on it, and the terminal shows `A>`.

It is the real CP/M. The command processor and the file system are Digital Research's own code,
loaded from the card, and so are `PIP`, `STAT`, `ED`, `ASM`, `LOAD`, `DDT`, `DUMP` and
`SUBMIT`. What the ROM holds is a Z80, written in this machine's instructions, and the
few things that Z80 code cannot do here: take a key, send a character, and move a record
of a file to or from the card.

**This is the Z80's.** ROM bank 11 has [CP/M-65](cpm65.md), which is for a 6502. It looks alike, but no program runs on both, and it has [its own part of the card](cpm65.md#two-cpms-on-one-card).

**New here?** [Esc](start-pages.md), as the very first key, shows a page that says how to begin, and starts programs by a digit. The card needs the text `CPM.TXT` for that.

This page is CP/M: using it, its drives, its memory, and getting files on and off. [`z80.md`](z80.md) is the Z80: what programs
there are for it, Turbo Pascal and BBC BASIC among them, how fast it is, and how it works inside.

**None of this has been near the board or a real card,** like the rest of the machine. It
runs in `tools/model.c` and on [the simulator page](../simulator/index.html), against a
card that is strict about how it is driven.

- [Starting it](#starting-it)
- [What works, and what does not](#what-works-and-what-does-not)
- [The drives](#the-drives)
- [Memory](#memory)
- [Getting a program on to a drive, and off it](#getting-a-program-on-to-a-drive-and-off-it)
- [On the simulator page](#on-the-simulator-page)
- [How long things take](#how-long-things-take)
- [Building it](#building-it), [testing it](#testing-it), and [what was not tested](#what-was-not-tested)

## Starting it

```
python3 tools/build_cpm.py --clone ../B8Script CARD.IMG     a card's image: CP/M, and a ready drive A:
dd if=CARD.IMG of=/dev/sdX                                  on to a real card (Linux: any program that copies images will do)
```

The image is 960 MB, nearly all of it zeros. With a name that ends in `.gz` it is packed, and Raspberry Pi Imager and balenaEtcher take it as it is.
`CARD.IMG.LICENSE.txt` is written beside it, and should go wherever the image goes.
[`banks/computers/cpm-disk/README.md`](../banks/computers/cpm-disk/README.md) lists what is on drive A: and where each file came from.
The card is also one of ours, formatted and empty, so [B8Script](https://github.com/robbbates/B8Script) and BASIC can save on it:
[one card does for all of them](#the-drives).

On the board, hold RESET, set the toggles for ROM bank 9 (+8 and +1 on), and let go.
What a person sees:

| | After |
|---|---|
| `CP/M 2.2 on VMH11`, and `A>` | 0.9 s. Two thirds of it is the card: it is started, and 44 sectors are read, CP/M and the directory of A: |
| `DIR` shows the files | 0.3 s |
| `STAT` says `A: R/W, Space: 7856k` | 1.7 s. It reads all of the directory and adds up |
| `ASM HELLO`, `LOAD HELLO`, `HELLO` prints `Hello from VMH11` | 2.9 s, 0.5 s, and 0.1 s |
| `D:`, and then `B8SZ SUPERTRK.B8S`, asks for a key to start | 0.5 s |
| A program ends with a warm start, or Ctrl-C at the prompt: `A>` again | 0.9 s, every time. CP/M is read from the card again. (A small program that only returns, as `HELLO` does, is back at once) |

What it says when something is wrong:

| | |
|---|---|
| `Card?` | At power-on, reset or a warm start: no card answered, or the card has no CP/M on it. Put the right card in and press any key |
| `Bdos Err On A: Bad Sector` | The card failed while a file was read or written: it was pulled out, or changed for another. That is CP/M's own message. Press Ctrl-C: the card is started again at every warm start. (Any other key tells CP/M to carry on regardless, and it will say it again) |
| `Not written` | A record that a program had written was still waiting in memory, and the card would not take it. The program was told long ago that all was well, so this is the ROM telling you. [The drives](#the-drives) says when a record waits |
| `Bdos Err On A: R/O` | CP/M found the directory changed behind its back, and will not write to the drive. Press a key, and it starts afresh. A card changed for another gives `Bad Sector` first, so this is rare |
| `Bdos Err On Q: Select` | There is no such drive. They are A: to P: |

## What works, and what does not

| Works | |
|---|---|
| Every Z80 instruction, with its flags | ZEXDOC, the test that the world uses, all 67 parts of it, which takes 7.5 hours on the machine. [The few things that are not as on the chip](z80.md#what-is-not-as-on-the-chip) |
| Programs for an 8080 | A Z80 runs them, and CP/M's own are among them |
| The CCP's commands | `DIR`, `TYPE`, `REN`, `ERA`, `SAVE`, `USER`, a drive's letter: each prints what a reference CP/M prints, to the character |
| Digital Research's programs | `PIP`, `STAT`, `ED`, `ASM`, `LOAD`, `DDT` with its trace, `DUMP`, `SUBMIT` and `XSUB` |
| Sixteen drives, A: to P:, of 8 MB | User numbers 0 to 15, read-only files and drives, a full directory, a full drive |
| [B8Script](https://github.com/robbbates/B8Script) for CP/M | It is on drive D: with its programs: `D:`, and then `B8SZ NAME.B8S`. [Tiny BASIC runs in it, and games in that](#a-game-in-basic) |
| Ctrl-S, Ctrl-C, Ctrl-P and the editing keys | They are CP/M's own. Ctrl-P's printer is not there |
| Text pasted at 115,200 baud | With flow control on in the terminal: 620 characters a second get through, and none is lost |

| Does not | |
|---|---|
| `IN` and `OUT` | There are no ports. `IN` reads `$FF` and `OUT` does nothing |
| Interrupts | There are none. `EI` and `DI` do nothing, and `HALT` waits for the reset button |
| A printer, a reader, a punch | `LST:` and `PUN:` take what they are given and drop it. `RDR:` is at its end. The I/O byte is kept and not looked at |
| The top bit of a key | A key is 7 bits |
| A clock | CP/M 2.2 has none. A program that counts loops to wait finds about a Z80 at 2 MHz. B8Script's `n?` counts looks at the keyboard, and here it waits 1.4 times as long as it says: its README says how to tune it |
| Typing ahead into B8Script | While it runs a program it looks at the keyboard only to see if Ctrl-C was pressed. It keeps one key that it finds so, and loses a second. Type when it is waiting |

Things to know:

- **`DIR` and `TYPE` stop at a key.** That is CP/M. So a second command typed while the first
  still prints cuts the first short.
- **It is as fast as a CP/M machine of its day:** [about a Z80 at 2 MHz](z80.md#how-fast-it-is).
  `TYPE` shows 1,500 characters a second.
- **The screen is whatever the terminal is.** B8Script's CP/M builds send ANSI (VT100)
  sequences, which the simulator page's terminal and most terminal programs take. A program
  written for another terminal has to be told, as on any CP/M machine.

## The drives

| | |
|---|---|
| Drives | Sixteen, A: to P:, of 8 MB each: the most CP/M 2.2 can count, both ways. Together they are 128 MB, from sector 524,288 on |
| A drive | 256 tracks of 32K, which is 64 of the card's sectors. Track 0 is kept back, and on A: its first 12 sectors hold CP/M |
| A block | 16K. A file grows by that much, so a drive holds 509 files at the most. [Why so big](#why-the-blocks-are-so-big) |
| The directory | 512 entries, in the first block. An entry names up to 128K of a file |
| User areas | 16 on each drive, 0 to 15: `USER 3` goes to number 3, and `DIR` shows only the files that were made there. They share the drive's room and its directory |
| Where a command is looked for | Where you are, and then in area 0 of drive A:. So `STAT` runs from `B3`, and sees the files that are there. `C:NAME` looks in your area of C:, and then in its area 0. [What this can't do](#commands-from-anywhere) |
| Room | 8,144K on each drive. `STAT DSK:` shows the numbers as CP/M has them |
| Our own files | Untouched, in [folders of their own](sd-card.md#the-folders). One card holds them and CP/M's drives |

A drive is an ordinary CP/M 2.2 disk, so other tools can read one. For cpmtools:
`seclen 512, tracks 256, sectrk 64, blocksize 16384, maxdir 512, boottrk 1`, and an offset of
524,288 + 16,384 d sectors for drive d.

### Why the blocks are so big

CP/M keeps a map of every drive in memory, a bit for each block, and that memory is taken from the programs. So the bigger the blocks, the more room for them:

| Blocks of | The map of a drive | Sixteen drives, with their tables | A small file takes |
|---|---|---|---|
| 4K | 255 bytes | 4,336 | 4K |
| 8K | 128 | 2,304 | 8K |
| **16K** | **64** | **1,280** | **16K** |

So a program has 58,630 bytes. The room that small files waste does not matter: the directory is full at 512
files, and 509 blocks hold that many.

**There are no checksums,** which would be 64 bytes for each drive. CP/M looks at them to see if a floppy was changed behind its back. Here the ROM sees it: a card that was put in
has to be started, and until a warm start does that, every read and write says `Bad Sector`.

**A record is a quarter of a sector, and one sector is kept in memory.** CP/M reads and writes
128 bytes at a time, and the card 512. So the ROM holds one sector, at `$FB00`, and hands
out its quarters. A record that is written changes that copy, and the copy goes to the card:

| When | |
|---|---|
| At once | If CP/M says the record is part of the directory |
| Before another sector is read | There is only room for one |
| Whenever a program asks the keyboard for anything | A key, or only whether there is one. A program that waits for you has nothing unwritten |
| At a warm start | So **nothing is unwritten at `A>`** |

That is where the card may be taken out: at `A>`, or whenever a program waits for a key.

**If that copy cannot be written,** the program that wrote the record was told long ago that
it had gone. What happens depends on who asked:

| The copy was to go because | |
|---|---|
| Another record is read or written | That read or write fails: `Bdos Err On A: Bad Sector` |
| The keyboard was asked | The ROM prints `Not written`, and the keyboard is asked all the same. The next read or write of the disk then says `Bad Sector`, if the card is still wrong |
| A warm start | `Not written`, and then `Card?` if the card will not start |

Either way the copy is dropped, not kept for later: the card that comes back may be another card.

**A card that is changed.** Change it at `A>`, and press Ctrl-C. If you forget, the first
thing that touches the new card says `Bad Sector`, because a card has to be started before it
will read or write, and the ROM starts it only at a warm start. Then Ctrl-C. Nothing that
CP/M knew of the old card is written to the new one: that was tried, with a record waiting too.

## Memory

The Z80's memory is the machine's RAM, address for address. A program has `$0100` to
`$E605`: **58,630 bytes.** A CP/M for 64K on an 8080 of its day had 60,166.

| From | Bytes | |
|---|---|---|
| `$0000` | 256 | CP/M's page 0: its two jumps, the default file block and buffer |
| `$0100` | 58,630 | Programs: up to `$E605`, with the CCP's 2K as the last of it |
| `$DE00` | 2,048 | The CCP, from the card. A program may write over it: CP/M is read again when the program ends with a warm start |
| `$E600` | 3,584 | The BDOS, from the card. `$E606` is where a call to address 5 goes |
| `$F400` | 323 | The BIOS's half in 8080 code, from the card: 17 jumps, 230 bytes of code, the greeting, and what a drive looks like |
| `$F543` | 128 | A record of the directory |
| `$F5C3` | 256 | A table of 16 bytes for each of the 16 drives, which the BIOS fills in at every warm start |
| `$F6C3` | 1,024 | Their maps: 64 bytes each, a bit for a block |
| `$FAC3` | 61 | Not used |
| `$FB00` | 512 | One sector of the card |
| `$FD00` | 256 | [The page that stores go through](z80.md#a-store-goes-through-a-page-of-ram) |
| `$FE00` | 240 | The ROM's cells: it uses some 130. [The Z80's registers and flags](z80.md#the-registers) are the first ones |
| `$FEF0` | 8 | The expansion header |
| `$FEF8` | 8 | The UART |
| `$FF00` | 256 | [The sign and parity of every byte](z80.md#the-flags), for the flags |

Everything from `$FB00` up is the ROM's own, and CP/M's BIOS is just below it: so no program
looks there. A program that does write there can stop the machine, as one that writes over
the BIOS can on any CP/M.

B8Script's and BASIC's ROMs leave page `$FF` empty. Here
it is only RAM, so the flags' table is there and the program area is 256 bytes bigger for it.

## Commands from anywhere

CP/M 2.2 looks for a command where you are and nowhere else, so in area 3 even `PIP` is missing. Here the CCP
then looks on drive A:, in area 0. The program starts where you are, wherever it came from.

- **Only the command itself is found so.** A program that opens files of its own later, such as overlays, looks for them where you are. Run such a program from the area it is in.
- **This is ours, in Digital Research's CCP:** 41 bytes. There was no room for them, so the check that the CCP and the BDOS have the same serial number is left out. The source has a switch for that. Both come from one ROM here. 7 bytes are free.

## A game in BASIC

On drive D: are a Tiny BASIC, `BASIC.B8S`, and two games for it:

| Type | |
|---|---|
| `D:` | B8Script's drive |
| `B8SZ BASIC.B8S LANDER.BAS` | A moon landing: how much fuel to burn, each second |
| `B8SZ BASIC.B8S TREK.BAS` | A small Star Trek |
| `B8SZ BASIC.B8S` | Tiny BASIC alone, at its `>`. `BYE` leaves |

**So a BASIC program runs in Tiny BASIC, which runs in B8Script, which runs on CP/M, on a Z80 that is a program in this machine's ROM.** That has its price:
the listing goes by at the speed of a fast typist, and LANDER takes a minute to start. Each answer after that takes a second or two.

Your own listings work the same way: put `GAME.BAS` on D:. Its lines have numbers, and `RUN` comes by itself at the end. Ctrl-C stops the game, `LIST` shows it, and
`RUN` starts it again. Ctrl-C twice, quickly, ends Tiny BASIC. It has whole numbers only, no strings, and one array, `@(`. It can't save.

`BASIC.B8S` is `TINYBAS.B8S` of [B8Script's repository](https://github.com/robbbates/B8Script), with a part in front that reads the file.
[`FROMFILE.TXT`](../banks/computers/cpm-disk/programs/FROMFILE.TXT) is that part, with an explanation of every line. `tools/build_cpm.py` puts the two together.

## Getting a program on to a drive, and off it

**Over the serial line,** with `XM`, which speaks XMODEM and YMODEM:

| Type | |
|---|---|
| `XM R NAME.EXT` | Receive one file by XMODEM |
| `XM R` | Receive files by YMODEM, one or many: the PC says what they are called. `XM R B:` puts them on drive B: |
| `XM S NAME.EXT` | Send one file by XMODEM |
| `XM Y *.COM` | Send files by YMODEM, with their names |

It says when to start the PC's side. 64K takes 15 seconds, either way. A file that comes in is `NAME.$$$` until all of it is there, so a transfer that breaks off leaves an older one as it was. A long name is cut to 8 letters and 3.
A CP/M file is whole records of 128 bytes, so what goes to the PC can have up to 127 bytes more at its end than it once had. `XM.ASM`, its source, is on the drive too, and `ASM XM` and `LOAD XM` make it there.

It asks the ROM for a byte itself, by a code of the ROM's own, `$ED $86`, for the BIOS gives a program only seven bits of a key. `python3 tools/test_xm.py` has it talk to lrzsz's programs, as [`files.md`](files.md#tests) says of the file manager's.

**With a PC that can write a card.** `tools/card.py` works on an image of the card:

```
python3 tools/card.py list CARD.IMG                     every file: ours, and then each drive's
python3 tools/card.py add CARD.IMG A: PROG.COM NOTES.TXT   on to drive A:
python3 tools/card.py take CARD.IMG A:PROG.COM FOLDER    off it. A: alone takes every file of the drive
python3 tools/card.py del CARD.IMG A:PROG.COM
python3 tools/card.py cpm CARD.IMG                      CP/M itself on to a card that has none: our own files stay
```

For a card that is in use: read its first 960 MB into a file (`dd if=/dev/sdX of=CARD.IMG bs=1M count=960`),
change that, and write it back. A text (`.ASM`, `.TXT`, `.BAS`, `.B8S`, `.HEX`, `.SUB`, `.PRN`,
`.LIB`, `.DOC`, `.C`, `.H`, `.PAS`, `.MAC`, `.Z80`, `.FOR`, `.ALG`) gets CR LF for every line end and Ctrl-Z after its last character, which is how
CP/M marks the end of one, and comes off without that. The name alone does not decide: a C compiler's
`.LIB`, a WordStar `.DOC` or a `.BAS` as Microsoft's BASIC keeps it is no text, and stays as it is.
Anything else goes on as it is too, filled
out with zeros to whole records of 128 bytes, and comes off as whole records. `--raw` leaves
every file alone, both ways.

**With the terminal alone.** A text can be pasted at `PIP`:

```
A>PIP PROG.HEX=CON:
(paste the file, and then press Ctrl-Z)
A>LOAD PROG
```

`LOAD` makes `PROG.COM` of an Intel hex file, which is what an 8080 assembler on a PC can write.
The terminal must mind the UART's flow control, as for pasting a BASIC listing: 620 characters a
second get through, so 16K of program, 45K of hex, takes a minute and a quarter. With no flow control
most of it is lost. A text for `ASM` or for B8Script goes the same way: `PIP NAME.ASM=CON:`.

**On the machine itself.** `ED PROG.ASM`, `ASM PROG`, `LOAD PROG`. Or with `DDT`: put bytes in
with `s100`, leave with `g0`, and `SAVE 1 PROG.COM` keeps the first page of memory.

**Off a drive** without a PC: `TYPE` a text and let the terminal keep what it shows, or
`DUMP` anything as hex.

## On the simulator page

[`simulator/index.html`](../simulator/index.html) runs the same ROM at the machine's own speed.
The +8 and +1 toggles choose ROM bank 9, and `A>` is there a second later: the page comes with the
card that `tools/build_cpm.py` makes.

- **The list of programs is CP/M's while CP/M runs.** Picking one types its command, as you
  would, a key at a time when the machine asks for one. If CP/M is not at its prompt it is
  started again first. "LANDER" types `D:` and
  `B8SZ BASIC.B8S LANDER.BAS`.
- **A file from the PC or the phone goes on to drive A:** with "Open a file", or by dropping
  it on the screen. A `.COM` file dropped while another language runs goes to CP/M.
- **The buttons by the card are for one part of it,** picked in the list beside the switch:
  a folder, one of CP/M's drives, or the whole card. "Add a file" puts one there, "Save
  the file" brings the picked one back as a file, and "Delete it" takes it off. A text goes on
  and comes off as `tools/card.py` has it, and anything else as whole records.
- **Your own files can be on a drive from the start:** a folder `cpm\E` in `VMH11-files` is drive E:, and `cpm\E3` its area 3.
  [How](../simulator/README.md#folders-that-are-cpms-drives).
- **The list shows every user area.** A file of another area than 0 has its number in front: `3:NOTE.TXT`.
- **When a drive is changed that way while CP/M runs,** the page presses Ctrl-C for you if
  CP/M is at its prompt, since CP/M would otherwise find its directory changed. If a
  program is running it says so, and you press it.
- **"Format" puts that part back as it was at the start:** a folder with the page's files, drive A: with
  CP/M and its programs, B: to D: with what came on them, the others empty. It asks first, by its own label.
- **"Save the image" and "Open an image" are for that part too.** A drive's image is the drive
  alone, from its first sector to the last one used: a few hundred K, and other CP/M tools read
  it with no offset. The whole card would be 960 MB, nearly all zeros, so it comes packed, as `CARD.IMG.gz`.
- **What is kept between visits:** the browser keeps the files on a drive that are not as the page came, where it lets a page keep
  anything. So a newer page, with other files of its own, has yours too. Of the rest of the card it keeps the sectors that differ.
- **Where a page may save only some kinds of file** (on claude.ai, for one), `PIP.COM` comes out as
  `PIP.COM.txt`. The page takes it back under either name.
- **One card for all the ROMs.** What BASIC saved is still there after a visit to CP/M, and the
  other way round.

## How long things take

From the model. The card's own time, which a real card adds, is not in these.

| | |
|---|---|
| Power-on to `A>` | 0.9 s |
| A program ends with a warm start, or Ctrl-C, to `A>` | 0.9 s: 12 sectors of CP/M, and then CP/M reads the directory of A: |
| `DIR`, 17 files | 0.2 s |
| Load a program of 16K | 0.7 s, with the return to `A>` |
| `TYPE` | 1,700 characters a second: a full screen in little more than a second |
| `STAT` | 1.5 s |
| `ASM HELLO`, 16 lines | 2.7 s |
| `LOAD HELLO` | 0.5 s |
| `ASM BIG`, 21,072 bytes of source, with its listing | 36 s |
| `PIP`, a copy of 7,424 bytes | 2.4 s, with loading `PIP` |
| A sector of the card | 14 ms to read, 16 to write, and what the card itself takes |
| `B8S MANDEL.B8S` | 1.6 minutes. In ROM bank 0 the same picture takes a few seconds: there B8Script is this machine's own code |
| `LANDER.BAS` read into Tiny BASIC, and run as far as its first question | 65 s. Three languages deep |
| `TREK.BAS`, the same, which is twice as long | 3.2 minutes |

[`z80.md`](z80.md#how-fast-it-is) holds its programs against a Z80 at 2 MHz.

## Building it

```
tools/build_roms.sh                             banks/computers/cpm-z80/z80.asm to z80.bin and z80.lst beside it, and into banks/shared/flash.bin as ROM bank 9
python3 tools/build_cpm.py --clone ../B8Script CARD.IMG     the card
python3 tools/build_simulator.py --clone ../B8Script        the ROM and the card into the simulator page
```

| File | |
|---|---|
| [`z80.asm`](../banks/computers/cpm-z80/z80.asm) | The ROM's source: the BIOS's calls, the card, start-up. It takes in the Z80, [`shared/z80.asm`](../banks/shared/z80.asm) |
| [`banks/computers/cpm-disk/`](../banks/computers/cpm-disk) | CP/M itself: the CCP and the BDOS in source, `bios.asm`, Digital Research's nine programs, the licence, and where each came from |
| `tools/asm80.py` | A small 8080 assembler, for the three sources in `banks/computers/cpm-disk/` |
| `tools/card.py` | The card's image: CP/M on to it, and files on and off its sixteen drives, beside our own files |
| `tools/build_cpm.py` | The ready card: what goes on drive A: is listed at its top |
| `tools/cpm_bench.c`, `tools/test_z80.py`, `tools/test_cpm.py` | The tests |

The numbers that say where things are, in memory and on the card, are in three places:
`z80.asm`, `bios.asm` and `tools/card.py`. The tools stop if they do not agree.

## Testing it

```
python3 tools/test_z80.py --clone ../B8Script              everything but ZEXDOC: two minutes
python3 tools/test_z80.py --clone ../B8Script pip ed       only these
python3 tools/test_z80.py --clone ../B8Script use          the times on this page
python3 tools/test_simulator.py                            the page's machine against the model, with CP/M too (needs node)
```

`tools/cpm_bench.c` holds the ROM's Z80 against [a second one](z80.md#testing-it) at every instruction, CP/M's own code as much as the programs. On top of that, what
CP/M prints must be what the same keys give on the second Z80 alone, where the BIOS is a few
lines of C, and the card afterwards must be the same card, sector for sector.

| Test | |
|---|---|
| `ccp` | `DIR`, `TYPE`, `REN`, `ERA`, `SAVE`, `USER`, another drive |
| `path` | From area 3 of A: and of B:, `STAT` and `DUMP` off A:, area 0. What is nowhere gets its `?` |
| `b8s`, `tinybas`, `listing`, `games` | B8Script runs `PI` and `SIEVE`. Tiny BASIC in it, with `TREK.BAS` typed in, listed, run and played. `LANDER.BAS` read from its file, and landed. Super Star Trek |
| `pip`, `asm` | Copies that are the same byte for byte. `ASM`, `LOAD`, run, `DUMP` |
| `ed`, `ddt`, `submit`, `stat` | A file made and changed in `ED`. `DDT` lists, dumps, traces with `RST 7`, changes a byte. `SUBMIT` with a parameter, and with `XSUB`. `STAT` has the drive's numbers right, and read-only works |
| `drives` | C: and D:: programs copied there, run from there, copied back. And E:, L:, M: and P: |
| `fulldir`, `fulldrive` | 512 entries: `NO SPACE`. One block left: `NO DIRECTORY SPACE`, `DISK WRITE ERROR`, and 8 MB untouched |
| `power`, `reset`, `nocard`, `pulled` | Files over a power-off. The reset button. No card, and a card with no CP/M: `Card?`. The card pulled out in the middle of a read |
| `swap` | One card changed for another, at the prompt and with a record waiting: the new card has only its own files |
| `lost` | A card that stops taking sectors: `Not written`, `Bad Sector` |
| `slow` | A card that is busy for half a second after each sector it is given. One that is never ready is asked for more than a second |
| `paste` | A hex file pasted at 115,200 baud with flow control, and `LOAD`: nothing lost. With a terminal that sends 4 more after it is told to stop, too |
| `own` | BASIC's files on the same card are as they were |

The tests run side by side, as many as the PC has processors. [`z80.md`](z80.md#testing-it) has the rest: the Z80 itself, Turbo Pascal, BBC BASIC and B8Script.

The page was tried in a browser, with `tools/test_page.js`: CP/M started, `ASM`, `LOAD` and a run from the
menu, a file put on drive A: and typed by CP/M, files and a drive's image taken off, BASIC
saving a program between two visits to CP/M, `TREK` from the menu, and a phone's
screen, upright and sideways.

## What was not tested

- **A real card, and the board.**
  [`sd-card.md`](sd-card.md#untested-and-what-to-check-first-on-the-bench) lists what to check first.
  A sector is read here at 369 kHz, where `sd.asm` clocks the card at 199.
- **From the fuses.** The ROM ran in the model and on the page. `tools/sim.py` would take
  days for one `DIR`. The model is proved against the fuses by `tools/compare.py`, with ROMs
  of random bytes, and that covers every instruction this ROM uses.
- **Microsoft's BASIC,** and any program that is not on the ready drive or among the tests.
- **A card that fails only now and then.** The tests have one that is pulled out, one that is
  changed, and one that stops taking sectors altogether.
- **A terminal other than the page's,** and its flow control. The model's terminal stops at
  once, or after 4 more characters.
