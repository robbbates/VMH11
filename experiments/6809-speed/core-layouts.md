# The 6809's core: four ways to lay it out, on paper

For the stage in notes/stage-6809-core.md, 29 December 2026. The layouts were
counted before any handler was changed, and this page was written when the work was done: so the columns A and B have
what was measured, and where the count on paper was wrong it says so. The measurements it starts from are in the
[README](README.md) beside it. What was built, and what each change brought, is in
[`notes/handoff-6809.md`](../../notes/handoff-6809.md#the-core-laid-out-anew).

## What is fundamentally needed

A 6809 instruction, done by this machine, is four things. Each has a least number of steps that no layout gets under,
because of two facts about the machine: **MAR is the only way into RAM, and A is the only way to move a byte.**

| | The least | Why |
|---|---|---|
| Go to the next instruction | 9 steps after one byte, 11 after more | PC is two cells. `INC` moves it by 1, 3 steps, or `LDA #n`, `ADDS` by more, 5. `LMP` points MAR there, 3, and `DISP` goes, 3. MAR cannot be kept: every cell that an instruction touches moves it, and it cannot be read back |
| Find the code for a postbyte | 12 steps | `DISP`'s 256 places belong to the codes. Anything else is two stores and a `RET`: the postbyte into the low byte, one sum for the page, and 4 for the `RET` |
| Come back from there to the instruction | 8 steps | Which instruction it was has to be kept, 4, and gone to, 4. There are 56 instructions with a postbyte and 220 postbytes, and the ROM has room for each once, not for each pair |
| Store a byte through a pointer | 10 steps beside the byte | A has the byte, so MAR's high half cannot come from A. It goes round through the page `SCR`: 5 to put it there, 5 to point |

So an instruction with a postbyte takes 20 steps to get to its postbyte's code and back, and 11 to the next
instruction: 31, before its address is worked out or anything done with it. A 6809 takes 4 to 9 cycles for the whole
of such an instruction, which is 30 to 66 steps' time. That is the wall, and it was there before this stage.

**Measured on `main`,** over LIFE, B8Script's SIEVE, a loop in BASIC and in XBASIC, and ASMB, each weighed alike: 42% of
all instructions have a postbyte and take 54% of the steps. 24% are branches. 16% have a number after the code. The
flags are an eighth of the steps, and half of that is V.

## The four

**A. As it was on `main`.** PC on the instruction until its end. The postbyte's place (8 bytes, in 8 pages) loads the
offset and jumps to a routine for its mode and register. That puts the address into `EL` and `EH`, moves PC past the
instruction, and goes back; the instruction fetches `EL` and `EH` again. Every flag after every sum.

**B. The one chosen.** Three things are changed, and each takes out something that one handler did and the next undid:

1. *The postbyte's place does the sum itself.* A place has 16 bytes, in the pages `$30` to `$3F`, and its register and
   offset are written into it. The page is one `OR` away (PC has six bits for a page), where it was an `AND` and an
   `XOR`. So no load of the offset, no jump to a routine: 5 steps.
2. *The address is handed over and not stored.* Its low byte in the register `EL`, its high byte in A. An instruction
   points MAR there in 4 steps, where storing the pair and fetching it again took 9. One that stores puts A straight
   into `SCR`: 5 where it was 7.
3. *PC is moved once.* The postbyte's place leaves PC alone, and the instruction ends with the same 11 steps as any
   other of two bytes. Before, the place moved PC and the instruction then fetched it again: 15 or 16.

And two that are not about the postbyte:

4. *V is a note.* A subtract or a compare leaves its numbers, and V is worked out when something asks.
5. *A second byte is one `INM` further on.* A pair of bytes in memory was read by pointing MAR twice, 5 steps each time.
   For the low half first, `INM` after the first pointing does it in 2, across a page too.

**C. The postbyte by `DISP` as well.** `DISP` is 3 steps where two stores and `RET` are 10, so let the postbyte use
it. Then a postbyte comes to the place of the code with the same number, and every one of the 256 places has to ask
first which it is. What it can ask by is A or the carry, which the instruction before would have to leave in a known
state. On paper: a short jump at the head of every place, 2 steps for every instruction. And an instruction with a
postbyte has to say where to go on before it does the `DISP`, which moves MAR off the postbyte: 7 steps to point it
back. That is 2 + 4 + 7 + 2 + 3 + 2 = 20 steps to reach the postbyte's code, where B takes 16. (The first count left
the 7 out, and had C ahead by 2%.)

