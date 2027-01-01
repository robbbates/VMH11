; ============================================================
;  UCSD Pascal for VMH11: ROM bank 3.
;
;  This ROM is a p-machine: the machine that the UCSD p-System, version II.0, was made for. The
;  p-System is an operating system, an editor, a filer and a Pascal compiler, all written in Pascal and
;  compiled to p-code, the p-machine's instructions. They come from the SD card. This ROM reads them
;  out of RAM an instruction at a time and does what each one says. docs/pascal.md says how to use it
;  all, and follows one instruction and one line of Pascal through this source.
;
;  docs/cheat-sheet.md has every instruction of the machine. What is good to have in mind here:
;     LDA r+     fetch a register, and leave MAR on the cell after it
;     LMP        MAR's high half = the byte at MAR, and its low half = A. So LDA XL+ and LMP point MAR at the
;                address in XL and XH
;     LMPA       LMP, and then LDA M+, in one instruction: a byte and a step less. LMPD is LMP and then DISP
;     INC r      the register is one more, and so is A. MAR is on the cell after it, as LMP wants
;     DISP       jump to the place that the RAM byte at MAR names, and move MAR on
;     CALL X/Y   call X at its other way in, Y
;     PLACE $41  the piece from here to its first jump away stands at the place that DISP reaches by the byte $41
;     LOOSE      the piece from here to its first jump away may stand anywhere
;
;  FOUR THINGS HOLD IT UP.
;
;  1. A p-code's number is its handler's address. DISP takes the byte that MAR points at and jumps to page
;     (byte AND 31), low byte (byte). So the ROM is 256 places, 32 bytes apart, one for each code. The first 128
;     codes only push a small number, and need half of their 32 bytes. All that is no p-code, and what a p-code
;     needs beyond its 32 bytes, fills what they leave, and the ROM's upper 8K. The assembler does that
;     (tools/asm.py), and the listing says where each line went.
;
;  2. The p-machine is a stack machine: ADI takes two numbers off the stack and puts their sum there. Half
;     of all p-codes put something on the stack, and to store a byte in RAM at any address takes this machine 9
;     steps. So the stack for sums is not in RAM but in page $FE, from $14 to $7F, where a byte is pushed in 6
;     and popped in 4. It is called the window here. The register EP points at its next free byte. A word goes in
;     with its low byte first, and comes off with its high byte first. 53 words is the most it holds.
;     When a procedure is called, its parameters go from the window into its frame in RAM, and other words
;     that wait in the window go there too, until it returns: so a procedure always starts with an empty one.
;     A set of more than 16 words would fill it. Such a one is put on the stack in RAM, and only its address waits here.
;
;  3. A variable is reached from the start of its frame: ML and MH are 10 more than the address of the running
;     procedure's frame, and GL and GH are that for the main program's. The compiler counts words from 1, so
;     variable n is at that address + 2n.
;
;  4. A byte is stored through a page of RAM. To fetch from the address in XL and XH is easy: LDA XL+, LMP.
;     To store there, A has to hold the byte. MAR's low half can come from a register, but its high half can only come
;     from A, from the ROM or from the RAM byte that MAR points at. So XH is first put into the page SCR, at the
;     place that XL names. Then, with the byte in A: LML XL,#>SCR and LMH M+, and MAR is XL and XH.
; ============================================================

; ---- where things are in RAM. tools/pmachine.c has the same numbers
;      Page 0 holds nothing, and has to stay all 0. NIL is address 0, and the compiler itself reads through a NIL
;      pointer: it looks whether NXT^.NEXT is NIL when NXT has just become NIL, and then only 0 will do. With
;      anything else there it forgets to open and close a program's files
SYSCOM  = $0100         ; what the system and this ROM tell each other: the words below, which are places in its page
IORSLT  = $00           ;   how the last unit input or output went. 0 is well
XEQERR  = $02           ;   which error stopped a program,
BOMBP   = $0A           ;   the frame of the system's own procedure for it,
BOMBIPC = $16           ;   and where the program was
SYSUNIT = $04           ;   the unit that the system was started from
BUGST   = $06
GDIRP   = $08           ;   the directory that the system keeps above the heap, or NIL
LASTMP  = $0E           ;   the running procedure's frame: set only where the system looks at it
MEMTOP  = $14
HLTLINE = $18
BRKPTS  = $1A
MISC    = $3A           ;   the settings of the terminal, from SYSTEM.MISCINFO. Bit 6: no break key now.
KUP     = $4E           ;   And which keys do what
KDOWN   = $4F
KLEFT   = $50
KRIGHT  = $51
KEOF    = $52
KFLUSH  = $53
KBREAK  = $54
KSTOP   = $55
KDEL    = $56
KBAD    = $57
SEGTBL  = $0160         ;   for each of 32 segments: its unit, its first block, and its length. 6 bytes
INTSEG  = $0220         ; for each segment: how often it is in use, 0, and where it is. 4 bytes
BITS    = $02A0         ; 1, 2, 4 ... 128
QUEUE   = $02A8         ; keys that were typed ahead: 32 of them
RSTR    = $02C8         ; two strings of one character
WNAME   = $02CC         ; IDSEARCH's word, 8 letters
WINDEX  = $02D4         ; for each letter: where in WORDS the words with it start
WORDS   = $0300         ; the reserved words
CSPT    = $0400         ; for each standard procedure: where in this ROM it is
FUNS    = $0460         ; the functions that are p-code themselves: SQRT and its like
FUNML   = $02EE         ;   and where they have their variables: 8 words from FUNML + 2
HEAP    = $0780         ; the heap starts here, and grows up. FUNSEND may not be above it
TOP     = $FE00         ; the system's own code, and under it the stack, growing down
SCR     = $FF00         ; the page that stores go through
E0      = $14           ; the window's first byte,
EMAX    = 53            ;   and the words that it holds
SMAX    = 16            ; the longest set, in words, that is kept there. A longer one is on the stack in RAM

