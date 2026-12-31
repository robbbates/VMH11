# CP/M 2.2

ROM bank 8 makes VMH11 an 8080 that runs CP/M 2.2 from the SD card. Set the toggles for bank 8,
put in a card with CP/M on it, and the terminal shows `A>`.

It is the real CP/M. The command processor and the file system are Digital Research's own code,
loaded from the card, and so are `PIP`, `STAT`, `ED`, `ASM`, `LOAD`, `DDT`, `DUMP` and
`SUBMIT`. What the ROM holds is an 8080, written in this machine's instructions, and the
few things that 8080 code cannot do here: take a key, send a character, and move a record
of a file to or from the card. The source is [`cpm.asm`](../banks/computers/cpm-8080/cpm.asm), and it is
written to be read: the 8080's instructions by kind, then the BIOS, the card and start-up.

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
- [How it works inside](#how-it-works-inside): [one instruction, from its fetch to the next](#one-instruction-from-its-fetch-to-the-next)
- [Building it](#building-it), [testing it](#testing-it), and [what was not tested](#what-was-not-tested)

## Starting it

```
python3 tools/build_cpm.py --clone ../B8Script CARD.IMG     a card's image: CP/M, and a ready drive A:
dd if=CARD.IMG of=/dev/sdX                                  on to a real card (Linux: any program that copies images will do)
```

The image is 800 MB, nearly all of it zeros. With a name that ends in `.gz` it is packed, and Raspberry Pi Imager and balenaEtcher take it as it is.
`CARD.IMG.LICENSE.txt` is written beside it, and should go wherever the image goes.
[`banks/computers/cpm-disk/README.md`](../banks/computers/cpm-disk/README.md) lists what is on drive A: and where each file came from.
The card is also one of ours, formatted and empty, so [B8Script](https://github.com/robbbates/B8Script) and BASIC can save on it:
[one card does for all of them](#the-drives).

On the board, hold RESET, set the toggles for ROM bank 8 (only +8 on), and let go.
What a person sees:

| | After |
|---|---|
| `CP/M 2.2 on VMH11`, and `A>` | 0.9 s. Two thirds of it is the card: it is started, and 44 sectors are read, CP/M and the directory of A: |
| `DIR` shows the 16 files | 0.3 s |
| `STAT` says `A: R/W, Space: 7856k` | 1.6 s. It reads all of the directory and adds up |
| `ASM HELLO`, `LOAD HELLO`, `HELLO` prints `Hello from VMH11` | 3.0 s, 0.8 s, and 0.1 s |
| `D:`, and then `B8S SUPERTRK.B8S`, asks for a key to start | 0.5 s |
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
| Every 8080 instruction, with its flags | The four tests that the world uses: `TST8080`, `8080PRE`, `CPUTEST`, and `8080EXM`, all 25 parts of it, which takes 3.3 hours on the machine |
| The codes an 8080 has no name for | `$CB` is `JMP`, `$D9` is `RET`, `$DD`, `$ED` and `$FD` are `CALL`, and `$38` is `NOP`, as on the chip. The other six are [the BIOS's](#the-bioss-calls) |
| The CCP's commands | `DIR`, `TYPE`, `REN`, `ERA`, `SAVE`, `USER`, a drive's letter: each prints what a reference CP/M prints, to the character |
| Digital Research's programs | `PIP`, `STAT`, `ED`, `ASM`, `LOAD`, `DDT` with its trace, `DUMP`, `SUBMIT` and `XSUB` |
| Sixteen drives, A: to P:, of 8 MB | User numbers 0 to 15, read-only files and drives, a full directory, a full drive |
| [B8Script](https://github.com/robbbates/B8Script) for CP/M | It is on drive D: with its programs: `D:`, and then `B8S NAME.B8S`. [Tiny BASIC runs in it, and games in that](#a-game-in-basic) |
| Ctrl-S, Ctrl-C, Ctrl-P and the editing keys | They are CP/M's own. Ctrl-P's printer is not there |
| Text pasted at 115,200 baud | With flow control on in the terminal: 630 characters a second get through, and none is lost |

| Does not | |
|---|---|
| Programs for a Z80 | It is an 8080. Turbo Pascal, and much from after 1982, will not run, and `B8SZ`, `B8SE`, `BBCBASIC`, `TURBOSET` and `LITE` will go wrong: they are for [ROM bank 9, which is a Z80](z80.md). CP/M's own programs, Microsoft's BASIC and everything in B8Script's repository are 8080 code |
| `IN` and `OUT` | There are no ports. `IN` reads `$FF` and `OUT` does nothing |
| Interrupts | There are none. `EI` and `DI` do nothing, and `HLT` waits for the reset button |
| A printer, a reader, a punch | `LST:` and `PUN:` take what they are given and drop it. `RDR:` is at its end. The I/O byte is kept and not looked at |
| The top bit of a key | A key is 7 bits |
| A clock | CP/M 2.2 has none. A program that counts loops to wait is 1.1 times as fast as on a 2 MHz 8080. B8Script's `n?` counts looks at the keyboard, and here it waits 1.2 times as long as it says: its README says how to tune it |
| Typing ahead into B8Script | While it runs a program it looks at the keyboard only to see if Ctrl-C was pressed. It keeps one key that it finds so, and loses a second. Type when it is waiting |

Things to know:

- **`DIR` and `TYPE` stop at a key.** That is CP/M. So a second command typed while the first
  still prints cuts the first short.
- **It is as fast as a CP/M machine of its day:** [1.14 of a 2 MHz 8080](#how-long-things-take).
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

CP/M keeps a map of every drive in memory, a bit for each block, and that memory is taken from the programs. With four drives, blocks of 4K
and a checksum of each directory it was 1,340 bytes. Sixteen drives like that would have taken 5,360.

| Blocks of | The map of a drive | Sixteen drives, with their tables | A small file takes |
|---|---|---|---|
| 4K | 255 bytes | 4,336 | 4K |
| 8K | 128 | 2,304 | 8K |
| **16K** | **64** | **1,280** | **16K** |

So sixteen drives cost no more than four did, and a program has the same 58,630 bytes. The room that small files waste does not matter: the directory is full at 512
files, and 509 blocks hold that many.

**The checksums went,** 64 bytes for each drive. CP/M looks at them to see if a floppy was changed behind its back. Here the ROM sees it: a card that was put in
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

The 8080's memory is the machine's RAM, address for address. A program has `$0100` to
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
| `$FD00` | 256 | [The page that stores go through](#a-store-goes-through-a-page-of-ram) |
| `$FE00` | 240 | The ROM's cells: it uses 48. [The 8080's registers and flags](#the-8080s-registers-are-the-machines) are the first 16 |
| `$FEF0` | 8 | The expansion header |
| `$FEF8` | 8 | The UART |
| `$FF00` | 256 | [The sign and parity of every byte](#the-flags), for the flags |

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
| `B8S BASIC.B8S LANDER.BAS` | A moon landing: how much fuel to burn, each second. In ROM bank 9 `B8SZ` in place of `B8S` |
| `B8S BASIC.B8S TREK.BAS` | A small Star Trek |
| `B8S BASIC.B8S` | Tiny BASIC alone, at its `>`. `BYE` leaves |

**So a BASIC program runs in Tiny BASIC, which runs in B8Script, which runs on CP/M, on an 8080 or a Z80 that is a program in this machine's ROM.** That has its price:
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

It asks the ROM for a byte by the code `$10` itself, for the BIOS gives a program only seven bits of a key. `python3 tools/test_xm.py` has it talk to lrzsz's programs, as [`files.md`](files.md#tests) says of the other one.

**With a PC that can write a card.** `tools/card.py` works on an image of the card:

```
python3 tools/card.py list CARD.IMG                     every file: ours, and then each drive's
python3 tools/card.py add CARD.IMG A: PROG.COM NOTES.TXT   on to drive A:
python3 tools/card.py take CARD.IMG A:PROG.COM FOLDER    off it. A: alone takes every file of the drive
python3 tools/card.py del CARD.IMG A:PROG.COM
python3 tools/card.py cpm CARD.IMG                      CP/M itself on to a card that has none: our own files stay
```

For a card that is in use: read its first 800 MB into a file (`dd if=/dev/sdX of=CARD.IMG bs=1M count=800`),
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
The terminal must mind the UART's flow control, as for pasting a BASIC listing: 630 characters a
second get through, so 16K of program, 45K of hex, takes a minute and a quarter. With no flow control
most of it is lost. A text for `ASM` or for B8Script goes the same way: `PIP NAME.ASM=CON:`.

**On the machine itself.** `ED PROG.ASM`, `ASM PROG`, `LOAD PROG`. Or with `DDT`: put bytes in
with `s100`, leave with `g0`, and `SAVE 1 PROG.COM` keeps the first page of memory.

**Off a drive** without a PC: `TYPE` a text and let the terminal keep what it shows, or
`DUMP` anything as hex.

## On the simulator page

[`simulator/index.html`](../simulator/index.html) runs the same ROM at the machine's own speed.
The +8 toggle chooses ROM bank 8, and `A>` is there a second later: the page comes with the
card that `tools/build_cpm.py` makes.

- **The list of programs is CP/M's while CP/M runs.** Picking one types its command, as you
  would, a key at a time when the machine asks for one. If CP/M is not at its prompt it is
  started again first. "LANDER" types `D:` and
  `B8S BASIC.B8S LANDER.BAS`.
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
  it with no offset. The whole card would be 800 MB, nearly all zeros, so it comes packed, as `CARD.IMG.gz`.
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
| `DIR`, 21 files | 0.3 s |
| Load a program of 16K | 0.9 s, with the return to `A>` |
| `TYPE` | 1,500 characters a second: a full screen in a second and a quarter |
| `STAT` | 1.6 s |
| `ASM HELLO`, 16 lines | 3.0 s |
| `LOAD HELLO` | 0.8 s |
| `ASM BIG`, 21,072 bytes of source, with its listing | 40 s: 35 of them are the 8080, and 5 the card and the screen |
| `PIP`, a copy of 7,424 bytes | 2.6 s, with loading `PIP` |
| A sector of the card | 13 ms to read, 16 to write, and what the card itself takes |
| `B8S MANDEL.B8S` | 1.8 minutes. In ROM bank 0 the same picture takes a few seconds: there B8Script is this machine's own code |
| `LANDER.BAS` read into Tiny BASIC, and run as far as its first question | 59 s, and 65 on the Z80. Three languages deep |
| `TREK.BAS`, the same, which is twice as long | 2.9 minutes, and 3.2 on the Z80 |

**It runs at 1.14 of a 2 MHz 8080:** 26 steps of this machine for an 8080 instruction, over six
whole programs. An 8080 takes 4 to 18 clock periods for one.

| Program | 8080 instructions | Steps for one | Here | A 2 MHz 8080 | Speed |
|---|---|---|---|---|---|
| B8Script, `PI`, 30 digits | 6.3 million | 25.5 | 21.7 s | 24.2 s | 1.12 |
| B8Script, `SIEVE`, 1 pass | 22.5 million | 24.5 | 74.6 s | 90.6 s | 1.21 |
| `CPUTEST` | 34.2 million | 23.6 | 109.8 s | 128.8 s | 1.17 |
| `ASM BIG`, 21,072 bytes of source | 8.6 million | 30.0 | 34.9 s | 38.7 s | 1.11 |
| `PIP`, a copy of 7,424 bytes | 0.3 million | 26.7 | 1.2 s | 1.3 s | 1.09 |
| The CCP's commands | 0.5 million | 26.3 | 1.9 s | 2.2 s | 1.14 |

By kind of instruction, over the first four of those programs:

| Instructions | Of all | Steps each | 8080 clocks | Against 2 MHz |
|---|---|---|---|---|
| Jump on a flag | 24.4% | 26 | 10.0 | 1.42 |
| INR, DCR | 15.0% | 16 | 5.0 | 1.14 |
| ADI to CPI | 12.2% | 28 | 7.0 | 0.92 |
| MOV r,r | 8.3% | 13 | 5.0 | 1.42 |
| RET, and on a flag | 4.0% | 33 | 9.7 | 1.09 |
| INX, DCX | 3.8% | 14 | 5.0 | 1.30 |
| DAD | 3.2% | 23 | 10.0 | 1.60 |
| CALL, and on a flag | 3.0% | 65 | 16.7 | 0.94 |
| XCHG, XTHL, PCHL, SPHL | 2.9% | 33 | 4.2 | 0.46 |
| LDA, LHLD | 2.9% | 31 | 14.8 | 1.76 |
| PUSH | 2.7% | 57 | 11.0 | 0.71 |
| ADD to CMP, with a register | 2.5% | 25 | 4.0 | 0.60 |
| LDAX, STAX | 2.4% | 18 | 7.0 | 1.41 |
| MVI | 2.3% | 17 | 7.3 | 1.62 |
| LXI | 2.1% | 28 | 10.0 | 1.32 |
| POP | 2.0% | 45 | 10.0 | 0.82 |
| JMP | 1.9% | 27 | 10.0 | 1.37 |
| MOV r,M | 1.3% | 18 | 7.0 | 1.43 |
| The rest | 2.9% | 24 to 45 | | |

- **Going to the next instruction is 9 steps of every one,** or 11 if it has more than one byte: a
  third of all the steps.
- **Sums are slower than an 8080's,** which sets its flags for nothing. Here the answer, the number that
  went in, the carry and a note of what was done are each put away: 4 stores of 2 steps.
- **Anything with an address in it is fast against one,** because an 8080 takes 10 clocks or more.
- **Anything that stores through an address is slow,** and the stack most of all:
  [a store goes through a page of RAM](#a-store-goes-through-a-page-of-ram).

## How it works inside

Three things hold it up.

**1. The 8080's memory is the machine's RAM, address for address.** The 8080's PC is two cells,
and MAR is pointed where they say. That is why the cells and the UART are in page `$FE`:
CP/M uses page 0 to its last byte.

**2. An 8080 instruction's code is its handler's address.** `DISP` takes the RAM byte that
MAR points at and jumps to page (byte AND 31), low byte (byte), in the ROM. So code `$7E`
is done at `$1E7E`, and `$C3` at `$03C3`. There is no table to look in, and MAR is left on
the byte after the code: a number that follows the code is just `LDA M+`. The price is that
the ROM is 256 places, 32 bytes apart, and every one belongs to a code.
[How the ROM is laid out](#how-the-rom-is-laid-out) says what that does to the listing.

**3. A byte is stored through a page of RAM.** [Below](#a-store-goes-through-a-page-of-ram).

### The 8080's registers are the machine's

VMH11 has 16 registers: the first 16 bytes of page `$FE`, which instructions of one byte can reach.
All of them are the 8080's own state, for that is what every instruction touches:

| | |
|---|---|
| `$FE00` to `$FE05` | C B, E D, L H |
| `$FE06` | `CF`, the carry: `$FF` or 0 |
| `$FE07` | `TL`, a byte to hand. Between two instructions nobody needs it. To the card it is the byte on its way |
| `$FE08` to `$FE0B` | PC and SP, low byte first |
| `$FE0C` | A |
| `$FE0D` to `$FE0F` | `HX`, `ZR`, `MK`: [the flags](#the-flags) |

- **The low half of a pair comes first.** `LDA LL+` takes L into A and leaves MAR on H, and there `LMP`
  makes MAR's high half the byte at MAR and its low half A. So two instructions, 5 steps, point MAR
  at the address in a pair. That is the macro `ATPAIR`.
- **A, `HX`, `ZR` and `MK` stand side by side,** because a sum goes through them in that order: `LDA AA+`,
  `SUB M+`, `STA M+`, `STI #mark` never has to aim MAR again.
- **H is among the first eight,** which have `ADCS`: `DAD` adds to it. PC and SP are among
  the last eight, which are for pointers.

### One instruction, from its fetch to the next

`MOV A,M`: the byte at the address in H and L goes to A. Its code is `$7E`. Say the 8080's PC is
`$0150`, H and L hold `$2034`, and the byte there is `$5A`. The instruction before this one ended, as
every one does, with a `DISP`. That is where this one starts.

| ROM | Line | Steps | What it does | MAR after | A after |
|---|---|---|---|---|---|
| | `DISP JNZ` | 3 | MAR is at `$0150`. The byte there, `$7E`, goes to PC twice over: page `$1E`, low byte `$7E`. MAR moves on | `$0151` | |
| `$1E7E` | `LDA LL+` | 2 | A = L. MAR is left on the register after it, H | `$FE05` | `$34` |
| `$1E7F` | `LMP` | 3 | MAR's high half = the byte it points at, which is H, and its low half = A | `$2034` | `$34` |
| `$1E80` | `LDA M+` | 2 | The byte there | `$2035` | `$5A` |
| `$1E81` | `STA AA` | 2 | Into the 8080's A | `$FE0D` | `$5A` |
| `$1E82` | `INC PCL` | 3 | `NEXT1`: the instruction was one byte long. A = the new `PCL`, and MAR is left on `PCH` | `$FE09` | `$51` |
| `$1E83` | `LMP` | 3 | MAR is at the next instruction | `$0151` | `$51` |
| `$1E84` | `DISP JNZ` | 3 | The byte there goes to PC twice over, and the next handler starts | `$0152` | |

18 steps from one `DISP` to the end of the next, which is 2.4 millionths of a second. An 8080 at 2 MHz takes 7
clock periods for `MOV A,M`: 3.5 millionths of a second.

- **The last three lines are `NEXT1`,** and every handler ends with its own copy. `INC` is what makes it
  short: one instruction adds 1 to `PCL`, leaves the sum in A, and leaves MAR on `PCH`, which is just what
  `LMP` wants.
- **What if `PCL` comes round to 0?** Then PC has gone into the next page, and `PCH` is wrong. `DISP JNZ`
  jumps only if A is not 0, and A is the new `PCL`. If it is 0, nothing happens, and the line after
  it, `JMP NEXTC`, goes to add 1 to `PCH` and do the same again. So the test costs no steps: it is
  the jump itself.
- **An instruction of two or three bytes** ends with `NEXT 2` or `NEXT 3`: `LDA #2`, `ADDS PCL`, `LMP`,
  `DISP JNC`, 11 steps. There the carry says that PC went into the next page.
- **A byte that follows the code is where MAR is already.** `MVI A,n` is `LDA M+`, `STA AA`,
  `NEXT 2`.

### A store goes through a page of RAM

`MOV M,A` is the other way round, and it is harder. To store A's byte at the address in H
and L, MAR needs H and L while this machine's A is busy holding the byte. MAR's low half can
come from a register. Its high half can only come from A, from the ROM, or from the RAM byte MAR
points at. So the high half is first put in RAM, in a page kept for that, at the place the
low half names:

```
        LDA HH          ; the macro PLANT:
        LML LL,#>SCR    ;   MAR's low half = L, its high half = the page SCR, which is $FD
        STA M+          ;   H is planted at $FD00 + L
        LDA AA          ; the byte to store
        LML LL,#>SCR    ; the macro ATPLANT: there again,
        LMH M+          ;   and MAR's high half = the byte there, which is H. MAR is the address in H and L
        STA M+
```

16 steps, and 9 more for `NEXT1`. Everything that stores through an address does this:
`MOV M,r`, `STAX`, `STA`, `SHLD`, and `PUSH`, `CALL` and `RST`, which store two bytes
at SP. That is why `PUSH H` is 43 steps and `CALL` 67. `INR M` and `DCR M` need no page: `INC M+` and `DEC M+`
change a byte where it is.

### The flags

The 8080 sets its five flags in nearly a third of all instructions, and few of them are ever looked
at. So they are not worked out. An instruction only puts away what they can be told from:

| Cell | |
|---|---|
| `ZR` | The answer. It is 0 if the zero flag is on, its top bit is the sign flag, and its parity is the parity flag |
| `CF` | `$FF` for a carry, or 0 |
| `MK` | What was done: an add, an add with a carry, a subtract, one more, one less ... |
| `HX` | And with which number |

So `JZ` is `LDA ZR` and a jump, and `JC` is `LDA CF` and a jump. Parity is looked up: page
`$FF` has, for every byte, 4 if its parity is even, with the sign bit and bit 1 beside it.
Start-up fills that page. `PUSH PSW` reads the same table and has most of the 8080's flag byte
at once.

**The half carry** is what `MK` and `HX` are for. It is the carry from the low four bits to the high four, and only
`DAA` and `PUSH PSW` ever ask for it. It can be told afterwards. Say `$38` and `$2A` were added: the answer is `$62`. Its low digit,
2, is less than the digit that was added, `$A`: so it went round, and there was a half carry. If a carry was added too, there was one also
when the two digits are the same. For a subtract an 8080 adds the other number with all its bits turned over, so the same holds with
that digit turned over. `INR` added 1, and `DCR` 15. The routine `HALF` does this, and `MK` is made so that it holds all
that `HALF` needs: whether the number is in `HX`, whether a carry came in, and what to turn over.

**`POP PSW` can ask for flags that no answer gives,** zero and minus at once. Programs do that to hand a byte about, and
`8080EXM` to test the flags. For flags that a sum can leave there is an answer that has them, and `ZR` gets that. For others `ZR` and `MK` are 0, and
`HX` holds the flags' byte itself. A jump on the sign or the parity looks for that, but only when `ZR` is 0.

### Jumps, calls and the stack

A jump has its address behind its code, low byte first, and needs both bytes in the cells of PC. A byte can only go to a cell by way of
MAR, so after the low one MAR is pointed at the code again for the high one. Then PC is in A and in MAR, and only `DISP` is left: 27 steps for `JMP`.

**A jump on a flag** has to look at the flag, and that moves MAR too. So which comes first, the low byte or the test? The byte first
costs 4 steps for nothing if the jump is not taken, and saves 7 if it is. `JNZ` closes loops, and in CP/M's own programs it is mostly taken: there the byte comes first.
`JZ`, `JC` and `JNC` mostly look for something seldom: there the test does.

| | Taken | Not taken |
|---|---|---|
| `JNZ` | 31 | 19 |
| `JZ`, `JC`, `JNC` | 38 | 15 |

`LDA nn` has a shorter way to the address after its code. With the low byte in A, MAR is
already on the high byte: that is what `LMP` wants. Two instructions, 5 steps. A jump cannot use it, because it has to
leave the address in the cells as well.

`RET` takes two bytes off the stack, and is 34 steps. SP's low byte going past the end of a page is one
return in 128: then `INC SPH`, and MAR is pointed again.

### The BIOS's calls

CP/M asks 17 things of a BIOS, through 17 jumps at `$F400`. Fourteen of them are 8080 code
that came from the card ([`bios.asm`](../banks/computers/cpm-disk/bios.asm)): which drive, track and sector,
where a record is to go, and the tables that describe a drive. So the drives can change
with no change to the ROM. What is left needs the ROM, and each is one byte in that code: a
code that the 8080 has no instruction for. The ROM's 8080 handles it at that code's place,
like any instruction.

| Code | In `bios.asm` | The ROM |
|---|---|---|
| `$08` | `const` | Is a key waiting? First, a changed sector goes to the card |
| `$10` | `conin` | Wait for a key. The same first. All eight bits come, and the BIOS takes the top one off |
| `$18` | `conout` | Send the character in C |
| `$20` | `read` | A record of 128 bytes from the sector in memory. The 8080 code has left the sector's number in H and L, where the record goes in D and E, and which quarter of the sector in B and A |
| `$28` | `write` | A record to it. C says whether it is the directory |
| `$30` | in `wboot` | Start the card, and read CP/M from it again |

A real 8080 takes those six codes for `NOP`, so a program that used one would go wrong here.
No program does: they have no name.

### The card

The card's routines are [`sd.asm`](../banks/shared/sd.asm)'s way of doing it, which
[`sd-card.md`](sd-card.md#what-goes-over-the-wires) walks through: the same four pins of the UART, the same
four steps to start a card, a bit at a time. They are written again in `cpm.asm`, because
every piece of this ROM has to fit between the instructions' places, and they differ in three ways:

- **No directory of ours.** A sector is read into the two pages at `$FB00`, or straight to
  where CP/M runs, and nothing looks for our mark.
- **The eight bits of a byte are written out,** not looped over: 23 steps a bit, which is
  321 kHz, and 20 where a sector is read and nothing is sent, which is 369. `sd.asm` takes 37.
  A sector is read in 13 ms. A wait for the card is counted in bytes, so here it is counted to 20,480: 0.6 seconds, for a big
  card may take half a second to write a sector. And a card may take a second to start: it is asked for 1.3.
- **A failure does not print.** Whoever asks for the card first says where to go if it fails
  (`R_FAIL`), and CP/M does the talking.

### Starting

A reset starts the ROM at address 0, and address 0 is also the place of the 8080's code 0,
`NOP`. So the handler at 0 looks first. The UART's line
control register is 0 after a reset and at no other time, since start-up sets it.

Start-up sets the UART as the other ROMs do, fills the flags' table, starts the card, and reads
12 sectors from sector 524,288 to `$DE00`: the CCP, the BDOS and the BIOS. If the first byte
there is not a jump, the card has no CP/M, and it says `Card?`. Then the 8080's PC is set to
`$F400`, the BIOS's first jump, and the 8080 runs.

### How the ROM is laid out

Every one of the 256 places belongs to an 8080 code, and a place is 32 bytes. `MOV A,M` takes
10 of its 32, and `CALL` needs 38. And the BIOS, the card and start-up, 1,200 bytes, have
no place at all. So what does not fit goes on somewhere else after a jump, and everything
else is cut to fit what the handlers leave.

The assembler does that. In the source every handler says which place is its own, and every
other piece says that it may stand anywhere:

```
        PLACE $7E               ; MOV A,M
        MOVFROM AA
        ...
        LOOSE
SDRD:   LDA #$51                ; command 17
        CALL SDCMD
        ...
```

So the source is in an order for reading: the 8080's instructions by kind, with a line on
each kind, and the listing, [`cpm.lst`](../banks/computers/cpm-8080/cpm.lst), is in the same order, with the
address each line was put at. Where a piece was cut, the listing shows the jump that was
put in, `+ JMP ON12`, and the rest goes on at `+ ON12:`, wherever that is. After the
last line that stands in a place it says how many of the place's bytes are not used.
[`instruction-set.md`](instruction-set.md#places) has the rules, and the top of
`tools/asm.py` how pieces are chosen.

A cut costs 3 bytes, and 3 steps, or 2 if the rest is in the same page. 7 were made. Only `CALL`, `XTHL`,
`DAA`, `PUSH PSW`, `POP PSW` and the two for a record are longer than their places, by one cut each: every other handler is whole. The pieces
that have no place, such as the card's, do not have to be cut: what is too long for a gap between two handlers goes above `$2000`, where no place is.

| Bytes | |
|---|---|
| 2,252 | The 8080's 244 instructions, and the six codes that an 8080 takes for another |
| 1,517 | `NEXT1` and `NEXT`, at the end of every handler: 6 bytes, or 8, and the two pieces they lead to |
| 377 | The BIOS's calls: the console, a record to or from the sector in memory, `Not written` |
| 591 | The card: start it, read a sector, write one |
| 169 | Start-up, loading CP/M, and `Card?` |
| **4,927** | 11,457 are free, 8K of them above the last place |

**What the free bytes cannot buy.** Every handler already ends with its own `NEXT`, and all but the
rare ones do all of their work themselves. The card's bits are written out one by one.
What is slow now is slow by the shape of the machine, not for want of bytes: a store needs
its page, and a jump has to point MAR at its own code a second time. And most of the free bytes are the ends of the instructions' places, a few in each.

## Building it

```
tools/build_roms.sh                             banks/computers/cpm-8080/cpm.asm to banks/computers/cpm-8080/cpm.bin and banks/computers/cpm-8080/cpm.lst, and into banks/shared/flash.bin as ROM bank 8
python3 tools/build_cpm.py --clone ../B8Script CARD.IMG     the card
python3 tools/build_simulator.py --clone ../B8Script        the ROM and the card into the simulator page
```

| File | |
|---|---|
| [`cpm.asm`](../banks/computers/cpm-8080/cpm.asm) | The ROM's source: the 8080, the BIOS's calls, the card, start-up |
| [`banks/computers/cpm-disk/`](../banks/computers/cpm-disk) | CP/M itself: the CCP and the BDOS in source, `bios.asm`, Digital Research's nine programs, the licence, and where each came from |
| `tools/asm80.py` | A small 8080 assembler, for the three sources in `banks/computers/cpm-disk/` |
| `tools/card.py` | The card's image: CP/M on to it, and files on and off its sixteen drives, beside our own files |
| `tools/build_cpm.py` | The ready card: what goes on drive A: is listed at its top |
| `tools/cpm_bench.c`, `tools/test_cpm.py` | The tests |

The numbers that say where things are, in memory and on the card, are in three places:
`cpm.asm`, `bios.asm` and `tools/card.py`. The tools stop if they do not agree.

## Testing it

```
python3 tools/test_cpm.py               everything but 8080EXM: a minute or two
python3 tools/test_cpm.py exm           8080EXM, all of it: 2.9 billion instructions, half an hour
python3 tools/test_cpm.py speed where use bytes     the numbers on this page
python3 tools/test_simulator.py         the page's machine against the model, with CP/M too (needs node)
```

**Is the 8080 right?** `tools/cpm_bench.c` holds the ROM's 8080 against a second 8080 at every
instruction: registers, flags, PC, SP, and the bytes stored. The second one was written
apart from the ROM, as plain C from what an 8080 does, and shares no code with it. Every run
of every test is checked so, CP/M's own code as much as the programs. On top of that, what
CP/M prints must be what the same keys give on the second 8080 alone, where the BIOS is a few
lines of C, and the card afterwards must be the same card, sector for sector.

| Test | |
|---|---|
| `ccp` | `DIR`, `TYPE`, `REN`, `ERA`, `SAVE`, `USER`, another drive |
| `path` | From area 3 of A: and of B:, `STAT` and `DUMP` off A:, area 0. What is nowhere gets its `?` |
| `tests`, `exm` | `TST8080`, `8080PRE`, `CPUTEST`, and `8080EXM`, whose 25 parts are run each by itself |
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

The tests run side by side, as many as the PC has processors. One part of `8080EXM`, the sums with a register, is most of it, so that takes as long as this part does.

The page was tried in a browser, with `tools/test_page.js`: CP/M started, `ASM`, `LOAD` and a run from the
menu, a file put on drive A: and typed by CP/M, files and a drive's image taken off, BASIC
saving a program between two visits to CP/M, `TREK` from the menu, and a phone's
screen, upright and sideways.

## What was not tested

- **A real card, and the board.** As for the two languages:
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
- **`IN` and `OUT`,** beyond what `8080EXM` and `CPUTEST` do with them.
