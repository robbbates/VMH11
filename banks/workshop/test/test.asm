; ============================================================
;  The test ROM. ROM bank 31, all five toggles on. In power-up.bin, for a new board, it is ROM bank 28: +16, +8 and +4.
;
;  For a board that has never run. docs/power-up.md is the guide to use beside it, and says how
;  this works. The rule of it: EACH PART LEANS ONLY ON WHAT THE PART BEFORE IT HAS PROVED. So this
;  can't be written the way a program usually is:
;
;    A cell is RAM, and so is a register. CALL keeps its way back in RAM. Until RAM is proved there are
;    no cells, no registers, no calls and no pointers. There is A, the carry, MAR, and PC: where the
;    program is.
;    Every jump with a condition, and JMP too, asks the ALU chips. CALL does not: it always jumps.
;    So GO, below, is a CALL that never comes back, and works when JMP does not.
;    Once the UART is proved it has two registers to spare: SCR, which holds any byte and does
;    nothing with it, and IER, which holds four bits. They are the only "cells" until RAM works.
;
;  Part  Needs, beyond what came before                                       If it fails
;  1     PCL PCH SEQ CTL ROM MARL MARH ALUL ALUH UART: a U                    silence
;  2     The jumps, and every ALU function                                    one letter for ever, page $02 or $22
;        Reading the UART                                                     one letter for ever, page $12
;        Its FIFO: a line of words                                            words are missing
;  3     RAM: one cell, 17 addresses, the 240 cells, INC and DEC              a line of words, page $03
;        From here on there are cells, calls, and text by the block
;        RAM: all of it                                                       a line of words, page $03
;  4     Every instruction, the ALU with everything, MAR                      a line of words, page $04
;  5     The serial line, and the FIFOs                                       a line of words, page $05
;        The menu. The card is only tried from there                          page $07: waiting for a key
;
;  WHERE IT STOPPED. When a part fails, the program goes into a loop of a few bytes, at an address
;  whose page ends in the number of the part, in hex. So a probe on PC8 to PC13 reads that page, and
;  on PC4 to PC7 which test of the part it was. They stand still, and PC0 to PC3 don't. That needs no
;  terminal and no UART.
;
;  WHERE THINGS STAND. ORG puts the pieces that have to be on a certain page there, and the rest goes around them:
;
;       $0000   parts 1 and 2                   $1200   letters: the UART
;       $0200   letters: the jumps, the ALU     $1300   part 3, the menu
;       $0300   part 3 stops                    $2200   letters: the short jump, S0, the UART's window
;       $0400   part 4 stops                    $2230   part 4, and part 5
;       $0500   part 5 stops; the routines      $3800   where a short jump goes that isn't one
;       $0700   the menu waits for a key;       $3900   the notes
;               part 2, the UART; DISP's places; the card
;
;  JNZ X= is a long jump, always. JNZ X is short if X is on the same page: the assembler picks. LDA X+ is the register's
;  own form, which leaves MAR on the cell after it, and LDA X= the cell's form. docs/instruction-set.md
;  explains the instructions.
; ============================================================

; ---- page $FE: the 16 registers. Nothing keeps anything here for long: part 4 tests them all.
PL      = $00           ; RAM: the address that is being tested, low half
PH      = $01           ;   and high half
INV     = $02           ; $FF while everything is tested upside down, or 0
WANT    = $03
GOT     = $04
AA      = $00           ; the ALU: one side,
BB      = $01           ;   the other,
CF      = $02           ;   the carry,
SGL     = $03           ;   and the sum of all the answers
SGH     = $04
Y       = $08           ; a pointer
; ---- the cells. None is used before RAM is proved
WX      = $10           ; (the cell after the registers)
ERR     = $12           ; 1: the test that has just run found a fault
CH      = $13           ; the character that PUTC sends
W0      = $14           ; what the instructions' tests store in: a row of four
W1      = $15
W2      = $16
W3      = $17
SEC     = $18           ; the sector to write next: 16 to 255
KIND    = $19           ; 1 once the card has started and is ours
PASS    = $1A           ; $1A to $1E: five digits, the passes
FLT     = $1F           ; $1F to $23: and the faults. A 0 after them
KEY     = $25           ; the key that was pressed
P       = $26           ; where PUTS is in the text
HX      = $27           ; the byte that PUTHX prints
N       = $28           ; counters
N2      = $29
TL      = $2A           ; a wait that has an end
TH      = $2B
ACC     = $2C           ; all that the line status has said meanwhile. ($2E to $37, and $52 to $5F: ways back)
; The card's cells, for sd.asm
BL      = $38
BH      = $39
SDS     = $3A
SDB     = $3B
SDSEL   = $3C
SDP     = $3D
SDTO    = $3E           ; (two)
SDIDLE  = $40
SDN     = $41           ; (two)
SDW     = $43
SDT     = $44
SDNB    = $45
SDQ     = $46
SDJ     = $47
SLOT    = $48
DOFF    = $49
DSEC    = $4A
C0      = $4B
C1      = $4C
C2      = $4D
C3      = $4E
C4      = $4F
C5      = $50
SDPRE   = C0-40
TBUF    = $60           ; $60 to $C7: a line of text on its way out. Part 4 also plays here
R_NO    = $C8           ; the ways back: two cells for each routine. GO writes in this one, and nobody reads it
R_PUTC  = $CA
R_PUTS  = $CC
R_PUTHX = $CE
R_GETC  = $D0
R_NEXTP = $D2
R_COUNT = $D4
R_SAYM  = $D6
R_SAYS  = $D8
R_SUB1  = $DA
R_SUB2  = $DC
R_SIG0  = $DE
R_NEXTAB= $E0
R_SGADD = $E2
R_LOADAC= $E4
R_TRAM  = $E6
R_TMACH = $E8
R_TSER  = $EA
R_SHOW  = $EC
R_SHOW4 = $EE
R_WSEC  = $52
R_ASK   = $54
R_SDX   = $56
R_SDCMD = $58
R_SDIO  = $5A
R_SDDIO = $5C
R_SDNXT = $5E
R_SDFND = $2E
R_SDMNT = $30
R_STEP  = W1            ; (STEP is a place, and never called: whoever goes there with NXD says here where it is to go on)

HDR     = $F0           ; $F0 to $F7: whatever is on the expansion header
RBR     = $F8           ; UART: character in, or out. With the speed switch on: the divisor,
DLM     = $F9           ;   low half here and high half here
IER     = $F9           ; which interrupts are on: four bits to spare while RAM is not proved. While one of them asks, SEQ does not let an
                        ;   LMPD JNZ or LMPD JNC go. Nothing comes to an LMPD while this is in use, and a reset makes it 0
FCR     = $FA           ; its 16-character buffers. Read, it says whether they are on
LCR     = $FB           ; bit 7 is the speed switch
MCR     = $FC           ; bit 4: the loop inside. Bits 0, 2, 3: the card's pins. $22: flow control
LSR     = $FD           ; bit 0 = a character is waiting, 1 = one was lost, 5 = ready to send, 6 = all sent
MSR     = $FE           ; bit 4 = the terminal says go, bit 7 = the card's data line. Upside down
SCR     = $FF           ; a byte that the UART keeps and does nothing with

