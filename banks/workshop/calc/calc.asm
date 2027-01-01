; ============================================================
;  CALC: a scientific calculator, for a ROM bank of its own.
;  It is the calculator of Robb's B8SIC on a terminal of 80 by 24: with parentheses, in RPN, and in whole numbers for a
;  programmer. docs/calculator.md has the buttons. It needs no card.
;
;  WHERE WHAT IS
;
;       calc.asm        the cells and pages of RAM, what happens at RESET, and the two tables of what can be done to a number
;       buttons.asm     the buttons: one line for each. The screen and the keys both come from it
;       keys.asm        which button is a key, and what it does
;       sums.asm        the sum that is typed: parentheses, what goes before what, and its text
;       screen.asm      the screen, and a number as it is written
;       functions.asm   sines, logs, powers and the like
;       numbers.asm     the numbers themselves: + - * / and what those want
;       pro.asm         the whole numbers of 8, 16 or 32 bits
;
;  ONE KEY, FROM THE BEGINNING TO THE END. MAIN waits for it. FIND looks for the button that has it, and jumps to what that button's line names: a label that
;  begins with K_. That changes X, the stack or the sum. Then MAIN has DRAW lay out the rows of the screen anew, hold each against what the terminal shows, and
;  send what is different. So no key knows anything of the screen, and DRAW nothing of the keys.
;
;  X IS THE VALUE ON THE SCREEN, in all three layouts. It lies in page KEEP, with all that RESET must not lose.
; ============================================================

