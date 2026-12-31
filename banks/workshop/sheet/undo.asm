; ============================================================
;  Undo and redo
; ============================================================
;
; Before a key changes anything, SNAP copies the table ROWS to OLD. So the last change is what differs between the two. When the next change begins, or at Ctrl-Z, that
; difference goes into the log, for most changes only touch a row or a few: COMMIT.
;
; THE LOG is two pages, for 128 rows. In page LOGP there are two bytes for each: where the row was. In page LOGR two more: its number, and LOGNEW if it is the first row of
; its change. LHEAD is where the next one goes. It goes round: behind the last place is the first one again, and the oldest changes are dropped for the new ones, each as a whole.
;
; To undo is to walk back through the log, and to let each row's place there and its place in ROWS change places. So the log has afterwards what the redo wants, and the same
; walk the other way brings it back. LCNT rows lie behind LHEAD, to undo, and RCNT rows before it, to redo.
;
; A change of more than 128 rows does not fit: a long list sorted. Then OLD itself is the undo and the redo, if that change was the last one, and nothing before it can be undone.
;
; COMPACT looks through the log as if it were one more table of rows. A row's number is less than HEAP, so that is not taken for a place.
;
; CANUNDO says what OLD is: 1 the sheet before the last change, 2 the same, and a sort is on that needs it, 3 the sheet after a change that was undone. 0: it is of no use
LOGNEW   = $10
; ---- Every key that changes something does this first
        LOOSE
SNAP:   CALL COMMIT
        STC T2,#>OLD,#>ROWS
        CALL COPYT
        STC CANUNDO,#1
        STC HALFWAY,#1          ; (see recover.asm)
        STC RCNT,#0
        CALL CHANGE
        RET SNAP
; ---- ROWS = OLD: what was begun does not work, and has not been
        LOOSE
RESTOR: STC T2,#>ROWS,#>OLD
        CALL COPYT
        STC CANUNDO,#0
        CALL CHANGE
        RET RESTOR
; ---- the sheet is another one now
        LOOSE
CHANGE: STC DIRTY,#2
        LML #MODF,#HDR
        STI #1
        RET CHANGE
; ---- If OLD is the sheet before the last change, that change goes into the log. A = 0: it is too large for that, and the log is empty
        LOOSE
COMMIT: LDA CANUNDO
        XOR #1
        JNZ COMMI8
        STC RCNT,#0
        STC I,#LOGNEW            ; I = LOGNEW until a row has it
        STC PL,#0,#>OLD         ; P walks through OLD,
        STC QL,#0,#>ROWS        ;   and Q through ROWS. (They have the same low half)
COMMI1: GET PL
        STA CH
        GET QL
        XOR CH
        JNZ COMMI3
COMMI2: INC PL
        INC QL
        JNZ COMMI1
        CALL POLL
        INC QH
        INC PH
        XOR #>CLIP
        JNZ COMMI1
COMMI8: LDA #1
        JMP COMMI9
COMMI3: LDA QL                  ; this row has changed
        AND #$FE
        STA QL
        STA PL
        LDA QH                  ; T = its number: how far it is from the start of ROWS, and half of that
        SUB #>ROWS
        SHR A                   ; (SHR takes the carry in at the top. That SUB leaves it 0, for Q is not below ROWS. What falls out goes into the next one)
        STA T+1
        LDA QL
        SHR A
        STA T
        CALL LOGONE
        JZ  COMMI9
        INC QL                  ; and past its other byte
        INC PL
        JMP COMMI2
COMMI9: RET COMMIT
; ---- Row T goes into the log, with its place in OLD, which P is at. A = 0: this change alone has more rows than the log
        LOOSE
LOGONE: CALL POLL
        LDA LCNT
        XOR #128
        JNZ LOGON3
LOGON1: DEC LCNT                ; it is full: the oldest change goes, up to where the next one begins
        JNZ LOGON2
        LDA I
        JNZ LOGON3
        JMP LOGON9              ; (there was only this one)
LOGON2: ADD A                   ; the oldest one that is left is LCNT places before LHEAD, two bytes each
        STA T3
        LDA LHEAD
        SUB T3
        ADD #1
        STA T3
        LML T3,#LOGR
        LDA M+
        AND #LOGNEW
        JZ  LOGON1
LOGON3: LDA T                   ; the low halves,
        LML LHEAD,#LOGR
        STA M+
        GET PL
        LML LHEAD,#LOGP
        STA M+
        INC LHEAD               ; and the high ones
        INC PL
        LDA T+1
        OR  I
        LML LHEAD,#LOGR
        STA M+
        GET PL
        LML LHEAD,#LOGP
        STA M+
        INC LHEAD
        DEC PL
        STC I,#0
        INC LCNT
        LDA #1
LOGON9: RET LOGONE
; ---- The row in the log at LHEAD: its place there and its place in ROWS change places. A is not 0 if it is the first of its change
        LOOSE
LOGSWAP:
        CALL POLL
        LML LHEAD,#LOGR
        LDA M+
        STA RWL
        INC LHEAD
        LML LHEAD,#LOGR
        LDA M+
        STA T3
        AND #3                  ; (999 is $3E7)
        STA RWH
        CALL ROWP               ; P = where it is now
        LML LHEAD,#LOGP
        LDA M+
        STA NEWH
        LDA PH
        LML LHEAD,#LOGP
        STA M+
        DEC LHEAD
        LML LHEAD,#LOGP
        LDA M+
        STA NEWL
        LDA PL
        LML LHEAD,#LOGP
        STA M+
        CALL STOREP
        LDA T3
        AND #LOGNEW
        RET LOGSWAP
; ---- Ctrl-Z. A = 0: there is nothing to undo
        LOOSE
UNDO:   CALL COMMIT
        JZ  UNDO3
        LDA LCNT
        JZ  UNDO9
UNDO1:  LDA #256-2              ; back through the log, up to the first row of this change
        ADDS LHEAD
        INC RCNT
        DEC LCNT
        CALL LOGSWAP
        JZ  UNDO1
        STC CANUNDO,#0
UNDO2:  CALL CHANGE
        LDA #1
UNDO9:  RET UNDO
UNDO3:  CALL SWAPT              ; it was a large one
        STC CANUNDO,#3
        JMP UNDO2
; ---- Ctrl-Y. A = 0: there is nothing to redo
        LOOSE
REDO:   LDA CANUNDO
        XOR #3
        JZ  REDO3
        LDA RCNT
        JZ  REDO9
REDO1:  CALL LOGSWAP            ; on through the log, up to the first row of the next change
        LDA #2
        ADDS LHEAD
        ADD #1
        STA T3
        INC LCNT
        DEC RCNT
        JZ  REDO2
        LML T3,#LOGR
        LDA M+
        AND #LOGNEW
        JZ  REDO1
REDO2:  CALL CHANGE
        LDA #1
REDO9:  RET REDO
REDO3:  CALL SWAPT
        STC CANUNDO,#1
        JMP REDO2
; ---- ROWS and OLD change places
        LOOSE
SWAPT:  STC PL,#0,#>OLD
        STC QL,#0,#>ROWS
SWAPT1: CALL POLL
        GET PL
        STA CH
        GET QL
        STA T
        PUT PL,T
        PUT QL,CH
        INC PL
        INC QL
        JNZ SWAPT1
        INC QH
        INC PH
        XOR #>CLIP
        JNZ SWAPT1
        RET SWAPT
