; ============================================================
;  FBMTEST: fbmath.asm's routines, one at a time, over the UART, for tools/test_fbmath.py.
;  Not in the flash: it is built and run on the model only.
;
;  Each request is an operation's byte and its numbers (4 bytes each: L H X E), and the answer
;  comes back the same way:
;       1 W T   T = W + T        5 W T   compare: 1 byte, 1 2 or 4
;       2 W T   T = W - T        6 T     TOINT
;       3 W T   T = W * T        7 T     MKWHOLE
;       4 W T   T = W / T        8 T     NUMTXT: a length, then the text
;       9 n text  FREAD: A, then how far SI moved, then T
;       10      the table of powers of ten: 39 numbers
;       11 T    INT             12 T    SQR
;       13 T    SIN   14 COS   15 TAN   16 ATN   17 LOG   18 EXP
;       0       stop
;  An error answers $EE and a letter: O for ?OV, D for ?DZ, F for ?FC.
; ============================================================
TL      = $00
TH      = $01
WL      = $02
WH      = $03
D       = $07
SI      = $1A
CH      = $1C
BP      = $35
D2      = $36
OPC     = $3D           ; the operation
CNT     = $3E
KB      = $3F           ; KEY's high half
RBR     = $F8
DLM     = $F9
FCR     = $FA
LCR     = $FB
MCR     = $FC
LSR     = $FD
LBUF    = $0100

        RETURNS $64,$7F

RESET:  JMP START

        INCLUDE fbmath.asm
        INCLUDE fbseq.asm

E_OV:   LDA #'O'
        JMP ERR
E_DZ:   LDA #'D'
        JMP ERR
E_FC:   LDA #'F'
ERR:    STA D2
        LDA #$EE
        CALL EMIT
        LDA D2
        CALL EMIT
        JMP MAIN

START:  LDA #$83
        STA LCR
        STA FCR
        LDA #4
        STA RBR
        LDA #0
        STA DLM
        LDA #$03
        STA LCR
        LDA #$22
        STA MCR
        CALL MKTENS
        CALL MKKONS
MAIN:   CALL KEY
        STA OPC
        JZ  DONE
        SUB #6
        JNC MAIN2       ; 6 up: one number, or none
        CALL GETW
        CALL GETT
        LDA OPC
        SUB #1
        JNZ MAIN11
        CALL FADD
        JMP PUTT
MAIN11: SUB #1
        JNZ MAIN12
        CALL FADD/FSUB
        JMP PUTT
MAIN12: SUB #1
        JNZ MAIN13
        CALL FMUL
        JMP PUTT
MAIN13: SUB #1
        JNZ MAIN14
        CALL FDIV
        JMP PUTT
MAIN14: CALL FCMP
        CALL EMIT
        JMP MAIN
MAIN2:  JNZ MAIN3
        CALL GETT       ; 6
        CALL TOINT
        JMP PUTT
MAIN3:  SUB #1
        JNZ MAIN4
        CALL GETT       ; 7
        CALL MKWHOLE
        JMP PUTT
MAIN4:  SUB #1
        JNZ MAIN5
        CALL GETT       ; 8
        CALL NUMTXT
        LDA #BUFEND
        SUB BP
        CALL EMIT
MAIN41: LML BP
        LDA M+
        CALL EMIT
        INC BP
        SUB #BUFEND
        JNZ MAIN41
        JMP MAIN
MAIN5:  SUB #1
        JNZ MAIN6
        CALL KEY        ; 9: the text into LBUF, and a 0 after it
        STA CNT
        STC SI,#0
MAIN51: LDA CNT
        JZ  MAIN52
        CALL KEY
        LML SI,#>LBUF   ; (LML leaves A as it is)
        STA M+
        INC SI
        DEC CNT
        JMP MAIN51
MAIN52: LML SI,#>LBUF
        STI #0
        STC SI,#0
        CALL FREAD
        CALL EMIT
        LDA SI
        CALL EMIT
        JMP PUTT
MAIN6:  SUB #1
        JNZ MAIN7
        STC CNT,#0      ; 10
MAIN61: LDA CNT
        CALL KT/TENT
        CALL PUTT4
        INC CNT
        SUB #39
        JNZ MAIN61
        JMP MAIN
MAIN7:  SUB #1          ; 11 up: a function of one number. CNT = the operation less 11
        STA CNT
        CALL GETT
        LDA CNT
        JNZ MAIN72
        CALL FINT
        JMP PUTT
MAIN72: SUB #1
        JNZ MAIN73
        CALL FSQR
        JMP PUTT
MAIN73: SUB #1
        JNZ MAIN74
        CALL FSIN
        JMP PUTT
MAIN74: SUB #1
        JNZ MAIN75
        CALL FSIN/FCOS
        JMP PUTT
MAIN75: SUB #1
        JNZ MAIN76
        CALL FTAN
        JMP PUTT
MAIN76: SUB #1
        JNZ MAIN77
        CALL FATN
        JMP PUTT
MAIN77: SUB #1
        JNZ MAIN78
        CALL FLOG
        JMP PUTT
MAIN78: SUB #1
        JNZ MAIN
        CALL FEXP
        JMP PUTT
DONE:   JMP DONE

PUTT:   LDA #1          ; a number comes after a 1, and an error after $EE
        CALL EMIT
        CALL PUTT4
        JMP MAIN
PUTT4:  LDA TL
        CALL EMIT
        LDA TH
        CALL EMIT
        LDA TX
        CALL EMIT
        LDA TE
        CALL EMIT
        RET PUTT4

GETW:   CALL KEY
        STA WL
        CALL KEY
        STA WH
        CALL KEY
        STA WX
        CALL KEY
        STA WE
        RET GETW
GETT:   CALL KEY
        STA TL
        CALL KEY
        STA TH
        CALL KEY
        STA TX
        CALL KEY
        STA TE
        RET GETT

; A byte comes as two keys, its high half and then its low half, each as a letter A to P (A is 0, P is 15).
; (The model takes a key of 0 to mean that no key is there, so a byte cannot be sent as itself.)
KEY:    CALL KEY0
        SUB #'A'
        ADD A
        ADD A
        ADD A
        ADD A
        STA KB
        CALL KEY0
        SUB #'A'
        OR  KB
        RET KEY

KEY0:   LDA LSR
        AND #$01
        JZ  KEY0
        LDA RBR
        RET KEY0

EMIT:   STA CH
EMIT0:  LDA LSR
        AND #$20
        JZ  EMIT0
        LDA CH
        STA RBR
        RET EMIT
