# Forth programs

They are on the page's card, and its list runs them. On the machine: copy the `.FTH` files to the card, here and in [`../library`](../library), and type `INCLUDE NAME.FTH`.

| File | What it is | How it starts | By |
|---|---|---|---|
| `TT.FTH` | Tetris | `tt` | Dirk Uwe Zoller, 1994 |
| `NIBBLES.FTH` | A snake | `NIBBLES` | Ben Hoyt |
| `WUMPUS.FTH` | Hunt the Wumpus | `play` | Anthony C Howe |
| `WARRIOR.FTH` | A dungeon of twelve levels. You write the word that walks through it | `HELP`, and `PLAY BRAIN` | after John Earnest's Forth Warrior |
| `LIFT.FTH` | A lift with eight floors, and people who call it | by itself | Francois Laagel |
| `ROOMS.FTH` | A small adventure, and the 30 lines of language that it is written in | by itself | ours |
| `LIFE.FTH` | Conway's game of life | by itself, and then `GLIDER LIVE` | ours |
| `QUEENS.FTH` | Eight queens, all 92 ways | by itself | ours |
| `HANOI.FTH` | The towers of Hanoi | `4 HANOI` | ours |
| `MANDEL.FTH` | The Mandelbrot set, in whole numbers | by itself | ours |
| `MORSE.FTH` | Morse code, from a table that reads like what it means | `MORSE HELLO` | ours |
| `SIEVE.FTH` | BYTE's benchmark | by itself | ours, after Jim Gilbreath's |
| `EDIT.FTH` | An editor for blocks, on the whole screen | `1 EDIT` | ours |

To learn how Forth is meant to be used, read `MORSE.FTH` first, and then `ROOMS.FTH`.

## The authors' own words

**`TT.FTH`**, from gforth 0.7.3. In the file, and it stays there:

> Please copy and share this program, modify it for your system and improve it as you like. But don't remove this notice.

One line is new: `REQUIRE GFORTH.FTH`.

**`LIFT.FTH`**, from <https://github.com/frenchie68/Z79Forth> (0a6a3d6), `SW/examples/elevator.4th`. The project's README says:

> Please note that the GPL version 3 only applies to the assembly code. The schematics and the Forth source code are released in the public domain.

Its first part chose between three Forths, and some of those lines came from gforth. That part is gone, and `REQUIRE GFORTH.FTH` stands in its place.

**`WARRIOR.FTH`**, after `games/Warrior2` in <https://github.com/JohnEarnest/Mako>. The levels, the rules and the two brains are his, and the program is written anew. Its licence is the WTFPL, version 2: everybody may do with it what they want.

**`WUMPUS.FTH`**, from <https://github.com/SirWumpus/post4> (db61ac6), `examples/wumpus.p4`. The changes are marked `VMH11` in the file: a random number for 16 bits, a way to show the rules, and how a number is asked for. The project's licence, which goes with every copy:

> Copyright 2007, 2024 Anthony C Howe.  All rights reserved.
>
> Redistribution and use in source and binary forms, with or without modification, are permitted provided that the following conditions are met:
>
> 1. Redistributions of source code must retain the above copyright notice, this list of conditions and the following disclaimer.
>
> 2. Redistributions in binary form must reproduce the above copyright notice, this list of conditions and the following disclaimer in the documentation and/or other materials provided with the distribution.
>
> THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

**`NIBBLES.FTH`**, from <https://github.com/benhoyt/third> (2790e0b), `MISC/NIBBLES.F`. Two lines are changed, for a screen of 24 lines. Its licence, which goes with every copy:

> Copyright (c) 2012, Ben Hoyt
> All rights reserved.
>
> Redistribution and use in source and binary forms, with or without
> modification, are permitted provided that the following conditions are met:
>
> * Redistributions of source code must retain the above copyright notice, this
> list of conditions and the following disclaimer.
>
> * Redistributions in binary form must reproduce the above copyright notice,
> this list of conditions and the following disclaimer in the documentation
> and/or other materials provided with the distribution.
>
> * Neither the name of Third nor the names of its contributors may be used to
> endorse or promote products derived from this software without specific prior
> written permission.
>
> THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
> AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
> IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
> DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
> FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
> DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
> SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
> CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
> OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
> OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

## Not here

These were looked at, and nothing was found by which their authors let them be passed on, or not all of it. Whoever wants them can fetch them and drop them on the page.

