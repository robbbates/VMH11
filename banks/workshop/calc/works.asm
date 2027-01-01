; ============================================================
;  What can be done to a number. Each line of pages ONES and TWOS names one of these. W is the left number, if there are two, and V the other one. The answer is in V.
;  They end at DONE: see EVAL. The ones with an O_ in their line that PRO has too look for PRO first
; ============================================================
        MACRO WORK              ; the routine that does it
        CALL \1
        JMP DONE
        ENDM
        PLACE
E_NONE: JMP DONE                ; a parenthesis
        PLACE
E_SIN:  WORK FCOS/FSIN
        PLACE
E_COS:  WORK FCOS
        PLACE
E_TAN:  WORK FTAN
        PLACE
E_SINH: WORK FSINH
        PLACE
E_COSH: WORK FCOSH
        PLACE
E_TANH: WORK FTANH
        PLACE
E_ASIN: LDA #S_Y                ; the angle to the point with y = V
        CALL SAVEV
        CALL OTHER
        WORK FANGLE
        PLACE
E_ACOS: LDA #S_P                ; and with x = V
        CALL SAVEV
        CALL OTHER
        LDA #S_Y
        CALL SAVEV
        LDA #S_P
        CALL LOADV
        WORK FANGLE
        PLACE
E_ATAN: LDA #S_Y
        CALL SAVEV
        LDA #1
        CALL SMALL
        WORK FANGLE
        PLACE
E_ASINH: WORK FASINH
        PLACE
E_ACOSH: WORK FACOSH
        PLACE
E_ATANH: WORK FATANH
        PLACE
E_SQRT: WORK FSQRT
        PLACE
E_CBRT: WORK FCBRT
        PLACE
E_LOG:  WORK FLOGU/FLOG
        PLACE
E_TEN:  WORK FEXPE/FEXP
        PLACE
E_LN:   WORK FLNU/FLN
        PLACE
E_EXP:  WORK FEXPE
        PLACE
E_ABS:  WORK FABS
        PLACE
E_POW:  WORK FPOW
        PLACE
E_ROOT: WORK FCBRT/FROOT
        PLACE
E_NPR:  WORK FNPR
        PLACE
E_NCR:  WORK FNPR/FNCR
        PLACE
E_CHG:  WORK FCHG
        PLACE
E_TOP:  CALL FTOPOL
        STC SECF,#1
        JMP DONE
        PLACE
E_TOR:  CALL FTOREC
        STC SECF,#2
        JMP DONE
        PLACE
E_SQR:  WORK FSQR
        PLACE
E_CUB:  LDA #S_B
        CALL SAVEV
        CALL FSQR
        LDA #S_B
        CALL LOADV/LOADW
        WORK FMUL
        PLACE
E_REC:  WORK RECIP
        PLACE
E_FACT: WORK FFACT
        PLACE
E_PCT:  CALL FMUL               ; (W is 1, or what the percent is of: see NOW)
        LDA FA
        JZ  DONE
        DEC FA                  ; one less for its power is a hundredth
        JMP DONE
        PLACE
E_RND:  WORK FRND
        PLACE
E_RAN:  WORK FRAN
        PLACE
E_DMS:  WORK FDMS
        PLACE
E_DEG:  WORK FDMS/FDEG
; ---- these are PRO's too
        MACRO INPRO             ; where it goes on in PRO
        LDA LAY
        XOR #4
        JZ  \1
        ENDM
        PLACE
E_NEG:  INPRO PRONEG
        WORK FNEG
        LOOSE
PRONEG: CALL PNEG
        JMP DONE
        PLACE
E_ADD:  INPRO PROADD
        WORK FSUB/FADD
        LOOSE
PROADD: CALL PADD
        JMP DONE
        PLACE
E_SUB:  INPRO PROSUB
        WORK FSUB
        LOOSE
PROSUB: CALL PNEG
        CALL PADD
        JMP DONE
        PLACE
E_MUL:  INPRO PROMUL
        WORK FMUL
        LOOSE
PROMUL: CALL PMUL
        JMP DONE
        PLACE
E_DIV:  INPRO PRODIV
        WORK FDIV
        LOOSE
PRODIV: CALL PDIV
        LDA SGNQ
        JZ  DONE
        CALL PNEG
        JMP DONE
        PLACE
E_MOD:  INPRO PROMOD
        WORK FMOD
        LOOSE
PROMOD: CALL PDIV
        CALL RMTOV
        LDA SGNY
        JZ  DONE
        CALL PNEG
        JMP DONE
; ---- and these are only PRO's. AND, OR and XOR do all eight bits of a byte at once, as the ALU has them
        PLACE
E_AND:  LDA FB
        AND FA
        STA FA
        LDA FB+1
        AND FA+1
        STA FA+1
        LDA FB+2
        AND FA+2
        STA FA+2
        LDA FB+3
        AND FA+3
        STA FA+3
        JMP DONE
        PLACE
E_OR:   LDA FB
        ORS FA
        LDA FB+1
        ORS FA+1
        LDA FB+2
        ORS FA+2
        LDA FB+3
        ORS FA+3
        JMP DONE
        PLACE
E_XOR:  LDA FB
        XORS FA
        LDA FB+1
        XORS FA+1
        LDA FB+2
        XORS FA+2
        LDA FB+3
        XORS FA+3
        JMP DONE
        PLACE
E_NOT:  LDA #$FF                ; every bit turned round
        XORS FA
        LDA #$FF
        XORS FA+1
        LDA #$FF
        XORS FA+2
        LDA #$FF
        XORS FA+3
        JMP DONE
; ---- by one bit. Up: what comes in below is 0, or for ROL the bit that falls out at the top
        PLACE
E_SHL:  LDA #0
        JMP UPBIT
        PLACE
E_ROL:  CALL TOPBIT
UPBIT:  ADD #$FF                ; (the carry = was that not 0?)
        LDA FA
        ADC A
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
        JMP DONE
; ---- Down: what comes in at the top is 0, or the sign if there is one, or for ROR the bit that falls out below
        PLACE
E_SHR:  CALL BELOW
        JMP DNBIT
        PLACE
E_ROR:  LDA FA
        AND #1
DNBIT:  STA T
        LDA WBY                 ; from its highest byte down
        ADD #FA-1
        STA XI
        LDA T
        ADD #$FF
DNBIT1: LML XI
        LDA M+
        SHR A
        STA (XI)
        DEC XI
        XOR #FA-1
        JNZ DNBIT1
        JMP DONE
; ---- A = the highest bit of V, or 0
        LOOSE
TOPBIT: LDA WBY
        ADD #FA-1
        LML A
        LDA M+
        AND #$80
        RET TOPBIT
