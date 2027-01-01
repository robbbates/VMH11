; ============================================================
;  The sum that is typed
; ============================================================
;
; 2+3*4 is 14: the 2+ has to wait until 3*4 is done. What waits is in the YARD, 16 bytes for each, the last one on top. When a + comes, everything in the yard
; that goes before a + is done first. When a parenthesis opens, it goes into the yard too, and nothing below it can be done until it closes. This is called a shunting yard.
; In each place of the yard:
;
;       0       its rank. 1: a parenthesis, or a function that has one. 3 to 8 and 10: two numbers. 9: a minus that is only a sign
;       1       what is to be done: a label that begins with E_
;       2       where in the text the left number begins
;       3       and where its own name does
;       4-13    the left number
;       14      what RED and
;       15      BRK said of the left number
;
; X is the number at the right of all that. What a key may do depends on what came before it: STATE.
;
;       EMPTY   a number is expected: at the very beginning, behind a + or behind a parenthesis. X is the last one there was
;       TYPING  a number is being typed. It is the end of the text, from OPST on. X does not have it yet: ENDNUM brings it there
;       READY   a number is there, whole: behind a parenthesis that closes, behind pi, or behind a + 's right number when the next key has come
;       RESULT  behind =. A + goes on from it, with Ans. A digit begins a new sum
;       SETTLED there is a number, but if a digit comes it begins a new sum: after STO
;       BARE    the same, and there is no text for it: when another layout has brought it
;
; In RPN nothing ever waits. There STATE is TYPING, or anything else.
;
; The text of the sum is in page TXT, and TE is how long it is. Every key that changes the sum changes its text too. Two cells say when the text of X would want
; parentheses, so that it always says what the calculator does:
;
;       RED     not 0: X came out of a sum without parentheses, and this is the rank of what was done last. 2+3 is 5, with the rank of +
;       BRK     1: a name stands behind it, as in 5^2. Another ^ has to have parentheses before it: (5^2)^3

; ---- What does this key do? Its line of page ONES, or of page TWOS, goes to OPP and OPR, and its name to NAME
        LOOSE
TAKE1:  STC QH,#ONES
        LDA HYP                 ; (HYP changes those that stand before O_SQRT: then the next line is the right one)
        JZ  TAKEOP
        LDA KOP
        SUB #O_SQRT
        JNC TAKEOP
NEXTOP: STC HYP,#0
        LDA KOP
        STA QL
NEXTO1: NXA QL                  ; the line ends with a 0
        JNZ NEXTO1
        INC QL
        STA KOP
        JMP TAKEOP
TAKE2:  STC QH,#TWOS
        LDA HYP
        JZ  TAKEOP
        LDA KOP
        XOR #O_DMS
        JZ  NEXTOP
TAKEOP: LDA KOP
        STA QL
        GET QL
        STA OPP
        NXA QL
        STA OPR
        STC YI,#NAME
TAKEO1: NXA QL
        STA T
        STA (YI)
        INC YI
        LDA T
        JNZ TAKEO1
        RET TAKE1

; ---- Do it: V = what OPP makes of V, or of W and V. It is a jump to a place, and each of those comes back to DONE.
;      Then the answer is made tidy (TIDY), or in PRO as short as a number is there
        LOOSE
EVAL:   CALL POLL
        STC SECF,#0
        LDM OPP
        WAYS E_*
        DISP
        LOOSE
DONE:   LDA LAY
        XOR #4
        JZ  DONE4
        CALL TIDY
        JMP DONE9
DONE4:  CALL CUT
DONE9:  RET EVAL

; ---- Whatever waits on top of the yard is done, and leaves it. X = the answer
        LOOSE
REDUCE: CALL POPY
        CALL LOADV4/LOADW4           ; W = the left number
        VX
        CALL EVAL
        XV
        LDA OPR
        STA RED
        RET REDUCE
; ---- The top leaves the yard. XI = where it is there, OPR its rank, OPP what it does, and OPST where the text of what it works on begins
        LOOSE
