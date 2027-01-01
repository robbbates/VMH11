# Every fault, and what it looks like

Made by `tools/faults.py` from what `tools/break.py` finds, so don't change it by hand. [`power-up.md`](power-up.md) is the guide, and
has the short list. This is the long one, for when you want to know what a certain wire would do.

Every wire, stuck low and stuck high. Every leg of every chip, cut. Every two pins that are side by side, joined, and every two pads of the PLCC sockets and of J4
that are next to each other. Every chip left out, and every two GALs in each other's sockets. WIDE IO fitted, and a chip on the header that doesn't let go of the bus. **One at a time, on the board as the eight fuse files make it.** Each climbs the ladder of the guide, and stops at the first
step that isn't right.

| | Tried | Found | Named | Narrowed | Misled | Not found |
|---|---|---|---|---|---|---|
| A wire stuck low or high | 200 | 186 | 174 | 12 | 0 | 14 |
| A leg cut, and what floats reads 0, or 1 | 520 | 489 | 412 | 66 | 11 | 31 |
| Two pins side by side joined, and low wins, or high | 710 | 683 | 633 | 40 | 10 | 27 |
| A chip left out | 11 | 11 | 9 | 2 | 0 | 0 |
| Two GALs in each other's sockets | 28 | 28 | 25 | 1 | 2 | 0 |
| Something wrong on the header | 7 | 7 | 7 | 0 | 0 | 0 |
| **All** | **1,476** | **1,404** | **1,260** | **121** | **23** | **72** |

