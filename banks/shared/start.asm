; ============================================================
;  The page that says how this ROM bank works: Esc, as the very first key. INCLUDE start.asm.
;  docs/start-pages.md says how its text is written. This is how it is shown.
;
;  A ROM takes this file in right after it has sent its greeting's first line, "VMH11 BASIC", and before the line's end.
;  If the card has the ROM's text, what comes now is out of that text:
;
;       VMH11 BASIC            Esc: how this works      <- the greeting is the ROM's own. The rest of this line,
;       OK                                              <- and the prompt, are the text's first screen
;
;  Then it waits for the first key.
;       Esc     the screen is cleaned, and the next screens of the text come, a key for each. A number on them types a command.
;       else    the screen is cleaned, the key is put back, and the ROM greets again: as it does with no card. Nobody
;               can tell that there has been anything here.
;  With no card, or no such text on it, nothing is sent and nothing waits: the ROM's own greeting goes on.
;
;  The text is a file in the card's folder TXT. Two characters in it have a meaning:
;       ~       a screen ends here: wait for a key. Right behind it comes the next screen, or a number, and then that
;               was the last one
;       ~1 LOAD "MANDEL"|RUN|       what the key 1 types. | is Enter. The line's own end is not typed.
;                                   With --set STCTRL, ^O is Ctrl-O. (Only B8Script wants that, and it costs the others nothing)
;                                   With --set STWAITS, \: waits until the computer has printed a : and goes on typing after it
;  So this code knows nothing of any language: it only types.
;
;  What the ROM that takes this in must give, beside what sd.asm asks for:
;       --set HOWTO     for tools/asm.py: sd.asm looks at it. The cells:
;       SDFLD           the folder that sd.asm looks in. The ROM sets it to F_TXT when it starts, and its macro SDFOLDER is
;                       LDA SDFLD and STA C2. It says one thing more: while it is F_TXT, the first key has not come yet
;       STN             a cell: the key
;       STP             two cells, and the first is a register from $08 to $0F: where in SDBUF the text is. Nothing that the macros
;                       call may use them
;       F_OWN           the ROM's own folder
;       STNAME macro    the text's name in SDNAME, with a 0 behind it, and SDNB = where in SDNAME it begins
;       STSEND macro    send the character in A to the screen
;       STKEY  macro    wait for a key. A = the key
;       STBACK macro    the key STN goes back: the ROM reads it next
;       STTYPE macro    the character in A is typed: the ROM reads it after all that wait already
;       STAGAIN label   where the ROM greets
;       STOVER  label   where it goes on behind the greeting's first line
;  And where a card's error ends up, the ROM has to ask first whether the card was ours (ERROR in basic.asm):
;       LDA SDFLD
;       XOR #F_TXT
;       JZ  STNONE      not a word about it: nobody has asked for the card
;
;  The computers, from CP/M to the PDP-11, take it in by way of start-disk.asm, which has all of this for them.
; ============================================================
; (here it begins)
        IF STDISK       ; (one of the computers: start-disk.asm has found the text already, or has gone to STOVER)
        ELSE
        LDA SDFLD       ; the second greeting: all of this is over
        XOR #F_TXT
        JNZ STOVER
        STNAME
        CALL SDMNT
        LDM SLOT        ; Only the first two sectors of the directory are looked through, 31 files, or a folder with many files would cost
        STI #256-31     ;   half a second. SDNXT counts SLOT up and stops at 0: so it starts 31 below that
        CALL SDFND
        JNZ STNONE      ; no text
        LDA SLOT        ; the file's true number, which is the middle byte of its place on the card
        ADD #32
        STA C3
        ENDIF
        IF STSTREAM
        ELSE
        STC C4,#$FF     ; the sector before its first one,
        STC STP,#<SDBUF+511,#>SDBUF+511 ; and the last byte of that: so the first STGET reads a sector
        ENDIF

; ---- Send the text, up to the next ~ ----
STSHOW: CALL STGET
        XOR #'~'
        JZ  STWAIT
        LDA SDT
        STSEND
        JMP STSHOW

; ---- A screen stands there. What now? ----
STWAIT:
        IF STDISK
        LDA SDFLD       ; the line stands there, and now the computer starts. Its first key is for STFIRST
        XOR #F_TXT
        JZ  STOVER
        ENDIF
        STKEY
        STA STN
        LDA #27         ; whatever the key is, the screen is cleaned (clean.asm says how)
        STSEND
        LDA #'c'
        STA RBR         ; (room for it there is: STSEND waits until the UART has room for 16)
        IF STDISK
        ELSE
        LDA SDFLD       ; Was it the very first key?
        XOR #F_TXT
        JNZ STWAIT1
        LDM SDFLD       ; From now on the card is the ROM's own
        STI #F_OWN
        LDA STN
        XOR #27
        JZ  STNEXT
        STBACK          ; not Esc: it is the program's
        JMP STAGAIN
        ENDIF
STWAIT1:
        LDA STN         ; A later one. Esc: out
        XOR #27
        JZ  STAGAIN
        LDA STN         ; Below "0" are Space and Enter: the next screen. All else is looked for among the numbers, and if it
        SUB #'0'        ;   is not there, that is the way out too
        JNC STTRY
STNEXT: CALL STGET      ; The next screen begins on a new line. If not, there is a number, and that was the last screen
        XOR #13
        JZ  STSHOW
        JMP STAGAIN

; ---- Look for ~ and the key STN. The first one may be right here, for the last screen ended with its ~ ----
STFIND: CALL STGET
        XOR #'~'
        JNZ STFIND
STTRY:  CALL STGET
        XOR STN
        JNZ STFIND
        CALL STGET      ; (the space behind the number)
STCMD:  CALL STGET      ; type what stands there, up to the line's end
        XOR #13
        JZ  STAGAIN
        XOR #13^'|'     ; (A was the character XOR 13. Now it is the character XOR "|")
        JZ  STCMD1
        IF STCTRL       ; (for a ROM whose commands are control keys: ^O is Ctrl-O)
        XOR #'|'^'^'
        JNZ STCMD3
        CALL STGET
        AND #$1F
        JMP STCMD2
STCMD3:
        ENDIF
        IF STWAITS
        XOR #'|'^'\'
        JNZ STCMD4
        CALL STGET
        OR  #$80                ; (it goes into the row with its top bit on)
        JMP STCMD2
STCMD4:
        ENDIF
        LDA SDT
        JMP STCMD2
STCMD1: LDA #13
STCMD2: STTYPE
        JMP STCMD

; ---- A = the next character of the text. At its end, which is a 0, this does not come back: then the ROM greets ----
        IF STSTREAM
STGET:  CALL SDGET      ; (start-disk.asm says for whom this is)
        JZ  STAGAIN
        RET STGET
        ELSE
STGET:  NXA STP         ; (the pointer moves on first, and then reads)
        STA SDT
        LDA STP+1       ; is it behind the 512 bytes of the sector?
        XOR #>SDBUF+512
        JZ  STGET1
        LDA SDT
        JZ  STAGAIN
        RET STGET
STGET1: INC C4          ; yes: read the next sector
        IF STDISK
        STREAD
        ELSE
        SDDPTR
        LDA #0
        CALL SDIO
        ENDIF
        STC STP,#<SDBUF-1,#>SDBUF-1
        JMP STGET

        ENDIF

        IF STDISK
        ELSE
STNONE: LDM SDFLD       ; no card, no text, or no answer. The card is the ROM's own from now on
        STI #F_OWN      ; (and on to STOVER, which comes next)
        ENDIF
