; ============================================================
;  The short instructions
;
;  Machine code is quick and long. The compiler runs once for each line that is typed, and most of it need not be quick: only what is done for every
;  letter. So the rest of it is written in the instructions here, of one to four bytes. It is in compiler.asm, and it is not in the ROM: it comes from the card,
;  in LIBRARY.IM, and lies in RAM from SHORTS on, below the names and the methods. In the ROM are only the few lines of machine code that each of these takes.
;
;  They are codes like those that a method is compiled into, and NEXT gets them in the same way: IP is on the code that runs, and MAR is on the byte behind it.
;  So no part of the ROM is there to run them but what follows. IP is needed for the method that waits while the compiler works: it is kept in WAITS.
;
;  T is what they work with, as machine code works with A. c is a cell of page $FE by its name, or a register. n is a number, a is a place in compiler.asm.
;
;       LD c          T = the cell c                          GO a          go to a. It is up to 128 bytes back, or 127 on
;       LDN n         T = n                                   FAR a         go to a, wherever it is
;       ST c          the cell c = T                          IFIS n,a      go to a if T is n
;       SET c,n       the cell c = n, and T = n               IFNOT n,a     go to a if T is not n
;       INCR c        the cell c + 1, and T = that            IFLESS n,a    go to a if T is less than n
;       DECR c        the cell c - 1, and T = that            DO a          call the routine at a. The way back goes on the compiler's
;       ADDN n        T = T + n                               OK            come back                             stack, so it can call itself
;       PLUS c        T = T + the cell c                      SAVE c        the cell c goes on that stack
;       MINUS c       T = T - the cell c                      BACK c        and comes back from there
;       HALVE         T = T / 2                               NAT r         call the routine r in machine code: A is T, there and back
;       GET p         T = the byte T of the page p            NATAT r,a     the same, but it begins at a
;       PUT p         the byte X of the page p = T            CODEAT a      on with the machine code at a, and not back
;       TOK           the next word of the text: T = TK       FAIL e        say what is wrong, and back to the prompt
;       EMIT1         the code T is one more, by OUT          BYTE1         the byte T is one more, by OUTB
;
;  These are two of them in one line:   MOV c,d (the cell c = d)   SUBN n   EMITS n (one more code)   BYTE c (the cell c is one more byte)
;       ALSO n (one more code: LD, PU or ST, as LIVE says)
;
;  The same thing both ways, a jump that is made, with a place for its distance behind it:
;
;       JUMP:   CALL OUT             6 bytes                  JUMP    = HERE
;               LDA QF               2                                EMIT1                1 byte
;               CALL OUT/OUTB        6                                BYTE QF              3
;               LDA OP               1                                LD   OP              2
;               SUB #1               2                                SUBN 1               2
;               STA EL               2                                ST   EL              2
;               RET JUMP             2                                OK                   1
;                                   -- 21                                                 -- 11
; ============================================================
; Their numbers are those that neither a method's codes nor the primitives use
I_LD    = $7E
I_LDN   = $7F
I_ST    = $80
I_ADDN  = $81
I_PLUS  = $83
I_MINUS = $84
I_HALVE = $BE
I_GET   = $BF
I_PUT   = $C0
I_SAVE  = $C1
I_BACK  = $D8
I_GO    = $D9
I_FAR   = $DF
I_IFIS  = $E0
I_IFNOT = $E1
I_IFLESS = $E2
I_DO    = $E3
I_OK    = $E4
I_NAT   = $E5
I_FAIL  = $E6
I_SET   = $CF
I_INCR  = $D0
I_DECR  = $D1
I_TOK   = $D3
I_EMIT1 = $D4
I_BYTE1 = $ED

; ---- Machine code starts them: at a
        MACRO RUNS
        STC IPL,#<\1
        LDA #>\1
        STA IPP
        LDA IPL+
        LMPD
        ENDM

; ---- T = A, and on: the next one is 2 bytes behind this
SETT:   STA T
NX2:    LDA #2
NXA:    ADDS IPL
        LMPD JNC
        JMP NEXTC
NX3:    LDA #3
        JMP NXA
SETT1:  STA T                   ; (this one was one byte long)
        NEXT

        MACRO LD
        STI #I_LD
        STI #\1
        ENDM
        PLACE I_LD
        LML M+,#$FE
        LDA M+
        JMP SETT
        MACRO LDN
        STI #I_LDN
        STI #\1
        ENDM
        PLACE I_LDN
        LDA M+
        JMP SETT
        MACRO ST
        STI #I_ST
        STI #\1
        ENDM
        PLACE I_ST
        LDA M+
        STA UL
        LDA T
        STA (UL)
        JMP NX2
        MACRO SET
        STI #I_SET
        STI #\2
        STI #\1
        ENDM
        PLACE I_SET
        LDA M+
        LML M+,#$FE             ; (that leaves A alone)
        STA M+
        STA T
        JMP NX3
        MACRO INCR
        STI #I_INCR
        STI #\1
        ENDM
        PLACE I_INCR
        LML M+,#$FE
        INC M+
        JMP SETT
        MACRO DECR
        STI #I_DECR
        STI #\1
        ENDM
        PLACE I_DECR
        LML M+,#$FE
        DEC M+
        JMP SETT
        MACRO ADDN
        STI #I_ADDN
        STI #\1
        ENDM
        PLACE I_ADDN
        LDA M+
        ADDS T
        JMP NX2
        MACRO PLUS
        STI #I_PLUS
        STI #\1
        ENDM
        PLACE I_PLUS
        LML M+,#$FE
        LDA M+
        ADDS T
        JMP NX2
        MACRO MINUS
        STI #I_MINUS
        STI #\1
        ENDM
        PLACE I_MINUS
        LML M+,#$FE
        LDA M+
        STA UL
        LDA T
        SUB UL
        JMP SETT
        MACRO HALVE
        STI #I_HALVE
        ENDM
        PLACE I_HALVE
        LDA T
        ADD #0                  ; (so the carry is 0)
        SHR A
        JMP SETT1
        MACRO GET
        STI #I_GET
        STI #>\1
        ENDM
        PLACE I_GET
        LDA M+
        LML T,#0
        LMH A
        LDA M+
        JMP SETT
        MACRO PUT
        STI #I_PUT
        STI #>\1
        ENDM
        PLACE I_PUT
        LDA M+
        LML X,#>SCR             ; (the page is only known now: see the top of smalltalk.asm)
        STA M+
        LDA T
        LML X,#>SCR
        LMH M+
        STA M+
        JMP NX2
        MACRO SAVE
        STI #I_SAVE
        STI #\1
        ENDM
        PLACE I_SAVE
        LML M+,#$FE
        LDA M+
        PUSH CSP
        JMP NX2
        MACRO BACK
        STI #I_BACK
        STI #\1
        ENDM
        PLACE I_BACK
        LDA M+
        STA UL
        POP CSP
        STA (UL)
        JMP NX2
