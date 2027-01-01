; ============================================================
;  The RCA 1802: every one of its 255 instructions. elf.asm takes this file in.
;
;  WHERE ITS REGISTERS ARE. The 16 of 16 bits lie in page $FE, each as two cells, low half first: R0L R0H R1L R1H ... Each of the 1802's codes
;  has a place of its own in the ROM, where DISP goes by the code itself. So "GLO 7" never has to work out which register a 7 is: its place has
;  R7L written in it. That is why there are 16 pieces of nearly everything here, written once as a macro.
;
;  Which of them is the program counter is a number too, P, and SEP changes it. PP holds the address of that register's low half in page $FE and
;  PPH that of its high half. XP and XPH are the same for X. The program counter has no other home: so nothing goes wrong when a program does
;  sums with the register it is running on, or when X and P are the same one (as in the usual way to OUT a constant).
;  While an instruction is being done, its register holds the address BEHIND the instruction's first byte, as on the real one.
;
;  FROM ONE INSTRUCTION TO THE NEXT takes 11 steps, NEXT:
;       LML PP          MAR is at the low half of the program counter
;       INC M+          one more. MAR is at the high half now, and A is the new low half
;       SUB #1          A is the old one: the address of the instruction. It borrows if the new one is 0: a page is over
;       LMPD JNC        MAR = that address, and go to the place of the code that is there
;
;  THE HOOK. No piece goes to NEXT by itself. It ends with a DISP on a cell that is called VEC. That holds $C4, and NEXT stands in the place of the
;  code $C4, for $C4 is NOP, and doing nothing and going on is the same thing. So that is 2 steps, as long as MAR is at a VEC already:
;  therefore there are three of them, each right behind a cell that many pieces store last: D, DF and the two halves of PP.
;  When time matters (a picture, a lamp that has to blink as it did) the ROM puts $68 there. That is the only code that the 1802 does not have. Its
;  place counts the time, and does EVENT when something is due. When time does not matter (Elf/OS) nothing is counted, and it costs nothing.
;  NOTE: in the plain counting, NOP itself takes no time. Where a cycle matters, while a picture is sent, COUNTX counts it too.
;
;  $68 is also how 1802 code calls this ROM: $68 and a byte nn is a TRAP, and goes to the piece at PLACE $68,nn. The BIOS is made of them.
;
;  CARRY is 0 whenever a piece begins: LMPD JNC would not have gone there otherwise.
; ============================================================

; ---- On to the next instruction, with MAR anywhere
        MACRO NXT
        LDM VEC
        DISP
        ENDM
; ---- the same for an instruction of 3 machine cycles, and not 2
        MACRO NXT3
        LDM VECL
        DISP
        ENDM
; ---- A = the byte behind the instruction, and the program counter moves on. Carry: it has come to a new page, and PPH's cell does not know yet.
;      The end of the piece has to see to that: with NXTP if nothing has touched the carry, else with PAGE
        MACRO IMM
        LML PP
        INC M+
        SUB #1
        LMPA
        ENDM
; ---- store D, and on. If there is a carry, the program counter's page is one more
        MACRO DNXTP
        STA DD+
        DISP JNC
        JMP PAGEUP
        ENDM
; ---- A = the byte that X points at
        MACRO ATX
        LML XP
        LDA M+
        LMPA
        ENDM
; ---- A is a sum's result, and the carry is its 9th bit: D and DF, and on. SBB A is 0 - carry: $00 or $FF, and that is how DF is kept
        MACRO SUMMED
        STA DD
        SBB A
        STA DF+
        DISP
        ENDM
; ---- the same after SUB or SBB. VMH11's carry says "borrowed", and the 1802's DF says "did not"
        MACRO TAKEN
        STA DD
        SBB A
        XOR #$FF
        STA DF+
        DISP
        ENDM
; ---- store A where register \1 points. MAR can only be set to two halves from memory through A, and A has to be what is stored. So the high half is
;      first put into page SCR, at the same low half: LMH M+ then takes it from there, and leaves A alone.
;      The high half goes through the table MAP, which says where the stores to each page go. A page that can be written has its own number there. One that
;      cannot, such as a Studio II's cartridge, has SCR's: the byte goes there, and harms nobody. See MAPS in elf.asm
        MACRO STORE
        LML R\1H,#MAP
        LDA M+
        LML R\1L,#SCR
        STA M+
        LDA DD
        LML R\1L,#SCR
        LMH M+
        STA M+
        ENDM