POPY:   LDA YSP
        SUB #16
        STA YSP
        STA XI
        LML XI,#YARD
        LDA M+
        STA OPR
        LML XI,#YARD
        INM
        LDA M+
        STA OPP
        LDA XI
        ADD #3
        LML A,#YARD
        LDA M+
        STA WRAP                ; (where its own name begins)
        LDA OPR
        XOR #1
        JZ  POPY1
        LDA OPR
        XOR #9
        JZ  POPY1
        LDA XI
        ADD #2
        LML A,#YARD
        LDA M+
        JMP POPY2
POPY1:  LDA WRAP
POPY2:  STA OPST
        RET POPY
; ---- W = the number at XI in the yard. LOADV4: V = it
        LOOSE
LOADV4: STC YI,#FA
        JMP LOAD4
LOADW4: STC YI,#FB              ; (CALL LOADV4/LOADW4)
LOAD4:  STC CY,#TENTHS-SIZE
LOAD4A: LDA XI
        ADD #4
        LML A,#YARD
        LDA M+
        STA (YI)
        INC XI
        INC YI
        INC CY
        JNZ LOAD4A
        RET LOADV4
; ---- X and what is to be done to it go into the yard: OPP and OPR. Its name begins at the end of the text
        LOOSE
PUSHY:  LDA YSP
        STA YI
        XOR #$F0
        JZ  TOODEEP
        LDA OPR
        CALL PUT4
        LDA OPP
        CALL PUT4
        LDA OPST
        CALL PUT4
        LDA TE
        CALL PUT4
        STC XI,#X
PUSHY1: LML XI,#KEEP
        LDA M+
        CALL PUT4
        INC XI
        XOR #X+SIZE
        JNZ PUSHY1
        LDA RED
        CALL PUT4
        LDA BRK
        CALL PUT4
        LDA #16
        ADDS YSP
        STC STATE,#EMPTY
        RET PUSHY
        LOOSE
PUT4:   LML YI,#YARD
        STA M+
        INC YI
        RET PUT4
        LOOSE
TOODEEP: LDA #M_DEEP
        JMP FAIL
; ---- A = the rank of what is on top of the yard. 0: the yard is empty
        LOOSE
TOPR:   LDA YSP
        JZ  TOPR9
        SUB #16
        LML A,#YARD
        LDA M+
TOPR9:  RET TOPR

; ---- A sign was typed, and now it is to be another one: 5 + and then *. The top leaves the yard and the text, and all is as it was before. That is for what has a left
;      number, or is only a sign. (A 2 + 3 + is 5 + already, and stays so. If a * comes now it says (2+3)*, for that is what it does: see RED)
        LOOSE
UNDO:   CALL POPY
        LDA WRAP
        STA TE
        LDA OPR
        XOR #9
        JZ  UNDO9               ; (a sign had nothing at its left)
        LDA XI
        ADD #14
        LML A,#YARD
        LDA M+
        STA RED
        LDA XI
        ADD #15
        LML A,#YARD
        LDA M+
        STA BRK
        CALL LOADV4
        LDA LAY                 ; (in PRO the numbers may have become shorter since it went there)
        XOR #4
        JNZ UNDO8
        CALL CUT
UNDO8:  XV
        STC STATE,#READY
UNDO9:  RET UNDO

; ============================================================
;  The text
; ============================================================
; ---- the letter in A is put at its end
        LOOSE
PUTC:   LML TE,#TXT
        STA M+
        INC TE
        RET PUTC
; ---- NAME is put there
        LOOSE
PUTNAM: STC XI,#NAME
PUTNA1: LML XI
        LDA M+
        JZ  PUTNA9
        CALL PUTC
        INC XI
        JMP PUTNA1
PUTNA9: RET PUTNAM
; ---- the same, and if it is a word, as nCr or >P, with a blank before it and behind it
        LOOSE
PUTOP:  LDA NAME
        SUB #'>'                ; (+ - * / come before the > in the ASCII, and the letters behind it)
        JC  PUTOP1
        XOR #'^'-'>'
        JZ  PUTOP1
        LDA #' '
        CALL PUTC
        CALL PUTNAM
        LDA #' '
        CALL PUTC
        JMP PUTOP9
PUTOP1: CALL PUTNAM
PUTOP9: RET PUTOP
; ---- the letter in A goes into it at WRAP, and WRAP stands behind it then
        LOOSE
INSERT: STA D1
        LDA TE
        STA XI
