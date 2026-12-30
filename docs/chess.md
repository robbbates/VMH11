# Chess

ROM bank 18 plays chess, in the machine's own code. **It thinks while you think.** The toggles are +16 and +2.

- [How to play](#how-to-play)
- [How it works](#how-it-works): [the board](#the-board), [what a position is worth](#what-a-position-is-worth), [the search](#the-search), [one move, followed to its answer](#one-move-followed-to-its-answer), [on your time](#on-your-time)
- [How strong it is](#how-strong-it-is)
- [Building and testing it](#building-and-testing-it)

## How to play

You are White and begin. Type the square that a piece comes from, the one it goes to, and Enter: `e2e4`. White's pieces are the capital letters: `K` king, `Q` queen, `R` rook, `B` bishop, `N` knight, `P` pawn. For castling you type the king's move: `e1g1` or `e1c1`. A pawn that reaches the last rank becomes a queen. If you want another piece, add its letter: `e7e8n` is a knight.

| Key, on an empty line | |
|---|---|
| `1` `2` `3` `4` | How long it thinks: about 2, 5, 15 or 60 seconds a move |
| `T` | Takes back your last move, and its answer. As often as you like |
| `N` | A new game |
| `S` | Changes sides. If it is your turn, it plays for you now |
| `P` | It plays against itself. Any other command stops that, and you go on with the side whose turn it is |
| `R` | You give up |
| `Esc` | It plays at once, the best it has found so far |

The last move stands in brackets: `[ ]` where it came from, `[P]` where it went. "Thinking: depth 5" says how many moves it has looked ahead after the move of yours that it thinks likeliest. It does not say which one that is, for that would be a hint.

If it has thought about your move for long enough already, its answer comes at once. The first moves always do: it has them by heart.

All the rules are there. It says why a game is over: mate, stalemate, the same position for the third time, 50 moves without a capture or a pawn, or too few pieces for either side to win.

## How it works

The source is [`chess.asm`](../banks/games/chess/chess.asm). What it has in common with Reversi, the keys, the line and the screen, is [`games.asm`](../banks/shared/games.asm).

### The board

A square is one byte of a page of RAM. Its rank and its file are the two digits of its address: a1 is `$20`, h1 is `$27`, a2 is `$30`. One file further is 1 more, one rank further `$10` more. All the other bytes of the page hold "edge", which is neither empty nor an enemy. So a rook walks until it comes to something, and never has to ask whether it is still on the board.

A piece is `$40` for White or `$80` for Black, and a number for its kind. **That byte is also the number of a page:** page `$45` says what a white queen is worth on each square. To look it up, the machine takes the piece as the high half of an address and the square as the low half.

Each side has a list of where its pieces stand, so nobody has to search the board for them.

Is a king in check? Only the difference of two squares matters. A table says for each difference which kinds of piece could attack along it, and by which step. Most enemies are out after one look, and only for the few others the squares between are walked.

### What a position is worth

| | How it is known |
|---|---|
| **The pieces, and where they stand** | A sum that each move changes a little, and that is never counted anew. A pawn is worth about 110, a knight 319, a bishop 327, a rook 490, a queen 945 |
| **The pawns together** | One behind another, alone, side by side, and free: no enemy pawn can stop them. The two kings' ways to the free pawn that has come furthest count too |
| **A pawn that nobody can stop** | When few pieces are left, it counts how far the enemy's king has to go. If that is too far, the pawn is as good as a queen: 400 more |
| **A king that is alone** | It has to go to a corner, and the other king has to come near. Without this it could not win with a rook, for it can't see twenty moves ahead |

Each square has two numbers for each piece, one for the middle of the game and one for its end: a king hides from the queens, and walks when they are gone. Before each search the two are mixed, by how much is still on the board.

To count the pawns takes 3,600 steps, as long as all the rest of a position. But they hardly ever move. So what was found is kept, 256 times, and nine times out of ten it is there already.

**Who made the numbers?** As in Reversi, the machine itself, in a way. A program on the PC that searches just as the ROM does played some 20,000 games against itself, and fitted some 400 numbers to how they ended. The first ones were a guess. The ones it learned win 62 games of 100 against that guess.

### The search

It is alpha-beta: "as soon as one answer shows that a move is worse than one I have, I need not look at the other answers". At the end of each line it goes on with captures alone, until nothing hangs. What makes it fast here:

| | |
|---|---|
| **No routine calls itself** | `CALL` keeps its way back in the routine's own two cells. So each depth has its own bytes in RAM, and the search is a loop that goes down and up through them. It can stop anywhere for a key, and go on, without knowing that it stopped |
| **One move at a time** | Often the first or second move is so good that the others are never looked at. So no list of moves is made: the next one is found when it is asked for. First the best one from last time, then captures, then two quiet moves that were good a moment ago, then the others |
| **Captures by what they win** | A pawn that takes a queen comes first. A queen that takes a guarded pawn comes last |
| **A table of 4,096 positions** | What was found about a position, and its best move. One position is reached in many ways |
| **A narrow question** | The first move gets a number. All others are only asked "are you better than that?", and a no is quick |
| **One deeper at a check** | What comes after it is forced, so it costs little and shows a lot |
| **What it expects** | From depth 3 on it asks only whether the score is near the last depth's, a third of a pawn up or down. A narrow question is answered sooner. If it was wrong, it asks again without limits |
| **Squares that were good lately** | If a move to f5 was too good for the other side in a hundred lines, then moves to f5 come before other quiet ones |
| **Late moves, one less deep** | From the fourth move on. If one turns out to be good, it is looked at again, as deep as the others |
| **Leaving out a move** | If the other side could move twice, and it still were not enough, then the position is good enough: no need to look closely |
| **No hope** | At the end of a line, a quiet move that cannot bring as much as is missing is not looked at |

### One move, followed to its answer

White attacks the pawn on f7 with a knight and a bishop: `e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 f3g5`. What does Black do? (The ROM knows this one by heart up to White's last move, so here it thinks.)

| Depth | Its move | Worth | Positions | Time until then |
|---|---|---|---|---|
| 1 | `c6d4` | 34 | 33 | 0.02 seconds |
| 2 | `d7d5` | -60 | 966 | 0.4 |
| 3 | `d7d5` | 53 | 265 | 0.6 |
| 4 | `d7d5` | 15 | 1,348 | 1.3 |
| 5 | `d7d5` | 25 | 1,366 | 2.0 |
| 6 | `d7d5` | 15 | 4,308 | 4.6 |
| 7 | `d7d5` | 25 | 21,177 | 17 |

**Depth 1** makes each of the 28 moves, and then looks at captures alone. A knight stands well in the middle, so it likes `c6d4`. It does not see what White wants on f7: there a knight takes a guarded pawn, and at the end of a line that looks like a loss.

**Depth 2** looks at all of White's answers. After `c6d4` comes `c4f7`, check, and Black is 74 down. After `h7h6` it is 95, after `f8c5` 61. Only `d7d5` shuts the bishop's way: White takes that pawn, and has 60 more than Black. That is the least bad.

**Depth 3** begins with that move, and finds that Black takes back: `e4d5 f6d5`, and Black is 53 ahead. Now all others are only asked "better than 53?". Most of them are late moves, so they are looked at one less deep. And how good they are at depth 2 is still in the table. So 24 of them take one position each. **That is why three deep took less time than two.**

**Depth 4 to 7** find nothing better. At level 1 it stops after depth 4, for more than half of the 2 seconds is gone, and another depth would not come to its end. At level 2 it gets to depth 6. Either way it plays `d7d5`, and that is the move in the books.

After `e4d5 f6d5` it expects White to castle, or `b1c3`. The books know something wilder there: `g5f7`, a knight given to drag the king out. That pays only many moves later, and so far it does not look.

### On your time

While your line is empty, it looks for an answer to **each** of your moves, one deeper each time round. The one that was looked at least comes next. But a move that is much worse for you than your best counts as looked at deeper than it was, so it gets less time. And the likeliest one is kept two deeper than the others. The table of positions stays, so what it learned about one of your moves helps with the next.

A key does not break the search off. It goes on the line, and the search goes on. When you press Enter, what was found for that move is there: the answer, how deep, and how much time it took. If that was half of the level's time or more, it plays at once.

**So that no two games are alike,** it knows 30 openings, 194 moves in all, and the time until your first key is the die that picks among them.

## How strong it is

| Against | Time a move | Games | Won | Drawn | Lost |
|---|---|---|---|---|---|
| [B8Script's CHESS](https://github.com/robbbates/B8Script/blob/main/docs/programs/CHESS.md) at its best level, with all the time it wants | 1 second | 40 | 31 | 8 | 1 |
| Microchess of 1976 at its best level, in [ROM bank 11](apple1.md): it takes about a minute a move | 2 seconds | 16 | 16 | 0 | 0 |
| Stockfish, told to play at 1320 | 2 seconds | 40 | 31 | 2 | 7 |
| Stockfish, told to play at 1700 | 2 seconds | 60 | 29 | 4 | 27 |

Each opening was six moves at random, played from both sides, on the model. Nobody thought on the other's time.

**So at level 1 it plays at about 1700 on Stockfish's scale,** give or take 50. Stockfish had a tenth of a second a move, and its scale was made for longer games. So it is a rough idea, and no rating. More time makes it stronger: that was not measured against others. Nor has it played a strong person.

It looks at some 1,900 positions a second. In the middle of a game, over 20 positions:

| Level | It took | Moves ahead |
|---|---|---|
| 1 | 2 seconds | 3 to 5 |
| 2 | 5 | 4 to 6 |
| 3 | 16 | 5 to 8 |
| 4 | 53 | 7 to 9 |

Those are averages: a move at level 1 can take 4 seconds. Captures and checks are followed further than that. What it learned on your time comes on top.

## Building and testing it

```
python3 tools/build_chess.py numbers WEIGHTS        what the pieces are worth: numbers.asm. tools/chess_train.c makes the weights, and says how
python3 tools/build_chess.py book                   the openings: book.asm
python3 tools/asm.py banks/games/chess/chess.asm
python3 tools/test_chess.py                         everything, against python-chess and a plain search in C. About a minute. Or one part: perft, rules, search, games, keys, commands
python3 tools/match_chess.py --clone ../B8Script    a match: against B8Script's, --apple, --stockfish ELO, or another build
```
