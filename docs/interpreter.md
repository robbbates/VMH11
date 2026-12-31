# The interpreter

ROM bank 0, with all five toggles off, holds [B8Script](https://github.com/robbbates/B8Script): a language in which every command is one character. It is B8Script 1.0 with its checks, a line
editor, four utilities, the hex loader and files on an SD card: 6,643 bytes of a ROM bank's 16,384. Its source is
[`b8script.asm`](../banks/languages/b8script/b8script.asm), and the one source gives four builds:

| Build | Made with | Bytes | |
|---|---|---|---|
| `b8script.bin` | `CHECKED EDITOR` | 6,605 | **The ROM.** Checks, editor, utilities, hex loader, the card |
| `b8script-plain.bin` | nothing | 2,896 | Unchecked, with the plain loader. The fastest, and the one the stepper shows |
| `b8script-checked.bin` | `CHECKED` | 3,702 | Checked, with the plain loader |
| `b8script-editor.bin` | `EDITOR` | 5,843 | Unchecked, with the editor, the utilities and the card |

`tools/build_roms.sh` makes them all, and every one passes the tests below.

**Where to start:** [one command, step by step](#one-command-step-by-step) is the whole idea in thirty steps. The stepper page runs the plain build and shows each of those steps.

## What it does, and what it leaves out

| | |
|---|---|
| Every command of the spec | Yes. It passes B8Script's own suite, and prints what the reference interpreter prints on all 67 of its games and programs |
| Events | `[1` break, `[2` end and `[3` idle. `[0` is taken and never runs, as in every unchecked build |
| The break key | Ctrl-C, looked for one time in 256 at a word call and at a true `)`, and by `?` while it waits |
| Console escapes | ANSI sequences |
| Checked build | Yes, as its own ROM. Every error letter of the spec, the error event `[0`, and the full report: the letter, the line and column, and both stacks |
| Running machine code | No. Nothing in RAM can be run on this machine. `` ` `` and hex digits loads bytes. `` ` `` alone drops the address |
| A way to get programs in and out | Files on an SD card: Ctrl-S, Ctrl-O, Ctrl-D and Ctrl-K. Or the editor's Ctrl-R: text from the UART, ended by Ctrl-Z. Or typed, a line at a time. Ctrl-W sends the text back |
| An editor | Yes: a line editor, below |
| Utilities | Four, on Ctrl-P: Letters, Check, Find and a monitor. They are B8Script programs |

## Using it

At power-on it prints `>`. Then:

| You type | What happens |
|---|---|
| `12 text` and Enter | The text goes in as line 12, and the lines from 12 on move down. A number past the end adds the line at the end |
| `12` and Enter | Line 12 is taken out |
| Anything else and Enter | It runs at once. Words, variables and the data stack carry over. Start the line with a space if it would begin with a digit |
| Ctrl-G | Run the program |
| Ctrl-L, or `12` Ctrl-L | List it, or list from line 12. A key holds the listing until the next key. Ctrl-C ends it |
| `12` Ctrl-E | Edit: line 12 is put in the input line, to change. Enter puts it back. Esc, or any other control key, leaves it as it was |
| Ctrl-R | Read: the text that follows, up to Ctrl-Z, replaces the program. It is not shown as it comes. Every line end is stored as CR LF, whether the terminal sends CR, LF or both |
| Ctrl-W | Write: the text is printed as it is, with nothing added, for the terminal to capture. What Ctrl-W prints, Ctrl-R reads back unchanged. Ctrl-C stops it |
| Ctrl-N | New: the program is cleared, and the words and variables with it |
| Ctrl-P | The utilities and their numbers. `2` Ctrl-P runs number 2 |
| A name, then Ctrl-S | Save: the program goes on the SD card as a file of that name. `GAME` is `GAME.B8S`. See [the card](sd-card.md) |
| A name, then Ctrl-O | Open: that file replaces the program, and the words and variables are cleared |
| Ctrl-D | The names of the files in B8Script's folder on the card, five on a line |
| A name, then Ctrl-K | That file is taken off the card |
| Left and right arrows | Move in the line |
| Any character | Goes in at the cursor |
| Backspace, Delete | The character before the cursor comes out |
| Esc or Ctrl-C | The line being typed is dropped |

This is the suggested standard of B8Script's `implementing.md`, less Ctrl-X (there is
nowhere to leave to), and with Ctrl-P and the card's four keys added.

- **A line is 125 characters at most.** A stored line that is longer (one that Ctrl-R read)
  can't be edited: Ctrl-E says `Too big` and changes nothing.
- **A line wider than the screen.** The cursor is moved back with backspaces, and on most
  terminals a backspace does not go up over the fold. The line in memory is right; what is
  on the screen may not be. Enter, and list it.
- **The arrows are Esc, `[` and a letter.** So after Esc the editor waits 5 ms for another
  key. With none, the line is dropped. Any key but `[` drops it too, and is the first key
  of the next line.
- **A line that Ctrl-E brought in is all text.** It may start with a digit: no number is
  read from it. To move a line, take it out and type it again.
- **Putting a line in** copies the rest of the text out of the way and back, 136
  steps a byte: 0.2 seconds for a 10K program. An edited line is taken out
  and then put in, so it takes half as long again. The program can be 30K long for these.
  Ctrl-R reads whatever comes: nothing checks that it fits.
- **Ctrl-R shows nothing until Ctrl-Z.** Text can then be pasted at the full speed of the
  line. Showing it loses characters when lines end with CR or LF alone, because each line end is
  sent back as two, and the line is no faster one way than the other. Ctrl-L shows what came.
  A LF straight after a CR is taken as that CR's own. A last line with no line end is left
  without one.
- **A key typed while Ctrl-W prints** is held, and is the first key of the next line. Only
  the newest is held.
- **Power-on clears the program. Reset keeps it,** with the words and variables. That is how
  to get a program back after a crash. See the tricks, below, for how the two are told
  apart and what that gets wrong.

A build with the plain loader prints `>` and takes the program's text, then Ctrl-Z. The
program runs, and when it ends `>` is back for the next one.

## The error report

A checked build stops with the spec's full report:

```
Err Z @ 4,16
D:3: 1 2 42
R:1
```

The letter, then the line and the column of the character that failed, both counted from 1.
A line typed at the prompt, or read by `n~?` and then run, is line 0. Then the data stack:
how many cells, and the top 8 with the top last (three dots first if there are more). Then
how many entries the return stack has.

The line is found by reading the text from its start and counting line feeds, 45
steps a byte: 0.06 seconds at the end of a 10K program.

## The utilities

Ctrl-P lists them. A number and Ctrl-P runs one:

| | Utility | What it prints |
|---|---|---|
| 1 | **Letters** | Six lists: the words that are defined and called, each with how often it is called; the words called and never defined; the words defined and never called; the words that are free; the variables in use, each with how often; the variables that are free |
| 2 | **Check** | `No fault`, or the first bracket or quote with no match: the character, its line and its column. It runs none of the program |
| 3 | **Find** | It asks for some text, and lists the lines that hold it, with their numbers |
| 4 | **Monitor** | B8Script's `MON`: memory in hex and as text, and bytes stored. `?` shows its commands and `Q` leaves |

```
>1
Words A1
Undefined B1 D1
Unused C
Free E F G H I J K L M N O P Q R S T U V W X Y Z
Vars x2 y2 z1
Free a b c d e f g h i j k l m n o p q r s t u v w
>2
) unmatched at 2,7
```

**They are B8Script programs.** Each is a text file in
[`banks/languages/b8script/utilities/`](../banks/languages/b8script/utilities): `NAME.TXT` with its comments, and `NAME.B8S`, which is
the same stripped by B8Script's `b8strip.py` and is what goes in the ROM. The program in
memory is not touched: the utility's text is put just after the program's NUL, with its own
NUL and then the heap after it, and it runs from there. So `PROG` and the heap limit stay
where they are. The one number in a utility that belongs to this machine is the program's
address, 2048, at its top.

To change one, change its `.TXT`, strip it (`b8strip.py NAME.TXT NAME.B8S`, in B8Script's
`B8Script-interpreters/testing/`) and run `tools/build_roms.sh`. The build reads only the
`.B8S`, so it needs nothing from the other repository.

- **Before and after.** A utility starts as any run does: the words undefined, the
  variables 0, both stacks empty. When it ends the words and variables are cleared again,
  so that no word points into text that is gone. Only the program text is kept.
- **Ctrl-C** leaves any of them, with no report.
- **Room.** The program's NUL must be below `$F900`, which is a program of 61,695 bytes.
  If not, Ctrl-P says `Too big` and runs nothing.
- **In an unchecked build** the words are cleared too, to the NUL that ends a run.

How each one works. The peak stack depths are from the reference interpreter, over all of
B8Script's games and programs, stripped and with their comments:

| Utility | Characters | Data stack | Return stack | Steps a byte of program |
|---|---|---|---|---|
| Letters | 349 | 4 | 5 | 2,240 |
| Check | 286 | 3 | 4 | 2,060 |
| Find | 144 | 4 | 4 | 2,770 |
| Monitor | 469 | 12 | 9 | |

The steps were measured on a program of 10,017 bytes, with a line of eight commands and a string in it again and again: 3 seconds for the first two, and not quite 4 for Find.

**Letters** keeps a count for every character: 384 cells on the heap, all 0 to begin with.
It reads the text once. A character outside a string is counted in the cell of its own
number. Four things are not just counted:

- A string is passed over. In it, `/` takes the next character with it, and if that is a
  small letter it is counted: `/x` prints a variable.
- The name after `[` is counted 256 cells higher if it is a capital. So a word's calls and
  its definitions are counted apart, and `[x` counts as a use of the variable.
- The hex digits after a grave are passed over. `` `C9 `` does not call C.

Then it prints the six lists with one word, `R`. A letter's class is 1 if its count is not
0, and 2 more if the count 256 cells above is not 0. `R` lists the letters of one class.
What it gets wrong: every string is taken to be printed, so a slash and a small letter in
a comment count as a use.

**Check** reads the text as the interpreter's skipper does: only `(` `[` `)` `]` and the
quote matter, and a string is passed over whole. The address of each open bracket goes on
the heap (`2_`), and a closer takes one off (`2~_`). It stops at the first of: a closer
with nothing open, a closer of the other kind than its opener, a string that reaches the
NUL. If the text ends with brackets open, the last one opened is the fault. The line and
column are worked out only then, by reading the text again up to that address.

**Find** reads a line of up to 40 characters with `n~?`. Then, at every place in the
program, it counts how many characters match the typed text. If the count reaches the
typed text's end, the line has it. Lines are counted as it goes, and a line that has the
text is printed when its end is reached. Capitals and small letters are different.

**Monitor** is `programs/MON.B8S` of the B8Script repository, less its `R` command, which
runs machine code: nothing in RAM can be run on this machine. Its own comments say how it
works. Two things to know here. It starts at the heap's top, which is just after the
monitor's own text. And the ROM is a checked build: a store below `$0382`, or into page `$FE`
or past it, stops with `O`, and the monitor is left.

## Memory

| Address | Use |
|---|---|
| `$0000` page | Not used |
| `$0100` page | For each of 256 characters, the one byte that `DISP` jumps to its handler by |
| `$0200` page | The same table, for the character after a digit: there a digit goes to another handler |
| `$0301`-`$033D` | What the editor says about the card |
| `$0382`-`$03B5` | Words `A` to `Z`, at 2 x the letter |
| `$03C2`-`$03F5` | Variables `a` to `z`, at 2 x the letter |
| `$0400` page | Scratch, for storing through a pointer |
| `$0500` page | Skip cache: 64 entries of 4 bytes |
| `$0600`-`$067F` | The line that `n~?` reads |
| `$0680`-`$06EB` | Four NULs that events and undefined words return to; then the texts of the console escapes, of the error report and of the editor |
| `$0700` page | Return stack, 64 entries, growing up. A checked build stops at 96 |
| `$0800` up | The program text, its NUL, then the heap. While a utility runs: the program text, its NUL, the utility's text, its NUL, then the heap |
| `$FB00`-`$FD01` | While the card is used: a sector of its directory, and its two bytes of checksum |
| `$FE00` | The heap limit |
| `$FE00`-`$FE0F` | [The 16 registers](#the-registers) |
| `$FE10`-`$FE27` | Plain cells: signs, the held key, the heap's top, counters, the events |
| `$FE28`-`$FE3F` | The ways back from the ROM's routines. The assembler gives them out: two routines that are never under way at the same time share a pair |
| `$FE40`-`$FEBF` | Data stack, 64 cells, growing up. In each cell the high byte comes first |
| `$FEC0`-`$FEC3` | Left free: an error report prints a stack that is one cell too full, with the top put in RAM above it |
| `$FEC4`-`$FEEF` | Digits being printed, and the editor's and the card's cells |
| `$FEF0`-`$FEF7` | Not RAM: the expansion header |
| `$FEF8`-`$FEFF` | The UART |
| `$FF00` page | While a utility is put in RAM: the pairs of characters it is packed with. Not used otherwise |

Pages 0 and `$FF` are left alone by habit, and not by need: a ROM bank that runs another machine's programs wants them
([`hardware.md`](hardware.md#the-control-lines)).

### The registers

The first 16 cells have instructions of their own, a byte and a step shorter. So the cells that programs use most are there, by a count over the speed runs and the games:

| Register | Name | |
|---|---|---|
| 0, 1 | `TL`, `TH` | T, the top of the data stack |
| 2, 3 | `WL`, `WH` | W, the second operand |
| 4, 5 | `PL`, `PH` | P, a product or a remainder |
| 6 | `CH` | Scratch: often a character |
| 7 | `D` | Scratch: often a counter |
| 8 | `DSP` | The data stack's next free byte, in page `$FE` |
| 9 | `RSP` | The return stack's next free byte, in page 7 |
| 10, 11 | `IPL`, `IPH` | IP, the character being run |
| 12, 13 | `KL`, `KH` | K, where a skip started |
| 14 | `BK` | Counts up to the next look at the break key |
| 15 | `XL` | X, a second pointer. Its high half just misses |

Numbers are in 0 to 7, for only those have `ADCS`, `XOR` and `STC`. Pointers are in 8 to 15, which have `POP`, `STA (i)` and `LML i`. The order counts too: a number has its low half first,
so that MAR comes to the high half by itself, and `RSP` stands just after `DSP`, for the test of both.

The numbers the spec asks every build to give:

| | |
|---|---|
| Program text | `$0800`: 2048 |
| Letter cells | `$0382`: 898. A variable's cell is 64 above its word's |
| Line buffer | `$0600`: 1536. 127 characters and the CR. The editor's own lines are 125 |
| Heap limit | `$FE00`: 65024, or -512. So 62,976 bytes for a program and its heap |
| Stacks | 64 data cells and 64 return entries. Nothing guards them in an unchecked build |
| Version and flags | `$0070`: version 0, CPU 7, unchecked. `$0071` in a checked build. **7 is my choice: the spec has no number for this machine yet** |
| RET byte | `$00`. The hex loader writes it after its bytes, but nothing here can be called |
| Screen | Whatever the terminal is. Programs that assume 80 x 24 get it on most |
| Input from a file | No |
| Variables at the start | 0. The spec does not ask this of an unchecked build: see the tricks |

## The inner loop

IP is in two registers. A character is fetched and its handler reached in 15 steps:

```
NEXT:   INC IPL         ; 3   IP's low half goes up by 1. A = its new value, and MAR is on IPH
        JZ  NEXTC       ; 2   (one time in 256: step IPH too)
        LMPA            ; 4   MAR high = the cell MAR is on, IPH, and MAR low = A, IPL. A = the character there
        LML A,#1        ; 3   its handler's place is in page 1, at the character:
        DISP            ; 3   one byte, and that byte is the whole jump
```

A handler starts with A = its character and ends with `JMP NEXT`, or with `NEXT` itself, written out.

A checked build has four instructions in front of that, which test both stacks in 8 steps,
so a character takes 23 there:

```
NEXT:   LDA DSP+        ; 2   the data stack pointer. MAR goes on to RSP
        OR  M+          ; 2   and the return stack pointer, in one byte
        SUB #$C1        ; 2   each must be below $C1
        JNC NEXTS       ; 2   (not below: look at them one at a time)
```

### One command, step by step

This is `+` in the plain build, from the end of the command before it to the end of `+`. The names of the steps are those of [`gal/steps.txt`](../gal/steps.txt). Every instruction begins
with a FETCH, and it is counted but not told again. The program is `5:+#`, so the `+` is at `$0802`. The `:` has left T = 5, and another 5 under it in the cell at `$FE42`.

| Instruction | Steps | What happens after its FETCH |
|---|---|---|
| `INC IPL` | 3 | MAR went to `$FE0A`, IPL, while the instruction was fetched. **cell_op:** RAM talks, and the ALU adds 1: A = the new IPL. **a_ram+:** A talks, RAM takes it, and MAR counts on to `$FE0B`, which is IPH |
| `JZ NEXTC` | 2 | **jump_short:** ROM talks. A is not 0, so PC does not take the byte, and counts on |
| `LMPA` | 4 | **lmpa_marh:** RAM talks: IPH, `$08`, goes to MAR high. **lmpa_marl:** A talks: IPL goes to MAR low. MAR is on the `+`. **op_ram+:** RAM talks, and A takes it: `$2B`, a plus |
| `LML A,#1` | 3 | **a_marl_p:** A talks: `$2B` to MAR low. **rom_marh:** ROM talks: `$01` to MAR high. MAR is `$012B` |
| `DISP` | 3 | **disp_page:** RAM talks: the byte for `+` in the table. P0 to P4 remember its low five bits, as they do of every byte. **disp_low:** the same byte again, and now PC loads: the page from P0 to P4, and all of the byte as the low half. PC is at `H_ADD` |
| `POP DSP` | 4 | **cell_dec_pop:** RAM talks: DSP. A = DSP - 1. **a_ram_ptr_pop:** A talks. RAM takes the new DSP, and MAR low takes it as well: MAR is on the cell's low byte, `$FE43`. **op_ram:** RAM talks, and A takes it: 5 |
| `ADDS TL` | 3 | **cell_op:** RAM talks: TL, 5. A = 5 + 5, and the carry. **a_ram+:** A talks, and TL takes it: 10 |
| `POP DSP` | 4 | The same for the high byte. It leaves the carry alone |
| `ADCS TH` | 3 | With the carry, for the high half: T is 10 |

Twenty-nine steps, and 3.9 millionths of a second. Then `NEXT` stands there again, written out.

## Tricks worth knowing

- **IP points at the character being run, and is stepped before the fetch.** Stepping first
  is what leaves A = IPL and MAR on `IPH`, which is just what `LMPA` wants. The price: a
  place to carry on from is kept as one less than its address. That is so on the return
  stack, in a word's cell and in an event's cell. `{` takes the one off and `}` puts it back,
  so a program never sees it.
- **One table of one byte for a character, and `DISP`.** The byte is the address's low byte, and its
  low five bits are the page: a whole jump in 3 steps. The table has all 256 characters, so bytes from `$80` up are
  ignored, or in a checked build are an error, with no test.
- **So a handler starts at a place.** `DISP` can reach 256 addresses, 32 bytes apart. In the
  source, `PLACE` stands before each thing that a character can lead to, and the
  assembler leaves bytes unused up to the next place. Some 55 small pieces of the ROM are marked `LOOSE`: each is only ever
  jumped to or called, and the assembler puts it where it fills those unused
  bytes best. 89 bytes are unused in the end. The price is in the
  listing: a `LOOSE` piece stands where it was put, not where it was written. The `LOOSE` line
  stays behind, with the piece's address beside it. [The instruction set](instruction-set.md#places)
  has the rules.
- **The place of a piece matters.** A jump that stays in its page of 256 bytes is a byte and a step shorter. So the busiest handlers are the first in the ROM,
  eight to a page, beside those that they jump to, and power-on and the editor come after them. Each of those pages has its own way out to three places that every handler can jump to and hardly ever
  does. `TWINS` tells the assembler that they are the same, and it takes the one in the jump's own page.
- **The busiest commands end with `NEXT` written out:** `+` `-` `:` `,` `@` `=` `<` `>`, `x@`, `x^`, a word call and a space. The macros are `DONE` and `DONEF`, without the test.
- **The top of the stack is not on the stack.** It is in two registers, T. So `+` reads one cell
  from the stack and writes none.
- **A cell on the stack has its high byte first.** The stack grows up, so the low byte is on top of it and comes off first, which is where a sum begins. And `POP` leaves the carry alone. So all of `+` is
  `POP DSP`, `ADDS TL`, `POP DSP`, `ADCS TH`.
- **`DEC RSP` is half a pointer.** It leaves its new value in A and in MAR's low half. The return stack is in page 7, so `LMH #7` is all that is missing.
- **A variable looks ahead.** In B8Script's programs a letter is nearly always followed by
  `@`, `!` or `^`. The handler for a letter fetches the next character, and if it is one of
  the three it does the pair at once: no address is pushed and popped. Anything else is dispatched as usual.
  A checked build does it too. There the pair is done at once only where the two commands,
  done one after the other, would have passed every test. Where one would not, the letter is
  done by itself, as if there were no pairs: its address is pushed, IP goes back onto the
  letter, and the tests at `NEXTS` say what is wrong, with the place and the stack that the
  report has always shown.
- **A checked build tests the data stack where a command takes from it.** `NEED1` or `NEED2` stands first in such a command: one subtraction and
  one jump, 6 steps. A command that takes nothing, such as a digit or a letter, pays nothing.
- **One test for both stack pointers.** Each must be below `$C1`. If the two ORed together
  are below it, each one is, so the inner loop tests that. If the OR is not below it, `NEXTS` makes the two tests, for two good pointers can OR
  to more: that takes 64 entries on the return stack, or 32 cells on the data stack with
  32 entries on the other.
- **A number has a table of its own.** It has to read one character too many to know that it
  has ended. It looks that character up in page 2, and not in page 1. The two tables are the same but for the ten digits, which go to `H_DIGIT` there: one more digit of the number.
  Any other character goes to its own handler. So nothing asks whether it was a digit, and nothing is read twice.
- **Most numbers are small.** If T is below 25, ten times T and a digit is 249 at the most, and one byte is all there is to work out.
- **The false `(`, the false `)` and `\`** look at the next character for an else, and hand it on in the same way if it is none.
- **A character that does nothing has a handler:** `NEXT`, written out at a place.
- **`*` stops at the last bit.** It takes T's bits from the bottom, and is over when none are left. A T below 256 has a loop that leaves the high byte alone.
- **`/` is done as on paper, a byte at a time.** For a divisor below 256, what is left over fits in one byte. So one byte of the number goes through eight rounds, and then the other. If the high byte is 0 it is not
  sent through at all, which is so for most of what `#` divides when it prints. For a divisor of 256 or more the answer is one byte, and the number's high byte is left over whole: eight rounds again.
- **The skip cache.** A false `(` has to find its `)`. The first time, the skipper reads
  forward. It then remembers where it started and ended, in one of 64 entries chosen by the
  low 6 bits of the start. The next skip from there is one lookup. Only skips that start in
  the program text are kept: a line read by `n~?` changes.
- **Storing through a pointer.** A cannot hold the page and the byte at once. So the page
  number is first left in page 4, at the pointer's low address, and `LMH M+` fetches it from
  there. `!`, `.` and `^` do it this way.
- **An event comes back through a NUL.** Starting `[1` or `[3` pushes three return entries:
  where to carry on, the body, and one of three NULs at `$0680`. The body's `]` returns to
  the NUL, the inner loop takes it for the end of the program, and the ending code tells by
  IP that it is not.
- **`?` keeps its count until a key comes.** So when Ctrl-C or the idle event interrupts it,
  IP is stepped back one, and the `?` runs again from the start.
- **A millisecond is counted in looks at the keyboard.** One look takes 30 steps, and the
  rest of a millisecond of `n?` takes 40. `MSLOOP` in the source is how many looks make a
  millisecond: 244 at 7.3728 MHz. Its three jumps are kept long on purpose, with an `=` after the label: a short one is a step less, and which jumps are short changes
  with every byte that is put in before them. If the oscillator changes,
  change `MSLOOP` and the UART's divisor, at `POWERON`.
- **ROM cannot be read as data.** So the table of handlers, and the texts of the console
  escapes, are stored into RAM by code at power-on. The second table is a copy of the first, made in a loop. Power-on is 372 bytes of ROM, and the
  first `>` comes after 6,750 steps, just under a millisecond.
- **Variables start at 0.** The spec lets an unchecked build leave junk in them. RAM here
  wakes up full of junk, and one of B8Script's own games (IDOL) reads a variable before it
  stores in it. 13 bytes buy a machine that does the same thing every time.
- **Stores to the UART name its cell** (`STA RBR`), never `STI` or `STA M+`. See
  [Timing](hardware.md#timing).
- **The drop stands in front of the inner loop.** `;` refills T and falls into the loop's
  test, with no jump to get there. Six other commands end with a drop and come to the same
  place: `!` `.` `'` `#` `{` and `x!`. (An unchecked build has no test to fall into, and its fetch has to start at a
  place: there the drop ends with a jump.)
- **Power-on or reset?** Both start the ROM at 0, and no register says which it was. The
  editor wants to know: at power-on the program text is junk, and after a reset it is worth
  keeping. Two tests, and both must pass to keep it. First, before the tables are built:
  is the table still in RAM? `POWERON` looks at two of its bytes, the handlers of `!` and `"`.
  Junk passes one time in 65,536. Second: is every byte of the text, up to its NUL, below `$80`, and the
  NUL before the heap limit? That one is for the other ROM banks, which may have left the
  table and written over the program. What this gets wrong: a program with a byte from
  `$80` up in a string is cleared by a reset, though the spec allows the byte. And if
  another ROM bank leaves both the table and something that reads as text, that text is taken
  for a program. Ctrl-N clears it.
- **Text in ROM is a block.** ROM cannot be read as data, so a message or a utility is
  stored into RAM by an instruction: the [block store](instruction-set.md),
  `$5D`, and then the characters, up to and with a 0. The text's own NUL is that 0. So a
  text costs a byte a character and one more. The assembler's `TEXT` writes `STI` for each
  character, and a row of `STI` becomes blocks. Each row of a table is stored the same way,
  where it has a 0 to end on.
- **The utilities are packed.** At a byte a character the four of them would be 1,256
  bytes. The assembler's `PACK` first puts one byte, from `$80` up, in place of each of the
  58 commonest pairs of characters in the four texts: `0)` `1(` `"$` and so on. The 1,248
  characters become 859 bytes, the pairs are 120. The loop that unpacks them is short.
  Ctrl-P stores the pairs in the last page of RAM and the packed text 256 bytes above where
  the utility will be, and then unpacks one into the other. The listing shows what each
  pair is. (With 9,741 bytes free it is not needed. It does no harm.)
- **A utility is a program after the program.** The start-up finds the heap by looking for
  a NUL. For a utility it carries on from the program's NUL to the next one, and then runs
  from between the two. Nothing else in the interpreter knows the difference.
- **One loop shows a line and moves right.** The right arrow prints the character under
  the cursor. Showing the line that Ctrl-E brought in is the same thing done to the end.
- **A character goes in by changing places.** The typed character takes the place of the
  one at the cursor, that one takes the next place, and so on to the end. Each is printed
  as it is stored, which redraws the rest of the line. Then backspaces take the cursor
  back.

## Steps

Measured on the model, by `tools/steps_b8s.py`. A step is 136 ns on the board, so 7,373 steps
are a millisecond.

| Command | Unchecked | The ROM |
|---|---|---|
| A space: fetch, dispatch, nothing | 15 | 23 |
| A one-digit number | 56 | 64 |
| Each further digit, while the number is below 250 | 50 | 50 |
| Each further digit, past that | 82 | 82 |
| `x@` | 64 | 70 |
| `x!` | 73 | 99 |
| `x^` | 62 | 79 |
| `+` | 29 | 43 |
| `:` | 31 | 43 |
| `;` | 29 | 41 |
| `%` | 54 | 69 |
| `=` | 42 | 56 |
| `<` when it is so | 47 | 61 |
| `<` when it is not | 47 | 61 |
| `@` through an address | 39 | 55 |
| `!` through an address | 63 | 114 |
| `,` | 25 | 39 |
| `*`: 123 times 45 | 226 | 241 |
| `*`: 45 times 123 | 276 | 291 |
| `*`: 123 times 1000 | 426 | 441 |
| `/`: 100 by 7 | 361 | 374 |
| `/`: 1000 by 7 | 578 | 591 |
| `/`: 10000 by 300 | 442 | 455 |
| `/` by 2 | 142 | 164 |
| A word call and its `]` | 98 | 114 |
| `0( 1 2 3 4 )`: a false block, its skip remembered | 166 | 182 |
| `'` | 55 | 68 |
| `#`: print 12345 | 1,977 | 1,945 |
| `#`: print 7 | 343 | 347 |

The first column is `b8script-plain.bin`, and the second the ROM itself, which is checked.

The eight runs of B8Script's `docs/benchmarks.md`, each printing what the reference prints:

| Run | The ROM: steps | Seconds | Unchecked: steps |
|---|---|---|---|
| SIEVE, 1 iteration | 24.7 M | 3.4 | 19.6 M |
| PI, 100 digits | 72.9 M | 9.9 | 65.0 M |
| MANDEL | 39.0 M | 5.3 | 33.3 M |
| Tiny BASIC, a short program | 10.9 M | 1.5 | 9.3 M |
| Robots, scripted play | 100.2 M | 13.6 | 86.2 M |
| Reversi, scripted play | 96.0 M | 13.0 | 83.0 M |
| Qubic, scripted play | 49.5 M | 6.7 | 41.7 M |
| Tetris, scripted play | 7.3 M | 1.0 | 6.4 M |
| **All of them** | **400.5 M** | **54.3** | **344.5 M** |

So the checks cost 16% on top of the unchecked build.

For scale, the Z80's small build takes 109.4 M clock cycles for SIEVE, which is 27 seconds
at 4 MHz.

## Sizes

The ROM is 6,643 bytes now. When its parts were last counted it was 6,605:

| Part | Bytes |
|---|---|
| The utilities: the four texts, packed (863 with their NULs), their pairs (120), and Ctrl-P with the unpacking (110) | 1,093 |
| The editor: its keys, the line, Ctrl-E, lines in and out, the listing, Ctrl-R and Ctrl-W | 910 |
| The card: its own routines, and saving, loading, listing and deleting | 842 |
| Endings and events, and errors: the letters, the error event, the report, the store test | 671 |
| `"` `'` `#` `$` and the escapes | 411 |
| Power on: the UART, the two tables of handlers, and the texts | 375 |
| The keyboard, and `?` in its three forms | 266 |
| `@` `!` `.` `^` `_` | 205 |
| `/` | 200 |
| `(` `)` `\` | 168 |
| The skipper, and its cache | 167 |
| Variables | 163 |
| Starting a run | 141 |
| `[` | 124 |
| Word calls, `]` and the break key | 119 |
| The hex loader | 104 |
| `+` `-` `:` `,` | 97 |
| `<` `>` `=` | 87 |
| The inner loop, with `;` in front of it, and the fetch, the push and the flag test as routines | 80 |
| Numbers | 79 |
| `*` | 69 |
| `%` `{` `}` | 66 |
| `&` `\|` `~` | 64 |
| The return stack as routines | 30 |
| Not used, before the places that `DISP` jumps to | 74 |
| **All of it** | **6,605** |
| Free in the ROM bank | 9,779 |

Each part is counted from where it is written in the source, wherever the assembler put its
`LOOSE` pieces. So the whole language, without the editor, the utilities and the card, is about 3,700 bytes.

## What could still be done

9,741 bytes are free. Not done, and not asked for:

- **A command card** as a fifth utility: B8Script's commands and escapes on the screen.
- **Bytes for speed.** What is left is small: a test of the stacks only after a command that puts something on one would be about 2%, but the report of some errors would then show another place.
- **A longer input line.** The line buffer is half of page 6, and the texts are in the
  other half. If they were moved, a line could be 253 characters. But page 3, below the letters,
  has only 68 bytes free, since the card's messages went there too. It was not done because a
  line wider than the screen does not edit well (see above), and because 125 is what
  B8Script's other editors take.

## Testing it

```
tools/build_roms.sh                     # all the builds
python3 tools/compare.py                # the fast model against the fuse files, step by step
python3 tools/run_b8s.py suite          # B8Script's suite, Tiny BASIC, the break key, the events
python3 tools/run_b8s.py games          # all 67 games and programs against the reference
python3 tools/run_b8s.py bench          # the eight speed runs
python3 tools/run_b8s.py loader         # programs typed at the loader
python3 tools/run_b8s.py editor         # sessions typed at the editor: its keys, reset, the report
python3 tools/run_b8s.py paste          # text pasted at the full speed of the serial line
python3 tools/run_b8s.py utils          # the four utilities, on small programs and on B8Script's own
python3 tools/test_card.py b8s          # files on an SD card
python3 tools/build_stepper.py          # the plain build into the stepper page
python3 tools/test_stepper.py           # that page against the model, step by step
python3 tools/profile.py b8s            # where the steps go, by routine
python3 tools/steps_b8s.py              # the steps of each command: the table above
python3 tools/same.py --old COMMIT b8s # random programs on this ROM and on an older commit's: the same output?
```

These need a clone of [B8Script](https://github.com/robbbates/B8Script) beside this
repository. Nothing in it is changed. `tools/model.c` is the machine, one step at a time, at
about 200 million steps a second, and `tools/compare.py` checks that PC, MAR, A, the carry
and the step number are what the fuse files give at every step. The suite is run with the
program text placed in RAM and the loader stepped over. The loader has its own test.

`editor` types whole sessions, key for key, and compares every byte that comes back. The
model has a reset button for it. `utils` runs each utility through Ctrl-P, and checks
what it prints three ways: against answers written by hand, against the same counting done
in Python on all 34 of B8Script's stripped games and programs and three of their sources,
and against the reference interpreter. After every run it writes the program out with
Ctrl-W and compares it, byte for byte, with what went in.
`--rom NAME` runs any of them on another build, from `NAME.bin`: without it they run the ROM.
