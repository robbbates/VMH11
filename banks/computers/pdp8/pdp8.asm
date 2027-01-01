; ============================================================
;  A PDP-8 in ROM bank 13, for OS/8.  docs/pdp8.md says how to use it and how it works
;
;  DEC's words. AC, the accumulator, is the PDP-8's one register, of 12 bits. L, the link, is one bit above it, a carry.
;  A PAGE is 128 words, and a FIELD 32 pages: 4,096 words. There are eight fields. Numbers in DEC's books are octal: 7777 is 12 ones.
;
;  A WORD OF 12 BITS IS KEPT IN TWO BYTES, SHIFTED UP BY ONE:
;
;        low byte   w6 w5 w4 w3 w2 w1 w0 0          high byte   0 0 0 w11 w10 w9 w8 w7
;
;     1. AS AN INSTRUCTION its high byte is the operation (3 bits), "by a pointer" and "in this page": 32 kinds, and DISP jumps by five
;        bits. So one DISP finds the operation and the way of addressing. The instruction's low byte is in A when the handler starts.
;     2. ITS LOW BYTE is the operand's place in its page, doubled: that is the byte's address as it stands, for a page of the PDP-8
;        is 256 bytes, one page of the RAM.
;     3. AS A POINTER the high byte is a page of a field, and the low byte the place in it. Field f begins at page $20 x f. The two do
;        not overlap: so XOR puts them together, which takes a step less than ADD.
;     4. AS A NUMBER it adds as two bytes do, and what falls out of its top is bit 5 of the high byte. L is kept there, above AC: so the
;        carry of an addition turns L over by itself, which is what DEC wanted. The bits above it are never looked at.
;
;  FIELD 7 IS PACKED, so that all 32K words fit: see FIELD 7. Data there takes some 70 steps more. A program there goes a way of its own.
;
;  EV IS 0 as long as jumps are plain. It is not, if a CIF waits for the next jump, or if interrupts are on: see JUMPS.
; ============================================================

; ---- page $FE: the 16 registers, which take a step less than a cell
ACL     = $00           ; AC, low byte: bit 0 is always 0
ACH     = $01           ; bits 0 to 4: AC's high ones. Bit 5: L. Above: anything
EL      = $02           ; the low byte of an operand's address in page 0,
IFB     = $03           ;   and the first page of the instructions' field: the two are a pointer
PL      = $04           ; the address that a pointer had: low byte,
PH      = $05           ;   and page in RAM. ($E0 and up: field 7, and only a name for where it is)
DFB     = $06           ; the first page of the data field
IBB     = $07           ; the first page of the field that the next jump goes to. The same as IFB, but after a CIF
PCL     = $08           ; the PDP-8's PC: on the instruction that is being done
PCH     = $09
CL      = $0A           ; the low byte of an operand's address in this page,
CPH     = $0B           ;   and the page: PCH once more. The two are a pointer
XL      = $0C           ; where a word of field 7 is
XH      = $0D
JPH     = $0E           ; PCH once more, for JMP: or, if EV is not 0, the page NOJUMP. See JUMPS
EV      = $0F           ; 0, or 1 (a CIF waits) + 2 (interrupts are on)
; ---- page $FE: cells
MQLO    = $10           ; MQ, the second accumulator, as AC
MQHI    = $11
SCN     = $12           ; the step counter, 5 bits
GTFL    = $13           ; GT: 0 or 1
SFB     = $14           ; the two fields that an interrupt put away: 0iiiddd0
VL      = $15           ; a word on its way to field 7 or from there
VH      = $16
YL      = $17
SPL     = $18           ; PC's low byte while the program is in field 7. (Its page is in CPH)
TL      = $19           ; scratch, in the long instructions
SLOT    = $1A           ; three words that stand for the program in field 7: see there. (Words begin at even cells)
TH      = $20
CNT     = $21
KLEFT   = $3D           ; looks at a key that was not taken, as a number below 0. See KEYIN
TURN    = $3C           ; jumps until the next careful one, as a number below 0. Only while EV is not 0. See JUMPS
; ---- the devices
FLG     = $22           ; F_KEY: a key is there. F_PR: the printer is ready again. F_RK: the disk is done
IEN     = $23           ; which of the three may interrupt
KBUF    = $24           ; the key
TWT     = $25           ; not 0: a character was sent, and the program does not know yet that the next may come
TXN     = $26           ; characters given to the UART since it was last empty: it holds 16
RSL     = $27           ; the disk's registers, as AC has them: status,
RSH     = $28
RCL     = $29           ;   command,
RCH     = $2A
RDL     = $2B           ;   which sector,
RDH     = $2C
RML     = $2D           ;   and where in memory
RMH     = $2E
; ---- the card
WCNT    = $2F           ; words of a sector that are done
SBYTE   = $30
SDTRY   = $31           ; tries left for this sector
SDUP    = $32           ; 0: the card has to be started
SDSEL   = $33           ; what MCR is with the clock low: $2F holds the card, $27 lets it go
SDP     = $34           ; which byte of a command is next
SDPN    = $35           ; where SDP starts: so many bytes are fetched before a command
SDIDLE  = $36           ; what the card says while there is nothing to say
SDTO    = $37           ; how long to wait for it: two bytes
SDTO2   = $38
SDN     = $39           ; tries at starting a card
OUTB    = $3A           ; a character on its way out, for SAY
RKWR    = $3B           ; 0: the disk reads
C0      = $60           ; a command to the card: six bytes. C2 to C4 are the sector's number. (80 cells before it: see SDINIT)
C1      = $61
C2      = $62
C3      = $63
C4      = $64
C5      = $65
        RETURNS $70,$A7
; ---- The page at the start: banks/shared/start-disk.asm says what these are
STQ     = $A8           ; (and 40 after it)
SDFLD   = $D0
STQR    = $D1
STQP    = $D2
STN     = $D3
SDT     = $D4
STW     = $D5
STLOOKS = $D6           ; how often the program has looked for a key since anything else happened. See KEYIN
STON    = $D7           ; not 0 while the card is asked for the page. If it fails then, nothing is said: BOOT finds that out too
STP     = XL            ; (the PDP-8 has not begun yet)
SDBUF   = $1000         ; the PDP-8's memory is made 0 after that
SDNAME  = $1200
; ---- while a sector goes to or from the card, some registers are the card's
SDS     = EL            ; the byte on its way
BL      = PL            ; where in memory
BH      = PH
; ---- the UART
RBR     = $F8
DLM     = $F9
FCR     = $FA
LCR     = $FB           ; the line control register: 0 after a reset and at no other time
MCR     = $FC           ; flow control, $22, and three pins to the card
LSR     = $FD
MSR     = $FE           ; its top bit is the card's line, upside down

F_KEY   = 1
F_PR    = 2
F_RK    = 4

; ---- RAM that the ROM keeps. A table T.. has a byte for DISP at each even address: where the instruction with that low byte is done
T70     = $F800         ; 7000 to 7177
T72     = $F900         ; 7200 to 7377
T74     = $FA00         ; 7400 to 7577
T76     = $FB00         ; 7600 to 7777
T60     = $FC00         ; 6000 to 6177
T62     = $FF00         ; 6200 to 6377
NOJUMP  = $F800         ; T70's odd bytes, which no table needs: each sends DISP to EVJMP. See JUMPS
SCR     = $FD00         ; PLANTING. To store A through a pointer, MAR has to be set while A is busy. LMH M+ can do that: it takes
                        ;   MAR's high byte from RAM and leaves the low one. So the address's page is planted here, at its low
                        ;   byte's place, and then LML PL,#>SCR and LMH M+ put MAR on the address. (Texts use it too)

; ============================================================
;  Macros
; ============================================================

; ---- The next instruction. 12 steps: PC + 1 word, MAR there, the low byte into A, and DISP by the high one
        MACRO NEXT
        LDA #2
        ADDS PCL
        LMPA
        DISP JNC
        JMP NEXTC
        ENDM

; ---- The next but one: a skip
        MACRO SKIP
        LDA #4
        ADDS PCL
        LMPA
        DISP JNC
        JMP NEXTC
        ENDM

; ---- AC + a word: MAR is on its page, and A = its low byte. \1 is the pointer that A came from
        MACRO TADD
        LMPA
        ADDS ACL
        INC \1                  ; (INC leaves the carry, and MAR on the pointer's page. The word's low byte is even: no page ends here)
        LMPA
        ADCS ACH
        NEXT
        ENDM

        MACRO ANDD              ; (the same for AND)
        LMPA
        AND ACL
        STA ACL
        ANDH \1
        ENDM
        MACRO ANDH              ; (the high half)
        INC \1
        LMPA
        OR  #$E0                ; L stays
        AND ACH
        STA ACH
        NEXT
        ENDM

; ---- A word + 1: MAR is on its page, and A = its low byte. \1 is a name of its own
        MACRO ISZD
        LMP
        LDA #2
        ADDS M+
        JC  I\1
        NEXT
        ENDM
; ---- and its rare ways: the high byte goes up too, and if the word was 7777 it is 0 now, and the next instruction is skipped
        MACRO ISZR
I\1:    INC M+
        AND #$1F
        JZ  J\1
        NEXT
        LOOSE
J\1:    INC \2                  ; the high byte is $20 now, and has to be 0
        LMP
        STI #0
        SKIP
        ENDM

; ---- The same where the instruction itself names the word. "ISZ X, JMP back to it" is how a PDP-8 lets time pass: up to 4,096 times, and
;      three quarters of the instructions of OS/8's HELP are that. So here, once in 128 counts, the ROM looks if it is in such a loop
;      (ISZW, below), and if so, X is 0 at once. A program sees the same as if it had waited
        MACRO ISZL
I\1:    INC M+
        AND #$1F
        JZ  J\1
        CALL ISZW
        JZ  J\1
        NEXT
        LOOSE
J\1:    INC \2
        LMP
        STI #0
        SKIP
        ENDM

; ---- AC to the word whose page is planted, and whose low byte is in \1. Then AC is 0
        MACRO STORE
        LDA ACL
        LML \1,#>SCR
        LMH M+
        STA M+
        LDA ACH
        AND #$1F
        LML \1,#>SCR
        INM
        LMH M+
        STA M+
        STC ACL,#0              ; (A stays, and MAR is on ACH now)
        XORS M+                 ; ACH's five low bits with themselves: 0. L stays
        NEXT
        ENDM

; ---- Plant the page in A for the word at \1
        MACRO PLANT
        LML \1,#>SCR
        STA M+
        STA M+
        ENDM

; ---- BY A POINTER. The instruction's low byte is in A. \2 is EL for a pointer in page 0, and CL for one in this page. PL and PH get
;      the operand's address, in the data field. Then A = its low byte and MAR is on PH, as TADD, ANDD and ISZD want it. \1 is a name of its own. PTRA and PTRB have the rare ways:
;        words 010 to 017 (octal) of page 0 count by themselves: + 1 first
;        fields 4 to 7 are at $80 and up, so JN finds them, and only they are looked at again for field 7
        MACRO PTR
        STA \2+
        LMP                     ; MAR is on the pointer now, and A is still its low byte:
        SUB #$20
        JC  A\1                 ;   words 0 to 17
