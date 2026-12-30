# CHIP-8

ROM bank 17 makes VMH11 a CHIP-8: a processor of 1977 that was never made of anything but a program. It has 35 instructions, 64 by 32 dots and 16 keys, and small games were written for it for half a century. Fifty of them are here.

Set the toggles for ROM bank 17 (+16 and +1 on) and press reset. The games are on the SD card; five are in the ROM too, so it plays without one.

**None of this has been near the board, a panel, a real card or a real Picoterm.** It runs in `tools/model.c`, and Robb played it in the simulator on 30 December 2026: it plays well, and the terminal keeps up.

- [How to play](#how-to-play): the keys, the dots, the list, a game of your own
- [The games](#the-games)
- [How it works](#how-it-works): the time, the keys, and [one `DRW` from its two bytes to the wire](#one-drw-from-its-two-bytes-to-the-wire)
- [Building and testing](#building-and-testing), and [what was not tested](#what-was-not-tested)

# How to play

**Choose** with the arrows, and press Enter. The line beside each game names its keys.

A CHIP-8 has 16 keys in a square. On a keyboard they lie in the same square:

```
   you press          the CHIP-8, and the panel, call them
   1 2 3 4            1 2 3 C
   Q W E R            4 5 6 D
   A S D F            7 8 9 E
   Z X C V            A 0 B F
```

The arrows are W, A, S and D.

| | Keyboard | [Panel](panel.md) |
|---|---|---|
| Up, down in the list | Arrows | `−` `+` |
| Play. In a game: start it again | Enter | `G` or `R` |
| Another game: back to the list | Esc | `S` |
| Stop the time, and go on | P | `P` |
| Slower, faster | `-` `+` | `−` `+` |
| Other characters for the dots | Tab | `N` |
| Let go of all keys | Space | |

Leave a game with Esc before you set the toggles for another ROM bank: in a game the terminal's cursor is off, and its characters are the PC's.

## The dots

A character on the terminal is about twice as high as wide. So half of one is a square dot, and 64 by 32 dots are 64 by 16 characters in the middle of the screen. Which characters have halves depends on the terminal, so there are three sets. **Tab goes from one to the next.**

| | Characters | For |
|---|---|---|
| 1. When it is switched on | `$DF` `$DC` `$DB`, the IBM PC's half blocks | A Picoterm with CP437 chosen in its setup. A PC's terminal program that is set to CP437. The simulator |
| 2 | `$95` `$A2` `$A0` | A Picoterm as it comes: its graphics font is NuPetSCII |
| 3 | `'` `.` `:` | Any terminal |

If you see letters with accents, or question marks, where the dots should be, press Tab.

## A game of your own

Copy a `.CH8` file of up to 3,584 bytes to the card, with a name of 8 letters at most. It is at the end of the list. In the simulator, drop it on the screen.

A line in `CHIP8.TXT`, on the card, gives it a title, its keys, and its speed. [The text editor](editor.md) in ROM bank 26 can write it:

```
CAVE.CH8|20|-|Cave Explorer|JohnEarnest|WASD: explore. E: lift crates. Q: retry
file    |a |b|title        |author     |keys, and what it is about
```

- **a: instructions in a frame,** of which there are 60 in a second. Without a line a game gets 15, or 900 in a second. `-` and `+` try others while you play.
- **b: its quirks.** Interpreters differed, and a game may count on one of them. If a game goes wrong, this is why. Without a line it is `CVL`, the ways of 1977.

| | |
|---|---|
| `S` | `8XY6` and `8XYE` shift VX itself, and do not take VY |
| `I` | `FX55` and `FX65` leave I where it was |
| `J` | `BNNN` adds VX, and not V0 |
| `C` | A sprite is cut off at the edge, and does not come in again at the other side |
| `V` | One `DXYN` in a frame, and no more |
| `L` | `OR`, `AND` and `XOR` put 0 into VF |
| `H` | No quirk: you hold keys in this game, so a typed one stays down for longer |

Games for SUPER-CHIP and XO-CHIP want more than this has. They stop with "That is no instruction of a CHIP-8", and where.

# The games

All are from [the CHIP-8 Archive](https://github.com/JohnEarnest/chip8Archive), where their authors put them under CC0. [Whose they are, and the archive's words](../banks/games/chip8/software/README.md).

**In the ROM too:** Slippery Slope, ChipWar, down8, Mini Lights Out and Br8kout.

| Game | By | Keys |
|---|---|---|
| Cave Explorer | JohnEarnest | WASD: explore. E: lift crates. Q: retry |
| Slippery Slope | JohnEarnest | WASD: slide on thin ice. E: retry level |
| ChipWar | JohnEarnest | WASD E: attack. Q: end turn. A dice war |
| Danm8ku | buffi | WASD: dodge the bullets. Survive 8 waves |
| down8 | tinaun | W: start. A D: fall, bounce on each ledge |
| Fuse | JohnEarnest | WASD E: lay line ahead of a burning fuse |
| Glitch Ghost | JackieKircher | E: start, haunt. WASD: scare folk to graves |
| Mastermind | WilliamDonnelly | WASD: pick. V: guess. 4: help. Crack a code |
| Mato8 | nortti | 2 Q S E: up left down right. Snake eats |
| Mini Lights Out | tobiasvl | 1234 QWER ASDF ZXCV: put all lights out |
| Tank! | Rectus | 2 players in turn: WS AD to aim. F: fire |
| WDL | JohnEarnest | E: start. WASD E type. Q erase. Guess a word |
| Br8kout | SharpenedSpoon | A D: the paddle. Break every brick |
| Carbon8 | Chromatophore | QA SD RF: turn dials. Freeze a man just so |
| Dino Run | Andrezinrc | W: start and jump over the cactus |
| Ghost Escape | TomRintjema | X: stop the ghosts in line. Stack them high |
| Knumber Knower | JohnEarnest | W: go. Top number: A more, W same, D less |
| Masquer8 | Chromatophore | 1-4 QWER ASDF ZXC: skin. V: hide from shark |
| Octo Rancher | SystemLogoff | E: start. WASD E Q. Raise fighting monsters |
| Outlaw | JohnEarnest | WASD: move. E: shoot. Hold W or S: aim |
| Piper | Aeris, JordanMecom, LillianWang | WASD: gather shells. Hold E: hide from waves |
| Space Racer | WilliamDonnelly | 2 players: Q A and R F. Race past the rocks |
| Spacejam! | WilliamDonnelly | WASD: fly the cave. Dodge walls and stars |
| Super Pong | offstatic | E: start. WASD: four paddles, one ball |
| 8CE Attourny - Disc 1 | SystemLogoff | Any key: read on. A court story, part 1 |
| 8CE Attourny - Disc 2 | SystemLogoff | Q: press. W: go on. E: items, A D. Part 2 |
| 8CE Attourny - Disc 3 | SystemLogoff | Any key: read on. A court story, part 3 |
| Bad Kaiju Ju | MattBooth | W: time your attack on the boats |
| Chipquarium | mattmik | V feed. 4 clean. R sleep. C play. F stats |
| Flight Runner | TodPunk | WASD: fly down a narrowing tunnel |
| Octo: a Chip 8 Story | SystemLogoff | Z X C: choose. A short branching story |
| Pumpkin "Dreess" Up | SystemLogoff | Z: hat. X: eyes. C: mouth. Dress a pumpkin |
| RPS | SystemLogoff | Z X C: rock paper scissors |
| Snek | JohnEarnest | WASD: steer. The tail only grows. No biting |
| Spock Paper Scissors | fontz | ASD ZX: rock paper scissors lizard Spock |
| Tick | StanislavDidus | Z: press when the circle meets the square |
| TOMB STON TIPP | TomRintjema | 2 take turns on 1234 to ZXCV. Find a smile |
| 1D Cellular Automata | SharpenedSpoon | No keys: patterns grow by simple rules |
| Horse World Online | TomRintjema | Hold Z: walk the horse. A joke |
| Octojam 1 Title | JohnEarnest | Hold E: light the lantern. A title card |
| Octojam 2 Title | JohnEarnest | No keys: a title card to look at |
| Octojam 3 Title | JohnEarnest | No keys: a title card to look at |
| Octojam 4 Title | JohnEarnest | No keys: a title card to look at |
| Octojam 5 Title | JohnEarnest | No keys: a title card to look at |
| Octojam 6 Title | JohnEarnest | No keys: a title card to look at |
| Octojam 7 Title | JohnEarnest | No keys: a title card to look at |
| Octojam 8 Title | JohnEarnest | No keys: a title card to look at |
| Octojam 9 Title | JohnEarnest | No keys: a title card to look at |
| Octojam 10 Title | JohnEarnest | No keys: a title card to look at |
| Pet Dog | SystemLogoff | Any key: go on. Pet the dog, then again |

The lines about the keys were written from the games' sources, not from playing them.

**Two people, or two keys.** Outlaw aims with E held while you move, and in Space Racer both players press at once. Both need two keys down together. The panel can do that, and so can the simulator. A keyboard on a terminal can't: it sends one key at a time. Tank! and TOMB STON TIPP are for two who take turns.

# How it works

The source is [`chip8.asm`](../banks/games/chip8/chip8.asm). An instruction is fetched, its first digit chooses a piece of code, and that ends with how long it took.

## The time

There is no clock to read. But every step takes 135.6 ns, so a program that knows its own steps knows the time. Each piece of the ROM adds what it took to a count. When the count comes to 122,880 steps, that is 1/60 second, and a frame is over.

In each frame:

1. Look at the keys
2. Count the two timers down. The sound timer rings the terminal's bell, and again every six frames while it lasts
3. Put what has changed on the screen into a line of waiting characters, `RING`
4. Do as many instructions as the game asks for
5. Rest until the frame is over, and count that too

The serial line needs 640 steps for a character, and the UART takes 16 at a time. So every 2,000 steps or so the ROM looks, and hands over the next 16. The game does not wait for the line.

**So a game feels the same whether it draws much or little.** Over 20 seconds of each of the 50, a frame took 122,900 to 126,500 steps: at worst 3% slow.

**How much time is left over.** Most games leave nine tenths of a frame. These are the ones that want the most:

| Game | Instructions in a second | Left over, usually | In its busiest frame |
|---|---|---|---|
| Danm8ku | 60,000 asked, about 51,000 done | nothing | nothing |
| 1D Cellular Automata | 60,000 asked, about 58,000 done | 2% | nothing |
| Snek | 60,000 | 38% | 20% |
| Piper | 12,000 | 84% | 22% |
| Glitch Ghost | 12,000 | 83% | 47% |

For the first two, the archive asks for more than the machine can do. Danm8ku runs at about 85% of its speed, and so its bullets are a little slower than its author's.

## What is sent

`SCR` has a byte for each character: two bits for its two dots, and two that say "the terminal shows this dot wrongly". Drawing on a CHIP-8 always *flips* a dot. So one `XOR` flips the dot and its "wrong" together: with 5 for the upper one, and with 10 for the lower. A dot that is rubbed out and drawn again in the same place is not wrong any more, and nothing is sent for it. Most games move things in just that way.

Once a frame `SHOW` looks for characters with something wrong, 16 at a time, and sends those. If one lies up to six places after the last one sent, it sends what is between them again: that is shorter than telling the cursor where to go, which takes 7 or 8 characters. When 176 characters wait it stops, for the line can carry 192 in a frame. The next time it goes on from where it stopped, so everything gets its turn.

## The keys

**The panel** says which keys are down, and it can say two at once. `PNKEY` in [`panel.asm`](../banks/shared/panel.asm) gives one key, so this ROM reads the panel's four bytes itself, with the same small routines. `panel.asm` is as it was. Two keys at once are what [the diodes at the panel's keys](panel.md) are for.

**A terminal** says that a key was pressed, and never that it was let go. If you hold one, it comes again after half a second, and then some 20 times a second. The rule here:

| | The key is down for |
|---|---|
| It was typed | 8 frames, 0.13 seconds: a step to the side |
| It was typed, in a game with `H` | 36 frames, 0.6 seconds: long enough for the repeats to begin |
| It comes again within 8 frames: you hold it | until 6 frames after the last repeat |
| Another key was typed | the old one is let go at once |
| Space | all are let go |

What each costs: with 8 frames a held key lets go once, between the first letter and the repeats. With 36 that gap is gone, but a tap goes on for half a second, unless you stop it with space or another key.

**The simulator knows when a key is let go.** There the panel is always plugged in, and your keyboard holds down its keys.

## One `DRW`, from its two bytes to the wire

Br8kout draws its ball. The ball is one dot, and the instruction is `DB A1`, at `$20D` in the CHIP-8's memory: *draw at VB across and VA down, 1 row, from where I points*. This time VB is 54, VA is 19, and I is `$204`, where there is the byte `$80`: one dot, and seven that are none.

**1. Fetch.** `NEXT2` takes `$DB` and `$A1`. The second digit of `$DB` is `B`, so X is the cell of VB. The first is `D`, and `DISP` jumps to `H_DRW`.

**2. Which character?** Row 19 of the dots is 10011 in binary. The first four bits, 1001, are the row of characters, 9. The last bit is 1: it is a lower half. `SCR` begins at `$2000` and has 64 bytes in a row, so the character is at `$2000` + 9 × 64 + 54 = `$2276`. The ROM does not multiply. It puts the bits in place: `10` goes into the high half of the address, `01` to the top of the low half, and the column below that.

**3. Flip.** At `DOWN2`, `ADDS BITS` adds the row of the sprite to itself. That moves it one place to the left, and the dot falls out at the top into the carry. It is a 1, so `XORS` flips the byte at `$2276` with 10. It was 0, and is now 1010 in binary: the lower dot is on, and the terminal shows it wrongly. No dot was rubbed out, so HIT stays 0.

**4. The rest of the row.** What is left of the sprite's byte is 0, so the row is done after one dot of eight. VF becomes 0. All of it took about 250 steps, or 34 microseconds, and that is added to the count of the time.

**5. Show.** At the start of the next frame `SHOW` takes the 16 bytes from `$2270` on, joins them with `OR`, and finds a "wrong" bit. `SEND` looks at `$2276`. The terminal's cursor is somewhere else, so `MOVE` works out where this is: row 9 + 5 = 14, column 54 + 9 = 63. It takes the "wrong" bits away, and the two dots, `10`, choose the third character of the set.

**6. The wire.** Nine characters go into `RING`:

```
ESC  [  1  4  ;  6  3  H  $DC
```

The next look at the UART hands them over. Each takes ten bits: a 0, the eight bits with the lowest first, and a 1. `$DC` is `0 00111011 1`. At 115,200 bits a second all nine take 0.78 milliseconds. The terminal draws a lower half block, and the ball has moved.

# Building and testing

```
python3 tools/asm.py banks/games/chip8/chip8.asm        the ROM
python3 tools/build_chip8.py card CARD.IMG              a card with the 50 games
python3 tools/test_chip8.py                             all of the tests but Timendus' suite. Or a part: games, times, keys, list, wrong, quirks
python3 tools/test_chip8.py suite FOLDER                Timendus' test suite, from a folder with its bin/
node tools/test_page.js --chip8                         the simulator's page, in a browser
```

- **All 50 games** run 20 seconds each beside [a second CHIP-8, in Python](../tools/ref_chip8.py), with random keys, typed and on the panel. Before every instruction the registers are the same, after every frame the memory and the dots, and at the end the terminal shows those dots.
- **[Timendus' test suite](https://github.com/Timendus/chip8-test-suite),** 1 to 7: all as it should be. It is under the GPL, so it is not here.
- **Quirks:** random programs with random quirks, also against the second CHIP-8.
- **Time:** what each instruction takes, against what the ROM thinks that it took.
- **Wrong things:** no card, an empty card, a file too long, an instruction that is none, a stack too deep.
- **The page:** every dot that is drawn, against the machine's memory, and no gap between two. On a phone too, where a dot is 5.8 points wide upright, and 7.6 sideways.

## What was not tested

A real board, panel or SD card. A Picoterm: its characters and commands were read in its source. A person who plays: whether the rule for typed keys feels right, and whether the speeds do, only you can say.
