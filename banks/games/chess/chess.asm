; ============================================================
;  CHESS, in the machine's own code. It thinks while you think.
;  docs/chess.md has how to play, and how it works from above, with one move followed to its answer.
;
;  THE BOARD. A square is one byte of the page BOARD, and its address is its rank and its file: a1 is $20, h1 is $27, a2 is $30,
;  h8 is $97. One file further is 1 more, one rank further $10 more. All the other bytes of the page are EDGE, two ranks
;  above and below too, so neither a rook nor a knight can leave the board: it comes to something that is not empty and not an enemy.
;
;  A PIECE is its side, $40 for White and $80 for Black, and its kind, 1 to 6: pawn, knight, bishop, rook, queen, king. An empty square is 0.
;  So "is this an enemy?" is AND OP, with OP the other side.
;
;  That byte is also the page of what is known about the piece: page $45 says what a white queen is worth on each square.
;
;  THE SCORE of a position is never counted, only changed: EL and EH have it as White sees it, in hundredths of a pawn, and each
;  move adds what the piece gains by standing somewhere else, and what is taken.
; ============================================================

        INCLUDE numbers.asm     ; what the pieces are worth, and the pawns: made by tools/build_chess.py
        INCLUDE book.asm        ; and so were the openings
; ---- the registers
ME      = $00           ; the side to move, WHITE or BLACK,
OP      = $01           ;   and the other one
FROM    = $02           ; the move: from this square
TO      = $03           ;   to this one. PROMO is what a pawn becomes
D       = $04           ; a step: what is added to a square to get to the next
T       = $05
EL      = $06           ; the score, as White sees it: two bytes, and below 0 if Black is better
EH      = $07
PLY     = $08           ; how deep the search is: the place of this ply's bytes in the pages P_...
CTOP    = $09           ; the first free place in the list of captures
I       = $0A
J       = $0B
QI      = $0C           ; the quiet moves: the place in LIST of the piece after this one,
QD      = $0D           ;   and in DIRS of the direction that it goes
MV      = $0E           ; the piece that moves
CAP     = $0F           ; the piece that is taken, or 0
; ---- the rest of a position
PROMO   = $10           ; 0, or the kind that the pawn becomes
CAPSQ   = $11           ; where the taken piece stood: not on TO if a pawn is taken in passing
CSLOT   = $12           ;   and its place in LIST
KEY1    = $13           ; the position as a number of four bytes
KEY2    = $14
KEY3    = $15
KEY4    = $16
PK1     = $17           ; the same of the pawns alone, three bytes. (The third is PK3)
PK2     = $18
CAS     = $19           ; who may still castle: 1 White short, 2 White long, 4 Black short, 8 Black long
EP      = $1A           ; the square that a pawn has just jumped over, if another can take it there. Else 0
F50     = $1B           ; how many moves without a capture and without a pawn
INCHK   = $1C           ; not 0: ME is in check
GIVES   = $1D           ; not 0: the move that was made gives check
; ---- for the routines
ZP      = $1E           ; ZKEY: a page of junk
SQ      = $1F
KIND    = $20           ; which kinds of piece could do it
U       = $21
KSQ     = $22           ; a king's square
WALKD   = $23
CNT     = $24
CNT2    = $25
PTR     = $26           ; (two)
PT2     = $28           ; (two)
; ---- the game
HN      = $2A           ; how many moves there have been: they are in HF and HT
YOU     = $2B           ; your side
LEVEL   = $2C           ; 1 to 4
AUTO    = $2D           ; 1: it plays both sides
OVER    = $2E           ; 1: the game is over
STM     = $2F           ; the side to move
NMOVES  = $30           ; how many moves there are: they are in MVF and MVT
LIMM    = $31           ; the time that a move may take
LIMH    = $32
ROOKTO  = $33           ; where the rook went if MAKE castled, else 0
PF      = $34           ; a move in two bytes: see PACKM
PT      = $35
AT_     = $36           ; ATTACK: the piece that may do it
UPTO    = $37           ; SETUP: how many of the game's moves
PHASE   = $38           ; 8 with most pieces on the board, 0 with none but kings and pawns. See TABLES
LASTF   = $39           ; the last move, for its brackets
LASTT   = $3A
BESTF   = $3B           ; the search's answer, as PF and PT
BESTT   = $3C
VAL     = $3D           ; PUTAT
SEENBY  = $3E           ; the side that the board on the screen is seen from
G_F     = $3F           ; G_LINE: the squares and the letter that you typed,
G_T     = $40
G_P     = $41
G_I     = $42           ;   and a place in the list of moves
STATE   = $43           ; THINK: 1 it stopped in the middle
; ---- the search
VL      = $44           ; a score, as ME sees it, or as the other side does: two bytes, 0 is $8000. So more is more, without a sign,
VH      = $45           ;   and 0 - V is the same score as the other side sees it
DEPTH   = $46           ; how many moves deep from here. 0: only captures
ND      = $47           ;   and how many from the next position
HP      = $48           ; the page of the table of positions
SL      = $49           ; the static score: what the position is worth at a glance
SH      = $4A
NAL     = $4B           ; the next ply's window
NAH     = $4C
NBL     = $4D
NBH     = $4E
MARGIN  = $4F
USE     = $50           ; the search's ideas, one bit for each: see U_... The tests turn them off
TL      = $51           ; the time that this move has taken: TL in 64 steps, TM and TH in 16384
TM      = $52
TH      = $53
ID      = $54           ; this time it looks so many moves deep,
FULL    = $55           ;   and so many it has looked at already, to the end
ROOTF   = $56           ; the search's answer
ROOTT   = $57
ROOTL   = $58           ;   and its score
ROOTH   = $59
PICK    = $5A           ; on your time: which of your moves it looks for an answer to,
GUESS   = $5B           ;   which is your likeliest,
MIND    = $5C           ;   how deep it is by now,
SHOWND  = $5D           ;   and what the screen says of that
SEED    = $5E
PEN     = $5F
PK3     = $60
WASPH   = $61           ; TABLES: the phase that the tables were made for
S       = $62           ; PAWNS: where the files of the side start in FILES that is looked at, SIDEW or SIDEB
F       = $63           ;   a file's place there,
FP      = $64           ;   and its pawns, a bit for each,
BR      = $65           ;   and the passed pawn that has come furthest: its rank times 16, and its file
XL      = $66           ; the sum
XH      = $67
PW      = $68           ; the square before White's furthest passed pawn, or 0,
PB      = $69           ;   and before Black's
MEN     = $6A           ; TABLES: the sides that have something beside their king,
ALLONE  = $6B           ;   and the side that has, if the other has not. Else 0: see EVAL
WIDE    = $6C           ; 0: the search of the first position expects a score near the last depth's
HOUR    = $6D           ; it goes on by one whenever a square becomes a good one: see PRAISE
INBOOK  = $7C           ; 1: the game began with the first position of all, so BOOK may know it
        RETURNS $B0,$EF

WHITE   = $40
BLACK   = $80
SIDES   = WHITE+BLACK
PAWN    = 1
KNIGHT  = 2
BISHOP  = 3
ROOK    = 4
QUEEN   = 5
KING    = 6
EDGE    = $20           ; not empty, and nobody's
LASTONE = $30           ; the same, at the end of a list of pieces

; ---- memory, by pages
RING    = $00
FLDPG   = $01
BOARD   = $02
SLOT    = $03           ; by square: where the piece on it stands in LIST
LIST    = $04           ; the squares of all pieces, White's from 0 and Black's from $20. 0: it was taken. $FF: the end
ATTK    = $05           ; by the difference of two squares, TO - FROM: which kinds of piece could go there on an empty board: see KINDS OF ATTACK
STEP    = $06           ;   and by which step, if they are on one line
PMASK   = $07           ; by piece: its bit in ATTK
CAPT    = $08           ;   where its captures are found: a DISP
QUIT    = $09           ;   and its other moves
VIC     = $0A           ;   how good it is to take it
RML     = $0B           ;   what is added to the score when it is taken: low half
RMH     = $0C           ;   and high half
KPL     = $24           ;   and what is added when it comes: the same
KPH     = $25
CMASK   = $0D           ; by square: who may still castle after a move from there or to there
DIRS    = $0E           ; the steps of each kind of piece, each row up to a 0.
ORDER   = $0D           ; The kinds of piece in the order that they are to move, from 0 on
KSLOT   = $0E           ;   By side: where its king stands in LIST
LBASE   = $0F           ; by side: where its pieces begin in LIST
SIDE4   = $0A           ;   and its two bits in CAS
HF      = $10           ; the game's moves. The low bit 3 of both says what a pawn became: see PACKM
HT      = $11
HK1     = $12           ; and the positions before each: three bytes of the key
HK2     = $13
HK3     = $14
BASE    = $15           ; the position that the game began with, by square, and at 0 who is to move, CAS, EP and F50
CF      = $16           ; captures that are still to be looked at, for all plies one after the other: from,
CT      = $17           ;   to,
CP      = $18           ;   what the pawn becomes,
CS      = $19           ;   and how good it looks. 0: done
MVF     = $1A           ; the legal moves, as HF and HT
MVT     = $1B
SECS    = $1C
TIMES   = $1D
KINDS   = $1E
GTXT    = $1F00         ; to $21FF
R_BF    = $27           ; on your time, by the number of your move in MVF: the answer to it,
R_BT    = $28
R_DEP   = $29           ;   how deep that was looked for,
R_SL    = $2A           ;   what it is worth to me,
R_SH    = $2B
R_TM    = $2C           ;   and how long it took
R_TH    = $2D
; the table of positions: 4,096 places of eight bytes. Each byte has 16 pages of its own. The place is KEY1 and four bits of KEY2
T_K2    = $A0           ; the rest of the key
T_K3    = $B0
T_K4    = $C0
T_DF    = $D0           ; how deep, times 4, and what the score means: 1 at least so much, 2 at most, 3 exactly
T_L     = $E0           ; the score
T_H     = $60
T_F     = $70           ; the best move
T_T     = $30
NUMS    = $22           ; what TABLES has mixed for the phase of this position: 6 times 32 for the pieces, and then those of PAWNS, at N_...
MIDDLE  = $2E           ;   out of these two: the numbers for the middle of the game,
ENDING  = $2F           ;   and for its end
HEAVY   = $23           ; by piece: how much it counts for PHASE
PH_2    = $F0           ; what the pawns are worth, by PK1. The rest of the key,
PH_3    = $F1
PH_L    = $F2           ;   the score,
PH_H    = $F3
FILES   = $F6           ; PAWNS: the pawns of each file, a bit for each: see there
OFFILE  = $F4           ;   what is known about each set of bits: four parts of 64 bytes, see TABLES,
RANKOF  = $F5           ;   and the rank of the foremost pawn in it
BITS    = $FA           ; by square: the bit of a pawn there as White counts the ranks, and 8 further on as Black does
PH_PW   = $F8           ;   PW
PH_PB   = $F9           ;   and PB
GOOD    = $FB           ; how good quiet moves to this square were lately. White's: by the square. Black's: by the square XOR $80
SINCE   = $FC           ;   and since when it is a good one. $FF: it is not
P_RND   = $FD           ; the quiet moves of this ply: $80 while it is the good ones' turn, and the hour at which it began
FAR     = $F7           ; by the difference of two squares: how many moves a king needs from one to the other
PARK    = $26           ; PUTAT leaves the high half of an address here
;         $41 to $46, $81 to $86: the page of a piece says what it is worth on each square, and 128 more
ZPAGE   = 8             ; that page and 8 more: junk for the keys, two bytes for each square: at the square and 8 further on
ZPAGE2  = 16            ;   and 16 more: two bytes more

; ---- bytes for each ply. A square is never more than $97, so there is room in the pages that go by square
P_FROM  = $41           ; the move that is being looked at
P_TO    = $42
P_MV    = $43           ; and what MAKE has to know to take it back
P_CAP   = $44
P_CAPSQ = $45
P_CSLOT = $46
P_EL    = $81
P_EH    = $82
P_KEY1  = $83
P_KEY2  = $84
P_KEY3  = $85
P_KEY4  = $86
P_CAS   = $49
P_EP    = $4A
P_F50   = $4B
P_PK1   = $4C
P_PK2   = $4D
P_PK3   = $4E
P_ST    = $51           ; which move comes next: a DISP. See NEXTM
P_QI    = $52
P_QD    = $53
P_TF    = $54           ; the move that the table of positions gave,
P_TT    = $55
P_KF1   = $56           ; and two that were good at this ply before
P_KT1   = $89
P_KF2   = $8A
P_KT2   = $8B
P_CB    = $8C           ; its captures in the list: from here
P_CE    = $8D           ;   to here
P_AL    = $8E           ; the window: ME is sure of A already,
P_AH    = $91
P_BL    = $92           ;   and the other side is sure that it need not let ME have more than B
P_BH    = $93
P_DEPTH = $94
P_INCHK = $95
P_NM    = $96           ; how many legal moves have been looked at
P_FL    = $03           ; as in T_DF
P_BF    = $07           ; the best move so far, as PF and PT
P_BT    = $08
P_SC    = $09           ; how the move is being looked at: 0 the whole window, 1 only "is it better?", 2 and not so deep either
P_ND    = $0A           ; ND, as deep as it should be
P_GIVES = $0B
P_MIN   = $0C           ; captures: what one has to win at least
P_FUT   = $24           ; 1: a quiet move has no hope here
P_PROMO = $25
PLY0    = $C0
PLYTOP  = $F4

        MACRO OFPLY             ; A = this ply's byte in page \1
        LML PLY,#\1
        LDA M+
        ENDM
        MACRO TOPLY             ; and the byte = A
        LML PLY,#\1
        STA M+
        ENDM
        MACRO KEEP              ; the byte = the cell \1. P_\1 is its page
        LDA \1
        LML PLY,#P_\1
        STA M+
        ENDM
        MACRO GIVE              ; and the cell = the byte
        LML PLY,#P_\1
        LDA M+
        STA \1
        ENDM

; ============================================================
;  Power on
; ============================================================
        PLACE $00
        CALL UARTON
        JMP COLD

; ============================================================
;  KINDS OF ATTACK. Could a piece on one square take something on another? Only the difference of the two squares matters, and it is
;  another one for each step on the board: 1 is one to the right, $11 one up and to the right, $21 a knight's jump. So one look into ATTK says
;  which kinds of piece go that way at all, as bits. For most pairs of squares there is no bit, and that is all there is to do.
; ============================================================
A_N     = $01
A_WP    = $02           ; a white pawn takes upwards,
A_BP    = $04           ;   a black one downwards
A_K     = $08
A_DIAG  = $10           ; bishop and queen,
A_LINE  = $20           ; rook and queen: if nothing stands between
A_FAR   = A_DIAG+A_LINE

; ---- Walk from SQ by steps of WALKD to the first square that is not empty: SQ, and A = what stands there
        LOOSE WHOLE
WALK:   LDA WALKD
        ADDS SQ
        LML A,#BOARD
        LDA M+
        JZ  WALK
        RET WALK

; ---- Is the square KSQ attacked by a piece of the list that starts at I? A = 0: no
        LOOSE
ATTACK: LML I,#LIST
        LDA M+
        JZ  ATTAC8              ; it was taken
        STA AT_
        XOR #$FF
        JZ  ATTAC9
        LDA KSQ
        SUB AT_
        STA U
        LML A,#ATTK
        LDA M+
        JZ  ATTAC8
        LML AT_,#BOARD
        LML M+,#PMASK
        AND M+
        JZ  ATTAC8
        AND #A_FAR
        JZ  ATTAC7              ; it stands right beside it, or it is a knight
        LML U,#STEP             ; walk to it from KSQ, for nothing has to stand there: castling asks this too
        LDA #0
        SUB M+
        STA WALKD
        LDA KSQ
        STA SQ
        CALL WALK
        LDA SQ
        XOR AT_
        JNZ ATTAC8              ; something is in the way
ATTAC7: LDA #1
        RET ATTACK
        LOOSE
ATTAC8: INC I
        JMP ATTACK
        LOOSE
ATTAC9: RET ATTACK

; ---- A = the square of ME's king, or OP's
        MACRO KINGOF
        LML \1,#KSLOT
        LML M+,#LIST
        LDA M+
        STA KSQ
        ENDM
; ---- A = not 0: ME is in check
        LOOSE
CHECKED: KINGOF ME
        LML OP,#LBASE
        LDA M+
        STA I
        CALL ATTACK
        RET CHECKED

; ---- After MAKE: is ME's own king safe? A = 0 if not, and then it was no legal move. Only if the king itself moved, or was in
;      check, or a pawn was taken in passing, all enemies have to be looked at. Else the king can only be attacked along the line that the piece
;      has left
        LOOSE
LEGAL:  KINGOF ME
        XOR TO
        JZ  LEGAL5              ; the king moved
        LDA CAPSQ
        XOR TO
        OR  INCHK
        JNZ LEGAL5
        LDA FROM
        SUB KSQ
        STA U
        LML A,#ATTK
        LDA M+
        AND #A_FAR
        JZ  LEGAL8
        STA KIND
        LML U,#STEP
        LDA M+
        STA WALKD
        LDA KSQ
        STA SQ
        CALL WALK
        STA T
        AND OP
        JZ  LEGAL8
        LML T,#PMASK
        LDA M+
        AND KIND
        JNZ LEGAL9
LEGAL8: LDA #1
        RET LEGAL
        LOOSE
LEGAL9: LDA #0
        RET LEGAL
        LOOSE
LEGAL5: LML OP,#LBASE
        LDA M+
        STA I
        CALL ATTACK
        JZ  LEGAL8
        JMP LEGAL9

