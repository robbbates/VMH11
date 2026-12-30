# The Forth 2012 test suite

These files are not ours. They are from <https://github.com/gerryjackson/forth2012-test-suite>, as it was on 5 September 2026 (`4c87e56`), and nothing in them is changed.

| Files | By | What they say about passing them on |
|---|---|---|
| `tester.fr`, `core.fr` | John Hayes, 1995 | "(C) 1995 JOHNS HOPKINS UNIVERSITY / APPLIED PHYSICS LABORATORY MAY BE DISTRIBUTED FREELY AS LONG AS THIS COPYRIGHT NOTICE REMAINS." |
| `blocktest.fth` | Steve Palmer, 2015 | "is in the public domain - it can be distributed and/or modified in any way but please retain this notice." |
| The others | Gerry Jackson, 2006 to 2015 | The same words |

**Four files say nothing about it, so they are not here:** `prelimtest.fth`, `utilities.fth`, `required-helper1.fth` and `required-helper2.fth`. `tools/test_forth.py` fetches them from the address above into `build/` the first time.

Left out: the parts for word sets that ROM bank 5 does not have (locals, memory allocation, floating point), and `ttester.fs`.

`python3 tools/test_forth.py suite` puts them all on a card and runs them.
