; ============================================================
;  A TRIAL, not a ROM bank: sixteen PDP-11 instructions in VMH11's own code, so that their steps
;  can be counted in tools/model.c and not on paper. notes/unix-study.md says what it is for, and
;  trial.py beside this file assembles it, runs a small PDP-11 program on it, checks every
;  register against a PDP-11 written in Python, and prints the steps of each instruction.
;
;  What it shows is the way an instruction is found and done, as a whole PDP-11 would do it:
;     1. THE PDP-11's MEMORY IS THE MACHINE'S RAM, address for address: 0 to $DFFF, 56K. The top 8K,
;        where a PDP-11 has its devices, is where this machine has its cells and the ROM its tables.
;     2. AN INSTRUCTION IS 16 BITS, low byte first. Its HIGH byte goes to DISP: that byte has the
;        operation, the way the source is addressed, and the top bit of the source's register. So a
;        branch, whose high byte is all of its operation, is found in one DISP. The low byte is in A
;        when the handler starts: for a branch it is the offset.
;     3. PC STAYS ON THE WORD THAT WAS LAST TAKEN, the instruction's own or a number after it. So NEXT
;        always adds 2, and a number after the instruction is reached by adding 2 and LMP (WORD).
;     4. WHICH REGISTER is two or three bits of the low byte. A table in RAM, 256 bytes for each of the
;        three places a register's number can stand in, gives the cell that the register is in: TSRC0,
;        TSRC1 and TDST. The pointers SRP and DRP hold what the tables said.
;     5. THE COMMONEST FORMS HAVE CODE OF THEIR OWN. A place looks at the low byte for the forms it
;        knows (two or three compares), and what it does not know goes to the general code, which
;        this trial does not have: it stops the machine.
;     6. N AND Z ARE NOT WORKED OUT. The answer's two bytes are kept in RESL and RESH, and a branch
;        looks there. C is a cell, 0 or $FF. V is a note of the numbers, as in the 6809's ROM.
;
;  What it leaves out: every instruction and way of addressing but these, V's note, the check for an
;  address in the top 8K, traps, interrupts, and the devices. The study counts those from this code's pieces.
; ============================================================

; ---- page $FE: the 16 registers, which take a step less than a cell
RESL    = $00           ; the last answer, low and high: N is bit 7 of RESH, and Z is "both are 0"
RESH    = $01
TL      = $02           ; a number on its way
TH      = $03
CF      = $04           ; C: 0 or $FF
VF      = $05           ; V: 0, $80, or a note (not in this trial)
XL      = $06           ; the number after an instruction, for X(R)
XH      = $07
IRL     = $08           ; the instruction's low byte
EL      = $09           ; an address's low byte, when its high byte is in A or planted in SCR
SPL     = $0A           ; the PDP-11's SP, R6
SPH     = $0B
PCL     = $0C           ; the PDP-11's PC, R7: on the word last taken
PCH     = $0D
SRP     = $0E           ; the cell that the source's register is in
DRP     = $0F           ;   and the destination's
; ---- page $FE: cells
R0L     = $10           ; R0 to R5, low byte first
R0H     = $11
R1L     = $12
R1H     = $13
R2L     = $14
R2H     = $15
R3L     = $16
R3H     = $17
R4L     = $18
R4H     = $19
R5L     = $1A
R5H     = $1B
R_J     = $20           ; two cells: where RET J goes
LCR     = $FB           ; the UART's line control register: 0 after a reset and at no other time

; ---- RAM that the ROM keeps, in the top 8K
TDST    = $FA00         ; by the low byte: the cell of the register in its bits 0 to 2
TSRC1   = $FB00         ; the cell of the register 4 to 7 in its bits 6 and 7
TSRC0   = $FC00         ; the cell of the register 0 to 3 in its bits 6 and 7
SCR     = $FD00         ; the page that a store through a pointer goes round by, as in the 6809's ROM

; ============================================================
;  Macros
; ============================================================

