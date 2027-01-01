; ============================================================
;  The numbers
; ============================================================
;
; They are the spreadsheet's (banks/workshop/sheet/numbers.asm), two digits of 100 longer. A number is decimal: ND DIGITS OF BASE 100, each 0 to 99,
; so two decimal digits in a byte, and before them one byte with the sign and the power. ND is 9, so that is ten bytes.
;
;       FA      bit 7: the number is below 0. The other seven: the power P, of 100, and 64 more
;       FA+1    d1, and there is a point behind it: d1 . d2 d3 ... d9, times 100 to the power P
;       ...     d1 is never 0. Only the number 0 has it so, and all of its bytes are 0
;       FA+ND   d9
;
; So 1234.5 is 12 . 34 50, times 100 to the 1st: $41, 12, 34, 50, 0 ... And 0.1 is 10, times 100 to the power -1: $3F, 10.
;
; WHY DECIMAL? 0.1 has no end in binary, as a third has none in decimal. So 0.1 + 0.2 is not quite 0.3 there. Here it is.
; WHY TWO DIGITS IN A BYTE, AND NOT IN FOUR BITS EACH? Then the ALU would have to correct each half. This way it adds two bytes, and
; if the sum is 100 or more, that is a carry.
; WHY NINE OF THEM? They are 17 decimal digits, or 18, for d1 may be 7 as well as 70. Twelve are shown. The other five are what a sine may lose on
; the way without anybody seeing it.
;
; The powers go from 100^-63 to 100^63, which is 1E-126 to 1E126. What a person sees ends at 1E-99 and 1E99 (CHECK), so a sum may pass that on its way.
;
; What comes out of a sum has one digit more behind the nine, the guard FAG. FROUND puts d1 where it belongs, and rounds by the guard: from 50 on up.
;
; V is the number at FA, and W the one at FB. Every other number waits in a SLOT: ten bytes of page NUMS (constants, and what a function puts aside),
; or of page KEEP (what the calculator remembers: X, Y, Z, T, M, Ans ...).

; ---- V = the slot at A in page NUMS. LOADVK: in page KEEP. LOADW and LOADWK: W = it
        LOOSE
LOADV:  STA XI
        STC YI,#FA
LOADN:  STC CY,#TENTHS-SIZE
LOAD1:  LML XI,#NUMS
        LDA M+
        STA (YI)
        INC XI
        INC YI
        INC CY
        JNZ LOAD1
        CALL POLL               ; (every function comes by here every few thousand steps, so none of them has to think of keys)
        RET LOADV
LOADW:  STA XI                  ; (CALL LOADV/LOADW)
        STC YI,#FB
        JMP LOADN
LOADVK: STA XI                  ; (CALL LOADV/LOADVK)
        STC YI,#FA
LOADK:  STC CY,#TENTHS-SIZE
LOAD2:  LML XI,#KEEP
        LDA M+
        STA (YI)
        INC XI
        INC YI
        INC CY
        JNZ LOAD2
        RET LOADV
LOADWK: STA XI                  ; (CALL LOADV/LOADWK)
        STC YI,#FB
        JMP LOADK
; ---- the slot at A in page NUMS = V. SAVEVK: in page KEEP
        LOOSE
SAVEV:  STA XI
        STC YI,#FA
SAVE1:  LML YI
        LDA M+
        LML XI,#NUMS
        STA M+
        INC XI
        INC YI
        XOR #FA+SIZE
        JNZ SAVE1
        RET SAVEV
SAVEVK: STA XI                  ; (CALL SAVEV/SAVEVK)
        STC YI,#FA
SAVE2:  LML YI
        LDA M+
        LML XI,#KEEP
        STA M+
        INC XI
        INC YI
        XOR #FA+SIZE
        JNZ SAVE2
        RET SAVEV
; ---- W = V
        LOOSE
VTOW:   STC XI,#FA
        STC YI,#FB
VTOW1:  LML XI
        LDA M+
        STA (YI)
        INC YI
        INC XI
        XOR #FA+SIZE
        JNZ VTOW1
        RET VTOW
; ---- V = the whole number in A, 0 to 99. (ZEROV: 0)
        LOOSE
SMALL:  JZ  ZEROV
        STA T
        CALL ZERO
        LDA T
        STA FA+1
        STC FA,#64
        JMP SMALL9
