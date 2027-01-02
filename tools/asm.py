#!/usr/bin/env python3
"""Assemble a program for VMH11's ROM.

    python3 tools/asm.py banks/languages/b8script/b8script.asm --set CHECKED --set EDITOR
    python3 tools/asm.py banks/languages/b8script/b8script.asm --name banks/languages/b8script/b8script-checked --set CHECKED

Writes .lst (listing with every byte), .bin (for the flash: 16,384 bytes, or 8,192 if that is enough) and .json (for the other
tools). --pairs shows where LMPD, LMPA, NXD or NXA could stand: see there. --name gives them another name than the source's. --set NAME makes NAME 1, for IF (below).
--size N lets the program be N bytes, to see how big something is that does not fit. No .bin
is written for one that is too big. --pack looks much longer for where the LOOSE pieces
go, and leaves fewer bytes unused before the places (see anneal). It takes some seconds.
--tries N does that N times in N ways, and takes the smallest.
--tight is for a program that is laid out by PLACE, and whose holes are too small: it cuts a piece where that loses least.

The instructions are in docs/cheat-sheet.md, and are written here as they are there. Their codes
come from gal/steps.txt, by way of tools/steps.py: there is no list of codes in this file.

#>NAME is the page of an address and #<NAME its low byte. #-2 is the byte $FE: to add it
is to take 2 away.

FORMS. Some instructions have a short form and a long one, and this program picks:

        LDA X                   ; one byte if X is a register (a cell from $00 to $0F), else two
        JZ  THERE               ; two bytes if THERE is in the same page of the ROM, else three

The two forms of LDA, STA and XOR do not leave MAR in the same place. As a cell MAR stays on X,
and as a register it moves on to the cell after X. A line that says LDA X means the first of the
two: MAR is on X afterwards. So the short form is taken only where nobody will ever see the
difference. From the line on, every way that the program can go is followed, through labels and
both ways at a jump, until MAR is set again. If some way uses MAR first (M+, STI, DISP, LMP, LMPA ...),
or if it cannot be told where a way goes, the long form stays, and the listing says why:

    18 02   LDA TL              ; (a cell, not a register: STA M+ uses MAR)

A line can also say which it wants:

        LDA IPL+                ; the register. MAR is on the cell after it, as with M+, and what
        LMP                     ;   follows may count on that. It is an error if IPL is no register
        LDA IPL=                ; the cell, whatever follows. MAR stays on it

        JNZ WAIT2=              ; a jump that stays long: three steps wherever the two ends are, for a
                                ;   loop that is there to take time

The other instructions leave MAR in the same place in both forms, so there the short one is taken
wherever X is a register that has it. Some have it for all 16 registers, and some for eight: v is a
register from $00 to $07, for values, and i one from $08 to $0F, an index: the low half of a pointer.
gal/steps.txt says which is which.

A jump that becomes short moves what comes after it, and that can put another jump's target in or
out of its page. So the program is gone through until nothing moves. It starts with every
jump short. A jump that would go to and fro for ever is left long.

Three things are written by this program, not by you:

        STI #1                  ; a row of STI lines is stored as a block wherever that is shorter:
        STI #2                  ;   its code, then the bytes, up to and with one that is 0. The
        STI #0                  ;   machine stores them one after another. These three are 42 01 02 00
        LDM CUR                 ; LDM and then STI is STC, "store in a cell"
        STI #5                  ;   (with a second STI it is the STC that stores two bytes)
        PUSH SP                 ; push A on the stack that SP points to: STA (SP) and INC SP.
                                ;   A is SP afterwards

The bytes that a program stores are the same either way, and so is what is left in MAR and
in A. The listing shows which was chosen: a line that is part of a block or of an STC has
only its own byte beside it. STC can be written out too: STC cell,#n or STC cell,#a,#b.

The UART must be written with STA and its cell's name, and nothing else (docs/instruction-set.md).
Another instruction that names one of its cells and writes there is an error here.

DISP jumps to the place that the RAM byte at MAR names: that byte is the place's low byte, and its
page is the byte AND 31. Then MAR counts. DISP JZ jumps only if JZ would. So it can jump to 256
places and no others, 32 bytes apart. Three things put code there:

        PLACE                   ; the next instruction starts at the next place. The bytes before
H_ADD:  ...                     ;   it, 0 to 32 of them, are not used: the instruction before PLACE
                                ;   must be a jump away, or the program would run into them
        STI #@H_ADD             ; the byte that DISP jumps to H_ADD by: its low byte. It is an
                                ;   error if H_ADD is not at a place
        LOOSE                   ; the piece from here to its first JMP, RET or CALL X,Y is only ever
ERRZ:   LDA #'Z'                ;   jumped to or called, so it may stand anywhere. Such pieces are
        JMP ERR                 ;   put into the bytes that a PLACE would leave unused, wherever
                                ;   they fill them best (see fit). In the listing a piece stands
                                ;   where it was put, and its LOOSE line has that address beside it

A source can give every place to one piece by name, and leave the laying out to this program:

        PLACE $41               ; with a byte after it: the piece from here to its first JMP, RET,
        LDA CC                  ;   DISP or CALL X,Y stands at the place that DISP reaches by that
        STA BB                  ;   byte. The pieces may be written in any order
        JMP NEXT1
        LOOSE                   ; in such a source all other code is in LOOSE pieces, which fill
SDRD:   LDA #$51                ;   what the placed ones leave: 32 bytes for each place, less its
        ...                     ;   own piece. A piece that does not fit where it must go, or
                                ;   anywhere, is cut between two instructions, and a jump to the
                                ;   rest is put in: JMP ON1, and the rest begins ON1: wherever it went

A LOOSE piece can ask for a page, so that jumps to it from there are short:

        LOOSE $10               ; page $10 is where the places $10, $30, $50 ... $F0 are
        LOOSE WHOLE             ; or only not to be cut, wherever it goes: for a piece that a program runs
                                ;   through often, in a source that names its places. A cut costs 3 steps

The pieces that ask are placed before all the others, the longest first, and whole.
A label right after a jump away needs no LOOSE: it begins a piece all the same. (So a file that other ROMs share, as sd.asm is,
can be taken in here too.)

        LOOSE EACH              ; from here on a LOOSE need not be written: whatever comes behind a jump away is a piece
                                ;   of its own. So a file that knows nothing of places, as sd.asm, can be taken in

A program whose codes are sometimes two bytes, as a Z80's are after $CB, needs more places than DISP's 256.
The ROM's program can jump to those by itself: it stores a page and a low byte in two cells, and RET goes there.

        PREFIX $CB,$27          ; the code c after $CB has its place in page (c AND 7) XOR $27, and its low
                                ;   byte is c. So they are 8 bytes apart, and take 2K
        PREFIX $100,$30,15      ; with a third number: page (c AND 15) XOR $30. These are 16 bytes apart, and take 4K
        PLACE $CB,$3F           ; the piece that stands at the place of the code $3F after $CB
        OTHERS $CB,$80,$9F,NONE ; every code after $CB from $80 to $9F that has no PLACE of its own gets
                                ;   one, and a JMP NONE in it
        OTHERS $80,$FF,NONE     ; the same for the first 256 places, which have no prefix

z80.asm is such a source: every one of the first 256 places is the handler of a Z80's code. First
each PLACE's piece goes to its place, as much of it as fits. Then what did not fit, and the
LOOSE pieces, go in, the longest first: whole into the place that it fills best (for the rest of a cut piece: in the
same page if it can be, so that the jump to it is short), or, if no place has room for all of it,
as much as fits into the place with most room, and the rest is the next piece to find a home. A cut is never made inside a row of STI. A piece given a place that does not end with a jump away must fill its place
to the last byte: it runs on into the next. The listing of such a source is in the order of
the source, with the address that each line was put at, the jumps that were put in, and after
each place's last line how many of its bytes are not used. (HERE counts in the order of the
ROM, so it is of no use in such a source.)

CALL X,Y calls X, but has it come back to Y. Each routine has two cells, R_X, for the way back:
so a routine cannot call itself, even through another one. A source can name them, R_X = $28, or
leave it to this program:

        RETURNS $28,$33         ; these cells are for ways back. Each routine whose R_X the source does
                                ;   not name gets a pair of them. (There may be several such lines.)

Two routines get the same pair if neither can be called while the other is under way: see share.
The listing says under RETURNS which routines have which pair.

A DISP is taken to go to any label that the source has a #@ for. If a program has two tables, and one
DISP goes only to what is in the first, say so in the lines before it:

        WAYS O_ADD,O_SUB        ; the next DISP goes to one of these labels and to no other. (There
        WAYS O_MUL              ;   may be several such lines.) It makes no code
        DISP
        WAYS O_*                ; or to every label with a #@ whose name starts so

A program that is not machine code, as the rows that Prolog's core is written in, can call routines too. The bytes that do it say #R_X, and that is taken
for a call at a time when no other routine is under way. If one is, say so where the machine code goes over to that program:

        WITHIN ARGV,FNEND       ; from here on these may be called, or jumped to if they have no RET. (There may be several such lines.) It makes no code

(A macro may have such lines, with its DISP.) It is the source's word, as with TWINS. The model catches it if it is not so and two routines
write the same pair (tools/model.c, MODEL_WATCH).

Pieces that do the same can stand in several pages, for the jumps to them to be short:

        TWINS NEXTC,NEXTC1,NEXTC2   ; a jump to NEXTC goes to the one of these labels that is in the
                                ;   jump's own page, and to NEXTC itself if none is. The source writes
                                ;   each of them out, and has to see to it that they do the same.
                                ;   (JMP NEXTC= goes to NEXTC itself. More lines for NEXTC add more labels)

A macro is a name for a few lines that are written out in full wherever the name is used:

        MACRO PUSHT             ; from here...
        LDA TL
        ...
        ENDM                    ; ...to here
        PUSHT                   ; and this line becomes those lines

A macro's lines may use \1 for the operand it was given, and may use other macros. One that
uses \2 as well is given two operands with a comma between: \1 is the first and \2 the second.
A macro may hold labels, PLACE and LOOSE too, in a source that names its places. Such a one is written out before
anything else is done, and the listing has its lines and not its name.

One source can make several builds:

        IF CHECKED              ; these lines are used only if CHECKED is not 0
        ...
        ELSE                    ; (the ELSE part may be left out)
        ...
        ENDIF

LMP and then DISP, DISP JNZ or DISP JNC is one instruction, LMPD, and LMP and then LDA M+ is LMPA: a byte less and a step less.

NXA and NXD walk along a pointer of two bytes. Its low half is in a register from $08 to $0F, and its high half in the cell after it:

        NXA IPL                 ; add 1 to the pointer, carry and all, and take the byte that it then points at to A. MAR is behind it.
                                ;   This is INC IPL, JZ (somewhere that does INC IPH, LMH A and LML #0), LMPA
        NXD IPL                 ; the same, but go on to the place that the byte names, as INC IPL, LMPD JNZ does. If the pointer went over
                                ;   the end of a page, it goes nowhere: then it has done what NXA does, and the program goes on
        LDA IPL+                ;   here, once in 256 times
        LMPD

F is 0 in both, so the carry stays as it was.

This program never puts one of these four in place of what it could stand for: a source shows what the machine does. But at the end it says how many
places there are where one could stand, that nothing jumps into the middle of, and with --pairs it says where.

CALL X/Y calls X at its other entry point Y: the return address still goes in X's cells.

TEXT stores characters in RAM from where MAR points, and leaves MAR after the last one:

        TEXT "Too big\0"        ; these characters (\r, \n and \0 are CR, LF and NUL)
        TEXT utilities/FIND.B8S ; or a whole file, named from the source's own folder

ROM cannot be read as data, so each character is stored by an instruction: STI #c. A text is
a row of them, and goes into the ROM as blocks: a byte for each character, and one more for
each block. A text that ends with \0 is one block.

IMAGE stores a file that is not text, at an address, for a source that names its places:

        IMAGE $FF00,software/apple1/monitor.bin

A row of STI can't be cut, and a place has 32 bytes. So the file goes in rows of 21 bytes at the most, each
with MAR pointed anew before it, and there can be a cut between any two. A row that has no 0 to end
its block gets one, which the next row's first byte then takes the place of. In place of a file there can be
a text in quotes, IMAGE $FD00,"Too long for a place\\0", in rows of 18: that many go behind a short piece too. \\l in it is the end of a line, CR and LF, and \\e is Escape.

BYTES stores numbers in the same way:

        BYTES 216,217,P_MPR     ; three bytes: STI #216, STI #217 and STI #P_MPR

PACK stores a file as TEXT does, but with its most common pairs of characters as one byte each:

        PACK utilities/FIND.B8S ; the file, packed
        PAIRS 1                 ; the first character of every pair, in the order of their bytes
        PAIRS 2                 ; and the second

A byte from $80 up stands for a pair. The pairs are chosen over all the files that the source
packs, the most common first, for as long as a pair is used three times or more: it takes two
bytes to store a pair's two characters, and each use saves one. The program has to unpack the
text itself: byte $80 + n is character n of PAIRS 1 and then character n of PAIRS 2.

SQUEEZE packs much better, and packs whatever STI, TEXT and the like would store, in any number of places:

        SQUEEZE $D000           ; what the lines from here to ENDS would store does not go into the ROM as it is. It is
        AT   TABLE              ;   packed (tools/squeeze.py says how), and the packed bytes are what the ROM stores,
        STI  #1                 ;   at $D000 and up. The program has to unpack them, and that puts everything where
        ...                     ;   it belongs. An AT that goes on less than 64 bytes further up stays in the same part,
        ENDS                    ;   and the bytes between are 0. The listing shows each byte and where in RAM it ends up

The packed bytes can be stored in any order, so they fill what the PLACEs leave unused: a few of them go into each such gap, with a jump to the next gap.
SQUEEZE has to come after every PLACE.

CARD is for a ROM that does nothing without a file from its card. What such a file brings need not be in the ROM at all:

        CARD $1900              ; what the lines from here to ENDS would store, in one row from $1900 up, goes into a file with .card behind
        STI  #1                 ;   the source's name, and not into the ROM. Whatever makes the card's file takes it from there, and the ROM
        ...                     ;   has to load it. It may hold addresses of the ROM's code. So file and ROM have to be of the same day:
        ENDS                    ;   CARDSUM is a sum over all its bytes, of 16 bits, for the ROM to compare. An AT can go up, and the bytes between are 0

Three more things help with tables in RAM, and count where in RAM the storing has got to:

        AT   KWTAB              ; point MAR at an address: LMH and LML. HERE is now KWTAB
M_OK    = HERE                  ; HERE is the address the next TEXT, WORD or STI will store at.
                                ;   (A macro whose every line is one of those three counts too.)
        WORD "PRINT"            ; a keyword: its characters, with $80 added to the last. It
                                ;   names the next token: T_PRINT = $80, then $81, and so on
        WORD "<=", LE           ; (a name for a word that is not all letters: T_LE)

WORD lines that follow one another are one row of bytes. Only comments and NAME = value lines
may come between.

One source can take in another, as if its lines stood there:

        INCLUDE sd.asm          ; named from the source's own folder

Four more are for the test ROM, test.asm, whose first half runs with no RAM:

        ORG $0200               ; what follows stands at that address. The bytes before it are OR A,
                                ;   which does nothing, so a program that has lost its way there
                                ;   comes to what follows
        SEND "words"            ; send them with no RAM: LDA #c and STA RBR for each character, and
                                ;   before every 16th a wait until the UART's FIFO is empty. It needs
                                ;   the names RBR and LSR, and the FIFOs on
        CODE $30                ; one byte, as it is: for the codes that have no name
        FILL $B0                ; the rest of the ROM is this byte. FILL $40,$BF: these two, turn about

A block ends at a 0, and some of the bytes in a block are addresses, which move when a block
gets shorter. So the program is gone through until nothing moves. If a row never settles,
the bytes of it that keep changing are each stored by an STI of their own.
"""
import bisect
import functools
import itertools
import json
import os
import re
import sys

