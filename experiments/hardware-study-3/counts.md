# The first count of part 2: its tables

Made by `counts.py report` (the README says how). Eight programs; FILES has no measuring tool. The waits for a key are left out. The Z80's run is without
Turbo Pascal. Every number is of the runs the measuring tools make, which are the programs at work: benchmarks, games, compilers, CP/M's own programs.

b8script: 75 runs of the model, 3,668,808,455 steps, 1,492,841,780 instructions
basic: 14 runs of the model, 19,200,191 steps, 7,832,813 instructions
cpm: 22 runs of the model, 5,077,455,979 steps, 2,140,570,629 instructions
lisp: 28 runs of the model, 88,519,989 steps, 36,722,260 instructions
zork: 11 runs of the model, 1,093,975,077 steps, 437,647,142 instructions
apple1: 272 runs of the model, 2,835,711,798 steps, 1,164,811,297 instructions
z80: 5 runs of the model, 1,275,546,269 steps, 525,062,126 instructions
pascal: 9 runs of the model, 3,445,696,189 steps, 1,307,189,373 instructions

### Steps for an instruction, and how many of the steps are a FETCH

|  | b8script | basic | cpm | lisp | zork | apple1 | z80 | pascal |
|---|---|---|---|---|---|---|---|---|
| steps for an instruction | 2.46 | 2.45 | 2.37 | 2.41 | 2.50 | 2.43 | 2.43 | 2.64 |
| FETCH, % of steps | 40.7 | 40.8 | 42.2 | 41.5 | 40.0 | 41.1 | 41.2 | 37.9 |

### Where the steps go: by instruction, % of all steps (its FETCH counted with it)

