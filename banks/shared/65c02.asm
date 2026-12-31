; ============================================================
;  A 65C02, WDC's: a 6502 with 59 instructions more. A ROM takes this file in, and is a computer that had such a chip:
;  the Apple 1 (ROM bank 11) and the KIM-1 (ROM bank 12). Each says for itself what is at the addresses that are more
;  than RAM. This file reads a 6502 program out of RAM, an instruction at a time, and does what each one says.
;  docs/apple1.md follows one instruction from its fetch to the next.
;
;  How to read an operand:
;     #n      the next byte of the program. #>name is the page of an address, #<name its low byte
;     name    a cell in page $FE. The first 16 are registers, and their instructions are shorter
;     name+   the same register, and MAR moves on to the cell after it. What follows counts on that
;     M+      the RAM byte MAR points at; MAR then moves on by one
;     A       the accumulator itself. The 6502's own A is the cell AA
;
;  docs/cheat-sheet.md has every instruction. These carry this ROM:
;     LML x,#p   MAR = page p, and x as the low half. x is a cell, or M+, or A. The 6502's zero page
;                is LML x,#0 and its stack LML SP,#1, and A is not needed for either
;     LMP        MAR's high half = the byte MAR points at, and its low half = A. After LDA PCL+
;                or ADDS PCL, MAR is on PCH and A is PCL: so LMP points MAR at the program
;     LMPA       LMP, and LDA M+ behind it: one instruction, a byte and a step less than the two
;     DISP       jump to the place that the RAM byte at MAR names, and move MAR on. DISP JNC does it
;                only if the carry is off. LMPD is LMP and DISP in one, with JNC, with JNZ or always
;     NXA PCL    PC goes on by one, all 16 bits of it. A = the byte there, and MAR is behind that byte
;     NXD PCL    PC goes on by one, and DISP. Once in 256 times, when PC has come to a new page, it does as NXA, and the
;                program goes on behind it
;     INM        move MAR on by one
;  PLACE $41  not an instruction: the piece from here to its first jump away stands at the
;             place that DISP reaches by the byte $41
;  LOOSE      not an instruction: the piece from here to its first jump away may stand anywhere
;             (LOOSE $10: anywhere in page $10, where jumps to it from the places there are a step shorter)
;  TWINS      not an instruction: a row of labels that do the same. A jump to the first goes to the nearest
;  A word in capitals that is none of these is a macro: they are below, after the cells.
;
;  FOUR THINGS HOLD IT UP.
;
;  1. The 6502's memory is the machine's RAM, address for address, all but page $FE.
;
;  2. A 6502 instruction's code is its handler's address. DISP takes the byte that MAR points at and
;     jumps to page (byte AND 31), low byte (byte): $A9 is done at $09A9. So there is no table to look
;     in, and MAR is left on the byte after the code: the number in LDA #n is just LDA M+. The price
;     is that the ROM is 256 places, 32 bytes apart, and every one belongs to a code. What does not
;     fit in 32 bytes goes on somewhere else. The assembler does that cutting (tools/asm.py), so this
;     source is in an order for reading, and the listing says where each line went.
;
;  3. A store to any address borrows a byte. To store A at TH and TL, MAR needs both while A is busy
;     holding the byte. MAR's low half can come from a cell. Its high half can only come from A, from
;     the ROM, or from the RAM byte MAR points at. So TH has to lie in RAM, in a page that the ROM can name,
;     at the place that TL names. No page is ours but $FE, so a byte of a page of the 6502's, SCR, is borrowed:
;     it is kept in OLD, TH is put there, MAR takes it from there, and then the byte goes back.
;     The macro STORE does it. Zero page and the stack need none of this: their page is known.
;     SCR is the page where the computer has what is more than RAM: a store there is looked at more closely anyway.
;     (tools/asm.py apple1.asm --set OWNPAGE makes another ROM, which keeps page $D1 for this and borrows
;     nothing. docs/apple1.md says what that gains, and what it costs)
;
;  4. Flags are not kept as a byte, and what is rarely asked for is worked out only then. See below.
;
;  THE FLAGS
;     ZR     zero means that the zero flag is on
;     NR     its top bit is the negative flag. (ZR and NR are the same byte but after BIT, PLP, RTI, TSB and TRB)
;     CF     ZERO means that the carry is ON, and $FF that it is off. Upside down, because a 6502 has its
;            carry upside down after a compare and a subtract: so there CF is this machine's borrow
;     DF     8: decimal mode. 0: not
;     IFL    4: interrupts off. Nothing interrupts here, but PHP shows it
;     VM VR VC   the overflow flag, which BVC, BVS and PHP work out from them (GETV). After an add they are
;            the number added, the sum, and CF as it was. With VC = 1, the flag is simply bit 6 of VM
;
;  AFTER EVERY INSTRUCTION PC goes on to the next, MAR is pointed there, and DISP. There are two ways, and every handler
;  ends with its own copy of the one that is shorter for it:
;     NEXT n     PC still names the code: it goes on by the instruction's length, 2 or 3. 9 steps
;     NEXT1      PC names the instruction's last byte: NXD, 6 steps. It is there from the start if the instruction has
;                only one byte, and else when NXA has fetched what is behind the code
;  NXA costs 4 steps more than LDA M+, which only takes the byte that MAR is on. So a number or an address in zero page
;  is read with LDA M+, with NEXT 2 behind it: 11 steps for the two, where NXA and NEXT1 are 12. For the two bytes of an
;  address that has to be put away it is the other way round. A store to TL takes MAR off the program, and to
;  point it there again (OPERAND) is 7 steps.
;
;  WHO LISTENS. If something on the expansion header asks, by /IRQ, only LMPD JNC and LMPD JNZ hear it: they do not jump.
;  So NEXT hears it, and a branch forwards that is taken, and JMP nn. NEXT1 and a branch backwards do not. Nothing
;  asks today: where they go then, to NEXTC and GO, nobody looks why they came.
;
;  WHAT THE ROM THAT TAKES THIS IN MUST GIVE, before the INCLUDE:
;     SCR        the page of addresses that are more than RAM: keys, a screen, a timer. A store borrows a byte of it
;     IOMASK     which low halves of an address are looked at more closely when an instruction reads from LDA nn and
;                its like: those that have none of these bits. The fewer they are the better, for each costs some
;                40 steps, in whatever page it is
;     BRAPAGE    the page for the rest of BRA: $00, where its place is, if there is room, for then the jumps to it are short
;     BITPAGE    and that for BBR and BBS backwards: $0F, if there is room
;     cells      the 16 registers and DF and IFL are given here. The rest, from $12 up, are the ROM's
;     RETURNS    cells for the ways back
;     macros     LOOPED label, at a jump backwards that is taken, with the offset in A, and JUMPED, in JMP nn. For a ROM
;                that has to do something now and then: a program that runs for ever goes through one of the two for ever.
;                They may be empty, and then cost nothing. LOOPED must leave A as it was. If it goes to its label instead,
;                the ROM does the jump: see kim1.asm. JUMPED comes when TL and PCH say where the JMP goes.
;                STAIN3: STA nn,X or STA nn,Y to page SCR. The address is in TH and TL, and the byte in AA
;  a file, stores.asm, in the ROM's own folder. It is taken in beside the other stores:
;     STOIOS     a store to page SCR: VV is the byte, and TH and TL the address. JMP STO3S if it is only RAM, and
;                NEXT1 at the end if not, for PC is on the instruction's last byte by then
;  and after the INCLUDE:
;     PIAR       a routine: A = the byte at the address after the code, for an address that IOMASK lets through. LDA nn
;                and its like call it
;     COLD       where the ROM starts: see BRK
; ============================================================

