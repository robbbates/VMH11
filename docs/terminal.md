# TERM: a terminal for BBSs and Linux, in ROM bank 29

It calls computers over the internet, as a modem once did over the telephone: bulletin boards, which people still run, and a Linux machine in your own house. Set the ROM bank switches to 29 (+16, +8, +4 and +1 on, +2 off) and press reset. The phone book comes: choose one with the arrows, and press Enter.

**Nothing here has run on real hardware yet.** Nobody has dialed the phone book's entries from it either. It is tested on models of the machine, of two terminals and of the modem, with recorded sessions of vi, less and `top`, and with `lrzsz` for the files.

**Try it in [the simulator](../simulator/README.md):** the first two entries, a small BBS and a pretend Linux machine, are in the page itself.

## What it needs

**A card on J4: a second UART and an ESP32 that runs [Zimodem](https://github.com/bozimmerman/Zimodem).** It is an option, like every card: the computer has 11 chips and is whole without it. The card itself is not designed yet. Without one the program says so, and shows the phone book all the same.

| | |
|---|---|
| **The UART** | A TL16C550C, the chip that the computer has already, at `$FEF0` to `$FEF7`. CS0 to IO, CS1 to A4, /CS2 to A3, and its clock from CLKD |
| **Between it and the ESP32** | What goes out, what comes in, /RTS, /CTS, and /DCD, which is low during a call. The ESP32 works with 3.3 volts and the UART with 5, so what goes to the ESP32 has to be brought down |
| **The speed** | 115,200 baud. A new ESP32 may talk at 1,200: the program finds that out, sets 115,200 and has the modem keep it |
| **On the SD card** | `PHONE.TXT`, in the folder `TXT`. The simulator's card has it. For a card of your own it is in [`banks/workshop/term`](../banks/workshop/term) |

## The first time

1. **Join your Wi-Fi.** Esc, `M`, `W`: it lists the networks that the modem hears. Choose yours, press Enter, and type the password. The modem keeps both.
2. **Say what your terminal has.** Esc, `S`, `T`, and then a letter. Until you do, lines are drawn with `+ - |`. It is kept on the card, in `TERM.SET`.

| | For |
|---|---|
| `P` plain ASCII | Any terminal |
| `C` CP437 | The simulator, and a Picoterm with that font chosen in its setup |
| `U` UTF-8 | Most terminal programs on a PC |

3. **Call one:** the arrows, and Enter.

## The keys

**During a call every key goes to the other side, Esc too. Only Ctrl-] is ours: it opens the menus.** Ctrl-] twice sends one. In the phone book Esc opens them, as in [the other programs](keys.md).

| Call | File | Screen | Modem |
|---|---|---|---|
| Phone book `P` | Receive a file `R` | Look back `B` | Wi-Fi `W` |
| Dial an address `D` | Send a file `S` | Draw it anew `L` | Talk to it by hand `C` |
| Hang up `H` | Capture: on or off `C` | What our terminal has `T` | What it is set to `I` |
| | Get one from the web `W` | | |

- **All 24 rows belong to the other side.** With the menus two rows come over the bottom of it, and go again: who you are connected to, for how long, which letters they send, and whether the capture is on, and under it what the keys do.
- **Nothing is lost while a menu is open.** The modem waits, and so does the other side.
- **The time is not exact.** The machine has no clock, so it counts its own steps: some parts in a hundred too few.
- **Look back** shows 134 rows that went by at the top, with the arrows, PgUp, PgDn, Home and End. It still works after the call has ended.
- **Hang up before you go to another ROM bank.** RESET alone does not end a call: the program finds it again, with an empty screen.

## The phone book

`PHONE.TXT` is a plain text. Change it in [the editor](editor.md), ROM bank 26.

```
# At home
The Pi in the hall              utf8  192.168.1.50:23
# BBSs
Some board                      cp437 bbs.example.com:23
```

- A name, then which letters the other side sends, then its address as the last word. `cp437` is what BBSs send, `utf8` is Linux. With neither it is `cp437`.
- `#` makes a heading. A line with `;` is not shown.

**The entries that come with it are from a list made in November 2026,** so some may be gone by now.

## A Linux machine, by Telnet

**Only at home.** Telnet sends everything as plain text, your password too: anyone on the way can read it. In your own network that is you. For a machine elsewhere, log in to the one at home, and go on from there with its own `ssh`. That is also why this has no SSH: the one at home does it better.

