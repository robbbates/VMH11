; ============================================================
;  The numbers
; ============================================================
;
; A number is eight bytes, and they are decimal: seven DIGITS OF BASE 100, each 0 to 99, so two decimal digits in a
; byte, and before them the sign and the power.
;
;       FA      bit 7: the number is below 0. The other seven: the power P, of 100, and 64 more
;       FA+1    d1, and there is a point behind it: d1 . d2 d3 d4 d5 d6 d7, times 100 to the power P
;       ...     d1 is never 0. Only the number 0 has it so, and all of its eight bytes are 0
;       FA+7    d7
;
; So 1234.5 is 12 . 34 50, times 100 to the 1st: $41, 12, 34, 50, 0, 0, 0, 0. And 0.1 is 10, times 100 to the power -1: $3F, 10.
;
; WHY SO, AND NOT IN BINARY? 0.1 has no end in binary, as a third has none in decimal: 0.33333. So 0.10 + 0.20 is not quite 0.30
; there. Here it is, and every sum of money is right to the cent, up to 13 digits.
; WHY TWO DIGITS IN A BYTE, AND NOT IN FOUR BITS EACH? Then the ALU would have to correct each half. This way it adds two bytes, and
; if the sum is 100 or more, that is a carry.
; Some numbers have 14 digits and some only 13, for d1 may be 7 as well as 70.
;
; What comes out of a sum has an eighth digit behind the seven, the guard FAG. FROUND puts d1 where it belongs, and rounds by the
; guard: from 50 on up.

; ---- moving values: ten cells of V or W, to and from anywhere in the first 16 pages.
;      SAVEV: V goes to page T2, from T on. LOADV and LOADW bring one back
        LOOSE
SAVEV:  STC XI,#VT
SAVEV1: LML XI
        LDA M+
        STA CY
        LDA T2                  ; (as in PUT: first the page goes to PARK)
        LML T,#PARK
        STA M+
        LDA CY
        LML T,#PARK
        LMH M+
        STA M+
        INC T
        INC XI
        XOR #VT+10
        JNZ SAVEV1
        RET SAVEV
        LOOSE
LOADV:  STC XI,#VT
        JMP LOAD1
LOADW:  STC XI,#WT              ; (CALL LOADV/LOADW)
LOAD1:  STC CY,#TENTHS-10
LOAD2:  LDA T
        LDM T2
        LMPA
        STA (XI)
        INC XI
        INC T
        INC CY
        JNZ LOAD2
        RET LOADV
; ---- W = V, and V = W
        LOOSE
VTOW:   STC XI,#VT
        STC YI,#WT
        JMP WTOV1
WTOV:   STC XI,#WT              ; (CALL VTOW/WTOV)
        STC YI,#VT
WTOV1:  STC CY,#TENTHS-10
WTOV2:  LML XI
        LDA M+
        STA (YI)
        INC XI
        INC YI
        INC CY
        JNZ WTOV2
        RET VTOW
; ---- V is the number 0, without a look
        LOOSE
ZEROV:  LDM VT
        STI #0
        STI #NOLOOK
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0                  ; (the guard)
        RET ZEROV
; ---- V is an error. A = which one
        LOOSE
ERRV:   STA FA
        STC VT,#2,#NOLOOK
        RET ERRV

; ---- V = W - V, and V = W + V
        LOOSE
FSUB:   LDA FA
        JZ  FADD
        XOR #$80
        STA FA
FADD:   LDA FB
        JZ  FADD9               ; W is 0
        LDA FA
        JNZ FADD1
        LDA VK                  ; V is 0: it becomes W, but for its look
        STA WK
        CALL VTOW/WTOV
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
        XOR #FB+8
        JNZ FADD2
        JMP FADD1
FADD3:  STA T                   ; T = how many digits W has to move down
        SUB #8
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
        ADD #156                ; (this is explained at FMUL4)
        JC  FADD5
        SUB #156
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
        STC CNT,#TENTHS-8
FROU1:  LDA FA+1                ; d1 must not be 0
        JNZ FROU3
        LDA FA+2
        STA FA+1
        LDA FA+3
        STA FA+2
        LDA FA+4
        STA FA+3
        LDA FA+5
        STA FA+4
        LDA FA+6
        STA FA+5
        LDA FA+7
        STA FA+6
        LDA FAG
        STA FA+7
        STC FAG,#0
        DEC FX
        INC CNT
        JNZ FROU1
        STC FA,#0               ; there was nothing but zeros
        JMP FROU9
