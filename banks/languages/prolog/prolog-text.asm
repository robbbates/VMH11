; ============================================================
;  Characters
; ============================================================
; ---- GETCH: CH = A = the next character. 0: the text is at its end. A line that was typed ends with a CR and a 0, and at the 0 the next one is asked for
        LOOSE
GETCH:  LDA UNG                 ; was one given back?
        JZ  GETCH0
        LDM UNG
        STI #0
        STA CH
        RET GETCH
        LOOSE
GETCH0: LDA SRC+1               ; is a sector of the file used up?
        XOR #>SDEND
        JZ  SECTOR
GETCH2: LDA SRC
        LDM SRC+1
        LMP
        LDA M+
        STA CH
        INC SRC
        JNZ GETCH3
        INC SRC+1
GETCH3: LDA CH
        JZ  GETCH5
        XOR #13
        JZ  GETCH6
        XOR #7                  ; (from 13 to 10: the two XOR each other)
        JZ  GETCH7
        LDM LFOK
        STI #0
GETCH8: LDA CH
        RET GETCH
        LOOSE
GETCH6: LDM LFOK                ; a line of a file may end with CR, LF, or both: that is one line
        STI #1
        JMP GETCH9
GETCH7: LDA LFOK
        LDM LFOK
        STI #0
        JNZ GETCH8
GETCH9: INC LINE
        JNZ GETCH8
        INC LINE+1
        JMP GETCH8
        LOOSE
GETCH5: 
        LDA SRC                 ; (whoever asks again gets the end again)
        JNZ GETC11
        DEC SRC+1
GETC11: DEC SRC
        LDA #0
        RET GETCH

; ---- WORD_: the character CH and the letters and digits after it go into TBUF, from byte D on
        LOOSE
PUTCH:  LDA CH
        LML D,#>TBUF
        STA M+
        INC D
        JZ  E_LONG
        RET PUTCH
        LOOSE
WORD_:  CALL PUTCH              ; letters and digits
        CALL GETCH
        CALL KIND
        LDA N
        JZ  WORD_1
        SUB #CK_SYM
        JC  WORD_
WORD_1: LDA CH
        STA UNG
        RET WORD_
; ---- KIND: what kind of character A is
        LOOSE
KIND:   JN  KIND1               ; A = N = what kind of character A is. (Whatever has bit 7 on is part of a letter in UTF-8)
        LML A,#>CLASS
        LDA M+
        STA N
        RET KIND
        LOOSE
KIND1:  LDA #CK_LOW
        STA N
        RET KIND
; ---- FINDOP: is the atom TV an operator of the kind of OPT? A = 0: no. Otherwise OPR is its line
        LOOSE
FINDOP: LDA TV
        LDM TV+1
        LMP
        LDA M+
        SHR A
        JNC FINDO9
        LDM OPR
        STI #0
FINDO1: LML OPR,#>OPS
        LDA M+
        XOR TV
        JNZ FINDO2
        LML OPR,#>OPS
        INM
        LDA M+
        XOR TV+1
        JNZ FINDO2
        LDA OPR
        OR  #3
        LML A,#>OPS
        LDA M+
        XOR OPT
        AND #$C0
        JZ  FINDO3
FINDO2: LDA #4
        ADDS OPR
        JNC FINDO1
FINDO9: LDA #0
        RET FINDOP
        LOOSE
FINDO3: LDA #1
        RET FINDOP

; ============================================================
;  The keyboard and the screen
; ============================================================
        LOOSE
PUTC:   XOR #10                 ; send the character A. 10 is a new line
        JZ  PUTC1
        XOR #10
        CALL EMIT
        RET PUTC
        LOOSE
PUTC1:  CALL CRLF
        RET PUTC
        LOOSE
EMIT:   STA CHO
        LDM PRE
        STI #0
        SUB #32
        JC  EMIT2
        INC COL                 ; (how far the line is)
EMIT2:  LDA OUTM
        JNZ EMITSD              ; a file is being written
EMIT0:  LDA LSR
        AND #$20
        JZ  EMIT0
        LDA CHO
        STA RBR                 ; (always store to the UART by naming its cell)
EMIT6:  RET EMIT
        LOOSE
CRLF:   LDA #13
        CALL EMIT
        LDA #10
        CALL EMIT
        LDM COL
        STI #0
        RET CRLF
        LOOSE
PSTR:   STA MS                  ; send the message that starts at byte A of the messages' page
PSTR1:  LML MS,#>MSGS
        LDA M+
        JZ  PSTR2
        CALL EMIT
        INC MS
        JMP PSTR1
        LOOSE
PSTR2:  RET PSTR
; ---- POLL: has a key come? Ctrl-C stops what is running. Any other is kept for later
        LOOSE
POLL:   LDA SMODE               ; (not while the library is read at power-on: a key then waits in the UART)
        XOR #2
        JZ  POLL9
        LDA KHEAD               ; how many places are free, less 1. (255: all of them)
        SUB KTAIL
        SUB #1
        SUB #2                  ; one more than it needs is kept free: P_BACK may give the last key back
        JC  POLL9               ; no room: it waits in the UART, which tells the terminal to stop
        LDA RBR
        STA CHO
        XOR #3
        JZ  E_BREAK
        LDA CHO
        LML KTAIL,#>KBUF
        STA M+
        INC KTAIL
POLL9:  RET POLL
; ---- GETKEY: A = the next key. It waits for one
        LOOSE
GETKEY: LDA KHEAD
        XOR KTAIL
        JZ  KEYWAIT
        LML KHEAD,#>KBUF
        LDA M+
        STA CHO
        INC KHEAD
        LDA CHO
        RET GETKEY
KEYWAIT:
        INC RN                  ; (tools/harness_prolog.py watches this address. The wait is counted: random starts from it)
        LDA LSR
        AND #$01
        JZ  KEYWAIT
        CALL POLL,GETKEY
; ============================================================
;  Files on the SD card. sd.asm, which the other languages use too, starts the card and reads and writes sectors. docs/sd-card.md has the layout of a card
; ============================================================
        LOOSE
SECTOR: INC C4                  ; the next sector of the file
        LDA #0
        CALL SDIO
        LDM SRC
        STI #<SDBUF
        STI #>SDBUF
        JMP GETCH2
        LOOSE
EMITSD: LDA OUTP+1              ; EMIT comes here with each character that goes to the file, in CHO
        LML OUTP,#>SCR
        STA M+
        LDA CHO
        LML OUTP,#>SCR
        LMH M+
        STA M+
        INC OUTP
        JNZ EMIT6
        INC OUTP+1
        XOR #>SDEND
        JNZ EMIT6
        LDA #7                  ; the sector is full: it is written, and the next one started
        CALL SDIO
        INC C4
        LDM OUTP
        STI #<SDBUF
        STI #>SDBUF
        RET EMIT