; ---- What there is 16 times over. \1 is a hex digit
        MACRO ONEREG
        PLACE $1\1              ; INC: 8 steps, and 11 for NEXT
        INC R\1L
        LDM VEC
        DISP JNZ
        INC R\1H
        NXT
        PLACE $2\1              ; DEC
        DEC R\1L
        XOR #$FF                ; (0 if it was 0 before: then the high half is one less too)
        LDM VEC
        DISP JNZ
        DEC R\1H
        NXT
        PLACE $4\1              ; LDA: load from there, and the register moves on
        LDM R\1L
        INC M+
        SUB #1
        LMPA
        STA DD+
        DISP JNC
        INC R\1H
        NXT
        PLACE $5\1              ; STR
        STORE \1
        NXT
        PLACE $8\1              ; GLO
        LDA R\1L
        STA DD+
        DISP
        PLACE $9\1              ; GHI
        LDA R\1H
        STA DD+
        DISP
        PLACE $A\1              ; PLO
        LDA DD
        STA R\1L
        NXT
        PLACE $B\1              ; PHI
        LDA DD
        STA R\1H
        NXT
        PLACE $D\1              ; SEP. (MAR is at a VEC afterwards)
        STC PP,#R\1L,#R\1H
        DISP
        PLACE $E\1              ; SEX
        STC XP,#R\1L,#R\1H
        NXT
        ENDM
        MACRO ONELDN
        PLACE $0\1              ; LDN
        LDM R\1L
        LDA M+
        LMPA
        STA DD+
        DISP
        ENDM

        ONEREG 0
        ONEREG 1
        ONEREG 2
        ONEREG 3
        ONEREG 4
        ONEREG 5
        ONEREG 6
        ONEREG 7
        ONEREG 8
        ONEREG 9
        ONEREG A
        ONEREG B
        ONEREG C
        ONEREG D
        ONEREG E
        ONEREG F
        ONELDN 1
        ONELDN 2
        ONELDN 3
        ONELDN 4
        ONELDN 5
        ONELDN 6
        ONELDN 7
        ONELDN 8
        ONELDN 9
        ONELDN A
        ONELDN B
        ONELDN C
        ONELDN D
        ONELDN E
        ONELDN F

; ---- NEXT
        PLACE $C4
NEXT:   LML PP
        INC M+
        SUB #1
        LMPD JNC
NEXTC:  LML PPH                 ; the last byte of a page: the register's high half is one more now, but the code is still in the old page
        INC M+
        SUB #1
        LMH A
        LML #$FF
        DISP
        LOOSE
PAGEUP: LML PPH                 ; only the high half is one more
        INC M+
        NXT

; ---- $68: 0 behind it counts, and anything else is a trap. T counts machine cycles up to 256: then something is due
        PLACE $68
        LDA M+
        JNZ TRAP
        LDA #2
        ADDS T
        JC  EVENT
NEXT1:  LML PP                  ; (NEXT once more, to save the way there)
        INC M+
        SUB #1
        LMPD JNC
        JMP NEXTC
        LOOSE
TRAP:   SUB #1
        JZ  COUNTX
        ADD #1
        STA R_TRAP              ; a way back that nobody came by: RET goes to page nn AND 63, and low half nn
        STA R_TRAP+1
        RET TRAP
        PREFIX $68,$30,15
        PLACE $68,$31           ; one cycle more, and then as the others
        INC T
        JZ  LATE
        NXT
        LOOSE
LATE:   STC T,#2                ; (T ran out in the middle of the instruction. At its end it is two cycles past that)
        JMP EVENT
        LOOSE
COUNTX: LDA #2                  ; while a picture is sent NOP has to take its 3 cycles. So look at the code before going there
        ADDS T
        JC  EVENT
NEXTX:  LML PP
        INC M+
        SUB #1
        LMPA
        XOR #$C4
        JZ  NOPX
        XOR #$C4
        STA OPC
        JC  NEXTXC
        LDM OPC                 ; (STA M+ is not used: MAR has to be at OPC, not behind it)
        DISP
        LOOSE
