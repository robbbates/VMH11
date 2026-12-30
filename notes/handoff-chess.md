# Handoff: Reversi and chess

The prompt is stage-chess.md. The branch is `claude/keen-rubin-uq3vve`, and its pull request goes into `main`. How to play and how they work: [`docs/reversi.md`](../docs/reversi.md), [`docs/chess.md`](../docs/chess.md).

## Where it stands

| Step | |
|---|---|
| 1. Reversi that plays right, with levels, on your time | **Done** |
| 2. Reversi that plays well | **Done.** 40 games of 40 against B8Script's |
| 3. Chess that knows the rules | **Done.** The counts of moves are right to depth 3 from five positions, and thousands of positions agree with python-chess |
| 4. Chess that plays | **Done.** It thinks on your time, and all that can be typed is tested |
| 5. Chess that plays well | **Done.** The last ideas tried bring less than an hour of matches can tell |

## Where things are

| | |
|---|---|
| `banks/shared/games.asm` | What both games have in common: keys, line, screen, and the loop that thinks while nobody types |
| `banks/games/reversi/reversi.asm` | The ROM. `turn.asm` and `rows.asm` are written by `tools/build_reversi.py` |
| `banks/games/chess/chess.asm` | The ROM of chess. `numbers.asm` and `book.asm` are written by `tools/build_chess.py`: the openings are typed in there |
| `tools/chess_train.c` | Learns what the pieces and the pawns are worth, from games against itself. **It is also the lab:** the same search as the ROM's, with a switch for each idea, and a match of 800 games in two minutes |
| `tools/test_chess.py`, `tools/chess_ref.c` | Its tests, and the plain search that they hold the ROM's against |
| `tools/match_chess.py`, `tools/match_chess_others.py` | Its matches: against another build, B8Script's CHESS, Microchess in ROM bank 11, or Stockfish |
| `tools/harness_games.py`, `tools/games_bench.c` | A game's ROM on the model: keys in, a terminal, any routine by itself, and the whole machine kept and put back |
| `tools/match_reversi.py`, `tools/b8s_guest.c` | Matches: two builds, or B8Script's game on its own C interpreter |
| `tools/reversi_train.c` | Learns the numbers of the tables from games against itself |
| `tools/test_reversi.py`, `tools/reversi_ref.c` | The tests, and the plain search that they hold the ROM's against |

## Reversi: what each idea brought

Each was played against the version without it. "Elo" is the usual measure: +100 wins 64 of 100 games. The first ones were tried in a search in C that counted VMH11's steps, some hundreds to some thousands of games each; the last ones on the ROM in the model.

| Idea | Elo | |
|---|---|---|
| Weights and the number of moves, against weights alone | +26 | One position took twice as long |
| **The 38 rows looked up, against that** | +394 | The step that matters. In |
| Better games to learn from: rounds 2, 3 and 4 | +108, +60, +24 | In. A fifth round brought -21, so it stopped there |
| Three sets of tables, for the opening, the middle and the end | +4 | Out: three times the ROM |
| Numbers of 5 bits in the ROM, against full ones | 0 | In. 4 bits: -69. 3 bits: -128 |
| A score of one byte | +7 | In. It is less to add and compare |
| Two good moves kept for each depth | +30 | In |
| The table of positions, 4,096 places | | 2,048 lose 2, 1,024 lose 16 |
| Moves sorted by what each is worth, one deeper | -30 | Out: it costs more than it saves |
| A narrow window for all moves but the first | +17, give or take 35 | Out: too little to tell |
| To the end from 8, 10, 12 empty squares | +7, +17, +19 | In. On the ROM 11, 12, 13 and 14 are the same at level 1 |
| At the end, first the move that leaves the fewest answers | | In. At 12 empty squares a fifth faster, at 13 a quarter |

**What is left:** 137 bytes of ROM. The game cannot tell two versions apart any more by such small steps. More strength would come from better numbers in the tables (kinds of patterns that are not rows, such as the 3 by 3 corner), and there is RAM for two or three such tables but no ROM for the numbers.

## Chess: what each idea brought

Each was played against the version without it. "Give or take" is how far off the number may well be: two times in three it is no more than that.

**In the lab,** where both sides look at equally many positions, 7,000 a move, 600 to 800 games each:

