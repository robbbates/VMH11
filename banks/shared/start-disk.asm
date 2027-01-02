; ============================================================
;  The page that says how this ROM bank works, for the computers that read their own disks: CP/M, FLEX, OS/8 and the others.
;  start.asm shows the page. This is what those need around it, for they are different from the languages in three ways:
;
;  1. They start by themselves, also with nobody there. So nothing waits: the line is sent, and the computer starts under it. Only
;     when it takes its very first key is that one looked at. If it is Esc, the computer starts once more, and the page comes before that.
;     Nothing is lost by it, for nobody has typed anything yet.
;  2. Their card's routines read sectors, and know nothing of folders and files. STLOOK finds the text.
;  3. They have no row of keys that were typed ahead. So a number's command goes into a row of cells, and the ROM takes from there first
;     when the computer waits for a key. When it only asks if one is there, the answer is no: FLEX asks that while it prints, and would
;     throw away what it is given. A person does not type then either.
;
;  INCLUDE it between two routines, and then:
;       CALL STPAGE         where the card has been started, and nothing has been read from it yet
;       STTYPED label       where the computer waits for a key. If one is typed for him, it is in A, and this goes to the label
;       STFIRST             where a key has come from the UART. It is in A, before and after
;
;  What the ROM must give: --set STDISK in tools/build_roms.sh, and
;       AGAIN1              a label: where it cleans the screen and starts the computer. Right before it:  STC SDFLD,#$18,#0
;       SDFLD, STQR         two cells, one after the other, that nothing else may touch. SDFLD says what is to be done: $18, F_TXT, is
;                           to show the line, and to look at the first key. 1: that key was Esc, so show the page. 0: nothing, until
;                           the next reset. STQR is where the next character is that is typed for him, or 0
;       STQ                 a row of cells for those, some 40, and nothing else may touch them
;       STQP                a cell: where the row ends
;       STN, SDT, STW       cells: a key, and two for characters
;       STP                 a register from $08 to $0F, and the cell after it
;       SDBUF, C2 to C4     as its card's routines have them: a sector at the start of a page, and that sector's number
;       SDNAME              a page of RAM for the name
;       STNAME macro        the text's name in SDNAME, with a 0 behind it
;       STREAD macro        read sector C2 C3 C4 into SDBUF. If it fails, it does not come back
;  A ROM that has a queue for keys typed ahead is built with --set STQUEUE too. It gives a macro STTYPE, which puts the character in A
;  there, and wants no STQ, STQP, STQR and STTYPED. Then it is  STC SDFLD,#$18
;  A computer that loses what is typed while it is busy can be built with --set STWAITS: then \: in a command waits for a : on the screen.
;  Where the ROM sends a character, it looks whether STQR points at that one with its top bit on, and if so counts STQR up (pdp11.asm)
;  A ROM that has no RAM to spare for a sector can be built with --set STSTREAM (6502.asm). Then it gives no SDBUF and no STREAD, but a
;  routine SDGET: A, and SDT, is the card's next byte, and C4 counts up at a sector's end. CNTH and CNTL are 0 then, as after a start of the card.
;  And afterwards it has to CALL STREST, which reads the rest of a sector
; ============================================================
F_TXT   = $18           ; the card's folder TXT
F_OWN   = 0
        MACRO STSEND            ; A goes to the screen
        CALL STOUT
        ENDM
        MACRO STKEY             ; wait for a key
        CALL STIN
        ENDM
        IF STQUEUE
        ELSE
        MACRO STTYPE            ; A is the next character of the command: PUSH stores it where STQP points, and counts that up
        PUSH STQP
        ENDM
        MACRO STTYPED           ; (nearly always these are two instructions)
        LDA STQR
        JZ  STTYPED1
        CALL STMORE
        JNZ \1
STTYPED1:
        ENDM
        ENDIF
        MACRO STFIRST
        STA STN
        CALL STONE
        LDA STN
        ENDM
        LOOSE
STPAGE: LDA SDFLD               ; has all of this been before? Then it is a warm start
        JZ  STOVER
        IF STQUEUE
        ELSE
        STC STQP,#STQ
        ENDIF

; ---- Find the text. A folder's directory has 16 entries in the first half of a sector, of 16 bytes each, and each begins with the name and
;      a 0. Entry 0 of a folder is a mark, and no name is like it. File n starts at sector 256 n of its folder, so its entry's number is C3.
;      The search ends at the first sector with no file in it. A new file takes the first free entry, so there is hardly ever one behind that.
;      To look at all 16 sectors would take up to 0.4 s on a card that has no text. The sector's last byte, which the card does not use,
;      is the note: 0 while no file was seen in this sector
        IF STSTREAM
; The same search, a byte at a time. STP is where in an entry we are, and STP+1 what is known of it: 0, it is the name so far. 1, it is not.
; 2, it was all of the name. STON is 2 if this sector had a file in it
        STNAME
        LDM C2
        STI #F_TXT