ZEROV:  CALL ZERO               ; (CALL SMALL/ZEROV)
SMALL9: RET SMALL
        LOOSE
ZERO:   STC XI,#FA
ZERO1:  LDA #0
        STA (XI)
        INC XI
        XOR #FAG+1
        JNZ ZERO1
        RET ZERO
; ---- -V. (0 has no sign)
        LOOSE
FNEG:   LDA FA
        JZ  FNEG9
        XOR #$80
        STA FA
FNEG9:  RET FNEG
; ---- |V|. A = its power and 64
        LOOSE
FABS:   LDA FA
        AND #$7F
        STA FA
        RET FABS

; ---- V = W - V, and V = W + V
        LOOSE
FSUB:   LDA FA
        JZ  FADD
        XOR #$80
        STA FA
FADD:   LDA FB                  ; (CALL FSUB/FADD)
        JZ  FADD9               ; W is 0
        LDA FA
        JNZ FADD1
        STC XI,#FB              ; V is 0: it becomes W
        STC YI,#FA
FADD0:  LML XI
        LDA M+
        STA (YI)
        INC XI
        INC YI
        XOR #FA+SIZE
        JNZ FADD0
        JMP FADD9
FADD1:  LDA FB                  ; the one with the greater power is wanted in V
        AND #$7F
        STA T
        LDA FA
        AND #$7F
        STA FX
        SUB T
        JNC FADD3
        STC XI,#FA              ; they change places
        STC YI,#FB
FADD2:  LML XI
        LDA M+
        STA T
        LML YI
        LDA M+
        STA (XI)
        LDA T
        STA (YI)
        INC XI
        INC YI
        XOR #FB+SIZE
        JNZ FADD2
        JMP FADD1
FADD3:  STA T                   ; T = how many digits W has to move down
        SUB #SIZE
        JNC FADD9               ; it is too small to matter
        STC FAG,#0
        STC FBG,#0
        STC XI,#FAG             ; W is not moved. Its digit T places further up is taken
        LDA #FBG
        SUB T
        STA YI
        LDA FA
        AND #$80
        STA FS
        XOR FB
        JN  FADD7               ; one is above 0 and one below
; the same sign: add, from the last digit to the first. The jumps and counts of this loop leave the carry alone
        LDA #0
        ADD A                   ; (the carry is 0)
FADD4:  LML YI
        LDA M+
        LML XI
        ADC M+                  ; up to 199, so now the carry is 0
        ADD #156                ; is it 100 or more? Then this goes past 255: the carry is 1, and A has 100 less
        JC  FADD5
        SUB #156                ; no: as it was, and the carry is 0
FADD5:  STA (XI)
        DEC XI
        DEC YI
        XOR #FB
        JNZ FADD4
        JNC FADD8
FADD6:  LDA XI                  ; the carry goes up through what W had no digits for
        XOR #FA
        JZ  FADDUP
        LML XI
        INC M+
        XOR #100
        JNZ FADD8
        STA (XI)
        DEC XI
        JMP FADD6
FADDUP: STC XI,#FAG             ; and out at the top: all move down by one, and d1 is 1
FADDU1: LDA XI
        SUB #1
        LML A
        LDA M+
        STA (XI)
        DEC XI
        XOR #FA+1
        JNZ FADDU1
        STC FA+1,#1
        INC FX
        JMP FADD8
; one is below 0: take the digits of W from those of V
FADD7:  LDA #0
        ADD A
FSUB4:  LML XI
        LDA M+
        LML YI
        SBB M+
        JNC FSUB5
        ADD #100                ; it had to borrow: 100 more. (That goes past 255, so the carry is still 1: just as it should be)
FSUB5:  STA (XI)
        DEC XI
        DEC YI
        XOR #FB
        JNZ FSUB4
        JNC FADD8
FSUB6:  LDA XI
        XOR #FA
        JZ  FSUB7
        LML XI
        LDA M+
        JNZ FSUB6A
        LDA #99                 ; from 0 nothing can be taken: 99, and borrow from the next
        STA (XI)
        DEC XI
        JMP FSUB6
FSUB6A: SUB #1
        STA (XI)
        JMP FADD8
FSUB7:  LDA FS                  ; W was the greater one: what is there is 100...0 too much. So take it from 0, and turn the sign
        XOR #$80
        STA FS
        STC XI,#FAG
        LDA #0
        ADD A