FROU3:  LDA FAG
        SUB #50
        JC  FROU5
        STC XI,#FA+7            ; up by one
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
        JC  FROU7
FROU6:  LDA VK                  ; too small: 0
        STA T
        CALL ZEROV
        LDA T
        STA VK
        JMP FROU9
FROU7:  LDA #<E_NUM             ; too big
        CALL ERRV
        JMP FROU9
FROU8:  OR  FS
        STA FA
FROU9:  RET FROUND

; ---- V = W times V
;
; As on paper: a row for each digit of W, and the rows are added up. A row would be up to 99 times V, and to add V 99 times is slow. So first V is made 2, 4, 8,
; 16, 32 and 64 times: DOUBLE does that. Then a digit is seven questions: is there a 64 in it? A 32? ... It starts with the last digit of W. Before each
; row what is there, RM, moves down by one digit, and what falls out behind RM+8 is not wanted: it can only be less than half of the last digit that counts.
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
        STC T3,#FB+7            ; T3: which digit of W
FMUL1:  CALL POLL
        STC XI,#RM+8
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
        ADD #7
        STA YI
        STC XI,#RM+7
        LDA #0
        ADD A                   ; (the carry is 0. The jumps and counts of this loop leave it alone)
FMUL4:  LML YI,#>DM
        LDA M+
        LML XI
        ADC M+                  ; up to 199, so now the carry is 0
        ADD #156                ; is it 100 or more? Then this goes past 255: the carry is 1, and A has 100 less
        JC  FMUL4A
        SUB #156                ; no: as it was, and the carry is 0
FMUL4A: STA (XI)
        DEC YI
        DEC XI
        XOR #RM-1
        JNZ FMUL4
FMUL5:  LDA #8
        ADDS T2
        LDA D2
        JMP FMUL3
FMUL6:  DEC T3
        XOR #FB
        JNZ FMUL1
        STC YI,#RM              ; eight digits, from the first that is not 0
        LDA RM
        JZ  FMUL7
        INC FX
        JMP FMUL8
FMUL7:  INC YI
FMUL8:  CALL FTAKE
        JMP FMUL9
FMULZ:  LDA VK
        STA T
        CALL ZEROV
        LDA T
        STA VK
FMUL9:  RET FMUL
; ---- eight digits from YI on go to FA+1 and up, and are rounded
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
; ---- For FMUL and FDIV. FS = the sign, RM and QD are all 0, and DM = V, V 2 times, 4 times ... 64 times: seven rows of eight digits. V is gone afterwards
        LOOSE
DOUBLE: LDA FA
        XOR FB
        AND #$80
        STA FS
        STC XI,#RM
DOUBL1: LDA #0
        STA (XI)
        INC XI
        XOR #RM+18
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
        XOR #<DM+8
        JNZ DOUBL2
        STC YI,#<DM+7           ; each further row is the one before and itself
        STC XI,#<DM+15
DOUBL3: LDA #0
        ADD A
DOUBL4: LML YI,#>DM
        LDA M+
        LML YI,#>DM
        ADC M+
        ADD #156                ; (this is explained at FMUL4)
        JC  DOUBL5
        SUB #156
DOUBL5: LML XI,#>DM
        STA M+
        DEC XI
        DEC YI
        AND #7
        XOR #7                  ; (a row begins where the last three bits are 0)
        JNZ DOUBL4
        LDA #16
        ADDS YI
        LDA #16
        ADDS XI
        XOR #<DM+63
        JNZ DOUBL3
        RET DOUBLE

; ---- V = W divided by V
;
; As on paper again. What is left, RM, starts as W. For each digit of the answer, take away V as often as it goes: 64 times, if that goes, then 32 times,
; and so on. The digit is the sum of those that did.
        LOOSE
FDIV:   LDA FA
        JNZ FDIV1
        LDA #<E_DIV
        CALL ERRV
        JMP FDIV9
FDIV1:  LDA FB
        JZ  FMULZ1
        LDA FA
        AND #$7F
        STA T
        LDA FB
        AND #$7F
        SUB T
        ADD #64
        STA FX
        CALL DOUBLE
        STC XI,#RM+1            ; RM = 0 and the digits of W
        STC YI,#FB+1
