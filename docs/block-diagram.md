# The block diagram

![VMH11: ROM, PC, sequencer and control over RAM, MAR, UART and ALU, around one 8-bit bus](block-diagram.svg)

New here? [The walkthrough](walkthrough.md) explains every block and every word on this page.

In each step one block talks on the bus and another listens. That is the move in the machine's name. Code in ROM and data in RAM are apart, with an address of their own each: that is the Harvard part. The program in ROM makes a second machine, whose programs and data share RAM: that one is Von Neumann's.

- **11 chips, and no more.** Eight of them are 22V10s: two each for PC, MAR and the ALU, and one each for SEQ and CTL.
- **There is no instruction register.** SEQ holds the number of the step, and goes from step to step by a table, [`gal/steps.txt`](../gal/steps.txt). 63 steps make 244 codes.
- **16 registers,** which are the first cells of page `$FE`. Stacks live in RAM.
- **One clock** of 7.3728 MHz, for the machine and the UART. The blocks get it as `CLKD`.
- `INTR` and `/IRQ` reach SEQ. If one of them asks, an `LMPD JNZ` or `LMPD JNC` does not go. Nothing asks today: they are there for a timer or a card of your own.

## An instruction is a row of steps

The first is always FETCH: the ROM's byte goes to SEQ, and if it names a register, to MAR too.

| After FETCH | Step 2 | Step 3 | Step 4 | Step 5 | Step 6 |
|---|---|---|---|---|---|
| `LDA` register | RAM to A | | | | |
| `INC` register | RAM + 1 to A | A to RAM | | | |
| `POP` pointer | RAM − 1 to A | A to RAM and MAR low | RAM to A | | |
| `LMP` | RAM to MAR high | A to MAR low | | | |
| Jump | ROM: the page | ROM to PC, with the page | | | |
| `DISP` | RAM to PC: the low byte, and the page in it | | | | |
| `LMPD` | RAM to MAR high | A to MAR low | RAM to PC, as `DISP` | | |
| `LMPA` | RAM to MAR high | A to MAR low | RAM to A | | |
| `NXA` pointer | RAM + 1 to A | A to RAM | RAM to MAR high | A to MAR low | RAM to A |
| `NXA`, over the end of a page | RAM + 1 to A | A to RAM: it is 0 | RAM + 1 to A | A to RAM and MAR high, 0 to MAR low | RAM to A |
| `NXD` pointer | RAM + 1 to A | A to RAM | RAM to MAR high | A to MAR low | RAM to PC, as `DISP` |
| `RET` | ROM to MAR: a cell | RAM: the page | RAM to PC | | |
| `CALL` | ROM to MAR: a cell | ROM to RAM: the page back | ROM to RAM: the low byte back | ROM: the page there | ROM to PC |

## What F2-F0 mean

| F2-F0 | In the ALU | In a jump |
|---|---|---|
| 000 | Load (from A: shift right. With S0: add 1) | Always |
| 001 | AND (with S0: take 1 off) | If carry or zero |
| 010 | OR | If zero |
| 011 | XOR | If not zero |
| 100 | Add | If carry |
| 101 | Add with carry | If no carry |
| 110 | Subtract | If negative |
| 111 | Subtract with borrow | If not negative |

What is in which ROM bank is in [`wiring.md`](wiring.md#rom-sst39sf040-55-in-a-plcc-32). To change the picture, change the tables in [`tools/block_diagram.py`](../tools/block_diagram.py) and run it.
