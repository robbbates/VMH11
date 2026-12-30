# Handoff: Prolog

The prompt is stage-prolog.md. The branch is `claude/epic-gauss-vme1zy`, and its pull request goes into `main`.

## Where it stands

| Step | |
|---|---|
| 1. The design, in writing | **Done**, below |
| 2. Terms, reading, writing, rules, coming back, the dialogue | **Done.** The family and the map run, on the page too |
| 3. The rest of the predicates, grammars, the card, `trace` | **Done.** The collector too |
| 4. The programs, the page, the manual | **Done:** 21 programs, all in the page's menu, and [`docs/prolog.md`](../docs/prolog.md) |
| 5. Speed | **Done**, [below](#speed) |

It is finished, and 7 bytes of the ROM are free. **For the hardware session:** the numbers for `docs/benchmarks.md` are under [Speed](#speed), and `docs/decisions.md` has nothing about Prolog yet: [the design](#the-design) has the reasons.

## The design

Written before the code, on 30 December 2026.

### 1. What a term is

A term is one word of 16 bits. Its top two bits, and its bottom one, say what it is:

| High byte | Bit 0 | What it is |
|---|---|---|
| `$00` | | **Nothing yet.** A cell that holds this is a variable without a value |
| `$01`-`$3F` | 0 | An atom: the address of its 8 bytes in the table of symbols |
| `$01`-`$3F` | 1 | A functor, `f/2`: the address of its 8 bytes, and 1. It is never a term by itself, but the first word of one |
| `$40`-`$7F` | | A small whole number, -8192 to 8191 |
| `$80`-`$F3` | 0 | Another cell on the heap: go and look there |
| `$80`-`$F3` | 1 | Something with parts: the address of its first word, and 1 |

What has parts is a row of words on the heap: a functor, and then its arguments. **A list's pair has no functor, only its two
words:** 4 bytes and not 6. One sees which it is, for a functor is never a term. A number that does not fit into 14 bits is such a row too: a functor of
its own, and 32 bits.

So "is it a constant?" is `LDA W+1`, `JNN`: 4 steps. Two constants are the same if their two bytes are: 14 steps. To look through a variable at its value is 28 steps.

| | Gain | Cost |
|---|---|---|
| **16 bits with the kind in them** (chosen) | No memory is looked at to see what a thing is | The heap can only lie in the upper 32K, and atoms in the lowest 16K |
| Lisp's way: the first byte at the address says it | Things may lie anywhere | Every number and variable is 4 bytes, and each test costs 7 steps more |

**32 bits for whole numbers** cost some 250 bytes of ROM, and 6 bytes for each number beyond 8191. 12! fits, and a sum that does not fit says so, instead of being wrong.

### 2. How a clause is kept

As a row of bytes that compares and builds as it goes. Each byte is a place that `DISP` jumps to.

```
append([H|T], L, [H|R]) :- append(T, L, R).

  LISTIN  FIRST 0  FIRST 1  UP     [H|T]      UP: back out of the list
  FIRST 2                          L          the first time a variable comes: it takes what is there
  LIST    AGAIN 0  FIRST 3         [H|R]      the last argument: nothing comes after it, so no UP
  NECK
  AGAIN 1  AGAIN 2  AGAIN 3        T, L, R
  EXEC append/3                    the last goal: nothing is kept
```

That is 29 bytes with its header. As a term it would be 54, and it would be copied whole at each call before the first look showed that it doesn't fit. **So the row
is smaller too, and not only faster.** The same row, run with everything unbound, gives back the term: `listing`, `clause` and `retract`
need no second copy. `findall`, `copy_term` and `throw` keep terms as such rows too, for those have to outlive coming back.

**A row, and everything else in the lower half, lies inside one page.** So the pointer to the next byte never carries. A clause of more than 240 bytes is in pieces.

### 3. How it comes back

| In RAM | What is in it |
|---|---|
| The heap, from `$8000` up | Terms. And **the trail**, the list of variables to unbind again: it really is a list on the heap, `[Var|Older]`. So it needs no room of its own |
| The stack, from `$F0FF` down | **Frames:** what is left to do after a call, with the variables that it needs. **Choice points:** the arguments, and which clause is next |
| Two pages of slots | The variables of the clause that is running. They are always at the same address, so a slot is 7 steps away |

**A frame is never changed once it is made.** After a call the slots are fetched from it, and the next call that is not the last makes a new one. That costs a few more copies
than the usual way, and saves all thought about frames that an older choice may still need.

### 4. What is given back, and when

- **The last call of a rule keeps no frame.** The frame was taken off when its last-but-one call came back.
- **Coming back** gives the heap and the stack back at once.
- **A collector** for the heap, for a loop that only goes forward would fill it after some 4,000 rounds. It marks, and then slides what is alive together. Nothing changes its order, so
  it may clean below choice points too, and it needs no second half of memory.
- **Clauses that were retracted** are given back when no choice point looks at them any more.
- **Names are never given back**, as in Lisp.
- **When it is all full,** the question ends as with Ctrl-C, and says so. A program cannot catch that: throwing something needs room too.

### 5. Which clauses are looked at

Each clause has the key of its first argument in its header: the constant, or the functor. A call skips what cannot fit, at some 45 steps each, **and looks for the next one that could before it starts.** If there is none,
no choice point is made. So `append` with a list for its first argument leaves nothing behind, and the dialogue can say that there is no other answer.

### 6. What is written in what

- **Machine code:** the rows, unification, coming back, sums, the collector, reading. Reading is a loop with a stack of its own, for no routine here can call itself.
- **Prolog, in the ROM as packed text:** everything else that can be. Writing terms, grammars, `listing`, `consult`, the dialogue itself. Packed, a character is
  some 0.6 bytes, which no machine code comes near. Power-on reads it, as Lisp's does.

### 7. What came out differently

**It did not fit as machine code.** So there are three layers, and each is smaller and slower than the one before:

| Layer | Where it runs | What is in it | A byte of ROM is |
|---|---|---|---|
| **Machine code** | ROM | Calls, unification, coming back, sums, the reader's characters | a byte |
| **The core:** byte-code of our own, `prolog-core.asm` | RAM, `$6800` | Reading lines and terms, a term into a row and back, most predicates | some 0.8 bytes in the ROM: it is packed |
| **The library:** Prolog, `LIBRARY.PL` | RAM, as rows | Writing, grammars, the card, messages, the dialogue | 0.37 of a character |

The core's instructions are places that `DISP` jumps to, like a clause's. `NATIVE r,a` in it calls a routine of the machine code. The packed part is made by `tools/squeeze.py` and
unpacked by `prolog-unpack.asm`: matches with what came before, and each choice coded by how often it went that way, as in Shrinkler and upkr. Both files say how.

**So power-on takes 9.3 seconds:** 2.7 to unpack, and the rest to read the library. It was 12.9 when all of the library was there.

**Where things are in RAM**

| | |
|---|---|
| `$0000`-`$67FF` | 128 chains of names. The names up from `$0100`; clauses and terms that are kept down from `$67FF`. Some 8.5K of it is for programs |
| `$6800`-`$7FFF` | The core |
| `$8000`-`$F0FF` | The heap up, the stack down: 28K |
| `$F100`-`$FFFF` | Tables for the reader and the operators, slots, arguments, the card's sector, messages, the lines that are typed, `$FE00` with the cells, the token |

### 8. Decisions in the open

| What | Why |
|---|---|
| `2 ** 10` is a whole number | There are no fractions |
| `print(X)` is `writeq(X)`, and <code>(a &#124; b)</code> outside a list is `(a ; b)` | A table entry less for each |
| `- = a` is taken as it stands, without brackets around `-` | Kinder, and shorter. What needs brackets is still written with them |
| `call((fail, 1))` fails, instead of complaining about the 1 | A goal is looked at when it is its turn |
| `arg(N, T, A)` gives one argument after the other if `N` is open | As SWI-Prolog does |
| A line end inside quotes is a mistake | A forgotten quote mark costs one clause, not the rest of the file |

**What was left out:** [the manual has the list](../docs/prolog.md#what-was-left-out), with the reasons, and says what was not tested.

`tools/prolog_questions.py` has every place where ours says something else than GNU Prolog, with the reason behind it.

## The files

| | |
|---|---|
| `banks/languages/prolog/prolog.asm` | The heart. It takes in `prolog-ops`, `-native`, `-sums`, `-text`, `-core`, `-boot`, `-unpack` and `-gc` |
| `prolog-names.txt`, `LIBRARY.PL` | The names of the built-in predicates and operators, and the library. `tools/prolog_strip.py` makes `prolog-library.asm` of both |
| `tools/harness_prolog.py` | Runs it on the model, with keys and a card |
| `tools/test_prolog.py`, `tools/prolog_questions.py` | The same questions to it and to GNU Prolog (`apt-get install gprolog`). `--random 150` makes up more |
| `tools/test_prolog_dialogue.py` | The programs with their questions, the dialogue, `trace`, files, Ctrl-C, memory running full, and the manual's dialogues letter by letter |
| `tools/prolog_trace.py` | Shows any question at work, an instruction at a time |

The assembler has three new things for it: `SQUEEZE`; `--pack`, which tries many orders of the pieces and takes a minute; and `--tries 4`, which does that four times side by side with other dice, and takes the smallest. `tools/build_roms.sh` uses it. **Without `--pack` some 330 bytes are lost,** which is all right while one works.

## Speed

Measured on the model, at 7,372,800 steps a second.

| | At first | Now |
|---|---|---|
| `nrev`: reversing 30 things, 496 calls | 3,850 LIPS | **4,330 LIPS** |
| Eight queens, the first answer | | 1.70 s |
| Power-on to the prompt | 12.9 s | 9.3 s |
| A program of 760 letters from the card | | 0.63 s |
| A loop of 100,000 rounds | it ran full after 2,000 | 45 s, and runs through |

**What brought it:** names are looked up once and not twice, and the letters of a name now reach all 128 chains (a register moved MAR: 505 names were on 6 of them). Frames and choice points are stored without a loop. `!` takes what nobody needs any more off the trail. The core's operands come quicker.

**What was tried and taken out again,** for less than 2%: clearing the collector's map in blocks. A `new` that forgets everything: names stay, spread over all pages, so it gained no room.

**Others, for `docs/benchmarks.md`.** All of these I have only from what the search showed of each text, and I did not read the papers themselves. bitsavers.org answered 403.

| | LIPS | From |
|---|---|---|
| micro-PROLOG on a Z80 | around 120 | Shapiro, "The Fifth Generation Project: A Trip Report", CACM 1983, [doi](https://dl.acm.org/doi/pdf/10.1145/358172.358179) |
| Prolog on a microcomputer | 10 | Colmerauer, "Prolog in 10 figures", CACM, December 1985, [doi](https://dl.acm.org/doi/pdf/10.1145/214956.214958) |
| MU-Prolog, C-Prolog, on a VAX | 1,500 and 2,000 | [softwarepreservation.org](https://softwarepreservation.computerhistory.org/prolog/), quoting Van Roy, 1994 |
| DEC-10 Prolog, compiled, `nrev` 30 in 53.7 ms | 9,200 | Clocksin, 1983, from the same site |
| The same on a DEC 2060 | 30,000 | Shapiro, as above |
| **Ours** | **4,330** | `nrev` 30 |

Not every one of them says what program was measured.

### The bytes, as they were guessed

| Part | Guess |
|---|---|
| Rows, calls, frames, choice points | 1,700 |
| From a term to a row and back, and room for them | 1,050 |
| The collector | 550 |
| Sums, 32 bits | 850 |
| Predicates about terms and atoms | 1,000 |
| Reading | 1,400 |
| Names of 110 predicates, operators, messages | 1,150 |
| Symbols, keyboard, screen, power-on | 900 |
| The card | 800 |
| The library: 5,500 characters | 3,300 |
| Lost between places | 500 |
| **All** | **13,200** of 16,384 |

It should fit. If it does not: `sub_atom`, `setof` and the finer points of `trace` go first.

**As it came out:** machine code 7,000 with the gaps between places, the core 4,800 packed, the library with its names 4,100 packed, tables and messages 450. All of the three named are in.
