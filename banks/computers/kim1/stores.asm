; ---- STOIOS: a store to page $17, where the KIM-1 has its ports, its timers and 236 bytes of RAM. VV is the byte, and
;      TL the low half of where it goes. ../../shared/65c02.asm takes this file in, beside its other stores.
;      Whatever is stored is also kept in the RAM byte with that address. So a port reads back as it was set,
;      and INC $1742, which some programs use to go from digit to digit, needs nothing of its own
        LOOSE
STOIOS: LDA TL
        AND #$B4
        XOR #$04
        JZ  TIMSET              ; $1704 to $1707, $170C to $170F, and the same from $1744: start a timer
        LDA TL
        SUB #$40
        AND #$FC
        JNZ STO3S               ; the vectors, or RAM, or the port that nothing is on
        CALL EVENT              ; $1740 to $1743. What has been lit until now, and for how long?
        JMP STO3S
