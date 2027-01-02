# Software that is not here

VMH11 can run more than this repository may hold. What is here has its author's word that it may be passed on, and [each folder quotes it](../banks/README.md). For the rest, this page says where it is and what to do with it.

**Two places to put it:**

- **For the simulator:** in a folder called `VMH11-files`, beside this repository's folder. [How](../simulator/README.md#your-own-files). Or drop a file on the page.
- **For a real card:** `python3 tools/card.py add CARD.IMG ...`. [Which form for which computer](sd-card.md#getting-files-to-and-from-a-pc).

| For | What | Where, and how |
|---|---|---|
| **PDP-11** | **MINI-UNIX,** the Unix of 1975 for small machines. Without a disk this ROM bank has nothing to run | The Unix Heritage Society has it, under Caldera's licence. On Windows `simulator\get-unix.cmd` fetches it. [Step by step](unix.md) |
| PDP-11 | RT-11, DEC's own system | On a disk in SIMH's kit, whose licence is for use on SIMH. [What was tried](unix.md) |
| **PDP-8** | OS/8 with Adventure, chess, FOCAL and a C compiler. (Plain OS/8, with BASIC and FORTRAN, is here) | The PiDP-8/I project builds that disk from source. [How](../banks/computers/pdp8/software/README.md#how-it-was-made) |
| **FLEX** | TSC's editor, assembler, BASIC and Extended BASIC | [Where, and three ways to use them](6809.md#tscs-editor-assembler-and-basics) |
| FLEX | 1,378 more disks | The FLEX Software Archive. [How](6809.md#more-disks), and [which are worth it](6809-programs.md) |
| **CP/M** | Turbo Pascal 3 | You need a copy of your own. A program here sets it up for the terminal: [how](z80.md#setting-up-turbo-pascal) |
| CP/M | WordStar, SuperCalc, and hundreds of free programs | [What there is, what was tried, and whose it is](cpm-programs.md) |
| **Zork's ROM** | Thousands of text adventures, most of them free | The IF Archive. [How to pick and add one](zork.md#putting-a-story-on-a-card) |
| **Apple 1** | WozMon, and Apple's Integer BASIC | No written permission was found for either. As `WOZMON.A1` and `INTBASIC.A1` on the card they work: [what is not here](../banks/computers/6502/software/apple1/README.md#what-is-not-here) |
| **KIM-1** | More paper tapes, `.PTP` | [How to add one](kim1.md#the-card-is-the-tape) |
| **PET** | Commodore's own ROMs, and games, `.PRG` | [The names they need](pet.md#commodores-own-roms). [Twenty games that were tried](pet.md#games-from-outside) |
| **CP/M-65** | Programs in C, and stories for `Z65` | [llvm-mos makes them](cpm65.md#a-program-of-your-own), and [how to add a story](cpm65.md#a-story-for-z65). The Z80's `.COM` files do not run on it |
| **ZX81** | Hundreds of programs, `.P`, *3D Monster Maze* among them | [What runs, and where they are](zx81.md#games) |
| **CHIP-8** | More games, `.CH8` | [How to add one](chip8.md#a-game-of-your-own) |
| **Forth** | Programs from the net | [What was tried](../banks/languages/forth/programs/README.md). `.FTH` or `.FS` |
| **B8Script** | The newest games | [Its own repository](https://github.com/robbbates/B8Script) |
