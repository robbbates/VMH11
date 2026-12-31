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
| `LDA cell` | `68 cc` | 2 | 3 | A = cell | cell |
| `LDA #n` | `08 nn` | 2 | 2 | A = n |  |
| `LDA M+` | `60` | 1 | 2 | A = the byte at MAR | + 1 |
| `LMPA` | `56` | 1 | 4 | LMP, then LDA M+, in one | both new, + 1 |
| `NXA i` | `68+i` | 1 | 6 | pointer i + 1, A = the byte there | both new, + 1 |
| `POP i` | `E0+i` | 1 | 4 | i - 1, then A = the byte it points to | at that byte |
| `POP cell` | `53 cc` | 2 | 5 | the same with a cell | at that byte |

## Store

| Write | Code | Bytes | Steps | What it does | MAR after |
|---|---|---|---|---|---|
| `STA r` | `90+r` | 1 | 2 | register = A | r + 1 |
| `STA cell` | `50 cc` | 2 | 3 | cell = A | cell |
| `STA M+` | `41` | 1 | 2 | the byte at MAR = A | + 1 |
| `STA (i)` | `F0+i` | 1 | 3 | the byte that i points to = A | at that byte |
| `STA (cell)` | `19 cc` | 2 | 4 | the same with a cell | at that byte |
| `STC v,#n` | `D0+v nn` | 2 | 2 | register = n | v + 1 |
| `STC cell,#n` | `54 cc nn` | 3 | 3 | cell = n | cell + 1 |
| `STC cell,#a,#b` | `55 cc aa bb` | 4 | 4 | cell = a, the next cell = b | cell + 2 |
| `STI #n` | `44 nn` | 2 | 2 | the byte at MAR = n | + 1 |
| `block` | `42 ... 00` | 1 + n | 1 + n | n bytes, up to the first 0 | + n |

## Do sums: put an op from the table for "op"

| Write | Code | Bytes | Steps | What it does | MAR after |
|---|---|---|---|---|---|
| `op cell` | `68+f cc` | 2 | 3 | A = A op cell | cell |
| `op #n` | `08+f nn` | 2 | 2 | A = A op n |  |
| `op M+` | `60+f` | 1 | 2 | A = A op the byte at MAR | + 1 |
| `op A` | `00+f` | 1 | 2 | A = A op A. ADD A shifts left |  |
| `SHR A` | `00` | 1 | 2 | A shifts right through the carry |  |
| `XOR v` | `E0+v` | 1 | 2 | A = A xor register | v + 1 |
| `ADDS r` | `B0+r` | 1 | 3 | A and the register = A + register | r + 1 |
| `ADCS v` | `F0+v` | 1 | 3 | the same, + carry | v + 1 |
| `opS cell` | `20+f cc` | 2 | 4 | A and the cell = A op cell | cell + 1 |
| `opS M+` | `38+f` | 1 | 3 | A and the byte at MAR = A op it | + 1 |

## Count: A gets the new value too. The carry stays as it was

| Write | Code | Bytes | Steps | What it does | MAR after |
|---|---|---|---|---|---|
| `INC r` | `A0+r` | 1 | 3 | register + 1 | r + 1 |
| `INC cell` | `20 cc` | 2 | 4 | cell + 1 | cell + 1 |
| `INC M+` | `38` | 1 | 3 | the byte at MAR + 1 | + 1 |
| `DEC cell` | `21 cc` | 2 | 4 | cell - 1 | at that byte |
| `DEC M+` | `39` | 1 | 3 | the byte at MAR - 1 | low new |

## Point MAR

