# Lisp

ROM bank 4 holds a Lisp: a language in which a program is a list, and a list is the one thing
it has for keeping anything. It has whole numbers of 16 bits, functions that remember the
variables around them, a collector that finds the memory a program no longer uses, and files on
the SD card.

This page teaches it [from nothing](#lisp-from-nothing), lists [every name](#every-name), and then
tells [how it works inside](#how-it-works-inside), down to the bytes. The
[numbers](#the-numbers) are at the end.

| | |
|---|---|
| Set the toggles | +4 on, the rest off, and reset |
| It says | `VMH11 Lisp`, and then `> ` |
| New here? | [Esc](start-pages.md), as the very first key, shows a page that says how to begin, and starts programs by a digit |
| You type | An expression, and Enter. It says what the expression comes to |
| Numbers | Whole, -32768 to 32767, as in [B8Script](https://github.com/robbbates/B8Script) and BASIC. Sums wrap round |
| Memory | 9,216 cells. A program never frees any: the collector finds the ones that are free |
| Files | `(save "NAME")`, `(load "NAME")`, `(files)`, `(delete "NAME")`: text, in `NAME.LSP` |
| Stop a program | Ctrl-C |

## Lisp from nothing

Ten steps for someone who knows B8Script or BASIC. Type what follows each `>`. What comes back
is shown under it.

### 1. A sum is a list

In BASIC a sum is `2 + 3`. Here everything that is to be worked out is written the same way:
an opening bracket, what to do, what to do it to, a closing bracket.

```
> (+ 2 3)
5
> (* 4 5)
20
> (* (+ 1 2) 4)
12
> (- 10 (/ 9 2))
6
```

There are no rules for which sign goes first, because the brackets say it all. `/` gives a whole
number.

### 2. A name for a value

`define` gives a name a value, as `LET` does. A name by itself comes to its value.

```
> (define width 80)
width
> (* width 24)
1920
> (define cells (* width 24))
cells
> cells
1920
```

### 3. A list that is not a sum

Lisp works out whatever it is given. To hand it a word or a list as a thing, and not as something
to work out, put a `'` in front. That is called quoting it.

```
> 'apple
apple
> '(milk (two eggs) bread)
(milk (two eggs) bread)
> apple
?apple has no value
> (1 2 3)
?1 is not a function
```

Without the quote, `apple` is a name whose value is asked for, and `(1 2 3)` is a call of the
function 1. A word like `apple` is called a symbol. A list can hold symbols, numbers and other lists.

### 4. Three things to do with a list

`car` is the first thing of a list. `cdr` (say "could-er") is the list without its first thing.
`cons` puts a thing on the front. The names are nearly seventy years old, and came from the machine that
Lisp was first written for.

```
> (define shop '(milk eggs bread))
shop
> (car shop)
milk
> (cdr shop)
(eggs bread)
> (car (cdr shop))
eggs
> (cons 'tea shop)
(tea milk eggs bread)
> shop
(milk eggs bread)
> (cdr '(bread))
nil
```

`cons` made a new list. It did not change `shop`. The list with nothing in it is `nil`, and it can
also be written `()`.

### 5. Yes and no

A question comes to `t` for yes, or to `nil` for no. `if` takes a question and two things, and
works out only one of them. Anything that is not `nil` counts as yes.

```
> (< 2 3)
t
> (> 2 3)
nil
> (= width 80)
t
> (eq 'tea 'tea)
t
> (null shop)
nil
> (null '())
t
> (atom 'tea)
t
> (atom shop)
nil
> (if (< width 100) 'narrow 'wide)
narrow
```

`null` asks whether a list is empty. `atom` asks whether a thing is something other than a list
with something in it.

### 6. Your own functions

A function is a named piece of work with gaps in it, like a B8Script word that says what it
takes. `(define (square n) ...)` makes one called `square`, with one gap called `n`.

```
> (define (square n) (* n n))
square
> (square 12)
144
> (square (square 3))
81
> (define (second l) (car (cdr l)))
second
> (second shop)
eggs
> (pp square)
(define (square n) (* n n))
square
```

`pp` shows a definition again, as it could be typed.

### 7. A function that calls itself

Lisp has no `FOR` and no `GOTO`. To go through a list, a function does one step and then calls
itself for the rest. Every such function has a way out for the list that is empty.

```
> (define (count l)
1>   (if (null l)
2>       0
2>       (+ 1 (count (cdr l)))))
count
> (count shop)
3
> (define (total l) (if (null l) 0 (+ (car l) (total (cdr l)))))
total
> (total '(1 2 3 4))
10
```

A definition can run over several lines. While brackets are still open, the prompt has their
number in front of it.

### 8. A function is a value too

A function can be handed to another function, as a number can. `mapcar` takes a function and a
list, and gives the list of what the function makes of each thing. `lambda` makes a function
that has no name.

```
> (mapcar square '(1 2 3))
(1 4 9)
> (mapcar (lambda (n) (+ n 100)) '(1 2 3))
(101 102 103)
> (define (adder n) (lambda (x) (+ x n)))
adder
> (define add5 (adder 5))
add5
> (add5 10)
15
> add5
(closure (x) (+ x n))
```

`add5` remembers that `n` was 5 when it was made, though `adder` finished long ago. A function
together with the variables it remembers is called a closure, and that is the word Lisp prints.

### 9. More ways to choose, and to say things

`cond` is `if` with as many questions as you like: the first that is not `nil` wins. `let` gives
names to values for a moment. `setq` changes a value that a name has. `princ` prints a thing, and
`terpri` ends the line.

```
> (define (size n)
1>   (cond ((< n 10) 'small)
2>         ((< n 100) 'middling)
2>         (t 'big)))
size
> (size 70)
middling
> (let ((a 3) (b 4)) (+ (* a a) (* b b)))
25
> (or (null shop) (car shop))
milk
> (define n 0)
n
> (setq n (+ n 1))
1
> (progn (princ "The answer is ") (princ (* 6 7)) (terpri))
The answer is 42
nil
```

The `nil` after the last line is what `terpri` comes to: the prompt always shows what the
whole expression came to.

### 10. A program is a list

This is the step that only Lisp has. A sum was written as a list. So a program can hold a sum,
take it apart, build another, and work it out with `eval`.

```
> (define sum '(+ 1 2))
sum
> (car sum)
+
> (eval sum)
3
> (eval (cons '* (cdr sum)))
2
> (define (twice f) (list 'progn f f))
twice
> (twice '(print 'hello))
(progn (print 'hello) (print 'hello))
> (eval (twice '(print 'hello)))
hello
hello
hello
```

(The third `hello` is what the expression came to.) Because of this, Lisp can be written in
Lisp, in about a page. [`EVAL.LSP`](../banks/languages/lisp/programs/EVAL.LSP) is that page: read it
next. Then `(save "MINE")` keeps what you have defined on the card, and `(load "MINE")` brings it back.

**What next?** Eleven programs to read and run are in [`programs`](../banks/languages/lisp/programs/README.md): a small adventure, a game that learns, a problem solver of 1957, and a Prolog.

## Every name

### What you type

- A line can be 252 characters long. More are not taken. Backspace or Delete takes back the last
  one. Enter ends the line.
- Brackets can run over as many lines as you like. While some are open, the prompt shows how many:
  `2> `.
- `;` starts a comment, which runs to the end of the line.
- Capitals and small letters are different. Every name in the ROM is in small letters.
- A name is any run of characters with no space or bracket in it, up to 254 of them: `x`,
  `long-name`, `+`, `a2`. If it is all digits, with or without a `-` in front, it is a number.
- `"..."` is a string: a piece of text to print. It can hold anything but a `"`.
- `'x` means `(quote x)`.
- **Ctrl-C** stops whatever is running, and says `?stopped`. Everything defined is still there.
- Keys pressed while a program runs are kept, up to 255 of them, for the next line or for `key`.

### The special forms

A special form does not work out everything it is given, which is why it cannot be a function.

| Name | Example | What it comes to |
|---|---|---|
| `quote` | `(quote (a b))`, or `'(a b)` | The thing itself, not worked out: `(a b)` |
| `if` | `(if (< 1 2) 'yes 'no)` | If the first comes to anything but `nil`, the second. If not, the third, or `nil` if there is none: `yes` |
| `lambda` | `(lambda (x) (* x x))` | A function. `(x)` are its parameters, and the rest is its body: any number of expressions, of which the last is its value. It remembers the variables around it |
| `define` | `(define n 5)` | Gives the name a value, for everything: `n`. It comes to the name |
| | `(define (sq x) (* x x))` | The same as `(define sq (lambda (x) (* x x)))` |
| `setq` | `(setq n (+ n 1))` | Changes the value of a variable, the innermost one of that name: `6`. With no such variable, it makes one as `define` does |
| `cond` | `(cond ((< n 0) 'minus) ((= n 0) 'zero) (t 'plus))` | Each clause is a question and some expressions. The first clause whose question is not `nil` has its expressions worked out, and the last is the value. A clause with only a question comes to the question's value. No clause: `nil` |
| `let` | `(let ((a 1) (b 2)) (+ a b))` | New variables for the expressions that follow: `3`. Every value is worked out before any of the names is there |
| `and` | `(and (< 1 2) (< 2 3))` | Works them out from the left, and stops at the first that is `nil`. If none is: the last one's value. `(and)` is `t` |
| `or` | `(or nil 5 6)` | Stops at the first that is not `nil`, and comes to it: `5`. `(or)` is `nil` |
| `progn` | `(progn (princ "x") 5)` | Works them all out, and comes to the last: `5` |
| `macro` | `(define when (macro (c . body) (list 'if c (cons 'progn body))))` | As `lambda`, but what it makes is called with its arguments as they are written, not worked out, and what it comes to is then worked out in its place. `(when (< 1 2) 'a 'b)` becomes `(if (< 1 2) (progn 'a 'b))`: `b` |
| `pp` | `(pp sq)` | Prints the name's definition as it could be typed, on several lines if it is long. It comes to the name |

Parameters: `(lambda (a b) ...)` takes two. `(lambda (a . rest) ...)` takes one or more, and
`rest` is the list of the others. `(lambda all ...)` takes any number, as one list. A parameter
that is given no argument is `nil`, and an argument too many is dropped.

### The built-in functions

A function has all its arguments worked out first, from the left.

| Name | Example | What it comes to |
|---|---|---|
| `cons` | `(cons 1 '(2 3))` | A new list: the first thing, in front of the second: `(1 2 3)`. `(cons 1 2)` is a pair that is not a list, printed `(1 . 2)` |
| `car` | `(car '(a b c))` | The first thing: `a`. Of `nil`: `nil` |
| `cdr` | `(cdr '(a b c))` | The rest: `(b c)`. Of `nil`: `nil` |
| `rplaca` | `(rplaca l 9)` | Changes the first thing of the list itself, and comes to the list. Every name that holds this list sees the change |
| `rplacd` | `(rplacd l '(8))` | The same for its rest |
| `eq`, `=` | `(eq 'a 'a)`, `(= 3 3)` | `t` if the two are the very same thing, or the same number. Two lists that look alike are not the same thing: `equal` is for those. `=` is another name for `eq` |
| `atom` | `(atom 5)` | `t` unless it is a list with something in it. (`nil` is an atom.) |
| `null`, `not` | `(null '())` | `t` if it is `nil`. Two names for one function: `null` asks about a list, `not` turns a yes into a no |
| `number` | `(number 5)` | `t` if it is a number |
| `+` `-` `*` | `(- 3 10)` | `-7`. Two numbers, always. More than 32767 wraps round |
| `/` | `(/ -7 2)` | A whole number, towards 0: `-3` |
| `mod` | `(mod -7 2)` | What is left over, with the sign of the first: `-1` |
| `<` `>` | `(< 2 3)` | `t` or `nil` |
| `random` | `(random 6)` | A number from 0 to 5 |
| `print` | `(print "a b")` | Prints it as it would be typed, and a new line: `"a b"`. It comes to the thing |
| `princ` | `(princ "a b")` | Prints it for a person to read: a string without its quotes, and no new line: `a b` |
| `terpri` | `(terpri)` | Ends the line. `nil` |
| `emit` | `(emit 65)` | Sends the character with that number: `A` |
| `read` | `(read)` | Reads one thing that is typed: a number, a name, a list. It is not worked out |
| `key` | `(key)` | The number of a key that has been pressed, or `nil` if none has. It does not wait |
| `eval` | `(eval '(+ 1 2))` | Works the thing out, with no variables but the ones `define` made: `3` |
| `apply` | `(apply + '(1 2))` | Calls the function with the things of the list as its arguments: `3` |

### The library

These are written in Lisp. Power-on reads them from the ROM as if they were typed, and `pp` shows
any of them. [`PRELUDE.LSP`](../banks/languages/lisp/PRELUDE.LSP) is their source.

| Name | Example | What it comes to |
|---|---|---|
| `list` | `(list 1 'a "b")` | A list of its arguments: `(1 a "b")` |
| `cadr` `cddr` `caddr` | `(cadr '(a b c))` | The second thing: `b`. `cddr`: the list after two things. `caddr`: the third thing |
| `length` | `(length '(a b c))` | `3` |
| `append` | `(append '(1 2) '(3))` | A new list, the one and then the other: `(1 2 3)` |
| `reverse` | `(reverse '(1 2 3))` | `(3 2 1)` |
| `mapcar` | `(mapcar car '((a 1) (b 2)))` | The list of what the function makes of each thing: `(a b)` |
| `equal` | `(equal '(1 (2)) '(1 (2)))` | `t` if they are the same, or lists whose things are equal |
| `member` | `(member 2 '(1 2 3))` | The list from the first thing that is `equal` on: `(2 3)`. Or `nil` |
| `assoc` | `(assoc 'b '((a . 1) (b . 2)))` | The first pair whose first half is `equal` to the key: `(b . 2)`. Or `nil` |
| `cls` | `(cls)` | Clears the screen |
| `at` | `(at 3 14)` | Moves the cursor to row 3, column 14, counted from 1 |

`len`, `rev` and `esc` are helpers of `length`, `reverse` and the two for the screen.

### The card

| Name | What it does |
|---|---|
| `(save "NAME")` | Writes a file with every name that you gave a value, as `pp` shows it: a text that can be read, and typed on a PC. It takes the place of a file with that name |
| `(load "NAME")` | Reads the file as if it were typed at the prompt. It does not print what each thing comes to. Whatever was running is over: `load` does not come back to the function that called it |
| `(files)` | The names of the files in Lisp's folder on the card, five on a line |
| `(delete "NAME")` | Takes the file off the card |

A name is a string or a symbol, of 1 to 12 characters, and small letters are taken as capitals.
With no dot in it, it gets `.LSP`: `(save "work")` and `(save 'work)` both make `WORK.LSP`.
The card is the one that B8Script and BASIC use, and [`sd-card.md`](sd-card.md) has its layout
and how to get files to and from a PC.

What `save` writes is what the names are now, not what was typed. A function made inside
another, which remembers variables, is saved without them.

### When something is wrong

It says what, mostly with the thing that was wrong in front. Then the prompt is back, and
everything defined is still there.

| It says | When |
|---|---|
| `?x has no value` | A name that was never given one |
| `?5 is not a function` | The first thing in a form came to something that cannot be called |
| `?5 is not a list` | `car` or `cdr` of something else, or a form with a dot where a list belongs |
| `?a is not a number` | A sum with something else |
| `?5 is not a name` | `define`, `setq`, `pp`, or a parameter, with something that cannot be a variable. `nil` cannot |
| `?cons: wrong number of arguments` | A built-in function given too few or too many |
| `?division by zero` | `/`, `mod` or `random` |
| `?) without (` | A closing bracket too many |
| `?out of cells` | The collector found nothing free. See [running out](#running-out) |
| `?too deep` | A function called itself 1,000 to 3,000 times without finishing (see [running out](#running-out)), or brackets were nested 3,100 deep |
| `?too many names` | 960 different names and strings, or 5,888 characters of them |
| `?name too long` | A name or a string of 255 characters or more |
| `?stopped` | Ctrl-C |
| `?no card`, `?card error`, `?card not formatted`, `?card full` | The card does not answer, answers wrongly or is an old one of 2 GB or less, is not one of ours, or has 255 files |
| `?"NAME" not found` | `load` or `delete` with no such file |

---

# How it works inside

The sources are [`lisp.asm`](../banks/languages/lisp/lisp.asm) and [`lisp-core.asm`](../banks/languages/lisp/lisp-core.asm),
written to be read from the top. This part is the map to them.

## Four parts

| Part | Written in | Where | What it is |
|---|---|---|---|
| The evaluator | VMH11's machine code | `lisp.asm`, pages 0 to 8 first | It works an expression out: names, forms, calls, `if` and `cond`, sums. Nearly all the time goes here |
| The list machine | VMH11's machine code | `lisp.asm` | An inner loop, and 53 instructions made for lists: `CAR`, `CONS`, `PUSH`, `IFNIL`. Each is a few lines |
| The core | The list machine's instructions | `lisp-core.asm` | What runs seldom: reading, printing, the prompt, `define`, `pp`, `save`. Three pages of RAM, which power-on fills from the ROM |
| The library | Lisp | `PRELUDE.LSP` | `list`, `append`, `mapcar` and the like. Power-on reads it as if it were typed |

**Why a machine inside the machine.** On VMH11 a routine cannot call itself: `CALL` keeps the way
back in two cells of the routine's own. Reading and printing are made of routines that call themselves,
for a list can have lists in it. In the list machine `DO` and `BACK` keep the way back on a stack, and
moving a pointer is 3 bytes where machine code takes 8. An instruction of it takes about 80 steps,
which is no loss where a person is typing.

**Why the evaluator is not written in it.** There it is all loss. The evaluator is machine code, and
[what it does instead of calling itself](#what-waits-the-two-stacks) is the heart of this ROM.

## What a value is

A value is 16 bits: the address of four bytes. Which four bytes says what kind of thing it is.

| Address | What is there |
|---|---|
| `$00FC`-`$0FFB` | A symbol: 960 of them, 4 bytes each |
| `$2B00`-`$2BFF` | The numbers 0 to 63, which are always there |
| `$3000`-`$BFFF` | A cell: 9,216 of them, 4 bytes each. A cons, a number, a closure or a macro |

Every value divides by 4. That leaves the bottom two bits of anything that holds a value free,
and both are used: bit 1 below, and bit 0 in [the collector](#the-collector).

**A cons** is two values: its first half and its second half, which `car` and `cdr` give. A
list is a chain of them: each one's first half is a thing of the list, and its second half is
the rest of the list. This is `(a (b) 300)`, as it lies in memory when `'(a (b) 300)` is the first thing typed after
power-on:

```
            the list                      what each cell holds

 $355C  +---------+---------+
        |  $01DC  |  $3558 -----+         first half: the symbol a.  second half: the rest
        +---------+---------+   |
                                v
 $3558  +---------+---------+
        |  $354C  |  $3554 -----+         first half: a list of its own.  second half: the rest
        +----|----+---------+   |
             |                  v
             |      $3554  +---------+---------+
             |             |  $3550  |  $00FC  |      first half: the number.  second half: nil
             |             +----|----+---------+
             v                  v
 $354C  +---------+---------+   $3550  +----+----+---------+
        |  $01E0  |  $00FC  |          | 02 | -- |   300   |      a number: 2 says so, and then its 16 bits
        +---------+---------+          +----+----+---------+
         the symbol b, and nil
```

Each box is one cell of four bytes, the low byte of each half first: the cell at `$355C` is
`DC 01 58 35`. The reader made `(b)` first, then the number, and then the three
cells of the list from its end to its front: free cells are handed out from the bottom up.

**The first byte says what a thing is.** A cons's first byte is the low byte of a value, which
divides by 4. So bit 1 is 0 for a cons, and every other kind has it on:

| First byte | Kind | Second byte | Second half |
|---|---|---|---|
| divides by 4 | A cons | (of the first half) | A value |
| 2 | A number | A place | Its 16 bits |
| 6 | A closure | A place | The address of `(parameters variables . body)` |
| 10 | A macro | A place | The same |
| 14 and more | A symbol | A place | Its value. `$FF04` means it has none yet |

**A place** is a byte that [`DISP`](instruction-set.md#places) can jump by. It says where the evaluator goes when a form starts with this
thing: a built-in's own code, `CLOS` for a closure, `MAC` for a macro, and an error for a number
or a name that has no code. So nothing is asked at a call: the thing itself says where to go.

**A symbol's first byte** has more in it. This is why `(+ a b)` never looks `+` up in a table:

| Bits | What |
|---|---|
| `$0E` | A symbol |
| `$10`, `$20`, both | Its code is a function of one argument, of two, or one that sees for itself. Neither: a special form, or no code |
| `$40` | A person gave it its value: [`save`](#the-card-inside) writes it |
| `$80` | It has been a parameter: see [variables](#variables) |

`car` is `1E`, its place, and its own address as its value. That is why `car` typed at the prompt
comes to `car`, and why `(define first car)` works: `first`'s value is the symbol `car`.

**A number** is a cell too. A value is 16 bits and a number needs all 16, so the number cannot
be the value itself. Most numbers in a program are small, so 0 to 63 lie ready in a page of their own, number
n at 4n: a sum that comes to one of those makes no cell. Any other is a new cell, which the collector takes
back when nothing holds it. So `eq` looks inside two numbers: `300` and `300` are two cells.

**`nil` is the first symbol,** at `$00FC`. It is the only value whose high byte is 0, so to ask
"is it `nil`?" is to look at one byte. Its value is itself, so the second half of `nil` is `nil`. (Its first half is its kind,
as every symbol's is. So `car` does ask.)

**A string is a symbol** whose name starts with a quote mark, and whose value is itself.
`print` shows the mark and adds the closing one, and `princ` leaves both out. So the same string
typed twice is one thing, and strings need no machine code of their own.

**The names are not in the symbols.** They stand in a row from `$1000`, each a length and its
characters, in the order of the symbols. Working an expression out never looks at a name. Reading does,
for every name that is typed, so there is a short way:

- **From a name to its symbol.** The characters are added up. The lowest six bits of the sum choose one of 64 chains,
  and there are four sets of those, one for every fourth symbol. So a name is held against one or two others, and not against all of them. The chains
  are the pages `HEADS` and `LINKS`.
- **From a symbol to its name.** `NAMELO` and `NAMEHI` have the address of every fourth name. From there it is three steps along the
  row at the most.

## What waits: the two stacks

To work out `(+ (car x) 1)`, `+` has to wait for what `(car x)` comes to, and `car` may have to wait
for something in its turn. In most Lisps the evaluator calls itself for that, and the way back
is on the machine's stack. Here no routine can, and there is no such stack.

**So what waits puts one byte down: the place where the value is wanted.** That is `WAIT`. Whoever
has a value leaves it in `V` and ends with `DONE`, which takes the last of those bytes off and jumps
by it:

```
        MACRO WAIT                      MACRO DONE
        LDA #@\1                        DEC HP          ; MAR is now on that byte
        STA (HP)                        DISP            ; and the byte is the whole jump
        INC HP                          ENDM
        ENDM
```

These bytes are **the short stack**, 16 cells of page `$FE`. Putting one there is 10 steps, and coming
back 7. A `CALL` and `RET` are 10 together, and could not be used at all.

**And what waits may need registers.** After its test, `if` still needs `X`, the rest of its form,
and `ENV`, the variables. But while only simple things are worked out, as in `(if (< n 2) ...)`,
nobody touches those, and there is nothing to save. Simple is: a name, a number, or a built-in function of
things that are simple. Those change `V`, `E`, `T`, `N`, `M` and `H`, and no other register.

**Whoever does change `X`, `ENV`, `F` or `Y` first sees to it that it is alone.** `ALONE` asks whether
anything waits on the short stack. If something does, `SPILL` moves it all to **the long stack**, in RAM
from `$C000`: each byte with the registers that this place needs, which is what the page `SAVES` says for it. Then the
short stack is empty but for its first byte, `BACK0`. That is where the long stack is taken up again.

So the saving is put off until it is known to be needed, and most often it never is. `(fib 15)` works out 8,877 forms,
and registers are saved for 986 of them.

**The long stack** holds values, the core's marks, and for everything that waits two bytes: an address. `BACK` takes
that off, points MAR there, and does `DISP`. The core's own `DO` puts the address of a byte in the core there. `SPILL` puts
one in the page `BACKS`, whose byte n is n itself, or the place that brings the registers back first. So one `BACK`, of five
instructions, serves both, and asks nothing.

What is put on it together lies in one page: if it does not fit, it goes into the next (`NEWPAGE`). So nothing that is taken off
ever crosses a page, and no carry has to be looked at.

## Working out a form

`EVAL` looks at one byte of `E`. If it is no cons, `ATOM` has its value. If it is one, `FORM` goes from the form
to its first word, from that to what it stands for, and to the kind of that, in one chain of pointers:

```
FORM:   LDA E+          ; E points at the form. MAR = where
        LMPA            ; its first half points at the first word
        LMPA            ; the kind of that
        AND #LOCAL_+SYMBOL_
        XOR #SYMBOL_
        JNZ HEAD        ; no name, or one that may be a variable: the long way
        INM
        LDA M+          ; the name's value: the function
        LMPA            ; the kind of that
        AND #$32
        XOR #2
        JNZ FORM1       ; a built-in function of one argument, or of two
        DISP            ; anything else: its second byte is where to go
```

That is 33 steps from a form to the code of a special form or a closure.

**A built-in function** of one argument goes on to `FN1`, and one of two to `FN2`. Those see that there
are exactly so many arguments, work each one out, and leave them in `V`, or in `T` and `V`. Then `DISP` goes to the
function itself, and it ends with `DONE`. No list of arguments is made. Only what is right is done here: with a wrong number of
arguments the general way takes over, before anything was worked out, and finds the error after all of them, as it should.

**Any other call** makes a list of its arguments, with a cons in front that says what is called:

```
        (inside . values)       a closure: this is already the frame that its variables live in
        (symbol . values)       a built-in function, by the general way
```

`ARGS` makes it, `CALLF` looks at what is in front. For a closure it sets `X` to the body and goes on to `PROGN`, which works out one form
after the other.

**The last one is not waited for.** The last form of a body, the chosen branch of `if` and `cond`, the
last thing in `and`, `or`, `progn` and `let` are gone to with `JMP EVAL`: no `WAIT` before it. So a function
that ends by calling another leaves nothing behind, and one that calls itself last runs for ever
in the same stack. `tools/test_lisp.py --long` makes a million such calls.

**`let`** puts each value on the long stack with its name, over the `let` itself. At the end it takes them off, the last
first, into a list of names and one of values: a frame like any other.

## `(+ 1 (car x))`, from Enter to the answer

`x` is `(41 b)`. `python3 tools/lisp_trace.py --from 2 "(define x '(41 b))" "(+ 1 (car x))"` prints the
core's part of this, an instruction at a time, and the evaluator's `DISP`s and `LMPD`s.

**1. The line.** `RDLINE` has put each key in the line's page as it came, and
shown it. Enter stores a CR and a 0 after the text, and the core's `READ`, which was waiting
inside `SKIPWS` for a character, gets its first: `(`.

**2. Reading.** `READ` sees the bracket, pushes a mark, and reads things until the closing
bracket. Each thing is a call of `READ` itself:

```
2902 READ1    IFCH     '(',READ4        the first character is (
2924 READ4    ADDB     DEPTH,1          one more bracket is open
2927          PUSH     KMARK            the mark goes on the stack
2929 READ5    SKIPWS                    the next character: +
292D          DO       READ1            read one thing
290B          TOKEN                       its characters, into a buffer: "+"
290C          NUMBER                      is it a number? No
290F          SYMBOL                      then it is a name: the symbol +
2910 READ9    BACK                      V = that symbol
2931          PUSH     V                on the stack it goes
```

`1` goes the same way, but `NUMBER` says yes, and `V` is the number 1 that lies ready. For `(car x)`
`READ` calls itself: a second mark, `car`, `x`, and its closing bracket. A closing bracket takes
things off the stack down to the mark, the last first, putting each on the front of a list:

```
2938          SET      V,KNIL           V = nil
293B READ7    POP      X                X = x
2945          CONS     V,X              V = (x)
293B READ7    POP      X                X = car
2945          CONS     V,X              V = (car x)
293B READ7    POP      X                X = the mark: done
```

The outer bracket does the same with `(car x)`, `1` and `+`. Reading has made five conses.

**3. Working it out.** The prompt's own loop, `REPL`, puts the list in `E` and `nil` in `ENV`, and goes to
`EVAL`. From there on it is machine code. The numbers are the steps since then:

```
   0  EVAL       E = (+ 1 (car x)): a cons, so to FORM
  13  FORM       the first word is +, its value is the symbol +, and that is a function of two
  54  FN2        two arguments, no more and no fewer. H = the place ADD_
 156  ATOM       the first is 1: a number is itself. T = 1
 243  FN2B1      the second is a form. So ADD_ waits, and FN2D, which will bring T back from X
 275  FORM       car, a function of one
 312  FN1        exactly one argument. H = the place CAR
 396  ATOM       x: it was never a parameter, so its value is in its own symbol. V = (41 b)
 439  CAR        V = 41, and DONE: to the place that waits
 475  FN2D       T = 1, and DONE again
 490  ADD_       are both numbers? The sum is 42
 566  RETNUM     under 64: the number 42 that lies ready. DONE
 597  BACK0      nothing waits on the short stack any more: back by the long one,
 618             to the prompt's loop
```

**4. Printing.** `REPL` calls `PR`, which finds a number and hands it to the machine code:
`PRATOM` divides by ten until nothing is left, and sends the digits. Then `NEWLINE`, and `REPL`
starts again with `READ`, which asks for a line, which prints `> `.

All of it is 2,400 steps of the machine for the keys and their echo, and 9,800 from Enter to
the next prompt. The evaluator had 618 of them.

## Variables

**A frame** is what a call made: `(inside . values)`. The inside is what the closure keeps, and all calls of it share it:
`(parameters  the frame outside . body)`. The frame outside is the one that was there when `lambda` made the closure. So a call makes one
cell for each argument and one more, and where to look next comes with it.

```
   ENV --> ( . ) --------> the values:   (7 9)
            |
            v
          inside:  (x y)      the frame outside      the body
```

**`ATOM` finds a variable.** It looks at the first two names of the innermost frame by going along that chain, without
putting a pointer away: 56 steps to the value of the first, 109 for the second. From the third on, and for the
frames outside, `FIND` goes along the names, with the values in step. A name after a dot, as in `(a . rest)`, gets
all the values that are left.

**Most names are never in a frame.** `car`, `+`, `if`, and a program's own functions, are only
ever in their own symbols. So a symbol has a mark, bit 7 of its first byte, which `lambda`, `macro` and `let` put
there the first time the name is a parameter. A name without it is not looked for in any frame: its value is the one in its own symbol,
which is what `define` sets.

## The list machine

Fifteen registers, each two cells in page `$FE`: eight that work, and seven that never change.

| Register | What it is for |
|---|---|
| `E` | The expression being worked out |
| `ENV` | The variables it is worked out among |
| `V` | A value: every routine of the core leaves its answer here |
| `X` `Y` `Z` `W` | Work |
| `F` | The evaluator's: a call whose arguments are being worked out |
| `KNIL` `KT` `KMARK` `KQUOTE` `KDOT` `KDEFINE` `KMACRO` | Seven that never change: `nil`, `t`, the mark that goes on the stack under a row of values, and four symbols the core asks about |

An instruction is one byte and then up to three more: registers by their cell's number, a place
to go, or a number. The one byte is not a number in a table. It is the place of the
instruction's handler in the ROM. So the inner loop is two instructions and 8 steps:

```
NEXT:   INC IPL         ; IP, the place in the core, moves on. A = IPL, and MAR is on IPH
        LMPD            ; MAR = IP, and the byte there is the whole jump: its handler's place
```

**The rule of the pages.** No instruction of the core lies across two pages of RAM, and no page
is run off the end of. So IP's high half only changes when `GOFAR`, `DO` or `BACK` change it,
and the inner loop adds one byte with no carry to look at. A jump inside a page (`GO`, and every
`IF`) is one byte: the low byte of where to go. The assembler stops if a jump is to another page,
and `tools/test_lisp.py` checks that no page is longer than 256 bytes.

The 53 instructions, by what they are for. `d`, `s` and `r` are registers, and `a` is a place
to go.

| | Instructions |
|---|---|
| Moving things | `SET d,s`: d = s. `CAR d,s` and `CDR d,s`: a half of the list s, which must be a cons or `nil`. `CONS d,s`: d = a new cons of s and d. `INSIDE d,s`: what a closure keeps, or a symbol's value. `PUSH r`, `POP r`. `SAVEX`, `RESTX`: X and ENV on to the stack, and off it. `NEXTX`: E = the first of the list X, and X = the rest. `LAMBDA`: V = a closure. `SETB cell,n`, `ADDB cell,n`: a one-byte cell |
| Going somewhere else | `GO a`. `GOFAR a`. `DO a`: call a routine. `BACK`: come back from it. `IFNIL r,a`, `IFNN r,a`, `IFCONS r,a`, `IFATOM r,a`, `IFMARK r,a`. `TYPE r`: what kind of thing is it? `IFCH n,a`: go if that kind, or the character that was read, is n. `SAME r,s`, and then `IFY a` or `IFN a`. `IFLOAD a`, `NOTOWN a`, `FITS a`. `EVALUATE`, `BODY`: to the evaluator |
| Reading | `SKIPWS`: the next character that matters. `TOKEN`: a whole name. `NUMBER`: is it a number? `SYMBOL`: V = the symbol of that name. `UNPROMPT`: what was typed is read |
| Printing | `PRATOM`: a symbol or a number. `PRFN`: the start of a closure. `SAY c`, `NEWLINE`, `FRESH`, `SPACES`, `MEASURE`, `PRMSG` |
| The rest | `SETVAL`: a name gets its value. `ISSYM r`. `SAVEOPEN`, `SAVECLOSE`, `STEPW`: the card. `FAIL m`, `FAIL0 m`: an error |

## The collector

A cell is in use if something can still reach it: a register, a value on the long
stack, a symbol's value, or a cell that is itself in use. **There is no list of the free cells.** Bit 0 of a cell's
first byte says that it is free, and `FREE` walks up through memory. To make a cell is to look at that bit
where `FREE` is, and to store four bytes there: which turns the bit off, and leaves `FREE` on the next cell.
Only when the bit is not on does `FINDCELL` go looking for the next one that is.

When `FREE` comes to the end of memory the collector runs. It is `GC` in `lisp.asm`, in three parts:

1. **The free cells that are left lose their bit.** Now it is off in every cell.
2. **Mark.** From each starting point it goes to every cell that can be reached, and turns the bit on.
3. **Turn it over,** in every cell, eight at a time. Now it is on in the cells that nothing reaches: those are free.

Then `FREE` starts again from the bottom. Nothing is moved, and a free cell is not touched until it is handed out.

**Going down into a list, it has to find its way back up,** and a list can be as deep as there are
cells: there is no stack big enough to be sure of. So the way back is kept in the cells
themselves. When the collector goes down through one half of a cell, it makes that half point
back at the cell it came from. Coming back up, it puts the half right again. Bit 0 of the
third byte says which half is turned round. This is Deutsch, Schorr and Waite's trick of 1967,
and it costs no memory at all.

**One collection.** After power-on, type `(define keep '(a b))` and `(cons 1 200)`. These are the
cells that the two lines made, before and after a collection:

```
        before         after
$354C   E0 01 FC 00    E0 01 FC 00   (b)                   in use: keep's list
$3550   DC 01 4C 35    DC 01 4C 35   (a b)                 in use: keep's value
$3554   50 35 FC 00    51 35 FC 00   ((a b))               free: the first line, as it was read
$3558   04 01 54 35    05 01 54 35   (quote (a b))         free
$355C   58 35 FC 00    59 35 FC 00   ((quote (a b)))       free
$3560   30 02 5C 35    31 02 5C 35   (keep (quote (a b)))  free
$3564   0C 01 60 35    0D 01 60 35   (define keep ...)     free
$3568   02 6A C8 00    02 6A C8 00   the number 200        in use: it was printed last, and X still holds it
$356C   68 35 FC 00    69 35 FC 00   (200)                 free: the second line, as it was read
$3570   04 2B 6C 35    05 2B 6C 35   (1 200)               free
$3574   38 01 70 35    39 01 70 35   (cons 1 200)          free
$3578   04 2B 68 35    05 2B 68 35   (1 . 200)             free: what it came to
```

Two cells are kept because the name `keep` reaches them. A register that happens to hold something keeps
that too, until it is used for something else.

A collection takes 0.04 seconds when little is in use, and 0.29 with memory nearly full, 8,800 cells held.

**`lisp-stress.bin`** is the same ROM built with `STRESS`: it collects before every single
cell, on 2,048 cells. Anything the collector could get wrong shows at once there, and
`tools/test_lisp.py --stress` runs the tests on it.

## Running out

Each of these is an error like any other: the stack is emptied, the registers let go of what
they held, and the prompt is back with every definition still there.

- **No cells.** `?out of cells` means a collection found nothing. If a program was building
  something huge, the error itself frees it: nothing holds it any more.
- **Cells held by a name.** If a name holds the huge thing, it stays. The last page of cells, 64
  of them, is kept back for one use only: what is typed at the prompt is read into them when
  no other cell is free. So `(setq big nil)` can always be typed, and then everything works again.
- **Too deep.** The long stack is 12,544 bytes. How deep a function can call itself depends on what
  each call leaves waiting:

  | Where it calls itself | Bytes each time | How deep |
  |---|---|---|
  | `(+ 1 (count (cdr l)))` | 6 | 2,057 |
  | The value in a `let` | 8 | 1,543 |
  | The first of several arguments of `list` | 12 | 1,029 |
  | `(list (deep (- n 1)))` | 4 | 3,087 |

  `length` and `reverse` in the library are written so as to call themselves last, and have no limit.
  `append` and `mapcar` do go as deep as their list is long.
- **Too many names.** A symbol is never taken back, even when nothing uses it any more: the
  collector does not look at the row of names. There is room for 960, of which the ROM has 77.
  A program that reads what a person types, as `ELIZA.LSP` does, makes a new one for every word
  it has not seen before.

## The card (inside)

`sd.asm` starts the card and reads and writes sectors, for every ROM that uses one. A file is
its text and a 0.

**`load`** points the reader at the sector's buffer in place of the typed line, and goes to the
prompt's loop. The reader takes a character at a time and asks for the next sector when the
buffer is used up, so a name may lie across two sectors. The library is read the same way at
power-on, from where the ROM stored it.

**`save`** goes through the symbols in order. Each one with bit 6 of its first byte on is one
that a person gave a value: `define` and `setq` put that mark there, except while the library is
being read. For each, the core builds the list `(define ...)` that would make it, and prints
that with the pretty printer, while `EMIT` sends every character to the sector's buffer
in place of the screen. A value that is no function is saved with a quote in front.

**The pretty printer** prints a list on one line if it fits in what is left of the 78 columns.
To find out, it prints it first with `EMIT` only counting. If it does not fit: the first two
things, and then each of the others on a line of its own, two columns further in. Each of those
is printed the same way.

## Tricks worth knowing

Each is explained again in the source where it is used.

- **A place is what a thing carries.** A symbol, a closure and even a number have the byte that `DISP`
  jumps by. So does an instruction of the core: its code is its handler's place. No table, and no sum.
- **Following a pointer is one instruction:** `LMPA`. A has the low half of an address and MAR is on the
  high one, and now A has the low half of the pointer that lay there, and MAR is on its high one. So a chain is followed without putting any of it away.
  `BYTE` reads any byte of a thing: the low byte of an address divides by 4, so adding 1, 2 or 3 never carries.
- **Storing through a pointer** needs A for the byte, so A cannot bring the page to MAR. The
  page is first left in the page `SCR`, at the pointer's low byte, where `LMH M+` fetches it.
  A cell that is made and a row of values on the stack need that once for all their bytes.
- **What a name without a value has is the address of four bytes** that look like a name whose code is the error `has no value`.
  So a call of it needs no test.
- **Errors are found late, on purpose.** `FN1` and `FN2` do only what is right, and hand over to the general way before
  they change anything. So the busy path has one test for a wrong number, and no messages.
- **The mark of the collector and the sign of a free cell are one bit,** and turning it over is the whole sweep.
- **Two ways in.** `FIND` looks through the frames from the start, and `FINDON` from the third name of the innermost. `NEWNUM` and `BIGNUM`,
  `SYMBOL` and its loop, share their ends in the same way.
- **The first byte of a page is never used** in the core. A place to go is kept as its address less one, and
  IP is stepped within its page. So no jump can reach a page's first byte.
- **`LML cell` is a register by its number.** It points MAR at the cell whose number the cell
  holds. `LOAD`, `STORE` and `MOVE`, which most of the core's instructions are made of, take their two registers that way.
- **The symbols for a file's name, a string, and a name are one thing,** so `(save 'work)` and
  `(save "work")` are the same call.
- **`=` is `eq`, and `not` is `null`:** two names in the table of names, one piece of code each.
- **The ROM's own names are one text.** For each: its kind, its place, and its characters, the
  last with its top bit on. Power-on makes a symbol of each with the same routine that makes one of a
  name that is typed.
- **An error empties the registers,** all but `V` when `V` is the thing to show. If it did not,
  a register could go on holding the huge list that filled memory, and the next thing typed
  would run out of cells too.
- **Ctrl-C is looked for in two places:** where a closure is called, and after each
  bracket and space that is printed. So a loop stops, and so does the printing of a list that
  goes round in a ring.
- **The library has no comments in the ROM.** `tools/lisp_strip.py` takes them out, and the
  spaces that part nothing, and `PRELUDE.MIN` is what the ROM stores: 806 characters, where the
  source has 1,992.

## How the ROM is laid out

A jump inside a page is 2 steps, and one to another page 3. So the busy pieces stand in ten pages of their own at the
bottom of the ROM, each part with what it jumps to most: the stacks, `EVAL` with `FORM`, `FN1` and `FN2`, `ATOM`, `FIND`, `cond` with bodies, calls of one argument,
calls of more, the second halves of `FN2` and `if`, sums, and `MARK`. An error that several pages jump to has a `JMP` to it in each: see `TWINS` in
[`tools/asm.py`](../tools/asm.py). What is left of long jumps is under 1% of the steps.

Everything else is `LOOSE`, and the assembler puts it where there is room. 119 pieces stand at places for `DISP`, which are 32 bytes
apart and all below `$2000`. What is long and not busy has only a `JMP` at its place.

# The numbers

## Memory

| Address | Use |
|---|---|
| `$00FC`-`$0FFB` | The symbols: 960, of 4 bytes |
| `$1000`-`$27FF` | Their names: 6,144 bytes, of which the last page stays free |
| `$2800`-`$2AFF` | The core: three pages |
| `$2B00` page | The numbers 0 to 63 |
| `$2C00`-`$2DFF` | Where every fourth name is: low halves, high halves |
| `$2E00`, `$2F00` pages | `BACKS` and `SAVES`: coming back from the long stack, and going on to it |
| `$3000`-`$BFFF` | The cells: 9,216, of 4 bytes. The last 64 are kept for the prompt |
| `$C000`-`$F0FF` | The long stack, growing up: 12,544 bytes. At power-on the ROM's names and the library's text lie in it, until they are read |
| `$F100`-`$F5FF` | `HEADS` and `LINKS`: the chains that names are found by |
| `$F600` page | The messages that say what went wrong |
| `$F700` page | A name being read, and a file's name |
| `$F800` page | Scratch, for storing through a pointer |
| `$F900`-`$FB01` | The card: one sector, and its checksum |
| `$FB00` page | The other messages |
| `$FC00` page | The line that was typed |
| `$FD00` page | Keys that have come and not been used |
| `$FE00`-`$FE0F` | The machine's registers: `V`, `E`, `X`, `ENV`, `SP`, `FREE`, `T`, and `N` with `M` |
| `$FE10`-`$FEDF` | The other cells: the core's registers, the short stack from `$FE70`, the card's, and the ways back of the routines |
| `$FEF8`-`$FEFF` | The UART |

At the prompt after power-on 8,877 cells have not been used, with the 64. Reading the library took 339.

## Sizes

`python3 tools/lisp_sizes.py` prints this from the build.

| Part | Bytes |
|---|---|
| Page 0. What waits: the two stacks | 199 |
| Page 1. EVAL and FORM: what kind of thing E is, and the functions of one argument and of two | 207 |
| Page 2. ATOM: the value of a name | 168 |
| Page 3. FIND: the same for the names that are further away | 182 |
| Page 4. cond, and the bodies of functions | 179 |
| Page 5. A call with one argument | 205 |
| Page 6. A call with more | 202 |
| Page 7. The functions of two when an argument is a form, and what if does with its test | 196 |
| Page 8. Numbers | 176 |
| Page 9. MARK | 178 |
| The evaluator's other pieces, which are not so busy: the stacks | 319 |
| Calls: what is seldom, and what goes wrong | 178 |
| A call in full: any function, with any number of arguments | 405 |
| The special forms. Each starts with E = the whole form | 1,326 |
| The functions that are built in. One argument is in V, and two are in T and V | 1,052 |
| The list machine: its inner loop | 35 |
| Its registers: any pair of cells, by the number of the first | 190 |
| The instructions: moving things | 330 |
| The instructions: going somewhere else | 230 |
| Cells: handing them out, and finding the ones that are no longer used | 448 |
| The instructions: symbols | 108 |
| The instructions: reading | 758 |
| The instructions: printing | 258 |
| The instructions: the pretty printer | 75 |
| Files on the SD card | 454 |
| The keyboard and the screen | 307 |
| The page that says how this works, if the card has its text and Esc is the first key. EOF comes here when the library has | 248 |
| The card: sd.asm, which BASIC and B8Script use too | 467 |
| Power on, and the jump to it | 3 |
| Not used, before the places that DISP jumps to | 670 |
| Not used, at the ends of the ten busy pages | 399 |
| Power on: the UART, the cells, the heap, and making symbols of the names | 445 |
| The messages | 318 |
| The core, page 1 | 103 |
| The core, page 2 | 225 |
| The core, page 3 | 250 |
| The ROM's own names: 46 of them, each with where its code is | 262 |
| The library: PRELUDE.MIN | 811 |
| **All of it** | **12,566** |
| After it, free | 3,818, and the 399 at the ends of the ten pages |

`tools/asm.py` calls that 12,167 bytes: it does not count the ends of the ten pages, where there is room for more.

## Speed

A step is 136 ns, and 7,372,800 of them are a second.

| | Steps | Seconds |
|---|---|---|
| Power-on to the prompt: the cells cleared, 46 names, the library read | 0.6 M | 0.08 |
| `(+ 1 2)`: its keys, their echo, and the answer | 7,400 | 0.001 |
| A function that calls itself last, each time round | 1,470 | 0.0002 |
| `(fib 15)`: 1,973 calls | 3.80 M | 0.52 |
| `HANOI.LSP`, `(moves 10)`: 2,047 calls, for the 1,023 moves of ten discs | 4.37 M | 0.59 |
| `HANOI.LSP`, `(hanoi 5)`: 31 moves, printed | 0.50 M | 0.07 |
| `QUEENS.LSP`, `(queens 6)` | 2.80 M | 0.38 |
| `QUEENS.LSP`, `(queens 8)` | 17.2 M | 2.3 |
| `DERIV.LSP`, `(deriv '(+ (* 3 (* x x)) (* 5 x)) 'x)` | 0.14 M | 0.02 |
| `EVAL.LSP`, `(fact 5)` worked out by the Lisp written in Lisp | 1.65 M | 0.22 |
| The same `(fact 5)` in the ROM | 0.02 M | 0.003 |
| A collection, with little in use | 0.27 M | 0.04 |
| A collection, with 8,800 cells held | 2.1 M | 0.29 |

`python3 tools/bench_lisp.py` measures these. What the pieces of a program cost, inside a function whose parameters are `x`, `y` and `z`:

| | Steps |
|---|---|
| `x`, `y`, `z` | 50, 96, 204 |
| `(car z)` | 340 |
| `(+ x y)`, `(< x y)`, `(eq x y)` | 470, 460, 390 |
| `(cons x y)` | 460 |
| `(* x y)`, `(/ y x)` for 7 and 9 | 640, 890 |
| `(+ x (+ x y))` | 1,110 |
| `(if x y z)` | 600 |
| `(let ((q x)) q)` | 1,460 |
| A call of `(define (i a) a)`, and of one with two and three parameters | 780, 1,150, 1,730 |

So a call of a small function is about two ten-thousandths of a second, and there are some 5,000 of them in a second.

## What was left out

- **Numbers with more than two arguments.** `(+ 1 2 3)` is an error: `+ - * / mod < >` take two.
- **Strings as anything but text to print.** No way to take one apart or join two.
- **Property lists and arrays.** `assoc` over a list of pairs does for both, slowly.
  `rplaca` and `rplacd` are in, and so are macros.
- **Taking back a symbol.** See [running out](#running-out).
- **A `let` inside the frames of its own values,** or a `define` inside a function that is only
  seen there: `define` is always for everything.
- **A function that remembers variables, saved with them.** `save` writes its text only.

## Testing it

```
tools/build_roms.sh                     # the ROM, and the build that collects before every cons
python3 tools/test_lisp.py              # everything below but the slow ones
python3 tools/test_lisp.py --random 500 # more random programs
python3 tools/test_lisp.py --stress     # the same tests on banks/languages/lisp/lisp-stress.bin
python3 tools/test_lisp.py --long       # and a million calls that are each the last thing done
python3 tools/lisp_trace.py '(+ 1 2)'   # watch the core at work, an instruction at a time
python3 tools/lisp_sizes.py             # where the bytes go
python3 tools/bench_lisp.py             # how fast it is
python3 tools/profile.py lisp --top 20  # and where the steps go
```

- `tools/ref_lisp.py` is a second Lisp, in Python, written from this page and not from the
  machine code. `tools/test_lisp.py` types the same keys at both and compares every byte that
  comes back: 28 written sessions with every name and every error in them, the programs in
  `banks/languages/lisp/programs`, and random programs, some wrong on purpose.
- What the reference does not have is held against answers written in the test: the pretty
  printer, `random`, `key`, `cls` and `at`, Ctrl-C in a loop and in the printing of a ring.
- **The limits.** The stack is filled by four kinds of function, 27 depths each, and by
  brackets in what is typed and in what is printed. The cells are filled to the last one 16
  times, some let go, and eleven things tried on what is left. Each time the prompt is back,
  what was defined is there, and after `(setq big nil)` everything works.
- **The card.** Save, list, load in a machine that knows nothing, delete. A file made by
  `tools/card.py` as a PC would make it, with comments, every kind of line end and more than
  one sector. No card, a card that is not ours (which is not written to), an old card. And the
  card pulled out at 63 moments of a save and a load: Lisp says so, and what was typed is there.
- `tools/test_simulator.py` holds the page's machine against the model while Lisp saves and
  loads, and `tools/test_page.js` uses Lisp on the page itself.
