# The calculator, ROM bank 28

A scientific calculator for 80 by 24. It is the one of Robb Bates's other machine, the B8SIC. It has three layouts: with parentheses, RPN, and whole numbers for programmers. It shows 12 digits, and works with 17 or 18. It needs no card.

Set the toggles to 28 (on on on off off), and press RESET.

| In here | |
|---|---|
| [A first sum](#a-first-sum) | [The keys](#the-keys) |
| [With parentheses](#with-parentheses) | [Every button](#every-button) |
| [RPN](#rpn) | [Whole numbers: PRO](#whole-numbers-pro) |
| [Ten examples and more](#examples) | [How exact it is](#how-exact-it-is) |

## A first sum

Type `2*(3+4)` and Enter. The sum stands at the right, and under it the answer, 14. Type `+1` and Enter: it goes on from there, and 15 is the answer. The sum before is at the left now, under "Before".

**`=` is plus.** So adding needs no Shift: `2=3` and Enter is 5. Enter is what a calculator's = is.

## The keys

- **The key of each button stands at its right.** `s` is sin.
- **The name above a button is Shift and the same key.** `S` is asin. With Caps Lock on it is the other way round, and a letter that has no second meaning works either way.
- **The letters `uio jkl m` are a number pad too,** as on a laptop: they stand above the digits. `p` is `*`, and `;` is `-`.
- **Esc** is CLR. The first one takes away the number that is being typed. The next one takes away the sum, and in RPN all four numbers. M, Ans and the modes stay.
- **Backspace** takes back one digit.
- What you type while it works is not lost.

**After a RESET** all is still there but the sum that was being typed: M, Ans, RPN's four numbers, the last five sums and the modes. Without power they are gone.

Bold is only for show: it marks the value. A terminal without bold, as Picoterm, misses nothing.

## With parentheses

**What goes before what,** the first ones first:

| | |
|---|---|
| 1 | `^` and `root`, from the right to the left: `2^3^2` is 512 |
| 2 | A minus before a number: `-2^2` is -4 |
| 3 | `nPr` `nCr` `chg%` `>P` `>R` |
| 4 | `*` `/` `mod` |
| 5 | `+` `-` |

- **A function opens a parenthesis.** `s30)` is `sin(30)`. Enter closes all that are open, so `s30` and Enter will do.
- **`1/x` `x^2` `x^3` `x!` `%` `Rnd` `RAN` `DMS` work on the number before them, at once.** `5@` is 25.
- **A number behind a number multiplies:** `2q` is 2 pi. So does a parenthesis, and a function.
- **Percent:** `200+5%` is 210, for behind a `+` or a `-` it is that much of what stands before. Anywhere else it is a hundredth.
- **A wrong sign** is put right by typing another: `5+*` is `5*`.
- **Behind Enter,** a sign goes on from the answer, which is called `Ans`. A digit begins a new sum.
- Each parenthesis that is open, and each sign that has to wait, takes one of 15 places. If there are more it says `Too complex`.
- A long sum loses its beginning on the screen. It is still worked out.

## RPN

`~` goes there and back. The value goes along. The numbers come first, and then what is done with them: `2`, Enter, `3`, `+`.

- The four are X, Y, Z and T. A key with two numbers takes Y and X, with Y at its left: `8`, Enter, `2`, `/` is 4. Then Z comes down to Y, and T stays as it is.
- **Enter** copies X up, and the next number takes its place. After anything else the next number pushes the others up by itself.
- `LASTx` (`a`) is the X before the last key that worked something out.
- `Rdn` (`v`) turns the four downwards, `Rup` (`V`) upwards, and `x<>y` (`x`) swaps two.
- Backspace, if no number is being typed, is `DROP`: X goes, and the others come down.
- `%` and `chg%` leave Y where it is: `200`, Enter, `5`, `%`, `+` is 210.
- If something is wrong, as a root of -1, the four stay as they were.

## Every button

| Button | Key | |
|---|---|---|
| `sin` `cos` `tan` | `s` `c` `t` | Of an angle in what the top line says: DEG, RAD or GRD |
| `asin` `acos` `atan` | `S` `C` `T` | Back to the angle |
| `hyp` | `h` | The next of those six is sinh, cosh, and so on. Then it is off again. `hyp` and then `DMS` is the way back from degrees, minutes and seconds |
| `DRG` | `d` | Degrees (90 is a right angle), radians (pi/2), grads (100) |
| `DMS` | `D` | Degrees or hours become degrees, minutes and seconds: 12.5 is 12.3, which is 12 30' 00". `hD` is the way back |
| `sqrt` `root` | `r` `R` | `3R8` is the third root of 8 |
| `x^y` | `^` | |
| `1/x` `x^2` `x^3` `cbrt` | `f` `@` `#` `&` | |
| `log` `10^x` | `g` `G` | |
| `ln` `e^x` | `b` `B` | |
| `pi` `e` | `q` `Q` | |
| `x!` | `!` | Of 0 to 69 |
| `nPr` `nCr` | `w` `W` | Out of n things, r of them: `49W6`. In nPr their order counts |
| `\|x\|` | `\|` | Without its sign |
| `%` `chg%` | `%` `$` | `100$110` is 10: from 100 to 110 is 10 percent |
| `>P` | `z` | `y z x`: how far the point x, y is from the middle. The angle stands above the value, or in RPN in Y |
| `>R` | `Z` | `angle Z distance`: x. The y stands above it |
| `Rnd` | `y` | Rounds to the 12 digits that are shown |
| `RAN` | `Y` | Some number from 0 up to the value |
| `Ans` | `a` | The last answer. In RPN `LASTx` |
| `MODE` | `E` | How a number is written. NORM: `1500`. SCI: `1.5e3`. ENG: the same, but the power is always a multiple of 3. SI: with a letter, `1.5k`. They are `G M k m u n p` |
| `EXP` | `e` | `2.5e-6`, for 2.5 times 10 to the -6 |
| `+/-` | `n` | The sign, or that of the power if EXP was pressed |
| `mod` | `?` | What is left of a division. It has the sign of the left number |
| `STO` `RCL` | `[` `]` | The number goes to M, and comes back |
| `M+` `M-` | `{` `}` | It is added to M, or taken away |

What can go wrong: `Domain error` (the root of -1, `asin(2)`, `tan(90)`), `Divide by zero`, `Overflow` (1E100 and more), and `Too complex`. The next key takes the message away.

## Whole numbers: PRO

`` ` `` goes there and back. It shows the value in all four bases at once, and with its sign. The line with `>` is the one that you type in.

| Button | Key | |
|---|---|---|
| `HEX` `DEC` `OCT` `BIN` | `h` `t` `g` `y` | What you type from now on is in that base. A digit that it doesn't have is no button then, and does nothing |
| `BITS` | `w` | 8, 16 or 32. What is too long is cut off, M too |
| `S/U` | `s` | With a sign: in 8 bits -128 to 127. Or without: 0 to 255 |
| `AND` `OR` `XOR` `NOT` | `&` `\|` `^` `~` | |
| `NEG` `mod` | `n` `?` | |
| `SHL` `SHR` `ROL` `ROR` | `,` `.` `<` `>` | By one bit. With a sign, SHR keeps the top bit |

What goes before what, the first ones first: `*` `/` `mod`, then `+` `-`, then AND, XOR, and OR.

`/` and `mod` are done toward 0. What is longer than the 8, 16 or 32 bits is cut off without a word, as in a processor.

The value goes along: into PRO its whole part, cut to the bits. M too, but if you don't change it in PRO, the old one is still there when you come back, with all it had behind the point.

## Examples

Each of these is on [the simulator page](https://robbbates.github.io/VMH11/simulator/index.html), in the list above the screen, and is typed for you there. ⏎ is Enter.

**With parentheses**

| What | Keys | Answer |
|---|---|---|
| **A resonant circuit.** 2.5 uH and 100 pF: 1 / (2 pi sqrt(L C)). Press `E` three times after it, and it says 10.0658424209M | `1/(2qr2.5e-6*100e-12))⏎` | 10065842.4209 |
| **Decibels.** From 5 W to 100 W | `10g100/5)⏎` | 13.0102999566 |
| **S9 on the meter** is -73 dBm. In 50 ohms that is so many volts: 50 microvolts | `r50*10^-7.3/1000)⏎` | 5.0059326485e-5 |
| **A dipole** for 14.2 MHz in feet: 468 / f. And then in meters | `468/14.2⏎*.3048⏎` | 10.0455211268 |
| **What an impedance comes to.** 50 ohms and 30 ohms of reactance. The angle stands above it | `30z50⏎` | 58.3095189485 |
| **Money.** 1000 dollars for ten years at 5 percent | `1000*1.05^10⏎` | 1628.89462678 |
| **A price** of 80 dollars, 15 percent off, and then 7 percent tax | `80-15%+7%⏎` | 72.76 |
| **The angle of a roof** that goes up 3 for each 4 | `T3/4)⏎` | 36.8698976458 |
| **Hours and minutes.** 1:45 and 2:50, in h.mm | `1.45hD+2.5hD⏎D` | 4.35 |
| **The lottery.** 6 numbers out of 49 | `49W6⏎` | 13983816 |

**RPN**

| What | Keys | Answer |
|---|---|---|
| **Two resistors side by side,** 220 and 470 ohms: the reciprocals are added | `220f470f+f` | 149.855072464 |
| **The standing wave,** if 5 W of 100 come back: with p = sqrt(5/100) it is (1 + p) / (1 - p) | `5⏎100/r⏎⏎1+x1x-/` | 1.57601431105 |
| **Ohm's law.** 13.8 V and 22 A are so many watts, and so many ohms: LASTx saves typing | `13.8⏎22*a@/` | 0.627272727273 |

**PRO**

| What | Keys | Answer |
|---|---|---|
| **Where is ROM bank 28 in the flash?** $4000 times 28 | `h4000*1C⏎` | 0007 0000 |
| **A mask.** The low five bits of $B7 | `hB7&1F⏎` | 0000 0017 |

## How exact it is

- **The 12 digits that are shown are right,** for every function: inside at least 13 are, and mostly 16. Only if the 13th and the next ones are 4999 or 5000, the last digit may be one off: no calculator can be sure on which side of the middle that is.
- A number goes from 1E-99 to 9.99999999999E99, with 17 or 18 digits, which are decimal. So 0.1 + 0.2 is 0.3, and nothing ends in `...999999` that should be whole.
- If nothing stands in the 15th digit but what was lost on the way, it is taken for 0. So 1/3*3 is 1, and `sqrt(2)^2` is 2.
- `+ - * /` are done at once. A function takes 0.04 to 0.2 seconds, and only `nCr` of some hundred things takes longer: 0.7 at most.
- A sine of 1E16 radians is an error, for it has no digit that means anything.

How it works is written at the top of [`calc.asm`](../banks/workshop/calc/calc.asm), and each button is a line in [`buttons.asm`](../banks/workshop/calc/buttons.asm).
