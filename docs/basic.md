# BASIC

ROM bank 1 holds a BASIC. It follows Microsoft's BASICs of the 1970s wherever they have the same command, so
[listings of that time](#old-listings) run as they were printed, if they keep off the disk and `PRINT USING`. 98 games of 1978
[are here](../banks/languages/basic/ahl/README.md). This page is its manual, and then tells
[how it works inside](#how-it-works-inside).

`tools/ref_basic.py` is a second BASIC, in Python, that was written from this page. The ROM is held against it: see [Testing](#testing).

## Typing

At power-on it prints `VMH11 BASIC` and `OK`. Then it waits for a line.

**New here?** [Esc](start-pages.md), as the very first key, shows a page that says how to begin, and starts programs by a digit. The card needs the text `BASIC.TXT` for that.

- What you type is shown. **Backspace** (or Delete) takes back the last character: the
  terminal is sent backspace, space, backspace. **Enter** ends the line, and CR LF is sent.
  A line feed ends the line as Enter does, unless nothing has been typed yet: so text can be
  pasted in with its lines ended by CR, by LF or by both.
  **Ctrl-C** drops the line: CR LF is sent and it waits again. A line holds 250 characters,
  and more are not taken or shown. Other control characters are not taken.
- A line is packed before it is stored or run: spaces go, a keyword takes 1 byte, a number of digits alone 3,
  any other number 6 and its text, a string its length and 2, and any other character 1. The packed line may be 250 bytes long.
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

- A number is whole, or it has a fraction. **A program cannot tell which kind a number is,** and it does not need
  to: `2.5*2` is `5`, and it prints, compares and indexes an array as `5` does.
- A decimal number has about seven digits, and goes from about 2.9E-39 to 1.7E+38, with either sign. Nearer to 0
  than that is 0. Further from it is error `OV`.
- `+`, `-` and `*` give the true answer, rounded to the nearest number that can be held. **Nothing wraps round:**
  `32767+1` is `32768`, and `300*300` is `90000`.
- `/` gives the true answer too: `7/2` is `3.5`, and `1/3` is `.333333`. Dividing by 0 is error `/0`.
- `AND`, `OR`, `XOR` and `NOT` work on whole numbers from -32768 to 32767. A fraction is dropped first, **down**,
  as Microsoft drops it: `7.9 AND 3` is `3`, `-7.5 AND -1` is `-8`, and `NOT 2.5` is `-3`. `MOD` drops it
  **towards 0**: `-7.9 MOD 3` is `-1`. A number outside that range is error `FC`.
- A comparison gives -1 for true and 0 for false, and `IF` takes any number but 0 as true. It compares the true values: `1/3*3=1` is true.
- A function or a statement that wants a number for a count, a code, a position or a size drops the fraction, as
  `MOD` does: `CHR$(65.7)` is `A`, `LEFT$("ABC",1.9)` is `A`, `DIM A(2.5)` is `DIM A(2)`. Outside -32768 to 32767
  it is error `FC`.
- A line number (`GOTO`, `GOSUB`, `RUN`, `THEN`, `ELSE`), an address (`PEEK`, `POKE`) and the numbers of `PAUSE`
  and `RANDOMIZE` may be 0 to 65535. So may -32768 to -1, which mean 32768 up.
- A `FOR` loop may count in fractions, `FOR I=0 TO 1 STEP .25`, and past 32767.

Operators, the strongest first. Those on one row work from left to right.

| | |
|---|---|
| `^` | to the power: `2*3^2` is `18`, and `-2^2` is `-4` |
| `-` in front of something | |
| `*` `/` | |
| `MOD` | what is left over, with the sign of the left side |
| `+` `-` | `+` also joins strings |
| `=` `<>` `<` `>` `<=` `>=` | also compare strings |
| `NOT` | |
| `AND` | |
| `OR` | |
| `XOR` | |

Brackets can be nested about 40 deep. Deeper is not checked.

- `x^y`: if y is whole (or its value is), x is multiplied by itself as often as y says, by squaring, so the answer
  is exact where it can be held: `2^10` is `1024`, `(-2)^3` is `-8`. If y is below 0 it starts from 1/x. Any
  other y is `EXP(y*LOG(x))`, and then x below 0 is error `FC`. `0^0` is `1`, and 0 to a power below 0 is
  error `/0`.

## Writing a number

- Digits, with a `.` anywhere among them, and then perhaps `E`, a sign and digits: `2`, `2.5`, `.5`, `5.`,
  `1E6`, `1.5E-3`. `E` belongs to the number only when digits follow it, with or without a sign. So `1.5E` is
  1.5 next to the variable `E`, and `1.5E+` is error `SN`.
- A number written in a program keeps its text, and `LIST` shows it as it was typed: `0.50` stays `0.50`. Only
  digits alone, from 0 to 65535, are kept in three bytes, and listed as their value:
  `00012` lists as `12`.
- `INPUT`, `READ` and `VAL` read a number the same way, after a `-` or a `+`.
- Up to nine digits are kept, and then multiplied or divided by a power of ten, which rounds twice. So most
  numbers are read to the nearest one that can be held, and about one in eight is one bit off. Microsoft's BASICs
  read the same way.

## Printing a number

- Six digits at most, rounded to the nearest. The noughts at the end of a fraction are left out.
- From .01 to 999999 a number is written out: `.01`, `2.5`, `123457`. Outside that it has an exponent:
  `1E+06`, `1.23457E+08`, `9.999E-03`, `1E-10`.
- A number that is not negative has a space in front, and every number a space after it.
  `STR$` gives the same without the space after.

## Names

- A number variable is a letter, or a letter and then letters and digits. **A name may be of any length, and only its first two
  characters count,** as in Microsoft's: `DELAY`, `DEW` and `DE` are one variable. `LIST` shows a name as it was typed.
- A name cannot hold a keyword: `TOTAL` is `TO` and `TAL`, and `FORM` is `FOR` and `M`. The
  card's four words are keywords too: `SAVE`, `LOAD`, `FILES` and `KILL`.
- A string variable is a name and `$`. An array is a name and `(`. `A`,
  `A$` and `A(` are three different things, and so are `AB`, `AB$` and `AB(`.
- Spaces do not part names: `A B` is the name `AB`.
- Every number variable starts at 0 and every string variable empty.

With `%` and `!`:

- **`A%` is a variable of its own,** apart from `A`, and holds a whole number from -32768 to 32767. A number put
  in it loses its fraction, towards 0 (`A%=-2.7` makes it `-2`), and outside that range is error `FC`. `AB%` has
  two letters, as `AB` does.
- **`A%(n)` is an array of them,** apart from `A(n)`, and takes 2 bytes an element where `A(n)` takes 4.
- **`A!` is `A`,** the same variable: Microsoft's mark for a decimal one, which every number here may be.
- **`A#` is error `SN`.** There are no numbers of double length.
- A `FOR` loop's variable cannot have `%`: error `SN`. `DEF FN`'s argument cannot either.

## Statements

Statements on one line are parted by `:`. Square brackets below mean "may be left out".

### The basics

| Statement | What it does |
|---|---|
| `PRINT` [list] | Prints each thing in the list, then starts a new line (CR LF). `;` between things prints nothing, and `,` moves to the next column that is a multiple of 14, at least one space on. Things may also stand side by side. If the list ends with `;` or `,` no new line is started. A number is printed with a space or a `-` in front, and a space after: `PRINT 5;-6` prints ` 5 -6 ` |
| [`LET`] name `=` expression | Gives a variable its value |
| `GOTO` expression | Carries on at that line. Error `UL` if there is none. `GO TO` is the same |
| `IF` expression `THEN` statements | If the expression is not 0, carries on with the statements, to the end of the line. If it is 0, the rest of the line is skipped. `THEN 100` and `GOTO 100` in place of `THEN` both mean `THEN GOTO 100` |
| `INPUT` [`"prompt";`] name [`,` name ...] | Prints the prompt if there is one, then `? `, and reads a line. The prompt may be any string expression that starts with a string in quotes, and a `,` may follow it in place of the `;`. The line gives a value for each name, with commas between. If it runs out, `?? ` is printed and another line is read. A number may have spaces and a `-` or a `+` in front. If it is not a number, `?REDO` and a new line are printed and the whole statement starts again. An empty answer is 0. What is left over on the line is dropped. Ctrl-C stops the program |
| `END` | Stops the program. Running off its last line does the same |
| `REM` text | Does nothing. It takes the rest of the line. `'` does the same, anywhere in a line: `A=1 'the first` is kept and listed as `A=1:REM THE FIRST` |
| `RUN` [expression] | Clears the variables and runs the program from its first line, or from the line given |
| `LIST` | Shows the program. Ctrl-C stops it |
| `NEW` | Takes the whole program out |
| `CLEAR` [digits] | Sets every variable to 0 or empty, forgets every array and `DEF`, and forgets every `GOSUB`, `FOR` and `WHILE` that is open. Old listings have a number after it, which was the room for strings. Here nothing is done with it |

`RUN`, `LIST`, `NEW`, `CLEAR` and `CONT` are statements like the others and can stand in a program.

### Loops, subroutines and arrays

| Statement | What it does |
|---|---|
| `GOSUB` expression | As `GOTO`, but `RETURN` comes back to the statement after it. 37 of `GOSUB`, `FOR` and `WHILE` together can be open at once, then error `OM` |
| `RETURN` | Error `RG` if no `GOSUB` is open. A `FOR` opened since the `GOSUB` is forgotten |
| `FOR` name `=` a `TO` b [`STEP` c] | Sets the variable to a, and remembers b and c (c is 1 if left out). It may count in fractions: `STEP .25`. The statements up to `NEXT` are always run once. The name must be a plain number variable: `FOR A$`, `FOR A%` and `FOR A(1)` are error `SN`. A `FOR` with the same variable that is still open, back to the last `GOSUB`, is forgotten first, with any opened after it. |
| `NEXT` [name [`,` name ...]] | Adds c to the variable. If it has now passed b (above it if c is 0 or more, below it if c is less than 0), the loop is over. If not, it carries on after the `FOR`. With no name it means the last `FOR` opened. With a name, any `FOR` opened later is forgotten first. Error `NF` if there is no such `FOR` open |
| `WHILE` expression ... `WEND` | [Below](#while-and-wend) |
| `DIM` name`(`n [`,` n ...]`)` [`,` ...] | Makes [an array](#arrays) with elements 0 to n, all 0 or empty. Error `DD` if it is there already, `FC` if n is less than 0, `OM` if there is no room. An array used without `DIM` gets 0 to 10 in each dimension. An element outside the array is error `BS` |
| `STOP` | Stops the program and prints `BREAK IN ` and the line number |
| `CONT` | Carries on after `STOP`, or after Ctrl-C stopped a running program. Error `CN` if neither has happened since the program was last run, changed or ended in an error, or if Ctrl-C came while `INPUT` was waiting |
| `LIST` [a][`-`[b]] | `LIST 100` shows that line, `LIST 100-200` those lines, `LIST -200` up to it, `LIST 100-` from it on |

### `WHILE` and `WEND`

`WHILE` works out what follows it. If that is not 0, the statements up to `WEND` run, and `WEND` goes back to the
`WHILE`, which works it out again. If it is 0, the program goes on after the `WEND`.

- One may stand inside another. A `WHILE` that is not true finds its own `WEND` along the program's lines, passing any
  `WHILE` and `WEND` between. That is where the `WEND` stands, whatever `GOTO`s there are.
- Error `WE` is a `WHILE` that finds no `WEND`, or a `WEND` with no `WHILE` open.
- A loop may be left with `GOTO`. Going back into its `WHILE` does not count twice.

### `DEF FN`

`DEF FNA(X)=X*X+1` gives the name `FNA` to the expression after the `=`, with `X` as its argument. Then `FNA(3)`
is `10`: while the expression is worked out, `X` is 3, and after it `X` is as it was. The name is as any other:
`FNA`, `FNAB`, `FNA1`. The expression may use other variables and other functions, `FN` ones too.

- One argument, a number, and the answer is a number. The argument's name cannot have `$` or `%`.
- `DEF` notes where the expression is; it is not worked out until `FN` calls it. A `DEF` run again replaces the
  one before. `CLEAR` and `RUN` forget them all.
- `DEF` in a typed line is error `ID`, and `FNA` with no `DEF` before it is error `UF`.
- An error in the expression names the line of the `DEF`.
- A function must not call itself, even through another one.

### Arrays

- **An array may have more than one dimension:** `DIM A(8,8)`, `DIM B%(3,4,5)`, `DIM A$(5,3)`. Each counts from 0, so
  `A(8,8)` has 81 elements. There is no limit but the line's length and the room.
- **`A$(n)` is an array of strings,** apart from the string `A$`. Each element holds up to 255 characters.
- An array used before its `DIM` is made with 0 to 10 in each dimension that it is used with.
- Error `BS` is an index outside the array, or another number of indexes than it was made with. Error `DD` is a second
  `DIM`. Error `OM` is no room.

### Strings

| Statement | What it does |
|---|---|
| name`$ =` string | A string holds 0 to 255 characters. Error `LS` if it would be longer |
| `PRINT`, `INPUT` | Both take strings. `INPUT A$` takes the answer up to a comma or the end, without the spaces in front. In quotes, it may hold commas |

Using a string where a number is wanted, or the other way round, is error `TM`.

A string variable takes 256 bytes of memory the first time it is given a value, and keeps
them until `CLEAR`, `RUN` or a change to the program. Arrays come out of the same memory: [Memory](#memory). Error `OM` when it runs out.

The strings that an expression makes on the way to its answer go in five pages of memory,
which are used as a stack. Each function that gives a string takes the next page. A `+` takes
one too, unless its left side was itself made in this expression: then the answer is made on
top of that left side, and every page after it is free again. So a chain of `+` needs a page
or two, however long it is. What does use up pages is going deeper: a function inside a
function, or brackets that open on the right of a `+`, as in `A$+(B$+(C$+D$))`, keep a page
for each level. If a sixth page is wanted it is error `OM`. Each expression starts with all
five free, and so each thing in a `PRINT` list does.

### Data, the screen and memory

| Statement | What it does |
|---|---|
| `IF` ... `THEN` ... `ELSE` statements | The statements after `ELSE` are run when the expression is 0. An `ELSE` belongs to the nearest `IF` before it on the line that has none yet |
| `DATA` values | Does nothing when run. It may stand anywhere in a line: `10 DATA 1,2,3:PRINT "HERE"`. The values have commas between: numbers, or strings with or without quotes. They end at a colon, or with the line. A colon in quotes is part of its value |
| `READ` name [`,` name ...] | Gives each name the next value from the `DATA` lines. Error `OD` if there are no more, `SN` if a number is wanted and the value is not one. A number read into a string is its text |
| `RESTORE` | The next `READ` starts again at the first `DATA` |
| `ON` expression `GOTO` line`,` line ... | Goes to the first line if the expression is 1, the second if 2, and so on. If it is not 1 to 255, or there is no such line in the list, carries on with the next statement. `ON` ... `GOSUB` the same |
| `CLS` | Clears the screen: sends ESC `[2J` ESC `[H` |
| `LOCATE` row`,` column | Moves the cursor: sends ESC `[` row `;` column `H`. Both count from 1. The numbers are sent as they are, as 0 to 65535 |
| `POKE` address`,` value | Puts the low 8 bits of the value in memory. The address is 0 to 65535 |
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
| `ABS(`n`)` | n without its sign |
| `SGN(`n`)` | -1, 0 or 1 |
| `INT(`n`)` | The whole number at n or below it: `INT(2.5)` is `2`, `INT(-2.5)` is `-3` |
| `RND(`n`)` | n above 0: the next number from 0 up to 1. 0: the last one again. Below 0: a new start from n (as `RANDOMIZE` n does), and its first number. Error `FC` for n below -32768. **For a die, `INT(RND(1)*6)+1`** |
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
| `FRE(`n`)` | How many bytes are free between the program and the arrays: 39168 with no program |
| `SQR(`n`)` | The square root, the nearest number to the true one. Error `FC` below 0 |
| `SIN(`n`)`, `COS(`n`)`, `TAN(`n`)` | n in radians. Error `FC` from 51,472 (or -51,472) on: past 8,192 the answer has only some of its bits right |
| `ATN(`n`)` | In radians, from -pi/2 to pi/2 |
| `LOG(`n`)` | The natural logarithm. Error `FC` for 0 or below |
| `EXP(`n`)` | e to the power n. Error `OV` from 88.73 on, and 0 below about -88 |
| `INSTR(`a$`,`b$`)` | The first place in a$ where b$ stands, counting from 1, or 0 if it is nowhere. `INSTR(`n`,`a$`,`b$`)` looks from the n-th character on. An empty b$ is found where the search starts. 0 if n is past a$'s end. Error `FC` if n is not 1 to 255 |
| `STRING$(`n`,`c`)` | n characters with the code c. Error `FC` unless n is 0 to 255. (The ROM takes only a code for c, not a string) |

How near they come to the true answer, in the last bit of the number (worst seen, of thousands of random numbers
held against the true value): `SQR` the nearest always; `SIN`, `COS`, `ATN`, `LOG` and `EXP` 1; `TAN` 2.

`RND` makes its numbers this way, from a 16-bit number x that is 1 at power-on. Each time:
x becomes x XOR (x shifted left 7), then x XOR (x shifted right 9), then x XOR (x shifted
left 8), keeping 16 bits each time. The result is x/65536.

## Listing

`LIST` prints each line as its number, one space, and its text. The text is not kept as it was
typed, so it comes out in one standard form:

- A number of digits alone, up to 65535, is printed as its value: `00012` as `12`. Any other is printed as it was typed.
- A string is printed with both its quotes, even if the closing one was not typed.
- The word keywords are the statements (`PRINT`, `GOTO` and the like) and `THEN` `TO` `STEP`
  `ELSE` `AND` `OR` `XOR` `NOT` `MOD`.
- A word keyword has a space before it, unless there is a space or a `:` there already.
- A word keyword has a space after it, unless a `:` or the end of the line comes next.
- The space after the line number is left out if the line starts with a `:`, so `10 :` lists
  as `10:`.
- Nothing else has spaces. Functions, `<=`, `>=` and `<>` add none of their own.
- After `REM` comes the rest of the line as it was kept: one space, then the text. After `DATA` the same, as far as its colon.

So `10 fori=1to10:?i;:nexti` lists as `10 FOR I=1 TO 10:PRINT I;:NEXT I`, and `30 a=notb`
lists as `30 A= NOT B`. A listing can be typed or pasted back in.

## Stopping, and errors

**Ctrl-C** stops a running program at the end of the statement it is in. It prints
`BREAK IN ` and the line number, or `BREAK` alone if it was a line typed to run at once.

**An error** stops the program and prints `?`, two letters and ` ERROR`, then ` IN ` and the
line number if a program line was running. After either, `OK` is printed.

| | |
|---|---|
| `SN` | Syntax: the line cannot be understood |
| `UL` | Undefined line |
| `/0` | Division by zero |
| `OV` | A number too big to be held |
| `OM` | Out of memory |
| `NF` | `NEXT` without `FOR` |
| `RG` | `RETURN` without `GOSUB` |
| `WE` | `WHILE` without `WEND`, or `WEND` without `WHILE` |
| `UF` | `FN` with no `DEF` before it |
| `ID` | `DEF` in a typed line |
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

## Memory

- A program may be 19,200 bytes long.
- **Arrays and strings have all that the program leaves:** 39,168 bytes with no program. `DIM A(9726)` is the largest, or `DIM B%(19453)`.
- An array takes 4 bytes an element, 2 for `%` names, and 4 more. Each dimension after the
  first takes 8 more, or 4 for `%` names.
- A string variable takes 256 bytes once it is used. **An element of a string array takes 4, and then a block for its
  characters** once it has any: 16 bytes for up to 15 characters, 32 for up to 31, 64, 128 or 256. So 100 names of up to
  15 letters take 2,000 bytes, and not 25,600. When an element outgrows its block it gets a larger one, and the old one
  is lost until `CLEAR` or `RUN`: at worst about as many bytes as the one in use. **Nothing ever stops to tidy up,** as
  Microsoft's BASICs do, sometimes for seconds.
- `FRE(0)` counts what is left between the program and the arrays.

## What is not in the ROM

17 bytes were free when this list was made, and 130 are now, and so these are not in. Their words are not keywords, so their letters are read as names.

| | About how many bytes |
|---|---|
| `HEX$` | 60 |
| `&H` | 60 to 80 |
| `SWAP` | 80 to 90 |
| `DELETE` a`-`b | 130 |
| `RENUM` | 350 |
| `PRINT USING`, files on disk, numbers of double length | Left out from the start |

About 25 bytes more could be had by sharing what is written out twice, for nothing.

## Where it differs from Microsoft BASIC

- `GOTO`, `GOSUB` and `RUN` take an expression, not only a number.
- `MOD` drops a fraction towards 0, and so does a number put in a `%` variable. `AND`, `OR`, `XOR` and `NOT` drop it down.
- Too big a number for a `%` variable is error `FC`, where Microsoft's is `OV`.
- A number in a listing is shown as it was typed, and the rest of a listing is in one standard form. Microsoft shows a number as it would print it.
- There is no `?STRING TOO COMPLEX`. An expression that needs a sixth page for the strings it
  makes is error `OM`.
- A string variable takes a whole page of memory, 256 bytes, and so nothing is ever tidied up.
- `STRING$` takes a code for its character, and not a string.
- `'` is listed as `:REM`.
- `CLEAR` takes one number and does nothing with it. Microsoft's `CLEAR 100,200` is error `SN`.
- `INSTR` with one thing in its brackets is error `TM`, where Microsoft's is a syntax error.
- An error in a `DEF FN`'s expression names the `DEF`'s line; Microsoft's names the line that called it.
- `PAUSE`, `CLS` and `LOCATE` are not in the early Microsoft BASICs.
- `SAVE`, `LOAD`, `FILES` and `KILL` keep programs on an SD card, as plain text, and not on a disk.

Microsoft keeps every number as a decimal one. This BASIC keeps a number whole while it can, which is faster,
and cannot be seen from a program. It prints with the rules of Microsoft's six-digit BASICs.

## Old listings

290 old listings were run on 29 December 2026, from three collections on the web. 98 of the first are here: [the games, and what each is](../banks/languages/basic/ahl/README.md).

| Collection | Listings | What stops them |
|---|---|---|
| David Ahl's *BASIC Computer Games* (1978), in Microsoft BASIC, as typed in for the "coding-horror" project | 104 | One: a later version with `_` in its names |
| His *101 BASIC Computer Games* (1973), adapted for Microsoft's 6502 BASIC. Many are older versions of the same games | 110 | One has `PRINT USING`. Three have a mistake in the listing: `GOTO` with no number, `INPUT` with no variable, a `\` in front of a line number |
| Programs from CP/M disks of about 1980, in the library of the "mbasic" project, less the games above | 76 | **53 want more than this BASIC has: below.** Five of the others are not listings for this kind of BASIC: no line numbers, or none on some lines |

**One small thing stopped many:** `GO TO` with a space, in 21 of the 110 of 1973. After that came names longer than two
letters (`FOR DELAY=1 TO 2000`), `'` for `REM` (22 of the 76), a `+` in front of a number, and `CLEAR 1000`. All
of them are in now, for 67 bytes together.

What the 76 programs from CP/M disks use that is not here. Most use several, so no one thing would let many of them run:

| | Programs |
|---|---|
| Files on disk: `OPEN`, `FIELD`, `PRINT #` | 29 |
| Numbers of double length: `A#` | 15 |
| `DEFINT` and its like | 13 |
| `&H` | 11 |
| `WIDTH` | 10 |
| `PRINT USING` | 9 |
| `LPRINT` | 8 |
| `CALL`, `USR`, `VARPTR`; `\` for whole division; `INP`, `OUT`, `WAIT` | 6 each |
| `ON ERROR`; `TIME$`, `DATE$` | 5 each |
| `INPUT$`; `MID$(`...`)=`; `SYSTEM` | 3 each |
| `HEX$`; `SWAP`; `SPACE$` | 2 each |

`WHILE` is in 4 of them and `INSTR` in 2, and in none of the 214 games.

How it was done: each game was pasted into the ROM and run three to five times with made-up answers to its questions.
Then every statement of it, about 32,000 in all, was typed by itself, to find those that no run had reached. What that does
not show is whether a game *plays* right to its end. The errors that the made-up answers brought (a board of size 0, square 30
of 9) were looked into one by one for the first collection, and Microsoft's BASIC would have stopped there too. For the
second only some were.

---

# How it works inside

The source is [`basic.asm`](../banks/languages/basic/basic.asm), with the arithmetic of decimal numbers in
[`fbmath.asm`](../banks/languages/basic/fbmath.asm), and it is written to be read. Its head has every
cell with what it is for, and the macros. Then comes the code, in an order that is explained there:
what runs most is in front. This part is the map to it.

## Memory inside

| From | To | What |
|---|---|---|
| `$0000` | `$00FF` | Not used |
| `$0100` | `$01FF` | `LBUF`: the line as it was typed |
| `$0200` | `$02FF` | `TBUF`: the line crunched |
| `$0300` | `$03FF` | `KBUF`: keys that have come and not been used yet |
| `$0400` | `$06FF` | The stack of an expression, page beside page: values' `L`, their `H`, and operators. Their `X` and `E` are at `$5500` |
| `$0700` | `$07FF` | `KONS`: the constants of `SIN`, `LOG` and their like |
| `$0800` | `$09FF` | The card: one sector |
| `$0A00` | `$0AFF` | `SCR`: scratch for storing through a pointer. A sector's two bytes of checksum run on into it |
| `$0B00` | `$2FFF` | The variables' first 37 pages. In the first 14 of them, from `$9B` to `$C0`, is the stack of `GOSUB`, `FOR` and `WHILE` |
| `$3000` | `$54FF` | Their second 37 pages |
| `$5500` | `$56FF` | `VX` and `VE`: `X` and `E` of the values on an expression's stack |
| `$5700` | `$57FF` | `TENS`: the powers of ten, 1 to 1E38, four bytes each |
| `$5800` | `$5CFF` | Five tables, a byte for each character, token or operator: `OPTAB`, `OPND`, `STAB`, `OPJN`, `OPJS`. The last two hold, below `$80`, the lines that `GOTO` has found |
| `$5D00` | `$5FFF` | The keywords, and `FORMS`: the formulas of `SIN`, `LOG` and their like |
| `$6000` | `$64FF` | Five pages for strings while they are being made |
| `$6500` | `$AFFF` | The program: 19,200 bytes at most |
| after the program | `$FDFF` | The arrays and the strings, growing down from the top to the first whole page after the program |
| `$FE00` | `$FE0F` | The registers: the sixteen cells that instructions reach in one byte |
| `$FE10` | `$FEBA` | The other cells: pointers, counters, scratch, the routines' ways back, and the card's |
| `$FEBB` | `$FEEF` | The messages |
| `$FEF0` | `$FEF7` | Not RAM: the expansion header |
| `$FEF8` | `$FEFF` | The UART |
| `$FF00` | `$FFFF` | Not used |

When a line is typed in, the lines after it wait at `$B000` and up while room is made. Nothing is lost by that: a new line
clears the variables anyway.

RAM is plentiful, so it is spent wherever it saves steps. The rule in nearly all of it is **a table
with one byte for each thing, and a second table for a second byte.** `LML X,#page` points MAR at
place X of a page in 3 steps, whatever X is. So nothing is ever multiplied or added to find a place.

**A name finds its variable without any searching.** The second character of the name says which page,
and the first says where in it: `A` is at `$41` of the first page, `A1` at `$41` of the page for
names with a 1. The same place 37 pages on has the other half. All that belongs to one name lies in those two pages:

| Place, for the letter A to Z | First set of pages | Second set |
|---|---|---|
| `$00` to `$19` | `A%`'s low byte | `A%`'s high byte |
| `$21` to `$3A` | the page that `A$` lives in | the line of `FNA`'s `DEF`, kept for its errors |
| `$41` to `$5A` | `A`: `L` | `H` |
| `$61` to `$7A` | the address of `A(`, low byte | high byte |
| `$7B` to `$94` | the address of `A%(`, low byte | high byte |
| `$9B` to `$B4` | (the stack of `GOSUB`, `FOR` and `WHILE`) | the address of `A$(`, high byte: the low one is 0 |
| `$C1` to `$DA` | `A`: `X` | `E` |
| `$DB` to `$F4` | where `FNA`'s text is, low byte | high byte |

A string variable has a whole page: the length in the first byte, then up to 255 characters. So a
string never moves, and there is nothing to tidy up.

## The registers

| | Cells | Why |
|---|---|---|
| 0 to 7, which `XOR`, `ADCS` and `STC` can reach too | `TL` `TH` `WL` `WH` `OP` `C` `YL` `D` | The values: T and W are what is added, multiplied and compared, and need `ADCS`. `OP` and `C` are set and tested. `D` is scratch |
| 8 to 15 | `SP` `PND` `FSP` `TPL` `TPH` `XL` `XH` `NS` | The pointers. `TPL` with `TPH`, and `XL` with `XH`, stand side by side for `LDA TPL+`, `LMPA`. `NS` is last because its other half, `NP`, may be a plain cell |

`tools/profile.py` counted how often each cell is used while the benchmarks and some programs
ran, and the busiest are here.

## How a line is kept

A typed line is **crunched** before anything else is done with it:

- Spaces are dropped.
- A keyword becomes one byte, a **token**, from `$80` up. The keywords are in a page of RAM,
  in the order of their tokens, each with `$80` added to its last character. At every place
  in the line the cruncher tries each word in turn, as Microsoft's BASICs do.
- A number of digits alone, up to 65535, becomes the byte 1 and then its two bytes. Any other becomes the byte 2, its four
  bytes, and its text for `LIST`. So a number is read once, when the
  line is typed, and never again while the program runs.
- A string becomes a quote, its length, and its characters. So the evaluator can step over it
  without looking for the closing quote, and a string in the text is already a string value.
- After `REM` the rest goes in as it is, and after `DATA` as far as a colon. A colon in quotes there is stored as the byte 26, so that
  nobody who steps over `DATA` has to count quotes.
- A name is kept as it was typed. The third and later characters are stepped over when the line runs.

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
**fetch**, 8 steps, and it is written out wherever it is wanted often:

| | Steps | |
|---|---|---|
| `NXA TPL` | 6 | TP goes on by one, both halves of it, MAR = TP, and A = the byte there |
| `STA C` | 2 | |

Where a value must come next, `LML A,#>OPND` and `DISP` stand in place of `STA C`: 11 steps from an
operator to the code for the value after it.

`STMT` notes where the statement starts, for `CONT`, and asks the UART whether a key has come. If one
has, it is put in `KBUF`, unless it is Ctrl-C. Then a token goes through the table `STAB`: `LML D,#>STAB`,
`DISP`, 5 steps to any statement. A letter is a `LET`. Every statement ends at `ENDST`,
which wants a `:` or the end of the line. The next line is simply the bytes after this line's 0.

A `LET` to a number with a name of one letter is written out in the loop, for that is what most
statements of most programs are.

## A number

A number is four bytes, `L H X E`.

- **`E` is 0: a whole number.** `H` and `L` are its 16 bits, -32768 to 32767, and `X` is 0.
- **`E` is not 0: a decimal number.** It is 0.1mmm... in binary, times 2 to the power `E` - 128. The 24 bits of
  m are `X`, `H`, `L`, high to low. Their first bit is always 1, so it is not kept, and bit 7 of `X` holds the
  sign instead. This is the form of Microsoft's BASICs of 1975 to 1980, in the same order: 1 is `00 00 00 81`,
  2.5 is `00 00 20 82`, -0.5 is `00 00 80 80`.

0 is always whole: a decimal result of 0 is made so.

**Whole numbers stay whole while they can.** Most numbers in most programs are whole, and a whole sum is much shorter:

- `+` `-` `*` of two whole numbers is done on 16 bits. If the answer does not fit, it is done again as a decimal
  one.
- `/` of two whole numbers that divide exactly gives the whole answer, and otherwise a decimal one.
- The comparisons of two whole numbers compare 16 bits.
- A number read from a line, by `INPUT`, `READ` or `VAL`, is made whole if it is a whole number that fits.

**A decimal result stays decimal,** even when it is a whole number: `2.5*2` is the decimal 5. Making every
result whole again would cost steps on every sum, and nothing can see the difference. A comparison, an index or
a `GOTO` treats the decimal 5 as 5.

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
| Open bracket, an array's, a function's | | `$83` to `$96` | |
| A comma in a function's brackets | | `$97` | `$98` |
| `FN`, and the function's own expression | | `$99` `$9A` | |
| The bottom: nothing waits | | `$9B` | |
| `XOR` | `$9C` | `$A2` | |
| `OR` | `$A3` | `$A9` | |
| `AND` | `$AA` | `$B0` | |
| `NOT` | | `$B1` | |
| `=` `<>` `<` `>` `<=` `>=` | `$B2` to `$B7` | `$B8` to `$BD` | `$BE` to `$C3` |
| `+` `-` | `$C4` `$C5` | `$CA` `$CB` | `$D0` |
| `MOD` | `$D2` | `$D8` | |
| `*` `/` | `$D9` `$DA` | `$DF` `$E0` | |
| A minus sign in front | | `$E1` | |
| `^` | `$E2` | `$E8` | |

`OP` is done if `PND` is not above it. An operator that waits has a higher code than when it is read,
so two of one level are done from left to right. The brackets lie below every operator that can be
read, so nothing makes them be done but their closing one or the end.

**Nobody asks what kind a value is.** A number and a string come from different places and take
different paths. After a number an operator is looked up in `OPJN`, after a string in `OPJS`, and
the kind of its left side is in its code already. So `"A"+1` finds `+` with a string on its left in
the table for numbers, and what stands there is the error `TM`.

- **An open bracket** waits like an operator with nothing on its left. So does a function, with
  its bracket, and so do a minus sign in front, `NOT`, and an array, whose name lies where a left
  side would.
- **A comma** in a function's brackets waits with T on its left. When the bracket closes, all of them
  are done together, from the last back to the first. The things in the brackets are then on
  the stack one after another, and a count says how many there are.
- **Strings.** A string value is the address of its length byte. A string that is made, by `+` or by a function, goes in
  the next of five pages kept for that. The pages are a stack. `EVAL` starts with it empty. A
  string made later is in a later page, and whatever uses a string has finished with everything
  made after it. So when the left side of a `+` is in one of the five pages, the right side
  is put after it in that same page, and every page after it is free again. A sixth page is error `OM`.

## The sums

Each decimal sum unpacks its two numbers into `FA` and `FB`: a sign, an exponent and three bytes, the hidden bit
put back. A whole number is unpacked by shifting it up until its top bit is 1. Then:

- `+` and `-` line the smaller number up under the larger, by its exponent, and add or subtract.
- `*` adds `FA` in for each 1 bit of `FB`, shifting as it goes: 24 rounds, but a byte of `FB` that is 0 is
  passed over in one go.
- `/` subtracts `FB` from `FA` or not, one bit of the answer at a time: 32 bits, the 24 and a guard byte.

Every result is packed by `FPACK`: it is moved up until its top bit is 1, and **rounded to the nearest**, with a
tie going to the even one. For that a sum keeps a guard byte below its 24 bits, and a bit that says whether
anything at all was lost below that.

Reading a number (`FREAD`) gathers its digits as one whole number, as long as it fits in 32 bits, and then
multiplies or divides by a power of ten from a table of 39 (`TENS`, 1 to 1E38, made at power-on). Only the first
nine digits go in, for nine fit in 32 bits. Printing one
(`NUMTXT`) finds its power of ten, scales it into 100000 to 999999, and takes the six digits.

`tools/test_fbmath.py` holds each routine against `tools/ref_fbmath.py`, which does the same sums with exact
fractions: every sum of 186,100 pairs right; 90,169 numbers printed as the reference prints them, and 1.95% of
them not the true value to six digits (the last digit one off); 75,038 read as the reference reads them, of which
61,002 are the nearest, 9,146 one bit off and 36 more; 30,000 printed and read again, all the same.

## `A=B*2.5`, step by step

`10 A=B*2.5` is kept as 17 bytes:

```
17           its length
10 0         its number
'A' '='      a name and an operator are kept as their characters
'B' '*'
2            FLTTOK: a number with a fraction
0 0 32 130   its four bytes, L H X E: 2.5
3 '2' '.' '5'  its text, for LIST
0            the end of the line
```

`2.5` is read once, when the line is typed. When the line runs, the four bytes are taken as they are, and the
text is stepped over.

With `B` = 3, the statement took 1,721 steps when this was counted (it takes 1,488 now), where `A=5*7`, two
whole numbers, took 586. Where they went, routine by routine:

| Routine | Steps | What it does |
|---|---|---|
| `FPR1` | 707 | The 24 rounds of the multiplication. 2.5's two low bytes are 0, so only 8 rounds are done |
| `UNPW` | 224 | Unpacks `B`, a whole 3: shifted up a bit at a time until its top bit is 1 |
| `FPK1`, `FPACK` | 125 | Packs the answer: moves it up, rounds it |
| `FPROD`, `FMUL` | 83 | The exponents and the signs |
| `UNPT` | 42 | Unpacks 2.5, which is already in the form |
| `O_MUL` | 42 | Sees that one side is decimal, and goes to `FMUL` |
| `LET`, `ST_LET`, `STMT`, `ENDST` | 128 | The statement, and on to the next |
| `ADV`, `CR_K1` | 108 | Steps through the text |
| `EV_VAR` | 69 | Finds `B` |
| `EV_FLT` | 58 | Takes the four bytes of 2.5, and steps over its text |
| `EV_PUSH`, `EV_PSH1`, `EVAL`, `EV_NUM`, `EV_DO`, `EV_END`, `DONEN`, `MUL1` | 127 | The expression's stack |

## `GOSUB`, `FOR` and `WHILE`

All three keep what they need on one stack: fourteen bytes for each that is open, and each of the fourteen in a page of its own.
So `NEXT` reads the step and the limit from where they lie, and copies nothing. One of them is the
byte by which `DISP` finds the right `NEXT`. There is a quick one for a whole number with a name of one letter and a step
up, and others for the rest. A `GOSUB`'s says `?NF ERROR`. There is room for 37, and then comes error `OM`.

`WHILE` goes on that stack with the address of its own word, and then works out its condition.
`WEND` finds the newest `WHILE` there, takes it off, and runs its statement again, as if it had just been met. So only
`WHILE` knows about conditions, and `WEND` is nearly all `RETURN`'s code. `NXTOK` finds the `WEND` when the
condition is not true: it walks from keyword to keyword over the ends of the lines, and is what `READ` finds `DATA`
with.

**`GOTO` remembers where it found its line.** To look from the top of the program takes 55 steps for each line on
the way. So the addresses of 128 lines are kept, each in a place chosen by the low seven bits of
its number. Two lines can share a place, so the number of the line that is found there is looked at. `CLEAR` empties them, and so do `RUN`, `NEW`,
`LOAD` and any change to the program. No address there outlives its line.

## Arrays inside

An array is `DIM`'s sizes and then its elements, in one block that comes off the top of memory. The variable's page
holds the block's address, in two bytes at the letter's place: [the table above](#memory-inside).

- **More dimensions.** The index into the block is worked out from the last dimension to the first: index = index times
  the size of this one, and its own number. Each number is held against its size, which is why the sizes are kept.
- **Arrays of strings** had no two free runs of 26 bytes left in the variables' pages for their addresses, only one. So
  such an array **starts at a page boundary:** the low half of its address is always 0, and only the high half is kept.
  That loses up to 255 bytes an array.
- **An element of a string array** is four bytes: the address of its block, how many characters that holds (15, 31, 63,
  127 or 255), and one unused. `STORES` puts a string there: if it fits in the block it is copied over the old one, and if
  not a larger block is taken. A block starts at a multiple of its own size, so it never crosses a page.
- **There is no collector of old strings, so it has nothing to know about arrays.** Microsoft's BASICs put every new string
  at the end of the last, and tidy up when the room is gone: their collector must find every string there is, in
  arrays too. Here a string has a place of its own and stays in it.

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
- **`*` of whole numbers stops when it can.** T's bits are gone through from the lowest, and it is over when none are left. So
  the side that is below 256 is made T, and if T is below 0 both signs are turned over.
- **Printing a whole number** counts how often 10,000, 1,000 and 100 go into it, and 10, and does not divide.
- **`READ` is `INPUT`.** The `DATA` line's text is copied to where a typed line would be, and
  `INPUT`'s code takes the values from it. So both read a value by the same rules.
- **`LINE INPUT` is `INPUT`** with a message of no characters in place of `? `, and a mark
  that makes a string take the whole line.
- **A string variable with no page yet** is a 0 where its page would be noted. That 0 is itself a
  string with no characters, so its own address is the value.
- **Signed numbers are compared as unsigned ones** after the top bit of each is turned over.
- **An array is made by filling 64 bytes in a row,** for MAR counts up by itself.
- **A pasted listing is stored fast** because the variables are not cleared again for each
  line: a cell remembers whether anything has run since they were last cleared.
- **A jump within a page is a step quicker.** So what is jumped to from everywhere, as `EV_PUSH`, `DONEN` and
  the way to error `TM`, stands in several pages, and the assembler takes the near one (`TWINS`).
- **`PAUSE`'s loop was set by measuring:** it takes 7,373 steps for each thousandth of a second.

## Sizes

BASIC is 16,254 of the 16,384 bytes in its ROM bank, and 130 are free. What the larger parts took when they went in:

| What | Bytes, about |
|---|---|
| The language with `+` `-` `*` `/`, the card's routines, the decimal sums, reading and printing | 12,700 |
| `INT`, `SQR`, `SIN`, `COS`, `TAN`, `ATN`, `LOG`, `EXP`, their tables, and `^` | 2,500 |
| `DEF FN` | 500 |
| Arrays of more dimensions | 300 |
| Names with `%` and their arrays, `!` | 300 |
| Arrays of strings | 230 |
| `WHILE` and `WEND` | 200 |
| `DATA` anywhere in a line, and its end at a colon | 180 |
| What old listings have, and longer names | 70 |
| The page at the start | 227 |

Then what was written out twice was shared, and that is how it all fits.

`DISP` reaches only the lower 8K, and its places stand 32 bytes apart. The pieces of code that the assembler may put anywhere (`LOOSE`) fill the gaps between them.

## Speed

Rugg and Feldman's benchmarks, with `tools/bench_basic.py`, from `RUN` to `OK`. Seconds at
7.3728 MHz, and other machines' from [`benchmarks.md`](benchmarks.md):

| Benchmark | Steps | This BASIC | IBM PC | Apple II, Applesoft |
|---|---|---|---|---|
| 1 | 271,398 | 0.04 | 1.5 | 1.3 |
| 2 | 921,192 | 0.12 | 5.2 | 8.5 |
| 3 | 2,549,608 | 0.35 | 12.1 | 16.0 |
| 4 | 4,586,401 | 0.62 | 12.6 | 17.8 |
| 5 | 4,930,757 | 0.67 | 13.6 | 19.1 |
| 6 | 6,690,143 | 0.91 | 23.5 | 28.6 |
| 7 | 10,120,194 | 1.37 | 37.4 | 44.8 |
| [`SIEVE.BAS`](../banks/languages/basic/programs/SIEVE.BAS), BYTE's ten turns | 466,936,016 | 63.3 | 1,950 | 2,806 |
| [`MANDEL.BAS`](../banks/languages/basic/programs/MANDEL.BAS), the Mandelbrot set | 215,610,158 | 29.2 | | |

Number 7 is 27 times as fast as the IBM PC, and the sieve 31 times. The Mandelbrot set is nearly all decimal arithmetic, and is ten
times as fast as [on a Z80 at 4 MHz](benchmarks.md#the-mandelbrot-set-in-basic).

What a statement takes, with the colon after it, in a `FOR` loop. B, C and D are whole; E is 1.5 and F 2.25:

| | Steps |
|---|---|
| `A=1` | 184 |
| `A=B` | 205 |
| `A=B+C` | 417 |
| `A=(B+C)*D` | 859 |
| `A1=B1+C1` | 654 |
| `A(3)=B(4)` | 948 |
| `A=5*7` | 539 |
| `A=1000/8` | 544 |
| `A=1000/7` | 4,136 |
| `A$="AB"+"CD"` | 965 |
| `A=2.5` | 207 |
| `A=B*2.5` | 1,479 |
| `A=E+F` | 800 |
| `A=E*F` | 1,314 |
| `A=E/F` | 3,215 |
| `A=B/7` | 3,977 |

A sum of whole numbers takes half as long as one of decimals, and a division that comes out even a seventh of one that does not.

## What the instruction set lacked

The instruction set was not changed. These are what cost the most:

- **A shift of a byte in RAM.** Only A shifts, so each byte of a longer number is `LDA`, `SHR A` (or `ADD A`,
  `ADC A`), `STA`: three instructions where one would do. `fbmath.asm` does this in 61 places. The
  multiplication shifts six bytes for every bit: 18 instructions of its loop of 24 to 33, and that loop is 41
  percent of `A=B*2.5`. Unpacking a whole number shifts it a bit at a time too.
- **Multiplying.** There is no multiply, even of a byte by a byte, so it is shift and add, a bit at a time. A
  byte-by-byte multiply would make the 24 rounds 9 products.
- **`DISP` reaches only the lower 8K.** Every place it jumps to has to stand there, 32 bytes apart. Filling the
  1,444 bytes between them with `LOOSE` pieces costs 173 bytes of longer jumps, and about 1 percent of the speed.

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

## Testing

- `tools/ref_basic.py` is a BASIC in Python, written from the manual above and not from the
  machine code. Its sums are `tools/ref_fbmath.py`'s, which are done with exact fractions.
- `tools/test_basic.py` types the same keys at both and compares every byte that comes back:
  914 written tests, random expressions and small random programs, in whole and in decimal numbers (`--random 60`), and the
  programs in `banks/languages/basic/programs` (`--programs`).
- `tools/test_fbmath.py` holds the routines of `fbmath.asm`, one by one.
- `tools/test_card.py basic both keys`: the card pulled out at moments of a save, programs saved and loaded, and keys typed while it saves are kept.
- `tools/compare.py` proves the fast model against the fuse files while BASIC runs.
- `tools/profile.py basic` says where the steps go, by routine, over the benchmarks and the
  programs. `tools/same.py --old main basic` types random sessions at this ROM and at
  the ROM of another commit, and compares every byte that comes back: for a change that is
  meant to make BASIC faster or smaller, and nothing else.
- `tools/test_page.js --basic`: the page's ROM bank 1 and its menu.

The programs of its own are in [`banks/languages/basic/programs`](../banks/languages/basic/programs), and the 98 games of 1978 in
[`banks/languages/basic/ahl`](../banks/languages/basic/ahl/README.md).
