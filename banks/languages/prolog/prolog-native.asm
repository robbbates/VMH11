; ============================================================
;  Calls that are terms
; ============================================================
; ---- FUNCT: W is something that can be called: GOAL = its functor, N = how many arguments, Y = where they are
        LOOSE
FUNCT:  CALL DEREF
        JZ  E_INST
        JN  FUNCT1
        SUB #>ONCE-1
        JNC E_CALLABLE
        COPY GOAL,W             ; an atom
        LDM N
        STI #0
        RET FUNCT
        LOOSE
FUNCT1: CALL FIRSTW_
        JNZ FUNCT3
        LDM GOAL                ; a pair: [F|L] as a call reads files
        STI #<F_DOT
        STI #>F_DOT
        LDM N
        STI #2
        LDA W
        SUB #1
        STA Y
        LDA W+1
        STA Y+1
        RET FUNCT
        LOOSE
FUNCT3:
        LDA Y
        XOR #<BIG
        JNZ FUNCT2
        LDA Y+1
        XOR #>BIG
        JZ  E_CALLABLE
FUNCT2: COPY GOAL,Y
        LDA Y+
        ADD #3
        LMP
        LDA M+
        STA N
        LDA W
        ADD #1
        STA Y
        LDA W+1
        ADC #0
        STA Y+1
        RET FUNCT

; ---- GETGOAL: F and ARGS = the functor and the arguments of W, 
        LOOSE
GETGOAL:
        CALL FUNCT
        COPY F,GOAL
        LDA N
        JZ  GETG9
        ADD A
        STA M
        COPY S,Y
        LDM X
        STI #0
GETG1:  CALL GETS
        LDA W
        LML X,#>ARGS
        STA M+
        INC X
        LDA W+1
        LML X,#>ARGS
        STA M+
        INC X
        XOR M
        JNZ GETG1
GETG9:  RET GETGOAL

; ============================================================
;  Names
;
;  A symbol is 8 bytes: 0 and 1 the next one in its chain (bit 0: it is an operator), 2 and 3 its name, 4 how many arguments, 5 where a call goes, and
;  6 and 7 the predicate's record, or its address in the core. foo, foo/1 and foo/2 are three symbols with one name. A name is a block of its own: a byte for the
;  chain, how long it is, and its letters. NP points at how long it is.
; ============================================================
; ---- FINDNM: NP = the name that is in TBUF, and HASH = its chain. A = 0: there is none yet
        LOOSE
FINDNM: LML #0,#>TBUF           ; the chain: from all of its letters
        LDA M+
        STA N
        ADD A
        STA HASH
        LDM M
        STI #1
FINDN1: LDA N
        JZ  FINDN2
        DEC N
        LDA HASH
        ADD A
        ADC #0
        LML M,#>TBUF            ; (only now, for LDA HASH moves MAR)
        XOR M+
        STA HASH
        INC M
        JMP FINDN1
        LOOSE
FINDN2: LDA HASH
        ADD A                   ; (an even number: a chain's start is two bytes)
        STA HASH
        CALL CHAIN
FINDN3: LDA X+1                 ; is there one with this name?
        JZ  FINDN9
        PEEK2 NP,X
        LDA NP
        STA Y
        LDA NP+1
        STA Y+1
        LDM D
        STI #0
        LDA Y+                  ; first how long it is, and then the letters
        LMP
        LDA M+
        STA M
FINDN4: LDA Y+
        LMP
        LDA M+
        LML D,#>TBUF
        XOR M+
        JNZ FINDN5
        LDA D
        XOR M
        JZ  FINDN8
        INC D
        INC Y
        JMP FINDN4
        LOOSE
FINDN5: CALL CHAINX,FINDN3
        LOOSE
FINDN8: LDA #1
FINDN9: RET FINDNM
        LOOSE
CHAIN:  LML HASH,#>HASHES       ; X = the first symbol of the chain,
        LDA M+
        AND #$FE
        STA X
        LML HASH,#>HASHES
        INM
        LDA M+
        STA X+1
        RET CHAIN
        LOOSE
CHAINX: FIELD X,1               ;   and the one after X
        STA N
        LDA X+
        LMP
        LDA M+
        AND #$FE
        STA X
        LDA N
        STA X+1
        RET CHAINX
; ---- FINDFS: W = the symbol with the name NP and AR arguments. A = 0: there is none yet
        LOOSE
FINDFS: LDA NP
        SUB #1
        LDM NP+1
        LMP
        LDA M+
        STA HASH
        CALL CHAIN
FINDF1: LDA X+1
        JZ  FINDF5
        FIELD X,2
        XOR NP
        JNZ FINDF2
        FIELD X,3
        XOR NP+1
        JNZ FINDF2
        FIELD X,4
        XOR AR
        JZ  FINDF4
FINDF2: CALL CHAINX,FINDF1
        LOOSE
FINDF4: COPY W,X
        LDA AR
        JZ  FINDF6
        INC W
FINDF6: LDA #1
FINDF5: RET FINDFS

; ============================================================
;  When something goes wrong: ERR, with A = the number of the error, and W = the thing that is wrong. $e in LIBRARY.PL has what each number means
; ============================================================
        LOOSE
E_INST: LDA #1
        JMP ERR
        LOOSE
E_CALLABLE:
        LDA #2
        JMP ERR
        LOOSE
E_EVALA:                        ; (W is an atom that is no number)
        LDA #3
        JMP ERR
        LOOSE
E_INT:  LDA #4
        JMP ERR
        LOOSE
E_ATOM: LDA #5
        JMP ERR
        LOOSE
E_OVER: LDA #8
        JMP ERR
        LOOSE
E_DIV0: LDA #9
        JMP ERR
        PLACE
P_UNDEF:
        LDA #11
        JMP ERR
        LOOSE
E_LONG: LDA #13
        JMP ERR
        LOOSE
SDNC:   LDA #15                 ; the card: nothing answers,
        JMP ERR
        LOOSE
SDOLD:                          ;   it is an old one that counts in bytes, or it answers wrongly,
SDFAIL: LDA #16
        JMP ERR
        LOOSE
SDNOT:  LDA #17                 ;   it is not formatted as ours
ERR:    STA T
        INTO K_ERR
; ---- Memory is full: heap and stack have met, or the names and the rules have. Nobody can catch this, nor Ctrl-C. What was running is
;      forgotten, and so all it had is given back
        LOOSE
E_ROOM: LDA #<M_FULL
E_TOP:  STA MS
        CALL CRLF
        LDA MS
        CALL PSTR
        INTO K_TOP
        LOOSE
E_BREAK:                        ; Ctrl-C
        LDA #<M_BREAK
        JMP E_TOP
        PLACE
P_HALT: JMP RESET
        PLACE
P_TRUE: JMP OK
        PLACE
P_FAIL: JMP FAIL