; ---- After MAKE: does the move give check? GIVES = not 0. Either the piece that moved does it, or one behind it
        LOOSE
CHECKS: KINGOF OP
        LDA CAPSQ               ; taken in passing: two pawns have left their squares, so look at everything
        XOR TO
        JNZ CHECK5
        LDA KSQ
        SUB TO
        STA U
        LML A,#ATTK
        LDA M+
        JZ  CHECK2
        LML TO,#BOARD
        LML M+,#PMASK
        AND M+
        JZ  CHECK2
        AND #A_FAR
        JZ  CHECK9
        LML U,#STEP
        LDA M+
        STA WALKD
        LDA TO
        STA SQ
        CALL WALK
        LDA SQ
        XOR KSQ
        JZ  CHECK9
CHECK2: LDA FROM                ; a piece behind it? As in LEGAL
        SUB KSQ
        STA U
        LML A,#ATTK
        LDA M+
        AND #A_FAR
        JZ  CHECK3
        STA KIND
        LML U,#STEP
        LDA M+
        STA WALKD
        LDA KSQ
        STA SQ
        CALL WALK
        STA T
        AND ME
        JZ  CHECK3
        LML T,#PMASK
        LDA M+
        AND KIND
        JNZ CHECK9
CHECK3: LDA ROOKTO              ; it castled: then it can be the rook
        JZ  CHECK4
CHECK5: LML ME,#LBASE
        LDA M+
        STA I
        CALL ATTACK
        STA GIVES
        RET CHECKS
        LOOSE
CHECK4: STC GIVES,#0
        RET CHECKS
        LOOSE
CHECK9: STC GIVES,#1
        RET CHECKS

; ============================================================
;  The captures. For each piece of ME: what could it take? They go on the list CF, CT, CP, CS from CTOP up, and a pawn that reaches the last
;  rank goes there too. NEXTM picks the best one each time.
; ============================================================
        LOOSE
CAPS:   LML ME,#LBASE
        LDA M+
        STA I
NEXTC:  LML I,#LIST
        LDA M+
        STA FROM
        INC I
        LML FROM,#BOARD         ; (a piece that was taken is the square 0, and that is an EDGE. $FF is a LASTONE)
        LML M+,#CAPT
        WAYS NEXTC1,CAPS9,C_WP,C_BP,C_N,C_B,C_R,C_Q,C_K
        DISP
        PLACE $01
NEXTC1: JMP NEXTC
        PLACE $02
CAPS9:  RET CAPS

        MACRO TAKE              ; can the piece on FROM take on FROM + \1? \2 makes the label's name
        LDA FROM
        ADD #<\1
        LML A,#BOARD
        LDA M+
        AND OP
        JZ  N_\2
        LDA FROM
        ADD #<\1
        CALL PUSH
N_\2:
        ENDM
        MACRO RAY               ; and what does it come to if it goes on by \1? \2 makes the labels' names. (All this is written out for each
        LDA FROM                ;   direction, and not a routine: no other code runs as often)
        STA TO
G_\2:
        LDA #<\1
        ADDS TO
        LML A,#BOARD
        LDA M+
        JZ  G_\2
        AND OP
        JZ  N_\2
        LDA TO
        CALL PUSH
N_\2:
        ENDM
        PLACE $03
C_N:    JMP C_N1
        LOOSE WHOLE
C_N1:   TAKE 33,N1
        TAKE 31,N2
        TAKE 18,N3
        TAKE 14,N4
        TAKE 0-14,N5
        TAKE 0-18,N6
        TAKE 0-31,N7
        TAKE 0-33,N8
        JMP NEXTC
        PLACE $04
C_K:    JMP C_K1
        LOOSE WHOLE
C_K1:   TAKE 1,K1
        TAKE 0-1,K2
        TAKE 15,K3
        TAKE 16,K4
        TAKE 17,K5
        TAKE 0-15,K6
        TAKE 0-16,K7
        TAKE 0-17,K8
        JMP NEXTC
        PLACE $05
C_Q:    JMP C_Q1
        LOOSE WHOLE
C_Q1:   RAY 1,Q1
        RAY 0-1,Q2
        RAY 16,Q3
        RAY 0-16,Q4
        JMP C_B1
        PLACE $06
C_B:    JMP C_B1
        LOOSE WHOLE
C_B1:   RAY 15,B1
        RAY 17,B2
        RAY 0-15,B3
        RAY 0-17,B4
        JMP NEXTC
        PLACE $07
C_R:    JMP C_R1
        LOOSE WHOLE
C_R1:   RAY 1,R1
        RAY 0-1,R2
        RAY 16,R3
        RAY 0-16,R4
        JMP NEXTC
; ---- FROM takes what stands on A: put it on the list. Good is to take much with little: 8 for each pawn's worth of what is taken, less the
;      kind of who takes. PUSHP is for a pawn that becomes the kind PROMO
        LOOSE
PUSH:   STC PROMO,#0
PUSHP:  STA TO
        LML CTOP,#CT
        STA M+
        LDA FROM
        LML CTOP,#CF
        STA M+
        LDA PROMO
        LML CTOP,#CP
        STA M+
        LML FROM,#BOARD
        LDA M+
        AND #7
        STA T
        LML TO,#BOARD
        LML M+,#VIC
        LDA M+
        SUB T
        LML CTOP,#CS
        STA M+
        INC CTOP
        RET PUSH
UP_W    = 1
UP_B    = 0-1
; ---- Pawns. \1 is W or B, and UP_\1 says which way is up. On the last rank a pawn becomes something, and that counts as a capture
;      even if nothing is taken there
        MACRO PAWNC
        LDA FROM
        ADD #<15*UP_\1
        STA TO
        LML A,#BOARD
        LDA M+
        AND OP
        JZ  PC1\1
        CALL PAWNT
PC1\1:  LDA FROM
        ADD #<17*UP_\1
        STA TO
        LML A,#BOARD
        LDA M+
        AND OP
        JZ  PC2\1
        CALL PAWNT
PC2\1:  LDA EP                  ; in passing?
        JZ  PC3\1
        SUB FROM
        XOR #<15*UP_\1
        JZ  PC4\1
        XOR #<15*UP_\1
        XOR #<17*UP_\1
        JNZ PC3\1
PC4\1:  LDA EP
        CALL PUSH
        LDA CTOP                ; (EP is an empty square, so PUSH saw nothing to take there: 8 for a pawn, less 1)
        SUB #1
        LML A,#CS
        STI #ORDINARY+7
PC3\1:
        ENDM
        PLACE $08
C_WP:   PAWNC W
        LDA FROM                ; the seventh rank is $80 up
        JNN NEXTC
        ADD #16
        JMP PROMOS
        PLACE $09
C_BP:   PAWNC B
        LDA FROM                ; and the second is below $40
        SUB #$40
        JNC NEXTC
        ADD #$40-16
PROMOS: STA TO                  ; the square before it is empty: so it can become a queen there
        LML A,#BOARD
        LDA M+
        JNZ NEXTC
        CALL PAWNT
        JMP NEXTC
; ---- a pawn goes to TO, by taking or straight on. On the last rank that is four moves
        LOOSE
PAWNT:  LDA TO
        SUB #$90
        SUB #8
        JC  PAWNT2
        LDA TO
        SUB #$28
        JC  PAWNT2
        LDA TO
        CALL PUSH
        RET PAWNT
        LOOSE
PAWNT2: STC PROMO,#QUEEN
        LDA TO
        CALL PUSH/PUSHP
        LDA CTOP                ; a queen more is as good as taking one
        SUB #1
        LML A,#CS
        LDA #72
        ADDS M+
        STC PROMO,#KNIGHT
        LDA TO
        CALL PUSH/PUSHP
        STC PROMO,#ROOK         ; (these two are hardly ever better. They come last)
        LDA TO
        CALL PUSH/PUSHP
        CALL LASTC
        STC PROMO,#BISHOP
        LDA TO
        CALL PUSH/PUSHP
        CALL LASTC
        RET PAWNT
        LOOSE
LASTC:  LDA CTOP
        SUB #1
        LML A,#CS
        STI #1
        RET LASTC

; ============================================================
;  Which move comes next? NEXTM: A = 0, there is none. Else FROM, TO and PROMO are one, and this ply's bytes say so too.
;
;  A ply does not make a list of its moves and then go through it. Often the first or second move is so good that the others are never
;  looked at. So P_ST says where to go on: it is the place of a piece of code, and DISP goes there. The order is that of hope:
;  the move that was best here before, what can be taken, two quiet moves that were good at this ply a moment ago, castling, and then all
;  others, piece by piece. Of those only one is known at a time, and the next is found from it.
; ============================================================
ORDINARY = 32                   ; CS is this much more than it is, so that it is never 0
        LOOSE
NEXTM:  LML PLY,#P_ST
        WAYS S_TABLE,S_CAPS,S_BEST,S_KILL1,S_KILL2,S_CASTLE,S_LONG,S_QUIET,S_SLIDE,S_LEAP,S_WP,S_BP,S_PIECE,S_BAD,S_NONE
        DISP
        MACRO NEXT              ; the next time go on at \1
        LML PLY,#P_ST
        STI #@\1
        ENDM
        PLACE $0A
S_NONE: LDA #0
        RET NEXTM

; ---- the move from the table of positions. It is one only if another position has not got into the same place, so it has to be looked at
        PLACE $0B
S_TABLE: NEXT S_CAPS
        OFPLY P_TF
        JZ  S_CAPS
        STA PF
        OFPLY P_TT
        STA PT
        CALL UNPACKM
        CALL VALID
        JNZ FOUND
        LML PLY,#P_TF           ; none: then nothing may be left out later because of it
        STI #0
        LML PLY,#P_TT
        STI #0
        JMP S_CAPS
; ---- the captures
        PLACE $0C
S_CAPS: LDA PLY
        SUB #1
        LML A,#P_CE
        LDA M+
        TOPLY P_CB
        STA CTOP
        SUB #190                ; (the list is full? That does not happen in a game)
        JNC S_CAP1
        CALL CAPS
        TICK C_CAPS,S_CAP2
S_CAP1: LDA CTOP
        TOPLY P_CE
        NEXT S_BEST
        JMP S_BEST
        LOOSE
S_CAP2: INC TM
        JNZ S_CAP1
        INC TH
        JMP S_CAP1
; ---- the best capture that is not done yet
        PLACE $0D
S_BEST: STC U,#1                ; (1 is for those that are to come last)
        OFPLY P_CE
        STA CTOP
        OFPLY P_CB
        STA I
S_BES2: LDA I
        XOR CTOP
        JZ  S_BES4
        LML I,#CS
        LDA M+
        SUB U
        JCZ S_BES3
        ADDS U
        LDA I
        STA J
S_BES3: INC I
        JMP S_BES2
        LOOSE
S_BES4: LDA U
        XOR #1
        JZ  S_BES9
        LDA DEPTH
        JNZ S_BES5
        OFPLY P_MIN             ; the captures at the end of a line: if the best one does not win enough, no other will
        SUB U
        JC  S_BES5
        JNZ S_NONE
S_BES5: LML J,#CF
        LDA M+
        STA FROM
        LML J,#CT
        LDA M+
        STA TO
        LML J,#CP
        LDA M+
        STA PROMO
        JNZ S_BES7
        LML FROM,#BOARD         ; does a big piece take a small one? Then it had better not be guarded
        LML M+,#VIC
        LDA M+
        LML TO,#BOARD
        LML M+,#VIC
        SUB M+
        JC  S_BES7
        SUB #2                  ; (a bishop for a knight is no loss)
        JC  S_BES7
        LDA USE
        AND #U_BAD
        JZ  S_BES7
        LML OP,#LBASE
        LDA M+
        STA I
        LDA TO
        STA KSQ
        CALL ATTACK
        JZ  S_BES7
        LML J,#CS               ; it is: later
        STI #1
        JMP S_BEST
        LOOSE
S_BES7: LML J,#CS
        STI #0
S_BES8: LDA DEPTH
        JZ  FOUND
        LDA TO                  ; was this the first move of all?
        LML PLY,#P_TT
        XOR M+
        JNZ FOUND
        LDA FROM
        LML PLY,#P_TF
        XOR M+
        JZ  NEXTM
        JMP FOUND
; ---- the captures that lose something, and a pawn that becomes a rook or a bishop
        PLACE $21
S_BAD:  OFPLY P_CE
        STA CTOP
        OFPLY P_CB
        STA J
S_BAD1: LDA J
        XOR CTOP
        JZ  S_NONE
        LML J,#CS
        LDA M+
        JNZ S_BAD2
        INC J
        JMP S_BAD1
        LOOSE
S_BAD2: LML J,#CF
        LDA M+
        STA FROM
        LML J,#CT
        LDA M+
        STA TO
        LML J,#CP
        LDA M+
        STA PROMO
        JMP S_BES7
        LOOSE
S_BES9: LDA DEPTH
        JZ  S_NONE
        NEXT S_KILL1
        JMP S_KILL1
; ---- two moves that were good here before, in another line. They have to be possible in this one
        PLACE $0E
S_KILL1: NEXT S_KILL2
        OFPLY P_KF1
        JZ  S_KILL2
        STA FROM
        OFPLY P_KT1
        STA TO
        JMP KILL
        PLACE $0F
S_KILL2: NEXT S_CASTLE
        OFPLY P_KF2
        JZ  S_CASTLE
        STA FROM
        OFPLY P_KT2
        STA TO
        JMP KILL
        LOOSE
KILL:   STC PROMO,#0
        LML TO,#BOARD
        LDA M+
        JNZ NEXTM               ; it would take something: that was looked at
        LDA TO
        LML PLY,#P_TT
        XOR M+
        JNZ KILL1
        LDA FROM
        LML PLY,#P_TF
        XOR M+
        JZ  NEXTM
KILL1:  CALL VALID
        JZ  NEXTM
        LML FROM,#BOARD         ; (a pawn that goes to the last rank was among the captures too)
        LDA M+
        AND #7
        XOR #PAWN
        JNZ FOUND
        LDA TO
        SUB #$28
        JC  NEXTM
        LDA TO
        JNN FOUND
        SUB #$90
        JNC NEXTM
; ---- a move. Its squares go into this ply's bytes, and so does where the quiet moves stand
FOUND:  KEEP FROM
        KEEP TO
        LDA #1
        RET NEXTM

; ---- castling, short and long. The king is not in check, the squares between are empty, and the king passes over none that is attacked.
;      (Where it arrives LEGAL looks.) That neither king nor rook has moved is in CAS
        PLACE $10
S_CASTLE: NEXT S_LONG
        STC U,#1+4
        CALL MAYCAS
        JZ  S_LONG
        ADD #1
        STA KSQ
        LML A,#BOARD
        LDA M+
        LML KSQ,#BOARD
        INM
        OR  M+
        JNZ S_LONG
        CALL ATTACK
        JNZ S_LONG
        LDA #2
        JMP S_CAS2
        PLACE $11
S_LONG: NEXT S_QUIET
        STC U,#2+8
        CALL MAYCAS
        JZ  S_QUIET
        SUB #1
        STA KSQ
        SUB #2
        LML A,#BOARD
        LDA M+
        OR  M+
        OR  M+
        JNZ S_QUIET
        CALL ATTACK
        JNZ S_QUIET
        LDA #<0-2
S_CAS2: ADD FROM
        STA TO
        STC PROMO,#0
        JMP FOUND
; ---- may ME castle to the side that U stands for? A = FROM = the king's square, or 0. I = the other side's list
        LOOSE
MAYCAS: LDA INCHK
        JNZ MAYCA9
        LML ME,#SIDE4           ; 3 for White, 12 for Black
        LDA M+
        AND U
        AND CAS
        JZ  MAYCA8
        LML OP,#LBASE
        LDA M+
        STA I
        KINGOF ME
        STA FROM
MAYCA8: RET MAYCAS
        LOOSE
MAYCA9: LDA #0
        RET MAYCAS

; ---- the quiet moves
        PLACE $12
S_QUIET: LDA USE                ; two rounds: first the good ones. See PRAISE
        AND #U_GOOD
        OR  HOUR
        TOPLY P_RND
QUIET0: LML ME,#LBASE
        LDA M+
        STA QI
        JMP NEXTQ
        PLACE $13
S_PIECE: GIVE QI
        JMP NEXTQ
        LOOSE
NEXTQ:  LML QI,#LIST
        LDA M+
        STA FROM
        STA TO
        INC QI
        LML FROM,#BOARD
        LML M+,#QUIT
        WAYS NEXTQ1,QUIET9,Q_WP,Q_BP,Q_N,Q_B,Q_R,Q_Q,Q_K
        DISP
        PLACE $14
NEXTQ1: JMP NEXTQ
        PLACE $15
QUIET9: OFPLY P_RND
        JNN QUIETE
        AND #127                ; the second round
        TOPLY P_RND
        JMP QUIET0
        LOOSE
QUIETE: NEXT S_BAD
        JMP S_BAD
