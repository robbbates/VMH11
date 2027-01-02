# The netlist

<!-- tools/build_exports.py makes this page -->

Every connection of the machine: 114 wires, and the pins that each one joins. For wiring a breadboard, or for following a line with a probe. [`wiring.md`](wiring.md) has the same by chip, and says why. KiCad's own form of it is [`vmh11-computer.net`](../kicad/computer/vmh11-computer.net), and the drawing is [`vmh11-computer-schematic.pdf`](../kicad/computer/vmh11-computer-schematic.pdf).

- **`U3 14 F0`** is pin 14 of chip U3, whose data sheet or `.pld` file calls it F0. A `/` in front of a name means that it is active when low.
- **`U11 16 [14] /CS2`:** the UART has two numbers. 16 is its pin in the PLCC-44 that the board has, and **[14] in the DIP-40** that goes on a breadboard. Those are from the data sheet, and no DIP-40 has been tried: compare them with yours.
- The flash has the same pin numbers in a PLCC-32 and in a DIP-32.
- A pin that is in none of the lists stays open.

| Chip | |
|---|---|
| U1 | PCL: the program counter, low half |
| U2 | PCH: its high half, and the jumps |
| U3 | SEQ: the sequencer |
| U4 | CTL: the control lines |
| U5 | ALUL: A and the sums, low half |
| U6 | ALUH: high half |
| U7 | MARL: the RAM address, low half |
| U8 | MARH: high half |
| U9 | The ROM: flash, 512K |
| U10 | The RAM |
| U11 | The UART |
| U12 | The reset chip |
| U13 | The MMU, an option |
| X1 | The clock |

## Power

| Wire | Joins |
|---|---|
| `+5V` | U1 24 VCC · U2 24 VCC · U3 24 VCC · U4 24 VCC · U5 24 VCC · U6 24 VCC · U7 24 VCC · U8 24 VCC · U9 31 /WE · U9 32 VCC · U10 32 VCC · U11 44 [40] VCC · U12 2 VCC · U13 3 VCC · U13 15 VCC · U13 23 VCC · U13 35 VCC · X1 14 VCC · RN1 1 · R2 1 · C1 1 · C2 1 · C3 1 · C4 1 · C5 1 · C6 1 · C7 1 · C8 1 · C9 1 · C10 1 · C11 1 · C12 1 · C13 1 · C14 1 · C15 1 · F1 2 · D1 1 · SW2 1 · SW3 1 · SW4 1 · SW5 1 · SW6 1 · SW7 1 · SW7 2 · SW7 3 · SW7 4 · SW7 5 · JP1 2 · J3 2 · J4 1 · J5 1 · J6 4 |
| `GND` | U1 12 GND · U2 12 GND · U3 12 GND · U4 12 GND · U5 12 GND · U6 12 GND · U7 12 GND · U8 12 GND · U9 16 GND · U9 22 /CE · U10 16 GND · U11 21 [19] WR2 · U11 22 [20] GND · U11 25 [22] RD2 · U11 28 [25] /ADS · U12 3 GND · U13 10 GND · U13 22 GND · U13 30 GND · U13 42 GND · X1 7 GND · Q1 1 · RN2 1 · R7 2 · R8 2 · C1 2 · C2 2 · C3 2 · C4 2 · C5 2 · C6 2 · C7 2 · C8 2 · C9 2 · C10 2 · C11 2 · C12 2 · C13 2 · C14 2 · C15 2 · D1 2 · D2 1 · SW1 2 · J1 2 · J1 3 · J2 1 · J3 1 · J4 2 · J4 19 · J4 22 · J5 2 · J5 19 · J5 22 · J6 2 · J6 10 |
| `LED_A` | R2 2 · D2 2 |
| `VIN` | F1 1 · J1 1 |

## The data bus

