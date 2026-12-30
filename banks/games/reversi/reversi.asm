; ============================================================
;  REVERSI, in the machine's own code. It thinks while you think.
;  docs/reversi.md has how to play, and how it works from above.
;
;  THE BOARD. A square is one byte of the page BOARD, and its row and column are the two digits of its
;  address: d3 is row 3, column 4, so $34. One square to the right is 1 more, one down is $10 more. Rows
;  and columns go from 1 to 8, and all round them the page holds 0, so a walk along the board stops at the
;  edge by itself, as it does at an empty square.
;
;  THE ROWS. What a position is worth is not worked out here. It is looked up. Eight squares in a
;  row can only look 3 x 3 x 3 x 3 x 3 x 3 x 3 x 3 = 6,561 ways, and RAM has room for a table that
;  says what each of them is worth. There are 38 rows of three squares or more: eight across, eight
;  down, and the slanted ones. The board is worth the sum of the 38.
;
;  To look a row up, its place in the table has to be known at any moment. A square counts 0 if O is on it, 1 if
;  it is empty, 2 for X, and the square's place in the row says how often: 1, 3, 9, 27, 81 times. These
;  add up to 242 at the most, which is one byte: the low half of an address. The other three squares
;  of a row count 1, 3 and 9 pages in the high half. So no sum ever runs over from one half to the other,
;  and a disc that is turned is four small additions, one for each row that goes through its square.
;
;  Who made the tables? The machine cannot know what a row is worth. tools/reversi_train.c played
;  some hundred thousand games against itself and fitted the numbers to how they ended. rows.asm has them.
;
;  A SCORE is one byte: 128 is even, and each disc more at the end of the game is 2 more. It is always
;  as the side to move sees it. The other side's view is 256 less that: LDA #0, SUB it.
; ============================================================

