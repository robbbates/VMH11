# Programs from the FLEX archive, for Robb to pick from

The archive's 1,378 disks were read by `tools/flexcat.py`: **4,881 programs** once each, however many disks hold
them, **1,734 of them for the 6809** and 1,439 BASIC files. The catalogue is a table, one program to a line: its
name, on how many disks, how many versions, its size, its CPU, the chips' addresses it names, its source and
document beside it, and the disks that hold it.

    python3 tools/flexcat.py FOLDER-OF-DSKS catalogue.tsv

From it, the programs below were tried on the 6809 bench, from drive 1 beside FLEX's system disk, with keys typed:
moves played, a sheet saved, programs compiled and run. Robb took all of them; [Where they are](#where-they-are)
says which disk each is on.

**How well it runs:** *plays* or *works* means it was used for real; *in part* says what stopped; *starts* means
only its first screen was seen.

**Passing it on**, three kinds:

- **Free:** a notice on the disk says it may be passed on. These can go in the repository and on the page.
- **Says nothing:** no notice either way. Only your own card, unless you find the owner's word.
- **Copyright:** a notice reserves it, and nothing allows it. Only your own card.

The sizes are the program's own bytes, and its data's where it needs them.

## Fun

| # | Program | What it is | How well | Size | Passing it on | Why you'd want it |
|---|---|---|---|---|---|---|
| 1 | Colossal Cave (`ADVENT.CMD`, disk `ADVENT1`) | Crowther and Woods' Adventure, the 350-point game, compiled from C | Plays: rooms, the lamp, the cave | 26 KB and 56 KB of data | Says nothing | The first adventure, whole, at a good speed |
| 2 | ADV9 (`ADVGAMES`) | Colossal Cave again, in 6809 code by Jack Doremus | Plays: the building, GET LAMP, ON | 35 KB | Copyright 1981 Jack Doremus | The same game in one file, with no data files |
| 3 | Star Trek (`SPACEWAR.BAS`, `BASIC_1`) | The 8 × 8 galaxy Star Trek, in BASIC | Plays: its commands answer, the sensors report | 15 KB | Says nothing | The classic, and it runs in TSC's BASIC, which is in the repository |
| 4 | Pirate Adventure (`ALRUN1` and `PIRATES.AL1`, `ADVGAMES`) | Scott Adams' second game, on his interpreter; the same disk has Adventureland and a second interpreter's CRYSTAL | Starts: its title and first screen | 4 KB and 9 KB | Copyright Scott Adams | Adams' games, with their own interpreter |
| 5 | The BASIC games (`BASIC_1`, `BASIC_3`, `AB004`, `AB014` and others) | 86 were tried, from Ahl's *BASIC Computer Games* and the clubs: Hamurabi, Eliza, Othello, Wumpus, Hexpawn, Reversi, Golf, Civil War, Bowling, Risk (`WORLDWAR`), Backgammon, Qubic, a lunar lander | Most run in TSC's BASIC: Hamurabi, Eliza, Othello and Wumpus 2 were played. DIET, POET, BINGO and Wumpus 1 are another BASIC's (ERROR #4) | 1 to 18 KB each | Says nothing. The book's listings are Creative Computing's copyright 1978 | An evening of the games every 1980 machine had |
| 6 | CHESS (`AB135`) | A chess program in 6809 code, Harry Fair's | Plays: it takes e2-e4 and answers knight to f6 | 9 KB | Says nothing on `AB135`. `ADVGAMES`' `CHESS.CMD` is RAPIER under another name | Chess in 9 KB |
| 7 | Calixto Island and Sanctum (`PATCH`, `ADVGAMES`) | Two Mark Data adventures, two-word commands | Start: the first room and what is in it | 13 and 15 KB | Copyright 1981 Mark Data Products (Calixto's notice) | Two more adventures in Adams' style |
| 8 | Life (`LIFE.CMD`, `DISK16`) | Conway's Life in C, with its source | Works: a glider moves across the screen | 11 KB | Says nothing. It is BDS C's sample, by Leor Zolman | A screen that draws itself, and its C to read |
| 9 | ESTHER (`ESTHER`) | An Eliza that remembers your name and favourite person, with its source | Works. It reads the keyboard while it prints, so keys typed then arrive early | 13 KB | Copyright 1980 | A chattier Eliza, and its source |
| 10 | RAPIER (`AB135`, `ADVGAMES`, `WORK31`) | David Trissel's chess, a stronger one | In part: its title shows, then it waits on a board's ports at `$F700` | 24 KB | Copyright 1981 David Trissel | Only if its ports were found and given to it |

Also found, not tried: `STONES.C` and `HANGMAN.C` on `DISK16` (C source, with `CMD`s for Life only); `COREWARS.C`, `BRAIN` and `DEFLECT` on
`CFILES1` (C source, no program built). TREK.CMD on several disks stops at `$F211`, a monitor's routine that is not
SBUG's.

## Useful

| # | Program | What it is | How well | Size | Passing it on | Why you'd want it |
|---|---|---|---|---|---|---|
| 1 | DynaCalc 1.5 (`DYNACALC`, on 22 disks) | A spreadsheet like VisiCalc: formulas, recalculation, sheets loaded and saved | Works: set up for ANSI (below), its NPV demo loaded and computed 403.02, and a sheet saved | 26 KB | Copyright 1982 Scott Schaeferle | A real spreadsheet, on a plain terminal |
| 2 | Introl C 25.2 (`BB174`) and McCosh C 27.0 (`SJT022`); JMC C 25.1 (`C001`) | K&R C compilers: preprocessor, two passes, optimizer, assembler, loader, library | Work: HELLO, SIEVE (1899 primes), FAHRCEL and WC compile and run | about 140 KB with the library | Sold with a serial number. Nothing allows it | C on the machine, compiled there |
| 3 | X-FORTH 1.2 (`X4TH09M`) | FIG-style Forth, with its screens: an editor, an assembler, double maths | Works: `2 3 + .` gives 5, a new word works | 22 KB | Copyright 1981 Charles Eaker, from Frank Hogg | Forth with its own editor and assembler |
| 4 | Super Sleuth 1.4 (`DISK08` and 15 others) | A disassembler that writes source ASMB can take, with labels | Works: it disassembled CAT.CMD into source with FLEX's addresses | 13 KB | Copyright 1983 Bud Pass | To read and change any program on these disks |
| 5 | DYNAMITE (`AB089`, on 45 disks) | A disassembler with FLEX's names for its calls | Works: LIST.CMD disassembled | 8 KB | Nothing allows it (the disk names Philip Lucido and Roger Holmstrand) | The same job, smaller |
| 6 | PL/9 4.29 (`BB055`, on 25 disks) | Graham Trott's language, between C and Pascal, with its libraries | In part: `PL9 GROCERY.PL9,O=GROC.CMD` compiles, and GROC runs. Its own editor takes no keys; its I/O is set by `SETPL9`, not tried | 16 KB | Says nothing. Windrush sold it | A compiled language made for the 6809 |
| 7 | eFORTH 1.0 (`EFORTH`) | A smaller Forth from Frank Hogg | Works: `2 3 + .` gives 5. Its words are lower case | 17 KB | Copyright 1984 Frank Hogg Laboratory | A second Forth |
| 8 | Small C 1.1 (`SMALLC_2`) | Ron Cain's Small C, made for FLEX | In part: it compiles PRIME.C to assembly, but its run-time (`RUN9.ASM`) is written for the MACE assembler, which TSC's ASMB rejects | 31 KB | **Free:** "public domain via articles in Dr. Dobb's Journal" | The one compiler that can go in the repository; its run-time would need rewriting for ASMB |
| 9 | SWEEP (`LIB29`) | Moves, copies, deletes and lists files from one menu | Works | 4 KB | **Free:** "for free distribution to 6809 FLEX users", its author's name kept | A file manager, and free |
| 10 | PIE (`DISK08`, `DISK09`, `DISK12`; its source on `PIE_SJT033`) | A full-screen editor | In part: it opens, and draws for a TeleVideo (ESC `=` to place the cursor, ESC `*` to clear), not ANSI | 11 KB | Says nothing | A screen editor whose source is there to change for ANSI |
| 11 | RAMEDIT (`AB071`, `AB164`, `AB181`) | A screen editor for memory, with its source | Works, through SBUG's table, but with the D-datorn's screen codes | 1 KB | Says nothing | Its source is there to give it ANSI's codes |
| 12 | AUTOTASK 6.0 (`AUTOTSK`) | Menus that type FLEX commands | Works | 4 KB | Copyright James Arbuckle, all rights reserved | Menus for people who don't know FLEX |

Also found, not tried: Lucidata's Pascal (`PASCALC`, `PASCAL9`: it stops at DISK ERROR #21 before reading a
source, and no manual is on the disk), DynaSoft Pascal 1.3, OmegaSoft Pascal (`BB124`), A/BASIC (works, PR 48), the
D-BUG debugger (loads), Palm Beach Software's SPELLB and CALC56 (copyright). The word processors need a terminal
file made by a program whose choices are in a manual that is not there (SCREDITOR III, `ED3.CMD`), or the D-datorn's
screen (STYLO). Little was found for maths or ham radio beyond the serial programs below: MORSE and SSTV want boards
of their own.

## For a second serial port

None of these was run. Each expects a 6850 (or a 6551) at an address near `$E000`. VMH11's second UART would be on
an expansion card in its IO space (`docs/wiring.md`), a 16C550 like the first, whose registers are not a 6850's. So
each program needs one of two things: its source changed for the 16C550, or the ROM showing the 6809 a 6850 at the
address the program expects, made from the 16C550, as the ROM already shows it a 6809. The second works for the
programs with no source, but costs a check on every load and store the 6809 makes.

| Program | Where | What it is | Chip and address it expects | Source |
|---|---|---|---|---|
| KERMIT | `BB094`, `BB162`, `BB138` and 4 more | Kermit file transfer, with a terminal | A 6850. The port is a byte to set: `$E004` and `$E008` on most disks, `$E000` on `BB138` | Rowland's Kermit (`LIB29`, 4 KB): its source is `KERMIT.TXT`, with the ports as two EQUs. **Free**, under Kermit's CUCCA conditions. The 8.5 KB Kermit on `BB094` and `BB138` is J. A. Heide's, for EIC; its source is on `BB138`. Says nothing |
| Kermit in C | `BB178` | FLEX Kermit written in C | A 6850 at `$E040` or a 6551 at `$E028`; the console at `$E008` | Yes, in C |
| MODEM, MODEM69 | several | Christensen's MODEM (XMODEM) | A 6850 at `$E030`; the console at `$E004` | No |
| MODEM9 | `6809BOOT`, `CFILES2` and 12 more | MODEM in C | The modem at `$E030`, the terminal at `$E004` | Yes, in C |
| CMODEM | `DISK08`, `DISK12` and 8 more | XMODEM with a terminal | The modem's status at `$E062`; the console at `$E004` | Yes, in C and assembly |
| TNC | `BB114` | A packet radio TNC's terminal | A 6850 at `$E020`; the console at `$E004` | No |
| UPLOAD | `BB069` and 6 more | Takes a text file in over a serial line | The modem's ACIA at `$E004`, the terminal at `$E008` | Yes: assembly, C and a document |
| DIAL and SEND2 | `FLEX4SYS`, `WORK14` | A dialling directory for a modem, and a file sender (Roger Walton's) | A 6850 at `$E064` | Yes: `DIAL.TXT`, `SEND2.TXT` |
| TERMFLEX | `PL9TOOLS` | A terminal in PL/9, with drivers | A 6850 at `$E000` (`T6850I96`), or `$E020` (`TPH-9600`, "Phoenix port C"); its interrupt vector at `$E744` | Yes: PL/9, and the drivers in assembly |
| REMOTE | `GFLX_33` | Speer's terminal program | Not found | Yes, whole, on its disk. Copyright: "distribution to other persons is prohibited" |

`DISKXFER`, `XFER` and `XFERDSK` move disks over a line too; which addresses they use could not be read from their
bytes.

## DynaCalc for ANSI, 80 × 24

DynaCalc's `INSTALL.CMD` writes `DYNACALC.CMD` from `DYNACALC.COR` and the answers below. The disk goes on drive 1;
the new program is written to drive 0.

    ASN W=1
    1.INSTALL

| It asks | Answer |
|---|---|
| Use S-BUG's routines? | `N` |
| Input routine | `3` (its own), at `D370` (FLEX's INCHNE package) |
| Proceed? | `Y` |
| Test a key | `1`, then `Y` |
| Terminal | ANSI: `Y`. Its name: `VMH11 ANSI` |
| The arrow keys | ^E ^X ^S ^D (its defaults); the rest as given |
| HILITE ON | `$1B[7m.` |
| HILITE OFF | `$1B[0m.`; the rest as given |

Then `0.DYNACALC` draws the sheet. Its commands start with `/`: `/SL1.DEMO-NPV` loads a sheet, `/SS1.MYSHEET` saves
it, `/Q` quits.

## Where they are

Robb took every program above (2026-12-29). `tools/flexpicks.py` makes their disks from a folder of the archive's
`.DSK`s and a clone of [B8Script](https://github.com/robbbates/B8Script):

    python3 tools/flexpicks.py ARCHIVE-FOLDER OUT-FOLDER

| Disk | What is on it |
|---|---|
| `GAMES` | The games in 6809 code: Colossal Cave (both), the two Adams players and their three games, Calixto Island, Black Sanctum (two builds), CHESS, RAPIER (and `CHESS2`, its other copy), Life and its C, ESTHER |
| `BASIC` | The BASIC games that ran |
| `TOOLS` | DynaCalc, set up for ANSI as below, and its terminal files; X-FORTH and eFORTH; PL/9 and its libraries; Small C; Super Sleuth; DYNAMITE and its label files; SWEEP; PIE; RAMEDIT; AUTOTASK |
| `SERIAL` | The programs for a second serial port, with their sources where the archive has them |
| `INTROLC`, `MCCOSHC`, `JMCC`, `KERMITC`, `PIESRC` | Whole disks as the archive has them: the three C compilers, Kermit in C, PIE's source |
| `FREE` | Small C, SWEEP and Rowland's Kermit, from [`banks/computers/flex/software/free/`](../banks/computers/flex/software/free/README.md) |

Only `FREE`'s three programs may be passed on. They are in the repository, in `banks/computers/flex/software/free/`, and the simulator page
has their disk on FLEX's drive 2. Every other disk is for Robb's own card. On the page they come out of his folder
`VMH11-files\flex`: [`simulator/README.md`](../simulator/README.md).

flexemu's disk tool (`dsktool -c`, built from flexemu's source) finds every one of these disks sound, and the files
it takes off them are the same bytes as `tools/flexdisk.py` reads (a random file's two map sectors aside). The
archive's own faults stay: two files on `GAMES` with the date 6-31-83, and two lost sectors on `MCCOSHC`.
