# CP/M-65's own files

What ROM bank 11 needs to run CP/M-65, David Given's CP/M for the 6502. How to use it, and how it works: [`docs/cpm65.md`](../../../../../docs/cpm65.md).

**This is not the CP/M of ROM bank 9.** That one is for a Z80, and its files are in [`banks/computers/cpm-disk/`](../../../cpm-disk/). Programs of both end in `.COM`, and neither computer can run the other's. So each has its own part of the card, and `tools/card.py` and the simulator refuse a `.COM` that is meant for the other.

| File | What it is | Whose |
|---|---|---|
| `boot.asm`, `boot.bin` | 84 bytes that the ROM puts in page `$FF`. They load CP/M from the card | Ours |
| `bios.asm` | The BIOS, the only part of CP/M that knows the computer: the terminal, the drive, and the drivers TTY and SCREEN | Ours. Its `RELOC` and its list of drivers follow David Given's |
| `BDOS.SYS` | The part that knows what files are, with `bdos.patch` | David Given's |
| `bdos.patch` | The few lines of it that we changed, and [why](#what-we-changed) | |
| `disk/CCP.SYS` | The part that prints `A>` and reads a line | David Given's |
| `disk/ASM`, `ATTR`, `BEDIT`, `CAPSDRV`, `CLS`, `COPY`, `CPUINFO`, `DEVICES`, `DINFO`, `DUMP`, `KBDTEST`, `LIFE`, `LS`, `MORE`, `OBJDUMP`, `QE`, `SCRNTEST`, `STAT`, `SUBMIT` `.COM` | Its tools, among them an assembler and an editor | David Given's, Henrik Löfgren's, Ivo van Poorten's and Sven Oliver Moll's |
| `disk/ATBASIC.COM` | Altirra BASIC, for which Atari's was the model | Avery Lee's, and for CP/M-65 David Given's |
| `disk/DS.COM` | DwarfStar, an editor with WordStar's keys | Ivo van Poorten's |
| `disk/LBFORTH.COM` | lbForth | Leif Bruder's, and for CP/M-65 Henrik Löfgren's |
| `disk/PINT.COM`, `PLOAD.COM`, `PASC.OBB` | Pascal-M: a compiler, and what runs its programs | Niklaus Wirth's, Mark Rustad's and Hans Otten's, and for CP/M-65 David Given's |
| `disk/Z65.COM` | Runs stories for the Z-machine, version 3 | Henrik Löfgren's |
| The others in `disk/` | Texts that explain these, and examples | David Given's. `HELLO.PAS`, `LS.ASM` and `DS.TXT` are from the same people as the programs |

**What their authors allow is in [`LICENSE.txt`](LICENSE.txt), in their own words.** It has to go along with the programs wherever they go: `tools/cpm65.py card` writes it beside the card's image. In short:

| | |
|---|---|
| CP/M-65, its tools, DwarfStar and Z65 | BSD, 2 clauses: "Redistribution and use in source and binary forms, with or without modification, are permitted" |
| Altirra BASIC | "Copying and distribution of this file, with or without modification, are permitted in any medium without royalty provided the copyright notice and this notice are preserved." |
| Pascal-M | MIT |
| lbForth | "I, the copyright holder of this work, hereby release it into the public domain." |

**Left out:** `edit205`, for it is under the GPL, version 3. The story `MOONGLOW.Z3`, which comes with Z65 and is only called "freeware". `MBROT`, which was made from a program whose licence we did not find. And what needs a second serial line, other terminals or other drives.

## How these were made

From <https://github.com/davidgiven/cpm65>, commit `d0287f9`, with [llvm-mos](https://llvm-mos.org). In a clone of it:

```
git apply bdos.patch
make LLVM=<llvm-mos>/bin src/bdos/+bdos src/+ccp apps/+ls ...      a target for each
python3 tools/cpm65.py fetch CLONE                                 and this takes them from there
```

`WANTED` in `tools/cpm65.py` says which target each file is. Nothing but the BDOS is changed.

## What we changed

Four places in the BDOS. Each is a mistake that a computer shows which has a big drive, or only one, or whose typist is ahead of it:

| Where | What happened | Now |
|---|---|---|
| `get_fcb_block` | It says whether a file has a block here, and looked only at the low byte of the block's number. So a file ended at block 256, 512 and so on, where the drive has more than 255 blocks | It looks at both |
| `CONOUT` | While it prints, it looks whether Ctrl-S was pressed, and keeps any other key for later. It has room for one, and a second one went over the first | As long as it holds one, it leaves the others where they are |
| `CONIN`, and the function 6 | They gave 0 in place of the key that was kept, or went past it | They give the key |
| `convert_user_fcb` | It chooses the drive that a file is on, and eight functions call it. If there is no such drive it said so, but seven of them did not look, and went on with the last one. So `COPY X B:X` seemed to make a copy on `B:`, and wrote over `X` itself | The function that called it fails: "cannot create destination file" |

The BDOS still can't use blocks of 16K, such as the Z80's drives have here: `get_fcb_block_index` shifts by 7 less the block's shift, and that is 0 then, which its loop takes for 256. So our drive has blocks of 2K.