| Wire | Joins |
|---|---|
| `D0` | U1 11 D0 · U2 11 D0 · U3 11 D0 · U5 8 D0 · U5 17 Q0 · U7 11 D0 · U8 10 D0 · U9 13 DQ0 · U10 13 DQ0 · U11 2 [1] D0 · U13 24 D0 · J4 3 · J5 3 |
| `D1` | U1 10 D1 · U2 10 D1 · U3 10 D1 · U5 9 D1 · U5 16 Q1 · U7 10 D1 · U8 9 D1 · U9 14 DQ1 · U10 14 DQ1 · U11 3 [2] D1 · U13 25 D1 · J4 5 · J5 5 |
| `D2` | U1 9 D2 · U2 9 D2 · U3 9 D2 · U5 6 D2 · U5 20 Q2 · U7 9 D2 · U8 8 D2 · U9 15 DQ2 · U10 15 DQ2 · U11 4 [3] D2 · U13 26 D2 · J4 7 · J5 7 |
| `D3` | U1 8 D3 · U2 8 D3 · U3 8 D3 · U5 4 D3 · U5 21 Q3 · U7 8 D3 · U8 7 D3 · U9 17 DQ3 · U10 17 DQ3 · U11 5 [4] D3 · U13 27 D3 · J4 9 · J5 9 |
| `D4` | U1 7 D4 · U2 7 D4 · U3 7 D4 · U5 3 D4 · U6 9 D4 · U6 20 Q4 · U7 7 D4 · U8 6 D4 · U9 18 DQ4 · U10 18 DQ4 · U11 6 [5] D4 · U13 28 D4 · J4 11 · J5 11 |
| `D5` | U1 6 D5 · U3 6 D5 · U6 8 D5 · U6 17 Q5 · U7 6 D5 · U8 5 D5 · U9 19 DQ5 · U10 19 DQ5 · U11 7 [6] D5 · U13 29 D5 · J4 13 · J5 13 |
| `D6` | U1 5 D6 · U3 5 D6 · U6 5 D6 · U6 21 Q6 · U7 5 D6 · U8 4 D6 · U9 20 DQ6 · U10 20 DQ6 · U11 8 [7] D6 · J4 15 · J5 15 |
| `D7` | U1 4 D7 · U3 4 D7 · U6 4 D7 · U6 16 Q7 · U7 4 D7 · U8 3 D7 · U9 21 DQ7 · U10 21 DQ7 · U11 9 [8] D7 · U13 33 D7 · J4 17 · J5 17 |

## The program counter, to the ROM

| Wire | Joins |
|---|---|
| `PC0` | U1 14 PC0 · U9 12 A0 |
| `PC1` | U1 15 PC1 · U9 11 A1 |
| `PC2` | U1 16 PC2 · U9 10 A2 |
| `PC3` | U1 17 PC3 · U9 9 A3 |
| `PC4` | U1 18 PC4 · U9 8 A4 |
| `PC5` | U1 19 PC5 · U9 7 A5 |
| `PC6` | U1 20 PC6 · U9 6 A6 |
| `PC7` | U1 21 PC7 · U9 5 A7 |
| `PC8` | U2 22 PC8 · U9 27 A8 |
| `PC9` | U2 21 PC9 · U9 26 A9 |
| `PC10` | U2 20 PC10 · U9 23 A10 |
| `PC11` | U2 19 PC11 · U9 25 A11 |
| `PC12` | U2 18 PC12 · U9 4 A12 |
| `PC13` | U2 17 PC13 · U9 28 A13 |

## The RAM address