| Instruction | b8script | basic | cpm | lisp | zork | apple1 | z80 | pascal | most |
|---|---|---|---|---|---|---|---|---|---|
| STA r | 5.9 | 8.2 | 13.4 | 5.7 | 6.8 | 16.6 | 11.0 | 5.5 | 16.6 |
| LMP | 7.0 | 6.3 | 16.5 | 15.3 | 5.8 | 13.0 | 13.4 | 7.0 | 16.5 |
| LDA r | 10.6 | 9.3 | 12.1 | 10.5 | 7.0 | 7.8 | 10.7 | 8.4 | 12.1 |
| DISP | 5.2 | 2.5 | 11.3 | 1.6 | 2.1 | 10.5 | 10.0 | 2.5 | 11.3 |
| LDA M+ | 6.0 | 8.8 | 6.8 | 10.9 | 6.1 | 7.3 | 5.5 | 3.3 | 10.9 |
| INC r | 10.8 | 3.8 | 8.7 | 2.3 | 6.1 | 4.8 | 6.7 | 9.3 | 10.8 |
| Jcc short | 10.7 | 10.2 | 3.6 | 6.6 | 7.8 | 2.7 | 2.3 | 1.7 | 10.7 |
| LML r,#p | 2.2 | 8.1 | 2.0 | 2.6 | 5.1 | 4.7 | 2.9 | 2.8 | 8.1 |
| STA cell | 0.3 | 3.0 | 1.4 | 2.5 | 6.9 | 0.4 | 2.8 | 7.6 | 7.6 |
| ADDS r | 1.5 | 1.6 | 4.1 | 0.7 | 1.5 | 7.5 | 6.0 | 1.7 | 7.5 |
| SUB #n | 6.9 | 1.6 | 0.0 | 1.3 | 1.4 | 0.7 | 0.0 | 0.4 | 6.9 |
| Jcc | 3.1 | 2.2 | 0.2 | 3.2 | 6.1 | 0.9 | 2.4 | 6.8 | 6.8 |
| LDA cell | 0.3 | 4.0 | 0.9 | 2.8 | 6.1 | 1.1 | 1.5 | 5.8 | 6.1 |
| LML A,#p | 5.5 | 2.9 | 0.0 | 0.1 | 2.3 | 1.9 |  | 0.0 | 5.5 |
| ADD #n | 0.4 | 0.7 | 0.2 | 5.0 | 0.3 | 0.3 | 0.4 | 1.0 | 5.0 |
| INM | 0.8 | 2.0 | 4.7 | 1.8 | 0.1 | 1.4 | 2.2 | 0.1 | 4.7 |
| LDA #n | 0.3 | 1.0 | 3.1 | 1.3 | 3.3 | 4.6 | 4.4 | 4.6 | 4.6 |
| POP i | 4.5 |  |  |  |  |  |  | 4.6 | 4.6 |
| ADD A | 1.1 | 0.2 | 0.6 | 0.1 | 3.7 | 0.1 | 0.7 | 2.2 | 3.7 |
| STA (i) | 3.4 |  |  |  |  |  |  | 3.0 | 3.4 |
| STA M+ | 0.6 | 2.2 | 2.2 | 3.2 | 1.8 | 2.2 | 3.0 | 2.1 | 3.2 |
| OR M+ | 2.9 |  |  |  | 0.1 |  |  |  | 2.9 |
| ADCS v | 1.2 | 0.4 | 0.8 | 0.0 | 2.6 | 0.8 | 1.0 | 2.9 | 2.9 |
| LML cell,#p | 0.0 | 2.8 | 0.2 | 1.1 | 0.3 |  | 0.2 | 0.0 | 2.8 |
| STI #n | 0.8 | 2.8 | 2.5 | 1.4 | 0.5 | 0.0 | 1.7 | 0.2 | 2.8 |
| DEC cell | 0.4 | 0.9 | 0.1 | 0.5 | 0.9 | 2.7 | 0.3 | 1.2 | 2.7 |
| JMP | 0.6 | 0.7 | 0.1 | 1.4 | 0.9 | 0.1 | 0.9 | 2.6 | 2.6 |
| CALL X | 1.6 | 1.8 | 0.1 | 2.5 | 2.6 | 0.1 | 0.3 | 2.1 | 2.6 |
| AND #n | 0.6 | 0.5 | 0.3 | 2.2 | 1.0 | 0.1 | 0.7 | 0.6 | 2.2 |
| SUB cell | 0.3 | 2.0 | 0.0 | 0.1 | 0.3 | 0.9 | 0.0 | 1.0 | 2.0 |
| INC cell | 0.0 | 1.7 | 0.1 | 1.9 | 0.6 | 0.0 | 0.1 | 0.5 | 1.9 |
| ADD cell | 0.6 | 0.0 |  | 0.0 | 1.8 | 0.6 | 0.0 | 0.6 | 1.8 |
| RET X | 1.0 | 1.2 | 0.1 | 1.8 | 1.7 | 0.1 | 0.9 | 1.4 | 1.8 |
| SBB A |  |  | 1.2 |  |  | 1.3 | 1.7 |  | 1.7 |
| LMH M+ | 0.1 | 0.2 | 0.9 | 1.4 | 0.4 | 0.1 | 1.3 | 1.1 | 1.4 |
| XOR #n | 0.1 | 0.9 | 0.1 | 1.4 | 0.7 | 1.4 | 0.5 | 0.6 | 1.4 |
| STC cell,#n | 0.1 | 1.3 | 0.0 | 0.4 | 0.4 | 0.0 | 0.4 | 0.3 | 1.3 |
| block | 0.0 | 0.0 |  | 1.1 | 0.0 | 0.0 |  | 0.3 | 1.1 |
| LML M+,#p |  |  |  |  |  | 1.1 |  |  | 1.1 |
| SUB M+ |  |  | 0.8 |  |  |  | 1.1 |  | 1.1 |

### By kind, % of all steps

