; ============================================================
;  The functions, in the short instructions of ops.asm. EVAL starts one with IP at its S_ label. Its arguments lie in VSTK, ten bytes each: 0 is the first,
;  10 the second, and so on. What it leaves in V is its value, and it ends with ANSWER, or with a jump to machine code that has it
; ============================================================
S_SUM   = HERE
        LDN  0
        GO   SAGG
S_MIN   = HERE
        LDN  4                  ; (what FCMP says if a new one is to be taken: the old one is more)
        GO   SAGG
S_MAX   = HERE
        LDN  1
        GO   SAGG
S_AVG   = HERE
        LDN  8
        GO   SAGG
S_COUNT = HERE
        LDN  16
        GO   SAGG
S_COUNTA = HERE
        LDN  17
        GO   SAGG
S_AND   = HERE
        LDN  18
        GO   SAGG
S_OR    = HERE
        LDN  19
SAGG    = HERE
        ST   AGF
        LDN  0
        STD  AGN                ; how many numbers,
        STD  AGA                ;   cells that are not empty,
        STD  AGZ                ;   and zeros
        MOV  ARGP,ARG
        CODEAT AGG1
AGGEND  = HERE                  ; ---- and all are done
        LD   AGF
        ANDN 16
        IFNZ AGG2A
        LDD  AGN
        IFNZ AGG2B
        NAT  ZEROV              ; there was no number
        NAT  VTOW
AGG2B   = HERE
        LD   AGF
        IFIS 8,AGG2C
        NATAT VTOW,WTOV
        ANSWER
AGG2C   = HERE                  ; AVERAGE: by how many
        MOVD N0,AGN
        SET  N2,0
        NATAT ATOV,NTOV
        NAT  LOOK
        NAT  FDIV
        ANSWER
AGG2A   = HERE
        LD   AGF
        IFIS 17,AGG2D
        IFIS 16,AGG2E
        IFIS 18,AGG2F
        LDD  AGZ                ; OR: not only zeros
        FROMD AGN
        IFZ  SBOOL
STRUE   = HERE
        LDN  1
SBOOL   = HERE
        NAT  BOOLV
        ANSWER
AGG2F   = HERE                  ; AND: no zero
        LDD  AGZ
        IFZ  STRUE
        LDN  0
        GO   SBOOL
AGG2D   = HERE
        MOVD AGN,AGA
AGG2E   = HERE
        MOVD N0,AGN
        CODEAT FNN

SNA     = HERE
        CODEAT FNNA
; ---- COUNTIF and SUMIF. What is looked for: "food", 5, ">=10", "<>x"
S_COUNTIF = HERE
        LDN  0
        GO   SIF
S_SUMIF = HERE
        LDN  1
SIF     = HERE
        ST   AGF
        LD   ARG                ; only a block will do
        HI   VSTK
        BYTE
        IFNOT 3,SNA
        LDN  10
        NAT  ARGV
        IFZ  SNA
        SET  CRIT,0
        LD   VT
        IFNOT 1,SIF3
SIF1    = HERE                  ; a text: take < = > off its front
        LD   FA+2
        IFZ  SIF3
        LDD  FA
        BYTE
        IFIS '<',SIFL
        IFIS '=',SIFE
        IFNOT '>',SIF2
        LDN  4
        GO   SIFO
SIFL    = HERE
        LDN  1
        GO   SIFO
SIFE    = HERE
        LDN  2
SIFO    = HERE
        PLUS CRIT
        ST   CRIT
        INCD FA
        DECR FA+2
        GO   SIF1
SIF2    = HERE                  ; is what is left a number?
        NAT  VTOW
        NAT  TXTKEEP
        IFNZ SIF3
        NATAT VTOW,WTOV
SIF3    = HERE
        LD   CRIT
        IFNZ SIF4
        SET  CRIT,2
