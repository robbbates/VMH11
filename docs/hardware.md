# Hardware

How VMH11 works: the bus, the steps, the control lines, the memory map and the timing.

## The idea

Everything hangs on one 8-bit data bus. In each step, exactly one block **talks** (puts a
byte on the bus) and one block, sometimes two, **listens** (takes it at the end of the step). That is all
the machine ever does. Work happens because of who listens: a byte that goes into A passes
through the ALU on the way.

This grew out of a *transport triggered* design, where the only instruction is "move". A step
is still that. An instruction is a row of steps, from two to six of them, and the rows are written down in
[`gal/steps.txt`](../gal/steps.txt). That table is the machine's microcode. There is no chip to hold it: two GALs are made from it.

## The blocks

| Block | Chips | Talks | Listens | Job |
|---|---|---|---|---|
| PC | 2 x 22V10 | no | yes | Holds the ROM address, 14 bits, counts, and jumps |
| ROM | flash | yes | no | The interpreter |
| Sequencer, SEQ | 22V10 | no | yes | Holds the number of the step that the machine is in, and works out the next. At a fetch it takes the instruction from the bus |
| Control, CTL | 22V10 | no | no | Turns the step's number into the nine control lines, and passes the clock on |
| ALU | 2 x 22V10 | yes | yes | Holds A and the carry flag, does all arithmetic, decides jumps |
| MAR | 2 x 22V10 | no | yes | Holds the RAM address, 16 bits, can count up, and says when the address is the UART's |
| RAM | 128K x 8 SRAM, half used | yes | yes | Everything that changes |
| UART | TL16C550C | yes | yes | Keyboard and screen, and the SD card |

ROM and RAM have separate addresses: PC only ever points at ROM, and MAR only at RAM and
the UART. So nothing has to switch an address bus between them.

## One step

One step is one cycle of the oscillator. Between two rising edges, signals only settle:

1. At the rising edge the step number moves on, and registers show their new values.
2. The nine control lines settle, from the step's number.
3. One block puts its byte on the bus, and the ALU works out its answer from it.
4. At the next rising edge, the block whose load line is on takes the byte. RAM is written
   during the second half of the cycle, while the clock is low.

**The clock goes through the control chip.** The oscillator feeds CTL, and no other GAL. (It
feeds the UART too, which makes its baud rate from it.) CTL passes the clock on, as `CLKD`, to the other seven GALs. So their clock is late by CTL's delay, and so is
`/WR`, which CTL makes from the clock. A write therefore ends just as the registers change,
never after. Without this, `/WR` would still be on for a few nanoseconds after MAR had
counted on to the next address.

## The sequencer

SEQ holds two things, and nothing else: **the number of the step** that the machine is in, S0 to S5, and three bits **F** for the ALU. It does not hold the
instruction. That is gone once the first step has been chosen.

[`gal/steps.txt`](../gal/steps.txt) has all of it. It says of each step who talks, which lines are on, and what comes next:

```
; name          no.  talks  lines                  then
FETCH           28   ROM    MARL_LD MAR_CNT        (the code)    ; the instruction. SEQ takes it from the bus
c_lml_p         52   ROM    MARL_LD MARH_LD        ram_marl_p    ; MAR = the cell. LML cell,#p
ram_marl_p      34   RAM    MARL_LD                rom_marh      ; the RAM byte to MAR low, and a page follows
rom_marh        29   ROM    MARH_LD                FETCH         ; the ROM byte to MAR high: every ,#p ends here
```

and of each code which step is its first:

```
$1E         c_lml_p       -    LML cell,#p        3   4
```

So `LML cell,#p` is FETCH, `c_lml_p`, `ram_marl_p`, `rom_marh`, and back to FETCH: four steps. The last of them is shared by all five
instructions that end with a page. There are 63 steps for 244 codes, and one number is free.

**The step after a step** is worked out in one of two ways:

