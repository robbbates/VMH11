; ============================================================
;  The instructions of the core
;
;  Machine code is quick and long: only to copy one pair of cells to another takes 8 bytes. So what of Prolog runs seldom is not written in it, but in the
;  instructions here, of one to four bytes. They run in the same way as a clause's row does: P points at the instruction, and DISP jumps to its code.
;  prolog-core.asm has what is written in them. Each instruction stands here as a macro, which stores its bytes in RAM, and its machine code.
;
;       T       is their A: one byte. GET, FETCH, BYTE, FROM, and whatever calls a routine, leave something in it. The IFs look at it
;       a place to go to is one byte: the low half of its address, for it has to be in the same page. DO and GOFAR have both halves
;       THE RULE OF THE PAGES: no instruction lies across two pages, and no page is run off the end of
; ============================================================
; ---- on to the next instruction. STEP1 also puts A into T
        LOOSE
STEP1:  STA T
        LDA #1
STEPA:  ADDS P
        LMP
        ROWWAYS
        DISP
        LOOSE
STEP2T: STA T
STEP2:  LDA #2
        JMP STEPA
        LOOSE
STEP3T: STA T
STEP3:  LDA #3
        JMP STEPA
        LOOSE
JUMP:   STA P+                  ; go to byte A of this page
        LMP
        ROWWAYS
        DISP
        LOOSE
OPS2P:  FIELD P,1
OPS2:   STA K1                  ; K1 and K2 = the two bytes after the instruction. The first is in A: DISP leaves MAR at it
        FIELD P,2
        STA K2
        RET OPS2
; ---- P_CORE: a predicate that is written in the core. Its symbol's last two bytes say where. What comes after the call is put into a frame first, so P and
;      the slots are free, and OK goes on from there
        PLACE
P_CORE: LDA NLIVE
        JN  PCORE1
        CALL FRAME
PCORE1: CALL RECORD
        COPY P,Y
CORE1:  LDM RSP
        STI #LINKS
        JMP NEXT
; ---- INTO a: from machine code into the core
        MACRO INTO
        CONST P,\1
        JMP CORE1
        ENDM

        LOOSE
STEP4T: STA T
        LDA #4
        JMP STEPA
R_LEAP  = K2
        MACRO NATIVE            ; NATIVE r,a: the routine r in machine code, which begins at a, and comes back by its cells R_r. It gets T in A, and T = what it
        STI #@C_NATIV           ;   leaves in A. The core has instructions of its own for what it needs often; for all the rest there is this one.
        STI #R_\1               ; NATIVE POLL,a: to a, and not back. (R_POLL is a pair that nobody uses then)
        STI #>\2
        STI #<\2
        ENDM
        PLACE
C_NATIV:
        LDA M+
        CALL OPS2
        FIELD P,3
        STA K3
        LML K1,#$FE             ; the way back
        STI #>STEP4T
        STI #<STEP4T
        LDA T
        RET LEAP                ; a jump to where K2 and K3 say

; ============================================================
;  Going somewhere
; ============================================================
        MACRO GO                ; GO a
        STI #@C_GO
        STI #\1-PG
        ENDM
        PLACE
C_GO:   LDA M+
        JMP JUMP
        MACRO IFZ               ; IFZ a: if T is 0
        STI #@C_IFZ
        STI #\1-PG
        ENDM
        PLACE
C_IFZ:  LDA M+
        STA K1
        LDA T
        JNZ STEP2
JUMPK1: LDA K1
        JMP JUMP
        MACRO IFNZ              ; IFNZ a: if it is not
        STI #@C_IFNZ
        STI #\1-PG
        ENDM
        PLACE
C_IFNZ: LDA M+
        STA K1
        LDA T
        JZ  STEP2
        JMP JUMPK1
        MACRO IFNEG             ; IFNEG a: if its top bit is on
        STI #@C_IFNEG
        STI #\1-PG
        ENDM
        PLACE
