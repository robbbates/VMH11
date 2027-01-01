; ============================================================
;  The functions
; ============================================================
;
; THEY ARE ROWS OF TERMS. A multiplication takes about a thousandth of a second, so a row of ten or twenty terms is done long before anybody has looked up. CORDIC,
; which most pocket calculators have, does without multiplying, and wants a table of 17 numbers for each kind of function in its place. Here multiplying is there
; anyway, and the rows need no table at all.
;
; A row is short if the number that it begins with is small. So each function has two parts: first a rule of school that makes the number small, and then SERIES.
;
;       function        made small by                                                           and then the row
;       log             the power of 100 is taken off, and then the root until it is below 1.25     z + z^3/3 + z^5/5 ...      z = (m-1)/(m+1)
;       10^x            the whole part only moves the point. The rest is below 1                 1 + x + x^2/2! + x^3/3! ...
;       sin, cos        whole quarter turns are taken off. What is left is half a one at most    x - x^3/3! + x^5/5! ...
;       atan            the half of the angle, twice                                             z - z^3/3 + z^5/5 ...
;       sinh, if x < 1  nothing                                                                  x + x^3/3! + x^5/5! ...
;
; Everything else is made of these and of the square root.
;
; A function gets its number in V, and one of two numbers has the first in W and the second in V: what stands at the left of the key is W. Its answer is in V.
; If there is none, it jumps to one of these, and does not come back:
        LOOSE
DOMAIN: LDA #M_DOM
        JMP FAIL
        LOOSE
TOOBIG: LDA #M_BIG
        JMP FAIL
        LOOSE
BYZERO: LDA #M_ZERO
        JMP FAIL

; ---- A row of terms. S_T has its first term, S_S the sum of what is there already, S_Z what each term is multiplied by to make the next.
;      N counts: the last number that was divided by. KIND:
;       0       z z^3/3 z^5/5 ...       the next one, and then that divided by N, which goes up by 2. N begins at 1
;       1       x x^3/3! x^5/5! ...     the next one divided by two numbers more, and that stays divided. N begins at 1. (1 x^2/2! x^4/4! ...: at 0)
;       2       1 x x^2/2! x^3/3! ...   the same with one number more. N begins at 0
;      It ends when a term is too small to change the sum
        LOOSE
SERIES: LDA #S_T
        CALL LOADV
        LDA #S_Z
        CALL LOADV/LOADW
        CALL FMUL
        LDA KIND
        JZ  SERI2
        XOR #2
        JZ  SERI1
        CALL DIVN
SERI1:  CALL DIVN
        LDA #S_T
        CALL SAVEV
        JMP SERI3
SERI2:  LDA #S_T
        CALL SAVEV
        INC N
        CALL DIVN
SERI3:  LDA #S_S
        CALL LOADV/LOADW
        LDA FA
        JZ  SERI9               ; the term is 0
        AND #$7F
        STA T
        LDA FB
        AND #$7F
        SUB T
        JC  SERI4
        SUB #SIZE
        JNC SERI9               ; its first digit would stand behind the sum's guard
SERI4:  CALL FSUB/FADD
        LDA #S_S
        CALL SAVEV
        JMP SERIES
SERI9:  LDA #S_S
        CALL LOADV
        RET SERIES
; ---- N goes up by one, and V is divided by it. (N never comes to 100)
        LOOSE
DIVN:   INC N
        CALL DIVA
        RET DIVN
; ---- V is divided by the whole number in A, 1 to 99
        LOOSE
DIVA:   STA T3
        CALL VTOW
        LDA T3
        CALL SMALL
        CALL FDIV
        RET DIVA
; ---- V twice, and V and itself
        LOOSE
TWICE:  CALL VTOW
        CALL FSUB/FADD
        RET TWICE
; ---- V times itself
        LOOSE
FSQR:   CALL VTOW
        CALL FMUL
        RET FSQR
; ---- 1 divided by V
        LOOSE
RECIP:  LDA #K_ONE
        CALL LOADV/LOADW
        CALL FDIV
        RET RECIP

; ---- V = the square root of V. Newton's way: if r is too small then x/r is too great, and the middle of the two is much nearer. Each time
;      twice as many digits are right. The first guess is half the power, and 3 or 30 for the digits: at worst that is off by the factor 3.4, and seven times do
        LOOSE
FSQRT:  LDA FA
        JZ  FSQRT9
        JN  DOMAIN
        LDA #S_A
        CALL SAVEV
        LDA FA                  ; the power and 64. So that and 64 more, halved, is the half of the power and 64
        ADD #64
        SHR A                   ; (the carry was 0. Now it is 1 if the power was odd: a ten is left over then)
        STA FA
        LDA #3
        JNC FSQRT1
        LDA #30
FSQRT1: STA FA+1
        STC I,#7
FSQRT2: LDA #S_R
        CALL SAVEV
        LDA #S_A
        CALL LOADV/LOADW
        CALL FDIV
        LDA #S_R
        CALL LOADV/LOADW
        CALL FSUB/FADD
        LDA #K_HALF
        CALL LOADV/LOADW
        CALL FMUL
        DEC I
        JNZ FSQRT2
FSQRT9: RET FSQRT