SIF4    = HERE
        LD   ARG                ; it goes back to its place
        ADDN 10
        ST   T
        SET  T2,VSTK
        NAT  SAVEV
        LD   ARG
        NAT  ITSET
        LDN  0
        STD  AGN
        MOVD AGA,IRL            ; (where the block starts)
        MOV  AGZ,IC1
        SUBN 1
        ST   IWH                ; (its walk begins in front of the first column)
        NAT  ZEROV              ; the sum so far is in S0
        LDN  S0
        NAT  SLV
        CODEAT SIF5
SIFEND  = HERE
        LD   AGF
        IFNZ SIFEN1
        FAR  AGG2E
SIFEN1  = HERE
        LDN  S0
        NAT  LDV
        ANSWER
SNUM    = HERE
        CODEAT FNNUM

; ---- VLOOKUP, MATCH and INDEX
S_VLOOK = HERE
        LDN  20                 ; which column of the block is wanted?
        NAT  ARGI
        LD   N0
        IFZ  SNUM
        ST   AGZ
        LD   ARG
        ADDN 10
        NAT  ITSET
        LD   IC1                ; look through the first one only
        PLUS AGZ
        SUBN 1
        ST   AGZ
        FROM IC2
        IFNEG SREF2
        MOV  IC2,IC1
        LDN  30
        NAT  LOOKUP
        MOVD RWL,AGN
        MOV  CC,AGZ
        CODEAT FNCELL
SREF2   = HERE
        CODEAT FNREF
S_MATCH = HERE
        LD   ARG
        ADDN 10
        NAT  ITSET
        LDN  20
        NAT  LOOKUP
        LDN  10                 ; how far is it from the first?
        NAT  ARGV
        LD   FA+2
        FROM AGA
        PLUSD AGN
        ADDN 1
        STD  N0
        LDD  FA
        FROMD N0
        STD  N0
        CODEAT FNN
S_INDEX = HERE
        SET  AGA,1              ; the row, and AGA: the column
        LDN  20
        NAT  ARGV
        IFZ  SIND1
        LDN  20
        NAT  ARGI
        MOV  AGA,N0
SIND1   = HERE
        LDN  10
        NAT  ARGI
        MOVD AGN,N0
        LDN  0
        NAT  ARGV
        LD   VT
        IFNOT 3,SREF
        LD   AGA                ; is that inside?
        PLUS FA+2
        SUBN 1
        ST   CC
        FROM FA+5
        IFNEG SREF
        LDD  FA
        PLUSD AGN
        SUBN 1
        STD  RWL
        FROMD FA+3
        IFNEG SREF
        CODEAT FNCELL
SREF    = HERE
        CODEAT FNREF

; ---- IF and IFERROR
S_IF    = HERE
        LDN  0
        NAT  ARGN
        LD   FA
        IFZ  SIFF1
        LDN  10
        GO   SIFF2
SIFF1   = HERE
        LDN  20
SIFF2   = HERE
        NAT  ARGV
        IFNZ SIFF3
        NAT  BOOLV
SIFF3   = HERE
        ANSWER
S_IFERR = HERE
        LDN  0
        NAT  ARGV
        LD   VT
        IFNOT 2,SIFF3
        LDN  10
        NAT  ARGV
        IFNZ SIFF3
        CODEAT FNEMPT

; ---- ROUND and INT
S_ROUND = HERE
        SET  AGF,0
        LDN  10
        NAT  ARGV
        IFZ  SROU1
        LDN  10
        NAT  ARGN
        LD   FA
        ANDN $80
        ST   AGZ
        LD   FA
        ANDN $7F
        ST   FA
        NAT  VTON
        MOV  AGF,N0
        LD   AGZ
        IFZ  SROU1
        SET  T,0
        LD   AGF
        FROM T
        ST   AGF