D_N     = 1                     ; each kind's row in DIRS
D_K     = 10
D_B     = 19
D_Q     = 24
D_R     = 28                    ; (a queen's row is the bishop's four, and then runs on into the rook's)
        PLACE $16
Q_N:    STC QD,#D_N
        JMP LEAP
        PLACE $17
Q_K:    STC QD,#D_K
        JMP LEAP
        PLACE $18
Q_B:    STC QD,#D_B
        JMP SLIDE
        PLACE $19
Q_R:    STC QD,#D_R
        JMP SLIDE
        PLACE $1A
Q_Q:    STC QD,#D_Q
        JMP SLIDE
; ---- bishop, rook, queen: on by one step from TO. If that square is not empty, the next direction, from FROM
        PLACE $1B
S_SLIDE: GIVE FROM
        GIVE TO
        GIVE QI
        GIVE QD
        JMP SLIDE
        LOOSE WHOLE
SLIDE:  LML QD,#DIRS
        LDA M+
        JZ  NEXTQ
        ADDS TO
        LML A,#BOARD
        LDA M+
        JZ  SLIDE1
        LDA FROM
        STA TO
        INC QD
        JMP SLIDE
        LOOSE
SLIDE1: LML PLY,#P_ST
        STI #@S_SLIDE
        JMP QUIET
; ---- knight and king: one step in each direction
        PLACE $1C
S_LEAP: GIVE FROM
        GIVE QI
        GIVE QD
        JMP LEAP
        LOOSE WHOLE
LEAP:   LML QD,#DIRS
        LDA M+
        JZ  NEXTQ
        ADD FROM
        STA TO
        INC QD
        LML TO,#BOARD
        LDA M+
        JNZ LEAP
        LML PLY,#P_ST
        STI #@S_LEAP
; ---- a quiet move was found. Was it among the first?
QUIET:  STC PROMO,#0
        KEEP QI
        KEEP QD
        LDA ME
        AND #$80
        XOR TO
        STA U
        OFPLY P_RND             ; is it its turn in this round?
        JN  QUIETF
        LML U,#SINCE
        SUB M+
        JNC QUIET4              ; it was a good one when this began: so it had its turn
QUIETC: LDA TO
        LML PLY,#P_TT
        XOR M+
        JZ  QUIET5
QUIET1: LDA TO
        LML PLY,#P_KT1
        XOR M+
        JZ  QUIET6
QUIET2: LDA TO
        LML PLY,#P_KT2
        XOR M+
        JNZ FOUND
        LDA FROM
        LML PLY,#P_KF2
        XOR M+
        JNZ FOUND
QUIET4: KEEP FROM               ; it was. On from there
        KEEP TO
        JMP NEXTM
        LOOSE
QUIETF: AND #127
        LML U,#SINCE
        SUB M+
        JC  QUIET4              ; it is none, or was none then: later
        JMP QUIETC
        LOOSE
QUIET5: LDA FROM
        LML PLY,#P_TF
        XOR M+
        JNZ QUIET1
        JMP QUIET4
        LOOSE
QUIET6: LDA FROM
        LML PLY,#P_KF1
        XOR M+
        JNZ QUIET2
        JMP QUIET4
; ---- pawns: one step, and from their first rank a second one
        PLACE $1D
Q_WP:   LDA FROM
        JN  NEXTQ               ; (the last step was among the captures)
        ADD #16
        STA TO
        LML A,#BOARD
        LDA M+
        JNZ NEXTQ
        NEXT S_WP
        JMP QUIET
        PLACE $1E
S_WP:   GIVE FROM
        GIVE QI
        LDA FROM
        SUB #$40
        JNC NEXTQ
        LDA FROM
        ADD #32
        JMP PAWN2
        PLACE $1F
Q_BP:   LDA FROM
        SUB #$40
        JC  NEXTQ
        ADD #$40-16
        STA TO
        LML A,#BOARD
        LDA M+
        JNZ NEXTQ
        NEXT S_BP
        JMP QUIET
        PLACE $20
S_BP:   GIVE FROM
        GIVE QI
        LDA FROM
        SUB #$80
        JC  NEXTQ
        LDA FROM
        SUB #32
        JMP PAWN2
        LOOSE
PAWN2:  STA TO
        LML A,#BOARD
        LDA M+
        JNZ NEXTQ
        NEXT S_PIECE
        JMP QUIET

; ---- Could ME play FROM - TO here, but for a king left in check? A = 0: no. For a move that comes from another position. (Castling is always
;      a no: it is found in its own place)
        LOOSE
VALID:  LML FROM,#BOARD
        LDA M+
        STA MV
        AND ME
        JZ  VALID0
        LML TO,#BOARD
        LDA M+
        STA CAP
        AND #EDGE
        JNZ VALID0
        LDA CAP
        AND ME
        JNZ VALID0
        LDA TO
        SUB FROM
        STA U
        LDA MV
        AND #7
        XOR #PAWN
        JZ  VALID5
        LML U,#ATTK
        LDA M+
        LML MV,#PMASK
        AND M+
        JZ  VALID0
        AND #A_FAR
        JZ  VALID1
        LML U,#STEP
        LDA M+
        STA D
        LDA FROM
        STA SQ
VALID3: LDA D                   ; is all empty between?
        ADDS SQ
        XOR TO
        JZ  VALID1
        LML SQ,#BOARD
        LDA M+
        JZ  VALID3
VALID0: LDA #0
        RET VALID
        LOOSE
VALID1: LDA #1
        RET VALID
        LOOSE
VALID5: LDA ME                  ; a pawn. Straight on it is as if Black's went up
        JN  VALID6
        LDA U
        JMP VALID7
        LOOSE
VALID6: LDA #0
        SUB U
VALID7: STA U
        XOR #16
        JZ  VALID8
        XOR #16
        XOR #32
        JZ  VALID9
        XOR #32
        XOR #15
        JZ  VALIDC
        XOR #15
        XOR #17
        JNZ VALID0
VALIDC: LDA CAP                 ; it takes
        JNZ VALID1
        LDA EP
        JZ  VALID0
        XOR TO
        JNZ VALID0
        JMP VALID1
        LOOSE
VALID9: LDA FROM                ; two steps, from its first rank only: $30 or $80
        AND #$F0
        XOR #$30
        JZ  VALIDA
        XOR #$B0
        JNZ VALID0
VALIDA: LDA FROM                ; (the square between lies in the middle)
        ADD TO
        SHR A
        LML A,#BOARD
        LDA M+
        JNZ VALID0
VALID8: LDA CAP
        JNZ VALID0
        JMP VALID1

; ---- A move in two bytes, PF and PT. In a square bit 3 is always 0, so there are two bits to say what a pawn becomes: PF has the higher
;      one. 0 is a queen, or no pawn at all. 1 to 3 are knight, bishop and rook
        LOOSE
PACKM:  LDA FROM
        STA PF
        LDA TO
        STA PT
        LDA PROMO
        JZ  PACKM9
        XOR #QUEEN
        JZ  PACKM9
        XOR #QUEEN
        SUB #1
        STA T
        AND #1
        JZ  PACKM1
        LDA #8
        ADDS PT
PACKM1: LDA T
        AND #2
        JZ  PACKM9
        LDA #8
        ADDS PF
PACKM9: RET PACKM
        LOOSE
UNPACKM: STC PROMO,#0
        LDA PF
        AND #$F7
        STA FROM
        LDA PT
        AND #$F7
        STA TO
        LML FROM,#BOARD
        LDA M+
        AND #7
        XOR #PAWN
        JNZ UNPAC9
        LDA TO                  ; the last rank is $20 to $27 or $90 to $97
        SUB #$28
        JC  UNPAC1
        LDA TO
        SUB #$90
        JC  UNPAC9
UNPAC1: STC PROMO,#QUEEN
        LDA PF
        AND #8
        ADD A
        STA T
        LDA PT
        AND #8
        ADD T
        JZ  UNPAC9
        ADD #0                  ; 8, 16, 24: 1, 2, 3
        SHR A
        SHR A
        SHR A
        ADD #1
        STA PROMO
UNPAC9: RET UNPACKM

; ============================================================
;  Making a move, and taking it back
; ============================================================
; ---- The piece MV goes from FROM to TO: the board, the list, the score, the key
        MACRO WORTH             ; A = what the piece in the cell \1 is worth on \2, and 128 more
        LDA \2
        LDM \1
        LMP
        LDA M+
        ENDM
        LOOSE
MOVE:   LML FROM,#BOARD
        STI #0
        LDA MV
        LML TO,#BOARD
        STA M+
        LML FROM,#SLOT
        LDA M+
        STA T
        LML TO,#SLOT
        STA M+
        LDA TO
        LML T,#LIST
        STA M+
        WORTH MV,FROM
        STA T
        WORTH MV,TO
        SUB T
        JC  MOVE1
        ADDS EL
        JNC MOVE2
        INC EH
        JMP MOVE2
        LOOSE
MOVE1:  ADDS EL                 ; it is worth less there: A is 256 too much
        JC  MOVE2
        DEC EH
MOVE2:  LDA FROM
        STA SQ
        LDA MV
        CALL PKEY
        LDA TO
        STA SQ
        LDA MV
        CALL PKEY
        RET MOVE
; ---- The key of the pawns: the piece A comes to SQ, or goes from there. That is the same: XOR its junk
        LOOSE
PKEY:   ADD #ZPAGE
        STA ZP
        AND #7                  ; ($49 and $89 are pawns)
        XOR #PAWN
        JNZ PKEY9
        LDA SQ
        LDM ZP
        LMP
        LDA M+
        XORS PK1
        LDA SQ
        ADD #8
        LDM ZP
        LMP
        LDA M+
        XORS PK2
        LDA #ZPAGE
        ADDS ZP
        LDA SQ
        LDM ZP
        LMP
        LDA M+
        XORS PK3
PKEY9:  RET PKEY
; ---- the piece CAP on SQ is no more, or it is there now: the score alone. A piece on the board counts what it is worth on its square and 128
;      too much, and RM has what is added when it goes, with that in it
        LOOSE
SCOREM: WORTH CAP,SQ            ; E = E - A + RM. (255 - A is A with all bits turned, and RM has 255 less)
        XOR #$FF
        ADDS EL
        JNC SCORM1
        INC EH
SCORM1: LML CAP,#RML
        LDA M+
        ADDS EL
        LML CAP,#RMH
        LDA M+
        ADCS EH
        RET SCOREM
        LOOSE
SCOREP: WORTH CAP,SQ            ; E = E + A + KP
        ADDS EL
        JNC SCORP1
        INC EH
SCORP1: LML CAP,#KPL
        LDA M+
        ADDS EL
        LML CAP,#KPH
        LDA M+
        ADCS EH
        RET SCOREP

        LOOSE
MAKE:   LDA EL                  ; what is needed to take it back
        LML PLY,#P_EL
        STA M+
        KEEP EH
        KEEP PK1
        KEEP PK2
        KEEP PK3
        KEEP EP
        LML FROM,#BOARD
        LDA M+
        STA MV
        TOPLY P_MV
        LDA TO
        STA CAPSQ
        LDM ROOKTO
        STI #0
        LDA EP
        JZ  MAKE1
        XOR TO                  ; does a pawn take in passing?
        JNZ MAKE0
        LDA MV
        AND #7
        XOR #PAWN
        JNZ MAKE0
        LDA TO                  ; then the taken one stands a rank nearer to where it came from: $70 and $60, $40 and $50
        XOR #$10
        STA CAPSQ
MAKE0:  STC EP,#0
MAKE1:  LML CAPSQ,#BOARD
        LDA M+
        STA CAP
        TOPLY P_CAP
        KEEP CAPSQ
        LDA CAP
        JZ  MAKE2
        LDA CAPSQ
        STA SQ
        LML A,#BOARD
        STI #0
        LML CAPSQ,#SLOT
        LDA M+
        STA CSLOT
        TOPLY P_CSLOT
        LML CSLOT,#LIST
        STI #0
        CALL SCOREM
        LDA CAP
        CALL PKEY
MAKE2:  CALL MOVE
        LDA MV
        AND #7
        XOR #PAWN
        JZ  MAKEP
        XOR #PAWN+KING
        JZ  MAKEK
MAKE9:  RET MAKE
; ---- a pawn
        LOOSE
MAKEP:  LDA PROMO
        JZ  MAKEP2
        LDA TO                  ; the pawn goes, and PROMO comes
        STA SQ
        LDA MV
        STA CAP
        CALL SCOREM
        LDA MV
        CALL PKEY
        LDA ME
        OR  PROMO
        STA CAP
        LML TO,#BOARD
        STA M+
        CALL SCOREP
        LDA CAP
        CALL PKEY
        JMP MAKE9
        LOOSE
MAKEP2: LDA FROM                ; two steps? Then a pawn beside it can take it in passing. If there is one: else it would
        XOR TO                  ;   look like another position than the same one without that right
        AND #$10
        JNZ MAKE9
        LDA OP
        ADD #PAWN
        STA T
        LDA TO
        ADD #1
        LML A,#BOARD
        LDA M+
        XOR T
        JZ  MAKEP3
        LDA TO
        SUB #1
        LML A,#BOARD
        LDA M+
        XOR T
        JNZ MAKE9
MAKEP3: LDA FROM
        ADD TO
        SHR A
        STA EP
        JMP MAKE9
; ---- a king that goes two files: the rook goes to its other side
        LOOSE
MAKEK:  LDA TO
        SUB FROM
        XOR #2
        JZ  MAKEK1
        XOR #2
        XOR #<0-2
        JNZ MAKE9
        LDA TO                  ; long
        SUB #2
        STA FROM
        ADD #3
        JMP MAKEK2
        LOOSE
MAKEK1: LDA TO
        ADD #1
        STA FROM
        SUB #2
MAKEK2: STA TO
        STA ROOKTO
        LDA ME
        ADD #ROOK
        STA MV
        CALL MOVE
        OFPLY P_FROM
        STA FROM
        OFPLY P_TO
        STA TO
        OFPLY P_MV
        STA MV
        JMP MAKE9
; ---- The key of the position after MAKE, and what goes with it: who may still castle, and how many moves it is since a capture or a pawn's move. It is
;      only needed where the search goes on: at the end of a line, where only captures are looked at, nobody asks for it, and most
;      moves are made there
        LOOSE
REKEY:  INC F50
        LDA FROM
        STA SQ
        LDA MV
        CALL ZKEY
        LDA TO
        STA SQ
        LDA PROMO
        JZ  REKEY1
        ADD ME
        JMP REKEY2
        LOOSE
REKEY1: LDA MV
REKEY2: CALL ZKEY
        GIVE CAP
        JZ  REKEY3
        STC F50,#0
        LDA CAPSQ
        STA SQ
        LDA CAP
        CALL ZKEY
REKEY3: LDA MV
        AND #7
        XOR #PAWN
        JNZ REKEY4
        STC F50,#0
REKEY4: LDA ROOKTO              ; it castled: the rook too
        JZ  REKEY5
        STA SQ
        LDA ME
        ADD #ROOK
        CALL ZKEY
        LDA TO                  ; short, it came from the right of the king's new square, long from two to the left
        SUB FROM
        JC  REKEY6
        LDA TO
        ADD #1
        JMP REKEY7
        LOOSE
REKEY6: LDA TO
        SUB #2
REKEY7: STA SQ
        LDA ME
        ADD #ROOK
        CALL ZKEY
REKEY5: OFPLY P_EP              ; the pawn that could be taken in passing before, and now
        CALL EPKEY
        LDA EP
        CALL EPKEY
        LDA CAS
        JZ  REKEY8
        LML FROM,#CMASK
        AND M+
        LML TO,#CMASK
        AND M+
        STA T
        XOR CAS
        JZ  REKEY8
        CALL CASKEY             ; the key of what was goes out, and that of what is comes in
        LDA T
        STA CAS
        CALL CASKEY
REKEY8: LDA #255                ; the other side is to move
        XORS KEY1
        RET REKEY
        LOOSE
KEEPKEY: KEEP KEY1
        KEEP KEY2
        KEEP KEY3
        KEEP KEY4
        KEEP CAS
        KEEP F50
        RET KEEPKEY
        LOOSE
UNKEY:  GIVE KEY1
        GIVE KEY2
        GIVE KEY3
        GIVE KEY4
        GIVE CAS
        GIVE F50
        RET UNKEY
; ---- The key: the piece A comes to SQ, or goes from there. That is the same: XOR its junk
        LOOSE
ZKEY:   ADD #ZPAGE
        STA ZP
        LDA SQ
        LDM ZP
        LMP
        LDA M+
        XORS KEY1
        LDA SQ
        ADD #8
        LDM ZP
        LMP
        LDA M+
        XORS KEY2
        LDA #ZPAGE
        ADDS ZP
        LDA SQ
        LDM ZP
        LMP
        LDA M+
        XORS KEY3
        LDA SQ
        ADD #8
        LDM ZP
        LMP
        LDA M+
        XORS KEY4
        RET ZKEY
; ---- and of what is not a piece: the file of the square A that a pawn has jumped over, or 0, and the rights to castle. (Junk that no piece uses:
;      no pawn stands on the first rank, nor on the last)
        LOOSE
EPKEY:  JZ  EPKEY9
        AND #7
        ADD #$20
        STA U
        LML A,#WHITE+PAWN+ZPAGE
        LDA M+
        XORS KEY1
        LDA U
        ADD #8
        LML A,#WHITE+PAWN+ZPAGE
        LDA M+
        XORS KEY3
EPKEY9: RET EPKEY
        LOOSE
CASKEY: LDA CAS
        ADD #$20
        LML A,#BLACK+PAWN+ZPAGE
        LDA M+
        XORS KEY1
        LDA CAS
        ADD #$20
        LML A,#BLACK+PAWN+ZPAGE2
        LDA M+
        XORS KEY3
        RET CASKEY

; ---- and back. Everything that is a number comes out of this ply's bytes. Only the board and the list have to be put right
        LOOSE
UNMAKE: GIVE EL
        GIVE EH
        GIVE PK1
        GIVE PK2
        GIVE PK3
        GIVE EP
        GIVE FROM
        GIVE TO
        GIVE MV
        LML FROM,#BOARD
        STA M+
        LML TO,#BOARD
        STI #0
        LML TO,#SLOT
        LDA M+
        STA T
        LML FROM,#SLOT
        STA M+
        LDA FROM
        LML T,#LIST
        STA M+
        GIVE CAP
        JZ  UNMAK1
        GIVE CAPSQ
        GIVE CSLOT
        LML CAPSQ,#SLOT
        STA M+
        LDA CAP
        LML CAPSQ,#BOARD
        STA M+
        LDA CAPSQ
        LML CSLOT,#LIST
        STA M+
        RET UNMAKE
        LOOSE
UNMAK1: LDA MV
        AND #7
        XOR #KING
        JNZ UNMAK9
        LDA TO                  ; was it castling?
        SUB FROM
        XOR #2
        JZ  UNMAK2
        XOR #2
        XOR #<0-2
        JNZ UNMAK9
        LDA TO
        SUB #2
        STA U                   ; the rook goes back to U from SQ
        ADD #3
        JMP UNMAK3
        LOOSE
UNMAK2: LDA TO
        ADD #1
        STA U
        SUB #2
UNMAK3: STA SQ
        LML A,#BOARD
        STI #0
        LDA ME
        ADD #ROOK
        LML U,#BOARD
        STA M+
        LML SQ,#SLOT
        LDA M+
        STA T
        LML U,#SLOT
        STA M+
        LDA U
        LML T,#LIST
        STA M+
UNMAK9: RET UNMAKE

; ============================================================
;  The first position: the game's moves, played from the start
;
;  The game is kept as the position that it began with and the list of its moves, and as nothing else. To take a move back is to make the list
;  shorter. And the search can do to the board what it likes, for whoever wants to know how the game stands plays it
;  through again.
; ============================================================
        LOOSE
SETUP:  LDA HN
        STA UPTO
SETUPN: LML #0,#BOARD           ; edges everywhere
        LDA #0
SETUP1: STI #EDGE
        ADD #1
        JNZ SETUP1
        LML #$FF,#BOARD
        STI #LASTONE
        STC PLY,#PLY0
        STC KEY1,#0
        STC KEY2,#0
        STC KEY3,#0
        STC KEY4,#0
        STC PK1,#0
        STC PK2,#0
        STC PK3,#0
        STC I,#0                ; White's pieces go into LIST from 0, and Black's from $20
        STC J,#$20
        STC CNT,#0
SETUP2: LML CNT,#ORDER
        LDA M+
        JZ  SETUP7
        STA KIND
        XOR #PAWN
        JNZ SETP24
SETP21: LDA I                   ; the pawns begin at the eighth place, so that the first seven say if a side has any piece
        SUB #7
        JNC SETP22
        LML I,#LIST
        STI #0
        INC I
        JMP SETP21
        LOOSE
SETP22: LDA J
        SUB #$27
        JNC SETP24
        LML J,#LIST
        STI #0
        INC J
        JMP SETP22
        LOOSE
SETP24: STC SQ,#$20
SETUP3: LML SQ,#BASE
        LDA M+
        LML SQ,#BOARD
        STA M+
        JZ  SETUP6
        STA CAP
        AND #7
        XOR KIND
        JNZ SETUP6
        LDA CAP
        JN  SETUP4
        LDA SQ
        LML I,#LIST
        STA M+
        LDA I
        LML SQ,#SLOT
        STA M+
        LML #WHITE,#KSLOT       ; (each one says that it is the king, and the last is)
        STA M+
        INC I
        JMP SETUP5
        LOOSE
SETUP4: LDA SQ
        LML J,#LIST
        STA M+
        LDA J
        LML SQ,#SLOT
        STA M+
        LML #BLACK,#KSLOT
        STA M+
        INC J
SETUP5: LDA CAP
        CALL PKEY
        LDA CAP
        CALL ZKEY
SETUP6: CALL NEXTSQ
        JNZ SETUP3
        INC CNT
        JMP SETUP2
        LOOSE
SETUP7: LML I,#LIST
        STI #$FF
        LML J,#LIST
        STI #$FF
        LML #0,#BASE            ; and what is not on the board
        LDA M+
        STA ME
        LML #1,#BASE
        LDA M+
        STA CAS
        LML #2,#BASE
        LDA M+
        STA EP
        LML #3,#BASE
        LDA M+
        STA F50
        LDA ME
        XOR #SIDES
        STA OP
        CALL CASKEY
        LDA EP
        CALL EPKEY
        LDA ME
        JNN SETUP9
        LDA #255
        XORS KEY1
SETUP9: STC CNT2,#0             ; now the moves
SETUPA: LDA KEY1
        LML CNT2,#HK1
        STA M+
        LDA KEY2
        LML CNT2,#HK2
        STA M+
        LDA KEY3
        LML CNT2,#HK3
        STA M+
        LDA CNT2
        XOR UPTO
        JZ  SETUPB
        LML CNT2,#HF
        LDA M+
        STA PF
        LML CNT2,#HT
        LDA M+
        STA PT
        CALL UNPACKM
        KEEP FROM
        KEEP TO
        CALL MAKE
        CALL REKEY
        CALL SWAP
        INC CNT2
        JMP SETUPA
        LOOSE
SETUPB: CALL TABLES             ; what is a piece worth where? And so, what is the position worth?
        STC EL,#0
        STC EH,#0
        STC SQ,#$20
SETUPC: LML SQ,#BOARD
        LDA M+
        STA CAP
        JZ  SETUPD
        CALL SCOREP
SETUPD: CALL NEXTSQ
        JNZ SETUPC
        CALL CHECKED
        STA INCHK
        RET SETUP
; ---- SQ goes on to the next of the 64 squares. A = 0 after the last
        LOOSE
NEXTSQ: INC SQ
        AND #8
        JZ  NEXTS1
        LDA #8
        ADDS SQ
NEXTS1: LDA SQ
        XOR #$A0
        RET NEXTSQ
        LOOSE
SWAP:   LDA ME
        STA OP
        XOR #SIDES
        STA ME
        RET SWAP
; ---- MVF and MVT: all legal moves at PLY. NMOVES of them
        LOOSE
LISTM:  STC NMOVES,#0
        STC DEPTH,#1            ; (all of them, and not only captures)
        LDA PLY
        SUB #1
        LML A,#P_CE
        STI #0
        CALL NOFIRST
LISTM1: CALL NEXTM
        JZ  LISTM9
        CALL MAKE
        CALL LEGAL
        JZ  LISTM2
        CALL PACKM
        LDA PF
        LML NMOVES,#MVF
        STA M+
        LDA PT
        LML NMOVES,#MVT
        STA M+
        INC NMOVES
LISTM2: CALL UNMAKE
        JMP LISTM1
        LOOSE
LISTM9: RET LISTM
; ---- no move is known yet that should be tried first
        LOOSE
NOFIRST: LML PLY,#P_TF
        STI #0
        LML PLY,#P_TT
        STI #0
        LML PLY,#P_KF1
        STI #0
        LML PLY,#P_KT1
        STI #0
        LML PLY,#P_KF2
        STI #0
        LML PLY,#P_KT2
        STI #0
        LML PLY,#P_ST
        STI #@S_CAPS
        RET NOFIRST

; ============================================================
;  TABLES: what a piece is worth on each square
;
;  The ROM has 32 numbers for each kind of piece, for the left half of the board as White sees it: the right half is the same, and Black's is
;  the same upside down. It has them twice, for the middle of the game and for its end: a king hides from queens, and without them it walks. PHASE says
;  how much of each counts, in eighths. They are mixed once for each position that is thought about, and not within the search: so the score
;  needs no other sum than this one. The numbers after them are PAWNS'.
; ============================================================
N_DOUB  = 192
N_ALONE = 193
N_BESIDE = 194
N_PASSED = 195          ; (by rank, 0 to 7)
N_OURK  = 203           ; by how far my king is from the square before my furthest passed pawn, 0 to 7,
N_THEIRK = 211          ;   and by how far the other king is. This one has only FARMORE more than it is, for it can be big
NUMBERS = 219
FARMORE = 48
        LOOSE
TABLES: STC PHASE,#0            ; count: a knight or a bishop 1, a rook 2, a queen 4
        STC MEN,#0
        STC SQ,#$20
TABLE1: LML SQ,#BOARD
        LML M+,#HEAVY
        LDA M+
        ADDS PHASE
        LML SQ,#BOARD
        LDA M+
        STA T
        AND #7
        XOR #KING
        JZ  TABLEG
        LDA T
        AND #SIDES
        ORS MEN
TABLEG: CALL NEXTSQ
        JNZ TABLE1
        LDA PHASE               ; there are 24 at the start. 16 and more: the middle. Less: half of it
        SUB #16
        LDA #8
        JNC TABLE2
        LDA PHASE
        ADD #0
        SHR A
; ---- a king alone against more than a king: that has to be won too, and needs other numbers
TABLE2: STA PHASE
        LDA MEN
        STA ALLONE
        XOR #SIDES
        JNZ TABLEH
        STA ALLONE
TABLEH: LDA ALLONE
        OR  PHASE
        XOR WASPH               ; it is what it was: then so are the tables
        JZ  TABLE9
        LDA ALLONE
        OR  PHASE
        STA WASPH
        STC I,#0                ; what is known of pawns was another phase's: forget it. (Two bytes, for one alone would be right by chance too often)
TABLE3: LML I,#PH_2
        STI #0
        LML I,#PH_3
        STI #$5A
        INC I
        JNZ TABLE3
; ---- number I = (MIDDLE x PHASE + ENDING x (8 - PHASE)) / 8. A product of numbers as small as 8 is a sum
TABLE4: STC XL,#4
        STC XH,#0
        STC CNT,#8
TABLE5: LDA CNT
        SUB #1
        SUB PHASE
        JC  TABLE6
        LML I,#ENDING
        JMP TABLE7
        LOOSE
TABLE6: LML I,#MIDDLE
TABLE7: LDA M+
        ADDS XL
        LDA #0
        ADCS XH
        DEC CNT
        JNZ TABLE5
        STC CNT,#3
TABLE8: LDA XH
        ADD #0
        SHR A
        STA XH
        LDA XL
        SHR A
        STA XL
        DEC CNT
        JNZ TABLE8
        LDA XL
        LML I,#NUMS
        STA M+
        INC I
        XOR #NUMBERS
        JNZ TABLE4
        LDA ALLONE
        JZ  TABLEI
        CALL CORNER
TABLEI: STC KIND,#PAWN
TABLEA: CALL SPREAD
        INC KIND
        XOR #KING+1
        JNZ TABLEA
        LDA ALLONE
        JZ  TABLEK
        STC SQ,#$20             ; (the king that drives the other one may go where it has to)
TABLEJ: LDA SQ
        STA PTR
        LDA ALLONE
        ADD #KING
        STA PTR+1
        LDA #128
        CALL PUTAT
        CALL NEXTSQ
        JNZ TABLEJ
; ---- and what PAWNS wants to know about the pawns of one side on one file. They are six bits, the lowest for the second rank. So there are 64 sets, and
;      what they are worth is counted here once, and only looked up there: DOUBLED numbers from 0 on, if the file has no
;      neighbour's pawn ALONE, for those of them that stand beside others or are guarded BESIDE, and ABOVE has all bits above the foremost.
;      (With five pawns on one file some would not fit into a byte. But that needs ten captures by pawns)
TABLEK: STC I,#0
TABLEB: LDA I                   ; how many bits, and which is the highest?
        STA U
        STC CNT,#0
        STC J,#0
        STC T,#0
        LDM D
        STI #$7E
TABLEC: LDA U
        JZ  TABLEE
        ADD #0
        SHR A
        STA U
        INC J                   ; (INC leaves the carry alone)
        JNC TABLED
        INC CNT
        LDA D
        STA T
TABLED: LDA D
        ADD A
        STA D
        JMP TABLEC
        LOOSE
TABLEE: LDA J
        LML I,#RANKOF
        STA M+
        LDA I
        ADD #ABOVE
        STA PTR
        LDA T
        LML PTR,#OFFILE
        STA M+
        LDA CNT                 ; the first pawn on a file is not doubled
        JZ  TABLEF
        SUB #1
TABLEF: STA J
        LDA I
        STA PTR
        LDA #N_DOUB
        CALL TIMESJ
        LDA CNT
        STA J
        LDA #ALONE
        ADDS PTR
        LDA #N_ALONE
        CALL TIMESJ
        LDA #BESIDE-ALONE
        ADDS PTR
        LDA #N_BESIDE
        CALL TIMESJ
        INC I
        XOR #64
        JNZ TABLEB
TABLE9: RET TABLES
; ---- A king alone can only be mated at the edge, and that is further away than a search sees. So its squares get other numbers, 12 more for each step away
;      from the edge: it does not want to go there, and so that is where the other side drives it
        LOOSE
CORNER: STC I,#0
CORNE1: LDA I                   ; the rank, times 4. From the other half of the board it is 7 less the rank
        AND #$1C
        STA T
        SUB #16
        JC  CORNE2
        LDA #$1C
        SUB T
        STA T
CORNE2: LDA T
        ADD #0
        SHR A
        SHR A
        STA T
        LDA I                   ; and the file
        AND #3
        ADDS T
        ADD T
        ADD T
        ADD A
        ADD A
        ADD #128
        STA U
        LDA I
        ADD #5*32
        STA T
        LDA U
        LML T,#NUMS
        STA M+
        INC I
        XOR #32
        JNZ CORNE1
        RET CORNER
; ---- the byte PTR of OFFILE = J times the number A of NUMS. Each has 128 too much, and so has the answer
        LOOSE
TIMESJ: LML A,#NUMS
        LDA M+
        SUB #128
        STA T
        LDA J
        STA U
        LDA #128
        STA D
TIMES1: LDA U
        JZ  TIMES2
        DEC U
        LDA T
        ADDS D
        JMP TIMES1
        LOOSE
TIMES2: LDA D
        LML PTR,#OFFILE
        STA M+
        RET TIMESJ
; ---- NUMS goes to the pages of the kind KIND. T is the place in half a board, SQ White's square
        LOOSE
SPREAD: STC SQ,#$20
SPREA1: LDA SQ                  ; the place in half a board: rank x 4 + file, and files e to h from the other end
        AND #7
        STA T
        SUB #4
        JC  SPREA2
        LDA #7
        SUB T
        STA T
SPREA2: LDA SQ
        SUB #$20
        AND #$70                ; (the carry is 0: SQ is not below $20)
        SHR A
        SHR A
        ADDS T
        LDA KIND                ; and 32 for each kind before
        SUB #1
        ADD A
        ADD A
        ADD A
        ADD A
        ADD A
        ADD T
        LML A,#NUMS
        LDA M+
        STA U
        LDA SQ                  ; to White's page
        STA PTR
        LDA #WHITE
        ADD KIND
        STA PTR+1
        LDA U
        CALL PUTAT
        LDA SQ                  ; and to Black's, less and not more, with the ranks the other way round: $20 to $90 are $90 to $20
        XOR #$F0
        SUB #$40
        STA PTR
        LDA #BLACK
        ADD KIND
        STA PTR+1
        LDA #0
        SUB U
        CALL PUTAT
        CALL NEXTSQ
        JNZ SPREA1
        RET SPREAD
; ---- A goes to the address in PTR. A cannot hold the byte and an address at once: so the page is left in PARK first, at the same low half,
;      and LMH M+ fetches it from there
        LOOSE
PUTAT:  STA VAL
        LDA PTR+1
        LML PTR,#PARK
        STA M+
        LDA VAL
        LML PTR,#PARK
        LMH M+
        STA M+
        RET PUTAT

; ============================================================
;  The search
;
;  It is a loop through NODE, LOOPM, GO, DOWN and LEAVE, and no routine calls itself: what a ply has to remember lies in its bytes P_...
;  So it can stop at GO, and all it knows is in RAM.
; ============================================================
INF     = $8000+16000
MATE    = $8000+15000           ; mate at once. Each move later is 1 less
MATEH   = $BA                   ; a high half of a score from here up is a mate: 14,848 and more
DRAWN   = $8000
U_SEEN  = 1                     ; USE: the table of positions,
U_NULL  = 2                     ;   leaving out a move,
U_LATE  = 4                     ;   late moves not so deep,
U_FUT   = 8                     ;   no quiet moves without hope,
U_MIN   = 16                    ;   no captures that win too little,
U_BAD   = 32                    ;   a big piece takes a guarded small one: later, or not at all
U_NEAR  = 64                    ;   at first only a score near the last depth's is expected
U_GOOD  = 128                   ;   quiet moves to squares that were good lately come before the other quiet ones
ISGOOD  = 8                     ;   (from this number on)
NEAR    = 30                    ; and so near: a third of a pawn
MARGIN1 = 100                   ; what a quiet move may bring at most, one move before the end,
MARGIN2 = 250                   ;   and two
SPARE   = 16                    ; and a capture beside what it takes: 2 pawns
LATE1   = 4                     ; which move is late,
LATE2   = 12                    ;   and which is very late
C_NODE  = 33                    ; what a position costs, in 64 steps,
C_CAPS  = 30                    ;   and to look for its captures
        MACRO TICK              ; the time goes on by \1 times 64 steps. To \2 if TL runs over
        LDA #\1
        ADDS TL
        JC  \2
        ENDM
        MACRO OVERA             ; V - A: the carry is 1 if V is less than ME is sure of
        LDA VL
        LML PLY,#P_AL
        SUB M+
        LDA VH
        LML PLY,#P_AH
        SBB M+
        ENDM
        MACRO OVERB             ; V - B: the carry is 0 if the other side will not let ME have this
        LDA VL
        LML PLY,#P_BL
        SUB M+
        LDA VH
        LML PLY,#P_BH
        SBB M+
        ENDM
        MACRO TAKEB             ; V = B
        GIVEV P_BL,P_BH
        ENDM
        MACRO GIVEV
        LML PLY,#\1
        LDA M+
        STA VL
        LML PLY,#\2
        LDA M+
        STA VH
        ENDM

        LOOSE
NODE:   TICK C_NODE,NODET
NODE1:  LDA PLY
        XOR #PLYTOP
        JZ  LEAF
        KEEP INCHK
        KEEP DEPTH
        JZ  CAPNODE
; ---- was this position here before, in the game or on the way here? Then it is a draw. So its key goes to the game's keys
        LDA HN
        ADD PLY
        SUB #PLY0
        STA J
        LDA KEY1
        LML J,#HK1
        STA M+
        LDA KEY2
        LML J,#HK2
        STA M+
        LDA KEY3
        LML J,#HK3
        STA M+
        LDA PLY
        XOR #PLY0
        JZ  NODER
        LDA F50
        SUB #4
        JC  NODE5
        LDA F50
        SUB #100
        JNC DRAW
        LDA F50                 ; only as far back as the last capture, or the last move of a pawn, and only every second position
        ADD #0
        SHR A
        STA I
NODE2:  DEC I
        JZ  NODE5
        LDA J
        SUB #2
        STA J
        JC  NODE5
        SUB #2                  ; (the last but one can be no other than a new one)
        JC  NODE5
        LML A,#HK1
        LDA M+
        XOR KEY1
        JNZ NODE2
        LDA J
        SUB #2
        LML A,#HK2
        LDA M+
        XOR KEY2
        JNZ NODE2
        LDA J
        SUB #2
        LML A,#HK3
        LDA M+
        XOR KEY3
        JNZ NODE2
DRAW:   LDM VL
        STI #<DRAWN
        STI #>DRAWN
        JMP LEAVE
        LOOSE
NODER:  CALL PROBE              ; the first position has to give a move. What was best there one move less deep is tried first
        LDA FULL
        JZ  NODE6
        LDA BESTF
        TOPLY P_TF
        LDA BESTT
        TOPLY P_TT
        JMP NODE6
; ---- has the table of positions this one, as deep as is wanted now?
        LOOSE
NODE5:  CALL PROBE
        JNZ LEAVE
NODE6:  CALL KEEPKEY
        LDA PLY                 ; it has no captures of its own yet: whoever comes below begins after those of the ply above
        SUB #1
        LML A,#P_CE
        LDA M+
        TOPLY P_CE
        LML PLY,#P_FUT
        STI #0
        LDA INCHK
        JNZ NODE9
        CALL EVAL
        LDA DEPTH
        SUB #3
        JC  FUTILE
; ---- Leaving out a move. If the position is so good that the other side could move twice and it would still be too good, then it is too good.
;      That is looked for two moves less deep, so it costs little. It is wrong only where any move is worse than none: so not with
;      a king and pawns alone. And not twice in a row
        LDA USE
        AND #U_NULL
        JZ  NODE9
        LDA PLY
        SUB #1
        LML A,#P_FROM
        LDA M+
        JZ  NODE9
        LDA PLY
        XOR #PLY0
        JZ  NODE9
        OVERB
        JC  NODE9
        LML PLY,#P_BH           ; (a mate cannot be proved like this)
        LDA M+
        SUB #MATEH
        JNC NODE9
        LML ME,#LBASE           ; a piece? The first seven places of a side's list are for them
        LDA M+
        LML A,#LIST
        LDA M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        JZ  NODE9
        KEEP EP
        LML PLY,#P_FROM         ; (no square: that says which move it was)
        STI #0
        LDA EP
        CALL EPKEY
        STC EP,#0
        LDA #255
        XORS KEY1
        STC F50,#0
        STC GIVES,#0
        LDA DEPTH
        SUB #3
        STA ND
        LDA #0                  ; only one thing is asked: is it still B or more? So the window is B - 1 to B
        LML PLY,#P_BL
        SUB M+
        STA NAL
        LDA #0
        LML PLY,#P_BH
        SBB M+
        STA NAH
        LDA NAL
        ADD #1
        STA NBL
        LDA NAH
        ADC #0
        STA NBH
        JMP DOWN
        LOOSE
NULLED: GIVE KEY1               ; and what came of it. (LEAVE has turned V round already)
        GIVE KEY3
        GIVE EP
        GIVE F50
        OVERB
        JC  NODE9
        JMP TOOGOOD
; ---- Quiet moves without hope. One or two moves before the end of a line, and the position is worse than what ME is sure of, by more than a quiet move
;      brings: then only captures are looked at
        LOOSE
FUTILE: LDA USE
        AND #U_FUT
        JZ  NODE9
        LDA DEPTH
        SUB #1
        JZ  FUTIL1
        LDA #<MARGIN2
        ADD VL
        STA T
        LDA VH
        ADC #>MARGIN2
        JMP FUTIL2
        LOOSE
FUTIL1: LDA #<MARGIN1
        ADD VL
        STA T
        LDA VH
        ADC #>MARGIN1
FUTIL2: STA U
        LDA T
        LML PLY,#P_AL
        SUB M+
        LDA U
        LML PLY,#P_AH
        SBB M+
        JNC NODE9
        LML PLY,#P_FUT
        STI #1
NODE9:  LML PLY,#P_NM
        STI #0
        LML PLY,#P_FL
        STI #2
        LML PLY,#P_BF
        STI #0
        LML PLY,#P_ST
        STI #@S_TABLE
        JMP LOOPM

; ---- The end of a line: from here only captures. ME need not take anything, so the position is worth at least what it is worth now
        LOOSE
CAPNODE: CALL EVAL
        OVERB
        JNC TOOGOOD
        LML PLY,#P_ST
        STI #@S_CAPS
        OVERA
        JC  CAPNO1
        LDA VL                  ; it is better than what ME is sure of
        TOPLY P_AL
        LDA VH
        TOPLY P_AH
        LML PLY,#P_MIN
        STI #0
        JMP LOOPM
        LOOSE
CAPNO1: LDA USE                 ; It is worse. By how much? A capture has to win that, less two pawns. In captures' units, 8 for a pawn, that is
        AND #U_MIN              ;   the difference / 12.5, and /16 + /64 is near enough
        JZ  CAPNO4
        LML PLY,#P_AL
        LDA M+
        SUB VL
        STA T
        LML PLY,#P_AH
        LDA M+
        SBB VH
        STA U
        SUB #7
        JNC CAPNO5              ; 18 pawns: nothing wins that
        LDA U
        ADD A
        ADD A
        ADD A
        ADD A
        STA U
        LDA T
        ADD #0
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        ADDS U
        ADD #0
        SHR A
        ADD #0
        SHR A
        ADD U
        ADD #ORDINARY
        SUB #SPARE
        JNC CAPNO3
CAPNO4: LDA #0
CAPNO3: TOPLY P_MIN
        JMP LOOPM
        LOOSE
CAPNO5: GIVEV P_AL,P_AH
        JMP LEAVE
        LOOSE
LEAF:   CALL EVAL
        JMP LEAVE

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
NODET2: LDA BESTF               ; without a move it cannot stop
        JZ  NODE1
        JMP TIMEUP

; ---- The next move
        LOOSE
SKIP:   CALL UNMAKE             ; it was not legal
LOOPM:  CALL NEXTM
        JZ  DRY
        LDA DEPTH
        JZ  LOOP1
        OFPLY P_FUT
        JZ  LOOP1
        OFPLY P_NM              ; no hope for quiet moves. (But one move has to be there, or it would look like mate)
        JZ  LOOP1
        LML TO,#BOARD
        LDA M+
        OR  PROMO
        JZ  DRY
LOOP1:  CALL MAKE
        CALL LEGAL
        JZ  SKIP
        CALL CHECKS
GO:     LDA LSR                 ; a key? Then stop here. THINK goes on at GO
        AND #1
        JNZ STOPIT
        LDA DEPTH
        JZ  WHOLE
        STA ND
        KEEP PROMO
        KEEP GIVES
        JNZ GO1                 ; a check costs no depth: what comes after it is forced
        DEC ND
        JZ  GO2
GO1:    CALL REKEY
GO2:    KEEP ND
        LML PLY,#P_NM
        LDA #1
        ADDS M+
        STA CNT
        LML PLY,#P_SC
        STI #0
        XOR #1
        JZ  WHOLE               ; the first move has the whole window
; ---- All others have to show first that they are better than it at all. For that question the window is as narrow as can be, and so it is
;      answered faster. And late moves, that nobody hoped for, are looked at one move less deep, or two
        LML PLY,#P_SC
        STI #1
        LDA USE
        AND #U_LATE
        JZ  NARROW
        LDA CNT
        SUB #LATE1
        JC  NARROW
        LDA DEPTH
        SUB #3
        JC  NARROW
        LDA CAP
        OR  PROMO
        OR  INCHK
        OR  GIVES
        JNZ NARROW
        LML PLY,#P_SC
        STI #2
        DEC ND
        LDA CNT
        SUB #LATE2
        JC  NARROW
        LDA DEPTH
        SUB #5
        JC  NARROW
        DEC ND
NARROW: LDA #0                  ; the next ply's B is -A, and its A one less
        LML PLY,#P_AL
        SUB M+
        STA NBL
        LDA #0
        LML PLY,#P_AH
        SBB M+
        STA NBH
        LDA NBL
        SUB #1
        STA NAL
        LDA NBH
        SBB #0
        STA NAH
        JMP DOWN
        LOOSE
WHOLE:  LDA #0
        LML PLY,#P_AL
        SUB M+
        STA NBL
        LDA #0
        LML PLY,#P_AH
        SBB M+
        STA NBH
        LDA #0
        LML PLY,#P_BL
        SUB M+
        STA NAL
        LDA #0
        LML PLY,#P_BH
        SBB M+
        STA NAH
; ---- down to the other side's answer
DOWN:   INC PLY
        LDA NAL
        TOPLY P_AL
        LDA NAH
        TOPLY P_AH
        LDA NBL
        TOPLY P_BL
        LDA NBH
        TOPLY P_BH
        LDA DEPTH
        JZ  DOWN1
        LDA ND
        STA DEPTH
DOWN1:  LDA GIVES
        STA INCHK
        LDA ME
        STA OP
        XOR #SIDES
        STA ME
        JMP NODE

        LOOSE
STOPIT: CALL POLL
        LDM STATE
        STI #1
        LDA #0
        RET THINK

; ---- No move is left at this ply
        LOOSE
DRY:    LDA DEPTH
        JZ  DRY1
        OFPLY P_NM
        JZ  NOMOVE
        CALL STORE
DRY1:   GIVEV P_AL,P_AH
        JMP LEAVE
        LOOSE
NOMOVE: LDA INCHK               ; there never was one: mate, or stalemate
        JZ  DRAW
        LDA PLY                 ; mate later is better than mate now
        SUB #PLY0
        ADD #<0-MATE
        STA VL
        LDA #>$10000-MATE
        ADC #0
        STA VH
; ---- V is what the position is worth to ME. Back up to the move that led here
LEAVE:  LDA PLY
        XOR #PLY0
        JZ  ROOTED              ; the first position of all: the search is done
        DEC PLY
        LDA ME
        STA OP
        XOR #SIDES
        STA ME
        LDA #0
        SUB VL
        STA VL
        LDA #0
        SBB VH
        STA VH
        GIVE INCHK
        GIVE DEPTH
        OFPLY P_FROM
        JZ  NULLED
        LML PLY,#P_AL           ; is the move worth more to ME than it was sure of?
        LDA M+
        SUB VL
        LML PLY,#P_AH
        LDA M+
        SBB VH
        JC  BETTER
        CALL UNMAKE
        LDA DEPTH
        JZ  LOOPM
        OFPLY P_ND
        JZ  LOOPM
        CALL UNKEY
        JMP LOOPM
        LOOSE
BETTER: LDA DEPTH
        JZ  BETTE3
        OFPLY P_SC
        JZ  BETTE2
        XOR #1
        JZ  BETTE1
        LML PLY,#P_SC           ; it was not looked at as deep as it should be: again. (It is still on the board)
        STI #1
        GIVE ND
        GIVE GIVES
        JMP NARROW
        LOOSE
BETTE1: OVERB
        JNC BETTE2
        LML PLY,#P_SC           ; it is better, but the narrow window does not say by how much: again
        STI #0
        GIVE ND
        GIVE GIVES
        JMP WHOLE
        LOOSE
BETTE2: CALL UNMAKE
        CALL UNKEY
        GIVE PROMO
        CALL PACKM
        LDA PF
        TOPLY P_BF
        LDA PT
        TOPLY P_BT
        OVERB
        JNC CUTOFF
        LML PLY,#P_FL
        STI #3
NEWA:   LDA VL                  ; so much ME is sure of now
        TOPLY P_AL
        LDA VH
        TOPLY P_AH
        JMP LOOPM
        LOOSE
BETTE3: CALL UNMAKE
        OVERB
        JC  NEWA
        JMP TOOGOOD
; ---- the move is so good that the other side will not let it come to this position: nothing else has to be looked at. If it is a quiet one, it may be
;      as good in the next position at this ply
        LOOSE
CUTOFF: LML PLY,#P_FL
        STI #1
        LDA CAP
        OR  PROMO
        JNZ CUTOF1
        CALL PRAISE
        LDA TO
        LML PLY,#P_KT1
        XOR M+
        JNZ CUTOF2
        LDA FROM
        LML PLY,#P_KF1
        XOR M+
        JZ  CUTOF1
CUTOF2: OFPLY P_KF1
        TOPLY P_KF2
        OFPLY P_KT1
        TOPLY P_KT2
        LDA FROM
        TOPLY P_KF1
        LDA TO
        TOPLY P_KT1
CUTOF1: GIVEV P_BL,P_BH
        LDA VL
        TOPLY P_AL
        LDA VH
        TOPLY P_AH
        CALL STORE
TOOGOOD: GIVEV P_BL,P_BH
        JMP LEAVE
; ---- Which quiet moves are worth looking at first? If a knight on f5 was too good for the other side in a hundred lines, then a move to f5 is a
;      good guess in the next one too. So GOOD has a number for each square and side: a quiet move that was too good adds the square of its DEPTH there,
;      up to 127. From 8 on the square is a good one, and moves to it come in the first of two rounds. AGING halves all of them when a
;      new depth begins, for what was long ago counts less.
;      But if a square became a good one between a position's two rounds, its move would be in neither. So SINCE says at what HOUR it became one, and
;      a position believes only what was so when its own first round began
        LOOSE
PRAISE: LDA USE
        AND #U_GOOD
        JZ  PRAIS9
        STC T,#127
        LDA DEPTH
        SUB #11
        JNC PRAIS2
        STC T,#0
        LDA DEPTH
        STA U
PRAIS1: LDA DEPTH
        ADDS T
        DEC U
        JNZ PRAIS1
PRAIS2: LDA ME
        AND #$80
        XOR TO
        STA U
        LML U,#GOOD
        LDA M+
        ADD T
        JNN PRAIS3
        LDA #127
PRAIS3: LML U,#GOOD
        STA M+
        SUB #ISGOOD
        JC  PRAIS9
        LML U,#SINCE            ; is it one already?
        LDA M+
        XOR #$FF
        JNZ PRAIS9
        LDA HOUR                ; (there are 127 hours. It never came to that)
        XOR #127
        JZ  PRAIS9
        INC HOUR
        LML U,#SINCE
        STA M+
PRAIS9: RET PRAISE
        LOOSE
AGING:  STC I,#0
        STC HOUR,#0
AGING1: LML I,#GOOD
        LDA M+
        STA T
        SUB #ISGOOD
        LDA #0                  ; $FF if it is less, and else 0: from the first hour on
        SBB #0
        LML I,#SINCE
        STA M+
        LDA T
        ADD #0
        SHR A
        LML I,#GOOD
        STA M+
        INC I
        JNZ AGING1
        RET AGING

; ============================================================
;  The table of positions: what was found out about a position is kept, for it often comes again by another order of the same moves
; ============================================================
        MACRO SEENAT            ; MAR = this position's byte in the block of pages that HP is in
        LDA KEY1
        LDM HP
        LMP
        ENDM
        MACRO BLOCK             ; HP goes on to another block: \1 more
        LDA #<\1
        ADDS HP
        ENDM
; ---- PROBE: A = 0: not enough is known. P_TF and P_TT are the move that was best, or 0. Else V is the score
        LOOSE
PROBE:  LML PLY,#P_TF
        STI #0
        LML PLY,#P_TT
        STI #0
        LDA USE
        AND #U_SEEN
        JZ  PROBE9
        LDA KEY2
        AND #15
        ADD #T_K2
        STA HP
        SEENAT
        LDA M+
        XOR KEY2
        JNZ PROBE8
        BLOCK T_K3-T_K2
        SEENAT
        LDA M+
        XOR KEY3
        JNZ PROBE8
        BLOCK T_K4-T_K3
        SEENAT
        LDA M+
        XOR KEY4
        JNZ PROBE8
        BLOCK T_DF-T_K4
        SEENAT
        LDA M+
        STA U
        BLOCK T_F-T_DF
        SEENAT
        LDA M+
        TOPLY P_TF
        BLOCK T_T-T_F
        SEENAT
        LDA M+
        TOPLY P_TT
        LDA PLY
        XOR #PLY0
        JZ  PROBE9
        LDA DEPTH               ; as deep as is wanted now?
        ADD A
        ADD A
        STA T
        LDA U
        SUB T
        JC  PROBE8
        BLOCK T_L-T_T
        SEENAT
        LDA M+
        STA VL
        BLOCK T_H-T_L
        SEENAT
        LDA M+
        STA VH
        SUB #MATEH              ; a mate in so many moves from there is one in PLY moves more from the first position
        JC  PROBE2
        LDA PLY
        SUB #PLY0
        STA T
        LDA VL
        SUB T
        STA VL
        LDA VH
        SBB #0
        STA VH
        JMP PROBE3
        LOOSE
PROBE2: LDA VH
        SUB #<$100-MATEH
        JNC PROBE3
        LDA PLY
        SUB #PLY0
        ADDS VL
        LDA #0
        ADCS VH
PROBE3: LDA U
        AND #1
        JZ  PROBE4
        OVERB                   ; it is at least V, and that is B or more
        JC  PROBE4
        GIVEV P_BL,P_BH
        JMP PROBEY
        LOOSE
PROBE8: LDA #0
        RET PROBE
        LOOSE
PROBE4: LDA U
        AND #2
        JZ  PROBE9
        LML PLY,#P_AL           ; it is at most V, and that is no more than A
        LDA M+
        SUB VL
        LML PLY,#P_AH
        LDA M+
        SBB VH
        JC  PROBE5
        GIVEV P_AL,P_AH
        JMP PROBEY
        LOOSE
PROBE5: LDA U
        AND #3
        XOR #3
        JZ  PROBEY
        LDA #0
        RET PROBE
        LOOSE
PROBEY: LDA #1
PROBE9: RET PROBE
; ---- STORE: this position's score is A. P_FL says what that means
        MACRO PUTSEEN           ; the cell \1 goes to the table. (As in PUTAT: the high half of the address waits in PARK)
        LDA HP
        LML KEY1,#PARK
        STA M+
        LDA \1
        LML KEY1,#PARK
        LMH M+
        STA M+
        ENDM
        LOOSE
STORE:  LDA USE
        AND #U_SEEN
        JZ  STORE9
        LDA KEY2
        AND #15
        ADD #T_K2
        STA HP
        PUTSEEN KEY2
        BLOCK T_K3-T_K2
        PUTSEEN KEY3
        BLOCK T_K4-T_K3
        PUTSEEN KEY4
        LDA DEPTH
        ADD A
        ADD A
        STA T
        OFPLY P_FL
        ORS T
        BLOCK T_DF-T_K4
        PUTSEEN T
        GIVEV P_AL,P_AH
        SUB #MATEH              ; a mate: from here, and not from the first position
        JC  STORE2
        LDA PLY
        SUB #PLY0
        ADDS VL
        LDA #0
        ADCS VH
        JMP STORE3
        LOOSE
STORE2: LDA VH
        SUB #<$100-MATEH
        JNC STORE3
        LDA PLY
        SUB #PLY0
        STA T
        LDA VL
        SUB T
        STA VL
        LDA VH
        SBB #0
        STA VH
STORE3: BLOCK T_L-T_DF
        PUTSEEN VL
        BLOCK T_H-T_L
        PUTSEEN VH
        OFPLY P_BF              ; the best move. If none was better than A, the one that was known before
        JZ  STORE4
        STA PF
        OFPLY P_BT
        STA PT
        JMP STORE5
        LOOSE
STORE4: OFPLY P_TF
        STA PF
        OFPLY P_TT
        STA PT
STORE5: BLOCK T_F-T_H
        PUTSEEN PF
        BLOCK T_T-T_F
        PUTSEEN PT
STORE9: RET STORE

; ============================================================
;  EVAL: V = what the position is worth to ME, as it stands
;
;  That is the pieces on their squares, which every move keeps up to date in EL and EH, and what the pawns are worth together. Most moves are
;  not a pawn's: so that is counted once, and then kept by the pawns' key. What is left to do here is what the other pieces have to do with
;  the pawns: a passed pawn needs its king near, and the other king far away.
; ============================================================
NOSTOP  = 400                   ; what a pawn is worth beside all that, if nobody can stop it
FEWMEN  = 3                     ;   and that is only asked if PHASE is less
        MACRO SQUAREOF          ; MAR = where LIST has the king of \1
        LML #\1,#KSLOT
        LML M+,#LIST
        ENDM
        LOOSE
EVAL:   LML PK1,#PH_2
        LDA M+
        XOR PK2
        JNZ EVALP
        LML PK1,#PH_3
        LDA M+
        XOR PK3
        JNZ EVALP
        LDA EL
        LML PK1,#PH_L
        ADD M+
        STA VL
        LDA EH
        LML PK1,#PH_H
        ADC M+
        XOR #$80
        STA VH
        LML PK1,#PH_PW
        LDA M+
        JNZ EVALW
EVAL2:  LML PK1,#PH_PB
        LDA M+
        JNZ EVALB
EVAL0:  LDA ALLONE
        JNZ EVALA
EVAL3:  LDA ME
        JN  EVAL1
        RET EVAL
; ---- one side has nothing but its king. The other king has to come near: 16 for each step
        LOOSE
EVALA:  SQUAREOF WHITE
        LDA M+
        STA T
        SQUAREOF BLACK
        LDA M+
        SUB T
        LML A,#FAR
        LDA #7
        SUB M+
        ADD A
        ADD A
        ADD A
        ADD A
        STA T
        LDA ALLONE
        JN  EVALA1
        LDA T
        ADDS VL
        LDA #0
        ADCS VH
        JMP EVAL3
        LOOSE
EVALA1: LDA VL
        SUB T
        STA VL
        LDA VH
        SBB #0
        STA VH
        JMP EVAL3
        LOOSE
EVAL1:  LDA #0
        SUB VL
        STA VL
        LDA #0
        SBB VH
        STA VH
        RET EVAL
; ---- White's furthest passed pawn, and Black's: A is the square before it. V = V + both numbers - 128 - FARMORE
        LOOSE
EVALW:  STA PW
        SQUAREOF WHITE
        LDA M+
        SUB PW
        STA T
        SQUAREOF BLACK
        LDA M+
        SUB PW
        CALL KINGS
        ADDS VL
        LDA U
        ADCS VH
        LDA PHASE               ; (with more pieces than that on the board there is always one that can stop it)
        SUB #FEWMEN
        JNC EVAL2
        LDA PW
        STA FP
        AND #7
        ADD #$90
        STA T
        SQUAREOF BLACK
        LDA M+
        SUB T
        STA F
        LDA ME                  ; (0 if White is to move)
        XOR #WHITE
        STA S
        STC I,#$20
        CALL FREE
        JZ  EVAL2
        LDA #<NOSTOP
        ADDS VL
        LDA #>NOSTOP
        ADCS VH
        JMP EVAL2
        LOOSE
EVALB:  STA PB
        SQUAREOF BLACK
        LDA M+
        SUB PB
        STA T
        SQUAREOF WHITE
        LDA M+
        SUB PB
        CALL KINGS
        LDA VL
        SUB T
        STA VL
        LDA VH
        SBB U
        STA VH
        LDA PHASE
        SUB #FEWMEN
        JNC EVAL0
        LDA PB                  ; as Black sees it
        XOR #$F0
        SUB #$40
        STA FP
        AND #7
        ADD #$20
        STA T
        SQUAREOF WHITE
        LDA M+
        SUB T
        STA F
        LDA ME
        XOR #BLACK
        STA S
        STC I,#0
        CALL FREE
        JZ  EVAL0
        LDA VL
        SUB #<NOSTOP
        STA VL
        LDA VH
        SBB #>NOSTOP
        STA VH
        JMP EVAL0
; ---- Can nobody stop the pawn before the square FP? (As its own side sees it, on the way to rank $90.) A = 0: somebody can. Its enemy needs a piece, or
;      a king that comes in time to the square where the pawn becomes a queen, or beside it to take her. F is what lies between the
;      king and that square. S = 0: the pawn is to move. I = the enemy's place in LIST
        LOOSE
FREE:   LDA FP                  ; the moves that it needs, times 16. From $30, the second rank, it goes two at once
        AND #$F0
        XOR #$40
        JZ  FREE1
        XOR #$40
        STA T
        LDA #$A0
        SUB T
        JMP FREE2
        LOOSE
FREE1:  LDA #$50
FREE2:  STA T
        LDA S
        JZ  FREE3
        LDA #16
        ADDS T
FREE3:  LML F,#FAR              ; and those that the king needs
        LDA M+
        ADD A
        ADD A
        ADD A
        ADD A
        SUB T
        JC  FREE9
        JZ  FREE9
FREE4:  LML I,#LIST             ; it comes too late. Has it anything but pawns?
        LDA M+
        JZ  FREE5
        STA T
        XOR #$FF
        JZ  FREE8
        LML T,#BOARD
        LDA M+
        AND #7
        XOR #PAWN
        JZ  FREE5
        XOR #PAWN+KING
        JNZ FREE9
FREE5:  INC I
        JMP FREE4
        LOOSE
FREE8:  LDA #1
        RET FREE
        LOOSE
FREE9:  LDA #0
        RET FREE
; ---- T and A are the differences of the kings' squares and the square before the pawn, my king's first. A and T = what that is worth, and U the high half
        LOOSE
KINGS:  LML A,#FAR
        LDA M+
        ADD #N_THEIRK
        LML A,#NUMS
        LDA M+
        STA U
        LML T,#FAR
        LDA M+
        ADD #N_OURK
        LML A,#NUMS
        LDA M+
        ADD U
        STA T
        LDA #0
        ADC #0
        STA U
        LDA T
        SUB #128+FARMORE
        STA T
        LDA U
        SBB #0
        STA U
        LDA T
        RET KINGS

; ---- these pawns are new
        LOOSE
EVALP:  CALL PAWNS
        LDA PK2
        LML PK1,#PH_2
        STA M+
        LDA PK3
        LML PK1,#PH_3
        STA M+
        LDA XL
        LML PK1,#PH_L
        STA M+
        LDA XH
        LML PK1,#PH_H
        STA M+
        LDA PW
        LML PK1,#PH_PW
        STA M+
        LDA PB
        LML PK1,#PH_PB
        STA M+
        JMP EVAL

; ============================================================
;  PAWNS: X = what the pawns are worth together, as White sees it. PW and PB = the squares before the passed pawns that have come furthest
;
;  The pawns of one side on one file are a byte: a bit for each, the lowest for the second rank and the sixth for the last but one. Each side sees its
;  own second rank as the lowest. So FILES has four rows of eight files: White's pawns and Black's as White sees them, and Black's and
;  White's as Black does. Then a question about a file is an AND. Is there a pawn beside? The OR of both neighbours says so. Which
;  ones does a neighbour guard? Those whose bit is one higher. Can an enemy stop the foremost? If one of the three files
;  before it has a bit above it.
; ============================================================
SIDEW   = $01                   ; FILES: the first file of White, as White sees it (files 0 and 9 are beside the board, and always 0),
SIDEB   = $21                   ;   and of Black, as Black sees it. The enemy's are $10 further, seen from the same side
ALONE   = 64                    ; the parts of OFFILE
BESIDE  = 128
ABOVE   = 192
        MACRO PUTPAWN           ; the pawn on SQ goes to the row \1 of files. \2 is 0 if White counts the ranks, and 8 for Black
        LDA SQ
        ADD #\2
        LML A,#BITS
        LDA M+
        STA T
        LDA F
        ADD #\1
        STA U
        LML A,#FILES
        LDA M+
        OR  T
        LML U,#FILES
        STA M+
        ENDM
        MACRO ADDX              ; X = X + the byte that MAR points to
        LDA M+
        ADDS XL
        LDA #0
        ADCS XH
        ENDM
        MACRO TURNX             ; X = -X
        LDA #0
        SUB XL
        STA XL
        LDA #0
        SBB XH
        STA XH
        ENDM
        LOOSE
PAWNS:  LML #0,#FILES
        BYTES 0,0,0,0,0,0,0,0,0,0
        LML #$10,#FILES
        BYTES 0,0,0,0,0,0,0,0,0,0
        LML #$20,#FILES
        BYTES 0,0,0,0,0,0,0,0,0,0
        LML #$30,#FILES
        BYTES 0,0,0,0,0,0,0,0,0,0
        STC I,#7                ; the places before are for pieces
PAWNS1: LML I,#LIST
        LDA M+
        JZ  PAWNS2
        STA SQ
        XOR #$FF
        JZ  PAWNS3
        LML SQ,#BOARD           ; (a pawn that became a piece keeps its place in the list)
        LDA M+
        XOR #WHITE+PAWN
        JNZ PAWNS2
        LDA SQ
        AND #7
        STA F
        PUTPAWN SIDEW,0
        PUTPAWN SIDEB+$10,8
PAWNS2: INC I
        JMP PAWNS1
        LOOSE
PAWNS3: STC I,#$27
PAWNS4: LML I,#LIST
        LDA M+
        JZ  PAWNS5
        STA SQ
        XOR #$FF
        JZ  PAWNS6
        LML SQ,#BOARD
        LDA M+
        XOR #BLACK+PAWN
        JNZ PAWNS5
        LDA SQ
        AND #7
        STA F
        PUTPAWN SIDEB,8
        PUTPAWN SIDEW+$10,0
PAWNS5: INC I
        JMP PAWNS4
        LOOSE
PAWNS6: STC XL,#0
        STC XH,#0
        STC PB,#0
        STC S,#SIDEW
        STC F,#SIDEW
        STC BR,#0
; ---- What a side's files are worth is added to X. Then X is turned round, for the other side sees it so, and that one's are added. A number
;      has 128 too much, but both sides add just 16 of them, and so that comes to nothing
PAWNS7: LML F,#FILES
        LDA M+
        JZ  EMPTY
        STA FP
        LML A,#OFFILE           ; doubled?
        ADDX
        LDA F                   ; a pawn on a file beside it?
        SUB #1
        LML A,#FILES
        LDA M+
        STA T
        LDA F
        ADD #1
        LML A,#FILES
        LDA M+
        OR  T
        JZ  NOBODY
        STA T                   ; those right beside one, or guarded by one: that is one rank further than the guard
        ADD A
        OR  T
        AND FP
        ADD #BESIDE
        JMP PAWNS8
        LOOSE
NOBODY: LDA FP
        ADD #ALONE
PAWNS8: LML A,#OFFILE
        ADDX
        LDA F                   ; can the enemy still stop the foremost?
        ADD #$0F
        LML A,#FILES
        LDA M+
        OR  M+
        OR  M+
        STA T
        LDA FP
        ADD #ABOVE
        LML A,#OFFILE
        LDA M+
        AND T
        JZ  PASSED
PAWNS9: INC F
        AND #15
        XOR #9
        JNZ PAWNS7
        TURNX
        LDA S
        XOR #SIDEW
        JNZ PAWN10
        LDA PB                  ; now Black's
        STA PW
        STC PB,#0
        STC S,#SIDEB
        STC F,#SIDEB
        STC BR,#0
        JMP PAWNS7
        LOOSE
PAWN10: RET PAWNS
        LOOSE
EMPTY:  INC XH                  ; (two times 128 and nothing else)
        JMP PAWNS9
; ---- a passed pawn: the further the better. (Not one of the 16: so without the 128)
        LOOSE
PASSED: LML FP,#RANKOF
        LDA M+
        STA T
        ADD #N_PASSED
        LML A,#NUMS
        LDA M+
        SUB #128
        JC  PASSE1
        ADDS XL
        LDA #0
        ADCS XH
        JMP PASSE2
        LOOSE
PASSE1: ADDS XL                 ; (it is below 0: so its high half is 255)
        LDA #255
        ADCS XH
PASSE2: LDA T                   ; the square before it, as its side sees it
        ADD #3
        ADD A
        ADD A
        ADD A
        ADD A
        ADD F
        SUB S
        STA T
        LDA BR                  ; the furthest so far? (Of two on one rank the one on the right)
        SUB T
        JNC PAWNS9
        LDA T
        STA BR
        STA PB
        LDA S
        XOR #SIDEW
        JZ  PAWNS9
        LDA T                   ; for Black turn it round, $20 to $90 and $90 to $20
        XOR #$F0
        SUB #$40
        STA PB
        JMP PAWNS9

; ============================================================
;  What to think about
;
;  Its own move: one move deep, two, three, until the time is over. What was best so far is tried first, so each depth takes less time than it would
;  by itself, and there is always a move.
;  Your move: see YOURS.
; ============================================================
DONE    = 60                    ; FULL and R_DEP: there is nothing more to find out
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
        LML #0,#MVF
        LDA M+
        STA BESTF
        LML #0,#MVT
        LDA M+
        STA BESTT
        JMP FOUND1
        LOOSE
OWN1:   LDA FULL                ; does it know this one from the openings? (Not if it has been looking already: then it is not there)
        JNZ OWN3
        CALL BOOK
        JNZ FOUND1
OWN3:   LDA BESTF
        JZ  OWN2                ; it has nothing yet
        LDA HURRY
        JNZ FOUND1
        LDA FULL
        SUB #DONE
        JNC FOUND1
        LDA TM                  ; more than half of the time is gone: another depth would not come to an end
        ADD A
        STA T
        LDA TH
        ADC A
        STA U
        JC  FOUND1
        LDA T
        SUB LIMM
        LDA U
        SBB LIMH
        JNC FOUND1
OWN2:   CALL SETUP
        LDA FULL
        ADD #1
        STA ID
        CALL DEEP
        LDA RIN                 ; (whoever writes also takes keys in, and GO would not see those: it looks at the UART)
        XOR ROUT
        JZ  START
CAME:   LDA #0                  ; so back with it. Nothing has begun yet: THINK comes by here again
        RET THINK
        LOOSE
FOUND1: LDA #1
        RET THINK
; ---- The openings: lines of moves that everybody knows, typed into tools/build_chess.py. If the game is the beginning of some of them, one of the moves that
;      come next is picked, by SEED. BESTF and BESTT = the move. A = 0: there is none.
;      The list is written into the first two pages of the table of positions. That spoils some of its keys, and so what they
;      belong to is not found again: no more than that. It is gone through twice: to count the moves, and to take one
        LOOSE
BOOK:   LDA INBOOK
        JZ  BOOK9
        LDA HN
        SUB #16
        JNC BOOK0
        LML #0,#T_K2
        LINES
        STC U,#0
        CALL LOOKUP
        LDA CNT                 ; none?
        JZ  BOOK9
BOOK1:  LDA SEED                ; the rest of SEED / CNT says which
        STA U
BOOK2:  LDA U
        SUB CNT
        JC  BOOK3
        STA U
        JMP BOOK2
        LOOSE
BOOK3:  INC U
        CALL LOOKUP
        LDA SEED                ; another number for the next time
        ADD A
        ADD A
        ADD SEED
        ADD #1
        STA SEED
        LDA #1
        RET BOOK
        LOOSE
BOOK0:  LDA #0
BOOK9:  RET BOOK
; ---- go through the lines. CNT counts the moves that could come next, and the one with the number U goes to BESTF and BESTT. J is the number of a move
;      in its line, and D says how many of the line's first moves are those of the game
        LOOSE
LOOKUP: STC CNT,#0
        STC J,#0
        STC D,#0
        STC T,#T_K2
        STC I,#0
LOOKU1: LDA I
        LDM T
        LMP
        LDA M+
        STA PF
        INC I
        JNZ LOOKU2
        INC T
LOOKU2: LDA PF
        JZ  LOOKU9
        SUB #$20
        JNC LOOKU4
        LDA PF                  ; a new line. It differs from the last one from this move on
        SUB #1
        STA J
        SUB D
        JNC LOOKU1
        LDA J
        STA D
        JMP LOOKU1
        LOOSE
LOOKU4: LDA I
        LDM T
        LMP
        LDA M+
        STA PT
        INC I
        JNZ LOOKU5
        INC T
LOOKU5: LDA J                   ; was all before it as in the game?
        XOR D
        JNZ LOOKU8
        LDA J
        XOR HN
        JZ  LOOKU7
        LML J,#HF
        LDA M+
        XOR PF
        JNZ LOOKU8
        LML J,#HT
        LDA M+
        XOR PT
        JNZ LOOKU8
        INC D
LOOKU8: INC J
        JMP LOOKU1
        LOOSE
LOOKU7: INC CNT
        XOR U
        JNZ LOOKU8
        LDA PF
        STA BESTF
        LDA PT
        STA BESTT
        JMP LOOKU8
        LOOSE
LOOKU9: RET LOOKUP
; ---- the time is over in the middle of a depth. If the first position has found a move already, that is no worse
;      than the last depth's, for that one was tried first
        LOOSE
TIMEUP: LML #PLY0,#P_FL
        LDA M+
        XOR #3
        JNZ FOUND1
        LML #PLY0,#P_BF
        LDA M+
        STA BESTF
        LML #PLY0,#P_BT
        LDA M+
        STA BESTT
        JMP FOUND1
; ---- begin: the first position is set up, ID says how deep.
;      The score will hardly be far from what the last depth said, ROOTL and ROOTH. So only that much is asked: how good is it, if it is no more than
;      NEAR away? The narrower the question, the sooner a line is out of it. If the answer is "less" or "more", it is asked again without limits
        LOOSE
START:  STC WIDE,#1
        LDA ID
        SUB #3
        JC  START1              ; (the first depths know nothing yet, and take no time)
        CALL AGING
        LDA USE
        AND #U_NEAR
        JZ  START1
        STC WIDE,#0
START1: STC PLY,#PLY0
        LML #PLY0-1,#P_FROM     ; (the move before the first position did not leave anything out)
        STI #$FF
        LML #PLY0-1,#P_CE       ; (and it had no captures)
        STI #0
        LDA ID
        STA DEPTH
        LDA WIDE
        JNZ START2
        LDA ROOTL
        SUB #NEAR
        LML #PLY0,#P_AL
        STA M+
        LDA ROOTH
        SBB #0
        LML #PLY0,#P_AH
        STA M+
        LDA ROOTL
        ADD #NEAR
        LML #PLY0,#P_BL
        STA M+
        LDA ROOTH
        ADC #0
        LML #PLY0,#P_BH
        STA M+
        JMP NODE
        LOOSE
START2: LML #PLY0,#P_AL
        STI #<$10000-INF
        LML #PLY0,#P_AH
        STI #>$10000-INF
        LML #PLY0,#P_BL
        STI #<INF
        LML #PLY0,#P_BH
        STI #>INF
        JMP NODE
; ---- the first position is done: V is its score
        LOOSE
ROOTED: LML #PLY0,#P_FL
        LDA M+
        XOR #3
        JZ  ROOTE0
        LDA WIDE
        JNZ ROOTE0
        STC WIDE,#1             ; the score is not near the last one: once more
        LML #PLY0,#P_FL
        LDA M+
        XOR #1
        JNZ START1
        LML #PLY0,#P_BF         ; and it is more, so there is a better move. That one is the first now
        LDA M+
        STA BESTF
        LML #PLY0,#P_BT
        LDA M+
        STA BESTT
        JMP START1
        LOOSE
ROOTE0: LDA VL
        STA ROOTL
        LDA VH
        STA ROOTH
        LML #PLY0,#P_BF
        LDA M+
        STA ROOTF
        LML #PLY0,#P_BT
        LDA M+
        STA ROOTT
        LDA VH                  ; a mate, for or against: no other depth will find a better move
        SUB #MATEH
        JNC ROOTE1
        LDA VH
        SUB #<$100-MATEH
        JNC ROOTE2
ROOTE1: LDM ID
        STI #DONE
ROOTE2: LDA MINE
        JZ  YOURS1
        LDA ROOTF
        STA BESTF
        LDA ROOTT
        STA BESTT
        LDA ID
        STA FULL
        JMP OWN

; ---- On your time. For each of your moves the bytes R_... say how deep an answer has been looked for, and which. The one that is
;      looked at next is the one that was looked at least. But a move that is worse for you than your best counts as looked at deeper than it
;      was, by one for each two thirds of a pawn: so it gets less time. And your likeliest move, GUESS, is kept two deeper
        LOOSE
YOURS1: LDA ID
        LML PICK,#R_DEP
        STA M+
        LDA ROOTF
        LML PICK,#R_BF
        STA M+
        LDA ROOTT
        LML PICK,#R_BT
        STA M+
        LDA ROOTL
        LML PICK,#R_SL
        STA M+
        LDA ROOTH
        LML PICK,#R_SH
        STA M+
        LDA TM
        LML PICK,#R_TM
        STA M+
        LDA TH
        LML PICK,#R_TH
        STA M+
YOURS:  STC CNT,#0              ; which of your moves leaves me the least? SL and SH = the least so far
        LDM SL
        STI #$FF
        STI #$FF                ; (SH)
YOURS2: LML CNT,#R_SL
        LDA M+
        SUB SL
        LML CNT,#R_SH
        LDA M+
        SBB SH
        JNC YOURS3
        LML CNT,#R_SL
        LDA M+
        STA SL
        LML CNT,#R_SH
        LDA M+
        STA SH
        LDA CNT
        STA GUESS
YOURS3: INC CNT
        XOR NMOVES
        JNZ YOURS2
        STC CNT,#0              ; and which was looked at least?
        STC MIND,#DONE
YOURS4: LML CNT,#R_DEP
        LDA M+
        STA T
        SUB #DONE
        JNC YOURS8              ; (nothing is left to find there)
        LDA CNT
        XOR GUESS
        JNZ YOURS5
        LDA T
        SUB #2
        JNC YOURS7
        LDA #0
        JMP YOURS7
        LOOSE
YOURS5: LML CNT,#R_SL           ; how much worse is it for you than the best?
        LDA M+
        SUB SL
        STA U
        LML CNT,#R_SH
        LDA M+
        SBB SH
        STA PEN
        SUB #2
        JC  YOURS6
        LDA #8                  ; five pawns and more: 8
        JMP YOUR11
        LOOSE
YOURS6: LDA U                   ; else / 64
        ADD A
        STA U
        LDA PEN
        ADC A
        STA PEN
        LDA U
        ADD A
        LDA PEN
        ADC A
YOUR11: ADD T
YOURS7: STA T
        SUB MIND
        JNC YOURS8
        LDA T
        STA MIND
        LDA CNT
        STA PICK
YOURS8: INC CNT
        XOR NMOVES
        JNZ YOURS4
        LDA MIND
        SUB #DONE
        JNC FOUND1
        LDA MIND                ; "Thinking: depth n": so deep it has looked after your moves
        XOR SHOWND
        JZ  YOUR10
        LDA MIND
        STA SHOWND
        CALL DEEP
        LDA RIN
        XOR ROUT
        JNZ CAME
YOUR10: LML PICK,#MVF           ; the position after that move: it goes to the end of the game for a moment
        LDA M+
        STA PF
        LML PICK,#MVT
        LDA M+
        STA PT
        CALL PLAYED
        CALL SETUP
        DEC HN
        LML PICK,#R_DEP
        LDA M+
        STA FULL                ; (NODE tries this one's best move first)
        ADD #1
        STA ID
        LML PICK,#R_BF
        LDA M+
        STA BESTF
        LML PICK,#R_BT
        LDA M+
        STA BESTT
        LML PICK,#R_SL
        LDA M+
        STA ROOTL
        LML PICK,#R_SH
        LDA M+
        STA ROOTH
        LML PICK,#R_TM
        LDA M+
        STA TM
        LML PICK,#R_TH
        LDA M+
        STA TH
        JMP START

; ---- your turn: nothing is known about your moves yet
        LOOSE
UNSEEN: STC CNT,#0
        STC SHOWND,#0
UNSEE1: LML CNT,#R_DEP
        STI #0
        LML CNT,#R_SL
        STI #0
        LML CNT,#R_SH
        STI #$80
        LML CNT,#R_BF
        STI #0
        LML CNT,#R_TM
        STI #0
        LML CNT,#R_TH
        STI #0
        INC CNT
        XOR NMOVES
        JNZ UNSEE1
        RET UNSEEN
; ---- you played the move G_I: what was found on your time is where its own search begins
        LOOSE
YOURMOVE: LDA HN
        JZ  YOURM8
        LML G_I,#R_DEP
        LDA M+
        JZ  YOURM8
        STA FULL
        LML G_I,#R_BF
        LDA M+
        STA BESTF
        LML G_I,#R_BT
        LDA M+
        STA BESTT
        LML G_I,#R_SL
        LDA M+
        STA ROOTL
        LML G_I,#R_SH
        LDA M+
        STA ROOTH
        LDA G_I                 ; (it was at work on just this one? Then the time runs on)
        XOR PICK
        JZ  YOURM9
        LML G_I,#R_TM
        LDA M+
        STA TM
        LML G_I,#R_TH
        LDA M+
        STA TH
YOURM9: RET YOURMOVE
        LOOSE
YOURM8: CALL FRESH
        RET YOURMOVE
; ---- the search for its own move starts from nothing. And at the start of a game the time that went by until now, which nobody can know, says how
;      this game will differ from all others
        LOOSE
FRESH:  LDA HN
        JNZ FRESH1
        LDA DICE
        ADD TL
        XOR TM
        STA SEED
        CALL FORGET
FRESH1: STC FULL,#0
        STC BESTF,#0
        STC BESTT,#0
        STC TM,#0
        STC TH,#0
        RET FRESH
        LOOSE
FORGET: STC U,#T_DF
        STC T,#16
        CALL ZERO
        STC U,#GOOD
        STC T,#1
        CALL ZERO
        CALL AGING
        STC PLY,#PLY0           ; and the good quiet moves of each ply
FORGE1: CALL NOFIRST
        INC PLY
        XOR #PLYTOP
        JNZ FORGE1
        RET FORGET

; ============================================================
;  The game
; ============================================================
; ---- A move was made, or taken back: how do things stand?
        LOOSE
TURNUP: LDA HN                  ; the lists of the game's moves are full? Then the first 64 of them are forgotten: the position after them
        SUB #192                ;   becomes the one that the game began with
        JC  TURNU1
        CALL REBASE
TURNU1: CALL SETUP
        LDA ME
        STA STM
        CALL LISTM
        CALL PICTURE
        CALL ENDED
        JNZ GAMEOV
        STC OVER,#0
        STC MINE,#1
        LDA AUTO
        JNZ TURNU2
        LDA STM
        XOR YOU
        JNZ TURNU2
        STC MINE,#0
        CALL UNSEEN
TURNU2: LDM STATE
        STI #0
        LDM HURRY
        STI #0
        STC BUSY,#1
        CALL LIMITS
        JMP LOOP
; ---- is the game over? A = 0: no. Else SPL has the text that says why
        LOOSE
ENDED:  LDA NMOVES
        JNZ ENDED2
        LDA INCHK
        JZ  ENDED1
        LDM SPL
        STI #<M_MATE
        STI #>M_MATE
        JMP ENDED9
        LOOSE
ENDED1: LDM SPL
        STI #<M_STALE
        STI #>M_STALE
        JMP ENDED9
        LOOSE
ENDED2: CALL ENOUGH
        JNZ ENDED3
        LDM SPL
        STI #<M_FEW
        STI #>M_FEW
        JMP ENDED9
        LOOSE
ENDED3: LDA F50
        SUB #100
        JC  ENDED4
        LDM SPL
        STI #<M_FIFTY
        STI #>M_FIFTY
        JMP ENDED9
        LOOSE
ENDED4: STC CNT,#0              ; the same position twice before?
        LDA HN
        STA I
ENDED5: LDA I
        JZ  ENDED8
        SUB #1
        STA I
        LML I,#HK1
        LDA M+
        XOR KEY1
        JNZ ENDED5
        LML I,#HK2
        LDA M+
        XOR KEY2
        JNZ ENDED5
        LML I,#HK3
        LDA M+
        XOR KEY3
        JNZ ENDED5
        INC CNT
        XOR #2
        JNZ ENDED5
        LDM SPL
        STI #<M_THREE
        STI #>M_THREE
ENDED9: LDA #1
        RET ENDED
        LOOSE
ENDED8: LDA #0
        RET ENDED
; ---- Can anybody still win? A = 0: no. Not with a king and one knight against a king, nor with kings and bishops that all stand on squares
;      of one colour. CNT counts knights, and CNT2 has 1 if there is a bishop on a light square and 2 for a dark one
        LOOSE
ENOUGH: STC CNT,#0
        STC CNT2,#0
        STC SQ,#$20
ENOUG1: LML SQ,#BOARD
        LDA M+
        AND #7
        JZ  ENOUG5
        XOR #KING
        JZ  ENOUG5
        XOR #KING
        XOR #KNIGHT
        JZ  ENOUG4
        XOR #KNIGHT
        XOR #BISHOP
        JNZ ENOUG9              ; a pawn, a rook, a queen
        LDA SQ                  ; the colour: rank + file is odd or even
        ADD #0
        SHR A
        SHR A
        SHR A
        SHR A
        XOR SQ
        AND #1
        ADD #1
        ORS CNT2
        JMP ENOUG5
        LOOSE
ENOUG4: INC CNT
ENOUG5: CALL NEXTSQ
        JNZ ENOUG1
        LDA CNT2
        JZ  ENOUG6
        XOR #3
        JZ  ENOUG9
        LDA CNT                 ; bishops of one colour: no knight may be there
        RET ENOUGH
        LOOSE
ENOUG6: LDA CNT                 ; at most one knight
        JZ  ENOUG7
        XOR #1
ENOUG7: RET ENOUGH
        LOOSE
ENOUG9: LDA #1
        RET ENOUGH
; ---- the game's first 64 moves become a part of BASE
        LOOSE
REBASE: STC UPTO,#64
        CALL SETUP/SETUPN
        STC SQ,#$20
REBAS1: LML SQ,#BOARD
        LDA M+
        LML SQ,#BASE
        STA M+
        CALL NEXTSQ
        JNZ REBAS1
        LDA ME
        LML #0,#BASE
        STA M+
        LDA CAS
        LML #1,#BASE
        STA M+
        LDA EP
        LML #2,#BASE
        STA M+
        LDA F50
        LML #3,#BASE
        STA M+
        STC I,#64
        STC J,#0
REBAS2: LML I,#HF
        LDA M+
        LML J,#HF
        STA M+
        LML I,#HT
        LDA M+
        LML J,#HT
        STA M+
        INC J
        INC I
        JNZ REBAS2
        LDA #<0-64
        ADDS HN
        RET REBASE

; ---- It is over, and SPL says why
        LOOSE
GAMEOV: STC OVER,#1
        STC BUSY,#0
        STC MINE,#0
        LDA SPL
        STA PTR
        LDA SPH
        STA PTR+1
        ROW SAYROW
        LDA PTR
        STA SPL
        LDA PTR+1
        STA SPH
        CALL PUTS
        LDA NMOVES
        JNZ GAMEO9
        LDA INCHK
        JZ  GAMEO9
        LDA STM                 ; mate: the side that cannot move has lost
        JN  GAMEO1
        SAY M_BLACKW
        JMP GAMEO9
        LOOSE
GAMEO1: SAY M_WHITEW
GAMEO9: CALL EOL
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
MYMOVE: CALL SETUP              ; (UNPACKM has to know if it is a pawn that becomes something)
        LDA BESTF
        STA PF
        LDA BESTT
        STA PT
        CALL UNPACKM
        ROW SAYROW
        LDA STM                 ; "White plays g1f3"
        JN  MYMOV1
        SAY M_ONE
        JMP MYMOV2
        LOOSE
MYMOV1: SAY M_TWO
MYMOV2: SAY M_PLAYS
        LDA FROM
        CALL SAYSQ
        LDA TO
        CALL SAYSQ
        LDA PROMO
        JZ  MYMOV3
        ADD #8                  ; (a small letter)
        LML A,#KINDS
        LDA M+
        CALL TX
MYMOV3: CALL EOL
        CALL PLAYED
        CALL FRESH
        JMP TURNUP
; ---- PF and PT are the next move of the game
        LOOSE
PLAYED: LDA PF
        LML HN,#HF
        STA M+
        LDA PT
        LML HN,#HT
        STA M+
        INC HN
        RET PLAYED
; ---- the name of the square in A
        LOOSE
SAYSQ:  STA T
        AND #7
        ADD #'a'
        CALL TX
        LDA T
        AND #$F0
        ADD #0
        SHR A
        SHR A
        SHR A
        SHR A
        ADD #'1'-2
        CALL TX
        RET SAYSQ
; ---- Enter: is what you typed a move?
        LOOSE
G_LINE: LDA OVER                ; (A search may be waiting, and goes on if this is no move. So only cells that it does not
        JNZ G_LIN9              ;   need are used until that is clear)
        LDA MINE
        JNZ NOTNOW
        LDA FLDN
        SUB #4
        JC  G_LIN9
        SUB #2
        JNC G_LIN9
        LML #FLD+4,#FLDPG       ; no fifth letter is there: a queen
        LDA M+
        STA G_P
        LDA FLDN
        XOR #4
        JNZ G_LIN1
        STC G_P,#'q'
G_LIN1: LDA #FLD
        CALL READSQ
        JZ  G_LIN9
        STA G_F
        LDA #FLD+2
        CALL READSQ
        JZ  G_LIN9
        STA G_T
        STC G_I,#0
G_LIN2: LDA G_I                 ; look for it in the list of all moves
        XOR NMOVES
        JZ  G_LIN9
        LML G_I,#MVF
        LDA M+
        STA PF
        AND #$F7
        XOR G_F
        JNZ G_LIN8
        LML G_I,#MVT
        LDA M+
        STA PT
        AND #$F7
        XOR G_T
        JNZ G_LIN8
        LDA PF                  ; the kind, 0 to 3
        AND #8
        ADD A
        STA NP
        LDA PT
        AND #8
        ADD NP
        ADD #WASPROM
        LML A,#KINDS
        LDA M+
        XOR G_P
        JZ  G_LIN5
G_LIN8: INC G_I
        JMP G_LIN2
        LOOSE
G_LIN9: TELL M_NOMOVE
        CALL PROMPT
        JMP LOOP
        LOOSE
G_LIN5: CALL YOURMOVE
        CALL PLAYED
        ROW SAYROW
        CALL EOL
        CALL PROMPT
        JMP TURNUP
; ---- A = the square whose two letters are in the line from place A on, or 0
        LOOSE
READSQ: STA ND
        LML A,#FLDPG
        LDA M+
        SUB #'a'
        STA NP
        LDA ND
        ADD #1
        LML A,#FLDPG
        LDA M+
        SUB #'1'
        STA ND
        SUB #8
        JNC READS9
        LDA NP
        SUB #8
        JNC READS9
        LDA ND
        ADD #2
        ADD A
        ADD A
        ADD A
        ADD A
        ADD NP
        RET READSQ
        LOOSE
READS9: LDA #0
        RET READSQ
; ---- back to your last move
        LOOSE
G_BACK: LDA HN
        JZ  LOOP
        DEC HN
        JZ  G_BAC1
        LDA STM
        XOR YOU
        JNZ G_BAC1              ; its own move was the next: only yours goes
        DEC HN
G_BAC1: ROW SAYROW
        CALL EOL
        CALL PROMPT
        CALL FRESH
        JMP TURNUP
        LOOSE
G_MORE: JMP LOOP
        LOOSE
NEWGAM: STC INBOOK,#1
        LDM HN
        STI #0
        LDM AUTO
        STI #0
        LDM OVER
        STI #0
        LML #$20,#BASE          ; the pieces
        BYTES $44,$42,$43,$45,$46,$43,$42,$44
        LML #$90,#BASE
        BYTES $84,$82,$83,$85,$86,$83,$82,$84
        LML #$30,#BASE
        BYTES $41,$41,$41,$41,$41,$41,$41,$41
        LML #$80,#BASE
        BYTES $81,$81,$81,$81,$81,$81,$81,$81
        STC I,#$40
NEWGA1: LML I,#BASE
        STI #0
        INC I
        XOR #$80
        JNZ NEWGA1
        LML #0,#BASE
        STI #WHITE
        STI #15
        STI #0
        STI #0
        CALL FRESH
        ROW SAYROW
        CALL EOL
        CALL PROMPT
        JMP TURNUP

; ---- the pieces as the screen should have them, from your side
        LOOSE
PICTURE: LDA YOU                ; the board is the other way round: draw all of it
        XOR SEENBY
        JZ  PICT1
        LDA YOU
        STA SEENBY
        JN  PICT0
        LDM RANK1
        STI #'8'
        STI #<0-1
        STI #'a'
        STI #1
        JMP PICT01
        LOOSE
PICT0:  LDM RANK1
        STI #'1'
        STI #1
        STI #'h'
        STI #<0-1
PICT01: CALL FRAME
        CALL PANEL
        CALL KEYS
        CALL PROMPT
PICT1:  STC LASTF,#0            ; the last move
        STC LASTT,#0
        LDA HN
        JZ  PICT2
        SUB #1
        STA I
        LML I,#HF
        LDA M+
        AND #$F7
        STA LASTF
        LML I,#HT
        LDA M+
        AND #$F7
        STA LASTT
PICT2:  STC CNT,#0              ; from the top left: a8 for White, h1 for Black
PICT3:  LDA CNT                 ; row x 16 + column
        AND #$38
        ADD CNT
        STA SQ
        LDA YOU
        JN  PICT4
        LDA SQ                  ; the ranks the other way round
        XOR #$70
        JMP PICT5
        LOOSE
PICT4:  LDA SQ                  ; the files
        XOR #$07
PICT5:  ADD #$20
        STA SQ
        LML SQ,#BOARD
        LDA M+
        JZ  PICT7
        JN  PICT6
        AND #7                  ; White is dark on light
        ADD #LIGHT
        JMP PICT7
        LOOSE
PICT6:  AND #7                  ; and Black has the small letters: KINDS + 8
        ADD #8
PICT7:  STA T
        LDA SQ
        XOR LASTF
        JZ  PICT8
        LDA SQ
        XOR LASTT
        JNZ PICT9
PICT8:  LDA #MARK
        ADDS T
PICT9:  LDA T
        LML CNT,#FLDPG
        STA M+
        INC CNT
        XOR #64
        JNZ PICT3
        CALL SHOW
        CALL HOME
        RET PICTURE

; ============================================================
;  Power on: the texts, the tables
; ============================================================
        LOOSE
COLD:   CALL TEXTS
        AT   GTXT+$140
M_TITLE = HERE
        TEXT "C H E S S\0"
M_K1    = HERE
        TEXT "e2e4 Enter: your move\0"
M_K6    = HERE
        TEXT "e7e8n: to a knight\0"
M_ONE   = HERE
        TEXT "White\0"
M_TWO   = HERE
        TEXT "Black\0"
M_MATE  = HERE
        TEXT "Mate: \0"
M_WHITEW = HERE
        TEXT "White wins.\0"
M_BLACKW = HERE
        TEXT "Black wins.\0"
M_STALE = HERE
        TEXT "A draw: stalemate.\0"
M_FEW   = HERE
        TEXT "A draw: nobody has enough left to win.\0"
M_FIFTY = HERE
        TEXT "A draw: 50 moves without a capture or a pawn.\0"
M_THREE = HERE
        TEXT "A draw: the third time the same position.\0"
        LML #0,#KINDS
        TEXT ".PNBRQK..pnbrqk."
WASPROM = 16                    ; what PACKM's two bits mean
        TEXT "q.......n.......b.......r"
        JMP COLD1
        MACRO PIECES            ; a table by piece: page \1. First White's six, then BLACKS and Black's six
        LML #WHITE+PAWN,#\1
        ENDM
        MACRO BLACKS
        LML #BLACK+PAWN,#\1
        ENDM
BIG     = $10000                ; (so that no number is below 0 before its two bytes are taken)
KPW     = BIG-128               ; SCOREP adds these, for the squares' numbers are 128 too much,
RMW     = BIG-127               ;   and SCOREM those: 255 less KP, the other way round
        LOOSE
COLD1:  STC U,#ATTK             ; (both pages are 0 where no piece goes)
        STC T,#2
        CALL ZERO
        LML #1,#DIRS            ; the steps: D_N, D_K, D_B, D_Q, D_R
        BYTES 33,31,18,14,<0-14,<0-18,<0-31,<0-33,0
        BYTES 1,<0-1,16,<0-16,15,17,<0-15,<0-17,0
        BYTES 15,17,<0-15,<0-17,0
        BYTES 15,17,<0-15,<0-17,1,<0-1,16,<0-16,0
        STC I,#D_N              ; the knight's eight jumps
COLD2:  LML I,#DIRS
        LML M+,#ATTK
        STI #A_N
        INC I
        XOR #D_N+8
        JNZ COLD2
        STC I,#D_Q              ; the eight lines: the queen's steps, four slanted and four straight, one to seven squares
        STC KIND,#A_DIAG
COLD3:  LML I,#DIRS
        LDA M+
        JZ  COLD6
        STA D
        STA J
        LDA KIND                ; the first square: the king's too
        OR  #A_K
        LML J,#ATTK
        STA M+
        LDA D
        LML J,#STEP
        STA M+
        STC CNT,#6
COLD4:  LDA D
        ADDS J
        LDA KIND
        LML J,#ATTK
        STA M+
        LDA D
        LML J,#STEP
        STA M+
        DEC CNT
        JNZ COLD4
        INC I
        XOR #D_R
        JNZ COLD3
        STC KIND,#A_LINE
        JMP COLD3
        LOOSE
COLD6:  LML #15,#ATTK           ; pawns take slanted
        STI #A_DIAG+A_K+A_WP
        LML #17,#ATTK
        STI #A_DIAG+A_K+A_WP
        LML #<0-15,#ATTK
        STI #A_DIAG+A_K+A_BP
        LML #<0-17,#ATTK
        STI #A_DIAG+A_K+A_BP
        JMP COLD7
        LOOSE
COLD7:  PIECES PMASK
        BYTES A_WP,A_N,A_DIAG,A_LINE,A_FAR,A_K
        BLACKS PMASK
        BYTES A_BP,A_N,A_DIAG,A_LINE,A_FAR,A_K
        PIECES CAPT             ; where the captures of each piece are found,
        BYTES @C_WP,@C_N,@C_B,@C_R,@C_Q,@C_K
        BLACKS CAPT
        BYTES @C_BP,@C_N,@C_B,@C_R,@C_Q,@C_K
        LML #EDGE,#CAPT
        STI #@NEXTC1
        LML #LASTONE,#CAPT
        STI #@CAPS9
        PIECES QUIT             ;   and its quiet moves
        BYTES @Q_WP,@Q_N,@Q_B,@Q_R,@Q_Q,@Q_K
        BLACKS QUIT
        BYTES @Q_BP,@Q_N,@Q_B,@Q_R,@Q_Q,@Q_K
        LML #EDGE,#QUIT
        STI #@NEXTQ1
        LML #LASTONE,#QUIT
        STI #@QUIET9
        PIECES VIC              ; what it is worth to take each: 8 for a pawn's worth
        BYTES ORDINARY+8,ORDINARY+24,ORDINARY+25,ORDINARY+40,ORDINARY+72,255
        BLACKS VIC
        BYTES ORDINARY+8,ORDINARY+24,ORDINARY+25,ORDINARY+40,ORDINARY+72,255
        LML #0,#VIC
        STI #ORDINARY
        JMP COLD8
        LOOSE
COLD8:  PIECES KPL
        BYTES <KPW+V_P,<KPW+V_N,<KPW+V_B,<KPW+V_R,<KPW+V_Q,<KPW
        BLACKS KPL
        BYTES <KPW-V_P,<KPW-V_N,<KPW-V_B,<KPW-V_R,<KPW-V_Q,<KPW
        PIECES RML
        BYTES <RMW-V_P,<RMW-V_N,<RMW-V_B,<RMW-V_R,<RMW-V_Q,<RMW
        BLACKS RML
        BYTES <RMW+V_P,<RMW+V_N,<RMW+V_B,<RMW+V_R,<RMW+V_Q,<RMW
        JMP COLD9
        MACRO HIGH              ; the high half of \1
        STI #>\1
        ENDM
        LOOSE
COLD9:  PIECES KPH
        BYTES >KPW+V_P,>V_N-128,>V_B-128,>V_R-128,>V_Q-128,>KPW     ; (these four are above 0)
        BLACKS KPH
        BYTES >KPW-V_P,>KPW-V_N,>KPW-V_B,>KPW-V_R,>KPW-V_Q,>KPW
        PIECES RMH
        BYTES >RMW-V_P,>RMW-V_N,>RMW-V_B,>RMW-V_R,>RMW-V_Q,>RMW
        BLACKS RMH
        BYTES >RMW+V_P,>V_N-127,>V_B-127,>V_R-127,>V_Q-127,>RMW
        LML #0,#CMASK           ; nobody loses the right to castle by moving from or to a square, but for six of them
        LDA #0
COLDA:  STI #15
        ADD #1
        JNZ COLDA
        LML #$20,#CMASK
        STI #15-2
        LML #$24,#CMASK
        STI #15-1-2
        LML #$27,#CMASK
        STI #15-1
        LML #$90,#CMASK
        STI #15-8
        LML #$94,#CMASK
        STI #15-4-8
        LML #$97,#CMASK
        STI #15-4
        LML #0,#ORDER
        BYTES KNIGHT,BISHOP,ROOK,QUEEN,PAWN,KING,0
        LML #WHITE,#LBASE
        STI #0
        LML #BLACK,#LBASE
        STI #$20
        LML #WHITE,#SIDE4
        STI #1+2
        LML #BLACK,#SIDE4
        STI #4+8
        LML #0,#HEAVY
        STI #0
        PIECES HEAVY
        BYTES 0,1,1,2,4,0
        BLACKS HEAVY
        BYTES 0,1,1,2,4,0
        STC WASPH,#$FF
        LML #0,#MIDDLE
        MIDDLES
        JMP COLDB
        LOOSE
COLDB:  LML #0,#ENDING
        ENDINGS
        LDA #0                  ; how far is it from one square to another for a king? The files or the ranks between them, whichever are more
        STA I
COLDC:  LDA I                   ; the difference of two squares, and 8 ranks and 8 files more, so that nothing is below 0
        ADD #$88
        STA T
        AND #15
        SUB #8
        JNC COLDD
        STA U
        LDA #0
        SUB U
COLDD:  STA U
        LDA T
        AND #$F0
        ADD #0
        SHR A
        SHR A
        SHR A
        SHR A
        SUB #8
        JNC COLDE
        STA T
        LDA #0
        SUB T
COLDE:  STA T
        SUB U
        LDA T
        JNC COLDF
        LDA U
COLDF:  LML I,#FAR
        STA M+
        INC I
        JNZ COLDC
        STC SQ,#$20             ; the bit of a pawn on each square
        STC T,#1                ; (for the second rank. What the first gets does not matter)
        STC U,#$40
COLDG:  LDA T
        LML SQ,#BITS
        STA M+
        LDA SQ
        ADD #8
        STA PTR
        LDA U
        LML PTR,#BITS
        STA M+
        CALL NEXTSQ
        JZ  COLDI
        LDA SQ
        AND #7
        JNZ COLDG
        LDA SQ                  ; a new rank. Its first is $30
        XOR #$30
        JZ  COLDH
        LDA T
        ADD A
        STA T
COLDH:  LDA U
        ADD #0
        SHR A
        STA U
        JMP COLDG
        LOOSE
COLDI:  CALL JUNK
        STC SHADE,#':'
        STC USE,#$FF
        LDM YOU
        STI #WHITE
        STI #1                  ; (LEVEL)
        STI #0                  ; (AUTO)
        STC SEENBY,#0
        JMP NEWGAM
; ---- junk for the keys: 128 bytes in each of 24 pages
        LOOSE
JUNK:   CALL SEEDS
        STC SQ,#$20
JUNK1:  STC U,#WHITE+PAWN+ZPAGE
        CALL JUNK6
        STC U,#WHITE+PAWN+ZPAGE2
        CALL JUNK6
        STC U,#BLACK+PAWN+ZPAGE
        CALL JUNK6
        STC U,#BLACK+PAWN+ZPAGE2
        CALL JUNK6
        INC SQ
        XOR #$A0
        JNZ JUNK1
        RET JUNK
        LOOSE
JUNK6:  STC CNT,#6
JUNK7:  LDA SQ
        STA PTR
        LDA U
        STA PTR+1
        CALL STIR
        CALL PUTAT
        INC U
        DEC CNT
        JNZ JUNK7
        RET JUNK6

        INCLUDE ../../shared/games.asm
