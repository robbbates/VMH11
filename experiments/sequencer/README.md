# The search for the steps' numbers

Each step of the machine has a number from 0 to 63, and the number decides how many products CTL and SEQ need. This program looks for numbers that fit. What it does, and why, is explained in [the walkthrough](../../docs/walkthrough.md#where-the-steps-came-from).

The numbers in [`gal/steps.txt`](../../gal/steps.txt) came out of a search like this one. Which run it was is not written down, so running the program gives other numbers that fit, and not the same ones. The first argument is where it starts, and the second is how many swaps it tries: these take two minutes.

```
cc -O2 -o /tmp/search experiments/sequencer/search2.c -lm
/tmp/search 21 300000 /tmp/map.json
```

- It starts with random numbers, swaps two, and counts the products of every output. A swap that makes it better is kept. One that makes it worse is sometimes kept too, less and less often.
- Two things cost extra: an output with more products than its pin has room for, and a change of step in which `/RD` could flicker.
- Its names for the steps are older and shorter than those in `steps.txt`: `lmhN` is `rom_marh`.

For new steps there is a later search in [`../interrupts/search.c`](../interrupts/README.md), which starts from the numbers of today and moves as few as it can.