| Wire | Joins |
|---|---|
| `A0` | U7 14 A0 · U10 12 A0 · U11 31 [28] A0 · U13 36 A0 · J4 4 · J5 4 |
| `A1` | U7 15 A1 · U10 11 A1 · U11 30 [27] A1 · U13 37 A1 · J4 6 · J5 6 |
| `A2` | U7 16 A2 · U10 10 A2 · U11 29 [26] A2 · U13 39 A2 · J4 8 · J5 8 |
| `A3` | U7 17 A3 · U10 9 A3 · U11 15 [13] CS1 · U13 40 A3 · J4 10 · J5 10 |
| `A4` | U7 18 A4 · U10 8 A4 · JP3 2 · J4 12 · J5 12 |
| `A5` | U7 19 A5 · U10 7 A5 |
| `A6` | U7 21 A6 · U10 6 A6 |
| `A7` | U7 20 A7 · U10 5 A7 |
| `A8` | U8 18 A8 · U10 27 A8 |
| `A9` | U8 17 A9 · U10 26 A9 |
| `A10` | U8 15 A10 · U10 23 A10 · U13 12 A10 |
| `A11` | U8 16 A11 · U10 25 A11 · U13 11 A11 |
| `A12` | U8 22 A12 · U10 4 A12 · U13 8 A12 |
| `A13` | U8 19 A13 · U13 6 A13 · JP4 1 |
| `A14` | U8 20 A14 · U13 5 A14 · JP4 3 |
| `A15` | U8 21 A15 · U13 2 A15 · JP4 5 |
| `RA13` | U10 28 A13 · U13 14 RA13 · JP4 2 |
| `RA14` | U10 3 A14 · U13 9 RA14 · JP4 4 |
| `RA15` | U10 31 A15 · U13 4 RA15 · JP4 6 |
| `RA16` | U10 2 A16 · U13 41 RA16 · RN2 7 |
| `RA17` | U10 30 CE2/A17 · U13 34 RA17 · RN1 8 |
| `RA18` | U10 1 NC/A18 · U13 31 RA18 · RN2 8 |

## The clock and reset

| Wire | Joins |
|---|---|
| `CLK` | U4 1 CLK · X1 8 OUT · R6 1 |
| `CLKD` | U1 1 CLKD · U2 1 CLKD · U3 1 CLKD · U5 1 CLKD · U6 1 CLKD · U7 1 CLKD · U8 1 CLKD · R1 2 |
| `CLKD_EXT` | R9 2 · J4 21 · J5 21 |
| `CLKD_OUT` | U4 21 CLKD · R1 1 · R9 1 |
| `RESET` | U11 39 [35] MR · U13 1 RESET · Q1 3 · RN1 7 · J4 20 · J5 20 |
| `/RST` | U3 3 /RST · U4 8 /RST · U12 1 /RST · Q1 2 · SW1 1 · J4 24 · J5 24 |
| `UCLK` | U11 18 [16] XIN · R6 2 |

## ROM bank switches

| Wire | Joins |
|---|---|
| `BANK0` | U9 29 A14 · U13 17 BA14 · RN2 2 · RN3 2 |
| `BANK1` | U9 3 A15 · U13 18 BA15 · RN2 3 · RN3 4 |
| `BANK2` | U9 2 A16 · U13 19 BA16 · RN2 4 · RN3 6 |
| `BANK3` | U9 30 A17 · U13 20 BA17 · RN2 5 · RN3 8 |
| `BANK4` | U9 1 A18 · U13 21 BA18 · RN2 6 · RN3 10 |
| `SWITCH0` | RN3 1 · SW2 2 · SW7 6 |
| `SWITCH1` | RN3 3 · SW3 2 · SW7 7 |
| `SWITCH2` | RN3 5 · SW4 2 · SW7 8 |
| `SWITCH3` | RN3 7 · SW5 2 · SW7 9 |
| `SWITCH4` | RN3 9 · SW6 2 · SW7 10 |

## Control, between the chips

