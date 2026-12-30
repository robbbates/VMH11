# The board

Open `vmh11.kicad_pro` in KiCad 7 or later.

- **Schematic:** one A2 sheet, finished: [as a PDF](vmh11-schematic.pdf). Its GAL pins come straight from `gal/*.pld`. **The netlist:** [to read](../docs/netlist.md), and [`vmh11.net`](vmh11.net).
- **Board:** two layers. **Not finished:** the parts are placed and nothing is routed. There are no ground zones yet: those are left for the routing. The Gerbers come here when a board has been built and works.
- **Its outline is not final either.** The one in the file is for a box that Robb has lying around ([below](#robbs-own-box-a-serpac-17s)). The board for everybody else gets a plain rectangle around the same parts and tracks.
- **The data bus has `D7` at the top in every GAL that reads it,** and the DIPs all have their notch at the top.
- **The flash and the UART are in PLCC sockets,** with through-hole pins. The flash has its pin 1 at the top. **The UART is
  turned, with its pin 1 to the right:** of the four ways, that one has the fewest connections that cross.

It has not been built. Before ordering, run KiCad's electrical rules check (Inspect menu of the
schematic editor): the version these files were made with can't run it from a script.

Every part on it is one the machine uses. There is no socket for a twelfth chip: the ROM's
data pins go straight to the data bus, and its `/OE` to `/ROM_OE`.

## Jumpers

| Jumper | Use |
|---|---|
| WIDE IO (JP3) | **Leave it off.** It is for GALs that make the IO window 32 addresses wide: see [`wiring.md`](../docs/wiring.md#uart-tl16c550cfn-in-a-plcc-44) |
| CABLE POWER (JP1) | Runs the board from the USB serial cable. See below first |
| FLOW CONTROL (JP2) | **Fit both,** 1-2 and 3-4, and set the terminal to 115,200 baud with RTS/CTS ("hardware") flow control. Without them everything works but pasting numbered lines, which loses characters |

## ROM bank switches

Five toggles choose which 16K of the flash the machine runs: one of 32. Hold RESET, set them,
let go. They stand in the order of a binary number, and the ROM bank is the sum of those that are on:

| SW6 (+16) | SW5 (+8) | SW4 (+4) | SW3 (+2) | SW2 (+1) | ROM bank | Holds |
|---|---|---|---|---|---|---|
| off | off | off | off | off | 0 | [B8Script](https://github.com/robbbates/B8Script) |
| off | off | off | off | on | 1 | BASIC |
| off | off | off | on | off | 2 | BASIC with decimals |
| off | off | off | on | on | 3 | UCSD Pascal |
| off | off | on | off | off | 4 | Lisp |
| off | off | on | off | on | 5 | Forth |
| off | off | on | on | off | 6 | Prolog |
| off | on | off | off | off | 8 | CP/M on an 8080 |
| off | on | off | off | on | 9 | CP/M on a Z80 |
| off | on | off | on | off | 10 | FLEX on a 6809 |
| off | on | off | on | on | 11 | An Apple 1 |
| off | on | on | off | off | 12 | A KIM-1 |
| off | on | on | off | on | 13 | OS/8 on a PDP-8 |
| off | on | on | on | off | 14 | A PDP-11 |
| on | off | off | off | off | 16 | Zork, and other adventures |
| on | off | off | off | on | 17 | CHIP-8 |
| on | off | off | on | off | 18 | Chess |
| on | off | off | on | on | 19 | Reversi |
| on | on | off | off | off | 24 | The file manager |
| on | on | off | off | on | 25 | Benchmarks in the machine's own code |
| on | on | off | on | off | 26 | The text editor |
| on | on | on | off | off | 28 | The tests for a new board: [`power-up.md`](../docs/power-up.md) |
| on | on | on | | | 29, 30, 31 | The free runs, for a new board |

**The top two choose a shelf, and the other three what is on it:** languages (0 to 7), computers (8 to 15), games (16 to 23), and the workshop (24 to 31). What is not in the table is empty.

"On" joins pin 2 to pin 1, which is the square pad and +5V. On most toggles that is with the
lever pointing **away** from pin 1. Check yours with a meter: if it works the wrong way round,
turn the switch round, since pin 3 is not connected. With none fitted, RN2 chooses ROM
bank 0. The holes are 2.54 mm apart, so wires to toggles on a panel fit too.

## Robb's own box: a Serpac 17S

**You don't need this box, and VMH11 is not made for it.** It is what Robb had. What follows is for his, or for you if you have the same one.

`serpac-17s.kicad_pcb` has the outlines of two boards for it, side by side: the computer's, for the bottom, and a panel board that hangs under the sloped lid. `tools/box_outline.py` draws them, and each number in it is from Serpac's drawing.

| | Computer | Panel |
|---|---|---|
| Size | 168.4 x 117.6 mm (6.63 x 4.63 in) | 163.2 x 114.9 mm (6.43 x 4.52 in) |
| Holes | 8 of 3.2 mm, for #4 screws into the posts on the floor | 8 of 3.7 mm: the lid's posts are upright and the board leans 12 degrees, so the screws go through it at an angle |
| Cut out | 6 places for the long posts that hold the box together, 0.5 mm wider all round | The same 6 |
| Room | 7.9 mm under it | 9.7 mm between it and the lid |

- **Between the two boards** there are 13.5 mm at the front and 35 mm at the back, less the solder joints under the panel board. So tall parts go to the back.
- **The panel is shorter** because the ends of the lid lean in. At its back edge the holes are only 2.9 mm from the edge: the lid's back wall is right behind those posts.
- **Try it in paper first.** `serpac-17s-paper.pdf` has both at full size. Print it at 100%, check its ruler, cut it out and put it in the box. The outlines come from the drawing, and no board has been in a box yet.

## Power

Six ATF22V10C-15 take about 70 mA each and the two faster ones about 90, so 600 mA together,
before the memory and the UART. A USB serial cable gives 450 mA at most. So:

- **Use the 5 V jack** (regulated, centre positive) with ordinary GALs.
- **CABLE POWER works only with eight low-power ATF22V10CQ-15** (about 40 mA each), and even then
  it is close to the cable's limit. They are all 15 ns, U5 and U6 too, which otherwise have to be 10 ns. On paper that just fits the 7.3728 MHz clock, with 2.6 ns to spare: see [Timing](../docs/hardware.md#timing).
  An oscillator of 6.144 MHz has room, but then the ROMs' baud rate divisor and their counted waits are wrong. Never fit the jumper with a supply in the jack.

F1 and D1 are there for a reversed or 9 V supply: D1 conducts, and F1 opens until it cools.
That limits the damage. It is no promise that the chips survive, so check the supply first.

## Reset

A DS1813-5 and a button make `/RST`, which goes to SEQ, and to CTL so that nothing is written while it is low. Q1 and R5 turn it upside
down for the UART. How the machine starts cleanly from it is in
[`docs/wiring.md`](../docs/wiring.md#reset-and-clock) and in the comments of `gal/SEQ.pld`.

## Connectors

J4, the expansion header, is in [`wiring.md`](../docs/wiring.md#the-expansion-header).

| Pin | J2, USB serial (TTL-232R-5V cable) | J3, SD card module |
|---|---|---|
| 1 | GND (black wire) | GND |
| 2 | Cable's CTS | VCC, +5V |
| 3 | +5V from the cable | MISO, to /DCD |
| 4 | Cable's transmit, to SIN | MOSI, from /DTR |
| 5 | Cable's receive, from SOUT | SCK, from /OUT1 |
| 6 | Cable's RTS | CS, from /OUT2 |

**J3 is in the order of the common micro SD module,** so that one plugs in. It must be a module for 5 V, with
its own regulator: see [`docs/sd-card.md`](../docs/sd-card.md#wiring-a-module-to-j3). Check the names on
yours before the first try.

## Parts

[`bom.csv`](bom.csv) has the same list for a spreadsheet or a shop, with the sockets and what goes beside the board.

| Reference | Part | Note |
|---|---|---|
| U1-U4, U7, U8 | ATF22V10C-15PU | PCL, PCH, SEQ, CTL, MARL, MARH. Faster ones are fine |
| U5, U6 | **ATF22V10C-10PU** or -7PX | ALUL, ALUH. **Not 15 ns:** the longest path goes through these |
| U9 | SST39SF040-55-4I-NHE | In a PLCC-32 socket with through-hole pins. An SST39SF010A or 020A fits too, with fewer ROM banks |
| U10 | AS6C1008-55PCN | |
| U11 | TL16C550CFN, PLCC-44 | In a PLCC-44 socket with through-hole pins. **Not a PC16550D:** it wants 100 ns to write, and gets about 60, and it has no flow control of its own |
| U12 | DS1813-5+ | TO-92 |
| X1 | 5 V oscillator can, 7.3728 MHz, 45% to 55% duty cycle | CTS MXO45-3C-7M3728 (full size) or MXO45HS-3C-7M3728 (half). The 14-pin socket takes both |
| C1-C12 | 100 nF ceramic | One at each chip, and at the oscillator |
| C15 | 100 uF, 16 V | |
| R1, R6, R9, R2 | 33 ohm, 33 ohm, 33 ohm, 1k | R1, R6 and R9 are for the clock: the GALs, the UART, and J4 |
| Q1, R5 | 2N7000, 10k | Reset for the UART, which wants it active high. Q1's pins are source, gate, drain |
| SW2-SW6 | NKK G12AP or A12AP | On-on toggle, 2.54 mm between pins, gold contacts for logic levels |
| R7 | 10k | Holds /CTS low, so that the machine talks even with the FLOW CONTROL jumpers off |
| R8 | 10k | Holds the UART's /CS2 low |
| J4 | 2 x 12 pin header, 2.54 mm | Expansion |
| J2, J3 | 1 x 6 pin header, 2.54 mm | The serial cable, and the SD card module |
| JP1, JP3; JP2 | 1 x 2 pin header; 2 x 2 | Jumpers |
| SW1 | 6 mm push button | RESET |
| RN1 | 10k x 5, 6-pin SIP | Pull-ups for SIN, /IRQ, /DSR, /DCD and /RI |
| RN2 | The same part | Holds the five ROM bank lines low |
| F1, D1, D2 | MF-RHT200, P6KE6.8A, 3 mm LED | |
| J1 | 2.1 mm barrel jack | |

## Routing notes

- **CLKD first.** It clocks seven GALs. R1 is at CTL's end of it.
- **The clock's long branch,** to the UART, starts at R6. Keep R6 close to the oscillator, and CLK
  between X1, CTL and R6 short.
- **`/RST` to U4 pin 8, `INTR` to U3 pin 2 and `/IRQ` to U3 pin 13** are slow lines, and none is in a hurry. Only `/IRQ` is weak, held up by 10k: keep it off `CLKD`.
  `INTR` and `/IRQ` may change places if that is easier: nothing looks at them yet. Then change `SEQ_HEAD` in `tools/steps.py` too. `/RST` has fuses, so it stays on pin 8.
- **R9 stays beside CTL,** next to R1. The long track to J4 comes after it, with ground along it if there is room.
- `/WR`, CLK and CLKD are in the **Clock** net class, and +5V and GND in **Power**.
- The chips in a row are 7.4 mm apart, pin to pin, and 10.4 mm where one is a square socket.

## The scripts

```
python3 tools/build_kicad.py            # draw the schematic again, after a change to a GAL's pins
python3 tools/check_kicad.py            # compare schematic, board, wiring doc and GALs
```

`build_kicad.py --board` starts the board again from nothing, with every part where `tools/build_board.py` puts it. Until the
routing begins, that is how a part is moved. **After that it would overwrite the routing.** After
a change to the schematic, use KiCad's own "Update PCB from Schematic" instead. Changes made to the
schematic by hand are lost when the script draws it again, so change `tools/kicad_design.py`.
