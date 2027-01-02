# C4: a C compiler that runs on VMH11 itself

C4, "C in four functions", is [Robert Swierczek's](https://github.com/rswier/c4), at `2feb8c0`, under the GNU General Public License, version 2: [`LICENSE`](LICENSE). [`C4.C`](C4.C) is changed for VMH11: its first lines say how and when, and each place has `VMH11:` beside it. [`NIM.C`](NIM.C) is ours.

## How it is used

1. Write a program with the text editor, ROM bank 26, in the folder `C`. Its name ends in `.C`.
2. ROM bank 12, and type `c4 nim`. That compiles `NIM.C`, and runs it at once. Nothing is written to the card.

`c4` alone says what it knows, lists the `.C` files on the card, and asks which one. `c4 -s nim` shows what each line becomes. `c4 -d nim` shows each step as it runs, and there are many.

## What it knows

| | |
|---|---|
| Types | `char`, `int`, and pointers to them. `void` is taken for `char` |
| Statements | `if`, `else`, `while`, `return`, `{ }`, and all that is an expression |
| Not there | `for`, `do`, `switch`, `break`, arrays, `struct`, `+=`, `#define`. A constant is an `enum` |
| Variables | At the beginning of a function, and without a first number: `int i; i = 3;` |
| Functions | `printf` with five numbers at the most, `malloc` `free` `memset` `memcmp` `exit`, `open` `read` `close`. **For VMH11:** `getchar` `chance` `key_get` `key_waits` `wait_ms` `screen_clear` `screen_at` |
| Room | Some 5K of source without its remarks, 10K with them. What the source leaves is for the program's `malloc`. `#include` is passed over. It says when something is full |

What is good C and not C4's, it says by its name, and where to go with it:

```
6: C4 is limited and does not know "static".
Compile this one and other more complicated source code on your PC with rvcc.py
```

Any other error is a line's number and a few words. The number can be the next line's: a `;` that is missing is only noticed there. The run is not looked after: a wrong pointer can write anywhere, and RESET ends it.

It compiles and runs `fib(15)` in 5.3 seconds. (`C4.RV` is made with `-Os`: with `-O2` it would be 10% quicker, and have 3K less room.) What it makes is some twenty times slower than what `rvcc.py` makes.

## Its licence

The GPL wants the whole program under its terms, and nobody may add others. `C4.RV` has pieces of [our C library](../../c) in it, `printf`, `malloc` and so on, and those are under MIT, which goes with the GPL. So `C4.RV` is under the GPL, version 2, and the rest of VMH11 is not touched by that.

The source is complete: this folder, `c/`, and `tools/rvcc.py`, which makes the `.RV` of them.
