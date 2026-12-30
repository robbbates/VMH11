; BASIC for VMH11. ROM bank 1.
;
; docs/basic.md is the manual, and says how this works inside. In short:
;
;   A typed line is "crunched": spaces go, each keyword becomes one byte from $80 up
;   (a token), each number becomes NUMTOK and its two bytes, and each string becomes a
;   quote, its length, and its characters. A line with a number in front is stored. Any
;   other is run where it stands.
;
;   A stored line is  length, number low, number high, the crunched text, 0.
;   The program is those, one after another, and then a 0 where the next length would be.
;
;   TP points at the place in the text that is being run, and C holds the byte there.
;
;   The instructions are in docs/cheat-sheet.md. Five habits of this source:
;     ADDS X is A = A + X, with the sum put back in X as well. ADCS, SUBS, SBBS, ORS are its like.
;     INC X and DEC X leave the new value in A too, and leave the carry alone.
;     LDA X+ is a register, and leaves MAR on the cell after it. If that cell is X's high half,
;       LMP then points MAR where X points: MAR's high half from the cell, its low half from A.
;     LML X,#>PAGE points MAR at place X of a page. Whatever can be a table with one byte for each
;       X is one here: an address or a number is two such tables, its low bytes and its high ones.
;     DISP jumps to the place that the RAM byte at MAR names. What is jumped to stands at a PLACE.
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
CSP     = $21           ; how many bytes GOSUB and FOR have in use: 5 and 12 each (see S_FOR)
LIML    = $22           ; LIM: where a FOR ends
LIMH    = $23
QUOTE   = $24           ; typing: 1 inside quotes
SL      = $25           ; S: where COPY reads
SH      = $26
EL      = $27           ; E: where COPY stops reading
EH      = $28
ZL      = $29           ; Z: kept across a COPY
ZH      = $2A
KPL     = $2B           ; the place in the keyword table
K       = $2D           ; a token
MISS    = $2E           ; LIST: 1 after REM and DATA: the rest of the line is plain text
LNF     = $2F           ; crunching: the line started with a number
PF      = $30           ; PRINT: 1 if the last thing was ; or ,
PSPC    = $31           ; LIST: a space is owed before the next thing
LAST    = $32           ; LIST: the last character printed
SGN     = $33           ; signs, for dividing and for INPUT
SQ      = $34
BP      = $35           ; NUMDIG: where the first digit is
D2      = $36           ; scratch that EVAL and UDIV leave alone
DIGITS  = $37           ; $37 to $3B: the digits of a number being printed
BUFEND  = $3C
CNTL    = $3D           ; where CONT carries on: TP, and CUR. No CONT if TP's high byte is 0
CNTH    = $3E
CNCL    = $3F
HBL     = $40           ; HB: the bottom of the arrays and string variables, which grow down
HBH     = $41
VK      = $42           ; what kind of variable GETVAR found: 0 a number, 1 a string
ARGC    = $43           ; how many commas a function's brackets held
ATYP    = $44           ; 1 if the first thing in those brackets was a string
SLEN    = $45           ; a string's length
SS      = $46           ; where a piece of a string starts,
SC      = $47           ;   and how long it is
RDM     = $48           ; 1 while READ is using INPUT's code
DLL     = $49           ; DL: the DATA line READ is in. None if its high byte is 0
DLH     = $4A
DSI     = $4B           ; and how far along its values READ has got
WCL     = $4C           ; counts while a line is waited for: RANDOMIZE starts RND from it
NM      = $4D           ; crunching: where a name's second character would go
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
        RETURNS $64,$9F
TSK     = $A0           ; the page the next string that is made will go in: TMPPG to TMPPG+7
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
VLO     = $0400         ; the stack of an expression: values' low halves,
VHI     = $0500         ;   their high halves,
VOP     = $0600         ;   and operators. SP is the place in all three
KWTAB   = $0700         ; the keywords. They have to fit in this one page: they take 233 bytes of it
SDBUF   = $0800         ; the card: a sector, two pages long. Its two bytes of checksum
SCR     = $0A00         ;   run on into SCR: scratch, for storing through a pointer
SDNAME  = LBUF          ; the card: a file's name is put in LBUF, from its second byte
; The variables have two sets of 37 pages. A name's page goes by its second character: first the
; page of the names that have none, then ten for the digits, and then twenty-six for the letters.
; Its place in the page goes by its first letter. In the first set are the low halves, and in the
; same place HIP pages on are the high ones:
;       $21 to $3A      (letter-$20) the page a string variable lives in, 0 for none. First set only
;       $41 to $5A      (letter)     a number
;       $61 to $7A      (letter+$20) the address of an array, 0 for none
; CLEAR makes all of that 0. Places $80 up are for the tables below: one page's upper half each.
VARPG   = $0B
HIP     = 37
VLOW    = $0B00         ; the page of the numbers with names of one letter, low halves
VHIGH   = $3000         ;   and high halves
FMK     = $0B80         ; The GOSUB and FOR stack: the byte that DISP jumps by for a NEXT,
FVL     = $0C80         ;   the variable: its place (see FCODE). $80 here is a GOSUB, and $FF the bottom
FVH     = $0D80         ;   and its page,
FLL     = $0E80         ;   the limit, with its top bit turned over
FLH     = $0F80
FSL     = $1080         ;   the step,
FSH     = $1180
FTL     = $1280         ;   and TP and CURL, to go back to
FTH     = $1380
FCL     = $1480
LNLO    = $1580         ; Where 128 lines were found, for GOTO and GOSUB. A line's place goes by the
LNHI    = $1680         ;   low 7 bits of its number. 0 in LNHI is none
; Five tables with a byte for each character or token, or for each operator
OPTAB   = $5500         ; what it is after a value: see there, in START
OPND    = $5600         ; where to go if it comes where a value must
STAB    = $5700         ; where to go if it starts a statement
OPJN    = $5800         ; the operators: where to go to do one with a number on its right,
OPJS    = $5900         ;   or a string
TMPPG   = $5A           ; $5A00 to $61FF: eight pages for strings being made, used as a stack
PROG    = $6200         ; the program, growing up
MID     = $B000         ; when a line goes in, the lines after it wait here
HEAP    = $FE00         ; the arrays grow down from here, as far as MID. So do the string
                        ;   variables: each takes a whole page when it is first given a
                        ;   value. Its length is the page's first byte, and its characters
                        ;   follow. So a string never moves, and nothing is ever tidied up

; A string value is the address of its length. Its characters follow. It may be in the
; program's text, in a string variable's page, or in one of the eight pages at TMPPG.
; (A string variable that has no page yet is the 0 that says so: no characters.)

NUMTOK  = 1             ; in crunched text: a number follows, low byte then high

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
FNC     = $85           ;   a function's: 15 of them, in the order of their tokens,
CN      = $94           ;   a comma in a function's brackets, with a number on its left
CS      = $95           ;   or a string,
BOT     = $96           ;   and the bottom: nothing is waiting
XORI    = $97           ; the operators, as they are read
ORI     = $A4
ANDI    = $B1
NOTW    = $BE           ; (NOT only waits)
RELI    = $BE           ; a comparison: this and 1 if less makes it true, 2 if equal does, and 4 if
ADDI    = $D1           ;   greater. + is this, and - the next
MODI    = $DF
MULI    = $EC           ; * is this, and / the next
NEGF    = $FA           ; (a minus sign in front only waits)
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
        WAYS EV_NUM,EV_VAR,EV_STR,EV_PAR,EV_NEG,EV_NOT,EV_FN,EV_INKEY,E_SN
        DISP
        ENDM
        MACRO DOOPN             ; do the operator that is waiting. T, its right side, is a number
        LML OP,#>OPJN
        WAYS EV_END,EV_CLOSE,O_ARR,O_COMMA,O_XOR,O_OR,O_AND,O_NOT
        WAYS O_LT,O_EQ,O_GT,O_LE,O_GE,O_NE,O_ADD,O_SUB,O_MUL,O_DIV,O_NEG
        WAYS F_ABS,F_SGN,F_RND,F_PEEK,F_FRE,F_SQR,F_CHR,F_STR,FN_SN,FN_TM,E_TM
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
        MACRO LEFTW             ; W = the left side
        LEFTLO
        STA WL
        LEFTHI
        STA WH
        ENDM

; A jump inside a page is a step quicker than one to another page. So what is jumped to from many places
; stands in several pages, written out again or as a jump to the first. The assembler takes the one that is
; in the page of the jump.
        TWINS EV_PUSH,EV_PUSH1
        TWINS DONEN,DONEN1,DONEN2
        TWINS E_TM,E_TM1,E_TM2
        TWINS READY,READY1


