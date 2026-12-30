# The panel: keys, digits and lights

A second board, for whoever wants it. It gives VMH11 a hex keypad and eight digits, and so it can be one of the trainer computers of the 1970s, such as a KIM-1.

**The panel is an extra, and its design is not final.** The computer is the same 11 chips with it or without it. **Every ROM works without it:** the KIM-1 draws its digits on the terminal then, CHIP-8 takes the keyboard, and the others never look for it. It sits on the expansion header, J4, and has two chips of its own.

**None of it has been built.** The GAL and the ROM code have been run together, from the fuses of all nine GALs, against a model of the display chip that was written from its data sheet: `python3 tools/test_panel.py`. That proves the logic, not the voltages or the cable.

![The panel: digits, lights and toggles on the left, 24 keys and a round reset button on the right](panel.svg)

A sketch, to scale but for the details. The panel is drawn as 163.2 x 114.9 mm, which is what fits under the lid of [Robb's box](../kicad/README.md#robbs-own-box-a-serpac-17s), and the keys are 19.05 mm apart. The 60 mm of digits (0.36 inch ones) just fit beside them.

## The keys

16 hex digits, and eight commands with letters that a hex digit doesn't have.

| Cap | Number | On a KIM-1 | On a DSKY |
|---|---|---|---|
| `0` to `9`, `A` to `F` | 0 to 15 | The digits | The digits. `C` is CLR |
| `N` | 16 | AD: which address | Noun |
| `V` | 17 | DA: what value | Verb |
| `+` | 18 | The next address | Plus |
| `G` | 19 | GO | Enter |
| `P` | 20 | PC: back to where it was stopped | Proceed |
| `S` | 21 | ST: stop | Key release |
| `R` | 22 | The switch SST: one instruction at a time | Reset: takes the error light away |
| `−` | 23 | The address before. A KIM-1 has no such key | Minus |

Numbers 0 to 20 are what a KIM-1's own routine `GETKEY` answers for the same keys, so nothing has to be translated.

**The caps want a uniform profile,** such as DSA or XDA. In most sets each row of the keyboard has its own height and slope, and this pad takes caps from several rows.

**The reset button is not one of the 24.** It is a button of another kind, small and round, at the top left, where a hand doesn't land by accident. It is a real reset: it joins the machine's `/RST` to ground, as SW1 on the main board does, and works when a program has hung. RAM is kept. J4 has no `/RST`, so its two wires go with those of the ROM bank toggles. For a KIM-1 it is the key RS.

## The hardware

| Part | What it does |
|---|---|
| **TM1638** | Lights 8 digits and 16 single lamps, and scans 24 keys, all by itself. It has three wires: select, clock and data |
| **One 22V10,** [`gal/panel/PANEL.pld`](../gal/panel/PANEL.pld) | Makes those three wires out of one address, `$FEF0` |

**`$FEF0` is the whole interface:**

| | Bit 0 | Bit 1 | Bit 2 | Bit 7 |
|---|---|---|---|---|
| Write | Data: 0 pulls the wire low, 1 lets go of it | Clock | Select: low while the TM1638 is spoken to | |
| Read | | | | The data wire |

A reset leaves all three high, which is idle. The other bits of a read are nobody's: look at bit 7 alone.

- **Write it with `STA $F0` only,** as with the UART. The GAL takes the byte just as `/WR` goes high, and that instruction is the one after which the address stands still.
- **Three resistors of 2.2k to +5V,** on data, clock and select. The data wire needs one, because both sides only ever pull it low. The other two need theirs because the TM1638 wants 3.5 V for a 1, and a 22V10 promises only 2.4.
- **The digits are common cathode.**
- **`$FEF1` to `$FEF7` stay free,** and so does `/IRQ`. A second UART wants all eight addresses, the panel's too. There is [an idea for that](../notes/cards.md): this GAL could choose between the panel and three cards.

### Which key goes where

The TM1638 scans eight lines, KS1 to KS8, and hears on three, K1 to K3. **Key number n sits between KS(n / 3 + 1) and a K line:** K3 if the remainder is 0, K2 if it is 1, K1 if it is 2.

| | KS1 | KS2 | KS3 | KS4 | KS5 | KS6 | KS7 | KS8 |
|---|---|---|---|---|---|---|---|---|
| **K3** | `0` | `3` | `6` | `9` | `C` | `F` | `+` | `S` |
| **K2** | `1` | `4` | `7` | `A` | `D` | `N` | `G` | `R` |
| **K1** | `2` | `5` | `8` | `B` | `E` | `V` | `P` | `−` |

The scan lines are the digits' segment lines too. Two keys held down on the same K line join two segments, and those light up faintly where they shouldn't. A small diode at each key (1N4148) stops that.

### Which digit is which

From the left: digits 0 to 3 are an address, 4 and 5 a byte, and 6 and 7 are extra. That is how a KIM-1, an SDK-85 and a Micro-Professor all show theirs. Digit n is GRID(n + 1). The segments a to g are SEG1 to SEG7, and the point is SEG8. The 16 lamps are on SEG9 and SEG10, two at each grid.

## The ROM's side

[`banks/shared/panel.asm`](../banks/shared/panel.asm), 248 bytes, does the talking for every ROM. It has three calls:

| Call | Does | Steps |
|---|---|---|
| `PNINIT` | Looks whether there is a panel, and puts everything out | 5,260: 0.7 ms |
| `PNPUT` | Lights a digit, or two lamps | 553. **18 if it is lit like that already** |
| `PNKEY` | Which key is down: 0 to 23, or `$FF` | 840 to 1,680: 0.1 to 0.2 ms |

- **It knows by itself whether there is a panel.** It pulls the data wire low and looks, and then lets go and looks again. With no panel both looks see the same. Then the other two calls do nothing, and the ROM can use the terminal instead.
- **It remembers what is lit.** A KIM-1's programs light the digits in turn, hundreds of times a second. Nearly always nothing has changed, and then it costs 18 steps.

## The trainers

They share the panel and its code. Each ROM only has to catch what its own machine did to its keys and digits.

| Computer | Processor | How its programs reach the panel | ROM bank |
|---|---|---|---|
| **KIM-1,** 1976 | 6502 | Memory addresses, `$1740` to `$1743` | **13: [it is there](kim1.md)** |
| **CHIP-8,** 1977 | A processor that was only ever a program | Instructions of its own: is this key down? It looks for two keys at once, as two of its games want. The digits stay dark | **17: [it is there](chip8.md)** |
| **Micro-Professor,** 1981 | Z80 | `IN` and `OUT`. It has 36 keys, so `R` would be a shift: press it, let go, and then the key | A free one |
| **Intel SDK-85,** 1977 | 8085, an 8080 with two instructions more | Memory addresses | 15 |
| **A DSKY,** verbs and nouns | Any | Ours to say | |
| **COSMAC ELF,** 1976 | 1802 | One `OUT` for two digits | |

`IN` and `OUT` are the cheap way: only those two instructions have to look whether the panel is meant. With memory addresses every store has to.

## To settle when the board is taken up

- The cable to J4 carries the machine's bus. How long it may be is not known. Short, with its grounds used, and R9 already slows CLKD.
- The two wires of the reset button should lie beside a ground. A spike there would be a reset.
- How high the switches may stand under the lid, and which digits: one row of 0.36 inch ones as drawn, or two rows of 0.56 inch.
- The order of K1 to K3 in the bytes that come back is from the data sheet's chart, and another sentence in it can be read otherwise. If a real one answers the other way, it is a line in `PNKEY`.
- The lights that show the bus need no chip, but each needs its resistor on the main board, at the pin that drives it.

Data sheet: [TM1638, Titan Micro Electronics](https://cdn.shopify.com/s/files/1/2386/9605/files/tm1638.pdf).
