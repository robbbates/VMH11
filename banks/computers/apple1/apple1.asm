; ============================================================
;  An Apple 1 for VMH11: ROM bank 11.
;
;  This ROM is a 65C02 and what made it an Apple 1: a keyboard at $D010 and $D011,
;  a screen at $D012, a monitor at $FF00, and at $C100, where Apple's cassette interface was,
;  the SD card. The 65C02 itself is ../../shared/65c02.asm, which the KIM-1 takes in too, and its head says how to read
;  all this. docs/apple1.md says how to use it, and follows one instruction from its fetch to the next.
; ============================================================

; ---- the 6502's memory
KBD     = $D010         ; the Apple 1's keyboard and screen: $D010 to $D013
SCR     = $D0           ; the page that a store borrows a byte of: see 3 in 65c02.asm. It is KBD's page because the
                        ;   handlers that look for KBD ask about that page anyway
IOMASK  = $EC           ; an address whose low half is $00 to $03 or $10 to $13 could be the keyboard's
BRAPAGE = $00           ; the rest of BRA is beside its own place,
BITPAGE = $0F           ;   and that of BBR and BBS beside theirs
OWN     = $D1           ;   (with OWNPAGE: the page that is lost)
CARD    = $C100         ; the card's code, in 6502 code: card.asm
BOOT    = $C103         ;   and where that starts after a reset
MON     = $FF00         ; the monitor: monitor.asm

; ---- page $FE: 65c02.asm has the cells from $00 to $11. These are the ROM's own
KB      = $12           ; the key that came last, as it was typed
KR      = $13           ; $80: it has not been read yet
CH      = $14           ; a character on its way out
HX      = $15           ; a byte to print in hex
SDS     = $16           ; the card: the byte on its way to or from it
SDB     = $17           ;   the bits that are left of it
SDSEL   = $18           ;   what MCR is with the clock low: $2F holds the card, $27 lets it go
SDP     = $19           ;   which byte of a command is next
SDIDLE  = $1A           ;   what the card says while there is nothing to say
SDTO    = $1B           ;   how long to wait for it: two bytes
SDTO2   = $1C
SDTS    = $1D           ;   and where the second one starts
SDN     = $1E           ;   tries at starting a card
SDT     = $1F           ;   the byte that is read or written
SDW     = $20           ;   0: reading. Not 0: writing
CNTH    = $21           ;   how much of the sector is done: 0 to 511, high byte first
CNTL    = $22
C0      = $23           ;   a command to the card: six bytes. C3 and C4 are the sector's number
C1      = $24
C2      = $25
C3      = $26
C4      = $27
C5      = $28
STQ     = $60           ; the page at the start, 40 cells: banks/shared/start-disk.asm says what these are
SDFLD   = $88
STQR    = $89
STQP    = $8A
STN     = $8B
STW     = $8C
STON    = $8D
STP     = PCL           ; (the 6502 has not begun yet)
SDBUF   = CARD          ; RAM stays as it was through a reset. So only that is used which the ROM writes new at each one
SDNAME  = CARD+$200
SDPRE   = C0-40+256     ;   where SDP starts: so many bytes are fetched before a command
        RETURNS $30,$50 ; the ways back from routines

; ---- page $FE: the UART. Always store to it by naming its cell: docs/hardware.md says why
RBR     = $F8           ; a character in, or out
DLM     = $F9
FCR     = $FA
LCR     = $FB           ; the line control register. It is 0 after a reset and at no other time
MCR     = $FC           ; flow control, and three pins to the card
LSR     = $FD           ; bit 0: a character has come. Bit 5: one may be sent
MSR     = $FE           ; bit 7: the card's data line

; ---- Nothing has to be done now and then in this ROM: see LOOPED in 65c02.asm
        MACRO LOOPED
        ENDM
        MACRO JUMPED
        ENDM

; ---- STA nn,X and STA nn,Y to the page SCR: it is only RAM. The keyboard and the screen do not look at an address with an index
        MACRO STAIN3
        LDA AA
        STOREIN
        NEXT1
        ENDM
        INCLUDE ../../shared/65c02.asm

; ============================================================
;  The keyboard and the screen
; ============================================================

; ---- PIAR: the byte at the address after the code, when its low half could be the keyboard's
        LOOSE
PIAR:   OPERAND
        INM
        LDA M+
        STA TH
        OPERAND
        LDA M+
        STA TL
        LDA TH
        XOR #>KBD
        JNZ PIAR9
        LDA TL
        XOR #$10
        JZ  PIAKEY              ; $D010: the key
        XOR #$01
        JZ  PIARDY              ; $D011: is there one?
        XOR #$03
        JZ  PIASCR              ; $D012: may a character be printed?
        XOR #$01
        JZ  PIARET              ; $D013: 0
PIAR9:  LDA TL+                 ; or it is only RAM
        LMPA
