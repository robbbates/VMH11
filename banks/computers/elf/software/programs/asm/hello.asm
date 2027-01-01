           org     2000h           ; asm hello   makes a program of this, and   hello   runs it
           br      start
           db      0
start:     ldi     high text
           phi     rf
           ldi     low text
           plo     rf
           sep     r4
           dw      0333h           ; Elf/OS: show the text at RF
           ldi     0
           sep     r5              ; and back to Elf/OS
text:      db      'Hello from the 1802!',10,13,0
           end     2000h