| Kind | b8script | basic | cpm | lisp | zork | apple1 | z80 | pascal |
|---|---|---|---|---|---|---|---|---|
| load, logic and sums into A | 31.4 | 30.9 | 26.9 | 37.2 | 34.8 | 27.1 | 28.2 | 31.1 |
| sums into a cell, INC, DEC, POP | 19.1 | 9.7 | 13.9 | 6.8 | 12.1 | 16.5 | 14.9 | 21.0 |
| stores (STA, STI, STC, block) | 11.1 | 18.0 | 19.6 | 14.8 | 16.6 | 19.4 | 19.1 | 19.0 |
| pointing MAR (LML, LMH, LDM, LMP, INM) | 15.8 | 22.2 | 24.2 | 23.7 | 14.7 | 22.5 | 20.8 | 11.7 |
| jumps | 14.8 | 13.6 | 4.0 | 11.7 | 15.4 | 3.8 | 5.9 | 11.2 |
| DISP | 5.2 | 2.5 | 11.3 | 1.6 | 2.1 | 10.5 | 10.0 | 2.5 |
| CALL and RET | 2.6 | 3.0 | 0.2 | 4.2 | 4.3 | 0.2 | 1.2 | 3.5 |

### What each block of the machine does, % of all steps

| In a step | b8script | basic | cpm | lisp | zork | apple1 | z80 | pascal |
|---|---|---|---|---|---|---|---|---|
| the ROM talks (PC counts) | 58.7 | 64.2 | 49.3 | 62.8 | 64.3 | 51.4 | 52.6 | 58.6 |
| RAM or the UART talks | 26.1 | 23.4 | 31.4 | 24.4 | 20.0 | 27.9 | 28.8 | 23.9 |
| A talks | 15.2 | 12.4 | 19.4 | 12.9 | 15.7 | 20.7 | 18.6 | 17.4 |
| nobody talks | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| RAM is written | 11.3 | 11.9 | 14.2 | 9.8 | 11.8 | 14.9 | 14.0 | 14.9 |
| RAM is neither read nor written | 62.6 | 64.8 | 54.4 | 65.8 | 68.2 | 57.2 | 57.2 | 61.2 |
| the ALU makes a new A | 22.4 | 17.2 | 17.9 | 20.0 | 19.8 | 18.4 | 18.6 | 21.7 |
| the ALU does nothing | 77.6 | 82.8 | 82.1 | 80.0 | 80.2 | 81.6 | 81.4 | 78.3 |
| MAR is loaded or counts | 75.9 | 82.5 | 85.7 | 82.1 | 74.3 | 83.6 | 82.3 | 72.0 |
| MAR stands still | 24.1 | 17.5 | 14.3 | 17.9 | 25.7 | 16.4 | 17.7 | 28.0 |
| PC counts or is loaded | 60.7 | 65.3 | 53.0 | 63.8 | 65.4 | 55.0 | 56.2 | 59.8 |
| PC stands still | 39.3 | 34.7 | 47.0 | 36.2 | 34.6 | 45.0 | 43.8 | 40.2 |
| RAM is idle and the ALU is idle | 57.6 | 62.1 | 51.4 | 59.9 | 62.1 | 52.6 | 52.8 | 55.9 |
| RAM is idle and MAR stands still | 13.6 | 10.6 | 5.1 | 13.4 | 15.8 | 6.6 | 8.0 | 13.1 |

### The steps themselves, % of all steps

