; ============================================================
;  The third run: it jumps to and fro, and makes every line of seven chips move. ROM bank 29 of power-up.bin: all
;  the toggles on but +2.
;
;  For a board with PCL, PCH, SEQ, CTL, the ROM, MARL and MARH in it, after ROM banks 31 and 30 have
;  shown that PC counts and that the data lines are whole. Those two never jump and never load MAR, so they can't
;  show a fault there. This does both, over and over. It needs no ALU, no RAM and no UART: nothing is read but the
;  ROM, and the only jump is CALL, which never asks the ALU chips. (Its way back is stored in RAM that isn't there.)
;
;  The two halves of the loop stand at $1555 and $2AAA, and point MAR at $5AA5 and $A55A. In each
;  pair every bit is 0 once and 1 once. So each data leg of PC's two chips, and each address leg of the ROM, has to
;  bring a 0 and a 1.
;
;  WHEN A JUMP GOES WRONG. If one bit of a jump is stuck, one of the two halves is missed: the program comes to $1555 or
;  $2AAA with that bit the other way. The same if it is the ROM's address leg: PC is right then, and the ROM gives the byte
;  from the other place. So at each of those places there is a jump to a TRAP: a loop of one instruction, on a page
;  that says which line it is. PC8 to PC13 stand still, and are the number of that page. The traps have to work
;  with that line broken, so each is there twice, with the bit 0 and with the bit 1.
;
;       Line        PC3 PC4 PC5 PC6 PC7   PC8     PC9     PC10    PC11    PC12    PC13
;       Page        $03 $04 $05 $06 $07   $10/11  $20/22  $30/34  $14/1C  $26/36  $0B/2B
;       Page $00    the page of a jump never goes in: S1 at PCH. Page $0A: PC_LD at PCH
;
;  If the low byte of a jump never goes in, which is PC_LD at PCL, nothing can stand still. Then a round is 500 steps: 14.7 kHz.
;  Lines 0 to 2 have no room for a trap: $1554 is one byte from $1555. There the program goes on, but a round takes some steps more or
;  less, and docs/power-up.md has the frequencies.
;
;  All else is $02, OR A, which does nothing here. A program that got lost counts on through it until it comes to $0000, and starts
;  again.
; ============================================================
NO      = $C8
R_NO    = NO

        MACRO GO        ; a jump that nobody is asked about
        CALL NO/\1
        ENDM

; ---- Start. The same at every address with one bit on, for a ROM with that address leg stuck at 1.
        GO  ONE
        ORG $0008
        GO  ONE
        ORG $0010
        GO  ONE
        ORG $0020
        GO  ONE
        ORG $0040
        GO  ONE
        ORG $0055
        GO  ONE         ; (page $00: this is $1555 with no page, so it goes round here)
        ORG $0080
        GO  ONE
        ORG $0100
        GO  ONE
        ORG $0200
        GO  ONE

; ---- The traps for PC3 to PC7, on the pages with those numbers.
        ORG $0360
T3:     GO  T3
        ORG $0368
        GO  T3
        ORG $0400
        GO  ONE         ; (start)
        ORG $0460
T4:     GO  T4
        ORG $0470
        GO  T4
        ORG $0555
        GO  T12         ; ($1555 with PC12 at 0)
        ORG $0580
T5:     GO  T5
        ORG $05A0
        GO  T5
        ORG $0620
        GO  T6
        ORG $0660
T6:     GO  T6
        ORG $0760
T7:     GO  T7
        ORG $07E0
        GO  T7
        ORG $0800
        GO  ONE         ; (start)
        ORG $0AAA
        GO  T13         ; ($2AAA with PC13 at 0)
        ORG $0B60
T13:    GO  T13
        ORG $1000
        GO  ONE         ; (start)
        ORG $1060
T8:     GO  T8
        ORG $1155
        GO  T10         ; ($1555 with PC10 at 0)
        ORG $1160
        GO  T8
        ORG $1455
        GO  T8          ; ($1555 with PC8 at 0)
        ORG $1460
T11:    GO  T11

; ---- One half of the loop, and the places around it that are one bit away: PC6, PC4, PC2 and PC0 at 0, and PC3, PC5, PC7 at 1.
        ORG $1508
        GO  LOW         ; ($1506 is where the first jump comes to if the low byte did not go in)
        ORG $1515
        GO  T6
        ORG $1545
        GO  T4
        ORG $1555
ONE:    LML #$A5,#$5A   ; MAR = $5AA5
        GO  TWO         ; (its last byte is at $155D, which is PC3 at 1. As an instruction it is INC, which does no
        GO  T3          ;   harm, and then comes this)
        ORG $1575
        GO  T5
        ORG $15D5
        GO  T7
        ORG $1755
        GO  T9          ; ($1555 with PC9 at 1)
        ORG $1C60
        GO  T11
        ORG $1D55
        GO  T11         ; ($1555 with PC11 at 1)

        ORG $2000
        GO  ONE         ; (start)
        ORG $2060
T9:     GO  T9
        ORG $2260
        GO  T9
        ORG $22AA
        GO  T11         ; ($2AAA with PC11 at 0)
        ORG $2660
T12:    GO  T12
        ORG $28AA
        GO  T9          ; ($2AAA with PC9 at 0)

; ---- The other half. PC7, PC5, PC3 and PC1 at 0, and PC2, PC4 and PC6 at 1.
        ORG $2A2A
        GO  T7
        ORG $2A8A
        GO  T5
        ORG $2AA2
        GO  T3
        ORG $2AAA
TWO:    LML #$5A,#$A5   ; MAR = $A55A
        INM             ; MAR counts
        SBB #0          ; A_LD, and F0, F1 and F2 are all 1
        STA $5A         ; /A_OE, and a cell: MAR = $FE5A
        GO  ONE
        ORG $2ABA
        GO  T4
        ORG $2AEA
        GO  T6
        ORG $2B60
        GO  T13
        ORG $2BAA
        GO  T8          ; ($2AAA with PC8 at 1)
        ORG $2EAA
        GO  T10         ; ($2AAA with PC10 at 1)
        ORG $3060
T10:    GO  T10
        ORG $3460
        GO  T10
        ORG $3555
        GO  T13         ; ($1555 with PC13 at 1)
        ORG $3660
        GO  T12
        ORG $3AAA
        GO  T12         ; ($2AAA with PC12 at 1)
        ORG $3F00
LOW:    FILL $02        ; (from here on to the end, and round to $0000)