- **Named:** what the guide says to look at for that sign holds the fault: the wire that is broken, or the chip whose leg it is.
- **Narrowed,** marked (?): nothing says which, but it is right to look at the chips that went in at that step.
- **Misled,** marked **wrong place**: the guide sends you to something else first. [What they are](power-up.md#what-nothing-here-finds).
- **Not found:** the machine passes everything. [Why, and what does find them](power-up.md#what-nothing-here-finds).

**The joined pins are counted as if step 0 had been left out.** The meter, from pin to pin on the empty sockets, finds every one that is on the board, and names it.

**A chip turned round in its socket is not here,** for the simulator can't do that. A PLCC doesn't go in turned. A DIP that is turned has its power the wrong way round, and gets hot: look at the current.

| Step | First seen there |
|---|---|
| 1a | 576 |
| 1b | 142 |
| 1c | 236 |
| 1d | 97 |
| 2 | 211 |
| 3-5 | 107 |
| k, f | 12 |
| Every toggle off | 16 |
| 7, the header | 7 |
| Not at all | 72 |

**How the untidy things are treated.** A leg that is cut reads 0 in one run and 1 in the other, and stays there. The bus keeps its last level while nobody drives it.
Where two outputs fight, low wins in one run and high in the other. A real chip can do either, and change its mind, so what you see may be a
mixture of the two columns. There are no delays: a chip that is too slow is not here at all.

**How to read it:** the step where it is first seen, in bold, and what is seen there. In step 1 that is the first line of the guide's list that is wrong. In step 2 it is the letter that
comes for ever, and where the program stops: the page on `PC8` to `PC13`, and `PC7` to `PC4`.

## A wire stuck

| Wire | Stuck low | Stuck high |
|---|---|---|
| `A0` | **1c** A0: low | **1c** A0: high |
| `A1` | **1c** A1: low | **1c** A1: high |
| `A10` | **1c** A10: low | **1c** A10: high |
| `A11` | **1c** A11: low | **1c** A11: high |
| `A12` | **1c** A12: low | **1c** A12: high |
| `A13` | **1c** A13: low | **1c** A13: high |
| `A14` | **1c** A14: low | **1c** A14: high |
| `A15` | **1c** A15: low | **1c** A15: high |
| `A2` | **1c** A2: low | **1c** A2: high |
| `A3` | **1c** A3: low | **1c** A3: high |
| `A4` | **1c** A4: low | **1c** A4: high |
| `A5` | **1c** A5: low | **1c** A5: high |
| `A6` | **1c** A6: low | **1c** A6: high |
| `A7` | **1c** A7: low | **1c** A7: high |
| `A8` | **1c** A8: low | **1c** A8: high |
| `A9` | **1c** A9: low | **1c** A9: high |
| `A_LD` | **1b** A_LD: low | **1a** A_LD: high |
| `A_OE` | **1a** A_OE: low | **1d** A_OE: high |
| `C1` | **2** A again and again; stops on page $02, PC7-4 = 5 | **2** U, and then a mess, round and round (?) |
| `C2` | **2** A again and again; stops on page $02, PC7-4 = 5 | **2** U, and then a mess, round and round (?) |
| `C3` | **2** A again and again; stops on page $02, PC7-4 = 5 | **2** U, and then a mess, round and round (?) |
| `C4` | **2** A again and again; stops on page $02, PC7-4 = 5 | **2** U, and then a mess, round and round (?) |
| `C5` | **2** A again and again; stops on page $02, PC7-4 = 5 | **2** U, and then a mess (?) |
| `C6` | **2** A again and again; stops on page $02, PC7-4 = 5 | **2** nothing on the terminal (?) |
| `C7` | **2** A again and again; stops on page $02, PC7-4 = 5 | **2** nothing on the terminal (?) |
| `CARRY` | **1c** CARRY: low | **1c** CARRY: high |
| `CLK` | **1a** CLK: does not move, or not as it should | the same |
| `CLKD` | **1a** CLKD: does not move, or not as it should | the same |
| `CY` | **2** Y again and again; stops on page $02, PC7-4 = 6 | the same |
| `D0` | **1b** D0: low | **1a** ROM_OE: the wrong frequency, and D0: high |
| `D1` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1b** D1: high |
| `D2` | **1b** D2: low | **1a** ROM_OE: the wrong frequency, and D2: high |
| `D3` | **1a** D3: low | **1b** D3: high |
| `D4` | **1a** D4: low | **1b** D4: high |
| `D5` | **1b** D5: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| `D6` | **1a** ROM_OE: the wrong frequency, and D6: low | **1b** D6: high |
| `D7` | **1b** D7: low | **1a** D7: high |
| `F0` | **1a** F0: low | **1a** F0: high |
| `F1` | **1b** F1: low | **1a** F1: high |
| `F2` | **1b** F2: low | **1a** F2: high |
| `H5X` | **1c** H5X: low | **1c** H5X: high |
| `INTR` | not found | **3-5** 4 The machine: LMPD. U3, U4 |
| `IO` | **1c** IO: low | **1c** IO: high |
| `IRQ` | **3-5** 4 The machine: LMPD. U3, U4 | not found |
| `MARH_LD` | **1d** MARH_LD: low | **1a** MARH_LD: high |
| `MARL_LD` | **1a** MARL_LD: low | **1a** MARL_LD: high |
| `MAR_CNT` | **1a** MAR_CNT: low | **1b** MAR_CNT: high |
| `P0` | **1b** P0: low | **1a** P0: high |
| `P1` | **1a** P1: low | **1b** P1: high |
| `P2` | **1b** P2: low | **1a** P2: high |
| `P3` | **1a** P3: low | **1b** P3: high |
| `P4` | **1a** P4: low | **1b** P4: high |
| `P5` | **1b** P5: low | **1a** P5: high |
| `PC0` | **1a** PC0: low | **1a** PC0: high |
| `PC1` | **1a** PC1: low | **1a** PC1: high |
| `PC10` | **1a** PC10: low | **1a** PC10: high |
| `PC11` | **1a** PC11: low | **1a** PC11: high |
| `PC12` | **1a** PC12: low | **1a** PC12: high |
| `PC13` | **1a** PC13: low | **1a** PC13: high |
| `PC2` | **1a** PC2: low | **1a** PC2: high |
| `PC3` | **1a** PC3: low | **1a** PC3: high |
| `PC4` | **1a** PC4: low | **1a** PC4: high |
| `PC5` | **1a** PC5: low | **1a** PC5: high |
| `PC6` | **1a** PC6: low | **1a** PC6: high |
| `PC7` | **1a** PC7: low | **1a** PC7: high |
| `PC8` | **1a** PC8: low | **1a** PC8: high |
| `PC9` | **1a** PC9: low | **1a** PC9: high |
| `PCC` | **1a** PCC: low | **1a** PCC: high |
| `PC_LD` | **1d** PC13: under 1 kHz: it never jumps | **1a** PC0 to PC5: all still |
| `RD` | **1a** RD: low | **1a** RD: high |
| `ROM_OE` | **1a** ROM_OE: low, and S0 to S5 are right | **1a** ROM_OE: high, and some of S0 to S5 move |
| `RST` | **1a** RST: low | **1a** RST: the reset button changes nothing |
| `S0` | **1a** S0: low | **1a** S0: high |
| `S1` | **1a** S1: low | **1a** ROM_OE: high, and some of S0 to S5 move |
| `S2` | **1a** S2: low | **1a** ROM_OE: low, S0 to S5 are wrong too, and D1 is high |
| `S3` | **1a** ROM_OE: high, and some of S0 to S5 move | **1b** D0 to D7: all wrong, and all alike |
| `S4` | **1a** ROM_OE: high, and some of S0 to S5 move | **1d** PC13: under 1 kHz: it never jumps |
| `S5` | **1a** S5: low | **1a** ROM_OE: high, and some of S0 to S5 move |
| `T` | **2** J again and again; stops on page $02, PC7-4 = 0 | **2** U, and then a mess, round and round (?) |
| `WR` | **1a** WR: low | **1d** WR: high |
| `ZL` | **2** U, and then a mess, round and round (?) | **2** J again and again; stops on page $02, PC7-4 = 0 |
| `BANK0` | **1a** BANK0: low | **1b** BANK0: high |
| `BANK1` | **1a** BANK1: low | **1d** PC13: 225 Hz, and A0: 1.8432 MHz |
| `BANK2` | **1a** BANK2: low | **Every toggle off** all of that is good, but with every toggle off there is no `>` |
| `BANK3` | **1a** BANK3: low | **Every toggle off** all of that is good, but with every toggle off there is no `>` |
| `BANK4` | **1a** BANK4: low | **Every toggle off** all of that is good, but with every toggle off there is no `>` |
| `BAUD` | **3-5** 5 The serial line: nothing comes back. U11 | the same |
| `CTS` | not found | **3-5** Note: /CTS is high. The other ROMs would wait for ever. JP2, R7 |
| `DCD` | **3-5** Note: /DCD is low. At rest J3 pin 3 is high: U11 pin 42, RN1 | not found |
| `DSR` | **3-5** Note: /DSR or /RI is low. RN1, U11 pins 41 43 38 | not found |
| `DTR` | not found | the same |
| `OUT1` | not found | the same |
| `OUT2` | not found | the same |
| `RESET` | not found | **2** nothing on the terminal (?) |
| `RI` | **3-5** Note: /DSR or /RI is low. RN1, U11 pins 41 43 38 | not found |
| `RTS` | **k, f** letters are lost, typed or pasted fast | **k, f** the menu does not hear a key |
| `SIN` | **k, f** the menu does not hear a key | the same |
| `SOUT` | **2** nothing on the terminal (?) | the same |
| `UART_CS2` | not found | **2** nothing; stops on page $12, PC7-4 = 0 |
| `UCLK` | **2** nothing; stops on page $12, PC7-4 = 2 | the same |

## A leg cut

| Leg | It reads 0 | It reads 1 |
|---|---|---|
| U3 1, `CLKD` | **1a** ROM_OE: high, and S0 to S5 all still | the same |
| U3 2, `INTR` | not found | **3-5** 4 The machine: LMPD. U3, U4 |
| U3 3, `RST` | **1a** ROM_OE: high, and S0 to S5 all still | **1a** RST: the reset button changes nothing |
| U3 4, `D7` | **3-5** H again and again; stops on page $22, PC7-4 = 0 (**wrong place**) | **1a** S1: low |
| U3 5, `D6` | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly | **1b** D0 to D7: all wrong, and some like others |
| U3 6, `D5` | **1b** P5: low | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly |
| U3 7, `D4` | **1a** S0: low | **1b** D0 to D7: all wrong, and some like others |
| U3 8, `D3` | **1a** S0: low | **1d** S0: the wrong frequency |
| U3 9, `D2` | **1b** F2: low | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly |
| U3 10, `D1` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1b** F1: high |
| U3 11, `D0` | **1b** F0: low | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly |
| U3 13, `IRQ` | **3-5** 4 The machine: LMPD. U3, U4 | not found |
| U3 14, `F0` | **1a** F0: low | **1a** F0: high |
| U3 15, `F1` | **1b** F1: low | **1a** F1: high |
| U3 16, `S5` | **1a** S5: low | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly |
| U3 17, `S3` | **1a** S0: low | **1b** 6 data lines: the wrong frequency |
| U3 18, `S4` | **1a** ROM_OE: high, and some of S0 to S5 move | **1d** PC13: under 1 kHz: it never jumps |
| U3 19, `S1` | **1a** S1: low | **1a** ROM_OE: high, and some of S0 to S5 move |
| U3 20, `S2` | **1a** S2: low | **1a** ROM_OE: low, S0 to S5 are wrong too, and D1 is high |
| U3 21, `S0` | **1a** S0: low | **1a** S0: high |
| U3 22, `F2` | **1b** F2: low | **1a** F2: high |
| U3 23, `P5` | **1b** P5: low | **1a** P5: high |
| U1 1, `CLKD` | **1a** PC0 to PC5: all still | the same |
| U1 2, `PC_LD` | **1d** PC13: 14.7 kHz | **1a** PC0: the wrong frequency |
| U1 3, `ROM_OE` | **1a** PC0: the wrong frequency | **1a** PC0 to PC5: all still |
| U1 4, `D7` | **1d** PC13: still. Page $07 | the same |
| U1 5, `D6` | **1d** PC13: still. Page $06 | the same |
| U1 6, `D5` | **1d** PC13: still. Page $05 | the same |
| U1 7, `D4` | **1a** P4: low | **1b** P4: high |
| U1 8, `D3` | **1d** PC13: still. Page $03 | the same |
| U1 9, `D2` | **1d** PC13: 223.4 kHz | **1d** PC13: 368.6 kHz |
| U1 10, `D1` | **1d** PC13: 254.2 kHz | **1d** S0: the wrong frequency (**wrong place**) |
| U1 11, `D0` | **1d** PC13: 273.1 kHz | the same |
| U1 13, `RD` | not found | **3-5** words, and then a mess, round and round (**wrong place**) |
| U1 14, `PC0` | **1a** PC0: low | **1a** PC0: high |
| U1 15, `PC1` | **1a** PC1: low | **1a** PC1: high |
| U1 16, `PC2` | **1a** PC2: low | **1a** PC2: high |
| U1 17, `PC3` | **1a** PC3: low | **1a** PC3: high |
| U1 18, `PC4` | **1a** PC4: low | **1a** PC4: high |
| U1 19, `PC5` | **1a** PC5: low | **1a** PC5: high |
| U1 20, `PC6` | **1a** PC6: low | **1a** PC6: high |
| U1 21, `PC7` | **1a** PC7: low | **1a** PC7: high |
| U1 22, `PCC` | **1a** PCC: low | **1a** PCC: high |
| U1 23, `P4` | **1a** P4: low | **1b** P4: high |
| U2 1, `CLKD` | **1a** PC8: low | the same |
| U2 2, `P4` | **1d** PC13: still. Page $26 | **1d** PC13: still. Page $36 |
| U2 3, `PCC` | **1a** PC8: low | **1a** PC8: the wrong frequency |
| U2 4, `PC_LD` | **1d** PC13: still. Page $0A | **1a** PC8: the wrong frequency |
| U2 5, `S1` | **2** U, and then a mess, round and round (**wrong place**) | **1d** PC13: still. Page $00 |
| U2 6, `RD` | **2** U, and then a mess (**wrong place**) | **3-5** 4 The machine: ADDS r. U3, U7 (**wrong place**) |
| U2 7, `D4` | **3-5** words, and then a mess (**wrong place**) | **3-5** 3 RAM: A1 to A15, all of them (**wrong place**) |
| U2 8, `D3` | **1a** P3: low | **1b** P3: high |
| U2 9, `D2` | **1b** P2: low | **1a** P2: high |
| U2 10, `D1` | **1a** P1: low | **1b** P1: high |
| U2 11, `D0` | **1b** P0: low | **1a** P0: high |
| U2 13, `P5` | **1d** PC13: still. Page $0B | **1d** PC13: still. Page $2B |
| U2 14, `P3` | **1a** P3: low | **1b** P3: high |
| U2 15, `P2` | **1b** P2: low | **1a** P2: high |
| U2 16, `P1` | **1a** P1: low | **1b** P1: high |
| U2 17, `PC13` | **1a** PC13: low | **1a** PC13: high |
| U2 18, `PC12` | **1a** PC12: low | **1a** PC12: high |
| U2 19, `PC11` | **1a** PC11: low | **1a** PC11: high |
| U2 20, `PC10` | **1a** PC10: low | **1a** PC10: high |
| U2 21, `PC9` | **1a** PC9: low | **1a** PC9: high |
| U2 22, `PC8` | **1a** PC8: low | **1a** PC8: high |
| U2 23, `P0` | **1b** P0: low | **1a** P0: high |
| U7 1, `CLKD` | **1c** A0: high | the same |
| U7 2, `MARL_LD` | **1c** A0: the wrong frequency | **1c** A0: high |
| U7 3, `MAR_CNT` | **1c** A0: low | **1d** A0: the wrong frequency |
| U7 4, `D7` | **1d** A7: low | **1c** A0: the wrong frequency |
| U7 5, `D6` | **1d** A6: low | **1d** A6: high |
| U7 6, `D5` | **1d** A5: low | **1c** A0: the wrong frequency |
| U7 7, `D4` | **1d** A4: low | **1d** A4: high |
| U7 8, `D3` | **1d** A3: low | **1d** A3: high |
| U7 9, `D2` | **1d** A2: low | **1d** A2: high |
| U7 10, `D1` | **2** nothing on the terminal (**wrong place**) | **1d** A2: the wrong frequency |
| U7 11, `D0` | **1d** A0: the wrong frequency | the same |
| U7 13, `MARH_LD` | **3-5** 4 The machine: NXD. U3, U4 | **1c** A0: low |
| U7 14, `A0` | **1c** A0: low | **1c** A0: high |
| U7 15, `A1` | **1c** A1: low | **1c** A1: high |
| U7 16, `A2` | **1c** A2: low | **1c** A2: high |
| U7 17, `A3` | **1c** A3: low | **1c** A3: high |
| U7 18, `A4` | **1c** A4: low | **1c** A4: high |
| U7 19, `A5` | **1c** A5: low | **1c** A5: high |
| U7 20, `A7` | **1c** A7: low | **1c** A7: high |
| U7 21, `A6` | **1c** A6: low | **1c** A6: high |
| U7 22, `H5X` | **1c** H5X: low | **1c** H5X: high |
| U7 23, `CARRY` | **1c** CARRY: low | **1c** CARRY: high |
| U8 1, `CLKD` | **1c** A8: low | the same |
| U8 2, `H5X` | **1c** IO: low | **1d** IO: moves, and should not |
| U8 3, `D7` | **1d** A15: the wrong frequency | **1d** A15: high |
| U8 4, `D6` | **1d** A14: the wrong frequency | **1d** A14: high |
| U8 5, `D5` | **1d** A13: the wrong frequency | **1d** A13: high |
| U8 6, `D4` | **1d** A12: the wrong frequency | **1d** A12: high |
| U8 7, `D3` | **1d** A11: the wrong frequency | **1d** A11: high |
| U8 8, `D2` | **1d** A10: the wrong frequency | **1d** A10: high |
| U8 9, `D1` | **1d** A9: the wrong frequency | **1d** A9: high |
| U8 10, `D0` | **1d** A8: low | **1d** A8: the wrong frequency |
| U8 11, `CARRY` | **1c** A8: low | **1c** A8: the wrong frequency |
| U8 13, `MARH_LD` | **1d** A8: low | **1c** A8: the wrong frequency |
| U8 14, `IO` | **1c** IO: low | **1c** IO: high |
| U8 15, `A10` | **1c** A10: low | **1c** A10: high |
| U8 16, `A11` | **1c** A11: low | **1c** A11: high |
| U8 17, `A9` | **1c** A9: low | **1c** A9: high |
| U8 18, `A8` | **1c** A8: low | **1c** A8: high |
| U8 19, `A13` | **1c** A13: low | **1c** A13: high |
| U8 20, `A14` | **1c** A14: low | **1c** A14: high |
| U8 21, `A15` | **1c** A15: low | **1c** A15: high |
| U8 22, `A12` | **1c** A12: low | **1c** A12: high |
| U8 23, `MARL_LD` | **1d** A9: the wrong frequency | **1c** A8: low |
| U5 1, `CLKD` | **2** U, and then a mess, round and round (?) | the same |
| U5 2, `A_OE` | **2** nothing on the terminal (?) | **2** nothing; stops on page $02, PC7-4 = 1 |
| U5 3, `D4` | **2** S again and again; stops on page $02, PC7-4 = 7 | the same |
| U5 4, `D3` | **2** U, and then a mess, round and round (?) | the same |
| U5 5, `F2` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $22, PC7-4 = 1 |
| U5 6, `D2` | **2** nothing on the terminal (?) | **2** U, and then a mess, round and round (?) |
| U5 7, `F1` | **2** 0 again and again; stops on page $02, PC7-4 = 8 | **2** U, and then a mess, round and round (?) |
| U5 8, `D0` | **2** nothing; stops on page $02, PC7-4 = 0 | **2** nothing; stops on page $02, PC7-4 = 8 |
| U5 9, `D1` | **2** U, and then a mess, round and round (?) | the same |
| U5 10, `F0` | **2** 0 again and again; stops on page $02, PC7-4 = 8 | **2** nothing on the terminal (?) |
| U5 11, `A_LD` | **2** U, and then a mess, round and round (?) | the same |
| U5 13, `CY` | **2** Y again and again; stops on page $02, PC7-4 = 6 | the same |
| U5 14, `S0` | **3-5** 3 INC or DEC is wrong. S0: U5 pin 14, U6 pin 10 | **2** U, and then a mess, round and round (?) |
| U5 15, `C3` | not found | the same |
| U5 16, `D1` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $02, PC7-4 = 9 |
| U5 17, `D0` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $02, PC7-4 = 8 |
| U5 18, `C2` | not found | the same |
| U5 19, `C4` | **2** A again and again; stops on page $02, PC7-4 = 5 | **2** U, and then a mess, round and round (?) |
| U5 20, `D2` | **2** nothing on the terminal (?) | **2** nothing; stops on page $02, PC7-4 = A |
| U5 21, `D3` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $02, PC7-4 = B |
| U5 22, `C1` | not found | the same |
| U5 23, `ZL` | **2** U, and then a mess, round and round (?) | **2** J again and again; stops on page $02, PC7-4 = 0 |
| U6 1, `CLKD` | **2** nothing on the terminal (?) | the same |
| U6 2, `ZL` | **2** U, and then a mess, round and round (?) | **2** J again and again; stops on page $02, PC7-4 = 0 |
| U6 3, `F2` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $02, PC7-4 = 0 |
| U6 4, `D7` | **2** nothing on the terminal (?) | the same |
| U6 5, `D6` | **2** U, and then a mess, round and round (?) | **2** nothing on the terminal (?) |
| U6 6, `F1` | **2** J again and again; stops on page $02, PC7-4 = 0 | **2** nothing on the terminal (?) |
| U6 7, `F0` | **2** J again and again; stops on page $02, PC7-4 = 0 | **2** U, and then a mess, round and round (?) |
| U6 8, `D5` | **2** U, and then a mess, round and round (?) | **2** U, and then a mess (?) |
| U6 9, `D4` | **2** U, and then a mess, round and round (?) | the same |
| U6 10, `S0` | **3-5** 3 INC or DEC is wrong. S0: U5 pin 14, U6 pin 10 | **2** F again and again; stops on page $02, PC7-4 = 4 |
| U6 11, `C4` | **2** A again and again; stops on page $02, PC7-4 = 5 | **2** U, and then a mess, round and round (?) |
| U6 13, `A_LD` | **2** nothing on the terminal (?) | the same |
| U6 14, `C7` | not found | the same |
| U6 15, `CY` | **2** Y again and again; stops on page $02, PC7-4 = 6 | the same |
| U6 16, `D7` | **2** nothing on the terminal (?) | **2** nothing; stops on page $02, PC7-4 = F |
| U6 17, `D5` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $02, PC7-4 = D |
| U6 18, `C6` | not found | the same |
| U6 19, `T` | **2** J again and again; stops on page $02, PC7-4 = 0 | **2** U, and then a mess, round and round (?) |
| U6 20, `D4` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $02, PC7-4 = C |
| U6 21, `D6` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $02, PC7-4 = E |
| U6 22, `C5` | not found | the same |
| U6 23, `A_OE` | **2** nothing on the terminal (?) | **2** nothing; stops on page $02, PC7-4 = 8 |
| U4 1, `CLK` | **1a** CLKD: does not move, or not as it should | the same |
| U4 2, `S0` | **1a** RD: high | **1a** MARL_LD: low |
| U4 3, `S1` | **1a** PC_LD: moves, and should not | **1a** ROM_OE: high, and some of S0 to S5 move |
| U4 4, `S2` | **1a** WR: moves, and should not | **1a** ROM_OE: low, and S0 to S5 are right |
| U4 5, `S3` | **1a** S0: low (**wrong place**) | **1b** 6 data lines: the wrong frequency |
| U4 6, `S4` | **1a** ROM_OE: high, and some of S0 to S5 move | **1d** PC13: under 1 kHz: it never jumps |
| U4 7, `S5` | **1a** MARH_LD: moves, and should not | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly |
| U4 8, `RST` | **1d** WR: high | not found |
| U4 11, `T` | **2** J again and again; stops on page $02, PC7-4 = 0 | **2** U, and then a mess, round and round (**wrong place**) |
| U4 14, `WR` | **1a** WR: low | **1d** WR: high |
| U4 15, `RD` | **1a** RD: low | **1a** RD: high |
| U4 16, `MARH_LD` | **1d** MARH_LD: low | **1a** MARH_LD: high |
| U4 17, `MARL_LD` | **1a** MARL_LD: low | **1a** MARL_LD: high |
| U4 18, `MAR_CNT` | **1a** MAR_CNT: low | **1b** MAR_CNT: high |
| U4 19, `A_LD` | **1b** A_LD: low | **1a** A_LD: high |
| U4 20, `A_OE` | **1a** A_OE: low | **1d** A_OE: high |
| U4 21, `CLKD` | **1a** CLKD: does not move, or not as it should | the same |
| U4 22, `ROM_OE` | **1a** ROM_OE: low, and S0 to S5 are right | **1a** ROM_OE: high, and some of S0 to S5 move |
| U4 23, `PC_LD` | **1d** PC13: under 1 kHz: it never jumps | **1a** PC_LD: high |
| U9 1, `BANK4` | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly | **Every toggle off** all of that is good, but with every toggle off there is no `>` |
| U9 2, `BANK2` | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly | **Every toggle off** all of that is good, but with every toggle off there is no `>` |
| U9 3, `BANK1` | **1a** PC13: 294.9 kHz: this is ROM bank 29 | **1d** PC13: 225 Hz, and A0: 1.8432 MHz |
| U9 4, `PC12` | **1d** PC13: still. Page $26 | the same |
| U9 5, `PC7` | **1d** PC13: still. Page $07 | the same |
| U9 6, `PC6` | **1d** PC13: still. Page $06 | the same |
| U9 7, `PC5` | **1d** PC13: still. Page $05 | the same |
| U9 8, `PC4` | **1b** F0: low | **1b** F0: high |
| U9 9, `PC3` | **1b** F1: low | **1b** F1: high |
| U9 10, `PC2` | **1b** F2: low | **1b** F2: high |
| U9 11, `PC1` | **1b** one data line is still, and another twice as fast | the same |
| U9 12, `PC0` | **1b** D3: high | **1b** D1 and D5: slower than the others, and alike |
| U9 13, `D0` | **1b** D0: low | **1a** ROM_OE: the wrong frequency, and D0: high |
| U9 14, `D1` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1b** D1: high |
| U9 15, `D2` | **1b** D2: low | **1a** ROM_OE: the wrong frequency, and D2: high |
| U9 17, `D3` | **1a** D3: low | **1b** D3: high |
| U9 18, `D4` | **1a** D4: low | **1b** D4: high |
| U9 19, `D5` | **1b** D5: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U9 20, `D6` | **1a** ROM_OE: the wrong frequency, and D6: low | **1b** D6: high |
| U9 21, `D7` | **1b** D7: low | **1a** D7: high |
| U9 23, `PC10` | **1d** PC13: still. Page $30 | the same |
| U9 24, `ROM_OE` | **1a** D1: high | **1a** ROM_OE: 2.4576 MHz, and all eight data lines high: an empty ROM bank |
| U9 25, `PC11` | **1d** PC13: still. Page $14 | the same |
| U9 26, `PC9` | **1d** PC13: still. Page $20 | the same |
| U9 27, `PC8` | **1d** PC13: still. Page $10 | the same |
| U9 28, `PC13` | **1d** PC13: still. Page $0B | the same |
| U9 29, `BANK0` | **1a** ROM_OE: low, and the data lines move: this is ROM bank 30 | **1b** one data line is still, and another twice as fast |
| U9 30, `BANK3` | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly | **Every toggle off** all of that is good, but with every toggle off there is no `>` |
| U10 1, `RESET` | not found | the same |
| U10 3, `A14` | **3-5** 3 RAM: A14 stuck. U10 pin 3, U8 pin 20 | the same |
| U10 4, `A12` | **3-5** 3 RAM: A12 stuck. U10 pin 4, U8 pin 22 | the same |
| U10 5, `A7` | **3-5** 3 RAM: A7 stuck. U10 pin 5, U7 pin 21 | the same |
| U10 6, `A6` | **3-5** 3 RAM: A6 stuck. U10 pin 6, U7 pin 20 | the same |
| U10 7, `A5` | **3-5** 3 RAM: A5 stuck. U10 pin 7, U7 pin 19 | the same |
| U10 8, `A4` | **3-5** 3 RAM: A4 stuck. U10 pin 8, U7 pin 18 | the same |
| U10 9, `A3` | **3-5** 3 RAM: A3 stuck. U10 pin 9, U7 pin 17 | the same |
| U10 10, `A2` | **3-5** 3 RAM: A2 stuck. U10 pin 10, U7 pin 16 | the same |
| U10 11, `A1` | **3-5** 3 RAM: A1 stuck. U10 pin 11, U7 pin 15 | the same |
| U10 12, `A0` | **3-5** 3 RAM: A0 stuck. U10 pin 12, U7 pin 14 | the same |
| U10 13, `D0` | **3-5** 3 RAM: D0 bad. U10 pin 13 | the same |
| U10 14, `D1` | **3-5** 3 RAM: D1 bad. U10 pin 14 | the same |
| U10 15, `D2` | **3-5** 3 RAM: D2 bad. U10 pin 15 | the same |
| U10 17, `D3` | **3-5** 3 RAM: D3 bad. U10 pin 17 | the same |
| U10 18, `D4` | **3-5** 3 RAM: D4 bad. U10 pin 18 | the same |
| U10 19, `D5` | **3-5** 3 RAM: D5 bad. U10 pin 19 | the same |
| U10 20, `D6` | **3-5** 3 RAM: D6 bad. U10 pin 20 | the same |
| U10 21, `D7` | **3-5** 3 RAM: D7 bad. U10 pin 21 | the same |
| U10 22, `IO` | **3-5** U, and then a mess; stops at $078x (?) | **3-5** 3 No RAM, with U10 in |
| U10 23, `A10` | **3-5** 3 RAM: A10 stuck. U10 pin 23, U8 pin 15 | the same |
| U10 24, `RD` | **3-5** nothing on the terminal (?) | **3-5** 3 No RAM, with U10 in |
| U10 25, `A11` | **3-5** 3 RAM: A11 stuck. U10 pin 25, U8 pin 16 | the same |
| U10 26, `A9` | **3-5** 3 RAM: A9 stuck. U10 pin 26, U8 pin 17 | the same |
| U10 27, `A8` | **3-5** 3 RAM: A8 stuck. U10 pin 27, U8 pin 18 | the same |
| U10 28, `A13` | **3-5** 3 RAM: A13 stuck. U10 pin 28, U8 pin 19 | the same |
| U10 29, `WR` | **3-5** 3 No RAM, with U10 in | the same |
| U10 31, `A15` | **3-5** 3 RAM: A15 stuck. U10 pin 31, U8 pin 21 | the same |
| U11 2, `D0` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $12, PC7-4 = 3 |
| U11 3, `D1` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $12, PC7-4 = 4 |
| U11 4, `D2` | **2** nothing on the terminal (?) | **2** nothing; stops on page $12, PC7-4 = 5 |
| U11 5, `D3` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $12, PC7-4 = 6 |
| U11 6, `D4` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $12, PC7-4 = 7 |
| U11 7, `D5` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $12, PC7-4 = 8 |
| U11 8, `D6` | **2** U, and then a mess, round and round (?) | **2** nothing; stops on page $12, PC7-4 = 9 |
| U11 9, `D7` | **2** nothing on the terminal (?) | **2** nothing; stops on page $12, PC7-4 = A |
| U11 10, `BAUD` | **3-5** 5 The serial line: nothing comes back. U11 | the same |
| U11 11, `SIN` | **k, f** the menu does not hear a key | the same |
| U11 13, `SOUT` | **2** nothing on the terminal (?) | the same |
| U11 14, `IO` | **2** nothing on the terminal (?) | **2** words, and then a mess, round and round (?) |
| U11 15, `A3` | **2** nothing on the terminal (?) | **2** W again and again; stops on page $22, PC7-4 = 2 |
| U11 16, `UART_CS2` | not found | **2** nothing; stops on page $12, PC7-4 = 0 |
| U11 17, `BAUD` | **3-5** 5 The serial line: nothing comes back. U11 | the same |
| U11 18, `UCLK` | **2** nothing; stops on page $12, PC7-4 = 2 | the same |
| U11 20, `WR` | **2** nothing on the terminal (?) | the same |
| U11 24, `RD` | **2** nothing on the terminal (?) | **2** R again and again; stops on page $12, PC7-4 = 0 |
| U11 29, `A2` | **2** one letter, wrong, for ever; stops on page $12, PC7-4 = 1 | **2** nothing; stops on page $12, PC7-4 = 1 |
| U11 30, `A1` | **2** nothing on the terminal (?) | **2** nothing on the terminal; stops at $078x (?) |
| U11 31, `A0` | **2** nothing on the terminal (?) | **2** nothing; stops on page $12, PC7-4 = 1 |
| U11 33, `INTR` | not found | **3-5** 4 The machine: LMPD. U3, U4 |
| U11 35, `OUT2` | not found | the same |
| U11 36, `RTS` | **k, f** letters are lost, typed or pasted fast | **k, f** the menu does not hear a key |
| U11 37, `DTR` | not found | the same |
| U11 38, `OUT1` | not found | the same |
| U11 39, `RESET` | not found | **2** nothing on the terminal (?) |
| U11 40, `CTS` | not found | **3-5** Note: /CTS is high. The other ROMs would wait for ever. JP2, R7 |
| U11 41, `DSR` | **3-5** Note: /DSR or /RI is low. RN1, U11 pins 41 43 38 | not found |
| U11 42, `DCD` | **3-5** Note: /DCD is low. At rest J3 pin 3 is high: U11 pin 42, RN1 | not found |
| U11 43, `RI` | **3-5** Note: /DSR or /RI is low. RN1, U11 pins 41 43 38 | not found |

## Two pins joined

| Pins | Low wins | High wins |
|---|---|---|
| U3 1-2, `CLKD` and `INTR` | **2** nothing on the terminal; stops at $20Ex (?) | **3-5** words, and then a mess; stops at $156x (**wrong place**) |
| U3 2-3, `INTR` and `RST` | **1a** RST: the reset button changes nothing | the same |
| U3 3-4, `RST` and `D7` | **1a** ROM_OE: high, and some of S0 to S5 move (**wrong place**) | **1a** D7: high |
| U3 4-5, `D7` and `D6` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** D7: high |
| U3 5-6, `D6` and `D5` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U3 6-7, `D5` and `D4` | **1a** D4: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U3 7-8, `D4` and `D3` | **1b** D3 and D4: slower than the others, and alike | **1b** D0 to D7: all wrong, and some like others |
| U3 8-9, `D3` and `D2` | **1a** D3: low | **1a** ROM_OE: the wrong frequency, and D2: high |
| U3 9-10, `D2` and `D1` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D2: high |
| U3 10-11, `D1` and `D0` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D0: high |
| U3 11-12, `D0` and `GND` | **1b** D0: low | the same |
| U3 13-14, `IRQ` and `F0` | not found | the same |
| U3 14-15, `F0` and `F1` | **1a** F0: low | **1a** F1: moves, and should not |
| U3 15-16, `F1` and `S5` | **1a** S5: low | **1a** F1: moves, and should not |
| U3 16-17, `S5` and `S3` | **1a** ROM_OE: high, and some of S0 to S5 move | the same |
| U3 17-18, `S3` and `S4` | **1b** S4: moves, and should not | **1b** D0 to D7: all wrong, and all alike |
| U3 18-19, `S4` and `S1` | **1a** ROM_OE: high, and some of S0 to S5 move | the same |
| U3 19-20, `S1` and `S2` | **1a** S1: low | **1a** S1: high |
| U3 20-21, `S2` and `S0` | **1a** S0: low | **1a** ROM_OE: low, S0 to S5 are wrong too, and D1 is high |
| U3 21-22, `S0` and `F2` | **1a** S0: low | **1a** F2: moves, and should not |
| U3 22-23, `F2` and `P5` | **1b** P5: the wrong frequency | **1b** F2: the wrong frequency (**wrong place**) |
| U3 23-24, `P5` and `VCC` | **1a** P5: high | the same |
| U1 1-2, `CLKD` and `PC_LD` | **1a** CLKD: does not move, or not as it should | **1a** CLKD: high |
| U1 2-3, `PC_LD` and `ROM_OE` | **1a** ROM_OE: low, and S0 to S5 are right | **1a** PC_LD: moves, and should not |
| U1 3-4, `ROM_OE` and `D7` | **1a** ROM_OE: low, and S0 to S5 are right | **1a** D7: moves, and should not |
| U1 4-5, `D7` and `D6` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** D7: high |
| U1 5-6, `D6` and `D5` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U1 6-7, `D5` and `D4` | **1a** D4: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U1 7-8, `D4` and `D3` | **1b** D3 and D4: slower than the others, and alike | **1b** D0 to D7: all wrong, and some like others |
| U1 8-9, `D3` and `D2` | **1a** D3: low | **1a** ROM_OE: the wrong frequency, and D2: high |
| U1 9-10, `D2` and `D1` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D2: high |
| U1 10-11, `D1` and `D0` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D0: high |
| U1 11-12, `D0` and `GND` | **1b** D0: low | the same |
| U1 13-14, `RD` and `PC0` | **1a** RD: the wrong frequency | the same |
| U1 14-15, `PC0` and `PC1` | **1a** PC0: the wrong frequency | the same |
| U1 15-16, `PC1` and `PC2` | **1a** PC1: the wrong frequency | the same |
| U1 16-17, `PC2` and `PC3` | **1a** PC2: the wrong frequency | the same |
| U1 17-18, `PC3` and `PC4` | **1a** PC3: the wrong frequency | the same |
| U1 18-19, `PC4` and `PC5` | **1a** PC4: the wrong frequency | the same |
| U1 19-20, `PC5` and `PC6` | **1a** PC5: the wrong frequency | the same |
| U1 20-21, `PC6` and `PC7` | **1a** PC6: the wrong frequency | the same |
| U1 21-22, `PC7` and `PCC` | **1a** RST: the reset button changes nothing (**wrong place**) | **1a** PC8: the wrong frequency (**wrong place**) |
| U1 22-23, `PCC` and `P4` | **1a** P4: moves, and should not | **1a** PCC: high |
| U1 23-24, `P4` and `VCC` | **1b** P4: high | the same |
| U2 1-2, `CLKD` and `P4` | **1a** CLKD: does not move, or not as it should | **1a** CLKD: high |
| U2 2-3, `P4` and `PCC` | **1a** P4: moves, and should not | **1a** PCC: high |
| U2 3-4, `PCC` and `PC_LD` | **1a** PCC: low | the same |
| U2 4-5, `PC_LD` and `S1` | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly (**wrong place**) | **1a** PC_LD: moves, and should not |
| U2 5-6, `S1` and `RD` | **1a** S1: low | **1a** ROM_OE: high, and some of S0 to S5 move |
| U2 6-7, `RD` and `D4` | **1a** D4: moves, and should not | the same |
| U2 7-8, `D4` and `D3` | **1b** D3 and D4: slower than the others, and alike | **1b** D0 to D7: all wrong, and some like others |
| U2 8-9, `D3` and `D2` | **1a** D3: low | **1a** ROM_OE: the wrong frequency, and D2: high |
| U2 9-10, `D2` and `D1` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D2: high |
| U2 10-11, `D1` and `D0` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D0: high |
| U2 11-12, `D0` and `GND` | **1b** D0: low | the same |
| U2 13-14, `P5` and `P3` | **1a** P3: low | **1a** P5: high |
| U2 14-15, `P3` and `P2` | **1a** P3: low | **1a** P2: high |
| U2 15-16, `P2` and `P1` | **1a** P1: low | **1a** P2: high |
| U2 16-17, `P1` and `PC13` | **1a** P1: moves, and should not | **1a** PC13: high |
| U2 17-18, `PC13` and `PC12` | **1a** PC12: the wrong frequency | the same |
| U2 18-19, `PC12` and `PC11` | **1a** PC11: the wrong frequency | the same |
| U2 19-20, `PC11` and `PC10` | **1a** PC10: the wrong frequency | the same |
| U2 20-21, `PC10` and `PC9` | **1a** PC9: the wrong frequency | the same |
| U2 21-22, `PC9` and `PC8` | **1a** PC8: the wrong frequency | the same |
| U2 22-23, `PC8` and `P0` | **1a** PC8: low | **1a** P0: moves, and should not |
| U2 23-24, `P0` and `VCC` | **1a** P0: high | the same |
| U7 1-2, `CLKD` and `MARL_LD` | **1a** CLKD: does not move, or not as it should | **1a** CLKD: high |
| U7 2-3, `MARL_LD` and `MAR_CNT` | **1a** MAR_CNT: moves, and should not | **1a** MARL_LD: high |
| U7 3-4, `MAR_CNT` and `D7` | **1a** D7: moves, and should not | the same |
| U7 4-5, `D7` and `D6` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** D7: high |
| U7 5-6, `D6` and `D5` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U7 6-7, `D5` and `D4` | **1a** D4: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U7 7-8, `D4` and `D3` | **1b** D3 and D4: slower than the others, and alike | **1b** D0 to D7: all wrong, and some like others |
| U7 8-9, `D3` and `D2` | **1a** D3: low | **1a** ROM_OE: the wrong frequency, and D2: high |
| U7 9-10, `D2` and `D1` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D2: high |
| U7 10-11, `D1` and `D0` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D0: high |
| U7 11-12, `D0` and `GND` | **1b** D0: low | the same |
| U7 13-14, `MARH_LD` and `A0` | **1c** A0: low | **1c** MARH_LD: was right in 1a, and is not now |
| U7 14-15, `A0` and `A1` | **1c** A0: the wrong frequency | the same |
| U7 15-16, `A1` and `A2` | **1c** A1: the wrong frequency | the same |
| U7 16-17, `A2` and `A3` | **1c** A2: the wrong frequency | the same |
| U7 17-18, `A3` and `A4` | **1c** A3: the wrong frequency | the same |
| U7 18-19, `A4` and `A5` | **1c** A4: the wrong frequency | the same |
| U7 19-20, `A5` and `A7` | **1c** A5: the wrong frequency | the same |
| U7 20-21, `A7` and `A6` | **1c** A6: the wrong frequency | the same |
| U7 21-22, `A6` and `H5X` | **1c** A6: the wrong frequency | **1c** H5X: the wrong frequency |
| U7 22-23, `H5X` and `CARRY` | **1c** CARRY: low | **1c** A8: the wrong frequency |
| U7 23-24, `CARRY` and `VCC` | **1c** CARRY: high | the same |
| U8 1-2, `CLKD` and `H5X` | **1c** CLKD: does not move, or not as it should | **1c** CLKD: was right in 1a, and is not now |
| U8 2-3, `H5X` and `D7` | **1c** D7: was right in 1a, and is not now | the same |
| U8 3-4, `D7` and `D6` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** D7: high |
| U8 4-5, `D6` and `D5` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U8 5-6, `D5` and `D4` | **1a** D4: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U8 6-7, `D4` and `D3` | **1b** D3 and D4: slower than the others, and alike | **1b** D0 to D7: all wrong, and some like others |
| U8 7-8, `D3` and `D2` | **1a** D3: low | **1a** ROM_OE: the wrong frequency, and D2: high |
| U8 8-9, `D2` and `D1` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D2: high |
| U8 9-10, `D1` and `D0` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D0: high |
| U8 10-11, `D0` and `CARRY` | **1c** D0: was right in 1a, and is not now | the same |
| U8 11-12, `CARRY` and `GND` | **1c** CARRY: low | the same |
| U8 13-14, `MARH_LD` and `IO` | **1c** IO: low | **1c** MARH_LD: was right in 1a, and is not now |
| U8 14-15, `IO` and `A10` | **1c** A10: the wrong frequency | **1c** IO: the wrong frequency |
| U8 15-16, `A10` and `A11` | **1c** A10: the wrong frequency | the same |
| U8 16-17, `A11` and `A9` | **1c** A9: the wrong frequency | the same |
| U8 17-18, `A9` and `A8` | **1c** A8: the wrong frequency | the same |
| U8 18-19, `A8` and `A13` | **1c** A8: the wrong frequency | the same |
| U8 19-20, `A13` and `A14` | **1c** A13: the wrong frequency | the same |
| U8 20-21, `A14` and `A15` | **1c** A14: the wrong frequency | the same |
| U8 21-22, `A15` and `A12` | **1c** A12: the wrong frequency | the same |
| U8 22-23, `A12` and `MARL_LD` | **1c** MARL_LD: was right in 1a, and is not now | the same |
| U8 23-24, `MARL_LD` and `VCC` | **1a** MARL_LD: high | the same |
| U5 1-2, `CLKD` and `A_OE` | **1a** CLKD: does not move, or not as it should | **1a** CLKD: high |
| U5 2-3, `A_OE` and `D4` | **1b** A_OE: moves, and should not | **1b** D0 to D7: all wrong, and some like others |
| U5 3-4, `D4` and `D3` | **1b** D3 and D4: slower than the others, and alike | **1b** D0 to D7: all wrong, and some like others |
| U5 4-5, `D3` and `F2` | **1a** D3: low | **1a** D3: moves, and should not |
| U5 5-6, `F2` and `D2` | **1b** D2: low | **1b** D2: high |
| U5 6-7, `D2` and `F1` | **1b** 1 data lines: the wrong frequency | the same |
| U5 7-8, `F1` and `D0` | **1b** 1 data lines: the wrong frequency | the same |
| U5 8-9, `D0` and `D1` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D0: high |
| U5 9-10, `D1` and `F0` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** F0: high |
| U5 10-11, `F0` and `A_LD` | **1a** F0: low | **1a** A_LD: moves, and should not |
| U5 11-12, `A_LD` and `GND` | **1b** A_LD: low | the same |
| U5 13-14, `CY` and `S0` | **2** nothing on the terminal (?) | **2** one letter, wrong, for ever; stops on page $02, PC7-4 = 0 |
| U5 14-15, `S0` and `C3` | **2** U, and then a mess, round and round (?) | **2** nothing on the terminal; stops at $132x (?) |
| U5 15-16, `C3` and `D1` | **2** nothing on the terminal (?) | **2** U, and then a mess, round and round (?) |
| U5 16-17, `D1` and `D0` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D0: high |
| U5 17-18, `D0` and `C2` | **2** nothing on the terminal (?) | **2** H again and again; stops on page $22, PC7-4 = 0 (**wrong place**) |
| U5 18-19, `C2` and `C4` | **2** A again and again; stops on page $02, PC7-4 = 5 | **2** U, and then a mess, round and round (?) |
| U5 19-20, `C4` and `D2` | **2** nothing on the terminal (?) | **2** U, and then a mess, round and round (?) |
| U5 20-21, `D2` and `D3` | **1a** D3: low | **1a** ROM_OE: the wrong frequency, and D2: high |
| U5 21-22, `D3` and `C1` | **2** nothing on the terminal (?) | **2** U, and then a mess, round and round (?) |
| U5 22-23, `C1` and `ZL` | **2** U, and then a mess, round and round (?) | **2** one letter, wrong, for ever; stops on page $02, PC7-4 = 3 |
| U5 23-24, `ZL` and `VCC` | **2** J again and again; stops on page $02, PC7-4 = 0 | the same |
| U6 1-2, `CLKD` and `ZL` | **2** nothing on the terminal; stops at $20Ex (?) | **2** nothing on the terminal; stops at $000x (?) |
| U6 2-3, `ZL` and `F2` | **2** U, and then a mess, round and round (?) | **2** J again and again; stops on page $02, PC7-4 = 0 |
| U6 3-4, `F2` and `D7` | **1b** 1 data lines: the wrong frequency | **1b** 7 data lines: the wrong frequency |
| U6 4-5, `D7` and `D6` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** D7: high |
| U6 5-6, `D6` and `F1` | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly | **1a** D6: moves, and should not |
| U6 6-7, `F1` and `F0` | **1a** F0: low | **1a** F1: moves, and should not |
| U6 7-8, `F0` and `D5` | **1a** D5: moves, and should not | the same |
| U6 8-9, `D5` and `D4` | **1a** D4: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U6 9-10, `D4` and `S0` | **1a** D4: low | **1a** S0: high |
| U6 10-11, `S0` and `C4` | **2** U, and then a mess (?) | **2** U, and then a mess, round and round (?) |
| U6 11-12, `C4` and `GND` | **2** A again and again; stops on page $02, PC7-4 = 5 | the same |
| U6 13-14, `A_LD` and `C7` | **2** nothing on the terminal (?) | the same |
| U6 14-15, `C7` and `CY` | **2** A again and again; stops on page $02, PC7-4 = 5 | **2** I again and again; stops on page $22, PC7-4 = 1 |
| U6 15-16, `CY` and `D7` | **2** nothing on the terminal (?) | **2** U, and then a mess, round and round (?) |
| U6 16-17, `D7` and `D5` | **1b** D5 and D7: slower than the others, and alike | the same |
| U6 17-18, `D5` and `C6` | **2** nothing on the terminal (?) | **2** U, and then a mess, round and round (?) |
| U6 18-19, `C6` and `T` | **2** J again and again; stops on page $02, PC7-4 = 0 | **2** nothing; stops on page $22, PC7-4 = 1 |
| U6 19-20, `T` and `D4` | **2** nothing on the terminal (?) | the same |
| U6 20-21, `D4` and `D6` | **1b** D4 and D6: slower than the others, and alike | the same |
| U6 21-22, `D6` and `C5` | **2** nothing; stops on page $02, PC7-4 = B | **2** U, and then a mess, round and round (?) |
| U6 22-23, `C5` and `A_OE` | **2** nothing on the terminal (?) | the same |
| U6 23-24, `A_OE` and `VCC` | **1d** A_OE: high | the same |
| U4 1-2, `CLK` and `S0` | **1a** ROM_OE: high, and S0 to S5 all still (**wrong place**) | **1a** CLKD: high |
| U4 2-3, `S0` and `S1` | **1d** PC8: the wrong frequency (**wrong place**) | **1d** PC13: under 1 kHz: it never jumps |
| U4 3-4, `S1` and `S2` | **1a** S1: low | **1a** S1: high |
| U4 4-5, `S2` and `S3` | **1a** S3: moves, and should not | **1a** ROM_OE: low, S0 to S5 are wrong too, and D1 is high |
| U4 5-6, `S3` and `S4` | **1b** S4: moves, and should not | **1b** D0 to D7: all wrong, and all alike |
| U4 6-7, `S4` and `S5` | **1a** ROM_OE: high, and some of S0 to S5 move | the same |
| U4 7-8, `S5` and `RST` | **1a** RST: low | the same |
| U4 11-12, `T` and `GND` | **2** J again and again; stops on page $02, PC7-4 = 0 | the same |
| U4 14-15, `WR` and `RD` | **1a** WR: moves, and should not | **1a** RD: high |
| U4 15-16, `RD` and `MARH_LD` | **1a** RD: low | **1a** MARH_LD: moves, and should not |
| U4 16-17, `MARH_LD` and `MARL_LD` | **1a** MARL_LD: low | **1a** MARH_LD: moves, and should not |
| U4 17-18, `MARL_LD` and `MAR_CNT` | **1a** MAR_CNT: moves, and should not | **1a** MARL_LD: high |
| U4 18-19, `MAR_CNT` and `A_LD` | **1a** MAR_CNT: low | **1a** A_LD: high |
| U4 19-20, `A_LD` and `A_OE` | **1a** A_OE: low | **1a** A_LD: high |
| U4 20-21, `A_OE` and `CLKD` | **1a** CLKD: does not move, or not as it should | **1a** CLKD: high |
| U4 21-22, `CLKD` and `ROM_OE` | **1a** CLKD: does not move, or not as it should | **1a** CLKD: high |
| U4 22-23, `ROM_OE` and `PC_LD` | **1a** ROM_OE: low, and S0 to S5 are right | **1a** PC_LD: moves, and should not |
| U4 23-24, `PC_LD` and `VCC` | **1a** PC0 to PC5: all still | the same |
| U9 1-2, `BANK4` and `BANK2` | not found | the same |
| U9 1-3, `BANK4` and `BANK1` | **1d** PC13: 225 Hz, and A0: 1.8432 MHz | the same |
| U9 1-31, `BANK4` and `VCC` | **Every toggle off** all of that is good, but with every toggle off there is no `>` | the same |
| U9 1-32, `BANK4` and `VCC` | **Every toggle off** all of that is good, but with every toggle off there is no `>` | the same |
| U9 2-3, `BANK2` and `BANK1` | **1d** PC13: 225 Hz, and A0: 1.8432 MHz | the same |
| U9 2-4, `BANK2` and `PC12` | **1a** BANK2: moves, and should not | **1a** PC12: high |
| U9 2-32, `BANK2` and `VCC` | **Every toggle off** all of that is good, but with every toggle off there is no `>` | the same |
| U9 3-4, `BANK1` and `PC12` | **1a** BANK1: moves, and should not | **1a** PC12: high |
| U9 3-6, `BANK1` and `PC6` | **1a** BANK1: moves, and should not | **1a** PC6: high |
| U9 4-6, `PC12` and `PC6` | **1a** PC6: the wrong frequency | the same |
| U9 5-6, `PC7` and `PC6` | **1a** PC6: the wrong frequency | the same |
| U9 5-7, `PC7` and `PC5` | **1a** PC5: the wrong frequency | the same |
| U9 6-7, `PC6` and `PC5` | **1a** PC5: the wrong frequency | the same |
| U9 6-8, `PC6` and `PC4` | **1a** PC4: the wrong frequency | the same |
| U9 7-8, `PC5` and `PC4` | **1a** PC4: the wrong frequency | the same |
| U9 7-9, `PC5` and `PC3` | **1a** PC3: the wrong frequency | the same |
| U9 8-9, `PC4` and `PC3` | **1a** PC3: the wrong frequency | the same |
| U9 8-10, `PC4` and `PC2` | **1a** PC2: the wrong frequency | the same |
| U9 9-10, `PC3` and `PC2` | **1a** PC2: the wrong frequency | the same |
| U9 9-11, `PC3` and `PC1` | **1a** PC1: the wrong frequency | the same |
| U9 10-11, `PC2` and `PC1` | **1a** PC1: the wrong frequency | the same |
| U9 10-12, `PC2` and `PC0` | **1a** PC0: the wrong frequency | the same |
| U9 11-12, `PC1` and `PC0` | **1a** PC0: the wrong frequency | the same |
| U9 11-13, `PC1` and `D0` | **1a** D0: moves, and should not | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly |
| U9 12-13, `PC0` and `D0` | **1a** D0: moves, and should not | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly |
| U9 12-15, `PC0` and `D2` | **1a** D2: moves, and should not | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly |
| U9 13-15, `D0` and `D2` | **1b** D0 and D2: slower than the others, and alike | the same |
| U9 14-15, `D1` and `D2` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D2: high |
| U9 14-16, `D1` and `GND` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | the same |
| U9 15-16, `D2` and `GND` | **1b** D2: low | the same |
| U9 15-17, `D2` and `D3` | **1a** D3: low | **1a** ROM_OE: the wrong frequency, and D2: high |
| U9 16-17, `GND` and `D3` | **1a** D3: low | the same |
| U9 16-18, `GND` and `D4` | **1a** D4: low | the same |
| U9 17-18, `D3` and `D4` | **1b** D3 and D4: slower than the others, and alike | **1b** D0 to D7: all wrong, and some like others |
| U9 17-19, `D3` and `D5` | **1a** D3: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U9 18-19, `D4` and `D5` | **1a** D4: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U9 18-20, `D4` and `D6` | **1b** D4 and D6: slower than the others, and alike | the same |
| U9 19-20, `D5` and `D6` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U9 19-22, `D5` and `GND` | **1b** D5: low | the same |
| U9 20-22, `D6` and `GND` | **1a** ROM_OE: the wrong frequency, and D6: low | the same |
| U9 21-22, `D7` and `GND` | **1b** D7: low | the same |
| U9 21-23, `D7` and `PC10` | **1a** D7: moves, and should not | the same |
| U9 22-23, `GND` and `PC10` | **1a** PC10: low | the same |
| U9 22-24, `GND` and `ROM_OE` | **1a** ROM_OE: low, and S0 to S5 are right | the same |
| U9 23-24, `PC10` and `ROM_OE` | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly | the same |
| U9 23-25, `PC10` and `PC11` | **1a** PC10: the wrong frequency | the same |
| U9 24-25, `ROM_OE` and `PC11` | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly | the same |
| U9 24-26, `ROM_OE` and `PC9` | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly | the same |
| U9 25-26, `PC11` and `PC9` | **1a** PC9: the wrong frequency | the same |
| U9 25-27, `PC11` and `PC8` | **1a** PC8: the wrong frequency | the same |
| U9 26-27, `PC9` and `PC8` | **1a** PC8: the wrong frequency | the same |
| U9 26-28, `PC9` and `PC13` | **1a** PC9: the wrong frequency | the same |
| U9 27-28, `PC8` and `PC13` | **1a** PC8: the wrong frequency | the same |
| U9 27-29, `PC8` and `BANK0` | **1a** BANK0: moves, and should not | the same |
| U9 28-29, `PC13` and `BANK0` | **1a** BANK0: moves, and should not | the same |
| U9 28-31, `PC13` and `VCC` | **1a** PC13: high | the same |
| U9 29-31, `BANK0` and `VCC` | **1b** BANK0: high | the same |
| U9 30-31, `BANK3` and `VCC` | **Every toggle off** all of that is good, but with every toggle off there is no `>` | the same |
| U9 30-32, `BANK3` and `VCC` | **Every toggle off** all of that is good, but with every toggle off there is no `>` | the same |
| U10 1-2, `RESET` and `GND` | not found | the same |
| U10 2-3, `GND` and `A14` | **1c** A14: low | the same |
| U10 3-4, `A14` and `A12` | **1c** A12: the wrong frequency | the same |
| U10 4-5, `A12` and `A7` | **1c** A7: the wrong frequency | the same |
| U10 5-6, `A7` and `A6` | **1c** A6: the wrong frequency | the same |
| U10 6-7, `A6` and `A5` | **1c** A5: the wrong frequency | the same |
| U10 7-8, `A5` and `A4` | **1c** A4: the wrong frequency | the same |
| U10 8-9, `A4` and `A3` | **1c** A3: the wrong frequency | the same |
| U10 9-10, `A3` and `A2` | **1c** A2: the wrong frequency | the same |
| U10 10-11, `A2` and `A1` | **1c** A1: the wrong frequency | the same |
| U10 11-12, `A1` and `A0` | **1c** A0: the wrong frequency | the same |
| U10 12-13, `A0` and `D0` | **1c** D0: was right in 1a, and is not now | the same |
| U10 13-14, `D0` and `D1` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D0: high |
| U10 14-15, `D1` and `D2` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D2: high |
| U10 15-16, `D2` and `GND` | **1b** D2: low | the same |
| U10 17-18, `D3` and `D4` | **1b** D3 and D4: slower than the others, and alike | **1b** D0 to D7: all wrong, and some like others |
| U10 18-19, `D4` and `D5` | **1a** D4: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U10 19-20, `D5` and `D6` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U10 20-21, `D6` and `D7` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** D7: high |
| U10 21-22, `D7` and `IO` | **1c** D7: was right in 1a, and is not now | the same |
| U10 22-23, `IO` and `A10` | **1c** A10: the wrong frequency | **1c** IO: the wrong frequency |
| U10 23-24, `A10` and `RD` | **1c** RD: was right in 1a, and is not now | the same |
| U10 24-25, `RD` and `A11` | **1c** RD: was right in 1a, and is not now | the same |
| U10 25-26, `A11` and `A9` | **1c** A9: the wrong frequency | the same |
| U10 26-27, `A9` and `A8` | **1c** A8: the wrong frequency | the same |
| U10 27-28, `A8` and `A13` | **1c** A8: the wrong frequency | the same |
| U10 28-29, `A13` and `WR` | **1c** WR: was right in 1a, and is not now | **1c** A13: high |
| U10 29-30, `WR` and `VCC` | **1d** WR: high | the same |
| U10 30-31, `VCC` and `A15` | **1c** A15: high | the same |
| U10 31-32, `A15` and `VCC` | **1c** A15: high | the same |
| U11 2-3, `D0` and `D1` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D0: high |
| U11 2-4, `D0` and `D2` | **1b** D0 and D2: slower than the others, and alike | the same |
| U11 2-44, `D0` and `VCC` | **1a** ROM_OE: the wrong frequency, and D0: high | the same |
| U11 3-4, `D1` and `D2` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D2: high |
| U11 3-5, `D1` and `D3` | **1b** D0 to D7: all wrong, and all alike (**wrong place**) | **1b** D1 and D3: slower than the others, and alike |
| U11 4-5, `D2` and `D3` | **1a** D3: low | **1a** ROM_OE: the wrong frequency, and D2: high |
| U11 4-6, `D2` and `D4` | **1a** D4: low | **1a** ROM_OE: the wrong frequency, and D2: high |
| U11 5-6, `D3` and `D4` | **1b** D3 and D4: slower than the others, and alike | **1b** D0 to D7: all wrong, and some like others |
| U11 5-8, `D3` and `D6` | **1b** D3: low | **1b** D3: high |
| U11 6-8, `D4` and `D6` | **1b** D4 and D6: slower than the others, and alike | the same |
| U11 7-8, `D5` and `D6` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| U11 7-9, `D5` and `D7` | **1b** D5 and D7: slower than the others, and alike | the same |
| U11 8-9, `D6` and `D7` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** D7: high |
| U11 8-10, `D6` and `BAUD` | **3-5** 5 The serial line: nothing comes back. U11 | the same |
| U11 9-10, `D7` and `BAUD` | **3-5** 5 The serial line: nothing comes back. U11 | the same |
| U11 9-11, `D7` and `SIN` | **1a** D7: moves, and should not | the same |
| U11 10-11, `BAUD` and `SIN` | **3-5** 5 The serial line: nothing comes back. U11 | the same |
| U11 11-13, `SIN` and `SOUT` | **2** nothing on the terminal (?) | the same |
| U11 13-14, `SOUT` and `IO` | **2** nothing; stops on page $12, PC7-4 = 0 | **2** nothing on the terminal (?) |
| U11 13-15, `SOUT` and `A3` | **2** R again and again; stops on page $12, PC7-4 = 0 | **2** nothing; stops on page $22, PC7-4 = 2 |
| U11 14-15, `IO` and `A3` | **1c** A3: the wrong frequency | **1c** IO: the wrong frequency |
| U11 14-16, `IO` and `UART_CS2` | **2** nothing; stops on page $12, PC7-4 = 0 | the same |
| U11 15-16, `A3` and `UART_CS2` | **2** nothing; stops on page $12, PC7-4 = 0 | the same |
| U11 15-17, `A3` and `BAUD` | **2** W again and again; stops on page $22, PC7-4 = 2 | the same |
| U11 16-17, `UART_CS2` and `BAUD` | **3-5** 5 The serial line: nothing comes back. U11 | the same |
| U11 18-20, `UCLK` and `WR` | **1a** WR: low | **2** nothing; stops on page $12, PC7-4 = 2 |
| U11 20-21, `WR` and `GND` | **1a** WR: low | the same |
| U11 20-22, `WR` and `GND` | **1a** WR: low | the same |
| U11 22-24, `GND` and `RD` | **1a** RD: low | the same |
| U11 24-25, `RD` and `GND` | **1a** RD: low | the same |
| U11 28-30, `GND` and `A1` | **1c** A1: low | the same |
| U11 29-30, `A2` and `A1` | **1c** A1: the wrong frequency | the same |
| U11 29-31, `A2` and `A0` | **1c** A0: the wrong frequency | the same |
| U11 30-31, `A1` and `A0` | **1c** A0: the wrong frequency | the same |
| U11 31-33, `A0` and `INTR` | **2** nothing on the terminal (?) | **3-5** 3 RAM: A0 stuck. U10 pin 12, U7 pin 14 |
| U11 33-35, `INTR` and `OUT2` | not found | **3-5** 4 The machine: LMPD. U3, U4 |
| U11 35-36, `OUT2` and `RTS` | **k, f** letters are lost, typed or pasted fast | the same |
| U11 35-37, `OUT2` and `DTR` | not found | the same |
| U11 36-37, `RTS` and `DTR` | not found | **k, f** the menu does not hear a key |
| U11 36-38, `RTS` and `OUT1` | not found | **k, f** the menu does not hear a key |
| U11 37-38, `DTR` and `OUT1` | not found | the same |
| U11 37-39, `DTR` and `RESET` | **2** nothing on the terminal (?) | the same |
| U11 38-39, `OUT1` and `RESET` | **2** nothing on the terminal (?) | the same |
| U11 38-41, `OUT1` and `DSR` | **3-5** Note: /DSR or /RI is low. RN1, U11 pins 41 43 38 | the same |
| U11 39-41, `RESET` and `DSR` | **3-5** Note: /DSR or /RI is low. RN1, U11 pins 41 43 38 | the same |
| U11 40-41, `CTS` and `DSR` | **3-5** Note: /DSR or /RI is low. RN1, U11 pins 41 43 38 | the same |
| U11 40-42, `CTS` and `DCD` | **3-5** Note: /DCD is low. At rest J3 pin 3 is high: U11 pin 42, RN1 | the same |
| U11 41-42, `DSR` and `DCD` | not found | the same |
| U11 41-43, `DSR` and `RI` | not found | the same |
| U11 42-43, `DCD` and `RI` | not found | the same |
| U11 42-44, `DCD` and `VCC` | not found | the same |
| U11 43-44, `RI` and `VCC` | not found | the same |
| J4 1-3, `VCC` and `D0` | **1a** ROM_OE: the wrong frequency, and D0: high | the same |
| J4 2-3, `GND` and `D0` | **1b** D0: low | the same |
| J4 2-4, `GND` and `A0` | **1c** A0: low | the same |
| J4 3-4, `D0` and `A0` | **1c** D0: was right in 1a, and is not now | the same |
| J4 3-5, `D0` and `D1` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D0: high |
| J4 4-5, `A0` and `D1` | **1c** D1: was right in 1a, and is not now | the same |
| J4 4-6, `A0` and `A1` | **1c** A0: the wrong frequency | the same |
| J4 5-6, `D1` and `A1` | **1c** D1: was right in 1a, and is not now | the same |
| J4 5-7, `D1` and `D2` | **1a** ROM_OE: low, S0 to S5 are wrong too, and so is D1 | **1a** ROM_OE: the wrong frequency, and D2: high |
| J4 6-7, `A1` and `D2` | **1c** D2: was right in 1a, and is not now | the same |
| J4 6-8, `A1` and `A2` | **1c** A1: the wrong frequency | the same |
| J4 7-8, `D2` and `A2` | **1c** D2: was right in 1a, and is not now | the same |
| J4 7-9, `D2` and `D3` | **1a** D3: low | **1a** ROM_OE: the wrong frequency, and D2: high |
| J4 8-9, `A2` and `D3` | **1c** D3: was right in 1a, and is not now | the same |
| J4 8-10, `A2` and `A3` | **1c** A2: the wrong frequency | the same |
| J4 9-10, `D3` and `A3` | **1c** D3: was right in 1a, and is not now | the same |
| J4 9-11, `D3` and `D4` | **1b** D3 and D4: slower than the others, and alike | **1b** D0 to D7: all wrong, and some like others |
| J4 10-11, `A3` and `D4` | **1c** D4: was right in 1a, and is not now | the same |
| J4 10-12, `A3` and `A4` | **1c** A3: the wrong frequency | the same |
| J4 11-12, `D4` and `A4` | **1c** D4: was right in 1a, and is not now | the same |
| J4 11-13, `D4` and `D5` | **1a** D4: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| J4 12-14, `A4` and `IO` | **1c** A4: the wrong frequency | **1c** IO: the wrong frequency |
| J4 13-14, `D5` and `IO` | **1c** D5: was right in 1a, and is not now | the same |
| J4 13-15, `D5` and `D6` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** ROM_OE: the wrong frequency, and D5: high |
| J4 14-15, `IO` and `D6` | **1c** D6: was right in 1a, and is not now | the same |
| J4 14-16, `IO` and `RD` | **1c** RD: was right in 1a, and is not now | **1c** IO: the wrong frequency |
| J4 15-16, `D6` and `RD` | **1a** D6: moves, and should not | the same |
| J4 15-17, `D6` and `D7` | **1a** ROM_OE: the wrong frequency, and D6: low | **1a** D7: high |
| J4 16-17, `RD` and `D7` | **1a** RD: low | **1a** D7: moves, and should not |
| J4 16-18, `RD` and `WR` | **1a** WR: moves, and should not | **1a** RD: high |
| J4 17-18, `D7` and `WR` | **1a** D7: moves, and should not | **1a** D7: high |
| J4 17-19, `D7` and `GND` | **1b** D7: low | the same |
| J4 18-19, `WR` and `GND` | **1a** WR: low | the same |
| J4 18-20, `WR` and `RESET` | **2** nothing on the terminal (?) | the same |
| J4 19-20, `GND` and `RESET` | not found | the same |
| J4 19-21, `GND` and `CLKD` | **1a** CLKD: does not move, or not as it should | **1a** ROM_OE: high, and S0 to S5 all still |
| J4 20-21, `RESET` and `CLKD` | **1a** CLKD: does not move, or not as it should | **2** nothing on the terminal (?) |
| J4 20-22, `RESET` and `GND` | not found | the same |
| J4 21-22, `CLKD` and `GND` | **1a** CLKD: does not move, or not as it should | **1a** ROM_OE: high, and S0 to S5 all still |
| J4 21-23, `CLKD` and `IRQ` | **3-5** 4 The machine: LMPD. U3, U4 | the same |
| J4 22-23, `GND` and `IRQ` | **3-5** 4 The machine: LMPD. U3, U4 | the same |
| J4 23-24, `IRQ` and `GND` | **3-5** 4 The machine: LMPD. U3, U4 | the same |

## A chip left out

| Left out | What he sees |
|---|---|
| U3 SEQ | **1a** ROM_OE: high, and S0 to S5 all still |
| U1 PCL | **1a** PC0 to PC5: all still |
| U2 PCH | **1a** PC8: high |
| U7 MARL | **1c** A0: low |
| U8 MARH | **1c** A8: low |
| U5 ALUL | **2** U, and then a mess, round and round (?) |
| U6 ALUH | **2** nothing on the terminal (?) |
| U4 CTL | **1a** CLKD: does not move, or not as it should |
| U9 ROM | **1a** D0: high |
| U10 RAM | **3-5** 3 No RAM, with U10 in |
| U11 UART | **2** nothing; stops on page $12, PC7-4 = 0 |

## Two GALs swapped

| Swapped | What he sees |
|---|---|
| SEQ and PCL | **1a** ROM_OE: high, and S0 to S5 all still |
| SEQ and PCH | **1a** ROM_OE: the wrong frequency, and no data line stands still wrongly |
| SEQ and MARL | **1a** ROM_OE: high, and S0 to S5 all still |
| SEQ and MARH | **1a** ROM_OE: high, and S0 to S5 all still |
| SEQ and ALUL | **1a** ROM_OE: high, and S0 to S5 all still |
| SEQ and ALUH | **1a** ROM_OE: high, and S0 to S5 all still |
| SEQ and CTL | **1a** CLKD: does not move, or not as it should |
| PCL and PCH | **1a** PC0: high |
| PCL and MARL | **1a** PC0 to PC5: all still |
| PCL and MARH | **1a** PC0 to PC5: all still |
| PCL and ALUL | **1a** PC0 to PC5: all still |
| PCL and ALUH | **1a** PC0 to PC5: all still |
| PCL and CTL | **1a** CLKD: does not move, or not as it should |
| PCH and MARL | **1a** PC8: high |
| PCH and MARH | **1a** PC8: high |
| PCH and ALUL | **1a** D1: moves, and should not (**wrong place**) |
| PCH and ALUH | **1a** D4: moves, and should not (**wrong place**) |
| PCH and CTL | **1a** CLKD: does not move, or not as it should |
| MARL and MARH | **1c** MARL_LD: was right in 1a, and is not now |
| MARL and ALUL | **1c** D1: was right in 1a, and is not now |
| MARL and ALUH | **1c** D4: was right in 1a, and is not now |
| MARL and CTL | **1a** CLKD: does not move, or not as it should |
| MARH and ALUL | **1c** D0: was right in 1a, and is not now |
| MARH and ALUH | **1c** D4: was right in 1a, and is not now |
| MARH and CTL | **1a** CLKD: does not move, or not as it should |
| ALUL and ALUH | **2** nothing on the terminal (?) |
| ALUL and CTL | **1a** CLKD: does not move, or not as it should |
| ALUH and CTL | **1a** CLKD: does not move, or not as it should |

## The header

| On J4 | Low wins | High wins |
|---|---|---|
| WIDE IO (JP3) is fitted | **7, the header** nothing; stops on page $12, PC7-4 = 0 | - |
| a chip on J4 never lets go of the bus | **7, the header** nothing on the terminal | the same |
| a chip on J4 talks whenever /RD is low | **7, the header** U, and then a mess, round and round | **7, the header** b again and again; stops on page $12, PC7-4 = 3 |
| a chip on J4 talks at all 16 addresses of the IO window | **7, the header** U, and then a mess, round and round | **7, the header** b again and again; stops on page $12, PC7-4 = 3 |
