; ---- STOIOS: a store to page $D0, the Apple 1's keyboard and screen. VV is the byte, and TL the low half of where it goes.
;      ../../shared/65c02.asm takes this file in, beside its other stores
        LOOSE
STOIOS: LDA TL
        XOR #$12
        JZ  SCREEN              ; $D012: print it
        AND #$FC
        JNZ STO3S
        JMP NEXT3               ; $D010, $D011 or $D013: nothing
        LOOSE
SCREEN: LDA VV
        AND #$7F
        CALL EMIT
        XOR #13                 ; (EMIT leaves the character in A)
        JNZ NEXT3
        LDA #10                 ; a CR goes out as CR LF
        CALL EMIT
NEXT3:  NEXT 3
