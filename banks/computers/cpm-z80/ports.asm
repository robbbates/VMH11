; ---- IN and OUT: there are no ports. IN reads $FF
        PLACE $DB               ; IN A,(n)
        LDA #$FF
        STA AA
        NEXT 2
        PLACE $D3               ; OUT (n),A
        NEXT 2

; ---- EI and DI: there are no interrupts. HALT waits for one, so only reset ends it
        PLACE $F3               ; DI
        NEXT1
        PLACE $FB               ; EI
        NEXT1
        PLACE $76               ; HALT
HALT:   JMP HALT
