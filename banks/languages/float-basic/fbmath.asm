; ============================================================
;  The decimal numbers of ROM bank 2's BASIC (fbasic.asm INCLUDEs this file). A piece
;  that is LOOSE may stand anywhere: fbasic.asm says which pieces are, and why.
; ============================================================
;
; A number is four bytes, L H X E, kept in four cells: T is TL TH TX TE, and W is WL WH WX WE.
;
; If E is 0 the number is WHOLE: H and L are a number from -32768 to 32767, the same 16 bits
; as in ROM bank 1's BASIC, and X means nothing. Most numbers in most programs are whole, and
; fbasic.asm does + - * and the comparisons of two whole numbers itself, the short way.
;
; If E is not 0 the number is DECIMAL: it has a fraction, or is too big to be whole. It is
; the form that Microsoft's BASICs of the 1970s used:
;
;     value = +- 0.1mmm mmmm mmmm mmmm mmmm mmmm (binary) x 2^(E-128)
;
; The 24 bits after the point are the MANTISSA. The first of them is always 1, so it is not
; kept: in its place, bit 7 of X is the sign, 0 for + and 1 for -. The other 23 are bits 6-0
; of X, then H, then L. So 1 is E=129, X=$00, H=$00, L=$00 (0.1 binary is a half, times 2^1),
; 10 is E=132 X=$20 (0.101 binary is 5/8, times 2^4), and -0.75 is E=128 X=$C0 (0.11 binary).
; The biggest number is just under 2^127, about 1.7E38, and the smallest above 0 is 2^-128,
; about 2.9E-39. Nought is always whole: no decimal number is 0.
;
; Each sum's answer is the decimal number nearest to the exact answer, and if two are as near,
; the one whose last bit is 0: "round to nearest, ties to even", as in IEEE 754. Then a
; sum of numbers whose answer can be written in 24 bits is always exactly right.
;
; How a sum is done. The two numbers are first UNPACKED into a roomier form, where each
; part has its own cell: FA for W and FB for T.
;
;     FAS        the sign: $00 or $80
;     FAE FAEH   the exponent E, in 16 bits: a sum can take it out of 1 to 255 for a while
;     FA2 FA1 FA0  the 24 bits of the mantissa, with its first 1 put back: FA2 is $80 up
;     FAG        8 more bits after FA0, the GUARD byte. Only a sum's answer has these
;     FAK        not 0 if any bit after the guard byte is 1 (the STICKY bit)
;
; A whole number unpacks into the same form: -6 is FAS=$80, mantissa $C00000 (0.11 binary),
; FAE=131 (0.75 x 2^3). Then the sum is worked in FA, and FPACK puts FA's answer into T:
; it moves the mantissa until FA2 is $80 up again, ROUNDS it to 24 bits by its guard byte
; and sticky bit, and packs it into L H X E. An answer too big is the error ?OV; one too
; small to be told from 0 is 0.
;
; Why the guard byte and the sticky bit are enough to round right: the answer is to be
; rounded up if what is after its 24 bits is more than half of its last bit, kept if it is
; less, and made even if it is just half. The guard byte's top bit says whether it is half
; or more. Its other bits, and the sticky bit, only have to say whether there is anything at
; all after that half: "more than half" is the top bit with any other bit beside it.

; The cells. (TL TH WL WH and D are registers, named in fbasic.asm.)
TX      = $37           ; T's X and E
TE      = $38
WX      = $39           ; W's X and E
WE      = $3A
D3      = $3B           ; scratch: the tentative remainder of a division, and others
D4      = $3C
FAS     = $57           ; FA: see above
FAE     = $58
FAEH    = $59
FA2     = $5A           ; (FA2, FA1, FA0, FAG and FAK must stay in this order: FDIV
FA1     = $5B           ;   stores the bytes of its answer one after another)
FA0     = $5C
FAG     = $5D
FAK     = $5E
FBS     = $5F           ; FB: the same for T. Its exponent is one byte, for an unpacked
FBE     = $60           ;   number's is 1 to 255, and it only takes part in a sum
FB2     = $61
FB1     = $62
FB0     = $63
FBG     = $80
FBK     = $81
P0      = $82           ; P: a product's top half (P3 P4 P5), or a division's remainder (P0-P3)
P1      = $83
P2      = $84
P3      = $85
P4      = $86
P5      = $87
MA      = $88           ; M: a 32-bit whole number, MA lowest: reading builds the digits up in it,
MB      = $89           ;   and printing takes them out of it
ML      = $8A
MH      = $8B
FCNT    = $8C           ; a count, or a pointer
DEXP    = $8D           ; reading: the power of ten that M is to be multiplied by
DCNT    = $8E           ; reading: digits taken into M
BI      = $8F           ; a count, an index
NTX     = $90           ; $90 to $9B: the text of a number being printed. It ends at BUFEND
BUFEND  = $9C
RSG     = $9D           ; reading: a sign
BJ      = $9E           ; an index into the powers of ten, or the constants,
PG      = $9F           ;   and the page of the one or the other. (These two stay together: see KW)

TENS    = $5700         ; the powers of ten, 10^0 to 10^38, as decimal numbers: their L bytes at
                        ;   TENS, H at TENS+$40, X at TENS+$80 and E at TENS+$C0. START makes them

; Four macros move a cell by one bit. LDA leaves MAR on the cell that it names, so the instruction
; after it can work on that same cell as M+, which is a byte and a step less than naming it again.
        MACRO SHL               ; \1 up one bit: 0 comes in at the bottom, and the top bit is the carry
        LDA \1
        ADDS M+                 ; (the cell = A + the cell, and both are \1)
        ENDM
        MACRO ROL               ; the same, but the carry comes in at the bottom: for the next byte up
        LDA \1
        ADCS M+
        ENDM
        MACRO ROR               ; \1 down one bit: the carry comes in at the top, and the lowest bit is
        LDA \1                  ;   the carry
        SHR A
        STA M+
        ENDM
        MACRO SHR0              ; the same, but 0 comes in at the top
        LDA \1
        ADD #0                  ; (it clears the carry)
        SHR A
        STA M+
        ENDM

; ---- unpack W into FA ----
UNPW:   STC FAG,#0,#0
        LDA WE
        JZ  UNPW1
        STA FAE         ; a decimal number: put its first 1 back
        STC FAEH,#0
        LDA WX
        AND #$80
        STA FAS
        LDA WX
        OR  #$80
        STA FA2
        LDA WH
        STA FA1
        LDA WL
        STA FA0
        RET UNPW
UNPW1:  STC FAEH,#0     ; a whole number: its size first,
        LDA WH
        AND #$80
        STA FAS
        JZ  UNPW2
        LDA #0          ;   which is 0 - W if it is less than 0 (-32768 gives 32768: $8000)
        SUB WL
        STA FA0
        LDA #0
        SBB WH
        STA FA1
        JMP UNPW3
UNPW2:  LDA WL
        STA FA0
        LDA WH
        STA FA1
UNPW3:  LDA FA1         ; FA1:FA0 is the size. Put its top byte into FA2:
        JNZ UNPW4
        LDA FA0
        JZ  UNPW8       ; (it is 0)
        STA FA2         ; below 256: it is the one byte. Then FA2 x 2^8 is the number,
        STC FA1,#0,#0   ;   so 0.FA2 x 2^8, and E is 128+8
        STC FAE,#136
        JMP UNPW5
UNPW4:  STA FA2         ; 256 up: FA2 FA1 x 2^16 is the number
        LDA FA0
        STA FA1
        STC FA0,#0
        STC FAE,#144
UNPW5:  LDA FA2         ; then shift it up until its first bit is 1
        JN  UNPW7
        SHL FA1
        ROL FA2
        DEC FAE
        JMP UNPW5
        LOOSE
UNPW7:  RET UNPW
        LOOSE
UNPW8:  STC FA2,#0,#0   ; 0: exponent 0, and the mantissa all 0
        STC FA0,#0
        STC FAE,#0
        RET UNPW

; ---- unpack T into FB: the same, for T ----
UNPT:   STC FBG,#0,#0
        LDA TE
        JZ  UNPT1
        STA FBE
        LDA TX
        AND #$80
        STA FBS
        LDA TX
        OR  #$80
        STA FB2
        LDA TH
        STA FB1
        LDA TL
        STA FB0
        RET UNPT
UNPT1:  LDA TH
        AND #$80
        STA FBS
        JZ  UNPT2
        LDA #0
        SUB TL
        STA FB0
        LDA #0
        SBB TH
        STA FB1
        JMP UNPT3
UNPT2:  LDA TL
        STA FB0
        LDA TH
        STA FB1
UNPT3:  LDA FB1
        JNZ UNPT4
        LDA FB0
        JZ  UNPT8
        STA FB2
        STC FB1,#0,#0
        STC FBE,#136
        JMP UNPT5
UNPT4:  STA FB2
        LDA FB0
        STA FB1
        STC FB0,#0
        STC FBE,#144
UNPT5:  LDA FB2
        JN  UNPT7
        SHL FB1
        ROL FB2
        DEC FBE
        JMP UNPT5
UNPT7:  RET UNPT
UNPT8:  STC FB2,#0,#0
        STC FB0,#0
        STC FBE,#0
        RET UNPT

; ---- pack FA into T, rounded to nearest. ?OV if it is too big ----
FPACK:  LDA FA2
        OR  FA1
        OR  FA0
        OR  FAG
        JZ  FPK9        ; the answer is 0
FPK1:   LDA FA2         ; Normalize: move the mantissa up until FA2's top bit is 1. Whole
        JNZ FPK2        ;   bytes first (only a subtraction can need more than one bit)
        LDA FA1
        STA FA2
        LDA FA0
        STA FA1
        LDA FAG
        STA FA0
        STC FAG,#0
        LDA FAE         ; each byte is 8 off the exponent
        SUB #8
        STA M+
        LDA FAEH
        SBB #0
        STA M+
        JMP FPK1
