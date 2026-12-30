# Roadmap

What is planned for VMH11. It can go in any order. What is finished is in the [readme](../README.md) and in [`docs/`](../docs).

## Now

| | What | Where it stands |
|---|---|---|
| 1 | **The board** | **On hold** until Robb has bought the SD card and USB serial modules: see below |

**The panel** is an extra, and will change: Robb has ideas for it. The interface, the GAL and the ROM code for keys and digits are done and tested in the simulator: [`docs/panel.md`](../docs/panel.md). Its board waits with the other.

**The official board is a plain rectangle.** The Serpac 17S is only the box that Robb has. So the parts and tracks stay inside the outline that fits his, and the same routing then gets a rectangle for everybody else.

**His own, when the modules are here,** and what the box allows:

- **The ROM bank toggles go on the panel board** under the sloped lid, with one connector to the main board in place of five headers. A sixth toggle there chooses who types, the PC or the Picoterm: both drive the UART's one receive line, and only one may. (Recommended. Robb has not said yes or no to the sixth.)
- **Power, the SD card, USB serial, VGA and the keyboard come out of the back.** The flat part of the back wall starts 12.4 mm above the main board and is 35 mm high. The panel board leaves the lower 23 mm of it. The box's middle post is right behind the wall, so there are two openings of about 68 mm.
- **So nothing sits on the board's back edge.** J1 becomes a 2-pin header for a jack in the wall. J2 and J3 stand back from the edge by the length of their modules, which lie flat on socket headers, about 11 mm up.
- **Still to measure:** each module from its pins to its connector's face, its width, and its pins' order. The length and width of the Picoterm board.
- After that: Robb routes it, and adds a ground hole beside U4 for a scope's clip. Before it is ordered: KiCad's own checks, and the board against the schematic.

**More than 255 files on a card.** Asked for by Robb on 30 December 2026, and to be decided. The page's card has 182 already. The proposal: a folder of 255 for each kind of file, in place of one list for all. A file's number stays one byte. The next byte of the sector's number, which is always 0 now, says which folder: 8 and up, from 256 MB on, is free behind the PDP-8's disks. No real card exists yet, so now is the time.

## Small, and can be done now

- **Zork's status line on a Picoterm.** Zork keeps its top line in place with `ESC [ 2 ; 24 r`, "let only lines 2 to 24 scroll". Picoterm's source has no such command, so there the line would scroll away. Read, not tried. The editor scrolls with commands that both terminals know (a row out, a row in), and Zork could do the same: [the editor's list](../docs/editor.md#it-only-says-what-both-terminals-know).

## Later: software for everything

Robb wants a good collection for each language, system and processor here. Where a program goes depends on what its owner says:

| | Where |
|---|---|
| It may be passed on | The repository and the card, with the words quoted |
| Its owner offers it to everybody, but not for us to pass on | Not here. A list with each address, and a script for Robb's PC that fetches them from there and puts them in the right folder of `VMH11-files` |
| Nobody has said anything, or no | An address, and what to do with the file |

What is known already: [CP/M](cpm-picks.md), [6809](6809-picks.md), [adventures](adventures-count.md), [MINI-UNIX](unix-study.md), [RT-11](../docs/unix.md), [the PDP-8](pdp8-study.md). To look at: micro-PROLOG and APL/Z for CP/M, the p-System's user group, BASIC listings, Lisp.

## When a real board runs

| What | |
|---|---|
| **Everything on paper about time** is measured | [What to measure](hardware-study-3.md#10-what-only-a-real-board-can-tell), and [the power-up guide](../docs/power-up.md) |
| **`LMP` that runs on** into the instruction after it: 1.6% to 4.5% fewer steps | Only fuses and ROMs change: [option 2 of the study](hardware-study-3.md#option-2-lmp-that-runs-on) |
| **A faster clock,** 9.216 MHz | It wants a fast RAM on an adapter, 7.5 ns GALs for U5 and U6, and a terminal at 144,000 baud. No ROM changes |

## On hold

- **OS-9 on the 6809:** NitrOS-9, Level 1. Multitasking in 64K. It needs [the interrupt step](../experiments/interrupts/README.md), interrupts in the 6809's ROM, a [timer card](interrupts.md), and an answer to whether its files may be passed on. All but the card can be done in the simulator.
- **MP/M** on the 8080 or the Z80: several CP/M programs at once. It needs the timer too.
- **Little expansion cards** for the inside of the box: serial, timer, sound, and what else comes to mind. [The idea so far](cards.md), with a way to fit the terminal beside them.

## Ideas, not decided

7 ROM banks are free: 7, 15, 20 to 23, and 27. Kept: 15 for a trainer.

**What earns a ROM bank** is what a program on the card can't do: run at the machine's own speed, or be another computer with software of its own.

- **More trainers on the same panel,** beside [the KIM-1](../docs/kim1.md): a Micro-Professor (Z80), an Intel SDK-85 (8085), one of them in ROM bank 15, a DSKY with verbs and nouns, and a COSMAC ELF, whose 1802 would be a small new core. [What each needs](../docs/panel.md#the-trainers).
- **Lights on the panel,** in three steps. LEDs on the wires that are there: no chip, a resistor each. A knob that slows the machine down until the eye can follow, with the UART on its own fast clock: one small chip on the panel, and it has to be worked out. And 16 lamps that a program lights: they come with the panel's TM1638.
- **A language designed for this machine.** Robb's BOOP could be one. On the shelf until it calls him again.
- **A dungeon crawler** in the manner of Rogue, in this machine's own code: new levels every time, on a text screen. Next in line.
- **A PDP-8's lamps.** It was the machine of lamps and switches: AC, PC and the rest on the panel's digits, now that [the PDP-8](../docs/pdp8.md) is there. In octal, four digits a word.

## The shelves

The top two toggles choose a shelf, and the other three what is on it.

| +16 | +8 | Shelf | ROM banks |
|---|---|---|---|
| off | off | Languages | 0 B8Script, 1 BASIC, 2 the BASIC with decimals, 3 UCSD Pascal, 4 Lisp, 5 Forth, 6 Prolog |
| off | on | Computers | 8 CP/M on an 8080, 9 CP/M on a Z80, 10 FLEX on a 6809, 11 the Apple 1, 12 the KIM-1, 13 a PDP-8 for OS/8, 14 a PDP-11 for Unix |
| on | off | Games | 16 Zork and the adventures, 17 CHIP-8, 18 chess, 19 Reversi |
| on | on | Workshop | 24 the file manager, 25 the benchmarks, 26 the text editor, 28 the test ROM, 29 to 31 the free runs |

The first free run is in ROM bank 31, so that a new board starts with every toggle on.
