; ============================================================
;  CP/M-65 in ROM bank 11: the first hundred bytes. The ROM puts this into page $FF, and the 6502 begins here. It reads CP/M from the card
;  to $0200, and goes there. bios.asm is what comes then.
;
;  The ROM does the card's own signals, a byte at a time, for these codes. No 6502 has them as instructions. They leave the carry on if the card
;  did not do it:
CARD    EQU     $33             ;     start the card
READ    EQU     $43             ;     get ready to read from sector A (high), X (low)
GET     EQU     $53             ;     A = the next byte. A sector runs on into the next one
FOLDER  EQU     $A3             ;     from now on these are the sectors whose highest byte is A
PUT     EQU     $03             ;     and this one prints A
;
;  To assemble it: python3 tools/cpm65.py rom
; ============================================================

PART    EQU     $07             ; the drive begins at the card's sector $07C000: docs/sd-card.md
FIRST   EQU     $C0
TO      EQU     $0200           ; where CP/M goes. Its first byte is a JMP, and the fourth is the number of the page behind its last one
P       EQU     0               ; (two cells of zero page)

        ORG     $FF00
BOOT:   CLD
        LDX     #$FF
        TXS
        DB      CARD
        BCS     NONE
        LDA     #PART
        DB      FOLDER
        LDA     #FIRST
        LDX     #0
        DB      READ
        STX     P
        LDA     #>TO
        STA     P+1
        LDY     #0
        DB      GET
        BCS     NONE
        CMP     #$4C            ; a card without CP/M-65 has a 0 here. Then the memory stays as it is
        BNE     NONE
BOOT1:  STA     (P),Y
        INY
        BNE     BOOT2
        INC     P+1
        LDA     P+1
        CMP     TO+3
        BEQ     THERE
BOOT2:  DB      GET
        BCC     BOOT1
NONE:   LDX     #0
NONE1:  LDA     SAYS,X
NONE2:  BEQ     NONE2           ; RESET brings the menu back
        DB      PUT
        INX
        BNE     NONE1
THERE:  JMP     TO
SAYS:   DB      'No CP/M-65 on the card',0
