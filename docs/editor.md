# EDIT: a text editor for the whole screen, in ROM bank 26

It opens a file from the SD card, shows it, and saves it again. It is for the programs of B8Script, BASIC and Lisp, and just as good for a letter. Set the ROM bank switches to 26 (+16, +8 and +2 on, the others off) and press reset. A list of files comes: choose one with the arrows, and press Enter. **Tab shows all [folders](sd-card.md#the-folders),** each with its letter.

## The menus

**Press Esc.** They are [the same in all our programs](keys.md). A row of names comes at the top, and under one of them its lines, each with the key that does the same:

```
 File  Edit  Search  Code  Keys
      +----------------------------+
      | U Undo                  ^Z |
      | R Redo                  ^Y |
      | X Cut                   ^X |
      | C Copy                  ^C |
      | V Paste                 ^V |
      | K Mark                  ^K |
      | A Mark all                 |
      +----------------------------+
```

(On the screen the box is a dark one, without these lines.) Type the letter of a menu, and then the letter of a line: `Esc`, `E`, `X` cuts. Or go with the arrows, and press Enter. Esc again closes it. `^X` means Ctrl-X, and that does the same without the menu. So the menus teach the keys, and nobody has to learn them.

| File | Edit | Search | Code | Keys |
|---|---|---|---|---|
| New text | Undo `^Z` | Find `^F` | Indent | Record or stop |
| Open `^O` | Redo `^Y` | Replace `^R` | Less indent | Play `^P` |
| Save `^S` | Cut `^X` | Go to line `^G` | Put before each line | Many times |
| Save as `^A` | Copy `^C` | Other bracket `^E` | Take that away again | |
| Put a file in here | Paste `^V` | Top `^T` | CAPITALS | |
| Save the block | Mark `^K` | Bottom `^B` | small letters | |
| | Mark all | | Keep the indent | |

| Key | |
|---|---|
| Arrows, Home, End, PgUp, PgDn | Move. Home and End are the line's |
| Enter, Backspace, Delete, Tab | As anywhere |
| **Esc** | The menus. And out of a question, or out of the list |
| **Ctrl-S**, **Ctrl-A** | Save. Save as: under another name. A new text is asked for its name first |
| **Ctrl-O** | Open another, or a new text. If this one is not saved, it asks first |
| **Ctrl-Z**, **Ctrl-Y** | Undo and redo, many steps |
| **Ctrl-K** | Mark from here on |
| **Ctrl-X**, **Ctrl-C** | Cut what is marked, or copy it. If nothing is marked, this line. Several, if you press it again |
| **Ctrl-V** | Paste what was cut or copied: lines above this one, anything else at the cursor |
| **Ctrl-F** | Find: type it, and Enter. Ctrl-F twice finds the next one. Capitals or not is the same |
| **Ctrl-R** | Replace. Here capitals count |
| **Ctrl-G** | Go to a line by its number |
| **Ctrl-E** | To the other bracket |
| **Ctrl-P** | Play the recorded keys |
| **Ctrl-T**, **Ctrl-B** | To the top of the text, to the bottom |
| Ctrl-L | Draw the screen anew |

### Marking

Press Ctrl-K where it should begin, and move the cursor to where it should end, with any key that moves. What lies between is dark, and the bottom line says how much it is. Then Ctrl-X cuts it, Ctrl-C copies it, Backspace or Delete takes it out, and Ctrl-R replaces only in it. The mark goes away by itself as soon as the text changes, or with Esc twice.

A cut may hold 4,094 letters, some 100 lines. More is refused, and stays marked. Delete has no such limit.

### Undo and redo

Ctrl-Z takes back one step after the other, and Ctrl-Y does them again. A step is a stretch of typing up to an Enter or until you move, or **all that one command did**: a block cut, a Replace in a hundred places, or recorded keys played fifty times. As soon as you change something else, there is nothing more to do again.

It remembers 4K of changes. When that is full the oldest steps go. If one command alone would be more than that, it asks before: **"Too much to undo later. Do it? (Y or N)"**. After N nothing has changed.

After a RESET the text is there again, but the steps are not: there is nothing to undo.

### Replace

Ctrl-R asks what to look for, and then what to put there. Nothing for the second takes the word out. Then it goes from the top of the text to the bottom, or only through what is marked. At each place it shows the word dark, and asks:

| | |
|---|---|
| Y | Replace this one |
| N | Leave it, and go on |
| A | Replace this one and all the rest |
| Esc | Stop. What has been done stays, and one Ctrl-Z takes it back |

**Capitals count here,** and in Find they do not. In B8Script `x` and `X` are two different variables, so to replace one must leave the other alone.

What it has just put in is not looked at again: `a` to `aa` makes each `a` two, and ends.

### For programs

The menu **Code** works on the lines that are marked, or on the cursor's line if nothing is. The lines stay marked, so `Esc C I` twice indents twice. Empty lines are left alone.

| | |
|---|---|
| Indent, Less indent | Two blanks more before each line, or two less |
| Put before each line | It asks what. `REM ` makes remarks of a whole block in BASIC, `; ` in an assembler's source |
| Take that away again | The same text goes, from each line that begins with it |
| CAPITALS, small letters | A to Z in the block, and nothing else |
| Keep the indent | A switch, and it is on at first: Enter begins the new line with the blanks of the one above. What is pasted has its own blanks, so it switches itself off while keys come faster than a hand types |

**Ctrl-E** goes to the bracket that belongs to the one at the cursor, and Ctrl-E again goes back. If something is marked from there, the block grows with it.

**Ctrl-G** asks for a line's number and goes there. In a file from BASIC's folder that is the number that the line begins with: 200 finds line 200, or the next one after it.

### A part of a file

**Save the block,** in File, writes what is marked to a file of its own. It asks for the name. The text that you are working on keeps its own name, and is as saved or not saved as it was.

**Put a file in here** shows the list, and the file that you choose comes in at the cursor. One Ctrl-Z takes it out again.

**What was cut or copied stays when you open another file.** So the short way to carry some lines from one program to another is: copy them, open the other, paste.

### Record and play

Something has to be done to forty lines, and no command does it? Do it once, and let the editor do the rest.

1. `Esc K R`. The bottom line says that it records.
2. Do it to one line, and end where the next one should begin.
3. `Esc K R` again.
4. **Ctrl-P** does it once more. `Esc K M` asks how many times, up to 255.

An example: a remark after every `GOTO`. Record these: Ctrl-F, `GOTO`, Enter, End, ` : REM jump`. Then play it many times.

- **It stops by itself** when a Find finds nothing more, or when the text is full. While it plays, Find does not begin at the top again. So say 255, and it does as many as there are. The bottom line then says "Not found".
- **Esc stops it.** One Ctrl-Z takes back all that was played at once.
- **It keeps the keys, and not what they did.** What you answer to a question is a key too. If Replace asks at three places while you record and at two when it plays, the third answer is typed into the text. Answer with `A`, or leave Replace out.
- It holds 253 keys, and a command from a menu that has no key of its own counts as two. Then it stops recording and says so. RESET empties it.

## Good to know

- **The bottom line** says the file's name, if it is saved, and where you are. A message stands there until the next key.
- **To run a program,** save it with its language's ending: `GAME.B8S`, `GAME.BAS`, `GAME.LSP`. It goes in that language's folder by itself. A name with any other ending stays in the folder where the text came from, or that the list showed when you began it. Then set the switches to that language, and load `GAME`. What you type of a name becomes capitals, because [the file manager](files.md) knows no others.
- **RESET loses nothing.** Press it by mistake, or go to the file manager and come back: a text that was not saved is there again. The language ROMs use the same RAM, so save before you go to one of those. Switching off loses it, of course.
- **A text may be 50,176 bytes long.** A longer file is refused, with its size. It is never cut off.
- **A line longer than 79** goes on in the next row, with a dark `\` at the edge. Only the screen shows it so: nothing is put into the text.
- **On a bracket,** the one that belongs to it is shown dark. If it is not on the screen, the bottom line says in which line it is.
- **On the simulator page** the browser keeps some keys for itself. Alt with a letter is Ctrl there too: Alt-V pastes a line, and Alt-T goes to the top. Ctrl-V pastes what your computer holds.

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

So a letter costs the same at the start of 50,000 bytes and at their end. What costs is a jump: all that lies between is carried over, 36 steps for each byte.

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

Whatever changes the text writes into a log what it did. There are only three kinds of change, each of one letter: put in, taken out before the cursor, taken out after it. Letters of one kind that follow each other are one record: the kind and how many, the place, and the letters. Its first byte stands at its end once more, so the log can be read backwards too.

| | |
|---|---|
| Ctrl-Z | goes back along the log to where the step began, and does the opposite of each record |
| Ctrl-Y | goes forward along the same log, and does the same again |

Neither of them changes the log: only the place in it moves. A new change is written at that place, and what lay ahead is gone. The log's 4K go round, so when it is full the oldest step makes room.

While you type, a record stays open: a letter is put behind the others and counted, and that is all. The rest is written when something else comes. It has to be quick: a letter that is pasted comes every 640 steps, and this takes some 450.

### Replacing

The gap goes through the text with it. At each place the cursor is moved there, the old word goes out behind the gap and the new one comes in before it. The next place is looked for behind the gap. So what was put in is never found again, and nothing has to be reckoned when the new word is longer. Where a block ends is a place behind the gap too, and nothing there moves.

A word is replaced letter by letter, and after each of them the text, the gap and the two sums are right. So a RESET in the middle of a long Replace leaves a text that is whole: some places changed, and others not.

### Playing

What is recorded is one byte for each key, as the editor sees it: an arrow is one byte too, and not the three that the terminal sends. A command that has no key is a 0 and its number. To play, those bytes are given to the same loop that works off typed ones. As a key is then always waiting, the screen is not drawn until all is done, and so playing is fast.

In the log each step begins with a 0. While something plays, all steps but the first begin with a 1 instead. Ctrl-Z goes back until it comes to a 0, so it takes back all of them at once.

### The menus

A menu lies over the rows of the text, as one more thing to be laid out: the rows are worked out with the box in them, held against the copy, and only what is different is sent. To close it is just to draw the text.

## Sizes

14,346 bytes of 16,384.

| | Bytes |
|---|---|
| All the texts, power-on, and what comes back after a RESET | 1,274 |
| What each key does | 392 |
| The menus: `menu.asm`, and their words | 918 |
| Marking, and the plain keys | 832 |
| Changing the text, and moving the gap | 674 |
| Laying out a row, and rows up and down | 878 |
| Undo and redo | 1,262 |
| Cut, copy and paste | 477 |
| Find | 338 |
| Replace | 562 |
| Code | 559 |
| The other bracket, go to a line | 348 |
| Record and play | 248 |
| Drawing, and what is dark in it | 1,765 |
| The bottom line, and what is typed there | 730 |
| Keys coming in | 426 |
| The list, opening, saving, and what can go wrong | 2,100 |
| The card: `sd.asm` | 563 |

**RAM:** 50,686 bytes for the text and its gap, which never closes below 510. 4K for what was cut and 4K for the log of changes. A page for the recorded keys. The rest is the screen's copy, the ring of keys, a sector and small things.

## Speed

On the fast model, so by the count of its steps at 7.3728 MHz. No board has done it yet.

| | The text | With the screen |
|---|---|---|
| A letter at the end of a line | 0.1 ms | 21 ms |
| A letter in the middle of a line | 0.1 ms | 23 ms |
| An arrow | 0.1 ms | 28 ms |
| Enter in the middle of the screen | 0.2 ms | 28 ms |
| Down at the bottom of the screen | 1.4 ms | 33 ms |
| PgDn | 41 ms | 60 ms |
| From the top of 50,000 bytes to the end | 242 ms | 296 ms |
| To find a word at the end of 50,000 bytes | 531 ms | 589 ms |

"With the screen" is until the last byte has gone out. The row itself is there earlier, and the bottom line comes after it. Saving 50,000 bytes takes 3.6 seconds, and opening them 4.1, on a card that needs as long as the model's does.

Pasting keeps up with the line: 48,475 characters took 4.3 seconds, and the line alone needs 4.2.

## Tests

`python3 tools/test_editor.py` types at the ROM on the fast model, and holds it against a second editor in Python that keeps its text in one piece and works out the whole screen from the start each time. Two terminals, one that does as Picoterm does and one as the page, take what it sends.

| Part | |
|---|---|
| `keys` | Random keys, `--keys` of them, and after each few: is the text the same, and does each screen show what drawing it all afresh would give? |
| `edges` | An empty file, no line end at the end, lines of 79 to 1,000 characters, tabs, LF alone, bytes from `$80` up, a full buffer |
| `marks`, `menus` | Blocks from any letter to any letter. Every line of every menu, by its letters and by the arrows |
| `undo` | Everything taken back and done again, twice: the text and the cursor after each step, both ways |
| `replace` | Every place that it asks about, all the answers, in a block and without one, too much for the log, the text full |
| `code` | Each command for code, on 355 blocks. The other bracket, and to a line |
| `record` | Keys recorded and played, once and many times: with questions in them, taken back, too many, and Esc in the middle |
| `paste` | 50K at the line's full speed, with a terminal that minds RTS and one that does not. Typing while a file is saved and opened |
| `files` | 13 sizes, lists of up to 255 files, no card, a full card, a file that is too big. A file put in, and a block saved |
| `pull` | The card pulled out at 472 moments of saves and opens |
| `reset` | RESET at 1,000 moments, 300 kinds of junk, 150 texts with one byte wrong, and other ROMs run in between |
| `folders` | The fifteen folders: Tab shows the list of them, a file is saved in its own, and a name that is typed can say another |
| `others` | What is saved here loads in B8Script, BASIC and Lisp, and what they save opens here |
| `times` | The table above |

`node tools/test_page.js --edit` does it in a browser, and on a phone upright and sideways.

**Not tested:** a real board, a real card, a real keyboard, and Picoterm itself. "As Picoterm does" is from reading its source.
