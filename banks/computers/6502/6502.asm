; ============================================================
;  ROM bank 11: one 6502, and the computers that were built around it
;
;  The Apple 1 and the KIM-1, of 1976, the Commodore PET of 1977, and a 6502 with CP/M-65. A menu asks which, after every reset. docs/6502.md is for
;  whoever uses them.
;
;  The files, each of which begins with what it is about:
;       65c02.asm           the processor
;       6502.asm            this one: the cells, the menu, and who gets a store to a port, or a load from one
;       apple1.asm          what an Apple 1 had around it: a keyboard, a screen that types, and a monitor
;       kim1.asm            what a KIM-1 had: six digits, a keypad, a timer, and how time is counted
;       pet.asm             what a PET had: a screen of 40 x 25 signs, 60 interrupts a second, and a keyboard's wires. The rest of it is on the card
;                           (CP/M-65 has nothing of its own in the ROM but CPMUP, below, which puts a loader into page $FF. The rest is on the card)
;       calls.asm           what 6502 code can ask this ROM for, and the SD card
;       software/           the 6502 code that the ROM puts into RAM, and what goes on the card
;
;  ONE CELL SAYS WHICH COMPUTER THIS IS. IOP is the page where it has its ports: $D0 is the Apple 1, $17 the KIM-1, and $E8 the PET.
;  The 6502 with CP/M-65 has no ports, and there it is $FF, where nobody stores anything.
;  The processor asks it, at every store that could be for a port. And wherever else the computers differ, the same cell is asked.
;
;  THE 6502'S MEMORY IS VMH11'S, and the same addresses. Nothing is moved when another computer is chosen, and nothing is cleared: so
;  whoever takes the same one again after a reset finds his program as it was. What the ROM itself needs is in page $FE, and for the menu
;  and the page at the start it has page $FF, which every one of the computers gets new when it starts.
; ============================================================

; ---- Which computer
APPLE   = $D0
KIM     = $17
CPM65   = $FF
        MACRO ONLYKIM           ; a code that only the KIM-1's monitor has. For the others it is no instruction
        LDA IOP
        XOR #KIM
        JNZ BAD
        ENDM

IOMASK  = $A8                   ; which loads look closer: see 65c02.asm
BRAPAGE = $02                   ; the rest of BRA is where there is room: page $00 is full,
BITPAGE = $02                   ;   and so is page $0F, for BBR and BBS

; ---- page $FE: 65c02.asm has the cells from $00 to $11. These are for all
KB      = $12                   ; the key that came last, as it was typed
KR      = $13                   ; $80: it has not been read yet
CH      = $14                   ; a character on its way out
HX      = $15                   ; a byte to print in hex
SDS     = $16                   ; the card: the byte on its way to or from it
SDB     = $17                   ;   the bits that are left of it
SDSEL   = $18                   ;   what MCR is with the clock low: $2F holds the card, $27 lets it go
SDP     = $19                   ;   which byte of a command is next
SDIDLE  = $1A                   ;   what the card says while there is nothing to say
SDTO    = $1B                   ;   how long to wait for it: two bytes
SDTO2   = $1C
SDTS    = $1D                   ;   and where the second one starts
SDN     = $1E                   ;   tries at starting a card
SDT     = $1F                   ;   the byte that is read or written
SDW     = $20                   ;   0: reading. Not 0: writing
CNTH    = $21                   ;   how much of the sector is done: 0 to 511, high byte first
CNTL    = $22
C0      = $23                   ;   a command to the card: six bytes. C3 and C4 are the sector's number
C1      = $24
C2      = $25
C3      = $26
C4      = $27
C5      = $28
SDPRE   = C0-40+256             ;   where SDP starts: so many bytes are fetched before a command
T       = $29                   ; what is left of this tick of time: kim1.asm
RETS    = 12                    ; what an RTS counts for, of the bytes that T counts: 24 microseconds for it, its JSR, and the way through what was called
        RETURNS $30,$53         ; the ways back from routines
PNB     = $54                   ; panel.asm's own
PNN     = $55
PNC     = $56
PNK     = $57
PNP     = $58
PNON    = $59                   ; $80: there is a panel
PNSH    = $70                   ; 16 cells: what each digit shows, and the lamps
PNA0    = $C0-PNSH
SIG1    = $AA                   ; which computer's program is in the memory: its page, as in IOP,
SIG2    = $AB                   ;   and the same with all its bits the other way round. So nobody takes junk for it
STQ     = $AC                   ; the page at the start, 40 cells: banks/shared/start-disk.asm says what these are
SDFLD   = $D4
STQR    = $D5
STQP    = $D6
STN     = $D7
STW     = $D8
STON    = $D9
STP     = PCL                   ; (the 6502 has not begun yet)
STROW   = $FE00+STQ             ; (the line stands only as long as no number has typed anything)
SDNAME  = $FF00                 ; the name of its text
IOP     = $DA                   ; which computer this is: the page of its ports

