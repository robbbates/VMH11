; ============================================================
;  CHIP-8, for a ROM bank of its own: a processor that never existed, and its games.
;  docs/chip8.md says how to play, and follows one DRW from its two bytes to the wire.
;
;  A CHIP-8 has 4K of memory, 16 registers V0 to VF, a pointer I, a screen of 64 x 32 dots, 16 keys, and two
;  timers that count down 60 times a second. Every instruction is two bytes. There are 35 of them.
;
;  THE SCREEN. A character on the terminal is about twice as high as wide. So its upper half is a square dot, and
;  its lower half another, and 64 x 32 dots are 64 x 16 characters. SCR has one byte for each character:
;
;       bit 0   the upper dot                bit 2   the terminal shows the upper one wrongly
;       bit 1   the lower dot                bit 3   the lower one
;
;  To draw a dot is to flip it, always: that is how a CHIP-8 draws, and rubs out. When a dot flips, "wrong" flips
;  too. So one XOR does both: with 5 for an upper dot (bits 0 and 2), and with 10 for a lower one (bits 1 and 3).
;  And a dot that is rubbed out and drawn again in the same place is not wrong any more: nothing is sent for it.
;  60 times a second SHOW looks for bytes with bit 2 or 3, and sends those characters.
;
;  THE TIME. There is no clock to read. But every step takes 135.6 ns, and a program that knows its own steps knows
;  the time. So each piece of this ROM says how long it took. The numbers:
;
;       TIME    counts in units of two steps
;       TICK    goes up by 1 when TIME runs over: 512 steps, and the counting itself
;       a frame is 122,880 steps, 1/60 second: from the look at the keys to the next one
;
;  In a frame the game gets as many instructions as it asks for. Then the ROM rests until the frame is over, and
;  rests by the same count. tools/test_chip8.py times holds the numbers against the real steps.
;
;  WHAT GOES OUT waits in RING, a page that is used round and round. The UART takes 16 characters at a time, and
;  SERVE gives it the next 16 whenever it has none. So sending takes no time from the game but for the handing over.
;
;  In this ROM P, Q, G and CUR are pointers, each of two cells with the low half first.
; ============================================================

; ---- page $FE: cells. The first 16 are the registers: 0 to 7 for values, 8 to 15 for pointers
TIME    = $00           ; the clock: see above
T       = $01           ; for a moment
NN      = $02           ; the instruction's second byte
BITS    = $03           ; DRW: the dots of a row that are not drawn yet
COUNT   = $04           ; how many instructions this frame still has, counted up to 0. (COUNTH is its high half)
HIT     = $05           ; DRW: not 0 if a dot was rubbed out
N       = $06           ; a count
TICK    = $07
X       = $08           ; which cell VX is
Y       = $09           ; and VY
PCL     = $0A           ; the CHIP-8's program counter: the last byte that was read
PCH     = $0B
PL      = $0C           ; P: a byte of SCR
PH      = $0D
QL      = $0E           ; Q: a byte of the CHIP-8's memory, or of a text
QH      = $0F
V       = $10           ; V0 to VF, the 16 registers of the CHIP-8
VF      = V+15
IL      = $20           ; I
IH      = $21
CSP     = $22           ; the stack of the CHIP-8's calls: where the next one goes
DT      = $23           ; the delay timer
ST      = $24           ; the sound timer
COUNTH  = $25
RESTS   = $26           ; not 0: no more instructions in this frame
WAITK   = $27           ; FX0A: the key that went down, and 1. 0: none has yet
PAUSED  = $28
BELL    = $29           ; frames until the next BEL of a long sound
; what this game wants
SPEEDL  = $2A           ; instructions in a frame
SPEEDH  = $2B
; the quirks: what different interpreters did differently. 0: no. $FF: yes. In the order of the letters at QUIRKS
QSHIFT  = $2C           ; S   8XY6 and 8XYE take VX, not VY
QLOAD   = $2D           ; I   FX55 and FX65 leave I alone
QJUMP   = $2E           ; J   BNNN adds VX, not V0
QCLIP   = $2F           ; C   a sprite is cut off at the edge, and does not come in at the other side
QWAIT   = $30           ; V   a DRW is the last thing that is done in its frame
QLOGIC  = $31           ; L   OR, AND and XOR put 0 into VF
QHOLD   = $32           ; H   (no quirk: a typed key stays down for long. See TYPED)
; DRW
COL     = $33           ; the column where a row begins
ROWL    = $34           ; the low half of the address where this row of characters begins
; SHOW
GL      = $35           ; G: the 16 characters that it is looking at
GH      = $36
CURL    = $37           ; CUR: the byte of SCR that belongs to where the terminal's cursor is
CURH    = $38
; the ring
HEAD    = $39           ; where the next character goes in,
TAIL    = $3A           ;   and where the next one comes out
CH      = $3B
; keys
PK0     = $3C           ; what is down: six keys in each, in bits 0 to 2 and 4 to 6, as the panel sends them
PK1     = $3D
PK2     = $3E
PK3     = $3F
OLD2    = $40           ; the commands among them, as they were in the last frame
OLD3    = $41
TKEY    = $42           ; the key that was typed last, and how many frames it is still down
TLEFT   = $43
TAGE    = $44           ; how many frames ago
ESCN    = $45           ; after an Escape: frames that are left to wait. $80: "ESC [" has come
CMD     = $46           ; the command of this frame
LOOKN   = $47           ; which characters are the dots: 0, 1 or 2
LOOK    = $48           ; (four) the characters for no dot, the upper, the lower, both
MODE    = $4C           ; 1: the list is on the screen. 0: a game
; random numbers
RA      = $4D
RB      = $4E
RC      = $4F
RX      = $50
; the list
SEL     = $51           ; the line that is chosen
TOP     = $52           ; the first one on the screen
NLINES  = $53
ROW     = $54
WIDTH   = $55
FIELDN  = $56
LINEN   = $57
MSG     = $58
U       = $59
; the card. sd.asm wants these
C0      = $5A           ; C0 to C5: the card's command
C1      = $5B
C2      = $5C
C3      = $5D
C4      = $5E
C5      = $5F
SDPRE   = C0-40
SDT     = $60
SDS     = $61
SDB     = $62
SDP     = $63
SDSEL   = $64
SDTO    = $65           ; (two)
SDIDLE  = $67
SDN     = $68           ; (two)
SDW     = $6A
SDNB    = $6B
SDQ     = $6C
SDJ     = $6D
SLOT    = $6E
DOFF    = $6F
DSEC    = $70
; the panel. panel.asm wants these
PNB     = $71
PNN     = $72
PNC     = $73
PNK     = $74
PNP     = $75
PNON    = $76
FOUND   = $77           ; the file CHIP8.TXT is on the card
        RETURNS $80,$AF
PNSH    = $B0           ; (16)
PNA0    = $C0-PNSH
STACK   = $C0           ; the CHIP-8's calls: 16 of them, and two bytes to spare
STACKE  = STACK+34

; ---- the UART
RBR     = $F8
DLM     = $F9
FCR     = $FA
LCR     = $FB
MCR     = $FC
LSR     = $FD
MSR     = $FE

; ---- memory. The CHIP-8's 4K are at the very start: so its addresses are ours, and nothing has to be added
MEM     = $0000
AFTER   = $1000         ; a page of nothing: a pointer that runs over the end finds zeros, and harms nobody
PARK    = $11           ; a page where PUT leaves the high half of a pointer
OPTAB   = $1200         ; an instruction's first byte -> the place of its code
FTAB    = $1300         ; the same for the second byte of FXNN,
SUMTAB  = $1400         ;   and for the last digit of 8XYN
KEYT    = $1410         ; a key -> its bit, and 16 further on, its cell: PK0, PK1 or PK2
LAYOUT  = $1430         ; the keyboard: which letter is key 0, key 1 ...
QUIRKS  = $1441         ; the letters of the quirks
LOOKS   = $1450         ; the three ways to show a dot, four characters each
ARROWS  = $1460         ; what the arrows do in the list
RING    = $1500
SDNAME  = $1600
TXT     = $1700         ; what this ROM says,
TXTB    = $1800         ;   and more of it
SDBUF   = $1900         ; a sector of the card, and its checksum
LINEL   = $1C00         ; where each line of the list begins: the low halves,
LINEH   = $1D00         ;   and the high ones
SCR     = $2000         ; the screen: 1,024 bytes
COPY    = $3000         ; the game as it came, for "again". (It changes itself while it runs)
LIST    = $4000         ; the text of the list
LISTEND = $7C00

GAME    = 3584          ; the most that a CHIP-8's memory has room for, from $0200 on

; ---- the time, in ticks. (tools/test_chip8.py times)
FIRST   = 24            ; TICK runs from here to 256, and that is a frame
KEEPS   = 9             ; what a frame's own work takes, with nothing to send
PANELS  = 3             ; and what it takes to ask the panel for its keys

; ---- the commands
C_LIST  = 1
C_GO    = 2
C_LOOK  = 3
C_PLUS  = 4
C_MINUS = 5
C_PAUSE = 6
C_NEXTP = 7
C_LASTP = 8

; ---- where the dots are on the terminal
ROW0    = 5             ; the row of the uppermost, counted from 1
COL0    = 9

