; ============================================================
;  Files, where it has to be quick: what is done for each byte. files.asm has the rest
; ============================================================
; ---- read the whole of a file into the empty sheet
        LOOSE
LOADF:  STC RWL,#1,#0
        STC CC,#1
        STC QUOTED,#0           ; 1: inside quotes. 2: a quote came there. A second one makes it a letter
        STC FLDN,#0
        CALL OPENR
LFIL1:  CALL BYTE1
        JZ  LFIL9
        LDA QUOTED
        JZ  LFIL3
        XOR #1
        JNZ LFIL2
        LDA CH
        XOR #34
        JNZ LFIL5
        STC QUOTED,#2
        JMP LFIL1
LFIL2:  STC QUOTED,#0
        LDA CH
        XOR #34
        JNZ LFIL3
        STC QUOTED,#1
        JMP LFIL5
LFIL3:  LDA CH
        XOR #','
        JZ  LFIL6
        LDA CH
        XOR #10
        JZ  LFIL7
        LDA CH
        XOR #13
        JZ  LFIL1
        LDA CH
        XOR #34
        JNZ LFIL5
        LDA FLDN
        JNZ LFIL5
        STC QUOTED,#1
        JMP LFIL1
LFIL5:  CALL POLL
        LDA FLDN
        XOR #FMAX
        JZ  LBIG
        LDA CH
        LML FLDN,#FLD
        STA M+
        INC FLDN
        JMP LFIL1
LFIL6:  CALL FIELD
        JMP LFIL1
LFIL7:  CALL FIELD              ; a line's end
        CALL CLOSER
        CALL FITROW
        CALL RWUP
        CALL OPENR
        STC CC,#1
        JMP LFIL1
LFIL9:  CALL FIELD
        CALL CLOSER
        CALL FITROW
        RET LOADF
; ---- a cell of the file is in FLD
        LOOSE
FIELD:  CALL POLL
        CALL TYPEIN
        LDA KIND
        JZ  FIELD2
        LDA CC                  ; is there a place for it?
        SUB #27
        JNC LBIG
        LDA RWL
        SUB #<MOST+1
        LDA RWH
        SBB #>MOST+1
        JNC LBIG
        CALL EMIT
FIELD2: INC CC
        JNZ FIELD3
        DEC CC                  ; (a file with 256 commas in a line)
FIELD3: STC FLDN,#0
        RET FIELD
; ---- CH = the file's next byte. A = 0: there is no more
        LOOSE
BYTE1:   LDA LEFTL
        OR  LEFTL+1
        JZ  BYTE9
        LESS LEFTL,#1
        LDA BPL+1
        XOR #>SDBUF+512
        JNZ BYTE2
        LDA #0
        CALL SDIO
        INC C4
        STC BPL,#0,#>SDBUF
BYTE2:  GETC BPL
        STA CH
        INC BPL
        JNZ BYTE3
        INC BPL+1
BYTE3:  LDA #1
BYTE9:  RET BYTE1

; ---- row RW goes to the file
        LOOSE
SAVEROW:
        STC CC,#1
        CALL ROWP
        JZ  SAVER6
SAVER1: GET PL
        AND #31
        JZ  SAVER6
        XOR CC
        JZ  SAVER2
        STC CH,#44             ; (a comma)
        CALL OUTB
        INC CC
        JMP SAVER1
SAVER2: CALL POLL
        CALL RAW
        COPY EL,QL
        CALL QUOTES             ; a comma, a quote or a line's end in it? Then it stands in quotes, and each quote twice
        STA QUOTED
        JZ  SAVER3
        STC CH,#34
        CALL OUTB
SAVER3: CALL POLL
        CALL EPEEK
        CALL OUTB
        LDA CH
        XOR #34
        JNZ SAVER4
        CALL OUTB
SAVER4: CALL ENEXT
        DEC SLN
        JNZ SAVER3
        LDA QUOTED
        JZ  SAVER5
        STC CH,#34
        CALL OUTB
SAVER5: CALL NEXTC
        JMP SAVER1
SAVER6: STC CH,#13
        CALL OUTB
        STC CH,#10
        CALL OUTB
        RET SAVEROW
; ---- does one of the SLN letters at Q want quotes? A = 0: no
        LOOSE
QUOTES: LDA SLN
        STA CNT
QUOTE1: GET QL
        STA CH
        SUB #32
        JC  QUOTE8
        LDA CH
        XOR #34
        JZ  QUOTE8
        LDA CH
        XOR #','
        JZ  QUOTE8
        INC QL
        JNZ QUOTE2
        INC QH
QUOTE2: DEC CNT
        JNZ QUOTE1
        JMP QUOTE9
QUOTE8: LDA #1
QUOTE9: RET QUOTES
; ---- the byte in CH goes to the file. (CALL OUTB/OUTB2: write the sector as it is)
        LOOSE
OUTB:   PUT BPL,CH
        INC BIG0
        JNZ OUTB1
        INC BIG1
        JNZ OUTB1
        INC BIG2
OUTB1:  INC BPL
        JNZ OUTB9
        INC BPL+1
        XOR #>SDBUF+512
        JNZ OUTB9
OUTB2:  LDA #7
        CALL SDIO
        INC C4
        STC BPL,#0,#>SDBUF
OUTB9:  RET OUTB

; ---- what the card's routines find wrong, and what does not fit: on with files.asm
        LOOSE
SDNC:   SAY M_NC
        JMP SDBAD
        LOOSE
SDOLD:  SAY M_OLD
        JMP SDBAD
        LOOSE
SDNOT:  SAY M_NOT
        JMP SDBAD
        LOOSE
SDFAIL: SAY M_FAIL
SDBAD:  LML #<SYSOK,#>SYSOK
        LDA M+                  ; (is SHEET.SYS in RAM yet? Without it there are no short instructions)
        JZ  NOLOAD
        STC IPL,#<PBAD,#>PBAD
        JMP NEXT
        LOOSE
LBIG:   STC IPL,#<PBIG,#>PBIG
        JMP NEXT

; ============================================================
;  The card
; ============================================================
        MACRO SDGET             ; what the card's routines ask of this ROM: the next byte to write
        GET QL                  ;   is the one at Q,
        JMP \1
        ENDM
        MACRO SDPUT             ;   a byte that was read goes there too,
        PUT QL,SDT
        ENDM
        MACRO SDSTEP            ;   and Q moves on after either
        CALL QON
        ENDM
        MACRO SDPTR             ;   every sector goes by way of SDBUF
        LDM QL
        STI #<SDBUF
        STI #>SDBUF
        ENDM
        MACRO SDDPTR
        ENDM
        MACRO SDFOLDER
        STI #F_TXT
        ENDM
        LOOSE
QON:    INC QL
        JNZ QON1
        INC QH
QON1:   RET QON
        INCLUDE ../../shared/sd.asm
