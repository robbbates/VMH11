# Cheat sheet

Every instruction of VMH11, by what it is for. [`cheat-sheet.pdf`](cheat-sheet.pdf) is the same on one page, to print.
[`instruction-set.md`](instruction-set.md) explains them. Codes are in hex.

| | |
|---|---|
| `r` | a register, 0 to F: cell $FE00 to $FE0F |
| `v` | a value register, 0 to 7 |
| `i` | an index register, 8 to F |
| `cell` | any byte of page $FE, by its low byte |
| `M+` | the RAM byte at MAR. MAR moves on by one |
| `#n` | the next ROM byte |
| `#p` | a page: the high half of an address |

## Load A

| Write | Code | Bytes | Steps | What it does | MAR after |
|---|---|---|---|---|---|
| `LDA r` | `80+r` | 1 | 2 | A = register | r + 1 |
| `LDA cell` | `18 cc` | 2 | 3 | A = cell | cell |
| `LDA #n` | `08 nn` | 2 | 2 | A = n |  |
| `LDA M+` | `10` | 1 | 2 | A = the byte at MAR | + 1 |
| `LMPA` | `5C` | 1 | 4 | LMP, then LDA M+, in one | both new, + 1 |
| `POP i` | `E0+i` | 1 | 4 | i - 1, then A = the byte it points to | at that byte |
| `POP cell` | `64 cc` | 2 | 5 | the same with a cell | at that byte |

## Store

| Write | Code | Bytes | Steps | What it does | MAR after |
|---|---|---|---|---|---|
| `STA r` | `90+r` | 1 | 2 | register = A | r + 1 |
| `STA cell` | `5B cc` | 2 | 3 | cell = A | cell |
| `STA M+` | `58` | 1 | 2 | the byte at MAR = A | + 1 |
| `STA (i)` | `F0+i` | 1 | 3 | the byte that i points to = A | at that byte |
| `STA (cell)` | `5F cc` | 2 | 4 | the same with a cell | at that byte |
| `STC v,#n` | `D0+v nn` | 2 | 2 | register = n | v + 1 |
| `STC cell,#n` | `60 cc nn` | 3 | 3 | cell = n | cell + 1 |
| `STC cell,#a,#b` | `61 cc aa bb` | 4 | 4 | cell = a, the next cell = b | cell + 2 |
| `STI #n` | `59 nn` | 2 | 2 | the byte at MAR = n | + 1 |
| `block` | `5D ... 00` | 1 + n | 1 + n | n bytes to MAR and up, to the first 0 | + n |

## Do sums: put an op from the table for "op"

| Write | Code | Bytes | Steps | What it does | MAR after |
|---|---|---|---|---|---|
| `op cell` | `18+f cc` | 2 | 3 | A = A op cell | cell |
| `op #n` | `08+f nn` | 2 | 2 | A = A op n |  |
| `op M+` | `10+f` | 1 | 2 | A = A op the byte at MAR | + 1 |
| `op A` | `00+f` | 1 | 2 | A = A op A. ADD A shifts left |  |
| `SHR A` | `00` | 1 | 2 | A shifts right through the carry |  |
| `XOR v` | `E0+v` | 1 | 2 | A = A xor register | v + 1 |
| `ADDS r` | `B0+r` | 1 | 3 | A and the register = A + register | r + 1 |
| `ADCS v` | `F0+v` | 1 | 3 | the same, + carry | v + 1 |
| `opS cell` | `20+f cc` | 2 | 4 | A and the cell = A op cell | cell + 1 |
| `opS M+` | `28+f` | 1 | 3 | A and the byte at MAR = A op it | + 1 |

## Count: A gets the new value too. The carry stays as it was

| Write | Code | Bytes | Steps | What it does | MAR after |
|---|---|---|---|---|---|
| `INC r` | `A0+r` | 1 | 3 | register + 1 | r + 1 |
| `INC cell` | `20 cc` | 2 | 4 | cell + 1 | cell + 1 |
| `INC M+` | `28` | 1 | 3 | the byte at MAR + 1 | + 1 |
| `DEC cell` | `21 cc` | 2 | 4 | cell - 1 | at that byte |
| `DEC M+` | `29` | 1 | 3 | the byte at MAR - 1 | low new |

## Point MAR

