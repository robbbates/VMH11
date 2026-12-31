; ============================================================
;  What the functions need that has to be quick, or that they share. The functions themselves are in functions.asm
; ============================================================
; ---- V = argument A: 0 for the first one, 10 for the second, and so on. A = 0: it was not given
        LOOSE
ARGV:   ADD ARG
        STA T
        SUB VSP
        JNC ARGV1
        STC T2,#VSTK
        CALL LOADV
        LDA #1
        JMP ARGV2
ARGV1:  LDA #0
ARGV2:  RET ARGV
; ---- V = argument A, a number. If it is none, this does not come back
        LOOSE
ARGN:   CALL ARGV
        JZ  FNNA
        CALL VNUM
        LDA VT
        JNZ FNEND
        RET ARGN
; ---- and N = argument A, a whole number from 0 up
        LOOSE
ARGI:   CALL ARGN
        CALL VTON
        JZ  FNNUM
        RET ARGI
; ---- V = argument A, a text
        LOOSE
ARGT:   CALL ARGV
        JZ  FNNA
        CALL VTEXT
        LDA VT
        XOR #1
        JNZ FNEND
        RET ARGT
        LOOSE
FNNA:   LDA #<E_NA
        JMP FNERR
        LOOSE
FNNUM:  LDA #<E_NUM
FNERR:  CALL ERRV
        JMP FNEND
; ---- the answer is the whole number N0 and N1
        LOOSE
FNN:    STC N2,#0
        CALL ATOV/NTOV
        JMP FNEND
; ---- ten cells of V, or of W, to and from a place in page MISC
        LOOSE
SLV:    STA T
        STC T2,#>MISC
        CALL SAVEV
        RET SLV
        LOOSE
LDV:    STA T
        STC T2,#>MISC
        CALL LOADV
        RET LDV
        LOOSE
LDW:    STA T
        STC T2,#>MISC
        CALL LOADV/LOADW
        RET LDW
S0      = $C0           ; six places there
S1      = $CA
S2      = $D4
S3      = $DE
S4      = $E8
S5      = $F2

; ============================================================
;  SUM and its like, COUNTIF and SUMIF: one value after the other
; ============================================================
; ---- all the arguments of SUM, COUNT, COUNTA, MIN, MAX, AVERAGE, AND, OR. W is the sum so far, or the greatest so far. S_SUM has what comes before this, and AGGEND
;      what comes behind it
        LOOSE
AGG1:   LDA ARGP
        XOR VSP
        JZ  AGG8
        LML ARGP,#VSTK          ; a block, or one value?
        LDA M+
        XOR #3
        JZ  AGG3
        LDA ARGP
        STA T
        STC T2,#VSTK
        CALL LOADV
        CALL AGSTEP
        JMP AGG5
AGG3:   LDA ARGP
        CALL ITSET
AGG4:   CALL ITNXT
        JZ  AGG5
        CALL CELLV
        JZ  EVLATE
        CALL AGSTEP
        JMP AGG4
AGG5:   LDA #10
        ADDS ARGP
        JMP AGG1
AGG8:   STC IPL,#<AGGEND,#>AGGEND
        JMP NEXT
; ---- one more value, V
        LOOSE
AGSTEP: LDA VT
        XOR #2
        JZ  AGSTE1
        XOR #6                  ; (4: an empty cell)
        JZ  AGSTE9
        INC AGA
        JNZ AGSTE0
        INC AGA+1
AGSTE0: LDA VT
        JNZ AGSTE9              ; texts do not count
        LDA VK                  ; and TRUE only for AND and OR
        AND #$F0
        XOR #BOOL
        JNZ AGSTE2
        LDA AGF
        SUB #18
        JC  AGSTE9
AGSTE2: LDA FA
        JNZ AGSTE3
        INC AGZ
        JNZ AGSTE3
        INC AGZ+1
AGSTE3: LDA AGN
        OR  AGN+1
        STA T
        INC AGN
        JNZ AGSTE4
        INC AGN+1