FPK2:   LDA FA2         ; then bits
        JN  FPK3
        SHL FAG
        ROL FA0
        ROL FA1
        ROL FA2
        LDA FAE
        SUB #1
        STA M+
        LDA FAEH
        SBB #0
        STA M+
        JMP FPK2
FPK3:   LDA FAG         ; Round. The guard byte below $80: less than half, keep the 24 bits
        JNN FPK5
        AND #$7F        ; more than just $80, or any sticky bit: more than half, round up
        OR  FAK
        JNZ FPK4
        LDA FA0         ; just half: up only if that makes the last bit 0
        AND #1
        JZ  FPK5
FPK4:   INC FA0         ; up by one in the last bit
        JNZ FPK5
        INC FA1
        JNZ FPK5
        INC FA2
        JNZ FPK5
        STC FA2,#$80    ; $FFFFFF went to $1000000: that is 0.1 binary, one power of 2 up
        INC FAE
        JNZ FPK5
        INC FAEH
FPK5:   LDA FAEH        ; The exponent must be 1 to 255.
        JN  FPK9        ;   Below 1: too small to be told from 0, and the answer is 0
        JNZ E_OV        ;   256 up: too big
        LDA FAE
        JZ  FPK9
        STA TE          ; pack: the first 1 goes, and the sign takes its place
        LDA FA2
        AND #$7F
        OR  FAS
        STA TX
        LDA FA1
        STA TH
        LDA FA0
        STA TL
        RET FPACK
FPK9:   LDA #0          ; 0, which is whole
        STA TL
        STA TH
        STA TX
        STA TE
        RET FPACK

; ============================================================
;  Adding and subtracting: T = W + T, T = W - T
; ============================================================
; Two numbers are added the way it is done on paper: their points are lined up first. The
; one with the smaller exponent has its mantissa moved down, by as many bits as the
; exponents are apart, and then the two mantissas are added or (if the signs differ)
; subtracted. What moves out below the guard byte is not lost track of: it is the sticky
; bit. So the guard byte and the sticky bit hold what the bits after the answer's 24 add up to.
;
; Subtracting is adding the other sign. When the signs differ, the bigger mantissa takes the
; smaller from it. Which is bigger is clear when the exponents differ (the one that moved
; down is the smaller); when they are the same, the subtraction finds out: if it has to
; borrow at the top, B was the bigger, and the answer is turned round and takes B's sign.
;
; If B is 26 bits or more down from A, it is less than a quarter of A's last bit, and A is
; already the nearest answer.

FSUB:   LDA #$80        ; (CALL FADD/FSUB) W - T is W + (-T)
        JMP FAD1
FADD:   LDA #0
FAD1:   STA D3
        CALL UNPW
        CALL UNPT
        LDA D3          ; T's sign turns over, or not
        XORS FBS
        LDA FBE         ; FA + FB into T
        JZ  FSM9        ; B is 0: the answer is A
        LDA FAE
        JNZ FSM1
        LDA FBS         ; A is 0: the answer is B
        STA FAS
        LDA FBE
        STA FAE
        LDA FB2
        STA FA2
        LDA FB1
        STA FA1
        LDA FB0
        STA FA0
        JMP FSM9
FSM1:   LDA FAE         ; Let A be the one with the bigger exponent: swap them if B's is
        SUB FBE
        JNC FSM2
        LDA FAS
        STA D
        LDA FBS
        STA FAS
        LDA D
        STA FBS
        LDA FAE
        STA D
        LDA FBE
        STA FAE
        LDA D
        STA FBE
        LDA FA2
        STA D
        LDA FB2
        STA FA2
        LDA D
        STA FB2
        LDA FA1
        STA D
        LDA FB1
        STA FA1
        LDA D
        STA FB1
        LDA FA0
        STA D
        LDA FB0
        STA FA0
        LDA D
        STA FB0
        LDA FAE
        SUB FBE
FSM2:   STA FCNT        ; how many bits B moves down
        SUB #26
        JNC FSM9        ; 26 or more: B is too small to change A
FSM3:   LDA FCNT        ; B moves down: by whole bytes while it can,
        SUB #8
        JC  FSM4
        STA FCNT
        LDA FBG         ;   what leaves the guard byte goes into the sticky bit
        ORS FBK
        LDA FB0
        STA FBG
        LDA FB1
        STA FB0
        LDA FB2
        STA FB1
        STC FB2,#0
        JMP FSM3
FSM4:   LDA FCNT        ; then by bits
        JZ  FSM6
FSM5:   SHR0 FB2
        ROR FB1
        ROR FB0
        ROR FBG
        JNC FSM55
        STC FBK,#1      ; a 1 left the guard byte: sticky
FSM55:  DEC FCNT
        JNZ FSM5
FSM6:   LDA FBK         ; the sticky bit is the answer's
        STA FAK
        LDA FAS
        XOR FBS
        JN  FSM7
        LDA FBG         ; The same sign: add the mantissas
        STA FAG
        LDA FB0
        ADDS FA0
        LDA FB1
        ADCS FA1
        LDA FB2
        ADCS FA2
        JNC FSM9
        ROR FA2         ; It carried out at the top: one bit down, the carry coming in at
        ROR FA1
        ROR FA0
        ROR FAG
        JNC FSM65
        STC FAK,#1
FSM65:  INC FAE
        JNZ FSM9
        INC FAEH
        JMP FSM9
FSM7:   LDA FBK         ; Signs that differ: A - B. If B has a sticky bit, it is a little more
        JZ  FSM71       ;   than its bytes say: so take one more off at the bottom (borrow in),
        LDA #0          ;   and what that one is too much by is what A - B has below its bytes
        SUB #1          ;   (the carry, for a borrow)
        JMP FSM72
FSM71:  ADD #0          ; (A is 0: no borrow)
FSM72:  LDA #0
        SBB FBG
        STA FAG
        LDA FA0
        SBB FB0
        STA FA0
        LDA FA1
        SBB FB1
        STA FA1
        LDA FA2
        SBB FB2
        STA FA2
        JNC FSM9
        LDA #0          ; It borrowed at the top: B was bigger. (Then the exponents were the
        SUBS FA0        ;   same, B did not move, and the guard byte is 0.) Turn the answer
        LDA #0
        SBBS FA1
        LDA #0
        SBBS FA2
        LDA FBS         ;   and it has B's sign
        STA FAS
FSM9:   CALL FPACK
        RET FADD

; ============================================================
;  Multiplying: T = W * T
; ============================================================
; The mantissas multiply as whole numbers, 24 bits by 24, into 48 bits, the way it is done on
; paper in binary: for each bit of B's mantissa, from the lowest up, A's mantissa is added in if
; the bit is 1, and the sum so far moves down one bit. The sum is the six bytes P5 P4 P3 FB2 FB1
; FB0: its top three bytes are where A is added, and B's own bytes are at the bottom, so that as
; it moves down, B's next bit comes to the bottom and the product's low bits take B's place.
; A byte of B that is 0 moves the lot down 8 bits in one go: whole numbers have many.
;
; Both mantissas are 0.5 or more and less than 1, so the product is 0.25 or more: its top bit
; may be 0, and then FPACK moves it up one. Its exponent is E(A) + E(B) - 128. Its top 24 bits
; are the mantissa, the next 8 the guard byte, and the last 16 only the sticky bit.

FMUL:   CALL UNPW
        CALL UNPT
        LDA FAE
        JZ  FPRZ        ; A is 0
        LDA FBE
        JZ  FPRZ        ; B is 0
        LDA FBS         ; the sign: - if they differ
        XORS FAS
        LDA FBE         ; the exponent: E(A) + E(B) - 128, in 16 bits
        ADDS FAE
        LDA #0
        ADC #0
        STA FAEH
        LDA FAE
        SUB #128
        STA M+
        LDA FAEH
        SBB #0
        STA M+
        STC P3,#0,#0    ; the sum so far: 0
        STC P5,#0
        STC FCNT,#3     ; B's three bytes
FPR1:   LDA FB0
        JNZ FPR3
        LDA FB1         ; this byte of B is 0: all six move down a byte
        STA FB0
        LDA FB2
        STA FB1
        LDA P3
        STA FB2
        LDA P4
        STA P3
        LDA P5
        STA P4
        STC P5,#0
        JMP FPR6
FPR3:   STC BI,#8       ; its 8 bits
FPR4:   LDA FB0
        AND #1
        JZ  FPR45
        LDA FA0         ; a 1: add A in
        ADDS P3
        LDA FA1
        ADCS P4
        LDA FA2
        ADCS P5
        JMP FPR5        ; (the carry out of that comes in at the top as all move down)
FPR45:  ADD #0          ; (A is 0: nothing comes in at the top)
FPR5:   ROR P5          ; all six down one bit
        ROR P4
        ROR P3
        ROR FB2
        ROR FB1
        ROR FB0
        DEC BI
        JNZ FPR4
FPR6:   DEC FCNT
        JNZ FPR1
        LDA P5          ; the product: P5 P4 P3, then the guard byte, then the sticky bit
        STA FA2
        LDA P4
        STA FA1
        LDA P3
        STA FA0
        LDA FB2
        STA FAG
        LDA FB1
        OR  FB0
        STA FAK
        CALL FPACK
        RET FMUL
        LOOSE
FPRZ:   STC FA2,#0,#0   ; 0
        STC FA0,#0,#0
        CALL FPACK
        RET FMUL

