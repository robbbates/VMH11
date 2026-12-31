; ============================================================
;  The rows of the sheet, and the heap that they lie in. sheet.asm says at its top how a cell and a row look
; ============================================================
; ---- P = the first cell of row RW. A = 0: the row is empty. Q = where in ROWS that is written, and one more
        LOOSE
ROWP:   STC QH,#>ROWS           ; (CALL ROWP/ROWPT: of the table that starts at page QH)
ROWPT:  LDA RWL                 ; its start and 2 times RW
        ADD A
        STA QL
        LDA RWH
        ADC A
        ADDS QH
        GET QL
        STA PL
        INC QL                  ; (never past the page's end, for the first of the two is at an even place. A is
        LMPA                    ;   QL now and MAR is at QH: just as after LDA QL+)
        STA PH
        RET ROWP
; ---- P goes on to the next cell of its row
        LOOSE
NEXTC:  INC PL
        JNZ NEXTC1
        INC PH
NEXTC1: GET PL                  ; how many bytes follow
        ADD #1
        ADDS PL
        JNC NEXTC2
        INC PH
NEXTC2: RET NEXTC
; ---- look for column CC in the row whose first cell P is at. A = 1: P is at that cell. A = 0: there is none, and P is at
;      the first one behind it, or at the 0 at the row's end
        LOOSE
FINDC1: CALL NEXTC
FINDC:  GET PL
        AND #31
        JZ  FINDC0
        SUB CC
        JC  FINDC1
        JZ  FINDC2
FINDC0: LDA #0
        JMP FINDC3
FINDC2: LDA #1
FINDC3: RET FINDC
; ---- the cell in row RW and column CC. A = 0: there is none, and P is of no use
        LOOSE
CELLAT: CALL ROWP
        JZ  CELLA1
        CALL FINDC
CELLA1: RET CELLAT
; ---- LAST = the last row that holds something, or 0
        LOOSE
LASTRW: STC RWL,#<MOST,#>MOST
LASTR1: CALL POLL
        CALL ROWP
        JNZ LASTR2
        LESS RWL,#1
        OR  RWL
        JNZ LASTR1
LASTR2: COPY LASTL,RWL
        RET LASTRW
; ---- the next row and the one before: RW
        LOOSE
RWUP:   INC RWL
        JNZ RWUP1
        INC RWH
RWUP1:  RET RWUP

; ============================================================
;  Writing a row
; ============================================================
; ---- The byte in A goes on top of the heap, and HT moves up by one.
;
;      To store A at an address, both halves of the address have to come out of RAM, for A is full. MAR's low half can come from a
;      register, HTL. For the high half there is page TOPPG: it holds HTH, 256 times. So LML HTL,#TOPPG puts MAR where its low half is right
;      already and the byte under it is the page. LMH M+ takes that, and MAR is HT. That is 10 steps a byte, and once in 256
;      bytes TOPPG has to be filled anew
        MACRO ADDA
        LML HTL,#TOPPG
        LMH M+
        STA M+
        ENDM
        LOOSE
ADDB:   ADDA
        INC HTL
        JNZ ADDB1
        CALL TOPNXT
ADDB1:  RET ADDB
; ---- HT has come to a new page
        LOOSE
TOPNXT: CALL POLL
        INC HTH
        XOR #>END+1
        JZ  FULL                ; (above END is no more room)
        CALL TOPSET
        RET TOPNXT
; ---- fill TOPPG
        MACRO EIGHT
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        ENDM
        LOOSE
TOPSET: LDM I
        STI #0
TOPSE1: LDA HTH
        LML I,#TOPPG
        EIGHT
        EIGHT
        LDA #16
        ADDS I
        JNZ TOPSE1
        RET TOPSET
; ---- There is no more room. What was begun is taken back, if the old table is still there
        LOOSE
FULL:   LDA NEWL                ; the row that was being written goes. (Its two bytes before NEW too)
        SUB #2
        STA HTL
        LDA NEWH
        SBB #0
        STA HTH
        CALL TOPSET
        LDA LOADING
        JNZ LBIG
        LDA CANUNDO
        JZ  FULL1
        CALL UNDO
FULL1:  STC DIRTY,#2
        SAY M_FULL
        JMP MAIN

; ---- Begin a row. Two bytes stand before its first cell: COMPACT wants them
        LOOSE
OPENR:  CALL POLL
        LDA HTH                 ; are there 3 pages left?
        SUB #>END-2
        JC  OPENR1
        LDA HTH                 ; no: push the rows together, but not if that was done less than a page ago
        SUB LASTGC
        SUB #1
        JC  OPENR1
        CALL COMPACT
OPENR1: COPY NEWL,HTL
        MORE NEWL,#2
        LDA #$FF
        CALL ADDB
        LDA #$FF
        CALL ADDB
        RET OPENR