| Step | b8script | basic | cpm | lisp | zork | apple1 | z80 | pascal |
|---|---|---|---|---|---|---|---|---|
| FETCH | 40.7 | 40.8 | 42.2 | 41.5 | 40.0 | 41.1 | 41.2 | 37.9 |
| a_ram+ | 7.9 | 7.9 | 12.4 | 6.3 | 7.9 | 14.0 | 11.8 | 8.8 |
| op_ram+ | 9.8 | 9.4 | 9.9 | 11.0 | 6.8 | 7.7 | 8.8 | 5.9 |
| op_rom | 4.4 | 2.4 | 2.0 | 5.6 | 3.7 | 3.8 | 3.1 | 3.9 |
| jump_short | 5.5 | 5.3 | 1.9 | 3.5 | 4.2 | 1.4 | 1.2 | 0.9 |
| a_marl | 2.3 | 2.1 | 5.5 | 5.1 | 1.9 | 4.3 | 4.5 | 2.3 |
| ram_marh_lmp | 2.3 | 2.1 | 5.5 | 5.1 | 1.9 | 4.3 | 4.5 | 2.3 |
| cell_op | 4.7 | 2.7 | 4.6 | 1.9 | 3.6 | 4.6 | 4.8 | 5.0 |
| rom_marh | 2.7 | 4.4 | 0.7 | 1.2 | 2.6 | 2.6 | 1.0 | 1.0 |
| op_ram | 1.7 | 2.2 | 0.3 | 1.1 | 3.0 | 0.9 | 0.6 | 4.1 |
| disp_page | 1.7 | 0.8 | 3.8 | 0.5 | 0.7 | 3.5 | 3.3 | 0.8 |
| disp_low | 1.7 | 0.8 | 3.8 | 0.5 | 0.7 | 3.5 | 3.3 | 0.8 |
| a_ram | 1.2 | 1.0 | 0.5 | 0.9 | 2.3 | 0.1 | 0.9 | 3.5 |
| ram_marl_p | 0.7 | 3.4 | 0.7 | 1.1 | 1.8 | 1.9 | 1.0 | 0.9 |
| jump_page | 1.3 | 1.0 | 0.1 | 1.5 | 2.3 | 0.3 | 1.1 | 3.1 |
| jump_low | 1.3 | 1.0 | 0.1 | 1.5 | 2.3 | 0.3 | 1.1 | 3.1 |
| c_op | 0.5 | 2.2 | 0.3 | 1.1 | 3.0 | 0.9 | 0.6 | 2.9 |
| c_sta | 0.1 | 1.0 | 0.5 | 0.8 | 2.3 | 0.1 | 0.9 | 2.5 |
| op_a | 0.7 | 0.3 | 1.0 | 0.3 | 2.4 | 0.8 | 1.3 | 1.3 |
| inm | 0.4 | 1.0 | 2.3 | 0.9 | 0.1 | 0.7 | 1.1 | 0.0 |
| rom_ram+ | 0.4 | 2.1 | 1.3 | 0.9 | 0.4 | 0.1 | 1.1 | 0.2 |
| a_marl_p | 1.8 | 1.0 | 0.0 | 0.0 | 0.8 | 0.6 | 0.0 | 0.0 |
| cell_dec_pop | 1.1 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 1.2 |
| a_ram_ptr_pop | 1.1 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 1.2 |
| ram_marl_sta | 1.1 | 0.0 | 0.0 | 0.1 | 0.0 | 0.0 | 0.0 | 1.0 |
| c_ops | 0.2 | 0.8 | 0.0 | 0.7 | 0.2 | 0.1 | 0.2 | 0.2 |
| block | 0.0 | 0.0 | 0.0 | 0.8 | 0.0 | 0.0 | 0.0 | 0.2 |
| ram_marh | 0.0 | 0.1 | 0.4 | 0.7 | 0.2 | 0.1 | 0.6 | 0.5 |
| c_lml_p | 0.0 | 0.7 | 0.0 | 0.3 | 0.1 | 0.0 | 0.0 | 0.0 |
| cell_dec | 0.1 | 0.2 | 0.0 | 0.1 | 0.2 | 0.7 | 0.1 | 0.3 |
| a_ram_ptr | 0.1 | 0.2 | 0.0 | 0.1 | 0.2 | 0.7 | 0.1 | 0.3 |
| c_dec | 0.1 | 0.2 | 0.0 | 0.1 | 0.2 | 0.7 | 0.1 | 0.3 |

### b8script: the pairs and threes that come most

The number is the steps that would go if the pair, or the three, were one instruction with one FETCH, in % of all
the steps of this program: one step for each time a pair comes, two for a three. Pairs lie over each other, so the
numbers can't be added up.