import squeeze
import zlib
import steps

ROM_SIZE = 16384                    # what PC can reach: 14 bits
PLACES_END = 8192                   # what DISP can reach
IMAGE_ROW = 21                      # bytes of a file that IMAGE stores in one row
TEXT_ROW = 18                       # and of a text
CALL_SIZE = 6                       # bytes in a CALL
CODES = {c.written: c for c in steps.codes()}       # every instruction in gal/steps.txt, by how it is written there


def code_of(written, number=None):
    """The code of an instruction, by the way gal/steps.txt writes it. number is the function, the
    condition or the register, where the code has one in it.
    Without it, it is the first code that is written that way."""
    c = CODES[written]
    byte = c.first if number is None else c.first + number - (c.first & 7 if c.f == 'f' else 0)
    assert c.first <= byte <= c.last, (written, number)
    return byte


def register(written, cell):
    """The code of the register's form of an instruction that is written with "cell", or None if it has
    none for this cell."""
    base, first, last = BY_REGISTER.get(written, (0, 1, 0))
    return base + cell if first <= cell <= last else None


FUNCTION = dict(LDA=0, AND=1, OR=2, XOR=3, ADD=4, ADC=5, SUB=6, SBB=7)
CONDITION = dict(JMP=0, JCZ=1, JZ=2, JNZ=3, JC=4, JNC=5, JN=6, JNN=7)
AND_STORES = {name + 'S': f for name, f in FUNCTION.items() if name not in ('LDA', 'AND')}      # ADDS and its like
REGISTERS = {'r': (0, 15), 'v': (0, 7), 'i': (8, 15)}      # which cells each letter in gal/steps.txt stands for
BY_REGISTER = {}                    # {'LDA cell': (the code of its register 0, its first register, its last)} and so on
for c in CODES.values():
    m = re.search(r'[ (]([rvi])\b', c.written)
    if m:
        first, last = REGISTERS[m[1]]
        BY_REGISTER[c.written.replace(m[0], m[0][0] + 'cell')] = c.first - first, first, last
MOVES_ON = ('LDA', 'STA', 'XOR')    # of those, the ones whose two forms leave MAR in different places
UART = 0xF8                         # its first cell
GONE = {'LDAS': 'LDA X and INM do the same', 'ANDS': 'write AND X and then STA M+'}


def is_place(address):
    """Can DISP jump here? It has one byte: the low byte, and the page is that byte AND 31.
    (A program that is too big is still laid out, to say by how much: its pages go round.)"""
    return address % ROM_SIZE < PLACES_END and address >> 8 & 31 == address & 31


@functools.lru_cache(None)
def to_place(address):
    """How many bytes from here to the next place: they are 32 apart, and 33 from one page to the next."""
    if address % ROM_SIZE > PLACES_END - 1:
        raise SystemExit(f'PLACE at ${address:04X}: DISP only reaches the lower 8K, so every place has to be there')
    return next(n for n in range(64) if is_place(address + n))


@functools.lru_cache(None)
def strip_comment(line):
    """Drop everything after a semicolon, unless it is the character ';' in quotes, or stands in a text."""
    return re.match(r"""^(?:'.'|"[^"]*"|[^;])*""", line)[0].rstrip()


@functools.lru_cache(None)
def read_sum(text):
    """An operand, ready to be worked out, and the names in it. (The program is gone through many times, and this is done once.)"""
    text = re.sub(r"'(.)'", lambda m: str(ord(m[1])), text)
    text = re.sub(r'\$([0-9A-Fa-f]+)', lambda m: str(int(m[1], 16)), text)
    names = re.findall(r'[A-Za-z_]\w*', text)
    if not re.fullmatch(r'[\d+*^-]+', re.sub(r'[A-Za-z_]\w*', '0', text)):
        raise SystemExit(f'cannot read {text}')
    return int(text) if text.isdigit() else compile(text, 'operand', 'eval'), names


def store_text(text):
    """The instructions that store text at M+: an STI for each character. They go into the ROM
    as blocks: see Assembler.pieces."""
    return [('STI', f"#'{chr(c)}'" if 32 < c < 127 and chr(c) not in "';" else f'#{c}') for c in text]


def choose_pairs(texts):
    """Pack some texts. Returns them with bytes from $80 up in place of their commonest pairs of
    characters, and the pairs. One pair is taken at a time, the most common that is left, and
    put in wherever it is found, reading from the left. A pair is two plain characters, never
    a byte that stands for a pair already."""
    texts, pairs = [list(t) for t in texts], []
    while len(pairs) < 128:
        count = {}
        for text in texts:
            for pair in zip(text, text[1:]):
                if max(pair) < 128:
                    count[pair] = count.get(pair, 0) + 1
        best = max(count, key=lambda pair: (count[pair], pair), default=None)
        if best is None or count[best] < 3:
            break
        for text in texts:
            i = 0
            while i < len(text) - 1:
                if (text[i], text[i + 1]) == best:
                    text[i:i + 2] = [128 + len(pairs)]
                i += 1
        pairs.append(best)
    return texts, pairs


