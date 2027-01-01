; ============================================================
;  PRO: whole numbers of 8, 16 or 32 bits
; ============================================================
;
; A number is four bytes, the lowest first, in the first four cells of V or W, and in the first four bytes of a slot. If it is to have 8 or 16 bits, the bytes above
; are 0: CUT sees to that after everything. Whether it has a sign is not in it. $FF is 255 or -1, as S/U says, and only / and mod, SHR and what is written look at that.

; ---- only WBY bytes of V stay
        LOOSE
CUT:    LDA WBY
CUT1:   XOR #4
        JZ  CUT9
        XOR #4                  ; (that undoes it)
        ADD #FA
        STA XI
        LDA #0
        STA (XI)
        LDA XI
        SUB #FA-1
        JMP CUT1
CUT9:   RET CUT
; ---- A = $80 if V is below 0: its top bit is 1, and numbers have a sign
        LOOSE
BELOW:  LDA SGND
        JZ  BELOW9
        LDA WBY
        ADD #FA-1
        LML A
        LDA M+
        AND #$80
BELOW9: RET BELOW
; ---- V = -V: 0 less V
        LOOSE
PNEG:   STC XI,#FA
        STC CNT,#4
        LDA #0
        SUB #0                  ; (the carry is 0)
PNEG1:  LDA #0
        LML XI
        SBB M+
        STA (XI)
        INC XI
        DEC CNT
        JNZ PNEG1
        CALL CUT
        RET PNEG
; ---- V = V times DV, and CY. What does not fit into WBY bytes is in CY afterwards, or not 0 there at least
        LOOSE
MULB:   CALL POLL
        STC XI,#FA
        STC CNT,#4
MULB1:  LML XI                  ; one byte times DV is two bytes, D2 and D1: eight questions, as in FMUL
        LDA M+
        STA D1
        STC D2,#0
        STC I,#8
        LDA #0
        SUB #0
MULB2:  LDA D1                  ; the lowest bit goes out below, and the sum moves down after it
        SHR A
        STA D1
        LDA D2
        JNC MULB3
        ADD DV
MULB3:  SHR A
        STA D2
        DEC I
        JNZ MULB2
        LDA D1                  ; (and the last one)
        SHR A
        ADD CY
        STA (XI)
        LDA D2
        ADC #0
        STA CY
        INC XI
        SUB #FA
        XOR WBY
        JNZ MULB4
        LDA CY                  ; here ends the number
        STA T3
MULB4:  DEC CNT
        JNZ MULB1
        LDA T3
        STA CY
        RET MULB
; ---- V = V divided by DV, and REMN = what is left. A bit at a time, from the top: REMN takes the next bit in from below, and if DV goes into it, it is taken away, and
;      the answer has a 1 there. V moves up, and the answer comes in behind it
        LOOSE
DIVB:   CALL POLL
        STC REMN,#0
        STC CNT,#32
DIVB1:  LDA FA
        ADD A
        STA FA
        LDA FA+1
        ADC A
        STA FA+1
        LDA FA+2
        ADC A
        STA FA+2
        LDA FA+3
        ADC A
        STA FA+3
        LDA REMN
        ADC A
        STA REMN
        SUB DV
        JC  DIVB2
        STA REMN
        INC FA
DIVB2:  DEC CNT
        JNZ DIVB1
        RET DIVB

; ============================================================
;  In and out of PRO. The value goes along: into PRO its whole part, as much of it as a number holds, and back as it reads there
; ============================================================
; ---- M goes too. But if PRO has not changed its own M, then on the way back the old one is still there, with all it had behind the point
        LOOSE
INTOP:  LDA #MEM
        CALL LOADV/LOADVK
        CALL WHOLEN
        LDA #PMEM
        CALL SAVEP
        STC PMSET,#0
        VX
        CALL WHOLEN
        XV
        RET INTOP
        LOOSE
OUTOFP: LDA PMSET
        JZ  OUTOF1
        LDA #PMEM
        CALL LOADV/LOADVK
        CALL NUMBER
        LDA #MEM
        CALL SAVEV/SAVEVK
OUTOF1: VX
        CALL NUMBER
        XV
        RET OUTOFP
; ---- the four bytes of V go to slot A of page KEEP (PMEM has only room for those)
        LOOSE
SAVEP:  STA XI
        STC YI,#FA