; ============================================================
;  Dividing: T = W / T. ?DZ if T is 0
; ============================================================
; The mantissas divide as on paper, one bit of the answer at a time: the remainder R starts as
; A's mantissa. At each step, if R is at least B's mantissa, B is taken out of it and the
; answer's next bit is 1, else it is 0; then R doubles. R stays less than twice B, so the first
; bit is the answer's 1s (A's mantissa over B's is between a half and 2), and the bits after
; it are its halves, quarters, and on. 32 bits are made: the mantissa, and the guard byte. If
; anything is left of R at the end, the answer goes on below them: that is the sticky bit.
;
; The answer is A/B, from a half to 2. Its first bit is taken as the first after the point,
; which halves it, so the exponent is E(A) - E(B) + 129 (and +128 would be for the plain
; quotient of the two numbers' powers of 2).
;
; A bit is 1 if taking B out of R did not borrow. The bits go into D one by one, each as the
; carry that ADCS D shifts in: D starts as 1, and when that 1 comes out at the top again, the
; 8 bits after it are in D. They come in upside down (the carry is 1 when it borrowed, and the
; bit is then 0), so each byte is turned over as it is stored. The bytes go to FA2, FA1, FA0 and
; FAG, in that order, through FCNT.

FDIV:   CALL UNPW
        CALL UNPT
        LDA FBE
        JZ  E_DZ        ; B is 0
        LDA FAE
        JZ  FQ9         ; A is 0: so is the answer (UNPW made its mantissa 0)
        LDA FBS         ; the sign
        XORS FAS
        LDA FAE         ; the exponent: E(A) - E(B) + 129, in 16 bits
        SUB FBE
        STA FAE
        LDA #0
        SBB #0
        STA FAEH
        LDA #129
        ADDS FAE
        LDA #0
        ADCS FAEH
        LDA FA0         ; R = A's mantissa
        STA P0
        LDA FA1
        STA P1
        LDA FA2
        STA P2
        STC P3,#0
        STC FCNT,#FA2   ; where the answer's first byte goes
        STC D,#1
FQ1:    LDA P0          ; R - B, tentatively
        SUB FB0
        STA D3
        LDA P1
        SBB FB1
        STA D4
        LDA P2
        SBB FB2
        STA BI
        LDA P3
        SBB #0
        JC  FQ2         ; it borrowed: R is less than B, and the bit is 0
        LDA D3          ; else R = R - B, and the bit is 1. (The carry is 0)
        STA P0
        LDA D4
        STA P1
        LDA BI
        STA P2
FQ2:    LDA D           ; the bit, upside down, into D
        ADCS D
        JNC FQ3
        XOR #$FF        ; a byte is done
        STA (FCNT)
        STC D,#1
        INC FCNT
        SUB #FAK
        JZ  FQ4         ; all four
FQ3:    SHL P0          ; R doubles. (R was less than B, so P3 was 0: now it is the carry)
        ROL P1
        ROL P2
        LDA #0
        ADC #0
        STA P3
        JMP FQ1
FQ4:    LDA P0          ; anything left: sticky
        OR  P1
        OR  P2
        STA FAK
FQ9:    CALL FPACK
        RET FDIV

; ============================================================
;  Comparing W with T. A = 1 if W < T, 2 if W = T, 4 if W > T
; ============================================================
FCMP:   CALL UNPW
        CALL UNPT
        LDA FAS
        XOR FBS
        JZ  FC2
        LDA FAS         ; the signs differ: the one with - is the less. (0 has +, and no
        JN  FCLT        ;   decimal number is 0, so -0 never comes)
        JMP FCGT
FC2:    LDA FAE         ; The same sign: the sizes. A bigger exponent is a bigger size (and 0
        SUB FBE         ;   has the least, 0), then the mantissas from the top byte down
        JNZ FC3
        LDA FA2
        SUB FB2
        JNZ FC3
        LDA FA1
        SUB FB1
        JNZ FC3
        LDA FA0
        SUB FB0
        JNZ FC3
        LDA #2
        RET FCMP
FC3:    JC  FC5         ; (it borrowed: W's size is the less)
        LDA FAS         ; W's size is the bigger: W is the greater if they are +
        JN  FCLT
FCGT:   LDA #4
        RET FCMP
FC5:    LDA FAS
        JN  FCGT
FCLT:   LDA #1
        RET FCMP

; ============================================================
;  Whole numbers from decimal ones
; ============================================================
; ---- the whole part of T, with the fraction dropped: FTRUNC ----
; FB = T unpacked. Then FB2 FB1 FB0 is the whole part of T's size, a number of 24 bits, and FBK
; is not 0 if there was a fraction. A = FB2: not 0 if the whole part is 65536 or more. (T must
; not be the whole number 0.) A decimal number with exponent E has k = E-128 bits before its
; point: its 24 bits of mantissa, moved down 24-k bits, leave those. If k is 24 or more there is
; no fraction, FB is left as it is, and A is 1.
        LOOSE
FTRUNC: CALL UNPT
        STC FBK,#0
        LDA FBE
        SUB #129
        JC  FTR0        ; less than 1
        SUB #23
        JNC FTR3        ; 2^23 or more: k is 24 or more
        LDA #152        ; 24-k bits to move down, and 24-k is 152-E: 1 to 23
        SUB FBE
        STA FCNT
FTR1:   LDA FCNT        ; whole bytes first,
        SUB #8
        JC  FTR2
        STA FCNT
        LDA FB0         ; (what goes off the bottom is the fraction)
        ORS FBK
        LDA FB1
        STA FB0
        LDA FB2
        STA FB1
        STC FB2,#0
        JMP FTR1
FTR2:   LDA FCNT        ; then bits
        JZ  FTR4
FTR25:  SHR0 FB2
        ROR FB1
        ROR FB0
        JNC FTR26
        STC FBK,#1
FTR26:  DEC FCNT
        JNZ FTR25
FTR4:   LDA FB2
        RET FTRUNC
        LOOSE
FTR0:   STC FB2,#0,#0
        STC FB0,#0
        STC FBK,#1
        LDA #0
        RET FTRUNC
        LOOSE
FTR3:   LDA #1
        RET FTRUNC

; ---- T = T as a whole number, the fraction dropped (towards 0). ?FC unless -32768 to 32767 ----
TOINT:  LDA TE
        JZ  TOI9        ; whole already
        CALL FTRUNC
        JNZ E_FC
        LDA FBS
        JN  TOI3
        LDA FB1         ; + : 32767 at most
        JN  E_FC
        STA TH
        LDA FB0
        STA TL
        JMP TOI8
TOI3:   LDA #0          ; - : 0 - the size, which must be 32768 at most
        SUB FB0
        STA TL
        LDA #0
        SBB FB1
        STA TH
        JN  TOI8        ; -1 to -32768
        OR  TL
        JNZ E_FC        ; a size of 32769 or more. (-0.5 drops to 0, which is all right)
TOI8:   STC TX,#0,#0
TOI9:   RET TOINT

; ---- if T is decimal and its value is a whole number from -32768 to 32767, make it whole ----
        LOOSE
MKWHOLE:
        LDA TE
        JZ  MKW9
        CALL FTRUNC
        JNZ MKW9        ; too big
        LDA FBK
        JNZ MKW9        ; a fraction
        LDA FBS
        JN  MKW3
        LDA FB1
        JN  MKW9
        STA TH
        LDA FB0
        STA TL
        STC TX,#0,#0
        RET MKWHOLE
        LOOSE
MKW3:   LDA #0
        SUB FB0
        STA D3
        LDA #0
        SBB FB1
        JNN MKW9        ; below -32768 (no decimal number is 0, so this is not a 0 either)
        STA TH
        LDA D3
        STA TL
        STC TX,#0,#0
MKW9:   RET MKWHOLE

;  ============================================================
;  The functions: INT and SQR. (SIN, COS and the rest are after the powers of ten)
; ============================================================
; ---- FA = FB's sign and mantissa: FAS, FA2 FA1 FA0. The guard byte and the sticky bit are 0, and
;      FAEH is 0. The caller puts the exponent in FAE ----
        LOOSE
FBTOFA: LDA FBS
        STA FAS
        LDA FB2
        STA FA2
        LDA FB1
        STA FA1
        LDA FB0
        STA FA0
        STC FAG,#0,#0   ; (FAG and FAK)
        STC FAEH,#0
        RET FBTOFA

; ---- T, if it is whole, made the same number as a decimal one. 0 stays whole: no decimal is 0 ----
        LOOSE
TODEC:  LDA TE
        JNZ TOD9
        CALL UNPT
        CALL FBTOFA
        LDA FBE
        STA FAE
        CALL FPACK
TOD9:   RET TODEC

; ---- T = INT(T): the whole number at or below T. (The fraction dropped, and if T is below 0 and
;      had a fraction, one further from 0) ----
        LOOSE
FINT:   LDA TE
        JZ  FINT9       ; whole: it is its own INT
        SUB #152
        JNC FINT9       ; 2^23 or more: it has no fraction
        CALL FTRUNC
        LDA FBS
        JNN FINT2
        LDA FBK
        JZ  FINT2
        INC FB0         ; (below 2^23: this cannot go past 24 bits)
        JNZ FINT2
        INC FB1
        JNZ FINT2
        INC FB2
FINT2:  CALL FBTOFA     ; FB2 FB1 FB0 is a whole number: 0.1 binary x 2^24 is the 24 bits' top one
        STC FAE,#152
        CALL FPACK
        CALL MKWHOLE
FINT9:  RET FINT

; ---- T = SQR(T): the nearest to the true square root. ?FC below 0 ----
; The root is taken bit by bit, as square roots were taken by hand: 25 bits of it, and whether
; anything is left over. The 25th bit and what is left say how to round, and it is never a tie,
; for a root that is just between two numbers of 24 bits would be one of 25 bits whose square
; has 50: but the square must be the number itself, which has only 24 bits.
;
; T is m x 2^(E-128), m the mantissa: 24 bits, 0.1xxx binary. Let N be m's 24 bits with 26 noughts
; after them if E is even, or a nought, m's bits and 25 noughts if E is odd: 50 bits each way. Then
; T = N x 2^(E-178) (E even) or N x 2^(E-177) (E odd), and the 2 to a power is a square: so
; SQR(T) = SQR(N) x 2^((E-178)/2), or x 2^((E-177)/2). SQR(N) has 25 bits.
;
; Taking it: R is the root so far and REM what is left. Each step brings N's next two bits down
; into REM (REM = 4 REM + those bits), and asks whether the next bit of the root is 1: it is if
; REM is at least 4 R + 1, which is then taken away (for (2R + 1)^2 = 4 R^2 + 4R + 1). R = 2R + the bit.
;   R:   MH ML MB MA     (MA the lowest)
;   REM: P3 P2 P1 P0     (P0 the lowest)
;   4R+1, and REM less it: P5 P4 D4 D3, and FA2 FA1 FA0 FAG, while they are worked out
;   N's bits: FB2 FB1 FB0 FBG, from the top, two at a time
        LOOSE
FSQR:   CALL TODEC
        LDA TE
        JZ  FSQ9        ; 0
        LDA TX
        JN  E_FC
        CALL UNPT       ; FB2 FB1 FB0 = m, and FBG = 0
        STC P0,#0,#0
        STC P2,#0,#0
        STC MA,#0,#0
        STC ML,#0,#0
        LDA FBE
        AND #1
        JZ  FSQ1
        SHR0 FB2        ; E odd: a nought first. (ADD #0 clears the carry, which SHR brings in
        ROR FB1
        ROR FB0
        ROR FBG
FSQ1:   STC FCNT,#25
FSQ2:   STC BI,#2       ; REM = 4 REM + N's next two bits: N and REM move up one bit, twice
FSQ3:   SHL FBG
        ROL FB0
        ROL FB1
        ROL FB2
        ROL P0
        ROL P1
        ROL P2
        ROL P3
        DEC BI
        JNZ FSQ3
        SHL MA          ; R = 2R,
        ROL MB
        ROL ML
        ROL MH
        LDA MA          ;   and 4R + 1 (the old R's) is the new R, doubled, and 1
        ADD A
        OR  #1          ; (OR leaves the carry as it is)
        STA D3
        LDA MB
        ADC A
        STA D4
        LDA ML
        ADC A
        STA P4
        LDA MH
        ADC A
        STA P5
        LDA P0          ; REM less that,
        SUB D3
        STA FAG
        LDA P1
        SBB D4
        STA FA0
        LDA P2
        SBB P4
        STA FA1
        LDA P3
        SBB P5
        JC  FSQ4        ;   which will not go: the bit is 0
        STA P3          ; it will go: REM = what is left, and the bit is 1
        LDA FA1
        STA P2
        LDA FA0
        STA P1
        LDA FAG
        STA P0
        INC MA          ; (MA's last bit was 0)
FSQ4:   DEC FCNT
        JNZ FSQ2
        LDA MH          ; R, 25 bits, is the mantissa: FPACK moves it up to its place. Its
        STA FA2         ;   exponent: R x 2^q is R/2^32 x 2^(q+32), and q+32 is FAE-128, so
        LDA ML          ;   FAE = 160 + q = (E+1)/2 + 71, the half dropped
        STA FA1
        LDA MB
        STA FA0
        LDA MA
        STA FAG
        LDA P0          ; anything left over: sticky
        OR  P1
        OR  P2
        OR  P3
        STA FAK
        STC FAS,#0
        STC FAEH,#0
        LDA FBE
        ADD #1          ; (256 for E = 255: SHR brings the carry back in at the top)
        SHR A
        ADD #71
        STA FAE
        CALL FPACK
        CALL MKWHOLE
FSQ9:   RET FSQR

; ============================================================
;  The powers of ten
; ============================================================
; ---- make the table TENS. Each power is 10 times the last: 1.25 times, and 2^3 more. FB holds
;      it with 32 bits of mantissa (FB2 FB1 FB0 FBG) and only ever drops what goes off the bottom:
;      then each one's 24 bits, rounded, are the nearest to the true power. (tools/ref_fbasic.py
;      checks that they are, for all 39) ----
        LOOSE
MKTENS: STC FBE,#129    ; 1: 0.1 binary x 2^1
        STC FB2,#$80,#0
        STC FB0,#0
        STC FBG,#0
        STC BI,#0
MKT1:   LDA FBE         ; this power, rounded, into the table
        STA FAE
        STC FAEH,#0
        STC FAS,#0
        LDA FB2
        STA FA2
        LDA FB1
        STA FA1
        LDA FB0
        STA FA0
        LDA FBG
        STA FAG
        STC FAK,#0
        CALL FPACK
        LDA TL          ; The value goes into A first, and MAR is pointed after it: loading
        LML BI,#>TENS   ;   A from a cell points MAR at that cell, and LML leaves A as it is
        STA M+
        LDA BI
        OR  #$40
        STA BJ
        LDA TH
        LML BJ,#>TENS
        STA M+
        LDA BI
        OR  #$80
        STA BJ
        LDA TX
        LML BJ,#>TENS
        STA M+
        LDA BI
        OR  #$C0
        STA BJ
        LDA TE
        LML BJ,#>TENS
        STA M+
        INC BI
        SUB #39
        JZ  MKT9
        LDA FB2         ; a quarter of it into P3 P2 P1 P0,
        ADD #0
        SHR A
        STA P3
        LDA FB1
        SHR A
        STA P2
        LDA FB0
        SHR A
        STA P1
        LDA FBG
        SHR A
        STA P0
        SHR0 P3
        ROR P2
        ROR P1
        ROR P0
        LDA P0          ;   and added to it
        ADDS FBG
        LDA P1
        ADCS FB0
        LDA P2
        ADCS FB1
        LDA P3
        ADCS FB2
        JNC MKT2
        SHR A           ; a carry: all down one bit, and one more power of 2
        STA FB2
        ROR FB1
        ROR FB0
        ROR FBG
        INC FBE
MKT2:   LDA #3          ; times 8
        ADDS FBE
        JMP MKT1
        LOOSE
MKT9:   RET MKTENS

; ---- T = T times 10 to the power DEXP, where DEXP is from -128 to 127: at most 38 at a time ----
        LOOSE
SCALE:  LDA DEXP
        JZ  SCL9
        JN  SCL5
        SUB #39
        JC  SCL2
        STA DEXP        ; 39 or more: 38 now
        INC DEXP
        LDA #38
        JMP SCL3
        LOOSE
SCL2:   LDA DEXP
        STC DEXP,#0
SCL3:   CALL KT/TENT    ; W = T, and T = 10^A
        CALL FMUL
        JMP SCALE
        LOOSE
SCL5:   ADD #38         ; less than 0: divide
        JC  SCL6
        STA DEXP        ; -39 or less: by 10^38 now
        LDA #38
        JMP SCL7
        LOOSE
SCL6:   LDA #0
        SUB DEXP
        STC DEXP,#0
SCL7:   CALL KT/TENT
        CALL FDIV
        JMP SCALE
        LOOSE
SCL9:   RET SCALE

; ---- W = T ----
        LOOSE
TTOW:   LDA TL
        STA WL
        LDA TH
        STA WH
        LDA TX
        STA WX
        LDA TE
        STA WE
        RET TTOW

;  ============================================================
;  SIN, COS, TAN, ATN, LOG and EXP
; ============================================================
; Each is a short sum of decimal numbers: the ways and the numbers in them are Cephes's
; single-precision ones (Stephen Moshier's library), which were made for this very arithmetic,
; 24 bits rounded to nearest. tools/ref_fbmath.py does the same sums in the same order, and
; tools/test_fbmath.py holds the ROM to it to the byte, and says how near each comes to the
; true value.
;
; The sums are written as FORMULAS: rows of two bytes in RAM, an operation and the number of a
; CONSTANT, kept in RAM too (KONS). FSEQ runs a formula. It works on T:
;     LD k   T = k              ADD k  T = T + k        DIV k  T = T / k
;     ST k   k = T              SUB k  T = T - k        RDV k  T = k / T
;     MUL k  T = T x k          RSB k  T = k - T        END    the formula is over
; Each operation is a PLACE, and its byte in the formula is that place's number: FSEQ jumps by it
; with DISP. A row of a formula costs two bytes of ROM (to store it, at power-on), where calling
; the routines would cost twenty. What a function has to decide (which formula, a sign, an
; exponent) it decides in its own code, between formulas.
;
; The constants are numbers 0 to 63. KONS's four quarters hold their L, H, X and E bytes, as
; TENS's do. 1 to 52 are made at power-on, by MKKONS; 0 and 57 to 62 are where the functions
; keep what they are working on.
KONS    = $0700         ; the constants. (fbasic.asm keeps this page, and FORMS, for them)
FORMS   = $5E60
FORMS2  = FORMS+$100
K_ONE   = 1             ;   1 (whole)
K_HALF  = 2
K_FOPI  = 3             ;   4/pi
K_DP    = 4             ;   pi/4, in three parts: 4, 5 and 6. The first two have few bits, so
K_SINC  = 7             ;     y x them is exact for a y up to 65536
K_COSC  = 10
K_TANC  = 13
K_COTC  = 19
K_L2E   = 23            ;   1/ln 2
K_C1    = 24            ;   ln 2, in two parts
K_C2    = 25
K_EXPC  = 26
K_LOGC  = 32
K_SQRTH = 41            ;   the root of 1/2
K_ATNC  = 42
K_T3P8  = 46            ;   tan 3pi/8
K_TP8   = 47            ;   tan pi/8
K_P4H   = 48            ;   pi/4, and what it is short by
K_P4L   = 49
K_P2H   = 50            ;   pi/2, and what it is short by
K_P2L   = 51
K_ZERO  = 52            ;   0 (whole)
S_X     = 0             ; what the functions work on. (x is in 0, which the formulas name most:
                        ;   a 0 in a row of bytes ends a block of them, which is cheaper than STIs)
S_Y     = 57
S_Z     = 58
S_E     = 59
S_V     = 60
S_YH    = 61
S_LO    = 62
S_PB    = 53            ; (53 to 55 are no function's: fbasic.asm's ^ keeps its base, its answer so
S_PR    = 54            ;   far, and y in them)
S_PY    = 55
QP      = MA            ; FSEQ: the place in FORMS, low half
QH      = MB            ;   and high half
FMIN    = DEXP          ; the functions: $80 if the answer is to be less than 0
FOCT    = DCNT          ;   SIN, COS and TAN: the octant. EXP and LOG: a power of 2
FCOSF   = RSG           ;   1 for COS, 0 for SIN

; ---- W = constant A. CALL KW/GETN: number A of the table in page PG ----
; A number's four bytes are $40 places apart, L first. PG is the cell after BJ: so when BJ has been
; named, or added to, LMP finds the page there.
KW:     STC PG,#>KONS
GETN:   STA BJ
        INM
        LMP
        LDA M+
        STA WL
        LDA #$40
        ADDS BJ
        LMP
        LDA M+
        STA WH
        LDA #$40
        ADDS BJ
        LMP
        LDA M+
        STA WX
        LDA #$40
        ADDS BJ
        LMP
        LDA M+
        STA WE
        RET KW
; ---- T = constant A, and W = what T was. CALL KT/TENT: T = 10 to the power A, A from 0 to 38 ----
        LOOSE
TENT:   STC PG,#>TENS
        JMP KT1
KT:     STC PG,#>KONS
KT1:    CALL KW/GETN
        CALL SWAPWT
        RET KT
; ---- W and T change places ----
        LOOSE
SWAPWT: LDA TL
        STA D
        LDA WL
        STA TL
        LDA D
        STA WL
        LDA TH
        STA D
        LDA WH
        STA TH
        LDA D
        STA WH
        LDA TX
        STA D
        LDA WX
        STA TX
        LDA D
        STA WX
        LDA TE
        STA D
        LDA WE
        STA TE
        LDA D
        STA WE
        RET SWAPWT

; ---- constant A = T ----
        LOOSE
KS:     STA BJ
        LDA TL
        LML BJ,#>KONS
        STA M+
        LDA BJ
        OR  #$40
        STA D3
        LDA TH
        LML D3,#>KONS
        STA M+
        LDA BJ
        OR  #$80
        STA D3
        LDA TX
        LML D3,#>KONS
        STA M+
        LDA BJ
        OR  #$C0
        STA D3
        LDA TE
        LML D3,#>KONS
        STA M+
        RET KS

; ---- T = -T. (Only for a decimal number, or 0) ----
        LOOSE
FNEG:   LDA TE
        JZ  FNG9
        LDA #$80
        XORS TX
FNG9:   RET FNEG

; ---- run the formula that starts where QP QH point. (FORMS is two pages: QH is FORMS's
;      high half, or one more) ----
        LOOSE
FSEQ:   JMP QGO
QNEXT:  INC QP          ; on to the next row
        JNZ QGO
        INC QH
QGO:    LDA QH
        SUB #>FORMS
        JNZ QGO2
        LML QP,#>FORMS
        JMP QGO3
QGO2:   LML QP,#>FORMS2
QGO3:   WAYS Q_END,Q_LD,Q_ST,Q_MUL,Q_ADD,Q_SUB,Q_RSB,Q_DIV,Q_RDV
        DISP            ; (to one of the ops in fbseq.asm, which are places: they have to be in
                        ;   the lower 8K, so a ROM includes that file where its places are)
; ---- A = the row's second byte, the constant's number ----
        LOOSE
QARG:   INC QP
        JNZ QA1
        INC QH
QA1:    LDA QH
        SUB #>FORMS
        JNZ QA2
        LML QP,#>FORMS
        LDA M+
        RET QARG
QA2:    LML QP,#>FORMS2
        LDA M+
        RET QARG

; ---- the octant of x: SIN, COS and TAN. x is in S_X and in T, 0 or more. j = x x 4/pi with the
;      fraction dropped, and made even if it is odd: FOCT = j, and S_Y = j as a number. ?FC if j
;      would be 65536 or more (x 51472 or more): then the sums could not keep any of x's fraction ----
        LOOSE
OCTANT: LDA TE          ; (65536 or more can only be ?FC: and x 4/pi might not fit)
        SUB #145
        JNC E_FC
        LDA #K_FOPI
        CALL KW
        CALL FMUL
        CALL FTRUNC
        JNZ E_FC
        LDA FB0
        AND #1
        JZ  OCT1
        INC FB0
        JNZ OCT1
        INC FB1
        JZ  E_FC        ; 65535 is odd, and 65536 is too big
OCT1:   LDA FB0
        STA FOCT
        CALL FBTOFA
        STC FAE,#152
        CALL FPACK
        LDA #S_Y
        CALL KS
        RET OCTANT

; ---- T = SIN(T), COS(T) ----
; x less j pi/4 is between -pi/4 and pi/4, and SIN or COS of it comes from a short series. Which
; one, and the sign, go by the octant j: SIN(x + pi/2) = COS(x), and SIN(x + pi) = -SIN(x).
        LOOSE
FCOS:   LDA #1          ; (CALL FSIN/FCOS)
        JMP FSC
FSIN:   LDA #0
FSC:    STA FCOSF
        CALL TODEC
        LDA TX
        AND #$80
        STA FMIN        ; SIN(-x) = -SIN(x),
        LDA FCOSF
        JZ  FSC1
        STC FMIN,#0     ;   and COS(-x) = COS(x)
FSC1:   LDA TX
        AND #$7F
        STA M+
        LDA #S_X
        CALL KS
        CALL OCTANT
        LDA FOCT
        AND #7
        SUB #4
        JC  FSC2
        STA FOCT        ; octants 4 to 7: the sign turns, and they are 0 to 3
        LDA #$80
        XORS FMIN
        JMP FSC3
FSC2:   ADD #4
        STA FOCT
FSC3:   LDA FCOSF       ; COS in octants 2 and 3: the sign turns
        JZ  FSC4
        LDA FOCT
        SUB #2
        JC  FSC4
        LDA #$80
        XORS FMIN
FSC4:   STC QP,#<F_RED,#>F_RED
        CALL FSEQ
        LDA FOCT        ; the series for COS in octants 1 and 2, or for SIN; the other way for COS
        SUB #1
        SUB #2          ; (it borrows for 1 and 2)
        LDA FCOSF
        JNC FSC5
        XOR #1
FSC5:   JZ  FSC6
        STC QP,#<F_COSP,#>F_COSP
        JMP FSC7
FSC6:   STC QP,#<F_SINP,#>F_SINP
FSC7:   CALL FSEQ
        LDA FMIN
        JZ  FSC9
        CALL FNEG
FSC9:   RET FSIN

; ---- T = TAN(T). In even octants a series for TAN, in odd ones one for -1/TAN ----
        LOOSE
FTAN:   CALL TODEC
        LDA TX
        AND #$80
        STA FMIN
        LDA TX
        AND #$7F
        STA M+
        LDA #S_X
        CALL KS
        CALL OCTANT
        STC QP,#<F_RED,#>F_RED
        CALL FSEQ
        LDA FOCT
        AND #2
        JZ  FTN1
        STC QP,#<F_COT,#>F_COT
        JMP FTN2
FTN1:   STC QP,#<F_TANP,#>F_TANP
FTN2:   CALL FSEQ
        LDA FMIN
        JZ  FTN9
        CALL FNEG
FTN9:   RET FTAN

; ---- T = ATN(T). Above tan 3pi/8 it is pi/2 - ATN(1/x), above tan pi/8 it is pi/4 + ATN of
;      (x-1)/(x+1); and then a series ----
        LOOSE
FATN:   CALL TODEC
        LDA TX
        AND #$80
        STA FMIN
        LDA TX
        AND #$7F
        STA M+
        LDA #S_X
        CALL KS
        LDA #K_T3P8     ; (W = x)
        CALL KT
        CALL FCMP       ; (4: W, which is x, is the greater)
        SUB #4
        JNZ FAT1
        STC QP,#<F_ATN1,#>F_ATN1
        JMP FAT3
FAT1:   LDA #S_X
        CALL KT
        LDA #K_TP8
        CALL KT
        CALL FCMP
        SUB #4
        JNZ FAT2
        STC QP,#<F_ATN2,#>F_ATN2
        JMP FAT3
FAT2:   STC QP,#<F_ATN3,#>F_ATN3
FAT3:   CALL FSEQ
        STC QP,#<F_ATN,#>F_ATN
        CALL FSEQ
        LDA FMIN
        JZ  FAT9
        CALL FNEG
FAT9:   RET FATN

; ---- T = LOG(T), to the base e. ?FC unless T is more than 0 ----
; T is x x 2^e, x from 1/2 to 1. Below the root of 1/2, x is doubled and e is one less: then
; x - 1 is between -0.3 and 0.4. LOG(T) = LOG(x) + e ln 2, and LOG(x) comes from a series in x - 1.
        LOOSE
FLOG:   CALL TODEC
        LDA TE
        JZ  E_FC        ; 0
        LDA TX
        JN  E_FC
        LDA TE
        SUB #128
        STA FOCT        ; e
        STC TE,#128     ; and T is x
        LDA #S_X
        CALL KS
        LDA #K_SQRTH    ; (W = x)
        CALL KT
        CALL FCMP
        SUB #1
        JNZ FLG1
        DEC FOCT        ; (1: x is the less)
        STC QP,#<F_LOGA,#>F_LOGA
        JMP FLG2
FLG1:   STC QP,#<F_LOGB,#>F_LOGB
FLG2:   CALL FSEQ
        STC TX,#0,#0    ; S_E = e, a whole number
        STC TH,#0
        LDA FOCT
        STA TL
        JNN FLG3
        STC TH,#$FF
FLG3:   LDA #S_E
        CALL KS
        STC QP,#<F_LOG,#>F_LOG
        CALL FSEQ
        RET FLOG

; ---- T = EXP(T). n = INT(T/ln 2 + 1/2), and EXP(T) = 2^n x EXP(T - n ln 2): a series for that,
;      and n added to its exponent. ?OV if it is too big; too small to be told from 0 is 0 ----
        LOOSE
FEXP:   CALL TODEC
        LDA TE          ; 128 or more: too big, or too small (and x / ln 2 might not fit)
        SUB #136
        JC  FEX0        ; (it borrowed: less than 128)
        LDA TX
        JN  FEXZ
        JMP E_OV
FEX0:   LDA #S_V
        CALL KS
        LDA #K_L2E
        CALL KW
        CALL FMUL
        LDA #K_HALF
        CALL KW
        CALL FADD
        CALL FINT
        LDA TE
        JZ  FEX1
        LDA TX          ; n is 32768 or more, or below -32768
        JN  FEXZ
        JMP E_OV
FEX1:   LDA TL          ; n must be -128 to 128: n + 128 must be 0 to 256
        ADD #128
        LDA TH
        ADC #0
        JZ  FEX2
        JN  FEXZ
        SUB #1
        JNZ E_OV
        LDA TL          ; n + 128 is 256 up: only 256 itself, n = 128, will do
        SUB #128
        JNZ E_OV
FEX2:   LDA TL          ; FOCT FMIN = n
        STA FOCT
        LDA TH
        STA FMIN
        LDA #S_E
        CALL KS
        STC QP,#<F_EXP,#>F_EXP
        CALL FSEQ
        CALL TODEC      ; (EXP(0) comes out as the whole number 1)
        LDA TE          ; the exponent plus n must be 1 to 255
        ADD FOCT
        STA D3
        LDA #0
        ADC FMIN
        JN  FEXZ
        JNZ E_OV
        LDA D3
        JZ  FEXZ
        STA TE
        RET FEXP
        LOOSE
FEXZ:   STC TL,#0,#0
        STC TX,#0,#0
        RET FEXP

; ---- make the constants and the formulas: at power-on ----
; The constants, as tools/ref_fbmath.py has them (it says where each comes from):
;   no.         value          L   H   X   E
;    0   (x: SIN and the rest work on it there)
;    1                 1    1   0   0   0   1
;    2               0.5    0   0   0 128   0.5
;    3        1.27323949  131 249  34 129   4/pi
;    4        0.78515625    0   0  73 128   
;    5    0.000241875648    0 160 125 116   
;    6    3.77489506e-08  105  33  34 104   
;    7   -0.000195152956  249 161 204 116   SIN
;    8     0.00833216123  158 131   8 122   
;    9      -0.166666552  163 170 170 126   
;   10    2.44331568e-05  206 245  76 113   COS
;   11    -0.00138873165   26   6 182 119   
;   12      0.0416666456  165 170  42 124   
;   13     0.00938540231   59 197  25 122   TAN
;   14     0.00311992224  156 119  76 120   
;   15      0.0244301353  181  33  72 123   
;   16      0.0534112789  201 197  90 124   
;   17       0.133387998  221 150   8 126   
;   18       0.333331555  111 170  42 127   
;   19    0.000250457611  218  79   3 117   TAN: -1/TAN
;   20      0.0020938043   53  56   9 120   
;   21      0.0222273432   30  22  54 123   
;   22       0.333332986  159 170  42 127   
;   23        1.44269502   59 170  56 129   1/ln 2
;   24       0.693359375    0 128  49 128   
;   25   -0.000212194442  131 128 222 116   
;   26    0.000198756912  103 105  80 116   EXP
;   27     0.00139819994  206  67  55 119   
;   28     0.00833345205    8 137   8 122   
;   29      0.0416657962  193 169  42 124   
;   30       0.166666657  170 170  42 126   
;   31               0.5    0   0   0 128   
;   32      0.0703768358  187  33  16 125   LOG
;   33      -0.115146101  184 209 235 125   
;   34       0.116769984   26  37 111 125   
;   35       -0.12420141   79  93 254 125   
;   36       0.142493233  191 233  17 126   
;   37      -0.166680574   80 174 170 126   
;   38       0.200007141  172 206  76 126   
;   39       -0.24999994  252 255 255 126   
;   40       0.333333313  170 170  42 127   
;   41       0.707106769  243   4  53 128   the root of 1/2
;   42      0.0805374458  209 240  36 125   ATN
;   43      -0.138776854  133  27 142 126   
;   44       0.199777111   95 146  76 126   
;   45      -0.333329499   42 170 170 127   
;   46        2.41421366  122 130  26 130   
;   47       0.414213568  205  19  84 127   
;   48       0.785398185  219  15  73 128   pi/4
;   49   -2.18556941e-08   46 189 187 103   what pi/4 is short by
;   50        1.57079637  219  15  73 129   pi/2
;   51   -4.37113883e-08   46 189 187 104   what pi/2 is short by
;   52                 0    0   0   0   0   0
        LOOSE
MKKONS: AT   KONS
        BYTES 0,1,0,131,0,0,105,249,158,163,206,26,165,59,156,181
        BYTES 201,221,111,218,53,30,159,59,0,131,103,206,8,193,170,0
        BYTES 187,184,26,79,191,80,172,252,170,243,209,133,95,42,122,205
        BYTES 219,46,219,46,0
        AT   KONS+$40
        BYTES 0,0,0,249,0,160,33,161,131,170,245,6,170,197,119,33
        BYTES 197,150,170,79,56,22,170,170,128,128,105,67,137,169,170,0
        BYTES 33,209,37,93,233,174,206,255,170,4,240,27,146,170,130,19
        BYTES 15,189,15,189,0
        AT   KONS+$80
        BYTES 0,0,0,34,73,125,34,204,8,170,76,182,42,25,76,72
        BYTES 90,8,42,3,9,54,42,56,49,222,80,55,8,42,42,0
        BYTES 16,235,111,254,17,170,76,255,42,53,36,142,76,170,26,84
        BYTES 73,187,73,187,0
        AT   KONS+$C0
        BYTES 0,0,128,129,128,116,104,116,122,126,113,119,124,122,120,123
        BYTES 124,126,127,117,120,123,127,129,128,116,116,119,122,124,126,128
        BYTES 125,125,125,125,126,126,126,126,127,128,125,126,126,127,130,127
        BYTES 128,103,129,104,0
; The formulas. Each line is a row or a few: what it does is beside it, as Cephes has it
        AT   FORMS
F_RED   = HERE          ; x = x - y pi/4, in three parts so that no bit is lost; z = x^2
        BYTES @Q_LD,S_Y,@Q_MUL,K_DP,@Q_RSB,S_X,@Q_ST,S_X
        BYTES @Q_LD,S_Y,@Q_MUL,K_DP+1,@Q_RSB,S_X,@Q_ST,S_X
        BYTES @Q_LD,S_Y,@Q_MUL,K_DP+2,@Q_RSB,S_X,@Q_ST,S_X
        BYTES @Q_MUL,S_X,@Q_ST,S_Z,@Q_END
F_SINP  = HERE          ; SIN x = x + x z (s0 z^2 + s1 z + s2)
        BYTES @Q_LD,K_SINC,@Q_MUL,S_Z,@Q_ADD,K_SINC+1,@Q_MUL,S_Z,@Q_ADD,K_SINC+2
        BYTES @Q_MUL,S_Z,@Q_MUL,S_X,@Q_ADD,S_X,@Q_END
F_COSP  = HERE          ; COS x = 1 - z/2 + z^2 (c0 z^2 + c1 z + c2)
        BYTES @Q_LD,K_COSC,@Q_MUL,S_Z,@Q_ADD,K_COSC+1,@Q_MUL,S_Z,@Q_ADD,K_COSC+2
        BYTES @Q_MUL,S_Z,@Q_MUL,S_Z,@Q_ST,S_Y
        BYTES @Q_LD,S_Z,@Q_MUL,K_HALF,@Q_RSB,S_Y,@Q_ADD,K_ONE,@Q_END
F_TANP  = HERE          ; TAN x = x + x z P(z): P has six terms
        BYTES @Q_LD,K_TANC,@Q_MUL,S_Z,@Q_ADD,K_TANC+1,@Q_MUL,S_Z,@Q_ADD,K_TANC+2
        BYTES @Q_MUL,S_Z,@Q_ADD,K_TANC+3,@Q_MUL,S_Z,@Q_ADD,K_TANC+4,@Q_MUL,S_Z,@Q_ADD,K_TANC+5
        BYTES @Q_MUL,S_Z,@Q_MUL,S_X,@Q_ADD,S_X,@Q_END
F_COT   = HERE          ; -1/TAN x = (z R(z) - 1) / x: R has four terms
        BYTES @Q_LD,K_COTC,@Q_MUL,S_Z,@Q_ADD,K_COTC+1,@Q_MUL,S_Z,@Q_ADD,K_COTC+2
        BYTES @Q_MUL,S_Z,@Q_ADD,K_COTC+3,@Q_MUL,S_Z,@Q_SUB,K_ONE,@Q_DIV,S_X,@Q_END
F_ATN1  = HERE          ; above tan 3pi/8: x = -1/x, and pi/2 is to be added
        BYTES @Q_LD,S_X,@Q_RDV,K_ONE,@Q_RSB,K_ZERO,@Q_ST,S_X
        BYTES @Q_LD,K_P2H,@Q_ST,S_YH,@Q_LD,K_P2L,@Q_ST,S_LO,@Q_END
F_ATN2  = HERE          ; above tan pi/8: x = (x-1)/(x+1), and pi/4 is to be added
        BYTES @Q_LD,S_X,@Q_ADD,K_ONE,@Q_ST,S_Y,@Q_LD,S_X,@Q_SUB,K_ONE,@Q_DIV,S_Y,@Q_ST,S_X
        BYTES @Q_LD,K_P4H,@Q_ST,S_YH,@Q_LD,K_P4L,@Q_ST,S_LO,@Q_END
F_ATN3  = HERE          ; up to tan pi/8: nothing is to be added
        BYTES @Q_LD,K_ZERO,@Q_ST,S_YH,@Q_ST,S_LO,@Q_END
F_ATN   = HERE          ; ATN = what is to be added + (x + x z P(z) + its low part): P has four terms
        BYTES @Q_LD,S_X,@Q_MUL,S_X,@Q_ST,S_Z
        BYTES @Q_LD,K_ATNC,@Q_MUL,S_Z,@Q_ADD,K_ATNC+1,@Q_MUL,S_Z,@Q_ADD,K_ATNC+2,@Q_MUL,S_Z,@Q_ADD,K_ATNC+3
        BYTES @Q_MUL,S_Z,@Q_MUL,S_X,@Q_ADD,S_LO,@Q_ADD,S_X,@Q_ADD,S_YH,@Q_END
F_LOGA  = HERE          ; x below the root of 1/2: x = 2x - 1
        BYTES @Q_LD,S_X,@Q_ADD,S_X,@Q_SUB,K_ONE,@Q_ST,S_X,@Q_END
F_LOGB  = HERE          ; or x = x - 1
        BYTES @Q_LD,S_X,@Q_SUB,K_ONE,@Q_ST,S_X,@Q_END
F_LOG   = HERE          ; LOG = x + (x z P(x) + e C2 - z/2) + e C1, with z = x^2: P has nine terms
        BYTES @Q_LD,S_X,@Q_MUL,S_X,@Q_ST,S_Z
        BYTES @Q_LD,K_LOGC,@Q_MUL,S_X,@Q_ADD,K_LOGC+1,@Q_MUL,S_X,@Q_ADD,K_LOGC+2,@Q_MUL,S_X,@Q_ADD,K_LOGC+3
        BYTES @Q_MUL,S_X,@Q_ADD,K_LOGC+4,@Q_MUL,S_X,@Q_ADD,K_LOGC+5,@Q_MUL,S_X,@Q_ADD,K_LOGC+6
        BYTES @Q_MUL,S_X,@Q_ADD,K_LOGC+7,@Q_MUL,S_X,@Q_ADD,K_LOGC+8
        BYTES @Q_MUL,S_X,@Q_MUL,S_Z,@Q_ST,S_Y
        BYTES @Q_LD,S_E,@Q_MUL,K_C2,@Q_ADD,S_Y,@Q_ST,S_Y
        BYTES @Q_LD,S_Z,@Q_MUL,K_HALF,@Q_RSB,S_Y,@Q_ADD,S_X,@Q_ST,S_Y
        BYTES @Q_LD,S_E,@Q_MUL,K_C1,@Q_ADD,S_Y,@Q_END
F_EXP   = HERE          ; x = v - n C1 - n C2, and EXP x = 1 + x + x^2 P(x): P has six terms
        BYTES @Q_LD,S_E,@Q_MUL,K_C1,@Q_RSB,S_V,@Q_ST,S_X
        BYTES @Q_LD,S_E,@Q_MUL,K_C2,@Q_RSB,S_X,@Q_ST,S_X,@Q_MUL,S_X,@Q_ST,S_Z
        BYTES @Q_LD,K_EXPC,@Q_MUL,S_X,@Q_ADD,K_EXPC+1,@Q_MUL,S_X,@Q_ADD,K_EXPC+2,@Q_MUL,S_X,@Q_ADD,K_EXPC+3
        BYTES @Q_MUL,S_X,@Q_ADD,K_EXPC+4,@Q_MUL,S_X,@Q_ADD,K_EXPC+5
        BYTES @Q_MUL,S_Z,@Q_ADD,S_X,@Q_ADD,K_ONE,@Q_END
        RET MKKONS

; ============================================================
;  Reading a number: from LBUF at SI into T, and SI moves past it
; ============================================================
; Digits, then perhaps a point and more digits, then perhaps an E, a sign and digits: 12,
; 1.5, .25, 3E8, 6.02E+23, 1E-6. There is no sign in front: that is the caller's.
;
; The digits are taken into M as a whole number, and DEXP counts the power of ten that M is
; to be multiplied by: one less for each digit after the point, and the E's number on top.
; Only the first 9 digits that are not 0s in front go into M (9 digits fit in 32 bits); a
; digit after those, before the point, is one more power of ten. Then T = M, rounded to 24
; bits, and SCALE multiplies it by 10^DEXP (or divides it). A number that comes out whole and
; from 0 to 32767 is kept whole.
;
; So "1.0" and "100E-2" are the whole number 1. A typed number is often read with one
; rounding of M and one of the multiplying, so it is less than one bit out (tools/ref_fbasic.py
; counts how often it is not the nearest).
;
; A = 0, or 1 if there was no digit at all (and then SI is where it was).
        LOOSE
FREAD:  LDA SI
        STA D3          ; (where it started)
        STC MA,#0,#0
        STC ML,#0,#0
        STC DEXP,#0,#0  ; DEXP and DCNT
        STC RSG,#0      ; (RSG: 1 once the point has been passed)
        STC BJ,#1       ; (BJ: 0 once a digit has been seen)
FRD1:   LML SI,#>LBUF
        LDA M+
        SUB #'.'
        JNZ FRD2
        LDA RSG         ; a point. A second one ends the number
        JNZ FRD8
        INC RSG
        INC SI
        JMP FRD1
        LOOSE
FRD2:   SUB #'0'-'.'    ; (A is now the character - '0')
        STA D
        SUB #10
        JNC FRD8        ; not a digit
        INC SI
        STC BJ,#0
        LDA DCNT
        JNZ FRD4
        LDA D
        JNZ FRD4
        LDA RSG         ; a 0 with no other digit before it: nothing goes into M, but after
        JZ  FRD1        ;   the point it is one more place down
        JMP FRD5
        LOOSE
FRD4:   LDA DCNT
        SUB #9
        JNC FRD6        ; M has 9 digits already
        INC DCNT
        CALL M10        ; M = 10 M + the digit
        LDA RSG
        JZ  FRD1
FRD5:   LDA DEXP        ; a digit after the point: one power of ten down, as far as -128
        SUB #$80
        JZ  FRD1
        DEC DEXP
        JMP FRD1
        LOOSE
FRD6:   LDA RSG         ; a digit after the 9th: before the point it is one power of ten
        JNZ FRD1        ;   more (as far as 100), and after the point it is dropped
        LDA DEXP
        SUB #100
        JZ  FRD1
        INC DEXP
        JMP FRD1
        LOOSE
FRD8:   LDA BJ          ; the end of the digits
        JZ  FRD9
        LDA D3          ; there were none
        STA SI
        LDA #1
        RET FREAD
        LOOSE
FRD9:   LML SI,#>LBUF   ; Then an E? It is part of the number only if a digit comes after it,
        LDA M+          ;   or a sign and a digit
        SUB #'E'
        JNZ FRD20
        STC FCNT,#1     ; FCNT: 1 for +, 0 for -
        STC BI,#1       ; BI: how far after SI the first digit is
        LDA SI          ; the character after the E
        ADD #1
        LML A,#>LBUF
        LDA M+
        SUB #'+'
        JZ  FRD10
        SUB #'-'-'+'
        JNZ FRD11
        STC FCNT,#0
FRD10:  INC BI          ; a sign: the digit is one further on
FRD11:  LDA SI
        ADD BI
        LML A,#>LBUF
        LDA M+
        SUB #'0'
        SUB #10
        JNC FRD20       ; no digit: the E is not part of the number
        LDA BI          ; SI moves to the digit
        ADDS SI
        STC BI,#0       ; BI = the E's number, no more than 99
FRD15:  LML SI,#>LBUF
        LDA M+
        SUB #'0'
        STA D
        SUB #10
        JNC FRD17       ; not a digit: the number ends
        INC SI
        LDA BI
        SUB #10
        JNC FRD15       ; 10 or more already: the next digit would make it 100 or more
        LDA BI          ; BI = 10 BI + the digit: (4 BI + BI) x 2 + the digit
        ADD A
        ADD A
        ADD BI
        ADD A
        ADD D
        STA BI
        JMP FRD15
        LOOSE
FRD17:  LDA FCNT        ; DEXP = DEXP + BI, or - BI. DEXP is from -128 to 100 and BI from 0
        JZ  FRD18       ;   to 99, so the answer can be too big for a byte: then it is
        LDA DEXP        ;   127 or -128, which makes the number too big (?OV) or 0, as it is
        JN  FRD171
        ADD BI
        JNN FRD19
        LDA #127
        JMP FRD19
        LOOSE
FRD171: ADD BI
        JMP FRD19
        LOOSE
FRD18:  LDA DEXP
        JNN FRD181
        SUB BI
        JN  FRD19
        LDA #$80
        JMP FRD19
        LOOSE
FRD181: SUB BI
FRD19:  STA DEXP
FRD20:  LDA MH          ; Now T = M, rounded to 24 bits: as a decimal number with 32 bits of
        STA FA2         ;   mantissa it is 0.M x 2^32, and FPACK rounds it. (0 comes out 0)
        LDA ML
        STA FA1
        LDA MB
        STA FA0
        LDA MA
        STA FAG
        STC FAK,#0
        STC FAS,#0
        STC FAE,#160,#0
        CALL FPACK
        LDA TE
        JZ  FRD21       ; 0 stays 0
        CALL SCALE      ; and times 10^DEXP
        CALL MKWHOLE
FRD21:  LDA #0
        RET FREAD

; ---- M = 10 M + D ----
        LOOSE
M10:    LDA MA          ; P = 2 M
        ADD A
        STA P0
        LDA MB
        ADC A
        STA P1
        LDA ML
        ADC A
        STA P2
        LDA MH
        ADC A
        STA P3
        SHL P0          ; P = 4 M
        ROL P1
        ROL P2
        ROL P3
        LDA P0          ; M = M + P: 5 M
        ADDS MA
        LDA P1
        ADCS MB
        LDA P2
        ADCS ML
        LDA P3
        ADCS MH
        SHL MA          ; M = 2 M + D
        ROL MB
        ROL ML
        ROL MH
        LDA D
        ADDS MA
        LDA #0
        ADCS MB
        LDA #0
        ADCS ML
        LDA #0
        ADCS MH
        RET M10

; ============================================================
;  Printing a decimal number: the text of T's size, ending at BUFEND. BP is its first character
; ============================================================
; (A whole number is printed as in ROM bank 1's BASIC: fbasic.asm's NUMDIG does it. The sign is the
; caller's, too: this makes only the digits.)
;
; A number is printed with at most 6 digits, the way Microsoft's BASICs printed theirs: 2.5,
; .841471, 123456, .01, 1E+06, 1.23457E-05. Six digits is less than a decimal number holds
; (about 7.2), so a sum that comes out a little off prints as the number it should be: .1 + .2
; is not quite .3 in binary, but its first 6 digits are.
;
; The 6 digits: a number x is 0.d1d2d3d4d5d6 x 10^k, for a k that makes d1 not 0. Then
; x x 10^(6-k) is d1d2d3d4d5d6, a whole number from 100000 to 999999, and rounded to the
; nearest whole number it gives the digits. k is guessed first from x's exponent (the number
; of bits before its point, times log10(2), which is about 77/256). If the guess is one out,
; the whole number comes out with 5 digits or 7, and the guess is put right and it is done
; again. If it rounds up to 1000000, the digits are 100000 and k is one more: 999999.7 prints
; as 1E+06, as Microsoft's does.
;
; Then the digits are written out, with the 0s at the end left off. If k is from -1 to 6 the
; number is written plainly: 123000, 12.3, .123, .0123. Else it is d1.d2d3E+nn, with nn = k-1.
;
; The number is multiplied by 10^(6-k), and for a very small number that could be up to 10^44,
; which is more than the table has: so a number under 2^-96 is first multiplied by 10^38.

        MACRO TAKEF             ; take the number \1, below 65536, out of FB, or go to \2 if FB
        LDA FB0                 ;   is less than that
        SUB #<\1
        STA D3
        LDA FB1
        SBB #>\1
        STA D4
        LDA FB2
        SBB #0
        JC  \2
        STA FB2
        LDA D4
        STA FB1
        LDA D3
        STA FB0
        ENDM

        LOOSE
NUMTXT: LDA TX          ; the size
        AND #$7F
        STA M+
        STC RSG,#0      ; RSG: what to add to k at the end
        LDA TE
        SUB #32
        JNC NT1
        LDA #38         ; under 2^-96: times 10^38 first
        CALL KT/TENT
        CALL FMUL
        STC RSG,#-38+256
NT1:    LDA TL          ; keep x in M
        STA MA
        LDA TH
        STA MB
        LDA TX
        STA ML
        LDA TE
        STA MH
        SUB #1          ; Guess k: with u = E-1, k = (77 u + 384) / 256 - 39. u x 77 is
        STA D3          ;   ((u x 8 + u) x 2 + u) x 4 + u, in D4:D3
        STA BI
        STC D4,#0
        STC FCNT,#3
NT2:    SHL D3          ; x 8
        ROL D4
        DEC FCNT
        JNZ NT2
        CALL NTADU      ; + u
        CALL NTDBL      ; x 2
        CALL NTADU      ; + u
        CALL NTDBL      ; x 4
        CALL NTDBL
        CALL NTADU      ; + u
        LDA D3          ; + 384
        ADD #$80
        LDA D4
        ADC #1
        SUB #39
        STA DEXP        ; k
NT3:    LDA MA          ; T = x
        STA TL
        LDA MB
        STA TH
        LDA ML
        STA TX
        LDA MH
        STA TE
        LDA #6          ; times 10^(6-k)
        SUB DEXP
        JN  NT4
        CALL KT/TENT
        CALL FMUL
        JMP NT5
        LOOSE
NT4:    STA D           ; (or divided by 10^(k-6))
        LDA #0
        SUB D
        CALL KT/TENT
        CALL FDIV
NT5:    CALL UNPT       ; Round it to a whole number, N in FB2 FB1 FB0. Its mantissa is a
        LDA FBE         ;   whole number of 24 bits, and the number is that x 2^(E-152): so
        SUB #152        ;   it moves down 152-E bits, and the last bit out says whether to
        JC  NT6         ;   round up. (E is 152 or more: N is 2^23 or more, far too big)
        INC DEXP
        JMP NT3
        LOOSE
NT6:    LDA #152
        SUB FBE
        STA FCNT
NT7:    SHR0 FB2
        ROR FB1
        ROR FB0
        DEC FCNT        ; (DEC leaves the carry as it is)
        JNZ NT7
        LDA #0          ; + the last bit out
        ADCS FB0
        LDA #0
        ADCS FB1
        LDA #0
        ADCS FB2
        LDA FB0         ; N less than 100000: k was one too big
        SUB #$A0
        LDA FB1
        SBB #$86
        LDA FB2
        SBB #$01
        JNC NT8
        DEC DEXP
        JMP NT3
        LOOSE
NT8:    LDA FB0         ; N more than 1000000: k was one too small
        SUB #$41
        LDA FB1
        SBB #$42
        LDA FB2
        SBB #$0F
        JC  NT9
        INC DEXP
        JMP NT3
        LOOSE
NT9:    LDA FB0         ; N just 1000000: it is 100000, and k one more
        XOR #$40
        JNZ NT10
        LDA FB1
        XOR #$42
        JNZ NT10
        LDA FB2
        XOR #$0F
        JNZ NT10
        STC FB2,#$01,#$86
        STC FB0,#$A0
        INC DEXP
NT10:   LDA RSG         ; k as it is for x itself
        ADDS DEXP
        CALL NTTAKE,NT17

; ---- take the number in FB2 FB1 FB0 apart into six digits, as characters, in P0 to P5. DCNT = P5 ----
        LOOSE
NTTAKE: STC P0,#'0',#'0' ; The six digits, into P0 to P5: each starts as a 0, and counts how
        STC P2,#'0',#'0' ;   often its power of ten goes into N
        STC P4,#'0'
NT11:   LDA FB0                   ; 100000, which is $0186A0
        SUB #$A0
        STA D3
        LDA FB1
        SBB #$86
        STA D4
        LDA FB2
        SBB #$01
        JC  NT12
        STA FB2
        LDA D4
        STA FB1
        LDA D3
        STA FB0
        INC P0
        JMP NT11
        LOOSE
NT12:   TAKEF 10000,NT13
        INC P1
        JMP NT12
        LOOSE
NT13:   TAKEF 1000,NT14
        INC P2
        JMP NT13
        LOOSE
NT14:   TAKEF 100,NT15
        INC P3
        JMP NT14
        LOOSE
NT15:   LDA FB0                   ; 10
        SUB #10
        JC  NT16
        STA FB0
        INC P4
        JMP NT15
        LOOSE
NT16:   ADD #'0'+10               ; what is left is the last digit
        STA P5
        STC DCNT,#P5
        RET NTTAKE
        LOOSE
NT17:   LML DCNT        ; DCNT: where the last digit is that is not a 0
        LDA M+
        SUB #'0'
        JNZ NT18
        DEC DCNT
        JMP NT17        ; (P0 is never 0)
        LOOSE
NT18:   STC BP,#BUFEND  ; Now the text, from its end back
        LDA DEXP        ; k from -1 to 6: written plainly
        ADD #1
        JN  NTE
        SUB #8
        JNN NTE
        LDA DCNT        ; how many digits: DCNT - P0 + 1
        SUB #P0-1
        STA D3
        LDA DEXP        ; k - that: 0 or more, and there are that many 0s after them
        SUB D3
        JN  NT20
        STA BI
        CALL NTZER
        LDA DCNT
        JMP NT21
        LOOSE
NT20:   LDA DEXP        ; k from 1: the digits after the point, the point, then those before
        JZ  NT22
        JN  NT22
        ADD #P0
        STA FCNT
        LDA DCNT
        STA BJ
        CALL NTDGS
        LDA #'.'
        CALL NTPUT
        LDA DEXP
        ADD #P0-1
NT21:   STA BJ
        STC FCNT,#P0
        CALL NTDGS
        RET NUMTXT
        LOOSE
NT22:   LDA DCNT        ; k 0 or -1: the digits, -k 0s, and the point
        STA BJ
        STC FCNT,#P0
        CALL NTDGS
        LDA #0
        SUB DEXP
        STA BI
        CALL NTZER
        LDA #'.'
        CALL NTPUT
        RET NUMTXT
        LOOSE
NTE:    LDA DEXP        ; d1.d2d3E+nn, nn = k-1: its two digits first
        SUB #1
        STA D3
        STC D4,#'+'
        JNN NTE1
        STC D4,#'-'
        LDA #0
        SUBS D3
NTE1:   STC BI,#'0'     ; BI: the tens
NTE2:   LDA D3
        SUB #10
        JC  NTE3
        STA D3
        INC BI
        JMP NTE2
        LOOSE
NTE3:   LDA D3
        ADD #'0'
        CALL NTPUT
        LDA BI
        CALL NTPUT
        LDA D4
        CALL NTPUT
        LDA #'E'
        CALL NTPUT
        LDA DCNT        ; the digits after the first, and the point, if there are any
        SUB #P0
        JZ  NTE4
        LDA DCNT
        STA BJ
        STC FCNT,#P1
        CALL NTDGS
        LDA #'.'
        CALL NTPUT
NTE4:   LDA P0
        CALL NTPUT
        RET NUMTXT

; ---- put A in front of the text. (LML BP comes after LDA D, because loading A from a cell points MAR at
;      that cell; LML leaves A as it is) ----
        LOOSE
NTPUT:  STA D
        DEC BP
        LDA D
        LML BP
        STA M+
        RET NTPUT

; ---- the digits from the cell BJ points to, down to the cell FCNT points to, in front of the text ----
        LOOSE
NTDGS:  LML BJ
        LDA M+
        CALL NTPUT
        LDA BJ
        SUB FCNT
        JZ  NTDG9
        DEC BJ
        JMP NTDGS
        LOOSE
NTDG9:  RET NTDGS

; ---- BI 0s in front of the text ----
        LOOSE
NTZER:  LDA BI
        JZ  NTZ9
        LDA #'0'
        CALL NTPUT
        DEC BI
        JMP NTZER
        LOOSE
NTZ9:   RET NTZER

; ---- for the guess at k: D4:D3 = D4:D3 + BI, and D4:D3 = 2 x D4:D3 ----
        LOOSE
NTADU:  LDA BI
        ADDS D3
        LDA #0
        ADCS D4
        RET NTADU
        LOOSE
NTDBL:  SHL D3
        ROL D4
        RET NTDBL
