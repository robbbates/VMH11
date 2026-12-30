; ============================================================
;  Sums
;
;  EVAL: R0 to R3 = the value of W, 32 bits with a sign. The first value of a sum of two waits on the work stack, and so do sums that are not done.
;  What waits: N is the place of the operation. M = 2: X is where the second operand is. M = 0: both are there, the first one is in W and Y.
;  M = 1: there is only one.
; ============================================================
        LOOSE
EVAL:   CALL WPINIT
EVAL1:  CALL DEREF
        JZ  E_INST
        JN  EVAL3
        SUB #$40                ; a small number is $4000 and up. What is below that is an atom
        JC  E_EVALA
EVALB:  CALL VALUE
EVAL8:  CALL WPOP
        JZ  EVAL9
        LDA M
        JZ  EVAL7
        SUB #2
        JNZ EVAL6
        STA M                   ; the first is done: now the second
        COPY Y,R2
        COPY W,R0
        CALL WPUSH
        PEEK W,X
        LDA W+1
        JNZ EVAL1
        JMP E_INST
        LOOSE
EVAL9:  RET EVAL
        LOOSE
EVAL7:  COPY L0,W
        COPY L2,Y
EVAL6:  LDA N
        STA OPC
        WAYS O_ADD,O_SUB,O_MUL,O_DIV,O_MOD,O_REM,O_NEG,O_ABS,O_AND,O_CMP
        DISP
        LOOSE
EVAL3:  CALL FIRSTW_
        JZ  SUMS_
        LDA Y+1
        XOR #>BIG
        JNZ EVAL4
        LDA Y
        XOR #<BIG
        JZ  EVALB
EVAL4:  LDA Y+1                 ; the functors that are sums have a page of symbols for themselves
        XOR #>F_ADD
        JNZ SUMS_
        LDA Y
        SHR A
        SHR A
        SHR A
        AND #$1F
        ADD #<SUMS
        LML A,#>SUMS
        LDA M+
        STA N
        JZ  SUMS_
        LDA Y+                  ; how many arguments: byte 4 of the symbol
        ADD #3
        LMP
        LDA M+
        STA M
        LDA W                   ; W is the term's address and 1: so its first argument is at W + 1,
        ADD #3
        STA X
        LDA W+1
        ADC #0
        STA X+1                 ;   and the second at W + 3
        CALL WPUSH
        LDA #1
        ADDS W
        JNC EVAL5
        INC W+1
EVAL5:  PEEK Y,W
        LDA Y+1
        JZ  E_INST
        COPY W,Y
        JMP EVAL1
        LOOSE
SUMS_:  LDA NLIVE               ; none that is done here: the library has rules for the others. So this is a call, and the clause's frame is needed
        JN  SUMS2
        CALL FRAME
SUMS2:  INTO K_SUMS
        LOOSE
LOADBIG:                        ; R0 to R3 = the four bytes of the number W, which is a BIG
        LDM S
        STI #R0
LOADB1: LDA W                   ; (they may lie in two pages)
        ADD #1
        STA W
        JNC LOADB2
        INC W+1
LOADB2: LDA W+
        LMP
        LDA M+
        STA (S)
        INC S
        XOR #R0+4
        JNZ LOADB1
        RET LOADBIG
; ---- MKNUM: W = the number R0 to R3, a small one if it can be
        LOOSE
MKNUM:  LDA R1
        ADD A                   ; the sign goes into the carry
        LDA #0
        SBB #0                  ; 0 or $FF: what R2 and R3 have to be
        XOR R2
        JNZ MKNUM1
        LDA R2
        XOR R3
        JNZ MKNUM1
        LDA R1
        ADD #$20
        SUB #$40
        JNC MKNUM1
        LDA R1
        AND #$3F
        OR  #$40
        STA W+1
        LDA R0
        STA W
        RET MKNUM
        LOOSE
MKNUM1: CALL TOPW
        CONST Y,BIG
        CALL NEWST
        POKE X,R0
        LDA #2
        ADDS X
        JNC MKNUM2
        INC X+1
MKNUM2: POKE X,R2
        RET MKNUM

        PLACE
O_ADD:  LDA L3
        XOR R3
        STA N                   ; (its top bit: the signs differ, and then it always fits)
        LDA L0
        ADDS R0
        LDA L1
        ADCS R1
        LDA L2
        ADCS R2
        LDA L3
        ADCS R3
        XOR L3
        JNN EVAL8
        LDA N
        JN  EVAL8
        JMP E_OVER
        PLACE
O_SUB:  CALL OPPOS              ; the opposite is added
        JMP O_ADD
        PLACE
O_NEG:  CALL OPPOS,EVAL8
        LOOSE
OPPOS:  LDM S
        STI #R0
        CALL NEGATE
        LDA R3                  ; (one number has no opposite: -2147483648)
        XOR #$80
        OR  R2
        OR  R1
        OR  R0
        JZ  E_OVER
        RET OPPOS
        PLACE
