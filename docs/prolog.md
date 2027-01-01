# Prolog

ROM bank 6 holds a Prolog. In other languages you say how a thing is to be done. Here you say **what is true**, and then you ask. The machine searches for the answer, and for the next one if you want it.

It reads what stands in a textbook: Edinburgh notation, as the ISO standard has it, with operators, lists, grammars, whole numbers of 32 bits, `assertz`, `setof`, `trace`, and files on the SD card.

This page teaches it [from nothing](#prolog-from-nothing), lists [every predicate](#every-predicate), and then tells [how it works inside](#how-it-works-inside), with one question followed from Enter to its answer. The [numbers](#the-numbers) are at the end, and so is [what was left out](#what-was-left-out).

| | |
|---|---|
| Set the toggles | +4 and +2 on, the rest off, and reset |
| It says | Nothing for nine seconds: it reads its library. Then `VMH11 Prolog`, and `?- ` |
| New here? | [Esc](start-pages.md), as the very first key, shows a page that says how to begin, and starts programs by a digit |
| You type | A question, a full stop, and Enter |
| Numbers | Whole, -2147483648 to 2147483647. A sum that does not fit says so |
| Memory | Some 8,500 bytes for clauses, and 28K for what a question needs while it runs |
| Files | `[name].` reads `NAME.PL`, `save(name).` writes it, `files.` lists the `.PL` files |
| Stop a program | Ctrl-C |

## Prolog from nothing

Twelve steps for someone who knows B8Script or BASIC. Type what follows each `?- ` and each `|: `. What comes back is shown under it.

### 1. Say what is true

A program is a list of things that are true. Each ends with a full stop. `[user].` says that you are going to type some, and `end_of_file.` that this is all.

```
?- [user].
|: likes(ada, tea).
|: likes(ada, chess).
|: likes(ben, tea).
|: likes(ben, cake).
|: end_of_file.
true.
```

`likes(ada, tea).` is a **fact**. Prolog has no idea what it means. It only knows that `likes` stands between two things, and it is you who has decided that it means "Ada likes tea". Names begin with a **small letter**, for a capital means something else, as we shall see now.

### 2. Ask

```text enter=1
?- likes(ada, tea).
true.
?- likes(ben, chess).
false.
?- likes(ada, What).
What = tea ;
What = chess.
?- likes(Who, tea).
Who = ada ;
Who = ben.
```

A name that begins with a **capital** is a **variable**: something that is not known yet. The question is then: what would it have to be, for this to be true?

After `What = tea` it waits, for there may be more. **`;`** (or the space bar) asks for the next answer. **Enter** says that this is enough. When it is sure that there is no other, it does not wait, and ends the line with a full stop.

After the first question it waited too, behind `true`: Ada likes something else as well, and whether that is tea once more it has not looked at yet. Enter, and the full stop is there.

`false.` means "that does not follow from what you told me". It does not mean that Ben hates chess.

Note that the same fact answered both questions. There is no input and no output in `likes`: you leave open whatever you want to know.

### 3. Two things at once

A comma is **and**. What do both of them like?

```
?- likes(ada, X), likes(ben, X).
X = tea ;
false.
?- likes(ada, X), \+ likes(ben, X).
X = chess.
```

The first time I typed `;`, and there was no other. Prolog only knew that there was something left to look at. `X` is the same thing everywhere in a question. `\+` is **not**: it is true if what follows cannot be shown.

A semicolon is **or**: `likes(ada, cake) ; likes(ben, cake)`.

### 4. Rules

A **rule** says that one thing is true if others are. `:-` is read as "if".

```
?- [user].
|: parent(anna, bert).
|: parent(anna, carl).
|: parent(bert, dora).
|: parent(carl, eva).
|: grandparent(X, Z) :- parent(X, Y), parent(Y, Z).
|: end_of_file.
true.
?- grandparent(anna, W).
W = dora ;
W = eva.
?- grandparent(G, eva).
G = anna ;
false.
```

"X is a grandparent of Z if X is a parent of some Y, and that Y is a parent of Z." The variables of a rule are its own. Facts and rules together are called **clauses**, and all the clauses with the same name and as many arguments are a **predicate**. Its full name is `grandparent/2`.

### 5. How it searches

There is no magic in it. Prolog does two things only: it **goes through the clauses from top to bottom**, and it **does goals from left to right**. When something does not fit, it goes back to the last place where there was another way, and takes that one. That is **backtracking**.

This is `grandparent(anna, W)`, with every step:

| | It has to show | It finds | So |
|---|---|---|---|
| 1 | `grandparent(anna, W)` | the rule: X is `anna`, and Z is W | two goals to do: `parent(anna, Y)` and `parent(Y, W)` |
| 2 | `parent(anna, Y)` | the first fact: Y is `bert`. **The second fact would fit too: it remembers that** | on to the next goal |
| 3 | `parent(bert, W)` | the third fact: W is `dora`. No other begins with `bert` | nothing is left to do: **`W = dora`** |
| | you type `;` | | back to the last place with another way: step 2. Y and W are open again |
| 4 | `parent(anna, Y)` | the second fact: Y is `carl`. No other begins with `anna` | on to the next goal |
| 5 | `parent(carl, W)` | the fourth fact: W is `eva` | **`W = eva.`** And no place is left with another way, so it is the last |

`trace` shows the same on the machine. Whatever has no value yet is shown as `_` and a number.

```
?- trace.
true.
?- grandparent(anna, W).
 call: grandparent(anna,_14)
  call: parent(anna,_182)
  exit: parent(anna,bert)
  call: parent(bert,_14)
  exit: parent(bert,dora)
 exit: grandparent(anna,dora)
W = dora ;
 redo: grandparent(anna,dora)
  redo: parent(anna,bert)
  exit: parent(anna,carl)
  call: parent(carl,_14)
  exit: parent(carl,eva)
 exit: grandparent(anna,eva)
W = eva.
?- notrace.
true.
```

`call`: it begins to look for this. `exit`: it has found it. `redo`: it goes back in, to find another. `fail`: there is none, or no more. The further a line stands to the right, the deeper it is. (Look at the last lines: `parent(anna,carl)` was the last way, so for it there is no `redo`.)

So a rule can be read in two ways: as something that is true, and as a piece of work with an order. Both are useful. If a program is right but slow, or never ends, it is the order that has to change.

### 6. A rule that asks itself

An ancestor is a parent, or a parent of an ancestor.

```text enter=2
?- [user].
|: ancestor(X, Y) :- parent(X, Y).
|: ancestor(X, Y) :- parent(X, Z), ancestor(Z, Y).
|: end_of_file.
true.
?- ancestor(anna, dora).
true.
?- findall(X, ancestor(anna, X), L).
L = [bert,carl,dora,eva].
```

This is how anything is done again and again: there is no `FOR` and no `GOTO`. A rule that asks itself needs a way to end (the first one), and each time it has to come nearer to it. If the second rule began with `ancestor(Z, Y)`, it would ask itself for ever.

`findall(X, Goal, L)` collects all answers into a list.

### 7. The same

`=` does not give a value, as in BASIC. It asks: **can these two be made the same?** If so, they are from now on.

```
?- X = tea.
X = tea.
?- tea = coffee.
false.
?- point(X, 2) = point(1, Y).
X = 1,
Y = 2.
?- line(point(1, 1), P) = line(Q, point(3, X)), X = 4.
P = point(3,4),
Q = point(1,1),
X = 4.
?- f(X, X) = f(1, 2).
false.
```

`point(1, 2)` is a **term** that holds two others: a record, as other languages say. It is not a call of anything. Nothing needs to be declared. This making the same is called **unification**, and it is also what happens between a question and a clause's head. So a rule can take a thing apart only by writing down what it looks like.

A variable gets a value once, and keeps it: there is no `X = X + 1`. It loses it only when the search goes back.

### 8. Lists

`[a, b, c]` is a list. `[H|T]` is one whose first thing is H, and T is the list of the rest.

```text enter=6
?- [a, b, c] = [H|T].
H = a,
T = [b,c].
?- [a] = [H|T].
H = a,
T = [].
?- [] = [H|T].
false.
?- [user].
|: joined([], L, L).
|: joined([H|T], L, [H|R]) :- joined(T, L, R).
|: end_of_file.
true.
?- joined([a, b], [c, d], L).
L = [a,b,c,d].
?- joined(X, [c, d], [a, b, c, d]).
X = [a,b].
?- joined(X, Y, [a, b]).
X = [],
Y = [a,b] ;
X = [a],
Y = [b] ;
X = [a,b],
Y = [].
```

"The empty list and L, joined, are L. If the first list begins with H, so does the result, and its rest is the other rests joined."

Two lines, and they join lists, take them apart, and find what was in front. That is what one gets for saying what is true and not what to do. The ROM has it already, as `append`. `member(X, L)` is there too, and [many more](#lists).

### 9. Sums

`2 + 3` is a term as `point(2, 3)` is. `is` works it out.

```text enter=8
?- X = 2 + 3.
X = 2+3.
?- X is 2 + 3.
X = 5.
?- X is 7 // 2, Y is 7 mod 2.
X = 3,
Y = 1.
?- 2 + 3 =:= 1 + 4.
true.
?- 5 is X + 2.
a variable has no value in (is)/2
?- [user].
|: fact(0, 1).
|: fact(N, F) :- N > 0, M is N - 1, fact(M, G), F is N * G.
|: end_of_file.
true.
?- fact(5, F).
F = 120 ;
false.
?- fact(12, F).
F = 479001600.
?- fact(13, F).
evaluation_error(int_overflow) in (is)/2
```

What is on the right of `is` has to be known. That is the one thing that goes only one way. To compare sums there are `=:=` (the same), `=\=` (not the same), `<`, `>`, `=<` and `>=`. Note `=<`: it is never written `<=`.

13! is too big for 32 bits, and it says so instead of giving a wrong number.

After `F = 120` it waited. Prolog had taken `fact(0, 1)` for N = 0, but the second rule fits 0 too. Only when one asks does it find that `0 > 0` is false. The next step is about that.

### 10. This way and no other

`!` is called the **cut**. It is always true, and says: now I am sure. Forget the other clauses of this predicate, and any other way to what stands before me in this one.

```
?- [user].
|: factorial(0, 1) :- !.
|: factorial(N, F) :- M is N - 1, factorial(M, G), F is N * G.
|: end_of_file.
true.
?- factorial(5, F).
F = 120.
?- X = 5, (X > 3 -> Y = big ; Y = small).
X = 5,
Y = big.
?- member(X, [3, 8, 12]), X > 5, !.
X = 8.
```

`(If -> Then ; Else)` is the usual choice, and has a cut inside.

**On this machine a cut also saves memory.** For each place that it could go back to it keeps some 20 bytes, and everything that was there at that moment. The textbooks' program for Fibonacci's numbers gets as far as `fib(12, F)` here, and then memory is full, for every `fib(1, 1)` leaves such a place behind. With a `!` in the first two rules, `fib(20, F)` is there after 17 seconds.

### 11. Grammars

`-->` makes a rule for a list of words: a sentence is a noun and then a verb.

```text enter=2
?- [user].
|: sentence --> noun, verb.
|: noun --> [the, cat].
|: noun --> [the, dog].
|: verb --> [sleeps].
|: verb --> [barks].
|: end_of_file.
true.
?- phrase(sentence, [the, cat, sleeps]).
true.
?- phrase(sentence, S).
S = [the,cat,sleeps] ;
S = [the,cat,barks] ;
S = [the,dog,sleeps] ;
S = [the,dog,barks].
?- listing(sentence).
sentence(A,B) :-
    noun(A,C),
    verb(C,B).

true.
```

The last answer shows what it really is: a clause like any other, with two arguments more. The first is the list of words that are there, and the second is what is left when the sentence has taken its own. `{ ... }` in a grammar rule is a plain goal. Programs that read are written like this: see `CALC.PL` and `TONGUE.PL`.

### 12. A program that changes itself, and files

`assertz` adds a clause while the program runs, and `retract` takes one away.

```
?- [user].
|: :- dynamic(hits/1).
|: hits(0).
|: hit :- retract(hits(N)), M is N + 1, assertz(hits(M)).
|: end_of_file.
true.
?- hit, hit, hits(N).
N = 2.
?- listing(hits).
hits(2).

true.
?- save(game).
true.
?- files.
GAME.PL
true.
```

`dynamic` says that a predicate may be empty. Without it, a question about something that nobody has told is a mistake, and not `false`. That finds many a typing error.

`save(game).` wrote every clause that you gave it to `GAME.PL`. `[game].` reads it again. **It adds its clauses to those that are there:** see [files](#files-and-programs).

Now try the programs on the page, or on the card. Each begins with three questions to ask it.

| Program | What it is |
|---|---|
| `FAMILY` | A family, and who is whose grandparent |
| `MAP` | A map in four colours |
| `ZEBRA` | Five houses, fifteen hints: who owns the zebra? |
| `QUEENS`, `KNIGHT` | Eight queens on a chess board. A knight that visits each square once |
| `HANOI`, `FARMER`, `JUGS` | Discs on three pegs. The wolf, the goat and the cabbage. 4 litres from two jugs |
| `LETTERS` | SEND + MORE = MONEY |
| `TRAINS` | The shortest way through a railway |
| `SORTS`, `NUMBERS`, `DERIV` | Four ways to sort. Primes, factors and Fibonacci's. The slope of a formula |
| `CALC`, `TONGUE` | Grammars: a sum in a text, and a small language that nobody speaks |
| `META` | Prolog in Prolog, in four clauses, and one that explains itself |
| `EXPERT`, `ELIZA`, `GUESS` | It guesses animals and says why. It listens. It learns |
| `ADVENT`, `TICTAC` | A small adventure. Noughts and crosses, and it never loses |

## Every predicate

Where a `+` stands in front of an argument it has to be known. The others go both ways: if they are known they are compared, and if they are open they get a value.

### What you type

- A question or a clause ends with a full stop, and a space or Enter after it. It can run over many lines: until the full stop comes, each new line begins with `|  `.
- A line can be 252 characters long. More are not taken. Backspace or Delete takes back the last one.
- `%` starts a comment that runs to the end of the line. `/*` and `*/` stand around a longer one.
- A **name** is a small letter and then letters, digits and `_`; or signs that go together, such as `=..` or `-->`; or anything in quotes: `'Hello there'`. A quote inside it is written twice, and `\n` is a new line.
- A **variable** begins with a capital or a `_`. `_` alone is a new one each time: something that does not matter.
- A **number** is whole. `0x1F` is one in hex, and `0'a` is the number of the letter a.
- `"abc"` is the list of the numbers of its letters, `[97,98,99]`.
- **Ctrl-C** stops whatever is running, and says `stopped`. Every clause is still there.
- Keys that are pressed while a program runs are kept, up to 255 of them.
- After an answer that may not be the last: `;` or the space bar for the next one, Enter for no more. Any other key begins the next question.

### Control

| Predicate | It is true if |
|---|---|
| `A , B` | both are |
| `A ; B` | one of them is. Coming back, the other is tried |
| `C -> A ; B` | C is, and then A. If C is not: B. Only the first way to make C true counts. Without `; B` it is false when C is |
| `\+ A`, `not(A)` | A cannot be shown |
| `true`, `fail`, `false` | always. Never. Never |
| `!` | always. It forgets the other clauses of this predicate, and other ways to what is in front of it |
| `call(G)`, `call(G, X, ...)` | G is. With X and more added behind its own arguments. A variable alone as a goal is the same |
| `once(G)`, `ignore(G)` | G is, and only its first way counts. `ignore`: always, whether G was or not |
| `forall(A, B)` | B is, for every way to make A true |
| `repeat` | always, and each time one comes back to it |
| `between(+L, +H, X)` | X is a whole number from L to H. If X is open: one after the other |
| `findall(X, G, L)` | L is the list of X for every way to make G true. It may be empty |
| `bagof(X, G, L)` | the same, but it has an answer of its own for each value of the other variables in G, and it is false if there is none. `Y ^ G`: whatever Y is |
| `setof(X, G, L)` | as `bagof`, sorted, and nothing twice |
| `catch(G, E, H)` | G is. If something is thrown in it that E fits, H is called |
| `throw(E)` | never: it goes back to the nearest `catch` that E fits |
| `halt` | never: the machine starts afresh, with everything forgotten. It takes nine seconds |

### Comparing, and what kind of thing it is

| Predicate | It is true if |
|---|---|
| `A = B`, `A \= B` | they can be made the same, and then are. They cannot |
| `A == B`, `A \== B` | they are the same already, and nothing gets a value |
| `A @< B`, `@=<`, `@>`, `@>=` | A comes before B in the order of all terms: variables, numbers, names by the alphabet, and then what has parts: by how many, by name, by the parts |
| `compare(O, A, B)` | O is `<`, `=` or `>` |
| `var(X)`, `nonvar(X)` | X has no value yet. It has one |
| `atom(X)`, `integer(X)`, `number(X)` | X is a name. A number. (There are no others than whole ones) |
| `atomic(X)`, `compound(X)`, `callable(X)` | X is a name or a number. It has parts. It is a name or has parts |
| `is_list(X)`, `ground(X)` | X is a list with an end. There is no open variable in X |

### Sums

`X is Sum` works the sum out. `=:=` `=\=` `<` `>` `=<` `>=` work out both sides and compare.

| In a sum | |
|---|---|
| `A + B`, `A - B`, `A * B`, `- A`, `+ A` | |
| `A // B`, `A / B` | Divided, towards 0: `-7 // 2` is -3. Both are the same here, for there are no fractions |
| `A rem B`, `A mod B` | What is left over, with the sign of A. With the sign of B: `-7 mod 2` is 1 |
| `abs(A)`, `sign(A)`, `min(A, B)`, `max(A, B)` | |
| `A ** B`, `A ^ B` | To the power of. B is not below 0 |
| `A /\ B`, `A \/ B`, `xor(A, B)` or `A xor B`, `\ A` | Bit by bit: and, or, one of the two, not |
| `A << N`, `A >> N` | Shifted by N bits |
| `random(N)` | A number from 0 to N - 1 |

### Terms

| Predicate | |
|---|---|
| `functor(T, F, N)` | T has the name F and N arguments. If T is open it is made, with open arguments |
| `arg(N, +T, A)` | A is the argument number N of T. If N is open: one after the other |
| `T =.. L` | L is the list of T's name and its arguments: `f(a, b) =.. [f, a, b]`. Both ways |
| `copy_term(T, C)` | C is T with new variables |
| `numbervars(T, +N, M)` | Every variable in T gets a name to be printed with: A, B, C from the number N on. M is the next number |

### Clauses

| Predicate | |
|---|---|
| `assertz(C)`, `assert(C)`, `asserta(C)` | The clause C is added behind the others. In front of them. A rule needs two brackets: `assertz((a :- b))` |
| `retract(C)` | The first clause that fits is taken away. Coming back: the next one |
| `retractall(H)` | All clauses whose head fits H. It is always true, and after it the predicate is known, though it may be empty |
| `clause(+H, B)` | There is a clause with this head and the body B. For a fact B is `true` |
| `dynamic P/N` | P may be empty. It takes a list too |
| `current_predicate(P/N)` | There is one of yours with this name |
| `listing`, `listing(P)`, `listing(P/N)` | Prints all your clauses, or those of P |
| `portray_clause(C)` | Prints C as `listing` does |

A call goes through the clauses that there were when it began. Those that are added meanwhile do not count for it, and those that are taken away are not found any more.

**Everything in the tables on this page that is written in Prolog gives way to yours.** If your program has an `append/3` of its own, that is the one that counts from then on. What is in machine code, and that is `=`, `is`, `call`, `findall`, `assertz` and the like, cannot be changed.

### Lists

| Predicate | |
|---|---|
| `append(A, B, C)` | A and then B is C |
| `member(X, L)`, `memberchk(X, L)` | X is in L. Only the first time that it is |
| `length(L, N)` | L has N things. If L is open, it is made |
| `reverse(+L, R)` | L backwards |
| `nth0(N, +L, X)`, `nth1(N, +L, X)` | X is number N of L, counted from 0, or from 1 |
| `last(+L, X)` | X is the last one |
| `select(X, L, R)` | R is L without one X |
| `delete(+L, X, R)` | R is L without anything that X fits |
| `permutation(+L, P)` | P is L in some other order |
| `max_list(+L, M)`, `min_list(+L, M)`, `sum_list(+L, S)` | The greatest, the least, the sum |
| `maplist(G, L)`, `maplist(G, L, M)` | G is true for each in L. For each in L and the one that stands at the same place in M |
| `msort(+L, S)`, `sort(+L, S)` | In order. In order, and nothing twice |

### Letters

| Predicate | |
|---|---|
| `atom_codes(A, L)`, `atom_chars(A, L)` | The name A has the letters L: as numbers, or as names of one letter |
| `char_code(A, C)` | The letter A has the number C |
| `number_codes(N, L)`, `atom_number(A, N)` | The number N is written so. If it is no number: false |
| `atom_length(+A, N)` | How many letters |
| `atom_concat(A, B, C)` | A and B joined are C. If A and B are open: every way to cut C in two |
| `sub_atom(+A, B, L, R, S)` | S is in A: after B letters, L long, with R behind it. Every way |

### Writing and reading

| Predicate | |
|---|---|
| `write(T)` | For a person to read |
| `writeq(T)`, `print(T)` | With the quotes that Prolog would need to read it again |
| `nl`, `tab(+N)`, `put_char(C)` | A new line. N spaces. One letter |
| `format(F)`, `format(F, L)` | The text F, but `~w` is the next thing in L, and `~n` a new line: `format("~w is ~w~n", [ada, 36])` |
| `read(T)` | The next term that is typed, up to its full stop. At the end of a file: `end_of_file` |
| `get_char(C)`, `get_code(C)` | The next letter, or its number. At the end: `end_of_file`, or -1. What is left of the line with your question comes first: its Enter |
| `op(P, Type, Name)` | Name is an operator from now on. P is how loosely it binds, 1 to 1200, and Type is `xfx`, `xfy`, `yfx`, `fy` or `fx`. 0 for P: no more |

These are there from the start. What stands higher binds more loosely:

| | | |
|---|---|---|
| 1200 | xfx, fx | `:-` `-->`, `:-` `?-` |
| 1150 | fx | `dynamic` |
| 1100 | xfy | `;` |
| 1050 | xfy | `->` |
| 1000 | xfy | `,` |
| 900 | fy | `\+` |
| 700 | xfx | `=` `\=` `==` `\==` `@<` `@>` `@=<` `@>=` `is` `=:=` `=\=` `<` `>` `=<` `>=` `=..` |
| 600 | xfy | `:` |
| 500 | yfx | `+` `-` `/\` `\/` `xor` |
| 400 | yfx | `*` `/` `//` `mod` `rem` `<<` `>>` |
| 200 | xfx, xfy, fy | `**`, `^`, `-` `+` `\` |

### Grammars

| | |
|---|---|
| `A --> B, C.` | A is a B and then a C. `;`, `->`, `\+` and `!` are what they are in a rule |
| `[a, b]` in it, or `"ab"` | These words, or these letters |
| `{ G }` in it | The goal G, which takes no words |
| `phrase(G, L)`, `phrase(G, L, R)` | L is a G. L begins with a G, and R is what is left |

### Files and programs

| Predicate | |
|---|---|
| `[name].`, `[a, b].`, `consult(name)` | Reads the file `NAME.PL`: its clauses are added, and what comes after `:-` is done |
| `[user].` | The same from the keyboard, up to `end_of_file.` |
| `save(name)` | Writes all your clauses to the file, as `listing` shows them |
| `files` | The names of the files in Prolog's folder on the card, four on a line |
| `tell(name)`, `told` | What is written goes to the file, and no more |
| `see(name)`, `seen` | What is read comes from the file, and from the keyboard again |

A name can have 12 characters, small letters are taken as capitals, and with no dot in it it gets `.PL`. **A file that is read replaces:** a predicate that has clauses in the file loses those that it had. So one can change a file, or type a predicate again after `[user].`, and read it once more. All of a predicate's clauses therefore have to be in one file.

The card is the one that the other ROMs use. [`sd-card.md`](sd-card.md) says how files get to and from a PC. To delete one, use [the Files ROM](files.md).

`save` writes clauses, and not `op` or `dynamic`. If your program needs those, add them to the file.

### Watching

After `trace.` every call of a predicate of yours is shown, as [step 5](#5-how-it-searches) does. `notrace.` ends it.

### When something is wrong

It says what, and in a file also in which line. Then the prompt is back, and every clause still there.

| It says | When |
|---|---|
| `there is no procedure foo/1` | Nobody has said anything about `foo` with one argument. Look for a typing error first |
| `a variable has no value in (is)/2` | A sum, or something else that needs to know, came too early |
| `foo/0 is no evaluable in (is)/2` | There is a name in a sum |
| `a is no list in sort/2`, `3 is no callable in call/1`, `3 is no atom`, `a is no integer` | It wants something else |
| `evaluation_error(int_overflow)` | A sum, or a number that was typed, does not fit into 32 bits |
| `evaluation_error(zero_divisor)` | Divided by 0 |
| `atom/1 cannot be changed in atom/1` | It is in machine code |
| `representation_error(size)` | A clause with more than 120 variables |
| `representation_error(length)` | A name of more than 250 characters, or more than 119 arguments |
| `representation_error(operators)` | 64 operators, of which 43 are there from the start |
| `operator or . expected` | Two things stand side by side: a comma is missing, or the full stop of the clause before |
| `, or closing bracket expected`, `something is missing`, `quote not closed` | A mistake in the text. The rest of the clause is passed over |
| `there is no file nofile` | |
| `existence_error(card,sd)` and others with `card`, `resource_error(directory)` | No card, or not one of ours. No room in the folder: it has 255 files |
| `failed(...)` | What comes after `:-` in a file was false |
| `memory is full` | See [below](#when-memory-is-full) |
| `stopped` | Ctrl-C |

These are the terms that the ISO standard has, in plainer words: `catch(G, error(type_error(T, X), _), ...)` works as the books say. In the place after `in` there may be a name that begins with `$`: that is what the library called to do its work. `'$codes'/2` is `atom_codes` or `atom_length`.

### When memory is full

There are two halves, and each can be full. The message is the same.

| | What is in it | How much fits |
|---|---|---|
| **The lower one**, some 8,500 bytes | Clauses, names, and what `findall` collects while it runs | About 600 facts such as `age(12, bob)`. Or eight of the programs on the page. Or 830 answers of a `findall` |
| **The upper one**, 28K | What a question needs: terms, and the places to go back to | A list of 6,100 numbers. 1,800 calls inside each other. A list of 1,400 can be sorted |

- A clause that is taken away gives its room back. **A name never does.** So after several programs one after another it is better to type `halt.` and start afresh. The page does that by itself.
- When a question fails or is done, all of the upper half is given back.
- A loop whose last goal is itself can go on for ever, if nothing is left behind where another way was open. If it runs full after a while, that is why: see [step 10](#10-this-way-and-no-other). Before it begins, Prolog looks only at the first argument to see which clauses can fit. If it is a test further in, such as `N > 5`, that tells which one is meant, the others stay open. `!` closes them.
- When little is left it gets slow, for it collects again and again. It can take half a minute before it says that memory is full.
- `catch` cannot catch it. The question ends, as with Ctrl-C.

---

# How it works inside

The sources are in [`banks/languages/prolog`](../banks/languages/prolog). `prolog.asm` is the heart, written to be read from the top. This part is the map to them.

## Three layers

| Layer | Written in | What is in it | Bytes of ROM |
|---|---|---|---|
| **The machine code** | VMH11's own | Calls, making things the same, going back, sums, letters, the card. Nearly all of a program's time goes here | 7,000 |
| **The core** | An instruction set of our own: `prolog-core.asm` | Reading a line and a term, making a clause of a term, most of the built-in predicates. It lies in RAM | 4,800, for 5,900 |
| **The library** | Prolog: `LIBRARY.PL` | Everything else that can be: writing terms, grammars, `listing`, reading files, `trace`, and the dialogue itself. Power-on reads it, as it reads any file | 4,100, for 11,000 letters |

Prolog written as machine code alone would not have gone into 16K. Each layer is slower than the one above it, and needs less ROM for the same work. So what a program does all the time is on top, and what happens when somebody presses Enter is at the bottom.

**The two lower ones are packed.** `tools/squeeze.py` packs them when the ROM is made, and `prolog-unpack.asm` unpacks them at power-on. Whatever has been there before is only pointed at: "11 letters, as 340 letters ago". And every yes or no in the packed text costs less than a bit if it was to be expected: the program keeps count of how often each question was answered with yes. That is how Shrinkler and upkr do it too, which pack small programs for old computers. Unpacking takes 2.7 seconds of the nine.

## What a term is

A term is **one word of 16 bits**, and its two ends say what kind it is:

| High byte | Bit 0 | |
|---|---|---|
| `$00` | | Nothing yet. A cell on the heap that holds this is a variable without a value |
| `$01`-`$3D` | 0 | A name: the address of its 8 bytes among the symbols |
| `$01`-`$3D` | 1 | A functor, such as `parent/2`: its 8 bytes, and 1. It is never a term by itself, but the first word of one |
| `$40`-`$7F` | | A small number: 14 bits, -8192 to 8191 |
| `$80`-`$F0` | 0 | Another cell on the heap: look there |
| `$80`-`$F0` | 1 | Something with parts: the address of its first word, and 1 |

What has parts is a row of words on the heap: the functor, and then the arguments. A pair of a list has no functor, only its two words, and one can tell, because a functor is never a term. A number beyond 14 bits is a row with a functor of its own and 32 bits. All of this lies at even addresses: that is why bit 0 is free to say something.

This is how `f(X, [a, 300])` can lie there:

```
the term      $8001     something with parts, at $8000

$8000         f/2       its functor
$8002         $0000     X: nothing yet
$8004         $8007     something with parts, at $8006
$8006         a         no functor: so this is a pair. The first thing,
$8008         $800B     and the rest: one more pair, at $800A
$800A         $412C     300: $4000 and 300
$800C         []        and no more
```

**The gain is that a term can be judged without looking at memory.** Is it a constant? `LDA W+1` and `JNN`: 4 steps. The price is that names can only lie in the lowest 16K, and the heap only in the upper 32K.

## What a clause is

A clause is not kept as a term. It is a row of small instructions, each of which is **a place that `DISP` jumps to**: the instruction set's own way to go on by a byte in RAM. This is `grandparent(X, Z) :- parent(X, Y), parent(Y, Z).`, as it lies at `$31C4`:

```
1A 08 00 00 00 00   26 bytes long. A clause. No other after it. Its first argument may be anything
20 00               FIRST 0           the first argument, for the first time: slot 0 takes what is there (X)
20 01               FIRST 1           the second: slot 1 takes it (Z)
E2                  NECK              the head fits. From here on arguments are built
40 00               AGAIN 0           X
20 02               FIRST 2           Y: a new variable
23 03 F9 10         CALL 3, parent/2  the first goal. After it, three slots are still needed
40 02               AGAIN 2           Y
40 01               AGAIN 1           Z
43 F9 10            EXEC parent/2     the last goal: nothing has to be kept for after it
```

And `parent(anna, bert).`:

```
0E 08 68 31 E8 10   14 bytes. A clause. The next one is at $3168. Its first argument is anna ($10E8)
61 E8 10            CONST anna
61 F0 10            CONST bert
04                  PROCEED           done
```

**The same instructions compare and build.** In the head they look at what the caller has put into the arguments. If there is a variable without a value, they turn round and build what should have been there. After `NECK` they build the arguments of the next goal. So `FIRST`, `AGAIN`, `CONST`, `LIST` and `STRUCT` are each written once, with a cell `MODE` that says which.

| | Gain | Cost |
|---|---|---|
| **Rows of instructions** (chosen) | 26 bytes and not 36, and a call that does not fit is over at the first word that is wrong | A clause has to be turned into a row, and `listing` back into a term. Reading a program takes longer |
| Clauses as terms | Nothing to translate | Each call would copy the whole clause before it knows whether it fits |

`listing`, `clause` and `retract` run the same row with everything open, and out comes the term. So there is no second copy.

**A row lies inside one page.** Then the address of the next instruction is one `INC`, and never a carry. A longer clause is in pieces.

## The stack: what comes next, and where to go back to

| On the stack | Made when | What is in it |
|---|---|---|
| **A frame**, 7 bytes and 2 for each slot | a goal is called that is not the last | Where the clause goes on, the frame before this one, what `!` goes back to, and the variables that are still needed |
| **A choice point**, 17 bytes and 2 for each argument | more than one clause may fit | The arguments, which clause is next, and where the heap, the stack and the trail were |

**The trail** is a list of the variables that got a value and were older than the newest choice point. Going back means: take the choice point, open the variables on the trail again, set the heap and the stack back to where they were, and try the next clause. Whatever was built since then is gone at once, and nobody has to collect it. The trail lies on the heap as an ordinary Prolog list, so it needs no memory of its own.

**A frame is never changed once it is made.** An older choice may still need it as it is. In most Prologs that takes a second stack and a good deal of care. Here, the slots of the clause that runs are not on the stack at all: they are in two pages at fixed addresses, 7 steps away. A frame is made of them before a call, and they are filled from it after.

**No choice point is made if none is needed.** The row's header has the first argument: the constant, or the functor. A call goes along the clauses and skips what cannot fit, 45 steps each, and **looks for the next one that could before it begins with the first.** If there is none, nothing is left behind. That is why the answer to `append([a], [b], L)` has a full stop, and it is what keeps loops from filling memory.

**The last goal leaves nothing.** `EXEC` makes no frame. So a clause that ends by calling itself is a loop, and not a tower.

## `grandparent(anna, W)`, from Enter to the answer

With the family of [step 4](#4-rules). `python3 tools/prolog_trace.py -f FILE.PL 'grandparent(anna, W).'` prints this, an instruction at a time, for any question. With `--core` it shows the core's routines too. The numbers are the steps of the machine since Enter.

**1. The line.** The core's `K_RDL` has put each key into the line's page as it came, and shown it. Enter ends that, and the reader, which was waiting for a letter, gets its first: `g`.

**2. Reading.** `TOKEN` takes the letters up to the bracket, and `INTERN` looks the name up: 128 chains, and the letters say which. It is there. The bracket follows with no space, so this has arguments, and each is a term: `PARSE` begins anew for it.

A routine cannot call itself on VMH11, for `CALL` keeps the way back in cells of the routine's own. So in the core `DO` and `BACK` have a small stack for that, and what waits for an inner term goes on the work stack: how loosely the outer one may bind, and what comes next.

`anna` is a name. `W` is a variable: it gets a cell on the heap, and `W = that cell` goes on a list, for the answer. After the closing bracket the three words `grandparent/2`, `anna` and the cell of `W` become a term. Then the reader looks for an operator, finds the full stop, and gives the term back. **59,000 steps, 8 thousandths of a second.** 13,000 of them were for the new name `W`, most of those to find room for it.

**3. The dialogue** is Prolog. This is the clause of the library that runs now, a little shortened:

```
$do(G, V) :- $cp(B), call(G), $cp(C), $show(V), $end(B, C).
```

`$cp` says which choice point is the newest: once before your question and once after it. If they are the same, there is no other answer.

**4. The question.** From here on each line is one instruction. (`P_USER` is where every predicate begins that is made of clauses.)

```
 step   instruction              what it does
62272   P_USER  grandparent/2    one clause, and no other: no choice point
62570     FIRST 0                compares: slot 0 = anna
62642     FIRST 1                slot 1 = the cell of W
62714     NECK                   from here on it builds
62737     AGAIN 0                argument 1 = anna
62817     FIRST 2                argument 2 = Y, a new cell on the heap
62948     CALL 3, parent/2       a frame: what comes after this, and slots 0 to 2
62996   P_USER  parent/2         the first argument is anna. The first clause fits, and the second could:
                                 A CHOICE POINT, which says: next is the second
64375     CONST anna             compares: the same
64475     CONST bert             the argument is open: Y = bert. It is older than the choice point: so on the trail with it
64759     PROCEED                done: the slots come back from the frame
64994     AGAIN 2                argument 1 = Y: bert
65074     AGAIN 1                argument 2 = W
65154     EXEC parent/2          the last goal: no frame
65193   P_USER  parent/2         the first argument is bert. The first two clauses are skipped, the third fits, and the fourth
                                 does not: no choice point
65734     CONST bert             the same
65834     CONST dora             W = dora. On the trail
66118     PROCEED                done: back to $do
```

**3,846 steps for the whole question: half a thousandth of a second.**

**5. The answer.** `$cp` finds another choice point than before, so there may be more. `$show` writes the name `W`, ` = `, and the value: in Prolog, for a term can be anything, with operators and brackets. That takes longest of all, 68,000 steps. Then `$end` waits for a key.

**6. `;`** makes `$end` fail. That goes back to the newest choice point: `parent(anna, Y)`. `dora` and `bert` go out of their cells, the heap and the stack are as they were at step 62996, and it goes on with the clause `parent(anna, carl)`. It is the last that can fit, so the choice point is taken off first. `carl` leads to `eva`, and now `$cp` says that nothing is left: a full stop, and no waiting.

From Enter to the answer: 135,000 steps, 0.02 seconds.

## The collector

Going back gives everything back at once. But a loop that only goes forward never goes back, and it leaves some bytes on the heap each round. When the heap and the stack have come close to each other, whatever nobody can reach is thrown out:

1. **Mark.** From the arguments, the trail, and every frame and choice point, each word is followed to what it leads to. A map with a bit for each word of the heap says what was reached. The map lies in the gap between the heap and the stack: that is why it begins while 3,500 bytes are still free.
2. **Count.** Everything will slide down to the start of the heap, in the order in which it lies. The new address of a word is where the heap begins, and 2 for each mark before it. A table has the sum for each half page, so only the last few have to be counted.
3. **Slide.** Every word is stored again, with its new address.

**The order stays as it was.** That matters, for "older" is "lower" here: a choice point knows by one address what is older than itself. So it cleans below choice points too, and it needs no second half of memory to copy into.

If it runs and there still is no room, memory is full.

Clauses that are taken away stay where they are until nobody can be looking at them: a call may be in the middle of them. After 64 of them, or when there is no room, the core goes through all frames and choice points, and gives back whatever none of them points at.

## Tricks worth knowing

Each is explained again in the source where it is used.

- **The byte of an instruction is its address.** `DISP` jumps to a place by a byte in RAM. So neither a clause nor the core needs a table, or a loop that looks at what comes next: each instruction ends with the jump to the following one.
- **A symbol says itself how it is called.** Its byte 5 is a place: `P_USER` for what is made of clauses, its own code for what is built in, and `P_UNDEF` if nobody has said anything about it. No test for any of the three.
- **A variable that is made equal to another: the younger points at the older.** So nothing old ever points at something newer that going back would take away.
- **A term becomes a row in two passes with one routine.** The first only counts, and while it does, each variable gets its number written into its cell, with the high byte `$3E`, which no term has. The trail remembers those cells, and going back cleans them.
- **An open question for the reader:** `- 1`, `-1`, `a - 1` and `- (1)` are four things. Whether a sign belongs to the number depends on whether a value or an operator may stand there, and on whether a space follows.
- **Errors come as in the books, but are made in the library.** The machine code calls `$err` with a number and the thing that was wrong. The library makes the term of it that the ISO standard has, and throws it.
- **`trace` costs one test in each call.** The cell `TRACE` is 0, or says how deep it is. If it is not 0, the call goes to `$trace(Goal)` in the library, which prints and calls it again.
- **What runs full gives up everything at once.** The question ends, the stack and the heap are emptied, and with them everything that was held. That needs no memory at all, which is why it always works.

---

# The numbers

## Memory

| Address | What is there |
|---|---|
| `$0000`-`$00FF` | 128 chains, to find a name by its letters |
| `$0100` up | Symbols, 8 bytes each: 509 after power-on. Never given back |
| up to `$67FF`, growing down | Clauses, the letters of names, and what `findall` has found. 8,500 bytes are free between the two |
| `$6800`-`$7FFF` | The core |
| `$8000` up | The heap |
| `$F0FF`, growing down | The stack |
| `$F100`-`$F7FF` | What kind of letter each is. The slots, the arguments, the operators |
| `$F800`-`$FBFF` | A sector of the card. A page of scratch. Messages |
| `$FC00`, `$FD00` | The line that is typed, and keys that wait |
| `$FE00` | The machine's registers and all other cells, and the UART |
| `$FF00` | The name that is being read |

## Speed

7,372,800 steps are a second. One call takes some 1,700 of them.

| | Seconds |
|---|---|
| Power-on to the prompt | 9.5 |
| `X = f(1).`, from Enter to the next prompt | 0.09 |
| A loop that counts down from 1,000 | 0.35 |
| `fib(15, F)` with cuts: 1,973 calls | 1.5 |
| `FAMILY`: `grandparent(anna, Who)` | 0.02 |
| `ZEBRA`: who owns it? | 0.33 |
| `QUEENS`: eight of them, the first way | 1.5 |
| `LETTERS`: SEND + MORE = MONEY | 2.9 |
| `KNIGHT`: 25 squares, and drawn | 3.6 |
| `NUMBERS`: the primes up to 100 | 0.53 |
| Reading a program of 760 letters from the card | 0.63 |

**The usual measure** is reversing a list of 30 with `append`, 496 calls: **4,390 LIPS**, logical inferences per second. For comparison, as others have reported it: micro-PROLOG on a Z80 some 120, C-Prolog on a VAX some 2,000, and the compiler on the big DEC-10 some 9,000. (As reported by others, and not measured here.)

A loop of 100,000 rounds runs through: 45 seconds, and memory stays as it was.

## What was left out

| | Why |
|---|---|
| Fractions, and so `/` that gives them, `sqrt`, `sin`, `pi` | A second kind of number, everywhere |
| `current_op`, `succ`, `gcd`, `keysort`, `number_chars`, `abolish`, `write_canonical`, `prefix`, `sublist`, `0b101` | No room. Most are one line of Prolog: `succ(X, Y) :- Y is X + 1.` |
| `expand_term`, and more than one thing on the left of `-->` | No room |
| Files with more than one open for reading, `open`, `close`, `assoc`, modules, strings as a kind of their own | They belong to larger systems |
| Deleting a file | The Files ROM does it |
| Giving names back | Something would have to know all places where a name may stand. `halt.` does it |
| Catching "memory is full" | What is thrown has to lie somewhere |
| A test for terms that contain themselves | As in nearly every Prolog. `X = f(X)` is true here, and printing it goes on until memory is full, or Ctrl-C |

Where it answers something else than GNU Prolog although both have it, `tools/prolog_questions.py` says so, question by question, with the reason. The ones that one notices: `2 ** 10` is a whole number. A goal such as `(fail, 1)` fails, where the standard wants a complaint about the 1. A clause may have more than one mistake in it, and then a second message can come from what was left of it. `X - (-2147483648)` always says that it does not fit. And a file that is read again replaces what it said before.

## Testing it

```
sh tools/build_roms.sh                      # the ROM. prolog alone takes a minute
python3 tools/test_prolog.py                # the same questions to it and to GNU Prolog
python3 tools/test_prolog.py --random 150   # and as many made-up ones of five kinds
python3 tools/test_prolog_dialogue.py       # programs, dialogue, trace, files, Ctrl-C, memory running full, and this page
python3 tools/prolog_trace.py 'X = f(1).'   # watch it at work
```

- **Against GNU Prolog 1.4.5.** 937 questions about control, terms, letters, sums, clauses, mistakes, grammars, lists, writing, operators and reading, and as many random ones as one likes. Many of those about reading and writing are from Ulrich Neumerkel's collection of cases for the ISO standard. Each place where ours says something else is written down with the reason.
- **The programs.** Each is read from a card and asked the questions that stand at its top.
- **This page.** The dialogues in the twelve steps are typed at the machine, and every letter is compared.
- **Memory.** Filled in seven ways, and each time the prompt was back and the next question right. A build that collects at **every** call answers the same questions.
- **The model watches the ways back.** On this machine a routine that is called while it is under way loses its way home, without a word. `tools/model.c` stops when one is written over.
- **On the page,** in a browser and at a phone's width: every program of the menu, a file of one's own, Ctrl-C, saving.

**What was not tested:** the real machine, for there is none yet, and with it the card at its real speed and a terminal other than the page. The card pulled out while a file is read or written. All 300 and more cases of Neumerkel's collection: I took those that fit what is here. And none of the textbooks was typed in as a whole: the programs are ours, written in their style.
