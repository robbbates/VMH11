# A timer on an expansion card, and what it could be for

Robb's idea, 29 December 2026. Nothing of it is built. The board has the tracks: `/IRQ` and `CLKD` on J4, `/IRQ` and the UART's `INTR` to SEQ.
[The step that looks at them](../experiments/interrupts/README.md) fits, together with the longer `LMP`.

## The card

**A counter on `CLKD` that pulls `/IRQ` low every so often,** and a flip-flop that keeps it low until the program has answered. The flip-flop matters: an emulator looks once in each emulated
instruction, and not at all during a sector from the card. A short pulse would be missed, and a long one taken twice.

| Ticks in a second | `CLKD` divided by | |
|---|---|---|
| 60 | 122,880 | 4,096 x 30 |
| 64 | 115,200 | 512 x 225 |
| 100 | 73,728 | 4,096 x 18 |

All three are exact, for 7.3728 MHz divides well. **Two chips would do,** as far as it is reckoned: a 74HC4040, which divides by 4,096, and a 22V10 for the last 30, the flip-flop, an on-off bit and the
address. The program writes to the card to say "heard", and to switch it on and off. After a reset it is off, so no ROM that knows nothing of it is disturbed.

### With a second UART

Robb, 29 December: "a second serial port is not out of the question", for file transfers, and a WiFi modem (Zimodem, on an ESP8266 or ESP32) as a Telnet terminal. A TL16C550C fits J4 as it is:
`CS0` to `IO`, `CS1` to `A4`, `/CS2` to `A3`, and **its clock is `CLKD`,** so it wants no oscillator. It is then at `$FEF0` to `$FEF7`, eight below the first one, and does `/RTS` and `/CTS` by itself, like that one.

It takes all eight addresses, so a timer on the same card has none. The UART's own spare pins can do its work: `/OUT2` to say "heard", and `/DSR` to ask if it was the timer. The UART's `INTRPT` is high
when it asks, so it goes to `/IRQ` through a transistor.

An ESP runs on 3.3 V. Its inputs want a divider or a level shifter on what the UART sends. What it sends itself is high enough for a 5 V UART's inputs, 2 V by the sheet.

## Who would use it

| Processor | What | What it gives | What it wants |
|---|---|---|---|
| **6809** | OS-9 Level One, or its free descendant NitrOS-9 | Real multitasking: a Unix in small, with a shell, processes and pipes, in 64K | A tick. A clock module, a terminal driver and a disk driver of our own |
| 6809 | FLEX, as it is | `PRINT`: a file goes out in the background while you work | A tick, and something to print to |
| **8080, Z80** | MP/M, the CP/M for many | Several CP/M programs at once, and several terminals | A tick, 32K or more. A BIOS of our own (it is called XIOS). A second terminal wants a second UART |
| 65C02 | The Apple 1 had no system | Programs of your own | A tick |
| p-machine | UCSD Pascal II.0 | Its clock would tell the time. Processes came with later versions | A count, which can be read with no interrupt |
| VMH11 itself | [B8Script](https://github.com/robbbates/B8Script), BASIC, Lisp | A clock that can be read, and waits that are right whatever the program does | A count to read. No interrupt |

**What each emulator needs in its ROM:** the code after `DISP` asks why it is there (a page crossed, or a line), looks if the program has interrupts on, puts PC and the flags on
the guest's stack, and goes to its vector. And the instructions that today do nothing much: `EI`, `DI`, `RETI`, `CLI`, `RTI`, `SYNC`, `CWAI`.

**To find out before starting any of it:** what a tick costs in speed at half a megahertz, and whether NitrOS-9's and MP/M's files may be passed on.
