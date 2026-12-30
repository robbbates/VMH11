# Handoff: Forth

The prompt is stage-forth.md. The branch is `claude/exciting-cerf-6lbavi`, and its pull request goes into `main`. **The stage is done.** How it works is in [`docs/forth.md`](../docs/forth.md), and what bites is in [`maintaining.md`](maintaining.md#forth).

| Step | | |
|---|---|---|
| 1 | The inner loop, the dictionary, the core words | Done |
| 2 | The other words, errors, the card, blocks, save and load | Done. All ten parts of the Forth 2012 suite that belong to our word sets pass |
| 3 | The programs, the page, the manual | Done. Twelve programs: four by others, with their words, and eight of ours |
| 4 | Speed | Done, up to the 2% that the prompt names. What was left alone and why: [the table](../docs/forth.md#what-made-it-quicker-and-what-did-not) |

15,524 bytes, 860 free. (15,908 and 476 now: below.)

## Decided since

**An empty stack is noticed at once** (30 December 2026). Every word looks before it takes: [what it costs](../docs/forth.md#every-word-looks-before-it-takes). The switch `CHECKED` is gone, and so are the looks in calls, loops and the words that store. The numbers on this page are from before.

## For the hardware session

`docs/benchmarks.md` was left alone. For its table of the sieve in higher languages, with the source it names already (BYTE, September 1981 and January 1983):

| | There | VMH11 |
|---|---|---|
| Forth | a 6502 265 s, an Apple II 190 s, a Z80 76 to 112 s, an 8088 at 5 MHz 55 s, a 6809 at 2 MHz 45 s, a 68000 at 8 MHz 27 s | **12.5 s** |

It is `INCLUDE SIEVE.FTH`, 8,190 flags, ten times round. BYTE's Forth version has 8,190 where the others have 8,191.

## How to run it

```
python3 tools/forth_rows.py                                                    kernel.fs -> words.asm. First, always
python3 tools/asm.py banks/languages/forth/forth.asm --set SDKEYS              the ROM
python3 tools/test_forth.py                                                    everything, on the model: a minute
python3 tools/harness_forth.py '1 2 + .' 'WORDS'                               type lines at it, and see
python3 experiments/forth/words.py 'DUP DROP'                                  how many steps
```

## Choices made

- **An execution token** is the address of a word's row, and for a basic word its one byte. No row is below 256.
- **One cell of the stack is in registers.** Measured: none and two are both slower over the common words.
- **Division rounds down,** as in Forth-83 and gforth: `-7 2 /` is -4.
- **Two words in three are written in Forth,** in `kernel.fs`, and `tools/forth_rows.py` compiles them on the PC.
- **The stack is looked at.** Without that, 38 of 126 mistakes that empty it stopped the machine.

## Not done

- What was [not tested](../docs/forth.md#what-was-not-tested): a real board above all.