B\1:    INM
        LDA M+
        XOR DFB
        STA PH
        JN  H\1
C\1:    LDA \2+
        LMPA
        STA PL+
        ENDM

; ---- The same for a store, with no need of PH: the page is in A at C, and PL has the low byte
        MACRO PTRS
        STA \2+
        LMP
        SUB #$20
        JC  A\1
B\1:    LDA M+
        STA PL
        INC \2
        LMPA
        XOR DFB
        JN  H\1
C\1:    PLANT PL
        ENDM

; ---- \2 is the pointer to a word that counts by itself, and MAR is on it: + 1, MAR there once more, and on to B\1.
;      A jump into another page takes a step more, taken or not. So LOOSE $06 puts such a rare piece into the page of what jumps there
        MACRO COUNT
        LDA #2
        ADDS M+
        JNC D\1
        INC M+                  ; the high byte too
        XOR #$20
        JNZ D\1
        INC \2                  ; 7777 + 1 is 0
        LMP
        STI #0
        LDA \2                  ; (INC made it odd)
        AND #$FE
        STA \2
D\1:    LDA \2+
        LMP
        JMP B\1
        ENDM
        MACRO AUTOZ             ; a pointer in page 0. A = its low byte - $20
A\1:    ADD #$10
        JNC B\1                 ; words 0 to 7 are like any other
        COUNT \1,EL
        ENDM
        MACRO AUTOC             ; one in this page: is this page 0?
A\1:    ADD #$10
        JNC B\1
        LDA CPH
        XOR IFB
        JNZ D\1
        LDA CL+
        LMP
        COUNT \1,CL
        ENDM
        MACRO HIGH              ; fields 4 to 7. After it comes a jump to the operation for field 7
H\1:    ADD #$20
        JNC C\1
        LDA \2+
        LMPA
        STA PL
        ENDM
        MACRO HIGHS             ; the same for PTRS
H\1:    STA PH
        ADD #$20
        LDA PH                  ; (the carry stays)
        JNC C\1
        ENDM

; ============================================================
;  AND, TAD, ISZ and DCA. The digit after PLACE's $ is operation x 4 + 2 for "by a pointer" + 1 for "in this page"
; ============================================================
        PLACE $00               ; AND, page 0. A reset comes here too, for PC is 0 then
        STA EL+
        LMPA
        AND ACL
        STA ACL
        LDA LCR
        JZ  COLDJ
        ANDH EL
        LOOSE $00
COLDJ:  JMP COLD
        PLACE $01               ; AND, this page
        STA CL+
        ANDD CL
        PLACE $02
        PTR ANDZ,EL
        ANDD PL
        LOOSE $02
        AUTOZ ANDZ
        LOOSE $02
        HIGH ANDZ,EL
        JMP AND7
        PLACE $03
        PTR ANDC,CL
        ANDD PL
        LOOSE $03
        AUTOC ANDC
        LOOSE $03
        HIGH ANDC,CL
        JMP AND7

        PLACE $04               ; TAD, "two's complement add": the commonest instruction of all
        STA EL+
        TADD EL
        PLACE $05
        STA CL+
        TADD CL
        PLACE $06
        PTR TADZ,EL
        TADD PL
        LOOSE $06
        AUTOZ TADZ
        LOOSE $06
        HIGH TADZ,EL
        JMP TAD7
        PLACE $07
        PTR TADC,CL
        TADD PL
        LOOSE $07
        AUTOC TADC
        LOOSE $07
        HIGH TADC,CL
        JMP TAD7

        PLACE $08               ; ISZ, "increment, and skip if zero"
        STA EL+
        ISZD ZE
        LOOSE $08
        ISZL ZE,EL
        PLACE $09
        STA CL+
        ISZD ZC
        LOOSE $09
        ISZL ZC,CL
        PLACE $0A
        PTR ISZZ,EL
        ISZD ZP
        LOOSE $0A
        AUTOZ ISZZ
        LOOSE $0A
        HIGH ISZZ,EL
        JMP ISZ7
        LOOSE $0A
        ISZR ZP,PL
        PLACE $0B
        PTR ISZC,CL
        ISZD ZQ
        LOOSE $0B
        AUTOC ISZC
        LOOSE $0B
        HIGH ISZC,CL
        JMP ISZ7
        LOOSE $0B
        ISZR ZQ,PL

; ---- ISZW: A = 0 if the next instruction is a JMP back to this one, $15 and PC's own low byte
        LOOSE
ISZW:   LDA PCL
        JZ  ISZW1               ; (as the first word of a page it could count itself, or the JMP. Then the loop does not stay what it is)
        ADD #2
        JC  ISZW1
        STA XL
        LDA IBB                 ; (nor if a CIF waits: then that JMP goes to another field)
        XOR IFB
        JNZ ISZW2
        LDA PCH
        STA XH
        LDA XL+
        LMPA
        XOR PCL
        JNZ ISZW2
        LDA XL+
        LMP
        INM
        LDA M+
        AND #$1F
        XOR #$15
        RET ISZW
        LOOSE
ISZW1:  LDA #1
ISZW2:  RET ISZW

        PLACE $0C               ; DCA, "deposit and clear AC". Nine of ten programs are in field 0, and its page 0 is this machine's page 0:
        STA EL                  ;   LML EL,#0 is there, and nothing has to be planted
        LDA IFB
        JNZ DCAZ1
        LDA ACL
        LML EL,#0
        STA M+
        LDA ACH
        AND #$1F
        LML EL,#0
        INM
        STA M+
        STC ACL,#0              ; (see STORE)
        XORS M+
        NEXT
        LOOSE $0C
DCAZ1:  PLANT EL
        STORE EL
        PLACE $0D
        STA CL
        LDA CPH
        PLANT CL
        STORE CL
        PLACE $0E
        PTRS DCAP,EL
        STORE PL
        LOOSE $0E
        AUTOZ DCAP
        LOOSE $0E
        HIGHS DCAP
        JMP DCA7
        PLACE $0F
        PTRS DCAC,CL
        STORE PL
        LOOSE $0F
        AUTOC DCAC
        LOOSE $0F
        HIGHS DCAC
        JMP DCA7

; ============================================================
;  JUMPS. JMP and JMS ("jump to subroutine": the word that it goes to gets the way back, and the program goes on after it).
;
;  Two things can only happen at a jump. CIF, "change instruction field", waits for one. And the ROM looks for interrupts there, for a
;  program that waits goes round a loop. For both EV is not 0, and the jump goes the careful way, JMPG.
;
;  JMP IN A PAGE is a tenth of all instructions, and does not even look at EV. It takes the page that it goes to from JPH. If EV is not 0,
;  that is the page NOJUMP, in which every word sends DISP to EVJMP.
;
;  THE CAREFUL WAY IS LONG, for it asks the UART. So with interrupts on only one jump in 32 goes it: TURN counts them. ION and CIF set
;  TURN to $FF, and so the first jump after them is a careful one. 32 jumps are less than a thousandth of a second
;
;  CIF 10 (and 20, ...) puts the new field into IBB. The pointer of JMP and JMS is still read in the old field, IFB
; ============================================================
        PLACE $15               ; JMP, this page. 11 steps
        STA PCL
        LDM JPH
        LMPA
        DISP

        PLACE $24               ; EVJMP: the same with something in EV. The page's low byte is in PCL already
EVJMP:  INC TURN
        JZ  EVJMP1
        LDA PCL+
        LMPA
        DISP
        LOOSE $04
EVJMP1: LDA PCL
        STA PL
        LDA CPH
        XOR IFB
        XOR IBB                 ; the same page of the new field
        STA PH
        JMP JMPG

        PLACE $14               ; JMP, page 0. Rare
        STA PL
        LDA IBB
        STA PH
        JMP JMPG

        MACRO JMPI              ; JMP by a pointer: how a subroutine goes back. \2 is EL or CL, as in PTR
        STA \2+
        LMP
        SUB #$20
        JC  A\1
B\1:    LDA M+
        STA PCL
        INC \2
        LMPA
        XOR IBB
        STA PCH
        STA CPH
        STA JPH
        LDA EV
        JNZ JMPEV
        LDA PCL+
        LMPA
        DISP
        ENDM
        PLACE $16
        JMPI JMPZ,EL
        LOOSE $16
        AUTOZ JMPZ
        PLACE $17
        JMPI JMPC,CL
        LOOSE $17
        AUTOC JMPC

        LOOSE $17
JMPEV:  STC JPH,#>NOJUMP        ; (JMPI wrote over it)
        INC TURN
        JZ  JMPEV1
        LDA PCL+
        LMPA
        DISP
        LOOSE
JMPEV1: LDA PCL
        STA PL
        LDA PCH
        STA PH
        JMP JMPG

        PLACE $10               ; JMS, page 0. The rest is as with a pointer
        STA PL
        LDA IBB
        JMP TJMSZ

        PLACE $11               ; JMS, this page
        STA PL
        LDA EV
        JNZ JMSC1
        LDA CPH
        PLANT PL
        LDA #2                  ; the way back is the next word
        ADDS PCL
        JC  JMSC2               ; (in the next page)
        LML PL,#>SCR
        LMH M+
        STA M+
        LDA PCH
        XOR IFB                 ; (as a word it has no field)
        LML PL,#>SCR
        INM
        LMH M+
        STA M+
        LDA #2                  ; and the program goes on after that word
        ADD PL
        STA PCL+
        LMPA
        DISP JNC
        JMP NEXTC
        LOOSE
JMSC2:  LDA #$FE                ; back, and the careful way
        ADDS PCL
JMSC3:  LDA CPH
        XOR IFB
        XOR IBB
        STA PH
        JMP JMSG
        LOOSE $11
JMSC1:  INC TURN
        JZ  JMSC3
        LDA CPH
        PLANT PL
        JMP JMSEV1

; ---- JMS with interrupts on, but not the careful way: as in JMSI, and JPH stays as it is. The page in CPH is planted already
        LOOSE $12
JMSEV:  INC TURN
        JZ  JMSI3
JMSEV1: LDA #2
        ADDS PCL
        JC  JMSI2
        LML PL,#>SCR
        LMH M+
        STA M+
        LDA PCH
        XOR IFB
        LML PL,#>SCR
        INM
        LMH M+
        STA M+
        LDA CPH
        STA PCH
        LDA #2
        ADD PL
        STA PCL+
        LMPA
        DISP JNC
        JMP NEXTC

        MACRO JMSI              ; JMS by a pointer
        STA \2+
        LMP
        SUB #$20
        JC  A\1
B\1:    LDA M+
        STA PL
        INC \2
        LMPA
        XOR IBB
T\1:    PLANT PL
        STA CPH                 ; (PCH is still the old one)
        LDA EV
        JNZ JMSEV
        LDA #2
        ADDS PCL
        JC  JMSI2
        LML PL,#>SCR
        LMH M+
        STA M+
        LDA PCH
        XOR IFB
        LML PL,#>SCR
        INM
        LMH M+
        STA M+
        LDA CPH
        STA PCH
        STA JPH
        LDA #2
        ADD PL
        STA PCL+
        LMPA
        DISP JNC
        JMP NEXTC
        ENDM
        PLACE $12
        JMSI JMSZ,EL
        LOOSE $12
        AUTOZ JMSZ
        PLACE $13
        JMSI JMSP,CL
        LOOSE $13
        AUTOC JMSP
        LOOSE
