# Handoff: the KIM-1

The prompt is stage-kim1.md. The branch is `claude/sleepy-babbage-e5baow`, and its pull request goes into `main`. How to use it, how it works and how fast it is are in [`docs/kim1.md`](../docs/kim1.md).

## Where it stands

| Step | |
|---|---|
| The 65C02 in `banks/shared/`, and ROM bank 11 the same to the byte | **Done** |
| Digits, keys, timers, ST and SST | **Done** |
| The monitor, the card in place of the tape, the teletype | **Done** |
| No panel: the terminal is the panel | **Done** |
| Eight games | **Done** |
| Microsoft BASIC | **Done** |
| The simulator page | **Done** |

ROM bank 12 has 4,864 bytes free. The monitor has 525 of its 2,048 left, in small pieces.

## Where things are

| | |
|---|---|
| `banks/shared/65c02.asm`, `65c02-calls.asm` | The processor, and the ROM's calls for the card and the terminal. Two ROMs take them in |
| `banks/computers/kim1/kim1.asm`, `stores.asm` | What a KIM-1 had around it |
| `banks/computers/kim1/software/` | The monitor, the games, BASIC, and [whose they are](../banks/computers/kim1/software/README.md) |
| `tools/build_kim1.py` | Makes those, and a card |
| `tools/kim1.py`, `tools/kim1_bench.c` | Fingers and eyes for the tests. `Kim(panel=False)` is the terminal |
| `tools/model.c`, `simulator/machine.js` | The TM1638, twice. `tools/test_simulator.py kim1` holds the one against the other |

## Choices made, that Robb may want otherwise

| Choice | Why | Instead |
|---|---|---|
| Time is counted at jumps backwards and `JMP` | 0.5% of a program, and everything else needs it | [The other ways, with their costs](../docs/kim1.md#time) |
| One timer, not two | No program of the book uses both at once | A second one: some 300 bytes, and a little at every tick |
| The number of a file is the start of its name | A KIM-1's number, and still a name that one can read | A list of names and numbers in a file |
| The files are paper tapes, in text | Programs on the internet are that already, and the terminal can take one in | Bytes: half as long, and quicker to load |
| `S` waits until the program is out of the monitor | You see your own code | At once, as the real one did: most of the time in `SCANDS` |
| The vectors, and `$F1`, are set at power on | A beginner's program runs, and stops, with nothing typed first | As junk, as they were |
| Reset always brings the digits back | A program may have left a teletype | Stay a teletype |
| `STA ($00),Y` to a port is not caught | No program of the book does it. A store to a port by its address, or with an index, is caught | Send it to `STOIOS` too: some 20 bytes, and nothing for other stores. ROM bank 11 has to stay the same |

## Found on the way

- **The KIM-1's own table of digits has bit 7 on** in every one. On the panel that is the point, so all points would have been lit. `LIGHT` takes it off. The tests had hidden it by taking it off too: the page showed it.
- Microsoft's source leaves out one store, `TXTTAB`, for a BASIC that is not in ROM.
- `docs/panel.md`: nothing in it was wrong or in the way.

## For the next trainer

`panel.asm` is as it was, but for where it may lie. The pieces that a Micro-Professor or an SDK-85 can use again are in `kim1.asm`: `EVENT`, `LIGHT` and `TURN` for digits that are lit in turn, and `DRAW` and `TURNK` for the terminal as a panel. They were not moved to `banks/shared/`, for with one user nobody knows what is common.

## Not tested

A real board, a real panel, a real card, a real KIM-1 beside it, any other terminal. Of the book's programs, only the eight were played.

## For the hardware session

`docs/panel.md`, the table of trainers: the KIM-1 is there now, in [`docs/kim1.md`](../docs/kim1.md). `docs/benchmarks.md`: 0.54 to 0.73 of 1 MHz. `notes/roadmap.md`: the stage is done.
