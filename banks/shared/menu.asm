; ============================================================
;  MENU: the menus that all our programs share. Esc opens them over whatever is on the screen. The arrows move, and Enter does what the light line says. A
;  letter does it at once: the first one says which menu, and the next which line. Esc closes them. They open where they were last.
;
;  ONE WALK DOES IT ALL. The words lie in RAM, one behind the other. After every key this goes through them from the start, and lays out the menu as it goes. On the way it
;  comes by each menu's letter and each line's letter: if that is the one that was typed, it has found it. It comes by the light line: if the key was Enter,
;  that is the line to do. It comes to the end: if the light line would be further down, that was one Down too many. So nothing has to be looked up
;  apart from drawing, and that is what makes this short. The program sends only what is different on the screen, so to lay it all out again costs no time on the line.
;
;  THE WORDS, from MENUTAB on:
;       the names of the menus, with a 1 behind each and a 0 behind the last
;       the lines of the first menu, and a 0. The lines of the second, and a 0. And so on
;       a line is its letter, its words, and what it does: the code of a Ctrl key, and then that key is shown beside it, or a number from $A0 up that has none
;  MENUNAME, MENULAST and MENULINE store them.
;
;  WHAT THE PROGRAM GIVES. It jumps to MENU. When something is to be done this jumps to MENUGO with that in MKEY: a line's code, or a key that is no letter,
;  which does what it always does. 27: only close. The menu is on the screen still: the program sets DRAWN to 0, and its drawing puts right whatever it finds wrong
;       cells           MNU, and behind it MLIN, MKEY and MIN. MC, MEND, MLET. CH, COL, ROW, I, CROW, CCOL and DRAWN are the program's own, and PL (and PH) is a pointer
;       MNU and MLIN    have to be 0 when the power comes on
;       ROWBUF          a page: a row of the screen, as it should be
;       MENUS, BOX      how many menus there are, and how wide one is
;       UPK, DOWNK, LEFTK, RIGHTK, DELK      these keys, as MENUASK gives them
;       CALL BLANK      ROWBUF is all blank
;       CALL UPPER      A is a capital letter
;       MENUDRAW        macro: puts on the screen what belongs there without a menu, until a key comes
;       MENUROW         macro: ROWBUF = row ROW as it is on the screen, but nothing in it is dark that the program does not want so
;       MENUDARK        macro: ROWBUF is dark from column MC up to column A
;       MENUSEND        macro: row ROW of the screen becomes ROWBUF
;       MENUASK         macro: the bottom line says what the keys do, the cursor goes to CROW and CCOL, and A = the next key
;       MENUKEY         macro: jump to MENUGO if the key in MKEY is no letter though it is above 31. Empty if there are none
; ============================================================
        MACRO MENUNAME          ; a menu's name
        TEXT \1
        STI #1
        ENDM
        MACRO MENULAST          ; the last one's
        TEXT \1
        STI #0
        ENDM
        MACRO MENULINE          ; a line: "its letter and its words",what it does
        TEXT \1
        STI #\2
        ENDM

        LOOSE
MENU:   STC MKEY,#0,#0          ; (and MIN: the first letter means a menu)
; ---- What is below goes first, but only if it is not on the screen as it should be: when just the light line moves, just that is sent
MENU1:  LDA DRAWN
        JNZ MENU2
        MENUDRAW
; ---- the top row: all their names, and this one's is dark
MENU2:  CALL BLANK
        STC ROW,#0
        STC I,#0
        STC COL,#1
        STC PL,#<MENUTAB-1,#>MENUTAB-1  ; (NXA goes on by one before it takes a byte)
MENU3:  LDA COL
        STA MLET                ; (where the name begins)
        CALL MWORD
        LML MLET,#ROWBUF
        LDA M+
        XOR MKEY
        OR  MIN
        JZ  MENUM               ; this is the letter that was typed
        LDA I
        XOR MNU
        JNZ MENU4
        LDA MLET                ; this is the menu that is open: its lines begin here too
        SUB #1
        STA MC
        LDA COL
        ADD #1
        STA MEND
