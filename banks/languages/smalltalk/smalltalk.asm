; Smalltalk for VMH11. ROM bank 2.
;
; There are four parts:
;
;   1. THE CODES. A method is compiled into bytes, and each byte is the number of a few lines of machine code: DISP jumps straight to them.
;   2. THE PRIMITIVES. The same, for what a method asks for by number: <10 self 5>.
;   3. THE COMPILER. It reads the text of a method, or a line that was typed, and writes the codes while it reads. What it does for every letter is here.
;      All else is in compiler.asm, in short instructions that come from the card with the library: short.asm says how they work.
;   4. THE LIBRARY: all classes, all their methods and all names. It is not in the ROM. LIBRARY.IM on the card is what RAM looks
;      like when they are all there, and power-on reads it in. tools/build_smalltalk.py makes it out of LIBRARY.ST.
;
; ---- What a thing is
;   A value is 16 bits. Odd: a whole number, twice itself and 1. Even: the address of an object. 0 is nil, 4 true, 8 false.
;   An object is its class's number (a byte), its size (a byte, twice the count), and its fields or its characters. A size byte of
;   $FE says that the count is too big for a byte, and is in the next two. Behind a text there is always a 0.
;   A character is an address in the page CHARS. A class is a number from 1 to 255, and so its place among the globals.
;   Bit 0 of the size is the collector's mark: see MORE. So whoever reads a size has to be right with it on or off.
;   A name lies in memory as: the next one of its chain (2 bytes), its number as a message or as a global (2), and then it is an object
;   like a String. A method is: its class's number, the next method of the same message (2), where its text is on the card (3), its codes.
;
; ---- What is where while a method runs
;   V, two registers, is the value just worked out. The rest is on a stack of 256 words in two pages: the low bytes in STKL and the high
;   ones in STKH, so that one index, SP, does for both.
;   A frame: the receiver, the arguments, then where FP points: the way back (IP), the caller's FP, and the temporaries.
;   IP is on the byte last taken. NXA IPL adds 1 to it, all 16 bits, and A is the byte there. NXD IPL does the same and then what DISP does: it goes
;   to the place that the byte names. After it, MAR is on the byte after the code.
;   The stack goes round and round in its 256 words. When 128 of them are in use the older ones go to memory: see SPILL.
;   A message is looked for in a table first, by the class XOR the message's number: see SENDC. If it is not there, LOOKUP goes through the
;   methods that understand the message, for the class, then for the class above it, and so on.
;
; ---- To store A at an address in two registers
;   MAR has to be set without A, for A is what is to be stored. The low half comes from its register. The high half is first planted in the page
;   SCR, at the address's low byte, and LMH M+ takes it from there: LML WL,#>SCR and LMH M+. SCR is used for nothing else.
;
; Every place has a name in codes.asm, which tools/build_smalltalk.py makes: O_ADD is the number of the code for +.
; Every piece of code that is not at a place may stand anywhere: the assembler sees to that (LOOSE EACH, in tools/asm.py).

        INCLUDE codes.asm

; ---- page $FE: the 16 registers
VL      = $00           ; V
VH      = $01
WL      = $02           ; an address, on its way
WH      = $03
S       = $04           ; a message's number, low byte
C       = $05           ; a class's number
X       = $06
T       = $07
IPL     = $08           ; the byte of the program last taken
IPP     = $09
SP      = $0A           ; the stack's first free place
FP      = $0B           ; the frame
UL      = $0C           ; another address
UH      = $0D
HPL     = $0E           ; the first free byte of the memory. (The last two: MORE keeps the 14 before them)
HPH     = $0F
; ---- cells
P       = $10           ; a message's number, high byte
TICK    = $11           ; turns of loops until the keyboard is looked at
K       = $12           ; the class whose methods are looked at
NL      = $13           ; a count, and numbers for * // and \\
NH      = $14
RL      = $15
RH      = $16
CNT     = $17
SGN     = $18           ; whose sign is minus: 1 the first's, 2 the second's
ML      = $19           ; one more address
MH      = $1A
H       = $1B           ; a name's chain
TS      = $1C           ; where a name begins in KTXT,
TL      = $1D           ;   and twice its length
KHEAD   = $1E           ; the keys that have come and not been used are in KBUF, from KHEAD up to KTAIL
KTAIL   = $1F
; ---- the compiler's: see COMP
TK      = C             ; what kind of word the current one is
OP      = UH            ; where in the page CODE the next code goes
SRC     = $20           ; where the next character is (two cells)
CH      = $22           ;   and that character
KP      = $23           ; where in KTXT the current word's text begins,
LEN     = $24           ;   and how long it is
KB      = $25           ; where the parts of the message that is being read begin: at:put: comes in two
LEVEL   = $26           ; how much of an expression is wanted: see EXPR
LIVE    = $27           ; which row of the codes: 0 is LD, 44 PU (what V holds is still needed), and 88 ST
LASTC   = $28           ; the last code that was made. 0: a jump comes to here, so nothing is known
PF      = $29           ; the jumps that wait for a place to go to, taken when the answer was false,
PT      = $2A           ;   and when it was true: see TEST
RCV     = $2B           ; where the code of the last message's receiver ended. 0: no message
SUP     = $2C           ; 1: the receiver is super
NARG    = $2D           ; how many arguments the message has so far
VP      = $2E           ; the end of the table of variables
VE      = $2F           ; an entry in it
VK      = $30           ; what a name was found to be: 0 a variable, 1 a global, 2 a field, 3 nil, true or false,
VD      = $31           ;   and which one: its entry, its number or its place in the row of codes
VNO     = $32           ; that entry: the variable's number,
VSL     = $33           ;   its place in the frame,
VFN     = $34           ;   and whose it is
VNEXT   = $35           ; the next variable's number
CUR     = $36           ; the method (0) or the real block (1, 2 ..) that is being compiled,
PN      = $37           ;   how many arguments it has,
NSL     = $38           ;   and its next free place in the frame
FNS     = $39           ; how many blocks there have been
HARGS   = $3A           ; how many arguments the method has
CLS     = $3B           ; whose method it is
STM     = $3C           ; the last statement was: 0 none, 1 one with a value, 2 a ^
INL     = $3D           ; the message that is written out as jumps
Q       = $3E           ; a test: 0 goes on if it is true, 1 if it is false
KEEP    = $3F           ; 2: the answer is still wanted after the test
QF      = $40           ; see TEST
QO      = $41
EL      = $42           ; the jumps to the end of what is being written out
TXT     = $43           ; where the whole text begins (two cells)
LINEQ   = $45           ; LINEBLOCK: it is a line that was typed, and no method. 0: a method
PASS    = $46           ; the text is gone through twice if there are blocks: see COMP
PBASE   = $47           ; see PARAMS
MS      = $48           ; the method's message (two cells)
LI      = $4A           ; RDLINE: how many characters the line has so far
Z       = $4B           ; scratch
Y       = $4C
HEL     = $4D           ; the end of the free memory that begins at HP: see MORE
HEH     = $4E
BOT     = $4F           ; the first word of the stack that is not in memory: see SPILL
        RETURNS $52,$67
SDFLD   = $69           ; the folder of the card that sd.asm looks in. Bit 7: the page that start.asm shows has not had its turn yet
R_NOWAY = ML            ; see CODEAT
R_LEAPS = $6A           ; where a short instruction goes to in the ROM: see NAT
WAITS   = $6C           ; IP of the method that waits while the compiler works (two cells)
TROUBLE = $6F           ; 0: a program runs, and nil is told of a mistake. 1: only the ROM speaks of it. $80: power-on, there is no library yet
CSP     = $6E           ; the compiler's stack: the place of the next byte. It is in page $FE too, in CSTK
BOTH    = $70           ; BOT counts all words, those in memory too, and this is its high byte
CHL     = $71           ; the last part of the stack that went to memory, or 0
CHH     = $72
CSTK    = $73           ; the compiler's stack, up to $D6
NESTMAX = $C6
; The card's cells: sd.asm says what each is.
SDS     = $D7
SDB     = $D8
SDSEL   = $D9
SDP     = $DA
SDTO    = $DB
SDIDLE  = $DD
SDN     = $DE
SDW     = $E0
SDT     = $E1
SDNB    = $E2
SDQ     = $E3
SDJ     = $E4
SLOT    = $E5
DOFF    = $E6
DSEC    = $E7
C0      = $E8
C1      = $E9
C2      = $EA
C3      = $EB
C4      = $EC
C5      = $ED
SDY     = $EE           ; where a sector's next byte goes (two cells)
SDPRE   = C0-40
CHANCE  = $50           ; it counts while Smalltalk waits for a key, and nobody types equally fast twice: what random numbers begin with (two cells)
; The collector's own cells are the same ones: nothing asks for memory while the card is at work
GONE    = $D7           ; 1: it has been at work for this piece already
NEEDL   = $D8           ; how many bytes are wanted
NEEDH   = $D9
OVER    = $DA           ; 1: its list was too short
CK      = $DB           ; what stands at the beginning of a part of the stack: the way back of the frame above it (two cells),
CKNEXT  = $DD           ;   the next part (two cells),
CKBOT   = $DF           ;   and what BOT and BOTH were
CKBOTH  = $E0
TOP     = CK            ; behind the last thing that has a mark (two cells), once GC is done: see SEALED
CKI     = $E1
LINK    = $E2           ; the frame below this one
PR      = $E3           ; the process whose stack comes next (two cells)
; and it works in registers that it has put away, under these names
G       = IPL           ; a global
LP      = IPP           ; the end of its list
RBR     = $F8           ; UART: character in, or out. With the speed switch on: the divisor,
DLM     = $F9           ;   low half here and high half here
FCR     = $FA           ; its 16-character buffers
LCR     = $FB           ; bit 7 is the speed switch
MCR     = $FC           ; bit 5: it works RTS and CTS by itself. Bit 1: RTS
LSR     = $FD           ; bit 0 = a character is waiting, bit 5 = ready to send
MSR     = $FE           ; bit 7 = the card's data line, upside down

; ---- RAM. codes.asm has the pages that come with the library. These are above the memory
SDBUF   = $F000         ; a sector of the card's list of files, two pages long, and its two bytes of checksum
LISTA   = $F000         ; the collector's list, while it works: see MARKV. Four pages
LISTB   = $F100
LISTC   = $FA00
LISTD   = $FB00
KEPT    = $F200         ;   and here it puts the registers
KTXT    = $F300         ; the words that the compiler is reading. And work for texts
SDNAME  = KTXT
CBUF    = $F400         ; the codes that it makes
CTAB    = $F500         ; what it knows about the variables. By a variable's number:
IDX     = CTAB          ;   its place among those that blocks share, or 0
NSH     = $60           ;   and by a method's or block's number: how many of its variables are shared,
PAR     = $90           ;   what is around it,
USES    = $C0           ;   and 1 if it uses anything of what is around it
KBUF    = $F600         ; keys that have come and not been used
LBUF    = $F800         ; the line that was typed
MSGS    = $F900         ; what is said when there is no library

; ============================================================
;  Macros
; ============================================================
; ---- The next code. 6 steps. If IP has gone into its next page, NXD has no steps left for the jump, and the two lines behind it do it
        MACRO NEXT
        NXD IPL
        LDA IPL+
        LMPD
        ENDM
; ---- The same after a code that has \1 - 1 bytes with it that were not taken with NXA. 9 steps
        MACRO NEXTN
        LDA #\1
        ADDS IPL
        LMPD JNC
        JMP NEXTP
        ENDM
; ---- V goes on the stack. 17 steps
        MACRO PUSHV
        LDA VL
        LML SP,#>STKL
        STA M+
        LDA VH
        LML SP,#>STKH
        STA M+
        INC SP
        ENDM
; ---- V = the stack's word at the index A. 16 steps
        MACRO GETV
        STA T
        LML A,#>STKL
        LDA M+
        STA VL
        LML T,#>STKH
        LDA M+
        STA VH
        ENDM
; ---- V = the frame's word at FP + \1. 20 steps
        MACRO FRAMEV
        LDA FP
        ADD #\1
        GETV
        ENDM
; ---- V = the word \2 bytes into the object whose address is in the frame's word at FP + \1. 40 steps. \2 is
;      even and objects begin at even addresses, so the word's two bytes are always in one page
        MACRO FIELD
        LDA FP
        ADD #\1
        STA T
        LML A,#>STKL
        LDA M+
        ADD #\2
        JC  FIELDC
        STA UL
        LML T,#>STKH
        LMPA
        STA VL
        LDA UL
        LML T,#>STKH
        LMP
        INM
        LDA M+
        STA VH
        ENDM
; ---- The word \2 bytes into the object whose address is in the frame's word at FP + \1, = V. 45 steps
        MACRO SETFLD
        LDA FP
        ADD #\1
        STA T
        LML A,#>STKL
        LDA M+
        ADD #\2
        STA WL
        LML T,#>STKH
        LDA M+
        ADC #0                  ; (LML, LDA and STA leave the carry as it was)
        PUTV
        ENDM
; ---- The word at the address WL and A (high) = V. 25 steps
        MACRO PUTV
        LML WL,#>SCR
        STA M+
        LDA VL
        LML WL,#>SCR
        LMH M+
        STA M+
        LDA VH
        LML WL,#>SCR
        LMH M+
        INM
        STA M+
        ENDM
; ---- Get ready to store at W: AT0 aims MAR at it, and leaves A alone
        MACRO PLANT
        LDA WH
        LML WL,#>SCR
        STA M+
        ENDM
        MACRO AT0
        LML WL,#>SCR
        LMH M+
        ENDM
; ---- MAR = the address in the two cells \1, wherever in page $FE they are
        MACRO AIM
        LDA \1
        INM
        LMP
        ENDM
; ---- A goes into W's low half, and what that carries into its high half. \1 is a label
        MACRO ADDW
        ADDS WL
        JNC \1
        INC WH
\1:
        ENDM
; ---- Look for a message of \1 arguments. S is its number, and it is of the first 256. V is the last argument
        MACRO SENDN
        NXA IPL
        STA S
        PUSHV
        SUB #\1+1               ; (A is SP)
        STA T
        LML A,#>STKL
        LDA M+
        SHR A                   ; a whole number?
        JC  INTR
        ADD A                   ; (it was even, so this makes it what it was)
        LML T,#>STKH
        LMPA                    ; the object's class
        JMP SENDC
        ENDM
; ---- Two whole numbers? The first is on the stack, and SP goes down to it. The second is V. If not, go to \1. 16 steps
        MACRO BOTH
        DEC SP
        LML A,#>STKL
        LDA M+
        AND VL
        SHR A
        JNC \1
        ENDM
; ---- The carry = the stack's number is less than V. (With $80 the other way round in both, signed is like unsigned.) 24 steps
        MACRO LESS
        LML SP,#>STKL
        LDA M+
        SUB VL
        LDA VH
        XOR #$80
        STA VH
        LML SP,#>STKH
        LDA M+
        XOR #$80
        SBB VH
        ENDM
; ---- The carry = V is less than the stack's number. 23 steps
        MACRO MORE
        LDA VL
        LML SP,#>STKL
        SUB M+
        LML SP,#>STKH
        LDA M+
        XOR #$80
        STA T
        LDA VH
        XOR #$80
        SBB T
        ENDM
; ---- Not two whole numbers: send the message \1 instead
        MACRO ASSEND
        INC SP
        STC S,#\1
        JMP SEND1G
        ENDM
; ---- Something is wrong: say so, and go back to the prompt
        MACRO FAILS
        LDA #E_\1
        JMP ERR
        ENDM

; ============================================================
;  The start
; ============================================================
        LOOSE EACH
        PLACE $00
        JMP RESET

        LOOSE WHOLE
NEXTP:  INC IPP                 ; IP's low byte came round
NEXTC:  LDA IPL+
        LMPD

; What can go wrong. A few of these are jumped to from many places
E_NUM:  FAILS NUMBER
E_ZERO: FAILS DIV0
E_BOOLX:
        FAILS BOOL
E_PLACEX:
        FAILS PLACE
E_TEXTX:
        FAILS TEXT
E_READX:
        FAILS READ
E_LONGX:
        FAILS LONG
E_VARSX:
        FAILS VARS

; ============================================================
;  Something into V. PU pushes what was there first
; ============================================================
        MACRO LDSLOT
        PLACE O_LDS_\1
        FRAMEV \2
        NEXT
        PLACE O_PUS_\1
        PUSHV
        FRAMEV \2
        NEXT
        ENDM
        LDSLOT M5,251
        LDSLOT M4,252
        LDSLOT M3,253
        LDSLOT M2,254
        LDSLOT M1,255
        LDSLOT 2,2
        LDSLOT 3,3
        LDSLOT 4,4
        LDSLOT 5,5
        LDSLOT 6,6
        PLACE O_LDSX            ; any place in the frame: a byte says which
        LDA M+
        JMP LDSX1
        PLACE O_PUSX
        PUSHV
        NXA IPL
        ADD FP
        GETV
        NEXT
LDSX1:  ADD FP
        GETV
        NEXTN 2

