# The PET's own files

What ROM bank 11 needs to be a Commodore PET. How to use it, and how it works: [`docs/pet.md`](../../../../../docs/pet.md). `tools/build_pet.py files` makes everything in `files/` except `PETFALL.PRG`, which it only copies.

| File | What it is | Whose | Licence |
|---|---|---|---|
| `system.asm`, `files/PET.SYS` | What the ROM loads to be a PET: the picture on the terminal, the keys, and the card as a disk drive | Ours | This project's |
| `kernal.asm` | The PET's kernal and its editor, written new | Ours | This project's |
| `files/PETOURS.ROM` | A PET's 16K of ROM: Microsoft BASIC 1.1, and our kernal behind it | Microsoft's, with our changes, and ours | MIT for BASIC: [the Apple 1's `basic/LICENSE`](../apple1/basic/LICENSE). It has to go along with it |
| `programs/LIFE.ASM`, `files/LIFE.PRG` | Conway's Life, in machine code | Robb Bates's, from his B8SIC | This project's |
| `programs/CATCH.BAS`, `files/CATCH.PRG` | Stars fall, and a basket catches them | The same | This project's |
| `programs/` `MAZE`, `CLOCK`, `SIGNS`, `POKER`, and in `files/` | A maze in one line, the PET's clock, all of its signs, and poker with real cards | Ours | This project's |
| `petfall/`, `files/PETFALL.PRG` | petfall: a ship that falls down a pit | Copyright 2020 Rafael Ostertag | BSD, 2 clauses: [`petfall/LICENSE`](petfall/LICENSE). It has to go along with it |

Required Notice: Copyright 2026 Robb Bates (https://github.com/robbbates)

Copy those in `files/` to a card, or make a card's image with everything on it:

```
python3 tools/build_pet.py card CARD.IMG
```

## Nothing here is Commodore's

- BASIC comes from the source that Microsoft gave out, `m6502.asm`, which the Apple 1 has: [where it came from](../apple1/README.md#how-the-bytes-of-basic-were-made). It knows the PET: `REALIO=3`. `BASIC` in `tools/build_pet.py` is all that we changed.
- The kernal and the editor were written from what programs can see of a PET: the addresses that they call, the cells that they read, and the table of its keyboard. No ROM of Commodore's was opened for it, and no listing of one.
- Whoever has the ROMs of a PET can put them on a card, and then it runs with those: [`docs/pet.md`](../../../../../docs/pet.md). They don't belong in this repository.

## petfall

From <https://github.com/RafaelOstertag/petfall>, commit `00dc33b02d3bdabd31287645076b5b6c3ff68f1d`. Nothing in it is changed. Its licence, which goes with every copy, also of the built program:

> Redistribution and use in source and binary forms, with or without modification, are permitted provided that the following conditions are met:

and they are that the copyright notice, the conditions and the disclaimer come along. They are in [`petfall/LICENSE`](petfall/LICENSE), and in the simulator's page beside the game.

`PETFALL.PRG` was built with cc65 2.18, in `petfall/`: `cl65 -t pet -O -o PETFALL.PRG src/*.c`. cc65's own library, of which some is in it, is under the zlib licence, which asks for nothing in a built program.
