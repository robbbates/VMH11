; ============================================================
;  EVAL: work out a formula
; ============================================================
;
; It goes through the text once, from left to right, and two stacks keep what has to wait: VSTK the values, and OSTK what is to be done with them.
; In 2+3*4 the + has to wait, for * comes first. So:
;
;   - A value comes: it is V.
;   - A sign comes, as + or *: first do all that waits and binds as much or more. Then V goes to VSTK and the sign to OSTK.
;   - At the end do all that still waits.
;
; A ( or a function waits on OSTK too, and nothing in front of it is done before its ) has come. The code of a sign says how much it binds: its first
; digit. $10 to $16 = < > and so on ($10, and 1 for less, 2 for the same, 4 for more), $20 &, $30 + $31 -, $40 * $41 /, $4F ^, $60 a minus
; before a number. (A ^ lets another one behind it go first: 2^3^2 is 2^(3^2), as in Google Sheets. So it asks for $50, and is a little less itself.) The codes below $10 are not signs:
BPAR    = 1             ; a (
BFN     = 2             ; a function: below it on OSTK where its first argument is in VSTK, and where its program is (two)
BUSER   = 3             ; a function of FUNCTION.TXT, whose arguments are coming: the same, and where its line is
BBODY   = 4             ; its formula is being worked out: below it all that is wanted to go on behind it afterwards
;
; A = 0: it looks at a cell that is not worked out yet. RECALC comes back to it later. All that waits here is just forgotten.
        LOOSE
EVAL:   STC VSP,#0,#0           ; (and OSP)
        STC UARG,#0,#0          ; (and UEND)
        STC KIND,#0             ; (NUMIN: a comma ends a number)
; ---- a value is wanted
EVX:    CALL ESKIP
        SUB #'0'
        JC  EVX1
        SUB #10
        JC  EVNUM
EVX1:   STC XI,#T_X
        JMP EVDO
        PLACE
EVNEG:  LDA #$60
        CALL OPUSH
        JMP EVPLUS
        PLACE
EVPLUS: CALL ENEXT
        JMP EVX
        PLACE
EVPAR:  LDA #BPAR
        CALL OPUSH
        CALL ENEXT
        JMP EVX
        PLACE
EVNUM:  STC VK,#0
        CALL NUMIN
        JZ  EVBAD
        STC VK,#NOLOOK
        JMP EVOP
        PLACE
EVREF:  LDA #<E_REF             ; #REF! was left there when a row was taken out. All of the formula is that then
        JMP EVERR
        PLACE
EVBAD:  LDA #<E_SYN             ; it cannot be read
EVERR:  CALL ERRV
        LDA #1
        JMP EVRET
        PLACE
EVTEXT: CALL ENEXT              ; a text: V says where it stands in the formula. It is not copied
        STC VT,#1,#NOLOOK
        COPY FA,EL
        STC FA+2,#0
EVTEX1: CALL POLL
        CALL EPEEK
        JZ  EVBAD
        CALL ENEXT
        LDA CH
        XOR #'"'
        JZ  EVOP
        INC FA+2
        JMP EVTEX1
; ---- a letter: a cell, a function, TRUE or FALSE, or what a function of the user's was given
        PLACE
EVNAME: CALL PREF
        JNZ EVCELL
        STC NAMN,#NAMB          ; no cell. Collect the name
EVNAM1: CALL EPEEK
        CALL WORDCH
        JZ  EVNAM2
        LDA CH
        CALL UPPER
        LML NAMN,#ROWBUF
        STA M+
        CALL ENEXT
        INC NAMN
        XOR #NAMB+15
        JNZ EVNAM1
        JMP EVBAD
EVNAM2: LDA NAMN
        XOR #NAMB
        JZ  EVBAD
        LDA #0
        LML NAMN,#ROWBUF
        STA M+
        CALL ESKIP
        XOR #'('
        JZ  EVFUN
        LDA UEND                ; inside a function of the user's: is it the name of an argument?
        JZ  EVNAM5
        COPY QL,DFL
        CALL QWORD              ; (past the function's own name)
        LDA UARG
        STA T3
EVNAM3: CALL QWORD
        JZ  EVNAM4
        LDA T3
        ADD #10
        STA T3
        LDA CH                  ; (what stood behind it: a comma, or the end)
        XOR #','
        JZ  EVNAM3
        JMP EVNAM5
EVNAM4: LDA T3
        SUB UEND
        JNC EVNA                ; (it was called with too few)
        LDA T3
        STA T
        STC T2,#VSTK
        CALL LOADV
        JMP EVOP
EVNAM5: LDM QL
        STI #<T_TRUE
        STI #ERRS
        CALL NAMEQ
        JZ  EVTRUE
        STC QL,#<T_FALSE
        CALL NAMEQ
        JZ  EVFALS
        LDA #<E_NAME
        JMP EVERR
        LOOSE
EVNA:   LDA #<E_NA
        JMP EVERR
        LOOSE
EVTRUE: LDA #1
        CALL BOOLV
        JMP EVOP
        LOOSE
EVFALS: LDA #0
        CALL BOOLV
        JMP EVOP
; ---- is the name in NAMB the text at Q, up to its 0? A = 0: yes
        LOOSE
NAMEQ:  CALL POLL
        STC YI,#NAMB
NAMEQ1: GET QL
        LML YI,#ROWBUF
        XOR M+
        JNZ NAMEQ9
        GET QL
        JZ  NAMEQ9
        INC YI
        INC QL
        JNZ NAMEQ1
        INC QH
        JMP NAMEQ1
NAMEQ9: RET NAMEQ
; ---- a line of FUNCTION.TXT: hold the name in NAMB against the word at Q, and go past that. CH = what stands behind the word, and Q is behind
;      that. A = 0: they are the same
        LOOSE
QWORD:  CALL POLL
        STC YI,#NAMB
        STC T2,#0
QWORD1: GET QL
        STA CH
        INC QL
        JNZ QWORD2
        INC QH
QWORD2: LDA CH
        XOR #' '
        JZ  QWORD1
        CALL WORDCH
        JZ  QWORD3
        LDA CH
        CALL UPPER
        LML YI,#ROWBUF
        XOR M+
        ORS T2
        LDA YI                  ; (a word can be longer than NAMB)
        XOR #NAMB+15
        JZ  QWORD1
        INC YI
        JMP QWORD1
QWORD3: LML YI,#ROWBUF
        LDA M+
        OR  T2
        RET QWORD
; ---- a cell, or a block of them
        LOOSE
EVCELL: LDA CH
        XOR #':'
        JZ  EVBLOC
        LDA RC
        STA CC
        COPY RWL,RRL
        CALL CELLAT
        JZ  EVEMPT
        CALL CELLV
        JNZ EVOP
        JMP EVLATE
        LOOSE
EVEMPT: CALL ZEROV
        STC VT,#4
        JMP EVOP
        LOOSE
EVBLOC: CALL ENEXT              ; V = the corners: row, column, row, column
        COPY FB,RRL
        LDA RC
        STA FB+2
        CALL PREF
        JZ  EVREF               ; (A1:#REF!)
        STC VT,#3,#NOLOOK
        COPY FA+3,RRL
        LDA RC
        STA FA+5
        COPY FA,FB
        LDA FB+2
        STA FA+2
        LDA FA                  ; A:A is all rows
        OR  FA+1
        JNZ EVBLO1
        INC FA
EVBLO1: LDA FA+3
        OR  FA+4
        JNZ EVOP
        STC FA+3,#<MOST,#>MOST
        JMP EVOP
        LOOSE
EVLATE: LDA #0
EVRET:  RET EVAL

; ---- V is there: what comes behind it?
        LOOSE
EVOP:   CALL POLL
        CALL ESKIP
        JZ  EVEND
        STC XI,#T_OP
        JMP EVDO
EVDO:   CALL FINDK
        LML XI,#TABS
        WAYS EV*
        DISP                    ; (MAR is at the third byte then)
; ---- Which entry of a table in page TABS is for CH? An entry is three bytes: the character, the byte that DISP jumps by, and one that
;      is for the program there. An entry with a 0 ends the table, and is for all the others. XI = its second byte
        LOOSE
FINDK:  LML XI,#TABS
        LDA M+
        JZ  FINDK1
        XOR CH
        JZ  FINDK1
        LDA #3
        ADDS XI
        JMP FINDK
FINDK1: INC XI
        RET FINDK
; ---- A sign. What waits and binds as much is done first, and only then does E move on: for POWER may start a formula in the middle of this, and when
;      that is done, all goes on from EVOP, at this sign
        PLACE
EVCMP:  LDA M+                  ; < = > and two of them together
        STA OPN
        LDA #$10
        CALL REDUCE
        CALL ENEXT
        CALL EPEEK
        XOR #'='
        JZ  EVCMP2
        LDA CH
        XOR #'>'
        JNZ EVSIG1
        LDA #4
        JMP EVCMP3
EVCMP2: LDA #2
EVCMP3: ORS OPN
        CALL ENEXT
        JMP EVSIG1
        PLACE
EVSIGN: LDA M+
        STA OPN
        ADD #1                  ; ($4F asks for $50. For all others this changes nothing)
        AND #$F0
        CALL REDUCE
        CALL ENEXT
EVSIG1: LDA OPN                 ; V waits. It is made what the sign wants
        SUB #$30
        JC  EVSIG2
        CALL VNUM
        JMP EVSIG3
EVSIG2: ADD #$10
        JNC EVSIG3
        CALL VPLAIN
EVSIG3: CALL VPUSH
        LDA OPN
        CALL OPUSH
        JMP EVX
        PLACE
EVPCT:  CALL ENEXT
        CALL VNUM
        LDA VT
        JNZ EVOP
        CALL VPCT
        JMP EVOP
; ---- a comma: V is one argument
        PLACE
EVCOMM: LDA #$10
        CALL REDUCE
        JZ  EVBAD
        CALL ENEXT
        LDA CH
        SUB #BFN
        JC  EVBAD
        SUB #2
        JNC EVBAD
        CALL VPUSH
        JMP EVX
; ---- a ) where a value should be: PI()
        PLACE
EVNONE: LDA OSP
        JZ  EVBAD
        SUB #1
        LML A,#OSTK
        LDA M+
        STA CH
        SUB #BFN
        JC  EVBAD
        SUB #2
        JNC EVBAD
        CALL ENEXT
        JMP EVCAL1
; ---- a ): do what waits up to its (
        PLACE
EVCLOS: LDA #$10
        CALL REDUCE
        JZ  EVBAD
        CALL ENEXT
        LDA CH
        XOR #BPAR
        JNZ EVCALL
        DEC OSP
        JMP EVOP
EVCALL: LDA CH
        XOR #BBODY
        JZ  EVBAD
        CALL VPUSH              ; the last argument
EVCAL1: LDA CH
        STA T3
        DEC OSP
        CALL OPOP
        STA ARG                 ; where the first one is
        LDA T3
        XOR #BUSER
        JZ  EVBODY
        CALL OPOP               ; and off to the function's program: see functions.asm. It ends with a jump to FNEND, with what comes out in V
        STA IPL
        CALL OPOP
        STA IPH
        WITHIN ARGV,ARGN,ARGI,ARGT,ARGYMD,SLV,LDV,LDW,SAVEV,ZEROV,VTOW,ATOV,VTON,LOOK,FDIV,FMUL,FSUB,BOOLV,TXTKEEP,ITSET,LOOKUP
        WITHIN UNPK,RNDD,PACK,FLOOR,INSIDE,JOIN,UPPER,PNEXT,VTEXT,BYA,POLL,NEXTBY
        WITHIN AGG1,SIF5,FNN,FNNA,FNNUM,FNERR,FNCELL,FNREF,FNEMPT,FNEND
        JMP NEXT
        LOOSE
FNEND:  CALL POLL
        LDA ARG
        STA VSP
        JMP EVOP
; ---- a function of FUNCTION.TXT. Its formula is worked out like any other, and what is wanted afterwards goes to OSTK
        LOOSE
EVBODY: CALL OPOP
        STA QH
        CALL OPOP
        STA QL
EVBOD0: COPY EVRL,EL
        STC XI,#UARG            ; (six cells: UARG, UEND, DF, EVR)
EVBOD2: LML XI
        LDA M+
        CALL OPUSH
        INC XI
        XOR #UARG+6
        JNZ EVBOD2
        LDA #BBODY
        CALL OPUSH
        COPY DFL,QL
        COPY EL,QL
        LDA ARG
        STA UARG
        LDA VSP
        STA UEND
EVBOD1: CALL EPEEK              ; its formula is behind the =
        JZ  EVBAD
        CALL ENEXT
        LDA CH
        XOR #'='
        JNZ EVBOD1
        JMP EVX
; ---- the end of the text: of the user's function, or of the whole formula
        PLACE
EVEND:  LDA #$10
        CALL REDUCE
        JZ  EVDONE
        LDA CH
        XOR #BBODY
        JNZ EVBAD               ; a ( is still open
        DEC OSP
        LDA UARG
        STA VSP
        STC XI,#UARG+5
EVEND1: CALL OPOP
        STA (XI)
        DEC XI
        XOR #UARG-1
        JNZ EVEND1
        COPY EL,EVRL
        JMP EVOP
EVDONE: LDA VT
        XOR #4
        JNZ EVDON1
        CALL ZEROV              ; =A1, and that is empty: 0
EVDON1: LDA VT
        XOR #3
        JNZ EVDON2
        LDA #<E_VAL             ; a block is no value
        CALL ERRV
EVDON2: LDA #1
        JMP EVRET
; ---- a name and a (. Look it up among the ROM's functions, and then in FUNCTION.TXT
        LOOSE
EVFUN:  CALL ENEXT
        LDM QL
        STI #<FNT
        STI #>FNT
EVFUN1: GET QL                  ; where its program is
        JZ  EVFUN4
        STA FNB
        INC QL                  ; (in RAM all these names are in one page)
        LMPA
        STA FNB+1
        INC QL
        JNZ EVFUN2
        INC QH
EVFUN2: CALL NAMEQ
        JNZ EVFUN3
        LDA FNB
        CALL OPUSH
        LDA FNB+1
        CALL OPUSH
        LDA VSP
        CALL OPUSH
        LDA #BFN
        CALL OPUSH
        JMP EVX
EVFUN3: GET QL                  ; not this one: on to behind its 0
        STA CH
        INC QL
        JNZ EVFN3A
        INC QH
EVFN3A: LDA CH
        JNZ EVFUN3
        JMP EVFUN1
EVFUN4: LDM FB
        STI #<FUNS
        STI #>FUNS
EVFUN5: LDA FB                ; the lines of FUNCTION.TXT: each has its length before it, and a 0 behind the last one
        LDM FB+1
        LMPA
        JZ  EVFUN6
        STA T3
        COPY QL,FB
        INC QL
        JNZ EVFN5A
        INC QH
EVFN5A: CALL QWORD
        JNZ EVFN5B
        LDA CH
        XOR #'('
        JZ  EVFUN7
EVFN5B: MORE FB,T3
        JMP EVFUN5
EVFUN6: LDA #<E_NAME
        JMP EVERR
EVFUN7: MORE FB,#1
        LDA FB
        CALL OPUSH
        LDA FB+1
        CALL OPUSH
        LDA VSP
        CALL OPUSH
        LDA #BUSER
        CALL OPUSH
        JMP EVX

; ---- E goes past blanks. A and CH = what stands there
        LOOSE
ESKIP:  CALL EPEEK
        XOR #' '
        JNZ ESKIP1
        CALL ENEXT
        JMP ESKIP
ESKIP1: LDA CH
        RET ESKIP
; ---- the two stacks. If one is full, the formula is too deep: a function that uses itself ends so
        LOOSE
OPUSH:  LML OSP,#OSTK
        STA M+
        INC OSP
        XOR #250
        JZ  EVBAD
        RET OPUSH
        LOOSE
OPOP:   DEC OSP
        LML OSP,#OSTK
        LDA M+
        RET OPOP
        LOOSE
VPUSH:  LDA VSP
        SUB #240
        JNC EVBAD
        LDA VSP
        STA T
        STC T2,#VSTK
        CALL SAVEV
        LDA T
        STA VSP
        RET VPUSH
; ---- W = the value that waited last
        LOOSE
WPOP:   LDA VSP
        SUB #10
        STA VSP
        STA T
        STC T2,#VSTK
        CALL LOADV/LOADW
        RET WPOP
; ---- Do all that waits and binds as much as A or more. CH = what is on top of OSTK then, and A = OSP: 0 if nothing is there
        LOOSE
REDUCE: STA PREC
REDU1:  LDA OSP
        JZ  REDU9
        SUB #1
        LML A,#OSTK
        LDA M+
        STA CH
        SUB PREC
        LDA OSP
        JC  REDU9
        DEC OSP
        CALL DOSIGN
        JMP REDU1
REDU9:  RET REDUCE
; ---- V = W and V, by the sign in CH
        LOOSE
DOSIGN: LDA CH
        STA SGN
        SUB #$30
        JC  DOSI1
        CALL VNUM
        LDA SGN
        XOR #$60
        JZ  DOMIN
        JMP DOSI2
DOSI1:  LDA SGN
        XOR #$20
        JNZ DOSI2
        CALL VPLAIN
DOSI2:  CALL WPOP
        LDA VT                  ; an error stays one, and the first one counts
        STA CNT
        LDA WT
        XOR #2
        JNZ DOSI3
        CALL VTOW/WTOV
        JMP DOSI9
DOSI3:  LDA CNT
        XOR #2
        JZ  DOSI9
        LDA SGN
        SUB #$20
        JC  DOCOMP
        JZ  DOJOIN
        LDA SGN
        XOR #$4F
        JZ  DOPOW
        LDA SGN
        XOR #$41
        JNZ DOSI5
        LDA VK                  ; money by money is a number, and so is a date less a date
        XOR WK
        AND #MONEY+DATE
        JNZ DOSI4
        LDA VK
        AND #MONEY+DATE
        JZ  DOSI4
        STC VK,#NOLOOK
        STC WK,#NOLOOK
DOSI4:  CALL LOOK
        CALL FDIV
        JMP DOSI9
DOSI5:  LDA SGN
        XOR #$40
        JZ  DOSI6
        LDA SGN
        XOR #$31
        JNZ DOSI7
        LDA VK
        AND WK
        AND #DATE
        JZ  DOSI8
        STC VK,#NOLOOK
        STC WK,#NOLOOK
DOSI8:  CALL LOOK
        CALL FSUB
        JMP DOSI9
DOSI7:  CALL LOOK
        CALL FSUB/FADD
        JMP DOSI9
DOSI6:  CALL LOOK
        CALL FMUL
        JMP DOSI9
DOMIN:  LDA VT
        JNZ DOSI9
        LDA FA
        JZ  DOSI9
        XOR #$80
        STA FA
        JMP DOSI9
DOPOW:  CALL POWER
        JMP DOSI9
DOJOIN: CALL JOIN
        JMP DOSI9
DOCOMP: CALL COMPV              ; A = 1, 2 or 4: does the sign have it?
        AND SGN
        CALL BOOLV
DOSI9:  RET DOSIGN

; ---- hold W against V, numbers or texts. A = 1: W is less, 2: the same, 4: more. A number is less than any text, and an empty cell is 0 or an empty text
        LOOSE
COMPV:  LDA WT
        XOR #4
        JNZ COMPV1
        LDA VT
        STA WT
        XOR #1
        JZ  COMPV1
        STC WT,#0
COMPV1: LDA VT
        XOR #4
        JNZ COMPV2
        LDA WT
        STA VT
COMPV2: LDA WT
        XOR VT
        JZ  COMPV4
        LDA WT
        JZ  COMPV3
        LDA #4
        JMP COMPV9
COMPV3: LDA #1
        JMP COMPV9
COMPV4: LDA VT
        JNZ COMPV5
        CALL FCMP
        JMP COMPV9
COMPV5: CALL TCMP
COMPV9: RET COMPV
; ---- the same for two texts. Capitals or not is the same
        LOOSE
TCMP:   COPY PL,FB
        COPY QL,FA
        STC I,#0
TCMP1:  LDA I
        XOR FB+2
        JZ  TCMP4               ; W has ended
        LDA I
        XOR FA+2
        JZ  TCMP6               ; V has, and W has not: W is more
        GET QL
        CALL UPPER
        STA T
        GET PL
        CALL UPPER
        SUB T
        JC  TCMP5
        JNZ TCMP6
        INC I
        INC PL
        JNZ TCMP2
        INC PH
TCMP2:  INC QL
        JNZ TCMP1
        INC QH
        JMP TCMP1
TCMP4:  LDA I
        XOR FA+2
        JNZ TCMP5
        LDA #2
        JMP TCMP9
TCMP5:  LDA #1
        JMP TCMP9
TCMP6:  LDA #4
TCMP9:  RET TCMP

; ---- V gets the look of a sum of W and V. A look's high half is the greater the more it says: a date, money, percent, nothing. The one that says
;      more counts, with its decimals. If they say the same, the more decimals of the two. A sum has commas if one of them has, and money always has
        LOOSE
LOOK:   LDA WK
        AND #$10
        OR  VK
        STA VK
        AND #$10
        OR  WK
        STA WK
        AND #$E0
        STA T
        LDA VK
        AND #$E0
        SUB T
        JC  LOOK2               ; W's
        JNZ LOOK9               ; V's
        LDA WK
        AND #15
        STA T
        XOR #15
        JZ  LOOK9               ; W has none
        LDA VK
        AND #15
        XOR #15
        JZ  LOOK2
        LDA VK
        AND #15
        SUB T
        JNC LOOK9
LOOK2:  LDA WK
        STA VK
LOOK9:  LDA VK
        AND #$E0
        XOR #$40
        JNZ LOOK7
        LDA VK
        OR  #$10
        STA VK
LOOK7:  LDA VK                  ; 5 and $5 and 12% say nothing about decimals, and 2.5 does not either. 2.50 does
        AND #15
        SUB #2
        JNC LOOK8
        LDA VK
        OR  #15
        STA VK
LOOK8:  RET LOOK

; ---- V = what the cell at P holds. A = 0: a formula that is not worked out yet
        LOOSE
CELLV:  CALL POLL
        GET PL
        STA CH
        JN  CELLV0
        COPY QL,PL
        MORE QL,#2              ; Q = where its look is, or its text, or what came out
        LDA CH
        AND #NUM
        JNZ CELLV2
        LDA CH
        AND #FORM
        JNZ CELLV3
        STC VT,#1,#NOLOOK       ; a text: only where it is
        COPY FA,QL
        CALL CELLLN
        STA FA+2
        JMP CELLV9
CELLV2: CALL CELLLN             ; a number: its zeros come back
        STA CNT
        CALL ZEROV
        STC XI,#VK
        JMP CELLV4
CELLV3: STC XI,#VT              ; a formula: ten bytes
        STC CNT,#10
CELLV4: GET QL
        STA (XI)
        INC QL
        JNZ CELLV5
        INC QH
CELLV5: INC XI
        DEC CNT
        JNZ CELLV4
        JMP CELLV9
CELLV0: LDA #0
        JMP CELLVX
CELLV9: LDA #1
CELLVX: RET CELLV
; ---- A = how many bytes the cell at P has behind its first two
        LOOSE
CELLLN: LDA PL
        ADD #1
        STA T
        LDA PH
        ADC #0
        STA T2
        LDA T
        LDM T2
        LMPA
        RET CELLLN

; ---- make V a number: a text that is one, an empty cell, TRUE. An error stays
        LOOSE
VNUM:   LDA VT
        JZ  VNUM9
        XOR #2
        JZ  VNUM9
        LDA VT
        XOR #4
        JZ  VNUM2
        LDA VT
        XOR #1
        JNZ VNUM0
        LDA FA+2                ; (an empty text is 0, as an empty cell is)
        JZ  VNUM2
        CALL TXTNUM
        JNZ VNUM9               ; (its look may be TRUE's too)
VNUM0:  LDA #<E_VAL
        CALL ERRV
        JMP VNUM9
VNUM2:  CALL ZEROV
VNUM9:  LDA VK                  ; TRUE is a plain 1 from here on
        AND #$F0
        XOR #BOOL
        JNZ VNUMX
        STC VK,#NOLOOK
VNUMX:  RET VNUM
; ---- V is a text: the number that is written there. A = 0: there is none. The text goes to NB for it, with a 0 behind it
        LOOSE
TXTNUM: LDA FA+2
        JZ  TXTN9
        SUB #40
        JNC TXTN0
        COPY QL,FA
        STC YI,#NB
TXTN1:  GET QL
        LML YI,#ROWBUF
        STA M+
        INC QL
        JNZ TXTN2
        INC QH
TXTN2:  INC YI
        DEC FA+2
        JNZ TXTN1
        LDA #0
        LML YI,#ROWBUF
        STA M+
        COPY FB+4,EL            ; (W is free: it comes off its stack later)
        STC EL,#NB,#ROWBUF
        CALL READV
        COPY EL,FB+4
        LDA KIND
        XOR #1
        JNZ TXTN0
        STC KIND,#0
        LDA #1
        JMP TXTN9
TXTN0:  STC KIND,#0
        LDA #0
TXTN9:  RET TXTNUM
; ---- make V a text for &: a number without its look, so $1,234.50 is 1234.5 and a date is its days. Google Sheets does so
        LOOSE
VPLAIN: LDA VT
        JNZ VPLAI1
        LDA VK
        AND #$F0
        XOR #BOOL
        JZ  VPLAI1
        STC VK,#NOLOOK
VPLAI1: CALL VTEXT
        RET VPLAIN
; ---- make V a text, as it is shown
        LOOSE
VTEXT:  LDA VT
        JZ  VTEX1
        XOR #4
        JNZ VTEX9               ; (it is one already, or an error)
        STC VT,#1
        STC FA+2,#0
        JMP VTEX9
VTEX1:  CALL NUMOUT/NUMALL
        COPY FA,QL
        LDA SLN
        STA FA+2
        STC VT,#1,#NOLOOK
        STC FB+2,#0             ; (and it is copied from NB to where it may stay: behind nothing)
        STC WT,#1
        CALL JOIN
VTEX9:  RET VTEXT
; ---- V = W and then V: a new text, at the upper end of the heap. STP goes down by its length
        LOOSE
JOIN:   LDA FB+2
        ADD FA+2
        JC  JOIN0               ; more than 255 letters
        STA T3
        LDA STPL
        SUB T3
        STA STPL
        LDA STPH
        SBB #0
        STA STPH
        SUB HTH                 ; (a page has to be left)
        JCZ JOIN0
        XOR #1
        JZ  JOIN0
        COPY N0,STPL
        COPY PL,FB
        LDA FB+2
        CALL JOINP
        COPY PL,FA
        LDA FA+2
        CALL JOINP
        COPY FA,STPL
        LDA T3
        STA FA+2
        JMP JOIN9
JOIN0:  LDA #<E_VAL
        CALL ERRV
JOIN9:  RET JOIN
; ---- A bytes go from P to N
        LOOSE
JOINP:  STA CNT
        JZ  JOINP9
JOINP1: CALL POLL
        GET PL
        STA CH
        LDA N1
        LML N0,#PARK
        STA M+
        LDA CH
        LML N0,#PARK
        LMH M+
        STA M+
        INC PL
        JNZ JOINP2
        INC PH
JOINP2: INC N0
        JNZ JOINP3
        INC N1
JOINP3: DEC CNT
        JNZ JOINP1
JOINP9: RET JOINP
