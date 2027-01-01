; ============================================================
;  The keys
; ============================================================
; ---- The calculator waits here. First the screen is made right, then all is kept for a RESET, and then it looks for a key for ever
MAIN:   STC DRAWN,#0
MAIN1:  CALL KEYQ
        JNZ MAIN5
        LDA DRAWN
        XOR #24
        JZ  MAIN3
        CALL DRAW               ; one row, or nothing if a key has come
        JMP MAIN1
MAIN3:  CALL CURSOR
        CALL KEEPIT
MAIN4:  INC SEED                ; (how long it waits makes RAN's next number)
        JNZ IDLE
        INC SEED+1
IDLE:   CALL KEYQ
        JZ  MAIN4
MAIN5:  CALL KEY
        JZ  MAIN1
        LDA MSG                 ; what was wrong is said until the next key
        JZ  MAIN6
        STC MSG,#0
MAIN6:  CALL FIND
        JMP MAIN                ; (there is no such button)

; ---- Something is wrong: A says what. The sum is gone, but in RPN the stack stays as it was. From anywhere: nothing has to be put back, for there is no stack of ways back here
        LOOSE
FAIL:   STA MSG
        LDA LAY
        XOR #2
        JZ  FAIL1
        CALL NEWSUM
        CALL XZERO
FAIL1:  STC LIFT,#1
        JMP MAIN

; ---- Which button has the key in CH? Go to what it does. If there is none, perhaps there is one for the other case: with Caps Lock an A is meant to be Ans too
        LOOSE
FIND:   STC D1,#2
FIND0:  STC PL,#<BUTTS-1,#>BUTTS-1      ; (NXA moves the pointer first, and then takes the byte)
FIND1:  CALL POLL
        NXA PL                  ; its place. 0: that was the last button
        JZ  FIND8
        NXA PL
        AND LAY
        STA D2                  ; not 0: this layout has it
        NXA PL
        STA T
        NXA PL
        STA T2
        NXA PL
        STA KCL
        NXA PL
        STA KOP
        NXA PL
        STA KOP2
FIND2:  NXA PL
        JNZ FIND2
        LDA D2
        JZ  FIND1
        LDA T
        XOR CH
        JZ  FIND7
        LDA T2
        XOR CH
        JNZ FIND1
        LDA KOP2
        STA KOP
FIND7:  LDM KCL
        WAYS K_*
        DISP
FIND8:  DEC D1
        JZ  FIND9
        LDA CH
        AND #$DF                ; is it a letter?
        SUB #'A'
        SUB #26
        JNC FIND9
        LDA CH
        XOR #$20
        STA CH
        JMP FIND0
FIND9:  RET FIND

; ============================================================
;  What the buttons do. Each ends with a jump to MAIN
; ============================================================
; ---- A digit, or A to F. In PRO one that the base does not have does nothing
        PLACE
K_DIG:  CALL DIGVAL
        LDA LAY
        XOR #4
        JNZ KDIG1
        LDA D1
        SUB BASE
        JNC MAIN
KDIG1:  CALL STARTN
        CALL INFO
        LDA LAY
        XOR #4
        JZ  PDIG
        LDA EPOS
        JNZ KDIG4
        LDA NSIG                ; twelve that count
        SUB #SHOWN
        JNC MAIN
        LDA NALL
        SUB #20
        JNC MAIN
        CALL LONE0
        JMP KDIG5
KDIG4:  LDA TE                  ; two behind the e
        SUB EPOS
        STA T
        LML EPOS,#TXT
        LDA M+
        XOR #'-'
        JZ  KDIG4A
        LDA T
        SUB #2
        JNC MAIN
KDIG4A: LDA T
        SUB #3
        JNC MAIN
KDIG5:  LDA KOP
        CALL PUTC
        JMP MAIN
; ---- a 0 that stands alone makes room for the digit: 0 and then 5 is 5
        LOOSE
LONE0:  LDA NALL
        XOR #1
        JNZ LONE09
        LDA NSIG
        OR  HPT
        JNZ LONE09
        DEC TE
LONE09: RET LONE0
; ---- D1 = what the digit in KOP is worth
        LOOSE
DIGVAL: LDA KOP
        SUB #'0'
        STA D1
        SUB #10
        JC  DIGVA9
        LDA KOP
        SUB #'A'-10
        STA D1
DIGVA9: RET DIGVAL

        PLACE
K_POINT: CALL STARTN
        CALL INFO
        LDA HPT
        OR  EPOS
        JNZ MAIN
        LDA NALL
        JNZ KPOIN1
        LDA #'0'
        CALL PUTC
KPOIN1: LDA #'.'
        CALL PUTC
        JMP MAIN
        PLACE
K_EXP:  CALL STARTN
        CALL INFO
        LDA EPOS
        JNZ MAIN
        LDA NALL
        JNZ KEXP1
        LDA #'1'                ; EXP alone is 1e
        CALL PUTC
KEXP1:  LDA #'e'
        CALL PUTC
        JMP MAIN
; ---- +/-: the sign of what is being typed, or of its power if it has an e. Else the sign of X
        PLACE
K_SIGN: LDA STATE
        XOR #TYPING
        JZ  KSIGN2
        LDA LAY
        XOR #2
        JZ  KSIGN1
        CALL FIRST
        LDA STATE
        JZ  KSIGN0
        STC KOP,#O_NEG
        JMP K_NOW
KSIGN0: CALL MINUSK
        JMP MAIN
KSIGN1: VX
        CALL FNEG
        XV
        JMP MAIN
KSIGN2: CALL INFO
        LDA EPOS
        JNZ KSIGN3
        LDA OPST
KSIGN3: STA WRAP
        LML WRAP,#TXT
        LDA M+
        XOR #'-'
        JNZ KSIGN4
        LDA WRAP
        XOR TE
        JZ  KSIGN4              ; (what stands behind the end is no minus)
        LDA #1
        CALL CUTOUT
        JMP MAIN
KSIGN4: LDA #'-'
        CALL INSERT
        JMP MAIN
; ---- Nothing was done yet, and a 0 is shown: then a minus is the sign of the number that comes, and not 0 less it
        LOOSE
FIRST:  LDA STATE
        XOR #BARE
        JNZ FIRST9
        LML #X,#KEEP            ; (0 is four times 0, in PRO too)
        LDA M+
        OR  M+
        OR  M+
        OR  M+
        JNZ FIRST9
        STC STATE,#EMPTY
        STC TE,#0
FIRST9: RET FIRST
; ---- the key that takes back a digit. In RPN, if no number is being typed: DROP
        PLACE
K_BS:   LDA STATE
        XOR #TYPING
        JZ  KBS1
        LDA LAY
        XOR #2
        JNZ MAIN
        CALL DROP
        JMP KLIFT
KBS1:   DEC TE
        LDA TE
        XOR OPST
        JZ  KBS2                ; that was its last one
        LDA TE
        SUB #1
        XOR OPST
        JNZ KBS4
        LML OPST,#TXT
        LDA M+
        XOR #'-'
        JNZ KBS4                ; (a minus alone is no number either)
KBS2:   CALL NONUM
        JMP MAIN
KBS4:   CALL PRONUM
        JMP MAIN
; ---- CLR: the number that is being typed, or else all of the sum, or of the stack
        PLACE
K_CLR:  LDA STATE
        XOR #TYPING
        JNZ KCLR1
        CALL NONUM
        JMP MAIN
KCLR1:  CALL NEWSUM
        CALL XZERO
        LDA LAY
        XOR #2
        JNZ KCLR2
        CALL LIFTUP             ; (X is 0. So three times up, and all four are)
        CALL LIFTUP
        CALL LIFTUP
KCLR2:  STC LIFT,#0
        JMP MAIN
; ---- the number that is being typed is gone, and X is 0
        LOOSE
NONUM:  LDA OPST
        STA TE
        STC STATE,#EMPTY
        STC LIFT,#0
        CALL XZERO
        RET NONUM
        LOOSE
XZERO:  CALL ZERO
        XV
        RET XZERO
; ---- a sign between two numbers
        PLACE
K_TWO:  LDA STATE               ; right behind the e of a number a - is its sign, and a + is nothing. 2.5e-6 would look just the same as 2.5e less 6, and nobody wants that
        XOR #TYPING
        JNZ KTWO0
        LDA TE
        SUB #1
        LML A,#TXT
        LDA M+
        XOR #'e'
        JNZ KTWO0
        LDA KOP
        XOR #O_SUB
        JZ  KSIGN2
        XOR #O_SUB^O_ADD
        JZ  MAIN
KTWO0:  LDA KOP
        XOR #O_SUB
        JNZ KTWO1
        LDA LAY
        XOR #2
        JZ  KTWO1
        CALL FIRST
        LDA STATE
        JZ  KSIGN0              ; a minus where a number is expected is the sign of it
KTWO1:  CALL TRIM
        CALL TAKE1/TAKE2
        LDA LAY
        XOR #2
        JZ  RTWO
        CALL TWO
        JMP MAIN
; ---- a function. sin( opens here, and is done when its parenthesis is closed. In RPN it is done at once
        PLACE
K_ROOT: LDA CH                  ; (this button has one of each kind)
        XOR #'R'
        JZ  K_TWO
        JMP K_FUN
        PLACE
K_FUN:  LDA LAY
        XOR #2
        JZ  RFUN
        CALL OPENF
        JMP MAIN
        PLACE
K_OPEN: CALL OPENF/OPENB
        JMP MAIN
        PLACE
K_CLOSE: CALL CLOSEB
        JMP MAIN
; ---- done to X at once
        PLACE
K_NOW:  LDA LAY
        XOR #2
        JZ  RNOW
        CALL NOW
        JMP MAIN
; ---- = and ENTER
        PLACE
K_ENTER: LDA LAY
        XOR #2
        JZ  KENT5
        CALL EQUALS
        JMP MAIN
KENT5:  CALL ENDNUM
        CALL LIFTUP
        STC LIFT,#0
        JMP MAIN
; ---- pi, e, Ans, LASTx and RCL: a number that is there
        PLACE
K_CON:  LDA LAY
        XOR #2
        JNZ KCON1
        CALL ROOM
        JMP KCON2
KCON1:  CALL BEGINO
KCON2:  LDA KOP
        SUB #C_E
        JC  KCPI
        JZ  KCE
        SUB #1
        JZ  KCANS
        SUB #1
        JZ  KCLAST
        LDA LAY
        XOR #4
        JZ  KCPM
        LDA #MEM
        CALL LOADV/LOADVK
        JMP KCM
KCPM:   LDA #PMEM
        CALL LOADV/LOADVK
KCM:    STC NAME,#'M',#0
        JMP KCON9
KCPI:   LDA #K_PI2
        CALL LOADV
        CALL TWICE
        STC NAME,#'p',#'i'
        STC NAME+2,#0
        JMP KCON9
KCE:    LDA #1
        CALL SMALL
        CALL FEXPE
        STC NAME,#'e',#0
        JMP KCON9
KCLAST: LDA #LASTX
        CALL LOADV/LOADVK
        JMP KCON9
KCANS:  LDA #ANS
        CALL LOADV/LOADVK
        STC NAME,#'A',#'n'
        STC NAME+2,#'s',#0
KCON9:  XV
        LDA LAY
        XOR #2
        JZ  MAIN
        CALL PUTNAM
        STC STATE,#READY
        JMP MAIN
; ---- STO, M+ and M-
        PLACE
K_MEM:  CALL SETTLE
        LDA LAY
        XOR #4
        JZ  PROMEM
        LDA #MEM
        CALL LOADV/LOADWK
        VX
        LDA KOP
        XOR #1
        JZ  KMEM3
        XOR #2^1
        JZ  KMEM2
        CALL FNEG
KMEM2:  CALL FSUB/FADD
        CALL TIDY
KMEM3:  LDA #MEM
        CALL SAVEV/SAVEVK
        JMP KLIFT
; ---- HYP, DEG RAD GRD, and how a number is written
        PLACE
K_HYP:  LDA #1
        XORS HYP
        JMP MAIN
        PLACE
K_DRG:  LDA ANG
        ADD #SIZE
        STA ANG
        XOR #K_100+SIZE
        JNZ MAIN
        STC ANG,#K_90
        JMP MAIN
        PLACE
K_MODE: LDA DMODE
        ADD #1
        AND #3
        STA DMODE
        JMP MAIN
; ---- RPN's own: all four go round, and X and Y change places
        PLACE
K_ROLL: CALL ENDNUM
        LDA KOP
        XOR #1
        JNZ KROLL1
        VX                      ; down: X goes to T
        CALL DROP
        LDA #TT
        CALL SAVEV/SAVEVK
        JMP KLIFT
KROLL1: LDA #TT                 ; up: T goes to X
        CALL LOADV/LOADVK
        CALL LIFTUP
        XV
KLIFT:  STC LIFT,#1
        JMP MAIN
        PLACE
K_SWAP: CALL ENDNUM
        VX
        LDA #Y
        CALL LOADV/LOADWK
        LDA #Y
        CALL SAVEV/SAVEVK
        CALL WTOV
        XV
        JMP KLIFT
; ---- from parentheses to RPN, and back. The value goes along, and what is under way is done first
        PLACE
K_RPN:  CALL LEAVE
        LDA #3
        XORS LAY
        CALL FRESH
        JMP MAIN
        PLACE
K_PRO:  CALL LEAVE
        LDA LAY
        XOR #4
        JZ  KPRO5
        LDA LAY
        STA BACK
        STC LAY,#4
        CALL INTOP
        JMP KPRO9
KPRO5:  LDA BACK
        STA LAY
        CALL OUTOFP
KPRO9:  CALL FRESH
        JMP MAIN
; ---- all that waits is done, and the sum goes to "Before"
        LOOSE
LEAVE:  CALL EQUALS
        CALL NEWSUM
        STC STATE,#BARE
        STC LIFT,#1
        RET LEAVE
; ---- =. If the sum is only a number that was brought here, or nothing, nothing happens
        LOOSE
EQUALS: LDA LAY
        XOR #2
        JZ  EQUAL8
        LDA STATE
        XOR #RESULT
        JZ  EQUAL9
        LDA STATE
        XOR #BARE
        JZ  EQUAL9
        CALL FINISH
        JZ  EQUAL9
        LDA #'='
        CALL PUTC
        STC STATE,#RESULT
        LDA LAY
        XOR #1
        JNZ EQUAL9
        VX
        LDA #ANS
        CALL SAVEV/SAVEVK
        CALL LOG
        JMP EQUAL9
EQUAL8: CALL ENDNUM
EQUAL9: RET EQUALS
; ---- a number that is being typed is ready. If nothing waits for it, the next digit begins a new sum
        LOOSE
SETTLE: CALL ENDNUM
        LDA STATE
        XOR #READY
        JNZ SETTL9
        LDA YSP
        JNZ SETTL9
        STC STATE,#SETTLED
SETTL9: RET SETTLE

; ============================================================
;  RPN: what is done to X, or to Y and X
; ============================================================
        LOOSE
RFUN:   CALL TAKE1
        JMP RONE
        LOOSE
RNOW:   CALL TAKE1/TAKE2
RONE:   CALL ENDNUM
        CALL RWORK
        JMP KLIFT
; ---- LASTx is the X before it. % and the change in percent leave Y where it is, and >P and >R put their second answer there
        LOOSE
RTWO:   CALL ENDNUM
        CALL RWORK
        LDA OPP
        XOR #@E_CHG
        JZ  KLIFT
        LDA SECF
        JNZ RTWO2
        CALL DROP/DROPY
        JMP KLIFT
RTWO2:  LDA #S_2
        CALL LOADV
        CALL TIDY
        LDA #Y
        CALL SAVEV/SAVEVK
        STC SECF,#0
        JMP KLIFT
        LOOSE
RWORK:  LDA #Y
        CALL LOADV/LOADWK
        VX
        CALL EVAL
        LDA #S_T                ; (the answer waits there, until the X before it is in LASTx)
        CALL SAVEV
        VX
        LDA #LASTX
        CALL SAVEV/SAVEVK
        LDA #S_T
        CALL LOADV
        XV
        RET RWORK

; ============================================================
;  A number that is being typed. It is the end of the text, from OPST on
; ============================================================
; ---- one begins, if none has yet
        LOOSE
STARTN: LDA STATE
        XOR #TYPING
        JZ  START9
        LDA LAY
        XOR #2
        JZ  STARN2
        CALL BEGINO
        JMP STARN3
STARN2: CALL ROOM
        STC TE,#0
        STC OPST,#0
        STC LIFT,#0
STARN3: STC STATE,#TYPING
START9: RET STARTN
; ---- What does it have so far? NALL digits, NSIG of them from the first that isn't 0 on, HPT = 1 a point, and EPOS where it goes on behind the e, or 0
        LOOSE
INFO:   STC NALL,#0,#0          ; (and NSIG)
        STC HPT,#0,#0           ; (and EPOS)
        LDA OPST
        STA TP
INFO1:  LDA TP
        XOR TE
        JZ  INFO9
        LML TP,#TXT
        LDA M+
        STA T
        INC TP
        LDA T
        XOR #'-'
        JZ  INFO1
        LDA T
        XOR #'.'
        JZ  INFO3
        LDA T
        XOR #'e'
        JZ  INFO4
        INC NALL
        LDA T
        XOR #'0'
        OR  NSIG
        JZ  INFO1
        INC NSIG
        JMP INFO1
INFO3:  INC HPT
        JMP INFO1
INFO4:  LDA LAY                 ; (in PRO an E is a digit, but that is a capital)
        LDA TP
        STA EPOS
INFO9:  RET INFO
; ---- It is done: X = it. The state is READY
        LOOSE
ENDNUM: LDA STATE
        XOR #TYPING
        JNZ ENDNU9
        STC STATE,#READY
        STC LIFT,#1
        LDA LAY
        XOR #4
        JZ  ENDNU9              ; (in PRO X always has it)
        CALL SCAN
        XV
ENDNU9: RET ENDNUM
; ---- V = the number in the text, from OPST on to its end.
;      Its digits go to DIG+1 and on, from the first that is not 0. DX is what that one is worth: each digit before the point makes that one more, and each 0 behind the point before
;      the first other digit makes it one less. Then what stands behind the e is added
        LOOSE
SCAN:   STC XI,#DIG
SCAN0:  LDA #0
        STA (XI)
        INC XI
        XOR #DIG+22
        JNZ SCAN0
        STC YI,#DIG+1           ; YI: where the next digit goes
        STC DX,#$FF
        STC FS,#0
        STC HPT,#0
        STC ES,#0,#0            ; (and EX)
        LDA OPST
        STA TP
SCAN1:  CALL SCANC
        JZ  SCAN6
        XOR #'-'
        JZ  SCANM
        LDA T
        XOR #'.'
        JZ  SCANP
        LDA T
        XOR #'e'
        JZ  SCAN4
        LDA T
        SUB #'0'
        STA T
        JNZ SCAN2
        LDA YI
        XOR #DIG+1
        JNZ SCAN2
        LDA HPT                 ; a 0 before all others
        JZ  SCAN1
        DEC DX
        JMP SCAN1
SCAN2:  LDA T
        STA (YI)
        INC YI
        LDA HPT
        JNZ SCAN1
        INC DX
        JMP SCAN1
SCANM:  STC FS,#$80
        JMP SCAN1
SCANP:  INC HPT
        JMP SCAN1
SCAN4:  CALL SCANC              ; behind the e
        JZ  SCAN5
        XOR #'-'
        JNZ SCAN4A
        INC ES
        JMP SCAN4
SCAN4A: LDA EX                  ; ten times what is there, and the digit
        ADD A
        ADD A
        ADD EX
        ADD A
        ADD T
        SUB #'0'
        STA EX
        JMP SCAN4
SCAN5:  LDA ES
        JZ  SCAN5A
        LDA DX
        SUB EX
        STA DX
        JMP SCAN6
SCAN5A: LDA EX
        ADDS DX
SCAN6:  LDA YI
        XOR #DIG+1
        JNZ SCAN7
        CALL ZERO
        JMP SCAN9
SCAN7:  CALL PACK
        CALL TIDY/CHECK
SCAN9:  RET SCAN
; ---- A and T = the next letter of the text. 0: that was all
        LOOSE
SCANC:  LDA TP
        XOR TE
        JZ  SCANC9
        LML TP,#TXT
        LDA M+
        STA T
        INC TP
        LDA T
SCANC9: RET SCANC

; ============================================================
;  The keys as they come in, and bytes going out. This is the editor's (banks/workshop/editor/edit.asm), and the spreadsheet's
; ============================================================
; ---- The UART holds 16 keys. RING holds 255 more, and every loop here that can take long calls
;      this, so nothing that is typed is lost. If RING is full the keys stay in the UART, and that tells the terminal to wait
        LOOSE
POLL:   LDA LSR
        AND #1
        JZ  POLL9
        LDA RIN
        ADD #1
        XOR ROUT
        JZ  POLL9
        LDA RBR
        LML RIN,#RING
        STA M+
        INC RIN
        JMP POLL
POLL9:  RET POLL
; ---- A = 0: no key is waiting
        LOOSE
KEYQ:   CALL POLL
        LDA RIN
        XOR ROUT
        RET KEYQ
; ---- take a key out of RING, into A and CH
        LOOSE
TAKE:   LML ROUT,#RING
        LDA M+
        STA CH
        INC ROUT
        LDA CH
        RET TAKE
; ---- does another byte come within 50 thousandths of a second? A = 0: no
        LOOSE
SOON:   STC TMR,#0,#TENTHS-40   ; (40 times 256 times round. Once is 36 steps)
SOON1:  CALL KEYQ
        JNZ SOON9
        INC TMR
        JNZ SOON1
        INC TMR+1
        JNZ SOON1
SOON9:  RET SOON
; ---- A key is waiting: which is it? A and CH = its code. 0: none that this calculator knows.
;      An arrow key comes as Escape and more, and the key Esc as Escape alone. Only the time tells them apart. So if nothing comes for 50 thousandths of a second, it was Esc.
;      Everything that comes as Escape and [ or O is taken away whole, and does nothing. A terminal that sends 127 for Backspace sends the same as one with 8
        LOOSE
KEY:    CALL TAKE
        XOR #10                 ; LF right behind CR is not another Enter
        JNZ KEY1
        LDA PREVK
        XOR #13
        JZ  KEYNO
        STC CH,#13
KEY1:   LDA CH
        XOR #127
        JNZ KEY2
        STC CH,#BSK
KEY2:   LDA CH
        XOR #27
        JNZ KEY8
        CALL SOON
        JZ  KEY7
        CALL TAKE
        XOR #'['
        JZ  KEY3
        LDA CH
        XOR #'O'
        JZ  KEY3
        DEC ROUT                ; it was Esc, and now another key: that one waits
KEY7:   STC CH,#27
KEY8:   LDA CH
        STA PREVK
        JMP KEY9
KEY3:   CALL SOON               ; up to its last letter, or ~: that is 64 or more
        JZ  KEYNO
        CALL TAKE
        SUB #64
        JC  KEY3
KEYNO:  STC PREVK,#0
        LDA #0
KEY9:   RET KEY
; ---- send the byte in A. Keys that come meanwhile are kept
        LOOSE
TX:     STA TXC
TX1:    CALL POLL
        LDA LSR
        AND #$20
        JZ  TX1
        LDA TXC
        STA RBR
        RET TX
