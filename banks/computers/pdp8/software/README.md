# OS/8, as it goes on the card

`os8.rk05.gz` is one RK05 disk: OS/8 with BASIC, FORTRAN IV and FORTRAN II, the assemblers PAL8, SABR, RALF and MACREL, `EDIT` and `TECO`. It goes on the PDP-8's drive 0:

    python3 tools/card.py add CARD.IMG OS8-0: banks/computers/pdp8/software/os8.rk05.gz

## The licence

OS/8 is DEC's, and DEC gave a licence: [`LICENSE.md`](LICENSE.md). Its second point says:

> Digital grants to Customer a worldwide, non-exclusive, royalty-free license under DIGITAL's INTELLECTUAL PROPERTY RIGHTS to reproduce, modify, use and distribute the SOFTWARE TECHNOLOGY solely for non-commercial uses.

"Software technology" is "the sources and binaries to the OS/8, an operating system that runs on PDP-8 computers". **So whoever passes this disk on may not sell it,** nor this repository with the disk in it. FORTRAN, BASIC, TECO and MACREL
are not named there. That they belong to OS/8 is our reading, and [the PiDP-8/I project](https://github.com/tangentsoft/pidp8i)'s, whose file this is.

The three `HELLO` files and `INIT.CM`, `INIT.TX` are ours, in [`programs/`](../programs).

## How it was made

From DEC's own sources, by the PiDP-8/I project's build, at its commit `761cafef7eaf827be5e47d7a6502e64213044455` of 11 December 2026. The project starts a small OS/8 on a PDP-8 in software, and that assembles the big one. Not as root:

```
git clone https://github.com/tangentsoft/pidp8i && cd pidp8i
pip install pexpect pyyaml
./configure --lowercase=upper --os8-focal69 --os8-music --disable-usb-automount
make
```

Then there are two disks in `bin/`. `ock-dist.rk05` is OS/8 as DEC gave it out, and this one is made of it:

    python3 tools/os8.py make bin/ock-dist.rk05

| `make` | |
|---|---|
| takes off what is not DEC's | `OCOMP.SV` and `OCOMP.HL`, by D. McGhie and J. Crapuchettes. `LCSYS.BI`, `UCSYS.BI`, `LCBAS.BI`, `UCBAS.BI` and the greeting, by the project |
| puts ours on | The five files above |
| wipes the free blocks | Files that had been deleted were still there to read |

The other, `ock.rk05`, has the project's many more programs too: FOCAL, games in BASIC, chess, Adventure, a C compiler. It is not here, for I found no words of their authors that let them be passed on. For yourself, put it in `VMH11-files\os8` for the page,
or on a card with the line at the top.
