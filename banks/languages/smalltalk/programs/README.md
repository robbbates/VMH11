# Smalltalk programs

They are on the page's card, and its list runs them. On the machine: copy the `.ST` files into the card's folder `ST`, beside `LIBRARY.IM`, and type `Smalltalk read: 'NAME.ST'`. How to start each one is in its first lines too.

| File | What it is | How it starts | By |
|---|---|---|---|
| `ANIMALS.ST` | It guesses your animal, and learns it if it cannot | `zoo := Animals new`, and `zoo play` | ours |
| `ROOMS.ST` | A small adventure. You can build new rooms while you play it | `house := Adventure new`, and `house play` | ours |
| `ANTS.ST` | Twelve ants, each a process, and the heaps that they make | `[Meadow new ants: 12] forkWide: 'ants'` | ours |
| | The same on a field twice as big, and an ant puts its crumb down only where two others are: Robb Bates' idea | `[Prairie new ants: 20] forkTall: 'fussy ants'` | ours |
| `PHIL.ST` | The dining philosophers | `[DiningPhilosophers new diners: 5 dine: 4] fork: 'philosophers'` | Tim Budd |
| `LIFE.ST` | Conway's game of life | `GameOfLife new run` | Julien Delplanque |
| `ELIZA.ST` | She listens to you, and understands nothing | `eliza := Eliza new`, and `eliza talk` | brackendev |
| `FOUR.ST` | Four in a row | `game := ConnectFour new`, and `game play` | W. Gerbert |
| `MINES.ST` | Minesweeper | `MineField new play` | Julien Delplanque |
| `MAZE.ST` | Mazes, dug in two ways, and the shortest way out | `maze := Maze new wide: 14 high: 9`, and `maze solve` | Sam Wilson, for Flux Federation |
| `QUEENS.ST` | Eight queens on a chess board, all 92 ways | `Queens new show: 8` | Tim Budd |
| `TURING.ST` | A Turing machine, with the busy beaver | `Turing new beaver` | Jan Gray |
| `SHOP.ST` | An ice cream shop for one evening: do more chairs pay? | `IceCreamStore new chairs: 15` | Tim Budd |
| `blackjack/BLACKJCK.ST` | Blackjack | `Blackjack new play` | Greg Donald |

To learn how Smalltalk is meant to be used, read `ANIMALS.ST` first: 90 lines, and three kinds of object that all understand `play`. Then `QUEENS.ST`, in which nobody is in charge.

`python3 tools/test_smalltalk_programs.py` plays all of them.

## The authors' own words

What was changed is in the first lines of each file.

**`PHIL.ST`, `TURING.ST` and `SHOP.ST`**, from Tim Budd's Little Smalltalk, version 1: `tests/phil.st`, `tests/turing.st` and `tests/sim2.st`. He says:

> The source code for the Little Smalltalk System may be freely copied provided that the source of all files is acknowledged and that this condition is copied with each file.
>
> The Little Smalltalk System is distributed without responsibility for the performance of the program and without any guarantee of maintenance.

**`QUEENS.ST`**, from his Little Smalltalk 3, `queen.st`. The manual says:

> The Little Smalltalk system is entirely public domain, and any user is free to redistribute it in any fashion they wish.

**`LIFE.ST`, `ELIZA.ST`, `FOUR.ST`, `MINES.ST` and `MAZE.ST`** have the MIT licence, and its whole text is in each file:

| File | From | Whose |
|---|---|---|
| `LIFE.ST` | <https://github.com/lp-smalltalk/game-of-life> (7f82d64) | Copyright (c) 2019 Julien Delplanque |
| `ELIZA.ST` | <https://github.com/brackendev/eliza-smalltalk> (f1b6bfc) | Copyright (c) 2018-2020 brackendev |
| `FOUR.ST` | <https://github.com/wgerbert/c4game> (746758a) | Copyright (c) 2020 wgerbert |
| `MINES.ST` | <https://github.com/juliendelplanque/minesweeper> (19e9854) | Copyright (c) 2016 Julien Delplanque |
| `MAZE.ST` | <https://github.com/samWson/mazes-for-programmers> (5fbbde4) | Copyright (c) 2019 Flux Federation Ltd |

> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files
> (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge,
> publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so,
> subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
> MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE
> FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION
> WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

**`blackjack/BLACKJCK.ST`**, from <https://github.com/gdonald/blackjack-st> (f162acb), has the GNU General Public License, version 2. It is in [`blackjack/LICENSE.txt`](blackjack/LICENSE.txt), and holds for that one file only.
