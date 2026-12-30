; HELLO.ASM: a first program for CP/M's own assembler.
;
;       ASM HELLO       assembles it: HELLO.HEX, and the listing, HELLO.PRN
;       LOAD HELLO      makes HELLO.COM of the hex file
;       HELLO           runs it

BDOS    EQU     5               ; every call to CP/M goes to address 5
PRINT   EQU     9               ; call 9 prints the text at DE, up to its $

        ORG     100H            ; where CP/M puts a program
        MVI     C,PRINT
        LXI     D,TEXT
        CALL    BDOS
        RET                     ; back to CP/M

TEXT:   DB      'Hello from VMH11',13,10,'$'
        END
