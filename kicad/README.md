# The boards

Four boards, a folder for each. Open the `.kicad_pro` in KiCad 7 or later. [What each is for, and how they go together](../docs/boards.md).

| | Schematic | Parts | |
|---|---|---|---|
| **[`computer`](computer)** | [PDF](computer/vmh11-computer-schematic.pdf) | [`bom.csv`](computer/bom.csv) | The 11 chips, and an empty socket for the MMU |
| **[`slots`](slots)** | [PDF](slots/vmh11-slots-schematic.pdf) | [`bom.csv`](slots/bom.csv) | An option: five slots and a timer |
| **[`display`](display)** | [PDF](display/vmh11-display-schematic.pdf) | [`bom.csv`](display/bom.csv) | An option: digits and lamps |
| **[`keypad`](keypad)** | [PDF](keypad/vmh11-keypad-schematic.pdf) | [`bom.csv`](keypad/bom.csv) | An option: 24 keys and RESET |

- **None is finished, and none has been built.** They have all their parts and connections, and no tracks. The Gerbers come here when a board has been built and works.
- **All are 3.90 x 3.90 inches, on two layers.** [`vmh11.pretty`](vmh11.pretty) has the footprints that KiCad does not have: the pads at the edges, and the digits.
- **The computer's schematic is laid out like [the block diagram](../docs/block-diagram.md).** The GALs' pins come straight from `gal/*.pld`, and those of the two CPLDs from `gal/cpld/*.pins`. **The netlist:** [to read](../docs/netlist.md), and [`vmh11-computer.net`](computer/vmh11-computer.net).
- **The flash, the UART and the MMU are in PLCC sockets,** with through-hole pins.

The rest of this page is about the computer's board.

## Jumpers