| Pair | % | Three | % |
|---|---|---|---|
| SUB #n ; Jcc short | 2.5 | Jcc short ; LMP ; LDA M+ | 4.1 |
| LMP ; LDA M+ | 2.3 | INC r ; Jcc short ; LMP | 4.1 |
| INC r ; Jcc short | 2.2 | LDA M+ ; LML A,#p ; DISP | 3.4 |
| Jcc short ; LMP | 2.0 | LMP ; LDA M+ ; LML A,#p | 3.4 |
| LML A,#p ; DISP | 1.7 | Jcc short ; INC r ; Jcc short | 2.7 |
| LDA M+ ; LML A,#p | 1.7 | OR M+ ; SUB #n ; Jcc short | 2.6 |
| OR M+ ; SUB #n | 1.4 | SUB #n ; Jcc short ; INC r | 2.5 |
| Jcc short ; INC r | 1.3 | LDA r ; STA (i) ; INC r | 2.3 |
| LDA r ; OR M+ | 1.2 | LML A,#p ; DISP ; LDA r | 2.2 |
| LDA r ; STA (i) | 1.1 | LDA r ; OR M+ ; SUB #n | 2.1 |
| STA (i) ; INC r | 1.1 | STA (i) ; INC r ; LDA r | 1.7 |
| DISP ; LDA r | 1.1 | DISP ; LDA r ; SUB #n | 1.5 |
| LDA r ; SUB #n | 1.0 | LDA r ; SUB #n ; Jcc short | 1.2 |
| INC r ; LDA r | 0.9 | INC r ; LDA r ; STA (i) | 1.1 |
| STA r ; LDA r | 0.9 | SUB #n ; Jcc short ; LDA r | 0.9 |
| Jcc short ; LDA r | 0.8 | STA r ; INC r ; Jcc short | 0.9 |

### basic: the pairs and threes that come most

The number is the steps that would go if the pair, or the three, were one instruction with one FETCH, in % of all
the steps of this program: one step for each time a pair comes, two for a three. Pairs lie over each other, so the
numbers can't be added up.

| Pair | % | Three | % |
|---|---|---|---|
| LDA M+ ; STA r | 2.8 | Jcc short ; LMP ; LDA M+ | 2.6 |
| Jcc short ; LDA r | 1.8 | LMP ; LDA M+ ; STA r | 2.3 |
| LMP ; LDA M+ | 1.5 | INC r ; Jcc short ; LMP | 1.9 |
| Jcc short ; LMP | 1.3 | STI #n ; STI #n ; STI #n | 1.6 |
| LML r,#p ; LDA M+ | 1.2 | LML r,#p ; LDA M+ ; STA r | 1.3 |
| STI #n ; STI #n | 1.1 | LDA r ; LML r,#p ; STA M+ | 1.2 |
| INC r ; Jcc short | 1.0 | LDA r ; LMP ; INM | 1.2 |
| LDA r ; Jcc short | 0.8 | STA r ; INC r ; Jcc short | 1.1 |
| LML r,#p ; STA M+ | 0.8 | Jcc short ; LDA r ; STA cell | 1.0 |
| LDA r ; LMP | 0.7 | STA r ; LML r,#p ; LDA M+ | 1.0 |
| STA r ; LML r,#p | 0.7 | LDA M+ ; STA r ; LML r,#p | 0.9 |
| LDA r ; STA cell | 0.6 | INM ; LDA M+ ; STA r | 0.9 |
| LML A,#p ; LDA M+ | 0.6 | LDA M+ ; STA r ; LDA r | 0.8 |
| LDA r ; LML r,#p | 0.6 | LML r,#p ; STA M+ ; LDA r | 0.8 |
| STA r ; LDA r | 0.6 | STA M+ ; LDA r ; LML r,#p | 0.8 |
| LMP ; INM | 0.6 | STA r ; LML A,#p ; LDA M+ | 0.8 |

### cpm: the pairs and threes that come most

The number is the steps that would go if the pair, or the three, were one instruction with one FETCH, in % of all
the steps of this program: one step for each time a pair comes, two for a three. Pairs lie over each other, so the
numbers can't be added up.

