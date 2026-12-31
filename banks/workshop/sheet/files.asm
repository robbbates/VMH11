; ============================================================
;  Files, in the short instructions of ops.asm. What is done for every byte of a file is in card.asm.
;
;  The card's layout is in docs/sd-card.md. An entry of the directory has a name and a length, and file n lies in a place of its own, 128K for each
; ============================================================
; ---- power is on: read FUNCTION.TXT, and show what is on the card
PSTART  = HERE
        SET  SP,$F0
        DO   CLS
        NAT  RECOVER
        IFNZ PKEPT
        DO   NEWSHEET
        SETD T,HDR*256          ; our mark, for RECOVER
        LDN  'S'
        PUTB T
        INCR T
        LDN  'H'
        PUTB T
        INCR T
        LDN  'T'
        PUTB T
        INCR T
        LDN  '1'
        PUTB T
        SET  LOADING,2          ; (if there is no card, PBAD does what is needed)
        DO   FUNLOAD
        SET  LOADING,0
        DO   LIST
        FAR  PMAIN
PKEPT   = HERE                  ; ---- there is a sheet that was not saved: it goes on with that
        DO   NEWVIEW
        LDN  1
        STD  RWL
PKEPT1  = HERE
        NAT  FITROW
        INCD RWL
        LDNN MOST+1
        FROMD RWL
        IFNEG PKEPT1
        NAT  CHANGE
        SET  LOADING,0
        DO   FUNLOAD
        SAYS M_KEPT
        FAR  PMAIN
; ---- The card's routines found something wrong, and MSG says what. The sheet stays as it is, and not saved if it was not. Only if a new one was
;      half read is there none
PBAD    = HERE
        LD   LOADING
        IFNOT 1,PBAD1
        MOVD SAVP,MSGL
        DO   NEWSHEET
        MOVD MSGL,SAVP
PBAD1   = HERE
        LDN  0
        ST   LISTM
        ST   LOADING
        FAR  PMAIN
; ---- a file does not fit. Nothing is cut off: there is no sheet then
PBIG    = HERE
        SAYS M_BIG
        GO   PBAD

; ---- an empty sheet with no name
NEWSHEET = HERE
        SET  CNT,TENTHS-8
        LDN  >ROWS
        NAT  FILL
        SETD HTL,HEAP
        SETD T,HDR*256+NAME
        LDN  0
        PUTB T
        DO   NEWVIEW
UNMOD   = HERE                  ; ---- the sheet is as it is on the card
        SETD T,HDR*256+MODF
        LDN  0
        PUTB T
        OK
; ---- All that belongs to a sheet but its rows and its name
NEWVIEW = HERE
        SET  CNT,TENTHS-18      ; OLD, CLIP and the log
        LDN  >OLD
        NAT  FILL
        NAT  TOPSET
        LDN  1
        STD  CURL
        ST   CURC
        STD  TOPL
        ST   LEFTC
        LDN  0
        STD  LASTGC             ; (and CANUNDO)
        STD  LHEAD              ; (and LCNT)
        ST   RCNT
        STD  MARKL
        ST   CPC1
        STD  FROZEN             ; (and TABC)
        ST   LISTM
        SETD T,ONLYN
        LDN  0
        PUTB T
        SETD T,ROWBUF*256+WID+26        ; all columns nine wide
NEWSH1  = HERE
        LDN  9
        PUTB T
        DECR T
        IFNOT WID,NEWSH1
        NAT  CHANGE
        OK

; ---- May the sheet that is here go? If it is not saved, ask. If the answer is no this does not come back
SURE    = HERE
        LDNN HDR*256+MODF
        BYTE
        IFZ  SURE1
        LDNN A_DROP
        DO   ASKYN
SURE1   = HERE
        OK
KNEW    = HERE
        DO   SURE
        FAR  NEWSHEET
; ---- Ctrl-O: the list of files. The old sheet is still there, until another is chosen
KOPEN   = HERE
        DO   SURE
LIST    = HERE
        SAYS A_READ
        DO   STATUS
        NAT  SDMNT
        LDN  0
        ST   NF                 ; INDEX = the entries that are CSV files, from 1 on
        ST   LK
        ST   LTOP
LIST1   = HERE
        LD   DOFF
        HI   >SDBUF
        STD  QL
LIST2   = HERE                  ; the ending of its name. (.CS is enough)
        LDD  QL
        BYTE
        IFZ  LIST4
        IFIS '.',LIST3
        INCR QL
        GO   LIST2