C_IFNEG:
        LDA M+
        STA K1
        LDA T
        JNN STEP2
        JMP JUMPK1
        MACRO IFPOS             ; IFPOS a: if it is off
        STI #@C_IFPOS
        STI #\1-PG
        ENDM
        PLACE
C_IFPOS:
        LDA M+
        STA K1
        LDA T
        JN  STEP2
        JMP JUMPK1
        MACRO IFODD             ; IFODD a: if its lowest bit is on
        STI #@C_IFODD
        STI #\1-PG
        ENDM
        PLACE
C_IFODD:
        LDA M+
        STA K1
        LDA T
        SHR A
        JNC STEP2
        JMP JUMPK1
        MACRO IFEQ              ; IFEQ n,a: if T is n
        STI #@C_IFEQ
        STI #\1
        STI #\2-PG
        ENDM
        PLACE
C_IFEQ: LDA M+
        CALL OPS2
        LDA K1
        XOR T
        JNZ STEP3
JUMPK2: LDA K2
        JMP JUMP
        MACRO IFNE              ; IFNE n,a: if it is not
        STI #@C_IFNE
        STI #\1
        STI #\2-PG
        ENDM
        PLACE
C_IFNE: CALL OPS2/OPS2P
        LDA K1
        XOR T
        JZ  STEP3
        JMP JUMPK2
        MACRO IFLT              ; IFLT n,a: if T is less than n. (Neither has a sign)
        STI #@C_IFLT
        STI #\1
        STI #\2-PG
        ENDM
        PLACE
C_IFLT: LDA M+
        CALL OPS2
        LDA T
        SUB K1
        JNC STEP3
        JMP JUMPK2
        MACRO WSYM              ; WSYM s,a: if W is the symbol s, one of those that this program names. (All of these are in one page)
        STI #@C_WSYM
        STI #<\1
        STI #\2-PG
        ENDM
        PLACE
C_WSYM: CALL OPS2/OPS2P
        LDA W
        XOR K1
        JNZ STEP3
        LDA W+1
WSYM1:  XOR #>SYMS
        JNZ STEP3
        JMP JUMPK2
        MACRO YSYM              ; YSYM s,a: the same for Y
        STI #@C_YSYM
        STI #<\1
        STI #\2-PG
        ENDM
        PLACE
C_YSYM: CALL OPS2/OPS2P
        LDA Y
        XOR K1
        JNZ STEP3
        LDA Y+1
        JMP WSYM1
        MACRO DO                ; DO a: call the core's routine at a. BACK comes back. T stays as it is both times
        STI #@C_DO
        STI #<\1
        STI #>\1
        ENDM
        PLACE
C_DO:   LDA P
        PUSH RSP
        LDA P+1
        PUSH RSP
GOFAR1: FIELD P,1
        STA K1
        FIELD P,2
        STA P+1
        JMP JUMPK1
        MACRO GOFAR             ; GOFAR a: on at a, in any page
        STI #@C_GOFAR
        STI #<\1
        STI #>\1
        ENDM
        PLACE
C_GOFAR:
        JMP GOFAR1
        MACRO BACK
        STI #@C_BACK
        ENDM
        PLACE
C_BACK: POP RSP
        STA P+1
        POP RSP
        STA P
        JMP STEP3

; ============================================================
;  Cells. c and d are the numbers of cells
; ============================================================
        MACRO GET               ; GET c: T = c
        STI #@C_GET
        STI #\1
        ENDM
        PLACE
C_GET:  LML M+
        LMH #$FE
        LDA M+
        JMP STEP2T
        MACRO PUT               ; PUT c: c = T
        STI #@C_PUT
        STI #\1
        ENDM
        PLACE
C_PUT:  LDA M+
        STA K1
        LDA T
        LML K1
        STA M+
        JMP STEP2
        MACRO SETB              ; SETB c,n: c = n
        STI #@C_SETB
        STI #\1
        STI #\2
        ENDM
        PLACE