SROU1   = HERE
        LDN  0
        NAT  ARGN
        NAT  UNPK
        LD   DX                 ; so great a number has no more digits
        SUBN 15
        ANDN $80
        IFZ  SROU9
        MOV  DN,AGF
        NAT  RNDD
        NAT  PACK
        LD   AGF                ; 2 to 8 decimals: so many are shown, zeros too
        SUBN 2
        IFNEG SROU9
        SUBN 7
        IFPOS SROU9
        LD   VK
        ANDN $F0
        PLUS AGF
        ST   VK
SROU9   = HERE
        ANSWER
S_INT   = HERE
        LDN  0
        NAT  ARGN
        NAT  FLOOR
        ANSWER

; ---- texts
S_LEN   = HERE
        LDN  0
        NAT  ARGT
        LD   FA+2
        GO   SBYTE
S_MONTH = HERE
        NAT  ARGYMD
        LD   T3
        GO   SBYTE
S_DAY   = HERE
        NAT  ARGYMD
        LD   I
SBYTE   = HERE                  ; the answer is W, one byte
        NAT  ATOV
        ANSWER
S_YEAR  = HERE
        NAT  ARGYMD
        CODEAT FNN
S_MID   = HERE
        LDN  10                 ; from which letter,
        NAT  ARGI
        LD   N0
        IFZ  SNUM2
        ST   AGF
        LDN  20                 ;   and how many?
        NAT  ARGI
        LD   N1
        IFZ  SMID1
        SET  N0,$FF
SMID1   = HERE
        MOV  AGN,N0
        LDN  0
        NAT  ARGT
        LD   AGF                ; nothing of it is copied: V only begins further on, and is shorter
        SUBN 1
        ST   T
        FROM FA+2
        IFPOS SMID2
        LDN  0
SMID2   = HERE
        ST   FA+2
        FROM AGN
        IFPOS SMID3
        MOV  FA+2,AGN
SMID3   = HERE
        LD   T
        PLUSD FA
        STD  FA
        ANSWER
SNUM2   = HERE
        CODEAT FNNUM
S_FIND  = HERE
        SET  AGF,1
        LDN  20
        NAT  ARGV
        IFZ  SFIN1
        LDN  20
        NAT  ARGI
        LD   N0
        IFZ  SNUM2
        ST   AGF
SFIN1   = HERE
        LDN  10
        NAT  ARGT
        LDN  S0                 ; (ARGT may need W)
        NAT  SLV
        LDN  0
        NAT  ARGT
        LDN  S0
        NAT  LDW
        LD   AGF
        SUBN 1
        ST   I
        SET  CRIT,0             ; (capitals count)
        NAT  INSIDE
        IFZ  SFIN2
        NAT  ATOV
        ANSWER
SFIN2   = HERE
        LDN  <E_VAL
        CODEAT FNERR
S_TRIM  = HERE
        LDN  1
        GO   SCASE
S_LOWER = HERE
        LDN  32                 ; (so much is a small letter more than its capital)
        GO   SCASE
S_UPPER = HERE
        LDN  0
SCASE   = HERE
        ST   AGF
        LDN  0
        NAT  ARGT
        SET  FB+2,0             ; a copy of it, by joining it to nothing,
        NAT  JOIN
        LD   VT
        IFNOT 1,SUPP2
        LD   FA+2
        IFZ  SUPP2
        ST   CNT
        MOVD PL,FA              ;   and then letter by letter
        LD   AGF
        IFIS 1,STRIM
SUPP1   = HERE
        LDD  PL
        BYTE
        NAT  UPPER
        ST   T
        SUBN 'A'
        IFNEG SUPP3
        SUBN 26
        IFPOS SUPP3
        LD   T
        PLUS AGF
        ST   T
SUPP3   = HERE
        LD   T
        PUTB PL
        INCD PL
        DECR CNT
        IFNZ SUPP1
SUPP2   = HERE
        ANSWER
; TRIM: no blanks at its start and its end, and one where there are more. P reads, Q writes, and AGN is 1 if the last one that was written is a blank
STRIM   = HERE
        STD  AGN                ; (and AGN+1, which is not used)
        LDN  0
        ST   AGA                ; so many letters are left
        MOVD QL,PL