; ---- A jump's byte says how far it is, and 128 more
        MACRO GO
        STI #I_GO
        STI #\1-HERE+128
        ENDM
        PLACE I_GO
GO0:    LDA M+
        XOR #$80
        JNN NXA                 ; on
        ADDS IPL                ; back
        JC  GO1
        DEC IPP
GO1:    LDA IPL+
        LMPD
; ---- Behind the number is how far, as with GO. TAKEN puts IP on the number, so then it is as if that were a GO
TAKEN:  INC IPL
        JNZ TAKEN1
        INC IPP
TAKEN1: LDA IPL+
        LMP
        INM
        JMP GO0
        MACRO IFIS
        STI #I_IFIS
        STI #\1
        STI #\2-HERE+127
        ENDM
        PLACE I_IFIS
        LDA M+
        XOR T
        JZ  TAKEN
        JMP NX3
        MACRO IFNOT
        STI #I_IFNOT
        STI #\1
        STI #\2-HERE+127
        ENDM
        PLACE I_IFNOT
        LDA M+
        XOR T
        JNZ TAKEN
        JMP NX3
        MACRO IFLESS
        STI #I_IFLESS
        STI #\1
        STI #\2-HERE+127
        ENDM
        PLACE I_IFLESS
        LDA M+
        STA UL
        LDA T
        SUB UL
        JC  TAKEN
        JMP NX3
; ---- Here an address is that of the byte before, for NEXT goes on by one. ARG2 puts IP on the last byte: that is what goes on the stack.
;      All that goes round and round comes by DO, so here is a look at the keyboard
        MACRO DO
        STI #I_DO
        STI #<\1-1
        STI #>\1-1
        ENDM
        PLACE I_DO
        CALL POLL
        CALL ARG2
        LDA IPL
        PUSH CSP
        LDA IPP
        PUSH CSP
FAR1:   LDA X
        STA IPL
        LDA UL
        STA IPP
        NEXT
        MACRO FAR
        STI #I_FAR
        STI #<\1-1
        STI #>\1-1
        ENDM
        PLACE I_FAR
        CALL ARG2,FAR1
        MACRO OK
        STI #I_OK
        ENDM
        PLACE I_OK
        POP CSP
        STA IPP
        POP CSP
        STA IPL
        NEXT
; ---- NAT does what CALL does: it puts the way back into the routine's two cells, and goes there. R_LEAPS is where to
        MACRO NAT
        NATAT \1,\1
        ENDM
        MACRO NATAT
        STI #I_NAT
        STI #<\2
        STI #>\2
        STI #R_\1
        ENDM
        PLACE I_NAT
        CALL ARG2
        LDA X
        STA R_LEAPS+1
        LDA UL
        STA R_LEAPS
        INC IPL
        JNZ NAT1
        INC IPP
NAT1:   LDA IPL+
        LMPA
        LML A,#$FE
        STI #>SETT1
        STI #<SETT1
        LDA T
        RET LEAPS
        MACRO CODEAT            ; (a way back that nobody uses goes over two cells that nobody needs then)
        NATAT NOWAY,\1
        ENDM
        MACRO FAIL
        STI #I_FAIL
        STI #E_\1
        ENDM
        PLACE I_FAIL
        LDA M+
        JMP ERR

; ---- What the compiler does all the time
        MACRO TOK
        STI #I_TOK
        ENDM
        PLACE I_TOK
        CALL TOKEN
        LDA TK
        JMP SETT1
        MACRO EMIT1
        STI #I_EMIT1
        ENDM
        PLACE I_EMIT1
        LDA T
        CALL OUT
        NEXT
        MACRO BYTE1
        STI #I_BYTE1
        ENDM
        PLACE I_BYTE1
        LDA T
        CALL OUT/OUTB
        NEXT

; ---- Some that are made of two
        MACRO MOV
        LD  \2
        ST  \1
        ENDM
        MACRO SUBN
        ADDN 256-\1
        ENDM
        MACRO EMITS
        LDN \1
        EMIT1
        ENDM
        MACRO ALSO
        LDN \1
        DO  LIVEC
        ENDM
        MACRO BYTE
        LD  \1
        BYTE1
        ENDM