; ---- page $FE: the 16 registers. An instruction names one in its own byte, and is a byte and a step
;      shorter for it. 0 to 7 can also be XORed into A, added to with the carry, and set to a number:
;      so the numbers are there. 8 to 15 can also be a pointer that NXA and NXD walk along, and that is PC. The
;      others there are only loaded and stored.
XX      = $00           ; the 6502's X
YY      = $01           ; its Y
TL      = $02           ; an address being put together. The same: low, high
TH      = $03
CF      = $04           ; the carry flag, upside down
AA      = $05           ; the 6502's A
ZR      = $06           ; the zero flag
NR      = $07           ; the negative flag
PCL     = $08           ; the 6502's PC. The high byte must be the cell after the low one, and NXA and NXD take 8 to 15 only
PCH     = $09
SP      = $0A           ; its S
VV      = $0B           ; a byte to hand
OLD     = $0C           ; the byte that a store has borrowed
VM      = $0D           ; the overflow flag
VR      = $0E
VC      = $0F
; ---- and the other cells
DF      = $10           ; the decimal flag
IFL     = $11           ; the interrupt flag

; ============================================================
;  Macros
; ============================================================

; ---- The next instruction. \1 is how long this one was, 2 or 3: 9 steps.
;      If adding the length carries, PC has gone into the next page. Then LMPD does not jump, and the
;      jump after it goes to put PCH right: so that test costs no steps.
        MACRO NEXT
        LDA #\1
        ADDS PCL                ; A = PCL, and MAR is on PCH,
        LMPD JNC                ;   so MAR goes to the next code. That is the place its handler is at: go there
        JMP NEXTC
        ENDM
; ---- The same when PC is on the instruction's last byte: 6 steps. If PC has come to a new page, NXD has done all of it but the
;      jump. The two lines behind it do that
        MACRO NEXT1
        NXD PCL
        LDA PCL+
        LMPD
        ENDM

; ---- MAR = the byte after the code, or the one after that
        MACRO OPERAND
        LDA PCL+
        LMP
        INM
        ENDM

; ---- A is an answer: it goes to \1, and into the flags. 6 steps
        MACRO ANSWER
        STA \1
        STA ZR
        STA NR
        ENDM
        MACRO FLAGS
        STA ZR
        STA NR
        ENDM

; ---- This machine's carry goes into the 6502's. Upside down is how it is kept: see THE FLAGS
        MACRO CARRY             ; after an add or a shift
        SBB A                   ; A = $FF if there was a carry, and 0 if not
        XOR #$FF
        STA CF
        ENDM
        MACRO BORROW            ; after a compare: this machine's borrow is a 6502's carry upside down
        SBB A
        STA CF
        ENDM
        MACRO CARRYIN           ; this machine's carry = the 6502's
        LDA CF
        SUB #1
        ENDM

; ---- Where an instruction's byte is. Those that end in V leave it in A. Those that end in A leave its
;      address in TL and TH, for an instruction that stores.
        MACRO ZPV               ; LDA $12
        LML M+,#0
        LDA M+
        ENDM
        MACRO ZPIV              ; LDA $12,X       \1 is XX or YY
        LDA M+
        ADD \1                  ; (the sum stays in page 0, as on a 6502)
        LML A,#0
        LDA M+
        ENDM
        MACRO ABSA              ; STA $1234. PC is on the last byte afterwards: NEXT1 ends it
        NXA PCL
        STA TL
        NXA PCL
        STA TH
        ENDM
        MACRO ABSV              ; LDA $1234. If its low half could be that of an address that is more than RAM, \1 looks
        LDA M+                  ;   closer. IOMASK says which those are: the ones that have none of its bits
        LMP
        AND #IOMASK
        JZ  \1
        LDA M+
        ENDM
        MACRO ABSIA             ; STA $1234,X     \1 is XX or YY. The same
        NXA PCL
        ADD \1
        STA TL
        NXA PCL                 ; (the carry comes through)
        ADC #0
        STA TH
        ENDM
        MACRO ABSIV             ; LDA $1234,X. A is wanted for the high half, so the low one goes to MAR by itself. The same
        NXA PCL
        ADD \1
        STA TL
        NXA PCL
        ADC #0
        LML TL,#0
        LMH A
        LDA M+
        ENDM
        MACRO INDXV             ; LDA ($12,X)
        LDA M+
        ADD XX
        STA TL
        ADD #1
        LML A,#0
        LDA M+                  ; the pointer's high half
        STA TH
        LML TL,#0
        LDA M+                  ;   and its low half
        LDM TH
        LMPA
        ENDM
        MACRO INDXA             ; STA ($12,X)
        LDA M+
        ADD XX
        STA TL
        ADD #1
        LML A,#0
        LDA M+
        STA TH
        LML TL,#0
        LDA M+
        STA TL
        ENDM
; LDA ($12),Y: Y is in A before the pointer is looked at, so its low half is added straight from RAM, and
; MAR is left on its high half, which is where LMP wants it. If the sum carries, or the pointer is at $FF
; and so has its high half at $00, \1 does it the long way
        MACRO INDYV
        LDA M+
        STA TL
        XOR #$FF
        JZ  \1
        LDA YY
        LML TL,#0
        ADD M+
        JC  \1
        LMPA
        ENDM
; LDA ($12) is the same with nothing to add. Only a pointer at $FF goes the long way
        MACRO INDV
        LDA M+
        STA TL
        XOR #$FF
        JZ  \1
        LML TL,#0
        LDA M+
        LMPA
        ENDM
        MACRO INDYA             ; STA ($12),Y
        LDA M+
        STA TL
        ADD #1
        LML A,#0
        LDA M+
        STA TH
        LDA YY
        LML TL,#0
        ADD M+
        STA TL
        LDA TH
        ADC #0
        STA TH
        ENDM

