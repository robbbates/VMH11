# Forth

ROM bank 5 holds a Forth: a language in which you make new words out of old ones, until one word is your program. It is the standard of 2012, so that programs from the net run as they are. It has whole numbers of 16 and 32 bits, files and blocks on the SD card, and Tetris.

This page teaches it [from nothing](#forth-from-nothing), says what to do [when something is wrong](#when-something-is-wrong), and has [the card](#the-card) and [every word](#every-word). Then it tells [how it works inside](#how-it-works-inside), down to the bytes, with [the numbers](#the-numbers), and at the end [what is not here](#what-is-not-here) and [what was not tested](#what-was-not-tested).

| | |
|---|---|
| Set the toggles | +4 and +1 on, the rest off, and reset |
| It says | `VMH11 Forth  48672 bytes free` |
| New here? | [Esc](start-pages.md), as the very first key, shows a page that says how to begin, and starts programs by a digit |
| You type | Words with blanks between them, and Enter. It does them, and says ` ok` |
| Numbers | Whole, -32768 to 32767, or 0 to 65535. Sums wrap round. A number with a point at its end has 32 bits: `100000.` |
| Large and small letters | Are the same in a name: `dup` is `DUP` |
| Stop a program | Ctrl-C. Your words are still there |
| Start again | Reset keeps your words. `COLD` forgets them |

## Forth from nothing

For someone who knows [B8Script](https://github.com/robbbates/B8Script) or BASIC. Type what stands before the answer. What comes back is on the same line, and ends with `ok`.

### 1. Numbers wait in a pile

```
2 3 + . 5  ok
```

That is four words with blanks between them. `2` puts a 2 on a pile, the *stack*. `3` puts a 3 on top of it. `+` takes two numbers off and puts their sum there. `.` takes one off and prints it.

So what is to be done comes after what it is done to. It needs no brackets, and no rules for which sign goes first:

```
2 3 4 + * . 14  ok
```

`.S` shows the stack and leaves it alone. The top is on the right, and in `< >` is how many there are:

```
1 2 3 .S <3> 1 2 3  ok
. . . 3 2 1  ok
```

**The blanks count.** A word is whatever stands between two blanks. `2+` is not `2 +`: it is a word of its own, and `2+3` is a word that nobody has made.

### 2. A new word

```
: SQUARE DUP * ;  ok
7 SQUARE . 49  ok
```

`:` starts a new word, and the next thing is its name. `;` ends it. `DUP` puts a second copy of the top number on the stack, and `*` multiplies the two.

That is all there is to making a program. `SQUARE` is now as good as `+`, and the next word can use it:

```
: CUBE DUP SQUARE * ;  ok
3 CUBE . 27  ok
```

In B8Script and BASIC you call a routine by a line or a label and hand things over in variables. Here you say its name, and what it needs is on the stack.

People write beside a word what it takes and what it leaves, in `( )`. Forth skips it, but every list of words is written that way, this one too:

```
: SQUARE ( n -- n2 ) DUP * ;
```

Before the `--` is what has to be there, after it is what is there then. The top is on the right.

### 3. Moving things on the stack

| | | |
|---|---|---|
| `DUP` | `( a -- a a )` | the top once more |
| `DROP` | `( a -- )` | away with it |
| `SWAP` | `( a b -- b a )` | the two change places |
| `OVER` | `( a b -- a b a )` | the second once more, on top |
| `ROT` | `( a b c -- b c a )` | the third comes to the top |

If a word needs more than these, it is doing too much. Make two of it. Good words are one or two lines.

### 4. Doing it again

```
: STAR 42 EMIT ;  ok
: STARS 0 ?DO STAR LOOP ;  ok
5 STARS ***** ok
```

`EMIT` prints the character with that number, and 42 is the star. `10 0 DO ... LOOP` goes from 0 up to 10 **but not 10 itself**: ten times. The end comes first, so that `STARS` can take it from the stack. `?DO` is the same, but does nothing for `0 STARS`. In the loop, `I` is the number it has come to:

```
: COUNT-UP 10 0 DO I . LOOP ;  ok
COUNT-UP 0 1 2 3 4 5 6 7 8 9  ok
```

And until something is so:

```
: COUNTDOWN BEGIN DUP . 1- DUP 0= UNTIL DROP ." Go" ;  ok
3 COUNTDOWN 3 2 1 Go ok
```

`1-` takes one away. `0=` asks whether it is 0, and leaves true or false. `UNTIL` takes that, and goes back to `BEGIN` if it is false. `."` prints up to the next `"`.

**`IF`, `DO` and `BEGIN` work only inside a word.** Outside, they say so.

### 5. This or that

```
: GRADE 90 OVER < IF DROP ." A" ELSE 50 > IF ." B" ELSE ." C" THEN THEN ;  ok
95 GRADE A ok
60 GRADE B ok
```

`IF` takes a number from the stack. If it is not 0, what follows is done, up to `ELSE`. Then it goes on after `THEN`, which is only the end of the `IF`: read it as "and then".

True is -1, all bits on, and false is 0. So `AND`, `OR` and `INVERT` are good for answers as well as for bits.

### 6. A place to keep something

```
VARIABLE SCORE  ok
10 SCORE +! SCORE @ . 10  ok
```

A variable's name puts its *address* on the stack. `@` ("fetch") takes an address and gives what is there. `!` ("store") takes a number and an address, and puts it there. `+!` adds to what is there. A name that is only a number is a `CONSTANT`, and needs no `@`:

```
80 CONSTANT WIDTH  ok
WIDTH 2/ . 40  ok
```

A row of numbers is a name and some room. `HERE` is the next free address, `,` puts a number there, and `ALLOT` only takes room:

```
CREATE PRICES 5 , 12 , 30 ,  ok
PRICES 2 CELLS + @ . 30  ok
CREATE FLAGS 100 ALLOT  ok
```

A *cell* is 16 bits, two bytes, so number 2 is `2 CELLS` further on. `C@` and `C!` are for one byte.

### 7. Words that make words

This is where Forth is unlike the others. `CREATE` makes a word, and `DOES>` says what all the words that are made this way will do:

```
: TABLE CREATE DOES> SWAP CELLS + @ ;  ok
TABLE SQUARES 0 , 1 , 4 , 9 , 16 ,  ok
3 SQUARES . 9  ok
```

`TABLE` is a new kind of thing, beside `VARIABLE` and `CONSTANT`. When `SQUARES` runs, its own address is put on the stack, and then what stands after `DOES>` is done.

So a program in Forth often begins by making the language that it would like to be written in. `ROOMS.FTH` on the card does that for an adventure: thirty lines, and then rooms and things are written down as you would tell them. `MORSE.FTH` is a shorter one to begin with.

And `WARRIOR.FTH` is where to practise: a dungeon of twelve levels, and the only way through is a word that you write.

### 8. A program in a file

Write it with [the editor](editor.md) in ROM bank 26, or on the PC, and name it `NAME.FTH`. Then:

```
INCLUDE NAME.FTH
```

Its lines are read as if you typed them, up to 255 characters each. `\` makes the rest of a line a remark, however long. If a line is wrong it says which.

On [the simulator's page](../simulator/README.md), ROM bank 5's programs are in the list and on the card already. A file from the PC, dropped on the page, goes on the card and is run.

## When something is wrong

It says what, and at which word. In a file it says the line and the file too: `What is it: FOO in BAD.FTH line 3`.

```
: AREA * ;  ok
1 0 /
Division by zero: /
FOO
What is it: FOO
```

Then the stack is empty, and all your words are still there. Only a word that was not finished is gone.

**Look at a word** with `SEE`, at the stack with `.S`, at memory with `DUMP`:

```
: MEAN + 2/ ;  ok
SEE MEAN
33D8 +
33D9 2/
33DA EXIT
```

| It says | Its number for `CATCH` | |
|---|---|---|
| `Stack full` | -3 | 48 cells |
| `Stack empty` | -4 | a word took more than there was |
| `Return stack full` | -5 | a word that calls itself and never ends, most often |
| `Dictionary full` | -8 | |
| `Bad address` | -9 | only if a program says so with `THROW` |
| `Division by zero` | -10 | |
| `What is it` | -13 | no such word, and no number in this `BASE` |
| `Only inside a word` | -14 | `IF`, `DO` and their like, typed at the prompt |
| `In the ROM` | -15 | you can't `FORGET` that |
| `A name is missing` | -16 | |
| `Unfinished IF, DO or CASE` | -22 | |
| `Stopped` | -28 | Ctrl-C |
| `No such block`, `No such file` | -35, -38 | |
| `No card`, `Old card`, `Card failed`, `Not formatted`, `Card full` | -257, -258, -259, -260, -261 | |
| `Too many files open` | -262 | 8 at a time |
| `Another ROM made it` | -263 | `RESTORE` can only read what this same Forth has saved |
| `That file is there already` | -264 | |

### Every word looks before it takes

Too few numbers is the mistake that everybody makes in Forth. So every word looks whether there are as many on the stack as it takes, before it does anything:

```
5 +
Stack empty: +
```

Many Forths leave that out, for the sake of speed. Here it is 7 steps in each word, a millionth of a second. Whole programs, without it and with it:

| | Without | With | Slower by |
|---|---|---|---|
| `SIEVE` | 12.5 s | 13.8 s | 10% |
| `QUEENS` | 2.38 s | 2.78 s | 17% |
| `9 HANOI` | 0.64 s | 0.69 s | 7% |
| `MANDEL` | 11.9 s | 12.3 s | 3% |
| Reading Tetris from the card | 2.32 s | 2.41 s | 4% |

(Both columns are from before [`LMPD`](instruction-set.md#pointing-mar-at-something), and from before `NXD`, which make this ROM some 7% quicker together: `QUEENS` is 2.47 s now, and `9 HANOI` 0.63.)

A few words for files give -4 as their result, and no message, as they do with every other mistake.

**From other mistakes nothing guards you:** `0 $1000 !` stores into the dictionary, `>R` without `R>` sends a word back to the wrong place. That is the bargain of Forth. If it hangs, press Reset. If it is still strange, switch it off and on.

## The card

The files are in Forth's own folder on the card, with names of eight letters and three. [`sd-card.md`](sd-card.md) says how to prepare a card.

| | |
|---|---|
| `DIR` | Forth's files, and how long each is: `.FTH`, `.FS`, `.4TH` and `.FB`, and those that `SAVE` made, which have no ending |
| `INCLUDE NAME.FTH` | Reads it as if you typed it |
| `REQUIRE NAME.FTH` | The same, but not a second time |
| `SAVE NAME` | All the words you have made, as they are in memory. Quick to load again |
| `RESTORE NAME` | Has them back, in place of those that are there now |
| `' WORD AUTOSTART` | before `SAVE`: `RESTORE` then starts that word |
| `START.FTH` | If there is a file with this name, it is read when the machine is switched on |

`SAVE` keeps your words and variables, not what is on the stack. A saved file is good only for the ROM that made it, and any other says so. Keep the text too.

Programs can use files themselves: `OPEN-FILE`, `READ-LINE` and so on are in [the list](#files).

### Blocks

Before Forth had files it had *blocks*: pieces of 1,024 characters with a number, 16 lines of 64. Old programs use them, and they are still a pleasant way to work. They are in the file `BLOCKS.FB`, 0 to 127, or in the one that `USE NAME.FB` names. It is made if it is not there.

```
INCLUDE EDIT.FTH        an editor for blocks, on the whole screen
1 EDIT                  Esc ends it and saves
1 LOAD                  runs what is in block 1
1 LIST                  shows it
```

### What else is on the card

| | |
|---|---|
| `STRINGS.FTH` | `REPLACES`, `SUBSTITUTE` and `UNESCAPE`, from the standard's string words |
| `KEYS.FTH` | Names for the other keys that `EKEY` gives: `K-HOME`, `K-PRIOR` (page up) and so on |
| `ENVIRON.FTH` | The answers to `ENVIRONMENT?`, for programs that ask |
| `GFORTH.FTH` | Words that gforth has and many programs from the net use: `ON`, `OFF`, `BOUNDS`, `RANDOM`, `TIME&DATE` |
| `OLDFORTH.FTH` | What Forth-79 and Forth-83 called otherwise |
| `FIGFORTH.FTH` | For programs written for fig-FORTH, 1978. If it says `0 VARIABLE X`, this is the one |

To run a program that you have found, try it as it is, and then with `INCLUDE GFORTH.FTH` before it. Of fourteen from [a list in Vienna](https://www.complang.tuwien.ac.at/forth/program-links.html), six were read whole and three of them did their work: a block editor, a pentomino solver, a program that counts primes. What stopped the others is in the same readme as below. Too small a return stack stopped three.

The programs, who wrote them and why they may be here are in [their own readme](../banks/languages/forth/programs/README.md).

## Every word

319 of them. In `( )` is what a word finds on the stack and what it leaves, with the top on the right:

| | |
|---|---|
| `n`, `u` | a number: with a sign, or without |
| `d`, `ud` | a number of 32 bits. It takes two places, with the high half on top |
| `x` | anything of 16 bits |
| `flag` | true (-1) or false (0) |
| `char`, `addr` | a character, an address |
| `addr u` | a text: where it is, and how long |
| `xt` | what `'` gives for a word. `EXECUTE` runs it |
| `"name"` | the next word that is typed |
| `ior` | 0 if it went well, or else the number of the mistake |

If the last column says **inside**, the word is for use inside a `:` word.

### The stack

| | | |
|---|---|---|
| `DUP` | `( x -- x x )` | once more |
| `DROP` | `( x -- )` | away |
| `SWAP` | `( a b -- b a )` | |
| `OVER` | `( a b -- a b a )` | |
| `ROT` `-ROT` | `( a b c -- b c a )` `( a b c -- c a b )` | round, and round the other way |
| `NIP` `TUCK` | `( a b -- b )` `( a b -- b a b )` | |
| `?DUP` | `( x -- 0 \| x x )` | `DUP`, but not a 0 |
| `PICK` | `( ... u -- ... x )` | a copy of the one that is `u` deep. `0 PICK` is `DUP` |
| `ROLL` | `( ... u -- ... x )` | brings it up. `1 ROLL` is `SWAP` |
| `2DUP` `2DROP` `2SWAP` `2OVER` `2ROT` | | the same for pairs |
| `DEPTH` | `( -- n )` | how many are there |
| `.S` | `( -- )` | shows them all |

### The other stack

Where words keep their way back. You can put something there for a moment, but inside one word, and inside one turn of a loop, everything must come off again.

| | | |
|---|---|---|
| `>R` `R>` | `( x -- )` `( -- x )` | there, and back. Inside |
| `R@` | `( -- x )` | what is on top there, which stays. Inside |
| `2>R` `2R>` `2R@` | | two at a time. Inside |
| `N>R` `NR>` | `( ... n -- )` `( -- ... n )` | many, and how many. Inside |

### Sums

| | | |
|---|---|---|
| `+` `-` `*` | `( n1 n2 -- n3 )` | |
| `/` `MOD` `/MOD` | `( n1 n2 -- quotient )` `( -- rest )` `( -- rest quotient )` | rounded down: `-7 2 /` is -4, `-7 2 MOD` is 1 |
| `*/` `*/MOD` | `( n1 n2 n3 -- n )` | n1 × n2 / n3, with 32 bits in between: `20000 3 4 */` is 15000. This is how to do without decimals |
| `1+` `1-` `2+` | `( n -- n )` | |
| `2*` `2/` | `( n -- n )` | |
| `NEGATE` `ABS` | `( n -- n )` | |
| `MIN` `MAX` | `( n1 n2 -- n3 )` | |
| `AND` `OR` `XOR` `INVERT` | `( x1 x2 -- x3 )` `( x1 -- x2 )` | bit by bit |
| `LSHIFT` `RSHIFT` | `( x1 u -- x2 )` | `u` bits to the left, or to the right |
| `0` `1` `2` | | are words, for they are used so often |

### Asking

| | | |
|---|---|---|
| `=` `<>` `<` `>` | `( n1 n2 -- flag )` | |
| `U<` `U>` | `( u1 u2 -- flag )` | without a sign, as addresses are |
| `0=` `0<>` `0<` `0>` | `( n -- flag )` | |
| `WITHIN` | `( n low high -- flag )` | low is in, high is not |
| `TRUE` `FALSE` | `( -- flag )` | -1 and 0 |

### 32 bits

Write a number with a point at its end: `100000.`

| | | |
|---|---|---|
| `D+` `D-` `DNEGATE` `DABS` `D2*` `D2/` `DMIN` `DMAX` | | as without the D |
| `D=` `D<` `DU<` `D0=` `D0<` | | |
| `M+` | `( d n -- d )` | |
| `M*` `UM*` | `( n1 n2 -- d )` `( u1 u2 -- ud )` | the whole product |
| `UM/MOD` | `( ud u -- rest quotient )` | without signs |
| `FM/MOD` `SM/REM` | `( d n -- rest quotient )` | rounded down, and rounded towards 0 |
| `M*/` | `( d n1 n2 -- d )` | with 48 bits in between |
| `S>D` `D>S` | `( n -- d )` `( d -- n )` | |

### Memory

| | | |
|---|---|---|
| `@` `!` | `( addr -- x )` `( x addr -- )` | fetch and store, 16 bits |
| `C@` `C!` | | one byte |
| `2@` `2!` | | two cells |
| `+!` | `( n addr -- )` | adds to what is there |
| `VARIABLE` `2VARIABLE` | `( "name" -- )` | a cell, or two. The name gives its address |
| `CONSTANT` `2CONSTANT` | `( x "name" -- )` | the name gives the number |
| `VALUE` `2VALUE` `TO` | `( x "name" -- )` | a number that can be changed: `5 TO SPEED` |
| `CREATE` | `( "name" -- )` | the name gives the address of what comes next |
| `,` `C,` `ALLOT` | `( x -- )` `( char -- )` `( n -- )` | a cell, a byte, `n` bytes of room there |
| `BUFFER:` | `( u "name" -- )` | a name for `u` bytes |
| `HERE` `PAD` `UNUSED` | `( -- addr )` `( -- addr )` `( -- u )` | the next free byte, 128 bytes for scratch, what is free |
| `CELLS` `CELL+` `CHARS` `CHAR+` | | how long `n` cells are, and one further |
| `ALIGN` `ALIGNED` | | do nothing here: a cell may stand anywhere |
| `FILL` `ERASE` `BLANK` | `( addr u char -- )` `( addr u -- )` | with a character, zeros, blanks |
| `MOVE` | `( from to u -- )` | copies, and gets it right if the two overlap |
| `CMOVE` `CMOVE>` | `( from to u -- )` | from the low end up, from the high end down |
| `BEGIN-STRUCTURE` `END-STRUCTURE` `FIELD:` `CFIELD:` `+FIELD` | | names for the parts of a record |

### Which way to go

All inside.

| | |
|---|---|
| `IF ... THEN`, `IF ... ELSE ... THEN` | takes a flag |
| `BEGIN ... UNTIL` | takes a flag, and goes back while it is false |
| `BEGIN ... WHILE ... REPEAT` | `WHILE` takes a flag, and goes on after `REPEAT` when it is false |
| `BEGIN ... AGAIN` | for ever. `EXIT` or Ctrl-C ends it |
| `DO ... LOOP` | `( end start -- )`. The end is not reached |
| `?DO` | does nothing if the two are the same. `DO` would go round 65,536 times |
| `+LOOP` | `( n -- )` takes a step of `n` |
| `I` `J` | `( -- n )` how far this loop is, and the one around it |
| `LEAVE` | out of the loop, now |
| `UNLOOP` | before an `EXIT` out of a loop |
| `CASE ... OF ... ENDOF ... ENDCASE` | `2 OF ... ENDOF` is done if the number was 2 |
| `EXIT` | back from this word |
| `RECURSE` | this word itself |
| `AHEAD` `CS-PICK` `CS-ROLL` | for making words like `IF` of your own |

### Making words

| | | |
|---|---|---|
| `:` `;` | | |
| `:NONAME` | `( -- xt )` | a word without a name |
| `DOES>` | | what the words that `CREATE` makes will do. Inside |
| `IMMEDIATE` | | the newest word is done at once, even inside a `:` word. That is how `IF` works |
| `[` `]` | | for a moment out of a `:` word, and in again |
| `LITERAL` `2LITERAL` `SLITERAL` | | puts a number or a text from the stack into the word. Inside |
| `POSTPONE` | `( "name" -- )` | the next word goes into the word that this one makes. Inside |
| `COMPILE,` `[COMPILE]` | | the same by `xt`, and an old way |
| `'` `[']` | `( "name" -- xt )` | |
| `EXECUTE` | `( xt -- )` | |
| `DEFER` `IS` `ACTION-OF` `DEFER@` `DEFER!` | | a word whose doing is said later: `DEFER HI`, `' X IS HI` |
| `>BODY` | `( xt -- addr )` | what `CREATE` gives |
| `SYNONYM` | `( "new" "old" -- )` | another name |
| `STATE` | `( -- addr )` | not 0 inside a `:` word |
| `MARKER` | `( "name" -- )` | that name forgets itself and all that came after it |
| `FORGET` | `( "name" -- )` | that word and all that came after it |

### Printing

| | | |
|---|---|---|
| `.` `U.` `D.` | `( n -- )` `( u -- )` `( d -- )` | a number and a blank |
| `.R` `U.R` `D.R` | `( n width -- )` | with blanks before it, and none after |
| `?` | `( addr -- )` | what is there |
| `."` `.(` | | up to the next `"`; up to the next `)`, at once |
| `EMIT` `EMIT?` `TYPE` | `( char -- )` `( -- flag )` `( addr u -- )` | |
| `CR` `SPACE` `SPACES` `BL` | | `BL` is the number of the blank, 32 |
| `BASE` `HEX` `DECIMAL` | | what numbers are written in. `$FF`, `%101`, `#10` and `'A'` (or `'A`) are always the same |
| `<#` `#` `#S` `HOLD` `HOLDS` `SIGN` `#>` | | builds the text of a number from its end, out of 32 bits: `1250 0 <# # # 46 HOLD #S #> TYPE` prints 12.50 |
| `PAGE` `AT-XY` | `( -- )` `( column row -- )` | an empty screen, and where to go on. The corner is `0 0` |

### Texts, and what is typed

| | | |
|---|---|---|
| `S"` `S\"` | `( -- addr u )` | a text. The second knows `\n`, `\"` and so on. At the prompt the last two are kept |
| `C"` `COUNT` | `( -- addr )` `( addr -- addr u )` | the old way: the length is the first byte |
| `COMPARE` | `( addr u addr u -- n )` | 0: the same. -1 or 1: which comes first |
| `SEARCH` | `( addr u addr u -- addr u flag )` | is the second in the first? |
| `/STRING` `-TRAILING` | `( addr u n -- addr u )` `( addr u -- addr u )` | without the first `n`, without the blanks at the end |
| `CHAR` `[CHAR]` | `( "x" -- char )` | the number of a character. The second inside |
| `KEY` `KEY?` | `( -- char )` `( -- flag )` | waits for a key; has one been typed? |
| `EKEY` `EKEY?` `EKEY>CHAR` `EKEY>FKEY` | | the same with the arrows: `K-UP` `K-DOWN` `K-LEFT` `K-RIGHT`. **After a lone Esc, a key that comes within 50 milliseconds is taken for a part of it** |
| `ACCEPT` | `( addr u1 -- u2 )` | a line |
| `>NUMBER` | `( ud addr u -- ud addr u )` | text to number, as far as it goes |
| `MS` | `( u -- )` | waits so many milliseconds |
| `TICKS` | `( -- u )` | counts while Forth waits for a key. Good to begin random numbers with. Ours |

### Mistakes

| | | |
|---|---|---|
| `CATCH` | `( xt -- 0 \| n )` | runs a word, and says 0, or the number of what went wrong |
| `THROW` | `( n -- )` | if `n` is not 0: something is wrong. The nearest `CATCH` gets it, or else the prompt |
| `ABORT` `ABORT"` | `( -- )` `( flag -- )` | back to the prompt, and the second says why |
| `QUIT` `BYE` | | to the prompt. There is nowhere else to go, so they are the same |
| `COLD` | | as at power-on: your words are gone. Ours |

### Files

| | | |
|---|---|---|
| `INCLUDE` `REQUIRE` `INCLUDED` `REQUIRED` `INCLUDE-FILE` | `( "name" -- )` `( addr u -- )` `( file -- )` | |
| `DIR` | | ours |
| `OPEN-FILE` `CREATE-FILE` | `( addr u how -- file ior )` | how: `R/O` `W/O` `R/W`. `BIN` changes nothing |
| `CLOSE-FILE` `FLUSH-FILE` | `( file -- ior )` | **what was written is safe only after one of these** |
| `READ-FILE` `WRITE-FILE` | `( addr u file -- u ior )` `( addr u file -- ior )` | |
| `READ-LINE` `WRITE-LINE` | `( addr u file -- u flag ior )` `( addr u file -- ior )` | the flag is false at the end |
| `FILE-POSITION` `REPOSITION-FILE` `FILE-SIZE` `RESIZE-FILE` | | in 32 bits |
| `DELETE-FILE` `RENAME-FILE` `FILE-STATUS` | | |
| `SAVE` `RESTORE` `AUTOSTART` | | [above](#the-card). Ours |

### Blocks

| | | |
|---|---|---|
| `USE` | `( "name" -- )` | the file that they are in. Ours |
| `BLOCK` `BUFFER` | `( u -- addr )` | in memory. The second does not read it first |
| `UPDATE` `SAVE-BUFFERS` `FLUSH` `EMPTY-BUFFERS` | | "I changed it", write what was changed, and forget it, or forget it without writing |
| `LIST` `LOAD` `THRU` | `( u -- )` `( u -- )` `( u1 u2 -- )` | show, run, run several |
| `BLK` `SCR` | `( -- addr )` | the block that is being run, and the one that was listed last |

### Looking around

| | | |
|---|---|---|
| `WORDS` | | every name |
| `SEE` | `( "name" -- )` | what a word is made of |
| `DUMP` | `( addr u -- )` | memory |

### Lists of words

A list of words is a drawer: the same name can be in two of them. Most programs never need this.

| | | |
|---|---|---|
| `WORDLIST` | `( -- wid )` | a new one |
| `FORTH-WORDLIST` | `( -- wid )` | the one that everything is in |
| `GET-ORDER` `SET-ORDER` | | where to look, and in which order |
| `GET-CURRENT` `SET-CURRENT` `DEFINITIONS` | | where new words go |
| `ALSO` `ONLY` `PREVIOUS` `FORTH` `ORDER` | | the older way to say it |
| `SEARCH-WORDLIST` `FIND` `FIND-NAME` | | look for a name |
| `NAME>STRING` `NAME>INTERPRET` `NAME>COMPILE` `TRAVERSE-WORDLIST` | | for words that work on words |

### Reading

What the prompt itself is made of, for programs that read a language of their own.

| | | |
|---|---|---|
| `PARSE-NAME` `PARSE` `WORD` | `( -- addr u )` `( char -- addr u )` `( char -- addr )` | the next name; up to a character; the old way |
| `SOURCE` `SOURCE-ID` `>IN` `REFILL` `SAVE-INPUT` `RESTORE-INPUT` | | what is being read, where from, how far, and the next line |
| `EVALUATE` `INTERPRET` | `( addr u -- )` `( -- )` | does a text as if it were typed; the rest of the line |
| `(` `\` | | remarks |
| `[IF]` `[ELSE]` `[THEN]` `[DEFINED]` `[UNDEFINED]` | | leaves out a part of a file |
| `ENVIRONMENT?` | `( addr u -- 0 \| x -1 )` | says 0 to everything until `ENVIRON.FTH` is in |
| `CODE` `;CODE` | | say that there are none. [Why](#what-is-not-here) |

## How it works inside

The source is in [`banks/languages/forth`](../banks/languages/forth). [`forth.asm`](../banks/languages/forth/forth.asm) has the words in machine code, and [`kernel.fs`](../banks/languages/forth/kernel.fs) has the others, in Forth. If you want to read only one of them, read `kernel.fs`: two in three of the words are written there, in Forth itself.

### A word is a row of bytes

The machine can run code only from the ROM, and a Forth makes words all the time, in RAM. So a word you make can't be machine code. It is a row of bytes that say what to do, and there are two kinds of them:

| | |
|---|---|
| **A basic word is one byte.** | The byte *is* the place of its code in the ROM |
| **A word of your own is three.** | The byte for "call", and the address of that word's row, low half first |

This is `MEAN`, as `DUMP` shows it, and a word that uses it:

```
: MEAN + 2/ ;          33D8:  2B AC 60
: T MEAN . ;           33E0:  20 D8 33  20 4D 15  60
```

`2B` is `+`, `AC` is `2/`, and `60` is `EXIT`, the byte that `;` puts at the end. In `T`, `20` is the call. `D8 33` is `$33D8`, where `MEAN` begins. `.` is in the ROM's own Forth, so it is a call too. (The bytes of the basic words are those of this ROM. Another build may have others, and that is why `RESTORE` asks which ROM made a file.)

### From one word to the next

The machine has an instruction made for this: `DISP`. It takes the byte in RAM that MAR points at, and jumps to the place in the ROM that the byte names: the byte is the low half of the address, and its low five bits are the high half. `2B` is `0010 1011`, the low five bits are `0B`, so the code of `+` is at `$0B2B`. That gives 256 places, 32 bytes apart. The assembler puts each basic word's code on one of them and fills the gaps with pieces that can stand anywhere.

A register pair, **IP**, holds where in RAM we are: at the byte that was read last. So every basic word ends the same way. In the source it is the macro `NEXT`:

```
        NXD IPL         ; one further. MAR = IPL and IPH: the next byte of the row. Go where it says
        LDA IPL+        ; once in 256 bytes IP goes into its next page. Then NXD has no steps left for the jump,
        LMPD            ;   and these two do it
```

[`NXD`](instruction-set.md) moves IP on, points MAR, and does `DISP`'s jump, in one.

Six steps, less than a microsecond. That is all that lies between one word and the next.

### One word followed

`10 20 MEAN` and the machine is about to run `+`. The 20 is the top of the stack, and the 10 is below it.

**The top of the stack is not in the stack.** It is in two registers, `TL` and `TH`, together called T. The others are in page `$FE`, growing up from `$20`. `DSP` is the next free byte there. So now T is 20, and at `$FE20` are the two bytes of what T was before, and then 0 and 10: the high byte first.

`NXD` has read `2B` at `$33D8` and jumped to `$0B2B`:

| | | Steps |
|---|---|---|
| `LDA DSP` | A is `$24`: there are two numbers, T and the 10 | 2 |
| `SUB #$24` | `$24` less the `$24` that two numbers need: nothing is missing | 2 |
| `JC UNDER` | so it does not jump to where `Stack empty` is made | 3 |
| `POP DSP` | DSP goes down by one, and A is the byte there: 10, the low half | 4 |
| `ADDS TL` | A and TL = 10 + 20 = 30, and the carry is kept | 3 |
| `POP DSP` | the high half: 0. `POP` leaves the carry alone, and this is why the high byte was stored first | 4 |
| `ADCS TH` | A and TH = 0 + 0 + the carry | 3 |
| `NXD IPL` | IP is `$33D9`, and so is MAR. The byte there is `AC`: `1010 1100`. Its low five bits are `0C`, and on it goes at `$0CAC` | 6 |

27 steps, 3.7 microseconds. T is 30, and the 10 is gone from the stack because DSP has moved.

At `$0CAC`, `2/` looks for its one number, and shifts T a bit to the right. To keep the sign, it first doubles TH in A: that pushes the sign into the carry, and `SHR A` takes the carry in at the top. TH, then TL. T is 15. `NEXT`: 29 steps.

At `$33DA` is `60`, so on to `$0060`: `EXIT`. The *return stack* is in pages 1 and 2, the low halves in the one and the high halves in the other, so that one register, `RSP`, points at both. `EXIT` takes RSP down by one, takes the two halves into IP, and goes on there. 21 steps. If `T` had called, IP is now `$33E3`, at the `20` that calls `.`.

And the call before all this, in `T`: it takes the address of the row from the two bytes behind it, puts IP + 3 on the return stack, and sets IP to `$33D8`. That is about 52 steps, the dearest thing here. It is why the short words are basic words.

### What else a row can hold

A number is `81` or its like and one byte, or another and two. `-1`, 0, 1 and 2 have a word each. The compiler sees more than one word in two places:

- **A number and then `+`** are one basic word. `FLAGS I + C@` and the like is what programs do all day.
- **A variable's name** goes in as its address, and a constant's as its number. No call.

`IF`, `UNTIL` and `LOOP` are a byte for the jump and then how far. A short jump is a byte, and a long one is two. `DO` keeps its number and its end in registers, and puts those of the loop around it on the return stack. So `LOOP` and `I` are quick.

### The names

A name is in RAM in front of its row, the ROM's words as well:

```
04  01  94 1A  4D 45 41 4E  | 4B CC 60
|   |   |      M  E  A  N     the row
|   |   the word before it, in the same thread
|   which list of words it is in
how long the name is, and three flags: IMMEDIATE, inside only, and "this is a basic word"
```

There are 128 *threads*. The letters of a name are mixed to a number from 0 to 127, and it goes on the thread with that number. So to find a name, or to find that it is none, means looking at two or three words and not at 300. Tetris, 9,112 bytes, is read in 2.4 seconds with the file that it asks for.

The ROM can't be read as data here, only run. So the names and the rows of `kernel.fs` are in the ROM as instructions that store them, and at power-on they go to RAM, from `$1000` up.

### The stack that is watched

The registers are only 16 bytes under the data stack, with 16 bytes of scratch between. A word in a loop that took too much would run down into them, and the machine would run wild. [Every word looks first](#every-word-looks-before-it-takes), so none gets there. In the source it is the macro `NEED`, with the number of cells that the word takes.

(At first only the calls and the turns of a loop looked, and the words that store. That was enough to keep the machine safe, but `5 +` went unnoticed. Now that every word looks, those have nothing left to find, and are gone.)

A mistake is a `THROW`, and its number counts as one on the stack. That matters: `THROW` is made of words that look too, and if the stack were empty then, it would be a mistake in the mistake, and so on for ever.

One time in 16 a call or a jump back looks at the return stack, and whether Ctrl-C was typed.

### Where things are in RAM

| | |
|---|---|
| `$0100`, `$0200` | the return stack, low halves and high halves |
| `$0300` | the kernel's variables, and the threads at `$0400` |
| `$0500` to `$07FF` | the name that is looked for, a file's name, `PAD` at `$0680`, keys that wait |
| `$0800` | the 8 open files, 32 bytes each |
| `$0900` to `$0CFF` | the line that was typed, the line of a file, two texts of `S"` |
| `$0D00`, `$0E00` | where the ROM's own rows are |
| `$1000` | the dictionary. The ROM's words end at `$33A8`, and yours go on up to `$F1EF` |
| `$F1FC` | two blocks |
| `$FA00` | a sector of the card |
| `$FE00` | the 16 registers, scratch, the data stack at `$20` to `$7F`, and the rest of the machine's cells. The serial port is at `$F8` |
| `$FF00` | a page that every store goes through |

## The numbers

At 7.3728 MHz, on the program that plays the machine step by step ([`tools/model.c`](../tools/model.c)). None is from a real board.

### The sieve

BYTE's benchmark, ten times round, 1,899 primes: Jim Gilbreath, "A High-Level Language Benchmark", September 1981, and Jim and Gary Gilbreath, "Eratosthenes Revisited", January 1983. The loops are those of BYTE's own Forth version, and the program is [`SIEVE.FTH`](../banks/languages/forth/programs/SIEVE.FTH).

| This machine | Seconds |
|---|---|
| Machine code | 0.82 |
| **Forth** | **13.0** |
| B8Script | 28.2 |
| UCSD Pascal | 49.8 |
| BASIC | 63.3 |

| Other Forths, from BYTE's two tables | Seconds |
|---|---|
| 68000, 8 MHz (Hemenway) | 27 |
| 6809, 2 MHz (fig-FORTH) | 45 |
| 8088, 5 MHz (Laboratory Microsystems) | 55 |
| Z80 (Timin; fig-FORTH; JKL) | 76; 85; 112 |
| Apple II (Fullforth) | 190 |
| 6502 | 265 |
| 8080 (JKL) | 440 |

BYTE printed what readers sent in, and says that it did not check it.

### What a word takes

In steps, the way to the next word included. 7.4 of them are a microsecond. `python3 tools/forth_words.py 'DUP DROP'` measures any others.

| | | | |
|---|---|---|---|
| `DUP DROP` | 57 | `V @ DROP` | 106 |
| `SWAP` | 48 | `DUP V !` | 160 |
| `OVER DROP` | 75 | `DUP C@ DROP` | 80 |
| `ROT ROT ROT` | 240 | `2DUP < DROP` | 149 |
| `>R R>` | 85 | `DUP IF THEN` | 72 |
| `500 DROP` | 71 | `DUP 77 * DROP` | 350 |
| `500 +` | 31 | `DUP 7 / DROP` | 420 |
| `1+` | 18 | `2DUP 7 */ DROP` | 1,488 |
| `DUP +` | 59 | A call of a word that does nothing | 78 |

### How many cells of the stack in registers

Each was written out in the best way found, for none, one and two, and the assembler counted: `python3 tools/forth_top.py`. The look at the stack is left out here: it is the same 7 steps for each.

| | None | **One** | Two |
|---|---|---|---|
| `DUP` | 22 | **22** | 30 |
| `DROP` | 10 | **18** | 26 |
| `SWAP` | 56 | **41** | 30 |
| `OVER` | 30 | **40** | 46 |
| `+` | 29 | **20** | 28 |
| `@` | 42 | **29** | 29 |
| `!` | 56 | **54** | 62 |
| a number | 28 | **32** | 40 |
| `IF` | 24 | **27** | 35 |
| `OVER +` | 59 | **60** | 74 |
| `DUP @` | 64 | **51** | 59 |

One wins. A second cell saves a fetch where a word uses it, but most words only push it out of the way, and that costs a move each time.

### What made it quicker, and what did not

After it worked, a profile of whole programs (`SIEVE`, `QUEENS`, `MANDEL`, `LIFE`, Tetris and others) said which word follows which.

| | |
|---|---|
| A number and `+` made one word | `QUEENS` 17% quicker, with the next line. It was the commonest pair by far |
| `2DUP`, `2@` and `2!` in machine code, and better | reading a file 8% quicker |
| `*/` in machine code | `MANDEL` took 22 seconds, and takes 12 |

Left alone, for each brings less than 2%:

| | Would bring |
|---|---|
| `+ C@` as one word | 0.9% |
| the call and `EXIT` arranged otherwise | 0.8% |
| a variable and `@` as one word | 0.8% |
| `OVER +`, `0= IF`, `I +` | 0.7%, 0.7%, 0.6% |

**Refused:** a call right before `EXIT` could be a jump, and save the way back. But some programs write `R> DROP` to skip the word that called them, and that would then skip the wrong one.

## What is not here

- **`CODE` words, and an assembler.** Machine code runs only from the ROM: programs and data are apart in this machine, and a word made in RAM can only be data. `CODE` says so. Programs that have such words need them written again in Forth.
- **Numbers with decimals.** There was not enough room left at the end: 476 bytes then, and 578 now. `*/` does what most programs need.
- **`ASSEMBLER` and `EDITOR`,** the standard's old names for lists of words. The editor for blocks is `EDIT.FTH`.
- **`TIME&DATE`.** The machine has no clock. `GFORTH.FTH` has one that gives the first of January 2027, so that programs that ask go on.
- **Memory from `ALLOCATE`, local variables, and the "extended characters"** of Forth 2012.
- `REPLACES`, `SUBSTITUTE`, `UNESCAPE` and most names of keys are on the card and not in the ROM.

What the standard leaves open is chosen thus: cells are 16 bits, characters 8, division rounds down, names may have 31 letters, the stack holds 48 numbers and the return stack 128 before it complains.

## Testing

- `tools/test_forth.py suite` runs [the Forth 2012 test suite](../banks/languages/forth/tests/README.md), John Hayes' and Gerry Jackson's, from the card: the core words and their extensions, 32 bits, `CATCH` and `THROW`, texts, lists of words, tools, files, blocks. All ten parts pass.
- `ours` is for what the suite has not: messages, Ctrl-C, the card, `SAVE` and `RESTORE` with the power off in between, long jumps.
- `leaks` is 126 mistakes that go on emptying the stack, in every kind of loop.
- `few` is every word with too few numbers, 128 words in 258 ways: each says `Stack empty`, and does no harm.
- `programs` runs all thirteen programs. `SIEVE`, `HANOI`, `QUEENS`, `MORSE` and `MANDEL` print the same in gforth.
- `paste` pastes three programs at the full speed of the line, with each of the three line ends: 18 pastes, nothing lost.
- `times`: 1,000 `MS` are 0.9997 seconds.
- `node tools/test_page.js --forth` does it in a browser, on a phone's width too: the menu, Reset, Tetris, Life, the block editor, a file from the PC.

### What was not tested

- **A real board.** Nothing here has run on one.
- **A real terminal's arrows:** the page's are tested. A slow line could take more than 50 milliseconds between Esc and the rest.
- **`OLDFORTH.FTH` and `FIGFORTH.FTH`** with more than a few lines. No old program was carried over with them.
- **A full card, or one pulled out,** while Forth writes to it.
- The four programs by others were played for a while, not to their ends.