JMSI2:  LDA #$FE                ; back, and the careful way
        ADDS PCL
JMSI3:  LDA CPH
        STA PH
        LDA PCH
        STA CPH
        JMP JMSG

; ---- PC has come to the next page: once in 128 instructions. At a field's end it goes round to the field's own beginning
        LOOSE
NEXTC:  INC PCH
        AND #$1F
        JNZ NEXTC1
        LDA IFB
        STA PCH
NEXTC1: LDA PCH
        STA CPH
        LDA EV
        JNZ NEXTC2
        LDA PCH
        STA JPH
NEXTC2: LDA PCL+
        LMPA
        DISP

; ---- JMSG: JMS the careful way, to PL and PH. JMSV: the way back is in VL and VH already
        LOOSE
JMSG:   LDA #2
        ADD PCL
        STA VL
        LDA PCH
        ADC #0
        AND #$1F                ; (it goes round at a field's end)
        STA VH
JMSV:   CALL PUTV
        LDA #2
        ADDS PL
        JNC JMPG
        INC PH
        AND #$1F
        JNZ JMPG
        LDA #$E0
        ADDS PH

; ---- JMPG: a jump to PL and PH, the careful way. What CIF chose is true now, and an interrupt may come
JMPG:   LDA IBB
        STA IFB
        LDA EV
        AND #2
        STA EV
        JZ  GOTO                ; interrupts are off
        STC TURN,#$100-32
        CALL POLL
        LDA FLG
        AND IEN
        JZ  GOTO

; ---- An interrupt. Both fields are put away and are 0 now, PC goes to word 0, and the program goes on at 1. Interrupts are off
INTGO:  LDA #0
        ADD DFB                 ; (ADD, so that the carry is off for SHR)
        SHR A
        SHR A
        SHR A
        SHR A
        STA SFB
        LDA IFB
        SHR A
        ORS SFB
        LDA PH
        AND #$1F
        STA PH
        LDA PL
        LML #0,#0
        STA M+
        LDA PH
        LML #1,#0
        STA M+
        LDA #0
        STA IFB
        STA IBB
        STA DFB
        STA EV
        STA PH
        LDA #2
        STA PL

; ---- GOTO: the program goes on at PL and PH, in the field IFB
GOTO:   LDA IFB
        XOR #$E0
        JZ  GOTO7
        LDA PL
        STA PCL
        LDA PH
        STA PCH
        STA CPH
        STA JPH
        LDA EV
        JZ  GOTO1
        LDA #>NOJUMP
        STA JPH
GOTO1:  LDA PCL+
        LMPA
        DISP
        LOOSE
GOTO7:  LDA PL
        STA SPL
        LDA PH
        STA CPH
        JMP F7GO

; ============================================================
;  FIELD 7. Its 4,096 words take 6K and not 8K, so that the ROM has room for its tables. The low 8 bits of a word are in one byte, and the
;  high 4 share a byte with another word's. In PL and PH such a word has the same address as if it were not packed, $E000 + 2 x the word. Of the
;  page $E0 + hhhhh and the low byte lllllll0:
;
;        the low 8 bits    page $E0 + hhhh, byte lllllllh       (all but the last h in the page, and that one in bit 0)
;        the high 4        page $F0 + hhh, byte lllllllh        (the fourth h in bit 0), the lower half if the last h is 0, else the upper
;
;  Two pages lie in one, one in its even bytes and one in its odd ones, so l has not to be shifted
; ============================================================

; ---- RD7: VL and VH = the word at PL and PH
        LOOSE
RD7:    LDA PH
        ADD #$20                ; A = hhhhh, and the carry is on
        SHR A                   ; $80 + hhhh, and the last h is the carry
        XOR #$60
        STA XH
        LDA PL
        ADC #0
        STA XL+                 ; (and the carry is off)
        LMPA
        STA VL                  ; w7 to w0
        LDA XH
        SHR A                   ; $70 + hhh, and the fourth h is the carry
        XOR #$80
        STA XH
        LDA PL
        ADC #0
        STA YL
        LDA XL
        SHR A                   ; the last h is the carry
        LDA YL
        LDM XH
        LMPA
        JNC RD71
        SHR A                   ; the upper half. (The carry comes in at the top, and goes with the AND)
        SHR A
        SHR A
        SHR A
RD71:   AND #$0F
        STA VH
        LDA VL                  ; and up by one, both
        ADD A
        STA VL
        LDA VH
        ADC A
        STA VH
        RET RD7

; ---- WR7: the word at PL and PH = VL and VH
        LOOSE
WR7:    LDA PH
        ADD #$20
        SHR A
        XOR #$60
        STA XH
        LDA PL
        ADC #0
        STA XL
        LDA XH
        LML XL,#>SCR
        STA M+
        LDA VH
        SHR A                   ; w7 is the carry
        LDA VL
        SHR A                   ; w7 to w0
        LML XL,#>SCR
        LMH M+
        STA M+
        LDA XH                  ; (the carry is off: VL is even)
        SHR A
        XOR #$80
        STA XH
        LDA PL
        ADC #0
        STA YL
        LDM XH
        LMPA
        STA TL                  ; the byte with two halves
        LDA XH                  ; its page is planted
        LML YL,#>SCR
        STA M+
        LDA XL
        SHR A                   ; which half?
        LDA VH
        JC  WR72
        SHR A                   ; the lower one
        AND #$0F
        STA TH
        LDA TL
        AND #$F0
        JMP WR73
        LOOSE
WR72:   ADD A                   ; the upper one: w11 to w8 are 000hhhh. of VH
        ADD A
        ADD A
        AND #$F0
        STA TH
        LDA TL
        AND #$0F
WR73:   OR  TH
        LML YL,#>SCR
        LMH M+
        STA M+
        RET WR7

; ---- PUTV: the same, but PL and PH may be in any field
        LOOSE
PUTV:   LDA PH
        ADD #$20
        JC  PUTV7
        LDA PH
        PLANT PL
        LDA VL
        LML PL,#>SCR
        LMH M+
        STA M+
        LDA VH
        LML PL,#>SCR
        INM
        LMH M+
        STA M+
        RET PUTV
        LOOSE
PUTV7:  CALL WR7
        RET PUTV

; ---- The four operations on a word of field 7, at PL and PH
        LOOSE
AND7:   CALL RD7
        LDA VL
        AND ACL
        STA ACL
        LDA VH
        OR  #$E0
        AND ACH
        STA ACH
        NEXT
        LOOSE
TAD7:   CALL RD7
        LDA VL
        ADDS ACL
        LDA VH
        ADCS ACH
        NEXT
        LOOSE
ISZ7:   CALL RD7
        LDA #2
        ADDS VL
        JNC ISZ71
        INC VH
        AND #$1F
        STA VH
ISZ71:  CALL WR7
        LDA VL
        OR  VH
        JZ  ISZ72
        NEXT
        LOOSE
ISZ72:  SKIP
        LOOSE
DCA7:   LDA ACL
        STA VL
        LDA ACH
        AND #$1F
        STA VH
        STC ACL,#0
        XORS M+                 ; (as in STORE)
        CALL WR7
        NEXT

; ---- A PROGRAM IN FIELD 7. Its instructions can't be reached by NEXT, for they are packed. So each is fetched here, and PC stands on a
;      small program of the ROM's own in the cells:
;
;        SLOT      the instruction, if it is one that has no operand in memory: OPR and IOT
;        SLOT + 2  one that sends DISP to STEP1, "PC goes on by one". Or the number that is after the instruction, for the extended arithmetic
;        SLOT + 4  one that sends DISP to STEP2, "by two": where a skip goes, and an instruction with a number
;
;      So the handlers above and below do what they always do, and never know. PC itself is in SPL and CPH
        PLACE $DC
STEP1:  LDA #2
        JMP STEP
        PLACE $DD
