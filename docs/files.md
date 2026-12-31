# FILES: a file manager, in ROM bank 24

It lists the SD card, takes files from a PC over the serial line, and sends them back. [B8Script](https://github.com/robbbates/B8Script), BASIC, Lisp, Zork, the Apple 1, the KIM-1, CHIP-8, the ZX81 and Smalltalk keep their files in [folders](sd-card.md#the-folders) on the card, and this one goes into all of them.
CP/M's drives are another part of the card, and it does not go there: CP/M has [a program of its own](cpm.md).

Set the ROM bank switches to 24 (+16 and +8 on, the others off) and press reset.

| Type | |
|---|---|
| `F BAS` | Go to the folder `BAS`. The prompt always says where you are. `F` alone names all twelve |
| `L` | List the folder's files, with their lengths, three on a line. When the screen is full it waits for a key, and Esc ends it |
| `R NAME` | Receive a file by XMODEM, and keep it as NAME |
| `R` | Receive files by YMODEM, one or many. The PC says what they are called |
| `S NAME` | Send a file by XMODEM |
| `D NAME` | Delete a file |

After `R` or `S` it says when to start the PC's side. Ctrl-C stops it while it waits.

**Use `R` with YMODEM if the PC's program has it** (Tera Term, ExtraPuTTY, minicom and `sb` do). It keeps the exact length, and brings a whole folder in one go. XMODEM fills the last block up with Ctrl-Z, and has no way to
say so: `R NAME` takes every Ctrl-Z off the end. That is right for a text, and right for any other file that does not end with that byte.

- **An ending finds its folder.** `R`, `S` and `D` with `GAME.BAS` mean BASIC's folder, wherever you are. So `R` alone takes a pile of files of every kind, and puts each where it belongs. A name with any other ending is one of the folder that you are in.
- **A name is 12 characters at the most.** A longer one is cut off there, and so it can lose its ending, such as `.B8S`. Small letters become capitals.
- **A text should have CR LF at the end of its lines.** It is stored as it comes.
- **A file gets its name when all of it is there.** A transfer that breaks off leaves the older file of that name as it was. So one of the folder's 255 places has to be free.
- The longest file is 128K. Zork I, 86,838 bytes, takes 17 seconds to receive and 15 to send.

## How it works

[`files.asm`](../banks/workshop/files/files.asm) begins with XMODEM in a few lines. A block is taken in whole, 128 or 1,024 bytes, before anything is done with it: is its number right, and is its CRC? If so its bytes go
on into a sector's buffer, which goes to the card whenever it is full. Only then does the PC get its ACK, so the card can take as long as it likes.

The CRC is worked out bit by bit, some 200 steps for a byte. A byte takes 640 to come.

## Sizes

2,998 bytes of 16,384.

| | Bytes |
|---|---|
| The card: `sd.asm`, as in every ROM | 442 |
| Which folder a name goes in | 104 |
| Power-on, and all the texts | 398 |
| The line that is typed, and names | 228 |
| `F` | 84 |
| `D` and `L` | 314 |
| Receiving XMODEM | 397 |
| YMODEM's block with the name and the length | 155 |
| Giving a file its end, its length and its name | 224 |
| `S` | 361 |
| What both ways share: the CRC, waiting for a byte, a sector, sending one | 283 |

So another ROM that has the card already could have receiving alone for some 800 bytes, and both ways for some 1,100.

## Tests

`python3 tools/test_files.py` has the fast model talk to `sx`, `sb` and `rx` of lrzsz, programs that other people wrote, and takes the card apart afterwards. Files of every awkward length, both sizes of block, a CRC and a plain sum, six runs over a line that
spoils one byte in 3,000 in both directions, a full card, a card that is not ours, and none. Nothing is lost and no byte is wrong. No real card and no real terminal program has been tried.
