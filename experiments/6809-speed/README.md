# Where the 6809's time goes: LIFE.B8S

Asked by Robb on 29 December 2026: [B8Script](https://github.com/robbbates/B8Script)'s LIFE is painfully slow under FLEX. Rough scripts, kept as a record. Run from the repository's top folder, with a clone of B8Script beside it.

| | |
|---|---|
| `python3 experiments/6809-speed/cards.py` | Cards for the three processors with LIFE and every build of B8Script on them, in `/tmp` |
| `node experiments/6809-speed/life.js KEY` | One run in the simulator page's own machine: the seconds a generation takes. The keys are at the script's end |
| `python3 experiments/6809-speed/shares.py FILE` | A `MODEL_PROFILE` of `tools/m6809_bench.c`, sorted into flags, postbytes and so on, by the source's macros and sections |
| [`core-layouts.md`](core-layouts.md) | Four ways to lay the 6809's core out, counted on paper, and which was chosen |

## Seconds for a generation of LIFE

| B8Script's build | 8080 | Z80 | 6809 | 6809, before its core was laid out anew |
|---|---|---|---|---|
| Base, checked: what `B8S` runs | 7.0 | 7.7 | **8.4** | 10.4 |
| Fast, checked: `B8SF` | 5.0 | 5.6 | **7.2** | 8.5 |
| Fast, unchecked: `B8SUF` | 1.8 | 2.1 | **2.7** | 3.5 |

B8Script in this machine's own code, ROM bank 0, takes 0.30. A real 6809 at 1 MHz would take 5.5 with the base build.

## Where the 6809 ROM's steps go, in LIFE with the base build

44 steps for an instruction of the 6809, which takes the real one 4 cycles. It was 55.

| | % of the steps | Before |
|---|---|---|
| Going to the next instruction | 21 | 16 |
| Making the flags after a sum or a load | 13 | 12 |
| Going to a postbyte's place, and on to the instruction | 11 | 10, counted low |
| Working out the postbyte's address | 10 | under "the rest" |
| Getting ready to store through a pointer | 4 | 4 |
| All the rest: the instructions themselves, pushes, branches | 41 | 58 |

A share that is higher than before is of fewer steps: the way to the next instruction is 9 or 11 steps as it was, and
everything around it is shorter. A quarter of LIFE's instructions have a postbyte, and those take 40% of the steps, as
they did.

The 6809 is still the slowest of the three for B8Script, and the reason is in the first two rows of
[`core-layouts.md`](core-layouts.md): its instructions take fewer cycles than the 8080's for the same work, and each
one costs this machine 9 to 11 steps to leave and, with a postbyte, 20 to decode.
