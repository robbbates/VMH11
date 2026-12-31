; ============================================================
;  Zork's ROM, for VMH11.
;
;  This ROM is a Z-machine, versions 3, 5 and 8: the machine that Infocom wrote its adventures for, and that
;  Inform still compiles for. It reads a story file from the SD card and does what the story's instructions
;  say. Zork I, II and III are version 3 stories; most stories written since are version 5 or 8.
;  docs/zork.md says how to play, and follows one instruction and one sentence through this source.
;
;  docs/cheat-sheet.md has every instruction of the machine. What is good to know here:
;     LDA X      the cell X in page $FE. The first 16 cells are registers: one byte, one step less
;     LDA X+     the same, and what follows counts on it that MAR is on the cell after X now
;     LMP        MAR's high half = the RAM byte at MAR, and its low half = A. So LDA X+, LMP goes where
;                the two cells at X point, low half first
;     DISP       jump to the place that the RAM byte at MAR names
;     CALL X,Y   call X, and have it come back to Y.   CALL X/Y   call X at its other way in, Y
;     PLACE      not an instruction: the next line starts at a place that DISP can reach
;     LOOSE      not an instruction: the piece from here to its first jump away may stand anywhere
;
;  FIVE THINGS HOLD IT UP.
;
;  1. A story is up to 128K in version 3, 256K in version 5 and 512K in version 8, and the machine has 64K.
;     The part of a story that it changes (its dynamic memory, 11K of Zork I) is read once and stays in RAM,
;     at DYN. The rest is read from the card a sector at a time, when an address in it is first wanted, into
;     the next of the slots that fill the RAM above the dynamic memory. When all are full, one that
;     has not been wanted for a while is used again: see FAULT.
;
;  2. A table says where each 256 bytes of the story are. An address in a story is up to 19 bits:
;     X, H and L. X is which 64K of the story it is in, less 1: $FF below 64K, $00 for the next 64K, and on to $06,
;     because that is the RAM page of the table to look in: PTLO at $FF00, and PTHI at $0000 and the
;     pages after it, as many as the story is long. The table's byte at H is the RAM
;     page that those 256 bytes of the story are in, or 0 if they are still on the card. L
;     is the same in the story and in RAM.
;
;  3. The program's own page is looked up once and kept, in PCP, beside PCL. So the next byte of the
;     program is
;               INC PCL         ; A = PCL, and MAR is on PCP
;               JZ  PAGE        ; once in 256 times: on to the next page
;       BACK:   LMP             ; MAR = PCP and PCL
;               LDA M+          ; the byte
;     and that is 10 steps. The slot that PCP is in is never the one that is used again. PC stands on
;     the last byte that was read, not on the next one.
;
;  4. Two jumps by DISP lead to what an instruction does. Its first byte is looked up in the table SHAPE,
;     which says what kinds of operands come: there is a piece of code for each kind, which reads them
;     into the cells A1L to A4H. Then the same byte is looked up in HANDLER, which says what to do with them.
;
;  5. A handler leaves a result in VL and VH and goes to STORE, or goes to BTRUE or BFALSE, or to NEXT.
;     VL and VH are the second operand's cells: so ADD is done when A1 has been added to A2.
;
;  The objects, their properties and the global variables have to be in the dynamic memory: the Z-Machine
;  Standards Document says so (6.2, 12.1, 12.4). That is always in RAM, in one piece. So for those the story's
;  address and the page of DYN are added, and no table is asked.
; ============================================================

; ---- RAM
PTHI    = $0000         ; where each 256 bytes of the story from $10000 up to $1FFFF are in RAM, or 0.
                        ;   $0100 to $0600: the same for each 64K after that, up to $7FFFF (versions 5 and 8)
SCR     = $0700         ; the page that stores go through: see PUTB
OWN     = $0800         ; for each slot, at its RAM page: H of what it holds, and after it X. At the pages of the
                        ;   dynamic memory: 1 if it was changed since save_undo. (So byte 0 is free, and SCR may
                        ;   run over into it)
SHAPE   = $0900         ; for each first byte of an instruction: the code that reads its operands
HANDLER = $0A00         ; for each first byte: the code that does it. $B0 to $BF: the instructions after $BE
STKL    = $0B00         ; the story's stack: 256 words. Their low bytes,
STKH    = $0C00         ;   and their high bytes
INBUF   = $0D00         ; the line that was typed
SDBUF   = $0E00         ; a sector of the card's directory, and 2 bytes more
USED    = SDBUF+256     ; for each RAM page: not 0 if it was looked up lately. (The card's directory only uses the
                        ;   first half of a sector, so SDBUF's second page can have a job of its own: what
                        ;   a sector leaves there does no harm)
MSGS    = $1000         ; the messages, stored at power-on, from $10 on: the first two bytes are SDBUF's
WBUF    = $1100         ; a word that waits to be printed, until it is known where it fits
LIST    = WBUF          ; (before the story starts) the stories found on the card, the entry of each
TABS    = WBUF+96       ; small tables: the attributes' bits, and the three alphabets
S3STK   = WBUF+$90      ; versions 5 and 8: output stream 3's tables under the newest, 4 bytes each, up to 15:
                        ;   S3L, S3P, S3BL and S3BP as they were
FONTV   = WBUF+$D0      ;   and the font: 1, or 4
TERMV   = WBUF+$D1      ;   the key that ended the line that was read, or 0 for a tokenise
TFLAGV  = WBUF+$D2      ;   not 0: a tokenise leaves the entries of the words that are not in the dictionary alone
ENCV    = WBUF+$D3      ;   not 0: the word goes to encode_text's six bytes, not to the dictionary
SVKV    = WBUF+$D4      ;   what a save or a restore that works gives in versions 5 and 8: 1, or 2
UNDV    = WBUF+$D5      ;   not 0: the file is UNDO.UND, for save_undo and restore_undo
IOV     = WBUF+$D6      ;   0 to read, 7 to write, for STKIO
USLOTV  = WBUF+$D7      ;   UNDO.UND's slot, when UNDOK is not 0
UUSEDV  = WBUF+$D9      ;   not 0: restore_undo has taken the game back to UNDO.UND already
WMKV    = WBUF+$50      ;   versions 5 and 8: how many marks of a change of style the waiting word holds (B_STYLE5)
STYV    = WBUF+$51      ;   the style that SETSTY sends
RSTV    = WBUF+$D8      ;   the header's transcript and fixed-pitch bits, kept over a restart
CUSTV   = WBUF+$DA      ; not 0: the story has an alphabet of its own (versions 5 and 8)
A0TAB   = WBUF+$DB      ; the first alphabet, 26 letters: a to z, or the story's own
A1TAB   = INBUF+$E6     ; the second, A to Z or the story's own (a line has fewer than 230 letters: see TOKN)
DYNPG   = $12
DYN     = DYNPG*256     ; the story's dynamic memory, and after it the slots
        IF SMALL
CEND    = DYN+$4000     ; (a build for the tests, with next to no room for slots)
MINSLOT = 2
        ELSE
CEND    = $FE00         ; the slots end here
MINSLOT = 16            ; a story that leaves fewer slots than this is too big to play
        ENDIF
SPILL   = CEND-$600     ; versions 5 and 8: the stack's oldest words, 128 at a time, up to 768 of them
V5TAB   = SPILL-$200    ;   and two pages of tables, made when the story starts. The slots end here (an even page: a slot is two).
                        ;   The table of Unicode: 77 letters it knows. V5TAB has each one's high byte, from V5TAB+77 its
                        ;   low byte, and from V5TAB+154, for each ZSCII character 155 to 251, which letter it is
                        ;   (less than 128), or 128 + a plain character, or 255 for none
V5TAB2  = V5TAB+256     ;   The second page: each letter's plain letters, up to three, the second from V5TAB2+77 and
                        ;   the third from V5TAB2+154. A space is none
PTLO    = $FF00         ; where each 256 bytes of the story below $10000 are in RAM, or 0
ROOM    = CEND-DYN-512*MINSLOT      ; how long the dynamic memory may be, in version 3
ROOM5   = V5TAB-DYN-512*MINSLOT     ;   and in versions 5 and 8
SDNAME  = INBUF

; ---- page $FE: the 16 registers. The first eight are for values, and the others for pointers.
;      Several have a second name: a job that is only done while nobody needs the first
A1L     = $00           ; the operands, low half first
A1H     = $01
A2L     = $02
A2H     = $03
A3L     = $04
A3H     = $05
VL      = A2L           ; a result
VH      = A2H
RL      = A3L           ; a multiplication's sum, or a division's remainder
RH      = A3H
WL      = A1L           ; printing: the two bytes that hold three characters
WH      = A1H
SDS     = $06           ; the card's byte, as its bits go by
TY      = $07           ; the operands' kinds, moving left
DC      = TY            ; counts
PL      = $08           ; an address that is read from or stored at: its low half, and
PP      = $09           ;   its page in RAM
BL      = PP            ; the card: where the next byte of a sector goes, or comes from. (Its page is BH.
                        ;   While a sector is read, nobody needs PP: it is looked up again afterwards)
PCL     = $0A           ; the story's PC: L, and
PCP     = $0B           ;   its page in RAM
SP      = $0C           ; the stack: the next free word
OP      = $0D           ; the instruction's first byte
T       = $0E           ; a byte to hand. (The card uses it too)
BH      = $0F

; ---- page $FE: cells
PCH     = $10           ; the story's PC as the story has it: H, and
PCX     = $11           ;   X: which 64K it is in, less 1: $FF below 64K, $00 for the next, and on
PH      = $12           ; the same for P
PX      = $13
FB      = $14           ; the first local of the routine that runs, and 15 more
NARG    = $15           ; how many operands there are, if there can be more than two
A4L     = $16
A4H     = $17
GBL     = $18           ; where the global variables are in RAM
GBP     = $19
OBL     = $1A           ; where object 0 would be in RAM: 53 bytes after the table's start
OBP     = $1B
OFX     = $1C           ; how far a branch goes, bit 16 and up
FO      = $1D           ; a field of an object: 0 to 8
OV      = $1E           ; a byte for an object's field
CUR     = $1F           ; unlinking: the object whose link is looked at,
LF      = $20           ;   and which link
MASK    = $21           ; an attribute's bit
SZ      = $22           ; a property's size byte
SQ      = $23           ; bit 7: the quotient is negative
SR      = $24           ; bit 7: the remainder is
SEEDL   = $25           ; the random numbers
SEEDH   = $26
STIR    = $27           ; 1: waiting for a key stirs them. 0: the story asked for the same ones again
WV      = $28           ; the byte that PUTB stores
; ---- printing a string
ZK      = $29           ; characters still in WH and WL
ZST     = $2A           ; 1 to 3: an abbreviation's number follows. 4, 5: the halves of a character
ZHI     = $2B           ; its high half
ZD      = $2C           ; 1: an abbreviation is being printed
ZSH     = $2D           ; the alphabet for the next character: 0, 1 or 2
SPL     = $2E           ; the string that the abbreviation is in: where,
SPH     = $2F
SPX     = $30
SWH     = $31           ;   its two bytes,
SWL     = $32
SZK     = $33           ;   and how many characters are left in them
; ---- a typed line
QL      = $34           ; where in RAM the story's buffer is stored at
QP      = $35
TBL     = $36           ; the two buffers that the story gave, in RAM: for the line,
TBP     = $37
WBL     = $38           ;   and for its words
WBP     = $39
TI      = $3A           ; where in the line
TS      = $3B           ; where the word started
TJ      = $3C           ; walks the word
NW      = $3D           ; words so far
TMAX    = $3E           ; how many the story has room for
TK      = $3F           ; walks the table of alphabet 2
E0      = A1L           ; the word as the dictionary has it: four bytes
E1      = A1H
E2      = A2L
E3      = A2H
E4      = A3L           ;   and two more in versions 5 and 8, where it is six bytes
E5      = A3H
ZL      = A4L           ; how many characters a word has in the dictionary: 6 or 9
ZN      = $40           ; how many of its six characters are in
ZT      = TY            ; five bits on their way in
ZV      = $41
ELEN    = OP            ; how long an entry of the dictionary is
CNL     = TY            ; entries still to look at, counted up to 0
CNH     = $42
DAL     = $43           ; the entry that is looked at
DAH     = $44
DBL     = MASK          ; a dictionary in order, looked at by halves: where its entries start,
DBH     = SZ
DLL     = SQ            ;   the first entry that the word can still be,
DLH     = SR
DHL     = ZN            ;   and the last. (The middle one is CNL and CNH)
DHH     = ZV
DK      = FO            ; counts ELEN, while the middle entry's place is worked out
SN      = $45           ; word separators still to look at
FT      = $46           ; the byte that was read
; ---- the screen
OCH     = $47           ; a character on its way out
COL     = $48           ; the column, 0 to 80
BLEN    = $49           ; how long the waiting word is
PREV    = $4A           ; its last character
LINES   = $4B           ; lines since the last key
STAT    = $4C           ; not 0: the status line is being written
SC      = $4D           ; its column
BI      = $4E           ; walks the waiting word
EC      = $4F           ; a character at the UART's door
MP      = $50           ; walks a message
MPG     = $51           ; the page it is in
PADTO   = $52           ; fill with spaces up to here
LEN     = $53           ; the typed line's length
LMAX    = $54           ; the most it may be
KC      = $55           ; a key
LI      = $56           ; walks the line
NI      = $57           ; walks a number's digits
; ---- the story on the card
FX      = $58           ; the part of the story that is wanted: X and H
FH      = $59
HAND    = $5A           ; the slot that the next sector goes into: its RAM page
CBASE   = $5B           ; the first slot
DCH     = $5C           ; how many pages the dynamic memory is
STORY   = $5D           ; the story's entry in the directory
NST     = $5E           ; how many stories the card has
STOP    = $5F           ; verify: where in this page to stop
LENL    = $61           ; where the story ends: L, H, X
LENH    = $62
LENX    = $63
SVSP    = $64           ; the stack as it was before a save
SECN    = $65           ; counts pages, and bytes
; ---- the card: sd.asm says what each is
SDB     = $66
SDSEL   = $67
SDP     = $68
SDTO    = $69           ; (two)
SDIDLE  = $6B
SDN     = $6C           ; (two)
SDW     = $6E
SDT     = $6F
SDNB    = $70
SDQ     = $71
SDJ     = $72
SLOT    = $73
DOFF    = $74
DSEC    = $75
C0      = $76
C1      = $77
C2      = $78
C3      = $79
C4      = $7A
C5      = $7B
SDPRE   = C0-40
        INCLUDE ../../shared/folders.asm
; ---- the story's header, bytes $06 to $1B, as they are there. Those that are used later:
HDR     = $7C
DICTH   = HDR+2         ; where the dictionary is
DICTL   = HDR+3
ABH     = HDR+18        ; where the abbreviations are
ABL     = HDR+19
HLH     = HDR+20        ; the story's length, in words
HLL     = HDR+21
; ---- the ways back from the routines: page, then low byte. The assembler shares these cells out: two
;      routines get the same pair if neither is ever called while the other is under way
        RETURNS $A0,$C0
;      Six have cells of their own. The assembler sees where a program can go by its jumps and calls. It
;      cannot see where RET FAIL goes, for the ROM itself puts that address there. If the card fails while
;      a sector of the story is fetched, that is CARDGONE, which calls the other five and then goes on
;      with the fetch. So none of them may have the cells of a routine that was waiting for a sector
R_FAIL  = $94           ; where to go if the card fails: whoever asks for the card says first
R_PMSG  = $96
R_EMIT  = $98
R_KEY   = $9A
R_SDMNT = $9C
R_SDDIO = $9E

; ---- for versions 5 and 8
PARTS   = $D0           ; the story's parts on the card, 128K each: the entry in the directory of each. (The first is STORY)
CTOP    = $D4           ; the page where the slots end: CEND, or V5TAB
VERS    = $D5           ; the story's version: 3, 5 or 8
SPN     = $D6           ; how many times 128 of the stack's words are in SPILL
QUIET   = $D7           ; a call: 1 if its result is thrown away
PSH     = $D8           ; a packed address is shifted left so many times: 2, or 3 in version 8
TY2     = $D9           ; the kinds of operands 5 to 8, for the two calls that can have eight
XL      = $DA           ; a word to hand: an object's number, or an operand
XH      = $DB
LT      = $DC           ; a return: the high byte of the call's second word,
DIST    = $DD           ;   and how far below this frame the caller's is
AI      = $DE           ; walks ARGS
SVV     = $DF           ; a save, or a restore: the byte after it, where its result goes
ARGS    = $E0           ; a call's values, the second to the eighth: 14 bytes
UNDOK   = $EE           ; not 0: the card holds an UNDO of this story
OH      = $EF           ; OBJ5: the high byte of the sum it doubles
PLN     = $60           ; versions 5 and 8: a property's length
; ---- versions 5 and 8: the screen. The upper window is rows 1 to UH, and the lower one, which scrolls, is the
;      rest. Text in the lower window wraps at words, as in version 3; in the upper one it goes out as it comes
WIN     = $C0           ; the window that text goes to: 0 the lower, 1 the upper
UH      = $C1           ; how many rows the upper window has
UROW    = $C2           ; where its cursor is: row and column, from 1
UCOL    = $C3
LROW    = $C4           ; the lower window's row: its column is COL
PGL     = $C5           ; lines before [MORE]: 22 in version 3, and 23 less the upper window's rows
NOSCR   = $C6           ; not 0: output stream 1, the screen, is off
S3N     = $C7           ; how many tables of output stream 3 are taking the text, one in the other
S3L     = $C8           ; the newest: where its next character goes in RAM,
S3P     = $C9
S3BL    = $CA           ;   and where the table starts in RAM (its first word is for the count)
S3BP    = $CB
UI      = $CC           ; a ZSCII character, or which of the table of Unicode's letters it is
UN      = $CD           ; a letter of Unicode's high byte, while it is looked for
GR      = $CE           ; GOTO: the row and column the terminal's cursor goes to, from 1
GC      = $CF
GN      = $92           ; ENUM: the number left,
GD      = $93           ;   and its tens

; ---- page $FE: the UART. Always store to it by naming its cell: docs/hardware.md says why
RBR     = $F8           ; a character in, or out
DLM     = $F9
FCR     = $FA
LCR     = $FB
MCR     = $FC           ; flow control, and three pins to the card
LSR     = $FD           ; bit 0: a character has come. Bit 5: one may be sent
MSR     = $FE           ; bit 7: the card's data line

; ---- what the story is told of this interpreter, in byte 1 of its header: it has a status
;      line, it cannot split the screen, and its letters are all one width
FLAGAND = $8F
FLAGOR  = $00
WIDTH   = 80            ; the screen
PAGELEN = 22            ; lines of story before it waits: the screen is 24, and one is the status line

; ============================================================
;  Macros
; ============================================================

; ---- what sd.asm asks for: where a sector's bytes go and come from. BH is set by whoever
;      calls SDIO, and a sector of the directory goes to SDBUF
        MACRO SDGET
        LDA BH
        LML BL
        LMH A
        LDA M+
        JMP \1
        ENDM
        MACRO SDPUT
        LDA BH                  ; through the page SCR, as PUTB does
        LML BL,#>SCR
        STA M+
        LDA SDT
        LML BL,#>SCR
        LMH M+
        STA M+
        ENDM
        MACRO SDSTEP
        LDA #1
        ADDS BL
        LDA #0
        ADCS BH
        ENDM
        MACRO SDPTR
        LDM BL
        STI #0
        ENDM
        MACRO SDDPTR
        LDM BH
        STI #>SDBUF
        ENDM

; ---- A page of the dynamic memory, A, is marked as changed, for save_undo (OWN, at A). A is kept
        MACRO MARK
        LML A,#>OWN
        STI #1
        ENDM

; ---- The program goes on in its next page. Such a piece stands behind every JZ after an INC PCL, and goes
;      back to the LMP that follows there: MAR on PCP again, and A = PCL, which is 0
        MACRO PAGEON
        CALL PCPAGE
        LDA PCL+
        JMP \1
        ENDM

; ---- \1L and \1H = local variable A + 16. FB and A are its place on the stack
        MACRO LOCALTO
        ADD FB
        STA T
        LML A,#>STKH
        LDA M+
        STA \1H
        LML T,#>STKL
        LDA M+
        STA \1L
        ENDM
