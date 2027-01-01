# FLEX, as it goes on the card

What is needed to put FLEX on an SD card for the 6809's ROM. [`docs/6809.md`](../../../../docs/6809.md) says how to use
it and how it works.

## The licence

FLEX is Technical Systems Consultants' operating system for the 6800 and the 6809. Dave Shirk, who
owns it, told the FLEX User Group in 1997 that it may be passed on: [`LICENSE.txt`](LICENSE.txt) has his words and
where they stand.

**So FLEX is here, and four more of TSC's programs are not:** the editor, the assembler, BASIC and Extended BASIC. TSC sold
those apart from FLEX, and Dave Shirk's words name only FLEX. [Where to get them](../../../../docs/6809.md#tscs-editor-assembler-and-basics). That FLEX's own commands are a part of FLEX is our
reading: his words do not list them. Besides TSC's there are three programs by others, Small C, SWEEP and a small
Kermit, in [`free/`](free/README.md). `banks/computers/flex/software/ext/` is the place for copies of your own, and git leaves that folder alone.
[`docs/6809.md`](../../../../docs/6809.md) says where to get them.

## Which FLEX

**FLEX 9.1 for the 6809, in TSC's "general" form:** `FLEX.COR`. TSC sold FLEX ready for SWTPC's computers, and also
in this form for every other 6809: the whole system at `$C000` to `$DFFF`, but for two pieces that the buyer was
to write for his own machine. One is for the terminal, at `$D370` to `$D3FF`, and one for the disks, at `$DE00` to
`$DFFF`. TSC's *6809 FLEX Adaptation Guide* says what each has to do. Here the ROM is those two pieces.

`FLEX.COR` loads to these addresses and no others, which is how it is known to be the general form:

```
C700-C802   C840-C84F   CA00-CAE1   CC00-CC34   CC49   CC4E-CCA7   CCC0   CCD8   CCE4
CCF8-D36A   D3FD-DDE2
```

Nothing of it is in the terminal's piece (`$D370` to `$D3FC`) or the disks' (`$DE00` up).

## Where each file came from

