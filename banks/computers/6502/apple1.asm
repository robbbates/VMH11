; ============================================================
;  What made a 6502 an Apple 1: a keyboard at $D010 and $D011, a screen at $D012, a monitor at $FF00, and at $C100, where Apple's
;  cassette interface was, the SD card. docs/apple1.md says how to use it. 6502.asm takes this file in.
; ============================================================
KBD     = $D010                 ; the keyboard and the screen: $D010 to $D013
CARD    = $C100                 ; the card's code, in 6502 code: software/apple1/card.asm
BOOT    = $C103                 ;   and where that starts after a reset
MON     = $FF00                 ; the monitor: software/apple1/monitor.asm

; ---- PIAAPP: a load from page $D0. TL is the low half
        LOOSE
PIAAPP: LDA TL
        XOR #$10
        JZ  PIAKEY              ; $D010: the key
        XOR #$10^$11
        JZ  PIARDY              ; $D011: is there one?
        JMP PIAR9               ; $D012 and $D013 are always 0: APPUP puts that there. So the screen is never busy. A store to it waits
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

; ---- STOAPP: a store to page $D0. VV is the byte
        LOOSE
STOAPP: LDA TL
        XOR #$12
        JZ  TYPEIT              ; $D012: print it
        AND #$FC
        JNZ STO3
        JMP NEXT3               ; $D010, $D011 or $D013: nothing
        LOOSE
TYPEIT: LDA VV
        AND #$7F
        CALL EMIT
        XOR #13                 ; (EMIT leaves the character in A)
        JNZ NEXT3
        LDA #10                 ; a CR goes out as CR LF
        CALL EMIT
NEXT3:  NEXT1

; ---- BADAPP: a code that is no instruction. Print where it is and what it is, and start again
        LOOSE
BADAPP: LDA #13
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
        LDA IOP
        XOR #CPM65
        JZ  CPMUP1              ; (CP/M-65 does the same, and then comes from the card once more)
        JMP APPUP1

; ---- APPUP: the start. The RAM stays as it was, but for the two pieces of 6502 code that this ROM puts there: the card's, at $C100, and
;      the monitor, in page $FF. And after a code that is no instruction it starts at APPUP1
        LOOSE
APPUP:  IMAGE SDNAME,"APPLE1.TXT\0"
        CALL STCARD
APPUP1: IMAGE CARD,software/apple1/card.bin
        IMAGE MON,software/apple1/monitor.bin
        LML #<KBD+2,#>KBD       ; the screen is not busy, and never will be
        STI #0
        STI #0
        STC KR,#0
        STC PCL,#<BOOT
        STC PCH,#>BOOT          ; the card's code looks for a WOZMON.A1, and then goes to the monitor
        JMP READY