; ---- ... = a word taken off the stack. (DEC leaves MAR's low half on the word)
        MACRO POPTO
        DEC SP
        LMH #>STKH
        LDA M+
        STA \1H
        LML SP,#>STKL
        LDA M+
        STA \1L
        ENDM
; ---- ... = the word at P. (Its high byte comes first, and has to be put away: so P is aimed twice.) The
;      word may lie across the end of a page: MAR counts on into the next
        MACRO WORDTO
        LDA PL+
        LMP
        LDA M+
        STA \1H
        LDA PL+
        LMP
        INM
        LDA M+
        STA \1L
        ENDM
; ---- ... = global variable A + 16
        MACRO GLOBTO
        CALL GLOBAL
        WORDTO \1
        ENDM

; ---- P = byte \1 of object A, 0 to 8: that is OB + 9 x A + \1. First 8 x A + \1: A moves left by three
;      bits, and the three that come out at the top go round to the bottom. They are the page
        MACRO OBJECT
        STA T
        ADD A
        ADC A
        ADC A
        STA PL                  ; (the last of the three is still in the carry)
        ADC A
        AND #7
        STA PP
        LDA PL
        AND #$F8
        OR  \1
        ADD T
        STA PL
        LDA PP
        ADC OBP
        STA PP
        LDA OBL
        ADDS PL
        LDA #0
        ADCS PP
        ENDM

; ============================================================
;  The ROM starts here. But everything that DISP goes to has to be in its lower half, and short jumps are cheaper
;  than long ones: so the instructions come first, and what is done at power-on is at the end
; ============================================================
RESET:  JMP START

; ============================================================
;  The next instruction
; ============================================================
        PLACE
NEXT:   INC PCL
        JZ  NEXT2
NEXT1:  LMP
        LDA M+
        STA OP
        LML A,#>SHAPE           ; what kinds of operands has it?
        DISP
NEXT2:  PAGEON NEXT1

; Every instruction ends with JMP NEXT. That is 3 steps from another page of the ROM, 2 in the same page, and
; none if NEXT follows right there. So these lines stand once more behind some of the busiest instructions.
; TWINS says that the copies all do the same: then JMP NEXT goes to the one in its own page, if there is one.
; (tools/zork_bench.c knows NEXTA to NEXTZ, for it looks at the story's state at every NEXT)
        TWINS NEXT,NEXTA,NEXTB,NEXTC
        MACRO FETCH
        INC PCL
        JZ  \1
        LMP
        LDA M+
        STA OP
        LML A,#>SHAPE
        DISP
        ENDM
; The jumps to STKFULL are never taken in a story that works, but a jump over a page costs 3 steps then too
        TWINS STKFULL,FULLA

; ---- The shapes. $00 to $7F: two operands, each a byte or a variable. These pieces read the first,
;      and go on to OP2B or OP2V for the second. A variable's number is 0 for the stack, 1 to 15 for the
;      routine's locals, and from 16 up for a global. SH_VB is a variable and a byte, SH_BV a byte and a
;      variable, and so on
        PLACE
SH_BB:  INC PCL                 ; a byte and a byte
        JZ  SHBB1
SHBB2:  LMP
        LDA M+
        STA A1L+
        STI #0                  ; (A1H)
        JMP OP2B
SHBB1:  PAGEON SHBB2

        PLACE
SH_VB:  INC PCL                 ; a variable and a byte
        JZ  SHVB1
SHVB2:  LMP
        LDA M+
        JZ  SHVB3
        SUB #16
        JNC SHVB4
        LOCALTO A1
OP2B:   INC PCL                 ; the second: a byte
        JZ  OP2B1
OP2B2:  LMP
        LDA M+
        STA A2L+
        STI #0                  ; (A2H)
        LML OP,#>HANDLER        ; and to the instruction itself
        DISP
SHVB1:  PAGEON SHVB2
SHVB3:  POPTO A1
        JMP OP2B
SHVB4:  GLOBTO A1
        JMP OP2B
OP2B1:  PAGEON OP2B2

        PLACE
SH_BV:  INC PCL                 ; a byte and a variable
        JZ  SHBV1
SHBV2:  LMP
        LDA M+
        STA A1L+
        STI #0
        JMP OP2V
SHBV1:  PAGEON SHBV2

        PLACE
SH_VV:  INC PCL                 ; two variables
        JZ  SHVV1
SHVV2:  LMP
        LDA M+
        JZ  SHVV3
        SUB #16
        JNC SHVV4
        LOCALTO A1
OP2V:   INC PCL                 ; the second: a variable
        JZ  OP2V1
OP2V2:  LMP
        LDA M+
        JZ  OP2V3
        SUB #16
        JNC OP2V4
        LOCALTO A2
        LML OP,#>HANDLER
        DISP
SHVV1:  PAGEON SHVV2
SHVV3:  POPTO A1
        JMP OP2V
SHVV4:  GLOBTO A1
        JMP OP2V
OP2V1:  PAGEON OP2V2
OP2V3:  POPTO A2
        LML OP,#>HANDLER
        DISP
OP2V4:  GLOBTO A2
        LML OP,#>HANDLER
        DISP

; ---- $80 to $AF: one operand. Two bytes, one, or a variable
        PLACE
SH_L:   INC PCL
        JZ  SHL1
SHL2:   LMP
        LDA M+
        STA A1H
        INC PCL
        JZ  SHL3
SHL4:   LMP
        LDA M+
        STA A1L
        LML OP,#>HANDLER
        DISP
SHL1:   PAGEON SHL2
SHL3:   PAGEON SHL4
        PLACE
SH_B:   INC PCL
        JZ  SHB1
SHB2:   LMP
        LDA M+
        STA A1L+
        STI #0
        LML OP,#>HANDLER
        DISP
SHB1:   PAGEON SHB2
        PLACE
SH_V:   INC PCL
        JZ  SHV1
SHV2:   LMP
        LDA M+
        JZ  SHV3
        SUB #16
        JNC SHV4
        LOCALTO A1
        LML OP,#>HANDLER
        DISP
SHV1:   PAGEON SHV2
SHV3:   POPTO A1
        LML OP,#>HANDLER
        DISP
SHV4:   GLOBTO A1
        LML OP,#>HANDLER
        DISP

; ---- $B0 to $BF have no operands: SHAPE leads to those instructions themselves.
;      $C0 to $FF: a byte with the kinds of up to four operands, two bits for each, the first at the top:
;      00 two bytes, 01 one byte, 10 a variable, 11 no more. The byte moves left in TY: with two bits of it moved
;      out, the first of them is in the carry and the second is A's sign. The four operands are read by four pieces that
;      are the same but for the cells that they fill
        PLACE
SH_N:   INC PCL
        JZ  SHN1
SHN2:   LMP
        LDA M+
SHN3:   ADD A                   ; (SH_N2 comes here, with the first of its two bytes)
        STA TY
        JC  VA1V
        JN  VA1B
        INC PCL                 ; the first is two bytes: the routine of a call
        JZ  VA1L1
VA1L2:  LMP
        LDA M+
        STA A1H
        INC PCL
        JZ  VA1L3
VA1L4:  LMP
        LDA M+
        STA A1L
VA2:    LDA TY
        ADD A
        ADD A
        STA TY
        JC  VA2V
        JN  VA2B
        CALL BIG
        STA A2L
        LDA FT
        STA A2H
        JMP VA3
SHN1:   PAGEON SHN2
VA1L1:  PAGEON VA1L2
VA1L3:  PAGEON VA1L4
VA1B:   INC PCL
        JZ  VA1B1
VA1B2:  LMP
        LDA M+
        STA A1L+
        STI #0
        JMP VA2
VA1B1:  PAGEON VA1B2
VA1V:   JN  VARGO0              ; (no operand at all)
        INC PCL
        JZ  VA1V1
VA1V2:  LMP
        LDA M+
        JZ  VA1V3
        SUB #16
        JNC VA1V4
        LOCALTO A1
        JMP VA2
VA1V1:  PAGEON VA1V2
VA1V3:  POPTO A1
        JMP VA2
VA1V4:  GLOBTO A1
        JMP VA2

VA2B:   INC PCL
        JZ  VA2B1
VA2B2:  LMP
        LDA M+
        STA A2L+
        STI #0
        JMP VA3
VA2B1:  PAGEON VA2B2
VA2V:   JN  VARGO1
        INC PCL
        JZ  VA2V1
VA2V2:  LMP
        LDA M+
        JZ  VA2V3
        SUB #16
        JNC VA2V4
        LOCALTO A2
VA3:    LDA TY
        ADD A
        ADD A
        STA TY
        JC  VA3V
        JN  VA3B
        CALL BIG
        STA A3L
        LDA FT
        STA A3H
        JMP VA4
VA2V1:  PAGEON VA2V2
VA2V3:  POPTO A2
        JMP VA3
VA2V4:  GLOBTO A2
        JMP VA3

VA3B:   INC PCL
        JZ  VA3B1
VA3B2:  LMP
        LDA M+
        STA A3L+
        STI #0
        JMP VA4
VA3B1:  PAGEON VA3B2
VA3V:   JN  VARGO2
        INC PCL
        JZ  VA3V1
VA3V2:  LMP
        LDA M+
        JZ  VA3V3
        SUB #16
        JNC VA3V4
        LOCALTO A3
VA4:    LDA TY
        ADD A
        ADD A
        JC  VA4V
        JN  VA4B
        CALL BIG
        STA A4L
        LDA FT
        STA A4H
        JMP VARGO4
VA3V1:  PAGEON VA3V2
VA3V3:  POPTO A3
        JMP VA4
VA3V4:  GLOBTO A3
        JMP VA4

VA4B:   INC PCL
        JZ  VA4B1
VA4B2:  LMP
        LDA M+
        STA A4L
        LDM A4H
        STI #0
        JMP VARGO4
VA4B1:  PAGEON VA4B2
VA4V:   JN  VARGO3
        INC PCL
        JZ  VA4V1
VA4V2:  LMP
        LDA M+
        JZ  VA4V3
        SUB #16
        JNC VA4V4
        LOCALTO A4
        JMP VARGO4
VA4V1:  PAGEON VA4V2
VA4V3:  POPTO A4
        JMP VARGO4
VA4V4:  GLOBTO A4
VARGO4: STC NARG,#4             ; all are read. NARG = how many
VARGO:  LML OP,#>HANDLER
        DISP
VARGO0: STC NARG,#0
        JMP VARGO
VARGO1: STC NARG,#1
        LML OP,#>HANDLER
        DISP
VARGO2: STC NARG,#2
        LML OP,#>HANDLER
        DISP
VARGO3: STC NARG,#3
        LML OP,#>HANDLER
        DISP

; ---- Two bytes of the program: the first in FT, and the second in A
BIG:    INC PCL
        JZ  BIG1
BIG2:   LMP
        LDA M+
        STA FT
        INC PCL
        JZ  BIG3
BIG4:   LMP
        LDA M+
        RET BIG
BIG1:   PAGEON BIG2
BIG3:   PAGEON BIG4

; ============================================================
;  After an instruction: store its result. And those that do little more than that: sums, variables, arrays
; ============================================================
; ---- The result is V, or the byte in A, or 0: it goes to the variable that the next byte names
STORE0: LDA #0
STOREB: STA VL+
        STI #0                  ; (VH)
STORE:  INC PCL
        JZ  STORE3
STORE1: LMP
        LDA M+
        JZ  PUSHV
STORE2: SUB #16                 ; (H_STOREV comes here)
        JNC STORE4
        ADD FB
        STA T
        LDA VH
        LML T,#>STKH
        STA M+
        LDA VL
        LML T,#>STKL
        STA M+
NEXTA:  FETCH NEXTA2
NEXTA2: PAGEON NEXT1
STORE3: PAGEON STORE1
STORE4: CALL GLOBAL
        CALL PUTW,NEXT
PUSHV:  LDA VH                  ; V goes on the stack
        LML SP,#>STKH
        STA M+
        LDA VL
        LML SP,#>STKL
        STA M+
        INC SP
        JZ  STKFULL             ; 256 words are all there are
NEXTB:  FETCH NEXTB2
NEXTB2: PAGEON NEXT1
FULLA:  JMP STKFULL=

; ---- P = where global variable A + 16 is in RAM: two bytes each. (Doubled, A may pass 255. Then it is a page more)
GLOBAL: ADD A
        JC  GLOBAL1
        ADD GBL
        STA PL
        LDA GBP
        ADC #0
        STA PP
        RET GLOBAL
GLOBAL1:
        ADD GBL
        STA PL
        LDA GBP
        ADC #1
        STA PP
        RET GLOBAL

; ---- Store V at P, a place in RAM. (The page goes to two places in SCR at once, the second for the word's low
;      byte. If P is a page's last byte, that is right only for the first)
PUTW:   LDA PP
        MARK
        LML PL,#>SCR
        STA M+
        STA M+
        LDA VH
        LML PL,#>SCR
        LMH M+
        STA M+
        INC PL
        JZ  PUTW2
PUTW1:  LDA VL
        LML PL,#>SCR
        LMH M+
        STA M+
        RET PUTW
PUTW2:  INC PP
        MARK
        LML PL,#>SCR
        STA M+
        JMP PUTW1

        PLACE
H_ADD:  LDA A1L
        ADDS VL
        LDA A1H
        ADCS VH
        JMP STORE
        PLACE
H_SUB:  LDA A1L
        SUBS VL
        LDA A1H
        SBBS VH
        JMP STORE
        PLACE
H_OR:   LDA A1L
        ORS VL
        LDA A1H
        ORS VH
        JMP STORE
        PLACE
H_AND:  LDA A1L
        AND VL
        STA VL
        LDA A1H
        AND VH
        STA VH
        JMP STORE
        PLACE
H_NOT:  LDA A1L
        XOR #$FF
        STA VL
        LDA A1H
        XOR #$FF
        STA VH
        JMP STORE

; ---- Seven instructions name a variable by a number, A1. For those the stack's top word is read and
;      written where it is
        PLACE
H_PULL: POPTO V
        JMP STOREV1
        PLACE
H_STOREV:
STOREV1:
        LDA A1L
        JNZ STORE2
        DEC SP
        JMP PUSHV
        PLACE
H_LOAD: LDA A1L
        JZ  LOAD1
        SUB #16
        JNC LOAD2
        LOCALTO V
        JMP STORE
LOAD1:  POPTO V
        INC SP
        JMP STORE
LOAD2:  GLOBTO V
        JMP STORE

; ---- loadb: the byte at A1 + A2. It may be anywhere in the story below 64K. If its page is not in RAM,
;      that is seen to, and the instruction starts again
        PLACE
H_LOADB:
        LDA A1L
        ADD A2L
        STA PL
        LDA A1H
        ADC A2H
        LML A,#>PTLO
        LDA M+                  ; the RAM page
        JZ  LOADB1
        LML PL
        LMH A
        LDA M+
        JMP STOREB
LOADB1: LDA A1L
        ADD A2L
        LDA A1H
        ADC A2H
        STA FH
        LDM FX
        STI #$FF
        CALL FAULT,H_LOADB
; ---- loadw: the word at A1 + 2 x A2
        PLACE
H_LOADW:
        LDA A2L
        ADD A
        STA PL
        LDA A2H
        ADC A
        STA A2H
        LDA A1L
        ADDS PL
        LDA A1H
        ADC A2H
        STA PH
        LML A,#>PTLO
        LDA M+
        JZ  LOADW1
        STA PP
LOADW2: LDA PL+
        LMP
        LDA M+
        STA VH
        INC PL
        JZ  LOADW3
LOADW4: LMP
        LDA M+
        STA VL
        JMP STORE
LOADW1: CALL PPAGE/SETP,LOADW2
LOADW3: CALL PPAGE
        LDA PL+
        JMP LOADW4
; ---- storew and storeb: into the dynamic memory, for a story may store nowhere else. The address and DYN are added
        PLACE
H_STOREW:
        LDA A2L
        ADD A
        STA PL
        LDA A2H
        ADC A
        STA PP
        LDA A1L
        ADDS PL
        LDA A1H
        ADCS PP
        LDA #>DYN
        ADDS PP
        LDA A3L
        STA VL
        LDA A3H
        STA VH
        CALL PUTW,NEXT
        PLACE
H_STOREB:
        LDA A1L
        ADD A2L
        STA PL
        LDA A1H
        ADC A2H
        ADD #>DYN
        MARK
        LML PL,#>SCR            ; (as PUTB does)
        STA M+
        LDA A3L
        LML PL,#>SCR
        LMH M+
        STA M+
        JMP NEXT

; ============================================================
;  Branch. And those that do little more: the tests, the counting ones, and jump
; ============================================================
; ---- Branch. BZ: if A is 0. The next byte's bit 7 says on which answer to go: 1, if it is yes. Bit 6 says that
;      the rest of it is how far, 0 to 63. If that is off, there are 14 bits with a sign: 6 here, and the
;      byte after it. From where the program goes on it is 2 less than they say, and from the last byte that was
;      read, which is where PC stands, just as much. So the short way, with 2 taken off, is one sum
BZ:     JZ  BTRUE
BFALSE: INC PCL
        JZ  BF1
BF2:    LMP                     ; (a save that failed comes here)
        LDA M+
        JN  BSKIP
        SUB #$42                ; $42 to $7F: 2 to 63. Less, and it borrows
        JC  BF3
        ADDS PCL
        JC  BPAGE
NEXTC:  FETCH NEXTC2
NEXTC2: PAGEON NEXT1
BF1:    PAGEON BF2
BF3:    ADD #$42
        JMP BFAR
BTRUE:  INC PCL
        JZ  BT1
BT2:    LMP                     ; (a save that worked comes here)
        LDA M+
        JNN BSKIP
        SUB #$C2                ; $C2 to $FF
        JC  BT3
        ADDS PCL
        JC  BPAGE
        JMP NEXT
BT1:    PAGEON BT2
BT3:    ADD #$42                ; (and now it is as in BF3: bit 7 is off)
        JMP BFAR
BPAGE:  CALL PCPAGE,NEXT
BSKIP:  AND #$40                ; not taken. Is there a second byte to go over?
        JNZ NEXT
        INC PCL
        JNZ NEXT
        CALL PCPAGE,NEXT
BFAR:   STA OFX                 ; 0 or 1 in the short way, or the long way
        AND #$40
        JZ  BFAR1
        LDA OFX
        AND #1
        JMP RETA
BFAR1:  LDA OFX
        XOR #$20                ; the sign is bit 5
        SUB #$20
        STA A1H
        INC PCL
        JZ  BFAR2
BFAR3:  LMP
        LDA M+
        STA A1L
        LDA A1H
        JNZ JUMP
        LDA A1L
        AND #$FE
        JNZ JUMP
        LDA A1L                 ; 0 and 1 are not distances: the routine returns that
RETA:   STA VL+
        STI #0
        LDA VERS                ; (a return is not the same in versions 5 and 8)
        XOR #3
        JNZ RETV5
        JMP RETV
BFAR2:  PAGEON BFAR3

        PLACE
H_JZ:   LDA A1L+
        OR  M+
        JZ  BTRUE
        JMP BFALSE
        PLACE
H_JE:   LDA A1L
        XOR A2L
        JNZ BFALSE
        LDA A1H
        XOR A2H
        JZ  BTRUE
        JMP BFALSE
        PLACE
H_JEN:  LDA A1L                 ; the same with up to four operands: is A1 the same as any of the others?
        XOR A2L
        JNZ JEN1
        LDA A1H
        XOR A2H
        JZ  BTRUE
JEN1:   LDA NARG
        SUB #3
        JC  BFALSE
        LDA A1L
        XOR A3L
        JNZ JEN2
        LDA A1H
        XOR A3H
        JZ  BTRUE
JEN2:   LDA NARG
        XOR #4
        JNZ BFALSE
        LDA A1L
        XOR A4L
        JNZ BFALSE
        LDA A1H
        XOR A4H
        JZ  BTRUE
        JMP BFALSE

; ---- jl: is A1 less than A2, as numbers with a sign? If the signs are the same, take one from the other and see
;      if it borrows. If they are not, the one that is negative is less. jg: the same with the two changed about
        PLACE
H_JL:   LDA A1H
        XOR A2H
        JN  JL1
        LDA A1L
        SUB A2L
        LDA A1H
        SBB A2H
        JC  BTRUE
        JMP BFALSE
JL1:    LDA A1H
        JN  BTRUE
        JMP BFALSE
        PLACE
H_JG:   LDA A1H
        XOR A2H
        JN  JG1
        LDA A2L
        SUB A1L
        LDA A2H
        SBB A1H
        JC  BTRUE
        JMP BFALSE
JG1:    LDA A1H
        JN  BFALSE
        JMP BTRUE
        PLACE
H_TEST: LDA A1L                 ; are all of A2's bits on in A1?
        AND A2L
        XOR A2L
        JNZ BFALSE
        LDA A1H
        AND A2H
        XOR A2H
        JZ  BTRUE
        JMP BFALSE

; ---- inc, dec, inc_chk, dec_chk: the variable whose number is A1 goes up or down by one, where it is,
;      and its new value is left in A1 for the two that compare it
        PLACE
H_INC:  CALL UP,NEXT
        PLACE
H_DEC:  CALL DOWN,NEXT
        PLACE
H_INCCHK:
        CALL UP,H_JG
        PLACE
H_DECCHK:
        CALL DOWN,H_JL
UP:     LDA A1L
        JZ  UP1
        SUB #16
        JNC UP2
        ADD FB
        STA T
UP3:    LML T,#>STKL
        INC M+
        STA A1L
        JZ  UP4                 ; from 255 to 0: the high half goes up too
        LML T,#>STKH
        LDA M+
        STA A1H
        RET UP
UP4:    LML T,#>STKH
        INC M+
        STA A1H
        RET UP
UP1:    LDA SP                  ; the stack's top word
        SUB #1
        STA T
        JMP UP3
UP2:    CALL GLOBAL
        LDA PL+
        LMP
        INM
        INC M+
        STA A1L
        JZ  UP5
        LDA PL+
        LMP
        LDA M+
        STA A1H
        RET UP
UP5:    LDA PL+
        LMP
        INC M+
        STA A1H
        RET UP

DOWN:   LDA A1L
        JZ  DOWN1
        SUB #16
        JNC DOWN2
        ADD FB
        STA T
DOWN3:  LML T,#>STKL
        DEC M+
        STA A1L
        XOR #$FF
        JZ  DOWN4               ; from 0 to 255: the high half goes down too
        LML T,#>STKH
        LDA M+
        STA A1H
        RET DOWN
DOWN4:  LML T,#>STKH
        DEC M+
        STA A1H
        RET DOWN
DOWN1:  LDA SP
        SUB #1
        STA T
        JMP DOWN3
DOWN2:  CALL GLOBAL
        LDA PL+
        LMP
        INM
        DEC M+
        STA A1L
        XOR #$FF
        JZ  DOWN5
        LDA PL+
        LMP
        LDA M+
        STA A1H
        RET DOWN
DOWN5:  LDA PL+
        LMP
        DEC M+
        STA A1H
        RET DOWN

; ---- jump: PC = PC + A1 - 2. If the page stays the same, that is all
        PLACE
JUMP:   LDA #-2
        ADDS A1L
        LDA #-1
        ADCS A1H
        LDA A1L
        ADDS PCL
        LDA A1H
        ADC #0
        JZ  NEXT
        STA T                   ; so many pages on, or back
        LDA A1H
        ADD A                   ; its sign,
        LDA #0
        SBB #0                  ;   as a byte: 0 or $FF
        STA OFX
        LDA T
        ADDS PCH
        LDA OFX
        ADCS PCX
        CALL PCPAGE/SETPC,NEXT

; ============================================================
;  Call and return, and the stack
; ============================================================
; ---- Return from the routine: drop its locals, take back the frame and the PC that the
;      call put on the stack, and store the result, V, where the call says. ret: the result is A1
        PLACE
H_RTRUE:
        STC VL,#1
        STC VH,#0
        JMP RETV
        PLACE
H_RFALSE:
        STC VL,#0
        STC VH,#0
        JMP RETV
        PLACE
RETURN: LDA A1L
        STA VL
        LDA A1H
        STA VH
RETV:   CALL POPPC              ; (now PC is on the next byte, not on the last one)
        LDA PCL+
        JMP STORE1

; ---- call: A1 is the routine, as half its address. What follows are up to three values for
;      its first locals. On the stack go the PC to come back to, then X of that PC with the
;      frame that was, and then the locals
        PLACE
H_CALL: LDA A1L+
        OR  M+
        JZ  STORE0              ; routine 0 does nothing, and its answer is 0
        CALL AFTER              ; PC = the byte to come back to
        CALL PUSHPC
        LDA SP
        ADD #15
        STA FB
        LDA A1L
        ADD A
        STA PCL
        LDA A1H
        ADC A
        STA PCH
        LDA #$FF
        ADC #0
        STA PCX
        CALL PCPAGE/SETPC
        LDA PCL+
        LMP
        LDA M+                  ; how many locals. PC stands on that byte
        JZ  NEXT
        STA DC
        LDA NARG                ; the values from the call come first,
        SUB #2
        JC  CALL2
        LDA A2L
        LML SP,#>STKL
        STA M+
        LDA A2H
        LML SP,#>STKH
        STA M+
        INC SP
        JZ  STKFULL
        LDA #2                  ;   and for each the routine's own value is passed over
        ADDS PCL
        JC  CALL3
CALL4:  DEC DC
        JZ  NEXT
        LDA NARG
        SUB #3
        JC  CALL2
        LDA A3L
        LML SP,#>STKL
        STA M+
        LDA A3H
        LML SP,#>STKH
        STA M+
        INC SP
        JZ  STKFULL
        LDA #2
        ADDS PCL
        JC  CALL5
CALL6:  DEC DC
        JZ  NEXT
        LDA NARG
        SUB #4
        JC  CALL2
        LDA A4L
        LML SP,#>STKL
        STA M+
        LDA A4H
        LML SP,#>STKH
        STA M+
        INC SP
        JZ  STKFULL
        LDA #2
        ADDS PCL
        JC  CALL7
CALL8:  DEC DC
        JZ  NEXT
CALL2:  INC PCL                 ; the other locals start as the routine says: two bytes for each
        JZ  CALL9
CALL10: LMP
        LDA M+
        LML SP,#>STKH
        STA M+
        INC PCL
        JZ  CALL11
CALL12: LMP
        LDA M+
        LML SP,#>STKL
        STA M+
        INC SP
        JZ  STKFULL
        DEC DC
        JNZ CALL2
        JMP NEXT
CALL3:  CALL PCPAGE,CALL4
CALL5:  CALL PCPAGE,CALL6
CALL7:  CALL PCPAGE,CALL8
CALL9:  PAGEON CALL10
CALL11: PAGEON CALL12

; ---- PC stands on the last byte that was read. Here it goes on to the next, as the story itself
;      has it: for the stack, and for a saved game. (PCP is not looked up. If that is needed, CALL PCPAGE/SETPC)
AFTER:  INC PCL
        JNZ AFTER1
        INC PCH
        JNZ AFTER1
        INC PCX                 ; ($FF and 1 is 0)
AFTER1: RET AFTER

; ---- The PC and the frame, on to the stack and off it: a call and a return, and a saved game
PUSHPC: LDA PCH
        LML SP,#>STKH
        STA M+
        LDA PCL
        LML SP,#>STKL
        STA M+
        INC SP
        JZ  STKFULL
        LDA PCX
        LML SP,#>STKH
        STA M+
        LDA FB
        LML SP,#>STKL
        STA M+
        INC SP
        JZ  STKFULL
        RET PUSHPC
; ---- The two words are just below the frame
POPPC:  LDA FB
        SUB #16
        STA SP
        LML A,#>STKH
        LDA M+
        STA PCX
        LML SP,#>STKL
        LDA M+
        STA FB
        DEC SP
        LMH #>STKH
        LDA M+
        STA PCH
        LML SP,#>STKL
        LDA M+
        STA PCL
        CALL PCPAGE/SETPC
        RET POPPC

        PLACE
H_RETPOP:
        POPTO V
        JMP RETV
        PLACE
H_POP:  DEC SP
        JMP NEXT
        PLACE
H_PUSH: LDA A1L
        STA VL
        LDA A1H
        STA VH
        JMP PUSHV

; ============================================================
;  Objects: 9 bytes each. 4 of attributes, its parent, its sibling, its child, and where
;  its properties are
; ============================================================
PARENT  = 4
SIBLING = 5
CHILD   = 6
PROPS_  = 7

; ---- A = the byte FO of object A
        LOOSE
OBJRD:  OBJECT FO
        LDA PL+
        LMP
        LDA M+
        RET OBJRD
; ---- The byte FO of object A = OV
        LOOSE
OBJWR:  OBJECT FO
        LDA PP
        MARK
        LML PL,#>SCR            ; (as PUTB does)
        STA M+
        LDA OV
        LML PL,#>SCR
        LMH M+
        STA M+
        RET OBJWR

        PLACE
H_GETPARENT:
        LDA A1L
        OBJECT #PARENT
        LDA PL+
        LMP
        LDA M+
        JMP STOREB
        PLACE
H_GETSIB:
        LDA A1L
        OBJECT #SIBLING
        JMP GETREL
        PLACE
H_GETCHILD:
        LDA A1L
        OBJECT #CHILD
GETREL: LDA PL+                 ; it is stored, and then there is a branch if there is one
        LMP
        LDA M+
        STA VL+
        STI #0
        CALL PUTV
        LDA VL
        JNZ BTRUE
        JMP BFALSE
        PLACE
H_JIN:  LDA A1L
        OBJECT #PARENT
        LDA PL+
        LMP
        LDA M+
        XOR A2L
        JZ  BTRUE
        JMP BFALSE

; ---- STORE as a routine, for an instruction that branches after it
        LOOSE
PUTV:   INC PCL
        JZ  PUTV1
PUTV2:  LMP
        LDA M+
        JZ  PUTV3
        SUB #16
        JNC PUTV4
        ADD FB
        STA T
PUTV5:  LDA VH
        LML T,#>STKH
        STA M+
        LDA VL
        LML T,#>STKL
        STA M+
        RET PUTV
        LOOSE
PUTV1:  PAGEON PUTV2
        LOOSE
PUTV3:  LDA SP
        STA T
        INC SP
        JZ  STKFULL
        JMP PUTV5
        LOOSE
PUTV4:  CALL GLOBAL
        CALL PUTW
        RET PUTV

; ---- Attribute A2 of object A1: A = the byte of the object that it is in, MASK = its bit,
;      and P = where that byte is in RAM
        LOOSE
ATTR:   LDA A2L
        AND #7
        ADD #<MASKT
        LML A,#>MASKT
        LDA M+
        STA MASK
        LDA A2L
        SHR A                   ; an eighth of it. What comes in at the top is cut off
        SHR A
        SHR A
        AND #3
        STA FO
        LDA A1L
        OBJECT FO
        LDA PL+
        LMP
        LDA M+
        RET ATTR
        PLACE
H_TESTATTR:
        CALL ATTR
        AND MASK
        JNZ BTRUE
        JMP BFALSE
        PLACE
H_SETATTR:
        CALL ATTR
        OR  MASK
        JMP CLRATTR1
        PLACE
H_CLRATTR:
        CALL ATTR
        OR  MASK
        XOR MASK
CLRATTR1:
        STA OV
        LDA PP
        MARK
        LML PL,#>SCR            ; (as PUTB does)
        STA M+
        LDA OV
        LML PL,#>SCR
        LMH M+
        STA M+
        JMP NEXT

; ---- Take object A1 out of the tree: whoever names it, its parent or the sibling before it,
;      names its own sibling instead. Then it has no parent and no sibling
        LOOSE
UNLINK: LDM FO
        STI #PARENT
        LDA A1L
        CALL OBJRD
        JZ  UNLINK3             ; it has no parent: nothing to do
        STA CUR
        LDM FO
        STI #CHILD              ; start at the parent's child,
UNLINK1:
        LDA CUR
        CALL OBJRD
        JZ  UNLINK3
        XOR A1L
        JZ  UNLINK2
        XOR A1L
        STA CUR
        LDM FO
        STI #SIBLING            ;   and go from sibling to sibling
        JMP UNLINK1
        LOOSE
UNLINK2:
        LDA FO
        STA LF
        LDM FO
        STI #SIBLING
        LDA A1L
        CALL OBJRD
        STA OV
        LDA LF
        STA FO
        LDA CUR
        CALL OBJWR
        LDM OV
        STI #0
        LDM FO
        STI #PARENT
        LDA A1L
        CALL OBJWR
        LDM FO
        STI #SIBLING
        LDA A1L
        CALL OBJWR
UNLINK3:
        RET UNLINK
        PLACE
H_REMOVE:
        CALL UNLINK,NEXT
        PLACE
H_INSERT:
        CALL UNLINK             ; object A1 becomes the first child of A2
        LDM FO
        STI #CHILD
        LDA A2L
        CALL OBJRD
        STA OV
        LDM FO
        STI #SIBLING
        LDA A1L
        CALL OBJWR
        LDA A1L
        STA OV
        LDM FO
        STI #CHILD
        LDA A2L
        CALL OBJWR
        LDA A2L
        STA OV
        LDM FO
        STI #PARENT
        LDA A1L
        CALL OBJWR,NEXT

; ============================================================
;  Properties. An object's table starts with its name. Then each property: a size byte,
;  with its number in the low 5 bits and its length less 1 above, and its bytes. The
;  numbers go down, and a 0 ends them.
; ============================================================

; ---- P = where object A1's table is in RAM
        LOOSE
PTAB:   LDA VERS
        XOR #3
        JNZ PTAB5
        LDA A1L
        OBJECT #PROPS_
PTAB1:  LDA PL+                 ; its address as the story has it: high byte, low byte
        LMP
        LDA M+
        STA T
        LDA PL+
        LMP
        INM
        LDA M+
        STA PL
        LDA T
        ADD #>DYN
        STA PP
        RET PTAB
; ---- P = object A1's first property: after the name, which has its length in words first
        LOOSE
PROPS:  CALL PTAB
        LDA PL+
        LMP
        LDA M+
        ADD A                   ; (a name can be 255 words: the carry is a page)
        STA T
        LDA #0
        ADCS PP
        INC PL
        JNZ PROPS1
        INC PP
PROPS1: LDA T
        ADDS PL
        LDA #0
        ADCS PP
        RET PROPS
; ---- Look for property A2 of object A1. A = 0: found, P is at its bytes and SZ is its size byte
        LOOSE
FINDP:  CALL PROPS
FINDP1: LDA PL+
        LMP
        LDA M+
        STA SZ
        AND #31
        SUB A2L
        JZ  FINDP2
        JC  FINDP3              ; a lower number: it is not there (and A is not 0)
        LDA SZ                  ; how long it is, less 1, is in the top three bits: they go round to the bottom
        ADD A
        ADC A
        ADC A
        ADC A
        AND #7
        ADD #2                  ; and the size byte itself
        ADDS PL
        JNC FINDP1
        INC PP
        JMP FINDP1
        LOOSE
FINDP2: INC PL                  ; past the size byte
        JNZ FINDP4
        INC PP
FINDP4: LDA #0
FINDP3: RET FINDP
; ---- A = how many bytes the property with size byte SZ has
        LOOSE
PLEN:   LDA SZ
        ADD A
        ADC A
        ADC A
        ADC A
        AND #7
        ADD #1
        RET PLEN

        PLACE
H_GETPROP:
        CALL FINDP
        JNZ GETPROP2
        LDA SZ
        AND #$E0
        JNZ GETPROP1
        LDA PL+                 ; one byte
        LMP
        LDA M+
        JMP STOREB
        LOOSE
GETPROP1:
        WORDTO V
        JMP STORE
        LOOSE
GETPROP2:
        LDA A2L                 ; it has none: the default is in the table before the objects, which starts 53
        ADD A                   ;   bytes before object 0, with property 1
        SUB #55
        STA T
        LDA #0
        SBB #0
        STA PP                  ; (so far 0, or -1)
        LDA T
        ADD OBL
        STA PL
        LDA OBP
        ADCS PP
        WORDTO V
        JMP STORE
        PLACE
H_GETPADDR:
        CALL FINDP
        JNZ STORE0
        LDA PL
        STA VL
        LDA PP
        SUB #>DYN               ; the address as the story has it
        STA VH
        JMP STORE
        PLACE
H_GETNEXTP:
        LDA A2L
        JNZ GETNEXT1
        CALL PROPS
        JMP GETNEXT2
        LOOSE
GETNEXT1:
        CALL FINDP
        CALL PLEN
        ADDS PL
        LDA #0
        ADCS PP
GETNEXT2:
        LDA PL+
        LMP
        LDA M+
        AND #31
        JMP STOREB
        PLACE
H_GETPLEN:
        LDA A1L+
        OR  M+
        JZ  STORE0
        LDA A1L                 ; the size byte is just before the property's bytes
        SUB #1
        STA PL
        LDA A1H
        SBB #0
        ADD #>DYN
        STA PP
        LDA PL+
        LMP
        LDA M+
        STA SZ
        CALL PLEN,STOREB
        PLACE
H_PUTPROP:
        CALL FINDP
        JNZ NEXT
        LDA A3L
        STA VL
        LDA A3H
        STA VH
        LDA SZ
        AND #$E0
        JZ  PUTPROP1
        CALL PUTW,NEXT
        LOOSE
PUTPROP1:
        LDA PP                  ; one byte
        MARK
        LML PL,#>SCR            ; (as PUTB does)
        STA M+
        LDA VL
        LML PL,#>SCR
        LMH M+
        STA M+
        JMP NEXT

; ============================================================
;  The long sums: mul, div, mod, random
; ============================================================
; ---- mul: R = A1 x A2. For each bit of A2 from the lowest up A1 is added, if that is on, and then A1
;      doubles. When nothing is left of A2, that is all: so the smaller number should be A2
        PLACE
H_MUL:  STC RL,#0
        STC RH,#0
        LDA A2H
        JNZ MUL5
MUL1:   LDA A2L                 ; A2 is one byte
        JZ  MUL4
MUL2:   SHR A
        AND #$7F                ; (what came in at the top is cut off. The carry is the bit)
        STA A2L
        JNC MUL3
        LDA A1L
        ADDS RL
        LDA A1H
        ADCS RH
        LDA A2L
        JZ  MUL4
MUL3:   LDA A1L
        ADDS A1L
        LDA A1H
        ADCS A1H
        LDA A2L
        JNZ MUL2
MUL4:   LDA RL
        STA VL
        LDA RH
        STA VH
        JMP STORE
        LOOSE
MUL5:   LDA A1H                 ; it is two: if A1 is one, they change places
        JNZ MUL6
        LDA A1L
        STA T
        LDA A2L
        STA A1L
        LDA A2H
        STA A1H
        LDA T
        STA A2L
        JMP MUL1
        LOOSE
MUL6:   STC DC,#16              ; both are two: 16 times R doubles, and if A2's top bit was on, A1 is added
MUL7:   LDA RL
        ADDS RL
        LDA RH
        ADCS RH
        LDA A2L
        ADDS A2L
        LDA A2H
        ADCS A2H
        JNC MUL8
        LDA A1L
        ADDS RL
        LDA A1H
        ADCS RH
MUL8:   DEC DC
        JNZ MUL7
        JMP MUL4

        PLACE
H_MOD:  CALL SDIV
        LDA RH
        STA A1H
        LDA RL
        STA A1L
        LDA SR
        JMP DIV1
        PLACE
H_DIV:  CALL SDIV
        LDA SQ
DIV1:   JNN DIV2
        CALL NEGA1
DIV2:   LDA A1H
        STA VH
        LDA A1L
        STA VL
        JMP STORE

; ---- A1 = A1 / A2 and R = what is left, both without their signs. SQ and SR say what
;      signs the two should have
        LOOSE
SDIV:   LDA A1H
        STA SR
        XOR A2H
        STA SQ
        LDA A1H
        JNN SDIV1
        CALL NEGA1
SDIV1:  LDA A2H
        JNN SDIV2
        LDA #0
        SUB A2L
        STA A2L
        LDA #0
        SBB A2H
        STA A2H
SDIV2:  CALL UDIV
        RET SDIV
        LOOSE
NEGA1:  LDA #0
        SUB A1L
        STA A1L
        LDA #0
        SBB A1H
        STA A1H
        RET NEGA1

; ---- A1 = A1 / A2 and R = what is left, without signs. 16 times R and A1 move left as one number of 32 bits, and
;      if A2 can be taken from R, it is, and A1 gets a 1. If A1 is one byte, its first 8 times would do nothing: so it
;      starts in the high half, and 8 are enough
        LOOSE
UDIV:   STC RL,#0
        STC RH,#0
        STC DC,#16
        LDA A1H
        JNZ UDIV1
        LDA A1L
        STA A1H
        STC A1L,#0
        STC DC,#8
UDIV1:  LDA A2H
        JZ  UDIV4
UDIV2:  LDA A1L
        ADDS A1L
        LDA A1H
        ADCS A1H
        LDA RL
        ADCS RL
        LDA RH
        ADCS RH
        LDA RL
        SUB A2L
        STA T
        LDA RH
        SBB A2H
        JC  UDIV3
        STA RH
        LDA T
        STA RL
        INC A1L                 ; (its lowest bit was 0)
UDIV3:  DEC DC
        JNZ UDIV2
        RET UDIV
        LOOSE
UDIV4:  LDA A1L                 ; the same, if A2 is one byte: then R is one too
        ADDS A1L
        LDA A1H
        ADCS A1H
        LDA RL
        ADCS RL
        JC  UDIV5               ; (a ninth bit came out of R: then A2 can be taken from it)
        SUB A2L
        JC  UDIV6
        STA RL
        INC A1L
UDIV6:  DEC DC
        JNZ UDIV4
        RET UDIV
        LOOSE
UDIV5:  SUB A2L
        STA RL
        INC A1L
        JMP UDIV6

; ---- random: a 16-bit xorshift (7, 9, 8). tools/zork_bench.c has the same one, and so has
;      the Frotz that the tests hold this ROM against
        PLACE
H_RANDOM:
        LDA A1H
        JN  RANDOM1             ; below 0: start from that number
        OR  A1L
        JZ  RANDOM2             ; 0: be random again
        LDA SEEDH               ; S = S XOR (S << 7)
        SHR A
        LDA SEEDL
        SHR A
        XORS SEEDH
        LDA #0
        SHR A
        XORS SEEDL
        LDA SEEDH               ; S = S XOR (S >> 9)
        SHR A
        XORS SEEDL
        LDA SEEDL               ; S = S XOR (S << 8)
        XORS SEEDH
        LDA A1H                 ; (S AND $7FFF) mod the range, and 1
        STA A2H
        LDA A1L
        STA A2L
        LDA SEEDH
        AND #$7F
        STA A1H
        LDA SEEDL
        STA A1L
        CALL UDIV
        LDA RL
        ADD #1
        STA VL
        LDA RH
        ADC #0
        STA VH
        JMP STORE
        LOOSE
RANDOM1:
        CALL NEGA1              ; (Frotz starts from the number without its sign, and the tests have both)
        LDA A1H
        STA SEEDH
        LDA A1L
        STA SEEDL
        LDM STIR
        STI #0
        JMP STORE0
        LOOSE
RANDOM2:
        LDM STIR
        STI #1
        JMP STORE0

; ============================================================
;  Text. Two bytes hold three characters of five bits, and the top bit says that the string
;  ends. A character is: 0 a space, 1 to 3 an abbreviation (with the character after it),
;  4 and 5 the next one is from the second or the third alphabet, 6 up a letter.
; ============================================================

; ---- Print the string at P: its address in the story is PX, PH and PL. Afterwards P is on its last byte.
;      CALL PRINTZ/PRZW: P is on the byte before the string, and PP is right
        LOOSE
PRINTZ: CALL PPAGE/SETP
        CALL PRSTART
        LDA PL+
        JMP PRZW2
        LOOSE
PRLITZ: CALL PRSTART            ; (P stands on the byte before the string, and PP is right)
PRZW:   INC PL                  ; the next two bytes. P moves on just before it is used, as PC does
        JZ  PRZW1
PRZW2:  LMP
        LDA M+
        STA WH
        INC PL
        JZ  PRZW3
PRZW4:  LMP
        LDA M+
        STA WL
        LDM ZK
        STI #3
PRZ1:   LDA WH                  ; the first character: bits 6 to 2 of WH
        SHR A
        SHR A
PRZC:   AND #31                 ; a character
        STA T
        LDA ZST
        JNZ PRZS                ; half an abbreviation, or of a character, came before
        LDA ZSH
        JNZ PRZA                ; it is from another alphabet
        LDA T
        SUB #6
        JC  PRZLOW
        ADD #<A0TAB
        LML A,#>A0TAB
        LDA M+
PRZO:   JN  PRZU                ; (a story's own alphabet may have a letter from 155 up)
        CALL OUTC
PRZN:   DEC ZK                  ; the next character
        JZ  PRZE
        XOR #1
        JZ  PRZ3
        LDA WL                  ; the second: WH's low two bits, and WL's top three, which go round to the bottom
        ADD A
        ADC A
        ADC A
        ADC A
        AND #7
        STA T
        LDA WH
        ADD A
        ADD A
        ADD A
        AND #$18
        OR  T
        JMP PRZC
        LOOSE
PRZ3:   LDA WL                  ; the third: WL's low five
        JMP PRZC
        LOOSE
PRZW1:  CALL PPAGE
        LDA PL+
        JMP PRZW2
        LOOSE
PRZW3:  CALL PPAGE
        LDA PL+
        JMP PRZW4
        LOOSE
PRSTART:
        LDM ZST
        STI #0
        LDM ZD
        STI #0
        STI #0                  ; (ZSH)
        RET PRSTART

        LOOSE
PRZLOW: ADD #2                  ; 0 to 5 in the first alphabet
        JC  PRZSH               ; 4 and 5: the alphabet for the next one
PRZLOW1:
        LDA T
        JZ  PRZSP               ; 0: a space
        STA ZST                 ; 1 to 3: an abbreviation, and the next character says which
        JMP PRZN
        LOOSE
PRZSH:  ADD #1
        STA ZSH
        JMP PRZN
        LOOSE
PRZSP:  LDA #' '
        JMP PRZO
        LOOSE
PRZA:   LDM ZSH                 ; (the alphabet is for one character)
        STI #0
        XOR #1
        JZ  PRZA1
        LDA T
        SUB #6
        JC  PRZLOW
        JZ  PRZESC              ; the third alphabet's first: two more make a character
        ADD #<A2TAB
        LML A,#>A2TAB
        LDA M+
        JMP PRZO
        LOOSE
PRZU:   CALL OUTZC
        JMP PRZN
        LOOSE
PRZESC: LDM ZST
        STI #4
        JMP PRZN
        LOOSE
PRZA1:  LDA T
        SUB #6
        JC  PRZLOW
        ADD #<A1TAB
        LML A,#>A1TAB
        LDA M+
        JMP PRZO

        LOOSE
PRZE:   LDA WH
        JNN PRZW
        LDA ZD                  ; the string has ended
        JZ  PRZX
        LDA SPL                 ; it was an abbreviation: go on with the string it was in
        STA PL
        LDA SPH
        STA PH
        LDA SPX
        STA PX
        CALL PPAGE/SETP         ; (that may have had to make room meanwhile)
        LDA SWH
        STA WH
        LDA SWL
        STA WL
        LDA SZK
        STA ZK
        LDM ZD
        STI #0
        STI #0                  ; (ZSH: an abbreviation may end with half a character)
        JMP PRZN
        LOOSE
PRZX:   RET PRINTZ
        LOOSE
PRZS:   SUB #4
        JC  PRZAB
        JNZ PRZE2
        LDA T                   ; the high half of a character
        ADD A
        ADD A
        ADD A
        ADD A
        ADD A
        STA ZHI
        LDM ZST
        STI #5
        JMP PRZN
        LOOSE
PRZE2:  LDM ZST
        STI #0
        LDA ZHI
        OR  T
        CALL OUTZC              ; (in versions 5 and 8 one from 155 up is a letter of Unicode)
        JMP PRZN
        LOOSE
PRZAB:  LDA PL                  ; an abbreviation: keep where this string has got to
        STA SPL
        LDA PH
        STA SPH
        LDA PX
        STA SPX
        LDA WH
        STA SWH
        LDA WL
        STA SWL
        LDA ZK
        STA SZK
        LDA ZST                 ; its address is in the table of abbreviations: word
        SUB #1                  ;   32 x (ZST - 1) + T
        ADD A
        ADD A
        ADD A
        ADD A
        ADD A
        OR  T
        ADD A
        ADD ABL
        STA PL
        LDA ABH
        ADC #0
        STA PH
        LDM PX
        STI #$FF
        CALL RDW
        LDA VL                  ; and that is half of where the string is
        ADD A
        STA PL
        LDA VH
        ADC A
        STA PH
        LDA #$FF
        ADC #0
        STA PX
        CALL PPAGE/SETP
        LDM ZST
        STI #0
        LDM ZD
        STI #1
        LDA PL+
        JMP PRZW2

        PLACE
H_PRINT:
        CALL PRLIT,NEXT
        PLACE
H_PRINTRET:
        CALL PRLIT
        LDA #13
        CALL OUTC,H_RTRUE
; ---- Print the string that follows the instruction. PC is on the byte before it, and has to be on its last byte
;      afterwards: P is the same before and after
        LOOSE
PRLIT:  LDA PCL
        STA PL
        LDA PCP
        STA PP
        LDA PCH
        STA PH
        LDA PCX
        STA PX
        CALL PRINTZ/PRLITZ
        LDA PL
        STA PCL
        LDA PP
        STA PCP
        LDA PH
        STA PCH
        LDA PX
        STA PCX
        LDM PX
        STI #$FF
        RET PRLIT
        PLACE
H_PRINTADDR:
        LDA A1H
        STA PH
        LDA A1L
        STA PL
        CALL PRINTZ,PRADDR1
        PLACE
H_PRINTPADDR:
        LDA A1L
        ADD A
        STA PL
        LDA A1H
        ADC A
        STA PH
        LDA #$FF
        ADC #0
        STA PX
        CALL PRINTZ
PRADDR1:
        LDM PX                  ; (strings may be above 64K. Nothing else that P reads is)
        STI #$FF
        JMP NEXT
; ---- Print object A1's name
        LOOSE
PRNAME: CALL PTAB
        LDA PL+
        LMP
        LDA M+
        JZ  PRNAME1             ; a name of no words is no name: nothing is printed
        LDA PP
        SUB #>DYN
        STA PH
        CALL PRINTZ/PRLITZ      ; (P is on the byte before it)
PRNAME1:
        RET PRNAME
        PLACE
H_PRINTOBJ:
        CALL PRNAME,NEXT
; ============================================================
;  The story's memory: finding pages, and storing
; ============================================================

; ---- PC has gone into the next page: which is that in RAM? PCP says so afterwards.
;      CALL PCPAGE/SETPC: PCH and PCX are right already, and only PCP is not
        LOOSE
PCPAGE: INC PCH
        JNZ SETPC
        INC PCX                 ; (into the next 64K)
SETPC:  LDA PCX
        LML PCH
        LMH A
        LDA M+
        JZ  SETPC1
        STA PCP
        LML PCP,#>USED          ; this page was wanted: FAULT looks at that. (A is not 0)
        STA M+
        RET PCPAGE
        LOOSE
SETPC1: LDA PCX                 ; it is still on the card
        STA FX
        LDA PCH
        STA FH
        CALL FAULT,SETPC

; ---- The same for P
        LOOSE
PPAGE:  INC PH
        JNZ SETP
        INC PX                  ; (into the next 64K)
SETP:   LDA PX
        LML PH
        LMH A
        LDA M+
        JZ  SETP1
        STA PP
        LML PP,#>USED
        STA M+
        RET PPAGE
        LOOSE
SETP1:  LDA PX
        STA FX
        LDA PH
        STA FH
        CALL FAULT,SETP

; ---- A = the byte at P, and P moves on. PP has to be right: CALL PPAGE/SETP first
        LOOSE
RDB:    LDA PL+
        LMP
        LDA M+
        STA FT
        INC PL
        JZ  RDB1
RDB2:   LDA FT
        RET RDB
        LOOSE
RDB1:   CALL PPAGE,RDB2

; ---- V = the word at P, which may be anywhere in the story, and P moves on
        LOOSE
RDW:    CALL PPAGE/SETP
        CALL RDB
        STA VH
        CALL RDB
        STA VL
        RET RDW

; ---- Store A at Q, a place in RAM, and Q moves on.
;      MAR needs Q's two halves while A holds the byte. Its low half can come from a cell. Its high half can
;      come from A, from the ROM, or from the RAM byte it points at. So the page is first put into the page SCR,
;      at the place that Q's low half names: then LML QL,#>SCR and LMH M+ are all of Q, and A is free
        LOOSE
PUTB:   STA WV
        LDA QP
        MARK
        LML QL,#>SCR
        STA M+
        LDA WV
        LML QL,#>SCR
        LMH M+
        STA M+
        INC QL
        JNZ PUTB1
        INC QP
PUTB1:  RET PUTB

; ---- The card's routines go where they fail by way of R_FAIL
        LOOSE
SDNC:
SDOLD:
SDFAIL:
SDNOT:  RET FAIL

; ---- The card failed while the story ran: ask for it, and when a key is pressed start the
;      card and read that sector again
        LOOSE
CARDGONE:
        LDM UNDOK               ; (another card may come: UNDO.UND is not known now)
        STI #0
        LDA #<M_CARD
        CALL PMSG
        CALL KEY
        LDA #<M_CRLF
        CALL PMSG
        LDM COL
        STI #0
        CALL SDMNT
        JMP FAULT0

; ============================================================
;  The story on the card: sectors and slots
; ============================================================

; ---- The part of the story at FX and FH is wanted, and is on the card. A slot gives up what it holds, the
;      sector is read into it, and the table is told.
;
;      Which slot? HAND goes round all of them. One whose page was looked up since HAND was there last
;      gets a second chance: that is forgotten, and HAND goes on. The first that nobody has wanted for a whole
;      round is taken. (Taking them simply in turn, a third more sectors are read.) And the slot
;      that the program is in is passed over, for PCP says that it is there
        LOOSE
FAULT:  LDA PCP
        AND #$FE
        XOR HAND
        JZ  FAULT1
        LML HAND,#>USED         ; (either of its two pages)
        LDA M+
        OR  M+
        JZ  FAULT0
        LML HAND,#>USED
        STI #0
        STI #0
FAULT1: CALL HANDON,FAULT
        LOOSE
FAULT0: LML HAND,#>OWN          ; what the slot holds: its H,
        LDA M+
        STA T
        LML HAND,#>OWN
        INM
        LDA M+                  ;   and its X, which is its table's page
        LML T
        LMH A
        STI #0                  ; neither half of it is in RAM any more
        STI #0
        LDA FX                  ; which 64K: X + 1, 0 to 7. The story is on the card in parts of 128K, so the
        ADD #1                  ;   part is that halved, and the sector in it is its last bit and H, shifted right
        SHR A                   ; (the last bit is in the carry now,
        AND #$7F                ;   and the sum's carry came in at the top)
        STA T
        LDA FH
        SHR A
        STA C4
        LDA T                   ; the part's entry in the directory
        ADD #PARTS
        STA T
        LML T
        LDA M+
        STA C3
        LDA HAND
        STA BH
        LDA #0
        CALL SECIO
        LDA FH
        AND #$FE
        STA FH
        LML HAND,#>OWN          ; the slot holds this now
        STA M+
        LDA FX
        LML HAND,#>OWN
        INM
        STA M+
        LML FH,#>SCR            ; the table's page, FX, goes through the page SCR, to
        STA M+                  ;   leave A free
        LDA HAND
        LML FH,#>SCR
        LMH M+
        STA M+                  ; the sector's first half is in this RAM page,
        ADD #1
        STA M+                  ;   and its second in the next
        CALL HANDON
        RET FAULT

; ---- The next slot
        LOOSE
HANDON: LDA #2
        ADDS HAND
        XOR CTOP
        JNZ HANDON1
        LDA CBASE
        STA HAND
HANDON1:
        RET HANDON

; ---- Read or write the sector C3 C4, from or to the two pages at BH: A = 0 to read, 7 to
;      write. Then see that the card is still there. With the card taken out in the middle
;      of a sector, every byte after that reads as $FF and nothing says so. So the card is
;      asked something: command 58, "what are you?"
;
;      A sector is written by sd.asm's SDIO. It is read here, with the eight bits of a
;      byte written out and nothing sent: 20 steps a bit in place of 36. cpm.asm reads the same way.
        MACRO BITIN
        LDA MSR                 ; the card's bit, upside down, is bit 7,
        ADD A                   ;   and now it is in the carry,
        LDA SDS
        ADCS SDS                ;   and now at the bottom of SDS
        LDA #$2E                ; the clock falls: the card puts out its next bit,
        STA MCR
        LDA #$2A                ;   and rises
        STA MCR
        ENDM
; ---- Send command A. Four bytes are fetched and dropped first, for the gap that a card wants. (SDCMD's own
;      way in fetches 40, which only a card that is being started needs. So does cpm.asm)
        MACRO COMMAND
        STA C0
        LDM SDP
        STI #C0-4
        CALL SDCMD/SDCMD0
        ENDM
        LOOSE
SECIO:  JZ  SECIO1
        CALL SDIO
        JMP SECIO4
        LOOSE
SECIO1: LDA #$51                ; command 17: read one sector
        COMMAND
        XOR #$FF
        JNZ SDFAIL              ; its answer must be 0
        CALL SDCMD/SDWAIT       ; the card says $FE when it has found the sector
        XOR #$01
        JNZ SDFAIL
        LDM BL
        STI #0
        LDM SECN
        STI #2                  ; two pages
SECIO2: LDA BH                  ; get ready to store at BH and BL, as PUTB does
        LML BL,#>SCR
        STA M+
        BITIN
        BITIN
        BITIN
        BITIN
        BITIN
        BITIN
        BITIN
        BITIN
        LDA MSR                 ; the eighth bit. (The first one in was from before the first
        ADD A                   ;   clock, and has fallen out at the top)
        LDA SDS
        ADC A
        XOR #$FF
        LML BL,#>SCR
        LMH M+
        STA M+
        INC BL
        JNZ SECIO2
        INC BH
        DEC SECN
        JNZ SECIO2
        CALL SDX/SDRCV          ; two bytes of checksum, which nothing looks at
        CALL SDX/SDRCV
SECIO4: LDA #$7A
        COMMAND
        XOR #$FF
        JNZ SDFAIL              ; its answer must be 0: ready. No answer is no card
        LDM SECN                ; four more bytes of answer, and the card is let go
        STI #4
SECIO5: CALL SDX/SDRCV
        DEC SECN
        JNZ SECIO5
        CALL SDX/SDOFF
        RET SECIO

; ---- Forget every slot. CLRPT forgets where the dynamic memory is as well, which verify
;      wants for a while: then every byte of the story comes from the card
        LOOSE
CLRPT:  LDM DC
        STI #0
        LDM FO
        STI #$FF
CLRPT1: LDA FO                  ; pages $FF up to OWN: the tables, SCR (which does not mind) and OWN
        LML DC
        LMH A
        STI #0
        LML DC,#>USED
        STI #0
        INC DC
        JNZ CLRPT1
        INC FO
        XOR #>OWN+256           ; (the page after it)
        JNZ CLRPT1
        LDA DCH
        ADD #>DYN
        STA CBASE
        STA HAND
        RET CLRPT
        LOOSE
INITPT: CALL CLRPT
        LDM DC
        STI #0
INITPT1:
        LDA DC                  ; the dynamic memory is in RAM from DYN up,
        ADD #>DYN
        LML DC,#>PTLO
        STA M+
        LML A,#>OWN             ;   and all of it is marked as changed: the next save_undo keeps it all
        STI #1
        INC DC
        XOR DCH
        JNZ INITPT1
        RET INITPT

; ---- Read or write the dynamic memory, a sector at a time: A = 0 to read, 7 to write.
;      C3 and C4 are the first sector on the card
        LOOSE
DYNIO:  STA LI
        LDM DC
        STI #0
DYNIO1: LDA DC
        ADD #>DYN
        STA BH
        LML #<UNDV,#>UNDV
        LDA M+
        JZ  DYNIO3              ; a saved game: every sector
        LDA UNDOK
        JZ  DYNIO4              ; UNDO.UND new, or not this game's: every sector
        LDA BH                  ; or only the sectors whose pages were changed since save_undo
        LML A,#>OWN
        LDA M+
        STA T
        LDA BH
        ADD #1
        LML A,#>OWN
        LDA M+
        OR  T
        JZ  DYNIO2
DYNIO4: LDA BH                  ; and their marks go
        LML A,#>OWN
        STI #0
        STI #0
DYNIO3: LDA LI
        CALL SECIO
DYNIO2: INC C4
        LDA #2
        ADDS DC
        XOR DCH
        JNZ DYNIO1
        RET DYNIO
        PLACE
H_PRINTCHAR:
        LDA A1L
        CALL OUTC,NEXT
        PLACE
H_SOUND:
        LDA A1L                 ; sounds 1 and 2 are beeps. The rest are not there
        SUB #3
        JNC NEXT
        LDA #7
        CALL EMIT,NEXT
        PLACE
H_NEWLINE:
        LDA #13
        CALL OUTC,NEXT
        PLACE
H_PRINTNUM:
        CALL PNUM,NEXT

; ---- Print A1, a number with a sign
        LOOSE
PNUM:   LDA A1H
        JNN PNUM1
        LDA #'-'
        CALL OUTC
        CALL NEGA1
PNUM1:  LDM NI
        STI #<NUMEND
        STC A2L,#10
        STC A2H,#0
PNUM2:  CALL UDIV               ; the last digit is what is left of a division by 10
        DEC NI
        LDA RL
        ADD #'0'
        LML NI,#>NUMEND
        STA M+
        LDA A1L+
        OR  M+
        JNZ PNUM2
PNUM3:  LML NI,#>NUMEND
        LDA M+
        CALL OUTC
        INC NI
        XOR #<NUMEND
        JNZ PNUM3
        RET PNUM

; ============================================================
;  The screen. A word waits in WBUF until it is known whether it fits on the line: so the
;  text wraps at whole words. Frotz breaks lines the same way, and the tests need that:
;  a word is what follows a space, with that space, up to the next space or the first
;  character after a hyphen.
; ============================================================

; ---- One character of the story's text. 13 is a new line
        LOOSE
OUTC:   STA OCH
        JZ  OUTC4               ; 0 prints nothing
        LDA STAT
        JNZ OUTC5               ; the status line: straight out
        LDA OCH
        XOR #13
        JZ  OUTC3
        XOR #45                 ; (13 XOR 32: is it a space?)
        JZ  OUTC1
        LDA PREV
        XOR #'-'
        JNZ OUTC2
        LDA OCH
        XOR #'-'
        JZ  OUTC2
OUTC1:  CALL FLUSH
OUTC2:  LDA OCH
        STA PREV
        LML BLEN,#>WBUF
        STA M+
        INC BLEN
        XOR #WIDTH
        JNZ OUTC4
        CALL FLUSH              ; a word as long as a line
OUTC4:  RET OUTC
        LOOSE
OUTC3:  CALL FLUSH
        CALL NEWLINE
        RET OUTC
        LOOSE
OUTC5:  LDA VERS
        XOR #3
        JNZ OUT5                ; versions 5 and 8: the upper window, a table, or nowhere
        LDA OCH
        CALL EMIT
        INC SC
        RET OUTC

; ---- Print the word that waits. If it does not fit on the line it starts a new one, without
;      its space
        LOOSE
FLUSH:  LDM PREV
        STI #0
        LDM BI
        STI #0
        LML #<WMKV,#>WBUF       ; (versions 5 and 8) has the style changed inside the word? FLUSHS prints it
        LDA M+
        JNZ FLUSHS
        LDA BLEN
        JZ  FLUSH4
        ADD COL
        SUB #WIDTH+1
        JC  FLUSH2              ; it fits
        LML #0,#>WBUF
        LDA M+
        XOR #' '
        JNZ FLUSH1
        LDM BI
        STI #1
        LDA BLEN
        XOR #1
        JZ  FLUSH3              ; it was only a space
FLUSH1: CALL NEWLINE
FLUSH2: LML BI,#>WBUF
        LDA M+
        CALL EMIT
        INC COL
        INC BI
        XOR BLEN
        JNZ FLUSH2
FLUSH3: LDM BLEN
        STI #0
FLUSH4: RET FLUSH

; ---- A new line. After a screen of them it waits for a key
        LOOSE
NEWLINE:
        CALL CRLF
        INC LINES
        SUB PGL
        JC  NEWLINE1
        LDA #<M_MORE
        CALL PMSG
        CALL KEY
        LDA #<M_MORE2
        CALL PMSG
        LDM LINES
        STI #0
NEWLINE1:
        RET NEWLINE

; ---- The lower window's cursor to the start of the next line: down a row, if it is not on the last
        LOOSE
CRLF:   LDA #<M_CRLF
        CALL PMSG
        LDM COL
        STI #0
        LDA LROW
        XOR #24
        JZ  CRLF1
        INC LROW
CRLF1:  RET CRLF

; ---- Send the character in A
        LOOSE
EMIT:   STA EC
EMIT1:  LDA LSR
        AND #$20
        JZ  EMIT1
        LDA EC
        STA RBR
        RET EMIT

; ---- Wait for a key: A. Waiting stirs the random numbers
        LOOSE
KEY:
KEY0:   LDA LSR                 ; (tools/zork_bench.c watches this address: the ROM waits for a key)
        AND #1
        JNZ KEY1
        LDA STIR
        ADDS SEEDL
        JMP KEY0
        LOOSE
KEY1:   LDA RBR
        RET KEY

; ---- Print the message at A in the page MPG, up to its 0
        LOOSE
PMSG:   STA MP
PMSG1:  LDA MPG
        LML MP
        LMH A
        LDA M+
        JZ  PMSG2
        CALL EMIT
        INC MP
        JMP PMSG1
        LOOSE
PMSG2:  RET PMSG

; ---- Take a line into INBUF, of LMAX characters at the most. LEN is its length, and a 0
;      follows it
        LOOSE
READLN: LDM LEN
        STI #0
READLN1:
        LDA VERS
        XOR #3
        JNZ READLN6
        CALL KEY
        STA KC
READLN5:
        XOR #13
        JZ  READLN4
        XOR #5                  ; (13 XOR 8: Backspace)
        JZ  READLN3
        XOR #119                ; (8 XOR 127)
        JZ  READLN3             ; and Delete
        LDA KC
        JN  READLN1
        SUB #32
        JC  READLN1             ; Ctrl-C and its like do nothing
        LDA LEN
        XOR LMAX
        JZ  READLN1
        LDA KC
        LML LEN,#>INBUF
        STA M+
        CALL EMIT
        INC LEN
        JMP READLN1
        LOOSE
READLN3:
        LDA LEN
        JZ  READLN1
        DEC LEN
        LDA #<M_BS
        CALL PMSG
        JMP READLN1
        LOOSE
READLN4:
        LML LEN,#>INBUF
        STI #0
        CALL CRLF
        LDM LINES
        STI #0
        RET READLN
        LOOSE
READLN6:                        ; versions 5 and 8: the arrows are keys too, and one of them may end the line
        CALL KEYZ
        LDA KC
        JNN READLN7
        CALL ISTERM
        JZ  READLN8
        JMP READLN1
        LOOSE
READLN7:
        LDA KC
        JMP READLN5
        LOOSE
READLN8:
        LML LEN,#>INBUF         ; a key other than Enter ends it: no new line
        STI #0
        LDM LINES
        STI #0
        RET READLN

; ---- Is KC one of the keys in the story's table of those that end a line (the header's word $2E)?
;      A = 0 if it is. 255 in the table is all of them
        LOOSE
ISTERM: LML #$2E,#>DYN
        LDA M+
        STA PH
        LML #$2F,#>DYN
        LDA M+
        STA PL
        OR  PH
        JZ  ISTERM8
        LDM PX
        STI #$FF
        CALL PPAGE/SETP
ISTERM1:
        CALL RDB
        JZ  ISTERM8             ; the table's 0: it is not there
        XOR KC
        JZ  ISTERM9
        XOR KC
        XOR #255
        JNZ ISTERM1
ISTERM9:
        LDA #0
        RET ISTERM
        LOOSE
ISTERM8:
        LDA #1
        RET ISTERM

; ---- The status line: the room, which is the object in the first global, and the score and
;      the moves, which are the next two
        LOOSE
STATUS: CALL FLUSH
        LDA #<M_ST1
        CALL PMSG
        LDM STAT
        STI #1
        STI #1                  ; (SC: a space is there already)
        LDA #0
        GLOBTO A1
        LDA A1L
        JZ  STATUS0             ; (a story may have no room yet)
        CALL PRNAME
STATUS0:
        LDA #55
        CALL PAD
        LML #1,#>DYN
        LDA M+
        AND #2
        JNZ STATUS1             ; the story keeps the time, not a score
        LDA #<M_SCORE
        CALL PMSG
        LDM SC
        STI #62
        LDA #1
        GLOBTO A1
        CALL PNUM
        LDA #68
        CALL PAD
        LDA #<M_MOVES
        CALL PMSG
        LDM SC
        STI #75
        LDA #2
        GLOBTO A1
        JMP STATUS2
        LOOSE
STATUS1:
        LDA #<M_TIME
        CALL PMSG
        LDM SC
        STI #61
        LDA #1                  ; the hour,
        GLOBTO A1
        CALL PNUM
        LDA #':'
        CALL OUTC
        LDA #2                  ;   and the minutes with two digits
        GLOBTO A1
        LDA A1L
        SUB #10
        JNC STATUS2
        LDA #'0'
        CALL OUTC
STATUS2:
        CALL PNUM
        LDA #80
        CALL PAD
        LDM STAT
        STI #0
        LDA #<M_ST2
        CALL PMSG
        RET STATUS
; ---- Spaces up to column A
        LOOSE
PAD:    STA PADTO
PAD1:   LDA SC
        SUB PADTO
        JNC PAD2
        LDA #' '
        CALL OUTC
        JMP PAD1
        LOOSE
PAD2:   RET PAD
        PLACE
H_STATUS:
        CALL STATUS,NEXT

; ============================================================
;  read: a line is typed, put in the story's first buffer, and split into words in its
;  second: for each word where the dictionary has it, how long it is, and where it starts
; ============================================================
        PLACE
H_SREAD:
        LDA A1L                 ; where the two buffers are in RAM
        STA TBL
        LDA A1H
        ADD #>DYN
        STA TBP
        LDA A2L
        STA WBL
        LDA A2H
        ADD #>DYN
        STA WBP
        CALL STATUS
        LDA TBP                ; how long the story lets a line be, and one more
        LML TBL
        LMH A
        LDA M+
        SUB #1
        STA LMAX
        LDA #WIDTH-1            ; and it stays on its line of the screen
        SUB COL
        STA T
        SUB LMAX
        JNC SREAD1
        LDA T
        STA LMAX
SREAD1: CALL READLN
        LDA #1                  ; the line goes to the story in small letters, with its 0
        ADD TBL
        STA QL
        LDA #0
        ADC TBP
        STA QP
        LDM LI
        STI #0
SREAD2: LML LI,#>INBUF
        LDA M+
        STA KC
        SUB #'A'
        SUB #26
        JNC SREAD3
        LDA KC
        OR  #32
        STA KC
        LML LI,#>INBUF
        STA M+
SREAD3: LDA KC
        CALL PUTB
        INC LI
        LDA KC
        JNZ SREAD2
        LDM ZL
        STI #6
TOK0:   LDA WBP                ; the second buffer: how many words it has room for
        LML WBL
        LMH A
        LDA M+
        STA TMAX
        LDA #2                  ; the words go in from its third byte
        ADD WBL
        STA QL
        LDA #0
        ADC WBP
        STA QP
        LDM TI
        STI #0
        LDM NW
        STI #0
TOK1:   LML TI,#>INBUF          ; the next word. Spaces come between words
        LDA M+
        JZ  TOK9
        STA KC
        XOR #' '
        JNZ TOK2
        INC TI
        JMP TOK1
        LOOSE
TOK2:   LDA TI
        STA TS
        CALL ISSEP              ; one of the story's separators is a word by itself
        JZ  TOK4
TOK3:   INC TI                  ; or it goes on to a space, a separator or the end
        LML A,#>INBUF
        LDA M+
        JZ  TOK5
        STA KC
        XOR #' '
        JZ  TOK5
        CALL ISSEP
        JNZ TOK3
        JMP TOK5
        LOOSE
TOK4:   INC TI
TOK5:   LDM ZN                  ; the word as the dictionary has it: six characters of five
        STI #0                  ;   bits in four bytes (nine in six, in versions 5 and 8), filled up with 5s
        STC E3,#0
        STC E5,#0
        LDA TS
        STA TJ
ENC1:   LDA ZN
        SUB ZL
        JNC DICT
        LDA TJ
        XOR TI
        JZ  ENC5                ; the word is over: a 5
        LML TJ,#>INBUF
        LDA M+
        STA KC
        INC TJ
        LML #<CUSTV,#>CUSTV
        LDA M+
        JNZ ENCC
        LDA KC
        SUB #'a'
        SUB #26
        JNC ENC2
        ADD #32                 ; a small letter: 6 to 31
        JMP ENC4
        LOOSE
ENC2:   LDA #5                  ; anything else is from the third alphabet: a 5 first
        CALL ZPUT
        LDM TK
        STI #2
ENC3:   LDA TK
        ADD #<A2TAB
        LML A,#>A2TAB
        LDA M+
        XOR KC
        JZ  ENC7
        INC TK
        XOR #26
        JNZ ENC3
        LDA #6                  ; it is not in the table: a 6, and then its code in two halves
        CALL ZPUT
        LDA KC
        ADD A
        ADC A
        ADC A
        ADC A
        AND #7
        CALL ZPUT
        LDA KC
        AND #31
        JMP ENC4
        LOOSE
ENC7:   LDA TK
        ADD #6
        JMP ENC4
        LOOSE
ENC5:   LDA #5
ENC4:   CALL ZPUT
        JMP ENC1

; ---- Look the word up. The dictionary starts with its separators. Then comes how long an entry is, how many
;      there are, and the entries. A story's dictionary is in the order of its entries' bytes, read as one number,
;      the first byte the highest. So it is looked at by halves, as Frotz does: the middle entry of those the word
;      can still be tells which half it is in. 2,000 entries take 11 looks, not 2,000, and only 11 of the card's
;      sectors. (A dictionary of -CN entries is a story's own, in no order: all of its entries are looked at)
        LOOSE
DICT:   LML #<ENCV,#>ENCV
        LDA M+
        JNZ ENCOUT
        LDA DICTH
        STA PH
        LDA DICTL
        STA PL
        CALL PPAGE/SETP
        CALL RDB
        ADDS PL                 ; over the separators
        LDA #0
        ADCS PH
        CALL PPAGE/SETP
        CALL RDB
        STA ELEN
        CALL RDB
        STA CNH
        CALL RDB
        STA CNL
        LDA CNH
        OR  CNL
        JZ  DIC5                ; no entries at all
        LDA CNH
        JN  DIC0                ; less than 0: in no order. Counted up, -CN ends at 0
        LDA PL                  ; in order: the first entry it can be is entry 0,
        STA DBL
        LDA PH
        STA DBH
        STC DLL,#0,#0
        LDA CNL                 ;   and the last is entry CN - 1
        SUB #1
        STA DHL
        LDA CNH
        SBB #0
        STA DHH
DIB0:   LDA DHL                 ; none left between them? (the last less the first is less than 0)
        SUB DLL
        LDA DHH
        SBB DLH
        JN  DIC5
        LDA DLL                 ; the middle one: half of the first and the last added
        ADD DHL
        STA CNL
        LDA DLH
        ADC DHH                 ; (no carry: both are below 32,768)
        SHR A
        STA CNH
        LDA CNL
        SHR A                   ; (the high half's last bit comes in at the top)
        STA CNL
        LDA DBL                 ; where it is: the entries' start, and the middle one ELEN times
        STA DAL
        LDA DBH
        STA DAH
        LDA ELEN
        STA DK
DIB1:   LDA DAL
        ADD CNL
        STA DAL
        LDA DAH
        ADC CNH
        STA DAH
        DEC DK
        JNZ DIB1
        LDA DAL
        STA PL
        LDA DAH
        STA PH
        CALL PPAGE/SETP
        CALL RDB                ; its bytes, less the word's: the first that differs tells which half
        SUB E0
        JNZ DIB2
        CALL RDB
        SUB E1
        JNZ DIB2
        CALL RDB
        SUB E2
        JNZ DIB2
        CALL RDB
        SUB E3
        JNZ DIB2
        LDA ZL
        XOR #6
        JZ  DIC8                ; found
        CALL RDB                ; (versions 5 and 8: two bytes more)
        SUB E4
        JNZ DIB2
        CALL RDB
        SUB E5
        JZ  DIC8                ; found
DIB2:   JC  DIB3                ; (the carry is the SUB's: on if the entry is below the word)
        LDA CNL                 ; the entry is above the word: the last it can be is the one before
        SUB #1
        STA DHL
        LDA CNH
        SBB #0
        STA DHH
        JMP DIB0
        LOOSE
DIB3:   LDA CNL                 ; below: the first it can be is the one after
        ADD #1
        STA DLL
        LDA CNH
        ADC #0
        STA DLH
        JMP DIB0
        LOOSE
DIC0:   LDA PL+                 ; P is at an entry: is its first byte the same?
DIC1:   LMP
        LDA M+
        XOR E0
        JZ  DIC4
DIC2:   INC CNL
        JZ  DIC3
DIC6:   LDA ELEN                ; on to the next
        ADDS PL                 ; (A is PL now, and MAR is on PP: as after LDA PL+)
        JNC DIC1
        CALL PPAGE,DIC0
        LOOSE
DIC3:   INC CNH
        JNZ DIC6
DIC5:   LDM DAL                 ; it is not there: 0
        STI #0
        STI #0
        JMP DIC8
        LOOSE
DIC4:   LDA PL                  ; the first byte is: keep where the entry is, and look at the other three
        STA DAL
        LDA PH
        STA DAH
        CALL RDB
        CALL RDB
        XOR E1
        JNZ DIC7
        CALL RDB
        XOR E2
        JNZ DIC7
        CALL RDB
        XOR E3
        JNZ DIC7
        LDA ZL
        XOR #6
        JZ  DIC8                ; found
        CALL RDB                ; (versions 5 and 8: two bytes more)
        XOR E4
        JNZ DIC7
        CALL RDB
        XOR E5
        JZ  DIC8
DIC7:   LDA DAL                 ; no: P goes back to the entry
        STA PL
        LDA DAH
        XOR PH
        JZ  DIC2
        LDA DAH
        STA PH
        CALL PPAGE/SETP,DIC2
        LOOSE
DIC8:   LDA NW
        XOR TMAX
        JZ  TOK1                ; no room for more words
        LDA DAH
        OR  DAL
        JNZ DIC9
        LML #<TFLAGV,#>TFLAGV
        LDA M+
        JZ  DIC9
        LDA #4                  ; a tokenise that leaves a word that is not there as it was
        ADDS QL
        LDA #0
        ADCS QP
        INC NW
        JMP TOK1
        LOOSE
DIC9:   LDA DAH
        CALL PUTB
        LDA DAL
        CALL PUTB
        LDA TI
        SUB TS
        CALL PUTB
        LDA ZL                  ; where it starts in the first buffer: from its second byte, or its third in
        XOR #6                  ;   versions 5 and 8
        JZ  DIC10
        LDA #1
DIC10:  ADD TS
        ADD #1
        CALL PUTB
        INC NW
        JMP TOK1
        LOOSE
TOK9:   LDA #1                  ; no more words: say how many
        ADD WBL
        STA QL
        LDA #0
        ADC WBP
        STA QP
        LDA NW
        CALL PUTB,TOKX
        LOOSE
TOKX:   LDA ZL
        XOR #6
        JZ  NEXT
        JMP TOKX5

; ---- Is KC one of the story's separators? A = 0 if so
        LOOSE
ISSEP:  LDA DICTH
        STA PH
        LDA DICTL
        STA PL
        CALL PPAGE/SETP
        CALL RDB
        STA SN
ISSEP1: LDA SN
        JZ  ISSEP2
        DEC SN
        CALL RDB
        XOR KC
        JNZ ISSEP1
        RET ISSEP
        LOOSE
ISSEP2: LDA #1
        RET ISSEP

; ---- One more character, A, into the word for the dictionary: E0 to E3 are 32 bits that
;      move left (E0 to E5, 48, in versions 5 and 8). Each word of them starts with a bit: 1 in the last
;      word, which is the mark that the word ends there, and 0 in the others
        LOOSE
ZPUT:   STA ZV
        LDA ZN
        SUB ZL
        JNC ZPUT2               ; it has all its characters
        ADD #3
        JZ  ZPUT3               ; the last word starts
        ADD #3
        JNZ ZPUT1
        STC ZT,#$40             ; the one before it starts: a 0
        JMP ZPUT4
ZPUT3:  STC ZT,#$C0             ; a 1
ZPUT4:  CALL ZBITS
ZPUT1:  LDA ZV
        ADD A
        ADD A
        ADD A
        OR  #4
        STA ZT
        CALL ZBITS
        INC ZN
ZPUT2:  RET ZPUT
; ---- The bits of ZT above its lowest 1 go in
        LOOSE
ZBITS:  LDA ZT
        ADDS ZT
        LDA ZL                  ; (LDA, XOR and JZ keep the carry)
        XOR #6
        JZ  ZBITS1
        LDA E5
        ADCS E5
        LDA E4
        ADCS E4
ZBITS1: LDA E3
        ADCS E3
        LDA E2
        ADCS E2
        LDA E1
        ADCS E1
        LDA E0
        ADCS E0
        LDA ZT
        XOR #$80
        JNZ ZBITS
        RET ZBITS

; ============================================================
;  save, restore, restart, verify, quit
; ============================================================

        PLACE
H_SAVE: JMP BSAVE

; ---- restore. The file has to be this story's: its header's checksum is looked at first
        PLACE
H_RESTORE:
        JMP BRESTORE

        LOOSE
RSFAIL: LDA #<M_FAILED
        CALL PMSG
        JMP RESTART5

        PLACE
H_RESTART:
        CALL FLUSH,RESTART5

; ---- verify: add up every byte of the story as it is on the card, from byte $40 to its end
SUML    = A1L                   ; the sum: a register each, for the loop
SUMH    = A1H
        PLACE
H_VERIFY:
        LDA HLL
        OR  HLH
        JZ  BFALSE              ; a story that does not say how long it is
        CALL CLRPT
        STC SUML,#0
        STC SUMH,#0
        LDA HLL                 ; it ends at what its header says, doubled PSH times: twice, 4 or 8 times
        STA LENL
        LDA HLH
        STA LENH
        STC LENX,#0
        LDA PSH
        STA DC
VERIFY0:
        LDA LENL
        ADDS LENL
        LDA LENH
        ADCS LENH
        LDA LENX
        ADCS LENX
        DEC DC
        JNZ VERIFY0
        DEC LENX                ; (less 1, as PX is)
        LDM PL
        STI #$40
        LDM PH
        STI #0
VERIFY1:
        LDM STOP                ; this page is added up to its end, or
        STI #0
        LDA PH
        XOR LENH
        JNZ VERIFY2
        LDA PX
        XOR LENX
        JNZ VERIFY2
        LDA LENL                ;   if it is the last one, up to the story's
        STA STOP
        JZ  VERIFY5             ; (which can be right at its start)
VERIFY2:
        CALL PPAGE/SETP
VERIFY3:
        LDA PL+
        LMP
        LDA M+
        ADDS SUML
        JC  VERIFY6
VERIFY4:
        INC PL
        XOR STOP
        JNZ VERIFY3
        LDA PL                  ; at a page's end that is 0,
        JNZ VERIFY5
        INC PH                  ;   and the next page follows
        JNZ VERIFY1
        INC PX
        JMP VERIFY1
        LOOSE
VERIFY6:
        INC SUMH
        JMP VERIFY4
        LOOSE
VERIFY5:
        LDM PX
        STI #$FF
        CALL INITPT
        LML #$1C,#>DYN          ; is it what the header says?
        LDA M+
        XOR SUMH
        JNZ BFALSE
        LML #$1D,#>DYN
        LDA M+
        XOR SUML
        JMP BZ
        PLACE
H_QUIT: CALL FLUSH
HALT:   CALL KEY                ; (tools/zork_bench.c stops here) any key: start again
        JMP BOOT
; ---- What a story must not do: an instruction that its version has not got, and a stack
;      that is full. It says so and stops
        PLACE
H_BAD:  LDA #<M_BAD
        JMP FATAL
        LOOSE
STKFULL:
        LDA #<M_STACK
FATAL:  STA KC
        CALL FLUSH
        LDA KC
        CALL PMSG
        JMP HALT

; ============================================================
;  Versions 5 and 8: calls and returns. A call puts two words on the stack, as in version 3, but the second says
;  more: which 64K of the story the PC to come back to is in, in its top four bits, then how many values the call gave (0 to 7,
;  three bits), and in bit 0 whether its result is thrown away. Its low byte is how far the frame moved on: the
;  caller's frame is that far below. The first word is the PC: the store byte, or for a call whose result is thrown
;  away the last byte that was read
; ============================================================
        PLACE
H_CALLS:                        ; call_vs, and call_2s and call_1s from below: the result is stored
        STC QUIET,#0
        JMP DOCALL
        PLACE
H_CALLN:                        ; call_vn: the result is thrown away
        STC QUIET,#1
        JMP DOCALL
        PLACE
H_CALL1S:
        STC NARG,#1
        JMP H_CALLS
        PLACE
H_CALL1N:
        STC NARG,#1
        JMP H_CALLN
        PLACE
H_CALL2S:
        STC NARG,#2
        JMP H_CALLS
        PLACE
H_CALL2N:
        STC NARG,#2
        JMP H_CALLN
        PLACE
H_CALLVS2:
        STC QUIET,#0
        JMP MORE
        PLACE
H_CALLVN2:
        STC QUIET,#1
        JMP MORE

; ---- call_vs2 and call_vn2 have a second byte of kinds, for the operands 5 to 8. SHAPE leads here: both bytes
;      are read, and the first is read on as SH_N does it
        PLACE
SH_N2:  CALL BIG
        STA TY2
        LDA FT
        JMP SHN3
; ---- Then the instruction reads the other four, if the first four are all there, into ARGS+6 to ARGS+13
        LOOSE
MORE:   LDA NARG
        XOR #4
        JNZ DOCALL
        STC AI,#ARGS+6
MORE1:  LDA TY2
        ADD A                   ; the kind's first bit to the carry, the second to the sign
        JC  MORE3
        JN  MORE2
        ADD A                   ; 00: two bytes
        STA TY2
        CALL BIG
        JMP MORE4
MORE2:  ADD A                   ; 01: one byte
        STA TY2
        CALL ONE
        STC FT,#0
MORE4:  STA (AI)                ; the low byte, then the high byte
        INC AI
        LDA FT
        STA (AI)
        INC AI
        INC NARG
        XOR #8
        JNZ MORE1
        JMP DOCALL
MORE3:  JN  DOCALL               ; 11: there are no more
        ADD A                   ; 10: a variable
        STA TY2
        CALL ONE
        JZ  MORE5
        SUB #16
        JNC MORE6
        LOCALTO X
        JMP MORE7
MORE5:  POPTO X
        JMP MORE7
MORE6:  GLOBTO X
MORE7:  LDA XH
        STA FT
        LDA XL
        JMP MORE4

; ---- A = the next byte of the program
        LOOSE
ONE:    INC PCL
        JZ  ONE1
ONE2:   LMP
        LDA M+
        RET ONE
ONE1:   PAGEON ONE2

; ---- The call itself. A1 is the routine, packed. NARG counts it and its values: the second to the fourth are A2
;      to A4, the others are in ARGS+6 up already
        LOOSE
DOCALL:  LDA A1L+
        OR  M+
        JNZ DOCALL1
        LDA QUIET               ; routine 0 does nothing, and its answer is 0
        JNZ NEXT
        JMP STORE0
DOCALL1: LDA QUIET
        JNZ DOCALL2
        CALL AFTER              ; PC = the store byte, where the result goes
DOCALL2: LDA A2L                 ; the values go to ARGS, one after the other
        STA ARGS
        LDA A2H
        STA ARGS+1
        LDA A3L
        STA ARGS+2
        LDA A3H
        STA ARGS+3
        LDA A4L
        STA ARGS+4
        LDA A4H
        STA ARGS+5
        LDA SP                  ; is there room in the window for the routine? See SPILLIT
        SUB #144
        JC  DOCALL3
        LDA SP
        SUB #168
        JNC DOCALL4
        LDA FB
        SUB #145
        JC  DOCALL3
DOCALL4: CALL SPILLIT
DOCALL3: LDA PCH                 ; the first word: the PC
        LML SP,#>STKH
        STA M+
        LDA PCL
        LML SP,#>STKL
        STA M+
        INC SP
        JZ  STKFULL
        LDA PCX                 ; the second: which 64K, which is PCX + 1,
        ADD #1
        ADD A
        ADD A
        ADD A
        ADD A
        STA T
        LDA NARG                ;   how many values came with the routine,
        SUB #1
        ADD A
        OR  QUIET               ;   and whether the result is thrown away
        OR  T
        LML SP,#>STKH
        STA M+
        LDA SP                  ; how far the frame moves on
        ADD #16
        SUB FB
        LML SP,#>STKL
        STA M+
        INC SP
        JZ  STKFULL
        ADD #15
        STA FB
        CALL UNPACK             ; P = the routine's address
        LDA PL
        STA PCL
        LDA PH
        STA PCH
        LDA PX
        STA PCX
        STC PX,#$FF
        CALL PCPAGE/SETPC
        LDA PCL+
        LMP
        LDA M+                  ; how many locals. PC stands on that byte
        JZ  NEXT
        STA DC
        STC AI,#ARGS
        LDA NARG                ; the first locals are the values that came, as many as there are locals for
        SUB #1
        JZ  DOCALL6
        STA OV
DOCALL5: LML AI
        LDA M+
        LML SP,#>STKL
        STA M+
        INC AI
        LML A
        LDA M+
        LML SP,#>STKH
        STA M+
        INC AI
        INC SP
        JZ  STKFULL
        DEC DC
        JZ  NEXT
        DEC OV
        JNZ DOCALL5
DOCALL6: LDA #0                  ; and the rest are 0
        LML SP,#>STKL
        STA M+
        LML SP,#>STKH
        STA M+
        INC SP
        JZ  STKFULL
        DEC DC
        JNZ DOCALL6
        JMP NEXT

; ---- P = A1, a packed address: A1 shifted left PSH times. PX is which 64K it is in, less 1, as PCX is
        LOOSE
UNPACK: LDA A1L
        STA PL
        LDA A1H
        STA PH
        STC PX,#0
        LDA PSH
        STA DC
UNPACK1:
        LDA PL
        ADDS PL
        LDA PH
        ADCS PH
        LDA PX
        ADCS PX
        DEC DC
        JNZ UNPACK1
        DEC PX
        RET UNPACK

; ---- The stack's window is 256 words, STKL and STKH. A story may go deeper: version 5's can be 1024 words and
;      more. So when a call is made high in the window, the window's oldest 128 words are first put away, in the
;      next SPILL page (their low bytes, then their high bytes), and the other words move down by 128. The routine
;      that calls may then have its frame below the window: its locals are not needed until it is returned to, and
;      then they come back. A call spills if SP is 144 or more and the caller's frame starts at 130 or more (it is
;      all in the window after it), or if SP is 168 or more. No routine needs more than 86 words of the window,
;      so every frame fits. Six pages are 768 words: with them full, the stack is full
        LOOSE
SPILLIT:
        LDA SPN
        XOR #6
        JZ  STKFULL
        LDA SPN                 ; the page they go to: SCR has it at each place, for the stores
        ADD #>SPILL
        STA OV
        LDM DC
        STI #0
SPILL1: LDA OV
        LML DC,#>SCR
        STA M+
        INC DC
        JNZ SPILL1
        STC T,#128
SPILL2: LML DC,#>STKL           ; word DC: its low byte to the page's byte DC, its high byte to DC + 128
        LDA M+
        LML DC,#>SCR
        LMH M+
        STA M+
        LML DC,#>STKH
        LDA M+
        LML T,#>SCR
        LMH M+
        STA M+
        INC T
        INC DC
        JNN SPILL2
        STC DC,#0
        STC T,#128
SPILL3: LML T,#>STKL            ; and words 128 up move down
        LDA M+
        LML DC,#>STKL
        STA M+
        LML T,#>STKH
        LDA M+
        LML DC,#>STKH
        STA M+
        INC DC
        INC T
        XOR SP
        JNZ SPILL3
        LDA SP
        SUB #128
        STA SP
        LDA FB
        SUB #128                ; (below 0, it may be: the frame is part put away)
        STA FB
        INC SPN
        RET SPILLIT

; ---- A return: take the call's two words off the stack, as POPPC does. PC is set, but not its page: CALL
;      PCPAGE/SETPC after. LT is the second word's high byte. If the caller's frame is not all in the window, the
;      last SPILL page comes back first
        LOOSE
POPLINK:
        LDA FB
        SUB #16
        STA SP
        LML A,#>STKH
        LDA M+
        STA LT
        LML SP,#>STKL
        LDA M+
        STA DIST
        DEC SP
        LMH #>STKH
        LDA M+
        STA PCH
        LML SP,#>STKL
        LDA M+
        STA PCL
        LDA LT                  ; which 64K, less 1
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F
        SUB #1
        STA PCX
        LDA FB                  ; the caller's frame
        SUB DIST
        STA FB
        JC  UNSPILL             ; below the window,
        SUB #17
        JNC POPLK1
        LDA SPN                 ;   or its two words are, and they are not the stack's bottom
        JNZ UNSPILL
POPLK1: RET POPLINK
UNSPILL:
        DEC SPN
        LDA SP                  ; the window's words move up by 128
        STA DC
        JZ  UNSPL2
        ADD #128
        STA T
UNSPL1: DEC DC
        DEC T
        LML DC,#>STKL
        LDA M+
        LML T,#>STKL
        STA M+
        LML DC,#>STKH
        LDA M+
        LML T,#>STKH
        STA M+
        LDA DC
        JNZ UNSPL1
UNSPL2: LDA SPN                 ; and the page comes back below them. (PL is the page, after DC: LDA DC+ and LMP
        ADD #>SPILL             ;   aim MAR at the page's byte DC)
        STA PL
UNSPL3: LDA DC+
        LMP
        LDA M+
        LML DC,#>STKL
        STA M+
        INC DC
        JNN UNSPL3
        STC T,#0
UNSPL4: LDA DC+
        LMP
        LDA M+
        LML T,#>STKH
        STA M+
        INC T
        INC DC
        JNZ UNSPL4
        LDA SP
        ADD #128
        STA SP
        LDA FB
        ADD #128
        STA FB
        RET POPLINK

; ---- Return from a routine with V: to the store byte, or for a call whose result is thrown away, to the next
;      instruction
        LOOSE
RETV5:  CALL POPLINK
        CALL PCPAGE/SETPC
        LDA LT
        AND #1
        JNZ NEXT
        LDA PCL+
        JMP STORE1
        PLACE
H_RTRUE5:
        STC VL,#1
        STC VH,#0
        JMP RETV5
        PLACE
H_RFALSE5:
        STC VL,#0
        STC VH,#0
        JMP RETV5
        PLACE
H_RETURN5:
        LDA A1L
        STA VL
        LDA A1H
        STA VH
        JMP RETV5
        PLACE
H_RETPOP5:
        POPTO V
        JMP RETV5
        PLACE
H_PRINTRET5:
        CALL PRLIT
        LDA #13
        CALL OUTC,H_RTRUE5

; ---- catch: the frame's mark. Frames are told apart by where they are in the whole stack: SPN x 128 + FB
        PLACE
H_CATCH:
        CALL FRAME
        JMP STORE
; ---- V = the mark
        LOOSE
FRAME:  LDA SPN
        SHR A                   ; SPN x 128: the half that goes to the high byte, and bit 0 to the carry
        AND #$7F
        STA VH
        LDA #0
        SHR A
        ADD FB
        STA VL
        LDA #0
        ADCS VH
        RET FRAME
; ---- throw A1, A2: return A1 from the frame that A2 marks. The frames above it are let go
        PLACE
H_THROW:
        LDA A1L
        STA XL
        LDA A1H
        STA XH
        LDA A2L
        STA A3L
        LDA A2H
        STA A3H
        JMP THROW1
        LOOSE
THROW1: CALL FRAME              ; (V is A2: so A2 goes to A3 first)
        LDA VL
        XOR A3L
        JNZ THROW2
        LDA VH
        XOR A3H
        JZ  THROW3
THROW2: LDA SPN                 ; it is not this frame. But at the bottom there is no frame to let go
        JNZ THROW4
        LDA FB
        SUB #17
        JC  H_BAD
THROW4: CALL POPLINK
        JMP THROW1
THROW3: LDA XL
        STA VL
        LDA XH
        STA VH
        JMP RETV5
; ---- check_arg_count A1: did the call give the routine A1 values or more? The call's second word says how many
        PLACE
H_CHECKARG:
        LDA FB
        SUB #16
        LML A,#>STKH
        LDA M+
        SHR A
        AND #7
        SUB A1L
        JC  BFALSE
        JMP BTRUE
; ---- piracy: the story asks whether it is a copy that was sold. It is
        PLACE
H_PIRACY:
        JMP BTRUE

; ---- The extended instructions: $BE, then a byte n. They are HANDLER's $B0 + n, with a byte of kinds as SH_N has it
        PLACE
SH_EXT: CALL ONE
        SUB #16
        JNC H_BAD
        ADD #$C0
        STA OP
        JMP SH_N

; ---- log_shift and art_shift A1, A2: A1 shifted left by A2 places, or right if A2 is less than 0. Shifted
;      right, log_shift brings in 0s at the top and art_shift A1's sign
        PLACE
H_LOGSHIFT:
        STC LT,#0
        JMP SHIFT
        PLACE
H_ARTSHIFT:
        STC LT,#$80
        JMP SHIFT
        LOOSE
SHIFT:  LDA A2L
        JN  SHIFT3
        JZ  SHIFT2
        STA DC
SHIFT1: LDA A1L
        ADDS A1L
        LDA A1H
        ADCS A1H
        DEC DC
        JNZ SHIFT1
SHIFT2: LDA A1L
        STA VL
        LDA A1H
        STA VH
        JMP STORE
SHIFT3: XOR #$FF                ; so many places right
        ADD #1
        STA DC
SHIFT4: LDA A1H                 ; the carry is the bit that comes in: A1's sign, if LT says so
        AND LT
        ADD A
        LDA A1H
        SHR A
        STA A1H
        LDA A1L
        SHR A
        STA A1L
        DEC DC
        JNZ SHIFT4
        JMP SHIFT2

; ============================================================
;  Versions 5 and 8: objects. Each is 14 bytes: 6 of attributes (48 of them), then its parent, its sibling and its
;  child, and where its properties are, a word each. OB is where object 0 would be: 112 bytes after the table's
;  start, for the 63 defaults of the properties come first
; ============================================================
PARENT5 = 6
SIBLING5 = 8
CHILD5  = 10
PROPS5  = 12

; ---- X = the word \1: the object that the next routines work on
        MACRO TOX
        LDA \1L
        STA XL
        LDA \1H
        STA XH
        ENDM

; ---- P = byte FO of object X: OB + 14 x X + FO. 14 x X is 2 x X, 4 x X and 8 x X added up: T and OH hold
;      the one that is doubled
        LOOSE
OBJ5:   LDA XL
        ADD A
        STA PL
        STA T
        LDA XH
        ADC A
        STA PP
        STA OH
        LDA T                   ; 4 x X
        ADDS T
        LDA OH
        ADCS OH
        LDA T
        ADDS PL
        LDA OH
        ADCS PP
        LDA T                   ; 8 x X
        ADDS T
        LDA OH
        ADCS OH
        LDA T
        ADDS PL
        LDA OH
        ADCS PP
        LDA FO
        ADDS PL
        LDA #0
        ADCS PP
        LDA OBL
        ADDS PL
        LDA OBP
        ADCS PP
        RET OBJ5
; ---- V = the word FO of object X
        LOOSE
ORD5:   CALL OBJ5
        WORDTO V
        RET ORD5
; ---- The word FO of object X = V
        LOOSE
OWR5:   CALL OBJ5
        CALL PUTW
        RET OWR5

        PLACE
H_GETPARENT5:
        TOX A1
        STC FO,#PARENT5
        CALL ORD5,STORE
        PLACE
H_GETSIB5:
        TOX A1
        STC FO,#SIBLING5
        JMP GETREL5
        PLACE
H_GETCHILD5:
        TOX A1
        STC FO,#CHILD5
GETREL5:
        CALL ORD5               ; it is stored, and there is a branch if there is one
        CALL PUTV
        LDA VL
        OR  VH
        JNZ BTRUE
        JMP BFALSE
        PLACE
H_JIN5: LDA A2L                 ; (V is A2: A2 goes to A3 first)
        STA A3L
        LDA A2H
        STA A3H
        TOX A1
        STC FO,#PARENT5
        CALL ORD5
        LDA VL
        XOR A3L
        JNZ BFALSE
        LDA VH
        XOR A3H
        JMP BZ

; ---- Attribute A2 of object A1: as ATTR does it
        LOOSE
ATTR5:  LDA A2L
        AND #7
        ADD #<MASKT
        LML A,#>MASKT
        LDA M+
        STA MASK
        LDA A2L
        SHR A
        SHR A
        SHR A
        AND #$1F
        STA FO
        TOX A1
        CALL OBJ5
        LDA PL+
        LMP
        LDA M+
        RET ATTR5
        PLACE
H_TESTATTR5:
        CALL ATTR5
        AND MASK
        JNZ BTRUE
        JMP BFALSE
        PLACE
H_SETATTR5:
        CALL ATTR5
        OR  MASK
        JMP CLRATTR1
        PLACE
H_CLRATTR5:
        CALL ATTR5
        OR  MASK
        XOR MASK
        JMP CLRATTR1

; ---- Take object A1 out of the tree, as UNLINK does. X walks from the parent's child along the siblings, and LF
;      is the field of X that may name A1. (V is A2, and A4 holds X for a moment)
        LOOSE
UNLINK5:
        TOX A1
        STC FO,#PARENT5
        CALL ORD5
        LDA VL
        OR  VH
        JZ  UNLK53              ; no parent: nothing to do
        STC LF,#CHILD5
UNLK51: TOX V
        LDA LF
        STA FO
        CALL ORD5
        LDA VL
        OR  VH
        JZ  UNLK53
        LDA VL
        XOR A1L
        JNZ UNLK52
        LDA VH
        XOR A1H
        JZ  UNLK54
UNLK52: STC LF,#SIBLING5
        JMP UNLK51
UNLK54: LDA XL                  ; X's field LF names A1: it names A1's sibling instead
        STA A4L
        LDA XH
        STA A4H
        TOX A1
        STC FO,#SIBLING5
        CALL ORD5
        TOX A4
        LDA LF
        STA FO
        CALL OWR5
        TOX A1                  ; and A1 has no parent and no sibling
        STC VL,#0
        STC VH,#0
        STC FO,#PARENT5
        CALL OWR5
        STC FO,#SIBLING5
        CALL OWR5
UNLK53: RET UNLINK5
        PLACE
H_REMOVE5:
        CALL UNLINK5,NEXT
        PLACE
H_INSERT5:
        LDA A2L
        STA A3L
        LDA A2H
        STA A3H
        JMP INSERT5
        LOOSE
INSERT5:
        CALL UNLINK5            ; object A1 becomes the first child of A3
        TOX A3
        STC FO,#CHILD5
        CALL ORD5
        TOX A1
        STC FO,#SIBLING5
        CALL OWR5
        LDA A1L
        STA VL
        LDA A1H
        STA VH
        TOX A3
        STC FO,#CHILD5
        CALL OWR5
        LDA A3L
        STA VL
        LDA A3H
        STA VH
        TOX A1
        STC FO,#PARENT5
        CALL OWR5,NEXT

; ---- P = where object A1's table is: PTAB comes here in versions 5 and 8
        LOOSE
PTAB5:  TOX A1
        STC FO,#PROPS5
        CALL OBJ5
        JMP PTAB1

; ============================================================
;  Versions 5 and 8: properties. The size byte has the number in its low 6 bits. If its top bit is off, the
;  property is 1 byte long, or 2 if bit 6 is on. If it is on, a second size byte follows with the length in its
;  low 6 bits, and 0 there is 64
; ============================================================
; ---- P is on a property's size byte, and SZ is that byte: PLN = its length, and P moves on to its bytes
        LOOSE
SIZE5:  INC PL
        JNZ SIZE51
        INC PP
SIZE51: LDA SZ
        JN  SIZE53
        AND #$40
        JZ  SIZE52
        STC PLN,#2
        RET SIZE5
SIZE52: STC PLN,#1
        RET SIZE5
SIZE53: LDA PL+
        LMP
        LDA M+
        AND #63
        JNZ SIZE54
        LDA #64
SIZE54: STA PLN
        INC PL
        JNZ SIZE55
        INC PP
SIZE55: RET SIZE5
; ---- Look for property A2 of object A1, as FINDP does. A = 0: found, P is at its bytes, PLN is its length
        LOOSE
FINDP5: CALL PROPS
FINDP51:
        LDA PL+
        LMP
        LDA M+
        STA SZ
        AND #63
        SUB A2L
        JZ  FINDP52
        JC  FINDP53             ; a lower number: it is not there (and A is not 0)
        CALL SIZE5
        LDA PLN
        ADDS PL
        JNC FINDP51
        INC PP
        JMP FINDP51
FINDP52:
        CALL SIZE5
        LDA #0
FINDP53:
        RET FINDP5

        PLACE
H_GETPROP5:
        CALL FINDP5
        JNZ GETPROP5
        LDA PLN
        XOR #1
        JNZ GETPROP1
        LDA PL+                 ; one byte
        LMP
        LDA M+
        JMP STOREB
        LOOSE
GETPROP5:
        LDA A2L                 ; the default is the table's word A2 - 1: 114 bytes before object 0 there is
        ADD A                   ;   property 1's
        SUB #114
        STA T
        LDA #0
        SBB #0
        STA PP
        LDA T
        ADD OBL
        STA PL
        LDA OBP
        ADCS PP
        WORDTO V
        JMP STORE
        PLACE
H_GETPADDR5:
        CALL FINDP5
        JNZ STORE0
        LDA PL
        STA VL
        LDA PP
        SUB #>DYN
        STA VH
        JMP STORE
        PLACE
H_GETNEXTP5:
        LDA A2L
        JNZ GETNEXT5
        CALL PROPS
        JMP GETNEXT6
        LOOSE
GETNEXT5:
        CALL FINDP5
        LDA PLN
        ADDS PL
        LDA #0
        ADCS PP
GETNEXT6:
        LDA PL+
        LMP
        LDA M+
        AND #63
        JMP STOREB
        PLACE
H_GETPLEN5:
        LDA A1L+
        OR  M+
        JZ  STORE0
        LDA A1L                 ; the byte before the property's bytes
        SUB #1
        STA PL
        LDA A1H
        SBB #0
        ADD #>DYN
        STA PP
        LDA PL+
        LMP
        LDA M+
        JN  GETPLEN52
        AND #$40                ; there is one size byte: 1 or 2
        JZ  GETPLEN51
        LDA #2
        JMP STOREB
GETPLEN51:
        LDA #1
        JMP STOREB
        LOOSE
GETPLEN52:
        AND #63                 ; it is the second: the length
        JNZ STOREB
        LDA #64
        JMP STOREB
        PLACE
H_PUTPROP5:
        CALL FINDP5
        JNZ NEXT
        LDA A3L
        STA VL
        LDA A3H
        STA VH
        LDA PLN
        XOR #1
        JZ  PUTPROP1
        CALL PUTW,NEXT

; ---- print_paddr: the address is 4 or 8 times A1
        PLACE
H_PRINTPADDR5:
        CALL UNPACK
        CALL PRINTZ,PRADDR1

; ---- Version 5's screen, streams and tables. Their code is beyond the places, at the end
        PLACE
H_SAVEU5:
        JMP BSAVEU5
        PLACE
H_RESTU5:
        JMP BRESTU5
        PLACE
H_AREAD5:
        JMP BAREAD5
        PLACE
H_TOKEN5:
        JMP BTOKEN5
        PLACE
H_ENCODE5:
        JMP BENCODE5
        PLACE
H_SPLIT5:
        JMP B_SPLIT5
        PLACE
H_SETWIN5:
        JMP B_SETWIN5
        PLACE
H_ERASEW5:
        JMP B_ERASEW5
        PLACE
H_ERASEL5:
        JMP B_ERASEL5
        PLACE
H_SETCUR5:
        JMP B_SETCUR5
        PLACE
H_GETCUR5:
        JMP B_GETCUR5
        PLACE
H_STYLE5:
        JMP B_STYLE5
        PLACE
H_OSTREAM5:
        JMP B_OSTREAM5
        PLACE
H_PRINTCHAR5:
        JMP B_PRINTCHAR5
        PLACE
H_READCHAR5:
        JMP B_READCHAR5
        PLACE
H_PRTABLE5:
        JMP B_PRTABLE5
        PLACE
H_SCANTAB5:
        JMP B_SCANTAB5
        PLACE
H_COPYTAB5:
        JMP B_COPYTAB5
        PLACE
H_SETFONT5:
        JMP B_SETFONT5
        PLACE
H_PRINTUNI5:
        JMP B_PRINTUNI5
        PLACE
H_CHECKUNI5:
        JMP B_CHECKUNI5

        MACRO SDFOLDER
        STI #F_Z
        ENDM
        LOOSE
        INCLUDE ../../shared/sd.asm
; ============================================================
;  Power on
; ============================================================

; ---- The same byte 16 times
        MACRO TIMES16
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        ENDM

START:  LDA #$83        ; UART: 115,200 baud, 8 bits, no parity. (Always store to the
        STA LCR         ;   UART by naming its cell, never with STI or STA M+.)
        STA FCR         ; $83 is right here too: FIFOs on, and flow control at 8 characters
        LDA #4          ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        LDA #$03        ; 8 bits, no parity, and the speed switch off
        STA LCR
        LDA #$22        ; flow control on
        STA MCR

; ROM cannot be read as data, so the tables and the messages are stored into RAM here.


        AT   TABS
MASKT   = HERE                  ; an attribute's bit
        STI #$80
        STI #$40
        STI #$20
        STI #$10
        STI #$08
        STI #$04
        STI #$02
        STI #$01
A2TAB   = HERE                  ; the third alphabet: its first two are not characters
        STI #1
        STI #13
        TEXT "0123456789.,!?_#'"
        STI #34
        TEXT "/\-:()"
        STI #0                  ; (a row of bytes with a 0 at its end goes into the ROM as one block)
        AT   MSGS+16
M_INIT  = HERE                  ; clear the screen, let lines 2 to 24 scroll, and go to the last line
        STI #27
        TEXT "[2J"
        STI #27
        TEXT "[2;24r"
        STI #27
        TEXT "[24H\0"
M_ST1   = HERE                  ; the status line: keep the cursor, go to the top, white on black
        STI #27
        STI #'7'
        STI #27
        TEXT "[H"
        STI #27
        TEXT "[7m \0"
M_ST2   = HERE                  ; and back
        STI #27
        TEXT "[m"
        STI #27
        TEXT "8\0"
M_SCORE = HERE
        TEXT "Score: \0"
M_MOVES = HERE
        TEXT "Moves: \0"
M_MORE  = HERE
        TEXT "[MORE]\0"
M_MORE2 = HERE                  ; rub that out
        STI #13
        STI #27
        TEXT "[K\0"
M_BS    = HERE
        STI #8
        STI #32
        STI #8
        STI #0
M_NOCARD = HERE
        TEXT "No card\0"
M_NOSTORY = HERE
        TEXT "No story\0"
M_NOT   = HERE
        TEXT "Not a story\0"
M_BIG   = HERE
        TEXT "Too big to play here\0"
M_PART  = HERE
        TEXT "Not on the card: \0"
M_SHORT = HERE
        TEXT "Cut short: \0"
M_PICK  = HERE
        TEXT "Which? \0"
M_CARD  = HERE
        TEXT "\r\nCard? \0"
M_NAME  = HERE
        TEXT "File: \0"
M_FAILED = HERE
        TEXT "Failed\r\n\0"
M_BAD   = HERE
        TEXT "\r\nBad code\0"
M_STACK = HERE
        TEXT "\r\nStack full\0"
M_TIME  = HERE
        TEXT "Time: \0"
M_CRLF  = HERE
        TEXT "\r\n\0"
NUMEND  = HERE+6                ; a number's digits are put here, the last one first

        LDM SEEDL
        STI #$67
        STI #$2B
        STI #1                  ; (STIR)

; ---- Find the stories on the card: every file with .Z in its name. With one, start it.
;      With more, show them and ask which.
BOOT:   LDM MPG
        STI #>MSGS
        LDM STAT
        STI #0
        LDA #<M_INIT
        CALL PMSG
        LDM R_FAIL
        STI #>NOCARD
        STI #<NOCARD
        CALL SDMNT
        LDM NST
        STI #0
BOOT1:  LML DOFF,#>SDBUF
        LDA M+
        JZ  BOOT4                 ; no file here
BOOT2:  LDA M+
        JZ  BOOT4                 ; the name ended, with no .Z in it
        XOR #'.'
        JNZ BOOT2
        LDA M+
        AND #$DF                ; (.z will do too)
        XOR #'Z'
        JZ  BOOT8
        XOR #'Z'
        JNZ BOOT2
        JMP BOOT4
        LOOSE
BOOT8:  LDA M+                  ; and one character after it: NAME.Z8B is the second part of NAME.Z8, not a story
        JZ  BOOT4
        LDA M+
        JNZ BOOT2
BOOT3:  INC NST                 ; a story: keep its entry, and show its number and its name
        SUB #10                 ;   1 to 9, and then A, B, C
        JC  BOOT9
        ADD #'A'-'9'-1
BOOT9:  ADD #'0'+10
        CALL EMIT
        LDA #' '
        CALL EMIT
        LDA SLOT
        LML NST,#>LIST
        STA M+
        LDM MPG
        STI #>SDBUF
        LDA DOFF
        CALL PMSG
        LDM MPG
        STI #>MSGS
        LDA #<M_CRLF
        CALL PMSG
        LDA NST
        XOR #22
        JZ  BOOT5                 ; 22, up to M, are all that the screen has lines for
BOOT4:  CALL SDNXT
        JNZ BOOT1
BOOT5:  LDA NST
        JZ  NOSTORY
        XOR #1
        JZ  BOOT7                 ; one story: (A is 0) it is the one
        LDA #<M_PICK
        CALL PMSG
BOOT6:  CALL KEY
        SUB #'1'                ; 1 to 9 are now 0 to 8. A is 16, and a is 48
        STA T
        SUB #9
        JC  BOOT10
        LDA T                   ; a letter: small or not, A is story 10, which is 9 here
        AND #$DF
        SUB #16
        JC  BOOT6
        ADD #9
        STA T
BOOT10: LDA T
        SUB NST
        JNC BOOT6                 ; no such story
        LDA T
BOOT7:  ADD #1
        LML A,#>LIST
        LDA M+
        STA STORY
        LML #<RSTV,#>RSTV       ; (a story new to the machine has no bits to keep)
        STI #0

; ---- Start the story, from its first sector. restart comes here too.
LOAD:   LDM R_FAIL
        STI #>NOCARD
        STI #<NOCARD
        LDA #<M_INIT
        CALL PMSG
        LDA STORY
        STA C3
        STA PARTS
        LDM C4
        STI #0
        LDM BH
        STI #>DYN
        LDM CTOP
        STI #>CEND
        LDA #0
        CALL SECIO              ; the first sector: the header is in it
        LML #0,#>DYN            ; the version: 3, 5 or 8
        LDA M+
        STA VERS
        LDM PSH                 ; (a packed address is twice as much in version 3: this counts so for the story's length)
        STI #1
        XOR #3
        JZ  LD5
        XOR #6                  ; (3 XOR 5)
        JNZ LD4
        LDM PSH                 ; 4 times in version 5,
        STI #2
        JMP LD6
LD4:    XOR #13                 ; (5 XOR 8)
        JNZ NOTSTORY
        LDM PSH                 ;   and 8 times in version 8
        STI #3
LD6:    LDM CTOP                ; the slots end lower: the stack's oldest words and some tables are kept above them
        STI #>V5TAB
LD5:    LML #$0E,#>DYN          ; where the story's static memory starts: its high byte.
        LDA M+                  ;   Everything below that is read now, in whole sectors
        JNZ LD7
        LML #$0F,#>DYN          ; it starts after the header, at $40 or later: a file that says
        LDA M+                  ;   less is no story
        SUB #$40
        JC  NOTSTORY
        LDA #0
LD7:    OR  #1
        ADD #1
        JC  TOOBIG              ; (64K of it)
        STA DCH                 ; so many pages
        LDA CTOP                ; there has to be room for MINSLOT slots after it: CTOP less DCH
        SUB DCH                 ;   is more than >DYN and MINSLOT's pages
        JC  TOOBIG
        SUB #DYNPG+2*MINSLOT+1
        JC  TOOBIG
        LDA #0
        CALL DYNIO              ; all of it (C4 is 0)
        LDM DC                  ; bytes $06 to $1B of the header go into cells
        STI #6
        LDM T
        STI #HDR
LD3:    LML DC,#>DYN
        LDA M+
        LML T                   ; (MAR = the cell that T points at)
        STA M+
        INC T
        INC DC
        XOR #$1C
        JNZ LD3
        CALL FPART              ; the story's other parts, if it has any, and is each file as long as it should be
        CALL TABLES
        LDA HDR+7               ; where the globals are in RAM,
        STA GBL
        LDA HDR+6
        ADD #>DYN
        STA GBP
        LDA HDR+5               ;   and where object 0 would be, if there was one. The table starts with
        ADD #53                 ;   the 31 defaults of the properties, a word each, and object 1 follows
        STA OBL
        LDA HDR+4
        ADC #>DYN
        STA OBP
        LDA VERS                ; in versions 5 and 8 there are 63 defaults, and an object is 14 bytes: 112
        XOR #3
        JZ  LD8
        LDA OBL
        ADD #112-53
        STA OBL
        LDA #0
        ADCS OBP
LD8:
        LML #1,#>DYN            ; tell the story what this interpreter can do
        LDA M+
        AND #FLAGAND
        OR  #FLAGOR
        LML #1,#>DYN
        STA M+
        LDM PX
        STI #$FF
        LDM SP
        STI #0
        LDM FB
        STI #15
        LDM SPN
        STI #0
        LDM COL
        STI #0
        STI #0                  ; (BLEN)
        STI #0                  ; (PREV)
        STI #0                  ; (LINES)
        LML #<WMKV,#>WBUF       ; and no marks of style in it
        STI #0
        LDM WIN                 ; text to the lower window, which is all of the screen but the status line,
        STI #0
        STI #0                  ; (UH)
        STI #1                  ; (UROW)
        STI #1                  ; (UCOL)
        STI #24                 ; (LROW)
        STI #PAGELEN            ; (PGL)
        STI #0                  ; (NOSCR)
        STI #0                  ; (S3N)
        LDM STAT
        STI #0
        LML #<FONTV,#>FONTV
        STI #1
        STI #0                  ; (TERMV)
        STI #0                  ; (TFLAGV)
        STI #0                  ; (ENCV)
        STI #0                  ; (SVKV)
        STI #0                  ; (UNDV)
        LDM UNDOK
        STI #0
        CALL INITPT
        CALL ALPHA
        LDA VERS
        XOR #3
        JZ  LD9
        CALL INIT5              ;   or all of it, in versions 5 and 8
LD9:
        LDM R_FAIL              ; from now on a card that fails is asked for, and the story goes on
        STI #>CARDGONE
        STI #<CARDGONE
        LDM PCP                 ; (the program is in no slot yet)
        STI #0
        LDM PCX                 ; where the program starts, less 1: PC stands on the last byte that was read
        STI #$FF
        LDA HDR+1
        SUB #1
        STA PCL
        LDA HDR+0
        SBB #0
        STA PCH
        CALL PCPAGE/SETPC,NEXT

; ============================================================
;  The tables that an instruction's first byte leads by, SHAPE and HANDLER. They are made for each story,
;  for versions 5 and 8 have instructions that version 3 has not, and some that are done another way.
;  Version 3's are made first; TABLE5 then puts in what is not the same
; ============================================================
TABLES:
; ---- SHAPE: for each first byte of an instruction, the byte that DISP reaches the code for its operands by.
;      The kinds come in runs of 16, but for the instructions that have none
        AT   SHAPE
        LDA #@SH_BB             ; $00: a byte and a byte
        TIMES16
        TIMES16
        LDA #@SH_BV             ; $20: a byte and a variable
        TIMES16
        TIMES16
        LDA #@SH_VB             ; $40: a variable and a byte
        TIMES16
        TIMES16
        LDA #@SH_VV             ; $60: two variables
        TIMES16
        TIMES16
        LDA #@SH_L              ; $80: two bytes
        TIMES16
        LDA #@SH_B              ; $90: a byte
        TIMES16
        LDA #@SH_V              ; $A0: a variable
        TIMES16
        STI #@H_RTRUE           ; $B0: no operands. So these are the instructions themselves
        STI #@H_RFALSE
        STI #@H_PRINT
        STI #@H_PRINTRET
        STI #@NEXT              ; nop
        STI #@H_SAVE
        STI #@H_RESTORE
        STI #@H_RESTART
        STI #@H_RETPOP
        STI #@H_POP
        STI #@H_QUIT
        STI #@H_NEWLINE
        STI #@H_STATUS
        STI #@H_VERIFY
        STI #@H_BAD
        STI #@H_BAD
        LDA #@SH_N              ; $C0: a byte says how many there are, and what kinds
        TIMES16
        TIMES16
        TIMES16
        TIMES16

; ---- HANDLER: for each first byte, the byte that DISP reaches the instruction itself by
        AT   HANDLER
        STI #@H_BAD             ; $00: two operands
        STI #@H_JE
        STI #@H_JL
        STI #@H_JG
        STI #@H_DECCHK
        STI #@H_INCCHK
        STI #@H_JIN
        STI #@H_TEST
        STI #@H_OR
        STI #@H_AND
        STI #@H_TESTATTR
        STI #@H_SETATTR
        STI #@H_CLRATTR
        STI #@H_STOREV
        STI #@H_INSERT
        STI #@H_LOADW
        STI #@H_LOADB           ; $10
        STI #@H_GETPROP
        STI #@H_GETPADDR
        STI #@H_GETNEXTP
        STI #@H_ADD
        STI #@H_SUB
        STI #@H_MUL
        STI #@H_DIV
        STI #@H_MOD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        AT   HANDLER+$80
        STI #@H_JZ              ; $80: one operand
        STI #@H_GETSIB
        STI #@H_GETCHILD
        STI #@H_GETPARENT
        STI #@H_GETPLEN
        STI #@H_INC
        STI #@H_DEC
        STI #@H_PRINTADDR
        STI #@H_BAD
        STI #@H_REMOVE
        STI #@H_PRINTOBJ
        STI #@RETURN            ; ret
        STI #@JUMP              ; jump
        STI #@H_PRINTPADDR
        STI #@H_LOAD
        STI #@H_NOT
        AT   HANDLER+$E0
        STI #@H_CALL            ; $E0: any number of operands
        STI #@H_STOREW
        STI #@H_STOREB
        STI #@H_PUTPROP
        STI #@H_SREAD
        STI #@H_PRINTCHAR
        STI #@H_PRINTNUM
        STI #@H_RANDOM
        STI #@H_PUSH
        STI #@H_PULL
        STI #@NEXT              ; split_window
        STI #@NEXT              ; set_window
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD             ; $F0
        STI #@H_BAD
        STI #@H_BAD
        STI #@NEXT              ; output_stream
        STI #@NEXT              ; input_stream
        STI #@H_SOUND
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD

        LDA VERS
        XOR #3
        JZ  TABLES1
        CALL TABLE5
TABLES1:
; The rest are copies: $20 to $7F and $C0 to $DF are the same instructions as $00 to $1F, and $90 to $AF as
; $80 to $8F. A copy may be made from one that was made just before: so $00 to $5F go to $20 to $7F in one go
        LDM PL
        STI #$00
        LDM BH
        STI #$20
COPY1:  CALL COPYH
        XOR #$80
        JNZ COPY1
        LDM PL
        STI #$00
        LDM BH
        STI #$C0
COPY2:  CALL COPYH
        XOR #$E0
        JNZ COPY2
        LDM PL
        STI #$80
        LDM BH
        STI #$90
COPY3:  CALL COPYH
        XOR #$B0
        JNZ COPY3
        LML #$C1,#>HANDLER      ; but je is another one if it can have more than two operands
        STI #@H_JEN
        RET TABLES

; ---- What versions 5 and 8 do another way, or have and version 3 has not
TABLE5: AT   SHAPE+$B0
        STI #@H_RTRUE5
        STI #@H_RFALSE5
        STI #@H_PRINT
        STI #@H_PRINTRET5
        STI #@NEXT              ; nop
        STI #@H_BAD             ; (save and restore are extended instructions)
        STI #@H_BAD
        STI #@H_RESTART
        STI #@H_RETPOP5
        STI #@H_CATCH
        STI #@H_QUIT
        STI #@H_NEWLINE
        STI #@NEXT              ; show_status: not in version 5, and some stories have it. It does nothing
        STI #@H_VERIFY
        STI #@SH_EXT
        STI #@H_PIRACY
        AT   SHAPE+$EC
        STI #@SH_N2
        AT   SHAPE+$FA
        STI #@SH_N2
        AT   HANDLER+$06
        STI #@H_JIN5
        AT   HANDLER+$0A
        STI #@H_TESTATTR5
        STI #@H_SETATTR5
        STI #@H_CLRATTR5
        AT   HANDLER+$0E
        STI #@H_INSERT5
        AT   HANDLER+$11
        STI #@H_GETPROP5
        STI #@H_GETPADDR5
        STI #@H_GETNEXTP5
        AT   HANDLER+$19
        STI #@H_CALL2S
        STI #@H_CALL2N
        STI #@NEXT              ; set_colour: the screen has none
        STI #@H_THROW
        AT   HANDLER+$81
        STI #@H_GETSIB5
        STI #@H_GETCHILD5
        STI #@H_GETPARENT5
        STI #@H_GETPLEN5
        AT   HANDLER+$88
        STI #@H_CALL1S
        STI #@H_REMOVE5
        AT   HANDLER+$8B
        STI #@H_RETURN5
        AT   HANDLER+$8D
        STI #@H_PRINTPADDR5
        AT   HANDLER+$8F
        STI #@H_CALL1N
        AT   HANDLER+$B0         ; the extended instructions
        STI #@H_SAVE
        STI #@H_RESTORE
        STI #@H_LOGSHIFT
        STI #@H_ARTSHIFT
        STI #@H_SETFONT5
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_BAD
        STI #@H_SAVEU5
        STI #@H_RESTU5
        STI #@H_PRINTUNI5
        STI #@H_CHECKUNI5
        STI #@NEXT              ; set_true_colour
        STI #@H_BAD
        STI #@H_BAD
        AT   HANDLER+$E0
        STI #@H_CALLS
        AT   HANDLER+$E3
        STI #@H_PUTPROP5
        STI #@H_AREAD5
        STI #@H_PRINTCHAR5
        AT   HANDLER+$EA
        STI #@H_SPLIT5
        STI #@H_SETWIN5
        STI #@H_CALLVS2
        STI #@H_ERASEW5
        STI #@H_ERASEL5
        STI #@H_SETCUR5
        STI #@H_GETCUR5
        STI #@H_STYLE5
        STI #@NEXT              ; buffer_mode: text to the lower window is always held a word at a time
        STI #@H_OSTREAM5
        AT   HANDLER+$F6
        STI #@H_READCHAR5
        STI #@H_SCANTAB5
        STI #@H_NOT
        STI #@H_CALLN
        STI #@H_CALLVN2
        STI #@H_TOKEN5
        STI #@H_ENCODE5
        STI #@H_COPYTAB5
        STI #@H_PRTABLE5
        STI #@H_CHECKARG
        RET TABLE5

; ---- The story on the card. A story longer than 128K is in parts, a file each: NAME.Z8, then NAME.Z8B, NAME.Z8C and
;      NAME.Z8D. Each part must be on the card, and each file must be as long as its part, or the story is cut short.
;      The parts' entries go into PARTS, after the first's. REM is how much of the story is still to be found: the
;      header's length, HL words of 2, 4 or 8 bytes (in version 3, 5 and 8). If HL is 0 the length is not known, and
;      the story is taken to be all there. (Before the story starts its operands' cells are free)
REML    = A3L
REMH    = A3H
REMX    = A4L
PLET    = A4H                   ; the next part's letter
NPART   = XL                    ; parts still to find
FPART:  LDA HLL
        STA REML
        LDA HLH
        STA REMH
        LDM REMX
        STI #0
        LDA PSH
        STA DC
FPART1: LDA REML                ; HL is doubled so many times
        ADDS REML
        LDA REMH
        ADCS REMH
        LDA REMX
        ADCS REMX
        DEC DC
        JNZ FPART1
        LDA REML                ; the parts after the first: (the length less 1) / 128K
        SUB #1
        LDA REMH
        SBB #0
        LDA REMX
        SBB #0
        SHR A
        AND #$7F
        STA NPART               ; (if the length is 0 that is 127: but there is only one part)
        LDA REMX
        OR  REMH
        OR  REML
        JNZ FPART2
        STA NPART
FPART2: LDA STORY               ; the first part's entry: its sector of the directory, and where in it
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F
        STA DSEC
        LDA STORY
        ADD A
        ADD A
        ADD A
        ADD A
        STA DOFF
        CALL SDDIO/SDDRD
        LDA DOFF                ; its name goes to SDNAME, where SDFND looks for a name
        STA T
        LDM TJ
        STI #0
FPART3: LML T,#>SDBUF
        LDA M+
        LML TJ,#>SDNAME
        STA M+
        JZ  FPART4
        INC T
        INC TJ
        JMP FPART3
FPART4: CALL CHKLEN
        JC  SHORT
        LDM PLET
        STI #'B'
        LDM AI
        STI #PARTS+1
FPART5: LDA NPART
        JZ  FPART6
        LDA PLET                ; the next part's name: the first's, and its letter
        LML TJ,#>SDNAME
        STA M+
        STI #0
        CALL SDMNT/SDDIR
        LDM SDNB
        STI #0
        CALL SDFND
        JNZ NOPART
        LDA SLOT
        LML AI
        STA M+
        CALL CHKLEN
        JC  SHORT
        INC AI
        INC PLET
        DEC NPART
        JMP FPART5
FPART6: RET FPART

; ---- Is the file whose entry is at DOFF in SDBUF as long as its part of the story? That is 128K, or what is left of
;      the story, REM, if that is less. REM then loses 128K. The carry is set if the file is too short
CHKLEN: LDA DOFF
        ADD #13
        STA T                   ; the entry's length: low, middle and high bytes
        LDA REMX
        SUB #2
        JNC CHKLEN1             ; 128K or more is left: this part is 128K
        LML T,#>SDBUF           ; (SUB on a cell aims MAR at it: so each byte of the length is aimed at anew.
        LDA M+                  ;  INC and LML leave the carry as it is)
        SUB REML
        INC T
        LML T,#>SDBUF
        LDA M+
        SBB REMH
        INC T
        LML T,#>SDBUF
        LDA M+
        SBB REMX
        RET CHKLEN
CHKLEN1:
        STA REMX
        LDA T
        ADD #2
        LML A,#>SDBUF
        LDA M+
        SUB #2
        RET CHKLEN

        LOOSE
NOPART: LDA #<M_PART            ; say which part is not there
        JMP SAYNAME
        LOOSE
SHORT:  LDA #<M_SHORT           ; or which is cut short
SAYNAME:
        CALL PMSG
        LDM MPG
        STI #>SDNAME
        LDA #0
        CALL PMSG
        LDM MPG
        STI #>MSGS
        LDA #<M_CRLF
        JMP BOOTMSG

; ---- One byte of HANDLER, from PL to BH, and both move on. A = BH
        LOOSE
COPYH:  LML PL,#>HANDLER
        LDA M+
        LML BH,#>HANDLER
        STA M+
        INC PL
        INC BH
        RET COPYH

        LOOSE
NOCARD: LDA #<M_NOCARD
        JMP BOOTMSG
        LOOSE
NOSTORY:
        LDA #<M_NOSTORY
        JMP BOOTMSG
        LOOSE
TOOBIG: LDA #<M_BIG
        JMP BOOTMSG
        LOOSE
NOTSTORY:
        LDA #<M_NOT
BOOTMSG:
        CALL PMSG               ; say it, wait for a key, and look at the card again
        CALL KEY
        JMP BOOT

; ==== Version 5's screen: the windows, the cursor, styles, the streams, the tables and Unicode. They are only
;      reached from their places, above, so they stand here, beyond the 8K that DISP reaches

; ============================================================
;  Versions 5 and 8: the screen. The terminal is 80 by 24. The upper window is its rows 1 to UH, and the
;  lower one is the rest: that is the terminal's scrolling region, so the upper one stays where it is.
;  Text to the lower window is held a word at a time and wraps, as in version 3. Text to the upper one,
;  to a table (output stream 3), or to nowhere (stream 1 off) goes by OUTC5 to OUT5, as it comes.
;  STAT says which: it is not 0 while text does not go to the lower window
; ============================================================

; ---- STAT again, after the window or a stream has changed
SETSTAT:
        LDA S3N
        OR  WIN
        OR  NOSCR
        JZ  SETST1
        LDA #1
SETST1: STA STAT
        RET SETSTAT

; ---- OUTC's character OCH, when it does not go to the lower window
OUT5:   LDA S3N
        JZ  OUT51
        LDA S3L                 ; into the newest table, as it is
        STA QL
        LDA S3P
        STA QP
        LDA OCH
        CALL PUTB
        LDA QL
        STA S3L
        LDA QP
        STA S3P
        RET OUTC
OUT51:  LDA NOSCR
        JNZ OUT5X               ; to nowhere
        LDA OCH                 ; the upper window. It does not scroll: text past its right edge is lost
        XOR #13
        JZ  OUT52
        LDA OCH
        SUB #32
        JC  OUT5X               ; (below 32 there is nothing to see)
        LDA UCOL
        SUB #WIDTH+1
        JNC OUT5X
        LDA OCH
        CALL EMIT
        INC UCOL
OUT5X:  RET OUTC
OUT52:  INC UROW                ; a new line: the next row's first column
        LDM UCOL
        STI #1
        CALL UGO
        RET OUTC

; ---- One ZSCII character of the story's. In versions 5 and 8, 155 to 251 are letters of Unicode: they go out as
;      the nearest plain letters, from the table of Unicode. A character that cannot be shown prints nothing.
;      Text going into a table goes in as it is. Version 3 prints them all as they are, as it always has
OUTZC:  STA UI
        LDA VERS
        XOR #3
        JZ  OUTZ1
        LDA S3N
        JNZ OUTZ1
        LDA UI
        XOR #13
        JZ  OUTZ1
        LDA UI
        SUB #32
        JC  OUTZX               ; below 32: nothing
        LDA UI
        SUB #127
        JC  OUTZ1               ; 32 to 126: itself
        LDA UI
        SUB #155
        JC  OUTZX               ; 127 to 154: nothing
        SUB #97
        JNC OUTZX               ; 252 up: nothing
        ADD #97+154             ; (A is k + 154 now, for character 155 + k)
        LML A,#>V5TAB
        LDA M+
        CALL ULETTER
        RET OUTZC
OUTZ1:  LDA UI
        CALL OUTC
OUTZX:  RET OUTZC

; ---- Print what A says, as the table of Unicode's map does: letter A of the table if A is less than 128, the
;      character A - 128 if it is not 255, and ? if it is
ULETTER:
        STA UI
        JN  ULET2
        LML UI,#>V5TAB2         ; its first plain letter
        LDA M+
        CALL OUTC
        LDA UI                  ; the second, if it has one
        ADD #77
        LML A,#>V5TAB2
        LDA M+
        XOR #' '
        JZ  ULETX
        XOR #' '
        CALL OUTC
        LDA UI                  ; and the third
        ADD #154
        LML A,#>V5TAB2
        LDA M+
        XOR #' '
        JZ  ULETX
        XOR #' '
ULET1:  CALL OUTC
ULETX:  RET ULETTER
ULET2:  XOR #$FF
        JZ  ULET3
        XOR #$7F                ; (A was A XOR $FF: so this is A less 128)
        JMP ULET1
ULET3:  LDA #'?'
        JMP ULET1

; ---- Which of the table's letters is the letter of Unicode in A1? A = its number, or 255 if it is not there
UFIND:  LDA A1H
        STA UN
        LDM UI
        STI #0
UFIND1: LML UI,#>V5TAB
        LDA M+
        XOR UN
        JNZ UFIND2
        LDA UI
        ADD #77
        LML A,#>V5TAB
        LDA M+
        XOR A1L
        JZ  UFIND3
UFIND2: INC UI
        XOR #77
        JNZ UFIND1
        LDA #255
        RET UFIND
UFIND3: LDA UI
        RET UFIND

; ---- The terminal's cursor: ESC [ GR ; GC H
GOTO:   CALL CSI
        LDA GR
        CALL ENUM
        LDA #';'
        CALL EMIT
        LDA GC
        CALL ENUM
        LDA #'H'
        CALL EMIT
        RET GOTO
; ---- to the upper window's cursor,
UGO:    LDA UROW
        STA GR
        LDA UCOL
        STA GC
        CALL GOTO
        RET UGO
; ---- to the lower window's,
LGO:    LDA LROW
        STA GR
        LDA COL
        ADD #1
        STA GC
        CALL GOTO
        RET LGO
; ---- and to the one of the window that text goes to
WGO:    LDA WIN
        JZ  WGO1
        CALL UGO
        RET WGO
WGO1:   CALL LGO
        RET WGO

; ---- ESC [, which starts the terminal's commands
CSI:    LDA #27
        CALL EMIT
        LDA #'['
        CALL EMIT
        RET CSI
; ---- ESC [ and the character in A, then m: a style
SGR:    STA GD
        CALL CSI
        LDA GD
        CALL EMIT
        LDA #'m'
        CALL EMIT
        RET SGR
; ---- The lower window is the terminal's scrolling region: ESC [ UH + 1 ; 24 r. (The terminal's cursor then goes
;      to its corner: whoever calls this puts it back)
SETREG: CALL CSI
        LDA UH
        ADD #1
        CALL ENUM
        LDA #';'
        CALL EMIT
        LDA #24
        CALL ENUM
        LDA #'r'
        CALL EMIT
        RET SETREG
; ---- Clear the screen: ESC [ 2 J
CLS:    CALL CSI
        LDA #'2'
        CALL EMIT
        LDA #'J'
        CALL EMIT
        RET CLS

; ---- Send A as a number. A number past 99 is 99: no screen is so big
ENUM:   STA GN
        SUB #100
        JC  ENUM1
        LDM GN
        STI #99
ENUM1:  LDM GD
        STI #'0'
ENUM2:  LDA GN                  ; its tens
        SUB #10
        JC  ENUM3
        STA GN
        INC GD
        JMP ENUM2
ENUM3:  LDA GD
        XOR #'0'
        JZ  ENUM4               ; (no 0 in front)
        LDA GD
        CALL EMIT
ENUM4:  LDA GN
        ADD #'0'
        CALL EMIT
        RET ENUM

; ---- A key, as ZSCII: Delete is 8, as Backspace is, and the arrows, ESC [ A to D, are 129 to 132.
;      KC keeps it (tools/zork_bench.c reads it there)
KEYZ:   CALL KEY
        STA KC
        XOR #127
        JZ  KEYZ1
        XOR #100                ; (127 XOR 27: Escape)
        JNZ KEYZX
        CALL KEY                ; is it an arrow?
        XOR #'['
        JNZ KEYZX
        CALL KEY
        SUB #'A'
        STA KC
        SUB #4
        JNC KEYZ2
        LDA KC
        ADD #129
        STA KC
        JMP KEYZX
KEYZ1:  LDM KC
        STI #8
        JMP KEYZX
KEYZ2:  LDM KC                  ; another of the terminal's keys: it is Escape
        STI #27
KEYZX:  LDA KC
        RET KEYZ

; ---- The table of Unicode, when a story starts: the letters this interpreter knows, and what the story's
;      ZSCII 155 to 251 are. It knows the 69 of the Standard's table, in its order, and 8 more that stories
;      print often: the euro, two dashes, four quotation marks and an ellipsis
UNIT:   LDM DC                  ; both pages: high bytes of 0, and no plain letters
        STI #0
UNIT1:  LML DC,#>V5TAB
        STI #0
        LML DC,#>V5TAB2
        STI #' '
        INC DC
        JNZ UNIT1
        AT   V5TAB+65           ; the high bytes that are not 0
        BYTES 1,1               ; oe, OE
        AT   V5TAB+69
        BYTES $20,$20,$20,$20,$20,$20,$20,$20
        AT   V5TAB+77           ; the low bytes
        BYTES $E4,$F6,$FC,$C4,$D6,$DC,$DF,$BB,$AB,$EB,$EF,$FF,$CB,$CF,$E1,$E9,$ED,$F3,$FA,$FD
        BYTES $C1,$C9,$CD,$D3,$DA,$DD,$E0,$E8,$EC,$F2,$F9,$C0,$C8,$CC,$D2,$D9,$E2,$EA,$EE,$F4
        BYTES $FB,$C2,$CA,$CE,$D4,$DB,$E5,$C5,$F8,$D8,$E3,$F1,$F5,$C3,$D1,$D5,$E6,$C6,$E7,$C7
        BYTES $FE,$F0,$DE,$D0,$A3,$53,$52,$A1,$BF
        BYTES $AC,$13,$14,$18,$19,$1C,$1D,$26
        AT   V5TAB2             ; the first plain letter of each,
        TEXT "aouAOUs><eiyEIaeiouy"
        TEXT "AEIOUYaeiouAEIOUaeio"
        TEXT "uAEIOUaAoOanoANOaAcC"
        TEXT "ttTTLoO!?"
        TEXT "E--''"
        BYTES 34,34
        TEXT "."
        AT   V5TAB2+77          ;   the second,
        TEXT "eeeeees><"
        AT   V5TAB2+77+56
        TEXT "eE  hhhh eE  U -    ."
        AT   V5TAB2+154+69      ;   and the third
        TEXT "R      ."
        LDM QL                  ; ZSCII 155 up are the first 69 letters, in order, and 224 up are none
        STI #154
        STI #>V5TAB             ; (QP)
        LDM XL
        STI #0
UNIT2:  LDA XL
        SUB #69
        LDA XL
        JC  UNIT3
        LDA #255
UNIT3:  CALL PUTB
        INC XL
        XOR #97
        JNZ UNIT2
        LML #$36,#>DYN          ; unless the story has a table of its own: it is word 3 of the header's extension
        LDA M+
        STA PH
        LML #$37,#>DYN
        LDA M+
        STA PL
        OR  PH
        JZ  UNITX
        LDM PX
        STI #$FF
        CALL RDW                ; how many words the extension has
        LDA VH
        JNZ UNIT4
        LDA VL
        SUB #3
        JC  UNITX
UNIT4:  CALL RDW
        CALL RDW
        CALL RDW
        LDA VL
        STA PL
        LDA VH
        STA PH
        OR  VL
        JZ  UNITX
        CALL PPAGE/SETP
        CALL RDB                ; how many characters it has
        STA XH
        LDM QL
        STI #154
        LDM XL
        STI #0
UNIT5:  LDA XL
        SUB XH
        JNC UNIT8               ; past its end: none
        CALL RDW                ; the letter of Unicode that ZSCII 155 + XL is
        LDA VH
        JNZ UNIT6
        LDA VL
        SUB #32
        JC  UNIT6
        LDA VL
        SUB #127
        JNC UNIT6
        LDA VL                  ; a plain character
        OR  #$80
        JMP UNIT9
UNIT6:  LDA VL                  ; one in the list, or none
        STA A1L
        LDA VH
        STA A1H
        CALL UFIND
        JMP UNIT9
UNIT8:  LDA #255
UNIT9:  CALL PUTB
        INC XL
        XOR #97
        JNZ UNIT5
UNITX:  RET UNIT

; ---- split_window A1: the upper window is A1 rows, 22 at the most, and the lower one the rest. A cursor that the
;      upper window now covers goes to its window's first row
B_SPLIT5:
        CALL FLUSH
        LDA A1H
        JNZ SPLIT1
        LDA A1L
        SUB #23
        LDA A1L
        JC  SPLIT2
SPLIT1: LDA #22
SPLIT2: STA UH
        LDA #23
        SUB UH
        STA PGL
        LDM LINES
        STI #0
        LDA UH
        SUB LROW
        JC  SPLIT3              ; the lower window's cursor is under it
        LDA UH
        ADD #1
        STA LROW
        LDM COL
        STI #0
SPLIT3: LDA UH
        SUB UROW
        JNC SPLIT4              ; the upper window's cursor is in it
        LDM UROW
        STI #1
        STI #1                  ; (UCOL)
SPLIT4: CALL SETREG
        CALL WGO,NEXT

; ---- set_window A1: text goes to the lower window (0), or to the upper one (1), from its corner
B_SETWIN5:
        CALL FLUSH
        LDA A1L
        JZ  SETWIN1
        LDM WIN
        STI #1
        LDM UROW
        STI #1
        STI #1                  ; (UCOL)
        JMP SETWIN2
SETWIN1:
        LDM WIN
        STI #0
SETWIN2:
        CALL SETSTAT
        CALL WGO,NEXT

; ---- erase_window A1: -1 makes it one window again and clears it, -2 clears the screen and keeps the windows,
;      0 clears the lower window and 1 the upper one. A cleared window's cursor goes to its first row
B_ERASEW5:
        CALL FLUSH
        LDA A1H
        JZ  ERASEW3             ; 0 or 1
        LDA A1L
        XOR #$FF
        JZ  ERASEW1
        XOR #1                  ; ($FF XOR $FE)
        JNZ NEXT
        CALL CLS
        JMP ERASEW2
ERASEW1:
        LDM WIN
        STI #0
        STI #0                  ; (UH)
        LDM PGL
        STI #23
        CALL SETREG
        CALL CLS
ERASEW2:
        LDM UROW
        STI #1
        STI #1                  ; (UCOL)
        CALL LOWTOP
        CALL SETSTAT
        CALL WGO,NEXT
ERASEW3:
        LDA A1L
        JZ  ERASEW5
        XOR #1
        JNZ NEXT
        LDM GR                  ; the upper window, a row at a time: ESC [ 2 K
        STI #1
ERASEW4:
        LDA UH
        SUB GR
        JC  ERASEW6             ; (all its rows are done)
        LDM GC
        STI #1
        CALL GOTO
        CALL CSI
        LDA #'2'
        CALL EMIT
        LDA #'K'
        CALL EMIT
        INC GR
        JMP ERASEW4
ERASEW6:
        LDM UROW
        STI #1
        STI #1                  ; (UCOL)
        CALL WGO,NEXT
ERASEW5:
        CALL LOWTOP             ; the lower window: from its first row down, ESC [ J
        CALL LGO
        CALL CSI
        LDA #'J'
        CALL EMIT
        CALL WGO,NEXT
; ---- The lower window's cursor to its first row, and its lines are new
LOWTOP: LDA UH
        ADD #1
        STA LROW
        LDM COL
        STI #0
        LDM LINES
        STI #0
        RET LOWTOP

; ---- erase_line 1: from the cursor to the end of its line
B_ERASEL5:
        LDA A1L
        XOR #1
        JNZ NEXT
        CALL FLUSH
        LDA #<M_MORE2+1         ; (ESC [ K)
        CALL PMSG,NEXT

; ---- set_cursor A1, A2: the row and the column. Only the upper window has a cursor that the story moves
B_SETCUR5:
        LDA WIN
        JZ  NEXT
        LDA A1L
        STA UROW
        LDA A2L
        STA UCOL
        CALL UGO,NEXT

; ---- get_cursor A1: the cursor's row and column, to the words at A1
B_GETCUR5:
        CALL FLUSH
        LDA WIN
        JZ  GETCUR1
        LDA UROW
        STA GR
        LDA UCOL
        JMP GETCUR2
GETCUR1:
        LDA LROW
        STA GR
        LDA COL
        ADD #1
GETCUR2:
        STA GC
        LDA A1L
        STA PL
        LDA A1H
        ADD #>DYN
        STA PP
        LDA GR
        STA VL
        LDM VH
        STI #0
        CALL PUTW
        INC PL                  ; (PUTW leaves P on the word's low byte)
        JNZ GETCUR3
        INC PP
GETCUR3:
        LDA GC
        STA VL
        CALL PUTW,NEXT

; ---- set_text_style A1: 0 is plain. Otherwise A1's styles are added: reverse (1), bold (2) and italic (4, which the
;      terminal underlines). Fixed width (8) is what the terminal always is
;      The change goes out at once, unless a word waits for the lower window: then a mark goes into the word, and
;      the change goes out where the mark is, when the word does. A word is kept whole across a change of style, as
;      Frotz keeps it, so that the line breaks where Frotz breaks it. The mark is $10 and the style, $10 to $1F
B_STYLE5:
        LDA STAT
        JNZ STYLE0              ; not to the lower window
        LDA BLEN
        JZ  STYLE0              ; no word waits
        LDA A1L                 ; (LDA of a cell moves MAR: so it comes first)
        AND #15
        OR  #$10
        LML BLEN,#>WBUF
        STA M+
        INC BLEN
        LML #<WMKV,#>WBUF
        INC M+
        LDA BLEN
        XOR #WIDTH
        JNZ NEXT
        CALL FLUSH,NEXT         ; a word as long as a line
STYLE0: CALL FLUSH
        LDA A1L
        AND #15
        CALL SETSTY,NEXT

; ---- The style in A goes out to the terminal: 0 is plain, and otherwise reverse (1), bold (2) and italic (4) are
;      added. Fixed width (8) is what the terminal always is
SETSTY: LML #<STYV,#>WBUF
        STA M+
        OR  #0
        JNZ SETSTY1
        CALL CSI
        LDA #'m'
        CALL EMIT
        RET SETSTY
SETSTY1:
        LML #<STYV,#>WBUF
        LDA M+
        AND #1
        JZ  SETSTY2
        LDA #'7'
        CALL SGR
SETSTY2:
        LML #<STYV,#>WBUF
        LDA M+
        AND #2
        JZ  SETSTY3
        LDA #'1'
        CALL SGR
SETSTY3:
        LML #<STYV,#>WBUF
        LDA M+
        AND #4
        JZ  SETSTY4
        LDA #'4'
        CALL SGR
SETSTY4:
        RET SETSTY

; ---- FLUSH, for a word that holds marks of a change of style (B_STYLE5 puts them in). A mark takes no room on the
;      line: the word is as wide as its other bytes. FLUSH comes here with A not 0, and here returns for it
FLUSHS: LDA BLEN
        LML #<WMKV,#>WBUF
        SUB M+                  ; how wide the word is
        ADD COL
        SUB #WIDTH+1
        JC  FLUSHS2             ; it fits
        LML #0,#>WBUF
        LDA M+
        XOR #' '
        JNZ FLUSHS1
        LDM BI                  ; it starts a new line, without its space
        STI #1
FLUSHS1:
        CALL NEWLINE
FLUSHS2:
        LML BI,#>WBUF
        LDA M+
        AND #$F0
        XOR #$10
        JZ  FLUSHS3             ; a mark
        LML BI,#>WBUF
        LDA M+
        CALL EMIT
        INC COL
        JMP FLUSHS4
FLUSHS3:
        LML BI,#>WBUF
        LDA M+
        AND #15
        CALL SETSTY
FLUSHS4:
        INC BI
        XOR BLEN
        JNZ FLUSHS2
        LML #<WMKV,#>WBUF
        STI #0
        JMP FLUSH3

; ---- output_stream A1, A2: 1 and -1 turn the screen on and off. 3 sends the text to the table at A2, until -3,
;      which writes how many characters it took in the table's first word. They nest, 16 deep. A transcript (2)
;      and the typed commands (4) are not kept
B_OSTREAM5:
        CALL FLUSH
        LDA A1H
        JNZ OSTR5
        LDA A1L
        XOR #1
        JZ  OSTR1
        XOR #2                  ; (1 XOR 3)
        JNZ NEXT
        LDA S3N
        XOR #16
        JZ  NEXT                ; 16 deep already
        LDA S3N
        JZ  OSTR2
        CALL S3SAVE             ; the table that took the text waits under the new one
OSTR2:  LDA A2H
        ADD #>DYN
        STA S3BP
        STA S3P
        LDA A2L
        STA S3BL
        ADD #2
        STA S3L
        LDA #0
        ADCS S3P
        INC S3N
        JMP OSTR9
OSTR1:  LDM NOSCR
        STI #0
OSTR9:  CALL SETSTAT,NEXT
OSTR5:  LDA A1L
        XOR #$FD                ; -3
        JNZ OSTR7
        LDA S3N
        JZ  NEXT
        LDA S3L                 ; how many characters: S3 less S3B less 2
        SUB S3BL
        STA VL
        LDA S3P
        SBB S3BP
        STA VH
        LDA VL
        SUB #2
        STA VL
        LDA VH
        SBB #0
        STA VH
        LDA S3BL
        STA PL
        LDA S3BP
        STA PP
        CALL PUTW
        DEC S3N
        JZ  OSTR9
        CALL S3LOAD             ; the one under it takes the text again
        JMP OSTR9
OSTR7:  XOR #2                  ; ($FD XOR $FF: -1)
        JNZ NEXT
        LDM NOSCR
        STI #1
        JMP OSTR9

; ---- S3L, S3P, S3BL and S3BP to the place in S3STK of the table under the newest, and back
S3SAVE: CALL S3SLOT
        STA T
        LDM DC
        STI #S3L
S3SAVE1:
        LML DC
        LDA M+
        LML T,#>S3STK
        STA M+
        INC T
        INC DC
        XOR #S3L+4
        JNZ S3SAVE1
        RET S3SAVE
S3LOAD: CALL S3SLOT
        STA T
        LDM DC
        STI #S3L
S3LOAD1:
        LML T,#>S3STK
        LDA M+
        LML DC
        STA M+
        INC T
        INC DC
        XOR #S3L+4
        JNZ S3LOAD1
        RET S3LOAD
; ---- A = the place's low byte: S3STK + 4 x (S3N - 1)
S3SLOT: LDA S3N
        SUB #1
        ADD A
        ADD A
        ADD #<S3STK
        RET S3SLOT

; ---- print_char A1, which may be a letter of Unicode
B_PRINTCHAR5:
        LDA A1L
        CALL OUTZC,NEXT

; ---- read_char 1: a key. (Its time and routine are not used: the story has been told that there is no timer)
B_READCHAR5:
        CALL FLUSH
        LDM LINES
        STI #0
        CALL KEYZ
        STA VL
        LDM VH
        STI #0
        JMP STORE

; ---- print_table A1, A2, A3, A4: A3 rows (1 if not given) of A2 characters, from A1, with A4 bytes (0) skipped after
;      each. Each row starts in the column where the first did
B_PRTABLE5:
        CALL FLUSH
        LDA NARG
        SUB #3
        JNC PRTAB1
        LDM A3L
        STI #1
PRTAB1: LDA NARG
        SUB #4
        JNC PRTAB2
        LDM A4L
        STI #0
        STI #0                  ; (A4H)
PRTAB2: LDA WIN                 ; XH = the column the rows start in, less 1
        JZ  PRTAB3
        LDA UCOL
        SUB #1
        JMP PRTAB4
PRTAB3: LDA COL
PRTAB4: STA XH
        LDA A1L
        STA PL
        LDA A1H
        STA PH
        LDM PX
        STI #$FF
        CALL PPAGE/SETP
        LDA A3L
        JZ  NEXT
        JMP PRTAB9              ; (no new line before the first row)
PRTAB5: LDA S3N                 ; the next row
        JNZ PRTAB6
        LDA WIN
        JZ  PRTAB6
        INC UROW                ; the upper window: down a row, to the first row's column
        LDA XH
        ADD #1
        STA UCOL
        CALL UGO
        JMP PRTAB9
PRTAB6: LDA #13                 ; elsewhere: a new line, and spaces to the column
        CALL OUTZC
        LDA S3N
        JNZ PRTAB9
        LDA XH
        STA XL
PRTAB7: LDA XL
        JZ  PRTAB9
        LDA #' '
        CALL OUTZC
        DEC XL
        JMP PRTAB7
PRTAB9: LDA A2L                 ; the row's characters
        STA XL
PRTAB10:
        LDA XL
        JZ  PRTAB11
        CALL RDB
        CALL OUTZC
        DEC XL
        JMP PRTAB10
PRTAB11:
        DEC A3L
        JZ  NEXT
        LDA PL                  ; skip A4 bytes
        ADD A4L
        STA PL
        LDA PH
        ADC A4H
        STA PH
        LDA PX
        ADC #0
        STA PX
        CALL PPAGE/SETP
        JMP PRTAB5

; ---- scan_table A1, A2, A3, A4: look for A1 in the A3 entries of the table at A2. A4 says what the entries are
;      (the top bit: words, not bytes; the rest: how long each is), $82 if it is not given. The result is where
;      it is, or 0, and the instruction branches if it is there
B_SCANTAB5:
        LDA NARG
        SUB #4
        JNC SCANT1
        LDM A4L
        STI #$82
SCANT1: LDA A2L
        STA VL
        LDA A2H
        STA VH
        LDM PX
        STI #$FF
SCANT2: LDA A3L                 ; V is the entry to look at, and A3 how many are left
        OR  A3H
        JZ  SCANT8
        LDA VL
        STA PL
        LDA VH
        STA PH
        CALL PPAGE/SETP
        LDA A4L
        JN  SCANT3
        CALL RDB                ; a byte
        XOR A1L
        JNZ SCANT4
        LDA A1H
        JZ  SCANT9
        JMP SCANT4
SCANT3: CALL RDB                ; a word
        XOR A1H
        JNZ SCANT4
        CALL RDB
        XOR A1L
        JZ  SCANT9
SCANT4: LDA A4L                 ; the next entry
        AND #$7F
        ADDS VL
        LDA #0
        ADCS VH
        LDA A3L
        SUB #1
        STA A3L
        LDA A3H
        SBB #0
        STA A3H
        JMP SCANT2
SCANT8: LDM VL                  ; it is not there
        STI #0
        STI #0                  ; (VH)
        CALL PUTV,BFALSE
SCANT9: CALL PUTV,BTRUE

; ---- copy_table A1, A2, A3: A3 bytes from A1 to A2, as if through a buffer: from the front if A1 is after A2,
;      from the back if not. If A3 is less than 0, -A3 bytes from the front, come what may. If A2 is 0, A3
;      bytes at A1 become 0
B_COPYTAB5:
        LDA A3H
        JNN COPYT1
        LDA #0                  ; A3 = -A3
        SUB A3L
        STA A3L
        LDA #0
        SBB A3H
        STA A3H
        JMP COPYT4
COPYT1: LDA A2L
        OR  A2H
        JZ  COPYT6
        LDA A2L
        SUB A1L
        LDA A2H
        SBB A1H
        JC  COPYT4              ; A1 is after A2
        LDA A3L                 ; from the back: X = A3, down to 0
        STA XL
        LDA A3H
        STA XH
COPYT2: LDA XL
        OR  XH
        JZ  NEXT
        LDA XL
        SUB #1
        STA XL
        LDA XH
        SBB #0
        STA XH
        CALL COPYB
        JMP COPYT2
COPYT4: LDM XL                  ; from the front: X = 0, up to A3
        STI #0
        STI #0                  ; (XH)
COPYT5: LDA XL
        XOR A3L
        JNZ COPYT3
        LDA XH
        XOR A3H
        JZ  NEXT
COPYT3: CALL COPYB
        INC XL
        JNZ COPYT5
        INC XH
        JMP COPYT5
COPYT6: LDA A1L                 ; 0s
        STA QL
        LDA A1H
        ADD #>DYN
        STA QP
COPYT7: LDA A3L
        OR  A3H
        JZ  NEXT
        LDA #0
        CALL PUTB
        LDA A3L
        SUB #1
        STA A3L
        LDA A3H
        SBB #0
        STA A3H
        JMP COPYT7
; ---- Byte X of the first table to the second
COPYB:  LDA A2L
        ADD XL
        STA QL
        LDA A2H
        ADC XH
        ADD #>DYN
        STA QP
        LDA A1L
        ADD XL
        STA PL
        LDA A1H
        ADC XH
        STA PH
        LDM PX
        STI #$FF
        CALL PPAGE/SETP
        CALL RDB
        CALL PUTB
        RET COPYB

; ---- set_font A1: the font it was. 1 is the terminal's, and 4, fixed width, is the same. 0 asks which it is.
;      The others are not here: 0
B_SETFONT5:
        LML #<FONTV,#>FONTV
        LDA M+
        STA VL
        LDM VH
        STI #0
        LDA A1H
        JNZ SETFONT1
        LDA A1L
        JZ  STORE
        XOR #1
        JZ  SETFONT2
        XOR #5                  ; (1 XOR 4)
        JZ  SETFONT2
SETFONT1:
        LDM VL
        STI #0
        JMP STORE
SETFONT2:
        LDA A1L
        LML #<FONTV,#>FONTV
        STA M+
        JMP STORE

; ---- print_unicode A1: a plain character, or the nearest plain letters, or ?
B_PRINTUNI5:
        LDA A1H
        JNZ PRUNI1
        LDA A1L
        SUB #32
        JC  PRUNI1
        LDA A1L
        SUB #127
        JNC PRUNI1
        LDA A1L
        CALL OUTC,NEXT
PRUNI1: CALL UFIND
        CALL ULETTER,NEXT

; ---- check_unicode A1: 3 (it can be printed and typed) for the plain characters, 0 for the others
B_CHECKUNI5:
        LDM VL
        STI #0
        STI #0                  ; (VH)
        LDA A1H
        JNZ STORE
        LDA A1L
        SUB #32
        JC  STORE
        LDA A1L
        SUB #127
        JNC STORE
        LDM VL
        STI #3
        JMP STORE

; ---- When a story of version 5 or 8 starts: one window, the whole screen, the cursor in its corner
INIT5:  CALL SETREG             ; (UH is 0: ESC [ 1 ; 24 r, which puts the cursor in the corner)
        LDM LROW
        STI #1
        STI #23                 ; (PGL)
        CALL UNIT
        LML #1,#>DYN            ; the header, as it is here: bold, italic and a fixed font, but no colours,
        STI #$1C                ;   pictures, sound or timer
        LML #$11,#>DYN
        LDA M+
        AND #$17                ; the story may not have pictures, a mouse, colours or sound,
        STA T
        LML #<RSTV,#>RSTV       ;   and keeps its transcript and fixed-pitch bits over a restart
        LDA M+
        OR  T
        LML #$11,#>DYN
        STA M+
        LML #$10,#>DYN          ; nor menus
        LDA M+
        AND #$FE
        LML #$10,#>DYN
        STA M+
        LML #$1E,#>DYN
        STI #1                  ; the interpreter's number and letter
        STI #'V'
        STI #24                 ; the screen: 24 rows of 80, a letter being 1 by 1
        STI #80
        STI #0
        STI #80
        STI #0
        STI #24
        STI #1
        STI #1
        LML #$32,#>DYN          ; the standard it keeps to: 1.0
        STI #1
        STI #0
        RET INIT5

; ---- restart, and a restore that failed half way: the story starts again, keeping two bits of its header
RESTART5:
        LML #$11,#>DYN
        LDA M+
        AND #3
        LML #<RSTV,#>RSTV
        STA M+
        JMP LOAD

; ---- aread A1, A2: a line, typed into the buffer at A1, and its words into the one at A2 if A2 is not 0.
;      A1's first byte is how long it may be, its second how many characters the story put there already
;      (they are on the screen: they can be rubbed out). The line goes from its third byte, in small letters,
;      and its length to the second. The result is the key that ended it: 13, or one in the story's table.
;      (The time and its routine are not used: the story has been told that there is no timer)
BAREAD5:
        CALL FLUSH
        LDA A1L
        STA TBL
        STA PL
        LDA A1H
        STA PH
        ADD #>DYN
        STA TBP
        LDA A2L
        STA WBL
        LDA A2H
        STA WBP
        LDM PX
        STI #$FF
        CALL PPAGE/SETP
        CALL RDB
        STA LMAX
        CALL RDB
        STA LEN
        LDA LMAX                ; what is there already, but no more than the line may have
        SUB LEN
        JNC AREAD1
        LDA LMAX
        STA LEN
AREAD1: LDA #WIDTH-1            ; and the line stays on its line of the screen
        SUB COL
        ADD LEN
        STA T
        SUB LMAX
        JNC AREAD2
        LDA T
        STA LMAX
AREAD2: LDM LI                  ; what is there already, to INBUF
        STI #0
AREAD3: LDA LI
        XOR LEN
        JZ  AREAD4
        CALL RDB
        LML LI,#>INBUF
        STA M+
        INC LI
        JMP AREAD3
AREAD4: CALL READLN/READLN1
        LDA KC
        LML #<TERMV,#>TERMV
        STA M+
        LDA TBL                 ; its length, and the line in small letters, to the story's buffer
        ADD #1
        STA QL
        LDA #0
        ADC TBP
        STA QP
        LDA LEN
        CALL PUTB
        LDM LI
        STI #0
AREAD5: LDA LI
        XOR LEN
        JZ  AREAD7
        LML LI,#>INBUF
        LDA M+
        STA KC
        SUB #'A'
        SUB #26
        JNC AREAD6
        LDA KC
        OR  #32
        STA KC
        LML LI,#>INBUF
        STA M+
AREAD6: LDA KC
        CALL PUTB
        INC LI
        JMP AREAD5
AREAD7: LDA WBL
        OR  WBP
        JZ  TOKX5
        LDA WBP
        ADD #>DYN
        STA WBP
        LDM ZL
        STI #9
        JMP TOK0

; ---- The end of a read, or of a tokenise: the story's own dictionary again, and the result
TOKX5:  LML #<TFLAGV,#>TFLAGV
        STI #0
        LML #8,#>DYN
        LDA M+
        STA DICTH
        LML #9,#>DYN
        LDA M+
        STA DICTL
        LML #<TERMV,#>TERMV
        LDA M+
        JZ  NEXT                ; a tokenise has none
        STA VL
        LDM VH
        STI #0
        JMP STORE

; ---- tokenise A1, A2, A3, A4: the words of the line at A1 (its length in its second byte) into the buffer at
;      A2, as a read does. A3, if it is there and not 0, is the dictionary to look in. A4, if it is not 0, leaves
;      the entries of the words that are not in it as they were
BTOKEN5:
        LDA A1L
        STA PL
        LDA A1H
        STA PH
        LDM PX
        STI #$FF
        CALL PPAGE/SETP
        CALL RDB
        CALL RDB
        STA TI
        SUB #230                ; (no more than 229 letters: A1TAB is above them)
        JC  TOKN0
        LDM TI
        STI #229
TOKN0:  LDM LI
        STI #0
TOKN1:  LDA LI
        XOR TI
        JZ  TOKN2
        CALL RDB
        LML LI,#>INBUF
        STA M+
        INC LI
        JMP TOKN1
TOKN2:  LML LI,#>INBUF
        STI #0
        LDA A2L
        STA WBL
        LDA A2H
        ADD #>DYN
        STA WBP
        LML #<TERMV,#>TERMV
        STI #0
        LDA NARG
        SUB #3
        JC  TOKN4
        LDA A3L
        OR  A3H
        JZ  TOKN3
        LDA A3H
        STA DICTH
        LDA A3L
        STA DICTL
TOKN3:  LDA NARG
        SUB #4
        JC  TOKN4
        LDA A4L
        OR  A4H
        LML #<TFLAGV,#>TFLAGV
        STA M+
TOKN4:  LDM ZL
        STI #9
        JMP TOK0

; ---- encode_text A1, A2, A3, A4: the A2 characters at A1+A3, as the dictionary has a word, into the six
;      bytes at A4
BENCODE5:
        LDA A1L
        ADD A3L
        STA PL
        LDA A1H
        ADC A3H
        STA PH
        LDM PX
        STI #$FF
        CALL PPAGE/SETP
        LDA A4L
        STA QL
        LDA A4H
        ADD #>DYN
        STA QP
        LDA A2L
        STA TI
        LDM LI
        STI #0
ENCT1:  LDA LI
        XOR TI
        JZ  ENCT2
        CALL RDB
        LML LI,#>INBUF
        STA M+
        INC LI
        JMP ENCT1
ENCT2:  LDM TS
        STI #0
        LDM ZL
        STI #9
        LML #<ENCV,#>ENCV
        STI #1
        JMP TOK5
; ---- The six bytes
ENCOUT: LML #<ENCV,#>ENCV
        STI #0
        LDA E0
        CALL PUTB
        LDA E1
        CALL PUTB
        LDA E2
        CALL PUTB
        LDA E3
        CALL PUTB
        LDA E4
        CALL PUTB
        LDA E5
        CALL PUTB,NEXT

; ---- save_undo: the game as it is, in UNDO.UND. Only the first time is all of it written: after that, the stack
;      and the sectors of the dynamic memory that were changed since the last time. 1 if it worked, 0 if not
BSAVEU5:
        LML #<UUSEDV,#>UUSEDV   ; (a new one, which restore_undo may go back to)
        STI #0
        LML #<SVKV,#>SVKV
        STI #1
        STI #1                  ; (UNDV)
        LDA SP
        STA SVSP
        LDA UNDOK
        JZ  SAVEU1
        LDM R_FAIL
        STI #>SVFAIL
        STI #<SVFAIL
        CALL PUSHPC
        CALL SPSAVE
        LML #<USLOTV,#>USLOTV
        LDA M+
        STA C3
        LDA #7
        CALL STKIO
        LDA #7
        CALL DYNIO
        JMP SAVE9
SAVEU1: LML #0,#>INBUF          ; the first time: the file is looked for, or made, and all of it written
        TEXT "UNDO.UND\0"
        CALL ASKNAME/ASKN2
        JMP SAVE0

; ---- restore_undo: the game as it was at the last save_undo. 2 at that save_undo's store if it worked, or 0 here
BRESTU5:
        LDA UNDOK
        JZ  RESTU1
        LML #<UUSEDV,#>UUSEDV   ; one save_undo is gone back to once: a second restore_undo gives 0
        LDA M+
        JNZ RESTU1
        LML #<UUSEDV,#>UUSEDV
        STI #1
        LML #<SVKV,#>SVKV
        STI #2
        STI #1                  ; (UNDV)
        LDA SP
        STA SVSP
        LML #<USLOTV,#>USLOTV
        LDA M+
        STA C3
        LDM R_FAIL
        STI #>RSFAIL
        STI #<RSFAIL
        LDA #0
        CALL STKIO
        LDA #0
        CALL DYNIO
        JMP RESTORE9
RESTU1: LDA #0
        JMP SVSTORE

; ============================================================
;  save and restore, of a game and of UNDO.UND
; ============================================================

; ---- Ask for a file's name, put .SAV after it, start the card and look for the file.
;      A = 0: it is there, and SLOT, DSEC and DOFF say where.
;      PC is on the byte to go on at after this, here and until SVDONE or SVFAIL: so it goes into the file
ASKNAME:
        LDA VERS
        XOR #3
        JNZ ASKN0               ; (in versions 5 and 8 a store comes after, and STORE moves on to its byte)
        CALL AFTER
        JMP ASKN1
ASKN0:  LDA NARG                ; a save or restore of part of the memory, to a file the story names, is
        JNZ SVFAIL5             ;   not done: 0 says so
ASKN1:  CALL FLUSH
        LDA SP
        STA SVSP
        LDA #<M_NAME
        CALL PMSG
        LDM LMAX
        STI #8
        CALL READLN
        LML LEN,#>INBUF
        TEXT ".SAV\0"
ASKN2:  LML #12,#>INBUF         ; (sd.asm wants a 0 after the longest name there can be)
        STI #0
        LDM R_FAIL
        STI #>SVFAIL
        STI #<SVFAIL
        CALL SDMNT
        LDM SDNB
        STI #0
        CALL SDFND
        RET ASKNAME

; ---- save: the stack's two pages are the file's first sector, with the PC and the frame as
;      its top two words and their number in its last byte. The dynamic memory follows.
BSAVE:  LML #<SVKV,#>SVKV
        STI #1
        CALL ASKNAME
SAVE0:  JZ  SAVE1               ; a file of that name is written over
        CALL SDMNT/SDDIR        ; or the first entry that is free is taken
        LDM SDNB
        STI #12
        CALL SDFND
        JNZ SVFAIL              ; none is: the card is full
SAVE1:  LDA DOFF                ; the entry: the name with its 0, and the length in three bytes
        STA LI
        LDM DC
        STI #0
SAVE2:  LML DC,#>INBUF
        LDA M+
        LML LI,#>SDBUF
        STA M+
        INC LI
        INC DC
        XOR #13
        JNZ SAVE2
        LDA VERS                ; (so many pages, and two for the stack, and six for the spilled stack in
        XOR #3                  ;   versions 5 and 8)
        JZ  SAVE3
        LDA #6
SAVE3:  ADD #2
        ADD DCH
        LML LI,#>SDBUF
        STI #0
        STA M+
        LDA #0
        ADC #0
        STA M+
        CALL PUSHPC
        CALL SPSAVE
        LDA SLOT
        STA C3
        LDA #7
        CALL STKIO
        LDA #7
        CALL DYNIO
        LDA #7
        CALL SDDIO              ; the directory last: the file is all there when it is named
        LML #<UNDV,#>UNDV
        LDA M+
        JZ  SAVE9
        LDM UNDOK               ; UNDO.UND is all written: from now on only what changes is
        STI #1
        LDA SLOT
        LML #<USLOTV,#>USLOTV
        STA M+
SAVE9:  LDA SVSP
        STA SP
SVDONE: LDM R_FAIL
        STI #>CARDGONE
        STI #<CARDGONE
        LML #<UNDV,#>UNDV
        STI #0
        CALL PCPAGE/SETPC       ; (PC may have come to another page)
        LDA VERS
        XOR #3
        JNZ SVDONE5
        LDA PCL+
        JMP BT2                 ; PC is on the branch's byte already
; ---- It could not be saved, or restored. The story says so itself, and goes on
SVFAIL: LDA SVSP
        STA SP
        LML #<UNDV,#>UNDV       ; (UNDO.UND may be half written)
        LDA M+
        JZ  SVFAIL1
        LDM UNDOK
        STI #0
SVFAIL1:
        LDM R_FAIL
        STI #>CARDGONE
        STI #<CARDGONE
        LML #<UNDV,#>UNDV
        STI #0
        CALL PCPAGE/SETPC
        LDA VERS
        XOR #3
        JNZ SVFAIL5
        LDA PCL+
        JMP BF2
SVFAIL5:
        LDA #0
        JMP SVSTORE
SVDONE5:                        ; versions 5 and 8: 1 for a save, 2 for a restore, stored
        LML #<SVKV,#>SVKV
        LDA M+
SVSTORE:
        STA VL
        LDM VH
        STI #0
        JMP STORE

; ---- SP and SPN into the stack's sector, where the stack never is: its words 255
SPSAVE: LDA SP
        LML #255,#>STKL
        STA M+
        LDA SPN
        LML #255,#>STKH
        STA M+
        RET SPSAVE

; ---- The file's first sectors, A = 0 to read and 7 to write: the stack's two pages, and in versions 5 and 8
;      the spilled stack, a sector for each two pages of it (a sector for each of SPILL's three pairs in the file).
;      C3 is the file. C4 is then its first sector of the dynamic memory
STKIO:  LML #<IOV,#>IOV
        STA M+
        LDM C4
        STI #0
        LDM BH
        STI #>STKL
        CALL SECIO
        LDM C4
        STI #1
        LDA VERS
        XOR #3
        JZ  STKIO9
        LML #255,#>STKH
        LDA M+
        STA SPN
        LDM DC
        STI #0
STKIO1: LDA DC
        SUB SPN
        JNC STKIO2
        LDA DC
        ADD #>SPILL
        STA BH
        LML #<IOV,#>IOV
        LDA M+
        CALL SECIO
        INC C4
        INC DC
        INC DC
        JMP STKIO1
STKIO2: LDM C4
        STI #4
STKIO9: RET STKIO

; ---- restore. The file has to be this story's: its header's checksum is looked at first
BRESTORE:
        LML #<SVKV,#>SVKV
        STI #2
        CALL ASKNAME
        JNZ SVFAIL              ; no file of that name
        LDA SLOT
        STA C3
        LDA VERS                ; the first sector of the dynamic memory: 1, or 4 in versions 5 and 8
        XOR #3
        JZ  RESTORE1
        LDA #3
RESTORE1:
        ADD #1
        STA C4
        LDM BH
        STI #>SDBUF
        LDA #0
        CALL SECIO
        LML #$1C,#>SDBUF
        LDA M+
        LML #$1C,#>DYN
        XOR M+
        JNZ SVFAIL
        LML #$1D,#>SDBUF
        LDA M+
        LML #$1D,#>DYN
        XOR M+
        JNZ SVFAIL
        LDM R_FAIL              ; from here on the story's memory is being written over: if
        STI #>RSFAIL            ;   the card fails now, the story starts again
        STI #<RSFAIL
        LDM UNDOK               ; (and UNDO.UND is not this game's)
        STI #0
        LDA #0
        CALL STKIO
        LDA #0
        CALL DYNIO
RESTORE9:
        LML #255,#>STKL         ; the PC and the frame are the top two words
        LDA M+
        STA SP
        ADD #15                 ; (POPPC finds them by the frame, as a return does)
        STA FB
        CALL POPPC,SVDONE

; ============================================================
;  The alphabets. The first two are tables in RAM, so that a story of version 5 or 8 may have its own. A third
;  of its own goes over A2TAB
; ============================================================

; ---- At the start of a story: a to z and A to Z, or the story's own 78 letters, which the header's word $34
;      points at, as three alphabets of 26
ALPHA:  LML #<CUSTV,#>CUSTV
        STI #0
        LDM DC
        STI #0
        LDM QL                  ; (the tables are filled by PUTB, which keeps MAR for the byte)
        STI #<A0TAB
        STI #>A0TAB             ; (QP)
ALPHA1: LDA DC                  ; a to z
        ADD #'a'
        CALL PUTB
        INC DC
        XOR #26
        JNZ ALPHA1
        LDM QL
        STI #<A1TAB
        STI #>A1TAB
ALPHA6: LDA DC                  ; and A to Z
        ADD #'A'-26
        CALL PUTB
        INC DC
        XOR #52
        JNZ ALPHA6
        LDA VERS
        XOR #3
        JZ  ALPHA9
        LML #$34,#>DYN
        LDA M+
        STA PH
        LML #$35,#>DYN          ; (STA PH has moved MAR)
        LDA M+
        STA PL
        OR  PH
        JZ  ALPHA9              ; the story has none of its own
        LML #<CUSTV,#>CUSTV
        STI #1
        LDM PX
        STI #$FF
        CALL PPAGE/SETP
        LDM DC
        STI #0
        LDM QL
        STI #<A0TAB
        STI #>A0TAB             ; (QP)
ALPHA2: CALL RDB                ; letter DC goes to its alphabet's table
        CALL PUTB
        INC DC
        XOR #26
        JZ  ALPHA3
        LDA DC
        XOR #52
        JZ  ALPHA4
        LDA DC
        XOR #78
        JNZ ALPHA2
        LML #<A2TAB+1,#>A2TAB   ; (the third's second place is always a new line)
        STI #13
        JMP ALPHA9
ALPHA3: LDM QL                  ; the second alphabet
        STI #<A1TAB
        STI #>A1TAB
        JMP ALPHA2
ALPHA4: LDM QL                  ; and the third
        STI #<A2TAB
        STI #>A2TAB
        JMP ALPHA2
ALPHA9: RET ALPHA

; ---- A letter of a word to look up, KC, when the story has its own alphabets: its place in one of them, or ENC2's
;      way for one in none. (In A2 its first two places are not letters)
ENCC:   LDM TK
        STI #0
ENCC1:  LDA TK
        ADD #<A0TAB
        LML A,#>A0TAB
        LDA M+
        XOR KC
        JZ  ENCC2               ; in the first alphabet: 6 up
        INC TK
        XOR #26
        JNZ ENCC1
        LDM TK
        STI #0
ENCC3:  LDA TK
        ADD #<A1TAB
        LML A,#>A1TAB
        LDA M+
        XOR KC
        JZ  ENCC4               ; in the second: a 4 first
        INC TK
        XOR #26
        JNZ ENCC3
        JMP ENC2                ; in the third, or in none
ENCC4:  LDA #4
        CALL ZPUT
ENCC2:  LDA TK
        ADD #6
        JMP ENC4