; ---- the registers. 0 to 7 are for values, 8 to 15 for the rest
ME      = $00           ; the side to move, X or O,
OP      = $01           ;   and the other one
LP      = $02           ; the first free byte of STK, where the squares go whose discs are turned
S       = $03           ; the square that is tried
KEY1    = $04           ; the position as a number of four bytes, for the table of positions: see SEEN
TTH     = $05           ;   (and, right after it, the page there)
KEY3    = $06
SUML    = $07           ; EVAL's sum
PLY     = $08           ; how deep the search is: the place of this ply's bytes in the pages P_...
I       = $09
D1      = $0A           ; what a square adds to its rows, for each of the five places it can have there
D3      = $0B
D9      = $0C
D27     = $0D
D81     = $0E
COL     = $0F           ; the disc that is put down, or 0. After D81: they are stored in one go,
DUMMY   = $10           ;   and this takes the 0 that ends it
; ---- the rows: two bytes for one of 6 squares or more, one for the short ones
R1      = $11
R2      = $13
R3      = $15
R4      = $17
R5      = $19
R6      = $1B
R7      = $1D
R8      = $1F
C1      = $21
C2      = $23
C3      = $25
C4      = $27
C5      = $29
C6      = $2B
C7      = $2D
C8      = $2F
A2      = $31           ; slanted down to the right, by the number of squares and which side of the long one
A1      = $33
A0      = $35
B1      = $37
B2      = $39
Q2      = $3B           ; slanted down to the left
Q1      = $3D
Q0      = $3F
W1      = $41
W2      = $43
A3      = $45
A4      = $46
A5      = $47
B3      = $48
B4      = $49
B5      = $4A
Q3      = $4B
Q4      = $4C
Q5      = $4D
W3      = $4E
W4      = $4F
W5      = $50
; ---- the search
N       = $51           ; how many discs one direction turns
LB      = $52           ; where in STK this move's discs start
KEY2    = $53
DEPTH   = $54           ; how many moves are still to be looked at. In the exact search: how many squares are empty
EXACT   = $55           ; not 0: the search to the end of the game, which counts discs and looks up no rows
DIFF    = $56           ;   how many discs more the side to move has
V       = $57           ; a score
KEY4    = $58
SUMH    = $59
BK      = $5A           ; TURN: 0 a move is made, 1 it is taken back
TF      = $5B           ;   0 the discs are being turned, 1 the new one is put down
T       = $5C
U       = $5D
TL      = $5E           ; the time so far, in 64 steps: 8.7 millionths of a second. Three bytes
TM      = $5F
TH      = $60
LIMM    = $61           ; and when it is over: compared with TM and TH
LIMH    = $62
STATE   = $63           ; THINK: 1 it stopped in the middle, and goes on at GO. 0 it starts a new depth
ROOTM   = $64           ; the search's answer: the move,
ROOTV   = $65           ;   and its score
ID      = $66           ; the depth that is being looked at. 100: the end, won or lost. 101: the end, exactly
BESTM   = $67           ; the best move so far
EMPTYN  = $68           ; how many squares are empty
NOISE   = $69           ; 3 in the opening, else 0: see EVAL
; ---- the game
HN      = $6A           ; how many moves there have been: their squares are in HIST. A pass is a 1
YOU     = $6B           ; your side
LEVEL   = $6C           ; 1 to 4
AUTO    = $6D           ; 1: it plays both sides
MARKS   = $6E           ; 1: the squares you may take are marked
OVER    = $6F           ; 1: the game is over
NMOVES  = $70           ; how many moves there are: their squares are in MOVES
NX_     = $71
NO_     = $72           ; the discs
LASTM   = $73           ; the last move, for its brackets
STM     = $74           ; the side to move, X or O. (ME is the search's)
SEED    = $75
FULL    = $8A           ; the last ID that was looked at to its end. 0: none. 102: there is nothing more to find out
; ---- thinking on your time
GUESS   = $76           ; the move that is best for you, as far as it can see
PICK    = $77           ; the move of yours that an answer is being looked for
MIND    = $78           ; how deep it has looked after each of your moves, at least
SHOWND  = $79           ;   and what the screen says of that
CNT     = $7A
CNT2    = $7B
PTR     = $7C           ; (two) a place in RAM
PT2     = $7E           ; (two) another
DIGS    = $80           ; UNPACK: the eight squares of a row, to $87,
STEP    = $88
VAL     = $89           ;   and what PUTAT stores
        RETURNS $B0,$EF

; ---- what a square holds. An X is $40 and an O is $80, so JN tells an O, and after ADD A it tells an X
X       = $40
O       = $80
SIDES   = X+O

; ---- memory, by pages. A square is $11 to $88, so $A0 to $BF of those pages is free, and holds bytes of the plies:
;      PLY goes from $A0 up
RING    = $00
FLDPG   = $01           ; the line, and the two pictures of the board
BOARD   = $02
NEXT    = $03           ; The empty squares are a chain: NEXT + a square is the next one, and NEXT + 0 the first.
PREV    = $04           ;   PREV is the same backwards. See DOWN
Z1      = $05           ; Four pages of junk, for the keys: see SEEN
Z2      = $06
Z3      = $07
Z4      = $08
STK     = $09           ; the squares that were turned, for all moves of the line that is being looked at
HIST    = $0A
MOVES   = $0B           ; the moves of the side whose turn it is
LEGAL   = $0C           ; and the same by square: not 0 if it is one
P_A     = $02           ; alpha: what the side to move is sure of already
P_B     = $03           ; beta: what the other side will not let it have more than
P_BM    = $04           ; the best move so far, or the first there was. 0: there is none
P_S     = $05           ; the move that is being looked at. 0: it was a pass
P_LB    = $06
P_ST    = $07           ; what to try next: see FIRSTS
P_TM    = $08           ; the move that the table of positions gave
P_K1    = $0A           ; two moves that were too good for the other side, last time at this ply
P_K2    = $0B
P_FL    = $0C           ; 2: nothing has reached alpha yet. 0: something has
P_KEY1  = $0D
P_KEY2  = $0E
P_KEY3  = $0F
P_KEY4  = $10
P_DF    = $11
P_N     = $12           ; how many moves BYANSW has listed
R_DEP   = $0D           ; By your move's square: how deep it has looked for an answer,
R_MOV   = $0E           ;   the answer,
R_SCO   = $0F           ;   its score,
R_TM    = $10           ;   and how long that took
R_TH    = $11
ORDER   = $12           ; the 60 squares, the likely ones first
GTXT    = $1300         ; texts. To $15FF
SECS    = $0D           ; by level: its seconds (R_DEP starts at $11, so this page has room),
ENDS    = $0E           ;   with how many empty squares it goes to the end,
TIMES   = $0F           ;   and its time, two bytes each
KINDS   = $10           ; the letters X and O: see games.asm
PLY0    = $A0

; ---- the tables of the rows: 27 pages for a row of eight, 9 for seven, 3 for six, and one for all the rest
T_R1    = $16           ; the edges
T_R2    = $31           ; the rows beside them
T_R3    = $4C
T_R4    = $67           ; the middle
T_A0    = $82           ; the long slanted row
T_A1    = $9D           ; seven squares
T_A2    = $A6           ; six
T_A3    = $A9           ; five
T_A4    = $AA
T_A5    = $AB
; ---- the table of positions: 4,096 places, five bytes each in five blocks of 16 pages
SEEN    = $AC           ; two bytes of the key,
                        ;   how deep and what kind, the score, and the best move. To $FB
PARK    = $FC           ; KEEP leaves the high half of an address here
SMALL   = 5             ; the exact search does not use the table with fewer empty squares than this
LISTS   = $FD           ; BYANSW's list of moves, 16 bytes for each ply: the squares,
LISTC   = $FF           ;   and how many answers each leaves
SORT    = 7             ; it is worth its time from so many empty squares on

; ============================================================
;  Power on
; ============================================================
        PLACE $00
        CALL UARTON
        JMP COLD

; ============================================================
;  Which discs would turn?
;
;  FLIPS: S is an empty square, ME the side that would play there. The squares of all the discs that would turn go on STK
;  from LP up. If LP has not moved afterwards, it is no move.
;
;  From S there are eight ways to walk. A way counts if the first square has a disc of the other side,
;  and after one or more of those comes one of ours. Mostly the first square has none, so that is looked
;  at for all eight ways first, and as three rows: S - 17, - 16, - 15 lie side by side in RAM, and one LML and three LDA M+
;  read them. There is no register free to say which side is meant without moving MAR, so all of
;  this stands here twice, once for each side: the macros' first operand says which.
; ============================================================
ME_X    = X                     ; X to move
ME_O    = O
V_NW    = -17                   ; what a step in each direction adds to a square
V_N     = -16
V_NE    = -15
V_W     = -1
V_E     = 1
V_SW    = 15
V_S     = 16
V_SE    = 17
        MACRO SEEN_X            ; is this a disc of X's enemy? O is $80, so that is the sign. Go to \1
        LDA M+
        JN  \1
        ENDM
        MACRO SEEN_O            ; X is $40, and twice that is $80. Twice O is 0, for the carry takes it
        LDA M+
        ADD A
        JN  \1
        ENDM
        MACRO AIMAT             ; MAR = the square that is \1 away from S
        LDA S
        ADD #<\1
        LML A,#BOARD
        ENDM
        MACRO REACH             ; for side \1, way \2. The first square is an enemy. Is the second ours, or the third?
        AIMAT V_\2*2
        LDA M+
        JZ  B\2\1               ; empty, or the edge: nothing turns this way
        XOR #ME_\1
        JZ  T1\2\1
        AIMAT V_\2*3
        LDA M+
        JZ  B\2\1
        XOR #ME_\1
        JZ  T2\2\1
        AIMAT V_\2*4
        LDA M+
        JZ  B\2\1
        XOR #ME_\1
        JZ  T3\2\1
        AIMAT V_\2*5
        LDA M+
        JZ  B\2\1
        XOR #ME_\1
        JZ  T4\2\1
        AIMAT V_\2*6
        LDA M+
        JZ  B\2\1
        XOR #ME_\1
        JZ  T5\2\1
        AIMAT V_\2*7            ; (from edge to edge there are six between, so this is the last)
        LDA M+
        XOR #ME_\1
        JNZ B\2\1
        LDM N                   ; ours was found, and N discs lie between. They go on STK from the far end
        STI #6
        LDA S
        ADD #<V_\2*6
        LML LP,#STK
        STA M+
        ADD #<0-V_\2
        JMP K5\2\1
        LOOSE
T5\2\1: LDM N
        STI #5
        LDA S
        ADD #<V_\2*5
        LML LP,#STK
K5\2\1: STA M+
        ADD #<0-V_\2
        JMP K4\2\1
        LOOSE
T4\2\1: LDM N
        STI #4
        LDA S
        ADD #<V_\2*4
        LML LP,#STK
K4\2\1: STA M+
        ADD #<0-V_\2
        JMP K3\2\1
        LOOSE
T3\2\1: LDM N
        STI #3
        LDA S
        ADD #<V_\2*3
        LML LP,#STK
K3\2\1: STA M+
        ADD #<0-V_\2
        STA M+
        ADD #<0-V_\2
        STA M+
        LDA N
        ADDS LP
        JMP B\2\1
        LOOSE
T2\2\1: LDA S
        ADD #<V_\2*2
        LML LP,#STK
        STA M+
        ADD #<0-V_\2
        STA M+
        LDA #2
        ADDS LP
        JMP B\2\1
        LOOSE
T1\2\1: LDA S
        ADD #<V_\2
        LML LP,#STK
        STA M+
        INC LP
        ENDM
        MACRO WALK              ; FLIPS for side \1
        AIMAT V_NW
        SEEN_\1 HNW\1
GN\1:   SEEN_\1 HN\1
GNE\1:  SEEN_\1 HNE\1
GW\1:   AIMAT V_W
        SEEN_\1 HW\1
GE\1:   INM                     ; (S itself lies between them)
        SEEN_\1 HE\1
GSW\1:  AIMAT V_SW
        SEEN_\1 HSW\1
GS\1:   SEEN_\1 HS\1
GSE\1:  SEEN_\1 HSE\1
        RET FLIPS
        LOOSE
HNW\1:  REACH \1,NW
BNW\1:  AIMAT V_N               ; and on with the next way. MAR has to be pointed there anew
        JMP GN\1
        LOOSE
HN\1:   REACH \1,N
BN\1:   AIMAT V_NE
        JMP GNE\1
        LOOSE
HNE\1:  REACH \1,NE
BNE\1:  JMP GW\1
        LOOSE
HW\1:   REACH \1,W
BW\1:   LDA S
        LML A,#BOARD
        JMP GE\1
        LOOSE
HE\1:   REACH \1,E
BE\1:   JMP GSW\1
        LOOSE
HSW\1:  REACH \1,SW
BSW\1:  AIMAT V_S
        JMP GS\1
        LOOSE
HS\1:   REACH \1,S
BS\1:   AIMAT V_SE
        JMP GSE\1
        LOOSE
HSE\1:  REACH \1,SE
BSE\1:  RET FLIPS
        ENDM
        LOOSE
FLIPS:  LDA ME
        JN  FLIPSO
        WALK X
        LOOSE
FLIPSO: WALK O

; ============================================================
;  Making a move, and taking it back
;
;  TURN turns the discs from LB to LP on STK to ME and puts a disc of ME on S. TURN/UNTURN turns them to OP again and
;  makes S empty. A square counts 0 for O, 1 empty, 2 for X. So a disc that is turned to X makes its rows
;  2 more, and one turned to O 2 less. An X on an empty square is 1 more, an O 1 less. To make a row less by 6 is to add 250:
;  the sum of a half never leaves 0 to 242, so what runs over is just dropped.
; ============================================================
        LOOSE
TURN:   LDM BK
        STI #0
        STI #0                  ; (TF)
        LDA ME
TURN1:  JN  TURN2
        LDM D1
        BYTES 2,6,18,54,162,X,0
        JMP TURN3
        LOOSE
TURN2:  LDM D1
        BYTES 254,250,238,202,94,O,0
TURN3:  LDA LB
        STA I
TURN4:  LML I,#STK
        WAYS SQ11,SQ12,SQ13,SQ14,SQ15,SQ16,SQ17,SQ18,SQ21,SQ22,SQ23,SQ24,SQ25,SQ26,SQ27,SQ28
        WAYS SQ31,SQ32,SQ33,SQ34,SQ35,SQ36,SQ37,SQ38,SQ41,SQ42,SQ43,SQ44,SQ45,SQ46,SQ47,SQ48
        WAYS SQ51,SQ52,SQ53,SQ54,SQ55,SQ56,SQ57,SQ58,SQ61,SQ62,SQ63,SQ64,SQ65,SQ66,SQ67,SQ68
        WAYS SQ71,SQ72,SQ73,SQ74,SQ75,SQ76,SQ77,SQ78,SQ81,SQ82,SQ83,SQ84,SQ85,SQ86,SQ87,SQ88
        DISP                    ; to the code of the square whose number is here: turn.asm
        LOOSE WHOLE
TURNED: LDA TF
        JNZ TURN9
        INC I
        XOR LP
        JNZ TURN4
TPLACE: LDM TF
        STI #1
        LDA BK
        JNZ TURN7
        LDA ME
        JN  TURN6
        LDM D1
        BYTES 1,3,9,27,81,X,0
        JMP TURN8
        LOOSE
TURN6:  LDM D1
        BYTES 255,253,247,229,175,O,0
TURN8:  LDM S
        WAYS SQ11,SQ12,SQ13,SQ14,SQ15,SQ16,SQ17,SQ18,SQ21,SQ22,SQ23,SQ24,SQ25,SQ26,SQ27,SQ28
        WAYS SQ31,SQ32,SQ33,SQ34,SQ35,SQ36,SQ37,SQ38,SQ41,SQ42,SQ43,SQ44,SQ45,SQ46,SQ47,SQ48
        WAYS SQ51,SQ52,SQ53,SQ54,SQ55,SQ56,SQ57,SQ58,SQ61,SQ62,SQ63,SQ64,SQ65,SQ66,SQ67,SQ68
        WAYS SQ71,SQ72,SQ73,SQ74,SQ75,SQ76,SQ77,SQ78,SQ81,SQ82,SQ83,SQ84,SQ85,SQ86,SQ87,SQ88
        DISP
        LOOSE
TURN7:  LDA ME                  ; the disc on S goes: what it added is taken off
        JN  TURN71
        LDM D1
        BYTES 255,253,247,229,175,0
        JMP TURN8
        LOOSE
TURN71: LDM D1
        BYTES 1,3,9,27,81,0
        JMP TURN8
        LOOSE
TURN9:  RET TURN
        LOOSE
UNTURN: LDM BK
        STI #1
        STI #0                  ; (TF)
        LDA OP
        JMP TURN1
        INCLUDE turn.asm

; ============================================================
;  What a position is worth: the 38 rows, looked up and added
;
;  V = the score as ME sees it. Each number in the tables is in quarters of a disc, and 64 more than it is, so that it is
;  never below 0. The 64s come off at the end, all 38 at once.
; ============================================================
        MACRO LONG              ; a row of six or more. Its two cells are the address of its number
        LDM \1
        LDA M+
        LMP
        LDA M+
        ADDS SUML
        JNC E_\1
        INC SUMH
E_\1:
        ENDM
        MACRO SHORT             ; a row of five or fewer: one cell, in table \2. Here A is the sum's low half
        LDM \1
        LML M+,#\2
        ADD M+
        JNC E_\1
        STA SUML
        INC SUMH
        LDA SUML
E_\1:
        ENDM
SIXTYFOURS = 38*64
EVEN    = $10101                ; (257, and $10000 so that the difference is not below 0)
        LOOSE
EVAL:   LDM SUML                ; the sum starts at 256 less all the 64s, and half a point for the rounding
        STI #<EVEN-SIXTYFOURS
        STC SUMH,#>EVEN-SIXTYFOURS
        LONG R1
        LONG R2
        LONG R3
        LONG R4
        LONG R5
        LONG R6
        LONG R7
        LONG R8
        LONG C1
        LONG C2
        LONG C3
        LONG C4
        LONG C5
        LONG C6
        LONG C7
        LONG C8
        LONG A2
        LONG A1
        LONG A0
        LONG B1
        LONG B2
        LONG Q2
        LONG Q1
        LONG Q0
        LONG W1
        LONG W2
        LDA SUML
        SHORT A3,T_A3
        SHORT B3,T_A3
        SHORT Q3,T_A3
        SHORT W3,T_A3
        SHORT A4,T_A4
        SHORT B4,T_A4
        SHORT Q4,T_A4
        SHORT W4,T_A4
        SHORT A5,T_A5
        SHORT B5,T_A5
        SHORT Q5,T_A5
        SHORT W5,T_A5
        STA V                   ; quarters of a disc, and 256 is even
        LDA NOISE
        JNZ EVAL5
EVAL1:  LDA SUMH                ; halves, and 128 is even. That is a score, if it is in the byte
        JN  EVAL3
        SUB #2
        JNC EVAL4
        LDA SUMH
        SHR A                   ; (its bit 0 goes to the carry,
        LDA V                   ;   and from there in at the top of the low half)
        SHR A
        SUB #WORST+1            ; never quite as bad, or as good, as a game that is lost or won by all 64
        JC  EVAL3
        ADD #WORST+1
        STA V
        SUB #BEST
        JNC EVAL4
EVAL2:  LDA ME                  ; X's view. Is it O's that is wanted?
        JNN EVAL9
        LDA #0
        SUB V
        STA V
EVAL9:  RET EVAL
        LOOSE
EVAL3:  LDM V
        STI #WORST+1
        JMP EVAL2
        LOOSE
EVAL4:  LDM V
        STI #BEST-1
        JMP EVAL2
; ---- So that two games are not alike, each position in the opening is worth up to three quarters of a disc more: how
;      much depends on the position and on SEED, so it stays the same through one game
        LOOSE
EVAL5:  LDA R4
        ADD C5
        ADD R5
        XOR SEED
        AND NOISE
        ADDS V
        JNC EVAL1
        INC SUMH
        JMP EVAL1

; ============================================================
;  The search
;
;  NODE looks at a position: ME is to move, DEPTH moves are to be looked at, and P_A and P_B say what is worth
;  knowing. P_A, alpha, is what ME is sure of already by some other way. P_B, beta, is where the other
;  side stops it: a position that is worth more to ME than that will never be reached, for the other side has
;  something better earlier on. So as soon as one move is worth beta, the rest need no look.
;
;  Every ply has one byte in each of the pages P_..., and PLY is their place there. Down is PLY + 1, up is PLY - 1.
;  The search is a loop through NODE, NEXTM, GO, DOWN, UP and GOT, and no routine calls itself. It can stop at GO, and
;  all it knows is in RAM.
; ============================================================
WORST   = 1                     ; lost by all 64, or: nothing is sure yet
BEST    = 255
C_NODE  = 40                    ; what a position costs, in 64 steps,
C_LEAF  = 19                    ;   and what a last move does
C_END   = 19                    ; a position in the exact search
        MACRO OFPLY             ; A = this ply's byte in page \1
        LML PLY,#\1
        LDA M+
        ENDM
        MACRO TOPLY             ; and the byte = A
        LML PLY,#\1
        STA M+
        ENDM
        MACRO TICK              ; the time goes on by \1 times 64 steps. To \2 if TL runs over
        LDA #\1
        ADDS TL
        JC  \2
        ENDM

        LOOSE
NODE:   LDA EXACT
        JNZ NODEE
        TICK C_NODE,NODET
NODE1:  LML PLY,#P_BM
        STI #0
        LML PLY,#P_FL
        STI #2
        LML PLY,#P_TM
        STI #0
        LDA EXACT
        JNZ NODEX
NODE2:  CALL PROBE              ; has this position been here before?
        JNZ LEAVE               ;   and all that is wanted is known: V
NODE3:  LML PLY,#P_ST
        STI #1
        JMP NEXTM
        LOOSE
NODEE:  TICK C_END,NODET
        JMP NODE1
; ---- TL ran over: 256 x 64 steps have gone, 2.2 thousandths of a second. Is the time up?
        LOOSE
NODET:  INC TM
        JNZ NODET1
        INC TH
NODET1: LDA MINE
        JZ  NODE1               ; (your time is never up)
        LDA HURRY
        JNZ NODET2
        LDA TM
        SUB LIMM
        LDA TH
        SBB LIMH
        JC  NODE1
NODET2: LDA BESTM               ; without a move it cannot stop
        JZ  NODE1
        JMP TIMEUP

; ---- What to try next. First the move that the table of positions gave, then the two that were good at this ply
;      before: one good move first saves looking at most of the others. Then the chain of empty squares.
        LOOSE
NEXTM:  OFPLY P_ST
        JNZ FIRSTS
CHAIN:  LML S,#NEXT
        LDA M+
        JZ  DRY
        STA S
        CALL FLIPS
        LDA LP
        XOR LB
        JZ  CHAIN
        LDA S                   ; it is a move. Was it among the first?
        LML PLY,#P_TM
        XOR M+
        JZ  AGAIN
        LDA S
        LML PLY,#P_K1
        XOR M+
        JZ  AGAIN
        LDA S
        LML PLY,#P_K2
        XOR M+
        JNZ GO
AGAIN:  LDA LB
        STA LP
        JMP CHAIN
        LOOSE
FIRSTS: JN  PICKM
        STA T
        LML PLY,#P_ST
        INC M+
        LDA T
        XOR #1
        JZ  FIRST1
        XOR #3                  ; (1 XOR 2)
        JZ  FIRST2
        XOR #1                  ; (2 XOR 3)
        JZ  FIRST3
        LML PLY,#P_ST           ; now the chain, from its start
        STI #0
        LDM S
        STI #0
        JMP CHAIN
        LOOSE
FIRST1: OFPLY P_TM
        JMP FIRST4
        LOOSE
FIRST2: OFPLY P_K1
        STA S
        LML PLY,#P_TM
        XOR M+
        JZ  NEXTM
        LDA S
        JMP FIRST4
        LOOSE
FIRST3: OFPLY P_K2
        STA S
        LML PLY,#P_TM
        XOR M+
        JZ  NEXTM
        LDA S
        LML PLY,#P_K1
        XOR M+
        JZ  NEXTM
        LDA S
FIRST4: STA S
        JZ  NEXTM
        LML S,#BOARD            ; it may not be empty now
        LDA M+
        JNZ NEXTM
        CALL FLIPS
        LDA LP
        XOR LB
        JZ  NEXTM

; ---- S is a move, and its discs are on STK. This is where the search stops for a key
GO:     LDA LSR
        AND #1
        JNZ STOPIT
GO1:    LDA S
        TOPLY P_S
        OFPLY P_BM
        JNZ GO2
        LDA S                   ; the first move there is
        TOPLY P_BM
GO2:    LDA EXACT
        JNZ GOEX
        LDA DEPTH
        XOR #1
        JNZ DOWN
        TICK C_LEAF,GO4         ; the last move of the line: how does it look?
GO3:    CALL TURN
        CALL EVAL
        CALL TURN/UNTURN
        LDA LB
        STA LP
        JMP GOT
        LOOSE
GO4:    INC TM
        JNZ GO3
        INC TH
        JMP GO3
        LOOSE
STOPIT: CALL POLL
        LDM STATE
        STI #1
        LDA #0
        RET THINK

; ---- Down to the other side's answer. What this ply has to know afterwards goes into its bytes
        LOOSE
DOWN:   CALL SAVE
        CALL REKEY
        CALL TURN
DOWN1:  CALL UNLINK
        LDA LP
        STA LB
DOWN2:  LDA #0                  ; what we are sure of is where the other side has to stop, and the other way round
        LML PLY,#P_B
        SUB M+
        STA T
        LDA #0
        LML PLY,#P_A
        SUB M+
        STA U
        INC PLY
        LDA T
        TOPLY P_A
        LDA U
        TOPLY P_B
        DEC DEPTH
        LDA ME
        STA OP
        XOR #X+O
        STA ME
        JMP NODE

; ---- No move is left at this ply. Or there never was one?
        LOOSE
DRY:    OFPLY P_BM
        JZ  PASS
        OFPLY P_A
        STA V
        JMP KEEP
; ---- V is what the position is worth to ME. Back up to the move that led here
        LOOSE
LEAVE:  LDA PLY
        XOR #PLY0
        JZ  ROOTED              ; the first position of all: the search is done
        DEC PLY
        INC DEPTH
        LDA ME
        STA OP
        XOR #X+O
        STA ME
        LDA #0
        SUB V
        STA V
        LDA LB
        STA LP
        OFPLY P_LB
        STA LB
        OFPLY P_S
        STA S
        JZ  UPPASS
        CALL RELINK
        LDA EXACT
        JNZ UPEX
        CALL TURN/UNTURN
        CALL OLDKEY
UP1:    LDA LB
        STA LP

; ---- V is what the move S is worth to ME. Is that more than it was sure of?
GOT:    LDA V
        LML PLY,#P_A
        SUB M+
        JCZ NEXTM
        LDA V
        TOPLY P_A
        LDA S
        TOPLY P_BM
        LML PLY,#P_FL
        STI #0
        LDA V                   ; and more than the other side will let it have?
        LML PLY,#P_B
        SUB M+
        JC  NEXTM
        LDA S                   ; Then this move is worth trying first next time
        LML PLY,#P_K1
        XOR M+
        JZ  GOT1
        OFPLY P_K1
        TOPLY P_K2
        LDA S
        TOPLY P_K1
GOT1:   LML PLY,#P_FL
        STI #1
        JMP KEEP

; ---- ME cannot move. If the other side could not either, the game is over. Else it is the other side's turn, and that
;      does not count as a move
        LOOSE
PASS:   LDA PLY
        SUB #1
        LML A,#P_S
        LDA M+
        JZ  ENDED
        LDA #0
        TOPLY P_S
        LDA LB
        TOPLY P_LB
        CALL SAVEKEY
        LDA #255                ; (the key says who is to move)
        XORS KEY1
        INC DEPTH
        LDA #0                  ; the discs, as the other side counts them
        SUB DIFF
        STA DIFF
        JMP DOWN2
        LOOSE
UPPASS: CALL OLDKEY
        DEC DEPTH
        LDA #0
        SUB DIFF
        STA DIFF
        JMP LEAVE
; ---- The end of the game: how many discs more has ME? The empty squares go to the winner
        LOOSE
ENDED:  LDA EXACT
        JNZ ENDED1
        CALL COUNT
ENDED1: LDA DIFF
        JZ  ENDED3
        JN  ENDED2
        ADD EMPTYN
        JMP ENDED3
        LOOSE
ENDED2: SUB EMPTYN
ENDED3: CALL DISCSV
        JMP LEAVE
; ---- V = the score of A discs more
        LOOSE
DISCSV: STA T
        ADD A
        ADD #128
        JNZ DISCS1              ; 64 more would be 256: that is 255. 64 fewer would be 0
        LDA T
        JN  DISCS2
        LDA #BEST
        JMP DISCS1
        LOOSE
DISCS2: LDA #WORST
DISCS1: STA V
        RET DISCSV

; ============================================================
;  The chain of empty squares
;
;  A square that is played is taken out: the one before it and the one after it are joined. The square keeps its own two
;  bytes, though, and those still say where it was. So to put it back needs nothing else.
; ============================================================
        LOOSE
UNLINK: LML S,#PREV
        LDA M+
        STA T
        LML S,#NEXT
        LDA M+
        STA U
        LML T,#NEXT
        STA M+
        LDA T
        LML U,#PREV
        STA M+
        DEC EMPTYN
        RET UNLINK
        LOOSE
RELINK: LML S,#PREV
        LDA M+
        STA T
        LML S,#NEXT
        LDA M+
        STA U
        LDA S
        LML T,#NEXT
        STA M+
        LDA S
        LML U,#PREV
        STA M+
        INC EMPTYN
        RET RELINK

; ============================================================
;  The table of positions
;
;  One position is reached by many ways, and each depth begins with all that the last one saw. So what a position was
;  worth is kept, and above all which move was best there: that one is tried first the next time.
;
;  A position's key is four bytes. Every square has a random number for an X on it and another for an O, and the key is all
;  of those XORed together. So a move changes the key by a few XORs, whatever else is on the board. Z1 to Z4 have at
;  a square's place what turning its disc changes, and 8 further on what an O put there does.
;  KEY1 and half of KEY2 say where in the table it goes. KEY3 and KEY4 are kept there, to see if it is
;  still the same position: one time in 65,536 another one looks like it. Then the score is wrong, but the move is still
;  tried like any other.
; ============================================================
        MACRO SEENAT            ; MAR = the position's byte in the block TTH points to
        LDA KEY1+
        LMP
        ENDM
        MACRO BLOCK             ; and on to another block, \1 further
        LDA #<\1*16
        ADDS TTH
        ENDM
        LOOSE
PROBE:  LDA KEY2
        AND #15
        ADD #SEEN
        STA TTH
        SEENAT
        LDA M+
        XOR KEY3
        JNZ PROBE9
        BLOCK 1
        SEENAT
        LDA M+
        XOR KEY4
        JNZ PROBE9
        BLOCK 1
        SEENAT                  ; how deep it was looked at, and what the score means
        LDA M+
        STA T
        BLOCK 2
        SEENAT
        LDA M+
        TOPLY P_TM
        LDA PLY                 ; (the first position has to give a move, so it is always looked at)
        XOR #PLY0
        JZ  PROBE9
        CALL WHAT
        XOR T
        STA T                   ; 0, 1 or 2 if it was looked at as deep as is wanted now
        SUB #3
        JNC PROBE9
        BLOCK -1
        SEENAT
        LDA M+
        STA V
        LDA T
        JZ  PROBE8              ; 0: just so much
        XOR #1
        JNZ PROBE2
        LDA V                   ; 1: at least so much. That will do if it is beta
        LML PLY,#P_B
        SUB M+
        JC  PROBE9
PROBE8: LDA #1
        RET PROBE
        LOOSE
PROBE2: LML PLY,#P_A            ; 2: at most so much. That will do if it is no more than alpha
        LDA M+
        SUB V
        JNC PROBE8
PROBE9: LDA #0
        RET PROBE
; ---- A = how deep this position is to be looked at, times 4, and $80 in the exact search
        LOOSE
WHAT:   LDA DEPTH
        ADD A
        ADD A
        OR  EXACT
        RET WHAT
; ---- keep what was found: V, P_BM, and P_FL. Then up
        LOOSE
KEEP:   LDA EXACT
        JZ  KEEP1
        LDA DEPTH
        SUB #SMALL
        JC  LEAVE
KEEP1:  LDA KEY2                ; To store something at an address that is worked out takes a trick, for A cannot
        AND #15                 ;   hold the low half and the byte at once. The page is left in PARK, at the same low
        ADD #SEEN               ;   half, and LMH M+ fetches it from there
        LML KEY1,#PARK
        STA M+
        STA TTH
        LDA KEY3
        CALL KEEPA
        LDA KEY4
        CALL KEEPA
        CALL WHAT
        LML PLY,#P_FL
        OR  M+
        CALL KEEPA
        LDA V
        CALL KEEPA
        OFPLY P_BM
        LML KEY1,#PARK
        LMH M+
        STA M+
        JMP LEAVE
        LOOSE
KEEPA:  LML KEY1,#PARK          ; A goes into this block, and PARK is the next one's page
        LMH M+
        STA M+
        BLOCK 1
        LML KEY1,#PARK
        STA M+
        RET KEEPA
; ---- what a ply has to know when its move comes back
        LOOSE
SAVE:   LDA LB
        TOPLY P_LB
        CALL SAVEKEY
        RET SAVE
        LOOSE
SAVEKEY: LDA KEY1
        TOPLY P_KEY1
        LDA KEY2
        TOPLY P_KEY2
        LDA KEY3
        TOPLY P_KEY3
        LDA KEY4
        TOPLY P_KEY4
        RET SAVEKEY
        LOOSE
OLDKEY: OFPLY P_KEY1
        STA KEY1
        OFPLY P_KEY2
        STA KEY2
        OFPLY P_KEY3
        STA KEY3
        OFPLY P_KEY4
        STA KEY4
        RET OLDKEY
; ---- the key after the move S: each disc that turns, and the new one
        MACRO XORKEY            ; the four random bytes at the place \1
        LML \1,#Z1
        LDA M+
        XORS KEY1
        LML \1,#Z2
        LDA M+
        XORS KEY2
        LML \1,#Z3
        LDA M+
        XORS KEY3
        LML \1,#Z4
        LDA M+
        XORS KEY4
        ENDM
        LOOSE
REKEY:  LDA LB
        STA I
REKEY1: LML I,#STK
        LDA M+
        STA T
        XORKEY T
        INC I
        XOR LP
        JNZ REKEY1
        LDA S
        ADD #8
        STA T
        XORKEY T
        LDA ME
        JN  REKEY2
        XORKEY S                ; (an X is an O that was turned)
REKEY2: LDA #255                ; and the other side is to move
        XORS KEY1
        RET REKEY

; ============================================================
;  The search to the end of the game
;
;  With few squares left it can look at every way the game can end. Then nothing has to be judged: DIFF says how many
;  discs more ME has, and a move changes it by twice the discs it turns and one. The rows are left alone, and
;  so a move costs a third of what it does above. DEPTH is how many squares are empty.
; ============================================================
        LOOSE
NODEX:  LDA DEPTH
        JZ  ENDED               ; the board is full
        SUB #1
        JZ  LASTSQ
        SUB #SMALL-1
        JC  NODE3
        CALL PROBE
        JNZ LEAVE
        LDA DEPTH
        SUB #SORT
        JC  NODE3
        LDA PLY                 ; (LISTS has room for 16 plies)
        SUB #PLY0+16
        JNC NODE3
; ---- With many squares empty it pays to look first at how many answers each move leaves the other side. The one that leaves
;      fewest goes first: it is often the best, and what comes after it is soon seen, for there is little to try. A corner
;      counts as if it left five fewer. All that is written here is taken back, so that a key does not find it half done.
;      The rows are not needed in this search, so their registers are free: D1 is the move, D3 an answer, D9 the place in the list
BYANSW: LDA PLY
        ADD A
        ADD A
        ADD A
        ADD A
        STA D9
        LML PLY,#P_N
        STI #0
        LDM D1
        STI #0
BYAN1:  LML D1,#NEXT
        LDA M+
        JZ  BYAN9
        STA D1
        STA S
        CALL FLIPS
        LDA LP
        XOR LB
        JZ  BYAN1
        LDA DEPTH               ; what this costs: some 256 steps for each empty square
        ADD A
        ADD A
        ADDS TL
        JNC BYAN2
        INC TM
        JNZ BYAN2
        INC TH
BYAN2:  LDM COL                 ; how many answers. 8, so that a corner is not below 0
        STI #8
        LDM D3
        STI #0
        LDA LP
        STA D27                 ; (behind these discs FLIPS can write its own)
        CALL ONLYBD             ; the discs on the board alone
        LDA ME
        LML D1,#BOARD
        STA M+
        LDA #X+O
        XORS ME
BYAN3:  LML D3,#NEXT
        LDA M+
        JZ  BYAN4
        STA D3
        STA S
        XOR D1
        JZ  BYAN3
        CALL FLIPS
        LDA LP
        XOR D27
        JZ  BYAN3
        LDA D27
        STA LP
        INC COL
        JMP BYAN3
        LOOSE
BYAN4:  CALL ONLYBD             ; (ME is the other side now: this turns them back)
        LML D1,#BOARD
        STI #0
        LDA #X+O
        XORS ME
        LDA LB
        STA LP
        LDA D1
        AND #$66                ; 1 and 8 are the only digits without a 2 and a 4 in them
        JNZ BYAN5
        LDA #<0-5
        ADDS COL
BYAN5:  LDA D1                  ; the move that the table of positions gave is the first of all
        LML PLY,#P_TM
        XOR M+
        JNZ BYAN6
        STA COL
BYAN6:  LDA COL
        LML D9,#LISTC
        STA M+
        LDA D1
        LML D9,#LISTS
        STA M+
        INC D9
        LML PLY,#P_N
        INC M+
        JMP BYAN1
        LOOSE
BYAN9:  LML PLY,#P_ST
        STI #$80
        JMP NEXTM
; ---- and the move that leaves the fewest answers of those that are not tried yet
        LOOSE
PICKM:  LDM U                   ; the fewest
        STI #255
        OFPLY P_N
        JZ  DRY
        STA T
        LDA PLY
        ADD A
        ADD A
        ADD A
        ADD A
        STA I
PICKM1: LML I,#LISTC
        LDA M+
        SUB U
        JNC PICKM2
        ADDS U
        LDA I
        STA D9
PICKM2: INC I
        DEC T
        JNZ PICKM1
        LDA U
        XOR #255
        JZ  DRY
        LML D9,#LISTC
        STI #255                ; tried
        LML D9,#LISTS
        LDA M+
        STA S
        CALL FLIPS
        JMP GO
; ---- the discs from LB to LP on STK go to ME, on the board alone
        LOOSE
ONLYBD: LDA LB
        STA I
ONLYB1: LDA ME
        LML I,#STK
        LML M+,#BOARD
        STA M+
        INC I
        XOR D27
        JNZ ONLYB1
        RET ONLYBD
; ---- One empty square: nothing is put down, only counted. Nearly half of all positions are here
        LOOSE
LASTSQ: LML #0,#NEXT
        LDA M+
        STA S
        CALL FLIPS
        LDA LP
        SUB LB
        JZ  LAST2
        ADD A
        ADD #1
        ADD DIFF
        JMP LAST5
        LOOSE
LAST2:  LDA #X+O                ; not for ME. For the other side?
        XORS ME
        CALL FLIPS
        LDA #X+O
        XORS ME
        LDA LP
        SUB LB
        JZ  LAST4
        ADD A
        ADD #1
        STA T
        LDA DIFF
        SUB T
        JMP LAST5
        LOOSE
LAST4:  LDA DIFF                ; for nobody: the square goes to the winner
        JZ  LAST5
        JN  LAST41
        ADD #1
        JMP LAST5
        LOOSE
LAST41: SUB #1
LAST5:  CALL DISCSV
        LDA LB
        STA LP
        JMP LEAVE
        LOOSE
GOEX:   LDA DEPTH
        SUB #SMALL+1
        JC  GOEX2
        CALL SAVE
        CALL REKEY
        JMP GOEX3
        LOOSE
GOEX2:  LDA LB
        TOPLY P_LB
GOEX3:  LDA DIFF
        TOPLY P_DF
        LDA LB                  ; the discs on the board alone
        STA I
GOEX4:  LDA ME
        LML I,#STK
        LML M+,#BOARD
        STA M+
        INC I
        XOR LP
        JNZ GOEX4
        LDA ME
        LML S,#BOARD
        STA M+
        LDA LP                  ; ME has 2 for each disc that turned and 1 for the new one more. The other side sees less that
        SUB LB
        ADD A
        ADD #1
        ADDS DIFF
        LDA #0
        SUB DIFF
        STA DIFF
        JMP DOWN1
        LOOSE
UPEX:   OFPLY P_DF
        STA DIFF
        LDA LB
        STA I
UPEX1:  LDA OP
        LML I,#STK
        LML M+,#BOARD
        STA M+
        INC I
        XOR LP
        JNZ UPEX1
        LML S,#BOARD
        STI #0
        LDA DEPTH
        SUB #SMALL+1
        JC  UP1
        CALL OLDKEY
        JMP UP1

; ============================================================
;  What to look at, and for how long
;
;  A search to depth 1, then 2, then 3, and so on, and when the time is over the last one that was finished counts. That
;  sounds like a waste, and is none: each depth takes some three times as long as the one before it, and what
;  that one left in the table of positions makes this one faster than it would be alone.
;
;  Its own move: until LEVEL's time is over. On your time it looks for an answer to each of your moves (YOURS).
;
;  ID is the depth. 100 is the end of the game, asking only who wins, for that is much faster. 101 is the
;  end again, now by how much. 102: nothing is left to find out.
; ============================================================
        LOOSE
THINK:  LDA STATE
        JZ  THINK1
        LDM STATE
        STI #0
        JMP GO
        LOOSE
THINK1: LDA MINE
        JZ  YOURS
OWN:    LDA NMOVES              ; one move only: no need to think
        XOR #1
        JNZ OWN1
        LML #0,#MOVES
        LDA M+
        STA BESTM
        JMP FOUND
        LOOSE
OWN1:   LDA BESTM
        JZ  OWN2                ; it has nothing yet
        LDA HURRY
        JNZ FOUND
        LDA FULL
        XOR #102
        JZ  FOUND
        LDA TM                  ; more than half of the time is gone: another depth would not come to an end
        ADD A
        STA T
        LDA TH
        ADC A
        STA U
        JC  FOUND
        LDA T
        SUB LIMM
        LDA U
        SBB LIMH
        JNC FOUND
OWN2:   CALL SETUP
        LDA FULL
        STA ID
        CALL NEXTID
        LDA ID
        SUB #100
        JNC START
        LDA ID
        CALL DEEP
        LDA RIN                 ; (whoever writes also takes keys in, and GO would not see those: it looks at the UART)
        XOR ROUT
        JZ  START
CAME:   LDA #0                  ; so back with it. Nothing has begun yet: THINK comes by here again
        RET THINK
        LOOSE
FOUND:  LDA #1
        RET THINK
; ---- the time is over in the middle of a depth. If the first position has found a move already, that is no worse
;      than the last depth's, for that one was tried first
        LOOSE
TIMEUP: LML #PLY0,#P_FL
        LDA M+
        JNZ FOUND
        LML #PLY0,#P_BM
        LDA M+
        STA BESTM
        JMP FOUND
; ---- the next ID. EMPTYN is how many squares are empty in the first position
        LOOSE
NEXTID: LDA ID
        SUB #100
        JNC NEXTI1
        INC ID
        SUB EMPTYN              ; as deep as there are squares: that is the end
        JNC NEXTI2
        LDA ID
        SUB #5                  ; and with few squares left it goes to the end after depth 4
        JC  NEXTI9
        LML LEVEL,#ENDS
        LDA M+
        SUB EMPTYN
        JC  NEXTI9
NEXTI2: LDM ID
        STI #100
        RET NEXTID
        LOOSE
NEXTI1: INC ID
NEXTI9: RET NEXTID
; ---- begin: the first position is set up, ID says how deep
        LOOSE
START:  STC PLY,#PLY0
        LML #PLY0-1,#P_S        ; (the move before the first position was no pass)
        STI #$FF
        LDA ID
        SUB #100
        JNC START2
        LDM EXACT
        STI #0
        LDA ID
        STA DEPTH
START1: LML #PLY0,#P_A
        STI #WORST
START4: LML #PLY0,#P_B
        STI #BEST
        JMP NODE
        LOOSE
START2: STA T
        LDM EXACT
        STI #$80
        LDA EMPTYN
        STA DEPTH
        CALL COUNT
        LDA T
        JNZ START3
        LML #PLY0,#P_A          ; 100: is it more than even, or less?
        STI #127
        LML #PLY0,#P_B
        STI #129
        JMP NODE
        LOOSE
START3: LDA ROOTV               ; 101: by how much? ROOTV is what 100 said
        JN  START5
        LML #PLY0,#P_B
        STI #128
        LML #PLY0,#P_A
        STI #WORST
        JMP NODE
        LOOSE
START5: LML #PLY0,#P_A
        STI #128
        JMP START4
; ---- the first position is done: V is its score
        LOOSE
ROOTED: LDA V
        STA ROOTV
        LML #PLY0,#P_BM
        LDA M+
        STA ROOTM
        LDA ID                  ; who wins is known, and it is nobody; or it is known by how much: that is all
        XOR #101
        JZ  ROOTE1
        XOR #101
        XOR #100
        JNZ ROOTE2
        LDA V
        XOR #128
        JNZ ROOTE2
ROOTE1: LDM ID
        STI #102
ROOTE2: LDA MINE
        JZ  YOURS1
        LDA ROOTM
        STA BESTM
        LDA ID
        STA FULL
        JMP OWN

; ---- On your time. For each of your moves the bytes R_... say how deep an answer has been looked for, and which. The
;      one that is looked at next is the one that was looked at least. But your likeliest move, GUESS, is
;      kept two deeper than the others: one guess that is right is worth more than twenty that are not
        LOOSE
YOURS1: LDA ID
        LML PICK,#R_DEP
        STA M+
        LDA ROOTM
        LML PICK,#R_MOV
        STA M+
        LDA ROOTV
        LML PICK,#R_SCO
        STA M+
        LDA TM
        LML PICK,#R_TM
        STA M+
        LDA TH
        LML PICK,#R_TH
        STA M+
YOURS:  LDM CNT                 ; which of your moves leaves me the least? I = the least so far
        STI #0
        LDM I
        STI #255
YOURS2: LML CNT,#MOVES
        LDA M+
        STA S
        LML S,#R_SCO
        LDA M+
        SUB I
        JNC YOURS3
        ADDS I                  ; (R_SCO - I + I)
        LDA S
        STA GUESS
YOURS3: INC CNT
        XOR NMOVES
        JNZ YOURS2
        LDM CNT                 ; and which was looked at least?
        STI #0
        LDM I
        STI #102
        LDM MIND
        STI #102
        LDM PICK
        STI #0
YOURS4: LML CNT,#MOVES
        LDA M+
        STA S
        LML S,#R_DEP
        LDA M+
        STA T
        SUB MIND
        JNC YOURS5
        LDA T
        STA MIND
YOURS5: LDA T
        SUB #102
        JZ  YOURS8              ; (nothing is left to find there)
        LDA S
        XOR GUESS
        JNZ YOURS6
        LDA T
        SUB #2
        JNC YOURS7
        LDA #0
YOURS7: STA T
YOURS6: LDA T
        SUB I
        JNC YOURS8
        LDA T
        STA I
        LDA S
        STA PICK
YOURS8: INC CNT
        XOR NMOVES
        JNZ YOURS4
        LDA PICK
        JZ  FOUND
        LDA MIND                ; "Thinking: depth n": so deep it has looked after each of your moves
        SUB #100
        JNC YOUR10
        LDA MIND
        XOR SHOWND
        JZ  YOUR10
        LDA MIND
        STA SHOWND
        CALL DEEP
        LDA RIN
        XOR ROUT
        JNZ CAME
YOUR10: LDA PICK                ; the position after that move: it goes to the end of the list for a moment
        LML HN,#HIST
        STA M+
        INC HN
        CALL SETUP
        DEC HN
        LML PICK,#R_DEP
        LDA M+
        STA ID
        LML PICK,#R_SCO
        LDA M+
        STA ROOTV
        LML PICK,#R_TM
        LDA M+
        STA TM
        LML PICK,#R_TH
        LDA M+
        STA TH
        CALL NEXTID
        JMP START

; ============================================================
;  The first position: the game's moves, played from the start
;
;  The game is kept as the list of its moves and as nothing else. To take a move back is to make the list
;  shorter. And the search can do to the board what it likes, for whoever wants to know how the game stands plays it
;  through again: that takes some thousandths of a second.
; ============================================================
        LOOSE
SETUP:  LDM I
        STI #0
SETUP1: LML I,#BOARD
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        LDA #8
        ADDS I
        XOR #$A0
        JNZ SETUP1
        LDM R1                  ; every square empty: each counts 1. That is 1+3+9+27+81 and, for eight squares, 1+3+9 pages
        BYTES 121,T_R1+13,121,T_R2+13,121,T_R3+13,121,T_R4+13,121,T_R4+13,121,T_R3+13,121,T_R2+13,121,T_R1+13
        BYTES 121,T_R1+13,121,T_R2+13,121,T_R3+13,121,T_R4+13,121,T_R4+13,121,T_R3+13,121,T_R2+13,121,T_R1+13
        BYTES 121,T_A2+1,121,T_A1+4,121,T_A0+13,121,T_A1+4,121,T_A2+1
        BYTES 121,T_A2+1,121,T_A1+4,121,T_A0+13,121,T_A1+4,121,T_A2+1
        BYTES 121,40,13,121,40,13,121,40,13,121,40,13
        LDM I                   ; the chain of empty squares, in the order of ORDER
        STI #0
        LDM T
        STI #0
SETUP2: LML I,#ORDER
        LDA M+
        STA S
        LML T,#NEXT
        STA M+
        LDA T
        LML S,#PREV
        STA M+
        LDA S
        STA T
        INC I
        XOR #61
        JNZ SETUP2              ; (the 61st is a 0: the end, joined to the start)
        STC EMPTYN,#64          ; the four discs in the middle
        LDM ME
        STI #O
        STI #X
        STC S,#$44
        CALL TURN/PUTONE
        STC S,#$55
        CALL TURN/PUTONE
        CALL SWAP
        STC S,#$45
        CALL TURN/PUTONE
        STC S,#$54
        CALL TURN/PUTONE
        STC EMPTYN,#60
        STC CNT2,#0             ; X begins. Now the moves
SETUP3: LDM LP
        STI #0
        LDM LB
        STI #0
        LDA CNT2
        XOR HN
        JZ  SETUP5
        LML CNT2,#HIST
        LDA M+
        STA S
        XOR #1
        JZ  SETUP4              ; a pass
        CALL FLIPS
        CALL TURN
        CALL UNLINK
SETUP4: CALL SWAP
        INC CNT2
        JMP SETUP3
; ---- and the key of the position
        LOOSE
SETUP5: LDA #0
        STA KEY1
        STA KEY2
        STA KEY3
        STA KEY4
        STC S,#$11
SETUP6: LML S,#BOARD
        LDA M+
        JZ  SETUP8
        JN  SETUP7
        XORKEY S
SETUP7: LDA S
        ADD #8
        STA T
        XORKEY T
SETUP8: INC S
        XOR #$89
        JNZ SETUP6
        LDA ME
        JNN SETUP9
        LDA #255
        XORS KEY1
SETUP9: RET SETUP
        LOOSE
SWAP:   LDA ME
        STA OP
        XOR #X+O
        STA ME
        RET SWAP
        LOOSE
PUTONE: LDM BK
        STI #0
        JMP TPLACE
; ---- DIFF = how many discs more ME has
        LOOSE
COUNT:  LDM DIFF
        STI #0
        LDM I
        STI #$11
COUNT1: LML I,#BOARD
        LDA M+
        JZ  COUNT3
        XOR ME
        JZ  COUNT2
        DEC DIFF
        JMP COUNT3
        LOOSE
COUNT2: INC DIFF
COUNT3: INC I
        XOR #$89
        JNZ COUNT1
        RET COUNT

; ============================================================
;  The game
; ============================================================
; ---- A move was made, or taken back: how do things stand?
        LOOSE
TURNUP: CALL SETUP
        LDA ME
        STA STM
        CALL LISTM
        LDA NMOVES
        JNZ TURNU2
        CALL SWAP               ; no move for this side. Has the other one any?
        CALL LISTM
        LDA NMOVES
        JZ  GAMEOV
        LML HN,#HIST            ; yes: so this side passes
        STI #1
        INC HN
        LDA AUTO
        JNZ TURNUP
        LDA STM
        XOR YOU
        JNZ TURNU1
        TELL M_YOUPASS
        JMP TURNUP
        LOOSE
TURNU1: TELL M_IPASS
        JMP TURNUP
        LOOSE
TURNU2: STC OVER,#0
        STC MINE,#1
        LDA AUTO
        JNZ TURNU3
        LDA STM
        XOR YOU
        JNZ TURNU3
        STC MINE,#0
TURNU3: CALL PICTURE
        LDM STATE
        STI #0
        LDM HURRY
        STI #0
        STC BUSY,#1
        STC NOISE,#3
        LDA HN
        SUB #12
        JC  TURNU4
        STC NOISE,#0
TURNU4: CALL LIMITS
        LDA MINE
        JNZ LOOP                ; its own move: FULL, BESTM and the time were set by whoever came here
        STC SHOWND,#0           ; yours: nothing has been looked at yet
        LDM CNT
        STI #0
TURNU5: LML CNT,#MOVES
        LDA M+
        STA S
        LML S,#R_DEP
        STI #0
        LML S,#R_SCO
        STI #128
        LML S,#R_TM
        STI #0
        LML S,#R_TH
        STI #0
        INC CNT
        XOR NMOVES
        JNZ TURNU5
        JMP LOOP
; ---- the search for its own move starts from nothing. And at the start of a game the time that went by until now, which
;      nobody can know, says how this game will differ from all others
        LOOSE
FRESH:  LDA HN
        JNZ FRESH1
        LDA DICE
        ADD TL
        XOR TM
        STA SEED
        CALL FORGET
FRESH1: LDM FULL
        STI #0
        LDM BESTM
        STI #0
        LDM TM
        STI #0
        STI #0                  ; (TH)
        RET FRESH
; ---- MOVES and LEGAL: all moves for ME. NMOVES of them
        LOOSE
LISTM:  STC NMOVES,#0
        STC S,#$11
LISTM1: LML S,#LEGAL
        STI #0
        LML S,#BOARD
        LDA M+
        JNZ LISTM2
        CALL FLIPS
        LDA LP
        JZ  LISTM2
        LDM LP
        STI #0
        LML S,#LEGAL
        STI #1
        LDA S
        LML NMOVES,#MOVES
        STA M+
        INC NMOVES
LISTM2: INC S                   ; (columns 0 and 9 are empty too, but nothing ever turns from there)
        AND #15
        XOR #9
        JNZ LISTM1
        LDA #8
        ADDS S
        XOR #$91
        JNZ LISTM1
        RET LISTM
; ---- nobody can move
        LOOSE
GAMEOV: CALL SWAP
        STC NMOVES,#0
        STC OVER,#1
        STC BUSY,#0
        STC MINE,#0
        CALL PICTURE
        ROW SAYROW
        LDA YOU
        STA ME
        CALL COUNT
        SAY M_OVER
        LDA DIFF
        JZ  GAMEO3
        LDA AUTO
        JNZ GAMEO5
        LDA DIFF
        JN  GAMEO2
        SAY M_YOUWIN
        JMP GAMEO4
        LOOSE
GAMEO5: LDA NX_                 ; it played itself
        SUB NO_
        JC  GAMEO6
        SEND1 'X'
        JMP GAMEO7
        LOOSE
GAMEO6: SEND1 'O'
GAMEO7: SAY M_WINS
        JMP GAMEO4
        LOOSE
GAMEO2: SAY M_IWIN
        JMP GAMEO4
        LOOSE
GAMEO3: SAY M_DRAW
GAMEO4: CALL EOL
        STC AUTO,#0
        ROW DEEPROW
        CALL EOL
        CALL HOME
        JMP LOOP
; ---- THINK is done
        LOOSE
G_DONE: LDA MINE
        JNZ MYMOVE
        STC BUSY,#0
        CALL SAYRDY
        JMP LOOP
        LOOSE
MYMOVE: LDA BESTM
        LML HN,#HIST
        STA M+
        INC HN
        ROW SAYROW
        LDA STM                 ; "X plays d3"
        JN  MYMOV1
        LDA #'X'
        JMP MYMOV2
        LOOSE
MYMOV1: LDA #'O'
MYMOV2: CALL TX
        SAY M_PLAYS
        LDA BESTM
        AND #15
        ADD #'a'-1
        CALL TX
        LDA BESTM
        CALL ROWDIG
        CALL TX
        CALL EOL
        CALL FRESH
        JMP TURNUP
        LOOSE
ROWDIG: AND #$F0                ; A = the digit of a square's row
        ADD #0
        SHR A
        SHR A
        SHR A
        SHR A
        ADD #'0'
        RET ROWDIG
; ---- Enter: is what you typed a move?
        LOOSE
G_LINE: LDA OVER                ; (A search may be waiting, and goes on if this is no move. So only cells that it does not
        JNZ G_LIN8              ;   need are used until that is clear)
        LDA MINE
        JNZ NOTNOW
        LDA FLDN
        XOR #2
        JNZ G_LIN8
        LML #FLD,#FLDPG
        LDA M+
        SUB #'a'-1
        STA CNT
        LML #FLD+1,#FLDPG
        LDA M+
        SUB #'1'
        SUB #8
        JNC G_LIN8
        ADD #9                  ; the row, 1 to 8
        ADD A
        ADD A
        ADD A
        ADD A
        ADD CNT
        STA CNT2
        LML CNT2,#LEGAL
        LDA M+
        JZ  G_LIN8
        LDA CNT2
        STA S
        LML S,#R_MOV            ; what was found on your time
        LDA M+
        STA BESTM
        LML S,#R_SCO
        LDA M+
        STA ROOTV
        LML S,#R_DEP
        LDA M+
        STA FULL
        LDA HN
        JZ  G_LIN1
        LDA FULL
        JNZ G_LIN2
G_LIN1: CALL FRESH
        JMP G_LIN3
        LOOSE
G_LIN2: LML S,#R_TM
        LDA M+
        STA TM
        LML S,#R_TH
        LDA M+
        STA TH
G_LIN3: LDA S
        LML HN,#HIST
        STA M+
        INC HN
        ROW SAYROW
        CALL EOL
        CALL PROMPT
        JMP TURNUP
        LOOSE
G_LIN8: TELL M_NOMOVE
        CALL PROMPT
        JMP LOOP
; ---- the one command that only Reversi has
        LOOSE
G_MORE: LDA CH
        XOR #'M'
        JNZ LOOP
G_MARK: LDA #1
        XORS MARKS
        CALL MARKIT
        CALL SHOW
        CALL HOME
        JMP LOOP
; ---- back to your last move: take moves away until one of yours is gone
        LOOSE
G_BACK: LDA HN
        JZ  LOOP
G_BAC1: DEC HN
        LML HN,#HIST
        LDA M+
        XOR #1
        JZ  G_BAC1              ; (a pass. The first move is never one)
        CALL SETUP
        LDA ME
        XOR YOU
        JZ  G_BAC2
        LDA HN
        JNZ G_BAC1
G_BAC2: ROW SAYROW
        CALL EOL
        CALL PROMPT
        CALL FRESH
        JMP TURNUP

; ---- the discs as the screen should have them, and how many there are
        LOOSE
PICTURE: LDA HN                 ; the last move that was not a pass
        STA CNT
        STC LASTM,#0
PICT0:  LDA CNT
        JZ  PICT1
        DEC CNT
        LML CNT,#HIST
        LDA M+
        STA LASTM
        XOR #1
        JZ  PICT0
PICT1:  STC CNT,#0
        STC S,#$11
        LDM NX_
        STI #0
        STI #0                  ; (NO_)
PICT2:  LML S,#BOARD
        LDA M+
        JZ  PICT4
        JN  PICT3
        INC NX_
        LDA #LIGHT+1            ; X is dark on light
        JMP PICT4
        LOOSE
PICT3:  INC NO_
        LDA #2
PICT4:  STA T
        LDA S
        XOR LASTM
        JNZ PICT5
        LDA #MARK
        ADDS T
PICT5:  LDA T
        LML CNT,#FLDPG
        STA M+
        INC S
        INC CNT
        AND #7
        JNZ PICT2
        LDA #8
        ADDS S
        LDA CNT
        XOR #64
        JNZ PICT2
        CALL MARKIT
        CALL SHOW
        BESIDE 7
        SAY M_X
        LDA NX_
        CALL NUM
        SAY M_O
        LDA NO_
        CALL NUM
        CALL EOL
        CALL HOME
        RET PICTURE
; ---- the marks on the empty squares: a dot where you may go. (The search goes on afterwards, so none of its cells
;      are used, and BOARD, which is the search's, is not looked at)
        LOOSE
MARKIT: STC PLC,#0
MARKI1: LML PLC,#FLDPG
        LDA M+
        JZ  MARKI2
        XOR #3
        JNZ MARKI5              ; a disc
MARKI2: STC WAS,#0
        LDA MARKS
        JZ  MARKI4
        LDA MINE
        OR  OVER
        JNZ MARKI4
        LDA PLC                 ; the place, 0 to 63, as a square: row and column from 1
        AND #$38
        ADD PLC
        ADD #$11
        LML A,#LEGAL
        LDA M+
        JZ  MARKI4
        STC WAS,#3
MARKI4: LDA WAS
        LML PLC,#FLDPG
        STA M+
MARKI5: INC PLC
        XOR #64
        JNZ MARKI1
        RET MARKIT
        LOOSE
NEWGAM: LDM HN
        STI #0
        LDM AUTO
        STI #0
        LDM OVER
        STI #0
        CALL FRESH
        ROW SAYROW
        CALL EOL
        CALL PROMPT
        JMP TURNUP
; ---- Empty the table of positions: what it says of the last game's positions had another SEED in it
        LOOSE
FORGET: LDM U
        STI #SEEN
        LDM T
        STI #80
        CALL ZERO
        RET FORGET
; ============================================================
;  Power on: the texts, the tables
; ============================================================
        LOOSE
COLD:   CALL TEXTS
        AT   GTXT+$140
M_TITLE = HERE
        TEXT "R E V E R S I\0"
M_K1    = HERE
        TEXT "d3 Enter: your move\0"
M_K6    = HERE
        TEXT "M: marks\0"
M_X     = HERE
        TEXT "X \0"
M_O     = HERE
        TEXT "   O \0"
M_YOUPASS = HERE
        TEXT "You have no move, so I go again.\0"
M_IPASS = HERE
        TEXT "I have no move: you go again.\0"
M_OVER  = HERE
        TEXT "The game is over: \0"
M_YOUWIN = HERE
        TEXT "you win.\0"
M_WINS  = HERE
        TEXT " wins.\0"
M_IWIN  = HERE
        TEXT "I win.\0"
M_DRAW  = HERE
        TEXT "a draw.\0"
M_ONE   = HERE
        TEXT "X\0"
M_TWO   = HERE
        TEXT "O\0"
        JMP COLD3
        LOOSE
COLD3:  LML #1,#ENDS            ; by level: with how many empty squares it goes to the end
        BYTES 12,13,14,16
        LML #0,#KINDS
        TEXT " XO."
        AT   ORDER*256
        BYTES $11,$18,$81,$88,$13,$16,$31,$38,$61,$68,$83,$86,$33,$36,$63,$66
        BYTES $14,$15,$41,$48,$51,$58,$84,$85,$34,$35,$43,$46,$53,$56,$64,$65
        BYTES $23,$26,$32,$37,$62,$67,$73,$76,$24,$25,$42,$47,$52,$57,$74,$75
        BYTES $12,$17,$21,$28,$71,$78,$82,$87,$22,$27,$72,$77,0
        JMP COLD2
        LOOSE
COLD2:          LDM RANK1
        STI #'1'
        STI #1
        STI #'a'
        STI #1
        STC SHADE,#' '
        LDM YOU
        STI #X
        STI #1                  ; (LEVEL)
        STI #0                  ; (AUTO)
        STI #1                  ; (MARKS)
        CALL FRAME
        CALL PANEL
        CALL KEYS
        CALL JUNK               ; (these two take a second. The board stands there already)
        CALL UNPACK
        JMP NEWGAM
; ---- four pages of junk for the keys
        MACRO TOJUNK
        CALL STIR
        LML I,#\1
        STA M+
        ENDM
        LOOSE
JUNK:   CALL SEEDS
        STC I,#0
JUNK1:  TOJUNK Z1
        TOJUNK Z2
        TOJUNK Z3
        TOJUNK Z4
        INC I
        XOR #$98                ; (from $A0 on the pages hold the plies' bytes)
        JNZ JUNK1
        RET JUNK

; ============================================================
;  Unpacking the tables of the rows
;
;  rows.asm has 7,431 numbers of five bits, and the tables have 32,805 bytes. For a row read from the other end is worth
;  the same, and with X and O changed it is worth as much to the other side. So of four such patterns only the
;  first is in the ROM, first by its number. That makes the order simple: go through all patterns by number, and
;  if the table is still empty there, the next number of the ROM is for it, and for the three others too.
;
;  DIGS has the pattern's squares, each 0, 1 or 2, and counts up like a clock: that is what its number is in base 3. Two
;  tables are for rows through the middle, and the middle is never empty: those patterns are left out.
;
;  A number is 16 more than it is, times its table's step, in eighths of a disc. The table has quarters, and 64 more.
; ============================================================
UB      = D1            ; the table's first page,
UPAGES  = D3            ;   how many pages it has,
UMAX    = D9            ;   its last low byte,
ULEN    = D27           ;   how many squares its rows have,
UMID    = D81           ;   and 2 if it is for the middle, else 1
UL      = ME            ; the pattern's number: its low half,
UH      = OP            ;   and its page, from 0
VL      = LP            ; the same of the other end's
VH      = S
PHASE   = KEY1          ; which of the three numbers in PTR's two bytes is next
        MACRO TABLE             ; one table: \1 is its step. What it is like comes after this
        STC STEP,#\1
        CALL UNP
        ENDM
        LOOSE
UNPACK: STC U,#P_K1             ; no move was good yet: junk there would be taken for one
        STC T,#2
        CALL ZERO
        STC U,#T_R1             ; 0 means: not written yet
        STC T,#T_A5+1-T_R1
        CALL ZERO
        LML #0,#SEEN            ; (nothing is in the table of positions yet)
        ROWS
        STC PTR,#0
        STC PTR+1,#SEEN
        STC PHASE,#0
        LDM UB
        BYTES T_R1,27,242,8,1
        TABLE S_0
        LDM UB
        BYTES T_R2,27,242,8,1
        TABLE S_1
        LDM UB
        BYTES T_R3,27,242,8,1
        TABLE S_2
        LDM UB
        BYTES T_R4,27,242,8,2
        TABLE S_3
        LDM UB
        BYTES T_A0,27,242,8,2
        TABLE S_4
        LDM UB
        BYTES T_A1,9,242,7,1
        TABLE S_5
        LDM UB
        BYTES T_A2,3,242,6,1
        TABLE S_6
        LDM UB
        BYTES T_A3,1,242,5,1
        TABLE S_7
        LDM UB
        BYTES T_A4,1,80,4,1
        TABLE S_8
        LDM UB
        BYTES T_A5,1,26,3,1
        TABLE S_9
        RET UNPACK
        LOOSE
UNP:    LDM DIGS
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STC UL,#0
        STC UH,#0
UNP1:   LDA UH                  ; is there something already?
        ADD UB
        STA PT2+1
        LDA UL
        STA PT2
        LDM PT2
        LDA M+
        LMP
        LDA M+
        JNZ UNP7
        LDA UMID
        XOR #2
        JNZ UNP2
        LDA DIGS+3
        XOR #1
        JZ  UNP3
        LDA DIGS+4
        XOR #1
        JNZ UNP2
UNP3:   STC VAL,#64             ; the middle is empty: that cannot be
        CALL PUTAT
        JMP UNP7
        LOOSE
UNP2:   CALL FIVE
        STA T
        STC VAL,#0              ; |A - 16| times STEP
        LDA T
        SUB #16
        JZ  UNP5
        JNC UNP4
        LDA #16
        SUB T
UNP4:   STA U
UNP41:  LDA STEP
        ADDS VAL
        DEC U
        JNZ UNP41
UNP5:   LDA VAL                 ; half of that, and 64 more or less
        ADD #0
        SHR A
        STA VAL
        LDA T
        SUB #16
        JC  UNP51
        LDA #64
        ADD VAL
        JMP UNP52
        LOOSE
UNP51:  LDA #64
        SUB VAL
UNP52:  STA VAL
        CALL PUTAT
        CALL BOTHER             ; with X and O changed
        LDM VL                  ; and read from the other end. The first squares, 5 less than there are, make the page
        STI #0
        STI #0                  ; (VH)
        STC I,#DIGS
UNP6:   LDA ULEN                ; (I - DIGS + 5 = ULEN: the page is done)
        ADD #DIGS-5
        XOR I
        JZ  UNP61
        LDA ULEN
        SUB #6
        JC  UNP61               ; (five or fewer: page 0)
        LML I
        LDA M+
        STA T
        LDA VH
        ADD A
        ADD VH
        ADD T
        STA VH
        INC I
        JMP UNP6
        LOOSE
UNP61:  LML I
        LDA M+
        STA T
        LDA VL
        ADD A
        ADD VL
        ADD T
        STA VL
        INC I
        SUB #DIGS
        XOR ULEN
        JNZ UNP61
        LDA VL
        STA PT2
        LDA VH
        ADD UB
        STA PT2+1
        LDA #128                ; (BOTHER left VAL the other way round)
        SUB VAL
        STA VAL
        CALL PUTAT
        CALL BOTHER
UNP7:   STC I,#DIGS             ; the next pattern: the first square goes on by one, and if it was a 2, it is 0 and the next one
UNP71:  LML I                   ;   goes on
        INC M+
        XOR #3
        JNZ UNP72
        LML I
        STI #0
        INC I
        JMP UNP71
        LOOSE
UNP72:  LDA UL
        XOR UMAX
        JZ  UNP73
        INC UL
        JMP UNP1
        LOOSE
UNP73:  STC UL,#0
        INC UH
        XOR UPAGES
        JNZ UNP1
        RET UNP
; ---- the same row with X and O changed. 0 is 2 then, and 2 is 0: all numbers count from the other end of the table
        LOOSE
BOTHER: LDA UMAX
        SUB PT2
        STA PT2
        LDA UB                  ; (UB + UB + UPAGES - 1 - page)
        ADD UB
        ADD UPAGES
        SUB #1
        SUB PT2+1
        STA PT2+1
        LDA #128
        SUB VAL
        STA VAL
        CALL PUTAT
        RET BOTHER
; ---- VAL goes to the address in PT2. (KEEP explains how)
        LOOSE
PUTAT:  LDA PT2+1
        LML PT2,#PARK
        STA M+
        LDA VAL
        LML PT2,#PARK
        LMH M+
        STA M+
        RET PUTAT
; ---- A = the next number of five bits: aaaaabbb bb0ccccc
        LOOSE
FIVE:   LDM PTR
        LDA M+
        LMP
        LDA M+
        STA T
        LDA PTR                 ; (it is even, so nothing is carried)
        ADD #1
        LDM PTR+1
        LMP
        LDA M+
        STA U
        LDA PHASE
        JZ  FIVE1
        XOR #1
        JZ  FIVE2
        STC PHASE,#0
        LDA #2
        ADDS PTR
        JNC FIVE3
        INC PTR+1
FIVE3:  LDA U
        AND #$1F
        RET FIVE
        LOOSE
FIVE1:  INC PHASE
        LDA T
        AND #$F8
        ADD #0                  ; (no carry comes in from the top)
        SHR A
        SHR A
        SHR A
        RET FIVE
        LOOSE
FIVE2:  INC PHASE
        LDA U                   ; its two low bits go to the bottom of T, through the carry
        ADDS U
        LDA T
        ADC T
        STA T
        LDA U
        ADDS U
        LDA T
        ADC T
        AND #$1F
        RET FIVE

        INCLUDE rows.asm
        INCLUDE ../../shared/games.asm