| Wire | Joins |
|---|---|
| `A_LD` | U4 19 A_LD · U5 11 A_LD · U6 13 A_LD |
| `/A_OE` | U4 20 /A_OE · U5 2 /A_OE · U6 23 /A_OE |
| `C4` | U5 19 C4 · U6 11 C4 |
| `CARRY` | U7 23 CARRY · U8 11 CARRY |
| `CY` | U5 13 CY · U6 15 CY |
| `F0` | U3 14 F0 · U5 10 F0 · U6 7 F0 |
| `F1` | U3 15 F1 · U5 7 F1 · U6 6 F1 |
| `F2` | U3 22 F2 · U5 5 F2 · U6 3 F2 |
| `H5X` | U7 22 H5X · U8 2 H5X |
| `INTR` | U3 2 INTR · U11 33 [30] INTR |
| `IO` | U8 14 IO · U10 22 /CE · U11 14 [12] CS0 · U13 16 IO · J4 14 · J5 14 |
| `MARH_LD` | U4 16 MARH_LD · U7 13 MARH_LD · U8 13 MARH_LD |
| `MARL_LD` | U4 17 MARL_LD · U7 2 MARL_LD · U8 23 MARL_LD |
| `MAR_CNT` | U4 18 MAR_CNT · U7 3 MAR_CNT |
| `P4` | U1 23 P4 · U2 2 P4 |
| `P5` | U2 13 P5 · U3 23 P5 |
| `PCC` | U1 22 PCC · U2 3 PCC |
| `PC_LD` | U1 2 PC_LD · U2 4 PC_LD · U4 23 PC_LD |
| `/RD` | U1 13 /RD · U2 6 /RD · U4 15 /RD · U10 24 /OE · U11 24 [21] /RD1 · J4 16 · J5 16 |
| `/ROM_OE` | U1 3 /ROM_OE · U4 22 /ROM_OE · U9 24 /OE |
| `S0` | U3 21 S0 · U4 2 S0 · U5 14 S0 · U6 10 S0 |
| `S1` | U2 5 S1 · U3 19 S1 · U4 3 S1 |
| `S2` | U3 20 S2 · U4 4 S2 |
| `S3` | U3 17 S3 · U4 5 S3 |
| `S4` | U3 18 S4 · U4 6 S4 |
| `S5` | U3 16 S5 · U4 7 S5 |
| `T` | U4 11 T · U6 19 T |
| `/WR` | U4 14 /WR · U10 29 /WE · U11 20 [18] /WR1 · U13 43 /WR · J4 18 · J5 18 |
| `ZL` | U5 23 ZL · U6 2 ZL |

## The UART, the serial cable and the SD card

| Wire | Joins |
|---|---|
| `BAUD` | U11 10 [9] RCLK · U11 17 [15] /BAUDOUT |
| `CABLE_5V` | JP1 1 · J2 3 |
| `CABLE_/CTS` | JP2 1 · J2 2 |
| `CABLE_/RTS` | JP2 3 · J2 6 |
| `/CTS` | U11 40 [36] /CTS · R7 1 · JP2 4 · TP1 1 |
| `/DCD` | U11 42 [38] /DCD · RN1 5 · J3 3 |
| `/DSR` | U11 41 [37] /DSR · RN1 4 |
| `/DTR` | U11 37 [33] /DTR · J3 4 |
| `/IRQ` | U3 13 /IRQ · RN1 3 · J4 23 · J5 23 |
| `/OUT1` | U11 38 [34] /OUT1 · J3 5 |
| `/OUT2` | U11 35 [31] /OUT2 · J3 6 |
| `/RI` | U11 43 [39] /RI · RN1 6 |
| `/RTS` | U11 36 [32] /RTS · JP2 2 |
| `SIN` | U11 11 [10] SIN · RN1 2 · J2 4 |
| `SOUT` | U11 13 [11] SOUT · J2 5 |
| `/UART_CS2` | U11 16 [14] /CS2 · R8 1 · JP3 1 |

## To program the MMU

| Wire | Joins |
|---|---|
| `TCK` | U13 32 TCK · RN2 9 · J6 1 |
| `TDI` | U13 7 TDI · J6 9 |
| `TDO` | U13 38 TDO · J6 3 |
| `TMS` | U13 13 TMS · J6 5 |