; ============================================================
;  The order of this file: the statement loop first, for it to lie in one page with its jumps. Then
;  expressions, the operators, and the statements GOTO to NEXT. Then lines and variables, functions,
;  the other statements, LIST, errors, and the card. Every place that DISP jumps to must be in the
;  lower 8K. At the end is what needs no places: power-on, the prompt, and characters in and out.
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
        WAYS S_PRINT,S_LET,S_GOTO,S_GOSUB,S_IF,S_INPUT,READY,S_REM
        WAYS S_RUN,S_LIST,S_NEW,S_CLEAR,S_RETURN,S_FOR,S_NEXT,S_DIM
        WAYS S_STOP,S_CONT,S_READ,S_RESTORE,S_ON,S_CLS,S_LOCATE,S_POKE
        WAYS S_PAUSE,S_RANDOM,S_LINE,S_TRON,S_TROFF,S_SAVE,S_LOAD,S_FILES,S_KILL,E_SN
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
READY1: JMP READY=      ; (near by, for the jumps in this page to be short: see TWINS)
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
        JNZ LETS
        LDA VT
        JNZ E_TM        ; a number for a number,
        LDA VPH         ; (STOREV, written out: through a pointer, see COPY)
        LML VPL,#>SCR
        STA M+
        STA M+
        LDA TL
        LML VPL,#>SCR
        LMH M+
        STA M+
        LDA VPH
        JNN LETV2
        LDA TH          ; an array's element: the high half comes next
        LML VPL,#>SCR
        INM
        LMH M+
        STA M+
        JMP ENDST
LETV2:  ADD #HIP        ; another number: it is in the other set of pages
        LML VPL,#>SCR
        STA M+
        LDA TH
        LML VPL,#>SCR
        LMH M+
        STA M+
        JMP ENDST
LETS:   LDA VT
        JZ  E_TM        ;   and a string for a string
        LDA VPH         ; copy it into the variable's page
        STA YH
        LDM YL
        STI #1
        CALL APPSTR/APPT
        CALL FINSTR,ENDST

TRACE:  LDA TPH         ; [ the number ], if it has one: a line typed to run at once has none
        XOR #>TBUF
        JZ  STMT
        LDA #'['
        CALL EMIT
        CALL PLINE
        LDA #']'
        CALL EMIT,STMT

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
EVAL:   LDM TSK         ; no strings have been made yet: the first will go in the first page
        STI #TMPPG
        LDM OP          ; nothing waits
        STI #BOT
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
        LDA OP
        SUB PND
        JC  EV_PUSH
        DOOPN
EV_VAR3:
        LDM NP
        STI #VARPG
        SUB #3
        JC  EV_VAR6     ; $ or a bracket
        ADD #3          ; a second character. It says which page
        STA NP
        FETCHA EV_VAR4
EV_VAR4:
        FETCHB
        LML A,#>OPTAB
        LDA M+
        STA PND
        SUB #3
        JC  EV_VAR6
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
        LDA PND
        JMP EV_NUM8
EV_VAR6:
        ADD #1
        JZ  EV_ARR      ; (2, less 3 and with 1 added)
; ---- a string variable: its page is noted at the letter - $20 ----
        LDA NS
        SUB #$20
        STA TL
        LDA NP
        STA TH
        LDA TL+
        LMP
        LDA M+
        JZ  EV_STR7     ; It has none yet. But the note is itself a 0, which is what a string of no
        STA TH          ;   characters starts with: so T is right as it is
        LDM TL
        STI #0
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
; ---- as EV_PUSH, for a string ----
EV_PUSHS:
        LDA TL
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
        LDA YH
        STA TH
        LDM TL
        STI #0
        JMP EV_STR7
; ---- an array: its name is on the stack while its number is worked out ----
EV_ARR: LDA NS
        LML SP,#>VLO
        STA M+
        LDA NP
        LML SP,#>VHI
        STA M+
        LDA #ARB
        JMP EV_WAIT
; ---- a function ----
        PLACE
EV_FN:  STA N
        FETCHA EV_FN1
EV_FN1: FETCHB
        SUB #'('
        JNZ E_SN        ; (a function must have its bracket)
        LDA N
        SUB #T_LEN-FNC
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
        LML A,#>VOP
        LDA M+
        STA OP
        JMP EV_STR7

; ---- Something else than a closing bracket has come. A comma waits, with T on the stack, until the
;      bracket closes ----
WAITN:  LDA #CN-STR
        JMP WAIT1
WAITS:  LDA #CS-STR
WAIT1:  STA D
        LDA PND
        SUB #COMMA
        JNZ E_SN        ; the expression ends inside a bracket
        LDA D
        STA PND
        JMP EV_PUSHS

; ---- W = the number at C, which is NUMTOK, and step over it ----
GETCON: CALL ADV
        STA WL
        CALL ADV
        STA WH
        CALL ADV
        RET GETCON

; ---- an expression that must be a number, and a closing bracket after it ----
EVALP:  CALL EVALN
        LDA #')'
        CALL EXPECT
        RET EVALP
; ---- the character in A must be next, and after it an expression that must be a number.
;      XEVAL/XCOMMA: the character is a comma ----
XCOMMA: LDA #','
XEVAL:  CALL EXPECT
        CALL EVALN
        RET XEVAL
; ---- an expression that must be a number ----
EVALN:  CALL EVAL
        LDA VT
        JNZ E_TM
        RET EVALN

; ============================================================
;  The operators. On the stack is the left side, and T is the right side and then the answer.
; ============================================================
        PLACE
O_ADD:  LEFTLO
        ADDS TL
        LEFTHI
        ADCS TH
        DONE
        DOOPN
        PLACE
O_SUB:  LEFTLO
        SUBS TL
        LEFTHI
        SBBS TH
; ---- an operator is done: the one before it comes off the stack ----
DONEN:  DONE
        DOOPN
EV_PUSH1:                       ; (EV_PUSH again, near by: see TWINS)
        PUSHT
        FETCHA EV_PSH2
EV_PSH2:
        LMP
        LDA M+
        OPERAND
; ---- * : P = W x T, a bit of T at a time ----
        PLACE
O_MUL:  LEFTW
        LDM PL
        STI #0
        STI #0
        LDA TH          ; If T is below 0, turn both signs over: the answer is the same, and a small
        JNN MUL0        ;   T needs fewer turns
        NEGATE TL,TH
        NEGATE WL,WH
MUL0:   LDA TH          ; A loop for a T below 256 is enough, most of the time
        JZ  MULS
        LDA WH          ; It is W that is below 256: change them over
        JNZ MUL1
        LDA TH
        STA WH
        LDA TL
        STA D
        LDA WL
        STA TL
        LDA D
        STA WL
        JMP MULS
MUL1:   LDA TH          ; shift T right; its lowest bit falls into carry
        ADD #0          ;   (adding 0 clears carry)
        SHR A
        STA TH
        LDA TL
        SHR A
        STA TL
        JNC MUL2
        LDA WL          ; that bit was 1: P = P + W
        ADDS PL
        LDA WH
        ADCS PH
MUL2:   LDA WL          ; W = 2 W
        ADDS WL
        LDA WH
        ADCS WH
        LDA TL
        OR  TH
        JNZ MUL1        ; until T has no bits left
MUL9:   LDA PL
        STA TL
        LDA PH
        STA TH
        JMP DONEN
MULS:   LDA TL          ; The same loop, for a T below 256. (T = 0: P is 0 already)
        JZ  MUL9
MULS1:  LDA TL          ; shift its low byte right,
        ADD #0
        SHR A
        STA TL
        JNC MULS2
MULS3:  LDA WL          ;   P = P + W if a 1 fell out. The last bit left in T is a 1,
        ADDS PL
        LDA WH
        ADCS PH
        LDA TL          ;   so this is the only place where T can have become 0
        JZ  MUL9
        LDA WL          ;   W = 2 W
        ADDS WL
        LDA WH
        ADCS WH
        JMP MULS1
MULS2:  LDA WL          ;   (the same, for a 0 that fell out. A 0 or two more often follow)
        ADDS WL
        LDA WH
        ADCS WH
        LDA TL
        ADD #0
        SHR A
        STA TL
        JNC MULS2
        JMP MULS3

; ---- / and MOD: towards 0, and a remainder has the left side's sign. The signs come off both sides
;      first. SGN's top bit is the left side's, and SQ's is on if the two differ ----
        PLACE
O_DIV:  LDA TL          ; (both come here, and OP says which it is)
        OR  TH
        JZ  E_DZ
        LEFTW
        STA SGN         ; (A is WH)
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
        LDA TL          ; 2, 4, 8 and so on up to 128 have one bit on: taking 1 away turns that off
        SUB #1          ;   and all the bits below it on
        STA D
        AND TL
        JNZ DIV5
        LDA OP
        SUB #MODI+NL
        JNZ DIV3
        LDA D           ; MOD: and those bits are the remainder's
        AND WL
        STA TL
        LDM TH
        STI #0
        JMP DIVR1
