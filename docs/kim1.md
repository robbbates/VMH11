# A KIM-1

ROM bank 11 makes VMH11 a KIM-1, MOS Technology's board of 1976: a 6502, a keypad with 23 keys, and six digits. No screen, no letters. You typed a program in as numbers, pressed GO, and it ran.

Set the toggles for ROM bank 11 (+8, +2 and +1 on), press reset, and then `2` on [its menu](6502.md), here or on the panel. **With [the panel](panel.md)** its digits light up. **Without it the terminal is the panel:** it draws the digits, and its keys are the keypad. That works on the board as it is today.

**None of this has been near the board, a panel or a real card.** It runs in `tools/model.c`, against a card and a panel chip (the TM1638) that are strict about how they are driven.

- [A first session](#a-first-session): twenty minutes, key by key
- [The card is the tape](#the-card-is-the-tape)
- The games: [Lunar Lander](#lunar-lander), [Wumpus](#hunt-the-wumpus), [Asteroid](#asteroid), [Farmer Brown](#farmer-brown), [Blackjack](#blackjack), [Bagels](#bagels), [Horserace](#horserace), [Bandit](#bandit)
- [The teletype](#the-teletype), and [Microsoft BASIC](#microsoft-basic)
- [What is not as on a real one](#what-is-not-as-on-a-real-one)
- [How it works](#how-it-works): [time](#time), [one store to `$1742`](#one-store-to-1742-step-by-step), [stop and single step](#stop-and-single-step)
- [How fast it is](#how-fast-it-is)
- [Building and testing](#building-and-testing), and [what was not tested](#what-was-not-tested)

**New here?** [Esc](start-pages.md), as the very first key, shows a page that says how to begin, and starts programs by a digit. The card needs the text `KIM1.TXT` for that. It comes on the terminal, also with the panel plugged in, and the digit presses the keys for you, one by one.

## The keys

| Panel | On a KIM-1 | Terminal | What it does |
|---|---|---|---|
| `0` to `F` | the same | the same | A digit |
| `N` | AD | `N` | Now digits go into the address |
| `V` | DA | `V` | Now digits go into the byte |
| `+` | + | `+`, space or Return | The next address |
| `−` | (none) | `-` | The address before |
| `G` | GO | `G` | Start at the address on show |
| `S` | ST | `S` | Stop, wherever the program is |
| `P` | PC | `P` | Show where it was stopped |
| `R` | the switch SST | `R` | One instruction at a time, on or off |
| Reset | RS | reset | The menu: `2` starts again. What is in memory stays |

`Tab`, on the terminal only, changes it into [a teletype](#the-teletype).

## A first session

Six digits: the four on the left are an address, the two beside them the byte that is there. At the start they show some address and what happens to be in it.

**1. Look at a byte.** Press `N`, then `0` `2` `0` `0`. The digits say `0200`, and two figures of junk. If you mistype, go on typing: the address moves left, and the last four digits count.

**2. Put a program in.** Press `V`: digits go into the byte now. Then:

| Press | The digits say | The instruction |
|---|---|---|
| `E` `6` | `0200 E6` | Add 1 |
| `+` `F` `9` | `0201 F9` | to the byte at `$F9` |
| `+` `2` `0` | `0202 20` | Call the routine |
| `+` `1` `F` | `0203 1F` | at `$1F1F`, |
| `+` `1` `F` | `0204 1F` | which lights the six digits once |
| `+` `4` `C` | `0205 4C` | Jump |
| `+` `0` `0` | `0206 00` | to `$0200`, |
| `+` `0` `2` | `0207 02` | where it began |

An address goes low half first: `00 02` is `$0200`. That is the 6502's way.

**3. Check it.** `N` `0200`, and then `+` seven times. Each byte comes by.

**4. Run it.** `N` `0200` `G`. The last two digits race: 0 to FF, 300 steps a second. The routine at `$1F1F` shows what is in `$FB`, `$FA` and `$F9`, and your program counts in `$F9`.

**5. Stop it.** Press `S`. The digits say `0200 E6`: the instruction that would have been next. Press `G`, and it goes on.

**6. One instruction at a time.** Stop it with `S`, and press `R`. `SS` appears in the two spare digits at the right. Now each `G` does one instruction:

| Press | The digits say |
|---|---|
| `G` | `0202 20`: the 1 has been added |
| `G` | `0205 4C`: the call is done, as one step |
| `G` | `0200 E6`: it has jumped |

`R` again, and `G` runs free.

**7. Look inside.** While a program is stopped, its registers are in memory, and you can change them there:

| `$EF` `$F0` | `$F1` | `$F2` | `$F3` | `$F4` | `$F5` |
|---|---|---|---|---|---|
| Where it goes on, low half first | The flags | Stack pointer | A | Y | X |

If you look at another address, `P` brings back the one where the program stopped.

**8. Change it.** `N` `0200` `V` `C` `6`: now it takes 1 away. `N` `0200` `G`, and it counts down. That was the whole of programming, in 1976.

## The card is the tape

A KIM-1 kept programs on a cassette, each with a number. Here the number chooses a file on [our part of the SD card](sd-card.md): **the one whose name begins with those two figures.** Number 01 is `01LANDER.PTP`.

**To load number 01:**

1. `N` `17F9` `V` `01`: the number
2. `N` `1873` `G`: load
3. `0000` is on show: it is in. `FFFF`: there is no card, no such file, or a byte in it is wrong.

**To save,** say from where, and up to where:

1. `N` `17F5` `V` and the first address, low half first: `00` `+` `02` for `$0200`
2. `+` and the address **after** the last byte: `08` `+` `02` for `$0208`
3. `+` and the number: `20`. (These five bytes are next to each other)
4. `N` `1800` `G`. Then `0000`, or `FFFF`

If the card has a file with that number, it is written over and keeps its name. If not, the new one is `20.PTP`.

| Number | |
|---|---|
| `01` to `FE` | The file that begins so |
| `00` | When you load: the first file there is. Not for saving |
| `FF` | When you load: not to its own place, but to where `$17F5` says. Which file, `$17F7` says. Not for saving |

The files are paper tapes, as a KIM-1 punched them: plain text, `;` and then how many bytes, where to, the bytes, and their sum. So most KIM-1 programs that you find are such files already. Give one a name with a number in front, 12 characters at the most, and copy it to the card. `python3 tools/build_kim1.py card CARD.IMG` makes a card with all that is described here.

## The games

Eight from *The First Book of KIM* (1977), as their authors wrote them. The book lets them be [copied without restriction](../banks/computers/6502/software/kim1/README.md), and asks that you name who made them.

Each is loaded as above. Then `N`, its start, `G`. `S` stops it.

| Number | | Starts at |
|---|---|---|
| 01 | Lunar Lander | `0200` |
| 02 | Wumpus | `0305` |
| 03 | Asteroid | `0200` |
| 04 | Farmer Brown | `0200` |
| 05 | Blackjack | `0200` |
| 06 | Bagels | `0200` |
| 07 | Horserace | `0200` |
| 08 | Bandit | `0200` |

---

### Lunar Lander

*Jim Butterfield. Number 01, starts at `0200`.*

You are at 4,500 feet, and falling. **Left: your height. Right: how fast you fall.**

| Key | |
|---|---|
| `1` to `9` | Thrust. **5 holds the speed as it is.** Less, and you fall faster |
| `0` | Motor off. It does not start again |
| `F` | Show the fuel: `F` and the pounds that are left, of 800 |
| `A` | Show the height again |
| `G` | A new flight |

**Land at 5 or less.** The digits say `SAFE`, or `dEAd`.

A way down: `1` until the speed is in the nineties, then `5`. At about 1,500 feet `9`, and brake hard. At 15 or 20, `5` or `6`, and then you are on your own.

---

### Hunt the Wumpus

*Stan Ockers, after a game by Gregory Yob. Number 02, starts at `0305`.*

A cave of 16 rooms, 0 to F, each with four tunnels. In one of them sleeps Wumpus. The digits **write, in running letters:** `YOU ARE IN 4 - TUNNELS LEAD TO 1 3 7 F`. Then the four rooms stay on show.

| Key | |
|---|---|
| One of the four rooms | Go there |
| `P`, and then a room | Throw a can of gas into it. You have three |

- It tells you when something is **in a room next to you:** Wumpus, a pit, or bats.
- **A pit** is the end. **Bats** carry you to some other room.
- Walk in on Wumpus, and he eats you, or moves away.
- **The gas makes him friendly.** You win, and get a hug. But don't enter a room that has gas in it.
- Each can that misses wakes him, and he moves.

Draw a map. The letters take getting used to; when you read them well, put a smaller number than `0A` at `0229`, and they run faster. To play the same cave again, start at `0316`.

---

### Asteroid

*Stan Ockers. Number 03, starts at `0200`.*

You are flying through the asteroid belt. **Your ship is the short line at the bottom that blinks,** and it can stand in any of the six digits. The rocks are lines too. They fall: top of a digit, middle, bottom. If one gets to the bottom where you are, you are hit.

| Key | |
|---|---|
| `0` | Left |
| `3` | Right |

Hold a key for a moment: the game looks ten times a second. When you are hit, a number says how far you came. `S`, `N` `0200` `G` for another try.

The byte at `027E` is the speed.

---

### Farmer Brown

*Jim Butterfield. Number 04, starts at `0200`.*

You grow corn. Animals walk in over the digits to eat it. **Call each by its first letter, and it goes away.**

| `A` | `B` | `C` | `D` | `E` | `F` |
|---|---|---|---|---|---|
| Ant | Bird | Cow | Dog | Elephant | Fox |

It listens only when all of the animal is in sight. Call the wrong name, and it thinks that you mean somebody else. `000` means that the corn is gone.

A smaller number at `026A` makes them faster.

---

### Blackjack

*Jim Butterfield. Number 05, starts at `0200`.*

`SHUFFL`, and then `bEt? 20`: you have 20 dollars.

| Key | |
|---|---|
| `1` to `9` | Your bet. The cards are dealt at once |
| `3` | A third card, then `4` a fourth, and `5` a fifth |
| `0` | No more. The machine plays |

**Left: your cards. Right: one of the machine's.** `A` is an ace, 1 or 11. `F` is a ten or a face card. More than 21 is `bUStEd`. Five cards without that, and you win.

It keeps a real deck: a card that you saw does not come again before the next shuffle. For a second after the deal it hears no key.

---

### Bagels

*Jim Butterfield. Number 06, starts at `0200`.*

The machine has chosen four letters, each `A` to `F`. They may be the same. **Guess all four.**

Your guess stays on the left. On the right are two numbers:

- the first: right letter, right place
- the second: right letter, wrong place

If it has `CbFb` and you say `bAFd`, it says 1 and 1. `4 0` is the end. You have ten guesses; then it shows you. The next key starts a new game.

It waits four seconds after each answer, so that you can write it down. `G` clears the digits.

---

### Horserace

*Chuck Eaton. Number 07, starts at `0200`.*

Three horses, eight laps. They are three short lines, top, middle and bottom, and they run from left to right. When the first one goes out at the right, a new lap begins at the left. In the last lap there is a finishing line in the last digit. Then the picture stands still, and you see who won.

| Key | Horse | Where |
|---|---|---|
| `P` | Prince Charming | Top |
| `C` | Colorado Cowboy | Middle |
| `4` | Irish Rair | Bottom |

The key is the whip. Too much of it, and the horse is tired. One keyboard, three players.

---

### Bandit

*Jim Butterfield. Number 08, starts at `0200`.*

A slot machine. **Left: three wheels. Right: your money,** 25 dollars. Any key spins, for a dollar.

Three bars pay 15. The cherry in the left window pays 2, each time. 99 is the most that you can have. At 0 it gives no credit.

---

## The teletype

A KIM-1 could also talk to a teletype, and BASIC needs that. Press `Tab` on the terminal. It says who it is, and then an address and its byte. A program that prints, or reads a character, changes it over by itself. Reset always brings the digits back.

| Type | |
|---|---|
| `200` space | Look at `$0200` |
| `A9.` | Put `A9` there, and go to the next |
| Return | The next. `Ctrl-J`: the one before |
| `G` | Start at the address on show |
| `Ctrl-Z` | Stop: it is ST |
| `R` | One instruction at a time, on or off. `P`: where it stopped |
| `T` | The files on the card that have a number |
| `Q` | Print memory as a paper tape, from `$17F5` to `$17F7` |
| `L` | Read a paper tape that you paste into the terminal |
| Backspace | Forget what was typed |
| `Tab` | Back to the digits |

## Microsoft BASIC

Number 09, and it starts at `0000`, which is on show after a load. **So: load it, and press `G`.** It takes four seconds. Then look at the terminal. It is the one that Microsoft sold for the KIM-1: 9 digits, `DIM`, strings, `SIN`.

```
MEMORY SIZE?                Return
TERMINAL WIDTH?             Return
WANT SIN-COS-TAN-ATN? Y     N leaves more room

 48832 BYTES FREE
```

- **`SAVE 20`** puts the program on the card as number 20, and **`LOAD 20`** gets it. The numbers are 1 to 99, and without one it is `FE`. Both go through the monitor, as on a KIM-1. It shows `0000 4C` when it is done: **press `G`,** and BASIC goes on. After `FFFF` type `0`, space, `G`.
- **Any key stops a program.** So wait for `OK` before you type on.
- A line is 72 characters at the most.
- `PRINT FRE(0)` says a number below 0. Add 65536. It did so then, too.

## What is not as on a real one

| On a KIM-1 | Here |
|---|---|
| 1,024 bytes of RAM, and some more at `$1780` | All of it is RAM, up to `$FDFF`, but for `$1400` to `$1FFF`: monitor, ports and cells |
| A 6502, whose first ones had no `ROR` | A 65C02. The undocumented codes of the 6502 are other instructions here, or stop with their address on show |
| You had to type in the vectors for ST and BRK first, and 00 at `00F1` | Both are there from the start |
| The monitor is in ROM | It is in RAM, and comes back at every reset |
| 1 MHz | [0.57 to 0.76 of that](#how-fast-it-is). Pauses and the digits take as long as they did |
| Two timers | One. The second to be started stops the first. It takes 1.01 to 1.13 of its time |
| A timer can interrupt, by a wire from PB7 | It can't. The book's clock needs that wire, and does not run |
| The loudspeaker at port `$1700` | Nothing is on that port. What is stored there reads back |
| Digits lit by a program are as bright as the time they get | Lit or dark. One goes dark 50 to 65 thousandths of a second after the last time |
| Every way of storing reaches the ports | `STA`, `STX`, `STY` and `STZ` with an address do, and `STA` with an index. **A pointer does not:** `STA ($00),Y` is only RAM. No program in the book does that to a port. `INC $1742` works, and is seen at the next store that does |
| The ports answer at many addresses | A plain read is caught at `$1700` to `$1707` and `$1740` to `$1747` |
| Bit 7 of the segments goes nowhere | The same. The panel's points stay dark |
| The tape routines inside the monitor | `$1800` and `$1873` are there. The pieces they were made of are not: a program that has its own way with the tape stops, and shows where |

**On the terminal** a key is let go by itself after an eighth of a second, for a terminal does not say when that happens. Hold it, and its repeats keep it down.

**These routines are there,** at their addresses, and take and leave what they did: `SAVE` `1800`, `LOAD` `1873`, `NMI` `1C00`, `1C05`, `START` `1C4F`, `1C64`, `GOEXEC` `1DC8`, `PRTPNT` `1E1E`, `CRLF` `1E2F`, `PRTBYT` `1E3B`, `1E4C`, `GETCH` `1E5A`, `INITS` `1E88`, `1E8C`, `1E8E`, `OUTSP` `1E9E`, `OUTCH` `1EA0`, `AK` `1EFE`, `SCAND` `1F19`, `SCANDS` `1F1F`, `1F3D`, `KEYIN` `1F40`, `1F48`, `1F4E`, `INCPT` `1F63`, `GETKEY` `1F6A`, `CHK` `1F91`, `GETBYT` `1F9D`, `PACK` `1FAC`, `OPEN` `1FCC`, and the table at `1FE7`.

`GETCH` makes capitals of small letters, for a teletype had no others.

## How it works

Read [how a 6502 is made](apple1.md#how-a-6502-is-made) first: it is the same one, [`65c02.asm`](../banks/computers/6502/65c02.asm), for all [four computers](6502.md) in this ROM. [`kim1.asm`](../banks/computers/6502/kim1.asm) adds what a KIM-1 had around it. The monitor, [`monitor.asm`](../banks/computers/6502/software/kim1/monitor.asm), is 6502 code, and ours.

### Time

A game on a KIM-1 is full of waiting: a timer runs, or `SCANDS` is called fifty times. If that goes wrong, the game is unplayable. But VMH11 has no clock that a program could read, and no interrupt. **Something has to be counted.**

A program that runs for any time at all has a loop, and a loop has a jump backwards. So there the time is counted: the length of the way back, in bytes. A byte of 6502 code takes about 2 microseconds, on a KIM-1 and here. And a loop that calls something is longer than it looks: so an `RTS` counts too, 24 microseconds for itself, its `JSR` and what was called. (A `JMP` that goes back by 256 bytes or more counts 16 microseconds, for nobody has run through all of that.) After 256 of these a **tick** is over, about half a millisecond. Every tick looks at the terminal, and every 32nd at the keys and at which digits should go dark.

| Way to know the time | What it costs | |
|---|---|---|
| **At jumps backwards and `RTS`** | 10 steps in a branch, 10 to 20 in a `JMP`, 9 in an `RTS`. **3 to 5% of a program** | **Chosen** |
| Only at jumps backwards | 0.5% | It was so at first. The KIM-1's games were content with it, but a PET's clock went at half its speed in code that is full of calls |
| At every instruction | 8 steps each: 28% | Exact |
| When the program comes to a new page of memory | Nothing | A small loop stays in its page, and would never be stopped |
| Ask the keypad at every jump backwards | 840 steps and more: loops 10 times as slow | |
| Let the UART send, and see when it is done | Little | It would fill the terminal with junk |
| Only the reset button stops a program | Nothing | No timers, and where it was is lost |

Where the waiting is all that matters, it is counted in steps: `SCANDS` takes 3,085 microseconds, and lighting one digit 505. A read of a timer counts as time too. So a pause takes 1.01 to 1.13 of what it should: 14 were tried.

### One store to `$1742`, step by step

A KIM-1 lights one digit at a time. A program puts the segments into `$1740` and which digit into `$1742`, waits for half a millisecond, and goes to the next. All six seem to be lit.

The panel's chip holds all eight by itself, and to tell it one digit costs 553 steps. So the ROM does not pass stores on. **It asks at each store: did time go by since the one before?** If so, what was in the port until now was really seen.

The program is `LDA #$3F`, `STA $1740`, `STX $1742`, with X = 9: a 0 in the first digit. Here is the `STX`:

| Steps | Where | What happens |
|---|---|---|
| 1 to 3 | [the 6502's fetch](apple1.md#one-instruction-from-its-fetch-to-the-next) | The code is `$8E`. The end of the `STA` before jumps to `$0E8E`, where `STX` is |
| 4 to 19 | `ABSA` | `NXA` fetches each of the two bytes after it: they go to `TL` = `$42` and `TH` = `$17`. PC is on the last one now |
| 20 to 26 | | X goes to `VV`, and on to `STOIO` |
| 27 to 33 | `STOIO` | Is `TH` the page of the ports, `$17`? **Every such store asks this,** on all four computers: the cell `IOP` says which page it is |
| 34 to 42 | `STOIOS` | Yes. Is it a timer? `$42` AND `$B4` is 0, and a timer has 4. No |
| 43 to 51 | | Is it one of `$1740` to `$1743`? Yes |
| 52 to 57 | | `CALL EVENT` |
| 58 to 74 | `EVENT` | `T` and `CLK` are the time. Are they as at the last store? **Yes: the `STA $1740` was only just now.** Nobody saw what the port held between the two. Nothing to do |
| 75 to 81 | | Back |
| 82 to 91 | `STO3S` | The 9 goes into the RAM byte at `$1742`, so that the port reads back, and `NXD` goes on to the next instruction |

**91 steps,** 12 microseconds. A store to other RAM takes 60.

Then the program waits, and its loops move `T`. At the next store to the port `EVENT` finds that the time is another one. Now it looks at what the port held all that while: `$3F` in digit 9. The digits are 9, 11, 13 and so on, so that is the first. Three things can be:

| | The store takes |
|---|---|
| That digit is lit like that already. This is so nearly always | about 200 steps |
| It is new: `PNPUT` tells the chip | 840 steps |
| The segments are all dark | It is left to get old. Four turns without light, and it is put out |

So a picture that stands still costs next to nothing, however often the program draws it.

### Stop and single step

**`S`** is seen by the look at the keys, 61 times a second, and the next jump backwards does what a KIM-1's NMI did: the registers go to `$EF` to `$F5`, and the monitor shows the address. If the program is in the monitor at that moment, in `SCANDS` for example, it waits until it is out: so you see your own code, and not the monitor's. A program with no jump backwards at all ends soon. One that jumps to itself is stopped too.

**`R`** costs a running program nothing. `G` works out which instruction comes after the next one, and puts a code there that calls the ROM: two of them for a branch, which can go either way. Then it runs. When the ROM is called, it puts the program's own bytes back and goes to the monitor. A call of a monitor routine counts as one step, as on a KIM-1.

**A key bounces,** and a KIM-1's programs took care of that themselves. The ROM gives them the key as it is, and does nothing more.

## How fast it is

A KIM-1 ran at 1 MHz. A step is 1/7.3728 of a microsecond.

| The 65C02's test programs | Share of a KIM-1's speed |
|---|---|
| Every instruction | 0.57 |
| What only the 65C02 has | 0.68 |
| Decimal | 0.76 |

[Instruction by instruction](apple1.md#the-speed-of-each-instruction) it is as on the Apple 1, for it is the same processor.

| What touches the KIM-1's own | Steps |
|---|---|
| `STA $1742`, no time gone by | 91 |
| `STA $1742`, the same picture again | 196 |
| `STA $1742`, a new digit | 840 |
| `STA $1707`: start a timer | 393 |
| `LDA $1707`: is it over? | 119 |
| `LDA $1740`: a row of keys | 166 |
| `LDA` of an address whose low half could be a port's: `$00` to `$07`, `$40` to `$47` | 74, where another takes 27 |

All but the first were counted on a slower build, and may take up to 10 steps less.

`python3 tools/test_kim1.py speed` prints every instruction.

## Building and testing

```
sh tools/build_roms.sh                            the ROM, and into banks/shared/flash.bin as ROM bank 11
python3 tools/build_kim1.py card CARD.IMG         a card with the games and BASIC
python3 tools/test_kim1.py                        a minute: every part, with the panel and without
python3 tools/test_kim1_games.py                  45 seconds: the eight games are played, both ways
python3 tools/test_simulator.py kim1              the page's machine and its TM1638 against the model's
NODE_PATH=$(npm root -g) node tools/test_page.js --kim1
```

The KIM-1's part of [the ROM](6502.md#how-one-rom-can-be-four-computers) is 5,900 bytes of 15,491. The monitor is 1,523 bytes of its 2,048, and 328 more are at `$1400`.

[`simulator/index.html`](../simulator/index.html) has it all, with the panel: click its keys, or type. "Unplug the panel" shows it as it is with the terminal alone. The list presses the keys for you. The panel's 32 lights and its knob are only drawn there.

## What was not tested

- A real board, a real panel, a real card.
- A real KIM-1 beside it. How long things took on one was worked out from its clocks, and not measured.
- The other programs of the book. Which of the monitor's routines they call was looked up, and those are there. Only the eight were played.
- Any terminal but the page's own, and the small one in the tests.
