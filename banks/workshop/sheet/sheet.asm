; ============================================================
;  SHEET: a spreadsheet, for a ROM bank of its own.
;  Columns A to Z, rows 1 to 999, and all of it in RAM. Its files are CSV, on the SD card, with the formulas in
;  them as Google Sheets writes them. docs/sheet.md has the keys and the functions.
;
;  WHERE A CELL LIES. A row of the sheet is a row of bytes in RAM: its cells side by side, those that hold something and no others,
;  and a 0 behind the last one. ROWS is a table that says where each row is (0: it is empty). A cell is
;
;       its column, 1 to 26, and what it is        one byte: bit 5 is on for a number, bit 6 for a formula, neither for a text
;       how many bytes follow                      one byte
;       a text      its letters
;       a number    its look (see LOOK), and the number without the zeros at its end
;       a formula   what came out: ten bytes, as in V below. Then the formula as it was typed, and a 0
;
;  A ROW IS NEVER CHANGED WHERE IT STANDS. This is the idea that all the rest hangs on. If a cell changes, its row is written once more,
;  behind all the others, and ROWS points at the new one. The old one still stands where it was. So
;
;    - to take back a change is to put the old table back: SNAP keeps a copy of ROWS in OLD, 2,000 bytes. That does for
;      everything, a sort of the whole sheet too.
;    - to copy a block is to keep a copy of its rows' places, in CLIP. No cell is copied.
;    - to sort is to move places, and not rows. So it is to put in a row or take one out.
;
;  When RAM is full, COMPACT pushes together the rows that one of the three tables still points at.
;
;  HOW THE SUMS ARE WORKED OUT. After a change every formula is worked out again: RECALC. It goes down through the rows. A formula that looks
;  at one that is not worked out yet is left, and then RECALC goes up through the rows, and down again, until none is left. If
;  one way brings nothing new, those that are left look at each other in a circle, and get #REF!. So nothing here calls itself, and
;  there is no stack that a long column could fill.
;
;  A formula is worked out from its text, a letter at a time: EVAL. There is no second form of it, so what is typed, shown, saved and worked
;  out is one thing, and the functions in FUNCTION.TXT are the same kind of text.
;
;  THE SCREEN is drawn as the editor does it (edit.asm): each row is laid out as it should be, held against a copy of what the
;  terminal shows, and only what is different is sent. A key that waits goes first, always.
;
;  In this ROM P, Q, E and HT are 16-bit numbers in two cells, low half first.
; ============================================================