; ============================================================
;  log and 10^x. Both are by 10, for a number here is a number and a power of 100 already, and so what is whole stays whole: log(1000) is 3
; ============================================================
; ---- V = log V
;      If V is near 1 then V - 1 is a small number, and all its digits count. So it goes straight into the row.
;      FLOGU is for who knows that small number better than V: V = log(1 + V)
;      Any other V is 100^p times 2^k times something from 0.75 to 1.5, and its log is 2p + k log 2 + the log of that. Nothing but one division comes before the
;      row, and nothing after it makes its error greater. (Roots would bring V near 1 as well. But each doubles the error of the one before, and takes as long as a
;      whole row.) Below 1 it is the log of 1/V, without its sign: else 2p would be taken off again, and the first digits with it
        LOOSE
FLOGU:  LDA #S_U
        CALL SAVEV
        LDA #K_ONE
        CALL LOADV/LOADW
        CALL FSUB/FADD
        LDA #S_X
        CALL SAVEV
        JMP FLOG1
FLOG:   LDA #S_X                ; (CALL FLOGU/FLOG)
        CALL SAVEV
        CALL VTOW
        LDA #K_ONE
        CALL LOADV
        CALL FSUB
        LDA #S_U
        CALL SAVEV
FLOG1:  STC J,#0,#64            ; (J: k, and PW: p, and 64)
        STC SGNE,#0
        LDA #S_X
        CALL LOADV
        LDA FA
        JZ  DOMAIN
        JN  DOMAIN
        LDA #S_U
        CALL LOADV
        CALL FABS               ; is V - 1 less than a quarter? Then it is near
        SUB #63
        JC  FLOG4
        JNZ FLOG2
        LDA FA+1
        SUB #25
        JC  FLOG4
FLOG2:  LDA #S_X
        CALL LOADV
        LDA FA
        SUB #64
        JNC FLOG3
        CALL RECIP
        STC SGNE,#$80
FLOG3:  LDA FA
        STA PW
        STC FA,#64              ; 1 to 99.99
        LDA FA+1                ; 1 to 1.5: k is 0
        XOR #1
        JNZ FLOG3A
        LDA FA+2
        SUB #50
        JC  FLOG3C
FLOG3A: STC T,#3,#1             ; (T, and T2: 2^k.) k is 1 below 3, 2 below 6, 3 below 12 ...
FLOG3B: INC J
        LDA T2
        ADD A
        STA T2
        LDA T                   ; (k is 6 at most: for 2^7 is no digit of 100. So it is not quite 1.5, but 1.5625)
        XOR #96
        JZ  FLOG3C
        LDA FA+1
        SUB T
        JC  FLOG3C
        LDA T
        ADD A
        STA T
        JMP FLOG3B
FLOG3C: LDA J
        JZ  FLOG3D
        LDA T2
        CALL DIVA
FLOG3D: CALL VTOW
        LDA #K_ONE
        CALL LOADV
        CALL FSUB
        LDA #S_U
        CALL SAVEV
FLOG4:  LDA #S_U                ; z = u / (u + 2)
        CALL LOADV/LOADW
        LDA #2
        CALL SMALL
        CALL FSUB/FADD
        LDA #S_U
        CALL LOADV/LOADW
        CALL FDIV
        CALL ODDROW             ; the row is half of ln
        CALL TWICE
        CALL VTOW
        LDA #K_LN10
        CALL LOADV
        CALL FDIV
        LDA #S_U
        CALL SAVEV
        LDA J                   ; and k log 2
        CALL SMALL
        LDA #K_LOG2
        CALL LOGADD
        LDA PW                  ; and twice p
        SUB #64
        CALL SMALL
        LDA #K_TWO2
        CALL LOGADD
        LDA SGNE
        JZ  FLOG9
        CALL FNEG
FLOG9:  RET FLOGU
; ---- V and S_U = S_U + V times slot A
        LOOSE
LOGADD: CALL LOADV/LOADW
        CALL FMUL
        LDA #S_U
        CALL LOADV/LOADW
        CALL FSUB/FADD
        LDA #S_U
        CALL SAVEV
        RET LOGADD
; ---- V = V + V^3/3 + V^5/5 ...  (CALL ODDROW/ALTROW: V - V^3/3 + V^5/5 ...)
        LOOSE
ALTROW: STC MINUS,#$80
        JMP ODDRO1
ODDROW: STC MINUS,#0
ODDRO1: LDA #S_T
        CALL SAVEV
        LDA #S_S
        CALL SAVEV
        CALL FSQR
        LDA FA
        JZ  ODDRO2
        XOR MINUS
        STA FA
ODDRO2: LDA #S_Z
        CALL SAVEV
        STC KIND,#0
        STC N,#1
        CALL SERIES
        RET ODDROW
; ---- V = ln V. FLNU: ln(1 + V)
        LOOSE
FLNU:   CALL FLOGU
        JMP FLN1
FLN:    CALL FLOGU/FLOG         ; (CALL FLNU/FLN)
FLN1:   LDA #K_LN10
        CALL LOADV/LOADW
        CALL FMUL
        RET FLNU

; ---- V = e to the V, and FEXP: 10 to the V
        LOOSE
FEXPE:  CALL VTOW
        LDA #K_LN10
        CALL LOADV
        CALL FDIV
FEXP:   LDA FA                  ; (CALL FEXPE/FEXP)
        JNZ FEXP1
        LDA #1                  ; 10^0
        CALL SMALL
        JMP FEXP9