FSUB8:  LDA #0
        LML XI
        SBB M+
        JNC FSUB9
        ADD #100
FSUB9:  STA (XI)
        DEC XI
        XOR #FA
        JNZ FSUB8
FADD8:  CALL FROUND
FADD9:  RET FSUB

; ---- FA+1 to FAG are the digits, FX the power and FS the sign. Make a number of them
        LOOSE
FROUND: CALL POLL
        STC CNT,#TENTHS-SIZE
FROU1:  LDA FA+1                ; d1 must not be 0
        JNZ FROU3
        STC XI,#FA+1            ; all move up by one
        STC YI,#FA+2
FROU2:  LML YI
        LDA M+
        STA (XI)
        INC XI
        INC YI
        XOR #FAG+1
        JNZ FROU2
        STC FAG,#0
        DEC FX
        INC CNT
        JNZ FROU1
        STC FA,#0               ; there was nothing but zeros
        JMP FROU9
FROU3:  LDA FAG
        SUB #50
        JC  FROU5
        STC XI,#FA+ND           ; up by one
FROU4:  LML XI
        INC M+
        XOR #100
        JNZ FROU5
        STA (XI)
        DEC XI
        XOR #FA
        JNZ FROU4
        STC FA+1,#1             ; (they were all 99)
        INC FX
FROU5:  STC FAG,#0
        LDA FX                  ; the power has to be 1 to 127
        JZ  FROU6
        JNN FROU8
        SUB #192
        JC  TOOBIG              ; 128 to 191: too big
FROU6:  CALL ZERO               ; 0, or 192 to 255, which is below 0: so small that it is 0
        JMP FROU9
FROU8:  OR  FS
        STA FA
FROU9:  RET FROUND

; ---- V = W times V
;
; As on paper: a row for each digit of W, and the rows are added up. A row would be up to 99 times V, and to add V 99 times is slow. So first V is made 2, 4, 8,
; 16, 32 and 64 times: DOUBLE does that. Then a digit is seven questions: is there a 64 in it? A 32? ... It starts with the last digit of W. Before each
; row what is there, RM, moves down by one digit, and what falls out behind RM+SIZE is not wanted: it can only be less than half of the last digit that counts.
        LOOSE
FMUL:   LDA FA
        JZ  FMUL9
        LDA FB
        JZ  FMULZ
        AND #$7F
        STA T
        LDA FA
        AND #$7F
        ADD T
        SUB #64
        STA FX
        CALL DOUBLE
        STC T3,#FB+ND           ; T3: which digit of W
FMUL1:  CALL POLL
        STC XI,#RM+SIZE
FMUL2:  LDA XI
        SUB #1
        LML A
        LDA M+
        STA (XI)
        DEC XI
        XOR #RM
        JNZ FMUL2
        STC RM,#0
        STC T2,#<DM             ; T2: which row of DM
        LML T3
        LDA M+
FMUL3:  JZ  FMUL6
        ADD #0                  ; its lowest bit: does this row go in?
        SHR A
        STA D2
        JNC FMUL5
        LDA T2
        ADD #ND
        STA YI
        STC XI,#RM+ND
        LDA #0
        ADD A                   ; (the carry is 0. The jumps and counts of this loop leave it alone)
FMUL4:  LML YI,#>DM
        LDA M+
        LML XI
        ADC M+                  ; (this is explained at FADD4)
        ADD #156
        JC  FMUL4A
        SUB #156
FMUL4A: STA (XI)
        DEC YI
        DEC XI
        XOR #RM-1
        JNZ FMUL4
FMUL5:  LDA #16
        ADDS T2
        LDA D2
        JMP FMUL3
FMUL6:  DEC T3
        XOR #FB
        JNZ FMUL1
        STC YI,#RM              ; nine digits and the guard, from the first that is not 0
        LDA RM
        JZ  FMUL7
        INC FX
        JMP FMUL8
FMUL7:  INC YI
FMUL8:  CALL FTAKE
        JMP FMUL9
FMULZ:  CALL ZERO
FMUL9:  RET FMUL
; ---- nine digits and the guard go from YI on to FA+1 and up, and are rounded
        LOOSE