| Jumper | Use |
|---|---|
| WIDE IO (JP3) | **Leave it off.** It is for GALs that make the IO window 32 addresses wide: see [`wiring.md`](../docs/wiring.md#uart-tl16c550cfn-in-a-plcc-44) |
| CABLE POWER (JP1) | Runs the board from the USB serial cable. See below first |
| NO MMU (JP4) | **Fit all three,** unless there is an MMU in U13. Then none: [why](../docs/boards.md#the-mmu-more-memory-and-the-rom-bank-by-software) |
| FLOW CONTROL (JP2) | **Fit both,** 1-2 and 3-4, and set the terminal to 115,200 baud with RTS/CTS ("hardware") flow control. Without them everything works but pasting numbered lines, which loses characters |

## ROM bank switches

Five toggles, or the DIP switch SW7 in their place, choose which 16K of the flash the machine runs: one of 32. Hold RESET, set them,
let go. They stand in the order of a binary number, and the ROM bank is the sum of those that are on:

| SW6 (+16) | SW5 (+8) | SW4 (+4) | SW3 (+2) | SW2 (+1) | ROM bank | Holds |
|---|---|---|---|---|---|---|
| off | off | off | off | off | 0 | [B8Script](https://github.com/robbbates/B8Script) |
| off | off | off | off | on | 1 | BASIC |
| off | off | off | on | off | 2 | Smalltalk |
| off | off | off | on | on | 3 | UCSD Pascal |
| off | off | on | off | off | 4 | Lisp |
| off | off | on | off | on | 5 | Forth |
| off | off | on | on | off | 6 | Prolog |
| off | on | off | off | off | 8 | An RCA 1802: the ELF, Elf/OS, the Studio II |
| off | on | off | off | on | 9 | CP/M on a Z80 |
| off | on | off | on | off | 10 | FLEX on a 6809 |
| off | on | off | on | on | 11 | An Apple 1, a KIM-1, a PET or CP/M-65 |
| off | on | on | off | off | 12 | Empty |
| off | on | on | off | on | 13 | OS/8 on a PDP-8 |
| off | on | on | on | off | 14 | A PDP-11 |
| off | on | on | on | on | 15 | A ZX81 |
| on | off | off | off | off | 16 | Zork, and other adventures |
| on | off | off | off | on | 17 | CHIP-8 |
| on | off | off | on | off | 18 | Chess |
| on | off | off | on | on | 19 | Reversi |
| on | off | on | off | off | 20 | A RISC-V, for programs in C |
| on | on | off | off | off | 24 | The file manager |
| on | on | off | off | on | 25 | Benchmarks in the machine's own code |
| on | on | off | on | off | 26 | The text editor |
| on | on | off | on | on | 27 | A spreadsheet |
| on | on | on | off | off | 28 | A scientific calculator |
| on | on | on | off | on | 29 | A terminal, for a card with a modem |
| on | on | on | on | on | 31 | The test ROM |

That is `flash.bin`. A new board begins with `power-up.bin`, which has its own last four: [`power-up.md`](../docs/power-up.md).

**The top two choose a shelf, and the other three what is on it:** languages (0 to 7), computers (8 to 15), games (16 to 23), and the workshop (24 to 31). What is not in the table is empty.

"On" joins pin 2 to pin 1, which is the square pad and +5V. On most toggles that is with the
lever pointing **away** from pin 1. Check yours with a meter: if it works the wrong way round,
turn the switch round, since pin 3 is not connected. With none fitted, RN2 chooses ROM
bank 0. The holes are 2.54 mm apart, so wires to toggles on a panel fit too.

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

A DS1813-5 and a button make `/RST`, which goes to SEQ, and to CTL so that nothing is written while it is low. Q1 and a resistor of RN1 turn it upside
down for the UART. How the machine starts cleanly from it is in
[`docs/wiring.md`](../docs/wiring.md#reset-and-clock) and in the comments of `gal/SEQ.pld`.

## Connectors

J4, the expansion header, and J5, the same as pads at the edge, are in [`wiring.md`](../docs/wiring.md#the-expansion-header). J6 programs the MMU.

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

**A USB serial module fits J2 too,** if its six pins are GND, CTS, VCC, TX, RX and DTR, and it is set to 5 V. Most have DTR where a cable has RTS. That is good enough: the PC is only asked to wait, and never asks. If you want the
other way as well, run a wire from the module's RTS hole to TP1, and leave the jumper 3-4 of JP2 off.

## Parts

[`bom.csv`](computer/bom.csv) has the same list for a spreadsheet or a shop, with the sockets and what goes beside the board.

| Reference | Part | Note |
|---|---|---|
| U1-U4, U7, U8 | ATF22V10C-15PU | PCL, PCH, SEQ, CTL, MARL, MARH. Faster ones are fine |
| U5, U6 | **ATF22V10C-10PU** or -7PX | ALUL, ALUH. **Not 15 ns:** the longest path goes through these |
| U9 | SST39SF040-55-4I-NHE | In a PLCC-32 socket with through-hole pins. An SST39SF010A or 020A fits too, with fewer ROM banks |
| U10 | AS6C1008-55PCN | |
| U11 | TL16C550CFN, PLCC-44 | In a PLCC-44 socket with through-hole pins. **Not a PC16550D:** it wants 100 ns to write, and gets about 60, and it has no flow control of its own |
| U12 | DS1813-5+ | TO-92 |
| X1 | 5 V oscillator can, 7.3728 MHz, 45% to 55% duty cycle | CTS MXO45-3C-7M3728 (full size) or MXO45HS-3C-7M3728 (half). The 14-pin socket takes both |
| C1-C12 | 100 nF ceramic | One at each chip, and at the oscillator. C13 and C14 are the MMU's |
| C15 | 100 uF, 16 V | |
| R1, R6, R9, R2 | 33 ohm, 33 ohm, 33 ohm, 1k | R1, R6 and R9 are for the clock: the GALs, the UART, and J4 |
| Q1 | 2N7000 | Reset for the UART, which wants it active high. Its pins are source, gate, drain |
| SW2-SW6 | NKK G12AP or A12AP | On-on toggle, 2.54 mm between pins, gold contacts for logic levels |
| R7 | 10k | Holds /CTS low, so that the machine talks even with the FLOW CONTROL jumpers off |
| R8 | 10k | Holds the UART's /CS2 low |
| SW7 | DIP switch, 5 positions | Instead of the toggles |
| J4, J5 | 2 x 12 pin headers, 2.54 mm | Expansion: by cable, or over the edge |
| U13, J6 | ATF1504AS-10JU44, 2 x 5 pin header | The MMU, an option |
| J2, J3 | 1 x 6 pin header, 2.54 mm | The serial cable, and the SD card module |
| JP1, JP3; JP2; JP4 | 1 x 2 pin header; 2 x 2; 2 x 3 | Jumpers |
| SW1 | 6 mm push button | RESET |
| RN1 | 10k x 8, 9-pin SIP, bussed | Pull-ups for SIN, /IRQ, /DSR, /DCD, /RI, RESET, and the RAM's pin 30 |
| RN2 | The same part | Holds the five ROM bank lines low, two lines of the RAM, and the MMU's TCK |
| RN3 | 2.2k x 5, 10-pin SIP, **isolated** | Between the ROM bank switches and the flash, so that the MMU can overrule them |
| F1, D1, D2 | MF-RHT200, P6KE6.8A, 3 mm LED | |
| J1 | 2.1 mm barrel jack | |

## Routing notes

- **CLKD first.** It clocks seven GALs. R1 is at CTL's end of it.
- **The clock's long branch,** to the UART, starts at R6. Keep R6 close to the oscillator, and CLK
  between X1, CTL and R6 short.
- **`/RST` to U4 pin 8, `INTR` to U3 pin 2 and `/IRQ` to U3 pin 13** are slow lines, and none is in a hurry. Only `/IRQ` is weak, held up by 10k: keep it off `CLKD`.
  `INTR` and `/IRQ` may change places if that is easier: SEQ treats them alike, but for which way is on. Then change `SEQ_HEAD` in `tools/steps.py` too. `/RST` has fuses, so it stays on pin 8.
- **R9 stays beside CTL,** next to R1. The long track to J4 comes after it, with ground along it if there is room.
- `/WR`, CLK and CLKD are in the **Clock** net class, and +5V and GND in **Power**.
- **The USB serial and SD modules lie flat over the GALs,** with their ends at the top edge. That is why J2 and J3 stand where they do. Keep what is under them lower than 10 mm.
- At J5 the pads are on both faces, and end 0.5 mm from the edge.

## The scripts

```
python3 tools/build_kicad.py            # draw the four schematics again, after a change to a chip's pins
python3 tools/check_kicad.py            # compare schematics, boards, wiring doc and GALs
```

`build_kicad.py NAME --board` starts a board again from nothing. **It overwrites what has been placed and routed.** After
a change to a schematic, use KiCad's own "Update PCB from Schematic" instead. Changes made to a
schematic by hand are lost when the script draws it again, so change `tools/kicad_design.py` or `kicad_boards.py`.