AGSTE4: LDA AGF
        AND #16
        JNZ AGSTE9
        LDA T
        JZ  AGSTE8              ; the first one
        LDA AGF
        AND #7
        JNZ AGSTE5
        CALL LOOK
        CALL FSUB/FADD
        JMP AGSTE8
AGSTE5: CALL FCMP
        AND AGF
        JZ  AGSTE9
AGSTE8: CALL VTOW
        JMP AGSTE9
AGSTE1: LDA AGF                 ; an error: that is the answer, but COUNT does not mind
        XOR #16
        JZ  AGSTE9
        JMP FNEND
AGSTE9: RET AGSTEP

; ============================================================
;  A walk through a block of cells: only those that hold something
; ============================================================
; ---- begin: the block is the value in VSTK at A
        LOOSE
ITSET:  ADD #2
        STA T
        STC T2,#VSTK
        STC XI,#IRL
        STC CY,#TENTHS-6
        CALL LOADV/LOAD2
        STC IWH,#0
        RET ITSET
; ---- the next one: P, with its row in IR. A = 0: there is none
        LOOSE
ITNXT:  LDA IWH
        JZ  ITNX1
        COPY PL,IWL
        CALL NEXTC
        JMP ITNX2
ITNX1:  LDA IEL                 ; a new row
        SUB IRL
        LDA IEH
        SBB IRH
        JC  ITNX8
        COPY RWL,IRL
        CALL ROWP
        JZ  ITNX3
        LDA IC1
        STA CC
        CALL FINDC
ITNX2:  GET PL
        AND #31
        JZ  ITNX3
        STA T
        LDA IC2
        SUB T
        JC  ITNX3
        COPY IWL,PL
        LDA #1
        JMP ITNX9
ITNX3:  CALL POLL
        STC IWH,#0
        INC IRL
        JNZ ITNX1
        INC IRH
        JMP ITNX1
ITNX8:  LDA #0
ITNX9:  RET ITNXT

; ---- COUNTIF and SUMIF, for every cell of the block: is it what CRIT and the second argument say? S_COUNTIF has what comes before this.
;      The empty cells count too, so this does not take the walk above. IR is the row now, and IWH the column
        LOOSE
SIF5:   CALL POLL
        LDA IWH                 ; the next column, or the first one of the next row
        XOR IC2
        JNZ SIF5B
        LDA IRL
        XOR IEL
        JNZ SIF5A
        LDA IRH
        XOR IEH
        JZ  SIF9
SIF5A:  INC IRL
        JNZ SIF5C
        INC IRH
SIF5C:  LDA IC1
        SUB #1
        STA IWH
SIF5B:  INC IWH
        STA CC
        COPY RWL,IRL
        CALL CELLAT
        JZ  SIF5D
        CALL CELLV
        JZ  EVLATE
        CALL VTOW
        LDA #10
        CALL ARGV
        LDA WT                  ; a number and a text are never the same, and neither is less
        XOR VT
        JZ  SIF6
        JMP SIF5E
