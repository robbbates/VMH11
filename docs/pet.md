# A Commodore PET

ROM bank 11, number 3 on [its menu](6502.md): the PET of 1977, which was the first computer that came whole out of one box. Here it has 32K, a screen of 40 columns, the keyboard with the graphics signs, BASIC, and a disk drive, number 8, which is the SD card.

**It needs the card,** with `PET.SYS` and `PETOURS.ROM` in the folder `PET`. They and the programs are in [`software/pet/files`](../banks/computers/6502/software/pet/files), and on the simulator's card from the start. After pressing 3 it takes four and a half seconds until `READY.` is there.

**None of this has been near the board, a real card or a real terminal.** It runs in `tools/model.c`, and on the simulator's page.

- [A first session](#a-first-session), [the keys](#the-keys), [the signs](#the-signs-and-your-terminal), [the card is the drive](#the-card-is-the-drive)
- [Programs of our own](#programs-that-are-on-the-card), and [twenty games from outside](#games-from-outside)
- [Commodore's own ROMs](#commodores-own-roms), if you have them
- [What is not as on a real one](#what-is-not-as-on-a-real-one)
- [How it works](#how-it-works), [how fast it is](#how-fast-it-is)
- [Building and testing](#building-and-testing), and [what was not tested](#what-was-not-tested)

## A first session

Type small letters: they are the PET's letters, and it shows them as capitals. [Esc](start-pages.md), as the very first key, shows a page with the beginning of this.

| Type, and Enter | |
|---|---|
| `print 2+2` | It says ` 4` |
| `10 print "hello "; : goto 10` | A line with a number is a program's |
| `run` | The screen fills. **Ctrl-C** is the key STOP |
| `list` | The program |
| | Now **go up to the line 10 with the arrows,** type over what you want to have otherwise, and press Enter. The line is changed. Whatever stands on the screen can be entered again: that is the famous editor |
| `save "hello",8` | On the card, as `HELLO.PRG` |
| `load "$",8` and `list` | What is on the card. (That is a program too. Yours is gone from memory then) |
| `load "life",8` and `run` | Conway's Life |

RESET goes back to the menu, and 3 from there to your program: `list`.

## The keys

| Here | On a PET |
|---|---|
| `a` to `z` | The letters |
| `A` to `Z`, with Shift | **The graphics signs** on those keys |
| The arrows, Home, End | The cursor, HOME, and CLR: a clean screen |
| Backspace, Insert | DEL, INST |
| Ctrl-C, or Esc | STOP |
| Ctrl-R, Ctrl-O | RVS on and off: what is typed after it is in reverse |
| Ctrl-G | SHIFT with the next key, for the signs on `1`, `@`, `+` and so on |
| Ctrl-L | Capitals count as letters too, and again not. For a listing from a PC that has only capitals: **press it before you paste one** |
| **Ctrl-K** | This list, at the right of the screen. Again: away |
| **Tab** | [Other signs](#the-signs-and-your-terminal) |

A program that asks the keyboard's wires themselves sees a key go down and come up again. A terminal says only that it was typed. So it is down for 8/60 of a second, and for as long as the terminal repeats it. Some terminals can say when a key is let go (the kitty protocol). Those are asked to, and then it is exact. The simulator's page does it.

## The signs, and your terminal

A PET has 64 signs for boxes, curves, playing cards and bars, and most terminals don't know them all. So there are four ways to send them, and **Tab goes from one to the next.** The screen is drawn again at once.

| | For | What you get |
|---|---|---|
| Picoterm's | A Picoterm with its font NuPetSCII | All of them, as they were |
| UTF-8 | A terminal on a PC | Unicode has all of them, 20 in a part that is from 2020. Does your font have those too? |
| IBM PC | A terminal with code page 437 | Lines and blocks, and for the curves and some others the nearest |
| Plain | Any other | `+`, `-`, `|`, `#` and the like |

It starts with the Picoterm's. `poke 59468,14` brings the PET's other characters, with small letters, and `poke 59468,12` these. The simulator's page draws every sign by itself, whatever font the browser has.

**Lines:** a PET has 25, and a terminal may have 24. It is asked at the start. With 24 the picture moves up by one when the cursor is in the last line.

## The card is the drive

Number 8, as BASIC has it. Files go into [the card's folder](sd-card.md#the-folders) `PET`.

| | |
|---|---|
| `load "name",8` and `save "name",8` | `NAME.PRG`. `"na*"` is the first that begins so, and `"*"` the first of all. A `?` is any letter |
| `save "@0:name",8` | Over one that is there |
| `verify "name",8` | Is it the same as in memory? |
| `load "$",8`, `list` | The list |
| `open 2,8,2,"name,s,w"`, `print#2,a$`, `close 2` | A file of data, `NAME.SEQ`. `,s,r` reads it, with `input#2` or `get#2` |
| `open 15,8,15,"s0:name"`, `close 15` | Delete it. `"r0:new=old"` gives it another name |
| `open 15,8,15`, then `input#15,a,b$,c,d` in a program | What went wrong: `62, FILE NOT FOUND,00,00` |

A name has eight letters and digits here, and what is over is left off. Three files can be open at once. `8` may be left out. There is no tape: devices 1 and 2 are not there, nor is a printer.

## Programs that are on the card

| | |
|---|---|
| `LIFE` | Conway's Life in the 6502's own code, by Robb Bates. Space starts afresh |
| `CATCH` | Stars fall, and `4` and `6` move the basket, by the same |
| `MAZE` | One line, two signs and chance. It never ends |
| `CLOCK` | `TI$`, in large digits |
| `SIGNS` | All 128 signs, and each in reverse |
| `POKER` | Five cards, and they look like cards: a PET had hearts, spades, diamonds and clubs on its keys. `1` to `5` keep one, Enter changes the others |
| `PETFALL` | [petfall](https://github.com/RafaelOstertag/petfall), by Rafael Ostertag: fly down a pit that gets narrower. `a` and `d`. In C, and under [a BSD licence](../banks/computers/6502/software/pet/petfall/LICENSE) |

A `.PRG` from anywhere goes into the folder `PET`, its name cut to eight letters, and `load` takes it. On the simulator's page, drop it on the screen.

## Games from outside

What counts for a PET is whether programs run that were written for a real one: machine code that writes straight to the screen and asks the keyboard's wires. We tried twenty from [the collection at zimmers.net](https://www.zimmers.net/anonftp/pub/cbm/pet/games/), for 40 columns and 32K, with our own ROM. **None of them is here,** for we have not found a word of their authors' that allows it.

**Speed: how many of the 6502's clocks go by in a second. 1.00 is a real PET.**

| | Speed | |
|---|---|---|
| Astro-Rescue | 0.89 | Plays |
| Frogger | 0.81 | Plays. It has an introduction of 80 seconds, in BASIC |
| Missile Command | 0.81 | Plays |
| Pet-Man | 0.79 | Plays |
| petfall | 0.79 | Plays. This one is on our card |
| Gridrunner | 0.77 | Plays |
| Microchess 2.0 | 0.75 | Takes moves and answers |
| Night Drive | 0.74 | Plays |
| Scramble | 0.70 | Plays |
| Berzerk | 0.69 | Plays. Hold the key down |
| Galaga | 0.66 | Plays |
| Invaders, two copies of it | 0.66 | Plays |
| Cosmiads | 0.63 | Plays. `S` starts it, after half a minute |
| Defender, of 2020 | 0.62 | Plays. It asks first which keys you want |
| Pet-Kong | 0.62 | Starts, up to "How high can you climb?". The game behind that was not reached |
| Lode Runner | 0.60 | Its menu works, and it shows how it is played. No level was played by hand |
| Hive Dive | 0.57 | Plays |
| River Run | 0.54 | Plays |
| **Acrobat, Trek 3D** | | **Don't run.** They call places in the middle of Commodore's older ROM |

- **What is missing in all of them is the sound.** A PET made it with a wire of its port to a loudspeaker, and there is none on this computer.
- They are a third slower than they were. In a game that is timed by the interrupt, the rocks fall as fast as they did, and only what is worked out between takes longer.

## Commodore's own ROMs

`PETOURS.ROM` is Microsoft's BASIC, from the source that they gave out, and a kernal and an editor that we have written new. A program that calls the PET's ROM by the table at its end runs with it. One that jumps into the middle does not, but for four places that many use: two for interrupts, and two where programs in C open and close a file. So whoever has the ROMs of a real PET can use those. They are Commodore's, and nobody has allowed us to pass them on. They are not here, and not on our card.

It has to be **BASIC 4.0 for 40 columns, the graphics keyboard and 60 Hz:** the set 901465-23, -20, -21, 901447-29 and 901465-22, which every emulator of a PET uses too. Put them on the card under these names, in the folder `PET`:

| Name | From | Bytes | Chip |
|---|---|---|---|
| `PETB000.ROM` | `$B000` | 4,096 | 901465-23 |
| `PETC000.ROM` | `$C000` | 4,096 | 901465-20 |
| `PETD000.ROM` | `$D000` | 4,096 | 901465-21 |
| `PETE000.ROM` | `$E000` | 2,048 | 901447-29 |
| `PETF000.ROM` | `$F000` | 4,096 | 901465-22 |

With [`tools/card.py`](../tools/card.py) they go into the right folder by their names. On the simulator's page, drop them on the screen, all five at once.

If all five are there, the PET starts with them and says that it is Commodore's BASIC 4.0. If one is missing or it is another set, it takes ours. To go back to ours: delete one. The ROM puts eight `JMP`s into the copy in RAM, where the real one would talk to the drive's cable, and three more where it waits for a key, prints and asks for STOP.

**This has not been tried with the real ones,** for we have none. It was tried with five files of our own, which have the same things at the same places.

## What is not as on a real one

| On a PET | Here |
|---|---|
| Sound, by the user port | None |
| 1 MHz | [0.77 to 0.82 of that in BASIC](#how-fast-it-is), and 0.54 to 0.89 in games |
| 60 interrupts a second, by the picture | By [counting](#the-clock): 52 to 70 of them, most often within a tenth of what it should be |
| `RUN` reads the line that it stands on | The same. So after a RESET, with the old picture still there, clear the screen first (End), and then type it |
| `SHIFT` and STOP together load from tape | No tape |
| The timers of the chip at `$E840` | Timer 1 and timer 2, both as in "how long until". Their interrupts don't come. The shift register, which made the sound, does nothing |
| `PEEK(59410)`, a row of keys from BASIC | Only if the program has turned the interrupts off, and up to 1/60 of a second late. `PEEK(151)` is right at any time |
| A sign that is stored is seen at once | After a fortieth of a second at most. Once in a while a sign waits 0.4 seconds: see [the screen](#the-screen) |
| Empty sockets at `$9000` and `$A000` | They are taken: the other half of this PET lives there |
| Codes that are no instruction do something strange | `BAD CODE`, with the place, and `READY.` |
| Joysticks, printers, a second drive | None |

Pasting a listing into the terminal goes at some 185 characters a second, for each of them is a key that goes down and up. 200 lines take half a minute. A file on the card is quicker.

## How it works

**Most of it is 6502 code, and is on the card.** Where a PET had two empty sockets, `$9000` to `$AFFF`, lies [`PET.SYS`](../banks/computers/6502/software/pet/system.asm). Between two instructions of the PET's it takes over, looks at the keys, or is the disk drive, and goes back. The PET can't tell. Only what has to be quick is in the ROM: [`pet.asm`](../banks/computers/6502/pet.asm), 1,270 bytes.

### The clock

A PET's heart is an interrupt, 60 times a second: it reads the keys, lets the cursor flash, and moves the clock `TI` on. VMH11 has no clock and no interrupt. So it is [counted, as for the KIM-1](kim1.md#time): each jump backwards is as much time as it is long, and each `RTS` is 24 microseconds. After 512 of them there is a **tick**, and after 32 ticks an interrupt: the 6502 goes on at the address in `$FFFE`, as if the wire had asked.

How good is that? `TI` was held against the real time:

| | `TI` counts, of what it should |
|---|---|
| An empty loop in BASIC | 1.12 |
| Sines, square roots | 1.02, 1.00 |
| Strings, `POKE`s, `PRINT` | 0.92, 0.95, 0.86 |
| Eight games | 0.69 to 1.34, and most of them 0.93 to 1.18 |

The games' own interrupts come from the same. If a program turns interrupts off for good and asks `$E813` whether the picture has begun again, as many games do, it is told so at the same time.

### The screen

The PET's screen is RAM from `$8000` on, and programs write there as they like. To catch every store would cost at every store. So nobody does. **At every other tick the ROM looks at one of the 25 lines,** so it is round in a fortieth of a second, and adds up its 40 signs in a way that gives one byte. Is it another one than the last time? Then something in the line has changed: it is held against a copy at `$9000`, sign by sign, and what differs is sent to the terminal. A line that stands still costs some 200 steps. The ticks between are for the serial line, the keys and the timers.

Two different lines can give the same byte, one time in 255. So at each interrupt one line's byte is spoilt on purpose, each time another's. After 25 of them, 0.4 seconds, that is put right too.

The line to the terminal takes 11,520 characters a second. All 1,000 signs of a new screen take a tenth of a second, or more if they are far apart. So a game that changes everything at every picture is seen to lag.

### The keys

What the terminal sends goes into a row of waiting keys. At each interrupt `PET.SYS` takes the next one, and presses it: it sets the eight bits of that row, which a program finds when it chooses a row at `$E810` and reads `$E812`. After 8/60 of a second it lets go.

- The PET's own interrupt reads the rows, and so it gets the key as it always did.
- While BASIC waits for a line, nobody has to see a key go up and down. Then they go straight into the PET's buffer, and typing is quick.
- **A game that has its interrupts off** gets its keys all the same: the ROM looks at them between two of its instructions, if its code is below `$8000`.

### The disk drive

A PET talks to its drive by eight routines: you, number 8, listen. This is for your channel 2. Here is a byte. Now talk. In our kernal they are `JMP`s to `PET.SYS`, and in Commodore's they are made into such. What the drive would have done itself, names, files, error messages, the directory as a program, is done there. Five codes that are no instruction of the 6502's ask the ROM [for the card](apple1.md#the-roms-own-calls).

## How fast it is

| | Takes | `TI` says |
|---|---|---|
| `for i=1 to 1000:next` | 1.14 s | 1.28 s |
| 100 sines | 4.2 s | 4.2 s |
| 100 square roots | 6.5 s | 6.5 s |
| 1000 times `a$="ab"+"cd"` | 4.2 s | 3.8 s |
| 100 lines of 30 signs | 3.0 s | 2.6 s |
| 600 `POKE`s to the screen | 10.3 s | 9.8 s |

The 6502 itself does [0.57 to 0.76](kim1.md#how-fast-it-is) of a 1 MHz one in test programs that use every instruction, and the screen, the keys and the 60 interrupts come on top of that, 10 to 25 in a hundred. **In BASIC that makes 0.77 to 0.82 of a real PET's speed.** Loading from the card goes at 2.5K a second.

## Building and testing

```
python3 tools/build_pet.py files                  PET.SYS, PETOURS.ROM and the programs
sh tools/build_roms.sh                            the ROM
python3 tools/build_pet.py card CARD.IMG          a card with all of it
python3 tools/test_pet.py                         a minute. The terminal in the test holds all it was sent against the PET's screen
NODE_PATH=$(npm root -g) node tools/test_page.js --pet
```

`PET.SYS` is at `$9800` to `$ADAE`, with its tables from `$9000`, and may go to `$AFFF`. BASIC has 31,743 bytes free, as on a PET with 32K.

## What was not tested

- The board, a real card, a real Picoterm.
- Commodore's own ROMs.
- A real PET beside it. How fast one was has been worked out from its clocks.
- The games only as far as the table says. Each was played for a minute or so by a program that pressed its keys, and the picture looked at.
