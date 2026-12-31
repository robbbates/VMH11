; ============================================================
;  The short instructions
;
;  Machine code is quick and long. To call a routine takes 6 bytes of it, and to copy one row number to another takes 8. So what need not be quick, which is nearly
;  all that a key does, is not written in it but in the instructions here, of one to four bytes: see keys.asm, view.asm and files.asm. (Prolog's ROM
;  does the same, in prolog-ops.asm.) They are data, so they are packed in the ROM with the texts, and power-on unpacks them into RAM.
;
;  IP points at the instruction. Its first byte is the one that DISP jumps to its machine code by, and MAR is at the next one then.
;
;       W       is their A, but it has 16 bits, for a row number does not fit in 8. What takes one cell or one byte leaves W's high half 0
;       a jump  is one byte: how far it is, and 128 more. So it goes 128 bytes back or 127 on, and the assembler stops if it is more
;       NAT     calls a routine in machine code. It gets W's low half in A, and W = what it leaves in A
;       DO, OK  call a routine that is written in these, and come back
;
;  Each stands here as a macro, which stores its bytes, and its machine code. One takes some 40 steps: 180,000 a second.
; ============================================================
; ---- machine code comes here when nothing is left to do: the program of the keys starts from its top
        LOOSE
MAIN:   STC IPL,#<PMAIN,#>PMAIN
NEXT:   LDA IPL
        LDM IPH
        WAYS C_*
        LMPD
; ---- W = the byte in A, and on to the next instruction
        LOOSE
SETW1:  STA W                   ; (this one was one byte long)
        LDA #0
        STA W+1
NEXT1:  LDA #1
NEXTA:  ADDS IPL
        JNC NEXT
        INC IPH
        JMP NEXT
        LOOSE
SETW:   STA W                   ; (and this one two)
        LDA #0
SETWH:  STA W+1
NEXT2:  LDA #2
        JMP NEXTA
; ---- jump: the byte that says how far is in OPA. All that goes round and round comes by here, so here is a look at the keys
        LOOSE
JUMP:   CALL POLL
        LDA OPA
        XOR #$80
        JNN NEXTA
        ADDS IPL
        JC  NEXT
        DEC IPH
        JMP NEXT
; ---- A = the next byte, and IP is there
        LOOSE
NEXTBY: INC IPL
        JNZ NEXTB1
        INC IPH
NEXTB1: LDA IPL
        LDM IPH
        LMPA
        RET NEXTBY

; ============================================================
;  W, cells and memory
; ============================================================
        MACRO LD                ; LD c: W = the cell c
        STI #@C_LD
        STI #\1
        ENDM
        PLACE
C_LD:   LDA M+
        STA YI
        LML YI
        LDA M+
        JMP SETW
        MACRO LDD               ; LDD c: W = the two cells c and c+1
        STI #@C_LDD
        STI #\1
        ENDM
        PLACE
C_LDD:  LDA M+
        STA YI
        LML YI
        LDA M+
        STA W
        INC YI
        LML YI
        LDA M+
        JMP SETWH
        MACRO LDN               ; LDN n: W = n
        STI #@C_LDN
        STI #\1
        ENDM
        PLACE
C_LDN:  LDA M+
        JMP SETW
        MACRO HI                ; HI n: only W's high half = n. So LD c and HI p make the address of byte c in page p
        STI #@C_HI
        STI #\1
        ENDM
        PLACE
C_HI:   LDA M+
        JMP SETWH
        MACRO LDNN              ; LDNN n: W = n, of 16 bits
        LDN <\1
        HI  >\1
        ENDM
        MACRO BYTE              ; W = the byte that W points at
        STI #@C_BYTE
        ENDM
        PLACE
C_BYTE: LDA W
        LDM W+1
        LMPA
        JMP SETW1
        MACRO ST                ; ST c: the cell c = W's low half
        STI #@C_ST
        STI #\1
        ENDM
        PLACE
C_ST:   LDA M+
        STA YI
        LDA W
        LML YI
        STA M+
        JMP NEXT2
        MACRO STD               ; STD c: the cells c and c+1 = W
        STI #@C_STD
        STI #\1
        ENDM
        PLACE
C_STD:  LDA M+
        STA YI
        LDA W
        LML YI
        STA M+
        INC YI
        LDA W+1
        LML YI
        STA M+
        JMP NEXT2
        MACRO PUTB              ; PUTB c: the byte that the cells c and c+1 point at = W's low half. (How: see PUT)
        STI #@C_PUTB
        STI #\1
        ENDM
        PLACE