; ---- macros
        MACRO GET               ; A = the byte that a pointer in registers points at
        LDA \1+
        LMP
        LDA M+
        ENDM
        MACRO PUTQ              ; store the cell that is named where Q points
        LDA QH                  ;   A cannot hold the page and the byte at once. So the page is first
        LML QL,#PARK            ;   left in page PARK, where LMH M+ can fetch it
        STA M+
        LDA \1
        LML QL,#PARK
        LMH M+
        STA M+
        ENDM
        MACRO VX                ; A = VX
        LML X
        LDA M+
        ENDM
        MACRO GETY              ; Y = the cell of VY: the first digit of the second byte
        LDA NN
        SHR A                   ; (what comes in at the top is cut off by the AND)
        SHR A
        SHR A
        SHR A
        AND #15
        OR  #V
        STA Y
        ENDM
        MACRO DONE              ; an instruction is done, and took this many times two steps, its fetch and all
        LDA #\1
        JMP NEXT
        ENDM

; ============================================================
;  Power on
; ============================================================
        LDA #$83                ; UART: 115,200 baud, 8 bits, no parity, FIFOs, and flow control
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
        LDM HEAD
        STI #0
        STI #0                  ; (TAIL)
        LDM PK0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0                  ; (OLD2, OLD3, TKEY, TLEFT, TAGE, ESCN, CMD, LOOKN)
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #$20                ; (LOOK)
        STI #$DF
        STI #$DC
        STI #$DB
        CALL TABLES
        CALL PNINIT
        JMP BOOT

; ============================================================
;  The CHIP-8: get an instruction, and go to its code
; ============================================================
; ---- An instruction is done. A = half the steps that it took
NEXT:   ADDS TIME
        JC  TICKED
NEXT1:  INC COUNT               ; has this frame had all that it gets?
        JZ  COUNT0
NEXT2:  INC PCL                 ; the first byte
        JZ  PAGE1
        LMP
        LDA M+
NEXT3A: STA T
        INC PCL                 ; the second
        JZ  PAGE2
        LMP
        LDA M+
NEXT4A: STA NN
        LDA T
        AND #15                 ; the first byte's second digit is mostly the number of a register
        OR  #V
        STA X
        LDA T
        LML A,#>OPTAB
        WAYS H_0,H_JP,H_CALL,H_SE,H_SNE,H_SER,H_LD,H_ADD
        WAYS H_SUM,H_SNER,H_LDI,H_JPV,H_RND,H_DRW,H_KEY,H_F
        DISP                    ; X and NN are ready, and nothing else is needed
PAGE1:  INC PCH                 ; (PCL came round to 0)
        GET PCL
        JMP NEXT3A
PAGE2:  INC PCH
        GET PCL
        JMP NEXT4A
COUNT0: INC COUNTH
        JNZ NEXT2
; ---- Nothing more to do in this frame. Rest, and count: eight steps each time round
RESTED: LDM RESTS
        STI #1
REST:   LDA #4
        ADDS TIME
        JNC REST=
        INC TICK
        AND #3
        JNZ REST
        JMP SERVE

; ---- A tick is over. Every fourth is time to look after the UART and the frame
TICKED: INC TICK
        AND #3
        JNZ NEXT1
SERVE:  LDA TICK
        SUB #FIRST              ; past 255 it begins again at 0: so below FIRST the frame is over. (A long DRW
        JC  FRAME               ;   may have gone past by some ticks. They come off the next frame)
        CALL PUMP
        LDA RESTS
        JNZ REST
        JMP NEXT1

; ---- Give the UART its next 16 characters, if it has none left
        LOOSE
PUMP:   LDA LSR
        AND #$20
        JZ  PUMP9
        LDM U
        STI #$F0
PUMP1:  LDA TAIL
        XOR HEAD
        JZ  PUMP9
        LML TAIL,#>RING
        LDA M+
        STA RBR
        INC TAIL
        INC U
        JNZ PUMP1
PUMP9:  RET PUMP

; ---- A = a character to send: into the ring. If that is full, wait until it is not
        LOOSE
OUT:    STA CH
OUT1:   LDA HEAD
        ADD #1
        XOR TAIL
        JZ  OUT2
        LDA CH
        LML HEAD,#>RING
        STA M+
        INC HEAD
        RET OUT
        LOOSE
OUT2:   CALL PUMP,OUT1

; ============================================================
;  The 35 instructions
; ============================================================
        PLACE
