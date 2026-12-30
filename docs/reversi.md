# Reversi

ROM bank 19 plays Reversi, in the machine's own code. **It thinks while you think.** The toggles are +16, +2 and +1.

- [How to play](#how-to-play)
- [How it works](#how-it-works): [the board](#the-board), [the rows](#the-rows), [the search](#the-search), [the end of the game](#the-end-of-the-game), [on your time](#on-your-time)
- [How strong it is](#how-strong-it-is)
- [Building and testing it](#building-and-testing-it)

## How to play

You are X and begin. Type a square and Enter: `d3`. The dots are the squares that you may take. A move has to turn at least one disc of the other side: all that lie in a straight line between your new disc and another one of yours. Who cannot move passes, and the ROM does that by itself. When nobody can move, the one with more discs has won.

| Key, on an empty line | |
|---|---|
| `1` `2` `3` `4` | How long it thinks: about 2, 5, 15 or 60 seconds a move |
| `T` | Takes back your last move, and its answer. As often as you like |
| `N` | A new game |
| `S` | Changes sides. If it is your turn, it plays for you now |
| `M` | The dots go away, or come back |
| `P` | It plays against itself. Any other command stops that, and you go on with the side whose turn it is |
| `R` | You give up |
| `Esc` | It plays at once, the best it has found so far |

The square in brackets is the last move. "Thinking: depth 5" says how many moves it has looked ahead after **each** of the moves that you can make. "Ready" means that it has seen all of them to the end of the game.

If it has thought about your move for long enough already, its answer comes at once.

## How it works

The source is [`reversi.asm`](../banks/games/reversi/reversi.asm). What it has in common with chess, the keys, the line and the screen, is [`games.asm`](../banks/shared/games.asm).

### The board

A square is one byte of a page of RAM, and its row and column are the two digits of its address: d3 is row 3, column 4, so `$34`. One square to the right is 1 more, one down is `$10` more. All round the board the page holds 0, so a walk along a line stops at the edge by itself.

The address does more. To turn a disc, the machine jumps to a piece of code made for that one square, and `DISP` jumps by one byte of RAM. That byte is the square. So d3's code stands at `$1434`, and the list of discs to be turned is also the list of jumps. `tools/build_reversi.py` writes these 64 pieces.

### The rows

What is a position worth? B8Script's Reversi adds a weight for each square: a corner is good, the square beside it is bad. But the square beside a corner is only bad while the corner is empty. It is the whole row that matters.

So here nothing is worked out. It is looked up. Eight squares can look 3 × 3 × 3 × 3 × 3 × 3 × 3 × 3 = 6,561 ways, and RAM has room for a table with a number for each. There are 38 rows of three squares or more: eight across, eight down, and the slanted ones. The board is worth the sum of the 38.

To look a row up, its place in the table has to be known at any moment. A square counts 0 for O, 1 empty and 2 for X, times 1, 3, 9, 27 or 81 by its place in the row. These five add up to 242 at the most: one byte, the low half of an address. The other three squares count 1, 3 and 9 pages, the high half. No sum ever runs over from one half to the other. So a disc that is turned is four small additions, one for each row through its square.

**Who made the numbers?** The machine itself, in a way. A program on the PC with the same rows played some hundred thousand games against itself, and fitted the numbers to how the games ended. Then it played with the better numbers, and so on, until the next round brought nothing more. The ROM has them packed: a row read from the other end is worth the same, and with the colours changed it is worth as much to the other side. That leaves 7,431 numbers of five bits, in 4,954 bytes. Unpacking them takes the second after the board appears.

### The search

It is alpha-beta: "as soon as one answer shows that a move is worse than one I have, I need not look at the other answers". What makes it fast here:

| | |
|---|---|
| **No routine calls itself** | `CALL` keeps its way back in the routine's own two cells. So each depth has its own bytes in RAM, and the search is a loop that goes down and up through them. It can stop anywhere for a key, and go on, without knowing that it stopped |
| **One deeper each time** | Depth 1, 2, 3 and so on until the time is over. Each leaves the best moves in the table below, and that makes the next one quicker |
| **A table of 4,096 positions** | What was found about a position, and its best move. One position is reached in many ways |
| **Two good moves for each depth** | A move that was too good for the other side is tried first the next time |
| **A chain of empty squares** | Only those are tried, the corners first |

### The end of the game

With few squares left it looks to the very end. Then it needs no rows, only the count of discs, and a move costs a third. First it only asks who wins, for that is much faster, and then by how much. At each position with seven empty squares or more it first counts how many answers each of its moves leaves the other side, and tries the one that leaves fewest first. A corner counts as five fewer.

| Empty squares | Who wins | And by how much |
|---|---|---|
| 10 | 0.1 seconds | 0.4 more |
| 11 | 0.4 | 2 |
| 12 | 0.8 | 4 |
| 13 | 0.8 | 10 |
| 14 | mostly under 10 | 3 to 100 |

These are averages over games that were played well. Level 1 goes to the end from 12 empty squares on, level 2 from 13, level 3 from 14, level 4 from 16.

### On your time

While your line is empty it looks for an answer to each of your moves: depth 1 for all of them, then 2, and so on. The move that is best for you, as far as it can see, is kept two deeper than the others. The table of positions stays, so what it learned about one of your moves helps with the next.

A key does not break the search off. It goes on the line, and the search goes on. When you press Enter, what was found for that move is there: the answer, how deep, and how much time it took. If that was half of the level's time or more, it plays at once.

**So that no two games are alike,** the time until your first move is a die. In the first twelve moves it adds up to three quarters of a disc to what a position is worth, and the die says where.

## How strong it is

**It won 40 games of 40 against [B8Script's REVERSI](https://github.com/robbbates/B8Script/blob/main/docs/programs/REVERSI.md),** by 42 discs on average, with half a second a move and no thinking on the other's time. B8Script's had all the time it wanted, so it looked five moves ahead each time. (`tools/match_reversi.py`: 20 openings of eight moves at random, each played from both sides, on the model.)

It has not played a strong program or a strong person.

It looks at some 4,500 positions a second. In the middle of a game that is:

| Level | Time | Moves ahead |
|---|---|---|
| 1 | 2 seconds | 5 or 6 |
| 2 | 5 | 6 or 7 |
| 3 | 15 | 7 |
| 4 | 60 | 8 |

What it learned on your time comes on top of that.

## Building and testing it

```
python3 tools/build_reversi.py turn                 the 64 pieces of code: turn.asm
python3 tools/build_reversi.py rows WEIGHTS         the packed tables: rows.asm. tools/reversi_train.c makes the weights, and says how
python3 tools/asm.py banks/games/reversi/reversi.asm
python3 tools/test_reversi.py                       everything, against a plain Reversi. Some two minutes. Or one part: rules, tables, search, games, keys, commands
python3 tools/match_reversi.py --clone ../B8Script  a match, against B8Script's or against another build
```
