# Zork

Zork's ROM makes VMH11 a Z-machine: the machine that Infocom wrote its adventures for, and that
Inform still compiles for today. Set the toggles for Zork's ROM, put in a card with a story on
it, and you are standing in an open field west of a white house.

The ROM is the Z-machine, versions 3, 5 and 8, all of each but what is [left out](#what-was-left-out).
A story is a file on the SD card. Zork I, II and III are version 3, and are in [`banks/games/zork/stories/`](../banks/games/zork/stories),
under the MIT licence that Microsoft gave their source in November 2025:
[`banks/games/zork/stories/README.md`](../banks/games/zork/stories/README.md) says where each file came from.
**Five more by other people are there and on the page:** Adventure, Tristam Island, The Ghosts of Blackwood Manor, Vanyar and The Library of Horror. Nearly every story written
with Inform since 1995 is version 5 or 8, and most of them play: [where to get them](#where-to-get-stories),
and [which were tried](#stories-that-were-tried). The source is [`zork.asm`](../banks/games/zork/zork.asm),
written to be read.

**None of this has been near the board or a real card,** like the rest of the machine. It runs
in `tools/model.c`, against a card that is strict about how it is driven.

- [Playing](#playing), [saving](#saving), and [UNDO](#undo)
- [Where to get stories](#where-to-get-stories), [whether one fits](#whether-a-story-fits),
  and [stories that were tried](#stories-that-were-tried)
- [Putting a story on a card](#putting-a-story-on-a-card), and [on the simulator page](#on-the-simulator-page)
- [How long things take](#how-long-things-take)
- [How it works inside](#how-it-works-inside): [a story of 512K in a machine that sees 64K](#a-story-of-512k-in-a-machine-that-sees-64k),
  [one instruction, from its fetch to the next](#one-instruction-from-its-fetch-to-the-next),
  [one sentence, from its packed form to the screen](#one-sentence-from-its-packed-form-to-the-screen),
  [what versions 5 and 8 add](#what-versions-5-and-8-add)
- [Memory](#memory), [sizes](#sizes), [what was left out](#what-was-left-out)
- [Writing a story of your own](#writing-a-story-of-your-own)
- [Building it](#building-it), [testing it](#testing-it), and [what was not tested](#what-was-not-tested)

## Playing

Hold RESET, set the toggles for Zork's ROM (only +16 on), and let go.

| | |
|---|---|
| One story on the card | It starts at once: 1.1 seconds from reset to the first prompt for a Zork, under 5 seconds for nearly every other story (Violet takes 15) |
| More than one | A list, with a number before each name, and `Which?`. Press the number. After 9 come letters, `A` to `M`. The first 22 are listed |
| None | `No story`. Put a card with one in, and press any key |
| No card, or a card that is not one of ours | `No card`. The same |
| A file that is not a story of version 3, 5 or 8 | `Not a story`, and any key goes back to the list |
| A story with more dynamic memory than there is room for | `Too big to play here`, at once, and any key goes back to the list. [Whether a story fits](#whether-a-story-fits) says how to know beforehand |
| A long story with a part missing | `Not on the card: DREAM.Z8C`, naming the part |
| A long story with a part shorter than it should be | `Cut short: DREAM.Z8C` |

A story is any file with `.Z` in its name: `ZORK1.Z3`, `CURSES.Z5`, `DREAM.Z8`. A story longer
than 128K is on the card in [parts](#putting-a-story-on-a-card), and the list shows only its first.

- **The top line is the status line** in version 3: the room on the left, and the score and the moves on the
  right, or the time. A story of version 5 or 8 draws its own top lines, as many as it wants.
- **Type what you want to do, and Enter.** `open mailbox`. `go north`, or `north`, or `n`.
  `take all`. `inventory`, or `i`. `look`, or `l`. The story tells you when it does not know a word.
- **Backspace rubs out.** A line can be as long as the rest of its line on the screen, or what
  the story has room for if that is less.
- **The text wraps at whole words.** After a screen of lines with no key from you it says `[MORE]`, and
  waits for any key.
- **Ctrl-C asks nothing and breaks nothing.** Neither does any other key that is not a letter:
  they are not taken.
- **`quit`** ends the story, after it has asked if you are sure. Then any key goes back to the
  list of stories. **`restart`** starts it again.
- **A card that is pulled out while you play:** the next time the story needs a part of itself
  that is not in memory, the machine says `Card?`. Put the card back, press any key, and the game
  goes on.
- **A story that asks for a key within so many seconds** gets no timer: the ROM tells it, in its header, that there is
  none, as the Standard asks, and the story waits for the key as long as it takes.

## Saving

`save` asks `File:`. Type a name of up to 8 characters, and Enter. The game goes on the card as
that name with `.SAV` after it, and the story says `Ok.` A name that is there already is
written over. `restore` asks the same, and puts you back where you were, whatever has
happened since, and whether or not the power has been off.

- **A saved game is as big as the story's dynamic memory, and a little more:** 12K for the three
  Zorks, and 42K for The Dreamhold. Zork's folder on the card has room for 255 files.
- **If it cannot be saved,** the story says so (`Failed.` in a Zork) and goes on: the card is out, or full, or
  will not be written. Nothing is lost but the save. Put the card right and save again.
- **A saved game belongs to its story.** Restoring Zork II's into Zork I fails.
- **Capitals and small letters are different letters** in a name, as everywhere on the card.
- **If the card fails in the middle of a restore,** the story is half one game and half
  another. So it says `Failed` and starts again from its beginning.

## UNDO

A story of version 5 or 8 may keep the game as it was before each move, so that `undo` takes the move back. The ROM
keeps **one move** back, as the Standard asks: a second `undo` in a row is told that it can't. The game is kept in a
file of its own on the card, `UNDO.UND`, beside the stories.

- **Only what a move changed is written:** the sectors of the dynamic memory that the move stored in, and the stack.
  So a move costs a few sectors more, not the whole game. The first move after the story starts writes all of it.
- **After the power has been off,** there is nothing to take back: the story says so.
- **With the card out,** the story is told that this move could not be kept, and what it says of that is its own.
  The move itself goes on as it would, and `Card?` comes with the next sector the story needs.
- Version 3 has no UNDO.

## Where to get stories

[The IF Archive](https://ifarchive.org/indexes/if-archive/games/zcode/) holds thousands of story files, in
`games/zcode`: those ending in `.z3`, `.z5`, `.z8` and `.zblorb` are the ones for this ROM. A `.zblorb` is a story
in a wrapper with its pictures and sounds, and the tools take the story out of it. The archive's competition folders
(`games/competition1995` and after) have more. [IFDB](https://ifdb.org) is the place to find what is worth playing:
search it, and it says which archive file each story is.

**A story's licence is its author's.** Most say that you may play the file and pass it on free. Only stories whose
terms let them be passed on are in this repository: the three Zorks, five by other people, and test stories.

## Whether a story fits

Three things say whether Zork's ROM plays a story, and all three are in its first 32 bytes:

| | Version 3 | Versions 5 and 8 |
|---|---|---|
| The version: the story's first byte | 3 | 5 or 8 |
| How long the file is, at the most | 128K | 256K for 5, 512K for 8 |
| Its **dynamic memory**, the word at bytes `$0E` and `$0F` (high byte first): the part it changes, which stays in RAM | 52,224 bytes | 50,176 bytes |

Versions 1, 2, 4, 6 and 7 are not played: 1 and 2 are Infocom's first releases of Zork, 4 is four of its later
stories, 6 is its stories with pictures, and 7 was hardly used.

On a PC, `tools/zstories.py info` says it for any number of files, and takes a `.zblorb` too:

```
python3 tools/zstories.py info *.z5 *.z8 *.zblorb
file                             version release  serial    length  dynamic  Zork's ROM
LostPig.z8                             8       2  080406   285,080   42,554  plays
Savoir-Faire.zblorb                    8       8  040205   309,728   50,269  Too big to play here: 50,269 bytes of dynamic memory, and there is room for 50,176
advent.z6                              6      10  011123   117,904   19,520  Not a story: version 6 and the others are not played
```

**What fits is most of them.** Of the stories in the archive's `games/zcode` folder, counted once for each issue,
416 of the 420 of version 5 fit, and 217 of the 248 of version 8: 95% of the two together. A version 8 story is
usually a big one, and the 31 that don't fit are big ones too. [`docs/adventures-count.md`](adventures-count.md)
has a wider count, by how much dynamic memory each has.

**Fitting is not the same as being quick.** The more dynamic memory a story has, the fewer slots are left for the rest
of it, and the more often a turn has to read from the card: [how long things take](#how-long-things-take).
A story with dynamic memory under 30K is quick. One near the limit can take seconds a turn.

## Stories that were tried

These are well-loved stories from the IF Archive. Each was started on the ROM in the model and played for 15 ordinary
commands (`look`, `inventory`, the directions, `wait`, `take all` and the like). **All of them play:** none stopped,
none said `Bad code`, and each answered each command as a story does. The Dreamhold and Jigsaw were played
further, through to the end and for 1,394 moves; their times are from those.

| Story | By | File | Version | Size | Dynamic memory | Start | The usual turn | The slowest |
|---|---|---|---|---|---|---|---|---|
| 9:05 | Adam Cadre | `905.z5` | 5 | 85K | 6,742 | 1.4 s | 0.44 s | 0.67 s |
| Adventure | Crowther and Woods, Inform's version | `Advent.z5` | 5 | 135K | 17,864 | 1.9 s | 0.60 s | 0.96 s |
| Balances | Graham Nelson | `Balances.z5` | 5 | 73K | 9,372 | 1.3 s | 0.30 s | 0.55 s |
| Bedlam | Michael Zey | `bedlam.z5` | 5 | 58K | 5,008 | 1.0 s | 0.22 s | 0.34 s |
| Christminster | Gareth Rees | `minster.z5` | 5 | 223K | 21,034 | 2.1 s | 0.45 s | 0.69 s |
| Curses | Graham Nelson | `curses.z5` | 5 | 253K | 26,163 | 2.2 s | 0.31 s | 0.73 s |
| The Dreamhold, the whole game | Andrew Plotkin | `dreamhold.z8` | 8 | 377K | 40,753 | 3.4 s | 1.88 s | 3.70 s |
| The Edifice | Lucian Smith | `edifice.z5` | 5 | 177K | 16,827 | 1.8 s | 0.03 s | 0.76 s |
| Galatea | Emily Short | `Galatea.zblorb` | 8 | 260K | 19,475 | 2.3 s | 0.95 s | 1.25 s |
| Heroine's Mantle | Andy Phillips | `Heroine.z8` | 8 | 511K | 29,565 | 2.8 s | 0.42 s | 0.82 s |
| Jigsaw, 200 moves | Graham Nelson | `Jigsaw_Game.z5` | 5 | 256K | 28,558 | 2.4 s | 0.64 s | 2.56 s |
| Lost Pig | Admiral Jota | `LostPig.z8` | 8 | 278K | 42,554 | 4.6 s | 2.13 s | 2.67 s |
| Metamorphoses | Emily Short | `metamorp.z5` | 5 | 173K | 23,174 | 2.2 s | 0.51 s | 0.98 s |
| Photopia | Adam Cadre | `photopia.z5` | 5 | 234K | 13,251 | 0.2 s | 0.52 s | 1.50 s |
| Shade | Andrew Plotkin | `shade.z5` | 5 | 106K | 10,697 | 1.6 s | 0.41 s | 1.49 s |
| Spider and Web | Andrew Plotkin | `Tangle.z5` | 5 | 216K | 28,815 | 2.4 s | 0.38 s | 0.51 s |
| Theatre | Brendon Wyber | `theatre.z5` | 5 | 181K | 19,327 | 1.9 s | 0.21 s | 0.34 s |
| Vespers | Jason Devlin | `vespers.z8` | 8 | 302K | 32,538 | 3.4 s | 1.39 s | 2.03 s |
| Violet | Jeremy Freese | `Violet.zblorb` | 8 | 435K | 46,839 | 14.7 s | 4.4 s | 12.3 s |

**The five that are here were played further,** each instruction held to the reference: Vanyar to its end, 100 points of 100, by its author's list of moves. Tristam Island for 505 moves, and Ghosts for 185, to 260 points of 410.

| Story | File | Size | Dynamic memory | The usual turn | The slowest |
|---|---|---|---|---|---|
| Adventure | `ADVENT.Z5` | 79K | 14,237 | 0.26 s | 1.54 s |
| Tristam Island | `TRISTAM.Z3` | 123K | 11,366 | 0.06 s | 0.38 s |
| The Ghosts of Blackwood Manor | `GHOSTS.Z5` | 109K | 10,115 | 0.27 s | 1.33 s |
| Vanyar | `VANYAR.Z5` | 72K | 11,808 | 0.68 s | 1.66 s |
| The Library of Horror | `HORROR.Z3` | 40K | 2,882 | 0.05 s | 0.20 s |

"Start" is from the story's choice in the list to its first prompt, with the keys that its opening screens ask for.
"Size" is the story, out of its `.zblorb` where it has one.

**Two that were tried do not fit:**

| Story | By | File | Version | Size | Dynamic memory | |
|---|---|---|---|---|---|---|
| Savoir-Faire | Emily Short | `Savoir-Faire.zblorb` | 8 | 302K | 50,269 | `Too big to play here`: 93 bytes too many |
| Pytho's Mask | Emily Short | `pytho.z8` | 8 | 262K | 54,976 | `Too big to play here` |

**Most turns are under a second.** In four stories they are not: The Dreamhold, Lost Pig, Vespers and Violet. Lost Pig and Violet have the most
dynamic memory, and so the fewest slots for the rest of the story (30 and 22, where a Zork has 95): Violet reads
some 200 sectors a turn. Vespers has 50 slots, but wanders over more of itself in a turn. The Dreamhold is near Lost
Pig's memory, and its whole game takes 1.9 seconds a turn. The card's speed is what holds these back:
a sector is 17 thousandths of a second to read, bit by bit.

## Putting a story on a card

Stories and saved games have [a folder of their own](sd-card.md#the-folders) on the card, `Z`. [`sd-card.md`](sd-card.md#getting-files-to-and-from-a-pc)
has the tools:

```
python3 tools/card.py make CARD.IMG banks/games/zork/stories           a new card with the eight stories (and the folder's other files)
python3 tools/card.py add CARD.IMG curses.z5       a story on to a card that is there
python3 tools/card.py add CARD.IMG Galatea.zblorb  a story in its wrapper: the story is taken out of it
dd if=CARD.IMG of=/dev/sdX                         on to a real card (Linux: any program that copies images will do)
```

- **The name must have `.Z` in it,** and be 12 characters at the most: that is how the ROM
  tells a story from a program or a saved game. The tools name it so: the file's name, 8 letters at the most, in
  capitals, and `.Z` and its version. `curses.z5` goes on as `CURSES.Z5`.
- **A file on the card is 128K at the most.** So a story that is longer goes on in parts, one file each: `DREAM.Z8`,
  then `DREAM.Z8B`, `DREAM.Z8C` and `DREAM.Z8D`, of 128K each but the last. The tools split it on the way in and
  join it on the way out, and `del` of the first part takes the others off too. Each part is an ordinary file, so the
  FILES ROM can bring the parts one by one, and nothing else on the card changes.
- **The ROM checks the parts before the story starts:** that each is there, and as long as it should be. If one is
  not, it names it, rather than play into a story with a hole in it.
- **Only the three Zorks are free to pass on of Infocom's stories,** so only they are in this repository.

## On the simulator page

[`simulator/index.html`](../simulator/index.html) runs the ROM at the machine's own speed.
The +16 toggle chooses Zork's ROM.

- **The list of programs is the stories on the card while Zork's ROM is chosen.** The page
  comes with the three Zorks on its card. Picking one starts it: the page resets the machine
  and presses the story's number for you.
- **"Open a file" takes any story of version 3, 5 or 8, and a `.zblorb`,** from a PC or a phone, and so does
  dropping one on the screen. It goes on the card in parts as the tools put it there, and starts. A file that is not
  such a story is not put on the card, and the line under the screen says plainly why: what version it is, or that it
  is too long, or that it is no story at all. A story with too much dynamic memory goes on, and the ROM says
  `Too big to play here`.
- **Saved games are on the card,** in the list under the screen with the stories. "Save the
  file" brings the picked one to the PC, and "Add a file" puts one back. Between visits the
  browser keeps the card, where it lets a page keep anything: so a game saved today can be
  restored tomorrow.
- **"Format", for Zork's folder, puts the three Zorks back** and takes everything else off:
  other stories and saved games. It asks first, by its own label.
- **On a phone** the keys beside the screen are the six directions, `l`, `i` and `y`. The
  screen stays where it is when the keyboard opens.
- **On claude.ai** a page may save only some kinds of file, so `GAME.SAV` comes out as
  `GAME.SAV.txt`. The page takes it back under either name.

## How long things take

From the model. The card's own time, which a real card adds, is not in these.

**Version 3,** over each game played from its first move to its last:

| | Zork I | Zork II | Zork III |
|---|---|---|---|
| Reset to the first prompt | 1.06 s | 1.10 s | 1.12 s |
| The usual turn, from Enter to the next prompt | 0.050 s | 0.056 s | 0.054 s |
| Nine turns in ten are under | 0.085 s | 0.087 s | 0.086 s |
| The slowest turn | 0.37 s | 0.39 s | 0.36 s |
| Turns | 428 | 363 | 267 |
| The story's instructions | 727,298 | 667,792 | 475,966 |
| Steps of this machine for one, with the card's and the screen's | 259 | 256 | 272 |
| Sectors read from the card | 303 | 224 | 221 |

**Versions 5 and 8,** over the whole of The Dreamhold (438 moves, by its walkthrough) and 200 moves of Jigsaw:

| | The Dreamhold | Jigsaw |
|---|---|---|
| The usual turn | 1.88 s | 0.64 s |
| Nine turns in ten are under | 2.37 s | 1.15 s |
| The slowest turn | 3.70 s | 2.56 s |
| Sectors read from the card | 26,368 | 2,477 |
| Slots for the story's other sectors | 34 | 58 |

The other stories' turns are in [the table above](#stories-that-were-tried).

| | |
|---|---|
| `save`, with its name: a Zork | 1.19 s |
| `save`: The Dreamhold | 2.9 s |
| `restore`: a Zork | 0.42 s |
| `restore`: The Dreamhold | 1.4 s |
| `undo`: The Dreamhold | 0.34 s |
| Zork I's `$verify`, which adds up every byte of the story on the card | 3.15 s |
| A sector of the card | 17 ms to read, with the question after it, and what the card itself takes |

A Zork's turn is over before you have let go of the Enter key. The slowest ones are near the start of a game, when
most of the story is still on the card: a turn that reads 20 sectors spends a third of a second on that alone.

**A turn of a bigger story is the card.** A story's instructions run as fast in version 5 as in 3. But the RAM that
is not dynamic memory holds the rest of the story in slots, and a story that changes 40K has room for only 30 or so:
a turn that wanders over more of the story than that reads it from the card again. Of The Dreamhold's 1.9 seconds a
turn, most is the card. Version 5's UNDO adds a few sectors written a turn.

**Where the steps go,** over the whole of Zork I:

| Of all the steps | |
|---|---|
| 32.6% | The next instruction |
| 15.4% | After an instruction |
| 14.9% | The story on the card |
| 10.6% | Branch |
| 5.6% | Call and return, and the stack |
| 4.1% | The screen |
| 3.5% | The card, as B8Script and BASIC have it (banks/shared/sd.asm) |
| 3.2% | Objects |
| 2.7% | Text |
| 2.0% | read |
| 1.9% | The story's memory |
| 1.8% | Properties |
| 1.7% | The long sums |

The parts are the headings of `zork.asm`.

- **Getting an instruction and its operands is the largest part:** a third. It is 10 steps for each byte of the program,
  and 20 to 50 more to find a variable's value.
- **The card is a sixth,** in two parts of the source. 160 of the 190 steps for each byte are its eight bits, at 20 steps a bit.
- **Text and the screen are cheap.** A game is mostly deciding what to say.

## How it works inside

Five things hold it up, and the top of `zork.asm` says them in short. Here they are at
length, with one instruction and one sentence followed all the way.

### A story of 512K in a machine that sees 64K

Zork I is 86,838 bytes, and The Dreamhold 386,560. The machine's RAM is 64K, and the ROM's own tables and buffers
take 5K of that, and 3.5K more for a story of version 5 or 8: more tables, and room for a deeper stack.

**A story is in two parts.** The first is what it changes as it runs: its variables, its
objects and what they hold, the buffers it reads a line into. That is its **dynamic memory**,
and a story's header says where it ends: after 11,282 bytes in Zork I. The rest never changes:
the code, the text, the dictionary. So the two parts are kept differently.

| | |
|---|---|
| The dynamic memory | Read from the card when the story starts, in whole sectors: 23 of them for Zork I, to RAM from `$1200`. It stays there. `save` writes it to a file, and `restore` reads it back |
| The rest | Read a sector at a time, when an address in it is first wanted, into a **slot**: 512 bytes of the RAM above the dynamic memory. Zork I has 95 slots for its other 147 sectors. The Dreamhold has 34 for its other 675 |

**When every slot is full, one that has not been wanted for a while is used again.** A cell, `HAND`, goes round the slots
like the hand of a clock. Whenever a page of the story is looked up, a byte in the page `USED` notes that. If `HAND` comes to a
slot that is noted, it takes the note away and goes on: a second chance. The first slot with no note is taken. So what the game
keeps coming back to stays, and a whole game of Zork I reads 303 sectors, of a story that is 170. Nothing is written back, since nothing in a slot ever changes.

**Every byte of the story is found through a table.** An address in a story is 17 bits in version 3, and up to 19
in version 8. The ROM keeps it in three cells: `X`, `H` and `L`. Sixteen of the bits are `H` and `L`, and `X` says
which 64K of the story it is in, kept in an odd way: less 1, so `$FF` for an address below 64K, `$00` for the
next 64K, and on to `$06`. That is because `X` is used as the high half of a RAM address. There are tables of 256
bytes, `PTLO` in RAM page `$FF`, and `PTHI` in RAM page `$00` and the pages after it, as many as the story is long,
so `X` and `H` together are the address of one byte in them. That byte is **the RAM page where those 256 bytes of the story
are now**, or 0 if they are still on the card:

```
SETPC:  LDA PCX         ; $FF or $00: the table's page
        LML PCH         ; MAR's low half = H,
        LMH A           ;   and its high half = X: MAR is at the table's byte
        LDA M+          ; the RAM page that this part of the story is in
        JZ  SETPC1      ; 0: it is on the card. Fetch its sector, and come back
        STA PCP
```

**But a program goes on in a straight line,** and only asks the table once in 256 bytes, or when it jumps to another page. `PCP`
keeps the answer, in the register after `PCL`. Then those two registers are an address in RAM, low half first, and the next byte of the program is this:

```
        INC PCL         ; 3 steps. A = PCL now, and MAR is on the register after it, PCP
        JZ  PAGE        ; 2       0: the program goes into its next page. Look that up, and go on below
        LMP             ; 3       MAR's high half = the byte at MAR, which is PCP. Its low half = A, which is PCL
        LDA M+          ; 2       the byte
```

**10 steps,** and those four lines stand wherever a byte is wanted, not in a routine: a call and its way back would be 10 steps more.
In a whole game of Zork I the table is asked 75,000 times for 727,000 instructions. Since PC moves on *before* the byte is read, the three cells
stand on the last byte that was read, and not on the next one. A string that is printed has a pointer of the same kind, `P`: `PL`, `PP`, `PH` and `PX`.

**The dynamic memory needs no table at all.** It is in RAM in one piece, and the story's address and `$1200` are added. The global
variables, the objects and their properties have to be in that part: the Standards Document says so (6.2, 12.1 and 12.4).
Only `loadb`, `loadw`, strings and the dictionary may be anywhere, and those go through the table.

**A sector that is not there** (`FAULT` in the source): the slot that was chosen gives up what it
holds, by putting 0 in that sector's two bytes of the table. A second table, `OWN`, says what
each slot holds, so that this can be done. The sector is read into the slot, its two bytes of
the table get the slot's two RAM pages, and `HAND` moves on. Then the table is asked again, and this time has the answer.
The sector's number on the card is `X` and `H` shifted right by
one, and the file's own number in front: [a file's sectors lie in a row](sd-card.md#how-files-lie-on-the-card),
so nothing has to be looked up. For a story in parts, `X` + 1, halved, says which part, and the
ROM noted each part's file on the card when the story started. **One slot is always passed over:** the one that the program is in, for `PCP` counts on it.

**After each sector the card is asked whether it is still there.** If a card is pulled out in
the middle of a sector, the rest of that sector reads as `$FF`, and nothing in the card's way of
talking says so: there is a checksum, and checking it would cost more than reading. So the ROM
sends one more command, "what are you?", which a card that is gone cannot answer. Then it says
`Card?`, waits for a key, starts the card, and reads the sector again. The tests pull the card
at 24 moments of a Zork and 12 of The Dreamhold to see that.

**A store goes through a page of RAM,** as [in CP/M's ROM](cpm.md#a-store-goes-through-a-page-of-ram):
to store A in the story's memory, MAR needs a RAM page and a low half while A is busy holding
the byte, and MAR's high half can only come from A, from the ROM, or from the RAM byte it
points at. So the RAM page is first put in the page `SCR`, at the place that the low half
names, and `LMH M+` takes it from there. A story only ever stores in its dynamic memory.

### One instruction, from its fetch to the next

`ADD G1F,#180 -> L02`: add 180 to the story's global variable 31, and put the sum in the
routine's local variable 2. It is in the routine of Zork I that runs the clock, at `$5619`,
and it is four bytes: `54 2F B4 03`.

| Byte | |
|---|---|
| `$54` | The instruction. Bit 7 off: it has two operands. Bit 6 on: the first is a variable. Bit 5 off: the second is a number of one byte. The low five bits, `$14`: add |
| `$2F` | Variable 47. The variables are: 0 the stack, 1 to 15 the routine's locals, 16 up the story's globals. So this is global 31 |
| `$B4` | 180 |
| `$03` | Where the sum goes: variable 3, the third local |

That part of the story is in a slot, at RAM page `$3E`: so `PCP` is `$3E`. PC stands on the byte before, `$5618`: `PCL` is `$18`. Global 31 holds `$23AE`. Every
instruction ends by going to `NEXT`, and this is what happens there, from the model. The steps are counted from the start.

| ROM | Line | Steps so far | What it does |
|---|---|---|---|
| `$0020` | `NEXT: INC PCL`, `JZ NEXT2` | 5 | PC moves on to `$19`. It is not 0, so the page stays |
| `$0023` | `LMP`, `LDA M+`, `STA OP` | 12 | MAR = `$3E19`, and A = `$54` |
| `$0026` | `LML A,#>SHAPE`, `DISP` | 18 | MAR = `$0954`, a byte of the table `SHAPE`. `DISP` jumps to the place that the byte there names: the code for a variable and a byte |
| `$0060` | `SH_VB: INC PCL`, `JZ`, `LMP`, `LDA M+` | 28 | The next byte: `$2F` |
| `$0065` | `JZ SHVB3`, `SUB #16`, `JNC SHVB4` | 34 | Not 0, the stack, and not below 16, a local. So it is a global, and A = 31 |
| `$0096` | `CALL GLOBAL` | 60 | Where it is: twice 31, added to where the globals are in RAM. `PL` and `PP` = `$14EE` |
| `$009C` | `LDA PL+`, `LMP`, `LDA M+`, `STA A1H`, and the same for the low byte | 80 | `A1H` and `A1L` = `$23AE` |
| `$00A5` | `JMP OP2B` | 82 | The second operand is a byte |
| `$0076` | `OP2B: INC PCL`, `JZ`, `LMP`, `LDA M+` | 92 | `$B4` |
| `$007B` | `STA A2L+`, `STI #0` | 96 | `A2L` = `$B4`. MAR is on `A2H` then, which gets the 0 |
| `$007E` | `LML OP,#>HANDLER`, `DISP` | 102 | The first byte again, in the other table: what does `$54` do? |
| `$0505` | `H_ADD: LDA A1L`, `ADDS VL`, `LDA A1H`, `ADCS VH`, `JMP STORE` | 114 | `$23AE` + `$00B4` = `$2462`. `VL` and `VH` are other names for `A2L` and `A2H`: the sum is where a result belongs |
| `$044E` | `STORE: INC PCL`, `JZ`, `LMP`, `LDA M+` | 124 | The fourth byte: 3 |
| `$0453` | `JZ PUSHV`, `SUB #16`, `JNC STORE4`, `ADD FB`, `STA T` | 135 | Below 16: a local. `FB` says where this routine's locals start on the story's stack: this one is word 9 |
| `$045C` | `LDA VH`, `LML T,#>STKH`, `STA M+`, and the same for the low byte | 149 | `$24` to `$0C09` and `$62` to `$0B09`: the stack's high bytes are one page of RAM and its low bytes another |
| `$0464` | `NEXTA:` | | The next instruction. A copy of `NEXT` stands right here, so there is no jump |

**149 steps: 20 millionths of a second.** An instruction with a branch, a call or a string is longer, and over a
whole game the average is 259 steps, with the card's time in it.

- **An instruction is found in two jumps by `DISP`.** The first, through the table `SHAPE`, goes by what *operands* it has. That is told by the
  high half of its first byte: 7 shapes for one or two operands, and one more, `SH_N`, for those whose second byte says what follows. An instruction with no operands is done
  there and then. The second jump, through `HANDLER`, goes by what it *does*. Each table is a page of 256 bytes, filled in at power-on, so the
  first byte is all that is needed to look in it. A handler stands at a [place](instruction-set.md#places) that `DISP` can reach.
- **The operands are all in cells before the handler starts,** up to four of them, `A1L` to `A4H`. So a handler is short: `H_ADD` is five lines.
- **A handler ends one of three ways:** `JMP STORE`, with a result for the variable that the
  next byte names. Or `JMP BTRUE` or `BFALSE`, for the instructions that test something: the
  next byte or two say on which answer to jump, and how far. Or `JMP NEXT`.
- **`NEXT` stands in the ROM four times,** behind the busiest pieces. The copies are `TWINS`: the assembler sends each `JMP NEXT` to the one in its own page of the ROM, if there is one, for a
  jump inside a page is a step shorter.
- **`CALL PUTW,NEXT`** is this machine's [call that comes back somewhere else](instruction-set.md#calls):
  the last thing a handler does costs no jump.
- **A routine's call** puts three things on the story's stack: the PC to come back to, the frame
  that was, and the new routine's locals. The stack is 256 words, as two pages of RAM, one for the
  low bytes and one for the high: so a word is found by one cell, with no doubling. Zork is
  114 words deep at its deepest.

**The 16 registers** are cells that an instruction names in one byte and reaches a step sooner. These are in them:

| | | |
|---|---|---|
| 0 to 5 | `A1L` to `A3H` | The first three operands, low half first. The second is also the result, `VL` and `VH`. The third is a multiplication's sum, or what is left of a division. While a string is printed, the first is the two bytes that are being taken apart. While a word is looked up, the first two are the word |
| 6 | `SDS` | A byte from the card, as its bits come in |
| 7 | `TY` | What kinds the operands are, two bits each, moving left. And it counts |
| 8, 9 | `PL`, `PP` | An address in RAM |
| 10, 11 | `PCL`, `PCP` | The story's PC, as an address in RAM |
| 12 | `SP` | The story's stack |
| 13 | `OP` | The instruction's first byte |
| 14 | `T` | A byte to hand |
| 15 | `BH` | The page that a sector goes to |

### One sentence, from its packed form to the screen

> You are standing in an open field west of a white house, with a boarded front door.

That is 83 characters, and in Zork I it is 48 bytes, at `$9D06`:

```
0441 3B19 1A69 3A6C 0037 0F54 5553 016E 2A29 0054 0546 038D
3B2A 01B4 6B0A 0461 34C0 1E86 5D2A 240B 5E93 6409 5297 9645
```

**Two bytes hold three characters of five bits,** and the top bit says that the string ends
there: only the last pair, `9645`, has it. The first pair, `0441`, is `0 00001 00010 00001`:
the characters 1, 2 and 1.

**A character is a number from 0 to 31,** and means:

| | |
|---|---|
| 0 | A space |
| 1, 2, 3 | An abbreviation. The next character says which of 32, so there are 96 |
| 4, 5 | The next character is from the second alphabet, the capitals, or from the third, the digits and marks |
| 6 to 31 | A letter: `a` is 6 and `z` is 31 |

So the sentence starts 1 2, 1 14, and then 24 25 6 19 9 14 19 12 0:

| Characters | | |
|---|---|---|
| 1, 2 | Abbreviation 2 | `You ` |
| 1, 14 | Abbreviation 14 | `are ` |
| 24 25 6 19 9 14 19 12 | Letters | `standing` |
| 0 | | a space |
| 1, 23 | Abbreviation 23 | `in ` |
| 3, 26 | Abbreviation 90 | `an ` |
| 20 21 10 19 0 11 14 10 17 9 0 | | `open field ` |
| 2, 20 | Abbreviation 52 | `west ` |
| 1, 10 | Abbreviation 10 | `of ` |
| 6 0 28 13 14 25 10 0 13 20 26 24 10 | | `a white house` |
| 1, 3 | Abbreviation 3 | `, ` |
| 1, 13 | Abbreviation 13 | `with ` |
| 6 0 7 20 6 23 9 10 9 0 11 23 20 19 25 0 9 20 20 23 | | `a boarded front door` |
| 5, 18 | The third alphabet's 18 | `.` |
| 5 | | Nothing: it fills the last pair |

**An abbreviation is a string of its own.** The story has a table of 96 addresses, at `$01F0`
in Zork I. Abbreviation 2 is its third entry: `$0024`, which is half of where the string is.
At `$0048` are `13D4 E805`: the characters 4 30 20 26 0 5, which are "the next is a capital",
`Y`, `o`, `u`, a space, and one to fill. The story's own tools chose the 96 strings that save
most. Eight of them are in this sentence.

**In the ROM** (`PRINTZ`): two bytes are read into the registers `WH` and `WL`, and each of the three characters is taken out by a few lines
of its own. The first is in bits 6 to 2 of `WH`: two shifts to the right. The third is the low five bits of `WL`. The second lies across the two: its
high two bits are at the bottom of `WH`, and its low three at the top of `WL`, and go round through the carry to the bottom:

```
        LDA WL
        ADD A           ; the top bit goes into the carry,
        ADC A           ;   and in again at the bottom, as the next one comes out
        ADC A
        ADC A
        AND #7
```

A letter is its number and `'a'` less 6. A character of the third alphabet is looked up in a
table of 26 bytes in RAM, and its first two are not characters: 6 means that the next two
characters are the halves of an ASCII code, for the few marks that no alphabet has, and 7 is
a new line. For an abbreviation, `PRINTZ` keeps where it has got to in six cells, prints the
abbreviation's string by the same loop, and takes the six cells back. An abbreviation cannot
have one inside it, so that is deep enough.

**From there to the screen** (`OUTC`): a character does not go out at once. It waits in a
buffer, `WBUF`, with the rest of its word. When a space comes, or a new line, the word is
looked at: if it fits on what is left of the line it is sent, and if not a new line is sent
first, and the word goes without the space in front of it. A hyphen ends a word as well, so
`mother-of-pearl` can break after either hyphen. That is how Frotz breaks lines, to the
character, and the tests hold the two against each other for that reason.

`You are standing in an open field west of a white house, with a boarded front` is 78
characters. ` door.` would make 84, and the screen is 80 wide. So `door.` starts the next line.

**The other way round** is a typed line (`H_SREAD`). `open mailbox` is split at its spaces,
and at the marks that the story's dictionary says split words: a comma, a full stop, a quote.
Each word is packed as the story's text is: six characters at the most, so `mailbox` is
`mailbo`, into four bytes (nine characters into six, in versions 5 and 8). The dictionary is a list of such
bytes, each entry with a few more that are the story's own business, in order: 684 entries in Zork I, and 2,000 and
more in a big story of version 5. So it is **looked up by halves,** as Frotz does: the entry in the middle says
whether the word is in the first half or the second, and so on, and 684 entries take 10 looks. Each look reads one
entry, so a big story's dictionary, which is on the card like the rest, is not read whole for every word. A story may
also give a dictionary of its own that is not in order, and that one is read through from its start. Where it was found, how long the word was and where it started go into a
buffer of the story's, and the story takes it from there. It is the story, not the ROM, that
knows what `open` means.

### What versions 5 and 8 add

Versions 5 and 8 are the same machine as version 3 with more of everything: a story up to 512K, 255 objects become
65,535, 32 attributes become 48, a routine may be given seven values, and there are some 30 more instructions. Version
8 is version 5 with its addresses counted in eights, so that a story may be twice as long. What it took:

- **A routine's call keeps more.** The two words that a call puts on the stack also say how many values it was given
  (a routine may ask), whether its result is wanted, and which 64K of the story to come back to.
- **The stack is longer than its two pages.** A story of version 5 can go many hundreds of words deep. The two pages
  hold the newest 256 words, as in version 3. When a call is made high in them, the oldest 128 are first copied out
  to a spill of six pages in RAM, and the rest move down, and they are copied back when a return needs them. So a push
  costs nothing more, a call only a look at how high it is, and only a deep story pays for the copying. That is 1,024
  words in all: past them, the ROM says `Stack full` and stops.
  `catch` and `throw` let a story jump back out of routines it is in.
- **The screen has two windows.** The lower one scrolls, as version 3's whole screen does. The upper one is the top
  rows, as many as the story asks for, and the story puts its cursor where it wants: that is how a story draws its
  own status line, or a map. The terminal's scrolling region keeps the upper one still. Bold, reverse and italic
  (underlined here) are the terminal's own.
- **Text can go into a table** in the story's memory instead of the screen (`output_stream 3`), which a story uses to
  measure or centre a line. Up to 16 tables nest.
- **A story may bring its own alphabets,** and its own letters with accents: the ROM prints each as the nearest plain
  letters, `é` as `e` and `ß` as `ss`, and says which it can type.
- **UNDO** keeps one move back, on the card: [UNDO](#undo).
- **The header says what this machine is:** a screen of 80 by 24, bold and italic, a fixed font, and no colours,
  pictures, sounds or timer, as the Standard asks. A story reads that and does without them.
- **A long story is in parts on the card,** each its own file, and `FAULT` finds the part from the address.

All of it is in the same ROM as version 3, and version 3 pays nothing for it: the three Zorks run 1.5% faster than
they did before versions 5 and 8 were added, for the dictionary is looked up by halves in every version.

## Memory

| From | Bytes | |
|---|---|---|
| `$0000` | 256 | `PTHI`: where each 256 bytes of the story from `$10000` to `$1FFFF` are in RAM, or 0 |
| `$0100` | 1,536 | The same for each 64K after that, up to `$7FFFF`: as many of these pages as the story needs. Not used in version 3 |
| `$0700` | 256 | `SCR`: the page that stores go through |
| `$0800` | 256 | `OWN`: what each slot holds. At the pages of the dynamic memory: whether a store has changed it since the last `save_undo` |
| `$0900` | 256 | `SHAPE`: for each first byte of an instruction, where its operands are read |
| `$0A00` | 256 | `HANDLER`: for each first byte, where the instruction is done |
| `$0B00` | 512 | The story's stack: its newest 256 words. Their low bytes, and then their high bytes |
| `$0D00` | 256 | The line that was typed. In versions 5 and 8 its end holds the second alphabet |
| `$0E00` | 256 | A sector of the card's directory: the half of it that is used |
| `$0F00` | 256 | `USED`: which pages were looked up lately. The other half of a directory's sector lands here too, and does no harm: a wrong note only means that a slot is kept a little longer, or not |
| `$1000` | 256 | The ROM's messages |
| `$1100` | 256 | A word that waits to be printed. After it: the attributes' bits, the alphabets, and cells for versions 5 and 8 |
| `$1200` | 60,416 | The story's dynamic memory, and after it the slots: 512 bytes each, up to `$FDFF` in version 3 and `$F5FF` in versions 5 and 8. Zork I: 11,776 and 95 slots. The Dreamhold: 40,960 and 34 |
| `$F600` | 512 | Versions 5 and 8: the table of the letters with accents, made when the story starts |
| `$F800` | 1,536 | Versions 5 and 8: the stack's spill, 768 words |
| `$FE00` | 240 | The ROM's cells, the 16 registers first |
| `$FEF8` | 8 | The UART |
| `$FF00` | 256 | `PTLO`: the same as `PTHI`, for the story below `$10000` |

**How much dynamic memory a story may have** is what is left when 16 slots stay free: 52,224 bytes in version 3, and
50,176 in versions 5 and 8, which have the two tables above as well. A story with more would leave so few slots that
every turn read the card over and over. The number is one constant, `MINSLOT`, in `zork.asm`.

**The ways back from the ROM's routines share pairs of cells.** The assembler works out which routines are never under
way at the same time. A few have a pair of their own: when a card fails in the middle of a fetch, the ROM goes to
`CARDGONE` by an address that it stored itself, and the assembler cannot follow that.

## Sizes

By the headings of `zork.asm`, from the listing:

| Bytes | |
|---|---|
| 909 | The next instruction |
| 408 | After an instruction |
| 472 | Branch |
| 322 | Call and return, and the stack |
| 549 | Objects |
| 323 | Properties |
| 317 | The long sums |
| 498 | Text |
| 176 | The story's memory |
| 569 | The story on the card |
| 723 | The screen |
| 919 | read |
| 198 | save, restore, restart, verify, quit |
| 4,898 | Versions 5 and 8: their calls and returns, the stack's spill, the windows, styles, streams, tables, Unicode, and their other instructions |
| 778 | Power on |
| 1,019 | Filling the tables that an instruction's first byte leads by, `SHAPE` and `HANDLER`, for each version |
| 464 | save and restore, of a game and of UNDO |
| 195 | The alphabets |
| 451 | The card, as B8Script and BASIC have it (banks/shared/sd.asm) |
| 3 | The jump at address 0 |
| 1,327 | Not used: what is left before a place that `DISP` can reach |
| **15,540** | 844 of the ROM's 16,384 are free |

**Every instruction of versions 3, 5 and 8 is there,** with `[MORE]`, the status line, the list of stories, saved
games by name, and UNDO.

**What the bytes were spent on:**

- **The operands' code, 909 bytes.** It is one page and more of lines that look alike: a byte, a variable on the stack, a local or a global, for each of the
  operands, written out where they are used. One routine for all of them would be much shorter, and every operand would pay for a call and for asking where it goes.
- **The two tables of 256,** which are 1,019 bytes of code that fills them at power-on, and again for a story of
  version 5 or 8. With 96 bytes of table instead, an instruction's first byte would have to be taken apart first.
- **Pieces stand where the jumps to them are short,** and that leaves bytes unused before the next place: 1,327 of them.
  `DISP` reaches only the first 8K, so every handler is there, and what is not a handler stands above it.
- **Reading a sector with the eight bits of a byte written out,** as CP/M's ROM does it.

## What was left out

| | |
|---|---|
| Versions 1, 2, 4, 6 and 7 | `Not a story`. Version 4 is version 5 with older calls, screen and header, different in many small places, and few stories are version 4: Infocom's four, none of them free to pass on |
| A timer | The machine has none. The header tells the story so, and `read` and `read_char` wait for the key as long as it takes |
| Colours, pictures, a mouse, menus | The header says there are none, and a story does without them. `set_colour` does nothing |
| Font 3, the picture font | `set_font 3` answers 0: not here. Fonts 1 and 4 are the terminal's |
| Sounds | `sound_effect` 1 and 2 are the terminal's beep. The others are silent |
| More than one move of UNDO | One, as the Standard asks. Praxix tests many, and says that the test is not asked for |
| A transcript, and commands from a file | Output streams 2 and 4, and `input_stream`, are taken and do nothing |
| Saving part of the memory to a file that the story names | `save` and `restore` with a table answer 0: not done |
| Saved games in other interpreters' form | A saved game is this ROM's own: the stack and the dynamic memory, as they are |
| More than 22 stories in the list | The rest are on the card and not shown |
| A check of the story when it starts | A story's own `verify` adds it up, when the story asks. Zork's command for that is `$verify` |
| A division by 0 | A story must not. Here the answer is nonsense, and nothing stops |
| Objects, properties and globals outside the dynamic memory | The Standards Document does not allow it, and neither does this ROM: it would read something else. The same goes for a store outside it |
| Object 0 | A story must not ask about it. Here it reads what is before the first object. None of the stories tried does it; `strictz`, a test of what interpreters do with what is not allowed, does, and gets nonsense where Frotz warns |
| Text past the upper window's right edge | Lost: the upper window does not wrap |
| A word longer than the screen is wide | It is broken after 80 characters |
| Letters with accents in version 3 | The codes from 155 up go to the terminal as they are. Infocom's version 3 stories are in English. In versions 5 and 8 they print as the nearest plain letters |
| Flags 2 over a restore or an UNDO | Two bits of the story's header that say whether a transcript is on and whether the letters must be all one width. The Standard has them stay as they were. In versions 5 and 8 they do over a restart; over a restore or an UNDO they come back as they were saved. In version 3 they come from the card with the rest. No story tried changes either, and there is no transcript to turn on |
| `random 0` | A story may ask for the random numbers to be random again. Here that lets the keys stir them again, but does not stir them itself |
| A claim to keep to the Standard | A story can ask which revision of the Standards Document its interpreter keeps to. In version 3 this ROM says none. In versions 5 and 8 it says 1.0, so that a story does not warn of it; the lines above are what it lacks of 1.0 |

**The random numbers** are a 16-bit generator (an xorshift: 7, 9, 8), stirred by how long the
machine waits for each key. A story may ask for the same ones again, and gets them.

## Writing a story of your own

A story is a file that a compiler makes, and there are three ways to one today.

- **Inform 6** ([github.com/DavidKinder/Inform6](https://github.com/DavidKinder/Inform6)) compiles
  for any version: `inform -v5 STORY.INF STORY.Z5`, or `-v8` for a long one, or `-v3`. With the Inform library it
  gives a story its parser, its verbs and its world, and that is how nearly every story since 1995 was made. The
  stories that test this ROM, [`banks/games/zork/stories/test/TEST.INF`](../banks/games/zork/stories/test/TEST.INF) (version 3) and
  [`banks/games/zork/stories/test/ALPHA.INF`](../banks/games/zork/stories/test/ALPHA.INF) (version 5, with alphabets of its own), are written in it with no
  library: each is a short example of the language.
- **PunyInform** is a library for Inform 6 that was made for version 3 and 5, and for 8-bit machines. It has not been
  tried here.
- **ZILF** ([zilf.io](https://zilf.io)) compiles ZIL, the language Infocom wrote its own stories
  in. Zork's source, in the `historicalsource` repositories on GitHub that our story files
  came from, is ZIL, and ZILF is said to compile it. It has not been tried here.

Keep the dynamic memory under 50,176 bytes (52,224 for version 3), and well under for quick turns. Then it goes on
the card like any other: `python3 tools/zstories.py info STORY.Z5` says whether it fits.

## Building it

```
tools/build_roms.sh                             banks/games/zork/zork.asm to banks/games/zork/zork.bin and banks/games/zork/zork.lst, and into banks/shared/flash.bin
python3 tools/card.py make CARD.IMG banks/games/zork/stories        a card with the three stories
```

| File | |
|---|---|
| [`zork.asm`](../banks/games/zork/zork.asm) | The ROM's source: start-up, the story's memory, the instructions by kind, text, the screen, a typed line, saving, and versions 5 and 8 |
| `sd.asm` | The card's routines, which this ROM takes in as B8Script's and BASIC's do |
| [`banks/games/zork/stories/`](../banks/games/zork/stories) | The three stories, their licence, and where each came from. In `moves/`, a list of moves that wins each. In `test/`, the test stories, in source and as built, with their licences |
| `tools/zork_bench.c`, `tools/test_zork.py` | The tests |
| `tools/zstories.py` | What a story file is, and whether it fits |

## Testing it

```
python3 tools/test_zork.py              all of it: a minute, on four processors
python3 tools/test_zork.py zork1 save   some of it: the names are at the end of the file
python3 tools/test_zork.py dreamhold    The Dreamhold, the whole game: some minutes
python3 tools/test_zork.py speed where bytes    the numbers on this page
python3 tools/test_simulator.py         the page's machine against the model, with Zork too (needs node, and a clone of B8Script)
```

**Is the Z-machine right?** Three things are held against each other.

1. **The ROM, in the model.**
2. **A reference Z-machine** in plain C, in `tools/zork_bench.c`, written from the Z-Machine
   Standards Document 1.1 and knowing nothing of the ROM. Each time the ROM is about to fetch a
   story instruction, the reference does the one that the ROM has just done, and then the two
   must agree: the story's PC, the stack with every frame on it, the random numbers, and all of
   the story's dynamic memory, byte for byte. So every instruction of every test is checked,
   and the first one that goes wrong is named.
3. **Frotz,** the interpreter that most people play these stories with. The text that the ROM
   sent to the terminal must be the text that Frotz prints for the same keys, to the character,
   line breaks and all. Frotz is fetched, and given this ROM's random numbers so that a game
   goes the same way in both: that is the one change made to it. The reference alone was held
   against Frotz first, over the three games and the test stories.

"To the character" has a few edges, which are how Frotz's plainest screen prints: spaces at the
end of a line are not compared, two empty lines are compared as one, the echo of what was
typed is taken out of the ROM's text, and so is an empty line that comes first thing after a
typed line. In versions 5 and 8 only the lower window's text is compared, since Frotz's plainest screen does not keep
the upper one. `tools/test_zork.py` says why for each.

| Test | |
|---|---|
| `zork1`, `zork2`, `zork3` | Each game from its first move to its last, by the lists in `banks/games/zork/stories/moves/`: 350 points of 350, 400 of 400, and 7 of 7. 727,298, 667,792 and 475,966 instructions that agree with the reference. 41,119, 53,928 and 45,957 characters that are Frotz's, and every status line |
| `dreamhold` | The Dreamhold (version 8), the whole game by its walkthrough: 438 moves, 7,526,648 instructions that agree with the reference, and 127,055 characters that are Frotz's. Run by name only: it takes some minutes |
| `instructions` | `banks/games/zork/stories/test/TEST.Z3` does every instruction of version 3 with numbers of every sign, the stack named as a variable, calls with too few values and too many, every attribute, properties of every length, lines that just fit the screen and lines that just do not, and typed lines of every kind |
| `czech` | CZECH 0.8, the Z-machine's own test story, built for version 3: 368 tests, of which 349 test themselves and none fails, and 19 that print, whose text is what CZECH's own file says it should be, and what Frotz prints |
| `czech5` | CZECH built for versions 5 and 8: 425 tests each, 406 that test themselves, none fails, and the text is Frotz's and CZECH's own |
| `praxix` | Praxix, a test story for version 5: its 16 groups of tests, all of which pass but many moves of UNDO, which it says is not asked for. 9,963 characters that are Frotz's |
| `etude` | TerpEtude, a test of the screen, the keys and the text for version 5: tests 1, 2, 5 to 9 and 13, each Frotz's text. 3 and 4 show what each interpreter says of itself, 10 and 11 are timed input, 12 and 14 differ only in how a dumb screen shows a line |
| `alpha` | `banks/games/zork/stories/test/ALPHA.Z5`, a story of our own with alphabets of its own: its text is Frotz's, and it knows the words typed in them |
| `keys`, `more` | Backspace, Delete, Ctrl-C, a line that is too long. `[MORE]` after each 22 lines |
| `save` | Zork I saved at 10 places and restored at 5, against Frotz. A file that is not there. The power off and on, and the reset button, each with a restore after it |
| `save5` | The Dreamhold saved, the power off, and restored: it says the same of itself after. UNDO takes back one move, a second says that it can't, and so does one after the power has been off |
| `restart` | Zork I started again in the middle, twice. The test story restored to a deeper stack and back |
| `verify` | A story with a wrong checksum, and one with one wrong byte. A story of 131,070 bytes, the most there can be in version 3, read to its last sector |
| `cards` | No card. A card that is not ours, which is not written to. No story. A text and an empty file named as stories. A list of four, and of twelve |
| `cards5` | The Dreamhold with a part not on the card, a part cut short, the last part cut short, and too much dynamic memory, and a story of version 6: each says so at once |
| `pulled` | The card pulled out at 24 moments of 70 moves, with memory made small so that it is read all the time: `Card?`, and the same game afterwards. Saving with the card out, with one that will not be written, and with a full one |
| `pulled5` | The card pulled out at 12 moments of 30 moves of The Dreamhold: `No card` before it starts, `Card?` after, and the same game afterwards. Two of the moments come while `UNDO.UND` is written: that move is not kept, as with the card out, and the text is the same |
| `small` | The ROM built with room for 9 slots in place of 95, so that sectors are thrown out all the time: Zork I to its end, with the same text. 14,254 sectors read in place of 303, and the usual turn 0.52 s |
| `time` | A story that keeps the time: its status line |
| `others` | B8Script's, BASIC's and Lisp's ROMs with a story on the card: [what they make of it](sd-card.md#a-length-of-three-bytes). A ROM that has not been built is left out, and the test says so |

Stories that are not free to pass on are fetched from the IF Archive the first time, checked by their SHA-256, and
kept out of the repository: [`banks/games/zork/stories/README.md`](../banks/games/zork/stories/README.md#stories-the-tests-fetch) lists them.

**What no test could find** is a fault that the ROM and the reference share, since one author
wrote both. So the reference was read against the Standards Document 1.1, section by section. For version 3 a
second reader did it, and found one such fault: an object with a name of no words printed as rubbish, in both. It is
mended in both, and tested against Frotz. For versions 5 and 8 the reading found that a restore and an UNDO must keep
Flags 2 as it was, and the reference does: the ROM does not, and it is listed [above](#what-was-left-out).
Beyond the reference, the ROM's text for versions 5 and 8 is held against Frotz over CZECH, Praxix, TerpEtude and The
Dreamhold, and TerpEtude's and `strictz`'s other tests were looked at by hand.

## What was not tested

- **A real card, and the board.** As for the other ROMs:
  [`sd-card.md`](sd-card.md#untested-and-what-to-check-first-on-the-bench) lists what to check first.
  A sector is read here at 369 kHz, as in CP/M's ROM, and the card is asked command 58 after each.
- **From the fuses.** The ROM ran in the model. `tools/compare.py` proves the
  model against the fuses with ROMs of random bytes, which covers every instruction this ROM uses.
- **Whole games of the other stories.** The stories in [the table](#stories-that-were-tried) were played for 15
  commands each. Only the three Zorks and The Dreamhold were played to their ends on the ROM; Jigsaw went 1,394
  moves in lockstep with the reference, but its list of moves is not in the tests.
- **A card that fails only now and then.** The tests have one that is pulled out, one that
  will not be written, and one that is full.
- **A terminal other than the page's.** The status line and the upper window need a terminal that keeps lines at its
  top while the rest scrolls: a VT100's scrolling region. Most terminal programs have it.
- **Two cards.** If the card that comes back after `Card?` is another card, the story reads
  that card's sectors as its own.
