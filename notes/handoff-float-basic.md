# Handoff: BASIC with decimals

The prompt is stage-float-basic.md. The branch is `claude/tender-darwin-v96poj`, from `main`, and
its pull request goes into `main`. It finishes step 3, tries old listings, and does what fits of step 4. **The ROM is
full.**

## Where it stands

| Step | | |
|---|---|---|
| 1 | Numbers | **Done.** `fbmath.asm`: four-byte numbers, `+ - * /`, comparing, reading and printing, round to nearest. Held against `tools/ref_fbmath.py` by `tools/test_fbmath.py`, with its own test ROM `fbmtest.asm` |
| 2 | All that ROM bank 1 does | **Done.** `fbasic.asm` in ROM bank 2: 12,735 bytes of 16,384, 3,649 free, with the bytes between the places filled (below) |
| 3 | `INT` `^` `SIN` ... `DEF FN`, more dimensions, string arrays, `DATA` anywhere | **Done.** `DATA` ends at a colon now |
| | Old listings | **Done:** 290 run, none kept. What stopped many of them is in: `GO TO`, long names, `'`, `+5`, `CLEAR 1000` |
| 4 | `WHILE` ... `RENUM` | `WHILE` `WEND` and `INSTR` are in. 16,361 bytes, **23 free.** `HEX$`, `&H` and `SWAP` did not fit |
| 5 | Faster | Not started |

The manual and the inside story, the sizes, the speed and what the instruction set lacked are in
[`docs/fbasic.md`](../docs/fbasic.md).

**On the branch:** `fbasic.asm` and `fbmath.asm`, their `.bin` and `.lst`, `fbseq.asm`, `fbmtest.asm`; `tools/ref_fbasic.py`,
`tools/test_fbasic.py`; `docs/fbasic.md`; and what is built from them, `flash.bin` and `simulator/index.html`. No shared source was
changed, nor ROM bank 1's BASIC. `docs/benchmarks.md` still has the old seconds for this BASIC (0.13, 0.67, 0.73, 0.98, 1.45
for numbers 2 and 4 to 7: now 0.14, 0.65, 0.70, 0.95, 1.44): that is for the hardware session.

## How to run it

```
python3 tools/test_fbmath.py                       the arithmetic: a few minutes
python3 tools/test_fbasic.py                       the ROM against the reference: about 3 minutes
python3 tools/test_fbasic.py --part 1/4            a quarter of it, to run four side by side
python3 tools/test_fbasic.py --random 60 --seed 4  random expressions and programs, whole and decimal
python3 tools/test_fbasic.py --programs            banks/languages/basic/programs and banks/languages/float-basic/programs
python3 tools/paste_basic.py --rom fbasic
python3 tools/test_card.py --basic fbasic driver basic keys
BASIC_ROM=fbasic python3 tools/bench_basic.py      Rugg and Feldman 1 to 7
NODE_PATH=$(npm root -g) node tools/test_page.js --fbasic
```

All pass on the branch's last ROM (29 December 2026). `tools/build_roms.sh` rebuilt `flash.bin`: only ROM bank 2 differs from
`main`'s. The listing of the assembler, `fbasic.json`, must be from the same source as `fbasic.bin`, or the model reports faults:
after a `git checkout`, assemble again.

## Choices made

- **Whole numbers stay whole while they can** (E = 0), and a decimal result stays decimal. A program cannot tell.
- **The fraction is dropped towards 0** wherever a whole number is wanted (`MOD`, a count, an index, a `%`
  variable), and outside -32768 to 32767 it is `FC`. `AND`, `OR`, `XOR` and `NOT` drop it down, as Microsoft's do.
- **`MOD` keeps the sign of its left side,** as in ROM bank 1.
- **A number with a fraction keeps its text** for `LIST`: 6 bytes and the text. Digits alone keep ROM bank 1's 3 bytes.
- **`GOSUB`, `FOR` and `WHILE` share 37 places.** The program starts at `$6500`, 768 bytes later than in ROM bank 1, for the tables.
- **The power-on message is `DECIMAL BASIC`.** On the page the ROM bank is called "Decimal BASIC".
- **`GOTO`, `GOSUB` and `RUN` take an expression,** as in ROM bank 1.
- **A `FOR` variable may go past 32767:** it becomes decimal.
- **Which pieces are `LOOSE`** was chosen with `tools/profile.py`: a piece that starts after a jump away, and whose
  steps, with those of the jumps to it, are less than 1 in 2,000 of the benchmarks' and the programs' steps. `RESET` stays
  at `$0000`. Marking every piece that could move would free 12 bytes more and cost about 2 percent of the speed.