; ---- Store the cell \2 at TH and TL. A is TH already. See 3, at the top. If TH is the page that it borrows
;      from, \1 does it. (With OWNPAGE nothing is borrowed: a page of RAM is lost to the 6502 instead, and a store to
;      an address that is worked out is about 20 steps shorter)
        IF OWNPAGE
        MACRO STORE
        LML TL,#OWN
        STA M+
        LDA \2
        LML TL,#OWN
        LMH M+
        STA M+
        ENDM
        MACRO GIVEBACK
        ENDM
        MACRO TOSTA2
        STORE STA2S,AA
        NEXT 2
        ENDM
        MACRO THEN3
        NEXT1
        ENDM
        MACRO THEN2
        NEXT 2
        ENDM
        ELSE
        MACRO TOSTA2
        JMP STA2
        ENDM
        MACRO THEN3
        JMP GIVE3
        ENDM
        MACRO THEN2
        JMP GIVE2
        ENDM
        MACRO STORE
        XOR #SCR
        JZ  \1
        LML TL,#SCR             ; the byte that is borrowed
        LDA M+
        STA OLD
        LDA TH
        LML TL,#SCR
        STA M+
        LDA \2                  ; the byte to store,
        LML TL,#SCR
        LMH M+                  ;   and MAR is TH and TL
        STA M+
        ENDM
        MACRO GIVEBACK          ; and the borrowed byte goes back
        LDA OLD
        LML TL,#SCR
        STA M+
        ENDM
        ENDIF
        MACRO STOREIO           ; the same in the instructions that can reach what is more than RAM
        IF OWNPAGE
        XOR #SCR
        JZ  \1
        LDA TH
        ENDIF
        STORE \1,\2
        ENDM
        MACRO STOREIN           ; the same when it is that page itself: nothing to borrow. By itself: LDA \1 first
        LML TL,#SCR
        STA M+
        ENDM

; ---- The 6502's stack
        MACRO PUSHA             ; push A
        LML SP,#1
        STA M+
        DEC SP
        ENDM
        MACRO PULL
        INC SP
        LML A,#1
        LDA M+
        ENDM

; ============================================================
;  The 6502's instructions, by kind. Each is at the place of its own code.
; ============================================================

; ---- BRK, and where it all starts. A reset starts the ROM at 0, which is the place of code 0. So this
;      handler looks first. The UART's line control register is 0 after a reset and never again.
        PLACE $00               ; BRK
        LDA LCR
        JZ  COLD
        LDA #2                  ; the way back is two bytes on
        ADDS PCL
        JNC BRK1
        INC PCH
BRK1:   LDA PCH
        PUSHA
        LDA PCL
        PUSHA
        CALL GETP
        PUSHA
        STC DF,#0,#4            ; the decimal flag off, and the interrupt flag on
        LML #$FE,#$FF           ; and on where $FFFE and $FFFF say
        LDA M+
        STA PCL
        LML #$FF,#$FF
        LDA M+
        STA PCH
        LDA PCL+
        LMPD

; ---- LDA, LDX, LDY
        PLACE $A9               ; LDA #n
        LDA M+
        ANSWER AA
        NEXT 2
        PLACE $A5               ; LDA zp
        ZPV
        ANSWER AA
        NEXT 2
        PLACE $B5               ; LDA zp,X
        ZPIV XX
        ANSWER AA
        NEXT 2
        PLACE $AD               ; LDA nn
        ABSV IOAD
GOAD:   ANSWER AA
        NEXT 3
        LOOSE
IOAD:   CALL PIAR,GOAD
        PLACE $BD               ; LDA nn,X
        ABSIV XX
        ANSWER AA
        NEXT1
        PLACE $B9               ; LDA nn,Y
        ABSIV YY
        ANSWER AA
        NEXT1
        PLACE $A1               ; LDA (zp,X)
        INDXV
        ANSWER AA
        NEXT 2
        PLACE $B1               ; LDA (zp),Y
        INDYV LGB1
GOB1:   ANSWER AA
        NEXT 2
        LOOSE
LGB1:   CALL INDYL,GOB1

        PLACE $B2               ; LDA (zp)
        INDV LGB2
GOB2:   ANSWER AA
        NEXT 2
        LOOSE
LGB2:   CALL INDYL/IND0,GOB2

        PLACE $A2               ; LDX #n
        LDA M+
        ANSWER XX
        NEXT 2
        PLACE $A6               ; LDX zp
        ZPV
        ANSWER XX
        NEXT 2
        PLACE $B6               ; LDX zp,Y
        ZPIV YY
        ANSWER XX
        NEXT 2
        PLACE $AE               ; LDX nn
        ABSV IOAE
GOAE:   ANSWER XX
        NEXT 3
        LOOSE
IOAE:   CALL PIAR,GOAE
        PLACE $BE               ; LDX nn,Y
        ABSIV YY
        ANSWER XX
        NEXT1

        PLACE $A0               ; LDY #n
        LDA M+
        ANSWER YY
        NEXT 2
        PLACE $A4               ; LDY zp
        ZPV
        ANSWER YY
        NEXT 2
        PLACE $B4               ; LDY zp,X
        ZPIV XX
        ANSWER YY
        NEXT 2
        PLACE $AC               ; LDY nn
        ABSV IOAC
GOAC:   ANSWER YY
        NEXT 3
        LOOSE
IOAC:   CALL PIAR,GOAC
        PLACE $BC               ; LDY nn,X
        ABSIV XX
        ANSWER YY
        NEXT1

; ---- INDYL: the long way to a byte at (zp),Y, with zp in TL. A = the byte. The same sum again, but the
;      pointer's high half is fetched by its own address, which comes round to $00 after $FF, and
;      gets the carry. CALL INDYL/IND0 is the same without Y: the long way of LDA (zp)
        LOOSE
INDYL:  LDA YY
INDL:   LML TL,#0
        ADD M+
        STA TH
        INC TL
        LML A,#0
        LDA M+
        ADC #0
        LML TH
        LMH A
        LDA M+
        RET INDYL
        LOOSE
IND0:   LDA #0
        JMP INDL

; ---- STA, STX, STY
        MACRO TOZP              ; to zero page. \1 is the register
        LDA M+
        STA TL
        LDA \1
        LML TL,#0
        STA M+
        NEXT 2
        ENDM
        MACRO TOZPI             ; to zero page, \1 with \2 added
        LDA M+
        ADD \2
        STA TL
        LDA \1
        LML TL,#0
        STA M+
        NEXT 2
        ENDM
        PLACE $85               ; STA zp
        TOZP AA
        PLACE $86               ; STX zp
        TOZP XX
        PLACE $84               ; STY zp
        TOZP YY
        PLACE $95               ; STA zp,X
        TOZPI AA,XX
        PLACE $96               ; STX zp,Y
        TOZPI XX,YY
        PLACE $94               ; STY zp,X
        TOZPI YY,XX
        PLACE $8D               ; STA nn
        ABSA
        STOREIO STAIOS,AA         ; (if it is the page SCR, the ROM looks closer: STOIOS)
        THEN3
        LOOSE
