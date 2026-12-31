# The Apple 1's own files

What the 65C02 in ROM bank 11 runs. How to use it, and how it works: [`docs/apple1.md`](../../../../docs/apple1.md). `tools/build_apple1.py` makes every file here that is not a source.

| File | What it is | Whose | Licence |
|---|---|---|---|
| `monitor.asm`, `monitor.bin` | The monitor at `$FF00`, in the ROM | Ours, from a description of what WozMon's commands do | This project's |
| `card.asm`, `card.bin` | The card's code at `$C100`, in the ROM | Ours | This project's |
| `b8front.asm` | The page in front of [B8Script](https://github.com/robbbates/B8Script): how it starts, and its console | Ours | This project's |
| `basic/m6502.asm` | The source of Microsoft BASIC 1.1 for the 6502, as Microsoft gave it out. Nothing in it is changed | Microsoft's | MIT: [`basic/LICENSE`](basic/LICENSE) |
| `files/BASIC.A1` | That BASIC, for an Apple 1 | Microsoft's, with our changes | MIT. The licence has to go along with it |
| `chess/Microchess6502.txt` | The source of Microchess, from [its author's page](https://benlo.com/microchess/). Nothing in it is changed | Peter Jennings's, with Daryl Rictor's console and Bill Forster's corrections | BSD, in the file itself: [`chess/LICENSE`](chess/LICENSE) |
| `files/CHESS.A1` | That Microchess, for an Apple 1. `CHESS` and `CONSOLE` in `tools/build_apple1.py` are what is changed: its keyboard, its screen, and how it prints a byte | Copyright 1976 Peter Jennings benlo.com | MIT, as he says there for what is derived from it. The licence has to go along with it |
| `files/B8SCRIPT.A1` | B8Script's checked base build for the 6502, with our front | Robb Bates's | [PolyForm Noncommercial 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0), as in [its repository](https://github.com/robbbates/B8Script) |
| `files/FARM.A1`, `CASTLE.A1`, `PRISONER.A1`, `BUNKER.A1` | Four adventures: the Abandoned Farmhouse, Skye's Castle, the Prisoner, and Daniel's Diefenbunker | Jeff Tranter's | Apache 2.0: [`games/c/LICENSE-2.0.txt`](games/c/LICENSE-2.0.txt) |
| `files/YUM.A1` | Yum, a dice game for up to three players | Jeff Tranter's | The same |
| `files/WORPLE.A1` | Worple, a word in six guesses | Jeff Jetton's | MIT: [`games/worple/LICENSE`](games/worple/LICENSE) |
| `files/MANDEL65.A1` | Mandelbrot 65, which goes closer and closer | Fred Stark's | MIT: [`games/mandelbrot65/LICENSE`](games/mandelbrot65/LICENSE) |

Required Notice: Copyright 2026 Robb Bates (https://github.com/robbbates)

Copy those in `files/` to a card, or make a card's image with everything on it:

```
python3 tools/build_apple1.py card CARD.IMG
```

## How the bytes of BASIC were made

So that anybody may check them, and pass them on:

1. `basic/m6502.asm` came from [github.com/microsoft/BASIC-M6502](https://github.com/microsoft/BASIC-M6502), commit `7460af2c03ae19c0e60ff327489229d2005b9357`, with its licence.
2. It is written for MACRO-10, the PDP-10's assembler. `tools/macro10.py` is as much of that assembler as the file needs, written here from the file itself and from what is known of MACRO-10.
3. What an Apple 1 needs is a machine of its own beside the five that Microsoft's file knows: `REALIO=6`. The lines for it are in `EDITS` and `CHANGED` in `tools/build_apple1.py`, and go in as the file is assembled. They are the console, Ctrl-C, `LOAD` and `SAVE` by the card, where BASIC stands, and the first line it prints.
4. `python3 tools/build_apple1.py basic` does all of that and writes the file.

No byte and no line came from any other version. `mist64/msbasic`, the well-known one that builds many of them, has a licence of its own and was not used.

## The seven programs by other people

They came on 30 December 2026, and [`games/`](games) has their sources. `python3 tools/build_apple1.py games` makes the files, with [cc65](https://cc65.github.io/) and the assembler `xa`.

- **The adventures and Yum:** from [jefftranter/6502](https://github.com/jefftranter/6502) `06f4b53`, folder `c`, there named `adventure1` to `adventure4` and `yum`. The adventures are not changed. Yum got two lines, marked `VMH11`. [`games/c/apple1.s`](games/c/apple1.s) is ours: what a C program needs from an Apple 1, a keyboard with Backspace and a screen. Parts of cc65's library are in the files, and its terms allow that.
- **Worple:** from [JeffJetton/apple1-worple](https://github.com/JeffJetton/apple1-worple) `9498d41`. Its own `worple.bin`, not changed.
- **Mandelbrot 65:** from [fstark/mandelbrot65](https://github.com/fstark/mandelbrot65) `485ac10`. It counted on a screen of 40 columns. Four places are changed for a terminal of 80, and marked `VMH11`: it draws each character twice.

The four adventures were played with 150 commands by chance, three times each, here and as programs on a PC: they said the same, word for word.

## What is not here

- **The old games,** such as Little Tower, and Lunar Lander and Star Trek in BASIC: no word was found that they may be passed on.

- **WozMon.** Its author, Steve Wozniak, is reported to have said that anybody may copy it, and he has written that he passed the Apple 1's schematics out freely: <https://woz.org/important-product-start-industry-given-away/>. No written word of his about the monitor itself was found from here. So it is not here. Whoever has it can put it on a card: `WOZMON.A1` takes the place of our monitor at every reset.
- **Apple's Integer BASIC.** No licence for it was found. From a card it loads at `$E000`. `tools/test_apple1.py` runs with these two if they are in `banks/computers/apple1/software/ext/`, which Git does not keep, as `WOZMON.A1` and `INTBASIC.A1`.
- **Klaus Dormann's tests** are GPL. `tools/test_apple1.py` fetches them into `banks/computers/apple1/software/ext/` when it needs them.
