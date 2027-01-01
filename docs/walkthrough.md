# How VMH11 works, from nothing

This is a walk through the whole machine, one idea at a time. It starts with a single tick of the clock and ends with programming languages. You need to know what a bit and a byte are, and nothing about electronics.

**How to read it.** Go in order: each stop uses the one before. Every stop ends with a question. Think about it before you open the answer, because that is where it sinks in. It helps to have two things open beside it: [the block diagram](block-diagram.md), and [the stepper](../stepper/index.html), a page that shows each step as it happens (download it and open it in a browser).

| Stop | What you learn |
|---|---|
| [1. The parts](#1-the-parts) | What the 11 chips are for |
| [2. One tick](#2-one-tick) | The only thing the machine ever does |
| [3. Three instructions](#3-three-instructions) | How ticks become a program |
| [4. The chips that count](#4-the-chips-that-count) | How it finds its way through memory |
| [5. Who decides](#5-who-decides) | How it knows what to do next |
| [6. The arithmetic](#6-the-arithmetic) | How it adds, and why that is slow |
| [7. Calling and coming back](#7-calling-and-coming-back) | Subroutines without a stack |
| [8. Becoming another computer](#8-becoming-another-computer) | The interpreter, where the magic is |
| [9. A puzzle in Zork](#9-a-puzzle-in-zork) | A computer that never existed |
| [10. Lisp](#10-lisp) | A language made of one kind of box |
| [Where the steps came from](#where-the-steps-came-from) | For the curious |
| [Words you will meet](#words-you-will-meet) | A short dictionary |

**Numbers with a `$`** are hexadecimal, counting in sixteens: after 9 come A, B, C, D, E and F, for ten to fifteen. Two such digits are one byte, so a byte goes from `$00` to `$FF`, which is 0 to 255. Four of them are an address in memory.

## 1. The parts

Think of a small office where everybody shares one desk. Only one sheet of paper fits on the desk at a time. That desk is the **bus**: eight wires that carry one byte. Everything the machine does is somebody laying a byte on the desk, and somebody else picking it up.

| Who | Chips | What it is for |
|---|---|---|
| **ROM** | 1 | Holds the machine's own program. It can be read and never changes |
| **PC** | 2 | "Program counter": points at the place in the ROM where the machine is |
| **RAM** | 1 | Holds everything that changes: 64K bytes |
| **MAR** | 2 | "Memory address register": points at a place in the RAM |
| **ALU** | 2 | Does the arithmetic, and holds one byte called **A** |
| **UART** | 1 | Talks to the outside: a keyboard, a screen, and the SD card |
| **SEQ** | 1 | The sequencer: knows which step the machine is in |
| **CTL** | 1 | Control: tells everybody else when it is their turn |

That is 11. PC, MAR, the ALU, SEQ and CTL are all the same kind of chip, a **22V10**: a chip that comes empty. It has ten wires on which it can answer, and you program into it the rules for each answer. It can be erased and programmed again.

The ROM and the RAM each have a pointer of their own. PC only ever points into the ROM, and MAR only into the RAM. Remember that. It explains a lot later on.

**Question:** look at [the block diagram](block-diagram.md). Can PC or MAR ever lay a byte on the desk?

<details><summary>Answer</summary>

No. Their arrows only go one way: they take bytes from the bus, and point. Nobody can read them back. That saves chips, and it has a price that we will meet at stop 7.

</details>

## 2. One tick

A clock ticks 7,372,800 times a second. One tick is one **step**, and in a step exactly this happens:

> **One block talks. One or more listen.**

A *talker* lays its byte on the bus. Some nanoseconds later it has settled there. Then the clock ticks, and at that moment every *listener* takes the byte. Then the next step begins.

That is all the machine ever does. Everything else is which step comes after which.

**Every instruction begins with the same step, called FETCH.** The ROM talks. It lays down the byte that PC points at, which says what to do. Three things listen:

- **SEQ** takes the byte, and knows from it which step comes next.
- **PC** counts up by one, so it already points at the byte after.
- **MAR** looks whether the byte names a register, and if so it points there.

**A register** is a place for a byte that is used often. In most processors the registers are in the chip. Here they are the first 16 bytes of one page of the RAM, `$FE00` to `$FE0F`, and what makes them special is only that an instruction can name one without a second byte. The instruction `$82` means "load register 2": the `8` is the load, and the `2` is the register.

**Question:** after the FETCH of `$82`, where does MAR point?

<details><summary>Answer</summary>

At `$FE02`. Register 0 is at `$FE00`, 1 is at `$FE01`, and 2 is at `$FE02`.

</details>

## 3. Three instructions

Here is a real program. It takes the number in register 2, adds 5, and puts it back:

| Bytes in the ROM | Written | Meaning |
|---|---|---|
| `82` | `LDA r2` | Load A from register 2 |
| `0C 05` | `ADD #5` | Add the number 5 to A |
| `92` | `STA r2` | Store A in register 2 |

And this is all that happens:

| Step | Who talks | Who listens, and what for |
|---|---|---|
| 1. FETCH | ROM: `82` | SEQ: "it's a load". MAR points at `$FE02` |
| 2. | RAM | **A takes the number** |
| 3. FETCH | ROM: `0C` | SEQ: "it's an add" |
| 4. | ROM: `05` | **A takes A + 5** |
| 5. FETCH | ROM: `92` | SEQ: "it's a store". MAR points at `$FE02` |
| 6. | A | **RAM takes the number** |

Three instructions, four bytes, six steps. That is 0.8 millionths of a second.

Half of the steps are FETCHes. That is the price of an instruction: somebody has to go and read what to do.

**Question:** in steps 3 and 4 the ROM talks twice. The first byte is an instruction and the second is a number. How does the machine tell them apart?

<details><summary>Answer</summary>

By the step it is in, and by nothing else. In a FETCH, SEQ listens. In step 4, the ALU does. The bytes themselves are not marked in any way. If PC ever pointed at the `05` in a FETCH, the machine would take it for an instruction, without a doubt in its mind.

</details>

## 4. The chips that count

**PC is two chips,** because it holds 14 bits, and one 22V10 has only ten outputs. The low chip counts. When all of its bits are 1 and it is about to roll over, it says so to the high chip on one wire, and the high chip counts too. It is the odometer of a car.

**To jump, PC has to be loaded with a new address.** But an address is 14 bits, and the bus is 8 wires wide. So it takes two steps: first the high part, called the **page**, and then the low part. And here is a neat trick. PC always remembers the last byte that went by on the bus, whatever it was. (Only its low six bits, for that is all a page needs. PC's own chips had room for five of them, so the sixth is kept next door, in SEQ.) So in a jump:

1. The page goes by. Nobody has to be told anything. It is remembered, as every byte is.
2. The low part goes by, and now PC is told: *load*. It takes the low part from the bus, and the page from the byte that it remembered. All 14 bits change together.

**MAR is the same idea,** with 16 bits. Its two halves can be loaded one at a time, because an address in the RAM often comes from two different places. And it can count, which makes filling and copying quick: store, store, store, with nothing in between.

MAR's high chip does one thing more. When the address is one of the last 16 of page `$FE`, it tells the RAM to keep quiet. The UART answers at the last eight of them, and the other eight are kept for something you might add. So the keyboard and the screen are simply addresses in memory.

**Question:** why does PC load all 14 bits together, and not the page first and the low part a step later?

<details><summary>Answer</summary>

Because the low part still has to be read from the *old* place. If the page changed first, PC would point into the new page, and the next byte would come from there.

</details>

## 5. Who decides

Two chips run the show, and they share the work in a way that is worth knowing.

**SEQ knows where we are.** There are 63 *kinds* of step, and each has a number. SEQ holds the number of the one that is happening now, and at every tick it changes to the number of the one that follows. After a FETCH, the instruction decides which that is. After any other step it is nearly always the same: step 26 is followed by a FETCH, whatever brought us there. (Three steps look at the byte that goes by, and choose between two if it is a 0. The one that copies a text repeats until then. One more looks at two wires from outside.) The whole table is in [`gal/steps.txt`](../gal/steps.txt).

SEQ keeps one thing more from the instruction: three bits that tell the ALU *which* sum to do. So adding and subtracting are the same steps, and only those three bits differ.

**CTL turns the number into orders.** It has nine wires to the other chips. "ROM, talk." "A, listen." "MAR, count." For each step's number, some of the wires are on. That is all it does.

CTL is only gates. It remembers nothing, and doesn't need to: SEQ holds the number still for the whole step, so the number is CTL's memory. A few nanoseconds after a tick all nine wires are right, and they stay so until the next.

**Two things don't wait for the tick,** and need care:

- **Writing to the RAM.** The RAM has no clock. It writes for as long as it is told to. So CTL gives that order only in the second half of a step, when the address and the data have long settled.
- **Reading from the UART.** When a character is read, the UART throws it away and has the next one ready. So a false order to read, even for some nanoseconds, would lose a character. The steps were given their numbers so that it can't happen.

**Question:** you want the machine to have a new instruction. Do you need a soldering iron?

<details><summary>Answer</summary>

No. You add a row or two to the table of steps, and a program makes new contents for SEQ and CTL out of it. You program those two chips again and put them back in their sockets. While the machine was being designed, the table changed that way many times, and no wire had to move.

</details>

## 6. The arithmetic

The ALU is two chips, with four bits of A in each. One number of a sum is A itself. The other is whatever is on the bus. So "A takes A + 5" is one step.

**Adding has the longest way to go inside one step.** Think of adding on paper: you can't finish a column until you know what is carried from the column before. The worst case is 255 + 1, where a carry starts at the very bottom and has to go all the way up.

One trip through a chip takes 10 nanoseconds. Bit by bit, a carry would need seven trips. So the chips work out two bits at a time, and it takes four:

| | Nanoseconds |
|---|---|
| PC settles on its new address | 8 |
| The ROM finds the byte | 55 |
| Four carries, 10 each | 40 |
| The answer has to stand still a little before the tick | 4.5 |
| **All of it, out of the 135.6 in a step** | **107.5** |

A step must be long enough for the slowest thing that can happen in one, and that sets the speed of the clock. Adding would still fit in a faster step. Writing to the RAM would not: it gets only the second half of a step (stop 5), and it needs nearly all of that.

**A small beauty:** shifting a number to the right needs no chip of its own. A lays itself on the bus, and listens at the same time, with every bit wired one place over.

**Question:** loading a number goes through the same two chips as adding. Why is it not as slow?

<details><summary>Answer</summary>

The bits of a load don't need each other. Each goes from its wire to its own place in A, all at once. Only a sum has bits that must wait for their neighbours.

</details>

## 7. Calling and coming back

A *subroutine* is a piece of program that is used from many places. You jump to it, it does its work, and then it has to come back to wherever you came from. So somebody has to write down where that was.

In most processors, that is easy: the program counter is saved on a stack in memory. Here it can't be. **PC can't talk** (stop 1), so nobody can read where the machine is.

But there is somebody who knows: the assembler, the program that turns what we write into bytes for the ROM. When it puts down a `CALL`, it knows exactly where the next instruction will stand. **So it writes the way back, an address of two bytes, into the ROM as a part of the `CALL`.** And the `CALL` copies those two bytes into the RAM, to a place that belongs to the subroutine. At the end, a `RET` jumps to whatever is in that place.

| Step of `CALL X` | What moves |
|---|---|
| 1. FETCH | The instruction |
| 2. | ROM to MAR: point at X's own two bytes in the RAM |
| 3, 4. | ROM to RAM, twice: the way back |
| 5, 6. | ROM to PC: jump to X |

**Question:** each subroutine has one place for its way back. What goes wrong if a subroutine calls itself? And what can a program do that needs that?

<details><summary>Answer</summary>

The second call writes over the first way back, and the subroutine never gets home. A program that needs it keeps a stack of its own in the RAM, in software. B8Script, BASIC and Lisp all do that for the programs that people write in them.

</details>

## 8. Becoming another computer

So far this is a small, quick, rather odd machine that can only run what is in its ROM. Now comes the part that makes it any computer you like.

**The program in the ROM is an *interpreter*.** It reads another program out of the RAM, one piece at a time, and does what it says. The real machine disappears behind it. What you see is the machine that the interpreter pretends to be.

Take [B8Script](https://github.com/robbbates/B8Script), a language in which every command is one character. The program `2 3+#` puts 2 and 3 on a stack, adds them, and prints the answer. The interpreter does two things for ever:

> **Get the next character. Go to the piece of code for it.**

The first is easy. For the second you might expect a long list of questions: is it a `+`? Is it a `-`? That would be terribly slow. Instead **the character itself is the address of its code.** To a computer a character is a number from 0 to 255 anyway, and that number is where to jump to:

| Character | Its number | The code for it is at |
|---|---|---|
| `+` | `$2B` | `$0B2B` |
| `-` | `$2D` | `$0D2D` |
| `a` | `$61` | `$0161` |

How can one byte be an address of 14 bits? It can't name every address. But it can name 256 different ones, and the pieces of code are simply put at those. There is an instruction for it, `DISP`. It lays the byte on the bus once, and both of PC's chips listen: the low one takes all eight bits, and the high one takes the last five of them as the page. So `$2B` gives page `$0B`, byte `$2B`, and that is `$0B2B`. A single byte is a whole jump, in two steps, however many commands the language has.

(Some of the languages here have commands of another shape, and for those there is a table in the RAM: look the command up, and jump by the byte that is there.)

**The jump and the way to it are one instruction.** Before that jump, MAR has to be pointed at the byte. `LMP` does that, and an interpreter that does `LMP` and then `DISP` does it millions of times a second. But if the same thing always follows, why fetch it? Each FETCH is a step that brings one byte, and here everybody knew what the byte would be. So there is an `LMP` that *runs on*:

| | Steps | Bytes |
|---|---|---|
| `LMP`, then `DISP` | FETCH, page to MAR, low byte to MAR; FETCH, the byte to PC: **5** | 2 |
| **`LMPD`,** both in one | FETCH, page to MAR, low byte to MAR, the byte to PC: **4** | 1 |

`LMPA` is the same for `LMP` and `LDA M+`, "point there and take the byte".

**And so is the walk.** What does an interpreter do before it points MAR anywhere? It adds 1 to its own pointer, for that is what "the next command" means. The pointer is two bytes in two registers. `NXD` does all of it: it adds 1 to the low byte, points MAR, and jumps by the byte there. Six steps, one byte of ROM. `NXA` ends with the byte in A.

And if the low byte was 255? Then it becomes 0, and the high byte has to count too. SEQ finds that out by itself. The new low byte is on the bus on its way back to the RAM, and SEQ is wired to the bus: if all eight wires are 0, it takes another way. That way has no step left for the jump, so `NXD` ends with the byte in A, and the program goes on behind it, where the jump is done by hand. It happens once in 256 times.

All of that cost no chip. It took other fuses, one pin that was free, and the last numbers that SEQ had.

**A jump can hear a knock.** Two wires come to SEQ from outside: one from the UART, and one from the expansion plug. If either asks for attention, an `LMPD JNZ` that was about to jump doesn't, and the ROM goes on with what stands behind it. That costs no step, for SEQ looks at the wires while it is choosing the next step anyway. Nothing asks yet. It is there for the day that somebody plugs in a clock that ticks.

**`DISP` is why this machine is quick at being other computers.** Reading the next command and getting to its code takes 6 steps in B8Script. To add two numbers takes 14 more. (That is without its checks for mistakes. With them, reading takes 14 steps and adding 20.) Then the same again for the next character, for ever.

**The ROMs that are other computers are the same loop.** A real Z80 processor reads a byte and does what it says. So an interpreter whose "language" is the Z80's own instructions *is* a Z80, as far as any program can tell. Put CP/M on the card, and it starts. The same goes for the 6502 of an Apple 1, and the 6809.

**Question:** the ROM can't be read as data, for only PC points into it, and what PC points at is taken for instructions. RAM is full of junk when the power comes on. So how does a text such as `not found` get into the RAM, to be printed?

<details><summary>Answer</summary>

An instruction can bring a byte along, as `ADD #5` brings the 5. There is one that says "store the byte that follows me in the RAM", and another that stores every byte that follows, up to a 0. So the ROM hands itself over, in the only way it can. It takes less than a thousandth of a second, each time the machine starts.

</details>

## 9. A puzzle in Zork

Zork is an adventure of 1980, all in words. Its makers wanted to sell it for every home computer there was, and there were dozens. So they invented a computer that did not exist, the **Z-machine**, wrote the game for that, and then wrote one small interpreter for each real computer. It is the idea of stop 8, and they had it in 1979.

One of ours is in ROM bank 16. It is again: get a byte, go to the code for it.

What is special is the text. The whole game had to fit on a floppy disk, so **two bytes hold three letters:**

| 1 bit | 5 bits | 5 bits | 5 bits |
|---|---|---|---|
| 1 if the text ends here | a letter | a letter | a letter |

`a` is 6, `b` is 7, and so on to `z`, which is 31. (0 is a space, and 1 to 5 are for capitals, digits, and short forms of common words.) So `cat` is 8, 6, 25:

```
1 01000 00110 11001    or in groups of four    1010 0000 1101 1001    which is    $A0D9
```

**Question:** what word is `$AA2B`? A hint: Father Christmas employs a great many of them.

<details><summary>Answer</summary>

`$AA2B` is `1 01010 10001 01011`: the end, 10, 17, 11. That is **elf**. You have just done by hand what the ROM does for every letter of Zork. [`zork.md`](zork.md#one-sentence-from-its-packed-form-to-the-screen) follows a whole sentence of the game.

</details>

## 10. Lisp

The last stop is a language that is itself made of almost nothing. **Lisp has one kind of box.** It has two halves, and each half points to something. This is the list `(milk eggs bread)`:

```
 +------+------+     +------+------+     +-------+------+
 | milk |  ------->  | eggs |  ------->  | bread | nil  |
 +------+------+     +------+------+     +-------+------+
```

The first half is the thing. The second half is where the rest of the list is, and `nil` says that there is no more. The first half may point to another box, so a list can have lists in it, as deep as you like.

If that list is called `shop`, three functions are all you need:

| You type | You get | What it does |
|---|---|---|
| `(car shop)` | `milk` | Looks into the first half |
| `(cdr shop)` | `(eggs bread)` | Looks into the second half |
| `(cons 'tea shop)` | `(tea milk eggs bread)` | Makes a new box |

The `'` before `tea` means "the word itself". Without it, Lisp would look for something that is *called* tea, as it does with `shop`.

**And now the idea that makes Lisp what it is: a program is a list too.** `(+ 2 3)` is three boxes, with `+`, 2 and 3 in them. To run it, Lisp takes the first thing and does it to the others. Since programs are made of the same boxes as everything else, a program can take another program apart, or build one, and run it. That is how a whole Lisp, written in Lisp, fits on [one page](../banks/languages/lisp/programs/EVAL.LSP).

**Question:** after `(cons 'tea shop)`, how many new boxes are there? And why is `shop` still `(milk eggs bread)`?

<details><summary>Answer</summary>

One. Its first half is `tea`, and its second half points to the box where `shop` begins. Nothing in the old boxes has changed, and `shop` still points to the first of them. The two lists *share* the other three boxes.

That is why Lisp needs a *garbage collector*. When you are done with a list, its boxes can't simply be thrown away, for another list may still be using some of them. So now and then Lisp follows every pointer from the names that you still have, and takes back each box that it did not come to.

</details>

**That is the whole machine,** from a tick to a language that can describe itself. Where to go from here:

- **Play with it:** [the simulator](../simulator/README.md). Lisp from nothing, in ten steps, is in [`lisp.md`](lisp.md#lisp-from-nothing).
- **Read the real thing:** [how the hardware works](hardware.md), then [the table of steps](../gal/steps.txt). You can read it from top to bottom now.
- **Write for it:** [the cheat sheet](cheat-sheet.md) and [the instruction set](instruction-set.md).

## Where the steps came from

There are 63 steps, and each has a number. Those are two different jobs.

**What the steps are was worked out by thinking.** For each instruction: which bytes have to move, and in what order? Each move is a step. Then instructions share their endings. Every one that finishes by loading MAR's page from the ROM ends in the same step, whatever came before. That is how 63 steps make 244 instructions.

**What number each step has was found by a search.** To the machine it makes no difference whether a step is number 42 or number 7. To the 22V10s it does. Each of their outputs can combine only 8 to 16 conditions, such as "bit 5 is 1, bit 4 is 0, bit 2 is 1, and the rest doesn't matter". So steps that want the same wire on should have numbers that one such condition covers:

| Step | Its number, in bits |
|---|---|
| `c_call` | `000110` |
| `c_stc` | `000111` |
| `c_sta` | `001110` |
| `c_stc2` | `001111` |
| `c_pop` | `100110` |
| `c_ops` | `100111` |
| `c_op` | `101110` |
| `c_lml` | `101111` |
| **One condition covers all eight** | **`x0x11x`** |

In all eight the ROM names a cell, and MAR listens. So that is one condition of the wire that lets the ROM talk, and one of each of the wires that tell MAR's two chips to load.

There are some 10 to the 89th ways to hand out the numbers, more than there are atoms in the universe, so nobody tries them all. The search starts with a random one, swaps two numbers, and counts. Better is kept. Worse is sometimes kept too, less and less often, so that it does not get stuck on the first small hill. A million swaps take less than a minute. The numbers in the machine came out of such a search, which was free to let instructions change their codes too. [The program is here.](../tools/step-search/README.md)

**Does only one bit change from step to step, as in a Gray code?** No. Usually two, three or four do. It could not be otherwise: FETCH goes on to 41 different steps, and a number of six bits has only six neighbours. For some nanoseconds CTL sees a mixture of the old number and the new one, and for nearly every wire that does no harm, since nobody looks until the tick. The one exception is the order to read, because of the UART (stop 5). So the search also had to find numbers in which no mixture gives that order by mistake.

## Words you will meet

| Word | In these pages it means |
|---|---|
| **A** | The byte that the ALU holds: one number of every sum, and where the answer goes |
| **Bus** | The eight wires that every byte travels on |
| **Cell** | A byte in page `$FE` of the RAM, which an instruction can name with one byte. The first 16 are the registers |
| **Code** | The byte that says which instruction it is. Also called an opcode |
| **Fuses** | What is burned into a 22V10. A `.jed` file has them, and a `.pld` file is the same as equations that a person can read |
| **GAL** | A 22V10, and chips like it |
| **Guest** | In the pages about the ROMs: the program, or the processor, that an interpreter plays |
| **Handler** | The piece of a ROM that does one command of the guest |
| **Page** | 256 bytes in a row, or the high part of an address, which says which 256 they are |
| **Place** | Mostly just a place. In the pages about the ROMs, one of the 256 addresses that `DISP` can jump to |
| **Pointer** | A number that is an address |
| **Product** | One condition in a 22V10's output: "this is 1 and that is 0 and ...". An output is the OR of 8 to 16 of them |
| **ROM bank** | One 16K part of the flash chip. The toggles choose one of 32 |
| **Step** | What the machine does in one tick of the clock: usually, one byte is moved. There are 63 kinds of it |
| **Toggles** | The five switches that choose the ROM bank |

A name that starts with `/`, such as `/RD`, is a wire that is on when it is low. That is a habit of electronics, and means nothing more.