LIST3   = HERE
        LDD  QL
        ADDN 1
        BYTE
        NAT  UPPER
        IFNOT 'C',LIST4
        LDD  QL
        ADDN 2
        BYTE
        NAT  UPPER
        IFNOT 'S',LIST4
        INCR NF
        HI   INDEX
        STD  T
        LD   SLOT
        PUTB T
        SET  LK,1               ; the first file is chosen, or "new sheet" if there is none
LIST4   = HERE
        NAT  SDNXT
        IFNZ LIST1
        SET  LSEC,$FF           ; (SDNXT has read on past the last sector of the directory)
        SET  LISTM,1
        LDN  0
        ST   DRAWN
        ST   MSGH
LIST5   = HERE
        DO   WAITK
        LDN  T_L
        DO   KEYDO
        LD   LISTM
        IFNZ LIST5
        OK
LBACK   = HERE
        SET  LISTM,0
        OK
LUP     = HERE
        LDN  1
        GO   LUP1
LPGUP   = HERE
        LDN  20
LUP1    = HERE
        FROM LK
        IFPOS LTO
        LDN  0
LTO     = HERE
        ST   LK
LNONE   = HERE
        OK
LDOWN   = HERE
        LDN  1
        GO   LDOWN1
LPGDN   = HERE
        LDN  20
LDOWN1  = HERE
        PLUS LK
        STD  T
        FROM NF
        IFNEG LDOWN2
        LD   T
        GO   LTO
LDOWN2  = HERE
        LD   NF
        GO   LTO
; ---- DOFF = where in SDBUF the entry W of the directory is. Its sector is read, if it is not there
ENTRY   = HERE
        ST   T+1                ; Entry n is in sector n / 16, at 16 times what is left. So 256 times n, and that halved four times: then
        SET  T,0                ;   the high half is the sector, and the low half where in it
        LDD  T
        HALVE
        HALVE
        HALVE
        HALVE
        STD  DOFF               ; (and DSEC)
        LD   DSEC
        FROM LSEC
        IFZ  ENTRY1
        MOV  LSEC,DSEC
        NATAT SDDIO,SDDRD
ENTRY1  = HERE
        OK

; ============================================================
;  Opening
; ============================================================
LOPEN   = HERE
        SET  LISTM,0
        LD   LK
        IFNZ LOPEN1
        FAR  NEWSHEET
LOPEN1  = HERE
        SAYS A_READ
        DO   STATUS
        LD   LK
        HI   INDEX
        BYTE
        ST   FREE
        DO   ENTRY
        SET  LOADING,1          ; from here on the old sheet is gone
        DO   NEWSHEET
        LD   DOFF               ; its name
        HI   >SDBUF
        STD  QL
        SETD T,HDR*256+NAME
        DO   COPY13
        DO   READF
        LD   BIG2
        IFZ  LOPEN2
        FAR  PBIG
LOPEN2  = HERE
        NAT  LOADF
        LDN  0
        ST   LOADING
        ST   MSGH
        OK
; ---- a name: 13 bytes go from Q to where T says
COPY13  = HERE
        SET  I,13
COPY1A  = HERE
        LDD  QL
        BYTE
        PUTB T
        INCD QL
        INCR T
        DECR I
        IFNZ COPY1A
        OK
; ---- the file in entry FREE, whose entry is at DOFF, is going to be read: BIG and LEFT = how long it is
READF   = HERE
        MOV  C3,FREE
        SET  C4,0
        LD   DOFF
        ADDN 13
        HI   >SDBUF
        STD  QL
        BYTE
        ST   BIG0
        ST   LEFTL
        INCR QL
        LDD  QL
        BYTE
        ST   BIG1
        ST   LEFTL+1
        INCR QL
        LDD  QL
        BYTE
        ST   BIG2
        SETD BPL,SDBUF+512      ; (nothing is in SDBUF yet)
        OK

; ============================================================
;  Saving
; ============================================================
; The file is written to a free place, and gets its name when all of it is there. Only then does the older one of that name go. So if the card is pulled
; out, the old file is there or the new one, and whole
KSAVEA  = HERE
        LDNN A_NAME
        DO   PROMPT
        IFNZ KSAVE1
        OK
KSAVE1  = HERE
        SET  NAMED,1
        SETD T,SDNAME           ; up to eight letters of it, and .CSV
        SETD QL,FLD*256
KSAVE2  = HERE
        LDD  QL
        BYTE
        IFZ  KSAVE3
        IFIS '.',KSAVE3
        PUTB T
        INCR QL
        INCR T
        IFNOT 8,KSAVE2
KSAVE3  = HERE
        SETD QL,M_CSV
        SET  I,5
        DO   COPY1A
        GO   KSAVE4
KSAVE   = HERE
        LDNN HDR*256+NAME
        STD  QL
        BYTE
        IFZ  KSAVEA
        SET  NAMED,0
        SETD T,SDNAME
        DO   COPY13
