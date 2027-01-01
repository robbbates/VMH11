# Instruction set

**To look something up, use the [cheat sheet](cheat-sheet.md).** It lists every instruction by what it is for, on [one page to print](cheat-sheet.pdf).
This document explains what the sheet only states.

## What an instruction works on

There is one register for sums, **A**, with a carry flag beside it. There is one pointer into RAM, **MAR**. Everything else is in RAM.

| Written | Is | Where |
|---|---|---|
| `r` | A register | One of the 16 cells `$FE00` to `$FE0F`. The instruction byte itself holds its number |
| `v` | A value register | `$FE00` to `$FE07` |
| `i` | An index register | `$FE08` to `$FE0F`. It holds the low half of a pointer |
| `cell` | A cell | Any byte of page `$FE`. The byte after the instruction is its address |
| `M+` | The RAM byte that MAR points at | Anywhere. MAR moves on by one afterwards |
| `#n` | A number | The byte after the instruction, in ROM |
| `#p` | A page, the high half of an address | The last byte of the instruction, in ROM |

**A register is a cell.** `LDA 5` as a register and as a cell read the same byte, `$FE05`. As a register it takes one byte and two steps, and as a cell two and three.
So the names that a program uses most go into the first 16 cells. The assembler sees which form fits.

| Which registers | What they have |
|---|---|
| All 16 | `LDA r`, `STA r`, `INC r`, `ADDS r`, `LML r,#p` |
| 0 to 7, for values | `STC v,#n`, `XOR v`, `ADCS v` |
| 8 to 15, for pointers | `NXA i`, `NXD i`, `LML i`, `POP i`, `STA (i)` |

For anything else, name them as cells: it works the same, and takes a byte and a step more. So a stack's pointer goes into 8 to 15, and a number that is
added to or compared into 0 to 7.

## Two halves of the codes

| Code | What it holds |
|---|---|
| `$80` to `$FF` | The first digit is the instruction, and the second is the register: `$93` is `STA 3`. With `$D`, `$E` and `$F` it matters if the register is below 8: `$E3` is `XOR 3`, and `$EB` is `POP 11` |
| `$70` to `$7F` | `NXA` and `NXD`. The last three bits are the register, from 8 on: `$72` is `NXA 10` |
| `$00` to `$17`, `$20` to `$3F`, `$60` to `$6F` | The last three bits are the function, or the condition of a jump: `$6C` is `$68` + 4, `ADD cell` |
| `$18` to `$1F`, `$40` to `$5F` | One instruction each, and 12 of them are free. What a free one does is not defined, and the assembler never writes it |