INSER1: LDA XI                  ; from the end on, each goes up by one
        XOR WRAP
        JZ  INSER2
        LDA XI
        SUB #1
        LML A,#TXT
        LDA M+
        LML XI,#TXT
        STA M+
        DEC XI
        JMP INSER1
INSER2: LDA D1
        LML XI,#TXT
        STA M+
        INC TE
        INC WRAP
        RET INSERT
; ---- A letters go out of it at WRAP
        LOOSE
CUTOUT: STA D1
        LDA WRAP
        STA YI
CUTOU1: LDA YI
        ADD D1
        XOR TE
        JZ  CUTOU2
        XOR TE                  ; (that undoes the XOR)
        LML A,#TXT
        LDA M+
        LML YI,#TXT
        STA M+
        INC YI
        JMP CUTOU1
CUTOU2: LDA YI
        STA TE
        RET CUTOUT
; ---- X's text gets parentheses
        LOOSE
BRACK:  LDA OPST
        STA WRAP
        LDA #'('
        CALL INSERT
        LDA #')'
        CALL PUTC
        STC BRK,#0
        STC RED,#0
        RET BRACK
; ---- the same, if it wants them before a ^ or a ! comes: (-2)^2, (5^2)^3
        LOOSE
POWBR:  LDA BRK
        JNZ POWBR1
        LML OPST,#TXT
        LDA M+
        XOR #'-'
        JNZ POWBR9
POWBR1: CALL BRACK
POWBR9: RET POWBR
; ---- A long column of numbers would fill the page. So if there are 200 letters, the first 100 go, and .. stands for them. All that looks into the text has to be told
        LOOSE
TRIM:   LDA TE
        SUB #200
        JC  TRIM9
        STC WRAP,#2
        LDA #98
        CALL CUTOUT
        LML #0,#TXT
        STI #'.'
        STI #'.'
        LDA OPST
        CALL LESS98
        STA OPST
        LDA YSP
TRIM1:  JZ  TRIM9
        SUB #16
        STA D2
        ADD #2                  ; (where the left number begins, and where the name does)
        STA XI
        LML XI,#YARD
        LDA M+
        CALL LESS98
        LML XI,#YARD
        STA M+
        INC XI
        LML XI,#YARD
        LDA M+
        CALL LESS98
        LML XI,#YARD
        STA M+
        LDA D2
        JMP TRIM1
TRIM9:  RET TRIM
        LOOSE
LESS98: SUB #100
        JNC LESS91
        LDA #0                  ; (that is gone: 2)
LESS91: ADD #2
        RET LESS98

; ============================================================
;  What the keys do to a sum with parentheses, and in PRO. What they do in RPN stands at the end
; ============================================================
; ---- A number is there, or a name, and has to stand for itself: X gets a text if it has none. READY afterwards, unless a number is still expected (EMPTY)
        LOOSE
ENDED:  CALL ENDNUM
        LDA STATE
        XOR #RESULT
        JNZ ENDED1
        CALL FLUSH
        STC TE,#0
        STC OPST,#0
        STC BRK,#0
        STC RED,#0
        LDA #'A'
        CALL PUTC
        LDA #'n'
        CALL PUTC
        LDA #'s'
        CALL PUTC
        JMP ENDED8
ENDED1: LDA STATE
        XOR #SETTLED
        JZ  ENDED8
        LDA STATE
        XOR #BARE
        JNZ ENDED9
        CALL FLUSH
        STC TE,#0
        CALL PUTX
ENDED8: STC STATE,#READY
ENDED9: RET ENDED
; ---- X as it is shown becomes the end of the text
        LOOSE
PUTX:   LDA TE
        STA OPST
        STC BRK,#0
        STC RED,#0
        CALL WRITEX
        LDA NBS
        STA XI
PUTX1:  LDA NBL
        JZ  PUTX9
        LML XI,#ROWBUF
        LDA M+
        CALL PUTC
        INC XI
        DEC NBL
        JMP PUTX1
PUTX9:  RET PUTX
; ---- Something begins that is a number by itself: a digit, pi, a function or a parenthesis. Behind a number that is there this is a new sum, or if a sum is under way it is multiplied:
;      2 pi, 3 (4+5)
        LOOSE
