# Handoff: CHIP-8

The prompt is stage-chip8.md. The branch is `claude/gracious-wright-voqxw6`, and its pull request goes into `main`. How to play, and how it works, are in [`docs/chip8.md`](../docs/chip8.md).

## Where it stands

| Step | |
|---|---|
| The 35 instructions, six quirks, the time, the bell | **Done** |
| The dots, in three sets of characters | **Done** |
| Keys: the panel, two at once, and the keyboard | **Done** |
| The list, the card, five games in the ROM | **Done** |
| The 50 games of the archive | **Done** |
| The simulator page | **Done** |

## Sizes

ROM bank 17 has 14,472 bytes, and 1,912 are free. The five games in it are 6,631 of those, so the CHIP-8 itself, with its texts and the list, is under 8K.

## Time left over

In the busiest game that runs at its full speed, Piper, 22% of its busiest frame is left, and 84% of a usual one. Snek leaves 20% and 38%. **Two games ask for more than there is:** Danm8ku gets about 854 of the 1,000 instructions that it wants in a frame, and 1D Cellular Automata about 969. A frame is 0 to 3% longer than 1/60 second.

## Where things are

| | |
|---|---|
| `banks/games/chip8/chip8.asm` | The ROM |
| `banks/games/chip8/software/` | The 50 games, `CHIP8.TXT`, which is the list, and [whose they are](../banks/games/chip8/software/README.md) |
| `tools/build_chip8.py` | A card with them. `check` holds them against a clone of the archive |
| `tools/ref_chip8.py` | The second CHIP-8, in Python |
| `tools/chip8.py`, `tools/chip8_bench.c`, `tools/test_chip8.py` | Fingers, eyes and a terminal for the tests, and the tests |
| `simulator/template.html` | `BLOCKS` draws the half blocks. The part named CHIP-8 has the keys and the list |

## Where the prompt and the facts differ

- **The archive's speeds are instructions in a frame, not in a second.** So the 50 want 420 to 60,000 in a second, and not 400 to 1,000. Most want 420 to 1,800. That is why the core had to be quicker than the prompt thought.
- **A Picoterm does not show CP437 as it comes.** Its graphics font is NuPetSCII, where the halves have other numbers. So there are three sets, and Tab goes through them.
- **`PNKEY` gives one key, and that is not enough** for Outlaw and Space Racer. The ROM reads the panel's four bytes itself. `panel.asm` is as it was.

## Choices made, that Robb may want otherwise

| Choice | Why | Instead |
|---|---|---|
| CP437 when it is switched on | The simulator and a PC have it | NuPetSCII, for a Picoterm out of the box: the order of the rows at `LOOKS`, and the four bytes that `LOOK` begins with |
| All 50 on the card and on the page | They are 73K, and free to pass on. The page grew by 171K, to 2.2 MB | Leave out the ten title pictures of the Octojam and the like |
| The five in the ROM | They fit together, are of five kinds, and need one key at a time. **Nobody has played them** | Cave Explorer, first on the list, is 3,299 bytes: it needs the place of two or three of these |
| A typed key is down for 8 frames, or 36 in games with `H` | [The rule, and what each number costs](../docs/chip8.md#the-keys) | Two numbers in `TYPED`, or an `H` more or less in `CHIP8.TXT` |
| A file without a line gets the quirks of 1977 | Old games want those | `M_PLAIN` in the ROM |
| Games that are not on the list are after it | The list is by hand, the most fun first | By name |

## Found on the way

- `mato8` has no speed in the archive, and its readme says 900 a second: so 15 in a frame.
- Two games have letters by Demian Wright, under CC BY 3.0 and not CC0. He is named in `TERMS.txt` and on the page.
- `tools/test_page.js` took it for given that the newest file is the last on the card. With CHIP-8's games there it is not.

## Not tested

A real board, a panel, a card, a Picoterm. **Nobody has played:** the games ran beside the second CHIP-8 with random keys. The lines about keys were written from the games' sources.

## For the hardware session

- `docs/benchmarks.md`: about 51,000 CHIP-8 instructions a second in Danm8ku, and most games leave nine tenths of the time.
- `docs/panel.md`: games hold two keys at once, which is what the diodes at the keys are for. The table of who uses the panel can name ROM bank 17.
- `docs/power-up.md` and `docs/hardware.md`: nothing.
