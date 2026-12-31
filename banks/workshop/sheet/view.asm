; ============================================================
;  What is on the screen. This part is in the short instructions of ops.asm, and what is done for every letter is in machine code: screen.asm
; ============================================================
; Row 0 says what is in the cursor's cell, and there it is typed. Row 1 has the letters of the columns, rows 2 to 22 the sheet, and row 23 the file, what the
; keys do, or a message.
;
; Each row is laid out in ROWBUF as it should be, and OUT sends what is not on the screen yet: SCR has a copy of that. In both a character with
; bit 7 on is dark on light. Column 79 is never used, for after it terminals differ.

; ---- Draw what is not right yet. If a key comes, stop: DRAWN stays 0
DRAW    = HERE
        NAT  BLANK
        LD   LISTM
        IFNZ DRAWL0
        LD   EMODE              ; ---- row 0
        IFNOT 2,DRAW1
        MOVD QL,ASKL            ; a question
        NATAT WORDN,WORDS
        GO   DRAW2
DRAWL0  = HERE
        FAR  DRAWL
DRAW1   = HERE                  ; or the cell's name,
        LDN  0
        STD  RCD
        MOV  RC,CURC
        MOVD RRL,CURL
        DO   NAMREF
        NATAT NUMOUT,NUMO9      ; (Q and SLN = what is in NB)
        NAT  WORDN
        SET  COL,6
        LD   EMODE
        IFNZ DRAW2
        DO   CURRAW             ;   and what is in it
        NAT  WORDN
        GO   DRAW4
DRAW2   = HERE                  ;   or what is typed. If it is too long, so much is not shown at its start that the cursor is on the screen
        SETD QL,FLD*256
        MOV  SLN,FLDN
        LD   COL
        PLUS FPOS
        ST   CCOL
        SUBN WIDE1
        IFNEG DRAW3
        ST   QL
        FROM SLN
        ST   SLN
        SET  CCOL,WIDE-1
DRAW3   = HERE
        SET  CROW,0
        NAT  WORDN
DRAW4   = HERE
        LDN  0
        DO   OUT
        DO   RECAL              ; ---- work it all out, before the rest is drawn
        IFNZ DRAW9
DRAW5   = HERE
        DO   SEE
        DO   BLOCK
        NAT  BLANK              ; ---- row 1
        NATAT COLN,COLS
DRAW6   = HERE                  ; (COL to DEST is the column CC) its letter in the middle
        LD   COL
        FROM DEST
        HALVE
        PLUS COL
        HI   ROWBUF
        STD  T
        LD   CC
        ADDN 64
        PUTB T
        NAT  COLN
        IFNZ DRAW6
        DO   DARKR
        LDN  1
        DO   OUT
        SET  ROW,FIRST          ; ---- the sheet
DRAW7   = HERE
        NAT  KEYQ
        IFNZ DRAW9
        LD   ROW
        ADDN SRL
        HI   ROWBUF
        BYTE
        ST   RWL
        LD   ROW
        ADDN SRH
        HI   ROWBUF
        BYTE
        ST   RWH
        NAT  LAY
        IFZ  DRAW5              ; (a column had to become wider: once more)
        LD   ROW
        DO   OUT
        INCR ROW
        IFNOT LAST+1,DRAW7
DRAW8   = HERE
        DO   STATUS
        MOV  ROW,CROW
        MOV  COL,CCOL
        DO   GOTO
        SET  DRAWN,1
DRAW9   = HERE
        OK
; ---- the list of files, instead of the sheet
DRAWL   = HERE
        SETD QL,L_TITLE
        NATAT WORDN,WORDS
        LDN  0
        DO   OUT
        LD   LTOP               ; the chosen one has to be on the screen
        FROM LK
        IFNEG DRAWL1
        SUBN LAST
        IFNEG DRAWL3
        LD   LK
        SUBN LAST1
        GO   DRAWL2
DRAWL1  = HERE
        LD   LK
DRAWL2  = HERE
        ST   LTOP
DRAWL3  = HERE
        MOV  LJ,LTOP
        SET  ROW,1
