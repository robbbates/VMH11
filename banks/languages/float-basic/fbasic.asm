; BASIC with decimal numbers for VMH11. ROM bank 2.
;
; docs/fbasic.md is the manual, and says how this works inside. It is ROM bank 1's BASIC
; (basic.asm, docs/basic.md), with numbers that can have a fraction. In short:
;
;   A typed line is "crunched": spaces go, each keyword becomes one byte from $80 up
;   (a token), a number of digits alone from 0 to 65535 becomes NUMTOK and its two bytes, any
;   other number FLTTOK, its four bytes, and the digits as they were typed (for LIST), and each string
;   becomes a quote, its length, and its characters. A line with a number in front is stored. Any
;   other is run where it stands.
;
;   A stored line is  length, number low, number high, the crunched text, 0.
;   The program is those, one after another, and then a 0 where the next length would be.
;
;   TP points at the place in the text that is being run, and C holds the byte there.
;
;   A number is four bytes, L H X E. If E is 0 it is whole: H and L are a number from -32768 to
;   32767, as in bank 1, and X is 0. Otherwise it is a decimal number: fbmath.asm says how.
;   Most numbers in most programs are whole, and + - * and the comparisons do those the short
;   way, as bank 1 does. A program cannot tell the two kinds apart.
;
;   The instructions are in docs/cheat-sheet.md. Five habits of this source:
;     ADDS X is A = A + X, with the sum put back in X as well. ADCS, SUBS, SBBS, ORS are its like.
;     INC X and DEC X leave the new value in A too, and leave the carry alone.
;     LDA X+ is a register, and leaves MAR on the cell after it. If that cell is X's high half,
;       LMP then points MAR where X points: MAR's high half from the cell, its low half from A.
;     LML X,#>PAGE points MAR at place X of a page. Whatever can be a table with one byte for each
;       X is one here: an address or a number is two such tables, its low bytes and its high ones.
;     DISP jumps to the place that the RAM byte at MAR names. What is jumped to stands at a PLACE.
;     LOOSE before a piece of code says that it may stand anywhere: it is only jumped to or called.
;       The assembler puts such pieces into the bytes that the PLACEs leave unused (see below).
;
; ---- page $FE: the registers ----
; An instruction that names one of these sixteen is a byte shorter than with another cell, and
; one step quicker. ADCS, XOR and STC (which stores a number that is in the instruction) know the
; first eight only. The order was made by counting how often each is used while programs run.
TL      = $00           ; T: the number that is being worked on, and the result of an expression.
TH      = $01           ;   If it is a string, its address
WL      = $02           ; W: another number, for * / and for what is read or printed
WH      = $03
OP      = $04           ; the operator that is waiting: the newest, for the others are on the stack
C       = $05           ; the byte at TP
YL      = $06           ; Y: where a string or a line is being stored. (YH is no register)
D       = $07           ; scratch
SP      = $08           ; the stack of an expression: the next free place in each of its three pages
PND     = $09           ; the operator that has just been read, and is not waiting yet
FSP     = $0A           ; the stack of GOSUB and FOR: the newest one's place in each of its pages
TPL     = $0B           ; TP: the text pointer
TPH     = $0C
XL      = $0D           ; X: a line that has been found, or is being listed, or a string being read
XH      = $0E
NS      = $0F           ; NAME: a name's place in its page: its first letter,
; ---- the other cells ----
NP      = $10           ;   and the page: that goes by its second character
N       = $11           ; scratch
PL      = $12           ; P: a product, or a remainder
PH      = $13
CURL    = $14           ; the low half of the address of the line being run. It has no high half: a
                        ;   line is shorter than 256 bytes, so that can be told from TP (see CURX)
