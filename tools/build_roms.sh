#!/bin/sh
# Assemble every ROM, and put them all into banks/shared/flash.bin, each in its ROM bank. power-up.bin is the same for a new board. It takes some four minutes.
# The .bin and .lst of the ROMs that go into the flash are kept in git.
# B8Script's three other builds, and Lisp's for its stress test, are only for the tests and the stepper, and are not.
cd "$(dirname "$0")/../banks"
asm() { python3 ../tools/asm.py "$@" || echo "$1: IT DID NOT ASSEMBLE, and its old .bin is still there" >&2; }

# Languages: ROM banks 0 to 7
asm languages/b8script/b8script.asm --set CHECKED --set EDITOR --set HOWTO --set STCTRL &                                 # 0: everything
asm languages/b8script/b8script.asm --name languages/b8script/b8script-plain &                               #    unchecked, with the loader
asm languages/b8script/b8script.asm --name languages/b8script/b8script-checked --set CHECKED &               #    checked, with the loader
asm languages/b8script/b8script.asm --name languages/b8script/b8script-editor --set EDITOR --set HOWTO --set STCTRL &              #    unchecked, with the editor
asm languages/basic/basic.asm --set HOWTO &                                                                          # 1
{ python3 ../tools/build_smalltalk.py rom && asm languages/smalltalk/smalltalk.asm --set HOWTO && python3 ../tools/build_smalltalk.py > /dev/null; } &   # 2: Smalltalk, and then LIBRARY.IM for its card, which has half of the compiler in it.
asm languages/pascal/pascal.asm --set STDISK --set STQUEUE &                                                                            # 3: the p-machine that runs the UCSD p-System
python3 ../tools/lisp_strip.py languages/lisp/PRELUDE.LSP languages/lisp/PRELUDE.MIN > /dev/null             #    Lisp's library, without its comments
asm languages/lisp/lisp.asm --set HOWTO &                                                                   # 4
asm languages/lisp/lisp.asm --name languages/lisp/lisp-stress --set STRESS --set HOWTO &                                 #    collecting before every cons: for tools/test_lisp.py
python3 ../tools/prolog_strip.py languages/prolog > /dev/null                                                #    Prolog's names, and its library without its comments
asm languages/prolog/prolog.asm --set HOWTO --dice 7 &                                                                  # 6: Prolog
{ python3 ../tools/forth_rows.py && asm languages/forth/forth.asm --set SDKEYS --set HOWTO; } &                          # 5: Forth. forth_rows.py makes rows of bytes of the words that are written in Forth

# Computers: 8 to 15
{ python3 ../tools/build_elf.py && asm computers/elf/elf.asm; } &                                            # 8: an RCA 1802, for the ELF, Elf/OS and the Studio II, with the 1802 code that it puts into RAM
asm computers/cpm-z80/z80.asm --set STDISK &                                            # 9: a Z80, for CP/M
asm computers/flex/6809.asm --set STDISK &                                            # 10
{ python3 ../tools/build_apple1.py rom && python3 ../tools/build_kim1.py rom && python3 ../tools/build_pet.py files > /dev/null && python3 ../tools/cpm65.py rom && asm computers/6502/6502.asm --set STDISK --set STSTREAM; } &   # 11: a 65C02 with a menu: an Apple 1, a KIM-1, a PET and CP/M-65, the 6502 code that it puts into RAM for them, and what the PET has on the card. STSTREAM: the page at the start takes no RAM
asm computers/pdp8/pdp8.asm --set STDISK &                                            # 13: a PDP-8 with 32K words, for OS/8
asm computers/zx81/zx81.asm --set SMALL --set STDISK --set STQUEUE --tight &                                            # 15: a ZX81. SMALL: codes that no Z80 has are a crash, and not nothing. --tight: cut its pieces for the smallest holes
asm computers/pdp11/pdp11.asm --set CLEARS --set STDISK --set STWAITS &                                            # 14: a PDP-11/40, for MINI-UNIX. CLEARS: Unix's loop that clears memory, in one go

# Games: 16 to 23
asm games/zork/zork.asm &                                                                                    # 16
asm games/chip8/chip8.asm &                                                                                  # 17: CHIP-8, with five games in the ROM
asm games/chess/chess.asm &                                                                                  # 18: numbers.asm and book.asm are made by tools/build_chess.py, and are kept
asm games/reversi/reversi.asm &                                                                              # 19: rows.asm and turn.asm are made by tools/build_reversi.py, and are kept
# and one more computer, for 8 to 15 are full
asm computers/riscv/riscv.asm --set STDISK &                                                                 # 20: a RISC-V, for programs in C that tools/rvcc.py compiles on a PC

# The workshop: 24 to 31
asm workshop/files/files.asm &                                                                               # 24
asm workshop/benchmarks/bench.asm &                                                                          # 25
asm workshop/editor/edit.asm --set SDKEYS &                                                                  # 26: the text editor, which takes keys while the card works
{ asm workshop/sheet/sheet.asm --set SDKEYS && python3 ../tools/build_sheet.py > /dev/null; } &              # 27: the spreadsheet, and SHEET.SYS for its card, which has half of it
asm workshop/calc/calc.asm &                                                                                # 28: the calculator
asm workshop/term/term.asm &                                                                                 # 29: the terminal, for the card with a second UART and a modem
asm workshop/test/test.asm &                                                                                 # 31, and 28 in power-up.bin
asm workshop/test/freerun3.asm &                                                                             # the free runs, for a new board: 29 to 31 in power-up.bin
asm workshop/test/freerun2.asm &
asm workshop/test/freerun.asm &
wait
python3 ../tools/make_flash.py \
    b8script.bin basic.bin smalltalk.bin pascal.bin lisp.bin forth.bin prolog.bin - \
    elf.bin z80.bin 6809.bin 6502.bin - pdp8.bin pdp11.bin zx81.bin \
    zork.bin chip8.bin chess.bin reversi.bin riscv.bin - - - \
    files.bin bench.bin edit.bin sheet.bin calc.bin term.bin - test.bin > /dev/null
python3 ../tools/make_flash.py --power-up test.bin freerun3.bin freerun2.bin freerun.bin > /dev/null
# A name that Windows does not take would stop every clone there
python3 ../tools/names.py