FEXP1:  AND #$80                ; below 0 it is 1 divided by the other
        STA SGNE
        CALL FABS
        STC NE,#0               ; NE: the whole part
        SUB #64
        JC  FEXP4               ; (nothing)
        JZ  FEXP3
        SUB #1
        JNZ FEXP2
        LDA FA+1                ; 100 and more
        SUB #2
        JNC FEXP2
        LDA FA+2
        SUB #26
        JNC FEXP2
        LDA FA+2
        ADD #100
        STA NE
        STC FA+1,#0,#0
        STC FX,#65
        JMP FEXP3A
FEXP2:  LDA SGNE                ; 126 and more: no number here goes that far
        JZ  TOOBIG
        CALL ZERO
        JMP FEXP9
FEXP3:  LDA FA+1
        STA NE
        STC FA+1,#0
        STC FX,#64
FEXP3A: STC FAG,#0
        STC FS,#0
        CALL FROUND             ; V = what is behind the point
FEXP4:  LDA #K_LN10             ; 10^x = e^(x ln 10)
        CALL LOADV/LOADW
        CALL FMUL
        LDA #S_Z
        CALL SAVEV
        LDA #1
        CALL SMALL
        LDA #S_T
        CALL SAVEV
        LDA #S_S
        CALL SAVEV
        STC KIND,#2
        STC N,#0
        CALL SERIES
        LDA NE                  ; an odd ten
        AND #1
        JZ  FEXP5
        CALL VTOW
        LDA #10
        CALL SMALL
        CALL FMUL
FEXP5:  LDA NE                  ; and the others only move the point
        ADD #0
        SHR A
        ADDS FA
        LDA SGNE
        JZ  FEXP9
        CALL RECIP
FEXP9:  RET FEXPE

; ============================================================
;  The circle
; ============================================================
; ---- W = a quarter turn, as DEG, RAD or GRD has it
        LOOSE
QUARTW: LDA ANG                 ; (K_Q has three slots, one behind the other)
        CALL LOADV/LOADW
        RET QUARTW
; ---- TURN: whole quarter turns are taken off V, which is above 0. QUAD = how many of them, of which only the last two bits count. S_R = what is left, in radians. It is
;      between -1/8 and 1/8 of a turn.
;
;      In degrees all of this is exact: 90 is a number like others. In radians a quarter turn is pi/2, and that has no end. K_PI2 has 17 of its digits.
;      With those alone sin(3.14159265359) would have four digits that are right, for 12 of them go when pi is taken off. So K_TAIL has the next 17, as
;      a part of the first: what was taken off is that much too little
        LOOSE
TURN:   LDA #S_X
        CALL SAVEV
        LDA ANG
        XOR #K_PI2
        JNZ TURN1
        LDA FA
        SUB #64+8
        JNC DOMAIN              ; 1E16 radians and more: what is left would be made up
TURN1:  CALL VTOW
        LDA ANG
        CALL LOADV
        CALL FMOD
        LDA QLAST
        STA QUAD
        LDA #S_R
        CALL SAVEV
        CALL TWICE              ; more than half a quarter? Then one more goes off
        CALL QUARTW
        CALL FCMP
        XOR #1
        JNZ TURN2
        LDA #S_R
        CALL LOADV/LOADW
        LDA ANG
        CALL LOADV
        CALL FSUB
        LDA #S_R
        CALL SAVEV
        INC QUAD
TURN2:  LDA #S_R
        CALL LOADV
        LDA ANG
        XOR #K_PI2
        JZ  TURN3
        LDA #K_PI2              ; degrees or grads become radians
        CALL LOADV/LOADW
        CALL FMUL
        CALL VTOW
        LDA ANG
        CALL LOADV
        CALL FDIV
        JMP TURN8
TURN3:  LDA FA                  ; is there anything left at all? Of 3 pi, as it comes out of a sum, something may be left in the 17th digit, and that is no angle
        JZ  TURN8
        AND #$7F
        STA T
        LDA #S_X
        CALL LOADV/LOADW
        LDA FB
        SUB T
        JC  TURN4
        SUB #8
        JC  TURN4
        CALL ZERO
        JMP TURN8
TURN4:  CALL FSUB               ; what was taken off,
        LDA #K_TAIL
        CALL LOADV/LOADW
        CALL FMUL               ;   and how much too little that was
        LDA #S_R
        CALL LOADV/LOADW
        CALL FSUB
TURN8:  LDA #S_R
        CALL SAVEV
        RET TURN
; ---- V = the sine of S_R if the last bit of A is 0, or the cosine
        LOOSE
WAVE:   AND #1
        XOR #1
        STA N                   ; the sine's row begins with x^1, and the cosine's with x^0
        LDA #S_R
        CALL LOADV
        CALL FSQR
        CALL FNEG
        LDA #S_Z
        CALL SAVEV
        LDA #S_R
        CALL LOADV
        CALL WAVEUP
        RET WAVE
; ---- the row: N = 1, and it begins with V, or N = 0 and with 1. S_Z is there
        LOOSE
WAVEUP: LDA N
        JNZ WAVEU1
        LDA #1
        CALL SMALL
