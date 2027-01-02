# RISC-V: programs in C

ROM bank 12 is a RISC-V, the processor that anybody may build without asking. There is no such chip on the board: [the ROM](../banks/computers/riscv) does what each of its instructions says. So a C compiler of today can make programs for VMH11.

**You write a program on a PC, and one line there makes it, or makes it and tries it.** Then it goes on the card, or straight into the machine.

| | |
|---|---|
| Set the toggles | +8 and +4 on, the rest off, and reset |
| It needs | An SD card with the folder `C`. Or no card: [XMODEM](#without-a-card) |
| It shows | The programs on the card: each `.RV`, and then each `.C`, which `C4` compiles and runs. [Esc](start-pages.md) shows a page that says how it goes |
| Start a program | Type the beginning of its name, or use the arrows. Enter. What you type after a space goes to the program |
| Stop it | Ctrl-C |
| Memory | 62,976 bytes for the program, its data and its stack |
| The processor | RV32IM: 32 registers of 32 bits, with multiply and divide |
| Speed | 106,000 instructions a second |

## The first program

**Once, on the PC.** It needs Python, and these:

```
pip install ziglang unicorn pyelftools
```

`ziglang` brings the compiler, which is clang. `unicorn` is a RISC-V for the PC, and `pyelftools` finds the line of a mistake. Then, in the folder [`tools`](../tools) or with the path to it in front of `rvcc.py`:

```
python rvcc.py HELLO.C --run
```

[`HELLO.C`](../banks/computers/riscv/programs/HELLO.C) is beside the ROM, and so is [`GUESS.C`](../banks/computers/riscv/programs/GUESS.C). This makes `HELLO.RV`, says how large it is, and runs it on the PC.

**Then to VMH11.** `HELLO.RV` goes into the folder `C` of the card: with [`tools/card.py`](../tools/card.py) on the PC, or over the serial line with [the file manager](files.md), `R`. A card that has no folder `C` yet gets one from `FORMAT.BAS`: [`sd-card.md`](sd-card.md#getting-files-to-and-from-a-pc).

### What happens on the way

**A compiler is a program that makes instructions out of C.** Most often it makes them for the computer that it runs on. This one makes them for another: it runs on the PC, and what comes out is for a RISC-V. That is all that "cross compiler" means. The PC itself can't run `HELLO.RV`: its processor knows other instructions.

| | Where | What comes out |
|---|---|---|
| 1. **The compiler**, clang, reads `HELLO.C` | On the PC | RISC-V instructions. Where it says `printf`, there is only a gap with the name |
| 2. It reads the library too: `printf` and the rest are [short files of C](../banks/computers/riscv/c) like yours | On the PC | The instructions for those |
| 3. **The linker** puts all of it in a row from address `$0100` on, leaves out what nobody calls, and fills the gaps: now `printf` has an address | On the PC | One program |
| 4. `rvcc.py` writes it behind 16 bytes that say how long its parts are | On the PC | `HELLO.RV` |
| 5. **The ROM** reads it from the card into the RAM, and [makes each instruction ready](#how-it-works) | On VMH11 | The program in memory |
| 6. It starts at the library's `_start`, which makes `argc` and `argv` and calls your `main` | On VMH11 | |

If something is wrong in your C, step 1 says so, with the line. If you call something that is not there, step 3 does: `undefined symbol`. And what is wrong only when it runs, `--run` finds: below.

### Without a card

Press Ctrl-R in the list, and send the `.RV` from the PC by XMODEM or YMODEM (Tera Term: File, Transfer, YMODEM, Send). It goes straight into memory, and starts.

## rvcc.py

| | |
|---|---|
| `python rvcc.py GAME.C` | Makes `GAME.RV` |
| `python rvcc.py MAIN.C DRAW.C` | Several files are one program: `MAIN.RV` |
| `python rvcc.py GAME.C --run` | Makes it, and runs it on the PC |
| `python rvcc.py GAME.RV --run` | Runs one that is made already |
| `... --run ONE TWO` | What stands behind `--run` goes to the program, as `argv` |
| `-o NAME.RV` | Another name. The card takes 8 letters and `.RV` |
| `-Os` | Shorter, and slower. Without it `-O2` |
| `-O0` | Slow and long, but `--run` then names the line of every mistake |
| `-DNAME=3` `-Iinclude` and so on | They go to the compiler as they are |
| `--gcc` | With `riscv64-unknown-elf-gcc` or `riscv-none-elf-gcc` instead, if one is there |

### What --run looks at

It runs the same bytes that the ROM would, with the same services, and its files are those of the folder that you are in. **And it looks at every address, which the ROM does not.** Somebody writes to a null pointer, and this comes:

```
At $0184, in main (BAD.C, line 11):
    it writes 4 bytes to $0000: a null pointer
```

If it happens in the library, it also says which line of yours called that:

```
At $0238, in strcpy (string.c, line 46):
    it writes 1 byte to $0000: a null pointer
    main called strcpy (GAME.C, line 3)
```

| It stops at | Why |
|---|---|
| A null pointer, or near one | Nothing of a program is below `$0100` |
| A write into the code | |
| A read of the code as data | The ROM has other bytes there: [below](#how-it-works) |
| Memory that the program has not asked for | Between the end of what it uses and its stack |
| Anything outside its memory | The cells, the registers and the card's sector are above `$F900` |
| A jump to where no code is | |
| A full stack | It has come down to what the program uses |

**It does not see** a piece from `malloc` that is written beyond its end, nor an index that is too large and still hits the program's own data.

At its end it says how many instructions it took, and about how long that is on VMH11. Multiplying and dividing take longer with some numbers than with others, so it can be a fifth off, either way.

On VMH11 a program that writes anywhere can write over anything, the ROM's own cells too. Then RESET ends it. So: first `--run`, and then the card.

## The programs that are there

Each `.RV` stands beside its source, and [`tools/build_riscv.py`](../tools/build_riscv.py) makes them all again. Copy them to the card's folder `C`.

| | | Whose |
|---|---|---|
| [`HELLO`](../banks/computers/riscv/programs/HELLO.C) | The first one | Ours |
| [`GUESS`](../banks/computers/riscv/programs/GUESS.C) | A number from 1 to 100. [Line by line](#guess) | Ours |
| [`TODO`](../banks/computers/riscv/programs/TODO.C) | A list of what there is to do, in a file. [Line by line](#todo) | Ours |
| [`2048`](../banks/computers/riscv/software/2048) | The game. The arrows push all the tiles, and two that are alike become one. `r` begins again, and `q` ends it | Maurits van der Schee |
| [`QR`](../banks/computers/riscv/software/qr) | A text becomes a code on the screen, for a phone to read | Project Nayuki. The screen is ours |
| [`C4`](../banks/computers/riscv/software/c4) | A C compiler that runs on VMH11 itself. [How to use it](#c-on-vmh11-itself) | Robert Swierczek |
| [`UNZIP`](../banks/computers/riscv/software/unzip) | `unzip GAMES.ZIP` takes the files out of a `.ZIP`, and `unzip GAMES.ZIP list` says what is in it | Mark Adler unpacks. The rest is ours |

[The readme](../banks/computers/riscv/software/README.md) says where those by others come from, and has their authors' words.

**QR** draws two squares into each character, one above the other. Which characters have halves depends on the terminal, [as with CHIP-8](chip8.md): so if you see letters with accents, Tab goes to the next kind. The third is `##`, which every terminal has, but then only a short text has room. `HELLO` takes 1.6 seconds, a web address of 53 letters 2.9, and 100 letters 5.4.

**UNZIP** needs the `.ZIP` in the folder `C` too: `python3 tools/card.py add CARD.IMG C/ GAMES.ZIP`. It writes there as well, and makes names that the card can have: `sub/long name.text` becomes `LONGNAME.TEX`. A `.ZIP` and each file in it can have 128K. 95,000 bytes took 65 seconds. Each file's checksum is looked at, and one that is damaged is not left on the card.

### C on VMH11 itself

`C4` compiles a program on VMH11 and runs it at once, with no PC.

1. **Write it** with [the text editor](editor.md), ROM bank 26, in the folder `C`. Tab shows all folders, and `R` is that one. Its name ends in `.C`.
2. **Run it:** ROM bank 12. `GAME.C` is in the list, behind the `.RV`. Enter compiles and runs it. (That is `c4 game`, which you can type too.)

`c4` alone says what it knows, lists the `.C` files on the card, and asks which one. `NIM` is there to try: a game of matches, written for it. This is a whole program too:

```
#include <stdio.h>

int main() {
  int i;
  i = 1;
  while (i <= 10) { printf("%d times %d is %d\n", i, i, i * i); i++; }
  return 0;
}
```

| | |
|---|---|
| It knows | `char`, `int` and pointers, `if`, `else`, `while`, `return`, `enum`, and functions that call themselves |
| Not there | `for`, `do`, `switch`, `break`, arrays, `struct`, `+=`, `#define`. It says which of them it met, and in which line. `#include` is passed over |
| A variable | stands at the beginning of its function, and gets its first number on a line of its own: `int i; i = 1;` |
| An array | is a pointer: `char *a; a = malloc(100);`, and then `a[5]` |
| Functions | `printf`, `getchar`, `malloc`, `free`, `memset`, `memcmp`, `exit`, `open`, `read`, `close`, and of `vmh11.h` `key_get`, `key_waits`, `screen_clear`, `screen_at`, `wait_ms`, `chance` |
| A mistake | is the number of a line and a few words. "C4 is limited and does not know" means that the line is good C, and for `rvcc.py`. A `;` that is missing is only noticed in the next line |
| `c4 -s game` | shows what each line becomes, and runs nothing |

**What it makes is some twenty times slower than what `rvcc.py` makes,** and nothing is written to the card: each start compiles again. [Its readme](../banks/computers/riscv/software/c4/README.md) has more. `HELLO.C`, `GUESS.C` and `TODO.C` want more than C4 knows: they are for `rvcc.py`.

### GUESS

The whole program:

```c
/* Guess a number. It shows how to have another one each time, and how to read a number that somebody types. */
#include <stdio.h>
#include <stdlib.h>
#include "vmh11.h"

static int ask(const char *what) {
    char line[20];
    printf("%s", what);
    if (!fgets(line, sizeof line, stdin)) exit(0);
    return atoi(line);
}

int main(void) {
    printf("I think of a number from 1 to 100. Press a key when I may begin.\n\n");
    key_get();
    srand(chance());                    /* how long it took until the key came: nobody does that twice alike */
    for (;;) {
        int number = rand() % 100 + 1, tries = 0, guess;
        do {
            guess = ask("Your guess? ");
            tries++;
            if (guess < number) printf("   It is more.\n");
            if (guess > number) printf("   It is less.\n");
        } while (guess != number);
        printf("   Yes! %s\n\nAnother one? ", tries == 1 ? "At once!" : tries < 8 ? "That was quick." : "Halve what is left each time, and 7 are always enough.");
        int key = key_get();
        printf("%c\n\n", key);
        if (key != 'y' && key != 'Y') return 0;
    }
}
```

- **`#include "vmh11.h"`** brings `key_get` and `chance`, which other machines don't have. The other two are in every C.
- **`ask`** writes a question and reads a line. `fgets` waits for Enter, and lets you take letters back with Backspace. `sizeof line` tells it how much room there is: that is what keeps a long line from being written over something else. At Ctrl-D it gives 0, and the program ends. `atoi` makes the line into a number, and 0 if it is none.
- **`srand(chance())`** comes after a key, and that is the trick. `rand` makes a row of numbers that looks like chance, and it is always the same row from the same beginning. `chance` counts while the ROM waits for your key. Nobody presses it twice after the same time.
- **`rand() % 100 + 1`**: what is left when a number is divided by 100 is 0 to 99. And 1 more.
- **`do` ... `while`** asks at least once. `guess` has its number only inside, which is why it is looked at the end.
- **`key_get()`** takes one key without Enter, and does not show it. So the program does, with `%c`.
- **`return 0` from `main`** ends the program, and the ROM says `Ended`.

### TODO

`todo buy a battery` in the list of programs writes a line, `todo` shows them, and `todo -2` takes the second one out.

```c
/* What there is to do, in a file on the card: TODO.TXT.
      todo                      shows it
      todo buy a battery        writes one more line into it
      todo -2                   takes the second line out  */
#include <stdio.h>
#include <stdlib.h>

#define MOST 100
static char lines[MOST][128];

static int read_all(void) {
    FILE *f = fopen("TODO.TXT", "r");
    int n = 0;
    if (!f) return 0;                           /* there is no such file yet, so there is nothing to do */
    while (n < MOST && fgets(lines[n], sizeof lines[n], f)) n++;
    fclose(f);
    return n;
}

static FILE *open_to_write(const char *how) {
    FILE *f = fopen("TODO.TXT", how);
    if (!f) {
        printf("TODO.TXT can't be written. Is the card in?\n");
        exit(1);
    }
    return f;
}

int main(int argc, char **argv) {
    int n = read_all();

    if (argc > 1 && argv[1][0] == '-') {        /* -2: write all lines again but this one */
        int gone = atoi(argv[1] + 1);
        if (gone < 1 || gone > n) {
            printf("There is no line %d\n", gone);
            return 1;
        }
        FILE *f = open_to_write("w");
        for (int i = 0; i < n; i++) if (i != gone - 1) fputs(lines[i], f);
        fclose(f);
        printf("Done: %s", lines[gone - 1]);
    } else if (argc > 1) {                      /* words: one more line */
        if (n == MOST) {
            printf("%d things are enough\n", MOST);
            return 1;
        }
        FILE *f = open_to_write("a");
        for (int i = 1; i < argc; i++) fprintf(f, "%s%c", argv[i], i < argc - 1 ? ' ' : '\n');
        fclose(f);
        printf("Number %d\n", n + 1);
    } else {
        for (int i = 0; i < n; i++) printf("%3d  %s", i + 1, lines[i]);
        if (!n) printf("Nothing to do!\n");
    }
    return 0;
}
```

- **`argc` and `argv`** are what was typed in the list. For `todo buy a battery`, `argc` is 4, `argv[0]` is `todo`, and `argv[1]` is `buy`. The ROM hands over the line, and our `_start` cuts it at its blanks.
- **`static char lines[100][128]`** has 12,800 bytes, and they are not in the `.RV`: it only says how many bytes start at 0. Without `static`, inside a function, they would be on the stack.
- **`fopen("TODO.TXT", "r")`** gives 0 if there is no such file. The first time there is none, and that is no mistake here.
- **`fgets` from a file** gives a line with its `\n`, or 0 at the end. On the card the line ends with CR and LF, and `"r"` makes that one `\n`. So the text editor and this program can use the same file.
- **`"w"` empties the file, and `"a"` writes at its end.** To take a line out of the middle, all the others are written again. That is why they were read first.
- **`fclose`** matters: the last piece of a file, up to 512 bytes, waits in memory until then.
- **`exit(1)`** ends the program from inside any function. The ROM says `Ended, with 1`.

## What a program has

| Header | |
|---|---|
| `stdio.h` | `printf` and its kin, `scanf` and its kin, `puts`, `getchar`, `fgets`, `fopen`, `fread`, `fwrite`, `fseek`, `remove` and so on |
| `stdlib.h` | `malloc`, `calloc`, `realloc`, `free`, `rand`, `srand`, `atoi`, `strtol`, `strtod`, `qsort`, `bsearch`, `exit`, `abs` |
| `string.h` `ctype.h` `errno.h` `assert.h` `setjmp.h` `inttypes.h` | The usual ones |
| `math.h` | `sqrt`, `sin`, `cos`, `tan`, `exp`, `log`, `floor`, `ceil`, `round`, `fabs`, `fmod`. **No `pow`, no `atan`** |
| `fcntl.h` `unistd.h` | `open`, `read`, `write`, `lseek`, `close`, `unlink`, `sbrk`: the ROM's services as they are |
| `stdint.h` `stddef.h` `stdarg.h` `stdbool.h` `limits.h` `float.h` | The compiler's own |
| `vmh11.h` | What only VMH11 has: below |

- **Only what a program uses goes in.** One that only calls `write` is 372 bytes. With `printf` it is some 6K.
- **The library is ours,** in [`banks/computers/riscv/c`](../banks/computers/riscv/c): short files of C. They are under [the MIT licence](../banks/computers/riscv/c/LICENSE), not under the rest of VMH11's, so what you make with them is wholly yours.
- **There is no `time.h`.** VMH11 has no clock. `wait_ms` counts steps.

### vmh11.h

| | |
|---|---|
| `key_get()` | Waits for a key. It is not shown, and needs no Enter |
| `key_waits()` | 1 if one has been pressed. It does not wait |
| `key_read()` | The same as `key_get`, but an arrow comes as `KEY_UP`, `KEY_DOWN`, `KEY_LEFT` or `KEY_RIGHT` |
| `screen_clear()` `screen_at(row, column)` `screen_line_end()` | 24 rows of 80, and the upper left is 1, 1 |
| `screen_row_in()` `screen_row_out()` | A row comes in, or goes, and what is below moves |
| `screen_cursor(on)` `screen_reverse(on)` | Not every terminal shows the second one |
| `wait_ms(ms)` | So many thousandths of a second |
| `chance()` | A number that nobody knows: `srand(chance())`, after a key |
| `folder_entry(n, &entry)` | File number n of the card's folder |
| `memory_left()` | Bytes between what the program uses and its stack |

### Files

They are in the card's folder `C`. A name has 12 characters at the most with its dot, and small letters become capitals. A file has room for 128K, and six can be open at once.

**`"r"` and `"w"` are for texts:** on the card a line ends with CR and LF, as the editor wants it, and a program sees `\n`. **`"rb"` and `"wb"` change nothing.** If a program ends with `exit`, or `main` returns, its files are closed. Ctrl-C closes them too, but what `fwrite` had not sent yet is lost.

## How long things take

Measured on the ROM, at 7.3728 MHz, with one pair of numbers each:

| | Thousandths of a second |
|---|---:|
| `int`: add | 0.013 |
| `int`: multiply | 0.085 |
| `int`: divide | 0.4 |
| `long long`: multiply, divide | 0.4, 2.4 |
| `float`: add, multiply, divide | 0.8, 0.8, 2.9 |
| `double`: add, multiply, divide | 1.3, 2.5, 6.9 |
| `sqrt`, `sin` | 7, 50 |
| `printf` of a `%d`, without the screen | 6 |
| `printf` of a `%f`, without the screen | 37 |
| `memcpy` of 1,000 bytes | 4.4 |

**So floating point is a hundred times slower than an `int`.** The RISC-V here has no instructions for it, and the compiler brings routines. They are long, too: one `sin` and a `%f` are 27K. `3.14` is a `double`, and `3.14f` a `float`.

What another terminal is slow with is slow here too: a screen of 24 rows of 80 takes 0.17 seconds over the serial line, however fast the program is. So draw only what has changed.

And four programs of other people, to their right answers:

| | Instructions | Seconds |
|---|---:|---:|
| A QR code ([nayuki's](https://github.com/nayuki/QR-Code-generator)) | 138,066 | 1.5 |
| AES, 1K ([tiny-AES-c](https://github.com/kokke/tiny-AES-c)) | 216,323 | 2.0 |
| Unpack 16K (`puff` from [zlib](https://github.com/madler/zlib)) | 1,091,738 | 9.8 |
| A C compiler in C runs `fib(15)` ([c4](https://github.com/rswier/c4)) | 537,585 | 4.8 |

## How it works

**An instruction is rewritten when the program is loaded.** A RISC-V's instruction has its parts across the borders of bytes: the number of one register lies in two of them. To take that apart each time would take longer than most of the instructions. So the loader does it once, and puts four other bytes in the same place: where the routine is, and what it needs. It sees more than `add`: that the sum goes back where it came from, or that the number is small, and it picks the routine made for that. There are some 120. It takes 389 steps for each, so a second at the most, and a quarter of that for most programs.

That is why a program can't read its own code: other bytes are there. The linker puts constants apart.

**A register's four bytes lie in four pages,** at the same place in each. So one byte of an instruction is the address of all four, and the sum's carry is not disturbed on the way from one to the next.

### One add, from its fetch to the next

`a = a + b;` with `a` in the register `a0` and `b` in `a1`. The compiler makes `add a0, a0, a1`, and that is `33 05 B5 00` in the `.RV`. The loader finds the two registers in it, sees that the answer goes back to where the first number came from, and writes `E1 2A 2B` in its place. The fourth byte is not used here, so the loader leaves there what it happens to have:

| | |
|---|---|
| `E1` | The routine for just that, `ADD2`, is at `$01E1` in the ROM. `DISP` jumps there by this one byte: its low five bits are the page too |
| `2A` | `a0`. Its four bytes are at `$FE2A`, `$FB2A`, `$FC2A` and `$FD2A`, the lowest first |
| `2B` | `a1`, in the same way |

The ROM's program counter is `PCL` and `PCH`, two bytes on page `$FE`. The step before has jumped by the `E1`, and the memory address went one on by itself. So it is at the `2A` when `ADD2` begins:

```
ADD2:   LDA M+          ; the 2A
        STA RD          ;   is where the sum goes, and where the first number is
        LDA PCL+        ; PC again. (+ puts PC's upper half into the address too)
        OR  #2          ; byte 2: an instruction begins at a multiple of 4, so this adds 2
        LMPA            ; the 2B
        STA RA          ;   is the second number

        LML RA          ; the memory address is a1's lowest byte, on page $FE
        LDA M+
        LML RD          ; and now a0's
        ADDS M+         ; add it to memory: the answer is there at once, and the carry is kept
        LML RA,#>P1     ; the same on the page of the next byte. Nothing here touches the carry
        LDA M+
        LML RD,#>P1
        ADCS M+         ;   which goes into this sum
        ...             ; twice more, for P2 and P3

        LDA #4          ; the next instruction is 4 bytes on
        ADDS PCL
        LMPD JNC        ; point there, take its byte 0, and jump by it: this is the next fetch already
        JMP NEXTC       ; once in 64 instructions PC goes into a new page, and that is a few steps more
```

**65 steps, or 8.8 millionths of a second:** 14 to find the registers, 42 for the sum, 9 for the next instruction. Taking the instruction apart each time would make it 138. If the answer goes to a third register it is another routine, `ADD3`, with 86.

### Keys while a program runs

**Each jump looks at the UART.** That is how Ctrl-C comes through, in 5 steps, and how a key is kept until the program asks for it: up to 127 of them.

The top of [`riscv.asm`](../banks/computers/riscv/riscv.asm) has all of it, [`load.asm`](../banks/computers/riscv/load.asm) the rewriting, [`system.asm`](../banks/computers/riscv/system.asm) the services, and [`list.asm`](../banks/computers/riscv/list.asm) the list.

### Memory

| | |
|---|---|
| `$0100` up | The program's code, its constants and data, then what is 0 at the start, and then what `malloc` asks for |
| up to `$F8BF` | The stack, which comes down |
| `$F8C0` to `$F8FF` | What was typed for the program |
| `$F900` to `$FFFF` | The ROM's: a sector of the card, the keys, the files, the registers |

### The services

`ecall`, with the number in `a7`, what it wants in `a0` to `a2`, and the answer in `a0`. A number below 0 is a mistake, as Linux has them. Where Linux has such a service, the number is Linux's.

| | | |
|---:|---|---|
| 35 | `unlinkat` | `a1` the name |
| 56 | `openat` | `a1` the name, `a2` flags: 0 read, 1 write, 2 both, `$40` make it, `$200` empty it, `$400` go to its end |
| 57 | `close` | `a0` the file |
| 62 | `lseek` | `a0` the file, `a1` by how much, `a2` from the start, 0, from here, 1, or from the end, 2. Never behind the end |
| 63 | `read` | `a0` the file, `a1` where to, `a2` how many. File 0 is a line from the keys |
| 64 | `write` | The same. 1 and 2 are the screen |
| 93 | `exit` | `a0` a number. 0: all is well |
| 214 | `brk` | `a0` the new end of what the program uses, or 0 to ask |
| 244 | Key | Waits for one |
| 245 | Is there a key? | 1 or 0 |
| 246 | An entry of the folder | `a0` its number, `a1` a place for 16 bytes |
| 247 | Wait | `a0` thousandths of a second |
| 248 | Chance | 0 to 65,535 |
| 249 | Copy | `a0` where to, `a1` from where, `a2` how many |

What a `.RV` looks like inside is in [`sd-card.md`](sd-card.md#a-program-in-c-rv).

## What was tested

| | |
|---|---|
| `python3 tools/test_riscv.py` | The ROM against a second RISC-V in C, after each of 4 million random instructions, and that one against Unicorn. The loader, on 600,000. The four programs |
| `python3 tools/test_rvcc.py` | The C library against the PC's: the same program has to print the same, with zig and with GCC. Twelve kinds of mistakes, and what `--run` says. Then the same programs from the card on the ROM, with their files compared to the byte, the list, the keys, no card, a full card, and XMODEM. Each program above is used: 2048 is played with 120 keys and each board held against the rules, QR codes are compared with the PC's square by square, and a `.ZIP` comes out to the byte |

**`rvcc.py` runs on Windows:** Robb tried it. **Not yet:** on a real board, and with a real card.