; ---- page $FE: the UART. Always store to it by naming its cell: docs/hardware.md says why
RBR     = $F8                   ; a character in, or out
DLM     = $F9
FCR     = $FA
LCR     = $FB                   ; the line control register. It is 0 after a reset and at no other time
MCR     = $FC                   ; flow control, and three pins to the card
LSR     = $FD                   ; bit 0: a character has come. Bit 5: one may be sent
MSR     = $FE                   ; bit 7: the card's data line

        INCLUDE 65c02.asm

; ============================================================
;  Ports: who gets a store to one, or a load from one
; ============================================================

; ---- STOIOS: a store of VV to TH and TL, which is in the page of the ports. PC is on the instruction's last byte. STO3 puts it into
;      RAM, and NEXT1 goes on. STAIOS is the same with the byte in AA, and STAXIO that of STA nn,X and STA nn,Y
        LOOSE
STAIOS: LDA AA
        STA VV
STOIOS: LDA IOP
        XOR #KIM
        JZ  STOKIM
        XOR #KIM^PET
        JZ  STOPET
        JMP STOAPP
        LOOSE
STAXIO: LDA AA
        STA VV
        LDA IOP
        XOR #KIM
        JZ  STOKIM
        JMP STO3                ; the Apple 1's keyboard and screen do not look at an address with an index

; ---- PIAR: A = the byte at the address after the code, when its low half could be a port's. Is it in the page of the ports?
        LOOSE
PIAR:   OPERAND
        INM
        LDA M+
        XOR IOP
        JZ  PIAR1
        OPERAND                 ; no: it is RAM
        LDA M+
        LMPA
PIARET: RET PIAR
        LOOSE
PIAR1:  OPERAND
        LDA M+
        STA TL
        LDA IOP
        STA TH
        XOR #KIM
        JZ  PIAKIM
        XOR #KIM^PET
        JZ  PIAPET
        JMP PIAAPP
PIAR9:  LDA TL+                 ; (the page of the ports, but not one of them)
        LMPA
        RET PIAR

; ---- BAD: a code that is no instruction. So are WAI ($CB) and STP ($DB) here, which wait for what never comes
        LOOSE
BAD:    LDA IOP
        XOR #KIM
        JZ  NMI
        XOR #KIM^PET
        JZ  BADPET
        JMP BADAPP
        PLACE $42
        JMP BAD
        PLACE $44
        JMP BAD
        PLACE $54
        JMP BAD
        PLACE $5C
        JMP BAD
        PLACE $82
        JMP BAD
        PLACE $8B
        JMP BAD
        PLACE $9B
        JMP BAD
        PLACE $AB
        JMP BAD
        PLACE $BB
        JMP BAD
        PLACE $C2
        JMP BAD
        PLACE $CB
        JMP BAD
        PLACE $D4
        JMP BAD
        PLACE $DB
        JMP BAD
        PLACE $DC
        JMP BAD
        PLACE $E2
        JMP BAD
        PLACE $EB
        JMP BAD
        PLACE $F4
        JMP BAD
        PLACE $FB
        JMP BAD
        PLACE $FC
        JMP BAD

; ============================================================
;  Time: a tick is over. kim1.asm says what that is
; ============================================================

; ---- The jumps where that is so do their jump here, the long way, and then TICKGO
        LOOSE
JMPT:   LDA TL
        STA PCL
        JMP TICKGO
        LOOSE
RTST:   INC PCL                 ; (RTS: the way back that was pushed is one byte short)
        JNZ TICKGO
        INC PCH
        JMP TICKGO
        LOOSE
BACKT:  LDA VV                  ; (as after BACK1 in 65c02.asm)
        ADD #1
        ADDS PCL
        JC  TICKGO
        DEC PCH
TICKGO: LDA IOP
        XOR #KIM
        JZ  TICKIM
        XOR #KIM^PET
        JZ  TICKPET
        JMP GO                  ; (the Apple 1 has no use for it)
        LOOSE
BITBT:  LDA VV                  ; BBR and BBS: from an instruction of 3 bytes,
        ADD #3
        JMP LONGT
        LOOSE
BRABT:  LDA VV                  ;   and BRA: of 2
        ADD #2
LONGT:  JC  LONGF
        ADDS PCL
        JC  TICKGO
        DEC PCH
        JMP TICKGO
        LOOSE
LONGF:  ADDS PCL
        JNC TICKGO
        INC PCH
        JMP TICKGO

        INCLUDE apple1.asm
        INCLUDE kim1.asm
        INCLUDE pet.asm
        INCLUDE ../../shared/panel.asm
        INCLUDE ../../shared/folders.asm
        INCLUDE calls.asm

; ============================================================
;  The start, and the menu
; ============================================================