FDIV6:  LML YI
        LDA M+
        STA (XI)
        INC XI
        INC YI
        XOR #FB+8
        JNZ FDIV6
        STC T3,#QD              ; T3: where the next digit goes
FDIV7:  CALL POLL
        STC D1,#64              ; D1: how many times is asked for now. D2: the digit
        STC D2,#0
        STC T2,#<DM+48          ; T2: its row
FDIV8:  LDA T2                  ; is RM less than the row? Mostly the first digit that is not the same says so
        STA YI
        STC XI,#RM
FDIV8A: LML XI
        LDA M+
        LML YI,#>DM
        SUB M+
        JC  FDIV8E              ; less
        JNZ FDIV8B              ; more
        INC YI
        INC XI
        XOR #RM+8
        JNZ FDIV8A
FDIV8B: LDA D1                  ; it goes: take it away
        ADDS D2
        LDA T2
        ADD #7
        STA YI
        STC XI,#RM+7
        LDA #0
        ADD A
FDIV8C: LML XI
        LDA M+
        LML YI,#>DM
        SBB M+
        JNC FDIV8D
        ADD #100
FDIV8D: STA (XI)
        DEC YI
        DEC XI
        XOR #RM-1
        JNZ FDIV8C
FDIV8E: LDA T2
        SUB #8
        STA T2
        LDA D1
        SHR A                   ; (the carry is 0: T2 never goes below 0)
        STA D1
        JNZ FDIV8
        LDA D2
        STA (T3)
        STC XI,#RM              ; what is left counts 100 times as much for the next digit
FDIV8F: LDA XI
        ADD #1
        LML A
        LDA M+
        STA (XI)
        INC XI
        XOR #RM+7
        JNZ FDIV8F
        STC RM+7,#0
        INC T3
        XOR #QD+9
        JNZ FDIV7
        STC YI,#QD              ; nine digits are more than enough if the first is not 0
        LDA QD
        JNZ FDIVA
        INC YI
        DEC FX
FDIVA:  CALL FTAKE
        JMP FDIV9
FMULZ1: LDA VK
        STA T
        CALL ZEROV
        LDA T
        STA VK
FDIV9:  RET FDIV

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
        XOR #FA+8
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

; ============================================================
;  Numbers and their digits
; ============================================================
; ---- DIG = the 14 digits of V, one to a cell, from DIG+1 on. DIG itself is 0, and three zeros follow. DX = what the digit in DIG+1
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
        XOR #FA+8
        JNZ UNPK1
        LDM DIG+15
        STI #0
        STI #0
        STI #0
        RET UNPK
; ---- and back: V = the digits in DIG. LOST is not 0 if there were more than fit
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
PACK3:  LDA YI
        XOR #DIG+18
        JZ  PACK4
        LML YI
        LDA M+
        ORS LOST
        INC YI
        JMP PACK3
PACK4:  LDA FAG
        ORS LOST
        STC VT,#0
        CALL FROUND
        RET PACK
; ---- round DIG to DN decimals
        LOOSE
RNDD:   LDA DX                  ; T = the last digit that stays
        ADD #1
        ADD DN
        STA T
        JN  RNDD5               ; none
        SUB #17
        JNC RNDD9               ; all
        LDA T
        ADD #DIG
        STA XI
        STA YI
        ADD #1
        LML A
        LDA M+
        SUB #5
        JC  RNDD4
RNDD3:  LML XI                  ; up by one. (DIG can be 1 after that)
        INC M+
        XOR #10
        JNZ RNDD4
        STA (XI)
        DEC XI
        JMP RNDD3
RNDD5:  STC YI,#DIG-1
RNDD4:  INC YI                  ; and zeros behind it
        XOR #DIG+18
        JZ  RNDD9
        LDA #0
        STA (YI)
        JMP RNDD4
RNDD9:  LDA DIG                 ; 99.9 became 100: it has one digit more
        JZ  RNDD10
        STC DIG,#0,#1
        INC DX
RNDD10: RET RNDD

; ============================================================
;  Reading a number
; ============================================================
; ---- The number that is written at E: digits, a point, more digits. V = it, DN = how many decimals it was written with.
;      E goes on to behind it, and CH is what stands there. A = 0: that is no number.
;      KIND = 0: it is in a formula. Else commas may stand before every third digit, and VK gets the look COMMA then
        LOOSE