SAVEP1: LML YI
        LDA M+
        LML XI,#KEEP
        STA M+
        INC XI
        INC YI
        XOR #FA+4
        JNZ SAVEP1
        RET SAVEP
; ---- V as a number of this calculator becomes one of PRO's. First what is left of it by 2 to the 32nd, and then 100 times and the next digit, as on paper
        LOOSE
WHOLEN: CALL FINT
        CALL VTOW
        LDA #K_2_32
        CALL LOADV
        CALL FMOD
        LDA FA
        AND #$80
        STA SGNQ
        CALL VTOW
        LDA FB
        AND #$7F
        SUB #63
        STA J                   ; J = how many digits of 100 it has
        JNC WHOLE2A
        STC J,#0
WHOLE2A: CALL ZERO
        STC DV,#100
        STC QL,#FB+1
WHOLE3: LDA J
        JZ  WHOLE4
        LML QL
        LDA M+
        STA CY
        LDA WBY                 ; (it is cut at the end, so here all four bytes count)
        STA T2
        STC WBY,#4
        CALL MULB
        LDA T2
        STA WBY
        INC QL
        DEC J
        JMP WHOLE3
WHOLE4: LDA SGNQ
        JZ  WHOLE5
        CALL PNEG
WHOLE5: CALL CUT
        RET WHOLEN
; ---- and back. Divided by 100 five times, the digits come out from the last to the first
        LOOSE
NUMBER: CALL BELOW
        STA SGNQ
        JZ  NUMBE1
        CALL PNEG
NUMBE1: STC DV,#100
        STC QL,#FB+5
NUMBE2: CALL DIVB
        LDA REMN
        STA (QL)
        DEC QL
        XOR #FB
        JNZ NUMBE2
        CALL ZERO
NUMBE3: INC QL
        ADD #FA-FB+256
        STA XI
        LML QL
        LDA M+
        STA (XI)
        LDA QL
        XOR #FB+5
        JNZ NUMBE3
        STC FX,#68              ; the first of five digits is worth 100 to the 4th
        LDA SGNQ
        STA FS
        CALL FROUND             ; (that takes the zeros away from before it)
        RET NUMBER

; ============================================================
;  A number that is being typed, and how one is written
; ============================================================
; ---- A digit came (see K_DIG). If the number gets too long, it goes again
        LOOSE
PDIG:   CALL LONE0
        LDA KOP
        CALL PUTC
        CALL PSCAN
        JZ  PDIG1
        DEC TE
        JMP MAIN
PDIG1:  XV
        JMP MAIN
; ---- One was taken back
        LOOSE
PRONUM: LDA LAY
        XOR #4
        JNZ PRONU9
        CALL PSCAN
        XV
PRONU9: RET PRONUM
; ---- V = the number from OPST on. A = 0: it has room in WBY bytes
        LOOSE
PSCAN:  CALL ZERO
        LDA BASE
        STA DV
        LDA OPST
        STA TP
PSCAN1: CALL SCANC
        JZ  PSCAN9
        STA KOP
        CALL DIGVAL
        LDA D1
        STA CY
        CALL MULB
        LDA CY
        JZ  PSCAN1
PSCAN9: RET PSCAN

; ---- V goes to NB, from its end to its start: NBS and NBL, as WRITE has it. In base DV, with GSEP after each GRP digits, and at least GFIX digits
        LOOSE
DIGITP: STC YI,#NB+48
        STC J,#0                ; J: how many digits so far
        LDA GRP
        STA T3
DIGIT1: CALL DIVB
        LDA T3
        JNZ DIGIT2
        LDA GRP
        STA T3
        LDA GSEP
        CALL PUTB
DIGIT2: DEC T3
        LDA REMN
        SUB #10
        JC  DIGIT3
        ADD #7                  ; (between the 9 and the A there are seven others)
DIGIT3: ADD #10+'0'
        CALL PUTB
        INC J
        SUB GFIX
        JC  DIGIT1
        LDA FA
        OR  FA+1
        OR  FA+2
        OR  FA+3
        JNZ DIGIT1
        CALL PUTEND
        RET DIGITP
        LOOSE
PUTB:   STA T
        DEC YI
        LDA T
        LML YI,#ROWBUF
        STA M+
        RET PUTB
        LOOSE
PUTEND: LDA YI
        STA NBS
        LDA #NB+48
        SUB NBS
        STA NBL
        RET PUTEND
; ---- V in base A, as the screen has it. WRITEP: in the base that is typed, and without groups: that is for the sum's text
        LOOSE