C_SETB: LDA M+
        CALL OPS2
        LML K1
        STA M+                  ; (A is still K2)
        JMP STEP3
        MACRO SYM               ; SYM d,s: the pair d = the symbol s, one of those that this program names
        STI #@C_SYM
        STI #\1
        STI #<\2
        ENDM
        PLACE
C_SYM:  CALL OPS2/OPS2P
        LML K1
        STA M+
        STI #>SYMS
        JMP STEP3
        MACRO INCB              ; INCB c: c = c + 1, and T too
        STI #@C_INCB
        STI #\1
        ENDM
        PLACE
C_INCB: LML M+
        LMH #$FE
        INC M+
        JMP STEP2T
        MACRO DECB              ; DECB c
        STI #@C_DECB
        STI #\1
        ENDM
        PLACE
C_DECB: LML M+
        LMH #$FE
        DEC M+
        JMP STEP2T
        MACRO ADDT              ; ADDT n: T = T + n
        STI #@C_ADDT
        STI #\1
        ENDM
        PLACE
C_ADDT: LDA M+
        ADD T
        JMP STEP2T
        MACRO ANDT              ; ANDT n: T = T and n
        STI #@C_ANDT
        STI #\1
        ENDM
        PLACE
C_ANDT: LDA M+
        AND T
        JMP STEP2T
        MACRO ADDC              ; ADDC c: T = T + c
        STI #@C_ADDC
        STI #\1
        ENDM
        PLACE
C_ADDC: LML M+
        LMH #$FE
        LDA M+
        ADD T
        JMP STEP2T
        MACRO ANDC              ; ANDC c: T = T and c
        STI #@C_ANDC
        STI #\1
        ENDM
        PLACE
C_ANDC: LML M+
        LMH #$FE
        LDA M+
        AND T
        JMP STEP2T
        MACRO SUBC              ; SUBC c: T = T - c
        STI #@C_SUBC
        STI #\1
        ENDM
        PLACE
C_SUBC: LML M+
        LMH #$FE
        LDA M+
        STA K1
        LDA T
        SUB K1
        JMP STEP2T
        MACRO MOV               ; MOV d,c: the pair d = the pair c
        STI #@C_MOV
        STI #\1
        STI #\2
        ENDM
        PLACE
C_MOV:  LDA M+
        CALL OPS2
        LML K2
        LDA M+
        LML K1
        STA M+
        INC K1
        INC K2
        LML K2
        LDA M+
        LML K1
        STA M+
        JMP STEP3
        MACRO ADDW              ; ADDW c,n: the pair c = c + n. n is -128 to 127
        STI #@C_ADDW
        STI #\1
        STI #\2
        ENDM
        PLACE
C_ADDW: LDA M+
        CALL OPS2
        JN  ADDW1
        LML K1
        ADDS M+
        LDA #0
        ADCS M+
        JMP STEP3
        LOOSE
ADDW1:  LML K1
        ADDS M+
        LDA #$FF
        ADCS M+
        JMP STEP3
        MACRO ADDWT             ; ADDWT c: the pair c = c + T
        STI #@C_ADDWT
        STI #\1
        ENDM
        PLACE
C_ADDWT:
        LDA M+
        STA K1
        LDA T
        LML K1
        ADDS M+
        LDA #0
        ADCS M+
        JMP STEP2
        MACRO SAME              ; SAME c,d: T = 0 if the two pairs are the same
        STI #@C_SAME
        STI #\1
        STI #\2
        ENDM
        PLACE
C_SAME: CALL PAIRS_
        LDA K3
        XOR KP
        STA T
        LDA K1
        XOR KP+1
        ORS T
        JMP STEP3
        MACRO LESSW             ; LESSW c,d: T = 1 if the pair c is less than the pair d, and 0 if not
        STI #@C_LESSW
        STI #\1
        STI #\2
        ENDM
        PLACE
