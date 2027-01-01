# Files on an SD card

[B8Script](https://github.com/robbbates/B8Script), BASIC and Lisp can keep programs on an SD card. The card is on J3, the UART's spare pins. Nothing
on the board changes: no GAL, no wire and no chip. It is still 11 chips.

The same card holds CP/M's sixteen drives, 256 MB into it: [`cpm.md`](cpm.md#the-drives) has
those, and [`z80.md`](z80.md#the-card) has CP/M's own way with the card.
From 64 MB on the card holds [the UCSD p-System's six volumes](#the-p-systems-volumes), for ROM bank 3. Zork's ROM, in bank 16, keeps its stories
and its saved games in a folder of its own: [`zork.md`](zork.md#putting-a-story-on-a-card). CHIP-8's games are [`.CH8` files, with a list](chip8.md#a-game-of-your-own). The ZX81's are [`.P` files](zx81.md#starting-it), and its own ROM lies beside them. The KIM-1's are [paper tapes with a number](kim1.md#the-card-is-the-tape). The Apple 1 in ROM bank 11 has [its own files](apple1.md#the-card) there,
and ROM bank 24 is [a file manager](files.md) that takes files from a PC over the serial line. This page is
the languages' files, the wiring, and what goes over the wires, which is the same for every
ROM that uses the card.

**None of this has been near a real card.** It runs against a card in the tools that is as
strict as the SD specification's simple text could make it: see [the card in the tools](#the-card-in-the-tools)
and [what to check first on the bench](#untested-and-what-to-check-first-on-the-bench).

## The commands

There is no operating system. Each language has its own commands and [its own folder](#the-folders), and all share the
[layout of the card](#how-files-lie-on-the-card), so one card works in all of them. These are B8Script's and BASIC's.
Lisp's are `(save "NAME")`, `(load "NAME")`, `(files)` and `(delete "NAME")`: [`lisp.md`](lisp.md#the-card).
Prolog's are `[name].`, `save(name).` and `files.`: [`prolog.md`](prolog.md#files-and-programs).
Forth's are `SAVE NAME`, `RESTORE NAME`, `INCLUDE NAME.FTH` and `DIR`: [`forth.md`](forth.md#the-card).
Smalltalk's are `Smalltalk read: 'NAME.ST'` and `Smalltalk save: 'NAME'`, which keeps all of its memory: [`smalltalk.md`](smalltalk.md#12-what-you-made-stays).

| | B8Script's editor | BASIC |
|---|---|---|
| Save the program | Type a name, then Ctrl-S | `SAVE "NAME"` |
| Load a program | Type a name, then Ctrl-O | `LOAD "NAME"` |
| List its folder | Ctrl-D | `FILES` |
| Delete a file | Type a name, then Ctrl-K | `KILL "NAME"` |
| Format a card | Neither ROM can. It is done once, from a PC or by `FORMAT.BAS`: see [below](#getting-files-to-and-from-a-pc) | The same |

- **Each language sees only its own folder,** and lists it five names on a line, so that 110 fit on a screen. [The file manager](files.md) in ROM bank 24 and [the text editor](editor.md) go into every folder.
- **A name** is 1 to 12 characters. More are cut off. Capitals and small letters are
  different letters. In B8Script the name is typed on the editor's line as a line of
  program is, and the key comes in place of Enter, the way `12` Ctrl-L lists from line 12.
  So a name can't start with a digit there.
- **A name with no dot gets `.B8S` or `.BAS`.** `GAME` is `GAME.B8S` in B8Script and
  `GAME.BAS` in BASIC. A name with another ending is kept as it is, and stays in the language's own folder.
- **Saving under a name that is there replaces that file.** Nothing asks.
- **Loading replaces the program,** and the variables and words go with it.
- **A card that is not ours is never written to.** If a card's first two bytes are not our
  mark, every command says so and stops: B8Script prints `Not formatted` and BASIC
  `?UC ERROR` (UC: unformatted card), as an error like any other. Not a byte of the card
  changes, whatever is typed next.
- **Neither ROM can format a card.** A card is formatted once in its life, from a PC or by
  `FORMAT.BAS`: see [getting files to and from a PC](#getting-files-to-and-from-a-pc). So no
  command in either ROM can wipe a card, by mistake or otherwise. (Both ROMs did format, by
  asking `Format? ` and taking `Y`. That came out to make room: 77 bytes of B8Script and 92
  of BASIC.)
- **A file is plain text,** as Ctrl-W and `LIST` print it. So a file can be read by anything,
  and a change to BASIC's tokens breaks nothing.
- **Keys typed while the card works are not lost.** They wait in the UART, which tells the
  terminal to stop when 8 are waiting, as always.

What each says when something is wrong:

| | B8Script | BASIC |
|---|---|---|
| Nothing answers: no card, or no module | `No card` | `?NC ERROR` |
| A card that counts in bytes: 2 GB or less | `Old card` | `?OC ERROR` |
| The card answered wrongly, or stopped answering | `Card failed` | `?IO ERROR` |
| No file of that name | `No file` | `?FF ERROR` |
| The folder is full: 255 files | `Card full` | `?DF ERROR` |
| The card is not ours: it has not been formatted | `Not formatted` | `?UC ERROR` |
| The program is too big to save or load | `Too big` | `?OM ERROR` on loading |

How long things take, in B8Script, from the model:

| | Seconds |
|---|---|
| Any command, on a slot with no card | 0.05 |
| List the files | 0.5 |
| Load a small program, if it is among the first 15 files | 0.1 |
| Save a small program under a name that is there | 0.1 |
| Save it under a new name | 0.6 |
| Load a program of 10,000 bytes | 0.7 |
| Load the biggest program there can be, 61,695 bytes | 3.7 |
| Save it | 4.2 |

A sector takes some 30 thousandths of a second, and looking through the whole directory is 16 of
them. In BASIC the card takes the same time, but `LOAD` stores each line as if it were
typed, which is as slow as pasting: about 3,400 characters a second. `LOAD` shows the lines as they
come, between two `OK`s.

Things to know:

- **B8Script: the program must end below `$F900`** for any card command, which is 61,695
  bytes. That is the limit the utilities have. The two pages from `$FB00` are where a sector
  of the directory is put, below the cells' page.
- **B8Script's Ctrl-O does not make CR LF of other line ends,** as Ctrl-R does. A file from
  a PC should have CR LF. The tools below see to that.
- **BASIC: a file should hold only lines with numbers.** A line with no number is run, as
  if it were typed, and the load stops there.
- **BASIC: Ctrl-C during `SAVE` stops it.** The file is then half written and has its old
  length, or none. Save again.
- **A card pulled out while it is written to** leaves that file wrong. Nothing else on the
  card is touched: every file has its own place.
- **What a program can't do: open files of its own.** It would take a command to read or
  write one sector of a named file to memory, which is most of what save and load do
  already, and a place for the name. For B8Script that is a new command letter or an
  event, and it has none to spare. For BASIC it is `OPEN`, `PRINT #`, `INPUT #` and `CLOSE`,
  which is some hundreds of bytes. There is room for it now. Neither was started.

## Wiring a module to J3

Use a micro SD module that is made for 5 V: one with its own 3.3 V regulator and a chip to
shift the levels. The common one has six pins in a row, and J3 has the same six in the same
order: the module plugs in, or goes on a straight cable. **Check the names on yours first:** GND and VCC
the wrong way around would destroy it.

| J3 | UART | Module | |
|---|---|---|---|
| 1 | | GND | |
| 2 | | VCC | +5V |
| 3 | `/DCD`, bit 7 of `MSR` | MISO, also called DO | Data from the card |
| 4 | `/DTR`, bit 0 of `MCR` | MOSI, also called DI | Data to the card |
| 5 | `/OUT1`, bit 2 | SCK, also called CLK | Clock |
| 6 | `/OUT2`, bit 3 | CS | Select: low to talk to the card |

- All three outputs are high after a reset. That is right for all of them: the card is let
  go, and the data line is at rest.
- Each pin is upside down: a 1 in the register is a low pin, and a low pin reads as a 1.
- The data is on `/DTR` and select on `/OUT2`, and not the other way round, because the bit to send is in the carry, and with the data in bit 0 `SBB #0` puts it there, with no jump.

**What to look for when buying one:**

- A 3.3 V regulator on the module (often an AMS1117-3.3). The card must never see 5 V.
- A chip that shifts the levels, such as a 74LVC125 or 74HC4050. Modules with only
  resistors work for some people and not for others.
- It should say 5 V. A bare breakout for 3.3 V boards will not do.
- The module's MISO comes out at 3.3 V. That is enough for the UART, which takes 2.0 V as high.
- The card: **SDHC or SDXC, 4 GB or more.** Older cards, of 2 GB and less, count in bytes and
  are turned away. Any size above works: all that the ROMs use together is the first 864 MB.

## How files lie on the card

A sector is 512 bytes. The card is not FAT, and a PC will not see files on it. That is
accepted: [the tools](#getting-files-to-and-from-a-pc) carry files across.

A sector's number has three bytes that count (the fourth, the highest, is always 0). **The highest of the three says whose part of the card it is,** 32 MB for each:

| | From | Whose |
|---|---|---|
| `$00` | 0 | [B8Script's folder](#the-folders) |
| `$01` | 32 MB | Not used |
| `$02` to `$04` | 64 MB | The p-System's six volumes of up to 16 MB: [below](#the-p-systems-volumes) |
| `$05` `$06` | 160 MB | FLEX's four drives, with room for 16 MB each: [`6809.md`](6809.md) |
| `$07` | 224 MB | The PDP-11's four drives, 2.4 MB each, and the PDP-8's two, 3.2 MB each: [`unix.md`](unix.md), [`pdp8.md`](pdp8.md) |
| `$08` to `$0B` | 256 MB | CP/M's sixteen drives of 8 MB: [`cpm.md`](cpm.md#the-drives) |
| `$0C` | 384 MB | Elf/OS's disk, up to 32 MB, for the 1802: [`elf.md`](elf.md) |
| `$0D` to `$0F` | 416 MB | Not used |
| `$10` to `$1A` | 512 MB | [The other eleven folders](#the-folders) |

### The folders

Each kind of file has a folder of its own, with room for 255:

| | Folder | What goes in | Who uses it |
|---|---|---|---|
| `$00` | `B8S` | `.B8S` | B8Script, and the Apple 1's `C100R` |
| `$10` | `BAS` | `.BAS` | BASIC |
| `$11` | `LSP` | `.LSP` | Lisp |
| `$12` | `FTH` | `.FTH` `.FS` `.FB` `.4TH` | Forth, with all the files that its programs make |
| `$13` | `PL` | `.PL` | Prolog |
| `$14` | `Z` | `.Z3` `.Z5` `.Z8` and so on, `.SAV` | Zork's ROM |
| `$15` | `CH8` | `.CH8`, and the list, `CHIP8.TXT` | CHIP-8 |
| `$16` | `PTP` | `.PTP` | The KIM-1 |
| `$17` | `A1` | `.A1` | The Apple 1 |
| `$18` | `TXT` | Everything else: `.ELF` and `.ST2` for [the 1802](elf.md), `.CSV`, `SHEET.SYS` and `FUNCTION.TXT` for the spreadsheet, and [the pages that Esc shows](start-pages.md) | [The spreadsheet](sheet.md). The editor and the file manager start here |
| `$19` | `P` | `.P`, and `ZX81.ROM` | The ZX81 |
| `$1A` | `ST` | `.ST` is a program, and `CHANGES.ST` the text of what is made at the prompt. `.IM` is all of the memory, saved: `LIBRARY.IM` is the library, and `IMAGE.TXT` names the one that it goes on with | Smalltalk |

- **A ROM that has one folder knows nothing of the others.** It says once, when it starts the card, which byte every sector's number begins with: two bytes of code in [`sd.asm`](../banks/shared/sd.asm). So a folder costs nothing to read, and a list shows no other language's files.
- **The file manager, the editor and the PC's tools go by the ending.** `GAME.BAS` goes to `BAS`, wherever you are. A name whose ending is not in this table stays in the folder that you are in. The table for all of them is [`folders.asm`](../banks/shared/folders.asm).
- **Why not one long list?** Finding a name means reading the directory, 16 files to a sector. With 255 files that is half a second. One list for everything would be ten times as long, and every language would show all of it.

### Inside a folder

These numbers are counted from the folder's first sector:

| Sectors | |
|---|---|
| 0 to 15 | The directory |
| 16 to 255 | Not used |
| 256 n to 256 n + 255, for n = 1 to 255 | File n: 128K of room for each, whatever its size |

And the places of the emulated machines' disks, as whole numbers:

| Sectors | |
|---|---|
| 131,072 to 327,679 | The p-System's six volumes of up to 16 MB: [below](#the-p-systems-volumes) |
| 327,680 to 458,751 | FLEX's four drives, with room for 16 MB each: [`6809.md`](6809.md) |
| 458,752 + 8,192 d, and 4,872 on | The PDP-11's drive d, 0 to 3, 2.4 MB each: [`unix.md`](unix.md). The last of them ends at 238 MB |
| 491,520 + 8,192 d, and 6,496 on | The PDP-8's drive d, 0 and 1, 3.2 MB each: [`pdp8.md`](pdp8.md). For `tools/card.py` they are `OS8-0:` and `OS8-1:`. The last of them ends at 247 MB |
| 524,288 + 16,384 d, and 16,384 on | CP/M's drive d, 0 to 15 |

**A folder's directory** is 256 entries of 16 bytes. Only the first half of a sector holds
entries, 16 of them, and the second half is not used. Entry n is in sector n / 16, at byte
16 x (n mod 16). **Entry 0 is not a file: it is the mark.** The folder's first two bytes are
`B` and `1`: ours, and layout 1. The rest of entry 0 is 0.

An entry:

| Bytes | |
|---|---|
| 0 to 12 | The name, 1 to 12 characters, and a 0 after it. What follows that 0 is not looked at. **A first byte of 0 means the entry is free** |
| 13, 14, 15 | The file's length in bytes, low byte first: 0 to 131,072. [The third byte](#a-length-of-three-bytes) was 0, to spare, until Zork's stories came |

**File n is always in the same place,** so nothing is ever in pieces and there is no map of
free space. Its bytes start at sector 256 n and run on. **After a file's last byte comes a
byte 0,** which is not counted in its length. Both ROMs lean on that 0 when they load. What
follows it in the file's last sector may be anything. (A file that fills all of its 128K has
no room for that 0, and has none. Neither language can load such a file anyway. And a program that the
ZX81 saved has any byte there: its length alone says where it ends.)

- To delete is to put 0 in the entry's first byte.
- To save under a name that is there is to write the file again, in the same place.
- To save under a new name is to take the first free entry, counting from 1.
- To format is to write 16 sectors of 0, and the mark last, in each of the twelve folders. `FORMAT.BAS` and the tools do
  that. The ROMs never do.

Text has CR LF at the end of each line.

### The p-System's volumes

ROM bank 3 runs the [UCSD p-System](pascal.md), which numbers its disks: units 4, 5, 9, 10, 11 and 12. Each is a stretch of the card,
from sector 131,072 on, 32,768 sectors (16 MB) apart. A block of the p-System's, 512 bytes, is a sector of the card.

| Unit | Its first sector | In bytes from the card's start | On the card that the readme's commands make |
|---|---|---|---|
| 4 | 131,072 | 64 MB | `SYSTEM:`, which it starts from |
| 5 | 163,840 | 80 MB | `UTILITY:` |
| 9 | 196,608 | 96 MB | your own work |
| 10 | 229,376 | 112 MB | free. On the simulator page: programs |
| 11 | 262,144 | 128 MB | free |
| 12 | 294,912 | 144 MB | free |

**So a card has to hold 327,680 sectors, 160 MB, for all six.** With only units 4, 5 and 9 it is 112 MB. Every card that these ROMs
take is bigger than 2 GB, so any of them has room.

The other ROMs never come here, and the p-System never goes anywhere else.
What a volume looks like inside is at the head of [`tools/psystem.py`](../tools/psystem.py). `tools/card.py` knows them by their numbers:

```
python3 tools/card.py add  CARD.IMG 4: banks/languages/pascal/psystem/mended.vol     a whole volume on to the card, as unit 4
python3 tools/card.py add  CARD.IMG 5: banks/languages/pascal/psystem/utility.vol
python3 tools/card.py new  CARD.IMG 9: WORK                   an empty one, of 2 MB, with that name
python3 tools/card.py add  CARD.IMG 9: SQUARE.PAS             a file on to it: a PC's text becomes the p-System's
python3 tools/card.py take CARD.IMG 9: FOLDER                 every file off it, texts as a PC has them
python3 tools/card.py take CARD.IMG 9: WORK.VOL               the whole volume as one file
python3 tools/card.py del  CARD.IMG 9:SQUARE.TEXT             one file off it
python3 tools/card.py list CARD.IMG                           everything on the card
```

### A length of three bytes

A file has room for 128K, and its length was two bytes: 65,535 at the most. A story for
[Zork's ROM](zork.md) is longer than that, and Zork I is 86,838 bytes. (A story of version 5 or
8 can be longer still, and it goes on in parts of 128K, as [Getting files to and from a PC](#getting-files-to-and-from-a-pc) says.) So byte 15 of an entry, which
was always 0, is the length's third byte. A file under 64K is stored exactly as it was.

- **The tools and the simulator page read and write all three bytes.** So does Zork's ROM,
  when it saves a game. It never reads a length: a story says in its own header how long it is.
- **B8Script's, BASIC's and Lisp's ROMs store a 0 in the third byte when they save,** since no
  file of theirs is as long as 64K. They never look at it. So a file has its own length, even
  in an entry that was a story's. (For a day they left the byte as it was, and a file saved where
  a story had been looked 65,536 bytes too long to the tools. One like that is put right by
  saving it again.)
- **They never see a story,** for it is in Zork's folder. If a file that long gets into their own, under a wrong name,
  they list it like any other, and load what is before its first byte 0. `tools/test_zork.py others` plays that through.

Why so much room, and so little packed:

- **A sector's number is the folder, the file, and then the sector in it,** one byte each, so nothing is
  multiplied or shifted to find a sector.
- **Entries only in a sector's first half** means one byte says where an entry is.
- **The mark is in the directory's own entry,** entry 0, which could never be a file: file 0
  would be the directory itself.
- **A name ends with a 0** so that two names are held together until one ends, and a free
  entry is found by the same loop: it is the one whose name is no name.

## Getting files to and from a PC

Two tools know the layout, and a card's **image**: the card's sectors from the first one on,
up to the last that holds something. The last folder begins 832 MB into it, so it is some 864 MB long, and nearly all
of that is zeros. Packed, as `CARD.IMG.gz`, it is as big as what is in it, and a megabyte more.

- **[The simulator page](../simulator/index.html)** has a card in its machine, under the
  screen: in or out, a list of its files, add a file from the computer or phone, save one
  to it, delete, format, and the card saved or opened as an image. The list beside the
  switch says which part of the card all that is for: a folder, one of CP/M's drives,
  one of the p-System's units, or the whole card. The card is kept in the browser between visits where the browser allows.
- **`tools/card.py`** makes an image from a folder, takes one apart, lists it, or puts files
  on a card that is there and takes them off:

```
python3 tools/card.py make CARD.IMG.gz FOLDER         a new card with every file of that folder on the PC
python3 tools/card.py make CARD.IMG.gz                a new card with nothing on it
python3 tools/card.py take CARD.IMG.gz FOLDER         every file off it: FOLDER/BAS/GAME.BAS and so on
python3 tools/card.py list CARD.IMG.gz
python3 tools/card.py add CARD.IMG.gz FILE ...        each into the folder that its ending says
python3 tools/card.py add CARD.IMG.gz CH8/ FILE ...   or into this one
python3 tools/card.py del CARD.IMG.gz NAME ...
```

With a drive's letter, `A:` to `P:`, `add`, `take` and `del` work on one of CP/M's drives,
and `cpm` puts CP/M itself on a card: [`cpm.md`](cpm.md#getting-a-program-on-to-a-drive-and-off-it).
`make` and "Format" leave CP/M's part of a card as it is.

**Formatting a card.** The ROMs can't, so it is done here, once for each card.
Without a folder, `make` gives a card with nothing on it: the mark in each of the twelve folders, and zeros.
**Written to a card, that formats it.** `tools/EMPTY.IMG.xz` is one ready made, 124K long. Afterwards a PC
finds nothing it knows on the card and offers to format it: say no.

**With no PC that can write a card,** `FORMAT.BAS` does the same from the machine
itself, by `POKE` to the UART's pins, in under two minutes. It is also the card's rules in a form that is
easy to read. On a new card it can't be loaded from the card, so paste it in.

**A card from before the folders `P` and `ST` were there** goes on working, but the ZX81 says `No folder P`, and Smalltalk `no folder ST on the card`.
`FORMAT.BAS` with the answer `P` or `ST` makes that one folder, in some ten seconds, and leaves all the others as they are.

To put an image on a real card, use a program that writes an image to a card: Raspberry
Pi Imager's "use custom" and balenaEtcher take a `.gz` or `.xz` as it is. On Linux:
`xz -dc CARD.IMG.xz | dd of=/dev/sdX bs=4M`, or `gzip -dc` for a `.gz`. **Be sure of the device: this writes over whatever is there.**
To take the files off a real card, read its first 864 MB to a file
(`dd if=/dev/sdX bs=1M count=864 | gzip > CARD.IMG.gz`) and open that.

Both tools store a file whose name ends in `.B8S`, `.BAS`, `.LSP`, `.ST` or `.TXT` as text: CR LF at the
end of every line, the last one too. Any other file goes on as it is, and so do Zork's
stories and saved games (`.SAV`). A story longer than 128K goes on in parts of 128K, one file
each: `NAME.Z8`, then `NAME.Z8B`, `NAME.Z8C` and `NAME.Z8D`. Its name is the file's own, 8
letters at the most, and `.Z` and its version. A `.zblorb` is unpacked to its story, the same
way, and `del` of a story takes its parts off too. The simulator page does all of this the same
way. `python3 tools/card.py make CARD.IMG banks/games/zork/stories` makes a
card with the three Zorks on it.

## What goes over the wires

The source is [`sd.asm`](../banks/shared/sd.asm), which B8Script, BASIC, Lisp, Zork and the file manager include. This is all of it,
from the bottom up. ROM bank 9 has the same routines written again, with the eight bits of
a byte one after another and no loop: [`z80.md`](z80.md#the-card) says why. Zork's ROM, in bank 16,
reads a story's sectors by a loop of its own that is written
out in the same way: [`zork.md`](zork.md#a-story-of-512k-in-a-machine-that-sees-64k).

### One bit

Three wires go to the card and one comes back. The card takes our bit **as the clock
rises**, and changes its own bit **as the clock falls**.

Everything we send is a store to the UART's `MCR`, and each bit is two stores:

| `MCR` | bit 5 and bit 1 | bit 3 | bit 2 | bit 0 |
|---|---|---|---|---|
| | Flow control: always 1 | Select: 1 is low, the card is held | Clock: 1 is low | Data: 1 is low, a 0 bit |
| First store, to send a 1 | `$22` | 1 | 1 | 0: `$2E` |
| Second store | `$22` | 1 | 0 | 0: `$2A` |
| First store, to send a 0 | `$22` | 1 | 1 | 1: `$2F` |
| Second store | `$22` | 1 | 0 | 1: `$2B` |

The first store puts the clock low and our bit on the data line, both at once. The second
puts the clock high, and the card takes the bit. With the card let go, bit 3 is 0 and the
four numbers are `$26` `$22` `$27` `$23`.

The card's own bit is bit 7 of `MSR`, upside down. We read it just before our first store,
so it has had a whole bit's time to settle.

```
SDX1:   LDA MSR         ; the card's bit, upside down, is bit 7,
        ADD A           ;   and now it is in the carry
        LDA SDS         ; the byte we are sending
        ADC A           ; the card's bit in at the bottom, our next bit out to the carry
        STA SDS
        LDA SDSEL       ; $2F: flow control, select low, clock low, data low
        SBB #0          ; a 1 to send takes one off: data high
        STA MCR         ; the clock falls, and our bit is on the line
        AND #$FB
        STA MCR         ; the clock rises: the card takes it
        LDA SDB         ; eight times
        ADD A
        STA SDB
        JNC SDX1
```

One cell, `SDS`, is both the byte going out and the byte coming in. It goes round through
the carry nine times: eight in the loop, and once more after it for the card's last bit.
The first bit that came in was read before any clock and means nothing, and that ninth
turn pushes it out again. What is left is the card's byte, upside down, and one `XOR #$FF`
puts it right.

**The clock.** One bit is 36 steps, and a step is 135.6 ns: 4.9 millionths of a second,
which is **205 kHz**. (It is 37 steps if the loop happens to lie over the end of a page of the ROM. In B8Script's ROM and in BASIC's it does not.) A card must be started at 400 kHz or less, and may be run faster
afterwards. This runs at the one speed always. The clock is low for 5 steps, 0.68
millionths of a second, and high for the rest.

**Fetching a byte is sending `$FF`:** our line stays high and the card does the talking.
And with the card let go, sending `$FF` gives it clocks that it does nothing with.

### One command

A command is six bytes, with select low: the command's number with `$40` added, four bytes
of argument, and a checksum. They are in six cells, `C0` to `C5`. Then the card answers,
after a byte or more of `$FF`: its answer is the first byte that is not `$FF`.

Before each command, **40 bytes are fetched and dropped** with the card as it was left.
That does four jobs with one loop:

- The first time, the card is let go, and they are the 74 clocks or more that a card wants
  before its first command.
- They fetch what is left of the last answer, when that was longer than a byte.
- They are the gap that a card wants between one answer and the next command.
- They are the pause between two tries at starting a card.

**Every wait has an end.** A wait for an answer is 16,384 bytes long, which is 0.7 seconds.
With no card, the data line is pulled high and reads as `$FF` for ever, so the first
command's wait runs out: `No card`.

The ROMs that look for [their page](start-pages.md) at every power-on must not take so long over an empty slot. In them,
built with `HOWTO`, the wait for command 0 is 1,024 bytes at the most, 0.05 seconds. The standard gives a card 8 bytes for
that answer. For what may truly take long, a sector, the same few instructions make it 1.4 seconds.

### Starting a card

| | Sent | The answer |
|---|---|---|
| | Select high, 40 bytes of `$FF`: 320 clocks | |
| Command 0, "go idle" | `40 00 00 00 00 95` | `01`: idle. With select low, this command also means "talk in this simple way" |
| Command 8, "3.3 volts" | `48 00 00 01 00 D5` | `01`, and then `00 00 01 00`: what we sent. An old card answers `05`, "no such command" |
| Command 55, "the next one is of the other set" | `77 40 00 00 00 D5` | `01` |
| Command 41, "start, and I can count in sectors" | `69 40 00 00 00 D5` | `01`: not yet. `00`: ready |
| | 55 and 41 again, until `00`: up to 255 times, which is a second | |
| Command 58, "what are you?" | `7A 00 dd 00 00 D5`. `dd` is the ROM's folder: it is set by now, and the card does not look at it | `00`, and then four bytes. Bit 6 of the first is 1 for a card that counts in sectors |

- **The two checksums that are looked at** are command 0's `95` and command 8's `D5`.
  The card stops looking after that, so `C5` is left as it is. Its last bit has to be 1.
- **Command 8 has a byte of our choosing,** which comes back. It is usually `AA`. Here it is
  `00`, so that only one cell has to be put back to 0 for command 41.
- **The answer to command 8 is not looked at.** A card of the first kind does not know the
  command. It starts all the same, and then command 58 shows what it is.
- **The argument of command 55 is not looked at by the card,** so it is whatever the cells
  hold.

Then sector 0 is read, and its first two bytes must be `B` and `1`.

### Reading a sector

| | Sent | The card |
|---|---|---|
| | 40 bytes of `$FF`, with select high | |
| Command 17, "read one sector" | `51 00 dd ff ss D5`: `dd` is the folder, `ff` the file and `ss` the sector in it | `00` |
| | `$FF`, again and again | `$FF` until it has found the sector, then `FE` |
| | 512 times `$FF` | The sector |
| | Twice `$FF` | Two bytes of checksum, which are stored after the sector and not looked at |
| | Select high, and `$FF`: 8 clocks | |

### Writing a sector

| | Sent | The card |
|---|---|---|
| | 40 bytes of `$FF`, with select high | |
| Command 24, "write one sector" | `58 00 dd ff ss D5` | `00` |
| | `$FF`: a gap of a byte | |
| | `FE`: "the sector follows" | |
| | The sector's 512 bytes | |
| | The two bytes after the sector, in place of a checksum | Does not look at them |
| | `$FF`, again and again | A byte whose low five bits are `00101`: taken |
| | `$FF`, again and again | `00` while it writes, which may be a quarter of a second, and then not `00` |
| | Select high, and `$FF`: 8 clocks | |

Nothing is sent to a card unless the answer to the command was `00`. Otherwise the 512
bytes of a program could be taken for commands.

## The card in the tools

`tools/model.c` and `simulator/machine.js` each have a card on J3's pins, and they are the
same card. It follows the SD specification's simple text for the SPI way of talking, and it
is strict. It complains, and the tests fail, if:

- the clock rises less than 2.5 millionths of a second after it last rose, before the card has started;
- data or select changes as the clock rises, or data changes while the clock is high;
- the card is let go in the middle of a byte, or before its answer has all been fetched;
- command 0 comes before 74 clocks with select and data high, or with a wrong checksum;
- command 8 has a wrong checksum, or asks for anything but 3.3 volts;
- command 41 comes before command 8, or has a bit set that should be 0;
- a command's last bit is not 1, or a command starts while the card is still answering or busy;
- a sector is asked for before the card has started;
- a sector to write does not start with a byte's gap and then `FE`;
- a store to `MCR` loses the flow control bits.

It answers only while it is selected. It stays "not yet" for as many tries as it is told
to, takes as long as it is told to before each answer, before a sector and after a write,
can say that a write failed, can be one of the three kinds of old card, and can be pulled
out after any number of clocks and put back.

**What it leaves out:** the other way of talking to a card (the SD bus), every command but
0, 8, 17, 24, 41, 55 and 58, reading and writing more than one sector at a time, turning
checksums on, erasing, the card's own registers, and write protection. And it has no idea
of volts or of nanoseconds: only of steps.

## Testing

```
python3 tools/test_card.py              # all of it: 5 minutes
python3 tools/test_card.py driver       # every error, a slow card, a card pulled out
python3 tools/test_card.py b8s basic    # save and load, byte for byte
python3 tools/test_card.py both keys    # one card in both, a full directory, a camera's card, typing ahead
python3 tools/test_simulator.py         # and the page's card against the model's
python3 tools/test_z80.py               # CP/M's drives on the same card: see cpm.md
python3 tools/test_zork.py              # Zork's stories and saved games on the same card: see zork.md
```

- **Every error,** in both ROMs: no card, no card with a data line that reads low, each kind
  of old card, a card that never starts, one that is slower than the wait is long, one that
  will not write.
- **A slow card:** every gap before an answer that a card may take, 0 to 8 bytes; 2,000
  bytes before a sector; 5,000 bytes of busy; 200 tries to start.
- **A card pulled out at some 40 moments** of a session that saves and loads, in each
  ROM, on a card that is not ours and on one that is. Every time the machine is back at its
  prompt within 8 seconds. And with the card in again, the next command works.
- **Save and load:** B8Script with an empty program, one line, 511, 512 and 513 bytes, the
  biggest that fits, and the 34 games and programs of B8Script's repository. BASIC with an
  empty program, one line, the biggest that fits, and its five programs. What comes back is
  the same byte for byte, and `tools/card.py` reads the same from the card.
- **One card** written by one ROM and read by the other, by `tools/card.py` and by the page.
  A full folder of 255 files, and beside it another that is as empty as it was. A name that is there, saved longer and then shorter.
- **A card that is not ours** is the same to the last byte after every command in both
  ROMs, and after anything typed next, `Y` too: a camera's card, an empty card, and four
  cards whose first two bytes are nearly our mark. Each command says `Not formatted` or
  `?UC ERROR`, and the model's card counts no write at all.
- **What does format:** a camera's card that `FORMAT.BAS` has formatted, and one with
  `tools/EMPTY.IMG.xz` written to it, are then saved to and listed by both ROMs.
- **Keys typed while a program is saved,** at the full speed of the line: none is lost.

Those tests found two faults that are mended. A card pulled out while it was starting kept
the machine waiting for six minutes. And a module whose data line reads low with no card in
it was taken for an old card.

**A card pulled out in the middle of a list** is not looked after: what is printed then is junk, and RESET ends it.

## Untested, and what to check first on the bench

No real card or module has been tried. [The power-up guide](power-up.md#6-the-sd-card) says how to check each of these with the test
ROM, whose `c` shows every answer that a card gives. In the order I would check them:

1. **The pins at rest.** After reset, J3's pins 4, 5 and 6 are all high, and pin 3 is high
   with a card in.
2. **The clock on a scope:** 205 kHz, low for 0.7 millionths of a second in each 4.9. In ROM
   bank 9 it is 321 kHz, and 369 while a sector is read. In ROM bank 16 it is 369
   while a sector of a story is read.
3. **`No card` with the slot empty.** If it says `Card failed` or `Old card`, the module's
   data line is floating: the board's 10k to +5V on `/DCD` should hold it high, unless the
   module's own chip drives it.
4. **Command 0's answer, `01`.** If a card never gives it, try a second time: some cards
   are said to want command 0 twice. The ROM sends it once.
5. **Select stays low from one command to the next** while a card starts, with 40 bytes of
   `$FF` between. The specification allows it. Most programs raise it between commands,
   and if a card will not start, that is the first thing to change: 6 bytes.
6. **The clock rests high.** A card is meant to take either. Most programs rest it low.
7. **The check byte of command 8 is `00`,** not the usual `AA`.
8. **How long a card takes to start.** 255 tries are about a second, which is the most the
   specification gives a card.
9. **Power.** A card can draw 100 mA while it writes, through the module's regulator, from
   J3's +5V.
10. **Putting a card in while the machine runs** may dip the 5 V and reset it. B8Script
    keeps its program through a reset.
11. **The TL16C550C's `/OUT1` and `/OUT2`** with its own flow control on: `MCR` is `$22`
    with our three bits, and the model takes that to be all there is to it.
12. **Command 58 after every sector, in ROM bank 16.** Zork's ROM asks the card "what are you?"
    after each sector that it reads or writes, to find out whether the card was pulled out
    in the middle of it, takes the five bytes of the answer, and lets the card go. A card
    that is slow to answer that command there, or answers it oddly, would make every read
    fail: `Card?`, again and again.

## Sizes

[`sd.asm`](../banks/shared/sd.asm), as it comes out in each ROM:

| | B8Script | BASIC | Lisp | Zork | Files |
|---|---|---|---|---|---|
| One byte each way | 45 | 45 | 45 | 41 | 38 |
| A command, with its 40 bytes before and its wait after | 61 | 61 | 61 | 62 | 58 |
| Read or write a sector | 124 | 147 | 143 | 137 | 130 |
| A sector of the directory, read or written | 29 | 21 | 21 | 24 | 25 |
| The next entry | 18 | 18 | 18 | 18 | 18 |
| Find a name, or a free entry | 40 | 42 | 43 | 46 | 40 |
| Start a card, and is it ours | 128 | 125 | 128 | 128 | 128 |
| **All of it** | **445** | **459** | **459** | **456** | **437** |

It is one source, and it differs by how each ROM names its cells, by where its pieces fall, and by how a sector's bytes get to their place. B8Script's own side of it, the name, saving, loading, the list and what is
wrong, is 397 bytes more.

The routines were written when a ROM was 8K and nearly full. Three savings from then are still in them, and are worth knowing:

- 40 bytes are fetched before every command, in place of three loops and a routine: the 74 clocks, what is left of an answer, the pause between tries.
- Select stays low from one command to the next.
- Command 8's check byte is `00`, and the mark is two bytes and not three.

There is room to be more usual about them now, if a real card asks for it.

**What BASIC's text costs.** A file is the listing, so `SAVE` is `LIST` with the
characters going to the card, and `LOAD` is the keyboard coming from the card. Saving the
crunched program as it is in memory was counted: it would be about 60 bytes smaller, not
more, because the same sectors still have to be read and written and the program's end
found again. For 60 bytes, a file would be unreadable anywhere else and would die with the
next change to the tokens. So it is text.

**What could still come out,** each on its own. None of these is done: they change what
the card does, and are yours to choose.

(The bytes were counted before the machine had registers. They are fewer now.)

| | B8Script | BASIC | What is lost |
|---|---|---|---|
| No `.B8S` or `.BAS` by itself | 37 | 32 | You type the whole name, and `GAME` is one file in both languages |
| No test for a 2 GB card | 33 | 26 | Such a card gives `Card failed` on a good day, and on a bad one, if it holds our layout, a save goes to the wrong sector |
| `No card` and `Card failed` are one message | 13 | 7 | Which of the two it was |
| The card is not asked whether it took a sector | 7 | 7 | A card that says no is not noticed |