WAVEU1: LDA #S_T
        CALL SAVEV
        LDA #S_S
        CALL SAVEV
        STC KIND,#1
        CALL SERIES
        RET WAVEUP
; ---- V = sin V, and cos V: a cosine is the sine a quarter turn later
        LOOSE
FCOS:   CALL FABS
        CALL TURN
        INC QUAD
        STC SGN,#0
        JMP FSIN1
FSIN:   LDA FA                  ; (CALL FCOS/FSIN)
        AND #$80
        STA SGN
        CALL FABS
        CALL TURN
FSIN1:  LDA QUAD
        CALL WAVE
        LDA QUAD                ; the second half of a turn is the first one upside down
        AND #2
        JZ  FSIN2
        CALL FNEG
FSIN2:  LDA SGN
        JZ  FSIN3
        CALL FNEG
FSIN3:  RET FCOS
; ---- V = tan V = sin/cos. A quarter turn on, that is -cos/sin
        LOOSE
FTAN:   LDA FA
        AND #$80
        STA SGN
        CALL FABS
        CALL TURN
        LDA QUAD
        CALL WAVE
        LDA #S_A
        CALL SAVEV
        LDA QUAD
        ADD #1
        CALL WAVE
        LDA FA
        JZ  DOMAIN              ; 90 degrees
        LDA #S_A
        CALL LOADV/LOADW
        CALL FDIV
        LDA QUAD
        AND #1
        JZ  FTAN1
        CALL FNEG
FTAN1:  LDA SGN
        JZ  FTAN2
        CALL FNEG
FTAN2:  RET FTAN

; ---- V = the angle from 0 0 to the point whose y is in S_Y and whose x is in V. All the others are that: atan(y) is the angle to 1 y,
;      asin(y) to sqrt(1-y^2) y, and acos(x) to x sqrt(1-x^2)
        LOOSE
FANGLE: LDA FA
        AND #$80
        STA SGNX
        CALL FABS
        LDA #S_X
        CALL SAVEV
        LDA #S_Y
        CALL LOADV
        LDA FA
        AND #$80
        STA SGNY
        STC STEEP,#0
        CALL FABS
        JZ  FANG3               ; y = 0: the angle is 0, or half a turn
        LDA #S_X
        CALL LOADV/LOADW
        CALL FCMP               ; is x less than y? Then it is the other angle of that triangle, for their sum is a quarter turn
        XOR #1
        JNZ FANG1
        INC STEEP
        JMP FANG2
FANG1:  CALL VTOW               ; the smaller one is wanted in W, and the other in V
        LDA #S_X
        CALL LOADV
FANG2:  CALL FDIV               ; 0 to 1, and the angle is up to an eighth of a turn
        CALL HALFT
        CALL HALFT
        CALL ODDROW/ALTROW
        CALL TWICE
        CALL TWICE
        CALL QUARTW             ; and now in degrees, radians or grads
        CALL FMUL
        CALL VTOW
        LDA #K_PI2
        CALL LOADV
        CALL FDIV
FANG3:  LDA STEEP
        JZ  FANG4
        CALL QUARTW
        CALL FSUB
FANG4:  LDA SGNX
        JZ  FANG5
        CALL QUARTW             ; at the left: half a turn less that. First a quarter less it, so that 180 less 0 has no long way to go
        CALL FSUB
        CALL QUARTW
        CALL FSUB/FADD
FANG5:  LDA SGNY
        JZ  FANG6
        CALL FNEG
FANG6:  RET FANGLE
; ---- V is the tangent of an angle. Now it is that of half the angle: t / (1 + sqrt(1 + t^2))
        LOOSE
HALFT:  LDA #S_T
        CALL SAVEV
        CALL FSQR
        CALL ONEUP
        CALL FSQRT
        CALL ONEUP
        LDA #S_T
        CALL LOADV/LOADW
        CALL FDIV
        RET HALFT
; ---- V = V + 1, and 1 - V
        LOOSE
ONEUP:  LDA #K_ONE
        CALL LOADV/LOADW
        CALL FSUB/FADD
        JMP ONEUP9
ONELES: LDA #K_ONE              ; (CALL ONEUP/ONELES)
        CALL LOADV/LOADW
        CALL FSUB
ONEUP9: RET ONEUP
; ---- V = sqrt(1 - V^2), which is sqrt((1-V)(1+V)): so nothing is lost if V is near 1. S_U = V
        LOOSE
OTHER:  LDA FA
        AND #$7F
        SUB #65
        JNC DOMAIN              ; (100 and more: the square of a very long one would say Overflow)
        LDA #S_U
        CALL SAVEV
        CALL ONEUP/ONELES
        LDA #S_T
        CALL SAVEV
        LDA #S_U
        CALL LOADV
        CALL ONEUP
        LDA #S_T
        CALL LOADV/LOADW
        CALL FMUL
        CALL FSQRT              ; (more than 1: that is the root of a number below 0, and it says Domain error)
        RET OTHER

; ============================================================
;  sinh, cosh, tanh, and back
; ============================================================
; ---- V = sinh V. (Near 0 e^x and e^-x are nearly the same, and the digits that count would go. So there it is a row)
        LOOSE
FSINH:  LDA FA
        AND #$7F
        SUB #64
        JNC FSINH1
        LDA #S_R
        CALL SAVEV
        CALL FSQR
        LDA #S_Z
        CALL SAVEV
        LDA #S_R
        CALL LOADV
        STC N,#1
        CALL WAVEUP
        JMP FSINH3
