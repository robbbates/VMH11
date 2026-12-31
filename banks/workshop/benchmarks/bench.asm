; ============================================================
;  BENCH: the benchmarks in VMH11's own instructions, for a ROM bank of their own.
;  One key runs one, and it says DONE when it ends: time it with a watch.
;
;       S       BYTE's sieve of September 1981: ten times round, 1899 primes
;       M       the Mandelbrot set of B8Script's MANDEL.B8S: the same picture to the character
;       P       pi to 100 digits, by the same spigot as B8Script's PI.B8S
;       1 to 7  Rugg and Feldman's benchmarks of 1977, each 100 times
;
;  They are written to be read, and to do the work the way that the other versions do it. So the sieve
;  sets, tests and clears each flag by itself, and nothing is unrolled. A faster one could be written.
;  This ROM is only for measuring: the ROM bank is free if something else wants it.
;
;  A number of 16 bits is two cells, the low half first: XL and XH are X. After an instruction with a
;  register MAR is on the cell after it, so what works on XL often leaves MAR on XH. Then LMP makes
;  MAR = X: it takes the high half from the cell at MAR, and the low half from A.
; ============================================================

; ---- page $FE: cells. The first 16 are the registers. Each program has its own names for them
; for the routines MUL and DIV, and what calls them
N0      = $00           ; N: what is multiplied or divided, and the answer
N1      = $01
D0      = $02           ; D: what it is multiplied or divided by
D1      = $03
R0      = $04           ; R: what is left of a division. In MUL, the sum so far
R1      = $05
BITS    = $06           ; counts the rounds, up to 0
; ---- the sieve
PRL     = $00           ; PR: the prime
PRH     = $01
KL      = $02           ; K: the address of the flag to clear
KH      = $03
XL      = $08           ; X: the address of the flag that is looked at
XH      = $09
; ---- the Mandelbrot set
PL      = $00           ; P: a product of two bytes. PL starts as one of the two
PH      = $01
MX      = $02           ; |x|, once it is known to be 128 or less
MY      = $03           ; |y|
X0      = $04           ; x and y themselves: 64 is 1.0
X1      = $05
Y0      = $06
Y1      = $07
; ---- pi
Q       = $00           ; q, the carry from cell to cell. It is never more than 31, but for the last cell
W0      = $01           ; W: 10 a(i) + q i, and what is left as it is divided
W1      = $02
E0      = $03           ; E: the divisor times 16, 8, 4, 2, 1
E1      = $04
I0      = $05           ; I: the cell's number
I1      = $06
; (XL and XH again: the address of a(i))
; ---- Rugg and Feldman's K, A and L
K0      = $08
K1      = $09
A0      = $0A
A1      = $0B
L0      = $0C
; ---- the text being printed
TP      = $0F
; ---- the rest are plain cells
CH      = $10           ; the byte that TX sends
ROUND   = $11           ; times round, counted up to 0
CNTL    = $12           ; how many primes
CNTH    = $13
WHICH   = $14           ; Rugg and Feldman's: which of the seven
U0      = $15           ; the Mandelbrot set's point: u and v
U1      = $16
V0      = $17
V1      = $18
ROW     = $19
COL     = $1A
STEP    = $1B           ; how often z may still be squared
SQ0     = $1C           ; SQ: x x / 64
SQ1     = $1D
SIGN    = $1E
UD      = $1F           ; what u goes on by, 2 and 3 in turn
DD0     = $20           ; pi: the divisor 2i-1
DD1     = $21
TODO    = $22           ;   passes left
OUT     = $23           ;   digits printed
HELD    = $24           ;   the held digit, or $FF for none yet
NINES   = $25           ;   how many 9s are held behind it
DIG     = $26
KEEP    = $27
COUNT   = $28           ;   five bits, counted up to 0
S0      = $29           ; for MUL and DIV: a copy of D, or a byte that may not be wanted
S1      = $2A
DIGITS  = $80           ; the digits of a number, up from here
        RETURNS $50,$6F