; ---- page $FE: the 16 registers. The first eight are for values, the others for pointers.
;      Seven of them keep their meaning from one p-code to the next: IPL and IPH, which every p-code reads,
;      ML, MH, GL and GH, for nearly every variable is fetched from one of those two, and EP, where nearly every
;      p-code puts something or takes it. The other nine belong to whichever p-code runs. What is needed only by
;      calls, returns and the heap (the stack's end, the segment, the table) is in cells further up, a step or two dearer
TL      = $00           ; a word to hand: a value
TH      = $01
XL      = $02           ; a word to hand: an address
XH      = $03
YL      = $04           ; and one more
YH      = $05
CL      = $06           ; a count
UU      = $07           ; a byte to hand
IPL     = $08           ; the p-machine's program counter: the last byte that was read
IPH     = $09
ML      = $0A           ; the running procedure's frame, + 10
MH      = $0B
GL      = $0C           ; the main program's frame, + 10
GH      = $0D
EP      = $0E           ; the window: its next free byte
ZP      = $0F           ; another pointer into it
; ---- the same registers while real numbers are worked with: M is the first number and N the second
M0      = $00           ; bits below the number's last one, for rounding
M1      = $01           ; its 24 bits, low byte first
M2      = $02
M3      = $03
N0      = $07
N1      = $04
N2      = $05
N3      = $06
SDS     = UU            ; and with the card: the byte on its way there or back

; ---- page $FE: cells
NPT     = K1            ; (OUTER) a caller's table
SGL     = $80           ; the running segment: its last word
SGH     = $81
JTL     = $82           ; the running procedure's table of attributes
JTH     = $83
SPL     = $84           ; the stack in RAM: its lowest byte
SPH     = $85
NPL     = $86           ; the heap: the next free byte
NPH     = $87
NSL     = $88           ; a call: the segment that is called,
NSH     = $89
NJL     = $8A           ;   the procedure's table,
NJH     = $8B
PN      = $8C           ;   its number,
HOW     = $8D           ;   and what kind of call: 0 local, 1 global, 2 by its level, 3 base
DATL    = $8E           ;   the bytes of its variables,
DATH    = $8F
PARL    = $90           ;   and of its parameters
PARH    = $91
LEX     = $92           ;   its level
FL      = $93           ;   the new frame
FH      = $94
SSL     = $95           ;   where the stack goes back to
SSH     = $96
WAIT    = $97           ;   how many bytes wait in the window
SNO     = $98           ;   the number of the segment
FAILED  = $99           ; not 0: this call is for an error
CH      = $9A           ; a count's high half
OPM     = $9B           ; a comparison: which answers are true
RR      = $9C           ; a sum on its way, or a remainder
RH      = $9D
VV      = $9E           ; bytes to hand
WW      = $9F
AE      = $A0           ; reals: M's exponent, two bytes, and its sign
AEH     = $A1
AS      = $A2
BE      = $A3           ;   N's
BS      = $A4
K1      = $A5           ;   three bytes more
K2      = $A6
K3      = $A7
K0      = $A8
CTL     = $A9           ; unit input and output: its control word,
UNIT    = $AA           ;   the unit,
LENL    = $AB           ;   how many bytes,
LENH    = $AC
BLKL    = $AD           ;   and from which block
BLKH    = $AE
IOW     = $AF           ;   7 to write, 0 to read
CNL     = $B0           ; bytes of a sector, counted up to 0
CNH     = $B1
CARDOK  = $B2           ; not 0: the card is started
ODLE    = $B3           ; the terminal: 1: a number of blanks comes next. 2, 3: the column, the line
OCOL    = $B4
OCH     = $B5
OFLUSH  = $B6           ; not 0: what is printed is dropped
QIN     = $B7           ; the queue of keys
QOUT    = $B8
KEY     = $B9
SDSEL   = $BC           ; the card: what MCR is with the clock low
SDP     = $BD
SDPN    = $BE
SDIDLE  = $BF
SDTO    = $C0
SDTO2   = $C1
SDN     = $C2
SDV     = $C3           ; which volume
C0      = $C4           ; a command to the card
C1      = $C5
C2      = $C6
C3      = $C7
C4      = $C8
C5      = $C9
R_FAIL  = $CC           ; where to go if the card fails
R_GO    = $CA           ; where a standard procedure is
TK      = $E8           ; TREESEARCH: the name that is looked for, 8 bytes
EXTN    = $EE           ; a call: 1 if it is to another segment
CEL     = $EC           ; (the card: bytes of a sector that are left over)
CEH     = $ED
ANS     = $E8           ; (reals: a division's answer)
QV      = $CE           ; a key that was taken too early, and 1 after it if there is one
QF      = $CF
FUNON   = $10           ; not 0: one of the functions in p-code runs,
FIPL    = $11           ;   and where the program is that called it
FIPH    = $12
FML     = $13
FMH     = $BA
SDFLD   = $E4           ; the page at the start: banks/shared/start-disk.asm says what these are
STN     = $E5
SDT     = $E6
STW     = $E7
STP     = IPL           ; (the p-machine has not begun yet)
NN      = PN            ; long sets (a call's cells, for no call is on its way): a set's words
NA      = PARL          ;   one set: its words
AL      = DATL          ;   and where it is
AH      = DATH
NBB     = PARH          ;   the other, which is changed
BL      = FL
BH      = FH
OSL     = SSL           ;   where the stack was before them
OSH     = SSH
FLA     = K2            ;   $FF: the one is turned over first,
FLB     = K3            ;   $FF: the other too, and the answer
OSTOP   = $BB           ; not 0: the stop key was pressed
        RETURNS $D0,$E3

; ---- page $FE: the UART. Always store to it by naming its cell: docs/instruction-set.md says why
RBR     = $F8           ; a character in, or out
DLM     = $F9
FCR     = $FA
LCR     = $FB           ; the line control register. It is 0 after a reset and at no other time
MCR     = $FC           ; flow control, and three pins to the card
LSR     = $FD           ; bit 0: a character has come. Bit 5: one may be sent
MSR     = $FE           ; bit 7: the card's data line

; ============================================================
;  Macros
; ============================================================

; ---- The next instruction. 6 steps. NXD puts IP on by one, fetches the code there and goes to its place. If the program has gone into its
;      next page, NXD has no steps left for the jump. IP is right then too, and the two lines behind it do the jump
        MACRO NEXT1
        NXD IPL
        LDA IPL+
        LMPD
        ENDM
; ---- The same after an instruction of \1 bytes. 9 steps. A is IPL after ADDS, and MAR is on IPH: so LMPD points MAR at the code. If there was a
;      carry, IPH is behind. Then LMPD does not jump, and NEXTP puts that right: so the test costs no steps
        MACRO NEXT
        LDA #\1
        ADDS IPL
        LMPD JNC
        JMP NEXTP
        ENDM
; ---- Push A in the window
        MACRO PUSHA
        STA (EP)
        INC EP
        ENDM
; ---- Push the word in \1 (low) and \2 (high)
        MACRO PUSHW
        LDA \1
        PUSHA
        LDA \2
        PUSHA
        ENDM
; ---- Is the window full? After PUSHA, A is EP
        MACRO ROOM
        JN  OVER
        ENDM
; ---- \1 (low) and \2 (high) = the top word, and off it comes
        MACRO POPW
        POP EP
        STA \2
        POP EP
        STA \1
        ENDM
; ---- MAR = the address in X
        MACRO ATX
        LDA XL+
        LMP
        ENDM
; ---- Push the RAM word at X. (A word's address is always even, so only XL moves)
        MACRO LOADX
        LDA XL+
        LMPA
        PUSHA
        INC XL
        LMPA
        PUSHA
        ENDM
; ---- Store A at the address in \1 (low) and \2 (high). UU is used
        MACRO POKE
        STA UU
        LDA \2
        LML \1,#>SCR
        STA M+
        LDA UU
        LML \1,#>SCR
        LMH M+
        STA M+
        ENDM
; ---- The RAM word at X = T. X is on its high byte afterwards
        MACRO STOW
        LDA XH
        LML XL,#>SCR
        STA M+
        STA M+
        LDA TL
        LML XL,#>SCR
        LMH M+
        STA M+
        INC XL
        LDA TH
        LML XL,#>SCR
        LMH M+
        STA M+
        ENDM
; ---- \1 and \2 = the RAM word at X. XL goes on to the next word, and is 0 if XH has to go on too
        MACRO FETCH
        LDA XL+
        LMPA
        STA \1
        INC XL
        LMPA
        STA \2
        INC XL
        ENDM
; ---- The RAM word at X = \1 and \2, and the same with XL
        MACRO PUTW
        LDA XH
        LML XL,#>SCR
        STA M+
        STA M+
        LDA \1
        LML XL,#>SCR
        LMH M+
        STA M+
        INC XL
        LDA \2
        LML XL,#>SCR
        LMH M+
        STA M+
        INC XL
        ENDM
; ---- X = the address of a variable, the main program's or this procedure's, if its number is below 128. If not, go to \1 with its first byte.
;      Nearly all are, and this is 30 steps less than CALL XGLOB
        MACRO VARG
        NXA IPL
        JN  \1
        ADD A
        ADD GL
        STA XL
        LDA #0
        ADC GH
        STA XH
        ENDM
        MACRO VARM
        NXA IPL
        JN  \1
        ADD A
        ADD ML
        STA XL
        LDA #0
        ADC MH
        STA XH
        ENDM
; ============================================================
;  The p-codes, by kind. Each is at the place of its own number.
; ============================================================

; ---- The program has gone into its next page: IPL is right, and IPH is one behind. (NEXTC: IPH is right too)
        LOOSE
NEXTP:  INC IPH
NEXTC:  LDA IPL+
        LMPD

; ---- The window is full: an error, "stack overflow"
        LOOSE
OVER:   LDA #4
        JMP ERR

; ---- Push a small number: codes 0 to 127. A row of STI is one instruction (docs/cheat-sheet.md, block).
;      A reset starts the ROM at 0, which is the place of code 0, so that one looks first. The UART's line control
;      register is 0 after a reset and never again
        MACRO SMALL
        LML EP
        STI #\1
        STI #0
        LDA #2
        ADDS EP
        ROOM
        NEXT1
        ENDM
        PLACE $00
        LDA LCR
        JZ  COLD
        LML EP
        STI #0
        STI #0
        LDA #2
        ADDS EP
        ROOM
        NEXT1
        PLACE 1
        SMALL 1
        PLACE 2
        SMALL 2
        PLACE 3
        SMALL 3
        PLACE 4
        SMALL 4
        PLACE 5
        SMALL 5
        PLACE 6
        SMALL 6
        PLACE 7
        SMALL 7
        PLACE 8
        SMALL 8
        PLACE 9
        SMALL 9
        PLACE 10
        SMALL 10
        PLACE 11
        SMALL 11
        PLACE 12
        SMALL 12
        PLACE 13
        SMALL 13
        PLACE 14
        SMALL 14
        PLACE 15
        SMALL 15
        PLACE 16
        SMALL 16
        PLACE 17
        SMALL 17
        PLACE 18
        SMALL 18
        PLACE 19
        SMALL 19
        PLACE 20
        SMALL 20
        PLACE 21
        SMALL 21
        PLACE 22
        SMALL 22
        PLACE 23
        SMALL 23
        PLACE 24
        SMALL 24
        PLACE 25
        SMALL 25
        PLACE 26
        SMALL 26
        PLACE 27
        SMALL 27
        PLACE 28
        SMALL 28
        PLACE 29
        SMALL 29
        PLACE 30
        SMALL 30
        PLACE 31
        SMALL 31
        PLACE 32
        SMALL 32
        PLACE 33
        SMALL 33
        PLACE 34
        SMALL 34
        PLACE 35
        SMALL 35
        PLACE 36
        SMALL 36
        PLACE 37
        SMALL 37
        PLACE 38
        SMALL 38
        PLACE 39
        SMALL 39
        PLACE 40
        SMALL 40
        PLACE 41
        SMALL 41
        PLACE 42
        SMALL 42
        PLACE 43
        SMALL 43
        PLACE 44
        SMALL 44
        PLACE 45
        SMALL 45
        PLACE 46
        SMALL 46
        PLACE 47
        SMALL 47
        PLACE 48
        SMALL 48
        PLACE 49
        SMALL 49
        PLACE 50
        SMALL 50
        PLACE 51
        SMALL 51
        PLACE 52
        SMALL 52
        PLACE 53
        SMALL 53
        PLACE 54
        SMALL 54
        PLACE 55
        SMALL 55
        PLACE 56
        SMALL 56
        PLACE 57
        SMALL 57
        PLACE 58
        SMALL 58
        PLACE 59
        SMALL 59
        PLACE 60
        SMALL 60
        PLACE 61
        SMALL 61
        PLACE 62
        SMALL 62
        PLACE 63
        SMALL 63
        PLACE 64
        SMALL 64
        PLACE 65
        SMALL 65
        PLACE 66
        SMALL 66
        PLACE 67
        SMALL 67
        PLACE 68
        SMALL 68
        PLACE 69
        SMALL 69
        PLACE 70
        SMALL 70
        PLACE 71
        SMALL 71
        PLACE 72
        SMALL 72
        PLACE 73
        SMALL 73
        PLACE 74
        SMALL 74
        PLACE 75
        SMALL 75
        PLACE 76
        SMALL 76
        PLACE 77
        SMALL 77
        PLACE 78
        SMALL 78
        PLACE 79
        SMALL 79
        PLACE 80
        SMALL 80
        PLACE 81
        SMALL 81
        PLACE 82
        SMALL 82
        PLACE 83
        SMALL 83
        PLACE 84
        SMALL 84
        PLACE 85
        SMALL 85
        PLACE 86
        SMALL 86
        PLACE 87
        SMALL 87
        PLACE 88
        SMALL 88
        PLACE 89
        SMALL 89
        PLACE 90
        SMALL 90
        PLACE 91
        SMALL 91
        PLACE 92
        SMALL 92
        PLACE 93
        SMALL 93
        PLACE 94
        SMALL 94
        PLACE 95
        SMALL 95
        PLACE 96
        SMALL 96
        PLACE 97
        SMALL 97
        PLACE 98
        SMALL 98
        PLACE 99
        SMALL 99
        PLACE 100
        SMALL 100
        PLACE 101
        SMALL 101
        PLACE 102
        SMALL 102
        PLACE 103
        SMALL 103
        PLACE 104
        SMALL 104
        PLACE 105
        SMALL 105
        PLACE 106
        SMALL 106
        PLACE 107
        SMALL 107
        PLACE 108
        SMALL 108
        PLACE 109
        SMALL 109
        PLACE 110
        SMALL 110
        PLACE 111
        SMALL 111
        PLACE 112
        SMALL 112
        PLACE 113
        SMALL 113
        PLACE 114
        SMALL 114
        PLACE 115
        SMALL 115
        PLACE 116
        SMALL 116
        PLACE 117
        SMALL 117
        PLACE 118
        SMALL 118
        PLACE 119
        SMALL 119
        PLACE 120
        SMALL 120
        PLACE 121
        SMALL 121
        PLACE 122
        SMALL 122
        PLACE 123
        SMALL 123
        PLACE 124
        SMALL 124
        PLACE 125
        SMALL 125
        PLACE 126
        SMALL 126
        PLACE 127
        SMALL 127
; ---- Load a variable of the procedure (SLDL) or of the main program (SLDO), number 1 to 16. If the sum goes past the
;      end of the page, ONPAGE puts it right
        MACRO SLDL
        LDA ML+
        ADD #\1
        LMP
        JC  SLDLC
        LDA M+
        PUSHA
        LDA ML+
        ADD #\1+1
        LMPA
        PUSHA
        ROOM
        NEXT1
        ENDM
        MACRO SLDO
        LDA GL+
        ADD #\1
        LMP
        JC  SLDOC
        LDA M+
        PUSHA
        LDA GL+
        ADD #\1+1
        LMPA
        PUSHA
        ROOM
        NEXT1
        ENDM
        PLACE 216
        SLDL 2
        PLACE 217
        SLDL 4
        PLACE 218
        SLDL 6
        PLACE 219
        SLDL 8
        PLACE 220
        SLDL 10
        PLACE 221
        SLDL 12
        PLACE 222
        SLDL 14
        PLACE 223
        SLDL 16
        PLACE 224
        SLDL 18
        PLACE 225
        SLDL 20
        PLACE 226
        SLDL 22
        PLACE 227
        SLDL 24
        PLACE 228
        SLDL 26
        PLACE 229
        SLDL 28
        PLACE 230
        SLDL 30
        PLACE 231
        SLDL 32
        PLACE 232
        SLDO 2
        PLACE 233
        SLDO 4
        PLACE 234
        SLDO 6
        PLACE 235
        SLDO 8
        PLACE 236
        SLDO 10
        PLACE 237
        SLDO 12
        PLACE 238
        SLDO 14
        PLACE 239
        SLDO 16
        PLACE 240
        SLDO 18
        PLACE 241
        SLDO 20
        PLACE 242
        SLDO 22
        PLACE 243
        SLDO 24
        PLACE 244
        SLDO 26
        PLACE 245
        SLDO 28
        PLACE 246
        SLDO 30
        PLACE 247
        SLDO 32
        LOOSE
SLDLC:  STA XL
        LDA MH
        JMP ONPAGE
        LOOSE
SLDOC:  STA XL
        LDA GH
ONPAGE: ADD #1
        STA XH
        JMP LOAD
; ---- Push the word at X
        LOOSE
LOAD:   LOADX
        ROOM
        NEXT1

; ---- Load the word that the top of the stack points at, or one of the 7 after it
        MACRO SIND
        POP EP
        STA XH
        POP EP
        ADD #\1
        STA XL+
        JC  SINDC
        LMPA
        PUSHA
        INC XL
        LMPA
        PUSHA
        NEXT1
        ENDM
        PLACE 248
        SIND 0
        PLACE 249
        SIND 2
        PLACE 250
        SIND 4
        PLACE 251
        SIND 6
        PLACE 252
        SIND 8
        PLACE 253
        SIND 10
        PLACE 254
        SIND 12
        PLACE 255
        SIND 14
        LOOSE
SINDC:  INC XH
        JMP LOAD

; ---- The parameter that the manual calls "big": below 128 it is one byte. If not, that byte less 128 is the high half
;      and one more byte is the low. Y = twice that: it nearly always counts words. (NXA IPL is the next byte of the program)
        LOOSE
BIG:    NXA IPL
        JN  BIG1
        STC YH,#0
        ADD A
        STA YL
        RET BIG
        LOOSE
BIG1:   CALL BIG2
        RET BIG
        LOOSE
BIG2:   AND #$7F                ; (A is the first byte, and there is one more)
        STA YH
        NXA IPL
        STA YL
        ADDS YL
        LDA YH
        ADCS YH
        RET BIG2

; ---- X = the address of the main program's variable, of this procedure's, or of one of those around it. How
;      many levels out comes first in the program. A frame's first word is where the frame one level out is
        LOOSE
XGLOB:  AND #$7F                ; (A is the first byte, and there is one more. BIG, written out: what stands after a program's large arrays is that far off)
        STA YH
        NXA IPL
        STA YL
        ADDS YL
        LDA YH
        ADCS YH
        LDA GL
        ADD YL
        STA XL
        LDA GH
        ADC YH
        STA XH
        RET XGLOB
        LOOSE
XLOC:   CALL BIG2
        LDA ML
        ADD YL
        STA XL
        LDA MH
        ADC YH
        STA XH
        RET XLOC
        LOOSE
XOUT:   NXA IPL
        STA CL
        CALL BIG
        LDA ML
        SUB #10
        STA XL
        LDA MH
        SBB #0
        STA XH
XOUT1:  LDA CL
        JZ  XOUT2
        CALL XLINK
        DEC CL
        JMP XOUT1
        LOOSE
XOUT2:  LDA XL
        ADD #10
        STA XL
        JNC XOUT3
        INC XH
XOUT3:  LDA YL
        ADDS XL
        LDA YH
        ADCS XH
        RET XOUT
; ---- X = the word at X
        LOOSE
XLINK:  LDA XL+
        LMPA
        STA UU
        INC XL
        LMPA
        STA XH
        LDA UU
        STA XL
        RET XLINK
; ---- T = the word at X, and X goes on to the next word
        LOOSE
TWORD:  LDA XL+
        LMPA
        STA TL
        INC XL
        LMPA
        STA TH
        INC XL
        JNZ TWORD1
        INC XH
TWORD1: RET TWORD

        PLACE 169               ; LDO: load a variable of the main program
        VARG LDO1
        JMP LOAD
        LOOSE
LDO1:   CALL XGLOB
        JMP LOAD
        PLACE 202               ; LDL: of this procedure
        VARM LDL1
        JMP LOAD
        LOOSE
LDL1:   CALL XLOC
        JMP LOAD
        PLACE 182               ; LOD: of one around it
        CALL XOUT
        JMP LOAD
        PLACE 165               ; LAO: and their addresses
        VARG LAO1
        JMP PUSHX
        LOOSE
LAO1:   CALL XGLOB
        JMP PUSHX
        PLACE 198               ; LLA
        VARM LLA1
        JMP PUSHX
        LOOSE
LLA1:   CALL XLOC
        JMP PUSHX
        PLACE 178               ; LDA
        CALL XOUT
        JMP PUSHX
        PLACE 171               ; SRO: store
        VARG SRO1
        JMP STORE
        LOOSE
SRO1:   CALL XGLOB
        JMP STORE
        PLACE 204               ; STL
        VARM STL1
        JMP STORE
        LOOSE
STL1:   CALL XLOC
        JMP STORE
        PLACE 184               ; STR
        CALL XOUT
        JMP STORE
        LOOSE
PUSHX:  PUSHW XL,XH
        ROOM
        NEXT1
        LOOSE
PUSHT:  PUSHW TL,TH
        ROOM
        NEXT1
; ---- The top word off the stack and to X
        LOOSE
STORE:  POPW TL,TH
STORET: STOW
        NEXT1

        PLACE 154               ; STO: the top word to where the one under it says
        POPW TL,TH
        POPW XL,XH
        STOW
        NEXT1
        PLACE 159               ; LDCN: NIL is 0
        LDA #0
        JMP PUSHN
        PLACE 199               ; LDCI: push the two bytes that follow
        NXA IPL
        PUSHA
        NXA IPL
        PUSHA
        ROOM
        NEXT1
        PLACE 163               ; IND: load the word that is so many words after where the top points
        CALL BIG
        POPW XL,XH
        LDA YL
        ADDS XL
        LDA YH
        ADCS XH
        JMP LOAD
        PLACE 162               ; INC: only the address
        CALL BIG
        POPW XL,XH
        LDA YL
        ADDS XL
        LDA YH
        ADCS XH
        JMP PUSHX
        PLACE 164               ; IXA: an array: + the top word times the size of an element
        NXA IPL
        XOR #1
        JNZ IXA1
        POPW TL,TH              ; elements of one word
        ADDS TL                 ; (it is popped with the low byte last, so that is in A)
        LDA TH
        ADCS TH
        POPW XL,XH
        LDA TL
        ADDS XL
        LDA TH
        ADCS XH
        JMP PUSHX
        LOOSE
IXA1:   DEC IPL                 ; (one back, for BIG reads it again. IPL is what it was before the NXA, but IPH may be in the next page)
        XOR #$FF
        JNZ IXA2
        DEC IPH
IXA2:   CALL BIG
        POPW TL,TH
        CALL MUL
        POPW XL,XH
        LDA RR
        ADDS XL
        LDA RH
        ADCS XH
        JMP PUSHX

; ---- Push A as a word, 0 to 255. (Room is only asked by PUSHN)
        LOOSE
PUSHN:  PUSHA
        LDA #0
        PUSHA
        ROOM
        NEXT1
        LOOSE
FALSE:  LDA #0
        JMP PUSHN
        LOOSE
TRUE:   LDA #1
        JMP PUSHN

; ---- Whole numbers
        PLACE 130               ; ADI. The window has the sum's place under the top word, low byte first
        POPW TL,TH
        LDA #-2
        ADDS EP
        LDA TL
        LML EP
        ADDS M+
        INC EP
        LDA TH
        LML EP
        ADCS M+
        INC EP
        NEXT1
        PLACE 149               ; SBI
        POPW TL,TH
        POPW XL,XH
        LDA XL
        SUB TL
        PUSHA
        LDA XH
        SBB TH
        PUSHA
        NEXT1
        PLACE 145               ; NGI
        POPW TL,TH
        JMP NEGT
        LOOSE
NEGT:   LDA #0
        SUB TL
        PUSHA
        LDA #0
        SBB TH
        PUSHA
        NEXT1
        PLACE 128               ; ABI
        POPW TL,TH
        LDA TH
        JN  NEGT
        JMP PUSHT
        PLACE 143               ; MPI
        POPW TL,TH
        POPW YL,YH
        CALL MUL
        JMP PUSHR
        PLACE 152               ; SQI
        POPW TL,TH
        LDA TL
        STA YL
        LDA TH
        STA YH
        CALL MUL
        JMP PUSHR
        LOOSE
PUSHR:  PUSHW RR,RH
        NEXT1
        PLACE 134               ; DVI
        CALL DIVIDE
        LDA VV
        JNN PUSHT
        JMP NEGT
        PLACE 142               ; MODI: what is left has the sign of the number that was divided
        CALL DIVIDE
        LDA RR
        STA TL
        LDA RH
        STA TH
        LDA WW
        JNN PUSHT
        JMP NEGT

; ---- R = T times Y, 16 bits of it. Y's bits are taken from the bottom, and it is done when none are left
        LOOSE
MUL:    STC RR,#0
        STI #0
MUL1:   LDA YL
        OR  YH
        JZ  MUL3
        LDA #0
        ADD A                   ; (the carry off: SHR A puts it in at the top)
        LDA YH
        SHR A
        STA YH
        LDA YL
        SHR A
        STA YL
        JNC MUL2
        LDA TL
        ADDS RR
        LDA TH
        ADCS RH
MUL2:   LDA TL
        ADDS TL
        LDA TH
        ADCS TH
        JMP MUL1
        LOOSE
MUL3:   RET MUL

; ---- For the two words on the stack: T = the lower one / the top one, and R is what is left. Both come out positive.
;      VV's top bit is the answer's sign, and WW's the sign of what is left
        LOOSE
DIVIDE: POPW YL,YH
        POPW TL,TH
        STC RR,#0
        STI #0
        LDA YL
        OR  YH
        JZ  BYZERO
        LDA TH
        STA WW
        XOR YH
        STA VV
        LDA YH
        JNN DIV1
        LDA #0
        SUB YL
        STA YL
        LDA #0
        SBB YH
        STA YH
DIV1:   LDA TH
        JNN UDIV
        LDA #0
        SUB TL
        STA TL
        LDA #0
        SBB TH
        STA TH
; (CALL DIVIDE/UDIV: T / Y without signs)
UDIV:   STC RR,#0
        STI #0
        STC CL,#16
        LDA TH
        JNZ DIV2
        LDA TL                  ; a number below 256 takes 8 rounds, not 16
        STA TH
        STC TL,#0
        STC CL,#8
DIV2:   LDA TL
        ADDS TL
        LDA TH
        ADCS TH
        LDA RR
        ADCS RR
        LDA RH
        ADCS RH
        LDA RR
        SUB YL
        STA UU
        LDA RH
        SBB YH
        JC  DIV3
        STA RH
        LDA UU
        STA RR
        INC TL
DIV3:   DEC CL
        JNZ DIV2
        RET DIVIDE
        LOOSE
BYZERO: LDA #6
        JMP ERR

; ---- Bits: LAND, LOR, LNOT work on whole words
        PLACE 132               ; LAND
        POPW TL,TH
        POPW XL,XH
        LDA TL
        AND XL
        PUSHA
        LDA TH
        AND XH
        PUSHA
        NEXT1
        PLACE 141               ; LOR
        POPW TL,TH
        POPW XL,XH
        LDA TL
        OR  XL
        PUSHA
        LDA TH
        OR  XH
        PUSHA
        NEXT1
        PLACE 147               ; LNOT
        POPW TL,TH
        LDA TL
        XOR #$FF
        PUSHA
        LDA TH
        XOR #$FF
        PUSHA
        NEXT1

; ---- Comparing two whole numbers. LESS X,T: the carry is on if X < T, with their signs. With the top bit of both turned round it is
;      a comparison without signs
        MACRO LESS
        LDA \2H
        XOR #$80
        STA UU
        LDA \1L
        SUB \2L
        LDA \1H
        XOR #$80
        SBB UU
        ENDM
        PLACE 201               ; LESI
        POPW TL,TH
        POPW XL,XH
        LESS X,T
        JC  TRUE
        JMP FALSE
        PLACE 196               ; GEQI
        POPW TL,TH
        POPW XL,XH
        LESS X,T
        JC  FALSE
        JMP TRUE
        PLACE 197               ; GTRI
        POPW TL,TH
        POPW XL,XH
        LESS T,X
        JC  TRUE
        JMP FALSE
        PLACE 200               ; LEQI
        POPW TL,TH
        POPW XL,XH
        LESS T,X
        JC  FALSE
        JMP TRUE
        PLACE 195               ; EQUI
        POPW TL,TH
        POPW XL,XH
        LDA TL
        XOR XL
        JNZ FALSE
        LDA TH
        XOR XH
        JNZ FALSE
        JMP TRUE
        PLACE 203               ; NEQI
        POPW TL,TH
        POPW XL,XH
        LDA TL
        XOR XL
        JNZ TRUE
        LDA TH
        XOR XH
        JNZ TRUE
        JMP FALSE

; ---- CHK: is the third word from the top between the second and the top? It stays, and the others go
        PLACE 136
        POPW TL,TH              ; the most,
        POPW XL,XH              ;   the least,
        POPW YL,YH              ;   and the number itself
        LESS Y,X
        JC  RANGE
        LESS T,Y
        JC  RANGE
        LDA #2
        ADDS EP                 ; (a word that was popped is still there)
        NEXT1
        LOOSE
RANGE:  LDA #1
        JMP ERR

; ---- Jumps. The byte after the code is how far, 0 to 127, from the instruction after. From 128 up it is, less
;      256, where in the table under the procedure's attributes the way is
        PLACE 161               ; FJP: jump if the top word is false, which is bit 0
        POP EP
        POP EP
        AND #1
        JZ  JUMP
        NEXT 2
        PLACE 211               ; EFJ: jump if two words are not the same
        POPW TL,TH
        POPW XL,XH
        LDA TL
        XOR XL
        JNZ JUMP
        LDA TH
        XOR XH
        JNZ JUMP
        NEXT 2
        PLACE 212               ; NFJ: jump if they are the same
        POPW TL,TH
        POPW XL,XH
        LDA TL
        XOR XL
        JNZ STAY
        LDA TH
        XOR XH
        JZ  JUMP
        JMP STAY
        LOOSE
STAY:   NEXT 2
        PLACE 185               ; UJP: jump
        LDA M+
UJP1:   JN  FAR
        ADD #2
        ADDS IPL
        LMPD JNC
        JMP NEXTP
        LOOSE
JUMP:   LDA IPL+
        LMP
        INM
        LDA M+
        JMP UJP1
        LOOSE
FAR:    ADD JTL
        STA XL
        LDA JTH
        ADC #$FF                ; (JTH - 1, and 1 more if there was a carry)
        STA XH
FAR2:   CALL SELF
        LDA XH
        STA IPH
        LDA XL
        STA IPL
GO:     LDA IPL+                ; (every loop goes back here. This LMPD has a condition because one with a condition listens: it does not jump while
        LMPD JNZ                ;   somebody knocks at the machine's /IRQ. NXD does not listen. Nothing knocks yet)
        LDA IPL+
        LMPD
; ---- X = X - the word at X. Places in a procedure are written so
        LOOSE
SELF:   LDA XL+
        LMPA
        STA UU
        LDA XL+
        ADD #1
        LMPA
        STA VV
        LDA XL
        SUB UU
        STA XL
        LDA XH
        SBB VV
        STA XH
        RET SELF

; ---- XJP: CASE. At the next even address: the least, the most, a jump for all others, and the way for each
        PLACE 172
        LDA #2
        ADD IPL
        STA XL
        LDA IPH
        ADC #0
        STA XH
        LDA XL
        AND #$FE
        STA XL
        CALL TWORD              ; the least
        POPW YL,YH
        LESS Y,T
        JC  XJP2
        LDA YL
        SUB TL
        STA RR
        LDA YH
        SBB TH
        STA RH
        CALL TWORD              ; the most
        LESS T,Y
        JC  XJP3
        LDA #2                  ; past the jump for all others,
        ADDS XL
        JNC XJP1
        INC XH
XJP1:   LDA RR                  ;   and on to its own
        ADDS RR
        LDA RH
        ADCS RH
        LDA RR
        ADDS XL
        LDA RH
        ADCS XH
        JMP FAR2
        LOOSE
XJP2:   CALL TWORD              ; (past the most)
XJP3:   LDA XH
        STA IPH
        LDA XL
        STA IPL
        JMP GO

        PLACE 215               ; NOP
        NEXT1
        PLACE 214               ; XIT: the system is left. Start again
        JMP COLD
        PLACE 157               ; four codes that no compiler of this version makes. FUNS has two of them
        LDA FUNON               ;   for itself: the end,
        JZ  NOTHERE
        CALL FUNEND
        NEXT1
        PLACE 167               ;   and a jump back, by so many bytes
        LDA M+
        STA UU
        LDA FUNON
        JZ  NOTHERE
        LDA IPL
        SUB UU
        STA IPL
        LDA IPH
        SBB #0
        STA IPH
        JMP GO
        PLACE 209
        JMP NOTHERE
        PLACE 210
        JMP NOTHERE
        LOOSE
NOTHERE:
        LDA #11
        JMP ERR
        PLACE 213               ; BPT: stop here, if it is one of four lines that the debugger wants, or if it wants all
        CALL BIG
        JMP BPT1
        LOOSE
BPT1:   LDA YH                  ; (BIG has doubled it)
        SHR A
        STA YH
        LDA YL
        SHR A
        STA YL
        LML #HLTLINE,#>SYSCOM
        LDA YL
        JMP BPT2
        LOOSE
BPT2:   STC XL,#HLTLINE,#>SYSCOM
        LDA YL
        STA TL
        LDA YH
        STA TH
        STOW
        LML #BUGST,#>SYSCOM
        LDA M+
        SUB #3
        JNC BPT4
        STC XL,#BRKPTS,#>SYSCOM
        STC CL,#4
BPT3:   CALL TWORD
        LDA TL
        XOR YL
        JNZ BPT5
        LDA TH
        XOR YH
        JNZ BPT5
BPT4:   LDA #15
        JMP ERR
        LOOSE
BPT5:   DEC CL
        JNZ BPT3
        NEXT1

; ---- Long constants, in the program
        PLACE 179               ; LDC: so many words, at the next even address. The last one is first there
        NXA IPL
        STA CL
        LDA IPL
        OR  #1
        STA IPL
        LDA CL
        SUB #SMAX+1
        JNC LDCL
        LDA CL
        ADDS CL
        JMP LDC1
        LOOSE
LDC1:   LDA CL
        JZ  LDC2
LDC3:   NXA IPL
        PUSHA
        ROOM
        DEC CL
        JNZ LDC3
        NEXT1
        LOOSE
LDC2:   NEXT1
        PLACE 166               ; LSA: a string. Push where its length is, and step over it
        NXA IPL
        STA CL
        LDA IPL
        STA TL
        LDA IPH
        STA TH
        JMP LPA1
        PLACE 208               ; LPA: a row of characters. Push where the first one is
        NXA IPL
        STA CL
        LDA IPL
        ADD #1
        STA TL
        LDA IPH
        ADC #0
        STA TH
        JMP LPA1
        LOOSE
LPA1:   LDA CL
        ADDS IPL
        JNC PUSHT
        INC IPH
        JMP PUSHT

; ---- Several words: LDM pushes so many from an address, STM stores so many at one
        PLACE 188
        NXA IPL
        STA CL
        SUB #SMAX+1
        JNC LDML
        POPW XL,XH
        LDA CL
        ADDS XL                 ; from the last word down
        JNC LDM1
        INC XH
LDM1:   LDA CL
        ADDS XL
        JNC LDM2
        INC XH
LDM2:   LDA CL
        JZ  LDM4
LDM3:   LDA #-2
        ADDS XL
        JC  LDM5
        DEC XH
LDM5:   LDA XL+
        LMPA
        PUSHA
        LDA XL+
        ADD #1
        LMPA
        PUSHA
        ROOM
        DEC CL
        JNZ LDM3
LDM4:   NEXT1
        PLACE 189               ; STM. The address is under the words
        NXA IPL
        STA CL
        SUB #SMAX+1
        JNC STML
        LDA CL
        ADD A
        STA UU
        LDA EP
        SUB UU
        SUB #2
        STA ZP
        LML ZP
        LDA M+
        STA XL
        INC ZP
        LML ZP
        LDA M+
        STA XH
        LDA CL
        JZ  STM3
STM1:   POPW TL,TH
        STOW
        INC XL
        JNZ STM2
        INC XH
STM2:   DEC CL
        JNZ STM1
STM3:   LDA #-2
        ADDS EP
        NEXT1
        PLACE 168               ; MOV: so many words from one address to another
        CALL BIG
        LDA YL
        STA CL
        LDA YH
        STA CH
        POPW XL,XH
        POPW YL,YH
        CALL COPY
        NEXT1
; ---- Copy bytes from X on to Y on. CL and CH say how many
        LOOSE
COPY:   LDA CL
        JZ  COPY1
        INC CH
        JMP COPY2
        LOOSE
COPY1:  LDA CH
        JZ  COPY5
COPY2:  LDA XL+
        LMPA
        STA UU
        LDA YH
        LML YL,#>SCR
        STA M+
        LDA UU
        LML YL,#>SCR
        LMH M+
        STA M+
        INC XL
        JNZ COPY3
        INC XH
COPY3:  INC YL
        JNZ COPY4
        INC YH
COPY4:  DEC CL
        JNZ COPY2
        DEC CH
        JNZ COPY2
COPY5:  RET COPY

; ---- Bytes. LDB: an address and a number on the stack. The byte that is so far after it takes their place
        PLACE 190
        POPW TL,TH
        POP EP
        STA XH
        POP EP
        ADDS TL
        LDA XH
        ADCS TH
        LDA TL+
        LMPA
        PUSHA
        LDA #0
        PUSHA
        NEXT1
        PLACE 191               ; STB: store one. The byte is on top of both
        POPW VV,CL
        POPW TL,TH
        POPW XL,XH
        LDA TL
        ADDS XL
        LDA TH
        ADCS XH
        LDA VV
        POKE XL,XH
        NEXT1

; ---- Strings. The first byte is the length. A "string" whose address is below 256 is not one: it is a character
        PLACE 155               ; IXS: is the top word a character of the string under it? Both stay
        POPW TL,TH
        POPW XL,XH
        LDA #4
        ADDS EP
        LDA TH
        JNZ RANGE
        LDA TL
        JZ  RANGE
        LDA XL+
        LMPA
        SUB TL
        JC  RANGE
        NEXT1
        PLACE 170               ; SAS: a string goes to where one of so many characters at the most is
        NXA IPL
        STA VV
        POPW XL,XH
        LDA XH
        JNZ SAS1
        STC ZP,#<RSTR
        CALL ASTRING
SAS1:   POPW YL,YH
        LDA XL+
        LMPA
        STA CL
        LDA VV
        SUB CL
        JC  LONGS
        STC CH,#0
        INC CL
        JNZ SAS2
        INC CH
SAS2:   CALL COPY
        NEXT1
        LOOSE
LONGS:  LDA #13
        JMP ERR
; ---- X = a string of one character, XL. ZP says where in RSTR's page it is made
        LOOSE
ASTRING:
        LML ZP,#>RSTR
        STI #1
        INC ZP
        LDA XL
        LML ZP,#>RSTR
        STA M+
        LDA ZP
        SUB #1
        STA XL
        STC XH,#>RSTR
        RET ASTRING

; ---- Packed fields. IXP finds one: an array's address and a number become a word's address, how many bits, and from which
        PLACE 192
        NXA IPL                 ; elements in a word,
        STA YL
        STC YH,#0
        NXA IPL                 ;   and bits in an element
        STA K1
        POPW TL,TH
        CALL DIVIDE/UDIV
        LDA TL
        ADDS TL
        LDA TH
        ADCS TH
        POPW XL,XH
        LDA TL
        ADDS XL
        LDA TH
        ADCS XH
        PUSHW XL,XH
        LDA K1
        PUSHA
        LDA #0
        PUSHA
        STC TL,#0               ; what was left, times the bits
        JMP IXP1
        LOOSE
IXP1:   LDA RR
        JZ  IXP2
        LDA K1
        ADDS TL
        DEC RR
        JMP IXP1
        LOOSE
IXP2:   LDA TL
        JMP PUSHN
; ---- Those three off the stack: UU = from which bit, CL = how many bits, X = where. And Y = so many ones
        LOOSE
FIELD:  POP EP
        POP EP
        STA K1
        POP EP
        POP EP
        STA CL
        POPW XL,XH
        STC YL,#0
        STC YH,#0
        LDA CL
        JZ  FIELD2
FIELD1: LDA #$FF
        ADD A                   ; (the carry on)
        LDA YL
        ADCS YL
        LDA YH
        ADCS YH
        DEC CL
        JNZ FIELD1
FIELD2: RET FIELD
        PLACE 186               ; LDP: load a field
        CALL FIELD
        LDA XL+
        LMPA
        STA TL
        INC XL
        LMPA
        STA TH
        JMP LDP1
        LOOSE
LDP1:   LDA K1
        JZ  LDP2
        LDA #0
        ADD A
        LDA TH
        SHR A
        STA TH
        LDA TL
        SHR A
        STA TL
        DEC K1
        JMP LDP1
        LOOSE
LDP2:   LDA TL
        AND YL
        PUSHA
        LDA TH
        AND YH
        PUSHA
        NEXT1
        PLACE 187               ; STP: store one
        POPW TL,TH
        CALL FIELD
        LDA TL
        AND YL
        STA TL
        LDA TH
        AND YH
        STA TH
        JMP STP1
        LOOSE
STP1:   LDA K1
        JZ  STP2
        LDA TL
        ADDS TL
        LDA TH
        ADCS TH
        LDA YL
        ADDS YL
        LDA YH
        ADCS YH
        DEC K1
        JMP STP1
        LOOSE
STP2:   LDA YL                  ; the word without the field, and the field put in
        XOR #$FF
        STA YL
        LDA XL+
        LMPA
        AND YL
        ORS TL
        LDA YH
        XOR #$FF
        STA YH
        LDA XL+
        ADD #1
        LMPA
        AND YH
        ORS TH
        JMP STORET

; ============================================================
;  Sets. A set of n words is n on top of the stack, and under it the words. The first word is next to n, so a set goes on
;  downwards, and two sets have what belongs together at the same distance from their tops.
;  A set of more than SMAX words would fill the window. It is on the stack in RAM, first word lowest, and the window has
;  its address where the words would be. n says which of the two it is
; ============================================================

; ---- The two sets on the stack. CL = how many bytes the top one has, and ZP is its top. CH is the other's bytes, and EP
;      and VV are its top. VV walks down it
        LOOSE
SETS:   POP EP
        POP EP
        STA CL
        SUB #SMAX+1
        JNC LONG1
        LDA CL
        ADDS CL
        LDA EP
        STA ZP
        SUB CL
        STA EP
        POP EP
        POP EP
        STA CH
        SUB #SMAX+1
        JNC LONG
        LDA CH
        ADDS CH
        LDA EP
        STA VV
        RET SETS
; ---- A = the next byte of the top set, or 0 if it has no more
        LOOSE
SETB:   LDA CL
        JZ  SETB1
        DEC CL
        POP ZP
        RET SETB
        LOOSE
SETB1:  LDA #0
        RET SETB
        PLACE 133               ; DIF: what is in the lower one and not in the top one
        STC WW,#$FF
        JMP INT1
        PLACE 140               ; INT: what is in both
        STC WW,#0
        JMP INT1
        LOOSE
INT1:   CALL SETS
        LDA CH
        STA RR
INT2:   LDA RR
        JZ  INT3
        CALL SETB
        XOR WW
        STA UU
        DEC VV
        LML VV
        LDA M+
        AND UU
        LML VV
        STA M+
        DEC RR
        JMP INT2
        LOOSE
INT3:   LDA CH                  ; A = a set's bytes: push how many words
PUSHC:  SHR A                   ; (the carry is off or on, but bit 7 is taken away)
        AND #$7F
        JMP PUSHN
        PLACE 156               ; UNI: what is in either
        STC WW,#1
        CALL SETS
        LDA CH
        SUB CL
        JC  UNI2
        JMP UNI1
        LOOSE
UNI1:   LDA CL                  ; the top one is no longer: it is put into the other
        JZ  INT3
UNI11:  DEC VV
        POP ZP
        LML VV
        ORS M+
        DEC CL
        JNZ UNI11
        JMP INT3
        LOOSE
UNI2:   LDA CL                  ; the lower one is put into the top one,
        STA RR
        LDA CH
        STA RH
        JZ  UNI4
UNI3:   DEC ZP
        POP EP
        LML ZP
        ORS M+
        DEC RH
        JNZ UNI3
UNI4:   LDA RR                  ;   and that moves down, to where the lower one began
        SUB CH
        STA UU
        LDA ZP
        SUB UU
        STA ZP
        LDA RR
        STA CL
UNI5:   LML ZP
        LDA M+
        PUSHA
        INC ZP
        DEC CL
        JNZ UNI5
        LDA RR
        JMP PUSHC
        PLACE 160               ; ADJ: make the set so many words long, and take off how many it had
        NXA IPL
        STA K1
        SUB #SMAX+1
        JNC ADJL
        POP EP
        POP EP
        STA CH
        SUB #SMAX+1
        JNC ADJL1
        LDA K1
        ADD A
        STA CL                  ; bytes wanted,
        LDA CH
        ADDS CH                 ;   and bytes there
        XOR CL
        JNZ ADJ1
        NEXT1
        LOOSE
ADJ1:   LDA CH
        SUB CL
        JC  ADJ4
        STA UU                  ; too long: the lowest words go, and the others move down
        LDA EP
        SUB CL
        STA ZP
        SUB UU
        STA EP
        LDA CL
        JZ  ADJ3
ADJ2:   LML ZP
        LDA M+
        PUSHA
        INC ZP
        DEC CL
        JNZ ADJ2
ADJ3:   NEXT1
        LOOSE
ADJ4:   LDA CL                  ; too short: they move up, and zeros go in at the bottom
        SUB CH
        STA RR
        LDA EP
        STA ZP
        ADD RR
        ROOM
        STA EP
        STA VV
ADJ5:   LDA CH
        JZ  ADJ6
        DEC CH
        DEC VV
        POP ZP
        LML VV
        STA M+
        JMP ADJ5
        LOOSE
ADJ6:   DEC VV
        LML VV
        STI #0
        DEC RR
        JNZ ADJ6
        NEXT1
; ---- A number that may be in a set: 0 to 4,079
        MACRO MEMBER
        LDA \2
        SUB #$10
        JNC RANGE
        LDA \1
        SUB #$F0
        LDA \2
        SBB #$0F
        JNC RANGE
        ENDM
; ---- A = X / 8, the low byte of that
        LOOSE
BYTENO: LDA XL
        SHR A
        SHR A
        SHR A
        AND #$1F
        STA UU
        LDA XH
        ADD A
        ADD A
        ADD A
        ADD A
        ADD A
        OR  UU
        RET BYTENO
; ---- ZP = the byte that bit X belongs to, of the set whose top is ZP. A = the bit
        LOOSE
MEMB:   CALL BYTENO
        XOR #1                  ; the high byte of a word is nearer to the top
        XOR #$FF
        ADDS ZP                 ; ZP - 1 - that
        LDA XL
        AND #7
        ADD #<BITS
        LML A,#>BITS
        LDA M+
        RET MEMB
        PLACE 139               ; INN: is the word under the set in it?
        POP EP
        POP EP
        STA CL
        SUB #SMAX+1
        JNC INNL
        LDA CL
        ADDS CL
        LDA EP
        STA ZP
        SUB CL
        STA EP
        POPW XL,XH
        JMP INN1
        LOOSE
INN1:   LDA XH
        JNZ INN2
        LDA XL                  ; below 256. X / 8 is which byte, and there are CL of them
        SHR A
        SHR A
        SHR A
        AND #$1F
        STA UU
        SUB CL
        JNC FALSE
        LDA UU
        XOR #$FE                ; (as in MEMB)
        ADDS ZP
        LDA XL
        AND #7
        ADD #<BITS
        LML A,#>BITS
        LDA M+
        LML ZP
        AND M+
        JZ  FALSE
        JMP TRUE
        LOOSE
INN2:   MEMBER XL,XH
        LDA CL                  ; is it past the set's end? That has 8 bits for each of CL bytes
        ADD A
        STA TL
        LDA #0
        ADC A
        STA TH
        LDA TL                  ; (4 times, 8 times)
        ADDS TL
        LDA TH
        ADCS TH
        LDA TL
        ADDS TL
        LDA TH
        ADCS TH
        LDA XL
        SUB TL
        LDA XH
        SBB TH
        JNC FALSE
        CALL MEMB
        LML ZP
        AND M+
        JZ  FALSE
        JMP TRUE
        PLACE 151               ; SGS: a set of one
        POPW TL,TH
        STA XL
        LDA TH
        STA XH
        JNZ SRS1
        LDA XL                  ; below 256: the word with its bit is the first to go in, and then CL words of 0
        AND #$0F
        SUB #8
        JNC SGS1
        ADD #<BITS+8
        LML A,#>BITS
        LDA M+
        PUSHA
        LDA #0
        PUSHA
        JMP SGS2
        LOOSE
SGS1:   ADD #<BITS
        STA UU
        LDA #0
        PUSHA
        LML UU,#>BITS
        LDA M+
        PUSHA
SGS2:   ROOM
        LDA XL
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F
        STA CL
        STA K1
        JZ  SGS4
SGS3:   LDA #0
        PUSHA
        LDA #0
        PUSHA
        ROOM
        DEC CL
        JNZ SGS3
SGS4:   LDA K1
        ADD #1
        JMP PUSHN
        PLACE 148               ; SRS: a set of all from one number to another
        POPW TL,TH
        POPW XL,XH
        JMP SRS1
        LOOSE
SRS1:   MEMBER TL,TH
        MEMBER XL,XH
        LDA TL
        SUB XL
        LDA TH
        SBB XH
        JC  FALSE               ; none at all: a set of no words. (FALSE pushes a 0)
        LDA TL
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F
        STA CL
        LDA TH
        ADD A
        ADD A
        ADD A
        ADD A
        OR  CL
        SUB #SMAX               ; one more than this is how many words it needs. Too many for the window?
        JNC SRSL
        ADD #SMAX+1
        STA K1                  ; the words that it needs
        ADD A
        STA CL
        ADD EP
        ADD #2
        ROOM
SRS2:   LDA #0
        PUSHA
        DEC CL
        JNZ SRS2
SRS3:   LDA EP
        STA ZP
        CALL MEMB
        LML ZP
        ORS M+
        LDA TL                  ; was that the last?
        XOR XL
        JNZ SRS4
        LDA TH
        XOR XH
        JZ  SRS5
SRS4:   INC XL
        JNZ SRS3
        INC XH
        JMP SRS3
        LOOSE
SRS5:   LDA K1
        JMP PUSHN

; ---- Long sets, on the stack in RAM. All of this is slow and small: they are rare. (The filer has one of 64 words)

; ---- T = twice A
        LOOSE
TWICE:  ADD A
        STA TL
        LDA #0
        ADC A
        STA TH
        RET TWICE
; ---- Take T bytes of the stack in RAM: X = the new SP. 64 bytes have to be left above the heap
        LOOSE
TAKE:   LDA SPL
        SUB TL
        STA XL
        LDA SPH
        SBB TH
        JC  OVER
        STA XH
        LDA XL
        SUB NPL
        STA UU
        LDA XH
        SBB NPH
        JC  OVER
        JNZ TAKE1
        LDA UU
        SUB #64
        JC  OVER
TAKE1:  LDA XL
        STA SPL
        LDA XH
        STA SPH
        RET TAKE
; ---- X = X + T
        MACRO XPLUST
        LDA TL
        ADDS XL
        LDA TH
        ADCS XH
        ENDM
; ---- LDC, LDM and STM
        LOOSE
LDCL:   LDA CL
        CALL TWICE
        CALL TAKE
        XPLUST
LDCL1:  NXA IPL
        STA TL
        NXA IPL
        STA TH
        CALL DOWN2
        STOW
        DEC XL
        DEC CL
        JNZ LDCL1
        JMP PUSHSP
        LOOSE
LDML:   LDA CL
        CALL TWICE
        CALL TAKE
        LDA TL
        STA CL
        LDA TH
        STA CH
        LDA XL
        STA YL
        LDA XH
        STA YH
        POPW XL,XH
        CALL COPY
PUSHSP: LDA SPL
        STA TL
        LDA SPH
        STA TH
        JMP PUSHT
        LOOSE
STML:   LDA CL
        CALL TWICE
        LDA TL
        STA CL
        LDA TH
        STA CH
        POPW XL,XH
        LDA XL                  ; the words go off the stack
        ADD TL
        STA SPL
        LDA XH
        ADC TH
        STA SPH
        POPW YL,YH
        CALL COPY
        NEXT1
; ---- A set comes off the window: X = where it is in RAM, and NN = its words. A short one is put there first. If it was
;      a long one, OS = where the stack was before it
        LOOSE
PULL:   POP EP
        POP EP
        STA NN
        CALL TWICE
        LDA NN
        SUB #SMAX+1
        JNC PULL3
        CALL TAKE
        LDA NN
        STA CL
PULL1:  LDA CL
        JZ  PULL2
        DEC CL
        POPW TL,TH
        CALL TOFRAME
        JMP PULL1
        LOOSE
PULL2:  LDA SPL
        STA XL
        LDA SPH
        STA XH
        RET PULL
        LOOSE
PULL3:  POPW XL,XH
        LDA XL
        ADD TL
        STA OSL
        LDA XH
        ADC TH
        STA OSH
        RET PULL
; ---- X and NN are a set, and it is the answer: on the stack with it, or in the window if it is short
        LOOSE
GIVE:   LDA NN
        STA CL
        CALL TWICE
        XPLUST                  ; from the last word down
        LDA OSL
        STA YL
        LDA OSH
        STA YH
        LDA NN
        SUB #SMAX+1
        JNC GIVE3
        LDA TL
        ADD EP
        ROOM
GIVE1:  LDA CL
        JZ  GIVE2
        DEC CL
        CALL DOWN2
        LOADX
        DEC XL
        JMP GIVE1
        LOOSE
GIVE2:  CALL YSP
        RET GIVE
        LOOSE
GIVE3:  LDA XL                  ; is it there already?
        XOR YL
        JNZ GIVE4
        LDA XH
        XOR YH
        JZ  GIVE5
GIVE4:  LDA CL
        JZ  GIVE6
        DEC CL
        CALL DOWN2
        CALL TWORD
        CALL DOWN2
        CALL YDOWN
        LDA TH
        POKE YL,YH
        CALL YDOWN
        LDA TL
        POKE YL,YH
        JMP GIVE4
        LOOSE
GIVE5:  LDA YL
        SUB TL
        STA YL
        LDA YH
        SBB TH
        STA YH
GIVE6:  CALL YSP
        PUSHW SPL,SPH
        ROOM
        RET GIVE
        LOOSE
YDOWN:  LDA YL
        JNZ YDOWN1
        DEC YH
YDOWN1: DEC YL
        RET YDOWN
; ---- SP = Y
        LOOSE
YSP:    LDA YL
        STA SPL
        LDA YH
        STA SPH
        RET YSP
; ---- DIF, INT, UNI and comparing, if one of the two is long. WW says which
        LOOSE
LONG:   LDA ZP                  ; back to where they both are in the window
        STA EP
LONG1:  LDA #2
        ADDS EP
        CALL PULL
        CALL SETA
        CALL PULL
        CALL SETB2
        LDA WW                  ; the answer is made in B. UNI: that is the longer one
        STA FLA
        STC FLB,#0
        JZ  LONG3
        XOR #$FF
        JZ  LONG3
        STC FLA,#$FF
        LDA WW
        XOR #2
        JZ  LONG4
        STC FLB,#$FF
        LDA NBB
        SUB NA
        JNC LONG3
        CALL SWAP
LONG3:  CALL MIX
        LDA BL
        STA XL
        LDA BH
        STA XH
        LDA NBB
        STA NN
        CALL GIVE
        LDA NN
        JMP PUSHN
        LOOSE
LONG4:  CALL MIX                ; comparing: is something only in B?
        STA RR
        CALL SWAP
        CALL MIX                ;   and only in A?
        STA TH
        LDA RR
        STA TL
        LDA OSL
        STA SPL
        LDA OSH
        STA SPH
        JMP CMPSET3
        LOOSE
SETA:   LDA XL
        STA AL
        LDA XH
        STA AH
        LDA NN
        STA NA
        RET SETA
        LOOSE
SETB2:  LDA XL
        STA BL
        LDA XH
        STA BH
        LDA NN
        STA NBB
        RET SETB2
        LOOSE
SWAP:   LDA AL
        STA XL
        LDA AH
        STA XH
        LDA NA
        STA NN
        LDA BL
        STA AL
        LDA BH
        STA AH
        LDA NBB
        STA NA
        CALL SETB2
        RET SWAP
; ---- B = A and B, or with one or all of these turned over first or last. If they are compared, B stays. A = 0 if
;      nothing was left
        LOOSE
MIX:    STC VV,#0
        LDA NA
        STA CL
        LDA NBB
        STA CH
        LDA AL
        STA XL
        LDA AH
        STA XH
        LDA BL
        STA YL
        LDA BH
        STA YH
MIX1:   LDA CH
        JZ  MIX3
        DEC CH
        STC TL,#0
        STC TH,#0
        LDA CL
        JZ  MIX2                ; (A has no more)
        DEC CL
        CALL TWORD
MIX2:   LDA TL
        CALL MIXB
        LDA TH
        CALL MIXB
        JMP MIX1
        LOOSE
MIX3:   LDA VV
        RET MIX
        LOOSE
MIXB:   XOR FLA
        STA UU
        LDA YL+
        LMPA
        XOR FLB
        AND UU
        XOR FLB
        STA UU
        ORS VV
        LDA WW
        XOR #2
        JZ  MIXB1
        LDA UU
        POKE YL,YH
MIXB1:  INC YL
        JNZ MIXB2
        INC YH
MIXB2:  RET MIXB
; ---- X on, NN words are 0
        LOOSE
ZEROS:  STC TL,#0
        STC TH,#0
        LDA NN
        STA CL
ZEROS1: CALL TOFRAME
        DEC CL
        JNZ ZEROS1
        RET ZEROS
; ---- ADJ, if it was long or will be
        LOOSE
ADJL1:  LDA #2
        ADDS EP
        JMP ADJL
        LOOSE
ADJL:   LDA SPL
        STA OSL
        LDA SPH
        STA OSH
        CALL PULL
        LDA NN
        SUB K1
        JNC ADJL2               ; it was as long, or longer
        CALL SETA
        LDA K1
        STA NN
        CALL TWICE
        CALL TAKE
        CALL SETB2
        CALL ZEROS
        STC WW,#1
        STC FLA,#$FF
        STC FLB,#$FF
        CALL MIX
        LDA BL
        STA XL
        LDA BH
        STA XH
ADJL2:  LDA K1
        STA NN
        CALL GIVE
        LDA K1
        SUB #SMAX+1
        JC  ADJL3
        NXA IPL                 ; it has to be stored now. As a parameter it would have to be in the window
        XOR #189
        JNZ NOTHERE
        LDA IPL+
        LMPD
        LOOSE
ADJL3:  NEXT1
; ---- Y = the byte of the long set A that bit X belongs to. A = the bit
        LOOSE
BITAT:  CALL BYTENO
        ADD AL
        STA YL
        LDA AH
        ADC #0
        STA YH
        LDA XH
        AND #8
        JZ  BITAT1
        INC YH
BITAT1: LDA XL
        AND #7
        ADD #<BITS
        LML A,#>BITS
        LDA M+
        RET BITAT
; ---- INN in a long set
        LOOSE
INNL:   LDA #2
        ADDS EP
        CALL PULL
        CALL SETA
        LDA OSL
        STA SPL
        LDA OSH
        STA SPH
        POPW XL,XH
        MEMBER XL,XH
        CALL BYTENO             ; is it past the set's end?
        SHR A
        AND #$7F
        STA UU
        LDA XH
        AND #8
        ADD A
        ADD A
        ADD A
        ADD A
        OR  UU
        SUB NA
        JNC FALSE
        CALL BITAT
        STA UU
        LDA YL+
        LMPA
        AND UU
        JZ  FALSE
        JMP TRUE
; ---- SRS and SGS, if they make a long set
        LOOSE
SRSL:   ADD #SMAX+1
        STA NN
        LDA XL
        STA YL
        LDA XH
        STA YH
        LDA TL
        STA BL
        LDA TH
        STA BH
        LDA NN
        CALL TWICE
        CALL TAKE
        CALL SETA
        CALL ZEROS
        LDA YL
        STA XL
        LDA YH
        STA XH
SRSL1:  CALL BITAT
        STA UU
        LDA YL+
        LMPA
        OR  UU
        POKE YL,YH
        LDA XL                  ; was that the last?
        XOR BL
        JNZ SRSL2
        LDA XH
        XOR BH
        JZ  SRSL3
SRSL2:  INC XL
        JNZ SRSL1
        INC XH
        JMP SRSL1
        LOOSE
SRSL3:  PUSHW SPL,SPH
        ROOM
        LDA NN
        JMP PUSHN

; ============================================================
;  Comparing other things: the byte after the code says what. An answer is 1 for less, 2 for equal, 4 for
;  greater, and 8 for two sets that neither has all of the other. OPM says which of them are true
; ============================================================
        PLACE 175               ; EQU
        LDA #2
        JMP CMP
        PLACE 176               ; GEQ
        LDA #6
        JMP CMP
        PLACE 177               ; GTR
        LDA #4
        JMP CMP
        PLACE 180               ; LEQ
        LDA #3
        JMP CMP
        PLACE 181               ; LES
        LDA #1
        JMP CMP
        PLACE 183               ; NEQ
        LDA #13
        JMP CMP
        LOOSE
CMP:    STA OPM
        NXA IPL
        STA VV
        XOR #2
        JZ  CMPREAL
        LDA VV
        XOR #4
        JZ  CMPSTR
        LDA VV
        XOR #6
        JZ  CMPBOOL
        LDA VV
        XOR #8
        JZ  CMPSET
        LDA VV
        SUB #14
        JNC NOTHERE
        CALL BIG                ; bytes (10) or words (12), and how many
        LDA VV
        XOR #10
        JNZ CMP1
        LDA YH                  ; (BIG has doubled it: halve it for bytes)
        SHR A
        STA YH
        LDA YL
        SHR A
        STA YL
CMP1:   LDA YL
        STA CL
        LDA YH
        STA CH
        POPW YL,YH
        POPW XL,XH
        CALL CMPB
ANSWER: AND OPM
        JZ  FALSE
        JMP TRUE
; ---- Compare CL and CH bytes at X with those at Y: A = 1, 2 or 4
        LOOSE
CMPB:   LDA CL
        OR  CH
        JZ  CMPB5
        LDA XL+
        LMPA
        STA UU
        LDA YL+
        LMPA
        SUB UU
        JC  CMPB6
        JNZ CMPB7
        INC XL
        JNZ CMPB2
        INC XH
CMPB2:  INC YL
        JNZ CMPB3
        INC YH
CMPB3:  LDA CL
        JNZ CMPB4
        DEC CH
CMPB4:  DEC CL
        JMP CMPB
        LOOSE
CMPB5:  LDA #2
        RET CMPB
        LOOSE
CMPB6:  LDA #4
        RET CMPB
        LOOSE
CMPB7:  LDA #1
        RET CMPB
        LOOSE
CMPBOOL:
        POP EP
        POP EP
        AND #1
        STA UU
        POP EP
        POP EP
        AND #1
        SUB UU
        JC  CMPB8
        JZ  CMPB9
        LDA #4
        JMP ANSWER
        LOOSE
CMPB8:  LDA #1
        JMP ANSWER
        LOOSE
CMPB9:  LDA #2
        JMP ANSWER
        LOOSE
CMPSTR: POPW XL,XH              ; the second string
        LDA XH
        JNZ CMPSTR1
        STC ZP,#<RSTR+2
        CALL ASTRING
CMPSTR1:
        LDA XL
        STA YL
        LDA XH
        STA YH
        POPW XL,XH              ;   and the first
        LDA XH
        JNZ CMPSTR2
        STC ZP,#<RSTR
        CALL ASTRING
CMPSTR2:
        LDA XL+
        LMPA
        STA K1
        LDA YL+
        LMPA
        STA K2
        INC XL                  ; to their first characters
        JNZ CMPSTR3
        INC XH
CMPSTR3:
        INC YL
        JNZ CMPSTR4
        INC YH
CMPSTR4:
        STC CH,#0
        LDA K1                  ; as far as the shorter one goes,
        SUB K2
        JC  CMPSTR5
        LDA K2
        JMP CMPSTR6
        LOOSE
CMPSTR5:
        LDA K1
CMPSTR6:
        STA CL
        CALL CMPB
        STA UU
        XOR #2
        JNZ CMPSTR7
        LDA K1                  ;   and then the longer one is greater
        SUB K2
        JC  CMPB8
        JZ  CMPB9
        LDA #4
        JMP ANSWER
        LOOSE
CMPSTR7:
        LDA UU
        JMP ANSWER
        LOOSE
CMPSET: STC WW,#2
        CALL SETS               ; TL: something is only in the lower one. TH: only in the top one
        STC TL,#0
        STC TH,#0
CMPSET1:
        LDA CL
        OR  CH
        JZ  CMPSET3
        CALL SETB
        STA UU
        LDA CH
        JZ  CMPSET2
        DEC CH
        POP EP
CMPSET2:
        STA K1
        XOR #$FF
        AND UU
        ORS TH
        LDA UU
        XOR #$FF
        AND K1
        ORS TL
        JMP CMPSET1
        LOOSE
CMPSET3:
        LDA TL
        JZ  CMPSET4
        LDA TH
        JZ  CMPSET5
        LDA #8
        JMP ANSWER
        LOOSE
CMPSET4:
        LDA TH
        JZ  CMPB9
        LDA #1
        JMP ANSWER
        LOOSE
CMPSET5:
        LDA #4
        JMP ANSWER

; ============================================================
;  Calling a procedure. Its frame in RAM, from the lowest byte up:
;     -4   the old main program's frame (only if this is a main program itself, or a procedure of the system's)
;     -2   how many bytes waited in the window
;      0   the frame one level out, 2 the caller's frame, 4 its table, 6 its segment, 8 its place, 10 its stack
;     12   the parameters, the last one first, and then the variables
;  A procedure's table of attributes: its number, its level, and before those, going down: where it starts, where its
;  end is, how many bytes of parameters, how many of variables, and the ways for long jumps
; ============================================================
        PLACE 206               ; CLP: a procedure inside this one
        STC HOW,#0
        JMP CALLP
        PLACE 207               ; CGP: a procedure of the main program
        STC HOW,#1
        JMP CALLP
        PLACE 174               ; CIP: one further out. Its level says how far
        STC HOW,#2
        JMP CALLP
        PLACE 194               ; CBP: one of the outermost level
        STC HOW,#3
        JMP CALLP
        LOOSE
CALLP:  NXA IPL
        STA PN
        STC EXTN,#0
        LDA SGL
        STA NSL
        LDA SGH
        STA NSH
        JMP CALL1
        PLACE 205               ; CXP: one in another segment
        STC HOW,#2
        NXA IPL
        STA SNO
        LDA SGL
        LDM SGH
        LMPA
        XOR SNO
        JZ  CALLP               ; (it is this one)
        JMP CXP1
        LOOSE
CXP1:   NXA IPL
        STA PN
CXP2:   STC EXTN,#1
        LDA SNO
        JZ  CXPSYS
        CALL INTABLE
        LML ZP,#>INTSEG
        LDA M+
        JZ  CXPREAD
        LML ZP,#>INTSEG               ; one more use of it
        INC M+
        CALL WHERE
        JMP CALL1
        LOOSE
CXPSYS: LML #<INTSEG,#>INTSEG
        INC M+
        STC NSL,#<TOP-2,#>TOP-2
        JMP CALL1
; ---- ZP = where the table INTSEG has segment SNO: LML ZP,#>INTSEG points there
        LOOSE
INTABLE:
        LDA SNO
        ADD A
        ADD A
        AND #$7F
        ADD #<INTSEG
        STA ZP
        RET INTABLE
; ---- NS = the address in that entry
        LOOSE
WHERE:  LDA #2
        ADDS ZP
        LML ZP,#>INTSEG
        LDA M+
        STA NSL
        INC ZP
        LML ZP,#>INTSEG
        LDA M+
        STA NSH
        RET WHERE
; ---- The segment is not in memory. All that is in the window goes to RAM, the parameters too, and the segment is read
;      in below that. The window still has the parameters
        LOOSE
CXPREAD:
        LDA EP
        SUB #E0
        STA WAIT
        CALL SPILL
        LDA SPL
        STA SSL
        LDA SPH
        STA SSH
        CALL GETSEG
        CALL WHERE              ; (GETSEG leaves ZP on the entry)
        CALL TABLE
        LDA PARL                ; when it returns the parameters are gone
        ADDS SSL
        LDA PARH
        ADCS SSH
        JMP CALL3
        LOOSE
CALL1:  CALL TABLE
        LDA WAIT
        JZ  CALL2
        CALL SPILL              ; what waits goes to RAM
CALL2:
        LDA SPL
        STA SSL
        LDA SPH
        STA SSH
; ---- F = where the parameters will be: SP less the variables and the parameters. There have to be 80 bytes between that
;      and the heap
CALL3:  LDA SPL
        SUB DATL
        STA FL
        LDA SPH
        SBB DATH
        JC  FULL
        STA FH
        LDA FL
        SUB PARL
        STA FL
        LDA FH
        SBB PARH
        JC  FULL
        STA FH
        LDA FL
        SUB NPL
        STA UU
        LDA FH
        SBB NPH
        JC  FULL
        JNZ CALL4
        LDA UU
        SUB #80
        JC  FULL
CALL4:  LDA FL                  ; the parameters come out of the window
        STA XL
        LDA FH
        STA XH
        LDA PARL
        STA CL
CALL5:  LDA CL
        JZ  CALL7
        POPW TL,TH
        STOW
        INC XL
        JNZ CALL6
        INC XH
CALL6:  LDA #-2
        ADDS CL
        JMP CALL5
        LOOSE
CALL7:  STC EP,#E0
        CALL OUTER              ; X = the frame one level out
        LDA XL
        STA YL
        LDA XH
        STA YH
        LDA FL                  ; F = the frame, and X = 2 below it
        SUB #12
        STA FL
        LDA FH
        SBB #0
        STA FH
        LDA FL
        SUB #2
        STA XL
        STA SPL
        LDA FH
        SBB #0
        STA XH
        STA SPH
        LDA XH
        LML XL,#>SCR
        STA M+
        LDA WAIT
        LML XL,#>SCR
        LMH M+
        STA M+
        STI #0
        INC XL
        INC XL
        JNZ CALL71
        INC XH
CALL71: PUTW YL,YH
        JNZ CALL72
        INC XH
CALL72: LDA ML
        SUB #10
        STA TL
        LDA MH
        SBB #0
        STA TH
        PUTW TL,TH
        JNZ CALL73
        INC XH
CALL73: PUTW JTL,JTH
        JNZ CALL74
        INC XH
CALL74: PUTW SGL,SGH
        JNZ CALL75
        INC XH
CALL75: PUTW IPL,IPH
        JNZ CALL76
        INC XH
CALL76: PUTW SSL,SSH
        LDA FL                  ; this frame is the running one now
        ADD #10
        STA ML
        LDA FH
        ADC #0
        STA MH
        LDA HOW
        XOR #3
        JNZ CALL8
        CALL MAIN
CALL8:  LDA NSL
        STA SGL
        LDA NSH
        STA SGH
        LDA NJL
        STA JTL
        SUB #2
        STA XL
        LDA NJH
        STA JTH
        SBB #0
        STA XH
        JMP FAR2                ; on to where it starts
        LOOSE
FULL:   LDA EXTN                ; no room. The segment is not used after all
        JZ  OVER
        CALL INTABLE
        LML ZP,#>INTSEG
        DEC M+
        JMP OVER
; ---- T to X, and X on
        LOOSE
TOFRAME:
        STOW
        INC XL
        JNZ TOFRAME1
        INC XH
TOFRAME1:
        RET TOFRAME
; ---- The new frame is a main program's: keep the old one's under it, and G = this one
        LOOSE
MAIN:   LDA GL
        SUB #10
        STA TL
        LDA GH
        SBB #0
        STA TH
        LDA #-2
        ADDS SPL
        JC  MAIN1
        DEC SPH
MAIN1:  LDA SPL
        STA XL
        LDA SPH
        STA XH
        STOW
        LDA ML
        STA GL
        LDA MH
        STA GH
        LDA FAILED
        JZ  MAIN2
        STC FAILED,#0           ; and if it is the system's procedure for errors, the system wants to know where it is
        STC XL,#BOMBP,#>SYSCOM
        LDA FL
        STA TL
        LDA FH
        STA TH
        STOW
        STC XL,#LASTMP,#>SYSCOM
        STOW
MAIN2:  RET MAIN
; ---- NJ = the table of procedure PN of segment NS, and what is in it: PAR, DAT, LEX. WAIT = the bytes in the window that
;      are no parameters
        LOOSE
TABLE:  LDA NSL
        SUB PN
        STA XL
        LDA NSH
        SBB #0
        STA XH
        LDA XL
        SUB PN
        STA XL
        JNC TABLE1
        DEC XH
TABLE1: CALL SELF
        LDA XL
        STA NJL
        LDA XH
        STA NJH
        LDA XL+
        LMPA
        JZ  NATIVE
        LDA M+
        STA LEX
        LDA #-8
        ADDS XL
        JC  TABLE2
        DEC XH
TABLE2: FETCH DATL,DATH
        JNZ TABLE5
        INC XH
TABLE5: FETCH PARL,PARH
        LDA EP
        SUB #E0
        SUB PARL
        STA WAIT
        LDA HOW                 ; a procedure of level 0 or less is a main program's kind
        XOR #2
        JNZ TABLE3
        LDA LEX
        JZ  TABLE4
        JNN TABLE3
TABLE4: STC HOW,#3
TABLE3: RET TABLE
        LOOSE
NATIVE: LDA EXTN                ; its number is 0: it is in another machine's code. That cannot be run
        JZ  NOTHERE
        CALL INTABLE
        LML ZP,#>INTSEG
        DEC M+
        JMP NOTHERE
; ---- The first WAIT bytes of the window to RAM, under SP
        LOOSE
SPILL:  STC ZP,#E0
        LDA WAIT
        STA CL
SPILL1: LDA CL
        JZ  SPILL3
        LDA #-2
        ADDS CL
        LDA #-2
        ADDS SPL
        JC  SPILL2
        DEC SPH
SPILL2: LML ZP
        LDA M+
        POKE SPL,SPH
        INC ZP
        LML ZP
        LDA M+
        STA UU
        INC SPL
        LDA UU
        POKE SPL,SPH
        DEC SPL
        INC ZP
        JMP SPILL1
        LOOSE
SPILL3: RET SPILL
; ---- X = the frame one level out from the procedure that is called
        LOOSE
OUTER:  LDA ML
        SUB #10
        STA XL
        LDA MH
        SBB #0
        STA XH
        LDA HOW
        JZ  OUTER4              ; it is the running one's
        XOR #2
        JZ  OUTER2
        LDA GL
        SUB #10
        STA XL
        LDA GH
        SBB #0
        STA XH
        LDA HOW
        XOR #1
        JZ  OUTER4              ; the main program's
        CALL XLINK              ; a main program: what the old one had
OUTER4: RET OUTER
        LOOSE
OUTER2: LDA JTL                 ; as many of the frames around the running one as its level is above the one that is wanted.
        LDM JTH                 ;   (The 1979 interpreter goes up the callers until a level is right. That is the same frame, for a
        LMPA                    ;   procedure can only call what it can see, and it is a longer way)
        LDA M+
        SUB LEX
        JN  OUTER4
        STA CL
OUTER3: LDA XL+                 ; (CALL XLINK, written out)
        LMPA
        STA UU
        INC XL
        LMPA
        STA XH
        LDA UU
        STA XL
        DEC CL
        JNN OUTER3
        JMP OUTER4

; ---- Returning. The byte after the code says how many words are its result
        PLACE 193               ; RBP: from a main program: the old one is back
        LDA ML
        SUB #14
        STA XL
        LDA MH
        SBB #0
        STA XH
        CALL TWORD
        LDA TL
        ADD #10
        STA GL
        LDA TH
        ADC #0
        STA GH
        JMP RNP1
        PLACE 173               ; RNP
RNP1:   NXA IPL
        STA K1
        LDA ML
        SUB #12
        STA XL
        LDA MH
        SBB #0
        STA XH
        JMP RNP2
        LOOSE
RNP2:   LDA XL+
        LMPA
        STA WAIT
        LDA ML
        STA XL
        LDA MH
        STA XH
        FETCH SPL,SPH           ; the caller's stack, and what waited comes back to the window
        STC EP,#E0
        LDA WAIT
        JZ  RNP5
        ADDS SPL
        STA XL
        JNC RNP3
        INC SPH
RNP3:   LDA SPH
        STA XH
RNP4:   CALL DOWN2
        LOADX
        DEC XL
        LDA #-2
        ADDS WAIT
        JNZ RNP4
RNP5:   LDA K1                  ; the result: the variables 1 to K1. F = where the last one is
        ADD A
        STA K1
        ADD ML
        STA FL
        LDA MH
        ADC #0
        STA FH
        LDA ML                  ; the caller's registers
        SUB #8
        STA XL
        LDA MH
        SBB #0
        STA XH
        FETCH TL,TH
        JNZ RNP10
        INC XH
RNP10:  LDA TL
        ADD #10
        STA ML
        LDA TH
        ADC #0
        STA MH
        FETCH JTL,JTH
        JNZ RNP11
        INC XH
RNP11:  FETCH TL,TH
        JNZ RNP12
        INC XH
RNP12:  LDA TL
        XOR SGL
        JNZ RNP8
        LDA TH
        XOR SGH
        JZ  RNP9
RNP8:   LDA SGL                 ; another segment: this one is used once less
        LDM SGH
        LMPA
        STA SNO
        CALL INTABLE
        LML ZP,#>INTSEG
        DEC M+
        LDA TL
        STA SGL
        LDA TH
        STA SGH
RNP9:   FETCH IPL,IPH
        LDA K1                  ; and the result goes on the stack, the first word on top
        JZ  RNP7
        ADD EP
        ROOM
        LDA FL
        STA XL
        LDA FH
        STA XH
RNP6:   LOADX
        DEC XL
        CALL DOWN2
        LDA #-2
        ADDS K1
        JNZ RNP6
RNP7:   NEXT1
; ---- X = X - 2
        LOOSE
DOWN2:  LDA #-2
        ADDS XL
        JC  DOWN21
        DEC XH
DOWN21: RET DOWN2

; ---- Something in the program was wrong. A = which error. The system has a procedure for that, number 2
        LOOSE
ERR:    STA VV
        LDA FUNON
        JZ  ERR0
        CALL FUNEND             ; (one of the functions in p-code: it is its caller's error)
ERR0:   LDA VV
        STA TL
        STC TH,#0
        XOR #4
        JNZ ERR1
        STC NPL,#<HEAP,#>HEAP   ; no room: give it all the heap's, for the system's procedure needs some
ERR1:   STC XL,#XEQERR,#>SYSCOM
        STOW
        LDA IPL
        STA TL
        LDA IPH
        STA TH
        STC XL,#BOMBIPC,#>SYSCOM
        STOW
        STC EP,#E0
        STC FAILED,#1
        STC SNO,#0
        STC PN,#2
        STC HOW,#2
        JMP CXP2

; ---- Read segment SNO from its unit to the top of the stack. Its number has to be in its last word
        LOOSE
GETSEG: LDA SNO                 ; 6 bytes for each
        ADD A
        ADD SNO
        STA XL
        ADD XL
        ADD #<SEGTBL
        STA XL
        LDA #>SEGTBL
        ADC #0
        STA XH
        CALL TWORD
        LDA TL
        STA UNIT
        CALL TWORD
        LDA TL
        STA BLKL
        LDA TH
        STA BLKH
        CALL TWORD
        LDA TL
        STA LENL
        LDA TH
        STA LENH
        OR  TL
        JZ  NOPROC
        LDA SPL                 ; its last word will be just below where the stack is now
        SUB #2
        STA NSL
        LDA SPH
        SBB #0
        STA NSH
        CALL TAKE
        STC IOW,#0
        CALL DISK
        CALL RESULT
        LDA TL
        JNZ SYSIO
        LDA NSL
        LDM NSH
        LMPA
        XOR SNO
        JNZ NOPROC
        CALL INTABLE
        LML ZP,#>INTSEG
        STI #1
        INC ZP
        INC ZP
        LDA NSL
        LML ZP,#>INTSEG
        STA M+
        INC ZP
        LDA NSH
        LML ZP,#>INTSEG
        STA M+
        CALL INTABLE
        RET GETSEG
        LOOSE
NOPROC: LDA #2
        JMP ERR
        LOOSE
SYSIO:  LDA #9
        JMP ERR
; ---- A = how it went, for the system to see
        LOOSE
RESULT: STA TL
        LML #IORSLT,#>SYSCOM
        STA M+
        STI #0
        RET RESULT

; ============================================================
;  The standard procedures: CSP and a number. CSPT has the address of each
; ============================================================
        PLACE 158
        NXA IPL
        SUB #41
        JNC NOTHERE
        ADD #41
        ADD A
        STA ZP
        JMP CSP1
        LOOSE
CSP1:   LML ZP,#>CSPT
        LDA M+
        JN  FUN
        STA R_GO
        INC ZP
        LML ZP,#>CSPT
        LDA M+
        STA R_GO+1
        RET GO
        LOOSE
S_IOC:  LML #IORSLT,#>SYSCOM          ; IOCHECK: stop if the last input or output went wrong
        LDA M+
        JNZ USERIO
        LDA M+
        JNZ USERIO
        NEXT1
        LOOSE
USERIO: LDA #10
        JMP ERR
        LOOSE
S_IOR:  STC XL,#IORSLT,#>SYSCOM       ; IORESULT
        JMP LOAD
; ---- The system keeps a directory just above the heap. It is dropped when the heap is used
        LOOSE
NODIR:  STC XL,#GDIRP,#>SYSCOM
        CALL TWORD
        LDA TL
        OR  TH
        JZ  NODIR1
        LDA TL
        STA NPL
        LDA TH
        STA NPH
        LML #GDIRP,#>SYSCOM
        STI #0
        STI #0
NODIR1: RET NODIR
        LOOSE
S_NEW:  CALL NODIR              ; NEW: so many words, and where the address goes
        POPW YL,YH
        POPW XL,XH
        LDA NPL
        STA TL
        LDA NPH
        STA TH
        STOW
        LDA YL
        ADDS YL
        LDA YH
        ADCS YH
        JC  OVER
        LDA YL
        ADDS NPL
        LDA YH
        ADCS NPH
        JC  OVER
        LDA SPL
        SUB NPL
        STA UU
        LDA SPH
        SBB NPH
        JC  OVER
        JNZ NEW1
        LDA UU
        SUB #64
        JC  OVER
NEW1:   NEXT1
        LOOSE
S_MARK: CALL NODIR              ; MARK: where the heap is. The system also wants to know where the frame is now
        LDA NPL
        STA TL
        LDA NPH
        STA TH
        POPW XL,XH
        STOW
        LDA ML
        SUB #10
        STA TL
        LDA MH
        SBB #0
        STA TH
        STC XL,#LASTMP,#>SYSCOM
        JMP STORET
        LOOSE
S_RLS:  POPW XL,XH              ; RELEASE
        CALL TWORD
        LDA TL
        STA NPL
        LDA TH
        STA NPH
        LML #GDIRP,#>SYSCOM
        STI #0
        STI #0
        NEXT1
        LOOSE
S_MEMA: STC XL,#GDIRP,#>SYSCOM        ; MEMAVAIL: words between the heap and the stack
        CALL TWORD
        LDA TL
        OR  TH
        JNZ MEMA1
        LDA NPL
        STA TL
        LDA NPH
        STA TH
MEMA1:  LDA SPL
        SUB TL
        STA TL
        LDA SPH
        SBB TH
        STA TH
        LDA #0
        ADD A
        LDA TH
        SHR A
        STA TH
        LDA TL
        SHR A
        STA TL
        JMP PUSHT
; ---- MOVELEFT and MOVERIGHT: X = from, Y = to, C = how many bytes. Carry: none
        LOOSE
MOVES:  POPW CL,CH
        POPW TL,TH
        POPW YL,YH
        LDA TL
        ADDS YL
        LDA TH
        ADCS YH
        POPW TL,TH
        POPW XL,XH
        LDA TL
        ADDS XL
        LDA TH
        ADCS XH
        LDA CH
        ADD A
        RET MOVES
        LOOSE
S_MVL:  CALL MOVES
        JC  MVL1
        CALL COPY
MVL1:   NEXT1
        LOOSE
S_MVR:  CALL MOVES              ; from the last byte back
        JC  MVL1
        LDA CL
        OR  CH
        JZ  MVL1
        LDA CL
        ADDS XL
        LDA CH
        ADCS XH
        LDA CL
        ADDS YL
        LDA CH
        ADCS YH
        LDA CL
        JZ  MVR1
        INC CH
MVR1:   LDA #-1
        ADDS XL
        JC  MVR2
        DEC XH
MVR2:   LDA #-1
        ADDS YL
        JC  MVR3
        DEC YH
MVR3:   LDA XL+
        LMPA
        POKE YL,YH
        DEC CL
        JNZ MVR1
        DEC CH
        JNZ MVR1
        NEXT1
        LOOSE
S_FLC:  POPW VV,WW              ; FILLCHAR: so many bytes the same
        POPW CL,CH
        POPW TL,TH
        POPW XL,XH
        LDA TL
        ADDS XL
        LDA TH
        ADCS XH
        LDA CH
        JN  FLC4
        OR  CL
        JZ  FLC4
        LDA CL
        JZ  FLC1
        INC CH
FLC1:   LDA VV
        POKE XL,XH
        INC XL
        JNZ FLC2
        INC XH
FLC2:   DEC CL
        JNZ FLC1
        DEC CH
        JNZ FLC1
FLC4:   NEXT1
; ---- SCAN: look from an address on for a byte that is one character (or is not). How far it got is the answer. It looks
;      so many bytes at the most, and backwards if that is less than 0
        LOOSE
S_SCN:  POPW TL,TH              ; (a mask that nothing uses)
        POPW TL,TH
        POPW XL,XH
        LDA TL
        ADDS XL
        LDA TH
        ADCS XH
        POPW VV,WW              ; the character,
        POPW K1,K2              ;   1: look for one that is not it,
        POPW CL,CH              ;   how far,
        LDA K1
        AND #1
        STA K1
        STC TL,#0               ;   and how far it is
        STC TH,#0
SCN1:   LDA TL
        XOR CL
        JNZ SCN2
        LDA TH
        XOR CH
        JZ  SCN9
SCN2:   LDA XL+
        LMPA
        XOR VV
        JZ  SCN3
        LDA #1
SCN3:   XOR K1                  ; 0: it is what is looked for
        JZ  SCN9
        LDA CH
        JN  SCN6
        INC TL
        JNZ SCN4
        INC TH
SCN4:   INC XL
        JNZ SCN1
        INC XH
        JMP SCN1
        LOOSE
SCN6:   LDA #-1
        ADDS TL
        JC  SCN7
        DEC TH
SCN7:   LDA #-1
        ADDS XL
        JC  SCN1
        DEC XH
        JMP SCN1
        LOOSE
SCN9:   JMP PUSHT
        LOOSE
S_TIM:  STC TL,#0               ; TIME: there is no clock in this machine, so both words are 0
        STC TH,#0
        POPW XL,XH
        STOW
        POPW XL,XH
        STOW
        NEXT1
        LOOSE
S_GSEG: POPW TL,TH              ; read a segment and keep it
        LDA TL
        AND #31
        STA SNO
        CALL INTABLE
        LML ZP,#>INTSEG
        LDA M+
        JZ  GSEG1
        LML ZP,#>INTSEG
        INC M+
        NEXT1
        LOOSE
GSEG1:  CALL GETSEG
        NEXT1
        LOOSE
S_RSEG: POPW TL,TH              ;   and let it go
        LDA TL
        AND #31
        STA SNO
        CALL INTABLE
        LML ZP,#>INTSEG
        DEC M+
        JNZ RSEG1
        CALL WHERE
        LDA NSL
        ADD #2
        STA SPL
        LDA NSH
        ADC #0
        STA SPH
RSEG1:  NEXT1
        LOOSE
S_HLT:  LDA #14
        JMP ERR

; ---- EXIT: leave procedure T of segment K. The running procedure goes on at its own end, and so will each caller up to that
;      one: only where they go on is changed
        LOOSE
S_EXIT: POPW K1,K2              ; the procedure
        POPW K3,K0              ;   and its segment
        LDA GL                  ; the system's own frame is the end of the row
        SUB #10
        STA XL
        LDA GH
        SBB #0
        STA XH
        CALL XLINK
        LDA XL
        STA FL
        LDA XH
        STA FH
        LDA JTL
        STA TL
        LDA JTH
        STA TH
        CALL ENDOF
        LDA TL                  ; the next instruction, but IPL is on the byte before it
        STA IPL
        LDA TH
        STA IPH
        LDA SGL
        STA NSL
        LDA SGH
        STA NSH
        LDA ML
        SUB #10
        STA YL
        LDA MH
        SBB #0
        STA YH
        CALL THATONE
        JZ  EXIT9
EXIT1:  LDA YL                  ; Y goes up the frames
        XOR FL
        JNZ EXIT2
        LDA YH
        XOR FH
        JNZ EXIT2
        LDA #3                  ; it was never called
        JMP ERR
        LOOSE
EXIT2:  LDA YL
        ADD #4
        STA XL
        LDA YH
        ADC #0
        STA XH
        CALL TWORD              ; the caller's table,
        CALL ENDOF
        LDA TL
        STA RR
        LDA TH
        STA RH
        CALL TWORD              ;   its segment,
        LDA TL
        STA NSL
        LDA TH
        STA NSH
        LDA RR
        STA TL
        LDA RH
        STA TH
        STOW                    ;   and where it goes on
        LDA YL
        ADD #2
        STA XL
        LDA YH
        ADC #0
        STA XH
        CALL TWORD
        LDA TL
        STA YL
        LDA TH
        STA YH
        CALL THATONE
        JNZ EXIT1
EXIT9:  NEXT1
; ---- T = the last byte before the end part of the procedure whose table is T. VV = its number
        LOOSE
ENDOF:  LDA XL
        STA NJL
        LDA XH
        STA NJH
        LDA TL
        STA XL
        LDA TH
        STA XH
        LDA XL+
        LMPA
        STA CL
        LDA XL
        SUB #4
        STA XL
        JNC ENDOF1
        DEC XH
ENDOF1: CALL SELF
        LDA XL
        SUB #1
        STA TL
        LDA XH
        SBB #0
        STA TH
        LDA NJL
        STA XL
        LDA NJH
        STA XH
        RET ENDOF
; ---- A = 0: procedure CL of segment NS is the one that is looked for
        LOOSE
THATONE:
        LDA NSL
        LDM NSH
        LMPA
        XOR K3
        JNZ THATONE1
        LDA CL
        XOR K1
THATONE1:
        RET THATONE

; ---- IDSEARCH, which the compiler uses to read a word of a program. The top of the stack is the text, and under it is
;      the address of where in the text the word starts. After that number come the word's symbol, its operator, and its
;      8 letters. (The symbols' numbers are the compiler's own.)
        LOOSE
S_IDS:  POPW YL,YH              ; the text
        POPW RR,RH
        LDA RR
        STA XL
        LDA RH
        STA XH
        CALL TWORD
        LDA YL
        ADD TL
        STA XL
        LDA YH
        ADC TH
        STA XH
        LML #<WNAME,#>WNAME
        TEXT "        "
        STC ZP,#<WNAME
        LDA XL+
        LMPA
        JMP IDS2                ; the first letter
        LOOSE
IDS1:   INC XL
        JNZ IDS1A
        INC XH
IDS1A:  LDA XL+
        LMPA
        CALL UPPER
        STA UU
        XOR #'_'
        JZ  IDS1                ; that does not count
        LDA UU                  ; a letter or a digit?
        SUB #'0'
        JC  IDS4
        SUB #10
        JC  IDS3
        SUB #7
        JC  IDS4
        SUB #26
        JNC IDS4
IDS3:   LDA ZP
        XOR #<WNAME+8
        JZ  IDS1                ; (8 are enough)
        LDA UU
        LML ZP,#>WNAME
        STA M+
        INC ZP
        JMP IDS1
        LOOSE
IDS2:   CALL UPPER
        STA UU
        JMP IDS3
        LOOSE
IDS4:   LDA XL                  ; where its last letter is
        SUB #1
        STA TL
        LDA XH
        SBB #0
        STA TH
        LDA TL
        SUB YL
        STA TL
        LDA TH
        SBB YH
        STA TH
        LDA RR
        STA XL
        LDA RH
        STA XH
        STOW
        INC XL
        JNZ IDS5
        INC XH
IDS5:   LML #<WNAME,#>WNAME     ; is it a word of the language? CL walks the words with that first letter
        LDA M+
        ADD #<WINDEX-65         ; (65 is A)
        LML A,#>WINDEX
        LDA M+
        STA CL
IDS6:   LML CL,#>WORDS
        LDA M+
        JZ  IDSNO               ; there are no more
        STC ZP,#<WNAME+1
IDS7:   LML CL,#>WORDS          ; its letters. The last one has its top bit on
        LDA M+
        STA UU
        AND #$7F
        LML ZP,#>WNAME
        XOR M+
        JNZ IDS9
        INC ZP
        LDA UU
        JN  IDS8
        INC CL
        JMP IDS7
        LOOSE
IDS8:   LDA ZP                  ; and there the name has to end too
        XOR #<WNAME+8
        JZ  IDSYES
        LML ZP,#>WNAME
        LDA M+
        XOR #' '
        JZ  IDSYES
IDS9:   LML CL,#>WORDS          ; no: on to the next
        LDA M+
        JN  IDS10
        INC CL
        JMP IDS9
        LOOSE
IDS10:  INC CL
        LML CL,#>WORDS
        LDA M+
        JNN IDS11
        INC CL
IDS11:  INC CL
        JMP IDS6
        LOOSE
IDSYES: INC CL                  ; its symbol. If that has its top bit on, its operator comes next. If not, it has none: 15
        LML CL,#>WORDS
        LDA M+
        STA UU
        AND #$7F
        STA TL
        STC TH,#0
        STOW
        INC XL
        JNZ IDSYES1
        INC XH
IDSYES1:
        STC TL,#15
        LDA UU
        JNN IDSYES2
        INC CL
        LML CL,#>WORDS
        LDA M+
        STA TL
IDSYES2:
        JMP STORET
        LOOSE
IDSNO:  STC TL,#0               ; a name of the program's own
        STC TH,#0
        STOW
        LDA XL
        ADD #3
        STA YL
        LDA XH
        ADC #0
        STA YH
        STC XL,#<WNAME,#>WNAME
        STC CL,#8
        STC CH,#0
        CALL COPY
        NEXT1
; ---- A capital letter for a small one
        LOOSE
UPPER:  AND #$7F
        STA UU
        SUB #$60
        JC  UPPER1
        ADD #$40
        STA UU
UPPER1: LDA UU
        RET UPPER

; ---- TREESEARCH, which finds a name in one of the compiler's trees. The top is the name's address, then where the
;      answer goes, then the tree. A node is 8 letters, the way to greater names, and the way to lesser ones
        LOOSE
S_TRS:  POPW XL,XH
        STC ZP,#TK
        STC CL,#8
TRS1:   LDA XL+
        LMPA
        STA (ZP)
        INC XL
        JNZ TRS2
        INC XH
TRS2:   INC ZP
        DEC CL
        JNZ TRS1
        POPW YL,YH
        POPW XL,XH
TRS3:   LDA XL
        STA RR
        LDA XH
        STA RH
        STC ZP,#TK
TRS4:   LDA XL+
        LMPA
        STA UU
        LML ZP
        LDA M+
        SUB UU
        JNZ TRS6
        INC XL
        JNZ TRS5
        INC XH
TRS5:   INC ZP
        XOR #TK+8
        JNZ TRS4
        STC TL,#0               ; found
        STI #0
        JMP TRS9
        LOOSE
TRS6:   LDA #8
        JNC TRS7
        LDA #10
TRS7:   STA CL
        ADD RR
        STA XL
        LDA RH
        ADC #0
        STA XH
        CALL TWORD
        LDA TL
        STA XL
        LDA TH
        STA XH
        OR  TL
        JNZ TRS3
        LDA CL                  ; there is no such way: 1 for greater, and -1 for less
        STC TL,#1
        STI #0
        XOR #8
        JZ  TRS9
        STC TL,#$FF
        STI #$FF
TRS9:   PUSHW TL,TH
        LDA RR
        STA TL
        LDA RH
        STA TH
        LDA YL
        STA XL
        LDA YH
        STA XH
        STOW
        NEXT1

; ============================================================
;  Real numbers. A real is IEEE 754's 32 bits: a sign, 8 bits of exponent, and 23 of the number, whose first bit is always 1
;  and so is not kept. An exponent of 0 is the number 0. In the window its bytes are 2, 3, 0, 1: the high word first.
;  To be worked with, a number is taken apart: M1 M2 M3 are its 24 bits with the 1, M0 is eight bits
;  more below them, AE is its exponent and bit 7 of AS its sign. N and BE and BS are the same for a second number
; ============================================================

; ---- M = the real on top of the stack, and off it comes
        LOOSE
RPOP:   POP EP
        STA M2
        POP EP
        STA M1
        POP EP
        STA AS
        ADD A
        STA AE
        POP EP
        STA M3
        ADD A                   ; the exponent's last bit is the top one here
        LDA AE
        ADC #0
        STA AE
        JZ  RPOP1
        LDA M3
        OR  #$80
        JMP RPOP2
        LOOSE
RPOP1:  STA M1                  ; (A is 0)
        STA M2
RPOP2:  STA M3
        STC M0,#0
        STC AEH,#0
        RET RPOP
; ---- M and N change places
        MACRO SWAP
        LDA \1
        STA WW
        LDA \2
        STA \1
        LDA WW
        STA \2
        ENDM
        LOOSE
RSWAP:  SWAP M1,N1
        SWAP M2,N2
        SWAP M3,N3
        SWAP AE,BE
        SWAP AS,BS
        RET RSWAP
; ---- The two reals on the stack: N = the top one, and M = the other
        LOOSE
RTWO:   CALL RPOP
        CALL RSWAP
        CALL RPOP
        RET RTWO
; ---- M goes on the stack. First it is moved up until its top bit is on, and then rounded to 24 bits: to the nearest,
;      and to the even one of two that are as near
        LOOSE
RPUSH:  LDA M3
        OR  M2
        OR  M1
        OR  M0
        JZ  RZERO
RPUSH1: LDA M3
        JN  RPUSH4
        JNZ RPUSH3
        LDA M2                  ; eight bits at once
        STA M3
        LDA M1
        STA M2
        LDA M0
        STA M1
        STC M0,#0
        LDA AE
        SUB #8
        JMP RPUSH2
        LOOSE
RPUSH3: LDA M0
        ADDS M0
        LDA M1
        ADCS M1
        LDA M2
        ADCS M2
        LDA M3
        ADCS M3
        LDA AE
        SUB #1
RPUSH2: STA AE
        JNC RPUSH1
        DEC AEH
        JMP RPUSH1
        LOOSE
RPUSH4: LDA M1
        AND #1
        OR  M0
        ADD #$7F
        JNC RPUSH5
        INC M1
        JNZ RPUSH5
        INC M2
        JNZ RPUSH5
        INC M3
        JNZ RPUSH5
        STC M3,#$80
        INC AE
        JNZ RPUSH5
        INC AEH
RPUSH5: LDA AEH
        JN  RZERO               ; too small: 0
        JNZ RBIG
        LDA AE
        JZ  RZERO
        XOR #$FF
        JZ  RBIG
RPUSH6: LDA M3
        ADD A
        STA VV
        LDA AE
        SHR A                   ; its last bit goes into the carry,
        AND #$7F
        STA WW
        LDA VV
        SHR A                   ;   and from there to the top of the byte below
        PUSHA
        LDA AS
        AND #$80
        OR  WW
        PUSHA
        LDA M1
        PUSHA
        LDA M2
        PUSHA
        RET RPUSH
        LOOSE
RZERO:
        LDA #0
        STA M1
        STA M2
        STA M3
        STA AE
        STA AS
        JMP RPUSH6
        LOOSE
RBIG:   LDA #12
        JMP ERR
        LOOSE
RDONE:  CALL RPUSH
        LDA EP
        ROOM
        NEXT1

; ---- M = M + N
        LOOSE
RSUM:   LDA BE
        JZ  RSUM9
        LDA AE
        SUB BE
        JNC RSUM1
        CALL RSWAP              ; M is to be the one with the greater exponent
        LDA AE
        SUB BE
RSUM1:  STA VV                  ; N has to go down so many bits. What falls out of N0 leaves its last bit on, so that
        STC N0,#0               ;   it is known that there was something
        LDA BE
        JZ  RSUM9
RSUM2:  LDA VV
        SUB #8
        JC  RSUM3
        STA VV
        LDA N0
        JZ  RSUM2A
        LDA #1
RSUM2A: OR  N1
        STA N0
        LDA N2
        STA N1
        LDA N3
        STA N2
        STC N3,#0
        JMP RSUM2
        LOOSE
RSUM3:  LDA VV
        JZ  RSUM5
        DEC VV
        LDA #0
        ADD A
        LDA N3
        SHR A
        STA N3
        LDA N2
        SHR A
        STA N2
        LDA N1
        SHR A
        STA N1
        LDA N0
        SHR A
        JNC RSUM4
        OR  #1
RSUM4:  STA N0
        JMP RSUM3
        LOOSE
RSUM5:  LDA AS
        XOR BS
        JN  RSUM6
        LDA N0                  ; the same sign: add
        STA M0
        LDA N1
        ADDS M1
        LDA N2
        ADCS M2
        LDA N3
        ADCS M3
        JNC RSUM9
        INC AE
        CALL RHALF
RSUM9:  RET RSUM
        LOOSE
RSUM6:  LDA #0                  ; not the same: subtract
        SUB N0
        STA M0
        LDA M1
        SBB N1
        STA M1
        LDA M2
        SBB N2
        STA M2
        LDA M3
        SBB N3
        STA M3
        JNC RSUM9
        LDA #0                  ; N was the greater one. (Then N0 is 0, and M0 too)
        SUB M1
        STA M1
        LDA #0
        SBB M2
        STA M2
        LDA #0
        SBB M3
        STA M3
        LDA AS
        XOR #$80
        STA AS
        JMP RSUM9
; ---- M = M / 2, with the carry as its top bit
        LOOSE
RHALF:  LDA M3
        SHR A
        STA M3
        LDA M2
        SHR A
        STA M2
        LDA M1
        SHR A
        STA M1
        LDA M0
        SHR A
        JNC RHALF1
        OR  #1
RHALF1: STA M0
        RET RHALF

        PLACE 131               ; ADR
        CALL RTWO
        CALL RSUM
        JMP RDONE
        PLACE 150               ; SBR
        CALL RTWO
        LDA BS
        XOR #$80
        STA BS
        JMP SBR1
        LOOSE
SBR1:   CALL RSUM
        JMP RDONE
        LOOSE
CMPREAL:                        ; comparing: subtract, and look at the sign
        CALL RTWO
        LDA BS
        XOR #$80
        STA BS
        CALL RSUM
        LDA M0
        OR  M1
        OR  M2
        OR  M3
        JZ  CMPB9
        LDA AS
        JN  CMPB8
        LDA #4
        JMP ANSWER
        PLACE 129               ; ABR
        CALL RPOP
        STC AS,#0
        JMP RDONE
        PLACE 146               ; NGR
        CALL RPOP
        LDA AS
        XOR #$80
        STA AS
        JMP RDONE
        PLACE 153               ; SQR: the same number twice
        CALL RPOP
        CALL RSWAP
        LDA #4
        ADDS EP
        JMP SQR1
        LOOSE
SQR1:   CALL RPOP
        JMP MPR1
        PLACE 144               ; MPR
        CALL RTWO
        JMP MPR1
; ---- Multiply. M is put aside, and its bits are taken from the last one up: for a 1, N is added to M. Each time M goes
;      down by one bit, so that at the end it holds the top 24 of the product's 48, and what fell out is in M0
        LOOSE
MPR1:   LDA M1
        STA K1
        LDA M2
        STA K2
        LDA M3
        STA K3
        STC M1,#0
        STI #0
        STI #0
        LDA AS
        XOR BS
        STA AS
        LDA AE
        ADD BE
        STA AE
        LDA #0
        ADC #0
        STA AEH
        LDA AE
        SUB #126
        STA AE
        JNC MPR2
        DEC AEH
MPR2:   STC ZP,#K1
MPR3:   LML ZP
        LDA M+
        STA VV
        STC RR,#8
MPR4:   LDA VV
        SHR A
        STA VV
        JNC MPR5
        LDA N1
        ADDS M1
        LDA N2
        ADCS M2
        LDA N3
        ADCS M3
MPR5:   CALL RHALF
        DEC RR
        JNZ MPR4
        INC ZP
        XOR #K1+3
        JNZ MPR3
        JMP RDONE
        PLACE 135               ; DVR
        CALL RTWO
        JMP DVR1
; ---- Divide, as on paper: does N go into what is left of M? 32 times. The answer's bytes are K3, K2, K1, K0
        LOOSE
DVR1:   LDA BE
        JZ  RBIG
        LDA AS
        XOR BS
        STA AS
        LDA AE
        SUB BE
        STA AE
        LDA #0
        SBB #0
        STA AEH
        LDA AE
        ADD #127
        STA AE
        JNC DVR2
        INC AEH
DVR2:   STC ZP,#4
        STC WW,#0               ; (1: M has a bit more than fits)
DVR3:   STC RR,#8
DVR4:   LDA M1
        SUB N1
        STA K1
        LDA M2
        SBB N2
        STA K2
        LDA M3
        SBB N3
        STA K3
        JNC DVR5
        LDA WW
        JZ  DVR6                ; it does not go
DVR5:   LDA K1
        STA M1
        LDA K2
        STA M2
        LDA K3
        STA M3
        LDA #$FF
        ADD A                   ; (the carry on: a 1 for the answer)
        JMP DVR7
        LOOSE
DVR6:   LDA #0
        ADD A
DVR7:   LDA M0
        ADCS M0
        LDA M1
        ADDS M1
        LDA M2
        ADCS M2
        LDA M3
        ADCS M3
        LDA #0
        ADC #0
        STA WW
        DEC RR
        JNZ DVR4
        LDA #ANS-1
        ADD ZP
        STA VV
        LDA M0
        STA (VV)
        LDA ZP
        SUB #1
        STA ZP
        JNZ DVR3
        LDA M1                  ; is anything left over?
        OR  M2
        OR  M3
        OR  WW
        JZ  DVR8
        LDA #1
DVR8:   OR  ANS
        STA M0
        LDA ANS+1
        STA M1
        LDA ANS+2
        STA M2
        LDA ANS+3
        STA M3
        JMP RDONE

; ---- Whole numbers and reals
        PLACE 138               ; FLT: the top word becomes a real
        CALL FLOAT
        LDA EP
        ROOM
        NEXT1
        PLACE 137               ; FLO: the one under a real does
        POP EP
        STA K1
        POP EP
        STA K2
        POP EP
        STA K3
        POP EP
        STA K0
        JMP FLO1
        LOOSE
FLO1:   CALL FLOAT
        PUSHW K0,K3
        PUSHW K2,K1
        ROOM
        NEXT1
        LOOSE
FLOAT:  POPW M2,M3
        LDA M3
        STA AS
        JNN FLOAT1
        LDA #0
        SUB M2
        STA M2
        LDA #0
        SBB M3
        STA M3
FLOAT1: STC M0,#0
        STI #0
        STC AE,#127+15
        STI #0
        CALL RPUSH
        RET FLOAT
        LOOSE
S_TNC:  STC CTL,#0              ; TRUNC
        JMP RND1
        LOOSE
S_RND:  STC CTL,#1              ; ROUND: a half goes away from 0
RND1:   CALL RPOP
        LDA #127+15
        SUB AE
        JCZ RND8                ; 32,768 or more
        SUB #17
        JNC RND7                ; less than a half
        ADD #17
        STA VV
        STC WW,#0
        LDA M2
        STA TL
RND2:   LDA #0                  ; T is the top 16 bits of the number, and goes down by VV bits
        ADD A
        LDA M3
        SHR A
        STA M3
        LDA TL
        SHR A
        STA TL
        LDA #0
        ADC #0
        STA WW                  ; the last bit that fell out
        DEC VV
        JNZ RND2
        LDA M3
        STA TH
        LDA WW
        AND CTL
        JZ  RND4
        INC TL
        JNZ RND4
        INC TH
        JN  RND8
RND4:   LDA AS
        JNN PUSHT
        JMP NEGT
        LOOSE
RND7:   LDA #0
        JMP PUSHN
        LOOSE
RND8:   LDA #5
        JMP ERR
        LOOSE
S_POT:  LDA EP                  ; PWROFTEN: from 0 to 38
        SUB #2
        LML A
        LDA M+
        SUB #39
        JNC RANGE
        LDA M+
        JNZ RANGE
        STC XL,#<F_POT,#>F_POT
        JMP FUNGO

; ---- The functions that are p-code. The machine runs them itself: this puts the program counter on them, and the variables
;      on FUNML. Their codes 157 and 167 mean "back to the program" and "jump back". Their place in CSPT has its top bit on
        LOOSE
FUN:    AND #$7F
        STA XH
        INC ZP
        LML ZP,#>CSPT
        LDA M+
        STA XL
FUNGO:  LDA IPL
        STA FIPL
        LDA IPH
        STA FIPH
        LDA ML
        STA FML
        LDA MH
        STA FMH
        STC FUNON,#1
        STC ML,#<FUNML
        STC MH,#>FUNML
        LDA XH
        STA IPH
        LDA XL
        STA IPL
        JMP GO
        LOOSE
FUNEND: STC FUNON,#0
        LDA FIPL
        STA IPL
        LDA FIPH
        STA IPH
        LDA FML
        STA ML
        LDA FMH
        STA MH
        RET FUNEND

; ============================================================
;  Units: the console is 1, and 2 is the console without what is typed being shown. 4, 5 and 9 to 12 are the card's volumes
; ============================================================

; ---- A = 0 if the unit is there. If not, how that is told: 9, "volume not on line", for a printer and its like,
;      and 2, "bad unit number". SDV = the card's volume, 0 to 5
        LOOSE
THERE:  LDA UNIT
        SUB #9
        JNC THERE4
        ADD #5                  ; (UNIT - 4)
        JN  THERE1
        STA SDV
        SUB #2
        JNC THERE9
        JMP THERE0
        LOOSE
THERE1: LDA UNIT
        JZ  THERE2
        XOR #3
        JZ  THERE9
THERE0: LDA #0
        RET THERE
        LOOSE
THERE4: SUB #4
        JNC THERE2
        ADD #6
        STA SDV
        JMP THERE0
        LOOSE
THERE2: LDA #2
        RET THERE
        LOOSE
THERE9: LDA #9
        RET THERE
; ---- The unit's number, off the stack. One above 255 becomes 0, which is none
        LOOSE
POPU:   POPW UNIT,VV
        LDA VV
        JZ  POPU1
        STC UNIT,#0
POPU1:  RET POPU
        LOOSE
POPX:   POPW TL,TH              ; X = an address, and so many bytes on
        POPW XL,XH
        LDA TL
        ADDS XL
        LDA TH
        ADCS XH
        RET POPX

        LOOSE
S_UWR:  STC IOW,#7
        JMP UIO
        LOOSE
S_URD:  STC IOW,#0
UIO:    POPW CTL,VV
        POPW BLKL,BLKH
        POPW LENL,LENH
        CALL POPX
        CALL POPU
        CALL THERE
        JNZ UIO1
        LDA UNIT
        SUB #3
        JC  CONSOLE
        CALL DISK
UIO1:   CALL RESULT
        NEXT1
        LOOSE
S_UST:  POPW TL,TH              ; UNITSTATUS: how many keys wait
        CALL POPX
        CALL POPU
        CALL THERE
        CALL RESULT
        STC TL,#0
        STC TH,#0
        LDA UNIT
        SUB #1
        SUB #2
        JNC UST1
        CALL POLL
        LDA QIN
        SUB QOUT
        AND #31
        STA TL
UST1:   JMP STORET
        LOOSE
S_UBS:  LDA #-2                 ; UNITBUSY: never
        ADDS EP
        JMP FALSE
        LOOSE
S_UWT:  LDA #-2                 ; UNITWAIT: nothing to wait for
        ADDS EP
        NEXT1
        LOOSE
S_UCL:  CALL POPU               ; UNITCLEAR
        CALL THERE
        CALL RESULT
        STC ODLE,#0
        STC OFLUSH,#0
        NEXT1

; ---- The console. X = where the bytes are, LEN = how many
        LOOSE
CONSOLE:
        LDA IOW
        JZ  CONIN
CONS1:  LDA LENL
        OR  LENH
        JZ  CONS3
        LDA XL+
        LMPA
        CALL CONOUT
        CALL ONX
        JMP CONS1
        LOOSE
CONS3:  LDA #0
        JMP UIO1
; ---- One byte on: X is one more, and LEN one less
        LOOSE
ONX:    INC XL
        JNZ ONX1
        INC XH
ONX1:   LDA LENL
        JNZ ONX2
        DEC LENH
ONX2:   DEC LENL
        RET ONX
        LOOSE
CONIN:  STC OFLUSH,#0
        LDA CTL                 ; bit 2: take every byte as it is
        AND #4
        STA RH
        STC CTL,#0
CONIN1: LDA LENL
        OR  LENH
        JZ  CONS3
CONIN2: CALL STLOW              ; (the line "how this works", if this is the very first key)
        CALL POLL
        LDA QIN
        XOR QOUT
        JZ  CONIN2
        LDA QOUT
        ADD #<QUEUE
        LML A,#>QUEUE
        LDA M+
        STA VV
        LDA QOUT
        ADD #1
        AND #31
        STA QOUT
        LDA RH
        JNZ CONIN3
        LML #KEOF,#>SYSCOM
        LDA M+
        XOR VV
        JZ  CONIN5
CONIN3: LDA VV
        POKE XL,XH
        LDA UNIT
        XOR #1
        JNZ CONIN4
        LDA VV
        CALL CONOUT
CONIN4: CALL ONX
        JMP CONIN1
        LOOSE
CONIN5: LDA UNIT                ; the end of the text. Unit 2 gives the key itself, and unit 1 fills up with 0
        XOR #1
        JNZ CONIN7
CONIN6: LDA #0
        POKE XL,XH
        CALL ONX
        LDA LENL
        OR  LENH
        JNZ CONIN6
        JMP CONS3
        LOOSE
CONIN7: LDA VV
        POKE XL,XH
        JMP CONS3

; ---- A character to the terminal. The system's settings are for one that takes a single byte for each thing that it can do, and
;      this terminal wants ANSI's sequences: so those bytes are turned into them here. After a 16 comes a number of
;      blanks, 32 more than it is. (Text is kept that way on the card.) After a 30 come a column and a line, the same way
        LOOSE
CONOUT: STA OCH
        LDA ODLE
        JNZ CONO5
        LDA OCH
        SUB #32
        JNC CONO1
        LDA OCH
        XOR #13
        JZ  CONO2
        LDA OCH
        XOR #16
        JZ  CONO3
        LDA OCH
        XOR #30
        JZ  CONO4
        LDA OCH
        XOR #12
        JZ  CONOCLR
        LDA OCH
        XOR #11
        JZ  CONOEOS
        LDA OCH
        XOR #25
        JZ  CONOHOM
        LDA OCH
        XOR #28
        JZ  CONORIG
        LDA OCH
        XOR #29
        JZ  CONOEOL
        LDA OCH
        XOR #31
        JZ  CONOUP
CONO1:  LDA OCH
CONO1A: CALL PUTC
        RET CONOUT
        LOOSE
CONO2:  LDA #13
        CALL PUTC
        LDA CTL
        AND #4
        JNZ CONO9
        LDA #10
        JMP CONO1A
        LOOSE
CONO3:  LDA CTL
        AND #4
        JNZ CONO1
        STC ODLE,#1
        RET CONOUT
        LOOSE
CONO4:  STC ODLE,#2
CONO9:  RET CONOUT
        LOOSE
CONO5:  XOR #1
        JZ  CONO6
        XOR #3                  ; (2 XOR 1)
        JZ  CONO7
        STC ODLE,#0             ; the line has come
        CALL ESC
        LDA OCH
        SUB #31
        CALL PUTN
        LDA #';'
        CALL PUTC
        LDA OCOL
        SUB #31
        CALL PUTN
        LDA #'H'
        JMP CONO1A
        LOOSE
CONO6:  STC ODLE,#0             ; so many blanks
        LDA OCH
        SUB #32
        STA OCH
CONO6A: LDA OCH
        JZ  CONO9
        LDA #32
        CALL PUTC
        DEC OCH
        JMP CONO6A
        LOOSE
CONO7:  LDA OCH
        STA OCOL
        STC ODLE,#3
        RET CONOUT
        LOOSE
CONOCLR:
        LDA #'H'
        CALL SEQ
CONOEOS:
        LDA #'J'
        CALL SEQ
        RET CONOUT
        LOOSE
CONOHOM:
        LDA #'H'
        JMP CONOS
        LOOSE
CONORIG:
        LDA #'C'
        JMP CONOS
        LOOSE
CONOEOL:
        LDA #'K'
        JMP CONOS
        LOOSE
CONOUP: LDA #'A'
CONOS:  CALL SEQ
        RET CONOUT
; ---- Escape, [ and A
        LOOSE
SEQ:    STA OCOL
        CALL ESC
        LDA OCOL
        CALL PUTC
        RET SEQ
        LOOSE
ESC:    LDA #27
        CALL PUTC
        LDA #'['
        CALL PUTC
        RET ESC
; ---- A as a number in figures
        LOOSE
PUTN:   STA WW
        STC VV,#'0'
        SUB #100
        JC  PUTN3
PUTN1:  STA WW
        INC VV
        LDA WW
        SUB #100
        JNC PUTN1
        LDA VV
        CALL PUTC
        STC VV,#'0'
        JMP PUTN4
        LOOSE
PUTN3:  LDA WW
        SUB #10
        JC  PUTN6
PUTN4:  LDA WW
        SUB #10
        JC  PUTN5
        STA WW
        INC VV
        JMP PUTN4
        LOOSE
PUTN5:  LDA VV
        CALL PUTC
PUTN6:  LDA WW
        ADD #'0'
        CALL PUTC
        RET PUTN

; ---- Send A. While the line is busy, or stopped by the stop key, keys are looked for
        LOOSE
PUTC:   STA KEY
PUTC1:  CALL POLL
        LDA OSTOP
        JNZ PUTC1
        LDA OFLUSH
        JNZ PUTC3
PUTC2:  LDA LSR
        AND #$20
        JZ  PUTC2
        LDA KEY
        STA RBR
PUTC3:  RET PUTC

; ---- Has a key come? Four of them do something at once: stop holds what is printed, until it is pressed again; flush lets the
;      program run on with nothing printed; break stops the program. Others go in the queue. If that is full they stay
;      in the UART, which tells the terminal to wait: so nothing is lost
        LOOSE
POLL:   LDA QF
        JNZ POLL0
        LDA LSR
        SHR A
        JNC POLL9
POLL0:  LDA QIN
        SUB QOUT
        AND #31
        XOR #31
        OR  OSTOP
        JZ  POLL9               ; full. (If printing is stopped, only a key can start it: then go on)
        CALL KEYIN
        STA UU
        LML #MISC,#>SYSCOM
        LDA M+
        AND #$40
        JNZ POLL1
        LML #KBREAK,#>SYSCOM
        LDA M+
        XOR UU
        JZ  BREAK
POLL1:  LML #KSTOP,#>SYSCOM
        LDA M+
        XOR UU
        JZ  POLL3
        LML #KFLUSH,#>SYSCOM
        LDA M+
        XOR UU
        JZ  POLL4
        LDA QIN
        SUB QOUT
        AND #31
        XOR #31
        JZ  POLL9
        LDA QIN
        ADD #<QUEUE
        STA SDP
        LDA UU
        LML SDP,#>QUEUE
        STA M+
        LDA QIN
        ADD #1
        AND #31
        STA QIN
POLL9:  RET POLL
        LOOSE
POLL3:  LDA OSTOP
        XOR #1
        STA OSTOP
        RET POLL
        LOOSE
POLL4:  LDA OFLUSH
        XOR #1
        STA OFLUSH
        RET POLL
        LOOSE
BREAK:  STC OSTOP,#0
        STC OFLUSH,#0
        LDA #8
        JMP ERR

; ---- A = the key that has come. The arrow keys send escape, [ and a letter: they become what the system's settings say. So
;      after an escape there is a wait of 20 milliseconds, to see whether something follows
        LOOSE
KEYIN:  LDA QF
        JZ  KEYIN1
        STC QF,#0
        LDA QV
        RET KEYIN
        LOOSE
KEYIN1: LDA RBR
        STA UU
        CALL STLOWX             ; (if the line "how this works" stands on the last row, it goes)
        LDA UU
        STFIRST                 ; (only the very first key after power-on or reset is looked at)
        STA UU
        XOR #27
        JZ  KEYIN3
        LDA UU
        XOR #127
        JZ  KEYIN2
        LDA UU
        RET KEYIN
        LOOSE
KEYIN2: LML #KDEL,#>SYSCOM
        LDA M+
        RET KEYIN
        LOOSE
KEYIN3: CALL SOON
        JZ  KEYIN9              ; nothing: it was the escape key
        STA UU
        XOR #'['
        JZ  KEYIN4
        LDA UU
        XOR #'O'
        JZ  KEYIN4
        LDA UU
        STA QV
        STC QF,#1
KEYIN9: LDA #27
        RET KEYIN
        LOOSE
KEYIN4: CALL SOON
        STA UU
        JZ  KEYIN6
        SUB #$40
        JC  KEYIN4              ; a number: the letter comes after it
        SUB #1
        SUB #4
        JNC KEYIN6
        ADD #4
        STA UU                  ; A, B, C, D are up, down, right, left
        SUB #2
        JC  KEYIN5
        XOR #1
        ADD #2
        STA UU
KEYIN5: LDA UU
        ADD #KUP
        LML A,#>SYSCOM
        LDA M+
        RET KEYIN
        LOOSE
KEYIN6: LML #KBAD,#>SYSCOM
        LDA M+
        RET KEYIN
; ---- A = the next character, if it comes soon. 0: none did
        LOOSE
SOON:   STC SDTO,#0,#$D0
SOON1:  LDA LSR
        SHR A
        JC  SOON2
        INC SDTO
        JNZ SOON1
        INC SDTO2
        JNZ SOON1
        RET SOON
        LOOSE
SOON2:  LDA RBR
        RET SOON

; ============================================================
;  The card. Volume v's block b is sector 131,072 + 32,768 v + b
; ============================================================

; ---- LEN bytes to or from X, from block BLK of unit UNIT on. A = how it went: 0 is well
        LOOSE
DISK:   CALL THERE
        JNZ DISK9
        STC R_FAIL,#>DISKBAD,#<DISKBAD
        LDA BLKH
        JN  DISKNEG
        LDA CARDOK
        JNZ DISK1
        CALL SDINIT
        STC CARDOK,#1
DISK1:  LDA SDV
        SHR A
        AND #$7F
        ADD #2
        STA C2
        LDA SDV
        ADD A
        ADD A
        ADD A
        ADD A
        ADD A
        ADD A
        ADD A
        OR  BLKH
        STA C3
        LDA BLKL
        STA C4
DISK2:  LDA LENL
        OR  LENH
        JZ  DISK9
        LDA LENH                ; CN = how many bytes of this sector, below 0. 512 at the most
        SUB #2
        JNC DISK3
        LDA #0
        SUB LENL
        STA CNL
        LDA #0
        SBB LENH
        STA CNH
        STC LENL,#0,#0
        JMP DISK4
        LOOSE
DISK3:  STA LENH
        STC CNL,#0,#$FE
DISK4:  LDA CNL                 ; CE = and how many are left over
        STA CEL
        LDA CNH
        SUB #$FE
        STA CEH
        LDA IOW
        JNZ DISK5
        CALL SDRD
        JMP DISK6
        LOOSE
DISK5:  CALL SDWR
DISK6:  INC C4
        JNZ DISK2
        INC C3
        JNZ DISK2
        INC C2
        JMP DISK2
        LOOSE
DISK9:  RET DISK
        LOOSE
DISKBAD:
        STC CARDOK,#0           ; the card is started anew the next time
        LDA #9
        RET DISK
        LOOSE
DISKNEG:
        LDA #17
        RET DISK

; ---- One byte each way. A = the byte to send. A = the byte that came.
;      CALL SDX/SDRCV sends $FF, which is how a byte is fetched. CALL SDX/SDOFF lets go of the card first, and so
;      gives it eight clocks that it does nothing with. This and what follows is z80.asm's (banks/computers/cpm-z80): see there
        MACRO BITOUT            ; the carry goes to the card
        LDA SDSEL               ; $2F: flow control, select low, clock low, data low.
        SBB #0                  ;   A 1 to send takes one off: data high
        STA MCR                 ; the clock falls, and our bit is on the line
        AND #$FB
        STA MCR                 ; the clock rises: the card takes the bit
        ENDM
        MACRO BITIO
        LDA MSR                 ; bit 7 is the card's line, upside down,
        ADD A                   ;   and now it is in the carry
        LDA SDS
        ADCS SDS                ; in at the bottom, and the top bit out to the carry
        BITOUT
        ENDM
        MACRO BIT8              ; the eighth bit of the card's. A = the byte
        LDA MSR
        ADD A
        LDA SDS
        ADC A
        XOR #$FF                ; (its line is upside down)
        ENDM
        LOOSE
SDOFF:  STC SDSEL,#$27
SDRCV:  LDA #$FF
SDX:    STA SDS
        ADDS SDS                ; twice the byte: its top bit is in the carry
        BITOUT
        BITIO
        BITIO
        BITIO
        BITIO
        BITIO
        BITIO
        BITIO
        BIT8
        RET SDX

; ---- Send a command. A = its first byte, and C1 to C5 are the rest. A = the card's answer XOR $FF, or 0 if none came.
;      CALL SDCMD/SDWAIT only waits: for the first byte that is not $FF. SDWAIT0, with SDIDLE set, for the first that is
;      not SDIDLE. A wait has an end, after half a second: so nothing here can hang
        LOOSE
SDCMD:  STA C0
        LDA SDPN
        STA SDP
SDCMD0: CALL SDX/SDRCV
        INC SDP
        XOR #C0
        JNZ SDCMD0
        STC SDSEL,#$2F          ; the card is taken hold of
SDCMD1: LML SDP                 ; (MAR = the cell SDP points at)
        LDA M+
        CALL SDX
        INC SDP
        XOR #C0+6
        JNZ SDCMD1
SDWAIT: STC SDIDLE,#$FF
SDWAIT0:
        STC SDTO2,#$B0          ; (up to 0, and 256 bytes for each)
SDW1:   CALL SDX/SDRCV
        XOR SDIDLE
        JNZ SDW2
        INC SDTO
        JNZ SDW1
        INC SDTO2
        JNZ SDW1
SDW2:   RET SDCMD

; ---- Start the card: sd.asm's four steps
        LOOSE
SDINIT: STC SDSEL,#$27          ; the card is let go
        STC SDPN,#C0-80         ; (80 before C0)
        LDM C1                  ; 1. Command 0, "go idle". Its checksum is looked at
        STI #0
        STI #0
        STI #0
        STI #0
        STI #$95
        LDA #$40
        CALL SDCMD
        XOR #$FE
        JNZ SDERR               ; the answer must be 1, "idle". No answer is no card
        LDM C3                  ; 2. Command 8: "3.3 volts"
        STI #1
        STI #0
        STI #$D5
        LDA #$48
        CALL SDCMD
        STC C1,#$40             ; 3. Command 55 and then 41, "start, and I can count in sectors",
        STC C3,#0               ;    until the answer is 0: ready. A card may take a second
        STC SDN,#0
SDINIT1:
        INC SDN
        JZ  SDERR
        LDA #$77
        CALL SDCMD
        LDA #$69
        CALL SDCMD
        JZ  SDERR               ; (no answer at all: the card has gone)
        XOR #$FF
        JNZ SDINIT1
        STC C1,#0
        LDA #$7A                ; 4. Command 58: what kind of card? Bit 6 of the next byte says
        CALL SDCMD              ;    that it counts in sectors: SDHC or SDXC
        CALL SDX/SDRCV
        AND #$40
        JZ  SDERR
        STC SDPN,#C0-4
        RET SDINIT

; ---- Read sector C2 C3 C4: CN bytes to X, and what is left over goes nowhere.
;      Here a byte from the card is written out, eight bits in a row, with nothing to send: 20 steps a bit
        MACRO CLOCK
        LDA #$2E                ; the clock falls,
        STA MCR
        LDA #$2A                ;   and rises
        STA MCR
        ENDM
        MACRO BITIN
        LDA MSR
        ADD A
        LDA SDS
        ADCS SDS
        CLOCK
        ENDM
        LOOSE
SDRD:   LDA #$51                ; command 17
        CALL SDCMD
        XOR #$FF
        JNZ SDERR               ; its answer must be 0
        CALL SDCMD/SDWAIT       ; the card says $FE when it has found the sector
        XOR #$01
        JNZ SDERR
SDRD1:  LDA XH
        LML XL,#>SCR
        STA M+
        CLOCK
        BITIN
        BITIN
        BITIN
        BITIN
        BITIN
        BITIN
        BITIN
        BIT8
        LML XL,#>SCR
        LMH M+
        STA M+
        INC XL
        JNZ SDRD2
        INC XH
SDRD2:  INC CNL
        JNZ SDRD1
        INC CNH
        JNZ SDRD1
SDRD3:  LDA CEL
        OR  CEH
        JZ  SDRD4
        CALL SDX/SDRCV
        CALL LESSCE
        JMP SDRD3
        LOOSE
SDRD4:  CALL SDX/SDRCV          ; two bytes of checksum, which nothing looks at
        CALL SDX/SDRCV
        CALL SDX/SDOFF
        RET SDRD
        LOOSE
LESSCE: LDA CEL
        JNZ LESSCE1
        DEC CEH
LESSCE1:
        DEC CEL
        RET LESSCE

; ---- Write sector C2 C3 C4: CN bytes from X, and 0 for the rest
        LOOSE
SDWR:   LDA #$58                ; command 24
        CALL SDCMD
        XOR #$FF
        JNZ SDERR
        CALL SDX/SDRCV          ; a byte's gap, and then $FE says that the sector follows
        LDA #$FE
        CALL SDX
SDWR1:  LDA XL+
        LMPA
        CALL SDX
        INC XL
        JNZ SDWR2
        INC XH
SDWR2:  INC CNL
        JNZ SDWR1
        INC CNH
        JNZ SDWR1
SDWR3:  LDA CEL
        OR  CEH
        JZ  SDWR4
        LDA #0
        CALL SDX
        CALL LESSCE
        JMP SDWR3
        LOOSE
SDWR4:  CALL SDX/SDRCV          ; two bytes for a checksum
        CALL SDX/SDRCV
        CALL SDCMD/SDWAIT       ; the card says whether it took the sector. Of its byte,
        AND #$1F                ;   00101 is yes. (It comes here XOR $FF)
        XOR #$1A
        JNZ SDERR
        STC SDIDLE,#0           ; then it holds its line low until the sector is in its flash
        CALL SDCMD/SDWAIT0
        JZ  SDERR
        CALL SDX/SDOFF
        RET SDWR
        LOOSE
SDERR:  CALL SDX/SDOFF
        RET FAIL

; ============================================================
;  Starting
; ============================================================
DIR     = $F000                 ; where the directory is read to. The system's own code goes over it later
NAME    = $F800
        LOOSE
COLD:   LDA #$83                ; 115,200 baud, 8 bits, no parity
        STA LCR
        STA FCR                 ; FIFOs on, and flow control at 8 characters
        LDA #4                  ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        LDA #3
        STA LCR                 ; (and now it is not 0: see code 0)
        LDA #$22                ; flow control on: with 8 characters waiting, the UART tells
        STA MCR                 ;   the terminal to stop
        STC EP,#$18             ; the line "how this works" is to be shown: SDFLD, but all cells will be 0 first
COLD0:
        INCLUDE ../../shared/clean.asm  ; a clean screen
        STC ZP,#$10             ; the cells are 0, but for the registers, of which one is EP
COLD1:  LML ZP
        STI #0
        INC ZP
        XOR #$F0
        JNZ COLD1
        LDA EP
        STA SDFLD
        STC XL,#0               ;   and so is all of RAM: a program that forgets to set a variable then does the same each time
        STC XH,#0
COLD2:  LDA #0
        POKE XL,XH
        INC XL
        JNZ COLD2
        INC XH
        XOR #>TOP
        JNZ COLD2
        AT  BITS
        BYTES 1,2,4,8,16,32,64,128
        LML #MISC,#>SYSCOM            ; no break key until the system runs
        STI #$40
        AT  WINDEX
        BYTES 0,10,16,26,39,55,78,218,83,218,218,105,111
        BYTES 116,120,126,218,148,161,180,191,205,209,218,218,218
        AT  WORDS
; AND ARRAY
        BYTES 78,196,167,2,82,82,65,217,44,0
; BEGIN
        BYTES 69,71,73,206,19,0
; CASE CONST
        BYTES 65,83,197,21,79,78,83,212,28,0
; DIV DO DOWNTO
        BYTES 73,214,167,3,207,6,79,87,78,84,207,8,0
; ELSE END EXTERNAL
        BYTES 76,83,197,13,78,196,9,88,84,69,82,78,65,204,53,0
; FILE FOR FORWARD FUNCTION
        BYTES 73,76,197,46,79,210,24,79,82,87,65,82,196,34,85,78,67,84,73,79,206,32,0
; GOTO
        BYTES 79,84,207,26,0
; IF IMPLEMEN IN INTERFAC
        BYTES 198,20,77,80,76,69,77,69,206,52,206,169,14,78,84,69,82,70,65,195,51,0
; LABEL
        BYTES 65,66,69,204,27,0
; MOD
        BYTES 79,196,167,4,0
; NOT
        BYTES 79,212,38,0
; OF OR
        BYTES 198,11,210,168,7,0
; PACKED PROCEDUR PROGRAM
        BYTES 65,67,75,69,196,43,82,79,67,69,68,85,210,31,82,79,71,82,65,205,33,0
; RECORD REPEAT
        BYTES 69,67,79,82,196,45,69,80,69,65,212,22,0
; SEGMENT SEPARATE SET
        BYTES 69,71,77,69,78,212,33,69,80,65,82,65,84,197,54,69,212,42,0
; THEN TO TYPE
        BYTES 72,69,206,12,207,7,89,80,197,29,0
; UNIT UNTIL USES
        BYTES 78,73,212,50,78,84,73,204,10,83,69,211,49,0
; VAR
        BYTES 65,210,30,0
; WHILE WITH
        BYTES 72,73,76,197,23,73,84,200,25,0
        AT  CSPT
        BYTES >S_IOC,<S_IOC
        BYTES >S_NEW,<S_NEW
        BYTES >S_MVL,<S_MVL
        BYTES >S_MVR,<S_MVR
        BYTES >S_EXIT,<S_EXIT
        BYTES >S_URD,<S_URD
        BYTES >S_UWR,<S_UWR
        BYTES >S_IDS,<S_IDS
        BYTES >S_TRS,<S_TRS
        BYTES >S_TIM,<S_TIM
        BYTES >S_FLC,<S_FLC
        BYTES >S_SCN,<S_SCN
        BYTES >S_UST,<S_UST
        BYTES >NOTHERE,<NOTHERE
        BYTES >NOTHERE,<NOTHERE
        BYTES >NOTHERE,<NOTHERE
        BYTES >NOTHERE,<NOTHERE
        BYTES >NOTHERE,<NOTHERE
        BYTES >NOTHERE,<NOTHERE
        BYTES >NOTHERE,<NOTHERE
        BYTES >NOTHERE,<NOTHERE
        BYTES >S_GSEG,<S_GSEG
        BYTES >S_RSEG,<S_RSEG
        BYTES >S_TNC,<S_TNC
        BYTES >S_RND,<S_RND
        BYTES >F_SIN+$8000,<F_SIN
        BYTES >F_COS+$8000,<F_COS
        BYTES >F_LOG+$8000,<F_LOG
        BYTES >F_ATAN+$8000,<F_ATAN
        BYTES >F_LN+$8000,<F_LN
        BYTES >F_EXP+$8000,<F_EXP
        BYTES >F_SQRT+$8000,<F_SQRT
        BYTES >S_MARK,<S_MARK
        BYTES >S_RLS,<S_RLS
        BYTES >S_IOR,<S_IOR
        BYTES >S_UBS,<S_UBS
        BYTES >S_POT,<S_POT
        BYTES >S_UWT,<S_UWT
        BYTES >S_UCL,<S_UCL
        BYTES >S_HLT,<S_HLT
        BYTES >S_MEMA,<S_MEMA
        AT  FUNS
F_POT   = HERE
; =5 r1 =V r10 =W        ; PWROFTEN(n): V = 1, W = 10
        BYTES 204,5,199,128,63,199,0,0,204,1,204,2,199,32,65,199,0,0,204,3,204,4
; .5 FJP>pot2 V W MPR =V        ;   n is odd: V = V * W
        BYTES 220,161,9,217,216,219,218,144,204,1,204,2
; .5 #2 DVI =5 .5 #0 NFJ>pot3        ;   n = n DIV 2. Is it 0?
        BYTES 220,2,134,204,5,220,0,212,9
; W SQR =W BACK>pot1        ;   W = W squared, and again
        BYTES 219,218,153,204,3,204,4,167,28
; V END
        BYTES 217,216,157
F_SQRT  = HERE
; =V V ZERO LES FJP>sq1        ; SQRT(V)
        BYTES 204,1,204,2,217,216,0,0,181,2,161,5
; V ZERO DVR        ;   below 0 there is none: this is an error
        BYTES 217,216,0,0,135
; .2 #0 NFJ>sq4        ;   of 0 it is 0
        BYTES 217,0,212,48
; .2 #2 DVI #0x1FC0 ADI =4 #0 =3        ;   W = a first guess: half V's exponent
        BYTES 217,2,134,199,192,31,130,204,4,0,204,3
; #3 =5
        BYTES 3,204,5
; V W DVR W ADR r0.5 MPR =W        ;   three times W = (V / W + W) / 2: Newton's way
        BYTES 217,216,219,218,135,219,218,131,199,0,63,199,0,0,144,204,3,204,4
; .5 #1 SBI =5 .5 #0 NFJ>sq3 BACK>sq2
        BYTES 220,1,149,204,5,220,0,212,2,167,28
; W END
        BYTES 219,218,157
; V END
        BYTES 217,216,157
F_EXP   = HERE
; =V V r88.7228 GTR FJP>ex1        ; EXP(V)
        BYTES 204,1,204,2,217,216,199,177,66,199,19,114,177,2,161,7
; r1e30 SQR        ;   more than a real can be: an error
        BYTES 199,73,113,199,202,242,153
; V r-87.3 LES FJP>ex2 ZERO END        ;   too small to tell from 0
        BYTES 217,216,199,174,194,199,154,153,181,2,161,3,0,0,157
; V r1.44269504 MPR ROUND =5        ;   k = the nearest whole number to V / ln 2
        BYTES 217,216,199,184,63,199,59,170,144,158,24,204,5
; V .5 FLT r0.693359375 MPR SBR        ;   W = V - k * ln 2, with ln 2 in two parts,
        BYTES 217,216,220,138,199,49,63,199,0,128,144,150
; .5 FLT r2.12194440e-4 MPR ADR =W        ;     so that nothing is lost
        BYTES 220,138,199,94,57,199,131,128,144,131,204,3,204,4
; r0.00139555 W MPR r0.00837587 ADR W MPR r0.04166611 ADR W MPR r0.16666407 ADR
        BYTES 199,182,58,199,227,234,219,218,144,199,9,60,199,242,58,131,219,218,144,199,42,61,199,21
        BYTES 170,131,219,218,144,199,42,62,199,252,169,131
; W MPR r0.5 ADR W MPR r1 ADR W MPR r1 ADR
        BYTES 219,218,144,199,0,63,199,0,0,131,219,218,144,199,128,63,199,0,0,131,219,218,144,199
        BYTES 128,63,199,0,0,131
; =1 .5 #128 MPI ADI .1 END        ;   times 2 to the k: k more in its exponent
        BYTES 204,1,220,199,128,0,143,130,216,157
F_LOG   = HERE
; #1 =6 UJP>ln1        ; LOG(V) is LN(V) / LN(10)
        BYTES 1,204,6,185,3
F_LN    = HERE
; #0 =6        ; LN(V)
        BYTES 0,204,6
; =V V ZERO LEQ FJP>ln2 V ZERO DVR        ;   of 0 and below there is none
        BYTES 204,1,204,2,217,216,0,0,180,2,161,5,217,216,0,0,135
; .2 #128 DVI #127 SBI =5        ;   V = 2 to the k, times a number from 1 to 2
        BYTES 217,199,128,0,134,127,149,204,5
; .2 #128 MODI #0x3F80 ADI =2
        BYTES 217,199,128,0,142,199,128,63,130,204,2
; V r1.41421356 GTR FJP>ln3        ;   above the root of 2: half of it, and k one more
        BYTES 217,216,199,181,63,199,243,4,177,2,161,12
; .2 #128 SBI =2 .5 #1 ADI =5
        BYTES 217,199,128,0,149,204,2,220,1,130,204,5
; V r1 SBR V r1 ADR DVR =V V SQR =W        ;   s = (V - 1) / (V + 1), and LN(V) = 2 (s + s^3/3 + s^5/5 ...)
        BYTES 217,216,199,128,63,199,0,0,150,217,216,199,128,63,199,0,0,131,135,204,1,204,2,217
        BYTES 216,153,204,3,204,4
; r0.14935866 W MPR r0.19988771 ADR W MPR r0.33333388 ADR W MPR V V ADR MPR
        BYTES 199,24,62,199,122,241,219,218,144,199,76,62,199,93,175,131,219,218,144,199,170,62,199,189
        BYTES 170,131,219,218,144,217,216,217,216,131,144
; .5 FLT r2.12194440e-4 MPR SBR V V ADR ADR .5 FLT r0.693359375 MPR ADR
        BYTES 220,138,199,94,57,199,131,128,144,150,217,216,217,216,131,131,220,138,199,49,63,199,0,128
        BYTES 144,131
; .6 FJP>ln4 r0.4342944819 MPR
        BYTES 221,161,7,199,222,62,199,217,91,144
; END
        BYTES 157
F_COS   = HERE
; #1 =6 UJP>si1        ; COS(V) is a quarter of a turn on from SIN(V)
        BYTES 1,204,6,185,3
F_SIN   = HERE
; #0 =6        ; SIN(V)
        BYTES 0,204,6
; =V V r0.636619772 MPR ROUND =5        ;   k = the nearest quarter turn,
        BYTES 204,1,204,2,217,216,199,34,63,199,131,249,144,158,24,204,5
; V .5 FLT r1.5703125 MPR SBR .5 FLT r4.83751297e-4 MPR SBR        ;   and V less that, in three parts
        BYTES 217,216,220,138,199,201,63,199,0,0,144,150,220,138,199,253,57,199,0,160,144,150
; .5 FLT r7.54978995e-8 MPR SBR =V
        BYTES 220,138,199,162,51,199,105,33,144,150,204,1,204,2
; .5 .6 ADI =5 V SQR =W .5 FJP>si2
        BYTES 220,221,130,204,5,217,216,153,204,3,204,4,220,161,51
; r2.44384498e-5 W MPR r-1.38873675e-3 ADR W MPR r0.0416666469 ADR W MPR W MPR        ;   an odd quarter: a cosine
        BYTES 199,205,55,199,44,1,219,218,144,199,182,186,199,70,6,131,219,218,144,199,42,61,199,165
        BYTES 170,131,219,218,144,219,218,144
; W r0.5 MPR SBR r1 ADR UJP>si3
        BYTES 219,218,199,0,63,199,0,0,144,150,199,128,63,199,0,0,131,185,35
; r-0.00019517 W MPR r0.00833218 ADR W MPR r-0.16666655 ADR W MPR V MPR V ADR        ;   an even one: a sine
        BYTES 199,76,185,199,140,166,219,218,144,199,8,60,199,178,131,131,219,218,144,199,42,190,199,163
        BYTES 170,131,219,218,144,217,216,144,217,216,131
; .5 #2 LAND #0 NFJ>si4 NGR        ;   the second half of a turn is the first one's negative
        BYTES 220,2,132,0,212,1,146
; END
        BYTES 157
F_ATAN  = HERE
; =V .2 #0 LESI =6 V ABR =V        ; ATAN(V). First without its sign
        BYTES 204,1,204,2,217,0,201,204,6,217,216,129,204,1,204,2
; #0 =7 #0 =8 V r2.41421356 GTR FJP>at1
        BYTES 0,204,7,0,204,8,217,216,199,26,64,199,122,130,177,2,161,25
; r1.57079633 =U r-1 V DVR =V UJP>at2        ;   steep: a quarter turn less that of 1 / V
        BYTES 199,201,63,199,219,15,204,7,204,8,199,128,191,199,0,0,217,216,135,204,1,204,2,185
        BYTES 45
; V r0.414213562 GTR FJP>at2
        BYTES 217,216,199,212,62,199,205,19,177,2,161,33
; r0.785398163 =U V r1 SBR V r1 ADR DVR =V        ;   an eighth of a turn, and what is left
        BYTES 199,73,63,199,219,15,204,7,204,8,217,216,199,128,63,199,0,0,150,217,216,199,128,63
        BYTES 199,0,0,131,135,204,1,204,2
; V SQR =W r0.08060298 W MPR r-0.13879846 ADR W MPR r0.19977926 ADR W MPR r-0.33332955 ADR
        BYTES 217,216,153,204,3,204,4,199,165,61,199,45,19,219,218,144,199,14,190,199,47,33,131,219
        BYTES 218,144,199,76,62,199,239,146,131,219,218,144,199,170,190,199,44,170,131
; W MPR V MPR V ADR U ADR .6 FJP>at3 NGR
        BYTES 219,218,144,217,216,144,217,216,131,223,222,131,221,161,1,146
; END
        BYTES 157
FUNSEND = HERE
COLD3:  LDA SDFLD               ; "how this works" comes first, if the card has the text
        JZ  COLD3A
        STC R_FAIL,#>NOCARD,#<NOCARD
        CALL SDINIT
        STC CARDOK,#1
        CALL STPAGE
COLD3A: STC UNIT,#4             ; the directory of unit 4: blocks 2 to 5
        STC BLKL,#2,#0
        STC LENL,#0,#8
        STC XL,#0
        STC XH,#>DIR
        STC IOW,#0
        CALL DISK
        JNZ NOCARD
        AT  NAME
        BYTES 13
        TEXT "SYSTEM.PASCAL"
        STC FL,#<DIR+26,#>DIR   ; each file has 26 bytes there. Its name is at 6
        STC K1,#77
COLD4:  LDA FL
        ADD #6
        STA XL
        LDA FH
        ADC #0
        STA XH
        STC YL,#<NAME,#>NAME
        STC CL,#14
        STC CH,#0
        CALL CMPB
        XOR #2
        JZ  COLD5
        LDA FL
        ADD #26
        STA FL
        JNC COLD4A
        INC FH
COLD4A: DEC K1
        JNZ COLD4
        AT  SCR
        TEXT "No SYSTEM.PASCAL\r\n\0"
        JMP NOCARD1
        LOOSE
COLD5:  LDA FL
        STA XL
        LDA FH
        STA XH
        CALL TWORD              ; its first block. That says where its segments are: for each, the block and the length
        LDA TL
        STA DATL
        STA BLKL
        LDA TH
        STA DATH
        STA BLKH
        STC LENL,#0,#2
        STC XL,#0
        STC XH,#>DIR
        CALL DISK
        JNZ NOCARD
        STC FL,#0,#>DIR
        STC YL,#<SEGTBL,#>SEGTBL
        STC CL,#16
COLD6:  LDA FL
        STA XL
        LDA FH
        STA XH
        CALL TWORD
        LDA TL
        ADD DATL
        STA NSL
        LDA TH
        ADC DATH
        STA NSH
        CALL TWORD
        LDA XL
        STA FL
        LDA TL
        STA NJL
        LDA TH
        STA NJH
        LDA YL
        STA XL
        STC XH,#>SEGTBL
        STC TL,#4,#0
        CALL TOFRAME
        LDA NSL
        STA TL
        LDA NSH
        STA TH
        CALL TOFRAME
        LDA NJL
        STA TL
        LDA NJH
        STA TH
        CALL TOFRAME
        LDA XL
        STA YL
        DEC CL
        JNZ COLD6
        STC NPL,#<HEAP,#>HEAP
        STC XL,#<SEGTBL+2,#>SEGTBL     ; segment 0 goes to the top
        CALL TWORD
        LDA TL
        STA BLKL
        LDA TH
        STA BLKH
        CALL TWORD
        LDA TL
        STA LENL
        LDA TH
        STA LENH
        LDA #<TOP
        SUB TL
        STA SPL
        STA XL
        LDA #>TOP
        SBB TH
        STA SPH
        STA XH
        CALL DISK
        JNZ NOCARD
        STC NSL,#<TOP-2,#>TOP-2
        STC XL,#<INTSEG,#>INTSEG
        STC TL,#1,#0
        CALL TOFRAME
        STC TL,#<TOP-2,#>TOP-2
        CALL TOFRAME
        STC XL,#MEMTOP,#>SYSCOM
        STOW
        STC XL,#SYSUNIT,#>SYSCOM
        STC TL,#4,#0
        STOW
        STC PN,#1               ; its procedure 1 is the system
        STC HOW,#3
        STC EP,#E0
        CALL TABLE
        LDA SPL                 ; it has a frame like any other, and is its own caller
        SUB DATL
        STA FL
        LDA SPH
        SBB DATH
        STA FH
        LDA FL
        SUB #14
        STA FL
        STA XL
        STA TL
        LDA FH
        SBB #0
        STA FH
        STA XH
        STA TH
        CALL TOFRAME
        CALL TOFRAME
        LDA NJL
        STA TL
        LDA NJH
        STA TH
        CALL TOFRAME
        LDA NSL
        STA TL
        LDA NSH
        STA TH
        CALL TOFRAME
        LDA FL
        ADD #12
        STA XL
        LDA FH
        ADC #0
        STA XH
        STC TL,#0,#>SYSCOM      ; its variable 1 says where SYSCOM is
        STOW
        LDA FL
        SUB #2
        STA SPL
        LDA FH
        SBB #0
        STA SPH
        LDA FL
        ADD #10
        STA ML
        STA GL
        LDA FH
        ADC #0
        STA MH
        STA GH
        LML #MISC,#>SYSCOM
        STI #0
        JMP CALL8

; ---- The page at the start, with its text, PASCAL.TXT
        LOOSE
AGAIN1: STC EP,#1               ; Esc was the first key: start once more, and show the page
        JMP COLD0
SDBUF   = DIR
SDNAME  = DIR+$200
        MACRO STNAME
        AT  SDNAME
        TEXT "PASCAL.TXT\0"
        ENDM
        MACRO STREAD            ; (SDRD wants to know where to, how many bytes, below 0, and how many are left over)
        STC XL,#<SDBUF,#>SDBUF
        STC CNL,#0,#$FE
        STC CEL,#0,#0
        CALL SDRD
        ENDM
        MACRO STTYPE            ; into the queue of keys
        STA STW
        LDA QIN
        ADD #<QUEUE
        STA SDP
        LDA STW
        LML SDP,#>QUEUE
        STA M+
        INC QIN
        ENDM
        INCLUDE ../../shared/start-disk.asm

; ---- The p-System cleans the screen when it starts, and the line with it. So it comes once more on the last row, when the system
;      waits for its first key
STROW   = SCR
        INCLUDE ../../shared/start-low.asm

; ---- No card, or not one with the system: say so, wait for a key, and try again
        LOOSE
NOCARD: AT  SCR
        TEXT "Card?\r\n\0"
NOCARD1:
        STC VV,#0
NOCARD2:
        LML VV,#>SCR
        LDA M+
        JZ  NOCARD3
        CALL PUTC
        INC VV
        JMP NOCARD2
        LOOSE
NOCARD3:
        CALL POLL
        LDA QIN
        XOR QOUT
        JZ  NOCARD3
        STC QIN,#0,#0
        STC CARDOK,#0           ; (it may be another card)
        JMP COLD3