STEP2:  LDA #4
STEP:   ADDS SPL
        JNC F7GO
        INC CPH
        JNZ F7GO                ; ($FF + 1 is 0: the field's end)
        LDA #$E0
        STA CPH
F7GO:   LDA SPL
        STA PL
        LDA CPH
        STA PH
        CALL RD7
        LDA #SLOT
        STA PCL
        LDA #$FE
        STA PCH
        STC SLOT+3,#@STEP1
        LDA VH
        SUB #$18
        JC  F7MEM
        LDA VL
        STA SLOT
        LDA VH
        STA SLOT+1
        LDA VH                  ; does a number come after it? 74xx and 76xx with their last bit on,
        AND #$1E
        XOR #$1E
        JNZ F7DO
        LDA VL
        AND #$02
        JZ  F7DO
        LDA VL                  ;   but not function 0, and not 4, which is NMI
        AND #$0C
        JNZ F7NUM
        JMP F7DO
        LOOSE
F7NUM:  LDA #2                  ; the word after it
        ADDS PL
        JNC F7NUM1
        INC PH
        JNZ F7NUM1
        LDA #$E0
        STA PH
F7NUM1: CALL RD7
        LDA VL
        STA SLOT+2
        LDA VH
        STA SLOT+3
F7DO:   LDA SLOT
        LDM SLOT+1
        DISP

; ---- An instruction with an operand in memory. Its address goes to PL and PH
        LOOSE
F7MEM:  LDA VH
        STA CNT                 ; the operation, "by a pointer" and "this page"
        LDA VL
        STA PL
        LDA IFB
        STA PH
        LDA CNT
        SHR A
        JNC F7M1
        LDA CPH
        STA PH
F7M1:   LDA CNT
        AND #2
        JZ  F7M4
        LDA PH                  ; by a pointer. Does it count by itself?
        XOR #$E0
        JNZ F7M2
        LDA PL
        AND #$F0
        XOR #$10
        JNZ F7M2
        CALL RD7
        LDA #2
        ADDS VL
        JNC F7M3
        INC VH
        AND #$1F
        STA VH
F7M3:   CALL WR7
F7M2:   CALL RD7
        LDA VL
        STA PL
        LDA CNT                 ; the data field, but for JMS and JMP
        AND #$10
        JNZ F7M5
        LDA VH
        XOR DFB
        STA PH
        JMP F7M6
        LOOSE
F7M5:   LDA VH
        XOR IBB
        STA PH
        JMP F7M6
        LOOSE
F7M4:   LDA CNT                 ; JMP and JMS go to the new field, if CIF chose one
        AND #$10
        JZ  F7M6
        LDA PH
        XOR IFB
        XOR IBB
        STA PH
F7M6:   LDA CNT
        AND #$1C
        JZ  F7AND
        XOR #$04
        JZ  F7TAD
        XOR #$0C                ; ($08)
        JZ  F7ISZ
        XOR #$04                ; ($0C)
        JZ  F7DCA
        XOR #$18                ; ($14)
        JZ  JMPG
        LDA #2                  ; JMS: the way back
        ADD SPL
        STA VL
        LDA CPH
        ADC #0
        AND #$1F
        STA VH
        JMP JMSV

; ---- Is the word in field 7 too? If not, the operation is the one of the instructions by a pointer
        MACRO WHERE7
        LDA PH
        ADD #$20
        JC  \1
        LDA PL+
        ENDM
        LOOSE
F7AND:  WHERE7 AND7
        ANDD PL
        LOOSE
F7TAD:  WHERE7 TAD7
        TADD PL
        LOOSE
F7ISZ:  WHERE7 ISZ7
        ISZD ZR
        LOOSE $1C
        ISZR ZR,PL
        LOOSE
F7DCA:  LDA PH
        ADD #$20
        JC  DCA7
        LDA PH
        PLANT PL
        STORE PL

; ============================================================
;  OPR, "operate": instructions with no operand. Three kinds, and in each a bit for each small thing to do: a program can put several into one
;  word. A table finds the common ones by the low byte, and the rest go the general way
; ============================================================
        PLACE $1C               ; 7000 to 7177: the first kind
        LML A,#>T70
        DISP
        PLACE $1D               ; 7200 to 7377: the same with CLA, "clear AC", first
        LML A,#>T72
        DISP
        PLACE $1E               ; 7400 to 7577: skips, and MQ
        LML A,#>T74
        DISP
        PLACE $1F               ; 7600 to 7777: and CLA after them
        LML A,#>T76
        DISP

        PLACE $20               ; 7000, NOP
O_NOP:  NEXT
        PLACE $40               ; 7001, IAC: AC + 1
O_IAC:  LDA #2
        ADDS ACL
        JC  O_IAC1
        NEXT
        LOOSE
O_IAC1: INC ACH                 ; (out of the top into L)
        NEXT

; ---- To the left: RAL by one, RTL by two. L is a part of the ring, 13 bits. The carry is on if L was off
        MACRO LOFF
        LDA ACH
        AND #$20
        SUB #1
        ENDM
        MACRO LEFT              ; and 0 comes in
        LDA ACL
        ADDS ACL
        LDA ACH
        ADCS ACH
        ENDM
        PLACE $41               ; 7004, RAL
O_RAL:  LOFF
        JC  O_CLRA2
        LEFT
        LDA #2
        ADDS ACL
        NEXT
        PLACE $61               ; 7104, CLL RAL
O_CLRA: LDA ACH
        AND #$1F
        STA ACH
O_CLRA2:
        LEFT
        NEXT
        PLACE $3D               ; 7006, RTL
O_RTL:  LDA ACH                 ; L and w11, bits 5 and 4, will be bits 2 and 1 of the low byte
        ADD #0                  ; (the carry off, for SHR)
        SHR A
        SHR A
        SHR A
        AND #6
        STA EL
        LEFT
        LEFT
        LDA EL
        ADDS ACL
        NEXT
        PLACE $81               ; 7106, CLL RTL
O_CLRT: LDA ACH
        AND #$10
        ADD #0
        SHR A
        SHR A
        SHR A
        STA EL
        LEFT
        LEFT
        LDA EL
        ADDS ACL
        NEXT

; ---- To the right: RAR and RTR. The high byte's lowest bit goes into the low byte by the carry. What falls out at the bottom goes to L.
;      The carry that comes in at the top of the high byte is above L, where nobody looks
        PLACE $42               ; 7010, RAR
O_RAR:  LDA ACH
        AND #$3F
O_RAR1: SHR A
        STA ACH
        LDA ACL
        SHR A
        STA ACL                 ; w0 is its bit 0 now
        SHR A
        JC  O_RAR2
        NEXT
        LOOSE $02
O_RAR2: DEC ACL                 ; it goes from there
        LDA #$20                ;   into L
        ORS ACH
        NEXT
        PLACE $62               ; 7110, CLL RAR
O_CRAR: LDA ACH
        AND #$1F
        JMP O_RAR1
        PLACE $3C               ; 7012, RTR
O_RTR:  LDA ACH
        AND #$3F
O_RTR1: SHR A
        STA ACH
        LDA ACL
        SHR A
        STA ACL                 ; w0 is bit 0, and the carry is off
        LDA ACH
        SHR A
        AND #$0F
        STA ACH
        LDA ACL
        SHR A                   ; w0 is the carry, and w1 bit 0
        STA ACL
        JNC O_RTR2
        LDA #$10                ; w0 goes to w11
        ORS ACH
O_RTR2: LDA ACL
        AND #1
        JNZ O_RTR3
        NEXT
        LOOSE $1C
O_RTR3: DEC ACL
        LDA #$20                ; and w1 to L
        ORS ACH
        NEXT
        PLACE $82               ; 7112, CLL RTR
O_CRTR: LDA ACH
        AND #$1F
        JMP O_RTR1

        PLACE $43               ; 7020, CML: L the other way round
O_CML:  LDA #$20
        XORS ACH
        NEXT
        PLACE $44               ; 7040, CMA: every bit of AC the other way round
O_CMA:  LDA #$FE
        XORS ACL
        LDA #$1F
        XORS M+                 ; (MAR is on ACH)
        NEXT
        PLACE $23               ; 7041, CIA: AC = -AC, which is CMA and IAC
O_CIA:  LDA #0
        SUB ACL
        STA ACL
        JZ  O_CIA1
        LDA ACH
        XOR #$1F
        STA ACH
        NEXT
        LOOSE $03
O_CIA1: LDA ACH                 ; the low byte is 0: so the + 1 goes on into the high one, and if AC is 0, into L
        XOR #$1F
        ADD #1
        STA ACH
        NEXT
        PLACE $45               ; 7100, CLL: L = 0
O_CLL:  LDA ACH
        AND #$1F
        STA ACH
        NEXT
        PLACE $65               ; 7141, CLL CIA
O_CLCI: LDA ACH
        AND #$1F
        STA ACH
        JMP O_CIA

; ---- With CLA first, AC is a number that the instruction itself says
        PLACE $48               ; 7200, CLA
O_CLA:  STC ACL,#0
        LDA #$20
        AND M+
        STA ACH
        NEXT
        MACRO CONST             ; AC = a number, and L with it: \1 is the low byte, and \2 the high one
        STC ACL,#\1
        STC ACH,#\2
        NEXT
        ENDM
        PLACE $49               ; 7300, CLA CLL
O_300:  CONST $00,$00
        PLACE $68               ; 7332, CLA CLL CML RTR: 2000
O_332:  CONST $00,$08
        PLACE $69               ; 7340, CLA CLL CMA: -1
O_340:  CONST $FE,$1F
        PLACE $88               ; 7344, CLA CLL CMA RAL: -2
O_344:  CONST $FC,$3F
        PLACE $89               ; 7346, CLA CLL CMA RTL: -3
O_346:  CONST $FA,$3F
        PLACE $A8               ; 7326, CLA CLL CML RTL: 2
O_326:  CONST $04,$00
        PLACE $A9               ; 7330, CLA CLL CML RAR: 4000
O_330:  CONST $00,$10
        PLACE $C8               ; 7240, CLA CMA: -1, and L stays
O_240:  STC ACL,#$FE
        LDA #$1F
        ORS M+
        NEXT
        PLACE $C9               ; 7201, CLA IAC: 1
O_201:  STC ACL,#2
        LDA #$20
        AND M+
        STA ACH
        NEXT

; ---- The general way, in DEC's order. The low byte is CLL CMA CML r r r IAC 0
        PLACE $E8
O_GEN1C:
        STA TL
        STC ACL,#0
        LDA #$20
        AND M+
        STA ACH
        JMP O_GEN1A
        PLACE $E9
O_GEN1: STA TL
O_GEN1A:
        LDA TL
        JNN O_G1
        LDA ACH                 ; 1. CLL
        AND #$1F
        STA ACH
O_G1:   LDA TL
        AND #$40
        JZ  O_G2
        LDA #$FE                ; 2. CMA
        XORS ACL
        LDA #$1F
        XORS M+
O_G2:   LDA TL
        AND #$20
        XORS ACH                ;    and CML: L is in the same place
        LDA TL
        AND #2
        ADDS ACL                ; 3. IAC: the 1 is in the right place too
        JNC O_G3
        INC ACH
O_G3:   LDA TL                  ; 4. one of the turns
        AND #$1C
        JZ  O_NOP
        XOR #$04
        JZ  O_BSW
        XOR #$0C                ; ($08)
        JZ  O_RAL
        XOR #$04                ; ($0C)
        JZ  O_RTL
        XOR #$1C                ; ($10)
        JZ  O_RAR
        XOR #$04                ; ($14)
        JZ  O_RTR
        XOR #$0C                ; ($18): 7014, left and right together. DEC says that nobody knows. A PDP-8/E does AND
        JZ  O_14                ;   with the instruction itself,
        LDA TL                  ;   and for 7016 it puts the instruction's own address into AC, but the last 7 bits are the instruction's
        STA ACL
        LDA CPH
        XOR IFB
        STA EL
        LDA ACH
        AND #$20
        OR  EL
        STA ACH
        NEXT
        LOOSE
O_14:   LDA TL
        AND ACL
        STA ACL
        LDA ACH                 ; (the instruction is 7000 to 7377: its high byte is 11100 or 11101. The last bit, w7, is CLA's, and
        AND #$3C                ;   after CLA AC has a 1 there only from CMA. So: bit 0 is asked for by itself)
        STA EL
        LDA PCL                 ;   is it CLA? The instruction's own high byte says
        LDM PCH
        LMP
        INM
        LDA M+
        AND #1
        AND ACH
        OR  EL
        STA ACH
        NEXT
        LOOSE
O_BSW:  LDA ACL                 ; 7002, BSW: AC's two halves change places. w5 to w0 are bits 6 to 1, and go to w11 to w6,
        ADD A                   ;   which are the high byte's bits 4 to 0 and the low one's bit 7
        ADD #0                  ; (the carry off)
        SHR A
        AND #$7E
        STA EL                  ; w5 to w0, at 6 to 1
        LDA ACL
        AND #$80
        STA TH                  ; w6
        LDA ACH
        AND #$1F
        STA CL                  ; w11 to w7
        LDA ACH
        AND #$20
        STA ACH
        LDA EL                  ; the high byte: w5 to w1, which are at 6 to 2
        SHR A
        SHR A
        AND #$1F
        ORS ACH
        LDA EL                  ; the low byte's bit 7: w0
        AND #2
        ADD #$FF                ; (the carry is on if it is 1)
        LDA CL
        ADD A                   ; w11 to w7 to 6 to 2. (This loses the carry: so w0 is asked for again)
        ADD A
        STA ACL
        LDA TH
        JNN O_BSW1
        LDA #2                  ; w6 to 1
        ORS ACL
O_BSW1: LDA EL
        AND #2
        JZ  O_NOP
        LDA #$80
        ORS ACL
        NEXT

; ---- The second kind: skips. SZA, "skip if AC is 0", SMA, "if minus", SNL, "if L is not 0". With 010 the other way round: SNA, SPA, SZL
        PLACE $2A               ; 7410, SKP: always
O_SKP:  SKIP
        PLACE $4A               ; 7440, SZA
O_SZA:  LDA ACL
        JNZ O_SZA1
        LDA ACH
        AND #$1F
        JNZ O_SZA1
        SKIP
        LOOSE $0A
O_SZA1: NEXT
        PLACE $2C               ; 7450, SNA
O_SNA:  LDA ACL
        JNZ O_SNA1
        LDA ACH
        AND #$1F
        JNZ O_SNA1
        NEXT
        LOOSE $0C
O_SNA1: SKIP
        PLACE $4C               ; 7500, SMA
O_SMA:  LDA ACH
        AND #$10
        JNZ O_SMA1
        NEXT
        LOOSE $0C
O_SMA1: SKIP
        PLACE $2D               ; 7510, SPA
O_SPA:  LDA ACH
        AND #$10
        JNZ O_SPA1
        SKIP
        LOOSE $0D
O_SPA1: NEXT
        PLACE $4D               ; 7420, SNL
O_SNL:  LDA ACH
        AND #$20
        JNZ O_SNL1
        NEXT
        LOOSE $0D
O_SNL1: SKIP
        PLACE $2E               ; 7430, SZL
O_SZL:  LDA ACH
        AND #$20
        JNZ O_SZL1
        SKIP
        LOOSE $0E
O_SZL1: NEXT

        MACRO CLRAC             ; AC = 0, and L stays
        STC ACL,#0
        LDA #$20
        AND M+
        STA ACH
        ENDM
        PLACE $4E               ; 7640, SZA CLA
O_SZAC: LDA ACL
        JNZ O_CLA
        LDA ACH
        AND #$1F
        JNZ O_CLA
        SKIP                    ; (it is 0 already)
        PLACE $2F               ; 7650, SNA CLA
O_SNAC: LDA ACL
        JNZ O_SNAC1
        LDA ACH
        AND #$1F
        JNZ O_SNAC1
        NEXT
        LOOSE $0F
O_SNAC1:
        CLRAC
        SKIP
        PLACE $4F               ; 7700, SMA CLA
O_SMAC: LDA ACH
        AND #$10
        JNZ O_SNAC1
        JMP O_CLA
        PLACE $34               ; 7710, SPA CLA
O_SPAC: LDA ACH
        AND #$10
        JNZ O_CLA
        JMP O_SNAC1
        PLACE $54               ; 7610, SKP CLA
O_SKPC: CLRAC
        SKIP

; ---- The general way: one of the asked for things is true, or, with 010, none. The low byte is SMA SZA SNL rev OSR HLT 0 0
        PLACE $74
O_GEN2C:
        STA TL
        STC CNT,#1              ; CLA after the question
        JMP O_GEN2A
        PLACE $94
O_GEN2: STA TL
        STC CNT,#0
O_GEN2A:
        STC TH,#0
        LDA TL
        JNN O_S1
        LDA ACH
        AND #$10
        ORS TH
O_S1:   LDA TL
        AND #$40
        JZ  O_S2
        LDA ACH
        AND #$1F
        OR  ACL
        JNZ O_S2
        LDA #$10
        ORS TH
O_S2:   LDA TL
        AND #$20
        AND ACH
        ORS TH                  ; not 0: one of them is true
        LDA CNT
        JZ  O_S3
        CLRAC
O_S3:   LDA TL
        AND #4
        JNZ O_HLT
        LDA TL
        AND #$10
        JZ  O_S4
        LDA TH                  ; the other way round
        JZ  O_SKP
        JMP O_NOP
        LOOSE
O_S4:   LDA TH                  ; (OSR, "OR with the switches": they are all down)
        JNZ O_SKP
        JMP O_NOP

; ---- The third kind: MQ, a second register, which a program uses to put AC aside, and the extended arithmetic
        PLACE $3E               ; 7421, MQL: MQ = AC, and AC = 0
O_MQL:  LDA ACL
        STA MQLO
        LDA ACH
        AND #$1F
        STA MQHI
        STC GTFL,#0
        JMP O_CLA
        PLACE $5E               ; 7521, SWP: they change places
O_SWP:  LDA MQLO
        STA EL
        LDA ACL
        STA MQLO
        LDA EL
        STA ACL
        LDA MQHI
        STA EL
        LDA ACH
        AND #$1F
        STA MQHI
        XORS ACH                ; L alone
        LDA EL
        ORS ACH
        STC GTFL,#0
        NEXT
        PLACE $7E               ; 7501, MQA: AC = AC or MQ
O_MQA:  LDA MQLO
        ORS ACL
        LDA MQHI
        ORS ACH
        STC GTFL,#0
        NEXT

; ---- The general way. The low byte is MQA SCA MQL f f f 1 0
        PLACE $9E
O_GEN3C:
        STA TL
        CLRAC
        JMP O_GEN3A
        PLACE $BE
O_GEN3: STA TL
O_GEN3A:
        STC GTFL,#0
        LDA MQLO
        STA VL
        LDA MQHI
        STA VH
        LDA TL
        AND #$20
        JZ  O_M1
        LDA ACL                 ; MQL
        STA MQLO
        LDA ACH
        AND #$1F
        STA MQHI
        CLRAC
O_M1:   LDA TL
        JNN O_M2
        LDA VL                  ; MQA, with MQ as it was
        ORS ACL
        LDA VH
        ORS ACH
O_M2:   LDA TL
        AND #$40
        JZ  O_M3
        LDA SCN                 ; SCA: AC or the step counter
        ADD A
        ORS ACL
O_M3:   LDA TL
        AND #$1C
        JZ  O_NOP
        XOR #$10
        JZ  E_NMI
        LDA #2                  ; for all the others a number comes after the instruction: VL and VH
        ADDS PCL
        JC  O_M5
        LMP
O_M4:   LDA M+
        STA VL
        LDA PCL+
        LMP
        INM
        LDA M+
        STA VH
        LDA TL
        AND #$1C
        XOR #$04
        JZ  E_SCL
        XOR #$0C                ; ($08)
        JZ  E_MUY
        XOR #$04                ; ($0C)
        JZ  E_DVI
        XOR #$18                ; ($14)
        JZ  E_SHL
        XOR #$0C                ; ($18)
        JZ  E_ASR
        JMP E_LSR
        LOOSE
O_M5:   INC PCH                 ; the number is in the next page: PC goes there now, and NEXT goes on from it
        AND #$1F
        JNZ O_M6
        LDA IFB
        STA PCH
O_M6:   LDA PCH
        STA CPH
        LDA EV
        JNZ O_M7
        LDA PCH
        STA JPH
O_M7:   LDA PCL+
        LMP
        JMP O_M4

; ---- SCL: the step counter = the number, all its bits the other way round
        LOOSE
E_SCL:  LDA #0
        ADD VL
        SHR A
        AND #$1F
        XOR #$1F
        STA SCN
        NEXT

; ---- One place to the right: AC and MQ, 24 bits. What is in AC's bit 5 comes in at the top
        MACRO RIGHT24
        LDA ACH
        AND #$3F
        SHR A                   ; (what the carry brings in at the top is taken off by the AND, the next time)
        STA ACH
        LDA ACL
        SHR A                   ; AC's w0 is in bit 0
        STA ACL
        AND #1
        JZ  R0\1
        DEC ACL
        LDA #$20                ; to MQ's top, one above it
        ORS MQHI
R0\1:   LDA MQHI
        ADD #0
        SHR A
        STA MQHI
        LDA MQLO
        SHR A
        AND #$FE                ; MQ's w0 falls out
        STA MQLO
        ENDM

; ---- MUY: AC and MQ = MQ x the number + AC. As on paper, from the last digit: twelve times, if MQ's last bit is 1, the number is added
;      to AC, and then both go one to the right. The product's low half pushes MQ out
        LOOSE
E_MUY:  LDA ACH
        AND #$1F
        STA ACH
        STC CNT,#$F4            ; -12
E_MUY1: LDA MQLO
        AND #2
        JZ  E_MUY2
        LDA VL
        ADDS ACL
        LDA VH
        ADCS ACH                ; (the sum has 13 bits, and the 13th is where RIGHT24 wants it)
E_MUY2: RIGHT24 MU
        INC CNT
        JNZ E_MUY1
        STC SCN,#12
        LDA ACH
        AND #$1F
        STA ACH                 ; L = 0
        NEXT

; ---- One place to the left: L, AC and MQ, 25 bits
        MACRO LEFT24
        LDA MQLO
        ADDS MQLO
        LDA MQHI
        ADC A
        STA MQHI                ; what goes over to AC is in bit 5
        AND #$20
        JZ  L0\1                ; (0, and the carry is off: MQHI is below $20)
        XORS MQHI
        LEFT
        LDA #2
        ADDS ACL
        JMP L1\1
        LOOSE
L0\1:   LEFT
L1\1:
        ENDM

; ---- DVI: AC and MQ divided by the number. MQ = the answer, and AC what is left. If the answer would not fit, L = 1
        LOOSE
E_DVI:  LDA ACH
        AND #$1F
        STA ACH                 ; L = 0
        LDA ACL
        SUB VL
        LDA ACH
        SBB VH
        JNC E_DVI9              ; AC is the number or more: too big
        STC CNT,#$F4
E_DVI1: LDA MQLO                ; one to the left, as LEFT24
        ADDS MQLO
        LDA MQHI
        ADC A
        STA MQHI
        AND #$20
        JZ  E_DVI2
        XORS MQHI
        LEFT
        LDA #2
        ADDS ACL
        JMP E_DVI3
        LOOSE
E_DVI2: LEFT
E_DVI3: LDA ACL                 ; does the number go into it? AC has 13 bits here
        SUB VL
        STA TL
        LDA ACH
        SBB VH
        JC  E_DVI4
        STA ACH
        LDA TL
        STA ACL
        LDA #2
        ORS MQLO
E_DVI4: INC CNT
        JNZ E_DVI1
        STC SCN,#13
        NEXT
        LOOSE
E_DVI9: LDA #$20
        ORS ACH
        LDA MQLO                ; MQ goes one to the left, and a 1 comes in
        ADDS MQLO
        LDA MQHI
        ADC A
        AND #$1F
        STA MQHI
        LDA #2
        ORS MQLO
        STC SCN,#0
        NEXT

; ---- NMI, "normalize": to the left until the two top bits of AC are not the same, and the step counter says how often. For numbers with
;      decimals. It stops too if there is nothing below those two bits
        LOOSE
E_NMI:  STC SCN,#0
E_NMI1: LDA ACH
        AND #$18
        JZ  E_NMI2
        XOR #$18
        JNZ O_NOP
E_NMI2: LDA ACH
        AND #$07
        OR  ACL
        OR  MQLO
        OR  MQHI
        JZ  O_NOP
        CALL SHL1
        INC SCN
        JMP E_NMI1
        LOOSE
SHL1:   LEFT24 SH
        RET SHL1

; ---- The three that shift: by the number's last five bits, + 1. CNT counts up to 0
        LOOSE
ECOUNT: STC SCN,#0
        LDA VL
        AND #$3E
        ADD #2                  ; twice (n + 1)
        XOR #$FF
        ADD #1
        STA CNT                 ; and it is counted by twos
        RET ECOUNT
        LOOSE
E_SHL:  CALL ECOUNT
E_SHL1: CALL SHL1
        LDA #2
        ADDS CNT
        JNZ E_SHL1
        NEXT
        LOOSE
E_LSR:  CALL ECOUNT             ; 0 comes in at the top, and L = 0
E_LSR1: LDA ACH
        AND #$1F
        STA ACH
        CALL SHR1
        LDA #2
        ADDS CNT
        JNZ E_LSR1
        LDA ACH
        AND #$1F
        STA ACH
        NEXT
        LOOSE
SHR1:   RIGHT24 RI
        RET SHR1
        LOOSE
E_ASR:  CALL ECOUNT             ; the sign comes in at the top, and L = the sign
E_ASR1: LDA ACH
        AND #$1F
        STA ACH
        AND #$10
        ADD A
        ORS ACH
        CALL SHR1
        LDA #2
        ADDS CNT
        JNZ E_ASR1
        LDA ACH
        AND #$1F
        STA ACH
        AND #$10
        ADD A
        ORS ACH
        NEXT

; ============================================================
;  IOT, "input and output transfer": 6ddp, where dd is the device and p what it is to do
; ============================================================
        PLACE $18               ; 6000 to 6177
        LML A,#>T60
        DISP
        PLACE $19               ; 6200 to 6377: the fields
        LML A,#>T62
        DISP
        PLACE $1A               ; 6400 to 6577: nothing is there. No skip, and AC stays
        NEXT
        PLACE $1B               ; 6600 to 6777: the disk is 6741 to 6747
        STA TL
        AND #$F0
        XOR #$C0
        JZ  RKIOT
        NEXT

; ---- 62f1, CDF: the data field is f. Three of a hundred instructions, so each f has its own
        MACRO CDF
        STC DFB,#$\1
        NEXT
        ENDM
        PLACE $30
D_0:    CDF 00
        PLACE $50
D_1:    CDF 20
        PLACE $70
D_2:    CDF 40
        PLACE $90
D_3:    CDF 60
        PLACE $B0
D_4:    CDF 80
        PLACE $D0
D_5:    CDF A0
        PLACE $F0
D_6:    CDF C0
        PLACE $58
D_7:    CDF E0

        PLACE $78               ; 62f3, CDF CIF: both. The low byte is 0fff0110
D_CDI:  AND #$70
        ADD A
        STA DFB
        JMP D_CIF1
        PLACE $98               ; 62f2, CIF: the next jump goes to field f
D_CIF:  AND #$70
        ADD A
D_CIF1: STA IBB
        XOR IFB
        OR  EV
        JZ  O_NOP               ; it is the same field, and interrupts are off: nothing to wait for
D_WAIT: LDA #1
        OR  EV
        STA EV
        LDA #>NOJUMP
        STA JPH
        STC TURN,#$FF
        NEXT

        PLACE $B8               ; 6214, RDF: AC or the data field, at 000 070
D_RDF:  LDA DFB
        JMP D_RIF1
        PLACE $D8               ; 6224, RIF: the instructions' field
D_RIF:  LDA IFB
D_RIF1: ADD #0
        SHR A
        ORS ACL
        NEXT
        PLACE $F8               ; 6234, RIB: the two that the interrupt put away
D_RIB:  LDA SFB
        ORS ACL
        NEXT
        PLACE $35               ; 6244, RMF: and back with them, the instructions' field at the next jump
D_RMF:  LDA SFB
        STA EL
        JMP D_BACK
; ---- Both fields from EL, 0iiiddd0
        LOOSE
D_BACK: LDA EL
        AND #$0E
        ADD A
        ADD A
        ADD A
        ADD A
        STA DFB
        LDA EL
        AND #$70
        ADD A
        STA IBB
        JMP D_WAIT

        PLACE $39               ; 6000, SKON: skip if interrupts are on, and turn them off
P_SKON: LDA EV
        AND #2
        JZ  O_NOP
        CALL IOFF
        SKIP
        PLACE $3A               ; 6002, IOF: interrupts off
P_IOF:  CALL IOFF
        NEXT
        LOOSE
IOFF:   LDA EV
        AND #1
        STA EV
        JNZ IOFF1
        LDA PCH
        STA JPH
IOFF1:  RET IOFF
        PLACE $3B               ; 6001, ION: interrupts on, after the next instruction. They come at a jump, so that is so by itself
P_ION:  LDA #2
        OR  EV
        STA EV
        LDA #>NOJUMP
        STA JPH
        STC TURN,#$FF
        NEXT
        PLACE $5B               ; 6003, SRQ: skip if a device asks for an interrupt
P_SRQ:  CALL POLL
        LDA FLG
        AND IEN
        JNZ O_SKP
        NEXT
        PLACE $7B               ; 6004, GTF: AC = L, GT, "somebody asks", 0, ION, 0, and the two fields that were put away
P_GTF:  CALL POLL
        LDA SFB
        STA ACL                 ; bits 6 to 1. (ION is 0200, which is w7: the high byte's bit 0)
        LDA ACH
        AND #$20
        STA ACH
        JZ  P_GTF1
        LDA #$10
        ORS ACH
P_GTF1: LDA GTFL
        JZ  P_GTF2
        LDA #$08
        ORS ACH
P_GTF2: LDA FLG
        AND IEN
        JZ  P_GTF3
        LDA #$04
        ORS ACH
P_GTF3: LDA EV
        AND #2
        JZ  O_NOP
        LDA #$01
        ORS ACH
        NEXT
        PLACE $9B               ; 6005, RTF: the other way. Interrupts on, but not before a jump
P_RTF:  LDA #0
        STA GTFL
        LDA ACH
        AND #$08
        JZ  P_RTF1
        STC GTFL,#1
P_RTF1: LDA ACH
        AND #$1F
        STA ACH
        AND #$10
        ADD A
        ORS ACH                 ; L = the top bit
        LDA #2
        OR  EV
        STA EV
        LDA ACL
        STA EL
        JMP D_BACK
        PLACE $BB               ; 6006, SGT: skip if GT
P_SGT:  LDA GTFL
        JNZ O_SKP
        NEXT
        PLACE $DB               ; 6007, CAF: all flags and all devices as after the start. AC and L are 0
P_CAF:  STC ACL,#0
        STC ACH,#0
        STC GTFL,#0
        CALL DEVRST
        CALL IOFF
        NEXT

; ---- 03, the keyboard
        PLACE $59               ; 6030, KCF: the key is taken
K_KCF:  LDA #$FF-F_KEY
        AND FLG
        STA FLG
        NEXT
        PLACE $79               ; 6031, KSF: skip if there is a key
K_KSF:  CALL KEYIN
        LDA FLG
        SHR A
        JC  O_SKP
        NEXT
        PLACE $99               ; 6032, KCC: the key is taken, and AC = 0
K_KCC:  LDA #$FF-F_KEY
        AND FLG
        STA FLG
        JMP O_CLA
        PLACE $B9               ; 6034, KRS: AC or the key. The flag stays, so this is only a look
K_KRS:  CALL KEYIN
KRS1:   LDA KBUF
        ADD A
        ORS ACL
        JNC O_NOP
        LDA #1                  ; its eighth bit is always on, as on a Teletype
        ORS ACH
        NEXT
        PLACE $D9               ; 6035, KIE: may keyboard and printer interrupt? AC's last bit says
K_KIE:  LDA ACL
        AND #2
        JZ  K_KIE1
        LDA #F_KEY+F_PR
        ORS IEN
        NEXT
        LOOSE
K_KIE1: LDA #F_RK
        AND IEN
        STA IEN
        NEXT
        PLACE $F9               ; 6036, KRB: AC = the key, and it is taken
K_KRB:  CLRAC
        LDA #$FF-F_KEY
        AND FLG
        STA FLG
        JMP KRS1

; ---- 04, the printer: today the screen
        PLACE $5A               ; 6040, TFL: say that it is ready
T_TFL:  LDA #F_PR
        ORS FLG
        NEXT
        PLACE $7A               ; 6041, TSF: skip if it is ready
T_TSF:  CALL TXREADY
        LDA FLG
        AND #F_PR
        JNZ O_SKP
        NEXT
        PLACE $9A               ; 6042, TCF
T_TCF:  LDA #$FF-F_PR
        AND FLG
        STA FLG
        NEXT
        PLACE $BA               ; 6044, TPC: print AC's last 7 bits
T_TPC:  LDA ACL
        SHR A
        AND #$7F
        CALL SEND
        STC TWT,#1
        NEXT
        PLACE $DA               ; 6045, SPI: skip if one of the two asks for an interrupt
T_SPI:  CALL POLL
        LDA FLG
        AND IEN
        AND #F_KEY+F_PR
        JNZ O_SKP
        NEXT
        PLACE $FA               ; 6046, TLS: TCF and TPC
T_TLS:  LDA #$FF-F_PR
        AND FLG
        STA FLG
        JMP T_TPC

; ---- POLL: is there something new, from the keyboard or for the printer?
        LOOSE
POLL:   CALL KEYIN
        CALL TXREADY
        RET POLL

; ---- KEYIN: a key from the UART, if the program has taken the last one. OS/8 knows no small letters: they are made capital ones.
;      And it takes back a character by the key Delete, which most keyboards call Backspace today, with another code: 8. So 8 is made that
;      one, $7F. Bit 7 is on, as a Teletype sends it.
;
;      On a PDP-8 a new key takes the place of the last one, taken or not. OS/8 counts on that: a program that works looks at the key now and
;      then, by KRS, and takes it only if it is Ctrl-C. So a key that nobody wants may not stand in the way of Ctrl-C. But then most of a text
;      that is pasted would be lost, for it comes faster than a program works. So a key is safe until it was looked at KEYLKS times
KEYLKS  = 64
        LOOSE
KEYIN:  LDA FLG
        SHR A
        JNC KEYIN0
        INC KLEFT
        JNZ KEYIN9
        STC KLEFT,#$FF          ; from now on every look counts
KEYIN0: LDA STQR                ; Is there something that the page at the start types? OS/8 drops a key that comes while it is busy,
        JZ  KEYIN4              ;   so it gets one when it has looked for it 256 times, and did nothing else
        INC STLOOKS
        JNZ KEYIN9
        CALL STMORE
        JNZ KEYIN5
KEYIN4: LDA LSR
        SHR A
        JNC KEYIN9
        LDA RBR
        STFIRST                 ; (only the very first key after power-on or reset is looked at)
KEYIN5: AND #$7F
        STA KBUF
        STC KLEFT,#$100-KEYLKS
        LDA KBUF
        XOR #$08
        JNZ KEYIN2
        STC KBUF,#$7F
KEYIN2: LDA KBUF
        SUB #'a'
        JC  KEYIN1
        SUB #26
        JNC KEYIN1
        LDA #$20
        XORS KBUF
KEYIN1: LDA #$80
        ORS KBUF
        LDA #F_KEY
        ORS FLG
KEYIN9: RET KEYIN

; ---- TXREADY: a character was sent. Can the UART take the next? It holds 16, and says only when all have gone. The program is told when
;      it asks, and not before: some programs send a character, clear the flag, and then wait for it
        LOOSE
TXREADY:
        LDA TWT
        JZ  TXR9
        LDA TXN
        SUB #16
        JC  TXR1
        LDA LSR
        AND #$20
        JZ  TXR9
        STC TXN,#0
TXR1:   LDA #F_PR
        ORS FLG
        STC TWT,#0
TXR9:   RET TXREADY

; ---- SEND: A to the UART, when it has room
        LOOSE
SEND:   STA OUTB
        STC STLOOKS,#0
        LDA TXN
        SUB #16
        JC  SEND2
SEND1:  LDA LSR
        AND #$20
        JZ  SEND1
        STC TXN,#0
SEND2:  INC TXN
        LDA OUTB
        STA RBR
        RET SEND

; ---- DEVRST: all devices as after the start
        LOOSE
DEVRST: STC FLG,#0
        STC KBUF,#0
        STC TWT,#0
        STC IEN,#F_KEY+F_PR
        LDM RSL
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        RET DEVRST

; ============================================================
;  THE DISK: an RK8E with two RK05 drives of 6,496 sectors, 256 words each. A sector of a drive is one of the card's: sector s of drive d
;  is the card's $078000 + 8,192 d + s. A word is two bytes there, low one first, and not shifted: so a disk is as everybody else has it.
;  A transfer is done when the instruction that starts it is
; ============================================================
        LOOSE
RKIOT:  LDA TL                  ; 1100ppp0
        AND #$0E
        XOR #$02
        JZ  RK_SKP
        XOR #$06                ; ($04)
        JZ  RK_CLR
        XOR #$02                ; ($06)
        JZ  RK_GO
        XOR #$0E                ; ($08)
        JZ  RK_CA
        XOR #$02                ; ($0A)
        JZ  RK_ST
        XOR #$06                ; ($0C)
        JZ  RK_CMD
        XOR #$02                ; ($0E): 6747, DMAN, for whoever repairs it
        JZ  O_CLA
        NEXT                    ; 6740

        LOOSE
RK_SKP: LDA FLG                 ; 6741, DSKP: skip if it is done, or something is wrong
        AND #F_RK
        JNZ O_SKP
        NEXT

        LOOSE
RK_CLR: STC RSL,#0,#0           ; 6742, DCLR: clear. AC says what
        LDA #$FF-F_RK
        AND FLG
        STA FLG
        LDA ACL
        AND #$06
        XOR #$02
        JZ  RK_CL1
        XOR #$06
        JNZ O_CLA               ; 0 and 3: only the status
        CALL RKTHERE            ; 2: the arm goes home. Is there such a drive?
        JZ  RK_CL2
        CALL RKNONE
RK_CL2: CALL RKDONE
        JMP O_CLA
        LOOSE
RK_CL1: LDM RCL                 ; 1: the registers
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        LDA #$FF-F_RK
        AND IEN
        STA IEN
        JMP O_CLA

        LOOSE
RK_CA:  LDA ACL                 ; 6744, DLCA: where in memory
        STA RML
        LDA ACH
        AND #$1F
        STA RMH
        JMP O_CLA

        LOOSE
RK_ST:  LDA RSH                 ; 6745, DRST: AC = the status. "Not ready" is as it is now
        AND #$16
        STA RSH
        CALL RKTHERE
        JZ  RK_ST1
        LDA #1
        ORS RSH
RK_ST1: LDA RSL
        STA ACL
        LDA ACH
        AND #$20
        OR  RSH
        STA ACH
        NEXT

        LOOSE
RK_CMD: LDA ACL                 ; 6746, DLDC: the command. fff i s, and h 0 mmm dd c: what to do, may it interrupt, half a sector, which field,
        STA RCL                 ;   which drive, and the sector's top bit
        LDA ACH
        AND #$1F
        STA RCH
        STC RSL,#0,#0
        LDA #$FF-F_RK
        AND FLG
        STA FLG
        LDA #$FF-F_RK
        AND IEN
        STA IEN
        LDA RCH
        AND #$02
        JZ  O_CLA
        LDA #F_RK
        ORS IEN
        JMP O_CLA

; ---- RKTHERE: A = 0 if the drive that the command names is one of the two
        LOOSE
RKTHERE:
        LDA RCL
        AND #$08                ; (drives 2 and 3)
        RET RKTHERE
; ---- RKNONE: the status "not ready" and "something is wrong with the drive"
        LOOSE
RKNONE: LDA #1
        ORS RSH
RKBAD:  LDA #4
        ORS RSL
        RET RKNONE
        LOOSE
RKDONE: LDA #$10
        ORS RSH
        LDA #F_RK
        ORS FLG
        RET RKDONE

; ---- 6743, DLAG: which sector, and go
        LOOSE
RK_GO:  LDA ACL
        STA RDL
        LDA ACH
        AND #$1F
        STA RDH
        STC ACL,#0
        XORS M+                 ; (AC = 0, as in STORE)
        CALL RKDO
        NEXT

        LOOSE
RKDO:   CALL RKTHERE
        JNZ RKDO8
        LDA #0                  ; the sector: C3 and C4 = its number, 13 bits
        ADD RDH
        SHR A                   ; w7 is the carry
        STA C3
        LDA RDL
        SHR A
        STA C4
        LDA RCL
        AND #$02
        JZ  RKDO1
        LDA #$10                ; the top bit is in the command
        ORS C3
RKDO1:  LDA C4                  ; 6,496 is $1960
        SUB #$60
        LDA C3
        SBB #$19
        JNC RKDO7
        LDA RCL                 ; the drive, x 8,192
        AND #$04
        JZ  RKDO2
        LDA #$20
        ORS C3
RKDO2:  LDA #$80
        ORS C3
        STC C2,#$07
        LDA RCH                 ; what to do
        AND #$1C
        STC RKWR,#0
        AND #$18
        JZ  RKDO3               ; 0 and 1: read
        XOR #$10
        JNZ RKDO9               ; 2, 3, 6 and 7: "write protect" and "go to the track". Nothing to do here
        STC RKWR,#1             ; 4 and 5: write
RKDO3:  STC SDTRY,#2
RKDO4:  STC STLOOKS,#0
        LDA SDUP
        JNZ RKDO5
        CALL SDINIT
RKDO5:  LDA RML                 ; where in memory
        STA BL
        LDA RCL
        AND #$70
        ADD A
        OR  RMH
        STA BH
        LDA RKWR
        JNZ RKDO6
        CALL SDRD
        JMP RKDOE
        LOOSE
RKDO6:  CALL SDWR
RKDOE:  LDA BL                  ; the address went on with it
        STA RML
        LDA BH
        AND #$1F
        STA RMH
RKDO9:  CALL RKDONE
        RET RKDO
        LOOSE
RKDO7:  CALL RKNONE/RKBAD
        JMP RKDO9
        LOOSE
RKDO8:  CALL RKNONE
        JMP RKDO9

; ============================================================
;  THE CARD. docs/sd-card.md walks through what goes over the wires. MCR also holds flow control, $22, and every byte stored
;  there has it. A 1 in its bits 0, 2 and 3 is a low pin: data to the card, clock, and select.
;
;  One byte each way: A = the byte to send, and then the byte that came. CALL SDX/SDRCV sends $FF, which is how a byte is
;  fetched. CALL SDX/SDOFF lets go of the card first, and gives it eight clocks that it does nothing with.
;  This is the slow way, 25 steps a bit, which is 295 kHz: a card may be started with anything up to 400. A sector goes by the two
;  routines below, SDGET and SDPUT. (All of it is as in the PDP-11's ROM)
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
SDINIT: LDA C2                  ; (the sector's number is there already)
        STA VL
        LDA C3
        STA VH
        LDA C4
        STA YL
        STC SDSEL,#$27          ; the card is let go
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
        LDA VL
        STA C2
        LDA VH
        STA C3
        LDA YL
        STA C4
        RET SDINIT

; ---- The card failed: let go of it, start it again, and try the sector once more. If that fails too, the disk says that the drive is not
;      ready
        LOOSE
SDERR:  CALL SDX/SDOFF
        LDA SDUP
        STA SBYTE
        STC SDUP,#0
        LDA STON
        JNZ STCARD1
        LDA SBYTE
        JZ  RKDO8               ; (it did not even start)
        DEC SDTRY
        JNZ RKDO4
        JMP RKDO8

; ---- SDGET: A = a byte of a sector.
;      The quickest way to take a bit is to look at it and JUMP: where the program is then says what has come, and nothing has to be
;      shifted. Four bits make 16 ways, so there is a tree of jumps for the byte's upper half and one for the lower.
;      15 steps a bit, which is 491 kHz. A started card takes 25 MHz. The carry stays as it was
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
        MACRO HIGHN             ; the upper half is \1
        LDA #$\10
        STA SDS
        JMP SDLOW
        ENDM
        MACRO HIGH2             ; the last bit of the upper half. \1 if it is 1, and \2 if not
        BRANCH H\2
        HIGHN \1
        LOOSE
H\2:    CLOCK
        HIGHN \2
        ENDM
        MACRO LOWN              ; the lower half is \1
        LDA #$0\1
        XOR SDS
        RET SDGET
        ENDM
        MACRO LOW2
        LDA MSR
        JN  L\2
        LOWN \1
        LOOSE
L\2:    LOWN \2
        ENDM

        LOOSE
SDGET:  CLOCK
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

; ---- SDRD: sector C2 C3 C4 to the words from BL and BH. If RCL's top bit is on, only its first half goes to memory
        LOOSE
SDRD:   LDA #$51                ; command 17
        CALL SDCMD
        XOR #$FF
        JNZ SDERR               ; its answer must be 0
        CALL SDCMD/SDWAIT       ; the card says $FE when it has found the sector
        XOR #$01
        JNZ SDERR
        STC WCNT,#0
SDRD1:  LDA WCNT
        AND RCL
        JN  SDRD5               ; (the second half, and it is not wanted)
        LDA BH
        ADD #$20
        JC  SDRD6
        LDA BH
        PLANT BL
        CALL SDGET              ; w7 to w0
        ADD A                   ; up by one, and w7 is the carry. (Nothing on the way to the next byte changes it)
        LML BL,#>SCR
        LMH M+
        STA M+
        CALL SDGET
        AND #$0F
        ADC A
        LML BL,#>SCR
        INM
        LMH M+
        STA M+
SDRD2:  CALL SDSTEP
SDRD3:  INC WCNT
        JNZ SDRD1
        CALL SDX/SDRCV          ; two bytes of checksum, which nothing looks at
        CALL SDX/SDRCV
        CALL SDX/SDOFF
        RET SDRD
        LOOSE
SDRD5:  CALL SDGET
        CALL SDGET
        JMP SDRD3
        LOOSE
SDRD6:  CALL SDGET              ; to field 7
        ADD A
        STA VL
        CALL SDGET
        AND #$0F
        ADC A
        STA VH
        CALL WR7
        JMP SDRD2

; ---- The page at the start, with its text, OS8.TXT
        MACRO STNAME
        AT  SDNAME
        TEXT "OS8.TXT\0"
        ENDM
        MACRO STREAD
        CALL STSECT
        ENDM
        INCLUDE ../../shared/start-disk.asm
        LOOSE
STCARD: STC STON,#1             ; (if the card fails now, SDERR ends this)
        LDM C2                  ; (SDINIT keeps the sector's number, and there is none yet)
        STI #0
        STI #0
        STI #0
        CALL SDINIT
        CALL STPAGE
STCARD1:
        STC STON,#0
        RET STCARD
; ---- STSECT: sector C2 C3 C4 to the 512 bytes at SDBUF, as it is. (SDRD makes words of 12 bits)
        LOOSE
STSECT: LDA #$51                ; command 17
        CALL SDCMD
        XOR #$FF
        JNZ SDERR
        CALL SDCMD/SDWAIT
        XOR #$01
        JNZ SDERR
        STC BL,#<SDBUF,#>SDBUF  ; (and BH)
STSECT1:
        LDA BH
        PLANT BL
        CALL SDGET
        LML BL,#>SCR
        LMH M+
        STA M+
        INC BL
        JNZ STSECT1
        INC BH
        XOR #>SDBUF+512
        JNZ STSECT1
        CALL SDX/SDRCV          ; two bytes of checksum, which nothing looks at
        CALL SDX/SDRCV
        CALL SDX/SDOFF
        RET STSECT

; ---- SDSTEP: BL and BH on by a word. At a field's end round to its beginning
        LOOSE
SDSTEP: LDA #2
        ADDS BL
        JNC SDSTEP9
        INC BH
        AND #$1F
        JNZ SDSTEP9
        LDA #$E0
        ADDS BH
SDSTEP9:
        RET SDSTEP

; ---- SDPUT: A to the card. 17 steps a bit
        MACRO BITS
        LDA SDS
        ADDS SDS                ; the top bit is in the carry
        LDA #$2F
        SBB #0
        STA MCR
        AND #$FB
        STA MCR
        ENDM
        LOOSE
SDPUT:  STA SDS
        BITS
        BITS
        BITS
        BITS
        BITS
        BITS
        BITS
        BITS
        RET SDPUT

; ---- SDWR: the words from BL and BH to sector C2 C3 C4. After half a sector the rest is 0
        LOOSE
SDWR:   LDA #$58                ; command 24
        CALL SDCMD
        XOR #$FF
        JNZ SDERR
        CALL SDX/SDRCV          ; a byte's gap, and then $FE says that the sector follows
        LDA #$FE
        CALL SDX
        STC WCNT,#0
SDWR1:  LDA WCNT
        AND RCL
        JN  SDWR5
        LDA BH
        ADD #$20
        JC  SDWR6
        LDA BL+
        LMPA
        STA VL
        LDA BL+
        LMP
        INM
        LDA M+
        STA VH
SDWR2:  LDA #0                  ; down by one again
        ADD VH
        SHR A
        STA VH
        LDA VL
        SHR A
        CALL SDPUT
        LDA VH
        CALL SDPUT
        CALL SDSTEP
SDWR3:  INC WCNT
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
        LOOSE
SDWR5:  LDA #0
        CALL SDPUT
        LDA #0
        CALL SDPUT
        JMP SDWR3
        LOOSE
SDWR6:  CALL RD7
        JMP SDWR2

; ============================================================
;  A FEW WORDS OF THE ROM'S OWN
; ============================================================

; ---- SAY: send the text at SCR, up to a 0
        LOOSE
SAY:    STC EL,#0
SAY1:   LML EL,#>SCR
        LDA M+
        JZ  SAY2
        CALL SEND
        INC EL
        JMP SAY1
        LOOSE
SAY2:   RET SAY
        LOOSE
KEY:    LDA LSR                 ; wait for a key
        SHR A
        JNC KEY
        LDA RBR
        STFIRST                 ; (Esc: the page. All else begins again)
        RET KEY

; ---- HLT: say where, and wait for a key. Then it all begins again, as with the reset button
        PLACE $D4
O_HLT:  LML #0,#>SCR
        TEXT "\r\nHLT at \0"
        CALL SAY
        LDA PCH                 ; where: PC, or, in field 7, SPL and CPH
        XOR #$FE
        JZ  HLT1
        LDA PCL
        STA SPL
HLT1:   LDA IFB
        ADD #0
        SHR A
        SHR A
        SHR A
        SHR A
        SHR A
        OR  #'0'
        CALL SEND
        LDA CPH                 ; five digits: the field, and four times three bits
        AND #$1F
        STA VH
        STC CNT,#4
        LDA SPL                 ; first up by three, to the top of the two bytes
        STA VL
        CALL UP3
HLT2:   LDA VH                  ; bits 7 to 5 are the next digit
        SHR A
        SHR A
        SHR A
        SHR A
        SHR A
        AND #7                  ; (what fell out below came in at the top again)
        OR  #'0'
        CALL SEND
        CALL UP3
        DEC CNT
        JNZ HLT2
AGAIN:  CALL KEY
        JMP COLD
        LOOSE
UP3:    LDA VL
        ADDS VL
        LDA VH
        ADCS VH
        LDA VL
        ADDS VL
        LDA VH
        ADCS VH
        LDA VL
        ADDS VL
        LDA VH
        ADCS VH
        RET UP3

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
        STC TXN,#16
        STC SDUP,#0
        CALL TABLES
        CALL STCARD             ; "how this works" comes first, if the card has the text
        LDA SDUP
        JZ  NOCARD
; ---- What the key LOAD did: the disk's first sector goes to 0, and is started there. All memory is 0 before
BOOT:   CALL CLEAR
        CALL DEVRST
        LDA #0
        STA ACL
        STA ACH
        STA IFB
        STA IBB
        STA DFB
        STA EV
        STA PL
        STA PH
        STC MQLO,#0,#0
        STC SCN,#0
        STC GTFL,#0
        STC SFB,#0
        CALL RKDO
        LDA RSL
        JNZ NOCARD
        LML #0,#0               ; a disk that can be started begins with an instruction, and an empty one with 0
        LDA M+
        OR  M+
        JZ  NODISK
        CALL DEVRST
        LDA #0
        STA PL
        STA PH
        JMP GOTO

        LOOSE
NOCARD: LML #0,#>SCR
        TEXT "No card. Put one in and press a key\r\n\0"
        JMP NODISK1
        LOOSE
NODISK: LML #0,#>SCR
        TEXT "No PDP-8 disk on the card. tools/card.py puts OS/8 there: it is os8.rk05.gz in banks/computers/pdp8/software."
        TEXT "\r\nThen press a key\r\n\0"
NODISK1:
        CALL SAY
        JMP AGAIN

; ---- CLEAR: the PDP-8's memory is 0, up to $F7FF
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
        XOR #$F8
        JNZ CLEAR1
        RET CLEAR

; ---- The tables. First every instruction goes the general way, and then come those that have a way of their own
        MACRO T1
        LML #$\1,#>T70
        STI #@\2
        ENDM
        MACRO T2
        LML #$\1,#>T72
        STI #@\2
        ENDM
        MACRO T4
        LML #$\1,#>T74
        STI #@\2
        ENDM
        MACRO T6
        LML #$\1,#>T76
        STI #@\2
        ENDM
        MACRO D0
        LML #$\1,#>T60
        STI #@\2
        ENDM
        MACRO D2
        LML #$\1,#>T62
        STI #@\2
        ENDM
        LOOSE
TABLES: STC EL,#0
TAB1:   LML EL,#>T70
        STI #@O_GEN1
        STI #@EVJMP
        STI #@O_GEN1
        STI #@EVJMP
        LML EL,#>T72
        STI #@O_GEN1C
        INM
        STI #@O_GEN1C
        LML EL,#>T74            ; every second one has the last bit on: the third kind
        STI #@O_GEN2
        INM
        STI #@O_GEN3
        LML EL,#>T76
        STI #@O_GEN2C
        INM
        STI #@O_GEN3C
        LML EL,#>T60
        STI #@O_NOP
        INM
        STI #@O_NOP
        LML EL,#>T62
        STI #@O_NOP
        INM
        STI #@O_NOP
        LDA #4
        ADDS EL
        JNZ TAB1
        T1 00,O_NOP             ; the low byte is twice the last seven bits: 7004 is $08
        T1 02,O_IAC
        T1 08,O_RAL
        T1 0C,O_RTL
        T1 10,O_RAR
        T1 14,O_RTR
        T1 20,O_CML
        T1 40,O_CMA
        T1 42,O_CIA
        T1 80,O_CLL
        T1 88,O_CLRA
        T1 8C,O_CLRT
        T1 90,O_CRAR
        T1 94,O_CRTR
        T1 C2,O_CLCI
        T2 00,O_CLA
        T2 02,O_201
        T2 40,O_240
        T2 80,O_300
        T2 AC,O_326
        T2 B0,O_330
        T2 B4,O_332
        T2 C0,O_340
        T2 C8,O_344
        T2 CC,O_346
        T4 00,O_NOP
        T4 04,O_HLT
        T4 10,O_SKP
        T4 20,O_SNL
        T4 30,O_SZL
        T4 40,O_SZA
        T4 50,O_SNA
        T4 80,O_SMA
        T4 90,O_SPA
        T4 22,O_MQL
        T4 82,O_MQA
        T4 A2,O_SWP
        T6 00,O_CLA
        T6 10,O_SKPC
        T6 40,O_SZAC
        T6 50,O_SNAC
        T6 80,O_SMAC
        T6 90,O_SPAC
        D0 00,P_SKON
        D0 02,P_ION
        D0 04,P_IOF
        D0 06,P_SRQ
        D0 08,P_GTF
        D0 0A,P_RTF
        D0 0C,P_SGT
        D0 0E,P_CAF
        D0 30,K_KCF
        D0 32,K_KSF
        D0 34,K_KCC
        D0 38,K_KRS
        D0 3A,K_KIE
        D0 3C,K_KRB
        D0 40,T_TFL
        D0 42,T_TSF
        D0 44,T_TCF
        D0 48,T_TPC
        D0 4A,T_SPI
        D0 4C,T_TLS
        D2 02,D_0               ; 62f1 is $f2
        D2 12,D_1
        D2 22,D_2
        D2 32,D_3
        D2 42,D_4
        D2 52,D_5
        D2 62,D_6
        D2 72,D_7
        STC EL,#0
TAB2:   LML EL,#>T62            ; and 62f2 and 62f3, one for all f
        INM
        INM
        INM
        INM
        STI #@D_CIF
        INM
        STI #@D_CDI
        LDA #$10
        ADDS EL
        XOR #$80
        JNZ TAB2
        D2 18,D_RDF
        D2 28,D_RIF
        D2 38,D_RIB
        D2 48,D_RMF
        LDA #@STEP1             ; and the two words that stand after an instruction in field 7
        STA SLOT+3
        LDA #@STEP2
        STA SLOT+5
        RET TABLES
