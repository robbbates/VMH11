; ============================================================
;  The screen, where it has to be quick: what is done for each cell and each letter. view.asm has the rest
; ============================================================
; ---- the same for the cell at P
        LOOSE
RAW:    CALL CELLLN
        STA SLN
        COPY QL,PL
        MORE QL,#2
        GET PL
        STA CH
        AND #NUM
        JNZ RAW1
        LDA CH
        AND #FORM
        JZ  RAW2
        MORE QL,#10             ; a formula: behind what came out of it
        LDA SLN
        SUB #11
        STA SLN
        JMP RAW2
RAW1:   CALL CELLV
        CALL NUMOUT/NUMALL
RAW2:   RET RAW
; ---- Q and SLN = what the cell at P shows, and KIND = 1 if that belongs at the right side
        LOOSE
SHOW:   CALL CELLV
        STC KIND,#0
        LDA VT
        JZ  SHOW2
        XOR #1
        JZ  SHOW1
        LDA FA                  ; an error
        STA QL
        STC QH,#ERRS
        CALL TXTLEN
        JMP SHOW9
SHOW1:  COPY QL,FA
        LDA FA+2
        STA SLN
        JMP SHOW9
SHOW2:  CALL NUMOUT
        INC KIND
SHOW9:  RET SHOW

; ---- Lay out a row of the sheet: RW, or nothing if that is 0. A = 0: a number needs a wider column. That is written down, and all has to be laid out again
        LOOSE
LAY:    CALL BLANK
        LDA RWL
        OR  RWH
        JZ  LAY8
        COPY N0,RWL             ; its number
        STC N2,#0
        STC NBP,#NB
        CALL OUTA/OUTN
        CALL NUMOUT/NUMO9
        LDA #3
        SUB SLN
        STA COL
        CALL WORDN
        CALL COLN/COLS
        CALL ROWP
        JZ  LAY5
        CALL FINDC              ; P = its first cell on the screen
LAY1:   GET PL
        AND #31
        JZ  LAY5
        XOR CC
        JNZ LAY4
        CALL SHOW
        LDA DEST
        SUB COL
        SUB SLN
        STA T3                  ; T3 = how much of the column stays free
        JNC LAY2
        LDA KIND
        JNZ LAY9
LAY2:   LDA COL                 ; a longer text before this cell goes on into the empty ones behind it, but not into this one
        SUB #1
        STA XI
LAY2A:  LDA #' '
        LML XI,#ROWBUF
        STA M+
        INC XI
        XOR #WIDE
        JNZ LAY2A
        LDA KIND
        JZ  LAY3
        LDA T3
        ADDS COL
LAY3:   CALL WORDN
        CALL NEXTC
LAY4:   CALL COLN
        JNZ LAY1
LAY5:   LDA RWL                 ; is it in the block? Then the block's columns are dark
        SUB B1L
        LDA RWH
        SBB B1H
        JC  LAY8
        LDA B2L
        SUB RWL
        LDA B2H
        SBB RWH
        JC  LAY8
        CALL COLN/COLS
LAY6:   LDA CC
        SUB B1C
        JC  LAY7
        LDA B2C
        SUB CC
        JC  LAY7
        CALL DARK
LAY7:   CALL COLN
        JNZ LAY6
LAY8:   LDA #1
        JMP LAYX
LAY9:   LDA CC
        ADD #WID
        STA T
        LDA SLN
        LML T,#ROWBUF
        STA M+
        LDA #0
LAYX:   RET LAY
; ---- The columns of the screen, one after the other. COL and DEST = where column CC starts and ends. COLS: the first one. COLN: the next. A = 0: there is no more
        LOOSE
COLN:   INC CC
        XOR #27
        JZ  COLN9
        LDA DEST
        ADD #1
        JMP COLS1
COLS:   LDA LEFTC               ; (CALL COLN/COLS)
        STA CC
        LDA #4
COLS1:  STA COL
        LDA CC
        ADD #WID
        LML A,#ROWBUF
        LDA M+
        ADD COL
        STA DEST
        SUB #WIDE+1             ; (a column that has not enough room is not shown at all: half a number would be a wrong one)
        JNC COLN8
        LDA #1
        JMP COLN9
COLN8:  LDA #0
COLN9:  RET COLN
; ---- from COL to DEST dark on light
        LOOSE
DARK:   LDA COL
        XOR DEST
        JZ  DARK9
        LML COL,#ROWBUF
        LDA #$80
        ORS M+
        INC COL
        JMP DARK