STL     = $15           ; the same for the statement being run (see BREAK)
YH      = $16           ; Y's high half
VPL     = $17           ; VP: where the variable is that a statement will store in: see GETVAR
VPH     = $18
VT      = $19           ; what kind of value T is, after EVAL: 0 a number, 1 a string
SI      = $1A           ; where in the typed line (LBUF) we are
DI      = $1B           ; where in the crunched line (TBUF) we are
CH      = $1C           ; the character EMIT sends
VL      = $1D           ; V: what UDIV divides by
VH      = $1E
EOPL    = $1F           ; EOP: the end of the program, where the 0 is
EOPH    = $20
WSLOT   = $7B           ; where the addresses of % arrays are kept: the letter + $3A. (See NAME)
SSLOT   = $9B           ; and of string arrays: the letter + $5A. Of those there is only the high half
NSX     = $21           ; NS + $80: where a variable's X and E are in its pages (see GETVAR)
LIML    = $22           ; LIM: where a FOR ends
LIMH    = $23
QUOTE   = $24           ; typing: 1 inside quotes
SL      = $25           ; S: where COPY reads
SH      = $26
EL      = $27           ; E: where COPY stops reading
EH      = $28
ZL      = $29           ; Z: kept across a COPY
ZH      = $2A
KPL     = $2B           ; the place in the keyword table: low half,
KPH     = $2C           ;   and 0 in its first page, 1 in its second
K       = $2D           ; a token
MISS    = $2E           ; LIST: 1 after REM, and 2 after DATA: plain text comes
LNF     = $2F           ; crunching: the line started with a number
PF      = $30           ; PRINT: 1 if the last thing was ; or ,
PSPC    = $31           ; LIST: a space is owed before the next thing
LAST    = $32           ; LIST: the last character printed
SGN     = $33           ; signs, for dividing and for INPUT
SQ      = $34
BP      = $35           ; NUMDIG: where the first digit is
D2      = $36           ; scratch that EVAL and UDIV leave alone
; $37 to $3C, and $57 to $63 and $80 to $9E, are fbmath.asm's (see there)
CNTL    = $3D           ; where CONT carries on: TP, and CUR. No CONT if TP's high byte is 0
CNTH    = $3E
CNCL    = $3F
HBL     = $40           ; HB: the bottom of the arrays and string variables, which grow down
HBH     = $41
VK      = $42           ; what kind of variable GETVAR found: 0 a number, 1 a string, 2 a whole number
                        ;   (a % name's), 3 an element of a string array
ARGC    = $43           ; how many commas a function's brackets held
ATYP    = $44           ; 1 if the first thing in those brackets was a string
DIMF    = $4F           ; 1 while DIM makes an array: its sizes are on the stack. Otherwise 0
SLEN    = $45           ; a string's length
SS      = $46           ; where a piece of a string starts,
SC      = $47           ;   and how long it is
RDM     = $48           ; 1 while READ is using INPUT's code
DLL     = $49           ; DL: the DATA line READ is in. None if its high byte is 0
DLH     = $4A
DSI     = $4B           ; and how far along its values READ has got
WCL     = $4C           ; counts while a line is waited for: RANDOMIZE starts RND from it
NM      = $4D           ; crunching: where a name's next character would go
LNM     = $4E           ; INPUT: the message after the prompt. LINE INPUT's is empty
; (the next seven are in this order for START, which stores them in one go)
KHEAD   = $50           ; the keys that have come and not been used are in KBUF,
KTAIL   = $51           ;   from KHEAD up to KTAIL. Both wrap round at 256
COL     = $52           ; characters sent since the last CR
RNL     = $53           ; RND's number
RNH     = $54
DIRTY   = $55           ; 1 if anything has been run since the variables were cleared
TRF     = $56           ; not 0 after TRON
; The ways back from the routines. The assembler shares these cells out: two routines that are
; never under way at the same time get the same pair. (The listing says here who has which.) A
; routine cannot call itself, and none does.
        RETURNS $64,$79
MT      = $7A           ; * of two whole numbers keeps them here, in case the answer is too big for
MWL     = $7B           ;   a whole number and has to be worked out again as a decimal one
MWH     = $7C
MTH     = $7D
LIMX    = $7E           ; and the limit's X and E (LIML and LIMH are its L and H)
LIME    = $7F
TSK     = $A0           ; the page the next string that is made will go in: TMPPG to TMPPG+4
; The card's cells
C0      = TSK           ; a command to the card: its first byte, four of argument (C3 and C4
C1      = $A1           ;   are the low half of a sector's number: the file, and which of its
C2      = $A2           ;   sectors), and its checksum
C3      = $A3
C4      = $A4
C5      = $A5
BPL     = $A6           ; LOAD: where in SDBUF the next character is. BPH is 0 when no file
BPH     = $A7           ;   is being loaded, and then keys come from the keyboard
SDEV    = $A8           ; not 0 while SAVE lists the program: characters go to the card
SDS     = $A9           ; the byte going out to the card and coming in
SDB     = $AA           ; counts its bits
SDSEL   = $AB           ; $2F while the card is held, $27 while it is let go
SDP     = $AC           ; a pointer along the command, and a counter
SDTO    = $AD           ; counts a wait (two cells)
SDIDLE  = $AF           ; the byte that a wait waits to see the end of
SDN     = $B0           ; counts the bytes of a sector (two cells)
SDW     = $B2           ; 0 to read a sector, 7 to write one
SDT     = $B3           ; the byte that came from the card
SDNB    = $B4           ; where in LBUF the name to look for starts
SDQ     = $B5           ; while two names are held together: where in the entry,
SDJ     = $B6           ;   and where in the name
SLOT    = $B7           ; the directory entry being looked at: its number,
DOFF    = $B8           ;   where it is in its sector,
DSEC    = $B9           ;   and which sector that is
LNL     = SDQ           ; SAVE: the file's length
LNH     = SDJ
SDPRE   = C0-40
RBR     = $F8           ; UART: character in, or out. With the speed switch on: the divisor,
DLM     = $F9           ;   low half here and high half here
FCR     = $FA           ; its 16-character buffers
LCR     = $FB           ; bit 7 is the speed switch
MCR     = $FC           ; bit 5: it works RTS and CTS by itself. Bit 1: RTS
LSR     = $FD           ; bit 0 = a character is waiting, bit 5 = ready to send
MSR     = $FE           ; bit 7 = the card's data line, upside down

MSG     = $FEBB         ; $BB to $EF: the messages. They are in the cells' page so that PSTR can reach
                        ;   them with one instruction, and so that an error can put its
                        ;   two letters straight into its message
; ---- the rest of RAM ----
LBUF    = $0100         ; the line as typed, ended by a 0
TBUF    = $0200         ; the line crunched: length, number, text, 0, and one more 0
KBUF    = $0300         ; keys that have come and not been used
VLO     = $0400         ; the stack of an expression: values' L bytes,
VHI     = $0500         ;   their H bytes,
VOP     = $0600         ;   and operators. SP is the place in all five pages (VX and VE are below)
KONS    = $0700         ; fbmath.asm's constants, for the functions
SDBUF   = $0800         ; the card: a sector, two pages long. Its two bytes of checksum
SCR     = $0A00         ;   run on into SCR: scratch, for storing through a pointer
SDNAME  = LBUF          ; the card: a file's name is put in LBUF, from its second byte
; The variables have two sets of 37 pages, $0B00 to $54FF. A name's page goes by its second
; character: first the page of the names that have none, then ten for the digits, and then
; twenty-six for the letters. Its place in the page goes by its first letter. A number has four
; bytes, L H X E: L is in the first set and H in the same place HIP pages on, and X and E are $80
; places further up in the same two pages. So in each page:
;       $21 to $3A      (letter-$20) the page a string variable lives in, 0 for none. First set only
;       $41 to $5A      (letter)     a number: L, and H in the second set
;       $61 to $7A      (letter+$20) the address of an array: low half, and high half. 0 for none
;       $9B to $C0      the GOSUB and FOR stack, in the first fourteen pages: see below
;       $C1 to $DA      (letter+$80) the same number: X, and E in the second set
; CLEAR makes the variables 0. The rest of each page is free: $00 to $20, $3B to $40, $5B to $60,
; $7B to $9A, and $DB to $FF.
VARPG   = $0B
HIP     = 37
VLOW    = $0B00         ; the page of the numbers with names of one letter, L bytes
VHIGH   = $3000         ;   and H bytes. (X and E are at VLOW+$80 and VHIGH+$80)
; The GOSUB and FOR stack has fourteen tables, each places $9B to $C0 of one of the variables'
; pages. FSP is its newest entry: $9B is the bottom, and $C0 the most it can go up to: 37 entries.
FMK     = $0B00         ; the byte that DISP jumps by for a NEXT,
FVL     = $0C00         ;   the variable: its place (see FCODE). $80 here is a GOSUB, 1 a WHILE, and $FF
                        ;   the bottom
FVH     = $0D00         ;   and its page,
FLL     = $0E00         ;   the limit: L H X E,
FLH     = $0F00
FLX     = $1000
FLE     = $1100
FSL     = $1200         ;   the step: L H X E,
FSH     = $1300
FSX     = $1400
FSE     = $1500
FTL     = $1600         ;   and TP and CURL, to go back to
FTH     = $1700
FCL     = $1800
FBOT    = $9B           ; the bottom of that stack
FTOP    = $C1           ; one past the top
VX      = $5500         ; the stack of an expression: values' X bytes,
VE      = $5600         ;   and their E bytes
; (fbmath.asm's TENS is $5700)
; Five tables with a byte for each character or token, or for each operator. START fills them in one go:
; they have to be together, and in this order
OPTAB   = $5800         ; what it is after a value: see there, in START
OPND    = $5900         ; where to go if it comes where a value must
STAB    = $5A00         ; where to go if it starts a statement
OPJN    = $5B00         ; the operators: where to go to do one with a number on its right,
OPJS    = $5C00         ;   or a string
LNLO    = OPJN          ; Where 128 lines were found, for GOTO and GOSUB. A line's place goes by the
LNHI    = OPJS          ;   low 7 bits of its number. 0 in LNHI is none. (No operator is below $80)
KWTAB   = $5D00         ; the keywords, from here to below fbmath.asm's FORMS ($5E60, its formulas)
TMPPG   = $60           ; $6000 to $64FF: five pages for strings being made, used as a stack
PROG    = $6500         ; the program, growing up
MID     = $B000         ; when a line goes in, the lines after it wait here. (There are no variables then)
HEAP    = $FE00         ; the arrays grow down from here, as far as the program. So do the string
                        ;   variables: each takes a whole page when it is first given a
                        ;   value. Its length is the page's first byte, and its characters
                        ;   follow. So a string never moves, and nothing is ever tidied up

; A string value is the address of its length. Its characters follow. It may be in the
; program's text, in a string variable's page, or in one of the five pages at TMPPG.
; (A string variable that has no page yet is the 0 that says so: no characters.)

COLONQ  = 26            ; in crunched text: a colon in quotes in DATA's text. (26 cannot be typed)
NUMTOK  = 1             ; in crunched text: a whole number follows, low byte then high
FLTTOK  = 2             ; in crunched text: a decimal number follows, L H X E, then how many characters
                        ;   it was typed as, and those characters (LIST prints them)

; ---- the codes of the operators ----
; They are in such an order that one compare says what to do with the operator that has just been
; read, PND, when OP is waiting. If PND is not above OP, OP is done first. If it is above it, OP
; goes on the stack and PND waits instead. For that, an operator has a higher code while it waits
; than when it is read: 6 more if its left side is a number, and 12 more if that is a string. So
; those of one level are done from left to right, and what is on the left need not be looked
; at again when it is done: each has a place of its own in OPJN and OPJS.
CLOSE   = $80           ; read: a closing bracket,
END     = $81           ;   anything that ends an expression,
COMMA   = $82           ;   and a comma. These never wait as they are
PAR     = $83           ; waiting: an open bracket,
ARB     = $84           ;   an array's,
ARL     = $85           ;   the array's that LET, DIM and their like are to store in (see BRACK),
FNC     = $86           ;   a function's: 16 of them, in the order of their tokens,
FMATH   = $96           ;   and one for all of INT to EXP (which one is on the stack: see EV_FN),
CN      = $97           ;   a comma in a function's or an array's brackets, with a number on its left
CS      = $98           ;   or a string,
FNB     = $99           ;   a DEF FN function's (its text's address is on the stack: see EV_DEFN),
FNR     = $9A           ;   the function's own expression, which comes back to the call (see O_FN),
BOT     = $9B           ;   and the bottom: nothing is waiting
; The operators, as they are read. Each waits as its code and NL, if it has a number on its left,
; or its code and STR, if a string: so the higher the code, the sooner it is done. Only the
; comparisons and + take a string: the others have no codes for one (see EV_PUSHS)
XORI    = $9C
ORI     = $A3
ANDI    = $AA
NOTW    = $B1           ; (NOT only waits)
RELI    = $B1           ; a comparison: this and 1 if less makes it true, 2 if equal does, and 4 if
ADDI    = $C4           ;   greater. + is this, and - the next
MODI    = $D2
MULI    = $D9           ; * is this, and / the next
NEGF    = $E1           ; (a minus sign in front only waits)
POWI    = $E2           ; ^: above the minus sign, so that -2^2 is -4
NL      = 6             ; what an operator that waits has on its left: a number,
STR     = 12            ;   or a string

; ---- macros ----
        MACRO FETCHA            ; On to the next byte of the text, first half: TP = TP + 1. The line after it
        INC TPL                 ;   has the label \1 and the second half
        JNZ \1
        INC TPH                 ; (one time in 256. LDA TPL+ is for LMP: A = 0 again, and MAR on TPH)
        LDA TPL+
        ENDM
        MACRO FETCHB            ; second half: A = C = the byte there
        LMP
        LDA M+
        STA C
        ENDM
        MACRO NEGATE            ; \1 and \2 are the halves of a number: 0 less that
        LDA #0
        SUBS \1
        LDA #0
        SBBS \2
        ENDM
        MACRO OPERAND           ; a value must come here: go where OPND says for A, which is C
        LML A,#>OPND
        WAYS EV_NUM,EV_FLT,EV_VAR,EV_STR,EV_PAR,EV_NEG,EV_PLUS,EV_NOT,EV_FN,EV_INKEY,EV_DEFN,E_SN
        DISP
        ENDM
        MACRO DOOPN             ; do the operator that is waiting. T, its right side, is a number
        LML OP,#>OPJN
        WAYS EV_END,EV_CLOSE,O_ARR,O_ARL,O_COMMA,O_XOR,O_OR,O_AND,O_NOT
        WAYS O_LT,O_EQ,O_GT,O_LE,O_GE,O_NE,O_ADD,O_SUB,O_MUL,O_DIV,O_NEG
        WAYS F_ABS,F_SGN,F_RND,F_PEEK,F_FRE,F_SQR,F_CHR,F_STR,FN_SN,FN_TM,F_MATH,O_POW,O_FN,O_FNR,E_TM
        DISP
        ENDM
        MACRO DOOPS             ; the same, but T is a string
        LML OP,#>OPJS
        WAYS EVS_END,EVS_CLOS,OS_COMMA,OS_REL,OS_ADD,FS_LEN,FS_ASC,FS_VAL,FS_TM,E_TM
        DISP
        ENDM
        MACRO DONE              ; An operator with two sides is done, and T is the answer. The one before it
        LML SP,#>VOP            ;   comes off the stack: is that to be done now too?
        LDA M+
        STA OP
        SUB PND
        JC  EV_PUSH
        ENDM
        MACRO PUSHT             ; T, a number, goes on the stack, and OP with it. PND waits instead of OP
        LDA TL
        LML SP,#>VLO
        STA M+
        LDA TH
        LML SP,#>VHI
        STA M+
        LDA TX
        LML SP,#>VX
        STA M+
        LDA TE
        LML SP,#>VE
        STA M+
        LDA OP
        LML SP,#>VOP
        STA M+
        INC SP
        LDA PND                 ; (its code while it waits, with a number on its left)
        ADD #NL
        STA OP
        ENDM
        MACRO ATCLOSE           ; a function, or a bracket: its closing bracket must be here. If it is a
        LDA PND                 ;   comma, that waits, with the T that was before it
        SUB #CLOSE
        JNZ \1
        ENDM
        MACRO LEFTLO            ; A = the left side of the operator that is being done, its low half. It
        DEC SP                  ;   comes off the stack,
        LML A,#>VLO
        LDA M+
        ENDM
        MACRO LEFTHI            ;   and then its high half
        LML SP,#>VHI
        LDA M+
        ENDM
        MACRO LEFTW             ; W = the left side: all four of its bytes
        LEFTLO
        STA WL
        LEFTHI
        STA WH
        LML SP,#>VX
        LDA M+
        STA WX
        LML SP,#>VE
        LDA M+
        STA WE
        ENDM
        MACRO ISDEC             ; Go to \1 if T or the left side is a decimal number: then E is not 0.
        LDA SP                  ;   The left side stays on the stack. (Whole numbers are the short way)
        SUB #1
        LML A,#>VE
        LDA M+
        OR  TE
        JNZ \1
        ENDM

; A jump inside a page is a step quicker than one to another page. So what is jumped to from many places
; stands in several pages, written out again or as a jump to the first. The assembler takes the one that is
; in the page of the jump.
        TWINS DONEN,DONEN1,DONEN2
        TWINS E_TM,E_TM1,E_TM2
        TWINS READY,READY1


; ============================================================
;  The order of this file: the statement loop first, for it to lie in one page with its jumps. Then
;  expressions, the operators, and the statements GOTO to NEXT. Then lines and variables, functions,
;  the other statements, LIST, errors, and the card. Every place that DISP jumps to must be in the
;  lower 8K. At the end is what needs no places: power-on, the prompt, and characters in and out.
;
;  The places are 32 bytes apart, and what stands at one seldom fills it to the next. Without
;  more, about 1,400 bytes between them would go unused. So a piece that is LOOSE goes into them
;  instead, wherever it fills them best (tools/asm.py: fit), and the listing shows where each went.
;  A piece is LOOSE where it starts after a jump away, and if it is seldom run, and no jump that
;  is run often goes to it. (A jump to another page is a byte longer and a step slower, taken or
;  not, so a busy routine's way out to an error stays in its page.) Which these are was found
;  with tools/profile.py, by the steps of the seven benchmarks and the programs. It is not a rule
;  the assembler holds: a piece that is LOOSE and busy only makes the ROM a little slower.
; ============================================================
RESET:  JMP START
; ============================================================
;  Run a statement. C is its first byte.
; ============================================================
ENDST:  LDA C           ; A statement is over. A colon, or the end of the line, must come next
        JZ  NEXTLN
        SUB #':'
        JNZ ENDST2
        FETCHA ENDST1
ENDST1: FETCHB
STMT:   LDA TPL         ; remember where the statement starts, for CONT
        STA STL
        LDA LSR         ; has a key come? Ctrl-C stops the program here
        AND #$01
        JNZ STKEY
STMT1:  LDA C
        JNN ST_LET
        STA D           ; a keyword. Every statement starts with C just after it
        FETCHA STMT2
STMT2:  FETCHB
        LML D,#>STAB
        WAYS S_PRINT,S_LET,S_GOTO,S_GOSUB,S_IF,S_INPUT,READY,S_REM,S_DATA
        WAYS S_RUN,S_LIST,S_NEW,S_CLEAR,S_RETURN,S_FOR,S_NEXT,S_DIM
        WAYS S_STOP,S_CONT,S_READ,S_RESTORE,S_ON,S_CLS,S_LOCATE,S_POKE
        WAYS S_PAUSE,S_RANDOM,S_LINE,S_TRON,S_TROFF,S_SAVE,S_LOAD,S_FILES,S_KILL,S_DEF,S_WHILE,S_WEND,E_SN
        DISP
ST_LET: SUB #'A'        ; a letter: LET without the word. (Anything else is a colon, the end of the
        SUB #26         ;   line, or an error, and ENDST can tell)
        JNC ENDST
; ---- LET. Most of the time it is a number with a name of one letter, and that is written out ----
LET:    LDA C
        STA VPL
        FETCHA LET1
LET1:   FETCHB
        XOR #'='
        JNZ LETV        ; there is more to the name
        FETCHA LET2
LET2:   FETCHB
        CALL EVAL
        LDA VT
        JNZ E_TM
        LDA TL
        LML VPL,#>VLOW
        STA M+
        LDA TH
        LML VPL,#>VHIGH
        STA M+
        LDA VPL         ; X and E are $80 places on
        OR  #$80
        STA D
        LDA TX
        LML D,#>VLOW
        STA M+
        LDA TE
        LML D,#>VHIGH
        STA M+
        JMP ENDST
; ---- the line is over: the next one starts after its 0 ----
NEXTLN: INC TPL
        JNZ NL2
        INC TPH
NL1:    LDA TPL+        ; TP is where a line starts
NL2:    LMP
        LDA M+          ; its length. 0 is the end of the program
        JZ  READY
        LDA TPL
        STA CURL
        LDA #3          ; its text is three bytes in
        ADDS TPL
        JNC NL3
        INC TPH
        LDA TPL+
NL3:    LMP
        LDA M+
        STA C
        LDA TRF         ; TRON: show the line's number first
        JZ  STMT
        JMP TRACE
        LOOSE
READY1: JMP READY=      ; (near by, for the jumps in this page to be short: see TWINS)
        LOOSE
E_TM1:  JMP E_TM=        ; (= is for READY and E_TM themselves, not for these twins)
STKEY:  CALL POLL,STMT1
        PLACE
S_LET:  LDA C           ; the word LET: a name must come next
        SUB #'A'
        SUB #26
        JC  LET
        JMP E_SN
; ---- there is more to the name than a letter. It is in VPL, and stepped over ----
LETV:   LDA VPL
        STA NS
        CALL GETVAR/GETV1
        LDA C
        XOR #'='
        JNZ E_SN
        FETCHA LETV1
LETV1:  FETCHB
        CALL EVAL
        LDA VK
        AND #1
        JNZ LETS
        LDA VT
        JNZ E_TM        ; a number for a number,
        CALL STOREV,ENDST
        LOOSE
LETS:   LDA VT
        JZ  E_TM        ;   and a string for a string
        CALL STORES,ENDST

        LOOSE
TRACE:  LDA TPH         ; [ the number ], if it has one: a line typed to run at once has none
        XOR #>TBUF
        JZ  STMT
        LDA #'['
        CALL EMIT
        CALL PLINE
        LDA #']'
        CALL EMIT,STMT

        LOOSE
ENDST2: LDA C           ; neither a colon nor the end: only ELSE may be here, and it skips the
        XOR #T_ELSE     ;   rest of the line
        JNZ E_SN
; ---- REM: on to the next line. The line's length says where that is ----
        JMP S_REM
        PLACE
S_REM:  CALL CURX       ; X = this line
        LDA XL+
        LMP
        LDA M+
        ADD XL
        STA TPL
        LDA XH
        ADC #0
        STA TPH
        JMP NL1

; ---- X = the address of the line being run. CURL has its low half, and it is less than 256 below TP ----
        LOOSE
CURX:   LDA CURL
        STA XL
        LDA TPL
        SUB CURL
        LDA TPH
        SBB #0
        STA XH
        RET CURX

; ---- move on one byte of the text, where there is no hurry ----
ADV:    FETCHA ADV1
ADV1:   FETCHB
        RET ADV

; ---- the next byte must be the character in A: step over it ----
        LOOSE
EXPECT: XOR C
        JNZ E_SN
        CALL ADV
        RET EXPECT

; ============================================================
;  Expressions. EVAL works out the one at C, and leaves it in T, and its kind in VT.
;
;  T is the newest value and OP the newest operator that waits: OP waits for a value on its right,
;  which will be T. Older ones are on the stack. Each place on it holds what was on the left
;  of an operator (VLO and VHI), and the operator that was waiting before that one (VOP).
;
;  A value comes, and after it the next operator is read, into PND. While OP is done first (see the
;  codes, at the start of this file), OP is done: its left side and the OP before it come off the
;  stack, and the answer is the new T. Then T and OP go on the stack, PND is the OP that waits, and
;  the next value must come.
;
;  Nothing here has to ask what kind of value T is, for the way it came tells: a number goes on
;  at EV_NUM9 and a string at EV_STR9, and they have a table of operators each.
;
;  An open bracket is an operator too, and so is a function with its bracket, an array with its
;  own, a minus sign in front, and NOT. They have no left side, but take a place on the stack all
;  the same. An array has its name there.
; ============================================================
EVAL:   LDM OP          ; nothing waits
        STI #BOT
EVAL1:  LDM TSK         ; no strings have been made yet: the first will go in the first page
        STI #TMPPG
        LDA C
        OPERAND

; ---- a number in the text ----
        PLACE
EV_NUM: LDA TPL+        ; its two bytes, and what comes after them
        LMP
        INM
        LDA M+
        STA TL
        LDA TPL+
        LMP
        INM
        INM
        LDA M+
        STA TH
        JN  EV_NUMU     ; 32768 to 65535, as a line number can be: that is a decimal number
        STC TX,#0,#0    ; (it is whole)
EV_NUM0:
        LDA #3
        ADDS TPL
        JNC EV_NUM1
        INC TPH
        LDA TPL+
EV_NUM1:
        FETCHB
; ---- T is a number, and C is what comes after it ----
EV_NUM9:
        LML A,#>OPTAB
        LDA M+
EV_NUM8:
        STA PND
        SUB OP
        JCZ EV_DO       ; PND is not above OP: that is done first
; ---- T and OP go on the stack, and PND waits instead of OP. The next value must come ----
EV_PUSH:
        PUSHT
        FETCHA EV_PSH1
EV_PSH1:
        LMP             ; (FETCHB, but nobody will look at C before the next byte is there)
        LDA M+
        OPERAND
EV_DO:  DOOPN
EV_NUMU:
        CALL UNSGN,EV_NUM0

; ---- a decimal number in the text: its four bytes, and then the characters it was typed as,
;      which are stepped over ----
        PLACE
EV_FLT: CALL ADV
        STA TL
        CALL ADV
        STA TH
        CALL ADV
        STA TX
        CALL ADV
        STA TE
        CALL ADV        ; how many characters there are: TP goes past them, to what comes next
        ADD #1
        ADDS TPL
        JNC EV_FLT1
        INC TPH
EV_FLT1:
        LDA TPL+
        FETCHB
        JMP EV_NUM9

; ---- a variable. NS = its first letter ----
        PLACE
EV_VAR: STA NS          ; (A is C, as at every value)
        FETCHA EV_VAR1
EV_VAR1:
        FETCHB
        LML A,#>OPTAB
        LDA M+
        JNN EV_VAR3     ; there is more to its name
        STA PND
        LML NS,#>VLOW
        LDA M+
        STA TL
        LML NS,#>VHIGH
        LDA M+
        STA TH
        LDA NS          ; X and E are $80 places on
        OR  #$80
        STA NSX
        LML A,#>VLOW
        LDA M+
        STA TX
        LML NSX,#>VHIGH
        LDA M+
        STA TE
        LDA OP
        SUB PND
        JC  EV_PUSH
        DOOPN
EV_VAR3:
        LDM NP
        STI #VARPG
        SUB #4
        JC  EV_VAR6     ; $, a bracket or %
        ADD #4          ; a second character. It says which page
        STA NP
EV_VAR35:
        FETCHA EV_VAR4
EV_VAR4:
        FETCHB
        LML A,#>OPTAB
        LDA M+
        STA PND
        JNN EV_VAR45    ; there is still more
EV_VAR5:
        LDA NS+         ; (the variable is at NS in page NP: see LMP at the start of this file)
        LMP
        LDA M+
        STA TL
        LDA NS+         ; X is $80 places on
        OR  #$80
        LMP
        LDA M+
        STA TX
        LDA #HIP        ; H and E are in the other set of pages
        ADDS NP
        LDA NS+
        LMP
        LDA M+
        STA TH
        LDA NS+
        OR  #$80
        LMP
        LDA M+
        STA TE
        LDA PND
        JMP EV_NUM8
EV_VAR45:
        SUB #4          ; $, a bracket or %. Or a third character, or one after that: they do not count
        JNC EV_VAR35
EV_VAR6:
        ADD #2
        JZ  EV_ARR      ; (2, less 4 and with 2 added)
        SUB #1
        JZ  EV_WH       ; % (3)
        ADD #3
        JZ  EV_SNG      ; ! (0)
; ---- a string variable: its page is noted at the letter - $20 ----
        FETCHA EV_VAR7
EV_VAR7:
        FETCHB
        SUB #'('
        JZ  EV_SARR     ; (a string array)
        LDA NS
        SUB #$20
        STA TL
        LDA NP
        STA TH
        LDA TL+
        LMP
        LDA M+
        JZ  EV_VAR8     ; It has none yet. But the note is itself a 0, which is what a string of no
        STA TH          ;   characters starts with: so T is right as it is
        LDM TL
        STI #0
EV_VAR8:
        LDA C
        JMP EV_STR9
EV_STR7:
        FETCHA EV_STR8
EV_STR8:
        FETCHB
; ---- T is a string, and C is what comes after it ----
EV_STR9:
        LML A,#>OPTAB
        LDA M+
        STA PND
        SUB OP
        JCZ EVS_DO
; ---- as EV_PUSH, for a string. Only a comparison, + and a function's comma take one ----
EV_PUSHS:
        LDA PND
        SUB #XORI
        JC  EV_PS1      ; (it borrowed: a comma in a function's brackets: see WAITS)
        SUB #RELI-XORI
        JC  E_TM        ; XOR, OR and AND take numbers only,
        SUB #MODI-RELI
        JNC E_TM        ;   and so do MOD, * and /, and ^
EV_PS1: LDA TL
        LML SP,#>VLO
        STA M+
        LDA TH
        LML SP,#>VHI
        STA M+
        LDA OP
        LML SP,#>VOP
        STA M+
        INC SP
        LDA PND
        ADD #STR
        STA OP
; ---- the next byte must start a value ----
EV_NEXT:
        FETCHA EV_NXT1
EV_NXT1:
        LMP             ; (see EV_PSH1)
        LDA M+
        OPERAND
        LOOSE
EVS_DO: DOOPS

; ---- a string in the text: T points at its length ----
        PLACE
EV_STR: INC TPL
        JNZ EV_STR1
        INC TPH
EV_STR1:
        LDA TPL
        STA TL
        LDA TPH
        STA TH
        LDA TL+         ; its length: TP goes to its last character
        LMP
        LDA M+
        ADDS TPL
        JNC EV_STR7
        INC TPH
        JMP EV_STR7
; ---- INKEY$: a string of one key, or of none ----
        PLACE
EV_INKEY:
        CALL GETKEY
        STA D2
        SUB #3
        JZ  BREAK       ; (Ctrl-C)
        CALL NEWSTR
        LDA D2
        JZ  EV_INK1
        CALL PUTY
EV_INK1:
        CALL FINSTR
        JMP EV_STR7
; ---- an array: its name is on the stack while its number is worked out ----
        LOOSE
EV_ARR: LDA #$20        ; (the place where its address is kept: see ELEMENT)
        ADDS NS
EV_ARR1:
        LML SP,#>VLO
        STA M+
        LDA NP
        LML SP,#>VHI
        STA M+
        LDA #ARB
        JMP EV_WAIT
; ---- a name with %: its two bytes are at the letter - $41, and they are a whole number. Or an
;      element of its array, whose address is kept at the letter + $3A (WSLOT on from NS) ----
        LOOSE
EV_WH:  LDA #-$41
        ADDS NS
        FETCHA EV_WH1
EV_WH1: FETCHB
        SUB #'('
        JZ  EV_WH2
        LDA NS+
        LMP
        LDA M+
        STA TL
        LDA #HIP
        ADDS NP
        LDA NS+
        LMP
        LDA M+
        STA TH
        STC TX,#0,#0
        LDA C
        JMP EV_NUM9
        LOOSE
EV_SNG: FETCHA EV_SNG1  ; A! is A: the ! is stepped over
EV_SNG1:
        FETCHB
        LML A,#>OPTAB
        LDA M+
        STA PND
        SUB #2
        JZ  EV_ARR      ; (and A!(3) is A(3))
        JMP EV_VAR5
        LOOSE
EV_WH2: LDA #WSLOT
        ADDS NS
        JMP EV_ARR1
        LOOSE
EV_SARR:
        LDA #SSLOT-$41
        ADDS NS
        JMP EV_ARR1
; ---- a function ----
        PLACE
EV_FN:  STA N
        FETCHA EV_FN1
EV_FN1: FETCHB
        SUB #'('
        JNZ E_SN        ; (a function must have its bracket)
        LDA N
        SUB #T_INT
        JC  EV_FN2      ; (it borrowed: one of the first sixteen)
        LML SP,#>VLO    ; INT to EXP all wait as FMATH, and which one it is goes on the stack, in
        STA M+          ;   the place that EV_WAIT gives OP: F_MATH finds it there
        LDA #FMATH
        JMP EV_WAIT
EV_FN2: ADD #T_INT-T_LEN+FNC
        JMP EV_WAIT
; ---- an open bracket, a minus sign in front, and NOT ----
        PLACE
EV_PAR: LDA #PAR
; ---- OP goes on the stack, and the one in A waits instead ----
EV_WAIT:
        STA N
        LDA OP
        LML SP,#>VOP
        STA M+
        INC SP
        LDA N
        STA OP
        JMP EV_NEXT
        PLACE
EV_NEG: LDA #NEGF
        JMP EV_WAIT
        PLACE
EV_PLUS:
        JMP EV_NEXT     ; a plus sign in front does nothing
        PLACE
EV_NOT: LDA #NOTW
        JMP EV_WAIT

; ---- the end of the expression ----
        PLACE
EV_END: LDM VT
        STI #0
        RET EVAL
        PLACE
EVS_END:
        LDM VT
        STI #1
        RET EVAL

; ---- the brackets of an array that is to be stored in, or made (see BRACK): EVAL ends here, and C is
;      still the closing bracket. ARGC = how many commas there were. (O_COMMA does more than none) ----
        PLACE
O_ARL:  ATCLOSE WAITN
        STC ARGC,#0
        RET EVAL
        LOOSE
EVALL:  LDM OP          ; (CALL EVAL/EVALL: the bracket has been stepped over, and waits as ARL)
        STI #ARL
        JMP EVAL1

; ---- a closing bracket. T stays as it is, and the OP before the bracket comes back ----
        PLACE
EV_CLOSE:
        ATCLOSE WAITN
EV_CL1: DEC SP          ; a function whose answer is a number ends here too
EV_CL2: LML SP,#>VOP    ;   and an array's element here
        LDA M+
        STA OP
        FETCHA EV_CL3
EV_CL3: FETCHB
        JMP EV_NUM9
        PLACE
EVS_CLOS:
        ATCLOSE WAITS
EVS_CL1:
        DEC SP          ; a function whose answer is a string ends here too
EVS_CL2:
        LML SP,#>VOP    ;   and an element of a string array here
        LDA M+
        STA OP
        JMP EV_STR7

; ---- Something else than a closing bracket has come. A comma waits, with T on the stack, until the
;      bracket closes ----
        LOOSE
WAITN:  LDA TX          ; (a number's X and E go on too: EV_PUSHS puts L and H)
        LML SP,#>VX
        STA M+
        LDA TE
        LML SP,#>VE
        STA M+
        LDA #CN-STR
        JMP WAIT1
        LOOSE
WAITS:  LDA #CS-STR
WAIT1:  STA D
        LDA PND
        SUB #COMMA
        JNZ E_SN        ; the expression ends inside a bracket
        LDA D
        STA PND
        JMP EV_PUSHS

; ---- W = the number at C, which is NUMTOK, and step over it ----
        LOOSE
GETCON: CALL ADV
        STA WL
        CALL ADV
        STA WH
        CALL ADV
        RET GETCON

; ---- an expression that must be a number from -32768 to 32767, and a closing bracket after it ----
        LOOSE
EVALP:  CALL EVALI
        LDA #')'
        CALL EXPECT
        RET EVALP
; ---- the character in A must be next, and after it an expression that must be a number from
;      -32768 to 32767.
;      XEVAL/XCOMMA: the character is a comma ----
        LOOSE
XCOMMA: LDA #','
XEVAL:  CALL EXPECT
        CALL EVALI
        RET XEVAL
; ---- an expression that must be a number ----
EVALN:  CALL EVAL
        LDA VT
        JNZ E_TM
        RET EVALN
; ---- an expression that must be a number from -32768 to 32767: a decimal one loses its fraction ----
        LOOSE
EVALI:  CALL EVALN
        CALL TOINT
        RET EVALI

; ============================================================
;  The operators. On the stack is the left side, and T is the right side and then the answer.
;
;  + - * / and the comparisons first ask whether both sides are whole (E is 0). Then they are done
;  the short way, as in ROM bank 1, and an answer too big to be whole is noticed and worked out
;  again as a decimal number. Otherwise fbmath.asm does them.
; ============================================================
        PLACE
O_ADD:  LEFTW
        CALL ADDWT,DONEN
        PLACE
O_SUB:  LEFTW
        LDA WE
        OR  TE
        JNZ SUBF
        LDA WH          ; D's top bit: the signs differ. Only then can W - T be too big
        XOR TH
        STA D
        LDA WL
        SUBS TL
        LDA WH
        SBBS TH
        XOR WH          ; the answer's sign is W's: it is right
        JNN DONEN
        LDA D
        JNN DONEN
        LDA WL          ; Too big: T as it was is W less the answer
        SUB TL
        STA TL
        LDA WH
        SBB TH
        STA TH
SUBF:   CALL FADD/FSUB
; ---- an operator is done: the one before it comes off the stack ----
DONEN:  DONE
        DOOPN
        JMP EV_PUSH
; ---- * of two whole numbers: P = |W| x |T|, and then the sign. If P would be 32768 or more it is
;      done again as decimal numbers ----
        PLACE
O_MUL:  LEFTW
        LDA WE
        OR  TE
        JNZ MULF        ; a decimal number
        LDA WL          ; Keep the two as they are, in case the answer is too big
        STA MWL
        LDA WH
        STA MWH
        LDA TL
        STA MT
        LDA TH
        STA MTH
        XOR WH          ; SGN's top bit: the answer is below 0
        STA SGN
        LDA WH          ; W = |W|, and T = |T|
        JNN MUL1
        NEGATE WL,WH
MUL1:   LDA TH
        JNN MUL2
        NEGATE TL,TH
MUL2:   CALL UMUL
        JNZ MULV
MULP:   LDA PL          ; T = P, with its sign (MOD ends here too)
        STA TL
        LDA PH
        STA TH
DIVR1:  LDA SGN         ; (and /)
        JNN DONEN
        JMP O_NEGT
MULV:   LDA MWL         ; Too big: the two as they were, as decimal numbers. (X and E are 0 in both)
        STA WL
        LDA MWH
        STA WH
        LDA MT
        STA TL
        LDA MTH
        STA TH
MULF:   CALL FMUL
        JMP DONEN

; ---- P = W x T, both from 0 to 32768, a bit of T at a time. A = 0, or 1 if P would be 32768 or more:
;      the loop stops as soon as it knows. (An array of several dimensions uses it too) ----
UMUL:   LDM PL
        STI #0
        STI #0
        LDA TH          ; One of them must be below 256, or the answer is 65536 or more. Let T be
        JZ  MUL4        ;   that one: then the loop is eight turns at most
        LDA WH
        JNZ MUL9
        LDA TH
        STA WH
        LDA TL
        STA D
        LDA WL
        STA TL
        LDA D
        STA WL
MUL4:   LDA TL          ; shift T right. Its lowest bit falls into the carry
        ADD #0          ;   (adding 0 clears the carry)
        SHR A
        STA TL
        JNC MUL5
        LDA WL          ; it was 1: P = P + W
        ADDS PL
        LDA WH
        ADCS PH
        JN  MUL9        ; 32768 or more. (Neither is above 32768 here, nor both at that: no carry)
MUL5:   LDA TL
        JZ  MUL8        ; T has no bits left: P is the answer
        LDA WH          ; W = 2 W. If W is 16384 or more, that is 32768 or more, and it will be added,
        SUB #$40        ;   for there is still a 1 in T
        JNC MUL9
        LDA WL
        ADDS WL
        LDA WH
        ADCS WH
        JMP MUL4
MUL8:   RET UMUL        ; (A is 0)
        LOOSE
MUL9:   LDA #1
        RET UMUL

; ---- ^: W to the power T. If T is a whole number (or a decimal one whose value is whole) it is
;      done by squaring: x^13 = x^8 x^4 x^1, the powers of 2 that make 13, each the square of the
;      one before. A power below 0 starts from 1/x instead of x. Any other power is
;      EXP(y LOG(x)): x must then not be below 0. 0^0 is 1, and 0 to a power below 0 is ?/0.
;      The base is kept in fbmath.asm's constant S_PB, the answer so far in S_PR, and MT MTH
;      count what is left of the power ----
        PLACE
O_POW:  CALL GETLEFT
        CALL MKWHOLE    ; y, whole if it can be
        LDA TE
        JNZ POWF
        LDA TH          ; SGN = y's sign, and MT MTH = |y|. (-32768 is $8000, which is right
        STA SGN         ;   when it is read as a number without a sign)
        JNN POW1
        CALL NEGT
POW1:   LDA TL
        STA MT
        LDA TH
        STA MTH
        CALL SWAPWT     ; T = x
        LDA SGN
        JNN POW2
        LDA #K_ONE      ; T = 1/x
        CALL KW
        CALL FDIV
POW2:   LDA #S_PB       ; the base
        CALL KS
        LDA #K_ONE      ; and the answer so far is 1
        CALL KT
        LDA #S_PR
        CALL KS
POW3:   LDA MTH         ; MT MTH shifts right, and its lowest bit falls into the carry.
        ADD #0          ;   (Adding 0 clears the carry)
        SHR A
        STA MTH
        ROR MT
        JNC POW4
        LDA #S_PR       ; it was 1: the answer so far times the base
        CALL KT
        LDA #S_PB
        CALL KW
        CALL FMUL
        LDA #S_PR
        CALL KS
POW4:   LDA MT
        OR  MTH
        JZ  POW5        ; no more of the power
        LDA #S_PB       ; the base is squared
        CALL KT
        CALL TTOW
        CALL FMUL
        LDA #S_PB
        CALL KS
        JMP POW3
        LOOSE
POW5:   LDA #S_PR
        CALL KT
        CALL MKWHOLE    ; (2^3 is the whole number 8)
        JMP DONEN
        LOOSE
POWF:   LDA #S_PY       ; y is kept
        CALL KS
        CALL SWAPWT     ; T = x
        CALL TODEC
        LDA TE
        JZ  POW0        ; x is 0
        LDA TX
        JN  E_FC        ; below 0
        CALL FLOG       ; EXP(y LOG(x))
        LDA #S_PY
        CALL KT         ; (W = what T was)
        CALL FMUL
        CALL FEXP
        JMP DONEN
        LOOSE
POW0:   LDA #S_PY       ; 0 to a power above 0 is 0
        CALL KT
        LDA TX
        JN  E_DZ
        LDA #K_ZERO
        CALL KT
        JMP DONEN

; ---- / and MOD. / of two whole numbers is worked out as in ROM bank 1, towards 0, and if nothing is
;      left over that is the answer. If something is, it is done again as decimal numbers: 7/2 is 3.5.
;      MOD is of whole numbers: fractions are dropped first. Its remainder has the left side's sign.
;      The signs come off both sides first. SGN's top bit is the left side's, and SQ's is on if
;      the two differ ----
        PLACE
O_DIV:  LEFTW           ; (both come here, and OP says which it is)
        LDA OP
        SUB #MODI+NL
        JZ  MOD0
        LDA WE
        OR  TE
        JNZ DIVF        ; a decimal number: fbmath.asm divides
        LDA TL
        OR  TH
        JZ  E_DZ
        LDA WL          ; Keep the two as they are, in case the answer has a fraction
        STA MWL
        LDA WH
        STA MWH
        LDA TL
        STA MT
        LDA TH
        STA MTH
        JMP DIV0
MOD0:   CALL TOINT
        LDA SP          ; (the left side is on the stack still, just above its top)
        CALL STKW
        LDA TL
        OR  TH
        JZ  E_DZ
DIV0:   LDA WH
        STA SGN
        XOR TH
        STA SQ
        LDA SGN
        JNN DIV1
        NEGATE WL,WH
DIV1:   LDA TH
        JNN DIV2
        NEGATE TL,TH
DIV2:   LDA TH
        JNZ DIV5
        LDA TL          ; 1, 2, 4 and so on up to 128 have one bit on: taking 1 away turns that off
        SUB #1          ;   and all the bits below it on
        STA D
        AND TL
        JNZ DIV5
        LDA D           ; and those bits of W are the remainder
        AND WL
        STA N
        LDA OP
        SUB #MODI+NL
        JNZ DIV3
        LDA N           ; MOD: the remainder is the answer
        STA TL
        LDM TH
        STI #0
        JMP DIVR1
DIV3:   LDA N           ; /: there is a remainder, so the answer has a fraction
        JNZ DIVX
        LDA TL
        SUB #32
        JNC DIV4
DIV31:  LDA TL          ; Up to 16: W is shifted right until T's one bit falls out. (What comes into T
        SHR A           ;   at the top does not get that far)
        STA TL
        JC  DIVQ
        LDA WH          ; (the carry is off)
        SHR A
        STA WH
        LDA WL
        SHR A
        STA WL
        JMP DIV31
DIV4:   LDM PL          ; From 32 on it is quicker to go the other way: W is shifted left into P, until T's
        STI #0          ;   bit falls out at the top. That is W times 256 / T, and its high two bytes
DIV41:  LDA WL          ;   are the answer
        ADDS WL
        LDA WH
        ADCS WH
        LDA PL
        ADCS PL
        LDA TL
        ADDS TL
        JNC DIV41
        LDA WH
        STA WL
        LDA PL
        STA WH
        JMP DIVQ
        LOOSE
DIV5:   CALL UDIV/UDIVT ; W = W / T, and P = what is left
        LDA OP
        SUB #MODI+NL
        JZ  MULP
DIV6:   LDA PL          ; /: anything left over means a fraction
        OR  PH
        JNZ DIVX
DIVQ:   LDA WL          ; / : T = W, with its sign
        STA TL
        LDA WH
        STA TH
        LDA SQ
        JN  O_NEGT
        LDA TH          ; -32768 / -1 is 32768: too big to be whole
        JN  BIG
        JMP DONEN
DIVX:   LDA MWL         ; a fraction: the two as they were, as decimal numbers
        STA WL
        LDA MWH
        STA WH
        LDA MT
        STA TL
        LDA MTH
        STA TH
DIVF:   CALL FDIV
        JMP DONEN
        LOOSE
O_NEGT: NEGATE TL,TH
        JMP DONEN
; ---- T = 32768, which is too big to be whole: 0.1 binary x 2^16 ----
        LOOSE
BIG:    STC TL,#0,#0
        STC TX,#0,#144
        JMP DONEN

DONEN1: DONE            ; (DONEN again, near by: see TWINS)
        DOOPN
; ---- The comparisons. True is -1, and false is 0. With their top bits turned over, whole numbers
;      with a sign compare as numbers without. If either side is decimal, fbmath.asm's FCMP
;      compares them, and says 1 if the left side is less, 2 if they are equal and 4 if it is
;      greater. An operator's code less RELI and NL is just such a mask of what makes it true ----
        MACRO TURNT             ; T's top bit
        LDA #$80
        XORS TH
        ENDM
        PLACE
O_LT:   ISDEC RELF
        TURNT
        LEFTLO
        SUB TL
        LEFTHI
        XOR #$80
        SBB TH
        JC  TRUE        ; the left side is less than T
FALSE:  LDM TL
        STI #0
        STI #0
        STC TX,#0,#0
        JMP DONEN
        PLACE
O_GE:   ISDEC RELF
        TURNT
        LEFTLO
        SUB TL
        LEFTHI
        XOR #$80
        SBB TH
        JC  FALSE
TRUE:   LDM TL
        STI #$FF
        STI #$FF
        STC TX,#0,#0
        JMP DONEN
        PLACE
O_LE:   ISDEC RELF
        TURNT
        LDA #0          ; The carry goes on, and 1 more is taken off: now it is also on at the end
        SUB #1          ;   if the two are the same
        LEFTLO
        SBB TL
        LEFTHI
        XOR #$80
        SBB TH
        JC  TRUE
        JMP FALSE
        PLACE
O_GT:   ISDEC RELF
        TURNT
        LDA #0          ; (as O_LE)
        SUB #1
        LEFTLO
        SBB TL
        LEFTHI
        XOR #$80
        SBB TH
        JC  FALSE
        JMP TRUE
        PLACE
O_EQ:   ISDEC RELF
        LEFTLO
        XOR TL
        JNZ FALSE
        LEFTHI
        XOR TH
        JNZ FALSE
        JMP TRUE
        PLACE
O_NE:   ISDEC RELF
        LEFTLO
        XOR TL
        JNZ TRUE
        LEFTHI
        XOR TH
        JNZ TRUE
        JMP FALSE
RELF:   CALL GETLEFT           ; one side is decimal
        CALL FCMP
        STA D
        LDA OP
        SUB #RELI+NL
        AND D
        JNZ TRUE
        JMP FALSE

DONEN2: DONE            ; (and once more)
        DOOPN
; ---- AND, OR, XOR and NOT work on the 16 bits of whole numbers: each side is rounded down first ----
        PLACE
O_AND:  CALL FLRWT
        LDA WL
        AND TL
        STA TL
        LDA WH
        AND TH
        STA TH
        JMP DONEN
        PLACE
O_OR:   CALL FLRWT
        LDA WL
        ORS TL
        LDA WH
        ORS TH
        JMP DONEN
        PLACE
O_XOR:  CALL FLRWT
        LDA WL
        XORS TL
        LDA WH
        XORS TH
        JMP DONEN
        PLACE
O_NOT:  CALL TOFLR
        LDA #$FF
        XORS TL
        LDA #$FF
        XORS TH
        DEC SP          ; (nothing on the left)
        JMP DONEN
; ---- a minus sign in front. A decimal number's sign is the top bit of X. -(-32768) is too big
;      to be whole ----
        PLACE
O_NEG:  DEC SP          ; (nothing on the left)
        LDA TE
        JZ  NEG1
        LDA #$80
        XORS TX
        JMP DONEN
        LOOSE
NEG1:   LDA TH
        XOR #$80
        OR  TL
        JZ  BIG
        JMP O_NEGT

; ---- One byte through a division (UDIV, below, has the rest): WL = P and then WL's eight bits,
;      divided by V, for a V below 256. PL = the remainder ----
DIV8:   LDM D           ; D counts the turns: up to 0, for INC D is 1 step less than DEC D
        STI #-8
DIV81:  LDA WL          ; shift WL left. Its top bit goes into P, and a 0 comes in below
        ADDS WL
        ROL PL
        JC  DIV84       ; P has a ninth bit: V fits for sure
        SUB VL
        JC  DIV83       ; it does not fit: P stays as it was stored
DIV82:  STA PL          ; it fits: take it out, and count it in the bit that came in
        INC WL
DIV83:  INC D
        JNZ DIV81
        RET DIV8
        LOOSE
DIV84:  SUB VL          ; (the ninth bit is not in A, and need not be: what is left is below 256)
        JMP DIV82

; ---- W = W / T, P = the remainder, all without signs. It is done as on paper, a byte of W at a time:
;      DIV8 takes one through, eight bits, and what is left over goes on to the next ----
        LOOSE
UDIVT:  LDA TL          ; (CALL UDIV/UDIVT)
        STA VL
        LDA TH
        STA VH
UDIV:   LDA VH
        JNZ UDIV4
        LDM PL          ; V is below 256. Then so is what is left over, at every turn: P is one byte
        STI #0
        STI #0
        LDA WH
        JZ  UDIV1       ; (and so is W: its high byte gives 0, and leaves 0)
        LDA WL          ; the high byte first: it changes places with the low one,
        STA CH
        LDA WH
        STA WL
        CALL DIV8
        LDA WL
        STA WH
        LDA CH          ;   and then the low one
        STA WL
UDIV1:  CALL DIV8
        RET UDIV
; V is 256 or more. Then the quotient is below 256, and W's high byte is less than V: it is
; left over whole. So P starts as that byte, and only the low byte goes through.
UDIV4:  LDA WH
        STA PL
        LDM PH
        STI #0
        LDM WH
        STI #0
        LDM D
        STI #-8
UDIV5:  LDA WL          ; shift WL left, its top bit going into P
        ADDS WL
        LDA PL
        ADCS PL
        LDA PH
        ADCS PH
        LDA PL          ; does V fit into P?
        SUB VL
        STA CH
        LDA PH
        SBB VH
        JC  UDIV6
        STA PH          ; yes: take it out, and count it
        LDA CH
        STA PL
        INC WL
UDIV6:  INC D
        JNZ UDIV5
        RET UDIV

        LOOSE
NEGT:   NEGATE TL,TH    ; T = 0 - T, and W = 0 - W, where there is no hurry
        RET NEGT
        LOOSE
NEGW:   NEGATE WL,WH
        RET NEGW

; ---- string + string ----
        PLACE
OS_ADD: CALL GETLEFT           ; W = the left side
        LDA WH          ; Is it in one of the five pages? Then the answer is made in that same
        SUB #TMPPG      ;   page, and every page after it is free again: what was in them has
        SUB #5          ;   been used, or is the right side, which is read before anything new
        JNC CAT1        ;   is made. And the left side is where it belongs already: the right one
        LDA WH          ;   goes on after it. So a long chain of + needs a page or two
        STA YH
        ADD #1
        STA TSK
        LDA WL+
        LMP
        LDA M+
        ADD #1
        STA YL
        JMP CAT2
        LOOSE
CAT1:   CALL NEWSTR
        LDA WL
        STA XL
        LDA WH
        STA XH
        CALL APPSTR
CAT2:   CALL APPSTR/APPT
        CALL FINSTR
        LML SP,#>VOP    ; T is a string: DONEN for that
        LDA M+
        STA OP
        SUB PND
        JC  EV_PUSHS
        DOOPS

; ---- compare two strings: character by character, and the shorter is less ----
        PLACE
OS_REL: CALL GETLEFT           ; the left one goes to X and N: its first character, and its length
        LDA WL+
        LMP
        LDA M+
        STA N
        LDA WL
        ADD #1
        STA XL
        LDA WH
        ADC #0
        STA XH
        LDA TL+         ; and the right one to T and D2
        LMP
        LDA M+
        STA D2
        JMP RELS3
        LOOSE
RELS1:  LDA D2
        JZ  RELS7       ; the right one ran out first: the left one is greater
        LDA TL+
        LMP
        LDA M+
        STA D
        LDA XL+
        LMP
        LDA M+
        SUB D
        JC  RELS5
        JNZ RELS7
        INC XL          ; they are the same: on to the next two
        JNZ RELS2
        INC XH
RELS2:  DEC N
        DEC D2
RELS3:  INC TL
        JNZ RELS4
        INC TH
RELS4:  LDA N
        JNZ RELS1
        LDA D2          ; the left one ran out: less, or the same
        JZ  RELS6
RELS5:  LDA #1          ; less
        JMP RELS8
        LOOSE
RELS6:  LDA #2          ; the same
        JMP RELS8
        LOOSE
RELS7:  LDA #4          ; greater
RELS8:  STA D           ; does the operator want that? Its code, less RELI and STR, has a bit for each
        LDA OP
        SUB #RELI+STR
        AND D
        JZ  FALSE
        JMP TRUE

; ============================================================
;  Statements
; ============================================================
; ---- GOTO ----
; To find a line from the top of the program takes some 55 steps for each line on the way. So where
; a line was found is remembered, in LNLO and LNHI: 128 addresses, and a line's place is the
; low seven bits of its number. Two lines can have the same place there, so the number of the line
; that is found there is looked at. CLEAR empties LNHI. A line that is stored or taken out clears the
; variables, if anything has run since they were last cleared, and so do NEW and LOAD: so no address
; here outlives its line.
        MACRO LINENUM           ; T = the number at C, if there is only a number, and then the end of the line
        LDA C                   ;   or a colon. That is most of the time, and is quicker than EVAL. If there is
        XOR #NUMTOK             ;   more, go to \1. (\2 is the label of the line after this one)
        JNZ \1
        LDA TPL+
        LMP
        INM
        LDA M+
        STA TL
        LDA TPL+
        LMP
        INM
        INM
        LDA M+
        STA TH
        LDA TPL+
        LMP
        INM
        INM
        INM
        LDA M+
        JZ  \2
        XOR #':'
        JNZ \1
        ENDM
        PLACE
S_GOTO: LINENUM GOTO1,GOTO2
GOTO2:  LDA TL          ; (GOSUB and ON come here too)
        AND #$7F
        STA D2          ; D2 = the line's place: $00 to $7F, below every operator's
        LML A,#>LNLO
        LDA M+
        STA XL
        LML D2,#>LNHI
        LDA M+
        STA XH
        JZ  GOTO3       ; nothing is remembered there
        LDA XL+         ; is it this line? Its number is one byte in
        LMP
        INM
        LDA M+
        XOR TL
        JNZ GOTO3
        LDA XL+
        LMP
        INM
        INM
        LDA M+
        XOR TH
        JZ  GOTOX
GOTO3:  CALL FINDLN     ; from the top
        JNZ E_UL
        LDA XL          ; and it is remembered
        LML D2,#>LNLO
        STA M+
        LDA XH
        LML D2,#>LNHI
        STA M+
GOTOX:  LDA XL          ; go on at the line X points at
        STA CURL
        ADD #3          ; (its text is three bytes in)
        STA TPL
        LDA XH
        ADC #0
        STA TPH
        LDA TPL+
        JMP NL3
        LOOSE
E_TM2:  JMP E_TM=        ; (see TWINS)
        LOOSE
GOTO1:  CALL EVALN
        CALL TOADR      ; (a line number is 0 to 65535)
        JMP GOTO2

; ---- IF ----
        PLACE
S_IF:   CALL EVAL       ; (EVALN, written out)
        LDA VT
        JNZ E_TM
        LDA TL          ; (a decimal number is never 0)
        OR  TH
        OR  TE
        JZ  IFELSE      ; not true
        LDA C
        XOR #T_THEN
        JNZ STMT        ; no THEN: a GOTO must be here
        FETCHA IF1
IF1:    FETCHB
IF2:    SUB #NUMTOK
        JZ  S_GOTO      ; THEN and a number
        JMP STMT

; ---- IF was not true: look along the line for its ELSE. An IF on the way has an ELSE
;      of its own, which is not ours: D2 counts those ----
IFELSE: STC D2,#0
        LDA TPL         ; X = TP: SKIPTO goes along with X
        STA XL
        LDA TPH
        STA XH
IFE1:   CALL SKIPTO     ; A = the next token, a colon, or the 0 that ends the line
        JZ  S_REM       ; there is no ELSE: on to the next line
        XOR #T_IF
        JZ  IFEIF
        LDA CH
        SUB #T_REM
        JZ  S_REM       ; REM: its text has no ELSE in it
        SUB #T_DATA-T_REM
        JZ  IFEDATA
        SUB #T_ELSE-T_DATA
        JNZ IFE1
        LDA D2
        JZ  IFE3
        DEC D2
        JMP IFE1
        LOOSE
IFEIF:  INC D2
        JMP IFE1
        LOOSE
IFEDATA:
        CALL SKIPDATA   ; DATA: its text is stepped over, and there may be an ELSE after its colon
        JZ  S_REM
        JMP IFE1
        LOOSE
IFE3:   CALL XTOTP      ; ours: carry on after it
        LDA C
        JMP IF2

; ---- DATA as a statement does nothing. Its text ends at a colon that is not in quotes, or with the line.
;      (A colon in quotes was stored as COLONQ, so nobody has to look for quotes here) ----
        PLACE
S_DATA: LDA TPL
        STA XL
        LDA TPH
        STA XH
        CALL SKIPDATA
        JZ  S_REM
        CALL XTOTP,STMT

; ---- TP = X, and C = the byte there ----
        LOOSE
XTOTP:  LDA XL
        STA TPL
        LDA XH
        STA TPH
        LDA TPL+
        FETCHB
        RET XTOTP

; ---- X moves on along a line of the program, past the next token, colon, or the 0 that ends the line. A
;      and CH are that byte. A number, a decimal number and a string are stepped over whole, since one of
;      their bytes may look like a token, or like the 0. IF, READ and DEF look along lines with this ----
        LOOSE
SKIPTO: LDA XL+         ; (GETX, written out)
        LMP
        LDA M+
        STA CH
        INC XL
        JNZ SKT1
        INC XH
SKT1:   LDA CH
        JZ  SKT9
        JN  SKT9        ; a token
        SUB #':'
        JZ  SKT9
        JNC SKIPTO      ; most of the rest are above the three that matter
        ADD #':'-'"'
        JZ  SKTSTR
        ADD #'"'-NUMTOK
        JZ  SKTNUM
        SUB #FLTTOK-NUMTOK
        JNZ SKIPTO
        LDA #4          ; a decimal number: its four bytes, and then its text as a string's
        ADDS XL
        JNC SKTSTR
        INC XH
SKTSTR: CALL GETX       ; a string: its length, and that many characters
SKT5:   ADDS XL
        JNC SKIPTO
        INC XH
        JMP SKIPTO
        LOOSE
SKTNUM: LDA #2          ; a number: its two bytes
        JMP SKT5
        LOOSE
SKT9:   LDA CH
        RET SKIPTO
; ---- X moves on past the next token or colon in the program: over the ends of lines, and over the text of
;      REM and DATA. A and CH are that byte, and D has the low half of its line's address (as CURL has) if
;      it is in another line than X was. A = 0 if there is none: the program is over, or the typed line is ----
        LOOSE
NXTOK:  LDA CH          ; (CH is what it found the last time)
        SUB #T_DATA
        JNZ NXT1
NXDATA: CALL SKIPDATA
        JNZ NXT1        ; (it ended at a colon)
; Each line is its length, its number and its text, and the 0 that ends it: the next line is just
; after that 0. A length of 0 is the end of the program, and there is one after a typed line too.
NXLINE: LDA XL
        STA D
        LDA XL+
        LMP
        LDA M+
        JZ  NXT9
        LDA #3          ; step over the length and the number
        ADDS XL
        JNC NXT1
        INC XH
NXT1:   CALL SKIPTO
        JZ  NXLINE      ; the end of the line: X is the next one
        SUB #T_REM
        JNZ NXT8
NXT2:   CALL GETX       ; REM: the rest of the line is its text. That has no tokens in it, and ends at the 0
        JNZ NXT2
        JMP NXLINE
        LOOSE
NXT8:   LDA CH
NXT9:   RET NXTOK

; ---- X moves on along DATA's text, past the colon or the 0 that ends it. A = 0 if it was the 0 ----
        LOOSE
SKIPDATA:
        CALL GETX
        JZ  SKD9
        XOR #':'
        JNZ SKIPDATA
        LDA CH
SKD9:   RET SKIPDATA

; ---- CONT ----
        PLACE
S_CONT: LDA CNTH
        JZ  E_CN
        STA TPH
        LDA CNCL
        STA CURL
        LDA CNTL
        STA TPL
; ---- carry on at TP, which has just been changed ----
RESUME: LDA TPL+
        LMP
        LDA M+
        STA C
        JMP STMT

; ---- NEW: no program ----
        PLACE
S_NEW:  LML #<PROG,#>PROG
        STI #0
        LDM EOPL
        STI #<PROG
        STI #>PROG
        CALL CLEAR,READY

; ---- RUN ----
        PLACE
S_RUN:  CALL CLEAR
        LDA C
        JZ  RUN1
        SUB #':'
        JNZ S_GOTO      ; RUN and a line number
RUN1:   LDM TPL
        STI #<PROG
        STI #>PROG
        JMP NL1

; ============================================================
;  GOSUB and FOR
; ============================================================
; Both keep what they need on one stack, and each byte of an entry is in a page of its own (FMK to
; FCL). FSP is the newest entry's place in all of them. The pages are the first fourteen of the
; variables', at places FBOT to FTOP-1 (see the map of RAM): FBOT is the bottom, which is no entry,
; and so 37 GOSUBs and FORs can be open at once.
;
;   FMK  what NEXT does: NEXTUP or NEXTANY. A GOSUB's, and the bottom's, says ?NF
;   FVL  the variable's code (FCODE). A GOSUB has $80, and the bottom $FF: both have the top bit
;   FVH  the variable's page
;   FLL FLH FLX FLE  the limit, as the number it is: L H X E
;   FSL FSH FSX FSE  the step, the same
;   FTL FTH FCL  where the text is: after the FOR, or after the GOSUB
;
; ---- GOSUB ----
        PLACE
S_GOSUB:
        LINENUM GOSUB1,GOSUB3
GOSUB3: LDA #3          ; RETURN comes back to after the number
        ADDS TPL
        JNC GOSUB2
        INC TPH
GOSUB2: CALL PUSHF      ; a new entry
        LML FSP,#>FMK   ; (a NEXT that meets this has no FOR)
        STI #@E_NF
        LML FSP,#>FVL
        STI #$80
        TEXTKEEP
        JMP GOTO2       ; and then as GOTO
        LOOSE
GOSUB1: CALL EVALN
        CALL TOADR
        JMP GOSUB2

; ---- a new entry on the stack: ?OM if it is full ----
PUSHF:  LDA FSP
        SUB #FTOP-1
        JZ  E_OM
        INC FSP
        RET PUSHF

        MACRO TEXTKEEP          ; keep where the text is, for RETURN or NEXT to go back to
        LDA TPL
        LML FSP,#>FTL
        STA M+
        LDA TPH
        LML FSP,#>FTH
        STA M+
        LDA CURL
        LML FSP,#>FCL
        STA M+
        ENDM

        MACRO TEXTBACK          ; go back there
        LML FSP,#>FTL
        LDA M+
        STA TPL
        LML FSP,#>FTH
        LDA M+
        STA TPH
        LML FSP,#>FCL
        LDA M+
        STA CURL
        ENDM

; ---- RETURN goes back to the newest GOSUB, and WEND to the newest WHILE, which looks at its condition
;      again as if it were met for the first time. Any FOR or WHILE opened since then is forgotten. D =
;      what FVL has for the one that is looked for ----
        PLACE
S_RETURN:
        STC D,#$80
RETN1:  LML FSP,#>FVL
        LDA M+
        XOR D
        JZ  RETN3
        XOR D           ; (A = FVL's byte again)
        JN  RETN4       ; the bottom, or a WEND that meets a GOSUB
        DEC FSP
        JMP RETN1
        LOOSE
RETN3:  TEXTBACK
        DEC FSP
        JMP RESUME
        LOOSE
RETN4:  LDA D
        JN  E_RG
E_WE:   LDM E1
        STI #'W'
        STI #'E'
        JMP ERROR
        PLACE
S_WEND: STC D,#1
        JMP RETN1

; ---- WHILE. It goes on the stack with the address of its own word, for WEND to go back to. If its
;      condition is not true it comes off again, and the program goes on after its WEND: that is looked
;      for along the program's lines, and D2 counts the WHILEs on the way, which have WENDs of their own ----
        PLACE
S_WHILE:
        CALL PUSHF
        LML FSP,#>FMK
        STI #@NXWHILE
        LML FSP,#>FVL
        STI #1
        LDA TPL         ; (the word is the byte before TP)
        SUB #1
        LML FSP,#>FTL
        STA M+
        LDA TPH
        SBB #0
        LML FSP,#>FTH
        STA M+
        LDA CURL
        LML FSP,#>FCL
        STA M+
        LDA FSP         ; Was this WHILE open already, and left with GOTO? Then that entry, which says the
        STA N           ;   same, is the one, and any opened after it is forgotten. As with FOR, the
WHI4:   DEC N           ;   newest GOSUB is as far as it looks
        LML N,#>FVL
        LDA M+
        JN  WHI5
        LML N,#>FTL     ; (no FOR has this address: its own is after its words)
        LDA M+
        LML FSP,#>FTL
        XOR M+
        JNZ WHI4
        LML N,#>FTH
        LDA M+
        LML FSP,#>FTH
        XOR M+
        JNZ WHI4
        LDA N
        STA FSP
WHI5:   CALL EVALN
        LDA TL
        OR  TH
        OR  TE
        JNZ ENDST       ; true
        DEC FSP
        LDA TPL
        STA XL
        LDA TPH
        STA XH
        LDA CURL
        STA D
        LDA #0
        STA D2
        STA CH          ; (NXTOK must not take an old one for DATA)
WHI1:   CALL NXTOK
        JZ  E_WE        ; the program's end
        SUB #T_WHILE
        JZ  WHI2
        SUB #T_WEND-T_WHILE
        JNZ WHI1
        LDA D2
        JZ  WHI3
        DEC D2
        JMP WHI1
        LOOSE
WHI2:   INC D2
        JMP WHI1
        LOOSE
WHI3:   LDA D           ; ours: D = the low half of its line's address
        STA CURL
        CALL XTOTP,ENDST

        PLACE
NXWHILE:
        DEC FSP         ; NEXT with no name: a WHILE that was left with GOTO is not a FOR
        JMP NEXT4

; ---- FOR ----
        PLACE
S_FOR:  CALL GETVAR
        LDA VK
        JNZ E_SN        ; (a string will not do, nor a % name,
        LDA VPH
        JN  E_SN        ;   nor an array's element)
        LDA C
        XOR #'='
        JNZ E_SN
        FETCHA FOR02
FOR02:  FETCHB
        CALL EVALN
        CALL STOREV
        LDA C
        XOR #T_TO
        JNZ E_SN
        FETCHA FOR03
FOR03:  FETCHB
        CALL EVALN
        LDA TL          ; the limit
        STA LIML
        LDA TH
        STA LIMH
        LDA TX
        STA LIMX
        LDA TE
        STA LIME
        STC TL,#1,#0    ; the step is 1 unless STEP says otherwise
        STC TX,#0,#0
        LDA C
        XOR #T_STEP
        JNZ FOR1
        FETCHA FOR01
FOR01:  FETCHB
        CALL EVALN
FOR1:   CALL FCODE      ; (VPL is now the variable's code)
        LDA FSP         ; A FOR with this variable that is still open is forgotten, with any
        STA N           ;   opened after it. Look down the stack as far as the last GOSUB
FOR2:   LML N,#>FVL
        LDA M+
        JN  FOR4        ; a GOSUB, or the bottom: there is none
        XOR VPL
        STA D
        LML N,#>FVH
        LDA M+
        XOR VPH
        OR  D
        JZ  FOR3        ; this variable's
        DEC N
        JMP FOR2
FOR3:   LDA N           ; the stack is cut back to under it
        SUB #1
        STA FSP
FOR4:   CALL PUSHF
        LDA VPL
        LML FSP,#>FVL
        STA M+
        LDA VPH
        LML FSP,#>FVH
        STA M+
        LDA LIML
        LML FSP,#>FLL
        STA M+
        LDA LIMH
        LML FSP,#>FLH
        STA M+
        LDA LIMX
        LML FSP,#>FLX
        STA M+
        LDA LIME
        LML FSP,#>FLE
        STA M+
        LDA TL
        LML FSP,#>FSL
        STA M+
        LDA TH
        LML FSP,#>FSH
        STA M+
        LDA TX
        LML FSP,#>FSX
        STA M+
        LDA TE
        LML FSP,#>FSE
        STA M+
        TEXTKEEP
        LDA TE          ; Which NEXT is for it? NEXTUP is quick, but is only for a name of one
        OR  LIME        ;   letter, a whole limit, and a whole step that counts up. NEXTANY does
        JNZ FOR5        ;   all of them
        LDA TH
        JN  FOR5
        LDA VPH
        XOR #VARPG
        JNZ FOR5
        LML FSP,#>FMK
        STI #@NEXTUP
        JMP ENDST
        LOOSE
FOR5:   LML FSP,#>FMK
        STI #@NEXTANY
        JMP ENDST

; ---- The code by which a FOR and its NEXT name a variable: its page, and its place in that. $20 is
;      added to the place if the name has a second character: then the place alone tells a name of
;      one letter from all others ----
        LOOSE
FCODE:  LDA VPH
        XOR #VARPG
        JZ  FCODE1
        LDA #$20
        ORS VPL
FCODE1: RET FCODE

; ---- NEXT ----
        PLACE
S_NEXT: LDA C
        SUB #'A'
        SUB #26
        JNC NEXT4       ; no name
        LDA C
        STA YL
        FETCHA NEXT1
NEXT1:  FETCHB
        LML A,#>OPTAB
        LDA M+
        JNN NEXT6       ; there is more to the name
NEXT2:  LML FSP,#>FVL   ; is the newest FOR this variable's?
        LDA M+
        XOR YL
        JNZ NEXT5
NEXT3:  LML FSP,#>FMK   ; yes: NEXTUP or NEXTANY
        WAYS NEXTUP,NEXTANY,NXWHILE,E_NF
        DISP
        LOOSE
NEXT4:  LML FSP,#>FVL   ; NEXT with no name is for the newest
        LDA M+
        STA YL
        JMP NEXT3
        LOOSE
NEXT5:  LML FSP,#>FVL   ; no: it is forgotten, and the one before it may be
        LDA M+
        JN  E_NF        ; (a GOSUB, or the bottom)
        DEC FSP
        JMP NEXT2
        LOOSE
NEXT6:  LDA YL          ; a name with more to it than a letter: the same, but its page is
        STA NS          ;   looked at as well
        CALL GETVAR/GETV1
        CALL FCODE
NEXT7:  LML FSP,#>FVL
        LDA M+
        JN  E_NF
        XOR VPL
        STA D
        LML FSP,#>FVH
        LDA M+
        XOR VPH
        OR  D
        JZ  NEXT3
        DEC FSP
        JMP NEXT7

; ---- NEXT for a whole step up, a whole limit, and a variable whose place, YL, is in the first page.
;      If the variable is no longer whole (the loop may have changed it), NEXTANY does it. The
;      variable's high half has its top bit turned over for the sum. Then numbers from -32768 to
;      32767 are 0 to 65535, and a sum that goes past the top is one with a carry ----
        PLACE
NEXTUP: LDA YL          ; the variable's E: whole if it is 0. (It is at YL + $80 in the H page)
        OR  #$80
        LML A,#>VHIGH
        LDA M+
        JNZ NEXTANY
        LML YL,#>VLOW
        LDA M+
        LML FSP,#>FSL
        ADD M+
        STA TL
        LML YL,#>VLOW
        STA M+
        LML YL,#>VHIGH
        LDA M+
        XOR #$80
        LML FSP,#>FSH
        ADC M+
        STA D
        XOR #$80
        LML YL,#>VHIGH
        STA M+
        JC  NEXTBIG     ; past 32767
        LML FSP,#>FLL   ; the loop is over if the limit is less than the variable now
        LDA M+
        SUB TL
        LML FSP,#>FLH   ; (the limit's top bit turned over too. XOR leaves the carry alone)
        LDA M+
        XOR #$80
        SBB D
        JC  NEXTX
NEXTGO: TEXTBACK        ; round again, from after the FOR
        LDA TPL+
        LMP
        LDA M+
        STA C
        JMP ENDST
NEXTBIG:                ; The variable is now 32768 or more, which is too big to be whole, and so it
        STA TH          ;   is over the limit too. Its two bytes, read as a number without a sign,
        LDA YL          ;   are what it is: it is stored again as that
        STA VPL
        STC VPH,#VARPG
        CALL UNSGN
        CALL STOREV
NEXTX:  DEC FSP         ; the loop is over: the FOR is forgotten
        LDA C
        SUB #','
        JNZ ENDST
        CALL ADV,S_NEXT ; NEXT I,J

; ---- NEXT for any other: the variable = it + the step, and then the loop is over if it has gone
;      past the limit: above it if the step is 0 or more, below it if the step is less than 0 ----
        PLACE
NEXTANY:
        LML FSP,#>FVL   ; VP = the variable
        LDA M+
        AND #$5F        ; (without FCODE's $20)
        STA VPL
        LML FSP,#>FVH
        LDA M+
        STA VPH
        CALL LOADV      ; W = the variable
        LML FSP,#>FSL   ; T = the step
        LDA M+
        STA TL
        LML FSP,#>FSH
        LDA M+
        STA TH
        LML FSP,#>FSX
        LDA M+
        STA TX
        LML FSP,#>FSE
        LDA M+
        STA TE
        CALL ADDWT      ; T = W + T,
        CALL STOREV     ;   which is stored
        CALL TTOW       ; W = it, and T = the limit
        LML FSP,#>FLL
        LDA M+
        STA TL
        LML FSP,#>FLH
        LDA M+
        STA TH
        LML FSP,#>FLX
        LDA M+
        STA TX
        LML FSP,#>FLE
        LDA M+
        STA TE
        CALL FCMP       ; A = 1 if W < T, 2 if they are the same, 4 if W > T
        STA D
        LML FSP,#>FSE   ; the step's sign: X's top bit if it is decimal, H's if it is whole
        LDA M+
        JZ  NXA1
        LML FSP,#>FSX
        LDA M+
        JMP NXA2
        LOOSE
NXA1:   LML FSP,#>FSH
        LDA M+
NXA2:   JN  NXA3
        LDA D           ; up: over if the variable is above the limit
        SUB #4
        JZ  NEXTX
        JMP NEXTGO
        LOOSE
NXA3:   LDA D           ; down: over if it is below
        SUB #1
        JZ  NEXTX
        JMP NEXTGO

; ---- CLEAR: every variable is 0 ----
        PLACE
S_CLEAR:
        CALL CLEAR
        LDA C           ; CLEAR 1000 kept room for strings, in Microsoft's. The number is stepped over
        SUB #NUMTOK
        JNZ ENDST
        CALL GETCON,ENDST

; ============================================================
;  Variables
; ============================================================
; ---- a name is at C, and its first letter has been looked at already. NS and NP = the place and the
;      page of what it names, and C = what comes after it. A says what that is:
;        0  a number                     (A, A!)     NS = the letter
;        1  a string                     (A$)             the letter - $20: its page is noted there
;        2  an array of numbers          (A(, A!()        the letter + $20: its address, and so for all arrays
;        3  a whole number               (A%)             the letter - $41
;        4  an array of whole numbers    (A%()            the letter - $41 + WSLOT
;           or of strings                (A$()            the letter - $41 + SSLOT
;      An array's bracket is still at C. NAME/NAME1: the first letter is in NS already, and stepped over ----
NAME0:  LDA C           ; (from here if a name must come next: ?SN if there is no letter)
        SUB #'A'
        SUB #26
        JNC E_SN
NAME:   LDA C
        STA NS
        CALL ADV
NAME1:  LDM NP
        STI #VARPG
        LML C,#>OPTAB
        LDA M+
        JN  NAME8       ; the name is over
        SUB #4
        JC  NAME9       ; $, a bracket or %
        ADD #4          ; a second character: it says which page
        STA NP
NAME15: FETCHA NAME2    ; (any character after the second is stepped over)
NAME2:  FETCHB
        LML C,#>OPTAB
        LDA M+
        JN  NAME8
        SUB #4
        JNC NAME15
        JMP NAME9
NAME8:  LDA #0
        RET NAME
        LOOSE
NAME9:  ADD #4
        STA K           ; what follows the letters: ! is 0, $ is 1, a bracket 2 and % 3
        SUB #2
        JZ  NAMEA
        CALL ADV
        SUB #'('
        JZ  NAMEB
        LDA K
        JZ  NAMEX       ; A! is A
        SUB #1
        JZ  NAMES
        LDA #-$41
        ADDS NS
        LDA #3
NAMEX:  RET NAME
        LOOSE
NAMES:  LDA #-$20
        ADDS NS
        LDA #1
        RET NAME
        LOOSE
NAMEB:  LDA K
        JZ  NAMEA
        SUB #1
        JZ  NAMESA
        LDA #WSLOT-$41
        JMP NAMEW
        LOOSE
NAMESA: LDA #SSLOT-$41
NAMEW:  ADDS NS
        LDA #4
        RET NAME
        LOOSE
NAMEA:  LDA #$20
        ADDS NS
        LDA #2
        RET NAME

; ---- VP = the variable named at C, and VK = its kind. A number: VPL = its place, and VPH = the
;      page of its low half. (Its high half is HIP pages on.) An array's element: its address, which
;      is $B000 or more, so VPH's top bit tells the two apart. A string: VPH = its own page.
;      GETVAR/GETV1: as NAME1 ----
GETVAR: LDA C
        SUB #'A'
        SUB #26
        JNC E_SN
        LDA C
        STA NS
        FETCHA GETV0
GETV0:  FETCHB
GETV1:  CALL NAME/NAME1
        JNZ GETV2
        STA VK          ; (0) a number
GETVN:  LDA NS
        STA VPL
        LDA NP
        STA VPH
        RET GETVAR
        LOOSE
GETVW:  STC VK,#2       ; A%
        JMP GETVN
GETV2:  SUB #1
        JZ  GETVS
        SUB #2
        JNZ GETVA       ; an array's element
        JMP GETVW
; A string variable. In the first set of pages is the page that the string lives in. If that is 0
; it has none yet, and takes one now.
GETVS:  LDA NS+
        LMP
        LDA M+
        JNZ GETVS1
        LDA HBH         ; The arrays' bottom goes down to the start of the page below it, and
        SUB EOPH        ;   that page is the string's. It must be above the one the program ends in
        SUB #2
        JC  E_OM        ; no room
        DEC HBH
        LDM HBL
        STI #0
        LDA HBH         ; note which page it is
        CALL SWB
        LDA HBH         ; and it has no characters yet
        LMH A
        LML #0
        STI #0
        LDA HBH
GETVS1: STA VPH
        STC VK,#1
        RET GETVAR
; An array's element
        LOOSE
GETVA:  CALL BRACK
        LDA ARGC
        JNZ GETVAN
        CALL ELEMENT
GETVA1: LDA TL
        STA VPL
        LDA TH
        STA VPH
        LDA NS          ; (ELEMENT leaves NS at the place of the array's address, and that says what
        SUB #WSLOT      ;   kind of array it is)
        JC  GETVA0
        STC VK,#2
        SUB #SSLOT-WSLOT
        JC  GETVA9
        STC VK,#3
GETVA9: RET GETVAR
        LOOSE
GETVA0: STC VK,#0
        RET GETVAR
        LOOSE
GETVAN: CALL ELEMENT/ELEMN,GETVA1

; ---- The brackets after an array's name, for LET and its like, and for DIM. C is the opening one, and
;      it goes on past the closing one. EVAL may meet other names, so this one has to wait somewhere
;      safe while the numbers are worked out: on EVAL's own stack, which is empty now. The numbers go
;      on after it, the last one is in T, and ARGC is how many commas there were ----
BRACK:  LDA NS
        LML SP,#>VLO
        STA M+
        LDA NP
        LML SP,#>VHI
        STA M+
        INC SP
        FETCHA BRACK1
BRACK1: FETCHB
        CALL EVAL/EVALL
        FETCHA BRACK2
BRACK2: FETCHB
        RET BRACK

; ---- store T in the variable VP points at. It is stored through a pointer, as COPY does: the
;      pointer's high half is put in SCR, at the place of its low half, and LMH M+ takes it from there ----
STOREV: LDA VPH
        JN  STOV4       ; an array's element
        LDA VPL
        SUB #$41
        JC  STOW        ; (below $41: a name with %)
        LDA VPH
        LML VPL,#>SCR   ; A number in the variables' pages: L at VP, and X $80 places on: NSX
        STA M+
        LDA VPL
        OR  #$80
        STA NSX
        LDA VPH
        LML NSX,#>SCR
        STA M+
        LDA TL
        LML VPL,#>SCR
        LMH M+
        STA M+
        LDA TX
        LML NSX,#>SCR
        LMH M+
        STA M+
        LDA VPH         ; H and E are in the other set of pages
        ADD #HIP
        LML VPL,#>SCR
        STA M+
        LML NSX,#>SCR
        STA M+
        LDA TH
        LML VPL,#>SCR
        LMH M+
        STA M+
        LDA TE
        LML NSX,#>SCR
        LMH M+
        STA M+
        RET STOREV
STOV4:  LDA VK
        SUB #2
        JZ  STOW5       ; an element of a % array
        LDA VPH
STOV5:  LML VPL,#>SCR   ; An element: its four bytes are one after another. (Its address is a multiple
        STA M+          ;   of 4: they are all in one page)
        STA M+
        STA M+
        STA M+
        LDA TL
        LML VPL,#>SCR
        LMH M+
        STA M+
        LDA TH
        LML VPL,#>SCR
        INM
        LMH M+
        STA M+
        LDA TX
        LML VPL,#>SCR
        INM
        INM
        LMH M+
        STA M+
        LDA TE
        LML VPL,#>SCR
        INM
        INM
        INM
        LMH M+
        STA M+
        RET STOREV
; A whole number: T is made one (the fraction dropped towards 0; ?FC past -32768 to 32767), and
; its two bytes are stored: at VP and VP + 1 in an array, or at VP and HIP pages on for A%
        LOOSE
STOW:   CALL TOINT
        LDA VPH
        LML VPL,#>SCR
        STA M+
        LDA TL
        LML VPL,#>SCR
        LMH M+
        STA M+
        LDA #HIP
        ADD VPH
        LML VPL,#>SCR
        STA M+
        LDA TH
        LML VPL,#>SCR
        LMH M+
        STA M+
        RET STOREV
        LOOSE
STOW5:  CALL TOINT
        LDA VPH
        LML VPL,#>SCR
        STA M+
        STA M+
        LDA TL
        LML VPL,#>SCR
        LMH M+
        STA M+
        LDA TH
        LML VPL,#>SCR
        INM
        LMH M+
        STA M+
        RET STOREV

; ---- store the string T in the variable VP points at. A string variable has a page of its own, and VPH is
;      that. An element of an array has a BLOCK of 16, 32, 64, 128 or 256 bytes: the string's length,
;      its characters, and what is left over. The element's four bytes are the block's address, L H, how
;      many characters it can hold (15, 31, 63, 127 or 255), and one not used. All are 0 while it has none.
;      A string that is too long for the block gets a bigger one, from the bottom of the arrays, and the old
;      one is lost until CLEAR. Each is twice the last or more, so the lost ones together are smaller than
;      the one in use. A block's address is a multiple of its size, so it lies in one page ----
        LOOSE
STORES: STC YL,#0       ; Y = where the string goes, its length first
        LDA VPH
        STA YH
        LDA VK
        SUB #3
        JNZ STS5
        LDA VPL         ; X = the element, and Y = its block,
        STA XL
        LDA VPH
        STA XH
        CALL GETX
        STA YL
        CALL GETX
        STA YH
        CALL GETX       ;   which holds D2 characters
        STA D2
        LDA TL+         ; N = how many there are
        LMP
        LDA M+
        STA N
        LDA D2
        SUB N
        JNC STS4        ; it fits
        LDA #15         ; the smallest that will do
STS2:   STA D2
        SUB N
        JNC STS3
        LDA D2
        ADD A
        ADD #1
        JMP STS2
STS3:   LDA #0          ; Y = HB less D2 and 1 more. (The 1 goes in as a borrow)
        SUB #1
        LDA HBL
        SBB D2
        STA YL
        LDA HBH
        SBB #0
        STA YH
        SUB EOPH        ; (it must be above the page that the program ends in)
        JCZ E_OM
        LDA D2          ; down to a multiple of the size
        XOR #$FF
        AND YL
        STA YL
        STA HBL
        LDA YH
        STA HBH
        LDA #-3         ; and the element has it
        ADDS XL
        LDA YL
        CALL PUTX
        LDA YH
        CALL PUTX
        LDA D2
        CALL PUTX
STS4:   LDA YH
        JZ  STS9        ; (no characters, and no block: it is the 0 it was)
STS5:   LDA TL+
        LMP
        LDA M+
        CALL PUTY/PUTY1
        CALL APPSTR/APPT
STS9:   RET STORES

; ---- DIM ----
        PLACE
S_DIM:  CALL NAME/NAME0       ; (NS = where the array's address will be kept)
        SUB #2
        JZ  DIM1
        SUB #2
        JNZ E_SN        ; it is no array
DIM1:
        CALL BRACK
        STC DIMF,#1
        CALL ELEMENT/ELEMN
        LDA C
        SUB #','
        JNZ ENDST
        CALL ADV,S_DIM

; ---- start a new string: Y = where its first character will go ----
        LOOSE
NEWSTR: LDA TSK         ; The next of the five pages. They are a stack: EVAL starts with it
        STA YH          ;   empty, and joining two strings hands pages back (see OS_ADD)
        INC TSK
        SUB #TMPPG+6
        JZ  E_OM        ; there is no sixth
        LDM YL
        STI #1
        RET NEWSTR
; ---- put A at Y, and move Y on. A 256th character is an error. PUTY1: no such check ----
        LOOSE
PUTY:   STA D
        LDA YL
        JZ  E_LS        ; Y has come right round its page: a 256th character
        LDA D
PUTY1:  STA D
        LDA YH          ; (through a pointer: see COPY)
        LML YL,#>SCR
        STA M+
        LDA D
        LML YL,#>SCR
        LMH M+
        STA M+
        INC YL
        RET PUTY
; ---- add to the string at Y the string T points at. APPSTR: the one X points at. APPN: N characters
;      from X on ----
APPT:   LDA TL          ; (CALL APPSTR/APPT)
        STA XL
        LDA TH
        STA XH
APPSTR: LDA XL+
        LMP
        LDA M+
        STA N
        INC XL
        JNZ APPN
        INC XH
APPN:   LDA N
        JZ  APPN9
        LDA #0          ; Is there room? 256 - YL is what is left of the page. (If YL is 0 again it
        SUB YL          ;   is full, and that comes out as 0 too)
        SUB N
        JC  E_LS
APPN1:  LDA XL+         ; a character
        LMP
        LDA M+
        STA D
        LDA YH          ; (through a pointer: see COPY)
        LML YL,#>SCR
        STA M+
        LDA D
        LML YL,#>SCR
        LMH M+
        STA M+
        INC YL
        INC XL
        JNZ APPN2
        INC XH
APPN2:  DEC N
        JNZ APPN1
APPN9:  RET APPSTR
; ---- the string at Y is complete: its length goes in front, and T = the string ----
FINSTR: DEC YL
        STA D
        LDA YH          ; (through a pointer: see COPY)
        LML #0,#>SCR
        STA M+
        LDA D
        LML #0,#>SCR
        LMH M+
        STA M+
        LDA YH
        STA TH
        LDM TL
        STI #0
        RET FINSTR

; ============================================================
;  Functions. Each comes back to a closing bracket: ATCLOSE sees to that
; ============================================================
; ---- The commas in a function's brackets. They are done together, when the bracket closes, from the
;      last back to the first. Then the first thing in the brackets is on the stack at SP, the next one
;      at SP + 1, and T is the last ----
        PLACE
OS_COMMA:
        LDA PND
        SUB #COMMA
        JZ  WAITS      ; another comma: it waits as well
        LDM VT
        STI #1
        JMP COMMA1
        PLACE
O_COMMA:
        LDA PND
        SUB #COMMA
        JZ  WAITN
        LDM VT
        STI #0
COMMA1: STC ARGC,#0,#0  ; (and ATYP)
        STC D,#0
COMMA2: LDA ATYP        ; Only the first thing may be a string, but we are going backwards: what was the
        ORS D           ;   first until now is not, for there is another in front of it. D = 1 if any of
        LDA OP          ;   those was a string: only INSTR wants that
         ; 0 if what is left of it is a number, 1 if it is a string
        SUB #CN
        STA ATYP
        INC ARGC
        DEC SP
        LML A,#>VOP
        LDA M+
        STA OP
        SUB #CN
        SUB #2
        JC  COMMA2      ; another comma
        LDA PND
        SUB #CLOSE
        JNZ E_SN
        LDA OP          ; what are the brackets?
        SUB #FNC
        JC  COMMAR      ; an array's, or their own
        SUB #3          ; LEN, ASC or VAL: a string, and only one
        JC  COMMA4
        SUB #T_INSTR-T_ABS
        JZ  F_INSTR
        LDA VT
        OR  D
        JNZ E_TM
        LDA OP
        SUB #FNC+T_LEFT-T_LEN
        JC  E_SN        ; and nothing in front of LEFT$ takes two either
        JZ  F_LR
        SUB #1
        JZ  F_LR        ; RIGHT$
        SUB #1
        JZ  F_MID
        SUB #1
        JZ  F_STRG
        JMP E_SN        ; (INT to EXP take one)
        LOOSE
COMMA4: LDA VT
        JZ  E_TM
        JMP E_SN
        LOOSE
COMMAR: ADD #FNC-PAR
        JZ  E_SN        ; their own: there are no commas in those
        LDA ATYP        ; an array's: numbers only
        OR  VT
        OR  D
        JNZ E_TM
        LDA OP
        XOR #ARL
        JZ  COMMAL
        CALL ELEMENT/ELEMN,O_ARR1
        LOOSE
COMMAL: RET EVAL        ; (as O_ARL)

; ---- a wrong number of values, or a wrong kind. But first the bracket has to close: until then
;      a comma may come, or the end, which is an error of its own ----
        PLACE
FN_SN:  ATCLOSE WAITN
        JMP E_SN
        PLACE
FN_TM:  ATCLOSE WAITN
        JMP E_TM
        PLACE
FS_TM:  ATCLOSE WAITS
        JMP E_TM

        PLACE
FS_LEN: ATCLOSE WAITS   ; (T is the address of the string's length)
        LDA TL+
        LMP
        LDA M+
        JMP BYTE
        PLACE
F_PEEK: ATCLOSE WAITN
        CALL TOADR
        LDA TL+
        LMP
        LDA M+
BYTE:   STA TL          ; the answer is the byte in A
        LDM TH
        STI #0
        STC TX,#0,#0
        JMP EV_CL1
        PLACE
FS_ASC: ATCLOSE WAITS
        LDA TL+
        LMP
        LDA M+
        JZ  E_FC        ; an empty string has no first character
        LDA M+
        JMP BYTE
; ---- VAL: the string is copied to LBUF, and read as INPUT reads a number ----
        PLACE
FS_VAL: ATCLOSE WAITS
        LDM YL          ; (from LBUF's second byte, so that PUTY's count works as it does
        STI #1          ;   for a string. If the string has 255 characters, Y comes round
        LDM YH
        STI #>LBUF      ;   to the first byte for the 0 that ends it, and so does SI.)
        CALL APPSTR/APPT
        LDA #0
        CALL PUTY/PUTY1
        LDM SI
        STI #1
        CALL PARSEN     ; T = the number, or 0
        JMP EV_CL1
        PLACE
F_FRE:  ATCLOSE WAITN
        LDA HBL         ; the room between the program and the arrays: 0 to 65535
        SUB EOPL
        STA TL
        LDA HBH
        SBB EOPH
        STA TH
        CALL UNSGN,EV_CL1
        PLACE
F_ABS:  ATCLOSE WAITN
        LDA TE
        JZ  ABS1
        LDA TX          ; a decimal number: its sign bit goes off
        AND #$7F
        STA M+
        JMP EV_CL1
        LOOSE
ABS1:   LDA TH
        JNN EV_CL1
        CALL NEGT       ; (-32768 gives 32768, which is too big to be whole)
        CALL UNSGN,EV_CL1
        PLACE
F_SGN:  ATCLOSE WAITN
        LDA TE
        JZ  SGN0
        LDA TX          ; a decimal number is never 0
        JN  SGN1
SGN2:   LDA #1
        JMP BYTE
        LOOSE
SGN0:   LDA TH
        JN  SGN1
        OR  TL
        JZ  EV_CL1      ; 0 stays 0
        JMP SGN2
        LOOSE
SGN1:   STC TL,#$FF,#$FF
        STC TX,#0,#0
        JMP EV_CL1
; ---- SQR: fbmath.asm's FSQR, the nearest to the true square root ----
        PLACE
F_SQR:  ATCLOSE WAITN
        CALL FSQR,EV_CL1
; ---- INT, SIN, COS, TAN, ATN, LOG and EXP: fbmath.asm does each, with T in and T out. EV_FN
;      kept which of them it is, 0 to 6, in the low byte of the function's own stack entry ----
        PLACE
F_MATH: ATCLOSE WAITN
        LDA SP
        SUB #1
        LML A,#>VLO
        LDA M+
        JNZ FM1
        CALL FINT,EV_CL1
        LOOSE
FM1:    SUB #1
        JNZ FM2
        CALL FSIN,EV_CL1
        LOOSE
FM2:    SUB #1
        JNZ FM3
        CALL FSIN/FCOS,EV_CL1
        LOOSE
FM3:    SUB #1
        JNZ FM4
        CALL FTAN,EV_CL1
        LOOSE
FM4:    SUB #1
        JNZ FM5
        CALL FATN,EV_CL1
        LOOSE
FM5:    SUB #1
        JNZ FM6
        CALL FLOG,EV_CL1
        LOOSE
FM6:    CALL FEXP,EV_CL1
; ---- RND(n), as Microsoft has it: above 0, the next number from 0 up to 1. 0, the last one
;      again. Below 0, a new start from n, as RANDOMIZE makes one, and its first number. RND's
;      number x is 16 bits, never 0: the answer is x / 65536 (the manual says how x is made) ----
        PLACE
F_RND:  ATCLOSE WAITN
        LDA #K_ZERO
        CALL KW
        CALL FCMP       ; 1: n is above 0. 2: it is 0. 4: it is below 0
        SUB #2
        JZ  RND3        ; 0: x as it is
        JC  RND2        ; (it borrowed: above 0)
        CALL TOADR
        CALL SEED
RND2:   LDA RNH         ; x = x XOR (x shifted left 7). That is x shifted left 8 and
        SHR A           ;   back 1, so each byte takes a bit from the byte above it
        LDA RNL
        SHR A
        XORS RNH
        LDA #0
        SHR A
        XORS RNL
        LDA RNH         ; x = x XOR (x shifted right 9). (The carry is 0 here.)
        SHR A
        XORS RNL
        XORS RNH        ; x = x XOR (x shifted left 8)
RND3:   LDA RNL         ; T = x / 65536: x as a number without a sign, and 16 off its exponent
        STA TL
        LDA RNH
        STA TH
        CALL UNSGN
        CALL TODEC
        LDA TE
        SUB #16
        STA M+
        JMP EV_CL1
        PLACE
F_CHR:  ATCLOSE WAITN
        CALL TOINT
        CALL NEWSTR
        LDA TL
        CALL PUTY
; ---- a function has made a string at Y: it is the answer ----
STRDONE:
        CALL FINSTR
        JMP EVS_CL1
; ---- STR$: a space or a minus sign, and the digits ----
        PLACE
F_STR:  ATCLOSE WAITN
        CALL NEWSTR
        CALL NUMSTR
STR2:   LML BP
        LDA M+
        CALL PUTY
        INC BP
        SUB #BUFEND
        JNZ STR2
        JMP STRDONE
; ---- LEFT$, RIGHT$ and MID$ all end at SUBSTR: SC characters of the string at W, from
;      the one numbered SS, counting from 0 ----
        LOOSE
F_LR:   LDA ARGC        ; LEFT$ and RIGHT$ are one routine: OP still says which
        SUB #1
        JNZ E_SN        ; (two things in the brackets)
        CALL TOINT
        CALL FIRST      ; W = the string, and T is the count
        CALL CLAMP
        STA SC
        LDM SS          ; LEFT$ starts at the first character,
        STI #0
        LDA OP
        SUB #FNC+T_LEFT-T_LEN
        JZ  SUBSTR
        LDA SLEN        ;   and RIGHT$ as far from the end as it is long
        SUB SC
        STA SS
        JMP SUBSTR
        LOOSE
F_MID:  CALL TOINT
        LDA ARGC
        SUB #2
        JZ  MID1
        ADD #1
        JNZ E_SN        ; (two things in the brackets, or three)
        LDA TL          ; two: T is the place to start, which waits in SS and K,
        STA SS
        LDA TH
        STA K
        STC TL,#$FF,#$7F        ;   and T = how many: all there are
        JMP MID15
MID1:   LDA SP          ; three: T is how many, and the place to start is the second on the stack
        ADD #1
        CALL STKW
        LDA WL
        STA SS
        LDA WH
        STA K
MID15:  CALL FIRST      ; W = the string
        LDA K
        JN  E_FC
        OR  SS
        JZ  E_FC        ; places count from 1
        DEC SS          ; SS = where it starts, counting from 0
        LDA K
        JNZ MID2        ; past the end: nothing
        LDA SLEN
        SUB SS
        JC  MID2
        STA SLEN        ; SLEN = how many there are from there on
        CALL CLAMP,MID3
        LOOSE
MID2:   LDA #0
        STA SS
MID3:   STA SC
SUBSTR: LDA WL          ; X = the first character wanted. (One more, for the length in front)
        ADD SS
        STA XL
        LDA WH
        ADC #0
        STA XH
        INC XL
        JNZ SUBST1
        INC XH
SUBST1: CALL NEWSTR
        LDA SC
        STA N
        CALL APPSTR/APPN,STRDONE
; ---- STRING$(n, c): n characters with the code c ----
        LOOSE
F_STRG: LDA ARGC
        SUB #1
        JNZ E_SN        ; (two things in the brackets)
        LDA ATYP
        JNZ E_TM        ; (and the first is a number)
        CALL TOINT
        LDA SP          ; W = how many
        CALL STKW
        LDA WH
        JNZ E_FC        ; 0 to 255
        CALL NEWSTR
STRG1:  LDA WL
        JZ  STRDONE
        SUB #1
        STA WL
        LDA TL
        CALL PUTY,STRG1
; ---- INSTR(a$, b$) and INSTR(n, a$, b$): the first place in a$ where b$ stands, from the n-th character
;      on. 0 if there is none. T = b$, W = a$, SS = the place that is tried, counting from 1 ----
        LOOSE
F_INSTR:
        LDA VT
        JZ  E_TM
        STC SS,#1
        LDA ARGC
        SUB #1
        JZ  INS1        ; two things in the brackets
        SUB #1
        JNZ E_SN
        LDA ATYP
        JNZ E_TM        ; three: the first is a number, 1 to 255,
        LDA D
        STA ATYP        ;   and the second is what FIRST is to look at
        LDA SP
        CALL STKW
        LDA WH
        JNZ E_FC
        LDA WL
        JZ  E_FC
        STA SS
        INC SP
        CALL FIRST
        DEC SP
        JMP INS2
        LOOSE
INS1:   CALL FIRST
INS2:   LDA TL          ; YL and MT = b$'s address, for T goes along it
        STA YL
        LDA TH
        STA MT
        LDA TL+
        LMP
        LDA M+
        STA D           ; D = its length
INS3:   LDA SLEN        ; are there D characters from here on?
        SUB SS
        JC  INS9
        ADD #1
        SUB D
        JC  INS9
        LDA WL          ; X = the first of them. (One more, for the length in front, and SS counts from 1)
        ADD SS
        STA XL
        LDA WH
        ADC #0
        STA XH
        LDA YL
        STA TL
        LDA MT
        STA TH
        LDA D
        STA N
INS4:   LDA N
        JZ  INS8        ; they are all the same: here it is
        DEC N
        INC TL
        JNZ INS5
        INC TH
INS5:   CALL GETX
        LDA TL+
        LMP
        LDA M+
        XOR CH
        JZ  INS4
        INC SS
        JNZ INS3
INS9:   STC SS,#0       ; nowhere
INS8:   LDA SS
        JMP BYTE
; ---- W = the first thing in the brackets, a string, and SLEN = its length ----
        LOOSE
FIRST:  LDA ATYP
        JZ  E_TM        ; LEFT$, RIGHT$ and MID$ want a string first
        LML SP,#>VLO
        LDA M+
        STA WL
        LML SP,#>VHI
        LDA M+
        STA WH
        LDA WL+
        LMP
        LDA M+
        STA SLEN
        RET FIRST
; ---- A = T, but no less than 0 and no more than SLEN ----
        LOOSE
CLAMP:  LDA TH
        JN  CLAMP2
        JNZ CLAMP1
        LDA SLEN
        SUB TL
        JC  CLAMP1
        LDA TL
        RET CLAMP
        LOOSE
CLAMP1: LDA SLEN
        RET CLAMP
        LOOSE
CLAMP2: LDA #0
        RET CLAMP

; ---- the element of an array that T is the number of ----
        PLACE
O_ARR:  ATCLOSE WAITN
        STC ARGC,#0
        CALL ELEMENT    ; T = its address. Its four bytes go into W, and X and E straight into T's
O_ARR1: LDA NS
        SUB #WSLOT
        JNC O_WARR      ; (an element of a % array, or of a string array)
        LDA TL+
        LMP
        LDA M+
        STA WL
        LDA TL+
        LMP
        INM
        LDA M+
        STA WH
        LDA TL+
        LMP
        INM
        INM
        LDA M+
        STA TX
        LDA TL+
        LMP
        INM
        INM
        INM
        LDA M+
        STA TE
        LDA WL
        STA TL
        LDA WH
        STA TH
        JMP EV_CL2      ; (ELEMENT has taken the array off the stack)
        LOOSE
O_WARR: SUB #SSLOT-WSLOT
        JNC O_SARR
        LDA TL+         ; (its two bytes are in one page)
        LMP
        LDA M+
        STA WL
        LDA TL+
        LMP
        INM
        LDA M+
        STA TH
        LDA WL
        STA TL
        STC TX,#0,#0
        JMP EV_CL2

        LOOSE
O_SARR: LDA TL+         ; a string: T = its block. If it has none, its first byte is a 0, which is
        LMP             ;   what a string of no characters starts with: then T is right as it is
        INM
        LDA M+
        JZ  EVS_CL2
        STA N
        LDA TL+
        LMP
        LDA M+
        STA TL
        LDA N
        STA TH
        JMP EVS_CL2

; ---- PRINT ----
        PLACE
S_PRINT:
        LDM PF
        STI #0
PRINT1: LDA C
        JZ  PRINT9
        SUB #':'
        JZ  PRINT9
        SUB #1
        JZ  PRSEMI
        ADD #15
        JZ  PRCOMMA
        LDA C
        XOR #T_ELSE
        JZ  PRINT9
        LDM PF          ; something to print: a new line is owed after it
        STI #0
        LDA C
        SUB #T_TAB
        JZ  PRTAB
        SUB #1
        JZ  PRSPC
        CALL EVAL
        LDA VT
        JNZ PRSTR
        CALL NUMSTR     ; a number: its sign or a space, its digits,
        CALL PNUM/PNUM2
        CALL EMIT/OUTSP,PRINT1  ;   and a space after
        LOOSE
PRSTR:  CALL PRS,PRINT1
; ---- send the string T points at: its length is there, and its characters follow.
;      (INPUT sends its prompt with this too.) ----
PRS:    LDA TL
        STA XL
        LDA TH
        STA XH
PRSX:   CALL GETX       ; (CALL PRS/PRSX: the string X points at. LIST uses it)
        STA N
PRS1:   LDA N
        JZ  PRS2
        DEC N
        LDA XL+         ; (GETX, written out)
        LMP
        LDA M+
        STA CH
        INC XL
        JNZ PRS15
        INC XH
PRS15:  LDA CH
        CALL EMIT,PRS1
        LOOSE
PRS2:   RET PRS
        LOOSE
PRSPC:  LDA #1
PRTAB:  STA D2          ; D2 = 0 for TAB(, 1 for SPC(
        CALL ADV
        CALL EVALP
        LDA TL          ; SPC: that many spaces
        STA N
        LDA D2
        JNZ PRSP1
        LDA TL          ; TAB: as many as bring the cursor to that column, counting from 1
        JZ  PRINT1
        SUB #1
        SUB COL
        JC  PRINT1      ; (it is there already, or past it)
        STA N
PRSP1:  LDA N
        JZ  PRINT1
        SUB #1
        STA M+
        CALL EMIT/OUTSP,PRSP1
        LOOSE
PRCOMMA:
        CALL EMIT/OUTSP ; a space, and more until the column is a multiple of 14
        LDA COL
PRCOM2: SUB #14
        JNC PRCOM2
        ADD #14
        JNZ PRCOMMA
PRSEMI: LDM PF          ; no new line is owed after a ; or a , (which ends here too)
        STI #1
        CALL ADV,PRINT1
        LOOSE
PRINT9: LDA PF
        JNZ ENDST
PRINT8: CALL CRLF,ENDST

; ---- A = CH = the byte X points at, and X moves on ----
        LOOSE
GETX:   LDA XL+
        LMP
        LDA M+
        STA CH
        INC XL
        JNZ GETX1
        INC XH
GETX1:  LDA CH
        RET GETX

; ---- INPUT ----
; LINE INPUT is INPUT with two differences: nothing is printed after the prompt, and a
; string takes the whole line as it is. LNM says which: it is the message to print after
; the prompt, "? " or nothing at all.
        PLACE
S_LINE: LDA #T_INPUT
        CALL EXPECT
        LDA #<M_Q+3     ; (the 0 that ends "?? ": a message with nothing in it)
        JMP INPL
        PLACE
S_INPUT:
        LDA #<M_Q+1     ; "? "
INPL:   STA LNM
        LDM RDM
        STI #0
        LDA C
        SUB #'"'
        JNZ INP1
        CALL EVAL       ; the prompt: EVAL makes T point at it,
        LDA VT
        JZ  E_TM
        CALL PRS        ;   and it is printed as PRINT prints a string.
        LDA C           ; A ; or a , must follow it
        SUB #';'
        JZ  INP02
        ADD #15
        JNZ E_SN
INP02:  CALL ADV
INP1:   LDA LNM         ; "? ", or nothing
INP2:   CALL PSTR
        CALL RDLINE
        JNZ INPBRK      ; Ctrl-C
        LDM SI
        STI #0
INP3:   CALL GETVAR
        LDA VK
        AND #1
        JNZ INPS
        CALL PARSEN     ; a number,
        JNZ REDO
        LML SI,#>LBUF
        LDA M+
        JZ  INP9        ; then the end of what was typed,
        SUB #','
        JNZ REDO        ; or a comma
INP9:   CALL STOREV
INP95:  LDA C
        SUB #','
        JNZ INPX        ; no more names
        CALL ADV
INPN:   LML SI,#>LBUF
        LDA M+
        JZ  INP10       ; what was typed has run out: ask for more
        INC SI          ; step over the comma
        JMP INP3
        LOOSE
INP10:  LDA RDM
        JNZ RDNEXT      ; (READ: on to the next DATA line)
        LDA #<M_Q       ; "?? ", and another line is read as the first was
        JMP INP2
; ---- a string is asked for: up to a comma, or all that is inside quotes ----
        LOOSE
INPS:   STC TSK,#TMPPG  ; it is made as an expression's strings are, and then stored
        CALL NEWSTR
        LDA LNM
        XOR #<M_Q+3
        JNZ INPS1
        LDM SGN         ; LINE INPUT: everything is taken. (SGN's top bit says so below.)
        STI #$80
        JMP INPS3
        LOOSE
INPS1:  CALL SKIPSP     ; spaces in front are dropped
        SUB #2
        STA SGN         ; SGN = 0 if it starts with a quote
        JNZ INPS3
INPS25: INC SI
INPS3:  LML SI,#>LBUF
        LDA M+
        JZ  INPS6       ; the end of what was typed
        STA K
        LDA SGN
        JZ  INPS4
        JN  INPS5       ; (LINE INPUT: a comma is a character like any other)
        LDA K
        SUB #','
        JZ  INPS6       ; not in quotes: a comma ends it
        JMP INPS5
        LOOSE
INPS4:  LDA K
        SUB #'"'
        JNZ INPS5
        LDM SGN         ; the closing quote: what follows, up to a comma, is dropped
        STI #2
        JMP INPS25
        LOOSE
INPS5:  LDA SGN
        SUB #2
        JZ  INPS25
        LDA K
        CALL PUTY,INPS25
        LOOSE
INPS6:  CALL FINSTR
        CALL STORES,INP95
        LOOSE
INPX:   LDA RDM         ; READ remembers how far along the DATA line it has got
        JZ  ENDST
        LDA SI
        STA DSI
        JMP ENDST
        LOOSE
REDO:   LDA RDM
        JNZ E_SN        ; (READ: a DATA value that is not a number)
        LDA #<M_REDO    ; not a number: say so, and start the statement again
        CALL PSTR
        CALL TOST,RESUME
        LOOSE
INPBRK: LDM CNTH        ; Ctrl-C at an INPUT: no CONT after it
        STI #0
        JMP BREAK1

; ---- READ. A DATA statement's text is copied to LBUF, and INPUT's code takes the values from
;      it as if they had been typed. DL is the DATA statement's word, and DSI how far along its
;      text we are. A DATA may stand anywhere in a line, and its text runs to a colon or the line's end ----
        PLACE
S_READ: LDM RDM
        STI #1
        LDA DLH
        JNZ READ1       ; carry on in the DATA we were in
        LDM XL          ; no DATA yet: look for one from the start of the program
        STI #<PROG
        STI #>PROG
        CALL NXTOK/NXLINE,RDF1
        LOOSE
RDNEXT: LDA DLL         ; X = the DATA's word: step over its text, and look on from there
        STA XL
        LDA DLH
        STA XH
        CALL NXTOK/NXDATA
RDF1:   JZ  E_OD        ; the end of the program: no more DATA
        SUB #T_DATA
        JZ  RDF2
        CALL NXTOK,RDF1
        LOOSE
RDF2:   LDA XL          ; a DATA: DL = its word, the byte before X
        SUB #1
        STA DLL
        LDA XH
        SBB #0
        STA DLH
        LDM DSI
        STI #0
; LBUF may have been used since the last READ, so the DATA's text is copied into it every time:
; from the word DATA on, which stands where a comma would, in front of the first value.
READ1:  LDA DLL
        STA XL
        LDA DLH
        STA XH
        LDM YL
        STI #<LBUF
        LDM YH
        STI #>LBUF
READ2:  CALL GETX
        JZ  READ4
        SUB #':'
        JZ  READ4       ; the end of the text
        ADD #':'-COLONQ
        JNZ READ3
        STC CH,#':'     ; a colon in quotes
READ3:  LDA CH
        CALL PUTY/PUTY1,READ2
        LOOSE
READ4:  CALL PUTY/PUTY1 ; (A is 0: LBUF's text ends with one)
        LDA DSI
        STA SI
        JMP INPN        ; step over the comma, or DATA, and read. At the end: the next DATA
        PLACE
S_RESTORE:
        LDM DLH
        STI #0
        JMP ENDST

; ---- ON n GOTO a,b,c  and  ON n GOSUB a,b,c ----
        PLACE
S_ON:   CALL EVALI
        LDA TH
        JZ  ON0
        LDM TL          ; (more than 255, or less than 0: no such line)
        STI #0
ON0:    LDA TL
        STA K           ; K counts down to the one that is wanted
        LDM SGN         ; SGN = 1 once it has been found
        STI #0
        LDA C
        STA D2          ; GOTO, or GOSUB, whose token is the next
        SUB #T_GO_TO
        SUB #3
        JNC E_SN
ON1:    CALL ADV
        SUB #NUMTOK
        JNZ E_SN
        CALL GETCON     ; W = a line number
        DEC K
        JNZ ON2
        LDA WL          ; the one that is wanted: T = it. The rest of the list is still
        STA TL          ;   stepped over, so that a GOSUB comes back to the end of it
        LDA WH
        STA TH
        LDM SGN
        STI #1
ON2:    LDA C
        SUB #','
        JZ  ON1
        LDA SGN
        JZ  ENDST       ; there was no such line: carry on with the next statement
        LDA D2
        SUB #T_GOSUB
        JC  GOTO2
        JMP GOSUB2

; ---- CLS and LOCATE ----
        PLACE
S_CLS:  LDA #<M_CLS
        CALL PSTR
        LDM COL
        STI #0
        JMP ENDST
        PLACE
S_LOCATE:
        CALL EVALI
        LDA #<M_ESC     ; ESC [ row ; column H
        CALL PSTR
        CALL PNUM/PNUMT
        LDA #';'
        CALL EMIT
        CALL XEVAL/XCOMMA
        CALL PNUM/PNUMT
        LDA #'H'
        CALL EMIT
        LDA TL          ; the cursor is at that column now
        SUB #1
        STA COL
        JMP ENDST

; ---- POKE address, value ----
        PLACE
S_POKE: CALL EVALN
        CALL TOADR
        LDA TL
        STA VPL
        LDA TH
        STA VPH
        CALL XEVAL/XCOMMA
        LDA VPH         ; Page $FE has the UART in it, and a store to that must not move MAR on, as
        XOR #$FE        ;   STA M+ does. STA (VPL) stores where VPL points in that page, and MAR
        JNZ POKE1       ;   stays. (FORMAT.BAS works the card's pins this way)
        LDA TL
        STA (VPL)
        JMP ENDST
        LOOSE
POKE1:  LDA VPH         ; (through a pointer: see COPY)
        LML VPL,#>SCR
        STA M+
        LDA TL
        LML VPL,#>SCR
        LMH M+
        STA M+
        JMP ENDST

; ---- PAUSE n: wait n thousandths of a second. At 7.3728 MHz there are 7,373 steps in one.
;      PAUSE1 to PAUSE1 is that many steps: the two counts were set by measuring. (The = keeps
;      its jumps long, and so the time the same wherever the assembler puts this) ----
        PLACE
S_PAUSE:
        CALL EVALN
        CALL TOADR      ; (0 to 65535)
PAUSE1: LDA TL
        OR  TH
        JZ  ENDST=
        LDA #-1
        ADDS TL
        LDA #-1
        ADCS TH
        CALL POLL       ; Ctrl-C stops it
        LDM D
        STI #78
PAUSE2: LDA #17
PAUSE3: SUB #1
        JNZ PAUSE3=
        DEC D
        JNZ PAUSE2=
        JMP PAUSE1=

; ---- RANDOMIZE n, or RANDOMIZE: from how long the machine has waited for keys ----
        PLACE
S_RANDOM:
        LDA WCL
        STA TL
        LDM TH
        STI #0
        LDA C
        JZ  RANDOM1
        SUB #':'
        JZ  RANDOM1
        CALL EVALN
        CALL TOADR
RANDOM1:
        CALL SEED,ENDST
; ---- RND's number = T's two bytes. But it must not be 0: from 0, RND would give 0 for ever ----
        LOOSE
SEED:   LDA TL
        STA RNL
        LDA TH
        STA RNH
        OR  RNL
        JNZ SEED9
        LDM RNL
        STI #1
SEED9:  RET SEED

; ---- LIST ----
        PLACE
S_LIST: LDM XL          ; from the first line,
        STI #<PROG
        STI #>PROG
        LDM TL          ;   to the last there can be. (T = the last line to show)
        STI #$FF
        STI #$FF
        LDA C
        SUB #NUMTOK
        JNZ LISTA
        CALL GETCON     ; LIST 100: from that line, and only it
        LDA WL
        STA TL
        LDA WH
        STA TH
        CALL FINDLN
LISTA:  LDA C
        SUB #'-'
        JNZ LIST1
        LDM TL          ; LIST 100- : to the end,
        STI #$FF
        STI #$FF
        CALL ADV
        SUB #NUMTOK
        JNZ LIST1
        CALL GETCON     ; LIST 100-200: or to that line
        LDA WL
        STA TL
        LDA WH
        STA TH
LIST1:  CALL POLL       ; Ctrl-C stops it
        CALL GETX       ; the line's length
        JZ  LISTX       ; the end of the program
        CALL GETX       ; its number
        STA WL
        CALL GETX
        STA WH
        LDA TL
        SUB WL
        LDA TH
        SBB WH
        JC  LISTX       ; past the last line asked for
        CALL PNUM
        LDM PSPC        ; and a space, which the first thing printed brings
        STI #1
        LDM LAST
        STI #' '
        LDM MISS
        STI #0
LIST2:  CALL GETX
        JZ  LIST9       ; the end of the line
        LDA MISS
        JNZ LISTRAW
        LDA CH
        JN  LISTKW      ; a keyword
        SUB #NUMTOK
        JZ  LISTNUM
        SUB #FLTTOK-NUMTOK
        JZ  LISTFLT
        SUB #'"'-FLTTOK
        JZ  LISTSTR
LISTCH: CALL LOUT,LIST2 ; any other character, as it is
        LOOSE
LISTRAW:
        SUB #1
        JZ  LISTCH      ; REM: all of the line
        LDA CH          ; DATA: as far as a colon that is not in quotes
        SUB #':'
        JNZ LISTR1
        STA MISS
LISTR1: ADD #':'-COLONQ
        JNZ LISTCH
        STC CH,#':'     ; (and this was one in quotes)
        JMP LISTCH
        LOOSE
LISTFLT:
        LDA PSPC        ; a decimal number: its text, as it was typed. The space owed comes first
        JZ  LISTF1
        LDM PSPC
        STI #0
        CALL EMIT/OUTSP
LISTF1: LDA #4          ; step over its four bytes
        ADDS XL
        JNC LISTF2
        INC XH
LISTF2: CALL PRS/PRSX   ; (X is at its length now)
        LDM LAST
        STI #'0'
        JMP LIST2
        LOOSE
LISTNUM:
        LDA PSPC        ; a number. The space that is owed comes first
        JZ  LISTN1
        LDM PSPC
        STI #0
        CALL EMIT/OUTSP
LISTN1: CALL GETX
        STA WL
        CALL GETX
        STA WH
        CALL PNUM
        LDM LAST
        STI #'0'
        JMP LIST2
        LOOSE
LISTSTR:
        CALL LOUT       ; a string: the quote,
        CALL PRS/PRSX   ;   its characters (X is at its length now),
        LDM CH          ;   and a quote to close it
        STI #'"'
        CALL LOUT,LIST2
        LOOSE
LISTKW: STA K
        SUB #T_LE
        JNC LISTK1      ; not a word: no spaces
        LDA PSPC
        JNZ LISTK1
        LDA LAST        ; a word has a space before it, unless it is first on the line
        SUB #' '        ;   or comes after a space or a colon
        JZ  LISTK1
        SUB #26
        JZ  LISTK1
        LDM PSPC
        STI #1
LISTK1: STC KPL,#0,#0    ; find the word: it is K - $80 words into the table
        LDA K
        SUB #$80
        STA N
LISTK2: LDA N
        JZ  LISTK4
        SUB #1
        STA M+
LISTK3: CALL GETK       ; (a word's last character has its top bit set)
        JNN LISTK3
        JMP LISTK2
        LOOSE
LISTK4: CALL GETK
        AND #$7F
        STA CH
        CALL LOUT
        LDA D
        JNN LISTK4
        LDA K
        SUB #T_LE
        JNC LIST2
        LDM PSPC        ; and a word has a space after it
        STI #1
        LDA K
        SUB #T_REM      ; (REM or DATA)
        SUB #2
        JNC LIST2
        ADD #3          ; (1 for REM, 2 for DATA)
        STA MISS
        JMP LIST2
        LOOSE
LIST9:  CALL CRLF,LIST1

; ---- LIST's way of sending CH: the space that is owed goes first, unless CH is a colon ----
        LOOSE
LOUT:   LDA CH
        STA LAST
        LDA PSPC
        JZ  LOUT1
        LDM PSPC
        STI #0
        LDA LAST
        SUB #':'
        JZ  LOUT1
        CALL EMIT/OUTSP
LOUT1:  LDA LAST        ; (EMIT keeps what it sends in CH, so the space is there now)
        CALL EMIT
        RET LOUT

; ---- look at the keyboard. Ctrl-C stops the program. Any other key is kept in KBUF ----
        LOOSE
POLL:   LDA LSR
        AND #$01
        JZ  POLL9=      ; (long, for PAUSE to take the same time wherever this lies)
        LDA RBR
        SUB #3
        JZ  BREAK
        ADD #3
        STA D
        LDA KTAIL       ; with 255 keys waiting there is no room: this one is dropped
        ADD #1
        XOR KHEAD
        JZ  POLL9
        LDA D
        LML KTAIL,#>KBUF
        STA M+
        INC KTAIL
POLL9:  RET POLL

; ============================================================
;  Errors, and Ctrl-C
; ============================================================
        PLACE           ; (three of them are jumped to by DISP as well)
E_SN:   LDM E1          ; each of these puts its two letters into the message. (Some with the same second letter share the STI
                        ;   that puts it there: E2_C, E2_D, E2_F, E2_M, E2_N and E2_S. MAR stays where it was, through the jump)
        STI #'S'
E2_N:   STI #'N'
        JMP ERROR
        LOOSE
E_UL:   LDM E1
        STI #'U'
        STI #'L'
        JMP ERROR
E_DZ:   LDM E1
        STI #'/'
        STI #'0'
        JMP ERROR
E_OV:   LDM E1          ; a number too big: more than 1.7E38
        STI #'O'
        STI #'V'
        JMP ERROR
        PLACE
E_NF:   LDM E1
        STI #'N'
        STI #'F'
        JMP ERROR
        LOOSE
E_RG:   LDM E1
        STI #'R'
        STI #'G'
        JMP ERROR
        LOOSE
E_ID:   LDM E1          ; DEF in a typed line
        STI #'I'
        JMP E2_D
        LOOSE
E_UF:   LDM E1          ; a DEF FN function that has not been defined
        STI #'U'
        JMP E2_F
        LOOSE
E_FC:   LDM E1
        STI #'F'
        JMP E2_C
        LOOSE
E_BS:   LDM E1
        STI #'B'
E2_S:   STI #'S'
        JMP ERROR
        LOOSE
E_DD:   LDM E1
        STI #'D'
        JMP E2_D
        LOOSE
E_CN:   LDM E1
        STI #'C'
        JMP E2_N
        LOOSE
E_OD:   LDM E1
        STI #'O'
E2_D:   STI #'D'
        JMP ERROR
        PLACE
E_TM:   LDM E1
        STI #'T'
        JMP E2_M
        LOOSE
E_LS:   LDM E1
        STI #'L'
        JMP E2_S
        LOOSE
E_OM:   LDM E1
        STI #'O'
E2_M:   STI #'M'
ERROR:  LDM CNTH        ; there is no CONT after an error
        STI #0
        LDM BPH         ; and a file that was being loaded is let go
        STI #0
        LDA #<M_ERR
        JMP MSGOUT
; ---- Ctrl-C: CONT will run this statement again ----
        LOOSE
BREAK:  CALL TOST,S_STOP
; ---- TP = where this statement starts. STL has the low half, and that is less than 256 below TP ----
        LOOSE
TOST:   LDA TPL
        SUB STL
        LDA TPH
        SBB #0
        STA TPH
        LDA STL
        STA TPL
        RET TOST
; ---- STOP: CONT will carry on after it ----
        PLACE
S_STOP: LDA TPH
        SUB #>TBUF
        JZ  BREAK1      ; (a line typed to run at once cannot be carried on)
        LDA TPL
        STA CNTL
        LDA TPH
        STA CNTH
        LDA CURL
        STA CNCL
BREAK1: LDA #<M_BREAK
        JMP MSGOUT
; ---- OK, and wait for a line. It is one more message: no line of the program is running ----
        PLACE
READY:  LDM TPH
        STI #>TBUF
        LDA #<M_OK
MSGOUT: LDM SDEV        ; (characters go to the screen again, if SAVE was stopped)
        STI #0
        STA D2          ; print the message at A, and the line number if a line of the
        LDA COL         ;   program was running. First a new line, if the cursor is not
        JZ  MO1         ;   at the left edge
        CALL CRLF
MO1:    LDA D2
        CALL PSTR
        LDA D2
        XOR #<M_OK
        JZ  GETLN       ; (OK has its own line end, and nothing follows it)
        LDA TPH
        SUB #>TBUF
        JZ  MO2
        LDA #<M_IN
        CALL PSTR
        CALL PLINE
MO2:    CALL CRLF,READY
; ---- print the number of the line being run ----
        LOOSE
PLINE:  CALL CURX
        CALL XWORD
        CALL PNUM
        RET PLINE
; ---- W = the two bytes after the one X points at: a line's number ----
        LOOSE
XWORD:  LDA XL+
        LMP
        INM
        LDA M+
        STA WL
        LDA XL+
        LMP
        INM
        INM
        LDA M+
        STA WH
        RET XWORD
; ---- TRON and TROFF. With TRON, NL3 prints [ its number ] as each line of the program starts ----
        PLACE
S_TRON: LDM TRF
        STI #1
        JMP ENDST
        PLACE
S_TROFF:
        LDM TRF
        STI #0
        JMP ENDST

; ============================================================
;  The card: SAVE, LOAD, FILES and KILL. sd.asm has the card itself, and
;  docs/sd-card.md says how files lie on it.
;
;  A file is the program as LIST prints it. SAVE runs LIST with EMIT sending each
;  character to the card, and LOAD has GETKEY take each character from the card, so
;  that the lines are stored as if they were typed.
; ============================================================
; ---- KILL "NAME": the entry's first byte becomes 0, and the entry is free
        PLACE
S_KILL: CALL NAMEIN
        JNZ E_FF
        LML DOFF,#>SDBUF
        JMP SAVE3       ;   (which stores a 0 and writes the sector)

; ---- FILES: the names of the files in BASIC's folder, five on a line
        PLACE
S_FILES:
        CALL SDMNT
FILES1: LML DOFF,#>SDBUF
        LDA M+
        JZ  FILES3      ; an entry that starts with a 0 is free
        LDA DOFF        ; its name is the text at the entry's start
        STA N
FILES2: LML N,#>SDBUF
        LDA M+
        JZ  FILES25
        CALL EMIT
        INC N
        JMP FILES2
        LOOSE
FILES25:
        LDA COL         ; was that the fifth of the line, which starts at column 64?
        SUB #64
        JNC FILES27
FILES26:
        CALL EMIT/OUTSP ; no: spaces, until the column is a multiple of 16
        LDA COL
        AND #15
        JNZ FILES26
        JMP FILES3
        LOOSE
FILES27:
        CALL CRLF
FILES3: CALL SDNXT
        JNZ FILES1
        LDA COL         ; the last line is not full: end it
        JNZ PRINT8
        JMP ENDST

; ---- LOAD "NAME": NEW, and then the keys come from the file until its 0 (GETSD)
        PLACE
S_LOAD: CALL NAMEIN
        JNZ E_FF
        LDA SLOT        ; a file's sector: the entry's number, and then which of its own
        LDM C3
        STA M+          ; (and MAR goes on to C4)
        STI #$FF        ; (the first to be fetched is the one after this: 0)
        LDM BPH
        STI #>SDBUF+512   ; (nothing of a sector is left to take)
        JMP S_NEW
; ---- GETKEY comes here while a file is loaded. A = BPH
        LOOSE
GETSD:  XOR #>SDBUF+512
        JNZ GETSD1
        INC C4          ; the sector is used up: the next one
        LDA #0
        CALL SDIO
        LDM BPL
        STI #<SDBUF
        STI #>SDBUF
GETSD1: LDA BPH
        LML BPL
        LMH A
        LDA M+
        STA D
        INC BPL
        JNZ GETSD2
        INC BPH
GETSD2:
        LDA D
        JNZ GETK2
        LDM BPH         ; the 0 that ends the file: the keyboard again, and OK
        STI #0
        JMP READY

; ---- SAVE "NAME": to the file of that name, or to the first entry that is free
        PLACE
S_SAVE: CALL NAMEIN
        JZ  SAVE1
        CALL SDMNT/SDDIR
        LDM SDNB
        STI #13
        CALL SDFND
        JNZ E_DF
SAVE1:  LDA SLOT
        LDM C3
        STA M+
        STI #0          ; (C4)
        LDM YL          ; Y = where the next character goes in SDBUF
        STI #<SDBUF
        LDM YH
        STI #>SDBUF
        LDM SDEV
        STI #1
        JMP S_LIST      ; the listing goes to the card (EMITSD), and comes back to LISTX
; ---- EMIT comes here with each character of the listing, in CH. (Through a pointer: see
;      COPY. PUTY would do it, but it uses D, which LIST has a use for across this.)
        LOOSE
EMITSD: LDA YH
        LML YL,#>SCR
        STA M+
        LDA CH
        LML YL,#>SCR
        LMH M+
        STA M+
        INC YL
        JNZ EMIT2
        INC YH
        XOR #>SDBUF+512
        JNZ EMIT2
        LDA #7          ; the sector is full: it is written, and the next one started
        CALL SDIO
        INC C4
        LDM YL
        STI #<SDBUF
        LDM YH
        STI #>SDBUF
        JMP EMIT2
; ---- LIST ends here. If it was for SAVE, the last sector is written, and the entry
        LOOSE
LISTX:  LDA SDEV
        JZ  ENDST
        LDA YL          ; The file's length: 512 for each sector that is full, and how far
        STA LNL         ;   Y is into this one
        LDA C4
        ADD A
        ADD YH
        SUB #>SDBUF
        STA LNH
        LDA #0          ; a 0 after the text, which is not counted. (If it fills the
        CALL EMIT       ;   sector, one sector more is written than there need be)
        LDA #7
        CALL SDIO
        LDM SDEV
        STI #0
        CALL SDDIO/SDDRD        ; the entry's sector again: SDBUF has held the file since
        LDM XL
        STI #1
        STI #>LBUF
        LDA DOFF        ; the name goes at the entry's start, with its 0,
        STA YL
        LDM YH
        STI #>SDBUF
SAVE2:  CALL GETX
        CALL PUTY/PUTY1
        LDA CH
        JNZ SAVE2
        LDA DOFF        ;   and the length in its last three bytes, of which the third
        ADD #13         ;   is always 0: only a story of Zork's is longer
        STA YL
        LDA LNL
        LML YL,#>SDBUF
        STA M+
        INC YL
        LDA LNH
        LML YL,#>SDBUF
        STA M+
SAVE3:  STI #0
        LDA #7
        CALL SDDIO,ENDST

        MACRO SDGET     ; what the card's routines ask of this ROM. The next byte to write
        LDA YH          ;   is the one at Y,
        LML YL
        LMH A
        LDA M+
        JMP \1
        ENDM
        MACRO SDPUT     ;   a byte that was read goes to where Y points (through a
        LDA YH          ;   pointer: see COPY),
        LML YL,#>SCR
        STA M+
        LDA SDT
        LML YL,#>SCR
        LMH M+
        STA M+
        ENDM
        MACRO SDSTEP    ;   then Y moves on,
        LDA #1
        ADDS YL
        LDA #0
        ADCS YH
        ENDM
        MACRO SDPTR     ;   and every sector goes by way of SDBUF
        LDM YL
        STI #<SDBUF
        LDM YH
        STI #>SDBUF
        ENDM
        MACRO SDDPTR
        ENDM
        INCLUDE ../../shared/folders.asm
        MACRO SDFOLDER
        STI #F_BAS
        ENDM
        INCLUDE ../../shared/sd.asm
        INCLUDE fbseq.asm       ; (the ops of fbmath.asm's formulas: they are places)

; ---- what the card's routines find wrong
        LOOSE
SDNC:   LDM E1          ; no card
        STI #'N'
        JMP E2_C
        LOOSE
SDOLD:  LDM E1          ; an old card, which counts in bytes
        STI #'O'
        JMP E2_C
        LOOSE
SDFAIL: LDM E1          ; the card answered wrongly, or stopped answering
        STI #'I'
        STI #'O'
        JMP ERROR
        LOOSE
E_FF:   LDM E1          ; no such file
        STI #'F'
E2_F:   STI #'F'
        JMP ERROR
        LOOSE
E_DF:   LDM E1          ; the card's directory is full
        STI #'D'
        JMP E2_F
        LOOSE
SDNOT:  LDM E1          ; the card is not ours: its first two bytes are not our mark. It is not
        STI #'U'        ;   written to, and nothing here can format it: FORMAT.BAS does that
E2_C:   STI #'C'
        JMP ERROR

; ---- The string that follows is a file's name. It is put in LBUF, from its second byte,
;      with a 0 after it. One with no dot gets .BAS, and it is cut to 12 characters. Then
;      the card is started and the file looked for: A = 0 if it is there
        LOOSE
NAMEIN: CALL EVAL
        LDA VT
        JZ  E_TM
        LDM YL
        STI #1
        LDM YH
        STI #>LBUF
        CALL APPSTR/APPT
        LML YL,#>LBUF   ; a 0 behind it
        STI #0
        LDM XL
        STI #1
        STI #>LBUF
NAMEIN1:
        CALL GETX
        JZ  NAMEIN2
        XOR #'.'
        JNZ NAMEIN1
        JMP NAMEIN3
        LOOSE
NAMEIN2:
        LDA XL          ; (X is one past the name's 0)
        SUB #1
        LML A,#>LBUF
        TEXT ".BAS\0"
NAMEIN3:
        LML #13,#>LBUF  ; 12 characters, and no more
        STI #0
        CALL SDMNT
        LDM SDNB
        STI #1
        CALL SDFND
        RET NAMEIN

; ============================================================
;  Power on
; ============================================================
        LOOSE
START:  LDA #$83        ; UART: 115,200 baud, 8 bits, no parity. (Always store to the
        STA LCR         ;   UART by naming its cell, never with STI or STA M+.)
        STA FCR         ; $83 is right here too: FIFOs on, and flow control at 8 characters
        LDA #4          ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        LDA #$03        ; 8 bits, no parity, and the speed switch off
        STA LCR
        LDA #$22        ; flow control on: the UART works RTS and minds CTS by itself. With 8
        STA MCR         ;   characters waiting it tells the terminal to stop

; ROM cannot be read as data, so the messages and the keywords are stored into RAM here.
        AT   MSG
M_OK    = HERE
        TEXT "OK"
M_CRLF  = HERE
        STI  #13
        STI  #10
        STI  #0
M_ERR   = HERE          ; an error puts its two letters in place of XX
E1      = M_ERR+1-$FE00 ; (a cell is named by its low byte)
        TEXT "?XX ERROR"
        STI  #0
M_IN    = HERE
        TEXT " IN "
        STI  #0
M_BREAK = HERE
        TEXT "BREAK"
        STI  #0
M_BS    = HERE
        STI  #8
        STI  #' '
        STI  #8
        STI  #0
M_Q     = HERE          ; "?? " and, from its second character, "? "
        TEXT "?? "
        STI  #0
M_REDO  = HERE
        TEXT "?REDO"
        STI  #13
        STI  #10
        STI  #0
M_CLS   = HERE          ; clear the screen, and the cursor to the top left
        STI  #27
        TEXT "[2J"
M_CSI   = HERE          ; (and "ESC [" by itself would end here, but LOCATE has its own)
        STI  #27
        TEXT "[H"
        STI  #0
M_ESC   = HERE
        STI  #27
        TEXT "["
        STI  #0

; The keywords, in the order of their tokens. The statements come first, in the order of
; the table STAB. Then the other words, then the ones LIST puts no spaces round.
        AT   KWTAB
        WORD "PRINT"
        WORD "LET"
        WORD "GO TO", GO_TO     ; (these three stay together: see ON. Listings of the 1970s have GO TO as
        WORD "GOTO"     ;   often as GOTO)
        WORD "GOSUB"
        WORD "IF"
        WORD "INPUT"
        WORD "END"
        WORD "REM"      ; (REM, DATA and ELSE stay together, in this order: plain text comes after
        WORD "DATA"     ;   the first two, and IF looks for all three)
        WORD "ELSE"
        WORD "RUN"
        WORD "LIST"
        WORD "NEW"
        WORD "CLEAR"
        WORD "RETURN"
        WORD "FOR"
        WORD "NEXT"
        WORD "DIM"
        WORD "STOP"
        WORD "CONT"
        WORD "READ"
        WORD "RESTORE"
        WORD "ON"
        WORD "CLS"
        WORD "LOCATE"
        WORD "POKE"
        WORD "PAUSE"
        WORD "RANDOMIZE"
        WORD "LINE"     ; (LINE INPUT)
        WORD "TRON"
        WORD "TROFF"
        WORD "SAVE"
        WORD "LOAD"
        WORD "FILES"
        WORD "KILL"
        WORD "DEF"
        WORD "WHILE"    ; (these two stay together: see WHILE)
        WORD "WEND"
NSTMT   = 39            ; how many of them are statements
        WORD "THEN"
        WORD "TO"
        WORD "STEP"
        WORD "AND"      ; (these eight stay together, in this order: see OPTAB)
        WORD "OR"
        WORD "NOT"
        WORD "MOD"
        WORD "XOR"
        WORD "<=", LE   ; from here on LIST puts no spaces
        WORD ">=", GE
        WORD "<>", NE
        WORD "FN"       ; (no spaces round it: DEF FNA(X))
        WORD "INKEY$"
        WORD "TAB("     ; (these two are only for PRINT)
        WORD "SPC("
        WORD "LEN"      ; and from here on they are functions, in the order of OPJN.
        WORD "ASC"      ; These three take a string,
        WORD "VAL"
        WORD "ABS"      ;   and the rest end with a number
        WORD "SGN"
        WORD "RND"
        WORD "PEEK"
        WORD "FRE"
        WORD "SQR"
        WORD "CHR$"
        WORD "STR$"
        WORD "LEFT$"
        WORD "RIGHT$"
        WORD "MID$"
        WORD "STRING$"
        WORD "INSTR"
        WORD "INT"      ; (from INT to EXP fbmath.asm does them all: see F_MATH)
        WORD "SIN"
        WORD "COS"
        WORD "TAN"
        WORD "ATN"
        WORD "LOG"
        WORD "EXP"
        STI  #0

; ---- the tables ----
; OPTAB tells three things about the character or token that comes after a value.
;   $80 up: its operator code, as it is read. Nearly everything is END.
;   Below that it can only go on with a name. A letter or a digit is the page that the names with that
;     second character have. A $ is 1 and an open bracket is 2.
;   Where no name has just been, those are below the code of everything that waits, as END is, and so
;     they end the expression just as END does.
        LML #0,#>OPTAB
        LDA #0          ; (256 times)
RS1:    STI #END
        SUB #1
        JNZ RS1
RS2:    STI #@E_SN      ; the four other tables follow OPTAB. OPND and STAB: a syntax error, but
        STI #@E_SN      ;   for what is stored next
        SUB #1
        JNZ RS2
RS3:    STI #@E_TM      ; OPJN and OPJS: the wrong kind of value, but for what is stored after that
        STI #@E_TM
        SUB #1
        JNZ RS3
        LML #'$',#>OPTAB
        STI #1
        STI #3          ; % (the next character)
        LML #'!'
        STI #0
        LML #'('
        STI #2
        STI #CLOSE
        STI #MULI       ; *
        STI #ADDI       ; +
        STI #COMMA
        STI #ADDI+1     ; -
        STI #END
        STI #MULI+1     ; /
        STI #0          ; (a row that ends in a 0 is one instruction, a byte for each. What is stored
                        ;   next goes over it, or nobody looks there)
        LML #'0'
        LDA #VARPG+1    ; 0 to 9
RS4:    STA M+
        ADD #1
        XOR #VARPG+11
        JZ  RS5
        XOR #VARPG+11
        JMP RS4
        LOOSE
RS5:    LML #'<'
        STI #RELI+1     ; <
        STI #RELI+2     ; =
        STI #RELI+4     ; >
        LML #'A'
        LDA #VARPG+11   ; A to Z
RS6:    STA M+
        ADD #1
        XOR #VARPG+37
        JZ  RS7
        XOR #VARPG+37
        JMP RS6
        LOOSE
RS7:    LML #'^'
        STI #POWI
        LML #T_AND      ; (these eight tokens follow one another)
        STI #ANDI
        STI #ORI
        STI #END        ; (NOT)
        STI #MODI
        STI #XORI
        STI #RELI+3     ; <=
        STI #RELI+6     ; >=
        STI #RELI+5     ; <>

        LML #NUMTOK,#>OPND
        STI #@EV_NUM
        LML #FLTTOK
        STI #@EV_FLT
        LML #'"'
        STI #@EV_STR
        LML #'('
        STI #@EV_PAR
        LML #'+'
        STI #@EV_PLUS
        LML #'-'
        STI #@EV_NEG
        LML #'A'
        LDA #26
RS8:    STI #@EV_VAR
        SUB #1
        JNZ RS8
        LML #T_NOT
        STI #@EV_NOT
        LML #T_INKEY
        STI #@EV_INKEY
        LML #T_FN
        STI #@EV_DEFN
        LML #T_LEN
        LDA #T_EXP+1-T_LEN
RS9:    STI #@EV_FN
        SUB #1
        JNZ RS9

        LML #T_PRINT,#>STAB
        STI #@S_PRINT
        STI #@S_LET
        STI #@S_GOTO    ; GO TO
        STI #@S_GOTO
        STI #@S_GOSUB
        STI #@S_IF
        STI #@S_INPUT
        STI #@READY     ; END
        STI #@S_REM
        STI #@S_DATA
        STI #@S_REM     ; ELSE, met at the end of what THEN ran: the rest is skipped
        STI #@S_RUN
        STI #@S_LIST
        STI #@S_NEW
        STI #@S_CLEAR
        STI #@S_RETURN
        STI #@S_FOR
        STI #@S_NEXT
        STI #@S_DIM
        STI #@S_STOP
        STI #@S_CONT
        STI #@S_READ
        STI #@S_RESTORE
        STI #@S_ON
        STI #@S_CLS
        STI #@S_LOCATE
        STI #@S_POKE
        STI #@S_PAUSE
        STI #@S_RANDOM
        STI #@S_LINE
        STI #@S_TRON
        STI #@S_TROFF
        STI #@S_SAVE
        STI #@S_LOAD
        STI #@S_FILES
        STI #@S_KILL
        STI #@S_DEF
        STI #@S_WHILE
        STI #@S_WEND
        STI #0          ; (see OPTAB's row. Here it is put right)
        LML #T_THEN
        STI #@E_SN

; OPJN: T is a number
        LML #PAR,#>OPJN
        STI #@EV_CLOSE
        STI #@O_ARR
        STI #@O_ARL
        STI #@FN_TM     ; LEN, ASC and VAL want a string
        STI #@FN_TM
        STI #@FN_TM
        STI #@F_ABS
        STI #@F_SGN
        STI #@F_RND
        STI #@F_PEEK
        STI #@F_FRE
        STI #@F_SQR
        STI #@F_CHR
        STI #@F_STR
        STI #@FN_SN     ; LEFT$, RIGHT$, MID$, STRING$ and INSTR want a comma: then O_COMMA does them
        STI #@FN_SN
        STI #@FN_SN
        STI #@FN_SN
        STI #@FN_TM     ; (INSTR ends with a string)
        STI #@F_MATH    ; (FMATH: INT to EXP)
        STI #@O_COMMA   ; (CN)
        STI #@O_COMMA   ; (CS)
        STI #@O_FN      ; (FNB)
        STI #@O_FNR     ; (FNR)
        STI #@EV_END    ; (BOT)
        STI #0          ; (no operator that waits has the code after BOT)
        LML #XORI+NL
        STI #@O_XOR
        LML #ORI+NL
        STI #@O_OR
        LML #ANDI+NL
        STI #@O_AND
        LML #NOTW
        STI #@O_NOT
        LML #RELI+NL+1
        STI #@O_LT
        STI #@O_EQ
        STI #@O_LE
        STI #@O_GT
        STI #@O_NE
        STI #@O_GE
        STI #0          ; (nor this one)
        LML #ADDI+NL
        STI #@O_ADD
        STI #@O_SUB
        LML #MODI+NL
        STI #@O_DIV     ; (/ and MOD)
        LML #MULI+NL
        STI #@O_MUL
        STI #@O_DIV
        LML #NEGF
        STI #@O_NEG
        LML #POWI+NL
        STI #@O_POW

; OPJS: T is a string
        LML #PAR,#>OPJS
        STI #@EVS_CLOS
        STI #@FS_TM     ; (an array's number)
        STI #@FS_TM
        STI #@FS_LEN
        STI #@FS_ASC
        STI #@FS_VAL
        LDA #14         ; the other functions want a number
RS10:   STI #@FS_TM
        SUB #1
        JNZ RS10
        STI #@OS_COMMA
        STI #@OS_COMMA
        STI #@FS_TM     ; (FNB: a function's number must be a number)
        STI #@E_TM      ; (FNR: and so must its answer)
        STI #@EVS_END
        STI #0
        LML #RELI+STR+1
        LDA #6
RS11:   STI #@OS_REL
        SUB #1
        JNZ RS11
        LML #ADDI+STR
        STI #@OS_ADD

        LDM KHEAD       ; no keys yet (two cells), the cursor at the left edge, RND's number
        STI #0          ;   is 1 (two cells), and the first CLEAR does clear: six cells
        STI #0          ;   that are next to each other
        STI #0
        STI #1
        STI #0
        STI #1
        STI #0          ; (and TROFF: a seventh)
        LDM BPH         ; no file is being loaded, and none saved
        STI #0
        STI #0
        LDM SP          ; the stack of an expression is empty: whoever puts something on it takes it
        STI #0          ;   off again, but for an error, and after that it is emptied again
        CALL MKTENS     ; the powers of ten, for reading and printing decimal numbers
        CALL MKKONS     ; and the functions' constants and formulas
        LML #0,#>LBUF   ; The message at power-on, which tells this BASIC from ROM bank 1's (which
        TEXT "DECIMAL BASIC"    ;   prints only OK). It is put in LBUF to be printed from there
        STI #13
        STI #10
        STI #0
        LDM N
        STI #0
START9: LML N,#>LBUF
        LDA M+
        JZ  S_NEW
        CALL EMIT
        INC N
        JMP START9

; ============================================================
;  The prompt. (READY, which prints OK and comes here, is with the other messages.)
; ============================================================
        LOOSE
GETLN:  CALL RDLINE
        JNZ GETLN       ; Ctrl-C: the line is dropped

; ============================================================
;  Crunch: LBUF, as typed, to TBUF. (This is not a routine: it is only wanted here.)
; ============================================================
        LDM SI
        STI #0
        STI #3          ; (DI: the text starts after the length and the number)
        LDM LNF
        STI #0
        LDM NM
        STI #0
        CALL SKIPSP     ; spaces in front
        SUB #16         ; ('0' is 16 after the space)
        SUB #10
        JNC CR_MAIN
        CALL GETNUM     ; a digit comes first: this is a line of the program
        LDM LNF
        STI #1
        LDA WL          ; its number goes in front. (STORE takes it from there: the numbers in
        LML #1,#>TBUF   ;   the line pass through T)
        STA M+
        LDA WH
        LML #2,#>TBUF
        STA M+
CR_MAIN:
        LML SI,#>LBUF
        LDA M+
        JZ  CR_END
        STA CH
        SUB #' '
        JZ  CR_SKIP     ; a space is dropped
        SUB #2
        JZ  CR_STR      ; "
        SUB #39-'"'
        JZ  CR_TICK     ; '
        SUB #'.'-39
        JZ  CR_DOT      ; .
        SUB #'0'-'.'
        SUB #10
        JC  CR_NUM      ; a digit
        LDA CH
        SUB #'?'
        JNZ CR_KW
        LDM CH          ; ? is PRINT
        STI #T_PRINT
        JMP CR_PUT
; ---- is a keyword here? Try each in turn. KPL walks the table and N walks LBUF ----
        LOOSE
CR_KW:  STC KPL,#0,#0
        LDM K           ; K = the word's token
        STI #$80
CR_K1:  LDA SI
        STA N
CR_K2:  CALL GETK
        JZ  CR_PUT      ; the table is over: no keyword. CH goes in as it is
        LML N,#>LBUF
        LDA M+
        XOR D           ; the same, but for the top bit that marks a word's last character?
        ADD A
        JNZ CR_K3
        INC N
        LDA D
        JNN CR_K2       ; more of this word to come
        JMP CR_K5
        LOOSE
CR_K3:  LDA D           ; no: on to the word's end,
        JN  CR_K4
CR_K35: CALL GETK
        JNN CR_K35
CR_K4:  INC K           ;   and to the next word
        JMP CR_K1
        LOOSE
CR_TICK:
        LDA #':'        ; ' starts a remark anywhere in a line: it goes in as :REM
        CALL PUT
        STC K,#T_REM
        INC SI
        JMP CR_K6
        LOOSE
CR_K5:  LDA N           ; every character matched: the token goes in
        STA SI
CR_K6:  LDA K
        CALL PUT
        LDA K
        SUB #T_REM      ; (REM, or DATA, whose token is the next)
        SUB #2
        JNC CR_MAIN
        CALL SKIPSP     ; After REM the rest goes in as it is, less the spaces in front. So does DATA's text,
        STC QUOTE,#0    ;   but it ends at a colon that is not in quotes. One that is goes in as COLONQ:
CR_RAW1:                ;   then whoever looks for the end of the text needs to know nothing of quotes
        LML SI,#>LBUF
        LDA M+
        JZ  CR_END
        STA CH
        XOR #'"'
        JNZ CR_RAW2
        LDA #1
        XORS QUOTE
CR_RAW2:
        LDA K
        SUB #T_REM
        JZ  CR_RAW3
        LDA CH
        XOR #':'
        JNZ CR_RAW3
        LDA QUOTE
        JZ  CR_MAIN     ; the end of DATA's text
        STC CH,#COLONQ
CR_RAW3:
        LDA CH
        CALL PUT
        INC SI
        JMP CR_RAW1
        LOOSE
CR_PUT: LDA CH          ; Any other character goes in as it is. Is it a letter?
        SUB #'A'
        SUB #26
        JNC CR_P1
CR_P0:  LDA DI          ; Then it is part of a name. NM = where the name's next character would go
        ADD #1
        STA NM
CR_P1:  LDA CH
        CALL PUT
CR_SKIP:
        INC SI
        JMP CR_MAIN
        LOOSE
CR_DOT: LML SI,#>LBUF   ; a point starts a number if a digit comes next, as in .5
        INM
        LDA M+
        SUB #'0'
        SUB #10
        JC  CR_NUM2
        JMP CR_KW
        LOOSE
CR_NUM: LDA DI          ; a digit straight after a name's letter is part of the name, as in A1: it goes
        XOR NM          ;   in as it is
        JZ  CR_P0
CR_NUM2:
        LDA SI          ; D2 = where the number's text starts
        STA D2
        CALL FREAD      ; T = the number, and SI is past it
        LDA D2          ; Written with digits alone, and 0 to 65535, it goes in as NUMTOK and
        STA N           ;   its two bytes, as in ROM bank 1: then LIST shows it as it was, and
CR_N1:  LDA N           ;   a line number after THEN or LIST is read as there. (A number from
        XOR SI          ;   32768 on is made decimal when it is used: see EV_NUM)
        JZ  CR_N2
        LML N,#>LBUF
        LDA M+
        SUB #'0'
        SUB #10
        JNC CR_FLT      ; (as 1E2, or 5.0)
        INC N
        JMP CR_N1
        LOOSE
CR_N2:  LDA TE
        JZ  CR_N3       ; whole: 0 to 32767
        CALL FTRUNC     ; FB1 FB0 = it, if it is below 65536
        JNZ CR_FLT
        LDA FB0
        STA TL
        LDA FB1
        STA TH
CR_N3:  LDA #NUMTOK
        CALL PUT
        LDA TL
        CALL PUT
        LDA TH
        CALL PUT,CR_MAIN
        LOOSE
CR_FLT: LDA #FLTTOK     ; Any other goes in as FLTTOK, its four bytes, and the text it was typed as:
        CALL PUT        ;   its length and its characters, for LIST
        LDA TL
        CALL PUT
        LDA TH
        CALL PUT
        LDA TX
        CALL PUT
        LDA TE
        CALL PUT
        LDA SI
        SUB D2
        CALL PUT
CR_F1:  LDA D2
        XOR SI
        JZ  CR_MAIN
        LML D2,#>LBUF
        LDA M+
        CALL PUT
        INC D2
        JMP CR_F1
        LOOSE
CR_STR: LDA #'"'        ; a string goes in as a quote, its length, and its characters
        CALL PUT
        LDA DI
        STA D2          ; where the length will go
        CALL PUT
CR_S1:  INC SI
        LML A,#>LBUF
        LDA M+
        JZ  CR_S2       ; the line ended: so does the string
        STA CH
        SUB #'"'
        JZ  CR_S3
        LDA CH
        CALL PUT,CR_S1  
        LOOSE
CR_S3:  INC SI          ; step over the closing quote
CR_S2:  LDA DI          ; fill the length in
        SUB D2
        SUB #1
        LML D2,#>TBUF
        STA M+
        JMP CR_MAIN
        LOOSE
CR_END: LDA #0          ; the 0 that ends a line,
        CALL PUT
        LDA DI          ; which makes the length,
        LML #0,#>TBUF
        STA M+
        LDA #0          ; and the 0 that ends a program, for a line run where it is
        CALL PUT

; ============================================================
;  The line is crunched. Store it, or run it
; ============================================================
        LDA LNF
        JNZ STORE       ; it has a number: it is a line of the program
        LML #3,#>TBUF
        LDA M+
        JZ  GETLN       ; nothing was typed
        LDM SP          ; run it where it is. (An error may have left something on the stack
        STI #0          ;   of an expression.)
        LDA CNTH        ; A GOSUB or FOR left open by an earlier typed line would come
        JNZ GETL1       ;   back into text that is gone. So they are all forgotten,
        LDM FSP         ;   unless a stopped program is waiting for CONT.
        STI #FBOT
GETL1:  LDM DIRTY
        STI #1
        STC DIMF,#0     ; (a DIM may have ended in an error)
        LDM BPH         ; (a line with no number ends a LOAD: only stored lines are loaded)
        STI #0
        LDM TPL         ; TBUF is a line like the program's, and the 0 after it ends the program
        STI #<TBUF
        STI #>TBUF
        JMP NL1

; ============================================================
;  Characters out
; ============================================================
OUTSP:  LDA #' '        ; (CALL EMIT/OUTSP sends a space)
EMIT:   STA CH          ; send the character in A, and count the column
        LDA SDEV
        JNZ EMITSD      ; SAVE is listing: it goes to the card
EMIT0:  LDA LSR
        AND #$20
        JZ  EMIT0
        LDA CH
        STA RBR
        SUB #13
        JNZ EMIT1
        STA COL         ; CR: the left edge
        JMP EMIT2
EMIT1:  ADD #3
        JZ  EMIT2       ; LF does not move it
        INC COL
EMIT2:  RET EMIT

        LOOSE
CRLF:   LDA #<M_CRLF
        CALL PSTR
        RET CRLF

        LOOSE
PSTR:   STA N           ; send the message that starts at cell A
PSTR1:  LML N           ; (MAR = that cell: the messages are in the cells' page)
        LDA M+
        JZ  PSTR2
        CALL EMIT
        INC N
        JMP PSTR1
        LOOSE
PSTR2:  RET PSTR

; ---- make the text of the number T, for PRINT and STR$: a space or a minus sign, and its digits, in the
;      cells from BP up to BUFEND. SGN's top bit is its sign ----
        LOOSE
NUMSTR: LDA TE
        JZ  NSTR1
        LDA TX          ; a decimal number: its sign is X's top bit, and NUMTXT looks only at its size
        STA SGN
        CALL NUMTXT,NSTR3
        LOOSE
NSTR1:  LDA TH
        STA SGN
        JNN NSTR2
        CALL NEGT
NSTR2:  CALL NUMDIG/NUMDT
NSTR3:  LDA SGN
        JN  NSTR4
        LDA #' '
        JMP NSTR5
        LOOSE
NSTR4:  LDA #'-'
NSTR5:  CALL NTPUT
        RET NUMSTR

; ---- print W as a number without a sign, 0 to 65535. CALL PNUM/PNUMT prints T. CALL PNUM/PNUM2 prints
;      a text that has been made already ----
        LOOSE
PNUMT:  CALL NUMDIG/NUMDT,PNUM2
        LOOSE
PNUM:   CALL NUMDIG
PNUM2:  LML BP          ; send them, first digit first
        LDA M+
        CALL EMIT
        INC BP
        SUB #BUFEND
        JNZ PNUM2
        RET PNUM
; ---- make W's digits, in the cells from BP up to BUFEND. NUMDIG/NUMDT: T's digits. It takes them
;      apart as the digits of a decimal number are (fbmath.asm: NTTAKE), leaves out the 0s in front,
;      but not the last digit, and has them put where the text goes ----
        LOOSE
NUMDT:  LDA TL
        STA WL
        LDA TH
        STA WH
NUMDIG: LDA WL
        STA FB0
        LDA WH
        STA FB1
        STC FB2,#0
        CALL NTTAKE     ; P0 to P5 = six digits
        STC BP,#BUFEND
        STC BJ,#P5
        STC FCNT,#P0-1
NUMD1:  INC FCNT
        XOR #P5
        JZ  NUMD2
        LML FCNT
        LDA M+
        XOR #'0'
        JZ  NUMD1
NUMD2:  CALL NTDGS      ; those from FCNT to BJ
        RET NUMDIG

; ============================================================
;  Characters in
; ============================================================
; ---- A = the next key, or 0 if there is none. It does not wait ----
        LOOSE
GETKEY: LDA BPH
        JNZ GETSD       ; a file is being loaded: the key is its next character
        LDA KHEAD
        XOR KTAIL
        JZ  GETK1       ; none kept: look at the UART
        LML KHEAD,#>KBUF
        LDA M+
        STA D
        INC KHEAD
        LDA D
        RET GETKEY
        LOOSE
GETK1:  LDA LSR
        AND #$01
        JZ  GETK2
        LDA RBR
GETK2:  RET GETKEY

; ---- read a line into LBUF, showing it. A = 0, or 3 if Ctrl-C ended it ----
        LOOSE
RDLINE: LDM SI
        STI #0
        LDM QUOTE
        STI #0
KEY:                    ; (tools/harness_basic.py watches this address: BASIC is waiting)
RDL1:   INC WCL         ; (count the wait, for RANDOMIZE)
        CALL GETKEY
        JZ  RDL1
        STA CH
        SUB #3
        JZ  RDLBRK
        SUB #5
        JZ  RDLBS       ; Backspace
        SUB #2
        JZ  RDLLF       ; Line feed
        SUB #3
        JZ  RDLCR       ; Enter
        SUB #114
        JZ  RDLBS       ; Delete
        LDA CH
        SUB #32
        JC  RDL1        ; any other control character: not taken
        LDA CH
        JN  RDL1
        LDA SI
        SUB #250
        JZ  RDL1        ; full
        LDA CH
        SUB #'"'
        JNZ RDL2
        LDA #1          ; a quote: in or out of a string
        XORS QUOTE
        JMP RDL3
        LOOSE
RDL2:   LDA QUOTE
        JNZ RDL3
        LDA CH          ; outside quotes a small letter becomes a capital
        SUB #'a'
        SUB #26
        JNC RDL3
        LDA #-32
        ADDS CH
RDL3:   LDA CH
        LML SI,#>LBUF
        STA M+
        INC SI
        LDA CH
        CALL EMIT,RDL1
        LOOSE
RDLBS:  LDA SI
        JZ  RDL1
        SUB #1
        STA M+
        LML A,#>LBUF    ; if a quote is taken back, we are on its other side again
        LDA M+
        SUB #'"'
        JNZ RDLBS1
        LDA #1
        XORS QUOTE
RDLBS1: LDA #<M_BS      ; rub it out on the screen
        CALL PSTR,RDL1
        LOOSE
RDLLF:  LDA SI          ; A line feed ends the line as Enter does, for text that is pasted in
        JZ  RDL1        ;   with line feeds. With nothing typed it does nothing: so the line
                        ;   feed after a carriage return is passed over
RDLCR:  LML SI,#>LBUF
        STI #0
        LDA #0
RDLEND: STA D           ; (Ctrl-C ends the same way, with 3)
        CALL CRLF
        LDA D
        RET RDLINE
        LOOSE
RDLBRK: LDA #3
        JMP RDLEND

; ---- read a number from LBUF at SI into W, and move SI past it. More than 65535 wraps ----
        LOOSE
GETNUM: STC MA,#0,#0
GETN1:  LML SI,#>LBUF
        LDA M+
        SUB #'0'
        STA D
        SUB #10
        JNC GETN2       ; not a digit
        CALL M10        ; M = 10 M + the digit. (M has four bytes. W gets the low two)
        INC SI
        JMP GETN1
        LOOSE
GETN2:  LDA MA
        STA WL
        LDA MB
        STA WH
        RET GETNUM

; ---- step SI over the spaces in LBUF. A = the character it stops at, less a space's code ----
        LOOSE
SKIPSP: LML SI,#>LBUF
        LDA M+
        SUB #' '
        JNZ SKIP9
        INC SI
        JMP SKIPSP
        LOOSE
SKIP9:  RET SKIPSP

; ---- put A into TBUF ----
        LOOSE
PUT:    LML DI,#>TBUF
        STA M+
        INC DI
        JZ  E_OM        ; the line is too long crunched
        RET PUT

; ---- D = the next character of the keyword table, and KPL KPH moves on. A = D ----
        LOOSE
GETK:   LDA KPH
        JNZ GETKB
        LML KPL,#>KWTAB
        JMP GETKC
GETKB:  LML KPL,#>KWTAB+$100
GETKC:  LDA M+
        STA D
        INC KPL
        JNZ GETKD
        INC KPH
GETKD:  LDA D
        RET GETK

; ============================================================
;  Store a line of the program. TBUF holds it, number and all.
; ============================================================
        LOOSE
STORE:  LML #1,#>TBUF   ; T = its number
        LDA M+
        STA TL
        LML #2,#>TBUF   ; (STA TL moved M)
        LDA M+
        STA TH
        LDA DIRTY       ; A change to the program clears the variables. If nothing has been
        JZ  STO0        ;   run since they were last cleared, they are clear already: this
        CALL CLEAR      ;   is what lets a listing be pasted in quickly
        LDM DIRTY
        STI #0
STO0:   CALL FINDLN     ; X = where it is, or where it belongs. (T is still its number)
        STA D2          ; (0 if it is there)
        LDA EOPH
        SUB #>MID-2
        JNC E_OM        ; the program is as big as it can be
        LDA XL          ; S = the lines after it: from X,
        STA SL
        LDA XH
        STA SH
        LDA D2
        JNZ STO1
        LDA XL+         ;   or from after the old line of this number, which goes
        LMP
        LDA M+
        ADD XL
        STA SL
        LDA XH
        ADC #0
        STA SH
STO1:   LDM YL          ; they wait at MID
        STI #<MID
        LDM YH
        STI #>MID
        LDA EOPL        ; (up to and with the 0 that ends the program)
        ADD #1
        STA EL
        LDA EOPH
        ADC #0
        STA EH
        CALL COPY
        LDA YL          ; Z = where their copy ends
        STA ZL
        LDA YH
        STA ZH
        LDA XL          ; the new line goes in at X,
        STA YL
        LDA XH
        STA YH
        LML #3,#>TBUF
        LDA M+
        JZ  STO2        ;   unless it was only a number
        LML #0,#>TBUF
        LDA M+
        STA EL          ; (its length)
        LDM EH
        STI #>TBUF
        LDM SL
        STI #<TBUF
        STI #>TBUF
        CALL COPY
STO2:   LDM SL          ; and the lines after it come back
        STI #<MID
        STI #>MID
        LDA ZL
        STA EL
        LDA ZH
        STA EH
        CALL COPY
        LDA YL          ; the program ends one before where the copying ended
        SUB #1
        STA EOPL
        LDA YH
        SBB #0
        STA EOPH
        JMP GETLN

; ============================================================
;  Numbers in and out of the four-byte form: small routines that several statements and
;  functions use. (They are here, after the places, to leave the lower 8K to those)
; ============================================================
; ---- copy from S to Y, until S reaches E ----
        LOOSE
COPY:   LDA SL
        XOR EL
        JNZ COPY1
        LDA SH
        XOR EH
        JZ  COPY4
COPY1:  LDA SH
        LML SL
        LMH A
        LDA M+
        STA D
        LDA YH          ; Storing through a pointer: A has to hold the byte, so it cannot also bring
        LML YL,#>SCR    ;   Y's page to MAR. So the page is first put in the scratch page, at Y's
        STA M+          ;   low byte,
        LDA D
        LML YL,#>SCR
        LMH M+          ;   where MAR's high half can fetch it for itself.
        STA M+
        INC YL
        JNZ COPY2
        INC YH
COPY2:  INC SL
        JNZ COPY
        INC SH
        JMP COPY
        LOOSE
COPY4:  RET COPY

; ---- find the line whose number is T. X = it, or the first line with a higher number,
;      or the end. A = 0 if it was found ----
        LOOSE
FINDLN: LDM XL
        STI #<PROG
        STI #>PROG
FIND1:  LDA XL+
        LMP
        LDA M+          ; its length
        JZ  FIND3       ; the end of the program
        STA N
        LDA XL+         ; its number, less T: the low bytes,
        LMP
        INM
        LDA M+
        SUB TL
        STA D
        LDA XL+         ;   and the high bytes with the borrow
        LMP
        INM
        INM
        LDA M+
        SBB TH
        JNC FIND2       ; this line's number is T or more
        LDA N           ; on to the next line
        ADDS XL
        JNC FIND1
        INC XH
        JMP FIND1
        LOOSE
FIND2:  OR  D           ; 0 if the two numbers are the same
        RET FINDLN
        LOOSE
FIND3:  LDA #1
        RET FINDLN

; ---- CLEAR: every variable is 0 (S_CLEAR is the statement) ----
CLEAR:  LDM FSP         ; no GOSUB or FOR is open,
        STI #FBOT
        LDM CNTH        ; there is nothing to CONT,
        STI #0
        LDM HBL         ; no arrays,
        STI #<HEAP
        STI #>HEAP
        LDM DLH         ; and READ starts from the first DATA
        STI #0
        LML #<LNHI,#>LNHI       ; no line has been found yet
        LDA #64         ; (two at a time)
CLEAR1: STI #0
        STI #0
        SUB #1
        JNZ CLEAR1
        LDM N           ; and N goes through both sets of pages
        STI #VARPG
CLEAR2: LDA N           ; Every byte of every page. (The GOSUB and FOR stack is cleared too, and
        LMH A           ;   its bottom is made again after)
        LML #0
        LDA #32         ; (32 times eight)
CLEAR3: STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        SUB #1
        JNZ CLEAR3
        INC N
        SUB #VARPG+HIP+HIP
        JNZ CLEAR2
        LML #FBOT,#>FVL ; the bottom of the GOSUB and FOR stack: neither of the two
        STI #$FF
        LML #FBOT,#>FMK
        STI #@E_NF      ; (and no FOR for a NEXT)
        RET CLEAR

; ---- read a number typed in LBUF at SI: spaces, a sign, the number, spaces. T = it. A = 0, or 1
;      if there was a sign and no number after it. (With no sign and no number, T is 0) ----
        LOOSE
PARSEN: STC SGN,#0      ; SGN: 0 for no sign, 1 for -, 2 for +
        CALL SKIPSP     ; (A is the character less a space)
        SUB #'-'-' '
        JNZ PARS1
        INC SGN
        JMP PARS15
        LOOSE
PARS1:  ADD #'-'-'+'
        JNZ PARS2
        STC SGN,#2
PARS15: INC SI
PARS2:  CALL FREAD      ; T = the number. A = 1 if there were no digits
        JZ  PARS3
        STC TL,#0,#0    ; none: T = 0. That is wrong only after a sign
        STC TX,#0,#0
        LDA SGN
        JZ  PARS4
        LDA #1
        RET PARSEN
        LOOSE
PARS3:  LDA SGN
        SUB #1
        JNZ PARS4
        LDA TE          ; -: a whole number is taken from 0, and a decimal one has its sign bit
        JNZ PARS35      ;   turned over
        CALL NEGT
        JMP PARS4
        LOOSE
PARS35: LDA #$80
        XORS TX
PARS4:  CALL SKIPSP     ; and spaces again
        LDA #0
        RET PARSEN

; ---- Make the array whose address belongs at NS in page NP. ARGC is how many commas its brackets
;      have. The highest number for each place in them is on the stack if DIM is at work, and
;      otherwise it is 10 (see DIMSIZE) ----
; An array lies like this, from an address that is a multiple of 4:
;     one dimension:  how many elements it has, two bytes 0, and the elements
;     more than one:  0, how many commas its brackets have (one byte), the sizes, two bytes each,
;                     the last dimension's first, perhaps some bytes not used, and the elements,
;                     again from a multiple of 4
; So the check that A(5) makes, for an array of one dimension, always fails for one of more: it
; has no elements. An element is four bytes, or two in a % array (NS is WSLOT or more).
        LOOSE
MKARR:  STC TL,#1,#0    ; T = how many elements: the sizes multiplied
        LDA ARGC
        STA K
MKAR1:  CALL DIMSIZE
        CALL UMUL
        JNZ E_OM
        LDA PL
        STA TL
        LDA PH
        STA TH
        DEC K
        JNN MKAR1
        LDA ARGC        ; and room for the sizes, two elements for each comma: that is enough
        ADD A
        ADDS TL
        LDA #0
        ADCS TH
        JN  E_OM
        LDA TL          ; P = how many bytes it takes: 4 T for the elements, and 4 in front.
        ADD A           ;   That is 4 (T + 1)
        STA PL
        LDA TH
        ADC A
        STA PH
        LDA #2
        ADDS PL
        LDA #0
        ADCS PH         ; P = 2 (T + 1). (From T = 32767 on, that is 65536 or more)
        JC  E_OM
        LDA NS
        SUB #WSLOT
        JC  MKARRD      ; numbers: P = 4 (T + 1)
        SUB #SSLOT-WSLOT
        JNC MKARRD      ; and strings
        LDA #4          ; a % array: 2 T + 6, cut to a multiple of 4 so that HB stays one: the
        ADDS PL         ;   four in front, and 2 T bytes, with 2 more if T is odd
        LDA #0
        ADCS PH
        JC  E_OM
        LDA PL
        AND #$FC
        STA M+
        LDA #0
        JZ  MKARR0
MKARRD: LDA PL
        ADDS PL
        LDA PH
        ADCS PH
        JC  E_OM
MKARR0: LDA HBL         ; the arrays grow down: X = HB - P. HB itself stays until it is known that
        SUB PL          ;   there is room
        STA XL
        LDA HBH
        SBB PH
        STA XH
        JC  E_OM
        SUB EOPH        ; (above the page that the program ends in)
        JCZ E_OM        ; no room
        LDA NS
        SUB #SSLOT
        JC  MKARR3
        STC XL,#0       ; an array of strings starts at the start of a page: see ELEM1
MKARR3:
        LDA XH          ; the array's address is noted at its name's place, and HB is the array. (NP is
        STA HBH         ;   the page of the high half, and then of the low one)
        CALL SWB
        LDA #-HIP
        ADDS NP
        LDA XL
        STA HBL
        JZ  MKARR4      ; (its place is 0 already, or it is an array of strings, which has no place for it)
        CALL SWB
MKARR4:
        SHR0 PH         ; Every byte of it is 0. P is a multiple of 4: half of it, and half again, and
        ROR PL          ;   it counts them by fours
        SHR0 PH
        ROR PL
MKARR1: LDA XL+
        LMP
        STI #0
        STI #0
        STI #0
        STI #0
        LDA #4
        ADDS XL
        JNC MKARR2
        INC XH
MKARR2: LDA #-1         ; P = P - 1
        ADDS PL
        LDA #-1
        ADCS PH
        OR  PL
        JNZ MKARR1
MKARR5: LDA HBL         ; and then what goes in front of the elements. X = the array
        STA XL
        LDA HBH
        STA XH
        LDA ARGC
        JNZ MKARR7
        LDA TL          ; one dimension: how many elements it has
        CALL PUTX
        LDA TH
        CALL PUTX
        RET MKARR
        LOOSE
MKARR7: STA K           ; more: how many commas, in the third byte,
        INC XL
        INC XL
        LDA K
        CALL PUTX
MKARR8: CALL DIMSIZE    ;   and the sizes, from the last one back
        LDA WL
        CALL PUTX
        LDA WH
        CALL PUTX
        DEC K
        JNN MKARR8
        RET MKARR

; ---- W = the size of dimension K of the array that is being made: 11, or, for DIM, one more than
;      the number for it in the brackets. (The brackets' first number is dimension 0) ----
        LOOSE
DIMSIZE:
        STC WL,#11,#0
        LDA DIMF
        JZ  DIMS9
        LDA K           ; (the numbers are on the stack, just above the array's name, which is at SP)
        ADD SP
        ADD #1
        CALL STKW
        LDA WH
        JN  E_FC
        INC WL
        JNZ DIMS9
        INC WH
DIMS9:  RET DIMSIZE
; ---- put A where X points, and move X on ----
        LOOSE
PUTX:   STA D
        LDA XH          ; (through a pointer: see COPY)
        LML XL,#>SCR
        STA M+
        LDA D
        LML XL,#>SCR
        LMH M+
        STA M+
        INC XL
        JNZ PUTX9
        INC XH
PUTX9:  RET PUTX

; ============================================================
;  DEF FN. DEF FNA(X)=X*X notes where X is in the text, in the place that the function's name
;  has for it: $9A places on from the name's, in both sets of pages. FNA(3) is waited on as a bracket
;  is (FNB). When it closes, O_FN puts 3 in X, keeping what X was, and EVAL goes on in the DEF's
;  text, after its =, as if that were a bracket that is open (FNR). The end of that expression
;  does O_FNR: X is as it was, and EVAL goes on after FNA(3) with the answer.
; ============================================================
FNPL    = $9A           ; a function's place, on from its name's

; ---- DEF FNA(X)=... : note where X is, and step over the rest of the statement ----
        PLACE
S_DEF:  LDA TPH         ; not in a typed line: it would be gone by the time FN came
        XOR #>TBUF
        JZ  E_ID
        LDA #T_FN
        CALL EXPECT
        CALL NAME/NAME0 ; the name, which must have its bracket
        XOR #2
        JNZ E_SN
        LDA #FNPL-$20   ; (NAME made it an array's, $20 up)
        ADDS NS
        CALL ADV        ; TP = the argument's name: that goes in the function's place
        LDA TPL
        CALL SWB
        LDA #HIP
        ADDS NP
        LDA TPH
        CALL SWB
        LDA #$100-FNPL-$20      ; and CURL, so that an error in the expression names this line: in
        ADDS NS         ;   the second set, $20 places below the name's
        LDA CURL
        CALL SWB
        CALL NAME/NAME0 ; the argument: a number's name, then ) =
        JNZ E_SN
        LDA #')'
        CALL EXPECT
        LDA #'='
        CALL EXPECT
        LDA TPL         ; Step over the expression, to the colon, ELSE or end of the line after it
        STA XL
        LDA TPH
        STA XH
DEF6:   CALL SKIPTO
        JZ  S_REM
        SUB #':'
        JZ  DEF7
        SUB #T_ELSE-':'
        JNZ DEF6
        JMP S_REM       ; (it is what THEN ran: the rest of the line is not for us)
DEF7:   CALL XTOTP,STMT

; ---- FNA( in an expression: the address that DEF noted goes on the stack, and FNB waits ----
        PLACE
EV_DEFN:
        CALL ADV
        CALL NAME/NAME0
        XOR #2
        JNZ E_SN        ; (C is the bracket now: EV_NEXT steps over it)
        LDA #FNPL-$20   ; (NAME made it an array's, $20 up)
        ADDS NS
        LDA NS+
        LMP
        LDA M+
        LML SP,#>VLO
        STA M+
        LDA #HIP
        ADDS NP
        LDA NS+
        LMP
        LDA M+
        JZ  E_UF        ; no DEF has been done for it
        LML SP,#>VHI
        STA M+
        LDA #$100-FNPL-$20      ; and the DEF's CURL
        ADDS NS
        LDA NS+
        LMP
        LDA M+
        LML SP,#>VX
        STA M+
        LDA #FNB
        JMP EV_WAIT

; ---- FNA(3) has closed: T is 3 ----
; The stack's top place gets what O_FNR needs to come back here: TP, at the closing bracket, and
; the argument's name. The OP before FNB stays. A place above it gets what the argument was, and
; CURL, which is the DEF line's until O_FNR: so an error in its expression names that line.
        PLACE
O_FN:   ATCLOSE WAITN
        DEC SP          ; the DEF's text, and its CURL
        LML A,#>VLO
        LDA M+
        STA XL
        LML SP,#>VHI
        LDA M+
        STA XH
        LML SP,#>VX
        LDA M+
        STA N
        LDA TPL         ; and where to come back to
        LML SP,#>VLO
        STA M+
        LDA TPH
        LML SP,#>VHI
        STA M+
        LDA XL          ; TP = the argument's name, in the DEF
        STA TPL
        LDA XH
        STA TPH
        LDA TPL+
        FETCHB
        CALL NAME       ; (DEF has seen that it is a number's name)
        LDA NS
        LML SP,#>VX
        STA M+
        LDA NP
        LML SP,#>VE
        STA M+
        INC SP
        LDA CURL        ; CURL is the DEF's while its expression is worked out
        LML SP,#>VOP
        STA M+
        LDA N
        STA CURL
        CALL SWAPV      ; the argument = T, and T = what it was: that goes on the stack
        LDA SP
        STA N
        CALL STKT
        INC SP
        CALL ADV        ; C = the =, after the ). EV_NEXT steps over it
        LDM OP
        STI #FNR
        JMP EV_NEXT

; ---- the DEF's expression is over, and T is its answer ----
        PLACE
O_FNR:  LDA PND
        XOR #END
        JNZ E_SN        ; (a bracket or a comma too many)
        CALL GETLEFT    ; W = what the argument was, and it changes places with T, the answer
        CALL SWAPWT
        LML SP,#>VOP    ; CURL as it was
        LDA M+
        STA CURL
        DEC SP          ; and the argument's name
        LML A,#>VX
        LDA M+
        STA NS
        LML SP,#>VE
        LDA M+
        STA NP
        CALL SWAPV      ; the argument is as it was
        CALL SWAPWT     ; T = the answer
        LML SP,#>VLO    ; back after the call's closing bracket
        LDA M+
        STA TPL
        LML SP,#>VHI
        LDA M+
        STA TPH
        JMP EV_CL2      ; (and the OP before FNB comes back)

; ---- T and the number variable whose name is at NS and NP change places. Its L is at NS in page NP,
;      its X $80 places on, and its H and E HIP pages on from those. NS and NP change ----
        LOOSE
SWAPV:  LDA TL          ; L
        CALL SWB
        STA TL
        LDA #$80        ; X
        XORS NS
        LDA TX
        CALL SWB
        STA TX
        LDA #HIP        ; E
        ADDS NP
        LDA TE
        CALL SWB
        STA TE
        LDA #$80        ; H
        XORS NS
        LDA TH
        CALL SWB
        STA TH
        RET SWAPV
; ---- A goes in the byte at NS in page NP, and A = what was there ----
        LOOSE
SWB:    STA K
        LDA NS+
        LMP
        LDA M+
        STA N
        LDA NP          ; (through a pointer: see COPY)
        LML NS,#>SCR
        STA M+
        LDA K
        LML NS,#>SCR
        LMH M+
        STA M+
        LDA N
        RET SWB

; ---- The number of an array's element is in T, and the array's name is on EVAL's stack: take it off,
;      and T = the element's address. ARGC is 0. CALL ELEMENT/ELEMN: ARGC is not 0, and only the last of
;      the numbers is in T. The others are on the stack too, above the name. SP is just above the name ----
; At the name's place, $20 up, is the array's address, or 0. (MKARR says how an array lies.) Its
; address is a multiple of 4, and so is each element's.
        LOOSE
ELEMN:  CALL TOINT      ; the last number goes on the stack, after the others
        LDA SP
        ADD ARGC
        STA N
        CALL STKT
        STC TL,#$FF,#$FF        ; $FFFF is too much for any array: so ELEMM will see to it
        JMP ELEM0
ELEMENT:
        CALL TOINT      ; (a fraction is dropped)
ELEM0:  DEC SP
        LML A,#>VHI
        LDA M+
        STA NP
        LML SP,#>VLO
        LDA M+
        STA NS          ; (the place where the array's address is kept)
ELEM1:  LDA NS+         ; X = the array: the low half,
        LMP
        LDA M+
        STA XL
        LDA NS          ;   (which is 0 for an array of strings: what is at its place in this set of pages
        SUB #SSLOT      ;   is the stack of GOSUB and FOR)
        JNC ELEM6
ELEM15: LDA #HIP        ;   and the high one
        ADDS NP
        LDA NS+
        LMP
        LDA M+
        STA XH
        JZ  ELEM4
        LDA #0          ; Is T as much as the number of its elements, or more? (The borrow goes in
        SUB #1          ;   first, for them to be equal to count as well)
        LDA XL+
        LMP
        LDA M+
        SBB TL
        LDA XL+
        LMP
        INM
        LDA M+
        SBB TH
        JC  ELEMM
ELEM2:  LDA TL          ; T = X + 4 + 4 T: the first four bytes are stepped over. (2 T for a % array)
        ADDS TL
        LDA TH
        ADCS TH
        LDA NS
        SUB #WSLOT
        JC  ELEM25
        SUB #SSLOT-WSLOT
        JC  ELEM3
ELEM25: LDA TL
        ADDS TL
        LDA TH
        ADCS TH
ELEM3:  LDA XL
        ADDS TL
        LDA XH
        ADCS TH
        LDA #4
        ADDS TL
        LDA #0
        ADCS TH
        RET ELEMENT
        LOOSE
ELEM4:  LDA TL          ; it has not been made: make it with 0 to 10. (That leaves NP as it began)
        STA MT
        LDA TH
        STA MTH
        CALL MKARR
        LDA DIMF
        JNZ ELEM5
        LDA MT
        STA TL
        LDA MTH
        STA TH
        JMP ELEM1
        LOOSE
ELEM6:  STC XL,#0
        JMP ELEM15
        LOOSE
ELEM5:  STC DIMF,#0     ; DIM only wants it made
        RET ELEMENT
; T is too much for an array of one dimension, or this is one of several. A(i,j,k), of the sizes
; I, J and K, is element number i + I (j + J k). It is worked out from the inside, which
; is the last number: T = 0, and then for each size, T = T x the size + its number.
        LOOSE
ELEMM:  LDA DIMF
        JNZ E_DD        ; DIM, and it is there already
        LDA ARGC
        JZ  E_BS
        STA K           ; K is the number that is being looked at
        LDA #2          ; X = the array's third byte
        ADDS XL
        CALL GETX       ;   which must be as many commas
        XOR ARGC
        JNZ E_BS
        STC TL,#0,#0
ELEMM1: LDA K           ; W = the number. (They are just above the name, which is at SP now)
        ADD SP
        ADD #1
        CALL STKW
        LDA WL
        STA MT          ; It is kept in MT and MTH
        LDA WH
        STA MTH
        CALL GETX       ; W = the size
        STA WL
        CALL GETX
        STA WH
        LDA MT          ; the number must be less than that. (One below 0 is more than any size)
        SUB WL
        LDA MTH
        SBB WH
        JNC E_BS
        CALL UMUL       ; T = T x W + the number. (The array is there, so this is never too much)
        LDA PL
        ADD MT
        STA TL
        LDA PH
        ADC MTH
        STA TH
        DEC K
        JNN ELEMM1
        LDA XL          ; The elements start at the next multiple of 4, and ELEM2 adds 4 to X. X is
        AND #2          ;   3 or 1 past a multiple now, for it began 3 past one: 3 or 1 come off
        XOR #$FF
        ADDS XL
        LDA #$FF
        ADCS XH
        JMP ELEM2

; ---- T goes on EVAL's stack, at place N ----
        LOOSE
STKT:   LDA TL
        LML N,#>VLO
        STA M+
        LDA TH
        LML N,#>VHI
        STA M+
        LDA TX
        LML N,#>VX
        STA M+
        LDA TE
        LML N,#>VE
        STA M+
        RET STKT

; ---- W = the left side of an operator, off the stack, and T: both as whole numbers, but rounded down,
;      as AND, OR, XOR and NOT have them: -1.5 is -2 ----
        LOOSE
FLRWT:  CALL GETLEFT
        CALL TOFLR
        CALL SWAPWT
        CALL TOFLR
        CALL SWAPWT
        RET FLRWT
        LOOSE
TOFLR:  CALL FINT
        CALL TOINT
        RET TOFLR
; ---- T = TL and TH as a number without a sign, 0 to 65535. From 32768 up that is too big to be
;      whole, and it is made decimal: 0.1hhhhhhh llllllll 00000000 (binary) x 2^16, where hhhhhhhh
;      llllllll are its two bytes ----
        LOOSE
UNSGN:  STC TX,#0,#0
        LDA TH
        JNN UNSG9       ; below 32768: whole, as it is
        AND #$7F        ; (the first 1 goes, as in every decimal number)
        STA TX
        LDA TL
        STA TH
        STC TL,#0
        STC TE,#144     ; 128 + 16: 2^16
UNSG9:  RET UNSGN
; ---- T as an address, 0 to 65535, in TL and TH. One from 32768 up may also be written less 65536,
;      as in ROM bank 1: -1 is 65535 ----
        LOOSE
TOADR:  LDA TE
        JZ  TOAD9       ; whole: its two bytes are the address
        LDA TX
        JN  TOAD5       ; a decimal number less than 0: -32768 to -1
        CALL FTRUNC     ; FB1:FB0 = what is before its point, and A is not 0 if that is 65536 or more
        JNZ E_FC
        LDA FB0
        STA TL
        LDA FB1
        STA TH
        STC TX,#0,#0
        RET TOADR
        LOOSE
TOAD5:  CALL TOINT
TOAD9:  RET TOADR

; ---- W = the number in the variable at VP (not an array's element). Its L is at VP, and its X at
;      VP + $80; its H and E are the same places, HIP pages on ----
        LOOSE
LOADV:  LDA VPL
        STA NS
        LDA VPH
        STA NP
        LDA NS+         ; (MAR is now at NP, for LMP: the page)
        LMP
        LDA M+
        STA WL
        LDA NS+
        OR  #$80
        LMP
        LDA M+
        STA WX
        LDA #HIP
        ADDS NP
        LDA NS+
        LMP
        LDA M+
        STA WH
        LDA NS+
        OR  #$80
        LMP
        LDA M+
        STA WE
        RET LOADV

; ---- T = W + T. O_ADD does the same, written out where it is for speed ----
        LOOSE
ADDWT:  LDA WE
        OR  TE
        JNZ ADDW5       ; a decimal number: fbmath.asm adds them
        LDA WH          ; Two whole numbers. D's top bit: their signs differ, and then the sum
        XOR TH          ;   cannot be too big
        STA D
        LDA WL
        ADDS TL
        LDA WH
        ADCS TH
        XOR WH          ; the answer's sign is W's: it is right
        JNN ADDW9
        LDA D
        JN  ADDW9
        LDA TL          ; Too big: T as it was is the answer less W, and the two are added again
        SUB WL          ;   as decimal numbers
        STA TL
        LDA TH
        SBB WH
        STA TH
ADDW5:  CALL FADD
ADDW9:  RET ADDWT

; ---- W = the left side of an operator, off the stack: LEFTW, for those where 10 steps do not matter ----
        LOOSE
GETLEFT:
        LEFTW
        RET GETLEFT
; ---- W = the number on the stack at place A, as a whole number ----
STKW:   STA N
        LML A,#>VLO
        LDA M+
        STA WL
        LML N,#>VHI
        LDA M+
        STA WH
        LML N,#>VX
        LDA M+
        STA WX
        LML N,#>VE
        LDA M+
        STA WE
        JZ  STKW9       ; whole already
        CALL SWAPWT     ; (TOINT does T)
        CALL TOINT
        CALL SWAPWT
STKW9:  RET STKW

; ============================================================
;  The decimal numbers' arithmetic. It is at the end because DISP can reach only the lower 8K
;  of the ROM, and everything that DISP jumps to must be there
; ============================================================
        INCLUDE fbmath.asm