SDBUF   = $3000         ; a sector of the card, and 2 bytes more
SDPG    = $33           ; a page that SDPUT uses
SDNAME  = $3400         ; (not used: nothing here looks for a file)
; What the sums of part 4 must come to on a machine that is right. (tools/test_rom.js runs all of this on the page's machine)
Q_AND   = $0800
Q_OR    = $F800
Q_XOR   = $0000
Q_ADD   = $FFF0
Q_ADC   = $0000
Q_SUB   = $FFF0
Q_SBB   = $0000
Q_SHR   = $0000
Q_INC   = $0000
Q_DEC   = $0000
S_COND  = $FA06

        MACRO GO        ; jump, without asking the ALU chips
        CALL NO/\1
        ENDM
        MACRO IS        ; A must be the first. If not, go to the second
        XOR #\1
        JNZ \2
        ENDM
        MACRO SAY       ; print a text. It has to end in \0. Only once RAM is proved
        LDM TBUF
        TEXT \1
        CALL PUTS
        ENDM
        MACRO WRONG     ; what is wrong with the machine, by name: part 4
        CALL SAYM
        LDM TBUF
        TEXT \1
        JMP TMBAD
        ENDM
        MACRO ALUBAD    ; and an ALU function
        CALL SAYM/SAYU
        LDM TBUF
        TEXT \1
        JMP TMBAD
        ENDM
        MACRO SERBAD    ; and the serial line: part 5
        CALL SAYS
        LDM TBUF
        TEXT \1
        JMP TSBAD
        ENDM
        MACRO LINEIS    ; if IER is this line's number go on, and if not go to the second
        LDA IER
        IS  \1,\2
        ENDM
        MACRO IDLE8     ; 8 instructions of 2 steps that do nothing: A OR A
        OR  A
        OR  A
        OR  A
        OR  A
        OR  A
        OR  A
        OR  A
        OR  A
        ENDM

; ============================================================
;  1. One letter
;
;  Used: numbers into A, and A into a cell, which here is a register of the UART. So: PC counts, SEQ
;  and CTL do three kinds of instruction, MARL and MARH point at page $FE, and ALUL and ALUH hold a byte
;  and give it back. Nothing is read but the ROM, until the U has gone.
; ============================================================
RESET:  LDA #$83        ; UART: 115,200 baud, 8 bits, no parity. (Always store to the UART with STA and the
        STA LCR         ;   cell's name: every other way moves MAR on too soon)
        LDA #4          ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        LDA #$03
        STA LCR
        LDA #0          ; no FIFOs yet
        STA FCR
        STA SCR         ; 256 rounds, counted in the UART's spare register

; U is 01010101, and a start and a stop bit make it 0101010101: a square wave of 57.6 kHz. It is stored
; again before it has gone out, and since it is the same letter, that does no harm: the line is
; never quiet. 57 of them, and the first is out before anything is read or any jump is made. If
; the jump at the end is always taken, or the count can't be read, they never stop.
U1:     LDA #'U'
        STA RBR
        IDLE8
        IDLE8
        IDLE8
        IDLE8
        IDLE8
        IDLE8
        IDLE8
        IDLE8
        LDA SCR
        ADD #1
        STA SCR
        JNZ U1=

; ============================================================
;  2. The jumps, and the ALU's functions
;
;  Everything after this leans on jumps, so each condition is seen to be taken, and seen not to be.
;  A jump that should be taken has a GO after it, which works even if no jump does.
;  They are all long ones, until the short jump has been tried.
; ============================================================
        JMP J0=         ; no condition. And to page $32: if PC13 stays low that is $120A, and if PC12 does $220A
        GO  S_JMP
J1:     LDA #1
        JZ  S_JMP=      ; not zero
        JNZ J2=
        GO  S_JMP
J2:     LDA #0
        JNZ J2BAD=      ; zero
        JZ  J3=
        GO  S_ZERO

; Is a 1 in any one bit seen? For the low four, "is it zero" is worked out in ALUL and goes to ALUH on
; ZL. $0F first: if that looks like zero it is ZL, and not a data line.
J3:     LDA #$0F
        JZ  S_ZERO=
        LDA #$01        ; if one of these is zero, that data line does not get into A
        JZ  S_D0=
        LDA #$02
        JZ  S_D1=
        LDA #$04
        JZ  S_D2=
        LDA #$08
        JZ  S_D3=
        LDA #$10
        JZ  S_D4=
        LDA #$20
        JZ  S_D5=
        LDA #$40
        JZ  S_D6=
        LDA #$80
        JZ  S_D7=

        JN  J4=         ; the sign ($80 is negative)
        GO  S_SIGN
J4:     JNN S_SIGN=
        LDA #$7F
        JN  S_SIGN=
        JNN J5=
        GO  S_SIGN

J5:     LDA #0          ; the carry: first with none
        ADD #0
        JC  S_CARRY=
        JNC J6=
        GO  S_CARRY
J6:     JCZ J7=         ; (zero, and no carry)
        GO  S_CARRY
J7:     LDA #1
        JCZ S_CARRY=    ; (neither)
        LDA #$FF        ; and then with one
        ADD #1
        JNZ S_ADD=      ; ($FF + 1 = 0)
        JNC S_CARRY=
        JC  J8=
        GO  S_CARRY
J8:     LDA #1
        JCZ J9=         ; (not zero, but a carry)
        GO  S_CARRY

; The short jump is 2 bytes, and keeps the page. PCH does that when S1 is 1. If it never sees that, it takes the byte
; that went by before for the page: the jump's own code, $38. So page $38 has nothing in it but a way to S_SHORT.
J9:     JMP J10
        GO  S_SHORT

; Does A come back on to the bus whole? A XOR A is 0, if the ALU sees on the bus what A put there. The
; bits that are 1 are the lines that A did not reach.
J10:    LDA #$FF
        XOR A
        JNZ BITS
        LDA #0
        OR  A
        JNZ BITS

; The functions. XOR is first, since it is how the others are checked.
        LDA #$5A
        XOR #$33
        IS  $69,S_FUNC
        LDA #$CC
        AND #$AA
        IS  $88,S_FUNC
        LDA #$CC
        OR  #$AA
        IS  $EE,S_FUNC
        LDA #$12        ; no carry from any bit to the next: is there one all the same?
        ADD #$24
        IS  $36,S_ADD
        LDA #$36        ; and this one has a carry in every place: SUB adds the other way up, and 1
        SUB #$24
        IS  $12,S_ADD
        LDA #$08        ; a carry out of the low chip, on C4
        ADD #$08
        IS  $10,S_ADD
        LDA #$10
        SUB #$01
        IS  $0F,S_ADD
        LDA #$55        ; a carry through every bit
        ADD #$AB
        IS  $00,S_ADD
        LDA #$10        ; that left a carry, and it goes back to the low chip on CY
        ADC #$01
        IS  $12,S_CY
        LDA #$10        ; now there is none
        ADC #$01
        IS  $11,S_CY
        LDA #$00        ; a borrow
        SUB #$01
        IS  $FF,S_ADD
        LDA #$20
        SBB #$01
        IS  $1E,S_CY
        LDA #$AA        ; shift right. The carry is 0, and goes in at the top
        SHR A
        IS  $55,S_SHIFT
        LDA #$55        ; the 1 that falls out is the carry,
        SHR A
        IS  $2A,S_SHIFT
        LDA #$00        ;   and comes in at the top next time
        SHR A
        IS  $80,S_SHIFT
        JMP UART

; LDA #0 was not zero. Three things do that. If S0 looks high to an ALU chip, LDA is INC there, and then $FF comes out as 0 in
; that half. If a data line looks high there, its bit is still in A. If neither, A was 0, and ZL is wrong.
J2BAD:  LDA #$FF
        ADD #1          ; ($FF carries, and $F0, $0F and 0 do not)
        JNC S_S0=
        LDA #0

; Which bits of A are 1? The first of them is what is wrong.
BITS:   SHR A
        JC  S_D0=
        SHR A
        JC  S_D1=
        SHR A
        JC  S_D2=
        SHR A
        JC  S_D3=
        SHR A
        JC  S_D4=
        SHR A
        JC  S_D5=
        SHR A
        JC  S_D6=
        SHR A
        JC  S_D7=
        GO  S_ZERO

; ---- Where part 2 stops: one letter, for ever, and PC8 to PC13 are 2 (page $02). PC4 to PC7 say
;      which. No cell, no jump with a condition, and nothing is read. The letter is stored over
;      and over, which does no harm: see U1.
        ORG $0200
S_JMP:  LDA #'J'        ; $020x: a jump: T does not get from ALUH to CTL
        STA RBR
        GO  S_JMP
        ORG $0210
S_ZERO: LDA #'Z'        ; $021x: zero, or not zero: ZL
        STA RBR
        GO  S_ZERO
        ORG $0220
S_SIGN: LDA #'N'        ; $022x: negative or not
        STA RBR
        GO  S_SIGN
        ORG $0230
S_CARRY: LDA #'C'       ; $023x: a jump on the carry
        STA RBR
        GO  S_CARRY
        ORG $0240
S_FUNC: LDA #'F'        ; $024x: XOR, AND, OR: F0, F1, F2
        STA RBR
        GO  S_FUNC
        ORG $0250
S_ADD:  LDA #'A'        ; $025x: a sum: C1 to C7, and C4 on its way to the high chip
        STA RBR
        GO  S_ADD
        ORG $0260
S_CY:   LDA #'Y'        ; $026x: the carry flag does not come back to the low chip: CY
        STA RBR
        GO  S_CY
        ORG $0270
S_SHIFT: LDA #'S'       ; $027x: shift right: D4 to ALUL, D0 to ALUH
        STA RBR
        GO  S_SHIFT
        ORG $0280
S_D0:   LDA #'0'        ; $028x to $02Fx: data line 0 to 7, at the ALU chip that has that bit
        STA RBR
        GO  S_D0
        ORG $0290
S_D1:   LDA #'1'
        STA RBR
        GO  S_D1
        ORG $02A0
S_D2:   LDA #'2'
        STA RBR
        GO  S_D2
        ORG $02B0
S_D3:   LDA #'3'
        STA RBR
        GO  S_D3
        ORG $02C0
S_D4:   LDA #'4'
        STA RBR
        GO  S_D4
        ORG $02D0
S_D5:   LDA #'5'
        STA RBR
        GO  S_D5
        ORG $02E0
S_D6:   LDA #'6'
        STA RBR
        GO  S_D6
        ORG $02F0
S_D7:   LDA #'7'
        STA RBR
        GO  S_D7

; ---- Where part 3 stops. What is wrong has been said, so these are silent: $030x a data line, or no RAM
;      in a machine that should have one is not here: that starts again. $031x an address line. $032x a cell.
;      $034x: INC and DEC. $033x: a fault that was found with RAM in use: a key brings the menu.
        ORG $0300
S_DATA: GO  S_DATA
        ORG $0310
S_ADDR: GO  S_ADDR
        ORG $0320
S_CELL: GO  S_CELL
        ORG $0330
S_RAM:  LDA LSR
        AND #$01
        JZ  S_RAM
        JMP MENU
        ORG $0340
S_INC:  GO  S_INC

        ORG $0400       ; $040x: part 4
S_MACH: LDA LSR
        AND #$01
        JZ  S_MACH
        JMP MENU

        ORG $0500       ; $050x: part 5
S_SER:  LDA LSR
        AND #$01
        JZ  S_SER
        JMP MENU

; ---- With RAM: the routines that everything after it uses. Each has two cells for its way back.
; Send A. PUTDG sends it as a digit, 0 to F.
PUTDG:  ADD #$F6        ; 10 or more? That carries,
        JNC PD1
        ADD #7          ;   and is a letter
PD1:    ADD #$3A
PUTC:   STA CH
PC1:    LDA LSR
        AND #$20
        JZ  PC1
        LDA CH
        STA RBR
        RET PUTC
; Send A as two digits.
PUTHX:  STA HX
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F
        CALL PUTC/PUTDG
        LDA HX
        AND #$0F
        CALL PUTC/PUTDG
        RET PUTHX
; Send the text at TBUF, up to a 0. PUTSA sends the one at A, in the cells' page.
PUTS:   LDA #TBUF
PUTSA:  STA P
PS1:    LML P
        LDA M+
        JZ  PS2
        CALL PUTC
        INC P
        JMP PS1
PS2:    RET PUTS
; Wait for a key. A = the key, and ACC = what the line status said of it.
GETC:   LDA LSR
        STA ACC
        AND #$01
        JZ  GETC
        LDA RBR
        RET GETC

; ---- On to the next page of RAM, but not $FE: the cells and the UART are there. A = 0 after the last.
NEXTP:  INC PH
        XOR #$FE
        JNZ NP1
        LDA #$FF
        STA PH
NP1:    LDA PH
        RET NEXTP

; ---- Add one to a number of five digits, which starts at the cell A.
COUNT:  ADD #4
        STA N
CN1:    LML N
        LDA M+
        ADD #1
        STA N2
        XOR #$3A        ; (one past 9)
        JZ  CN2
        LDA N2
        LML N
        STA M+
        RET COUNT
CN2:    LML N
        STI #'0'
        DEC N
        JMP CN1

; ---- What is wrong: the first words of it, and ERR.
SAYM:   LDA #1
        STA ERR
        SAY "\r\n4 The machine: \0"
        RET SAYM
SAYU:   LDA #1          ; (CALL SAYM/SAYU)
        STA ERR
        SAY "\r\n4 The ALU, U5 or U6: \0"
        RET SAYM
SAYS:   LDA #$02        ; (out of the UART's loop first, or nobody would hear of it)
        STA MCR
        LDA #$07
        STA FCR
        LDA #1
        STA ERR
        SAY "\r\n5 The serial line: \0"
        RET SAYS

        ORG $0700       ; $070x: nothing is wrong. The menu waits for a key
WAITS:  LDA LSR
        AND #$01
        JZ  WAITS
        JMP PICK

; ============================================================
;  2, the second half. Reading the UART, and a line of words
;
;  SCR gives back whatever it was given. Then it can count, and hold a byte for us.
; ============================================================
UART:   LDA #$00
        STA SCR
        LDA SCR
        JNZ UBAD
        LDA #$FF
        STA SCR
        LDA SCR
        XOR #$FF
        JNZ UBAD
        LDA #$55
        STA SCR
        LDA SCR
        XOR #$55
        JNZ UBAD
        LDA LCR         ; another register, which still holds what it was given: is it really another?
        IS  $03,S_REG
        LDA HDR+7       ; the UART is at $FEF8 to $FEFF, and must be silent at $FEF7, where the header is. SCR is $55
        XOR #$55
        JNZ U1A
        LDA #$AA        ; the same there. By chance? Ask again with another byte
        STA SCR
        LDA HDR+7
        XOR #$AA
        JZ  S_WIN
U1A:    LDA #0          ; wait for the U's to be gone, and not for ever: 256 looks are 4,600 steps, or
        STA SCR         ;   seven letters
U2:     LDA LSR
        AND #$40
        JNZ WORDS
        LDA SCR
        ADD #1
        STA SCR
        JNZ U2
        GO  S_SENT

UBAD:   XOR #$FF        ; the bits that are 1 came back wrong. All eight: nothing answers
        JZ  S_NONE
        XOR #$FF
        SHR A
        JC  S_U0
        SHR A
        JC  S_U1
        SHR A
        JC  S_U2
        SHR A
        JC  S_U3
        SHR A
        JC  S_U4
        SHR A
        JC  S_U5
        SHR A
        JC  S_U6
        GO  S_U7

; The words go out by the FIFO, 16 at a time. SEND is LDA #c and STA RBR for each letter.
WORDS:  LDA #$07        ; FIFOs on, and empty
        STA FCR
        SEND "\r\n\nVMH11 test ROM\r\n2 Good so far, with no RAM\r\n"
        JMP RAM

; ---- Two routines for part 4: one calls the other, in the other 8K of the ROM.
SUB1:   ADD #1
        CALL SUB2
        RET SUB1
; ---- And DISP's places.
        PLACE
DX:     JMP XDISP
        PLACE
D1:     DISP JCZ
        JMP XDISP
        PLACE
D2:     DISP JNC
        JMP XDISP
        PLACE
D3:     DISP JNN
        JMP XDISP
        PLACE
D4:     DISP JMP
        JMP XDISP
        PLACE
D5:     LDA #$FF
        ADD #1
        LDA #$80
        DISP JZ
        DISP JNC
        DISP JNN
        DISP JNZ
        JMP XDISP
        PLACE
D6:     DISP JC
        JMP XDISP
        PLACE
D7:     DISP JN
        JMP XDISP
        PLACE
D8:     DISP JCZ
        JMP XDISP
        PLACE
E1:     LDA M+
        IS  @DX,XLMPD
        LDA #$FF
        ADD #3          ; A = 2, and a carry
        LDM W0
        LMPD JNC
        LDA M+
        IS  @E2,XLMPD
        LDA #3
        ADD #0          ; no carry
        LDM W0
        LMPD JNC
        JMP XLMPD
        PLACE
E2:     LDA M+
        IS  @E3,XLMPD
        LDA #$FF
        ADD #5          ; A = 4, and a carry
        LDM W0
        LMPD JMP
        JMP XLMPD
        PLACE
E3:     LDA M+
        JMP EBACK
        PLACE
STEP:   LDA M+          ; NXD's. MAR is behind the byte that brought it here
        IS  $88,XNXD
        RET STEP

; ---- k: every key comes back, with its number. A ! before it: the line status says it came wrong.
KEYS:   SAY "Type. Esc ends\r\n\0"
KY1:    CALL GETC
        STA GOT
        XOR #27
        JZ  PROMPT
        LDA ACC
        AND #$0E
        JZ  KY2
        LDA #'!'
        CALL PUTC
KY2:    LDA GOT
        CALL PUTC
        LDA GOT
        CALL PUTHX
        LDA #32
        CALL PUTC
        JMP KY1

; ---- f: the machine is slow on purpose, four letters' time for each, and only flow control can save what is
;      pasted. A # stands where letters were lost.
FLOW:   SAY "Paste a page of text. # is a lost letter. Esc ends\r\n\0"
        LDA #$83        ; "stop" at 8 letters waiting,
        STA FCR
        LDA #$22        ;   and the UART works RTS and minds CTS by itself
        STA MCR
FL1:    CALL GETC
        STA GOT
        XOR #27
        JZ  PROMPT
        LDA ACC
        AND #$02
        JZ  FL2
        LDA #'#'
        CALL PUTC
FL2:    LDA GOT
        CALL PUTC
        LDA #0
        STA N2
FL3:    INC N2
        JNZ FL3
        JMP FL1

; ---- u: U, for ever, for a scope or a counter.
SENDU:  LDA LSR
        AND #$20
        JZ  SENDU
        LDA #'U'
        STA RBR
        LDA LSR
        AND #$01
        JZ  SENDU
        LDA RBR
        JMP PROMPT

; ============================================================
;  6. The card
; ============================================================
; ---- p: J3's pins, one at a time, for a meter. Each stays as it is until a key comes.
PINS:   SAY "A key: the next. Esc ends\r\n\0"
PN1:    LDA #$02        ; (the 2 is /RTS)
        STA MCR
        SAY "4 5 6 all high\0"
        CALL ASK
        LDA #$03
        STA MCR
        SAY "4 MOSI low, 5 6 high\0"
        CALL ASK
        LDA #$06
        STA MCR
        SAY "5 SCK low, 4 6 high\0"
        CALL ASK
        LDA #$0A
        STA MCR
        SAY "6 CS low, 4 5 high\0"
        CALL ASK
        JMP PN1
; Say how pin 3 reads, and wait for a key. Esc goes back to the menu.
ASK:    LDA MSR
        AND #$80        ; (upside down)
        JNZ AS1
        SAY ". 3 MISO reads high\r\n\0"
        JMP AS2
AS1:    SAY ". 3 MISO reads low\r\n\0"
AS2:    CALL GETC
        XOR #27
        JZ  PROMPT
        RET ASK

; ---- A = an answer as SDCMD gives it, upside down. Show it. SHOW1 shows A as it is. A is still there
;      afterwards. SHOW4 fetches four bytes more and shows them.
SHOW:   XOR #$FF
SHOW1:  STA W0
        CALL PUTHX
        LDA #32
        CALL PUTC
        LDA W0
        XOR #$FF
        RET SHOW
SHOW4:  STC N2,#-4
SH1:    CALL SDX/SDRCV
        CALL SHOW/SHOW1
        INC N2
        JNZ SH1
        RET SHOW4
; ---- Sector SEC: A = 7 to write it and 0 to read it. A = 0 afterwards.
WSEC:   STA W0
        LDM C1
        STI #0
        STI #0
        STI #0
        LDA SEC
        STA C4
        LDA W0
        CALL SDIO
        LDA #0
        RET WSEC

; ---- c: start a card, as sd.asm does it, and show every answer. Then the first sector.
        MACRO CMD       ; its first byte, and its last. C1 to C4 are set before
        STC C5,#\2
        LDA #\1
        CALL SDCMD
        CALL SHOW
        ENDM
CARD:   LDA #0
        STA KIND
        LDM SDSEL
        STI #$27
        LDM C1
        STI #0
        STI #0
        STI #0
        STI #0
        SAY "0: \0"
        CMD $40,$95
        JZ  SDNC
        STC C3,#1,#$AA  ; ("say this back")
        SAY "\r\n8: \0"
        CMD $48,$87
        CALL SHOW4
        STC C3,#0,#0
        LDA #0
        STA N
        SAY "\r\n41: \0"
CD1:    INC N
        JZ  SDFAIL
        LDA #$77        ; 55, "the next is of the other set"
        CALL SDCMD
        STC C1,#$40
        LDA #$69        ; 41, "start"
        CALL SDCMD
        STA GOT
        STC C1,#0
        LDA GOT
        JZ  SDFAIL      ; (no answer)
        XOR #$FF
        JNZ CD1
        CALL SHOW/SHOW1
        SAY "after $\0"
        LDA N
        CALL PUTHX
        SAY " tries\r\n58: \0"
        CMD $7A,$D5
        CALL SHOW4
        SAY "\r\nSector 0: \0"
        LDA #0
        CALL SDIO
        STC BL,#0
CD2:    LML BL          ; its first 16 bytes
        LMH #>SDBUF
        LDA M+
        CALL SHOW/SHOW1
        INC BL
        IS  16,CD2
        SAY "\r\nAs the other ROMs do it: \0"
        CALL SDMNT
        LDA #1
        STA KIND
        SAY "good, and it is ours\r\n\0"
        JMP PROMPT

SDNC:   SAY "No card\r\n\0"
        JMP PROMPT
SDOLD:  SAY "Old card: it counts in bytes\r\n\0"
        JMP PROMPT
SDFAIL: SAY "Card failed\r\n\0"
        JMP PROMPT
SDNOT:  SAY "not ours: format it\r\n\0"
        JMP PROMPT

; ---- w: write a sector and read it back. Only on a card that is ours, which is looked at again each time, only after a
;      y, and only one of sectors 16 to 255: they are between the directory and the first file, and nothing uses them.
WRITE:  LDA KIND
        JNZ WR0
        SAY "c first\r\n\0"
        JMP PROMPT
WR0:    CALL SDMNT
        SAY "Write to sector $\0"
        LDA SEC
        CALL PUTHX
        SAY "? y \0"
        CALL GETC
        IS  'y',PROMPT
        STA BL          ; each byte is its own low address, XOR the sector. The second half is upside down
WR1:    LDA BL
        XOR SEC
        LML BL
        LMH #>SDBUF
        STA M+
        XOR #$FF
        LML BL
        LMH #>SDBUF+256
        STA M+
        INC BL
        JNZ WR1
        LDA #7
        CALL WSEC
        LMH #>SDBUF     ; spoil two bytes, so that what is read is seen to be read
        LML #0
        STI #0
        STI #0
        LDA #0
        CALL WSEC
        STA BL
WR2:    LDA BL
        XOR SEC
        LML BL
        LMH #>SDBUF
        XOR M+
        JNZ WRBAD
        LDA BL
        XOR SEC
        XOR #$FF
        LML BL
        LMH #>SDBUF+256
        XOR M+
        JNZ WRBAD
        INC BL
        JNZ WR2
        SAY "\r\nWritten, read back, and the same\r\n\0"
        INC SEC        ; the next time, the next one
        JNZ PROMPT
        LDA #16
        STA SEC
        JMP PROMPT
WRBAD:  SAY "\r\nIt came back different\r\n\0"
        JMP PROMPT
; ---- What sd.asm asks for: how to fetch and store the bytes of a sector. They are always in SDBUF.
        MACRO SDGET
        LDA BH
        LML BL
        LMH A
        LDA M+
        JMP \1
        ENDM
        MACRO SDPUT             ; through the page SDPG, for the page is not a number that is known here
        LDA BH
        LML BL
        LMH #SDPG
        STA M+
        LDA SDT
        LML BL
        LMH #SDPG
        LMH M+
        STA M+
        ENDM
        MACRO SDSTEP
        LDA #1          ; (not INC, which leaves the carry alone)
        ADDS BL
        LDA #0
        ADCS BH
        ENDM
        MACRO SDPTR
        STC BL,#0,#>SDBUF
        ENDM
        MACRO SDDPTR
        ENDM
        MACRO SDFOLDER          ; (folder 0)
        ENDM
        INCLUDE ../../shared/sd.asm

; ---- Where the second half of part 2 stops: page $12. As in page $02: one letter, for ever.
;      A data line that is bad at the UART changes the letters on their way out too. So each of the
;      eight letters is still one that nothing else sends when its own bit is the other way:
;      b c, d f, h l, e m, g w, i I, 8 x, and k or a letter that is not in ASCII.
        ORG $1200
S_NONE: LDA #'R'        ; $120x: nothing comes back from the UART: its /RD
        STA RBR
        GO  S_NONE
        GO  S_JMP       ; ($120A: see J0)
        ORG $1210
S_REG:  LDA #'L'        ; $121x: one register for another: A0, A1, A2 at the UART
        STA RBR
        GO  S_REG
        ORG $1220
S_SENT: LDA #'T'        ; $122x: the UART never says that it has sent
        STA RBR
        GO  S_SENT
        ORG $1230
S_U0:   LDA #'b'        ; $123x to $12Ax: data line 0 to 7 at the UART, on the way back
        STA RBR
        GO  S_U0
        ORG $1240
S_U1:   LDA #'d'
        STA RBR
        GO  S_U1
        ORG $1250
S_U2:   LDA #'h'
        STA RBR
        GO  S_U2
        ORG $1260
S_U3:   LDA #'e'
        STA RBR
        GO  S_U3
        ORG $1270
S_U4:   LDA #'g'
        STA RBR
        GO  S_U4
        ORG $1280
S_U5:   LDA #'i'
        STA RBR
        GO  S_U5
        ORG $1290
S_U6:   LDA #'8'
        STA RBR
        GO  S_U6
        ORG $12A0
S_U7:   LDA #'k'
        STA RBR
        GO  S_U7


; ============================================================
;  3. RAM
;
;  First with no cells: one cell with four bytes in it, then 17 addresses, then the page that the cells
;  are in. The number of the line that is wrong is kept in IER, which has just room for 0 to 15.
; ============================================================
; ---- The data lines. SCR gathers the bits that are ever wrong.
RAM:    LDA #0
        STA SCR
        STA W0
        LDA W0
        STA SCR         ; (all that should be 0)
        LDA #$FF
        STA W0
        LDA W0
        XOR #$FF
        OR  SCR
        STA SCR
        LDA #$55
        STA W0
        LDA W0
        XOR #$55
        OR  SCR
        STA SCR
        LDA #$AA
        STA W0
        LDA W0
        XOR #$AA
        OR  SCR
        JZ  LINES
        XOR #$FF
        JNZ DBAD
; All eight lines are wrong: nothing answers. That is right for step 2 of the guide, so it starts again.
        SEND "3 No RAM. Right for step 2. If U10 is in: pins 22 24 29 30\r\n"
NR1:    LDA LSR         ; (all of it has to be out: RESET turns the FIFOs off)
        AND #$40
        JZ  NR1
        GO  RESET

DBAD:   XOR #$FF        ; which is the first? IER counts
        STA SCR
        LDA #0
        STA IER
DB1:    LDA SCR
        SHR A
        JC  DNAME
        STA SCR
        LDA IER
        ADD #1
        STA IER
        JMP DB1
DNAME:  SEND "3 RAM: D"
        LDA IER
        OR  #'0'
        STA RBR
        SEND " bad. U10 pin "
        LDA IER
        JNZ DP1
        SEND "13"
        GO  DPE
DP1:    LINEIS 1,DP2
        SEND "14"
        GO  DPE
DP2:    LINEIS 2,DP3
        SEND "15"
        GO  DPE
DP3:    LINEIS 3,DP4
        SEND "17"
        GO  DPE
DP4:    LINEIS 4,DP5
        SEND "18"
        GO  DPE
DP5:    LINEIS 5,DP6
        SEND "19"
        GO  DPE
DP6:    LINEIS 6,DP7
        SEND "20"
        GO  DPE
DP7:    SEND "21"
DPE:    SEND "\r\n"
        GO  S_DATA

; ---- The address lines. Each address that has one line on gets that line's number and one more, and
;      then address 0 gets 0. A line that is stuck, or cut, makes its address and address 0 the same
;      cell, so 0 is found there. One that is joined to another finds the other's number.
;      SCR is the address, one bit of it, and IER the line's number.
LINES:  LDA #1
        STA SCR
        LDA #0
        STA IER
LN1:    LDA IER         ; A0 to A7
        ADD #1
        LML SCR
        LMH #0
        STA M+
        STA IER
        LDA SCR         ; twice as much: the next line
        ADD A
        STA SCR
        JNZ LN1
        LML #0,#$01     ; A8 to A15
        STI #9
        LML #0,#$02
        STI #10
        LML #0,#$04
        STI #11
        LML #0,#$08
        STI #12
        LML #0,#$10
        STI #13
        LML #0,#$20
        STI #14
        LML #0,#$40
        STI #15
        LML #0,#$80
        STI #16
        LML #0,#$00
        STI #0
        LDA #0
        STA IER
        STA MCR         ; (one more place to keep something: a 1 here is "a line was bad". It moves
                        ;   a pin of the card's, which does not listen: its select is high)
LN3:    LDA #1          ; look. The address: 1, moved left by the low 3 bits of the line's number
        STA SCR
        LDA IER
        AND #1
        JZ  LN4
        LDA #2
        STA SCR
LN4:    LDA IER
        AND #2
        JZ  LN5
        LDA SCR
        ADD A
        ADD A
        STA SCR
LN5:    LDA IER
        AND #4
        JZ  LN6
        LDA SCR
        ADD A
        ADD A
        ADD A
        ADD A
        STA SCR
LN6:    LDA IER         ; and in the low half, or in the high half
        AND #8
        JNZ LN7
        LML SCR
        LMH #0
        JMP LN8
LN7:    LDA SCR
        LMH A
        LML #0
LN8:    LDA M+
        SUB #1
        XOR IER
        JNZ ABAD
LN9:    LDA IER
        ADD #1
        STA IER
        XOR #16
        JNZ LN3
        LDA MCR
        JZ  CELLS
        GO  S_ADDR

ABAD:   XOR IER         ; what was found, less 1: another line's number, or $FF
        STA SCR
        SEND "3 RAM: A"
        LDA IER         ; (as a number: 0 to 15)
        ADD #$F6        ; 10 or more? That carries, and leaves the second digit
        JNC AN1
        LDA #'1'
        STA RBR
        LDA IER
        ADD #$F6
        JMP AN2
AN1:    LDA IER
AN2:    ADD #'0'
        STA RBR
        LDA SCR
        JN  AB1
        SEND " joined to A"
        LDA SCR         ; (as a number: 0 to 15)
        ADD #$F6        ; 10 or more? That carries, and leaves the second digit
        JNC AN3
        LDA #'1'
        STA RBR
        LDA SCR
        ADD #$F6
        JMP AN4
AN3:    LDA SCR
AN4:    ADD #'0'
        STA RBR
        JMP AB2
AB1:    SEND " stuck"
AB2:    SEND ". U10 pin "
        LINEIS 0,AP1
        SEND "12, U7 pin 14"
        GO  PINEND
AP1:    LINEIS 1,AP2
        SEND "11, U7 pin 15"
        GO  PINEND
AP2:    LINEIS 2,AP3
        SEND "10, U7 pin 16"
        GO  PINEND
AP3:    LINEIS 3,AP4
        SEND "9, U7 pin 17"
        GO  PINEND
AP4:    LINEIS 4,AP5
        SEND "8, U7 pin 18"
        GO  PINEND
AP5:    LINEIS 5,AP6
        SEND "7, U7 pin 19"
        GO  PINEND
AP6:    LINEIS 6,AP7
        SEND "6, U7 pin 20"
        GO  PINEND
AP7:    LINEIS 7,AP8
        SEND "5, U7 pin 21"
        GO  PINEND
AP8:    LINEIS 8,AP9
        SEND "27, U8 pin 18"
        GO  PINEND
AP9:    LINEIS 9,AP10
        SEND "26, U8 pin 17"
        GO  PINEND
AP10:   LINEIS 10,AP11
        SEND "23, U8 pin 15"
        GO  PINEND
AP11:   LINEIS 11,AP12
        SEND "25, U8 pin 16"
        GO  PINEND
AP12:   LINEIS 12,AP13
        SEND "4, U8 pin 22"
        GO  PINEND
AP13:   LINEIS 13,AP14
        SEND "28, U8 pin 19"
        GO  PINEND
AP14:   LINEIS 14,AP15
        SEND "3, U8 pin 20"
        GO  PINEND
AP15:   SEND "31, U8 pin 21"
PINEND: SEND "\r\n"
        LDA #1
        STA MCR
        JMP LN9         ; the others too: two that are neighbours are joined by solder

; ---- The cells: page $FE up to the header and the UART. Each gets its own address, and then the same upside down.
;      SCR counts, and is the address too.
CELLS:  LDA #0
        STA SCR
CE1:    LDA SCR         ; (this leaves MAR in page $FE)
        LML A
        STA M+
        LDA SCR
        ADD #1
        STA SCR
        IS  $F0,CE1
        STA SCR
CE2:    LDA SCR
        LML A
        XOR M+
        JNZ CBAD
        LDA SCR
        ADD #1
        STA SCR
        IS  $F0,CE2
        STA SCR
CE3:    LDA SCR
        LML A
        XOR #$FF
        STA M+
        LDA SCR
        ADD #1
        STA SCR
        IS  $F0,CE3
        STA SCR
CE4:    LDA SCR
        LML A
        XOR #$FF
        XOR M+
        JNZ CBAD
        LDA SCR
        ADD #1
        STA SCR
        IS  $F0,CE4
        JMP INCS

CBAD:   SEND "3 RAM: cell FE"
        LDA SCR         ; the first digit: 0 to 9 or A to F
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F
        ADD #$F6
        JNC CB1
        ADD #7
CB1:    ADD #$3A
        STA RBR
        LDA SCR
        AND #$0F
        ADD #$F6
        JNC CB2
        ADD #7
CB2:    ADD #$3A
        STA RBR
        SEND " bad. U10\r\n"
        GO  S_CELL

; ---- INC and DEC, for the text needs them. S0 tells the ALU chips that a LDA is an INC. If U5 or U6 never sees that, the cell stays as it is, or
;      half of it does.
INCS:   LDA #$0F
        STA W0
        INC W0
        IS  $10,INBAD
        LDA W0
        IS  $10,INBAD
        DEC W0
        IS  $0F,INBAD
        LDA W0
        IS  $0F,INBAD
        LDA #$FF
        STA W0
        INC W0
        JNZ INBAD
        DEC W0
        IS  $FF,INBAD
        SEND "3 RAM: lines and cells good\r\n"
        JMP START
; ---- The last of DISP's places, for part 4. It is here because this is between $1000 and $1FFF. PC12 is 1 there, and that comes from D4, which goes straight to
;      PCH for a DISP. All the others are below $1000.
        PLACE
D9:     LDA M+
        JMP DBACK

INBAD:  SEND "3 INC or DEC is wrong. S0: U5 pin 14, U6 pin 10\r\n"
        GO  S_INC

; ============================================================
;  RAM works, as far as the cells go. From here on this is an ordinary program.
; ============================================================
START:  LDA #$02        ; /RTS low: the terminal may send. (Until now it was told to wait. Not $22: with
        STA MCR         ;   that a high /CTS would stop the machine from saying anything)
        LDA #0
        STA KIND
        LDA #16
        STA SEC
        CALL TRAM
        LDA ERR
        JNZ S_RAM
        SAY "\r\n\0"
        CALL TMACH
        LDA ERR
        JNZ S_MACH
        SAY "\r\n\0"
        CALL TSER
        LDA ERR
        JNZ S_SER
        SAY "\r\n\0"
        JMP NOTES
ST2:    SAY "All good\r\n\0"

MENU:   SAY "\r\nr RAM  m machine  s serial  a all, for ever\r\n\0"
        SAY "k keys  f flow control  u U for ever  h header\r\n\0"
        SAY "p the card's pins  c card  w write to it\r\n\0"
PROMPT: LDA #$02
        STA MCR
        LDA #$01        ; (only the FIFOs on: a letter may still be on its way out)
        STA FCR
        SAY "\r\n> \0"
        JMP WAITS
PICK:   LDA RBR
        STA KEY
        CALL PUTC
        SAY "\r\n\0"
        LDA KEY
        IS  'r',PK1
        CALL TRAM
        JMP PROMPT
PK1:    LDA KEY
        IS  'm',PK2
        CALL TMACH
        JMP PROMPT
PK2:    LDA KEY
        IS  's',PK3
        CALL TSER
        JMP PROMPT
PK3:    LDA KEY
        XOR #'a'
        JZ  ALL
        LDA KEY
        XOR #'k'
        JZ  KEYS
        LDA KEY
        XOR #'f'
        JZ  FLOW
        LDA KEY
        XOR #'u'
        JZ  SENDU
        LDA KEY
        XOR #'h'
        JZ  HEADER
        LDA KEY
        XOR #'p'
        JZ  PINS
        LDA KEY
        XOR #'c'
        JZ  CARD
        LDA KEY
        XOR #'w'
        JZ  WRITE
        JMP MENU

; ---- All of them, for ever, until a key comes. Each pass writes over the line of the one before,
;      but a fault has lines of its own, which stay.
ALL:    LDM PASS
        STI #'0'
        STI #'0'
        STI #'0'
        STI #'0'
        STI #'0'
        STI #'0'        ; (FLT)
        STI #'0'
        STI #'0'
        STI #'0'
        STI #'0'
        STI #0
AL1:    LDA #PASS
        CALL COUNT
        SAY "\rPass \0"
        LDA FLT         ; (a text ends at a 0: so put one after the passes, for a moment)
        STA W3
        LDA #0
        STA FLT
        LDA #PASS
        CALL PUTS/PUTSA
        LDA W3
        STA FLT
        SAY ", faults \0"
        LDA #FLT
        CALL PUTS/PUTSA
        SAY ": \0"
        CALL TRAM
        LDA ERR
        JZ  AL2
        LDA #FLT
        CALL COUNT
AL2:    CALL TMACH
        LDA ERR
        JZ  AL3
        LDA #FLT
        CALL COUNT
AL3:    LDA LSR         ; (now, for the next test empties the FIFOs)
        AND #$01
        JNZ AL5
        CALL TSER
        LDA ERR
        JZ  AL4
        LDA #FLT
        CALL COUNT
AL4:    LDA LSR
        AND #$01
        JZ  AL1
AL5:    LDA RBR
        JMP PROMPT

; ---- h: what the chip on the expansion header answers at each of its eight addresses. With no chip there nobody answers, and
;      the numbers mean nothing.
HEADER: LDA #HDR
        STA Y
        SAY "FEF0: \0"
HD1:    LML Y
        LDA M+
        CALL PUTHX
        LDA #32
        CALL PUTC
        INC Y
        XOR #RBR
        JNZ HD1
        SAY "\r\n\0"
        JMP PROMPT

; ============================================================
;  3 again: all of RAM, but for page $FE
;
;  Every byte is given the low half of its own address, then its page, and then both again upside down. So
;  each bit of each cell holds a 0 and a 1, and no two cells hold the same both times: an address
;  that finds the wrong cell finds the wrong byte. Everything is stored before anything is looked at.
;  It takes 1.2 seconds.
; ============================================================
TRAM:   LDA #0
        STA ERR
        STA INV
        SAY "3 RAM \0"
TR0:    LDA #0          ; ---- the low half
        STA PL
        STA PH
TR1:    LDA INV
        JNZ TR3
        LDA PH
        LMH A
        LML #0
        LDA #0
TR2:    STA M+
        ADD #1
        JNZ TR2
        JMP TR5
TR3:    LDA PH
        LMH A
        LML #0
        LDA #$FF
TR4:    STA M+
        SUB #1
        JNC TR4
TR5:    CALL NEXTP
        JNZ TR1
TR6:    LDA PH          ; look: MAR = P, by hand, so nothing leans on MAR counting
        LML PL
        LMH A
        LDA M+
        XOR PL
        XOR INV
        JNZ RBADL
        INC PL
        JNZ TR6
        CALL NEXTP
        JNZ TR6
        LDA #'.'
        CALL PUTC
TR7:    LDA INV         ; ---- the page. (The carry says whether it is upside down: LMH leaves it alone)
        SHR A
        LDA PH
        LML PL
        LMH A
        JNC TR8
        XOR #$FF
TR8:    STA M+          ; 16 at a time
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        LDA #16
        ADDS PL
        JNZ TR7
        CALL NEXTP
        JNZ TR7
TR9:    LDA PH
        LML PL
        LMH A
        LDA M+
        XOR PH
        XOR INV
        JNZ RBADH
        INC PL
        JNZ TR9
        CALL NEXTP
        JNZ TR9
        LDA #'.'
        CALL PUTC
        LDA INV
        XOR #$FF
        STA INV
        JNZ TR0
        SAY " good. \0"
        RET TRAM

RBADL:  STA GOT         ; the bits that are wrong
        LDA PL
        JMP RB1
RBADH:  STA GOT
        LDA PH
RB1:    XOR INV
        STA WANT
        XOR GOT
        STA GOT
        SAY "\r\n3 RAM: $\0"
        LDA PH
        CALL PUTHX
        LDA PL
        CALL PUTHX
        SAY " holds $\0"
        LDA GOT
        CALL PUTHX
        SAY ", not $\0"
        LDA WANT
        CALL PUTHX
        SAY ". U10\r\n\0"
        LDA #1
        STA ERR
        RET TRAM

; ---- And three more that part 2 can stop at: page $22, because page $02 is full.
        ORG $2200
S_SHORT: LDA #'H'       ; $220x: a short jump: S1 at PCH
        STA RBR
        GO  S_SHORT
        GO  S_JMP       ; ($220A: see J0)
        ORG $2210
S_S0:   LDA #'I'        ; $221x: S0 looks high to ALUL or ALUH, so LDA is INC there
        STA RBR
        GO  S_S0
        ORG $2220
S_WIN:  LDA #'W'        ; $222x: the UART answers at $FEF7 too: A3 at its CS1
        STA RBR
        GO  S_WIN
SUB2:   ADD #2          ; (see SUB1)
        RET SUB2
        ORG $2230

; ---- Part 4's short jumps, here because they need a page to themselves: see JC0.
JS:     CALL SIG0
JS0:    CALL LOADAC
        JMP JS1
        INC SGL
JS1:    CALL LOADAC
        JCZ JS2
        LDA #2
        CALL SGADD
JS2:    CALL LOADAC
        JZ  JS3
        LDA #4
        CALL SGADD
JS3:    CALL LOADAC
        JNZ JS4
        LDA #8
        CALL SGADD
JS4:    CALL LOADAC
        JC  JS5
        LDA #16
        CALL SGADD
JS5:    CALL LOADAC
        JNC JS6
        LDA #32
        CALL SGADD
JS6:    CALL LOADAC
        JN  JS7
        LDA #64
        CALL SGADD
JS7:    CALL LOADAC
        JNN JS8
        LDA #128
        CALL SGADD
JS8:    CALL NEXTAB/NEXTA
        JNZ JS0
        LDA SGL
        IS  <S_COND,XSHRT
        LDA SGH
        IS  >S_COND,XSHRT
        JMP SUMS

; ============================================================
;  4. The machine
;
;  Every instruction, by what it does to A, to RAM and to MAR. Where MAR is afterwards is seen by the next M+: the byte that it finds
;  has to be the right one's neighbour.
; ============================================================
TMACH:  LDA #0
        STA ERR
        SAY "4 The machine\0"

; ---- Storing, and MAR counting from one page to the next. Page $41 is for playing in, and page $40 too.
        LML #$FE,#$40
        STI #$11
        STI #$22
        STI #$33
        LML #$00,#$41
        LDA M+
        IS  $33,XSTI
        LML #$FF,#$40
        LDA M+
        ADD A
        ADD M+
        IS  $77,XSTI    ; ($22 twice, and $33)
        LML #$FD,#$40   ; a block: up to and with the 0. Then an STI by itself
        STI #5
        STI #6
        STI #7
        STI #8
        STI #9
        STI #0
        STI #$44
        LML #$FD,#$40
        LDA M+          ; (twice what there is, and the next: so the order counts too)
        ADD A
        ADD M+
        ADD A
        ADD M+
        ADD A
        ADD M+
        ADD A
        ADD M+
        ADD A
        ADD M+
        ADD A
        ADD M+
        IS  $18,XBLK
        STC W0,#$12,#$34        ; two bytes to a cell, and one
        LDA #$56
        STA M+
        LDM W0
        LDA M+
        ADD A
        ADD M+
        ADD A
        ADD M+
        IS  $06,XSTC
        STC W0,#$21
        LDA #$43
        STA M+
        LDM W0
        LDA M+
        ADD A
        ADD M+
        IS  $85,XSTC

; ---- The ways to load MAR. Page $40 gets its own low addresses first, for this and for the registers.
        LML #0,#$40
        LDA #0
MP1:    STA M+
        ADD #1
        JNZ MP1
        LML #$10,#$41
        STI #$A1        ; at $4110,
        STI #$20        ;   then a low half,
        STI #$40        ;   a page,
        STI #$FE        ;   and the page that the cells are in
        STC W0,#$30     ; a pointer in a cell
        STC W2,#$A3
        LML #$10        ; #n     (the page is $FE still)
        LMH #$41        ; #n     MAR = $4110
        LDA M+
        IS  $A1,XMAR
        LMH M+          ; M+     MAR = $2011: the byte was $20. That page is RAM too
        LML #$12,#$41   ; #n,#p  MAR = $4112
        LMH M+          ;        MAR = $4012: this one does not count
        LDA M+
        IS  $12,XMAR
        LML #$11,#$41
        LML M+,#$40     ; M+,#p  MAR = $4020
        LDA M+
        IS  $20,XMAR
        LML #$11,#$41
        LML M+          ; M+     MAR = $4120
        LMH #$40        ;        MAR = $4020
        LDA M+
        IS  $20,XMAR
        LML W0,#$40     ; cell,#p  MAR = $4030
        LDA M+
        IS  $30,XMAR
        LDA #W2
        STA WX
        LML WX          ; cell   MAR = W2
        LDA M+
        IS  $A3,XMAR
        LDA #$45
        LML A,#$40      ; A,#p   MAR = $4045
        LDA M+
        IS  $45,XMAR
        LDA #$41
        LMH A           ; A      MAR = $4146
        LDA #$10
        LML A           ; A      MAR = $4110
        LDA M+
        IS  $A1,XMAR
        LDA #$52
        LML #$12,#$41
        LMP             ; the byte at MAR is the page, and A the low half: MAR = $4052
        LDA M+
        IS  $52,XLMP
        LDA #$62
        LML #$12,#$41
        LMPA            ; the same, and then LDA M+ too, in one instruction: A = the byte at $4062,
        IS  $62,XLMPA
        LDA M+          ;   and MAR = $4063
        IS  $63,XLMPA
        LML #$52,#$40   ; (and where INM begins)
        LDA M+
        INM             ; MAR = $4054
        LDA M+
        IS  $54,XINM
        LDA M+          ; (and it was not an INM too many)
        IS  $55,XINM

; ---- A with the RAM at MAR, with a cell, with itself, and with a number: the eight functions, one after another. $5A is what A
;      begins with each time, and $3C the other.
        LML #$80,#$41
        STI #$3C        ; (one for each function, and a $77 after it to see where MAR is)
        STI #$77
        STI #$3C
        STI #$77
        STI #$3C
        STI #$77
        STI #$3C
        STI #$77
        STI #$3C
        STI #$77
        STI #$3C
        STI #$77
        STI #$3C
        STI #$77
        STI #$3C
        STI #$77
        STC W0,#$3C
        MACRO OPA       ; the function, and what is right for $5A and $3C, with no carry before
        LML #$80+\1+\1,#$41
        LDA #$5A
        ADD #0
        CODE $60+\1     ; op M+
        IS  \2,XOPM
        LDA M+
        IS  $77,XOPM
        LDA #$5A
        ADD #0
        CODE $68+\1     ; op cell
        CODE W0
        IS  \2,XOPC
        LDA M+          ; (MAR is still on it)
        IS  $3C,XOPC
        LDA #$5A
        ADD #0
        CODE $08+\1     ; op #n
        CODE $3C
        IS  \2,XOPN
        ENDM
        OPA 0,$3C
        OPA 1,$18
        OPA 2,$7E
        OPA 3,$66
        OPA 4,$96
        OPA 5,$96
        OPA 6,$1E
        OPA 7,$1E
        LDA #$5A        ; and with itself
        ADD A
        IS  $B4,XOPA
        LDA #$DA
        ADD A           ; $B4, and a carry,
        ADC A           ;   $69 and a carry again
        IS  $69,XOPA
        LDA #$DA
        AND A
        OR  A
        IS  $DA,XOPA
        LDA #$80
        ADD A           ; (a carry)
        LDA #$5A
        SBB A           ; -1
        IS  $FF,XOPA
        LDA #$5A
        SUB A
        JNZ XOPA
        LDA #$5A
        XOR A
        JNZ XOPA

; ---- The same, and the answer goes back to where the other came from: opS. A begins with $5A, the other is $3C, and there is a carry before. MAR
;      is on the next cell then.
        MACRO OPS       ; the function, and what is right with a carry before
        STC W0,#$3C,#$77
        LDA #$FF
        ADD #1
        LDA #$5A
        CODE $20+\1     ; opS cell
        CODE W0
        IS  \2,XOPS
        LDA M+
        IS  $77,XOPS
        LDA W0
        IS  \2,XOPS
        LML #$90,#$41
        STI #$3C
        STI #$77
        LDA #$FF
        ADD #1
        LDA #$5A
        LML #$90
        CODE $38+\1     ; opS M+
        IS  \2,XOPT
        LDA M+
        IS  $77,XOPT
        LML #$90
        LDA M+
        IS  \2,XOPT
        ENDM
        OPS 2,$7E
        OPS 3,$66
        OPS 4,$96
        OPS 5,$97
        OPS 6,$1E
        OPS 7,$1D
        MACRO INCOF    ; INC: what is there, and what is right. The carry has to come through
        STC W0,#\1,#$77
        LDA #$FF
        ADD #1
        INC W0
        JNC XINC
        XOR W0
        JNZ XINC
        LDA W0
        IS  \2,XINC
        LML #$90,#$41
        STI #\1
        LML #$90
        LDA #0
        ADD #0
        INC M+
        JC  XINC
        IS  \2,XINC
        LML #$90,#$41
        LDA M+
        IS  \2,XINC
        ENDM
        MACRO DECOF    ; and DEC
        STC W0,#\1,#$77
        LDA #$FF
        ADD #1
        DEC W0
        JNC XINC
        XOR W0
        JNZ XINC
        LDA W0
        IS  \2,XINC
        LML #$90,#$41
        STI #\1
        LML #$90
        LDA #0
        ADD #0
        DEC M+
        JC  XINC
        IS  \2,XINC
        LML #$90,#$41
        LDA M+
        IS  \2,XINC
        ENDM
        INCOF $3F,$40
        INCOF $FF,$00
        DECOF $40,$3F
        DECOF $00,$FF
        STC W0,#$40,#$77        ; after INC MAR is on the next cell
        INC W0
        LDA M+
        IS  $77,XINC

; ---- Stacks: a pointer to a cell. TBUF is the stack. (Nothing is said meanwhile.) After DEC MAR is where the pointer
;      points.
        STC TBUF,#$C1,#$C2
        STC TBUF+2,#$C3
        STC WX,#TBUF+3
        DEC WX          ; DEC cell
        IS  TBUF+2,XDEC
        LDA M+
        IS  $C3,XDEC
        LML #$90,#$41   ; DEC M+: the same, but the low half is all that MAR gets
        STI #$83
        LML #$90
        DEC M+
        LDA M+
        IS  $3C,XDEC
        LDA #$C4
        STA (WX)        ; STA (cell): MAR stays on it
        LDA M+
        IS  $C4,XSTP
        LDA TBUF+2
        IS  $C4,XSTP
        POP WX          ; POP cell: the byte below, and MAR stays on it
        IS  $C2,XPOP
        LDA M+
        IS  $C2,XPOP
        LDA WX
        IS  TBUF+1,XPOP
        POP WX
        IS  $C1,XPOP

; ---- The registers' own forms. The code has the register's number, and MAR takes it from there. Register r gets the number
;      $81 + 7 x r, and the cell after the last gets the next: so the neighbour is always known.
        MACRO REGA      ; from the last to the first
        LDA #$81+7*\1
        STA \1+         ; STA r
        LDA M+
        IS  $88+7*\1,XRSTA
        ENDM
        MACRO REGB      ; and from the first to the last. Here r is changed, and the one after it is not yet
        LDA \1+         ; LDA r
        SUB M+
        IS  $F9,XRLDA
        INC \1          ; INC r
        IS  $82+7*\1,XRINC
        LDA M+
        IS  $88+7*\1,XRINC
        LDA #$11
        ADDS \1         ; ADDS r
        IS  $93+7*\1,XRADD
        LDA M+
        IS  $88+7*\1,XRADD
        LML \1,#$40     ; LML r,#p
        LDA M+
        IS  $93+7*\1,XRLML
        ENDM
        MACRO REGV      ; the first eight: numbers. The one after it has been through REGB, and has $9A + 7r
        STC \1,#$C5+\1  ; STC v,#n
        LDA M+
        IS  $9A+7*\1,XRSTC
        LDA #$C5+\1
        XOR \1+         ; XOR v
        JNZ XRXOR
        LDA M+
        IS  $9A+7*\1,XRXOR
        LDA #$FF
        ADD #1
        LDA #$10
        ADCS \1         ; ADCS v
        IS  $D6+\1,XRADC
        LDA M+
        IS  $9A+7*\1,XRADC
        LDA \1=
        IS  $D6+\1,XRADC
        ENDM
        MACRO REGI      ; the last eight: pointers. This one is to TBUF + 2r
        LDA #TBUF+\1+\1
        STA \1=
        LDA #$B1+\1
        STA (\1)        ; STA (i)
        LDA M+
        IS  $B1+\1,XRSTI
        LML \1          ; LML i
        LDA M+
        IS  $B1+\1,XRLMI
        INC \1
        LDA #0
        POP \1          ; POP i
        IS  $B1+\1,XRPOP
        LDA M+
        IS  $B1+\1,XRPOP
        LDA \1=
        IS  TBUF+\1+\1,XRPOP
        ENDM
        STC WX,#$F1
        REGA 15
        REGA 14
        REGA 13
        REGA 12
        REGA 11
        REGA 10
        REGA 9
        REGA 8
        REGA 7
        REGA 6
        REGA 5
        REGA 4
        REGA 3
        REGA 2
        REGA 1
        REGA 0
        REGB 0
        REGB 1
        REGB 2
        REGB 3
        REGB 4
        REGB 5
        REGB 6
        REGB 7
        REGB 8
        REGB 9
        REGB 10
        REGB 11
        REGB 12
        REGB 13
        REGB 14
        REGB 15
        REGV 0
        REGV 1
        REGV 2
        REGV 3
        REGV 4
        REGV 5
        REGV 6
        REGV 7
        REGI 8
        REGI 9
        REGI 10
        REGI 11
        REGI 12
        REGI 13
        REGI 14
        REGI 15

; ---- Calls, one inside another, from one 8K of the ROM to the other. A comes through.
        LDA #$3C
        CALL SUB1
        IS  $3F,XCALL
        LDA #$3C        ; and with a way back that is not the next instruction
        CALL SUB1,CL1
        JMP XCALL
CL1:    IS  $3F,XCALL

; ---- DISP: a whole jump from one byte. It only reaches the lower 8K, so SEQ has to make P5 0. This stands in the upper 8K. Each condition is tried
;      once where it holds and once where it doesn't, with A = 0 and no carry, and then with $80 and a carry. MAR moves on each time.
        LML #$A0,#$41
        STI #@DX
        STI #@DX
        STI #@DX
        STI #@D1
        STI #@D2
        STI #@D3
        STI #@D4
        STI #@D5
        STI #@DX
        STI #@DX
        STI #@DX
        STI #@D6
        STI #@D7
        STI #@D8
        STI #@D9
        STI #$99
        LML #$A0
        LDA #0
        ADD #0
        DISP JNZ
        DISP JC
        DISP JN
        DISP JZ
        JMP XDISP
DBACK:  IS  $99,XDISP

; ---- LMPD: LMP and DISP in one. W0 is the page, $42, and A the low half. Each condition is tried where it doesn't hold, and then where it
;      does. After each, the byte that MAR is on shows that LMP was done, and that MAR moved on by one. The codes go on at E1, E2 and E3.
        LML #$00,#$42
        STI #@DX        ; $4200: LMPD JNZ with A = 0. (No carry: JNC would go)
        STI #@E1        ; $4201: LMPD JNZ with A = 1
        STI #@DX        ; $4202: LMPD JNC with a carry. (A is not 0: JNZ would go)
        STI #@E2        ; $4203: LMPD JNC with none
        STI #@E3        ; $4204: LMPD, with A not 0 and a carry
        STI #$77        ; $4205
        STC W0,#$42
        LDA #0
        ADD #0
        LDM W0
        LMPD JNZ
        LDA M+
        IS  @E1,XLMPD
        LDA #1
        LDM W0
        LMPD JNZ
        JMP XLMPD
EBACK:  IS  $77,XLMPD

        JMP WALKS       ; NXA and NXD, which stand at the end, where there is room

; ---- The conditions, with every A and both carries. A condition that does not hold adds its own number to
;      the sum: 1 for JMP, 2 for JCZ, and so on to 128. The long jumps, and then the short ones.
CONDS:  CALL SIG0
JC0:    CALL LOADAC
        JMP JC1=
        INC SGL
JC1:    CALL LOADAC
        JCZ JC2=
        LDA #2
        CALL SGADD
JC2:    CALL LOADAC
        JZ  JC3=
        LDA #4
        CALL SGADD
JC3:    CALL LOADAC
        JNZ JC4=
        LDA #8
        CALL SGADD
JC4:    CALL LOADAC
        JC  JC5=
        LDA #16
        CALL SGADD
JC5:    CALL LOADAC
        JNC JC6=
        LDA #32
        CALL SGADD
JC6:    CALL LOADAC
        JN  JC7=
        LDA #64
        CALL SGADD
JC7:    CALL LOADAC
        JNN JC8=
        LDA #128
        CALL SGADD
JC8:    CALL NEXTAB/NEXTA
        JNZ JC0
        LDA SGL
        IS  <S_COND,XCOND
        LDA SGH
        IS  >S_COND,XCOND
        JMP JS          ; (the same with short jumps, which have to stand together in one page: page $22)

; ---- The ALU: each function's answers and carries, all added up, are one number that is known.
SUMS:
        MACRO SUM       ; a function: its name is in the names of what is right and of where to go if it is not
        CALL LOADAC
        \1  BB
        CALL NEXTAB
        JNZ SU\1
        LDA SGL
        IS  <Q_\1,XU\1
        LDA SGH
        IS  >Q_\1,XU\1
        ENDM
        CALL SIG0
SUAND:  SUM AND
        CALL SIG0
SUOR:   SUM OR
        CALL SIG0
SUXOR:  SUM XOR
        CALL SIG0
SUADD:  SUM ADD
        CALL SIG0
SUADC:  SUM ADC
        CALL SIG0
SUSUB:  SUM SUB
        CALL SIG0
SUSBB:  SUM SBB
        CALL SIG0
SUSHR:  CALL LOADAC
        SHR A
        CALL NEXTAB
        JNZ SUSHR
        LDA SGL
        IS  <Q_SHR,XUSHR
        LDA SGH
        IS  >Q_SHR,XUSHR
        CALL SIG0
SUINC:  CALL LOADAC
        STA W0
        INC W0
        CALL NEXTAB
        JNZ SUINC
        LDA SGL
        IS  <Q_INC,XUINC
        LDA SGH
        IS  >Q_INC,XUINC
        CALL SIG0
SUDEC:  CALL LOADAC
        STA W0
        DEC W0
        CALL NEXTAB
        JNZ SUDEC
        LDA SGL
        IS  <Q_DEC,XUDEC
        LDA SGH
        IS  >Q_DEC,XUDEC
        JMP MARS

; ---- For those: start, and on to the next pair. AA goes through all 256 values, BB through the 16
;      whose halves are the same, and CF is 0 and then 1: so each ALU chip meets every pair of half
;      bytes, with a carry and without. A = 0 after the last.
SIG0:   LDM AA          ; (AA, BB, CF, and the sum)
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        RET SIG0
NEXTAB: ADCS SGL        ; (the answer and its carry, into the sum)
        LDA #0
        ADCS SGH
        LDA #$11
        ADDS BB
        JNC NA1
        LDA #0
        STA BB
NEXTA:  INC AA
        JNZ NA1
        LDA CF
        XOR #1
        STA CF
        RET NEXTAB
NA1:    LDA #1
        RET NEXTAB
SGADD:  ADDS SGL
        LDA #0
        ADCS SGH
        RET SGADD
; A = AA, and the carry = CF. (Neither RET nor a jump changes them)
LOADAC: LDA CF
        SHR A
        LDA AA
        RET LOADAC

; ---- MAR counting. From the last byte of every page to the next page: the page it came from is stored there.
MARS:   LDA #0
        STA PH
MA1:    LDA PH
        LMH A
        LML #$FF
        INM
        STA M+
        LDA #1
        ADDS PH
        XOR #$FD        ; (not from $FDFF: PL is after it)
        JNZ MA2
        LDA #$FE
        STA PH
MA2:    LDA PH
        JNZ MA1
MA3:    LDA PH
        ADD #1
        LMH A
        LML #0
        SUB M+
        IS  1,XCNT
        LDA #1
        ADDS PH
        XOR #$FD
        JNZ MA4
        LDA #$FE
        STA PH
MA4:    LDA PH
        JNZ MA3
        STA PL          ; and from every byte of a page to the next
MA5:    LDA PL
        LML A
        LMH #$41
        INM
        STA M+
        LDA #1
        ADDS PL
        IS  $FF,MA5
        STA PL
MA6:    LDA PL
        ADD #1
        LML A
        LMH #$41
        SUB M+
        IS  1,XCNT
        LDA #1
        ADDS PL
        IS  $FF,MA6
        LDM $FA         ; and from one of the UART's registers to the next. (Not from the first: to read
        INM             ;   that is to take a key)
        LDA M+
        IS  $03,XCNT
        SAY " good. \0"
        RET TMACH