On a Raspberry Pi, or any Debian or Ubuntu:

1. Bring it up to date first: `sudo apt update`, then `sudo apt full-upgrade`. **Its Telnet server had a hole until January 2026, [CVE-2026-24061](https://security-tracker.debian.org/tracker/CVE-2026-24061),** that let anyone in without a password.
2. `sudo apt install inetutils-telnetd`. This was not tried on a Pi here.
3. **Do not forward port 23 in your router.** Nobody outside your house should reach it.
4. `hostname -I` says its address. Put that into `PHONE.TXT` with `utf8` and `:23`, and log in with your usual name.

It tells the other side that it is a `vt100` of 80 by 24, so vi, less and `top` know what to do. Everything they show is one of 256 letters: lines, blocks, accents, and the usual quotes and dashes. Anything else becomes the nearest one, or `?`. Keys go out as they come from your terminal.

## Files

**They all go to the SD card and come from it.** An ending finds its folder, as in [the file manager](files.md): `GAME.BAS` is BASIC's, and a name with no ending of ours goes into `TXT`. A file is 128K at the most.

| | |
|---|---|
| **Receive** | First tell the other side to send. Then Ctrl-], `F`, `R`. Only Enter: YMODEM, one file or many, and they say their names. With a name: XMODEM, kept as that |
| **Send** | Tell the other side to receive. Then Ctrl-], `F`, `S`, the name, and `X` or `Y` |
| **Capture** | Ctrl-], `F`, `C`, and a name. From then on each row is written to the card as it goes by at the top, as plain text with no codes. The same again ends it, and so does the end of the call: then the rows still on the screen go in too. An older file of that name is replaced |
| **From the web** | Only when there is no call: Esc, `F`, `W`, then an address, then a name |

- **YMODEM is the better one.** It keeps the exact length. XMODEM fills the last block up with Ctrl-Z, and those come off the end when it is received.
- **Esc stops a transfer.** ZMODEM is not here, so choose YMODEM or XMODEM in the BBS's menu. On Linux it is `sb FILE` to get one, and `rb` to send one, both from the package `lrzsz`.
- **Capture sees what leaves at the top.** What vi or a BBS's menu draws over itself does not go by. After RESET in the middle of a capture the file is empty.
- **The web:** the modem fetches it. For `https` type that in front, but **nobody checks that the site is who it says,** so nothing secret that way. Sites that don't say how long a file is can't be had.

## When something is wrong

| It says | |
|---|---|
| This needs the card ... | Nothing answers at `$FEF0` |
| The card is there, but its modem does not answer | The UART is there. The ESP32 is not running, or its wires are not right |
| The modem says: NO CARRIER, NO ANSWER or ERROR | It could not reach that address. Is the modem in your Wi-Fi? |
| No PHONE.TXT on the card ... | Put it there. `D` dials without it |
| Strange letters in place of lines | One of the two sets is wrong: the entry's (`cp437` or `utf8`), or your terminal's (Screen, `T`) |

**Talk to it by hand** (Modem, `C`) gives you the modem itself, for anything of Zimodem's that has no menu.

## Real ones from the simulator

A browser can't open a Telnet connection. **Start the page with `start.cmd` on Windows, and it can:** the black window stays open, and passes the bytes on. Close it, and it is over. It listens on your own PC only, and only to the page that it opened itself.

## How it works

**It doesn't pass on what comes. It is the terminal:** it reads every code, keeps its own copy of the screen, and tells yours only what every terminal knows. So a Picoterm shows a screen that scrolls in part, though it can't do that itself, and the screen comes back after a menu.

| | Bytes a second, of the line's 11,520 |
|---|---|
| Plain letters | 10,967 on a Picoterm |
| Lines of 79 letters, and the screen scrolls | 11,205 |
| A new color at every word | 9,785 |
| A part of the screen scrolls, with text | 9,833 |
| The same with only ends of lines | 1,505: the rows have to be drawn anew |
| A letter put in at the left end of a full row, again and again | 462: so does the row |

Measured on the model with one step for each instruction, not on hardware. The slow ones lose nothing: the other side waits. [`term.asm`](../banks/workshop/term/term.asm) begins with what is where, and [`modem.asm`](../banks/shared/modem.asm) has all that talks to the card.
