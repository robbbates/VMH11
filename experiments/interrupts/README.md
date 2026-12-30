# Interrupts for the emulated processors, and the longer `LMP`: do both fit?

**Yes, on SEQ's pins as they are.** Tried on 29 December 2026, from the fuses. The machine doesn't have it: this is kept for the day that it is wanted.

**The idea is Robb's:** run `/IRQ` into SEQ, and let a step branch on it. An emulator ends each instruction with `DISP JNZ` or `DISP JNC`, and what stands after that is only
reached when PC goes over a page. So a `DISP` that doesn't go when somebody asks lands there too, and costs nothing when nobody does.

| | |
|---|---|
| New step | `disp_irq`, 19: PC stays, MAR stays, and FETCH follows. It is one bit (`S1`) from `disp_low`, 17. So whatever SEQ catches of a line that changes just then, it is in one or in the other |
| Which `DISP`s look | Those with `F0` on: `JNZ`, `JNC`, `JCZ`, `JNN`. A plain `DISP` never does. No code is new |
| Products | One on `S1` for each line: `/IRQ`, and the UART's `INTR` |
| With today's step numbers | Fits: `S1` has 11 of 14, and 13 with both lines |
| With `LMPD` and `LMPA` too, on [the study's](../hardware-study-3/README.md) numbers | Does not fit: `S1` is full |
| With `LMPD` and `LMPA` too, on new numbers | **Fits.** `S0` 11 of 12, `S1` 14 of 14, `S2` 15 of 16, `S3` 15 of 16, `S4` 13 of 14, `S5` 12 of 12. SEQ 101 products, CTL 47 |

`S1` and `S5` are full then, so nothing more goes into SEQ without another search.

**What was run:** the eight fuse files with all of it in them, on 100,000 random instructions, with the two lines pulled at random. 1,258 times a `DISP` or `LMPD` that looks met a line that
asked. **What was not:** any ROM, `../hardware-study-3/edges.py`'s rules but for `/RD`'s, and a line that changes in the middle of a step.

- `numbers.txt`: each step's number. `steps.txt`: the whole table with them.
- `search.c`: the study's `renumber/search.c` with the new step's rule in it. `./search 1 500000 norule wake FILE` found them.
- `steps.py.diff`, `test_gals.py.diff`: what changes in the two tools, on top of what `hardware-study-3/next/make.py DIR lmp2` makes.