TMBAD:  CALL PUTS
        SAY "\r\n\0"
        RET TMACH

XSTI:   WRONG "STI, or MAR counting. U7, U8\0"
XBLK:   WRONG "a block store. U3\0"
XSTC:   WRONG "STC cell. U3, U4\0"
XMAR:   WRONG "LML or LMH. U3, U4\0"
XLMP:   WRONG "LMP. U3, U4\0"
XLMPA:  WRONG "LMPA. U3, U4\0"
XINM:   WRONG "INM. U4\0"
XOPM:   WRONG "op M+. U3, U4\0"
XOPC:   WRONG "op cell. U3, U4\0"
XOPN:   WRONG "op #n. U3, U4\0"
XOPA:   WRONG "op A. U3, U4\0"
XOPS:   WRONG "opS cell. U3, U4\0"
XOPT:   WRONG "opS M+. U3, U4\0"
XINC:   WRONG "INC or DEC. U3, U4\0"
XDEC:   WRONG "MAR after DEC. U3, U4\0"
XSTP:   WRONG "STA (cell). U3, U4\0"
XPOP:   WRONG "POP cell. U3, U4\0"
XRSTA:  WRONG "STA r. U3, U7\0"
XRLDA:  WRONG "LDA r. U3, U7\0"
XRINC:  WRONG "INC r. U3, U7\0"
XRADD:  WRONG "ADDS r. U3, U7\0"
XRLML:  WRONG "LML r,#p. U3, U7\0"
XRSTC:  WRONG "STC v. U3, U7\0"
XRXOR:  WRONG "XOR v. U3, U7\0"
XRADC:  WRONG "ADCS v. U3, U7\0"
XRSTI:  WRONG "STA (i). U3, U7\0"
XRLMI:  WRONG "LML i. U3, U7\0"
XRPOP:  WRONG "POP i. U3, U7\0"
XCALL:  WRONG "CALL, RET. U1, U2, U3\0"
XDISP:  WRONG "DISP. U3, U4\0"
XLMPD:  WRONG "LMPD. U3, U4\0"
XNXA:   WRONG "NXA. U3, U4\0"
XNXD:   WRONG "NXD. U3, U4\0"
XCOND:  WRONG "a condition. U6\0"
XSHRT:  WRONG "a short jump. U3, U4\0"
XCNT:   WRONG "MAR counting. U7, U8\0"