NUMIN:  STC XI,#DIG
NUMI1:  LDA #0
        STA (XI)
        INC XI
        XOR #DIG+18
        JNZ NUMI1
        STC XI,#DIG+1           ; where the next digit goes
        STC DX,#$FF,#0          ; (and DN)
        STC LOST,#0
        STC T2,#0,#0            ; T2: how many digits, and T3: there was a point
        STC I,#0                ; I: how many since the last comma
NUMI2:  GET EL
        STA CH
        SUB #'0'
        JC  NUMI6
        SUB #10
        JNC NUMI6
        ADD #10
        STA T
        INC T2
        INC I
        LDA T3
        JNZ NUMI3
        LDA XI                  ; before the point: each one makes the first worth ten times as much. But zeros in front do not
        XOR #DIG+1
        OR  T
        JZ  NUMI5
        INC DX
        JMP NUMI4
NUMI3:  INC DN                  ; behind it: zeros in front make the first one worth less
        LDA XI
        XOR #DIG+1
        OR  T
        JNZ NUMI4
        DEC DX
        JMP NUMI5
NUMI4:  LDA XI
        XOR #DIG+17
        JNZ NUMI4A
        LDA T                   ; (no more room)
        ORS LOST
        JMP NUMI5
NUMI4A: LDA T
        STA (XI)
        INC XI
NUMI5:  CALL ENEXT
        JMP NUMI2
NUMI6:  LDA CH
        XOR #'.'
        JZ  NUMI7
        LDA CH
        XOR #','
        JZ  NUMI8
        JMP NUMI9
NUMI7:  LDA T3                  ; a point. (A second one ends it)
        JNZ NUMI9
        INC T3
        LDA VK                  ; are there three behind the last comma?
        AND #COMMA
        JZ  NUMI5
        LDA I
        XOR #3
        JNZ NUMIN0
        JMP NUMI5
NUMI8:  LDA KIND                ; a comma
        JZ  NUMI9
        LDA T3
        JNZ NUMI9
        LDA VK
        AND #COMMA
        JNZ NUMI8A
        LDA T2                  ; the first one: behind one to three digits
        JZ  NUMIN0
        SUB #4
        JNC NUMIN0
        LDA #COMMA
        ORS VK
        JMP NUMI8B
NUMI8A: LDA I
        XOR #3
        JNZ NUMIN0
NUMI8B: STC I,#0
        JMP NUMI5
NUMI9:  LDA T3
        JNZ NUMIE
        LDA VK
        AND #COMMA
        JZ  NUMIE
        LDA I
        XOR #3
        JNZ NUMIN0
NUMIE:  LDA T2
        JZ  NUMIN9
        STC FS,#0
        CALL PACK
        LDA #1
        JMP NUMIN9
NUMIN0: LDA #0
NUMIN9: RET NUMIN
; ---- E moves on by one
        LOOSE
ENEXT:  INC EL
        JNZ ENEXT1
        INC EH
ENEXT1: RET ENEXT

; ---- What is the text at E, which ends with a 0? KIND = 1 and V: a number, with the look that it was typed in. Else KIND = 2.
;      These are numbers: 5  -5.25  $5  -$5.25  1,234.5  12.5%  12/31/2026  2026-12-31  TRUE. These are none: 007 and 5551234567890123, for they
;      would lose something
        LOOSE
READV:  STC KIND,#1
        STC VK,#0
        COPY SAVP,EL
        STC MD,#0               ; the sign
        GET EL
        STA CH
        XOR #'-'
        JNZ READ1
        STC MD,#$80
        CALL ENEXT
READ1:  GET EL
        XOR #'$'
        JNZ READ2
        STC VK,#MONEY
        CALL ENEXT
READ2:  GET EL                  ; a 0 with a digit behind it?
        XOR #'0'
        JNZ READ3
        CALL ENEXT
        GET EL
        SUB #'0'
        JC  READ2A
        SUB #10
        JNC READ2A
        CALL ENEXT              ; (01/05/2026 is a date all the same. EL goes back to the 1)
        GET EL
        XOR #'/'
        JNZ READNO
READ2A: LESS EL,#1
READ3:  CALL NUMIN
        JZ  READNO
        LDA LOST
        JNZ READNO
        LDA DN
        SUB #15
        JC  READ4
        STC DN,#15
READ4:  LDA DN
        ORS VK
        LDA FA                  ; the sign. (0 has none)
        JZ  READ5
        OR  MD
        STA FA