`FLEX.COR` is from the system disk of Neal Crook's
[`multicomp6809`](https://github.com/nealcrook/multicomp6809) (`multicomp09_flex.dsk`, at commit `d9171db` of
27 October 2025), who built his FLEX from it in the way TSC's guide says. The FLEX that Wolfgang Schwotzer's
[`flexemu`](https://github.com/aladur/flexemu) runs has the same code at the same addresses, but for 20 bytes.

The commands were looked for on all 1,235 FLEX disks of the FLEX Software Archive (below), where most of them are found
in several versions: some people changed theirs. **Each one here is the version that is on the most disks.** The
table says on how many of the disks that have the command at all.

| File | Bytes | MD5 | On how many disks | The same on Neal Crook's disk |
|---|---|---|---|---|
| `FLEX.COR` | 5,544 | `f095172b1a8faf256d5811a4578afe56` | | it is his |
| `ERRORS.SYS` | 1,764 | `d6499732c1c0ad671bb75f8f340f2253` | 114 of 222 (18 versions) | no: from `AB083.DSK` |
| `APPEND.CMD` | 756 | `b21397834cc1537136418bef8f4cd3eb` | 122 of 169 (7 versions) | yes |
| `ASN.CMD` | 252 | `28539ece1cccbf458c4eb10844f11841` | 153 of 199 (4 versions) | yes |
| `BUILD.CMD` | 252 | `b3fc12afa9afe78e4d22aa234d663551` | 128 of 149 (5 versions) | yes |
| `CAT.CMD` | 756 | `05bbdf96002852aabc7579f80b991cfa` | 182 of 413 (20 versions) | yes |
| `COPY.CMD` | 1,260 | `cdfc829ab51794e48e3eff38f2c0320f` | 162 of 667 (36 versions) | no: from `4THCA1_2.DSK` |
| `DATE.CMD` | 504 | `321010ec03df418e24751d88ee35e8e6` | 142 of 192 (12 versions) | no: from `6809BOOT.DSK` |
| `DELETE.CMD` | 504 | `33802d6ef80ce256fb4f0b4ce2111ccf` | 235 of 325 (13 versions) | yes |
| `EXEC.CMD` | 252 | `a69d4107b1d388b7d70f8aa8d01ec8c6` | 150 of 175 (7 versions) | no: from `6809BOOT.DSK` |
| `I.CMD` | 252 | `5fa8c30f8acaa953268a527c01ec4915` | 92 of 139 (3 versions) | yes |
| `JUMP.CMD` | 252 | `e8e0db60ac34ac1e3d262a5b1fca8475` | 133 of 151 (3 versions) | yes |
| `LINK.CMD` | 252 | `213ea5bf856630bfc5353cd808ab9dd4` | 133 of 185 (7 versions) | yes |
| `LIST.CMD` | 756 | `84b3f54a6812183faeac5b4fe1cbfade` | 215 of 289 (15 versions) | yes |
| `O.CMD` | 504 | `8c8ffa2542811f4541442eba949f9cd0` | 86 of 163 (7 versions) | yes |
| `PROT.CMD` | 252 | `e5f7cf6bea508a30cdc0a16f10eece02` | 140 of 172 (3 versions) | yes |
| `RENAME.CMD` | 252 | `792d00285dd193037784a5e55815a869` | 143 of 222 (11 versions) | yes |
| `SAVE.CMD` | 504 | `21a75ca9c577b60a9e5c0506555c78a3` | 142 of 181 (5 versions) | yes |
| `SAVE.LOW` | 504 | `72bb74f1ca7abd85bae5d4a2b455eadf` | 116 of 128 (3 versions) | yes |
| `TTYSET.CMD` | 504 | `c309aa74a210aae51668d468d32a58dc` | 175 of 217 (4 versions) | yes |
| `VERIFY.CMD` | 252 | `d83602e859a79d624c9ce7162b36042e` | 126 of 137 (2 versions) | yes |
| `VERSION.CMD` | 252 | `e88789b97bd9b9f115372402045a906a` | 86 of 100 (4 versions) | yes |
| `XOUT.CMD` | 504 | `3647c44a1f017effa5088588dff1ac59` | 118 of 132 (3 versions) | yes |

A file is as long as its sectors on the disk it came from: 252 bytes each, the last filled up with zeros.

**TSC's editor, assembler and BASICs,** which the tests were run with, are on the same disk of Neal Crook's as `FLEX.COR`:

| File | Bytes | MD5 |
|---|---|---|
| `EDIT.CMD` | 7,056 | `4a43c38b67470d6d7c12e389f8b00b6e` |
| `ASMB.CMD` | 12,096 | `9da76c90cc442208412e2aaec8e36690` |
| `BASIC.CMD` | 14,112 | `d57029daf86a150e79de6bae0e463890` |
| `XBASIC.CMD` | 19,656 | `0dcfcfa5753db96eded79ccbc361892e` |

**Two files are ours.** `STARTUP.TXT` is the command line that FLEX runs when it has started, after the date:
`TTYSET WD=80,NL=0,BE=08,DP=22`, the terminal as an 80-column ANSI one. `WD=80` has FLEX start a new line after 80
characters, `NL=0` sends no zeros after a line's end (a teletype needed them, to give its carriage time), and `BE=08`
rubs a character out on the screen when it is backspaced over (FLEX sends a space and another backspace). `DP=22` has FLEX wait after 22 lines. LIST it,
change it with EDIT, or delete it: FLEX then starts as TSC left it. `B8S.ASM` puts [B8Script](https://github.com/robbbates/B8Script)'s own 6809 interpreter
under FLEX; `tools/build_flex.py` makes `B8S.CMD` and `B8SF.CMD` of it and of a clone of B8Script.

**Four of FLEX's commands are left out.** `NEWDISK` writes the tracks of a floppy disk, and was written anew for each
kind of disk drive: `tools/flexdisk.py new` makes an empty disk instead. `P`, `PRINT` and `QCHECK` are for a printer,
and the last two print while FLEX goes on with other work, which takes a timer and an interrupt that VMH11 does not
have.

## The library

The **FLEX Software Archive** is 1,378 disk images from the collections of the FLEX User Group and others:
<https://www.swcprivacy.com/flex> has the list and one file to download with all of them.
Its page gives no licence, and most of what is on the disks was sold once. So none of it is here.
[`docs/6809.md`](../../../../docs/6809.md) says what is on it and what runs.
