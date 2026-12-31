# BASIC with decimals

ROM bank 2 holds a second BASIC. It is [ROM bank 1's BASIC](basic.md) with numbers that can have a fraction, as
in Microsoft's BASICs of the 1970s: `PRINT 10/4` is `2.5`. At power-on it prints `DECIMAL BASIC`, and then `OK`.

**Everything in [the manual of ROM bank 1's BASIC](basic.md) holds here too, but for what this page says.** Typing,
names, the statements, `LIST`, the errors, the card, `SAVE` and `LOAD` are all the same. A program saved by ROM
bank 1's BASIC loads and runs here, and gives the same answers unless it counts on whole-number division or on
wrapping round.

It does all that ROM bank 1 does, with decimals, and adds `INT`, `^`, `SIN`, `COS`, `TAN`, `ATN`, `LOG`, `EXP`,
`SQR` and `RND` as Microsoft's, `DEF FN`, names with `%`, arrays of more than one dimension and of strings, `DATA`
anywhere in a line, `WHILE` and `WEND`, and `INSTR`. The ROM is full: [what did not fit](#what-did-not-fit).
[Old listings](#old-listings) from the 1970s run as they were printed, if they keep off the disk and `PRINT USING`.

`tools/ref_fbasic.py` is a second version of it, in Python, written from this page. The ROM is held against it:
see [Testing](#pasting-the-card-testing).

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
- A comparison gives -1 for true and 0 for false, as before. It compares the true values: `1/3*3=1` is true.
- A function or a statement that wants a number for a count, a code, a position or a size drops the fraction, as
  `MOD` does: `CHR$(65.7)` is `A`, `LEFT$("ABC",1.9)` is `A`, `DIM A(2.5)` is `DIM A(2)`. Outside -32768 to 32767
  it is error `FC`.
- A line number (`GOTO`, `GOSUB`, `RUN`, `THEN`, `ELSE`), an address (`PEEK`, `POKE`) and the numbers of `PAUSE`
  and `RANDOMIZE` may be 0 to 65535, as in ROM bank 1. So may -32768 to -1, which mean 32768 up, as there.
- A `FOR` loop may count in fractions, `FOR I=0 TO 1 STEP .25`, and past 32767.

The operators, and how strongly they bind, are as in ROM bank 1, with `^` above them all: `2*3^2` is `18`, and
`-2^2` is `-4`.

- `x^y`: if y is whole (or its value is), x is multiplied by itself as often as y says, by squaring, so the answer
  is exact where it can be held: `2^10` is `1024`, `(-2)^3` is `-8`. If y is below 0 it starts from 1/x. Any
  other y is `EXP(y*LOG(x))`, and then x below 0 is error `FC`. `0^0` is `1`, and 0 to a power below 0 is
  error `/0`.

## Writing a number

- Digits, with a `.` anywhere among them, and then perhaps `E`, a sign and digits: `2`, `2.5`, `.5`, `5.`,
  `1E6`, `1.5E-3`. `E` belongs to the number only when digits follow it, with or without a sign. So `1.5E` is
  1.5 next to the variable `E`, and `1.5E+` is error `SN`.
- A number written in a program keeps its text, and `LIST` shows it as it was typed: `0.50` stays `0.50`. Only
  digits alone, from 0 to 65535, are kept as ROM bank 1 keeps them, in three bytes, and listed as their value:
  `00012` lists as `12`.
- `INPUT`, `READ` and `VAL` read a number the same way, after a `-` or a `+`.
- Up to nine digits are kept, and then multiplied or divided by a power of ten, which rounds twice. So most
  numbers are read to the nearest one that can be held, and about one in eight is one bit off. Microsoft's BASICs
  read the same way.

## Printing a number

- Six digits at most, rounded to the nearest. The noughts at the end of a fraction are left out.
- From .01 to 999999 a number is written out: `.01`, `2.5`, `123457`. Outside that it has an exponent:
  `1E+06`, `1.23457E+08`, `9.999E-03`, `1E-10`.
- As in ROM bank 1, a number that is not negative has a space in front, and every number a space after it.
  `STR$` gives the same without the space after.

## Names

- **A name may be of any length,** letters and then letters or digits, **and only its first two characters
  count,** as in Microsoft's: `DELAY`, `DEW` and `DE` are one variable. A keyword cannot be part of a name: `TOTAL` is
  `TO` and `TAL`. `LIST` shows a name as it was typed.

With `%` and `!`:

- **`A%` is a variable of its own,** apart from `A`, and holds a whole number from -32768 to 32767. A number put
  in it loses its fraction, towards 0 (`A%=-2.7` makes it `-2`), and outside that range is error `FC`. `AB%` has
  two letters, as `AB` does.
- **`A%(n)` is an array of them,** apart from `A(n)`, and takes 2 bytes an element where `A(n)` takes 4.
- **`A!` is `A`,** the same variable: Microsoft's mark for a decimal one, which every number here may be.
- **`A#` is error `SN`.** There are no numbers of double length.
- A `FOR` loop's variable cannot have `%`: error `SN`. `DEF FN`'s argument cannot either.

## Arrays

- **An array may have more than one dimension:** `DIM A(8,8)`, `DIM B%(3,4,5)`, `DIM A$(5,3)`. Each counts from 0, so
  `A(8,8)` has 81 elements. There is no limit but the line's length and the room.
- **`A$(n)` is an array of strings,** apart from the string `A$`. Each element holds up to 255 characters.
- An array used before its `DIM` is made with 0 to 10 in each dimension that it is used with.
- Error `BS` is an index outside the array, or another number of indexes than it was made with. Error `DD` is a second
  `DIM`. Error `OM` is no room.

## Functions

As in ROM bank 1, with these changes:

| Function | Gives |
|---|---|
| `ABS(`n`)` | n without its sign. `ABS(-32768)` is `32768` |
| `SGN(`n`)` | -1, 0 or 1, of any number |
| `FRE(`n`)` | How many bytes are free, as a positive number: 39168 with no program |
| `INT(`n`)` | The whole number at n or below it: `INT(2.5)` is `2`, `INT(-2.5)` is `-3` |
| `SQR(`n`)` | The square root, the nearest number to the true one. Error `FC` below 0 |
| `RND(`n`)` | n above 0: the next number from 0 up to 1. 0: the last one again. Below 0: a new start from n (as `RANDOMIZE` n does), and its first number. The numbers are made as in ROM bank 1, and each is x/65536. Error `FC` for n below -32768 |
| `SIN(`n`)`, `COS(`n`)`, `TAN(`n`)` | n in radians. Error `FC` from 51,472 (or -51,472) on: past 8,192 the answer has only some of its bits right |
| `ATN(`n`)` | In radians, from -pi/2 to pi/2 |
| `LOG(`n`)` | The natural logarithm. Error `FC` for 0 or below |
| `EXP(`n`)` | e to the power n. Error `OV` from 88.73 on, and 0 below about -88 |
| `INSTR(`a$`,`b$`)` | The first place in a$ where b$ stands, counting from 1, or 0 if it is nowhere. `INSTR(`n`,`a$`,`b$`)` looks from the n-th character on. An empty b$ is found where the search starts. 0 if n is past a$'s end. Error `FC` if n is not 1 to 255 |

How near they come to the true answer, in the last bit of the number (worst seen, of thousands of random numbers
held against the true value): `SQR` the nearest always; `SIN`, `COS`, `ATN`, `LOG` and `EXP` 1; `TAN` 2.

## `DEF FN`

`DEF FNA(X)=X*X+1` gives the name `FNA` to the expression after the `=`, with `X` as its argument. Then `FNA(3)`
is `10`: while the expression is worked out, `X` is 3, and after it `X` is as it was. The name is as any other:
`FNA`, `FNAB`, `FNA1`. The expression may use other variables and other functions, `FN` ones too.

- One argument, a number, and the answer is a number. The argument's name cannot have `$` or `%`.
- `DEF` notes where the expression is; it is not worked out until `FN` calls it. A `DEF` run again replaces the
  one before. `CLEAR` and `RUN` forget them all.
- `DEF` in a typed line is error `ID`, and `FNA` with no `DEF` before it is error `UF`.
- An error in the expression names the line of the `DEF`.
- A function must not call itself, even through another one.

## `DATA`

`DATA` may stand anywhere in a line, after other statements and before them: `10 DATA 1,2,3:PRINT "HERE"`. Its items
end at a colon, or with the line. A colon in quotes is part of its item: `DATA "A:B",C`. `REM DATA 1` is a remark, not
`DATA`. (In ROM bank 1 the items run on to the end of the line, colons and all.)

`READ` takes a number into a string variable as its text, and `IF` may have more than one statement after
`THEN`, as in ROM bank 1.

## `WHILE` and `WEND`

`WHILE` works out what follows it. If that is not 0, the statements up to `WEND` run, and `WEND` goes back to the
`WHILE`, which works it out again. If it is 0, the program goes on after the `WEND`.

- One may stand inside another. A `WHILE` that is not true finds its own `WEND` along the program's lines, passing any
  `WHILE` and `WEND` between. That is where the `WEND` stands, whatever `GOTO`s there are.
- Error `WE` is a `WHILE` that finds no `WEND`, or a `WEND` with no `WHILE` open.
- A loop may be left with `GOTO`. Going back into its `WHILE` does not count twice.

## What old listings have

These are here because old listings have them: see [Old listings](#old-listings).

| | |
|---|---|
| `GO TO 100` | `GOTO 100`. `LIST` shows it as `GO TO` |
| `+5`, `A=+B` | A plus sign in front does nothing |
| `A=1 'the first` | `'` starts a remark anywhere in a line. It is kept and listed as `:REM THE FIRST` |
| `CLEAR 1000` | `CLEAR`. The number was the room for strings, which is not set apart here. It must be digits |

## Memory

- A program may be 19,200 bytes long, 256 less than in ROM bank 1. A number with a fraction takes 6 bytes and its
  text, where a whole number of digits takes 3.
- **Arrays and strings have all that the program leaves:** 39,168 bytes with no program. (In ROM bank 1 they stop at
  19,968.) `DIM A(9726)` is the largest, or `DIM B%(19453)`.
- An array takes 4 bytes an element, 2 for `%` names, and 4 more. Each dimension after the
  first takes 8 more, or 4 for `%` names.
- A string variable takes 256 bytes once it is used. **An element of a string array takes 4, and then a block for its
  characters** once it has any: 16 bytes for up to 15 characters, 32 for up to 31, 64, 128 or 256. So 100 names of up to
  15 letters take 2,000 bytes, and not 25,600. When an element outgrows its block it gets a larger one, and the old one
  is lost until `CLEAR` or `RUN`: at worst about as many bytes as the one in use. **Nothing ever stops to tidy up,** as
  Microsoft's BASICs do, sometimes for seconds.
- `FRE(0)` counts what is left between the program and the arrays.
- `GOSUB`, `FOR` and `WHILE` share 37 places, one each, where ROM bank 1 has room for about 50 `GOSUB`s or 20 `FOR`s.

## Where it differs from ROM bank 1

- Numbers have fractions, and nothing wraps round. `/` gives the true answer.
- `MOD`, `AND`, `OR`, `XOR` and `NOT` are error `FC` outside -32768 to 32767, where ROM bank 1 takes the low 16
  bits.
- `RND(n)` gives a number from 0 up to 1, as Microsoft's does. A program of ROM bank 1's that wants 1 to n writes
  `INT(RND(1)*n)+1`.
- Numbers keep their text in a listing.
- `DATA`'s items end at a colon that is not in quotes.
- A program has 256 bytes less, and arrays and strings up to twice as much: [Memory](#memory).
- Names may be longer than two characters.

## Where it differs from Microsoft BASIC

Most of [ROM bank 1's list](basic.md#where-it-differs-from-microsoft-basic) holds, but the first three lines: here
numbers have fractions, `/` gives a fraction, and overflow is error `OV`. And:

- Microsoft keeps every number as a decimal one. This BASIC keeps a number whole while it can, which is faster,
  and cannot be seen from a program.
- `MOD` drops a fraction towards 0, and so does a number put in a `%` variable. `XOR` drops it down, as `AND`,
  `OR` and `NOT` do.
- Too big a number for a `%` variable is error `FC`, where Microsoft's is `OV`.
- `'` is listed as `:REM`.
- `CLEAR` takes one number and does nothing with it. Microsoft's `CLEAR 100,200` is error `SN`.
- `INSTR` with one thing in its brackets is error `TM`, where Microsoft's is a syntax error.
- An error in a `DEF FN`'s expression names the `DEF`'s line; Microsoft's names the line that called it.
- A number in a listing is shown as it was typed. Microsoft shows it as it would print it.
- Microsoft's six-digit BASICs print with the same rules: six digits, and an exponent below .01 and from a million.

## Old listings

290 old listings were run on 29 December 2026, from three collections on the web. 98 of the first are here: [the games, and what each is](../banks/languages/float-basic/ahl/README.md).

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

## What did not fit

| | Bytes, about |
|---|---|
| `HEX$` | 60 |
| `&H` | 60 to 80 |
| `SWAP` | 80 to 90 |
| `PRINT USING`, `RENUM`, `DELETE` | Left out from the start |

10 bytes are free. About 25 more could be had by sharing what is written out twice, for nothing.

---

# How it works inside

The source is [`fbasic.asm`](../banks/languages/float-basic/fbasic.asm), with the arithmetic in [`fbmath.asm`](../banks/languages/float-basic/fbmath.asm).
It is [ROM bank 1's](basic.md#how-it-works-inside) source, with each place that touches a number changed. This
part says only what is new.

## Arrays

An array is `DIM`'s sizes and then its elements, in one block that comes off the top of memory. The variable's page
holds the block's address, in two bytes at the letter's place: [the table below](#memory-1).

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

## `WHILE`

`WHILE` puts itself on the stack of `GOSUB` and `FOR` with the address of its own word, and then works out its condition.
`WEND` finds the newest `WHILE` there, takes it off, and runs its statement again, as if it had just been met. So only
`WHILE` knows about conditions, and `WEND` is nearly all `RETURN`'s code. `NXTOK` finds the `WEND` when the
condition is not true: it walks from keyword to keyword over the ends of the lines, and is what `READ` finds `DATA`
with.

## A number

A number is four bytes, `L H X E`. They sit where ROM bank 1 keeps two: `L` and `H` in its two pages, `X` and `E`
in two more.

- **`E` is 0: a whole number.** `H` and `L` are the 16 bits of ROM bank 1, -32768 to 32767, and `X` is 0.
- **`E` is not 0: a decimal number.** It is 0.1mmm... in binary, times 2 to the power `E` - 128. The 24 bits of
  m are `X`, `H`, `L`, high to low. Their first bit is always 1, so it is not kept, and bit 7 of `X` holds the
  sign instead. This is the form of Microsoft's BASICs of 1975 to 1980, in the same order: 1 is `00 00 00 81`,
  2.5 is `00 00 20 82`, -0.5 is `00 00 80 80`.

So 0 has two forms, the whole one and none other: a decimal result of 0 is made whole.

**Whole numbers stay whole while they can.** Most numbers in most programs are whole, and a whole sum takes as few
steps as in ROM bank 1:

- `+` `-` `*` of two whole numbers is done on 16 bits. If the answer does not fit, it is done again as a decimal
  one.
- `/` of two whole numbers that divide exactly gives the whole answer, and otherwise a decimal one.
- The comparisons of two whole numbers are ROM bank 1's.
- A number read from a line, by `INPUT`, `READ` or `VAL`, is made whole if it is a whole number that fits.

**A decimal result stays decimal,** even when it is a whole number: `2.5*2` is the decimal 5. Making every
result whole again would cost steps on every sum, and nothing can see the difference. A comparison, an index or
a `GOTO` treats the decimal 5 as 5.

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

With `B` = 3, the statement took 1,721 steps when this was counted, at step 2 (it takes 1,587 now), where `A=5*7`, two
whole numbers, took 592. Where they went, routine by routine:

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

## Memory

What changes from [ROM bank 1's map](basic.md#memory):

| From | To | What |
|---|---|---|
| `$0B00` | `$2FFF` | The variables' first 37 pages, as in ROM bank 1, and in them each number's `X` and `E` at `$C1` to `$DA`. The stack of `GOSUB`, `FOR` and `WHILE` is at `$9B` to `$C0`, in the first 14 pages |
| `$5500` | `$56FF` | `VX` and `VE`: `X` and `E` of the values on an expression's stack |
| `$5700` | `$57FF` | `TENS`: the powers of ten, 1 to 1E38, four bytes each |
| `$5800` | `$5CFF` | The five tables. `OPJN` and `OPJS` hold, below `$80`, the lines that `GOTO` has found |
| `$5D00` | `$64FF` | Eight pages for strings while they are being made |
| `$6500` | `$AFFF` | The program: 19,200 bytes at most |
| after the program | `$FDFF` | The arrays, the string variables and the string arrays' blocks, growing down from the top to the first whole page after the program |

When a line is typed in, the lines after it wait at `$B000` and up while room is made. Nothing is lost by that: a new line
clears the variables anyway.

What step 3 put in each variable's page (the letter's place is `$41` to `$5A`, as for a number's value):

| Place | First set of pages | Second set |
|---|---|---|
| `$00` to `$19` | `A%`'s low byte | `A%`'s high byte |
| `$7B` to `$94` | `A%(`'s address, low byte | high byte |
| `$9B` to `$B4` | (the stack of `GOSUB`, `FOR` and `WHILE`) | `A$(`'s address, high byte: the low one is 0 |
| `$DB` to `$F4` | `FNA`'s text, low byte of its address | high byte |
| letter less `$20` | | the line of `FNA`'s `DEF`, kept for its errors |

Still free in each page: `$1A` to `$20`, `$3B` to `$40`, `$5B` to `$60`, `$95` to `$9A` and `$F5` to `$FF`, and in
the second set `$B5` to `$C0`.

## Sizes

| What | Bytes |
|---|---|
| Step 2: ROM bank 1's BASIC with decimals, the card's routines, `fbmath.asm`'s sums, reading and printing | 12,735 |
| `INT`, `SQR`, `SIN`, `COS`, `TAN`, `ATN`, `LOG`, `EXP`, their tables, and `^` | 2,534 |
| `RND` as Microsoft's, and `AND` `OR` `XOR` `NOT` rounding down | 8 |
| `DATA` anywhere in a line | 76 |
| `DEF FN`, and `CLEAR` made to clear whole pages | 521 |
| Names with `%` and their arrays, `!` | 270 |
| **Step 3 at first** | **16,144** |
| Arrays of more dimensions | 313 |
| What was written out twice, shared | -690 |
| `DATA` ends at a colon | 104 |
| Arrays of strings | 234 |
| What old listings have, and longer names | 67 |
| `WHILE` and `WEND` | 198 |
| `INSTR`, less what was shared to make room for it | -9 |
| **In all** | **16,374 of 16,384. 10 are free** |

The pieces of code that the assembler may put anywhere (`LOOSE`) fill the gaps between `DISP`'s places, as in
step 2; the 23 are what is left after them.

## Speed

Rugg and Feldman's benchmarks, with `BASIC_ROM=fbasic tools/bench_basic.py`, from `RUN` to `OK`. Seconds at
7.3728 MHz, and other machines' from [`benchmarks.md`](benchmarks.md):

| Benchmark | Steps | This BASIC | ROM bank 1 (whole numbers) | IBM PC | Apple II, Applesoft |
|---|---|---|---|---|---|
| 1 | 285,361 | 0.04 | 0.03 | 1.5 | 1.3 |
| 2 | 1,005,129 | 0.14 | 0.11 | 5.2 | 8.5 |
| 3 | 2,686,537 | 0.36 | 0.27 | 12.1 | 16.0 |
| 4 | 4,785,838 | 0.65 | 0.23 | 12.6 | 17.8 |
| 5 | 5,168,194 | 0.70 | 0.28 | 13.6 | 19.1 |
| 6 | 7,038,627 | 0.95 | 0.51 | 23.5 | 28.6 |
| 7 | 10,623,678 | 1.44 | 0.86 | 37.4 | 44.8 |

Number 7 is 26 times as fast as the IBM PC. 4 to 7 do `K/2*3+4-5` and the like, so half their sums are
decimal, where ROM bank 1 drops the half.

**What arrays, `DATA`, `WHILE` and `INSTR` cost:** numbers 1 to 3 are 0.1 to 1.5 percent slower than before them, and 4 to
7 are 0.3 to 3.8 percent faster. A program that is mostly arrays pays more. The BYTE sieve (Gilbreath, 1981), with
`DIM F%(8191)`, finds 1899 primes in 47,121,698 steps, 6.39 seconds, and that is **5.5 percent slower:** 2.1 because a false
`IF` steps over the rest of its line with the routine that `READ` and `DEF` use too, 1.5 for the look whether an array
is one of strings, 1.0 for more dimensions, and the rest for the room that `INSTR` took.

What a statement takes, with the colon after it, in a `FOR` loop. B, C and D are whole; E is 1.5 and F 2.25. ROM bank
1's were counted at step 2:

| | This BASIC | ROM bank 1 |
|---|---|---|
| `A=1` | 211 | 200 |
| `A=B` | 223 | 200 |
| `A=B+C` | 444 | 340 |
| `A=(B+C)*D` | 906 | 693 |
| `A1=B1+C1` | 704 | 564 |
| `A(3)=B(4)` | 1,038 | 840 |
| `A=5*7` | 586 | 469 |
| `A=1000/8` | 588 | 480 |
| `A=1000/7` | 4,196 | 899 |
| `A$="AB"+"CD"` | 1,077 | 1,011 |
| `A=2.5` | 305 | |
| `A=B*2.5` | 1,587 | |
| `A=E+F` | 827 | |
| `A=E*F` | 1,342 | |
| `A=E/F` | 3,270 | |
| `A=B/7` | 4,028 | |

A whole sum costs 20 to 40 percent more than in ROM bank 1: two more bytes to move, and the look at `E` that
chooses the short way. Step 5 is for that.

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

## Pasting, the card, testing

- `tools/ref_fbasic.py` is this BASIC in Python. It is `tools/ref_basic.py` with the numbers changed, and does
  its sums with `tools/ref_fbmath.py`.
- `tools/test_fbasic.py` types the same keys at both and compares every byte that comes back: ROM bank 1's tests,
  and tests of its own of all that is new here (914 pass in all), random expressions and programs in whole and in decimal
  numbers (`--random 60`), and the programs in `banks/languages/basic/programs` and `banks/languages/float-basic/programs` (`--programs`, 10).
- `tools/paste_basic.py --rom fbasic`: 18 pastes, nothing lost.
- `tools/test_card.py --basic fbasic driver basic keys`: the card pulled out at every moment of a save, programs
  saved and loaded, and keys typed while it saves are kept.
- `tools/test_page.js --fbasic`: the page's ROM bank 2, its menu, and `PRINT 10/4`. It passes.

The programs of its own are in [`banks/languages/float-basic/programs`](../banks/languages/float-basic/programs): `TEMPS` (Fahrenheit and Celsius), `PI`
(three old ways to π), `STATS` (a mean and a standard deviation), `LOAN` (a loan's payments). On the page they are
under **Decimal BASIC programs**, with ROM bank 1's, which run here too, and the 98 games of [`ahl`](../banks/languages/float-basic/ahl/README.md).
