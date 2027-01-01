; ============================================================
;  The second free run, in which every data line moves. ROM bank 30 of power-up.bin: all on but +1.
;
;  $08 to $0F are LDA #n, AND #n, and so on to SBB #n: each fetches the byte after it, for the ALU. With no ALU
;  chips nobody takes that byte, so it may be anything. Here it is $AA, and then $55. So a byte comes from the ROM in
;  every step, and in four steps each of D0 to D7 goes up and down once: 1.8432 MHz, a quarter of the
;  clock. PC counts in every step, and is twice as fast as in ROM bank 31. MAR stands still.
;
;      $08  0 0 0 0 1 0 0 0
;      $AA  1 0 1 0 1 0 1 0
;      $08  0 0 0 0 1 0 0 0      D3 is low once in four, and D4 to D7 are high once in four
;      $55  0 1 0 1 0 1 0 1
;
;  In half of the ROM bank, where PC5 is high, it is $99 and $66 instead, or two lines that are alike in $AA and $55, D4 and D6
;  for one, could be joined and nobody would see it.
;
;  A data line that is stuck or cut stands still, and two that are joined are too slow, or stand still.
;
;  And which of the eight instructions it is goes by the ROM's address: PC2 is its F2, PC3 its F1 and PC4 its F0. SEQ
;  puts those three on its pins 22, 15 and 14. So F2, F1 and F0 are as fast as PC2, PC3 and PC4, but only if the ROM sees these
;  lines on its own legs. In ROM bank 31 nobody could tell: every address gives the same byte.
; ============================================================
        FILL $08,$AA,$08,$55,$0C,$AA,$0C,$55,$0A,$AA,$0A,$55,$0E,$AA,$0E,$55,$09,$AA,$09,$55,$0D,$AA,$0D,$55,$0B,$AA,$0B,$55,$0F,$AA,$0F,$55,$08,$99,$08,$66,$0C,$99,$0C,$66,$0A,$99,$0A,$66,$0E,$99,$0E,$66,$09,$99,$09,$66,$0D,$99,$0D,$66,$0B,$99,$0B,$66,$0F,$99,$0F,$66