; ---- The next instruction. 13 steps: PC + 2, MAR there, the low byte into A, and DISP by the high byte
        MACRO NEXT
        LDA #2
        ADDS PCL
        LMP
        LDA M+
        DISP JNC
        JMP NEXTC
        ENDM

; ---- The instruction that PC is at, when a jump or a return has set PC itself. 10 steps
        MACRO NEXT0
        LDA PCL+
        LMP
        LDA M+
        DISP
        ENDM

; ---- MAR at the number after the instruction, and PC on it. 10 steps with the LMP that the caller
;      writes after it, at the label \1
        MACRO WORD
        LDA #2
        ADDS PCL
        JNC \1
        INC PCH
        LDA PCL+
        ENDM

; ---- SRP = the cell of the source's register. A is the low byte. \1 is TSRC0 or TSRC1. 7 steps
        MACRO SRCREG
        LML A,#>\1
        LDA M+
        STA SRP
        ENDM

; ---- DRP = the cell of the destination's register. 7 steps
        MACRO DSTREG
        LML IRL,#>TDST
        LDA M+
        STA DRP
        ENDM

; ---- A branch that is taken: A is the offset. PC + twice the offset, and the next instruction
        MACRO TAKE
        ADD A                   ; twice the offset. Its sign is in the carry now
        JC  BACK
        ADDS PCL                ; forward
        JC  FWDC
        NEXT
        ENDM

; ============================================================
;  The code $00: a reset comes here too, for the ROM starts at its first byte
; ============================================================
        PLACE $00
        STA IRL
        LDA LCR
        JZ  COLD                ; (LCR is 0 only after a reset)
        LDA IRL
        XOR #$87
        JZ  RTSPC               ; RTS PC
        JMP STOP

        LOOSE
COLD:   LDA #3
        STA LCR                 ; 8 bits, no parity: and "not just reset"
        NEXT0                   ; the trial's RAM has PC, SP and the tables in it already

        LOOSE
STOP:   LDA R0L                 ; the trial ends here: the registers go through A, where trial.py reads them
        LDA R0H
        LDA R1L
        LDA R1H
        LDA R2L
        LDA R2H
        LDA R3L
        LDA R3H
        LDA R4L
        LDA R4H
        LDA R5L
        LDA R5H
        LDA SPL=
        LDA SPH=
        LDA PCL=
        LDA PCH=
        LDA RESL=
        LDA RESH=
        LDA CF=
STOP2:  JMP STOP2

        LOOSE
NEXTC:  INC PCH                 ; PC's low byte came round: the next page
        NEXT0

; ---- RTS PC: PC = the word that SP points at, and SP + 2
        LOOSE
RTSPC:  LDA SPL+
        LMP
        INM
        LDA M+                  ; the high byte first,
        STA PCH
        LDA SPL+
        LMP
        LDA M+                  ;   then the low one: STA PCL leaves MAR on PCH,
        STA PCL
        LDA #2
        ADDS SPL
        JC  RTSC
RTS2:   NEXT0
        LOOSE
RTSC:   INC SPH
        JMP RTS2

; ============================================================
;  Branches. A is the offset
; ============================================================
        PLACE $01               ; BR
        TAKE

        LOOSE
BACK:   ADDS PCL                ; backwards: no carry means that the page goes down by one
        JNC BACKC
        NEXT
        LOOSE
BACKC:  LDA #$FF
        ADDS PCH
        NEXT
        LOOSE
FWDC:   INC PCH
        NEXT

        PLACE $02               ; BNE: if the answer was not 0
        STA IRL
        LDA RESL
        JNZ BTAKE
        LDA RESH
        JNZ BTAKE
        NEXT
        LOOSE
BTAKE:  LDA IRL
        TAKE

        PLACE $03               ; BEQ: if it was 0
        STA IRL
        LDA RESL
        JNZ BEQN
        LDA RESH
        JZ  BTAKE
BEQN:   NEXT

        PLACE $83               ; BLOS: if C, or if the answer was 0
        STA IRL
        LDA CF
        JNZ BTAKE
        LDA RESL
        JNZ BLOSN
        LDA RESH
        JZ  BTAKE
