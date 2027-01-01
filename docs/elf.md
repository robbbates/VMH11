# The COSMAC ELF: an RCA 1802 in ROM bank 8

The 1802 of 1976 was the first microprocessor in CMOS. It ran on next to nothing and went into space, and hobbyists built a computer around it with a dozen chips: the COSMAC ELF of *Popular Electronics*. ROM bank 8 has that processor, and three machines that were made with it. Set the toggles for ROM bank 8 (+8 on) and press reset:

| Key | | Needs |
|---|---|---|
| `1` | **[The COSMAC ELF](#the-elf):** sixteen keys, two digits, a lamp, and a picture of 64 by 32 dots | Nothing |
| `2` | **[Elf/OS](#elfos):** Mike Riley's system, with BASIC, Forth, Lisp, an editor and an assembler | An SD card |
| `3` | **[The Studio II](#the-studio-ii):** RCA's game machine of 1977, with eight games by Paul Robson | An SD card |

RESET brings the menu back. On [the simulator's page](https://robbbates.github.io/VMH11/) the card is there already.

**None of this has been near the board, a panel, a real card or a real Picoterm.** It runs in `tools/model.c` and in the simulator.

- [The ELF](#the-elf): [a first session](#a-first-session), [the keys](#the-keys), [the card](#the-card), and [six programs](elf-programs.md) on a page of their own
- [Elf/OS](#elfos)
- [The Studio II](#the-studio-ii), and its games
- [How it works](#how-it-works): [one instruction](#one-instruction-from-its-byte-to-the-next), [one line of a picture](#one-line-of-a-picture-from-memory-to-the-wire), [time](#time)
- [What is not as on a real one](#what-is-not-as-on-a-real-one)
- [Building and testing](#building-and-testing), and [what was not tested](#what-was-not-tested)

# The ELF

There is no language here, and no letters. A program goes in byte by byte, and what it has to say comes on two digits and a lamp. With [the panel](panel.md) those light up. Without it, the terminal draws them.

```
 COSMAC ELF   STOP   KEYS 00
                                                                |
                                                                |    _    _
           the picture is here,                                 |   | |  | |
           if the program sends one                             |   |_|  |_|
                                                                |
                                                                |  Q   off
```

## A first session

Ten minutes. Press `1` in the menu.

**1. Put a program in.** Press `L`, for load. The top line says `LOAD`, and the address at the bottom is `0000`. Now type:

```
7 B Enter    3 0 Enter    0 0 Enter
```

Two keys make a byte, and Enter is the ELF's key IN: it puts the byte into memory and goes on to the next address. The line at the bottom shows `0000: 7B 30 00`. If you mistype, go on typing before you press Enter: the last two keys count.

**2. Run it.** Press `G`, and the lamp lights: `Q ON`. That is the whole program. `7B` is *lamp on*, which RCA called `SEQ`, and `30 00` is *go to 00*, or `BR 00`. So it puts the lamp on, over and over.

**3. Stop it** with `S`. The line at the bottom says where it was.

**4. Light the digits.** `L` again, and then

```
6 4 Enter    5 A Enter    7 B Enter    3 0 Enter    0 3 Enter    G
```

The digits show `5A`, and the lamp is on. `64` is `OUT 4`: *send a byte to the digits*. It takes the byte behind it, for at the start the 1802 uses one register both for where the program is and for where data comes from. And `30 03` goes back to itself, so that it stays there.

**5. Look at what is in memory.** Press `L`, and `P`. The top line says `LOCKED`: now nothing can be written. Enter shows one byte after another on the digits: `64`, `5A`, `7B`. `P` again unlocks it.

**6. One step at a time.** `L`, and then `R`. The digits show `5A`, for the first instruction has been done, and the address is `0002`. `R` again, and the lamp lights.

**7. Something that somebody wrote.** With a card: press `T`, pick a program, and `G`. `JUPITER` is the one to begin with. What each of them does, and why, is in [six programs for the ELF](elf-programs.md).

## The keys

| Keyboard | [Panel](panel.md) | On an ELF | |
|---|---|---|---|
| `0` to `9`, `A` to `F` | the same | the same | Two of them make a byte |
| Enter | `N` | IN | While loading: into memory, and on. While a program runs: the program sees it |
| `L` | `V` | LOAD | Back to address 0, to put bytes in |
| `G` | `G` | RUN | Start at address 0 |
| `S` | `S` | (none) | Stop |
| `R` | `R` | (none) | One instruction, and stop |
| `+` `-` | `+` `−` | (none) | The next address, and the one before |
| `P` | `P` | M/P | Lock the memory, and unlock it |
| `W` `T` | | (none) | To the card, and from the card |
| `M` | | (none) | The menu |
| Tab | | | Other characters for the dots, if you see letters in their place: [the three sets](chip8.md#the-dots) |

An ELF had only switches for LOAD, RUN and M/P. To change the tenth byte you went through the nine before it. `+`, `-`, `S` and `R` are ours.

**IN stays down** for 9 pictures, or 0.15 seconds, when it is typed: a terminal says when a key goes down, and never that it has come up. On the panel it is down as long as you hold it.

**RESET leaves the memory as it was,** until you start Elf/OS or a game. So a program that runs away can be stopped, and looked at.

## The card

`W` asks for a name and saves everything up to the last byte that is not 0. `T` lists what is there: a file `.ELF` is just the bytes, from address 0 on. They are in [the card's folder `TXT`](sd-card.md).

```bash
python3 tools/build_elf.py card CARD.IMG
```

makes a card with everything: our six programs, the eight games, and Elf/OS's disk. One file more goes on with

```bash
python3 tools/card.py add CARD.IMG MINE.ELF
```

In the simulator, open the file or drop it on the screen. [`tools/asm1802.py`](../tools/asm1802.py) makes one from RCA's names for the instructions.

# Elf/OS

Mike Riley's system for the 1802, on a disk on the SD card. If yours does not have it:

```bash
python3 tools/card.py add CARD.IMG ELFOS: banks/computers/elf/software/elfos.disk.gz
```

It says `Ready`, and a colon: type there.

| Type | |
|---|---|
| `dir`, `dir bin/`, `dir -l bin/` | What is on the disk, in a folder, and with sizes and dates |
| `chdir basic`, `chdir /`, `chdir` | Go to a folder, or back to the top; where am I? |
| `copy a b`, `rename a b`, `del a` | Files |
| `mkdir x`, `rmdir x` | Folders |
| `type a` | A text on the screen |
| `basic` | Rc/Basic: lines with numbers, `RUN`, `LIST`, `SAVE "NAME"`, `LOAD "NAME"`, `BYE`. Whole numbers only |
| `forth` | Rc/Forth: `WORDS` shows what it knows, and `BYE` leaves |
| `lisp` | Rc/Lisp. `bye` leaves |
| `edit my.txt` | An editor for lines. `i` and then text, until Ctrl-C. `1,9p` shows lines, `s` saves, `q` leaves |
| `asm hello` | Makes the program `hello` out of `hello.asm` |
| `pilot`, `mouse`, `vtl2` | Three more small languages |

**Try this:**

```
basic
load "/basic/lander"
run
```

You land on the moon: each second you say how much fuel to burn, from 0 to 9. That one is ours, and so is what is in the folders `basic`, `forth`, `lisp`, `pilot`, `mouse`, `vtl2` and `asm`. `type pilot/quiz.plt` shows how one of them is made.

Every program is a file in `/bin`. Whose they are, and his words on passing them on: [`banks/computers/elf/software`](../banks/computers/elf/software/README.md). In short: as you like, but not commercially.

**Two things in his languages that surprise:**

- **Lisp:** a function that ends in a bare number gives something else. Write `(add 1 0)` for the 1.
- **Forth:** `UNTIL` goes round again while the number on top is *not* 0. In other Forths it is the other way round.

Both are so with Riley's own emulator too, and not only here.

# The Studio II

RCA's game machine of 1977: an 1802 with the ELF's picture chip, 512 bytes of memory, a beeper, and two pads of ten keys. Few were sold. Between 2000 and 2013 Paul Robson wrote these games for it, and [allows everybody to pass them on](../banks/computers/elf/software/README.md#the-studio-iis-games).

Press `3`, and pick a game. `G` starts it again, `L` is the list, and `M` the menu.

| | Left pad | Right pad |
|---|---|---|
| Keyboard | `1` to `9` and `0` | `Q W E`, `A S D`, `Z X C` are 1 to 9, and `V` is 0 |
| | The arrows are 2, 4, 6 and 8 and the space bar is 0, on both pads at once | |
| [Panel](panel.md) | `0` to `9` | See below |

On the panel the right pad is for a second player, and it is a squeeze: `V` is 2, `D` 4, `F` 6, `A` 8, and `S` or `R` is 0, which fires. `N` is 1, `−` 3, `E` 5, `+` 7 and `B` 9. `G` starts again, `P` is the list, and `C` the menu. Several keys may be down at once.

| Game | Keys |
|---|---|
| Bucket Brigade | `0` starts, and left and right move the buckets under the bombs |
| Combat, for two | `G?` asks for a number: try `000`, `020` or `128`, and `V` starts. 4 and 6 turn, 2 and 8 drive, 0 fires. Nine hits win |
| Dot Eater | `0` starts, and the arrows choose where he turns next |
| Fuel Run | `G?`: 2 is easy, 4 medium, 6 hard. Then `6` starts each level. Up and down, left is the brake, and space fires; with the brake on it drops a bomb. Shoot the fuel dumps to refuel |
| Hockey, for two | `1` to `4`: hockey, soccer, pong, squash. Then `8` easy or `9` hard. 2 and 8 move, and 0 serves |
| Invaders | Left and right, and space fires. `0` starts again |
| Robot Rooms | The picture stays black until you press `5`, which starts each level. The digits around 5 walk in eight directions, and `V` fires |
| Space Rocks | `5` starts each level. Left and right turn, up moves, space fires |

The longer texts, with all of Combat's numbers, are [beside the games](../banks/computers/elf/software/studio2). A game of your own: a file `.ST2` on the card.

# How it works

## One instruction, from its byte to the next

The program counter is R3, which is `$0123`, and there is the byte `$15`. That is `INC 5`: *one more in register 5*.

All of the 1802's registers are in the page `$FE` of the RAM, each as two cells with the low half first. R3 is at `$FE16` and `$FE17`, and a cell named `PP` holds `$16`: "the program counter is there".

**1. Fetch,** in 11 steps, at `NEXT`:

| | | Steps |
|---|---|---|
| `LML PP` | The address register points to `$FE16` | 2 |
| `INC M+` | The cell goes from `$23` to `$24`, and the address register goes on to `$FE17` | 3 |
| `SUB #1` | A is `$23` again. Only if the page were over would that borrow | 2 |
| `LMPD JNC` | The address register becomes `$0123`: the high half from where it points, the low half from A. And the ROM jumps to the place that the byte there names | 4 |

**2. Do it.** Every code of the 1802 has a place of its own in the ROM, and that of `$15` is `$1515`:

| | | Steps |
|---|---|---|
| `INC R5L` | One more in the low half | 4 |
| `LDM VEC` | The address register points to a cell that says where to go on | 2 |
| `DISP JNZ` | If the low half did not become 0, go there | 2 |

If it did become 0, one more instruction raises the high half. The register number is worked out nowhere: it is *written into the place*. So there are sixteen pieces of nearly everything, which one macro writes.

Together that is 19 steps, or 2.6 microseconds. An ELF took 9.1.

**What does `VEC` say?** Usually "`NEXT`". But when time matters, it says "count first". That is 2 steps for a question that would otherwise be asked behind each instruction, whether it is a time to count or not.

## One line of a picture, from memory to the wire

`JUPITER` is running, and its picture is in the 256 bytes from `$0100`. We look at the fourth row of dots, which has the byte `$10` at its left end: a star.

**1. The time has come.** The ROM counts the 1802's machine cycles in a cell that runs over when something is due. That happens now: line 12 of 128. The program has just put `$0118` into R0, [as it has to](elf-programs.md#jupiter).

**2. Eight bytes.** `LINE1` takes the byte at `$0118`, as the chip would have done by DMA, and moves R0 on. Then it asks what is *different*: `$10` XOR what the terminal shows there now. That was nothing, so the answer is `$10`, and it goes into the page `DIF` at `$18`. 36 steps for each byte, and some 380 for the line.

**3. Three times the same.** The program puts R0 back to `$0118` three times, so that the dot is as high as wide. The ROM sees that it is the same place, and only moves R0 on by 8: some 90 steps.

**4. What goes to the terminal?** When the picture is over, `SHOW` looks through `DIF`. A character stands for two dots, one above the other, so it takes the rows in twos: 2 and 3. There is a bit in it. In the upper row that dot is dark, in the lower it is lit, and of the four characters that gives the *lower half block*.

**5. The wire.** It is the 4th column, in the screen's row 3. So these seven go out:

```
ESC  [  3  ;  4  H  $DC
```

At 115,200 bits a second they take 0.61 milliseconds. In the next picture the same byte gives the same dots, `DIF` stays 0, and nothing is sent at all.

**So a picture costs the line only what changes in it.** 192 characters fit into a 60th of a second. If more has changed, the rest comes with the next pictures, and the program does not wait for it: the 1802 keeps its speed, and the screen is a little behind. Jupiter needs some 600 characters, and so it is there after five pictures, or 0.08 seconds.

## What cannot be written

A store looks up the high half of its address in a table, the page `MAP`. Usually it finds the same page there. For a page that is ROM it finds another, which nobody reads.

It costs 1% of the speed. What for? *Invaders* stores into its own cartridge now and then. In a cartridge that does nothing. Here it destroyed the game, until there was that table. The ELF's switch M/P is done the same way.

## Time

An ELF's crystal is 1.76 MHz, and 8 of its ticks are a machine cycle. Most instructions take two: then VMH11 has 67 steps for each, if it is to be as fast.

| | Steps for an instruction, on average | Against an ELF |
|---|---|---|
| Nothing counted: Elf/OS | 27 | **2.4 times as fast** |
| Time counted: an ELF without a picture, and the Studio II | 42 | 1.6 times |
| Counted to the cycle: an ELF while it sends a picture | 64 | 1.05 times |

Elf/OS runs as fast as it can. The other two should not, or no one could play: **so they wait, until it is a 60th of a second since the last picture.** As the machine has no clock, the ROM reckons: this much for the 1802's work on average, this much for each character that was sent, and the rest is waited.

| A 60th of a second really takes | |
|---|---|
| The eight games of the Studio II, while they are played | 97 to 100% |
| Blink, Count and Catch | 99 to 101% |
| Jupiter | 92%: so it is 8% too fast, and it does not show |
| Add, while it waits for a key | 115% |

That is good enough for a game. It is not for a clock.

Time while the 1802 sleeps (`IDL`) is skipped, and waited at the end.

## What is where in memory

| | |
|---|---|
| `$0000` to `$F3FF` | The 1802's, 61K |
| `$F400` | `MAP`: which pages can be written |
| `$F500` to `$F7FF` | What waits for the terminal, what is different, and what the terminal shows. In Elf/OS: what its programs call for a key, a letter or a sector, and the same at `$FF00` |
| `$F800` to `$FDFF` | Keys and tables, a page to write into where nothing is to be written, and the card |
| `$FE00` | The registers, and all of the ROM's cells |

# What is not as on a real one

- **An ELF had 256 bytes.** This one has 61K.
- **The picture's speed is the terminal's:** see above. A program that changes the whole picture 60 times a second is seen in pieces.
- **A dot is four lines high.** The chip can show 128 rows, if the program does not go back with R0. A terminal has no such small dots, so four lines are laid over each other.
- **`NOP` takes no time while no picture is sent.** It is the 1802's code `C4`, and the ROM uses its place for its own purposes. So a loop that waits with `NOP`s is too fast. While an ELF sends a picture, they count as they should.
- **The Studio II's beeper** is the terminal's bell.
- **The Studio II's own ROM is not here.** It is RCA's, and nobody looked into it. Paul Robson's games need little of it, and that is [written anew](../banks/computers/elf/software/console.a18). RCA's own cartridges need more, and will not run.

# Building and testing

```
python3 tools/build_elf.py                              the 1802 code that the ROM brings with it, and the six programs
python3 tools/asm.py banks/computers/elf/elf.asm        the ROM
python3 tools/test_elf.py                               the tests, in some 15 seconds. Or a part: fuzz, elf, games, elfos
node tools/test_page.js --elf                           the simulator's page, in a browser
python3 tools/build_elfos.py                            Elf/OS's disk, from clones of Riley's repositories
```

- **The processor:** random programs of all 255 instructions run on the ROM and on [a second 1802](../tools/elf_ref.h), which was written from RCA's manual alone. After each instruction everything has to be the same: 45 million of them in each run of the test.
- **The games:** each is played for some seconds, with typed keys and with the panel. In every frame all registers, all of the memory and the picture are the same as in the second machine, which keeps its own time.
- **The ELF:** programs typed in, run, stopped, stepped and saved; each of the six; and the panel's digits.
- **Elf/OS:** files made, copied, and read again after a reset; BASIC, Forth, Lisp, VTL/2, Pilot, Mouse, the editor and the assembler, each with a program.
- **The page:** all of the programs and games start from its list, in a browser, and the dots that it draws are looked at. A phone too.

## What was not tested

- **The board, a panel, a card and a Picoterm.** None of it has been near them.
- **Whether the games are fun.** They were played by a script.
- **`xr` and `xs`,** which bring files over the serial line, and `visual02`, `zrun` and `patch`. They are on the disk, and nobody has run them here.
