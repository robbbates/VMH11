# FILES: a file manager, in ROM bank 24

It lists the SD card, takes files from a PC over the serial line, and sends them back. [B8Script](https://github.com/robbbates/B8Script), BASIC, Lisp, Forth, Prolog, Zork, the Apple 1, the KIM-1, CHIP-8, the ZX81, Smalltalk, C, the PET and the 1802 keep their files in [folders](sd-card.md#the-folders) on the card, and this one goes into all of them.
CP/M's drives are another part of the card, and it does not go there: CP/M has [a program of its own](cpm.md).

Set the ROM bank switches to 24 (+16 and +8 on, the others off) and press reset.

The whole screen is the list of one folder, with the lengths of its files. **The arrows go through it, and Esc opens [the menus](keys.md).**

| Key | |
|---|---|
| Arrows, PgUp, PgDn, Home, End | Choose a file |
| Tab | The list of all folders. A letter goes to one at once: `Z` to Zork's. Or the arrows, and Enter |
| Esc, or Enter | The menus: File, and Go to folder, which is the same list |
| `R` | Receive. Enter: files by YMODEM, one or many, and the PC says what they are called. Or type a name: one file by XMODEM, kept as that |
| `S` | Send the chosen file by XMODEM |
| `D`, or Delete | Delete the chosen file |
| `F` | Go to the folder that you type, `BAS` for one |
| `L` | Look at the card again, after another one was put in |

**`R`, `S`, `D` and `F` ask in the bottom line, and nothing happens before Enter.** `S` and `D` have the name of the chosen file there already. If you type another name, that one counts. So `D GAME.BAS` and Enter does what it says too, wherever you are. Esc goes back.

After `R` or `S` it says when to start the PC's side. Ctrl-C stops it while it waits.

**Use `R` with YMODEM if the PC's program has it** (Tera Term, ExtraPuTTY, minicom and `sb` do). It keeps the exact length, and brings a whole folder in one go. XMODEM fills the last block up with Ctrl-Z, and has no way to
say so: `R NAME` takes every Ctrl-Z off the end. That is right for a text, and right for any other file that does not end with that byte.

- **An ending finds its folder.** `R`, `S` and `D` with `GAME.BAS` mean BASIC's folder, wherever you are. So `R` alone takes a pile of files of every kind, and puts each where it belongs. A name with any other ending is one of the folder that you are in.
- **A name is 12 characters at the most.** A longer one is cut off there, and so it can lose its ending, such as `.B8S`. Small letters become capitals.
- **A text should have CR LF at the end of its lines.** It is stored as it comes.
- **A file gets its name when all of it is there.** A transfer that breaks off leaves the older file of that name as it was. So one of the folder's 255 places has to be free.
- The longest file is 128K. Zork I, 86,838 bytes, takes 17 seconds to receive and 15 to send.

## How it works

[`files.asm`](../banks/workshop/files/files.asm) begins with XMODEM in a few lines. What receives is in [`xmodem.asm`](../banks/shared/xmodem.asm), for [the terminal](terminal.md) takes that in too. A block is taken in whole, 128 or 1,024 bytes, before anything is done with it: is its number right, and is its CRC? If so its bytes go
on into a sector's buffer, which goes to the card whenever it is full. Only then does the PC get its ACK, so the card can take as long as it likes.

The CRC is worked out bit by bit, some 200 steps for a byte. A byte takes 640 to come.

The folder's list is in RAM, 20 bytes for each file, and so is a copy of the screen. To draw is to lay out each row anew and to send only what is different from the copy: [`screen.asm`](../banks/workshop/files/screen.asm). An arrow takes 23 ms, the menu 92, and a folder with 255 files 0.7 s.
The menus are those of the text editor and the spreadsheet.

It leaves the RAM alone where [the text editor](editor.md) has its text. So you can go here in the middle of a text and come back.

## Sizes

5,170 bytes of 16,384.

| | Bytes |
|---|---|
| Power-on, all the texts, and the menus' words | 856 |
| What each key does, and `F` | 295 |
| The folder's list | 317 |
| The bottom line: what it says, and what it asks | 300 |
| Drawing | 674 |
| The keys | 198 |
| The menus | 491 |
| `D`, and a file's length | 102 |
| Receiving: XMODEM, YMODEM's block with the name and the length, and giving a file its end, its length and its name | 784 |
| `S` | 313 |
| What both ways share, the card, and which folder a name goes in | 840 |

So another ROM that has the card already could have receiving alone for some 800 bytes, and both ways for some 1,100.

## Tests

`python3 tools/test_files.py` does all of it, in some three minutes, or one part: `python3 tools/test_files.py screen`.

- **The screen** is held against a second file manager in Python, after every key: each line of the menus by its letters and by the arrows, and random keys with the menus among them, on cards with up to 255 files in a folder. A text of 45,000 characters in the editor is still there after a visit.
- **The transfers.** The fast model talks to `sx`, `sb` and `rx` of lrzsz, programs that other people wrote, and takes the card apart afterwards. Files of every awkward length, both sizes of block, a CRC and a plain sum, six runs over a line that
spoils one byte in 3,000 in both directions, a full card, a card that is not ours, and none. Nothing is lost and no byte is wrong. No real card and no real terminal program has been tried.