DIV3:   LDA TL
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
DIV5:   CALL UDIV/UDIVT ; W = W / T, and P = what is left
        LDA OP
        SUB #MODI+NL
        JNZ DIVQ
        LDA PL
        STA TL
        LDA PH
        STA TH
DIVR1:  LDA SGN
        JNN DONEN
        JMP O_NEGT
DIVQ:   LDA WL          ; / : T = W, with its sign
        STA TL
        LDA WH
        STA TH
        LDA SQ
        JNN DONEN
O_NEGT: NEGATE TL,TH
        JMP DONEN

DONEN1: DONE            ; (DONEN again, near by: see TWINS)
        DOOPN
; ---- The comparisons. True is -1, and false is 0. With their top bits turned over, numbers with a
;      sign compare as numbers without ----
        MACRO TURNT             ; T's top bit
        LDA #$80
        XORS TH
        ENDM
        PLACE
O_LT:   TURNT
        LEFTLO
        SUB TL
        LEFTHI
        XOR #$80
        SBB TH
        JC  TRUE        ; the left side is less than T
FALSE:  LDM TL
        STI #0
        LDM TH
        STI #0
        JMP DONEN
        PLACE
O_GE:   TURNT
        LEFTLO
        SUB TL
        LEFTHI
        XOR #$80
        SBB TH
        JC  FALSE
TRUE:   LDM TL
        STI #$FF
        LDM TH
        STI #$FF
        JMP DONEN
        PLACE
O_LE:   TURNT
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
O_GT:   TURNT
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
O_EQ:   LEFTLO
        XOR TL
        JNZ FALSE
        LEFTHI
        XOR TH
        JNZ FALSE
        JMP TRUE
        PLACE
O_NE:   LEFTLO
        XOR TL
        JNZ TRUE
        LEFTHI
        XOR TH
        JNZ TRUE
        JMP FALSE

DONEN2: DONE            ; (and once more)
        DOOPN
        PLACE
O_AND:  LEFTLO
        AND TL
        STA TL
        LEFTHI
        AND TH
        STA TH
        JMP DONEN
        PLACE
O_OR:   LEFTLO
        ORS TL
        LEFTHI
        ORS TH
        JMP DONEN
        PLACE
O_XOR:  LEFTLO
        XORS TL
        LEFTHI
        XORS TH
        JMP DONEN
        PLACE
O_NOT:  LDA #$FF
        XORS TL
        LDA #$FF
        XORS TH
        DEC SP          ; (nothing on the left)
        JMP DONEN
        PLACE
O_NEG:  DEC SP          ; (nothing on the left)
        JMP O_NEGT

; ---- One byte through a division (UDIV, below, has the rest): WL = P and then WL's eight bits,
;      divided by V, for a V below 256. PL = the remainder ----
DIV8:   LDM D           ; D counts the turns: up to 0, for INC D is 1 step less than DEC D
        STI #-8
DIV81:  LDA WL          ; shift WL left. Its top bit goes into P, and a 0 comes in below
        ADDS WL
        LDA PL
        ADC A
        STA PL
        JC  DIV84       ; P has a ninth bit: V fits for sure
        SUB VL
        JC  DIV83       ; it does not fit: P stays as it was stored
DIV82:  STA PL          ; it fits: take it out, and count it in the bit that came in
        INC WL
DIV83:  INC D
        JNZ DIV81
        RET DIV8
DIV84:  SUB VL          ; (the ninth bit is not in A, and need not be: what is left is below 256)
        JMP DIV82

; ---- W = W / T, P = the remainder, all without signs. It is done as on paper, a byte of W at a time:
;      DIV8 takes one through, eight bits, and what is left over goes on to the next ----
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

NEGT:   NEGATE TL,TH    ; T = 0 - T, and W = 0 - W, where there is no hurry
        RET NEGT
NEGW:   NEGATE WL,WH
        RET NEGW

; ---- string + string ----
        PLACE
OS_ADD: LEFTW           ; W = the left side
        LDA WH          ; Is it in one of the eight pages? Then the answer is made in that same
        SUB #TMPPG      ;   page, and every page after it is free again: what was in them has
        SUB #8          ;   been used, or is the right side, which is read before anything new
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
CAT1:   CALL NEWSTR
        LDA WL
        STA XL
        LDA WH
        STA XH
        CALL APPSTR
CAT2:   CALL APPSTR/APPT
        CALL FINSTR
        LDA YH
        STA TH
        LDM TL
        STI #0
        LML SP,#>VOP    ; T is a string: DONEN for that
        LDA M+
        STA OP
        SUB PND
        JC  EV_PUSHS
        DOOPS

; ---- compare two strings: character by character, and the shorter is less ----
        PLACE
OS_REL: LEFTW           ; the left one goes to X and N: its first character, and its length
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
RELS6:  LDA #2          ; the same
        JMP RELS8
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
        OR  #$80
        STA D2          ; D2 = the line's place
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
E_TM2:  JMP E_TM=        ; (see TWINS)
GOTO1:  CALL EVAL       ; (EVALN, written out)
        LDA VT
        JNZ E_TM
        JMP GOTO2

; ---- IF ----
        PLACE
S_IF:   CALL EVAL       ; (EVALN, written out)
        LDA VT
        JNZ E_TM
        LDA TL
        OR  TH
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
IFELSE: LDM D2
        STI #0
        LDA C
IFE1:   JZ  NEXTLN      ; the end of the line: there is no ELSE
        JN  IFETOK
        SUB #'"'+1
        JNC IFE2        ; most characters are above the two that matter
        ADD #1
        JZ  IFESTR
        ADD #'"'-NUMTOK
        JZ  IFENUM
IFE2:   FETCHA IFE25
IFE25:  FETCHB
        JMP IFE1
IFENUM: LDA #2          ; a number: step over its two bytes
        JMP IFESKP
IFESTR: CALL ADV        ; a string: step over its characters
IFESKP: ADDS TPL
        JNC IFE2
        INC TPH
        JMP IFE2
IFETOK: XOR #T_IF
        JZ  IFEIF
        LDA C
        SUB #T_REM      ; (REM or DATA,
        SUB #2
        JC  S_REM
        JNZ IFE2
        LDA D2          ;   or ELSE, whose token comes after theirs)
        JZ  IFE3
        DEC D2
        JMP IFE2
IFEIF:  INC D2
        JMP IFE2
IFE3:   CALL ADV,IF2    ; ours: carry on after it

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
; Both keep what they need on one stack, nine bytes for each that is open, and each of the nine is
; in a page of its own (FMK to FCL). FSP is the newest one's place in all of them: $80 is
; the bottom.
;
; The room is counted as it always was, in CSP: 5 for a GOSUB and 12 for a FOR, and an error when
; that has reached 232. So as many can be open as there ever could.
;
; ---- GOSUB ----
        PLACE
S_GOSUB:
        LINENUM GOSUB1,GOSUB3
GOSUB3: LDA #3          ; RETURN comes back to after the number
        ADDS TPL
        JNC GOSUB2
        INC TPH
GOSUB2: LDA CSP
        SUB #232
        JNC E_OM        ; the stack is full
        LDA #5
        ADDS CSP
        INC FSP
        LML A,#>FMK     ; (a NEXT that meets this has no FOR)
        STI #@E_NF
        LML FSP,#>FVL
        STI #$80
        TEXTKEEP
        JMP GOTO2       ; and then as GOTO
GOSUB1: CALL EVAL
        LDA VT
        JNZ E_TM
        JMP GOSUB2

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

; ---- RETURN ----
        PLACE
S_RETURN:
        LML FSP,#>FVL
        LDA M+
        JNN RETN2       ; a FOR: it is forgotten
        ADD A
        JNZ E_RG        ; the bottom
        TEXTBACK
        LDA #-5
        ADDS CSP
        DEC FSP
        JMP RESUME
RETN2:  LDA #-12
        ADDS CSP
        DEC FSP
        JMP S_RETURN

; ---- FOR ----
        PLACE
