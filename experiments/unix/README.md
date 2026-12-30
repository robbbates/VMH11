# Could it run Unix? The trials

For [`notes/unix-study.md`](../../notes/unix-study.md), 29 December 2026. Two things were run, and both can be run again.

**Nothing of Unix is in this folder.** MINI-UNIX's disk comes from the Unix Heritage Society, and the study's first question is whether it may be passed on. What is here: our own programs, and two files of counts.

| File | |
|---|---|
| [`pdp11-trial.asm`](pdp11-trial.asm) | 16 PDP-11 instructions in VMH11's own code: 864 bytes. Not a ROM bank |
| [`trial.py`](trial.py) | Assembles it, runs a PDP-11 program on it in `tools/model.c`, holds every register against a PDP-11 written in Python, and prints the steps of each instruction |
| [`simh-counters.py`](simh-counters.py) | Puts counters into SIMH's PDP-11: every instruction word, the disk's transfers, each touch of a device register |
| [`session-eis.ini`](session-eis.ini), [`session-1105.ini`](session-1105.ini) | One session on MINI-UNIX, for SIMH: boot, log in, `ls`, `ls -l /bin`, `ed`, `cc hello.c`, `a.out`, `date`, `cat`, `sleep 10`. The first is on a PDP-11 that can multiply and divide, as the ROM would be. The second is on a PDP-11/05, which cannot |
| [`counts/`](counts) | What the two sessions gave, as the counters wrote it |
| [`mix.py`](mix.py) | What a run is made of: instructions by name and by way of addressing, device registers |
| [`cost.py`](cost.py) | The same run with each instruction given its steps on VMH11: the average |
| [`times.py`](times.py) | Each job in seconds, and how even each way of counting time would be |
| [`where.py`](where.py) | Which of the system's routines the instructions were in. It needs the system's own file from the disk |

## The trial ROM

```
python3 experiments/unix/trial.py
```

from the repository's root. It needs nothing but the repository and a C compiler, and takes a second.

```
instruction                  steps   times
BEQ not taken                   19   4
BLOS not taken                  24   3
BLOS taken, forward             32   2
BNE not taken                   25   1
BNE taken, forward              32   4
BR taken, back                  23   4
BR taken, forward               23   4
CLRB (R)+                       52   10
CMP #n,R                        68   5
DEC R                           49   5
JSR PC,a                       101   5
MOV (R)+,(R)+                128 to 138   5
MOV (SP)+,R                     83   5
MOV -(R),R                      90   5
MOV R,-(R)                   110 to 126   5
MOV R,-(SP)                     86   5
MOV R,R                         63   13
MOV X(R),R                     124   5
RTS PC                          52   5
95 instructions in 6401 steps: 67.4 each
every register, SP, PC, the last answer and C are as the PDP-11 in Python has them
```

Where a count has two numbers, the higher is for the time a pointer's low byte came round and its page had to move.

**What the trial is not.** It has these forms and no others: any other instruction stops it. It does not work V out, does not look at the top 8K, and has no traps, interrupts or devices. Its tables are put into RAM by `trial.py`, where a ROM would make them at reset.

## MINI-UNIX in SIMH

```
git clone https://github.com/open-simh/simh
python3 simh-counters.py simh
make -C simh pdp11 TESTS=0
curl -O https://www.tuhs.org/Archive/Distributions/USDL/Mini-Unix/tape1.bin.gz
gunzip tape1.bin.gz
cp tape1.bin bin.rk
VMH_HIST=eis.txt VMH_PC=pc.txt simh/BIN/pdp11 session-eis.ini
cp tape1.bin bin.rk
VMH_HIST=1105.txt simh/BIN/pdp11 session-1105.ini
```

Each takes under a minute. SIMH was at its commit `87eb7d5e`. Its clock follows the PC's, so two runs differ by some thousands of instructions in the jobs that wait.

Then, with the files kept here or with new ones:

```
python3 mix.py counts/session-eis.txt.gz 4 5 7 9          ls, ls -l, ed and cc together
python3 cost.py counts/session-eis.txt.gz 4 5 7 9         75.2 steps an instruction
python3 times.py counts/session-eis.txt.gz counts/session-1105.txt.gz
tar -xzf tape1.tar.gz ./rkmx                              (from the same folder of the archive)
python3 where.py pc.txt rkmx 4                            ls, by the system's routines
```

`mix.py`'s first lines say which phase is which job.

## What came out

Over `ls`, `ls -l /bin`, `ed` and `cc hello.c`: 5,178,203 instructions.

| | |
|---|---|
| With two operands | 49.9% |
| Branches | 24.2% |
| With one operand | 16.0% |
| JSR and RTS | 7.7% |
| Words in an instruction | 1.38 |
| Operands in memory, for each instruction | 0.56 |
| In the system, not in the program | 82% |
| Jumps taken | 24.9%, and 15.2% go backwards |
| PC runs on over a page | Once in 159 instructions |
| Steps on VMH11 | 75.2 for each: 98,000 instructions a second |

| Job | Instructions | On a PDP-11/05 | Blocks | Seconds on VMH11 |
|---|---|---|---|---|
| To `login:` | 1,888,950 | 2,867,188 | 453 | 28.0 |
| `ls` | 220,990 | 400,978 | 87 | 4.4 |
| `ls -l /bin` | 1,763,163 | 8,623,919 | 111 | 23.4 |
| `ed`, 100 lines | 1,192,894 | 2,682,592 | 132 | 16.6 |
| `cc hello.c` | 2,001,156 | 5,618,154 | 875 | 44.6 |

**`cost.py` is half measured.** 61.6% of the instructions are of forms that the trial ROM has, and those have its measured steps. The other 38.4% are counted from the trial's pieces, and never ran. The numbers at the top of `cost.py` say what each piece is taken to be.

## What was not run

- LSX. Its disks and a page that says how are at `https://www.tuhs.org/Archive/Distributions/USDL/LSX/`.
- The source and manual disks, `tape2.bin` and `tape3.bin`.
- DEC's handbooks for the times of a real PDP-11/05 and LSI-11: `bitsavers.org` turned the request away.
