; ============================================================
;  The keys, and what each one does. All of this is written in the short instructions of ops.asm
; ============================================================
PMAIN   = HERE                  ; ---- wait for a key, and do what it says, again and again
        SET  SP,$F0
        LDN  0
        ST   EMODE
        ST   EDITM
        ST   DRAWN
        DO   WAITK
        LDN  T_K
        DO   KEYDO
        FAR  PMAIN
; ---- W = a table of keys, in page TABS: see names.asm. Go to the program that it has for the key in CH. (OK there comes back to where KEYDO was called from)
KEYDO   = HERE
        ST   XI
        NAT  FINDK
        LD   XI
        HI   TABS
        BYTE
        ST   T
        INCR XI
        HI   TABS
        BYTE
        ST   T+1
        LDD  T
        LEAP
; ---- any other key: a letter begins a new content for the cell
KOTHER  = HERE
        DO   LETTER
        IFNZ KOTHE1
        OK
KOTHE1  = HERE
        LDN  0
        ST   FLDN
        ST   FPOS
        SET  EMODE,1
        DO   EDLIN1
        GO   KTYPED
; ---- W = 0: the key in CH is no letter that can be typed
LETTER  = HERE
        LD   CH
        SUBN 32
        IFNEG LETTE1
        SUBN 95
        IFPOS LETTE1
KEYYES  = HERE
        LDN  1
        OK
LETTE1  = HERE
        LDN  0
        OK
; ---- Enter: change what is there. The arrows move in it then
KENTER  = HERE
        DO   CURRAW
        LD   SLN                ; FLD = the SLN letters at Q
        ST   FLDN
        ST   FPOS
        ST   I
        SETD T,FLD*256
KENTE1  = HERE
        LD   I
        IFZ  KENTE2
        LDD  QL
        BYTE
        PUTB T
        INCD QL
        INCR T
        DECR I
        GO   KENTE1
KENTE2  = HERE
        LDN  1
        ST   EMODE
        ST   EDITM
        DO   EDLINE
; ---- It is typed, and CH is the key that ended it. That key does its own work then, but Enter goes down, or to where a row of Tabs began
KTYPED  = HERE
        LD   CH
        IFIS 27,KTYPE9
        ST   KN
        NAT  TYPEIN
        NAT  SNAP
        MOVD RWL,CURL
        MOV  CC,CURC
        NAT  OPENR              ; the row once more, with what was typed in this column
        SET  CLO,1
        LD   CC
        SUBN 1
        ST   CHI
        DO   KEEPC
        NAT  EMIT
        LD   CC
        ADDN 1
        ST   CLO
        SET  CHI,26
        DO   KEEPC
        NAT  CLOSER
        NAT  FITROW
        LDN  0
        ST   EMODE
        ST   EDITM
        LD   KN
        ST   CH
        IFIS 13,KTYPE1
        LDN  T_K
        DO   KEYDO
        OK
KTYPE1  = HERE
        LD   TABC
        IFZ  KTYPE2
        ST   CURC
KTYPE2  = HERE
        FAR  KDOWN
KTYPE9  = HERE
        OK

; ============================================================
;  Typing a line
; ============================================================
; ---- Letters go into FLD until a key comes that does not belong to it: CH. (EDLIN1: the first key is there)
EDLINE  = HERE
        DO   WAITK
EDLIN1  = HERE
        LDN  T_E
        DO   KEYDO              ; (W = 0: it was no such key)
        IFNZ EDLINE
        OK
EDCHAR  = HERE
        DO   LETTER
        IFNZ EDCHA0
        OK
EDCHA0  = HERE
        LD   FLDN
        IFIS FMAX,EDYES         ; (it is full)
        ST   I
EDCHA1  = HERE                  ; all from the cursor on moves up by one
        LD   I
        HI   FLD
        STD  T
        BYTE
        ST   T2
        INCR T
        LD   T2
        PUTB T
        LD   I
        FROM FPOS
        IFZ  EDCHA2
        DECR I
        GO   EDCHA1
EDCHA2  = HERE
        LD   FPOS
        HI   FLD
        STD  T
        LD   CH
        PUTB T
        INCR FLDN
EDON    = HERE
        INCR FPOS