FTAKE:  STC XI,#FA+1
FTAKE1: LML YI
        LDA M+
        STA (XI)
        INC YI
        INC XI
        XOR #FAG+1
        JNZ FTAKE1
        CALL FROUND
        RET FTAKE
; ---- For FMUL and FDIV. FS = the sign, RM and QD are all 0, and DM = V, V 2 times, 4 times ... 64 times: seven rows of a 0 and nine digits, and each row
;      begins 16 bytes behind the one before. V is gone afterwards
        LOOSE
DOUBLE: LDA FA
        XOR FB
        AND #$80
        STA FS
        STC XI,#RM
DOUBL1: LDA #0
        STA (XI)
        INC XI
        XOR #QD+ND+2
        JNZ DOUBL1
        STC FA,#0               ; row 0: V itself, with a 0 before it
        STC XI,#FA
        STC YI,#<DM
DOUBL2: LML XI
        LDA M+
        LML YI,#>DM
        STA M+
        INC XI
        INC YI
        XOR #<DM+SIZE
        JNZ DOUBL2
        STC YI,#<DM+ND          ; each further row is the one before and itself
        STC XI,#<DM+16+ND
DOUBL3: LDA #0
        ADD A
DOUBL4: LML YI,#>DM
        LDA M+
        LML YI,#>DM
        ADC M+
        ADD #156                ; (this is explained at FADD4)
        JC  DOUBL5
        SUB #156
DOUBL5: LML XI,#>DM
        STA M+
        DEC XI
        DEC YI
        AND #15
        XOR #15                 ; (a row begins where the last four bits are 0)
        JNZ DOUBL4
        LDA #17+ND              ; from before this row's first digit to the last one of the next row
        ADDS YI
        LDA #17+ND
        ADDS XI
        XOR #<DM+112+ND
        JNZ DOUBL3
        RET DOUBLE

; ---- V = W divided by V
;
; As on paper again. What is left, RM, starts as W. For each digit of the answer, take away V as often as it goes: 64 times, if that goes, then 32 times,
; and so on. The digit is the sum of those that did.
        LOOSE
FDIV:   LDA FA
        JZ  BYZERO
        LDA FB
        JZ  FDIVZ
        AND #$7F
        STA T
        LDA FA
        AND #$7F
        STA T2
        LDA T
        SUB T2
        ADD #64
        STA FX
        STC DCNT,#ND+2          ; so many digits are enough, also if the first is 0
        CALL DIGITS
        STC YI,#QD
        LDA QD
        JNZ FDIV2
        INC YI
        DEC FX
FDIV2:  CALL FTAKE
        JMP FDIV9
FDIVZ:  CALL ZERO
FDIV9:  RET FDIV
; ---- V = what is left of W when V has been taken away as often as it goes. It has the sign of W. QLAST = the last digit, of 100, of how often that was.
;
; This is the same division, but it stops at the point. Nothing is rounded, so it is exact, however great W is: 1E99 mod 7 is right too. That is what makes the
; sine of a great angle right.
        LOOSE
FMOD:   LDA FA
        JZ  BYZERO
        STC QLAST,#0
        LDA FB
        AND #$7F
        STA T
        CALL FABS
        STA FXM                 ; what is left has the power of V
        LDA T
        SUB FXM
        JC  FMODW               ; W has a smaller power: it is what is left. (And so if W is 0)
        ADD #1
        STA DCNT                ; so many digits stand before the point
        LDA FB
        AND #$80
        STA FSM
        CALL DIGITS
        LML T3
        LDA M+
        STA QLAST
        LDA FXM
        STA FX
        LDA FSM
        STA FS
        STC YI,#RM+1
        CALL FTAKE
        JMP FMOD9
FMODW:  STC XI,#FB
        STC YI,#FA
FMODW1: LML XI
        LDA M+
        STA (YI)
        INC XI
        INC YI
        XOR #FA+SIZE
        JNZ FMODW1
FMOD9:  RET FMOD
; ---- DCNT digits of W divided by V go to QD and up. (If there are too many, those further on all go to its last cell.) T3 = where the last one is, and RM+1 on = what is left
        LOOSE
DIGITS: CALL DOUBLE
        STC XI,#RM+1            ; RM = 0 and the digits of W
        STC YI,#FB+1
DIGI1:  LML YI
        LDA M+
        STA (XI)
        INC XI
        INC YI
        XOR #FB+SIZE
        JNZ DIGI1
        STC T3,#QD              ; T3: where the next digit goes