; ---- the UART
RBR     = $F8
DLM     = $F9
FCR     = $FA
LCR     = $FB
MCR     = $FC
LSR     = $FD

; ---- memory
TXT     = $0200         ; what this ROM says
PARK    = 7             ; a page where the high half of a pointer waits: see where pi stores a(i)
SQL     = $0400         ; n n / 64 for n = 0 to 128: the low bytes,
SQH     = $0500         ;   and the high ones, which are 0 but for the last
SHADES  = $0600         ; the characters of the Mandelbrot set
ARRAY   = $0800         ; Rugg and Feldman's M(5)
CELLS   = $1000         ; pi's array: 351 numbers of 16 bits
FLAGS   = $2001         ; the sieve's 8,191 flags. The last one is at $3FFF, so that "past the end" is
ENDPAGE = $40           ;   seen in the high half alone

NEVER   = $FF
TIMES   = 256           ; a cell that is TIMES-n is 0 after n INCs

; ---- macros
        MACRO SAY               ; print a text
        LDA #<\1
        CALL PRINT
        ENDM

; ============================================================
;  Power on
; ============================================================
        LDA #$83                ; UART: 115,200 baud, 8 bits, no parity, FIFOs, and flow control
        STA LCR
        STA FCR
        LDA #4
        STA RBR
        LDA #0
        STA DLM
        LDA #$03
        STA LCR
        LDA #$22
        STA MCR
        INCLUDE ../../shared/clean.asm  ; a clean screen
        AT   TXT
M_HI    = HERE
        TEXT "VMH11 BENCH, in the machine's own code\r\n"
        TEXT "S sieve x 10  M Mandelbrot  P pi  1-7 Rugg and Feldman x 100\r\n\0"
M_ASK   = HERE
        TEXT "\r\n> \0"
M_DONE  = HERE
        TEXT " DONE\r\n\0"
M_SIEVE = HERE
        TEXT "10 iterations\r\n\0"
M_PRIME = HERE
        TEXT " primes\0"
        AT   SHADES             ; the shade for 1, 2, 3 ... squarings that were left. 0: it never got away
        TEXT "@@&#%ox*+=~-;:,. "
        SAY M_HI

MAIN:   SAY M_ASK
MAIN1:  LDA LSR                 ; wait for a key
        AND #1
        JZ  MAIN1
        LDA RBR
        STA KEEP
        CALL TX                 ; (it is shown)
        CALL CRLF
        LDA KEEP
        AND #$DF                ; a small letter is a capital too
        XOR #'S'
        JZ  SIEVE
        LDA KEEP
        AND #$DF
        XOR #'M'
        JZ  MANDEL
        LDA KEEP
        AND #$DF
        XOR #'P'
        JZ  PI
        LDA KEEP
        SUB #'1'
        STA WHICH
        SUB #7                  ; carry: it was 1 to 7
        JC  RUGG
        SAY M_HI
        JMP MAIN

DONE:   SAY M_DONE
        JMP MAIN

; ============================================================
;  S: the sieve. Flag i stands for the number 2i+3
; ============================================================
SIEVE:  SAY M_SIEVE
        LDM ROUND
        STI #TIMES-10
; ---- for (i = 0; i <= size; i++) flags[i] = true
SV1:    LDM CNTL
        STI #0
        STI #0
        LDM XL
        STI #<FLAGS
        STI #>FLAGS
SV2:    LDA XL+                 ; A = XL, and MAR is on XH: so LMP makes MAR = X
SV2A:   LMP
        STI #1
        INC XL                  ; and so it is after this INC
        JNZ SV2A
        INC XH
        XOR #ENDPAGE
        JNZ SV2
; ---- for (i = 0; i <= size; i++) if (flags[i]) ...
        LDM XL
        STI #<FLAGS
        STI #>FLAGS
SV3:    LDA XL+
SV3A:   LMPA
        JNZ SV6