; ---- page $FE: cells. The first 16 are the registers: 0 to 7 for values, 8 to 15 for pointers
CH      = $00           ; a character
SDT     = $01           ; the card's three. While it is not at work: D1, D2 and CY, for the sums
SDS     = $02
SDB     = $03
D1      = $01
MD      = $01           ;   (or a sign, or a look, while a number is read or written)
D2      = $02
CY      = $03
COL     = $04           ; a column of the screen, 0 to 79
ROW     = $05           ; a row of the screen, 0 to 23
HTL     = $06           ; HT: the heap's top, where the next row is written
HTH     = $07
PL      = $08           ; P: walks along the cells
PH      = $09
QL      = $0A           ; Q: the other pointer
QH      = $0B
EL      = $0C           ; E: walks along a formula
EH      = $0D
XI      = $0E           ; two pointers into this page
YI      = $0F
; ---- the rest are plain cells
T       = $10
CNT     = $11
T2      = $12
T3      = $13
I       = $14
RWL     = $15           ; a row of the sheet that a routine is given
RWH     = $16
CC      = $17           ; and a column, 1 to 26
CURL    = $18           ; the cursor: its row,
CURH    = $19
CURC    = $1A           ;   and its column
TOPL    = $1B           ; the first row on the screen (below the heading)
TOPH    = $1C
LEFTC   = $1D           ; and the first column
; V: the value that is worked with. W: the other one of a sum. Both are ten cells: what it is, its look, and eight
; bytes of number (see "The numbers"), or, for a text, where it is (two bytes) and how long
VT      = $1E           ; 0 a number, 1 a text, 2 an error, 3 a block of cells, 4 nothing: an empty cell
VK      = $1F           ;   its look
FA      = $20           ;   to $27, and the guard digit behind it
FAG     = $28
WT      = $29
WK      = $2A
FB      = $2B           ;   to $32
FBG     = $33
FS      = $34           ; the sign and the power of what comes out, before they are put together
FX      = $35
DIG     = $36           ; a cell that is 0, and 17 decimal digits behind it, one to a cell: to $47
RM      = $36           ;   (or a product, or what is left in a division, 8 digits and one,
QD      = $3F           ;   and the digits that come out, 9)
DX      = $48           ; what the first digit of DIG is worth: its power of ten
DN      = $49           ; the decimals that a number was typed with, or is to be shown with
LOST    = $4A           ; not 0: it had more digits than fit
NBP     = $4B           ; where in NB the next character goes
KIND    = $4C           ; what TYPEIN found: 0 nothing, 1 a number, 2 a text, 3 a formula
SLN     = $4D           ; how long the text at Q is that is to be shown
N0      = $4E           ; a whole number of three bytes,
N1      = $4F
N2      = $50
M0      = $51           ;   one of two bytes to multiply or divide it by,
M1      = $52
REML    = $53           ;   and what is left over
REMH    = $54
; the heap
LASTGC  = $57           ; the page that HT was in after the last COMPACT
CANUNDO = $58           ; not 0: OLD holds something
STPL    = $59           ; texts that a formula made are put at the upper end, and grow down
STPH    = $5A
DIRTY   = $5B           ; 2: it is all to be worked out again. 1: some of it still is. 0: every sum is right
; ---- Two uses for the next ten. Writing rows wants the first ones. Working out wants the second: and it starts afresh after every
;      row that was written, so they never meet
NEWL    = $5C           ; the first cell of the row that is being written
NEWH    = $5D
RFM     = $5E           ; how references move: 0 as in a copy, 1 rows move from AT on, 2 columns do, 3 not at all
DRL     = $5F           ;   by how many rows
DRH     = $60
DCOL    = $61           ;   and columns
ATL     = $62
ATH     = $63
CLO     = $64           ; CELLS: from this column
CHI     = $65           ;   up to this one
RCRL    = $5C           ; RECALC: the row that it is at,
RCRH    = $5D
RDIR    = $5E           ;   0 down, 1 up, 2: it marks all formulas first
RPROG   = $5F           ;   a formula was worked out on this way
RLEFT   = $60           ;   one had to be left
RAGAIN  = $61           ;   and one in this row
RCIRC   = $62           ;   those that are left are in a circle
CELL    = $64           ;   (two) the formula that is worked out
; ----
LASTL   = $66           ; the last row that holds something
LASTH   = $67
RC      = $68           ; what PREF read: the column (0: none was given),
RRL     = $69           ;   the row (0: none)
RRH     = $6A
RCD     = $6B           ;   and if a $ stands before the one and the other
RRD     = $6C
; the block: the cells from here to there. With no mark it is the cursor's cell
MARKL   = $6D           ; the other corner. Its row 0: there is no mark
MARKH   = $6E
MARKC   = $6F
B1L     = $70           ; the corners in order: see BLOCK
B1H     = $71
B1C     = $72
B2L     = $73
B2H     = $74
B2C     = $75
; what is copied: rows CP1 to CP2 of CLIP, and these columns of them
CP2L    = $76
CP2H    = $77
CPC1    = $78
CPC2    = $79
CP1L    = $7A
CP1H    = $7B
CPCUT   = $7C           ;   and if it was cut
; the keys, the screen and the line that is typed
RIN     = $7D           ; RING: where the next key goes in,
ROUT    = $7E           ;   and where the next comes out
SP      = $7F           ; the short instructions (ops.asm): how many ways back are on their stack, and $F0
IPL     = $55           ;   and where they are
IPH     = $56
W       = $01           ;   their A, of 16 bits (two: D1 and D2)
OPA     = $03           ;   and a byte of theirs that is held for a moment
R_LEAPS = $BC           ;   where NAT goes to (two)
KN      = $80
TMR     = $81           ; (two)
TXC     = $83
TR      = $84           ; the row and column where the terminal's cursor is. $FF: nobody knows
TC      = $85
ATT     = $86           ; $80: it is writing dark on light
CROW    = $87           ; where the cursor should be when all is drawn
CCOL    = $88
DRAWN   = $89           ; the screen is right
MSGL    = $8A           ; what the bottom line says until the next key. Page 0: nothing
MSGH    = $8B
ASKL    = $8C           ; the question
ASKH    = $8D
EMODE   = $8E           ; 1: a cell is typed in the top row. 2: an answer is
EDITM   = $8F           ; not 0: the arrows move in the line, and do not end it
FLDN    = $90           ; how long the line is
FPOS    = $91           ; where in it the next letter goes
SEEN    = $92           ; the cursor's row is on the screen
KCNT    = $93           ; how many rows still
LEFTL   = $92           ; a file is read: so many bytes are still to come (two)
DEST    = $94           ; where a column ends, on the screen
DV      = $95           ; 1: STEPV goes up. 0: down
NDL     = $96           ; a text in page NEEDLE
FROZEN  = $97           ; 1: row 1 stays at the top
TABC    = $98           ; the column where a row of Tabs began, or 0: Enter goes back there
LOADING = $99           ; the old sheet is gone, and the new one is not all here
LISTM   = $9A           ; the list is on the screen, not the sheet
; ---- Two uses again: the card is not at work while a formula is worked out. (CARD sees to it that RECALC starts afresh)
C0      = $9B           ; the card. sd.asm wants these
C1      = $9C
C2      = $9D
C3      = $9E
C4      = $9F
C5      = $A0
SDPRE   = C0-40
SDSEL   = $A1
SDTO    = $A2           ; (two)
SDIDLE  = $A4
SDN     = $A5           ; (two)
SDW     = $A7
SDNB    = $A8
SDQ     = $A9
SDJ     = $AA
SLOT    = $AB
DOFF    = $AC
DSEC    = $AD
SDP     = $AE
FREE    = $AF           ; the entry that the file is going to have
NOLD    = $B0           ; how many entries have its name already
NAMED   = $B1           ; the name was typed just now
NF      = $B2           ; the list: how many files there are,
LK      = $B3           ;   the one that is chosen: 0 is "new sheet"
LTOP    = $B4           ;   the first one on this screen
LJ      = $B5
BPL     = $B4           ; a file is read or written: the next byte in SDBUF (two)
LSEC    = $B7           ;   the sector of the directory that is in SDBUF
BIG0    = $B8           ; how long a file is: three bytes
BIG1    = $B9
BIG2    = $BA
QUOTED  = $BB           ; a file is read or written: inside quotes
VSP     = $9B           ; EVAL: the values that wait are in page VSTK, up to here,
OSP     = $9C           ;   and what is to be done with them in page OSTK
OPN     = $9D
PREC    = $9E
UARG    = $9F           ;   a function of the user's: its first argument in VSTK, the end of the last,
UEND    = $A0
DFL     = $A1           ;   and its line in FUNCTION.TXT
DFH     = $A2
EVRL    = $A3           ;   and where E goes on behind it (two)
ARG     = $B9           ;   the first argument of the function that is worked out
FNB     = $A5
IRL     = $A6           ; a walk through a block of cells: its row now, its first column,
IRH     = $A7
IC1     = $A8
IEL     = $A9           ;   its last row and column,
IEH     = $AA
IC2     = $AB
IWL     = $AC           ;   and the cell
IWH     = $AD
AGF     = $AE           ; SUM and its like: which one it is,
AGN     = $AF           ;   (two) how many numbers there were,
AGA     = $B1           ;   (two) how many cells with anything in them,
AGZ     = $B3           ;   (two) and how many zeros
SRCL    = $9B           ; the block, and rows in and out: the row that a copy comes from (two),
SRCH    = $9C
PCOL    = $9D           ;   its first column,
IOF     = $9E           ;   and 1 for rows, 2 for columns
SKL     = $9B           ; sorting: the row whose place is wanted (two),
SKH     = $9C
LOL     = $9D           ;   that is from here (two)
LOH     = $9E
HIL     = $9F           ;   to here (two),
HIH     = $A0
MIDL    = $A1           ;   and the middle of that (two)
CRIT    = $B5           ; what COUNTIF looks for: < 1, = 2, > 4, or more than one of them
SAVP    = $B6           ; (two)
SGN     = $B8           ; the sign that is being done
NAMN    = $BA           ; how long the name in NAMB is
ARGP    = $BB           ; the next argument of SUM and its like
SM      = $70           ; _S: which row it is. (These lie where BLOCK and KEY have theirs)
SK      = $72           ;   which term
POWS    = $75           ; POWER: V was below 0,
POWN    = $81           ;   (two) and its bits
        RETURNS $BE,$EF

