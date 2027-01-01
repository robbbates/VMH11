# Why it is as it is

What was decided about VMH11, and the reason. The goal behind all of it: **as few chips as possible, and still a complete, usable computer.** A few more steps in the code are fine if they save a chip.

- [The hardware](#the-hardware), [the instruction set](#the-instruction-set), [the SD card](#the-sd-card)
- The ROMs: [B8Script](#b8script), [BASIC](#basic), [Lisp](#lisp), [CP/M](#cpm), [the Apple 1](#the-apple-1), [Zork](#zork), [tests and files](#tests-and-files). FLEX's and Pascal's are in [`6809.md`](6809.md) and [`pascal.md`](pascal.md)
- [What was turned down](#what-was-turned-down)
- [What only a real board can tell](#what-only-a-real-board-can-tell)

## The hardware

| Decision | Why |
|---|---|
| **No chip is ever added** | Robb: "That's a hard no. Hardware bloat is what killed all the other designs" |
| **The machine's own code is only in ROM** | Code size is paid only once, and ROM and RAM need no shared address bus: that is two or three chips fewer. PC reaches only the ROM, so nothing in RAM can be run by the machine itself |
| **SEQ holds the step, not the instruction** | Robb's hunch: "the SEQ is basically just a latch and counter. Not much going on there." It held the instruction and counted, and CTL worked out everything from both. Now SEQ goes from step to step by a table, [`gal/steps.txt`](../gal/steps.txt), and CTL only turns a step's number into lines. No chip more, CTL's longest line fell from 9 products to 5, and an instruction can be any row of steps. It is microcode, in two GALs |
| **The steps' numbers keep `/RD` quiet** | Found in our own review, on paper: while SEQ's bits change one after another, CTL could turn `/RD` on for some nanoseconds, and the UART would throw a character away. 38 changes of step had it. A new numbering has none, and `tools/steps.py` refuses one that does |
| **One sequencer GAL and one control GAL** | Fits once the UART shares `/RD` and `/WR`, and the ALU decides jumps |
| **ALU in two GALs, holding A and carry** | No separate register or buffer for A |
| **Carries two bits at a time** | The last bit of an add waits for four signals, not seven. 45 ns off the step, for longer equations in the same two chips |
| **Two PC GALs, 16K of ROM, jumps to any byte** | SEQ remembers the sixth bit of a page on its last free pin, and PC is cleared by the clock in RESET and WAKE. So no output of any GAL is free now. `DISP` reaches only the lower 8K |
| **Five toggles choose one of 32 ROM banks** | The flash is an SST39SF040 of 512K, and the machine reaches 16K. (It was 128K, 8K and four toggles.) Five switches and a resistor network, no chip and no GAL change, and all of the flash can be used. [B8Script](https://github.com/robbbates/B8Script) in one, a BASIC in another, and room to try a new build without losing the one that works |
| **One-byte cell addresses, always in page `$FE`** | Shorter code. The page was 0 at first. CP/M and a 6502 both keep their own things in page 0, and a 6502 has its vectors in page `$FF`, so a ROM bank that runs either wants those two pages to be plain RAM. Only MARH's equations changed, and a cell costs what it did |
| **IO is 16 addresses, `$FEF0` to `$FEFF`, with a header** | The UART keeps `$FEF8`. The other eight are for a chip on a 2 x 12 header, a second UART for one. A jumper on /CS2 lets the same board take GALs with 32. It costs 8 cells |
| **UART at `$FEF8`-`$FEFF`** | No decoder chip, only A3, and one-byte addresses reach it |
| **The UART's select line is a register** | It changes with the address, not two chips after it. Faster, and the UART never sees a false read when MAR leaves it |
| **MAR counts by a fixed rule** | Cheap filling and copying, with no bits spent on it |
| **No line for pointing MAR high at the cells** | Both MAR load lines on means "the high half becomes `$FE`". The line this replaced, `MARH_CLR`, gave CTL the pin the clock needed |
| **The clock goes through CTL** | `/WR` and the clock are then late by the same delay, so a write ends before the address or the data can move |
| **One 7.3728 MHz oscillator** | It runs the machine and the UART, which can divide it into every usual baud rate. It needs 10 ns GALs for the two ALU chips, where the longest path spends its time. The other six stay at 15 ns |
| **115,200 baud, with the UART's FIFOs and flow control on** | A full screen takes a sixth of a second, not two. The FIFOs let 16 characters wait, so that keys that come together, such as an arrow key's three, are not lost while a program is busy. Flow control lets numbered lines be pasted, which take longer to put away than the FIFOs can cover. All three cost 6 bytes |
| **Reset is cleaned up by the sequencer** | Reset is a step of its own, with the ROM silent, and the step after it differs in one bit. So no register that misses the first edge can do harm. PC is cleared by the clock in both, which took `/RST` off the two PC chips. The UART's reset is turned upside down by one transistor |
| **Nothing is written while reset is held** | Found on paper: reset clears SEQ's bits not quite together, and for a nanosecond they can spell a step that writes. One track, `/RST` to pin 8 of CTL, and three words in its fuses. No product more. Other step numbers would do it too, but they need other pins on SEQ |
| **Reset from a DS1813** | It holds reset for a set time after power comes up, and handles the button |
| **The flash and the UART in PLCC, in sockets** | The UART's DIP is ending. The flash in a PLCC comes in 55 ns, which takes 15 ns off the longest path. That stays as margin: the clock is the same, because the RAM's write is the next limit |
| **CLKD and `/IRQ` on the expansion header** | A timer or an interrupt was not to be had without a chip, and this puts that chip where chips are not counted: on a card. The clock has a resistor of its own, R9, so that a long wire can't disturb the machine, and `/IRQ` has the fifth resistor of RN1, which did nothing. It ends at pin 13 of SEQ |
| **The interrupt lines go to SEQ, not to CTL** | Robb's idea: "run /IRQ into SEQ and then we can add some steps". CTL would pass a line that changes at the wrong moment on to two chips, and they could disagree about a jump. SEQ looks once, at the clock's edge. An `LMPD JNZ`, which ends an emulated jump, falls through when a line asks, at no cost in steps. `DISP` and `NXD` do not look: a `DISP` comes straight from a FETCH, and there SEQ has no product to spare. A program that never jumps is not asked, and there is no such program |
| **`NXA` and `NXD`: a pointer walks in one instruction** | Every interpreter's commonest work is to add 1 to a pointer of two bytes and take what is there, or go where it says. That was four instructions and 10 steps, or 12, with a question for the page that is crossed once in 256 times. Now SEQ asks it, for it sees the bus: is the byte that goes by a 0? Six steps. It costs 16 codes, six numbers for steps, MARL's free pin, and the rest of SEQ |
| **`NXD` ends like `NXA` when a page is crossed** | The jump would take steps of its own, and SEQ had no numbers left. So the program has two instructions behind one `NXD`, and they run once in 256 times |
| **`DISP` reads its byte once** | It read it twice, once for the page and once for the low half. Now PCH takes the page straight from the bus, out of the same byte. PCH needs no wire for it: the page bits P0 to P3 live in PCH, and the data lines that feed them were there. P4 and PC7 went over to PCL to make room. A step less in every command of every interpreter |
| **The codes stand in no order** | SEQ has 84 products for the number of the next step, and needs 84. With the codes in an order that a person would choose it needed more. Only `$00` to `$0F` and `$5A` were kept, for the free runs are made of them. The assembler and the cheat sheet know the codes, and nobody else has to |
| **`LMPD` and `LMPA`: `LMP` that runs on** | Every interpreter here ends an instruction with `LMP`, `DISP`, or gets a byte with `LMP`, `LDA M+`. In one instruction each is a step and a byte less. That is worth 1.6% to 4.5% of the speed, and up to 440 bytes of a ROM. It costs four codes, five numbers for steps, and nearly all that was left in SEQ. No chip and no wire |
| **The UART's interrupt line goes to SEQ too, and no ROM turns it on** | A track costs nothing now, and is a wire soldered on afterwards. With it the emulated processors could have interrupts one day. True interrupts for VMH11 itself can't be had: PC can't be saved in the middle of a program |
| **The base design always stays at 11 chips. Anything added is only ever an option** | Robb's rule. Features creep, and more hardware is what ended the designs before this one. A panel or an expansion card may add what it likes, and VMH11 is whole without it |
| **Pin 1 of the RAM's socket is on RESET, not on ground** | It has nothing inside the 128K chip. With RESET there, the socket has every line that a small board with more RAM and a map of pages would want, so such an option needs no other change here. It costs one track |
| **A board for 11 chips, with nothing on it that is not used** | Overlap was turned down, so its socket, its capacitor, its eight links and its jumper are gone. The ROM's data pins go straight to the data bus, and its `/OE` to `/ROM_OE` |
| **J3: six pins for an SD card** | GND, VCC, MISO, MOSI, SCK, CS: the order of the common micro SD module, so it plugs in. It was eight pins for general use, before the card had a use for them. `/DSR` and `/RI` are left on the UART, held high |
| **Files on an SD card, on J3, with no change to the board** | The machine had no way to keep a program but the terminal. A module with its own regulator and level shifter hangs on four of the UART's spare pins, and the ROMs drive it a bit at a time. See [`sd-card.md`](sd-card.md) |
| **Card data on `/DTR`, select on `/OUT2`** | The other way round from the first suggestion. The bit to send is in the carry, and with the data in bit 0 of `MCR` one subtract puts it there |

## The instruction set

| Decision | Why |
|---|---|
| **Sixteen registers, which are cells** | A cell's address was a byte and a step, a quarter of all that ran. The first 16 cells are named in the instruction byte, and MAR takes the number while the byte goes by |
| **Eight value registers and eight index registers** | Not every register needs every instruction. A pointer never needs what a number does. So registers 0 to 7 have `STC`, `XOR` and `ADCS` in one byte, and 8 to 15 have `LML`, `POP` and `STA (i)` |
| **INC, DEC and POP** | Adding or taking 1 was written 495 times in five ROMs, as two instructions. DEC leaves MAR where the cell points, for stacks, and POP reads that byte too |
| **No one-instruction push** | The pointer needs the only adder there is, through A, and A has the byte. It can be done by naming the cell twice, but that is no shorter and no faster than `STA (i)`, `INC i` |
| **Short jumps, and no half-jumps** | 35% to 60% of jumps stay in their page. And every jump's two bytes come in a row, so PC only has to remember the last byte that went by |
| **Four long instructions: a block store, STC, RET and CALL** | The machine cannot read its ROM as data, and PC cannot talk on the bus. So every byte of a table and every return address was an `STI`: 38% of B8Script's ROM. These four take that work, and need no chip |
| **`DISP`, and sums into a cell** | `DISP` is a whole jump from one byte of RAM, in 1 byte and 3 steps (2 today) where it was 3 and 6. `ADDS` adds to a cell and stores the sum there. An 8080 in this machine's code took 10% fewer steps with them |
| **A handler starts at a place that `DISP` can reach** | One byte gives `DISP` 256 addresses, 32 bytes apart. So the assembler has `PLACE`, which goes to the next one, and `LOOSE`, which marks a piece that it may move into the bytes left between: [`instruction-set.md`](instruction-set.md#places) |
| **Text in ROM is a block** | The ROM can't be read as data. So a text is `$5D` and then the characters, up to and with a 0: a byte a character and one more. The assembler's `TEXT` does it, from a string or a file |
| **A language whose commands are bytes has no table** | `DISP` can reach 256 places, so the byte itself is the address of its handler. The processors that this machine plays had it so from the start, B8Script since `NXD`: a table between the two would cost 9 steps for every character |
| **Where there are few commands, a table in RAM, filled at start-up** | BASIC's keywords have one. ROM can only be read where PC points. It is one byte for a command, since `DISP` |

## The SD card

| Decision | Why |
|---|---|
| **The card has its own layout, not FAT** | File n is 256 sectors from sector 256 n, and its directory entry is entry n: nothing is in pieces, there is no map of free space, and a sector's number is two bytes that need no sums. 255 files in a folder. A PC can't see the files: the simulator page and `tools/card.py` carry them across as an image |
| **Twelve folders, one for each kind of file** | One list of 255 was too short for everything, and every language showed all of it. A folder is the high byte of the sector's number, which was 0 until then: two bytes of code in each ROM. A longer list, with a file's number of 16 bits, would have cost more code and up to five seconds for a name that is not there: [`sd-card.md`](sd-card.md#the-folders) |
| **CP/M: sixteen drives, blocks of 16K, no checksums** | So that the maps of all sixteen take no more memory than those of four with blocks of 4K: [`cpm.md`](cpm.md#why-the-blocks-are-so-big) |
| **A file's length is three bytes** | Byte 15 of a directory entry was 0, and is now the length's top byte: so a story can fill the 128K that a file has room for, and a longer one goes on in more files. B8Script, BASIC and Lisp store a 0 there when they save, so that a file saved in the entry of a deleted story has its own length: [`sd-card.md`](sd-card.md#a-length-of-three-bytes) |
| **A file is plain text** | For BASIC too: `SAVE` is `LIST` with the characters going to the card. Saving the crunched program was counted, and is only about 60 bytes smaller. Text can be read anywhere, and a change of tokens breaks nothing |
| **A card is formatted once, and not by the ROMs** | By `tools/EMPTY.IMG.xz` written to it from a PC, or by `FORMAT.BAS`. On a card without our mark every command says so and stops. So no command in any ROM can wipe a card, and a camera's card is never written to |
| **The card is started again for every command** | It costs a tenth of a second, and a card can be swapped at any time with nothing to tell the machine |

## B8Script

| Decision | Why |
|---|---|
| **B8Script's checks are made where they are needed** | Every check is still made, and a faulty program prints what it always printed. But a command tests the data stack only if it takes from it, both stack pointers are tested with one compare, and a checked build joins a variable to `@` `!` `^` as an unchecked one does. The checks cost a third of the steps, and now cost a fifth of what is left without them |
| **Each letter and digit has a handler of its own, written out by a macro** | The character is the address, so the handler knows which one it is, and nothing has to work out a cell or a number from it. `x@` is written out 26 times, for it is what programs do most. `x!`, `x^` and a letter alone are in one place. It took 2,500 bytes, 7,240 are still free, and the speed runs and the games take 15% fewer steps |
| **Power-on clears the program, reset keeps it** | Told apart by two tests: are two bytes that this ROM leaves still in RAM, and is the text all below `$80` up to a NUL. See [`interpreter.md`](interpreter.md#tricks-worth-knowing) for what that gets wrong |
| **The utilities are B8Script, and run after the program's NUL** | Nothing new in the interpreter, the program in memory is not touched, and they can be published for other machines. `PROG` and the heap limit do not move |
| **The utilities are packed** | When a character took two bytes of ROM they did not fit without it. At a byte a character they would be 1,256 bytes. With the 58 commonest pairs of characters as one byte each they are 228 less, after the 42 bytes that unpack them. It has stayed |
| **The full error report** | Line and column, and both stacks. It costs `$` 6 steps in a checked build, to keep the address that a `Q` has to show |

## BASIC

| Decision | Why |
|---|---|
| **One BASIC, with decimals** | There were two. The one of whole numbers was 1.3 to 3 times as fast, but no listing of the 1970s runs without fractions, and a user had to know which was which. A number here stays whole for as long as it can, so most programs lose little |
| **BASIC in ROM bank 1, written straight in machine code** | A byte code with short calls was counted for `LIST` and would not have paid for its inner interpreter. |
| **BASIC: a page of RAM for each string variable, and a fixed place for each name** | RAM is plentiful and ROM is not. No string ever moves, nothing is tidied up, and no name is searched for |
| **BASIC remembers where a line was found** | `GOTO` and `GOSUB` looked from the top of the program every time, 60 steps a line. 32 addresses are kept now, in a part of the variables' first page that no name reaches, so that whatever clears the variables forgets them too. 49 bytes |
| **BASIC leans on flow control for pasting** | Crunching a line takes far longer than the line takes to arrive at 115,200 baud. With the UART's own RTS nothing is lost, and it cost no code beyond the start-up |
| **BASIC: the eight pages for strings being made are a stack** | A `+` whose left side is in one of them makes its answer there and frees the pages after it, so a long chain needs a page or two. A ninth page is error `OM`, where it used to be a wrong answer |

## Lisp

| Decision | Why |
|---|---|
| **Lisp in ROM bank 4: the evaluator in machine code, and what remembers its way by `DISP`** | A routine here cannot call itself, and Lisp is routines that call themselves. In 8K the way out was a small machine for lists, with Lisp written in its instructions. With 16K and registers the evaluator is machine code: what waits is one byte, the place that `DISP` is to jump by. It is 6.5 times as fast. The small machine still does what is seldom done: [`lisp.md`](lisp.md) |
| **Lisp: a value is an address that divides by 4, and a number is a cell** | A cell is four bytes: two values. Bit 1 of its first byte tells a cons from a number, a closure or a macro, and the two bits 0 are the collector's. A number needs all 16 bits to be the same number as in B8Script and BASIC, so it cannot be the value itself. Every sum makes a cell, and the collector takes it back |
| **Lisp: symbols in a place of their own, names in a row beside them, and a string is a symbol** | A symbol is known by its address alone. Its cell has its value and where its code is, so finding a function's value or a built-in's code is one fetch, and working an expression out never looks at a name. `nil` is the first symbol and both its halves are itself, so `car` and `cdr` of `nil` need no test. A string is a symbol whose name starts with a quote mark: no code of its own |
| **Lisp: the collector marks by turning pointers round, and then sweeps** | A list can be as deep as there are cells, and no stack is big enough to be sure of. Deutsch, Schorr and Waite's way needs no memory at all. A collection is 0.04 seconds |
| **Lisp: its library is Lisp** | `list`, `append`, `mapcar`, `equal`, `assoc` and the rest are 806 characters that power-on reads as if they were typed, where machine code or core would have been more. `pp` shows any of them. They are slower than built-ins would be |
| **Lisp: `save` writes what the names are now, as text** | A file is what `pp` prints, so a person can read it, and a file typed on a PC loads. A symbol has a mark that says a person gave it its value, so the library is not saved with it. A function made inside another is saved without the variables it remembers |

## CP/M

| Decision | Why |
|---|---|
| **CP/M itself comes from the card** | The CCP and the BDOS are Digital Research's, assembled from their source to where this machine wants them, and most of the BIOS is 8080 code beside them. The ROM holds the Z80 and six things that no program can do for itself here. A BDOS of our own would be faster and does not fit: the study counted it at 8,700 bytes |
| **CP/M and its programs are in the repository** | Under the permission that Bryan Sparks gave in July 2022, whose text is beside them with where each file came from: [`banks/computers/cpm-disk/`](../banks/computers/cpm-disk). BBC BASIC is there too, under its own zlib licence. ZEXDOC, the test of a Z80, is not: it is fetched when it is run |
| **CP/M: `DAA` and `PUSH PSW` work the flags out, and nobody before them** | Every sum leaves its numbers behind, and those two do the rest |
| **One sector in memory, written when the keyboard is asked** | CP/M moves 128 bytes and the card 512. A changed sector goes to the card before another is read, when a program asks the keyboard for anything, and at a warm start: so nothing is unwritten at `A>`, or while a program waits for you |
| **A sector that cannot be written is said, and dropped** | The program was told long ago that its record had gone. If a read or write of the disk finds it out, that fails: `Bad Sector`. If the keyboard does, the ROM prints `Not written`. The sector is not kept for later, because the card that comes back may be another card |
| **In CP/M's ROM, page `$FF` holds the flags' table** | B8Script's and BASIC's leave that page empty. Here the page gives CP/M's programs 256 bytes more |
| **Every handler ends with its own copy of the fetch** | 6 or 8 bytes each, 1,517 in all. A jump to a shared copy would be 3 steps more, in 37 |

## The Apple 1

| Decision | Why |
|---|---|
| **The 65C02's memory is all RAM but page `$FE`** | A store outside zero page borrows a byte of page `$D0` for 37 steps, and gives it back. A page of the ROM's own would save 14 to 27 steps a store, and 0.5% to 2% of a program: `OWNPAGE` in the source builds it that way |
| **The monitor is ours, and WozMon comes from the card** | No written licence for WozMon was found. Ours was written from what its commands do. A `WOZMON.A1` on the card goes over it at every reset |
| **Microsoft BASIC is made from Microsoft's source** | It is under the MIT licence since 2025. `tools/macro10.py` reads as much of the PDP-10's MACRO-10 as it needs, and the lines for this machine are a sixth computer beside the ones it knows |
| **Microchess is in the repository, for the Apple 1** | Peter Jennings's own copy has a BSD licence at its head, and [his page](https://benlo.com/microchess/) puts what is derived from it under the MIT licence. Only its keyboard and screen are changed |

## Zork

| Decision | Why |
|---|---|
| **The three Zorks are in the repository, and no other game** | Microsoft put their source under the MIT licence in November 2025, with the story files beside it: [`banks/games/zork/stories/`](../banks/games/zork/stories) has them unchanged, with the licence and where each came from. Every other Infocom story is still somebody's property |
| **A story's dynamic memory stays in RAM, and the rest comes from the card a sector at a time** | A story is up to 512K and the RAM is 64K. What a story changes is small, 11K of Zork I, and has to be there. The rest never changes, so a sector of it can be dropped and read again: the RAM above the dynamic memory is 98 slots of a sector each, and one that has not been wanted for a while is used again |
| **Every byte of a story is found through a table of RAM pages** | A table in RAM says, for each 256 bytes of the story, which RAM page they are in, or that they are still on the card. So one short read does for all of a story of up to 512K |
| **After every sector, Zork's ROM asks the card if it is there** | A card pulled out in the middle of a sector reads as `$FF`, and nothing says so but a checksum that costs more to check than the sector does to read. One more command does: a card that is gone cannot answer it. It is in the 16 thousandths of a second that a sector takes |
| **A saved game is the ROM's own kind of file** | The stack's two pages and the dynamic memory, as they are: one sector and 23 for Zork I. The form that other interpreters share, Quetzal, would need the memory packed and the stack taken apart, for a file that only this machine will ever read |
| **Lines break where Frotz breaks them** | So that the ROM's text can be held against Frotz's to the character, line breaks and all: after a space, and after a hyphen |
| **The random numbers are a 16-bit xorshift, stirred by the wait for each key** | Small, and the same in the reference and in the Frotz that the tests use, so that a whole game can be played the same way in all three. In the tests nothing waits, so nothing stirs |

## Tests and files

| Decision | Why |
|---|---|
| **A test ROM in which each part leans only on what is proved** | A new board that shows nothing could be anything. So the first letter needs no RAM, no `CALL` that comes back and no jump with a condition, and the RAM test keeps its counter in the UART. When it can't speak, the page that it stops on is the answer. See [`power-up.md`](power-up.md#how-the-roms-work) |
| **Three free runs, not one** | The first is one byte 16,384 times. Breaking every wire showed what that can't see: a data line that is stuck at the level it has anyway, and every joint that only a jump or a load of MAR uses. The other two are for those |
| **Two images for the flash** | Who powers up a new board needs the free runs for an hour, and nobody after that. In `flash.bin` they would take three ROM banks for good. So `power-up.bin` has them, and is programmed first: [`power-up.md`](power-up.md#8-the-everyday-flash) |
| **Files from a PC, in ROM bank 24** | XMODEM and YMODEM over the serial line, for the files that all the ROMs share. One ROM of its own, 2,490 bytes, and not 800 more in each language. CP/M's drives get a program of their own under CP/M. See [`files.md`](files.md) |

## What was turned down

| Idea | Why not |
|---|---|
| Overlap: a twelfth chip | An instruction would be fetched while the one before it still works. At the most 14% to 20% fewer steps, and it is not known to fit |
| A stack pointer chip | It would save 6 or 7% of the steps in B8Script and Pascal, and nothing in the rest. Stacks live in RAM |
| CALL that saves PC | PC would need two buffer chips to reach the bus, and more than four steps |
| Stack pointer in RAM, updated by hardware | About four more chips, and 6 to 7 steps |
| Return stack in software | About twice the steps of one return cell per routine. All it adds is recursion |
| A second address pointer, to hold the place in the program | It has to be readable, so it is two chips on the data bus, and more for its control lines: 13% of the steps |
| Storing A through a pointer of 16 bits, in one instruction | B8Script, BASIC, CP/M, Zork and Lisp all asked for it: 0.1% to 1.5% of their steps, and more in Lisp. There is one data bus, and MAR takes its two halves from it one after the other. The first half that comes moves MAR off the second, so it has to wait somewhere. `LMP` lets it wait in A, and here A is what is to be stored. Another place for a byte is another chip |
| Machine code in RAM | One address bus for ROM and RAM would cost half the RAM. And `STI`, `STC`, `CALL` and a block read the ROM and write the RAM in one step, which needs two addresses at once |
| One PC GAL and 1K of ROM | It works (commit `54ddd7e`), but the draft language filled it with no arrays and 3 bytes to spare |
| Jumps that land only on even addresses | It was the first way to 8K (commit `d0a2ba7`): one bit less of page to hold. It cost 240 bytes of ROM, and the assembler had to place everything that is jumped to |
| A battery on the RAM | It would keep a program through the night, with two diodes and a coin cell. Not wanted on the board |
| A CF card, a flash chip or a serial EEPROM for storage | Each was worked out on paper and none is on the board. Storage came through J3, as an SD card |
| FAT on the card | A PC could read it, but it is thousands of bytes. The page and `tools/card.py` do that job |
| Checksums on the card's data | Only the two that a card insists on, while it starts. The card checks its own flash |
| A test and a jump in one instruction | There are 500 pairs, but no one of them is common enough to earn a code |
| Moving a cell to another in one instruction | `LDA a`, `STA b` is written 487 times in five ROMs. One instruction would be a byte and a step less each time: half of one percent of the steps. With registers there is less still to win |
| A return that can be skipped | It would save 9 bytes of B8Script and 14 of BASIC, and no steps. Too little to be one more thing to explain |
| A program opening files of its own | B8Script has no command letter for it, and BASIC no bytes |
| BASIC's files as the crunched program | About 60 bytes smaller than text, for a file that nothing else can read |
| CP/M: starting the card again by itself when it fails | The ROM starts a card only at a warm start. After a card is changed, the first read says `Bad Sector`, and Ctrl-C puts it right. Starting it at once would carry on with a new card as if it were the old one, and lean on CP/M's checksums to notice |
| CP/M: not reading a sector that is about to be written whole | It saves one read for each sector that a new file gets: 1.7 of the 3.9 seconds that the card takes to save 51K. CP/M says when a block is new, and its own example BIOS uses that. It needs to know when the sectors after the first are new too, and the card would no longer be the reference's card, sector for sector. Left as the study left it |
| CP/M: changing B8Script's count for `n?` | Its waits take 1.2 times as long here as they say. Its README says which byte to change, but for `B8S.COM` the address in its table is 3 too high for the file as it is now (the count is at `1FBh`), and the files are Robb's |
| Lisp: a number inside the value | 14 bits and a mark, with no cell and nothing to collect: faster sums. But 16 bits is what B8Script and BASIC have, and a second kind of number for the ones that do not fit is code that 8K had no room for. The numbers 0 to 63 lie ready now, and make no cell |
| Lisp: `+` with any number of arguments | `(+ 1 2 3)` is an error. Each of the seven would need a loop over what is on the stack: about 60 bytes for something a second pair of brackets does |
| Lisp: property lists, arrays, and strings that can be taken apart | `assoc` does for the first two, slowly. Each of these wants instructions of its own |
| Lisp: taking back a symbol that nothing uses | The collector would have to move the row of names. A program that reads words from a person makes a symbol for each new one, and 960 is the end: `?too many names`, and everything defined is still there |

## How the chip count got here

| Version | Chips |
|---|---|
| Move-only, plain 74-series, add only | 19 |
| PC, page latch and control in 22V10s | 14 |
| IR, sequencer and control in 22V10s, full ALU | 11 |
| One-byte jumps, no page latch, 1K of ROM | 10 |
| Two-write jumps, 4K of ROM | 11 |
| A 13-bit PC, 8K of ROM | 11 |
| A 14-bit PC, 16K of ROM | 11 |

The designs before the last one, their studies and their trials are not in the folders any more. They are in git's history: the last commit that has all of them is `a305474`.

## What only a real board can tell

- **The clock.** [The timing](hardware.md#timing) is arithmetic on datasheets: the longest path is 107.5 ns, and a step is 135.6.
- **A real SD card.** The ROMs pass against a strict card in the tools. [`sd-card.md`](sd-card.md#untested-and-what-to-check-first-on-the-bench) lists what to check first.
- **A real terminal,** and flow control over a real cable.
- **The fuse files.** They come from `tools/gal.py`, and have not been through GALasm as a cross-check.
