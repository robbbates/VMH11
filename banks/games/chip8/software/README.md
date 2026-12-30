# The games of ROM bank 17

The 50 programs for plain CHIP-8 in the CHIP-8 Archive, each as it is there, byte for byte. How to play them, and how the ROM works: [`docs/chip8.md`](../../../../docs/chip8.md).

`CHIP8.TXT` is the list that the ROM shows. Its speeds, quirks, titles and authors are the archive's, and the line about each game is ours. It says at its top how it is written, so you can change it, and add a game of your own.

```
python3 tools/build_chip8.py card CARD.IMG
```

makes a card's image with all of them. Or copy this folder's files to a card.

## Why they may be here

The archive's readme says, under *Licensing*:

> Chip8 software, like most console homebrew, tends to exist in a murky gray area of copyright. In the interest of ensuring that others will be able to freely build upon and remix the works in this archive, everything in this repository is placed under the [Creative Commons 0](https://creativecommons.org/share-your-work/public-domain/cc0/) "No Rights Reserved" license.

And to those who bring a program to it:

> Submitting a pull request indicates that you're willing to adhere to the licensing agreement as indicated above. *Please do not submit programs which are not yours to license!*

Read on 30 December 2026 in [`JohnEarnest/chip8Archive`](https://github.com/JohnEarnest/chip8Archive), at commit `761e3ff`. CC0 asks for nothing. We name the authors all the same: they are on the screen beside each game.

**One thing in two of them asks for its author's name.** `MASTER.CH8` and `RACER.CH8` hold letters from *Demian's Bitmap Fonts* by Demian Wright, "with a few slight modifications" by William Donnelly, under the [Creative Commons Attribution 3.0 Unported License](http://creativecommons.org/licenses/by/3.0/). The source of Space Racer says of itself: "attribution would be nice". These words go along with the games in [`TERMS.txt`](TERMS.txt), and in the simulator's page.

## Whose they are

| File | Title | Author | In the archive |
|---|---|---|---|
| `CAVE.CH8` | Cave Explorer | JohnEarnest | [`caveexplorer`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/caveexplorer) |
| `SLIPPERY.CH8` | Slippery Slope | JohnEarnest | [`slipperyslope`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/slipperyslope) |
| `CHIPWAR.CH8` | ChipWar | JohnEarnest | [`chipwar`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/chipwar) |
| `DANM8KU.CH8` | Danm8ku | buffi | [`danm8ku`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/danm8ku) |
| `DOWN8.CH8` | down8 | tinaun | [`down8`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/down8) |
| `FUSE.CH8` | Fuse | JohnEarnest | [`fuse`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/fuse) |
| `GLITCH.CH8` | Glitch Ghost | JackieKircher | [`glitchGhost`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/glitchGhost) |
| `MASTER.CH8` | Mastermind | WilliamDonnelly | [`mastermind`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/mastermind) |
| `MATO8.CH8` | Mato8 | nortti | [`mato8`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/mato8) |
| `LIGHTS.CH8` | Mini Lights Out | tobiasvl | [`mini-lights-out`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/mini-lights-out) |
| `TANK.CH8` | Tank! | Rectus | [`tank`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/tank) |
| `WDL.CH8` | WDL | JohnEarnest | [`wdl`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/wdl) |
| `BR8KOUT.CH8` | Br8kout | SharpenedSpoon | [`br8kout`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/br8kout) |
| `CARBON8.CH8` | Carbon8 | Chromatophore | [`carbon8`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/carbon8) |
| `DINORUN.CH8` | Dino Run | Andrezinrc | [`dinorun`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/dinorun) |
| `GHOSTS.CH8` | Ghost Escape | TomRintjema | [`ghostEscape`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/ghostEscape) |
| `KNUMBER.CH8` | Knumber Knower | JohnEarnest | [`knumberknower`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/knumberknower) |
| `MASQUER8.CH8` | Masquer8 | Chromatophore | [`masquer8`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/masquer8) |
| `RANCHER.CH8` | Octo Rancher | SystemLogoff | [`octorancher`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/octorancher) |
| `OUTLAW.CH8` | Outlaw | JohnEarnest | [`outlaw`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/outlaw) |
| `PIPER.CH8` | Piper | Aeris, JordanMecom, LillianWang | [`piper`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/piper) |
| `RACER.CH8` | Space Racer | WilliamDonnelly | [`spaceracer`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/spaceracer) |
| `SPACEJAM.CH8` | Spacejam! | WilliamDonnelly | [`spacejam`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/spacejam) |
| `PONG.CH8` | Super Pong | offstatic | [`superpong`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/superpong) |
| `COURT1.CH8` | 8CE Attourny - Disc 1 | SystemLogoff | [`8ceattourny_d1`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/8ceattourny_d1) |
| `COURT2.CH8` | 8CE Attourny - Disc 2 | SystemLogoff | [`8ceattourny_d2`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/8ceattourny_d2) |
| `COURT3.CH8` | 8CE Attourny - Disc 3 | SystemLogoff | [`8ceattourny_d3`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/8ceattourny_d3) |
| `KAIJUJU.CH8` | Bad Kaiju Ju | MattBooth | [`BadKaiJuJu`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/BadKaiJuJu) |
| `AQUARIUM.CH8` | Chipquarium | mattmik | [`chipquarium`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/chipquarium) |
| `FLIGHT.CH8` | Flight Runner | TodPunk | [`flightrunner`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/flightrunner) |
| `STORY.CH8` | Octo: a Chip 8 Story | SystemLogoff | [`octoachip8story`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/octoachip8story) |
| `PUMPKIN.CH8` | Pumpkin "Dreess" Up | SystemLogoff | [`pumpkindressup`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/pumpkindressup) |
| `RPS.CH8` | RPS | SystemLogoff | [`RPS`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/RPS) |
| `SNEK.CH8` | Snek | JohnEarnest | [`snek`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/snek) |
| `SPOCK.CH8` | Spock Paper Scissors | fontz | [`spockpaperscissors`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/spockpaperscissors) |
| `TICK.CH8` | Tick | StanislavDidus | [`tick`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/tick) |
| `TOMBSTON.CH8` | TOMB STON TIPP | TomRintjema | [`tombstontipp`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/tombstontipp) |
| `1DCELL.CH8` | 1D Cellular Automata | SharpenedSpoon | [`1dcell`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/1dcell) |
| `HORSE.CH8` | Horse World Online | TomRintjema | [`horseWorldOnline`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/horseWorldOnline) |
| `OCTO1.CH8` | Octojam 1 Title | JohnEarnest | [`octojam1title`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/octojam1title) |
| `OCTO2.CH8` | Octojam 2 Title | JohnEarnest | [`octojam2title`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/octojam2title) |
| `OCTO3.CH8` | Octojam 3 Title | JohnEarnest | [`octojam3title`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/octojam3title) |
| `OCTO4.CH8` | Octojam 4 Title | JohnEarnest | [`octojam4title`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/octojam4title) |
| `OCTO5.CH8` | Octojam 5 Title | JohnEarnest | [`octojam5title`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/octojam5title) |
| `OCTO6.CH8` | Octojam 6 Title | JohnEarnest | [`octojam6title`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/octojam6title) |
| `OCTO7.CH8` | Octojam 7 Title | JohnEarnest | [`octojam7title`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/octojam7title) |
| `OCTO8.CH8` | Octojam 8 Title | JohnEarnest | [`octojam8title`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/octojam8title) |
| `OCTO9.CH8` | Octojam 9 Title | JohnEarnest | [`octojam9title`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/octojam9title) |
| `OCTO10.CH8` | Octojam 10 Title | JohnEarnest | [`octojam10title`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/octojam10title) |
| `PETDOG.CH8` | Pet Dog | SystemLogoff | [`petdog`](https://github.com/JohnEarnest/chip8Archive/tree/master/src/petdog) |

`python3 tools/build_chip8.py check` holds every file, and what `CHIP8.TXT` says of it, against a clone of the archive.

**Five of them are in the ROM too**, so that you can play without a card: `SLIPPERY`, `CHIPWAR`, `DOWN8`, `LIGHTS` and `BR8KOUT`.

## What is not here

- **The archive's games for SUPER-CHIP and XO-CHIP.** They want a finer screen, or more memory, than a CHIP-8 has.
- **The old collections** (*Space Invaders*, *Blinky*, *Pong* and their like), which are on many pages. We found no words of their authors that let them be passed on. If you have them, put them on your card: the ROM plays them.
- **Timendus' test suite.** It is under the GPL. `tools/test_chip8.py suite` runs it from a folder of yours.