FSINH1: LDA FA
        AND #$80
        STA SGN
        CALL FABS
        CALL BOTHE
        CALL FSUB
        CALL HALVE
        LDA SGN
        JZ  FSINH3
        CALL FNEG
FSINH3: RET FSINH
; ---- V = cosh V
        LOOSE
FCOSH:  CALL FABS
        CALL BOTHE
        CALL FSUB/FADD
        CALL HALVE
        RET FCOSH
; ---- W = e^V, and V = e^-V
        LOOSE
BOTHE:  CALL FEXPE
        LDA #S_U
        CALL SAVEV
        CALL RECIP
        LDA #S_U
        CALL LOADV/LOADW
        RET BOTHE
        LOOSE
HALVE:  LDA #K_HALF
        CALL LOADV/LOADW
        CALL FMUL
        RET HALVE
; ---- V = tanh V. From 25 on that is 1, to 21 digits
        LOOSE
FTANH:  LDA FA
        AND #$80
        STA SGNX
        CALL FABS
        SUB #64
        JC  FTANH2
        JNZ FTANH1
        LDA FA+1
        SUB #25
        JC  FTANH2
FTANH1: LDA #1
        CALL SMALL
        JMP FTANH3
FTANH2: LDA #S_A
        CALL SAVEV
        CALL FSINH
        LDA #S_Y
        CALL SAVEV
        LDA #S_A
        CALL LOADV
        CALL FCOSH
        LDA #S_Y
        CALL LOADV/LOADW
        CALL FDIV
FTANH3: LDA SGNX
        JZ  FTANH4
        CALL FNEG
FTANH4: RET FTANH
; ---- V = asinh V = ln(x + sqrt(1 + x^2)). Near 0 that is ln(1 + something small), and what is small is x + x^2 / (1 + sqrt(1 + x^2))
        LOOSE
FASINH: LDA FA
        AND #$80
        STA SGN
        CALL FABS
        SUB #64+5
        JNC FASIN1
        LDA #S_Y
        CALL SAVEV
        CALL FSQR
        LDA #S_U
        CALL SAVEV
        CALL ONEUP
        CALL FSQRT
        CALL ONEUP
        LDA #S_U
        CALL LOADV/LOADW
        CALL FDIV
        LDA #S_Y
        CALL LOADV/LOADW
        CALL FSUB/FADD
        CALL FLNU
        JMP FASIN2
FASIN1: CALL TWICE              ; from 1E10 on the 1 under the root does not count
        CALL FLNU/FLN
FASIN2: LDA SGN
        JZ  FASIN3
        CALL FNEG
FASIN3: RET FASINH
; ---- V = acosh V = ln(x + sqrt(x^2 - 1)). With t = x - 1 that is ln(1 + t + sqrt(t (t + 2)))
        LOOSE
FACOSH: LDA FA
        JN  DOMAIN
        SUB #64+5
        JNC FACOS1              ; (if V is less than 1, the root finds out)
        CALL VTOW
        LDA #K_ONE
        CALL LOADV
        CALL FSUB
        LDA #S_Y
        CALL SAVEV
        CALL VTOW
        LDA #2
        CALL SMALL
        CALL FSUB/FADD
        LDA #S_Y
        CALL LOADV/LOADW
        CALL FMUL
        CALL FSQRT
        LDA #S_Y
        CALL LOADV/LOADW
        CALL FSUB/FADD
        CALL FLNU
        JMP FACOS2
FACOS1: CALL TWICE
        CALL FLNU/FLN
FACOS2: RET FACOSH
; ---- V = atanh V = 1/2 ln((1 + x) / (1 - x)), and that is 1 + 2x / (1 - x)
        LOOSE
FATANH: LDA FA
        AND #$80
        STA SGN
        CALL FABS
        CALL TWICE
        LDA #S_U
        CALL SAVEV
        CALL HALVE
        CALL ONEUP/ONELES
        LDA FA
        JZ  DOMAIN              ; (atanh(1). Beyond it FLNU finds out)
        LDA #S_U
        CALL LOADV/LOADW
        CALL FDIV
        CALL FLNU
        CALL HALVE
        LDA SGN
        JZ  FATAN1
        CALL FNEG
FATAN1: RET FATANH

; ============================================================
;  Powers, and the keys with two numbers
; ============================================================
; ---- V = W to the V
;      A whole power up to 255 is made by multiplying: 2^10 is 1024 and not nearly that. The others by log and 10^x
        LOOSE
FPOW:   LDA #S_P                ; S_P: the power, and S_B: what it is the power of
        CALL SAVEV
        CALL WTOV
        LDA #S_B
        CALL SAVEV
        LDA #S_P
        CALL LOADV
        CALL BYTEV
        JNZ FPOW2
        LDA FA
        JNN FPOW1
        LDA #S_B                ; 2^-3 is (1/2)^3
        CALL LOADV
        CALL RECIP
        LDA #S_B
        CALL SAVEV
FPOW1:  CALL TIMES
        JMP FPOW9
FPOW2:  LDA #S_P
        CALL SIGNED
        LDA #S_B
        CALL LOADV
        LDA FA
        JNZ FPOW4
        LDA #S_P                ; 0 to the x
        CALL LOADV
        LDA FA
        JN  BYZERO
        CALL ZERO
        JMP FPOW9