DIGI2:  CALL POLL
        STC D1,#64              ; D1: how many times is asked for now. D2: the digit
        STC D2,#0
        STC T2,#<DM+96          ; T2: its row
DIGI3:  LDA T2                  ; is RM less than the row? Mostly the first digit that is not the same says so
        STA YI
        STC XI,#RM
DIGI4:  LML XI
        LDA M+
        LML YI,#>DM
        SUB M+
        JC  DIGI8               ; less
        JNZ DIGI5               ; more
        INC YI
        INC XI
        XOR #RM+SIZE
        JNZ DIGI4
DIGI5:  LDA D1                  ; it goes: take it away
        ADDS D2
        LDA T2
        ADD #ND
        STA YI
        STC XI,#RM+ND
        LDA #0
        ADD A
DIGI6:  LML XI
        LDA M+
        LML YI,#>DM
        SBB M+
        JNC DIGI7
        ADD #100
DIGI7:  STA (XI)
        DEC YI
        DEC XI
        XOR #RM-1
        JNZ DIGI6
DIGI8:  LDA T2
        SUB #16
        STA T2
        LDA D1
        SHR A                   ; (the carry is 0: T2 never goes below 0, for DM does not begin at the start of its page)
        STA D1
        JNZ DIGI3
        LDA D2
        STA (T3)
        DEC DCNT
        JZ  DIGI9
        STC XI,#RM              ; what is left counts 100 times as much for the next digit
DIGI8A: LDA XI
        ADD #1
        LML A
        LDA M+
        STA (XI)
        INC XI
        XOR #RM+ND
        JNZ DIGI8A
        STC RM+ND,#0
        LDA T3
        XOR #QD+ND+1
        JZ  DIGI2
        INC T3
        JMP DIGI2
DIGI9:  RET DIGITS

; ---- hold W against V. A = 1: W is less, 2: they are the same, 4: W is more
        LOOSE
FCMP:   LDA FB
        XOR FA
        JN  FCMP5               ; two signs
        STC XI,#FA              ; the same sign: the first byte that is different says it, for the power stands before the digits
        STC YI,#FB
FCMP1:  LML YI
        LDA M+
        LML XI
        SUB M+
        JNZ FCMP2
        INC YI
        INC XI
        XOR #FA+SIZE
        JNZ FCMP1
        LDA #2
        JMP FCMP9
FCMP2:  LDA #0                  ; the carry is 1 if W has the smaller one. Below 0 it is the other way round
        ADC A
        STA T
        LDA FA
        JNN FCMP3
        LDA T
        XOR #1
        STA T
FCMP3:  LDA T
        JNZ FCMP9
FCMP4:  LDA #4
        JMP FCMP9
FCMP5:  LDA FB
        JNN FCMP4
        LDA #1
FCMP9:  RET FCMP

; ---- V without what is behind its point
        LOOSE
FINT:   LDA FA
        AND #$7F
        SUB #64
        JC  FINT8               ; below 1
        SUB #ND-1
        JNC FINT9               ; it has nothing behind its point
        ADD #FA+ND+1            ; (that is the power, and FA+2: the first digit behind the point)
        STA XI
FINT1:  LDA #0
        STA (XI)
        INC XI
        XOR #FAG
        JNZ FINT1
        JMP FINT9
FINT8:  CALL ZERO
FINT9:  RET FINT
; ---- is V whole? A = 0: yes. V and W are as before
        LOOSE
WHOLE:  LDA FA
        JZ  WHOLE9
        AND #$7F
        SUB #64
        JC  WHOLE8
        SUB #ND-1
        JNC WHOLE7
        ADD #FA+ND+1            ; (see FINT)
        STA XI
        STC T,#0
WHOLE1: LML XI
        LDA M+
        ORS T
        INC XI
        XOR #FAG
        JNZ WHOLE1
        LDA T
        JMP WHOLE9
WHOLE7: LDA #0
        JMP WHOLE9
WHOLE8: LDA #1
WHOLE9: RET WHOLE

