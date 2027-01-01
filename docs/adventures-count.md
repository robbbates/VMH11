# Which stories can there be?

A count of the stories there are, for Zork's ROM.
It decides how much RAM the dynamic memory may have, how deep the stack must go, and how a long story lies on the card.

## What was counted

The IF Archive's stories, fetched on 2026-12-29 from `ifarchive.org`: the folder `games/zcode` and the folders in it,
the zip files there, and the competition folders `games/competition95` to `games/competition2026`. Every `.z3`, `.z4`,
`.z5`, `.z8`, `.zblorb` and `.zlb`, and the stories inside the zips of `games/zcode`. The zips of the competition
folders were not fetched, and the archive itself lists no folder whose name has a space in it (it answers
"421 Misdirected Request"): 182 such folders were left out. Every story the competition folders gave was already in
`games/zcode`, so they added nothing.

An issue of a story is counted once (its version, release, serial number, checksum and length). 881 stories.
The tool is `tools/zstories.py`; what was fetched is kept outside the repository.

## Dynamic memory

The word at `$0E` of the header: what has to be in RAM all at once.

| Version | Stories | to 16K | to 24K | to 32K | to 40K | to 48K | more | Biggest dynamic memory | Longest file |
|---|---|---|---|---|---|---|---|---|---|
| 3 | 15 | 15 | 0 | 0 | 0 | 0 | 0 | 14,570 | 125,952 |
| 4 | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 14,181 | 81,920 |
| 5 | 534 | 321 | 135 | 48 | 15 | 9 | 6 | 64,388 | 262,144 |
| 6 | 28 | 26 | 1 | 1 | 0 | 0 | 0 | 24,636 | 178,176 |
| 8 | 303 | 12 | 66 | 49 | 74 | 57 | 45 | 62,771 | 524,288 |

The same, as the share that would fit if the dynamic memory may have up to so many K (versions 5 and 8):

| Up to | 40K | 44K | 46K | 48K | 50K | 52K | 54K | 56K |
|---|---|---|---|---|---|---|---|---|
| Version 5, of 534 | 519 | 525 | 526 | 528 | 528 | 529 | 529 | 532 |
| Version 8, of 303 | 201 | 234 | 249 | 258 | 273 | 282 | 294 | 301 |

The most dynamic memory, version 5: `zedfunge` 64,388 and `ZEDIT` 61,376 (two tools, not games), `devours` 56,696,
`School` 56,408, `rogue` 55,453, `dumont` 51,536. Version 8: `adv550` 62,771, `Isolated` 59,365, `Advent_Crowther`
56,948, `invisible` 56,813.

What the RAM holds, for scale: from `$1200` to `$FDFF`, 60,416 bytes in version 3, for the dynamic memory and the slots
together. Zork I uses 11,776 of it for dynamic memory and has 95 slots. The ROM plays Zork I with 9 slots
(`test_zork.py small`), at 0.52 seconds a usual turn.

## File length

A file on the card has room for 128K.

| Version | Stories | to 128K | to 256K | to 384K | to 512K |
|---|---|---|---|---|---|
| 3 | 15 | 15 | 0 | 0 | 0 |
| 4 | 1 | 1 | 0 | 0 | 0 |
| 5 | 534 | 285 | 249 | 0 | 0 |
| 6 | 28 | 18 | 10 | 0 | 0 |
| 8 | 303 | 7 | 110 | 135 | 51 |

Nearly half the version 5 stories and all but 7 of the version 8 ones are longer than one file.

## The stack

`python3 tools/zstories.py stack FOLDER`: each story played on Frotz for some fifty ordinary commands (`look`,
the directions, `take all` and so on), counting the stack in words as Zork's ROM would, 2 for a call. 852 stories of
versions 3, 5 and 8 ran. Fifty commands show the usual depth, not the deepest: a whole game goes deeper.

| Version | to 128 words | to 256 | to 384 | to 512 | to 768 | Deepest |
|---|---|---|---|---|---|---|
| 3 | 10 | 5 | 0 | 0 | 0 | 164 |
| 5 | 162 | 250 | 50 | 52 | 20 | 674 |
| 8 | 23 | 49 | 79 | 96 | 56 | 721 |

The deepest are Inform 7 stories: `starlight.z8` 721 words 81 routines deep, `Wrenlaw` 707, `DragonFliesLike` 702.
The stack's two pages in RAM hold 256 words, and about half the version 5 stories and three in four of the version 8 ones need more. So the ROM copies the older words out, up to 1,024 in all.

The most words one routine has on the stack (its locals, what it pushes, and 2 for the call): 84 (`HouseOfDreamOfMoon`,
`TheGrandQuest`), 81, then 51 and less. So a stack that keeps only its newest 256 words near at hand, and the rest
further off, never has one routine split across the two.
