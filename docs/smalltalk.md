# Smalltalk

ROM bank 2 holds a Smalltalk. In other languages there are numbers, texts, loops, and a program that does something with them. Here there are only **objects**, and they do one thing: **they send each other messages.** A number is an object. So is a text, an `if`, a window, the compiler, and whatever you make yourself.

Nothing of it is hidden. Nearly all of the system is written in itself, and you can open every part, read it, and change it **while it runs**.

This page teaches it [from nothing](#smalltalk-from-nothing), lists [every message](#every-message), and tells [how it works inside](#how-it-works-inside). The [numbers](#the-numbers) come after that, and [what is not here](#what-is-not-here).

| | |
|---|---|
| Set the toggles | +2 on, the rest off, and reset |
| It needs | An SD card with `LIBRARY.IM` in the folder `ST` |
| It says | `VMH11 Smalltalk` after two seconds, and `> ` |
| New here? | [Esc](start-pages.md), as the very first key, shows a page that says how to begin, and starts programs by a digit |
| You type | A line, and Enter. What it answers is printed |
| Numbers | Whole, and as long as you like |
| Memory | 30,500 bytes for what you make |
| Stop a program | Ctrl-C |
| Programs | [Thirteen](../banks/languages/smalltalk/programs/README.md): `Smalltalk read: 'ANIMALS.ST'` |

**The card.** Copy `LIBRARY.IM` from [`banks/languages/smalltalk`](../banks/languages/smalltalk) into the folder `ST`: with the [file manager](files.md) over the serial line, or on the PC with [`tools/card.py`](../tools/card.py). A card that has no folder `ST` yet gets one from `FORMAT.BAS`, and its other folders stay as they are. [How cards work here](sd-card.md)

## Smalltalk from nothing

Fourteen steps for someone who knows B8Script or BASIC. Type what follows each `> `. What comes back is shown under it.

### 1. Send a message

```
> 3 factorial
6
> 20 factorial
2432902008176640000
> 'hello' size
5
> 'hello' reverse
'olleh'
> 7 isPrime
true
```

First comes an object, then what you want of it. `3 factorial` is not "compute the factorial of 3". It is a message to 3, which says "factorial!", and 3 answers. How it does that is its own business.

The object that gets the message is called the **receiver**. Every message has an **answer**, and the prompt prints it. A text stands between single quotes, and one inside a text is written twice: `'it''s'`.

### 2. Messages that bring something along

```
> 3 + 4
7
> 10 max: 7
10
> 10 between: 5 and: 20
true
> #(3 1 2) sort
Array (1 2 3 )
> 'one two three' words
Array ('one' 'two' 'three' )
```

There are three kinds of message, and no others:

| | Looks like | Brings along |
|---|---|---|
| A word | `size`, `factorial`, `sort` | nothing |
| A sign | `+`, `<`, `,` | one object |
| Words with a colon | `max:`, `between:and:` | one object behind each colon |

So `+` is nothing special: `3 + 4` sends `+ 4` to 3. And `between:and:` is **one** message. Its name is all of its words together. `#(3 1 2)` is an Array, a row of things.

### 3. Who goes first

Words first, then signs, then words with a colon. Otherwise from left to right. There is **no other rule**, and that has a price:

```
> 3 + 4 * 2
14
> 3 + (4 * 2)
11
> 3 + 4 factorial
27
> 3 max: 2 + 2
4
```

`3 + 4 * 2` is 14, for `+` and `*` are both signs, and the left one goes first. Whoever wants something else writes brackets.

### 4. Names

`:=` gives an object a name. (`<-` means the same, for old books write it so.)

```
> n := 5
5
> n := n + 1
6
> n * n
36
> greeting := 'good morning'
'good morning'
> greeting size; reverse
'gninrom doog'
```

A name does not say what kind of thing it is for. It stands for an object, and later perhaps for another one. A name that has none yet is `nil`, the one object that means "nothing here".

`;` sends one more message **to the same object**, and not to the last answer. So `reverse` went to `greeting`, and not to 12.

A full stop stands **between** two statements: `n := 3. n * n`. Only the last one's answer is printed. To print more, say so: `n print`, or `'text' show` without the quotes.

### 5. Blocks

Something in square brackets is a piece of program that is **not done yet**. It is an object too, a **block**. You can give it a name and hand it to others. It is done when somebody sends it `value`.

```
> b := [n := n + 1]
a Block
> n
6
> b value
7
> b value
8
> sq := [:x | x * x]
a Block
> sq value: 9
81
> [:x :y | x * y] value: 6 value: 7
42
```

`:x |` at the beginning says that the block wants something, and what it is called in there.

That is what makes Smalltalk so short, for whoever has a row of things can now be told what to do with each:

```
> #(3 1 4 1 5) collect: [:x | x * x]
Array (9 1 16 1 25 )
> #(3 1 4 1 5) select: [:x | x > 2]
List (3 4 5 )
> #(3 1 4 1 5) inject: 0 into: [:sum :x | sum + x]
14
> #(3 1 4 1 5) sort: [:a :b | a > b]
Array (5 4 3 1 1 )
> (1 to: 50) select: [:x | x isPrime]
List (2 3 5 7 11 13 17 19 23 29 31 37 41 43 47 )
> #('Ada' 'Bo') do: [:w | w show. '! ' show]
Ada! Bo! Array ('Ada' 'Bo' )
```

### 6. There is no if

Now a comparison. `3 < 4` is a message, and its answer is an object: `true` or `false`. And **those** understand a message that brings a block along:

```
> 3 < 4
true
> 3 < 4 ifTrue: ['yes'] ifFalse: ['no']
'yes'
> n := 20
20
> [n > 1] whileTrue: [n := n // 2. n print]
10
5
2
1
nil
> 3 timesRepeat: ['hip ' show]
hip hip hip nil
> 1 to: 10 by: 3 do: [:i | i print]
1
4
7
10
1
> 'banana' occurrencesOf: $a
3
```

`true` does the block behind `ifTrue:`, and `false` does the other one. That is all. No word of this is built into the language: `ifTrue:ifFalse:` is two short methods in the library, and step 11 shows them. `//` divides and rounds down, `\\` is what is left over, and `$a` is one character.

### 7. A kind of thing of your own

A **class** says of what parts a kind of object is made, and which messages it understands. This one is an account, with one part, or **field**: its balance.

```
> Object subclass: #Account with: 'balance'
Account
> Account compile: 'new balance := 0'
Account
> Account compile: 'deposit: n balance := balance + n'
Account
> Account compile: 'balance ^balance'
Account
> a := Account new
an Account
> a deposit: 100; deposit: 30
an Account
> a balance
130
> b := Account new. b deposit: 7. b balance
7
> a balance
130
```

What you compile is a **method**: what an object does when it gets this message. First comes the message as it will be sent, with a name for what it brings along. Then come the statements. **`^` gives the answer.** A method without it answers the object itself, which is why `deposit:` printed "an Account".

- **Fields belong to their object.** No other one can look at them or change them. If `a` had no method `balance`, nobody could find out what is in it.
- **`new` is sent to each new object once,** and the place for what it has to begin with. (In other Smalltalks this is called `initialize`.)

Longer methods are better written in an editor: `Account edit: #deposit:` takes the whole screen. [Its keys](#the-editor) are below.

### 8. The same, but

A class can stand on another one. It has all that the other one has, and says only what is different.

```
> Account subclass: #Saver with: 'rate'
Saver
> Saver compile: 'rate: r rate := r'
Saver
> Saver compile: 'balance ^super balance * (100 + rate) // 100'
Saver
> s := Saver new
a Saver
> s rate: 5; deposit: 200
a Saver
> s balance
210
```

`deposit:` was never written for a Saver. It looks in its own class, does not find it, and goes on in the class above: that is **inheritance**. `balance` it has itself, and `super balance` asks for the one above.

`self` is the object that is at work. With it a method sends messages to its own object: `self balance > 0`.

**Who sends a message need not know what will be done.** Write `each balance`, and it is right for an Account, for a Saver, and for a class that somebody makes next year. That is the whole trick, and it is why there is no `if` anywhere that asks for the kind of an object. The program [`ANIMALS.ST`](../banks/languages/smalltalk/programs/ANIMALS.ST) is made of nothing else.

### 9. When something is wrong

```
> 3 foo
? 3 does not understand #foo
> #(1 2 3) at: 7
? no such place
  Array at:
> Account compile: 'half: n ^n / zero'
? unknown name
  Class compile:sector:byte:
  Class compile:to:
  Class compile:
> Account compile: 'risky ^#(1 2) at: balance'
Account
> a risky
? no such place
  Array at:
  Account risky
> a balance
130
```

"Does not understand" is the most common mistake, and often it is `nil` that does not: then something has no value yet. Below it stand the methods that were under way, the last one first. Nothing is lost by a mistake: `a` is still there.

A program can go on after a mistake. The block gets the text of what went wrong:

```
> [1 // 0] ifError: [:t | t]
'division by zero'
> [#(1 2) at: 9] ifError: [:t | 0]
0
```

### 10. Rows and tables

```
> d := Dictionary new
Dictionary ()
> d at: 'Ada' put: 1815
1815
> d at: 'Alan' put: 1912
1912
> d at: 'Ada'
1815
> d
Dictionary ('Alan'->1912 'Ada'->1815 )
> l := List new
List ()
> l add: 5; add: 'five'; addFirst: 0
List (0 5 'five' )
> l
List (0 5 'five' )
> 'the cat and the dog and the bird' words asSet
Array ('cat' 'the' 'dog' 'and' 'bird' )
> t := Array new: 3
Array (nil nil nil )
> t at: 2 put: 'middle'
'middle'
> t
Array (nil 'middle' nil )
```

| | |
|---|---|
| `Array new: 5` | So many places, 1 to 5. The fastest |
| `List new` | Grows at both ends |
| `Dictionary new` | Finds what belongs to a key |
| `Set new` | Holds each thing once |
| `1 to: 10` | All numbers from here to there. They take no memory |
| `'text'` | A row of characters |

`do:`, `collect:`, `select:`, `inject:into:`, `sort` and [all the others](#collection) work on every one of them, for they are written once, in the class `Collection`.

### 11. Look inside

This is where Smalltalk is different from all else in this machine. The system is made of the same stuff as your program, and it is open.

```
> True show: #ifTrue:ifFalse:
ifTrue: a ifFalse: b
    ^a value
True
> False show: #ifTrue:ifFalse:
ifTrue: a ifFalse: b
    ^b value
False
> Integer show: #factorial
factorial
    ^self < 2 ifTrue: [1] ifFalse: [self * (self - 1) factorial]
Integer
> 3 class
Integer
> 3 class superclass
Magnitude
> 3 class superclass superclass
Object
> Saver messages
Array (#balance #rate: )
> s inspect
a Saver
balance: 200
rate: 5
a Saver
```

And what is open can be changed. All numbers learn something new here, those too that are there already:

```
> Integer compile: 'double ^self * 2'
Integer
> 21 double
42
> 20 factorial double
4865804016353280000
```

You can change what the prompt itself uses, and break it so. That is allowed. Ctrl-C and RESET bring you back: [see below](#12-what-you-made-stays).

### 12. What you made stays

**Every class and every method that you make is written to the card at once,** at the end of the file `CHANGES.ST`. After the power was off,

```text
> Smalltalk read: 'CHANGES.ST'
```

brings all of it back. The file is a plain text, and you can edit it on a PC. It only grows: take out what you do not want any more.

Objects are not in there. **To keep everything, all objects with their names too, save the whole memory:**

```text
> Smalltalk save: 'BANK'
```

From now on every power-on goes on **exactly where you were**. Such a file is called an **image**.

| | |
|---|---|
| `Smalltalk save: 'BANK'` | All of memory goes to `BANK.IM`, in 2 to 3 seconds. Power-on begins with it from now on |
| `Smalltalk load: 'BANK.IM'` | Goes there at once. What is in memory now is gone |
| `Smalltalk library` | Power-on begins with the library alone again |
| Ctrl-C at power-on | The library alone, this once: if an image is broken |

### 13. Programs from the card

A program is a text with classes and methods. On a PC you write it with any editor, and on the machine with the [text editor](editor.md) in ROM bank 26. It looks like this:

```text
* Lines with a star in front are remarks.
Class Dog Object name
Class Puppy Dog
Methods Dog
	name: aString
		name <- aString
|
	bark
		"A remark in a method stands between these"
		^name , ' says wuff'
]
Methods Puppy
	bark
		^super bark , ', but softly'
]
```

`Class`, its name, the class above it, and its fields. `Methods` and a class. Then the methods, a line with `|` between two of them, and a line with `]` behind the last one. Save it as `DOG.ST` in the folder `ST`:

```text
> Smalltalk read: 'DOG.ST'
Smalltalk
> d := Puppy new
a Puppy
> d name: 'Rex'; bark
'Rex says wuff, but softly'
```

Reading takes 2 to 8 seconds. If a method has a mistake in it, it is shown, and the next one is read. [Thirteen programs](../banks/languages/smalltalk/programs/README.md) are there to read, to play and to change.

### 14. Several things at once

`fork` lets a block run **beside** all else. It gets a window of its own, and the prompt goes on in the lowest lines:

```text
> [1 to: 5000 do: [:i | i print]] fork: 'counting'
> [(1 to: 2000) do: [:i | i isPrime ifTrue: [i print]]] fork: 'primes'
> 6 * 7
42
> Processor
```

| | |
|---|---|
| `[...] fork` | It runs in a window. `fork: 'name'` puts a name over it, and `forkWide: 'name'` takes the whole width |
| `Processor` | The list of all that run: number, name, and whether it waits |
| `Processor stop: 3` | Ends number 3 |
| `Processor close` | Ends all, and the screen is a plain one again |
| **Ctrl-O** | The keys go to the next window. The one whose name is bright has them |
| Ctrl-C | Stops what runs in the window that has the keys |

There are four windows above the prompt's. A fifth program takes the place of one that has ended. If none has, it writes in the prompt's.

`Transcript` is the window that a program runs in, so the same program works alone and in a window. Try `Smalltalk read: 'ANTS.ST'`, and then `[Meadow new ants: 12] forkWide: 'ants'`: twelve ants, and **each is a process**. `[Prairie new ants: 20] forkTall: 'fussy ants'` is the same with a class more: a `FussyAnt` is an `Ant` with one method of its own.

Two that share something need a `Semaphore`. Only one at a time gets past it:

```text
> fork := Semaphore new count: 1
> [fork critical: ['I have it' print]] fork
```

[`PHIL.ST`](../banks/languages/smalltalk/programs/PHIL.ST) has five philosophers and five forks, and shows what can go wrong.

**One thing to know:** a process gives way at the end of a loop's turn, and nowhere else. One that only calls itself, as `30 fib` might, holds up all others until it is done, and Ctrl-C too.

## The editor

`Account edit: #deposit:` shows a method on the whole screen. If there is none of that name, it begins with an empty one.

**Esc opens the menus,** and they and the keys are [those of the text editor and the spreadsheet](keys.md), as far as a method needs them:

| Key | |
|---|---|
| Arrows, Home, End, PgUp, PgDn | Go somewhere else |
| Backspace, Delete | Take out the character before the cursor, or behind it. Or what is marked |
| Tab | Four blanks |
| **Ctrl-S** | Compile it, keep it, and leave. If there is a mistake, the cursor stands behind it, and the bottom line says what it is |
| **Esc L** | Leave, and change nothing |
| Ctrl-Z, Ctrl-Y | Undo and redo, up to 64 steps |
| Ctrl-K | Mark from here on. What lies between there and the cursor is dark |
| Ctrl-X, Ctrl-C, Ctrl-V | Cut or copy what is marked, or else this line. Paste. What was cut or copied can go into another method too: it is in the global `Clip` |
| Ctrl-T, Ctrl-B | To the top, to the bottom |
| Ctrl-L | Draw the screen anew |

**Ctrl-C copies here, and stops nothing.** It left the editor before the menus came. `Esc L` does that now, for as long as the menu File is the one that opens, and `Esc F L` always.

2,000 characters fit. `edit:` a method that a class has from above, and the class gets one of its own.

## Every message

A name in front of the message says who gets it. What is not said has no useful answer. All of them are in [`LIBRARY.ST`](../banks/languages/smalltalk/LIBRARY.ST), and `Integer show: #gcd:` shows any of them on the machine.

### Every object

| | |
|---|---|
| `x == y`, `x ~~ y` | Is it the same object, or not? |
| `x = y`, `x ~= y` | Is it equal, or not? Two texts with the same letters are |
| `x class` | What kind of thing is it? |
| `x isNil`, `x notNil` | |
| `x isKindOf: Integer` | Is it of this class, or of one below it? `isMemberOf:` wants this class alone |
| `x respondsTo: #foo` | Does it understand that? |
| `x perform: #foo`, `perform: #at: with: 3` | Send a message whose name is only known now. A text will do too |
| `x copy` | Another object with the same in its fields |
| `x print` | Shows it as the prompt would, and a new line. `x display` is without quotes |
| `x printString`, `x displayString` | The same as a text. **Write a `printString` for your class,** and the prompt shows it so |
| `x inspect` | Its fields, and what is in them |
| `x yourself` | Itself. At the end of a row with `;` it makes the object the answer |
| `x error: 'text'` | Stops, and says that |
| `x doesNotUnderstand: aSymbol` | What is sent if a message is not understood. It can be written anew for a class of yours |
| `x hash` | A number, for `Dictionary` and `Set`. Equal things must have the same one |

### Truth

| | |
|---|---|
| `b ifTrue: [..] ifFalse: [..]` | Also each alone, and the other way round |
| `b and: [..]`, `b or: [..]` | The block is only done if the answer is still open |
| `a & b`, `a \| b`, `b not` | |

### Numbers

| | |
|---|---|
| `+ - *` | |
| `//`, `\\` | Divided and rounded down, and what is left over. `/` is the same as `//`: there are no fractions |
| `< > <= >=` | |
| `max:`, `min:`, `between:and:` | |
| `abs`, `negated`, `sign`, `squared` | |
| `sqrt` | Rounded down |
| `even`, `odd`, `isPrime`, `factorial`, `gcd:` | |
| `bitAnd:`, `bitOr:`, `bitXor:`, `bitShift:` | For -16384 to 16383. `bitShift: 1` is to the left, `bitShift: -1` to the right |
| `asString`, `radix: 16` | |
| `asChar` | The character with this number, 0 to 127 |
| `1 to: 9`, `1 to: 9 by: 2` | An Interval, all these numbers |
| `1 to: 9 do: [:i \| ..]`, `9 to: 1 by: -1 do: [..]`, `5 timesRepeat: [..]` | Loops |

Numbers from -16,384 to 16,383 are fast. Others are a `Long`: they are as long as they have to be, and some 150 times slower. `Random new` is a source of numbers, and `r next: 6` one of 1 to 6. It is different each time, for it counts how long you take to type.

### Blocks

| | |
|---|---|
| `value`, `value: a`, `value: a value: b`, and with three | Do it now |
| `[..] whileTrue: [..]`, `whileFalse:`, `[..] repeat` | |
| `[..] ifError: [:t \| ..]` | |
| `fork`, `fork: 'name'`, `forkWide: 'name'` | Beside all else. The answer is a Process |
| `newProcess` | The same, and it waits for `resume` |

### Characters and texts

| | |
|---|---|
| `c isVowel`, `isLetter`, `isUppercase`, `isDigit` | |
| `c asInteger`, `c digitValue`, `c asString`, `c asUppercase`, `c asLowercase` | |
| `s , t` | Both together. `t` may be a number too |
| `s < t` | In the order of the alphabet |
| `s asUppercase`, `s asLowercase` | |
| `s asInteger` | The number, if it is made of digits. A `-` may stand in front |
| `s asSymbol` | The name with these letters, `#like`. There is only one of each |
| `s words` | A List of its words |
| `s show` | To the screen, and nothing else. `s showWords` breaks lines between words |

What an Array understands, a text does too. `s at: 1 put: $x` changes a text, but not a symbol.

### Collection

All rows and tables understand these:

| | |
|---|---|
| `do: [:x \| ..]` | For each |
| `do: [..] separatedBy: [..]`, `doWithIndex: [:x :i \| ..]` | |
| `collect: [..]` | The answers of the block |
| `select:`, `reject:` | Those for which it is true, or false |
| `detect: [..]`, `detect: [..] ifNone: [..]` | The first one for which it is true |
| `inject: 0 into: [:sum :x \| ..]` | Goes through all, and takes the last answer along |
| `size`, `isEmpty`, `notEmpty`, `includes:`, `occurrencesOf:` | |
| `sum`, `max`, `min`, `any` | |
| `sort`, `sort: [:a :b \| a > b]` | An Array in order |
| `asArray`, `asList`, `asSet` | |
| `at: 3` | The third |

And each has some of its own:

| | |
|---|---|
| **Array** and texts | `Array new: 9`, `at:put:`, `first`, `last`, `reverse`, `reverseDo:`, `copyFrom: 2 to: 4`, `indexOf:` (0 if it is not there), `swap: 1 with: 2`, `a , b` |
| **ByteArray** | An Array of numbers from 0 to 255, in half the memory |
| **List** | `add:`, `addFirst:`, `addAll:`, `first`, `last`, `removeFirst`, `remove:` |
| **Dictionary** | `at:put:`, `at:`, `at:ifAbsent: [..]`, `includesKey:`, `removeKey:`, `keys`, `keysDo:`, `associationsDo: [:k :v \| ..]`. Its `do:` goes through the values |
| **Set** | `add:`, `includes:`, `remove:` |

### Classes

| | |
|---|---|
| `Object subclass: #Dog with: 'name age'` | A new class with these fields. An Array will do too: `#(name age)`. For no fields: `subclass: #Dog`. The name begins with a capital |
| `Dog compile: 'bark ^3'` | A new method, or another one in place of the old one |
| `Dog edit: #bark` | The same in the [editor](#the-editor) |
| `Dog show: #bark` | Its text. The answer is the class that it was found in |
| `Dog messages` | What it has methods for |
| `Dog new`, `Array new: 5` | |
| `Dog name`, `superclass`, `variables`, `allVariables`, `inheritsFrom:` | |

### Smalltalk, files and the screen

| | |
|---|---|
| `Smalltalk read: 'DOG.ST'` | [Classes and methods from the card](#13-programs-from-the-card) |
| `Smalltalk save:`, `load:`, `library` | [Images](#12-what-you-made-stays) |
| `Smalltalk note: 'text'` | A line into `CHANGES.ST` |
| `f := Smalltalk open: 'NAME.TXT'` | A file in the folder `ST`, from its beginning. Then `f line` is the next line and `f next` the next character. `nil`: there is no more |
| `f := File new. (f find: 'NAME.TXT') ifFalse: [f make]` | A file to write. From there `f line: 'text'` and `f put: $a`, and **`f close` at the end** |
| `Transcript show:`, `newLine`, `clear` | The screen, or the window that this program runs in |
| `Transcript row: 3 column: 10` | What is shown next begins there |
| `Transcript height`, `width` | |
| `Transcript ask: 'Name? '` | The line that is typed then |
| `Transcript key`, `hasKey` | The next key as a number: it waits for it. And whether there is one |

### Processes

| | |
|---|---|
| `p suspend`, `p resume`, `p terminate` | Lets it stand still, go on, end |
| `Processor yield` | Lets the others go first |
| `Processor sleep` | Stands still until somebody sends it `resume`. `Processor active` is who is running |
| `Processor join` | Waits until all others have ended |
| `Semaphore new`, `new count: 1` | |
| `s wait`, `s signal`, `s critical: [..]` | Takes one, or waits until there is one. Puts one back. Both, with the block in between |

## How it works inside

### Three parts

| | Written in | It does | Bytes |
|---|---|---|---|
| **The ROM** | VMH11's own machine code: `smalltalk.asm` | Runs methods, adds, looks for messages, makes objects and takes them back, reads the card and the keys. And what the compiler does for each letter | 12,935 |
| **The compiler** | Short instructions of our own: `compiler.asm` | Everything else of the compiler. It comes from the card | 2,900 in RAM |
| **The library** | Smalltalk: `LIBRARY.ST` | 31 classes with 457 methods: all numbers above 16,383, all rows and tables, windows and processes, the editor, files, images | 23,600 in RAM |

`LIBRARY.IM` is what memory looks like when all of that is there: a picture of 24K, and behind it the texts of the methods, so that `show:` finds them. Power-on copies the picture into RAM, and that is all. So there is no difference between the library and what you make: `save:` writes the same kind of file.

### What a thing is

Every value is **one word of 16 bits**.

| | |
|---|---|
| Odd | A whole number: twice itself, and 1. So 3 is 7, and -1 is $FFFF. That is why small ones go to 16,383 and no farther |
| Even | The address of an object. 0 is `nil`, 4 is `true`, and 8 is `false` |

A number needs no memory at all, then. And one look at the lowest bit says what it is.

An object in memory is the number of its class (a byte), its size (a byte), and its fields. An Account with 130 in it:

```text
$25       its class: number 37
$02       its size: twice the number of fields. Bit 0 is the collector's
$05 $01   balance: $0105 is 261, and that is twice 130 and 1
```

### What a method becomes

The compiler turns a method into bytes. This is the method that is used to compare languages:

```text
fib: n
	n < 2 ifTrue: [^n].
	^(self fib: n - 1) + (self fib: n - 2)
```

It has 22 bytes:

| Bytes | | |
|---|---|---|
| `00` | | It has no variables of its own |
| `05` | Load n | |
| `51` | Put it on the stack, and load 2 | |
| `9B AF 02` | Less? If not, go on 2 bytes behind this | `<` and `ifTrue:` have become one code. No message is sent |
| `05 B7` | Load n. Give it back as the answer | `^n` |
| `04` | Load self | |
| `31 A3 02` | Put it on the stack, load n, and take 1 away | A 1 is stored as 2, for a number is twice itself |
| `A6 C4` | Send message $C4, with one thing | `fib:` is message number 196 |
| `30 31 A3 04 A6 C4` | The same with self, n and 2 | |
| `85` | Add | |
| `B7` | Give that back | |

**Each byte is a place in the ROM.** VMH11 has an instruction, `DISP`, that jumps to the place whose number is in a byte. So the byte `85` is not looked up in a table. It **is** the address of the lines that add, and from one code to the next it takes 8 steps, some millionth of a second.

`+`, `<`, `at:`, `value` and some others, 22 in all, have a code of their own. If the things they meet are not small numbers, or not an Array, they turn into an ordinary message on the spot. That is how `16383 + 1` works: the ROM sees that it does not fit, puts both back, and sends `+`. The library does the rest, on paper as it were, with two decimal digits in a byte.

### How a message finds its method

That is what a Smalltalk does all day. The receiver has a class, the message has a number.

1. Both numbers together (class XOR message) point to one of 256 places in a table. If this class and this message are there, so is the method's address. **That is nearly always so.**
2. If not, the ROM goes along the list of all methods for this message, and looks for one of this class. If there is none, it looks for the class above it, and so on up to `Object`. What it finds goes into the table.
3. If there is none at all, the object gets `doesNotUnderstand:` with the name of the message.

### The stack

The arguments and variables of the methods under way lie on a stack of 256 words. When a program is deeper than that, the older part is put away as an object in memory, and comes back when it is needed. So 1,000 calls within each other are no trouble.

That a process is a **stack that is put away** follows from it: to change from one to another, the ROM puts this one's stack into an object and takes out the other's. All else about processes, the queue, the windows, who has the keys, is Smalltalk, in the class `Scheduler`.

### Memory is taken back by itself

Nobody has to give an object back. When memory is used up, the ROM goes through everything that can still be reached: from the names, from the stack, and from there on to whatever those hold. Each gets a mark. What has none can be reached by nobody, and is free again. That takes 0.06 to 0.3 seconds, and it comes only when all of memory was used.

Two things are never taken back until RESET: a new name, and the old codes of a method that was changed.

### A mistake is a message too

If something goes wrong, the ROM sends `nil` the message `stopped:`, and the library says what happened and lists the methods. You could change that as well.

## The numbers

Measured on the model of the machine, at 7.3728 MHz. It has not run on the real board yet.

| | |
|---|---|
| Two small numbers added, with the loop around it | 45 µs |
| `T new fib: 15`, 1,973 calls | 0.120 s |
| `20 factorial` | 0.12 s |
| `100 factorial`, 158 digits | 3 s |
| A typed line, from Enter to its answer | 2 to 10 ms |
| A method of 150 letters, compiled | 34 ms, and 0.2 s until it is on the card |
| Memory taken back | 0.06 to 0.3 s. 1 s at the worst that was found |
| A change from one process to another | 2 ms |
| A program is read from the card | 2 s for 4K, 7 s for 10K |
| Power-on until the prompt | 2 s with the library, 3 s with a small image |
| In the editor: a letter, an arrow | 8 ms, 3 ms |
| Enter, undo or a cut in a method of 11 lines, or an arrow while something is marked | 0.1 s |
| ROM | 13,237 bytes. 3,147 are free |
| RAM free at the prompt | 28,052 bytes |

| It cannot be more than | |
|---|---|
| A method | 246 bytes of codes, with the texts in it. "too long. Make two methods of it" |
| `ifTrue:` within `ifTrue:` | 7 |
| Blocks within blocks | 4 |
| Classes, and names that you give at the prompt | 219, both together |

## What is not here

| | |
|---|---|
| Fractions, and numbers with a point | Count in cents |
| Methods for a class itself, as `Dog named: 'Rex'` | `Dog new name: 'Rex'` |
| A mouse, menus and pictures | It is a terminal |
| Exceptions with classes | `ifError:` |
| `initialize` | It is called `new` here: [step 7](#7-a-kind-of-thing-of-your-own) |
| `Semaphore new: 1`, `OrderedCollection`, `printNl`, `Transcript cr` | `Semaphore new count: 1`, `List`, `print`, `Transcript newLine` |

Its form is that of Tim Budd's *Little Smalltalk*, which is in the public domain, and whose third version was a great help. His book, *A Little Smalltalk* (1987), is still the best way to see how small such a thing can be. The code is ours.

## Testing it

```text
python3 tools/harness_smalltalk.py '3 + 4' '#(3 1 2) sort'       type at it, on the model
python3 tools/test_smalltalk.py                                 what it prints, and every byte of its memory
python3 tools/test_smalltalk_programs.py                        the programs, and every example on this page
```

A second Smalltalk, [`tools/ref_smalltalk.py`](../tools/ref_smalltalk.py) in Python, does everything that the ROM does, and memory has to be the same to the byte afterwards. What the library works out is compared with something else, for both run the same library.