; ---- End it: from here on it is row RW. If no cell went into it, the row is empty
        LOOSE
CLOSER: LDA #0
        CALL ADDB
        LDA NEWL                ; is there a first cell?
        LDM NEWH
        LMPA
        JNZ CLOSE1
        STC NEWL,#0,#0
CLOSE1: CALL STOREP
        RET CLOSER
; ---- ROWS says from now on that row RW is at NEW. (0: it is empty)
        LOOSE
STOREP: CALL ROWP               ; (Q = where in ROWS its place is written, and one more)
        PUT QL,NEWH
        DEC QL
        PUT QL,NEWL
        RET STOREP
; ---- copy the cell at P. CH = its first byte, as it shall be. P goes on to the next one
        LOOSE
COPYC:  LDA CH
        CALL ADDB
        INC PL
        JNZ COPYC1
        INC PH
COPYC1: GET PL
        STA CNT
        CALL ADDB
        LDA CNT
        JZ  COPYC5
COPYC2: INC PL                  ; 29 steps for a byte
        JZ  COPYC6
COPYC3: LDA PL+
        LMPA
        ADDA
        INC HTL
        JZ  COPYC7
COPYC4: DEC CNT
        JNZ COPYC2
COPYC5: INC PL
        JNZ COPYC8
        INC PH
COPYC8: RET COPYC
COPYC6: INC PH
        JMP COPYC3
COPYC7: CALL TOPNXT
        JMP COPYC4
; ---- Columns of row RW become wide enough for its texts, up to LIMIT. But a text that nothing follows needs no room: it goes on into the empty cells
        LOOSE
FITROW: CALL ROWP
        JZ  FITRO9
FITRO1: CALL POLL
        GET PL
        STA CH
        AND #31
        JZ  FITRO9
        ADD #WID
        STA T3
        CALL CELLLN
        STA CNT
        CALL NEXTC
        LDA CH
        AND #NUM+FORM
        JNZ FITRO1              ; (numbers are looked after when they are drawn)
        GET PL
        JZ  FITRO9
        LDA CNT
        SUB #LIMIT
        JC  FITRO2
        STC CNT,#LIMIT
FITRO2: LML T3,#ROWBUF
        LDA M+
        SUB CNT
        JNC FITRO1
        LDA CNT
        LML T3,#ROWBUF
        STA M+
        JMP FITRO1
FITRO9: RET FITROW

; ---- Sorting: row LO of the table ROWS gets the number SK, and those from LO to SK-1 go one further. P walks down through them, a byte at a time, and Q is two bytes
;      above it
        LOOSE
SHIFT:  COPY RWL,LOL
        CALL ROWP               ; (Q = the upper byte of entry LO)
        LDA QL                  ; T, T2 = the lower one
        SUB #1
        STA T
        LDA QH
        STA T2                  ; (an entry does not lie across two pages)
        COPY RWL,SKL
        CALL ROWP
        COPY PL,QL
SHIFT1: CALL POLL
        LDA PL                  ; P is at the byte to fill
        XOR T
        JNZ SHIFT2
        LDA PH
        XOR T2
        JZ  SHIFT3
SHIFT2: COPY QL,PL
        LESS QL,#2
        GET QL
        STA CH
        PUT PL,CH
        LESS PL,#1
        JMP SHIFT1
SHIFT3: COPY RWL,LOL
        COPY NEWL,SKL
        CALL STOREP
        RET SHIFT

; ============================================================
;  Taking back
; ============================================================
; ---- OLD = ROWS. Every key that changes something does this first
        LOOSE
SNAP:   STC T2,#>OLD,#>ROWS
        CALL COPYT
        STC CANUNDO,#1
        CALL CHANGE
        RET SNAP
; ---- ROWS = OLD
        LOOSE
UNDO:   STC T2,#>ROWS,#>OLD
        CALL COPYT
        STC CANUNDO,#0
        CALL CHANGE
        RET UNDO
; ---- the sheet is another one now
        LOOSE
CHANGE: STC DIRTY,#2
        LML #MODF,#HDR
        STI #1
        RET CHANGE
; ---- a table of 2K is copied to page T2 from page T3
        LOOSE
COPYT:  STC I,#TENTHS-8
        STC QL,#0
COPYT1: CALL POLL
        LDA T2                  ; the page that the copy goes to stands in all of page PARK for a while, as in ADDB
        LML QL,#PARK
        EIGHT
        LDA #8
        ADDS QL
        JNZ COPYT1
        LDA T3
        STA QH
COPYT2: GET QL
        LML QL,#PARK
        LMH M+
        STA M+
        INC QL
        JNZ COPYT2
        INC T2
        INC T3
        INC I
        JNZ COPYT1
        RET COPYT