C_LESSW:
        CALL PAIRS_
        LDA K3
        SUB KP
        LDA K1
        SBB KP+1
        LDA #0
        ADC #0
        JMP STEP3T
        LOOSE
PAIRS_: CALL OPS2/OPS2P               ; K3 and K1 = the first pair, and KP = the second
        LML K2
        LDA M+
        STA KP
        INC K2
        LML K2
        LDA M+
        STA KP+1
        LML K1
        LDA M+
        STA K3
        INC K1
        LML K1
        LDA M+
        STA K1
        RET PAIRS_

; ============================================================
;  Memory. What is read or written at once always lies in one page
; ============================================================
        MACRO FETCH             ; FETCH d,c: the pair d = the word at the address c. T = its high half
        STI #@C_FETCH
        STI #\1
        STI #\2
        ENDM
        PLACE
C_FETCH:
        LDA #0
        JMP FETCH1
        MACRO FETCH2            ; FETCH2 d,c: the word at c + 2: a clause's next one, a symbol's name
        STI #@C_FETCH2
        STI #\1
        STI #\2
        ENDM
        PLACE
C_FETCH2:
        LDA #2
FETCH1: STA K3
        CALL OPS2/OPS2P
        CALL POINT
        STA K3
        LDA KP
        ADD #1
        LML K2
        LMP
        LDA M+
        STA T
        LML K1
        INM
        STA M+
        LDA K3
        LML K1
        STA M+
        JMP STEP3
        LOOSE
POINT:  LML K2                  ; A = the byte at the address in the pair K2, and K3. Afterwards K2 is that pair's high half
        LDA M+
        ADD K3
        STA KP
        INC K2
        LDA KP
        LML K2
        LMP
        LDA M+
        RET POINT
        MACRO STORE             ; STORE c,d: the word at the address c = the pair d
        STI #@C_STORE
        STI #\1
        STI #\2
        ENDM
        PLACE
C_STORE:
        CALL PAIRS_             ; (K3 and K1: the address)
        LDA K1
        LML K3,#>SCR
        STA M+
        STA M+
        LDA KP
        LML K3,#>SCR
        LMH M+
        STA M+
        LDA KP+1
        LML K3,#>SCR
        INM
        LMH M+
        STA M+
        JMP STEP3
        MACRO BYTE              ; BYTE c,n: T = the byte at the address c, and n
        STI #@C_BYTE
        STI #\1
        STI #\2
        ENDM
        PLACE
C_BYTE: CALL OPS2/OPS2P                ; (A is K2)
        STA K3
        LDA K1
        STA K2
        CALL POINT
        JMP STEP3T
        MACRO SETBYTE           ; SETBYTE c,n: the byte at the address c, and n, = T
        STI #@C_SETBYT
        STI #\1
        STI #\2
        ENDM
        PLACE
C_SETBYT:
        CALL OPS2/OPS2P
        LML K1
        LDA M+
        ADD K2
        STA K3
        INC K1
        LML K1
        LDA M+
PUTPG:  LML K3,#>SCR            ; the byte K3 of the page A = T
        STA M+
        LDA T
        LML K3,#>SCR
        LMH M+
        STA M+
        JMP STEP3
        MACRO FROM              ; FROM c,p: T = the byte of the page p that the cell c says
        STI #@C_FROM
        STI #\1
        STI #>\2
        ENDM
        PLACE
C_FROM: CALL OPS2/OPS2P
        LML K1
        LDA M+
        LDM K2
        LMP
        LDA M+
        JMP STEP3T
        MACRO TO                ; TO c,p: that byte = T
        STI #@C_TO
        STI #\1
        STI #>\2
        ENDM
        PLACE
C_TO:   CALL OPS2/OPS2P
        LML K1
        LDA M+
        STA K3
        LDA K2
        JMP PUTPG
        MACRO COPYB             ; COPYB: N bytes from S on go to Y and up. Both are after the last one then. (0 is 256)
        STI #@C_COPYB
        ENDM
        PLACE
