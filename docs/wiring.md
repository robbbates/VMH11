# Wiring

Which pin of VMH11 connects to which. Pin numbers are for the 24-pin DIP 22V10. Pin 12 is ground and pin 24 is power on all of
them. Anything not listed is not connected.

`tools/sim.py` wires the fuse files together by the names here, so its tests cover these
connections.

**The GALs' pins were chosen for the board.** A GAL takes an input on any pin, and an output can go on
any pin that has room for its products: 8 on the outer pins, 16 on the middle two. So:

- **A bit goes in across from where it comes out,** as near as the room allows: `D5` on pin 6 and `A5` on pin 19 of MARL, for one. In the ALU chips the two are the same wire.
- **The data bus has `D7` at the top** in every GAL that reads it. The ROM, the RAM and the UART have
  their pins in that order too, with the UART turned around.
- **Outputs go down their side in order too:** `PC` towards the ROM, `A` towards the RAM, and `S0` to `S5` towards CTL. Where the order is broken, a line with many products needed a
  middle pin.

The ROM, RAM and UART have their usual pins, and the equations go by name.

## The GALs

| Pin | PCL | PCH | MARL | MARH | SEQ | CTL | ALUL | ALUH |
|---|---|---|---|---|---|---|---|---|
| 1 | CLKD | CLKD | CLKD | CLKD | CLKD | CLK | CLKD | CLKD |
| 2 | PC_LD | P4 | MARL_LD | H5X | INTR | S0 | /A_OE | ZL |
| 3 | /ROM_OE | PCC | MAR_CNT | D7 | /RST | S1 | D4 | F2 |
| 4 | D7 | PC_LD | D7 | D6 | D7 | S2 | D3 | D7 |
| 5 | D6 | S1 | D6 | D5 | D6 | S3 | F2 | D6 |
| 6 | D5 | /RD | D5 | D4 | D5 | S4 | D2 | F1 |
| 7 | D4 | D4 | D4 | D3 | D4 | S5 | F1 | F0 |
| 8 | D3 | D3 | D3 | D2 | D3 | /RST | D0 | D5 |
| 9 | D2 | D2 | D2 | D1 | D2 |  | D1 | D4 |
| 10 | D1 | D1 | D1 | D0 | D1 |  | F0 | S0 |
| 11 | D0 | D0 | D0 | CARRY | D0 | T | A_LD | C4 |
| 13 | /RD | P5 | MARH_LD | MARH_LD | /IRQ |  | CY | A_LD |
| 14 | **PC0** | **P3** | **A0** | **IO** | **F0** | **/WR** | S0 | **C7** |
| 15 | **PC1** | **P2** | **A1** | **A10** | **F1** | **/RD** | **C3** | **CY** |
| 16 | **PC2** | **P1** | **A2** | **A11** | **S5** | **MARH_LD** | **D1** | **D7** |
| 17 | **PC3** | **PC13** | **A3** | **A9** | **S3** | **MARL_LD** | **D0** | **D5** |
| 18 | **PC4** | **PC12** | **A4** | **A8** | **S4** | **MAR_CNT** | **C2** | **C6** |
| 19 | **PC5** | **PC11** | **A5** | **A13** | **S1** | **A_LD** | **C4** | **T** |
| 20 | **PC6** | **PC10** | **A7** | **A14** | **S2** | **/A_OE** | **D2** | **D4** |
| 21 | **PC7** | **PC9** | **A6** | **A15** | **S0** | **CLKD** | **D3** | **D6** |
| 22 | **PCC** | **PC8** | **H5X** | **A12** | **F2** | **/ROM_OE** | **C1** | **C5** |
| 23 | **P4** | **P0** | **CARRY** | MARL_LD | **P5** | **PC_LD** | **ZL** | /A_OE |

Bold is an output. Each ALU chip meets the data bus twice: once on input pins, and once on
the outputs of A, which only drive the bus while `/A_OE` is low. The `.pld` files call those Q0 to Q7.

**Where the step's number goes.** S0 to S5 all go to CTL. Two go further:

| | Also to | Because |
|---|---|---|
| S0 | ALUL, ALUH | It tells `opS`, INC and DEC from a plain op |
| S1 | PCH | With PC_LD it says that there was no page before this byte: a short jump if ROM talks, and a DISP if RAM does |

SEQ has one line to PCH that has nothing to do with steps: P5, the sixth bit of a jump's page.

Some signals never get far. C4, CY and ZL only join the two ALU chips, CARRY and H5X the two MAR chips, and PCC and
P4 the two PC chips. C1-C3, C5-C7 and P0 to P3 do not leave their chip at all.

## ROM: SST39SF040-55, in a PLCC-32