DRAWL4  = HERE
        NAT  BLANK
        LD   LJ
        IFNZ DRAWL5
        SETD QL,L_NEW
        GO   DRAWL6
DRAWL5  = HERE
        FROM NF
        IFNEG DRAWL7
        LD   LJ
        HI   INDEX
        BYTE
        DO   ENTRY
        LD   DOFF
        HI   >SDBUF
        STD  QL
DRAWL6  = HERE
        SET  COL,2
        NATAT WORDN,WORDS
        LD   COL
        ADDN 1
        ST   DEST
        LD   LJ
        FROM LK
        IFNZ DRAWL7
        LDN  1
        ST   COL
        ST   CCOL
        NAT  DARK
        MOV  CROW,ROW
DRAWL7  = HERE
        LD   ROW
        DO   OUT
        INCR LJ
        INCR ROW
        IFNOT LAST+1,DRAWL4
        FAR  DRAW8

; ---- Q and SLN = what is in the cursor's cell, as it was typed
CURRAW  = HERE
        SET  SLN,0
        MOVD RWL,CURL
        MOV  CC,CURC
        NAT  CELLAT
        IFZ  CURRA1
        NAT  RAW
CURRA1  = HERE
        OK
; ---- ROWBUF dark on light, all of it
DARKR   = HERE
        SET  COL,0
        SET  DEST,WIDE
        NAT  DARK
        OK

; ---- Which rows and columns are shown? Those that were, if the cursor is among them. If not, as few others as will do. SR = the row of the sheet for each
;      row of the screen
SEE     = HERE
        LD   LEFTC
        FROM CURC
        IFPOS SEE1
        MOV  LEFTC,CURC
SEE1    = HERE
        NATAT COLN,COLS
SEE2    = HERE
        LD   CC
        FROM CURC
        IFZ  SEE5
        NAT  COLN
        IFNZ SEE2
        INCR LEFTC              ; it is too far to the right
        GO   SEE1
SEE5    = HERE
        LD   EMODE
        IFNZ SEE6
        MOV  CCOL,COL
SEE6    = HERE
        LDD  TOPL
        FROMD CURL
        IFPOS SEE7
        MOVD TOPL,CURL
SEE7    = HERE
        SET  ROW,FIRST
        LDN  0
        ST   SEEN
        ST   DV
        LD   FROZEN
        IFZ  SEE8
        LDN  1                  ; the heading, and then row 2 or below
        STD  RWL
        DO   SEEROW
        LDD  TOPL
        SUBN 1
        IFNZ SEE8
        INCD TOPL
SEE8    = HERE
        MOVD RWL,TOPL
SEE9    = HERE
        DO   SEEROW
        LDD  RWL
        IFZ  SEE10
        DO   STEPV
SEE10   = HERE
        LD   ROW
        IFNOT LAST+1,SEE9
        LD   SEEN
        IFNZ SEE12
        MOVD RWL,CURL           ; it is too far down: it comes into the last row
        SET  KCNT,LAST-FIRST
        LD   FROZEN
        FROM KCNT
        ST   KCNT
        SET  DV,1
SEE11   = HERE
        DO   STEPV
        DECR KCNT
        IFNZ SEE11
        MOVD TOPL,RWL
        GO   SEE7
SEE12   = HERE
        OK
; ---- SR for row ROW of the screen is RW
SEEROW  = HERE
        LD   ROW
        ADDN SRL
        HI   ROWBUF
        STD  T
        LD   RWL
        PUTB T
        LD   ROW
        ADDN SRH
        ST   T
        LD   RWH
        PUTB T
        LDD  RWL
        FROMD CURL
        IFNZ SEERO1
        SET  SEEN,1
        LD   EMODE
        IFNZ SEERO1
        MOV  CROW,ROW
SEERO1  = HERE
        INCR ROW
        OK
; ---- RW = the next row that is shown, or the one before if DV is 1. 0: there is none.
;      If only rows with a word are wanted, the others are passed over. But the cursor's row is always shown
STEPV   = HERE
        LD   DV
        IFNZ STEPV1
        INCD RWL
        GO   STEPV2
STEPV1  = HERE
        LDD  RWL
        SUBN 1
        STD  RWL