STAIOS: LDA AA
        STA VV
        JMP STOIOS
        PLACE $8E               ; STX nn
        ABSA
        LDA XX
        STA VV
        JMP STOIO
        PLACE $8C               ; STY nn
        ABSA
        LDA YY
        STA VV
        JMP STOIO
        PLACE $9D               ; STA nn,X
        ABSIA XX
        STORE STA3S,AA
        THEN3
        PLACE $99               ; STA nn,Y
        ABSIA YY
        STORE STA3S,AA
        THEN3
        PLACE $81               ; STA (zp,X)
        INDXA
        LDA TH
        TOSTA2
        PLACE $91               ; STA (zp),Y
        INDYA
        TOSTA2

        PLACE $92               ; STA (zp)
        LDA M+
        STA TL
        ADD #1
        LML A,#0
        LDA M+                  ; the pointer's high half: at $00 if it is at $FF
        STA TH
        LML TL,#0
        LDA M+
        STA TL
        LDA TH
        TOSTA2

; ---- STZ: store a zero
        PLACE $64               ; STZ zp
        LML M+,#0
        STI #0
        NEXT 2
        PLACE $74               ; STZ zp,X
        LDA M+
        ADD XX
        LML A,#0
        STI #0
        NEXT 2
        PLACE $9C               ; STZ nn
        ABSA
        STC VV,#0
        JMP STOIO
        PLACE $9E               ; STZ nn,X
        ABSIA XX
        STC VV,#0
        JMP STO3

; ---- TSB and TRB: the bits that are on in A go on in the byte, or off. The zero flag is that of A AND the
;      byte as it was, and no other flag changes
        PLACE $04               ; TSB zp
        LDA M+
        STA TL
        LML A,#0
        LDA M+
        AND AA
        STA ZR
        LDA AA
        LML TL,#0
        ORS M+
        NEXT 2
        PLACE $14               ; TRB zp
        LDA M+
        STA TL
        LML A,#0
        LDA M+
        AND AA
        STA ZR
        LDA AA
        XOR #$FF
        LML TL,#0
        AND M+
        LML TL,#0
        STA M+
        NEXT 2
        PLACE $0C               ; TSB nn
        ABSA
        LDA TL+
        LMPA
        STA VV
        AND AA
        STA ZR
        LDA AA
        ORS VV
        JMP STO3
        PLACE $1C               ; TRB nn
        ABSA
        LDA TL+
        LMPA
        STA VV
        AND AA
        STA ZR
        LDA AA
        XOR #$FF
        AND VV
        STA VV
        JMP STO3

; ---- RMB and SMB: one bit of a byte in zero page off, or on. \1 is that bit. They touch no flag
        MACRO RMB
        LDA M+
        STA TL
        LML A,#0
        LDA M+
        AND #255-\1
        LML TL,#0
        STA M+
        NEXT 2
        ENDM
        MACRO SMB
        LDA #\1
        LML M+,#0
        ORS M+
        NEXT 2
        ENDM
        PLACE $07               ; RMB0 zp
        RMB 1
        PLACE $17               ; RMB1 zp
        RMB 2
        PLACE $27               ; RMB2 zp
        RMB 4
        PLACE $37               ; RMB3 zp
        RMB 8
        PLACE $47               ; RMB4 zp
        RMB 16
        PLACE $57               ; RMB5 zp
        RMB 32
        PLACE $67               ; RMB6 zp
        RMB 64
        PLACE $77               ; RMB7 zp
        RMB 128
        PLACE $87               ; SMB0 zp
        SMB 1
        PLACE $97               ; SMB1 zp
        SMB 2
        PLACE $A7               ; SMB2 zp
        SMB 4
        PLACE $B7               ; SMB3 zp
        SMB 8
        PLACE $C7               ; SMB4 zp
        SMB 16
        PLACE $D7               ; SMB5 zp
        SMB 32
        PLACE $E7               ; SMB6 zp
        SMB 64
        PLACE $F7               ; SMB7 zp
        SMB 128

; ---- The ends of the stores: AA or VV goes to TH and TL, and on. (Those with a 3 are for instructions of three bytes, and PC is on the last)
; (In the pages where most of the jumps to them are)
        TWINS GIVE3,GIVE3D,GIVE3Y
        TWINS STA3S,STA3SY
        MACRO GIVES3
        GIVEBACK
        NEXT1
        ENDM
        LOOSE $1D
GIVE3:  GIVES3
        LOOSE $0D
GIVE3D: GIVES3
        LOOSE $19
GIVE3Y: GIVES3
        LOOSE $1D
STA3S:  STAIN3
        LOOSE $19
STA3SY: STAIN3
        LOOSE $18
STA2:   STORE STA2S,AA
        THEN2
        LOOSE $18
GIVE2:  GIVEBACK
        NEXT 2
        LOOSE $18
STA2S:  LDA AA
        STOREIN
        NEXT 2
        LOOSE
STO3:   LDA TH
        STORE STO3S,VV
        THEN3
        LOOSE
STO3S:  LDA VV
        STOREIN
        NEXT1
        LOOSE
STOIO:  LDA TH                  ; the same, and if it is the page SCR, the ROM looks closer: STOIOS
        STOREIO STOIOS,VV
        THEN3

; ---- STOIOS: a store to page SCR. Each ROM has its own, in a file stores.asm in its own folder
        INCLUDE stores.asm

; ---- One register to another
        PLACE $AA               ; TAX
        LDA AA
        ANSWER XX
        NEXT1
        PLACE $A8               ; TAY
        LDA AA
        ANSWER YY
        NEXT1
        PLACE $8A               ; TXA
        LDA XX
        ANSWER AA
        NEXT1
        PLACE $98               ; TYA
        LDA YY
        ANSWER AA
        NEXT1
        PLACE $BA               ; TSX
        LDA SP
        ANSWER XX
        NEXT1
        PLACE $9A               ; TXS: the one that sets no flags
        LDA XX
        STA SP
        NEXT1