; ============================================================
;  5. The serial line
;
;  With MCR's bit 4 on, the UART hears itself, inside: what it sends comes back, its line out stays
;  high, and its four outputs go to its four inputs. That is all of it but the pins.
; ============================================================
TSER:   LDA #0
        STA ERR
        STA N
        SAY "5 The serial line\0"
SE1:    LDA LSR         ; until the last letter has gone
        AND #$40
        JZ  SE1
        LDA #$10
        STA MCR
        LDA #$07
        STA FCR
SE2:    LDA N           ; ---- every byte there is, out and back
        STA RBR
        LDM TL
        STI #0
        STI #$F0        ; (it has 16 x 256 looks to come, which is a hundred letters' time)
SE3:    LDA LSR
        AND #$01
        JNZ SE4
        INC TL
        JNZ SE3
        INC TH
        JNZ SE3
        JMP YNONE
SE4:    LDA RBR
        XOR N
        JNZ YBACK
        INC N
        JNZ SE2
; ---- The FIFOs: 16 stored at once, one more when those have gone, and nothing read meanwhile. The first 16 must be
;      there, in order, and the last must be lost, with bit 1 of the line status to say so.
        LDA FCR         ; (read, this says whether the FIFOs work)
        AND #$C0
        IS  $C0,YFIFO
        LDA #$40
        STA N