| Idea | Elo | |
|---|---|---|
| **The numbers learned from its own games,** against the rough guess | +87 | In. The squares alone brought 37 of it, the pawns 50 |
| A second round of games | +5, give or take 7 | In, for it was there already. So there was no third |
| Two kings' ways to a free pawn | +38 | In, but only for the free pawn that has come furthest: all of them are +3, give or take 9 |
| Pawns side by side, or one guarding another | +22 | In |
| **One deeper at a check** | +73 | In, however often it comes in one line. A limit of one and a half times the depth: +3, give or take 10. A limit at the depth itself: -17 |
| **Captures that lose something come last** | +34 | In |
| Late moves one less deep | +12 at 7,000 positions a move, +19 at 30,000, give or take 12 | In. From the 3rd or the 6th move on instead of the 4th: -7, -16. From depth 2 on: -17 |
| Leaving out a move | 0 at 7,000 positions a move, +15 at 30,000, give or take 13 | In: it needs time to pay, so it helps levels 3 and 4 |
| Quiet moves without hope, at the last two depths | +28 | In. Margins of 60 and 150, 100 and 250, 100 and 400 are the same. At the last three depths: -7. To look first if the move gives check: -57 |
| Captures that cannot win enough, at the end of a line | | In. A pawn, two pawns, three and a half: the same |
| At the end of a line only taking back, from the 2nd or 3rd capture on | -8, -4 | Out |
| How many squares each piece can reach | +14, give or take 12 | Out. To count that would take as long as all the rest |
| Rooks on files without pawns | +8, give or take 8 | Out: the same |
| Pawns before the king | +8, give or take 8 | Out: the same. (The numbers of the squares know most of it already) |
| Both bishops | +6, give or take 6, in 2,400 games | Out: too little to tell from nothing |
| A best move looked for where the table has none | 0, give or take 10 | Out |
| **A score near the last depth's is expected,** 30 up or down | +36, give or take 7, in 1,600 games | In. 20: +44, 15: +14, 60: +13. In the ROM at equal time +42, give or take 22 |
| **Quiet moves to squares that were good lately come first** | +17, +22, +25 at 2,500, 7,000 and 25,000 positions a move | In. It costs 5 of 100 in speed, and in the ROM at 0.7 seconds a move it could not be told from nothing: -7, give or take 17. Without the hour that says since when a square is good, only +13 |
| The table of positions keeps the deeper one of two that want the same place | -6, give or take 12 | Out |

**On the ROM in the model,** with equal time:

| | |
|---|---|
| All ideas of the search on, against all off, in step 4 | +120 |
| The learned numbers and the pawns, against step 4's ROM | +81: 107 won, 32 drawn, 61 lost at half a second a move |
| A narrow question first, against the ROM without it (and some speed) | +42, give or take 22 |
| **All of step 5, against step 4's ROM** | **+160: 131 won, 24 drawn, 45 lost at a second a move** |
| All ideas of the search on, against all off, at the end | +223: 85 won, 18 drawn, 17 lost at a second a move |

**Speed is strength too.** A position takes some 3,900 steps, so it is some 1,900 a second. The pawns take 3,600 steps by themselves, but that is needed for one position in nine. Counted with loops over the pieces, they took twice as long. A bit for each pawn, and a table for each question, brought that down.

**What is left:** 2,524 bytes of ROM, and no whole page of RAM. All settings of the search have been tried up and down, and none moves the result by more than the matches can tell. More strength would come from speed (a third of the time goes into finding captures and into asking who attacks what), or from a score that knows more and costs no more.

## Found on the way

- **A name that was two things.** `QUIET1` was a margin and a label too, and the assembler quietly took the label. So how much a quiet move may hope for depended on where some code lay in the ROM, and every build played a little differently. All tests passed, for the search was as good as before. It came out only when two builds that should have looked at the same positions did not. `tools/asm.py` now refuses such a name.
- **A king alone was never mated** with rook or queen: the search can't see that far, and all moves looked alike to it. Now such a position has numbers of its own.

- **RAM is junk when the power comes on,** and the two good moves of each depth were taken out of it: a move to a square that is none. They are cleared now.
- **Whoever writes on the screen takes keys in as well,** so a key can lie in the ring where the search does not look. After each line that it writes, THINK looks there too.
- **The model's bench said "fault" once in a billion steps,** and the ROM was right: going back to a kept moment forgot which instruction had come last.
- **The count of discs left its old last digit standing** when a game of many discs was followed by a new one. The rest of the row is cleared now.
