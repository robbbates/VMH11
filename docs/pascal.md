# UCSD Pascal

ROM bank 3 is a **p-machine**: a computer that existed on paper. In 1977 the University of California in San Diego wrote a whole system in
Pascal, for a machine that was easy to compile for and did not exist: the operating system, an editor, a filer, and the Pascal compiler itself. Whoever wrote that
machine for a real computer had all the rest for nothing. This ROM is that machine for VMH11, and what it runs is the University's own, version II.0 of 1979, off the SD card. Three of its files are mended: [`banks/languages/pascal/psystem/README.md`](../banks/languages/pascal/psystem/README.md#what-is-mended) says which, and why.

- [A first program](#a-first-program), from the power-on to its run
- [The filer](#the-filer), [the editor](#the-editor), [reals, and several files](#reals-and-several-files), [when something is wrong](#when-something-is-wrong)
- [Putting it on a card](#putting-it-on-a-card), and [on the simulator page](#on-the-simulator-page)
- [How it works inside](#how-it-works-inside): [one instruction](#one-instruction-from-its-fetch-to-the-next), [one line of Pascal](#one-line-of-pascal-from-its-text-to-this-machines-steps),
  [how a procedure finds its caller's variables](#how-a-procedure-finds-its-callers-variables)
- [Memory](#memory), [speed](#speed), [sizes](#sizes), [what was left out](#what-was-left-out), [testing](#testing)

**The terms.** The system is © The Regents of the University of California, who let anybody use, copy and change it **for education, research and non-profit use only.**
That is not the licence of the rest of this repository: see [`banks/languages/pascal/psystem/README.md`](../banks/languages/pascal/psystem/README.md).

## A first program

Hold reset, set the **+2** and **+1** toggles, let go. A second and a half later this is the screen's first line:

```
Command: E(dit, R(un, F(ile, C(omp, L(ink, X(ecute, A(ssem, D(ebug,? [II.0]
```

**One key is a command, and Enter is not wanted.** The letter before the bracket is the key. Small letters do as well as capitals.

| You press | What happens |
|---|---|
| `E` | The editor. `No workfile is present. File?` |
| Enter | No file: a new text. The first line is now the editor's own: `>Edit: A(djst C(py D(lete F(ind I(nsrt ...` |
| `I` | Insert. **Type the program below.** Backspace takes a letter back, and more of them take back the blanks that the editor puts at the start of each line: it goes in as far as the line before |
| Ctrl-C | It ends the inserting, and keeps what you typed. (Escape would throw it away) |
| `Q` | Quit. It asks how |
| `U` | Update: the text goes to the card, as the **workfile**. The command line is back |
| `R` | Run. The compiler comes off the card, compiles the workfile, and the program runs: two seconds |

```pascal
PROGRAM SQUARES;
VAR I, TOTAL: INTEGER;
BEGIN
  TOTAL := 0;
  FOR I := 1 TO 5 DO
    BEGIN
      TOTAL := TOTAL + I * I;
      WRITELN(I, ' ', TOTAL)
    END
END.
```

```
Running...
1 1
2 5
3 14
4 30
5 55
```

`R` again runs it again, and does not compile it again. `E` goes back to the text. If the compiler finds something wrong it shows the place and says what,
and waits: `E` there takes you to the editor, with the cursor on the spot.

**To keep it,** file it under a name:

| You press | What happens |
|---|---|
| `F` | The filer: `Filer: G(et, S(ave, W(hat, N(ew, L(dir, R(em, C(hng, T(rans, D(ate, Q(uit` |
| `S`, then `#9:SQUARES` and Enter. (Once it has a name, `S` asks whether it is still that one: `Y`) | `SYSTEM:SYSTEM.WRK.TEXT --> WORK:SQUARES.TEXT`, and the compiled program as `SQUARES.CODE` |
| `Q` | Back to the command line |

Now turn the power off. Tomorrow, `X` and `#9:SQUARES` and Enter runs it.

`#9:` is unit 9, a volume of the card, and its name is `WORK:`. You can say either. A volume is what a floppy disk was. The end of a name, `.TEXT` or `.CODE`, is
left out where the system knows which one it wants.

`C` at the command line only compiles. With a workfile it takes that, and asks nothing. Without one it asks which text, and what to call the code: `#9:LIFE` and `#9:LIFE`.

## The filer

`F` at the command line. **`?` shows the commands that did not fit on the line, there and everywhere else.** What it asks for, it asks one thing at a time.

| Key | What it does |
|---|---|
| `L` | Lists a volume: `#9:`, or `WORK:`. `*` is the volume that the system started from |
| `V` | Which volumes there are |
| `G` | Get: a file becomes the workfile, for `E` and `R`. `#9:SQUARES`, with no end |
| `S` | Save: files the workfile under a name |
| `N` | New: forgets the workfile. It asks first |
| `R` | Remove a file: **with** its end, `#9:SQUARES.CODE`. Then `Update directory ?`, and `Y` |
| `C` | Change a name. `#9:SQUARES.TEXT`, and then the new one, `SUMS.TEXT` |
| `T` | Transfer: copies a file, or a whole volume. `#9:SQUARES.TEXT`, to `#10:$`. The `$` means: the same name |
| `K` | Crunch: moves a volume's files together. A file lies in one piece, so room between files may be of no use until then |
| `Z` | Zero: a new, empty volume. **All that was on it is gone** |
| `D` | Date. The machine has no clock: it keeps the date that was typed last, `29-DEC-26`, and stamps files with it |
| `Q` | Back |

`=` in a name stands for anything: `#9:=.CODE` is every compiled program, and `?` does the same and asks about each.

## The editor

| Key | What it does |
|---|---|
| Arrow keys, Enter, space | Move. A number first does it that many times: `10` and the down arrow |
| `I` | Insert, up to Ctrl-C |
| `D` | Delete: move over what is to go, then Ctrl-C. Escape changes your mind |
| `X` | Exchange: type over what is there, up to Ctrl-C |
| `F`, `R` | Find `/that/`, and replace `/this//by that/` |
| `C` `B` | Copy what was last deleted or inserted to here |
| `J` `B`, `J` `E` | Jump to the beginning, the end |
| `P` | A page on. `<` and `>` turn round which way `P`, `F` and `R` go |
| `Q` | Quit: `U` to the workfile, `W` to a file of another name, `E` without keeping anything, `R` stay |

**To paste a program,** first press `S` `E` `A` `F` and then space (set, environment, auto-indent, false): that turns the automatic blanks off, which would add to the ones that the text has. Then `I`, paste, Ctrl-C.
Text comes in as fast as 115,200 baud sends it, and none is lost. The editor holds some 30K, and shows only the beginning of a longer text: cut that in two, and have the first take in the second with `(*$I #9:TWO.TEXT*)`.

Other keys, anywhere: **Ctrl-S** holds what is printed, and lets it go on. **Ctrl-F** drops what is printed, up to the next question. **Ctrl-@** (Ctrl-space or Ctrl-2 on many keyboards) breaks a program
off, but only one that reads or prints: a program that does neither is stopped by the reset button.

## Reals, and several files

**A program that prints or reads a `REAL`** is not finished when it is compiled: `WRITELN(X)` and `READLN(X)` for reals are in a library, and the **linker** puts them in. `R` sees to that by itself. It says `Linking...`, which takes a second and a half, and
runs the program. The next `R` only runs it, and so does `X` once it is filed. A program that only works with reals, `SQRT` and `SIN` too, needs no linking.

`C` alone does not link. A program that needs it and is started with `X` then says `Must L(ink first`. Either make it the workfile and press `R`, or link it by hand:

| You press | It asks |
|---|---|
| `L`, then `#9:NAME` and Enter | `Host file?` The program |
| `*`, Enter, and Enter again | `Lib file?`, twice: `*` is the system's library, and a second one is not wanted |
| Enter | `Map name?` None |
| `#9:NAME.CODE`, Enter | `Output file?` **With** its end, or `X` does not find it |

**A program that makes several files at once** has to say how big they may become. `REWRITE(A, '#9:A.TEXT')` takes all the room that the volume has in one piece until the file is closed, and a second `REWRITE` then ends with `no room on vol`. In blocks of 512 bytes:
`REWRITE(A, '#9:A.TEXT[20]')`. Or `[*]` for half the room.

## When something is wrong

```
Divide by zero
S# 1, P# 1, I# 68
Type <space> to continue
```

The segment, the procedure and the place in it, counted in bytes. The numbers are the ones that the compiler prints beside each line, if the text has `(*$L CONSOLE:*)` at its start. After the space, the system starts afresh.

| It says | |
|---|---|
| `Value range error` | An index or a number outside its type. `(*$R-*)` turns that check off |
| `Integer overflow` | From `TRUNC` or `ROUND` of a real that is too big. **Sums of integers do not say it: 32767 + 1 is -32768,** as in 1979. (The system prints that one number as `--.)*(`. That is in its Pascal, and not in the ROM) |
| `Divide by zero`, `Floating point error` | The second is for reals: also for dividing one by 0, and for `LN` or `SQRT` of a number that has none |
| `*STK OFLOW*`, and a new start | No room: a procedure that calls itself for ever, too much on the heap, or [an expression with too much waiting](#what-was-left-out) |
| `Must L(ink first` | A program with reals that was only compiled: [above](#reals-and-several-files) |
| `Proc ... undefined`, from the linker | The program needs something that is in no library here: long integers, `INTEGER[20]` |
| `Unimplemented instruction` | A set [too big to hand over](#what-was-left-out) |
| `No room on vol` from a program | A second new file, and the first has [no size](#reals-and-several-files) |
| `No room on vol`, `No directory on vol`, `Bad unit number`, `No file` | The filer means it |
| `Card?` | No card at the start. Put one in, and press a key |
| `No SYSTEM.PASCAL` | A card without the system on unit 4 |

**A card made before 29 December 2026 has the volume `SYSTEM:` as it was supplied,** and that one compiles a program with two or more file variables wrongly, or never ends, and does not link. `python3 tools/card.py add CARD.IMG 4: banks/languages/pascal/psystem/mended.vol` puts the mended one in its place.
That is the whole volume: file your workfile on unit 9 first.

## Putting it on a card

```
python3 tools/card.py make CARD.IMG                            (only for a new card)
python3 tools/card.py add CARD.IMG 4: banks/languages/pascal/psystem/mended.vol       the system
python3 tools/card.py add CARD.IMG 5: banks/languages/pascal/psystem/utility.vol      its tools
python3 tools/card.py new CARD.IMG 9: WORK                     an empty volume of 2 MB, for your work
python3 tools/card.py add CARD.IMG 9: banks/languages/pascal/programs/LIFE.TEXT
```

The last line works for any text from a PC (`.PAS`, `.TXT` or `.TEXT`). The volumes start 64 MB into the card, away from our own files and CP/M's drives, and touch neither:
[`sd-card.md`](sd-card.md#the-p-systems-volumes) has the map, and the commands that take files off again. The image is a little over 96 MB, nearly all of it zeros.

Twelve programs are in [`banks/languages/pascal/programs/`](../banks/languages/pascal/programs): seven games by Poya Lo (`BLACKJACK`, `BASEBALL`, the mancala game `ANKA`, and others), `QUEENS`, `LIFE`, `WORDS` (which words are in a text, and how often: records, pointers and a file), and two that measure, `SIEVE` and `BENCH`.

## On the simulator page

[`simulator/index.html`](../simulator/index.html), +2 and +1. The list at the top runs one of the twelve programs, already compiled, from unit 10. A `.PAS` file that you open or drop goes on to unit 9.
The buttons by the card know all six units: files on and off, a volume as an image, and back. `Format` gives units 4, 5 and 10 back as they came, and makes 9, 11 and 12 empty.
What you write is kept in the browser between visits. If the page comes with a newer unit 4, 5 or 10, files of yours on it stay, the workfile too, and the page's own files are the new ones.

---

# How it works inside

## The p-machine

A compiler has an easy time with a machine that has no registers, only a **stack.** For `A + B` it writes: push A, push B, add. An instruction, a **p-code**, is one byte, and up to a few more behind it.
`ADI`, add integers, is the byte `$82`. It has nothing to say about where its numbers are, because they are always on top of the stack. So programs are short: `TOTAL := TOTAL + I * I` is seven bytes.

The ROM has to do four things over and over: fetch a p-code from RAM, find the routine for it, move words between the stack and RAM, and call and return. Four ideas carry it.

**1. A p-code's number is its routine's address.** The instruction `DISP` takes the byte that MAR points at and jumps to page *(byte AND 31)*, low byte *(byte)*. So `$82` goes to `$0282`, in one instruction of 2 steps. `NXD` is the same, and goes on to the next byte of the program first: 6 steps for both.
That makes 256 places in the ROM, 32 bytes apart, and each p-code's routine stands at its own. The first 128 p-codes all push a small number, their own, and need about half of the 32 bytes. What they leave, and the ROM's upper half,
holds all the rest: the assembler cuts it into pieces and finds a place for each.

**2. The stack for sums is not in RAM, but in page `$FE`,** where this machine has its cells. Half of all p-codes push something. To a cell that is 6 steps a byte, and to any address in RAM 15. Little ever waits
there: 53 words is the room, and the whole p-System gets along with it. The ROM calls it **the window.** When a procedure is called, its parameters move into its frame in RAM, and whatever else waits goes there too until it returns.

**3. The register pairs point 10 bytes into a frame.** The compiler counts a procedure's words from 1, and the first of them is 12 bytes from the frame's start. So variable *n* is at `ML,MH + 2n`, with nothing else to add.

**4. A store goes by way of a page of RAM.** [Below](#what-the-instruction-set-lacked).

## The sixteen registers

This machine's registers are the first 16 cells of page `$FE`. Only they can be added to, counted, and used as pointers in one short instruction.

| Cells | Name | What is in it | Why it is a register |
|---|---|---|---|
| 0, 1 | `TL TH` | A value: the top of the stack, while it is worked on | Every sum and every store |
| 2, 3 | `XL XH` | An address in RAM | `LDA XL+` and `LMP` point MAR there in 5 steps |
| 4, 5 | `YL YH` | A second value or address | Two-operand sums, moves |
| 6 | `CL` | A count | `DEC` and a jump |
| 7 | `UU` | A byte to hand | |
| 8, 9 | `IPL IPH` | **The p-machine's program counter:** the last byte that was read | `NXD`: 6 steps to the next p-code's routine, and every p-code ends with it. `NXA` is a byte that belongs to a p-code, in 6 more |
| 10, 11 | `ML MH` | The running procedure's frame, + 10 | One p-code in twelve loads a local variable |
| 12, 13 | `GL GH` | The main program's frame, + 10 | One in nine loads a global one |
| 14 | `EP` | The window: its next free byte | Push and pop, more than any other |
| 15 | `ZP` | Another pointer into the window | Sets, and words that lie deeper |

What did not get one: the stack in RAM and the heap, which only calls and `NEW` move, and the running segment. They are cells, 1 step slower each time. While real numbers are worked with, eight of the registers are the two numbers.

## One instruction, from its fetch to the next

`ADI`, `$82`: take two numbers off the stack, and put their sum there. The routine before it ends with `NXD IPL`, which points MAR at the byte `$82` and jumps by it. The window holds 5 and 9, low bytes first, and `EP` points behind them, at `$18`:

```
   cell   $14 $15   $16 $17   $18
           05  00    09  00          EP = $18
```

| Address | Instruction | Steps | What it does |
|---|---|---|---|
| `$0282` | `POP EP` | 4 | A = `$00`, the 9's high byte |
| | `STA TH` | 2 | |
| | `POP EP` | 4 | A = `$09` |
| | `STA TL` | 2 | T = 9, and `EP` = `$16` |
| | `LDA #-2`, `ADDS EP` | 5 | `EP` = `$14`: the other number, the 5, is where it is and stays there |
| | `LDA TL`, `LML EP` | 4 | A = 9, and MAR points at the 5's low byte |
| | `ADDS M+` | 3 | that byte = `$05` + `$09` = `$0E`, and the carry is 0 |
| | `INC EP` | 3 | |
| | `LDA TH`, `LML EP` | 4 | the high half the same way, with the carry: |
| | `ADCS M+` | 3 | `$00` + `$00` + 0 |
| | `INC EP` | 3 | `EP` = `$16`: one number, 14 |
| | `NXD IPL` | 6 | the next p-code: `IPL,IPH` goes on by 1, and the byte there is the jump to its routine. If the program has gone into its next page, there are no steps left for the jump, and the code behind it does it |

**43 steps, 5.8 microseconds.** 6 of them find the next instruction. The rest take numbers off, add them, and put the sum back.

## One line of Pascal, from its text to this machine's steps

```pascal
      TOTAL := TOTAL + I * I;
```

**What the compiler makes of it.** `VAR I, TOTAL: INTEGER` gave each a word in the main program's frame. The compiler hands them out from the end of the list, so `TOTAL` is word 3 and `I` is word 4. (1 and 2 belong to the program's own call, for `INPUT` and `OUTPUT`.)
It reads the line from the left. At `TOTAL :=` it only remembers where the answer goes. Then it writes a push for each variable, and holds the `+` back until the `*`, which binds closer, is written. At the `;` it writes the store:

| Bytes | P-code | | The window afterwards |
|---|---|---|---|
| `EA` | `SLDO 3` | push global word 3: `TOTAL` | 5 |
| `EB` | `SLDO 4` | push global word 4: `I` | 5, 3 |
| `EB` | `SLDO 4` | and again | 5, 3, 3 |
| `8F` | `MPI` | multiply integers | 5, 9 |
| `82` | `ADI` | add integers | 14 |
| `AB 03` | `SRO 3` | store in global word 3: `TOTAL` | |

Loading one of the first 16 global variables is a p-code of its own for each, `$E8` to `$F7`, because it happens so often.

**What this machine makes of that,** the third time round, when `I` is 3 and `TOTAL` is 5. The frame is at `$DD08`, so `GL,GH` is `$DD12`:

| P-code | What the ROM does | Steps |
|---|---|---|
| `SLDO 3` | `$0AEA`. `GL` + 6 = `$18`, and with `GH`, which MAR stands on, `LMP` makes it `$DD18`. The byte there goes in the window. The same for `$DD19` | 41 |
| `SLDO 4` | `$0BEB`. The same with 8 | 41 |
| `SLDO 4` | | 41 |
| `MPI` | `$0F8F`. Both numbers off the window, into T and Y. Then as one does it by hand, in twos: Y's last bit is 1, so add T; halve Y, double T; and again until Y is 0. For 3 x 3 that is two rounds, of 50 steps each. The answer goes on the window | 174 |
| `ADI` | `$0282`: [above](#one-instruction-from-its-fetch-to-the-next) | 43 |
| `SRO 3` | `$0BAB`. The byte after the code is 3: X = `$DD12` + 6. The number comes off the window and goes to X, by way of the page `$FF00` | 76 |
| | | **416** |

416 steps are **56 microseconds.** The 6 steps that find the next p-code are in each row, 36 in all.

## How a procedure finds its caller's variables

In Pascal a procedure may stand inside another, and use its variables:

```pascal
PROCEDURE OUTER;
VAR COUNT: INTEGER;
  PROCEDURE INNER;
  BEGIN
    COUNT := COUNT + 1
  END;
BEGIN
  COUNT := 7;
  INNER
END;
```

Where is `COUNT` when `INNER` runs? Not at a fixed address: every call of `OUTER` has a `COUNT` of its own, and if `OUTER` calls itself there are several at once. So each call puts a **frame** on the stack in RAM, and in each frame is written where the frame of the procedure *around* it is. That is the **static link**:

```
             the frame of the main program    $DD10  <---------------+
             ...                                                     |
  $DCFE      the frame of OUTER   +0   static link  ----------------- +
                                  +2   dynamic link: the caller's frame, to go back to
                                  +4   the caller's table, +6 its segment, +8 its place, +10 its stack
  $DD0A                           +12  COUNT = 7
             ...                       ^
  $DCF0      the frame of INNER   +0   | static link = $DCFE
                                  ...
```

The compiler knows how deep each procedure stands. `INNER` is one level inside of where `COUNT` is, and `COUNT` is word 1 there. So it writes `LOD 1,1`: *go one link out, and load word 1.* The ROM takes the running frame's address, `ML,MH` - 10, which is `$DCF0`. As often as
the first number says, it reads the two bytes there and has the next frame out. Once: `$DCFE`. Then 10 + 2 x 1 more: `$DD0A`, and there is the 7. **158 steps,** against 41 for a variable of its own.

When `OUTER` is called from a procedure that is itself deep inside, the ROM has to work the static link out: it goes out from the running frame as many links as the two levels differ. That is not the caller's frame, which is why there are two links.

A call does this and more: the parameters from the window into the new frame, room for the variables, six words of links, and the called procedure's table, which says how much of each. It is the dearest thing that the p-machine does: for `INNER`, which has no parameters, 750 steps to call it and 230 to return, 133 microseconds.

## The terminal

The system's settings are for a terminal that takes one byte for each thing it can do. A real one of today wants ANSI's sequences. **So the ROM's console routine turns the one into the other, and the settings on the volume are as they came.** `GOTOXY` is 30, a column and a line, and leaves as `ESC [ line ; column H`. An arrow key comes in as three bytes and
reaches the editor as one. A byte 16 and a count stand for blanks, on the card and on the way to the screen.

## Memory

| | |
|---|---|
| `$0000` | 256 bytes of 0. **NIL is address 0,** and the supplied compiler reads through it, and is right only if it finds 0 |
| `$0100` | What the system and the ROM tell each other; the table of segments; keys typed ahead, 32 |
| `$0300` | The compiler's reserved words, sorted by their first letter, which the ROM puts there for `IDSEARCH` |
| `$0400` | Where each standard procedure is; `SIN` and its like, which are p-code; their variables |
| `$0780` | The heap, growing up |
| | room |
| to `$FDFF` | The stack, growing down, and above it the system's own code |
| `$FE00` | The registers, the window, the cells, and the UART |
| `$FF00` | The page that stores go through |

**A program has 27,166 words for its variables and its heap: 54,332 bytes,** as `MEMAVAIL` says in a program that does nothing else. The interpreter is in ROM and takes none. While it compiles a short program, the compiler has 10,000 words to spare.
It can live in less, with `(*$S+*)` at the text's start: then it keeps only half of itself in memory, has 13,900 words, and fetches the other half again and again. **That is not needed here for anything that was tried,** the compiler's own 6,577 lines too, and it costs a third of the speed.

- **Words are kept low byte first,** in RAM and on the volumes.
- **A real is 32 bits, as IEEE 754 has it,** low byte first: some 7 digits, up to 3.4E38. Numbers below 1.2E-38 are 0, and there is no minus zero.
- **`INTEGER` is 16 bits.** `CHAR` and `BOOLEAN` take a word each, but not in a `PACKED ARRAY`, where they take 8 bits and 1.
- **A set** may have 4,080 members, 0 to 4079.

## Speed

From `python3 tools/test_pascal.py speed`, in this machine's own steps at 7.3728 MHz. A real card will add some to what uses it.

| | |
|---|---|
| Reset to the command line | 1.4 s |
| The editor, with a text in it | 1.0 s |
| `R` for the program above, up to its last line | 2 s |
| Compiling `LIFE`, 84 lines | 3.5 s |
| **The compiler compiling itself, 6,577 lines** | **130 s: 3,045 lines a minute** |
| The same with its text as it came, which has `$S+` | 194 s: 2,033 lines a minute |
| P-codes a second | 75,000 in the compiler, 114,000 in `SIEVE` |
| `SIEVE`, BYTE's ten turns of September 1981 | 49.8 s |
| `QUEENS`, all 92 ways, and printing them | 7.4 s |

The parts of `BENCH`. 1 to 7 are Rugg and Feldman's benchmarks for BASIC, in Pascal, each with all that came before it:

| | Times | | Steps for one |
|---|---|---|---|
| 1 `FOR` | 10,000 | 0.62 s | 455 |
| 2 `REPEAT` | 10,000 | 0.58 s | 426 |
| 3 `K DIV K * K + K - K` | 10,000 | 2.40 s | 1,771 |
| 4 `K DIV 2 * 3 + 4 - 5` | 10,000 | 2.97 s | 2,191 |
| 5 and a procedure | 10,000 | 4.30 s | 3,170 |
| 6 and `FOR L := 1 TO 5` | 1,000 | 0.76 s | 5,604 |
| 7 and `M[L] := N` | 1,000 | 1.08 s | 7,994 |
| 8 Reals: one each of `+ - * /` | 1,000 | 1.06 s | 7,795 |
| 9 `SIN(X)` | 100 | 0.42 s | 31,038 |
| 10 `FIB(16)`, which is 3,193 calls | 1 | 0.78 s | 5,732,980 |
| 11 `C IN ['A'..'Z']` | 1,000 | 0.23 s | 1,704 |
| 12 `WRITELN` of a line | 100 | 0.45 s | 33,174 |

### Where the steps go

The compiler at work on itself, without `$S+`: 9.74 million p-codes, 1,042 million steps, 107 for each. This table and the next are from before the instructions `LMPA`, `LMPD`, `NXA` and `NXD`. With them the same work takes 8% less, 98 for each p-code, and the shares are much the same.

| | How often | | Steps for one | Of all steps |
|---|---|---|---|---|
| Calls and returns | 453,097 | 4.6% | 687 | 30.0% |
| Load a variable | 2,385,808 | 24.5% | 52 | 12.0% |
| Standard procedures: `IDSEARCH`, `MOVELEFT`, the card, the screen | 79,216 | 0.8% | 1,556 | 11.9% |
| Jumps | 1,384,522 | 14.2% | 58 | 7.8% |
| Sets | 496,906 | 5.1% | 152 | 7.3% |
| Small numbers and constants | 1,882,890 | 19.3% | 36 | 6.6% |
| Load through an address: words, bytes, fields | 679,479 | 7.0% | 96 | 6.3% |
| Store a word | 717,616 | 7.4% | 83 | 5.8% |
| Compare | 752,311 | 7.7% | 67 | 4.8% |
| Sums, and yes and no | 504,487 | 5.2% | 75 | 3.6% |
| An address: of a variable, a field, an element | 351,500 | 3.6% | 94 | 3.2% |
| Store through an address: bytes, fields, records | 56,314 | 0.6% | 140 | 0.8% |

The first form that worked took 1,824 million steps for the text with `$S+`. This one takes 1,518 million. What helped: calls that follow the static links in place of looking through the callers, and move
parameters straight to their place; sets of one word, which `IN` mostly has; a short way for each p-code whose number is below 128.

### What the instruction set lacked

Asked of the same run, where 393 million instructions took 2.65 steps each:

| | How often | Steps | Of all steps |
|---|---|---|---|
| Push a byte: `STA (EP)`, `INC EP` | 12.2 million | 73 million | 7.0% |
| Pop one: `POP EP` | 13.6 million | 54 million | 5.2% |
| Call and return, of the ROM's own routines | 4.0 million | 40 million | 3.8% |
| Point MAR to an address **and keep A:** `LML r,#>SCR`, `LMH M+` | 6.1 to 9.6 million | 41 million | 4.0% |
| The high half of a sum | 12.4 million | 34 million | 3.3% |
| `INC IPL`, the program counter | 11.4 million | 34 million | 3.3% |
| `DISP` | 9.8 million | 30 million | 2.8% |
| Is the window full? `JN OVER` | 7.1 million | 21 million | 2.0% |

- **The one real gap is the store.** To *fetch* from an address in two registers is `LDA XL+`, `LMP`. To store there, A has to hold the byte, and then nothing is left to carry the address: MAR's low half can come from a register, but its high half only from A, from the ROM, or from the RAM byte that MAR points at.
  So the high half is first written into a page of RAM, at the place that the low half names, and fetched from there: `LML XL,#>SCR`, `LMH M+`, 5 steps for each byte, and 9 before the first. A word costs 30 steps. An instruction that points MAR by a pair of registers and leaves A alone would make that some 18, and save **about 3 or 4 steps in a hundred** here.
- **An `INC` that stores first,** `STA (EP)` with the pointer moved, as `POP` moves it, would save 2 of 6 steps for each byte pushed: 24 million, 2.3 in a hundred.
- **Nothing else stands out.** The rest is what 16 bits cost on a bus of 8: every word is two of everything. `DISP`, on the other hand, is worth more here than in any other ROM. Zork's Z-machine, with its packed operands, does 28,000 instructions a second, and this one does 70,000.

## Sizes

14,813 bytes of the ROM's 16,384. 1,571 were free, in small pieces. (The table is from before `NXA` and `NXD`, which made the p-codes shorter. It is **14,569 bytes now, and 1,815 are free.**)

| | Bytes |
|---|---|
| The p-codes: loads, stores, sums, compares, jumps, strings, packed fields | 5,602 |
| Sets, of any size | 1,741 |
| Calls, returns, segments, long jumps, errors | 1,419 |
| The standard procedures | 1,458 |
| Real numbers | 1,104 |
| Units, the terminal, the keys | 1,139 |
| The card | 792 |
| Starting; the reserved words; the texts; `SIN`, `LN` and their like, 785 bytes of p-code | 2,044 |

## What was left out

- **The assembler and its programs.** `A(ssem` finds no assembler. Three of the four units in the supplied `SYSTEM.LIBRARY` have 6502 code in them and can't run: `TRANSCEN`, the long integers (`INTEGER[20]`), `TURTLEGRAPHICS`. The mended volume leaves them out, so a program that `USES` one gets the compiler's error 190, and not a stop while it runs. `SIN` and its like do not need the first: the compiler knows them itself, and the ROM has them.
- **A set of more than 256 members as a value parameter.** The ROM says `Unimplemented instruction`. `VAR` makes it work. All else with sets that big is right.
- **An expression that has more than 53 words waiting** ends with `*STK OFLOW*`. It takes some doing: four sets of 200 members in one formula.
- **Units that this machine has not got:** the printer, 6, and the remote line, 7 and 8, are "not on line".
- **The break key in a loop that neither reads nor prints.**
- **The clock.** `TIME` gives 0. The system has been told that there is one, on the volume as it came.
- **Drawing.** This machine has a terminal.

## Testing

`python3 tools/test_pascal.py`, about a minute, needs only a C compiler. Beside the machine's model runs a second p-machine, [`tools/pmachine.c`](../tools/pmachine.c), written from the manual. **After every p-code the two must agree:** the program counter, the stack, the frames, every byte stored, all of RAM every 64 p-codes, what was printed,
and the card at the end. It covers eleven programs that go through the language, the twelve in `banks/languages/pascal/programs`, programs with reals, with several files, with both and with neither, each through `R`, `X` and a power-off, sessions in the editor and the filer, keys typed ahead, a paste at full speed, slow cards, no card, a card that refuses, one that is pulled out at 40 moments, and a full volume. And the compiler compiles itself, through 9.7 million p-codes, and the
result is the same to the byte.

What the programs print was also compared with Peter Miller's own p-machine for today's computers, a third one. Where the two differ, and which is right, is in [`docs/maintaining.md`](maintaining.md#the-p-machine).

**What was not tested:** a real card, a real terminal, the real machine. Of the volume `UTILITY:`, its programs were not gone through. `A(ssem` and `D(ebug` have nothing here to run. A volume of the full 16 MB was made but not filled.