| Pair | % | Three | % |
|---|---|---|---|
| LMP ; DISP | 3.8 | LDA M+ ; STA r ; LDA r | 4.8 |
| LDA M+ ; STA r | 3.2 | INC r ; LMP ; DISP | 3.4 |
| STA r ; LDA r | 3.0 | LMP ; DISP ; LDA M+ | 3.3 |
| LDA r ; STA r | 1.8 | DISP ; LDA M+ ; STA r | 3.1 |
| INC r ; LMP | 1.7 | STA r ; LDA r ; STA r | 2.8 |
| DISP ; LDA M+ | 1.6 | LMP ; DISP ; LDA r | 2.4 |
| LDA r ; LMP | 1.4 | INM ; LDA M+ ; STA r | 2.2 |
| LDA #n ; ADDS r | 1.2 | ADDS r ; LMP ; DISP | 2.1 |
| DISP ; LDA r | 1.2 | LDA #n ; ADDS r ; LMP | 2.1 |
| LMP ; INM | 1.2 | LDA r ; LMP ; INM | 2.0 |
| INM ; LDA M+ | 1.2 | INM ; INM ; LDA M+ | 2.0 |
| LDA r ; Jcc short | 1.1 | LMP ; INM ; INM | 2.0 |
| Jcc short ; LDA r | 1.1 | STA r ; LMP ; DISP | 1.8 |
| ADDS r ; LMP | 1.0 | LDA r ; STA r ; LMP | 1.8 |
| INM ; INM | 1.0 | Jcc short ; LDA r ; LMP | 1.8 |
| STA r ; INC r | 1.0 | LMP ; DISP ; INC r | 1.6 |

### lisp: the pairs and threes that come most

The number is the steps that would go if the pair, or the three, were one instruction with one FETCH, in % of all
the steps of this program: one step for each time a pair comes, two for a three. Pairs lie over each other, so the
numbers can't be added up.

| Pair | % | Three | % |
|---|---|---|---|
| LMP ; LDA M+ | 4.5 | ADD #n ; LMP ; LDA M+ | 4.0 |
| ADD #n ; LMP | 2.0 | LMP ; LDA M+ ; STA r | 3.6 |
| LDA M+ ; STA r | 1.9 | LDA r ; ADD #n ; LMP | 2.9 |
| Jcc short ; LDA r | 1.7 | LDA r ; LMP ; LDA M+ | 2.8 |
| LDA r ; ADD #n | 1.6 | LMP ; LDA M+ ; LMP | 1.8 |
| LDA r ; LMP | 1.5 | LDA M+ ; STA r ; LDA r | 1.6 |
| STA r ; LDA r | 1.3 | LDA M+ ; LMP ; LDA M+ | 1.6 |
| LDA M+ ; LMP | 1.0 | Jcc short ; LDA r ; LMP | 1.5 |
| LMH M+ ; STA M+ | 0.7 | Jcc short ; LDA r ; ADD #n | 1.5 |
| LML r,#p ; LMH M+ | 0.6 | LDA M+ ; STA r ; AND #n | 1.2 |
| AND #n ; Jcc short | 0.6 | LML r,#p ; LMH M+ ; STA M+ | 1.2 |
| STA r ; AND #n | 0.6 | AND #n ; Jcc short ; LDA r | 1.1 |
| LDA r ; STA r | 0.6 | LMH M+ ; STA M+ ; INC r | 1.0 |
| LDA r ; LML r,#p | 0.6 | STA r ; LDA r ; STA r | 1.0 |
| STA M+ ; STA M+ | 0.5 | LMP ; LDA M+ ; ADD #n | 0.9 |
| XOR #n ; Jcc short | 0.5 | STA r ; AND #n ; Jcc short | 0.9 |

### zork: the pairs and threes that come most

The number is the steps that would go if the pair, or the three, were one instruction with one FETCH, in % of all
the steps of this program: one step for each time a pair comes, two for a three. Pairs lie over each other, so the
numbers can't be added up.