; ---- page $FE: cells. The first 16 are the registers: 0 to 7 for values, 8 to 15 for pointers
CH      = $00           ; a character
CY      = $01           ; a count, or what is carried over
T       = $02           ; four that nobody keeps for long
T2      = $03
T3      = $04
D1      = $05
D2      = $06
COL     = $07           ; a column of the screen, 0 to 79
XI      = $08           ; two pointers into a page
YI      = $09
QL      = $0A           ; Q: a pointer
QH      = $0B
PL      = $0C           ; P: another
PH      = $0D
TP      = $0E           ; walks along the text of the sum
TE      = $0F           ; and where the next letter of that goes: how long it is
; ---- the rest are plain cells. The numbers (numbers.asm)
FA      = $10           ; V: ten cells,
FAG     = $1A           ;   and its guard
FB      = $1B           ; W: ten cells,
FBG     = $25           ;   and its guard
RM      = $26           ; a product, or what is left in a division. 11 cells,
QD      = $31           ;   and the digits that come out. 11 more
DIG     = $26           ;   (or 22 decimal digits, one to a cell)
FS      = $3C           ; the sign and the power of what comes out, before they are put together
FX      = $3D
FXM     = $3E           ;   (the same two, while a division has them)
FSM     = $3F
QLAST   = $40
DCNT    = $41
CNT     = $42
DX      = $43           ; what the first digit of DIG is worth
DP      = $44           ; and which cell has it
; the functions (functions.asm)
SLOTA   = $45           ; a slot to come back to,
SLOTB   = $46           ;   and another
KIND    = $47           ; which row of terms it is
N       = $48           ;   and the last number that was divided by
I       = $49
J       = $4A
PW      = $4B
MINUS   = $4C
NE      = $4D
SGNE    = $4E
SGN     = $4F
SGNX    = $50
SGNY    = $51
STEEP   = $52
QUAD    = $53
SEED    = $54           ; (four) what RAN makes its numbers of
; the modes. RESET does not change them: page KEEP has a copy, in cells with the same low bytes
LAY     = $58           ; the layout: 1 with parentheses, 2 RPN, 4 PRO. (One bit each, as in the buttons' lines)
BACK    = $59           ; the one that PRO came from
ANG     = $5A           ; DEG, RAD or GRD: the slot with a quarter turn of it, K_90, K_PI2 or K_100
DMODE   = $5B           ; 0 NORM, 1 SCI, 2 ENG, 3 SI
BASE    = $5C           ; PRO: 16, 10, 8 or 2,
WBY     = $5D           ;   how many bytes a number has: 1, 2 or 4,
SGND    = $5E           ;   1: with a sign,
PMSET   = $5F           ;   and 1: its M is another one than the other layouts'
PEND    = $60           ; 1: the sum on the screen is ready, and goes to "Before" when the next one begins
MODES   = 9             ; so many
; the sum (sums.asm)
STATE   = $61           ; what comes next: see there
OPST    = $62           ; where in the text the operand begins that was typed last
BRK     = $63           ; 1: it wants parentheses before a ^
YSP     = $64           ; the yard: how much of it is used. 16 for each that waits
LIFT    = $65           ; RPN: the next number pushes the others up
HYP     = $66
SECF    = $67           ; there is a second answer, in S_2: 1 an angle, 2 a y
MSG     = $68           ; what is wrong: see M_DOM. 0: nothing
OPP     = $69           ; what is to be done to V, and W: a label that begins with E_, for DISP
OPR     = $6A           ;   its rank: what goes before what,
NAME    = $99           ;   and its name: 6 letters at the most, and a 0
WRAP    = $6B           ; where in the text something is put in, or taken out
RED     = $6D           ; 1: something was worked out just before this one was put into the yard
NALL    = $6E           ; the number that is typed: how many digits it has,
NSIG    = $6F           ;   without the zeros before the first other one,
HPT     = $70           ;   1: a point,
EPOS    = $71           ;   and where behind its e the next letter is. 0: it has no e
ES      = $72           ;   the sign of what is behind the e, and that
EX      = $73
; the keys
KCL     = $74           ; the button that was found: what it does, a label that begins with K_,
KOP     = $75           ;   with what,
KOP2    = $76           ;   and the same for its upper name
RIN     = $77           ; RING: where the next key goes in,
ROUT    = $78           ;   and where the next comes out
PREVK   = $79
KN      = $7A
TMR     = $7B           ; (two)
TXC     = $7D
; the screen
ROW     = $7E           ; a row of it, 0 to 23
TR      = $7F           ; the row and column where the terminal's cursor is. $FF: nobody knows
TC      = $80
ATT     = $81           ; how it is writing: 0 plain, 1 bold, $80 dark on light
BROW    = $82           ; what is bold: this row,
BCOL    = $83           ;   from this column on
DRAWN   = $84           ; the next row that DRAW is to do. 24: the screen is right
BTND    = $85           ; 1: the buttons have to be drawn too
NBS     = $86           ; a number as it is written: where in page NB it begins,
NBL     = $87           ;   and how long it is
ENDC    = $88           ; the last column of something that stands at the right
PNT     = $89           ; how many digits stand before the point
EXPO    = $8A           ; what is written behind the e,
NZ      = $8B           ;   and how many digits there are without the zeros at the end
FACE    = $8C           ; a button: where its name begins on the screen,
NLEN    = $8D           ;   how long that is,
WIDTH   = $8E           ;   and how wide the button
BPLACE  = $8F           ;   its row and its column, as in its line
BKEY    = $90
; whole numbers (pro.asm)
DV      = $91
REMN    = $92
GRP     = $93           ; digits in a group,
GSEP    = $94           ;   what stands between two,
GFIX    = $95           ;   and how many digits it has at least
SGNQ    = $96
SUML    = $97           ; a sum over what is kept (two)
SUMH    = $98
KOP3    = $A0           ; what a key wants to do, while a * is put in before it,
OPP3    = $A2           ;   and a sign, while others are worked out that go before it
OPR3    = $A3
XI2     = $A4
        RETURNS $A6,$EF

; ---- the UART
RBR     = $F8
DLM     = $F9
FCR     = $FA
LCR     = $FB
MCR     = $FC
LSR     = $FD

; ---- memory: pages, unless it says something else
RING    = 0             ; keys that have come and are not looked at yet
ROWBUF  = 1             ; a row of the screen, as it should be: 80 bytes. In the same page:
NB      = $80           ;   a number as it is written. 48 bytes
NUMS    = 2             ; slots of ten bytes, for numbers: see SLOTS
DM      = $0310         ; a divisor 1, 2, 4 ... 64 times: 7 rows of 16 bytes
TXT     = 4             ; the sum as it is typed
YARD    = 5             ; what of it waits: 15 times 16 bytes
ONES    = 6             ; what can be done with one number, and its name: 8 bytes each
TWOS    = 7             ; what can be done with two, or with a value at once: the same
KEEP    = 8             ; what RESET must not lose: see X below,
HIST    = 9             ;   and the sums that were: 6 rows of 40 letters. The last one still stands at the right
KEPT    = $0A           ; the same two pages as they were when it last waited for a key,
KEPT2   = $0B
PARK    = $0C           ; where PUT leaves the high half of a pointer
BUTTS   = $0D00         ; (an address) the buttons
SCR     = $3000         ; (an address) what the terminal shows: 24 rows of 80

; ---- numbers that are used by name
ND      = 9             ; so many digits of 100 has a number,
SIZE    = 10            ;   so many bytes,
SHOWN   = 12            ;   and so many decimal digits are shown
TENTHS  = 256           ; (a loop that ends at 0, n times round, starts at 256-n)
EMPTY   = 0             ; STATE: see sums.asm
TYPING  = 1
READY   = 2
RESULT  = 3
SETTLED = 4
BARE    = 5
M_DOM   = 1             ; MSG
M_BIG   = 2
M_ZERO  = 3
M_DEEP  = 4
BSK     = 8             ; the keys that have no letter
CRK     = 13
ESCK    = 27
NOKEY   = $FF

C_PI    = 1             ; what K_CON brings
C_E     = 2
C_ANS   = 3
C_LAST  = 4
C_MEM   = 5
; ---- SLOTS, in page NUMS. First the constants
K_ONE   = 0
K_HALF  = 10
K_LN10  = 20
K_90    = 30            ; a quarter turn: in degrees,
K_PI2   = 40            ;   radians,
K_100   = 50            ;   and grads. (ANG goes from one to the next)
K_TAIL  = 60            ; what K_PI2 is too little, as a part of it
K_3600  = 70
K_10T   = 80
K_6000  = 90
; and then what the functions put aside
S_T     = 100
S_S     = 110
S_Z     = 120
S_A     = 130
S_R     = 140
S_U     = 150
S_X     = 160
S_Y     = 170
S_P     = 180
S_B     = 190
S_Q     = 200
S_2     = 210           ; the second answer
K_2_32  = 220           ; two to the 32nd
K_LOG2  = 230
K_TWO2  = 240           ; 2
; ---- and in page KEEP. (It begins with a C, and from $58 on, where LAY is in page $FE, it has the modes)
X       = $08           ; the value, and what else the stack of RPN has
Y       = $12
Z       = $1C
TT      = $26
LASTX   = $30
MEM     = $3A           ; M
ANS     = $44
PMEM    = $4E           ; M of PRO
HROW    = 40            ; the length of a row in HIST,
HLAST   = 200           ;   and where the one begins that still stands at the right

; ---- macros
        MACRO GET               ; A = the byte that a pointer points at: GET P's low half
        LDA \1+
        LMPA
        ENDM
        MACRO VX                ; V = X
        LDA #X
        CALL LOADV/LOADVK
        ENDM
        MACRO XV                ; X = V
        LDA #X
        CALL SAVEV/SAVEVK
        ENDM
        MACRO OP                ; what can be done to a number: a line in page ONES or TWOS
        BYTES \2
        TEXT \1
        STI #0
        ENDM

; ============================================================
;  RESET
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
        INCLUDE ../../shared/clean.asm  ; a clean screen
        STC RIN,#0,#0           ; (and ROUT)
        STC SEED+2,#1,#1        ; (it must not be 0. SEED and SEED+1 may be anything: so much the better)
        JMP START1
        INCLUDE sums.asm
        INCLUDE keys.asm
        INCLUDE screen.asm
        INCLUDE functions.asm
        INCLUDE numbers.asm
        INCLUDE pro.asm
        INCLUDE works.asm
        LOOSE
START1: CALL TABLES
        CALL CLRSCR
        CALL RESTOR
        STC MSG,#0
        STC HYP,#0,#0           ; (and SECF)
        STC YSP,#0,#1           ; (and LIFT)
        STC TE,#0
        LDA #BARE               ; the value is there, and no sum that it came from
        STA STATE
        CALL FLUSH
        CALL FRESH
        JMP MAIN
; ---- What RESET must not lose is in pages KEEP and HIST, and in nine cells. KEEPIT copies it all to KEPT and KEPT2, whenever the calculator waits for a key, with a
;      sum over all the bytes. So a RESET in the middle of something finds what was there before that. Here it comes back, if it begins with a C and its sum is right.
;      If not, the power was off, and it starts with nothing
        LOOSE
RESTOR: STC SUML,#1,#0
        STC XI,#0
RESTO0: LML XI,#KEPT
        LDA M+
        LML XI,#KEEP
        STA M+
        CALL SUMUP
        LML XI,#KEPT2
        LDA M+
        LML XI,#HIST
        STA M+
        CALL SUMUP
        INC XI
        XOR #240
        JNZ RESTO0
        LML #240,#KEPT2
        LDA M+
        XOR SUML
        JNZ RESTO5
        LML #241,#KEPT2
        LDA M+
        XOR SUMH
        JNZ RESTO5
        LML #0,#KEEP
        LDA M+
        XOR #'C'
        JNZ RESTO5
        STC YI,#LAY
RESTO1: LML YI,#KEEP
        LDA M+
        STA (YI)
        INC YI
        XOR #LAY+MODES
        JNZ RESTO1
        JMP RESTO9
RESTO5: LDA #0                  ; pages KEEP and HIST are all 0
        STA XI
RESTO6: LDA #0
        LML XI,#KEEP
        STA M+
        LML XI,#HIST
        STA M+
        INC XI
        JNZ RESTO6
        LML #0,#KEEP
        STI #'C'
        STC LAY,#1,#1           ; (and BACK)
        STC ANG,#K_90,#0        ; (and DMODE)
        STC BASE,#10,#4         ; (and WBY)
        STC SGND,#1,#0          ; (and PMSET)
        STC PEND,#0
RESTO9: RET RESTOR
        LOOSE
KEEPIT: LML #240,#KEPT2         ; (until it is done the copy is not whole: this sum is none)
        LDA #1
        ADDS M+
        STC YI,#LAY             ; the cells go to the places in page KEEP with the same low bytes
KEEPI1: LML YI
        LDA M+
        LML YI,#KEEP
        STA M+
        INC YI
        XOR #LAY+MODES
        JNZ KEEPI1
        STC SUML,#1,#0
        STC XI,#0
KEEPI2: LML XI,#KEEP
        LDA M+
        LML XI,#KEPT
        STA M+
        CALL SUMUP
        LML XI,#HIST
        LDA M+
        LML XI,#KEPT2
        STA M+
        CALL SUMUP
        CALL POLL
        INC XI
        XOR #240
        JNZ KEEPI2
        LDA SUML
        LML #240,#KEPT2
        STA M+
        LDA SUMH
        LML #241,#KEPT2
        STA M+
        RET KEEPIT
        LOOSE
SUMUP:  ADDS SUML
        JNC SUMUP9
        INC SUMH
SUMUP9: RET SUMUP

; ============================================================
;  The tables. They lie in the ROM as rows of STI, and have to be in RAM to be read
; ============================================================
TABLES: STC XI,#0
TABLE1: LDA #0
        LML XI,#NUMS
        STA M+
        INC XI
        JNZ TABLE1
; ---- The constants: the sign and the power, and up to nine digits of 100. The rest is 0 already
        AT   NUMS*256+K_ONE
        BYTES 64,1
        AT   NUMS*256+K_HALF
        BYTES 63,50
        AT   NUMS*256+K_LN10
        BYTES 64,2,30,25,85,9,29,94,4,57        ; 2.302585092994045684
        BYTES 64,90                             ; (K_90)
        AT   NUMS*256+K_PI2
        BYTES 64,1,57,7,96,32,67,94,89,66       ; 1.5707963267948966, and then it would go on with 1923132169163975
        BYTES 65,1                              ; (K_100)
        AT   NUMS*256+K_TAIL
        BYTES 55,12,24,30,39,63,76,59,42,81     ; those further digits, divided by pi/2
        BYTES 65,36                             ; (K_3600)
        AT   NUMS*256+K_10T
        BYTES 66,1
        AT   NUMS*256+K_6000
        BYTES 65,60
        AT   NUMS*256+K_2_32
        BYTES 68,42,94,96,72,96                 ; 4294967296
        AT   NUMS*256+K_LOG2
        BYTES 63,30,10,29,99,56,63,98,11,95     ; 0.301029995663981195
        AT   NUMS*256+K_TWO2
        BYTES 64,2
; ---- What can be done with a number, and its name in the sum. OP "name",what does it (a label in this file that begins with E_),and its rank.
;      First the functions. They open a parenthesis, and are done when it is closed: that is rank 1. Those that HYP changes come first, and the other one stands right behind
        AT   ONES*256
O_SIN   = HERE-ONES*256
        OP "sin",@E_SIN,1
        OP "sinh",@E_SINH,1
O_COS   = HERE-ONES*256
        OP "cos",@E_COS,1
        OP "cosh",@E_COSH,1
O_TAN   = HERE-ONES*256
        OP "tan",@E_TAN,1
        OP "tanh",@E_TANH,1
O_ASIN  = HERE-ONES*256
        OP "asin",@E_ASIN,1
        OP "asinh",@E_ASINH,1
O_ACOS  = HERE-ONES*256
        OP "acos",@E_ACOS,1
        OP "acosh",@E_ACOSH,1
O_ATAN  = HERE-ONES*256
        OP "atan",@E_ATAN,1
        OP "atanh",@E_ATANH,1
O_SQRT  = HERE-ONES*256
        OP "sqrt",@E_SQRT,1
O_CBRT  = HERE-ONES*256
        OP "cbrt",@E_CBRT,1
O_LOG   = HERE-ONES*256
        OP "log",@E_LOG,1
O_TEN   = HERE-ONES*256
        OP "10^",@E_TEN,1
O_LN    = HERE-ONES*256
        OP "ln",@E_LN,1
O_EXP   = HERE-ONES*256
        OP "e^",@E_EXP,1
O_ABS   = HERE-ONES*256
        OP "abs",@E_ABS,1
; ---- Then those with two numbers. The one with the higher rank goes first: 2+3*4 is 14
        AT   TWOS*256
O_OR    = HERE-TWOS*256
        OP "OR",@E_OR,3
O_XOR   = HERE-TWOS*256
        OP "XOR",@E_XOR,4
O_AND   = HERE-TWOS*256
        OP "AND",@E_AND,5
O_ADD   = HERE-TWOS*256
        OP "+",@E_ADD,6
O_SUB   = HERE-TWOS*256
        OP "-",@E_SUB,6
O_MUL   = HERE-TWOS*256
        OP "*",@E_MUL,7
O_DIV   = HERE-TWOS*256
        OP "/",@E_DIV,7
O_MOD   = HERE-TWOS*256
        OP "mod",@E_MOD,7
O_NPR   = HERE-TWOS*256
        OP "nPr",@E_NPR,8
O_NCR   = HERE-TWOS*256
        OP "nCr",@E_NCR,8
O_CHG   = HERE-TWOS*256
        OP "chg%",@E_CHG,8
O_TOP   = HERE-TWOS*256
        OP ">P",@E_TOP,8
O_TOR   = HERE-TWOS*256
        OP ">R",@E_TOR,8
O_MINUS = HERE-TWOS*256
        OP "-",@E_NEG,9         ; (the sign of what comes next)
O_POW   = HERE-TWOS*256
        OP "^",@E_POW,10
O_ROOT  = HERE-TWOS*256
        OP "root",@E_ROOT,10
; ---- And those that are done at once. Here the number is not a rank: 1 if the name goes before the number, with a parenthesis, and 2 if it goes behind it
O_SQR   = HERE-TWOS*256
        OP "^2",@E_SQR,2
O_CUB   = HERE-TWOS*256
        OP "^3",@E_CUB,2
O_REC   = HERE-TWOS*256
        OP "^-1",@E_REC,2
O_FACT  = HERE-TWOS*256
        OP "!",@E_FACT,2
O_PCT   = HERE-TWOS*256
        OP "%",@E_PCT,2
O_RND   = HERE-TWOS*256
        OP "Rnd",@E_RND,1
O_RAN   = HERE-TWOS*256
        OP "RAN",@E_RAN,1
O_DMS   = HERE-TWOS*256
        OP "DMS",@E_DMS,1
        OP "DEG",@E_DEG,1       ; (with HYP)
O_NEG   = HERE-TWOS*256
        OP "-",@E_NEG,1
O_NOT   = HERE-TWOS*256
        OP "NOT",@E_NOT,1
O_SHL   = HERE-TWOS*256
        OP "SHL",@E_SHL,1
O_SHR   = HERE-TWOS*256
        OP "SHR",@E_SHR,1
O_ROL   = HERE-TWOS*256
        OP "ROL",@E_ROL,1
O_ROR   = HERE-TWOS*256
        OP "ROR",@E_ROR,1
        INCLUDE buttons.asm
        RET TABLES
