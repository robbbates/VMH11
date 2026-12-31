# Software for CP/M: what there is, and what its owners say

As of 31 December 2026. **The best of it is on the ready card:** [the list, with what allows each](../banks/computers/cpm-disk/others/README.md).

"Runs" means that it was started on ROM bank 9 in the model, each instruction held against the reference, and did what the line says. No more than that was tried. Everything else was only read.

## May be passed on

| Program | What | The owner's words | Tried |
|---|---|---|---|
| `GUESS`, [z80ai](https://github.com/HarryR/z80ai) | **A language model.** You ask about a thing that it has in mind | MIT or Apache 2 | Runs. Some 50 seconds an answer |
| `GORILLA`, [gorilla-cpm](https://github.com/sblendorio/gorilla-cpm) | The bananas of QBasic, for VT100 or ANSI | GPL 2 | Plays |
| `FTM`, [FloppySoftware](https://github.com/MiguelVis/ftm) | A minesweeper | GPL 3 | Starts: `FTM VT100`. His `2048` is for an Amstrad PCW only |
| `CWORDLE`, [cwordle](https://github.com/kevinboone/cwordle) | Guess a word in six | GPL 3 | Plays, with `CWORDLE.LST` beside it |
| [Lighthouse of Doom](https://github.com/skx/lighthouse-of-doom) | A small adventure. Source only | GPL 2 | Plays, with one number changed: it copies 10K of its state to `$D000`, over CP/M. At `$5000` there is room |
| [Signal Seeker](https://github.com/cstroie/signal-seeker) | A night shift at a relay station. Source only | MIT | **Plays, and is made for a radio amateur:** you tune a receiver at 1420 MHz. Tried on the page, too |
| [HI-TECH C](https://github.com/agn453/HI-TECH-Z80-C) 3.09 | A whole C compiler, still looked after | "Free of charge for any use, private or commercial" | Compiles, links and runs its `HELLO.C`: 37 seconds |
| [MESCC](https://github.com/MiguelVis/mescc) | A small C compiler that compiles itself | GPL 2 | Compiles its `HELLO.C`, in four steps and 5 minutes |
| [Cowgol](https://github.com/davidgiven/cowgol) | David Given's language for 8-bit machines | Free: his own licence is in it | |
| [VolksForth](https://github.com/forth-ev/VolksForth) | Forth-83 of the German Forth society | BSD | Runs |
| F83 (SIG/M 154) | Laxen and Perry's Forth-83 | Public domain | Runs |
| [TE](https://github.com/MiguelVis/te) | A screen editor, in many builds | GPL 2 | Runs. `TE_ANSI.COM` needs a new name, for CP/M does not take the `_` |
| [VEDIT](https://github.com/johnsonjh/VEDIT) | A strong screen editor of the time | "Freely shared ... for non-commercial purposes", with its notice | Starts, on a new file. It has to be set up for the terminal |
| [UNZIP](https://github.com/agn453/UNZIP-CPM-Z80) | Zip files | Unlicense | |
| [`KCALC`](https://github.com/kevinboone/KCalc-CPM), [`CAL`](https://github.com/kevinboone/cpm-cal), [`SCALC`](https://github.com/kevinboone/cpm-scalc), [`SUNTIMES`](https://github.com/kevinboone/cpm-suntimes) | Two calculators, a calendar, sunrise and sunset, by Kevin Boone | GPL 3 | Run. `SUNTIMES` was tried for London |
| [`WTD`](https://github.com/MiguelVis/RetroProjects) | A to-do list, by FloppySoftware | GPL 2 | Runs. It wants a `TODO.TXT` to begin with |
| Z8E | A debugger that shows everything on one screen | Public domain, by its author's word | |

**Also tried:** a [lunar lander](https://github.com/georgekauffman/My-CPM-Lunar-Lander) for the 8080 plays, but says nothing of a licence. MINCE, a small Emacs, wants to be set up first, and its owners' yes is not clear.

**Found on the way:** the card tool and the page took a `.LIB`, `.DOC` or `.BAS` for text by its name alone, and spoiled those that are not: C libraries, WordStar documents, Microsoft's BASIC programs. Now they look at what is in the file. Files that were put on before that have to be put on again.

## The CP/M Users Group and SIG/M

What people gave each other from 1977 on. Tony Nicholson read his boxes of 8-inch disks into images: [agn453/CPM-UG-Disks](https://github.com/agn453/CPM-UG-Disks). There are 78, and all 78 could be read: 2160 files. The groups asked for programs in the public domain, or free to pass on without profit. **A few files say otherwise,** so each pick has to be read first. DECUS, whose programs are on one of them, asked for the public domain too.

| Disk | What | Tried |
|---|---|---|
| **CPMUG 41** | **For radio amateurs,** by the Chicago group's WB9KFP and others, 1979: where the moon is, for moonbounce (`MOONLOC`, from Eimac's EME notes), learning and practising Morse, a Morse and an RTTY program that want hardware. And a chess program | `CHESS` plays: it answers e2-e4 with e7-e5 in 15 seconds or so. **Not on the card:** "Mike", who wrote it, says nothing of who may have it |
| **SIG/M 26** | `EL-E`, "Electrical engineering and design" by WA2USS: Ohm's law, zeners, power supplies, filters, coils, dipoles, crystals. "Free for non-commercial use". It runs under E-BASIC, which is there too | **Runs:** `RUN EL-E`. For 14.2 MHz it draws the dipole, with its feet |
| SIG/M 31 to 38 | **Yale's Bright Star Catalog,** eight disks, with a program in BASIC. Public domain | |
| CPMUG 28 | ALGOL-M, with its manual and 17 programs | Compiles and runs its lunar lander |
| CPMUG 23 | STOIC, a relative of Forth | |
| CPMUG 34 | SAM76, a language that works on text | Does not run: it jumps into the BIOS of one machine |
| CPMUG 15 | Othello, in FORTRAN | Runs |
| CPMUG 21, 22, 26, 27, 54 | Games in BASIC: some for [our BASIC](basic.md) | |
| CPMUG 39 | Music in three voices. It wiggled a pin of the 8080 that we do not have | |
| SIG/M 21 to 28 | Pascal/Z programs: a calculator, an adventure, contests | `CALC` runs |
| SIG/M 118 | XLISP's source | |

## Not ours to pass on

| Program | Where it is | What to do |
|---|---|---|
| **WordStar** 3.3 | [skx/cpm-dist](https://github.com/skx/cpm-dist/tree/main/E), folder `E`: `WS.COM`, `WSMSGS.OVR`, `WSOVLY1.OVR` | Drop them on the page, on a CP/M drive. Not tried here. The folder's readme says that it is set up for ANSI |
| WordStar 4 | [RomWBW](https://github.com/wwarthen/RomWBW/tree/master/Source/Images/d_wp/u0), `d_wp/u0` | More files, and `WSCHANGE` for the terminal |
| **SuperCalc** 2, or 1 | [Retroarchive, business software](http://www.retroarchive.org/cpm/business/business.htm): `SC2.ZIP` or `Suprcalc.zip` | Unpack it on the PC, and drop the files on a drive. Run `INSTALL`, `M` for "ANSI Standard", save, and then `SC2`. So says [another emulator's author](https://github.com/eduardostern/A-Prompt), who found that version 1 did not draw its sheet there |
| Microsoft's BASIC, FORTRAN, COBOL, M80 | RomWBW: `d_bascomp`, `d_fortran`, `d_cobol` | |
| Aztec C | RomWBW: `d_aztecc` | The permission there is for the additions of the man who keeps it, not for the compiler |
| Nemesis, Sargon, Ladder of 1982 | RomWBW: `d_games` | [Ladder](https://github.com/mecparts/Ladder) was written anew in Turbo Pascal, GPL: it can be compiled by who has Turbo Pascal |

WordStar's owners changed so often that nobody is sure who they are. Many places offer it, and none has their yes. The same goes for SuperCalc, which Computer Associates bought.
