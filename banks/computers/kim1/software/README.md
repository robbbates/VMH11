# The KIM-1's own files

What the 65C02 in ROM bank 12 runs. How to use it, and how it works: [`docs/kim1.md`](../../../../docs/kim1.md). `tools/build_kim1.py` makes `monitor.bin`, `extra.bin` and `files/09BASIC.PTP`.

| File | What it is | Whose | Licence |
|---|---|---|---|
| `monitor.asm`, `monitor.bin` | The monitor at `$1800`, in the ROM | Ours, from what the KIM-1 User Manual says that each key and routine does | This project's |
| `extra.asm`, `extra.bin` | What did not fit there, at `$1400`: the card, and the terminal's words | Ours | This project's |
| `files/01LANDER.PTP` | Lunar Lander | Jim Butterfield | The book's, below |
| `files/02WUMPUS.PTP` | Wumpus | Stan Ockers, adapted from a game by Gregory Yob in *The Best of Creative Computing* | The book's |
| `files/03ASTERO.PTP` | Asteroid | Stan Ockers | The book's |
| `files/04FARMER.PTP` | Farmer Brown | Jim Butterfield | The book's |
| `files/05BLACKJ.PTP` | Blackjack | Jim Butterfield | The book's |
| `files/06BAGELS.PTP` | Bagels | Jim Butterfield | The book's |
| `files/07HORSES.PTP` | Horserace | Chuck Eaton | The book's |
| `files/08BANDIT.PTP` | Bandit | Jim Butterfield | The book's |
| `files/09BASIC.PTP` | Microsoft BASIC 1.1 for the KIM-1 | Microsoft's, with our changes | MIT: [the Apple 1's `basic/LICENSE`](../../apple1/software/basic/LICENSE). It has to go along with it |

Copy those in `files/` to a card, or make a card's image with everything on it:

```
python3 tools/build_kim1.py card CARD.IMG
```

## What the book allows

*The First Book of KIM*, edited by Jim Butterfield, Stan Ockers and Eric Rehnke, copyright 1977 by F.J. Butterfield. On its page 3:

> Individual programs in this book were contributed by the various authors without copyright restrictions. These programs may be used or copied without restriction. It is, however, common courtesy to quote author and source when copying; and a copy of any published material should be sent directly to the author.

Read on 29 December 2026 at `retro.hansotten.nl/uploads/6502docs/fbok.html`.

**It covers what is here:** all eight are "individual programs in this book". The book's own text is under copyright, and none of it is here: `docs/kim1.md` says in its own words how each game is played. These words go along with the games in [`TERMS.txt`](TERMS.txt), and in the simulator's page.

## Where the games' bytes come from

1. Jeff Tranter typed the book's listings in as source, and put the later corrections in: `First book of KIM sources.zip`, at `retro.hansotten.nl/uploads/files/`.
2. In the same place are paper tapes of the same programs, `first book of KIM wave binary papertape.zip`. We assembled the sources and held them against the tapes: the same, byte for byte. (The tape of Bagels is for `$0000`. Here it is at `$0200`, as in the book)
3. Bandit has the correction that the book itself gives: `0B` at `0252` and at `029C`.
4. Each was then played by a program, `tools/test_kim1_games.py`.

## How the bytes of BASIC were made

From Microsoft's own source, `m6502.asm`, which the Apple 1 has: [where it came from](../../apple1/software/README.md#how-the-bytes-of-basic-were-made). It knows the KIM-1: `REALIO=1`. `BASIC` in `tools/build_kim1.py` is all that we changed, and it goes in as the file is assembled:

- `ROR` is used, which the first 6502s had not
- Backspace and Delete rub out a character
- It does not look for the end of memory, for that would be to write into the machine's own cells
- One line that sets where programs start. The source as Microsoft gave it out forgets that for a BASIC that is on a tape
- `SAVE 20` and `LOAD 20`, with a number
- `LOADED` only if it was

## What is not here

**Microchess for the KIM-1.** Its author's words are about the version that the Apple 1 has, and not about this one.

**MOS Technology's monitor.** Its listing has "All Rights Reserved". Ours was written without opening it. Where the routines are, what they take and what they leave is the same, for programs need that. Many are so short, and have so little room, that there is hardly a second way to write them.
