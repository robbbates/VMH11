; ============================================================
;  The loader: a program's instructions, rewritten. riscv.asm says at its top (4) why.
;
;  Four bytes of a RISC-V become four of ours, in the same place. The first is the place of a routine, and what the other three are stands above that
;  routine in riscv.asm. tools/riscv_load.h does the same in C, a line for each, and tools/test_riscv.py holds the two together.
;
;  PC walks along the code and reads, and A (AL, AH) walks behind it and writes.
; ============================================================
W0      = T0            ; the four bytes as the compiler made them
W1      = T1
W2      = T2
W3      = T3
IL      = Q0            ; the number in it: its low byte,
IH      = Q1            ;   and bits 8 to 11, with the sign above them
FN      = Q2            ; three bits that say which of up to eight instructions of a kind it is
O0      = RA            ; the four bytes as they will be
O1      = RB
O2      = RD
O3      = N
DR      = $10           ; rd, rs1 and rs2: where each is in page $FE,
AR      = $11
BR      = $12
DN      = $13           ;   and its plain number
AN      = $14
BN      = $15
ROWN    = $16
THIRD_  = $17           ; of a load rd's number, and of a store rs2's
TOH     = $18           ; a target's high byte

; ---- The places of the routines, in rows of eight, by FN. A 0 is: no such routine. (No routine has place 0: the ROM begins there.)
TAB     = $FA00
T_R     = $00           ; rs1, rs2, rd
T_2     = $08           ;   the same with rd one of the two
T_M     = $10           ;   multiply and divide
T_I     = $18           ; rs1 and any number
T_L     = $20           ; loads, by 0 to 255,
                        ;   $28: -256 to -1, and $30: any other
T_S     = $40           ; stores, the same three
T_Z     = $60           ; branches that compare with x0: in this page, and $68: far
T_B     = $70           ; the others, and $78: far
T_SL    = $80           ; shifts by 31, 1, 2, 3, 4, 8, 16 and 24, and behind them by any other
T_SR    = $90
T_SA    = $A0

        LOOSE
TABLES: AT   TAB
        BYTES @ADD3,@SLL3,@SLT3,@SLTU3,@XOR3,@SRL3,@OR3,@AND3
        BYTES @ADD2,0,0,0,@XOR2,0,@OR2,0
        BYTES @MUL3,@MULH,@MULHSU,@MULHU,@DIV,@DIVU,@REM,@REMU
        BYTES @ADDI,0,@SLTI,@SLTIU,@XORI,0,@ORI,@ANDI
        BYTES @LBP,@LHP,@LWP,@ILL,@LBUP,@LHUP,@ILL,@ILL
        BYTES 0,0,@LWM,0,@LBUM,0,0,0
        BYTES @LBN,@LHN,@LWN,@ILL,@LBUN,@LHUN,@ILL,@ILL
        AT   TAB+T_S
        BYTES @SBP,@SHP,@SWP,@ILL,@ILL,@ILL,@ILL,@ILL
        BYTES @SBM,0,@SWM,0,0,0,0,0
        BYTES @SBN,@SHN,@SWN,@ILL,@ILL,@ILL,@ILL,@ILL
        AT   TAB+T_Z
        BYTES @BEQZ,@BNEZ,0,0,@BLTZ,@BGEZ,0,0
        BYTES @BEQZF,@BNEZF,0,0,@BLTZF,@BGEZF,0,0
        BYTES @BEQ,@BNE,@ILL,@ILL,@BLT,@BGE,@BLTU,@BGEU
        BYTES @BEQF,@BNEF,@ILL,@ILL,@BLTF,@BGEF,@BLTUF,@BGEUF
        BYTES 0,@SL1,@SL2,@SL3,@SL4,@SL8,@SL16,@SL24,@SLLI
        AT   TAB+T_SR
        BYTES @SR31,@SR1,@SR2,@SR3,@SR4,@SR8,@SR16,@SR24,@SRLI
        AT   TAB+T_SA
        BYTES @SA31,@SA1,@SA2,@SA3,0,0,@SA16,@SA24,@SRAI
        RET TABLES

; ---- O0 = the routine in row A. A has it too
        LOOSE
PICK:   OR  FN
PICK1:  LML A,#>TAB
        LDA M+
        STA O0
        RET PICK

; ---- All of a program, from $0100 up to CEL and CEH
        LOOSE
REWRITE:
        CALL TABLES
        STC PCL,#$FF            ; (NXA moves on first, and then reads)
        STC PCH,#$00
        STC AL,#<CODE0
        STC AH,#>CODE0