- After FETCH it depends on the byte on the bus. SEQ has all eight data lines.
- After any other step it depends on that step alone. Four of them look a little further. `block`, `nxa_store` and `nxd_store` look at the bus, and go one of two ways: is the byte that goes by a 0?
  And `lmpd_marl` looks whether anybody [knocks](#jumps).

**F** is taken at the FETCH too. For most codes it is their last three bits. For a register's instruction SEQ sets it. The ALU takes it as its function,
or as the condition of a jump.

**The numbers are not in order, on purpose.** A GAL's pin has room for 8 to 16 products, and which number a step has decides how many are needed. A search found
numbers that fit: [how](walkthrough.md#where-the-steps-came-from). Two bits of the number have a second job in another chip, and `gal/steps.txt` says which.

**Reset** clears SEQ, and that is step 0, RESET, where the ROM is silent. See [Reset and clock](wiring.md#reset-and-clock).

To change an instruction, change the table and run `python3 tools/steps.py`: it writes `CTL.pld` and `SEQ.pld`, with the names of the steps
beside each product. Then `tools/gal.py` says if it fits, and `tools/test_gals.py` if it works.

**The numbers also keep `/RD` quiet.** The six bits of a number do not change at quite the same moment. For some nanoseconds CTL sees a mixture of the old number and the new one, and answers to that.
Every other line is only looked at when the clock rises, or while the clock is low, so it does not matter to them. But the UART hands over a character whenever `/RD` goes low and high again. With MAR still on it, a flicker could make it hand
over the next one to nobody. So no mixture between two steps turns `/RD` on. The first numbers had 38 changes of step in which one did. `tools/steps.py` checks it each time.

## The control lines

A `/` means the line is active when low. CTL makes all nine from S0 to S5, and only `PC_LD` and `/WR` look at anything more.

| Line | What it does |
|---|---|
| `/ROM_OE` | ROM talks. PC counts on this same line |
| `/RD` | RAM talks, at MAR. Or the UART, at its addresses |
| `/A_OE` | A talks |
| `/WR` | RAM or the UART takes the byte. Only while the clock is low |
| `PC_LD` | PC jumps: the byte is the low half, and the one before it was the page. With a condition, only if the ALU says that it holds |
| `MARL_LD` | MAR's low half takes the byte |
| `MARH_LD` | MAR's high half takes the byte |
| `MAR_CNT` | MAR moves on by one |
| `A_LD` | A takes what the ALU makes of the byte |

Three pairs of lines mean something of their own when both are on. That saves three lines:

| Both on | Means |
|---|---|
| `MARL_LD` and `MARH_LD` | The byte is a cell's address: MAR low takes it, and MAR high becomes `$FE` |
| `MARL_LD` and `MAR_CNT` | This is a FETCH. If the byte names a register, MAR goes there. If not, MAR stays |
| `MARH_LD` and `MAR_CNT` | MAR high takes the byte, and MAR low becomes 0: the start of a page |

**Why page `$FE`.** A ROM bank that runs another machine's programs wants that machine's memory where its programs expect it: CP/M keeps its own things
in page 0, and so does a 6502, which also has its vectors in page `$FF`. So the cells and the
UART are in the page between, and pages 0 and `$FF` are plain RAM. ROM bank 9 is such a ROM: a Z80 that runs [CP/M 2.2](cpm.md), with the
Z80's memory the same as the RAM, address for address.

## Registers

`$70` to `$FF` are instructions on a register, and a register is one of the cells `$FE00` to `$FE0F`. It costs no byte and no step to say which, because MAR
takes the number from the instruction **while SEQ takes the instruction**:

1. In a FETCH, `MARL_LD` and `MAR_CNT` are both on.
2. MARL sees the byte on the bus. If D7 is on, it loads D0 to D3, with zeros above them. If D7 is off and D6, D5 and D4 are on, which is `NXA` or `NXD`, it loads D0 to D2 and makes bit 3 a 1: a register from 8 to 15.
3. It says so to MARH on CARRY, which has nothing else to do in that step. MARH becomes `$FE`.
4. For any other byte neither half moves.

From there on it is an instruction on the RAM byte at MAR. `LDA r` goes on as `LDA M+` does, by the same step. Neither CTL nor any step knows about registers.

So it is cheap to give a register's code to one instruction for registers 0 to 7 and to another for 8 to 15: only SEQ is told. Three rows of eight are split that way, and that makes eleven
instructions of them.

## Jumps

A jump is two bytes, in two steps that follow each other: first the page (address bits 13 to 8), then the low byte.

- **The page needs no line.** P0 to P5 take the low six bits of whatever is on the bus, in every step. So in each step they have the
  last step's byte. P0 to P3 are in PCH, P4 is in PCL, and P5 in SEQ, for the PC chips have no pin left for it.
- **The low byte comes with `PC_LD`.** PC loads all 14 bits together: eight from the bus, and six from P0 to P5, which have the page now. Until then PC goes on counting, for the second byte has to be fetched
  from the old page.
- **A short jump has no page.** Its step has S1 = 1, and that tells PCH not to take P0 to P5. The ROM talks, so PCH leaves bits 8 to 13 as they are. It stays in the page that its own second byte is in.

**DISP is both halves from one byte.** It reads the RAM at MAR in one step. PCL takes all eight bits as the low byte, and PCH takes the low five as the page, from the same bus at the same moment. So
one byte in a table is a whole jump, to one of [256 places](instruction-set.md#places). They are all in the lower 8K, for bit 13 becomes 0. Its step has S1 = 1 like a short jump's, but the RAM talks and not the ROM, and that is how PCH tells the two apart.

**`LMPD` and `LMPA` are two instructions that run on into each other.** An interpreter points MAR at the next byte with `LMP`, and then does `DISP` or `LDA M+` with that byte.
`LMP` is FETCH and two steps, and `DISP` is FETCH and one. The second FETCH only brought an instruction that was known beforehand. So `LMPD` has two steps like `LMP`'s, and they go on to `DISP`'s one: four steps in place of five,
and one byte in place of two. `LMPA` goes on to the last step of `LDA M+` in the same way.

**An `LMPD` can hear a knock.** Its second step, `lmpd_marl`, comes just before the jump. If `/IRQ` is low or the UART's INTR is high at the end of it, an `LMPD` with F0 on (`JNZ`, `JNC`) goes to the step
`disp_irq` in place of `disp`, and that moves nothing. So the program goes on behind the `LMPD`, as it does when the condition was false. `LMPD` alone has F0 off, and always goes. It costs no step when nobody asks. **Today
nobody does:** `/IRQ` is held high, and no ROM turns on an interrupt in the UART. It is there for a card with a timer. **`DISP` and `NXD` do not listen:** a `DISP` comes straight from a FETCH, where SEQ has no room to look at two more lines.

A jump that is not taken has no `PC_LD`, and PC just goes on. A jump can land on any byte of the 16K.

## Walking along a pointer

Every interpreter does one thing more often than any other: add 1 to a pointer of two bytes, and read what it points at. The pointer is in two registers, the low half first. `NXA` does all of it in six steps,
and `NXD` goes on to the place that the byte names, in six too:

| | Step | What happens |
|---|---|---|
| 1 | `FETCH` | The instruction names the register, so MAR is on the pointer's low half |
| 2 | `cell_nxa` | The low half + 1 to A |
| 3 | `nxa_store` | A back to the cell. MAR counts, and is on the high half. **SEQ looks at the byte on the bus: is it 0?** |
| 4 | `lmpa_marh` | No. The high half to MAR high. From here it is an `LMPA`, for A has the low half already |
| 5 | `lmpa_marl` | A to MAR low |
| 6 | `op_ram+` | The byte to A, and MAR counts |

If the byte in step 3 is 0, the low half went from `$FF` to 0. The pointer is at the start of the next page, and the high half has to count too. This happens once in 256 times, and takes six steps as well:

| | Step | What happens |
|---|---|---|
| 4 | `cell_nxa2` | The high half + 1 to A |
| 5 | `nxa_store2` | A back to the cell, **and to MAR high. MAR low becomes 0,** which is what the low half is |
| 6 | `op_ram+` | The byte to A, and MAR counts |

`NXD` has `LMPD`'s steps in place of 4 to 6. Over the end of a page it takes the same way as `NXA`: the byte is in A then, and the program goes on behind the `NXD`. There stands what finishes the job, `LDA i` and `LMPD`.

It needed three things of the machine, and no chip: `MARH_LD` goes to MARL too, on a pin that was free, SEQ looks at the bus in two more steps, and MARL knows two more rows of codes that name a register.

## Counting

- **PC** counts every time ROM talks. That is how it gets past an instruction's second byte
  with no extra control line. In a jump's second step
  loading wins.
- **MAR** counts after a RAM access made through it. That makes filling and copying cheap:
  store, store, store, with nothing in between.

## Memory map

| RAM address | Use |
|---|---|
| `$0000`-`$FDFF` | Reached through MAR |
| `$FE00`-`$FE0F` | The 16 registers. They are cells too |
| `$FE10`-`$FEEF` | Cells that instructions can name directly |
| `$FEF0`-`$FEF7` | For the expansion header |
| `$FEF8`-`$FEFF` | The UART, registers 0 to 7 |
| `$FF00`-`$FFFF` | Reached through MAR |

That is the machine. What a ROM keeps where is its own affair:
[B8Script's memory](interpreter.md#memory), [BASIC's](basic.md#memory) and
[CP/M's](cpm.md#memory).

The high MAR chip makes IO, which is on for the 16 addresses from `$FEF0`. IO turns RAM off. The UART is selected by IO and A3, so no separate decoder
is needed. The other eight addresses, with A3 off, are for a chip on the header. With nothing there they read as whatever the bus was left at.

IO is a register. In each step the MAR chips work out whether the address **will be** one of
those after the step, and IO takes that at the clock edge. So IO changes at the same
moment as the address. If it followed the address through two chips, the UART would stay
selected for a moment after MAR had left it, and could see a false read.

## How full each GAL is

| GAL | Pins that can be outputs, of 10 | Inputs | Products, of 120 | The fullest line |
|---|---|---|---|---|
| PCL | 10 | 12 of 12 | 55 | `PC7`: 10 of 12 |
| PCH | 10 | 12 of 12 | 48 | `PC13`: 9 of 14 |
| MARL | 10 | 12 of 12 | 97 | `A0`: 8 of 8, `A6`: 12 of 12, and `H5X`: 10 of 10 |
| MARH | 9 and 1 as an input | 12 of 12 | 69 | `A15`: 12 of 12 |
| SEQ | 10 | 12 of 12 | 103 | `S0` to `S5`, all six: 84 of 84 |
| CTL | 10 | 9 of 12 | 64 | `MARH_LD`: 10 of 12 |
| ALUL | 9 and 1 as an input | 12 of 12 | 99 | `C2`: 16 of 16 |
| ALUH | 9 and 1 as an input | 12 of 12 | 105 | `C6`: 16 of 16 |

That is 640 products of 960. The ALU is full: its sum bits use all the room that their pins have, or nearly. **SEQ is full too, since `NXA` and `NXD`.** The six bits of the step's number
use every product that their pins have, and one number is left. An instruction made of steps that are there already may still find a place, with another search for numbers. One with steps of its own hardly will.

**What is free:** no output of any GAL that could be a register. Three inputs of CTL (pins 9, 10 and 13), and no other. One number for a step, and 12 codes. `tools/gal.py` stops if an output has more
products than its pin has room for.

## Timing

A step must be long enough for the slowest thing that can happen in one. Each path starts at
a clock edge, when registers change, and must be finished before the next. These are worst
cases from the datasheets, for the 55 ns flash and a 55 ns RAM:

| Path | ns, all 15 ns GALs | ns, as built |
|---|---|---|
| **Add a number: PC, ROM, bus, four carries, A** | **133** | **107.5** |
| **Add a cell: MAR, RAM, bus, four carries, A** | **133** | **107.5** |
| Working out the next UART select, or taking a register's number | 88 | 88 |
| Fetch: PC, ROM, bus, SEQ | 73 | 73 |
| A jump from RAM, as DISP makes: MAR, RAM, bus, PC | 73 | 73 |
| Read the UART | 78 | 72.5 |
| A jump that looks at A | 78 | 66.5 |
| A write: how long the clock has to be low | 60 | 60 |

**As built** means 10 ns GALs for ALUL and ALUH, and 15 ns for the other six. Nearly half of an add is inside those two.

**The clock is 7.3728 MHz, so a step is 135.6 ns.** That leaves 28 ns to spare, and the board's own wires will take some of it. It is also a
frequency the UART can divide into every usual speed up to 115,200 baud, so one oscillator does
for both. With all eight GALs at 15 ns it would fit on paper too, but with only 2.6 ns to spare.

RAM is written while the clock is low, so the clock must be low for at least 60 ns of
each step. An oscillator that promises 45% to 55% gives 61. This is what stops the clock from going up, not the adds.

`python3 tools/timing.py` prints all of it. Nothing has been measured: the machine has not
been built, and none of this counts the board's own wires.

**The carries.** An add is the long job, because each bit's sum waits for the carry from
below. The ALU works carries out two bits at a time: `C2` straight from the inputs, `C4`
from `C2`, `C6` from `C4`, `C7` from `C6`. That is four signals in a row. One bit at a time
would be seven. INC and DEC use the same carries: A is left out, and a carry goes on through 1s, or for DEC through 0s.

**One rule for code.** Store to the UART by naming its cell (`STA RBR`), never with `STI`,
`STA M+`, `STC`, `opS`, `INC` or a block store. Those move MAR on as the write ends, and the UART wants its
address held for 10 ns after a write. RAM asks for no such time.