; ---- the UART
RBR     = $F8
DLM     = $F9
FCR     = $FA
LCR     = $FB
MCR     = $FC
LSR     = $FD
MSR     = $FE

; ---- memory
RING    = 0             ; a page: keys that have come and are not looked at yet
ROWBUF  = 1             ; a page: a row of the screen, as it should be. 80 bytes. In the same page:
SRL     = $50           ;   for each row of the screen, the row of the sheet that it shows: its low byte,
SRH     = $68           ;   and its high one
NB      = $80           ;   a number as it is written. 64 bytes
WID     = $C0           ;   how wide each column is, from 1 on
NAMB    = $DC           ;   a name in a formula. 16 bytes
NBEND   = $C0
PARK    = 2             ; a page where PUT leaves the high half of a pointer
TOPPG   = 3             ; a page that holds one byte 256 times: the page that HT is in. See ADDB
FLD     = 4             ; a page: the line that is typed, and a 0. 240 letters at the most
INDEX   = 6             ; a page: which entries of the directory are CSV files. (Nothing is worked out while the list is there)
VSTK    = 5             ; a page: values that wait, ten bytes each
OSTK    = 6             ; a page: what waits to be done with them
MISC    = $0700         ; a page: what was looked for last
NEEDLE  = $0700
ONLYN   = $0720          ;   and the word that a row must have to be shown. Each: how long it is, and then its letters
DM      = $0760           ;   a divisor 1, 2, 4 ... 64 times, 7 rows of 8 bytes
SDNAME  = $0800         ; the name of a file, with a 0 as its 13th byte
SDBUF   = $0900         ; a sector of the card, and its two bytes of checksum
TABS    = $0B           ; a page: what each key and each sign jumps to. From $04 on, for SDBUF ends below
TXT     = $0C00         ; what this ROM says, the names of the functions, and the short instructions
ERRS    = $0C           ; a page: the names of the errors, and TRUE and FALSE
SCR     = $2600         ; what the terminal shows: 24 rows of 80
ROWS    = $2E00         ; where each row of the sheet is: two bytes for each, low half first. 0: it is empty
OLD     = $3600         ; the same as it was before the last change
CLIP    = $3E00         ; and the rows that were copied
FUNS    = $4600         ; functions that are formulas: the ROM's, and then those of FUNCTION.TXT. 2.25K, so that some twenty of your own fit too
HEAP    = $4F00         ; the rows themselves, up to
END     = $FDFF         ;   here
MOST    = 999           ; so many rows
WIDE    = 79            ; so many columns of the screen are used
FIRST   = 2             ; the first row of the screen with a row of the sheet in it,
LAST    = 22            ;   and the last one
WIDE1   = WIDE-1        ; (SUBN takes a name or a number, but not a difference: it would take away 1 the wrong way)
LAST1   = LAST-1
LIMIT   = 30            ; a text makes its column no wider than this
FMAX    = 230           ; the longest cell
HDR     = $FF           ; a page: what the bottom line says of the sheet
NAME    = $20           ;   the file's name, and a 0
MODF    = $2D           ;   1: the sheet is not saved