BEGINO: CALL ENDNUM
        CALL TRIM
        LDA STATE
        JZ  BEGIN8
        XOR #READY
        JZ  BEGIN1
        CALL NEWSUM
        JMP BEGIN8
BEGIN1: CALL KEEPOP             ; (what the key wants to do waits until the * is in the yard)
        LDA #O_MUL
        STA KOP
        CALL TAKE1/TAKE2
        CALL TWO
        CALL KEEPOP/BACKOP
BEGIN8: LDA TE
        STA OPST
        STC BRK,#0
        STC RED,#0
        RET BEGINO
        LOOSE
KEEPOP: LDA KOP
        STA KOP3
        JMP KEEPO9
BACKOP: LDA KOP3                ; (CALL KEEPOP/BACKOP)
        STA KOP
KEEPO9: RET KEEPOP
; ---- All that was typed is gone
        LOOSE
NEWSUM: CALL FLUSH
        STC YSP,#0
        STC TE,#0
        STC OPST,#0
        STC STATE,#EMPTY
        RET NEWSUM

; ---- A sign between two numbers: OPP, OPR and NAME
        LOOSE
TWO:    CALL ENDED
TWO1:   LDA STATE
        JNZ TWO4
        CALL TOPR               ; no number is there. What is on top of the yard?
        JZ  TWO2
        XOR #1
        JZ  TWO9                ; a parenthesis: this key does nothing
        CALL KEEPRK             ; another sign: this one comes in its place
        CALL UNDO
        CALL KEEPRK/BACKRK
        JMP TWO1
TWO2:   STC TE,#0               ; nothing at all: it goes on from the 0 that is shown
        CALL PUTX
TWO4:   LDA RED                 ; does the text want parentheses?
        JZ  TWO5
        SUB OPR
        JNC TWO5
        CALL BRACK
TWO5:   LDA OPR
        XOR #10
        JNZ TWO6
        CALL POWBR
TWO6:   CALL TOPR               ; what goes before this sign is done now. ^ and root are done from the right to the left, so one ^ leaves another
        JZ  TWO8
        SUB OPR
        JC  TWO8
        JNZ TWO7
        LDA OPR
        XOR #10
        JZ  TWO8
TWO7:   CALL KEEPRK
        CALL REDUCE
        CALL KEEPRK/BACKRK
        JMP TWO6
TWO8:   CALL PUSHY
        CALL PUTOP
TWO9:   RET TWO
        LOOSE
KEEPRK: LDA OPP
        STA OPP3
        LDA OPR
        STA OPR3
        JMP KEEPR9
BACKRK: LDA OPP3
        STA OPP
        LDA OPR3
        STA OPR
KEEPR9: RET KEEPRK
; ---- A minus where a number is expected is the sign of that number. A second one takes it away again
        LOOSE
MINUSK: CALL TOPR
        XOR #9
        JNZ MINUS1
        CALL UNDO
        JMP MINUS9
MINUS1: LDA #O_MINUS
        STA KOP
        CALL TAKE1/TAKE2
        LDA TE
        STA OPST
        CALL PUSHY
        CALL PUTNAM
MINUS9: RET MINUSK
; ---- A function or a parenthesis opens
        LOOSE
OPENF:  CALL BEGINO
        CALL TAKE1
        CALL PUTFUN
        JMP OPENF9
OPENB:  CALL BEGINO             ; (CALL OPENF/OPENB)
        STC OPP,#@E_NONE,#1     ; (and OPR)
        STC NAME,#0
        CALL PUTFUN
OPENF9: RET OPENF
        LOOSE
PUTFUN: CALL PUSHY
        CALL PUTNAM
        LDA #'('
        CALL PUTC
        RET PUTFUN
; ---- The last parenthesis that is open closes. If there is none, or nothing in it, the key does nothing
        LOOSE
CLOSEB: CALL ENDNUM
        LDA STATE
        XOR #READY
        JNZ CLOSE9
        LDA YSP
CLOSE1: JZ  CLOSE9              ; look for one
        SUB #16
        STA XI
        LML XI,#YARD
        LDA M+
        XOR #1
        JZ  CLOSE2
        LDA XI
        JMP CLOSE1