| Pair | % | Three | % |
|---|---|---|---|
| LMP ; LDA M+ | 1.9 | Jcc short ; LMP ; LDA M+ | 2.8 |
| LDA M+ ; STA r | 1.7 | INC r ; Jcc short ; LMP | 2.5 |
| INC r ; Jcc short | 1.5 | LDA cell ; ADD A ; LDA r | 1.9 |
| LDA #n ; STA cell | 1.4 | STA cell ; LDA cell ; ADD A | 1.7 |
| Jcc short ; LMP | 1.4 | LMP ; LDA M+ ; STA r | 1.5 |
| LDA cell ; ADD A | 1.1 | STA cell ; LDA #n ; STA cell | 1.4 |
| ADD A ; LDA r | 1.0 | LDA #n ; STA cell ; LDA #n | 1.4 |
| STA cell ; LDA cell | 0.9 | LDA #n ; STA cell ; LDA cell | 1.4 |
| LDA r ; ADCS v | 0.8 | ADCS v ; LDA #n ; STA cell | 1.4 |
| STA cell ; LDA #n | 0.7 | ADD A ; LDA r ; ADCS v | 1.4 |
| ADCS v ; LDA #n | 0.7 | LDA r ; ADCS v ; LDA #n | 1.4 |
| STA r ; LML A,#p | 0.7 | LDA M+ ; STA r ; LML r,#p | 1.1 |
| LML r,#p ; STA M+ | 0.7 | LDA r ; LML r,#p ; STA M+ | 0.9 |
| STA r ; LML r,#p | 0.7 | LML r,#p ; LDA M+ ; STA r | 0.9 |
| ADD cell ; STA r | 0.6 | LMP ; LDA M+ ; Jcc short | 0.8 |
| LDA r ; LML r,#p | 0.5 | STA r ; LML r,#p ; LDA M+ | 0.8 |

### apple1: the pairs and threes that come most

The number is the steps that would go if the pair, or the three, were one instruction with one FETCH, in % of all
the steps of this program: one step for each time a pair comes, two for a three. Pairs lie over each other, so the
numbers can't be added up.

| Pair | % | Three | % |
|---|---|---|---|
| LMP ; DISP | 3.5 | ADDS r ; LMP ; DISP | 4.4 |
| STA r ; STA r | 2.8 | LDA #n ; ADDS r ; LMP | 4.0 |
| LDA M+ ; STA r | 2.7 | LMP ; DISP ; LDA M+ | 3.2 |
| LDA #n ; ADDS r | 2.3 | STA r ; LDA #n ; ADDS r | 3.2 |
| ADDS r ; LMP | 2.2 | DISP ; LDA M+ ; STA r | 2.5 |
| DISP ; LDA M+ | 1.6 | LDA M+ ; STA r ; LDA r | 2.1 |
| STA r ; LDA #n | 1.6 | STA r ; STA r ; STA r | 2.1 |
| STA r ; LDA r | 1.3 | LDA r ; LML r,#p ; STA M+ | 2.0 |
| LDA r ; LML r,#p | 1.2 | LMP ; DISP ; LDA r | 1.9 |
| LML r,#p ; STA M+ | 1.0 | INC r ; LMP ; DISP | 1.8 |
| STA r ; INC r | 1.0 | STA r ; STA r ; LDA #n | 1.5 |
| DISP ; LDA r | 1.0 | STA r ; INC r ; LMP | 1.4 |
| INC r ; LMP | 0.9 | STA r ; STA r ; SBB A | 1.3 |
| LDA r ; STA r | 0.8 | LML A,#p ; LDA M+ ; STA r | 1.3 |
| LDA r ; LMP | 0.7 | INC r ; LML A,#p ; LDA M+ | 1.2 |
| Jcc short ; LDA r | 0.7 | LML r,#p ; STA M+ ; DEC cell | 1.2 |

### z80: the pairs and threes that come most