READ5:  LDA CH
        XOR #'/'
        JZ  READD
        LDA CH
        XOR #'-'
        JZ  READI
        LDA CH
        XOR #'%'
        JNZ READ7
        LDA VK
        AND #MONEY
        JNZ READNO
        LDA #PCT
        ORS VK
        CALL VPCT
        CALL ENEXT
        GET EL
        JMP READ8
READ7:  LDA CH
READ8:  JZ  READ9
READNO: COPY EL,SAVP            ; TRUE and FALSE?
        LDM QL
        STI #<T_TRUE
        STI #ERRS
        CALL SAMETX
        STA T
        COPY EL,SAVP
        LDA T
        JNZ READB
        STC QL,#<T_FALSE
        CALL SAMETX
        JNZ READB0
        STC KIND,#2
        JMP READ9
READB0: LDA #0
READB:  CALL BOOLV
READ9:  RET READV
; ---- a date: the month is in V, and E is at the first /
READD:  LDA VK                  ; (only whole numbers)
        OR  MD
        JNZ READNO
        CALL VTON
        JZ  READNO
        LDA N0
        STA T3
        CALL ENEXT
        CALL DIGITS
        STA I
        LDA CH
        XOR #'/'
        JNZ READNO
        CALL ENEXT
        CALL DIGITS
READD0: LDA CH
        JNZ READNO
        LDA T3                  ; 1 to 12, and 1 to 31
        SUB #1
        SUB #12
        JNC READNO
        LDA I
        SUB #1
        SUB #31
        JNC READNO
        LDA N1                  ; 26 is 2026
        JNZ READD1
        LDA N0
        SUB #100
        JNC READD1
        MORE N0,#<2000
        LDA #>2000
        ADDS N1
READD1: LDA T3
        STA M0
        STC M1,#0
        LDA I
        STA REML
        STC REMH,#0
        CALL DAYNO
        JZ  READNO
        CALL ATOV/NTOV
        STC VK,#DATE
        JMP READ9
; ---- the same with the year in front, 2026-12-31, as banks write it. The year is in V, and E at the first -
READI:  LDA VK
        OR  MD
        JNZ READNO
        CALL VTON
        LDA N1                  ; (10-2-31 is a number of something, and no date)
        JZ  READNO
        COPY FB,N0
        CALL ENEXT
        CALL DIGITS
        STA T3
        LDA CH
        XOR #'-'
        JNZ READNO
        CALL ENEXT
        CALL DIGITS
        STA I
        COPY N0,FB
        JMP READD0
; ---- N = the whole number at E, of four digits at the most. A = its low byte. CH = what stands behind it
        LOOSE
DIGITS: STC N0,#0,#0
        STC N2,#0
DIGIT1: GET EL
        STA CH
        SUB #'0'
        JC  DIGIT2
        SUB #10
        JNC DIGIT2
        STC M0,#10,#0
        CALL MULN
        LDA CH
        SUB #'0'
        ADDS N0
        LDA #0
        ADCS N1
        SUB #>10000
        JNC DIGIT2              ; (too many: no year)
        CALL ENEXT
        JMP DIGIT1
DIGIT2: LDA N0
        RET DIGITS
; ---- is the text at E, up to its 0, the one at Q? Capitals or not is the same. A = 1: yes
        LOOSE
SAMETX: GET EL
        CALL UPPER
        STA T2
        GET QL
        XOR T2
        JNZ SAMET0
        LDA T2
        JZ  SAMET1
        CALL ENEXT
        INC QL
        JMP SAMETX
SAMET1: LDA #1
        JMP SAMET9
SAMET0: LDA #0
SAMET9: RET SAMETX
; ---- a small letter in A becomes a capital
        LOOSE
UPPER:  STA CH
        SUB #'a'
        JC  UPPER1
        SUB #26
        JNC UPPER1
        LDA CH
        SUB #32
        STA CH
UPPER1: LDA CH
        RET UPPER
; ---- V = TRUE if A is not 0, else FALSE
        LOOSE
BOOLV:  JZ  BOOLV1
        LDA #1
BOOLV1: CALL ATOV
        STC VK,#BOOL
        RET BOOLV
; ---- V = V / 100
        LOOSE
VPCT:   LDA FA
        AND #$7F
        SUB #2
        JC  VPCT1               ; (0, or as small as can be)
        DEC FA
VPCT1:  RET VPCT

; ============================================================
;  Whole numbers, and dates
; ============================================================
; ---- V = the number in A, or in N
        LOOSE
