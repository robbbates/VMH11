# Handoff: the Unix study

The stage stage-unix-study.md, 29 December 2026, on the branch `claude/eloquent-bell-xcj4f4`. **It is done.** Pull request 57, into `main`.

## What it handed back

| | |
|---|---|
| [`unix-study.md`](unix-study.md) | The answer, and the six questions with their numbers |
| stage-pdp11.md | The prompt for building it, in four steps, with what Robb decided at its top |
| [`experiments/unix/`](../experiments/unix/README.md) | The trial ROM and its test, SIMH's counters, the session, the counts, and the scripts that read them |

Nothing else in the repository was changed. No ROM, no tool, no document of the hardware session's.

## The answer in one line

Yes: MINI-UNIX from the archive's own disk, on the 11 chips as they are, at about the speed of the PDP-11/10 it was written for.

## What was measured, and what was not

- **Measured:** MINI-UNIX in SIMH, with counters, on a PDP-11/05 and on one with multiply and divide. 16 instructions of a PDP-11 in this machine's code, in `tools/model.c`.
- **Counted from those:** 75 steps for an average instruction, the seconds of each job, the ROM's 10,700 bytes, each way of counting time.
- **Remembered, not read:** the times of a real PDP-11/10, an LSI-11 and an RK05.
- **Not run:** LSX. A whole PDP-11. Anything on a board.

## Websites

- Robb allowed `www.tuhs.org`, `minnie.tuhs.org` and `gunkies.org` for this stage. They are in his Default environment now.
- **`bitsavers.org` is allowed but answers a program with 403.** DEC's handbooks for the PDP-11/05 and the LSI-11 are there. If their instruction times are wanted, Robb fetches them by hand:
  - `http://bitsavers.org/pdf/dec/pdp11/1105/DEC-11-H05AA-A-D_1105um.pdf`
  - `http://www.bitsavers.org/pdf/dec/pdp11/1103/EK-LSI11-TM-002.pdf`
- `archive.org` answers, but its files come from other hosts that are not allowed.
- GitHub gave SIMH (`open-simh/simh`), Version 6's source (`dspinellis/unix-history-repo`, branch `Research-V6-Snapshot-Development`) and a port of LSX with a cross compiler (`sergev/bkunix`).

## What a later session should know

- **`cost.py` is the weakest number.** 38% of the instructions are of forms that never ran. If the PDP-11 is built, its first measured session replaces the 75.
- **The 5 millionths of a second for a PDP-11/10's average instruction is a guess.** The study's "about as fast as" stands on it. The count of instructions on each machine is measured.
- **The weight 3.5 for a call,** in the clock's count, was fitted to 14 jobs of one session.
- **SIMH's clock follows the PC's,** so a session's counts differ a little from run to run. The files in `experiments/unix/counts/` are the ones the study's numbers are from.
- `sergev/bkunix` has LSX's source as it came off the floppies in its first commit, `49ce64e`, and a C compiler for a PC that makes PDP-11 code. It was not built here. It is the way to a system of our own without SIMH.
- MINI-UNIX's source is on its own system disk, in `/usr/sys`: `tape1.tar.gz` has it as files.

## Robb's answers

He took what the study recommends, all four, on 29 December 2026. They are at the top of stage-pdp11.md.