- **A fix in `tools/asm.py`:** while the assembler tried where the `LOOSE` pieces go, a try that pushed a place
  past 8K stopped it with an error, where the comment says it should only count as a bad try. Now it does. Every
  other ROM comes out the same to the byte.

## What Robb chose for the rest (29 December 2026)

- **Step 3 goes ahead.**
- **`A%` arrays are in it,** 2 bytes an element.
- **`AND`, `OR` and `NOT` drop a fraction downwards,** as Microsoft's do.
- **Arrays come before step 4:** [What comes next](#what-comes-next).
- **Of step 4, what fits, in this order:** `WHILE` `WEND`, `INSTR`, `HEX$` and `&H`, `SWAP`. **Not** `PRINT USING` and `RENUM`. `DELETE` only if there is room at the very end.

## Step 3: what is in, and how

**The functions** are in `fbmath.asm`, held to `tools/ref_fbmath.py` byte for byte by `tools/test_fbmath.py` (0 wrong
in 1,690 numbers each). How near they come to the true value, worst seen, in the last place: `SQR` the nearest always;
`SIN`, `COS`, `ATN`, `LOG`, `EXP` 1; `TAN` 2, up to 8192 for the three. Above 8192, `SIN` 256, `COS` 1024, `TAN` 1379
(the reduction by pi/4 loses bits there). Steps each: INT 1,060, SQR 4,260, SIN 16,300, COS 16,700, TAN 19,300, ATN
20,500, LOG 21,200, EXP 8,600. The ways and coefficients are Cephes's single-precision ones, with three changes: `TAN`
in the odd octants is `(z^2 R(z^2) - 1) / z` with `R` fitted here, `ATN` adds the low part of pi/4 or pi/2 first, and
`SQR` takes the root bit by bit.

- **The constants** are a RAM page, `KONS` (`$0700`), made at power-on by `MKKONS`. **The formulas** (`FORMS`) are
  two-byte rows run by `FSEQ`: an operation and a constant's number.
- **One operator code, `FMATH`,** serves every new function; which one is kept in the low byte of its stack entry.
  The levels that take only numbers lost their string slots, which made room for `^` above `NEG`.
- **`^`:** a whole y by squaring, else EXP(y LOG x).
- **`RND`:** Microsoft's, on ROM bank 1's 16-bit xorshift, the answer x/65536.

**`DATA` anywhere:** `READ` looks for `DATA` after a colon too, and skips strings and `REM` on the way.

**`DEF FN`:** the text address of `FNA`'s expression is kept in each variable's page at the letter plus `$9A`, and the
`DEF`'s line at the letter less `$20`, for its errors. `FN` swaps the argument's value with the call's, works out the
expression where it stands, and swaps it back. `CLEAR` now clears whole pages, so it forgets the `DEF`s too (about
twice as slow as before).

**`A%`:** its value at the letter less `$41` (`$00` to `$19`), 16 bits; `A%(`'s address at `WSLOT` (`$7B`). The name
reader (`NAME`) returns 3 for `A%` and 4 for `A%(`; `A!` is read as `A`. `ELEMENT` doubles the index once for `%`
arrays, twice for numbers. A `%` array's size is rounded up to 4 so that the arrays' top stays a multiple of 4.

## Arrays, old listings, `WHILE`, `INSTR`: how

- **More dimensions:** the sizes stand at the start of the array's block. `NAME`, `ELEMENT` and `MKARR` in `fbasic.asm`.
- **Arrays of strings:** where the addresses live, and why there is no collector to tell about them, is in
  [`docs/fbasic.md`](../docs/fbasic.md#arrays-1). `NAME` returns 4 for `A$(` as for `A%(`, and `SSLOT` tells them apart.
  `STORES` is the one routine that puts a string in a variable or an element.
- **`DATA`:** a colon in quotes is stored as the byte `COLONQ` (26), so nobody who steps over `DATA` has to count quotes.
  `LIST` and `READ` turn it back. A program saved on a card is saved as its listing, so nothing changed there.
- **Names:** every character is kept in the line, and the third and later ones are stepped over when it runs.
- **`GO TO` is a keyword of its own,** with a space in it, so that `LIST` shows it as typed. `GOTO` has its own.
- **`'` goes in as `:REM`,** two bytes, and is listed so.
- **Arrays may come down to the program's last page.** `$B000` was the limit before, because that is where lines wait while
  one is put in; but there are no variables at that moment.
- **`WHILE`, `WEND`:** a stack entry with 1 where `FOR` has its variable. `NXTOK` is shared with `READ`.
- **`INSTR`** has an operator code of its own, so every code from there on moved up by one.

**Tests:** `tools/test_fbasic.py` passes whole: 914 passed, 0 failed, 4 skipped (`SWAP`, and one that wants `INT` to be a
name), and 49 whole-against-decimal. `tools/ref_fbasic.py` has each of the above. Until this session a test that used `INT`,
`SIN`, `DEF` or `FN` was skipped without a word, as ROM bank 1 has none of them; now it runs.

**The old listings:** [what was run, and what stopped them](../docs/fbasic.md#old-listings). They came from GitHub:
`coding-horror/basic-computer-games`, `idunmore/101-basic-computer-games` and `avwohl/mbasic`. None is in this repository. The
first says it is "released into the public domain", but the originals are David Ahl's, and nobody asked whether he said so.

## Room

23 bytes are free. What did not go in, and about what each would take:

| | Bytes |
|---|---|
| `HEX$` | 60 |
| `&H` | 60 to 80 |
| `SWAP` (two strings, or a string and an element, need a copy) | 80 to 90 |

The ways to make room:

| | Gain | Cost |
|---|---|---|
| Three places read a number out of a line, `SIN` and `TAN` start alike, `VAL` and `INPUT` fill the same buffer | 25 | Nothing that shows |
| `O_SUB` as `O_ADD` now is: the sum is not written out | 30 to 40 | 10 steps on every minus |
| Two ROM banks | Room for everything | Only the switches choose a ROM bank, so a program cannot reach another one: a hardware change |

With the first two, `HEX$` would go in. The old listings say it is hardly worth it: 2 programs in 290 use it.

## Speed

Rugg and Feldman 1 to 7 are from 3.8 percent faster to 1.5 percent slower than before this branch. **The BYTE sieve is 5.5
percent slower,** a little past the 5 that Robb allowed for the benchmarks. `docs/fbasic.md` says where it went. The largest
part, 2.1, is a false `IF` that has a long line after it: `IFELSE` had a loop of its own, and shares `SKIPTO` now. The
loop would take about 50 bytes to put back.

## What comes next

Nothing that Robb has asked for. Step 5, faster, is open, and the choices below.

## Language choices Robb might make differently

- `SIN`, `COS`, `TAN` are `FC` from 51,472 on. `EXP` of 88.73 on is `OV`.
- `RND(n)` is Microsoft's, so ROM bank 1's programs that want 1 to n must change.
- `XOR` drops a fraction down; `MOD` towards 0.
- `^` with a whole y is exact by squaring; its answer is whole when it can be.
- `'` is listed as `:REM`, and `GO TO` as `GO TO`.
- `CLEAR 1000` takes digits only, and does nothing with them.
- A string array's elements have blocks of 16 to 256 bytes. An old block is lost until `CLEAR`. Microsoft's packs
  strings tight, and stops now and then to tidy up.
- A `WHILE` without its `WEND` and a `WEND` without its `WHILE` are one error, `WE`.
- `INSTR` looks from 1 to 255 only; an empty string is found where the search starts, as in Microsoft's.
- `DEF FN`: an error names the `DEF`'s line; `DEF` typed is `ID`; one numeric argument; no calling itself.
- A `%` variable: a fraction drops towards 0 (GW-BASIC rounds, 6502 Microsoft drops it); too big is `FC` (Microsoft
  `OV`).
- `FOR` with a `%` variable is `SN` (GW-BASIC allows it). `A!` is `A`. `A#` is `SN`.

## Not tested

- On the board: there is none yet.
- Whether the old games play right to the end. They ran with made-up answers, and each statement was typed once by itself.
- The errors that the made-up answers brought were each looked into for the first collection only.
