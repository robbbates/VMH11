# The boards

**The computer is one board, and whole without the others.** Three more can go on beside it: slots for cards and a timer, a display, and a keypad. The computer has a place for one more chip, the MMU, and runs without that too.

**None of them has been built.** The two programmable chips that are new here have been run from their fuses, in software: [how](#the-two-cplds).

| Board | On it | It goes on |
|---|---|---|
| **Computer** | The 11 chips, and an empty socket for the MMU | |
| **Slots** | Five slots, a timer, and two bus buffers | The right edge of the computer |
| **Display** | Eight digits and sixteen lamps | The right edge of the computer, or of the slots |
| **Keypad** | 24 keys and a reset button | The lower edge of the display |

The files are in [`kicad/`](../kicad/README.md), a folder for each board. Every board is 3.90 x 3.90 inches (99.06 mm), which is the size that board houses charge least for.

## Joining two boards

**A straight two-row pin header, laid flat over both edges.** Each board has pads at its edge, on both faces. One row of the header lies above the boards and the other below, and all the pins are soldered. The header's
plastic stands between the boards. **It has to be 0.1 inch high, the usual kind:** then the boards are exactly 4.00 inches apart, and the slots stand at 0.8 inch all along, from one board to the next.

Each of these edges has an ordinary header beside it, or on the board at its other end, with the same wires in the same order. So a flat cable does as well. **Use one of the two.**

The 24 wires are [those of J4](wiring.md#the-expansion-header).

## The MMU: more memory, and the ROM bank by software

One ATF1504AS-10JU44, U13 on the computer.

| | Jumpers JP4 | RAM |
|---|---|---|
| **Without it** | All three | AS6C1008. Half of it is used, as ever |
| **With it** | None | The same, or an AS6C4008 of 512K in the same socket |

**With the jumpers on and the chip in, two chips drive the same three lines. Never do that.**

| Address | Bits | |
|---|---|---|
| `$FEF5` | 0 to 4: a ROM bank. 7: 1 = this one, 0 = the one on the switches | Write only |
| `$FEF6` | 0 to 2: a page of 8K. 7: 1 = the map is on | Write only |
| `$FEF7` | 0 to 5: which 8K of the RAM that page shows | Write only |

- **RESET turns both off.** Then memory is as it is without the chip, and the ROM bank is the one that the switches say. No ROM of today knows the MMU, and none has to change for it.
- **The top 1K of memory never moves,** whatever the map says. The ROM has its own cells there.
- **The RAM has its pieces in another order than one would think,** because A17 goes out upside down. That lets both RAMs fit without a jumper. A program never notices, but with the 128K RAM **only pieces 0 to 15 and 32 to 47 are there,** and the second sixteen are the first ones again.
- It adds 12.4 ns to the longest path, on paper: 119.9 of the 135.6 ns of a step.

**To go to another ROM bank,** a program writes its number, with bit 7 set, to `$FEF5`. **That write has to be the last instruction of the ROM bank,** `STA $F5` at `$3FFE`. PC goes from `$3FFF` on to `$0000`, so the next instruction is the
first one of the other ROM bank, as after a RESET. This is read from the GALs' equations. No ROM does it yet.

## The slots

Five of them, on a board with a timer. All have the same eight addresses, `$FEF0` to `$FEF7`, and **only the chosen one hears them. Write its number to `$FEFF`.** That is the scratch register of the computer's own UART, so the number can be read there
too. A RESET makes it 0.

| Number | |
|---|---|
| 0 | The display at `$FEF0`, and the timer at `$FEF1` |
| 1 to 5 | The slots |
| 6 to 10 | The slots of a second board of this kind, behind the first |

**A slot is as J4,** but that its pin 14 is high only while this slot is chosen and its addresses are on the bus. So a card made for J4 fits every slot.

**The MMU listens at `$FEF5` to `$FEF7` whatever the number is.** A card may use those addresses too. But a program that has turned the map on must not write there for a card: it would change the map.

| Jumper | |
|---|---|
| NO U1 (JP3) | Only if the chip U1 is left out. Then slot 1 is what J4 is, and there is no timer |
| SECOND BOARD (JP4) | On the second board: its slots are 6 to 10, and its timer is off |
| NO U2, NO U3 (JP1, JP2) | Eight jumpers each, or wires, in place of a buffer. U2 needs U1, which turns it round |

**The display goes last,** behind the slots and not between them and the computer: a read of `$FEF0` comes in through the buffers.

### The timer

| `$FEF1`, number 0 | Bits 0 and 1 | Bits 4 to 7 |
|---|---|---|
| **Write** | 0 off, 1 = 60 ticks a second, 2 = 64, 3 = 100. **Every write says "heard":** no tick waits any more | |
| **Read** | What was written | How many ticks wait, up to 15 |

- **It pulls `/IRQ` low while a tick waits.** A program that asked for no interrupts looks at bits 4 to 7 instead.
- **The ticks are exact,** for the oscillator's 7,372,800 divides by all three. A program that was away for up to 15 ticks, reading the card for example, still knows the time.
- A tick that comes between the look and the write is lost. So write right after the look.
- Off after a RESET, so that no ROM of today meets it.

## The display and the keypad

[The panel](panel.md) says what they do and how a ROM talks to them. The display has two chips: a 22V10 and the TM1638, which lights the digits and reads the keys. The keypad is switches and diodes.

**The reset button of the keypad works** because pin 24 of the bus is `/RST`. It is the same as pressing RESET on the computer.

## The two CPLDs

The MMU and U1 of the slots are ATF1504AS, each programmed where it sits, through a 2 x 5 plug with the pins of Altera's and Atmel's cables.

| | What it is | For the programmer | For Microchip's own software |
|---|---|---|---|
| **MMU** | [`mmu.v`](../gal/cpld/mmu.v) | [`mmu.jed`](../gal/cpld/mmu.jed) | [`MMU.PLD`](../gal/cpld/MMU.PLD) |
| **Slots** | [`slots.v`](../gal/cpld/slots.v) | [`slots.jed`](../gal/cpld/slots.jed) | [`SLOTS.PLD`](../gal/cpld/SLOTS.PLD) |

**Each chip has two fuse files, made by two programs that share nothing.** One is ours: [Project Bureau](https://github.com/whitequark/prjbureau) has written down every fuse and switch of the chip, and [`atf1504.py`](../gal/cpld/atf1504.py) is a small fitter that works from that. The other is from
Microchip's fitter, in [`gal/cpld/microchip/`](../gal/cpld/microchip), with the same pins. `mmu.py` and `slots.py` read a finished file back, work out from it alone what such a chip does, and compare that with the Verilog: 36,000 looks for the MMU and 19,549 for the slots. All four files pass. No chip has been programmed so far.

**For the MMU use ours, `gal/cpld/mmu.jed`.** Microchip's does the same, but sends an address through as many as three gates one after the other, and its outputs are slow ones: about 29 ns by the data sheet, where a step has room for 28. Ours takes 12.4. For the slots either will do.