FPOW4:  CALL FABS
        CALL FLOGU/FLOG
        LDA #S_P
        CALL LOADV/LOADW
        CALL FMUL
        CALL FEXPE/FEXP
        LDA SGN
        JZ  FPOW9
        CALL FNEG
FPOW9:  RET FPOW
; ---- SGN = the sign of S_B to the power of slot A, or to one divided by that. If S_B is below 0 that power has to be whole: an even one gives no sign, and
;      an odd one does
        LOOSE
SIGNED: STA SLOTA
        LDA #S_B
        CALL LOADV
        LDA FA
        AND #$80
        STA SGN
        JZ  SIGNE9
        LDA SLOTA
        CALL LOADV/LOADW
        LDA #2
        CALL SMALL
        CALL FMOD
        LDA FA
        JZ  SIGNE8
        CALL WHOLE
        JNZ DOMAIN
        JMP SIGNE9
SIGNE8: STC SGN,#0
SIGNE9: RET SIGNED
; ---- is V whole, and 255 at the most, whatever its sign? A = 0: yes, and NE = it
        LOOSE
BYTEV:  CALL WHOLE
        JNZ BYTEV9
        LDA FA
        JZ  BYTEV2
        AND #$7F
        SUB #64
        JZ  BYTEV1
        SUB #1
        JNZ BYTEV9
        LDA FA+1                ; 100 and more
        SUB #3
        JNC BYTEV8
        LDA FA+1
        XOR #1
        JZ  BYTEV0
        LDA FA+2
        SUB #56
        JNC BYTEV8
        LDA #100
BYTEV0: ADD #100                ; (A is 0 or 100)
        ADD FA+2
        JMP BYTEV2
BYTEV1: LDA FA+1
BYTEV2: STA NE
        LDA #0
        JMP BYTEV9
BYTEV8: LDA #1
BYTEV9: RET BYTEV
; ---- V = S_B to the power NE. 13 is 8 + 4 + 1, so B^13 is B^8 times B^4 times B: each bit of NE asks whether its one goes in
        LOOSE
TIMES:  LDA #1
        CALL SMALL
        LDA #S_A                ; S_A: what is there so far
        CALL SAVEV
TIMES1: LDA NE
        JZ  TIMES9
        ADD #0
        SHR A
        STA NE
        JNC TIMES2
        LDA #S_A
        CALL LOADV
        LDA #S_B
        CALL LOADV/LOADW
        CALL FMUL
        LDA #S_A
        CALL SAVEV
TIMES2: LDA NE
        JZ  TIMES9              ; (so that B is not squared once too often: that might be too big)
        LDA #S_B
        CALL LOADV
        CALL FSQR
        LDA #S_B
        CALL SAVEV
        JMP TIMES1
TIMES9: LDA #S_A
        CALL LOADV
        RET TIMES
; ---- V = W
        LOOSE
WTOV:   STC XI,#FB
        STC YI,#FA
WTOV1:  LML XI
        LDA M+
        STA (YI)
        INC XI
        INC YI
        XOR #FA+SIZE
        JNZ WTOV1
        RET WTOV
; ---- V = the W-th root of V: 3 root 8 is 2. FCBRT: the cube root
;      It is 10^(log y / n), and that may be off in the 15th digit. So if n is small and whole it is put right, in Newton's way: r^n is made by multiplying, and if y is a
;      little more than that, by the part d of it, then r is too small by the part d/n
        LOOSE
FCBRT:  LDA #S_B
        CALL SAVEV
        LDA #3
        CALL SMALL
        JMP FROOT1
FROOT:  LDA #S_B                ; (CALL FCBRT/FROOT)
        CALL SAVEV
        CALL WTOV
FROOT1: LDA #S_P
        CALL SAVEV
        LDA FA
        JZ  BYZERO
        LDA #S_P
        CALL SIGNED
        LDA #S_B
        CALL LOADV
        LDA FA
        JNZ FROOT2
        LDA #S_P                ; the root of 0
        CALL LOADV
        LDA FA
        JN  BYZERO
        CALL ZERO
        JMP FROOT9
FROOT2: JNN FROOT3
        LDA SGN
        JZ  DOMAIN              ; the square root of -4, or the 4th one
        CALL FABS
FROOT3: LDA #S_Q                ; S_Q: y without its sign
        CALL SAVEV
        CALL FLOGU/FLOG
        CALL VTOW
        LDA #S_P
        CALL LOADV
        CALL FDIV
        CALL FEXPE/FEXP
        LDA #S_Y                ; S_Y: r
        CALL SAVEV
        LDA #S_B
        CALL SAVEV
        LDA #S_P
        CALL LOADV
        LDA FA
        JN  FROOT4
        CALL BYTEV
        JNZ FROOT4
        CALL TIMES
        LDA #S_Q
        CALL LOADV/LOADW
        CALL FDIV               ; 1 + d
        CALL ONEUP/ONELES       ; -d
        CALL VTOW
        LDA #S_P
        CALL LOADV
        CALL FDIV
        LDA #S_Y
        CALL LOADV/LOADW
        CALL FMUL
        LDA #S_Y
        CALL LOADV/LOADW
        CALL FSUB               ; r + r d/n
        JMP FROOT5