**D. PC moved on first.** Each handler adds its length to PC at its start, so that a branch or a call has the address
after the instruction ready. On paper: the add is 5 steps and a test of the carry 2, and the end is then 8 steps: 15
where B has 11. A call saves 7 and a branch nothing.

## The ten commonest instructions

Steps, with the 3 of the `DISP` that brings each one in counted at the end of the one before. A and B are measured, in
the five jobs: a branch's number is the mean of the times it was taken and the times it was not. C and D are counted
on paper from B.

| Instruction | Of all instructions | Cycles on a 6809 | A | B | C | D |
|---|---|---|---|---|---|---|
| `ROR 5,U` | 10.8% (all `ROR` with a postbyte) | 7 | 107 | 74 | 80 | 78 |
| `LDA 5,U` | 7.1% (all `LDA` with a postbyte) | 5 | 71 | 55 | 61 | 59 |
| `CMPA #` | 6.7% | 2 | 47 | 32 | 34 | 36 |
| `BNE` | 5.6% | 3 | 30 | 26 | 28 | 28 |
| `BCS` | 5.4% | 3 | 19 | 18 | 20 | 22 |
| `LEAX n16,U` | 4.3% (all `LEAX`) | 8 | 90 | 75 | 76 | 79 |
| `BEQ` | 4.3% | 3 | 17 | 16 | 18 | 20 |
| `RTS` | 3.5% | 5 | 41 | 35 | 37 | 35 |
| `BHI` | 2.9% | 3 | 15 | 15 | 17 | 19 |
| `CMPX #` | 2.8% | 4 | 73 | 66 | 68 | 70 |

A 6809's cycle at 1 MHz is 7.4 steps' time. So in B a branch that is not taken, 15 steps, is faster than on the 6809,
and `CMPA #` is at less than half its speed: of its 32 steps 11 go to the next instruction and 12 are flags.

The count on paper for B, before it was built: 54 for `LDA 5,U`, 76 for `ROR 5,U`, 36 for `CMPA #`. Two things that
were found while building took the rest off: `SBB A` makes a byte of the carry in 2 steps where the ROM had used 4, and
the cells of V's note stand after A, so that a compare reads and stores them with `M+`.

## The choice

B. C and D each cost every instruction something to save a few some. B takes only steps out.

What B does not change: the least numbers in the first table. After it an instruction with a postbyte still spends 30
steps before its own work (16 to the postbyte's place, 10 there for `5,U`, 4 back), and that is a quarter of all steps.

## What was thought of for B and left out

| | On paper | Why not |
|---|---|---|
| One cell for N and Z | 2 steps on every instruction that sets both | `LEAX` and `MUL` set Z and leave N. With N on and the answer 0 both have to be on, and no one byte says that and is also the answer |
| C kept in the machine's carry from one instruction to the next | 6 steps on every sum | The way to the next instruction adds to PC, and a postbyte's place adds too |
| C as bit 0 of its cell | 4 steps on every shift to the right, which would store the byte it shifted | 2 steps more on every branch on C. LIFE has more of those than of shifts |
| The pieces that the postbytes' places go on to, all in one page | 2 steps on every instruction with a postbyte: only the low byte of the way back is stored | It takes two registers: 0.7% in all, for a rule that every way back must keep |
| A way of its own for each (instruction, postbyte) pair that programs use most | 15 to 20 steps on those | Which pairs depends on the program: B8Script's are not BASIC's. And every other postbyte of that instruction pays 5 steps for the test |