ATOV:   STA N0
        STC N1,#0,#0
NTOV:   CALL ZEROV              ; (CALL ATOV/NTOV)
        STC FX,#64
        STC FS,#0
        STC M0,#100,#0
        STC XI,#FA+4        ; up to 8 digits: four of base 100, the last one first
NTOV1:  CALL DIVN
        LDA REML
        STA (XI)
        DEC XI
        XOR #FA
        JNZ NTOV1
        LDA #3
        ADDS FX
        CALL FROUND
        RET ATOV
; ---- N = V without its fraction, if that is 0 to 65535. A = 0: it is not
        LOOSE
VTON:   STC N0,#0,#0
        STC N2,#0
        LDA FA
        JZ  VTON8
        JN  VTON0
        SUB #64
        JC  VTON8               ; below 1: 0
        SUB #3
        JNC VTON0
        ADD #4
        STA I                   ; so many digits of V count
        STC XI,#FA+1
VTON1:  STC M0,#100,#0
        CALL MULN
        LML XI
        LDA M+
        ADDS N0
        LDA #0
        ADCS N1
        LDA #0
        ADCS N2
        INC XI
        DEC I
        JNZ VTON1
        LDA N2
        JNZ VTON0
VTON8:  LDA #1
        JMP VTON9
VTON0:  LDA #0
VTON9:  RET VTON
; ---- N = N / M, and what is left over goes to REM. Bit by bit, as on paper: N and REM move left, and where M goes into REM there is a 1 in N
        LOOSE
DIVN:   STC REML,#0,#0
        STC CNT,#TENTHS-24
DIVN1:  LDA N2                  ; eight zeros in front bring nothing: past them in one go
        JNZ DIVN2
        LDA N1
        STA N2
        LDA N0
        STA N1
        STC N0,#0
        LDA #8
        ADDS CNT
        JNZ DIVN1
        JMP DIVN9
DIVN2:  LDA N0
        ADDS N0
        LDA N1
        ADCS N1
        LDA N2
        ADCS N2
        LDA REML
        ADCS REML
        LDA REMH
        ADCS REMH
        LDA REML
        SUB M0
        STA T
        LDA REMH
        SBB M1
        JC  DIVN3
        STA REMH
        LDA T
        STA REML
        INC N0
DIVN3:  INC CNT
        JNZ DIVN2
DIVN9:  RET DIVN
; ---- N = N x M
        LOOSE
MULN:   COPY REML,N0            ; REM and T2 = what is added. N is the sum
        LDA N2
        STA T2
        STC N0,#0,#0
        STC N2,#0
MULN1:  LDA M1                  ; the lowest bit of M
        ADD #0
        SHR A
        STA M1
        LDA M0
        SHR A
        STA M0
        JNC MULN2
        LDA REML
        ADDS N0
        LDA REMH
        ADCS N1
        LDA T2
        ADCS N2
MULN2:  LDA REML
        ADDS REML
        LDA REMH
        ADCS REMH
        LDA T2
        ADCS T2
        LDA M0
        OR  M1
        JNZ MULN1
        RET MULN

; ---- The number of a day, as Google counts them: 1 is December 31, 1899. N = the year, M = the month and REM the day. N = the number. A = 0: it is
;      before March 1900, or after June 2079.
;
; A year that starts in March has its odd day at its end, and all that comes before can forget it. So both of these count from March 1900 on, in years
; and months that start there: FB is the year, 0 for 1900, and FB+1 the month, 0 for March. (W is free here.)
        LOOSE
DAYNO:  LDA N0
        SUB #<1900
        STA FB
        LDA N1
        SBB #>1900
        STA N1
        LDA M0
        SUB #3
        JNC DAYNO1
        DEC FB                  ; January and February belong to the year before
        LDA M0
        ADD #9
DAYNO1: STA FB+1
        LDA N1                  ; is it 1900 to 2079?
        JNZ DAYNO0
        LDA FB
        SUB #180
        JNC DAYNO0
        COPY N0,REML
        MORE N0,#60
        STC XI,#FB+1            ; and now the days of all the months before, and then of the years
DAYNO2: LML XI
        LDA M+
        JZ  DAYNO3
        LML XI
        DEC M+
        CALL DAYS
        LDA M0
        ADDS N0
        LDA M1
        ADCS N1
        JMP DAYNO2