REW1:   LDA AL
        XOR CEL
        JNZ REW2
        LDA AH
        XOR CEH
        JNZ REW2
        RET REWRITE
REW2:   NXA PCL
        STA W0
        NXA PCL
        STA W1
        NXA PCL
        STA W2
        NXA PCL
        STA W3
; ---- take it apart
        LDA W0                  ; rd: four bits of byte 1, and below them the top bit of byte 0
        ADD A
        LDA W1
        ADC A
        AND #$1F
        STA DN
        STA THIRD_
        OR  #X
        STA DR
        STA O3
        LDA W1                  ; rs1: the same out of bytes 2 and 1
        ADD A
        LDA W2
        ADC A
        AND #$1F
        STA AN
        OR  #X
        STA AR
        STA O1
        LDA W1                  ; (what SHR brings in at the top, AND takes away)
        SHR A
        SHR A
        SHR A
        SHR A
        AND #7
        STA FN
        LDA W2                  ; the number: bits 0 to 3 from byte 2, and 4 to 11 from byte 3
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        STA IL
        LDA W3
        ADD A
        ADD A
        ADD A
        ADD A
        ORS IL
        STA O2
        AND #$1F                ; rs2 is its lowest five
        STA BN
        OR  #X
        STA BR
        LDA W3
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        XOR #8                  ; (the sign, bit 11, goes up: 8 to 15 become $F8 to $FF)
        SUB #8
        STA IH
; ---- what is it? From here on O1, O2 and O3 are rs1, the number's low byte and rd, and each kind changes what it wants otherwise
        LDA W0
        AND #$7F
        XOR #$13
        JZ  W_IMM
        XOR #$13^$33
        JZ  W_REG
        XOR #$33^$03
        JZ  W_LOAD
        XOR #$03^$23
        JZ  W_STORE
        XOR #$23^$63
        JZ  W_BRAN
        XOR #$63^$6F
        JZ  W_JAL
        XOR #$6F^$67
        JZ  W_JALR
        XOR #$67^$37
        JZ  W_LUI
        XOR #$37^$17
        JZ  W_AUI
        XOR #$17^$0F
        JZ  W_NOP               ; FENCE
        XOR #$0F^$73
        JNZ W_ILL
        LDA FN                  ; ECALL is $00000073, and EBREAK has a 1 as its number
        OR  IL
        JNZ W_ILL
        LDA #@ENV
        JMP W_AS
W_ILL:  LDA #@ILL
        JMP W_AS

; ---- it is done: O0 to O3 go to the program
W_NOP:  LDA #@NOP
W_AS:   STA O0
W_OUT:  LDA O0
        CALL POKE
        LDA O1
        CALL POKE
        LDA O2
        CALL POKE
        LDA O3
        CALL POKE
        JNZ REW1                ; (A is AL: see POKE)
        INC AH
        JMP REW1
        LOOSE
POKE:   STA SDT
        PUT AL
        INC AL
        RET POKE

; ---- rd and a register, and nothing else, by the routine A
W_DA:   STA O0
        LDA DR
        STA O1
        LDA AR
        STA O2
        JMP W_OUT

; ---- Any number of 12 bits, as GETBIG wants it. A = the number of the third register
W_BIG:  STA O3
        LDA IH
        SHR A                   ; bit 8 goes above the third,
        LDA #0
        SHR A
        ORS O3
        LDA IH                  ;   and 9 to 11 above rs1
        ADD A
        ADD A
        ADD A
        ADD A
        AND #$E0
        OR  AN
        STA O1
        JMP W_OUT

; ---- loads and stores: three rows, by how large the number is
W_STORE: CALL SPLIT
        STA O2
        LDA BN
        STA THIRD_
        LDA BR
        STA O3
        LDA #T_S
        JMP W_MEM
W_LOAD: LDA DN                  ; (a load that nobody wants)
        JZ  W_NOP
        LDA #T_L
W_MEM:  STA ROWN
        LDA IH
        JZ  W_MEM1
        XOR #$FF
        JNZ W_MEM2
        LDA ROWN
        OR  #8
        CALL PICK
        JNZ W_OUT
W_MEM2: LDA ROWN
        OR  #$10
        CALL PICK
        LDA THIRD_
        JMP W_BIG
W_MEM1: LDA ROWN
        CALL PICK,W_OUT
; ---- A store and a branch have the lowest five bits of the number where others have rd. A = IL
        LOOSE
