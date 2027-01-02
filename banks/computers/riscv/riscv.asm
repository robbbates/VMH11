; ============================================================
;  A RISC-V in ROM bank 20, for programs in C: RV32IM, 32 registers of 32 bits. tools/rvcc.py makes them on the PC, and docs/riscv.md says how.
;
;       riscv.asm    the processor: this file
;       load.asm     what is done to a program's instructions when it is loaded
;       system.asm   what a program can ask for: keys, the screen, files. And the card
;       list.asm     the list of the programs, loading one, its end, and XMODEM
;
;  1. THE PROGRAM'S MEMORY IS THE MACHINE'S RAM, address for address, from $0100 up to STACK0.
;  2. A REGISTER'S FOUR BYTES LIE IN FOUR PAGES, AT THE SAME LOW ADDRESS: byte 0 of x5 is at $FE25, byte 1 at $FB25, byte 2 at $FC25, byte 3
;     at $FD25. So one byte, $25, is the address of all of x5: LML RD,#>P2 points MAR at its byte 2. Were the four behind one another, each step
;     from one byte to the next would be a sum, which takes A away from the sum that is under way.
;  3. x0 is a register like the others, which always holds 0. Nothing stores there, for the loader leaves out whatever would.
;  4. AN INSTRUCTION IS REWRITTEN WHEN THE PROGRAM IS LOADED. A RISC-V's has its fields across the borders of the bytes: the 5 bits of rs1 are in
;     two bytes. Taking that apart each time would cost more than most of the instructions. So the loader does it once, and puts four other
;     bytes in the same place:
;            byte 0   the place of the routine: DISP goes there
;            byte 1, 2, 3   what the routine wants: a register's address, a number, half of a jump's target
;     It stays four bytes, so no address in the program changes. The routine is not only "add": the loader sees that rd and rs1 are
;     the same register, or that a number is small, and picks the routine that is made for that. Each routine has its three bytes written above it.
;  5. A ROUTINE STARTS with PC at its instruction, and MAR at byte 1, for DISP counts MAR on. It ends with PC on its way to the next: NEXT, or
;     NEXT3 if PC is at byte 3 already.
; ============================================================

; ---- page $FE: the 16 registers of the machine, which take a step less than a cell. All but PC are free between two instructions: so the loader, the services and
;      the list use them for themselves
T0      = $00           ; a number of 32 bits on its way: shifts, multiply, divide
T1      = $01
T2      = $02
T3      = $03
Q0      = $04           ; and a second one
Q1      = $05
Q2      = $06
Q3      = $07
PCL     = $08           ; the program counter: at the instruction's byte 0, or at the last of its bytes that was taken by moving PC on
PCH     = $09
AL      = $0A           ; an address in the program's memory
AH      = $0B
RA      = $0C           ; the addresses of the registers that the instruction names: rs1,
RB      = $0D           ;   rs2,
RD      = $0E           ;   rd
N       = $0F           ; a count, or the bits that are still to do
; ---- cells, free between two instructions too
D0      = $10           ; the divisor
D1      = $11
D2      = $12
D3      = $13
S0      = $14           ; a difference that may not be wanted
S1      = $15
S2      = $16
S3      = $17
SG      = $18           ; signs
CNT     = $19
HI      = $1A           ; the upper half of a 12-bit number, with its sign
DSMALL  = $1B           ; 0: the divisor is one byte
CODEP   = $1C           ; the first page behind the program's code: a jump must go below it. (This one stays)

X       = $20           ; x0 to x31, byte 0
X1      = X+1           ; (ra)
XT      = X+32          ; a 33rd, for a number that an instruction brings: see BIGI

; ---- what the services have to remember
MODE    = $41           ; 1: a program runs. 0: the list
QIN     = $42           ; where the next key goes in KEYQ,
QOUT    = $43           ;   and where the next one comes from
OUTN    = $44           ; so many characters the UART still has room for
LPOS    = $45           ; the line that was typed: how much of it the program has,
LLEN    = $46           ;   and how long it is
BRKL    = $47           ; the end of what the program uses
BRKH    = $48
RNDL    = $49           ; goes up while nobody presses a key
RNDH    = $4A
BSLOT   = $4B           ; which file the sector in SDBUF is of,
BSEC    = $4C           ;   which of its sectors it is,
BDIRTY  = $4D           ;   and, if not 0, that it was written to
FOLDER  = $4E           ; the card's folder
; ---- an open file, as it is in FILES. These eight are in one row
FS      = $50           ; its number in the folder. 0: none
FM      = $51           ; 1: it was written to
FP0     = $52           ; where in it we are
FP1     = $53
FP2     = $54
FL0     = $55           ; how long it is
FL1     = $56
FL2     = $57
FREC    = $58           ; which of the open files this is
; ---- for one service
UL      = $59           ; an address of the program's
UH      = $5A
NL      = $5B           ; how many bytes
NH      = $5C
NGOT    = $5D           ; (two) the same, for the answer
ML      = $5F           ; how many at once
MH      = $60
CNTL    = $61           ; counts up to 0
CNTH    = $62
DIR     = $63           ; 0 reads, 1 writes
NOREAD  = $64
WSEC    = $65
CH      = $66
KCH     = $67
OCH     = $68
; ---- the card. sd.asm wants these
C0      = $69           ; C0 to C5: the card's command
C1      = $6A
C2      = $6B
C3      = $6C
C4      = $6D
C5      = $6E
SDPRE   = C0-40
SDSEL   = $6F
SDTO    = $70           ; (two)
SDIDLE  = $72
SDN     = $73           ; (two)
SDW     = $75
SDNB    = $76
SDQ     = $77
SDJ     = $78
SLOT    = $79
DOFF    = $7A
DSEC    = $7B
SDS     = Q0            ; the byte on its way: as registers these are a step quicker
SDB     = Q1
SDT     = Q2
SDP     = N
; ---- the list
NP      = $7C           ; how many programs it has,
SEL     = $7D           ;   which is chosen,
TOP     = $7E           ;   and which is the first on the screen
TLEN    = $7F           ; how much has been typed
K       = $80
NEWSEL  = $81
ROW     = $82
COL     = $83
MSG     = $84           ; what to say under the list
OLDMSG  = $85
WANTC   = $92           ; reading the folder: 1 if it is the .C that are wanted now
KEEPS   = $86
MCH     = $87
UCH     = $88
NU      = $89
NZ      = $8A
NDIV    = $8B
CEL     = $8C           ; the end of the program's code,
CEH     = $8D
IEL     = $8E           ;   and of all that its file has
IEH     = $8F
STFL    = $90           ; start.asm wants these three. (This one is always 0 here)
SDFLD   = STFL
STN     = $91
STP     = SL
; ---- XMODEM: xmodem.asm wants these. No program is there then, so they are where its registers would be
CRCL    = T0
CRCH    = T1
BNO     = $20
BNC     = $21
ASK     = $22
TRIES   = $23
KBLOCK  = $24
BLK     = $25
SUM     = $26
PHASE   = $27
LIMIT   = $28
BUSY    = $29
BATCH   = $2A
HEAD    = $2B
KNOWN   = $2C
FSLOT   = $2D
CNTB    = $2E
ENDL    = $2F
ENDH    = $30
ENDSEC  = $31
ENDW    = $32
HERE_   = $33
SEC     = $34           ; (these three in a row)
ALL256  = $35
NEED    = $36
WAIT0   = $37
WAIT1   = $38
WAIT2   = $39
SL      = RA            ; S: where bytes come from
SH      = RB
BL      = RD            ; B: a place in a block
BH      = N
XL      = AL
XH      = AH
        RETURNS $C0,$EF