WRITEP: LDA BASE
        STA DV
        STC GRP,#99
        STC GFIX,#1
        JMP WRITP9
WRITEB: STA DV                  ; (CALL WRITEP/WRITEB)
        STC GRP,#3,#' '         ; (and GSEP)
        STC GFIX,#1
        XOR #10
        JZ  WRITP1
        XOR #10^8
        JZ  WRITP9
        STC GRP,#4              ; HEX and BIN show all their digits
        LDA WBY
        ADD A
        STA GFIX
        LDA DV
        XOR #2
        JNZ WRITP9
        LDA GFIX
        ADD A
        ADD A
        STA GFIX
        JMP WRITP9
WRITP1: STC GSEP,#44
WRITP9: CALL DIGITP
        RET WRITEP
; ---- V with its sign
        LOOSE
WRITEM: STC SGNQ,#0
        LDA SGND
        STA J
        STC SGND,#1
        CALL BELOW
        STA SGNQ
        LDA J
        STA SGND
        LDA SGNQ
        JZ  WRITM1
        CALL PNEG
WRITM1: LDA #10
        CALL WRITEP/WRITEB
        LDA SGNQ
        JZ  WRITM9
        LDA #'-'
        CALL PUTB
        CALL PUTEND
WRITM9: RET WRITEM

; ---- The top half: the value five times, and M
        LOOSE
ROWPRO: LDA ROW
        XOR #7
        JZ  ROWSUM
        LDA ROW
        XOR #6
        JZ  LAYRO9
        LDA ROW
        XOR BROW
        JNZ RPRO0
        PRINT 31,">"
RPRO0:  LDA ROW
        XOR #1
        JZ  RPRO1
        XOR #1^2
        JZ  RPRO2
        XOR #2^3
        JZ  RPRO3
        XOR #3^4
        JZ  RPRO4
        PRINT 32,"BIN"
        LDA #2
        JMP RPRO8
RPRO4:  PRINT 32,"OCT"
        LDA #8
        JMP RPRO8
RPRO3:  PRINT 32,"HEX"
        LDA #16
        JMP RPRO8
RPRO1:  PRINT 32,"DEC"
        LDA #10
RPRO8:  STA DV
        LDA MSG                 ; what is wrong stands where the value is
        JZ  RPRO9
        LDA ROW
        XOR BROW
        JNZ RPRO9
        LDA MSG
        JMP ROWMSG
RPRO9:  VX
        LDA DV
        CALL WRITEP/WRITEB
        STC ENDC,#NUMEND
        JMP ROWNU3
RPRO2:  LDA #PMEM               ; M stands at the left of the second one. It is in the base that is typed, but BIN would be too long
        CALL LOADV/LOADVK
        LDA FA
        OR  FA+1
        OR  FA+2
        OR  FA+3
        JZ  RPRO2B
        PRINT 1,"M"
        LDA BASE
        XOR #2
        JNZ RPRO2A
        LDA #16^2
RPRO2A: XOR #2
        CALL WRITEP/WRITEB
        STC ENDC,#24
        CALL RIGHT
RPRO2B: PRINT 32,"+/-"
        VX
        CALL WRITEM
        STC ENDC,#NUMEND
        JMP ROWNU3

; ============================================================
;  What its buttons do
; ============================================================
; ---- HEX, DEC, OCT and BIN: what is typed from now on is in that base
        PLACE
K_BASE: CALL SETTLE
        LDA KOP
        STA BASE
        CALL FRESH
        JMP MAIN
; ---- 8, 16 and 32 bits, and then 8 again. That is the one time that something can be too long: it is cut off, of M too
        PLACE
K_BITS: CALL SETTLE
        LDA WBY
        ADD A
        STA WBY
        XOR #8
        JNZ KBITS2
        STC WBY,#1
        VX
        CALL CUT
        XV
        LDA #PMEM
        CALL LOADV/LOADVK
        LDA FA+1
        OR  FA+2
        OR  FA+3
        JZ  KBITS2              ; (then nothing goes)
        CALL CUT
        LDA #PMEM
        CALL SAVEP
        STC PMSET,#1
KBITS2: LDA STATE               ; the number may be another one now, and its text with it
        XOR #SETTLED
        JZ  KBITS3
        XOR #SETTLED^RESULT
        JNZ MAIN
KBITS3: CALL NEWSUM
        STC STATE,#BARE
        JMP MAIN
        PLACE
