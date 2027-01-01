; ============================================================
;  A PDP-11/40 in ROM bank 14, for MINI-UNIX.  docs/unix.md says how to use it and how it works
;
;  1. THE PDP-11's MEMORY IS THE MACHINE'S RAM, address for address: 0 to $DFFF, 56K. In the top 8K a PDP-11 has its
;     devices, and this machine its cells: so there every address is looked at (THE TOP 8K, below).
;  2. AN INSTRUCTION IS 16 BITS, low byte first. DISP jumps by its HIGH byte: that has the operation, the way the
;     source is addressed, and the top bit of the source's register. The low byte is in A when the handler starts.
;  3. PC STAYS ON THE WORD THAT WAS LAST TAKEN: the instruction's own, or a number after it. So the PDP-11's own PC
;     is always PC + 2, NEXT adds 2 every time, and a number after the instruction is reached by adding 2 too (GETWORD).
;  4. N AND Z ARE NOT WORKED OUT. The last answer is kept in RESL and RESH: N is the top bit of RESH, and Z is "both are
;     0". A byte's answer is stored in both. C is a cell, 0 or $FF.
;     V IS A NOTE. Only four branches ever ask for it. So an instruction leaves in VF which kind it was, and the
;     source is still in TL and TH: from these and the answer V can be worked out later (VSET).
;  5. EVERY INSTRUCTION GOES THE SAME WAY IF IT HAS NO SHORTER ONE: the source's address, the source into TL and TH, the
;     destination's address into XL and SCR, and then the operation (THE LONG WAY, below).
; ============================================================

; ---- page $FE: the 16 registers, which take a step less than a cell
RESL    = $00           ; the last answer, low and high: N and Z are in it
RESH    = $01
TL      = $02           ; the source. It stays there, for V's note
TH      = $03
CF      = $04           ; C: 0 or $FF
VF      = $05           ; V: 0 for off, or a note. See V_CMP and the others below
XL      = $06           ; the low byte of an address. Its high byte is in XH, or planted in SCR
XH      = $07
IRL     = $08           ; the instruction's low byte
CLK     = $09           ; the clock: what is left of 256 words of jumping back. See TIME
SPL     = $0A           ; R6, the stack pointer
SPH     = $0B
PCL     = $0C           ; R7, the program counter: on the word last taken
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
PSX     = $1C           ; PS's upper bits: the priority (7 to 5) and T (4)
PSW     = $1D           ; PS made up, by GETPS, and for SETPS
TVEC    = $1E           ; a trap's vector
CNT     = $1F           ; a count, in the long instructions
R_OP    = $20           ; two cells, page and low byte: the operation, which RET OP goes to
R_DW    = $22           ; and where RET DW goes: the way the destination of a word is addressed,
DWLO    = $23
R_DB    = $24           ;   of a byte,
DBLO    = $25
R_DM    = $70           ; the same for MOV
DMLO    = $71
R_DJ    = $26           ;   and of a jump
DJLO    = $27
SGN     = $28           ; the signs, in DIV
EL      = $29           ; a byte on its way
IOPCL   = $2A           ; PC, while an instruction writes to a device: see THE TOP 8K
IOPCH   = $2B
IOA     = $2C           ;   and the register's low byte
IOOL    = $2D           ;   and what was in the register before
IOOH    = $2E
IREQ    = $2F           ; who asks for an interrupt: I_CLK, I_RK, I_TTI and I_TTO
        RETURNS $30,$4F
PTL     = $80           ; PC as the PDP-11 has it, for an instruction that has PC as a plain register. ITS NUMBER IS $80
PTH     = $81           ;   OR MORE, and no other register's cell is: so JN after a table tells PC from the rest
; ---- the page at the start: banks/shared/start-disk.asm says what these are
STQ     = $82           ; (and 40 after it)
SDFLD   = $AA
STQR    = $AB
STQP    = $AC
STN     = $AD
SDT     = $AE
STW     = $AF
STON    = $B0           ; not 0 while the card is asked for the page. If it fails then, nothing is said: BOOT finds that out too
STTICK  = $B1           ; sixtieths of a second since the character came that the page's typing waited for
STP     = SPL           ; (the PDP-11 has not begun yet)
SDNAME  = $1000         ; (and its memory is made 0 after that)
; ---- time
CLKFL   = $50           ; how much of a sixtieth of a second has gone by, in parts of 65,536
CLKFH   = $51
TKQ     = $52           ; sixtieths that the PDP-11's clock has still to be told of
TXN     = $53           ; characters given to the UART since it was last empty: it holds 16
; ---- the disk
RKF     = $54           ; what to do: 1 write, 2 read, 3 write check, 5 read check
WCL     = $55           ; how many words are still to go, below 0
WCH     = $56
BAL     = $57           ; where in memory
BAH     = $58
DAL     = $59           ; which sector, as RKDA has it
DAH     = $5A
RKE     = $5B           ; what went wrong: RKER's low byte,
RKEH    = $5C           ;   and its high one
SDTRY   = $5D           ; tries left for this sector
; ---- the card
SDUP    = $5E           ; 0: the card has to be started
SDSEL   = $5F           ; what MCR is with the clock low: $2F holds the card, $27 lets it go
SDP     = $60           ; which byte of a command is next
SDPN    = $61           ; where SDP starts: so many bytes are fetched before a command
SDIDLE  = $62           ; what the card says while there is nothing to say
SDTO    = $63           ; how long to wait for it: two bytes
SDTO2   = $64
SDN     = $65           ; tries at starting a card
C0      = $66           ; a command to the card: six bytes. C2 to C4 are the sector's number
C1      = $67
C2      = $68
C3      = $69
C4      = $6A
C5      = $6B
OUTB    = $6C           ; a character on its way out, for SAY
SBL     = $6D           ; where in memory the sector goes that RKIO is asked for
SBH     = $6E
RKSTOP  = $6F           ; not 0: this sector is the last
; ---- while a sector goes to or from the card, the registers are the card's. (The flags are put away first: see RKGO)
SDS     = TL            ; the byte on its way
BL      = XL            ; where in memory
BH      = XH
BC      = IRL           ; bytes still to do
; ---- the UART
RBR     = $F8
DLM     = $F9
FCR     = $FA
LCR     = $FB           ; the line control register: 0 after a reset and at no other time
MCR     = $FC           ; flow control, $22, and three pins to the card
LSR     = $FD
MSR     = $FE           ; its top bit is the card's line, upside down

I_CLK   = 8             ; IREQ's bits
I_RK    = 4
I_TTI   = 2
I_TTO   = 1

; ---- RAM that the ROM keeps, in the top 8K
TREG    = $F800         ; by the instruction's low byte: the cell of the register in its bits 0 to 2
SYSP    = $F900         ; a few made-up instructions of the ROM's own: see MADE-UP INSTRUCTIONS
TDST    = $FA00         ; by the low byte: its bits 0 to 5 are a register, R0 to SP: that one's cell. If not, $80 or more: where
                        ;   the code is for that way of addressing, in the pages of DW1, DB1 and DJ1
TSRC1   = $FB00         ; the cell of the register 4 to 7 in its bits 6 and 7
TSRC0   = $FC00         ; the cell of the register 0 to 3 in its bits 6 and 7
TNUM    = $F500         ; two tables that find a common form with one look, by the low byte: its register's cell, or $FF if it is
TUP     = $F400         ;   not that form. TNUM is for op #n,R, with R0 to SP, and TUP for CLRB (R)+, with R0 to R5
SDBUF2  = $F700
SDBUF   = $F600         ; two pages for a sector that does not go straight into the PDP-11's memory, and for texts
IO      = $FF00         ; the devices' registers, as the PDP-11 sees them: see THE TOP 8K
SCR     = $FD00         ; PLANTING. To store A through a pointer, MAR has to be set while A is busy. LMH M+ can do that: it takes
                        ;   MAR's high byte from RAM and leaves the low one. So the address's high byte is planted here, at its low
                        ;   byte's place, and then LML XL,#>SCR and LMH M+ put MAR on the address (the macro OPND)

; ---- how long things take, for the clock: see TIME. "python3 tools/test_pdp11.py clock" measures what the first three should be
T_TICK  = 6950          ; 256 words of jumping back, in parts of 65,536 of a sixtieth of a second: about 13,000 steps
T_SECT  = 188           ; a sector to or from the card, in parts of 256 of the same: 12 ms
T_WAIT  = 24            ; once round WAIT's loop, in parts of 65,536
T_CALL  = 16            ; a call counts as so many words of jumping back

; ---- VF, the note for V. S is the source, still in TL and TH, R the answer, and D what the destination was
V_OFF   = 0
V_CMP   = 1             ; R = S - D, of words. So D = S - R, and V is the sign of S xor D xor R xor C
V_CMPB  = 2             ;   the same of bytes
V_DEC   = 3             ; V if the answer is $7FFF
V_INC   = 4             ;   if it is $8000
V_ADD   = 5             ; R = D + S
V_SUB   = 6             ; R = D - S
V_NC    = 7             ; the shifts: V is N xor C
V_INCB  = 8             ; V if a byte's answer is $80
V_DECB  = 9             ;   if it is $7F
V_ON    = $80
V_N     = $FF           ; V is off, but N is on although the answer in RESL and RESH says 0. Only a program that sets the flags
V_NV    = $7F           ;   itself can have N and Z both. This is the same, with V on. (The three numbers are such that VF xor RESH
                        ;   has the sign of N xor V, and VF + 1 the sign of V)

; ============================================================
;  Macros
; ============================================================

; ---- The next instruction. 12 steps: PC + 2, MAR there, the low byte into A, and DISP by the high byte
        MACRO NEXT
        LDA #2
        ADDS PCL
        LMPA
        DISP JNC
        JMP NEXTC
        ENDM

; ---- The instruction that PC is at, when a jump or a return has set PC itself. 9 steps
        MACRO NEXT0
        LDA PCL+
        LMPA
        DISP
        ENDM

; ---- MAR at the word after the instruction, and PC on it. \1 is a label of its own, and \2 where to go if memory
;      ends there. 10 steps
        MACRO GETWORD
        LDA #2
        ADDS PCL
        JNC \1
        INC PCH
        XOR #$E0
        JZ  \2
        LDA PCL+
\1:     LMP
        ENDM
; ---- The same, and A = the word's low byte. 11 steps
        MACRO GETNUM
        LDA #2
        ADDS PCL
        JNC \1
        INC PCH
        XOR #$E0
        JZ  \2
        LDA PCL+
\1:     LMPA
        ENDM

; ---- SRP = the cell of the source's register, \1 being TSRC0 or TSRC1. A is that number afterwards
        MACRO SRCREG
        LML IRL,#>\1
        LDA M+
        STA SRP
        ENDM

; ---- DRP = the cell of the destination's register
        MACRO DSTREG
        LML IRL,#>TREG
        LDA M+
        STA DRP
        ENDM

; ---- MAR at the operand, whose address is planted. 5 steps, and A and the carry stay
        MACRO OPND
        LML XL,#>SCR
        LMH M+
        ENDM

; ---- MAR at its high byte. 7 steps
        MACRO OPNDH
        LML XL,#>SCR
        LMH M+
        INM
        ENDM

; ---- PT = PC as the PDP-11 has it now, for an instruction that has it as a plain register. 13 steps
        MACRO TRUEPC
        LDA #2
        ADD PCL
        STA PTL
        LDA PCH
        ADC #0
        STA PTH
        ENDM

; ============================================================
;  THE ADDRESS THAT AN INSTRUCTION WORKS ON. One macro for each way of addressing, used for the source and for the
;  destination: \1 is the pointer to the register's cell, SRP or DRP, and \2 where to go on, with the address's low
;  byte in XL and its high byte in A
; ============================================================

; ---- 1: (R)
        MACRO EA1
        LML \1
        LDA M+
        STA XL
        LML \1
        INM
        LDA M+
        JMP \2
        ENDM

; ---- 2: (R)+ on a word, and 3. The register goes up by 2, and the address is what it was
        MACRO EA2
        LML \1
        LDA M+
        STA XL
        ADD #2
        LML \1
        STA M+
        JC  C2\2
        LDA M+
        JMP \2
        LOOSE
C2\2:   INC M+                  ; it came round a page: its high byte goes up too,
        SUB #1                  ;   and the address has the old one
        JMP \2
        ENDM

; ---- 4: -(R) on a word, and 5
        MACRO EA4
        LML \1
        LDA #$FE
        ADDS M+
        STA XL
        JNC C4\2                ; (no carry: it borrowed)
        LML \1
        INM
        LDA M+
        JMP \2
        LOOSE
C4\2:   LML \1
        INM
        LDA #$FF
        ADDS M+
        JMP \2
        ENDM

; ---- -(SP), a word or a byte
        MACRO PUSHA
        LDA #$FE
        ADDS SPL
        STA XL
        JNC PU\1
        LDA SPH
        JMP \1
        LOOSE
PU\1:   LDA #$FF
        ADDS SPH
        JMP \1
        ENDM

; ---- 6: X(R), and 7. The word after the instruction, + the register
        MACRO EA6
        GETNUM W6\2,PCBAD
        LML \1
        ADD M+
        STA XL
        LDA PCL+                ; (nothing here changes the carry)
        LMP
        INM
        LDA M+
        LML \1
        INM
        ADC M+
        JMP \2
        ENDM

; ---- With PC as the register. PC + 2 is the PDP-11's PC, so (PC) is the word after this one,
        MACRO PC1
        LDA #2
        ADD PCL
        STA XL
        LDA PCH
        ADC #0
        JMP \1
        ENDM
; ---- (PC)+ is the number after the instruction, and @(PC)+ has its address there
        MACRO PC2
        GETWORD WP\1,TRAP4      ; (PC has moved on before the word is read: so PC + 2 is right)
        LDA PCL
        STA XL
        LDA PCH
        JMP \1
        ENDM
; ---- @#a: the word after the instruction is itself the address
        MACRO ABSA
        GETNUM WA\1,TRAP4
        STA XL
        LDA PCL+
        LMP
        INM
        LDA M+
        JMP \1
        ENDM
; ---- -(PC) is the word last taken: no program does this
        MACRO PC4
        LDA PCL
        STA XL
        LDA PCH
        STA EL
        LDA #$FE
        ADDS PCL
        JC  K4\1
        LDA #$FF
        ADDS PCH
K4\1:   LDA EL
        JMP \1
        ENDM
; ---- X(PC), written just as a: the word after the instruction, + where PC is after that word
        MACRO PC6
        GETNUM WQ\1,PCBAD
        ADD #2
        JC  WR\1                ; (once in 128 times)
        ADD PCL
        STA XL
        LDA PCL+                ; (nothing here changes the carry)
        LMP
        INM
        LDA M+
        ADC PCH
        JMP \1
        LOOSE
WR\1:   ADD PCL                 ; the word's low byte is $FE or $FF. With 2 more it is 0 or 1, and the high one gets the carry
        STA XL
        LDA #$FF
        ADD A                   ; (the carry is on again: the ADD of PC, which is even, gave none)
        LDA PCL+
        LMP
        INM
        LDA M+
        ADC PCH
        JMP \1
        ENDM

; ---- @: the address is a pointer. The word there is the address to work on. \1 is a name of its own, and \2 as before
        MACRO PTR
\1:     STA XH
        ADD #$20                ; in the top 8K there are no pointers
        JC  TRAP4
        LDA XL+
        LMP
        INM                     ; (so far nothing is read)
        SHR A
        JC  TRAP4               ; an odd address
        LDA M+
        STA EL
        LDA XL+
        LMPA
        STA XL
        LDA EL
        JMP \2
        ENDM

; ============================================================
;  THE LONG WAY. Every instruction can go it, and the ones with no code of their own do:
;     its place (by DISP)     stores which operation it is, in R_OP, and jumps by the source's way of addressing
;     S0W to S7W              the source: TL and TH = its word. S0B to S7B: TL = its byte
;     DPHW, DPHB              the destination: a table says how it is addressed, and RET DW goes to that code
;     DW1 to DW7, DB1 ...     its address, planted. A REGISTER HAS AN ADDRESS TOO, $FE and its cell: so from here
;                             on a register is no other thing than memory
;     RET OP                  the operation, which finds its operand with OPND
; ============================================================

; ---- The sixteen places of an operation: \1 is the high byte's first digit, and \2 the operation. A place says which operation it
;      is, and goes on by the way the source is addressed. L is for R0 to R3 and H for R4 to PC: that is bit 8. W: on words
        MACRO TWOW
        PLACE $\10
        STC R_OP,#>\2,#<\2
        JMP S0WL
        PLACE $\11
        STC R_OP,#>\2,#<\2
        JMP S0WH
        PLACE $\12
        STC R_OP,#>\2,#<\2
        JMP S1WL
        PLACE $\13
        STC R_OP,#>\2,#<\2
        JMP S1WH
        PLACE $\14
        STC R_OP,#>\2,#<\2
        JMP S2WL
        PLACE $\16
        STC R_OP,#>\2,#<\2
        JMP S3WL
        PLACE $\17
        STC R_OP,#>\2,#<\2
        JMP S3WH
        PLACE $\18
        STC R_OP,#>\2,#<\2
        JMP S4WL
        PLACE $\19
        STC R_OP,#>\2,#<\2
        JMP S4WH
        PLACE $\1A
        STC R_OP,#>\2,#<\2
        JMP S5WL
        PLACE $\1B
        STC R_OP,#>\2,#<\2
        JMP S5WH
        PLACE $\1C
        STC R_OP,#>\2,#<\2
        JMP S6WL
        PLACE $\1D
        STC R_OP,#>\2,#<\2
        JMP S6WH
        PLACE $\1E
        STC R_OP,#>\2,#<\2
        JMP S7WL
        PLACE $\1F
        STC R_OP,#>\2,#<\2
        JMP S7WH
        ENDM

; ---- The same, on bytes
        MACRO TWOB
        PLACE $\10
        STC R_OP,#>\2,#<\2
        JMP S0BL
        PLACE $\11
        STC R_OP,#>\2,#<\2
        JMP S0BH
        PLACE $\12
        STC R_OP,#>\2,#<\2
        JMP S1BL
        PLACE $\13
        STC R_OP,#>\2,#<\2
        JMP S1BH
        PLACE $\14
        STC R_OP,#>\2,#<\2
        JMP S2BL
        PLACE $\15
        STC R_OP,#>\2,#<\2
        JMP S2BH
        PLACE $\16
        STC R_OP,#>\2,#<\2
        JMP S3BL
        PLACE $\17
        STC R_OP,#>\2,#<\2
        JMP S3BH
        PLACE $\18
        STC R_OP,#>\2,#<\2
        JMP S4BL
        PLACE $\19
        STC R_OP,#>\2,#<\2
        JMP S4BH
        PLACE $\1A
        STC R_OP,#>\2,#<\2
        JMP S5BL
        PLACE $\1B
        STC R_OP,#>\2,#<\2
        JMP S5BH
        PLACE $\1C
        STC R_OP,#>\2,#<\2
        JMP S6BL
        PLACE $\1D
        STC R_OP,#>\2,#<\2
        JMP S6BH
        PLACE $\1E
        STC R_OP,#>\2,#<\2
        JMP S7BL
        PLACE $\1F
        STC R_OP,#>\2,#<\2
        JMP S7BH
        ENDM

        TWOW 3,BITW
        TWOW 4,BICW
        TWOW 5,BISW
        TWOW 6,ADDW
        TWOW E,SUBW

        PLACE $90
        STC R_OP,#>MOVB,#<MOVB
        JMP S0BL
        PLACE $91
        STC R_OP,#>MOVB,#<MOVB
        JMP S0BH
        PLACE $92
        STC R_OP,#>MOVB,#<MOVB
        JMP S1BL
        PLACE $93
        STC R_OP,#>MOVB,#<MOVB
        JMP S1BH
        PLACE $95
        STC R_OP,#>MOVB,#<MOVB
        JMP S2BH
        PLACE $96
        STC R_OP,#>MOVB,#<MOVB
        JMP S3BL
        PLACE $97
        STC R_OP,#>MOVB,#<MOVB
        JMP S3BH
        PLACE $98
        STC R_OP,#>MOVB,#<MOVB
        JMP S4BL
        PLACE $99
        STC R_OP,#>MOVB,#<MOVB
        JMP S4BH
        PLACE $9A
        STC R_OP,#>MOVB,#<MOVB
        JMP S5BL
        PLACE $9B
        STC R_OP,#>MOVB,#<MOVB
        JMP S5BH
        PLACE $9E
        STC R_OP,#>MOVB,#<MOVB
        JMP S7BL
        PLACE $9F
        STC R_OP,#>MOVB,#<MOVB
        JMP S7BH