; ---- the UART
RBR     = $F8
DLM     = $F9
FCR     = $FA
LCR     = $FB
MCR     = $FC
LSR     = $FD
MSR     = $FE

; ---- memory. Below $0100 there is nothing: so a program that writes to address 0 by mistake harms nobody
CODE0   = $0100         ; a program's code begins here. Behind it are its constants and data, then what is 0 at the start, then what it asks for with brk
STACK0  = $F8C0         ; its stack begins here and goes down
SDBUF   = $F900         ; a sector of the card, and its checksum: up to $FB01
P1      = $FB00         ; the page of the registers' bytes 1,
P2      = $FC00         ;   2
P3      = $FD00         ;   and 3. Each has the registers from $20 to $40, and the rest is free:
TYPED   = $FB80         ; what is typed under the list,
KEYQ    = $FC80         ; keys that nobody has asked for yet, 128,
SDNAME  = $FD41         ; the name of a file, 13 bytes,
FILES   = $FD50         ; the open files, 8 bytes each,
NFILES  = 6
LINEB   = $FD80         ; and the line that was typed, 128
SCR     = $FF00         ; PLANTING. To store A through a pointer, MAR has to be set while A is busy. LMH M+ can do that: it takes MAR's high byte from
                        ;   RAM, and leaves the low one. So the address's high byte is planted here, at its low byte's place. Then LML AL,#>SCR and LMH M+
                        ;   put MAR on the address

SOH     = 1
STX     = 2
CTRLC   = 3
EOT     = 4
ACK     = 6
NAK     = 21
CAN     = 24
CTRLZ   = 26
TENTHS  = 256           ; a wait of n tenths of a second is TENTHS-n

; ============================================================
;  Macros
; ============================================================

; ---- A = the byte that a pointer points at: GET X's low half
        MACRO GET
        LDA \1+
        LMPA
        ENDM
; ---- store SDT where a pointer points: PUT its low half. SCR says how
        MACRO PUT
        LDA \1+1
        LML \1,#>SCR
        STA M+
        LDA SDT
        LML \1,#>SCR
        LMH M+
        STA M+
        ENDM

; ---- The next instruction, if PC is still at byte 0: 9 steps. An instruction is at a multiple of 4, so PC goes over the end of a page only here
        MACRO NEXT
        LDA #4
        ADDS PCL
        LMPD JNC
        JMP NEXTC
        ENDM

; ---- The next instruction, if PC is at byte 3: 6 steps
        MACRO NEXT3
        NXD PCL
        JMP NEXTP
        ENDM

; ---- Byte 1 to a cell: 4 steps
        MACRO GET1
        LDA M+
        STA \1
        ENDM