FROOT4: LDA #S_Y
        CALL LOADV
FROOT5: LDA SGN
        JZ  FROOT9
        CALL FNEG
FROOT9: RET FCBRT

; ---- V = V! That is for whole numbers, and 69! is the last one below 1E100
        LOOSE
FFACT:  LDA FA
        JN  DOMAIN
        CALL WHOLE
        JNZ DOMAIN
        CALL BYTEV
        JNZ TOOBIG
        LDA NE
        SUB #70
        JNC TOOBIG
        LDA #1
        CALL SMALL
        STC N,#1
FFACT1: LDA NE
        SUB N
        JCZ FFACT9
        INC N
        CALL VTOW
        LDA N
        CALL SMALL
        CALL FMUL
        JMP FFACT1
FFACT9: RET FFACT
; ---- V = W nPr V: in how many ways can V of W things be put in a row? W (W-1) (W-2) ..., V of them. nCr: if their order does not count: that, divided by V!
;      nCr divides by 1, 2, 3 ... on the way, and what is there is whole after each. If V is more than half of W it takes the others, for to choose those is the same
        LOOSE
FNPR:   STC KIND,#0
        JMP FNCR1
FNCR:   STC KIND,#1             ; (CALL FNPR/FNCR)
FNCR1:  CALL COUNTS
        LDA #S_P                ; S_P: how many are still to come
        CALL SAVEV
        CALL WTOV
        CALL COUNTS
        LDA #S_Q                ; S_Q: the next one to multiply by
        CALL SAVEV
        CALL VTOW
        LDA #S_P
        CALL LOADV
        CALL FSUB               ; W - V: the others
        LDA FA
        JN  FNCR0               ; there are not so many: in no way
        LDA KIND
        JZ  FNCR2
        LDA #S_P
        CALL LOADV/LOADW
        CALL FCMP
        XOR #4
        JNZ FNCR2
        LDA #S_P
        CALL SAVEV
FNCR2:  LDA #1
        CALL SMALL
        LDA #S_A                ; S_A: what is there so far
        CALL SAVEV
        LDA #S_B                ; S_B: how many so far, and 1
        CALL SAVEV
FNCR3:  LDA #S_P                ; is that all?
        CALL LOADV
        LDA FA
        JZ  FNCR9
        LDA #S_A
        CALL LOADV
        LDA FA
        SUB #64+50
        JNC TOOBIG              ; it only gets greater from here
        LDA #S_Q
        CALL LOADV/LOADW
        CALL FMUL
        LDA KIND
        JZ  FNCR4
        CALL VTOW
        LDA #S_B
        CALL LOADV
        CALL FDIV
FNCR4:  LDA #S_A
        CALL SAVEV
        LDA #S_B
        CALL LOADV
        CALL ONEUP
        LDA #S_B
        CALL SAVEV
        LDA #S_Q
        CALL LESS1
        LDA #S_P
        CALL LESS1
        JMP FNCR3
FNCR0:  CALL ZERO
        JMP FNCRX
FNCR9:  LDA #S_A
        CALL LOADV
FNCRX:  RET FNPR
; ---- V has to be whole, and not below 0
        LOOSE
COUNTS: LDA FA
        JN  DOMAIN
        CALL WHOLE
        JNZ DOMAIN
        RET COUNTS
; ---- the slot at A becomes 1 less
        LOOSE
LESS1:  STA SLOTA
        CALL LOADV/LOADW
        LDA #1
        CALL SMALL
        CALL FSUB
        LDA SLOTA
        CALL SAVEV
        RET LESS1

; ---- V = the change from W to V, in percent of W
        LOOSE
FCHG:   LDA #S_A                ; the new one
        CALL SAVEV
        CALL WTOV
        LDA #S_B                ; the old one
        CALL SAVEV
        LDA #S_A
        CALL LOADV/LOADW
        CALL FSUB
        CALL VTOW
        LDA #S_B
        CALL LOADV
        CALL FDIV
        CALL FHUND
        RET FCHG
; ---- V times 100: that is one more for its power
        LOOSE
FHUND:  LDA FA
        JZ  FHUND9
        INC FA
FHUND9: RET FHUND

; ---- A point, W = y and V = x, as its distance and its angle. V = the distance, and S_2 = the angle
;      The distance is sqrt(x^2 + y^2). But x^2 may be too big where x is not. So the greater one goes before the root
        LOOSE
FTOPOL: LDA #S_P
        CALL SAVEV
        CALL WTOV
        LDA #S_Y
        CALL SAVEV
        LDA #S_P
        CALL LOADV
        CALL FANGLE
        LDA #S_2
        CALL SAVEV
        LDA #S_P
        CALL LOADV
        CALL FABS
        CALL VTOW
        LDA #S_Y
        CALL LOADV
        CALL FABS
        CALL FCMP
        XOR #1
        JZ  FTOPO1              ; W is the smaller one
        LDA #S_Y                ; or not: the other way round
        CALL LOADV/LOADW
        LDA #S_P
        CALL LOADV
        CALL FABS
        JZ  FTOPO9              ; (both are 0)
FTOPO1: LDA #S_Q
        CALL SAVEV
        CALL FDIV
        CALL FSQR
        CALL ONEUP
        CALL FSQRT
        LDA #S_Q
        CALL LOADV/LOADW
        CALL FMUL