NEXTXC: LML PPH
        INC M+
        LDA #0                  ; (no carry)
        ADD #0
        LDM OPC
        DISP
        LOOSE
NOPX:   JC  PAGEN
        NXT3
        LOOSE
PAGEN:  LML PPH
        INC M+
        NXT3

; ---- To D from memory
        PLACE $F0               ; LDX
        ATX
        STA DD+
        DISP
        PLACE $72               ; LDXA
        LML XP
        INC M+
        SUB #1
        LMPA
        STA DD+
        DISP JNC
        LML XPH
        INC M+
        NXT
        PLACE $F8               ; LDI
        IMM
        DNXTP
        PLACE $60               ; IRX
        LML XP
        INC M+
        LDM VEC
        DISP JNZ
        LML XPH
        INC M+
        NXT
        PLACE $73               ; STXD: store where X points, and X's register goes back by one
        LML XP
        LDA M+
        STA TL
        LML XPH
        LML M+,#MAP
        LDA M+
        LML TL,#SCR
        STA M+
        LDA DD
        LML TL,#SCR
        LMH M+
        STA M+
        LML XP
        DEC M+
        XOR #$FF
        LDM VEC
        DISP JNZ
        LML XPH
        DEC M+
        NXT

; ---- Logic
        PLACE $F1               ; OR
        ATX
        OR  DD
        STA DD+
        DISP
        PLACE $F2               ; AND
        ATX
        AND DD
        STA DD+
        DISP
        PLACE $F3               ; XOR
        ATX
        XOR DD
        STA DD+
        DISP
        PLACE $F9               ; ORI
        IMM
        OR  DD
        DNXTP
        PLACE $FA               ; ANI
        IMM
        AND DD
        DNXTP
        PLACE $FB               ; XRI
        IMM
        XOR DD
        DNXTP
        PLACE $F6               ; SHR. (There is no carry yet, so a 0 comes in from the left)
        LDA DD
        SHR A
        SUMMED
        PLACE $76               ; SHRC
        LDA DF
        SHR A
        LDA DD
        SHR A
        SUMMED
        PLACE $FE               ; SHL
        LDA DD
        ADD A
        SUMMED
        PLACE $7E               ; SHLC
        LDA DF
        SHR A
        LDA DD
        ADC A
        SUMMED

; ---- Sums. D and the byte M that X points at, or that stands behind the code. Of the five with a carry or borrow coming in, each first puts
;      it into VMH11's carry: DF is $00 or $FF, so its lowest bit will do
        PLACE $F4               ; ADD: M + D
        ATX
        ADD DD
        SUMMED
        PLACE $FC               ; ADI
        IMM
        JC  ADIP
ADI1:   ADD DD
        SUMMED
        PLACE $74               ; ADC: M + D + DF
        LDA DF
        SHR A
        ATX
        ADC DD
        SUMMED
        PLACE $7C               ; ADCI
        IMM
        JC  ADCIP
ADCI1:  STA TL
        LDA DF
        SHR A
        LDA TL
        ADC DD
        SUMMED
        PLACE $F5               ; SD: M - D
        ATX
        SUB DD
        TAKEN
        PLACE $FD               ; SDI
        IMM
        JC  SDIP
SDI1:   SUB DD
        TAKEN
        PLACE $75               ; SDB: M - D, and 1 less if DF is 0
        LDA DF
        XOR #$FF
        SHR A
        ATX
        SBB DD
        TAKEN
        PLACE $7D               ; SDBI
        IMM
        JC  SDBIP
SDBI1:  STA TL
        LDA DF
        XOR #$FF
        SHR A
        LDA TL
        SBB DD
        TAKEN
        PLACE $F7               ; SM: D - M
        ATX
SM1:    STA TL
        LDA DD
        SUB TL
        TAKEN
        PLACE $FF               ; SMI
        IMM
        JC  SMIP
        STA TL
        LDA DD
        SUB TL
        TAKEN
        PLACE $77               ; SMB: D - M, and 1 less if DF is 0
        ATX
