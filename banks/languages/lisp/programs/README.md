# Lisp programs

They are on the page's card, and its list runs them. On the machine: `(load "INSIDE")`, and then what stands under *How it starts*.

| File | What it is | How it starts | By |
|---|---|---|---|
| `INSIDE.LSP` | A small adventure inside a VMH11 that has stopped | `(inside)` | ours |
| `ANIMAL.LSP` | Guesses your animal, and learns | `(animal)` | ours, after the BASIC game |
| `CHASE.LSP` | Pick up the stars before the monster has you | `(chase)` | ours |
| `ELIZA.LSP` | A program that talks back | `(eliza)` | ours, after Weizenbaum's |
| `GPS.LSP` | The General Problem Solver: a hungry monkey, and a maze | `(demo)` | after Peter Norvig's |
| `GRAMMAR.LSP` | English sentences by chance, from a grammar | `(speak 5)` | after Peter Norvig's |
| `PROLOG.LSP` | A small Prolog in Lisp | `(?- (likes ada 'what))` | after Peter Norvig's |
| `EVAL.LSP` | Lisp, written in Lisp | `(lisp)` | ours |
| `DERIV.LSP` | The derivative of a formula | `(deriv '(* x x) 'x)` | ours |
| `QUEENS.LSP` | Eight queens on a chessboard | `(queens 6)` | ours |
| `HANOI.LSP` | The Towers of Hanoi | `(hanoi 3)` | ours |

To learn how Lisp is meant to be used, read `ANIMAL.LSP` first: a program and what it knows are both lists. Then `GPS.LSP`.

Three are written after programs in Peter Norvig's book *Paradigms of Artificial Intelligence Programming*, from <https://github.com/norvig/paip-lisp>: `gps.lisp`, `simple.lisp` and `prolog1.lisp`. This Lisp is much smaller than his, so hardly a line is the same, but how they work is his. His licence goes with them: [`NORVIG.TXT`](NORVIG.TXT).
