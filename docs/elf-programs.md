# Six programs for the ELF

They are ours, and small enough to type in with sixteen keys and to understand to the last byte. Each one brings in something new, so the order is a good one. [How the keys work](elf.md#a-first-session) is on the ELF's own page.

| | Bytes | New in it |
|---|---|---|
| [Blink](#blink): the lamp goes on and off | 15 | Registers, a loop that only takes time, the lamp |
| [Count](#count): the digits count to 99 | 43 | Memory, `OUT 4`, sums in tens |
| [Add](#add): a sum of what you type | 29 | The key IN, `INP 4`, the carry |
| [Catch](#catch): a game on two digits | 92 | All of that together, and chance |
| [Jupiter](#jupiter): a picture | 512 | The picture chip and its interrupt |
| [Ship](#ship): a picture that moves | 217 | Work between two pictures |

**To type one in:** `L`, then each byte and Enter, and `G` at the end. **From the card:** `T`, and choose. In the simulator they are in the list at the top.

The left column of a listing is the address, then come the bytes to type, and then RCA's names for them. All numbers are hex: `48` is 4 × 16 + 8 = 72. A name with a colon is a place, and behind `;` is a note.

## What an 1802 has

- **D** is the one byte that all sums go through.
- **DF** is one bit beside it: what did not fit, when two bytes are added.
- **R0 to RF** are sixteen registers of two bytes. They hold addresses, and counts. `PHI 3` puts D into the high half of register 3, and `PLO 3` into the low half. `GHI 3` and `GLO 3` get them back.
- **P** says which register is the program counter, and **X** which one the sums take their address from. Both are 0 at the start: so register 0 runs the program.
- **Q** is the lamp.

That any register can be the program counter is what makes an 1802 an 1802.

For more, there is Tom Pittman's *A Short Course in Programming*, written for the ELF II, an ELF with its keys on the board. It is his, so it is not here; [his page has it](http://www.ittybittycomputers.com/IttyBitty/ShortCor.htm).

## Blink

```
0000  F8 48        START:  LDI  48                 ; 48 is how long. Try 10, or FF
0002  B3                   PHI  3                  ; register 3 is $48xx now
0003  23           WAIT:   DEC  3                  ; count it down
0004  93                   GHI  3                  ; until its high half is 0
0005  3A 03                BNZ  WAIT
0007  31 0C                BQ   OFF                ; is the lamp on?
0009  7B                   SEQ                     ; no: on
000A  30 00                BR   START
000C  7A           OFF:    REQ                     ; yes: off
000D  30 00                BR   START
```

There is no clock in an ELF. So whoever wants to wait has to do something useless for just as long. Register 3 begins at `$4800`, and the three instructions of `WAIT` count it down until its high half is 0. That is 256 × 72 = 18,432 times three instructions, of 2 machine cycles each. An ELF makes 220,080 cycles in a second: so it is half a second.

`BNZ WAIT` is `3A 03`. The `03` is the address to go to, in the same page of 256 bytes, if D is not 0.

**Try:** the byte at `0001`. `10` is fast, and `FF` slow.

## Count

```
0000  90                   GHI  0                  ; register 0 is the program counter, in page 0: so this is a 0
0001  B4                   PHI  4                  ; register 4 is the address of NUMBER
0002  F8 2A                LDI  <NUMBER
0004  A4                   PLO  4
0005  E4                   SEX  4                  ; and OUT takes its byte from there
0006  F8 00        AGAIN:  LDI  0
0008  54           NEW:    STR  4                  ; the new number
0009  64                   OUT  4                  ; show it. OUT moves register 4 on,
000A  24                   DEC  4                  ;   and here it goes back
000B  F8 28                LDI  28                 ; wait a little, as in BLINK
000D  B3                   PHI  3
000E  23           WAIT:   DEC  3
000F  93                   GHI  3
0010  3A 0E                BNZ  WAIT
0012  04                   LDN  4                  ; one more
0013  FC 01                ADI  1
0015  54                   STR  4
0016  FA 0F                ANI  0F                 ; is the right digit an A now?
0018  FB 0A                XRI  0A
001A  3A 21                BNZ  SAME
001C  04                   LDN  4                  ; yes: 6 more makes 10 of 0A, and 20 of 1A
001D  FC 06                ADI  6
001F  30 22                BR   CHECK
0021  04           SAME:   LDN  4
0022  FB A0        CHECK:  XRI  0A0                ; was that the 99? Then from the start
0024  32 06                BZ   AGAIN
0026  FB A0                XRI  0A0                ; (the same XOR once more, and the number is back)
0028  30 08                BR   NEW
002A  00           NUMBER: DB   0
```

**How a byte gets to the digits.** `OUT 4` takes the byte where register X points. So X is made 4, register 4 points to a byte of memory, and the number has to be there first. `OUT` also moves the register on by one, which is good for sending a row of bytes, and here it is in the way: `DEC 4` puts it back.

**Why the first two instructions?** Register 4 needs the address `$002A`. Its high half is 0, and `GHI 0` is a 0 for one byte, where `F8 00` is two: the program runs in page 0, so the high half of its own program counter is 0.

**Counting in tens.** One more than `09` is `0A`, in hex. So if the right digit has become an `A`, 6 more are added, and `0A` turns into `10`. At `9A` that makes `A0`, and there it begins again.

**Try:** lock the memory with `P` while it runs. Now it stands still: it cannot write its number down any more, and reads the old one again and again. Another `P`, and it goes on.

## Add

```
0000  90                   GHI  0
0001  B4                   PHI  4                  ; register 4 is the address of BYTE
0002  F8 1C                LDI  <BYTE
0004  A4                   PLO  4
0005  E4                   SEX  4
0006  90                   GHI  0                  ; register 5 is the sum
0007  A5                   PLO  5
0008  85           SHOW:   GLO  5
0009  54                   STR  4
000A  64                   OUT  4
000B  24                   DEC  4
000C  3F 0C        PRESS:  BN4  PRESS              ; wait until IN goes down
000E  6C                   INP  4                  ; the two keys: they are in D, and at BYTE too
000F  85                   GLO  5
0010  F4                   ADD                     ; D = D + BYTE. The ninth bit is DF
0011  A5                   PLO  5
0012  33 17                BDF  OVER
0014  7A                   REQ
0015  30 18                BR   LETGO
0017  7B           OVER:   SEQ
0018  37 18        LETGO:  B4   LETGO              ; wait until IN comes up again. Else it would add the same again and again
001A  30 08                BR   SHOW
001C  00           BYTE:   DB   0
```

Type two digits and press IN, and again. The digits show the sum. When it does not fit into one byte, the lamp lights: `E0` and `42` make `122`, and you see `22` and the lamp.

`BN4 PRESS` goes back to itself as long as IN is not down. `INP 4` puts the two keys into D, and into memory where X points, and so the `ADD` behind it finds them there. Then `B4 LETGO` waits until you let go. Without that it would add the same number some thousand times while your finger is down. Leave it out and see: put `C4 C4`, which does nothing, in place of `37 18`.

## Catch

The left digit stands still, and the right one runs from 0 to 9 and round again. **Press IN when they are the same.** The lamp lights, and the next one is an eighth faster. When you miss, the digits show how many you caught. IN begins again.

```
0000  90                   GHI  0
0001  B4                   PHI  4                  ; register 4 is the address of BYTE
0002  F8 5B                LDI  <BYTE
0004  A4                   PLO  4
0005  E4                   SEX  4
0006  F8 00        GAME:   LDI  0
0008  A7                   PLO  7                  ; register 7: how many you have caught
0009  F8 20                LDI  20
000B  A5                   PLO  5                  ; register 5: how long a digit stays. Less is faster

                   ; ---- A new digit to catch. Register 8 has been counting while you waited, so nobody knows what it is now
000C  88           NEW:    GLO  8
000D  FA 70                ANI  70                 ; 00 to 70
000F  FC 10                ADI  10                 ; 10 to 80: the left digit
0011  B6                   PHI  6                  ; register 6: the left one in its high half, and the right one in its low
0012  F8 00                LDI  0
0014  A6                   PLO  6

                   ; ---- The next digit
0015  16           NEXT:   INC  6
0016  86                   GLO  6
0017  FB 0A                XRI  0A
0019  3A 1C                BNZ  SHOW
001B  A6                   PLO  6                  ; after 9 comes 0
001C  96           SHOW:   GHI  6
001D  54                   STR  4
001E  86                   GLO  6
001F  F1                   OR                      ; both together
0020  54                   STR  4
0021  64                   OUT  4
0022  24                   DEC  4
0023  85                   GLO  5
0024  B3                   PHI  3
0025  18           WAIT:   INC  8
0026  37 2E                B4   PRESSED
0028  23                   DEC  3
0029  93                   GHI  3
002A  3A 25                BNZ  WAIT
002C  30 15                BR   NEXT

                   ; ---- IN is down. Are they the same?
002E  96           PRESSED: GHI 6
002F  F6                   SHR
0030  F6                   SHR
0031  F6                   SHR
0032  F6                   SHR
0033  54                   STR  4                  ; the left one, at the right
0034  86                   GLO  6
0035  F3                   XOR
0036  3A 4E                BNZ  MISSED
0038  7B                   SEQ                     ; caught
0039  17                   INC  7
003A  85                   GLO  5                  ; an eighth faster
003B  F6                   SHR
003C  F6                   SHR
003D  F6                   SHR
003E  54                   STR  4
003F  85                   GLO  5
0040  F7                   SM
0041  A5                   PLO  5
0042  37 42        UP:     B4   UP                 ; wait until IN is up
0044  F8 30                LDI  30                 ;   and a little more
0046  B3                   PHI  3
0047  23           PAUSE:  DEC  3
0048  93                   GHI  3
0049  3A 47                BNZ  PAUSE
004B  7A                   REQ
004C  30 0C                BR   NEW
004E  87           MISSED: GLO  7                  ; the score
004F  54                   STR  4
0050  64                   OUT  4
0051  24                   DEC  4
0052  37 52        UP2:    B4   UP2
0054  18           DOWN:   INC  8
0055  3F 54                BN4  DOWN               ; IN again
0057  37 57        UP3:    B4   UP3
0059  30 06                BR   GAME
005B  00           BYTE:   DB   0
```

**Where does chance come from?** Register 8 counts as long as the program waits for your finger. Nobody presses a key at the same 20,000th of a second twice, so its low half is as good as dice. `ANI 70` keeps three of its bits, and 1 more makes a digit from 1 to 8.

**How fast is it?** Register 5 begins at `20`: then a digit stays for 0.37 seconds. Each time an eighth is taken off, which is `SHR` three times. Below 8 an eighth is 0, so the fastest is 7, or 0.08 seconds. That takes 14 catches. Does anybody get that far? We do not know, so tell us.

**Try:** `20` at `000A` is the speed at the start.

## Jupiter

A picture of 64 by 32 dots: the planet with its red spot, some stars, and a ship. The program is the first 54 bytes, and the picture the last 256. Eight bytes are a row, and each bit is a dot.

```
0000  90                   GHI  0                  ; the high halves are all 0
0001  B1                   PHI  1
0002  B2                   PHI  2
0003  B3                   PHI  3
0004  F8 12                LDI  <INTR              ; register 1 is where an interrupt goes
0006  A1                   PLO  1
0007  F8 FF                LDI  0FF                ; register 2 is the stack: it grows down from the end of the page
0009  A2                   PLO  2
000A  F8 2E                LDI  <MAIN              ; register 3 is the program counter from here on, for register 0 belongs to the picture
000C  A3                   PLO  3
000D  D3                   SEP  3

                   ; ---- The interrupt, 60 times a second: docs/elf.md goes through it step by step
000E  72           DONE:   LDXA
000F  F6                   SHR
0010  72                   LDXA
0011  70                   RET
0012  22           INTR:   DEC  2
0013  78                   SAV                     ; X and P
0014  22                   DEC  2
0015  52                   STR  2                  ; D
0016  7E                   SHLC
0017  22                   DEC  2
0018  52                   STR  2                  ; and DF
0019  F8 01                LDI  >PICTURE           ; register 0 = $0100: from there the picture comes
001B  B0                   PHI  0
001C  F8 00                LDI  0
001E  A0                   PLO  0
001F  80           ROW:    GLO  0
0020  E2                   SEX  2
0021  E2                   SEX  2
0022  20                   DEC  0                  ; each row of dots is four lines
0023  A0                   PLO  0
0024  E2                   SEX  2
0025  20                   DEC  0
0026  A0                   PLO  0
0027  E2                   SEX  2
0028  20                   DEC  0
0029  A0                   PLO  0
002A  3C 1F                BN1  ROW
002C  30 0E                BR   DONE

                   ; ---- It lights the lamp, puts 42 on the digits, and then there is nothing to do any more
002E  E3           MAIN:   SEX  3                  ; (X is the program counter: so OUT takes the byte behind it)
002F  64                   OUT  4
0030  42                   DB   42
0031  E2                   SEX  2
0032  69                   INP  1                  ; the picture chip on
0033  7B                   SEQ
0034  30 34        STAY:   BR   STAY

                   ; ---- The picture. Each byte is eight dots, and eight bytes are a row
```

**The program only asks for the picture, at `0032`, and then does nothing.** The rest is the interrupt, and one like it stood in nearly every 1802 program with a picture. [What happens in one line of it](elf.md#one-line-of-a-picture-from-memory-to-the-wire) is on the ELF's page. Here it is step by step:

The picture chip has no memory. 60 times a second it says to the 1802: *now*. Whatever the 1802 is doing, it stops, and goes on at the address in register 1, with register 2 as X. It has 29 machine cycles. One is gone with that, and each instruction takes 2. So there is time for exactly 14 instructions, and then the chip takes 8 bytes from where register 0 points, whether that is right by then or not.

1. **Put away what the main program needs,** 7 instructions: X and P, D, and DF. `SHLC` moves DF into D, for only D can be stored.
2. **Point register 0 to the picture,** 4 instructions.
3. **Keep where the row begins,** in D: `GLO 0`. Two `SEX 2` do nothing, for X is 2 already. They are there for their 4 cycles. That was the 14th.
4. Now the chip takes 8 bytes, and register 0 moves on by 8. Then there are 6 cycles until the next line: three instructions. **A row of dots is four lines high, so register 0 has to go back,** three times of four. `PLO 0` does that. But if the row was the last one of its page, the high half has gone on by one as well, and `DEC 0` before it puts that right.
5. Before the fourth line, `BN1 ROW` goes round for the next row. After the fourth nothing has to go back: register 0 is at the next row already, and `GLO 0` and the two `SEX 2` fill the 6 cycles. The chip pulls EF1 while it is at the last four lines, and then the loop ends.
6. **Everything back,** and `RET` loads X and P again. Register 1 is the program counter here. It is at `DONE` now, which stands in front of `INTR`: so after `RET`, it points to `INTR` once more, ready for the next time.

**Try:** `40` at `001D`. The picture begins 8 rows further down, for 8 rows are 64 bytes, or `40`. Or draw one of your own. It goes from `0100` to `01FF`, and to type it in you need the address `0100`, which is 256 times `+` away: a file from a PC is less work. [How one gets on the card](elf.md#the-card).

## Ship

The same interrupt, but register 0 points to `$0000`. **So the picture is the program itself,** and the dots at the top of the screen are its own instructions. A few in the last row are the stack. Between them flies a ship, one dot to the left in each picture, and it comes in again at the right.

```
0030  E2           MAIN:   SEX  2
0031  69                   INP  1                  ; the picture chip on
0032  00           FRAME:  IDL                     ; sleep until the picture has been sent
0033  F8 D7                LDI  <SEA-1             ; register 4 is the last byte of the ship's last row
0035  A4                   PLO  4
0036  F8 07                LDI  7                  ; 7 rows
0038  A7                   PLO  7
0039  E4                   SEX  4
003A  84           LINE:   GLO  4                  ; register 5 is the first byte of the same row
003B  FF 07                SMI  7
003D  A5                   PLO  5
003E  05                   LDN  5
003F  FE                   SHL                     ; its leftmost dot goes into DF, and so it will come in again at the right
0040  F8 08                LDI  8
0042  A6                   PLO  6
0043  F0           BYTE:   LDX                     ; 8 bytes, from the right: each one moves to the left, and hands its leftmost dot on
0044  7E                   SHLC
0045  73                   STXD
0046  26                   DEC  6
0047  86                   GLO  6
0048  3A 43                BNZ  BYTE
004A  27                   DEC  7                  ; register 4 is at the end of the row above now
004B  87                   GLO  7
004C  3A 3A                BNZ  LINE
004E  E2                   SEX  2
004F  30 32                BR   FRAME

                   ; ---- The ship: 7 rows of 8 bytes, each bit a dot
00A0  00 00 00 00          DB   00, 00, 00, 00, 0C, 00, 00, 00
00A4  0C 00 00 00
00A8  00 00 00 00          DB   00, 00, 00, 00, 1C, 00, 06, 00
00AC  1C 00 06 00
00B0  00 00 00 7F          DB   00, 00, 00, 7F, 0FF, 0FF, 0E, 00
00B4  FF FF 0E 00
00B8  00 00 01 99          DB   00, 00, 01, 99, 99, 99, 0FE, 00
00BC  99 99 FE 00
00C0  00 00 00 7F          DB   00, 00, 00, 7F, 0FF, 0FF, 0E, 00
00C4  FF FF 0E 00
00C8  00 00 00 00          DB   00, 00, 00, 00, 1C, 00, 06, 00
00CC  1C 00 06 00
00D0  00 00 00 00          DB   00, 00, 00, 00, 0C, 00, 00, 00
00D4  0C 00 00 00
00D8  00           SEA:    DB   00
```

(What comes before is as in Jupiter, but for the registers that it sets: 4 and 5 get a 0 in their high halves here, and so `MAIN` is at `0030`.)

**`IDL` is the trick.** The 1802 sleeps until the interrupt wakes it, and goes on when that is done: then the picture has just been sent, and there is the most time until the next one. So the ship never moves while it is being sent.

**A row of 64 dots moves one place** from the right end to the left: `SHLC` moves 8 dots, takes one in at the right, and hands one on at the left, in DF. The first dot to come in is the one at the far left: that is what the `SHL` at the start is for.

**Try:** `FF` at `00A4`, and then some dots of your own in the seven rows from `00A0` on. Typing them while the ship flies is not possible: stop it first, with `S`.