; ---- INX, INY, DEX, DEY, INC, DEC. This machine's INC and DEC leave the answer in A, and the carry alone
        PLACE $E8               ; INX
        INC XX
        FLAGS
        NEXT1
        PLACE $C8               ; INY
        INC YY
        FLAGS
        NEXT1
        PLACE $CA               ; DEX
        DEC XX
        FLAGS
        NEXT1
        PLACE $88               ; DEY
        DEC YY
        FLAGS
        NEXT1
        PLACE $1A               ; INC A
        INC AA
        FLAGS
        NEXT1
        PLACE $3A               ; DEC A
        DEC AA
        FLAGS
        NEXT1
        MACRO COUNTZP           ; in zero page: \1 is INC or DEC
        LML M+,#0
        \1 M+
        FLAGS
        NEXT 2
        ENDM
        MACRO COUNTZPX
        LDA M+
        ADD XX
        LML A,#0
        \1 M+
        FLAGS
        NEXT 2
        ENDM
        MACRO COUNTAB
        LDA M+
        LMP
        \1 M+
        FLAGS
        NEXT 3
        ENDM
        MACRO COUNTABX
        ABSIA XX
        LDA TL+
        LMP
        \1 M+
        FLAGS
        NEXT1
        ENDM
        PLACE $E6               ; INC zp
        COUNTZP INC
        PLACE $F6               ; INC zp,X
        COUNTZPX INC
        PLACE $EE               ; INC nn
        COUNTAB INC
        PLACE $FE               ; INC nn,X
        COUNTABX INC
        PLACE $C6               ; DEC zp
        COUNTZP DEC
        PLACE $D6               ; DEC zp,X
        COUNTZPX DEC
        PLACE $CE               ; DEC nn
        COUNTAB DEC
        PLACE $DE               ; DEC nn,X
        COUNTABX DEC

; ---- AND, ORA, EOR. A = the byte
        MACRO ANDA
        AND AA
        ANSWER AA
        ENDM
        MACRO ORAA
        ORS AA                  ; (this one stores its answer itself)
        FLAGS
        ENDM
        MACRO EORA
        XOR AA
        ANSWER AA
        ENDM
        PLACE $29               ; AND #n
        LDA M+
        ANDA
        NEXT 2
        PLACE $25               ; AND zp
        ZPV
        ANDA
        NEXT 2
        PLACE $35               ; AND zp,X
        ZPIV XX
        ANDA
        NEXT 2
        PLACE $2D               ; AND nn
        ABSV IO2D
GO2D:   ANDA
        NEXT 3
        LOOSE
IO2D:   CALL PIAR,GO2D
        PLACE $3D               ; AND nn,X
        ABSIV XX
        ANDA
        NEXT1
        PLACE $39               ; AND nn,Y
        ABSIV YY
        ANDA
        NEXT1
        PLACE $21               ; AND (zp,X)
        INDXV
        ANDA
        NEXT 2
        PLACE $31               ; AND (zp),Y
        INDYV LG31
GO31:   ANDA
        NEXT 2
        LOOSE
LG31:   CALL INDYL,GO31
        PLACE $32               ; AND (zp)
        INDV LG32
GO32:   ANDA
        NEXT 2
        LOOSE
LG32:   CALL INDYL/IND0,GO32
        PLACE $09               ; ORA #n
        LDA M+
        ORAA
        NEXT 2
        PLACE $05               ; ORA zp
        ZPV
        ORAA
        NEXT 2
        PLACE $15               ; ORA zp,X
        ZPIV XX
        ORAA
        NEXT 2
        PLACE $0D               ; ORA nn
        ABSV IO0D
GO0D:   ORAA
        NEXT 3
        LOOSE
IO0D:   CALL PIAR,GO0D
        PLACE $1D               ; ORA nn,X
        ABSIV XX
        ORAA
        NEXT1
        PLACE $19               ; ORA nn,Y
        ABSIV YY
        ORAA
        NEXT1
        PLACE $01               ; ORA (zp,X)
        INDXV
        ORAA
        NEXT 2
        PLACE $11               ; ORA (zp),Y
        INDYV LG11
GO11:   ORAA
        NEXT 2
        LOOSE
LG11:   CALL INDYL,GO11
        PLACE $12               ; ORA (zp)
        INDV LG12
GO12:   ORAA
        NEXT 2
        LOOSE
LG12:   CALL INDYL/IND0,GO12
        PLACE $49               ; EOR #n
        LDA M+
        EORA
        NEXT 2
        PLACE $45               ; EOR zp
        ZPV
        EORA
        NEXT 2
        PLACE $55               ; EOR zp,X
        ZPIV XX
        EORA
        NEXT 2
        PLACE $4D               ; EOR nn
        ABSV IO4D
GO4D:   EORA
        NEXT 3
        LOOSE
IO4D:   CALL PIAR,GO4D
        PLACE $5D               ; EOR nn,X
        ABSIV XX
        EORA
        NEXT1
        PLACE $59               ; EOR nn,Y
        ABSIV YY
        EORA
        NEXT1
        PLACE $41               ; EOR (zp,X)
        INDXV
        EORA
        NEXT 2
        PLACE $51               ; EOR (zp),Y
        INDYV LG51
GO51:   EORA
        NEXT 2
        LOOSE
LG51:   CALL INDYL,GO51
        PLACE $52               ; EOR (zp)
        INDV LG52
GO52:   EORA
        NEXT 2
        LOOSE
LG52:   CALL INDYL/IND0,GO52

; ---- BIT: zero is A AND the byte, negative its top bit, overflow the next one
        MACRO BITA
        STA NR
        STA VM
        AND AA
        STA ZR
        STC VC,#1
        ENDM
        PLACE $24               ; BIT zp
        ZPV
        BITA
        NEXT 2
        PLACE $2C               ; BIT nn
        ABSV IO2C
GO2C:   BITA
        NEXT 3
        LOOSE
IO2C:   CALL PIAR,GO2C
        PLACE $34               ; BIT zp,X
        ZPIV XX
        BITA
        NEXT 2
        PLACE $3C               ; BIT nn,X
        ABSIV XX
        BITA
        NEXT1
        PLACE $89               ; BIT #n: this one changes the zero flag and no other
        LDA M+
        AND AA
        STA ZR
        NEXT 2

; ---- CMP, CPX, CPY. A = the byte, and \1 the register
        MACRO COMPARE
        STA TL
        LDA \1
        SUB TL
        FLAGS
        BORROW
        ENDM
        PLACE $C9               ; CMP #n
        LDA M+
        COMPARE AA
        NEXT 2
        PLACE $C5               ; CMP zp
        ZPV
        COMPARE AA
        NEXT 2
        PLACE $D5               ; CMP zp,X
        ZPIV XX
        COMPARE AA
        NEXT 2
        PLACE $CD               ; CMP nn
        ABSV IOCD
GOCD:   COMPARE AA
        NEXT 3
        LOOSE
IOCD:   CALL PIAR,GOCD
        PLACE $DD               ; CMP nn,X
        ABSIV XX
        COMPARE AA
        NEXT1
        PLACE $D9               ; CMP nn,Y
        ABSIV YY
        COMPARE AA
        NEXT1
        PLACE $C1               ; CMP (zp,X)
        INDXV
        COMPARE AA
        NEXT 2
        PLACE $D1               ; CMP (zp),Y
        INDYV LGD1
GOD1:   COMPARE AA
        NEXT 2
        LOOSE
LGD1:   CALL INDYL,GOD1
        PLACE $D2               ; CMP (zp)
        INDV LGD2
GOD2:   COMPARE AA
        NEXT 2
        LOOSE