; ---- TIDY: a third times 3 is 0.999999999999999999 on paper too, if the third ends after 18 digits. A person wants 1, and wants that take away 1 to be 0. So
;      everything that is done to a number ends here. If its 8th digit of 100 is 0, or would be by rounding, then the 9th is taken for what was lost on the way, and
;      goes. That looks at 15 decimal digits, and only 12 are ever shown, so nobody can see that something is gone, only that something came out right.
;      And then: is it between 1E-99 and 1E100? Above is an error, and below is 0
        LOOSE
TIDY:   LDA FA+ND-1
        JZ  TIDY1
        XOR #99
        JNZ CHECK
        LDA FA+ND
        SUB #50
        JC  CHECK
        STC FA+ND,#99,#50       ; 99 99 and a guard of 50: so FROUND carries it up through both
        LDA FA
        AND #$80
        STA FS
        LDA FA
        AND #$7F
        STA FX
        CALL FROUND
        JMP CHECK
TIDY1:  LDA FA+ND
        SUB #50
        JNC CHECK
        STC FA+ND,#0
CHECK:  LDA FA                  ; (CALL TIDY/CHECK)
        JZ  TIDY9
        AND #$7F
        SUB #64+50
        JNC TOOBIG
        ADD #100                ; 1E-99 is 10 times 100 to the power -50
        JNC TIDY8
        JNZ TIDY9
        LDA FA+1
        SUB #10
        JNC TIDY9
TIDY8:  CALL ZERO
TIDY9:  RET TIDY

; ============================================================
;  Numbers and their digits
; ============================================================
; ---- DIG = the 18 digits of V, one to a cell, from DIG+1 on. DIG itself is 0, and three zeros follow. DX = what the digit in DIG+1
;      is worth: 0 for ones, 1 for tens, -1 for tenths. FS = the sign
        LOOSE
UNPK:   LDA FA
        AND #$80
        STA FS
        LDA FA
        AND #$7F
        JZ  UNPK0               ; (0)
        ADD A
        SUB #127
UNPK0:  STA DX
        STC DIG,#0
        STC XI,#FA+1
        STC YI,#DIG+1
UNPK1:  LML XI
        LDA M+
        STC T2,#0
UNPK2:  SUB #10
        JC  UNPK3
        STA T
        INC T2
        LDA T
        JMP UNPK2
UNPK3:  ADD #10
        STA T
        LDA T2
        STA (YI)
        INC YI
        LDA T
        STA (YI)
        INC YI
        INC XI
        XOR #FA+SIZE
        JNZ UNPK1
        STC DIG+1+2*ND,#0,#0
        STC DIG+3+2*ND,#0
        RET UNPK
; ---- and back: V = the digits in DIG
        LOOSE
PACK:   LDA DX                  ; the power of 100 is half of DX, and 64 more
        ADD #0                  ; (the carry is 0)
        XOR #$80
        SHR A
        STA FX
        STC YI,#DIG
        JNC PACK1               ; DX is odd: the first digit is a ten of d1. Else it is a one, and the 0 in DIG is the ten
        INC YI
PACK1:  STC XI,#FA+1
PACK2:  LML YI                  ; ten times the one digit, and the next
        LDA M+
        ADD A
        ADD A
        LML YI
        ADD M+
        ADD A
        ADD M+
        STA (XI)
        INC YI
        INC YI
        INC XI
        XOR #FAG+1
        JNZ PACK2
        CALL FROUND
        RET PACK
; ---- V is rounded to the 12 digits that are shown. They are in DIG afterwards, from DP on, and DX is what the first of them is worth
        LOOSE
ROUND:  CALL UNPK
        LDA #DIG+1              ; the first one may be a 0: 7 is 07
        STA DP
        LDA DIG+1
        JNZ ROUND1
        INC DP
        DEC DX
ROUND1: LDA DP
        ADD #SHOWN
        STA XI
        STA YI
        LML A
        LDA M+                  ; the first that is not shown
        SUB #5
        JC  ROUND4
ROUND2: DEC XI                  ; up by one
        LML XI
        INC M+
        XOR #10
        JNZ ROUND4
        STA (XI)
        LDA XI
        XOR DP
        JNZ ROUND2
        DEC DP                  ; 9.99 became 10.0: it has one digit more, and the cell before the first is there for that
        LML A
        STI #1
        INC DX
ROUND4: LDA #0                  ; and zeros behind it
        STA (YI)
        INC YI
        XOR #DIG+4+2*ND
        JNZ ROUND4
        RET ROUND