| Write | Code | Bytes | Steps | What it does | MAR after |
|---|---|---|---|---|---|
| `LDM cell` | `59 cc` | 2 | 2 | at a cell | cell |
| `LML i` | `D0+i` | 1 | 2 | where i points, in page $FE | $FE, value |
| `LML cell` | `57 cc` | 2 | 3 | where a cell points, in page $FE | $FE, value |
| `LML A` | `52` | 1 | 2 | low half = A | low new |
| `LML #n` | `49 nn` | 2 | 2 | low half = n | low new |
| `LML M+` | `46` | 1 | 2 | low half = the byte at MAR | low new |
| `LML r,#p` | `C0+r pp` | 2 | 3 | low half = register, high half = p | both new |
| `LML A,#p` | `5C pp` | 2 | 3 | low half = A, high half = p | both new |
| `LML #n,#p` | `1C nn pp` | 3 | 3 | low half = n, high half = p | both new |
| `LML M+,#p` | `4E pp` | 2 | 3 | low half = the byte at MAR, high = p | both new |
| `LML cell,#p` | `1E cc pp` | 3 | 4 | low half = cell, high half = p | both new |
| `LMH A` | `4D` | 1 | 2 | high half = A | high new |
| `LMH #n` | `58 nn` | 2 | 2 | high half = n | high new |
| `LMH M+` | `4A` | 1 | 2 | high half = the byte at MAR | high new |
| `LMP` | `5D` | 1 | 3 | high half = byte at MAR, low = A | both new |
| `INM` | `5A` | 1 | 2 | just on by one | + 1 |

## Go somewhere

| Write | Code | Bytes | Steps | What it does | MAR after |
|---|---|---|---|---|---|
| `Jcc label` | `30+c pp ll` | 3 | 3 | jump, if the condition holds |  |
| `Jcc label` | `10+c ll` | 2 | 2 | the same, inside this page |  |
| `DISP` | `28+c` | 1 | 2 | jump by the RAM byte at MAR | + 1 |
| `LMPD` | `5F` | 1 | 4 | LMP, then DISP, in one | both new, + 1 |
| `LMPD JNZ` | `47` | 1 | 4 | LMP, then DISP JNZ | both new, + 1 |
| `LMPD JNC` | `45` | 1 | 4 | LMP, then DISP JNC | both new, + 1 |
| `NXD i` | `70+i` | 1 | 6 | pointer i + 1, then DISP. See below | both new, + 1 |
| `CALL X` | `1D xx ....` | 6 | 6 | way back to X's two cells. Go to X | X's cells + 2 |
| `RET X` | `1A xx` | 2 | 4 | go back by X's two cells | X's cells + 2 |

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
- NXD: if the pointer came to a new page, the byte is in A and there was no jump. Then LDA i, LMPD.
- DISP: the low 5 bits of the byte are the page, and all 8 the low byte.
- Write to the UART with STA cell only. Never with M+ or STC.

## From a code to its instruction

| Eight or sixteen codes each | One code each | | |
|---|---|---|---|
| `00`-`07` op A | `19` STA (cell) | `47` LMPD JNZ | `56` LMPA |
| `08`-`0F` op #n | `1A` RET X | `49` LML #n | `57` LML cell |
| `10`-`17` Jcc short | `1C` LML #n,#p | `4A` LMH M+ | `58` LMH #n |
| `20`-`27` opS cell | `1D` CALL X | `4D` LMH A | `59` LDM cell |
| `28`-`2F` DISP | `1E` LML cell,#p | `4E` LML M+,#p | `5A` INM |
| `30`-`37` Jcc long | `41` STA M+ | `50` STA cell | `5C` LML A,#p |
| `38`-`3F` opS M+ | `42` block | `52` LML A | `5D` LMP |
| `60`-`67` op M+ | `44` STI #n | `53` POP cell | `5F` LMPD |
| `68`-`6F` op cell | `45` LMPD JNC | `54` STC cell,#n |  |
| `70`-`77` NXA i | `46` LML M+ | `55` STC cell,#a,#b |  |
| `78`-`7F` NXD i |  |  |  |
| `80`-`8F` LDA r |  |  |  |
| `90`-`9F` STA r |  |  |  |
| `A0`-`AF` INC r |  |  |  |
| `B0`-`BF` ADDS r |  |  |  |
| `C0`-`CF` LML r,#p |  |  |  |
| `D0`-`D7` STC v,#n |  |  |  |
| `D8`-`DF` LML i |  |  |  |
| `E0`-`E7` XOR v |  |  |  |
| `E8`-`EF` POP i |  |  |  |
| `F0`-`F7` ADCS v |  |  |  |
| `F8`-`FF` STA (i) |  |  |  |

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