LGD2:   CALL INDYL/IND0,GOD2
        PLACE $E0               ; CPX #n
        LDA M+
        COMPARE XX
        NEXT 2
        PLACE $E4               ; CPX zp
        ZPV
        COMPARE XX
        NEXT 2
        PLACE $EC               ; CPX nn
        ABSV IOEC
GOEC:   COMPARE XX
        NEXT 3
        LOOSE
IOEC:   CALL PIAR,GOEC
        PLACE $C0               ; CPY #n
        LDA M+
        COMPARE YY
        NEXT 2
        PLACE $C4               ; CPY zp
        ZPV
        COMPARE YY
        NEXT 2
        PLACE $CC               ; CPY nn
        ABSV IOCC
GOCC:   COMPARE YY
        NEXT 3
        LOOSE $0C
IOCC:   CALL PIAR,GOCC

; ---- ADC and SBC. SBC is an ADC of the byte upside down, flags and all: that is how a 6502 does it.
;      The byte is in A. DOADD is all of it but for decimal mode
        MACRO DOADD
        LDA CF
        STA VC
        SUB #1                  ; this machine's carry = the 6502's
        LDA VM
        ADCS AA
        FLAGS
        STA VR
        CARRY
        ENDM
        MACRO ADDIT             ; \1 is the instruction's length, and \2 does it in decimal
        STA VM
        LDA DF
        JNZ \2
        DOADD
        NEXT \1
        ENDM
        MACRO ADDIT1            ; the same with PC on the last byte
        STA VM
        LDA DF
        JNZ \1
        DOADD
        NEXT1
        ENDM
        MACRO SUBIT
        XOR #$FF
        ADDIT \1,\2
        ENDM
        LOOSE
ADC2:   ADDIT 2,ADC2D
        TWINS ADC2D,ADC2DZ
        TWINS SBC2D,SBC2DZ
        LOOSE $09
ADC2D:  CALL DADC
        NEXT 2
        LOOSE $05
ADC2DZ: CALL DADC
        NEXT 2
        LOOSE
SBC2:   SUBIT 2,SBC2D
        LOOSE $09
SBC2D:  CALL DSBC
        NEXT 2
        LOOSE $05
SBC2DZ: CALL DSBC
        NEXT 2
        LOOSE
ADC3:   ADDIT 3,ADC3D
        LOOSE
ADC3D:  CALL DADC
        NEXT 3
        LOOSE
SBC3:   SUBIT 3,SBC3D
        LOOSE
SBC3D:  CALL DSBC
        NEXT 3
        LOOSE
ADCI:   ADDIT1 ADCID            ; and nn,X and nn,Y
        LOOSE
ADCID:  CALL DADC
        NEXT1
        LOOSE
SBCI:   XOR #$FF
        ADDIT1 SBCID
        LOOSE
SBCID:  CALL DSBC
        NEXT1
        PLACE $69               ; ADC #n
        LDA M+
        ADDIT 2,ADC2D
        PLACE $65               ; ADC zp
        ZPV
        ADDIT 2,ADC2D
        PLACE $75               ; ADC zp,X
        ZPIV XX
        JMP ADC2
        PLACE $6D               ; ADC nn
        ABSV IO6D
        JMP ADC3
        LOOSE $0D
IO6D:   CALL PIAR,ADC3
        PLACE $7D               ; ADC nn,X
        ABSIV XX
        JMP ADCI
        PLACE $79               ; ADC nn,Y
        ABSIV YY
        JMP ADCI
        PLACE $61               ; ADC (zp,X)
        INDXV
        JMP ADC2
        PLACE $71               ; ADC (zp),Y
        INDYV LG71
        JMP ADC2
        LOOSE
LG71:   CALL INDYL,ADC2
        PLACE $72               ; ADC (zp)
        INDV LG72
        JMP ADC2
        LOOSE
LG72:   CALL INDYL/IND0,ADC2
        PLACE $E9               ; SBC #n
        LDA M+
        SUBIT 2,SBC2D
        PLACE $E5               ; SBC zp
        ZPV
        SUBIT 2,SBC2D
        PLACE $F5               ; SBC zp,X
        ZPIV XX
        JMP SBC2
        PLACE $ED               ; SBC nn
        ABSV IOED
        JMP SBC3
        LOOSE $0D
IOED:   CALL PIAR,SBC3
        PLACE $FD               ; SBC nn,X
        ABSIV XX
        JMP SBCI
        PLACE $F9               ; SBC nn,Y
        ABSIV YY
        JMP SBCI
        PLACE $E1               ; SBC (zp,X)
        INDXV
        JMP SBC2
        PLACE $F1               ; SBC (zp),Y
        INDYV LGF1
        JMP SBC2
        LOOSE
LGF1:   CALL INDYL,SBC2
        PLACE $F2               ; SBC (zp)
        INDV LGF2
        JMP SBC2
        LOOSE
LGF2:   CALL INDYL/IND0,SBC2

; ---- DADC: A = A + VM + the carry, in decimal. Negative and zero are those of the answer, as on every 65C02.
;      Overflow is from before the high digit is put right
        LOOSE
DADC:   LDA VM                  ; the low digits,
        AND #15
        STA TL
        CARRYIN
        LDA AA
        AND #15
        ADC TL
        STA TL
        SUB #10
        JC  DADC1               ;   and if they came to ten or more,
        AND #15                 ;   ten less, and one for the high digits
        OR  #$10
        STA TL
DADC1:  LDA AA
        AND #$F0
        STA TH
        LDA VM
        AND #$F0
        ADDS TH
        SBB A
        STA VV                  ; not 0: the high digits have passed 255
        LDA TL
        ADDS TH
        SBB A
        ORS VV
        LDA AA                  ; overflow: A and VM had the same sign, and the sum has not
        XOR VM
        XOR #$FF
        STA TL
        LDA AA
        XOR TH
        AND TL
        AND #$80
        JZ  DADC2
        LDA #$40
DADC2:  STA VM
        STC VC,#1
        LDA VV
        JNZ DADC3
        LDA TH
        SUB #$A0
        JC  DADC4
DADC3:  LDA #$60                ; ten or more in the high digit
        ADD TH
        ANSWER AA
        STC CF,#0
        RET DADC
        LOOSE
DADC4:  LDA TH
        ANSWER AA
        STC CF,#$FF
        RET DADC

; ---- DSBC: A = A - (VM upside down), less one if the carry is off, in decimal. The 65C02's way: the binary
;      difference, then $60 less if the whole of it borrowed, and 6 less if the low digit did. Negative and
;      zero are the answer's, and carry and overflow the binary difference's
        LOOSE
DSBC:   LDA VM
        AND #15
        STA TL
        LDA CF
        STA VC
        SUB #1                  ; this machine's carry = the 6502's
        LDA AA
        AND #15
        ADC TL
        AND #$10
        STA TL                  ; 0: the low digit borrows
        LDA VC
        SUB #1
        LDA VM
        ADCS AA
        STA VR
        CARRY
        JNZ DSBC3               ; (A = CF: 0 if nothing was borrowed)