; ---- Field \1 of self. LDI1_2: in a method of one argument, field 2 (they count from 0)
        MACRO LDFLD
        PLACE O_LDI0_\1
        FIELD 255,\2
        NEXT
        PLACE O_LDI1_\1
        FIELD 254,\2
        NEXT
        PLACE O_LDI2_\1
        FIELD 253,\2
        NEXT
        PLACE O_PUI0_\1
        PUSHV
        FIELD 255,\2
        NEXT
        PLACE O_PUI1_\1
        PUSHV
        FIELD 254,\2
        NEXT
        PLACE O_PUI2_\1
        PUSHV
        FIELD 253,\2
        NEXT
        ENDM
        LDFLD 0,2
        LDFLD 1,4
        LDFLD 2,6
        LDFLD 3,8
FIELDC: STA WL                  ; the field is in the page after its object's
        LML T,#>STKH
        LDA M+
        ADD #1
        STA WH
GETNEXT:
        CALL GETW
        NEXT
        PLACE O_LDIX            ; any field: two bytes, self's place from FP and the field's number
        CALL FLDAT,GETNEXT
        PLACE O_PUIX
        PUSHV
        CALL FLDAT,GETNEXT

; ---- V = the word at W
GETW:   LDA WL+
        LMPA
        STA VL
        LDA WL+
        LMP
        INM
        LDA M+
        STA VH
        RET GETW
; ---- The two bytes after a code: X = the first, UL = the second, and A too. IP goes to the second
        MACRO ARG2
        NXA IPL
        STA X
        NXA IPL
        STA UL
        ENDM
; ---- W = where the field is that the two bytes name
FLDAT:  ARG2
        ADD A
        ADD #2
        STA UL
        LDA X
        ADD FP
        STA T
        LML T,#>STKL
        LDA M+
        ADD UL
        STA WL
        LML T,#>STKH
        LDA M+
        ADC #0
        STA WH
        RET FLDAT

; ---- A variable that a block shares: in the row whose address is the frame's word 2. Its word 1 is the row around it.
;      LDE0_1 is the first of this row, LDE1_1 the first of the one around it. LDEX has two bytes: how many rows out, and which
        PLACE O_LDE0_1
        FIELD 2,4
        NEXT
        PLACE O_LDE0_2
        FIELD 2,6
        NEXT
        PLACE O_LDE0_3
        FIELD 2,8
        NEXT
        PLACE O_PUE0_1
        PUSHV
        FIELD 2,4
        NEXT
        PLACE O_PUE0_2
        PUSHV
        FIELD 2,6
        NEXT
        PLACE O_PUE0_3
        PUSHV
        FIELD 2,8
        NEXT
        PLACE O_LDE1_1
        LDA #4
        JMP LDE1
        PLACE O_LDE1_2
        LDA #6
        JMP LDE1
        PLACE O_LDE1_3
        LDA #8
        JMP LDE1
LDE1:   STC X,#1
LDE2:   CALL ROWAT,GETNEXT
        PLACE O_PUE1_1
        PUSHV
        LDA #4
        JMP LDE1
        PLACE O_PUE1_2
        PUSHV
        LDA #6
        JMP LDE1
        PLACE O_PUE1_3
        PUSHV
        LDA #8
        JMP LDE1
        PLACE O_PUEX
        PUSHV
        JMP LDEX
        PLACE O_LDEX
        JMP LDEX
LDEX:   ARG2
        ADD A
        ADD #2
        JMP LDE2
; ---- W = where the word is that stands A bytes into the row X rows out
ROWAT:  STA CNT
        LDA FP
        ADD #2
        STA T
        LML A,#>STKL
        LDA M+
        STA WL
        LML T,#>STKH
        LDA M+
        STA WH
ROWAT1: LDA X
        JZ  ROWAT2
        LDA WL+                 ; W = its word 1
        LMP
        INM
        INM
        LDA M+
        STA T
        LDA WL+
        LMP
        INM
        INM
        INM
        LDA M+
        STA WH
        LDA T
        STA WL
        DEC X
        JMP ROWAT1
ROWAT2: LDA CNT
        ADDW ROWAT3
        RET ROWAT
        PLACE O_STE0_1
        SETFLD 2,4
        NEXT
        PLACE O_STE0_2
        SETFLD 2,6
        NEXT
        PLACE O_STE0_3
        SETFLD 2,8
        NEXT
        PLACE O_STE1_1
        LDA #4
        JMP STE1
        PLACE O_STE1_2
        LDA #6
        JMP STE1
        PLACE O_STE1_3
        LDA #8
        JMP STE1
STE1:   STC X,#1
STE2:   CALL ROWAT
PUTNEXT:
        LDA WH
        PUTV
        NEXT
        PLACE O_STEX
        ARG2
        ADD A
        ADD #2
        JMP STE2

; ---- A field of the object in V: for a field of self inside a block, where self is a shared variable
        PLACE O_FGET
        CALL VFIELD,GETNEXT
        PLACE O_FPUT            ; and the stack's top word goes into it
        CALL VFIELD
        CALL POPV,PUTNEXT
VFIELD: NXA IPL                 ; W = where that field is
        ADD A
        ADD #2
        ADD VL
        STA WL
        LDA VH
        ADC #0
        STA WH
        RET VFIELD

; ---- Constants
        MACRO SHORT             ; V = the two bytes \1
        STC VL,#<\1
        STC VH,#>\1
        NEXT
        ENDM
        MACRO PUSHORT
        PUSHV
        SHORT \1
        ENDM
        PLACE O_LDNIL
        SHORT $0000
        PLACE O_LDTRUE
        SHORT $0004
        PLACE O_LDFALSE
        SHORT $0008
        PLACE O_LD0
        SHORT $0001
        PLACE O_LD1
        SHORT $0003
        PLACE O_LD2
        SHORT $0005
        PLACE O_PUNIL
        PUSHORT $0000
        PLACE O_PUTRUE
        PUSHORT $0004
        PLACE O_PUFALSE
        PUSHORT $0008
        PLACE O_PU0
        PUSHORT $0001
        PLACE O_PU1
        PUSHORT $0003
        PLACE O_PU2
        PUSHORT $0005

        PLACE O_PUB             ; 0 to 255, in one byte
        PUSHV
        NXA IPL
        CALL NUMV
        NEXT
        PLACE O_LDB
        LDA M+
        JMP BYTEV
BYTEV:  CALL NUMV
        NEXTN 2
; ---- V = the number A
NUMV:   STC VH,#0
        STA VL                  ; A twice, and 1. (STC leaves A alone)
        ADD A
        LDM VH
        JNC NUMV1
        STI #1
NUMV1:  OR  #1
        STA VL
        RET NUMV

        PLACE O_PUW             ; any two bytes: a number
        PUSHV
        JMP WORDV
        PLACE O_LDW
        JMP WORDV
        PLACE O_PUSYM           ;   or a name's address
        PUSHV
        JMP WORDV
        PLACE O_LDSYM
        JMP WORDV
WORDV:  NXA IPL
        STA VL
        NXA IPL
        STA VH
        NEXT
        PLACE O_LDCHR           ; a character
        LDA M+
        STA VL
        STC VH,#>CHARS
        NEXTN 2
        PLACE O_PUCHR
        PUSHV
        NXA IPL
        STA VL
        STC VH,#>CHARS
        NEXT

        PLACE O_LDG             ; a global
        LDA M+
        CALL GLOBV
        NEXTN 2
        PLACE O_PUG
        PUSHV
        NXA IPL
        CALL GLOBV
        NEXT
GLOBV:  STA T                   ; V = global number A
        LML A,#>GLOL
        LDA M+
        STA VL
        LML T,#>GLOH
        LDA M+
        STA VH
        RET GLOBV

; ---- V into a place of the frame, and into a field of self
        MACRO STSLOT
        PLACE O_STS_\1
        LDA FP
        ADD #\1
        STA T
        LDA VL
        LML T,#>STKL
        STA M+
        LDA VH
        LML T,#>STKH
        STA M+
        NEXT
        ENDM
        STSLOT 2
        STSLOT 3
        STSLOT 4
        STSLOT 5
        STSLOT 6
        PLACE O_STSX
        LDA M+
        ADD FP
        STA T
        LDA VL
        LML T,#>STKL
        STA M+
        LDA VH
        LML T,#>STKH
        STA M+
        NEXTN 2
        MACRO STFLD
        PLACE O_STI0_\1
        SETFLD 255,\2
        NEXT
        PLACE O_STI1_\1
        SETFLD 254,\2
        NEXT
        PLACE O_STI2_\1
        SETFLD 253,\2
        NEXT
        ENDM
        STFLD 0,2
        STFLD 1,4
        STFLD 2,6
        STFLD 3,8
        PLACE O_STIX
        CALL FLDAT,PUTNEXT
        PLACE O_STG
        LDA M+
        STA T
        LDA VL
        LML T,#>GLOL
        STA M+
        LDA VH
        LML T,#>GLOH
        STA M+
        NEXTN 2

        PLACE O_DUP
        PUSHV
        NEXT
        PLACE O_POP
        CALL POPV
        NEXT
POPV:   DEC SP                  ; V = the stack's top word, which goes
        LML A,#>STKL
        LDA M+
        STA VL
        LML SP,#>STKH
        LDA M+
        STA VH
        RET POPV

; ============================================================
;  Sums
; ============================================================
; When an answer is too big, the two numbers are put back as they were, and the message is sent after all. Then the library does it with long numbers
        PLACE O_ADD
        BOTH ADDX
        LML SP,#>STKL
        LDA M+
        SUB #1                  ; (2a + 1) - 1 + (2b + 1) is 2(a + b) + 1
        ADDS VL
        LML SP,#>STKH
        LDA M+
        ADC VH
        STA T
        XOR VH                  ; too big if the answer's sign is not V's, and not the other's
        JN  ADDO
        LDA T
        STA VH
        NEXT
ADDO:   LDA T
        LML SP,#>STKH
        XOR M+
        JN  ADDO1
        LDA T
        STA VH
        NEXT
ADDO1:  LDA VL                  ; (VH is still what it was)
        LML SP,#>STKL
        SUB M+
        ADD #1
        STA VL
ADDX:   ASSEND S_ADD

        PLACE O_SUB
        BOTH SUBX
        LML SP,#>STKL
        LDA M+
        SUB VL
        OR  #1
        STA VL
        LML SP,#>STKH
        LDA M+
        SBB VH
        STA T
        LML SP,#>STKH
        XOR M+                  ; too big if the answer's sign is not the first's, and the first's was not V's
        JN  SUBO
        LDA T
        STA VH
        NEXT
SUBO:   LML SP,#>STKH
        LDA M+
        XOR VH
        JN  SUBO1
        LDA T
        STA VH
        NEXT
SUBO1:  LML SP,#>STKL
        LDA M+
        SUB VL
        ADD #1
        STA VL
SUBX:   ASSEND S_SUB

        PLACE O_ADDB            ; + a small number that is written in the program: the byte is twice it, so V stays odd
        LDA M+
        ADDS VL
        JC  ADDBC
        SHR A
        JNC ADDBX
        NEXTN 2
ADDBC:  SHR A
        JNC ADDBX
        INC VH
        XOR #$80
        JZ  ADDBO
        NEXTN 2
ADDBO:  DEC VH
ADDBX:  LDA VL                  ; no whole number, or too big: V becomes what it was,
        STA UL
        LDA IPL+
        LMP
        INM
        LDA M+
        STA X                   ;   X the byte,
        LDA UL
        SUB X
        STA VL
        STC S,#S_ADD
        JMP SMALLX
        PLACE O_SUBB
        LDA M+
        STA X
        LDA VL
        SUB X
        STA VL
        JC  SUBBC
        SHR A
        JNC SUBBX
        NEXTN 2
SUBBC:  SHR A
        JNC SUBBX
        DEC VH
        XOR #$7F
        JZ  SUBBO
        NEXTN 2
SUBBO:  INC VH
SUBBX:  LDA X
        ADDS VL
        STC S,#S_SUB
SMALLX: PUSHV                   ;   and + or - is sent, with the number that the byte stands for
        LDA X
        OR  #1
        STA VL
        STC VH,#0
        NXA IPL                 ; (only for IP: the byte is in X already)
        JMP SEND1G

; ---- *: N is twice the first without its sign, and V the second. N goes in by V's bits from the lowest, until none is left
        PLACE O_MUL
        BOTH MULX
        LDA VL                  ; (for the message, if it is too big)
        STA X
        LDA VH
        STA Y
        CALL SIGNS
        STC RL,#0
        STC RH,#0
        LDA VH                  ; (V is twice the second, and here it is halved)
        ADD #0                  ; (so that a 0 comes in from the left)
        SHR A
        STA VH
        LDA VL
        SHR A
        STA VL
MUL1:   LDA VH                  ; V's lowest bit into the carry
        ADD #0
        SHR A
        STA VH
        LDA VL
        SHR A
        STA VL
        JNC MUL2
        LDA NL
        ADDS RL
        LDA NH
        ADCS RH
        JC  MULBIG
MUL2:   LDA VL
        OR  VH
        JZ  MUL3
        LDA NL
        ADDS NL
        LDA NH
        ADCS NH
        JC  MULBIG
        JMP MUL1
MUL3:   LDA SGN                 ; R is twice the answer. One minus, and the answer has it too
        SUB #1
        SUB #2
        JC  RMINUS
        LDA RH
        JN  MULBIG
RPLUS:  LDA RL                  ; V = the number that is half of R
        OR  #1
        STA VL
        LDA RH
        STA VH
        NEXT
RMINUS: LDA #0                  ; V = that number below 0. -16,384 is just right, and one more is too big
        SUB RL
        LDA #$80
        SBB RH
        JC  MULBIG
RMINUS1:
        LDA #1
        SUB RL
        STA VL
        LDA #0
        SBB RH
        STA VH
        NEXT
MULBIG: LDA X
        STA VL
        LDA Y
        STA VH
MULX:   ASSEND S_MUL
; ---- N = twice the stack's number and V = twice V's, both without their signs. SGN = who had a minus: 1 the first, 2 the second
SIGNS:  LML SP,#>STKL
        LDA M+
        STA NL
        LML SP,#>STKH
        LDA M+
        STA NH
        LDM SGN
        STI #0
        JN  SIGNS1
        DEC NL                  ; (it is odd: nothing to carry)
        JMP SIGNS2
SIGNS1: LDA #1
        STA SGN
        SUB NL
        STA NL
        LDA #0
        SBB NH
        STA NH
SIGNS2: LDA VH
        JN  SIGNS3
        DEC VL
        RET SIGNS
SIGNS3: LDA #2
        ORS SGN
        LDA #1
        SUB VL
        STA VL
        LDA #0
        SBB VH
        STA VH
        RET SIGNS