O_ABS:  LDA R3
        JNN EVAL8
        JMP O_NEG
; ---- NEGATE: the four bytes at the cell S, changed to their opposite
        LOOSE
NEGATE: LDM CNT
        STI #4
        ADD #0
NEGAT1: LML S
        LDA #0
        SBB M+
        STA (S)
        INC S
        DEC CNT
        JNZ NEGAT1
        RET NEGATE
        LOOSE
POSIT:  LDA L3                  ; both without their signs
        JNN POSIT1
        LDM S
        STI #L0
        CALL NEGATE
POSIT1: LDA R3
        JNN POSIT2
        LDM S
        STI #R0
        CALL NEGATE
POSIT2: RET POSIT
; ---- times: as on paper, but in twos. For every 1 in L, R is added to Q, and R is doubled each time
        PLACE
O_MUL:  LDA L3
        XOR R3
        STA SGN
        CALL POSIT
        CALL MUL
QSIGN:  COPY R0,Q0              ; what is in Q,
        COPY R2,Q2
O_SIGN: LDA SGN                 ; R gets its sign
        JNN EVAL8
        LDM S
        STI #R0
        CALL NEGATE,EVAL8
        LOOSE
MUL:    LDM Q0
        STI #0
        STI #0
        STI #0
        STI #0
MUL1:   LDA L0                  ; nothing left in L? Then it is done
        OR  L1
        OR  L2
        OR  L3
        JZ  MUL9
        LDA L3
        SHR A                   ; (SHR A brings in the carry at the top. Here that is whatever it was before)
        AND #$7F
        STA L3
        LDA L2
        SHR A
        STA L2
        LDA L1
        SHR A
        STA L1
        LDA L0
        SHR A
        STA L0
        JNC MUL2
        LDA R3                  ; (R has lost its top?)
        JN  E_OVER
        LDA R0
        ADDS Q0
        LDA R1
        ADCS Q1
        LDA R2
        ADCS Q2
        LDA R3
        ADCS Q3
        JN  E_OVER
MUL2:   LDA R3
        AND #$C0
        JNZ MUL3
        LDA R0
        ADDS R0
        LDA R1
        ADCS R1
        LDA R2
        ADCS R2
        LDA R3
        ADCS R3
        JMP MUL1
        LOOSE
MUL3:   LDM R3                  ; R cannot be doubled: that is only wrong if it is needed again
        STI #$80
        JMP MUL1
        LOOSE
MUL9:   RET MUL
; ---- divided by: L / R. What comes out is in L, and what is left over in Q
        LOOSE
DIVIDE: LDA R0
        OR  R1
        OR  R2
        OR  R3
        JZ  E_DIV0
        LDM Q0
        STI #0
        STI #0
        STI #0
        STI #0
        LDM CNT
        STI #32
DIV1:   LDA L3                  ; eight 0s at the top at once
        JNZ DIV2
        LDA CNT
        SUB #8
        STA CNT
        JZ  DIV9
        LDA L2
        STA L3
        LDA L1
        STA L2
        LDA L0
        STA L1
        LDM L0
        STI #0
        JMP DIV1
        LOOSE
DIV9:   RET DIVIDE
        LOOSE
DIV2:   LDA L0
        ADDS L0
        LDA L1
        ADCS L1
        LDA L2
        ADCS L2
        LDA L3
        ADCS L3
        LDA Q0
        ADCS Q0
        LDA Q1
        ADCS Q1
        LDA Q2
        ADCS Q2
        LDA Q3
        ADCS Q3
        LDA Q0                  ; does R go into it?
        SUB R0
        STA X
        LDA Q1
        SBB R1
        STA X+1
        LDA Q2
        SBB R2
        STA Y
        LDA Q3
        SBB R3
        JC  DIV3
        STA Q3
        LDA Y
        STA Q2
        COPY Q0,X
        INC L0
DIV3:   DEC CNT
        JNZ DIV2
        RET DIVIDE
        PLACE
O_DIV:  LDA L3
        XOR R3
        STA SGN
        CALL POSIT
        CALL DIVIDE
        COPY R0,L0
        COPY R2,L2
        JMP O_SIGN
        PLACE
O_REM:  LDA L3                  ; what is left over has the sign of the first
        STA SGN
        CALL POSIT
        CALL DIVIDE,QSIGN
        PLACE
O_MOD:  LDA R3                  ; what is left over has the sign of the second: so if the two signs differ, it is the second less that
        STA SGN
        XOR L3
        STA N
        CALL POSIT
        CALL DIVIDE
        LDA Q0
        OR  Q1
        OR  Q2
        OR  Q3
        JZ  QSIGN
        LDA N
        JNN QSIGN
        LDA R0
        SUB Q0
        STA R0
        LDA R1
        SBB Q1
        STA R1
        LDA R2
        SBB Q2
        STA R2
        LDA R3
        SBB Q3
        STA R3
        JMP O_SIGN
        PLACE