SV4:    INC XL
        JNZ SV3A
        INC XH
        XOR #ENDPAGE
        JNZ SV3
        INC ROUND
        JNZ SV1
        LDA CNTL
        STA N0
        LDA CNTH
        STA N1
        CALL NUMBER
        SAY M_PRIME
        JMP DONE
; ---- prime = i + i + 3. As X = i + $2001, that is 2X + 1 - $4000
SV6:    LDA #$80                ; carry on: the 1
        ADD A
        LDA XL
        ADC A
        STA PRL
        LDA XH
        ADC A
        SUB #$40
        STA PRH
        INC CNTL                ; count = count + 1
        JNZ SV7
        INC CNTH
; ---- for (k = i + prime; k <= size; k += prime) flags[k] = false
SV7:    LDA XL
        STA KL
        LDA XH
        STA KH
SV8:    LDA PRL
        ADDS KL
        LDA PRH
        ADCS KH
        SUB #ENDPAGE
        JNC SV4                 ; past the end
        LDA KL+
        LMP
        STI #0
        JMP SV8

; ============================================================
;  M: the Mandelbrot set, 78 x 22. 64 is 1.0. u goes from -141 by 2 and 3 in turn, v from -77 by 7.
;  z = z z + c, until z is past 2 from 0, or 16 times. The arithmetic is that of MANDEL.B8S:
;       x x / 64 and y y / 64, cut off. z has got away if |x| or |y| is past 128, or the two sum past 256
;       x = x x / 64 - y y / 64 + u
;       y = x y / 32 + v, cut off towards 0
; ============================================================
NEG77   = 65536-77
NEG141  = 65536-141
MANDEL: CALL SQUARES
        LDM ROW
        STI #TIMES-22
        LDM V0
        STI #<NEG77
        STI #>NEG77
MB1:    LDM U0                  ; a row
        STI #<NEG141
        STI #>NEG141
        LDM COL
        STI #TIMES-78
        LDM UD
        STI #2
MB2:    LDA U0                  ; a point. The first step from z = 0 is z = c
        STA X0
        LDA U1
        STA X1
        LDA V0
        STA Y0
        LDA V1
        STA Y1
        LDM STEP
        STI #16
; ---- |x| and |y|. If one is past 128, z has got away
MB3:    LDM SIGN
        STI #0
        LDA X1
        JN  MB4
        JNZ MB9
        LDA X0
        JMP MB5
MB4:    INC SIGN
        LDA #0                  ; 0 - x
        SUB X0
        STA MX
        LDA #0
        SBB X1
        JNZ MB9
        LDA MX
MB5:    STA MX
        SUB #129
        JNC MB9
        LDA Y1
        JN  MB6
        JNZ MB9
        LDA Y0
        JMP MB7
