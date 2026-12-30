# BASIC

ROM bank 1 holds a BASIC. It has whole numbers only, 16 bits, and it follows Microsoft's
BASICs wherever they have the same command. This page is its manual, and then tells
[how it works inside](#how-it-works-inside).

`tools/ref_basic.py` is a second BASIC, in Python, that was written from this page. The ROM is held against it: see [Testing](#testing).

## Typing

At power-on it prints `OK`. Then it waits for a line.

- What you type is shown. **Backspace** (or Delete) takes back the last character: the
  terminal is sent backspace, space, backspace. **Enter** ends the line, and CR LF is sent.
  A line feed ends the line as Enter does, unless nothing has been typed yet: so text can be
  pasted in with its lines ended by CR, by LF or by both.
  **Ctrl-C** drops the line: CR LF is sent and it waits again. A line holds 250 characters,
  and more are not taken or shown. Other control characters are not taken.
- A line is packed before it is stored or run: spaces go, a keyword takes 1 byte, a number 3,
  a string its length and 2, and any other character 1. The packed line may be 250 bytes long.
  A longer one is error `OM`, and it is not stored or run. This can happen with a line of many
  short numbers.
- A small letter typed outside quotes is kept and shown as a capital. This is so everywhere,
  after `REM` and `DATA` too. To keep small letters, write them inside quotes. Each `"` typed
  goes into quotes or out of them, and taking one back with Backspace undoes that. Every line
  starts outside quotes, and so does every answer to `INPUT`.
- Spaces outside quotes are dropped, so `FORI=1TO10` and `FOR I = 1 TO 10` are the same line.
  Keywords are found wherever their letters stand together, as in Microsoft BASIC, so a
  name cannot hold a keyword: `TOTAL` is `TO` and `TAL`.
- `?` means `PRINT`.
- Keys pressed while a program runs are kept, up to 255 of them, for the next `INPUT`,
  `INKEY$` or line. The line runs at 115,200 baud, and the UART tells the terminal to wait
  when BASIC is busy, so a listing can be pasted in at full speed: see
  [Pasting](#pasting).

**A line that starts with a number is stored**, in the order of the numbers, 0 to 65535. It
replaces a line with the same number. A number alone takes that line out. Nothing is printed.
Storing or taking out a line clears every variable, as `CLEAR` does.

**Any other line is run at once**, and then `OK` is printed. When it starts to run, every `GOSUB`
and `FOR` still open is forgotten, unless a stopped program is waiting for `CONT`.

A statement does its work, and then a `:` or the end of the line must come next, or it is error
`SN`. Some do not look at what follows. `GOTO`, `GOSUB` and `RUN` with a line number jump
straight away. `END`, `STOP` and `NEW` just stop.

`IF` may be written without `THEN`. Then what follows is run as a statement if the expression
is not 0, so `IF 1 PRINT 2` prints 2. A number after `THEN` means `GOTO` that line.

When `OK` or a message is about to be printed and the cursor is not at the left edge, a new
line is started first.

## Numbers

- A number is a whole number from -32768 to 32767. Adding, subtracting and multiplying wrap
  round: `32767+1` is `-32768`.
- A number written in a program may be 0 to 65535: `40000` is the same 16 bits as `-25536`.
  This lets `PEEK` and `POKE` name any address. More digits wrap round again.
- `/` gives a whole number and drops the rest, towards 0: `7/2` is `3` and `-7/2` is `-3`.
  `MOD` gives what is left, with the sign of the left side: `-7 MOD 2` is `-1`. Dividing by
  0, with either, is the error `/0`.
- A comparison gives -1 for true and 0 for false. `IF` takes any number but 0 as true.
- `AND`, `OR`, `XOR` and `NOT` work on all 16 bits.

Operators, the strongest first. Those on one row work from left to right.

| | |
|---|---|
| `-` in front of something | |
| `*` `/` | |
| `MOD` | what is left over |
| `+` `-` | `+` also joins strings |
| `=` `<>` `<` `>` `<=` `>=` | also compare strings |
| `NOT` | |
| `AND` | |
| `OR` | |
| `XOR` | |

Brackets can be nested about 40 deep. Deeper is not checked.

## Names

- A number variable is a letter, or a letter and then a letter or a digit: `A`, `A1`, `XY`. A third character is error `SN`.
- A string variable is a name and `$`. An array is a name and `(`. `A`,
  `A$` and `A(` are three different things, and so are `AB`, `AB$` and `AB(`.
- A name cannot hold a keyword: `TOTAL` is `TO` and `TAL`, and `FORM` is `FOR` and `M`. The
  card's four words are keywords too: `SAVE`, `LOAD`, `FILES` and `KILL`.
- Spaces do not part names: `A B` is the name `AB`.
- Every number variable starts at 0 and every string variable empty.

## Statements

Statements on one line are parted by `:`. Square brackets below mean "may be left out".

### The basics

| Statement | What it does |
|---|---|
| `PRINT` [list] | Prints each thing in the list, then starts a new line (CR LF). `;` between things prints nothing, and `,` moves to the next column that is a multiple of 14, at least one space on. Things may also stand side by side. If the list ends with `;` or `,` no new line is started. A number is printed with a space or a `-` in front, and a space after: `PRINT 5;-6` prints ` 5 -6 ` |
| [`LET`] name `=` expression | Gives a variable its value |
| `GOTO` expression | Carries on at that line. Error `UL` if there is none |
| `IF` expression `THEN` statements | If the expression is not 0, carries on with the statements, to the end of the line. If it is 0, the rest of the line is skipped. `THEN 100` and `GOTO 100` in place of `THEN` both mean `THEN GOTO 100` |
| `INPUT` [`"prompt";`] name [`,` name ...] | Prints the prompt if there is one, then `? `, and reads a line. The prompt may be any string expression that starts with a string in quotes, and a `,` may follow it in place of the `;`. The line gives a value for each name, with commas between. If it runs out, `?? ` is printed and another line is read. A number may have spaces and a `-` in front. If it is not a number, `?REDO` and a new line are printed and the whole statement starts again. An empty answer is 0. What is left over on the line is dropped. Ctrl-C stops the program |
| `END` | Stops the program. Running off its last line does the same |
| `REM` text | Does nothing. It takes the rest of the line |
| `RUN` [expression] | Clears the variables and runs the program from its first line, or from the line given |
| `LIST` | Shows the program. Ctrl-C stops it |
| `NEW` | Takes the whole program out |
| `CLEAR` | Sets every variable to 0 or empty, forgets every array, and forgets every `GOSUB` and `FOR` that is open |

`RUN`, `LIST`, `NEW`, `CLEAR` and `CONT` are statements like the others and can stand in a program.

### Loops, subroutines and arrays

| Statement | What it does |
|---|---|
| `GOSUB` expression | As `GOTO`, but `RETURN` comes back to the statement after it. About 50 can be open at once, then error `OM` |
| `RETURN` | Error `RG` if no `GOSUB` is open. A `FOR` opened since the `GOSUB` is forgotten |
| `FOR` name `=` a `TO` b [`STEP` c] | Sets the variable to a, and remembers b and c (c is 1 if left out). The statements up to `NEXT` are always run once. The name must be a plain number variable: `FOR A$` and `FOR A(1)` are error `SN`. A `FOR` with the same variable that is still open, back to the last `GOSUB`, is forgotten first, with any opened after it. About 20 can be open at once, then error `OM` |
| `NEXT` [name [`,` name ...]] | Adds c to the variable. If it has now passed b (above it if c is 0 or more, below it if c is less than 0), or if adding c went past 32767 or -32768, the loop is over. If not, it carries on after the `FOR`. With no name it means the last `FOR` opened. With a name, any `FOR` opened later is forgotten first. Error `NF` if there is no such `FOR` open |
| `DIM` name`(`n`)` [`,` ...] | Makes an array with elements 0 to n, all 0. Error `DD` if it is there already, `FC` if n is less than 0, `OM` if there is no room. An array used without `DIM` gets 0 to 10. An element outside the array is error `BS` |
| `STOP` | Stops the program and prints `BREAK IN ` and the line number |
| `CONT` | Carries on after `STOP`, or after Ctrl-C stopped a running program. Error `CN` if neither has happened since the program was last run, changed or ended in an error, or if Ctrl-C came while `INPUT` was waiting |
| `LIST` [a][`-`[b]] | `LIST 100` shows that line, `LIST 100-200` those lines, `LIST -200` up to it, `LIST 100-` from it on |

### Strings

| Statement | What it does |
|---|---|
| name`$ =` string | A string holds 0 to 255 characters. Error `LS` if it would be longer |
| `PRINT`, `INPUT` | Both take strings. `INPUT A$` takes the answer up to a comma or the end, without the spaces in front. In quotes, it may hold commas |

Using a string where a number is wanted, or the other way round, is error `TM`.

A string variable takes 256 bytes of memory the first time it is given a value, and keeps
them until `CLEAR`, `RUN` or a change to the program. Arrays come out of the same memory:
there are 19,968 bytes of it. Error `OM` when it runs out.

The strings that an expression makes on the way to its answer go in eight pages of memory,
which are used as a stack. Each function that gives a string takes the next page. A `+` takes
one too, unless its left side was itself made in this expression: then the answer is made on
top of that left side, and every page after it is free again. So a chain of `+` needs a page
or two, however long it is. What does use up pages is going deeper: a function inside a
function, or brackets that open on the right of a `+`, as in `A$+(B$+(C$+D$))`, keep a page
for each level. If a ninth page is wanted it is error `OM`. Each expression starts with all
eight free, and so each thing in a `PRINT` list does.

### Data, the screen and memory

| Statement | What it does |
|---|---|
| `IF` ... `THEN` ... `ELSE` statements | The statements after `ELSE` are run when the expression is 0. An `ELSE` belongs to the nearest `IF` before it on the line that has none yet |
| `DATA` values | Does nothing when run. It takes the rest of the line. The values have commas between: numbers, or strings with or without quotes. `READ` only finds a `DATA` that is the first statement on its line |
| `READ` name [`,` name ...] | Gives each name the next value from the `DATA` lines. Error `OD` if there are no more, `SN` if a number is wanted and the value is not one |
| `RESTORE` | The next `READ` starts again at the first `DATA` |
| `ON` expression `GOTO` line`,` line ... | Goes to the first line if the expression is 1, the second if 2, and so on. If it is not 1 to 255, or there is no such line in the list, carries on with the next statement. `ON` ... `GOSUB` the same |
| `CLS` | Clears the screen: sends ESC `[2J` ESC `[H` |
| `LOCATE` row`,` column | Moves the cursor: sends ESC `[` row `;` column `H`. Both count from 1. The numbers are sent as they are, as 0 to 65535 |
| `POKE` address`,` value | Puts the low 8 bits of the value in memory |
| `PAUSE` n | Waits n thousandths of a second, 0 to 65535. Ctrl-C stops the program |
| `RANDOMIZE` [n] | Starts `RND` again from n, or from how long the machine has waited for keys so far. 0 is taken as 1 |
| `LINE INPUT` [`"prompt";`] name`$` | Reads a whole line into a string, as it is: commas, quotes, and the spaces in front. No `? ` is printed. The prompt is as for `INPUT` |
| `TRON`, `TROFF` | With `TRON`, prints `[`n`]` as each line of the program starts: the next line, or one gone to by `GOTO`, `GOSUB`, `THEN` or `RUN`. `NEW` and `RUN` leave it on |

In a `PRINT` list, `TAB(`n`)` moves on to column n, counting from 1, if the cursor is before
it, and `SPC(`n`)` prints n spaces. Both use only the low 8 bits of n (n `AND` 255). `TAB(0)`
does nothing.

### The card

These four keep programs on an SD card.
[`sd-card.md`](sd-card.md) has the wiring, the layout of a card, and the rest.

| Statement | What it does |
|---|---|
| `SAVE` name`$` | Puts the program on the card as a file of that name, in place of one that has it. The file is the listing, as plain text |
| `LOAD` name`$` | `NEW`, and then the file's lines are stored as if they were typed. They are shown as they come. A line with no number is run, and ends the load |
| `FILES` | The names of the files in BASIC's folder on the card, five on a line |
| `KILL` name`$` | Takes that file off the card |

The name is any string, of 1 to 12 characters. More are cut off. With no dot in it, it gets
`.BAS`: `SAVE "GAME"` makes `GAME.BAS`. A statement may follow `SAVE`, `FILES` and `KILL` on
the line. `LOAD` ends the line it is in, as `NEW` does. On a card that is not one of ours, each
of the four stops with `?UC ERROR`, and the card is not written to. BASIC has no command
that formats a card: [`FORMAT.BAS`](../banks/languages/basic/programs/FORMAT.BAS) does it, or a PC. See
[`sd-card.md`](sd-card.md#getting-files-to-and-from-a-pc).

## Functions

A function must have just the things shown in its brackets, or it is error `SN`. `LEFT$`,
`RIGHT$` and `MID$` must have a string first, or it is error `TM`.

| Function | Gives |
|---|---|
| `ABS(`n`)` | n without its sign. `ABS(-32768)` is `-32768` |
| `SGN(`n`)` | -1, 0 or 1 |
| `RND(`n`)` | A whole number from 1 to n. Error `FC` if n is less than 1 |
| `LEN(`s`)` | How many characters |
| `ASC(`s`)` | The code of the first character. Error `FC` if the string is empty |
| `CHR$(`n`)` | The character with that code, from the low 8 bits of n |
| `LEFT$(`s`,`n`)` | The first n characters, or all of them. None if n is less than 1 |
| `RIGHT$(`s`,`n`)` | The last n characters, the same way |
| `MID$(`s`,`p[`,`n]`)` | n characters from the p-th, or all the rest. Error `FC` if p is less than 1 |
| `STR$(`n`)` | The number as `PRINT` shows it, without the space after |
| `VAL(`s`)` | The number at the start of the string, read as `INPUT` reads one. 0 if there is none |
| `INKEY$` | A key that has been pressed, or an empty string. It does not wait |
| `PEEK(`address`)` | The byte in memory, 0 to 255 |
| `FRE(`n`)` | How many bytes are free. More than 32767 shows as a negative number |
| `SQR(`n`)` | The square root, rounded down. Error `FC` if n is less than 0 |
| `STRING$(`n`,`c`)` | n characters with the code c. Error `FC` unless n is 0 to 255. (The ROM takes only a code for c, not a string) |

`RND` makes its numbers this way, from a 16-bit number x that is 1 at power-on. Each time:
x becomes x XOR (x shifted left 7), then x XOR (x shifted right 9), then x XOR (x shifted
left 8), keeping 16 bits each time. The result is x, taken as 0 to 65535, MOD n, plus 1.

## Listing

`LIST` prints each line as its number, one space, and its text. The text is not kept as it was
typed, so it comes out in one standard form:

- A number is printed as 0 to 65535, however it was written.
- A string is printed with both its quotes, even if the closing one was not typed.
- The word keywords are the statements (`PRINT`, `GOTO` and the like) and `THEN` `TO` `STEP`
  `ELSE` `AND` `OR` `XOR` `NOT` `MOD`.
- A word keyword has a space before it, unless there is a space or a `:` there already.
- A word keyword has a space after it, unless a `:` or the end of the line comes next.
- The space after the line number is left out if the line starts with a `:`, so `10 :` lists
  as `10:`.
- Nothing else has spaces. Functions, `<=`, `>=` and `<>` add none of their own.
- After `REM` and `DATA` comes the rest of the line as it was kept: one space, then the text.

So `10 fori=1to10:?i;:nexti` lists as `10 FOR I=1 TO 10:PRINT I;:NEXT I`, and `30 a=notb`
lists as `30 A= NOT B`. A listing can be typed or pasted back in.

## Stopping, and errors

**Ctrl-C** stops a running program at the end of the statement it is in. It prints
`BREAK IN ` and the line number, or `BREAK` alone if it was a line typed to run at once.

**An error** stops the program and prints `?`, two letters and ` ERROR`, then ` IN ` and the
line number if a program line was running. After either, `OK` is printed.

| |
|---|---|
| `SN` | Syntax: the line cannot be understood |
| `UL` | Undefined line |
| `/0` | Division by zero |
| `OM` | Out of memory |
| `NF` | `NEXT` without `FOR` |
| `RG` | `RETURN` without `GOSUB` |
| `FC` | Illegal function call |
| `BS` | Bad subscript |
| `DD` | Redimensioned array |
| `CN` | Can't continue |
| `TM` | Type mismatch |
| `LS` | String too long |
| `OD` | Out of data |
| `NC` | No card: nothing answers |
| `OC` | An old card, of 2 GB or less, which can't be used |
| `IO` | The card answered wrongly, or stopped answering |
| `FF` | No file of that name |
| `DF` | BASIC's folder on the card is full: 255 files |
| `UC` | The card is not one of ours: it has not been formatted |

## What is not in the ROM

BASIC is 9,583 bytes of the 16,384 in its ROM bank, and 6,801 are free: [the sizes](#sizes). These are not in the ROM. There would be room for them. Their words are not keywords, so their letters are read as names.

| | What it would do | About how many bytes |
|---|---|---|
| `WHILE` expression | If it is 0, carries on after the `WEND` that matches. Error `WE` if there is none | 170, with `WEND` |
| `WEND` | Goes back to its `WHILE`. Error `WH` if there is none open |  |
| `DIM` name`(`n`,`m`)` | An array of two dimensions. A string array, `DIM A$(`n`)`, of either kind | 150, and 200 for strings |
| `SWAP` name`,` name | Exchanges two variables of the same kind | 125 for numbers, 165 with strings |
| `DEF FN`x`(`name`) =` expression | Makes a function with one number. `FN`x`(`expression`)` uses it. x is a letter. Error `UF` if it is used before its `DEF` has been run | 250 |
| `RENUM` [first [`,` step]] | Gives the lines new numbers, 10, 20, 30 unless told otherwise, and changes every `GOTO`, `GOSUB`, `THEN`, `ELSE`, `RUN` and `RESTORE` that names one | 350 |
| `DELETE` a`-`b | Takes out a range of lines, written as for `LIST` | 130 |
| `AUTO` [first [`,` step]] | Types the line numbers for you, until Ctrl-C or an empty line | 110 |
| `EDIT` n | Types line n for you, to change with Backspace and store with Enter | 200 |
| `INSTR(`[p`,`]s`,`t`)` | Where t is first found in s, looking from the p-th character, or 0 | 130 |
| `HEX$(`n`)` | The number in hexadecimal, with no noughts in front. `&H` in front of hexadecimal digits writes a number that way | 200 |
| Error messages in words | `?SYNTAX ERROR` for `?SN ERROR` | 500 |

## Where it differs from Microsoft BASIC

- Whole numbers only. `/` gives a whole number. There is no `^`.
- Overflow wraps round and is not an error.
- `RND(n)` gives 1 to n, as on the TRS-80, and not a fraction.
- `GOTO`, `GOSUB` and `RUN` take an expression, not only a number.
- `DATA` takes the rest of its line, so nothing can follow it after a `:`.
- `READ` only finds a `DATA` that is the first statement on its line.
- There is no `?STRING TOO COMPLEX`. An expression that needs a ninth page for the strings it
  makes is error `OM`.
- A listing is in one standard form, not as typed.
- A name has one or two characters, and a longer one is an error, where Microsoft's
  BASICs take a longer one and look only at its first two.
- A string variable takes a whole page of memory, 256 bytes, and so nothing is ever tidied up.
- `SQR` gives a whole number. `STRING$` takes a code for its character, and not a string.
- `WHILE`, `DEF FN`, arrays of two dimensions and a few more are not there: see the table above.
- `PAUSE`, `CLS` and `LOCATE` are not in the early Microsoft BASICs.
- `SAVE`, `LOAD`, `FILES` and `KILL` keep programs on an SD card, as plain text, and not on a disk.

---

# How it works inside

The source is [`basic.asm`](../banks/languages/basic/basic.asm), and it is written to be read. Its head has every
cell with what it is for, and the macros. Then comes the code, in an order that is explained there:
what runs most is in front. This part is the map to it.

## Memory

| From | To | What |
|---|---|---|
| `$0000` | `$00FF` | Not used |
| `$0100` | `$01FF` | `LBUF`: the line as it was typed |
| `$0200` | `$02FF` | `TBUF`: the line crunched |
| `$0300` | `$03FF` | `KBUF`: keys that have come and not been used yet |
| `$0400` | `$06FF` | The stack of an expression, three pages side by side: values' low halves, their high halves, and operators |
| `$0700` | `$07FF` | The keywords |
| `$0800` | `$09FF` | The card: one sector |
| `$0A00` | `$0AFF` | `SCR`: scratch for storing through a pointer. A sector's two bytes of checksum run on into it |
| `$0B00` | `$2FFF` | The variables' first 37 pages: numbers' low halves, arrays' addresses' low halves, and strings' pages. From `$80` up in a page no variable reaches: there, in the first ten pages, is the stack of `GOSUB` and `FOR`, and in the next two the lines that `GOTO` has found |
| `$3000` | `$54FF` | Their second 37 pages: the high halves |
| `$5500` | `$59FF` | Five tables, a byte for each character, token or operator: `OPTAB`, `OPND`, `STAB`, `OPJN`, `OPJS` |
| `$5A00` | `$61FF` | Eight pages for strings while they are being made |
| `$6200` | `$ADFF` | The program: 19,456 bytes |
| `$B000` | `$FDFF` | The arrays and the string variables, from the top down: 19,968 bytes. While a line is being stored, the lines after it wait here |
| `$FE00` | `$FE0F` | The registers: the sixteen cells that instructions reach in one byte |
| `$FE10` | `$FEB9` | The other cells: pointers, counters, scratch, the routines' ways back, and the card's |
| `$FEBB` | `$FEEF` | The messages |
| `$FEF0` | `$FEF7` | Not RAM: the expansion header |
| `$FEF8` | `$FEFF` | The UART |
| `$FF00` | `$FFFF` | Not used |

RAM is plentiful, so it is spent wherever it saves steps. The rule in nearly all of it is **a table
with one byte for each thing, and a second table for a second byte.** `LML X,#page` points MAR at
place X of a page in 3 steps, whatever X is. So nothing is ever multiplied or added to find a place.

**A name finds its variable without any searching.** The second character of the name says which page,
and the first says where in it: `A` is at `$41` of the first page, `A1` at `$41` of the page for
names with a 1. A number's low half is there, and its high half at the same place 37 pages on.
`$20` further up in the same page is where the array of that name is, and `$20` further down
the page that the string of that name lives in.

A string variable has a whole page: the length in the first byte, then up to 255 characters. So a
string never moves, and there is nothing to tidy up.

## The registers

| | Cells | Why |
|---|---|---|
| 0 to 7, which `XOR`, `ADCS` and `STC` can reach too | `TL` `TH` `WL` `WH` `OP` `C` `YL` `D` | The values: T and W are what is added, multiplied and compared, and need `ADCS`. `OP` and `C` are set and tested. `D` is scratch |
| 8 to 15 | `SP` `PND` `FSP` `TPL` `TPH` `XL` `XH` `NS` | The pointers. `TPL` with `TPH`, and `XL` with `XH`, stand side by side for `LDA TPL+`, `LMP`. `NS` is last because its other half, `NP`, may be a plain cell |

`tools/profile.py` counted how often each cell is used while the benchmarks and the five programs
run, and the busiest are here.

## How a line is kept

A typed line is **crunched** before anything else is done with it:

- Spaces are dropped.
- A keyword becomes one byte, a **token**, from `$80` up. The keywords are in a page of RAM,
  in the order of their tokens, each with `$80` added to its last character. At every place
  in the line the cruncher tries each word in turn, as Microsoft's BASICs do.
- A number becomes the byte 1 and then its two bytes. So a number is read once, when the
  line is typed, and never again while the program runs.
- A string becomes a quote, its length, and its characters. So the evaluator can step over it
  without looking for the closing quote, and a string in the text is already a string value.
- After `REM` and `DATA` the rest goes in as it is.
- A digit straight after the first letter of a name is left as a character: it is the name's
  second character.

A stored line is its length, its number (two bytes), the crunched text, and a 0. The program
is those lines one after another, in the order of their numbers, and then a 0 where the next
length would be. A line typed to run at once is run where it was crunched, in `TBUF`, with one
more 0 after it so that "the next line" is the end of the program.

To store a line, everything after its place is copied up to `$B000`, the line is copied in,
and the rest is copied back after it. That is three calls of one copying routine, and no
second routine that copies backwards.

`LIST` turns it all back: tokens into words, numbers into digits. Because the spaces were
dropped, it puts spaces round the words by rule.

## How a statement is run

`TP` points at the byte being looked at, and the register `C` holds that byte. To go on by one is the
**fetch**, 12 steps, and it is written out wherever it is wanted often:

| | Steps | |
|---|---|---|
| `INC TPL` | 3 | TP goes on by one |
| `JNZ` | 2 | One time in 256 the high half has to go on too |
| `LMP` | 3 | MAR = TP. `INC` left A = the low half, and MAR on the cell after it, which is the high half |
| `LDA M+` | 2 | The byte |
| `STA C` | 2 | |

Where a value must come next, `LML A,#>OPND` and `DISP` stand in place of `STA C`: 16 steps from an
operator to the code for the value after it.

`STMT` notes where the statement starts, for `CONT`, and asks the UART whether a key has come. If one
has, it is put in `KBUF`, unless it is Ctrl-C. Then a token goes through the table `STAB`: `LML D,#>STAB`,
`DISP`, 6 steps to any of 35 statements. A letter is a `LET`. Every statement ends at `ENDST`,
which wants a `:` or the end of the line. The next line is simply the bytes after this line's 0.

A `LET` to a number with a name of one letter is written out in the loop, for that is what most
statements of most programs are. All of this is in the first page of the ROM, so that its jumps are short.

## How an expression is worked out

`T` is the newest value, and `OP` the newest operator that waits for something on its right. Older
ones are on the stack, a place of it for each operator: what was on its left, and the operator that waited before it.

After a value, the next byte's operator is read from `OPTAB` into `PND`. Then there is one
question: **is `OP` to be done first?** If it is, `DISP` goes straight to the routine for it. If not, T
and `OP` go on the stack and `PND` waits in place of `OP`.

One compare answers it, for the codes of the operators are in such an order. From what binds least
to what binds most:

| | As it is read | Waiting, with a number on its left | With a string |
|---|---|---|---|
| Closing bracket, end, comma | `$80` `$81` `$82` | | |
| Open bracket, an array's, a function's | | `$83` to `$93` | |
| A comma in a function's brackets | | `$94` | `$95` |
| The bottom: nothing waits | | `$96` | |
| `XOR` | `$97` | `$9D` | |
| `OR` | `$A4` | `$AA` | |
| `AND` | `$B1` | `$B7` | |
| `NOT` | | `$BE` | |
| `=` `<>` `<` `>` `<=` `>=` | `$BF` to `$C4` | `$C5` to `$CA` | `$CB` to `$D0` |
| `+` `-` | `$D1` `$D2` | `$D7` `$D8` | `$DD` |
| `MOD` | `$DF` | `$E5` | |
| `*` `/` | `$EC` `$ED` | `$F2` `$F3` | |
| A minus sign in front | | `$FA` | |

`OP` is done if `PND` is not above it. An operator that waits has a higher code than when it is read,
so two of one level are done from left to right. The brackets lie below every operator that can be
read, so nothing makes them be done but their closing one or the end.

**Nobody asks what kind a value is.** A number and a string come from different places and take
different paths. After a number an operator is looked up in `OPJN`, after a string in `OPJS`, and
the kind of its left side is in its code already. So `"A"+1` finds `+` with a string on its left in
the table for numbers, and what stands there is the error `TM`.

`A=B+C` is 303 steps, all of it: the statement, `LET`, `EVAL`, two variables, the sum and the store. The
walk from `B` to the end:

| | Steps |
|---|---|
| `B`: `EV_VAR` notes the letter, fetches, finds `+` in `OPTAB`, loads both halves of T, and compares | 44 |
| `OP` is the bottom, which is below `+`: T and `OP` go on the stack, `+` waits, and `DISP` on the next byte | 46 |
| `C`: `EV_VAR` again. The end of the line or a colon is below `+`, so `DISP` on `OP` | 50 |
| `O_ADD`: the left side comes off the stack and is added, the `OP` before comes back, and `DISP` on that | 38 |
| `EV_END`: T is a number, and back to `LET` | 7 |

- **An open bracket** waits like an operator with nothing on its left. So does a function, with
  its bracket, and so do a minus sign in front, `NOT`, and an array, whose name lies where a left
  side would.
- **A comma** in a function's brackets waits with T on its left. When the bracket closes, all of them
  are done together, from the last back to the first. The things in the brackets are then on
  the stack one after another, and a count says how many there are.
- **Strings.** A string value is the address of its length byte. A string that is made, by `+` or by a function, goes in
  the next of eight pages kept for that. The pages are a stack. `EVAL` starts with it empty. A
  string made later is in a later page, and whatever uses a string has finished with everything
  made after it. So when the left side of a `+` is in one of the eight pages, the right side
  is put after it in that same page, and every page after it is free again. A ninth page is error `OM`.

## `GOSUB` and `FOR`

Both keep what they need on one stack: nine bytes for each that is open, and each of the nine in a page of its own.
So `NEXT` reads the step and the limit from where they lie, and copies nothing. One of the nine is the
byte by which `DISP` finds the right `NEXT`. There is a quick one for a variable of one letter and a step
up, and another for all the rest. A `GOSUB`'s says `?NF ERROR`.

The room is counted in units, 5 for a `GOSUB` and 12 for a `FOR`. That allows 47 `GOSUB`s or 20 `FOR`s,
or a mixture, and then comes error `OM`.

**`GOTO` remembers where it found its line.** To look from the top of the program takes 55 steps for each line on
the way. So the addresses of 128 lines are kept, each in a place chosen by the low seven bits of
its number. Two lines can share a place, so the number of the line that is found there is looked at. `CLEAR` empties them, and so do `RUN`, `NEW`,
`LOAD` and any change to the program. No address there outlives its line.

## Tricks

Each is explained again in the source where it is used.

- **Storing through a pointer.** The machine can load MAR's high half from A or from memory,
  but A is needed for the byte being stored. So the pointer's page is first put in a scratch
  page, at the pointer's low byte, where MAR's high half can fetch it for itself. `COPY` explains it.
- **Text is stored by code.** ROM cannot be read as data, so the keywords, the messages and the tables are
  put in RAM at power-on.
- **The messages are in the cells' page.** One instruction then points MAR at a
  message, and an error writes its two letters straight into the message `?XX ERROR`. `OK` is
  a message like that one, and the same code prints it.
- **A line's address needs only its low half.** A line is shorter than 256 bytes, so where the line and the statement start
  can be told from `TP` and one byte each: `CURL` and `STL`. Noting it is 5 steps at every statement.
- **`*` stops when it can.** T's bits are gone through from the lowest, and it is over when none are left. So
  the side that is below 256 is made T, and if T is below 0 both signs are turned over.
- **`/` and `MOD` by 2, 4, 8 and on to 128** are shifts. Any other divisor below 256
  takes one byte of the number at a time.
- **Printing a number** counts how often 10,000, 1,000 and 100 go into it, and 10, and does not divide.
- **`READ` is `INPUT`.** The `DATA` line's text is copied to where a typed line would be, and
  `INPUT`'s code takes the values from it. So both read a value by the same rules.
- **`LINE INPUT` is `INPUT`** with a message of no characters in place of `? `, and a mark
  that makes a string take the whole line.
- **A string variable with no page yet** is a 0 where its page would be noted. That 0 is itself a
  string with no characters, so its own address is the value.
- **Signed numbers are compared as unsigned ones** after the top bit of each is turned over.
- **`SQR` takes away the odd numbers,** 1, 3, 5 and so on. When n of them have gone, n squared
  has.
- **An array is made by filling 64 bytes in a row,** for MAR counts up by itself.
- **A pasted listing is stored fast** because the variables are not cleared again for each
  line: a cell remembers whether anything has run since they were last cleared.
- **A jump within a page is a step quicker.** So what is jumped to from everywhere, as `EV_PUSH`, `DONEN` and
  the way to error `TM`, stands in several pages, and the assembler takes the near one (`TWINS`).
- **`PAUSE`'s loop was set by measuring:** it takes 7,373 steps for each thousandth of a second.
  Its two counts are 78 and 17, and its jumps are kept long, so that it takes the same time
  wherever it lies.

## Sizes

| What | Bytes |
|---|---|
| From statement to statement and line to line, `LET`, `REM`, `TRON`'s line numbers | 330 |
| Expressions: values, brackets, the stack | 457 |
| `+` `-` `*` `/` `MOD`, the comparisons, `AND` `OR` `XOR` `NOT` | 703 |
| Strings: joining and comparing | 166 |
| `GOTO` `IF` `THEN` `ELSE` `CONT` `NEW` `RUN` | 280 |
| `GOSUB` `RETURN` `FOR` `NEXT` | 641 |
| Copying, finding a line, `CLEAR` | 156 |
| Names, variables and arrays, `DIM` | 548 |
| Making a string | 103 |
| Functions | 723 |
| `PRINT` `INPUT` `LINE INPUT` `READ` `DATA` `RESTORE` `ON` `CLS` `LOCATE` `POKE` `PAUSE` `RANDOMIZE` | 926 |
| `LIST` | 333 |
| Errors, Ctrl-C, `STOP`, `END`, `TRON` `TROFF`, and printing a line's number | 273 |
| The card: `SAVE` `LOAD` `FILES` `KILL`, and [its own routines](sd-card.md) | 910 |
| Power-on: the UART, the messages, the keywords and the tables | 732 |
| The prompt, and crunching a line | 368 |
| Characters and numbers, in and out | 472 |
| Storing a line | 142 |
| The jump at address 0 | 3 |
| **All the code** | **8,266** |
| Between the places that `DISP` jumps to, not used | 1,291 |
| **In all** | **9,557** |

`DISP` jumps to 84 places, 32 bytes apart, and what comes before one does not end just there: that is the
1,291. All of them are in the lower 8K, up to `$1B9B`. ROM is not short any more, so nothing is packed into the
gaps, and the source is in the order of the ROM.

245 calls at 6 bytes and 64 returns at 2 are 1,598 bytes. A call and its return are 10 steps, so the
busiest routines are written out where they are used.

## Speed

Rugg and Feldman's benchmarks, with `tools/bench_basic.py`. Each is the steps from `RUN` to
`OK`, and the seconds are at 7.3728 MHz.

| Benchmark | Steps | Seconds |
|---|---|---|
| 1 | 238,525 | 0.03 |
| 2 | 779,244 | 0.11 |
| 3 | 1,994,293 | 0.27 |
| 4 | 1,695,244 | 0.23 |
| 5 | 2,077,594 | 0.28 |
| 6 | 3,724,532 | 0.51 |
| 7 | 6,364,582 | 0.86 |

What a statement takes, with the colon after it:

| | Steps |
|---|---|
| `A=1` | 181 |
| `A=B` | 175 |
| `A=B+C` | 303 |
| `A=(B+C)*D`, with all of them 0 | 545 |
| `A1=B1+C1` | 526 |
| `A(3)=B(4)` | 790 |
| `A=5*7` | 443 |
| `A=1000/7` | 872 |
| `A=1000/8` | 453 |
| `A$="AB"+"CD"` | 978 |
| `NEXT`, a line of its own | 193 |

## Pasting

The line runs at 115,200 baud: a character every 640 steps. Crunching a line takes
longer than the line takes to arrive, so BASIC leans on the UART's own flow control: with 8
characters waiting, the UART tells the terminal to stop, and it has room for 8 more.

`tools/paste_basic.py` pastes listings through `model bursts`, whose UART takes time. It
pastes 20 lines and then 125 lines (10K) into an empty program, and 33 lines into the 10K
program: new lines at its front and through it, and old lines replaced. Each is done with
lines ended by CR, by LF and by CR LF, with a terminal that stops at once and with one that
sends 8 more characters first. In all 18 runs nothing is lost, and `LIST` shows what the
reference says it should.

- Without flow control it cannot work: 475 of 965 characters are lost, and 9,340 of 10,409.
  So the FLOW CONTROL jumpers must be fitted, and the terminal set to RTS/CTS.
- A terminal that sends more than 8 characters after it is told to stop will lose some.
- A line of 83 characters takes 24 thousandths of a second to crunch, and 7 to arrive. So a listing goes in at
  about 3,400 characters a second, and 10K takes 3 seconds.
- A line put at the front of a 10K program takes 130 thousandths of a second, for the two
  copies of everything after it. A line put at the end takes 3.

## Testing

- `tools/ref_basic.py` is a BASIC in Python, written from the manual above and not from the
  machine code.
- `tools/test_basic.py` types the same keys at both and compares every byte that comes back:
  803 written tests, random expressions and small random programs (`--random 500`), and the
  five programs in `banks/languages/basic/programs` (`--programs`). `tools/basic_have.txt` lists what the ROM
  has: tests of anything else are skipped. Three are, all of `SWAP`.
- `tools/compare.py` proves the fast model against the fuse files while BASIC runs: 900,000
  steps, through power-on and three sessions.
- `tools/profile.py basic` says where the steps go, by routine, over the benchmarks and the
  five programs. `tools/same.py --old main basic` types random sessions at this ROM and at
  the ROM of another commit, and compares every byte that comes back: for a change that is
  meant to make BASIC faster or smaller, and nothing else.
