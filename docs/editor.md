# EDIT: a text editor for the whole screen, in ROM bank 26

It opens a file from the SD card, shows it, and saves it again. It is for the programs of B8Script, both BASICs and Lisp, and just as good for a letter. Set the ROM bank switches to 26 (+16, +8 and +2 on, the others off) and press reset. A list of files comes: choose one with the arrows, and press Enter. **Tab goes to the next [folder](sd-card.md#the-folders).**

| Key | |
|---|---|
| Arrows, Home, End, PgUp, PgDn | Move. Home and End are the line's |
| **Ctrl-T**, **Ctrl-B** | To the top of the text, to the bottom |
| Enter, Backspace, Delete, Tab | As anywhere |
| **Ctrl-S** | Save. A new text is asked for its name first |
| **Ctrl-A** | Save as: under another name |
| **Ctrl-O** | Open another, or a new text. If this one is not saved, it asks first |
| **Ctrl-F** | Find: type it, and Enter. Ctrl-F twice finds the next one. Capitals or not is the same |
| **Ctrl-X**, **Ctrl-C** | Cut this line, or copy it. Several, if you press it again |
| **Ctrl-V** | Put in what was cut or copied, above this line |
| **Ctrl-Z** | Take back the last change. Ctrl-Z again: do it after all |
| Esc | Out of a question, or out of the list |
| Ctrl-L | Draw the screen anew |

- **The bottom line** says the file's name, if it is saved, and where you are. A message stands there until the next key.
- **To run a program,** save it with its language's ending: `GAME.B8S`, `GAME.BAS`, `GAME.LSP`. It goes in that language's folder by itself. A name with any other ending stays in the folder where the text came from, or that the list showed when you began it. Then set the switches to that language, and load `GAME`. What you type of a name becomes capitals, because [the file manager](files.md) knows no others.
- **RESET loses nothing.** Press it by mistake, or go to the file manager and come back: a text that was not saved is there again. The language ROMs use the same RAM, so save before you go to one of those. Switching off loses it, of course.
- **A text may be 50,176 bytes long.** A longer file is refused, with its size. It is never cut off.
- **A line longer than 79** goes on in the next row, with a dark `\` at the edge. Only the screen shows it so: nothing is put into the text.
- **On a bracket,** the one that belongs to it is shown dark. If it is not on the screen, the bottom line says in which line it is.
- **On the simulator page** the browser keeps some keys for itself. Alt with a letter is Ctrl there too: Alt-V puts a line in, and Alt-T goes to the top. Ctrl-V pastes what your computer holds.

**The editor changes nothing that you did not.** No line end is made another, no tab becomes spaces, and nothing is added at the end. A new line ends as the line above it does. A byte that is no letter is shown dark: 1 as `A`, 2 as `B`, those from 127 to 159 as `?`.

## How it works

[`edit.asm`](../banks/workshop/editor/edit.asm) says it all, with the reasons. These are the ideas.

### The text has a gap in it

If the text lay in RAM in one piece, a letter typed at its start would push 50,000 others one place up. So it lies in two pieces, with all the free room between them, and that gap is always where the cursor is:

```
BUF                    GS                      GE                    END
| before the cursor     | the gap: free         | after the cursor     |
```

Take `CAT`, with the cursor on the `T`:

| | In RAM |
|---|---|
| At first | `CA` ........ `T` |
| Type `R`: store it where the gap starts, and GS moves up by one | `CAR` ....... `T` |
| Backspace: GS moves down by one. The `R` is in the gap, and so it is gone | `CA` ........ `T` |
| Arrow left: the `A` is carried over the gap | `C` ........ `AT` |

So a letter costs the same at the start of 50,000 bytes and at their end. What costs is a jump: all that lies between is carried over, 37 steps for each byte.

### The screen is drawn by comparing

RAM has a copy of what the terminal shows. To draw is to work out each row as it should be, hold it against the copy, and send only what is different. No key has to know what it changes on the screen, so nothing can be forgotten. A key that is waiting always goes first: drawing stops at that row, and the next time puts the rest right.

If a row that belongs here stands one row further down already, the terminal is told to take this row out, and it moves up all that is below. A new line is the other way round. So scrolling by a line sends one row, not 23.

### It only says what both terminals know

A terminal board that many use is Picoterm. Its source was read for this ([RC2014Z80/picoterm](https://github.com/RC2014Z80/picoterm), the commit `affa16a` of 20 January 2024), and the page's is in this repository. They differ, and the editor stays with what they share:

| | Picoterm, 80 columns | The page |
|---|---|---|
| `ESC [ row ; column H`, `K`, `2J`, `7m`, `0m` | Yes | Yes |
| `ESC [ L` and `ESC [ M`: a row put in, a row taken out | Yes | Yes |
| `ESC [ r`: move only a part of the screen | **No** | Yes |
| `ESC M`, `ESC E` | **They do not do what they should** | Yes |
| Rows | 30. The editor uses 24 | 24 |
| After column 80 | The next row, at once | It waits for the next letter |
| Minds RTS, "stop sending" | **No** | Yes |
| Home, End, PgUp, PgDn, Delete | `ESC [ 1~ 4~ 5~ 6~ 3~` | It sends nothing for the first four in other ROM banks. For this one it sends the same as Picoterm |

After column 80 nobody can be sure where the cursor is, so the editor always says where it goes next.

### Escape, or an arrow?

An arrow comes as three bytes, and the first of them is Escape. What tells them apart is time. The bytes of an arrow follow each other in 87 millionths of a second, and through USB in a few thousandths. So after an Escape the editor waits 50 thousandths of a second for another byte. None came: it was the key.

### No key is lost

Picoterm does not stop when it is told to, so the editor has to keep up. The UART holds 16 keys, and that is 1.4 thousandths of a second. RAM has a ring that holds 255 more, and every loop that can take long looks for keys and puts them there: drawing, jumping, finding, and the card's routines too. In [`sd.asm`](../banks/shared/sd.asm) that is one `CALL POLL`, which only this ROM turns on (`--set SDKEYS`). The longest time without a look is measured in every test, and must stay under those 1.4.

### Saving

1. The text is written to a free place on the card.
2. When all of it is there, it gets its name.
3. Then the older file of that name goes.

Pull the card out at any moment, and the old file is there or the new one, and whole. Between 2 and 3 both are. If the folder has 255 files there is no free place. Then it says so and asks, because writing over the old file is not safe.

### After a RESET

One page of RAM says where the gap is, what the file is called, and if it is saved. Two sums are kept over the text, of all its bytes and of all its bytes XOR `$55`, and every letter that comes or goes is put on them or taken off. After a RESET the text is added up again. It is offered only if a mark of eight letters is there, the gap is in a possible place, and both sums are right. So junk is not taken for a text, nor what another ROM left.

RESET can come between any two steps, in the middle of a jump too. So the place of the gap is written down twice, and one byte says which of the two holds. It changes by one store, when the other is complete.

### Taking back

Any change is this: at one place, some bytes went out and others came in. Those that came are in the text, and those that went are kept, up to 4,096. Taking back does the same the other way round, and that is a change too: so Ctrl-Z again brings it back. Typing on makes the same change bigger, up to an Enter.

## Sizes

9,498 bytes of 16,384.

| | Bytes |
|---|---|
| Power-on, all the texts, and what comes back after a RESET | 1,188 |
| What each key does | 863 |
| Changing the text, and moving the gap | 829 |
| Laying out a row, and rows up and down | 590 |
| Ctrl-Z | 463 |
| Cut, copy and put in | 415 |
| Find | 295 |
| Brackets | 289 |
| Drawing | 1,284 |
| The bottom line, and what is typed there | 708 |
| Keys coming in | 349 |
| The list, opening, saving, and what can go wrong | 1,439 |
| The card: `sd.asm` | 446 |

**RAM:** 50,686 bytes for the text and its gap, which never closes below 510. 4K for what was cut and 4K for what Ctrl-Z can bring back. The rest is the screen's copy, the ring of keys, a sector and small things.

## Speed

On the fast model, so by the count of its steps at 7.3728 MHz. No board has done it yet.

| | The text | With the screen |
|---|---|---|
| A letter at the end of a line | 0.1 ms | 21 ms |
| A letter in the middle of a line | 0.1 ms | 30 ms |
| An arrow | 0.1 ms | 20 ms |
| Enter in the middle of the screen | 0.1 ms | 28 ms |
| Down at the bottom of the screen | 1.4 ms | 33 ms |
| PgDn | 41 ms | 61 ms |
| From the top of 50,000 bytes to the end | 246 ms | 300 ms |
| To find a word at the end of 50,000 bytes | 532 ms | 592 ms |

"With the screen" is until the last byte has gone out. The row itself is there earlier, and the bottom line comes after it. Saving 50,000 bytes takes 3.6 seconds, and opening them 4.1, on a card that needs as long as the model's does.

Pasting keeps up with the line: 48,475 characters took 4.3 seconds, and the line alone needs 4.2.

## Tests

`python3 tools/test_editor.py` types at the ROM on the fast model, and holds it against a second editor in Python that keeps its text in one piece and works out the whole screen from the start each time. Two terminals, one that does as Picoterm does and one as the page, take what it sends.

| Part | |
|---|---|
| `keys` | Random keys, `--keys` of them, and after each few: is the text the same, and does each screen show what drawing it all afresh would give? |
| `edges` | An empty file, no line end at the end, lines of 79 to 1,000 characters, tabs, LF alone, bytes from `$80` up, a full buffer |
| `paste` | 50K at the line's full speed, with a terminal that minds RTS and one that does not. Typing while a file is saved and opened |
| `files` | 13 sizes, lists of up to 255 files, no card, a full card, a file that is too big |
| `pull` | The card pulled out at 472 moments of saves and opens |
| `reset` | RESET at 1,000 moments, 300 kinds of junk, 150 texts with one byte wrong, and other ROMs run in between |
| `others` | What is saved here loads in B8Script, both BASICs and Lisp, and what they save opens here |
| `times` | The table above |

`node tools/test_page.js --edit` does it in a browser, and on a phone upright and sideways.

**Not tested:** a real board, a real card, a real keyboard, and Picoterm itself. "As Picoterm does" is from reading its source.
