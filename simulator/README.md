# The simulator

**On Windows, double-click `start.cmd`.** It opens the page, `index.html`, with your own files in it. On anything else, open `index.html` in a browser. It is one file, needs no network, and nothing has to be installed.

## Your own files

`start.cmd` looks in a folder called **`VMH11-files`, beside this repository's folder and not in it.** So nothing in there can go to GitHub by accident. The first time, it makes the folder:

```
your folder\
    VMH11\                this repository
    VMH11-files\
        flex\             .DSK disks, or single files
        unix\             the PDP-11's disks: tape1.bin.gz, and so on
        os8\              the PDP-8's disks: .RK05
        b8script\  basic\  lisp\  prolog\  forth\  pascal\  cpm\  apple1\  kim1\  pet\  zork\  chip8\  zx81\  riscv\  smalltalk\  elf\
```

1. Put files in the folder of the ROM that they are for. A `.zip` can go in as it is, and more folders inside are fine.
2. Start the page with `start.cmd`. It reads the folder afresh each time.
3. Choose the ROM bank. The files are at the end of its list of programs, under **My files**.

A file that is in none of those folders goes by its ending: `.B8S`, `.BAS`, `.LSP`, `.ST`, `.FTH`, `.PAS`, `.COM`, `.DSK`, `.RK`, `.Z5`, `.PTP`, `.CH8`, `.P`, `.ST2` and so on. What the page has already is left out, and so are read-me files.

| In | Picking a file |
|---|---|
| [B8Script](https://github.com/robbbates/B8Script), BASIC, Lisp, Prolog | Loads it |
| Smalltalk | Puts it on the card, and reads it |
| Forth | Puts it on the card, and types `INCLUDE` and its name |
| FLEX | Puts a `.DSK` on drive 1, or on the drive that is picked by the card. Any other file goes on to that disk |
| PDP-11 | **The disks go on drives 0 to 3 by themselves,** in the order of their names, so `tape1` is the one that it starts from. Picking one puts it on drive 0, or on the drive that is picked by the card. Unpacked or as `.gz` |
| PDP-8 | The same with its drives 0 and 1. A disk of yours is on drive 0 in place of the page's OS/8. Name the folder: a `.RK05` that is in none is taken for the PDP-11's |
| CP/M | Puts it on drive A:, or on the drive that is picked by the card. [A folder can be a drive](#folders-that-are-cpms-drives), and then its files are there from the start |
| Pascal | Puts it on unit 9. A `.VOL` becomes unit 11 |
| Zork's ROM | Puts the story on the card, and starts it |
| Apple 1 | Puts it on the card |
| KIM-1 | Puts a paper tape, `.PTP`, on the card, and says its number |
| PET | Puts a program, `.PRG`, on the card, and types `LOAD` and `RUN`. A PET's own ROMs, [under their names](../docs/pet.md#commodores-own-roms), go on the card too |
| CP/M-65 | Puts it on CP/M-65's drive. The folder is `cpm65`, and its files are there from the start. A `.COM` for the other CP/M is refused |
| ZX81 | Puts the program, `.P`, on the card, and starts it. Your own copies of what nobody lets us pass on, such as *3D Monster Maze*, go here |
| CHIP-8 | Puts the game, `.CH8`, on the card, and starts it |
| COSMAC ELF | Puts a program, `.ELF`, or a game for the Studio II, `.ST2`, on the card, and starts it. A disk's image goes on Elf/OS's drive |

**Your files are never changed.** What the machine writes on a disk is kept in the browser, for the next time. If you change the `.DSK` itself, or take it out of the folder, what the machine had written on it is gone. Format puts the page's own disk back, or for the PDP-11 yours as it is in the folder: **Unix is not in the page.** [`docs/unix.md`](../docs/unix.md) says where to get it.

## Real BBSs, and your own Linux machine

[The terminal](../docs/terminal.md), ROM bank 29, has a small BBS and a pretend Linux machine in the page. **For real ones start the page with `start.cmd`, and leave its window open:** a browser can't open such a connection, so the window does it. Close it when you are done.

- **It listens on your own PC only,** and only to a page that knows a word it makes up at each start. Another web page that you have open can't use it.
- It reaches what your PC reaches: BBSs, and a Raspberry Pi in your house.
- `start.cmd -NoRelay` opens the page without it.

## Folders that are CP/M's drives

**A folder in `cpm` that is called as a drive is, `A` to `P`, is on that drive from the start.** With a number after it, 0 to 15, it is that user area of the drive.

```
VMH11-files\
    cpm\
        E\  WS33.ZIP      WordStar is on E:
        F\                SuperCalc's files, unpacked or not
        E3\               area 3 of E:  (E: and USER 3)
```

- **Zips are unpacked,** and folders inside don't matter. A long name is cut to 8 letters and 3.
- **What a program changes on the drive stays:** set WordStar up with its `WINSTALL` once. New files stay too, and one that you erased stays away.
- **Your folder is only read.** The changes are in the browser, with the rest of the card.
- **A file that you change in the folder** goes on the drive again, in place of what is there. One that you add is added. If you take the folder away, its files go, and what you made on the drive stays.
- **To start afresh:** pick the drive by the card, and press Format. It has your folder's files again, and none of the changes.

## Where the card is

**There is no file.** The card as it comes is in `index.html`, and your browser keeps what was changed on it: some 5 million characters at the most. `start.cmd` only writes `files.js`, out of your folder. So:

| To | |
|---|---|
| Start one drive or folder afresh | Pick it by the card, and press Format |
| Start the whole card afresh | Pick "The whole card", and press Format |
| Keep a copy | "Save the image" |

Clearing the browser's data takes the changes away, and another browser has a card of its own.

## How it is made

`index.html` is made by `tools/build_simulator.py` from `template.html` and `machine.js`: change those. `start.ps1` does `start.cmd`'s work, and says how. `tools/test_page.js` tries the page in a browser.