C_PUTB: LDA M+
        STA YI
        LML YI
        LDA M+
        STA OPA
        INC YI
        LML YI
        LDA M+
        LML OPA,#PARK
        STA M+
        LDA W
        LML OPA,#PARK
        LMH M+
        STA M+
        JMP NEXT2
        MACRO SET               ; SET c,n: the cell c = n
        LDN \2
        ST  \1
        ENDM
        MACRO SETD              ; SETD c,n: the two cells
        LDNN \2
        STD \1
        ENDM
        MACRO MOV               ; MOV c,d: the cell c = the cell d
        LD  \2
        ST  \1
        ENDM
        MACRO MOVD              ; MOVD c,d: two cells
        LDD \2
        STD \1
        ENDM

; ============================================================
;  Sums
; ============================================================
        MACRO ADDN              ; ADDN n: W = W + n
        STI #@C_ADDN
        STI #\1
        ENDM
        PLACE
C_ADDN: LDA M+
ADDN1:  ADDS W
        JNC NEXT2
        INC W+1
        JMP NEXT2
        MACRO SUBN              ; SUBN n: W = W - n. (n from 1 up. To take n away is to add 256 less n, and to take 256 away)
        STI #@C_SUBN
        STI #TENTHS-\1
        ENDM
        PLACE
C_SUBN: LDA M+
        ADDS W
        JC  NEXT2
        DEC W+1
        JMP NEXT2
        MACRO PLUS              ; PLUS c: W = W + the cell c
        STI #@C_PLUS
        STI #\1
        ENDM
        PLACE
C_PLUS: LDA M+
        STA YI
        LML YI
        LDA M+
        JMP ADDN1
        MACRO PLUSD             ; PLUSD c: W = W + the cells c and c+1
        STI #@C_PLUSD
        STI #\1
        ENDM
        PLACE
C_PLUSD:
        LDA M+
        STA YI
        LML YI
        LDA M+
        ADDS W
        INC YI                  ; (that and LML leave the carry alone)
        LML YI
        LDA M+
        ADCS W+1
        JMP NEXT2
        MACRO FROM              ; FROM c: W = the cell c - W. (So LD a, FROM b is b - a: below 0 if b is less)
        STI #@C_FROM
        STI #\1
        ENDM
        PLACE
C_FROM: LDA M+
        STA YI
        LML YI
        LDA M+
        SUB W
        STA W
        LDA #0
FROM1:  SBB W+1
        JMP SETWH
        MACRO FROMD             ; FROMD c: W = the cells c and c+1 - W
        STI #@C_FROMD
        STI #\1
        ENDM
        PLACE
C_FROMD:
        LDA M+
        STA YI
        LML YI
        LDA M+
        SUB W
        STA W
        INC YI
        LML YI
        LDA M+
        JMP FROM1
        MACRO HALVE             ; W = W / 2
        STI #@C_HALVE
        ENDM
        PLACE
C_HALVE:
        LDA W+1
        ADD #0                  ; (so the carry is 0)
        SHR A
        STA W+1
        LDA W
        SHR A
        STA W
        JMP NEXT1
        MACRO ANDN              ; ANDN n: only the bits that n has too
        STI #@C_ANDN
        STI #\1
        ENDM
        PLACE
C_ANDN: LDA M+
        AND W
        JMP SETW
        MACRO INCR              ; INCR c: the cell c + 1. W has it too
        STI #@C_INCR
        STI #\1
        ENDM
        PLACE
C_INCR: LDA M+
        STA YI
        LML YI
        INC M+
        JMP SETW
        MACRO DECR              ; DECR c: the cell c - 1, and W
        STI #@C_DECR
        STI #\1
        ENDM
        PLACE
C_DECR: LDA M+
        STA YI
        LML YI
        DEC M+
        JMP SETW
        MACRO INCD              ; INCD c: the cells c and c+1, and 1 more. W stays
        STI #@C_INCD
        STI #\1
        ENDM
        PLACE
C_INCD: LDA M+
        STA YI
        LML YI
        INC M+
        JNZ NEXT2
        INC M+
        JMP NEXT2

; ============================================================
;  Going somewhere
; ============================================================
        MACRO GO                ; GO a
        STI #@C_GO
        STI #\1-HERE+128
        ENDM
        PLACE