STEPV2  = HERE
        LDD  RWL
        IFZ  STEPV9
        LDNN MOST+1
        FROMD RWL
        IFNEG STEPV3
        LDN  0
        STD  RWL
        OK
STEPV3  = HERE
        LDNN ONLYN
        BYTE
        IFZ  STEPV8
        LDD  RWL
        FROMD CURL
        IFZ  STEPV8
        NAT  ROWP               ; is the word in one of its cells?
        IFZ  STEPV
STEPV4  = HERE
        LDD  PL
        BYTE
        IFZ  STEPV
        LDN  <ONLYN
        DO   CELLHAS
        IFNZ STEPV9
        NAT  NEXTC
        GO   STEPV4
STEPV8  = HERE
        LDN  1
STEPV9  = HERE
        OK

; ---- the bottom line: a message, or the file, if it is saved, and the keys that matter most
STATUS  = HERE
        NAT  BLANK
        SET  COL,1
        LD   MSGH
        IFZ  STAT1
        MOVD QL,MSGL
        NATAT WORDN,WORDS
        LDNN M_BIG
        FROMD MSGL
        IFNZ STAT9
        MOVD N0,BIG0            ; (how big it is)
        MOV  N2,BIG2
        SET  NBP,NB
        NATAT OUTA,OUTN
        NATAT NUMOUT,NUMO9
        NAT  WORDN
        GO   STAT9
STAT1   = HERE
        LD   LISTM
        IFZ  STAT2
        LDNN A_LIST
        GO   STAT4
STAT2   = HERE
        SETD QL,HDR*256+NAME
        NATAT WORDN,WORDS
        SET  COL,14
        LDNN HDR*256+MODF
        BYTE
        IFZ  STAT3
        SETD QL,M_UNSAVED
        NATAT WORDN,WORDS
STAT3   = HERE
        SET  COL,25
        LDNN M_KEYS
STAT4   = HERE
        STD  QL
        NATAT WORDN,WORDS
STAT9   = HERE
        DO   DARKR
        LDN  23
; ---- send row W of the screen: what is in ROWBUF and not on the screen
OUT     = HERE
        ST   ROW
        SET  COL,0
OUT1    = HERE
        NAT  ROWDIF             ; COL = the next column that is different, and CH what belongs there
        IFZ  OUT2
        DO   MOVEC
        LD   CH
        NAT  SENDC
        GO   OUT1
; ---- the terminal's cursor goes to ROW and COL. If it is in that row already and only a little to the left,
;      to send the letters between again is shorter
MOVEC   = HERE
        LD   TR
        FROM ROW
        IFNZ GOTO
MOVEC1  = HERE
        LD   TC
        FROM COL
        IFZ  OUT2
        IFNEG GOTO
        SUBN 5
        IFPOS GOTO
        LD   TC
        HI   ROWBUF
        BYTE
        NAT  SENDC
        GO   MOVEC1
; ---- ESC [ row ; column H
GOTO    = HERE
        NAT  ESC
        LD   ROW
        ST   TR
        DO   TWO
        LDN  ';'
        NAT  TX
        LD   COL
        ST   TC
        DO   TWO
        LDN  'H'
        NAT  TX
OUT2    = HERE
        OK
; ---- send W and 1, a number up to 99
TWO     = HERE
        ADDN 1
        ST   T2
        SET  T,'0'
TWO1    = HERE
        LD   T2
        SUBN 10
        IFNEG TWO2
        ST   T2
        INCR T
        GO   TWO1
TWO2    = HERE
        LD   T
        NAT  TX
        LD   T2
        ADDN '0'
        NAT  TX
        OK
; ---- Clear the screen. SCR is all 0 then, and that is no letter: so all of it is sent anew
CLS     = HERE
        SET  ATT,1              ; (nobody knows what it writes. So a blank makes it write light on dark)
        LDN  ' '
        NAT  SENDC
        NAT  ESC
        LDN  '2'
        NAT  TX
        LDN  'J'
        NAT  TX
        SET  TR,$FF
        SET  CNT,TENTHS-8
        LDN  >SCR
        NAT  FILL
        OK
