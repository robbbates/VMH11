# Build one of your own

Everything that a VMH11 needs, and where it is. **It is not finished yet:** nobody has built one so far, the author included.

| | | Ready? |
|---|---|---|
| **The parts** | [The list](#the-parts), and [`bom.csv`](../kicad/computer/bom.csv) for a shop | Yes |
| **The schematic** | [`vmh11-computer-schematic.pdf`](../kicad/computer/vmh11-computer-schematic.pdf), one large sheet. In KiCad: [`kicad/`](../kicad/README.md) | Yes |
| **The netlist,** for a breadboard | [`netlist.md`](netlist.md) to read, and [`vmh11-computer.net`](../kicad/computer/vmh11-computer.net) for a program | Yes |
| **The board,** and its Gerbers | [`kicad/`](../kicad/README.md) | **No.** It is being placed and routed. The Gerbers come here when a board has worked |
| **The logic chips' files** | [`gal/`](../gal): eight `.jed` files, and the equations beside them | Yes. Tested from the fuses, in software |
| **The ROM** | [`flash.bin`](../banks/shared/flash.bin), 512K: every language, computer and game. [`power-up.bin`](../banks/shared/power-up.bin) goes in first | Yes. Tested in software |
| **The SD card** | [Below](#the-sd-card) | Yes, but no real card was tried. 4 GB or more |
| **What is not here** | [Software that you have to fetch](extras.md) | |

**If you want to be sure, wait for the board that works.** If you like to be early: the breadboard or your own board from the schematic can be done now. How it went is worth an issue on GitHub.

## The parts

Eleven chips, an oscillator, a reset chip, and what holds them together.

| Chips | Part | |
|---|---|---|
| U1 to U4, U7, U8 | ATF22V10C-15PU, 6 of them | The logic. Faster is fine |
| U5, U6 | ATF22V10C-10PU or -7PX, 2 of them | **Not 15 ns.** The longest path in the machine goes through these |
| U9 | SST39SF040-55-4I-NHE | The ROM |
| U10 | AS6C1008-55PCN | The RAM |
| U11 | TL16C550CFN | The serial port. **Not a PC16550D** |

The other parts are ordinary: [the full list](../kicad/README.md#parts), with why each is there. You also need:

- **A programmer** that knows the ATF22V10C and the SST39SF040, and an adapter for PLCC-32 if its socket is a DIP. A PLCC puller.
- **A terminal:** a PC with a USB serial cable (FTDI's TTL-232R-5V, with CTS and RTS) and a terminal program at 115,200 baud, or a terminal board that speaks ANSI.
- **A supply:** 5 V, 1.5 A, regulated.
- **For files:** a micro SD module for 5 V, and a card of 4 GB or more.
- **A multimeter,** and a logic probe or a scope.

**No box is needed, and no other board.** Put it in what you like. The five toggles can be on the board, or on wires, and a small DIP switch does as well. [Three more boards](boards.md), with slots and a timer, digits and a keypad, are extras for later. **Every ROM works without it:** the KIM-1 draws its digits on the terminal, and CHIP-8 takes the keyboard.

## On a breadboard

Two parts of the board come in no DIP, and each has a twin that does:

| On the board | On a breadboard | |
|---|---|---|
| SST39SF040-55-4I-NHE, PLCC-32 | SST39SF040-70-4C-PHE, DIP-32 | The same pin numbers. 70 ns is enough, with 13 ns to spare |
| TL16C550CFN, PLCC-44 | TL16C550CN, DIP-40 | **Other pin numbers.** [The netlist](netlist.md) has both |

Or use PLCC sockets on little adapter boards. There are 100 wires to make, and some 400 ends.

**A step is 136 ns, and the longest path needs 108 of them, on paper.** That is not much room for long wires. So:

- Short wires, above all `CLKD`, which goes to seven chips. Ground and +5 V on every breadboard, joined at both ends. A 100 nF capacitor right at each chip.
- **If it does not run, try a slower oscillator first.** At 3.6864 MHz all that changes is that the serial port runs at 57,600 baud and every pause is twice as long. (An SD card should not mind. None of this was tried.)

## In what order

1. **Play with [the simulator](../simulator/README.md) first.** It is the same machine with the same ROMs, so you know what right looks like.
2. **Program the chips,** and check each: [`power-up.md`](power-up.md#the-chips-programmed-and-checked).
3. **Follow [`power-up.md`](power-up.md) from step 0.** It puts the chips in a few at a time, says what to measure, and what a wrong number means. Three ROM banks are made for that, and a fourth tests every instruction.
4. **Then the card.**

## The SD card

**The quick way** is an image out of the simulator, with everything on it:

1. Open the simulator. Under the screen, at the SD card, pick **the whole card** in the list.
2. Press **Save the image**. It comes as `CARD.IMG.gz`: 960 MB, nearly all of it zeros, packed.
3. Write it to a card, just as it is, with Raspberry Pi Imager ("use custom") or balenaEtcher. **It writes over all that is on the card. Be sure that you picked the right one.** Windows then finds nothing that it knows on the card and offers to format it: say no.

Or make one with [`tools/card.py`](sd-card.md#getting-files-to-and-from-a-pc) and put on it what you like.

## If you change something

[`building.md`](building.md) says how each file is made and tested. `sh tools/build_roms.sh` makes every ROM and `flash.bin`, `python3 tools/gal.py gal/*.pld` the fuses, and `python3 tools/build_exports.py` the schematic's PDF, the netlists and the list of parts.
