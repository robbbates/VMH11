# The stories

Zork I, II and III, as story files for the Z-machine in Zork's ROM: [`docs/zork.md`](../../../../docs/zork.md).
They go on the SD card as they are, as ordinary files, where [B8Script](https://github.com/robbbates/B8Script) and BASIC keep theirs too:

```
python3 tools/card.py make CARD.IMG banks/games/zork/stories
```

## Where they came from

Infocom's source for the three games is on GitHub, in the `historicalsource` repositories.
In November 2025 Microsoft, which owns it now, put a `LICENSE` file at the top of each:
the MIT licence, "Copyright (c) 2025 Microsoft". Its text is [`LICENSE.txt`](LICENSE.txt)
here, and it is the same file in all three.

Each repository holds the game's source, in ZIL, and beside it the story file that Infocom's
own compiler made from it: `COMPILED/zork1.z3`, and the same bytes again as `zork1.zip`.
**The story files here are those files, taken ready made and not changed by a byte.**
Compiling the source again would need a compiler that Infocom did not leave behind, or
ZILF, which is someone else's and makes a file that is not the one Infocom shipped.

| File here | From | At commit | Release, serial | Bytes | Checksum |
|---|---|---|---|---|---|
| `ZORK1.Z3` | [`historicalsource/zork1`](https://github.com/historicalsource/zork1), `COMPILED/zork1.z3` | `97b7b3d68c075dd9af7da499c3e9690ada3471fd` | 119, 880429 | 86,838 | `$BF44` |
| `ZORK2.Z3` | [`historicalsource/zork2`](https://github.com/historicalsource/zork2), `COMPILED/zork2.z3` | `3da9661098809788a99cef00f00c865c6c204f96` | 63, 860811 | 92,524 | `$4492` |
| `ZORK3.Z3` | [`historicalsource/zork3`](https://github.com/historicalsource/zork3), `COMPILED/zork3.z3` | `3ec9ed412b5f3cafe65d83c727d07db1fe4a86a8` | 25, 860811 | 87,984 | `$F645` |

The checksum is the one in each file's own header, and it is what the bytes add up to: the
story's `$verify` says "The disk is correct."

**Why the licence covers a story file.** The MIT licence is given for "this software and
associated documentation files", and the file that says so stands at the top of a repository
whose contents are the game: its source, and the story file made from that source, side by
side. A story file is that software in the form that runs. That is a reading of the licence,
not a ruling, and nothing in the three repositories says otherwise.

**No other Infocom story is here, and none should be added.** Only these three were released
this way. Zork's ROM plays Infocom's other stories of version 3 and 5 too, but they are still somebody's property.

## What else is in this folder

| | |
|---|---|
| [`moves/`](moves) | For each game, a list of moves that wins it: 350 points of 350, 400 of 400, and 7 of 7. They are for `tools/test_zork.py`, which plays each game on the ROM and on Frotz and holds the two texts together. They work only with the random numbers that the tests give both, and they give every puzzle away |
| [`test/TEST.INF`](test/TEST.INF), `TEST.Z3` | A story of our own that does every instruction of version 3, in Inform 6 and as built. It is part of this project, and under this project's terms |
| [`test/czech/`](test/czech) | CZECH 0.8, the Z-machine's own test story, by Amir Karger: its source, its README with its licence, the text it should print in each version (`czech.out3`, `.out5`, `.out8`), and `czech.z3`, `.z5` and `.z8`, built from that source with Inform 6 (`inform -v3 -e`, and `-v5`, `-v8`). It came from [ifarchive.org](https://ifarchive.org/if-archive/infocom/interpreters/tools/czech_0_8.zip), and its licence lets it be passed on as long as the licence stays with it: "The copyright holder hereby grants the rights of usage, distribution and modification of this software to everyone and for any purpose, as long as this license and the copyright notice above are preserved and not modified." |
| [`test/ALPHA.INF`](test/ALPHA.INF), `ALPHA.Z5` | A story of our own, version 5, with its own alphabets and words typed in them. It is part of this project, and under this project's terms |
| [`test/praxix/`](test/praxix) | Praxix, a test story for version 5 by Andrew Plotkin and Dannii Willis: its source and the story, as they come. Its source says "Public domain, but please share your changes so we can improve the tests" |

## Stories the tests fetch

These are played by `tools/test_zork.py` but are not kept here, because their licences do not plainly let them be
passed on. Each is fetched from the IF Archive the first time, into `banks/games/zork/stories/ext/` (which git leaves out), and checked
by its SHA-256 before it is used.

| Story | From the IF Archive | What the tests do with it |
|---|---|---|
| TerpEtude, by Andrew Plotkin (version 5) | `infocom/interpreters/tools/etude.tar.Z` | Tests 1, 2, 5 to 9 and 13 held to Frotz. Its notes ask that it be passed on only with its source |
| The Dreamhold, by Andrew Plotkin (version 8, release 5) | `games/zcode/dreamhold.z8` | Saved and restored over the power off, UNDO, the card pulled out, parts missing or cut short; and the whole game |
| The Dreamhold's walkthrough | `solutions/Dreamhold.zip` | Its standard walkthrough, 438 moves. Its README says "All of the files in this archive are Public Domain, except the *.log files" |