MB6:    INC SIGN                ; (two minuses make 2: bit 0 is the product's sign)
        LDA #0
        SUB Y0
        STA MY
        LDA #0
        SBB Y1
        JNZ MB9
        LDA MY
MB7:    STA MY
        SUB #129
        JNC MB9
; ---- SQ = x x / 64. And if SQ + y y / 64 is past 256, z has got away
        LML MX,#>SQL
        LDA M+
        STA SQ0
        LML MX,#>SQH
        LDA M+
        STA SQ1
        LML MY,#>SQL
        LDA M+
        STA PL                  ; (PL and PH hold y y / 64 for a moment)
        LML MY,#>SQH
        LDA M+
        STA PH
        LDA SQ0
        ADD PL
        STA KEEP
        LDA SQ1
        ADC PH
        JZ  MB10                ; 255 or less
        XOR #1
        JNZ MB9
        LDA KEEP
        JZ  MB10                ; 256 just
MB9:    LML STEP,#>SHADES       ; z has got away: the shade is by the squarings that were left
        JMP MB13
; ---- x = SQ - y y / 64 + u
MB10:   LDA SQ0
        SUB PL
        STA X0
        LDA SQ1
        SBB PH
        STA X1
        LDA U0
        ADDS X0
        LDA U1
        ADCS X1
; ---- P = |x| |y|: eight times, if the lowest bit of one is on, add the other. The bits of |y| go out
;      of PL on the right as those of the product come in on the left
        LDA MY
        STA PL
        LDM PH
        STI #0
        LDM KEEP
        STI #TIMES-8
MB11:   LDA PL
        SHR A
        STA PL
        LDA PH
        JNC MB12
        ADD MX
MB12:   SHR A
        STA PH
        INC KEEP
        JNZ MB11
        LDA PL
        SHR A
        STA PL
; ---- P / 32 is P times 8, without its low byte. It may be 256 or 257, so there is a bit over
        LDA PL
        ADD A
        STA PL
        LDA PH
        ADC A
        STA PH
        LDA PL
        ADD A
        STA PL
        LDA PH
        ADC A
        STA PH
        LDA PL
        ADD A
        LDA PH
        ADC A
        STA PH                  ; PH is the low byte of the answer,
        LDA #0
        ADC A
        STA PL                  ;   and PL the high one
        LDA SIGN
        SHR A
        JC  MB14
        LDA V0                  ; y = that + v
        ADD PH
        STA Y0
        LDA V1
        ADC PL
        STA Y1
        JMP MB15
MB14:   LDA V0                  ; y = v - that
        SUB PH
        STA Y0
        LDA V1
        SBB PL
        STA Y1
MB15:   DEC STEP
        JNZ MB3
        LML #0,#>SHADES         ; it never got away
MB13:   LDA M+
        CALL TX
        LDA UD                  ; u goes on by 2, by 3, by 2 ...
        ADDS U0
        LDA #0
        ADCS U1
        LDA UD
        XOR #1
        STA UD
        INC COL
        JNZ MB2
        CALL CRLF
        LDA #7
        ADDS V0
        LDA #0
        ADCS V1
        INC ROW
        JNZ MB1
        JMP DONE

; ---- the table of n n / 64, for n = 0 to 128. n n grows by 2n+1 from one n to the next: it is in A0 and A1
SQUARES: LDM XL                 ; n
        STI #0
        LDM A0
        STI #0
        STI #0
SQ2:    LDA A0                  ; n n / 64 is n n times 4, without its low byte
        ADD A
        STA D0
        LDA A1
        ADC A
        STA D1
        LDA #0                  ; (the bits that go out at the top)
        ADC A
        STA R0
        LDA D0
        ADD A
        LDA D1
        ADC A
        LML XL,#>SQL
        STA M+
        LDA R0
        ADC A
        LML XL,#>SQH
        STA M+
        LDA #$80                ; n n + n + n + 1
        ADD A
        LDA XL
        ADC A
        STA D0
        LDA #0
        ADC A
        STA D1
        LDA D0
        ADDS A0
        LDA D1
        ADCS A1
        INC XL
        XOR #129
        JNZ SQ2
        RET SQUARES

; ============================================================
;  P: pi to 100 digits, by the spigot of Rabinowitz and Wagon.
;       pi = 2 + 1/3 (2 + 2/5 (2 + 3/7 (2 + ...)))
;  An array of 351 cells starts at 2 each. A pass goes from the last cell to the first:
;       x = 10 a(i) + q i      a(i) = x mod (2i-1)      q = x / (2i-1)
;  and the q that comes out of the first cell is the next digit. It may be a 10, and then the digits
;  before it have to go up by 1: so a digit is held, and the 9s after it are counted.
; ============================================================
LAST    = 351                   ; (100 + 5) * 10 / 3 + 1
NLAST   = 65536-LAST
ENDCELL = CELLS+LAST+LAST-2     ; where a(351) is
ENDDIV  = LAST+LAST-1
PI:     LDM XL
        STI #<CELLS
        STI #>CELLS
        LDM I0
        STI #<NLAST
        STI #>NLAST
PI1:    LDA XL+
        LMP
        STI #2
        STI #0
        LDA #2
        ADDS XL
        LDA #0
        ADC XH
        STA XH
        INC I0
        JNZ PI1
        INC I1
        JNZ PI1
        LDM OUT
        STI #0
        LDM HELD
        STI #NEVER
        STI #0                  ; (NINES)
; ---- a pass
PI2:    LDM XL
        STI #<ENDCELL
        STI #>ENDCELL
        LDM I0
        STI #<LAST
        STI #>LAST
        LDM DD0
        STI #<ENDDIV
        STI #>ENDDIV
        LDM Q
        STI #0
; ---- W = q i. q has five bits: the highest first, W doubles each time and i is added if the bit is on
PI3:    LDA Q
        ADD A                   ; the five bits go to the top
        ADD A
        ADD A
        STA Q
        LDM W0
        STI #0
        STI #0
        LDM COUNT
        STI #TIMES-5
PI4:    LDA W0
        ADD A
        STA W0
        LDA W1
        ADC A
        STA W1
        LDA Q
        ADD A
        STA Q
        JNC PI5
        LDA I0
        ADDS W0
        LDA I1
        ADCS W1
PI5:    INC COUNT
        JNZ PI4
; ---- W = W + 10 a(i): a is taken as E, and E times 2 and times 8 go in
        LDA XL+
        LMPA
        STA CH
        LDA XL+
        LMP
        INM
        LDA M+
        STA E1
        LDA CH
        ADD A
        STA E0
        LDA E1
        ADC A
        STA E1
        LDA E0
        ADDS W0
        LDA E1
        ADCS W1
        LDA E0
        ADD A
        STA E0
        LDA E1
        ADC A
        STA E1
        LDA E0
        ADD A
        STA E0
        LDA E1
        ADC A
        STA E1
        LDA E0
        ADDS W0
        LDA E1
        ADCS W1
; ---- the first cell is divided by 1: q is W
        LDA I0
        XOR #1
        OR  I1
        JZ  PI9
; ---- q = W / E, and W is what is left. The answer has five bits, so E starts as 16 times the divisor
        LDA DD1
        STA E1
        LDA DD0
        ADD A
        STA E0
        LDA E1
        ADC A
        STA E1
        LDA E0
        ADD A
        STA E0
        LDA E1
        ADC A
        STA E1
        LDA E0
        ADD A
        STA E0
        LDA E1
        ADC A
        STA E1
        LDA E0
        ADD A
        STA E0
        LDA E1
        ADC A
        STA E1
        LDM Q
        STI #0
        LDM COUNT
        STI #TIMES-5
PI6:    LDA W0                  ; W - E: if it goes, the bit is a 1
        SUB E0
        STA CH
        LDA W1
        SBB E1
        JC  PI7
        STA W1
        LDA CH
        STA W0
        LDA #$80                ; carry on
        ADD A
        JMP PI8
PI7:    LDA #0                  ; carry off
        ADD A
PI8:    LDA Q
        ADC A
        STA Q
        LDA E1                  ; E = E / 2. (q is below 32, so its shift left no carry to come in at the top)
        SHR A
        STA E1
        LDA E0
        SHR A
        STA E0
        INC COUNT
        JNZ PI6
; ---- a(i) = W. Then the cell before it
        LDA XH                  ; A can hold the byte or the page that it goes to, not both. So the page waits
        LML XL,#PARK            ;   in page PARK, once for each byte, and LMH M+ fetches it from there
        STA M+
        STA M+
        LDA W0
        LML XL,#PARK
        LMH M+
        STA M+
        LDA W1
        LML XL,#PARK
        INM
        LMH M+
        STA M+
        LDA #-2
        ADDS XL
        JC  PI10
        LDA #-1
        ADD XH
        STA XH
PI10:   LDA #-2                 ; the divisor goes down by 2, and i by 1
        ADDS DD0
        LDA #-1
        ADCS DD1
        LDA #-1
        ADDS I0
        LDA #-1
        ADCS I1
        JMP PI3
; ---- the first cell: W is at most 110 or so. The digit is W / 10, and a(1) = W mod 10
PI9:    LDM DIG
        STI #0
PI11:   LDA W0
        SUB #10
        JC  PI12
        STA W0
        INC DIG
        JMP PI11
PI12:   LDA W0
        LML #<CELLS,#>CELLS
        STA M+
        STI #0
        LDA DIG
        XOR #9
        JNZ PI13
        INC NINES
        JMP PI2
PI13:   LDA DIG
        XOR #10
        JNZ PI16
; ---- a 10: the held digit goes up by 1, and the 9s after it are 0s. A 0 is held
        LDA HELD
        ADD #1
        CALL DIGIT
PI14:   LDA NINES
        JZ  PI15
        LDA #0
        CALL DIGIT
        DEC NINES
        JMP PI14
PI15:   LDM HELD
        STI #0
        JMP PI18
; ---- a digit below 9: the held one is right, and so are its 9s. This one is held
PI16:   LDA HELD
        JN  PI17
        CALL DIGIT
PI17:   LDA NINES
        JZ  PI19
        LDA #9
        CALL DIGIT
        DEC NINES
        JMP PI17
PI19:   LDA DIG
        STA HELD
PI18:   LDA OUT
        SUB #100
        JC  PI2
        JMP DONE

; ---- print the digit in A, if fewer than 100 are out. A point follows the 3, and a space every 10 decimals
DIGIT:  STA KEEP
        LDA OUT
        SUB #100
        JNC DIGIT3
        LDA KEEP
        ADD #'0'
        CALL TX
        INC OUT
        XOR #1
        JNZ DIGIT1
        LDA #'.'
        CALL TX
        RET DIGIT
DIGIT1: LDA OUT                 ; 11, 21, 31 ...: ten more decimals are out
        SUB #1
DIGIT2: SUB #10
        JZ  DIGIT4
        JNC DIGIT2
        RET DIGIT
DIGIT4: LDA OUT
        XOR #51
        JNZ DIGIT5
        CALL CRLF               ; a new line after fifty
        RET DIGIT
DIGIT5: LDA #' '
        CALL TX
DIGIT3: RET DIGIT

; ============================================================
;  1 to 7: Rugg and Feldman's benchmarks, each 100 times. Numbers are whole, of 16 bits, and * and /
;  are the two routines below, as a compiler would have it: even K/2 is a division.
; ============================================================
        MACRO LOADK             ; N = K, for MUL or DIV
        LDA K0
        STA N0
        LDA K1
        STA N1
        ENDM
RUGG:   LDM ROUND
        STI #TIMES-100
RF0:    LDM K0
        STI #0
        STI #0
        LDA WHICH
        JZ  RF1
        SUB #1
        JZ  RF2
        SUB #1
        JZ  RF3
        SUB #1
        JZ  RF4
        SUB #1
        JZ  RF5
        JMP RF6
RFEND:  INC ROUND
        JNZ RF0
        LDA WHICH               ; print what came out: K for the first two, and A for the others
        SUB #2
        JC  RFEND1
        LDA A0
        STA K0
        LDA A1
        STA K1
RFEND1: LOADK
        CALL NUMBER
        JMP DONE

        MACRO UPK               ; K = K + 1, and go on at the label on the next line
        INC K0
        JNZ \1
        INC K1
        ENDM
        MACRO AGAIN             ; IF K < 1000 THEN go to
        LDA K0
        SUB #<1000
        LDA K1
        SBB #>1000
        JC  \1
        JMP RFEND
        ENDM
        MACRO NUMD              ; D = a number
        LDM D0
        STI #<\1
        STI #>\1
        ENDM

; ---- 1: FOR K=1 TO 1000: NEXT K.    2: K=K+1: IF K<1000 THEN go round. As machine code they are the same
RF1:    JMP RF2
RF2:    UPK RF2U
RF2U:   AGAIN RF2

; ---- 3: and A = K/K*K+K-K
RF3:    UPK RF3U
RF3U:   LOADK
        CALL KTOD
        CALL DIV
        CALL MUL                ; (D is still K)
        LDA K0
        ADDS N0
        LDA K1
        ADCS N1
        LDA N0
        SUB K0
        STA A0
        LDA N1
        SBB K1
        STA A1
        AGAIN RF3
KTOD:   LDA K0
        STA D0
        LDA K1
        STA D1
        RET KTOD

; ---- 4: and A = K/2*3+4-5
RF4:    UPK RF4U
RF4U:   CALL SUM4
        AGAIN RF4
SUM4:   LOADK
        NUMD 2
        CALL DIV
        NUMD 3
        CALL MUL
        LDA #4
        ADDS N0
        LDA #0
        ADCS N1
        LDA N0
        SUB #5
        STA A0
        LDA N1
        SBB #0
        STA A1
        RET SUM4

; ---- 5: and a GOSUB to a RETURN
RF5:    UPK RF5U
RF5U:   CALL SUM4
        CALL NOTHING
        AGAIN RF5
NOTHING: RET NOTHING

; ---- 6: and FOR L=1 TO 5: NEXT L.    7: and in that, M(L)=A
RF6:    UPK RF6U
RF6U:   CALL SUM4
        CALL NOTHING
        LDM L0
        STI #1
        LDA WHICH
        XOR #6
        JZ  RF7
RF6B:   INC L0
        SUB #6
        JC  RF6B
        JMP RF8
RF7:    LDA L0                  ; the address of M(L): two bytes for each
        ADD A
        STA KEEP
        LDA A0
        LML KEEP,#>ARRAY
        STA M+
        INC KEEP
        LDA A1
        LML KEEP,#>ARRAY
        STA M+
        INC L0
        SUB #6
        JC  RF7
RF8:    AGAIN RF6

; ---- N = N * D, the low 16 bits. As long as N is not 0: if its lowest bit is on, add D to the sum. Then N / 2 and D * 2
MUL:    LDM R0
        STI #0
        STI #0
        LDA D0                  ; (D is kept for who called: this works on a copy, in S)
        STA S0
        LDA D1
        STA S1
MUL1:   LDA #0                  ; carry off
        ADD A
        LDA N1
        SHR A
        STA N1
        LDA N0
        SHR A
        STA N0
        JNC MUL2
        LDA S0
        ADDS R0
        LDA S1
        ADCS R1
MUL2:   LDA S0
        ADD A
        STA S0
        LDA S1
        ADC A
        STA S1
        LDA N0
        OR  N1
        JNZ MUL1
        LDA R0
        STA N0
        LDA R1
        STA N1
        RET MUL

; ---- N = N / D, and R what is left. Sixteen times: N moves left into R, and if D goes into R a 1 comes into N
DIV:    LDM R0
        STI #0
        STI #0
        LDM BITS
        STI #TIMES-16
DIV1:   LDA N0
        ADDS N0
        LDA N1
        ADCS N1
        LDA R0
        ADCS R0
        LDA R1
        ADCS R1
        LDA R0
        SUB D0
        STA S0
        LDA R1
        SBB D1
        JC  DIV2
        STA R1
        LDA S0
        STA R0
        INC N0
DIV2:   INC BITS
        JNZ DIV1
        RET DIV

; ============================================================
;  The terminal
; ============================================================
; ---- print N, by dividing it by 10 again and again: the digits come last first
NUMBER: LDM L0
        STI #DIGITS
NUMB1:  NUMD 10
        CALL DIV
        LDA R0
        ADD #'0'
        PUSH L0
        LDA N0
        OR  N1
        JNZ NUMB1
NUMB2:  POP L0
        CALL TX
        LDA L0
        XOR #DIGITS
        JNZ NUMB2
        RET NUMBER

TX:     STA CH                  ; send A
TX1:    LDA LSR
        AND #$20
        JZ  TX1
        LDA CH
        STA RBR
        RET TX
PRINT:  STA TP                  ; send the text at A, in page TXT
PRINT1: LML TP,#>TXT
        LDA M+
        JZ  PRINT2
        CALL TX
        INC TP
        JMP PRINT1
PRINT2: RET PRINT
CRLF:   LDA #13
        CALL TX
        LDA #10
        CALL TX
        RET CRLF