K_SIGNS: LDA #1
        XORS SGND
        JMP MAIN
; ---- STO, M+ and M- here: from K_MEM
        LOOSE
PROMEM: LDA #PMEM
        CALL LOADV/LOADWK
        VX
        LDA KOP
        XOR #1
        JZ  PROME2
        XOR #1^2
        JZ  PROME1
        CALL PNEG
PROME1: CALL PADD
        CALL CUT
PROME2: LDA #PMEM
        CALL SAVEP
        STC PMSET,#1
        JMP MAIN

; ============================================================
;  Its sums. V = W and V put together
; ============================================================
        LOOSE
PADD:   LDA FB
        ADDS FA
        LDA FB+1
        ADCS FA+1
        LDA FB+2
        ADCS FA+2
        LDA FB+3
        ADCS FA+3
        RET PADD
; ---- * : W moves up by one bit at a time, and is added if the lowest bit of V, which moves down, was a 1
        LOOSE
PMUL:   STC RM,#0,#0
        STC RM+2,#0,#0
        STC CNT,#32
PMUL1:  CALL POLL
        LDA FA+3
        ADD #0                  ; (the carry is 0)
        SHR A
        STA FA+3
        LDA FA+2
        SHR A
        STA FA+2
        LDA FA+1
        SHR A
        STA FA+1
        LDA FA
        SHR A
        STA FA
        JNC PMUL2
        LDA FB
        ADDS RM
        LDA FB+1
        ADCS RM+1
        LDA FB+2
        ADCS RM+2
        LDA FB+3
        ADCS RM+3
PMUL2:  LDA FB
        ADD A
        STA FB
        LDA FB+1
        ADC A
        STA FB+1
        LDA FB+2
        ADC A
        STA FB+2
        LDA FB+3
        ADC A
        STA FB+3
        DEC CNT
        JNZ PMUL1
        CALL RMTOV
        RET PMUL
        LOOSE
RMTOV:  LDA RM
        STA FA
        LDA RM+1
        STA FA+1
        LDA RM+2
        STA FA+2
        LDA RM+3
        STA FA+3
        RET RMTOV
; ---- / and mod: V = W / V, and RM = what is left. With signs it divides the numbers without them, and the answer gets a sign if only one of them had one. What is left has W's
        LOOSE
PDIV:   LDA FA
        OR  FA+1
        OR  FA+2
        OR  FA+3
        JZ  BYZERO
        CALL BELOW
        STA SGNQ
        JZ  PDIV1
        CALL PNEG
PDIV1:  CALL SWAP4
        CALL CUT                ; now V is what was W. (Since then the numbers may have become shorter)
        CALL BELOW
        STA SGNY
        JZ  PDIV2
        XORS SGNQ
        CALL PNEG
PDIV2:  STC RM,#0,#0
        STC RM+2,#0,#0
        STC CNT,#32
PDIV3:  CALL POLL
        LDA FA                  ; see DIVB: the same with four bytes for what is left
        ADD A
        STA FA
        LDA FA+1
        ADC A
        STA FA+1
        LDA FA+2
        ADC A
        STA FA+2
        LDA FA+3
        ADC A
        STA FA+3
        LDA RM
        ADC A
        STA RM
        LDA RM+1
        ADC A
        STA RM+1
        LDA RM+2
        ADC A
        STA RM+2
        LDA RM+3
        ADC A
        STA RM+3
        LDA #0
        ADC A
        STA T3                  ; (a 33rd bit)
        LDA RM
        SUB FB
        STA QD
        LDA RM+1
        SBB FB+1
        STA QD+1
        LDA RM+2
        SBB FB+2
        STA QD+2
        LDA RM+3
        SBB FB+3
        STA QD+3
        LDA T3
        SBB #0
        JC  PDIV4
        LDA QD
        STA RM
        LDA QD+1
        STA RM+1
        LDA QD+2
        STA RM+2
        LDA QD+3
        STA RM+3
        INC FA
PDIV4:  DEC CNT
        JNZ PDIV3
        RET PDIV
; ---- V and W change places
        LOOSE
SWAP4:  STC XI,#FA
        STC YI,#FB
SWAP41: LML XI
        LDA M+
        STA T
        LML YI
        LDA M+
        STA (XI)
        LDA T
        STA (YI)
        INC YI
        INC XI
        XOR #FA+4
        JNZ SWAP41
        RET SWAP4