; ---- pages from A on are all 0. CNT = 256 less how many
        LOOSE
FILL:   STA PH
        STC PL,#0
FILL1:  LDA PL+
        LMP
        LDA #0
        EIGHT
        LDA #8
        ADDS PL
        JNZ FILL1
        CALL POLL
        INC PH
        INC CNT
        JNZ FILL1
        RET FILL

; ============================================================
;  COMPACT: push together the rows that are still wanted
; ============================================================
;
; A row is wanted if ROWS, OLD or CLIP points at it, and two or three of them may. When it moves, all of those have to be told.
; They are found by a trick that costs no room. The two bytes before a row's first cell are $FF $FF, and:
;
; 1. Every entry of the tables changes places with those two bytes. After it the row knows one entry, that one knows the next that
;    points at the same row, and so on: a chain. At its end is the $FF $FF. A row that nobody wants still has it itself.
; 2. Go through the heap from its start. A row without a chain is left out. For one with a chain, go along
;    that, and write into each entry where the row is going to be. Then move it down there.
;
; If that gains too little, OLD is given up, and there is nothing to take back until the next change.
        LOOSE
COMPACT:
        CALL PUSHTG
        LDA HTH
        SUB #>END-3
        JC  COMPA9
        LDA CANUNDO             ; (2: a sort is on, and wants it)
        XOR #1
        JNZ COMPA9
        STA CANUNDO
        STC CNT,#TENTHS-8
        LDA #>OLD
        CALL FILL
        CALL PUSHTG
COMPA9: LDA HTH
        STA LASTGC
        RET COMPACT

        LOOSE
PUSHTG: STC QL,#<ROWS,#>ROWS
PUSH1:  CALL POLL
        GET QL                  ; an entry: T, T2 = where its row is
        STA T
        INC QL
        LMPA
        STA T2
        SUB #>HEAP              ; (0: no row. While a sort is on, numbers up to 999 stand here too)
        JC  PUSH2
        LDA T                   ; P = the two bytes before that
        SUB #2
        STA PL
        LDA T2
        SBB #0
        STA PH
        GET PL                  ; they go into the entry,
        STA T
        STA T3                  ;   (T3 and I hold them)
        INC PL
        JNZ PUSH1A
        INC PH
PUSH1A: GET PL
        STA I
        PUT PL,QH               ;   and where the entry is goes there. (QL is one more than that: see PUSH4)
        LDA PL
        SUB #1
        STA PL
        JNC PUSH1B
        DEC PH
PUSH1B: PUT PL,QL
        PUT QL,I
        DEC QL
        PUT QL,T3
        INC QL
PUSH2:  INC QL
        JNZ PUSH1
        INC QH
        XOR #>FUNS              ; (the three tables stand one behind the other, and FUNS behind them)
        JNZ PUSH1

        COPY T,HTL              ; 2. P reads, up to where the heap ended,
        COPY RRL,T              ;   (in RR)
        STC PL,#<HEAP,#>HEAP
        STC HTL,#<HEAP,#>HEAP          ;   and HT writes
        CALL TOPSET
PUSH3:  CALL POLL
        LDA PL
        XOR RRL
        JNZ PUSH3A
        LDA PH
        XOR RRH
        JZ  PUSH9
PUSH3A: CALL PNEXT              ; Q = the first link of its chain
        STA QL
        CALL PNEXT
        STA QH
        XOR #$FF
        JZ  PUSH6
        LDA HTL                 ; T, T2 = where its first cell is going to be
        ADD #2
        STA T
        LDA HTH
        ADC #0
        STA T2
PUSH4:  GET QL                  ; the entry's high half: the next link's
        STA T3
        PUT QL,T2
        DEC QL
        GET QL
        STA I
        PUT QL,T
        LDA I
        STA QL
        LDA T3
        STA QH
        XOR #$FF
        JNZ PUSH4
        LDA #$FF
        CALL ADDB
        LDA #$FF
        CALL ADDB
PUSH5:  GET PL                  ; and the row itself
        STA CH
        JZ  PUSH5A
        CALL COPYC
        JMP PUSH5
PUSH5A: CALL ADDB
        JMP PUSH7
PUSH6:  GET PL                  ; nobody wants this one
        JZ  PUSH7
        CALL NEXTC
        JMP PUSH6
PUSH7:  CALL PNEXT              ; past the 0
        JMP PUSH3
PUSH9:  RET PUSHTG
; ---- A = the byte at P, and P moves on by one
        LOOSE
PNEXT:  GET PL
        STA CH
        INC PL
        JNZ PNEXT1
        INC PH
PNEXT1: LDA CH
        RET PNEXT