S_FOR:  CALL GETVAR
        LDA VPH
        JN  E_SN        ; (an array's element will not do, nor a string)
        LDA C
        XOR #'='
        JNZ E_SN
        FETCHA FOR02
FOR02:  FETCHB
        CALL EVAL
        LDA VT
        JNZ E_TM
        CALL STOREV
        LDA C
        XOR #T_TO
        JNZ E_SN
        FETCHA FOR03
FOR03:  FETCHB
        CALL EVAL
        LDA VT
        JNZ E_TM
        LDA TL
        STA LIML
        LDA TH          ; (a number with its top bit turned over compares as one without a sign)
        XOR #$80
        STA LIMH
        LDM TL          ; the step is 1 unless STEP says otherwise
        STI #1
        STI #0
        LDA C
        XOR #T_STEP
        JNZ FOR1
        FETCHA FOR01
FOR01:  FETCHB
        CALL EVAL
        LDA VT
        JNZ E_TM
FOR1:   CALL FCODE      ; (VPL is now the variable's code)
        LDA FSP         ; A FOR with this variable that is still open is forgotten, with any
        STA N           ;   opened after it. Look down the stack as far as the last GOSUB
        LDM D2
        STI #0
FOR2:   LML N,#>FVL
        LDA M+
        JN  FOR4        ; a GOSUB, or the bottom
        XOR VPL
        STA D
        LDA D2          ; (D2 = the room that those down to this one take)
        ADD #12
        STA D2
        DEC N
        LML A,#>FVH
        INM
        LDA M+
        XOR VPH
        OR  D
        JNZ FOR2
        LDA N           ; the same variable: the stack is cut back to under it
        STA FSP
        LDA CSP
        SUB D2
        STA CSP
FOR4:   LDA CSP
        SUB #232
        JNC E_OM        ; the stack is full
        LDA #12
        ADDS CSP
        INC FSP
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
        LDA TL
        LML FSP,#>FSL
        STA M+
        LDA TH
        LML FSP,#>FSH
        STA M+
        TEXTKEEP
        LDA TH          ; Which NEXT is for it? NEXTUP is quick, but is only for a name of one
        JN  FOR5        ;   letter, and to count up. NEXTANY does all of them
        LDA VPH
        XOR #VARPG
        JNZ FOR5
        LML FSP,#>FMK
        STI #@NEXTUP
        JMP ENDST
FOR5:   LML FSP,#>FMK
        STI #@NEXTANY
        JMP ENDST

; ---- The code by which a FOR and its NEXT name a variable: its page, and its place in that. $20 is
;      added to the place if the name has a second character: then the place alone tells a name of
;      one letter from all others ----
FCODE:  LDA VPH
        XOR #VARPG
        JZ  FCODE1
        LDA VPL
        OR  #$20
        STA VPL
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
        WAYS NEXTUP,NEXTANY,E_NF
        DISP
NEXT4:  LML FSP,#>FVL   ; NEXT with no name is for the newest
        LDA M+
        STA YL
        JMP NEXT3
NEXT5:  LML FSP,#>FVL   ; no: it is forgotten, and the one before it may be
        LDA M+
        JN  E_NF        ; (a GOSUB, or the bottom)
        LDA #-12
        ADDS CSP
        DEC FSP
        JMP NEXT2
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
        LDA #-12
        ADDS CSP
        DEC FSP
        JMP NEXT7

; ---- NEXT for a step up, and a variable whose place, YL, is in the first page. The variable's high
;      half has its top bit turned over for the sum. Then numbers from -32768 to 32767 are 0 to
;      65535, and a sum that goes past the top is one with a carry ----
        PLACE
NEXTUP: LML YL,#>VLOW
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
        JC  NEXTX       ; past 32767: the loop is over
        LML FSP,#>FLL   ; and so it is if the limit is less than the variable now
        LDA M+
        SUB TL
        LML FSP,#>FLH
        LDA M+
        SBB D
        JC  NEXTX
NEXTGO: TEXTBACK        ; round again, from after the FOR
        LDA TPL+
        LMP
        LDA M+
        STA C
        JMP ENDST
NEXTX:  LDA #-12        ; the loop is over: the FOR is forgotten
        ADDS CSP
        DEC FSP
        LDA C
        SUB #','
        JNZ ENDST
        CALL ADV,S_NEXT ; NEXT I,J

; ---- NEXT for any other. It is the same, but STOREV does the storing, and a step down
;      stops at the other end ----
        PLACE
NEXTANY:
        LML FSP,#>FVL   ; VP = the variable
        LDA M+
        AND #$5F        ; (without FCODE's $20)
        STA VPL
        STA NS
        LML FSP,#>FVH
        LDA M+
        STA VPH
        STA NP
        LDA NS+
        LMP
        LDA M+
        LML FSP,#>FSL
        ADD M+
        STA TL
        LDA #0          ; the carry waits in D2,
        ADC #0
        STA D2
        LDA #HIP
        ADDS NP
        LDA NS+
        LMP
        LDA M+
        XOR #$80
        STA N
        LDA D2          ;   and comes back
        ADD #-1
        LDA N
        LML FSP,#>FSH
        ADC M+
        STA D
        XOR #$80
        STA TH
        LDA #0
        ADC #0
        STA D2
        CALL STOREV
        LML FSP,#>FSH
        LDA M+
        JN  NEXTA2
        LDA D2          ; counting up: over if there was a carry, or the limit is less than it
        JNZ NEXTX
        LML FSP,#>FLL
        LDA M+
        SUB TL
        LML FSP,#>FLH
        LDA M+
        SBB D
        JC  NEXTX
        JMP NEXTGO
NEXTA2: LDA D2          ; counting down: over if there was no carry (it went past -32768), or if it is
        JZ  NEXTX       ;   less than the limit
        LDA TL
        LML FSP,#>FLL
        SUB M+
        LDA D
        LML FSP,#>FLH
        SBB M+
        JC  NEXTX
        JMP NEXTGO

; ---- copy from S to Y, until S reaches E ----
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
COPY4:  RET COPY

; ---- find the line whose number is T. X = it, or the first line with a higher number,
;      or the end. A = 0 if it was found ----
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
FIND2:  OR  D           ; 0 if the two numbers are the same
        RET FINDLN
FIND3:  LDA #1
        RET FINDLN

; ---- CLEAR: every variable is 0 ----
        PLACE
S_CLEAR:
        CALL CLEAR,ENDST
CLEAR:  LDM CSP         ; no GOSUB or FOR is open,
        STI #0
        LDM FSP
        STI #$80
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
CLEAR2: LDA N
        LMH A
        LML #$21
        LDA #15         ; ($21 to $7A: 15 times six)
CLEAR3: STI #0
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
        RET CLEAR

; ============================================================
;  Variables
; ============================================================
; ---- a name is at C, and its first letter has been looked at already. NS = its place, NP = its
;      page, and C = what comes after it. A = 1 if that is a $, 2 if it is a bracket, else 0.
;      NAME/NAME1: the first letter is in NS already, and stepped over ----
NAME:   LDA C
        STA NS
        CALL ADV
NAME1:  LDM NP
        STI #VARPG
        LML C,#>OPTAB
        LDA M+
        JN  NAME8       ; the name is over
        SUB #3
        JC  NAME9       ; $ or a bracket
        ADD #3          ; a second character: it says which page
        STA NP
        FETCHA NAME2
NAME2:  FETCHB
        LML C,#>OPTAB
        LDA M+
        SUB #3
        JC  NAME9
NAME8:  LDA #0
        RET NAME
NAME9:  ADD #3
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
        LDA NS          ; a number
        STA VPL
        LDA NP
        STA VPH
GETV8:  LDM VK
        STI #0
        RET GETVAR
GETV2:  XOR #1
        JNZ GETVA
; A string variable. In the first set of pages is the page that the string lives in. If that is 0
; it has none yet, and takes one now.
        LDA #-$20
        ADDS NS
        LDA NS+
        LMP
        LDA M+
        JNZ GETVS1
        DEC HBH         ; The arrays' bottom goes down to the start of the page below it, and
        SUB #>MID+1     ;   that page is the string's
        JC  E_OM        ; no room
        LDM HBL
        STI #0
        LDA NP          ; note which page it is. (Through a pointer: see COPY.)
        LML NS,#>SCR
        STA M+
        LDA HBH
        LML NS,#>SCR
        LMH M+
        STA M+
        LDA HBH         ; and it has no characters yet
        LMH A
        LML #0
        STI #0
        LDA HBH
GETVS1: STA VPH
        LDM VK
        STI #1
        CALL ADV
        RET GETVAR
; An array's element. EVAL may meet other names, so this one has to wait somewhere safe while the
; number in the brackets is worked out: on EVAL's own stack, which is empty now.
GETVA:  LDA NS
        LML SP,#>VLO
        STA M+
        LDA NP
        LML SP,#>VHI
        STA M+
        INC SP
        FETCHA GETVA1
GETVA1: FETCHB
        CALL EVAL       ; (EVALP, written out)
        LDA VT
        JNZ E_TM
        LDA C
        XOR #')'
        JNZ E_SN
        FETCHA GETVA2
GETVA2: FETCHB
        CALL ELEMENT
        LDA TL
        STA VPL
        LDA TH
        STA VPH
        JMP GETV8

; ---- store T in the variable VP points at ----
STOREV: LDA VPH         ; (through a pointer: see COPY)
        LML VPL,#>SCR
        STA M+
        STA M+
        LDA TL
        LML VPL,#>SCR
        LMH M+
        STA M+
        LDA VPH
        JNN STOV1
        LDA TH          ; an array's element: the high half comes next
        LML VPL,#>SCR
        INM
        LMH M+
        STA M+
        RET STOREV
STOV1:  ADD #HIP        ; another number: it is in the other set of pages
        LML VPL,#>SCR
        STA M+
        LDA TH
        LML VPL,#>SCR
        LMH M+
        STA M+
        RET STOREV

; ---- The number of an array's element is in T, and the array's name is on EVAL's stack: take it off,
;      and T = the element's address ----
; At the name's place, $20 up, is the array's address, or 0. An array is the highest number
; it has, and then the elements, two bytes each.
ELEMENT:
        DEC SP
        LML A,#>VHI
        LDA M+
        STA NP
        LML SP,#>VLO
        LDA M+
        ADD #$20
        STA NS
ELEM1:  LDA NS+         ; X = the array: the low half,
        LMP
        LDA M+
        STA XL
        LDA #HIP        ;   and the high one
        ADDS NP
        LDA NS+
        LMP
        LDA M+
        STA XH
        JZ  ELEM4
        LDA XL+         ; is T more than the highest number it has?
        LMP
        LDA M+
        SUB TL
        LDA XL+
        LMP
        INM
        LDA M+
        SBB TH
        JC  E_BS
        INC TL          ; T = X + 2 (T + 1): the first two bytes are stepped over
        JNZ ELEM2
        INC TH
ELEM2:  LDA TL
        ADDS TL
        LDA TH
        ADCS TH
        LDA XL
        ADDS TL
        LDA XH
        ADCS TH
        RET ELEMENT
ELEM4:  LDA #-HIP       ; it has not been made: make it with 0 to 10
        ADDS NP
        LDA TL
        STA WL
        LDA TH
        STA WH
        LDM TL
        STI #10
        STI #0
        CALL MKARR
        LDA WL
        STA TL
        LDA WH
        STA TH
        JMP ELEM1

; ---- make the array whose address belongs at NS in page NP, with elements 0 to T.
;      It is: the highest element's number, and then two bytes an element ----
MKARR:  LDA TL          ; P = how many bytes it takes: 2 T + 2 for the elements, and 2
        ADD A           ;   for the highest element's number in front
        STA PL
        LDA TH
        ADC A
        STA PH
        LDA #4
        ADDS PL
        LDA #0
        ADCS PH
        JC  E_OM
        LDA HBL         ; the arrays grow down: HB = HB - P
        SUB PL
        STA HBL
        LDA HBH
        SBB PH
        STA HBH
        JC  E_OM
        SUB #>MID
        JC  E_OM        ; no room
        LDA NP          ; the array's address is noted at its name's place. (Through a
        LML NS,#>SCR    ;   pointer: see COPY)
        STA M+
        LDA HBL
        STA XL          ; (and X = the array)
        LML NS,#>SCR
        LMH M+
        STA M+
        LDA NP
        ADD #HIP
        LML NS,#>SCR
        STA M+
        LDA HBH
        STA XH
        LML NS,#>SCR
        LMH M+
        STA M+
        LDA PH          ; Every byte of it is 0. P = how many pairs of bytes that is
        ADD #0
        SHR A
        STA PH
        LDA PL
        SHR A
        STA PL
MKARR1: LDA PL          ; First one pair at a time, until there is a multiple of 32 to go,
        AND #31
        JZ  MKARR3
        LDA XL+
        LMP
        STI #0
        STI #0
        DEC PL
        LDA #2
        ADDS XL
        JNC MKARR1
        INC XH
        JMP MKARR1
MKARR3: LDA PL          ;   and then 32 of them in a row: much quicker, for MAR counts by itself
        OR  PH
        JZ  MKARR5
        LDA XL+
        LMP
        LDA #32
MKARR4: STI #0
        STI #0
        SUB #1
        JNZ MKARR4
        LDA PL
        SUB #32
        STA PL
        JNC MKARR6
        DEC PH
MKARR6: LDA #64
        ADDS XL
        JNC MKARR3
        INC XH
        JMP MKARR3
MKARR5: LDA HBH         ; and the highest element's number goes in front. (Through a pointer: see COPY)
        LML HBL,#>SCR
        STA M+
        STA M+
        LDA TL
        LML HBL,#>SCR
        LMH M+
        STA M+
        LDA TH
        LML HBL,#>SCR
        INM
        LMH M+
        STA M+
        RET MKARR

; ---- DIM ----
        PLACE
S_DIM:  LDA C
        SUB #'A'
        SUB #26
        JNC E_SN
        CALL NAME
        LDA NS          ; VP = where the array's address will be kept. (It waits in VP
        ADD #$20        ;   because nothing that EVAL does changes VP.)
        STA VPL
        LDA NP
        STA VPH
        LDA #'('
        CALL EXPECT
        CALL EVALP
        LDA TH
        JN  E_FC
        LDA VPH
        STA NP
        ADD #HIP
        LML VPL
        LMH A
        LDA M+
        JNZ E_DD        ; it is there already
        LDA VPL
        STA NS
        CALL MKARR
        LDA C
        SUB #','
        JNZ ENDST
        CALL ADV,S_DIM

; ---- start a new string: Y = where its first character will go ----
NEWSTR: LDA TSK         ; The next of the eight pages. They are a stack: EVAL starts with it
        STA YH          ;   empty, and joining two strings hands pages back (see OS_ADD)
        INC TSK
        SUB #TMPPG+9
        JZ  E_OM        ; there is no ninth
        LDM YL
        STI #1
        RET NEWSTR
; ---- put A at Y, and move Y on. A 256th character is an error. PUTY1: no such check ----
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
; ---- the string at Y is complete: its length goes in front ----
FINSTR: DEC YL
        STA D
        LDA YH          ; (through a pointer: see COPY)
        LML #0,#>SCR
        STA M+
        LDA D
        LML #0,#>SCR
        LMH M+
        STA M+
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
COMMA1: LDM ARGC
        STI #0
COMMA2: LDA ARGC        ; only the first thing may be a string, but we are going backwards: what was the
        JZ  COMMA3      ;   first until now is not, for there is another in front of it
        LDA ATYP
        JNZ E_TM
COMMA3: LDA OP          ; 0 if what is left of it is a number, 1 if it is a string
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
        LDA OP          ; what are the brackets? Their own, or an array's: no commas in those
        SUB #FNC
        JC  E_SN
        SUB #3          ; LEN, ASC or VAL: a string, and only one
        JC  COMMA4
        LDA VT
        JNZ E_TM
        LDA OP
        SUB #FNC+T_LEFT-T_LEN
        JC  E_SN        ; and nothing in front of LEFT$ takes two either
        JZ  F_LR
        SUB #1
        JZ  F_LR        ; RIGHT$
        SUB #1
        JZ  F_MID
        JMP F_STRG
COMMA4: LDA VT
        JZ  E_TM
        JMP E_SN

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
        LDA TL+
        LMP
        LDA M+
BYTE:   STA TL          ; the answer is the byte in A
        LDM TH
        STI #0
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
        CALL PARSEN     ; W = the number
        LDA WL
        STA TL
        LDA WH
        STA TH
        JMP EV_CL1
        PLACE
F_FRE:  ATCLOSE WAITN
        LDA HBL         ; the room between the program and the arrays
        SUB EOPL
        STA TL
        LDA HBH
        SBB EOPH
        STA TH
        JMP EV_CL1
        PLACE
F_ABS:  ATCLOSE WAITN
        LDA TH
        JNN EV_CL1
        CALL NEGT,EV_CL1
        PLACE
F_SGN:  ATCLOSE WAITN
        LDA TH
        JN  SGN1
        OR  TL
        JZ  EV_CL1      ; 0 stays 0
        LDA #1
        JMP BYTE
SGN1:   LDM TL
        STI #$FF
        LDM TH
        STI #$FF
        JMP EV_CL1
; ---- SQR: the whole number below the square root. The odd numbers are taken away, 1, 3,
;      5 and so on, for as long as they will go. When n of them have gone, n squared has ----
        PLACE
F_SQR:  ATCLOSE WAITN
        LDA TH
        JN  E_FC
        LDM WL          ; W = the next odd number
        STI #1
        LDM WH
        STI #0
SQR1:   LDA TL
        SUB WL
        STA PL
        LDA TH
        SBB WH
        JC  SQR2        ; it will not go
        STA TH
        LDA PL
        STA TL
        LDA #2
        ADDS WL
        JNC SQR1
        INC WH
        JMP SQR1
SQR2:   LDA WH          ; W = 2 n + 1: half of it is n. (Adding 0 clears the carry)
        ADD #0
        SHR A
        LDA WL
        SHR A
        JMP BYTE
; ---- RND: the manual says how the numbers are made ----
        PLACE
F_RND:  ATCLOSE WAITN
        LDA TH
        JN  E_FC
        OR  TL
        JZ  E_FC
        LDA RNH         ; x = x XOR (x shifted left 7). That is x shifted left 8 and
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
        STA WL          ; (W = x too, for the division)
        XORS RNH        ; x = x XOR (x shifted left 8)
        STA WH
        CALL UDIV/UDIVT ; the remainder of x / n, and 1
        LDA PH
        STA TH
        LDA PL
        STA TL
        INC TL
        JNZ EV_CL1
        INC TH
        JMP EV_CL1
        PLACE
F_CHR:  ATCLOSE WAITN
        CALL NEWSTR
        LDA TL
        CALL PUTY
; ---- a function has made a string at Y: it is the answer ----
STRDONE:
        CALL FINSTR
        LDA YH
        STA TH
        LDM TL
        STI #0
        JMP EVS_CL1
; ---- STR$: a space or a minus sign, and the digits ----
        PLACE
F_STR:  ATCLOSE WAITN
        CALL NEWSTR
        LDA TH
        JNN STR1
        CALL NEGT
        LDA #'-'
        JMP STR15
STR1:   LDA #' '
STR15:  CALL PUTY
        CALL NUMDIG/NUMDT
STR2:   LML BP
        LDA M+
        CALL PUTY
        INC BP
        SUB #BUFEND
        JNZ STR2
        JMP STRDONE
; ---- LEFT$, RIGHT$ and MID$ all end at SUBSTR: SC characters of the string at W, from
;      the one numbered SS, counting from 0 ----
F_LR:   LDA ARGC        ; LEFT$ and RIGHT$ are one routine: OP still says which
        SUB #1
        JNZ E_SN        ; (two things in the brackets)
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
F_MID:  LDA ARGC
        SUB #2
        JZ  MID1
        ADD #1
        JNZ E_SN        ; (two things in the brackets, or three)
        LDA TL          ; two: T is the place to start, which waits in SS and K,
        STA SS
        LDA TH
        STA K
        LDM TL          ;   and T = how many: all there are
        STI #$FF
        LDM TH
        STI #$7F
        JMP MID15
MID1:   LDA SP          ; three: T is how many, and the place to start is the second on the stack
        ADD #1
        STA N
        LML A,#>VLO
        LDA M+
        STA SS
        LML N,#>VHI
        LDA M+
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
F_STRG: LDA ARGC
        SUB #1
        JNZ E_SN        ; (two things in the brackets)
        LDA ATYP
        JNZ E_TM        ; (and the first is a number)
        CALL FIRST/FIRST1       ; W = how many
        LDA WH
        JNZ E_FC        ; 0 to 255
        CALL NEWSTR
STRG1:  LDA WL
        JZ  STRDONE
        SUB #1
        STA WL
        LDA TL
        CALL PUTY,STRG1
; ---- W = the first thing in the brackets, a string, and SLEN = its length ----
FIRST:  LDA ATYP
        JZ  E_TM        ; LEFT$, RIGHT$ and MID$ want a string first
FIRST1: LML SP,#>VLO    ; (CALL FIRST/FIRST1: whatever it is)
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
CLAMP:  LDA TH
        JN  CLAMP2
        JNZ CLAMP1
        LDA SLEN
        SUB TL
        JC  CLAMP1
        LDA TL
        RET CLAMP
CLAMP1: LDA SLEN
        RET CLAMP
CLAMP2: LDA #0
        RET CLAMP

; ---- the element of an array that T is the number of ----
        PLACE
O_ARR:  ATCLOSE WAITN
        CALL ELEMENT    ; T = its address
        LDA TL+
        LMP
        LDA M+
        STA D
        LDA TL+
        LMP
        INM
        LDA M+
        STA TH
        LDA D
        STA TL
        JMP EV_CL2      ; (ELEMENT has taken the array off the stack)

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
        LDA TH          ; a number: a space or a minus sign in front,
        JNN PRINT2
        NEGATE TL,TH
        LDA #'-'
        JMP PRINT3
PRINT2: LDA #' '
PRINT3: CALL EMIT
        CALL PNUM/PNUMT
        CALL EMIT/OUTSP,PRINT1  ;   and a space after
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
PRS2:   RET PRS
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
PRINT9: LDA PF
        JNZ ENDST
        CALL CRLF,ENDST

; ---- A = CH = the byte X points at, and X moves on ----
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
        JNZ INPS
        CALL PARSEN     ; a number,
        JNZ REDO
        LML SI,#>LBUF
        LDA M+
        JZ  INP9        ; then the end of what was typed,
        SUB #','
        JNZ REDO        ; or a comma
INP9:   LDA WL
        STA TL
        LDA WH
        STA TH
        CALL STOREV
INP95:  LDA C
        SUB #','
        JNZ INPX        ; no more names
        CALL ADV
INPN:   LML SI,#>LBUF
        LDA M+
        JZ  INP10       ; what was typed has run out: ask for more
        INC SI          ; step over the comma
        JMP INP3
INP10:  LDA RDM
        JNZ RDNEXT      ; (READ: on to the next DATA line)
        LDA #<M_Q       ; "?? ", and another line is read as the first was
        JMP INP2
; ---- a string is asked for: up to a comma, or all that is inside quotes ----
INPS:   LDA VPH
        STA YH
        LDM YL
        STI #1
        LDA LNM
        XOR #<M_Q+3
        JNZ INPS1
        LDM SGN         ; LINE INPUT: everything is taken. (SGN's top bit says so below.)
        STI #$80
        JMP INPS3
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
INPS4:  LDA K
        SUB #'"'
        JNZ INPS5
        LDM SGN         ; the closing quote: what follows, up to a comma, is dropped
        STI #2
        JMP INPS25
INPS5:  LDA SGN
        SUB #2
        JZ  INPS25
        LDA K
        CALL PUTY,INPS25
INPS6:  CALL FINSTR,INP95
INPX:   LDA RDM         ; READ remembers how far along the DATA line it has got
        JZ  ENDST
        LDA SI
        STA DSI
        JMP ENDST
REDO:   LDA RDM
        JNZ E_SN        ; (READ: a DATA value that is not a number)
        LDA #<M_REDO    ; not a number: say so, and start the statement again
        CALL PSTR
        CALL TOST,RESUME
INPBRK: LDM CNTH        ; Ctrl-C at an INPUT: no CONT after it
        STI #0
        JMP BREAK1

; ---- READ. A DATA line's text is copied to LBUF, and INPUT's code takes the values from
;      it as if they had been typed. DL is the line, and DSI how far along it we are ----
        PLACE
S_READ: LDM RDM
        STI #1
        LDA DLH
        JNZ READ1       ; carry on in the DATA line we were in
        LDM XL          ; no DATA line yet: look for one from the start of the program
        STI #<PROG
        STI #>PROG
        JMP RDFIND
RDNEXT: LDA DLH         ; X = the line after DL
        LML DLL
        LMH A
        LDA M+
        ADD DLL
        STA XL
        LDA DLH
        ADC #0
        STA XH
RDFIND: LDA XL+         ; is the line at X a DATA line? It must start with the word
        LMP
        LDA M+
        JZ  E_OD        ; the end of the program: no more DATA
        STA N
        LDA XL+
        LMP
        INM
        INM
        INM
        LDA M+
        XOR #T_DATA
        JZ  RDF2
        LDA N
        ADDS XL
        LDA #0
        ADCS XH
        JMP RDFIND
RDF2:   LDA XL          ; a new DATA line: we are at its start
        STA DLL
        LDA XH
        STA DLH
        LDM DSI
        STI #0
; LBUF may have been used since the last READ, so the line's text is copied into it every
; time: from the word DATA on, which stands where a comma would, in front of the first value.
READ1:  LDA DLL
        ADD #3
        STA XL
        LDA DLH
        ADC #0
        STA XH
        LDM YL
        STI #<LBUF
        LDM YH
        STI #>LBUF
READ2:  CALL GETX
        CALL PUTY/PUTY1
        LDA CH
        JNZ READ2       ; (the 0 that ends the line goes in too)
        LDA DSI
        STA SI
        JMP INPN        ; step over the comma, or DATA, and read. At the end: the next line
        PLACE
S_RESTORE:
        LDM DLH
        STI #0
        JMP ENDST

; ---- ON n GOTO a,b,c  and  ON n GOSUB a,b,c ----
        PLACE
S_ON:   CALL EVALN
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
        SUB #T_GOTO
        SUB #2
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
        XOR #T_GOTO
        JZ  GOTO2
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
        CALL EVALN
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
RANDOM1:
        LDA TL
        STA RNL
        LDA TH
        STA RNH
        OR  RNL
        JNZ ENDST
        LDM RNL         ; (it must not be 0: from 0, RND would give the same number for ever)
        STI #1
        JMP ENDST

; ---- read a number typed in LBUF at SI: spaces, a minus sign, digits, spaces.
;      W = it. A = 0, or 1 if there was a minus sign and no digits ----
PARSEN: CALL SKIPSP
        SUB #13         ; a minus sign?
        STA SGN
        JNZ PARS2
        INC SI
PARS2:  LDA SI
        STA D2
        CALL GETNUM
        LDA SGN
        JNZ PARS3
        LDA SI
        SUB D2
        JZ  PARS5       ; (a minus sign must have digits after it)
        CALL NEGW
PARS3:  CALL SKIPSP     ; and spaces again
        LDA #0
        RET PARSEN
PARS5:  LDA #1
        RET PARSEN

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
        JNZ LISTCH
        LDA CH
        JN  LISTKW      ; a keyword
        SUB #NUMTOK
        JZ  LISTNUM
        SUB #'"'-NUMTOK
        JZ  LISTSTR
LISTCH: CALL LOUT,LIST2 ; any other character, as it is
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
LISTSTR:
        CALL LOUT       ; a string: the quote,
        CALL PRS/PRSX   ;   its characters (X is at its length now),
        LDM CH          ;   and a quote to close it
        STI #'"'
        CALL LOUT,LIST2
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
LISTK1: LDM KPL         ; find the word: it is K - $80 words into the table
        STI #0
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
        LDM MISS
        STI #1
        JMP LIST2
LIST9:  CALL CRLF,LIST1

; ---- LIST's way of sending CH: the space that is owed goes first, unless CH is a colon ----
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
E_SN:   LDM E1          ; each of these puts its two letters into the message
        STI #'S'
        STI #'N'
        JMP ERROR
E_UL:   LDM E1
        STI #'U'
        STI #'L'
        JMP ERROR
E_DZ:   LDM E1
        STI #'/'
        STI #'0'
        JMP ERROR
        PLACE
E_NF:   LDM E1
        STI #'N'
        STI #'F'
        JMP ERROR
E_RG:   LDM E1
        STI #'R'
        STI #'G'
        JMP ERROR
E_FC:   LDM E1
        STI #'F'
        STI #'C'
        JMP ERROR
E_BS:   LDM E1
        STI #'B'
        STI #'S'
        JMP ERROR
E_DD:   LDM E1
        STI #'D'
        STI #'D'
        JMP ERROR
E_CN:   LDM E1
        STI #'C'
        STI #'N'
        JMP ERROR
E_OD:   LDM E1
        STI #'O'
        STI #'D'
        JMP ERROR
        PLACE
E_TM:   LDM E1
        STI #'T'
        STI #'M'
        JMP ERROR
E_LS:   LDM E1
        STI #'L'
        STI #'S'
        JMP ERROR
E_OM:   LDM E1
        STI #'O'
        STI #'M'
ERROR:  LDM CNTH        ; there is no CONT after an error
        STI #0
        LDM BPH         ; and a file that was being loaded is let go
        STI #0
        LDA #<M_ERR
        JMP MSGOUT
; ---- Ctrl-C: CONT will run this statement again ----
BREAK:  CALL TOST,S_STOP
; ---- TP = where this statement starts. STL has the low half, and that is less than 256 below TP ----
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
PLINE:  CALL CURX
        CALL XWORD
        CALL PNUM
        RET PLINE
; ---- W = the two bytes after the one X points at: a line's number ----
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
        STI #0
        LDA #7
        CALL SDDIO,ENDST

; ---- FILES: the names of the files in BASIC's folder, five on a line
        PLACE
S_FILES:
        CALL SDMNT
FILES1: LML DOFF,#>SDBUF
        LDA M+
        JZ  FILES3      ; an entry that starts with a 0 is free
        LDA DOFF        ; its name is the text at the entry's start
        STA XL
        LDM XH
        STI #>SDBUF
FILES2: CALL GETX
        JZ  FILES25
        CALL EMIT,FILES2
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
FILES27:
        CALL CRLF
FILES3: CALL SDNXT
        JNZ FILES1
        LDA COL         ; the last line is not full: end it
        JZ  ENDST
        CALL CRLF,ENDST

; ---- LOAD "NAME": NEW, and then the keys come from the file until its 0 (GETSD)
        PLACE
S_LOAD: CALL NAMEIN
        JNZ E_FF
        LDA SLOT        ; a file's sector: the entry's number, and then which of its own
        STA C3
        LDM C4
        STI #$FF        ; (the first to be fetched is the one after this: 0)
        LDM BPH
        STI #>SDBUF+512   ; (nothing of a sector is left to take)
        JMP S_NEW
; ---- GETKEY comes here while a file is loaded. A = BPH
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
        STA C3
        LDM C4
        STI #0
        LDM YL          ; Y = where the next character goes in SDBUF
        STI #<SDBUF
        LDM YH
        STI #>SDBUF
        LDM SDEV
        STI #1
        JMP S_LIST      ; the listing goes to the card (EMITSD), and comes back to LISTX
; ---- EMIT comes here with each character of the listing, in CH. (Through a pointer: see
;      COPY. PUTY would do it, but it uses D, which LIST has a use for across this.)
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
        CALL PUTY/PUTY1
        LDA LNH
        CALL PUTY/PUTY1
        LDA #0
        CALL PUTY/PUTY1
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
        LDA YH
        ADC #0
        STA YH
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

; ---- what the card's routines find wrong
SDNC:   LDM E1          ; no card
        STI #'N'
        STI #'C'
        JMP ERROR
SDOLD:  LDM E1          ; an old card, which counts in bytes
        STI #'O'
        STI #'C'
        JMP ERROR
SDFAIL: LDM E1          ; the card answered wrongly, or stopped answering
        STI #'I'
        STI #'O'
        JMP ERROR
E_FF:   LDM E1          ; no such file
        STI #'F'
        STI #'F'
        JMP ERROR
E_DF:   LDM E1          ; the card's directory is full
        STI #'D'
        STI #'F'
        JMP ERROR
SDNOT:  LDM E1          ; the card is not ours: its first two bytes are not our mark. It is not
        STI #'U'        ;   written to, and nothing here can format it: FORMAT.BAS does that
        STI #'C'
        JMP ERROR

; ---- The string that follows is a file's name. It is put in LBUF, from its second byte,
;      with a 0 after it. One with no dot gets .BAS, and it is cut to 12 characters. Then
;      the card is started and the file looked for: A = 0 if it is there
NAMEIN: CALL EVAL
        LDA VT
        JZ  E_TM
        LDM YL
        STI #1
        LDM YH
        STI #>LBUF
        CALL APPSTR/APPT
        LDA #0
        CALL PUTY/PUTY1
        LML #13,#>LBUF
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
NAMEIN2:
        LDA XL          ; (X is one past the name's 0)
        SUB #1
        LML A,#>LBUF
        TEXT ".BAS\0"
        LML #13,#>LBUF
        STI #0
NAMEIN3:
        CALL SDMNT
        LDM SDNB
        STI #1
        CALL SDFND
        RET NAMEIN

; ============================================================
;  Power on
; ============================================================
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
        WORD "GOTO"      ; (GOTO and GOSUB stay together: see ON)
        WORD "GOSUB"
        WORD "IF"
        WORD "INPUT"
        WORD "END"
        WORD "REM"      ; (REM, DATA and ELSE stay together, in this order: the rest of the
        WORD "DATA"     ;   line is plain text after the first two, and IF looks for all three)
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
NSTMT   = 35            ; how many of them are statements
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
        LML #'('
        STI #2
        STI #CLOSE
        STI #MULI       ; *
        STI #ADDI       ; +
        STI #COMMA
        STI #ADDI+1     ; -
        STI #END
        STI #MULI+1     ; /
        LML #'0'
        LDA #VARPG+1    ; 0 to 9
RS4:    STA M+
        ADD #1
        XOR #VARPG+11
        JZ  RS5
        XOR #VARPG+11
        JMP RS4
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
RS7:    LML #T_AND      ; (these eight tokens follow one another)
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
        LML #'"'
        STI #@EV_STR
        LML #'('
        STI #@EV_PAR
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
        LML #T_LEN
        LDA #15
RS9:    STI #@EV_FN
        SUB #1
        JNZ RS9

        LML #T_PRINT,#>STAB
        STI #@S_PRINT
        STI #@S_LET
        STI #@S_GOTO
        STI #@S_GOSUB
        STI #@S_IF
        STI #@S_INPUT
        STI #@READY     ; END
        STI #@S_REM
        STI #@S_REM     ; DATA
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

; OPJN: T is a number
        LML #PAR,#>OPJN
        STI #@EV_CLOSE
        STI #@O_ARR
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
        STI #@FN_SN     ; LEFT$, RIGHT$, MID$ and STRING$ want a comma: then O_COMMA does them
        STI #@FN_SN
        STI #@FN_SN
        STI #@FN_SN
        STI #@O_COMMA   ; (CN)
        STI #@O_COMMA   ; (CS)
        STI #@EV_END    ; (BOT)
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

; OPJS: T is a string
        LML #PAR,#>OPJS
        STI #@EVS_CLOS
        STI #@FS_TM     ; (an array's number)
        STI #@FS_LEN
        STI #@FS_ASC
        STI #@FS_VAL
        LDA #12         ; the other functions want a number
RS10:   STI #@FS_TM
        SUB #1
        JNZ RS10
        STI #@OS_COMMA
        STI #@OS_COMMA
        STI #@EVS_END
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
        LML #$80,#>FVL  ; the bottom of the GOSUB and FOR stack: neither of the two
        STI #$FF
        LML #$80,#>FMK
        STI #@E_NF      ; (and no FOR for a NEXT)
        LDM SP          ; the stack of an expression is empty: whoever puts something on it takes it
        STI #0          ;   off again, but for an error, and after that it is emptied again
        JMP S_NEW

; ============================================================
;  The prompt. (READY, which prints OK and comes here, is with the other messages.)
; ============================================================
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
        LDA WL          ; its number goes in front, and stays in T for STORE to find
        STA TL          ;   the line by
        LML #1,#>TBUF
        STA M+
        LDA WH
        STA TH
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
        SUB #14
        SUB #10
        JC  CR_NUM      ; a digit
        LDA CH
        SUB #'?'
        JNZ CR_KW
        LDM CH          ; ? is PRINT
        STI #T_PRINT
        JMP CR_PUT
; ---- is a keyword here? Try each in turn. KPL walks the table, which is one page, and N walks LBUF ----
CR_KW:  LDM KPL
        STI #0
        LDM K           ; K = the word's token
        STI #$80
CR_K1:  LDA SI
        STA N
CR_K2:  LML KPL,#>KWTAB
        LDA M+
        JZ  CR_PUT      ; the table is over: no keyword. CH goes in as it is
        STA D
        INC KPL
        LML N,#>LBUF
        LDA M+
        XOR D           ; the same, but for the top bit that marks a word's last character?
        ADD A
        JNZ CR_K3
        INC N
        LDA D
        JNN CR_K2       ; more of this word to come
        JMP CR_K5
CR_K3:  LDA D           ; no: on to the word's end,
        JN  CR_K4
CR_K35: LML KPL,#>KWTAB
        LDA M+
        STA D
        INC KPL
        LDA D
        JNN CR_K35
CR_K4:  INC K           ;   and to the next word
        JMP CR_K1
CR_K5:  LDA N           ; every character matched: the token goes in
        STA SI
        LDA K
        CALL PUT
        LDA K
        SUB #T_REM      ; (REM, or DATA, whose token is the next)
        SUB #2
        JNC CR_MAIN
        CALL SKIPSP     ; after REM the rest goes in as it is, less the spaces in front
CR_RAW1:
        LML SI,#>LBUF
        LDA M+
        JZ  CR_END
        CALL PUT
        INC SI
        JMP CR_RAW1
CR_PUT: LDA CH          ; Any other character goes in as it is. Is it a letter?
        SUB #'A'
        SUB #26
        JNC CR_P1
        LDA DI          ; Then it starts a name, unless it stands where a name's second
        XOR NM          ;   character would. NM = where this name's second one would go
        JZ  CR_P1
        LDA DI
        ADD #1
        STA NM
CR_P1:  LDA CH
        CALL PUT
CR_SKIP:
        INC SI
        JMP CR_MAIN
CR_NUM: LDA DI          ; a digit straight after a name's first letter is the name's second
        XOR NM          ;   character, as in A1: it goes in as it is
        JZ  CR_P1
        CALL GETNUM     ; a number goes in as NUMTOK and two bytes
        LDA #NUMTOK
        CALL PUT
        LDA WL
        CALL PUT
        LDA WH
        CALL PUT,CR_MAIN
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
CR_S3:  INC SI          ; step over the closing quote
CR_S2:  LDA DI          ; fill the length in
        SUB D2
        SUB #1
        LML D2,#>TBUF
        STA M+
        JMP CR_MAIN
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
        LDM CSP         ;   unless a stopped program is waiting for CONT.
        STI #0
        LDM FSP
        STI #$80
GETL1:  LDM DIRTY
        STI #1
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

CRLF:   LDA #<M_CRLF
        CALL PSTR
        RET CRLF

PSTR:   STA N           ; send the message that starts at cell A
PSTR1:  LML N           ; (MAR = that cell: the messages are in the cells' page)
        LDA M+
        JZ  PSTR2
        CALL EMIT
        INC N
        JMP PSTR1
PSTR2:  RET PSTR

; ---- print W as a number without a sign, 0 to 65535 ----
PNUMT:  CALL NUMDIG/NUMDT,PNUM2 ; (CALL PNUM/PNUMT prints T)
PNUM:   CALL NUMDIG
PNUM2:  LML BP          ; send them, first digit first
        LDA M+
        CALL EMIT
        INC BP
        SUB #BUFEND
        JNZ PNUM2
        RET PNUM
; ---- make W's digits, in the cells from BP up to BUFEND. NUMDIG/NUMDT: T's digits.
;      Each digit starts as a 0, and counts how often its power of ten goes into W ----
        MACRO TAKE              ; take \1 out of W, or go to \2 if W is less than that
        LDA WL
        SUB #<\1
        STA D
        LDA WH
        SBB #>\1
        JC  \2
        STA WH
        LDA D
        STA WL
        ENDM
NUMDT:  LDA TL
        STA WL
        LDA TH
        STA WH
NUMDIG: LDM DIGITS
        STI #'0'
        STI #'0'
        STI #'0'
        STI #'0'
        LDA WH
        JZ  NUMD5       ; (below 256: there are no thousands)
NUMD1:  TAKE 10000,NUMD3
        INC DIGITS
        JMP NUMD1
NUMD3:  TAKE 1000,NUMD5
        INC DIGITS+1
        JMP NUMD3
NUMD5:  TAKE 100,NUMD8
        INC DIGITS+2
        JMP NUMD5
NUMD8:  LDA WL
        SUB #10
        JC  NUMD9
        STA WL
        INC DIGITS+3
        JMP NUMD8
NUMD9:  ADD #'0'+10     ; what is left is the last digit
        STA DIGITS+4
        LDM BP
        STI #DIGITS
NUMDA:  LML BP          ; step over the 0s in front, but not over the last digit
        LDA M+
        XOR #'0'
        JNZ NUMDB
        INC BP
        XOR #DIGITS+4
        JNZ NUMDA
NUMDB:  RET NUMDIG

; ============================================================
;  Characters in
; ============================================================
; ---- A = the next key, or 0 if there is none. It does not wait ----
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
GETK1:  LDA LSR
        AND #$01
        JZ  GETK2
        LDA RBR
GETK2:  RET GETKEY

; ---- read a line into LBUF, showing it. A = 0, or 3 if Ctrl-C ended it ----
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
RDLBRK: LDA #3
        JMP RDLEND

; ---- read a number from LBUF at SI into W, and move SI past it. More than 65535 wraps ----
GETNUM: LDM WL
        STI #0
        STI #0
GETN1:  LML SI,#>LBUF
        LDA M+
        SUB #'0'
        STA D
        SUB #10
        JNC GETN2       ; not a digit
        LDA WL          ; W = 10 W + the digit. First P = 2 W,
        ADD A
        STA PL
        LDA WH
        ADC A
        STA PH
        LDA PL          ;   4 W,
        ADDS PL
        LDA PH
        ADCS PH
        LDA WL          ;   5 W,
        ADDS PL
        LDA WH
        ADCS PH
        LDA PL          ;   and 10 W
        ADDS PL
        LDA PH
        ADCS PH
        LDA PL
        ADD D
        STA WL
        LDA PH
        ADC #0
        STA WH
        INC SI
        JMP GETN1
GETN2:  RET GETNUM

; ---- step SI over the spaces in LBUF. A = the character it stops at, less a space's code ----
SKIPSP: LML SI,#>LBUF
        LDA M+
        SUB #' '
        JNZ SKIP9
        INC SI
        JMP SKIPSP
SKIP9:  RET SKIPSP

; ---- put A into TBUF ----
PUT:    LML DI,#>TBUF
        STA M+
        INC DI
        JZ  E_OM        ; the line is too long crunched
        RET PUT

; ---- D = the next character of the keyword table, which is one page, and KPL moves on. A = D ----
GETK:   LML KPL,#>KWTAB
        LDA M+
        STA D
        INC KPL
        LDA D
        RET GETK

; ============================================================
;  Store a line of the program. TBUF holds it, number and all, and T is its number.
; ============================================================
STORE:  LDA DIRTY       ; A change to the program clears the variables. If nothing has been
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