MENU4:  INC I
        LDA #3
        ADDS COL
        LDA CH
        JNZ MENU3
        LDA MEND
        MENUDARK
        MENUSEND
        LDA MNU                 ; past the lines of the menus before it: as many zeros
        STA I
        JZ  MENU6
MENU5:  NXA PL
        JNZ MENU5
        DEC I
        JNZ MENU5
; ---- and its lines, below its name. (I is 0)
MENU6:  NXA PL
        JZ  MENU9
        STA MLET
        INC ROW
        MENUROW
        LDA MC
        STA COL
        LML COL,#ROWBUF
        LDA #256-BOX
MENU7:  STI #' '
        ADD #1
        JNZ MENU7
        INC COL                 ; the letter,
        LDA MLET
        LML COL,#ROWBUF
        STA M+
        LDA #3
        ADDS COL
        CALL MWORD              ; the words,
        LDA CH
        JN  MENU8
        LDA MC                  ; and the key
        ADD #BOX-2
        STA COL
        LDA CH
        ADD #64
        LML COL,#ROWBUF
        STA M+
        DEC COL
        LML COL,#ROWBUF
        STI #'^'
MENU8:  LDA MLET                ; is this the letter that was typed?
        XOR MKEY
        JZ  MENUDO
        LDA I
        XOR MLIN
        JNZ MENU8A
        LDA MKEY                ; this is the light line. Was it Enter?
        XOR #13
        JZ  MENUDO
        LDA ROW                 ; the cursor is there
        STA CROW
        LDA MC
        ADD #1
        STA CCOL
        JMP MENU8B
MENU8A: LDA MC
        ADD #BOX
        MENUDARK
MENU8B: MENUSEND
        INC I
        JMP MENU6
MENU9:  LDA I                   ; I = how many lines it has. Is the light line below the last one?
        SUB #1
        SUB MLIN
        JNC MENUK
        ADDS MLIN               ; (that is I - 1)
        JMP MENU1

; ---- a key. (XOR #a and then XOR #b is XOR #a^b: so A is 0 if the key was b)
MENUK:  MENUASK
        STA MKEY
        XOR #27
        JZ  MENUGO
        XOR #27^UPK
        JZ  MENUUP
        XOR #UPK^DOWNK
        JZ  MENUDN
        XOR #DOWNK^LEFTK
        JZ  MENULT
        XOR #LEFTK^RIGHTK
        JZ  MENURT
        XOR #RIGHTK^13          ; Enter: the walk comes by the light line
        JZ  MENU1
        XOR #13^8               ; (these three would change what is below: they do nothing)
        JZ  MENU1
        XOR #8^9
        JZ  MENU1
        XOR #9^DELK
        JZ  MENU1
        LDA MKEY                ; a key that is no letter does what it always does
        SUB #32
        JC  MENUGO
        MENUKEY
        LDA MKEY
        CALL UPPER
        STA MKEY
        JMP MENU1
MENUUP: LDA MLIN
        JZ  MENUX
        DEC MLIN
        JMP MENUX
MENUDN: INC MLIN
MENUX:  STC MIN,#1              ; from now on a letter means a line
        JMP MENU1
MENULT: LDA #MENUS-1            ; to the left is as many to the right, but one, and round
        JMP MENURT1
MENURT: LDA #1
MENURT1: ADD MNU
        SUB #MENUS
        JNC MENULR
        ADD #MENUS
MENULR: STA I
MENUM:  LDA I                   ; menu I, from its first line on
        STA MNU
        STC DRAWN,#0
        STC MLIN,#0,#0          ; (and MKEY)
        JMP MENUX
; ---- line I is to be done
MENUDO: LDA I
        STA MLIN
        LDA CH
        STA MKEY
        JMP MENUGO
; ---- the letters behind P go to ROWBUF from COL on, up to a code. CH is that code then
        LOOSE
MWORD:  NXA PL
        STA CH
        SUB #32
        JN  MWORD9              ; (a code is below 32 or above 159)
        LDA CH
        LML COL,#ROWBUF
        STA M+
        INC COL
        JMP MWORD
MWORD9: RET MWORD