; ---- A = byte 2. PC stays: 8 steps. (An instruction's PCL has its two lowest bits off, so OR adds)
        MACRO GET2
        LDA PCL+
        OR  #2
        LMPA
        ENDM

; ---- A = byte 2, and PC is there too, so that NXA PCL brings byte 3: 9 steps
        MACRO GET2P
        LDA #2
        ADDS PCL
        LMPA
        ENDM

; ---- All three: 23 steps, and PC is at byte 3
        MACRO GETALL
        GET1 RA
        GET2P
        STA RB
        NXA PCL
        STA RD
        ENDM

; ---- All four bytes: rd = rs1 \1 rs2, with \2 for the bytes that take the carry of the one before. 57 steps
        MACRO DO3
        LML RA
        LDA M+
        LML RB
        \1  M+
        LML RD
        STA M+
        LML RA,#>P1
        LDA M+
        LML RB,#>P1
        \2  M+
        LML RD,#>P1
        STA M+
        LML RA,#>P2
        LDA M+
        LML RB,#>P2
        \2  M+
        LML RD,#>P2
        STA M+
        LML RA,#>P3
        LDA M+
        LML RB,#>P3
        \2  M+
        LML RD,#>P3
        STA M+
        ENDM

; ---- rd = rd \1 rs. The answer goes back to where MAR is, which saves pointing at it again. 42 steps
        MACRO DO2
        LML RA
        LDA M+
        LML RD
        \1  M+
        LML RA,#>P1
        LDA M+
        LML RD,#>P1
        \2  M+
        LML RA,#>P2
        LDA M+
        LML RD,#>P2
        \2  M+
        LML RA,#>P3
        LDA M+
        LML RD,#>P3
        \2  M+
        ENDM

; ---- The carry on if rs1 < rs2, as numbers without a sign. 38 steps without the last byte's
        MACRO LESS3
        LML RA
        LDA M+
        LML RB
        SUB M+
        LML RA,#>P1
        LDA M+
        LML RB,#>P1
        SBB M+
        LML RA,#>P2
        LDA M+
        LML RB,#>P2
        SBB M+
        ENDM
        MACRO LESSU
        LESS3
        LML RA,#>P3
        LDA M+
        LML RB,#>P3
        SBB M+
        ENDM
; ---- The same, as numbers with a sign. With the top bits turned round, the negative ones come before the others. (XOR leaves the carry alone)
        MACRO LESSS
        LESS3
        LML RB,#>P3
        LDA M+
        XOR #$80
        STA T0
        LML RA,#>P3
        LDA M+
        XOR #$80
        SBB T0
        ENDM

; ---- rd = 0 or 1, by the carry
        MACRO SETC
        LDA #0
        ADC #0
        LML RD
        STA M+
        ZERO123
        ENDM
; ---- bytes 1 to 3 of rd = 0: 15 steps
        MACRO ZERO123
        LML RD,#>P1
        STI #0
        LML RD,#>P2
        STI #0
        LML RD,#>P3
        STI #0
        ENDM
; ---- bytes 1 to 3 of rd = A: 15 steps
        MACRO FILL123
        LML RD,#>P1
        STA M+
        LML RD,#>P2
        STA M+
        LML RD,#>P3
        STA M+
        ENDM

; ---- rs1 to T, and T to rd: 27 steps each
        MACRO TAKET
        LML RA
        LDA M+
        STA T0
        LML RA,#>P1
        LDA M+
        STA T1
        LML RA,#>P2
        LDA M+
        STA T2
        LML RA,#>P3
        LDA M+
        STA T3
        ENDM
        MACRO PUTT
        LDA T0
        LML RD
        STA M+
        LDA T1
        LML RD,#>P1
        STA M+
        LDA T2
        LML RD,#>P2
        STA M+
        LDA T3
        LML RD,#>P3
        STA M+
        ENDM
; ---- T one bit to the left, 20 steps, and Q with the carry from it, 20 steps
        MACRO TLEFT
        LDA T0
        ADDS T0
        LDA T1
        ADCS T1
        LDA T2
        ADCS T2
        LDA T3
        ADCS T3
        ENDM
        MACRO QLEFT
        LDA Q0
        ADCS Q0
        LDA Q1
        ADCS Q1
        LDA Q2
        ADCS Q2
        LDA Q3
        ADCS Q3
        ENDM
; ---- T one bit to the right, with the carry coming in at the top: 24 steps
        MACRO TRIGHT
        LDA T3
        SHR A
        STA T3
        LDA T2
        SHR A
        STA T2
        LDA T1
        SHR A
        STA T1
        LDA T0
        SHR A
        STA T0
        ENDM

; ============================================================
;  Where the machine starts
; ============================================================
        LDA #$83                ; UART: 115,200 baud, 8 bits, no parity, FIFOs, and flow control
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
        INCLUDE ../../shared/clean.asm  ; a clean screen
        JMP POWER

; ---- PC went on to the next page
        LOOSE
NEXTC:  INC PCH
NEXTP:  LDA PCL+                ; (NXD has moved all of PC already)
        LMPD

        PLACE
ILL:    JMP BADOP1              ; whatever is no instruction of RV32IM, and EBREAK
        PLACE
ENV:    JMP ECALL               ; the program wants something: system.asm
        PLACE
NOP:    NEXT                    ; FENCE, and whatever has x0 as its rd

; ============================================================
;  SUMS
; ============================================================

; ---- rs1, rs2, rd
        PLACE
ADD3:   GETALL
ADDB:   DO3 ADD,ADC
        NEXT3
        PLACE
SUB3:   GETALL
        DO3 SUB,SBB
        NEXT3
        PLACE
XOR3:   GETALL
XORB:   DO3 XOR,XOR
        NEXT3
        PLACE
OR3:    GETALL
ORB:    DO3 OR,OR
        NEXT3
        PLACE
AND3:   GETALL
ANDB:   DO3 AND,AND
        NEXT3

; ---- rd = rd + rs:  rd, rs
        MACRO GETRDRS
        GET1 RD
        GET2
        STA RA
        ENDM
        PLACE
ADD2:   GETRDRS
        DO2 ADDS,ADCS
        NEXT
        PLACE
XOR2:   GETRDRS
        DO2 XORS,XORS
        NEXT
        PLACE
OR2:    GETRDRS
        DO2 ORS,ORS
        NEXT
; ---- rd = rs - rd. SUBS is that way round: the answer goes to where the number stood that was taken away
        PLACE
RSUB2:  GETRDRS
        DO2 SUBS,SBBS
        NEXT

; ---- is it less?  rs1, rs2, rd
        PLACE
SLT3:   GETALL
SLTB:   LESSS
        SETC
        NEXT3
        PLACE
SLTU3:  GETALL
SLTUB:  LESSU
        SETC
        NEXT3

; ---- rd = rs:  rd, rs
        PLACE
MV:     GETRDRS
        LML RA
        LDA M+
        LML RD
        STA M+
        LML RA,#>P1
        LDA M+
        LML RD,#>P1
        STA M+
        LML RA,#>P2
        LDA M+
        LML RD,#>P2
        STA M+
        LML RA,#>P3
        LDA M+
        LML RD,#>P3
        STA M+
        NEXT

; ---- rd = rd + n, with n from 1 to 255:  rd, n.  28 steps, if the low byte does not go over: then the other three stay as they are
        PLACE
INCR:   GET1 RD
        GET2
        LML RD
        ADDS M+
        JC  INCR1
INCR9:  NEXT
        LOOSE
INCR1:  LML RD,#>P1
        INC M+
        JNZ INCR9
        LML RD,#>P2
        INC M+
        JNZ INCR9
        LML RD,#>P3
        INC M+
        JMP INCR9

; ---- rd = rd - n, with n from 1 to 256:  rd, the low byte of -n.  A carry says that the low byte had enough
        PLACE
DECR:   GET1 RD
        GET2
        LML RD
        ADDS M+
        JNC DECR1
DECR9:  NEXT
        LOOSE
DECR1:  LML RD,#>P1
        LDA #$FF
        ADDS M+
        JC  DECR9
        LML RD,#>P2
        LDA #$FF
        ADDS M+
        JC  DECR9
        LML RD,#>P3
        LDA #$FF
        ADDS M+
        JMP DECR9

; ---- rd = rs + n:  rs, rd, n.  \1 is bytes 1 to 3 of n: 0 for 1 to 255, $FF for -256 to -1
        MACRO ADDN
        GET1 RA
        GET2P
        STA RD
        NXA PCL
        LML RA
        ADD M+
        LML RD
        STA M+
        LML RA,#>P1
        LDA M+
        ADC #\1
        LML RD,#>P1
        STA M+
        LML RA,#>P2
        LDA M+
        ADC #\1
        LML RD,#>P2
        STA M+
        LML RA,#>P3
        LDA M+
        ADC #\1
        LML RD,#>P3
        STA M+
        NEXT3
        ENDM
        PLACE
ADDP:   ADDN 0
        PLACE
ADDM:   ADDN $FF

; ---- rd = rd AND n, 0 to 255:  rd, n
        PLACE
ANDR:   GET1 RD
        GET2
        LML RD
        AND M+
        LML RD
        STA M+
        ZERO123
        NEXT
; ---- rd = rs AND n:  rs, n, rd
        PLACE
ANDN:   GET1 RA
        GET2P
        LML RA
        AND M+
        STA T0
        NXA PCL
        STA RD
        LDA T0
        LML RD
        STA M+
        ZERO123
        NEXT3

; ---- rd = NOT rs:  rd, rs
        PLACE
NOTR:   GETRDRS
        LML RA
        LDA M+
        XOR #$FF
        LML RD
        STA M+
        LML RA,#>P1
        LDA M+
        XOR #$FF
        LML RD,#>P1
        STA M+
        LML RA,#>P2
        LDA M+
        XOR #$FF
        LML RD,#>P2
        STA M+
        LML RA,#>P3
        LDA M+
        XOR #$FF
        LML RD,#>P3
        STA M+
        NEXT

; ---- A number of 12 bits that fits none of the above:  rs and the number's bits 9 to 11 above it, its low byte, rd and its bit 8 on top.
;      It goes into the 33rd register, and the rest is the same as with rs2
        MACRO GETBIG
        LDA M+
        STA HI
        AND #$1F
        OR  #X
        STA RA
        GET2P
        STA T0
        NXA PCL
        STA T1
        AND #$1F
        OR  #X
        STA RD
        LDA HI                  ; HI = bits 11 to 8, with the sign above them
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0E
        STA HI
        LDA T1
        ADD A                   ; (bit 8 to the carry)
        LDA HI
        ADC #0
        XOR #8
        SUB #8
        STA HI
        ENDM
        MACRO BIGI
        GETBIG
        LDA T0
        STA XT
        LDA HI
        LML #XT,#>P1
        STA M+
        ADD A
        LDA #0
        SBB #0                  ; (0 less the carry: 0 or $FF)
        LML #XT,#>P2
        STA M+
        LML #XT,#>P3
        STA M+
        STC RB,#XT
        JMP \1
        ENDM
        PLACE
ADDI:   BIGI ADDB
        PLACE
XORI:   BIGI XORB
        PLACE
ORI:    BIGI ORB
        PLACE
ANDI:   BIGI ANDB
        PLACE
SLTI:   BIGI SLTB
        PLACE
SLTIU:  BIGI SLTUB

; ---- rd = a number of 16 bits, and \1 above it:  rd, low byte, high byte
        MACRO LOADN
        GET1 RD
        GET2P
        LML RD
        STA M+
        NXA PCL
        LML RD,#>P1
        STA M+
        LML RD,#>P2
        STI #\1
        LML RD,#>P3
        STI #\1
        NEXT3
        ENDM
        PLACE
LI:     LOADN 0
        PLACE
LIM:    LOADN $FF

; ---- LUI: rd = a number whose lowest 12 bits are 0:  rd with bits 13 to 15 above it, byte 2, byte 3.  Bit 12 is in which of the two it is
        MACRO UPPER
        LDA M+
        STA T1
        AND #$1F
        OR  #X
        STA RD
        GET2P
        LML RD,#>P2
        STA M+
        NXA PCL
        LML RD,#>P3
        STA M+
        LDA T1
        AND #$E0
        OR  #\1
        LML RD,#>P1
        ENDM
        PLACE
LUI0:   UPPER 0
        STA M+
        LML RD
        STI #0
        NEXT3
        PLACE
LUI1:   UPPER $10
        STA M+
        LML RD
        STI #0
        NEXT3
; ---- AUIPC, if the sum is no address: the sum is there already, but for its lowest 12 bits, and those are PC's
        MACRO UPPERPC
        UPPER \1
        STA T1
        LDA PCH
        AND #$0F
        OR  T1
        LML RD,#>P1
        STA M+
        LDA PCL
        AND #$FC
        LML RD
        STA M+
        NEXT3
        ENDM
        PLACE
AUI0:   UPPERPC 0
        PLACE
AUI1:   UPPERPC $10

; ============================================================
;  SHIFTS. The common ones have a routine each. To shift in a register's pages takes 12 steps a byte, and in T 5 or 6, but to take it there and back
;  costs 54. So one bit is done in place. For more, the first bit is done on the way to T, and the last on the way back
; ============================================================

; ---- rd = rs * 2, in place
        MACRO LEFT1
        LML RA
        LDA M+
        ADD A
        LML RD
        STA M+
        LML RA,#>P1
        LDA M+
        ADC A
        LML RD,#>P1
        STA M+
        LML RA,#>P2
        LDA M+
        ADC A
        LML RD,#>P2
        STA M+
        LML RA,#>P3
        LDA M+
        ADC A
        LML RD,#>P3
        STA M+
        ENDM
        MACRO LEFTIN            ; T = rs * 2
        LML RA
        LDA M+
        ADD A
        STA T0
        LML RA,#>P1
        LDA M+
        ADC A
        STA T1
        LML RA,#>P2
        LDA M+
        ADC A
        STA T2
        LML RA,#>P3
        LDA M+
        ADC A
        STA T3
        ENDM
        MACRO LEFTOUT           ; rd = T * 2
        LDA T0
        ADD A
        LML RD
        STA M+
        LDA T1
        ADC A
        LML RD,#>P1
        STA M+
        LDA T2
        ADC A
        LML RD,#>P2
        STA M+
        LDA T3
        ADC A
        LML RD,#>P3
        STA M+
        ENDM
; ---- the same to the right, from the top down. What the carry is at the start comes in at the top
        MACRO RIGHT1
        LML RA,#>P3
        LDA M+
        SHR A
        LML RD,#>P3
        STA M+
        LML RA,#>P2
        LDA M+
        SHR A
        LML RD,#>P2
        STA M+
        LML RA,#>P1
        LDA M+
        SHR A
        LML RD,#>P1
        STA M+
        LML RA
        LDA M+
        SHR A
        LML RD
        STA M+
        ENDM
        MACRO RIGHTIN
        LML RA,#>P3
        LDA M+
        SHR A
        STA T3
        LML RA,#>P2
        LDA M+
        SHR A
        STA T2
        LML RA,#>P1
        LDA M+
        SHR A
        STA T1
        LML RA
        LDA M+
        SHR A
        STA T0
        ENDM
        MACRO RIGHTOUT
        LDA T3
        SHR A
        LML RD,#>P3
        STA M+
        LDA T2
        SHR A
        LML RD,#>P2
        STA M+
        LDA T1
        SHR A
        LML RD,#>P1
        STA M+
        LDA T0
        SHR A
        LML RD
        STA M+
        ENDM
; ---- carry = 0, and carry = the sign of rs or of T
        MACRO CARRY0
        ADD #0                  ; (whatever A is)
        ENDM
        MACRO SIGNRS
        LML RA,#>P3
        LDA M+
        ADD A
        ENDM
        MACRO SIGNT
        LDA T3
        ADD A
        ENDM

; ---- only rd:  rd
        MACRO GETSAME
        LDA M+
        STA RD
        STA RA
        ENDM

        PLACE
SL1S:   GET1 RA
        LML RA                  ; (the same as LEFT1, but with one pointer)
        LDA M+
        ADD A
        LML RA
        STA M+
        LML RA,#>P1
        LDA M+
        ADC A
        LML RA,#>P1
        STA M+
        LML RA,#>P2
        LDA M+
        ADC A
        LML RA,#>P2
        STA M+
        LML RA,#>P3
        LDA M+
        ADC A
        LML RA,#>P3
        STA M+
        NEXT
        PLACE
SL2S:   GETSAME
        LEFTIN
        LEFTOUT
        NEXT
; ---- rd, rs
        PLACE
SL1:    GETRDRS
        LEFT1
        NEXT
        PLACE
SL2:    GETRDRS
        LEFTIN
        LEFTOUT
        NEXT
        PLACE
SL3:    GETRDRS
        LEFTIN
        TLEFT
        LEFTOUT
        NEXT
        PLACE
SL4:    GETRDRS
        LEFTIN
        TLEFT
        TLEFT
        LEFTOUT
        NEXT
        PLACE
SR1:    GETRDRS
        CARRY0
        RIGHT1
        NEXT
        PLACE
SR2:    GETRDRS
        CARRY0
        RIGHTIN
        CARRY0
        RIGHTOUT
        NEXT
        PLACE
SR3:    GETRDRS
        CARRY0
        RIGHTIN
        CARRY0
        TRIGHT
        CARRY0
        RIGHTOUT
        NEXT
        PLACE
SR4:    GETRDRS
        CARRY0
        RIGHTIN
        CARRY0
        TRIGHT
        CARRY0
        TRIGHT
        CARRY0
        RIGHTOUT
        NEXT
        PLACE
SA1:    GETRDRS
        SIGNRS
        RIGHT1
        NEXT
        PLACE
SA2:    GETRDRS
        SIGNRS
        RIGHTIN
        SIGNT
        RIGHTOUT
        NEXT
        PLACE
SA3:    GETRDRS
        SIGNRS
        RIGHTIN
        SIGNT
        TRIGHT
        SIGNT
        RIGHTOUT
        NEXT

; ---- by 24 to the left: byte 0 to byte 3, and 0 below it. (The highest first, for rd may be rs)
        PLACE
SL24:   GETRDRS
        LML RA
        LDA M+
        LML RD,#>P3
        STA M+
        LML RD
        STI #0
        LML RD,#>P1
        STI #0
        LML RD,#>P2
        STI #0
        NEXT
        PLACE
SR24:   GETRDRS
        LML RA,#>P3
        LDA M+
        LML RD
        STA M+
        ZERO123
        NEXT
        PLACE
SA24:   GETRDRS
        LML RA,#>P3
        LDA M+
        LML RD
        STA M+
        ADD A
        LDA #0
        SBB #0
        FILL123
        NEXT
        PLACE
SL16:   GETRDRS
        LML RA,#>P1
        LDA M+
        LML RD,#>P3
        STA M+
        LML RA
        LDA M+
        LML RD,#>P2
        STA M+
        LML RD
        STI #0
        LML RD,#>P1
        STI #0
        NEXT
        PLACE
SR16:   GETRDRS
        LML RA,#>P2
        LDA M+
        LML RD
        STA M+
        LML RA,#>P3
        LDA M+
        LML RD,#>P1
        STA M+
        LML RD,#>P2
        STI #0
        LML RD,#>P3
        STI #0
        NEXT
        PLACE
SA16:   GETRDRS
        LML RA,#>P2
        LDA M+
        LML RD
        STA M+
        LML RA,#>P3
        LDA M+
        LML RD,#>P1
        STA M+
        ADD A
        LDA #0
        SBB #0
        LML RD,#>P2
        STA M+
        LML RD,#>P3
        STA M+
        NEXT
        PLACE
SL8:    GETRDRS
        LML RA,#>P2
        LDA M+
        LML RD,#>P3
        STA M+
        LML RA,#>P1
        LDA M+
        LML RD,#>P2
        STA M+
        LML RA
        LDA M+
        LML RD,#>P1
        STA M+
        LML RD
        STI #0
        NEXT
        PLACE
SR8:    GETRDRS
        LML RA,#>P1
        LDA M+
        LML RD
        STA M+
        LML RA,#>P2
        LDA M+
        LML RD,#>P1
        STA M+
        LML RA,#>P3
        LDA M+
        LML RD,#>P2
        STA M+
        LML RD,#>P3
        STI #0
        NEXT
; ---- by 31 to the right: the sign, as 0 or 1, and as 0 or -1
        PLACE
SR31:   GETRDRS
        SIGNRS
        SETC
        NEXT
        PLACE
SA31:   GETRDRS
        SIGNRS
        LDA #0
        SBB #0
        LML RD
        STA M+
        FILL123
        NEXT

; ---- any other, and by a register. 8 at a time is moving bytes, and then bit by bit
        MACRO SHIFTN            ; rs, the number, rd
        GET1 RA
        GET2P
        STA N
        NXA PCL
        STA RD
        ENDM
        MACRO SHIFTR            ; rs1, rs2, rd
        GETALL
        LML RB
        LDA M+
        AND #31
        STA N
        ENDM
        PLACE
SLLI:   SHIFTN
        JMP SLLB
        PLACE
SRLI:   SHIFTN
        JMP SRLB
        PLACE
SRAI:   SHIFTN
        JMP SRAB
        PLACE
SRL3:   SHIFTR
SRLB:   TAKET
        STC SG,#0
        JMP SRB
        PLACE
SRA3:   SHIFTR
SRAB:   TAKET
        SIGNT
        LDA #0
        SBB #0
        STA SG
        JMP SRB
        PLACE
SLL3:   SHIFTR
SLLB:   TAKET
SLL8:   LDA N
        SUB #8
        JC  SLLF
        STA N
        LDA T2
        STA T3
        LDA T1
        STA T2
        LDA T0
        STA T1
        STC T0,#0
        JMP SLL8
SLLF:   ADD #8                  ; 0 to 7 are left
        JZ  PUTEND
        SUB #5
        JNC SLLFAR
        ADD #5
        STA N
SLLG:   TLEFT
        DEC N
        JNZ SLLG
        JMP PUTEND
; ---- By 5, 6 or 7 to the left: that is by 8, which is taking each byte for the one above it, and then by 3, 2 or 1 to the right. Q0 is the byte
;      that comes in below T. (What comes in at the top of T3 is anything, but T3 is not used in the end)
        LOOSE
SLLFAR: XOR #3                  ; A was 0, 1 or 2
        STA N
        STC Q0,#0
SLLH:   TRIGHT
        LDA Q0
        SHR A
        STA Q0
        DEC N
        JNZ SLLH
        LDA Q0
        LML RD
        STA M+
        LDA T0
        LML RD,#>P1
        STA M+
        LDA T1
        LML RD,#>P2
        STA M+
        LDA T2
        LML RD,#>P3
        STA M+
        NEXT3

        LOOSE
SRB:    LDA N
        SUB #8
        JC  SRF
        STA N
        LDA T1
        STA T0
        LDA T2
        STA T1
        LDA T3
        STA T2
        LDA SG
        STA T3
        JMP SRB
SRF:    ADD #8
        JZ  PUTEND
        STA N
SRG:    LDA SG
        ADD A
        TRIGHT
        DEC N
        JNZ SRG
PUTEND: PUTT
        NEXT3

; ============================================================
;  JUMPS. A target in the same page as the jump is one byte, and that is what most are. For the others the whole address is there
; ============================================================

; ---- HAS A KEY BEEN PRESSED? Each jump looks, for it could be Ctrl-C, and a program that hangs goes round by jumps. Bit 0 of LSR says that the UART has a character.
;      It goes into the carry, and nothing on the way to the next instruction changes that: so LMPD JNC jumps if there is none, and if there is one it does not,
;      and what stands behind it is done. The look takes 5 steps. (Calls and returns do not look: no program goes round by those alone)
        MACRO LOOK
        LDA LSR
        SHR A
        ENDM
        MACRO LOOKED
        LMPD JNC
        JMP KEYJ
        ENDM

; ---- go to byte 3, in this page: 19 steps
        MACRO GOTO
        LOOK
        LDA PCL+
        OR  #3
        LMPA
        STA PCL+
        LOOKED
        ENDM

; ---- The six that compare rs1 and rs2.  Near: rs1, rs2, the target's low byte
        MACRO GETAB
        GET1 RA
        GET2
        STA RB
        ENDM
; ---- Far: the target's high byte is in what is left over in the three: its bits 5 to 7 above rs1, 2 to 4 above rs2, and 0 and 1 in the low byte
        MACRO GETABF
        LDA M+
        STA Q0
        AND #$1F
        OR  #X
        STA RA
        GET2
        STA Q1
        AND #$1F
        OR  #X
        STA RB
        ENDM
        LOOSE
FAR:    LDA PCL+
        OR  #3
        LMPA
        STA Q2
        AND #3
        STA Q3
        LDA Q1
        SHR A
        SHR A
        SHR A
        AND #$1C
        ORS Q3
        LDA Q0
        AND #$E0
        OR  Q3
        STA PCH
        LOOK
        LDA Q2
        AND #$FC
        STA PCL+
        LOOKED

; ---- rs1 = rs2? \1 is where to go if not, and it goes on here if they are the same
        MACRO SAME
        LML RB
        LDA M+
        LML RA
        XOR M+
        JNZ \1
        LML RA,#>P1
        LDA M+
        LML RB,#>P1
        XOR M+
        JNZ \1
        LML RA,#>P2
        LDA M+
        LML RB,#>P2
        XOR M+
        JNZ \1
        LML RA,#>P3
        LDA M+
        LML RB,#>P3
        XOR M+
        JNZ \1
        ENDM
        PLACE
BNE:    GETAB
        SAME BNE1
        NEXT
BNE1:   GOTO
        PLACE
BEQ:    GETAB
        SAME BEQ1
        GOTO
BEQ1:   NEXT
        PLACE
BLT:    GETAB
        LESSS
        JNC BLT1
        GOTO
BLT1:   NEXT
        PLACE
BGE:    GETAB
        LESSS
        JC  BGE1
        GOTO
BGE1:   NEXT
        PLACE
BLTU:   GETAB
        LESSU
        JNC BLTU1
        GOTO
BLTU1:  NEXT
        PLACE
BGEU:   GETAB
        LESSU
        JC  BGEU1
        GOTO
BGEU1:  NEXT
        PLACE
BNEF:   GETABF
        SAME FAR
        NEXT
        PLACE
BEQF:   GETABF
        SAME BEQF1
        JMP FAR
BEQF1:  NEXT
        PLACE
BLTF:   GETABF
        LESSS
        JC  FAR
        NEXT
        PLACE
BGEF:   GETABF
        LESSS
        JNC FAR
        NEXT
        PLACE
BLTUF:  GETABF
        LESSU
        JC  FAR
        NEXT
        PLACE
BGEUF:  GETABF
        LESSU
        JNC FAR
        NEXT

; ---- The four that compare with 0.  Near: rs, -, the low byte.  Far: rs, low byte, high byte
        LOOSE
FARZ:   GET2P
        STA Q0
        NXA PCL
        STA PCH
        LOOK
        LDA Q0
        STA PCL+
        LOOKED
        MACRO ISZERO
        GET1 RA
        LML RA
        LDA M+
        JNZ \1
        LML RA,#>P1
        LDA M+
        JNZ \1
        LML RA,#>P2
        LDA M+
        JNZ \1
        LML RA,#>P3
        LDA M+
        JNZ \1
        ENDM
        MACRO SIGN
        LDA M+
        LML A,#>P3
        LDA M+
        ENDM
        PLACE
BNEZ:   ISZERO BNEZ1
        NEXT
BNEZ1:  GOTO
        PLACE
BEQZ:   ISZERO BEQZ1
        GOTO
BEQZ1:  NEXT
        PLACE
BLTZ:   SIGN
        JNN BLTZ1
        GOTO
BLTZ1:  NEXT
        PLACE
BGEZ:   SIGN
        JN  BGEZ1
        GOTO
BGEZ1:  NEXT
        PLACE
BNEZF:  ISZERO FARZ
        NEXT
        PLACE
BEQZF:  ISZERO BEQZF1
        JMP FARZ
BEQZF1: NEXT
        PLACE
BLTZF:  SIGN
        JN  FARZ
        NEXT
        PLACE
BGEZF:  SIGN
        JNN FARZ
        NEXT

; ---- JAL with no way back:  low byte, high byte
        PLACE
J:      GET1 Q0
        GET2
        STA PCH
        LOOK
        LDA Q0
        STA PCL+
        LOOKED

; ---- bytes 2 and 3 of x1 = 0
        MACRO RA23
        LML #X1,#>P2
        STI #0
        LML #X1,#>P3
        STI #0
        ENDM
; ---- JAL with the way back in x1:  the target's low byte, its high byte, the low byte of the way back
        PLACE
CALLR:  GET1 Q0
        GET2P
        STA Q1
        NXA PCL
        STA X1
        JZ  CALLP
        LDA PCH
CALL2:  LML #X1,#>P1
        STA M+
        RA23
        LDA Q1
        STA PCH
        LDA Q0
        STA PCL+
        LMPD
        LOOSE
CALLP:  LDA PCH                 ; the way back is in the next page
        ADD #1
        JMP CALL2
; ---- and in any register:  rd, low byte, high byte
        PLACE
JALR3:  GET1 RD
        GET2P
        STA Q0
        NXA PCL
        STA Q1
        JMP LINK

; ---- rd = PC + 4, with PC at byte 3, and then to Q0 and Q1. (PC + 1 is the next instruction)
        LOOSE
LINK:   LDA PCL
        ADD #1
        LML RD
        STA M+
        LDA PCH
        ADC #0
        LML RD,#>P1
        STA M+
        LML RD,#>P2
        STI #0
        LML RD,#>P3
        STI #0
        LDA Q1
        STA PCH
        LDA Q0
        STA PCL+
        LMPD

; ---- RET: to x1
        PLACE
RETR:   LML #X1,#>P2
        LDA M+
        LML #X1,#>P3
        OR  M+
        JNZ BADRET
        LDA X1
        STA PCL
        AND #3
        JNZ BADRET
        LML #X1,#>P1
        LDA M+
        STA PCH
        SUB CODEP
        JNC BADRET
        LDA PCL+
        LMPD
; ---- The address in the register at RA to Q1 and Q0, if code can be there. If it is no multiple of 4, or behind the code, or has something in its upper
;      half, it can't
        MACRO THROUGH
        LML RA,#>P2
        LDA M+
        LML RA,#>P3
        OR  M+
        JNZ BADJMP
        LML RA,#>P1
        LDA M+
        STA Q1
        SUB CODEP
        JNC BADJMP
        LML RA
        LDA M+
        STA Q0
        AND #3
        JNZ BADJMP
        ENDM
; ---- JALR through a register, with nothing added, and no way back:  rs
        PLACE
JR:     GET1 RA
        THROUGH
        LDA Q1
        STA PCH
        LDA Q0
        STA PCL+
        LMPD
; ---- and with the way back in x1:  rs
        PLACE
CALLRS: GET1 RA
        THROUGH
        LDA PCL
        ADD #4
        STA X1
        LDA PCH
        ADC #0
        LML #X1,#>P1
        STA M+
        RA23
        LDA Q1
        STA PCH
        LDA Q0
        STA PCL+
        LMPD
; ---- any JALR:  as GETBIG has it. The sum goes to the 33rd register. Its bit 0 does not count
        PLACE
JALRN:  GETBIG
        LDA HI
        ADD A
        LDA #0
        SBB #0
        STA SG                  ; the number's bytes 2 and 3
        LML RA
        LDA M+
        ADD T0
        AND #$FE                ; (the carry stays)
        STA XT
        LML RA,#>P1
        LDA M+
        ADC HI
        LML #XT,#>P1
        STA M+
        LML RA,#>P2
        LDA M+
        ADC SG
        LML #XT,#>P2
        STA M+
        LML RA,#>P3
        LDA M+
        ADC SG
        LML #XT,#>P3
        STA M+
        STC RA,#XT
        THROUGH
        LDA RD
        XOR #X
        JNZ LINK                ; x0 stays 0
        LDA Q1
        STA PCH
        LDA Q0
        STA PCL+
        LMPD

; ============================================================
;  LOADS AND STORES. The address is rs1 and a number, and its upper 16 bits are not looked at: there is no memory for them. Nor does anything here look whether the
;  address is one of the program's own. That would take 16 steps of each load and store, 6% of the speed. tools/rvcc.py --run does it on the PC, before the program comes here
; ============================================================

; ---- AL and AH = the address, for a number from 0 to 255, \1 = 0, or from -256 to -1, \1 = $FF:  rs1, the number, and then rd or rs2.  PC is at byte 2
        MACRO ADDRESS
        GET1 RA
        GET2P
        LML RA
        ADD M+
        STA AL
        LML RA,#>P1
        LDA M+
        ADC #\1
        STA AH
        ENDM
; ---- the same for any number, as GETBIG has it. RD is the third register already, and PC at byte 3
        MACRO ADDRESSB
        GETBIG
        LML RA
        LDA M+
        ADD T0
        STA AL
        LML RA,#>P1
        LDA M+
        ADC HI
        STA AH
        ENDM
; ---- byte 3 is a register
        MACRO THIRD
        NXA PCL
        STA RD
        ENDM

        MACRO LWB               ; four bytes, one after the other
        LDA AL+
        LMPA
        LML RD
        STA M+
        NXA AL
        LML RD,#>P1
        STA M+
        NXA AL
        LML RD,#>P2
        STA M+
        NXA AL
        LML RD,#>P3
        STA M+
        NEXT3
        ENDM
        MACRO LBUB
        LDA AL+
        LMPA
        LML RD
        STA M+
        ZERO123
        NEXT3
        ENDM
        PLACE
LWP:    ADDRESS 0
        THIRD
LWB1:   LWB
        PLACE
LWM:    ADDRESS $FF
        THIRD
        LWB
        PLACE
LWN:    ADDRESSB
        JMP LWB1
        PLACE
LBUP:   ADDRESS 0
        THIRD
LBUB1:  LBUB
        PLACE
LBUM:   ADDRESS $FF
        THIRD
        LBUB
        PLACE
LBUN:   ADDRESSB
        JMP LBUB1
        PLACE
LBP:    ADDRESS 0
        THIRD
LBB1:   LDA AL+
        LMPA
        LML RD
        STA M+
        ADD A                   ; the sign to the carry, and 0 less the carry is 0 or $FF
        LDA #0
        SBB #0
        FILL123
        NEXT3
        PLACE
LBN:    ADDRESSB
        JMP LBB1
        PLACE
LHP:    ADDRESS 0
        THIRD
LHB1:   LDA AL+
        LMPA
        LML RD
        STA M+
        NXA AL
        LML RD,#>P1
        STA M+
        ADD A
        LDA #0
        SBB #0
        LML RD,#>P2
        STA M+
        LML RD,#>P3
        STA M+
        NEXT3
        PLACE
LHN:    ADDRESSB
        JMP LHB1
        PLACE
LHUP:   ADDRESS 0
        THIRD
LHUB1:  LDA AL+
        LMPA
        LML RD
        STA M+
        NXA AL
        LML RD,#>P1
        STA M+
        LML RD,#>P2
        STI #0
        LML RD,#>P3
        STI #0
        NEXT3
        PLACE
LHUN:   ADDRESSB
        JMP LHUB1

; ---- A store. AH is planted in SCR, at AL. Then A can be stored at the address: see SCR
        MACRO PLANT
        LML AL,#>SCR
        STA M+
        ENDM
        MACRO STORE
        LML AL,#>SCR
        LMH M+
        STA M+
        ENDM
        MACRO SBB_
        LDA AH
        PLANT
        LML RD
        LDA M+
        STORE
        NEXT3
        ENDM
        PLACE
SBP:    ADDRESS 0
        THIRD
SBB1:   SBB_
        PLACE
SBM:    ADDRESS $FF
        THIRD
        SBB_
        PLACE
SBN:    ADDRESSB
        JMP SBB1

; ---- Two or four bytes. If all of them are in one page, their high byte is planted for all of them at once. If not, which is only when the address is no multiple
;      of 2 or 4, each byte goes by itself
        MACRO SWB
        LDA AL
        ADD #3
        JC  SWSLOW
        LDA AH
        LML AL,#>SCR
        STA M+
        STA M+
        STA M+
        STA M+
        LML RD
        LDA M+
        STORE
        INC AL
        LML RD,#>P1
        LDA M+
        STORE
        INC AL
        LML RD,#>P2
        LDA M+
        STORE
        INC AL
        LML RD,#>P3
        LDA M+
        STORE
        NEXT3
        ENDM
        PLACE
SWP:    ADDRESS 0
        THIRD
SWB1:   SWB
        PLACE
SWM:    ADDRESS $FF
        THIRD
        SWB
        PLACE
SWN:    ADDRESSB
        JMP SWB1
        PLACE
SHP:    ADDRESS 0
        THIRD
SHB1:   LDA AH
        PLANT
        LML RD
        LDA M+
        STORE
        LML RD,#>P1
        LDA M+
        STA T0
        JMP ONEMORE
        PLACE
SHN:    ADDRESSB
        JMP SHB1

; ---- T0 to the next byte, and on to the next instruction
        LOOSE
ONEMORE: CALL PUTNEXT
        NEXT3
        LOOSE
PUTNEXT: NXA AL                 ; (for what it does to AL and AH)
        LDA AH
        PLANT
        LDA T0
        STORE
        RET PUTNEXT
        LOOSE
SWSLOW: LDA AH
        PLANT
        LML RD
        LDA M+
        STORE
        LML RD,#>P1
        LDA M+
        STA T0
        CALL PUTNEXT
        LML RD,#>P2
        LDA M+
        STA T0
        CALL PUTNEXT
        LML RD,#>P3
        LDA M+
        STA T0
        JMP ONEMORE

; ============================================================
;  MULTIPLY
; ============================================================

; ---- MUL:  rs1, rs2, rd.  T is rs1, and goes one to the left for each bit of rs2. Q is the sum. A byte of rs2 that is 0 takes no time, and what is left of a byte
;      is looked at after each bit: so a small number is quick. If rs2 is the longer one of the two they change places.
;      For the second byte of rs2 T begins 8 bits further up, and so on: then its lower bytes are 0, and the sum's lower bytes are ready
        PLACE
MUL3:   GETALL
        LML RB,#>P2
        LDA M+
        LML RB,#>P3
        OR  M+
        JZ  MUL1
        LDA RA                  ; rs2 is long, or below 0: change them
        STA N
        LDA RB
        STA RA
        LDA N
        STA RB
MUL1:   STC Q0,#0
        STC Q1,#0
        STC Q2,#0
        STC Q3,#0
        LML RB
        LDA M+
        JZ  MUL8
        STA N
        TAKET
MULA:   LDA N
        ADD #0                  ; (the carry off, for it comes in at the top)
        SHR A
        STA N
        JNC MULB
        LDA T0
        ADDS Q0
        LDA T1
        ADCS Q1
        LDA T2
        ADCS Q2
        LDA T3
        ADCS Q3
        LDA N
MULB:   JZ  MUL8
        TLEFT
        JMP MULA
MUL8:   LML RB,#>P1
        LDA M+
        JZ  MUL16
        STA N
        LML RA
        LDA M+
        STA T1
        LML RA,#>P1
        LDA M+
        STA T2
        LML RA,#>P2
        LDA M+
        STA T3
MULC:   LDA N
        ADD #0
        SHR A
        STA N
        JNC MULD
        LDA T1
        ADDS Q1
        LDA T2
        ADCS Q2
        LDA T3
        ADCS Q3
        LDA N
MULD:   JZ  MUL16
        LDA T1
        ADDS T1
        LDA T2
        ADCS T2
        LDA T3
        ADCS T3
        JMP MULC
MUL16:  LML RB,#>P2
        LDA M+
        JZ  MUL24
        STA N
        LML RA
        LDA M+
        STA T2
        LML RA,#>P1
        LDA M+
        STA T3
MULE:   LDA N
        ADD #0
        SHR A
        STA N
        JNC MULF
        LDA T2
        ADDS Q2
        LDA T3
        ADCS Q3
        LDA N
MULF:   JZ  MUL24
        LDA T2
        ADDS T2
        LDA T3
        ADCS T3
        JMP MULE
MUL24:  LML RB,#>P3
        LDA M+
        JZ  PUTQ
        STA N
        LML RA
        LDA M+
        STA T3
MULG:   LDA N
        ADD #0
        SHR A
        STA N
        JNC MULH_
        LDA T3
        ADDS Q3
        LDA N
MULH_:  JZ  PUTQ
        LDA T3
        ADDS T3
        JMP MULG

; ---- rd = Q
        LOOSE
PUTQ:   LDA Q0
        LML RD
        STA M+
        LDA Q1
        LML RD,#>P1
        STA M+
        LDA Q2
        LML RD,#>P2
        STA M+
        LDA Q3
        LML RD,#>P3
        STA M+
        NEXT3

; ---- The upper half of the 64 bits. Q is the upper half of the sum, and it goes to the right, a bit for each of rs2's: so what falls out of it is ready, and is not
;      wanted. A byte of rs2 that is 0 moves Q by a byte. T is rs1, and N the byte of rs2
;      For a compiler this is how to divide by a constant: the number times a long constant. The number is mostly the short one, and it is quicker as rs2
        PLACE
MULHU:  GETALL
        STC SG,#0
        LML RA,#>P3
        LDA M+
        JNZ MULHG
        LDA RA                  ; its top byte is 0: change them
        STA N
        LDA RB
        STA RA
        LDA N
        STA RB
        JMP MULHG
; ---- With signs: a number below 0 counts as 2^32 more than it is, and so the upper half is too much by the other number. That is taken away at the end.
;      SG's bit 0: take rs2 away, for rs1 is below 0. Bit 1: take rs1 away
        PLACE
MULH:   GETALL
        STC SG,#0
        LML RB,#>P3
        LDA M+
        JNN MULHS
        STC SG,#2
        JMP MULHS
        PLACE
MULHSU: GETALL
        STC SG,#0
MULHS:  LML RA,#>P3
        LDA M+
        JNN MULHG
        INC SG
MULHG:  TAKET
        STC Q0,#0
        STC Q1,#0
        STC Q2,#0
        STC Q3,#0
        LML RB
        LDA M+
        CALL MHBYTE
        LML RB,#>P1
        LDA M+
        CALL MHBYTE
        LML RB,#>P2
        LDA M+
        CALL MHBYTE
        LML RB,#>P3
        LDA M+
        CALL MHBYTE
        LDA SG
        JZ  PUTQ
        AND #1
        JZ  MULHT
        LML RB
        LDA M+
        STA T0
        LML RB,#>P1
        LDA M+
        STA T1
        LML RB,#>P2
        LDA M+
        STA T2
        LML RB,#>P3
        LDA M+
        STA T3
        CALL QLESST
MULHT:  LDA SG
        AND #2
        JZ  PUTQ
        TAKET
        CALL QLESST
        JMP PUTQ
        LOOSE
QLESST: LDA Q0
        SUB T0
        STA Q0
        LDA Q1
        SBB T1
        STA Q1
        LDA Q2
        SBB T2
        STA Q2
        LDA Q3
        SBB T3
        STA Q3
        RET QLESST
; ---- eight bits of rs2, in A
        LOOSE
MHBYTE: JZ  MHNONE
        STA N
        LDA #$FF                ; a 1 is put in above the eight bits: when it falls out, they are done
        ADD A
        LDA N
        SHR A
        STA N
MH1:    JNC MH2
        LDA T0
        ADDS Q0
        LDA T1
        ADCS Q1
        LDA T2
        ADCS Q2
        LDA T3
        ADCS Q3                 ; (and the carry is the 33rd bit, which comes in at the top)
        JMP MH3
MH2:    ADD #0
MH3:    LDA Q3
        SHR A
        STA Q3
        LDA Q2
        SHR A
        STA Q2
        LDA Q1
        SHR A
        STA Q1
        LDA Q0
        SHR A
        STA Q0
        LDA N
        ADD #0
        SHR A
        STA N
        JNZ MH1
        RET MHBYTE
MHNONE: LDA Q1
        STA Q0
        LDA Q2
        STA Q1
        LDA Q3
        STA Q2
        STC Q3,#0
        RET MHBYTE

; ============================================================
;  DIVIDE, as it is done on paper, in twos: T has the number, and the answer comes in from below as the number goes out at the top, into Q, which is what is left over.
;  D is the divisor
; ============================================================
        LOOSE
TAKED:  TAKET
        LML RB
        LDA M+
        STA D0
        LML RB,#>P1
        LDA M+
        STA D1
        LML RB,#>P2
        LDA M+
        STA D2
        LML RB,#>P3
        LDA M+
        STA D3
        RET TAKED
        LOOSE
NEGT:   LDA #0
        SUB T0
        STA T0
        LDA #0
        SBB T1
        STA T1
        LDA #0
        SBB T2
        STA T2
        LDA #0
        SBB T3
        STA T3
        RET NEGT
; ---- SG says what is wanted: bit 7 the rest, bit 0 turn the quotient's sign round, bit 1 the rest's. By RISC-V's rules nothing stops when D is 0: the quotient is all ones, and the
;      rest is the number. All ones comes out by itself, and is not turned round
        PLACE
DIVU:   GETALL
        CALL TAKED
        STC SG,#0
        JMP DIVIDE
        PLACE
REMU:   GETALL
        CALL TAKED
        STC SG,#$80
        JMP DIVIDE
        PLACE
DIV:    GETALL
        CALL TAKED
        STC SG,#0
        JMP SIGNED
        PLACE
REM:    GETALL
        CALL TAKED
        STC SG,#$80
SIGNED: LDA D3
        JNN SIGN2
        LDA SG
        XOR #1
        STA SG
        LDA #0
        SUB D0
        STA D0
        LDA #0
        SBB D1
        STA D1
        LDA #0
        SBB D2
        STA D2
        LDA #0
        SBB D3
        STA D3
SIGN2:  LDA T3
        JNN DIVIDE
        LDA SG
        XOR #3
        STA SG
        CALL NEGT
DIVIDE: STC Q0,#0
        STC Q1,#0
        STC Q2,#0
        STC Q3,#0
        STC CNT,#32
        LDA D1
        OR  D2
        OR  D3
        STA DSMALL
        OR  D0
        JZ  DIVZ
; ---- each byte of 0 at the top is eight turns that would do nothing
DIVSKIP: LDA T3
        JNZ DIVLOOP
        LDA T2
        STA T3
        LDA T1
        STA T2
        LDA T0
        STA T1
        STC T0,#0
        LDA CNT
        SUB #8
        STA CNT
        JNZ DIVSKIP
        JMP DIVEND
DIVLOOP: LDA DSMALL
        JZ  DIVSM
DIVL1:  TLEFT
        QLEFT
        JC  DIVL2               ; (33 bits: D goes into it for certain)
        LDA Q0
        SUB D0
        STA S0
        LDA Q1
        SBB D1
        STA S1
        LDA Q2
        SBB D2
        STA S2
        LDA Q3
        SBB D3
        JC  DIVL3
        STA Q3
        LDA S0
        STA Q0
        LDA S1
        STA Q1
        LDA S2
        STA Q2
        INC T0
DIVL3:  DEC CNT
        JNZ DIVL1
        JMP DIVEND
        LOOSE
DIVL2:  LDA Q0
        SUB D0
        STA Q0
        LDA Q1
        SBB D1
        STA Q1
        LDA Q2
        SBB D2
        STA Q2
        LDA Q3
        SBB D3
        STA Q3
        INC T0
        JMP DIVL3
; ---- D is one byte: then so is what is left over
        LOOSE
DIVSM:  TLEFT
        LDA Q0
        ADCS Q0
        JC  DIVSM1              ; (nine bits)
        SUB D0
        JC  DIVSM2
        STA Q0
        INC T0
DIVSM2: DEC CNT
        JNZ DIVSM
        JMP DIVEND
        LOOSE
DIVSM1: SUB D0
        STA Q0
        INC T0
        JMP DIVSM2
        LOOSE
DIVZ:   LDA SG
        JN  DIVZR
        LDA #$FF
        LML RD
        STA M+
        FILL123
        NEXT3
DIVZR:  LDA T0                  ; the rest is the number
        STA Q0
        LDA T1
        STA Q1
        LDA T2
        STA Q2
        LDA T3
        STA Q3
DIVEND: LDA SG
        JN  DIVREST
        AND #1
        JZ  DIVPUT
        CALL NEGT
DIVPUT: PUTT
        NEXT3
        LOOSE
DIVREST: AND #2
        JZ  PUTQ
        LDA #0
        SUB Q0
        STA Q0
        LDA #0
        SBB Q1
        STA Q1
        LDA #0
        SBB Q2
        STA Q2
        LDA #0
        SBB Q3
        STA Q3
        JMP PUTQ

; ============================================================
;  The rest: see the top. (folders.asm has the card's folders, F_C for one)
; ============================================================
        INCLUDE ../../shared/folders.asm
        INCLUDE load.asm
        INCLUDE system.asm
        INCLUDE list.asm