CLOSE2: CALL CLOSE1B
CLOSE9: RET CLOSEB
        LOOSE
CLOSE1B: CALL TOPR
        XOR #1
        JZ  CLOSE3
        CALL REDUCE
        JMP CLOSE1B
CLOSE3: LDA #')'
        CALL PUTC
        CALL REDUCE
        STC RED,#0
        STC BRK,#0
        LDA OPP                 ; (10^(2) and then ^3 has to be (10^(2))^3)
        XOR #@E_TEN
        JZ  CLOSE4
        LDA OPP
        XOR #@E_EXP
        JNZ CLOSE5
CLOSE4: STC BRK,#1
CLOSE5: RET CLOSE1B
; ---- Everything is done. A parenthesis that is still open is closed, and a sign with nothing behind it goes. A = 0: there was nothing to do
        LOOSE
FINISH: CALL ENDED
FINIS1: LDA YSP
        JZ  FINIS5
        LDA STATE
        JNZ FINIS3
        CALL TOPR
        XOR #1
        JZ  FINIS2
        CALL UNDO
        JMP FINIS1
FINIS2: CALL POPY               ; a parenthesis with nothing in it
        LDA WRAP
        STA TE
        JMP FINIS1
FINIS3: CALL TOPR
        XOR #1
        JZ  FINIS4
        CALL REDUCE
        JMP FINIS1
FINIS4: CALL CLOSE1B
        JMP FINIS1
FINIS5: LDA STATE
        RET FINISH

; ---- Something is done to X at once: x^2, %, Rnd
        LOOSE
NOW:    CALL TRIM
        CALL ENDED
        LDA STATE
        JNZ NOW1
        CALL PUTX               ; 3 + and then x^2: it takes the number that is shown
NOW1:   CALL TAKE1/TAKE2
        LDA #K_ONE              ; (for %: W. Else nobody looks at it)
        CALL LOADV/LOADW
        LDA OPP
        XOR #@E_PCT
        JNZ NOW3
        CALL TOPR               ; 200 + 5%: that is 5% of 200. Anywhere else 5% is 0.05
        XOR #6
        JNZ NOW3
        LDA YSP
        SUB #16
        STA XI
        CALL LOADV4/LOADW4
NOW3:   LDA OPR
        XOR #1
        JZ  NOW5
        CALL POWBR
        CALL PUTNAM
        STC BRK,#1
        JMP NOW8
NOW5:   LDA OPST                ; the name goes before it, with a parenthesis
        STA WRAP
        STC XI2,#NAME
NOW6:   LML XI2
        LDA M+
        JZ  NOW7
        CALL INSERT
        INC XI2
        JMP NOW6
NOW7:   LDA #'('
        CALL INSERT
        LDA #')'
        CALL PUTC
        STC BRK,#0
NOW8:   STC STATE,#READY
        VX
        CALL EVAL
        XV
        RET NOW

; ============================================================
;  RPN. The stack is X, Y, Z and T, four slots in page KEEP
; ============================================================
; ---- All go up by one: T is lost, and X stays as it is. DROP: all go down by one, and X = Y
        LOOSE
LIFTUP: STC XI,#TT-1            ; (from the last byte of Z to the first of X)
LIFT1:  LML XI,#KEEP
        LDA M+
        STA T
        LDA XI
        ADD #SIZE
        LML A,#KEEP
        STA T2
        LDA T
        LML T2,#KEEP
        STA M+
        DEC XI
        XOR #X-1
        JNZ LIFT1
        RET LIFTUP
        LOOSE
DROP:   STC XI,#Y
        JMP DROP1
DROPY:  STC XI,#Z               ; (CALL DROP/DROPY: only Y = Z and Z = T)
DROP1:  LML XI,#KEEP
        LDA M+
        STA T
        LDA XI
        SUB #SIZE
        STA T2
        LDA T
        LML T2,#KEEP
        STA M+
        INC XI
        XOR #TT+SIZE
        JNZ DROP1
        RET DROP
; ---- A new number comes: the others make room, if they have to
        LOOSE
ROOM:   CALL ENDNUM
        LDA LIFT
        JZ  ROOM1
        CALL LIFTUP
ROOM1:  STC LIFT,#1
        RET ROOM
