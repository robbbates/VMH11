# ROM bank 14: a PDP-11/40, and Unix

The machine becomes a PDP-11/40 without memory management: 56K of memory, a console (the terminal), a clock, and four RK05 disk drives on the SD
card. It starts the disk on drive 0, as a PDP-11 does. It was made to run **MINI-UNIX**: the sixth edition of Bell Labs' Unix, of 1975, cut down by
Heinz Lycklama for the PDP-11s without memory management.

The source is [`pdp11.asm`](../banks/computers/pdp11/pdp11.asm), 14,881 bytes. **None of this has been near the board or a real card.** It runs in
`tools/model.c` and on [the simulator page](../simulator/index.html).

- [Which file to fetch](#which-file-to-fetch), [on the simulator page](#on-the-simulator-page), [on a card](#on-a-card), [what to type until `#`](#what-to-type-until-)
- [Using it](#using-it), [the two other disks](#the-two-other-disks), [what runs, and what does not](#what-runs-and-what-does-not), [how fast it is](#how-fast-it-is)
- [How it works inside](#how-it-works-inside), and [one instruction from its fetch to the next](#one-instruction-from-its-fetch-to-the-next)
- [Testing it](#testing-it), and [what was not tested](#what-was-not-tested)

**New here?** [Esc](start-pages.md), as the very first key, shows a page that says how to begin, and starts programs by a digit. The card needs the text `UNIX.TXT` for that. A digit logs in, and starts a program.

## Which file to fetch

**Unix is not in this repository, and not on the page.** The archive of the Unix Heritage Society has it, and
[the readme](../banks/computers/pdp11/README.md#unix-is-not-in-this-repository) says why it is only named here:

    https://www.tuhs.org/Archive/Distributions/USDL/Mini-Unix/

| File (a click saves it) | |
|---|---|
| [**`tape1.bin.gz`**](https://www.tuhs.org/Archive/Distributions/USDL/Mini-Unix/tape1.bin.gz) | **The one you need.** The system, for drive 0 |
| [`tape2.bin.gz`](https://www.tuhs.org/Archive/Distributions/USDL/Mini-Unix/tape2.bin.gz) | Sources, for drive 1 |
| [`tape3.bin.gz`](https://www.tuhs.org/Archive/Distributions/USDL/Mini-Unix/tape3.bin.gz) | The manual and other documents, for drive 2 |

## On the simulator page

| | |
|---|---|
| **On Windows, all at once** | Double-click `simulator\get-unix.cmd`. It says where the disk comes from, asks, fetches `tape1.bin.gz` into `VMH11-files\unix`, and starts the page. The next time `start.cmd` is enough |
| **To keep it at hand, by hand** | Put the files in `VMH11-files\unix`, and start the page with `simulator/start.cmd`. They go on drives 0, 1 and 2 by themselves, in the order of their names. The page unpacks a `.gz` |
| Just once, or on a phone | "Open a file", at the top, and pick `tape1.bin.gz`. It is on drive 0, or on the drive that is picked by the card |

Then set the toggles for ROM bank 14 (+8, +4 and +2 on), and pick **Start Unix, and log in** from the list.

What Unix writes is kept in the browser, sector by sector. Your own file is never changed. "Format" gives you the disk back as it is in your folder, and "Save
the image" gives you the drive as a file, with all that was written on it. If the browser has no more room for what was written, the page says so.

## On a card

    gunzip tape1.bin.gz
    python3 tools/card.py make CARD.IMG
    python3 tools/card.py add CARD.IMG RK0: tape1.bin

`RK1:` to `RK3:` are the other drives. [`sd-card.md`](sd-card.md) says how an image gets on to a real card. To have a drive's disk back as a file:
`python3 tools/card.py take CARD.IMG RK0: FILE`.

## What to type until `#`

Hold RESET, set the toggles for ROM bank 14, and let go.

| It says | You type |
|---|---|
| `@` | `rkmx` and return. That is the name of the file with the system in it |
| Its notice of rights, and 18 seconds later `login:` | `root` and return |
| `#` | What you like |

| If it says | |
|---|---|
| `No card` | There is no card, or it does not answer. Put one in and press a key |
| `No disk on drive 0`, and three steps | Do what they say. On the page the address in them can be clicked |
| `HALT 001446` | The PDP-11 stopped, at that address (in octal). A key starts it again |

**Before you switch off or close the page, type `sync`** and wait a second: Unix keeps what is written in memory for a while.

## Using it

This Unix is older than most habits:

| | |
|---|---|
| Take back a character | `#`. Or type `stty erase`, a space, the Backspace key and return: then it is Backspace, until you log out |
| Take back the line | `@` |
| End a program | **Delete** (on the page also "Stop"). Ctrl-C is a character like any other. In the first half second, while the program is still being started, Unix does not listen to it: press it again. (SIMH's PDP-11 does the same with a disk that is as slow) |
| End what you type to a program | Ctrl-D |
| Another directory | `chdir`. There is no `cd` yet |
| Stop a long listing | It cannot be held. Send it to a file, and look at that with `ed` |

| Type | |
|---|---|
| `ls -l /bin`, `ls /usr/bin` | The commands |
| `ed hello.c` | The editor. `a` adds lines until a line with only a `.`; `1,$p` shows all; `w` writes; `q` leaves |
| `cc hello.c`, then `a.out` | The C compiler. `cc -f` for a program with decimal numbers |
| `bas` | BASIC, with decimal numbers. `done` leaves it |
| `dc` | A calculator with numbers of any length: `2 200^p`. `q` leaves it |
| `cal 9 1752` | A calendar |
| `/usr/games/chess` | Chess of 1973. `p-k4` is a move, and an empty line shows the board |
| `df /dev/rk0` | How much of the disk is free: 805 blocks at the start |

The C is that of 1975. `=+` is what `+=` is today, `int x 5;` sets x to 5, and `printf` is there without asking for it.

## The two other disks

Only one can be on at a time, besides the one that Unix started from: that is this Unix's own limit.

    /etc/mount /dev/rk1 /mnt            the sources, on drive 1
    ls /mnt
    /etc/umount /dev/rk1

    /etc/mknod /dev/rk2 b 0 2           once: Unix does not know drive 2 yet
    /etc/mount /dev/rk2 /mnt            the manual, on drive 2
    nroff /mnt/man/man0/naa /mnt/man/man1/cat.1

`naa` has the manual's own way of laying out a page, and `cat.1` is the page about `cat`.

An empty drive can be made a Unix disk too: `/etc/mkfs /dev/rk1 4872`. Then `mount` it as above, and it has 4,765 free blocks for your own files.

## Another system: RT-11

**DEC's own RT-11, version 4, starts in this ROM as it is.** It was tried on the simulator page: its prompt came, and `DIR` listed 106 files. Nothing was made for it: the ROM plays the machine, and does not know which system is on the disk.

`SHOW CONFIGURATION` is RT-11's own opinion of the machine, which it finds out by trying: "PDP 11/35,40 Processor", "Extended Instruction Set (EIS)", "60 Cycle System Clock". All three are what this ROM means to be. The monitor starts at 150076, so it leaves a program 52K of the 56K. `TYPE` of a long file and TECO's way in and out worked too. The assembler, the linker and the big editors are on the disk, and have not been tried. FORTRAN and BASIC are not on it: DEC sold them apart.

The disk is `rtv4_rk.dsk`, in [SIMH's kit](https://simh.trailing-edge.com/software.html). **It is not in this repository:** the kit's licence is for use on SIMH only. If you put it in `VMH11-files/unix`, give it a name that comes after `tape1`, such as `z-rt11.dsk`: the disks go on the drives in the order of their names, and so Unix keeps drive 0. Pick it from the list to start it.

## What runs, and what does not

**Runs, and is tested:** starting, logging in, `ls`, `ed`, `cc`, `cat`, `date`, `sleep`, `sort`, `sum`, `od`, `cp`, `cmp`, `mount`, `icheck`, `nroff`, `bas`, `dc`, and C with decimal
numbers. Its screen is the same, character for character, as that of SIMH's PDP-11/40 with the same keys. This PDP-11 has no
instructions for decimals. Each one traps, and a library that the program brings does the work.

**Is not as on a real PDP-11/40:**

- The disk's "format", "do not count memory on" and "write lock" are not made. The first two say "programming error".
- A seek with interrupts on gives one interrupt, and a real RK11 gives two.
- No trace trap, and no limit for the stack. If a trap comes and SP is where there is no memory, the PDP-11 halts.
- **The clock is reckoned, not measured,** for the machine has none: 63 seconds of `sleep` are 66 to Unix, and 126 of `od` are 93. The date starts at the one on the disk. `date 1230120099` sets
  30 December, 12:00, of 1999: it knows no year after that, and 1999 has the weekdays of 2027.
- With the card out for a minute, Unix loses the programs that it had put aside. Reset it.

## How fast it is

| | Seconds |
|---|---:|
| From `rkmx` to `login:` | 18 |
| `ls` | 3 |
| `ls -l /bin` | 28 |
| `cc hello.c` | 31 |

An instruction takes 68 of the machine's steps on the average, or 9 microseconds, with a loop that is done in one go counted as the instructions that it stands for. One by one they take 83. A real PDP-11/40 took some 2.

## How it works inside

**1. The PDP-11's memory is the machine's RAM,** address for address, from 0 to `$DFFF`. Nothing is translated: PC's two bytes go to MAR, and the word is
there. In the top 8K a PDP-11 has its devices. This machine has its own cells there, so an address up there is always looked at.

**2. An instruction is one word, and `DISP` jumps by its high byte.** That byte has the operation (4 bits), the way that the source is addressed (3), and the top
bit of the source's register: `MOV`, `ADD`, `CMP`. So a handler knows all of that when it starts, and has the low byte in A: the rest of the register, and the destination.
Two tables in RAM, looked up by the low byte, say which cells those registers are.

**3. PC is kept two too low,** on the word that was last taken. `DISP` wants PC moved on after every instruction, and a number that follows the
instruction wants it too. With PC on the word last taken both are the same "add 2", and nothing has to be put right later. Only an instruction that uses PC
as a plain register sees a difference, and it gets a true one.

**4. The flags are not worked out until somebody asks.** Most instructions set all four, and the next one sets them again.

| Flag | How it is kept |
|---|---|
| N, Z | The last answer is kept. N is its top bit, and Z is "both bytes are 0" |
| C | A cell, 0 or `$FF` |
| V | **A note:** which kind of instruction it was. Only four branches ask for V. Then it is worked out, from the note, the answer, and the source, which is still there |

**5. There is a general way that every instruction can go,** and it is short because of one trick: **a register has an address too.** The registers are cells in the
page `$FE`. So once the destination's address is known, a register is no other thing than memory, and `ADD` is written once, for all eight ways of addressing. The
commonest forms have code of their own besides, which is shorter. 8.3% of what Unix does goes the general way to its end.

**6. A store through a pointer** is this machine's weak side: MAR has to be set while A holds the byte. So the address's high byte is planted beforehand in the page `SCR`, at the place
that its low byte says. `LML` with the low byte then points at it, and `LMH M` takes the high byte from there, without A.

**7. Devices.** The page `$FF` of RAM holds each register as the PDP-11 would read it. A read brings the register up to date first. After an instruction that wrote
there the ROM does what the device would do. But *after* is a problem: to look at every instruction's end whether something is to be done would cost all of
them. So PC is put aside, and pointed at **a made-up instruction in the ROM's own RAM.** The next `DISP` goes there as it goes to any other, and its handler does what there is
to do and puts PC back. Nothing is looked at, and nothing is paid, when there is nothing to do.

**8. Time.** There is no clock to ask. But a program that runs for any time at all has a loop, and a loop has a jump back. There the ROM counts how many words it
goes back, and at a call it counts 16. After 256 it adds what that takes on the average to its clock, and looks at the keyboard and at who
wants an interrupt. How long 256 words take was measured: `python3 tools/test_pdp11.py clock`.

**9. The disk** is an RK11's seven registers. A sector of a drive is a sector of the card, and goes straight into the PDP-11's memory. The whole transfer is done within the instruction that
starts it, and then the interrupt comes. A sector takes 12 ms. (A real RK05 went round once in 40.) If the card was pulled out the ROM starts it again, and tries the sector again.

**10. One loop is done in one go.** Before Unix starts a program it clears the memory for it, a byte at a time, and that is a third of all the instructions it does:
`CMP #n,R2`, `BLOS`, `CLRB (R2)+`, `BR`. One turn takes 183 steps. So `CLRB (R)+` looks at what comes next. If it is a jump five words back, and these four
instructions are there with one and the same register, the ROM clears on by itself, at 6 steps a byte, up to `n` or to the end of the page. Then the loop's own
`BR` goes on from there, so the loop still ends by itself. Nothing can come between: an interrupt only comes where time is counted, and that is at the `BR`. It is the one place where the
ROM knows a piece of a program, and does not only play a PDP-11. What the program sees is the same.

## One instruction from its fetch to the next

`ADD 4(R5),R0`, the general way. In octal it is 066500 and 000004: `$6D40`, and the number 4. `DISP` has jumped to the place of `$6D`, and A has `$40`.

| Steps | What | Why |
|---:|---|---|
| 6 | `STC R_OP,#>ADDW,#<ADDW` and `JMP S6WH` | The place only knows three things: this is `ADD`, the source is `X(R)`, and R is one of R4 to R7 |
| 17 | Bits 6 and 7 of the low byte look up which: the table `TSRC1` says R5's cell, and it goes in `SRP` | `LML IRL,#>TSRC1` points MAR into the table with the low byte itself, so there is nothing to shift |
| 12 | PC + 2, MAR there | The number 4 |
| 25 | The number + R5, low and high, into `XL` and `XH` | The source's address |
| 4 | High byte + `$20`: a carry? | If so it is in the top 8K, where the devices are |
| 24 | MAR there, and the word into `TL` and `TH`. `SHR` on the way: an odd address? | An odd one has to trap. `TL` and `TH` stay, for V's note |
| 18 | `TDST` by the low byte: a register's cell, or `$80` and more for the other ways. R0's cell goes in `XL`, and `$FE` is planted. `RET OP` | Now R0 has an address like any word in memory. `RET` through a cell goes to what the first line had stored |
| 32 | `ADDW`: MAR at the operand, `ADDS M` and `ADCS M`: the sum goes back to where it came from. The answer into `RESL` and `RESH`, C, and V's note "it was an ADD" | The only part that is about adding |
| 12 | PC + 2, MAR there, the low byte in A, `DISP` | The next one |
| **150** | | |

`MOV 4(R5),R0` has its own code: 113 steps. `MOV R2,R3` takes 55, `ADD #5,R3` 71, and `INC R3` 51.

To see any instruction so: `tools/pdp11_bench.c`, `one`.

## Testing it

```
python3 tools/test_pdp11.py                 everything: about a minute. The Unix tests want tape1.bin, tape2.bin and tape3.bin in banks/computers/pdp11/ext/
python3 tools/test_pdp11.py speed           the seconds above
python3 tools/test_pdp11.py clock           Unix's clock against the machine's
python3 tools/test_simulator.py pdp11       the page's machine against the model
NODE_PATH=$(npm root -g) node tools/test_page.js --unix      the page in a browser
```

`tools/pdp11_bench.c` holds the ROM's PDP-11 against a second one, `tools/pdp11_ref.h`, which was written in C from DEC's handbook, apart from the ROM. After every
instruction the registers, the flags and every byte stored have to be the same.

| Test | |
|---|---|
| `fuzz` | 4 million instructions made up at random, with registers and memory made up too. The loop that clears memory is often among them |
| `plain` | The same, and the session, with the ROM that does that loop one instruction at a time |
| `hello`, `devices` | Two small disks of our own. `devices` tries every register of every device, each trap and which interrupt comes first, and prints what SIMH's PDP-11/40 prints |
| `session` | Unix starts, somebody logs in, and works: `ls`, `ed`, `cc`, `date`, `sleep`. The screen is SIMH's |
| `disks` | The two other disks, `nroff`, `bas`, `dc`, and C with decimals. The screen is SIMH's, and the three disks are sound afterwards |
| `full` | The disk is filled to its last block |
| `pulled`, `gone`, `power` | The card is out for 4 seconds and for a minute, and power off and on |
| `nodisk`, `cardtool` | What the ROM says without a disk, and `tools/card.py` |

## What was not tested

- **Anything on the board or with a real card.**
- `start.cmd` on Windows with the new folder `unix`: its script was changed, and there is no Windows here to run it on.
- Drive 3 under Unix. (`devices` tries it.)
- Most of what is on the disks: Fortran, SNOBOL, `yacc`, `troff` and the rest. Nothing was found that does not run, but these were not looked at.
- Hours of work without a stop. The longest run was a few minutes of the machine's time.
