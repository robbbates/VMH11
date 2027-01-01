; ============================================================
;  The page at the start, for the 65C02's computers in ROM banks 11 and 12: how start-disk.asm gets to the card. Their card's routines,
;  65c02-calls.asm, give a byte at a time, and if one fails, the 6502 is told. Here there is no 6502 yet
; ============================================================
; ---- STCARD: start the card, and show the line, or the page
        LOOSE
STCARD: STC STON,#1             ; (if the card fails now, SDFAIL goes to STCARD1)
        STC CNTH,#0,#0
        STC SDW,#0
        CALL SDSTART
        CALL STPAGE
STCARD2:
        STC STON,#0             ; a program that wants the card starts it again. So one that is put in later is found
        RET STCARD
        LOOSE
STCARD1:
        STC SDFLD,#0            ; no card, or one that does not answer: no line, and the first key is a key like the others
        JMP STCARD2
; ---- STSECT: sector C2 C3 C4 to the 512 bytes at SDBUF. C4 must stay as it is, and SDGET counts it up at the sector's end
        LOOSE
STSECT: STC TL,#0
STSECT1:
        CALL SDGET
        LML TL,#>SDBUF
        STA M+
        INC TL
        JNZ STSECT1
STSECT2:
        CALL SDGET
        LML TL,#>SDBUF+256
        STA M+
        INC TL
        JNZ STSECT2
        DEC C4
        RET STSECT
