# The ROM banks

Five toggles choose one of 32 ROM banks of 16K. The top two choose a shelf, and the folders here are the shelves. **Everything that belongs to a ROM is in its folder:** the source (`.asm`), what is burned (`.bin`), the listing with every byte (`.lst`), example programs, and what others wrote for the computer that it plays.

| ROM bank | Folder | Source | What else is there | Manual |
|---|---|---|---|---|
| | **[`languages/`](languages)** | | | |
| 0 | [`b8script`](languages/b8script) | [`b8script.asm`](languages/b8script/b8script.asm) | `utilities/`: four small programs that are in the ROM | [`interpreter.md`](../docs/interpreter.md) |
| 1 | [`basic`](languages/basic) | [`basic.asm`](languages/basic/basic.asm), [`fbmath.asm`](languages/basic/fbmath.asm) | `programs/`, and [98 games](languages/basic/ahl) | [`basic.md`](../docs/basic.md) |
| 2 | [`smalltalk`](languages/smalltalk) | [`smalltalk.asm`](languages/smalltalk/smalltalk.asm), `short.asm` and `compiler.asm`, which go on the card, and `codes.asm`, which `tools/build_smalltalk.py` makes | `LIBRARY.ST`, the library that is written in Smalltalk, and `LIBRARY.IM`, the same for the card, with most of the compiler. [`programs/`](languages/smalltalk/programs/README.md): thirteen, from a game that learns to a Turing machine | [`smalltalk.md`](../docs/smalltalk.md) |
| 3 | [`pascal`](languages/pascal) | [`pascal.asm`](languages/pascal/pascal.asm) | [`psystem/`](languages/pascal/psystem/README.md): the UCSD p-System's disks. `programs/` | [`pascal.md`](../docs/pascal.md) |
| 4 | [`lisp`](languages/lisp) | [`lisp.asm`](languages/lisp/lisp.asm), [`lisp-core.asm`](languages/lisp/lisp-core.asm) | `PRELUDE.LSP`, the library that is written in Lisp. `programs/` | [`lisp.md`](../docs/lisp.md) |
| 5 | [`forth`](languages/forth) | [`forth.asm`](languages/forth/forth.asm), and [`kernel.fs`](languages/forth/kernel.fs), the part that is written in Forth. `tools/forth_rows.py` makes `words.asm` of it | [`programs/`](languages/forth/programs/README.md): Tetris and twelve more. `library/`: more words, for the card. [`tests/`](languages/forth/tests/README.md): the Forth 2012 test suite | [`forth.md`](../docs/forth.md) |
| 6 | [`prolog`](languages/prolog) | [`prolog.asm`](languages/prolog/prolog.asm), [`prolog-core.asm`](languages/prolog/prolog-core.asm), and seven more `prolog-*.asm` | `LIBRARY.PL`, the library that is written in Prolog. `prolog-names.txt`: the predicates that are built in. `programs/` | [`prolog.md`](../docs/prolog.md) |
| | **[`computers/`](computers)** | | | |
| 8 | [`elf`](computers/elf) | [`elf.asm`](computers/elf/elf.asm), [`1802.asm`](computers/elf/1802.asm), and five more | [`software/`](computers/elf/software/README.md): Mike Riley's Elf/OS, Paul Robson's games for the Studio II, and six programs of ours | [`elf.md`](../docs/elf.md) |
| 9 | [`cpm-z80`](computers/cpm-z80) | [`z80.asm`](computers/cpm-z80/z80.asm) | [`cpm-disk/`](computers/cpm-disk/README.md): CP/M and its programs | [`z80.md`](../docs/z80.md) |
| 10 | [`flex`](computers/flex) | [`6809.asm`](computers/flex/6809.asm) | [`software/`](computers/flex/software/README.md): FLEX and its commands | [`6809.md`](../docs/6809.md) |
| 11 | [`6502`](computers/6502) | [`6502.asm`](computers/6502/6502.asm), [`65c02.asm`](computers/6502/65c02.asm), [`apple1.asm`](computers/6502/apple1.asm), [`kim1.asm`](computers/6502/kim1.asm), [`pet.asm`](computers/6502/pet.asm), [`calls.asm`](computers/6502/calls.asm) | `software/`: [the Apple 1's](computers/6502/software/apple1/README.md), [the KIM-1's](computers/6502/software/kim1/README.md), [the PET's](computers/6502/software/pet/README.md) and [CP/M-65's](computers/6502/software/cpm65/README.md) | [`6502.md`](../docs/6502.md), [`apple1.md`](../docs/apple1.md), [`kim1.md`](../docs/kim1.md), [`pet.md`](../docs/pet.md), [`cpm65.md`](../docs/cpm65.md) |
| 13 | [`pdp8`](computers/pdp8) | [`pdp8.asm`](computers/pdp8/pdp8.asm) | [`software/`](computers/pdp8/software/README.md): DEC's OS/8 on its disk. `programs/`: three small ones of ours | [`pdp8.md`](../docs/pdp8.md) |
| 14 | [`pdp11`](computers/pdp11) | [`pdp11.asm`](computers/pdp11/pdp11.asm) | `programs/`: two test programs of our own. **Unix is not here:** [the readme](computers/pdp11/README.md) says where it is | [`unix.md`](../docs/unix.md) |
| 15 | [`zx81`](computers/zx81) | [`zx81.asm`](computers/zx81/zx81.asm), `ports.asm` | [`software/`](computers/zx81/software/programs/README.md): nineteen programs, and [the ZX81's own ROM](computers/zx81/software/open81/README.md) | [`zx81.md`](../docs/zx81.md) |
| | **[`games/`](games)** | | | |
| 16 | [`zork`](games/zork) | [`zork.asm`](games/zork/zork.asm) | [`stories/`](games/zork/stories/README.md): the three Zorks, and five by other people | [`zork.md`](../docs/zork.md) |
| 17 | [`chip8`](games/chip8) | [`chip8.asm`](games/chip8/chip8.asm) | [`software/`](games/chip8/software/README.md): fifty games, and their list | [`chip8.md`](../docs/chip8.md) |
| 18 | [`chess`](games/chess) | [`chess.asm`](games/chess/chess.asm), `numbers.asm`, `book.asm` | | [`chess.md`](../docs/chess.md) |
| 19 | [`reversi`](games/reversi) | [`reversi.asm`](games/reversi/reversi.asm), `turn.asm`, `rows.asm` | | [`reversi.md`](../docs/reversi.md) |
| 20 | [`riscv`](computers/riscv) | [`riscv.asm`](computers/riscv/riscv.asm), `load.asm`, `system.asm`, `list.asm`, and [`c`](computers/riscv/c), the C library | [`programs/`](computers/riscv/programs): three small ones. [`software/`](computers/riscv/software/README.md): 2048, QR codes and a small unzip. `tests/` | [`riscv.md`](../docs/riscv.md) |
| | **[`workshop/`](workshop)** | | | |
| 24 | [`files`](workshop/files) | [`files.asm`](workshop/files/files.asm) | | [`files.md`](../docs/files.md) |
| 25 | [`benchmarks`](workshop/benchmarks) | [`bench.asm`](workshop/benchmarks/bench.asm) | | [`benchmarks.md`](../docs/benchmarks.md) |
| 26 | [`editor`](workshop/editor) | [`edit.asm`](workshop/editor/edit.asm) | | [`editor.md`](../docs/editor.md) |
| 27 | [`sheet`](workshop/sheet) | [`sheet.asm`](workshop/sheet/sheet.asm) | [`files`](workshop/sheet/files) | [`sheet.md`](../docs/sheet.md) |
| 28 | [`calc`](workshop/calc) | [`calc.asm`](workshop/calc/calc.asm), and its buttons in [`buttons.asm`](workshop/calc/buttons.asm) | | [`calculator.md`](../docs/calculator.md) |
| 29 | [`term`](workshop/term) | [`term.asm`](workshop/term/term.asm), `vt.asm`, `screen.asm`, `files.asm`, `list.asm`, `letters.asm`, `words.asm` | [`PHONE.TXT`](workshop/term/PHONE.TXT) | [`terminal.md`](../docs/terminal.md) |
| 31 | [`test`](workshop/test) | [`test.asm`](workshop/test/test.asm) | | [`power-up.md`](../docs/power-up.md) |
| | [`test`](workshop/test) | `freerun3.asm`, `freerun2.asm`, `freerun.asm`: 29 to 31 in `power-up.bin`, and the test ROM is 28 there | | [`power-up.md`](../docs/power-up.md) |

[`shared/`](shared) has [`sd.asm`](shared/sd.asm), the SD card's routines that most of the ROMs take in, [`start.asm`](shared/start.asm) and [`start`](shared/start), [the page that Esc shows](../docs/start-pages.md) when a ROM has just started, and its texts, [`start-disk.asm`](shared/start-disk.asm) and [`start-low.asm`](shared/start-low.asm), what the computers need around that, [`z80.asm`](shared/z80.asm) and [`z80-start.asm`](shared/z80-start.asm), the Z80 that CP/M and the ZX81 have in common, [`panel.asm`](shared/panel.asm), the keys and digits of [the panel](../docs/panel.md), [`games.asm`](shared/games.asm), what Reversi and chess share: the line, the screen, and thinking on your time, [`xmodem.asm`](shared/xmodem.asm) and [`xmodem-block.asm`](shared/xmodem-block.asm), XMODEM and YMODEM for the file manager, the terminal and the RISC-V, [`modem.asm`](shared/modem.asm), a card with a second UART and a modem, and two files for the flash chip: `flash.bin`, with all the ROM banks, and `power-up.bin`, the same for a new board.

`sh tools/build_roms.sh` builds them all. The tools find a ROM through [`tools/places.py`](../tools/places.py), so a new ROM needs a line there, one in `build_roms.sh`, and one here.

**What others wrote has its own terms.** The readme beside it says where it came from and why it may be here.