SMB1:   STA TL
        LDA DF
        XOR #$FF
        SHR A
        LDA DD
        SBB TL
        TAKEN
        PLACE $7F               ; SMBI
        IMM
        JC  SMBIP
        JMP SMB1

; ---- The byte behind the code was the last of a page: PAGE keeps it, and there is no carry afterwards
        MACRO PAGE
        STA TL
        LML PPH
        INC M+
        LDA TL
        ADD #0
        ENDM
        LOOSE
ADIP:   PAGE
        JMP ADI1
        LOOSE
ADCIP:  PAGE
        JMP ADCI1
        LOOSE
SDIP:   PAGE
        JMP SDI1
        LOOSE
SDBIP:  PAGE
        JMP SDBI1
        LOOSE
SMIP:   PAGE
        JMP SM1
        LOOSE
SMBIP:  PAGE
        JMP SMB1

; ---- Short branches: the byte behind the code is the new low half. The page stays that of this byte
        MACRO BRANCH            ; \1: the jump that is taken when the 1802's is. The other way is SKIP1, and it is the one that costs less here
        \1 BR
        JMP SKIP1
        ENDM
        PLACE $30
BR:     LML PP
        LDA M+
        LMPA
        STA (PP)
        NXT
        PLACE $38               ; NBR, or SKP: one byte on
SKIP1:  LML PP
        INC M+
        LDM VEC
        DISP JNZ
        LML PPH
        INC M+
        NXT
        PLACE $32               ; BZ
        LDA DD
        BRANCH JZ
        PLACE $3A               ; BNZ
        LDA DD
        BRANCH JNZ
        PLACE $33               ; BDF
        LDA DF
        BRANCH JNZ
        PLACE $3B               ; BNF
        LDA DF
        BRANCH JZ
        PLACE $31               ; BQ
        LDA QQ
        BRANCH JNZ
        PLACE $39               ; BNQ
        LDA QQ
        BRANCH JZ
        MACRO FLAG              ; \1: the flag's bit in EFS. A 1 there is a line that is pulled low: "EF1 = 1" in RCA's book
        LDA EFS
        AND #\1
        ENDM
        PLACE $34               ; B1 B2 B3 B4
        FLAG 1
        BRANCH JNZ
        PLACE $35
        FLAG 2
        BRANCH JNZ
        PLACE $36
        FLAG 4
        BRANCH JNZ
        PLACE $37
        FLAG 8
        BRANCH JNZ
        PLACE $3C               ; BN1 BN2 BN3 BN4
        FLAG 1
        BRANCH JZ
        PLACE $3D
        FLAG 2
        BRANCH JZ
        PLACE $3E
        FLAG 4
        BRANCH JZ
        PLACE $3F
        FLAG 8
        BRANCH JZ

; ---- Long branches, and skips of two bytes: 3 cycles each
        PLACE $C0               ; LBR: high half first. That one waits in TH until the low one has been fetched
LBR:    LML PP
        LDA M+
        LMPA
        STA TH
        LML PP
        INC M+
        JZ  LBRP
        LMPA
LBR1:   STA (PP)
        LDA TH
        STA (PPH)
        NXT3
        LOOSE
LBRP:   INC M+                  ; the two bytes are in two pages
        LMH A
        LML #0
        LDA M+
        JMP LBR1
        PLACE $C8               ; NLBR, or LSKP: two bytes on
SKIP2:  LML PP
        LDA M+
        ADD #2
        STA (PP)
        LDM VECL
        DISP JNC
        LML PPH
        INC M+
        NXT3
        MACRO LBRANCH
        \1 LBR
        JMP SKIP2
        ENDM
        MACRO LSKIP             ; the other way round: skip, or only on
        \1 SKIP2
        NXT3
        ENDM
        PLACE $C2               ; LBZ
        LDA DD
        LBRANCH JZ
        PLACE $CA               ; LBNZ
        LDA DD
        LBRANCH JNZ
        PLACE $C3               ; LBDF
        LDA DF
        LBRANCH JNZ
        PLACE $CB               ; LBNF
        LDA DF
        LBRANCH JZ
        PLACE $C1               ; LBQ
        LDA QQ
        LBRANCH JNZ
        PLACE $C9               ; LBNQ
        LDA QQ
        LBRANCH JZ
        PLACE $CE               ; LSZ
        LDA DD
        LSKIP JZ
        PLACE $C6               ; LSNZ
        LDA DD
        LSKIP JNZ
        PLACE $CF               ; LSDF
        LDA DF
        LSKIP JNZ
        PLACE $C7               ; LSNF
        LDA DF
        LSKIP JZ
        PLACE $CD               ; LSQ
        LDA QQ
        LSKIP JNZ
        PLACE $C5               ; LSNQ
        LDA QQ
        LSKIP JZ
        PLACE $CC               ; LSIE
        LDA IE
        LSKIP JNZ