; ---- MOVB (R)+,x and MOVB X(R),x have their own code
        PLACE $94
        LOWREG
        STA SRP
        LML SRP
        INC M+                  ; the register + 1
        JZ  MB2C
        SUB #1
        STA XL
        LML SRP
        INM
        LDA M+
        JMP BFW
        LOOSE
MB2C:   STC XL,#$FF
        LML SRP
        INM
        INC M+
        SUB #1
        JMP BFW
        PLACE $9C
        LOWREG
MB6:    STA SRP
        EA6 SRP,BFW
        PLACE $9D
        HIGHREG MB6PC
        JMP MB6
        LOOSE
MB6PC:  STC R_OP,#>MOVB,#<MOVB
        JMP SP6B
        LOOSE
BFW:    STA XH
        ADD #$20
        JC  BIOW
        LML IRL,#>TDST
        LDA M+
        JN  BFM
        STA DRP                 ; to a register: that fills all 16 bits, with the sign
        LDA XL+
        LMPA
        STA (DRP)
        STA RESL
        STA RESH
        ADD A
        SBB A
        LML DRP
        INM
        STA M+
        STC VF,#V_OFF
        NEXT
        LOOSE
BFM:    STA DBLO
        STC R_OP,#>MOVB,#<MOVB
        LDA XL+
        LMPA
        STA TL
        RET DB
        LOOSE
BIOW:   STC R_OP,#>MOVB,#<MOVB
        JMP SIOB

; ---- op #n,R: A NUMBER AND A REGISTER. The sixth place of an operation, (R4)+ to (PC)+, looks for that form, for nearly a
;      fifth of all instructions have it. It has code of its own: the number and the register are taken a byte at a time.
;      \1 is the place, \2 the operation, and the code goes on after this with PC on the number and DRP on the register
        MACRO NUMREG
        PLACE $\1
        STA IRL
        LML IRL,#>TNUM
        LDA M+
        JN  G\2
        STA DRP
        GETNUM I\2,TRAP4
        ENDM
        MACRO NUMREGX           ; the other forms of that place
        LOOSE $05
G\2:   STC R_OP,#>\2,#<\2
        JMP NUMMEM
        ENDM

        PLACE $26
        STC R_OP,#>CMPW,#<CMPW
        JMP S3WL
        PLACE $27
        STC R_OP,#>CMPW,#<CMPW
        JMP S3WH
        PLACE $2A
        STC R_OP,#>CMPW,#<CMPW
        JMP S5WL
        PLACE $2B
        STC R_OP,#>CMPW,#<CMPW
        JMP S5WH
        PLACE $2E
        STC R_OP,#>CMPW,#<CMPW
        JMP S7WL
        PLACE $2F
        STC R_OP,#>CMPW,#<CMPW
        JMP S7WH

; ---- CMP x,R and CMP x,#n
        MACRO CMPSRC            ; \1 the place, \2 the way of addressing
        PLACE $\1
        LOWREG
CM\1:   STA SRP
        \2 SRP,CFW
        ENDM
        CMPSRC 22,EA1
        CMPSRC 24,EA2
        CMPSRC 28,EA4
        CMPSRC 2C,EA6
        PLACE $23
        HIGHREG CMPX1
        JMP CM22
        LOOSE
CMPX1:  STC R_OP,#>CMPW,#<CMPW
        JMP SP1W
        PLACE $29
        HIGHREG CMPX4
        JMP CM28
        LOOSE
CMPX4:  STC R_OP,#>CMPW,#<CMPW
        JMP SP4W
        PLACE $2D
        HIGHREG CMPX6
        JMP CM2C
        LOOSE
CMPX6:  PC6 CFW
        LOOSE
CFW:    STA XH
        ADD #$20
        JC  CIOW
        LDA XL+
        LMP
        SHR A
        JC  TRAP4
        LDA M+
        STA TL
        LDA XL+
        LMP
        INM
        LDA M+
        STA TH
        LML IRL,#>TDST
        LDA M+
        JN  CMPXM
        STA DRP
CMPXR:  LDA TL
        LML DRP
        SUB M+
        STA RESL
        LDA TH
        LML DRP
        INM
        SBB M+
        STA RESH
        SBB A
        STA CF
        STC VF,#V_CMP
        NEXT
        LOOSE
CIOW:   STC R_OP,#>CMPW,#<CMPW
        LDA XH
        JMP SFW
        LOOSE
CMPXM:  STC R_OP,#>CMPW,#<CMPW
        STA DWLO
        XOR #$D0
        JZ  CMPXN
        RET DW
        LOOSE
CMPXN:  GETNUM CMPXN1,TRAP4
        STA RESL
        LDA PCL+
        LMP
        INM
        LDA M+
        STA RESH
        LDA TL
        SUB RESL
        STA RESL
        LDA TH
        SBB RESH
        STA RESH
        SBB A
        STA CF
        STC VF,#V_CMP
        NEXT

; ---- CMP R,R and CMP R,#n
        PLACE $20
        LOWREG
        JMP CMPR
        PLACE $21
        HIGHREG CMPPC
        JMP CMPR
        LOOSE
CMPPC:  STC R_OP,#>CMPW,#<CMPW
        JMP SP0W
        LOOSE
CMPR:   STA SRP
        LML IRL,#>TDST
        LDA M+
        JN  CMPRM
        STA DRP
        LML SRP
        LDA M+
        STA TL
        LML DRP
        SUB M+
        STA RESL
        LML SRP                 ; (nothing here changes the carry)
        INM
        LDA M+
        STA TH
        LML DRP
        INM
        SBB M+
        STA RESH
        SBB A
        STA CF
        STC VF,#V_CMP
        NEXT
        LOOSE
CMPRM:  XOR #$D0
        JZ  CMPRN
        STC R_OP,#>CMPW,#<CMPW
        LDA SRP
        JMP S0W
        LOOSE
CMPRN:  GETNUM CMPRN1,TRAP4
        STA RESL
        LML SRP
        LDA M+
        STA TL
        SUB RESL
        STA RESL
        LDA PCL+
        LMP
        INM
        LDA M+
        STA RESH
        LML SRP
        INM
        LDA M+
        STA TH
        SBB RESH
        STA RESH
        SBB A
        STA CF
        STC VF,#V_CMP
        NEXT

        LOOSE
