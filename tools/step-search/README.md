# The search for the steps' numbers

Each step of the machine has a number from 0 to 63, and the number decides how many products CTL and SEQ need. This program looks for numbers that fit. What it does, and why, is explained in [the walkthrough](../../docs/walkthrough.md#where-the-steps-came-from).

`table.py` writes [`gal/steps.txt`](../../gal/steps.txt) as C, and `search.c` takes it from there. The first argument is where the search starts, and the second is how many swaps it tries: these five million take about three minutes.

```
mkdir /tmp/search
python3 tools/step-search/table.py > /tmp/search/table.h
cc -O3 -march=native -I/tmp/search -o /tmp/search/search tools/step-search/search.c -lm
/tmp/search/search today
/tmp/search/search 1 5000000 norule codes wb=1.5 /tmp/search/numbers.txt
```

- It starts with the numbers of today, swaps two, and counts the products of every output. A swap that makes it better is kept. One that makes it worse is sometimes kept too, less and less often.
- These cost extra: an output with more products than its pin has room for, a change of step in which `/RD` could flicker, a number that breaks one of the rules at the top of `steps.txt`, and a little for each change of step in which `/RD` may go up and down twice.
- **`codes` lets instructions change places too.** Which code an instruction has decides how many products SEQ needs at a FETCH, as a step's number does. Blocks of eight change with blocks of eight, rows of registers with rows, and single codes with single ones. Some stay: the top of `search.c` says which.
- **Try many starts.** Of ten, one or two find numbers that fit. `from=FILE` goes on from numbers that an earlier run found, more carefully. A chain of those, each from the best so far (`wb=3 mv=1 t0=1.5`), found the numbers in use: they fit with nothing to spare, and `/RD` goes up and down twice in 3 changes of step.
- SEQ is full. One instruction more, and it is not sure that there are numbers for it.