C_COPYB:
        LDA Y+1
        LML Y,#>SCR
        STA M+
        LDA S+
        LMP
        LDA M+
        LML Y,#>SCR
        LMH M+
        STA M+
        INC S
        JNZ COPYB1
        INC S+1
COPYB1: INC Y
        JNZ COPYB2
        INC Y+1
COPYB2: DEC N
        JNZ C_COPYB
        JMP STEP1

; ============================================================
;  A row that is being made. While PASS is 0 nothing is put into it
; ============================================================
        MACRO ROWI              ; ROWI i: the instruction i
        STI #@C_ROWI
        STI #@\1
        ENDM
        PLACE
C_ROWI: LDA M+
        CALL PUTR,STEP2
        MACRO ROWT              ; ROWT: the byte T
        STI #@C_ROWT
        ENDM
        PLACE
C_ROWT: LDA T
        CALL PUTR,STEP1
        MACRO ROWW              ; ROWW c: the pair c
        STI #@C_ROWW
        STI #\1
        ENDM
        PLACE
C_ROWW: LDA M+
        STA K2
        LML K2
        LDA M+
        CALL PUTR
        INC K2
        LML K2
        LDA M+
        CALL PUTR,STEP2
        LOOSE
PUTR:   STA K1
        LDA PASS
        JZ  PUTR1
        LDA K1
        LML RP,#>ROWB
        STA M+
        INC RP
PUTR1:  LDA K1
        RET PUTR

; ============================================================
;  Predicates
; ============================================================
        MACRO ARG1              ; ARG1 to ARG4: W = that argument, looked up. T = 0: a variable. T is $80 and more: something with parts
        STI #@C_ARG1
        ENDM
        PLACE
C_ARG1: CALL DEREF/ARG1,STEP1
        MACRO ARG2
        STI #@C_ARG2
        ENDM
        PLACE
C_ARG2: CALL DEREF/ARG2,STEP1
        MACRO PUTARG            ; PUTARG n: argument n = W
        STI #@C_PUTARG
        STI #\1+\1-2
        ENDM
        PLACE
C_PUTARG:
        LDA M+
        STA K1
        LDA W
        LML K1,#>ARGS
        STA M+
        INC K1
        LDA W+1
        LML K1,#>ARGS
        STA M+
        JMP STEP2
        MACRO ARGX              ; ARGX n: X = argument n, as it is
        STI #@C_ARGX
        STI #\1+\1-2
        ENDM
        PLACE
C_ARGX: LDA M+
        CALL ARGX,STEP2
        MACRO IS                ; IS n: W is made equal to argument n. If that cannot be, the predicate fails
        STI #@C_IS
        STI #\1+\1-2
        ENDM
        PLACE
C_IS:   LDA M+
        CALL ARGX
        CALL UNIFY
        JNZ FAIL
        JMP STEP2
        MACRO ANS               ; ANS n: the same, and then the predicate is true
        STI #@C_ANS
        STI #\1+\1-2
        ENDM
        PLACE
C_ANS:  LDA M+
        CALL ARGX
MATCH1: CALL UNIFY
        JNZ FAIL
        JMP PROCEED
        MACRO OK                ; OK: it is true
        STI #@C_OK
        ENDM
        PLACE
C_OK:   JMP PROCEED
        MACRO FAILS             ; FAILS: it is not
        STI #@I_FAIL
        ENDM
        MACRO WRONG             ; WRONG n: the error n: see $e in LIBRARY.PL
        STI #@C_WRONG
        STI #\1
        ENDM
        PLACE
C_WRONG:
        LDA M+
        JMP ERR
        MACRO SYNTAX            ; SYNTAX n: the same for what is wrong with the text: first the rest of it is passed over
        STI #@C_SYNTAX
        STI #\1
        ENDM
        PLACE