DAYNO3: DEC XI
        XOR #FB-1
        JNZ DAYNO2
        LDA #1
        JMP DAYNO9
DAYNO0: LDA #0
DAYNO9: RET DAYNO
; ---- and back. N = the number of a day: N becomes the year, T3 is the month and I the day. A = 0: it is before March 1900
        LOOSE
DAYYMD: LESS N0,#61
        JC  DAYYM0
        STC FB,#0,#0
        STC XI,#FB              ; take away years, and then months, as long as it goes
DAYYM1: CALL DAYS
        LDA N0
        SUB M0
        STA T
        LDA N1
        SBB M1
        JC  DAYYM2
        STA N1
        LDA T
        STA N0
        LML XI
        INC M+
        JMP DAYYM1
DAYYM2: INC XI
        XOR #FB+2
        JNZ DAYYM1
        LDA N0
        ADD #1
        STA I
        LDA FB+1
        ADD #3
        STA T3
        SUB #13
        JC  DAYYM3
        ADD #1
        STA T3
        INC FB
DAYYM3: STC N0,#<1900,#>1900
        MORE N0,FB
        LDA #1
        JMP DAYYM9
DAYYM0: LDA #0
DAYYM9: RET DAYYMD
; ---- M = how many days there are in the year FB, if XI points at that, or in the month FB+1. The months go 31 30 31 30 31, and then the same again
        LOOSE
DAYS:   CALL POLL
        LDA XI
        XOR #FB
        JZ  DAYS2
        LDA FB+1
DAYS1:  SUB #5
        JNC DAYS1
        AND #1                  ; (it is 5 too little now, so odd is even)
        ADD #30
        STA M0
        STC M1,#0
        JMP DAYS9
DAYS2:  STC M0,#<365,#>365
        LDA FB
        AND #3
        XOR #3
        JNZ DAYS9
        INC M0                  ; (that of March 1903 has February 1904 in it)
DAYS9:  RET DAYS

; ============================================================
;  Writing a number
; ============================================================
; ---- the character in A goes to NB
        LOOSE
OUTC:   LML NBP,#ROWBUF
        STA M+
        INC NBP
        RET OUTC
; ---- the whole number in A, or in N, goes there
        LOOSE
OUTA:   STA N0
        STC N1,#0,#0
OUTN:   STC XI,#DIG         ; (CALL OUTA/OUTN) divided by 10 again and again, the digits come last first
OUTN1:  STC M0,#10,#0
        CALL DIVN
        LDA REML
        ADD #'0'
        STA (XI)
        INC XI
        LDA N0
        OR  N1
        OR  N2
        JNZ OUTN1
OUTN2:  POP XI
        CALL OUTC
        LDA XI
        XOR #DIG
        JNZ OUTN2
        RET OUTA
; ---- V, a number, is written in NB as its look says. Q = where that starts, and SLN = how long it is.
;      As many decimals as there are: that is up to 10 digits in all. (CALL NUMOUT/NUMALL: up to 14)
        LOOSE
NUMOUT: STC LOST,#9             ; (LOST is free here)
        JMP NUMO1
NUMALL: STC LOST,#13
NUMO1:  STC NBP,#NB
        LDA VK
        AND #$F0
        STA MD                  ; MD: the look, without the decimals
        XOR #BOOL
        JNZ NUMO2
        TEXTQ T_TRUE
        LDA FA
        JNZ NUMO1A
        STC QL,#<T_FALSE
NUMO1A: CALL TXTLEN
        JMP NUMO9A
NUMO2:  LDA VK
        AND #15
        STA DN
        LDA MD
        JNN NUMO3
        CALL VTON               ; a date
        JZ  NUMO3
        CALL DAYYMD
        JZ  NUMO3
        COPY FB,N0
        LDA T3
        CALL OUTA
        LDA #'/'
        CALL OUTC
        LDA I
        CALL OUTA
        LDA #'/'
        CALL OUTC
        COPY N0,FB
        STC N2,#0
        CALL OUTA/OUTN
        JMP NUMO9
NUMO3:  CALL UNPK
        LDA MD
        AND #PCT
        JZ  NUMO4
        INC DX                  ; 0.125 is 12.5%
        INC DX
NUMO4:  LDA DX                  ; 1 with 20 zeros or more
        JN  NUMO6
        SUB #20
        JC  NUMO6
        TEXTQ E_NUM
        JMP NUMO1A
