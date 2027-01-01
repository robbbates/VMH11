; An addition of ours to Mike Riley's Elf/OS 4.1.1 kernel, in the language of his assembler. tools/build_elfos.py puts it in.
;
; His read and his write go round once for each byte, and at each byte they ask whether the file ends here, and add one to a 32-bit place in the file: about 100
; instructions. Most bytes stand in the middle of a page of 256, where none of that can happen. So these two move such a run of bytes at once, and leave the
; last byte of the run to his code, which then finds everything as if it had moved all of them itself.
;
;   R9  the place in the sector's memory     RF  the caller's memory     RB  bytes done     RC  bytes to go (not 0)
;   RD  the file's descriptor: bytes 0 to 3 are the place in the file, high byte first, 6 and 7 the end (low 12 bits), 8 the flags (4: this is the last cluster)
;
; It must be short: the kernel and its two buffers have to end below $2000, where the programs begin.
; (His words, which are in main.asm, allow changes: see README.md here.)

#include   macros.inc

scall:     equ     4
sret:      equ     5

           proc    runs
           extrn   checkeof
           public  readrun
           public  writerun
readrun:   ldi     0
           lskp
writerun:  ldi     1
           stxd                        ; (which of the two, for later)
           push    r7
           push    r8
           sep     scall               ; is the place in the file the end of it? (Reading never comes here then)
           dw      checkeof
           ldi     0
           shlc
           phi     r7                  ; R7.1 = 1: yes
           inc     rd
           inc     rd
           lda     rd                  ; R8 = the two low bytes of the place in the file
           phi     r8
           lda     rd
           plo     r8
           xri     255                 ; R7.0 = the run: up to the last byte but one of the page,
           plo     r7
           ghi     rc
           lbnz    sized
           glo     rc                  ; and all but one of the bytes to go
           smi     1
           str     r2
           glo     r7
           sm
           lbnf    sized
           ldn     r2
           plo     r7
sized:     inc     rd                  ; the last cluster?
           inc     rd
           inc     rd
           inc     rd
           ldn     rd
           dec     rd
           ani     4
           lbz     go                  ; no: the end is far
           ghi     r7
           lbz     inside
           glo     r7                  ; yes, and we are at the end: the file grows by the run
           str     r2
           ldn     rd
           add
           str     rd
           lbr     go
inside:    ldn     rd                  ; not at the end: then the run stops one byte before the end. (Only the low byte is looked at: so a run may be shorter than it
           smi     1                   ; could be, and is never too long)
           str     r2
           glo     r8
           sd
           lsdf
           ldi     0                   ; (LSDF skips this)
           str     r2
           glo     r7
           sm
           lbnf    go
           ldn     r2
           plo     r7
go:        dec     rd                  ; the run is known: count it. First the place in the file (no carry: it stays in the page)
           dec     rd
           dec     rd
           dec     rd
           glo     r7
           str     r2
           ldn     rd
           add
           str     rd
           dec     rd
           dec     rd
           dec     rd
           glo     rb
           add
           plo     rb
           ghi     rb
           adci    0
           phi     rb
           glo     rc
           sm
           plo     rc
           ghi     rc
           smbi    0
           phi     rc
           pop     r8
           glo     r7
           plo     re                  ; RE.0 = the run. (RE.1 is the BIOS's: no borrow may reach it)
           pop     r7
           irx
           glo     re
           lbz     none
           ldn     r2                  ; which of the two?
           lbnz    writelp
readlp:    lda     r9
           str     rf
           inc     rf
           dec     re
           glo     re
           lbnz    readlp
           sep     sret
writelp:   lda     rf
           str     r9
           inc     r9
           dec     re
           glo     re
           lbnz    writelp
none:      sep     sret
           endp