STSEEK: LDM C3                  ; (CALL STPAGE/STSEEK only looks for a file: its name is in SDNAME, its folder in C2, and SDFLD is 1.
        STI #0                  ;   If it is there, SDGET gives its first byte next. If not, SDFLD is 0)
        STI #0
        STC STW,#0              ; the entry's number
STLOOK: STC STP,#0,#0
STLOOK1:
        CALL SDGET
        STA STN
        LDA STP+1
        JNZ STLOOK3
        LML STP,#>SDNAME
        LDA M+
        XOR STN
        JZ  STLOOK2
        STC STP+1,#1            ; not this one
        LDA STP
        JNZ STLOOK3
        LDA STN
        JZ  STLOOK3             ; (a free entry)
        STC STON,#2
        JMP STLOOK3
STLOOK2:
        LDA STN
        JNZ STLOOK3
        STC STP+1,#2            ; both ended, and at the same place
        STC STON,#2
STLOOK3:
        INC STP
        XOR #16
        JNZ STLOOK1
        LDA STP+1
        XOR #2
        JZ  STLOOK4
        INC STW
        AND #15
        JNZ STLOOK
        CALL STREST             ; 16 entries are half of the sector
        LDA STW
        JZ  STLOOK5             ; that was the last one
        LDA STON
        XOR #2
        JNZ STLOOK5             ; no file in this sector
        STC STON,#1
        JMP STLOOK
STLOOK5:
        STC SDFLD,#0            ; there is none
        RET STPAGE
        LOOSE
STLOOK4:
        CALL STREST
        LDA STW
        STA C3
        STC C4,#0
        LDA C2
        XOR #F_TXT
        JNZ STOVER              ; it was STSEEK
        LDA SDFLD
        XOR #F_TXT
        JNZ STSKIP
        JMP STSHOW              ; the line
        LOOSE
STSKIP: CALL STGET              ; or what is behind it, the page
        XOR #'~'
        JNZ STSKIP
        JMP STNEXT
; ---- STREST: read the rest of the sector, if one has been begun
        LOOSE
STREST: LDA CNTL
        OR  CNTH
        JZ  STREST1
        CALL SDGET
        JMP STREST
STREST1:
        RET STREST
        ELSE
        STNAME
        LDM C2
        STI #F_TXT
        STI #0
        STI #0
        STC STW,#0              ; the entry's number
STLOOK: STREAD
        LML #<SDBUF+511,#>SDBUF+511
        STI #0
        STC STP,#0,#>SDBUF      ; the entry
STLOOK1:
        LDA STP+
        LMPA
        JZ  STLOOK3             ; a free entry
        LML #<SDBUF+511,#>SDBUF+511
        STI #1
        STC SDT,#0              ; where in the name
STLOOK2:
        LDA STP+
        LMPA                    ; A = the byte that STP points at
        STA STN
        LML SDT,#>SDNAME
        XOR M+
        JNZ STLOOK3             ; not this one
        LDA STN
        JZ  STLOOK4             ; both ended, and at the same place
        INC STP
        INC SDT
        JMP STLOOK2
STLOOK3:
        INC STW
        LDA STP                 ; on to the next entry: the next number that 16 goes into
        OR  #15
        ADD #1
        STA STP
        JNZ STLOOK1
        LML #<SDBUF+511,#>SDBUF+511
        LDA M+
        JZ  STLOOK5             ; no file in this sector
        INC C4
        XOR #16
        JNZ STLOOK
STLOOK5:
        STC SDFLD,#0            ; there is none
        RET STPAGE
        LOOSE
STLOOK4:
        LDA STW
        STA C3
        STC C4,#$FF             ; the sector before its first one,
        STC STP,#<SDBUF+511,#>SDBUF+511 ; and the last byte of that: so the first STGET reads a sector
        LDA SDFLD
        XOR #F_TXT
        JNZ STSKIP
        JMP STSHOW              ; the line
        LOOSE
STSKIP: CALL STGET              ; or what is behind it, the page
        XOR #'~'
        JNZ STSKIP
        JMP STNEXT

        ENDIF

; ---- A = a character: to the screen
        LOOSE
STOUT:  STA STW                 ; (not STN: the key is in there)
STOUT1: LDA LSR
        AND #$20
        JZ  STOUT1
        LDA STW
        STA RBR
        RET STOUT

; ---- Wait for a key. A = the key
        LOOSE
STIN:   LDA LSR
        AND #1
        JZ  STIN
        LDA RBR
        RET STIN
        LOOSE
        INCLUDE ../../shared/start.asm  ; (named from the ROM's own folder)
        LOOSE
STAGAIN:
        IF STQUEUE
        STC SDFLD,#0
        ELSE
        LDA #0                  ; the command's end. If there is none, it is the 0 alone
        PUSH STQP
        STC SDFLD,#0,#STQ       ; (and STQR)
        ENDIF
STOVER: RET STPAGE
        IF STQUEUE
        ELSE

; ---- A = the next character that is typed for him, or 0 behind the last one
        LOOSE
STMORE: LML STQR                ; (this points into page $FE)
        LDA M+
        STA STW
        JZ  STMORE1
        IF STWAITS
        JN  STMORE3             ; not before the computer has printed this character
        ENDIF
        INC STQR
        LDA STW
        JMP STMORE2
STMORE1:
        STA STQR
STMORE2:
        RET STMORE
        IF STWAITS
        LOOSE
STMORE3:
        LDA #0
        RET STMORE
        ENDIF
        ENDIF

; ---- Is STN the very first key?
        LOOSE
STONE:  LDA SDFLD
        JZ  STONE1
        STC SDFLD,#0
        LDA STN
        XOR #27
        JNZ STONE1
        STC SDFLD,#1            ; Esc
        JMP AGAIN1
STONE1: RET STONE