DARK9:  RET DARK

; ---- ROWBUF is all blank, and COL at its start
        LOOSE
BLANK:  LML #0,#ROWBUF
        LDA #TENTHS-80
BLANK1: STI #' '
        ADD #1
        JNZ BLANK1
        STC COL,#0
        RET BLANK
; ---- SLN letters from Q on go to ROWBUF, from COL on. (CALL WORDN/WORDS: up to a 0)
        LOOSE
WORDS:  STC SLN,#$FF
WORDN:  LDA SLN
        JZ  WORDN9
        LDA COL
        XOR #WIDE
        JZ  WORDN9
        GET QL
        JZ  WORDN9
        STA CH
        SUB #32
        SUB #95
        JC  WORDN1
        STC CH,#'?'             ; (no plain letter)
WORDN1: LDA CH
        LML COL,#ROWBUF
        STA M+
        INC COL
        DEC SLN
        INC QL
        JNZ WORDN
        INC QH
        JMP WORDN
WORDN9: RET WORDN

; ---- Row ROW: from COL on, where is ROWBUF not what is on the screen? COL = that column, CH = what belongs there, and SCR has it from now on. A = 0: nowhere
        LOOSE
ROWDIF: CALL POLL
        CALL ROWAT
        JMP ROWDI2
; ---- Q = where row ROW and column COL are in SCR
        LOOSE
ROWAT:  LDA ROW                 ; Q = where it is in SCR: 80 times ROW from its start. That is 5 times ROW, and that 16 times. So its upper four bits are the page,
        ADD A                   ;   and its lower four come first in the byte there
        ADD A
        ADD ROW
        STA QL
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        ADD #>SCR
        STA QH
        LDA QL
        ADD A
        ADD A
        ADD A
        ADD A
        ADD COL
        STA QL
        JNC ROWAT1
        INC QH
ROWAT1: RET ROWAT
ROWDI2: LML COL,#ROWBUF
        LDA M+
        STA CH
        GET QL
        XOR CH
        JNZ ROWDI3
        INC QL
        JNZ ROWDI1
        INC QH
ROWDI1: INC COL
        XOR #WIDE
        JNZ ROWDI2
        JMP ROWDI4
ROWDI3: PUT QL,CH
        LDA #1
ROWDI4: RET ROWDIF
; ---- send a character of ROWBUF
        LOOSE
SENDC:  STA T
        AND #$80
        XOR ATT
        JZ  SENDC2
        XORS ATT
        CALL ESC                ; ESC [ 7 m, or ESC [ 0 m
        LDA ATT
        JZ  SENDC1
        LDA #7
SENDC1: ADD #'0'
        CALL TX
        LDA #'m'
        CALL TX
SENDC2: LDA T
        AND #$7F
        CALL TX
        INC TC
        RET SENDC
; ---- ESC [
        LOOSE
ESC:    LDA #27
        CALL TX
        LDA #'['
        CALL TX
        RET ESC
; ============================================================
;  Keys coming in, and bytes going out
; ============================================================
; ---- The UART holds 16 keys. RING holds 255 more, and every loop here that can take long calls
;      this, the card's too, so nothing that is typed is lost. If RING is full the keys stay in the UART, and
;      that tells the terminal to wait
        LOOSE
POLL:   LDA LSR
        AND #1
        JZ  POLL9
        LDA RIN
        ADD #1
        XOR ROUT
        JZ  POLL9
        LDA RBR
        LML RIN,#RING
        STA M+
        INC RIN
        JMP POLL
POLL9:  RET POLL
; ---- A = 0: no key is waiting
        LOOSE
KEYQ:   CALL POLL
        LDA RIN
        XOR ROUT
        RET KEYQ
; ---- take a key out of RING, into A and CH
        LOOSE
TAKE:   LML ROUT,#RING
        LDA M+
        STA CH
        INC ROUT
        LDA CH
        RET TAKE
; ---- does another byte come within 50 thousandths of a second? A = 0: no
        LOOSE
SOON:   STC TMR,#0,#TENTHS-40   ; (40 times 256 times round. Once is 36 steps)
SOON1:  CALL KEYQ
        JNZ SOON9
        INC TMR
        JNZ SOON1
        INC TMR+1
        JNZ SOON1
SOON9:  RET SOON
; ---- send the byte in A. Keys that come meanwhile are kept
        LOOSE
TX:     STA TXC
TX1:    CALL POLL
        LDA LSR
        AND #$20
        JZ  TX1
        LDA TXC
        STA RBR
        RET TX
