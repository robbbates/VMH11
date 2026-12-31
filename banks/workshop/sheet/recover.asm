; ============================================================
;  Coming back after a RESET
; ============================================================
;
; RESET leaves RAM as it is, and power-on touches none of the tables and rows. So a sheet that was not saved is there still. But RAM is full of junk when the power comes on, and
; another ROM may have been at work in between. So all of it has to be right before it is offered: four letters in page HDR, that the sheet was not saved, and every row.
;
; A ROW CAN BE CHECKED because it is never changed where it stands. CLOSER writes a sum of its bytes into the first of the two bytes before it. (COMPACT needs only the other one:
; $FF, which is in no row's address.) Two things do change in a row: what came out of a formula, and the bit that says it is to be worked out again. Those are not in the sum.
;
; RESET may come at any moment. If a sort was on, or a row was being put in, each row is whole, but the sheet is half the old one and half the new. So SNAP sets HALFWAY when it has made
; OLD, and WAITK takes it back when the key has done its work. If it is set, OLD is what counts: the sheet before that key. The one time when both tables are wrong is while COMPACT
; works, up to half a second in a sheet that fills RAM. Then nothing is offered.
RSUM    = $E8           ; the sum of the bytes of a row,
RCOL    = $E9           ;   the column of its last cell,
RWANT   = $EA           ;   and what the sum should be
RTAB    = $EB           ; the page of the table that is looked at
HALFWAY = $EC           ; 1: a key is changing the sheet, and is not through with it
; ---- A = 0: there is nothing to come back to. If there is, ROWS and HT are right, and nothing else is yet
        LOOSE
RECOVER:
        LML #0,#HDR
        LDA M+
        XOR #'S'
        JNZ RECOV0
        LDA M+
        XOR #'H'
        JNZ RECOV0
        LDA M+
        XOR #'T'
        JNZ RECOV0
        LDA M+
        XOR #'1'
        JNZ RECOV0
        LML #MODF,#HDR
        LDA M+
        XOR #1
        JNZ RECOV0
; the heap from its start, one row behind the other, as long as they are right: up to there it is ours
        STC PL,#<HEAP,#>HEAP
RECOV1: COPY HTL,PL
        CALL WHOLE
        JNZ RECOV1
; and now what the table points at: ROWS or OLD
        STC RTAB,#>ROWS
        LDA HALFWAY
        XOR #1
        JNZ RECOV2
        STC RTAB,#>OLD
RECOV2: STC RWL,#<MOST,#>MOST
RECOV3: CALL POLL
        LDA RTAB
        STA QH
        CALL ROWP/ROWPT
        OR  PL                  ; (ROWP only looks at the high half. If RAM is junk, all may stand here)
        JZ  RECOV4
        LDA PH                  ; it has to be in the heap
        SUB #>HEAP
        JC  RECOV0
        LDA PL
        SUB HTL
        LDA PH
        SBB HTH
        JNC RECOV0
        LESS PL,#2
        CALL WHOLE
        JZ  RECOV0
RECOV4: LESS RWL,#1
        OR  RWL
        JNZ RECOV3
        LDA RTAB                ; all rows are right. Is it OLD? Then ROWS becomes that
        XOR #>ROWS
        JZ  RECOV6
        CALL RESTOR
RECOV6: LML #NAME+12,#HDR       ; (a name always ends)
        STI #0
        LDA #1
        JMP RECOV9
RECOV0: LDA #0
RECOV9: RET RECOVER
; ---- Is there a whole row at P, with its two bytes before it? A = 0: no. If it is, P is behind it then
        LOOSE
WHOLE:  GET PL
        STA RWANT
        NXA PL
        XOR #$FF
        JNZ WHOLE1
        NXA PL
        CALL ROWSUM
        JZ  WHOLE9
        LDA RSUM
        XOR RWANT
        JNZ WHOLE1
        LDA #1
        JMP WHOLE9
WHOLE1: LDA #0
WHOLE9: RET WHOLE
; ---- RSUM = the sum of the row whose first cell P is at, and P is behind the 0 at its end. A = 0: this cannot be a row.
;      The sum goes round by one bit for each byte, so two letters that have changed places give another one
        LOOSE
ROWSUM: STC RSUM,#0,#0          ; (and RCOL)
ROWSU1: CALL POLL
        LDA PH                  ; the end of the heap?
        SUB #>END+1
        JNC ROWSU8
        GET PL
        AND #$7F                ; (without STALE)
        JZ  ROWSU7
        STA CH
        CALL SUMONE
        LDA CH                  ; the columns go up, and there are 26
        AND #31
        STA T
        LDA RCOL
        SUB T
        JNC ROWSU8
        LDA T
        STA RCOL
        SUB #27
        JNC ROWSU8
        NXA PL                  ; so many bytes
        STA CNT
        CALL SUMONE
        LDA CH
        AND #FORM
        JZ  ROWSU2
        LDA CNT                 ; what came out of a formula is not looked at
        SUB #10
        JC  ROWSU8
        STA CNT
        MORE PL,#10
ROWSU2: LDA CNT
        JZ  ROWSU4
ROWSU3: NXA PL                  ; (SUMONE once more, but not called: this is for every byte of a sheet, and 230 of them have to go by before the next look at the keys)
        STA T
        LDA RSUM
        ADD A
        ADC T
        STA RSUM
        DEC CNT
        JNZ ROWSU3
ROWSU4: NXA PL
        JMP ROWSU1
ROWSU7: NXA PL                  ; (NXA goes on by one, and then takes a byte. Here it is for the first of these)
        LDA #1
        JMP ROWSU9
ROWSU8: LDA #0
ROWSU9: RET ROWSUM
; ---- one more byte, A
        LOOSE
SUMONE: STA T
        LDA RSUM
        ADD A                   ; (its upper bit goes into the carry,
        ADC T                   ;   and with that back in at the bottom)
        STA RSUM
        RET SUMONE