The codes stand in no order that would help a reader: they were chosen so that the machine needs few gates for them. [The cheat sheet](cheat-sheet.md#from-a-code-to-its-instruction) goes from a code to its instruction.

## The functions

| f | Written | A becomes | Carry |
|---|---|---|---|
| 0 | `LDA` | The other byte | |
| 1 | `AND` | A and the other byte | |
| 2 | `OR` | A or it, or both | |
| 3 | `XOR` | A or it, not both | |
| 4 | `ADD` | A + it | On if the sum passed 255 |
| 5 | `ADC` | A + it + carry | The same |
| 6 | `SUB` | A - it | On if it had to borrow |
| 7 | `SBB` | A - it - carry | The same |

- **Shifts.** `LDA A` would do nothing, so that code shifts A right instead: the carry goes in at the top, and the bit that falls out is the new carry. It is written
  `SHR A` too. `ADD A` shifts left, and `ADC A` rotates left through the carry.
- **With an S**, as `ADDS`, the answer goes to A **and** back to where the other byte came from. `LDA #5`, `ADDS X` adds 5 to X.
  `SUBS X` makes X = A - X.
- **`INC` and `DEC`** stand where `LDAS` and `ANDS` would. They do not use A, but A has the new value afterwards, so a jump can test it. The carry stays as it
  was: they can stand inside a long addition.

## The conditions

| c | Written | Jumps if |
|---|---|---|
| 0 | `JMP` | Always |
| 1 | `JCZ` | Carry, or A = 0. After `SUB`: A was less, or the same |
| 2 | `JZ` | A = 0 |
| 3 | `JNZ` | A is not 0 |
| 4 | `JC` | Carry. After `SUB`: A was less |
| 5 | `JNC` | No carry. After `SUB`: A was the same, or more |
| 6 | `JN` | A is negative: `$80` or more |
| 7 | `JNN` | A is not negative |

There is no zero flag and no negative flag: both are read from A at the moment of the jump. So only what is in A can be tested, but every new value in A can be.

## Where MAR is afterwards

MAR is the only way into RAM, so it is worth knowing where the last instruction left it. There are four rules:

1. **`M+` moves it on by one,** whether it reads or writes. That is what makes it cheap to go through a row of bytes.
2. **A register does the same.** After `LDA r` or `STA r` MAR is on the cell after r. So `LDA 4`, `LDA M+` reads registers 4 and 5.
3. **Naming a cell leaves MAR on it,** if the cell is only read or stored: `op cell`, `STA cell`, `LDM cell`. If the instruction works on the cell, as `opS`, `INC` and
   `STC` do, MAR has moved on past it.
4. **`DEC` and `POP` leave MAR where the cell now points,** in page `$FE`. That is for stacks: see below.

Instructions that touch no RAM leave it alone.

## Pointing MAR at something

| To reach | Write | Bytes | Steps |
|---|---|---|---|
| The cell X | `LDM X` | 2 | 2 |
| The byte of page `$FE` that X points to | `LML X` | 1 or 2 | 2 or 3 |
| The byte of page p that X points to | `LML X,#p` | 2 or 3 | 3 or 4 |
| A fixed address | `LML #n,#p` | 3 | 3 |
| Where a pointer of two registers points, low half first | `LDA X`, `LMP` | 2 | 5 |
| The same, and take the byte there | `LDA X`, `LMPA` | 2 | 6 |
| The same, and jump by the byte there | `LDA X`, `LMPD` | 2 | 6 |
| **The byte after that, moving the pointer on, and take it** | **`NXA X`** | **1** | **6** |
| **The same, and jump by it** | **`NXD X`** | **1** | **6** |
| The same three, by hand, for a pointer that is not in 8 to 15 | `INC X`, `LMP` and what follows | 2 | 6 to 7 |

The fewer bytes and steps are for a register. **`LMP`** takes the high half from the RAM byte at MAR and the low half from A. After `LDA X` or `INC X`, A is the pointer's low half and MAR is on
its high half, so everything is in place.

**`NXA i` goes to the next byte.** It adds 1 to the pointer in registers i and i + 1, all sixteen bits of it, points MAR there and takes the byte. MAR is behind that byte afterwards, and the carry
is as it was. This is what an interpreter does all day, with the program that it reads.

**`NXD i` goes to the next byte and jumps by it,** as [`DISP`](#jumps) does. **Once in 256 bytes it does not jump.** The pointer has come to a new page then, and there was no step left to do both. So `NXD` does what `NXA` does, with the
byte in A, and the program goes on behind it. There has to be what ends the job:

```
        NXD PTR         ; to the next byte's handler
        LDA PTR         ;   (once in 256 times it comes by here: the pointer has moved, and only the jump is wanted)
        LMPD
```

An interpreter needs those two lines once, and each of its handlers ends with `NXD PTR` and a short jump to them, or has them behind it.

**`LMPA` is `LMP` and `LDA M+` in one, and `LMPD` is `LMP` and `DISP` in one.** Each is a byte and a step less than the two. They are for a pointer that is to stay where it is, or that a program has set anew.
`LMPD` takes `JNZ` or `JNC`: `INC X`, `LMPD JNZ` goes to the next instruction of an interpreter, and falls through when the low half has come round to 0. It is [the one jump that listens](#jumps) if somebody asks.
When it falls through because the condition is false, MAR has moved on past the byte, just as after `LMP`, `DISP JNZ`.

| By hand | One |
|---|---|
| `INC i`, a jump for the new page, `LMPA` | `NXA i` |
| `INC i`, `LMPD JNZ` | `NXD i` |
| `LMP`, `LDA M+` | `LMPA` |
| `LMP`, `DISP` | `LMPD` |
| `LMP`, `DISP JNZ` | `LMPD JNZ` |
| `LMP`, `DISP JNC` | `LMPD JNC` |

What stands on the left is still right where a program jumps into the middle of it. `tools/asm.py --pairs` lists where they stand in a source.

## Stacks

A stack is a cell that holds the address of the next free byte, and it lies in page `$FE`, growing up. Call the cell SP:

| | Write | Bytes | Steps |
|---|---|---|---|
| Push A | `STA (SP)`, `INC SP` | 2 | 6 |
| Pop A | `POP SP` | 1 | 4 |
| Drop a byte, and look at it later | `DEC SP` | 2 | 4 |

That is with SP in an index register. In any other cell, each instruction of the push and the pop takes a byte and a step more. `DEC` is the same for every cell.

- **A two-byte entry goes in high half first.** Then its low half comes off first, and a sum starts with that: `POP SP`, `ADDS TL`, `POP SP`, `ADCS TH` adds the top of a stack to T. `POP` leaves the carry alone.
- **`POP` is one instruction, and a push is not.** Pushing has to add 1 to the pointer, and only the ALU can add, through A. But A is where the byte is. So the byte is stored first
  and the pointer moves after, and A has the pointer at the end.
- **`DEC SP`** leaves MAR at the byte that was dropped. So `DEC SP`, `ADD M+` would take it into a sum, but A holds the pointer by then. It is for a byte that goes
  elsewhere: `DEC SP`, `LMH M+`.
- A stack with two-byte entries can keep all low bytes in one page and all high bytes in another. Then one pointer moves by one for both. Zork's stack does.

## Jumps

**A label.** The long form is 3 bytes: the page, and then the low byte. The short form leaves the page out: 2 bytes and 2 steps, and it reaches any
byte of the page that its own second byte is in. A source says `JZ X`, and the assembler writes the short one where it can.

**`DISP`** jumps by one byte of RAM, the one at MAR. The page is its low five bits, and the low byte is all of it: the byte `$A5` is a jump to `$05A5`. It takes a condition,
and MAR moves on whether it jumps or not. This is how a program in RAM picks what the ROM does next. It takes 2 steps, one of them to read the byte. `LMPD` points MAR there first, and `NXD` moves a pointer on to it.

**An `LMPD JNZ` or `LMPD JNC` that would go may stay, if somebody asks.** They look at `/IRQ` and the UART's interrupt line. If either asks, they do not jump, and the program goes on behind them. MAR
has not moved then: it is still on the byte, where it would be one further if the condition had been false. Nothing asks today, so no ROM looks which of the two it was. **`LMPD`, `DISP` and `NXD` never listen.** So an interpreter that wants
to be asked goes to its next instruction with `NXD` where the program runs straight on, and with `LMPD JNZ` after a jump: every loop has one.

### Places

DISP has one byte to make a whole address from, so it can jump to 256 places and no
others: the ones in the lower 8K whose page is their low byte AND 31. Page 0 has `$0000`, `$0020`, `$0040`
and on to `$00E0`. Page 1 has `$0101`, `$0121` to `$01E1`. Page 31 has `$1F1F` to `$1FFF`.
They are 32 bytes apart, and 33 from one page to the next.

So whatever DISP is to reach has to start at a place. In the assembler:

| Written | Does |
|---|---|
| `PLACE` | The next instruction starts at the next place. The bytes before it, 0 to 32 of them, are not used. The instruction before `PLACE` must be a jump away, or the program would run into them |
| `STI #@NAME` | Stores the byte that DISP jumps to NAME by: its low byte. The assembler stops if NAME is not at a place |
| `LOOSE` | The piece of code from here to its first jump away or `RET` may stand anywhere, for it is only ever jumped to or called. The assembler puts such pieces into the bytes that a `PLACE` would leave unused, wherever they fill them best. In the listing a piece stands where it was put, and the `LOOSE` line, which stays, has that address beside it |

**When every place is taken.** The ROM that runs CP/M jumps by the Z80's own code, so each
of the first 256 places is the handler of one code, and which place is not for the assembler to
choose. Such a source names them:

| Written | Does |
|---|---|
| `PLACE $41` | The piece of code from here to its first jump away stands at the place that DISP reaches by the byte `$41`. The pieces may be written in any order |
| `LOOSE` | As above: a piece that may stand anywhere. In such a source all code that is not at a place is `LOOSE` |

A place is 32 bytes, and a piece may be longer, or have no place and be longer than
anything that is left. So here the assembler cuts. A piece goes where it must, or where it fits,
as far as it fits, and the assembler puts in a jump to the rest, which is the next piece to
find a home: `JMP ON12`, and `ON12:` where the rest starts. A cut is made between two
instructions, never inside a row of `STI` or between the two halves of a jump, and costs 3
bytes and 3 steps, or 2 steps if the rest fits into the same page. The longest pieces are put in first.

A source can say which pieces a cut would hurt most, and those are put in before all the others:

| Written | Does |
|---|---|
| `LOOSE $38` | A piece that is jumped to from page `$38`: it goes there whole if the page has the room, for a jump inside a page is a step shorter |
| `LOOSE WHOLE` | A piece that is never cut, wherever it goes: for one that a program runs through often. These are put in after the pieces that name a page |

**When one byte is not enough.** A Z80 has codes of two bytes, and the second one wants 256 places of its own. DISP cannot reach them, but
`RET` can go to any address that a program has put into two cells. So these places are the source's own to choose, and 8 bytes apart:

| Written | Does |
|---|---|
| `PREFIX $CB,$27` | From here on, the code c after `$CB` has its place at page (c AND 7) XOR `$27`, low byte c |
| `PREFIX $100,$30,15` | With a third number, that is ANDed in place of 7: page (c AND 15) XOR `$30`. These places are 16 bytes apart and take 4K, where the others are 8 bytes apart and take 2K. The 6809's ROM has its postbytes there |
| `PLACE $CB,$3F` | The piece stands at the place of the code `$3F` after `$CB` |
| `OTHERS $CB,$80,$9F,NONE` | Every code after `$CB` from `$80` to `$9F` that has no `PLACE` of its own gets a jump to NONE |

[`z80.md`](z80.md#a-code-after-a-prefix-is-an-address-too) has what the ROM does to get there.

The very last place of the ROM, the one that ends at `$3FFF`, may be longer than its bytes: the program counter is 14
bits, so the instruction after `$3FFF` is the one at `$0000`, and the assembler lets the piece run on into whatever
is there. The 6809's ROM uses it once, and says so where it does.

The listing of such a source is in the order of the source, not of the ROM. Each line has
the address it was put at, the jumps that were put in are shown with a `+`, and after the
last line that stands in a place comes the number of that place's bytes that are not used.
[`z80.md`](z80.md#how-the-rom-is-laid-out) has what that looks like.

## Calls

PC, which points at the next instruction in the ROM, cannot put its value on the bus, so it cannot be saved. It does not have to be: the program is in ROM, so the assembler already knows every return address, and puts it in the
CALL.

| Written | Becomes | |
|---|---|---|
| `CALL X` | `1D`, `R_X`, page back, low byte back, page of X, low byte of X | 6 bytes, 6 steps. A is left alone |
| `CALL X,Y` | the same | X returns to Y instead of here |
| `CALL X/Y` | the same | X is entered at Y, its other way in. The way back still goes in X's cells |
| `RET X` | `1A`, `R_X` | 2 bytes, 4 steps |

`R_X` is a pair of cells that belongs to X: page, then low byte. So a routine cannot call itself, even through another one. The assembler gives one pair to several routines if no
two of them are ever under way at the same time.

`#>NAME` is the page of an address, and `#<NAME` its low byte.

## Storing bytes from the ROM

ROM cannot be read as data. A table or a text is stored by the program, a byte at a time. There are three ways, and the assembler picks:

| | Code | Bytes for n |
|---|---|---|
| `STI #n` | `44 nn` | 2 n |
| A block: bytes until the first 0, which is stored too | `42 ... 00` | n + 1 |
| `STC`: one or two bytes to a cell, by its name | `54 cc nn`, `55 cc aa bb`, or `D0`+v `nn` | 3, 4, or 2 |

## The UART

The UART is eight cells, `$F8` to `$FF`. Read them as cells. **Write them with `STA cell` only.** `STI`, `STC`, `STA M+`, `opS`, `INC` and a block move MAR on
as the write ends, and the UART wants its address held for 10 ns longer. `$F0` to `$F7` are for whatever hangs on the expansion header.

## What happens inside

[`gal/steps.txt`](../gal/steps.txt) has every instruction as the row of steps that it is, and [`hardware.md`](hardware.md#the-sequencer) explains how to read it.
