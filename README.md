# VMH11

*Two counters, half a calculator, and delusions of grandeur.*

**An 8-bit computer made of 11 chips that can be a CP/M machine, an Apple 1, a BASIC computer, a Pascal system, a Zork machine and even UNIX! You choose with five toggle switches.**

It has no processor. Eight small logic chips, a RAM, a ROM and a serial port do the work, and the clever part is in the ROM. Each 16K of it makes the same 11 chips into a different computer.

![VMH11: eight blocks around one 8-bit bus](docs/block-diagram.svg)

## ▶ Try it now: [switch on a VMH11 in your browser](https://robbbates.github.io/VMH11/simulator/index.html)

**[robbbates.github.io/VMH11/simulator/index.html](https://robbbates.github.io/VMH11/simulator/index.html)**: nothing to install, on a computer or a phone. It is the whole machine, with all of its ROMs and a full SD card, at the speed that it is designed for. Pick a ROM bank from the table, and a program from the list: Zork, chess, Tetris in Forth, CP/M, an Apple 1, a PDP-8.

To have it on your own computer, with files of your own in it, [download it](simulator/README.md).

**Eleven chips too many? [How about six?](#a-chip-off-the-old-block)**

**Understand it:** [the walkthrough](docs/walkthrough.md) starts from nothing, and goes from one tick of the clock to a whole language.

> **This is a work in progress.** The design is complete and tested in software, down to the fuses of the logic chips, and everything below runs in the simulator. But **no VMH11 has been built yet,** no real SD card has been near it, and the board is not routed. How fast it can run is worked out from data sheets, not measured. Things may still change.

## What it can be

Set the toggles, press reset, and it is another machine. Files live on an SD card.

| ROM bank | It becomes | What runs on it |
|---|---|---|
| 0 | **[B8Script](https://github.com/robbbates/B8Script)** | A tiny language in which every command is one character, with an editor. [More](docs/interpreter.md) |
| 1 | **BASIC** | As Microsoft's BASICs of the 1970s, with decimals, strings and arrays, and 98 games from David Ahl's *BASIC Computer Games*. [More](docs/basic.md) |
| 2 | **Smalltalk** | Everything is an object, and you can open and change all of it while it runs. Several programs at once, each in its window, and a small adventure that you build on while you play it. [More](docs/smalltalk.md) |
| 3 | **UCSD Pascal** | The system of 1979, with its own editor and compiler. [More](docs/pascal.md) |
| 4 | **Lisp** | Small enough to understand all of it. [More](docs/lisp.md) |
| 5 | **Forth** | The standard of 2012: a language that you build out of your own words. With Tetris. [More](docs/forth.md) |
| 6 | **Prolog** | You say what is true, and ask. With grammars, `setof`, `trace`, and 21 programs, from a family to the zebra's owner. [More](docs/prolog.md) |
| 8 | **A COSMAC ELF** | An RCA 1802 of 1976 with sixteen keys, two digits and a picture, on the terminal or on [the panel](docs/panel.md). Or Mike Riley's Elf/OS with BASIC, Forth and Lisp, or RCA's Studio II with eight games by Paul Robson. [More](docs/elf.md) |
| 9 | **CP/M 2.2** | On a Z80, with sixteen drives. It runs Turbo Pascal, BBC BASIC, a C compiler and games. [CP/M](docs/cpm.md), [the Z80](docs/z80.md) |
| 10 | **FLEX** | On a 6809. [More](docs/6809.md) |
| 11 | **A 6502, four ways** | An Apple 1 with Microsoft BASIC and Microchess. A KIM-1 with six digits and a keypad, on [the panel](docs/panel.md) or on the terminal. A Commodore PET that runs real PET games. And CP/M-65, with an assembler, a BASIC, a Forth and Pascal. [More](docs/6502.md) |
| 13 | **A PDP-8** | DEC's minicomputer of the 1960s, 12 bits wide and with one register. It runs OS/8, with BASIC, FORTRAN IV and TECO. [More](docs/pdp8.md) |
| 14 | **A PDP-11** | An 11/40 that runs MINI-UNIX, the Unix of 1975 for the small ones. Its disk is not here: you fetch it. [More](docs/unix.md) |
| 15 | **A ZX81** | Sinclair's of 1981, with 16K. One key is a whole word of BASIC, and its games play from the card at their own speed. [More](docs/zx81.md) |
| 16 | **Zork** | Zork I, II and III, and most of the text adventures written since. [More](docs/zork.md) |
| 17 | **CHIP-8** | Fifty small games of 64 by 32 dots, on the terminal, with the keyboard or the keys of [the panel](docs/panel.md). [More](docs/chip8.md) |
| 18 | **Chess** | In the machine's own code, with all the rules. It thinks while you think. [More](docs/chess.md) |
| 19 | **Reversi** | In the machine's own code, and it thinks while you think. [More](docs/reversi.md) |
| 20 | **A RISC-V** | For programs in C, which you compile on a PC with one line. With 2048, QR codes and an unzip. [More](docs/riscv.md) |
| 24 | **A file manager** | Moves files to and from a PC over the serial line. [More](docs/files.md) |
| 25 | **Benchmarks** | How fast it is in its own machine code. [More](docs/benchmarks.md) |
| 26 | **A text editor** | The whole screen, for programs in any of these languages, or a letter. [More](docs/editor.md) |
| 27 | **A spreadsheet** | Budgets and lists, with formulas as in Google Sheets, in CSV files. [More](docs/sheet.md) |
| 28 | **A calculator** | Scientific, with parentheses or RPN, and whole numbers in four bases for programmers. Twelve digits. [More](docs/calculator.md) |
| 29 | **A terminal** | For BBSs and Linux over Wi-Fi, with a phone book, files both ways, and a card that is an option. [More](docs/terminal.md) |
| 31 | **Tests** | For the first time a new board is switched on. [More](docs/power-up.md) |

The other 6 are free.

## How can 11 chips do that?

Three ideas:

1. **It only ever moves bytes.** In each tick of the clock, one block puts a byte on the bus and another takes it. Most instructions are a row of two to six such moves. That is the *move*.
2. **Programs and data are kept apart.** The machine's own code is only in ROM, and the RAM is only for data. That is called a *Harvard* machine, and it saves the chips that would switch between the two.
3. **The ROM holds an interpreter.** It reads a program out of RAM and does what it says. So what you use is an ordinary computer, with program and data together in RAM, a *Von Neumann* machine. It just isn't made of chips.

The name says it twice: a **V**irtual **M**achine **H**ybrid on **11** chips, and **V**on Neumann, **M**ove, **H**arvard.

It moves a byte in nearly every tick, some 7 million in a second. By the count of its steps, that is enough to be a Z80 at about 2 MHz, or an Apple 1 at nearly its full speed. [`benchmarks.md`](docs/benchmarks.md) has the comparisons.

| | |
|---|---|
| Chips | 8 × GAL22V10, a 512K flash, a RAM, a UART. And an oscillator |
| Clock | 7.3728 MHz, for the machine and the serial line |
| Memory | 64K of RAM, and 16K of ROM at a time |
| Screen and keyboard | A terminal, or a PC, on a serial cable at 115,200 baud |
| Storage | An SD card module, on spare pins of the UART |
| Instructions | 244 codes. Most are 1 to 4 bytes long, and a call is 6. [All of them on one page](docs/cheat-sheet.md) |

## Where to read on

| You want to | Read |
|---|---|
| **Understand it** | [The walkthrough](docs/walkthrough.md), with [the block diagram](docs/block-diagram.md) beside it. [The stepper](stepper/index.html) shows every step as it happens: download it and open it |
| **Use it** | [The simulator](simulator/README.md), then the page of the machine that you like, in the table above. In the languages and the computers, [Esc as the very first key](docs/start-pages.md) shows how to begin, and starts programs by a digit. [Files on the SD card](docs/sd-card.md) |
| **Know the hardware** | [How it works](docs/hardware.md), [every pin](docs/wiring.md), [the GALs](gal), [the steps](gal/steps.txt). [The boards that can go beside it](docs/boards.md), and [the front panel](docs/panel.md), with keys and digits |
| **Program it** | [The instruction set](docs/instruction-set.md), [the cheat sheet](docs/cheat-sheet.md), and any `.asm` file in [`banks/`](banks/README.md) |
| **Build one** | [What you need](#what-you-need-to-build-one), below. [The power-up guide](docs/power-up.md): a few chips at a time, and what to measure. [What each of 1,474 faults looks like](docs/faults.md) |
| **Change it** | [Building and testing](docs/building.md), [why it is as it is](docs/decisions.md), [what to know before you change a ROM](docs/maintaining.md) |

**The folders.** [`banks/`](banks/README.md) has every ROM, on the same shelves as the toggles: its source, example programs, and the software that others wrote for it. `gal/` has the logic chips, `kicad/` the boards, `tools/` the assembler, the simulators and the tests.

## What you need to build one

**[Build one of your own](docs/build-one.md)** has it all in one place. In short:

| | |
|---|---|
| **Parts** | Eight ATF22V10C, an SST39SF040, an AS6C1008, a TL16C550C, an oscillator, and small parts. [The list](kicad/README.md#parts), and [as a table for a shop](kicad/computer/bom.csv) |
| **Schematic** | [PDF](kicad/computer/vmh11-computer-schematic.pdf), or [KiCad](kicad/README.md) |
| **Netlist** | [Every wire](docs/netlist.md), with the pins of parts that fit a breadboard. [KiCad's form](kicad/computer/vmh11-computer.net) |
| **Board and Gerbers** | **Not yet.** They come here when a board has been built and works |
| **Firmware** | [Eight `.jed` files](gal) for the logic chips, and [`flash.bin`](banks/shared/flash.bin) for the ROM |
| **Software** | On [the SD card](docs/build-one.md#the-sd-card), out of the simulator. [What you have to fetch yourself](docs/extras.md), and where |
| **Tools** | A programmer for the 22V10 and the flash, a 5 V supply, a USB serial cable, a multimeter |

No special box is needed. [Three more boards](docs/boards.md) are extras: slots with a timer, a display, and a keypad. **Everything runs without them.**

## What VMH11 stands for

What it stands for is [further up](#how-can-11-chips-do-that). What it *also* stands for has got out of hand:

- Very Many Hats, 11 chips
- Virtualized Micro-Hardware, 11 chips
- Versatile Multiplexed Homebrew, 11 chips
- Virtually Multiple Hosts, 11 chips
- Various Machines Housed, 11 chips
- Very Many Homebrews, 11 chips
- Vintage Multi-Hero, 11 chips
- Vault of Many Hits, 11 chips
- Very Modest Homebrew, 11 chips
- Versus Most Hardware, 11 chips
- Very Much Hacked, 11 chips
- Valid Memory Hallucination, 11 chips
- Vaporware Manifested Hardware, 11 chips
- Very Mild Hysteria, 11 chips
- Virtual Madness House, 11 chips
- Von Neumann Meets Harvard, 11 chips
- Vetoed More Hardware, 11 chips
- Voluntarily Missing Hardware, 11 chips
- Very Minimal Hardware, 11 chips
- Vintage Machines, Homemade, 11 chips
- Very Modest Homage, PDP-11

Honestly, I don't even know what it stands for anymore. But it is always 11 chips.

## A chip off the old block

Five chips off, to be exact. VMH11 has a little sister: **[B8SIX](https://github.com/robbbates/B8SIX)**, a 4-bit computer on **six** chips. *Honey, I shrunk the computer again!*

She has one logic chip each for the program counter, the memory address, the arithmetic and the control, and then a ROM and a RAM. She has a serial line but no serial chip, and no instruction register at all. Yet she speaks B8Script, all of it but the Z80 code, and 43 of its programs run on her unchanged: Tetris, 2048, a dungeon, and 250 digits of pi. She takes about six times as long as her big sister, and she doesn't mind.

She hasn't been built yet either, but you can [try her in your browser](https://robbbates.github.io/B8SIX/simulator/index.html).

## Software by others

CP/M, FLEX, Microsoft BASIC, BBC BASIC, Microchess, the UCSD p-System and the Zorks are their owners' work, each under its own terms. The CHIP-8 games are from the CHIP-8 Archive, where their authors gave them to everyone. The folder's readme quotes them. On the RISC-V, 2048 is by Maurits van der Schee and the QR codes are by Project Nayuki, both under the MIT licence, and the unzip has Mark Adler's `puff`, from zlib. The C compiler that runs on it, C4, is by Robert Swierczek, under the GNU GPL, version 2. On the 6502, CP/M-65 is by David Given, with Altirra BASIC by Avery Lee, DwarfStar by Ivo van Poorten, lbForth by Leif Bruder and Henrik Löfgren, and Pascal-M by Niklaus Wirth, Mark Rustad and Hans Otten. The PET's petfall is by Rafael Ostertag. [Their licences](banks/computers/6502/software) are beside them. **The p-System's volumes are for education, research and non-profit use only.** B8Script is [Robb's own language](https://github.com/robbbates/B8Script), under its own licence.

## Licence

VMH11 is copyright 2026 Robb Bates ([@robbbates](https://github.com/robbbates)), under the [PolyForm Noncommercial License 1.0.0](LICENSE.md): the design, the board, the logic, the ROMs, the tools and the documentation.

- **Build one, change it, share it, learn from it,** for anything that is not commercial.
- **The licence and the credit go with every copy,** with the `Required Notice:` line at the top of [`LICENSE.md`](LICENSE.md).
- **To sell it, or something made of it,** ask first.
- **Programs that you write for it are yours.** The RISC-V's [C library](banks/computers/riscv/c), which goes into each of them, is under the MIT licence.

That is for what is mine. [The software by others](#software-by-others) has terms of its own, and OS/8 and the UCSD p-System are for non-commercial use only as well.

## AI content disclaimer

VMH11 is my own design. It began as one more try at a minimal TTL computer and grew from there, one idea at a time: a machine that only moves bytes, PC chips that take care of a jump's two bytes by themselves, a sequencer that holds the step and not the instruction, toggle switches that turn it into another computer, and the rule that it never gets a twelfth chip. B8Script, the first language it ran, is mine too. Much of the work here (logic equations, the interpreters in ROM, the simulator, code, tests and documentation) was created or refined with the help of AI.

The AI tools were used for drafting code, generating test cases, writing documentation, and exploring design ideas. I see this as part of a long tradition. Scientific calculators replaced slide rules, assemblers replaced hand-coded opcodes, optimizers tightened loops, logic minimizers fitted GAL equations, and simulators replaced breadboarding every idea. Each of those tools let builders spend less time on the mechanical parts and more time on the interesting ones. AI is the latest tool of that kind.

What hasn't changed is responsibility. The machine, its concept, the architecture, the design decisions and the direction of the project are entirely mine. My instructions to the AI were specific: I must understand all the code and every circuit, so they are written plainly, and every trick they use is explained, so that I, or anyone else, can wrap their head around them. If you don't understand the design, you don't own it. Everything here has been reviewed, tested, and run. If something is wrong, that's on me, not the tool.

I know some people prefer to build without AI, and I respect that. For me, it shortens the distance between an idea and a working machine, which leaves more time for exploring, and exploring is the part I enjoy.

— Robb Bates
