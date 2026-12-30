# Free programs for FLEX

Three programs from the FLEX Software Archive. SWEEP's and Kermit's own words let them be passed on. Small C's
words are about Ron Cain's original, and its FLEX version says nothing for or against. They are the simulator page's
FLEX drive 2, and `tools/build_flex.py` puts them on a disk (`free_disk()`).

Each folder is one program. A `.CMD` file is the file as it was on its disk, byte for byte. Every other file is kept
as plain text, so that it can be read here: on the disk it becomes a FLEX text file again (a CR at the end of each
line). The MD5 in the tables is the file as it was on its disk.

## Small C (`smallc/`)

Ron Cain's Small C 1.1, in Serge Stepanoff's FLEX version 2.1 (1982) as G. Trott adapted it in 1984, from the
archive's disk `SMALLC_2`. `NOTES.TXT` is its
manual, and says where it comes from: Ron Cain "was kind and farsighted enough to place it in the public domain via
articles in Dr. Dobbs Journal". Nothing on the disk restricts the FLEX version.

The compiler runs, and compiles `PRIME.C` to assembly. Its run-time, `RUN9.ASM` (and `RUN9.C`, the same with
`#asm` around it), is written for the MACE assembler, which TSC's `ASMB` does not take, so a compiled program does not
yet assemble here. `RUN1.ASM` is the run-time for the 6801 and 6301. Two covering letters on the disk, `READ-ME.TXT`
and `READ-ME2.TXT`, are not Small C's and are left out.

| File | What it is | Bytes on the disk | MD5 |
|---|---|---|---|
| `SMALLC.CMD` | the compiler: `SMALLC`, then the file names it asks for | 21,420 | `8bc3d2f0c30c3ef06e993733735c1dba` |
| `NOTES.TXT` | the manual | 19,152 | `308d1b984c4264b140b9df1a7a47bccb` |
| `RUN9.ASM` | the 6809 run-time | 8,064 | `1e8650f7f0af4915148958dd6ea5ed55` |
| `RUN9.C` | the same, to `#include` | 8,064 | `ee2746abe0e45a199c02b0c0433ae921` |
| `IO9.C` | a small input and output library | 504 | `8c40a373722da96ccefbf92495faef5a` |
| `RUN1.ASM` | the 6801 and 6301 run-time | 8,820 | `370948160c19ab1914c7f56007f71100` |
| `TRACE.CMD` | a tracer for compiled programs | 1,008 | `be4692766e95b5bb468b1e46cda1bf15` |
| `TRACE.ASM` | its source | 4,788 | `e6db681f77fcd46261c05d5aad0fdb8f` |
| `TRACE.TXT` | how to use it | 11,088 | `0a70ba53fcd17edb97ce29f9a8bc3aa6` |
| `HELLO.C` | a first program | 252 | `b274fd947616f30b8dd51ac58c6cd177` |
| `PRIME.C` | BYTE's sieve, without `for` loops | 1,008 | `71e4d01b8e9de7348144b5ada3550c60` |

## SWEEP (`sweep/`)

C. G. Butcher's file manager (1985), from the archive's disk `LIB29`: one menu to copy, delete, rename, tag, view
and mass-copy files. It works here. Its source says: "PROVIDED FOR FREE DISTRIBUTION TO 6809 FLEX USERS WITH THE
ONLY REQUEST, THAT THE AUTHORS NAME SHOULD NOT BE REMOVED FROM ANY COPY OF EITHER THE SOURCE CODE OR THE ASSEMBLED
MACHINE CODE". `SW.CMD` is a second build that was on the same disk: the same size and the same messages, but its code differs.

| File | What it is | Bytes on the disk | MD5 |
|---|---|---|---|
| `SWEEP.CMD` | the program | 4,032 | `ac024b3b1cef8848503fcb9d6e86d20a` |
| `SW.CMD` | the second build | 4,032 | `71b76230b2eefc8e61030b1194df4e3c` |
| `SWEEP.TXT` | its source | 15,624 | `b37cdc71c53189ffbffd4338ce4788c2` |

## Kermit (`kermit/`)

D. J. Rowland's small Kermit for FLEX 9 (Brighton Polytechnic), from `LIB29`: it gets and sends text files with a
Kermit server. Its source says: "This software can be copied, modified etc. as required but subject to the kermit
CUCCA conditions" (Columbia University's terms for Kermit: it may be passed on, but not sold for profit).

It needs a second serial port, which VMH11 does not have yet. It expects a 6850 for its line at `$F7EA` (and the
console at `$F7E8`); these are `EQU`s at the top of `KERMIT.TXT`, its source.

| File | What it is | Bytes on the disk | MD5 |
|---|---|---|---|
| `KERMIT.CMD` | the program | 4,536 | `ca0bfa1485aa079ac9756d8176726995` |
| `KERMIT.TXT` | its source | 61,236 | `19d2b324a9e7067d1c18ee1f651c3c12` |
