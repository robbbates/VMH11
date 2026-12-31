; ============================================================
;  References in formulas, how a cell comes from what is typed, and RECALC, which works all formulas out
; ============================================================
; ---- Is there a reference at E, as A1, $A$1, or a column of a block, A:A? A = 1: yes, RC and RR are its column and row (or 0), RCD and
;      RRD say if they have a $, E is behind it, and CH is what stands there. A = 0: no, and E is where it was.
;      SAVP = where it starts
        LOOSE
PREF:   COPY SAVP,EL
        LDM RC
        STI #0
        STI #0                  ; (RR)
        STI #0
        STI #0                  ; (RCD)
        STI #0                  ; (RRD)
        CALL EPEEK
        XOR #'$'
        JNZ PREF1
        INC RCD
        CALL ENEXT
        CALL EPEEK
PREF1:  LDA CH
        SUB #'A'
        JC  PREF0
        SUB #26
        JNC PREF0
        ADD #27
        STA RC
        CALL ENEXT
        CALL EPEEK
        XOR #'$'
        JNZ PREF2
        INC RRD
        CALL ENEXT
PREF2:  CALL DIGITS
        COPY RRL,N0
PREF3:  LDA CH                  ; a letter behind it, or a ( : then it is a name
        XOR #'('
        JZ  PREF0
        CALL WORDCH
        JNZ PREF0
        LDA RRL
        OR  RRH
        JNZ PREF4
        LDA CH                  ; no row: only beside a colon
        XOR #':'
        JZ  PREF5
        CALL COLON
        JNZ PREF0
        JMP PREF5
PREF4:  LDA RRL                 ; 999 at the most
        SUB #<MOST+1
        LDA RRH
        SBB #>MOST+1
        JNC PREF0
PREF5:  LDA #1
        JMP PREF9
PREF0:  COPY EL,SAVP
        CALL EPEEK
        LDA #0
PREF9:  RET PREF
; ---- A = 0: there is a colon before the place SAVP
        LOOSE
COLON:  COPY N0,SAVP
        LESS N0,#1
        LDA N0
        LDM N1
        LMPA
        XOR #':'
        RET COLON
; ---- A and CH = the character at E
        LOOSE
EPEEK:  GET EL
        STA CH
        RET EPEEK
; ---- is CH a letter, a digit, a point or a line? A = 0: no
        LOOSE
WORDCH: LDA CH
        XOR #'_'
        JZ  WORDC1
        LDA CH
        XOR #'.'
        JZ  WORDC1
        LDA CH
        SUB #'0'
        JC  WORDC0
        SUB #10
        JC  WORDC1
        LDA CH
        CALL UPPER
        SUB #'A'
        JC  WORDC0
        SUB #26
        JC  WORDC1
WORDC0: LDA #0
        JMP WORDC9
WORDC1: LDA #1
WORDC9: RET WORDCH

; ============================================================
;  What is typed becomes a cell
; ============================================================
; ---- KIND = what is in FLD, and V its number if it is one. In a formula small letters become capitals, but not those between quotes
        LOOSE
TYPEIN: LDA #0
        LML FLDN,#FLD
        STA M+
        LDM EL
        STI #0
        STI #FLD
        CALL EPEEK
        STA KIND
        JZ  TYPEI9
        XOR #'='
        JZ  TYPEI1
        CALL READV
        JMP TYPEI9
TYPEI1: STC KIND,#3
        STC T3,#0               ; T3: between quotes
TYPEI2: CALL POLL
        CALL EPEEK
        JZ  TYPEI9
        XOR #'"'
        JNZ TYPEI3
        LDA #1
        XORS T3
TYPEI3: LDA T3
        JNZ TYPEI4
        LDA CH
        CALL UPPER
        LML EL,#FLD
        STA M+
TYPEI4: CALL ENEXT
        JMP TYPEI2
TYPEI9: RET TYPEIN
; ---- and goes on top of the heap, in column CC
        LOOSE
EMIT:   CALL POLL
        LDA KIND
        JZ  EMIT9
        XOR #1
        JZ  EMIT5
        LDA KIND
        XOR #2
        JZ  EMIT3
        LDA CC                  ; a formula
        ADD #FORM+STALE
        CALL ADDB
        LDA FLDN
        ADD #11
        CALL ADDB
        STC CNT,#10
EMIT1:  LDA #0
        CALL ADDB
        DEC CNT
        JNZ EMIT1
        LDA FLDN
        ADD #1                  ; (its 0 too)
        JMP EMIT4
EMIT3:  LDA CC                  ; a text
        CALL ADDB
        LDA FLDN
        CALL ADDB
        LDA FLDN
EMIT4:  STA T
        STC XI,#0
EMIT4A: LML XI,#FLD
        LDA M+
        CALL ADDB
        INC XI
        XOR T
        JNZ EMIT4A
        JMP EMIT9
EMIT5:  LDA CC                  ; a number, without the zeros at its end
        ADD #NUM
        CALL ADDB
        STC XI,#FA+8
EMIT6:  LDA XI
        XOR #FA
        JZ  EMIT7
        DEC XI
        LML XI
        LDA M+
        JZ  EMIT6
        INC XI
EMIT7:  LDA XI                  ; XI = one behind the last that counts
        STA T
        SUB #VK
        CALL ADDB
        STC XI,#VK
EMIT8:  LML XI
        LDA M+
        CALL ADDB
        INC XI
        XOR T
        JNZ EMIT8
EMIT9:  RET EMIT
; ============================================================
;  RECALC: work all formulas out
; ============================================================
; ---- It comes back when all is right, with DIRTY = 0, or when a key waits. Then it goes on from there the next time, unless something was changed
        LOOSE
RECALC: LDA DIRTY
        XOR #2
        JNZ RECA1
        CALL LASTRW             ; from the start: first go through and mark every formula as not worked out
        STC RDIR,#3
        STC RCIRC,#0
        STC DIRTY,#1
        STC STPL,#<END,#>END    ; (and no texts of formulas yet)
RCWAY:  STC RPROG,#0,#0         ; (and RLEFT) a new way begins, at the first row or at the last
        STC RCRL,#1,#0
        LDA RDIR
        XOR #1
        JNZ RECA1
        COPY RCRL,LASTL
RECA1:  LDA LASTL
        OR  LASTH
        JZ  RECADN              ; an empty sheet
RECA2:  STC RAGAIN,#0
        COPY RWL,RCRL
        CALL ROWP
        JZ  RECA5
RECA3:  GET PL                  ; the cells of this row
        STA CH
        JZ  RECA4
        AND #FORM
        JZ  RECA3B
        LDA RDIR
        XOR #3
        JNZ RECA3A
        LDA CH
        OR  #STALE
        STA CH
        PUT PL,CH
        JMP RECA3B
RECA3A: LDA CH
        JNN RECA3B
        COPY CELL,PL
        CALL RECELL
        COPY PL,CELL
RECA3B: CALL NEXTC
        JMP RECA3
RECA4:  LDA RAGAIN              ; one of this row had to be left and another came out: try the row once more, for the first may look at the second
        XOR #3
        JZ  RECA2
RECA5:  LDA RDIR                ; the next row, down or up
        XOR #1
        JZ  RECA6
        LDA RCRL
        XOR LASTL
        JNZ RECA5A
        LDA RCRH
        XOR LASTH
        JZ  RECA7
RECA5A: INC RCRL
        JNZ RECA5B
        INC RCRH
RECA5B: CALL KEYQ               ; (after a row and not before it: so it gets on even if a key waits)
        JZ  RECA2
        JMP RECA9
RECA6:  LESS RCRL,#1
        OR  RCRL
        JNZ RECA5B
RECA7:  LDA RDIR                ; this way is done
        XOR #3
        JZ  RECA8
        LDA RLEFT
        JZ  RECADN
        LDA RPROG               ; nothing new came out: those that are left are in a circle
        JNZ RECA8
        STC RCIRC,#1
RECA8:  LDA RDIR                ; the other way: 3 0 1 0 1 ...
        AND #1
        XOR #1
        STA RDIR
        JMP RCWAY
RECADN: STC DIRTY,#0
RECA9:  STC IPL,#<RECBACK,#>RECBACK      ; (a function may have been written in the short instructions, so IP is somewhere else now: it goes back to where RECAL is)
        JMP NEXT
; ---- work out the formula at CELL, and write what comes out into it
        LOOSE
RECELL: CALL POLL
        LDA RCIRC
        JZ  RECEL1
        LDA #<E_REF             ; it is in a circle, or looks at one
        CALL ERRV
        JMP RECEL2
RECEL1: COPY EL,CELL
        MORE EL,#13             ; its text, behind the =
        CALL EVAL
        JNZ RECEL2
        STC RLEFT,#1            ; it needs one that is not worked out
        LDA #1
        ORS RAGAIN
        JMP RECEL9
RECEL2: STC RPROG,#1
        LDA #2
        ORS RAGAIN
        COPY PL,CELL
        GET PL
        AND #$7F
        STA CH
        PUT PL,CH
        MORE PL,#2
        STC XI,#VT              ; V goes into the cell
RECEL3: LML XI
        LDA M+
        STA CH
        PUT PL,CH
        INC PL
        JNZ RECEL4
        INC PH
RECEL4: INC XI
        XOR #VT+10
        JNZ RECEL3
RECEL9: RET RECELL