C_SYNTAX:
        LDA M+
        STA T
        INTO SYNERR
        MACRO SOLVE             ; SOLVE: the term W is called now
        STI #@C_SOLVE
        ENDM
        PLACE
C_SOLVE:
        CALL GETGOAL,CALLF1
        LOOSE
CALLF1: LDM NLIVE
        STI #$FF
        JMP GOF
        MACRO AFTER             ; AFTER r: when what is called next is true, the short row r is done, with W in its slot 0
        STI #@C_AFTER
        STI #<\1
        ENDM
        PLACE
C_AFTER:
        LDA M+
        STA K2
        COPY KP,P
        LDA K2
        STA P
        LDM P+1
        STI #>CORE
        LDA W
        LML #0,#>SLOTLO
        STA M+
        LDA W+1
        LML #0,#>SLOTHI
        STA M+
        LDM NLIVE
        STI #1
        CALL FRAME
        COPY P,KP
        JMP STEP2
        MACRO BUILD             ; BUILD: the row in the block X becomes a term again: it goes into the word at S
        STI #@C_BUILD
        ENDM
        PLACE
C_BUILD:
        COPY ROWP,P
        LDA X
        ADD #6
        STA P
        LDA X+1
        STA P+1
        LDM MODE
        STI #$80
        JMP NEXT
        PLACE
I_NOP:  LDA #1                  ; (nothing: it makes a row's length even)
        JMP STEPA
        PLACE
I_STOP: COPY P,ROWP             ; such a row ends with this
        JMP STEP1
        MACRO ROWON             ; ROWON: on with the row that clause/2 is reading
        STI #@C_ROWON
        ENDM
        PLACE
C_ROWON:
        COPY P,ROWP
        JMP OK1

; ============================================================
;  Routines in machine code. T = what they leave in A
; ============================================================
        MACRO DEREF             ; W = what W leads to. T as in ARG1
        STI #@C_DEREF
        ENDM
        PLACE
C_DEREF:
        CALL DEREF,STEP1
        MACRO RANK              ; T = 0 a variable, 1 a number, 2 an atom, 3 with parts: then Y = the functor, and S = where the parts are
        STI #@C_RANK
        ENDM
        PLACE
C_RANK: CALL RANK,STEP1
        MACRO FUNCT             ; W is something that can be called: GOAL = its functor, N = how many arguments, Y = where they are
        STI #@C_FUNCT
        ENDM
        PLACE
C_FUNCT:
        CALL FUNCT,STEP1
        MACRO GETS              ; W = the word at S, looked up, and S moves on. T as in ARG1
        STI #@C_GETS
        ENDM
        PLACE
C_GETS: CALL GETS
        CALL DEREF,STEP1
        MACRO TOPW              ; W = what will be at the top of the heap, as something with parts
        STI #@C_TOPW
        ENDM
        PLACE
C_TOPW: CALL TOPW,STEP1
        MACRO NEWST             ; the functor Y goes there. X = where its parts go
        STI #@C_NEWST
        ENDM
        PLACE
C_NEWST:
        CALL NEWST,STEP1
        MACRO NEWVAR            ; W = a new variable
        STI #@C_NEWVAR
        ENDM
        PLACE
C_NEWVAR:
        CALL NEWVAR,STEP1
        MACRO BUMP2             ; the heap has another word
        STI #@C_BUMP2
        ENDM
        PLACE
C_BUMP2:
        LDA #2
        CALL BUMP,STEP1
        MACRO TRY               ; TRY a: a choice point. Coming back there, everything is as it is now, and the core goes on at a, which has to be in page 0
        STI #@C_TRY
        STI #<\1-6
        ENDM
        PLACE
C_TRY:  LDA M+                  ; (RUN adds 6, for a clause has a header)
        LDM ALT
        STA M+
        STI #>CORE
        CALL PUSHCP,STEP2
        MACRO CUTS              ; !
        STI #@C_CUTS
        ENDM
        PLACE