; ---- Q, and the interrupt's own
        PLACE $7A               ; REQ
        STC QQ,#0
        NXT
        PLACE $7B               ; SEQ
        STC QQ,#1
        NXT
        PLACE $78               ; SAV: T goes where X points
        LML XP
        LDA M+
        STA TL
        LML XPH
        LML M+,#MAP
        LDA M+
        LML TL,#SCR
        STA M+
        LDA TT
        LML TL,#SCR
        LMH M+
        STA M+
        NXT
        PLACE $79               ; MARK: X and P go into T and on the stack of register 2, which goes back by one. Then X is P
        CALL XANDP
        STA TT
        LML R2H,#MAP
        LDA M+
        LML R2L,#SCR
        STA M+
        LDA TT
        LML R2L,#SCR
        LMH M+
        STA M+
        LDA PP
        STA XP
        LDA PPH
        STA XPH
        DEC R2L
        XOR #$FF
        JNZ MARK1
        DEC R2H
MARK1:  NXT
        LOOSE
XANDP:  LDA XP                  ; A = X and P, four bits each. XP is R0L + 2X, and R0L is $10
        SUB #R0L
        ADD A
        ADD A
        ADD A
        STA TL
        LDA PP
        SUB #R0L
        SHR A
        OR  TL
        RET XANDP
        PLACE $70               ; RET: X and P from where X points, which moves on. Interrupts may come
        STC IE,#1
        JMP NEWXP
        PLACE $71               ; DIS: the same, and they may not
        STC IE,#0
NEWXP:  LML XP
        INC M+
        SUB #1
        LMPA
        STA TL
        JNC NEWXP1
        LML XPH
        INC M+
NEWXP1: LDA TL                  ; P: twice the low four bits, from R0L on
        ADD A
        AND #$1E
        ADD #R0L
        STA PP
        ADD #1
        STA PPH
        LDA TL                  ; X: an eighth of the high four, and the same
        SHR A
        SHR A
        SHR A
        AND #$1E
        ADD #R0L
        STA XP
        ADD #1
        STA XPH
        LDA IE
        JNZ IEON                ; the machine around it may have an interrupt waiting
        NXT

; ---- Input and output. OUT n: the byte that X points at, which moves on, goes to port n. INP n: port n's byte goes to D and to where X points.
;      What the ports are is in elf.asm: OUT1 to OUT7 get the byte in A, and INP1 to INP7 end at INPUT with it in A
        MACRO ONEIO
        PLACE $6\1
        CALL OUTX
        JMP OUT\1
        ENDM
        ONEIO 1
        ONEIO 2
        ONEIO 3
        ONEIO 4
        ONEIO 5
        ONEIO 6
        ONEIO 7
        PLACE $69
        JMP INP1
        PLACE $6A
        JMP INP2
        PLACE $6B
        JMP INP3
        PLACE $6C
        JMP INP4
        PLACE $6D
        JMP INP5
        PLACE $6E
        JMP INP6
        PLACE $6F
        JMP INP7
        LOOSE
OUTX:   LML XP
        INC M+
        SUB #1
        LMPA
        JC  OUTXP
        STA TL
        RET OUTX
        LOOSE
OUTXP:  PAGEX
        RET OUTX
        MACRO PAGEX
        STA TL
        LML XPH
        INC M+
        LDA TL
        ENDM
        LOOSE
INPUT:  STA DD
        LML XP
        LDA M+
        STA TL
        LML XPH
        LML M+,#MAP
        LDA M+
        LML TL,#SCR
        STA M+
        LDA DD
        LML TL,#SCR
        LMH M+
        STA M+
        NXT