EDYES   = HERE
        LDN  1
        OK
EDBACK  = HERE
        LD   FPOS
        IFZ  EDYES
        DECR FPOS
EDDEL   = HERE                  ; and here down
        MOV  I,FPOS
        FROM FLDN
        IFZ  EDYES
EDDEL1  = HERE
        LD   I
        HI   FLD
        STD  T
        ADDN 1
        BYTE
        PUTB T
        INCR I
        FROM FLDN
        IFNZ EDDEL1
        DECR FLDN
        GO   EDYES
EDLEFT  = HERE                  ; the arrows, if what was there is changed. If it is new they end it
        LD   EDITM
        IFZ  EDNO
        LD   FPOS
        IFZ  EDYES
        DECR FPOS
        GO   EDYES
EDRGHT  = HERE
        LD   EDITM
        IFZ  EDNO
        LD   FPOS
        FROM FLDN
        IFZ  EDYES
        GO   EDON
EDHOME  = HERE
        LD   EDITM
        IFZ  EDNO
        SET  FPOS,0
        GO   EDYES
EDLAST  = HERE
        LD   EDITM
        IFZ  EDNO
        MOV  FPOS,FLDN
        GO   EDYES
EDNO    = HERE
        LDN  0
        OK
; ---- The question at W is put in the top row. FLD = the answer, in capitals, and a 0. W = 0: nothing was typed. After Esc this does not come back
PROMPT  = HERE
        STD  ASKL
        LDN  0
        ST   FLDN
        ST   FPOS
        LDN  2
        ST   EMODE
        ST   EDITM
PROMP1  = HERE
        DO   EDLINE
        LD   CH
        IFIS 27,TOMAIN
        IFNOT 13,PROMP1
        SET  EMODE,0
        LD   FLDN
        HI   FLD
        STD  T
        LDN  0
        PUTB T
        ST   T
PROMP2  = HERE
        LDD  T
        BYTE
        IFZ  PROMP3
        NAT  UPPER
        PUTB T
        INCR T
        GO   PROMP2
PROMP3  = HERE
        LD   FLDN
        OK
; ---- the bottom line asks what W says. After any key but Y this does not come back
ASKYN   = HERE
        STD  MSGL
        DO   WAITK
        LD   CH
        NAT  UPPER
        IFNOT 'Y',TOMAIN
        OK
TOMAIN  = HERE
        FAR  PMAIN
