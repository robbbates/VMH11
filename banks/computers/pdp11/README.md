# ROM bank 14: a PDP-11/40, for MINI-UNIX

`pdp11.asm` makes the machine a PDP-11/40 with 56K of memory, a console, a clock and four RK05 disk drives on the SD card. It is made to
run **MINI-UNIX**, which is Bell Labs' Unix of 1975, cut down for the PDP-11s that have no memory management. [`docs/unix.md`](../../../docs/unix.md)
says how to use it and how it works.

## Unix is not in this repository

Neither its disks nor any of its source. You fetch them yourself, from the archive of the Unix Heritage Society:

    https://www.tuhs.org/Archive/Distributions/USDL/Mini-Unix/

| File | What it is |
|---|---|
| `tape1.bin.gz` | **The one you need:** the system, to start from |
| `tape2.bin.gz` | Sources |
| `tape3.bin.gz` | The manual and other documents |

Unpack it (`gunzip tape1.bin.gz`), and put it on a card as the PDP-11's drive 0:

    python3 tools/card.py add CARD.IMG RK0: tape1.bin

On the simulator page it goes in as it is, `.gz` too: "Open a file", or the folder `VMH11-files\unix`.

**Why it is not here.** The archive says that it may be passed on. Its [COPYRIGHTS](https://www.tuhs.org/Archive/COPYRIGHTS), by Warren
Toomey: "Novell owns the copyright on these versions of UNIX (as well as others): 1st, 2nd, 3rd, 4th, 5th, 6th & 7th Editions, PWB/UNIX,
Mini UNIX, and 32V. In 2002, Caldera provided a BSD-style source license for these systems." But Caldera's own letter names the
editions 1 to 7 and 32V, and not MINI-UNIX, and the system itself says "RESTRICTED RIGHTS" when it starts. So what is certain is that the archive
offers it, and this repository only says where. [The study](../../../notes/unix-study.md#1-may-it-be-passed-on) has all of it.

## What is here

| | |
|---|---|
| `pdp11.asm` | The ROM's source, `pdp11.bin` its bytes, `pdp11.lst` the listing |
| `programs/hello.s` | The smallest PDP-11 program: a line on the console |
| `programs/devices.s` | Every device and trap tried, and `devices.txt`, what it prints: the same as on SIMH's 11/40 |
| `ext/` | Not in git: put `tape1.bin`, `tape2.bin` and `tape3.bin` here, and `python3 tools/test_pdp11.py` and the page's tests run their Unix parts too |

`tools/asm11.py` assembles the two programs.