The number is the steps that would go if the pair, or the three, were one instruction with one FETCH, in % of all
the steps of this program: one step for each time a pair comes, two for a three. Pairs lie over each other, so the
numbers can't be added up.

| Pair | % | Three | % |
|---|---|---|---|
| LMP ; DISP | 3.3 | ADDS r ; LMP ; DISP | 3.0 |
| LDA M+ ; STA r | 2.4 | LMP ; DISP ; LDA r | 2.9 |
| STA r ; LDA r | 1.8 | LDA #n ; ADDS r ; LMP | 2.8 |
| LDA #n ; ADDS r | 1.7 | INC r ; LMP ; DISP | 2.7 |
| ADDS r ; LMP | 1.5 | LMP ; DISP ; LDA M+ | 2.7 |
| DISP ; LDA r | 1.5 | DISP ; LDA M+ ; STA r | 2.5 |
| INC r ; LMP | 1.4 | LDA M+ ; STA r ; LDA r | 2.0 |
| DISP ; LDA M+ | 1.3 | STA r ; LDA #n ; ADDS r | 2.0 |
| LDA r ; STA r | 1.3 | STA r ; LDA r ; STA r | 1.6 |
| STA r ; LDA #n | 1.1 | SBB A ; STA r ; LDA #n | 1.5 |
| STA r ; INC r | 1.1 | LMP ; LDA M+ ; STA r | 1.5 |
| LDA r ; LMP | 0.9 | LDA M+ ; STA r ; INC r | 1.4 |
| SBB A ; STA r | 0.9 | LDA r ; STA r ; LDA r | 1.3 |
| LMP ; LDA M+ | 0.8 | STA r ; INC r ; LMP | 1.2 |
| INC r ; Jcc short | 0.7 | STI #n ; SBB A ; STA r | 1.1 |
| STA M+ ; LDA r | 0.6 | SUB M+ ; STA M+ ; STI #n | 1.1 |

### pascal: the pairs and threes that come most

The number is the steps that would go if the pair, or the three, were one instruction with one FETCH, in % of all
the steps of this program: one step for each time a pair comes, two for a three. Pairs lie over each other, so the
numbers can't be added up.

| Pair | % | Three | % |
|---|---|---|---|
| LDA #n ; STA cell | 1.7 | STA cell ; LDA cell ; ADD A | 1.8 |
| LMP ; LDA M+ | 1.3 | LDA cell ; ADD A ; LDA r | 1.8 |
| STA cell ; LDA cell | 1.1 | STA cell ; LDA #n ; STA cell | 1.7 |
| STA (i) ; INC r | 1.0 | LDA #n ; STA cell ; LDA #n | 1.7 |
| LDA r ; ADCS v | 1.0 | LDA #n ; STA cell ; LDA cell | 1.7 |
| LDA cell ; ADD A | 0.9 | ADD A ; LDA r ; ADCS v | 1.6 |
| INC r ; LMP | 0.9 | LDA r ; ADCS v ; LDA #n | 1.5 |
| ADD A ; LDA r | 0.9 | ADCS v ; LDA #n ; STA cell | 1.5 |
| POP i ; STA r | 0.9 | INC r ; LMP ; DISP | 1.4 |
| STA r ; LDA r | 0.9 | LDA M+ ; STA (i) ; INC r | 1.3 |
| INC r ; Jcc | 0.9 | POP i ; STA r ; POP i | 1.2 |
| STA cell ; LDA #n | 0.9 | STA r ; POP i ; STA r | 1.1 |
| LMP ; DISP | 0.8 | LML r,#p ; LMH M+ ; STA M+ | 1.1 |
| ADCS v ; LDA #n | 0.7 | LMH M+ ; STA M+ ; INC r | 1.0 |
| LDA M+ ; STA (i) | 0.6 | LMP ; LDA M+ ; STA (i) | 1.0 |
| LDA r ; LML r,#p | 0.6 | STA (i) ; INC r ; Jcc | 0.9 |

