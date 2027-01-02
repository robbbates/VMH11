# Before you change a ROM

What was learned the hard way while the ROMs were written. The manuals in `docs/` say how each ROM works. This says what will bite you. How to test each is in [`docs/building.md`](building.md).

## All of them

- **`LDA` and `STA` of a register or a cell move MAR.** After `LMP`, take what is there before you name a cell. Only `#n` leaves MAR alone. Most mistakes were this one.
- **To the next byte with `NXA`, or `NXD` to go where it says.** `INC i` with `LMPA` or `LMPD JNZ` behind it is the old way, and slower. `NXD` needs `LDA i`, `LMPD` behind it, or a jump there, for the one time in 256 when it does not jump. Then A has the byte, and the pointer is right.
- **`LMP` with `LDA M+` or `DISP` behind it is one instruction, `LMPA` or `LMPD`,** unless something jumps to the second of the two. `tools/asm.py FILE.asm --pairs` lists where the two still stand, and where an `NXA` or `NXD` could. The assembler never puts one in place of the other by itself.
- **Only `LMPD JNZ` and `LMPD JNC` listen to `/IRQ` and the UART's interrupt.** What stands behind them is for a page that was crossed. If a ROM is ever to use an interrupt, it is reached for that too, and has to find out which of the two it was: see [the instruction set](instruction-set.md#jumps). Until then, turn on no interrupt in the UART.
- **Every ROM clears the screen first,** with `INCLUDE banks/shared/clean.asm` behind the lines that set up the UART, and before it looks for the card. So nothing behind it begins with an empty line. It sends `ESC c`, which every VT100 knows. The test ROM and the three free runs don't have it. `node tools/test_clean.js` looks at every ROM bank. `tools/model.c` leaves those two characters out of what the tests read, right after the UART's speed was set and nowhere else.
- **RAM holds what the ROM bank before left there.** Clear a cell before anything looks at it, also in a routine that is called from two places. Zork didn't, and left out parts of its story now and then. `tools/test_junk.js` looks for it.
- **Bold is only ever a convenience,** for a terminal may not have it. Nothing may depend on it: whoever can't see it still has to be able to tell what is marked, by reverse video, a sign or its place. The same goes for color, underlined and italic letters. What both terminals surely know is in [the editor's list](editor.md#it-only-says-what-both-terminals-know).
- **`INC r` leaves the new value in A.** What A held is gone.
- **A routine has one pair of cells for its way back.** It can't call itself. The assembler lets routines share a pair if they are never under way together. It works that out from the source, so a jump that it can't see has to be told to it (`RETURNS`, `WAYS`).
- **`PLACE` is where `DISP` can go:** 32 bytes apart, and below `$2000`. `LOOSE` lets the assembler move a piece into the gaps. A piece without either belongs to the one above it.
- **`TWINS`** are labels that do the same, and a jump goes to the nearest. From a twin to the first of them the jump needs an `=`, as in `JMP READY=`, or it goes to itself.
- **A jump inside its own page is a byte and a step shorter.** So one byte more in a busy page can make other jumps long. Run the speed test before and after.
- **Loops that keep time count their steps.** They are written so that their jumps stay long. If the clock changes, so do they, and the UART's divisor.
- **The other ROMs must come out the same to the byte.** `git status` after `tools/build_roms.sh` shows it.

## B8Script

- **A character's handler stands at the character.** `PLACE $2B` is `+`. Every one of the 256 has to have something there: `OTHERS` fills in those that do nothing. The NUL is address 0, where RESET starts too: `LCR` is 0 only after a reset.
- **A handler starts with MAR on the character behind it.** That is worth steps, and gone after the first cell that is named.
- **End with `DONE`, `PAST` or `JUMPED`,** and see to it that every way round a loop has one of the last two: they listen to a line that asks, and `DONE` does not.
- **The letters and digits are macros.** A byte more in `VARIABLE` is 26 bytes, and a step more in it is 2 for every thousand that a program takes. `tools/profile.py b8s` counts them together.
- **`LOOSE WHOLE` stands before the loops that programs run through often,** so that the assembler does not cut them in two.
- `tools/harness_vmh11.py` watches every run for a use of MAR that the assembler's choice of a shorter form has broken.
- `MSLOOP` is how many looks at the keyboard make a millisecond. If `KEY` or `WAIT1` change, work it out again.

## BASIC

- `WAYS` says where a `DISP` can go: one kind each for `STAB`, `OPND`, `OPJN`, `OPJS` and `FMK`. A new statement or function goes in there too.
- The first page holds the statement loop.
- `PAUSE` should take 7,373 steps for a millisecond.

## Lisp

- A built-in function may change `V`, `E`, `T`, `N`, `M`, `H` and scratch cells. One that needs `X`, `ENV`, `F` or `Y` must be `ALONE` first, as `print` is.
- **A value that must live through `FINDCELL`** has to be in a cell where the collector looks: `V`, `E`, `X`, `ENV`, `T`, `N` with `M`, `F`, `Y`, `Z`, `W`, or the long stack. `test_lisp.py --stress` finds the one that was forgotten.
- A free cell has bit 0 on, and one in use has it off. Only while the collector runs is it the other way round.

## Smalltalk

- **`LIBRARY.IM`, `codes.asm` and `smalltalk.card` are made.** Change `LIBRARY.ST`, and `tools/build_smalltalk.py` compiles it.
- **After any change to the ROM the card needs the new `LIBRARY.IM` too.** Most of the compiler is in that file, as short instructions that know where the ROM's routines lie. The ROM says so if the two do not fit. The order is: `python3 tools/build_smalltalk.py rom`, the assembler, `python3 tools/build_smalltalk.py`. `tools/build_roms.sh` does all three.
- **The short instructions are in `short.asm`, with a table at its top.** `DO` and `NAT` change the register `X`, and `DO` the cell `Y` as well, for it looks at the keyboard. A jump goes 128 bytes back or 127 on, and the assembler stops if it is more.
- **What can be in `LIBRARY.ST` should be:** it costs no ROM. A check of what a user typed belongs there.
- **The compiler is in the ROM and in `tools/ref_smalltalk.py`,** and both have to make the same bytes. `tools/test_smalltalk.py` compiles every method with both. All of it takes about a minute.
- **What can be in the library is there, and not in the ROM:** the editor, the files on the card, and what is said of a mistake. The ROM sends `stopped:` to nil when something goes wrong, and `start` at power-on. Whoever breaks those two in `LIBRARY.ST` still gets the ROM's own short words.
- **Every method of the library must be one that the machine itself can compile,** or it could be shown there but not edited: 7 `ifTrue:` in each other at the most, and 4 other blocks. `tools/ref_smalltalk.py` has no such limit. `test_smalltalk.py LIBRARY.ST` finds it.
- **The second opinion runs the same library as the ROM.** So a mistake in `LIBRARY.ST` is the same in both, and they agree. What the library works out has to be compared with something else: `test_smalltalk.py long` takes Python's numbers, and `image` writes `CHANGES.ST` for itself.
- **The collector looks at `V`, the globals and the stack, and nowhere else.** A primitive that asks for memory must have its objects in one of those until it is done. And `V` must always be a value: half a number in it is taken for an address. `test_smalltalk.py little` runs with very little memory, and finds the one that was forgotten.
- Bit 0 of a thing's size is the collector's mark. Whoever reads a size has to be right with it on or off.
- **Processes change only at the end of a loop's turn,** where the ROM looks at the keyboard (`LOOK`). So a method of the library without a loop is never cut in two. One with a loop may be, and what it shares with others has to be right at the end of each turn.
- **A text in a method is a new object each time it is met.** Where memory may be full, as in `stopped:`, there can be none.
- **A message whose number is below 256 is found faster.** What is seldom sent, from the classes in `SELDOM` in `tools/ref_smalltalk.py`, gets a number from 768 on. A new class of that kind belongs in there.
- **Add 1 to `INTERFACE`** in the same file when a primitive changes, or a cell that the library looks at. Then the ROM refuses an image that somebody saved before, instead of running wild.
- **`docs/smalltalk.md` is typed by a test.** What stands between two ``` without `text` behind the first is one long session. After a change, `python3 tools/test_smalltalk_programs.py manual fill` writes the new answers into the page: read them before you commit.
- **A program goes into `banks/languages/smalltalk/programs/`,** into the list of its README with its author's words, into `SMALLTALK` in `tools/build_simulator.py`, and into `tools/test_smalltalk_programs.py` with a check that does not use the program's own rules. A method has at most 246 bytes, its texts too.
- **`Random new` depends on how long somebody took to type.** The tests type at once, so for them it is the same each time.
- **The compiler calls itself.** What has to live through a `DO EXPR`, `BLOCK` or `BODY` goes on its stack with `SAVE`, for the cells are the same ones inside.

## Prolog

- **5 bytes are free, and the size of the ROM is a matter of luck:** it depends on the order in which the assembler lays the pieces, by up to 100 bytes. `--dice 7` in `build_roms.sh` is the order that fits now. After a change, `--tries 8` lays them eight times, takes the smallest and says which dice that were. If it says "cannot jump to ... at $40xx", it is too big. `--size 32768` tells by how much.
- **Most of what is packed costs less than it looks.** A letter of the library is 0.37 bytes, a byte of the core 0.8, a byte of machine code 1. So a new predicate goes into `LIBRARY.PL`.
- **In `LIBRARY.PL`, call only names that a program will not define,** or the ones with a `$`. A program may have its own `write`: the dialogue uses `$p`.
- **A cut in every loop of the library,** or a first argument that tells the clauses apart. What is left open keeps memory.
- **A cell that is used as a pair takes the one after it too:** `MOV`, `STORE`, `COPY` and the like. A counter that lay behind such a pair was overwritten for a day before anybody saw it.
- After a change to the collector, or to what a frame holds, build the ROM that collects at every call: `SUB #MINFREE` twice in `prolog.asm` becomes `SUB #111`. Then ask it the same questions.

## Forth

- **`words.asm` is made.** Change `kernel.fs`, and `tools/forth_rows.py` writes it. `tools/build_roms.sh` does both.
- **A line `;: NAME ( a -- b )` in `forth.asm` is read by a program.** It makes the name, and the number after it says how many bytes come behind the word in a row.
- After `DISP`, MAR is on the byte behind the word. A word that has something behind it must read that before it names a register, or go back to IP first (`NEEDM` does).
- **Every new basic word that takes numbers begins with `NEED n`,** or `NEEDM n` if it reads what stands behind it in the row. Nothing else looks. `test_forth.py few` reads from the line `;: NAME ( n1 n2 -- n3 )` how many the word takes, and tries it with fewer.
- `COMPILE,` makes a number and a `+` after it one word. A place that a jump can come to must clear `_JOIN`, as `BEGIN` and `THEN` do.
- **No call right before `EXIT` may become a jump:** programs write `R> DROP` to leave the word that called them.
- `MSLOOP` is how many looks at the keyboard make a millisecond. `test_forth.py times` says if it is off, and it is after a change that moves `MS2` across the end of a page.
- A `SAVE`d file belongs to one build of the ROM. The bytes of the basic words are where their code stands.

## The guide for a new board

- `docs/power-up.md` says with which four bytes each of the last four ROM banks of `power-up.bin` begins, and how `flash.bin` is told from it. If the test ROM's first instructions change, or a free run, look at that table again.

## CP/M

- The BIOS on the card asks the ROM by codes of one byte, which a Z80 would take for instructions. The ROM changes them in RAM to its own: [why](z80.md#the-bioss-calls).
- `DELAY` in Turbo Pascal counts by 2 MHz.

## The Apple 1

- `BNE` and the other seven go astray if they jump to their own second byte, whose value would be `$FF`. To put it right would cost every branch backwards 2 steps.
- BASIC keeps one key while a program runs, and does not refuse a `MEMORY SIZE?` above 40448.
- WozMon and Integer BASIC are not here, for no written licence was found. From a card of your own, `WOZMON.A1` takes over from the ROM's monitor.

## The PET

- **No game and no ROM of Commodore's goes into the repository.** Our kernal was written without a look into theirs: keep it so, and do not open a listing of it to put something right.
- **`PET.SYS` can't be interrupted, and the PET must not notice it.** It may use no cell of the PET's.
- Time comes from jumps backwards and `RTS`. `PAST`, the code `$22`, adds a tick where BASIC would otherwise fall behind. `python3 tools/test_pet.py --speed` says how right `TI` is.
- Four places in the middle of a PET's ROM are doors here as well, for programs jump there: two for interrupts, and two for programs in C from cc65. The start of `kernal.asm` says from where they are known, and that was not the ROM.
- `pet.asm` and `system.asm` have the same list of cells, each its own copy: change both.

## CP/M-65

- **Its `.COM` files and the Z80's must never mix.** `is_6502` in `tools/cpm65.py` and `is6502` in `simulator/machine.js` are the same test: change both.
- The drive's numbers, blocks of 2K and 256 entries, stand in `bios.asm`, `cpm65.py` and `machine.js`. With blocks of 16K, or more than 16K to an entry, its BDOS counts wrong.
- `bdos.patch` is all that we changed of David Given's code. A new version of his has to have it too, or have put the same right itself.

## The KIM-1

- **`65c02.asm` is one processor for [four computers](6502.md).** What only one of them wants asks the cell `IOP` first. After a change all four have to pass their tests.
- **A jump backwards that does not go through `LOOPED` is a loop that `S` can't stop,** and that no timer sees.
- `WAIT` counts steps, and `TIMGET` counts 6 units for itself. `python3 tools/test_kim1.py timers` says whether pauses are still as long as they should be.
- The monitor's routines stand at fixed addresses, close together. `tools/build_kim1.py` says when one runs into the next. What does not fit goes into `extra.asm`, at `$1400`.
- `GETCH` looks at the 6502's stack to see who called it: only then does Ctrl-Z stop a program and not the monitor.

## The PDP-8

- **The high byte's bits above L are anything.** Mask with `#$1F` before AC goes to memory or is compared.
- `CL` with `CPH`, and `EL` with `IFB`, are pointers. What changes `CPH` has to put it back, or change `PCH` too.
- After anything that sets `EV`, `JPH` has to be the page `NOJUMP`, and `TURN` `$FF` if the next jump has to look.
- The tests type only when the program asks. What a key does that comes at another time is in `python3 tools/test_simulator.py pdp8`.
- On the page, the parts of the card go by their first letter: `r0` is the PDP-11's, `e0` the PDP-8's. No other part may begin so.
- `python3 tools/test_pdp8.py speed` before and after a change: one step more in `NEXT` is 2.5%.

## The ZX81

- **`banks/shared/z80.asm` is ROM bank 9's too.** What only the ZX81 wants goes in by the macros `JUMPED`, `LANDED`, `BLOCKED` and `PORTBC`, which each ROM has its own of. After a change, ROM bank 9 has to come out the same to the byte.
- **It is built with `--tight` too:** the assembler then cuts a piece where it loses least. Without it the pieces do not fit in the holes between the places.
- **It is built with `--set SMALL`.** Then the 190 codes after `$ED` that no Z80 has are a crash, and not nothing. That frees 190 small places all over the ROM. Without it the rest hardly fits, and the assembler takes minutes.
- **`SHARE` and `FRAMEC` are the speed,** and both are measured, not reckoned: `python3 tools/test_zx81.py time` says how BASIC does against a second ZX81. More in `FRAMEC` makes a frame longer.
- Page `TX2` of what it says is full to the last byte. `TX3` has room.
- **Known, and left:** FAST is little more than half as fast as a real one. Hi-res programs show nothing but a note. A capital in a game is SHIFT with that key, so with Caps Lock on a game does not know its keys.

## The spreadsheet

- **Most of it is short instructions, `ops.asm`, and they come from the card:** `SHEET.SYS`, which `tools/build_sheet.py` makes from what stands between `CARD` and `ENDS` in `sheet.asm`. It lies in RAM up to `SYSEND`, and behind it what `FUNCTION.TXT` has. All that has to stay below `SCR`: `tools/test_sheet.py` looks. Past it, the screen's copy is run as a program. If it gets too long, move `SCR` and all behind it up by a page: that takes 256 bytes from the cells.
- **The ROM and `SHEET.SYS` have to be of one build,** for each knows where the other's routines are. A sum of the ROM is in the file, and the ROM looks. So whoever changes the ROM puts the new file on the card.
- **A row is never changed where it stands,** and its sum in front of it says that it is whole: `recover.asm`. Whatever writes into a row, as working out the formulas does, must leave the sum right, or be one of the two things that are not in it.
- **In `names.asm` a function that is a formula has its length in front of it,** which is that of its text and 2 more. If one is wrong, all that stand behind it are gone, and say `#NAME?`.
- **A macro takes what it is given as text.** `SUBN WIDE-1` takes 1 off the wrong way. Give the difference a name of its own.
- **`POLL` at least every 10,240 steps,** or a key is lost: that is 16 of them on the line. Every test looks. A loop over rows, cells or letters has one in it.
- Routines share the cells for their ways back. The assembler works out which ones may, but it can't see which ones a function's short instructions call in the middle of `EVAL`. `WITHIN` in `formulas.asm` lists them, and a new one goes on that list.
- **`tools/ref_sheet.py` shares nothing with the ROM.** If the two differ, find out first which one is right.
- A new function that can be a formula belongs in `FUNCTION.TXT`, and costs no ROM.

## The calculator

- **To move a button, or give it another key,** change its line in `buttons.asm`: the screen and the keys both come from it. Then change `buttons` in `tools/ref_calc.py` the same way, for the test holds one against the other. The simulator page reads the keys off the screen, so there is nothing to change.
- **No function may get one of `u i o p j k l m ;`:** they are a number pad.
- **The examples in [`calculator.md`](calculator.md#examples) are the page's list and a part of the test.** Write a new one into its table, and it is in all three. `⏎` is Enter. The keys must not have a `|` or a backtick in them.
- **`LDA` of a cell may use MAR.** So `LML`, and then the cell, and then `M+` takes a byte from the wrong place. Get the cell first.
- **`POLL` at least every 10,240 steps,** as in the spreadsheet. `LOADV` has one, and all functions come by there often enough.
- A number has 17 or 18 digits, and `TIDY` ends whatever is done to one: read what stands above it before you change how many digits there are.
- `DONE` is where all that `EVAL` jumps to comes back. In RAM page `KEEP` the stack, M, Ans and the modes lie at fixed places: what is kept over a RESET is the whole page.

## The menus

`banks/shared/menu.asm` has them for every program that owns the whole screen, some 400 bytes without the words. [`keys.md`](keys.md) is the rule for letters and keys. How a program gets them:

1. **Give it what the top of `menu.asm` lists:** some cells, a copy of the screen in RAM, and seven macros, such as `MENUROW` (a row as it is on the screen) and `MENUSEND` (send it). `banks/workshop/files/screen.asm` is the shortest to read, `banks/workshop/editor/edit.asm` does more, and `banks/workshop/sheet/menus.asm` that of a ROM with short instructions.
2. **Write the words** with `MENUNAME`, `MENULAST` and `MENULINE`: `banks/workshop/sheet/menu-words.asm`. The first letter of each is the one that is typed. A line's code is that of its Ctrl key, or a number from `$A0` up. No comma may stand in the words, because the assembler takes it for the end of what the macro is given.
3. **`INCLUDE` it, and jump to `MENU` at Esc.** It comes back at `MENUGO` with the line's code in `MKEY`, which goes where that key always went. **Begin `MENUGO` with a `CALL POLL`:** the box has just been laid out, and what follows may take long too.
4. Take a letter that `keys.md` has for the same thing, and write a new one into it.
5. `tools/ref_menus.py` is a second menu in Python for the tests. It types at each line by its letters and by the arrows.

**Smalltalk's editor for methods has the same menus, but not this code:** it is written in Smalltalk, in the class `Editor` of `LIBRARY.ST`, from `menus` on. If the look or a rule changes here, change it there too. Its test uses the same `ref_menus.py`.

## The page at the start

`banks/shared/start.asm` shows the text that Esc brings: [how such a text is written](start-pages.md). It takes 200 to 350 bytes of a language's ROM and 400 to 630 of a computer's, with all that the ROM itself has to do for it, and no RAM but a few cells and the card's sector. How a ROM gets it:

1. **Give it what the top of `start.asm` lists:** the flag `--set HOWTO` in `tools/build_roms.sh`, some cells, five short macros, and two labels. BASIC's are the shortest to read.
2. **`INCLUDE` it where the greeting's first line has been sent, and its end has not.** The rest of that line comes from the text, or else from the ROM.
3. **Where a card's error ends up, ask first whose it was** (`SDFLD`, and `STNONE`). Otherwise an empty slot says `No card` at power-on.
4. **Look for the cells twice.** A cell that looks free may be the second of a pair, or in the middle of a block that is cleared. A test with somebody typing finds it, and the assembler does not.
5. **The key has to go to the same place as any other key.** So `STBACK` puts it where the ROM keeps what came too early, and `STTYPE` does the same with what a digit types. If that place has room for fewer characters than the longest line types, it is lost without a word.
6. Write the text into `banks/shared/start`, with a name of 8 letters at the most and `.TXT`. Describe the ROM in `ROMS` in `tools/test_start.py`: what it greets with, what the page says to try, and the first words of each program. `python3 tools/test_start.py NAME` then does what a person would. `tools/build_simulator.py` puts every text there on the simulator's card by itself.

- **Two ROMs do it their own way.** Forth's is the word `_HELP` in `forth.asm`, which takes in the same file. Prolog's is `K_HELP` in `prolog-core.asm`, in the core's short instructions, because 200 bytes of machine code did not fit: it reads the same texts. If the form of a text changes, change both `start.asm` and `K_HELP`.
- **With `HOWTO`, `sd.asm` waits a shorter time for the answer to a card's first command.** An empty slot is asked at every power-on now, and that took 0.7 seconds.
- **The line and the page come before anything in RAM is touched** that has to live through a RESET. Forth's words and B8Script's program are still there after all of the page has been read.

**The computers read their own disks, and start by themselves.** They take in [`start-disk.asm`](../banks/shared/start-disk.asm), which has `start.asm` in it. Its top says what the ROM must give.

- **Flags:** `--set STDISK`. With `--set STQUEUE` the ROM has its own queue of typed keys, as Pascal and the ZX81. With `--set STWAITS` a text can say `\:`, as for Unix.
- **Nothing waits.** The line is sent, and the computer starts. At its first key, `STFIRST` looks if that is Esc. Then the ROM begins again at `AGAIN1`, and the page comes.
- **What a digit types is given out where the computer waits for a key,** not where it only asks if there is one. FLEX and OS/8 throw away what they are given at the wrong moment.
- **The text is looked for to the first 16 places of the folder that are all free.** The languages look only among the first 31 files.
- **A computer that cleans the screen itself** takes the line with it. [`start-low.asm`](../banks/shared/start-low.asm) writes it once more on the last row: Pascal and the KIM-1.
- **RAM that outlives a reset must not be touched.** The Apple 1 and the KIM-1 read the card's sector only to where the ROM writes its own 6502 code afterwards: page `$FF`, in [`6502.asm`](../banks/computers/6502/6502.asm).
- **A bench that starts in the middle** has to set `SDFLD`, `STQR` and `STON` to 0. Otherwise its first key is looked at.

## CHIP-8

- **Every piece of code says what it took,** at its `DONE` or `ADDS TIME`, in units of two steps. Change a piece, and its number has to follow: `python3 tools/test_chip8.py times` says which is wrong.
- What the ROM says is in two pages, `TXT` and `TXTB`, for `SAY` moves only through one. `test_chip8.py list` says if a page is too full.
- `LOOK` to `LOOKN` and the other cells after `PK0` are set in one row of `STI` at the start. Their order counts.
- ROM bank 17 reads the panel's four bytes itself, by `PNX` in `panel.asm`. Change that, and run `test_chip8.py keys`.
- **Known, and left:** in the list, of the keys that come while a page is written (0.13 seconds) only the last counts.

## Zork's ROM

- `PCP` and `PP` are pages of RAM that were looked up. Change `PCH`, `PCX`, `PH` or `PX`, and `SETPC` or `SETP` has to follow. After anything that may read the card, `PP` has to be looked up again.
- A copy of `NEXT` has to be named `NEXTA` to `NEXTZ`, or the bench does not look there.
- **Known, and left:** a story that asks about object 0 reads nonsense. `restart` and `restore` do not keep Flags 2. Stories that change much of their memory are slow, for they leave few places for the rest: Violet's usual turn is 4.4 seconds.

## The p-machine

- **Hold new programs against Peter Miller's own p-machine too.** The one in `tools/pmachine.c` and the ROM agreed with each other all through a fault in the compiler, and only his showed it.
- Where the two differ on purpose: his has numbers below 1.2E-38 and a minus zero, and here they are 0. He halves `MEMAVAIL` twice, and calls a string of one letter unequal to that letter. Dividing a real by 0 is "Floating point error" here, as on the Z80 of 1979, and "Divide by zero" there. Units 3 and 6 give error 9 here and 2 there.
- **Address 14 has to stay 0** for the compiler as it was supplied: it reads and writes through NIL. `banks/languages/pascal/psystem/README.md` tells the whole of it.
- A set of more than 16 words can't be a value parameter. A `VAR` parameter is right.
- A list of names is laid out backwards: `A, B, C: CHAR` has C at the lowest address.
- `SYSTEM.MISCINFO` says that the machine has a clock, and it has none. The volumes are as they came.

## FLEX and the 6809

How it works is in [`6809.md`](6809.md). When bytes are added, the assembler may cut a busy piece into two holes with a `JMP` between, and programs get slower with no change of their own. So `python3 tools/test_6809.py speed` after a change; `LOOSE WHOLE` keeps a piece in one.

## The test ROM

- **A part may only use what the parts before it have proved.** `tools/test_rom.js` checks that, and that all 244 instructions run before it says `All good`.
- After any change to the GALs, run `tools/break.py` and `tools/faults.py` again: `docs/faults.md` and `docs/power-up.md` hold their numbers.
