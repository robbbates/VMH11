; ============================================================
;  Cells of a row go into the row that is being written, and the references in their formulas move. In the short instructions of ops.asm
; ============================================================
; ---- W = 0, or all is worked out. (See RECALC: it comes back to the line behind it)
RECAL   = HERE
        LD   DIRTY
        IFZ  RECBA1
        CODEAT RECALC
RECBACK = HERE
        LD   DIRTY
RECBA1  = HERE
        OK
; ---- copy the cells of row P that are in columns CLO to CHI, each one DCOL columns further on. References in formulas move as RFM says. KEEPC does that for
;      row RW, and nothing moves: what a row keeps when something in it changes
KEEPC   = HERE
        LDN  0
        ST   DCOL
        SET  RFM,3
        NAT  ROWP
CELLS   = HERE
        LDD  PL
        IFZ  CELLS9
CELLS1  = HERE
        LDD  PL
        BYTE
        ST   CH
        ANDN 31
        IFZ  CELLS9
        ST   T
        FROM CHI
        IFNEG CELLS9
        LD   CLO
        FROM T
        IFNEG CELLS3
        LD   CH
        PLUS DCOL
        ST   CH
        ANDN FORM
        IFZ  CELLS2
        LD   RFM
        IFIS 3,CELLS2
        DO   REFMOVE
        GO   CELLS1
CELLS2  = HERE
        NAT  COPYC
        GO   CELLS1
CELLS3  = HERE
        NAT  NEXTC
        GO   CELLS1
CELLS9  = HERE
        OK
; ---- Copy the formula at P on top of the heap, and move its references as RFM says. CH = its first byte, as it shall be. P goes on to the next
;      cell.
;        RFM = 0: it is a copy, DR rows and DCOL columns away from the first. So is what it looks at, but not where there is a $
;        RFM = 1: DR = 1, a row was put in at AT, and what was there and below is one further down. DR = -1: row AT was taken out
;        RFM = 2: the same with columns. AT and DR count them
REFMOVE = HERE
        LD   CH
        ANDN $7F
        ADDN STALE
        NAT  ADDB
        MOVD QL,HTL             ; Q = where its length goes
        LDD  PL
        ADDN 12
        STD  EL                 ; its text
        NAT  NEXTC
        SET  CNT,11
REFM1   = HERE                  ; the length, and the ten bytes of what comes out
        LDN  0
        NAT  ADDB
        DECR CNT
        IFNZ REFM1
REFM2   = HERE
        NAT  EPEEK
        IFZ  REFM9
        IFIS '"',REFM6
        NAT  PREF
        IFNZ REFMR
REFM3   = HERE                  ; no reference: this character, and if it is one of a word, all of that
        LD   CH
        NAT  ADDB
        NAT  WORDCH
        ST   CNT
        NAT  ENEXT
        LD   CNT
        IFZ  REFM2
        NAT  EPEEK
        NAT  WORDCH
        IFNZ REFM3
        GO   REFM2
REFM6   = HERE                  ; "text"
        LD   CH
        NAT  ADDB
        NAT  ENEXT
        NAT  EPEEK
        IFZ  REFM9
        IFNOT '"',REFM6
        LD   CH
        NAT  ADDB
        NAT  ENEXT
        GO   REFM2
REFM9   = HERE
        LDN  0
        NAT  ADDB
        LDD  QL                 ; now its length is known
        FROMD HTL
        SUBN 1
        STD  T
        LD   T+1                ; (more than 255: nobody writes such a formula)
        IFNZ REFM10
        LD   T
        PUTB QL
        OK
REFM10  = HERE
        CODEAT FULL
; a reference. Where does it go?
REFMR   = HERE
        LD   RFM
        IFZ  REFMR5
        IFIS 1,REFMR1
        LD   RC                 ; columns: put the column where the row is for a moment
        GO   REFMR2
REFMR1  = HERE
        LDD  RRL
REFMR2  = HERE
        STD  N0
        IFZ  REFMRW              ; (A:A has no row)
        LDD  ATL                ; before AT nothing moves
        FROMD N0
        IFNEG REFMRW
        IFNZ REFMR3
        LDD  DRL                ; it is AT itself. If that was taken out, there is nothing to look at any more
        IFPOS REFMR3
        LD   CH                 ;   but a block still has its other rows. Its first one is now what came up,
        IFIS ':',REFMRW
        MOVD M0,N0
        NAT  COLON              ;   and its last one is the one above
        IFNZ REFMX
        MOVD N0,M0              ; (COLON uses N)
REFMR3  = HERE
        LDD  N0
        PLUSD DRL
        STD  N0
        LD   RFM
        IFIS 1,REFMR4
        MOV  RC,N0
        GO   REFMC
REFMR4  = HERE
        MOVD RRL,N0
        GO   REFMC
REFMRW  = HERE
        FAR  REFMW
REFMR5  = HERE                  ; a copy
        LD   RCD
        IFNZ REFMR6
        LD   RC
        PLUS DCOL
        ST   RC
REFMR6  = HERE
        LD   RRD
        IFNZ REFMC
        LDD  RRL
        IFZ  REFMC1
        PLUSD DRL
        STD  RRL
REFMC   = HERE                  ; is it still on the sheet?
        LDD  RRL
        IFNZ REFMC2
        LD   RFM                ; (row 0: A:A, or it fell off)
        IFNOT 2,REFMX
        GO   REFMC1
REFMC2  = HERE
        IFNEG REFMX
        LDNN MOST
        FROMD RRL
        SUBN 1
        IFPOS REFMX
REFMC1  = HERE
        LD   RC
        SUBN 1
        IFNEG REFMX
        SUBN 26
        IFNEG REFMW
REFMX   = HERE                  ; no
        SETD N0,E_REF
REFMX1  = HERE
        LDD  N0
        BYTE
        IFZ  REFM2B
        NAT  ADDB
        INCD N0
        GO   REFMX1
REFMW   = HERE                  ; write it: as it is in NB
        DO   NAMREF
        SETD N0,ROWBUF*256+NB
REFMW1  = HERE
        LDD  N0
        BYTE
        NAT  ADDB
        INCR N0
        FROM NBP
        IFNZ REFMW1
REFM2B  = HERE
        FAR  REFM2
; ---- NB = the reference in RC and RR
NAMREF  = HERE
        SET  NBP,NB
        LD   RCD
        IFZ  NAMRE1
        LDN  '$'
        NAT  OUTC
NAMRE1  = HERE
        LD   RC
        ADDN 64
        NAT  OUTC
        LD   RRD
        IFZ  NAMRE2
        LDN  '$'
        NAT  OUTC
NAMRE2  = HERE
        MOVD N0,RRL
        IFZ  NAMRE3
        SET  N2,0
        NATAT OUTA,OUTN
NAMRE3  = HERE
        OK