It sits in a socket, so that it can come out to be programmed. **The pin numbers are those of the 32-pin DIP.** 55 ns is what the [timing](hardware.md#timing) is worked out for.

| Signal | Connects to |
|---|---|
| A0-A13 | PC0-PC13 |
| A14, A15, A16, A17, A18 | The five ROM bank switches, +1, +2, +4, +8 and +16, each with 10k to ground (RN2). A closed switch joins its line to power, through 2.2k (RN3) |
| D0-D7 | Data bus |
| /OE | /ROM_OE |
| /CE | Ground |
| /WE | Power |

The switches choose one of 32 ROM banks of 16K. Each is a whole ROM of its own, starting at
`$0000`, and a program cannot tell which one it is in. To change, hold reset, set the switches,
and let go. Changing them while a program runs only crashes it. Their lines never change while
the machine runs, so they add nothing to the timing. **The 2.2k is there for [the MMU](boards.md#the-mmu-more-memory-and-the-rom-bank-by-software),** an option that can
overrule the switches. Without it a closed switch gives 4.1 V, and 2 V is enough.

| A18 (+16) | A17 (+8) | A16 (+4) | A15 (+2) | A14 (+1) | ROM bank | Address in the flash |
|---|---|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 0 | 0: [B8Script](https://github.com/robbbates/B8Script) | `$00000` |
| 0 | 0 | 0 | 0 | 1 | 1: BASIC | `$04000` |
| 0 | 0 | 0 | 1 | 0 | 2: Smalltalk | `$08000` |
| 0 | 0 | 0 | 1 | 1 | 3: UCSD Pascal | `$0C000` |
| 0 | 0 | 1 | 0 | 0 | 4: Lisp | `$10000` |
| 0 | 0 | 1 | 0 | 1 | 5: Forth | `$14000` |
| 0 | 0 | 1 | 1 | 0 | 6: Prolog | `$18000` |
| 0 | 1 | 0 | 0 | 0 | 8: an RCA 1802: the ELF, Elf/OS, the Studio II | `$20000` |
| 0 | 1 | 0 | 0 | 1 | 9: CP/M on a Z80 | `$24000` |
| 0 | 1 | 0 | 1 | 0 | 10: FLEX on a 6809 | `$28000` |
| 0 | 1 | 0 | 1 | 1 | 11: an Apple 1, a KIM-1, a PET or CP/M-65 | `$2C000` |
| 0 | 1 | 1 | 0 | 0 | 12: empty | `$30000` |
| 0 | 1 | 1 | 0 | 1 | 13: OS/8 on a PDP-8 | `$34000` |
| 0 | 1 | 1 | 1 | 0 | 14: a PDP-11 | `$38000` |
| 0 | 1 | 1 | 1 | 1 | 15: a ZX81 | `$3C000` |
| 1 | 0 | 0 | 0 | 0 | 16: Zork, and other adventures | `$40000` |
| 1 | 0 | 0 | 0 | 1 | 17: CHIP-8 | `$44000` |
| 1 | 0 | 0 | 1 | 0 | 18: chess | `$48000` |
| 1 | 0 | 0 | 1 | 1 | 19: Reversi | `$4C000` |
| 1 | 0 | 1 | 0 | 0 | 20: a RISC-V, for programs in C | `$50000` |
| 1 | 1 | 0 | 0 | 0 | 24: the file manager | `$60000` |
| 1 | 1 | 0 | 0 | 1 | 25: benchmarks | `$64000` |
| 1 | 1 | 0 | 1 | 0 | 26: the text editor | `$68000` |
| 1 | 1 | 0 | 1 | 1 | 27: the spreadsheet | `$6C000` |
| 1 | 1 | 1 | 0 | 0 | 28: the calculator | `$70000` |
| 1 | 1 | 1 | 0 | 1 | 29: the terminal, for a card with a modem | `$74000` |
| 1 | 1 | 1 | 1 | 1 | 31: the test ROM | `$7C000` |
| | | | | | n | `$4000` x n |

**This is `flash.bin`.** A new board begins with `power-up.bin`, where the test ROM is 28, and 29 to 31 are [the free runs](power-up.md#1-the-free-runs).

The top two lines choose a shelf of eight: languages, computers, games, and the workshop.

`tools/make_flash.py` puts up to 32 ROM images into one file at these addresses. A ROM of 8K goes in the lower half of its ROM bank. With no
switches at all, tie the five lines to ground: that is ROM bank 0.

An SST39SF010A, of 128K, fits the same socket. It has nothing on A17 and A18, and so eight ROM banks: the languages' shelf, whatever the top two toggles say. A 70 ns flash would do too, with 13 ns to spare in place of 28.

## RAM: 128K x 8 SRAM, half used

| Signal | Connects to |
|---|---|
| A0-A12 | A0-A12 |
| A13, A14, A15 | A13, A14, A15, through the three jumpers JP4, or through [the MMU](boards.md#the-mmu-more-memory-and-the-rom-bank-by-software) |
| A16 | 10k to ground (RN2), and the MMU |
| D0-D7 | Data bus |
| /OE | /RD |
| /WE | /WR |
| /CE | IO (high at `$FEF0` to `$FEFF`, which turns RAM off) |
| Second chip enable, pin 30. In a 512K chip it is A17 | 10k to power (RN1), and the MMU |
| Pin 1, which has nothing inside. In a 512K chip it is A18 | 10k to ground (RN2), and the MMU |

## UART: TL16C550CFN, in a PLCC-44

It sits in a socket. **Its pin numbers are not those of the 40-pin DIP.** They are in [the list below](#the-uarts-pins).

| Signal | Connects to |
|---|---|
| A0-A2 | A0-A2 |
| D0-D7 | Data bus |
| CS0 | IO |
| CS1 | A3 |
| /CS2 | 10k to ground (R8). **That is the usual place.** The jumper WIDE IO (JP3) joins it to A4 |
| /RD1 | /RD |
| RD2 | Ground |
| /WR1 | /WR |
| WR2 | Ground |
| /ADS | Ground |
| MR | RESET: /RST turned upside down by Q1 |
| XIN | CLK, through 33 ohms (R6) |
| RCLK | /BAUDOUT |
| /DCD | 10k to power, and the SD card (J3) |
| /DSR, /RI | 10k to power |
| /DTR, /OUT1, /OUT2 | The SD card (J3) |
| /CTS | 10k to ground (R7), and the cable's RTS through a jumper |
| /RTS | The cable's CTS through a jumper |

**The jumper on /CS2.** With nothing on it, the UART answers wherever IO and A3 are on: `$FEF8` to `$FEFF`. Joined to A4, it is for GALs that make IO 32 addresses wide. Then
the UART would be at `$FEE8` to `$FEEF` only, and 24 addresses would be free for other things. The board is the same for both.

The interpreter sets it to **115,200 baud**, 8 bits, no parity, from 7.3728 MHz at XIN: a divisor
of 4. It also turns the FIFOs on, so that 16 characters can wait to be read. A character comes every
640 steps, and a program can be busy for longer than that.

**Flow control is on too,** and the TL16C550C does it with no more code. With 8 characters waiting it
raises /RTS, which tells the terminal to stop, and when they have all been read it lowers it again.
It also stops sending while /CTS is high. A plain 16550 cannot do this: it has to be a TL16C550C.

For another speed, the divisor is
460,800 / baud: 48 is 9600.

### The UART's pins

From the pin table of TI's datasheet, SLLS177I, for the FN package. Pins 1, 12, 23 and 34 are not connected inside.

| Pins | |
|---|---|
| 2 to 9 | D0 to D7 |
| 10, 11, 13 | RCLK, SIN, SOUT |
| 14, 15, 16 | CS0, CS1, /CS2 |
| 17, 18, 19 | /BAUDOUT, XIN, XOUT |
| 20, 21, 22 | /WR1, WR2, ground |
| 24, 25, 26, 27, 28 | /RD1, RD2, DDIS, /TXRDY, /ADS |
| 29, 30, 31 | A2, A1, A0 |
| 32, 33 | /RXRDY, INTRPT. INTRPT goes to SEQ. No ROM turns it on |
| 35, 36, 37, 38 | /OUT2, /RTS, /DTR, /OUT1 |
| 39 | MR |
| 40, 41, 42, 43 | /CTS, /DSR, /DCD, /RI |
| 44 | Power |

## J3: the SD card

The UART has four pins out and four in beside its serial line. Flow control has /RTS and /CTS. Four of
the others go to J3 with power, in the order of the common micro SD module.
[`sd-card.md`](sd-card.md#wiring-a-module-to-j3) has the module's side.

| J3 | Module | UART | A program reaches it through |
|---|---|---|---|
| 1 | GND | | |
| 2 | VCC | +5V | |
| 3 | MISO | /DCD, in | Bit 7 of the modem status register, `$FE` |
| 4 | MOSI | /DTR, out | Bit 0 of `MCR`, `$FC` |
| 5 | SCK | /OUT1, out | Bit 2 of `MCR` |
| 6 | CS | /OUT2, out | Bit 3 of `MCR` |

/DSR and /RI, bits 5 and 6 of `$FE`, are not used and go only to their 10k resistors in RN1.

Each pin is upside down: a 1 in its bit puts an output pin low, and an input pin that is low
reads as 1. The three inputs have 10k to power (RN1), so with nothing on them they read 0.
`MCR` also holds flow control: a program that changes an output must keep `$22` in it, so it
stores `$22` and its own bits together. All three outputs are high after a reset.

## The expansion header

J4, a 2 x 12 header, for a chip of your own at `$FEF0` to `$FEF7`. [The panel](panel.md), with keys and digits, takes `$FEF0`. J5, at the board's edge, is the same once more, as pads: [another board](boards.md) is soldered on there.

| Pin | | Pin | |
|---|---|---|---|
| 1 | +5V | 2 | GND |
| 3 | D0 | 4 | A0 |
| 5 | D1 | 6 | A1 |
| 7 | D2 | 8 | A2 |
| 9 | D3 | 10 | A3 |
| 11 | D4 | 12 | A4 |
| 13 | D5 | 14 | IO: high at `$FEF0` to `$FEFF`. With A3 low it means this header |
| 15 | D6 | 16 | /RD |
| 17 | D7 | 18 | /WR |
| 19 | GND | 20 | RESET: high during a reset |
| 21 | CLKD, through R9 | 22 | GND |
| 23 | /IRQ | 24 | /RST: pull it low for a reset |

**CLKD is the machine's own clock,** 7.3728 MHz: MAR and PC change just after it rises, and `/WR` ends there. R9 keeps the wire out here from upsetting the clock of the
seven GALs. A chip here can count it: that is a timer, which VMH11 has none of.

**/IRQ is for asking to be heard.** It is high, by 10k in RN1, and a chip pulls it low with an open-drain output, so several can share it. It ends at SEQ's pin 13.
**While it is low, an `LMPD` with `JNZ` or `JNC` does not go,** and the program runs on behind it. So a ROM has to be written for it: today's would think that
the pointer into the program had come to a new page. A chip that changes it with CLKD changes it just after the clock rises, so it stands still by the time that SEQ looks.

A second UART fits: CS0 to IO, CS1 to A4, /CS2 to A3, and its clock from CLKD, for 7.3728 MHz makes every usual baud rate. A chip here must let go of the bus when `/RD` goes high,
and take a byte from it when `/WR` does.

## Reset and clock

A DS1813-5 reset chip holds /RST low for about 150 ms after power comes up, and again after its
button is pressed. /RST goes to SEQ and to CTL, and to no other GAL. The UART wants its reset active high, so a
2N7000 transistor (Q1) with a 10k pull-up (in RN1) turns /RST upside down for its MR pin.

**In CTL it does one thing: while /RST is low, nobody writes.** Reset clears SEQ's six bits at once, but not to the nanosecond, and in between they can
spell a step that writes. That could have put a sliver on /WR and spoilt a byte of RAM, which a reset is meant to keep. /RST gets to CTL before
SEQ's outputs move. `tools/test_gals.py` tries every number.

**INTR and /IRQ ask to be heard.** The UART's interrupt line goes to pin 2 of SEQ, and the expansion header's to pin 13. An `LMPD JNZ` or `LMPD JNC` that is about to go
looks at both, [at no cost in steps](hardware.md#jumps). Nothing asks today. With a chip that does, the emulated processors could have interrupts. **They go to SEQ and not to CTL,** for they change at any
moment. A register of SEQ's looks once, at the clock's edge. If the two steps that can follow differ in one bit, whatever it caught is one of the two.

/RST can end at any moment, even just as the clock rises, and then one register may catch that
edge while another misses it. So that this cannot matter:

- **Reset clears SEQ to 0, which is a step of its own, RESET.** The ROM is silent there. CTL turns PC_LD on while nobody talks, which happens in no other step, and
  the two PC chips take it as "become 0". So the clock clears PC, and has 150 ms to do it in.
- **The step after it, WAKE, differs in one bit only.** Whatever SEQ catches of the first edge, it is in RESET or in WAKE, and both clear PC.
- **Then comes a FETCH,** at a clock edge like any other, with PC at address 0.

Nothing else is reset. The program sets every other register before it is used.
`tools/test_gals.py` lets go of reset 300 times at random, and checks this each time.

One 7.3728 MHz oscillator runs everything. Its CLK goes to pin 1 of CTL, and through a 33 ohm
resistor of its own (R6) to the UART's XIN. CTL passes it on from pin 21 as CLKD, through a 33 ohm resistor, to pin 1 of the other seven GALs. That keeps the end of a write in step
with the registers: see [One step](hardware.md#one-step).
The UART only makes its baud rate from XIN, so it does not matter that its clock is not in step.

How fast CLK can run is worked out under [Timing](hardware.md#timing). ALUL and ALUH should be 10 ns GALs. The other
six can be 15 ns. (All eight at 15 ns just fit, on paper.)