SPLIT:  LDA W3
        AND #$0E
        ADD A
        ADD A
        ADD A
        ADD A
        OR  DN
        STA IL
        RET SPLIT

; ---- two registers
W_REG:  LDA DN
        JZ  W_NOP
        LDA BR
        STA O2
        LDA W3
        AND #2
        JNZ W_MUL
        LDA W3
        AND #$40
        JNZ W_SUB
        LDA DR                  ; is rd one of the two? Then O2 = the other one
        XOR AR
        JZ  W_REG2
        LDA DR
        XOR BR
        JNZ W_REG3
        LDA AR
        STA O2
W_REG2: LDA #T_2
        CALL PICK
        JZ  W_REG3
        LDA DR
        STA O1
        JMP W_OUT
W_REG3: LDA BR
        STA O2
        LDA #T_R
        CALL PICK,W_OUT
W_MUL:  LDA #T_M
        CALL PICK,W_OUT
W_SUB:  LDA FN
        JZ  W_SUB1
        LDA #@SRA3
        JMP W_AS
W_SUB1: LDA DR
        XOR BR
        JZ  W_SUB2
        LDA #@SUB3
        JMP W_AS
W_SUB2: LDA #@RSUB2
        JMP W_DA

; ---- a register and a number
W_IMM:  LDA DN
        JZ  W_NOP
        LDA FN
        JZ  W_ADDI
        XOR #1
        JZ  W_SL
        XOR #1^5
        JZ  W_SR
        XOR #5^7
        JZ  W_ANDI
        XOR #7^4
        JNZ W_IBIG
        LDA IL                  ; XOR with -1 is NOT
        AND IH
        XOR #$FF
        JNZ W_IBIG
        LDA #@NOTR
        JMP W_DA
W_IBIG: LDA #T_I
        CALL PICK
        LDA DN
        JMP W_BIG
W_ANDI: LDA IH
        JNZ W_IBIG
        LDA DR
        XOR AR
        JZ  W_ANDS
        LDA #@ANDN
        JMP W_AS
W_ANDS: LDA #@ANDR
        JMP W_AS
W_ADDI: LDA AN
        JZ  W_LI                ; x0 and a number is the number
        LDA IL
        OR  IH
        JZ  W_MV
        LDA DR
        XOR AR
        JNZ W_ADD1
        LDA IH                  ; rd is rs1
        JZ  W_INCR
        XOR #$FF
        JNZ W_IBIG
        LDA #@DECR
        JMP W_AS
W_INCR: LDA #@INCR
        JMP W_AS
W_ADD1: LDA IH
        JZ  W_ADDP
        XOR #$FF
        JNZ W_IBIG
        LDA #@ADDM
        JMP W_ADD2
W_ADDP: LDA #@ADDP
W_ADD2: STA O0
        LDA DR
        STA O2
        LDA IL
        STA O3
        JMP W_OUT
W_LI:   LDA IH
        STA O3
        JN  W_LIM
        LDA #@LI
        JMP W_LI1
W_LIM:  LDA #@LIM
W_LI1:  STA O0
        LDA DR
        STA O1
        JMP W_OUT
W_MV:   LDA DR
        XOR AR
        JZ  W_NOP
        LDA #@MV
        JMP W_DA

; ---- Shifts. By 1 to 4, 8, 16, 24 and 31 there are routines: which of the eight in a row is it?
W_SL:   LDA #T_SL
        JMP W_SH
W_SR:   LDA W3
        AND #$40
        JNZ W_SA
        LDA #T_SR
        JMP W_SH
W_SA:   LDA #T_SA
W_SH:   STA ROWN
        LDA BN
        JZ  W_MV                ; by 0
        XOR #31
        JZ  W_SH2               ; (A = 0)
        LDA BN
        SUB #5
        JC  W_SH1
        LDA BN
        AND #7
        JNZ W_SHN
        LDA BN                  ; 8, 16, 24: 5, 6, 7
        SHR A
        SHR A
        SHR A
        AND #3
        ADD #4
        JMP W_SH2
W_SH1:  LDA BN
W_SH2:  OR  ROWN
        CALL PICK/PICK1
        JZ  W_SHN
        LDA ROWN                ; to the left by 1 or 2, with rd and rs the same: there are routines for that, too
        XOR #T_SL
        JNZ W_SH3
        LDA DR
        XOR AR
        JNZ W_SH3
        LDA BN
        XOR #1
        JZ  W_SL1S
        XOR #1^2
        JZ  W_SL2S
