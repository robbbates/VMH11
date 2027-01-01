# Programs for the ZX81

Sixteen programs by other people, for a ZX81 with 16K, and three small ones of our own. Each author lets anyone pass theirs on. They are unchanged, but for a space that one line of ZXMon had lost. The names are shorter, and three were assembled here.

All of them draw with the ZX81's own characters, so they can be shown on a terminal. **Each was started and played for some seconds** on a small ZX81 of our own on a PC, and on a model of VMH11. None has been on the board.

| File | What it is | Keys | By | Bytes |
|---|---|---|---|---|
| `KNIGHTS.P` | **Knights Quest.** A kingdom of 80 by 80, goblins to fight, bribe or run from, and a princess in the wizard's castle | `W A S D`. `F` fight, `R` run, `B` bribe, `Q` quit | Simon Round, 2026 | 10,543 |
| `GOTHIC.P` | **Gothic Four.** A neural network that writes the rooms of a horror story, word by word. Try `CRYPT`, `OPEN CHEST`, `GO NORTH` | Words, and NEWLINE | Phil Gooch, 2026 | 14,351 |
| `JUMP.P` | **ZX81 Jump.** Collect the gold in each room and jump on to the next | `S` starts. `O` `P`, and SPACE or `Z` jumps | Adrian Pilkington, 2024 | 8,772 |
| `PIRATES.P` | **Pirate Invaders.** Space Invaders with ships that shoot back | `S` starts. `O` `P`, and SPACE or `Z` fires | Adrian Pilkington, 2024 | 4,450 |
| `SHOOTER.P` | **Space Shooter.** Through a cave, past what lives there | `S` starts. `Q` `A` `O` `P` | Adrian Pilkington, 2024 | 4,796 |
| `ROIDS.P` | **Crazy Roids.** Rocks fall. Dodge them or shoot them | `S` starts. `O` `P`, and SPACE or `Z` fires | Adrian Pilkington, 2025 | 6,158 |
| `MAZES.P` | **ZX81 Mazes.** Ten dollars open the door, and something is behind you | `S` starts. `Q` `A` `O` `P` | Adrian Pilkington, 2024 | 4,136 |
| `CRIME.P` | **Crime City.** Take a car, carry a fare, and keep away from the police | `5 6 7 8`, `0` stops, `E` gets out. `Q` at its first page goes to BASIC | C. G. Hedley, 2026 | 3,503 |
| `CAR.P` | **Runaway Car.** No brakes. Collect the fluid, avoid the oil. It fits a ZX81 with 1K | A number starts. `A` `L` | LardoBoffin, 2017 | 863 |
| `FACTORY.P` | **Factory.** Two brothers hand boxes up, from belt to belt. A game of 1984, mended by its own author in 2023 | `Q` `A` the left one, `P` `L` the right one. `J` ends it | Sebastien Andrivet, 2023 | 3,553 |
| `MAZEZAM.P` | **1k MazezaM.** Push the rows aside and walk through: a puzzle of many rooms, in less than 1K | `Q` `A` `O` `P` or the arrows. `R` starts the room again, `S` skips it | Malcolm Tyrrell, 2010 | 948 |
| `ZXMON.P` | **ZXMon.** A monitor of 1983: it shows the memory in hex, changes it, and starts what is there. It lives above BASIC, so first `POKE 16389,124`, then `NEW`, then load and run it. After that `LET L=USR 31802` | hex digits; SHIFT `D` an address to show, SHIFT `J` one to go to; SPACE goes back | David Gonzales, 1983 | 2,528 |
| `STARDODG.P` | **Star Dodger.** Stars come from the right. How far do you get? In 356 bytes | `R` and NEWLINE start. `Q` `Z` | James Lean, 2021 | 356 |
| `CLOCK.P` | A clock. It shows if a second is a second | | Adrian Pilkington, 2024 | 1,099 |
| `SPARKLE.P` | The screen fills with dots in an order that looks like chance, and is not | | Cleber Jean Barranco, 2026 | 1,539 |
| `MAZEGEN.P` | Draws mazes | `S` starts | Adrian Pilkington, 2024 | 2,736 |

**Ours, to begin with.** Each is a page of BASIC. Load it, look at it with `LIST`, change it, and `RUN`. As a text they are in [`ours/`](ours), and `tools/zx81_basic.py` makes a `.P` of such a text.

