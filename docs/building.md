# Building and testing

**If you only want to use the machine, you need none of this:** open [the simulator](../simulator/README.md).

The tools are plain Python 3, with nothing to install. Run them from the repository's top folder. Some tests want more:

| Marked | Needs |
|---|---|
| C | A C compiler: the fast model and the test benches are in C |
| N | Node. **P** is Node with Playwright and its Chromium |
| B | A clone of [B8Script](https://github.com/robbbates/B8Script) beside this folder, or `--clone PATH` |
| F | The network, the first time: the test fetches something that is not kept here |

## From the source to the chips

| Command | Makes |
|---|---|
| `python3 tools/steps.py` | `CTL.pld` and `SEQ.pld`, out of the table of steps, `gal/steps.txt` |
| `python3 tools/gal.py gal/*.pld` | The eight `.jed` files that a programmer burns. It stops if an equation does not fit |
| `sh tools/build_roms.sh` | Every ROM (`.asm` to `.lst` and `.bin`), and `banks/shared/flash.bin` with all of them, for the flash chip. `power-up.bin` beside it is for a new board |
| `python3 tools/asm.py FILE.asm --pairs` | One ROM, and where in it two or three instructions could be [one](instruction-set.md#pointing-mar-at-something) |
| `python3 tools/build_simulator.py --clone ../B8Script` | `simulator/index.html` (B) |
| `python3 tools/build_stepper.py` | `stepper/index.html`. Build the ROMs first |
| `python3 tools/cheat_sheet.py --pdf` | `docs/cheat-sheet`, as `.md`, `.html` and `.pdf` |
| `python3 tools/block_diagram.py` | `docs/block-diagram.svg` |
| `python3 tools/build_kicad.py` | The schematics of the four boards. **With `--board` and a name it makes that board anew, and what has been placed and routed is lost** |
| `python3 tools/build_footprints.py` | The footprints of the edge connectors and the digits |
| `python3 gal/cpld/mmu.py PRJBUREAU`, and `slots.py` | The fuses of the two CPLDs, tried against their Verilog. PRJBUREAU is a clone of [its repository](https://github.com/whitequark/prjbureau). Needs `iverilog`, and `bitarray` from pip |

## Is the hardware right?

| Command | Shows |
|---|---|
| `python3 tools/test_asm.py` | The assembler writes the bytes that `gal/steps.txt` gives |
| `python3 tools/test_gals.py` | The eight GALs, from their fuses, on random programs, against a plain model (20 seconds) |
| `python3 tools/test_panel.py` | [The panel](panel.md): its GAL and the ROM code for keys and digits, against a strict TM1638 (30 seconds) |
| `python3 tools/compare.py` | The fast model does what the fuses do, step by step (C) |
| `python3 tools/timing.py` | How fast it can be clocked, by the datasheets |
| `python3 tools/check_kicad.py` | The four schematics and boards against their designs. Needs `kicad-cli` |
| `node tools/test_rom.js` | The test ROM on a good machine (N) |
| `python3 tools/bench.py --stuck A9:0` | The board with one wire broken: what it shows (C) |
| `python3 tools/break.py faults.json`, then `python3 tools/faults.py faults.json` | Every fault there is, one at a time, and `docs/faults.md` out of that (C, 10 minutes on four processors) |

## Is each ROM right?

Run `sh tools/build_roms.sh` once first: the tests need files that it makes and git does not keep.

Nearly every ROM is held against a second version of the same thing, written apart from it: another Z80, another Z-machine, another BASIC. The two are compared as they run.

| ROM | Tests | Speed |
|---|---|---|
| B8Script | `python3 tools/run_b8s.py suite games loader`, and `editor paste utils` (C, B) | `tools/steps_b8s.py`, `tools/profile.py b8s` |
| BASIC | `python3 tools/test_basic.py` (C, a few minutes). `--random 60`, `--programs`. `python3 tools/test_fbmath.py` for the decimal sums, `tools/paste_basic.py`, `tools/test_card.py basic both keys` | `tools/bench_basic.py` |
| Lisp | `python3 tools/test_lisp.py` (C). `--stress` collects before every new cell. `--long` | `tools/bench_lisp.py`. `tools/lisp_trace.py '(+ 1 2)'` shows it at work |
| Prolog | `python3 tools/test_prolog.py`, against GNU Prolog (`apt-get install gprolog`). `--random 150` makes up more. `python3 tools/test_prolog_dialogue.py`: programs, files, trace, memory running full, and the manual's dialogues | `tools/prolog_trace.py 'X = f(1).'` shows it at work |
| Forth | `python3 tools/test_forth.py` (C, 1 minute). `suite`, `ours`, `leaks`, `programs`, `paste` or `times` for a part. After a change in `kernel.fs`: `python3 tools/forth_rows.py` first | `tools/forth_words.py 'DUP DROP'`, and `INCLUDE SIEVE.FTH` |
| Smalltalk | `python3 tools/test_smalltalk.py` (C, a minute), against `tools/ref_smalltalk.py`: what is printed, and all of memory. `lines`, `methods`, `little`, `editor`, `long`, `image`, `card` or `windows` for a part. `python3 tools/test_smalltalk_programs.py` (20 seconds): the programs, and the manual's examples | `python3 tools/harness_smalltalk.py '20 factorial'` says how many steps it took |
| UCSD Pascal | `python3 tools/test_pascal.py` (C) | `tools/test_pascal.py speed` |
| COSMAC ELF | `python3 tools/test_elf.py` (C, 1 minute): the 1802 against a second one, `tools/elf_ref.h`, at every instruction; the Studio II's games; and Elf/OS. `fuzz`, `elf`, `games` or `elfos` for a part | |
| CP/M | `python3 tools/test_z80.py` (C, B, F, 2 minutes). `zexdoc` is ten minutes on four processors | `tools/test_z80.py speed` |
| FLEX, 6809 | `python3 tools/test_6809.py` (C, B, F, 20 seconds) | `tools/test_6809.py speed` |
| Apple 1 | `python3 tools/test_apple1.py` (C, B, F) | `tools/test_apple1.py speed` |
| KIM-1 | `python3 tools/test_kim1.py` (C), and `tools/test_kim1_games.py` | `tools/test_kim1.py speed` |
| PET | `python3 tools/test_pet.py` (C) | `tools/test_pet.py --speed` |
| CP/M-65 | `python3 tools/test_cpm65.py` (C, 15 seconds): files of every length each way, the languages and the editors, and that no `.COM` gets on the wrong CP/M's drive | `tools/test_cpm65.py --speed` |
| PDP-8 | `python3 tools/test_pdp8.py` (C, under a minute), against a second PDP-8 at every instruction. Its longest part wants a disk that is not here: the head of the file says which | `tools/test_pdp8.py speed` |
| PDP-11 | `python3 tools/test_pdp11.py` (C, 1 minute), the same way. Most of it wants [MINI-UNIX's tapes](../banks/computers/pdp11/README.md), which you fetch | `tools/test_pdp11.py speed` |
| ZX81 | `python3 tools/test_zx81.py` (C, 1 minute), against a second ZX81. `keys`, `person`, `basic`, `time`, `card` or `play` for a part | |
| Zork | `python3 tools/test_zork.py` (C, F) | `tools/test_zork.py speed` |
| CHIP-8 | `python3 tools/test_chip8.py` (C, 3 minutes). `suite FOLDER` is Timendus' test suite, which you fetch | `tools/test_chip8.py times` |
| Chess | `python3 tools/test_chess.py` (C, 1 minute. It needs `pip install chess`) | |
| Reversi | `python3 tools/test_reversi.py` (C, 2 minutes) | |
| RISC-V | `python3 tools/test_riscv.py` (C, 15 seconds), against a second RISC-V at every instruction, and `python3 tools/test_rvcc.py` (C, 2 minutes, and each of its parts a few seconds): the C library, `rvcc.py --run`, the list, the files and the programs. `python3 tools/build_riscv.py` makes the programs' `.RV`. They need `pip install ziglang unicorn pyelftools` | `tools/test_riscv.py speed`, with four programs that you fetch |
| Files | `python3 tools/test_files.py` (C, 3 minutes). Needs `sx`, from lrzsz. `keys --seed 2` types other random keys | `tools/test_files.py times` |
| Text editor | `python3 tools/test_editor.py` (C, 6 minutes). `keys --keys 1000000 --seed 2` types more | `tools/test_editor.py times` |
| Spreadsheet | `python3 tools/build_sheet.py` after `asm.py`: it makes `SHEET.SYS`, the half that comes from the card. `python3 tools/test_sheet.py` (C, 1 minute). `keys --keys 20000 --seed 2` types more | `tools/test_sheet.py times` |
| Calculator | `python3 tools/test_calc.py` (C, 1 minute), against `tools/ref_calc.py`: every function, the screens, random keys, and the manual's examples. `numbers`, `functions`, `pro`, `examples`, `reset`, `ahead`, `times` or `keys` for a part. `--long` tries thousands of each: half an hour for a part | `tools/test_calc.py times` |
| Terminal | `python3 tools/test_term.py` (C, and `sx` and `sb` from lrzsz), against a VT100 of its own, with a modem that is played. The head of the file names its parts | |
| Benchmarks | `python3 tools/test_bench.py --clone ../B8Script` (C, B) | The same |
| The page at the start, in all of them | `python3 tools/test_start.py` (C, 20 seconds). In the browser: `test_page.js --howto` | |
| The card, in all of them | `python3 tools/test_card.py` (C, B, 5 minutes) | |
| The list of the card's files, in all of them | `python3 tools/test_lists.py` (C) | |
| A clean screen at the start, in all of them | `node tools/test_clean.js` (N, 20 seconds) | |
| CP/M's `XM` | `python3 tools/test_xm.py` (C, 2 minutes). Needs `sx` | |

`python3 tools/same.py --old main` runs random programs on the ROMs of B8Script, BASIC and Lisp and on those of another commit, and compares what they print.

## Is the page right?

| Command | Shows |
|---|---|
| `python3 tools/test_simulator.py` | The page's machine against the fast model, in every ROM (C, N, B) |
| `node tools/test_page.js` | The page in a browser: its buttons, its card, each ROM used as a person would (P, 11 minutes). `--mine`, `--flex`, `--pascal`, `--chip8` for a part |
| `node tools/test_junk.js` | Every ROM does the same, whatever the ROM bank before it left in RAM (P, half a minute) |
| `python3 tools/test_stepper.py` | The stepper's machine against the fast model (C, N) |

## A card for a real machine

| Command | Does |
|---|---|
| `python3 tools/card.py make CARD.IMG FOLDER` | A card's image from a folder of files. `banks/games/zork/stories` as the folder gives the three Zorks and five other stories |
| `python3 tools/build_cpm.py --clone ../B8Script CARD.IMG` | CP/M 2.2, with a ready drive A: |
| `python3 tools/build_apple1.py card CARD.IMG` | Microsoft BASIC, B8Script and Microchess for the Apple 1 |
| `python3 tools/build_kim1.py card CARD.IMG` | Eight games and Microsoft BASIC for the KIM-1 |
| `python3 tools/build_pet.py files` | The PET's `PET.SYS`, its ROM of ours, and its programs. `card CARD.IMG`: a card with them |
| `python3 tools/cpm65.py card CARD.IMG` | CP/M-65 and its programs, for the 6502. Files of your own stay |
| `python3 tools/build_chip8.py card CARD.IMG` | The fifty games for CHIP-8 |
| `python3 tools/card.py add CARD.IMG A: FILE` | Puts a file on one of CP/M's drives. `list`, `take` and `del` are there too. `1:` is a FLEX drive, `4:` one of Pascal's, and `CPM65:` is CP/M-65's |

[`sd-card.md`](sd-card.md) has the rest, and how to write an image to a card.

## Four ways to run the machine

They differ in what they know, and each is checked against the one before it.

1. **`tools/sim.py` works from the fuses.** It wires the eight `.jed` files together as [`wiring.md`](wiring.md) says, adds a ROM, a RAM and a UART, and lets go. It has no idea what an instruction is. It does some 5,000 steps a second.
2. **`tools/bench.c` is the same in C,** and can break any wire.
3. **`tools/model.c` does what the steps are meant to do.** It is thousands of times as fast, and `tools/compare.py` proves that it agrees with the fuses at every step, on random bytes too, so that codes no program uses are compared as well.
4. **[`simulator/machine.js`](../simulator/machine.js) is the page.** It does an instruction at a time, and as many in a second as the real clock would allow. A character takes as long on its serial line as on the real one.

None of them knows about **time inside a step.** `tools/timing.py` adds up the datasheets' delays along each path, and [`hardware.md`](hardware.md#timing) explains them. Only a real board can prove those.

The `.pld` files are in GALasm's format, so GALasm can assemble them too. That is a good cross-check before real parts are burned, and it has not been done.