NUMO6:  LDA DN                  ; how many decimals?
        XOR #15
        JNZ NUMO8
        LDA MD
        AND #MONEY
        JZ  NUMO7
        STC DN,#2               ; money: none if it is whole, else two
        CALL LASTNZ
        JNZ NUMO8
        STC DN,#0
        JMP NUMO8
NUMO7:  LDA LOST                ; as many as it has, but no more than 10 or 14 digits in all
        SUB DX
        STA DN
        LDA DIG+1
        JNZ NUMO7A
        INC DN
NUMO7A: LDA DN
        JNN NUMO7C
        STC DN,#0
NUMO7C: SUB #15                 ; (and what is less than 0.00000000000001 is 0)
        JC  NUMO7B
        STC DN,#14
NUMO7B: CALL RNDD
        CALL LASTNZ
        STA DN
        JMP NUMO8A
NUMO8:  CALL RNDD
NUMO8A: CALL NUMSIGN
        CALL NUMPRT
        LDA MD
        AND #PCT
        JZ  NUMO9
        LDA #'%'
        CALL OUTC
NUMO9:  STC QL,#NB,#ROWBUF
        LDA NBP
        SUB #NB
        STA SLN
NUMO9A: RET NUMOUT
; ---- A = how many decimals there are, up to the last that is not 0
        LOOSE
LASTNZ: STC XI,#DIG+18
LASTN1: DEC XI
        LML XI
        LDA M+
        JNZ LASTN2
        LDA XI
        XOR #DIG
        JNZ LASTN1
LASTN2: LDA XI
        SUB #DIG+1
        SUB DX
        JNN LASTN3
        LDA #0
LASTN3: RET LASTNZ
; ---- a minus and a $. (Not the minus if there is nothing but zeros)
        LOOSE
NUMSIGN:
        LDA FS
        JZ  NUMSI2
        STC XI,#DIG
NUMSI1: LML XI
        LDA M+
        JNZ NUMSI3
        INC XI
        XOR #DIG+18
        JNZ NUMSI1
        JMP NUMSI2
NUMSI3: LDA #'-'
        CALL OUTC
NUMSI2: LDA MD
        AND #MONEY
        JZ  NUMSI4
        LDA #'$'
        CALL OUTC
NUMSI4: RET NUMSIGN
; ---- the digits, with their point and commas. T2: what the next one is worth
        LOOSE
NUMPRT: LDA DX                  ; the first is worth DX + 1 (the 0 in DIG), or 0 if that is less
        ADD #1
        JNN NUMPR1
        LDA #0
NUMPR1: STA T2
        LDA #DIG+1              ; XI = the cell where it is. (It may be before DIG, or behind its end: there are zeros)
        ADD DX
        SUB T2
        STA XI
        STC T,#0                ; T: something was printed
NUMPR2: LDA XI
        SUB #DIG
        SUB #18
        LDA #0
        JNC NUMPR3
        LML XI
        LDA M+
NUMPR3: STA CH
        INC XI
        LDA T2
        JZ  NUMPR4
        LDA CH                  ; before the ones no zeros in front
        OR  T
        JZ  NUMPR6
NUMPR4: LDA CH
        ADD #'0'
        CALL OUTC
        STC T,#1
        LDA T2
        JZ  NUMPR7
        LDA MD
        AND #COMMA
        JZ  NUMPR6
        LDA T2                  ; a comma behind the thousands, the millions ...
NUMPR5: SUB #3
        JC  NUMPR6
        JNZ NUMPR5
        LDA #','
        CALL OUTC
NUMPR6: DEC T2
        JMP NUMPR2
NUMPR7: LDA DN                  ; the ones are done. Then come DN more
        JZ  NUMPR9
        LDA #'.'
        CALL OUTC
NUMPR8: LDA XI
        SUB #DIG
        SUB #18
        LDA #0
        JNC NUMP8A
        LML XI
        LDA M+
NUMP8A: ADD #'0'
        CALL OUTC
        INC XI
        DEC DN
        JNZ NUMPR8
NUMPR9: RET NUMPRT
; ---- SLN = how long the text at Q is, up to its 0. It ends in the same page
        LOOSE
TXTLEN: LDA QL
        STA YI
TXTLE1: LDA YI
        LDM QH
        LMPA
        JZ  TXTLE2
        INC YI
        JMP TXTLE1
TXTLE2: LDA YI
        SUB QL
        STA SLN
        RET TXTLEN