NUMMEM: LDA IRL
        XOR #$F7
        JZ  NUMA
        XOR #$39
        JZ  NUMSP               ; ($CE: #n,(SP))
        LDA IRL
        JMP S2WH
        LOOSE
NUMSP:  GETNUM NUMSP1,TRAP4
        STA TL
        LDA PCL+
        LMP
        INM
        LDA M+
        STA TH
        LDA SPL
        STA XL
        LDA SPH
        JMP DFW
        LOOSE
NUMA:   GETNUM NUMA1,TRAP4      ; #n,a: this is how Unix sets PS, and most of its counters
        STA TL
        LDA PCL+
        LMP
        INM
        LDA M+
        STA TH
        PC6 DFWN

        NUMREG 25,CMPW
        STA TL                  ; (V's note wants the number)
        LML DRP
        SUB M+
        STA RESL
        LDA PCL+                ; (nothing here changes the carry)
        LMP
        INM
        JMP CMPN2               ; (the rest stands in the same page: a short jump, where the assembler's own cut would be a long one)
        LOOSE $05
CMPN2:  LDA M+
        STA TH
        LML DRP
        INM
        SBB M+
        STA RESH
        SBB A
        STA CF
        STC VF,#V_CMP
        NEXT
        NUMREGX 25,CMPW

        NUMREG 65,ADDW
        STA TL
        LML DRP
        ADDS M+
        STA RESL
        LDA PCL+
        LMP
        INM
        LDA M+
        STA TH
        LML DRP
        INM
        ADCS M+
        STA RESH
        SBB A
        STA CF
        STC VF,#V_ADD
        NEXT
        NUMREGX 65,ADDW

        NUMREG E5,SUBW
        STA TL
        LML DRP
        LDA M+
        SUB TL
        STA RESL
        STA (DRP)
        LDA PCL+
        LMP
        INM
        LDA M+
        STA TH
        LML DRP
        INM
        LDA M+
        SBB TH
        STA RESH
        LML DRP
        INM
        STA M+
        SBB A
        STA CF
        STC VF,#V_SUB
        NEXT
        NUMREGX E5,SUBW

        NUMREG 45,BICW
        STA TL
        LML DRP
        OR  M+                  ; the number's bits go off: (R or n) xor n
        XOR TL
        STA RESL
        STA (DRP)
        LDA PCL+
        LMP
        INM
        LDA M+
        STA TH
        LML DRP
        INM
        OR  M+
        XOR TH
        STA RESH
        LML DRP
        INM
        STA M+
        STC VF,#V_OFF
        NEXT
        NUMREGX 45,BICW

        NUMREG 35,BITW
        LML DRP
        AND M+
        STA RESL
        LDA PCL+
        LMP
        INM
        LDA M+
        LML DRP
        INM
        AND M+
        STA RESH
        STC VF,#V_OFF
        NEXT
        NUMREGX 35,BITW

        PLACE $55
        STA IRL
        STC R_OP,#>BISW,#<BISW
        JMP NUMMEM

; ============================================================
;  MOV, a third of all instructions but branches. It has its own code from a register, (R)+, -(R), X(R), (SP)+, X(SP), a and #n,
;  and to a register and -(SP) from any of those. What is left goes the long way
; ============================================================
        PLACE $10               ; MOV R,x. (The source is read last, for x may move the register)
        STA IRL
        LML IRL,#>TSRC0
        LDA M+
        STA SRP
        LML IRL,#>TDST
        LDA M+
        JN  MOVRM
MOVRR:  STA DRP                 ; MOV R,R
        LML SRP
        LDA M+
        STA (DRP)
        STA RESL
        LML SRP
        INM
        LDA M+
        STA RESH
        LML DRP
        INM
        STA M+
        STC VF,#V_OFF
        NEXT
        PLACE $11
        STA IRL
        LML IRL,#>TSRC1
        LDA M+
        JN  MOVPC
        STA SRP
        XOR #SPL
        JZ  MOVSPR
        LML IRL,#>TDST
        LDA M+
        JNN MOVRR
        JMP MOVRM
        LOOSE $10
MOVRM:  XOR #$80
        JZ  PUSHR               ; MOV R,-(SP),
        XOR #$30
        JZ  MOVRX               ;   MOV R,X(R),
        XOR #$40
        JZ  MOVRA               ;   MOV R,a: these two cannot move the register,
        JMP MOVRM2
        LOOSE
MOVRM2: LDA IRL
        AND #$3F
        XOR #$0E
        JZ  STORSP              ;   and MOV R,(SP)
MOVRG:  STC R_OP,#>MOVW,#<MOVW
        LDA SRP
        JMP S0W
        LOOSE $39
MOVRX:  DSTREG
        EA6 DRP,MRFW
        LOOSE $39
MOVRA:  PC6 MRFW
        LOOSE $39
MRFW:   LML XL,#>SCR            ; the register whose cell is SRP goes to the word at XL and A
        STA M+
        ADD #$20
        JC  MRIO
        LDA XL
        SHR A
        JC  TRAP4
        LML SRP
        LDA M+
        STA RESL
        OPND
        STA M+
        LML SRP
        INM
        LDA M+
        STA RESH
        OPNDH
        STA M+
        STC VF,#V_OFF
        NEXT
        LOOSE $39
MRIO:   LML SRP                 ; a device
        LDA M+
        STA TL
        LML SRP
        INM
        LDA M+
        STA TH
        LML XL,#>SCR
        LDA M+
        ADD #$20
        JMP MDIO
        LOOSE $11
MOVSPR: LML IRL,#>TDST          ; MOV SP,R. (To memory SP goes the long way, for -(SP) moves it)
        LDA M+
        JNN MOVRR
        JMP MOVRG
        LOOSE $11
MOVPC:  STC R_OP,#>MOVW,#<MOVW
        JMP SP0W

        PLACE $106,$00
PUSHR:  LDA #$FE                ; SP - 2
        ADDS SPL
        JNC PUSHRB
        SHR A
        JC  TRAP4
        LDA SPH
PUSHR1: LML SPL,#>SCR           ;   planted
        STA M+
        ADD #$20
        JC  PUSHRX
        LML SRP
        LDA M+
        STA RESL
        LML SPL,#>SCR
        LMH M+
        STA M+
        LML SRP
        INM
        LDA M+
        STA RESH
        LML SPL,#>SCR
        LMH M+
        INM
        STA M+
        STC VF,#V_OFF
        NEXT
        LOOSE $39
PUSHRB: LDA #$FF
        ADDS SPH
STORSP: LDA SPL
        SHR A
        JC  TRAP4
        LDA SPH
        JMP PUSHR1
        LOOSE $39
PUSHRX: LML SRP                 ; SP is in the top 8K. The long way, from where it stores
        LDA M+
        STA TL
        LML SRP
        INM
        LDA M+
        STA TH
PUSHTX: STC R_OP,#>MOVW,#<MOVW
        LDA SPL
        STA XL
        LDA SPH
        JMP DFW

        PLACE $12
        STC R_OP,#>MOVW,#<MOVW
        JMP S1WL
        PLACE $13
        STC R_OP,#>MOVW,#<MOVW
        JMP S1WH
        PLACE $16
        STC R_OP,#>MOVW,#<MOVW
        JMP S3WL
        PLACE $17
        STC R_OP,#>MOVW,#<MOVW
        JMP S3WH
        PLACE $1A
        STC R_OP,#>MOVW,#<MOVW
        JMP S5WL
        PLACE $1B
        STC R_OP,#>MOVW,#<MOVW
        JMP S5WH
        PLACE $1E
        STC R_OP,#>MOVW,#<MOVW
        JMP S7WL
        PLACE $1F
        STC R_OP,#>MOVW,#<MOVW
        JMP S7WH

; ---- From memory. The word comes into TL and TH
        PLACE $14
        LOWREG
M2W:    STA SRP
        EA2 SRP,MFW
        PLACE $18
        LOWREG
M4W:    STA SRP
        EA4 SRP,MFW
        PLACE $19
        HIGHREG MPC4
        JMP M4W
        LOOSE
MPC4:   STC R_OP,#>MOVW,#<MOVW
        JMP SP4W
        PLACE $1C
        LOWREG
M6W:    STA SRP
        EA6 SRP,MFW
        PLACE $1D
        STA IRL
        ADD A
        JNC M6W45
        JN  MPC6
        GETNUM M6WSP,PCBAD      ; X(SP)
        ADD SPL
        STA XL
        LDA PCL+
        LMP
        INM
        LDA M+
        ADC SPH
        JMP MFW
        LOOSE
M6W45:  LML IRL,#>TSRC1
        LDA M+
        JMP M6W
        LOOSE
MPC6:   PC6 MFW

        PLACE $15
        STA IRL
        ADD A
        JNC M2W45
        JN  MOVN
        LDA SPH                 ; (SP)+
        ADD #$20
        JC  MSPX
        LDA SPL+
        LMP
        SHR A
        JC  MSPX
        LDA M+
        STA TL
        LDA SPL+
        LMP
        INM
        LDA M+
        STA TH
        LDA #2
        ADDS SPL
        JNC MDW
        INC SPH
        JMP MDW
        LOOSE $15
MSPX:   STC R_OP,#>MOVW,#<MOVW
        JMP S2WSP2
        LOOSE $15
M2W45:  LML IRL,#>TSRC1
        LDA M+
        JMP M2W
        LOOSE $15
MOVN:   GETNUM MOVN1,TRAP4      ; #n
        STA TL
        LDA PCL+
        LMP
        INM
        LDA M+
        STA TH
        JMP MDW

        PLACE $105,$00
MFW:    STA XH                  ; the source is the word at XL and XH
        ADD #$20
        JC  MIOW
        LML IRL,#>TDST          ; and where does it go?
        LDA M+
        JN  MFM
        STA DRP                 ; to a register: there is nothing left that could trap, so it goes there at once
        LDA XL+
        LMP
        SHR A
        JC  TRAP4
        LDA M+
        STA (DRP)
        STA RESL
        LDA XL+
        LMP
        INM
        LDA M+
        STA RESH
        LML DRP
        INM
        STA M+
        STC VF,#V_OFF
        NEXT
        LOOSE $38
MFM:    STA DMLO                ; to memory
        LDA XL+
        LMP
        SHR A
        JC  TRAP4
        LDA M+
        STA TL
        LDA XL+
        LMP
        INM
        LDA M+
        STA TH
        RET DM
        LOOSE $38
MDW:    LML IRL,#>TDST          ; the word in TL and TH
        LDA M+
        JN  MDM
        STA DRP
        LDA TL
        STA (DRP)
        STA RESL
        LDA TH
        STA RESH
        LML DRP
        INM
        STA M+
        STC VF,#V_OFF
        NEXT
        LOOSE $38
MIOW:   XOR #$1F                ; MOV PS,x? (A is the high byte + $20)
        JNZ MIOW1
        LDA XL
        XOR #$FE
        JNZ MIOW1
        CALL GETPS
        LDA PSW
        STA TL
        STC TH,#0
        JMP MDW
        LOOSE
MIOW1:  STC R_OP,#>MOVW,#<MOVW
        JMP SIOW
        LOOSE $38
MDM:    STA DMLO
        RET DM

        LOOSE $38
PUSHT:  LDA #$FE                ; to -(SP)
        ADDS SPL
        JNC PUSHTB
        SHR A
        JC  TRAP4
        LDA SPH
PUSHT1: LML SPL,#>SCR
        STA M+
        ADD #$20
        JC  PUSHTX
        LDA TL
        STA RESL
        LML SPL,#>SCR
        LMH M+
        STA M+
        LDA TH
        STA RESH
        LML SPL,#>SCR
        LMH M+
        INM
        STA M+
        STC VF,#V_OFF
        NEXT
        LOOSE $38
PUSHTB: LDA #$FF
        ADDS SPH
        LDA SPL
        SHR A
        JC  TRAP4
        LDA SPH
        JMP PUSHT1
        TWOB A,CMPB
        TWOB B,BITB
        TWOB C,BICB
        TWOB D,BISB

; ---- XOR R,x is one more of them: its register stands where a source's does
        PLACE $78
        STC R_OP,#>XORW,#<XORW
        JMP S0WL
        PLACE $79
        STC R_OP,#>XORW,#<XORW
        JMP S0WH

; ---- THE SOURCE'S REGISTER: its two lowest bits are at the top of the low byte. A = its cell. For H it may be PC, whose
;      code is at \1
        MACRO LOWREG
        STA IRL
        LML IRL,#>TSRC0
        LDA M+
        ENDM
        MACRO HIGHREG
        STA IRL
        LML IRL,#>TSRC1
        LDA M+
        JN  \1
        ENDM

; ---- THE SOURCE IS A REGISTER. It must be read AFTER the destination's address is worked out, for MOV R1,(R1)+
;      stores R1 as it is then. So: read it now, and if the destination moves the same register, put that right
        LOOSE $34
S0WH:   HIGHREG SP0W
        JMP S0W
        LOOSE
S0WL:   LOWREG
S0W:    STA SRP
        LML SRP
        LDA M+
        STA TL
        LML SRP
        INM
        LDA M+
        STA TH
        LML IRL,#>TDST          ; (this is DPHW, below, with a question more)
        LDA M+
        JNN DREG
        STA DWLO
        LML IRL,#>TREG
        LDA M+
        XOR SRP
        JZ  S0WS
S0WGO:  RET DW
        LOOSE
S0WS:   LDA IRL                 ; the same register,
        AND #$38
        SUB #$10
        JC  S0WGO               ;   1: it does not move
        SUB #$10
        JC  S0WUP               ;   2 and 3: it goes up by 2
        SUB #$10
        JNC S0WGO               ;   6 and 7: it does not move
        LDA #$FE                ;   4 and 5: down by 2
        ADDS TL
        JC  S0WGO
        LDA #$FF
        ADDS TH
        JMP S0WGO
        LOOSE
S0WUP:  LDA #2
        ADDS TL
        JNC S0WGO
        INC TH
        JMP S0WGO

        LOOSE
S0BH:   HIGHREG SP0B
        JMP S0B
        LOOSE
S0BL:   LOWREG
S0B:    STA SRP
        LML SRP
        LDA M+
        STA TL
        LML IRL,#>TDST
        LDA M+
        JNN DREG
        STA DBLO
        LML IRL,#>TREG
        LDA M+
        XOR SRP
        JZ  S0BS
S0BGO:  RET DB
        LOOSE
S0BS:   LDA IRL
        AND #$38
        SUB #$10
        JC  S0BGO
        JZ  S0BUP1              ;   2: up by 1,
        SUB #$10
        JC  S0BUP2              ;   3: by 2
        JZ  S0BDN1              ;   4: down by 1
        SUB #$10
        JNC S0BGO
S0BDN2: LDA #$FE                ;   5: by 2
        ADDS TL
        JMP S0BGO
        LOOSE
S0BUP1: LDA SRP
        XOR #SPL                ; (SP goes by 2 in any case)
        JZ  S0BUP2
        INC TL
        JMP S0BGO
        LOOSE
S0BUP2: LDA #2
        ADDS TL
        JMP S0BGO
        LOOSE
S0BDN1: LDA SRP
        XOR #SPL
        JZ  S0BDN2
        LDA #$FF
        ADDS TL
        JMP S0BGO

; ---- The source is PC itself. If the destination has a word after the instruction, PC is after that one
        LOOSE
SP0W:   CALL SPC
        JMP DPHW
        LOOSE
SP0B:   CALL SPC
        JMP DPHB
        LOOSE
SPC:    LDA #2
        ADD PCL
        STA TL
        LDA PCH
        ADC #0
        STA TH
        LDA IRL
        AND #$30
        XOR #$30                ; X(R) and @X(R)
        JZ  SPCUP
        LDA IRL
        AND #$37
        XOR #$17                ; (PC)+ and @(PC)+
        JZ  SPCUP
        XOR #$30                ; -(PC) and @-(PC)
        JZ  SPCDN
        RET SPC
        LOOSE
SPCUP:  LDA #2
        ADDS TL
        LDA #0
        ADCS TH
        RET SPC
        LOOSE
SPCDN:  LDA #$FE
        ADDS TL
        LDA #$FF
        ADCS TH
        RET SPC

; ---- The source's address, and then the word there
        LOOSE
S1WH:   HIGHREG SP1W
        JMP S1W
        LOOSE
S1WL:   LOWREG
S1W:    STA SRP
        EA1 SRP,SFW
        LOOSE $34
S2WH:   STA IRL                 ; bits 7 and 6 say which: R4, R5, SP or PC
        ADD A
        JNC S2W45
        JN  SP2W
        LDA SPH                 ; (SP)+: SP is two registers of the machine, so nothing has to be looked up
        ADD #$20
        JC  S2WSP2
        LDA SPL+
        LMP
        SHR A
        JC  S2WSP2
        LDA M+
        STA TL
        LDA SPL+
        LMP
        INM
        LDA M+
        STA TH
        LDA #2
        ADDS SPL
        JNC DPHW
        INC SPH
        JMP DPHW
        LOOSE
S2WSP2: LDA #SPL                ; it points at no memory: the plain way finds out what it is
        JMP S2W
        LOOSE
S2W45:  LML IRL,#>TSRC1
        LDA M+
        JMP S2W
        LOOSE
S2WL:   LOWREG
S2W:    STA SRP
        EA2 SRP,SFW
        LOOSE
S3WH:   HIGHREG SP3W
        JMP S3W
        LOOSE
S3WL:   LOWREG
S3W:    STA SRP
        EA2 SRP,SPTRW
        LOOSE
S4WH:   HIGHREG SP4W
        JMP S4W
        LOOSE
S4WL:   LOWREG
S4W:    STA SRP
        EA4 SRP,SFW
        LOOSE
S5WH:   HIGHREG SP5W
        JMP S5W
        LOOSE
S5WL:   LOWREG
S5W:    STA SRP
        EA4 SRP,SPTRW
        LOOSE $34
S6WH:   STA IRL
        ADD A
        JNC S6W45
        JN  SP6W
        GETNUM S6WSP,PCBAD      ; X(SP)
        ADD SPL
        STA XL
        LDA PCL+
        LMP
        INM
        LDA M+
        ADC SPH
        JMP SFW
        LOOSE
S6W45:  LML IRL,#>TSRC1
        LDA M+
        JMP S6W
        LOOSE
S6WL:   LOWREG
S6W:    STA SRP
        EA6 SRP,SFW
        LOOSE
S7WH:   HIGHREG SP7W
        JMP S7W
        LOOSE
S7WL:   LOWREG
S7W:    STA SRP
        EA6 SRP,SPTRW
        LOOSE
SP1W:   PC1 SFW
        LOOSE $34
SP2W:   GETNUM SP2W1,TRAP4      ; #n: THE NUMBER AFTER THE INSTRUCTION. PC is good, so this address needs no looking at
        STA TL
        LDA PCL+
        LMP
        INM
        LDA M+
        STA TH
        LML IRL,#>TDST          ; (DPHW again: this is the commonest source of all)
        LDA M+
        JNN DREG
        STA DWLO
        RET DW
        LOOSE
SP3W:   ABSA SFW
        LOOSE
SP4W:   PC4 SFW
        LOOSE
SP5W:   PC4 SPTRW
        LOOSE
SP6W:   PC6 SFW
        LOOSE
SP7W:   PC6 SPTRW
        LOOSE
        PTR SPTRW,SFW

        PLACE $109,$00
SFW:    STA XH                  ; THE SOURCE IS THE WORD AT XL, XH
        ADD #$20
        JC  SIOW                ; it is in the top 8K
SFW2:   LDA XL+
        LMP                     ; (A and the carry are free: LMP and a jump leave MAR where it is)
        SHR A
        JC  TRAP4               ; an odd address
        LDA M+
        STA TL
        LDA XL+
        LMP
        INM
        LDA M+
        STA TH
DPHW:   LML IRL,#>TDST          ; and now the destination. (A label inside the piece: it falls through)
        LDA M+
        JNN DREG
        STA DWLO
        RET DW

        LOOSE $34
DREG:   STA XL                  ; it is a register: its address is $FE and its cell
        LML XL,#>SCR
        STI #$FE
        RET OP

        LOOSE
S1BH:   HIGHREG SP1B
        JMP S1B
        LOOSE
S1BL:   LOWREG
S1B:    STA SRP
        EA1 SRP,SFB
        LOOSE
S2BH:   HIGHREG SP2B
        JMP S2B
        LOOSE
S2BL:   LOWREG
S2B:    STA SRP
        XOR #SPL
        JZ  S2BSP
        LML SRP
        INC M+                  ; the register + 1
        JZ  S2BC
        SUB #1
        STA XL
        LML SRP
        INM
        LDA M+
        JMP SFB
        LOOSE
S2BC:   STC XL,#$FF
        LML SRP
        INM
        INC M+
        SUB #1
        JMP SFB
        LOOSE
S2BSP:  EA2 SRP,SFB
        LOOSE
S3BH:   HIGHREG SP3B
        JMP S3B
        LOOSE
S3BL:   LOWREG
S3B:    STA SRP
        EA2 SRP,SPTRB
        LOOSE
S4BH:   HIGHREG SP4B
        JMP S4B
        LOOSE
S4BL:   LOWREG
S4B:    STA SRP
        XOR #SPL
        JZ  S4BSP
        LML SRP
        LDA #$FF
        ADDS M+
        STA XL
        JNC S4BC
        LML SRP
        INM
        LDA M+
        JMP SFB
        LOOSE
S4BC:   LML SRP
        INM
        LDA #$FF
        ADDS M+
        JMP SFB
        LOOSE
S4BSP:  EA4 SRP,SFB
        LOOSE
S5BH:   HIGHREG SP5B
        JMP S5B
        LOOSE
S5BL:   LOWREG
S5B:    STA SRP
        EA4 SRP,SPTRB
        LOOSE
S6BH:   HIGHREG SP6B
        JMP S6B
        LOOSE
S6BL:   LOWREG
S6B:    STA SRP
        EA6 SRP,SFB
        LOOSE
S7BH:   HIGHREG SP7B
        JMP S7B
        LOOSE
S7BL:   LOWREG
S7B:    STA SRP
        EA6 SRP,SPTRB
        LOOSE
SP1B:   PC1 SFB
        LOOSE
SP2B:   GETNUM SP2B1,TRAP4      ; #n
        STA TL
        JMP DPHB
        LOOSE
SP3B:   ABSA SFB
        LOOSE
SP4B:   PC4 SFB
        LOOSE
SP5B:   PC4 SPTRB
        LOOSE
SP6B:   PC6 SFB
        LOOSE
SP7B:   PC6 SPTRB
        LOOSE
        PTR SPTRB,SFB

        LOOSE $34
SFB:    STA XH                  ; THE SOURCE IS THE BYTE AT XL, XH
        ADD #$20
        JC  SIOB
SFB2:   LDA XL+
        LMPA
        STA TL
DPHB:   LML IRL,#>TDST
        LDA M+
        JNN DREG
        STA DBLO
        RET DB

; ============================================================
;  THE DESTINATION'S ADDRESS. TDST has the low byte of where the code is, and R_DW, R_DB and R_DJ the page: the same low bytes
;  in three pages. $88 to $B8 are the ways 1 to 7 with R0 to SP, $C0 to $F8 the ways 0 to 7 with PC, and $80 is -(SP)
; ============================================================
        PREFIX $101,$30,0       ; all of these places are in one page
        PREFIX $102,$31,0
        PREFIX $103,$32,0
        PREFIX $104,$33,0       ; and MOV's own
        PREFIX $105,$38,0       ; four pages for the busiest pieces: the first of each has a place, and the others ask for the page
        PREFIX $106,$39,0
        PREFIX $107,$3A,0
        PREFIX $108,$3B,0
        PREFIX $109,$34,0       ;   (and a fifth for the long way)

        PLACE $101,$80
        PUSHA DFW
        PLACE $101,$88
DW1:    DSTREG
        EA1 DRP,DFW
        PLACE $101,$90
        DSTREG
        EA2 DRP,DFW
        PLACE $101,$98
DW3:    DSTREG
        EA2 DRP,DPTRW
        PLACE $101,$A0
        DSTREG
        EA4 DRP,DFW
        PLACE $101,$A8
DW5:    DSTREG
        EA4 DRP,DPTRW
        PLACE $101,$B0
        DSTREG
        EA6 DRP,DFW
        PLACE $101,$B8
DW7:    DSTREG
        EA6 DRP,DPTRW
        PLACE $101,$C0
DWP0:   JMP DPC0
        PLACE $101,$C8
DWP1:   PC1 DFW
        PLACE $101,$D0
DWP2:   GETWORD WPDFW,TRAP4     ; #n. PC is good, so this address needs no looking at
        LDA PCL
        STA XL
        LDA PCH
        LML XL,#>SCR
        STA M+
        RET OP
        PLACE $101,$D8
        ABSA DFW
        PLACE $101,$E0
DWP4:   PC4 DFW
        PLACE $101,$E8
DWP5:   PC4 DPTRW
        PLACE $101,$F0
        PC6 DFW
        PLACE $101,$F8
DWP7:   PC6 DPTRW
        LOOSE
        PTR DPTRW,DFW

        LOOSE $3A
DFWN:                           ; (a second name, for the macro PC6 makes labels of it)
DFW:    LML XL,#>SCR            ; THE DESTINATION IS THE WORD AT XL and A: planted
        STA M+
        ADD #$20
        JC  DIOW                ; it is in the top 8K
        LDA XL
        SHR A
        JC  TRAP4
        RET OP

; ---- PC is the destination itself. PT has it, and the operation works on PT as on any register. Then PC has to be
;      put right: see MADE-UP INSTRUCTIONS
        LOOSE
DPC0:   CALL PTSET
        LDA #PTL
        JMP DREG

        PLACE $102,$88
DB1:    DSTREG
        EA1 DRP,DFB
        PLACE $102,$90
        DSTREG
        XOR #SPL
        JZ  DB2SP
        LML DRP
        INC M+
        JZ  DB2C
        SUB #1
        STA XL
        LML DRP
        INM
        LDA M+
        JMP DFB
        LOOSE
DB2C:   STC XL,#$FF
        LML DRP
        INM
        INC M+
        SUB #1
        JMP DFB
        LOOSE
DB2SP:  EA2 DRP,DFB
        PLACE $102,$98
        DSTREG
        EA2 DRP,DPTRB
        PLACE $102,$80
        PUSHA DFB
        PLACE $102,$A0
        DSTREG
        LML DRP
        LDA #$FF
        ADDS M+
        STA XL
        JNC DB4C
        LML DRP
        INM
        LDA M+
        JMP DFB
        LOOSE
DB4C:   LML DRP
        INM
        LDA #$FF
        ADDS M+
        JMP DFB
        PLACE $102,$A8
        DSTREG
        EA4 DRP,DPTRB
        PLACE $102,$B0
        DSTREG
        EA6 DRP,DFB
        PLACE $102,$B8
        DSTREG
        EA6 DRP,DPTRB
        PLACE $102,$C0
        JMP DPC0
        PLACE $102,$C8
        PC1 DFB
        PLACE $102,$D0
        PC2 DFB
        PLACE $102,$D8
        ABSA DFB
        PLACE $102,$E0
        PC4 DFB
        PLACE $102,$E8
        PC4 DPTRB
        PLACE $102,$F0
        PC6 DFB
        PLACE $102,$F8
        PC6 DPTRB
        LOOSE
        PTR DPTRB,DFB

        LOOSE
DFB:    LML XL,#>SCR            ; THE DESTINATION IS THE BYTE AT XL and A
        STA M+
        ADD #$20
        JC  DIOB
        RET OP

; ---- Where JMP and JSR go. The address is not looked at here: a jump to an odd one is made, and then traps
        PLACE $103,$80
        PUSHA DFJ
        PLACE $103,$88
DJ1:    DSTREG
        EA1 DRP,DFJ
        PLACE $103,$90
        DSTREG
        EA2 DRP,DFJ
        PLACE $103,$98
        DSTREG
        EA2 DRP,DPTRJ
        PLACE $103,$A0
        DSTREG
        EA4 DRP,DFJ
        PLACE $103,$A8
        DSTREG
        EA4 DRP,DPTRJ
        PLACE $103,$B0
        DSTREG
        EA6 DRP,DFJ
        PLACE $103,$B8
        DSTREG
        EA6 DRP,DPTRJ
        PLACE $103,$C0
        JMP TRAP4               ; (JMP PC)
        PLACE $103,$C8
        PC1 DFJ
        PLACE $103,$D0
        JMP DPC2J
        LOOSE
DPC2J:  LDA #2                  ; (PC)+: the word after the instruction itself. It is not read, so it need not be there
        ADDS PCL
        STA XL
        JNC DPC2J1
        INC PCH
DPC2J1: LDA PCH
        JMP DFJ
        PLACE $103,$D8
        ABSA DFJ
        PLACE $103,$E0
        PC4 DFJ
        PLACE $103,$E8
        PC4 DPTRJ
        PLACE $103,$F0
        PC6 DFJ
        PLACE $103,$F8
        PC6 DPTRJ
        LOOSE
        PTR DPTRJ,DFJ
        LOOSE
DFJ:    STA XH
        RET OP

; ---- Where MOV stores, if not in a register. It has these places of its own, for it needs no R_OP, and has its own end
        MACRO MOVDST            ; the ways that few use go the long way
        PLACE $104,$\1
        STC R_OP,#>MOVW,#<MOVW
        JMP \2
        ENDM
        MOVDST 98,DW3
        MOVDST A8,DW5
        MOVDST B8,DW7
        MOVDST C0,DWP0
        MOVDST C8,DWP1
        MOVDST D0,DWP2
        MOVDST E0,DWP4
        MOVDST E8,DWP5
        MOVDST F8,DWP7
        PLACE $104,$88
DM1:    DSTREG
        EA1 DRP,MDFW
        PLACE $104,$90
        DSTREG
        EA2 DRP,MDFW
        PLACE $104,$A0
        DSTREG
        EA4 DRP,MDFW
        PLACE $104,$80
        JMP PUSHT
        PLACE $104,$B0
        DSTREG
        EA6 DRP,MDFW
        PLACE $104,$D8
        ABSA MDFW
        PLACE $104,$F0
        PC6 MDFW

        PLACE $107,$00
MDFW:   LML XL,#>SCR            ; TL and TH go to the word at XL and A: planted
        STA M+
        ADD #$20
        JC  MDIO
        LDA XL
        SHR A
        JC  TRAP4
        LDA TL
        STA RESL
        OPND
        STA M+
        LDA TH
        STA RESH
        OPNDH
        STA M+
        STC VF,#V_OFF
        NEXT
        LOOSE $3A
MDIO:   XOR #$1F                ; (A is the high byte + $20)
        JNZ MDIO1
        LDA XL
        XOR #$FE
        JZ  PSMOV               ; MOV x,PS
        LDA #$1F
MDIO1:  STC R_OP,#>MOVW,#<MOVW
        XOR #$1F
        JMP DIOW

        LOOSE
DPHJ:   LML IRL,#>TDST
        LDA M+
        JNN TRAP4               ; a register is no place to jump to
        STA DJLO
        RET DJ

; ============================================================
;  THE OPERATIONS. The source is in TL and TH, and OPND puts MAR on the destination
; ============================================================
        PLACE $102,$00          ; (these three have places of their own, so that DIOW can tell them by R_OP)
MOVW:   LDA TL
        STA RESL
        OPND
        STA M+
        LDA TH
        STA RESH
        OPNDH
        STA M+
        STC VF,#V_OFF
        NEXT

        LOOSE
ADDW:   LDA TL
        OPND
        ADDS M+
        STA RESL
        LDA TH
        OPNDH
        ADCS M+
        STA RESH
        SBB A                   ; C: 0, or $FF with the carry
        STA CF
        STC VF,#V_ADD
        NEXT

        LOOSE
SUBW:   OPND
        LDA M+
        SUB TL
        STA RESL
        OPND
        STA M+                  ; (the carry stays through all this)
        OPNDH
        LDA M+
        SBB TH
        STA RESH
        OPNDH
        STA M+
        SBB A
        STA CF
        STC VF,#V_SUB
        NEXT

        PLACE $102,$20
BISW:   LDA TL
        OPND
        ORS M+
        STA RESL
        LDA TH
        OPNDH
        ORS M+
        STA RESH
        STC VF,#V_OFF
        NEXT

        LOOSE
XORW:   LDA TL
        OPND
        XORS M+
        STA RESL
        LDA TH
        OPNDH
        XORS M+
        STA RESH
        STC VF,#V_OFF
        NEXT

        PLACE $102,$40
BICW:   LDA TL                  ; the bits of the source go off: (D or S) xor S
        OPND
        OR  M+
        XOR TL
        STA RESL
        OPND
        STA M+
        LDA TH
        OPNDH
        OR  M+
        XOR TH
        STA RESH
        OPNDH
        STA M+
        STC VF,#V_OFF
        NEXT

; ---- THESE ONLY READ THEIR DESTINATION. They start in the page $30, and no other operation does: when the destination is a
;      device's register, that is how the ROM knows that nothing is stored in it
        PLACE $101,$00
CMPW:   LDA TL
        OPND
        SUB M+
        STA RESL
        LDA TH
        OPNDH
        SBB M+
        STA RESH
        SBB A
        STA CF
        STC VF,#V_CMP
        NEXT
        PLACE $101,$08
BITW:   LDA TL
        OPND
        AND M+
        STA RESL
        LDA TH
        OPNDH
        AND M+
        STA RESH
        STC VF,#V_OFF
        NEXT
        PLACE $101,$10
CMPB:   LDA TL
        OPND
        SUB M+
        STA RESL
        STA RESH
        SBB A
        STA CF
        STC VF,#V_CMPB
        NEXT
        PLACE $101,$18
BITB:   LDA TL
        OPND
        AND M+
        STA RESL
        STA RESH
        STC VF,#V_OFF
        NEXT
        PLACE $101,$20
TSTW:   OPND
        LDA M+
        STA RESL
        OPNDH
        LDA M+
        STA RESH
        STC CF,#0
        STC VF,#V_OFF
        NEXT
        PLACE $101,$28
TSTB:   OPND
        LDA M+
        STA RESL
        STA RESH
        STC CF,#0
        STC VF,#V_OFF
        NEXT

; ---- MOVB. Into a register it fills all 16 bits, with the sign
        LOOSE
MOVB:   LDA TL
        STA RESL
        STA RESH
        OPND
        STA M+
        STC VF,#V_OFF
        LDA IRL
        AND #$38                ; is the destination a register?
        JZ  MOVBR
        NEXT
        LOOSE
MOVBR:  LDA TL
        ADD A
        SBB A                   ; the sign, eight times
        OPNDH
        STA M+
        NEXT

        LOOSE
BICB:   LDA TL
        OPND
        OR  M+
        XOR TL
        STA RESL
        STA RESH
        OPND
        STA M+
        STC VF,#V_OFF
        NEXT
        LOOSE
BISB:   LDA TL
        OPND
        ORS M+
        STA RESL
        STA RESH
        STC VF,#V_OFF
        NEXT

; ============================================================
;  ONE OPERAND. Two bits of the low byte say which of four it is
; ============================================================
        MACRO ONEOF             ; carry and sign = those two bits. \1 for 00 and 01, \2 for 10 and 11
        STA IRL
        ADD A
        JC  \2
        JN  \1
        ENDM

; ---- The commonest of them on a register: DRP is its cell. (To memory: on the long way, where DPHW would be next)
        MACRO ONREG
        LML IRL,#>TDST
        LDA M+
        JN  \1
        STA DRP
        ENDM

        PLACE $0A
        ONEOF COMW1,INCW1
        ONREG CLRW1
        LML DRP                 ; CLR R
        STI #0
        STI #0
        JMP CLRW2
        LOOSE
CLRW1:  STA DWLO
        XOR #$90
        JZ  CLRUP
CLRW3:  STC R_OP,#>CLRW,#<CLRW
        RET DW
        LOOSE
CLRUP:  DSTREG                  ; CLR (R)+
        LML DRP
        INM
        LDA M+
        ADD #$20
        JC  CLRW3
        LML DRP
        LDA M+
        LMP
        SHR A
        JC  CLRW3
        STI #0
        STI #0
        LDA #2
        LML DRP
        ADDS M+
        JNC CLRW2
        INC M+
        JMP CLRW2
        LOOSE
COMW1:  STC R_OP,#>COMW,#<COMW
        JMP DPHW
        LOOSE
INCW1:  JN  DECW1
        ONREG INCW2
        LML DRP                 ; INC R
        INC M+
        STA RESL
        STC VF,#V_INC
        JZ  INCWC2
        LML DRP
        INM
        LDA M+
        STA RESH
        NEXT
        LOOSE
INCWC2: LML DRP
        INM
        INC M+
        STA RESH
        NEXT
        LOOSE
INCW2:  STC R_OP,#>INCW,#<INCW
        STA DWLO
        RET DW
        LOOSE
DECW1:  ONREG DECW2
        LML DRP                 ; DEC R
        LDA #$FF
        ADDS M+
        STA RESL
        STC VF,#V_DEC
        JNC DECWC2
        LML DRP
        INM
        LDA M+
        STA RESH
        NEXT
        LOOSE
DECWC2: LDA #$FF
        LML DRP
        INM
        ADDS M+
        STA RESH
        NEXT
        LOOSE
DECW2:  STC R_OP,#>DECW,#<DECW
        STA DWLO
        RET DW
        PLACE $0B
        ONEOF ADCW1,SBCW1
        STC R_OP,#>NEGW,#<NEGW
        JMP DPHW
        LOOSE
ADCW1:  STC R_OP,#>ADCW,#<ADCW
        JMP DPHW
        LOOSE
SBCW1:  JN  TSTW1
        STC R_OP,#>SBCW,#<SBCW
        JMP DPHW
        LOOSE
TSTW1:  ONREG TSTW2
        LML DRP                 ; TST R
        LDA M+
        STA RESL
        LML DRP
        INM
        LDA M+
        STA RESH
        STC CF,#0
        STC VF,#V_OFF
        NEXT
        LOOSE
TSTW2:  STA DWLO
        XOR #$90
        JZ  TSTUP
        XOR #$90-$80            ; ($80 is -(SP))
        JZ  TSTPSH
        XOR #$F0-$80
        JZ  TSTA
        XOR #$F0-$B0
        JZ  TSTXR
TSTX2:  STC R_OP,#>TSTW,#<TSTW
        RET DW
        LOOSE
TSTUP:  LDA IRL
        XOR #$D6
        JZ  TSTPOP
        JMP TSTX2
        LOOSE
TSTA:   PC6 TFW                 ; TST a and TST X(R): the word is read as a source is
        LOOSE
TSTXR:  DSTREG
        EA6 DRP,TFW
        LOOSE
TFW:    STA XH
        ADD #$20
        JC  TIOW
        LDA XL+
        LMP
        SHR A
        JC  TRAP4
        LDA M+
        STA RESL
        LDA XL+
        LMP
        INM
        LDA M+
        STA RESH
        STC CF,#0
        STC VF,#V_OFF
        NEXT
        LOOSE
TIOW:   STC R_OP,#>TSTW,#<TSTW
        LDA XH
        JMP DFW
; ---- TST (SP)+: how a compiler's program throws the top of its stack away
        LOOSE
TSTPOP: LDA SPH
        ADD #$20
        JC  TSTPX
        LDA SPL+
        LMP
        SHR A
        JC  TSTPX
        LDA M+
        STA RESL
        LDA SPL+
        LMP
        INM
        LDA M+
        STA RESH
        STC CF,#0
        STC VF,#V_OFF
        LDA #2
        ADDS SPL
        JC  TSTPC
        NEXT
        LOOSE
TSTPC:  INC SPH
        NEXT
        LOOSE
TSTPSH: LDA #$FE                ; TST -(SP): and how it makes room for one more
        ADDS SPL
        JNC TSTPB
TSTP1:  LDA SPH
        ADD #$20
        JC  TSTPY
        LDA SPL+
        LMP
        SHR A
        JC  TRAP4
        LDA M+
        STA RESL
        LDA SPL+
        LMP
        INM
        LDA M+
        STA RESH
        STC CF,#0
        STC VF,#V_OFF
        NEXT
        LOOSE
TSTPB:  LDA #$FF
        ADDS SPH
        JMP TSTP1
        LOOSE
TSTPY:  LDA #2                  ; SP is in the top 8K: back, and the long way
        ADDS SPL
        JNC TSTPX
        INC SPH
TSTPX:  STC R_OP,#>TSTW,#<TSTW
        RET DW
        PLACE $0C
        ONEOF ROLW1,ASRW1
        STC R_OP,#>RORW,#<RORW
        JMP DPHW
        LOOSE
ROLW1:  STC R_OP,#>ROLW,#<ROLW
        JMP DPHW
        LOOSE
ASRW1:  JN  ASLW1
        STC R_OP,#>ASRW,#<ASRW
        JMP DPHW
        LOOSE
ASLW1:  ONREG ASLW2
        LML DRP                 ; ASL R
        LDA M+
        ADD A
        STA RESL
        STA (DRP)
        LML DRP
        INM
        LDA M+
        ADC A
        STA RESH
        LML DRP
        INM
        STA M+
        SBB A
        STA CF
        STC VF,#V_NC
        NEXT
        LOOSE
ASLW2:  STC R_OP,#>ASLW,#<ASLW
        STA DWLO
        RET DW
        PLACE $0D
        ONEOF TRAP10,MTPI1      ; MARK, or MFPI, which this PDP-11 has not
        JMP MARK
        LOOSE
MTPI1:  JNN TRAP10              ; (MTPI)
        STC R_OP,#>SXTW,#<SXTW
        JMP DPHW

; ---- CLRB (R)+: how Unix clears memory for a new program, and a third of all it does is in that loop of four
;      instructions: CMP #n,R - BLOS - CLRB (R)+ - BR
        PLACE $8A
        STA IRL
        LML IRL,#>TUP
        LDA M+
        JN  CLRB1
        STA DRP
        LML DRP
        INM
        LDA M+
        ADD #$20
        JC  CLRB2               ; a device
        LML DRP
        LDA M+
        LMP
        STI #0
        LML DRP
        INC M+
        JZ  CLRBUC
        JMP CLRBU1
        LOOSE $0A
CLRBU1: STC RESL,#0
        STC RESH,#0
        STC CF,#0
        STC VF,#V_OFF
        IF CLEARS
        LDA #2                  ; this is NEXT, and on its way it looks if a BR back to that CMP comes next
        ADDS PCL
        LMPA
        XOR #$FB                ; (five words back)
        JZ  CLRL
        XOR #$FB
        DISP JNC
        JMP NEXTC
        ELSE
        NEXT
        ENDIF
        LOOSE $0A
CLRBUC: INC M+
        JMP CLRBU1
        IF CLEARS
; ---- THE LOOP ITSELF, IN ONE GO. (tools/build_roms.sh sets CLEARS. Without it the ROM is 158 bytes shorter, and Unix
;      a fifth slower.) Is this CLRB in the loop
;              CMP #n,R        PC - 8, when PC is on the BR
;              BLOS out        PC - 4
;              CLRB (R)+       PC - 2
;              BR   .-8        PC
;      with the same R? Then the ROM does here what the loop would do, up to R = n or to the end of R's page: 6 steps
;      a byte and not 183. Afterwards everything is as it is after a CLRB, and the BR comes next: so the loop ends by itself.
;      Nothing can come between, for an interrupt comes only where time is counted, and that is at the BR.
;      It is left to go its own way if the loop's code lies over a page's end, or in the page that is being cleared
        LOOSE
CLRL:   JC  NEXTC
        LDA M+
        XOR #$01
        JNZ CLRLN               ; not BR
        LDA PCL
        SUB #8
        JC  CLRLN
        STA XL
        LDA PCH
        LML XL
        LMH A                   ; MAR is on the CMP. (Nothing in the next lines moves it but M+ and INM)
        LDA M+
        XOR IRL                 ; $C0 + R, and the CLRB is $10 + R
        XOR #$D0
        JNZ CLRLN
        LDA PCH
        LML XL
        LMH A
        INM
        LDA M+
        XOR #$25
        JNZ CLRLN
        INM
        INM
        INM
        LDA M+
        XOR #$83                ; BLOS
        JNZ CLRLN
        LDA PCH                 ; n goes to TL and TH. (They are free: V is off)
        LML XL
        LMH A
        INM
        INM
        LDA M+
        STA TL
        LDA PCH
        LML XL
        LMH A
        INM
        INM
        INM
        LDA M+
        STA TH
        LML DRP                 ; R goes to XL and XH
        LDA M+
        STA XL
        LML DRP
        INM
        LDA M+
        STA XH
        XOR PCH
        JZ  CLRLN               ; its page is the code's
        LDA XH
        ADD #$20
        JC  CLRLN               ;   or a device's
        LDA TH
        SUB XH
        JC  CLRLN               ; n is below R
        JZ  CLRL1
        LDA #0                  ; n is in a page further on: up to the end of this one, 256 - XL bytes
        SUB XL                  ;   (0 stands for 256)
        JMP CLRL2
        LOOSE
CLRL1:  LDA TL                  ; it is in the same page: n - R bytes
        SUB XL
        JCZ CLRLN
CLRL2:  STA CNT
        LDA XH
        LML XL,#>SCR
        STA M+
        LDA CNT
        OPND
CLRL3:  STI #0
        SUB #1
        JNZ CLRL3
        LDA CNT
        LML DRP
        ADDS M+
        JNZ CLRL4
        INC M+                  ; R came to the end of its page
CLRL4:  LDA #$C0                ; time went by: for a whole page about as much as for 64 words of jumping back
        ADDS CLK
        JC  CLRLN
        STC CLK,#0              ; (the BR will find that it is time for TICK)
CLRLN:  NEXT0
        ENDIF
        LOOSE
CLRB1:  LDA IRL                 ; all the others of this place
        ONEOF COMB1,INCB1
CLRB2:  STC R_OP,#>CLRB,#<CLRB
        JMP DPHB
        LOOSE
COMB1:  STC R_OP,#>COMB,#<COMB
        JMP DPHB
        LOOSE
INCB1:  JN  DECB1
        STC R_OP,#>INCB,#<INCB
        JMP DPHB
        LOOSE
DECB1:  STC R_OP,#>DECB,#<DECB
        JMP DPHB
        PLACE $8B
        ONEOF ADCB1,SBCB1
        STC R_OP,#>NEGB,#<NEGB
        JMP DPHB
        LOOSE
ADCB1:  STC R_OP,#>ADCB,#<ADCB
        JMP DPHB
        LOOSE
SBCB1:  JN  TSTB1
        STC R_OP,#>SBCB,#<SBCB
        JMP DPHB
        LOOSE
TSTB1:  STC R_OP,#>TSTB,#<TSTB
        JMP DPHB
        PLACE $8C
        ONEOF ROLB1,ASRB1
        STC R_OP,#>RORB,#<RORB
        JMP DPHB
        LOOSE
ROLB1:  STC R_OP,#>ROLB,#<ROLB
        JMP DPHB
        LOOSE
ASRB1:  JN  ASLB1
        STC R_OP,#>ASRB,#<ASRB
        JMP DPHB
        LOOSE
ASLB1:  STC R_OP,#>ASLB,#<ASLB
        JMP DPHB

        LOOSE
CLRW:   OPND
        STI #0
        STI #0
CLRW2:  STC RESL,#0
        STC RESH,#0
        STC CF,#0
        STC VF,#V_OFF
        NEXT
        LOOSE
CLRB:   OPND
        STI #0
        STC RESL,#0
        STC RESH,#0
        STC CF,#0
        STC VF,#V_OFF
        NEXT

        LOOSE
COMW:   LDA #$FF
        OPND
        XORS M+
        STA RESL
        LDA #$FF
        OPNDH
        XORS M+
        STA RESH
        STC CF,#$FF
        STC VF,#V_OFF
        NEXT
        LOOSE
COMB:   LDA #$FF
        OPND
        XORS M+
        STA RESL
        STA RESH
        STC CF,#$FF
        STC VF,#V_OFF
        NEXT

        LOOSE
INCW:   OPND
        INC M+
        STA RESL
        STC VF,#V_INC           ; (A stays)
        JZ  INCWC
        OPNDH
        LDA M+
        STA RESH
        NEXT
        LOOSE
INCWC:  OPNDH
        INC M+
        STA RESH
        NEXT
        LOOSE
INCB:   OPND
        INC M+
        STA RESL
        STA RESH
        STC VF,#V_INCB
        NEXT

        LOOSE
DECW:   LDA #$FF
        OPND
        ADDS M+
        STA RESL
        STC VF,#V_DEC
        JNC DECWC               ; (no carry: it borrowed)
        OPNDH
        LDA M+
        STA RESH
        NEXT
        LOOSE
DECWC:  LDA #$FF
        OPNDH
        ADDS M+
        STA RESH
        NEXT
        LOOSE
DECB:   LDA #$FF
        OPND
        ADDS M+
        STA RESL
        STA RESH
        STC VF,#V_DECB
        NEXT

        LOOSE
NEGW:   LDA #0
        OPND
        SUBS M+                 ; 0 - it
        STA RESL
        LDA #0
        OPNDH
        SBBS M+
        STA RESH
        SBB A                   ; C: it was not 0
        STA CF
        STC VF,#V_INC           ; (V if it is $8000, as after INC)
        NEXT
        LOOSE
NEGB:   LDA #0
        OPND
        SUBS M+
        STA RESL
        STA RESH
        SBB A
        STA CF
        STC VF,#V_INCB
        NEXT

; ---- ADC and SBC: with C off nothing is added, and V and C are off. With C on it is INC or DEC, but for C
        LOOSE
ADCW:   LDA CF
        JZ  TSTW
        OPND
        INC M+
        STA RESL
        STC VF,#V_INC
        JZ  ADCWC
        OPNDH
        LDA M+
        STA RESH
        STC CF,#0
        NEXT
        LOOSE
ADCWC:  OPNDH
        INC M+
        STA RESH
        JNZ ADCW0
        NEXT                    ; it came round to 0: C stays on
        LOOSE
ADCW0:  STC CF,#0
        NEXT
        LOOSE
ADCB:   LDA CF
        JZ  TSTB
        OPND
        INC M+
        STA RESL
        STA RESH
        STC VF,#V_INCB
        JNZ ADCW0
        NEXT

        LOOSE
SBCW:   LDA CF
        JZ  TSTW
        LDA #$FF
        OPND
        ADDS M+
        STA RESL
        STC VF,#V_DEC
        JNC SBCWC
        OPNDH
        LDA M+
        STA RESH
        STC CF,#0
        NEXT
        LOOSE
SBCWC:  LDA #$FF
        OPNDH
        ADDS M+
        STA RESH
        JC  ADCW0
        NEXT                    ; it was 0: C stays on
        LOOSE
SBCB:   LDA CF
        JZ  TSTB
        LDA #$FF
        OPND
        ADDS M+
        STA RESL
        STA RESH
        STC VF,#V_DECB
        JC  ADCW0
        NEXT

; ---- The shifts
        LOOSE
RORW:   LDA CF
        SHR A                   ; the carry = C
RORW2:  OPNDH
        LDA M+
        SHR A                   ; the carry goes in at the top, and the lowest bit is the carry
        STA RESH
        OPNDH
        STA M+
        OPND
        LDA M+
        SHR A
        STA RESL
        OPND
        STA M+
        SBB A
        STA CF
        STC VF,#V_NC
        NEXT
        LOOSE
ASRW:   OPNDH
        LDA M+
        ADD A                   ; the carry = the sign
        JMP RORW2
        LOOSE
RORB:   LDA CF
        SHR A
RORB2:  OPND
        LDA M+
        SHR A
        STA RESL
        STA RESH
        OPND
        STA M+
        SBB A
        STA CF
        STC VF,#V_NC
        NEXT
        LOOSE
ASRB:   OPND
        LDA M+
        ADD A
        JMP RORB2
        LOOSE
ROLW:   LDA CF
        SHR A
ROLW2:  OPND
        LDA M+
        ADC A
        STA RESL
        OPND
        STA M+
        OPNDH
        LDA M+
        ADC A
        STA RESH
        OPNDH
        STA M+
        SBB A
        STA CF
        STC VF,#V_NC
        NEXT
        LOOSE
ASLW:   LDA #0
        ADD #0                  ; the carry = 0
        JMP ROLW2
        LOOSE
ROLB:   LDA CF
        SHR A
ROLB2:  OPND
        LDA M+
        ADC A
        STA RESL
        STA RESH
        OPND
        STA M+
        SBB A
        STA CF
        STC VF,#V_NC
        NEXT
        LOOSE
ASLB:   LDA #0
        ADD #0
        JMP ROLB2

        LOOSE
SWABW:  OPND
        LDA M+
        STA EL
        OPNDH
        LDA M+
        STA RESL                ; N and Z are the new low byte's
        STA RESH
        OPND
        STA M+
        LDA EL
        OPNDH
        STA M+
        STC CF,#0
        STC VF,#V_OFF
        NEXT

        LOOSE
SXTW:   CALL ISN                ; A = $FF if N is on, or 0
        STA RESL
        STA RESH
        OPND
        STA M+
        OPNDH
        STA M+
        STC VF,#V_OFF
        NEXT

; ============================================================
;  THE FLAGS, when somebody asks
; ============================================================

; ---- A = $FF if N is on, or 0
        LOOSE
ISN:    LDA RESH
        JN  ISN1
        LDA VF
        ADD A
        XOR #$FE                ; V_N and V_NV are the two that give this
        JZ  ISN1
        LDA #0
        RET ISN
        LOOSE
ISN1:   LDA #$FF
        RET ISN

; ---- VSET: the note for V is worked out. VF is then V_OFF, V_ON, V_N or V_NV, and A is VF
        LOOSE
VSET:   LDA VF
        JZ  VSET9
        JN  VSET9
        SUB #1
        JZ  VCMP1
        SUB #1
        JZ  VCMPB1
        SUB #1
        JZ  VDEC1
        SUB #1
        JZ  VINC1
        SUB #1
        JZ  VADD1
        SUB #1
        JZ  VSUB1
        SUB #1
        JZ  VNC1
        SUB #1
        JZ  VINCB1
        SUB #1
        JZ  VDECB1
        LDA VF                  ; (V_NV)
VSET9:  RET VSET
        LOOSE
VCMP1:  LDA TL                  ; D = S - R,
        SUB RESL
        LDA TH
        SBB RESH
VSETX:  XOR TH                  ;   and V is the sign of D xor S xor R xor C
        XOR RESH
        XOR CF
VSETS:  AND #$80
VSETA:  STA VF
        RET VSET
        LOOSE
VCMPB1: LDA TL
        SUB RESL
        XOR TL
        XOR RESH
        XOR CF
        JMP VSETS
        LOOSE
VADD1:  LDA RESL                ; D = R - S
        SUB TL
        LDA RESH
        SBB TH
        JMP VSETX
        LOOSE
VSUB1:  LDA RESL                ; D = R + S
        ADD TL
        LDA RESH
        ADC TH
        JMP VSETX
        LOOSE
VNC1:   LDA RESH
        XOR CF
        JMP VSETS
        LOOSE
VINC1:  LDA RESL
        JNZ VSET0
VINCB1: LDA RESH
        XOR #$80
        JZ  VSET1
VSET0:  LDA #V_OFF
        JMP VSETA
        LOOSE
VSET1:  LDA #V_ON
        JMP VSETA
        LOOSE
VDEC1:  LDA RESL
        XOR #$FF
        JNZ VSET0
VDECB1: LDA RESH
        XOR #$7F
        JZ  VSET1
        JMP VSET0

; ---- GETPS: PSW = PS as a program sees it, from PSX and the flags
        LOOSE
GETPS:  LDA VF
        JNZ GETPS5
        LDA CF                  ; V is off for certain, as after most instructions
        AND #1
        OR  PSX
        STA PSW
        LDA RESL+
        OR  M+
        JZ  GETPS4
        LDA RESH
        JNN GETPS6
        LDA #8
        ORS PSW
GETPS6: RET GETPS
        LOOSE
GETPS4: LDA #4
        ORS PSW
        RET GETPS
        LOOSE
GETPS5: CALL VSET
        ADD #1
        JN  GETPS1              ; V is on
        LDA PSX
        JMP GETPS2
        LOOSE
GETPS1: LDA PSX
        OR  #2
GETPS2: STA PSW
        LDA CF
        AND #1
        ORS PSW
        LDA RESL
        OR  RESH
        JNZ GETPS3
        LDA #4                  ; Z
        ORS PSW
GETPS3: CALL ISN
        AND #8
        ORS PSW
        RET GETPS

; ---- SETPS: the other way. The answer is made up, so that it gives N and Z
        LOOSE
SETPS:  LDA PSW
        AND #$F0
        STA PSX
        LDA PSW
        SHR A
        SBB A                   ; C is the lowest bit
        STA CF
        LDA PSW
        AND #2
        JZ  SETPS1
        LDA #V_ON
SETPS1: STA VF
        LDA PSW
        AND #$0C
        JZ  SETPS2              ; neither N nor Z,
        XOR #4
        JZ  SETPS3              ;   Z alone,
        XOR #$0C
        JZ  SETPS4              ;   N alone,
        STC RESL,#0             ;   or both
        STC RESH,#0
        LDA VF
        XOR #$FF                ; V_OFF is V_N now, and V_ON is V_NV
        STA VF
        RET SETPS
        LOOSE
SETPS2: STC RESL,#1
        STC RESH,#0
        RET SETPS
        LOOSE
SETPS3: STC RESL,#0
        STC RESH,#0
        RET SETPS
        LOOSE
SETPS4: STC RESL,#0
        STC RESH,#$80
        RET SETPS

; ============================================================
;  BRANCHES. A is the offset, in words
; ============================================================

; ---- A branch that is taken: PC + twice the offset, and the next instruction
        MACRO TAKE
        ADD A                   ; twice the offset. Its sign is in the carry now
        JC  BACK
        ADDS PCL                ; forward
        JC  FWDC
        NEXT
        ENDM

        PLACE $01               ; BR. (BACK is below, but the commonest jump of all has it in place)
        STA IRL
        ADD A
        JNC BRF
        ADC #1
        ADDS PCL
        JNC BACKC
        LDA IRL
        ADDS CLK
        JNC TICKB
        LDA PCL+
        LMPA
        DISP
        LOOSE $01
BRF:    ADDS PCL
        JC  FWDC
        NEXT

        LOOSE $3A
BACK:   ADC #1                  ; backwards: + 2 as well (the carry is on), for the next instruction is after this one
        ADDS PCL
        JNC BACKC               ;   (no carry: the page goes down by one)
        LDA IRL                 ; time goes by: as many words as it goes back. (TIME says why)
        ADDS CLK
        JNC TICKB
        LDA PCL+                ; and PC is at the instruction itself, as after a jump
        LMPA
        DISP
        LOOSE $01
BACKC:  LDA IRL
        XOR #$FF
        JZ  BACK1               ; (back by one word is to this same instruction: PC + 0, and no page goes down)
        LDA #$FF
        ADDS PCH
        XOR #$FF
        JZ  PCBAD               ; below 0
BACK1:  LDA IRL
        ADDS CLK
        JNC TICKB
        NEXT0
        LOOSE $01
TICKB:  CALL TICKS
        JMP RESUME

        LOOSE
FWDC:   INC PCH
        XOR #$E0
        JZ  TRAP4
        NEXT

        LOOSE
NEXTC:  INC PCH                 ; PC's low byte came round: the next page
        XOR #$E0
        JZ  PCBAD
        NEXT0

        LOOSE $3A
BTAKE:  LDA IRL
        TAKE
        LOOSE
NEXTJ:  NEXT

        PLACE $02               ; BNE: if the answer was not 0
        STA IRL
        LDA RESL
        JNZ BTAKE
        LDA RESH
        JNZ BTAKE
        NEXT
        PLACE $03               ; BEQ: if it was 0
        STA IRL
        LDA RESL
        JNZ BEQN
        LDA RESH
        JZ  BTAKE
BEQN:   NEXT
        PLACE $80               ; BPL: if N is off
        STA IRL
        CALL ISN
        JZ  BTAKE
        NEXT
        PLACE $81               ; BMI
        STA IRL
        CALL ISN
        JNZ BTAKE
        NEXT
        PLACE $04               ; BGE: if N and V are the same
        STA IRL
        LDA VF
        JNZ BGE1
        LDA RESH
        JNN BTAKE
        NEXT
        LOOSE
BGE1:   CALL VSET
        XOR RESH
        JNN BTAKE
        NEXT
        PLACE $05               ; BLT: if they are not
        STA IRL
        LDA VF
        JNZ BLT1
        LDA RESH
        JN  BTAKE
        NEXT
        LOOSE
BLT1:   CALL VSET
        XOR RESH
        JN  BTAKE
        NEXT
        PLACE $06               ; BGT: if they are the same, and Z is off
        STA IRL
        CALL VSET
        XOR RESH
        JN  NEXTJ
        LDA RESL
        JNZ BTAKE
        LDA RESH
        JNZ BTAKE
        NEXT
        PLACE $07               ; BLE: if they are not, or Z is on
        STA IRL
        CALL VSET
        XOR RESH
        JN  BTAKE
        LDA RESL
        JNZ NEXTJ
        LDA RESH
        JZ  BTAKE
        NEXT
        PLACE $82               ; BHI: if C and Z are off
        STA IRL
        LDA CF
        JNZ NEXTJ
        LDA RESL
        JNZ BTAKE
        LDA RESH
        JNZ BTAKE
        NEXT
        PLACE $83               ; BLOS: if C or Z is on
        STA IRL
        LDA CF
        JNZ BTAKE
        LDA RESL
        JNZ BLOSN
        LDA RESH
        JZ  BTAKE
BLOSN:  NEXT
        PLACE $84               ; BVC
        STA IRL
        CALL VSET
        ADD #1
        JNN BTAKE
        NEXT
        PLACE $85               ; BVS
        STA IRL
        CALL VSET
        ADD #1
        JN  BTAKE
        NEXT
        PLACE $86               ; BCC
        STA IRL
        LDA CF
        JZ  BTAKE
        NEXT
        PLACE $87               ; BCS
        STA IRL
        LDA CF
        JNZ BTAKE
        NEXT

; ============================================================
;  JUMPS
; ============================================================

; ---- PC has been set by a jump or a return. Is it an address where an instruction can be?
        LOOSE
GOPC:   LDA PCL
        SHR A
        JC  PCBAD
        LDA PCH
        ADD #$20
        JC  PCBAD
        NEXT0

        PLACE $08               ; JSR R,x: R0 to R3
        STC R_OP,#>JSRX,#<JSRX
        STA IRL
        SRCREG TSRC0
        JMP DPHJ
        PLACE $09               ;   and R4 to PC
        STA IRL
        XOR #$F7
        JZ  JSRR                ; JSR PC,a: the commonest is asked for first
        XOR #$28
        JZ  JSRA                ; JSR PC,@#a
        XOR #$A8
        JZ  JSR5                ; JSR R5,a. ($DF xor $77)
        LDA IRL
        ADD A
        JNC JSRH
        JNN JSRH                ; (SP)
        LDA IRL
        AND #$38
        XOR #$08
        JZ  JSRI                ; JSR PC,(R)
JSRG:   STC R_OP,#>JSRPC,#<JSRPC
        JMP DPHJ
        LOOSE
JSRA:   ABSA JSRX2
        LOOSE
JSRR:   PC6 JSRX2
        LOOSE
JSRI:   DSTREG
        JN  JSRG                ; (PC)
        EA1 DRP,JSRX2
        LOOSE
JSR5:   STC SRP,#R5L            ; JSR R5,a: how a C compiler's functions begin
        PC6 JSRX3
        LOOSE
JSRX3:  STA XH
        JMP JSRX
        LOOSE $09
JSRH:   STC R_OP,#>JSRX,#<JSRX
        SRCREG TSRC1
        JMP DPHJ

; ---- JSR PC,x: PC is pushed, and PC = XL and XH
        PLACE $108,$00
JSRX2:  STA XH
JSRPC:  LDA #$FE
        ADDS SPL                ; SP - 2,
        JNC JSRPCB
        LDA M+
JSRPC1: LML SPL,#>SCR           ;   planted
        STA M+
        LDA #2
        ADD PCL                 ; where to come back to: the word after the last one taken
        JC  JSRPCC
        LML SPL,#>SCR
        LMH M+
        STA M+
        LDA PCH
JSRPC2: LML SPL,#>SCR
        LMH M+
        INM
        STA M+
JSRGO:  LDA #256-T_CALL         ; a call counts as so many words
        ADDS CLK
        JNC JSRTCK
JMPX:   LDA XH                  ; JMP comes here too: PC = XL and XH
        STA PCH
        ADD #$20                ; is it an address where an instruction can be?
        JC  JMPBAD
        LDA XL
        STA PCL
        SHR A
        JC  PCBAD
        NEXT0
        LOOSE $3B
JSRPCB: LDA #$FF
        ADDS SPH
        JMP JSRPC1
        LOOSE $3B
JSRPCC: LML SPL,#>SCR           ; (it is at a page's end: the low byte is 0)
        LMH M+
        STI #0
        LDA PCH
        ADD #1
        JMP JSRPC2
        LOOSE $3B
JMPBAD: LDA XL
        STA PCL
        JMP PCBAD
        LOOSE $3B
JSRTCK: LDA XL
        STA PCL
        LDA XH
        STA PCH
        JMP TICKB

; ---- JSR R,x: R is pushed, R = PC, and PC = XL and XH
        LOOSE
JSRX:   LDA #$FE
        ADDS SPL
        JC  JSRX1
        LDA #$FF
        ADDS SPH
JSRX1:  LDA SPH
        LML SPL,#>SCR
        STA M+                  ;   planted,
        LML SRP
        LDA M+
        LML SPL,#>SCR
        LMH M+
        STA M+                  ;   and the register is pushed
        LML SRP
        INM
        LDA M+
        LML SPL,#>SCR
        LMH M+
        INM
        STA M+
        LDA PCH                 ; the register = where to come back to
        LML SRP
        INM
        STA M+
        LDA #2
        ADD PCL
        STA (SRP)
        JNC JSRGO
        LML SRP                 ; (at a page's end: the high byte + 1)
        INM
        INC M+
        JMP JSRGO

; ---- RTS PC, the commonest: PC = the word that SP points at, and SP + 2
        LOOSE $3B
RTSPC:  LDA SPH
        ADD #$20
        JC  RTSPCX              ; no memory there: the plain way finds out what it is
        LDA SPL+
        LMP
        SHR A
        JC  TRAP4
        LDA M+
        STA PCL
        LDA SPL+
        LMP
        INM
        LDA M+
        STA PCH
        LDA #2
        ADDS SPL
        JC  RTSPCC
RTSPC1: LDA PCH
        ADD #$20
        JC  PCBAD
        LDA PCL+
        LMP
        SHR A
        JC  PCBAD
        LDA M+
        DISP
        LOOSE $3B
RTSPCC: INC SPH
        JMP RTSPC1
        LOOSE
RTSPCX: CALL POPX
        JMP JMPX

; ---- RTS R: PC = R, and R is popped
        LOOSE
RTS:    DSTREG
        LML DRP
        LDA M+
        STA PCL
        LML DRP
        INM
        LDA M+
        STA PCH
        CALL POPX
        LDA XL
        STA (DRP)
        LDA XH
        LML DRP
        INM
        STA M+
        JMP GOPC

; ---- POPX: XL and XH = the word that SP points at, and SP + 2
        LOOSE
POPX:   LDA SPL+
        LMPA
        STA XL
        LDA SPL+
        LMP
        INM
        LDA M+
        STA XH
        LDA #2
        ADDS SPL
        JNC POPX1
        INC SPH
POPX1:  RET POPX

; ---- MARK n: SP = PC + 2n, PC = R5, and R5 is popped. A is the low byte twice
        LOOSE
MARK:   ADD #2
        ADD PCL                 ; (2n + 2 is below $100)
        STA SPL
        LDA PCH
        ADC #0
        STA SPH
        LDA R5L
        STA PCL
        LDA R5H
        STA PCH
        CALL POPX
        LDA XL
        STA R5L
        LDA XH
        STA R5H
        JMP GOPC

; ---- SOB R,n: R - 1, and if it is not 0, back by n words
        PLACE $7E
        STA IRL
        SRCREG TSRC0
        JMP SOB
        PLACE $7F
        STA IRL
        SRCREG TSRC1
        JN  SOBPC
        JMP SOB
        LOOSE
SOB:    LML SRP
        LDA #$FF
        ADDS M+
        JNC SOBC                ; (no carry: it borrowed. Then it is $FF, and not 0)
        JNZ SOBT
        LDA M+                  ; the low byte is 0 now. MAR is on the high one
        JNZ SOBT
        NEXT
        LOOSE
SOBC:   LDA #$FF
        ADDS M+
SOBT:   LDA IRL
        AND #$3F
        JZ  NEXTJ               ; (back by 0 words is to the next instruction)
        XOR #$FF
        ADD #1
        STA IRL                 ; -n, and that is a branch's offset
        ADD A
        JMP BACK
        LOOSE
SOBPC:  LDA IRL                 ; SOB PC,n: PC - 1 is odd, so this always traps. No program does it
        AND #$3F
        ADD A
        STA EL
        LDA PCL                 ; (PC + 2 - 1 - 2n)
        ADD #1
        SUB EL
        STA PCL
        JNC PCBAD
        LDA #$FF
        ADDS PCH
        JMP PCBAD

; ============================================================
;  $00: the instructions with no operand, JMP, RTS, the flags', and SWAB. A reset comes here too, for the ROM starts at its first byte
; ============================================================
        PLACE $00
        STA IRL
        LDA LCR
        JZ  COLD                ; (LCR is 0 only after a reset)
        LDA IRL
        XOR #$87
        JZ  RTSPC               ; RTS PC
        XOR #$F0
        JZ  JMPA                ; JMP a
        LDA IRL
        SUB #8
        JC  MISC                ; below 8: HALT to RTT
        LDA IRL
        SUB #$40
        JC  TRAP10
        SUB #$40
        JC  JMP1                ; $40 to $7F: JMP
        SUB #$08
        JC  RTS                 ; $80: RTS
        SUB #$18
        JC  TRAP10
        SUB #$20
        JC  FLAGS               ; $A0: the flags'
        STC R_OP,#>SWABW,#<SWABW
        JMP DPHW
        LOOSE
JMP1:   LDA IRL
        SUB #$48
        JC  JMP2
        SUB #$07
        JC  JMPI                ; JMP (R)
JMP2:   STC R_OP,#>JMPX,#<JMPX
        JMP DPHJ
        LOOSE
JMPI:   DSTREG
        EA1 DRP,JMPA1
        LOOSE
JMPA:   PC6 JMPA1
        LOOSE
JMPA1:  STA XH
        JMP JMPX

; ---- CLC to SCC: bits 0 to 3 say which flags, and bit 4 whether they go on or off
        LOOSE
FLAGS:  CALL GETPS
        LDA IRL
        AND #$10
        JZ  FLAGS1
        LDA IRL
        AND #$0F
        ORS PSW
        JMP FLAGS2
        LOOSE
FLAGS1: LDA IRL
        AND #$0F
        XOR #$FF
        AND PSW
        STA PSW
FLAGS2: CALL SETPS
        NEXT

        LOOSE
MISC:   LDA IRL
        JZ  HALT
        SUB #1
        JZ  WAIT
        SUB #1
        JZ  RTI
        SUB #1
        JZ  BPT
        SUB #1
        JZ  IOT
        SUB #1
        JZ  RESET
        SUB #1
        JNZ TRAP10              ; (RTT, 6, is RTI: they differ only for T, which makes no trap here)
RTI:    CALL POPX
        LDA XL
        STA PCL
        LDA XH
        STA PCH
        CALL POPX
        LDA XL
        STA PSW
        CALL SETPS
        JMP RESUME

; ---- PC and PS are new. If somebody asks for an interrupt, PS may let it in now
        LOOSE
RESUME: LDA IREQ
        JZ  GOPC
        LDA PCL                 ; (first see that PC is good)
        SHR A
        JC  PCBAD
        LDA PCH
        ADD #$20
        JC  PCBAD
        CALL PCBACK
        JMP INTCHK

; ---- PC - 2: from "the instruction to do next" to "the word last taken"
        LOOSE
PCBACK: LDA #$FE
        ADDS PCL
        JC  PCBACK1
        LDA #$FF
        ADDS PCH
PCBACK1:
        RET PCBACK

; ---- HALT: say where, and wait for a key. Then it all begins again, as with the reset button
        LOOSE
HALT:   LML #0,#>SDBUF
        TEXT "\r\nHALT \0"
        CALL SAY
        TRUEPC
        LDA PTL                 ; the address in octal: 1 bit, and five times 3
        ADD A
        STA PTL
        LDA PTH
        ADC A
        STA PTH
        LDA #0
        ADC #'0'
        CALL SAYC
        STC CNT,#5
HALT1:  STC EL,#0
        STC OUTB,#3
HALT2:  LDA PTL
        ADD A
        STA PTL
        LDA PTH
        ADC A
        STA PTH
        LDA EL
        ADC A
        STA EL
        DEC OUTB
        JNZ HALT2
        LDA EL
        ADD #'0'
        CALL SAYC
        DEC CNT
        JNZ HALT1
AGAIN:  CALL KEY
        JMP COLD

; ---- WAIT: until an interrupt comes. Here time goes by in the ROM's own loop, T_WAIT of 65,536 parts of a tick each time round
        LOOSE
WAIT:   LDA #T_WAIT
        ADDS CLKFL
        JNC WAIT1
        LDA #0
        ADC #0
        ADDS CLKFH
        JNC WAIT1
        INC TKQ
        INC STTICK
        CALL CLKRUN
WAIT1:  CALL POLL
        LDA IREQ
        JZ  WAIT
        CALL WHO
        JZ  WAIT                ; (somebody asks, but PS does not let it in)
        JMP INTGO

        LOOSE
RESET:  CALL DEVRST
        NEXT

; ============================================================
;  TRAPS
; ============================================================
        PLACE $88               ; EMT: $18, octal 30
        LDA #$18
        JMP TRAP
        PLACE $89               ; TRAP: $1C, octal 34
        LDA #$1C
        JMP TRAP
        LOOSE
BPT:    LDA #$0C
        JMP TRAP
        LOOSE
IOT:    LDA #$10
        JMP TRAP
        LOOSE
TRAP10: LDA #8                  ; a code with no instruction: octal 10
        JMP TRAP
        LOOSE
PCBAD:  LDA #$FE                ; PC is itself what is wrong: TRAP pushes PC + 2
        ADDS PCL
        JC  TRAP4
        LDA #$FF
        ADDS PCH
        JMP TRAP4
        LOOSE
TRAP4:  LDA #4                  ; an odd address, or one that is not there
        JMP TRAP

; ---- A jump inside a page is a step shorter, even one that is not taken. So the busy pages have these: a jump to TRAP4 or the
;      others goes to the one in its own page
        TWINS TRAP4,TRAP4A,TRAP4B,TRAP4C,TRAP4D,TRAP4E,TRAP4F
        TWINS PCBAD,PCBADA
        TWINS DIOW,DIOW0
        TWINS CLRB1,CLRB1A
        TWINS CLRB2,CLRB2A
        TWINS BTAKE,BTAKE3
        TWINS NEXTC,NEXTCA
        TWINS SIOW,SIOW0
        TWINS SIOB,SIOB0
        TWINS BACKC,BACKC1
        TWINS TICKB,TICKB1,TICKB2
        LOOSE $0A
CLRB1A: JMP CLRB1=
        LOOSE $0A
CLRB2A: JMP CLRB2=
        LOOSE $03
BTAKE3: JMP BTAKE=
        LOOSE $10
NEXTCA: JMP NEXTC=
        LOOSE $38
TRAP4A: JMP TRAP4=
        LOOSE $34
TRAP4F: JMP TRAP4=
        LOOSE $34
SIOW0:  JMP SIOW=
        LOOSE $34
SIOB0:  JMP SIOB=
        LOOSE $39
TRAP4B: JMP TRAP4=
        LOOSE $3A
TRAP4C: JMP TRAP4=
        LOOSE $05
TRAP4D: JMP TRAP4=
        LOOSE $3A
DIOW0:  JMP DIOW=
        LOOSE $3B
TRAP4E: JMP TRAP4=
        LOOSE $3B
PCBADA: JMP PCBAD=
        LOOSE $3A
BACKC1: JMP BACKC=
        LOOSE $3A
TICKB1: JMP TICKB=
        LOOSE $3B
TICKB2: JMP TICKB=

; ---- TRAP: through the vector in A. PS and PC are pushed, and the new ones are the two words at the vector
        LOOSE
TRAP:   STA TVEC
        CALL GETPS
        TRUEPC
        LML TVEC,#0             ; the vectors are in page 0. They are read before anything is pushed
        LDA M+
        STA TL
        LML TVEC,#0
        INM
        LDA M+
        STA TH
        LML TVEC,#0
        INM
        INM
        LDA M+
        STA EL
        LDA #$FC
        ADDS SPL                ; SP - 4: PC at SP, and PS at SP + 2
        JC  TRAP1
        LDA #$FF
        ADDS SPH
TRAP1:  LDA SPH
        LML SPL,#>SCR
        STA M+
        ADD #$20
        JC  HALT                ; no memory where SP is: a trap within a trap. Nothing can go on from there
        LDA PTL
        LML SPL,#>SCR
        LMH M+
        STA M+
        LDA PTH
        LML SPL,#>SCR
        LMH M+
        INM
        STA M+
        LDA #2                  ; PS, which may lie in the next page
        ADD SPL
        STA XL
        LDA SPH
        ADC #0
        LML XL,#>SCR
        STA M+
        LDA PSW
        OPND
        STA M+
        LDA #0
        STA M+
        LDA TL
        STA PCL
        LDA TH
        STA PCH
        LDA EL
        STA PSW
        CALL SETPS
        JMP RESUME

; ============================================================
;  MADE-UP INSTRUCTIONS. Sometimes something has to be done when an instruction is over, whichever it is. To look for that at
;  every instruction would cost every one of them. So instead PC is put aside and set to an instruction of the ROM's
;  own, in its own RAM: NEXT goes there, as it goes to any other. Its high byte is $F0, which no PDP-11 instruction has
; ============================================================
        PLACE $F0
        STA IRL
        LDA PCH
        XOR #>SYSP
        JNZ TRAP10              ; (it was the program's own)
        LDA IRL
        SUB #1
        JZ  FIXPC
        JMP IODONE

; ---- PTSET: PC is to be used as a plain register: PT has it, and when the instruction is over PC = PT
        LOOSE
PTSET:  LDA PCH
        XOR #>SYSP
        JZ  PTSET1              ; (MUL PC,PC has it twice)
        TRUEPC
        STC PCL,#$00,#>SYSP     ; the made-up instruction 1 is at SYSP + 2
PTSET1: RET PTSET
        LOOSE
FIXPC:  LDA PTL
        STA PCL
        LDA PTH
        STA PCH
        JMP GOPC

; ============================================================
;  THE TOP 8K. Here a PDP-11 has its devices' registers. In THIS machine's RAM the page $FF is free, and it holds each register
;  AS THE PDP-11 WOULD READ IT. So an instruction reads and writes that page as any other, and only this is added:
;     before it reads, the register is brought up to date (DEVRD);
;     after it has written, IODONE looks at what was written, does what the device would do, and puts the bits right
;     that a program cannot change. An instruction that writes is followed by a made-up one, which goes there.
;  The registers are the disk's ($FF00, octal 177400), the clock's ($FF66, 177546), the console's ($FF70, 177560), the switches
;  ($FF78, 177570) and PS ($FFFE, 177776). Any other address up here is not there, and traps through 4
; ============================================================

; ---- A source. Its address is in XL and XH
        LOOSE
SIOW:   LDA XL
        XOR #$FE
        JNZ SIOW1
        LDA XH
        XOR #>IO
        JNZ SIOW1
        CALL GETPS              ; PS: the program keeps it, to put it back later
        LDA PSW
        STA TL
        STC TH,#0
        JMP DPHW
        LOOSE
SIOW1:  LDA XL
        SHR A
        JC  TRAP4
        LDA XH
        CALL DEVRD
        JMP SFW2
        LOOSE
SIOB:   LDA XH
        CALL DEVRD
        JMP SFB2

; ---- A destination. The address is in XL, and planted
        LOOSE
DIOW:   XOR #$1F                ; (A is the high byte + $20: so this is 0 for the page $FF)
        JNZ DIOW1
        LDA XL
        XOR #$FE
        JNZ DIOW1
; ---- PS IS THE DESTINATION: how Unix keeps interrupts out for a while, and lets them in again. Three operations do
;      that, and they are done here, without the page $FF. (With BIS and BIC a number whose lowest four bits are 0 leaves
;      the flags alone, for what is written is what they are)
        LDA R_OP
        XOR #>MOVW
        JNZ DIOW1
        LDA R_OP+1
        JZ  PSMOV               ; MOVW's place is $00 of that page,
        XOR #$20
        JZ  PSBIS               ;   BISW's $20,
        XOR #$60
        JZ  PSBIC               ;   and BICW's $40
DIOW1:  LDA XL
        SHR A
        JC  TRAP4
        JMP DIOB
        LOOSE
PSMOV:  LDA TL
        STA PSW
        CALL SETPS
        JMP INTCHK
        LOOSE
PSBIS:  LDA TL
        AND #$0F
        JNZ DIOW1
        LDA TL
        ORS PSX
        LDA IREQ
        JNZ INTCHK
        NEXT
        LOOSE
PSBIC:  LDA TL
        AND #$0F
        JNZ DIOW1
        LDA TL
        XOR #$FF
        AND PSX
        STA PSX
        LDA IREQ
        JNZ INTCHK
        NEXT
        LOOSE
DIOB:   LML XL,#>SCR
        LDA M+
        CALL DEVRD
        LDA R_OP                ; does it only read? Those operations start in one page, and no others do
        XOR #>CMPW
        JZ  DIO1
        LDA XL
        STA IOA                 ; it writes. What was there before is kept,
        AND #$FE
        STA EL
        LML EL,#>IO
        LDA M+
        STA IOOL
        LML EL,#>IO
        INM
        LDA M+
        STA IOOH
        LDA PCL                 ;   PC is put aside,
        STA IOPCL
        LDA PCH
        STA IOPCH
        STC PCL,#$02,#>SYSP     ;   and the made-up instruction 2 comes next. It is at SYSP + 4
DIO1:   RET OP

; ---- DEVRD: is there a register at A and XL? Bring it up to date
        LOOSE
DEVRD:  XOR #>IO
        JNZ TRAP4
        LDA XL
        SUB #$10
        JC  DEVRD9              ; the disk's
        LDA XL
        AND #$FE
        XOR #$FE
        JZ  DEVPS               ; PS
        XOR #$98                ; ($FE xor $66)
        JZ  DEVRD9              ; the clock's
        LDA XL
        SUB #$70
        JC  TRAP4
        SUB #$0A
        JNC TRAP4
        LDA XL
        AND #$FE
        XOR #$72
        JZ  DEVKEY
        CALL POLL               ; the console's
DEVRD9: RET DEVRD
        LOOSE
DEVPS:  CALL GETPS
        LML #$FE,#>IO
        STA M+
        STI #0
        RET DEVRD
        LOOSE
DEVKEY: LML #$70,#>IO           ; the key is read: "there is a key" goes off
        LDA M+
        AND #$7F
        LML #$70,#>IO
        STA M+
        LDA #$FF-I_TTI
        AND IREQ
        STA IREQ
        RET DEVRD

; ---- IODONE: an instruction has written to a register
        LOOSE
IODONE: LDA IOPCL
        STA PCL
        LDA IOPCH
        STA PCH
        LDA IOA
        AND #$FE
        STA XL
        SUB #$10
        JC  IORK
        LDA XL
        XOR #$FE
        JZ  IOPS
        XOR #$98
        JZ  IOCLK
        XOR #$16                ; ($66 xor $70)
        JZ  IOTKS
        XOR #$04                ; ($74)
        JZ  IOTPS
        XOR #$02                ; ($76)
        JZ  IOTPB

; ---- A register that a program cannot change: what was there goes back
IOBACK: LDA IOOL
        LML XL,#>IO
        STA M+
        LDA IOOH
        LML XL,#>IO
        INM
        STA M+
        JMP INTCHK

        LOOSE
IOPS:   LML #$FE,#>IO           ; PS: its low byte
        LDA M+
        STA PSW
        CALL SETPS
        JMP INTCHK

; ---- Keys and screen: a program can only change "ask for an interrupt", bit 6. If that goes on while "done", bit 7, is on,
;      the interrupt is asked for at once
        LOOSE
IOTKS:  STC EL,#I_TTI
        JMP IOTT
        LOOSE
IOTPS:  STC EL,#I_TTO
IOTT:   LML XL,#>IO
        LDA M+
        AND #$40
        JZ  IOTT1               ; it is off now: nobody asks
        STA IOA
        LDA IOOL
        AND #$C0
        XOR #$80                ; done, and it was off
        JNZ IOTT2
        LDA EL
        ORS IREQ
        JMP IOTT2
        LOOSE
IOTT1:  STA IOA
        LDA EL
        XOR #$FF
        AND IREQ
        STA IREQ
IOTT2:  LDA IOOL
        AND #$80
        OR  IOA
        LML XL,#>IO
        STA M+
        STI #0
        JMP INTCHK

; ---- A character for the screen. Seven bits, for MINI-UNIX sends a parity bit with them
        LOOSE
IOTPB:  LDA IOA
        SHR A
        JC  INTCHK              ; (only the high byte was written)
        LDA LSR
        AND #$20
        JZ  IOTPB1
        STC TXN,#0              ; the UART is empty: it can take 16
IOTPB1: LML #$76,#>IO
        LDA M+
        AND #$7F
        STA RBR
        LDA STQR                ; does what the page types wait for a character?
        JZ  IOTPB3
        CALL STSEEN
IOTPB3: INC TXN
        SUB #16
        JNC IOTPB2
        LDA IREQ                ; there is room for the next: done, as it was
        OR  #I_TTO
        STA EL
        LML #$74,#>IO
        LDA M+
        AND #$40
        JZ  INTCHK
        LDA EL
        STA IREQ
        JMP INTCHK
        LOOSE
STSEEN: LML STQR                ; if it waits for this one, go on behind it
        LDA M+
        XOR #$80
        STA STW
        LML #$76,#>IO
        LDA M+
        AND #$7F
        XOR STW
        JNZ STSEEN1
        INC STQR
        STC STTICK,#0
STSEEN1:
        RET STSEEN
        LOOSE
IOTPB2: LML #$74,#>IO           ; it is full: not done, until POLL sees it empty
        LDA M+
        AND #$40
        LML #$74,#>IO
        STA M+
        LDA #$FF-I_TTO
        AND IREQ
        STA IREQ
        JMP INTCHK

; ---- The clock: bit 6 is "ask", and bit 7, "a tick was", can only be put out
        LOOSE
IOCLK:  LML #$66,#>IO
        LDA M+
        AND #$C0
        STA EL
        LDA IOOL
        OR  #$40
        AND EL
        LML #$66,#>IO
        STA M+
        STI #0
        XOR #$C0
        JZ  INTCHK
        LDA #$FF-I_CLK          ; not both are on: nobody asks
        AND IREQ
        STA IREQ
        JMP INTCHK

; ---- POLL: the UART. A key goes into the console's register, if the last one has been read; and once the UART is empty the
;      console can take the next character. It changes only A, EL and MAR
        LOOSE
POLL:   LML #$70,#>IO
        LDA M+
        JN  POLL2               ; the last key is still there
        LDA STQR                ; a number on the page at the start types, half a second after the computer has asked:
        JZ  POLL5               ;   at "login:" Unix first drops what has come up to then
        LDA STTICK
        SUB #30
        JC  POLL5
        STTYPED POLL4
POLL5:
        LDA LSR
        SHR A
        JNC POLL2               ; no key
        LDA RBR
        STFIRST                 ; (only the very first key after power-on or reset is looked at)
POLL4:  LML #$72,#>IO
        STA M+
        LML #$70,#>IO
        LDA M+
        OR  #$80
        LML #$70,#>IO
        STA M+
        AND #$40
        JZ  POLL2
        LDA #I_TTI
        ORS IREQ
POLL2:  LML #$74,#>IO
        LDA M+
        JN  POLL3               ; the console can take one already
        LDA LSR
        AND #$20
        JZ  POLL3
        STC TXN,#0
        LML #$74,#>IO
        LDA M+
        OR  #$80
        LML #$74,#>IO
        STA M+
        AND #$40
        JZ  POLL3
        LDA #I_TTO
        ORS IREQ
POLL3:  RET POLL

; ---- WHO: the vector of the first of those who ask that PS lets in, or 0. That one asks no more
        LOOSE
WHO:    LDA PSX
        AND #$E0
        STA EL                  ; the priority, in the top three bits
        LDA IREQ
        AND #I_CLK
        JZ  WHO1
        LDA EL
        SUB #$C0
        JNC WHO0                ; 6 or 7: nobody
        LDA #I_CLK
        XORS IREQ
        LDA #$40                ; octal 100
        RET WHO
        LOOSE
WHO1:   LDA IREQ
        AND #I_RK
        JZ  WHO2
        LDA EL
        SUB #$A0
        JNC WHO0
        LDA #I_RK
        XORS IREQ
        LDA #$90                ; octal 220
        RET WHO
        LOOSE
WHO2:   LDA EL
        JN  WHO0                ; 4 and up
        LDA IREQ
        AND #I_TTI
        JZ  WHO3
        LDA #I_TTI
        XORS IREQ
        LDA #$30                ; octal 60
        RET WHO
        LOOSE
WHO3:   LDA IREQ
        AND #I_TTO
        JZ  WHO0
        LDA #I_TTO
        XORS IREQ
        LDA #$34                ; octal 64
        RET WHO
        LOOSE
WHO0:   LDA #0
        RET WHO

; ---- INTCHK: between two instructions, PC being on the word last taken: an interrupt, or the next instruction
        LOOSE
INTCHK: LDA IREQ
        JZ  NEXTJ
        CALL WHO
        JZ  NEXTJ
INTGO:  JMP TRAP

; ============================================================
;  TIME. The machine has no clock to ask, so the ROM counts what it does. A program that runs for any time at all
;  has a loop, and a loop has a jump backwards: there the ROM takes as many words from CLK as the jump goes back, and at a call
;  T_CALL. When 256 are gone it comes here. T_TICK says how much of a sixtieth of a second that is, in parts of 65,536
; ============================================================
        LOOSE
TICKS:  LDA #<T_TICK
        ADDS CLKFL
        LDA #>T_TICK
        ADCS CLKFH
        JNC TICKS1
        INC TKQ
        INC STTICK
TICKS1: CALL CLKRUN
        CALL POLL
        RET TICKS

; ---- CLKRUN: tell the PDP-11's clock of one tick, if there is one, and if it has seen the last
        LOOSE
CLKRUN: LDA TKQ
        JZ  CLKR9
        LDA IREQ
        AND #I_CLK
        JNZ CLKR9
        LML #$66,#>IO
        LDA M+
        OR  #$80
        LML #$66,#>IO
        STA M+
        AND #$40
        JZ  CLKR1               ; nobody wants to know: they are all told of at once
        LDA #I_CLK
        ORS IREQ
        DEC TKQ
        RET CLKRUN
        LOOSE
CLKR1:  STC TKQ,#0
CLKR9:  RET CLKRUN

; ============================================================
;  THE DISK: an RK11 with four RK05 drives of 4,872 sectors. A sector of a drive is one of the card's, so sector s of drive d
;  is the card's $070000 + 8,192 d + s
; ============================================================
        LOOSE
IORK:   LDA XL
        XOR #$04
        JZ  RKCS
        XOR #$04
        JZ  IOBACK              ; RKDS,
        XOR #$02
        JZ  IOBACK              ;   RKER,
        LDA XL
        SUB #$0C
        JNC IOBACK              ;   and the two above RKDA cannot be written
        LDA XL
        XOR #$08
        JNZ INTCHK              ; RKWC and RKDA are as they were written,
        LML #$08,#>IO
        LDA M+                  ;   and RKBA is even
        AND #$FE
        LML #$08,#>IO
        STA M+
        JMP INTCHK

; ---- RKCS. A program can change bits 1 to 6 of the low byte and 0, 2 and 3 of the high one. Bit 0 says "go"
        LOOSE
RKCS:   LML #$04,#>IO
        LDA M+
        STA EL                  ; the low byte as it was written
        LML #$04,#>IO
        AND #$7E
        OR  #$80                ; (this disk is always done)
        STA M+
        LDA M+
        AND #$0D
        STA XH
        LDA IOOH
        AND #$E0
        OR  XH
        LML #$05,#>IO
        STA M+
        LDA EL
        AND #$40
        JZ  RKCS1               ; it asks for no interrupt,
        LDA IOOL
        AND #$40
        JNZ RKCS2
        LDA #I_RK               ;   or only now does: and it is done, so there is one
        ORS IREQ
        JMP RKCS2
        LOOSE
RKCS1:  LDA #$FF-I_RK
        AND IREQ
        STA IREQ
RKCS2:  LDA EL
        SHR A
        JNC INTCHK
        AND #7                  ; "go", and what to do

; ---- RKGO: do it, here and now. The card needs the fast registers, so the flags are put away
        STA RKF
        LDA #$FF-I_RK
        AND IREQ
        STA IREQ
        LDA RKF
        JZ  RKRST
        CALL GETPS
        CALL RKDO
        CALL SETPS
        LML #$04,#>IO
        LDA M+
        AND #$40
        JZ  RKGO1
        LDA #I_RK
        ORS IREQ
        LDA DAH                 ; an interrupt leaves in RKDS which drive it was
        AND #$E0
        OR  #$09
        LML #$01,#>IO
        STA M+
RKGO1:  CALL CLKRUN
        CALL POLL
        JMP INTCHK
        LOOSE
RKRST:  CALL RKZERO             ; 0: a reset of the disk alone
        JMP INTCHK

; ---- RKZERO: the disk's registers after a reset
        LOOSE
RKZERO: LML #$00,#>IO
        STI #$C0                ; RKDS: an RK05, ready
        STI #$09
        STI #0                  ; RKER
        STI #0
        STI #$80                ; RKCS: done
        STI #0
        INM                     ; RKWC stays
        INM
        STI #0                  ; RKBA
        STI #0
        STI #0                  ; RKDA
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        RET RKZERO

; ---- RKDO: RKF from the disk's registers
        LOOSE
RKDO:   LML #$02,#>IO           ; the last errors
        LDA M+
        AND #$FC                ; (the lowest two go off by themselves)
        STA RKE
        LML #$03,#>IO
        LDA M+
        STA RKEH
        LML #$06,#>IO
        LDA M+
        STA WCL
        LML #$07,#>IO
        LDA M+
        STA WCH
        LML #$08,#>IO
        LDA M+
        STA BAL
        LML #$09,#>IO
        LDA M+
        STA BAH
        LML #$0A,#>IO
        LDA M+
        STA DAL
        LML #$0B,#>IO
        LDA M+
        STA DAH
        LML #$05,#>IO           ; "the seek is done" goes off
        LDA M+
        AND #$DF
        LML #$05,#>IO
        STA M+
        AND #$0C                ; bits 10 and 11, "format" and "do not count memory on", are not made here:
        JNZ RKPGE               ;   that is a programming error
        LDA RKF
        XOR #6
        JZ  RKSEEK              ; 6 takes the drive home, wherever RKDA is
        LDA DAL
        AND #$0F
        SUB #12
        JNC RKNXS               ; no such sector
        LDA DAH
        AND #$1F
        XOR #$19
        JNZ RKDO1               ; ($19 in DAH and $60 in DAL is cylinder 203: there are 203, from 0)
        LDA DAL
        SUB #$60
        JNC RKNXC
        LDA #0
RKDO1:  XOR #$19
        SUB #$1A
        JNC RKNXC
        LDA RKF
        XOR #7
        JZ  RKEND               ; 7: "nothing may write to this drive". It is not kept
        XOR #3                  ; (7 xor 4)
        JZ  RKSEEK
        LML #$04,#>IO
        LDA M+
        AND #$30                ; the address's bits 16 and 17: there is no memory up there
        JNZ RKNXM
        JMP RKXFER
        LOOSE
RKSEEK: LML #$05,#>IO           ; 4 and 6, to seek: done at once
        LDA M+
        OR  #$20
        LML #$05,#>IO
        STA M+
        JMP RKEND
        LOOSE
RKNXS:  LDA #$20
        ORS RKE
        JMP RKEND
        LOOSE
RKPGE:  LDA #$08
        ORS RKEH
        JMP RKEND
        LOOSE
RKNXC:  LDA #$40
        ORS RKE
        JMP RKEND

; ---- A sector at a time, until WC is 0. A whole one for the PDP-11's memory goes straight to its place, or comes from there. The rest,
;      which is few words, or the end of memory, or a check, goes by way of a buffer
        LOOSE
RKXFER: LDA DAH                 ; past the last sector: overrun
        AND #$1F
        XOR #$19
        JNZ RKX1
        LDA DAL
        SUB #$60
        JNC RKOVR
RKX1:   LDA WCH
        XOR #$FF
        JNZ RKX2
        LDA WCL
        JNZ RKPART              ; fewer than 256 words
RKX2:   LDA RKF
        SUB #3
        JNC RKPART              ; a check
        LDA BAL
        STA SBL
        LDA BAH
        STA SBH
        ADD #$22
        JC  RKEDGE              ; it may end past the end of memory
RKX3:   CALL RKIO
        LDA #2
        ADDS BAH
        CALL RKSTEP
        INC WCH
        JNZ RKXFER
        LDA WCL
        JNZ RKXFER
RKEND:  LML #$02,#>IO           ; done: the registers as they are now
        LDA RKE
        LML #$02,#>IO
        STA M+
        LDA RKEH
        LML #$03,#>IO
        STA M+
        LDA WCL
        LML #$06,#>IO
        STA M+
        LDA WCH
        LML #$07,#>IO
        STA M+
        LDA BAL
        LML #$08,#>IO
        STA M+
        LDA BAH
        LML #$09,#>IO
        STA M+
        LDA DAL
        LML #$0A,#>IO
        STA M+
        LDA DAH
        LML #$0B,#>IO
        STA M+
        LML #$05,#>IO           ; RKCS's top two bits say that something was wrong
        LDA M+
        AND #$3F
        STA EL
        LDA RKE
        OR  RKEH
        JZ  RKEND2
        LDA RKE
        AND #$FC
        OR  RKEH
        JZ  RKEND1
        LDA #$40                ; (and the lower one that it was more than a wrong comparison)
        ORS EL
RKEND1: LDA #$80
        ORS EL
RKEND2: LDA EL
        LML #$05,#>IO
        STA M+
        RET RKDO
        LOOSE
RKNXM:  LDA #$04
        ORS RKEH
        JMP RKEND
        LOOSE
RKOVR:  LDA #$40
        ORS RKEH
        JMP RKEND
        LOOSE
RKEDGE: XOR #$00                ; (A is SBH + $22: 0 is $DE)
        JNZ RKPART
        LDA BAL
        JZ  RKX3                ; it ends just there

; ---- By way of the buffer, a byte at a time. EL and CNT are where in it
RKPART: STC RKSTOP,#0
        LDA RKF
        XOR #1
        JZ  RKP1
        STC SBL,#0,#>SDBUF
        CALL RKIO
        STC EL,#0
        STC CNT,#0
        JMP RKP2
        LOOSE
RKP1:   STC CNT,#0              ; it goes to the card: what the words do not fill is 0
        STC EL,#0
RKP1A:  LML EL,#>SDBUF
        STI #0
        LML EL,#>SDBUF2
        STI #0
        INC EL
        JNZ RKP1A
RKP2:   LDA RKF
        XOR #5
        JZ  RKP6                ; 5 only sees that the card can read it
        LDA BAH
        ADD #$20
        JC  RKPNXM
        LDA BAH
        LML BAL
        LMH A
        LDA M+
        STA OUTB                ; the byte in memory
        LDA RKF
        XOR #1
        JZ  RKPW
        LDA CNT
        ADD #>SDBUF
        LML EL
        LMH A
        LDA M+                  ; the byte on the card
        XOR OUTB
        JZ  RKP6                ; they are the same
        STA RKSTOP              ; (what differs)
        LDA RKF
        XOR #2
        JZ  RKPR
        LDA #1                  ; 3, a check: they differ
        ORS RKE
        LML #$05,#>IO
        LDA M+
        AND #1
        STA RKSTOP
        JZ  RKP6
        LDA BAL                 ; "stop there": at that word
        AND #$FE
        STA BAL
        LDA EL
        AND #$FE
        STA EL
        JMP RKP7
        LOOSE
RKPR:   LDA BAH                 ; 2: to memory
        LML BAL,#>SCR
        STA M+
        LDA RKSTOP
        XOR OUTB
        LML BAL,#>SCR
        LMH M+
        STA M+
        STC RKSTOP,#0
        JMP RKP6
        LOOSE
RKPW:   LDA CNT                 ; 1: to the buffer
        ADD #>SDBUF
        LML EL,#>SCR
        STA M+
        LDA OUTB
        LML EL,#>SCR
        LMH M+
        STA M+
RKP6:   INC BAL                 ; the next byte. At every second one a word is done
        JNZ RKP6A
        INC BAH
RKP6A:  INC EL
        JNZ RKP6B
        INC CNT
RKP6B:  LDA EL
        SHR A
        JC  RKP2
        INC WCL
        JNZ RKP6C
        INC WCH
        JZ  RKP7
RKP6C:  LDA CNT
        XOR #2
        JNZ RKP2
        LDA EL
        JNZ RKP2
RKP7:   LDA EL                  ; the sector is done, or as much of it as there is
        OR  CNT
        JZ  RKEND               ; (nothing at all)
        LDA RKF
        XOR #1
        JNZ RKP8
        STC SBL,#0,#>SDBUF
        CALL RKIO
RKP8:   CALL RKSTEP
        LDA RKSTOP
        JNZ RKEND
        LDA WCL
        OR  WCH
        JNZ RKXFER
        JMP RKEND
        LOOSE
RKPNXM: LDA #$04
        ORS RKEH
        STA RKSTOP
        JMP RKP7

; ---- RKIO: the card's sector to SBL and SBH, or from there. If the card fails it is started again, and asked once more
        LOOSE
RKIO:   STC SDTRY,#2
RKIO1:  LDA SDUP
        JNZ RKIO2
        CALL SDINIT
RKIO2:  CALL RKBLK
        LDA SBL
        STA BL
        LDA SBH
        STA BH
        LDA RKF
        XOR #1
        JZ  RKIO3
        CALL SDRD
        RET RKIO
        LOOSE
RKIO3:  CALL SDWR
        RET RKIO


; ---- RKSTEP: the next sector: there are 12 on a track. And time goes by
        LOOSE
RKSTEP: LDA #T_SECT
        ADDS CLKFH
        JNC RKS1
        INC TKQ
        INC STTICK
RKS1:   LDA DAL
        AND #$0F
        XOR #11
        JZ  RKS2
        INC DAL
        RET RKSTEP
        LOOSE
RKS2:   LDA #5
        ADDS DAL
        JNC RKS3
        INC DAH
RKS3:   RET RKSTEP

; ---- RKBLK: C2, C3 and C4 = the card's sector. DAL is ttttssss and DAH dddttttt: sector s of 12 on track t, which is t x 8 +
;      t x 4 + s
        LOOSE
RKBLK:  LDA DAH
        AND #$1F
        STA C3                  ; t x 16, in C3 and C4
        LDA DAL
        AND #$F0
        STA C4
        LDA C3
        ADD #0                  ; (SHR brings the carry in, and here it must be 0)
        SHR A
        STA C3
        LDA C4
        SHR A
        STA C4                  ; t x 8
        LDA C3
        SHR A
        STA EL
        LDA C4
        SHR A                   ; t x 4
        ADDS C4
        LDA EL
        ADCS C3
        LDA DAL
        AND #$0F
        ADDS C4
        JNC RKBLK1
        INC C3
RKBLK1: LDA DAH
        AND #$E0                ; the drive, x 8,192
        ADDS C3
        STC C2,#$07
        RET RKBLK

; ---- DEVRST: all devices as after a reset
        LOOSE
DEVRST: CALL RKZERO
        LML #$66,#>IO
        STI #$80                ; the clock
        STI #0
        LML #$70,#>IO
        STI #0                  ; keys: none
        STI #0
        STI #0
        STI #0
        STI #$80                ; the screen can take one
        STI #0
        STI #0
        STI #0
        STI #0                  ; the switches are all down
        STI #0
        STC IREQ,#0
        STC TKQ,#0
        STC TXN,#16
        RET DEVRST

; ============================================================
;  THE CARD. docs/sd-card.md walks through what goes over the wires. MCR also holds flow control, $22, and every byte stored
;  there has it. A 1 in its bits 0, 2 and 3 is a low pin: data to the card, clock, and select.
;
;  One byte each way: A = the byte to send, and then the byte that came. CALL SDX/SDRCV sends $FF, which is how a byte is
;  fetched. CALL SDX/SDOFF lets go of the card first, and gives it eight clocks that it does nothing with.
;  This is the slow way, 25 steps a bit, which is 295 kHz: a card may be started with anything up to 400. A sector goes by the two loops
;  below, SDRD and SDWR
; ============================================================
        MACRO BITOUT            ; the carry goes to the card
        LDA SDSEL               ; $2F: flow control, select low, clock low, data low.
        SBB #0                  ;   A 1 to send takes one off: data high
        STA MCR                 ; the clock falls, and our bit is on the line
        AND #$FB
        STA MCR                 ; the clock rises: the card takes the bit
        ENDM
        MACRO BITIO
        LDA MSR                 ; bit 7 is the card's line, upside down,
        ADD A                   ;   and now it is in the carry
        LDA SDS
        ADCS SDS                ; in at the bottom, and the top bit out to the carry
        BITOUT
        ENDM
        LOOSE
SDOFF:  STC SDSEL,#$27
SDRCV:  LDA #$FF
SDX:    STA SDS
        ADDS SDS                ; twice the byte: its top bit is in the carry
        BITOUT
        BITIO
        BITIO
        BITIO
        BITIO
        BITIO
        BITIO
        BITIO
        LDA MSR                 ; the eighth bit of the card's
        ADD A
        LDA SDS
        ADC A
        XOR #$FF                ; (its line is upside down)
        RET SDX

; ---- Send a command. A = its first byte, and C1 to C5 are the rest. A = the card's answer
;      XOR $FF, or 0 if none came. First some bytes are fetched and dropped: 80 before a
;      card is started, and 4 after that.
;      CALL SDCMD/SDWAIT only waits: for the first byte that is not $FF.
;      CALL SDCMD/SDWAIT0, with SDIDLE set, waits for the first byte that is not SDIDLE.
;      A wait is 20,480 bytes long at the most, which is 0.6 seconds: so nothing here can hang
        LOOSE
SDCMD:  STA C0
        LDA SDPN
        STA SDP
SDCMD0: CALL SDX/SDRCV
        INC SDP
        XOR #C0
        JNZ SDCMD0
        STC SDSEL,#$2F          ; the card is taken hold of
SDCMD1: LML SDP                 ; (MAR = the cell SDP points at)
        LDA M+
        CALL SDX
        INC SDP
        XOR #C0+6
        JNZ SDCMD1
SDWAIT: STC SDIDLE,#$FF
SDWAIT0:
        STC SDTO2,#$B0          ; (up to 0, and 256 bytes for each)
SDW1:   CALL SDX/SDRCV
        XOR SDIDLE
        JNZ SDW2
        INC SDTO
        JNZ SDW1
        INC SDTO2
        JNZ SDW1
SDW2:   RET SDCMD

; ---- Start the card
        LOOSE
SDINIT: STC SDSEL,#$27          ; the card is let go
        STC SDPN,#C0-80         ; (80 before C0)
        LDM C1                  ; 1. Command 0, "go idle". Its checksum is looked at
        STI #0
        STI #0
        STI #0
        STI #0
        STI #$95
        LDA #$40
        CALL SDCMD
        XOR #$FE
        JNZ SDERR               ; the answer must be 1, "idle". No answer is no card
        LDM C3                  ; 2. Command 8: "3.3 volts"
        STI #1
        STI #0
        STI #$D5
        LDA #$48
        CALL SDCMD
        STC C1,#$40             ; 3. Command 55 and then 41, "start, and I can count in sectors",
        STC C3,#0               ;    until the answer is 0: ready. A card may take a second. 255 tries
        STC SDN,#0              ;    are 1.3, of which the 80 bytes before each command are the most
SDINIT1:
        INC SDN
        JZ  SDERR
        LDA #$77
        CALL SDCMD
        LDA #$69
        CALL SDCMD
        JZ  SDERR               ; (no answer at all: the card has gone)
        XOR #$FF
        JNZ SDINIT1
        STC C1,#0
        LDA #$7A                ; 4. Command 58: what kind of card? Bit 6 of the next byte says
        CALL SDCMD              ;    that it counts in sectors: SDHC or SDXC
        CALL SDX/SDRCV
        AND #$40
        JZ  SDERR
        STC SDPN,#C0-4
        STC SDUP,#1
        RET SDINIT

; ---- The card failed: let go of it, start it again, and try the sector once more. If that fails too, the disk says that there is
;      no such drive
        LOOSE
SDERR:  CALL SDX/SDOFF
        LDA SDUP
        STA EL
        STC SDUP,#0
        LDA STON
        JNZ STCARD1
        LDA EL
        JZ  SDERR1              ; (it did not even start)
        DEC SDTRY
        JNZ RKIO1
SDERR1: LDA #$80
        ORS RKEH
        JMP RKEND

; ---- SDRD: sector C2 C3 C4 to the 512 bytes from BL and BH.
;      The quickest way to take a bit is to look at it and JUMP: where the program is then says what has come, and nothing has to be
;      shifted. Four bits make 16 ways, so there is a tree of jumps for the byte's upper half and one for the lower.
;      15 steps a bit, which is 491 kHz. A started card takes 25 MHz
        MACRO CLOCK
        LDA #$2E                ; the clock falls,
        STA MCR
        LDA #$2A                ;   and rises
        STA MCR
        ENDM
        MACRO BRANCH            ; one bit. If it is 1, on below, and if it is 0, at \1
        LDA MSR                 ; (upside down)
        JN  \1
        CLOCK
        ENDM
        MACRO HIGHS             ; the upper half is \1
        LDA #$\10
        STA SDS
        JMP SDLOW
        ENDM
        MACRO HIGH2             ; the last bit of the upper half. \1 if it is 1, and \2 if not
        BRANCH H\2
        HIGHS \1
        LOOSE
H\2:    CLOCK
        HIGHS \2
        ENDM
        MACRO LOWS              ; the lower half is \1
        LDA #$0\1
        JMP SDSTORE
        ENDM
        MACRO LOW2
        LDA MSR
        JN  L\2
        LOWS \1
        LOOSE
L\2:    LOWS \2
        ENDM

        LOOSE
SDRD:   LDA #$51                ; command 17
        CALL SDCMD
        XOR #$FF
        JNZ SDERR               ; its answer must be 0
        CALL SDCMD/SDWAIT       ; the card says $FE when it has found the sector
        XOR #$01
        JNZ SDERR
        STC BC,#0
        STC EL,#2               ; twice 256
        LDA BH
        LML BL,#>SCR
        STA M+
SDBYTE: CLOCK
        BRANCH HA0
        BRANCH HB10
        BRANCH HC110
        HIGH2 F,E
        LOOSE
HC110:  CLOCK
        HIGH2 D,C
        LOOSE
HB10:   CLOCK
        BRANCH HC100
        HIGH2 B,A
        LOOSE
HC100:  CLOCK
        HIGH2 9,8
        LOOSE
HA0:    CLOCK
        BRANCH HB00
        BRANCH HC010
        HIGH2 7,6
        LOOSE
HC010:  CLOCK
        HIGH2 5,4
        LOOSE
HB00:   CLOCK
        BRANCH HC000
        HIGH2 3,2
        LOOSE
HC000:  CLOCK
        HIGH2 1,0

        LOOSE
SDLOW:  BRANCH LA0
        BRANCH LB10
        BRANCH LC110
        LOW2 F,E
        LOOSE
LC110:  CLOCK
        LOW2 D,C
        LOOSE
LB10:   CLOCK
        BRANCH LC100
        LOW2 B,A
        LOOSE
LC100:  CLOCK
        LOW2 9,8
        LOOSE
LA0:    CLOCK
        BRANCH LB00
        BRANCH LC010
        LOW2 7,6
        LOOSE
LC010:  CLOCK
        LOW2 5,4
        LOOSE
LB00:   CLOCK
        BRANCH LC000
        LOW2 3,2
        LOOSE
LC000:  CLOCK
        LOW2 1,0

        LOOSE
SDSTORE:
        XOR SDS
        LML BL,#>SCR
        LMH M+
        STA M+
        INC BL
        JZ  SDRDP
        LDA BH
        LML BL,#>SCR
        STA M+
        INC BC
        JNZ SDBYTE
SDRD2:  DEC EL
        JNZ SDBYTE
        CALL SDX/SDRCV          ; two bytes of checksum, which nothing looks at
        CALL SDX/SDRCV
        CALL SDX/SDOFF
        RET SDRD
        LOOSE
SDRDP:  INC BH                  ; the next page
        LML BL,#>SCR
        STA M+
        INC BC
        JNZ SDBYTE
        JMP SDRD2

; ---- The page at the start, with its text, UNIX.TXT
        MACRO STNAME
        AT  SDNAME
        TEXT "UNIX.TXT\0"
        ENDM
        MACRO STREAD
        STC BL,#0,#>SDBUF
        CALL SDRD
        ENDM
        INCLUDE ../../shared/start-disk.asm
        LOOSE
STCARD: STC STON,#1,#0          ; (if the card fails now, SDERR ends this. And STTICK begins at 0)
        CALL SDINIT
        CALL STPAGE
STCARD1:
        STC STON,#0
        RET STCARD

; ---- SDWR: the 512 bytes from BL and BH to sector C2 C3 C4. 17 steps a bit
        MACRO SEND
        LDA SDS
        ADDS SDS                ; the top bit is in the carry
        LDA #$2F
        SBB #0
        STA MCR
        AND #$FB
        STA MCR
        ENDM
        LOOSE
SDWR:   LDA #$58                ; command 24
        CALL SDCMD
        XOR #$FF
        JNZ SDERR
        CALL SDX/SDRCV          ; a byte's gap, and then $FE says that the sector follows
        LDA #$FE
        CALL SDX
        STC BC,#0
        STC EL,#2
SDWR1:  LDA BH
        LML BL
        LMH A
        LDA M+
        STA SDS
        SEND
        SEND
        SEND
        SEND
        SEND
        SEND
        SEND
        SEND
        INC BL
        JNZ SDWR2
        INC BH
SDWR2:  INC BC
        JNZ SDWR1
        DEC EL
        JNZ SDWR1
        CALL SDX/SDRCV          ; two bytes for a checksum
        CALL SDX/SDRCV
        CALL SDCMD/SDWAIT       ; the card says whether it took the sector. Of its byte,
        AND #$1F                ;   00101 is yes. (It comes here XOR $FF)
        XOR #$1A
        JNZ SDERR
        STC SDIDLE,#0           ; then it holds its line low until the sector is in its flash
        CALL SDCMD/SDWAIT0
        JZ  SDERR
        CALL SDX/SDOFF
        RET SDWR

; ============================================================
;  A FEW WORDS OF THE ROM'S OWN
; ============================================================

; ---- SAY: send the text at SDBUF, up to a 0
        LOOSE
SAY:    STC EL,#0
SAY1:   LML EL,#>SDBUF
        LDA M+
        JZ  SAY2
        CALL SAYC
        INC EL
        JMP SAY1
        LOOSE
SAY2:   RET SAY
        LOOSE
SAYC:   STA OUTB
SAYC1:  LDA LSR
        AND #$20
        JZ  SAYC1
        LDA OUTB
        STA RBR
        RET SAYC
        LOOSE
KEY:    LDA LSR                 ; wait for a key
        SHR A
        JNC KEY
        LDA RBR
        STFIRST                 ; (Esc: the page. All else begins again)
        RET KEY

; ============================================================
;  MUL, DIV, ASH and ASHC. Their own register stands where a source's does, and the other operand is the destination's six bits.
;  They only read that, so they start in page $30 too
; ============================================================
        MACRO EIS               ; \1 is the high byte's low digit of the pair's first, \2 the operation
        PLACE $\1
        STA IRL
        SRCREG TSRC0
        STC R_OP,#>\2,#<\2
        JMP DPHW
        ENDM
        MACRO EIS1
        PLACE $\1
        STA IRL
        SRCREG TSRC1
        STC R_OP,#>\2,#<\2
        JMP DPHW
        ENDM
        EIS  70,MUL
        EIS1 71,MUL
        EIS  72,DIV
        EIS1 73,DIV
        EIS  74,ASH
        EIS1 75,ASH
        EIS  76,ASHC
        EIS1 77,ASHC

; ---- LOADS: TL and TH = the operand. RESL and RESH = the register, and DRP is the cell of the other register of the
;      pair, R|1. XL and XH = that one
        LOOSE
LOADS:  OPND
        LDA M+
        STA TL
        OPNDH
        LDA M+
        STA TH
        LDA SRP
        JN  LOADSP              ; it is PC,
        XOR #SPL
        JZ  LOADSS              ;   or SP, whose other half is PC. No program does that
        XOR #SPL
        OR  #2                  ; ($10 to $13 are R0 and R1, and so on)
LOADS1: STA DRP
        LML DRP
        LDA M+
        STA XL
        LML DRP
        INM
        LDA M+
        STA XH
        LML SRP
        LDA M+
        STA RESL
        LML SRP
        INM
        LDA M+
        STA RESH
        RET LOADS
        LOOSE
LOADSP: CALL PTSET
        LDA #PTL
        JMP LOADS1
        LOOSE
LOADSS: CALL PTSET
        LDA #PTL
        JMP LOADS1

; ---- STORES: the register = RESL and RESH, and then the other of the pair = XL and XH. Then RESL and RESH are made to
;      give N and Z of all 32 bits
        LOOSE
STORES: LDA RESL
        STA (SRP)
        LDA RESH
        LML SRP
        INM
        STA M+
        LDA XL
        STA (DRP)
        LDA XH
        LML DRP
        INM
        STA M+
        RET STORES

; ---- MUL. The product grows in RESH, RESL, XH, XL from the top, and the multiplier leaves XH and XL at the
;      bottom, a bit at a time. That is for numbers without a sign: a negative one counts as 65536 too much, so the other
;      number is taken away from the upper half
        PLACE $101,$30
MUL:    JMP MULGO
        LOOSE
MULGO:    CALL LOADS
        LDA RESL                ; the register is the multiplier (and not the other one of the pair)
        STA XL
        STA EL
        LDA RESH
        STA XH
        STA SGN
        STC RESL,#0
        STC RESH,#0
        STC CNT,#16
MUL1:   LDA XL
        SHR A
        JNC MUL2
        LDA TL
        ADDS RESL
        LDA TH
        ADCS RESH
MUL2:   LDA RESH                ; the carry goes in at the top
        SHR A
        STA RESH
        LDA RESL
        SHR A
        STA RESL
        LDA XH
        SHR A
        STA XH
        LDA XL
        SHR A
        STA XL
        DEC CNT
        JNZ MUL1
        LDA SGN
        JNN MUL3
        LDA RESL
        SUB TL
        STA RESL
        LDA RESH
        SBB TH
        STA RESH
MUL3:   LDA TH
        JNN MUL4
        LDA RESL
        SUB EL
        STA RESL
        LDA RESH
        SBB SGN
        STA RESH
MUL4:   CALL STORES
        STC VF,#V_OFF
        LDA XH                  ; C is off if the upper half is only the lower one's sign
        ADD A
        SBB A
        STA CF
        XOR RESL
        JNZ MUL5
        LDA CF
        XOR RESH
        JNZ MUL5
        STC CF,#0
        JMP LONGZ
        LOOSE
MUL5:   STC CF,#$FF
LONGZ:  LDA XL                  ; Z is off if any of the 32 bits is on
        OR  XH
        OR  RESL
        STA RESL
        NEXT

; ---- DIV. Both numbers are made positive, and it is done as on paper, a bit at a time: what is left is in RESH and RESL,
;      and the quotient comes into XL and XH at the bottom as the number goes out of them at the top
        PLACE $101,$38
DIV:    JMP DIVGO
        LOOSE
DIVGO:    CALL LOADS
        LDA TL
        OR  TH
        JZ  DIV0
        LDA RESH
        STA SGN                 ; the remainder's sign is the number's,
        XOR TH
        STA EL                  ;   and the quotient's is on if the two differ
        LDA SGN
        JNN DIV1
        CALL NEG32
DIV1:   LDA TH
        JNN DIV2
        LDA #0
        SUBS TL
        LDA #0
        SBBS TH
DIV2:   LDA RESL                ; if the upper half is not less, the quotient has more than 16 bits
        SUB TL
        LDA RESH
        SBB TH
        JNC DIVV
        STC CNT,#16
        LDA RESL                ; a number below 256: the first eight times would only bring zeros
        OR  RESH
        OR  XH
        JNZ DIV3
        LDA XL
        STA XH
        STC XL,#0
        STC CNT,#8
DIV3:   LDA XL
        ADD A
        STA XL
        LDA XH
        ADC A
        STA XH
        LDA RESL
        ADC A
        STA RESL
        LDA RESH
        ADC A
        STA RESH
        JC  DIV4                ; a 17th bit: it is more than the divisor
        LDA RESL
        SUB TL
        LDA RESH
        SBB TH
        JC  DIV5
DIV4:   LDA RESL
        SUB TL
        STA RESL
        LDA RESH
        SBB TH
        STA RESH
        INC XL
DIV5:   DEC CNT
        JNZ DIV3
        LDA EL                  ; the quotient has 16 bits. With a sign it may go to 32767, or -32768
        JN  DIV6
        LDA XH
        JN  DIVV
        JMP DIV7
        LOOSE
DIV6:   LDA #0
        SUBS XL
        LDA #0
        SBBS XH
        JN  DIV7
        OR  XL
        JNZ DIVV                ; (it is positive now, and not 0: it was more than 32768)
DIV7:   LDA SGN
        JNN DIV8
        LDA #0
        SUBS RESL
        LDA #0
        SBBS RESH
DIV8:   LDA XL                  ; the quotient goes to R, and the remainder to R|1
        STA (SRP)
        LDA XH
        LML SRP
        INM
        STA M+
        LDA RESL
        STA (DRP)
        LDA RESH
        LML DRP
        INM
        STA M+
        LDA XL
        STA RESL
        LDA XH
        STA RESH
        STC CF,#0
        STC VF,#V_OFF
        NEXT
        LOOSE
DIV0:   STC RESL,#0             ; by 0: Z, V and C
        STC RESH,#0
        STC CF,#$FF
        STC VF,#V_ON
        NEXT
        LOOSE
DIVV:   LDA EL                  ; too big: V, and N as the quotient would have it
        STA RESH
        STC RESL,#1
        STC CF,#0
        STC VF,#V_ON
        NEXT

        LOOSE
NEG32:  LDA #0
        SUBS XL
        LDA #0
        SBBS XH
        LDA #0
        SBBS RESL
        LDA #0
        SBBS RESH
        RET NEG32

; ---- ASH: the operand's lowest six bits say how far: 0 to 31 to the left, or -1 to -32 to the right
        PLACE $101,$40
ASH:    JMP ASHGO
        LOOSE
ASHGO:  LDA SRP
        JN  ASHPC
ASH0:   OPND
        LDA M+
        STA TL                  ; how far
        LML SRP
        LDA M+
        STA RESL
        LML SRP
        INM
        LDA M+
        STA RESH
        STC VF,#V_OFF
        STC CF,#0
        LDA RESH
        STA SGN                 ; the sign as it was
        LDA TL
        AND #$3F
        JZ  ASH9
        STA CNT
        AND #$20
        JNZ ASHR
ASH1:   LDA RESL
        ADD A
        STA RESL
        LDA RESH
        ADC A
        STA RESH
        SBB A
        STA CF                  ; the last bit out
        LDA RESH
        XOR SGN
        JNN ASH2
        STC VF,#V_ON            ; the sign changed on the way
ASH2:   DEC CNT
        JNZ ASH1
ASH9:   LDA RESL
        STA (SRP)
        LDA RESH
        LML SRP
        INM
        STA M+
        NEXT
        LOOSE
ASHPC:  CALL PTSET              ; the register is PC. No program does that
        JMP ASH0
        LOOSE
ASHR:   LDA #64
        SUBS CNT                ; 64 - it
ASHR1:  LDA RESH
        ADD A                   ; (the sign goes in at the top again)
        LDA RESH
        SHR A
        STA RESH
        LDA RESL
        SHR A
        STA RESL
        SBB A
        STA CF
        DEC CNT
        JNZ ASHR1
        JMP ASH9

; ---- ASHC: the same with the pair
        PLACE $101,$48
ASHC:    JMP ASHCGO
        LOOSE
ASHCGO:   CALL LOADS
        STC VF,#V_OFF
        STC CF,#0
        LDA RESH
        STA SGN
        LDA TL
        AND #$3F
        JZ  ASHC9
        STA CNT
        AND #$20
        JNZ ASHCR
ASHC1:  LDA XL
        ADD A
        STA XL
        LDA XH
        ADC A
        STA XH
        LDA RESL
        ADC A
        STA RESL
        LDA RESH
        ADC A
        STA RESH
        SBB A
        STA CF
        LDA RESH
        XOR SGN
        JNN ASHC2
        STC VF,#V_ON
ASHC2:  DEC CNT
        JNZ ASHC1
ASHC9:  CALL STORES
        JMP LONGZ
        LOOSE
ASHCR:  LDA #64
        SUBS CNT
ASHCR1: LDA RESH
        ADD A
        LDA RESH
        SHR A
        STA RESH
        LDA RESL
        SHR A
        STA RESL
        LDA XH
        SHR A
        STA XH
        LDA XL
        SHR A
        STA XL
        SBB A
        STA CF
        DEC CNT
        JNZ ASHCR1
        JMP ASHC9

; ============================================================
;  The codes with no instruction
; ============================================================
        MACRO NONE
        PLACE $\1
        JMP TRAP10
        ENDM
        NONE 0E
        NONE 0F
        NONE 7A
        NONE 7B
        NONE 7C
        NONE 7D
        NONE 8D
        NONE 8E
        NONE 8F
        NONE F1
        NONE F2
        NONE F3
        NONE F4
        NONE F5
        NONE F6
        NONE F7
        NONE F8
        NONE F9
        NONE FA
        NONE FB
        NONE FC
        NONE FD
        NONE FE
        NONE FF

; ============================================================
;  AFTER A RESET
; ============================================================
        LOOSE
COLD:   LDA #$83                ; 115,200 baud, 8 bits, no parity
        STA LCR
        STA FCR                 ; FIFOs on, and flow control at 8 characters
        LDA #4                  ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        LDA #3
        STA LCR                 ; (and now it is not 0: see $00)
        LDA #$22                ; flow control on: with 8 characters waiting, the UART tells
        STA MCR                 ;   the terminal to stop
        STC SDFLD,#$18,#0       ; the line "how this works" is to be shown
AGAIN1:
        INCLUDE ../../shared/clean.asm  ; a clean screen
        CALL TABLES
        LDA #>DW1               ; the pages that RET DW and the other two go to
        STA R_DW
        LDA #>DB1
        STA R_DB
        LDA #>DJ1
        STA R_DJ
        LDA #>DM1
        STA R_DM
        LML #$02,#>SYSP         ; the made-up instructions
        STI #$01
        STI #$F0
        STI #$02
        STI #$F0
        CALL DEVRST
        STC CLKFL,#0,#0
        STC CLK,#0
        STC SDUP,#0
        CALL STCARD             ; "how this works" comes first, if the card has the text
        LDA SDUP
        JZ  NOCARD
; ---- What a PDP-11's own small ROM does: the disk's first sector goes to 0, and is started there. The registers are as that
;      leaves them
BOOT:   CALL CLEAR
        STC PSW,#$E0
        CALL SETPS
        LML #$06,#>IO           ; RKWC: 256 words, below 0
        STI #0
        STI #$FF
        STC RKF,#2
        CALL RKDO
        LDA RKE
        OR  RKEH
        JNZ NOCARD
        LML #0,#0               ; a disk that can be started begins with an instruction, and an empty one with 0
        LDA M+
        OR  M+
        JZ  NODISK
        CALL RKZERO
        STC SPL,#$00,#$04       ; octal 2000
        LDM R0L
        STI #0                  ; R0: the drive
        STI #0
        STI #$04                ; R1: RKCS
        STI #$FF
        STI #0
        STI #0
        STI #0
        STI #0
        STI #$10                ; R4: where that small ROM would be
        STI #$04
        STI #0
        STI #0
        STC PCL,#0,#0
        CALL CLRFL
        JMP GOPC
        LOOSE
CLRFL:  STC PSW,#$E0            ; (RKDO used the registers that the flags are in)
        CALL SETPS
        RET CLRFL

        LOOSE
NOCARD: LML #0,#>SDBUF
        TEXT "No card. Put one in and press a key\r\n\0"
        JMP NODISK1
        LOOSE
NODISK: LML #0,#>SDBUF
        TEXT "No disk on drive 0, so there is no Unix to start. To get it:\r\n\r\n"
        TEXT "1. Save this file. (On the simulator's page: click it.)\r\n"
        TEXT "   https://www.tuhs.org/Archive/Distributions/USDL/Mini-Unix/tape1.bin.gz\r\n\0"
        CALL SAY                ; (it takes 255 characters at a time)
        LML #0,#>SDBUF
        TEXT "2. On the page: click Open a file, at the top, and pick it. Unix starts.\r\n"
        TEXT "   With a real card: put it on drive 0, as docs/unix.md says. Press a key.\r\n"
        TEXT "3. At the @ type rkmx, and at login: type root\r\n\0"
NODISK1:
        CALL SAY
        JMP AGAIN

; ---- CLEAR: the PDP-11's memory is 0
        LOOSE
CLEAR:  STC EL,#0
        STC CNT,#0
CLEAR1: LDA CNT
        LML EL
        LMH A
        STI #0
        INC EL
        JNZ CLEAR1
        INC CNT
        XOR #$E0
        JNZ CLEAR1
        RET CLEAR

; ---- The four tables, for each low byte
        LOOSE
TABLES: STC TL,#0               ; the byte
        STC XH,#$0E             ; the cell of the register in its bits 6 and 7, from R0
TAB1:   LDA TL
        AND #$3F
        JNZ TAB2
        LDA #2                  ; every 64th: the next register
        ADDS XH
TAB2:   LDA XH
        LML TL,#>TSRC0
        STA M+
        ADD #8                  ; four registers on
        STA EL
        CALL MAPREG
        LML TL,#>TSRC1
        STA M+
        LDA TL
        AND #7
        ADD A
        ADD #$10
        STA EL
        CALL MAPREG
        LML TL,#>TREG
        STA M+
        STA TH
        LDA TL
        AND #$38                ; the way of addressing
        JNZ TAB3
        LDA TH
        JNN TAB4                ; a register, and not PC: the same number
TAB3:   LDA TL
        AND #$38
        OR  #$80
        STA EL
        LDA TH
        JNN TAB5
        LDA #$40                ; with PC
        ORS EL
TAB5:   LDA EL
        XOR #$A0
        JNZ TAB6
        LDA TH
        XOR #SPL
        JNZ TAB6
        STC EL,#$80             ; -(SP)
TAB6:   LDA EL
TAB4:   STA EL
        LML TL,#>TDST
        STA M+
        LDA TL                  ; TNUM: #n,R0 to #n,SP
        SUB #$C0
        LDA EL                  ; (the carry stays)
        JNC TAB8
        LDA #$FF
TAB8:   LML TL,#>TNUM
        STA M+
        LDA TL                  ; TUP: $10 to $15
        AND #$F8
        XOR #$10
        JNZ TAB9
        LDA TL
        SUB #$16
        LDA TH
        JC  TAB10
TAB9:   LDA #$FF
TAB10:  LML TL,#>TUP
        STA M+
        INC TL
        JNZ TAB1
        RET TABLES

; ---- MAPREG: A = the register's cell, from $10 + twice its number in EL. SP and PC are not in that row
        LOOSE
MAPREG: LDA EL
        XOR #$1C
        JZ  MAPSP
        XOR #$02                ; ($1E)
        JZ  MAPPC
        LDA EL
        RET MAPREG
        LOOSE
MAPSP:  LDA #SPL
        RET MAPREG
        LOOSE
MAPPC:  LDA #PTL
        RET MAPREG