H_0:    LDA X                   ; 00E0 and 00EE. (Any other was a call of the 1802's own code, in 1977)
        XOR #V
        JNZ BAD
        LDA NN
        XOR #$E0
        JZ  CLS
        XOR #$0E                ; ($EE XOR $E0)
        JNZ BAD
        LDA CSP                 ; 00EE: come back from a call
        XOR #STACK
        JZ  BADRET
        POP CSP
        STA PCL
        POP CSP
        STA PCH
        DONE 48

        PLACE
H_JP:   LDA NN                  ; 1NNN: go to NNN. PC is always on the last byte that was read, so it gets NNN - 1
        SUB #1
        STA PCL
        LDA X                   ; (X is V and the digit)
        SBB #V
        STA PCH
        DONE 33

        PLACE
H_CALL: LDA PCH                 ; 2NNN: the same, and PC goes on the stack
        PUSH CSP
        LDA PCL
        PUSH CSP
        XOR #STACKE
        JZ  BADCALL
        LDA NN
        SUB #1
        STA PCL
        LDA X
        SBB #V
        STA PCH
        DONE 46

        PLACE
H_SE:   VX                      ; 3XNN: skip the next one if VX = NN
        XOR NN
        JZ  SKIP
        DONE 32
        PLACE
H_SNE:  VX                      ; 4XNN: skip if they are not the same
        XOR NN
        JNZ SKIP
        DONE 32
        PLACE
H_SER:  LDA NN                  ; 5XY0: skip if VX = VY
        AND #15
        JNZ BAD
        GETY
        VX
        LML Y
        XOR M+
        JZ  SKIPR
        DONE 44
        PLACE
H_SNER: LDA NN                  ; 9XY0: skip if they are not
        AND #15
        JNZ BAD
        GETY
        VX
        LML Y
        XOR M+
        JZ  SNER1
SKIPR:  LDA #12                 ; what these two took more than 3XNN and 4XNN
SKIPT:  ADDS TIME
        JNC SKIP
        INC TICK
SKIP:   LDA #2
        ADDS PCL
        JNC SKIP1
        INC PCH
SKIP1:  DONE 35
SNER1:  DONE 44

        PLACE
H_LD:   LDA NN                  ; 6XNN: VX = NN
        LML X
        STA M+
        DONE 31
        PLACE
H_ADD:  LDA NN                  ; 7XNN: VX = VX + NN. (No flag)
        LML X
        ADDS M+
        DONE 31

        PLACE
H_LDI:  LDA NN                  ; ANNN: I = NNN
        STA IL
        LDA X
        AND #15
        STA IH
        DONE 34

        PLACE
H_JPV:  LDA QJUMP               ; BNNN: go to NNN + V0
        JZ  JPV1
        VX
        JMP JPV2
JPV1:   LDA V
JPV2:   ADD NN
        STA PCL
        LDA X
        ADC #0
        SUB #V
        STA PCH
        LDA PCL                 ; and one back, as in 1NNN
        JNZ JPV3
        DEC PCH
JPV3:   DEC PCL
        DONE 42

        PLACE
H_RND:  CALL RANDOM             ; CXNN: a random number, and only the bits of it that are 1 in NN
        AND NN
        LML X
        STA M+
        DONE 52

; ---- 8XYN: sums. The last digit says which. The flag goes into VF after the answer: if X is F, the flag stays
        PLACE
H_SUM:  GETY
        LDA NN
        AND #15
        LML A,#>SUMTAB
        WAYS S_LD,S_OR,S_AND,S_XOR,S_ADD,S_SUB,S_SHR,S_SUBN,S_SHL,S_SHRX,S_SHLX,BAD
        DISP
        PLACE
S_LD:   LML Y                   ; 8XY0: VX = VY
        LDA M+
        LML X
        STA M+
        DONE 45
        PLACE
S_OR:   LML Y                   ; 8XY1
        LDA M+
        LML X
        ORS M+
        JMP LOGIC
        PLACE
S_AND:  LML Y                   ; 8XY2
        LDA M+
        LML X
        AND M+
        LML X
        STA M+
        JMP LOGIC
        PLACE
S_XOR:  LML Y                   ; 8XY3
        LDA M+
        LML X
        XORS M+
LOGIC:  LDA QLOGIC              ; the first interpreter lost VF here, and some games count on it
        JZ  LOGIC1
        LDM VF
        STI #0
LOGIC1: DONE 49
        PLACE
S_ADD:  LML Y                   ; 8XY4: VF = 1 if the sum is over 255
        LDA M+
        LML X
        ADDS M+
FLAG:   LDA #0
        ADC #0                  ; the carry, as a number
        STA VF
        DONE 50
        PLACE
S_SUB:  LML X                   ; 8XY5: VX = VX - VY. VF = 1 if it did not have to borrow
        LDA M+
        LML Y
        SUB M+
        LML X
        STA M+
NOFLAG: LDA #1
        SBB #0                  ; 1 less the borrow
        STA VF
        DONE 50
        PLACE
S_SUBN: LML Y                   ; 8XY7: VX = VY - VX
        LDA M+
        LML X
        SUBS M+
        JMP NOFLAG
        PLACE
S_SHR:  LML Y                   ; 8XY6: VX = VY / 2. VF = the bit that fell out
        LDA M+
SHR1:   ADD #0                  ; (the carry off: it would come in at the top)
        SHR A
        LML X
        STA M+
        JMP FLAG
        PLACE
S_SHRX: VX                      ; the same with the quirk S. (TABLES2 puts these two into the table)
        JMP SHR1
        PLACE
S_SHL:  LML Y                   ; 8XYE: VX = 2 VY. VF = the bit that fell out
        LDA M+
SHL1:   ADD A
        LML X
        STA M+
        JMP FLAG
        PLACE
S_SHLX: VX
        JMP SHL1

; ---- EX9E and EXA1: is a key down?
        PLACE
H_KEY:  VX
        CALL ISDOWN
        STA T
        LDA NN
        XOR #$9E
        JZ  KEY1
        XOR #$3F                ; ($9E XOR $A1)
        JNZ BAD
        LDA T
        JZ  KEYSK               ; EXA1: skip if it is up
        DONE 58
KEY1:   LDA T
        JNZ KEYSK               ; EX9E: skip if it is down
        DONE 55
KEYSK:  LDA #29
        JMP SKIPT
; A = a key: 0 to 15. (Its upper four bits do not count.) A = 0 if it is up. PK0 to PK2 hold six keys each
        LOOSE
ISDOWN: AND #15
        STA T
        ADD #<KEYT
        LML A,#>KEYT
        LDA M+
        STA U                   ; the key's bit
        LDA T
        ADD #<KEYT+16
        LML A,#>KEYT
        LML M+                  ; and its cell
        LMH #$FE
        LDA M+
        AND U
        RET ISDOWN

; ---- FXNN: timers, I and memory
        PLACE
H_F:    LDA NN
        LML A,#>FTAB
        WAYS F_07,F_0A,F_15,F_18,F_1E,F_29,F_33,F_55,F_65,BAD
        DISP
        PLACE
F_07:   LDA DT                  ; VX = the delay timer
        LML X
        STA M+
        DONE 35
        PLACE
F_15:   VX                      ; the delay timer = VX
        STA DT
        DONE 35
        PLACE
F_18:   VX                      ; the sound timer = VX
        STA ST
        DONE 35
        PLACE
F_1E:   VX                      ; I = I + VX
        ADDS IL
        LDA IH
        ADC #0
        AND #15
        STA IH
        DONE 41
        PLACE
F_29:   VX                      ; I = where the picture of the digit VX is: 5 bytes for each, from 0 on
        AND #15
        STA T
        ADD A
        ADD A
        ADD T
        STA IL
        LDM IH
        STI #0
        DONE 42

; ---- FX0A: wait for a key. It counts when it is let go, as in 1977
        PLACE
F_0A:   LDA WAITK
        JNZ F0A3                ; one is down already
        LDA PK2
        AND #$17                ; (the others there are commands)
        OR  PK1
        OR  PK0
        JZ  STAY
        LDM N                   ; which? N = 0, 1, 2 ... until it is one that is down
        STI #0
F0A1:   LDA N
        CALL ISDOWN
        JNZ F0A2
        INC N
        JMP F0A1
F0A2:   LDA N
        ADD #1
        STA WAITK
        LDM TLEFT               ; (a typed key is let go at once. Nothing else would say when)
        STI #0
        JMP STAY
F0A3:   SUB #1
        CALL ISDOWN
        JNZ STAY
        LDA WAITK
        SUB #1
        LML X
        STA M+
        LDM WAITK
        STI #0
        DONE 62
STAY:   LDA PCL                 ; not yet: this instruction again, in the next frame
        SUB #2
        STA PCL
        LDA PCH
        SBB #0
        STA PCH
        JMP RESTED

; ---- FX33: VX as three digits, at I
        PLACE
F_33:   VX
        STA T
        LDA IL
        STA QL
        LDA IH
        STA QH
        LDM U
        STI #0
F331:   LDA T
        SUB #100
        JC  F332
        STA T
        INC U
        JMP F331
F332:   CALL PUTU
F333:   LDA T
        SUB #10
        JC  F334
        STA T
        INC U
        JMP F333
F334:   CALL PUTU
        LDA T
        STA U
        CALL PUTU
        DONE 110
; the digit in U goes to Q, and Q moves on. U = 0
        LOOSE
PUTU:   PUTQ U
        LDM U
        STI #0
        INC QL
        JNZ PUTU1
        INC QH
PUTU1:  RET PUTU

; ---- FX55: V0 to VX into memory at I. FX65: the other way. I moves on past them
        PLACE
F_55:   CALL MANY
F551:   LML Y
        LDA M+
        STA T
        PUTQ T
        LDA #21
        ADDS TIME
        JNC F552
        INC TICK
F552:   INC QL
        JNZ F553
        INC QH
F553:   INC Y
        SUB X
        JCZ F551
        JMP MANY1
        PLACE
F_65:   CALL MANY
F651:   GET QL
        LML Y
        STA M+
        LDA #16
        ADDS TIME
        JNC F652
        INC TICK
F652:   INC QL
        JNZ F653
        INC QH
F653:   INC Y
        SUB X
        JCZ F651
MANY1:  LDA QLOAD
        JNZ MANY2
        LDA QL
        STA IL
        LDA QH
        AND #15
        STA IH
MANY2:  DONE 52
        LOOSE
MANY:   LDM Y
        STI #V
        LDA IL
        STA QL
        LDA IH
        STA QH
        RET MANY

; ---- What a CHIP-8 does not have
        PLACE
BAD:    LDA #<M_BAD
        JMP BROKEN
BADRET: LDA #<M_RET
        JMP BROKEN
BADCALL:
        LDA #<M_DEEP
        JMP BROKEN

; ============================================================
;  DXYN: draw. And 00E0: rub out all of it
; ============================================================
; N rows of eight dots, from I on. A 1 flips the dot. VF = 1 if one was rubbed out.
; The rows are in turn upper halves and lower halves of characters. So there are two loops that are the same but
; for the bits that they flip, 5 and 10, and each goes on into the other
        PLACE
H_DRW:  GETY
        LDM HIT
        STI #0
        LDA IL                  ; Q: the bytes of the sprite
        STA QL
        LDA IH
        STA QH
        VX
        AND #63
        STA COL
        LML Y
        LDA M+
        STA T                   ; the row of dots, in 5 bits: a b c d e. (More than 31 begins again at 0)
        SHR A                   ; a b say which page of SCR,
        SHR A
        SHR A
        AND #3
        ADD #>SCR
        STA PH
        LDA T                   ; c d which 64 bytes of it: they go to the top of the byte
        ADD A
        ADD A
        ADD A
        ADD A
        ADD A
        AND #$C0
        STA ROWL
        LDA NN
        AND #15
        JZ  DRAWN
        STA N
        LDA T                   ; and e, if it is an upper dot or a lower one
        AND #1
        JNZ DOWN1

; ---- a row in the upper halves
UP1:    GET QL
        STA BITS
        JZ  UP9                 ; nothing in it. (A = 0)
        LDA ROWL
        OR  COL
        STA PL                  ; P: the character of the row's first dot
        LDA BITS
UP2:    ADDS BITS               ; (A is BITS: twice it.) The next dot falls out at the top
        JNC UP3
        LDA PL+
        LMP
        LDA #5
        XORS M+                 ; flip it
        AND #1
        JNZ UP3
        INC HIT                 ; there was one, and now there is none
UP3:    INC PL                  ; the next to the right
        AND #63
        JZ  UP8                 ; over the edge
UP4:    LDA BITS
        JNZ UP2                 ; (when only zeros are left, the row is done)
UP7:    LDA PL                  ; how long did this row take? That depends on how far it went to the right
        SUB COL
        AND #63
        ADD A
        ADD A
        STA T
        ADD A
        ADD T                   ; 12 units for every place where a dot could be. (8 for one without, and 16 with)
UP9:    ADD #ROWT
        ADDS TIME
        JNC UP5
        INC TICK
UP5:    INC QL
        JNZ UP6
        INC QH
UP6:    DEC N
        JZ  DRAWN
        JMP DOWN1
UP8:    LDA QCLIP
        JNZ UP7                 ; cut off
        LDA ROWL
        STA PL                  ; or in again at the left
        JMP UP4
ROWT    = 32                    ; and what every row takes, even an empty one

; ---- a row in the lower halves
        LOOSE
DOWN1:  GET QL
        STA BITS
        JZ  DOWN9
        LDA ROWL
        OR  COL
        STA PL
        LDA BITS
DOWN2:  ADDS BITS
        JNC DOWN3
        LDA PL+
        LMP
        LDA #10
        XORS M+
        AND #2
        JNZ DOWN3
        INC HIT
DOWN3:  INC PL
        AND #63
        JZ  DOWN8
DOWN4:  LDA BITS
        JNZ DOWN2
DOWN7:  LDA PL
        SUB COL
        AND #63
        ADD A
        ADD A
        STA T
        ADD A
        ADD T
DOWN9:  ADD #ROWT
        ADDS TIME
        JNC DOWN5
        INC TICK
DOWN5:  INC QL
        JNZ DOWN6
        INC QH
DOWN6:  DEC N
        JZ  DRAWN
        LDA #64                 ; the next row of characters
        ADDS ROWL
        JNC UP1
        INC PH
        XOR #>SCR+1024
        JNZ UP1
        LDA QCLIP               ; over the lower edge
        JNZ DRAWN
        LDM PH
        STI #>SCR
        JMP UP1
        LOOSE
DOWN8:  LDA QCLIP
        JNZ DOWN7
        LDA ROWL
        STA PL
        JMP DOWN4

        LOOSE
DRAWN:  LDA HIT
        JZ  DRAWN1
        LDA #1
DRAWN1: STA VF
        LDA QWAIT
        JNZ RESTED              ; the first interpreter waited here for the picture tube
        DONE 77

; ---- 00E0: every dot that is on flips. 16 characters are looked at in one go
        LOOSE
CLS:    CALL CLEAR
        DONE 35
        LOOSE
CLEAR:  LDA #7                  ; (what the looking takes, in ticks)
        ADDS TICK
        LDM PL
        STI #<SCR
        STI #>SCR
CLR1:   GET PL
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        AND #3
        JNZ CLR3
        LDA #16
        ADDS PL
        JNZ CLR1
CLR2:   INC PH
        XOR #>SCR+1024
        JNZ CLR1
        RET CLEAR
CLR3:   INC TICK                ; one is on, somewhere in these
CLR4:   GET PL
        AND #1
        JZ  CLR5
        LDA PL+
        LMP
        LDA #5
        XORS M+
CLR5:   GET PL
        AND #2
        JZ  CLR6
        LDA PL+
        LMP
        LDA #10
        XORS M+
CLR6:   INC PL
        AND #15
        JNZ CLR4
        LDA PL
        JNZ CLR1
        JMP CLR2

; ---- A random number: four cells that stir each other. RX counts, so it cannot get stuck. (Known as "X ABC")
        LOOSE
RANDOM: INC RX
        XOR RC
        XORS RA
        ADDS RB
        SHR A                   ; (the sum's carry comes in at the top)
        ADD RC
        XOR RA
        STA RC
        RET RANDOM

; ============================================================
;  A frame: 60 times a second
; ============================================================
FRAME:  LDA #FIRST+KEEPS        ; what is over from the last one comes off this one
        ADDS TICK
        CALL KEYS
        LDA MODE
        JNZ LISTED              ; the list is on the screen: it has a use of its own for the keys
        LDA CMD
        JZ  FRAME2
        XOR #C_LIST
        JZ  LEAVE
        LDA CMD
        XOR #C_GO
        JZ  AGAIN
        LDA CMD
        XOR #C_LOOK
        JZ  OTHER
        LDA CMD
        XOR #C_PAUSE
        JNZ FRAME1
        LDA #1
        XORS PAUSED
        JMP FRAME2
FRAME1: LDA CMD
        XOR #C_PLUS
        JZ  FASTER
        LDA CMD
        XOR #C_MINUS
        JZ  SLOWER
FRAME2: LDA PAUSED
        STA RESTS
        JNZ FRAME5
        LDA DT                  ; the timers
        JZ  FRAME3
        DEC DT
FRAME3: LDA ST
        JZ  FRAME4
        DEC ST
        LDA BELL                ; a BEL is a tenth of a second long. So a longer sound is some of them
        JNZ FRAME4A
        LDA #7
        CALL OUT
        LDM BELL
        STI #6
FRAME4A:
        DEC BELL
        JMP FRAME5
FRAME4: STA BELL                ; (A = 0)
FRAME5: LDA SPEEDL              ; COUNT = - SPEED - 1: so it comes to 0 after SPEED instructions
        XOR #$FF
        STA COUNT
        LDA SPEEDH
        XOR #$FF
        STA COUNTH
        CALL SHOW
        LDA RESTS
        JNZ REST
        JMP NEXT1

; ---- the speed: a quarter more, or a quarter less
        LOOSE
FASTER: CALL QUARTER
        LDA T
        ADDS SPEEDL
        LDA U
        ADCS SPEEDH
        AND #$F8                ; (2,047 at the most. There is no time for so many)
        JZ  FRAME2
        LDM SPEEDL
        STI #$FF
        STI #$07
        JMP FRAME2
        LOOSE
SLOWER: CALL QUARTER
        LDA SPEEDL
        SUB T
        STA SPEEDL
        LDA SPEEDH
        SBB U
        STA SPEEDH
        OR  SPEEDL
        JNZ FRAME2
        INC SPEEDL
        JMP FRAME2
; U and T = SPEED / 4, and 1
        LOOSE
QUARTER:
        LDA SPEEDH
        ADD #0                  ; (the carry off)
        SHR A
        STA U
        LDA SPEEDL
        SHR A
        STA T
        LDA U
        ADD #0
        SHR A
        STA U
        LDA T
        SHR A
        ADD #1
        STA T
        LDA U
        ADC #0
        STA U
        RET QUARTER

; ============================================================
;  SHOW: what is different on the screen goes into the ring
; ============================================================
; It looks at 16 characters in one go, and begins where it stopped the last time. So if there is more than the line can
; take, everything still gets its turn
        LOOSE
SHOW:   LDM N
        STI #$C0                ; 64 times 16
SHOW1:  LDA HEAD                ; how many characters wait? With more than a frame's share there is no hurry
        SUB TAIL
        SUB #FULL
        JNC SHOW9
        LDA GL                  ; (G is in plain cells. P is a pointer in registers)
        STA PL
        LDA GH
        STA PH
        GET PL
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        AND #12
        JNZ SHOW4
SHOW2:  LDA #16
        ADDS GL
        JNZ SHOW3
        INC GH
        XOR #>SCR+1024
        JNZ SHOW3
        LDM GH
        STI #>SCR
SHOW3:  INC N
        JNZ SHOW1
SHOW9:  RET SHOW
SHOW4:  LDA #GROUPT           ; there is something in these 16
        ADDS TIME
        JNC SHOW5
        INC TICK
SHOW5:  GET PL
        AND #12
        JZ  SHOW6
        CALL SEND
SHOW6:  INC PL
        AND #15
        JNZ SHOW5
        JMP SHOW2
FULL    = 176                   ; (a frame has time for 192 characters)
GROUPT  = 146                   ; what those 16 take, in units of two steps
CHART   = 55                    ; what a character takes, until it is in the UART

; ---- Send the character at P. If the terminal's cursor is a little before it in the same row, what lies between is
;      sent again: up to 6 characters. To say where to go takes 7 or 8
        LOOSE
SEND:   LDA PH
        XOR CURH
        JNZ MOVE
        LDA PL
        SUB CURL
        JC  MOVE
        STA T                   ; T = how far
        SUB #7
        JNC MOVE
        LDA PL
        AND #63                 ; the column. If it is T or less, CUR is in the row before, or at the start of
        SUB T                   ;   this one. The terminal's cursor is not: it stands behind the last dot of a row
        JCZ MOVE
SEND1:  LDA CURL                ; from CUR to P
        STA QL
        LDA CURH
        STA QH
        GET QL
        AND #3
        STA T                   ; its two dots, and nothing is wrong now
        PUTQ T
        LDA T
        ADD #LOOK
        LML A
        LMH #$FE
        LDA M+
        CALL OUT
        LDA #CHART
        ADDS TIME
        JNC SEND2
        INC TICK
SEND2:  LDA CURL
        XOR PL
        STA T                   ; 0: that was the one at P
        INC CURL
        JNZ SEND3
        INC CURH
SEND3:  LDA T
        JNZ SEND1
        RET SEND
MOVE:   LDA PL
        STA CURL
        LDA PH
        STA CURH
        AND #3                  ; the row: two bits from the page, and two from the low half
        ADD A
        ADD A
        STA T
        LDA PL
        ADD A                   ; (the top bit falls out, and comes in at the bottom)
        ADC #0
        ADD A
        ADC #0
        AND #3
        ADD T
        ADD #ROW0
        STA ROW
        LDA PL
        AND #63
        ADD #COL0
        CALL GOTO
        INC TICK                ; (all of this took about 512 steps)
        JMP SEND1

; ---- The cursor goes to row ROW, column A: ESC [ row ; column H
        LOOSE
GOTO:   STA FIELDN
        LDA #27
        CALL OUT
        LDA #'['
        CALL OUT
        LDA ROW
        CALL NUMBER
        LDA #$3B                ; ;
        CALL OUT
        LDA FIELDN
        CALL NUMBER
        LDA #'H'
        CALL OUT
        RET GOTO
; ---- A number from 0 to 99
        LOOSE
NUMBER: STA T
        LDM U
        STI #'0'
        SUB #10
        JC  NUMB2
NUMB1:  STA T
        INC U
        LDA T
        SUB #10
        JNC NUMB1
        LDA U
        CALL OUT
NUMB2:  LDA T
        ADD #'0'
        CALL OUT
        RET NUMBER

; ============================================================
;  The keys
; ============================================================
; Once a frame. PK0 to PK2 say afterwards which keys are down, and CMD is the command, or 0
        LOOSE
KEYS:   LDM CMD
        STI #0
        LDM PK0
        STI #0
        STI #0
        STI #0
        STI #0
        LDA PNON
        JZ  KEYS1
        LDA #PANELS             ; ---- the panel. As PNKEY asks it (panel.asm), but all of its four bytes are kept:
        ADDS TICK               ;   so two keys can be down at once
        LDA #3
        STA PANEL
        LDA #$42
        CALL PNX
        LDA #$FF
        CALL PNX
        LDA PNB
        STA PK0
        LDA #$FF
        CALL PNX
        LDA PNB
        STA PK1
        LDA #$FF
        CALL PNX
        LDA PNB
        STA PK2
        LDA #$FF
        CALL PNX
        LDA PNB
        STA PK3
        LDA #7
        STA PANEL
        LDA #$40
        CALL PNCMD
        LDA OLD2                ; a command counts once, when its key goes down
        XOR #$FF
        AND PK2
        AND #$20
        JZ  KEYSA
        LDM CMD
        STI #C_LOOK             ; N
KEYSA:  LDA OLD3
        XOR #$FF
        AND PK3
        STA T
        AND #$01
        JZ  KEYSB
        LDM CMD
        STI #C_PLUS             ; +
KEYSB:  LDA T
        AND #$22
        JZ  KEYSC
        LDM CMD
        STI #C_GO               ; G and R
KEYSC:  LDA T
        AND #$04
        JZ  KEYSD
        LDM CMD
        STI #C_PAUSE            ; P
KEYSD:  LDA T
        AND #$10
        JZ  KEYSE
        LDM CMD
        STI #C_LIST             ; S
KEYSE:  LDA T
        AND #$40
        JZ  KEYSF
        LDM CMD
        STI #C_MINUS            ; the minus
KEYSF:  LDA PK2
        STA OLD2
        LDA PK3
        STA OLD3
KEYS1:  INC TAGE                ; ---- the keyboard. How long ago was the last one? 255 is long enough
        JNZ KEYS2
        DEC TAGE
KEYS2:  LDA LSR
        AND #1
        JZ  KEYS3
        LDA RBR
        CALL TYPED,KEYS2
KEYS3:  LDA ESCN                ; an Escape, and nothing after it for four frames: it was the key, and no arrow
        JZ  KEYS4
        JN  KEYS4
        DEC ESCN
        JNZ KEYS4
        LDM CMD
        STI #C_LIST
KEYS4:  LDA TLEFT               ; the typed key is down for some frames more
        JZ  KEYS5
        DEC TLEFT
        LDA TKEY
        CALL ISDOWN             ; (this finds its bit, U)
        LDA TKEY
        ADD #<KEYT+16
        LML A,#>KEYT
        LDA M+
        STA PL                  ; its cell
        LDA U
        LML PL
        ORS M+
KEYS5:  RET KEYS

; ---- A = a character that was typed.
;      A terminal does not say when a key is let go. It sends the letter once, and if the key is held, again and
;      again: but the second one comes only after half a second. So this is the rule:
;        - A typed key is down for 8 frames, 0.13 seconds: enough for a step to the side. In a game where you hold
;          keys (H in the list) for 36, which is 0.6: until the repeats come
;        - The same letter again after 8 frames or less: those are the repeats. The key is held, and is down until
;          6 frames after the last of them
;        - Any other key takes its place at once, and space lets go
        LOOSE
TYPED:  STA CH
        LDA ESCN                ; the third byte of an arrow?
        JN  ARROW
        LDA CH
        XOR #27
        JNZ TYPED1
        LDM ESCN
        STI #4
        JMP TYPED9
TYPED1: LDA ESCN                ; or the second?
        JZ  TYPED2
        LDA CH
        XOR #'['
        JNZ TYPED2
        LDM ESCN
        STI #$80
TYPED9: RET TYPED
TYPED2: LDA CH                  ; small letters become capitals
        SUB #'a'
        JC  TYPED3
        SUB #26
        JNC TYPED3
        LDA CH
        SUB #32
        STA CH
TYPED3: LDA CH
        XOR #13
        JNZ TYPEDA
        LDM CMD
        STI #C_GO
        RET TYPED
TYPEDA: LDA CH
        XOR #9
        JNZ TYPEDB
        LDM CMD
        STI #C_LOOK
        RET TYPED
TYPEDB: LDA CH
        XOR #'P'
        JNZ TYPEDC
        LDM CMD
        STI #C_PAUSE
        RET TYPED
TYPEDC: LDA CH
        XOR #'+'
        JZ  TYPEDD
        XOR #$16                ; (+ XOR =: the same key without shift)
        JNZ TYPEDE
TYPEDD: LDM CMD
        STI #C_PLUS
        RET TYPED
TYPEDE: LDA CH
        XOR #'-'
        JNZ TYPEDF
        LDM CMD
        STI #C_MINUS
        RET TYPED
TYPEDF: LDA CH
        XOR #' '
        JNZ TYPED4
        LDM TLEFT
        STI #0
        RET TYPED
TYPED4: LDM T                   ; one of the 16? LAYOUT has them in their order
        STI #<LAYOUT
TYPED5: LML T,#>LAYOUT
        LDA M+
        JZ  TYPED9              ; none of them
        XOR CH
        JZ  TYPED6
        INC T
        JMP TYPED5
TYPED6: LDA T
        SUB #<LAYOUT
TYPED7: STA CH                  ; ---- CH = the key. An arrow comes in here too
        XOR TKEY
        JNZ TYPED8
        LDA TAGE
        SUB #9
        JNC TYPED8
        LDM TLEFT               ; the same, and so soon: it is held
        STI #6
        JMP TYPEDH
TYPED8: LDA CH
        STA TKEY
        LDM TLEFT
        STI #8
        LDA QHOLD
        JZ  TYPEDH
        LDM TLEFT
        STI #36
TYPEDH: LDM TAGE
        STI #0
        RET TYPED
; ---- an arrow: A up, B down, C right, D left. In a game they are W, S, D and A, the keys 5, 8, 9 and 7
        LOOSE
ARROW:  LDM ESCN
        STI #0
        LDA CH
        SUB #'A'
        JC  TYPED9
        STA T
        SUB #4
        JNC TYPED9
        LDA MODE
        JNZ ARROW4
        LDA T
        JZ  ARROW1
        SUB #2
        JC  ARROW2
        JZ  ARROW3
        LDA #7
        JMP TYPED7
ARROW1: LDA #5
        JMP TYPED7
ARROW2: LDA #8
        JMP TYPED7
ARROW3: LDA #9
        JMP TYPED7
ARROW4: LDA T                   ; in the list: up, down, a page on, a page back
        ADD #<ARROWS
        LML A,#>ARROWS
        LDA M+
        STA CMD
        RET TYPED

; ============================================================
;  A game begins
; ============================================================
; The line SEL of the list says which. Its game goes to COPY
STARTS: CALL SETTINGS
        CALL FETCH
; ---- again: from the copy
AGAIN:  LDM QL                  ; 1. The CHIP-8's memory: zeros,
        STI #<MEM
        STI #>MEM
        LDM U
        STI #0
AGAIN1: PUTQ U
        INC QL
        JNZ AGAIN1
        INC QH
        XOR #>AFTER+256
        JNZ AGAIN1
        CALL DIGITS             ;    the pictures of the digits,
        LDM PL
        STI #<COPY              ;    and the game
        STI #>COPY
        LDM QL
        STI #<MEM+512
        STI #>MEM+512
AGAIN2: GET PL
        STA T
        PUTQ T
        INC QL                  ; (both pointers have the same low half)
        INC PL
        JNZ AGAIN2
        INC QH
        INC PH
        XOR #>COPY+GAME
        JNZ AGAIN2
        LDM X                   ; 2. Its registers
        STI #V
AGAIN3: LML X
        STI #0
        INC X
        XOR #SPEEDL
        JNZ AGAIN3              ; (from V0 to BELL: all that a game changes)
        LDM CSP
        STI #STACK
        LDM PCL
        STI #<MEM+511           ; (the byte before the first)
        STI #>MEM+511
        CALL TABLES2
        LDM TLEFT
        STI #0
        LDM MODE
        STI #0
        CALL STAGE              ; 3. The screen
        LDM PL                  ;    nothing on it, and nothing wrong
        STI #<SCR
        STI #>SCR
        CALL WIPE
GOON:   LDM GL
        STI #<SCR
        STI #>SCR
        STI #0                  ; (CUR: nowhere)
        STI #0
        LDM TIME                ; 4. And the clock
        STI #0
        LDM TICK
        STI #0                  ; ("the frame is over")
        JMP FRAME

; ---- 1,024 zeros from P on
        LOOSE
WIPE:   LDA PL+
        LMP
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        LDA #16
        ADDS PL
        JNZ WIPE
        INC PH
        XOR #>SCR+1024
        JNZ WIPE
        RET WIPE

; ---- other characters for the dots: all of them are sent anew
        LOOSE
OTHER:  INC LOOKN
        XOR #3
        JNZ OTHER1
        STA LOOKN
OTHER1: CALL STAGE
        LDM PL                  ; the terminal shows nothing now: so a dot that is on is wrong, and no other
        STI #<SCR
        STI #>SCR
OTHER2: GET PL
        AND #3
        STA T
        ADD A
        ADD A
        ADD T                   ; (the two dots, and the same two bits further up)
        STA T
        LDA PL
        STA QL
        LDA PH
        STA QH
        PUTQ T
        INC PL
        JNZ OTHER2
        INC PH
        XOR #>SCR+1024
        JNZ OTHER2
        JMP GOON

; ---- Clear the terminal, and write what stands around the dots
        LOOSE
STAGE:  LDA LOOKN               ; which characters?
        ADD A
        ADD A
        ADD #<LOOKS
        STA PL
        LDM X
        STI #LOOK
STAGE1: LML PL,#>LOOKS
        LDA M+
        LML X
        STA M+
        INC PL
        INC X
        XOR #LOOK+4
        JNZ STAGE1
        LDA #<M_STAGE           ; clear, no cursor, and ESC G: letters only
        CALL SAY
        LDA LOOKN
        XOR #2
        JZ  STAGE2
        LDA #<M_FONT            ; ESC F: all 256 characters. Picoterm then builds its letters anew, and does nothing
        CALL SAY                ;   else for some 20 or 30 thousandths of a second. It keeps 2,000 characters
STAGE2: LDM ROW                 ;   that come meanwhile, so nothing has to wait
        STI #2
        LDA #COL0
        CALL GOTO
        LDA #3
        CALL FIELD              ; the title
        CALL PRINTF
        LDA #<M_BY
        CALL SAY
        LDA #4
        CALL FIELD              ; and whose it is
        CALL PRINTF
        LDM ROW                 ; the edge
        STI #ROW0-1
        CALL RULE
STAGE3: INC ROW
        XOR #ROW0+16
        JZ  STAGE4
        LDA #COL0-1
        CALL GOTO
        LDA #'|'
        CALL OUT
        LDA #COL0+64
        CALL GOTO
        LDA #'|'
        CALL OUT
        JMP STAGE3
STAGE4: CALL RULE
        LDM ROW
        STI #ROW0+17
        LDA #COL0
        CALL GOTO
        LDA #5
        CALL FIELD              ; what its keys do
        CALL PRINTF
        LDM ROW
        STI #ROW0+18
        LDA #COL0
        CALL GOTO
        LDA #<M_KEYS
        CALL SAY
        LDA PNON                ; and if there is a panel, where its 16 keys are on the keyboard
        JZ  STAGE5
        INC ROW
        LDA #COL0
        CALL GOTO
        LDA #<M_PANEL
        CALL SAY/SAYB
STAGE5: RET STAGE
; ---- a line from corner to corner, in row ROW
        LOOSE
RULE:   LDA #COL0-1
        CALL GOTO
        LDA #'+'
        CALL OUT
        LDM N
        STI #$C0
RULE1:  LDA #'-'
        CALL OUT
        INC N
        JNZ RULE1
        LDA #'+'
        CALL OUT
        RET RULE

; ---- A game that did what a CHIP-8 cannot. A = what to say
        LOOSE
BROKEN: STA MSG
        LDM ROW
        STI #ROW0+17
        LDA #COL0
        CALL GOTO
        LDA MSG
        CALL SAY/SAYB
        LDA #<M_AT
        CALL SAY/SAYB
        LDA PCH                 ; where: PC is on the instruction's second byte
        CALL HEX1
        LDA PCL
        SUB #1
        STA MSG
        SHR A
        SHR A
        SHR A
        SHR A
        CALL HEX1
        LDA MSG
        CALL HEX1
        LDA #<M_END
        CALL SAY/SAYB
        LDM PAUSED              ; it stands still. (3, and P changes bit 0 only: so it stays so.) Esc or Enter go on
        STI #3
        JMP RESTED
        LOOSE
HEX1:   AND #15
        SUB #10
        JC  HEX2
        ADD #7
HEX2:   ADD #$3A
        CALL OUT
        RET HEX1

; ============================================================
;  The list
; ============================================================
; It is text: the ROM's own, for its five games, or CHIP8.TXT from the card. One line for each game:
;
;       BR8KOUT.CH8|7|H|Br8kout|SharpenedSpoon|Q E: the paddle. Break every brick
;       file, instructions in a frame, quirks (or -), title, author, keys and what it is about
;
; A line that begins with ; or with nothing does not count. *1 to *5 as the file are the games in the ROM.
BOOT:   LDA #<M_HI              ; the terminal as it should be, whatever was left on it
        CALL SAY
        CALL ROMLIST
        LDM FOUND
        STI #0
        LDM SEL
        STI #0
        STI #0                  ; (TOP)
        STI #0                  ; (NLINES)
        LDM MSG
        STI #0
        CALL SDMNT              ; is there a card? (If not, this goes to NOCARD)
        CALL CARDTXT
        CALL LINES
        CALL OTHERS             ; the games on it that the list does not name
NOCARD: CALL LINES
        JMP ENTER
; ---- leave a game
LEAVE:  LDA #<M_HI
        CALL SAY
ENTER:  LDM MODE
        STI #1
        CALL DRAWL
LISTGO: LDM TIME
        STI #0
        LDM TICK
        STI #0
        LDM RESTS
        STI #1
        JMP REST

; ---- a frame with the list on the screen
LISTED: INC RA                  ; (how long you take to choose is where the random numbers begin)
        LDA CMD
        JZ  LISTG9
        XOR #C_GO
        JZ  STARTS
        LDA CMD
        XOR #C_PLUS
        JZ  LISTDN
        LDA CMD
        XOR #C_MINUS
        JZ  LISTUP
        LDA CMD
        XOR #C_NEXTP
        JZ  LISTPD
        LDA CMD
        XOR #C_LASTP
        JZ  LISTPU
LISTG9: LDM RESTS
        STI #1
        JMP REST
        LOOSE
LISTDN: LDA SEL
        ADD #1
        XOR NLINES
        JZ  LISTG9              ; the last one
        LDA #' '
        CALL MARK
        INC SEL
        SUB TOP
        SUB #ROWS
        JC  LISTM
        LDA SEL                 ; the next page begins with it
        STA TOP
        JMP ENTER
        LOOSE
LISTUP: LDA SEL
        JZ  LISTG9
        LDA #' '
        CALL MARK
        DEC SEL
        SUB TOP
        JNC LISTM
        LDA TOP
        SUB #ROWS
        STA TOP
        JMP ENTER
LISTM:  LDA #'>'
        CALL MARK
        CALL WHOSE
        JMP LISTGO
        LOOSE
LISTPD: LDA TOP
        ADD #ROWS
        STA T
        SUB NLINES
        JNC LISTG9
        LDA T
        STA TOP
        STA SEL
        JMP ENTER
        LOOSE
LISTPU: LDA TOP
        JZ  LISTG9
        SUB #ROWS
        STA TOP
        STA SEL
        JMP ENTER
ROWS    = 19                    ; games on the screen at once: rows 3 to 21

; ---- draw it
        LOOSE
DRAWL:  LDA #<M_CLEAR
        CALL SAY
        LDA #<M_LIST
        CALL SAY
        LDA TOP
        STA LINEN
        LDM ROW
        STI #3
DRAWL1: LDA LINEN
        XOR NLINES
        JZ  DRAWL2
        LDA #3
        CALL GOTO
        LDM WIDTH
        STI #22
        LDA #3
        CALL FIELD/FIELD0       ; the title, in 22 columns,
        CALL PRINTF/PRINTP
        LDA #5
        CALL FIELD/FIELD0       ; and the line
        CALL PRINTF
        INC LINEN
        INC ROW
        XOR #ROWS+3
        JNZ DRAWL1
DRAWL2: LDM ROW
        STI #24
        LDA #3
        CALL GOTO
        LDA #<M_HELP
        CALL SAY
        LDA MSG                 ; something went wrong?
        JZ  DRAWL3
        LDM ROW
        STI #22
        LDA #3
        CALL GOTO
        LDA MSG
        CALL SAY/SAYB
        LDM MSG
        STI #0
DRAWL3: LDA #'>'
        CALL MARK
        CALL WHOSE
        RET DRAWL
; ---- A goes before the line that is chosen
        LOOSE
MARK:   STA WIDTH
        LDA SEL
        SUB TOP
        ADD #3
        STA ROW
        LDA #1
        CALL GOTO
        LDA WIDTH
        CALL OUT
        RET MARK
; ---- below the list: who wrote it, and how fast it runs
        LOOSE
WHOSE:  LDM ROW
        STI #23
        LDA #3
        CALL GOTO
        LDA #<M_BY
        CALL SAY
        LDA #4
        CALL FIELD
        CALL PRINTF
        LDA #<M_SPEED
        CALL SAY
        LDA #1
        CALL FIELD
        CALL PRINTF
        LDA #<M_SPEED1
        CALL SAY
        RET WHOSE

; ---- Q = where field A of a line begins. FIELD: of the line that is chosen. FIELD0: of line LINEN
        LOOSE
FIELD:  STA FIELDN
        LDA SEL
        STA LINEN
        LDA FIELDN
FIELD0: STA FIELDN
        LML LINEN,#>LINEL
        LDA M+
        STA QL
        LML LINEN,#>LINEH
        LDA M+
        STA QH
        LDA FIELDN
FIELD1: JZ  FIELD3
FIELD2: CALL ENDS               ; (a line that is too short has nothing in its last fields)
        JZ  FIELD3
        CALL QON
        LDA CH
        XOR #'|'
        JNZ FIELD2
        DEC FIELDN
        JMP FIELD1
FIELD3: RET FIELD
; ---- CH = the byte at Q. A = 0 if the line ends there
        LOOSE
ENDS:   GET QL
        STA CH
        JZ  ENDS1
        XOR #13
        JZ  ENDS1
        LDA CH
        XOR #10
ENDS1:  RET ENDS
        LOOSE
QON:    INC QL
        JNZ QON1
        INC QH
QON1:   RET QON
; ---- Print the field at Q. PRINTP: and spaces after it, until it is WIDTH wide
        LOOSE
PRINTF: LDM WIDTH
        STI #0
PRINTP: CALL ENDS
        JZ  PRINT2
        LDA CH
        XOR #'|'
        JZ  PRINT2
        LDA CH
        CALL OUT
        CALL QON
        LDA WIDTH
        JZ  PRINTP
        DEC WIDTH
        JNZ PRINTP
        RET PRINTF
PRINT2: LDA WIDTH
        JZ  PRINT3
        LDA #' '
        CALL OUT
        DEC WIDTH
        JMP PRINT2
PRINT3: RET PRINTF
; ---- The text at A, in page TXT. SAYB: in the page after it
        LOOSE
SAYB:   STA QL
        LDM QH
        STI #>TXTB
        JMP SAY1
        LOOSE
SAY:    STA QL
        LDM QH
        STI #>TXT
SAY1:   GET QL
        JZ  SAY2
        CALL OUT
        CALL QON,SAY1
SAY2:   RET SAY

; ---- Where does each line of the list begin? NLINES, LINEL and LINEH
        LOOSE
LINES:  LDM QL
        STI #<LIST
        STI #>LIST
        LDM NLINES
        STI #0
LINES1: GET QL
        JZ  LINES9
        XOR #$3B                ; ;
        JZ  LINES2
        CALL ENDS
        JZ  LINES2
        LDA QL
        LML NLINES,#>LINEL
        STA M+
        LDA QH
        LML NLINES,#>LINEH
        STA M+
        INC NLINES
        JZ  LINES8              ; (255 are enough)
LINES2: CALL ENDS               ; on to the end of this one,
        JZ  LINES3
        CALL QON,LINES2
LINES3: LDA CH                  ;   and past it
        JZ  LINES9
        XOR #10
        JZ  LINES4
        CALL QON,LINES2
LINES4: CALL QON,LINES1
LINES8: DEC NLINES
LINES9: RET LINES

; ---- What a line says of its game: SPEED, and the quirks
        LOOSE
SETTINGS:
        LDM SPEEDL
        STI #0
        STI #0
        LDM X                   ; QSHIFT to QHOLD: no
        STI #QSHIFT
SETT1:  LML X
        STI #0
        INC X
        XOR #QHOLD+1
        JNZ SETT1
        LDA #1
        CALL FIELD
SETT2:  GET QL                  ; SPEED = 10 SPEED + the digit
        SUB #'0'
        JC  SETT4
        STA T
        SUB #10
        JNC SETT4
        LDM U
        STI #0
        LDM N
        STI #$F6                ; (ten times)
SETT3:  LDA SPEEDL
        ADDS T
        LDA SPEEDH
        ADCS U
        INC N
        JNZ SETT3
        LDA T
        STA SPEEDL
        LDA U
        STA SPEEDH
        CALL QON,SETT2
SETT4:  LDA SPEEDL
        OR  SPEEDH
        JNZ SETT5
        LDM SPEEDL
        STI #15                 ; (no number)
SETT5:  LDA #2
        CALL FIELD
SETT6:  GET QL                  ; each letter: which is it, in QUIRKS?
        STA CH
        LDM PL
        STI #<QUIRKS
        LDM X
        STI #QSHIFT
SETT7:  LML PL,#>QUIRKS
        LDA M+
        JZ  SETT9               ; none of them
        XOR CH
        JZ  SETT8
        INC PL
        INC X
        JMP SETT7
SETT8:  LML X
        STI #$FF
SETT9:  CALL ENDS
        JZ  SETT10
        LDA CH
        XOR #'|'
        JZ  SETT10
        CALL QON,SETT6
SETT10: RET SETTINGS

; ---- The game of the line that is chosen goes to COPY
        LOOSE
FETCH:  LDM QL                  ; zeros first
        STI #<COPY
        STI #>COPY
        LDM U
        STI #0
FETCH1: PUTQ U
        INC QL
        JNZ FETCH1
        INC QH
        XOR #>COPY+GAME
        JNZ FETCH1
        LDA #0
        CALL FIELD
        GET QL
        XOR #'*'
        JNZ FETCH2
        CALL QON
        GET QL                  ; in the ROM: 1 to 5
        LMH #>COPY
        LML #<COPY
        SUB #'1'
        JZ  GAME1
        SUB #1
        JZ  GAME2
        SUB #1
        JZ  GAME3
        SUB #1
        JZ  GAME4
        JMP GAME5
FETCH2: LDM PL                  ; on the card. Its name goes to where sd.asm looks for one: 12 characters, and a 0
        STI #<SDNAME
FETCH3: CALL ENDS
        JZ  FETCH4
        LDA CH
        XOR #'|'
        JZ  FETCH4
        LDA CH
        LML PL,#>SDNAME
        STA M+
        CALL QON
        INC PL
        XOR #<SDNAME+12
        JNZ FETCH3
FETCH4: LML PL,#>SDNAME
        STI #0
        CALL SDMNT              ; (the card may be another one by now. This moves Q)
        LDM SDNB
        STI #<SDNAME
        CALL SDFND
        JNZ NOFILE
        LDM QL
        STI #<COPY
        STI #>COPY
        LDM PH                  ; seven sectors: 3,584 bytes
        STI #7
        CALL SECTORS
        RET FETCH
; ---- The file that sd.asm found goes to Q: PH sectors at the most. LENGTH says how many it has
        LOOSE
SECTORS:
        LDA DOFF                ; its length is in bytes 13 to 15
        ADD #15
        LML A,#>SDBUF
        LDA M+
        JNZ TOOBIG              ; 64K and more
        LDA DOFF
        ADD #14
        LML A,#>SDBUF
        LDA M+
        STA T
        LDA DOFF
        ADD #13
        LML A,#>SDBUF
        LDA M+
        ADD #$FF                ; the carry: some bytes over
        LDA T
        ADC #1
        SHR A                   ; how many sectors: half as many as pages, and what is over is one too
        STA NN
        LDA PH
        SUB NN
        JC  TOOBIG
        LDA SLOT
        STA C3
        LDM C4
        STI #0
SECT1:  LDA C4
        XOR NN
        JZ  SECT2
        LDA #0
        CALL SDIO
        LDM QL                  ; (Q has gone two bytes too far: the checksum)
        STI #0
        INC C4
        JMP SECT1
SECT2:  LDA QH                  ; the last checksum is still there. Zeros instead: they end a text, too
        LML #0
        LMH A
        STI #0
        STI #0
        RET SECTORS

; ---- CHIP8.TXT, if the card has one, takes the place of the ROM's list
        LOOSE
CARDTXT:
        LML #<SDNAME,#>SDNAME
        TEXT "CHIP8.TXT\0"
        LDM SDNB
        STI #<SDNAME
        CALL SDFND
        JNZ CARDT9
        INC FOUND
        LDM QL
        STI #<LIST
        STI #>LIST
        LDM PH
        STI #30                 ; (LIST to LISTEND)
        CALL SECTORS
CARDT9: CALL SDMNT/SDDIR        ; (the directory again, from the start)
        RET CARDTXT

; ---- Every file .CH8 that no line names gets a line of its own, at the end of the list
        LOOSE
OTHERS: LDM QL                  ; P = the end of the list
        STI #<LIST
        STI #>LIST
OTH0:   GET QL
        JZ  OTH1
        CALL QON,OTH0
OTH1:   LDA QL
        STA PL
        LDA QH
        STA PH
OTH2:   LML DOFF,#>SDBUF        ; ---- the next entry of the directory. SDQ walks along its name
        LDA M+
        JZ  OTH9
        LDA DOFF
        STA SDQ
OTH3:   LML SDQ,#>SDBUF
        LDA M+
        JZ  OTH9                ; it has no ending
        XOR #'.'
        JZ  OTH4
        INC SDQ
        JMP OTH3
OTH4:   LML SDQ,#>SDBUF
        INM
        LDA M+
        XOR #'C'
        JNZ OTH9
        LDA M+
        XOR #'H'
        JNZ OTH9
        LDA M+
        XOR #'8'
        JNZ OTH9
        LDA M+
        JNZ OTH9
        LDM LINEN               ; is there a line with this name?
        STI #0
OTH5:   LDA LINEN
        XOR NLINES
        JZ  OTH7
        LDA #0
        CALL FIELD/FIELD0
        LDA DOFF
        STA SDQ
OTH6:   GET QL
        STA CH
        LML SDQ,#>SDBUF
        LDA M+
        JZ  OTH6A               ; the name is over. Is the field?
        XOR CH
        JNZ OTH6B
        CALL QON
        INC SDQ
        JMP OTH6
OTH6A:  LDA CH
        XOR #'|'
        JZ  OTH9                ; yes: the list has it
OTH6B:  INC LINEN
        JMP OTH5
OTH7:   LDA PH                  ; no. Is there room for one more?
        XOR #>LISTEND
        JZ  OTHEND
        LDA PL
        STA QL
        LDA PH
        STA QH
        CALL OTHNAME
        LDA #<M_PLAIN           ; what it is taken for, if nobody says: as in 1977
        CALL COPYTXT
        CALL OTHNAME
        LDA #<M_PLAIN1
        CALL COPYTXT
        LDA QL
        STA PL
        LDA QH
        STA PH
        PUTQ U                  ; (U = 0: COPYTXT leaves it so)
OTH9:   CALL SDNXT
        JNZ OTH2
OTHEND: RET OTHERS
; the name of this entry goes to Q, and Q moves on
        LOOSE
OTHNAME:
        LDA DOFF
        STA SDQ
OTHN1:  LML SDQ,#>SDBUF
        LDA M+
        JZ  OTHN2
        STA U
        CALL PUTU
        INC SDQ
        JMP OTHN1
OTHN2:  RET OTHNAME
; the text at A, in page TXT, goes to Q
        LOOSE
COPYTXT:
        STA X
COPYT1: LML X,#>TXT
        LDA M+
        STA U
        JZ  COPYT2
        CALL PUTU
        INC X
        JMP COPYT1
COPYT2: RET COPYTXT

; ---- what can go wrong with the card
        LOOSE
NOFILE: LDA #<M_NOF
        JMP WRONG
TOOBIG: LDA #<M_BIG
        JMP WRONG
SDOLD:  LDA #<M_OLD
        JMP WRONG
SDFAIL: LDA #<M_FAIL
        JMP WRONG
SDNOT:  LDA #<M_NOT
        JMP WRONG
SDNC:   LDA NLINES              ; no card: at power on that is nothing to complain about. The ROM has five games
        JZ  NOCARD
        LDA #<M_NC
WRONG:  STA MSG
        LDA NLINES
        JZ  NOCARD
        JMP ENTER

; ============================================================
;  What is put into RAM
; ============================================================
        LOOSE
TABLES: LML #0,#>TXT            ; ---- OPTAB. An instruction's first digit says what it is: so each of these 16
        BYTES @H_0,@H_JP,@H_CALL,@H_SE,@H_SNE,@H_SER,@H_LD,@H_ADD
        BYTES @H_SUM,@H_SNER,@H_LDI,@H_JPV,@H_RND,@H_DRW,@H_KEY,@H_F
        LDM X                   ;      goes there 16 times. (They wait in page TXT, which gets its texts later)
        STI #0
TABLE1: LDA X
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        LML A,#>TXT
        LDA M+
        LML X,#>OPTAB
        STA M+
        INC X
        JNZ TABLE1
        LML #0,#>FTAB           ; ---- FTAB: most of it is no instruction
TABLE2: LDA #@BAD
        STA M+
        INC X
        JNZ TABLE3
        JMP TABLE4
TABLE3: LML X,#>FTAB
        JMP TABLE2
TABLE4: LML #$07,#>FTAB
        STI #@F_07
        LML #$0A
        STI #@F_0A
        LML #$15
        STI #@F_15
        LML #$18
        STI #@F_18
        LML #$1E
        STI #@F_1E
        LML #$29
        STI #@F_29
        LML #$33
        STI #@F_33
        LML #$55
        STI #@F_55
        LML #$65
        STI #@F_65
        AT   KEYT               ; ---- a key's bit, as the panel has it (docs/panel.md),
        BYTES 1,2,4,16,32,64,1,2,4,16,32,64,1,2,4,16
        BYTES PK0,PK0,PK0,PK0,PK0,PK0,PK1,PK1,PK1,PK1,PK1,PK1,PK2,PK2,PK2,PK2
        AT   LAYOUT             ;      where the 16 keys are on a keyboard: key 0 is X, key 1 is 1 ...
        TEXT "X123QWEASDZC4RFV\0"
        AT   QUIRKS             ;      the quirks' letters, in the order of the cells from QSHIFT on
        TEXT "SIJCVLH\0"
        AT   LOOKS              ;      and the dots: none, the upper, the lower, both
        BYTES $20,$DF,$DC,$DB   ; CP437, the IBM PC's
        BYTES $20,$95,$A2,$A0   ; NuPetSCII, which is what a new Picoterm has
        BYTES $20,$27,$2E,$3A   ; and what every terminal has: ' . :
        AT   ARROWS
        BYTES C_MINUS,C_PLUS,C_NEXTP,C_LASTP    ; up, down, right, left
        AT   TXT                ; ---- what this ROM says. SAY finds a text by its low byte, so each is all in one page.
M_HI    = HERE                  ;      (TEXT has no way to write an Escape. It is the 27)
        BYTES 27
        TEXT "[?25h"            ; the cursor on,
        BYTES 27
        TEXT "G\0"              ; and the terminal's own letters
M_STAGE = HERE
        BYTES 27
        TEXT "[?25l"            ; the cursor off,
        BYTES 27
        TEXT "G"
M_CLEAR = HERE
        BYTES 27
        TEXT "[2J\0"            ; and nothing on the screen
M_FONT  = HERE
        BYTES 27
        TEXT "F\0"              ; all 256 characters
M_LIST  = HERE
        BYTES 27
        TEXT "[HCHIP-8\0"
M_HELP  = HERE
        TEXT "Arrows choose, Enter plays\0"
M_KEYS  = HERE
        TEXT "Esc games  Enter again  P pause  - + speed  Tab other dots\0"
M_BY    = HERE
        TEXT " by \0"
M_SPEED = HERE
        TEXT ", \0"
M_SPEED1 = HERE
        TEXT "/frame\0"
M_PLAIN = HERE
        TEXT "|15|CVL|\0"
M_PLAIN1 = HERE
        TEXT "||\n\0"
        AT   TXTB               ; ---- what can go wrong
M_BAD   = HERE
        TEXT "That is no instruction of a CHIP-8\0"
M_RET   = HERE
        TEXT "A return, and nothing had called\0"
M_DEEP  = HERE
        TEXT "More than 16 calls deep\0"
M_AT    = HERE
        TEXT " at \0"
M_END   = HERE
        TEXT ". Esc or Enter\0"
M_PANEL = HERE
        TEXT "Panel: 123C 456D 789E A0BF for 1234 QWER ASDF ZXCV, S for Esc\0"
M_NC    = HERE
        TEXT "No card\0"
M_NOF   = HERE
        TEXT "This is not on the card\0"
M_BIG   = HERE
        TEXT "Too big\0"
M_OLD   = HERE
        TEXT "Card too old\0"
M_FAIL  = HERE
        TEXT "Card error\0"
M_NOT   = HERE
        TEXT "Not formatted\0"
        RET TABLES

; ---- What the last digit of 8XYN says. Two of them depend on the quirk S
        LOOSE
TABLES2:
        AT   SUMTAB
        BYTES @S_LD,@S_OR,@S_AND,@S_XOR,@S_ADD,@S_SUB,@S_SHR,@S_SUBN
        BYTES @BAD,@BAD,@BAD,@BAD,@BAD,@BAD,@S_SHL,@BAD
        LDA QSHIFT
        JZ  TABS1
        LML #<SUMTAB+6,#>SUMTAB
        STI #@S_SHRX
        LML #<SUMTAB+14
        STI #@S_SHLX
TABS1:  RET TABLES2

; ---- The pictures of the 16 digits: four dots wide and five high, in the upper half of each byte
        LOOSE
DIGITS: AT   MEM
        BYTES $F0,$90,$90,$90,$F0   ; 0
        BYTES $20,$60,$20,$20,$70   ; 1
        BYTES $F0,$10,$F0,$80,$F0   ; 2
        BYTES $F0,$10,$F0,$10,$F0   ; 3
        BYTES $90,$90,$F0,$10,$10   ; 4
        BYTES $F0,$80,$F0,$10,$F0   ; 5
        BYTES $F0,$80,$F0,$90,$F0   ; 6
        BYTES $F0,$10,$20,$40,$40   ; 7
        BYTES $F0,$90,$F0,$90,$F0   ; 8
        BYTES $F0,$90,$F0,$10,$F0   ; 9
        BYTES $F0,$90,$F0,$90,$90   ; A
        BYTES $E0,$90,$E0,$90,$E0   ; B
        BYTES $F0,$80,$80,$80,$F0   ; C
        BYTES $E0,$90,$90,$90,$E0   ; D
        BYTES $F0,$80,$F0,$80,$F0   ; E
        BYTES $F0,$80,$F0,$80,$80   ; F
        RET DIGITS

; ---- The list if there is no card, and its five games. Each is as its author made it: software/README.md
        LOOSE
ROMLIST:
        AT   LIST
        TEXT "*1|30|-|Slippery Slope|JohnEarnest|WASD: slide on thin ice. E: retry level\n"
        TEXT "*2|15|-|ChipWar|JohnEarnest|WASD E: attack. Q: end turn. A dice war\n"
        TEXT "*3|15|H|Down8|tinaun|W: start. A D: fall, bounce on each ledge\n"
        TEXT "*4|7|-|Mini Lights Out|tobiasvl|1234 QWER ASDF ZXCV: put all lights out\n"
        TEXT "*5|7|H|Br8kout|SharpenedSpoon|A D: the paddle. Break every brick\n\0"
        RET ROMLIST
        LOOSE
GAME1:  TEXT software/SLIPPERY.CH8
        RET FETCH
        LOOSE
GAME2:  TEXT software/CHIPWAR.CH8
        RET FETCH
        LOOSE
GAME3:  TEXT software/DOWN8.CH8
        RET FETCH
        LOOSE
GAME4:  TEXT software/LIGHTS.CH8
        RET FETCH
        LOOSE
GAME5:  TEXT software/BR8KOUT.CH8
        RET FETCH

; ============================================================
;  The card
; ============================================================
        MACRO SDGET             ; what the card's routines ask of this ROM: the next byte to write
        LDA #0                  ;   (nothing here ever writes to a card)
        JMP \1
        ENDM
        MACRO SDPUT             ;   a byte that was read goes where Q points,
        PUTQ SDT
        ENDM
        MACRO SDSTEP            ;   and Q moves on
        LDA #1
        ADDS QL
        LDA #0
        ADCS QH
        ENDM
        MACRO SDPTR             ;   Q is aimed by whoever asks for a sector,
        ENDM
        MACRO SDDPTR            ;   and for a sector of the directory at SDBUF
        LDM QL
        STI #<SDBUF
        STI #>SDBUF
        ENDM
        INCLUDE ../../shared/folders.asm
        MACRO SDFOLDER
        STI #F_CH8
        ENDM
        INCLUDE ../../shared/sd.asm
        INCLUDE ../../shared/panel.asm