O_AND:  LDA L0
        AND R0
        STA R0
        LDA L1
        AND R1
        STA R1
        LDA L2
        AND R2
        STA R2
        LDA L3
        AND R3
        STA R3
        JMP EVAL8
; ---- CMP32: A = 1: L is less than R. 2: they are the same. 4: L is more
        LOOSE
CMP32:  LDA L3
        XOR R3
        JN  CMP323
        LDA L0
        SUB R0
        STA Q0
        LDA L1
        SBB R1
        ORS Q0
        LDA L2
        SBB R2
        ORS Q0
        LDA L3
        SBB R3
        JC  CMP321
        OR  Q0
        JZ  CMP322
CMP324: LDA #4
        RET CMP32
        LOOSE
CMP323: LDA L3
        JNN CMP324
CMP321: LDA #1
        RET CMP32
        LOOSE
CMP322: LDA #2
        RET CMP32

        PLACE
P_IS:   CALL DEREF/ARG2         ; X is Sum
        CALL EVAL
        CALL MKNUM
        JMP ANS1
; ---- The six that compare sums, and the eight that ask what a term is. After its place each symbol has a byte that says which answers are right:
;      for sums less is 1, the same 2, and more 4, and a term is of a kind if its bit is on: see P_TYPES. MAR is still there: see GOF
        PLACE
P_COMPS:
        LDA M+
        STA D
        CALL EVAL/EVAL2,OK      ; (it does not come back: O_CMP goes on)
        PLACE
P_ORDS: LDA M+                  ; the six that compare terms: the same byte, but the rest is in the core
        STA D
        LDA NLIVE
        JN  ORDS1
        CALL FRAME
ORDS1:  INTO K_ORDS
        PLACE
P_TYPES:
        LDA M+
        STA D
        CALL DEREF/ARG1
        CALL RANK               ; 0 a variable, 1 a number, 2 an atom, 3 with parts: the bit with that number is looked at
        STA M
TYPES1: LDA M
        JZ  TYPES2
        DEC M
        LDA D
        SHR A
        STA D
        JMP TYPES1
        LOOSE
TYPES2: LDA #1
        JMP COMPS9
        PLACE
P_UNIFY:                        ; A = B
        CALL DEREF/ARG1
        LDA #2
        JMP ANSN
        LOOSE
EVAL2:  CALL WPINIT             ; the two arguments, as if they were a sum: the second one waits
        CONST X,ARGS+2
        LDM N
        STI #@O_CMP
        STI #2
        CALL WPUSH
        CALL DEREF/ARG1,EVAL1
        PLACE
O_CMP:  CALL CMP32
COMPS9: AND D
        JZ  FAIL
        JMP OK
        LOOSE
ANS1:   LDA #0                  ; W is what the built-in predicate has found. It succeeds if that can be made equal to the argument at A
ANSN:   CALL ARGX
        CALL UNIFY
        JNZ FAIL
        JMP OK
        LOOSE
ARGX:   STA N                   ; X = the argument that starts at byte A of ARGS
        LML A,#>ARGS
        LDA M+
        STA X
        LML N,#>ARGS
        INM
        LDA M+
        STA X+1
        RET ARGX

; ---- RANK: what W is
        LOOSE
RANK:   CALL DEREF              ; A = 0 for a variable, 1 for a number, 2 for an atom, 3 for what has parts: then Y = its functor, and S = where the parts are
        JZ  RANK9
        JN  RANK1
        SUB #$40
        LDA #1
        ADC #0
        RET RANK
        LOOSE
RANK1:  CALL FIRSTW_
        JZ  RANK3
        LDA Y
        XOR #<BIG
        JNZ RANK2
        LDA Y+1
        XOR #>BIG
        JNZ RANK2
        LDA #1
RANK9:  RET RANK
        LOOSE
RANK2:  LDA W
        ADD #1
        STA S
        LDA W+1
        ADC #0
        STA S+1
        LDA #3
        RET RANK
        LOOSE
RANK3:  CONST Y,F_DOT           ; a pair
        LDA W
        SUB #1
        STA S
        LDA W+1
        STA S+1
        LDA #3
        RET RANK
; ---- VALUE: R0 to R3 = the number W
        LOOSE
VALUE:  LDA W+1
        JN  VALUE1
        XOR #$60                ; a small number: 14 bits, and the top one is the sign
        SUB #$20
        STA R1
        LDA W
        STA R0
        LDA #0                  ; (the carry is still that of the SUB: it is on for a negative one)
        SBB #0
        STA R2
        STA R3
        RET VALUE
        LOOSE
VALUE1: CALL LOADBIG
        RET VALUE
