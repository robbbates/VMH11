# CP/M 2.2, as it goes on the card

What is needed to put CP/M on an SD card, for ROM bank 8, which is an 8080, and ROM bank 9, which is a Z80. [`docs/cpm.md`](../../../docs/cpm.md) says
how to use it and how it works, and [`docs/z80.md`](../../../docs/z80.md) what the Z80 adds. One card does for both.

```
python3 tools/build_cpm.py --clone ../B8Script CARD.IMG     a card with CP/M and a ready drive A:
python3 tools/card.py cpm CARD.IMG                          only CP/M itself, on to a card or a new image
python3 tools/card.py list CARD.IMG                         what is on it
```

CP/M itself is assembled from source each time, by `tools/asm80.py`: the CCP to `$DE00`, the
BDOS to `$E600`, and `bios.asm` to `$F400`. Together they are 12 sectors, at the start of drive A:.

## The licence

CP/M may be used, changed and passed on. Bryan Sparks, president of DRDOS, Inc., which owns what
was Digital Research's, said so in writing on 7 July 2022: [`LICENSE.txt`](LICENSE.txt) has his
words, as the Unofficial CP/M Web Site published them. `tools/card.py` writes that text beside
every image it puts CP/M on.

**What is here is what that permission covers, our own files, and BBC BASIC, which has a licence of its own** ([`bbcbasic/BBCBASIC.TXT`](bbcbasic/BBCBASIC.TXT)). Not Microsoft's BASIC. Not
the tests of an 8080 (`TST8080`, `8080PRE`, `CPUTEST`, `8080EXM`), whose terms are not
clear: `tools/test_cpm.py` fetches those into `banks/computers/cpm-disk/ext/`, which is not kept. [B8Script](https://github.com/robbbates/B8Script)'s CP/M
interpreter and its programs are Robb's own, and stay in
[their repository](https://github.com/robbbates/B8Script): `tools/build_cpm.py` takes them
from a clone. **Turbo Pascal is Borland's,** and is not here either: `banks/computers/cpm-disk/ext/turbo/` is the place
for your own copy, and git leaves that folder alone.

## Where each file came from

| File | What it is | From |
|---|---|---|
| `ccp.asm` | The command processor, in 8080 source: version 2.2, February 1980 | [`brouhaha/cpm22`](https://github.com/brouhaha/cpm22), commit `01018ab` of 21 July 2024. Changed in one thing: [a command is looked for on A:, area 0, too](../../../docs/cpm.md#commands-from-anywhere). The lines are marked `VMH11` |
| `bdos.asm` | The file system, in 8080 source | The same place. Not changed |
| `LICENSE.txt` | The permission | The same |
| `ASM.COM` | The assembler. "COPYRIGHT(C) 1978, DIGITAL RESEARCH" | [`skx/cpm-dist`](https://github.com/skx/cpm-dist), folder `A`, commit `f046d5f` |
| `LOAD.COM` | Makes a `.COM` file of a hex file. 1978 | The same |
| `DDT.COM` | The debugger, version 2.2. 1980 | The same |
| `ED.COM` | The line editor. 1979 | The same |
| `PIP.COM` | Copies files, version 1.5. 1979 | The same |
| `SUBMIT.COM` | Runs the commands in a file. 1977 | The same |
| `STAT.COM` | Room on a drive, sizes of files, read-only. 1979 | [`wwarthen/RomWBW`](https://github.com/wwarthen/RomWBW), `Source/Images/d_cpm22/u0`, commit `316a45b` |
| `XSUB.COM` | Lets `SUBMIT` type at a program too, version 2.0 | The same |
| `DUMP.COM` | Shows a file in hex, version 1.4 | The same |
| `bios.asm` | The BIOS's half in 8080 code | Ours |
| `HELLO.ASM` | A first program for `ASM` | Ours |
| `XM.ASM` | XMODEM and YMODEM. `tools/build_cpm.py` makes `XM.COM` of it | Ours |
| `bbcbasic/BBCBASIC.COM` | BBC BASIC for the Z80, by R. T. Russell: the build for any CP/M | [`rtrussell/BBCZ80`](https://github.com/rtrussell/BBCZ80), commit `1e932b5`. Not changed |
| `bbcbasic/BBCBASIC.TXT` | Its licence, zlib's: it may be used and passed on, and the notice stays with it | The same |
| `TURBOSET.ASM` | Sets up a Turbo Pascal 3 of your own for this terminal. `tools/build_cpm.py` makes `TURBOSET.COM` of it | Ours |

- **`ccp.asm` and `bdos.asm` are Digital Research's own source,** `os2ccp.asm` and `os3bdos.asm`,
  put by Eric Smith into a form that other assemblers take: one instruction to a line, and the
  address they are assembled for given from outside. He checked that they assemble to the bytes
  on real CP/M 2.2 disks, but for the six bytes of serial number. Here `bdos.asm` is as he left it, and `ccp.asm` has a few lines more, marked `VMH11`.
- **Two sources for the programs, because neither has all nine as Digital Research sold them.**
  `ASM`, `LOAD`, `ED` and `PIP` are the same byte for byte in both.
  RomWBW's `DDT` is changed to use `RST 6`, for a Z80's interrupts, and its `SUBMIT` has
  Digital Research's own patch that always writes to drive A:. Those two are here as they were
  sold, from `cpm-dist`: 5 bytes and 1 byte differ. `cpm-dist`'s `STAT` is an older one of
  3,072 bytes, and its `DUMP` is another program of that name. So `STAT`, `DUMP` and `XSUB`
  are RomWBW's.
- **`SUBMIT` as sold works from drive A: only.** It writes its list of commands to the drive
  you are on, and CP/M looks for it on A:.
- **No source for the nine programs is here.** Digital Research's is on the Unofficial CP/M Web
  Site, most of it in PL/M. Nothing here needs it.
- **`MOVCPM` and `SYSGEN` are left out.** They move CP/M to another address and write it to a
  disk's first tracks. Here `tools/card.py` does both: CP/M is assembled for its address.

| File | Bytes | MD5 |
|---|---|---|
| `ASM.COM` | 8,192 | `44b451bcfa33e7602c1e514160327427` |
| `DDT.COM` | 4,864 | `d79add381da89be3e2737327599d0f82` |
| `DUMP.COM` | 512 | `b2691187dd5d19e71193a0d9f690b018` |
| `ED.COM` | 6,656 | `bb11fc71dac73204a7cf61d104f4f7ae` |
| `LOAD.COM` | 1,792 | `21c2b98e55a1fbe8354523ac18b14039` |
| `PIP.COM` | 7,424 | `ed658f4379ab0a0e555fa091a44da061` |
| `STAT.COM` | 5,248 | `dc396b8617c04c623383d63ba36c4337` |
| `SUBMIT.COM` | 1,280 | `c1e8fadfa1e01ba2c15b676757027453` |
| `XSUB.COM` | 768 | `3e82c9f31bfa64c0b1fd53d3bb2ba820` |
| `bbcbasic/BBCBASIC.COM` | 18,944 | `6a8f68e035db67bde104b33c6bf9982e` |

## The ready drives A: and D:

`tools/build_cpm.py` makes a card that is one of ours, empty, with CP/M and these on it. **Drive A:** has what is CP/M's:

| | |
|---|---|
| CP/M's own | The nine programs above, `HELLO.ASM`, `XM.COM` and `XM.ASM` |
| For a Z80 only | `BBCBASIC.COM` and its licence. `TURBOSET.COM` and `TURBOSET.ASM` |

If `banks/computers/cpm-disk/ext/turbo/` has `TURBO.COM`, `TURBO.MSG` and `TURBO.OVR`, those three go on too, set up already.

**Drive D: is B8Script's.** Go there with `D:`, and run a program with `B8S NAME.B8S`:

| | |
|---|---|
| B8Script for CP/M | `B8S.COM`, the checked interpreter for the 8080, and `B8SF.COM`, the same built for speed |
| Its programs | `TINYBAS`, `PI`, `SIEVE`, `MANDEL`, `MON`, `B8SCALC`, and the two that read and write CP/M's files: `HEXDUMP` and `LEDIT` |
| Its games | `SUPERTRK`, `WUMPUS`, `HANGMAN`, `MASTER`, `G2048`, `MINES`, `ROBOTS`, `CONNECT4`, `FIFTEEN`, `LIGHTS`, `MERCHANT`, `DUNGEON`, `KLONDIKE`, `GREED`: the ones where you take turns. Those that run against a clock are slow three languages deep |
| From here | `BASIC.B8S`, Tiny BASIC that reads a listing from a file: `B8S BASIC.B8S LANDER.BAS`. [How](programs/FROMFILE.TXT). And [`LANDER.BAS`](programs/LANDER.BAS), a moon landing, and [`TREK.BAS`](programs/TREK.BAS), a small Star Trek |
| For a Z80 only | `B8SZ.COM`, the base checked B8Script for the Z80. `B8SE.COM`, the same with its line editor |
| **In user area 1,** for a Z80 only | `LITE.COM`, which is B8Script Lite, and 33 programs and games written for it, from `lite/` in B8Script's repository. `USER 1` goes there |

Lite's programs have the names of the full ones and are not the same, so they have a user area to themselves. The tiny games are left out, and `HEXLOAD`, which loads hex from a PC.

**Drives B: and C: have programs by other people:** games, a language model, a C compiler, Forth, ALGOL, an editor, and a radio amateur's sums. [Whose they are, and what allows them](others/README.md).

The lists are at the top of `tools/build_cpm.py`.