FTOPO9: RET FTOPOL
; ---- and back: W = the angle, and V = the distance. V = x, and S_2 = y
        LOOSE
FTOREC: LDA #S_P
        CALL SAVEV
        CALL WTOV
        LDA #S_Q
        CALL SAVEV
        CALL FCOS/FSIN
        LDA #S_P
        CALL LOADV/LOADW
        CALL FMUL
        LDA #S_2
        CALL SAVEV
        LDA #S_Q
        CALL LOADV
        CALL FCOS
        LDA #S_P
        CALL LOADV/LOADW
        CALL FMUL
        RET FTOREC

; ---- Degrees become d.mmss, degrees, minutes and seconds, or hours. And back: FDEG. Both are the same sum with other numbers:
;       there   all in seconds: x 3600.    What is left of whole degrees: mod 3600.     Of whole minutes: mod 60.    Then degrees /3600, minutes /60/100, seconds /10000
;       back    d.mmss as dmmss: x 10000.  What is left of whole degrees: mod 10000.    Of whole minutes: mod 100.   Then degrees /10000, minutes /100/60, seconds /3600
;      The seconds are rounded to 12 digits first: a third of an hour that was typed as 0.333333333333 is 20 minutes, and not 19 and 60 seconds
        LOOSE
FDMS:   STC SLOTA,#K_3600,#K_10T        ; (and SLOTB)
        STC NE,#60
        JMP FDMS1
FDEG:   STC SLOTA,#K_10T,#K_3600        ; (CALL FDMS/FDEG)
        STC NE,#100
FDMS1:  LDA SLOTA
        CALL LOADV/LOADW
        CALL FMUL
        CALL FRND
        LDA #S_A                ; S_A: all the seconds
        CALL SAVEV
        CALL VTOW
        LDA SLOTA
        CALL LOADV
        CALL FMOD
        LDA #S_B                ; S_B: without the whole degrees
        CALL SAVEV
        CALL VTOW
        LDA NE
        XOR #100
        JZ  FDMS2
        LDA NE
        CALL SMALL
        JMP FDMS3
FDMS2:  LDA #K_100
        CALL LOADV
FDMS3:  CALL FMOD
        LDA #S_P                ; S_P: and without the whole minutes
        CALL SAVEV
        CALL VTOW
        LDA SLOTB
        CALL LOADV
        CALL FDIV
        LDA #S_Q                ; S_Q: the sum
        CALL SAVEV
        LDA #S_B                ; the minutes
        CALL LOADV/LOADW
        LDA #S_P
        CALL LOADV
        CALL FSUB
        CALL VTOW
        LDA #K_6000
        CALL LOADV
        CALL FDMSUM
        LDA #S_A                ; and the degrees
        CALL LOADV/LOADW
        LDA #S_B
        CALL LOADV
        CALL FSUB
        CALL VTOW
        LDA SLOTA
        CALL LOADV
        CALL FDMSUM
        RET FDMS
; ---- S_Q and V = S_Q + W / V
        LOOSE
FDMSUM: CALL FDIV
        LDA #S_Q
        CALL LOADV/LOADW
        CALL FSUB/FADD
        LDA #S_Q
        CALL SAVEV
        RET FDMSUM
; ---- V is rounded to the 12 digits that are shown
        LOOSE
FRND:   LDA FA
        JZ  FRND9
        CALL ROUND
        LDA DP                  ; PACK wants the first digit in DIG+1, and DX to say what that one is worth
        XOR #DIG+2
        JNZ FRND1
        INC DX                  ; there is a 0 before it
        JMP FRND2
FRND1:  LDA DP
        XOR #DIG
        JNZ FRND2
        STC DIG,#0,#1           ; 9.99 became 10.0: a 1 and nothing but zeros
FRND2:  CALL PACK
FRND9:  RET FRND
; ---- V = a number from 0 up to V, by chance. Its 14 digits are seven digits of 100: each is a number below 128 that is asked for anew if it is 100 or more
        LOOSE
FRAN:   CALL VTOW
        STC XI,#FA+1
FRAN1:  STC CNT,#7
FRAN2:  CALL SHAKE
        DEC CNT
        JNZ FRAN2
        LDA SEED
        AND #127
        STA T
        SUB #100
        JNC FRAN1
        LDA T
        STA (XI)
        INC XI
        XOR #FA+8
        JNZ FRAN1
        STC FA+8,#0,#0
        STC FAG,#0
        STC FX,#63
        STC FS,#0
        CALL FROUND
        CALL FMUL
        RET FRAN
; ---- the next bit by chance. SEED is four cells in a row, and all of them move right by one bit. If a 1 falls out at the end, four of the bits are turned round. With
;      just these ($A3000000) it goes through every number of 32 bits but 0 before one comes again. And while nobody types MAIN counts SEED up, so how long he waited is in it
        LOOSE
SHAKE:  LDA SEED+3
        ADD #0
        SHR A
        STA SEED+3
        LDA SEED+2
        SHR A
        STA SEED+2
        LDA SEED+1
        SHR A
        STA SEED+1
        LDA SEED
        SHR A
        STA SEED
        JNC SHAKE9
        LDA #$A3
        XORS SEED+3
SHAKE9: RET SHAKE
