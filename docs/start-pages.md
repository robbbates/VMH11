# The page at the start

Switch on a ROM bank that you do not know, and its first line says `Esc: how this works`. Press Esc as the very first key, and a page comes: what this is, what to type, how to get out again, and some programs that start with one digit. Press any other key, and the line is gone: the key goes where it always went. After that Esc is the program's own, until the next RESET.

**The pages are plain texts on the SD card,** one for each ROM bank, in the folder `TXT`. You can open them in [the editor](editor.md) in ROM bank 26 and change them, in your own language if you like. No ROM has to be made again. They are in [`banks/shared/start`](../banks/shared/start), and the simulator's card has them.

| ROM bank | | Its text |
|---|---|---|
| 0 | B8Script | `B8SCRIPT.TXT` |
| 1 | BASIC | `BASIC.TXT` |
| 2 | Smalltalk | `SMALLTLK.TXT` |
| 3 | UCSD Pascal | `PASCAL.TXT` |
| 4 | Lisp | `LISP.TXT` |
| 5 | Forth | `FORTH.TXT` |
| 6 | Prolog | `PROLOG.TXT` |
| 9 | CP/M | `CPM.TXT` |
| 10 | FLEX | `FLEX.TXT` |
| 11 | Apple 1, KIM-1, PET, CP/M-65 | `APPLE1.TXT`, `KIM1.TXT`, `PET.TXT`, `CPM65.TXT`: the one for the computer that was picked |
| 13 | OS/8 | `OS8.TXT` |
| 14 | PDP-11 and Unix | `UNIX.TXT` |
| 15 | ZX81 | `ZX81.TXT` |
| 20 | RISC-V | `RISCV.TXT`. Here Esc shows it at any time, and there is no line that says so |

**The computers, from 9 on, and Pascal, start by themselves under the line,** also with nobody there. So nothing waits for you, and you have all the time you want. If your first key is Esc, the computer starts once more, and the page comes before that.

**To have no page:** delete the text. With no card, or no such text on it, there is no line and nothing waits. So if you want to be rid of the line, that is all there is to do.

**To put them on a card:** with the [file manager](files.md), or on the PC with [`tools/card.py`](../tools/card.py). Copy them before other files: the languages, except Prolog, look for theirs only among the first 31 files of the folder, because reading all of a full folder takes half a second. The computers stop at the first 16 places that are all free, so for them it may be anywhere in a folder that is well filled.

## What such a text looks like

This is a short one that works. A `~` ends a screen: there it stops and waits for a key.

```
   Esc: how this works
OK
~
This is BASIC. Type PRINT 2+3 and Enter, and it says 5.

Some programs. Press a number, and it is loaded and started for you:
   1  MANDEL     A picture made of numbers
   2  STARTREK   Star Trek

A number, or Esc for the prompt: ~1 LOAD "MANDEL"|RUN|
~2 LOAD "STARTREK"|RUN|
```

| | |
|---|---|
| **The first screen** | What stands at power-on, behind the ROM's own greeting `VMH11 BASIC`: the rest of that line, and the prompt. It is short, and the next three rows do not apply to it |
| **`~` and the line's end** | The next screen. It begins on a clean one. Esc brings the first of them. From there Space or Enter brings the next, and Esc is out |
| **`~` and a digit** | That was the last screen. What follows the digit and a blank is **typed for you** when somebody presses it |
| **`\|`** | Enter, in what is typed. The end of the line itself is not typed |
| **`\:`** | Wait until the computer has printed a `:`, and only then type on. Any other character will do too. In the PDP-11's text only: Unix throws away what comes before it has asked |
| **`^O`** | Ctrl-O, in B8Script's text only. In the others `^` is a `^` |

- **A digit works on every screen after the first,** not only on the last.
- The ROM knows nothing of what it types. If a program has another name on your card, change the line here.
- A `~` or a `|` can not be shown, or typed in any other way.

## How to write one

1. **79 columns and 23 rows at the most,** with plain characters. Then it fits every terminal. One screen is best, and two are enough.
2. **What this is:** two or three sentences, for somebody who has never heard of it.
3. **The first thing to type, and what comes back.** One line each, so that it can be tried at once.
4. **How to get out:** how to stop a program, save it, load it, and leave.
5. **Five to nine programs,** with a few words on each, and how it ends if Ctrl-C does not do it. Take those that say at once what is to be done.
6. **Every line has to be true.** Type it all yourself. For the texts that come with VMH11, `tools/test_start.py` types what every digit types and looks for the program's first words.

How a ROM gets such a page is in [Before you change a ROM](maintaining.md#the-page-at-the-start).