; ---- The page at the start: each computer has its own text on the card, and START has put its name into page $FF
        MACRO STNAME
        ENDM
        INCLUDE ../../shared/start-disk.asm
        INCLUDE ../../shared/start-low.asm

; ---- STCARD: start the card, and show the line "how this works", or the page. If the card fails, SDFAIL goes to STCARD1
        LOOSE
STCARD: STC STON,#1
        STC CNTH,#0,#0
        STC SDW,#0
        CALL SDSTART
        CALL STPAGE
        CALL STREST
STCARD2:
        STC STON,#0             ; a program that wants the card starts it again. So one that is put in later is found
        RET STCARD
        LOOSE
STCARD1:
        LDA IOP
        XOR #PET
        JZ  PETBAD              ; (a PET can't do without)
        STC SDFLD,#0            ; no card, or one that does not answer: no line, and the first key is a key like the others
        JMP STCARD2

; ---- SAYFF: print what stands in page $FF, up to a 0
        LOOSE
SAYFF:  STC VV,#0
SAYFF1: LML VV,#$FF
        LDA M+
        JZ  SAYFF2
        CALL EMIT
        INC VV
        JMP SAYFF1
SAYFF2: RET SAYFF

; ---- RESET comes here, by way of BRK
        LOOSE
COLD:   LDA #$83                ; 115,200 baud, 8 bits, no parity
        STA LCR
        STA FCR                 ; FIFOs on, and flow control at 8 characters
        LDA #4                  ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        LDA #3
        STA LCR                 ; (and now it is not 0: see BRK)
        LDA #$22                ; flow control on
        STA MCR
        INCLUDE ../../shared/clean.asm  ; a clean screen
        CALL PNINIT
; The menu, on the terminal. On the panel it is the numbers
        IMAGE $FF00,"\l A 6502, and what was built around it\l\l 1  Apple 1\l 2  KIM-1\l 3  Commodore PET\l 4  CP/M-65\l\l RESET comes back here. \0"
        CALL SAYFF
        STC PNP,#PNSH
        LDA #$06
        CALL PNPUT
        STC PNP,#PNSH+4
        LDA #$5B
        CALL PNPUT
        STC PNP,#PNSH+8
        LDA #$4F
        CALL PNPUT
        STC PNP,#PNSH+12
        LDA #$66
        CALL PNPUT
; ---- Which? A key of the terminal, or of the panel
ASK:    LDA LSR
        AND #1
        JZ  ASK1
        LDA RBR
        SUB #'0'
        JMP ASK2
ASK1:   CALL PNKEY              ; ($FF if none is down, or if there is no panel)
ASK2:   XOR #1
        JZ  ISAPP
        XOR #1^2
        JZ  ISKIM
        XOR #2^3
        JZ  ISPET
        XOR #3^4
        JZ  ISCPM
        JMP ASK
        LOOSE
ISCPM:  LDA #CPM65
        JMP CHOSEN
        LOOSE
ISPET:  LDA #PET
        JMP CHOSEN
        LOOSE
ISAPP:  LDA #APPLE
        JMP CHOSEN
        LOOSE
ISKIM:  LDA #KIM
CHOSEN: STA IOP
CHOSEN0:
        STC VV,#0               ; the panel's key has to be let go first. It bounces: so it has to be up for 256 looks, which is 30 thousandths
CHOSEN1:                        ;   of a second. (Without a panel a look is quick)
        CALL PNKEY
        XOR #$FF
        JNZ CHOSEN0
        INC VV
        JNZ CHOSEN1
        CALL PNINIT             ; its digits go out
        STC SDFLD,#$18,#0       ; the line "how this works" is to be shown
; ---- Start the one that was chosen. (Here again if the very first key is Esc)
AGAIN1:
        INCLUDE ../../shared/clean.asm
        STC KR,#0
        STC T,#0
        LDA IOP
        XOR #KIM
        JZ  KIMUP
        XOR #KIM^PET
        JZ  PETUP
        XOR #PET^CPM65
        JZ  CPMUP
        JMP APPUP
; ---- CPMUP: CP/M-65 begins with boot.asm, in page $FF. And so it does after a code that is no instruction: BADAPP comes to CPMUP1
        LOOSE
CPMUP:  IMAGE SDNAME,"CPM65.TXT\0"
        CALL STCARD
CPMUP1: IMAGE $FF00,software/cpm65/boot.bin
        LML #$FE,#$FF           ; and a BRK starts it once more, too
        STI #0
        STI #$FF
        STC KR,#0
        STC PCL,#0
        STC PCH,#$FF
        JMP READY
; ---- READY: the 6502 is as after a reset, and begins at the address in PCL and PCH
        LOOSE
READY:  STC DF,#0,#4            ; no decimal mode, and interrupts off
        STC CF,#0
        STC VC,#1
        STC CNTH,#0,#0
        STC SP,#$FF
        LDA IOP
        STA SIG1
        XOR #$FF
        STA SIG2
        JMP GO
