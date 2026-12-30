# The UCSD p-System's volumes

What ROM bank 3 runs: the University of California at San Diego's operating system, editor, filer, linker and Pascal compiler,
version II.0 of 1979. [`docs/pascal.md`](../../../../docs/pascal.md) says how to use them.

**These files are not under the licence of the rest of this repository.** The University lets anybody use, copy, change and pass on
UCSD Pascal for **education, research and non-profit use only,** without a fee, as long as its notice goes with every copy.
The notice is [`LICENSE-UCSD.txt`](LICENSE-UCSD.txt). Who wants to sell something with it has to ask the University first.

| File | What it is | Where it came from |
|---|---|---|
| **`mended.vol`** | **The volume `SYSTEM:` for unit 4: the one to use.** `system.vol` with three files changed: [below](#what-is-mended) | made here |
| `system.vol` | The volume `SYSTEM:` as it was supplied. The system itself, the compiler, the editor, the filer, the linker, the library | [petermiller.dev/pmiller/ucsd-psystem-os/disk-image](https://petermiller.dev/pmiller/ucsd-psystem-os/disk-image/), a copy of Peter Miller's site |
| `utility.vol` | The volume `UTILITY:`, for unit 5. BASIC, a librarian, a calculator, a disassembler and others | the same |
| `compiler.vol` | The volume `PASCAL:`, for any unit from 9 up. The compiler's source in 16 files, and `SYSTEM.COMPILER`, what that source gives when the system compiles it itself. See [below](#the-compiler-and-several-files) | the source: the archive below, folder `compiler`. The compiled one: made here |
| `REALS.CODE` | The library that a program which prints or reads reals is linked with. See [below](#reals-and-the-linker) | the source: the archive below, `pascalio/unit.text`. Compiled here |
| `test/` | Eleven programs for `tools/test_pascal.py` | written for this repository, and under its licence |
| `LICENSE-UCSD.txt` | The University's terms, for all that its people wrote before June 1979 | [`ucsd-psystem-os-1.3.tar.gz`](https://petermiller.dev/pmiller/ucsd-psystem-os/), `LICENSE-UCSD` |
| `LICENSE-MILLER.txt` | Peter Miller's terms, for what he and others mended and added since | the same, `LICENSE` |

`system.vol` and `utility.vol` are as they came, to the byte. Peter Miller built them from the University's own source with his own
compiler, `ucsd-psystem-xc`.

```
7a952e018c5c355425cfbfffc0edc8ee121eabe6becf7e731b22eb84585d0cda  mended.vol
b22568c21d71845f5627786f61e5cf3d48b69122a5090c4f58fec11c09a7b806  system.vol
5e98da03abb9134bc6fc28b03bd5df49ce6a4ef058bbb0a3c9e0a6f29b37a447  utility.vol
c477f36f18c02dc85110d46c076050148ef035136100b15b191a366bd7b53756  compiler.vol
a14c7c5bdd28d7e9dedb56154d6cc89286c0a0fefcca2a16ff4daa8665b1e780  REALS.CODE
```

`python3 tools/card.py add CARD.IMG 4: banks/languages/pascal/psystem/mended.vol` puts one on a card: see [`docs/sd-card.md`](../../../../docs/sd-card.md).

## What is mended

`mended.vol` is `system.vol` with three files changed. It is what goes on a card, and what the simulator page has. [`tools/build_psystem.py`](../../../../tools/build_psystem.py) makes it out of the other files here, and `tools/test_pascal.py` checks that it does, to the byte.
**`system.vol` is still as it came.** To use that one, name it in the card command in place of `mended.vol`.

| File | What was wrong with the supplied one | What is on `mended.vol` |
|---|---|---|
| `SYSTEM.COMPILER` | [A program with two or more files](#the-compiler-and-several-files) is compiled wrongly, or the compiler never ends | The one from `compiler.vol` |
| `SYSTEM.PASCAL` | [`R(un` does not see that a program has to be linked](#reals-and-the-linker) | The same, with twelve bytes changed |
| `SYSTEM.LIBRARY` | The linker turns it down | `REALS.CODE`, without its empty segment 0 |

### The compiler, and several files

**With two or more file variables in one program or procedure, the supplied compiler loses some of them or never ends.** One file
is well, and so is a program with none.

Why: in Pascal, `WITH NXT^ DO ...` looks at `NXT` once, at the start. The University's compiler does that. Peter Miller's
`ucsd-psystem-xc`, which made this copy of the compiler, looks at `NXT` again each time. One place in the compiler changes `NXT`
inside such a statement: where it makes its list of the files that have to be opened and closed. There this copy reads and writes
through a NIL pointer. The source is right. Only this translation of it is not. On Peter Miller's own p-machine for today's computers
the same program stops with "NIL pointer reference".

The cure needs no change to any source: let the system compile its compiler, let the result do it again, and once more. The third
one makes itself again, to the byte, so nothing of the faulty one is left in it. That one is `SYSTEM.COMPILER` on `compiler.vol`, and on `mended.vol`.

(`VSTAMP.INC.TEXT` on `compiler.vol`, three lines with the version's name, is what the archive's own build would have written. The other 15 are the
archive's, as they are.)

### Reals, and the linker

In 1979 a program that prints a real, `WRITELN(X)`, was linked by itself when it was run: the system saw a mark in the compiled file, called the linker, and that took
`FWRITEREAL` out of `SYSTEM.LIBRARY`. On the supplied volume three things stand in the way:

1. **The system looks for the mark in the wrong place.** It was built for files with room for 32 segments in their first block, and its own compiler writes the 1979 kind, with 16. So it finds a 0, "is linked", for every program.
2. **The linker turns the library down:** `bad seg kind`. `TURTLEGR` and `TRANSCEN` in it are units of a later kind.
3. **`PASCALIO` in it is a plain `UNIT`,** and the linker only takes `FWRITEREAL` from a `SEPARATE UNIT`.

**The library.** `REALS.CODE` is the archive's `pascalio/unit.text`, with that one word `SEPARATE` before it, compiled by the p-System itself. The other three units of the supplied library are not on `mended.vol`: they are 6502 code, which can't run here.

**The system.** The change is in one procedure, `ASSOCIATE`, which looks at a code file before it is run. Its record for the file's first block is made to be what it is with 16 segments: 512 bytes and not 736, with the marks at byte 192 and not 384. That is twelve bytes, and
`tools/build_psystem.py` has each with the line of the source that it belongs to. Seven of them make `R` link. The other five are the record's sizes, and they matter: when `ASSOCIATE` finds a mark that it does not know, it clears the marks and **writes the record back to the program's file.**
With the old sizes that would spoil the first half K of the program's code.

On the supplied volume such a program can be linked by hand. Put `REALS.CODE` on unit 5, make the text the workfile, and press `C`. Then `L`, Enter, `#5:REALS` and Enter, Enter, Enter, `*SYSTEM.WRK.CODE` and Enter, and `R`.