C_CUTS: CALL CUT,STEP1
        MACRO VALUE             ; R0 to R3 = the number W
        STI #@C_VALUE
        ENDM
        PLACE
C_VALUE:
        CALL VALUE,STEP1
        MACRO MKNUM             ; W = the number R0 to R3
        STI #@C_MKNUM
        ENDM
        PLACE
C_MKNUM:
        CALL MKNUM,STEP1
        MACRO NUMT              ; W = the number T
        STI #@C_NUMT
        ENDM
        PLACE
C_NUMT: LDA T
        STA W
        LDM W+1
        STI #$40
        JMP STEP1
        MACRO NEGR              ; R changes its sign
        STI #@C_NEGR
        ENDM
        PLACE
C_NEGR: LDM S
        STI #R0
        CALL NEGATE,STEP1
        MACRO INT8              ; T = the number W, which has to be 0 to 255
        STI #@C_INT8
        ENDM
        PLACE
C_INT8: LDA W+1
        XOR #$40
        JNZ E_INT
        LDA W
        JMP STEP1
        MACRO ISATOM            ; W has to be an atom
        STI #@C_ISATOM
        ENDM
        PLACE
C_ISATOM:
        LDA W+1
        SUB #$40
        JNC E_ATOM
        JMP STEP1
        MACRO ARITY             ; T = how many arguments F has
        STI #@C_ARITY
        ENDM
        PLACE
C_ARITY:
        CALL ARITY,STEP1
        MACRO PLACEOF           ; T = the place where a call of F goes
        STI #@C_PLACEO
        ENDM
        PLACE
C_PLACEO:
        LDA F
        OR  #5
        LDM F+1
        LMP
        LDA M+
        JMP STEP1
        MACRO RECORD            ; Y = the record of the predicate F
        STI #@C_RECORD
        ENDM
        PLACE
C_RECORD:
        CALL RECORD,STEP1
        MACRO NUMX              ; W = the number of the block X: half its address
        STI #@C_NUMX
        ENDM
        PLACE
C_NUMX: LDA X+1
        ADD #0
        SHR A
        OR  #$40
        STA W+1
        LDA X
        SHR A
        STA W
        JMP STEP1
        MACRO XREF              ; X = the block with the number W
        STI #@C_XREF
        ENDM
        PLACE
C_XREF: LDA W
        ADD A
        STA X
        LDA W+1
        AND #$3F
        ADC A
        STA X+1
        JMP STEP1
        MACRO GETCH             ; T = CH = the next character of the text. 0: it is at its end
        STI #@C_GETCH
        ENDM
        PLACE
C_GETCH:
        CALL GETCH
        JNZ STEP1
        LDA SMODE
        JNZ GETCHE
        LDA P                   ; a new line is wanted from the keyboard. This becomes DO K_RDL, and BACK comes back to this same GETCH: it goes 3 bytes on
        SUB #3
        PUSH RSP
        LDA P+1
        PUSH RSP
        LDM P
        STI #<K_RDL
        STI #>K_RDL
        JMP NEXT
        LOOSE
GETCHE: LDA #0
        JMP STEP1
        MACRO FINDOP            ; OPR = the line of the atom TV in the table of operators, if it is one of the same kind as OPT. T = 0: it is not
        STI #@C_FINDOP
        ENDM
        PLACE
C_FINDOP:
        CALL FINDOP,STEP1
        MACRO KIND              ; T = what kind of character T is
        STI #@C_KIND
        ENDM
        PLACE
C_KIND: LDA T
        CALL KIND,STEP1
        MACRO PUTC              ; the character T goes to the screen, or to the file. 10 is a new line
        STI #@C_PUTC
        ENDM
        PLACE
C_PUTC: LDA T
        CALL PUTC,STEP1
        MACRO SAY               ; SAY c: the character c
        STI #@C_SAY
        STI #\1
        ENDM
        PLACE
C_SAY:  LDA M+
        CALL EMIT,STEP2
