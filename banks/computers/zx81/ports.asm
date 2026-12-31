; ---- IN and OUT, as the ZX81 has them, and EI, DI and HALT. z80.asm takes this file in.
;
;      The ZX81 has no address for its ports: each looks at one line of the address only.
;         IN, with bit 0 of the address 0     the keyboard. The high half says which half rows. See PORTIN
;         OUT ($FE), bit 0 is 0               from now on every line of the television interrupts the program (an "NMI").
;                                             That is how SLOW shares the Z80: the picture takes 200 lines of every 310,
;                                             and the program has what is left, 55 lines above the picture and 55 below it.
;                                             The ROM does this OUT just before it lets the program go on: so here the program's
;                                             next share begins
;         OUT ($FD), bit 1 is 0               no more of that: the ROM is about to do the picture, or this is FAST
        PLACE $DB               ; IN A,(n): A is the high half of the address
        LDA M+
        STA TL
        LDA AA
        STA PORTH
        LDA TL
        CALL PORTIN
        STA AA
        NEXT 2
        PLACE $D3               ; OUT (n),A
        LDA M+
        STA TL
        AND #1
        JZ  NMIS
        LDA TL
        AND #2
        JNZ OUTP1
        STC NMION,#0
OUTP1:   NEXT 2
; The program's share, counted up to 0: see JUMPED in zx81.asm. A' counts the lines too, and when the ROM starts it looks whether
; A' has moved: that is how it finds out that it is in a ZX81 and not in a ZX80, which has no SLOW. So A' moves by one
        LOOSE
NMIS:   STC NMION,#1
        STC TLO,#<SHARE,#>SHARE
        LDA AWHICH
        JNZ NMIS1
        INC AONE
        JMP NX2
        LOOSE
NMIS1:  INC ATWO
        JMP NX2

        PLACE $F3               ; DI
        NEXT1
; EI with a JP (HL) after it is the picture. On a ZX81 the Z80 then runs through the screen's own bytes, as if they were a program,
; and the hardware makes dots of them as they go by. Here SHOW does all of it in one go
        PLACE $FB               ; EI
        LDA M+                  ; (MAR is on the byte after the code)
        XOR #$E9
        JZ  SHOW
        NEXT1
; HALT waits for the end of a line, which is one 15,000th of a second. Here that is always over
        PLACE $76               ; HALT
        NEXT1
