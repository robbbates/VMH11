# What runs on the 1802, and whose it is

ROM bank 8 is an RCA 1802, and [`docs/elf.md`](../../../../docs/elf.md) says how it is used. Three kinds of things run on it:

| | Whose | |
|---|---|---|
| [`elf/`](elf) | Ours | Six programs for the COSMAC ELF: `.a18` is the source, and `.ELF` the bytes. [A page about them](../../../../docs/elf-programs.md) |
| [`studio2/`](studio2) | Paul Robson's | Eight games for the Studio II: [below](#the-studio-iis-games) |
| `elfos.disk.gz` | Mike Riley's | Elf/OS and 42 programs: [the next part](#elfos) |

`console.a18` is ours: the little of a Studio II's own ROM that the games need. `console.low` and `console.dig` are made of it.

## The Studio II's games

From [studio2-games](https://github.com/paulscottrobson/studio2-games) at `615c8c6`, and not changed: `.ST2` is the game, and `.txt` what its author says about it. **Five of them have names of ours here:** Bucket Brigade, Dot Eater, Fuel Run, Robot Rooms and Space Rocks. What Paul Robson called them is in his texts. His words are in [`LICENSE.txt`](studio2/LICENSE.txt), which has to stay beside them:

> MIT License. Copyright (c) 2016 paulscottrobson. Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction [...]

and before it:

> Note: this license does not apply to the asmx assembler whose source is in this github, nor the TVOut Arduino library, nor the Studio 2 ROM images, nor the RCA Databooks and Datasheets. The License applies to the new work only.

**So RCA's ROM and its cartridges are not here.** Each game's own text says, too: "This game is freeware. The source is included."

What a game needs of RCA's ROM is written anew in `console.a18`. Its first lines say what that is. It was found in the sources of these eight games, and in the manuals of the 1802 and of the picture chip. RCA's ROM was not looked at, nor the listing of it that is in that repository.

## Elf/OS

Mike Riley's system, on a disk on the SD card. Here is what the disk is made of.

| File | What it is | Whose |
|---|---|---|
| `elfos.disk.gz` | The disk, as it goes on the card: 8 MB, packed | Riley's programs, and ours: below |
| `bios.a18` | What Elf/OS calls for a key, a letter, a sector and some sums. The ROM has it, and puts it at `$F500` and `$FF00` | Ours |
| `bios.low`, `bios.top` | The same, assembled by `tools/build_elf.py` | Ours |
| `boot.a18` | The disk's first sector, which fetches the kernel | Ours |
| `runs.asm` | An addition to Riley's kernel, so that it reads and writes files faster | Ours |

`tools/build_elfos.py` makes the disk out of clones of Riley's repositories, and `tools/elfos.py` looks into it and puts files on it.

## Mike Riley's words

These stand at the top of each source that the disk is made of. They were read again in every one of them on 1 January 2027:

> This software is copyright 2006 by Michael H Riley
> You have permission to use, modify, copy, and distribute
> this software so long as this copyright notice is retained.
> This software may not be used in commercial applications
> without express written permission from the author.

(The year is another one in some. The notice is on the disk too, in `/notice.txt`.) So the disk may be passed on, changed or not, **but not used commercially**.

The kernel is version 4.1.1, [Elf-Elfos-Kernel](https://github.com/rileym65/Elf-Elfos-Kernel) at `455f4f5c87`, with `runs.asm` in it. There is a version 5 too, [ElfOS5_Kernel](https://github.com/rileym65/ElfOS5_Kernel), but
these programs were written for 4: under 5, `dir` reads over the kernel's own tables, for there a program has to say where a folder is opened to.

The names and numbers of the BIOS's calls are from `bios.inc` of [Elf-BIOS](https://github.com/rileym65/Elf-BIOS) at `f1a8564d25`, which has the same words. Its code is not here: `bios.a18` is written anew, and most of it is done by the ROM.

| Riley's repository | Commit | On the disk, in `/bin` |
|---|---|---|
| [Elf-Elfos-Mouse83](https://github.com/rileym65/Elf-Elfos-Mouse83) | `0427a09091` | `mouse` |
| [Elf-Elfos-Pilot](https://github.com/rileym65/Elf-Elfos-Pilot) | `1b7ec19256` | `pilot` |
| [Elf-Elfos-VTL2](https://github.com/rileym65/Elf-Elfos-VTL2) | `07e71b0e23` | `vtl2` |
| [Elf-Elfos-asm](https://github.com/rileym65/Elf-Elfos-asm) | `d9dd937dd2` | `asm` |
| [Elf-Elfos-asm2](https://github.com/rileym65/Elf-Elfos-asm2) | `3ebbf56746` | `asm2`, `link2` |
| [Elf-Elfos-chdir](https://github.com/rileym65/Elf-Elfos-chdir) | `f94a84cf7e` | `chdir` |
| [Elf-Elfos-chmod](https://github.com/rileym65/Elf-Elfos-chmod) | `3f02ab649b` | `chmod` |
| [Elf-Elfos-copy](https://github.com/rileym65/Elf-Elfos-copy) | `df6f7a900b` | `copy` |
| [Elf-Elfos-crc](https://github.com/rileym65/Elf-Elfos-crc) | `ede72a98a6` | `crc` |
| [Elf-Elfos-date](https://github.com/rileym65/Elf-Elfos-date) | `26532e70f3` | `date` |
| [Elf-Elfos-del](https://github.com/rileym65/Elf-Elfos-del) | `76fb9b535c` | `del` |
| [Elf-Elfos-dir](https://github.com/rileym65/Elf-Elfos-dir) | `1a18f7bca7` | `dir` |
| [Elf-Elfos-dump](https://github.com/rileym65/Elf-Elfos-dump) | `7c4e6a5a2f` | `dump` |
| [Elf-Elfos-edit](https://github.com/rileym65/Elf-Elfos-edit) | `2b19bfd789` | `edit` |
| [Elf-Elfos-exec](https://github.com/rileym65/Elf-Elfos-exec) | `85029c23d2` | `exec` |
| [Elf-Elfos-free](https://github.com/rileym65/Elf-Elfos-free) | `761a71bca2` | `free` |
| [Elf-Elfos-help](https://github.com/rileym65/Elf-Elfos-help) | `4b49f09f85` | `help` |
| [Elf-Elfos-hexdump](https://github.com/rileym65/Elf-Elfos-hexdump) | `a0386d9249` | `hexdump` |
| [Elf-Elfos-himem](https://github.com/rileym65/Elf-Elfos-himem) | `3b030c5975` | `himem` |
| [Elf-Elfos-kread](https://github.com/rileym65/Elf-Elfos-kread) | `2edccc4212` | `kread` |
| [Elf-Elfos-lbr](https://github.com/rileym65/Elf-Elfos-lbr) | `a5be1b13ea` | `lbr` |
| [Elf-Elfos-load](https://github.com/rileym65/Elf-Elfos-load) | `c492171bf8` | `load` |
| [Elf-Elfos-minimon](https://github.com/rileym65/Elf-Elfos-minimon) | `f38431e4fb` | `minimon` |
| [Elf-Elfos-mkdir](https://github.com/rileym65/Elf-Elfos-mkdir) | `442f151c2d` | `mkdir` |
| [Elf-Elfos-patch](https://github.com/rileym65/Elf-Elfos-patch) | `268f3391f9` | `patch` |
| [Elf-Elfos-rename](https://github.com/rileym65/Elf-Elfos-rename) | `54385cda2c` | `rename` |
| [Elf-Elfos-rmdir](https://github.com/rileym65/Elf-Elfos-rmdir) | `2a8bf4f88b` | `rmdir` |
| [Elf-Elfos-save](https://github.com/rileym65/Elf-Elfos-save) | `efbbbee9cf` | `save` |
| [Elf-Elfos-sedit](https://github.com/rileym65/Elf-Elfos-sedit) | `5a64e83d0b` | `sedit` |
| [Elf-Elfos-stat](https://github.com/rileym65/Elf-Elfos-stat) | `786b13ea02` | `stat` |
| [Elf-Elfos-sys](https://github.com/rileym65/Elf-Elfos-sys) | `29c525521d` | `sys` |
| [Elf-Elfos-touch](https://github.com/rileym65/Elf-Elfos-touch) | `942db45b31` | `touch` |
| [Elf-Elfos-type](https://github.com/rileym65/Elf-Elfos-type) | `bf1c96f2df` | `type` |
| [Elf-Elfos-ver](https://github.com/rileym65/Elf-Elfos-ver) | `9aad1a0960` | `ver` |
| [Elf-Elfos-visual02](https://github.com/rileym65/Elf-Elfos-visual02) | `c1b84f60f3` | `visual02` |
| [Elf-Elfos-xr](https://github.com/rileym65/Elf-Elfos-xr) | `03dea02128` | `xr` |
| [Elf-Elfos-xs](https://github.com/rileym65/Elf-Elfos-xs) | `f7f1b0c019` | `xs` |
| [Elf-RcBasic](https://github.com/rileym65/Elf-RcBasic) | `bff486ebbc` | `basic` |
| [Elf-RcForth](https://github.com/rileym65/Elf-RcForth) | `cb3088b730` | `forth` |
| [Elf-RcLisp](https://github.com/rileym65/Elf-RcLisp) | `b1054f95d8` | `lisp` |
| [Elf-zrun3](https://github.com/rileym65/Elf-zrun3) | `0f451b0a19` | `zrun` |

## What is not here

His assembler for the PC and his linker, [Asm-02](https://github.com/rileym65/Asm-02), [RcAsm](https://github.com/rileym65/RcAsm) and [Link-02](https://github.com/rileym65/Link-02), build the disk. Link-02 and RcAsm say nothing on who
may pass them on, so they are not in this repository: `tools/build_elfos.py` says where to clone them. The same goes for his newer programs for version 5, `ElfOs5_*`, and for his libraries.