SF1:    LDA N
        STA RBR
        INC N
        IS  $50,SF1
        STA ACC
SF2:    LDA LSR
        STA GOT
        ORS ACC
        LDA GOT
        AND #$20
        JZ  SF2
        LDA #$99
        STA RBR
SF3:    LDA LSR
        STA GOT
        ORS ACC
        LDA GOT
        AND #$40
        JZ  SF3
        STA N2
SF4:    INC N2              ; (a moment more, for the way in)
        JNZ SF4
        LDA LSR
        ORS ACC
        AND #$02
        JZ  YFIFO
        LDA #$40
        STA N
SF5:    LDA RBR
        XOR N
        JNZ YFIFO
        INC N
        IS  $50,SF5
        LDA LSR
        AND #$01
        JNZ YFIFO
; ---- The four outputs and the four inputs.
        MACRO WIRE      ; what goes out, and what must come in
        LDA #\1
        STA MCR
        LDA MSR
        AND #$F0
        IS  \2,YWIRE
        ENDM
        WIRE $11,$20
        WIRE $12,$10
        WIRE $14,$40
        WIRE $18,$80
        WIRE $10,$00
        LDA #$02
        STA MCR
        SAY " good. \0"
        RET TSER

TSBAD:  CALL PUTS
        SAY ". U11\r\n\0"
        RET TSER