BLOSN:  NEXT

; ============================================================
;  MOV, with the source in a register: R0 to R3 at $10, R4 to SP at $11
; ============================================================
        PLACE $10
        STA IRL
        SRCREG TSRC0
        JMP MOVR
        PLACE $11
        STA IRL
        SRCREG TSRC1
        JMP MOVR

        LOOSE
MOVR:   LDA IRL
        AND #$38                ; how the destination is addressed
        JZ  MOVRR               ;   0: a register
        LDA IRL
        AND #$3F
        XOR #$26
        JZ  PUSHR               ;   -(SP): a push
        XOR #$26
        AND #$38
        XOR #$20
        JZ  MOVRPD              ;   4: -(R) with another register
        JMP STOP                ; (the general code)

; ---- MOV R,-(SP): a push. SP is two registers of the machine, so nothing has to be looked up.
;      SP - 2, its high byte planted in SCR, and the two bytes stored
        LOOSE
PUSHR:  LDA #$FE
        ADDS SPL                ; (MAR is on SPH)
        JNC PUSHB               ;   (no carry: it borrowed)
        LDA M+                  ; SPH
PUSH2:  LML SPL,#>SCR
        STA M+
        LML SRP
        LDA M+
        STA RESL
        LML SPL,#>SCR
        LMH M+
        STA M+                  ; the low byte
        LML SRP
        INM
        LDA M+
        STA RESH
        LML SPL,#>SCR
        LMH M+
        INM
        STA M+                  ;   and the high one
        STC VF,#0
        NEXT
        LOOSE
PUSHB:  LDA #$FF
        ADDS SPH
        JMP PUSH2

; ---- MOV R,R
        LOOSE
MOVRR:  DSTREG
        LML SRP
        LDA M+                  ; the low byte,
        STA (DRP)
        STA RESL
        LML SRP
        INM
        LDA M+                  ;   and the high one
        STA RESH
        LML DRP
        INM
        STA M+
        STC VF,#0
        NEXT

; ---- MOV R,-(R): the register that points goes down by 2, and the word is stored there.
;      (With SP it is a push.) The address's high byte goes round by SCR, for A has the byte to store
        LOOSE
MOVRPD: DSTREG
        LML DRP
        LDA #$FE
        ADDS M+                 ; the pointer's low byte - 2. MAR is on its high byte
        JNC MOVRPB              ;   (no carry: it borrowed)
MOVRP2: STA EL
        LML DRP
        INM
        LDA M+                  ; the pointer's high byte,
        LML EL,#>SCR
        STA M+                  ;   planted
        LML SRP
        LDA M+
        STA RESL
        LML EL,#>SCR
        LMH M+
        STA M+                  ; the low byte is stored
        LML SRP
        INM
        LDA M+
        STA RESH
        LML EL,#>SCR
        LMH M+
        INM
        STA M+                  ;   and the high one
        STC VF,#0
        NEXT
        LOOSE
MOVRPB: STA EL
        LML DRP
        INM
        LDA #$FF
        ADDS M+                 ; the page goes down by one
        LDA EL
        JMP MOVRP2