DSBC1:  LDA TL
        JZ  DSBC4
DSBC2:  LDA AA
        FLAGS
        RET DSBC
        LOOSE
DSBC3:  LDA AA
        SUB #$60
        STA AA
        JMP DSBC1
        LOOSE
DSBC4:  LDA AA
        SUB #6
        STA AA
        JMP DSBC2

; ---- ASL, LSR, ROL, ROR. Each has the 6502's carry in this machine's before it reads the byte, for only
;      sums and shifts touch that: ROL and ROR want it, LSR wants it off, and ASL does not care
        MACRO CARRYOFF
        ADD #0
        ENDM
        MACRO ANYCARRY
        ENDM
        MACRO ZPSHIFT           ; TL is the byte's address in zero page. \1 sees to the carry. SHR A is a right shift,
        \1                      ;   and A plus A a left one: that needs the byte only once more
        LML TL,#0
        LDA M+
        LML TL,#0
        ENDM
        MACRO ZPLEFT            ; \1: ADDS or ADCS
        \1 M+
        FLAGS
        CARRY
        NEXT 2
        ENDM
        MACRO ZPRIGHT
        SHR A
        STA M+
        FLAGS
        CARRY
        NEXT 2
        ENDM
        MACRO ZPAT              ; TL = zp
        LDA M+
        STA TL
        ENDM
        MACRO ZPXAT             ; TL = zp + X
        LDA M+
        ADD XX
        STA TL
        ENDM
        MACRO ONALEFT           ; on the 6502's A
        \1
        LDA AA
        \2 AA
        FLAGS
        CARRY
        NEXT1
        ENDM
        MACRO ONARIGHT
        \1
        LDA AA
        SHR A
        ANSWER AA
        CARRY
        NEXT1
        ENDM
        MACRO ONTHTL            ; on the byte at TH and TL, in an instruction of three bytes. \1 as above
        \1
        LDA TL+
        LMPA
        \2 A
        STA VV
        FLAGS
        CARRY
        JMP STO3
        ENDM
        PLACE $0A               ; ASL A
        ONALEFT ANYCARRY,ADDS
        PLACE $06               ; ASL zp
        ZPAT
        ZPSHIFT ANYCARRY
        ZPLEFT ADDS
        PLACE $16               ; ASL zp,X
        ZPXAT
        ZPSHIFT ANYCARRY
        ZPLEFT ADDS
        PLACE $0E               ; ASL nn
        ABSA
        JMP ASLT
        PLACE $1E               ; ASL nn,X
        ABSIA XX
ASLT:   ONTHTL ANYCARRY,ADD
        PLACE $4A               ; LSR A
        ONARIGHT CARRYOFF
        PLACE $46               ; LSR zp
        ZPAT
        ZPSHIFT CARRYOFF
        ZPRIGHT
        PLACE $56               ; LSR zp,X
        ZPXAT
        ZPSHIFT CARRYOFF
        ZPRIGHT
        PLACE $4E               ; LSR nn
        ABSA
        JMP LSRT
        PLACE $5E               ; LSR nn,X
        ABSIA XX
LSRT:   ONTHTL CARRYOFF,SHR
        PLACE $2A               ; ROL A
        ONALEFT CARRYIN,ADCS
        PLACE $26               ; ROL zp
        ZPAT
        ZPSHIFT CARRYIN
        ZPLEFT ADCS
        PLACE $36               ; ROL zp,X
        ZPXAT
        ZPSHIFT CARRYIN
        ZPLEFT ADCS
        PLACE $2E               ; ROL nn
        ABSA
        JMP ROLT
        PLACE $3E               ; ROL nn,X
        ABSIA XX
ROLT:   ONTHTL CARRYIN,ADC
        PLACE $6A               ; ROR A
        ONARIGHT CARRYIN
        PLACE $66               ; ROR zp
        ZPAT
        ZPSHIFT CARRYIN
        ZPRIGHT
        PLACE $76               ; ROR zp,X
        ZPXAT
        ZPSHIFT CARRYIN
        ZPRIGHT
        PLACE $6E               ; ROR nn
        ABSA
        JMP RORT
        PLACE $7E               ; ROR nn,X
        ABSIA XX
RORT:   ONTHTL CARRYIN,SHR

; ---- The branches. They look at the flag first, and only a branch that is taken goes to fetch its offset: more
;      than half are not. \1 is the flag's cell, and \2 the jump that is taken when the branch is
        MACRO BRANCH
        LDA \1
        \2 TAKEN
        NEXT 2
        ENDM
        PLACE $D0               ; BNE
        BRANCH ZR,JNZ
        PLACE $F0               ; BEQ
        BRANCH ZR,JZ
        PLACE $90               ; BCC
        BRANCH CF,JNZ
        PLACE $B0               ; BCS
        BRANCH CF,JZ
        PLACE $30               ; BMI
        BRANCH NR,JN
        PLACE $10               ; BPL
        BRANCH NR,JNN
        PLACE $50               ; BVC
        CALL GETV
        JZ  TAKEN
        NEXT 2
        PLACE $70               ; BVS
        CALL GETV
        JNZ TAKEN
        NEXT 2
; A branch that is taken: PC goes to the offset itself, with NXA, and from there on by 1 and the offset. Forwards that is a NEXT with
; another number. (All eight are in page $10. So these two are there too, and the jumps to them are short)
        LOOSE $10
TAKEN:  NXA PCL
        JN  BACK
        ADD #1
        ADDS PCL
        LMPD JNC
        JMP NEXTC
; Backwards, a sum that does NOT carry has gone into the page before. (An offset of $FF jumps to the offset itself, which
; as a code is BBS7. That one is not right here: it goes to the page before. A look for it would cost every branch backwards 2 steps)
        LOOSE $10
BACK:   LOOPED BACKT
BACK1:  ADD #1
        ADDS PCL
        LMP
        DISP JC
        DEC PCH
        JMP GO

; BRA: a branch that is always taken. It has room for the offset of $FF too
        PLACE $80               ; BRA
        LDA M+
        JN  BRAB
        ADD #2
        ADDS PCL
        LMPD JNC
        JMP NEXTC
        LOOSE BRAPAGE
BRAB:   LOOPED BRABT
BRAB1:  ADD #2
        JC  BRAF                ; $FE and $FF: on by 0 or 1
        ADDS PCL
        LMP
        DISP JC
        DEC PCH
        JMP GO
        LOOSE BRAPAGE
BRAF:   ADDS PCL
        LMPD JNC
        JMP NEXTC