class Assembler:
    def __init__(self, source, flags=(), size=ROM_SIZE, folder='.', pack=False, dice=1, tight=False):
        self.size = size
        self.pack, self.dice, self.tight = pack, dice, tight
        self.folder = folder
        self.flags = dict.fromkeys(flags, 1)
        self.lines = self.others(self.write_out(self.choose(self.include(source.split('\n')))))
        self.symbols = dict(self.flags)
        self.macros = {}
        packed = [m[1] for m in (re.search(r'\bPACK\s+(\S+)', strip_comment(line)) for line in self.lines) if m]
        texts, self.pairs = choose_pairs([open(os.path.join(folder, name), 'rb').read() for name in packed])
        self.packed = dict(zip(packed, texts))
        name = None
        for line in self.lines:             # find the macros first: name -> its lines
            words = strip_comment(line).split()
            if words[:1] == ['MACRO']:
                name = words[1]
                if name in self.macros:
                    raise SystemExit(f'the macro {name} is there twice')
                self.macros[name] = []
            elif words[:1] == ['ENDM']:
                name = None
            elif name and words:
                self.macros[name].append(strip_comment(line).strip())
        # a macro that only stores bytes at M+ moves HERE on, as the lines it is made of would. (It may do so by way of other macros of that kind)
        stores, self.counted = ('STI', 'TEXT', 'WORD', 'BYTES'), set()
        while True:
            more = {name for name, lines in self.macros.items() if lines and all(line.split()[0] in stores or line.split()[0] in self.counted for line in lines)}
            if more == self.counted:
                break
            self.counted = more
        self.lines = self.more_loose(self.each(self.lines))
        self.pieces_of = self.find_pieces()             # a source with PLACE and a byte: every piece, in its order
        self.plan = None                                # what stands where: see lay_out
        self.loose = {} if self.pieces_of else self.find_loose()   # {first line: last line} of each LOOSE piece
        self.fitted = {}                                # {a piece's first line: the line of the PLACE it went to}
        self.last_parts, self.packed_size, self.tail = None, None, None         # for spread
        self.card = None                                # what CARD made
        self.listing = self.unsorted = self.settle()
        self.rom = [byte for _, code, _, _ in self.listing for byte in code]
        self.unused = sum(len(code) for _, code, _, kind in self.listing if kind == 'pad') if self.pieces_of else self.skipped
        if self.pieces_of:                              # the listing in the order of the source
            self.listing = [entry for _, entry in sorted(zip(self.owner, self.listing), key=lambda pair: pair[0])]

    def include(self, lines):
        """Put each included file's lines where its INCLUDE stands."""
        out = []
        for line in lines:
            words = strip_comment(line).split()
            if words[:1] == ['INCLUDE']:
                out += self.include(open(os.path.join(self.folder, words[1])).read().split('\n'))
            else:
                out.append(line)
        return out

    def choose(self, lines):
        """Keep the lines that IF, ELSE and ENDIF say are for this build."""
        out, keep = [], [True]
        used = {strip_comment(line).split()[1] for line in lines if strip_comment(line).split()[:1] == ['IF']}
        if set(self.flags) - used:
            raise SystemExit(f'--set {sorted(set(self.flags) - used)[0]}: the source has no IF for it')
        for line in lines:
            words = strip_comment(line).split()
            if words[:1] == ['IF']:
                keep.append(keep[-1] and bool(self.flags.get(words[1], 0)))
            elif words[:1] == ['ELSE']:
                keep[-1] = not keep[-1] and keep[-2]
            elif words[:1] == ['ENDIF']:
                keep.pop()
            elif keep[-1]:
                out.append(line)
        return out

    def write_out(self, lines):
        """Write out each macro that has a label, a PLACE or a LOOSE among its lines, or uses one that has: where a piece
        begins and ends, and where a label is, has to be known before anything is laid out."""
        macros, name = {}, None
        for line in lines:
            words = strip_comment(line).split()
            if words[:1] == ['MACRO']:
                name = words[1]
                if name in macros:
                    raise SystemExit(f'the macro {name} is there twice')
                macros[name] = []
            elif words[:1] == ['ENDM']:
                name = None
            elif name:
                macros[name].append(line)
        wide = set()
        while True:
            more = {name for name, body in macros.items() if name not in wide and any(
                line[:1] not in ('', ' ', ';') or (strip_comment(line).split() or [''])[0] in wide | {'PLACE', 'LOOSE'} for line in body)}
            if not more:
                break
            wide |= more
        if not wide:
            return lines

        def expanded(line):
            words = re.sub(r'^\S+:', '', strip_comment(line)).split(None, 1)
            if not words or words[0] not in wide:
                return [line]
            label = re.match(r'^\S+:', line)
            operand, body = words[1].strip() if len(words) > 1 else '', macros[words[0]]
            first, _, second = operand.partition(',')
            if not any('\\2' in small for small in body):
                first = operand
            return ([label[0]] if label else []) + [out for small in body
                    for out in expanded(small.replace('\\1', first.strip()).replace('\\2', second.strip()))]
        out, inside = [], False
        for line in lines:
            words = strip_comment(line).split()
            inside = inside or words[:1] == ['MACRO'] and words[1] in wide
            if not inside:
                out += expanded(line)
            elif words[:1] == ['ENDM']:
                inside = False
        return out

    def others(self, lines):
        """Write out each OTHERS: a PLACE and a jump for every code of its row that has no PLACE. And note each PREFIX."""
        number = lambda text: int(text.replace('$', '0x'), 0)
        words = [strip_comment(line).split(None, 1) for line in lines]
        operands = lambda name: [[part.strip() for part in w[1].split(',')] for w in words if len(w) == 2 and w[0] == name]
        self.prefixes = {number(p[0]): (number(p[1]), number(p[2]) if len(p) > 2 else 7) for p in operands('PREFIX')}
        taken = {tuple(map(number, place)) for place in operands('PLACE') if re.match(r'[$\d]', place[0])}    # (a code by itself, or a prefix and a code)
        out = []
        for line, w in zip(lines, words):
            out.append(line)
            if w[:1] == ['OTHERS']:
                *prefix, first, last, name = [part.strip() for part in w[1].split(',')]
                for code in range(number(first), number(last) + 1):
                    if (*map(number, prefix), code) not in taken:
                        out += [f'        PLACE {",".join(prefix + [f"${code:02X}"])}', f'        JMP {name}']
        return out

    def place(self, text):
        """The address of a PLACE that is named by one byte, or by a prefix and a code."""
        *prefix, code = [self.value(part.strip(), True) for part in text.split(',')]
        if not 0 <= code < 256 or prefix and prefix[0] not in self.prefixes:
            raise SystemExit(f'PLACE {text}: a place is named by a byte, or by a PREFIX and a byte')
        if not prefix:
            return (code & 31) << 8 | code
        page, mask = self.prefixes[prefix[0]]
        return ((code & mask) ^ page) << 8 | code

    def value(self, text, final):
        """Work out an operand: numbers, $hex, 'c', names, + - * and ^ (which is XOR), and < or > for half an address."""
        if text[0] in '<>':
            address = self.value(text[1:], final)
            return address & 255 if text[0] == '<' else address >> 8
        if text[0] == '@':                                  # the byte that DISP jumps there by
            address = self.value(text[1:], final)
            if self.strict and not is_place(address):
                raise SystemExit(f'{text[1:]} is at ${address:04X}, where DISP cannot jump to: put PLACE before it')
            return address & 255
        sum_, names = read_sum(text)
        for name in names:
            if name not in self.symbols and final:
                raise SystemExit(f'unknown name {name}')
        return eval(sum_, {}, {name: self.symbols.get(name, 0) for name in names}) if type(sum_) is not int else sum_

    def aim(self, operand, address, final):
        """Where the jump at address goes: to its label, or to that label's twin in the page that a
        short jump there can reach."""
        name = operand.rstrip('= ')
        for twin in self.twins.get(operand, ()):        # (JMP X= is long, and goes to X itself)
            if self.value(twin, final) >> 8 == address + 1 >> 8:
                return self.value(twin, final)
        return self.value(name, final)

    def encode(self, op, operand, final, address=0, key=None):
        """The bytes of one instruction. key says which it is, for the forms that were chosen:
        see find_forms and near."""
        if op == 'CODE':
            return [self.byte(operand, final, op)]
        if op in ('INM', 'LMP', 'LMPA'):
            return [code_of(op)]
        if op == 'LMPD':                                    # LMPD (or LMPD JMP: see DISP), LMPD JNZ and LMPD JNC. There are no others
            if operand not in ('', 'JMP', 'JNZ', 'JNC'):
                raise SystemExit(f'LMPD {operand}: it is LMPD alone, LMPD JNZ or LMPD JNC')
            return [code_of(f'LMPD {operand}' if operand in ('JNZ', 'JNC') else 'LMPD')]
        if not operand and op != 'DISP':
            raise SystemExit(f'{op}: ' + ('it needs an operand' if op in FUNCTION or op in CONDITION or op in AND_STORES or op in ('NXA', 'NXD') else 'unknown instruction'))
        if op == 'CALL':                                    # CALL X  CALL X,Y  CALL X/Y  CALL X/Y,Z
            routine, _, then = operand.partition(',')
            routine, _, entry = routine.partition('/')
            back = self.value(then, final) if then else address + CALL_SIZE
            to = self.value(entry or routine, final)
            if self.strict and final and not (0 <= to < self.size and 0 <= back < self.size):
                raise SystemExit(f'CALL {operand}: ${to:04X} or ${back:04X} is not in the ROM')
            return [code_of('CALL X'), self.cell('R_' + routine, final), back >> 8 & 255, back & 255, to >> 8 & 255, to & 255]
        if op == 'RET':
            return [code_of('RET X'), self.cell('R_' + operand, final)]
        if op == 'DISP':                                    # DISP, or DISP JNC: a jump's name is its condition
            if operand and operand not in CONDITION:
                raise SystemExit(f'DISP {operand}: it is DISP alone, or DISP and the name of a jump')
            return [code_of('DISP', CONDITION[operand or 'JMP'])]
        if op in ('NXA', 'NXD'):                            # they only have a register's form: the low half of a pointer, in register 8 to 15
            code = register(f'{op} cell', self.cell(operand, final))
            if code is None and final:
                raise SystemExit(f'{op} {operand}: it adds to a pointer whose low half is in a register from $08 to $0F')
            return [code or 0]
        if op in GONE:
            raise SystemExit(f'{op} {operand}: there is no {op} any more: {GONE[op]}')
        if op in CONDITION:
            if operand[0] in '(#' or operand in ('A', 'M+'):
                raise SystemExit(f'{op} {operand}: a jump goes to a label. The jumps by A, by M+ and by a cell are gone. '
                                 'DISP jumps by a byte of RAM')
            to = self.aim(operand, address, final)
            if to >= self.size and self.strict:
                raise SystemExit(f'cannot jump to {operand} at ${to:04X}')
            if key in self.short:
                if self.strict and to >> 8 != address + 1 >> 8:
                    raise SystemExit(f'{op} {operand} at ${address:04X}: a short jump to ${to:04X}. This is a fault in tools/asm.py')
                return [code_of('Jcc label (short)', CONDITION[op]), to & 255]
            return [code_of('Jcc label', CONDITION[op]), to >> 8, to & 255]
        if op == 'STC':                                     # STC cell,#n  or  STC cell,#a,#b
            cell, *numbers = [part.strip() for part in operand.split(',')]
            if len(numbers) not in (1, 2) or not all(n.startswith('#') for n in numbers):
                raise SystemExit(f'STC {operand}: it is STC cell,#n or STC cell,#a,#b')
            return self.stc(self.written_cell(cell, final, op), len(numbers)) + [self.byte(n[1:], final) for n in numbers]
        if op == 'LML' and ',' in operand:                  # LML x,#p: both halves of MAR
            low, page = [part.strip() for part in operand.split(',')]
            if page[:1] != '#':
                raise SystemExit(f'LML {operand}: after the comma comes #, and a page')
            page = self.byte(page[1:], final, op)
            if low in ('A', 'M+'):
                return [code_of(f'LML {low},#p'), page]
            if low[0] == '#':
                return [code_of('LML #n,#p'), self.byte(low[1:], final, op), page]
            cell = self.cell(low, final)
            short = register('LML cell,#p', cell)
            return [short, page] if short else [code_of('LML cell,#p'), cell, page]
        if op == 'SHR' and operand == 'A':
            return [code_of('op A', FUNCTION['LDA'])]

        if op in FUNCTION:
            name, f = 'op', FUNCTION[op]
        elif op in AND_STORES:
            name, f = 'opS', AND_STORES[op]
        elif op in ('STA', 'STI', 'LML', 'LMH', 'LDM', 'INC', 'DEC', 'POP'):
            name, f = op, FUNCTION['LDA'] if op == 'INC' else FUNCTION['AND'] if op == 'DEC' else 0
        else:
            raise SystemExit(f'unknown instruction {op}')

        def there_is(form):
            if form not in CODES:
                raise SystemExit(f'{op} {operand}: there is no such instruction. docs/cheat-sheet.md has them all')
            return code_of(form, f)
        if operand in ('A', 'M+'):
            return [there_is(f'{name} {operand}')]
        if operand[0] == '#':
            return [there_is(f'{name} #n'), self.byte(operand[1:], final, op)]
        if operand[0] == '(':                               # STA (cell)
            cell = self.cell(operand.strip('()'), final)
            short = register(f'{op} (cell)', cell)
            return [short] if short else [there_is(f'{name} (cell)'), cell]
        form = operand[-1] if op in MOVES_ON and operand[-1] in '+=' else ''        # LDA X+  LDA X=
        operand = operand[:-1].strip() if form else operand
        cell = self.cell(operand, final) if op in ('STA', 'LDM', 'LML') or op in FUNCTION else self.written_cell(operand, final, op)
        short = register(f'{op} cell', cell)
        if form == '+' and not short and final:
            raise SystemExit(f'{op} {operand}+: cell ${cell:02X} is not a register that {op} has a short form for')
        if short and (form == '+' or op not in MOVES_ON or not form and key in self.free):
            return [short]
        return [there_is(f'{name} cell'), cell]

    def stc(self, cell, count):
        """How STC begins that stores so many bytes: what stands before them."""
        short = register('STC cell,#n', cell)
        if count == 1 and short:
            return [short]
        return [code_of('STC cell,#n' if count == 1 else 'STC cell,#a,#b'), cell]

    def written_cell(self, name, final, op):
        """A cell that something other than STA writes to: it may not be one of the UART's."""
        cell = self.cell(name, final)
        if final and cell >= UART:
            raise SystemExit(f'{op} {name}: write to the UART with STA only')
        return cell

    def byte(self, text, final, op=''):
        byte = self.value(text, final)
        if text.startswith('-') and -128 <= byte < 0:       # #-2 is the byte that adds as -2 does: $FE
            byte += 256
        if final and not 0 <= byte < 256:
            raise SystemExit(f'{op} {text}: {byte} does not fit in a byte')
        return byte & 255

    def cell(self, name, final):
        return self.byte(name, final, 'the cell')

    def pieces(self, values, cell, plain):
        """The shortest way to store a row of bytes at M+: [(kind, how many bytes it stores)].
        With cell, the row began with LDM, which points MAR at a cell first.
          sti    its code, and a byte        one byte, any byte
          block  its code, and bytes         up to and with the first 0 at or after here
          ldm    its code, and the cell      nothing stored yet
          stc    see stc                     one byte or two
        best[i] is the cheapest way to store values[i:] and its first piece. plain is the
        places in the row that no block may hold: bytes that will not settle. Each is an STI
        by itself, so that how long the row is does not depend on what the byte is."""
        n = len(values)
        best = [None] * n + [(0, None)]
        for i in range(n - 1, -1, -1):
            options = [(2 + best[i + 1][0], ('sti', 1))]
            zero = next((j for j in range(i, n) if values[j] == 0), None)
            if zero is not None and not any(i <= j <= zero for j in plain):
                options.append((2 + zero - i + best[zero + 1][0], ('block', zero - i + 1)))
            best[i] = min(options, key=lambda o: o[0])
        starts = [(best[0][0], None)]
        if cell is not None:
            starts = [(2 + best[0][0], ('ldm', 0))] + [(len(self.stc(cell, k)) + k + best[k][0], ('stc', k)) for k in (1, 2) if k <= n]
        first = min(starts, key=lambda o: o[0])[1]
        out, i = ([first], first[1]) if first else ([], 0)
        while i < n:
            out.append(best[i][1])
            i += best[i][1][1]
        return out

    def expand(self, op, operand, address):
        """Macros, AT, TEXT and the like stand for several instructions each."""
        if op in self.macros:
            out = []
            first, _, second = operand.partition(',')
            if not any('\\2' in line for line in self.macros[op]):
                first = operand
            for line in self.macros[op]:
                words = line.replace('\\1', first.strip()).replace('\\2', second.strip()).split(None, 1)
                for small in self.expand(words[0], words[1].strip() if len(words) > 1 else '', address):
                    out.append(small)
                    if small[0] != 'WAYS':              # (which makes no code)
                        address += len(self.encode(*small[:2], False, address))
            return out
        if op == 'AT':
            self.here = self.value(operand, False)
            return [('LML', f'#<{operand},#>{operand}')]
        if op == 'IMAGE':                                   # rows with MAR pointed anew for each: see the top
            to, name = [part.strip() for part in operand.split(',', 1)]
            row, out, at = IMAGE_ROW, [], 0
            if name.startswith('"'):
                data, row = name[1:-1].replace('\\b', '\b').replace('\\e', '\x1b').replace('\\l', '\r\n').replace('\\0', '\0').encode(), TEXT_ROW
            else:
                data = open(os.path.join(self.folder, name), 'rb').read()
            while at < len(data):
                longest = min(at + row, len(data))
                while longest - at + data[at:longest].count(0) > row + 2:     # (a 0 costs a byte more: it ends a block)
                    longest -= 1
                zeros = [i for i in range(at, longest) if data[i] == 0]
                end = zeros[-1] + 1 if zeros else longest
                if end == len(data) and not zeros:          # the file's end may not get a 0: single STIs, 2 bytes each
                    end = min(end, at + row // 2)
                out += [('LML', f'#<{to}+{at},#>{to}+{at}')] + store_text(data[at:end])
                if not zeros and end - at == row:
                    out.append(('STI', '#0'))
                at = end
            return out
        if op == 'PUSH':
            return [('STA', f'({operand})'), ('INC', operand)]
        if op == 'WORD':
            text = re.match(r'"(.*)"\s*(?:,\s*(\w+))?$', operand)
            self.symbols['T_' + (text[2] or re.sub(r'\W', '', text[1]))] = self.token
            self.token += 1
            return store_text([ord(c) for c in text[1][:-1]] + [ord(text[1][-1]) + 128])
        if op == 'TEXT':
            if operand.startswith('"'):
                text = operand[1:-1].replace('\\r', '\r').replace('\\n', '\n').replace('\\0', '\0').encode()
            else:
                text = open(os.path.join(self.folder, operand), 'rb').read()
            return store_text(text)
        if op == 'BYTES':
            return [('STI', '#' + byte.strip()) for byte in operand.split(',')]
        if op == 'SEND':
            text = operand[1:-1].replace('\\r', '\r').replace('\\n', '\n')
            out, last = [], None
            for i, c in enumerate(text):
                if i % 16 == 0:
                    wait = address + sum(len(self.encode(*small, False, address)) for small in out)
                    out += [('LDA', 'LSR'), ('AND', '#$20'), ('JZ', f'{wait}=')]            # (long: how long it is has to be known here)
                    last = None
                out += ([] if c == last else [('LDA', f"#'{c}'" if 32 < ord(c) < 127 and c not in "';" else f'#{ord(c)}')]) + [('STA', 'RBR')]
                last = c
            return out
        if op == 'PACK':                                    # the listing shows what each pair is
            return [(o, n, self.pair_note(n)) for o, n in store_text(self.packed[operand])]
        if op == 'PAIRS':
            return store_text([pair[int(operand) - 1] for pair in self.pairs])
        return [(op, operand)]

    def pair_note(self, operand):
        """For the listing: the two characters that a packed byte stands for."""
        if operand[0] != '#' or not operand[1:].isdigit() or int(operand[1:]) < 128:
            return ''
        return '   ; ' + ''.join(chr(c) if 32 < c < 127 else f'<{c}>' for c in self.pairs[int(operand[1:]) - 128])

    def run(self, final):
        """Go through the program once. Returns the listing, a list of
        (address, bytes, text, kind), where kind is 'source' for a line as written and
        'made' for an instruction that a macro, AT, TEXT, WORD, PACK or PAIRS turned into.

        A row of STI lines, with the LDM before it if there is one, waits in row until it
        ends: at a label, or at any other instruction. Then it goes in the shortest way."""
        address, out = 0, []
        owner, where = [], (-1, -1)                     # for each line of out: (the source's line, which of its instructions)
        self.jumps = {}                                 # {a jump: (its address, where it goes, as written)}
        self.together = {}                              # {a row's first instruction: its last}, each as owner has it
        self.unit_op = {}

        def add(entry):
            out.append(entry)
            owner.append(where)
        in_macro = False
        parts, card = None, False                       # between SQUEEZE or CARD and ENDS: [[where in RAM, its bytes]]. card: it is CARD
        self.here, self.token = 0, 128
        self.ways_of, ways_here = {}, []                # {a DISP, by its place in flow: the labels that WAYS gave it}
        self.flow, self.label_at, self.alias = [], {}, {}       # for find_forms: every instruction, where in it each label
        seen = set()                                    #   stands, and the other names of labels. seen: the labels so far
        row = []                                        # (operand, where its line is in out)
        self.rows, self.row_values = {}, {}             # by a row's first instruction, as owner has it: a piece may move

        def flush():
            nonlocal address
            if not row:
                return
            stores = row[1:] if row[0][2] else row
            cell = None
            if row[0][2]:                               # it begins with LDM
                cell = self.written_cell(row[0][0], final, 'STI') if stores else self.cell(row[0][0], final)
            values = [self.byte(operand[1:], final, 'STI') for operand, _, _ in stores]
            self.together[owner[row[0][1]]] = owner[row[-1][1]]
            name = owner[row[0][1]]
            chosen = self.pieces(values, cell, self.plain.get(name, ()))
            self.rows[name] = chosen
            self.row_values[name] = values

            def put(where, code):
                nonlocal address
                _, _, text, kind = out[where]
                out[where] = (address, code, text, kind)
                address += len(code)
            at = 0
            for kind, n in chosen:
                if kind in ('ldm', 'stc'):
                    put(row[0][1], [code_of('LDM cell'), cell] if kind == 'ldm' else self.stc(cell, n))
                for i in range(n):                      # the first byte of a block has the block's code before it
                    lead = [code_of('STI #n')] if kind == 'sti' else [code_of('block')] if kind == 'block' and i == 0 else []
                    put(stores[at + i][1], lead + [values[at + i]])
                at += n
            row.clear()

        self.place_order, self.place_at = [], {}
        self.packed_in = 0                              # the bytes that spread put into gaps
        self.skipped = 0                                # the bytes that ORG went over
        self.gaps, self.sizes, starts = {}, {}, {}     # for fit: each PLACE's unused bytes, each LOOSE piece's size
        ends, ending = {last: first for first, last in self.loose.items()}, []
        for number in self.order():
            part, put_in = None, False
            if type(number) is tuple:                   # (laid out) a step of lay_out's plan: see there
                what, where, more = number
                if what == 'pad':                       # what is left of a place: up to this address
                    flush()
                    if more < address and self.strict:
                        raise SystemExit(f'${address:04X}: {address - more} bytes more than the place before ${more:04X} has room for')
                    if more > address:
                        add((address, [0xFF] * (more - address), '', 'pad'))
                        address = more
                    continue
                number, part, put_in = (-1, None, True) if what == 'made' else (where, more, False)
                line = more if put_in else self.lines[number]
            else:
                line = self.lines[number]
            if not put_in:
                where = (number, -1)
            code = strip_comment(line)
            first = code.split()[:1]
            if self.pieces_of and first in (['PLACE'], ['LOOSE']):      # (laid out) lay_out saw to what stands where
                flush()
                self.flow.append((None, 'PLACE', ''))   # (a piece may run on into another, and here it cannot be told which)
                add((address if self.plan else None, [], line, 'source'))
                continue
            if number in ends:                          # (a piece's last line is done when the next line begins)
                self.sizes[ends[number]] = None
                ending.append(ends[number])
            for piece in ending[:]:
                if number != self.loose[piece]:
                    flush()
                    self.sizes[piece] = address - starts[piece]
                    ending.remove(piece)
            if first == ['LOOSE']:                      # the lines that follow are somewhere else, or right here
                flush()
                if not self.jumped_away(out):
                    raise SystemExit(f'LOOSE at ${address:04X}: the instruction before it runs on into this piece')
                add((starts.get(number) if number in self.fitted else None, [], line, 'source'))
                continue
            if number - 1 in self.loose:                # a piece's first line, wherever the piece is
                flush()
                if not self.jumped_away(out):
                    raise SystemExit(f'at ${address:04X}: the instruction before a LOOSE piece runs on into it')
                starts[number - 1] = address
                for i in range(len(out) - 1, -1, -1):   # the LOOSE line in the listing says where its piece went
                    if out[i][2] is self.lines[number - 1]:
                        out[i] = (address if number - 1 in self.fitted else None,) + out[i][1:]
                        break
            if in_macro or first == ['MACRO']:      # a macro's own lines make no code here
                in_macro = first != ['ENDM']
                add((None, [], line, 'source'))
                continue
            constant = re.match(r'^(\w+)\s*=\s*(\S+)', code)
            self.symbols['HERE'] = self.here
            if constant:
                self.symbols[constant[1]] = self.value(constant[2], final)
                self.alias[constant[1]] = constant[2]
                add((None, [], line, 'source'))
                continue
            if first == ['RETURNS']:                    # the ways back: see share
                a, b = (self.value(part.strip(), final) for part in code.split(None, 1)[1].split(','))
                add((None, [], line, 'source'))
                self.returns += [cell for cell in range(a, b, 2) if cell not in self.returns]
                for cell in range(a, b, 2):
                    if self.pairs_of.get(cell):
                        add((None, [], f'; ${cell:02X}: ' + ' '.join(self.pairs_of[cell]), 'made'))
                continue
            if first in (['PREFIX'], ['OTHERS']):       # see others: they are done with
                add((None, [], line, 'source'))
                continue
            if first == ['TWINS']:                      # labels that do the same: see aim
                names = [part.strip() for part in code.split(None, 1)[1].split(',')]
                self.twins.setdefault(names[0], [names[0]]).extend(names[1:])
                add((None, [], line, 'source'))
                continue
            if first == ['WITHIN']:                     # routines that a program which is not machine code calls from here: see share
                flush()
                self.flow += [(None, 'WITHIN', name.strip()) for name in code.split(None, 1)[1].split(',')]
                add((None, [], line, 'source'))
                continue
            if first == ['WAYS']:                       # where the next DISP can go: see share
                ways_here += [part.strip() for part in code.split(None, 1)[1].split(',')]
                add((None, [], line, 'source'))
                continue
            label = re.match(r'^(\w+):', code)
            if label:
                flush()
                if not part or part[0] == 0:            # (laid out: the line's later instructions are not at its label)
                    if label[1] in seen:
                        raise SystemExit(f'the label {label[1]} is there twice')
                    if label[1] in self.alias:          # (the constant would quietly become the label's address)
                        raise SystemExit(f'{label[1]} is a label and a constant too')
                    seen.add(label[1])
                    self.symbols[label[1]] = address
                    self.label_at[label[1]] = len(self.flow)
                code = code[label.end():]
            words = code.split(None, 1)
            if not words:
                add((address if label else None, [], line, 'made' if put_in else 'source'))
                continue
            op, operand = words[0], words[1].strip() if len(words) > 1 else ''
            if op == 'PLACE':                           # leave bytes unused, up to the next place
                flush()
                if not self.jumped_away(out):
                    raise SystemExit(f'PLACE at ${address:04X}: the instruction before it runs on into the unused bytes')
                # (Before the addresses settle, a place can be pushed past 8K: by LOOSE pieces that stand where they
                #   are written until fit moves them, or by jumps and blocks that are longer than they will be.
                #   That is an error only if it is still so at the end)
                fitted = self.loose and self.fitted and address < PLACES_END     # (past 8K: see above)
                pad = to_place(address if self.strict or fitted else address % PLACES_END)
                self.gaps[number], self.place_at[number] = pad, address
                self.place_order.append(number)
                add((address, [0xFF] * pad, line, 'pad'))
                address += pad
                continue
            if op in ('ORG', 'FILL'):                       # so many bytes that do nothing, or that are all the same
                flush()
                to = self.value(operand, final) if op == 'ORG' else self.size
                if to < address and self.strict:
                    raise SystemExit(f'ORG {operand}: the code before it already goes to ${address:04X}')
                pad = max(0, to - address)
                self.skipped += pad if op == 'ORG' else 0
                self.flow += [(None, op, '')] if op == 'FILL' else []
                fill = [code_of('op A', FUNCTION['OR'])] if op == 'ORG' else [self.value(o.strip(), final) for o in operand.split(',')]
                add((address, (fill * pad)[:pad], line, 'pad'))
                address += pad
                continue
            if op == 'SQUEEZE':
                flush()
                parts, squeeze_to = [], self.value(operand, final)
                add((address, [], line, 'source'))
                continue
            if op == 'CARD':
                flush()
                self.here, card = self.value(operand, final), True
                parts = [[self.here, bytearray()]]
                add((address, [], line, 'source'))
                continue
            if op == 'ENDS' and card:                   # nothing of it is in the ROM
                self.card, card = bytes(parts[0][1]), False
                self.symbols['CARDSUM'] = zlib.crc32(self.card) & 0xFFFF
                parts = None
                add((address, [], line, 'source'))
                continue
            if op == 'ENDS':
                self.flow.append((None, 'LML', '#0'))   # (MAR is somewhere else now)
                address = self.spread(parts, squeeze_to, out, add, address, final)
                parts = None
                add((address, [], line, 'source'))
                continue
            if op in ('TEXT', 'SEND') and operand.startswith('"'):    # its quotes may hold a semicolon
                found = re.search(r'"(?:[^"\\]|\\.)*"', line)
                operand, rest = found[0], line[found.end():].strip()
                if rest and rest[0] != ';':
                    raise SystemExit(f'{line.strip()}: the text ends at its second quote, and more comes after it')
            instructions = self.expand(op, operand, address)
            if op in ('STI', 'TEXT', 'WORD', 'BYTES', 'PACK', 'PAIRS') or op in self.counted:   # each of these stores at M+
                self.here += sum(i[0] == 'STI' or i[:2] == ('STA', 'M+') for i in instructions)
            whole = instructions == [(op, operand)]
            start, stop = part or (0, len(instructions))        # (laid out: only so many of them stand here)
            if not whole and start == 0:
                add((address if not row else None, [], line, 'source'))
            for which in range(start, stop):
                small_op, small_operand, *note = instructions[which]
                if small_op == 'WAYS':                  # (out of a macro)
                    ways_here += [part.strip() for part in small_operand.split(',')]
                    continue
                if not put_in:
                    where = (number, which)
                    self.unit_op[where] = small_op, small_operand
                text = line if whole else f'{small_op} {small_operand}' + ''.join(note)
                if where in self.why:
                    text = f'{text:47} ; ({self.why[where]})'
                if ways_here:
                    if small_op not in ('DISP', 'LMPD', 'NXD'):
                        raise SystemExit(f'WAYS stands just before a DISP, not before {small_op} {small_operand}'.rstrip())
                    self.ways_of[len(self.flow)], ways_here = ways_here, []
                if parts is not None:
                    if small_op == 'LML' and card:          # further up in the one row, with zeros between
                        if op != 'AT' or self.here < parts[0][0] + len(parts[0][1]):
                            raise SystemExit(f'{line.strip()}: between CARD and ENDS an AT can only go up')
                        parts[0][1].extend(bytes(self.here - parts[0][0] - len(parts[0][1])))
                    elif small_op == 'LML':
                        to = self.here if op == 'AT' else 0
                        if not parts or not 0 <= to - parts[-1][0] - len(parts[-1][1]) < 64:
                            parts.append([to, bytearray()])
                        parts[-1][1].extend(bytes(to - parts[-1][0] - len(parts[-1][1])))
                    elif small_op == 'STI':
                        parts[-1][1].append(self.byte(small_operand[1:], final, 'STI'))
                        text = f'{text:47} ; ${sum(map(int, (parts[-1][0], len(parts[-1][1]) - 1))):04X}: {parts[-1][1][-1]:02X}'
                    else:
                        raise SystemExit(f'{small_op} {small_operand}: between SQUEEZE or CARD and ENDS only what stores bytes')
                    self.flow += [(None, 'SQUEEZED', small_operand)] if '@' in small_operand or small_operand.startswith('#R_') else []       # (share looks for each #@ and #R_)
                    add((None, [], text, 'made' if not whole else 'source'))
                    continue
                self.flow.append((where, small_op, small_operand))
                add((None, [], text, 'made' if put_in or not whole else 'source'))
                if small_op == 'STI':
                    row.append((small_operand, len(out) - 1, False))
                    continue
                flush()
                if small_op == 'LDM':
                    row.append((small_operand, len(out) - 1, True))
                    continue
                made = self.encode(small_op, small_operand, final, address, where)
                if small_op in CONDITION and small_operand[-1] != '=':
                    self.jumps[where] = address, small_operand
                out[-1] = (address, made, text, out[-1][3])
                address += len(made)
        flush()
        for piece, size in self.sizes.items():
            if size is None:
                self.sizes[piece] = address - starts[piece]
        self.end = address
        if address > self.size and self.strict:
            raise SystemExit(f'{address} bytes: {address - self.size} too many')
        self.owner = owner                              # and how many bytes each instruction came to
        self.units = {key: len(code) for key, (_, code, _, _) in zip(owner, out) if key in self.unit_op}
        return out

    def spread(self, parts, to, out, add, address, final):
        """ENDS: pack the parts, and store the packed bytes at to and up. Every PLACE's unused bytes get what fits there: MAR is pointed, a row of
        bytes, and a jump to the next. What is left over stands here, at address. Returns the address after that.

        Packing takes a while, so it waits until the bytes are the same twice in a row. Until then so many bytes of $FF stand for them.

        The bytes can hold addresses of code that comes after them, and those move when the packed bytes become fewer or more. So at the end, when self.tail is
        not None, what stands here never becomes shorter: LMH A fills it up, which does nothing here."""
        parts = tuple((at, bytes(data)) for at, data in parts)
        for (at, data), (then, _) in zip(sorted(parts), sorted(parts)[1:]):
            if at + len(data) > then and self.strict:
                raise SystemExit(f'SQUEEZE: what starts at ${at:04X} runs over ${then:04X}, where something else is stored')
        now = final and parts == self.last_parts and squeeze.pack(parts)
        self.last_parts = parts
        if now:
            self.packed_size = len(now)
        data = now or bytes([255]) * (self.packed_size or sum(len(data) for _, data in parts) // 2)
        jump = code_of('Jcc label', CONDITION['JMP'])

        def row(at, room):
            """So many of the bytes from data[at] on as go into room: (how many, their code)."""
            here = to + at
            code = [code_of('LML #n,#p'), here & 255, here >> 8]
            end, good = at, None
            while end < len(data):                      # each time round: a block, up to a 0
                zero = data.find(0, end)
                stop = len(data) if zero < 0 else zero + 1
                left = room - len(code) - 1
                if zero >= 0 and stop - end <= left:
                    code += [code_of('block'), *data[end:stop]]
                    end = stop
                    good = end, list(code)
                    continue
                stop = min(stop, end + left - 1)        # the last block gets a 0, which the next row puts its first byte over
                if stop > end:
                    good = stop, code + [code_of('block'), *data[end:stop], 0]
                break
            return good or (at, [])
        at, last = 0, None                              # last: where the jump is that has to go to the next row
        for i, (gap, pad, text, kind) in enumerate(out):
            if kind != 'pad' or not text.strip().startswith('PLACE') or len(pad) < 12:
                continue
            end, code = row(at, len(pad) - 3)
            if end == at:
                continue
            if last is None:
                add((address, [jump, gap >> 8, gap & 255], f'JMP ${gap:04X}', 'made'))
            else:
                out[last][1][out[last][3] + 1:out[last][3] + 3] = [gap >> 8, gap & 255]
            out[i] = gap, code + [jump, 0, 0] + pad[len(code) + 3:], text, len(code)
            at, last = end, i
        here = address + 3 * (last is not None)
        if last is not None:
            out[last][1][out[last][3] + 1:out[last][3] + 3] = [here >> 8, here & 255]
            for i, (gap, pad, text, kind) in enumerate(out):
                if type(kind) is int:
                    out[i] = gap, pad, text, 'packed'
                    self.packed_in += kind + 3
        end, code = row(at, 1 << 20)
        if self.tail is not None:
            if now:
                self.tail = max(self.tail, len(code))
            code = code[:self.tail or None]             # (while they are $FF it does not matter which)
            code += [code_of('LMH A')] * (self.tail - len(code))
        add((here, code, f'{len(data)} bytes, packed, are stored from ${to:04X} on: {len(data) - at} of them here', 'made'))
        return here + len(code)

    # ---- which form: see FORMS, at the top

    @staticmethod
    def touches_mar(op, operand):
        """What an instruction does with the low half of MAR: 'uses' it as it was before, or 'sets' it
        without looking, or None, neither. '?' : it cannot be told what it does."""
        if op in ('PLACE', 'CODE', 'FILL', 'WITHIN'):
            return '?'
        if op in ('STI', 'INM', 'DISP', 'LMP', 'LMPD', 'LMPA') or operand == 'M+' or operand.startswith('M+,'):
            return 'uses'
        if op in CONDITION or op == 'LMH' or op != 'LML' and (operand == 'A' or operand[:1] == '#'):
            return None
        return 'sets'                                   # it names a cell, or it is LML, CALL or RET

    def follow(self, start):
        """Go every way that the program can from the instruction after start, until MAR is set again.
        Returns None if nothing on the way uses MAR, or else why the cell's form has to stay."""
        def goes_to(name):                              # a label, or another name for one
            while name in self.alias and name not in self.label_at:
                name = self.alias[name]
            return self.label_at.get(name)
        todo, seen = [start + 1], set()
        while todo:
            i = todo.pop()
            if i in seen:
                continue
            seen.add(i)
            if i >= len(self.flow):
                return 'cannot tell: the program ends'
            _, op, operand = self.flow[i]
            what = self.touches_mar(op, operand)
            if what == 'uses':
                return f'a cell, not a register: {op} {operand}'.rstrip() + ' uses MAR'
            if what == '?':
                return f'a cell, not a register: cannot tell what {op} does with MAR'
            if what == 'sets':
                continue
            if op in CONDITION:
                to = goes_to(operand.rstrip('= '))
                if to is None:
                    return f'a cell, not a register: cannot tell where {op} {operand} goes'
                todo.append(to)
            if op != 'JMP':
                todo.append(i + 1)
        return None

    # ---- the ways back

    def share(self):
        """Give every routine whose R_X the source does not name a pair of the cells that RETURNS names.

        A pair is in use from CALL X, which writes it, until RET X, which reads it. So if CALL W can
        happen in between, W needs another pair. To find that out:

          ways   where the program can go from each instruction: on, to a jump's label, and at a CALL
                 both over it, to where it comes back to, and into it. (Into it, for a routine may
                 jump out and never come back.) DISP can go to the labels that WAYS gives it, or
                 without WAYS to any that the source has a #@ for.
                 RET ends a way. A jump to a number, or CODE, may go anywhere: it cannot be told, and a
                 routine that comes to one shares with nobody.
          STI #R_X, in SQUEEZE too, says that a byte-code calls X, by storing the way back itself. That is a call at a time when no other routine is under way.
          inside the instructions that X can be under way at: those that can be reached from a CALL X, and
                 from which RET X can be reached with no other CALL X on the way. (Unless X calls itself, which it may if
                 the source names its R_X, and keeps the ways back on a stack.)
          meets  the routines called inside X, those called inside them, and so on."""
        flow, names = self.flow, {}                     # names: {a routine: its RETs and its CALLs}
        for i, (_, op, operand) in enumerate(flow):
            if op in ('CALL', 'RET'):
                names.setdefault(re.split('[,/]', operand)[0].strip(), {'CALL': [], 'RET': []})[op].append(i)
            elif op in ('STI', 'SQUEEZED') and operand.startswith('#R_') and operand[3:] in self.label_at:         # a byte-code calls it: see below
                names.setdefault(operand[3:], {'CALL': [], 'RET': []})['CALL'].append(i)
        for i, (_, op, operand) in enumerate(flow):
            if op == 'WITHIN' and operand in names:
                names[operand]['CALL'].append(i)
        mine = [name for name in names if 'R_' + name not in self.alias]
        self.meets = {}
        if not mine or not self.returns:
            return

        def goes_to(name):
            while name in self.alias and name not in self.label_at:
                name = self.alias[name]
            return self.label_at.get(name)
        placed = {m[1] for _, _, operand in flow for m in re.finditer(r'@(\w+)', operand)}      # (what macros say is written out in flow)
        places = {goes_to(name) for name in placed}
        for i, given in self.ways_of.items():           # O_* is every one of those that starts with O_
            self.ways_of[i] = [name for g in given for name in (sorted(p for p in placed if p.startswith(g[:-1])) if g.endswith('*') else [g])]
        ways, into, lost = [], {}, set()                # lost: it cannot be told where these go
        for i, (_, op, operand) in enumerate(flow):
            to = [] if op == 'RET' or op == 'JMP' or op in ('DISP', 'LMPD') and not operand else [i + 1]        # (NXD goes on, too, once in 256 times)
            if op in CONDITION:
                to.append(goes_to(operand.rstrip('= ')))
            elif op in ('DISP', 'LMPD', 'NXD'):
                to += [goes_to(name) for name in self.ways_of[i]] if i in self.ways_of else places
            elif op == 'CALL':
                routine, _, then = operand.partition(',')
                routine, _, entry = routine.partition('/')
                into[i] = goes_to(entry or routine)
                to = [goes_to(then) if then else i + 1, into[i]]
            elif op == 'WITHIN':
                if goes_to(operand) is None:
                    raise SystemExit(f'WITHIN: there is no label {operand}')
                to.append(goes_to(operand))
                if operand in names:
                    into[i] = goes_to(operand)
            elif op in ('STI', 'SQUEEZED') and operand.startswith('#R_') and operand[3:] in names:
                into[i] = goes_to(operand[3:])          # (not a way from here: these bytes are only stored here. But they say that somebody calls it)
            if i in self.ways_of and None in to:
                raise SystemExit('WAYS: there is no label ' + ', '.join(n for n in self.ways_of[i] if goes_to(n) is None))
            if op in ('CODE', 'FILL', 'PLACE') or None in to or i + 1 in to and i + 1 == len(flow):
                lost.add(i)
            ways.append([t for t in to if t is not None and t < len(flow)])
        come = [[] for _ in flow]                       # the same ways, backwards
        for i, to in enumerate(ways):
            for t in to:
                come[t].append(i)

        def reach(start, ways, stop=()):
            seen, todo = set(), list(start)
            while todo:
                i = todo.pop()
                if i not in seen:
                    seen.add(i)
                    todo += [t for t in ways[i] if t not in stop]
            return seen
        inside = {}
        for name, at in names.items():
            entries = [into[i] for i in at['CALL'] if into[i] is not None]
            # a CALL X that X itself does before its RET X is no end of the way back: what comes before it is inside X too
            nested = set()
            if name not in mine:
                seen = reach(entries, ways)
                nested = {i for i in at['CALL'] if i in seen and reach([t for t in ways[i] if t not in entries], ways, entries) & set(at['RET'])}
            inside[name] = reach(at['RET'] + sorted(lost), come, set(at['CALL']) - nested) & reach(entries, ways)
        called = {i: name for name, at in names.items() for i in at['CALL']}
        self.meets = {name: {called[i] for i in inside[name] if i in called} for name in names}
        while True:
            more = {name: met.union(*[self.meets[other] for other in met]) for name, met in self.meets.items()}
            if more == self.meets:
                break
            self.meets = more
        for name in mine:                               # (one whose R_X the source names may see to it by itself, with a stack)
            if name in self.meets[name]:
                raise SystemExit(f'{name} can be called while it is under way, and it has only one way back')

        vague = {name for name in names if inside[name] & lost}         # it cannot be told what is called inside
        for name in names:                                              #   these, nor so inside those that call them:
            if name in vague or self.meets[name] & vague:               #   they share with nobody
                self.meets[name] = set(names) - {name}

        apart = lambda a, b: a in self.meets[b] or b in self.meets[a]
        for name in sorted(mine, key=lambda n: -sum(apart(n, other) for other in names)):       # the ones that meet most first
            cell = next((c for c in self.returns if not any(apart(name, other) for other in self.pairs_of.get(c, ()))), None)
            if cell is None:
                raise SystemExit(f'RETURNS: {len(self.returns)} pairs are too few. {name} meets {", ".join(sorted(self.meets[name]))}')
            self.pairs_of.setdefault(cell, []).append(name)
            self.symbols['R_' + name] = cell

    def find_forms(self):
        """Every LDA, STA and XOR of a register that may be the short one: nothing sees that MAR is
        somewhere else after it. self.why says of the others why not, for the listing."""
        self.free, self.why = set(), {}
        for i, (key, op, operand) in enumerate(self.flow):
            if op not in MOVES_ON or not operand or operand in ('A', 'M+') or operand[0] in '(#' or operand[-1] in '+=':
                continue
            if not register(f'{op} cell', self.cell(operand, True)):
                continue
            why = self.follow(i)
            if why:
                self.why[key] = why
            else:
                self.free.add(key)

    def near(self):
        """The jumps that can be short, by where the last run put everything: the page of a short jump
        is the one that its own second byte is in."""
        out = set()
        for key, (address, operand) in self.jumps.items():
            if key not in self.stay_long and address + 1 >> 8 == self.aim(operand, address, True) >> 8:
                out.add(key)
        return out

    def ends_away(self, line):
        """Is this line of the source a jump away, or a macro that ends with one?"""
        words = re.sub(r'^\w+:', '', strip_comment(line)).split(None, 1)
        if words and words[0] in self.macros:
            operand = words[1].strip() if len(words) > 1 else ''        # (it can matter: LMPD jumps away, and LMPD JNZ may not)
            return bool(self.macros[words[0]]) and self.ends_away(self.macros[words[0]][-1].replace('\\1', operand))
        return self.jumped_away([(0, [0], strip_comment(line), '')]) if words else False

    @staticmethod
    def carded(lines):
        """(each line's words, whether it stands from CARD to ENDS: such a line makes no byte of the ROM)"""
        words, cards, card = [strip_comment(line).split() for line in lines], [], False
        for w in words:
            card = card or w[:1] == ['CARD']
            cards.append(card)
            card = card and w[:1] != ['ENDS']
        return words, cards

    def each(self, lines):
        """After a line LOOSE EACH: put in the LOOSE before every piece that has none."""
        out, on, ended, in_macro = [], False, False, False
        for line, words, card in zip(lines, *self.carded(lines)):
            if card:
                out.append(line)
                continue
            if words == ['LOOSE', 'EACH']:
                on = ended = True
                continue
            in_macro = in_macro or words[:1] == ['MACRO']
            if on and words and not in_macro and words[0] not in ('RETURNS', 'TWINS', 'PREFIX', 'OTHERS') and not re.match(r'^\w+\s*=', line):
                if words[0] in ('LOOSE', 'PLACE'):
                    ended = False
                elif ended:
                    out.append('        LOOSE')
                    ended = False
                ended = ended or self.ends_away(line)
            in_macro = in_macro and words[:1] != ['ENDM']
            out.append(line)
        return out

    def find_loose(self):
        """The LOOSE pieces: each runs from the line after LOOSE to its first jump away."""
        found = {}
        for number, line in enumerate(self.lines):
            if strip_comment(line).split() == ['LOOSE']:
                for last in range(number + 1, len(self.lines)):
                    if strip_comment(self.lines[last]).split()[:1] in (['LOOSE'], ['PLACE'], ['MACRO']):
                        break
                    if self.ends_away(self.lines[last]):
                        found[number] = last
                        break
                if number not in found:
                    raise SystemExit(f'LOOSE, line {number + 1} of what is assembled: the piece has no jump away to end it')
        return found

    def more_loose(self, lines):
        """In a source that names its places, a label right after a jump away begins a piece of its own, as if LOOSE stood before it."""
        if not any(strip_comment(line).split()[:1] == ['PLACE'] and len(strip_comment(line).split()) > 1 for line in lines):
            return lines
        out, over, in_macro = [], False, False
        for line in lines:
            words = strip_comment(line).split()
            if over and not in_macro and re.match(r'\w+:', line):
                out.append('        LOOSE')
            out.append(line)
            in_macro = words[:1] == ['MACRO'] or in_macro and words[:1] != ['ENDM']
            if words and not in_macro:
                over = words[0] != 'ENDM' and self.ends_away(line)
        return out

    def find_pieces(self):
        """For a source that names its places, PLACE with a byte: every piece, as (its PLACE or
        LOOSE line, the byte as written or None, its last line, whether that is a jump away).
        For any other source, nothing."""
        words = [strip_comment(line).split() for line in self.lines]
        heads = [n for n, w in enumerate(words) if w[:1] in (['PLACE'], ['LOOSE'])]
        if not any(words[n][0] == 'PLACE' and len(words[n]) > 1 for n in heads):
            return []
        pieces, inside = [], set()
        for head, after in zip(heads, heads[1:] + [len(self.lines)]):
            what = f'{" ".join(words[head])}, line {head + 1} of what is assembled'
            if words[head] == ['PLACE']:
                raise SystemExit(f'{what}: where one PLACE names its place, each has to')
            after = next((n for n in range(head + 1, after) if words[n][:1] == ['MACRO']), after)
            last = next((n for n in range(head + 1, after) if self.ends_away(self.lines[n])), None)
            away = last is not None
            if not away:                                # it runs on into the next place
                if words[head][0] == 'LOOSE':
                    raise SystemExit(f'{what}: the piece has no jump away to end it')
                last = max((n for n in range(head + 1, after) if words[n] and not re.match(r'^\w+\s*=', self.lines[n])), default=head)
            pieces.append((head, ' '.join(words[head][1:]) or None, last, away))
            inside.update(range(head, last + 1))
        in_macro, (_, cards) = False, self.carded(self.lines)
        for n, line in enumerate(self.lines):           # and nothing else may make a byte
            in_macro = in_macro and words[n - 1][:1] != ['ENDM'] or words[n][:1] == ['MACRO']
            if words[n] and n not in inside and not in_macro and not cards[n] and words[n][0] not in ('RETURNS', 'TWINS', 'PREFIX', 'OTHERS') and not re.match(r'^\w+\s*=\s*\S+', strip_comment(line)):
                raise SystemExit(f'line {n + 1} of what is assembled is in no piece: {line.strip()}')
        return pieces

    def lay_out(self):
        """Give each piece its bytes of the ROM, from how long the last run found each instruction
        to be. Returns whether anything is somewhere else than before.

        A piece is cut only between two instructions, and not inside a row of STI. What is
        left between two such cuts is a lump. Each PLACE's piece goes to its place, as many
        lumps as fit. What does not fit, and the LOOSE pieces, then go in, the longest first:
        whole where one fits, into the place it fills best, and otherwise as much as fits
        into the place with most room (with --tight: where the least is lost, see tightest), with a jump to the rest. The rest goes into the same page
        if it fits there whole, for then the jump to it is a short one. A piece with a lump that
        then finds no place big enough goes before all the others, and it is done again.

        The plan is the steps of run, in the order of the ROM:
            ('line', n, None)               line n of the source, as it is
            ('part', n, (first, end))       only those of the instructions that line n makes
            ('made', where, text)           a line that was put in: a jump, or the label it goes to
            ('pad', where, address)         the bytes up to that address are not used
        where is (line, instruction), as run keeps for every line of the listing: so the listing
        can be put back in the order of the source, with what was put in at its place."""
        made_by = {}                                    # how many instructions each line makes
        for n, which in self.units:
            made_by[n] = max(made_by.get(n, 0), which + 1)
        pages = {}                                      # {a LOOSE piece's first line: the page that it asks for}
        fixed, loose = {}, []                           # the pieces, each as lumps: ([lines and instructions], bytes)
        for head, place, last, away in self.pieces_of:
            lumps, lump, size, until = [], [], 0, None
            page = None
            if place is not None and self.lines[head].split()[0] == 'LOOSE':        # LOOSE $10: a place in that page
                page, place = -1 if place.strip() == 'WHOLE' else self.value(place, True), None    # (LOOSE WHOLE: in any page)
            for n in range(head + 1, last + 1):
                lump += [n] if n not in made_by else []         # a label or a comment stays with what follows it
                for unit in ((n, which) for which in range(made_by.get(n, 0))):
                    lump.append(unit)
                    size += self.units[unit]
                    until = self.together.get(unit, until)
                    if until in (unit, None):
                        lumps.append((lump, size))
                        lump, size, until = [], 0, None
            if place is None:
                loose.append((head, [head], lumps, None))
                if page is not None:
                    pages[head] = page
                continue
            address = self.place(place)
            if address in fixed:
                raise SystemExit(f'PLACE {place}: it is named twice')
            fixed[address] = head, lumps, away
        order = sorted(fixed)                           # the places, by their addresses
        room = {b: (order[i + 1] if i + 1 < len(order) else self.size) - b for i, b in enumerate(order)}
        reach = dict(room)                              # (room grows below, for a program that is too big on the way)
        hurry = []                                      # the pieces that go first, by their first lines
        while True:
            content, made, cuts = {b: [fixed[b][0]] for b in order}, {}, 0
            free, spot = [room[b] for b in order], {b: i for i, b in enumerate(order)}      # (by number, for max and index are quick on a list)

            def put(place, origin, lead, lumps, count):
                """The first count of the lumps go to this place, and a jump to the rest if there is a rest."""
                nonlocal cuts
                content[place] += lead + [x for lump, _ in lumps[:count] for x in lump]
                free[spot[place]] -= sum(size for _, size in lumps[:count])
                if count == len(lumps):
                    return []
                cuts += 1
                (n, which), then = content[place][-1], lumps[count][0][0]
                jump, label = (n, which + 0.5), (then, -2) if type(then) is int else (then[0], then[1] - 0.25)
                made[jump], made[label] = f'JMP ON{cuts}', f'ON{cuts}:'
                content[place].append(jump)
                free[spot[place]] -= 3
                return [(origin, [label], lumps[count:], place >> 8)]

            def fitting(lumps, bytes_):                 # how many of them go into so many bytes, with a jump after
                count, used = 0, 0
                while count < len(lumps) and used + lumps[count][1] + 3 <= bytes_:
                    used += lumps[count][1]
                    count += 1
                return count

            def tightest(lumps, most):
                """--tight: where to put the beginning of a piece that fits nowhere whole. Not where the most room is, but where the
                least is lost for each byte that goes in: the jump to the rest, and what stays empty behind it."""
                sums = list(itertools.accumulate(size for _, size in lumps))
                best, place = None, most
                for b, bytes_ in zip(order, free):
                    count = bisect.bisect_right(sums, bytes_ - 3)       # as in fitting
                    if count:
                        lost = (bytes_ - sums[count - 1]) / sums[count - 1]
                        if best is None or lost < best:
                            best, place = lost, b
                return place

            floating = list(loose)
            for place in order:
                head, lumps, away = fixed[place]
                total = sum(size for _, size in lumps)
                count = len(lumps) if total <= room[place] else fitting(lumps, room[place])
                if not away and total != reach[place] or not count:
                    raise SystemExit(f'PLACE {strip_comment(self.lines[head]).split(None, 1)[1]}: ' + (f'its piece is {total} bytes and runs on into the next place, '
                                     f'which is {room[place]} bytes on' if count else f'its first instruction and a jump are more than its {room[place]} bytes'))
                floating += put(place, head, [], lumps, count)
            floating.sort(key=lambda piece: (piece[0] not in pages, pages.get(piece[0], 0) < 0,      # (a page asked for, before WHOLE)
                                             piece[0] not in hurry, -sum(size for _, size in piece[2]), piece[0]))
            stuck = None
            while floating and stuck is None:
                origin, lead, lumps, page = floating.pop(0)     # page: the one that jumps to it, if it is the rest of a piece
                total = sum(size for _, size in lumps)
                most, asked = max(free), pages.get(origin, -1)
                whole = [b for b, n in zip(order, free) if n >= total and asked in (b >> 8, -1)] if most >= total else []
                if origin in pages and not whole:
                    raise SystemExit(f'line {origin + 1} of what is assembled: ' + (f'page ${pages[origin]:02X} has' if pages[origin] >= 0 else 'no place has')
                                     + f' no room for these {total} bytes')
                place = min(whole, key=lambda b: (page not in (None, b >> 8), free[spot[b]], b)) if whole else order[free.index(most)]
                if self.tight and not whole:
                    place = tightest(lumps, place)
                count = len(lumps) if whole else fitting(lumps, free[spot[place]])
                if count:
                    floating = put(place, origin, lead, lumps, count) + floating
                    continue
                left = total + sum(size for _, _, more, _ in floating for _, size in more) - sum(free)
                first = lumps[0][0][-1][0] + 1
                if left > 0 or origin in hurry and room[order[-1]] <= self.size:
                    room[order[-1]] += max(left, 0) + 64        # On the way every jump is a long one at first, so it may run on
                    stuck = -1                          #   past the end: see settle. In the end run holds it to the ROM's size
                    break
                if origin in hurry or lumps[0][1] + 3 > max(room.values()):
                    raise SystemExit(f'line {first} of what is assembled: {lumps[0][1]} bytes that cannot be parted, and no place has room for them and a jump')
                stuck = origin
            if stuck is None:
                break
            if stuck != -1:
                hurry.append(stuck)
        inside = {n for head, _, last, _ in self.pieces_of for n in range(head, last + 1)}
        plan = [('line', n, None) for n in range(len(self.lines)) if n not in inside]      # comments, names, macros: no bytes
        if order[0]:
            plan.append(('pad', (-1, 0), order[0]))
        for i, place in enumerate(order):
            for x in content[place]:
                if x in made:
                    plan.append(('made', x, made[x]))
                elif type(x) is int:
                    plan.append(('line', x, None))
                elif plan[-1][0] == 'part' and plan[-1][1] == x[0] and plan[-1][2][1] == x[1]:
                    plan[-1] = ('part', x[0], (plan[-1][2][0], x[1] + 1))
                else:
                    plan.append(('part', x[0], (x[1], x[1] + 1)))
            n, which = content[place][-1] if type(content[place][-1]) is tuple else (content[place][-1], -1)
            plan.append(('pad', (n, int(which) + 0.6), order[i + 1] if i + 1 < len(order) else self.size))
        changed = plan != self.plan
        self.plan, self.cuts = plan, cuts
        return changed

    def order(self):
        """The lines' numbers, in the order they go into the ROM: a LOOSE piece that was fitted
        before a PLACE comes just before that PLACE, and one that fitted nowhere comes after
        everything else. Its LOOSE line stays where it was. (A source that names its places
        has a plan: see lay_out. Before there is one, it is in its own order.)"""
        if self.pieces_of:
            yield from self.plan or range(len(self.lines))
            return
        to = {}
        for piece, place in self.fitted.items():
            to.setdefault(place, []).append(piece)
        moved = {n for piece in self.fitted for n in range(piece + 1, self.loose[piece] + 1)}
        for number in range(len(self.lines)):
            for piece in to.get(number, ()):
                yield from range(piece + 1, self.loose[piece] + 1)
            if number not in moved:
                yield number
        for piece in to.get(len(self.lines), ()):
            yield from range(piece + 1, self.loose[piece] + 1)

    def fit(self):
        """Move LOOSE pieces so that fewer bytes are left unused. Returns whether any was moved.

        Each PLACE ends a stretch of code, and leaves unused what the stretch lacks to the next
        place: 0 to 31 bytes, whatever the stretch's length. A piece can stand at the end of any
        stretch, or after everything else. First every piece is taken out of the stretch it is
        in. Then each stretch, the one that lacks most first, gets the pieces that fill what it
        lacks best. After that single moves are tried, and one is kept if it leaves fewer bytes
        unused. A stretch only gets what it has room for: so no piece pushes a PLACE to another
        place, and code that was written to stand in one page stays there.

        With SQUEEZE a stretch that leaves 12 bytes or more loses only 8 of them: see spread. So then a few big gaps are better than many small ones."""
        places, end = self.place_order, len(self.lines)
        index = {k: i for i, k in enumerate(places)}
        home = {p: next((k for k in places if k > p), end) for p in self.loose}
        at = dict(self.fitted) if self.fitted else dict(home)
        before = dict(at) if self.fitted else None
        body, last = [], 0                              # how many bytes each stretch holds
        for k in places:
            body.append(self.place_at[k] - last)
            last = self.place_at[k] + self.gaps[k]

        def lacks():                                    # what each stretch leaves unused
            address, out = 0, []
            for size in body:
                out.append(to_place(address + size) if address + size < PLACES_END else 1000)       # (1000: there is no such place)
                address += size + out[-1]
            return out

        def lost():                                     # what all that comes to
            return sum(min(n, 8) if n > 11 and squeezes else n for n in lacks())
        squeezes = self.last_parts is not None

        def move(p, to):
            for k, sign in ((at[p], -1), (to, 1)):
                if k != end:
                    body[index[k]] += sign * self.sizes[p]
            at[p] = to

        for p in self.loose:
            move(p, end)
        pool = sorted(self.loose, key=lambda p: (-self.sizes[p], p))
        lack = lacks()
        for i in sorted(range(len(places)), key=lambda i: -lack[i]):
            fills = {0: []}                             # {bytes: the pieces that fill just so many}, big pieces first
            for p in pool:
                for total, pieces in list(fills.items()):
                    if total + self.sizes[p] <= lack[i]:
                        fills.setdefault(total + self.sizes[p], pieces + [p])
            for p in fills[max(fills)]:
                move(p, places[i])
                pool.remove(p)
        now, found = lost(), True
        if self.pack:                                   # --pack: see anneal
            now = self.anneal(at, move, lost, places + [end], now)
        while found:
            found = False
            for p in sorted(self.loose):
                lack = lacks()
                for to in places + [end]:
                    was = at[p]
                    if to != was and (to == end or self.sizes[p] <= lack[index[to]]):
                        move(p, to)
                        less = lost()
                        if less < now:
                            lack, now, found = lacks(), less, True
                        else:
                            move(p, was)
        self.fitted = dict(at)
        return at != before

    def anneal(self, at, move, lost, homes, now):
        """--pack: look much longer for where the LOOSE pieces go. fit's own way is to give each
        stretch what fills it best and then move single pieces while that helps, which stops at
        the first arrangement that no single move betters. This shakes the arrangement: a piece
        goes somewhere else, or two change places, and a change for the worse is sometimes kept,
        less and less often as it goes on. The best arrangement seen is the one that stays.
        The same source always gives the same ROM: the dice are loaded the same way each time.
        --tries loads them in other ways too: see smallest."""
        import math
        import random
        dice, pieces = random.Random(self.dice), sorted(self.loose)
        best, best_at, heat = now, dict(at), 8.0
        for _ in range(150000):
            p = dice.choice(pieces)
            q = dice.choice(pieces) if dice.random() < 0.5 else None
            undo = [(p, at[p])] + ([(q, at[q])] if q is not None else [])
            if q is None:
                move(p, dice.choice(homes))
            elif q != p:
                to_p, to_q = at[q], at[p]
                move(p, to_p)
                move(q, to_q)
            unused = lost()
            if unused <= now or dice.random() < math.exp((now - unused) / heat):
                now = unused
                if now < best:
                    best, best_at = now, dict(at)
            else:
                for piece, back in undo:
                    move(piece, back)
            heat = max(0.3, heat * 0.99997)
        for piece in pieces:
            move(piece, best_at[piece])
        return best

    @staticmethod
    def jumped_away(out):
        """Does the last instruction always go somewhere else? A jump, RET, DISP, or CALL X,Y."""
        text = next((strip_comment(text) for _, code, text, kind in reversed(out) if code and kind not in ('pad', 'packed')), 'JMP')   # (not ORG's bytes)
        words = re.sub(r'^\w+:', '', text).replace('+ ', '', 1).split(None, 1)
        operand = words[1] if len(words) > 1 else ''
        return words[0] in ('JMP', 'RET') or words[0] in ('DISP', 'LMPD') and not operand or words[0] == 'CALL' and ',' in operand

    def settle(self):
        """Go through the program until no address moves. Only then is it held to the size of
        the ROM: on the way there an address that is not known yet counts as 0, and a row of
        those is stored in more bytes than it will be, so a program that fits can look too big."""
        self.plain = {}                                 # {a row's first instruction: the places in it that are single STIs}
        self.free, self.why = set(), {}                 # the LDA, STA and XOR that may be the register's, and why the others not
        self.returns, self.pairs_of = [], {}            # what RETURNS gives, and {a pair's first cell: its routines}
        self.twins = {}                                 # {a label: it and the labels that do the same}
        self.short, self.stay_long = set(), set()       # the jumps that are short, and those that would not settle
        self.strict = False
        for _ in range(2):                              # the first time finds every label,
            self.run(final=False)
        self.share()                                    #   and nothing that comes later changes what these two look at
        self.find_forms()
        if self.pieces_of:                              # and how long everything is: enough to lay it out
            self.lay_out()
            self.run(final=False)
        self.short = set(self.jumps)                    # Every jump starts as short, and those that do not reach become
        best = None                                     #   long. (The other way round, few would ever have a chance.)
        for turn in range(12):                          # then the LOOSE pieces are fitted, before the addresses
            while True:                                 #   settle. fit takes every piece's size as fixed. A jump's
                self.run(final=True)                    #   can change, and one byte more in a gap that was just full
                far = self.short - self.near()          #   costs 32. So until this is over a jump that has become
                if not far:                             #   long stays long. A block's can change too: the best turn
                    break                               #   is kept
                self.short -= far
            size = max(self.place_at.values(), default=0) >= PLACES_END, self.end       # (a place past 8K is worse than any size)
            if best is None or size < best[0]:
                best = size, dict(self.fitted), set(self.short)
            if not self.loose or not self.gaps or not self.fit():
                break
        _, self.fitted, self.short = best
        before, self.tail = None, 0
        for turn in range(60):
            rows, values, short = self.rows, self.row_values, self.short
            listing = self.run(final=True)
            self.short = self.near()
            now = dict(self.symbols), [byte for _, code, _, _ in listing for byte in code]
            if self.pieces_of and self.lay_out():       # the lines' sizes moved a piece: once more
                self.run(final=False)                   # (for the labels that were put in)
                now = None
            if now == before and now and self.short == short:
                self.strict = True
                return self.run(final=True)
            if turn > 5:        # A jump's length moved an address, and the address the jump's length: it stays long
                self.stay_long |= short - self.short
                self.short -= self.stay_long
                                # A block's end moved an address, and the address moved the block's end:
                for i, a in rows.items():                               # a byte of the row is that address, and
                    if a != self.rows.get(i, a):                        # is 0 one time and not the next. From now
                        restless = {j for j, (x, y) in enumerate(zip(values[i], self.row_values[i])) if (x == 0) != (y == 0)}
                        self.plain.setdefault(i, set()).update(restless or range(len(values[i])))   # on it is an STI by itself
            before = now
        raise SystemExit('the addresses never settled')

    def chosen(self):
        """What this program worked out by itself, for the model to hold it to while the ROM runs
        (tools/model.c, MODEL_WATCH). A line for each LDA, STA and XOR that it made a register's: 'form' and
        its address. A line for each CALL and RET: 'call' or 'ret', its address, and the routine's number.
        (Not for a RET that no CALL belongs to: there the program itself stores where to go, as z80.asm does with
        R_FAIL.)"""
        at = {key: address for key, (address, _, _, _) in zip(self.owner, self.unsorted)}
        names = {}
        called = {re.split('[,/]', operand)[0].strip() for _, op, operand in self.flow if op == 'CALL'}
        out = [f'form {address}' for address in sorted(at[key] for key in self.free)]
        for key, op, operand in self.flow:
            if op in ('CALL', 'RET'):
                name = re.split('[,/]', operand)[0].strip()
                if name not in called:
                    continue
                out.append(f'{op.lower()} {at[key]} {names.setdefault(name, len(names) + 1)}')
        return out


    def two_in_one(self):
        """Where one instruction could do the work of two or three: (the address of the first of them, what would stand there). Not
        where something jumps in between. For NXA and NXD the way over the end of a page has to be looked at by hand."""
        at = {key: address for key, (address, _, _, _) in zip(self.owner, self.unsorted)}
        entered, out = set(self.label_at.values()), []
        row = self.flow + [(None, '', '')] * 2
        for i, (key, op, operand) in enumerate(self.flow):
            nobody = lambda n: not any(i + k in entered for k in range(1, n + 1))      # does nobody jump to the n instructions behind this one?
            (_, second, what), (_, third, _) = row[i + 1:i + 3]
            if op == 'LMP' and nobody(1):
                if second == 'DISP' and what in ('', 'JMP', 'JNZ', 'JNC'):
                    out.append((at[key], f'LMPD {what}'.strip()))
                elif (second, what) == ('LDA', 'M+'):
                    out.append((at[key], 'LMPA'))
            elif op == 'INC' and operand != 'M+' and register('NXA cell', self.cell(operand.rstrip('+='), True)):
                if second == 'LMPA' and nobody(1) or second == 'JZ' and third == 'LMPA' and nobody(2):
                    out.append((at[key], f'NXA {operand}'))
                elif second == 'LMPD' and nobody(1):
                    out.append((at[key], f'NXD {operand}'))
        return sorted(out)


def one_try(job):
    """For smallest: a program put together with these dice. A program that does not fit gives its message."""
    source, flags, size, folder, dice = job
    try:
        result = Assembler(source, flags, size, folder, pack=True, dice=dice)
        result.watch, result.two = result.chosen(), result.two_in_one()
        return {name: getattr(result, name) for name in ('rom', 'symbols', 'listing', 'unused', 'watch', 'two', 'card')}
    except SystemExit as e:
        return str(e)


def smallest(source, flags, size, folder, tries):
    """--tries N, which is --pack N times, each with other dice, four side by side. The smallest is taken. It is for a program with SQUEEZE: how well its pieces go
    around the packed bytes is a matter of luck, 100 bytes more or less."""
    import multiprocessing
    import types
    with multiprocessing.Pool(4) as pool:
        tries = pool.map(one_try, [(source, flags, size, folder, dice) for dice in range(1, tries + 1)], chunksize=1)
    good = [t for t in tries if isinstance(t, dict)]
    if not good:
        raise SystemExit(tries[0])
    best = min(good, key=lambda t: len(t['rom']) - t['unused'])
    print('the smallest is', f'--dice {tries.index(best) + 1}:', 'with that in place of --tries it is made at once')
    return types.SimpleNamespace(**best)


if __name__ == '__main__':
    args = sys.argv[1:]
    path = args[0]
    flags = [args[i + 1] for i, a in enumerate(args) if a == '--set']
    size = int(args[args.index('--size') + 1]) if '--size' in args else ROM_SIZE
    source = open(path).read()
    tries = int(args[args.index('--tries') + 1]) if '--tries' in args else 1
    dice = int(args[args.index('--dice') + 1]) if '--dice' in args else 0
    if dice:                                            # only the one of --tries that was the smallest: it says which that was
        import types
        result = one_try((source, flags, size, os.path.dirname(path), dice))
        if isinstance(result, str):
            raise SystemExit(result)
        result = types.SimpleNamespace(**result)
    elif tries > 1:
        result = smallest(source, flags, size, os.path.dirname(path), tries)
    else:
        result = Assembler(source, flags, size, os.path.dirname(path), pack='--pack' in args, tight='--tight' in args)
        result.watch, result.two = result.chosen(), result.two_in_one()
    base = args[args.index('--name') + 1] if '--name' in args else path[:-4]
    with open(base + '.lst', 'w') as f:
        for address, code, text, kind in result.listing:
            place = '' if address is None else f'{address:04X}'
            if kind == 'packed':
                code = f'({len(code)} packed)'
            else:
                code = ' '.join(f'{byte:02X}' for byte in code) if kind != 'pad' else f'({len(code)} not used)' if code and not text.split(';')[0].split()[:1] == ['FILL'] else f'({len(code)} of ' + ' '.join(f'{b:02X}' for b in sorted(set(code), key=code.index)) + ')' if code else ''
            if kind not in ('source', 'pad', 'packed'):
                text = ' ' * 10 + '+ ' + text
            f.write(f'{place:6}{code:19}{text}'.rstrip() + '\n')
    if len(result.rom) <= ROM_SIZE:
        with open(base + '.bin', 'wb') as f:
            f.write(bytes(result.rom).ljust(PLACES_END if len(result.rom) <= PLACES_END else ROM_SIZE, b'\xFF'))
    if result.card is not None:
        with open(base + '.card', 'wb') as f:
            f.write(result.card)
    json.dump(dict(rom=result.rom, symbols=result.symbols, listing=result.listing, watch=result.watch), open(base + '.json', 'w'))
    left = ROM_SIZE - len(result.rom) + result.unused
    print(f'{base}: {ROM_SIZE - left} bytes, ' + (f'{left} free' if left >= 0 else f'{-left} more than the ROM holds')
          + (f'. {len(result.two)} times one instruction could do the work of two or three: see --pairs' if result.two else ''))
    if '--pairs' in args:
        print('\n'.join(f'  ${address:04X}  {one}' for address, one in result.two))