YNONE:  SERBAD "nothing comes back\0"
YBACK:  SERBAD "a wrong byte back\0"
YFIFO:  SERBAD "the FIFOs\0"
YWIRE:  SERBAD "a modem line\0"

; ============================================================
;  Page $38: see J9. A short jump of part 2 that did not keep its page comes here. All of the page does nothing, up to the way out.
; ============================================================
        ORG $370A
J0:     JMP J1=         ; (see part 2)
        ORG $38F0
        GO  S_SHORT

; ---- What is no fault of the machine's, but good to know. Then it is all good. (There was room here.)
        ORG $3900
NOTES:  LDA MSR
        AND #$10
        JNZ ST1
        SAY "Note: /CTS is high. The other ROMs would wait for ever. JP2, R7\r\n\0"
ST1:    LDA MSR
        AND #$80
        JZ  ST3
        SAY "Note: /DCD is low. At rest J3 pin 3 is high: U11 pin 42, RN1\r\n\0"
ST3:    LDA #$06        ; the card's clock, /OUT1, is low for a moment. (Its select is high, so the card doesn't care.) Its
        STA MCR         ;   neighbour on the socket is /DSR
        LDA MSR
        STA ACC
        LDA #$02
        STA MCR
        LDA ACC
        AND #$60
        JZ  ST2
        SAY "Note: /DSR or /RI is low. RN1, U11 pins 41 43 38\r\n\0"
        JMP ST2

