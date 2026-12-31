# Drives B: and C: programs for CP/M by other people

Picked out of [what there is](../../../../docs/cpm-programs.md). `tools/build_cpm.py` puts every file of these folders on the ready card, but for the licences and the sources. All were run on ROM bank 9 in the model, each instruction held against a second Z80.

| Folder | Drive | What | Whose, and what allows it | From, and what was changed |
|---|---|---|---|---|
| [`signal-seeker`](signal-seeker) | B: | A night at a relay station | Costin Stroie, 2026. MIT: [`LICENSE`](signal-seeker/LICENSE) | [cstroie/signal-seeker](https://github.com/cstroie/signal-seeker) `6516de1`. Assembled with its own `build.sh` |
| [`gorilla`](gorilla) | B: | Gorillas | Francesco Sblendorio. GPL 2: [`LICENSE`](gorilla/LICENSE) | [sblendorio/gorilla-cpm](https://github.com/sblendorio/gorilla-cpm) `0de936a`. Not changed. [Source](gorilla/source), in Turbo Modula-2 |
| [`cwordle`](cwordle) | B: | A word in six guesses | Kevin Boone. GPL 3: [`LICENSE`](cwordle/LICENSE) | [kevinboone/cwordle](https://github.com/kevinboone/cwordle) `6a2a404`. Not changed. [Source](cwordle/source), in C |
| [`lighthouse`](lighthouse) | B: | The Lighthouse of Doom | Steve Kemp. GPL 2: [`LICENSE`](lighthouse/LICENSE) | [skx/lighthouse-of-doom](https://github.com/skx/lighthouse-of-doom) `5ec5c12`. **Changed:** its state is kept at `$5000`, for at `$D000` it went over CP/M. `prn.z80` is `print.z80`, for Windows takes no file called PRN. [Source](lighthouse/source): `pasmo --equ ENTRYPOINT=100h --equ ENCRYPT_STRINGS=0 --equ SPECTRUM=0 game.z80 LIGHT.COM` |
| [`ftm`](ftm) | B: | Find That Mine | Miguel Garcia, FloppySoftware. GPL 3: [`LICENSE`](ftm/LICENSE) | [MiguelVis/ftm](https://github.com/MiguelVis/ftm) `9971bb8`. Not changed. [Source](ftm/source), for his [MESCC](https://github.com/MiguelVis/mescc) |
| [`guess`](guess) | B: | A language model of 40K | HarryR. "License: MIT or Apache-2.0 as you see fit" | [HarryR/z80ai](https://github.com/HarryR/z80ai) `f5567b6`, `examples/guess`. Not changed |
| [`hitech`](hitech) | C: | HI-TECH C 3.09 | Copyright HI-TECH Software. "Free of charge for any use, private or commercial, strictly as-is": [`LICENSE`](hitech/LICENSE) | [agn453/HI-TECH-Z80-C](https://github.com/agn453/HI-TECH-Z80-C) `8cc8269`, `dist`, kept up by Tony Nicholson. `C309-22.COM` is `C.COM` here. `HELLO.C` is ours. Left out: the sources of its library, the overlays, the debugger |
| [`f83`](f83) | C: | Forth-83 | Henry Laxen and Mike Perry, 1983. "A public domain system, and may be freely distributed and copied" | SIG/M disk 154 |
| [`algol`](algol) | C: | ALGOL-M | John Flynn and Mark Moranville, Naval Postgraduate School, 1977: made for the United States | CP/M Users Group disk 28. Six of its programs |
| [`te`](te) | C: | A screen editor | Miguel Garcia. GPL 2: [`LICENSE`](te/LICENSE) | [MiguelVis/te](https://github.com/MiguelVis/te) `95d1d33`. Its `TE_ANSI.COM`, with another name. [Source](te/source), for MESCC |
| [`el-e`](el-e) | C: | Electrical engineering and design | Joe Schrabal, WA2USS, 1979 and 1980. "All rights reserved but released free for non-commercial use". It runs under BASIC-E, Gordon Eubanks's, of the same school as ALGOL-M | SIG/M disk 26 |
| [`kcalc`](kcalc) | C: | A scientific calculator | Kevin Boone. GPL 3: [`LICENSE`](kcalc/LICENSE) | [kevinboone/KCalc-CPM](https://github.com/kevinboone/KCalc-CPM) `dd48670`. Not changed. [Source](kcalc/source), for Manx's Aztec C, whose library of decimal numbers is in the program, as a compiler's always is |
| [`cal`](cal) | C: | A calendar | Kevin Boone. GPL 3: [`LICENSE`](cal/LICENSE) | [kevinboone/cpm-cal](https://github.com/kevinboone/cpm-cal) `62615a6`. Not changed. [Source](cal/source) |
| [`scalc`](scalc) | C: | A small calculator, decimal and hex | Kevin Boone. GPL 3: [`LICENSE`](scalc/LICENSE) | [kevinboone/cpm-scalc](https://github.com/kevinboone/cpm-scalc) `ba60641`. Not changed. [Source](scalc/source) |
| [`suntimes`](suntimes) | C: | Sunrise, sunset and twilight | Kevin Boone. GPL 3: [`LICENSE`](suntimes/LICENSE) | [kevinboone/cpm-suntimes](https://github.com/kevinboone/cpm-suntimes) `05463b9`. Not changed. [Source](suntimes/source), for HI-TECH C |
| [`wtd`](wtd) | C: | A to-do list | Miguel Garcia, FloppySoftware. GPL 2: [`LICENSE`](wtd/LICENSE) | [MiguelVis/RetroProjects](https://github.com/MiguelVis/RetroProjects) `5aabeda`, `wtd`. Not changed, but for a `TODO.TXT` of ours. [Source](wtd/source) |

The two groups' disks are from [agn453/CPM-UG-Disks](https://github.com/agn453/CPM-UG-Disks) `8b25ca0`.

**On the simulator page** they are in the second half of each drive and of its directory. The page keeps what a person put on B: and C: before they came, and CP/M fills a drive from the front: so the two do not meet.