STRI1   = HERE
        LDD  PL
        BYTE
        ST   T
        INCD PL
        IFIS ' ',STRI2
        SET  AGN,0
        GO   STRI3
STRI2   = HERE
        LD   AGN
        IFNZ STRI4
        SET  AGN,1
STRI3   = HERE
        LD   T
        PUTB QL
        INCD QL
        INCR AGA
STRI4   = HERE
        DECR CNT
        IFNZ STRI1
        LD   AGA
        IFZ  STRI5
        LD   AGN                ; the one at the end goes
        FROM AGA
STRI5   = HERE
        ST   FA+2
        ANSWER
; ---- SUBSTITUTE(text, old, new, which): each place where old is gets new, or only the one that which says. What comes out is put together in SDBUF, for the card is not at work now
SSUB8   = HERE
        CODEAT FNNUM
S_SUBST = HERE
        LDN  0
        ST   AGF                ; which one. 0: all
        ST   AGA                ; so many have been found,
        ST   AGZ                ;   and the text is done up to here
        LDN  30
        NAT  ARGV
        IFZ  SSUB1
        LDN  30
        NAT  ARGI
        LD   N0
        IFZ  SSUB8
        ST   AGF
SSUB1   = HERE
        LDN  10
        NAT  ARGT
        LDN  S0                 ; S0 = old, S2 = new, S3 = the text
        NAT  SLV
        LDN  20
        NAT  ARGT
        LDN  S2
        NAT  SLV
        LDN  0
        NAT  ARGT
        LDN  S3
        NAT  SLV
        SETD N0,SDBUF
SSUB2   = HERE
        LDN  S3
        NAT  LDW
        LDN  S0
        NAT  LDV
        MOV  I,AGZ
        SET  CRIT,0             ; (capitals count)
        LD   FA+2
        IFZ  SSUB3              ; (nothing is nowhere)
        NAT  INSIDE
SSUB3   = HERE
        ST   T3                 ; T3 = where the next one is, from 1 on, or 0
        IFNZ SSUB4
        LD   FB+2
        ADDN 1
SSUB4   = HERE
        SUBN 1
        ST   SK
        LD   AGZ                ; what is before it stays
        PLUSD FB
        STD  PL
        LD   AGZ
        FROM SK
        NAT  JOINP
        LD   T3
        IFZ  SSUB7
        LD   SK
        PLUS FA+2
        ST   AGZ
        INCR AGA
        LD   AGF
        IFZ  SSUB5
        FROM AGA
        IFZ  SSUB5
        LDN  S0                 ; not the one that is wanted: old again
        GO   SSUB6
SSUB5   = HERE
        LDN  S2
SSUB6   = HERE
        NAT  LDV
        MOVD PL,FA
        LD   FA+2
        NAT  JOINP
        LD   N1                 ; (more than 255 letters are too many. SDBUF has room for one more text by then)
        IFNOT >SDBUF,SSUB9
        GO   SSUB2
SSUB9   = HERE
        LDN  <E_VAL
        CODEAT FNERR
SSUB7   = HERE
        LD   N1
        IFNOT >SDBUF,SSUB9
        SETD FA,SDBUF
        MOV  FA+2,N0
        SET  VT,1
        SET  VK,NOLOOK
        SET  FB+2,0
        NAT  JOIN
        ANSWER
; ---- TEXT(number, "$#,##0.00"): of the second one only what says something about the look is used: $ , % / and how many places are behind the point
S_TEXT  = HERE
        LDN  10
        NAT  ARGT
        LDN  0
        STD  AGF                ; (and AGN: 1 behind the point)
        MOVD PL,FA