KSAVE4  = HERE
        SAYS A_SAVING
        DO   STATUS
        SETD T,SDNAME+12        ; (a name always ends, and an empty one stands behind it)
        LDN  0
        PUTB T
        ST   NOLD
        ST   SDNB
        NAT  SDMNT
        NAT  SDFND
        IFNZ KSAVE5
        MOV  NOLD,SLOT
        LD   NAMED
        IFZ  KSAVE5
        LDNN A_OVER             ; the name was typed just now, and there is a file that has it
        DO   ASKYN
KSAVE5  = HERE
        NATAT SDMNT,SDDIR       ; an entry that is free
        SET  SDNB,12
        NAT  SDFND
        IFZ  KSAVE6
        SAYS M_CFULL
        OK
KSAVE6  = HERE
        SAYS A_SAVING
        MOV  FREE,SLOT
        ST   C3
        LDN  0
        ST   C4
        STD  BIG0
        ST   BIG2
        SETD BPL,SDBUF
        NAT  LASTRW
        LDD  LASTL
        IFZ  KSAVE8
        LDN  1
        STD  RWL
KSAVE7  = HERE
        NAT  SAVEROW
        INCD RWL
        LDD  RWL
        FROMD LASTL
        IFPOS KSAVE7
KSAVE8  = HERE
        NATAT OUTB,OUTB2        ; what is in SDBUF still
        SET  LSEC,$FF           ; it is all there: now the entry
        LD   FREE
        DO   ENTRY
        LD   DOFF
        HI   >SDBUF
        STD  T
        SETD QL,SDNAME
        DO   COPY13
        LD   BIG0
        PUTB T
        INCR T
        LD   BIG1
        PUTB T
        INCR T
        LD   BIG2
        PUTB T
        SETD QL,SDNAME          ; so that is the sheet's name
        SETD T,HDR*256+NAME
        DO   COPY13
        LDN  7
        NAT  SDDIO
        LD   NOLD               ; and the older one goes
        IFZ  KSAVE9
        DO   ENTRY
        LD   DOFF
        HI   >SDBUF
        STD  T
        LDN  0
        PUTB T
        LD   DOFF               ; and its length's third byte: B8Script and BASIC do not store that one when
        ADDN 15                 ;   they save a file here, so it has to be 0
        ST   T
        LDN  0
        PUTB T
        LDN  7
        NAT  SDDIO
KSAVE9  = HERE
        SAYS M_SAVED
        FAR  UNMOD

; ============================================================
;  FUNCTION.TXT
; ============================================================
; ---- Read it in behind the ROM's own formulas. A line of it is a line there: its length, its letters, and a 0
FUNLOAD = HERE
        SETD QL,M_FUN
        SETD T,SDNAME
        DO   COPY13
        SETD EL,FUSER
        LDN  0
        PUTB EL
        ST   SDNB
        NAT  SDMNT
        NAT  SDFND
        IFNZ FUNL9
        MOV  FREE,SLOT
        DO   READF
FUNL1   = HERE                  ; a line starts at B1. Its length goes there when it is known
        MOVD B1L,EL
        LDN  0
        ST   I
        ST   QUOTED
FUNL2   = HERE
        NAT  BYTE1
        IFZ  FUNL3
        LD   CH
        SUBN 32
        IFNEG FUNL3
        LD   CH                 ; outside of quotes a blank is not kept, and no remark. (So there is room for more functions)
        IFNOT '"',FUNL2B
        INCR QUOTED
FUNL2B  = HERE
        LD   QUOTED
        ANDN 1
        IFNZ FUNL2C
        LD   CH
        IFIS ' ',FUNL2
        IFIS ';',FUNL2A
FUNL2C  = HERE
        LD   I
        IFIS 250,FUNL2          ; (a line of more than 250 letters loses the rest)
        INCD EL
        LD   CH
        PUTB EL
        INCR I
        GO   FUNL2
FUNL2A  = HERE                  ; past the remark
        NAT  BYTE1
        IFZ  FUNL3
        LD   CH
        SUBN 32
        IFPOS FUNL2A
FUNL3   = HERE
        LD   I
        IFZ  FUNL4              ; (an empty line)
        INCD EL
        LDN  0
        PUTB EL
        INCD EL
        LD   I
        ADDN 2
        PUTB B1L
FUNL4   = HERE
        LD   EH                 ; there is room up to SCR
        IFIS >SCR-256,FUNL5
        LDD  LEFTL
        IFNZ FUNL1
FUNL5   = HERE
        LDN  0
        PUTB EL
FUNL9   = HERE
        OK