SIF5D:  LDA ARG                 ; an empty cell: it is "", and it is <>"food". It is not "<>" and not <>5. (There may be hundreds, so the second argument
        ADD #10                 ;   is not fetched: only its kind is looked at, and four bytes on, how long its text is)
        LML A,#VSTK
        LDA M+
        XOR #1
        JNZ SIF5
        LDA ARG
        ADD #14
        LML A,#VSTK
        LDA M+
        JNZ SIF5E
        LDA CRIT
        XOR #2
        JNZ SIF5
        JMP SIF7
SIF5E:  LDA CRIT
        XOR #5                  ; ("<>" is less or more)
        JNZ SIF5
        JMP SIF7
SIF6:   LDA VT                  ; the same, or not the same, for a text: with * and ?
        JZ  SIF6A
        LDA CRIT
        XOR #2
        JZ  SIF6B
        XOR #2^5
        JNZ SIF6A
SIF6B:  CALL LIKE
        JMP SIF6C
SIF6A:  CALL COMPV
SIF6C:  AND CRIT
        JZ  SIF5
SIF7:   INC AGN
        JNZ SIF8
        INC AGN+1
SIF8:   LDA AGF
        JZ  SIF5
        COPY RWL,IRL            ; SUMIF: what is to be added? The same cell,
        LDA IWH
        STA CC
        LDA #20
        CALL ARGV
        JZ  SIF8B
        LDA FA+2                ;   or the one in the same place of the third argument
        SUB AGZ
        ADDS CC
        LDA FA
        ADDS RWL
        LDA FA+1
        ADCS RWH
        LDA RWL
        SUB AGA
        STA RWL
        LDA RWH
        SBB AGA+1
        STA RWH
SIF8B:  CALL CELLAT
        JZ  SIF5
        CALL CELLV
        JZ  EVLATE
        LDA VT
        JNZ SIF5
        LDA #S0
        CALL LDW
        CALL LOOK
        CALL FSUB/FADD
        LDA #S0
        CALL SLV
        JMP SIF5
SIF9:   STC IPL,#<SIFEND,#>SIFEND
        JMP NEXT
; ---- V = the number that the text in V is, with W kept. A = 0: it is none
        LOOSE
TXTKEEP:
        LDA #S1
        STA T
        STC T2,#>MISC
        CALL SAVEV
        CALL TXTNUM
        STA T3
        LDA #S1
        CALL LDW
        LDA T3
        RET TXTKEEP

; ============================================================
;  VLOOKUP, MATCH and INDEX
; ============================================================
; ---- Look for the first argument in the block that is the second one. A = the argument that says if the block is sorted (or 0: it is not given, and
;      then it is sorted: Google has it so). In a block that is sorted the last one counts that is not more than what is looked for. Else only the same will do.
;      AGN = the row where it is and AGA its column. It does not come back if there is none
        LOOSE
LOOKUP: CALL ARGV
        JZ  LOOKU1
        CALL VNUM
        LDA FA
        JMP LOOKU2
LOOKU1: LDA #1
LOOKU2: JZ  LOOKUB
        LDA #1
LOOKUB: STA AGF
        STC AGN,#0,#0
        LDA #0
        CALL ARGV
        LDA VT
        XOR #2
        JZ  FNEND
LOOKU3: CALL ITNXT
        JZ  LOOKU7
        GET PL
        AND #NUM+FORM
        JZ  LOOKU4
        CALL CELLV              ; a number or a formula: by way of V, and that is slow
        JZ  EVLATE
        CALL VTOW
        LDA #0
        CALL ARGV
        JMP LOOKU5
LOOKU4: LDA PL                  ; a text: only W says where it is, and V stays. Most of all this is for lists of words
        ADD #2
        STA FB
        LDA PH
        ADC #0
        STA FB+1
        CALL CELLLN
        STA FB+2
        STC WT,#1
LOOKU5: LDA WT
        XOR VT
        JNZ LOOKU3
        LDA AGF                 ; (0: just that is wanted, and then a text may have * and ? in it)
        XOR #1
        AND VT
        JZ  LOOKU9
        CALL LIKE
        JMP LOOKUA
LOOKU9: CALL COMPV
LOOKUA: STA T
        COPY PL,IWL
        LDA T
        XOR #4
        JNZ LOOKU6
        LDA AGF                 ; past it
        JZ  LOOKU3
        JMP LOOKU7
LOOKU6: LDA T
        XOR #2
        OR  AGF
        JZ  LOOKU8              ; (the same, and that is what was wanted)
        LDA AGF
        JZ  LOOKU3
        CALL LOOKHERE
        JMP LOOKU3
LOOKU8: CALL LOOKHERE
LOOKU7: LDA AGN
        OR  AGN+1
        JZ  FNNA
        RET LOOKUP
        LOOSE
LOOKHERE:
        COPY AGN,IRL
        GET PL
        AND #31
        STA AGA
        RET LOOKHERE
; ---- V = the cell RW, CC, and that is the answer
        LOOSE
FNCELL: CALL CELLAT
        JZ  FNEMPT
        CALL CELLV
        JZ  EVLATE
        JMP FNEND
        LOOSE
FNEMPT: CALL ZEROV
        STC VT,#4
        JMP FNEND
        LOOSE
FNREF:  LDA #<E_REF
        JMP FNERR
; ============================================================
;  Whole numbers, texts and dates
; ============================================================
; ---- V = the greatest whole number that is not more than V
        LOOSE
FLOOR:  LDA FA
        AND #$80
        STA FS
        LDA FA                  ; XI = the first digit behind the point
        AND #$7F
        SUB #64
        JNC FLOOR1
        LDA #$FF                ; (it is below 1: all of them)
FLOOR1: ADD #FA+2
        STA XI
        SUB #FA+8
        JNC FLOOR9              ; there is none
        STC T,#0
FLOOR2: LML XI
        LDA M+
        ORS T
        LDA #0
        STA (XI)
        INC XI
        XOR #FA+8
        JNZ FLOOR2
        LDA FA+1
        JNZ FLOOR3
        STC FA,#0
FLOOR3: LDA T                   ; -2.5 is -2 now, and has to be -3
        JZ  FLOOR9
        LDA FS
        JZ  FLOOR9
        CALL VTOW
        LDA #1
        CALL ATOV
        LDA WK
        STA VK
        CALL FSUB
FLOOR9: RET FLOOR

; ---- Is the text W what the text V says? * in V is any letters, or none, and ? is any one letter. ~* and ~? and ~~ are the signs themselves. Capitals or not is the same.
;      A = 2: it is, 1: it is not. (So AND with CRIT does what it does behind COMPV.) V and W stay as they are.
;
;      P goes along W and Q along V. At a * nobody knows yet how many letters it is, so it is none, and the place is kept. If it goes wrong later on, the * takes one letter more, and all
;      behind it is tried again from there. Only the last * has to be kept: what an earlier one took was as short as it could be, and that never spoils anything
PLEFT   = DIG+1         ; (no number is being worked on: its digits' cells are free) how many letters of W are left,
QLEFT   = DIG+2         ;   and of V
STARQ   = DIG+3         ;   the last *: where V goes on behind it (two), and how much of it there is
STARQN  = DIG+5
STARP   = DIG+6         ;   what it has taken goes up to here in W (two), and so much is behind that
STARPN  = DIG+8
STAR    = DIG+9         ;   0: there was none
        LOOSE
LIKE:   COPY PL,FB
        LDA FB+2
        STA PLEFT
        COPY QL,FA
        LDA FA+2
        STA QLEFT
        STC STAR,#0
LIKE1:  CALL POLL
        LDA QLEFT
        JZ  LIKE6
        CALL LIKEQ
        XOR #'*'
        JZ  LIKE5
        LDA PLEFT
        JZ  LIKENO
        LDA CH
        XOR #'?'
        JZ  LIKE4
        LDA CH
        XOR #'~'
        JNZ LIKE2
        LDA QLEFT               ; a ~ before one of the three: that one
        JZ  LIKE2
        GET QL
        XOR #'*'
        JZ  LIKE3
        XOR #'*'^'?'
        JZ  LIKE3
        XOR #'?'^'~'
        JNZ LIKE2
LIKE3:  CALL LIKEQ
LIKE2:  LDA CH
        CALL UPPER
        STA T
        GET PL
        CALL UPPER
        XOR T
        JNZ LIKE7
LIKE4:  DEC PLEFT               ; this one is right
        INC PL
        JNZ LIKE1
        INC PH
        JMP LIKE1
LIKE5:  STC STAR,#1             ; a *
        COPY STARQ,QL
        LDA QLEFT
        STA STARQN
        COPY STARP,PL
        LDA PLEFT
        STA STARPN
        JMP LIKE1
LIKE6:  LDA PLEFT               ; V has ended
        JZ  LIKEOK
LIKE7:  LDA STAR                ; that was wrong: the * takes one more, if there is one
        JZ  LIKENO
        LDA STARPN
        JZ  LIKENO
        DEC STARPN
        STA PLEFT
        INC STARP
        JNZ LIKE8
        INC STARP+1
LIKE8:  COPY PL,STARP
        COPY QL,STARQ
        LDA STARQN
        STA QLEFT
        JMP LIKE1
LIKENO: LDA #1
        JMP LIKE9
LIKEOK: LDA #2
LIKE9:  RET LIKE
; ---- CH and A = the next letter of V
        LOOSE
LIKEQ:  GET QL
        STA CH
        DEC QLEFT
        INC QL
        JNZ LIKEQ1
        INC QH
LIKEQ1: LDA CH
        RET LIKEQ

; ---- Is the text V somewhere in the text W, from its letter I on (0 is the first)? A = where, 1 for the first letter, or 0. CRIT = $20: capitals or
;      not is the same
        LOOSE
INSIDE: LDA FB+2                ; T3 = how many places it can start at
        SUB I
        JC  INSI0
        SUB FA+2
        JC  INSI0
        ADD #1
        STA T3
        LDA FA+2
        JZ  INSI5
        COPY PL,FB
        MORE PL,I
INSI1:  CALL POLL
        COPY QL,FA              ; from here?
        STC CNT,#0
INSI2:  GET QL
        CALL INSIUP
        STA T
        LDA PL
        ADD CNT
        STA T2
        LDA PH
        ADC #0
        STA M1
        LDA T2
        LDM M1
        LMPA
        CALL INSIUP
        XOR T
        JNZ INSI4
        INC QL
        JNZ INSI3
        INC QH
INSI3:  INC CNT
        XOR FA+2
        JNZ INSI2
INSI5:  LDA I
        ADD #1
        JMP INSI9
INSI4:  INC I
        INC PL
        JNZ INSI6
        INC PH
INSI6:  DEC T3
        JNZ INSI1
INSI0:  LDA #0
INSI9:  RET INSIDE
; ---- A is made a capital, if CRIT says so
        LOOSE
INSIUP: STA CH
        LDA CRIT
        JZ  INSIU1
        LDA CH
        CALL UPPER
INSIU1: LDA CH
        RET INSIUP

        LOOSE
ARGYMD: LDA #0
        CALL ARGI
        CALL DAYYMD
        JZ  FNNUM
        RET ARGYMD

; ============================================================
;  Powers
; ============================================================
; ---- V = V divided by A
        LOOSE
BYA:    STA T3
        CALL VTOW
        LDA T3
        CALL ATOV
        CALL FDIV
        RET BYA
; ---- V = W to the power V. If V is whole that is done by multiplying: x, x^2, x^4, x^8 ... of those the ones that the bits of V ask for. If not,
;      it is e to the power V ln W, and that is the formula _W. So this does what a call of _W would do, and EVAL goes on from there
        LOOSE
POWER:  LDA #S5
        CALL SLV
        CALL VTOW/WTOV
        LDA #S4
        CALL SLV
        LDA #S5
        CALL LDV
        LDA FA
        AND #$80
        STA POWS
        XORS FA
        CALL VTOW
        CALL FLOOR
        CALL FCMP
        XOR #2
        JNZ POWE5
        CALL VTON
        JZ  POWE5
        COPY POWN,N0
        LDA #1
        CALL ATOV
        LDA #S5                 ; S5: what comes out
        CALL SLV
POWE2:  LDA POWN+1
        ADD #0
        SHR A
        STA POWN+1
        LDA POWN
        SHR A
        STA POWN
        JNC POWE3
        LDA #S4
        CALL LDW
        LDA #S5
        CALL LDV
        CALL FMUL
        LDA VT
        JNZ POWE9
        LDA #S5
        CALL SLV
POWE3:  LDA POWN
        OR  POWN+1
        JZ  POWE4
        LDA #S4
        CALL LDV
        CALL VTOW
        CALL FMUL
        LDA VT
        JNZ POWE9
        LDA #S4
        CALL SLV
        JMP POWE2
POWE4:  LDA #1                  ; below 0: 1 by that
        CALL ATOV
        CALL VTOW
        LDA #S5
        CALL LDV
        LDA POWS
        JZ  POWE9
        CALL FDIV
        JMP POWE9
POWE5:  LDA VSP                 ; its two arguments, as EVCALL has them
        STA ARG
        LDA #S4
        CALL LDV
        CALL VPUSH
        LDA #S5
        CALL LDV
        CALL VPUSH
        STC QL,#<W_LINE,#>W_LINE
        JMP EVBOD0
POWE9:  RET POWER