; ============================================================
;  MOV, with the source at the address in a register, and that register moved:
;      $14, $15: (R)+        $18, $19: -(R)
;  (The high byte is the operation in four bits, the way of addressing in three, and the register's top bit.)
; ============================================================
        PLACE $14
        STA IRL
        SRCREG TSRC0
        JMP MOVAI
        PLACE $15
        STA IRL
        AND #$C0
        XOR #$80                ; the register is SP: a pop
        JZ  POP
        LDA IRL
        SRCREG TSRC1
        JMP MOVAI

; ---- The source of (SP)+: the word that SP points at comes into TL and TH, and SP + 2
        LOOSE
POP:    LDA SPL+
        LMP
        LDA M+
        STA TL
        LDA SPL+
        LMP
        INM
        LDA M+
        STA TH
        LDA #2
        ADDS SPL
        JNC MOVT
        INC SPH
        JMP MOVT
        PLACE $18
        STA IRL
        SRCREG TSRC0
        JMP MOVAD
        PLACE $19
        STA IRL
        SRCREG TSRC1
        JMP MOVAD

; ---- The source of (R)+: the register goes up by 2, and the word that it pointed at comes into TL and TH
        LOOSE
MOVAI:  LML SRP
        LDA #2
        ADDS M+                 ; the pointer + 2. MAR is on its high byte
        JC  MOVAIC
        SUB #2                  ; what it was,
        LMP                     ;   and MAR is there
        LDA M+
        STA TL
        LML SRP
        LDA M+
        SUB #2
        LMP
        INM
        LDA M+
        STA TH
MOVT:   LDA IRL                 ; THE WORD IS IN TL AND TH. Where does it go?
        AND #$38
        JZ  MOVTR               ;   0: to a register
        XOR #$10
        JZ  MOVTAI              ;   2: (R)+
        JMP STOP
        LOOSE
MOVAIC: SUB #2                  ; the pointer came round a page: once in 128 times. Its high byte is still the old one,
        LMP                     ;   so the word is read first,
        LDA M+
        STA TL
        LML SRP
        LDA M+
        SUB #2
        LMP
        INM
        LDA M+
        STA TH
        LML SRP
        INM
        INC M+                  ;   and then the page goes up
        JMP MOVT

; ---- The source of -(R)
        LOOSE
MOVAD:  LML SRP
        LDA #$FE
        ADDS M+                 ; the pointer - 2
        JNC MOVADB
MOVAD2: LMP
        LDA M+
        STA TL
        LML SRP
        LDA M+
        LMP
        INM
        LDA M+
        STA TH
        JMP MOVT
        LOOSE
MOVADB: LDA #$FF                ; it borrowed: the page goes down by one,
        ADDS M+
        LML SRP
        LDA M+                  ;   and on as before
        JMP MOVAD2

; ---- MOV to a register, of the word in TL and TH
        LOOSE
MOVTR:  DSTREG
        LDA TL
        STA (DRP)
        STA RESL
        LDA TH
        STA RESH
        LML DRP
        INM
        STA M+
        STC VF,#0
        NEXT

; ---- MOV to (R)+, of the word in TL and TH
        LOOSE
MOVTAI: DSTREG
        LML DRP
        LDA #2
        ADDS M+
        JC  MOVTAC
        SUB #2
        STA EL                  ; the address's low byte,
        LML DRP
        INM
        LDA M+
        LML EL,#>SCR
        STA M+                  ;   and its high byte planted
MOVTA2: LDA TL
        STA RESL
        LML EL,#>SCR
        LMH M+
        STA M+
        LDA TH
        STA RESH
        LML EL,#>SCR
        LMH M+
        INM
        STA M+
        STC VF,#0
        NEXT
        LOOSE
MOVTAC: SUB #2                  ; the pointer came round a page
        STA EL
        LML DRP
        INM
        LDA M+
        LML EL,#>SCR
        STA M+                  ; its old high byte is planted,
        LML DRP
        INM
        INC M+                  ;   and then it goes up
        JMP MOVTA2

; ============================================================
;  MOV with the source at X(R): the number X follows the instruction. $1C, $1D
; ============================================================
        PLACE $1C
        STA IRL
        SRCREG TSRC0
        JMP MOVX
        PLACE $1D
        STA IRL
        SRCREG TSRC1
        JMP MOVX

        LOOSE
MOVX:   WORD MOVX1
MOVX1:  LMP
        LDA M+
        STA XL                  ; X's low byte. (MAR is on XH now)
        LDA PCL+
        LMP
        INM
        LDA M+                  ; X's high byte
        STA XH
        LML SRP
        LDA M+                  ; the register's low byte,
        ADDS XL                 ;   + X's: the address's low byte, in XL
        LML SRP
        INM
        LDA M+
        ADC XH                  ; the high bytes, and the carry
        STA XH
        LDA XL+                 ; MAR at the address
        LMP
        LDA M+
        STA TL
        LDA XL+
        LMP
        INM
        LDA M+
        STA TH
        JMP MOVT

; ============================================================
;  CMP #n,R: the source is (PC)+, the number after the instruction. $25
; ============================================================
        PLACE $25
        STA IRL
        AND #$F8
        XOR #$C0                ; the source's register is PC, and the destination is a register
        JZ  CMPIR
        JMP STOP

        LOOSE
CMPIR:  DSTREG
        WORD CMPI1
CMPI1:  LMP
        LDA M+                  ; the number's low byte
        LML DRP
        SUB M+                  ;   - the register's
        STA RESL
        LDA PCL+                ; (the carry stays: nothing here adds)
        LMP
        INM
        LDA M+
        LML DRP
        INM
        SBB M+
        STA RESH
        SBB A                   ; C: 0, or $FF if it borrowed
        STA CF
        NEXT

; ============================================================
;  One operand. $0A: CLR COM INC DEC, $8A: the same on a byte
; ============================================================
        PLACE $0A
        STA IRL
        AND #$F8
        XOR #$C0                ; DEC R
        JZ  DECR
        JMP STOP

; ---- DEC R: C stays as it is
        LOOSE
DECR:   DSTREG
        LML DRP
        LDA #$FF
        ADDS M+                 ; the low byte - 1
        STA RESL
        JNC DECRB               ; (no carry: it borrowed)
        LML DRP
        INM
        LDA M+
        STA RESH
        NEXT
        LOOSE
DECRB:  LML DRP
        INM
        LDA #$FF
        ADDS M+
        STA RESH
        NEXT

        PLACE $8A
        STA IRL
        AND #$F8
        XOR #$10                ; CLRB (R)+
        JZ  CLRBAI
        JMP STOP

; ---- CLRB (R)+: the register goes up by 1, and the byte it pointed at is 0
        LOOSE
CLRBAI: DSTREG
        LML DRP
        INC M+                  ; the pointer + 1. A is its new low byte, and MAR is on its high byte
        JZ  CLRBC
        SUB #1
        LMP
        STI #0
CLRB3:  STC RESL,#0             ; N off, Z on,
        STC RESH,#0
        STC CF,#0               ;   C and V off
        STC VF,#0
        NEXT
        LOOSE
CLRBC:  LDA #$FF                ; the pointer came round a page: the byte is at the end of the old one
        LMP
        STI #0
        LML DRP
        INM
        INC M+
        JMP CLRB3

; ============================================================
;  JSR. $09: the register is 4 to 7
; ============================================================
        PLACE $09
        XOR #$F7                ; JSR PC,a: the register is PC, and the address is PC + the number after
        JZ  JSRPCA
        JMP STOP

; ---- JSR PC,a. The address is the number X after the instruction + where PC is after X. PC, which
;      is to be pushed, is that same place: two more than the word last taken
        LOOSE
JSRPCA: WORD JSR1
JSR1:   LMP
        LDA M+
        STA XL
        LDA PCL+
        LMP
        INM
        LDA M+
        STA XH
        LDA #2
        ADDS PCL                ; PC as the PDP-11 has it now
        JC  JSRC
JSR2:   STA TL                  ; its low byte, to push
        ADDS XL                 ; + X: where to go, in XL and XH
        LDA PCH
        STA TH
        ADCS XH
        LDA #$FE
        ADDS SPL                ; SP - 2
        JNC JSRB
JSR3:   LDA SPH
        LML SPL,#>SCR
        STA M+                  ; SP's high byte planted
        LDA TL
        LML SPL,#>SCR
        LMH M+
        STA M+
        LDA TH
        LML SPL,#>SCR
        LMH M+
        INM
        STA M+                  ; PC is pushed
        LDA XH
        STA PCH
        LDA XL
        STA PCL+                ; (MAR is on PCH)
        LMP
        LDA M+
        DISP
        LOOSE
JSRC:   INC PCH
        LDA PCL
        JMP JSR2
        LOOSE
JSRB:   LDA #$FF
        ADDS SPH
        JMP JSR3