; ---- BBR and BBS: a branch if a bit of a byte in zero page is off, or on. \1 is the bit
        MACRO BBR
        LML M+,#0
        LDA M+
        AND #\1
        JZ  BITGO
        NEXT 3
        ENDM
        MACRO BBS
        LML M+,#0
        LDA M+
        AND #\1
        JNZ BITGO
        NEXT 3
        ENDM
        PLACE $0F               ; BBR0 zp,there
        BBR 1
        PLACE $1F               ; BBR1 zp,there
        BBR 2
        PLACE $2F               ; BBR2 zp,there
        BBR 4
        PLACE $3F               ; BBR3 zp,there
        BBR 8
        PLACE $4F               ; BBR4 zp,there
        BBR 16
        PLACE $5F               ; BBR5 zp,there
        BBR 32
        PLACE $6F               ; BBR6 zp,there
        BBR 64
        PLACE $7F               ; BBR7 zp,there
        BBR 128
        PLACE $8F               ; BBS0 zp,there
        BBS 1
        PLACE $9F               ; BBS1 zp,there
        BBS 2
        PLACE $AF               ; BBS2 zp,there
        BBS 4
        PLACE $BF               ; BBS3 zp,there
        BBS 8
        PLACE $CF               ; BBS4 zp,there
        BBS 16
        PLACE $DF               ; BBS5 zp,there
        BBS 32
        PLACE $EF               ; BBS6 zp,there
        BBS 64
        PLACE $FF               ; BBS7 zp,there
        BBS 128
        LOOSE $0F
BITGO:  OPERAND                 ; taken: PC goes on by 3 and the offset, which is the instruction's third byte
        INM
        LDA M+
        JN  BITB
        ADD #3
        ADDS PCL
        LMPD JNC
        JMP NEXTC
        LOOSE BITPAGE
BITB:   LOOPED BITBT
BITB1:  ADD #3
        JC  BITF1               ; $FD to $FF: on by 0 to 2
        ADDS PCL
        LMP
        DISP JC
        DEC PCH
        JMP GO
        LOOSE $0F
BITF1:  ADDS PCL
        LMPD JNC
        JMP NEXTC

; ---- NEXTC: PCL came round to 0 or past it, so PCH goes on by one. GO: to the instruction at PC
        LOOSE $01
NEXTC:  INC PCH
GO:     LDA PCL+
        LMPD

; ---- JMP, JSR, RTS, RTI
        PLACE $4C               ; JMP nn
        NXA PCL
        STA TL
        NXA PCL
        STA PCH
        JUMPED
        LDA TL
        STA PCL+
        LMPD JNZ                ; (it always goes, but if PCL is 0: then GO does it. With JNZ it can hear who asks, and
        JMP GO                  ;   a program that waits for that does it with JMP to itself)
        PLACE $6C               ; JMP (nn). (An NMOS 6502 took the high half of JMP ($12FF) from $1200)
        ABSA
JMPI:   LDA TL+
        LMP
        INM
        LDA M+
        STA PCH
        LDA TL+
        LMPA
        STA PCL+
        LMPD
        PLACE $7C               ; JMP (nn,X)
        ABSIA XX
        JMP JMPI
        PLACE $20               ; JSR nn. The way back that is pushed is the address of this one's last byte
        LDA M+                  ;   and that byte is read after the pushes, as on a 6502
        STA TL
        LDA #2
        ADDS PCL
        JC  JSRC
JSR1:   LDA PCH
        PUSHA
        LDA PCL
        PUSHA
        LDA PCL+
        LMPA
        STA PCH
        LDA TL
        STA PCL+
        LMPD
        LOOSE $00
JSRC:   INC PCH
        JMP JSR1
        PLACE $60               ; RTS
        PULL
        STA PCL
        PULL
        STA PCH
        NEXT1
        PLACE $40               ; RTI
        PULL
        CALL SETP
        PULL
        STA PCL
        PULL
        STA PCH
        JMP GO

; ---- PHA, PLA, PHP, PLP
        PLACE $48               ; PHA
        LDA AA
        PUSHA
        NEXT1
        PLACE $68               ; PLA
        PULL
        ANSWER AA
        NEXT1
        PLACE $DA               ; PHX
        LDA XX
        PUSHA
        NEXT1
        PLACE $5A               ; PHY
        LDA YY
        PUSHA
        NEXT1
        PLACE $FA               ; PLX
        PULL
        ANSWER XX
        NEXT1
        PLACE $7A               ; PLY
        PULL
        ANSWER YY
        NEXT1
        PLACE $08               ; PHP
        CALL GETP
        PUSHA
        NEXT1
        PLACE $28               ; PLP
        PULL
        CALL SETP
        NEXT1

; ---- GETP: A = the flags as a 6502 has them in a byte: N V 1 B D I Z C. The B is on, as PHP and BRK
;      push it. (On the chip only an interrupt pushes it off)
        LOOSE
GETP:   CALL GETV
        OR  DF
        OR  IFL
        OR  #$30
        STA VV
        LDA NR
        AND #$80
        ORS VV
        LDA CF
        JNZ GETP1
        LDA #1
        ORS VV
GETP1:  LDA ZR
        JNZ GETP2
        LDA #2
        ORS VV
GETP2:  LDA VV
        RET GETP
; ---- SETP: the flags from the byte in A
        LOOSE
SETP:   STA NR
        STA VM                  ; (overflow is bit 6 of it, just as with BIT)
        STC VC,#1
        LDA NR
        AND #8
        STA DF
        LDA NR
        AND #4
        STA IFL
        LDA NR
        AND #2
        XOR #2
        STA ZR
        LDA NR
        AND #1
        ADD #$FF
        STA CF
        RET SETP
; ---- GETV: A = $40 if the overflow flag is on, 0 if not. TL and VV are left alone. After an add, A as it
;      was before is the sum less the number and the carry: and overflow is that both numbers had one sign,
;      and the sum has the other
        LOOSE
GETV:   LDA VC
        XOR #1
        JZ  GETV2
        LDA VC
        SUB #1
        LDA VR
        SBB VM
        XOR VR
        STA TH
        LDA VM
        XOR VR
        AND TH
        JN  GETV1
        LDA #0
        RET GETV
        LOOSE
GETV1:  LDA #$40
        RET GETV
        LOOSE
GETV2:  LDA VM
        AND #$40
        RET GETV

; ---- The flags one at a time, and NOP
        PLACE $18               ; CLC
        STC CF,#$FF
        NEXT1
        PLACE $38               ; SEC
        STC CF,#0
        NEXT1
        PLACE $D8               ; CLD
        STC DF,#0
        NEXT1
        PLACE $F8               ; SED
        STC DF,#8
        NEXT1
        PLACE $58               ; CLI
        STC IFL,#0
        NEXT1
        PLACE $78               ; SEI
        STC IFL,#4
        NEXT1
        PLACE $B8               ; CLV
        STC VC,#1
        STC VM,#0
        NEXT1
        PLACE $EA               ; NOP
        NEXT1