; ---- Wait for a key, and draw what is not right until one comes. CH = the key.
;
;      The arrows, and Home, End and the like, come as a row of bytes: ESC, then [ or O, then more. Here they get the last of them as their code, or
;      the digit before a ~, and with bit 7 on. The key Esc comes as ESC alone. What tells them apart is time. The bytes of a row follow each other in
;      87 millionths of a second, or, over USB, in some thousandths. Nobody types that fast. So after ESC this waits 50 thousandths for another
;      byte. None: it was the key
WAITK   = HERE
        SET  HALFWAY,0          ; (what the last key did is done: see recover.asm)
        NAT  KEYQ
        IFNZ WAITK1
        LD   DRAWN
        IFNZ WAITK
        DO   DRAW
        GO   WAITK
WAITK1  = HERE
        NAT  TAKE
        IFIS 10,WAITK           ; (some terminals send that behind Enter's own 13)
        IFNOT 27,WAITK9
        NAT  SOON
        IFZ  WAITK9
        NAT  TAKE
        IFIS '[',WAITK2
        IFIS 'O',WAITK2
        DECR ROUT               ; it was Esc, and now another key: that one waits
        SET  CH,27
        GO   WAITK9
WAITK2  = HERE
        SET  KN,0
WAITK3  = HERE
        NAT  SOON
        IFZ  WAITK
        NAT  TAKE
        SUBN 64
        IFPOS WAITK5
        LD   KN
        IFZ  WAITK4
        SET  CH,1               ; (two digits: none that we know)
WAITK4  = HERE
        MOV  KN,CH
        GO   WAITK3
WAITK5  = HERE
        LD   CH
        IFNOT '~',WAITK6
        LD   KN
WAITK6  = HERE
        ADDN $80
        ST   CH
WAITK9  = HERE
        LDN  0
        ST   DRAWN
        ST   MSGH               ; what was said has been read
        OK

; ============================================================
;  Moving
; ============================================================
KPGUP   = HERE
        LDN  20
        GO   KUP1
KUP     = HERE
        LDN  1
KUP1    = HERE
        ST   KCNT
        LDN  1
        GO   KVERT
KPGDN   = HERE
        LDN  20
        GO   KDOWN1
KDOWN   = HERE
        LDN  1
KDOWN1  = HERE
        ST   KCNT
        LDN  0
KVERT   = HERE
        ST   DV
        LDNN ONLYN              ; which rows are shown may hang on what a formula gives
        BYTE
        IFZ  KVERT0
        DO   READY
KVERT0  = HERE
        MOVD RWL,CURL
KVERT1  = HERE
        DO   STEPV
        IFZ  KHERE              ; (no more)
        MOVD CURL,RWL
        DECR KCNT
        IFNZ KVERT1
KHERE   = HERE                  ; any move but Tab forgets where a row of Tabs began
        SET  TABC,0
        OK
KTOP    = HERE
        LDN  1
KGO     = HERE                  ; the cursor goes to row W
        STD  CURL
        GO   KHERE
KBOTT   = HERE
        NAT  LASTRW
        LDD  LASTL
        IFZ  KTOP
        GO   KGO
KLEFT   = HERE
        LD   CURC
        SUBN 1
        IFZ  KHERE
KCOL    = HERE
        ST   CURC
        GO   KHERE
KRIGHT  = HERE
        LD   CURC
        IFIS 26,KHERE
        ADDN 1
        GO   KCOL
KEND    = HERE                  ; the last cell of the row that holds something
        SET  CC,1
        MOVD RWL,CURL
        NAT  ROWP
        IFZ  KEND2
KEND1   = HERE
        LDD  PL
        BYTE
        ANDN 31
        IFZ  KEND2
        ST   CC
        NAT  NEXTC
        GO   KEND1
KEND2   = HERE
        LD   CC
        GO   KCOL
KHOME   = HERE
        LDN  1
        GO   KCOL
KTAB    = HERE
        LD   TABC
        IFNZ KTAB1
        MOV  TABC,CURC
KTAB1   = HERE
        LD   CURC
        IFIS 26,KTAB2
        INCR CURC
KTAB2   = HERE
        OK
KGOTO   = HERE
        LDNN A_GOTO
        DO   PROMPT
        SETD EL,FLD*256
        NAT  PREF
        IFZ  KNOTF
        LDD  RRL
        IFZ  KNOTF
        MOV  CURC,RC
        LDD  RRL
        DO   KGO
        OK
KNOTF   = HERE
        SAYS M_NOTF
        OK
KHEAD   = HERE                  ; row 1 stays in sight, or does not any more
        LD   FROZEN
        SUBN 1
        ANDN 1
        ST   FROZEN
        OK

; ============================================================
;  The block
; ============================================================
KMARK   = HERE
        MOVD MARKL,CURL
        MOV  MARKC,CURC
        SAYS M_MARK
        OK
; ---- B1 and B2 = its corners, the upper left one and the lower right one. With no mark both are the cursor's cell
BLOCK   = HERE
        MOVD B1L,CURL
        STD  B2L
        LD   CURC
        ST   B1C
        ST   B2C
        LDD  MARKL
        IFZ  BLOCK4
        FROMD CURL
        IFNEG BLOCK1
        MOVD B1L,MARKL
        GO   BLOCK2
BLOCK1  = HERE
        MOVD B2L,MARKL
BLOCK2  = HERE
        LD   MARKC
        FROM CURC
        IFNEG BLOCK3
        MOV  B1C,MARKC
        OK
BLOCK3  = HERE
        MOV  B2C,MARKC
BLOCK4  = HERE
        OK
; ---- RW = the next row of the block. W is below 0: there is none
BNEXT   = HERE
        INCD RWL
        LDD  RWL
        FROMD B2L
        OK
; ---- the parts of row RW to the left and to the right of the block's columns stay as they are
KEEPL   = HERE
        NAT  OPENR
        SET  CLO,1
        LD   B1C
        SUBN 1
        ST   CHI
        DO   KEEPC
        OK
KEEPR   = HERE
        LD   B2C
        ADDN 1
        ST   CLO
        SET  CHI,26
        DO   KEEPC
        NAT  CLOSER
        OK
; ---- Copy it, or cut it. CLIP gets the whole table ROWS, and no cell is copied: see the top of sheet.asm
KCUT    = HERE
        LDN  1
        GO   KCOPY1
KCOPY   = HERE
        LDN  0
KCOPY1  = HERE
        ST   CPCUT
        LDN  >CLIP              ; (T2 = the page of CLIP, T3 = the page of ROWS)
        HI   >ROWS
        STD  T2
        NAT  COPYT
        DO   BLOCK
        MOVD CP1L,B1L
        MOVD CP2L,B2L
        MOV  CPC1,B1C
        MOV  CPC2,B2C
        LD   CPCUT
        IFZ  KUNMRK
; ---- clear it
KCLEAR  = HERE
        DO   BLOCK
        NAT  SNAP
        MOVD RWL,B1L
KCLEA1  = HERE
        NAT  ROWP
        IFZ  KCLEA2
        DO   KEEPL
        DO   KEEPR
KCLEA2  = HERE
        DO   BNEXT
        IFPOS KCLEA1
KUNMRK  = HERE
        LDN  0
        STD  MARKL
        OK
; ---- Put it in, with its upper left corner at the cursor. If a block is marked that is larger, all of that is filled, with as many copies as it takes
KPASTE  = HERE
        LD   CPC1
        IFNZ KPAST1
        SAYS M_NOCLIP
        OK
KPAST1  = HERE
        DO   BLOCK
        LDD  CP1L               ; T = the last row, if it is put in once
        FROMD CP2L
        PLUSD B1L
        STD  T
        FROMD B2L
        IFPOS KPAST2
        MOVD B2L,T
KPAST2  = HERE
        LDNN MOST               ; (below the last row there is none)
        FROMD B2L
        IFNEG KPAST3
        SETD B2L,MOST
KPAST3  = HERE
        LD   CPC1               ; the same with columns
        FROM CPC2
        PLUS B1C
        ST   T
        FROM B2C
        IFPOS KPAST4
        MOV  B2C,T
KPAST4  = HERE
        LD   B2C
        SUBN 27
        IFNEG KPAST5
        SET  B2C,26
KPAST5  = HERE
        NAT  SNAP
        MOVD RWL,B1L
KPAST6  = HERE
        MOVD SRCL,CP1L
KPAST7  = HERE                  ; ---- a row
        DO   KEEPL
        LD   B1C
KPAST8  = HERE                  ; from this column on, a copy of the row
        ST   PCOL
        FROM B2C                ; up to CPC2, but not past the block
        PLUS CPC1
        ST   CHI
        FROM CPC2
        IFPOS KPAST9
        MOV  CHI,CPC2
KPAST9  = HERE
        MOV  CLO,CPC1
        FROM PCOL
        ST   DCOL
        LD   CPCUT              ; what was cut looks at the same cells as before
        IFZ  KPASTA
        LDN  3
KPASTA  = HERE
        ST   RFM
        LDD  SRCL
        FROMD RWL
        STD  DRL
        MOVD SAVP,RWL           ; its row in CLIP
        MOVD RWL,SRCL
        SET  QH,>CLIP
        NATAT ROWP,ROWPT
        MOVD RWL,SAVP
        DO   CELLS
        LD   CPC1
        FROM CPC2
        PLUS PCOL
        ADDN 1
        ST   PCOL
        FROM B2C
        IFNEG KPASTB
        LD   PCOL
        GO   KPAST8
KPASTB  = HERE
        DO   KEEPR
        NAT  FITROW
        DO   BNEXT
        IFPOS KPASTC
        DO   KUNMRK
        OK
KPASTC  = HERE
        LDD  SRCL               ; the next row, or the first one again
        FROMD CP2L
        IFZ  KPAST6
        INCD SRCL
        GO   KPAST7
KUNDO   = HERE
        NAT  UNDO
        IFNZ KUNDO1
        SAYS M_NOUNDO
KUNDO1  = HERE
        OK
KREDO   = HERE
        NAT  REDO
        IFNZ KUNDO1
        SAYS M_NOREDO
        OK

; ============================================================
;  Rows and columns in and out
; ============================================================
; ---- IOF = 1: a row. 2: a column. DR = 1: put it in. -1: take it out
KROWIN  = HERE
        LDN  1
        GO   KIN
KCOLIN  = HERE
        LDN  2
KIN     = HERE
        ST   IOF
        LDN  1
        GO   KINOUT
KROWOU  = HERE
        LDN  1
        GO   KOUT
KCOLOU  = HERE
        LDN  2
KOUT    = HERE
        ST   IOF
        LDNN $FFFF
KINOUT  = HERE
        STD  DRL
        NAT  SNAP
        LDN  0
        STD  MARKL
        ST   ATH
        LD   IOF
        IFIS 2,KCOLUM
; a row: the entries of ROWS move. Each gets what stands DR before it, from the end up to here if a row is put in, and from here to the end if one is taken out
        MOVD RWL,CURL
        STD  ATL
        SETD B1L,MOST           ; (B1: where that ends)
        LDD  DRL
        IFNEG KINO1
        MOVD B1L,CURL
        SETD RWL,MOST
        NAT  ROWP
        IFNZ KROOM              ; (row 999 is not empty)
KINO1   = HERE
        LDD  RWL
        FROMD B1L
        IFZ  KINO2
        LDD  DRL
        FROMD RWL
        STD  RWL
        STD  SRCL
        NAT  ROWP
        MOVD NEWL,PL
        LDD  SRCL
        PLUSD DRL
        STD  RWL
        NAT  STOREP
        MOVD RWL,SRCL
        GO   KINO1
KINO2   = HERE                  ; and the last one is empty
        LDN  0
        STD  NEWL
        NAT  STOREP
        GO   KINO3
KROOM1  = HERE
        NAT  RESTOR
KROOM   = HERE
        SAYS M_ROOM
        OK
; a column: the widths move
KCOLUM  = HERE
        MOV  ATL,CURC
        LDD  DRL
        IFNEG KCOLU2
        SETD T,ROWBUF*256+WID+26
KCOLU1  = HERE
        LD   T
        SUBN WID
        FROM CURC
        IFZ  KINO3
        LDD  T
        SUBN 1
        BYTE
        PUTB T
        DECR T
        GO   KCOLU1
KCOLU2  = HERE
        LD   CURC
        ADDN WID
        HI   ROWBUF
        STD  T
KCOLU3  = HERE
        LD   T
        IFIS WID+26,KCOLU4
        LDD  T
        ADDN 1
        BYTE
        PUTB T
        INCR T
        GO   KCOLU3
KCOLU4  = HERE                  ; and Z is a new one
        LDN  9
        PUTB T
; now all rows, for their formulas, and for their cells if it is a column
KINO3   = HERE
        SETD B2L,MOST
        LDN  1
        STD  RWL
KINO4   = HERE
        MOV  RFM,IOF
        DO   MOVER
        IFZ  KROOM1
        DO   BNEXT
        IFPOS KINO4
        OK
; ---- Row RW is written anew, for its formulas look elsewhere now, as RFM says, or (RFM 2) its cells from column AT on move. W = 0: one would fall off the sheet
MOVER   = HERE
        NAT  ROWP
        IFZ  MOVER8
        LD   RFM
        IFIS 2,MOVER4
MOVER1  = HERE                  ; is there a formula?
        LDD  PL
        BYTE
        IFZ  MOVER8
        ANDN FORM
        IFNZ MOVER2
        NAT  NEXTC
        GO   MOVER1
MOVER2  = HERE
        NAT  OPENR
        LDN  0
        ST   DCOL
        SET  CLO,1
        SET  CHI,26
        NAT  ROWP
        DO   CELLS
        GO   MOVER7
MOVER4  = HERE
        LDD  DRL
        IFNEG MOVER5
        SET  CC,26
        NAT  FINDC
        IFNZ MOVER9
MOVER5  = HERE
        NAT  OPENR
        LDN  0
        ST   DCOL
        SET  CLO,1
        LD   ATL
        SUBN 1
        ST   CHI
        NAT  ROWP
        DO   CELLS
        MOV  CLO,ATL
        LDD  DRL                ; ($FF is -1 for a column too)
        ST   DCOL
        IFPOS MOVER6
        INCR CLO                ; (column AT itself is left out)
MOVER6  = HERE
        SET  CHI,26
        DO   CELLS
MOVER7  = HERE
        NAT  CLOSER
MOVER8  = HERE
        LDN  1
        OK
MOVER9  = HERE
        LDN  0
        OK

; ============================================================
;  Sorting
; ============================================================
; Each row in turn, from the second one on, goes to its place among those above it, which are sorted already. That place is found by halves: is it above or
; below the middle one? So 999 rows take ten questions each. A row that is the same as another stays below it.
; While this is on, ROWS holds not the rows' places but their numbers, and OLD has the places.
KSORTZ  = HERE
        LDN  4
        GO   KSORT1
KSORT   = HERE
        LDN  1
KSORT1  = HERE                  ; what COMPV says if a row goes before the other: 1, less, or 4 to sort from Z to A
        ST   DV
        DO   READY
        DO   BLOCK
        LDD  MARKL
        IFNZ KSORT3
        MOVD B2L,LASTL          ; no block: all rows, but not the heading
        LDN  1
        PLUS FROZEN
        STD  B1L
KSORT3  = HERE
        NAT  SNAP
        SET  CANUNDO,2
        MOVD SKL,B1L
KSORT4  = HERE                  ; ---- row SK: between LO and HI is its place
        MOVD HIL,SKL
        MOVD RWL,SKL
        DO   SKEY
        IFZ  KSORT7             ; (nothing in it: it stays behind all others)
        LDN  S0
        NAT  SLV
        MOVD LOL,B1L
KSORT5  = HERE
        LDD  LOL                ; is there still a middle?
        FROMD HIL
        IFZ  KSORT8
        LDD  LOL
        PLUSD HIL
        HALVE
        STD  MIDL
        STD  RWL
        NAT  ROWP               ; the row that has come there
        MOVD RWL,PL
        DO   SKEY
        IFZ  KSORT6
        LDN  S0
        NAT  LDW
        NAT  COMPV
        FROM DV
        IFZ  KSORT6
        LDD  MIDL
        ADDN 1
        STD  LOL
        GO   KSORT5
KSORT6  = HERE
        MOVD HIL,MIDL
        GO   KSORT5
KSORT7  = HERE
        MOVD LOL,SKL
KSORT8  = HERE
        NAT  SHIFT              ; those from LO on go one further, and SK stands at LO
        INCD SKL
        LDD  SKL
        FROMD B2L
        IFPOS KSORT4
        MOVD RWL,B1L            ; and now places instead of numbers
KSORT9  = HERE
        NAT  ROWP
        LDD  PL                 ; formulas move with their row, as in a copy
        FROMD RWL
        STD  DRL
        MOVD SKL,RWL
        MOVD RWL,PL
        SET  QH,>OLD
        NATAT ROWP,ROWPT
        MOVD NEWL,PL
        MOVD RWL,SKL
        NAT  STOREP
        SET  RFM,0
        DO   MOVER
        DO   BNEXT
        IFPOS KSORT9
        SET  CANUNDO,1
        FAR  KUNMRK
; ---- work it all out, even if a key waits
READY   = HERE
        DO   RECAL
        IFNZ READY
        OK
; ---- V = what row RW of the old table has in the cursor's column. W = 0: nothing
SKEY    = HERE
        MOV  CC,CURC
        SET  QH,>OLD
        NATAT ROWP,ROWPT
        IFZ  SKEY9
        NAT  FINDC
        IFZ  SKEY9
        NAT  CELLV
        LDN  1
SKEY9   = HERE
        OK

; ============================================================
;  Looking for a word
; ============================================================
KFIND   = HERE
        LDNN A_FIND
        DO   PROMPT             ; (if nothing is typed: what was looked for last)
        IFZ  KFIND1
        LDN  0
        DO   TAKEN
KFIND1  = HERE
        DO   READY
        NAT  LASTRW
        SET  SEEN,0
        MOVD RWL,CURL
        LD   CURC
        ADDN 1
        ST   CC
KFIND2  = HERE                  ; from the cursor on, and then from the top
        NAT  ROWP
        IFZ  KFIND4
        NAT  FINDC
KFIND3  = HERE
        LDD  PL
        BYTE
        ANDN 31
        IFZ  KFIND4
        ST   CC
        LDN  0
        DO   CELLHAS
        IFNZ KFIND5
        NAT  NEXTC
        GO   KFIND3
KFIND4  = HERE
        SET  CC,1
        INCD RWL
        LDD  RWL
        FROMD LASTL
        IFPOS KFIND2
        LDN  1
        STD  RWL
        INCR SEEN
        IFIS 1,KFIND2
        FAR  KNOTF
KFIND5  = HERE
        MOV  CURC,CC
        LDD  RWL
        STD  CURL
        FAR  KHERE
; ---- only rows with a word in them are shown. Nothing typed: all of them again
KONLY   = HERE
        LDNN A_ONLY
        DO   PROMPT
        LDN  <ONLYN
        DO   TAKEN
        LDN  1
        STD  TOPL
        FAR  KTOP
; ---- what was typed goes to page NEEDLE at W: its length, and up to 31 letters
TAKEN   = HERE
        HI   >NEEDLE
        STD  QL
        LD   FLDN
        SUBN 32
        IFNEG TAKEN1
        SET  FLDN,31
TAKEN1  = HERE
        LD   FLDN
        ST   I
        PUTB QL
        SETD T,FLD*256
TAKEN2  = HERE
        LD   I
        IFZ  TAKEN3
        INCR QL
        LDD  T
        BYTE
        PUTB QL
        INCR T
        DECR I
        GO   TAKEN2
TAKEN3  = HERE
        OK
; ---- Is a text in what the cell at P shows? The text is in page NEEDLE at W. W = 0: no
CELLHAS = HERE
        ST   NDL
        MOVD SAVP,PL
        NAT  SHOW
        MOVD FB,QL
        MOV  FB+2,SLN
        LD   NDL
        HI   >NEEDLE
        BYTE
        ST   FA+2
        LD   NDL
        ADDN 1
        HI   >NEEDLE
        STD  FA
        SET  CRIT,$20
        SET  I,0
        NAT  INSIDE
        ST   T
        MOVD PL,SAVP
        LD   T
        OK
; ============================================================
;  The menus: what menus.asm wants done in short instructions
; ============================================================
KESC    = HERE                  ; Esc opens them
        CODEAT MENU
PMDRAW  = HERE                  ; what is below them. (The bottom line says what the keys do, there and then already)
        SAYS A_ESC
        DO   DRAW
        CODEAT MENUD
PMSEND  = HERE                  ; row ROW
        LD   ROW
        DO   OUT
        CODEAT MSENDX
PMASK   = HERE                  ; a key. DRAWN stays as it is, for only the light line may be another one now
        SAYS A_ESC
        DO   STATUS
        MOV  ROW,CROW
        MOV  COL,CCOL
        DO   GOTO
        MOV  MC,DRAWN
        DO   WAITK
        MOV  DRAWN,MC
        CODEAT MENUA
PMDO    = HERE                  ; do what the letter MKEY does behind /
        LDN  T_M
        GO   PMKEY1
PMKEY   = HERE                  ; do what the key MKEY does
        LDN  T_K
PMKEY1  = HERE
        ST   MC
        LDN  0
        ST   DRAWN
        ST   MSGH
        DO   DRAW               ; first the menu goes, for some of them take their time
        LDN  0
        ST   DRAWN
        MOV  CH,MKEY
        IFIS 27,PMKEY2
        LD   MC
        DO   KEYDO
        FAR  PMAIN
PMKEY2  = HERE                  ; Esc: only that, and nothing is marked any more
        DO   KUNMRK
        FAR  PMAIN
; ---- / : the bottom line shows the rarer commands
KMENU   = HERE
        SAYS A_MENU
        DO   WAITK
        LD   CH
        NAT  UPPER
        ST   CH
        LDN  T_M
        DO   KEYDO
        OK
KFUNS   = HERE
        DO   FUNLOAD
        SET  DIRTY,2
KNONE   = HERE
        OK