| Write | Code | Bytes | Steps | What it does | MAR after |
|---|---|---|---|---|---|
| `LDM cell` | `53 cc` | 2 | 2 | at a cell | cell |
| `LML i` | `D0+i` | 1 | 2 | where i points, in page $FE | $FE, value |
| `LML cell` | `4B cc` | 2 | 3 | where a cell points, in page $FE | $FE, value |
| `LML A` | `48` | 1 | 2 | low half = A | low new |
| `LML #n` | `49 nn` | 2 | 2 | low half = n | low new |
| `LML M+` | `4A` | 1 | 2 | low half = the byte at MAR | low new |
| `LML r,#p` | `C0+r pp` | 2 | 3 | low half = register, high half = p | both new |
| `LML x,#p` | `4C+x .. pp` | 2-3 | 3-4 | the same. x: 0 A, 1 #n, 2 M+, 3 cell | both new |
| `LMH A` | `50` | 1 | 2 | high half = A | high new |
| `LMH #n` | `51 nn` | 2 | 2 | high half = n | high new |
| `LMH M+` | `52` | 1 | 2 | high half = the byte at MAR | high new |
| `LMP` | `54` | 1 | 3 | high half = byte at MAR, low = A | both new |
| `INM` | `5A` | 1 | 2 | just on by one | + 1 |

## Go somewhere

| Write | Code | Bytes | Steps | What it does | MAR after |
|---|---|---|---|---|---|
| `Jcc label` | `30+c pp ll` | 3 | 3 | jump, if the condition holds |  |
| `Jcc label` | `38+c ll` | 2 | 2 | the same, inside this page |  |
| `DISP` | `40+c` | 1 | 3 | jump by the RAM byte at MAR | + 1 |
| `LMPD` | `57` | 1 | 5 | LMP, then DISP, in one | both new, + 1 |
| `LMPD JNZ` | `56` | 1 | 5 | LMP, then DISP JNZ | both new, + 1 |
| `LMPD JNC` | `55` | 1 | 5 | LMP, then DISP JNC | both new, + 1 |
| `CALL X` | `62 xx ....` | 6 | 6 | way back to X's two cells. Go to X | X's cells + 2 |
| `RET X` | `63 xx` | 2 | 4 | go back by X's two cells | X's cells + 2 |

## f and c: add them to the code

| | op (f) | opS (f) | Jump (c) | Jumps if |
|---|---|---|---|---|
| 0 | `LDA` | `INC` | `JMP` | always |
| 1 | `AND` | `DEC` | `JCZ` | JC or JZ |
| 2 | `OR` | `ORS` | `JZ` | A = 0 |
| 3 | `XOR` | `XORS` | `JNZ` | A is not 0 |
| 4 | `ADD` | `ADDS` | `JC` | carry |
| 5 | `ADC` | `ADCS` | `JNC` | no carry |
| 6 | `SUB` | `SUBS` | `JN` | A is $80 up |
| 7 | `SBB` | `SBBS` | `JNN` | below $80 |

`LDA A` is `SHR A`. DISP takes a condition too.

## Worth remembering

- Only ADD, ADC, SUB, SBB and SHR change the carry. After SUB, carry on = it borrowed.
- Zero and negative are read from A itself. There are no flags for them.
- 16 bits up: INC low, JNZ done, INC high. The assembler picks the short jump by itself.
- Push A: STA (i), INC i. A is then the pointer. Pop: POP i. All in page $FE.
- DISP: the low 5 bits of the byte are the page, and all 8 the low byte.
- Write to the UART with STA cell only. Never with M+ or STC.

## From a code to its instruction

| 8 codes each | 8 codes each | 16 codes each |
|---|---|---|
| `00` op A | `40` DISP | `80` LDA r |
| `08` op #n | `48` LML | `90` STA r |
| `10` op M+ | `50` LMH, LDM, LMP(D) | `A0` INC r |
| `18` op cell | `58` stores, INM, LMPA | `B0` ADDS r |
| `20` opS cell | `60` STC CALL RET POP | `C0` LML r,#p |
| `28` opS M+ | `68` free | `D0` STC v / LML i |
| `30` Jcc long | `70` free | `E0` XOR v / POP i |
| `38` Jcc short | `78` free | `F0` ADCS v / STA (i) |

## Memory

| | |
|---|---|
| `$0000-$FDFF` | RAM, by MAR |
| `$FE00-$FE0F` | the 16 registers |
| `$FE10-$FEEF` | cells |
| `$FEF0-$FEF7` | the expansion header |
| `$FEF8-$FEFF` | the UART |
| `$FF00-$FFFF` | RAM, by MAR |

The UART's cells: `F8` data, `F9` IER, `FA` FCR, `FB` LCR, `FC` MCR, `FD` LSR, `FE` MSR, `FF` scratch.

Made by `tools/cheat_sheet.py`.
