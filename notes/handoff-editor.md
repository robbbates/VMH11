# Handoff: the text editor

The prompt is stage-editor.md. The branch is `claude/confident-edison-ju3n2b`, and its pull request goes into `main`. How to use it, how it works, the sizes and the speed are in [`docs/editor.md`](../docs/editor.md).

## Where it stands

| Step | | |
|---|---|---|
| 1 | Type, move, scroll | **Done** |
| 2 | Open, save, the list, and all that must never happen | **Done** |
| 3 | Find, cut and put in, take back, brackets | **Done** |
| 4 | Size and speed | **Done:** 9,158 bytes of 16,384 |

**On the branch:** `banks/workshop/editor/edit.asm`, `.bin`, `.lst`; `tools/edit_bench.c` and `tools/test_editor.py`; `docs/editor.md`; part 18 of `tools/test_page.js`. Small changes in shared files:

- `banks/shared/sd.asm`: `CALL POLL` before every byte, only with `--set SDKEYS`. The other ROMs come out the same to the byte.
- `simulator/template.html`: the kind `edit`, with Home, End, PgUp, PgDn and Delete, and its keys on a phone. And one repair that is for all ROMs: held upright, a long line of help lay over the buttons.
- `tools/places.py`, `tools/build_roms.sh`, `tools/build_simulator.py`, and lines in `README.md`, `banks/README.md`, `docs/wiring.md`, `docs/building.md`, `kicad/README.md`.

## How to run it

```
python3 tools/test_editor.py                          every part
python3 tools/test_editor.py keys --keys 100000 --seed 7
python3 tools/test_editor.py times
NODE_PATH=$(npm root -g) node tools/test_page.js --edit
```

## Choices made, that Robb may want otherwise

| Choice | Why | Instead |
|---|---|---|
| After a RESET an unsaved text is simply there, with a message | A question would only stand in the way | Ask Y or N |
| Ctrl-T, Ctrl-B, Ctrl-A, Ctrl-L: top, bottom, save as, draw anew | The prompt had no key for them, and 50K needs the first two | Leave them out |
| Backspace and `$7F` both delete to the left. Delete is `ESC [ 3~` | So Picoterm sends them | |
| Names become capitals as they are typed | The file manager and the languages' own habits | As typed |
| 4K for what is cut, 4K for Ctrl-Z, 50,176 bytes for the text | A cut of 4K is about 100 lines. More than that is refused, and nothing is lost | 2K and 2K: 54,272 for the text |
| A save goes to a new place on the card, and then the old file goes | The card can be pulled out at any moment | |

## Found on the way

**Zork's ROM uses `ESC [ 2 ; 24 r`** (`M_INIT` and `SETREG` in `zork.asm`), so that its status line stays while the rest scrolls. Picoterm (commit `affa16a`, 20 January 2024) has no such command. So on the real terminal Zork's status line may scroll away with the text. This was read in Picoterm's source, and not tried. It belongs to Zork, and nothing was changed there.

## Not tested

A real board, a real card, a real keyboard, Picoterm itself.