C_GO:   LDA M+
        STA OPA
        JMP JUMP
        MACRO IFZ               ; IFZ a: if W is 0
        STI #@C_IFZ
        STI #\1-HERE+128
        ENDM
        PLACE
C_IFZ:  LDA M+
        STA OPA
        LDA W
        OR  W+1
        JZ  JUMP
        JMP NEXT2
        MACRO IFNZ              ; IFNZ a: if it is not
        STI #@C_IFNZ
        STI #\1-HERE+128
        ENDM
        PLACE
C_IFNZ: LDA M+
        STA OPA
        LDA W
        OR  W+1
        JNZ JUMP
        JMP NEXT2
        MACRO IFNEG             ; IFNEG a: if W is below 0
        STI #@C_IFNEG
        STI #\1-HERE+128
        ENDM
        PLACE
C_IFNEG:
        LDA M+
        STA OPA
        LDA W+1
        JN  JUMP
        JMP NEXT2
        MACRO IFPOS             ; IFPOS a: if it is not
        STI #@C_IFPOS
        STI #\1-HERE+128
        ENDM
        PLACE
C_IFPOS:
        LDA M+
        STA OPA
        LDA W+1
        JNN JUMP
        JMP NEXT2
        MACRO IFIS              ; IFIS n,a: if W's low half is n. (It is two instructions: if it is not n, the first one jumps over the GO)
        STI #@C_IFIS
        STI #\1
        STI #@C_GO
        STI #\2-HERE+126
        ENDM
        PLACE
C_IFIS: LDA M+
        XOR W
        JZ  NEXT2
        LDA #4
        JMP NEXTA
        MACRO IFNOT             ; IFNOT n,a: if it is not n
        STI #@C_IFNOT
        STI #\1
        STI #@C_GO
        STI #\2-HERE+126
        ENDM
        PLACE
C_IFNOT:
        LDA M+
        XOR W
        JNZ NEXT2
        LDA #4
        JMP NEXTA
        MACRO LEAP              ; go to where W says
        STI #@C_LEAP
        ENDM
        PLACE
C_LEAP: LDA W
        STA IPL
        LDA W+1
        STA IPH
        JMP NEXT
        MACRO FAR               ; FAR a: a jump to anywhere
        LDNN \1
        LEAP
        ENDM
        MACRO DO                ; DO a: call the routine at a. It gets W, and W comes back from it. The way back goes on a stack, in two pages: SP counts them
        STI #@C_DO
        STI #<\1
        STI #>\1
        ENDM
        PLACE
C_DO:   CALL NEXTBY
        STA OPA
        CALL NEXTBY
        STA YI
        LDA IPL
        LML SP,#FLD
        STA M+
        LDA IPH
        LML SP,#>SDNAME
        STA M+
        INC SP
        LDA OPA
        STA IPL
        LDA YI
        STA IPH
        JMP NEXT
        MACRO OK                ; and back
        STI #@C_OK
        ENDM
        PLACE
C_OK:   DEC SP
        LML SP,#FLD
        LDA M+
        STA IPL
        LML SP,#>SDNAME
        LDA M+
        STA IPH
        JMP NEXT1
        MACRO NAT               ; NAT r: call the routine r, which is machine code. It comes back by its cells R_r
        STI #@C_NAT
        STI #R_\1
        STI #>\1
        STI #<\1
        ENDM
        MACRO NATAT             ; NATAT r,a: the same, but it begins at a
        STI #@C_NAT
        STI #R_\1
        STI #>\2
        STI #<\2
        ENDM
R_NOWAY = $0E                   ; (XI and YI)
        MACRO CODEAT            ; CODEAT a: on with the machine code at a, and not back. (NAT writes a way back that nobody uses, over two cells that are free)
        NATAT NOWAY,\1
        ENDM
        MACRO ANSWER            ; the end of a function: its value is V
        STI #@C_ANSW
        ENDM
        PLACE
C_NAT:  CALL NEXTBY
        STA OPA
        CALL NEXTBY
        STA R_LEAPS
        CALL NEXTBY
        STA R_LEAPS+1
        LML OPA,#$FE
        STI #>SETW1             ; (IP is at the last byte now: so from here on it is as if that were an instruction of one byte)
        STI #<SETW1
        LDA W
        RET LEAPS               ; a jump to where those two cells say
        PLACE
C_ANSW: JMP FNEND