STEX1   = HERE
        LD   FA+2
        IFZ  STEX9
        DECR FA+2
        NAT  PNEXT
        IFIS '$',STEX2
        IFIS 44,STEX3           ; (a comma)
        IFIS '%',STEX4
        IFIS '/',STEX5
        IFIS '.',STEX6
        LD   AGN
        IFZ  STEX1
        LDN  1
        GO   STEX7
STEX2   = HERE
        LDN  MONEY
        GO   STEX8
STEX3   = HERE                  ; (there may be two of them)
        LD   AGF
        ANDN MONEY
        ADDN COMMA
        GO   STEX8
STEX4   = HERE
        LDN  PCT
STEX7   = HERE
        PLUS AGF
        GO   STEX8
STEX5   = HERE
        LDN  DATE
STEX8   = HERE
        ST   AGF
        GO   STEX1
STEX6   = HERE
        SET  AGN,1
        GO   STEX1
STEX9   = HERE
        LDN  0
        NAT  ARGN
        MOV  VK,AGF
        NAT  VTEXT
        ANSWER

; ---- what the logarithms and angles are made of
; LN, EXP, SIN and ATAN are formulas: see names.asm. What a formula cannot do is to add up a row until its terms are too small to matter. That is
; _S(p, z, m). It starts with the term p, and with p as the sum. Each further term is the one before times z:
;
;       m = 0   the term is divided by k = 1, 2, 3 ... for good     e to the power z
;       m = 1   the term by k is added, for k = 3, 5, 7 ...         With z = y y this is half the logarithm of (1 + y) / (1 - y), and with
;                                                                   z = -y y it is the angle whose tangent is y
;       m = 3   it is divided by k (k - 1), for k = 3, 5, 7 ...     the sine
; (m's lowest bit is what k starts from.)
S_S     = HERE
        LDN  0
        NAT  ARGN
        LDN  S2                 ; S2 = the term, S3 = the sum, S0 = z
        NAT  SLV
        LDN  S3
        NAT  SLV
        LDN  20
        NAT  ARGI
        LD   N0
        ST   SM
        ANDN 1
        ST   SK
        LDN  10
        NAT  ARGN
        LDN  S0
        NAT  SLV
SER1    = HERE
        LD   SM
        IFZ  SER2
        INCR SK                 ; SK = k
SER2    = HERE
        INCR SK
        LDN  S0
        NAT  LDV
        LDN  S2
        NAT  LDW
        NAT  FMUL
        LD   SM
        IFIS 1,SER3
        LD   SK
        NAT  BYA
        LD   SM
        IFZ  SER3
        LD   SK
        SUBN 1
        NAT  BYA
SER3    = HERE
        LDN  S2
        NAT  SLV
        LD   SM
        IFNOT 1,SER4
        LD   SK
        NAT  BYA
SER4    = HERE                  ; is it still worth adding?
        LD   FA
        IFZ  SER9
        LDN  S3
        NAT  LDW
        LD   FB
        ANDN $7F
        ST   T3
        LD   FA
        ANDN $7F
        FROM T3
        SUBN 8
        IFPOS SER9
        NATAT FSUB,FADD
        LDN  S3
        NAT  SLV
        GO   SER1
SER9    = HERE
        LDN  S3
        NAT  LDV
        ANSWER
; ---- _P(x) is the power of ten of x's first digit: 2 for 543.21
S_P     = HERE
        LDN  0
        NAT  ARGN
        LD   FA                 ; (0 and less have no logarithm)
        IFZ  SNUM3
        ANDN $80
        IFNZ SNUM3
        NAT  UNPK
        LD   DIG+1
        IFNZ SP1
        DECR DX
SP1     = HERE
        LD   DX
        ANDN $80
        ST   T3
        IFZ  SP2
        LDN  0
        ST   T
        LD   DX
        FROM T
        GO   SP3
SP2     = HERE
        LD   DX
SP3     = HERE
        NAT  ATOV
        LD   T3
        PLUS FA
        ST   FA
        ANSWER
SNUM3   = HERE
        CODEAT FNNUM