| Program | Where | What stands in the way |
|---|---|---|
| Sokoban, by the makers of gforth | gforth 0.7.3, `sokoban.fs` | The program is under the GPL, which allows it. But the file does not say whose its 50 mazes are, and they look like those of the game of 1982 |
| FCP, chess, by Ian Osgood | <https://gist.github.com/fogus/1478126>, <https://www.ultratechnology.com/chess.html> | No permission found. It comes from Tom Kerrigan's TSCP, which has terms of its own. And it expects numbers of 32 bits |
| Serpent, Tetris and others for the Agon, by Lennart Benschop | <https://github.com/lennart-benschop/agon-forth> | GPL 3, so they may be passed on. But they are made for the Agon's screen, and we have both games |
| Life, for VFX Forth | <https://github.com/frenchie68/Z79Forth>, `SW/examples/life.4th` | It is by somebody else than the project's author, and does not say that it may be copied |
| Enigma, by Bill Ragsdale; Meta-II, by Demitri Peynado; `100fact`, by Michel Jean; palindromes, by Pablo Hugo Reda | the same folder | The same: others wrote them |
| An editor like `vi` for blocks, by Francois Laagel | the same folder, `lwvi.4th` | In the public domain, but its author calls it unfinished. `EDIT.FTH` is simpler |

### From the two lists

[Links to Forth programs](https://www.complang.tuwien.ac.at/forth/program-links.html), kept in Vienna, and [FIG UK's index](https://vfxforth.com/flag/fig-uk/codeindex/all_by_date.html) were read on 30 December 2026. Nothing new came from them: hardly any author says that a program may be passed on. **What does run here can be fetched and dropped on the page.** These are in the folder <https://www.complang.tuwien.ac.at/forth/>, and were tried on the model:

| Program | File | Does it run here? | May it be passed on? |
|---|---|---|---|
| `vibe`, a block editor like `vi`, by Samuel A. Falvo II | `vibe-2.1ans.fs` | **Yes:** `1 vibe`. `i` to type, Esc, `Q` to end. Then `FLUSH` | "All Rights Reserved" |
| Pentomino solver, by Bruce Hoyt | `pentomino.fs` | **Yes,** after `INCLUDE GFORTH.FTH`. It starts by itself, and Ctrl-C stops it | Not said |
| Counting primes, by Albert van der Horst | `programs/yapcp.fs` | **Yes,** after `INCLUDE GFORTH.FTH`: `10000 PI .` says 1229 | Yes, under the GPL. It is a benchmark and hard to read, so it was left out. |
| Three Sudoku solvers, by Robert Spykerman and Jorge Acereda | `programs/sodoku.fs`, `sodoku2.fs`, `sudoku4.fs` | They load, and then the return stack is full. The third needs 32 bits too: it keeps two bits for each of nine digits in a number | Not said |
| A fourth, by Anton Ertl | `programs/sudoku3.fs` | No: it wants gforth's `struct` | Not said |
| Text editors MF and LF, by Leo Wong, and BMW, made from MF by Bruce McFarling | `mf-1.0a.fs`, `lf-0.0.12f.fs`, `programs/bmw008.zip` | MF and LF not: they want `ALLOCATE` and `FREE`. BMW was not tried | "All rights reserved" for Leo Wong's part, which is most of it |
| Two spreadsheets, by "Chess Player" and by S. Fisher | `programs/mini-spreadsheet.fs`, `programs/spreadsheet.zip` | The first not: it has numbers with a point. The second was not tried | Not said |
| Chess board, by Ray St. Marie | `programs/b18text3.fs` | No: it stops while it is read, with the stack full | Not said |
| Pentominoes in a box of 4 by 15, by Albert van der Horst | `programs/mpent4x15.frt` | Not tried. It keeps the box in a pair of 32-bit numbers, 60 bits | Yes, under the GPL |
| Sunrise and sunset; Ramanujan's taxi; text with wildcards | `programs/sun.4th`, `taxi.fs`, `wildcmp.fs` | No: numbers with a point; 26 megabytes; local variables | Not said |

Of the index's games, Eliza, Core Wars and SHRDLU by Marcel Hendrix, and Sokoban, Life and Einstein's riddle by Leo Wong are marked as belonging to their authors. Their addresses, `home.iaehv.nl/users/mhx` and `www.albany.net/~hello`, are on hosts that this session can't reach, so nobody has looked whether they are still there.