W_SH3:  LDA O0
        JMP W_DA
W_SL1S: LDA #@SL1S
        JMP W_AS
W_SL2S: LDA #@SL2S
        JMP W_AS
W_SHN:  LDA ROWN                ; by any other number
        OR  #8
        CALL PICK/PICK1,W_OUT

; ---- LUI and AUIPC: 20 bits, which are bytes 3 and 2, and the upper half of byte 1. If what comes out has nothing above bit 15, it is a plain number
W_LUI:  LDA DN
        JZ  W_NOP
        STC O2,#0
        STC IH,#@LUI0
        STC FN,#@LUI1
        LDA W1
        AND #$F0
        STA W1
        JMP W_UP
W_AUI:  LDA DN
        JZ  W_NOP
        LDA AL
        STA O2
        STC IH,#@AUI0
        STC FN,#@AUI1
        LDA W1
        AND #$F0
        ADD AH
        STA W1
        LDA #0
        ADCS W2
        LDA #0
        ADCS W3
W_UP:   LDA W1
        STA O3
        LDA W2
        OR  W3
        JNZ W_UP1
        LDA #@LI
        JMP W_LI1
W_UP1:  LDA W1
        AND #$E0
        OR  DN
        STA O1
        LDA W2
        STA O2
        LDA W3
        STA O3
        LDA W1
        AND #$10
        JNZ W_UP2
        LDA IH
        JMP W_AS
W_UP2:  LDA FN
        JMP W_AS

; ---- Branches. The number has its bit 11 where rd's lowest bit would be, and bit 12 is the sign
W_BRAN: CALL SPLIT
        AND #$FE
        STA IL
        LDA IH
        AND #$F7
        STA IH
        LDA W0
        JNN W_BR1
        LDA #8
        ORS IH
W_BR1:  LDA AL
        ADD IL
        STA O3
        LDA AH
        ADC IH
        STA TOH
        XOR AH                  ; A = 0 in this page, and 8, the row behind it, if it is far
        JZ  W_BR2
        LDA #8
W_BR2:  STA ROWN
        LDA BN
        JNZ W_BR3
        LDA ROWN                ; with x0
        OR  #T_Z
        CALL PICK
        JZ  W_BR3               ; (BLTU and BGEU have none)
        LDA ROWN
        JZ  W_OUT
        LDA O3
        STA O2
        LDA TOH
        STA O3
        JMP W_OUT
W_BR3:  LDA ROWN
        OR  #T_B
        CALL PICK
        LDA BR
        STA O2
        LDA ROWN
        JZ  W_OUT
        LDA TOH                 ; far: the target's high byte goes above the two registers, and into the low byte's two lowest bits: see GETABF
        AND #$E0
        OR  AN
        STA O1
        LDA TOH
        AND #$1C
        ADD A
        ADD A
        ADD A
        OR  BN
        STA O2
        LDA TOH
        AND #3
        ORS O3                  ; (a target is a multiple of 4)
        JMP W_OUT

; ---- JAL. Its number is bits 1 to 10 where others have 0 to 11, bit 11 in byte 2, and 12 to 19 in bytes 2 and 1. We need 16 bits of it
W_JAL:  LDA W3
        SHR A
        SHR A
        SHR A
        SHR A
        AND #7
        STA IH
        LDA W2
        SHR A
        AND #8
        ORS IH
        LDA W1
        AND #$F0
        ORS IH
        LDA IL
        AND #$FE
        ADD AL
        STA O1
        LDA IH
        ADC AH
        STA O2
        LDA DN
        JZ  W_J
        XOR #1
        JZ  W_CALL
        LDA O2                  ; the way back in any other register
        STA O3
        LDA O1
        STA O2
        LDA DR
        STA O1
        LDA #@JALR3
        JMP W_AS
W_J:    LDA #@J
        JMP W_AS
W_CALL: LDA AL
        ADD #4
        STA O3
        LDA #@CALLR
        JMP W_AS
W_JALR: LDA IL
        OR  IH
        JNZ W_JRN
        LDA DN
        JZ  W_JR
        XOR #1
        JNZ W_JRN
        LDA #@CALLRS
        JMP W_AS
W_JR:   LDA AN
        XOR #1
        JZ  W_RET
        LDA #@JR
        JMP W_AS
W_RET:  LDA #@RETR
        JMP W_AS
W_JRN:  LDA #@JALRN
        STA O0
        LDA DN
        JMP W_BIG