; ---- And what part 4 says if one of the ALU's functions is wrong. (There was room here for this too)
XUAND:  ALUBAD "AND\0"
XUOR:   ALUBAD "OR\0"
XUXOR:  ALUBAD "XOR\0"
XUADD:  ALUBAD "ADD\0"
XUADC:  ALUBAD "ADC\0"
XUSUB:  ALUBAD "SUB\0"
XUSBB:  ALUBAD "SBB\0"
XUSHR:  ALUBAD "SHR A\0"
XUINC:  ALUBAD "INC\0"
XUDEC:  ALUBAD "DEC\0"

; ---- NXA and NXD: part 4 comes by here (there was room). A pointer goes on by one, and its byte is taken. Each of the eight pointers walks over the end of page $41, where the
;      high half has to count too: once with NXA, and once with NXD, which does not jump then but goes on behind itself. After each, the byte
;      that MAR is on shows that it moved on. The pointer itself is looked at in the registers.
        MACRO WALK      ; the pointer
        STC \1,#$FD,#$41
        NXA \1          ; $41FE
        IS  $77,XNXA
        LDA M+
        IS  @STEP,XNXA
        STC R_STEP,#>WA\1,#<WA\1
        NXD \1          ; $41FF: to STEP, and from there to WA
        JMP XNXD
WA\1:   NXD \1          ; $4200, a new page: no jump
        IS  $88,XNXD
        LDA M+
        IS  $99,XNXD
        LDA \1+         ; is the pointer $4200 now?
        JNZ XNXD
        LDA M+
        IS  $42,XNXD
        STC \1,#$FF,#$41
        NXA \1          ; and with NXA
        IS  $88,XNXA
        LDA M+
        IS  $99,XNXA
        LDA \1+
        JNZ XNXA
        LDA M+
        IS  $42,XNXA
        ENDM
WALKS:  LML #$FE,#$41
        STI #$77        ; $41FE
        STI #@STEP
        STI #$88        ; $4200
        STI #$99
        WALK 8
        WALK 9
        WALK 10
        WALK 11
        WALK 12
        WALK 13
        WALK 14
        WALK 15
        JMP CONDS
