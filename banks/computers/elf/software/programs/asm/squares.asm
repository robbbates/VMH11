           org     2000h           ; the squares of 1 to 10. asm squares   makes the program
           br      start
           db      0
start:     ldi     1               ; RA is the number. RD is going to be its square:
           plo     ra              ;   the number, added up as many times as itself
next:      ldi     0
           phi     rd
           plo     rd
           glo     ra              ; RE.0 is used by SEP R4, so count in RC
           plo     rc
more:      glo     ra              ; RD = RD + RA
           str     r2
           glo     rd
           add
           plo     rd
           ghi     rd
           adci    0
           phi     rd
           dec     rc
           glo     rc
           bnz     more
           ldi     high buffer
           phi     rf
           ldi     low buffer
           plo     rf
           sep     r4
           dw      0ff60h          ; the BIOS: RD in decimal, to RF
           ldi     13              ; a new line, and the 0 that ends it
           str     rf
           inc     rf
           ldi     10
           str     rf
           inc     rf
           ldi     0
           str     rf
           ldi     high buffer
           phi     rf
           ldi     low buffer
           plo     rf
           sep     r4
           dw      0333h           ; Elf/OS: show the text at RF
           inc     ra
           glo     ra
           smi     11
           bnz     next
           ldi     0
           sep     r5              ; back to Elf/OS
buffer:    db      0,0,0,0,0,0,0,0
           end     2000h