; ---- a look says how a number is written. Its low half is how many decimals, or 15: as many as there are. And the high half:
COMMA   = $10           ; 1,234
PCT     = $20           ; 12%
MONEY   = $40           ; $5.00
DATE    = $80           ; 12/31/2026
BOOL    = $A0           ; TRUE or FALSE
NOLOOK  = $0F

; ---- what a cell is: these are added to its column
NUM     = $20
FORM    = $40
STALE   = $80           ; with FORM: it is not worked out yet

TENTHS  = 256           ; (a loop that ends at 0, n times round, starts at 256-n)

        INCLUDE ../../shared/folders.asm

; ---- macros
        MACRO GET               ; A = the byte that a pointer points at: GET P's low half
        LDA \1+
        LMPA
        ENDM
        MACRO PUT               ; store a cell where a pointer points: PUT P's low half,cell
        LDA \1+1                ;   A cannot hold the page and the byte at once. So the page is first
        LML \1,#PARK            ;   left in page PARK, where LMH M+ can fetch it
        STA M+
        LDA \2
        LML \1,#PARK
        LMH M+
        STA M+
        ENDM
        MACRO GETC              ; the same if the pointer is in two plain cells
        LDA \1
        LDM \1+1
        LMPA
        ENDM
        MACRO COPY              ; one 16-bit number becomes another: COPY to,from
        LDA \2
        STA \1
        LDA \2+1
        STA \1+1
        ENDM
        MACRO LESS              ; and becomes less by a number: LESS P's low half,#1
        LDA \1
        SUB \2
        STA \1
        LDA \1+1
        SBB #0
        STA \1+1
        ENDM
        MACRO MORE              ; or more
        LDA \1
        ADD \2
        STA \1
        LDA \1+1
        ADC #0
        STA \1+1
        ENDM
        MACRO SAY               ; the bottom line says this until the next key
        LDM MSGL
        STI #<\1
        STI #>\1
        ENDM
        MACRO TEXTQ             ; Q = one of the ROM's texts
        LDM QL
        STI #<\1
        STI #>\1
        ENDM
        MACRO SAYS              ; the same in the short instructions
        SETD MSGL,\1
        ENDM

        JMP START               ; (at the end: DISP jumps only to places in the first 8K, and those are wanted for what follows here)
        INCLUDE ops.asm
        INCLUDE formulas.asm
        INCLUDE blocks.asm
        INCLUDE cells.asm
        INCLUDE card.asm
        INCLUDE screen.asm
        INCLUDE rows.asm
        INCLUDE numbers.asm

; ============================================================
;  Power on, and RESET
; ============================================================
START:  LDA #$83                ; UART: 115,200 baud, 8 bits, no parity, FIFOs, and flow control
        STA LCR
        STA FCR
        LDA #4
        STA RBR
        LDA #0
        STA DLM
        LDA #$03
        STA LCR
        LDA #$22
        STA MCR
        STC RIN,#0,#0           ; (and ROUT)
        STC MSGL,#0,#0
; ROM cannot be read as data. So all that is not machine code is stored into RAM here, packed, and UNPACK puts it where it belongs
PACKED  = $9000
        SQUEEZE PACKED
        INCLUDE texts.asm
        INCLUDE names.asm
        AT   SHORTS
        INCLUDE keys.asm
        INCLUDE view.asm
        INCLUDE files.asm
        INCLUDE moving.asm
        INCLUDE functions.asm
SHEND   = HERE                  ; (that has to be below SCR)
        ENDS
        INCLUDE unpack.asm
