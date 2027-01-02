; The page in front of B8Script on the Apple 1: how it is started, and its console.
; tools/build_apple1.py puts it at $E000, and B8Script itself, from its own source, behind it. In B8SCRIPT.A1 they are one file.
;
;   E000R   runs the program that is at $0500, where the card's code puts a .B8S file. If none is there, it is as E003R
;   E003R   prints > and takes a program that is typed or pasted. Backspace rubs out, and Ctrl-Z ends it and runs it
;
; B8Script wants small letters and Ctrl-C, so its keys come by the ROM's own calls and not by $D010, which makes capitals of them.

PROG    EQU     0500h
HEAPLIM EQU     0C0h            ; (tools/build_apple1.py gives both its own values)
START   EQU     0E080h
P       EQU     00h             ; 00-01 where the next character goes: B8Script's reading position later
LAST    EQU     03h             ; the key before this one

        ORG     0E000h
        JMP     RUNIT           ; $E000
        JMP     TYPEIN          ; $E003

KEY:    DB      23h             ; a waiting key in A, or 0. The Z flag has to go with it
        ORA     #0
        RTS
CONOUT: DB      03h             ; print A as it is
        RTS
EXIT:   JMP     0FF1Fh          ; to the monitor

RUNIT:  LDA     PROG
        BNE     GO
TYPEIN: LDA     #'>'
        DB      03h
        LDY     #0
        STY     P
        STY     LAST
        LDA     #PROG/256
        STA     P+1
KEYIN:  DB      13h             ; wait for a key, as it is typed
        LDX     LAST
        STA     LAST
        CMP     #1Ah            ; Ctrl-Z
        BEQ     ENDED
        CMP     #8
        BEQ     RUBOUT
        CMP     #7Fh
        BEQ     RUBOUT
        CMP     #10             ; a line may end with CR, with LF or with both. It is stored, and shown, as CR LF
        BNE     KEYIN1
        CPX     #13
        BEQ     KEYIN
        LDA     #13
KEYIN1: JSR     PUT
        CMP     #13
        BNE     KEYIN
        LDA     #10
        JSR     PUT
        JMP     KEYIN
RUBOUT: LDA     P               ; not past the start,
        BNE     RUB1
        LDX     P+1
        CPX     #PROG/256
        BEQ     KEYIN
        DEC     P+1
RUB1:   DEC     P
        LDA     (P),Y
        CMP     #10             ; nor past a line's end
        BEQ     RUB2
        LDA     #8
        DB      03h
        LDA     #' '
        DB      03h
        LDA     #8
        DB      03h
        JMP     KEYIN
RUB2:   JSR     PUT1
        JMP     KEYIN
PUT:    LDX     P+1             ; store A and print it. Where the memory ends, it does neither
        CPX     #HEAPLIM-1
        BEQ     PUT3
        DB      03h
PUT1:   STA     (P),Y
        INC     P
        BNE     PUT3
        INC     P+1
PUT3:   RTS
ENDED:  TYA
        STA     (P),Y
GO:     CLD
        JMP     START
