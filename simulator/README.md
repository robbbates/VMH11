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
        b8script\  basic\  lisp\  prolog\  forth\  pascal\  cpm\  apple1\  kim1\  zork\  chip8\
```

1. Put files in the folder of the ROM that they are for. A `.zip` can go in as it is, and more folders inside are fine.
2. Start the page with `start.cmd`. It reads the folder afresh each time.
3. Choose the ROM bank. The files are at the end of its list of programs, under **My files**.

A file that is in none of those folders goes by its ending: `.B8S`, `.BAS`, `.LSP`, `.FTH`, `.PAS`, `.COM`, `.DSK`, `.RK`, `.Z5`, `.PTP`, `.CH8` and so on. What the page has already is left out, and so are read-me files.

| In | Picking a file |
|---|---|
| [B8Script](https://github.com/robbbates/B8Script), BASIC, Lisp, Prolog | Loads it |
| Forth | Puts it on the card, and types `INCLUDE` and its name |
| FLEX | Puts a `.DSK` on drive 1, or on the drive that is picked by the card. Any other file goes on to that disk |
| PDP-11 | **The disks go on drives 0 to 3 by themselves,** in the order of their names, so `tape1` is the one that it starts from. Picking one puts it on drive 0, or on the drive that is picked by the card. Unpacked or as `.gz` |
| PDP-8 | The same with its drives 0 and 1. A disk of yours is on drive 0 in place of the page's OS/8. Name the folder: a `.RK05` that is in none is taken for the PDP-11's |
| CP/M | Puts it on drive A:, or on the drive that is picked by the card |
| Pascal | Puts it on unit 9. A `.VOL` becomes unit 11 |
| Zork's ROM | Puts the story on the card, and starts it |
| Apple 1 | Puts it on the card |
| KIM-1 | Puts a paper tape, `.PTP`, on the card, and says its number |
| CHIP-8 | Puts the game, `.CH8`, on the card, and starts it |

**Your files are never changed.** What the machine writes on a disk is kept in the browser, for the next time. If you change the `.DSK` itself, or take it out of the folder, what the machine had written on it is gone. Format puts the page's own disk back, or for the PDP-11 yours as it is in the folder: **Unix is not in the page.** [`docs/unix.md`](../docs/unix.md) says where to get it.

## How it is made

`index.html` is made by `tools/build_simulator.py` from `template.html` and `machine.js`: change those. `start.ps1` does `start.cmd`'s work, and says how. `tools/test_page.js` tries the page in a browser.
