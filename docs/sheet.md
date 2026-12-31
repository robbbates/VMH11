# SHEET: a spreadsheet, in ROM bank 27

For a budget, a list of parts, a list of words. It opens CSV files from the SD card, and works as Google Sheets does: `=SUM(B2:B9)*1.0825`. Set the ROM bank switches to 27 (+16, +8, +2 and +1 on, +4 off) and press reset. A list of files comes: choose one with the arrows, and press Enter.

**Half of it comes from the card:** `SHEET.SYS`, in folder `TXT`. The simulator's card has it. For a card of your own it is in [`banks/workshop/sheet/files`](../banks/workshop/sheet/files). Without it the spreadsheet says so, and waits until you have put a card in that has it. It belongs to the ROM: if you burn a new one, copy the new file too.

**Try it:** open `BUDGET.CSV`, go to a number under "Spent", type another one, `$512.00`, and press Enter. The sums change.

**Before you go back and forth with Google, know this:**

- **What Google downloads has only the results.** The formulas are gone from it. So a sheet with formulas lives here, and copies of it go to Google.
- **The other way it all goes along.** Copy the file to your PC, and in Google Sheets choose File, Import, Upload. Leave "Convert text to numbers, dates, and formulas" on, and the formulas live there too.
- **Google does not know [functions of your own](#functions-of-your-own).** A cell that uses one is an error there.

## The menus

**Press Esc.** They are [the same in all our programs](keys.md): type the letter of a menu, and then the letter of a line, or go with the arrows and press Enter. Esc again closes them.

| File | Edit | Search | Table |
|---|---|---|---|
| New sheet | Undo `^Z` | Find `^F` | Insert a row |
| Open `^O` | Redo `^Y` | Go to cell `^G` | Delete the row |
| Save `^S` | Cut `^X` | Only rows with ... | Insert a column |
| Save as `^A` | Copy `^C` | Top `^T` | Delete the column |
| FUNCTION.TXT again | Paste `^V` | Bottom `^B` | Sort A to Z |
| | Mark `^K` | | Sort Z to A |
| | Erase (Delete) | | Heading stays in sight |

- **Insert, delete:** a row goes in above this one, a column to the left. All formulas go on looking at the same cells.
- **Sort** goes by the column that you are in. Whole rows move. With a block marked: only its rows.
- **Heading stays in sight:** row 1 does, and is not sorted. Again: no more.
- **Only rows with ...** shows only the rows with that word in them. With nothing typed: all of them again.

## Keys

| Key | |
|---|---|
| Arrows, Home, End, PgUp, PgDn | Move. Home is column A, and End the last cell of this row that holds something |
| **Ctrl-T**, **Ctrl-B** | To the top, to the last row |
| Any letter or digit | Begins a new content for the cell. An arrow, Enter or Tab ends it |
| **Enter** | On a cell: change what is in it. The arrows move in it then, and Enter ends it. Esc leaves it as it was |
| **Tab** | The next cell. Enter after that goes down, and back to the column where you began |
| Backspace, Delete | Clear the cell, or the block |
| **Esc** | The menus. And out of a question, or out of the list |
| **Ctrl-K** | Mark: from here to where you go now is a block. Esc twice: no block |
| **Ctrl-C**, **Ctrl-X**, **Ctrl-V** | Copy, cut, paste |
| **Ctrl-Z**, **Ctrl-Y** | Undo and redo, [many steps](#undo-and-redo) |
| **Ctrl-F** | Find what is shown in a cell. Capitals or not is the same. Ctrl-F and Enter finds the next one |
| **Ctrl-S**, **Ctrl-A**, **Ctrl-O** | Save, save under another name, open another |
| **Ctrl-G** | Go to a cell: `C120` |
| Ctrl-L | Draw the screen anew |

**`/` and a letter is a short way to what has no key,** when you are not typing into a cell: `/I` `/D` `/+` `/-` `/S` `/Z` `/H` as in the menu Table, `/O` only rows with ..., `/N` a new sheet, `/E` erase, `/F` read `FUNCTION.TXT` again, and `/G` is Ctrl-G.

**To fill a column with a formula:** write it once, and Ctrl-C. Go down one, Ctrl-K, go to the last row, Ctrl-V. `B2` becomes `B3`, `B4` and so on, and `$B$2` stays.

- **On the simulator page** Ctrl-V is your browser's. Alt-V puts a block in.
- To begin a cell with `/`, press Enter first.
- **RESET loses nothing.** A sheet that was not saved is there again, and the bottom line says so. If RESET came in the middle of a change, it is there as it was before that. Undo has nothing to take back then. Another ROM bank uses the same RAM, so save before you go to one, and switching off loses it, of course.

### Undo and redo

Ctrl-Z takes back one change after the other, and Ctrl-Y does them again. As soon as you change something else, there is nothing more to do again.

It remembers the last 128 rows that were changed: 128 words typed, or two pastes into 64 rows each. **A change of more than 128 rows at once can be taken back only if it was the last one,** and nothing before it can: the whole sheet sorted, or a column taken out of a long list.

## What a cell can hold

26 columns, 999 rows. A cell holds up to 230 letters.

| Typed | Is |
|---|---|
| `12`, `-3.5`, `1,000`, `.5` | A number. It keeps the look that it was typed with |
| `$12.50`, `-$5.00`, `8.25%` | Money, percent |
| `12/31/2026`, `1/5/26`, `01/05/2026`, `2026-12-31` | A date: month, day, year, or as banks write it, the year first. It is shown as 12/31/2026. A date and 30 is 30 days later, and a date less another is how many days |
| `TRUE`, `FALSE` | |
| `=...` | A formula |
| All else | A text |

**Numbers have 13 or 14 digits, in decimals and not in binary.** So 0.10 + 0.20 is 0.30, and sums of money are right to the cent, up to some hundred billion dollars. What is not whole, like a third, a sine or a logarithm, is right to 11 digits or more.

**A formula looks like what it adds up:** money makes money, with commas and cents, and a date and a number make a date. If you want another look, `TEXT` makes one: `=TEXT(C2/C11,"0.0%")`. **`&` takes the bare number:** `="Due "&B5` gives `Due 46387`, and `="Due "&TEXT(B5,"m/d/yyyy")` gives `Due 12/31/2026`. A column is as wide as what is in it, a text up to 30 letters, and a long text runs over the empty cells beside it.

## Functions

`+ - * / ^` (`2^3^2` is `2^(3^2)`), `&` to join texts, `= <> < > <= >=`, `%` behind a number. Capitals or not is the same. A function takes up to 20 arguments, and a block is one.

| In the ROM | |
|---|---|
| `SUM` `AVERAGE` `MIN` `MAX` `COUNT` `COUNTA` | Of cells, blocks and numbers. `A:A` is the whole column |
| `SUMIF(block, what, sums)` `COUNTIF(block, what)` | What: `"noun"`, `5`, `">=100"`, `"<>x"`. `""` finds the empty cells, and `"<>x"` finds them too. `"n*"` is all that begins with an n, and `?` any one letter. `~*` is the star itself |
| `IF` `AND` `OR` `NOT` `IFERROR` | |
| `VLOOKUP(what, block, column, FALSE)` | FALSE finds just that, in a list in any order, and knows `*` and `?` too. Without it the list has to be sorted |
| `MATCH(what, block, 0)` `INDEX(block, row, column)` | The same with 0 |
| `ROUND(x, places)` `INT` `ABS` `SQRT` `EXP` `LN` `SIN` `ATAN` | |
| `LEN` `MID` `FIND` `UPPER` `LOWER` `VALUE` | |
| `TRIM(text)` | No blanks around it, and one where there are more |
| `SUBSTITUTE(text, old, new)` | `=SUBSTITUTE(A1,"-","")` takes out each `-`. With a 2 behind it, only the second one |
| `TEXT(x, look)` | Of the look only `$` `,` `%` `/` count, and how many places are behind the point |
| `DATE(year, month, day)` `YEAR` `MONTH` `DAY` | Month 13 is next January, and day 0 the last of the month before |

| As formulas in `FUNCTION.TXT` | |
|---|---|
| `MOD` `TRUNC` `POWER` `LOG` `LOG10` | `LOG(x, base)` |
| `PI()` `RADIANS` `DEGREES` `COS` `TAN` `ASIN` `ACOS` | |
| `LEFT` `RIGHT` `CONCAT` `SEARCH` `ISNUMBER` | Give `LEFT` and `RIGHT` both arguments. In Google's the second may be missing |
| `WEEKDAY` `EOMONTH` | 1 is Sunday |
| `PMT(rate, months, loan)` `FV` `PV` | What you pay is below 0, as in Google's. For a loan of $20,000 at 6% for 5 years: `=PMT(6%/12,60,20000)` |

| An error | |
|---|---|
| `#DIV/0!` | A division by 0 |
| `#NAME?` | There is no such function. Is `FUNCTION.TXT` on the card, in folder `TXT`? |
| `#VALUE!` | A text where a number belongs |
| `#N/A` | `VLOOKUP` or `MATCH` did not find it |
| `#NUM!` | The number is too large, or there is none, like the root of -1 |
| `#REF!` | The cell was deleted, or **the formula goes round in a circle:** it needs its own result |
| `#ERROR!` | It cannot be read: a bracket is missing, or the like |

### Where it differs from Google Sheets

| | Here | In Google Sheets |
|---|---|---|
| `007` typed, or in a file | Stays as it is, for it may be a part's number | 7 |
| `(5.00)`, `$-5`, `1e3`, `1/2`, `5-Jan-2026` typed | A text | A number, or a date |
| `2/30/2026` typed | 3/2/2026 | A text |
| `=COUNTIF(A1,5)`, one cell and no block | `#N/A` | Counts it |
| `=COUNTIF(A1:A9,"<>")`, where a formula gave `""` | Does not count it | Counts it |
| `=TRUE=1` | TRUE | FALSE |

### Functions of your own

`FUNCTION.TXT` is a text in folder `TXT` of the card. Change it with [the text editor](editor.md), one line for each function, and a remark behind a `;`:

```
MARKUP(COST,PERCENT) = COST*(1+PERCENT/100)     ; what to ask for it
```

Then `=MARKUP(B2,30)` works in every sheet. It is read when the power comes on, and at "FUNCTION.TXT again" in the menu File. One function may use another. One that uses itself gives `#ERROR!`. The ROM's own cannot be replaced. There is room for some 10 such lines more than the file has now. What does not fit is left out, from the end. Take out what you do not use, and there is more. Without the file the sheet works, and those functions give `#NAME?`.

## Three sheets to begin with

They are on the simulator's card, and in [`banks/workshop/sheet/files`](../banks/workshop/sheet/files) for your own, with `FUNCTION.TXT`.

| | |
|---|---|
| `BUDGET.CSV` | A month: planned, spent, what is left, and when the savings are there. The numbers are made up |
| `PARTS.CSV` | The parts of a VMH11. Fill in what each one costs in column E. Then `Esc S O` and `socket`: only the sockets |
| `WORDS.CSV` | A small invented language. Type a word in B2, and its meaning stands beside it, in B3 the other way round. `COUNTIF` counts the nouns. **To sort the words and not the lines above them:** go to A8, Ctrl-K, Ctrl-B, `Esc T S` |

## Files

CSV, in folder `TXT`. The list shows only names that end in `.CSV`, and that ending is put on by itself.

- **A cell that begins with `=` is saved as the formula.** A cell with a comma, a quote or a line's end is put in quotes. That is what Google writes and reads.
- **There is no place in CSV for the width of a column,** or for how many places a sum shall show. So these are worked out when the file is opened, by the rules above.
- A letter that is not a plain one, `é`, stays in the file as it was. The screen shows a `?` for each of its bytes.
- **A file that is too big is refused, with its size.** It is never cut off. A row beyond 999 or a column beyond Z is too big as well.
- Saving works as [in the editor](editor.md#saving): the new file is there, whole, before the old one goes.

## How much fits, and how fast

44,032 bytes are for the cells. A text takes its letters and 2 bytes, a number 4 to 11, a formula its letters and 13, and each row 3 more. **999 rows of four words with 8 letters fit, with room for some 60 more.** On the fast model, so by the count of its steps at 7.3728 MHz. No board has done it yet:

| | |
|---|---|
| **After Enter, until all sums are right: 100 formulas** | **0.2 s** |
| **998 formulas, one in each row, and their sum** | **1.8 s** |
| An arrow | 0.06 s |
| `BUDGET.CSV` opened | 0.5 s |
| In a list of 999 rows: a word changed, or a word looked up with `VLOOKUP` | 0.1 s, 0.3 s |
| The same list: find, only the rows with a word | 1.2 s, 1.8 s |
| The same list sorted, and one of 100 rows | 10 s, 0.5 s |
| The same list, a column taken out while RAM is nearly full | 15 s |

A key does not wait for the sums. If you type on, they are worked out when you stop. `SQRT`, and `^` with a power that is not whole, take 0.2 seconds each: a hundred roots are 20 seconds.

## How it works

[`sheet.asm`](../banks/workshop/sheet/sheet.asm) begins with it, and each file beside it says its own part. These are the ideas.

### A row is never changed where it stands

RAM has the rows one behind the other, in the order in which they were written. A table of 999 places says where each row is. If a cell changes, its row is written once more, behind all the others, and the table points at the new one. The old one still stands where it was:

```
table        rows
 1 ----->    Rent|1250          (written first)
 2 --.       Food|486
      '->    Food|512           (row 2 as it is now)
```

- **To take back a change is to put the old places back into the table.** A list says for each row that changed where it was: 4 bytes. After a sort of a long list it is the whole old table, 2,000 bytes.
- **To copy a block is to keep a copy of the table.** No cell is copied until it is put in.
- **To sort is to move places in the table,** and not the rows.

When RAM is full, the rows that no table points at any more are dropped, and the others pushed together.

**So a RESET does no harm either.** In front of each row stands a sum of its bytes. After a RESET they are added up again. If all are right, and the tables point only at whole rows, the sheet is still there. Junk is not taken for one, nor what another ROM left.

### A formula stays a text

What you type is what is kept, shown, saved and worked out, letter by letter, each time. Others turn it into a code first, which is quicker. But then the ROM needs a way there and a way back, and here it is one text for everything. That is also why a function can be a line in a file.

### The sums, and a circle

After a change all formulas are worked out again. It goes down through the rows, once. A formula that needs one further down, which is not worked out yet, is left. Then it goes up through the rows, and down again, until none is left. In a budget each row looks at what is above it, so one way does it.

If a whole way brings nothing new, the formulas that are left need each other: a circle, and they get `#REF!`. So no routine has to call itself, and no column is too long.

### A number

8 bytes. One is the sign and the power, and seven hold two decimal digits each, 0 to 99. To add is to add byte by byte: if one is over 99, take 100 off, and carry 1. No digit is ever turned into binary, so none is lost.

### Two kinds of code

Machine code is quick and long. A key has all the time there is, so what it does is written in short instructions of 1 to 4 bytes, which a small loop reads from RAM. [Prolog's ROM](prolog.md) does that too. The sums, the screen's letters and the card are machine code, and in the ROM. The short instructions, the texts and the functions that are formulas come from the card, as `SHEET.SYS`.

**Sizes:** 13,046 bytes of 16,384 in the ROM, and `SHEET.SYS` has 8,278.

## Tests

`python3 tools/test_sheet.py`, about a minute. It holds the ROM against a second spreadsheet in Python, `tools/ref_sheet.py`, which was written apart from it.

| Part | |
|---|---|
| `keys` | Random keys, and after each few: is every cell the same, its value, and the whole screen on two kinds of terminal? |
| `sums` | 1,199 formulas with numbers of all sizes, against Python's decimals |
| `likes` | `*` and `?`: 384 of them against 62 texts |
| `menus` | Every line of every menu, by its letters and by the arrows |
| `undo` | 3,880 keys, changes and undos and redos in any order |
| `reset` | RESET at some 200 moments, in the middle of changes too. 120 sheets with one bit wrong, and RAM full of junk |
| `system` | No card, no `SHEET.SYS`, or that of another ROM |
| `functions` | `FUNCTION.TXT`, against Python |
| `files` | Files as Google writes them, saved and opened again. No card, a full folder, a file that is too big |
| `full` | 999 rows of four words, until nothing more fits |
| `samples` | The three sheets, and what this page says to do with them |
| `google` | 103 questions that Google Sheets has answered |
| `times` | How long after Enter |

`node tools/test_page.js --sheet` does it in a browser, and on a phone upright and sideways.

**Not tested:** a real board, a real card, a real keyboard, Picoterm.

**Google Sheets was asked,** on 31 December 2026: it worked out 221 formulas, and this ROM works out the same but for the few in [Where it differs](#where-it-differs-from-google-sheets). The budget and the word list came up right there. What Google downloads as CSV has not been opened here yet.
