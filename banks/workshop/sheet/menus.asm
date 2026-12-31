; ============================================================
;  The menus: banks/shared/menu.asm has all of it but what is in them, and how this ROM draws. The words are in menu-words.asm, and come from the card.
;
;  To draw is short instructions here (view.asm), and the menu is machine code. So the macros below go over into those and come back: IP = the short program, JMP NEXT, and
;  at its end CODEAT jumps back here. SCR has a copy of the screen. A menu's rows are taken from that, the menu is written over them, and OUT sends what is different.
;  To take it away is to draw the sheet again: OUT finds what the menu has covered, and sends that
; ============================================================
MENUS   = 4             ; how many there are
BOX     = 28            ; how wide one is
UPK     = $C1           ; the keys, as WAITK gives them
DOWNK   = $C2
RIGHTK  = $C3
LEFTK   = $C4
DELK    = $B3
        MACRO MENUDRAW
        STC IPL,#<PMDRAW,#>PMDRAW
        JMP NEXT
MENUD:
        ENDM
        MACRO MENUROW
        CALL SCRROW
        ENDM
        MACRO MENUDARK
        STA DEST
        LDA MC
        STA COL
        CALL DARK
        ENDM
        MACRO MENUSEND
        CALL MSEND
        ENDM
        MACRO MENUASK
        STC IPL,#<PMASK,#>PMASK
        JMP NEXT
MENUA:  LDA CH
        ENDM
        MACRO MENUKEY           ; $B1 to $C8 are ESC [ and more: End, PgUp and the like
        LDA MKEY
        SUB #$B1
        JC  MENUK1
        SUB #$C9-$B1
        JC  MENUKY
MENUK1:
        ENDM
        INCLUDE ../../shared/menu.asm
; ---- What was chosen. A code with bit 7 on is the letter of a command that has no key: it is done as if it had been typed behind /. The others are keys
MENUGO: LDA MKEY
        JNN MENUKY
        SUB #$80
        STA MKEY
        STC IPL,#<PMDO,#>PMDO
        JMP NEXT
MENUKY: STC IPL,#<PMKEY,#>PMKEY
        JMP NEXT
; ---- ROWBUF = row ROW as it is on the screen
        LOOSE
SCRROW: STC COL,#0
        CALL ROWAT
SCRRO1: GET QL
        LML COL,#ROWBUF
        STA M+
        INC QL
        JNZ SCRRO2
        INC QH
SCRRO2: INC COL
        XOR #WIDE
        JNZ SCRRO1
        RET SCRROW
; ---- row ROW of the screen becomes ROWBUF
        LOOSE
MSEND:  STC IPL,#<PMSEND,#>PMSEND
        JMP NEXT
MSENDX: RET MSEND