PIARET: RET PIAR
        LOOSE
PIASCR: LDA LSR
        AND #$20
        XOR #$20
        ADD A                   ; $80: the screen is busy
        ADD A
        RET PIAR
        LOOSE
PIARDY: CALL POLL,PIARET
        LOOSE
PIAKEY: STC KR,#0               ; reading the key clears $D011
        LDA KB
        AND #$7F
        XOR #$7F
        JZ  PIADEL              ; Delete and Backspace are both the Apple 1's rubout
        XOR #$77       
        JZ  PIADEL
        LDA KB
        AND #$7F
        SUB #'a'
        JC  PIACAP
        SUB #26
        JNC PIACAP
        LDA KB
        SUB #$20                ; the Apple 1 had no small letters
        STA KB
PIACAP: LDA KB
        OR  #$80
        RET PIAR
        LOOSE
PIADEL: LDA #$DF
        RET PIAR

        INCLUDE ../../shared/folders.asm
        MACRO SDFOLDER
        STI #F_A1
        ENDM
        INCLUDE ../../shared/65c02-calls.asm

; ---- The page at the start, with its text, APPLE1.TXT
        MACRO STNAME
        AT  SDNAME
        TEXT "APPLE1.TXT\0"
        ENDM
        MACRO STREAD
        CALL STSECT
        ENDM
        MACRO STPOLL
        STTYPED POLL2           ; (a number on the page at the start types)
        ENDM
        MACRO STGOT
        STFIRST                 ; (only the very first key after a reset is looked at)
        ENDM
        INCLUDE ../../shared/start-disk.asm
        INCLUDE ../../shared/65c02-start.asm
        PLACE $A3               ; from now on the card's sectors are those of folder A: folders.asm has their numbers. Starting the card
        LDA AA                  ;   goes back to our own
        STA C2
        NEXT1

; ============================================================
;  The other codes that are no instruction stop, and so do WAI ($CB) and STP ($DB), which wait for what never comes here
; ============================================================

; ---- BAD: a code that is no instruction. Print where it is and what it is, and start again
        PLACE $0B
        JMP BAD
        PLACE $1B
        JMP BAD
        PLACE $2B
        JMP BAD
        PLACE $3B
        JMP BAD
        PLACE $44
        JMP BAD
        PLACE $4B
        JMP BAD
        PLACE $54
        JMP BAD
        PLACE $5B
        JMP BAD
        PLACE $5C
        JMP BAD
        PLACE $6B
        JMP BAD
        PLACE $7B
        JMP BAD
        PLACE $82
        JMP BAD
        PLACE $83
        JMP BAD
        PLACE $8B
        JMP BAD
        PLACE $9B
        JMP BAD
        PLACE $AB
        JMP BAD
        PLACE $B3
        JMP BAD
        PLACE $BB
        JMP BAD
        PLACE $C2
        JMP BAD
        PLACE $C3
        JMP BAD
        PLACE $CB
        JMP BAD
        PLACE $D3
        JMP BAD
        PLACE $D4
        JMP BAD
        PLACE $DB
        JMP BAD
        PLACE $DC
        JMP BAD
        PLACE $E2
        JMP BAD
        PLACE $E3
        JMP BAD
        PLACE $EB
        JMP BAD
        PLACE $F3
        JMP BAD
        PLACE $F4
        JMP BAD
        PLACE $FB
        JMP BAD
        PLACE $FC
        JMP BAD
        PLACE $02
        JMP BAD
        PLACE $22
        JMP BAD
        PLACE $42
        JMP BAD
        PLACE $62
        JMP BAD
        LOOSE
BAD:    LDA #13
        CALL EMIT
        LDA #10
        CALL EMIT
        LDA PCH
        CALL HEX
        JMP BAD1
        LOOSE
BAD1:   LDA PCL
        CALL HEX
        LDA #' '
        CALL EMIT
        LDA PCL+
        LMPA
        CALL HEX
        JMP WARM

; ============================================================
;  Starting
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
        STA LCR                 ; (and now it is not 0: see BRK)
        LDA #$22                ; flow control on
        STA MCR
        STC SDFLD,#$18,#0       ; the line "how this works" is to be shown
AGAIN1:
        INCLUDE ../../shared/clean.asm  ; a clean screen
        CALL STCARD
; The RAM stays as it was, but for the two pieces of 6502 code that this ROM puts there: the card's, at
; $C100, and the monitor, in page $FF
WARM:   IMAGE CARD,software/card.bin
        IMAGE MON,software/monitor.bin
        STC KR,#0
        STC DF,#0,#4            ; no decimal mode, and interrupts off
        STC CF,#0
        STC VC,#1
        STC CNTH,#0,#0
        STC PCL,#<BOOT
        STC PCH,#>BOOT          ; the card's code looks for a WOZMON.A1, and then goes to the monitor
        JMP GO
