# The search for the steps' numbers

Each step of the machine has a number from 0 to 63, and the number decides how many products CTL and SEQ need. This program looks for numbers that fit. What it does, and why, is explained in [the walkthrough](../../docs/walkthrough.md#where-the-steps-came-from).

`table.py` writes [`gal/steps.txt`](../../gal/steps.txt) as C, and `search.c` takes it from there. The first argument is where the search starts, and the second is how many swaps it tries: these take a little over two minutes.

```
mkdir /tmp/search
python3 tools/step-search/table.py > /tmp/search/table.h
cc -O2 -I/tmp/search -o /tmp/search/search tools/step-search/search.c -lm
/tmp/search/search today
/tmp/search/search 1 500000 norule /tmp/search/numbers.txt
```

- It starts with the numbers of today, swaps two, and counts the products of every output. A swap that makes it better is kept. One that makes it worse is sometimes kept too, less and less often.
- Three things cost extra: an output with more products than its pin has room for, a change of step in which `/RD` could flicker, and a number that breaks one of the rules at the top of `steps.txt`.
- The numbers in the machine came out of just that run, but it began with the numbers of the machine before `LMPD`. So started again from today's it goes another way, and finds others.
- `S1` has 14 products of 14, and `S5` 12 of 12. One instruction more, and every step may need a new number again.
