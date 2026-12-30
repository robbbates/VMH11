# A PDP-8: what was tried

For [`notes/pdp8-study.md`](../../notes/pdp8-study.md), 29 December 2026.

| File | |
|---|---|
| [`pdp8.c`](pdp8.c) | **A PDP-8 in plain C, with counters.** The basic instructions, a PDP-8/I's extended arithmetic, 1 to 8 fields, interrupts, the console and an RK8E disk. OS/8 runs on it. It types a session by itself and counts each instruction |
| [`session.txt`](session.txt) | What it typed: 15 jobs, from `DIR` to Adventure |
| [`counts.txt`](counts.txt) | What came out |
| [`pdp8-trial.asm`](pdp8-trial.asm) | The PDP-8's memory instructions and a few others in VMH11's own code: 735 bytes. Not a ROM bank |
| [`trial.py`](trial.py) | Runs a small PDP-8 program on it in `tools/model.c`, holds every instruction's way, AC, L, PC and DF against a PDP-8 written in Python, and prints the steps |
| [`cost.py`](cost.py) | The session with each instruction given its steps: how fast it would be |

```
python3 experiments/pdp8/trial.py
python3 experiments/pdp8/cost.py experiments/pdp8/counts.txt
```

## The disk

It is built from DEC's own sources by [the PiDP-8/I project](https://github.com/tangentsoft/pidp8i), in some five minutes, and not as root:

```
git clone https://github.com/tangentsoft/pidp8i && cd pidp8i
pip install pexpect pyyaml
./configure --lowercase=upper --os8-focal69 --os8-music --disable-usb-automount
make
cc -O2 -o pdp8 ../VMH11/experiments/pdp8/pdp8.c
cp bin/ock.rk05 my.rk05
./pdp8 -e -m 8 -h counts.txt ../VMH11/experiments/pdp8/session.txt my.rk05
```

| In `bin/` | |
|---|---|
| `ock-dist.rk05` | OS/8 as DEC sold it, with its languages. As far as I can see it has nothing by anyone else but the words it greets with |
| `ock.rk05` | The same, and all the programs that the project adds: FOCAL, the BASIC games, chess, Adventure, a C compiler, music. The session needs this one |

`-m 7` leaves the last field out. Then the session stops at Adventure, which wants it.