; ---- // and \\: a long division. The answer of // is rounded down, and \\ is what is left: so it has the second's sign
        PLACE O_DIV
        BOTH DIVX
        CALL DIVIDE
        LDA NL                  ; N is the answer
        ADD A
        STA NL
        LDA NH
        ADC NH
        STA NH
        LDA SGN
        SUB #1
        SUB #2
        JC  DIV1
        LDA NH
        JN  DIVBIG              ; (-16384 // -1)
        STA VH
        LDA NL
        OR  #1
        STA VL
        NEXT
DIV1:   LDA RL                  ; one minus: one more if anything is left, and then below 0
        OR  RH
        JZ  DIV2
        LDA #2
        ADDS NL
        JNC DIV2
        INC NH
DIV2:   LDA NL
        STA RL
        LDA NH
        STA RH
        JMP RMINUS1
DIVBIG: STC VL,#$FF,#$FF
DIVX:   ASSEND S_DIV
        PLACE O_MOD
        BOTH MODX
        CALL DIVIDE
        LDA SGN                 ; R is twice what is left. One minus, and it is so much less than the second
        SUB #1
        SUB #2
        JNC MOD1
        LDA RL
        OR  RH
        JZ  MOD1
        LDA VL
        SUB RL
        STA RL
        LDA VH
        SBB RH
        STA RH
MOD1:   LDA SGN
        AND #2
        JNZ RMINUS1
        JMP RPLUS
MODX:   ASSEND S_MOD
DIVIDE: CALL SIGNS
        LDA VL
        OR  VH
        JZ  E_ZERO
        CALL UDIV
        RET DIVIDE
; ---- N = N / V, and R = what is left. No signs. If N is under 256 only its 8 bits are gone through
UDIV:   STC RL,#0
        STC RH,#0
        STC CNT,#16
        LDA NH
        JNZ UDIV1
        LDA NL                  ; under 256: begin with the low byte
        STA NH
        STC NL,#0
        STC CNT,#8
UDIV1:  LDA NL                  ; a bit of N goes over into R, and the answer's bits come in behind
        ADDS NL
        LDA NH
        ADCS NH
        LDA RL
        ADCS RL
        LDA RH
        ADCS RH
        LDA RL
        SUB VL
        STA T
        LDA RH
        SBB VH
        JC  UDIV2
        STA RH
        LDA T
        STA RL
        INC NL
UDIV2:  DEC CNT
        JNZ UDIV1
        RET UDIV

; ============================================================
;  Comparisons
; ============================================================
VTRUE:  STC VL,#TRUE
        STC VH,#0
        NEXT
VFALSE: STC VL,#FALSE
        STC VH,#0
        NEXT
        PLACE O_LT
        BOTH LTX
        LESS
        JC  VTRUE
        JMP VFALSE
LTX:    ASSEND S_LT
        PLACE O_GT
        BOTH GTX
        MORE
        JC  VTRUE
        JMP VFALSE
GTX:    ASSEND S_GT
        PLACE O_LE
        BOTH LEX
        MORE
        JC  VFALSE
        JMP VTRUE
LEX:    ASSEND S_LE
        PLACE O_GE
        BOTH GEX
        LESS
        JC  VFALSE
        JMP VTRUE
GEX:    ASSEND S_GE
        MACRO DIFFER            ; go to \1 if the stack's word is not V
        LML SP,#>STKL
        LDA M+
        XOR VL
        JNZ \1
        LML SP,#>STKH
        LDA M+
        XOR VH
        JNZ \1
        ENDM
        PLACE O_EQ
        BOTH EQX
        DIFFER VFALSE
        JMP VTRUE
EQX:    ASSEND S_EQ
        PLACE O_NE
        BOTH NEX
        DIFFER VTRUE
        JMP VFALSE
NEX:    ASSEND S_NE
        PLACE O_ID              ; the same thing? Any two
        DEC SP
        DIFFER VFALSE
        JMP VTRUE
        PLACE O_ISNIL
        LDA VL
        OR  VH
        JZ  VTRUE
        JMP VFALSE
        PLACE O_NOTNIL
        LDA VL
        OR  VH
        JZ  VFALSE
        JMP VTRUE
        PLACE O_NOT
        LDA VH
        JNZ NOT1
        LDA VL
        XOR #TRUE
        JZ  VFALSE
        XOR #TRUE+FALSE         ; (4 and 8 have no bit in common: + is XOR)
        JZ  VTRUE
NOT1:   STC S,#S_NOT
        JMP SEND0G

; ---- A comparison and its jump. A plain JF with its distance stands behind the code: if the message has to be sent after
;      all, that JF looks at the answer. Here it is stepped over
        PLACE O_JNLT
        BOTH LTX
        LESS
        JNC AWAY
        NEXTN 3
        PLACE O_JNGT
        BOTH GTX
        MORE
        JNC AWAY1
        NEXTN 3
        PLACE O_JNLE
        BOTH LEX
        MORE
        JC  AWAY1
        NEXTN 3
        PLACE O_JNGE
        BOTH GEX
        LESS
        JC  AWAY
        NEXTN 3
        PLACE O_JNEQ
        BOTH EQX
        DIFFER AWAY1
        NEXTN 3
        PLACE O_JNNE
        BOTH NEX
        DIFFER JNNE1
        JMP AWAY
JNNE1:  NEXTN 3
        PLACE O_JNID
        DEC SP
        DIFFER AWAY
        NEXTN 3
        MACRO GOAWAY            ; to the place that JF's distance says, with nil in V
        STC VL,#0
        STC VH,#0
        LDA IPL+
        LMP
        INM
        INM
        LDA M+
        ADD #3
        ADDS IPL
        LMPD JNC
        JMP NEXTP
        ENDM
        LOOSE WHOLE
AWAY:   GOAWAY
        LOOSE WHOLE
AWAY1:  GOAWAY

        PLACE O_JNIL            ; go on if V is nil
        LDA M+
        STA T
        LDA VL
        OR  VH
        JNZ JUMPN
        NEXTN 2
        PLACE O_JNNIL
        LDA M+
        STA T
        LDA VL
        OR  VH
        JZ  JUMPT
        NEXTN 2
        PLACE O_JF
        LDA M+
        STA T
        LDA VH
        JNZ E_BOOLX
        LDA VL
        XOR #TRUE
        JNZ JF1
        NEXTN 2
JF1:    XOR #TRUE+FALSE
        JNZ E_BOOLX
        STC VL,#0
        JMP JUMPT
        PLACE O_JT
        LDA M+
        STA T
        LDA VH
        JNZ E_BOOLX
        LDA VL
        XOR #FALSE
        JNZ JF1
        NEXTN 2
        PLACE O_JFK             ; and: - the same, and V is still the answer if it jumps
        LDA M+
        STA T
        LDA VH
        JNZ E_BOOLX
        LDA VL
        XOR #TRUE
        JNZ JFK1
        NEXTN 2
JFK1:   XOR #TRUE+FALSE
        JNZ E_BOOLX
        JMP JUMPT
        PLACE O_JTK             ; or:
        LDA M+
        STA T
        LDA VH
        JNZ E_BOOLX
        LDA VL
        XOR #FALSE
        JNZ JFK1
        NEXTN 2
JUMPN:  STC VL,#0
        STC VH,#0
        JMP JUMPT
        LOOSE WHOLE
JUMPT:  LDA T
        ADD #2
        ADDS IPL
        LMPD JNC
        JMP NEXTP
        PLACE O_JMP
        LDA M+
        ADD #2
        ADDS IPL
        LMPD JNC
        JMP NEXTP

; ---- The end of a loop. Its byte is 256 less the way back. Every 256th time the keyboard gets a look
        PLACE O_BACK
        LDA M+
        ADDS IPL
        JC  BACK1
        DEC IPP
BACK1:  DEC TICK
        JZ  LOOK
        LDA IPL+
        LMPD JNZ                ; (every loop goes back here. An LMPD with a condition listens: it does not jump while somebody knocks at the machine's
        LDA IPL+                ;   /IRQ. NXD does not listen. Nothing knocks yet)
        LMPD
LOOK:   CALL POLL
        LML #MANY,#0            ; is there more than one process?
        LDA M+
        JNZ TURN
LOOK9:  LDA IPL+
        LMPD
; ---- There is. So the library may let another one go on: Processor gets the message turn. The method that runs here knows nothing of it, and finds all as it was:
;      V and IP go on the stack as if V had got a message without arguments, and the way back from turn is the code for ^self in page 0, which takes them off again
TURN:   STC TICK,#SLICE         ; (from now on more often than every 256th time)
        LDA TROUBLE             ; not while nil is told of a mistake: the cells ERU say which, and there is one pair of them
        JNZ LOOK9
        CALL IPBACK             ; (IP is on the code that comes next. A way back is one less)
        CALL FRAME
        STC IPL,#BACK+3
        STC IPP,#0
        LDA #G_PROCESSOR
        CALL GLOBV
        STC S,#S_TURN
        JMP SEND0G
IPBACK: LDA IPL
        JNZ IPBACK1
        DEC IPP
IPBACK1:
        DEC IPL
        RET IPBACK
; ---- V, IP and FP go on the stack, and FP points to them: as HIT does it for a message without arguments
FRAME:  PUSHV
        LDA IPL
        LML SP,#>STKL
        STA M+
        LDA IPP
        LML SP,#>STKH
        STA M+
        INC SP
        LDA FP
        LML SP,#>STKL
        STA M+
        INC SP
        SUB #2
        STA FP
        RET FRAME

; ============================================================
;  Messages
; ============================================================
        PLACE O_SEND0_0         ; the receiver is V
        NXA IPL
        STA S
        JMP SEND0G
        PLACE O_SEND1_0
        SENDN 1
        PLACE O_SEND2_0
        SENDN 2
        PLACE O_SEND3_0
        SENDN 3
        PLACE O_NEW
        STC S,#S_NEW
        JMP SEND0G
        LOOSE WHOLE
SEND0G: LDA SP                  ; S is the message, V the receiver
        STA T
        PUSHV
        LDA VL+
        SHR A
        JC  INTR
        ADD A
        LMPA
        JMP SENDC
INTR:   LDA #C_INTEGER
        JMP SENDC
SEND2G: PUSHV                   ; S is the message, V its second argument
        SUB #3
        JMP SEND1H
SEND1G: PUSHV                   ; S is the message, V its only argument
        SUB #2
SEND1H: STA T
        LML A,#>STKL
        LDA M+
        SHR A
        JC  INTR
        ADD A
        LML T,#>STKH
        LMPA
        JMP SENDC

; ---- A is the receiver's class, S the message (of the first 256), and T where on the stack the receiver is. Is it in the table?
        LOOSE WHOLE
SENDC:  STA C
        XOR S
        STA X
        LML A,#>CSEL
        LDA M+
        XOR C
        JNZ MISS
        LML X,#>CPAG
        LDA M+
        JNZ MISS
HIT:    LDA IPL                 ; the way back,
        LML SP,#>STKL
        STA M+
        LDA IPP
        LML SP,#>STKH
        STA M+
        INC SP                  ;   and the caller's frame
        LDA FP
        LML SP,#>STKL
        STA M+
        INC SP
        SUB #2
        STA FP
        LML X,#>CMETP
        LDA M+
        STA IPP
        LML X,#>CMETL
        LDA M+
        STA IPL+
ENTER:  LMPA                    ; A is IPL and MAR on IPP: the byte that says how many temporaries
        JNZ TEMPS
ENTER1: LDA SP
        SUB BOT
        SUB #DEEP
        JNC SPILL
        NEXT
        LOOSE WHOLE
TEMPS:  STA T                   ; they begin as nil
TEMPS1: LML SP,#>STKL
        STI #0
        LML SP,#>STKH
        STI #0
        INC SP
        DEC T
        JNZ TEMPS1
        JMP ENTER1
E_DEEPX:
        FAILS DEEP

; ---- The older part of the stack goes to memory. Which part? Down the frames, as long as at least STAYS words lie below the next one. That
;      frame, F, is the lowest that stays, and so do the 16 words before it, for its arguments. F gets another way back: the code UNSPILL.
;      So a method that comes back to its caller needs no look at whether that is still there.
;      In memory it looks like a Block, whose second field is the part that went before. Behind that are BOT, BOTH, and the words from the top down
        LOOSE
SPILL:  LDA TROUBLE             ; (memory may be full of the stack already. What the library does about a mistake is not deep)
        JNZ SPILL6
SPILL0: LDA FP                  ; U = F + 1, where F's word for the frame below it is
SPILL1: ADD #1
        STA UL
        LML UL,#>STKL
        LDA M+
        STA S
        SUB BOT
        SUB #STAYS
        JC  SPILL2
        LDA S
        JMP SPILL1
SPILL2: LDA UL
        SUB #17
        STA X                   ; X = what BOT will be
        SUB BOT
        ADD A
        ADD #6
        CALL BOXED
        LDA WL
        STA ML
        LDA WH
        STA MH
        LDA #2
        ADDW SPILL3
        DEC UL
        CALL STOWUL             ; F's way back,
        LML UL,#>STKL           ;   which is another one now
        STI #BACK+2
        LML UL,#>STKH
        STI #0
        LDA X
        STA UL
        CALL PACK
        LDA ML
        STA CHL
        LDA MH
        STA CHH
        LDA X
        SUB BOT
        JNC SPILL5
        INC BOTH                ; (it has gone round)
SPILL5: LDA X
        STA BOT
SPILL6: NEXT
; ---- To W: the part of the stack that went to memory before this one, BOT and BOTH, and the words from the one below U down to BOT
PACK:   LDA CHL
        CALL STOW
        LDA CHH
        CALL STOW
        LDA BOT
        CALL STOW
        LDA BOTH
        CALL STOW
PACK1:  DEC UL
        CALL STOWUL
        LDA UL
        XOR BOT
        JNZ PACK1
        RET PACK
STOWUL: LML UL,#>STKL           ; the stack's word number UL goes to W
        LDA M+
        CALL STOW
        LML UL,#>STKH
        LDA M+
        CALL STOW
        RET STOWUL
; ---- And it comes back. V is an answer, and stays
        PLACE O_UNSPILL
        CALL UNSPILL
        NEXT
UNSPILL:
        LDA CHL
        STA CKNEXT
        LDA CHH
        STA CKNEXT+1
        CALL OPEN
UNSP0:  LDA CKNEXT
        STA CHL
        LDA CKNEXT+1
        STA CHH
        LDA CKBOTH
        STA BOTH
UNSP1:  DEC BOT
        CALL FETCH
        LML BOT,#>STKL
        STA M+
        CALL FETCH
        LML BOT,#>STKH
        STA M+
        LDA BOT
        XOR CKBOT
        JNZ UNSP1
        LDA CK
        STA IPL
        LDA CK+1
        STA IPP
        RET UNSPILL
; ---- CKNEXT is a part of the stack in memory: its first six bytes go to CK, and M is on the first word
OPEN:   LDA CKNEXT
        ADD #2
        STA ML
        LDA CKNEXT+1
        ADC #0
        STA MH
        STC CKI,#CK
OPEN1:  CALL FETCH
        LML CKI
        STA M+
        INC CKI
        XOR #CK+6
        JNZ OPEN1
        RET OPEN
; ---- <50 a b>: the process a stands still from here on, and b goes on where it stood still. (a nil: then nothing of what is on the stack is wanted any more.)
;      The first field of a process that stands still is its stack, all of it: a part of the stack in memory as SPILL makes them, but at its beginning is
;      where its top was, and no way back. That is on the stack itself: the two processes, IP and FP, as if a had sent b a message
        PLACE PRIM+50
        LDA SP
        SUB BOT
        SUB #100
        JC  GOON1
        CALL IPBACK             ; more than such a part has room for. So its older part goes first, by itself, and then the same code comes again
        JMP SPILL0
GOON1:  STC TROUBLE,#0
        CALL FRAME
        SUB #2                  ; (A is FP: a's word is at FP - 2)
        STA UL
        LML UL,#>STKH
        LDA M+
        JZ  GOON3
        LDA SP
        SUB BOT
        ADD A
        ADD #6
        CALL BOXED
        LDA WL
        STA ML
        LDA WH
        STA MH
        LDA #2
        ADDW GOON2
        LDA SP
        CALL STOW
        LDA SP
        CALL STOW
        LDA SP
        STA UL
        CALL PACK
        LDA FP
        SUB #2
        CALL STKFLD
        LDA ML
        STA VL
        LDA MH
        STA VH
        LDA WH
        PUTV
GOON3:  LDA FP                  ; and now b
        SUB #1
        CALL STKFLD
        CALL GETW
        LDA VL
        STA CKNEXT
        LDA VH
        STA CKNEXT+1
        PLANT                   ; (while it runs that field is nil: the collector must not look at an old stack)
        AT0
        STI #0
        STI #0
        LDA FP
        SUB #1
        GETV
        LDA CKNEXT+1
        JZ  GOON5
        CALL OPEN
        LDA CK
        STA SP
        STA BOT
        CALL UNSPILL/UNSP0
        LDA SP
        SUB #2
        STA FP
        LDA #1
        JMP LEAVEX
GOON5:  LDA #S_RUN              ; it has not run yet: it gets the message run
; ---- V gets the message A, and nothing else is under way. When it is done the prompt comes
FRESH:  STA S
        CALL EMPTY
        STC FP,#0
        STC IPL,#BACK+1
        STC IPP,#0
        JMP SEND0G
EMPTY:  STC SP,#2
        STC BOT,#2
        LDM BOTH
        STI #0
        STI #0                  ; (CHL and CHH)
        STI #0
        RET EMPTY
; ---- W = where the first field is of the object that the stack's word A holds
STKFLD: GETV
        LDA VL
        ADD #2
        STA WL
        LDA VH
        ADC #0
        STA WH
        RET STKFLD
; ---- A = the byte at M, and M goes on by one
FETCH:  LDA ML
        INM
        LMPA
        STA T
        INC ML
        JNZ FETCH1
        INC MH
FETCH1: LDA T
        RET FETCH
; ---- A = the high byte of this frame's number, if all words of the stack are counted. FP is the low one
FRAMENO:
        LDA FP
        SUB BOT
        LDA BOTH
        ADC #0
        RET FRAMENO

; ---- It is not. Then LOOKUP finds it, and it goes into the table
MISS:   STC P,#0
MISSG:  LDA C
        STA K
MISSK:  CALL LOOKUP
        LDA WH
        JZ  NOBODY
        LDA C
        LML X,#>CSEL
        STA M+
        LDA P
        LML X,#>CPAG
        STA M+
        LDA WL
        ADD #6
        LML X,#>CMETL
        STA M+
        LDA WH
        ADC #0
        LML X,#>CMETP
        STA M+
        JMP HIT
; ---- W = the method of class K for message S and P, or of the class above it, and so on. WH = 0: there is none
LOOKUP: LDA P                   ; every message has a chain of the methods for it. Its beginning is in two pages
        ADD A
        ADD #>SELS
        LML S
        LMH A
        LDA M+
        STA ML
        LDA P
        ADD A
        ADD #>SELS+$100
        LML S
        LMH A
        LDA M+
        STA MH
LOOK1:  LDA ML                  ; a class: from the first method
        STA WL
        LDA MH
        STA WH
LOOK2:  LDA WH
        JZ  LOOK4
        LDA WL+
        LMPA                    ; whose is it?
        XOR K
        JZ  LOOK5
        LDA WL+                 ; the next one
        LMP
        INM
        LDA M+
        STA CNT
        LDA WL+
        LMP
        INM
        INM
        LDA M+
        STA WH
        LDA CNT
        STA WL
        JMP LOOK2
LOOK4:  LML K,#>SUPER
        LDA M+
        STA K
        JNZ LOOK1
LOOK5:  RET LOOKUP

; ---- The rest of the messages: those from 256 up, and of more than three arguments
        PLACE O_SEND0_1
        LDA #0
        JMP SENDP
        PLACE O_SEND1_1
        LDA #1
        JMP SENDP
        PLACE O_SEND2_1
        LDA #2
        JMP SENDP
        PLACE O_SEND3_1
        LDA #3
        JMP SENDP
SENDP:  STA X                   ; X = how many arguments
        STC P,#1
        NXA IPL
        STA S
        JMP SENDQ
        PLACE O_SENDX           ; three bytes: how many, and the message's number, the high byte first
        ARG2
        STA P
        NXA IPL
        STA S
SENDQ:  CALL FINDR
        LML A,#>CSEL            ; (as SENDC, but with P)
        LDA M+
        XOR C
        JNZ MISSG
        LML X,#>CPAG
        LDA M+
        XOR P
        JNZ MISSG
        JMP HIT
        PLACE O_SUPER           ; the same three bytes, and the class where the search begins
        ARG2
        STA P
        NXA IPL
        STA S
        NXA IPL
        STA K
        CALL FINDR
        STC C,#0                ; (it goes into the table as class 0's, which is nobody: so it is never found there again)
        STC X,#0
        JMP MISSK
IPADD:  ADDS IPL
        JNC IPADD1
        INC IPP
IPADD1: RET IPADD
; ---- Push V. X is how many arguments. T = where the receiver is, C = its class, and A and X = where in the table
FINDR:  PUSHV
        SUB #1
        SUB X
        STA T
        LML A,#>STKL
        LDA M+
        SHR A
        JC  FINDR1
        ADD A
        LML T,#>STKH
        LMPA
        JMP FINDR2
FINDR1: LDA #C_INTEGER
FINDR2: STA C
        XOR S
        STA X
        RET FINDR

; ---- Nobody understands it. So the receiver is sent doesNotUnderstand: with the message's name. Its arguments go
NOBODY: LDA S
        XOR #S_DOESNOTUNDERSTAND
        OR  P
        JZ  E_READX             ; (and not even that)
        LDA T
        ADD #1
        STA SP
        CALL NAMEOF
        STC S,#S_DOESNOTUNDERSTAND
        JMP SEND1G
; ---- V = the name of the message S and P
NAMEOF: LDM H
        STI #0
NOB1:   LML H,#>NAMES           ; a name knows its number, but not the other way: all names are gone through
        LDA M+
        STA WL
        LDA H
        OR  #$80
        LML A,#>NAMES
        LDA M+
        STA WH
NOB2:   LDA WH
        JNZ NOB3
        INC H
        JMP NOB1
NOB3:   CALL NUMOF
        XOR P
        JNZ NOB4
        LDA RL
        XOR S
        JNZ NOB4
        LDA WL+                 ; a capital: then it is a global's number
        LMP
        INM
        INM
        INM
        INM
        INM
        INM
        LDA M+
        SUB #'A'
        SUB #26
        JNC NOB5
NOB4:   CALL NEXTW,NOB2
NOB5:   LDA WL
        ADD #4
        STA VL
        LDA WH
        ADC #0
        STA VH
        RET NAMEOF
; ---- W is a name: W = the next one of its chain
NEXTW:  LDA WL+
        LMPA
        STA CNT
        LDA WL+
        LMP
        INM
        LDA M+
        STA WH
        LDA CNT
        STA WL
        RET NEXTW
; ---- W is a name: RL and A = its number
NUMOF:  LDA WL+
        LMP
        INM
        INM
        LDA M+
        STA RL
        LDA WL+
        LMP
        INM
        INM
        INM
        LDA M+
        RET NUMOF

; ---- The end of a method of \1 arguments. V is the answer
        MACRO LEAVE
        LML FP,#>STKH
        LDA M+
        STA IPP
        LML FP,#>STKL
        LDA M+
        STA IPL
        LDA FP
        SUB #\1+1
        STA SP
        INC FP                  ; (and not INM: the stack goes round)
        LML FP,#>STKL
        LDA M+
        STA FP
        NEXT
        ENDM
        PLACE O_RET_0
        LEAVE 0
        PLACE O_RET_1
        LEAVE 1
        PLACE O_RET_2
        LEAVE 2
        PLACE O_RETX
        LDA M+
        JMP LEAVEX
        PLACE O_RS_0            ; the same with self as the answer
        FRAMEV 255
        LEAVE 0
        PLACE O_RS_1
        FRAMEV 254
        LEAVE 1
        PLACE O_RS_2
        FRAMEV 253
        LEAVE 2
        PLACE O_RSX
        LDA M+
        STA X
        XOR #$FF
        ADD FP
        GETV
        LDA X
        JMP LEAVEX
LEAVEX: STA X
        LML FP,#>STKH
        LDA M+
        STA IPP
        LML FP,#>STKL
        LDA M+
        STA IPL
        LDA X
        XOR #$FF
        ADD FP
        STA SP
        INC FP                  ; (and not INM: the stack goes round)
        LML FP,#>STKL
        LDA M+
        STA FP
        NEXT
        PLACE O_HALT
        JMP REPL                ; a typed line is done
; ---- ^ inside a block: leave the method that the block is written in. V is its frame, as a number, and the answer is on the stack
        PLACE O_NLR
        LDA M+
        STA X
        LDA VH
        ADD #0
        SHR A
        STA S
        LDA VL
        SHR A
        STA CNT
        CALL POPV
NLR1:   LDA FP                  ; is that method still under way? Then its frame is one of those above
        XOR CNT
        JNZ NLR3
        CALL FRAMENO
        XOR S
        JZ  NLR2
NLR3:   LML FP,#>STKH           ; a way back in page 0: the end of the line, or UNSPILL
        LDA M+
        JNZ NLR4
        LML FP,#>STKL
        LDA M+
        XOR #BACK-1
        JZ  E_ENDEDX
        CALL UNSPILL
NLR4:   INC FP
        LML FP,#>STKL
        LDA M+
        STA FP
        JMP NLR1
NLR2:   LDA X
        JMP LEAVEX
E_ENDEDX:
        FAILS ENDED

; ============================================================
;  Memory
; ============================================================
; ---- Room for A bytes, an even number and 254 at the most. W is their address. TAKE: the same for N bytes
ROOM:   LDM NL
        STA M+
        STI #0
TAKE:   LDA HPL
        STA WL
        LDA HPH
        STA WH
        LDA NL
        ADDS HPL
        LDA NH
        ADCS HPH
        JC  MORE
        LDA HEL
        SUB HPL
        LDA HEH
        SBB HPH
        JC  MORE
        RET ROOM

; ---- The collector. Memory is given out from one run of free bytes, from HP up to HE. When that is too short MORE looks for the next one. It goes on
;      from HE, from one thing to the one behind it. What has a mark is in use: it loses the mark, and is passed over. What has none was not found when
;      GC last looked, and so it is free. At the end of memory GC marks again all that can be reached, and MORE begins anew at BASE.
;      Nothing is moved. So nothing has to be put right, and memory can come to be in pieces.
;      What is left of a run that is too short becomes a row of small dead objects, so that one can always go from thing to thing.
;      Below BASE are the library's names and methods. Names and methods that are made later have a 0 before them where an object has its class: they stay
MORE:   LDA WL                  ; nothing was taken
        STA HPL
        LDA WH
        STA HPH
        STC T,#13               ; the registers are put away, all but HP
MORE1:  LML T
        LDA M+
        LML T,#>KEPT
        STA M+
        DEC T
        JNN MORE1
        LDA NL
        STA NEEDL
        LDA NH
        STA NEEDH
        STC GONE,#0
MORE2:  LDA HEL
        STA WL
        LDA HEH
        STA WH
        XOR #>END
        JZ  MORE4
        CALL SIZES
        LDA S
        SHR A
        JC  MORE4
        LDA NL                  ; no mark: it joins the run
        ADDS HEL
        LDA NH
        ADCS HEH
        JMP MORE2
MORE4:  LDA HEL                 ; is the run long enough now?
        SUB HPL
        STA T
        LDA HEH
        SBB HPH
        STA X
        LDA T
        SUB NEEDL
        LDA X
        SBB NEEDH
        JNC MORE9
MORE5:  LDA HPL                 ; no
        XOR HEL
        JNZ MORE6
        LDA HPH
        XOR HEH
        JZ  MORE7
MORE6:  LDA HPL+                ; a dead object: class 1, and nothing in it
        LMP
        STI #1
        STI #0
        LDA #2
        ADDS HPL
        JNC MORE5
        INC HPH
        JMP MORE5
MORE7:  LDA HEH
        XOR #>END
        JZ  MORE8
        LDA C                   ; the thing with the mark, at W
        JZ  MORE7A
        LDA WL+
        LMP
        INM
        DEC M+
MORE7A: LDA NL
        ADDS HEL
        STA HPL
        LDA NH
        ADCS HEH
        STA HPH
        STA TOP+1
        LDA HPL
        STA TOP
        JMP MORE2
MORE8:  LDA GONE
        JNZ FULL
        INC GONE
        CALL GC
        CALL BASEHP
        LDA HPL
        STA HEL
        STA TOP
        LDA HPH
        STA HEH
        STA TOP+1
        JMP MORE2
MORE9:  CALL REGS
        LDA NEEDL
        STA NL
        LDA NEEDH
        STA NH
        JMP TAKE
REGS:   STC T,#13               ; the registers as they were
MORE9A: LML T,#>KEPT
        LDA M+
        LML T
        STA M+
        DEC T
        JNN MORE9A
        RET REGS
FULL:   CALL REGS
        LDA NEEDH
        XOR #$FF
        JZ  SEALED
        LDA BOTH                ; is it full of the stack? Then a method calls itself for ever
        SUB #32
        JNC E_DEEPX
        FAILS MEMORY
BASEHP: LML #BASE,#0            ; HP = where memory begins
        LDA M+
        STA HPL
        LML #BASE+1,#0
        LDA M+
        STA HPH
        RET BASEHP

; ---- <51>: get ready for the image. All that is free becomes small dead objects, and no mark is left: more memory was asked for than there can be, so MORE has gone
;      through all of it. What lies behind the last thing in use is one run again, and FREE says where: up to there an image has to go
        PLACE PRIM+51
        STC NL,#0
        STC NH,#$FF
        CALL ROOM/TAKE          ; (it comes back at FULL)
SEALED: LDA TOP
        STA HPL
        LML #FREE,#0
        STA M+
        LDA TOP+1
        STA HPH
        LML #FREE+1,#0
        STA M+
        NEXT

; ---- W is a thing in memory: C = its class, S = its size byte, with the mark, U = how many it has, N = all its bytes, X = how many come before the first.
;      BYTES: the last two from C, and U, which is in N too
SIZES:  LDA WL+
        LMPA
        STA C
        LDA WL+
        LMP
        INM
        LDA M+
        STA S
        STC UH,#0
        LDA S
        AND #$FE
        XOR #$FE
        JZ  SIZES1
        XOR #$FE
        ADD #0
        SHR A
        STA UL
        JMP SIZES2
SIZES1: LDA WL+
        LMP
        INM
        INM
        LDA M+
        STA UL
        LDA WL+
        LMP
        INM
        INM
        INM
        LDA M+
        STA UH
SIZES2: LDA UL
        STA NL
        LDA UH
        STA NH
BYTES:  LML C,#>KIND
        LDA M+
        JNZ BYTES1
        LDA NL                  ; words
        ADDS NL
        LDA NH
        ADCS NH
        JMP BYTES2
BYTES1: LDA NL                  ; a text: with a 0 behind it, and an even number
        ADD #2
        AND #$FE
        STA NL
        JNC BYTES2
        INC NH
BYTES2: STC X,#2
        LDA UH
        JNZ BYTES3
        LDA UL
        SUB #127
        JC  BYTES4
BYTES3: STC X,#4
BYTES4: LDA X
        ADDS NL
        JNC BYTES5
        INC NH
BYTES5: RET SIZES

; ---- GC: mark all that can be reached from V, the stack in memory, the globals and the stack
GC:     STC LP,#0
        STC OVER,#0
        CALL MARKV
        LDA #G_PROCESSOR        ; PR goes through the processes later. It begins with Processor, whose second field is the first of them
        CALL GLOBV
        LDA VL
        STA PR
        LDA VH
        STA PR+1
        LDA CHL                 ; (the parts of the stack in memory are objects that hang together)
        STA VL
        STA CKNEXT
        LDA CHH
        STA VH
        STA CKNEXT+1
        CALL MARKV
        STC G,#0
GC1:    LDA G
        CALL GLOBV
        CALL MARKV
        INC G
        JNZ GC1
        LDA BOT                 ; the stack, from the top down. Every frame has two words that are no values, at FP and behind it
        STA CKBOT
        STC MH,#0               ; (M = 0: these words are still in the stack's pages. If not, it is where the next one is in memory)
GC2:    LDA SP
        XOR CKBOT
        JZ  GC6
        DEC SP
        LDA MH
        JNZ GC3
        LDA SP
        GETV
        JMP GC4
GC3:    CALL FETCH
        STA VL
        CALL FETCH
        STA VH
GC4:    LDA FP
        XOR SP
        JNZ GC5
        LDA LINK                ; the way back. Then the frame below begins
        STA FP
        JMP GC2
GC5:    LDA FP
        ADD #1
        XOR SP
        JNZ GC5A
        LDA VL                  ; where that is
        STA LINK
        JMP GC2
GC5A:   CALL MARKV,GC2
GC6:    LDA CKNEXT+1            ; on in the next part, if there is one
        JZ  GC6A
        CALL OPEN,GC2
GC6A:   LDA PR+1                ; the next process. Its second field is the one after it
        JZ  GC7
        LDA #4
        CALL PRFLD
        LDA VL
        STA PR
        LDA VH
        STA PR+1
        JZ  GC7
        LDA #2                  ; its stack, if it stands still. It begins with where its top was. See <50>
        CALL PRFLD
        LDA VL
        STA CKNEXT
        STA WL
        LDA VH
        STA CKNEXT+1
        JZ  GC6A
        STA WH
        LDA #2
        ADDW GC6B
        CALL GETW
        LDA VL
        STA SP
        SUB #2
        STA FP
        JMP GC6
PRFLD:  ADD PR                  ; V = the word A bytes into the process
        STA WL
        LDA PR+1
        ADC #0
        STA WH
        CALL GETW
        RET PRFLD
; The list was too short somewhere: things have a mark, and what is in them was not looked at. So look at everything with a mark again
GC7:    LDA OVER
        JZ  GC9
        STC OVER,#0
        CALL BASEHP
GC8:    LDA HPL
        STA WL
        LDA HPH
        STA WH
        XOR #>END
        JZ  GC7
        CALL SIZES
        LDA NL
        ADDS HPL
        LDA NH
        ADCS HPH
        LDA S
        SHR A
        JNC GC8
        LDA C
        JZ  GC8
        LML A,#>KIND
        LDA M+
        JNZ GC8
        CALL MARKV/SCANW,GC8
GC9:    RET GC
; ---- V gets a mark, and everything that can be reached from it. W goes through the fields of a thing up to R. If a field is a thing that has fields itself,
;      W and R go on the list, and that one is gone through first. If nothing is left to do behind it they need not: so a chain by the last field takes no room
MARKV:  CALL NOTE
        JZ  SCAN9
SCAN:   LDA VL
        STA WL
        LDA VH
        STA WH
SCANW:  CALL SIZES
        LDA C
        XOR #C_BLOCK
        JNZ SCAN1
        STC X,#4                ; of a block only the row of variables around it
        LDM NL
        STI #6
        STI #0
SCAN1:  LDA WL
        ADD NL
        STA RL
        LDA WH
        ADC NH
        STA RH
        LDA X
        ADDW SCAN2
        LDA WL
        XOR RL
        JNZ SCAN3
        LDA WH
        XOR RH
        JZ  SCAN5
SCAN3:  CALL GETW
        LDA #2
        ADDW SCAN3A
        CALL NOTE
        JZ  SCAN2
        LDA WL
        XOR RL
        JNZ SCAN4
        LDA WH
        XOR RH
        JZ  SCAN
SCAN4:  LDA WL
        LML LP,#>LISTA
        STA M+
        LDA WH
        LML LP,#>LISTB
        STA M+
        LDA RL
        LML LP,#>LISTC
        STA M+
        LDA RH
        LML LP,#>LISTD
        STA M+
        INC LP
        JNZ SCAN
        DEC LP                  ; it is full
        STC OVER,#1
        JMP SCAN2
SCAN5:  LDA LP
        JZ  SCAN9
        DEC LP
        LML LP,#>LISTA
        LDA M+
        STA WL
        LML LP,#>LISTB
        LDA M+
        STA WH
        LML LP,#>LISTC
        LDA M+
        STA RL
        LML LP,#>LISTD
        LDA M+
        STA RH
        JMP SCAN2
SCAN9:  RET MARKV
; ---- V gets its mark. A = 0 if there is nothing to go through in it: it is a number, a text, or had its mark already
NOTE:   LDA VL
        SHR A
        JC  NOTE9
        LDA VL+
        LMP
        INM
        LDA M+
        SHR A
        JC  NOTE9
        LDA VL+
        LMP
        INM
        INC M+
        LDA VL+
        LMPA
        LML A,#>KIND
        LDA M+
        XOR #1
        RET NOTE
NOTE9:  LDA #0
        RET NOTE

; ---- W = a new object like a Block, with A bytes behind its size
BOXED:  STA CNT
        ADD #2
        CALL ROOM
        PLANT
        LDA CNT
        AT0
        STI #C_BLOCK
        STA M+
        RET BOXED
; ---- W = A bytes that stay for ever: for a name or a method
STAY:   CALL BOXED
        LDA CNT
        OR  #1
        AT0
        STI #0
        STA M+
        LDA #2
        ADDW STAY1
        RET STAY

; ---- A new object of class C with N fields or characters, all nil or 0. W = its address, and X = how many bytes stand before them: 2 or 4
NEWOBJ: LDA NL
        STA UL                  ; U = how many,
        LDA NH
        STA UH
        CALL SIZES/BYTES
        CALL ROOM/TAKE
        PLANT                   ; 0 everywhere: first what is over whole pages of 256 bytes
        LDA NL
        JZ  NEWOBJ7
        AT0
NEWOBJ6:
        STI #0
        STI #0
        SUB #2
        JNZ NEWOBJ6
NEWOBJ7:
        LDA NH
        JZ  NEWOBJ9
        LDA HPH                 ;   and then those: the last is just before HP
        SUB NH
        LML HPL,#>SCR
        STA M+
        LDA #0
        LML HPL,#>SCR
        LMH M+
NEWOBJ8:
        STI #0
        STI #0
        SUB #2
        JNZ NEWOBJ8
        DEC NH
        JMP NEWOBJ7
NEWOBJ9:
        PLANT
        LDA C                   ; its class,
        AT0
        STA M+
        LDA UL
        ADD A
        STA T
        LDA X
        XOR #2
        JZ  NEWOBJA
        LDA UL                  ;   the count in the next two bytes if it is big,
        AT0
        INM
        INM
        STA M+
        LDA UH
        AT0
        INM
        INM
        INM
        STA M+
        STC T,#$FE
NEWOBJA:
        LDA T                   ;   and the size
        AT0
        INM
        STA M+
        RET NEWOBJ
; ---- Store A at W, and W goes on by one
STOW:   STA T
        PLANT
        LDA T
        AT0
        STA M+
        INC WL
        JNZ STOW1
        INC WH
STOW1:  RET STOW
; ---- N bytes from U to W
COPY:   LDA NL
        OR  NH
        JZ  COPY3
        LDA UL+
        LMPA
        CALL STOW
        INC UL
        JNZ COPY1
        INC UH
COPY1:  LDA NL
        JNZ COPY2
        DEC NH
COPY2:  DEC NL
        JMP COPY
COPY3:  RET COPY
WTOV:   LDA WL                  ; V = W
        STA VL
        LDA WH
        STA VH
        RET WTOV

; ============================================================
;  Blocks
; ============================================================
; ---- A block: an object of three words, where its codes are, the row of variables around it, and how many arguments it takes.
;      Two bytes stand behind the code: how many arguments, and $80 if it uses a row, and how long the block's codes are. Then they come
        PLACE O_PUBLK
        PUSHV
        JMP BLK
        PLACE O_LDBLK
        JMP BLK
BLK:    ARG2
        LDA X                   ; a typed line will soon be gone: so its block takes its codes with it, behind the three words
        AND #LINEBLOCK
        JZ  BLK1
        LDA UL
        ADD #1
        AND #$FE
BLK1:   ADD #6
        CALL BOXED
        LDA IPL                 ; its codes begin after the byte that IP is on
        ADD #1
        AT0
        INM
        INM
        STA M+
        LDA IPP
        ADC #0
        AT0
        INM
        INM
        INM
        STA M+
        STI #0                  ; (no row)
        STI #0
        LDA X
        JNN BLK2
        LDA FP
        ADD #2
        STA T
        LML A,#>STKL
        LDA M+
        AT0
        INM
        INM
        INM
        INM
        STA M+
        LML T,#>STKH
        LDA M+
        AT0
        INM
        INM
        INM
        INM
        INM
        STA M+
BLK2:   LDA X
        AND #$3F
        ADD A
        OR  #1
        AT0
        INM
        INM
        INM
        INM
        INM
        INM
        STA M+
        STI #0
        CALL WTOV
        LDA UL
        STA Z
        LDA CNT
        SUB #6
        JZ  BLK4
        STA NL
        STC NH,#0
        LDA IPL
        ADD #1
        STA UL
        LDA IPP
        ADC #0
        STA UH
        LDA #8
        ADDW BLK3
        LDA WL                  ; its codes are here. (SCR still has what PLANT put there)
        LML VL,#>SCR
        LMH M+
        INM
        INM
        STA M+
        LDA WH
        LML VL,#>SCR
        LMH M+
        INM
        INM
        INM
        STA M+
        CALL COPY
BLK4:   LDA Z
        CALL IPADD
        NEXT

; ---- value: run a block. \1 is how many arguments
        MACRO RUNBLK
        PUSHV
        SUB #\1+1
        STC X,#\1+\1+1
        JMP RUN
        ENDM
        PLACE O_VALUE0
        RUNBLK 0
        PLACE O_VALUE1
        RUNBLK 1
        PLACE O_VALUE2
        RUNBLK 2
        LOOSE WHOLE
RUN:    STA T                   ; T = where the block is on the stack, and X = twice the number of arguments, and 1
        LML A,#>STKL
        LDA M+
        STA WL
        SHR A
        JC  RUNX0
        LML T,#>STKH
        LDA M+
        STA WH
        LDA WL+
        LMPA
        XOR #C_BLOCK
        JNZ RUNX
        INM
        INM
        INM
        INM
        INM
        LDA M+
        XOR X
        JNZ E_COUNTX
        LDA IPL
        LML SP,#>STKL
        STA M+
        LDA IPP
        LML SP,#>STKH
        STA M+
        INC SP
        LDA FP
        LML SP,#>STKL
        STA M+
        INC SP
        SUB #2
        STA FP
        LDA WL+
        LMP
        INM
        INM
        INM
        LDA M+
        STA IPP
        LDA WL+
        LMP
        INM
        INM
        LDA M+
        STA IPL+
        JMP ENTER
E_COUNTX:
        FAILS COUNT
RUNX0:  STC C,#C_INTEGER
        JMP RUNX1
RUNX:   XOR #C_BLOCK            ; (its class again)
        STA C
RUNX1:  STC S,#S_VALUE0         ; no block: then value, value: or value:value: is a message like any other
        LDA X
        XOR #1
        JZ  RUNX2
        STC S,#S_VALUE1
        XOR #2
        JZ  RUNX2
        STC S,#S_VALUE2
RUNX2:  LDA C
        JMP SENDC

; ---- A row for the variables that blocks share. Its bytes: how many words, and where the block itself is from FP (0: a method)
        PLACE O_ENVNEW
        ARG2
        LDA X
        ADD A
        ADD #2
        CALL ROOM
        PLANT
        LDA X
        ADD A
        AT0
        STI #C_ENV
        STA M+
ENV3:   STI #0
        STI #0
        SUB #2
        JNZ ENV3
        LDA UL
        JZ  ENV5
        STA X
        CALL OUTER              ; the row around it is in the block's word 2
        PLANT
        LDA UL
        AT0
        INM
        INM
        STA M+
        LDA UH
        AT0
        INM
        INM
        INM
        STA M+
ENV5:   LDA FP
        ADD #2
        STA T
        LDA WL
        LML T,#>STKL
        STA M+
        LDA WH
        LML T,#>STKH
        STA M+
        NEXT
        PLACE O_ENVGET
        LDA M+
        STA X
        CALL OUTER
        LDA FP
        ADD #2
        STA T
        LDA UL
        LML T,#>STKL
        STA M+
        LDA UH
        LML T,#>STKH
        STA M+
        NEXTN 2
OUTER:  LDA FP                  ; U = the word 2 of the block that is at FP + X
        ADD X
        STA T
        LML A,#>STKL
        LDA M+
        LML T,#>STKH
        LMP
        INM
        INM
        INM
        INM
        LDA M+
        STA UL
        LML T,#>STKL
        LDA M+
        LML T,#>STKH
        LMP
        INM
        INM
        INM
        INM
        INM
        LDA M+
        STA UH
        RET OUTER
        PLACE O_HOME            ; the frame, as a number: what ^ in a block needs
        CALL FRAMENO
        STA VH
        LDA FP
        ADD A
        OR  #1
        STA VL
        LDA VH
        ADC VH
        STA VH
        NEXT

; ============================================================
;  Rows of things
; ============================================================
; ---- at: The commonest first: an Array of up to 63 things
        PLACE O_AT
        LDA VL
        SHR A
        JNC ATX
        DEC SP                  ; W = the object
        LML A,#>STKL
        LDA M+
        STA WL
        SHR A
        JC  ATX1
        LML SP,#>STKH
        LDA M+
        STA WH
        JMP AT1
AT1:    LDA WL+
        LMPA
        XOR #C_ARRAY
        JNZ AT2
        LDA M+                  ; its size in bytes
        JN  AT3
        OR  #1
        SUB VL                  ; V is twice the number and 1, so it is too much if it is more than the size and 1
        JC  ATX1
        LDA VH
        JNZ ATX1
        LDA VL
        SUB #1
        JZ  ATX1                ; number 0
        ADD WL                  ; the thing number n is 2n bytes from the object's beginning
        STA WL+
        JC  ATC
        LMPA
        STA VL
        LDA WL+
        LMP
        INM
        LDA M+
        STA VH
        NEXT
ATC:    INC WH
        CALL GETW
        NEXT
AT2:    XOR #C_ARRAY
        XOR #C_STRING
        JNZ ATX1
AT3:    CALL ELEM
        JNZ ATX1
GETEL:  LDA X                   ; the thing at W, for which X is 1 if it is a byte
        JNZ GETEL1
        CALL GETW
        NEXT
GETEL1: LDA WL+
        LMPA
        STA T
        LDA C
        XOR #C_BYTEARRAY
        JZ  GETEL2
        LDA T
        ADD A
        STA VL
        STC VH,#>CHARS
        NEXT
GETEL2: LDA T
        CALL NUMV
        NEXT
ATX1:   INC SP
ATX:    STC S,#S_AT             ; anything else: the message is sent, and what the library has for it says what is wrong
        JMP SEND1G
; ---- W is an object, and V a number. W = where its thing number V is, C = its class, X = 1 if that is a byte and 0 if it is a word.
;      A = 0. If there is no such thing A is 1
ELEM:   LDA WL+
        LMPA
        STA C
        LDA WL+
        LMP
        INM
        LDA M+
        AND #$FE
        STA NL                  ; N = twice the count,
        STC NH,#0
        STC K,#0                ;   and K = 2 if two more bytes stand before the first thing
        XOR #$FE
        JNZ ELEM1
        STC K,#2
        LDA WL+
        LMP
        INM
        INM
        LDA M+
        STA NL
        LDA WL+
        LMP
        INM
        INM
        INM
        LDA M+
        STA NH
        LDA NL
        ADDS NL
        LDA NH
        ADCS NH
ELEM1:  LDA VL
        SHR A
        JNC ELEM9
        LDA VH
        JN  ELEM9
        LDA VL
        XOR #1
        OR  VH
        JZ  ELEM9               ; 0
        LDA NL
        OR  #1
        SUB VL
        LDA NH
        SBB VH
        JC  ELEM9
        LML C,#>KIND
        LDA M+
        STA X
        JNZ ELEM2
        LDA VL                  ; words: twice the number, and K
        SUB #1
        STA NL
        LDA VH
        STA NH
        JMP ELEM3
ELEM2:  INC K                   ; bytes: the number, and one more
        LDA VH
        ADD #0
        SHR A
        STA NH
        LDA VL
        SHR A
        STA NL
ELEM3:  LDA NL
        ADDS WL
        LDA NH
        ADCS WH
        LDA K
        ADDW ELEM4
        LDA #0
        RET ELEM
ELEM9:  LDA #1
        RET ELEM

        PLACE O_ATPUT
        LDA SP                  ; the object is two down, and its number one down
        SUB #2
        STA T
        LML A,#>STKL
        LDA M+
        STA WL
        SHR A
        JC  PUTX
        LML T,#>STKH
        LDA M+
        STA WH
        LDA WL+
        LMPA
        XOR #C_ARRAY
        JNZ PUTX
        CALL PUTEL
        JNZ PUTX
        NEXT
PUTX:   STC S,#S_ATPUT
        JMP SEND2G
; ---- W is an object, the number is on the stack's top, and V is what goes there. A = 0, and both go from the stack. If there is no such
;      thing A is 1, and nothing has changed
PUTEL:  LDA VL
        STA UL
        LDA VH
        STA UH
        CALL POPV
        CALL ELEM
        STA T
        LDA UL                  ; (V is again what goes there)
        STA VL
        LDA UH
        STA VH
        LDA T
        JNZ PUTEL2
        DEC SP
        PLANT
        LDA X
        JNZ PUTEL1
        LDA VL
        AT0
        STA M+
        LDA VH
        AT0
        INM
        STA M+
        LDA #0
        RET PUTEL
PUTEL1: LDA VH                  ; a byte: half of a number, or of a character's address
        SHR A
        LDA VL
        SHR A
        AT0
        STA M+
        LDA #0
        RET PUTEL
PUTEL2: INC SP
        LDA #1
        RET PUTEL

        PLACE O_SIZE
        LDA VL+
        SHR A
        JC  SIZEX
        ADD A
        LMPA
        XOR #C_ARRAY
        JZ  SIZE1
        XOR #C_ARRAY
        XOR #C_STRING
        JNZ SIZEX
SIZE1:  CALL COUNT
        NEXT
SIZEX:  STC S,#S_SIZE
        JMP SEND0G
; ---- V = how many things the object V has, as a number
COUNT:  LDA VL+
        LMP
        INM
        LDA M+
        OR  #1                  ; twice the count is the size in bytes. And 1
        XOR #$FF
        JZ  COUNT1
        XOR #$FF
        STA VL
        STC VH,#0
        RET COUNT
COUNT1: LDA M+
        STA T
        LDA VL+
        LMP
        INM
        INM
        INM
        LDA M+
        STA VH
        LDA T
        ADD A
        STA VL
        LDA VH
        ADC VH
        STA VH
        LDA VL
        OR  #1
        STA VL
        RET COUNT

        PLACE O_ARR             ; an Array of the last so many values. The last is V, and the others are on the stack
        NXA IPL
        STA NL
        STA K
        STC NH,#0
        STC C,#C_ARRAY
        CALL NEWOBJ
        LDA WL
        STA ML
        LDA WH
        STA MH
        LDA HPL                 ; the last one lies just before the first free byte
        STA WL
        LDA HPH
        STA WH
ARR2:   LDA K
        JZ  ARR4
        LDA WL
        SUB #2
        STA WL
        JNC ARR3
        DEC WH
ARR3:   LDA WH
        PUTV
        DEC K
        JZ  ARR4
        CALL POPV,ARR2
ARR4:   LDA ML
        STA VL
        LDA MH
        STA VH
        NEXT

; ---- A text in the program: a new String each time. A byte says how long, and the characters are behind it
        PLACE O_PUSTR
        PUSHV
        JMP STR
        PLACE O_LDSTR
        JMP STR
STR:    NXA IPL
        STA NL
        STC NH,#0
        STA K
        STC C,#C_STRING
        CALL NEWOBJ
        CALL WTOV
        LDA X
        ADDW STR1
        LDA K
        STA NL
        STC NH,#0
        LDA IPL                 ; U = the first character
        ADD #1
        STA UL
        LDA IPP
        ADC #0
        STA UH
        CALL COPY
        LDA K
        CALL IPADD
        NEXT

; ============================================================
;  Primitives. The last argument is V, and the ones before it are on the stack. tools/ref_smalltalk.py has the same list
; ============================================================
        PLACE PRIM+2            ; hash: a thing's bits, as a number
        LDA VL
        OR  #1
        STA VL
        LDA VH
        AND #$7F
        STA VH
        NEXT
        PLACE PRIM+3            ; class
        LDA VL+
        SHR A
        JC  CLASS1
        ADD A
        LMPA
        JMP CLASS2
CLASS1: LDA #C_INTEGER
CLASS2: CALL GLOBV
        NEXT
        PLACE PRIM+4            ; how many fields or characters
        LDA VL
        SHR A
        JC  PCOUNT1
        CALL COUNT
        NEXT
PCOUNT1:
        STC VL,#1               ; (a number has none)
        STC VH,#0
        NEXT
        PLACE PRIM+5            ; one of them
        DEC SP
        LML A,#>STKL
        LDA M+
        STA WL
        SHR A
        JC  E_PLACEX
        LML SP,#>STKH
        LDA M+
        STA WH
        CALL ELEM
        JNZ E_PLACEX
        JMP GETEL
        PLACE PRIM+6            ; and putting one
        LDA SP
        SUB #2
        STA T
        LML A,#>STKL
        LDA M+
        STA WL
        SHR A
        JC  E_PLACEX
        LML T,#>STKH
        LDA M+
        STA WH
        CALL PUTEL
        JNZ E_PLACEX
        NEXT
; ---- A = the number of the class whose object is at W
CLASSNO:
        LDA WL
        ADD #6                  ; its third field
        STA WL
        JNC CLASSN1
        INC WH
CLASSN1:
        LDA WL+
        LMP
        INM
        LDA M+
        SHR A                   ; (the number is twice it, and 1)
        LDA WL+
        LMPA
        SHR A
        RET CLASSNO
; ---- W = the stack's top word, which goes
POPW:   DEC SP
        LML A,#>STKL
        LDA M+
        STA WL
        LML SP,#>STKH
        LDA M+
        STA WH
        RET POPW
; ---- V is a name that is to be sent
SENDNO: CALL SYMNO
        LDA S
        OR  P
        JZ  E_READX
        RET SENDNO
; ---- V is a name: S and P = its number as a message. It gets one if it has none. W = the name. If it begins with a capital it is no message, but the name of a
;      global, and the number that it has is that one's. Then S and P are 0, which nobody understands
SYMNO:  STC S,#0
        STC P,#0
        LDA VL+
        LMP
        INM
        INM
        LDA M+
        SUB #'A'
        JC  SYMNO1
        SUB #26
        JC  SYMNO2
SYMNO1: LDA VL
        SUB #4
        STA WL
        LDA VH
        SBB #0
        STA WH
        CALL NUMB
SYMNO2: RET SYMNO
        PLACE PRIM+7            ; a class and a name: does it understand it?
        CALL SYMNO
        CALL POPW
        CALL CLASSNO
        STA K
        CALL LOOKUP
        LDA WH
        JZ  VFALSE
        LDA WL+                 ;   (and if so, page 0 has at METHOD whose method it is, and at TEXTPOS where its text is)
        LMPA
        LML #METHOD,#0
        STA M+
        STC X,#TEXTPOS
        LDA #3
        ADDW PRIM7A
PRIM7B: LDA WL+
        LMPA
        LML X,#0
        STA M+
        INC WL                  ; (a method lies at an even address, so byte 3 can be the last of a page, but not 4)
        JNZ PRIM7C
        INC WH
PRIM7C: INC X
        XOR #TEXTPOS+3
        JNZ PRIM7B
        JMP VTRUE
        PLACE PRIM+8            ; a thing and a name: send it
        CALL SENDNO
        CALL POPV
        STC X,#0
        LDA #0
        JMP SENDQ
        PLACE PRIM+9            ;   with one argument
        LDA VL
        STA UL
        LDA VH
        STA UH
        CALL POPV
        CALL SENDNO
        LDA UL
        STA VL
        LDA UH
        STA VH
        STC X,#1
        LDA #0
        JMP SENDQ
        PLACE PRIM+10           ; a class and a count: a new object
        LDA VL
        SHR A
        JNC E_NUM
        LDA VH
        JN  E_PLACEX
        ADD #0
        SHR A
        STA NH
        LDA VL
        SHR A
        STA NL
        CALL POPW
        CALL CLASSNO
        STA C
        CALL NEWOBJ
        CALL WTOV
        NEXT
        PLACE PRIM+11           ; send a character to the screen, by its number
        LDA VL
        SHR A
        JNC E_NUM
        LDA VH
        SHR A
        LDA VL
        SHR A
        CALL EMIT
        NEXT
        PLACE PRIM+12           ; an error
        CALL TEXTAT
        JMP ERRU
        PLACE PRIM+13           ; the class with this number
        LDA VH
        SHR A
        LDA VL
        SHR A
        CALL GLOBV
        NEXT
        PLACE PRIM+14           ; a class's object, its name, and the class above it: from now on there is such a class. V = its number
        LDA VL
        STA WL
        LDA VH
        STA WH
        CALL CLASSNO
        STA CNT
        CALL POPV
        LDA VL                  ; (as SYMNO, but the number is one of the globals')
        SUB #4
        STA WL
        LDA VH
        SBB #0
        STA WH
        CALL NUMB/GLOBNUM
        LDA CNT
        LML S,#>SUPER
        STA M+
        LML CNT,#>KIND
        LDA M+
        LML S,#>KIND
        STA M+
        CALL POPV
        LDA VL
        LML S,#>GLOL
        STA M+
        LDA VH
        LML S,#>GLOH
        STA M+
        CALL FORGET
        LDA S
        CALL NUMV
        NEXT
        PLACE PRIM+18           ; a class and a text: compile a method
        CALL WAITTXT
        LDA SP
        SUB #1
        GETV
        LDA VL
        STA WL
        LDA VH
        STA WH
        CALL CLASSNO
        STA CLS
        STC LINEQ,#0
        RUNS COMP
COMPILED:
        LDA WAITS
        STA IPL
        LDA WAITS+1
        STA IPP
        STC WAITS+1,#0
        CALL FORGET
        CALL POPV
        NEXT
        PLACE PRIM+58           ; a text: it is run like a line that was typed. (Who sends it must still have it: the compiler reads it where it is)
        CALL WAITTXT
        JMP DOLINE
; ---- The compiler's text is the one in V, and the method that asks for it waits
WAITTXT:
        CALL TEXTAT
        LDA UL
        STA TXT
        LDA UH
        STA TXT+1
        LDA IPL
        STA WAITS
        LDA IPP
        STA WAITS+1
        RET WAITTXT
        PLACE PRIM+21           ; a character's number
        LDA VL
        OR  #1
        STA VL
        STC VH,#0
        NEXT
        PLACE PRIM+22           ; the character with this number
        LDA VL
        SHR A
        JNC E_NUM
        LDA VL
        AND #$FE
        STA VL
        STC VH,#>CHARS
        NEXT
        PLACE PRIM+30           ; it must be a whole number
        LDA VL
        SHR A
        JNC E_NUM
        NEXT

; ---- Bits. A number's lowest bit is always 1, and stays it
        MACRO BITS
        DEC SP
        LML A,#>STKL
        LDA M+
        \1  VL
        OR  #1
        STA VL
        LML SP,#>STKH
        LDA M+
        \1  VH
        STA VH
        NEXT
        ENDM
        PLACE PRIM+39
        BITS AND
        PLACE PRIM+40
        BITS OR
        PLACE PRIM+41
        BITS XOR
        PLACE PRIM+42           ; the first, shifted: up by V, or down if V is below 0
        LDA VL
        SHR A
        JNC E_NUM
        LDA VH
        ADD A
        LDA VL                  ; X = how often: V's low byte is enough
        SHR A
        STA X
        CALL POPV
SHIFT1: LDA X
        JZ  SHIFT3
        JN  SHIFT2
        DEC X
        LDA VL
        SUB #1
        ADD A
        STA VL
        LDA VH
        ADC VH
        STA VH
        LDA VL
        OR  #1
        STA VL
        JMP SHIFT1
SHIFT2: INC X
        LDA VH
        ADD #0
        SHR A
        STA VH
        LDA VL
        SHR A
        OR  #1
        STA VL
        JMP SHIFT1
SHIFT3: NEXT

; ---- Random numbers. The next is 109 times the last, + 853, 14 bits. N is twice the last. 109 is 64 + 32 + 8 + 4 + 1
        PLACE PRIM+60           ; one to begin with. The next who asks gets another one
        LDA CHANCE
        OR  #1
        STA VL
        LDA CHANCE+1
        AND #$7F
        STA VH
        INC CHANCE+1
        NEXT
        PLACE PRIM+61
        LDA VL
        SUB #1
        STA NL
        STA RL
        LDA VH
        STA NH
        STA RH
        CALL TWICE
        CALL TWICE
        CALL PLUSN              ; 4
        CALL TWICE
        CALL PLUSN              ; 8
        CALL TWICE
        CALL TWICE
        CALL PLUSN              ; 32
        CALL TWICE
        CALL PLUSN              ; 64
        LDA RL
        ADD #$AB                ; 853 twice, and 1, is $06AB
        STA VL
        LDA RH
        ADC #$06
        AND #$7F
        STA VH
        NEXT
TWICE:  LDA NL
        ADDS NL
        LDA NH
        ADCS NH
        RET TWICE
PLUSN:  LDA NL
        ADDS RL
        LDA NH
        ADCS RH
        RET PLUSN

; ---- Texts
ISTEXT: LDA VL+                 ; A = 1 if V is a text
        SHR A
        JC  ISTEXT1
        ADD A
        LMPA
        LML A,#>KIND
        LDA M+
        RET ISTEXT
ISTEXT1:
        LDA #0
        RET ISTEXT
TEXTAT: CALL ISTEXT             ; V must be one: U = its first character, and N = how many
        JZ  E_TEXTX
        LDA VL
        ADD #2
        STA UL
        LDA VH
        ADC #0
        STA UH
        LDA VL+
        LMP
        INM
        LDA M+
        AND #$FE
        XOR #$FE
        JZ  TEXTAT1
        XOR #$FE
        ADD #0
        SHR A
        STA NL
        STC NH,#0
        RET TEXTAT
TEXTAT1:
        LDA UL+
        LMPA
        STA NL
        LDA UL+
        LMP
        INM
        LDA M+
        STA NH
        LDA #2
        ADDS UL
        JNC TEXTAT2
        INC UH
TEXTAT2:
        RET TEXTAT
        PLACE PRIM+46           ; a copy of a text, as a String
        PUSHV
        CALL TEXTAT
        STC K,#1
        JMP JOIN2
        PLACE PRIM+26           ; two texts in one
        PUSHV
        CALL TEXTAT
        LDA NL
        STA ML
        LDA NH
        STA MH
        LDA SP
        SUB #2
        GETV
        CALL TEXTAT
        LDA ML
        ADDS NL
        LDA MH
        ADCS NH
        STC K,#2
JOIN2:  STC C,#C_STRING         ; N characters are wanted, from the K texts on the stack's top
        CALL NEWOBJ
        LDA WL
        STA ML
        LDA WH
        STA MH
        LDA X
        ADDW JOIN3
        LDA SP                  ; the first one. In the end the stack is down to there
        SUB K
        STA SP
        STA Z
JOIN4:  LDA SP
        GETV
        CALL TEXTAT
        CALL COPY
        INC SP
        DEC K
        JNZ JOIN4
        LDA Z
        STA SP
        LDA ML
        STA VL
        LDA MH
        STA VH
        NEXT
; ---- Compare the stack's top text with V, up to the first 0. A = 0: the same. 1: it comes before V. 2: after it
CMPT:   CALL TEXTAT
        LDA UL
        STA RL
        LDA UH
        STA RH
        CALL POPV
        CALL TEXTAT
CMPT1:  LDA RL
        INM
        LMPA
        STA X
        LDA UL+
        LMPA
        STA T
        SUB X
        JC  CMPT3
        JNZ CMPT4
        LDA T
        JZ  CMPT5
        INC UL
        JNZ CMPT2
        INC UH
CMPT2:  INC RL
        JNZ CMPT1
        INC RH
        JMP CMPT1
CMPT3:  LDA #1
        RET CMPT
CMPT4:  LDA #2
CMPT5:  RET CMPT
        PLACE PRIM+27           ; the same text?
        CALL ISTEXT
        JZ  CMPNO
        CALL CMPT
        JZ  VTRUE
        JMP VFALSE
CMPNO:  DEC SP
        JMP VFALSE
        PLACE PRIM+28           ; before it in the dictionary?
        CALL CMPT
        XOR #1
        JZ  VTRUE
        JMP VFALSE
        PLACE PRIM+29           ; a text's hash: the sum of its characters
        CALL TEXTAT
        STC X,#0
HASH1:  LDA UL+
        LMPA
        JZ  HASH3
        ADDS X
        INC UL
        JNZ HASH1
        INC UH
        JMP HASH1
HASH3:  LDA X
        CALL NUMV
        NEXT
        PLACE PRIM+43           ; a text's symbol
        CALL TEXTAT
        STC X,#0
SYMB1:  LDA UL+
        LMPA
        LML X,#>KTXT
        STA M+
        JZ  SYMB3
        INC X
        JZ  E_LONGX
        INC UL
        JNZ SYMB1
        INC UH
        JMP SYMB1
SYMB3:  LDA #0
        CALL NAMED
        CALL WPLUS4
        CALL WTOV
        NEXT
WPLUS4: LDA #4
        ADDW WPLUS41
        RET WPLUS4
        PLACE PRIM+44           ; show a text
        CALL TEXTAT
        CALL SHOWU
        NEXT
SHOWU:  LDA UL+                 ; the characters from U up to a 0 go to the screen
        LMPA
        JZ  SHOWU2
        CALL EMIT
        INC UL
        JNZ SHOWU
        INC UH
        JMP SHOWU
SHOWU2: RET SHOWU
        PLACE PRIM+23           ; a number as a text, to a base. The last digit comes first, so it is written backwards into KTXT
        LDA VH                  ; V = the base
        ADD #0
        SHR A
        STA VH
        LDA VL
        SHR A
        STA VL
        JNC E_NUM
        DEC SP
        LML A,#>STKH
        LDA M+
        STA NH
        STA SGN
        LML SP,#>STKL
        LDA M+
        STA NL
        SHR A
        JNC E_NUM
        LDA SGN
        JNN TEXT1
        LDA #1                  ; below 0: twice it without its sign
        SUB NL
        STA NL
        LDA #0
        SBB NH
        STA NH
TEXT1:  LDA NH                  ;   and half of that
        ADD #0
        SHR A
        STA NH
        LDA NL
        SHR A
        STA NL
        STC K,#0
TEXT2:  CALL UDIV               ; a digit is what is left
        DEC K
        LDA RL
        SUB #10
        JC  TEXT3
        ADD #7                  ; ('A' is 7 behind the digits)
TEXT3:  ADD #'9'+1
        LML K,#>KTXT
        STA M+
        LDA NL
        OR  NH
        JNZ TEXT2
        LDA SGN
        JNN TEXT4
        DEC K
        LML K,#>KTXT
        STI #'-'
TEXT4:  LDA #0
        SUB K
        STA NL
        STA CNT
        STC NH,#0
        STC VH,#0               ; (V is no value, and now it does not look like an object either)
        STC C,#C_STRING
        CALL NEWOBJ
        CALL WTOV
        LDA X
        ADDW TEXT5
        LDA CNT
        STA NL
        STC NH,#0
        LDA K
        STA UL
        STC UH,#>KTXT
        CALL COPY
        NEXT
; ---- What the library needs for the card, the keyboard, and for what went wrong. A byte of RAM: its page and its place in that. A register and a cell are one too
        PLACE PRIM+47           ; what is there
        CALL HALFV
        STA X
        CALL POPV
        CALL HALFV
        LML X,#0
        LMH A
        LDA M+
        CALL NUMV
        NEXT
        PLACE PRIM+48           ; and putting something there
        CALL HALFV
        STA UL
        CALL POPV
        CALL HALFV
        STA X
        CALL POPV
        CALL HALFV
        LML X,#>SCR
        STA M+
        LDA UL
        LML X,#>SCR
        LMH M+
        STA M+
        NEXT
HALFV:  LDA VH                  ; A = the number in V, its low byte
        SHR A
        LDA VL
        SHR A
        RET HALFV
; ---- The next two are what makes files fast: a letter that the library takes by itself costs 1 to 2 ms, and here 5 us
        PLACE PRIM+59           ; <59 a i b j n>: n bytes of the text a, from its byte i on, go into the text b, from its byte j on. They count from 0. Nothing is checked
        CALL HALFR
        LDA RL
        STA ML
        LDA RH
        STA MH
        CALL POPV
        CALL HALFR              ; j
        CALL POPV
        CALL TEXTAT
        LDA UL
        ADD RL
        STA WL
        LDA UH
        ADC RH
        STA WH
        CALL PIECE
        LDA ML
        STA NL
        LDA MH
        STA NH
        CALL COPY
        NEXT
        PLACE PRIM+62           ; <62 a i c>: where is the next byte c in the text a, from its byte i on? If there is none: how many bytes a has
        CALL HALFV
        STA T
        CALL PIECE
        LDA NL                  ; N = how many are left
        SUB RL
        STA NL
        LDA NH
        SBB RH
        STA NH
SEEK1:  LDA NL
        OR  NH
        JZ  SEEK5
        LDA UL+
        LMPA
        XOR T
        JZ  SEEK5
        INC UL
        JNZ SEEK2
        INC UH
SEEK2:  INC RL
        JNZ SEEK3
        INC RH
SEEK3:  LDA NL
        JNZ SEEK4
        DEC NH
SEEK4:  DEC NL
        JMP SEEK1
SEEK5:  LDA RL                  ; V = the number R
        ADD A
        STA VL
        LDA RH
        ADC RH
        STA VH
        INC VL
        NEXT
PIECE:  CALL POPV               ; a text and a number i are on the stack: R = i, U = its byte i, and N = how many it has
        CALL HALFR
        CALL POPV
        CALL TEXTAT
        LDA RL
        ADDS UL
        LDA RH
        ADCS UH
        RET PIECE
HALFR:  LDA VH                  ; R = the number in V. It is not below 0
        SHR A
        STA RH
        LDA VL
        SHR A
        STA RL
        LDA RH
        AND #$7F
        STA RH
        RET HALFR
        PLACE PRIM+49           ; where, a file's number, a sector of it, and 0 to read, 7 to write, or 1 to start the card and then read. File 0 is the list of files
        CALL HALFV
        STA ML
        CALL POPV
        CALL HALFV
        STA MH
        CALL POPV
        CALL HALFV
        STA RL
        LDA ML
        XOR #1
        JNZ SECT1
        STA ML
        CALL SDMNT              ; (it may be another card by now)
SECT1:  LDA RL
        STA C3
        LDA MH
        STA C4
        CALL POPV
        LDA VL                  ; where: in a text, or at a page of RAM
        SHR A
        JNC SECT2
        CALL HALFV
        STA UH
        STC UL,#0
        JMP SECT3
SECT2:  CALL TEXTAT
SECT3:  LDA UL
        STA SDY
        LDA UH
        STA SDY+1
        CALL SDX/SDOFF          ; (the collector works in the card's cells too, and this puts SDSEL right)
        LDA ML
        CALL SDIO
        NEXT
        PLACE PRIM+52           ; the next key, as a number
        CALL KEYIN
        CALL NUMV
        NEXT
        PLACE PRIM+54           ; back to the prompt
        JMP REPL
        PLACE PRIM+55           ; an address in two bytes: the name of the message whose method lies there, or nil. Page 0 has at METHOD whose it is
        CALL HALFV
        STA RL
        CALL POPV
        CALL HALFV
        STA RH
        STC NL,#0               ; N = the best so far
        STC NH,#0
        STC MH,#>SELS
        STC ML,#1               ; M = the message
WHO1:   LDA MH                  ; W = the first method of this message
        LML ML,#0
        LMH A
        LDA M+
        STA WL
        LDA MH
        ADD #1
        LML ML,#0
        LMH A
        LDA M+
        STA WH
WHO2:   LDA WH
        JZ  WHO5
        LDA RL                  ; is it before the address, but behind the best one?
        SUB WL
        LDA RH
        SBB WH
        JC  WHO4
        LDA NL
        SUB WL
        LDA NH
        SBB WH
        JNC WHO4
        LDA WL
        STA NL
        LDA WH
        STA NH
        LDA ML
        STA S
        LDA MH
        STA P
WHO4:   LDA WL                  ; the next one of the same message: its address is behind the method's first byte
        ADD #1
        STA WL
        CALL NEXTW,WHO2
WHO5:   INC ML
        JNZ WHO1
        LDA MH
        ADD #2
        STA MH
        XOR #>NAMES
        JNZ WHO1
        STC VL,#0,#0
        LDA RL                  ; in the library, below BASE, all are methods
        LML #BASE,#0
        SUB M+
        LDA RH
        LML #BASE+1,#0
        SBB M+
        JC  WHO6
        LDA NL                  ; above it there are objects too, and a typed line's block has its codes in one. A method has its size before it: is the address in it?
        LML #BASE,#0
        SUB M+
        LDA NH
        LML #BASE+1,#0
        SBB M+
        JC  WHO7
        LDA RL
        SUB NL
        STA T
        LDA RH
        SBB NH
        JNZ WHO7
        LDA NL
        SUB #1
        STA WL
        LDA NH
        SBB #0
        STA WH
        LDA WL+
        LMPA
        SUB T
        JC  WHO7
WHO6:   LDA NH
        LML NL,#0
        LMH A
        LDA M+
        LML #METHOD,#0
        STA M+
        LDA P                   ; the two pages of this group of 256 messages say which it is
        SUB #>SELS
        ADD #0
        SHR A
        STA P
        CALL NAMEOF
WHO7:   NEXT
        PLACE PRIM+56           ; a name: the global that has it, or nil
        CALL SYMNOG
        LDA RL
        JZ  GLOBN1
        CALL GLOBV
        NEXT
GLOBN1: STC VL,#0,#0
        NEXT
SYMNOG: LDA VL                  ; W = the name in V as it lies in memory, and RL and A = its number
        SUB #4
        STA WL
        LDA VH
        SBB #0
        STA WH
        CALL NUMOF
        RET SYMNOG
        PLACE PRIM+57           ; a file's number: memory is what is in it, from now on
        CALL POLL               ; (not after a Ctrl-C: so that one gets past an image at power-on)
        CALL HALFV
        STA C3
        STC TROUBLE,#$80
        LDA #1
        JMP LOAD0
        PLACE PRIM+53           ; a block and three things: value:value:value:
        PUSHV
        SUB #4
        STC X,#7
        JMP RUN
; ---- The table of the last look-ups is empty from here on: a method has changed, or a class
FORGET: LDA #>CSEL
WIPE:   LMH A                   ; (or page A is all 0)
        LML #0
        LDA #0
FORGET1:
        STI #0
        STI #0
        STI #0
        STI #0
        SUB #4
        JNZ FORGET1
        RET FORGET

; ============================================================
;  The compiler, 1: words
; ============================================================
; It goes through the text once and makes the codes while it reads: there are no trees. Only a text that has real blocks in it (one that is
; not written out as jumps) is gone through a second time. Which variables blocks share is known only at its end, and those lie in memory and
; not on the stack: so the first time finds that out, and the second makes the right codes.
;
; A word of the text is a token. What kind it is is in TK: 0 is the end, a sign that stands alone ()[].;^: is its own character, an
; operator of one sign is that and $80, one of two signs is $80, and the rest are:
T_NAME  = 1             ; a name. Its characters are in KTXT from KP on, with a 0 behind them, and LEN is how many.
T_KEY   = 2             ; a part of a message that has arguments, with its : (the same. And operators too)
T_SET   = 3             ; a name and <- or :=
T_INT   = 4             ; a number: it is in V, as a value
T_CHAR  = 5             ; $a: it is in V too
T_SYM   = 6             ; #abc
T_STR   = 7             ; a text: SRC is on its first character
T_ARR   = 8             ; #(
T_BIG   = 9             ; a number that is too big for a value. Its digits are like a name's characters

; ---- On to the next character: A and CH
STEP:   INC SRC
        JNZ STEP0
        INC SRC+1
STEP0:  LDA SRC
        INM
        LMPA
        STA CH
        RET STEP
; ---- A = the character behind this one
PEEK:   AIM SRC
        INM
        LDA M+
        RET PEEK
; ---- What is CH? A = 1 a letter, 2 a digit, 0 anything else
KINDC:  LDA CH
        SUB #'0'
        SUB #10
        JC  KINDC2
        LDA CH
        OR  #$20                ; (a small letter)
        SUB #'a'
        SUB #26
        JC  KINDC1
        LDA #0
        RET KINDC
KINDC1: LDA #1
        RET KINDC
KINDC2: LDA #2
        RET KINDC
; ---- Past blanks. A = CH
BLANKS: LDA CH
        JZ  BLANKS1
        SUB #33
        JNC BLANKS1
        CALL STEP,BLANKS
BLANKS1:
        LDA CH
        RET BLANKS

; ---- The next token
TOKEN:  CALL STEP/STEP0
TOKEN1: CALL BLANKS
        JZ  TOKTK               ; the end
        XOR #'"'
        JNZ TOKEN3
TOKEN2: CALL STEP               ; "a remark"
        JZ  E_READX
        XOR #'"'
        JNZ TOKEN2
        CALL STEP,TOKEN1
TOKEN3: LDA KP
        STA X
        CALL KINDC
        JZ  TOKEN5
        XOR #2
        JZ  TOKNUM
TOKEN4: CALL PUTCH              ; a name
        CALL KINDC
        JNZ TOKEN4
        LDA CH
        XOR #':'
        JNZ TOKNAM
        CALL PEEK
        XOR #'='
        JZ  TOKNAM
        CALL PUTCH              ; its : belongs to it
        LDA #T_KEY
        JMP TOKTXT
TOKNAM: CALL BLANKS             ; an arrow behind it?
        XOR #':'
        JNZ TOKN1
        CALL PEEK
        XOR #'='
        JZ  TOKSET
        JMP TOKN2
TOKN1:  LDA CH
        XOR #'<'
        JNZ TOKN2
        CALL PEEK
        XOR #'-'
        JZ  TOKSET
TOKN2:  LDA #T_NAME
        JMP TOKTXT
TOKSET: CALL STEP
        CALL STEP
        LDA #T_SET
TOKTXT: STA TK                  ; KTXT has its text up to X: a 0 there
        LML X,#>KTXT
        STI #0
        LDA X
        SUB KP
        STA LEN
        RET TOKEN
TOKTK:  STA TK
        RET TOKEN
PUTCH:  LDA CH                  ; CH goes into KTXT at X, and on to the next
        LML X,#>KTXT
        STA M+
        INC X
        JZ  E_LONGX
        CALL STEP
        RET PUTCH

TOKEN5: LDA CH
        XOR #$27                ; '
        JNZ TOKEN6
        CALL STEP
        LDA #T_STR
        JMP TOKTK
TOKEN6: XOR #$27^'$'
        JNZ TOKEN7
        CALL STEP               ; $a
        JZ  E_READX
        ADD A
        STA VL
        STC VH,#>CHARS
        CALL STEP
        LDA #T_CHAR
        JMP TOKTK
TOKEN7: XOR #'$'^'#'
        JNZ TOKEN9
        CALL STEP               ; #
        XOR #'('
        JNZ TOKEN8
        CALL STEP
        LDA #T_ARR
        JMP TOKTK
TOKEN8: CALL KINDC
        XOR #1
        JZ  TOKSYM
        LDA CH                  ; #+
        JZ  E_READX
        CALL SIGN
        LDA #T_SYM
        JMP TOKTXT
TOKSYM: CALL PUTCH
        CALL KINDC
        JNZ TOKSYM
        LDA CH
        XOR #':'
        JZ  TOKSYM
        LDA #T_SYM
        JMP TOKTXT
TOKEN9: LDA CH                  ; one of the signs that stand alone?
        XOR #'('
        JZ  TOKONE
        XOR #'('^')'
        JZ  TOKONE
        XOR #')'^'['
        JZ  TOKONE
        XOR #'['^']'
        JZ  TOKONE
        XOR #']'^'.'
        JZ  TOKONE
        XOR #'.'^'^'
        JZ  TOKONE
        XOR #'^'^':'
        JZ  TOKONE
        XOR #':'^$3B            ; (a semicolon)
        JZ  TOKONE
        CALL SIGN               ; no: an operator
        LDA Z
        OR  #$80
        JMP TOKTXT
TOKONE: LDA CH
        STA TK
        CALL STEP
        RET TOKEN
; ---- An operator: one sign or two, into KTXT. Z = the sign if it is one, and 0 if it is two
SIGN:   CALL PEEK
        STA T
        XOR #'='                ; the second is a =, or the same as the first. But || is two
        JZ  SIGN1
        LDA CH
        XOR #$7C                ; (the |)
        JZ  SIGN2
        XOR #$7C
        XOR T
        JNZ SIGN2
SIGN1:  CALL PUTCH
        CALL PUTCH
        STC Z,#0
        RET SIGN
SIGN2:  LDA CH
        STA Z
        CALL PUTCH
        RET SIGN

TOKNUM: STC VL,#0               ; a number, in V: ten times what it was, and the next digit. Its digits go into KTXT too
        STC VH,#0
TOKNUM1:
        LDA VH
        SUB #8
        JNC TOKNUM5             ; (2,048 and one more digit)
        LDA VL
        STA WL
        LDA VH
        STA WH
        CALL VTWICE
        CALL VTWICE
        LDA WL
        ADDS VL
        LDA WH
        ADCS VH
        CALL VTWICE
        LDA CH
        SUB #'0'
        ADDS VL
        LDA #0
        ADCS VH
TOKNUM2:
        CALL PUTCH
        CALL KINDC
        XOR #2
        JZ  TOKNUM1
        LDA CH
        XOR #'.'
        JNZ TOKNUM3
        CALL PEEK               ; 3.5
        SUB #'0'
        SUB #10
        JNC TOKNUM3
        FAILS FRACTION
TOKNUM3:
        LDA VH                  ; from 16,384 on it is a name, the compiler sends that one asInteger, and the library makes a long number
        SUB #>16384
        JNC TOKNUM4
        CALL VTWICE             ; as a value: twice it, and 1
        LDA VL
        OR  #1
        STA VL
        LDA #T_INT
        JMP TOKTK
TOKNUM4:
        STC VL,#1               ; (GC looks at V, and half a number could be the address of anything: this is a value)
        LDA #T_BIG
        JMP TOKTXT
TOKNUM5:
        STC VH,#>16384
        JMP TOKNUM2
VTWICE: LDA VL
        ADDS VL
        LDA VH
        ADCS VH
        RET VTWICE

; ============================================================
;  The compiler, 2: names
; ============================================================
; ---- Look for the name that stands in KTXT from A on, up to a 0. W = it, or WH = 0. H = its chain, TS = A, TL = twice its length
FIND:   STA TS
        STA X
        STC H,#0
FIND1:  LML X,#>KTXT            ; the chain is a sum of the characters: twice the sum so far, and the next
        LDA M+
        JZ  FIND2
        STA T
        LDA H
        ADD A
        ADD T
        STA H
        INC X
        JMP FIND1
FIND2:  LDA X
        SUB TS
        ADD A
        STA TL
        JC  E_LONGX             ; over 126 characters
        SUB #253
        JNC E_LONGX
        LDA H
        AND #$7F
        STA H
        LML A,#>NAMES
        LDA M+
        STA WL
        LDA H
        OR  #$80
        LML A,#>NAMES
        LDA M+
        STA WH
FIND3:  LDA WH
        JZ  FIND9
        LDA WL+
        LMP
        INM
        INM
        INM
        INM
        INM
        LDA M+                  ; as long as this?
        AND #$FE
        XOR TL
        JNZ FIND8
        LDA WL
        ADD #6
        STA ML
        LDA WH
        ADC #0
        STA MH
        LDA TS
        STA X
FIND4:  LDA ML                  ; the same characters? The 0 behind both ends it
        INM
        LMPA
        STA T
        LML X,#>KTXT
        XOR M+
        JNZ FIND8
        LDA T
        JZ  FIND9
        INC X
        INC ML
        JNZ FIND4
        INC MH
        JMP FIND4
FIND8:  CALL NEXTW,FIND3
FIND9:  RET FIND
; ---- The same, and if there is no such name yet it is made. W = it
NAMED:  CALL FIND
        LDA WH
        JNZ NAMED3
        LDA TL
        ADD #0
        SHR A
        ADD #8
        AND #$FE
        CALL STAY
        LDA WL
        STA ML
        LDA WH
        STA MH
        LML H,#>NAMES           ; the next one of its chain is the one that was the first
        LDA M+
        CALL STOW
        LDA H
        OR  #$80
        STA X
        LML X,#>NAMES
        LDA M+
        CALL STOW
        LDA ML                  ;   and it is the first now
        LML H,#>NAMES
        STA M+
        LDA MH
        LML X,#>NAMES
        STA M+
        LDA #0                  ; no number yet
        CALL STOW
        LDA #0
        CALL STOW
        LDA #C_SYMBOL
        CALL STOW
        LDA TL
        CALL STOW
        LDA TS
        STA X
NAMED1: LML X,#>KTXT            ; its characters, and the 0
        LDA M+
        STA CNT
        CALL STOW
        INC X
        LDA CNT
        JNZ NAMED1
        LDA WL
        SHR A
        JNC NAMED2
        LDA #0                  ; (up to an even address)
        CALL STOW
NAMED2: LDA ML
        STA WL
        LDA MH
        STA WH
NAMED3: RET NAMED
; ---- W is a name: S and P = its number as a message. GLOBNUM: as a global. If it has none yet it gets the next
GLOBNUM:
        LDA #NGLO
        JMP NUMB1
NUMB:   LDA #NSEL
NUMB1:  STA Z
        CALL NUMOF
        STA P
        LDA RL
        STA S
        OR  P
        JNZ NUMB9
        LML Z,#0
        LDA M+
        STA S
        LML Z,#0
        INM
        LDA M+
        STA P
        LML Z,#0
        INC M+
        JNZ NUMB2
        INC M+
NUMB2:  LDA Z                   ; 255 globals, and 768 messages: the numbers above belong to the library. See LATE in tools/ref_smalltalk.py
        XOR #NGLO
        JZ  NUMB3
        LDA P
        XOR #3
        JZ  E_VARSX
        JMP NUMB4
NUMB3:  LDA P
        JNZ E_VARSX
NUMB4:  PLANT
        LDA S
        AT0
        INM
        INM
        STA M+
        LDA P
        AT0
        INM
        INM
        INM
        STA M+
NUMB9:  RET NUMB

; ============================================================
;  The compiler, 3: codes
; ============================================================
; ---- One more code, A. The jumps that waited for a place to go to come to here
OUT:    STA Y
        CALL ARRIVE
        LDA Y
        STA LASTC
; ---- One more byte (CALL OUT/OUTB)
OUTB:   LML OP,#>CBUF
        STA M+
        INC OP
        XOR #LONGEST
        JZ  E_LONGX
        RET OUT
; ---- The jumps that wait come to here. And what comes next can be jumped to, so nothing is known of the code before it
ARRIVE: LDA PF
        CALL FIX
        LDA PT
        CALL FIX
        STC PF,#0,#0
        STC LASTC,#0
        RET ARRIVE
; ---- A row of jumps comes to here. A = where the distance of the first stands, or 0. In the place of its distance each has the next one's
FIX:    STA X
        JZ  FIX1
        LML X,#>CBUF
        LDA M+
        STA T
        LDA OP
        SUB X
        SUB #1
        LML X,#>CBUF
        STA M+
        LDA T
        JMP FIX
FIX1:   RET FIX
; ---- Is the entry at VE the name that stands in KTXT at KP? A = 0 if it is. Z = how long the entry is
SAME:   LML VE,#>VARS
        LDA M+
        STA Z
        SUB #4
        XOR LEN
        JNZ SAME2
        LDA VE
        ADD #4
        STA X
        LDA KP
        STA Y
SAME1:  LML Y,#>KTXT
        LDA M+
        JZ  SAME2               ; the 0 behind the name: they are the same
        LML X,#>VARS
        XOR M+
        JNZ SAME2
        INC X
        INC Y
        JMP SAME1
SAME2:  RET SAME
; ---- W = the word A bytes into the object V. A = 0 if that is nil
CFIELD: ADD VL
        STA T
        LDA VH
        ADC #0
        STA WH
        LDA T
        LDM WH
        LMPA
        STA WL
        LDA T
        LDM WH
        LMP
        INM
        LDA M+
        STA WH
        RET CFIELD

; ---- One more variable: the name at KP, whose place in the frame is A
DECLARE:
        STA Z
        LDA TK
        XOR #T_NAME
        JNZ E_READX
        LDA VP
        STA X
        ADD #4
        ADD LEN
        JC  E_VARSX             ; the page is full
        LDA LEN
        ADD #4
        LML X,#>VARS
        STA M+
        INC X
        LDA VNEXT               ; its number,
        LML X,#>VARS
        STA M+
        INC VNEXT
        XOR #NSH
        JZ  E_VARSX
        INC X
        LDA Z                   ;   its place,
        LML X,#>VARS
        STA M+
        INC X
        LDA CUR                 ;   whose it is,
        LML X,#>VARS
        STA M+
        LDA KP                  ;   and its name
        STA Y
DECL1:  INC X
        LML Y,#>KTXT
        LDA M+
        JZ  DECL2
        LML X,#>VARS
        STA M+
        INC Y
        JMP DECL1
DECL2:  LDA X
        STA VP
        RET DECLARE
; ---- A text in the source: A = 0 at its end, and SRC is behind it. '' is a ' in it
STRCH:  LDA CH
        JZ  E_READX
        XOR #$27
        JNZ STRCH1
        CALL STEP
        XOR #$27
        JZ  STRCH2
        LDA #0
        RET STRCH
STRCH2: LDA #1
STRCH1: RET STRCH

; ---- The codes go to W
CODES:  LML OP,#>CBUF           ; (a 0 behind them, for an odd number)
        STI #0
        STC X,#0
CODES1: LML X,#>CBUF
        LDA M+
        CALL STOW
        INC X
        SUB OP
        JC  CODES1
        LDA WL
        SHR A
        JC  CODES1
        RET CODES

; ============================================================
;  The prompt
; ============================================================
; ---- Something is wrong. A = its number: its text is in the library's image. ERRN: the text is at U. ERRU: that, and V is the same text as an object.
;      While a program runs, nil is told so: the message stopped: with V, or with nil if the text is the ROM's own, and the cells ERU say where that is.
;      The library does the rest: it says what is wrong and which methods were under way, or gives it to who wanted to know (ifError:).
;      If that goes wrong too, or no program runs, the text is only shown here
ERR:    ADD A
        STA UL
        LDA #>ERRS
        ADC #0
        STA UH
ERRN:   STC VL,#0,#0
ERRU:   LDA TROUBLE
        JNZ ERRU2
        INC TROUBLE
        LDA WAITS+1             ; was it the compiler, at work for a method? Then IP was its own
        JZ  ERRU1
        STA IPP
        LDA WAITS
        STA IPL
        STC WAITS+1,#0
ERRU1:  LML #ERU,#0
        LDA UL
        LML #ERU,#0
        STA M+
        LDA UH
        LML #ERU+1,#0
        STA M+
        LML SP,#>STKL           ; the receiver: nil
        STI #0
        LML SP,#>STKH
        STI #0
        INC SP
        STC S,#S_STOPPED
        JMP SEND1G
ERRU2:  LDA #'?'
        CALL EMIT
        LDA #' '
        CALL EMIT
        CALL SHOWU
        CALL CRLF
        JMP REPL
; ---- Nobody wants to know of a mistake now: the global Trap is nil
NOTRAP: LML #G_TRAP,#>GLOL
        STI #0
        LML #G_TRAP,#>GLOH
        STI #0
        RET NOTRAP
; The stack begins at word 2. A way back to frame 0 says that there is no frame before this one, so the words 0 and 1 may not hold anything:
; GC would take them for a frame's two words, and what they hold would get no mark
REPL:   CALL EMPTY              ; nothing is under way: so nothing that a line has left behind is still in use
        STC VL,#0,#0
        STC WAITS,#BACK-1       ; where a line goes back to: the three codes at BACK, print, and HALT
        STC WAITS+1,#0
        STC TROUBLE,#1
        CALL NOTRAP
        LML #MANY,#0
        LDA M+
        JZ  REPL1
        STC TROUBLE,#0          ; there are several processes, and one of them has just ended, however that came. The library knows what to do
        LDA #G_PROCESSOR
        CALL GLOBV
        LDA #S_ENDED
        JMP FRESH
; ---- The first prompt after power-on: here the page that says how this works has its turn, if the card has its text and Esc is the first key. It
;      comes as late as this, so that an image that was saved is loaded with nobody there. start.asm tells how it goes, and what it asks of this ROM
F_OWN   = F_ST
STN     = Z
STP     = UL
        MACRO STNAME
        LML #0,#>SDNAME
        TEXT "SMALLTLK.TXT\0"
        STC SDNB,#0
        ENDM
        MACRO STSEND
        CALL EMIT
        ENDM
        MACRO STKEY
        CALL KEYIN
        ENDM
        MACRO STBACK            ; in front of all keys that wait
        DEC KHEAD
        LDA STN
        LML KHEAD,#>KBUF
        STA M+
        ENDM
        MACRO STTYPE            ; and behind them
        LML KTAIL,#>KBUF
        STA M+
        INC KTAIL
        ENDM
REPL1:  LDA SDFLD
        JNN STOVER
        STC SDFLD,#F_TXT
        INCLUDE ../../shared/start.asm
        JMP STOVER
STAGAIN:
        CALL GREET
STOVER: LDA #'>'
        CALL EMIT
        LDA #' '
        CALL EMIT
        CALL RDLINE
        STC TXT,#<LBUF,#>LBUF
        STC TICK,#0
DOLINE: STC CLS,#C_UNDEFINEDOBJECT
        STC LINEQ,#LINEBLOCK
        RUNS COMP
RUNLINE:
        STC WL,#<LINE
        STC WH,#>LINE
        CALL CODES
        STC TROUBLE,#0
; It is run as a method of nil's without a name
        LDA WAITS
        STA IPL
        LDA WAITS+1
        STA IPP
        STC WAITS+1,#0
        STC VL,#0,#0
        CALL FRAME
        STC IPP,#>LINE
        LDA #<LINE
        STA IPL+
        JMP ENTER

GREET:  STC UL,#<ERRS+E_HELLO+E_HELLO
        STC UH,#>ERRS
        CALL SHOWU
        CALL CRLF
        RET GREET
; ---- Send the character in A
EMIT:   STA Y
EMIT0:  LDA LSR
        AND #$20
        JZ  EMIT0
        LDA Y
        STA RBR                 ; (always store to the UART by naming its cell)
        RET EMIT
CRLF:   LDA #13
        CALL EMIT
        LDA #10
        CALL EMIT
        RET CRLF
; ---- Has a key come? Ctrl-C stops what is running. Any other key is kept for later
POLL:   LDA LSR
        AND #$01
        JZ  POLL9
        LDA KTAIL
        ADD #1
        XOR KHEAD
        JZ  POLL9               ; no room: it waits in the UART, which tells the terminal to stop
        LDA RBR
        STA Y
        LML #MANY,#0
        LDA M+
        JZ  POLL2
        LML #KEYED,#0           ; there are several processes: then the library is told that a key has come,
        LDA M+
        JNZ POLL1
        LML #KEYED,#0
        STI #1
POLL1:  LDA Y                   ;   and Ctrl-C and Ctrl-O are not for whoever reads the keys: it does with them what has to be done
        XOR #3
        JZ  POLL4
        XOR #3^15
        JZ  POLL4
POLL2:  LDA Y
        XOR #3
        JNZ POLL3
        LML #KEYED,#0           ; there is only one, and it can say that Ctrl-C is a key as any other: the editor for methods does, for there it copies.
        LDA M+                  ;   Then bit 7 is on here
        JNN E_BREAK
POLL3:  LDA Y
        LML KTAIL,#>KBUF
        STA M+
        INC KTAIL
        RET POLL
POLL4:  LDA Y
        LML #KEYED,#0
        STA M+
POLL9:  RET POLL
E_BREAK:
        CALL NOTRAP             ; (what catches mistakes must not catch this)
        FAILS STOPPED
; ---- A = the next key, or 0 if there is none. It does not wait
GETKEY: LDA KHEAD
        XOR KTAIL
        JZ  GETKEY1
        LML KHEAD,#>KBUF
        LDA M+
        STA Y
        INC KHEAD
        LDA Y
        RET GETKEY
GETKEY1:
        LDA LSR
        AND #$01
        JZ  GETKEY2
        LDA RBR
GETKEY2:
        RET GETKEY
KEYIN:                          ; ---- the same, and it waits
KEY:    CALL GETKEY             ; (tools/harness_smalltalk.py watches this address: Smalltalk is waiting)
        JNZ KEY9
        INC CHANCE
        JNZ KEY
        INC CHANCE+1
        JMP KEY
KEY9:   RET KEYIN
; ---- A line from the keyboard into LBUF, shown as it is typed, and a 0 behind it
RDLINE: STC LI,#0
RDL1:   CALL KEYIN
        STA CH
        SUB #3
        JZ  E_BREAK
        SUB #5
        JZ  RDLBS               ; Backspace
        SUB #2
        JZ  RDLLF               ; Line feed
        SUB #3
        JZ  RDLCR               ; Enter
        SUB #114
        JZ  RDLBS               ; Delete
        LDA CH
        SUB #32
        JC  RDL1                ; any other control character: not taken
        LDA CH
        JN  RDL1
        LDA LI
        SUB #252
        JZ  RDL1                ; full: no more are taken
        LDA CH
        LML LI,#>LBUF
        STA M+
        INC LI
        LDA CH
        CALL EMIT,RDL1
RDLBS:  LDA LI
        JZ  RDL1
        DEC LI
        LDA #8                  ; rub it out on the screen
        CALL EMIT
        LDA #' '
        CALL EMIT
        LDA #8
        CALL EMIT,RDL1
RDLLF:  LDA LI                  ; A line feed ends the line as Enter does, for text that is pasted in.
        JZ  RDL1                ;   With nothing typed it does nothing: so the one after a CR is passed over
RDLCR:  LML LI,#>LBUF
        STI #0
        CALL CRLF
        RET RDLINE

; ============================================================
;  The card
; ============================================================
        MACRO SDGET             ; what the card's routines ask of this ROM: the next byte to write is at SDY,
        LDA SDY
        INM
        LMPA
        JMP \1
        ENDM
        MACRO SDPUT             ; a byte that was read goes to where SDY points,
        LDA SDY+1
        LML SDY,#>SCR
        STA M+
        LDA SDT
        LML SDY,#>SCR
        LMH M+
        STA M+
        ENDM
        MACRO SDSTEP            ;   and SDY moves on
        LDA #1
        ADDS SDY
        LDA #0
        ADCS SDY+1
        ENDM
        MACRO SDPTR
        ENDM
        MACRO SDDPTR            ; a sector of the list of files goes to SDBUF
        LDM SDY
        STI #<SDBUF
        STI #>SDBUF
        ENDM
        INCLUDE ../../shared/folders.asm
        MACRO SDFOLDER
        LDA SDFLD
        AND #$7F                ; (see SDFLD)
        STA C2
        ENDM
        INCLUDE ../../shared/sd.asm
SDNC:   LDA #<M_NOCARD
        JMP CARDX
SDOLD:
SDFAIL: LDA #<M_CARD
        JMP CARDX
SDNOT:  LDA #<M_NOTOURS
CARDX:  STA UL
        STC UH,#>MSGS
        LDA SDFLD               ; start.asm only looks for the card: nobody has asked for it, so nothing is wrong
        XOR #F_TXT
        JZ  STNONE
        LDA TROUBLE
        JN  NOLIB
        JMP ERRN
NOFILE: LDA #<M_NOFILE
        JMP CARDX
OTHER:  LDA #<M_OTHER
        JMP CARDX
; ---- There is no library: say why, and what to do. Then ENTER tries again
NOLIB:  CALL SHOWU
        STC UL,#<M_AGAIN
        STC UH,#>MSGS
        CALL SHOWU
NOLIB1: CALL GETKEY
        XOR #13
        JNZ NOLIB1
        CALL CRLF
LOAD:   LML #0,#>SDNAME
        TEXT "LIBRARY.IM\0"
        STC SDNB,#0
        CALL SDMNT
        CALL SDFND
        JNZ NOFILE
        LDA SLOT                ; a file's sector: the entry's number, and then which of its own
        STA C3
        LDA #0
; ---- Memory comes from the file C3, from address 0 on. A = 0: it is the library. 1: something that <51> made ready and the library has saved. The errors' texts and
;      the compiler's short instructions, from ERRS to START, stay as they are then: they belong to this ROM, and the library that is there already fits it
LOAD0:  STA Z
        STC C4,#0
        STC SDY,#0,#0
        CALL SDX/SDOFF
LOAD1:  LDA #0
        CALL SDIO
        INC C4
        LDA SDY                 ; two bytes of checksum came behind it: the next sector goes over them
        SUB #2
        STA SDY
        LDA SDY+1
        SBB #0
        STA SDY+1
        LDA Z
        JNZ LOAD2
        LML #VERSION,#0         ; is it an image for this ROM? This is a sum over all of compiler.asm, which knows the ROM's addresses
        LDA M+
        XOR #<CARDSUM
        JNZ OTHER
        LML #VERSION+1,#0
        LDA M+
        XOR #>CARDSUM
        JNZ OTHER
        JMP LOAD3
LOAD2:  LDA SDY+1
        XOR #>ERRS
        JNZ LOAD3
        STC C4,#STARTSEC
        STC SDY+1,#>START
LOAD3:  LML #FREE,#0            ; it goes up to the first free byte
        LDA M+
        STA HPL
        LML #FREE+1,#0
        LDA M+
        STA HPH
        LDA SDY
        SUB HPL
        LDA SDY+1
        SBB HPH
        JC  LOAD1
        STC HEL,#<END,#>END
        CALL FORGET
        LDA Z
        JNZ REPL
        CALL GREET
        STC VL,#0,#0            ; and the library looks whether there is an image to go on with: nil gets the message start
        STC TROUBLE,#1
        LDA #S_START
        JMP FRESH

; ============================================================
;  Power on
; ============================================================
RESET:  STC TROUBLE,#$80
        STC SDFLD,#F_ST+$80
        LDA #$83        ; UART: 115,200 baud, 8 bits, no parity. (Always store to the
        STA LCR         ;   UART by naming its cell, never with STI or STA M+.)
        STA FCR         ; $83 is right here too: FIFOs on, and flow control at 8 characters
        LDA #4          ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        STA KHEAD
        STA KTAIL
        STC CHANCE,#$A5         ; (twice 1234, and 1. It could be anything)
        STC CHANCE+1,#$09
        LDA #$03        ; 8 bits, no parity, and the speed switch off
        STA LCR
        LDA #$22        ; flow control on: the UART works RTS and minds CTS by itself. With 8
        STA MCR         ;   characters waiting it tells the terminal to stop
        INCLUDE ../../shared/clean.asm  ; a clean screen
        AT   MSGS       ; ROM cannot be read as data, so these are stored into RAM
M_NOCARD = HERE
        TEXT "no card\0"
M_CARD  = HERE
        TEXT "card error\0"
M_NOTOURS = HERE
        TEXT "no folder ST on the card. FORMAT.BAS, for BASIC, makes it and leaves the others\0"
M_NOFILE = HERE
        TEXT "LIBRARY.IM is not on the card\0"
M_OTHER = HERE
        TEXT "LIBRARY.IM is for another version of this ROM\0"
M_AGAIN = HERE
        TEXT "\r\nIt belongs in the folder ST, and is in banks/languages/smalltalk\r\nof github.com/robbbates/VMH11. ENTER tries again \0"
        JMP LOAD

        INCLUDE short.asm
        INCLUDE compiler.asm