| File | What it shows |
|---|---|
| `GUESS.P` | Guess a number: `INPUT`, `IF`, and going back with `GOTO` |
| `WAVES.P` | Two waves: `PLOT`, and a `FOR` |
| `CATCH.P` | Catch ten stars with `5` and `8`: a game that does not wait for you, with `INKEY$` |

## Whose they are

Thirteen are under the MIT licence, two under the GPL, and one is anybody's. The texts, with each author's line, are in [`terms/`](terms), or beside the source.

| File | From | Its licence |
|---|---|---|
| `KNIGHTS.P` | [TheDysk/ZX81-Knights-Quest-Game](https://github.com/TheDysk/ZX81-Knights-Quest-Game), `157379f` | [`KNIGHTS.txt`](terms/KNIGHTS.txt) |
| `GOTHIC.P` | [philgooch/zx81-rnn](https://github.com/philgooch/zx81-rnn), its latest release on 31 December 2026 | [`GOTHIC.txt`](terms/GOTHIC.txt) |
| `JUMP.P` | [AdrianPilko/ZX81-Jump-game](https://github.com/AdrianPilko/ZX81-Jump-game), `b3bb337` | [`PILKINGTON.txt`](terms/PILKINGTON.txt) |
| `PIRATES.P` | [AdrianPilko/zx81-pirate-invaders](https://github.com/AdrianPilko/zx81-pirate-invaders), `1a03743` | The same |
| `SHOOTER.P` | [AdrianPilko/zx81-space-shoot](https://github.com/AdrianPilko/zx81-space-shoot), `b3dab18` | The same |
| `ROIDS.P` | [AdrianPilko/zx81-crazy-roids](https://github.com/AdrianPilko/zx81-crazy-roids), `cd6ea52` | [`ROIDS.txt`](terms/ROIDS.txt) |
| `MAZES.P`, `MAZEGEN.P` | [AdrianPilko/zx81-mazes](https://github.com/AdrianPilko/zx81-mazes), `4fd3aee` | The same |
| `CLOCK.P` | [AdrianPilko/ZX81-1K-Experiments](https://github.com/AdrianPilko/ZX81-1K-Experiments), `8a891cc` | The same: it stands at the top of `clock.asm`. The other programs there do not have it |
| `CRIME.P` | [cghedley/ZXCrimeCITY-GTA81-](https://github.com/cghedley/ZXCrimeCITY-GTA81-), `5f325f6` | [`CRIME.txt`](terms/CRIME.txt) |
| `CAR.P` | [LardoBoffin/ZX81-Runaway-Car](https://github.com/LardoBoffin/ZX81-Runaway-Car), `f3d572d` | [`CAR.txt`](terms/CAR.txt) |
| `SPARKLE.P` | [cleberjean/LFSR-ZX81](https://github.com/cleberjean/LFSR-ZX81), `20cfefe` | [`SPARKLE.txt`](terms/SPARKLE.txt) |
| `FACTORY.P` | [andrivet/Factory-2023](https://github.com/andrivet/Factory-2023), its release `v2024.01` | GPL 3: "FACTORY is licensed under GPLv3." Its source and the licence are in [`source/factory`](source/factory) |
| `MAZEZAM.P` | [Malcohol/1kMazezaM](https://github.com/Malcohol/1kMazezaM), `13f44d2`, assembled by us | GPL 3 or later: "Use and distribute under the terms of the GPL v3.0 or later." Its source and the licence are in [`source/mazezam`](source/mazezam) |
| `STARDODG.P` | [eightbitjim/zx81-1k-stardodger](https://github.com/eightbitjim/zx81-1k-stardodger), `53119d2`, assembled by us | [`STARDODG.txt`](terms/STARDODG.txt) |
| `ZXMON.P` | [vegagak/ZXMon](https://github.com/vegagak/ZXMon), `b904ae1`, assembled by us, with a space put in where one line had lost it | [`ZXMON.txt`](terms/ZXMON.txt): "This is free and unencumbered software released into the public domain." |

**Not here, though we tried:** Word81, a Wordle. Its page has a licence for the tool that packs its words, and none for the game or the two lists of words.
