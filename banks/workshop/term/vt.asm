; ============================================================
;  What the other side says. It thinks that it talks to a VT100, the terminal of 1978 that all later ones are like: 24 rows of 80, and orders that begin with Escape.
;
;  A byte comes in at FROM, in CH. First Telnet: $FF begins a word between the two programs, and that is not for the screen. Then the VT100: a letter, a control
;  code, or a part of an order. VS says which. Most bytes are letters, so they have the shortest way.
;
;  VR and VC are where the other side's cursor is, from 0 on. CLR and STY are how it writes. What it says is done twice: to the copy of the screen, and to our own
;  terminal. screen.asm does both.
;
;  Everything up to the line of stars is one routine, FROM: each piece ends with its RET.
; ============================================================

; ---- Telnet, as RFC 854 has it. $FF (IAC, "interpret as command"), and then
;         DO x, DON'T x, WILL x, WON'T x      253, 254, 251, 252. DO asks us for x, and WILL offers it. We answer, and ask for nothing ourselves
;         SB x ... $FF SE                     250 to 240: more about x
;         $FF                                 a byte $FF that is meant as one
;      TNS: 0: a byte for the screen comes next. 1: behind $FF. 2: behind DO and the like. 3: inside SB. 4: behind $FF in there
        LOOSE
FROM:   LDA TNS
        JNZ TNET
        LDA CH
        XOR #$FF
        JNZ VT
        LDA TELN                ; (0: no Telnet. It is the modem itself that talks)
        JZ  VT
        STC TNS,#1
        RET FROM
TNET:   XOR #1
        JZ  TNIAC
        XOR #1^2
        JZ  TNOPT
        XOR #2^3
        JZ  TNSUB
; ---- $FF inside SB: SE ends it. Only one question is known there: "what kind of terminal are you?", 24 and 1
        STC TNS,#3
        LDA CH
        XOR #240
        JNZ TNSUB1
        STC TNS,#0
        LDA TNA
        XOR #24
        JNZ TNSUB9
        LDA TNB
        XOR #1
        JNZ TNSUB9
        STC PL,#<T_TTYPE,#>T_TTYPE
        LDA #<T_TTYPE+T_TTYPN
        CALL TNSAY
TNSUB9: RET FROM
TNSUB:  LDA CH
        XOR #$FF
        JNZ TNSUB1
        STC TNS,#4
        RET FROM
TNSUB1: LDA TNB                 ; (the last two bytes are all that is kept)
        STA TNA
        LDA CH
        STA TNB
        RET FROM
; ---- behind $FF
TNIAC:  STC TNS,#0
        LDA CH
        XOR #$FF
        JZ  VT                  ; twice: the byte itself
        XOR #$FF^250
        JZ  TNIAC2
        STC TELN,#2             ; (so it does speak Telnet: RX and TX want to know that)
        LDA CH
        STA TNV
        SUB #251
        JC  TNIAC9              ; (the words below 250 stand alone, and say nothing to us)
        STC TNS,#2
TNIAC9: RET FROM
TNIAC2: STC TNS,#3
        RET FROM
; ---- DO or WILL, and what. A = 251 to 254, our answer. An answer to WON'T or DON'T would begin a quarrel without an end
TNOPT:  STC TNS,#0
        LDA TNV
        XOR #253
        JZ  TNDO
        XOR #253^251
        JNZ TNIAC9
        LDA CH                  ; WILL: the other side may echo (1), leave out the "go ahead" (3), and send all 8 bits (0). Nothing else
        JZ  TNYES
        XOR #1
        JZ  TNYES
        XOR #1^3
        JZ  TNYES
        LDA #254
        JMP TNANS
TNYES:  LDA #253
        JMP TNANS
TNDO:   LDA CH                  ; DO: we leave out the "go ahead" (3), send all 8 bits (0), and say what we are (24) and how big (31)
        JZ  TNWILL
        XOR #3
        JZ  TNWILL
        XOR #3^24
        JZ  TNWILL
        XOR #24^31
        JZ  TNSIZE
        LDA #252
        JMP TNANS
TNSIZE: STC PL,#<T_NAWS,#>T_NAWS
        LDA #<T_NAWS+T_NAWSN
        CALL TNSAY
        RET FROM
TNWILL: LDA #251
TNANS:  STA T
        LDA #$FF
        CALL MDTX
        LDA T
        CALL MDTX
        LDA CH
        CALL MDTX
        RET FROM

; ---- The VT100. VS: 0: nothing has begun. 1: behind Escape. 2: inside an order, ESC [. 3: inside words that are not for us. 4: behind Escape in there.
;      5: behind ESC ( or ESC ), which set of letters. 6: the next byte means nothing. 7: behind ESC #
VT:     LDA VS
        JNZ VTMORE
VTNEW:  LDA CH
        SUB #32
        JC  VTCTL
        LDA CH
        JN  VTHIGH
        XOR #127
        JZ  TNSUB9              ; (Delete: a VT100 does nothing)
        LDA DECG                ; the VT100's own lines are in the place of the small letters. CP437 has them all
        JZ  VTPRIN
        LDA CH
        SUB #$5F
        JC  VTPRIN
        LML CH,#>AP
        LDA M+
VTCODE: STA CH
VTPRIN: CALL PRINT
        RET FROM
; ---- a byte from $80 up: a letter of CP437 as it is, or a part of one in UTF-8
VTHIGH: LDA CSET
        JZ  VTPRIN
; ---- UTF-8: the first byte says by its upper bits how many follow, and each of those brings six bits: 110xxxxx 10xxxxxx, or 1110xxxx and two, or 11110xxx and three
        LDA CH
        AND #$C0
        XOR #$80
        JZ  VTU2
        LDA CH
        SUB #$E0
        JC  VTU1
        SUB #$10
        JC  VTU0
        STC UTN,#3,#1           ; four bytes: a picture, as a rule. We have none of those. (UBIG = 1)
        RET FROM
VTU0:   STC UTN,#2,#0
        LDA CH
        AND #$0F
        JMP VTU0A
VTU1:   STC UTN,#1,#0
        LDA CH
        AND #$1F
VTU0A:  STA UL
        STC UH,#0
        RET FROM
VTU2:   LDA UTN
        JZ  VTWHAT              ; (one that follows nothing)
        STC T,#TENTHS-6         ; U goes six bits to the left,
VTU3:   LDA UL
        ADDS UL
        LDA UH
        ADCS UH
        INC T
        JNZ VTU3
        LDA CH                  ;   and these six go in
        AND #$3F
        ORS UL
        DEC UTN
        JZ  VTUNI
        RET FROM
VTWHAT: LDA #'?'
        JMP VTCODE
; ---- U is a letter's number. Which of ours is it? Two tables have the answer for the letters with accents, $00A0 up, and for lines and blocks, $2500 up
VTUNI:  LDA UBIG
        JNZ VTTWO
        LDA UH
        JZ  VTUNI1
        XOR #$25
        JZ  VTUNI2
        XOR #$25^$20            ; $2000 up: quotes and dashes, and signs that have no width at all
        JZ  VTUNI5
        XOR #$20^$FE            ; $FE0F: "as a picture, please", and no width
        JZ  TNSUB9
        XOR #$FE^$03            ; accents that go over the letter before: $0300 to $036F
        JNZ VTUNI3
        LDA UL
        SUB #$70
        JC  TNSUB9
; ---- the rest is rare. Look through all of ours, and then give up
VTUNI3: STC CH,#128             ; (128 to 255, and then 0 to 31)
VTUNI4: LML CH,#>UHI
        LDA M+
        XOR UH
        JNZ VTUNI7
        LML CH,#>ULO
        LDA M+
        XOR UL
        JZ  VTPRIN              ; (CH is its code)
VTUNI7: INC CH
        XOR #32
        JNZ VTUNI4
        LDA UH
        SUB #$30
        JC  VTWHAT
        SUB #$E0-$30
        JNC VTWHAT
VTTWO:  STC CH,#'?'             ; signs of two columns, as the Chinese ones are, and the pictures: two question marks, or the line would be one short
        CALL PRINT
        JMP VTWHAT
VTUNI1: LML UL,#>I00
        LDA M+
        JMP VTCODE
VTUNI2: LML UL,#>I25
        LDA M+
        JMP VTCODE
VTUNI5: LDA UL
        SUB #$0B
        JC  VTUNIB              ; (blanks of many widths)
        SUB #5
        JC  TNSUB9              ; (no width)
        SUB #$16-$10
        JC  VTUNID
        LDA UL
        XOR #$18                ; the quotes that are not straight
        JZ  VTUNIQ
        XOR #$18^$19
        JZ  VTUNIQ
        LDA UL
        AND #$FC
        XOR #$1C
        JNZ VTUNI3
        LDA #'"'
        JMP VTCODE
VTUNIB: LDA #' '
        JMP VTCODE
VTUNID: LDA #'-'
        JMP VTCODE
VTUNIQ: LDA #39                 ; (')
        JMP VTCODE

; ---- a control code. In CP437 those that a VT100 does not know are pictures, and a BBS's screens have them: cards, arrows, a smile
VTCTL:  LDA CH
        XOR #27
        JZ  CTESC
        XOR #27^13
        JZ  CTCR
        XOR #13^10
        JZ  CTLF
        XOR #10^8
        JZ  CTBS
        XOR #8^9
        JZ  CTHT
        XOR #9^7
        JZ  CTBEL
        XOR #7^11
        JZ  CTLF
        XOR #11^12
        JZ  CTLF
        LDA CH
        JZ  CTNONE
        LDA CSET
        JZ  VTPRIN
        LDA CH
        XOR #14                 ; SO and SI: the other set of letters, and back
        JZ  CTSO
        XOR #14^15
        JNZ CTNONE
        LDA #0
        JMP CTSI
CTSO:   LDA #1
CTSI:   STA SHIFT
CTSET:  LDA SHIFT               ; DECG = is the set in use the one with the lines?
        ADD #G0S
        LML A
        LDA M+
        STA DECG
CTNONE: RET FROM
CTESC:  STC VS,#1
        RET FROM
CTBEL:  LDA #7
        CALL TTY
        RET FROM
CTBS:   STC WRAP,#0
        LDA VC
        JZ  CTNONE
        DEC VC
        RET FROM
CTCR:   STC WRAP,#0
        STC VC,#0
        RET FROM
CTLF:   STC WRAP,#0
        CALL DOWN
        LDA LNM                 ; (if the other side has asked for it, LF is CR too)
        JNZ CTCR
        RET FROM
CTHT:   STC WRAP,#0             ; on to the next place of a tab, or to the last column
CTHT1:  LDA VC
        XOR #79
        JZ  CTNONE
        INC VC
        LML VC,#>TABS
        LDA M+
        JZ  CTHT1
        RET FROM

; ---- in the middle of an order
VTMORE: XOR #3
        JZ  VTWORD
        XOR #3^4
        JZ  VTWOR4
        LDA CH                  ; a control code in there is done at once, and the order goes on. Escape begins a new one. CAN and SUB end it
        SUB #32
        JNC VTMOR2
        LDA CH
        XOR #24
        JZ  VTDONE
        XOR #24^26
        JZ  VTDONE
        XOR #26^27
        JZ  CTESC
        LDA CH
        SUB #7                  ; (but it is no picture: only BEL to CR are codes here)
        SUB #7
        JC  VTCTL
        RET FROM
VTDONE: STC VS,#0
        RET FROM
VTMOR2: LDA VS
        XOR #1
        JZ  VTESC
        XOR #1^2
        JZ  VTCSI
        XOR #2^5
        JZ  VTSETS
        XOR #5^6
        JZ  VTDONE
; ---- ESC # 8: E everywhere. The VT100's picture for setting up the tube, and vttest's
        LDA CH
        XOR #'8'
        JNZ VTDONE
        STC VS,#0
        STC VR,#0
VTE1:   CALL RPSET
        STC VC,#0
VTE2:   STC CH,#'E'
        CALL KEEP
        INC VC
        XOR #80
        JNZ VTE2
        LDA VR
        STA GR
        STC XN,#0
        CALL PAINT
        INC VR
        XOR #24
        JNZ VTE1
        STC VR,#0
        CALL RPSET
        JMP CTCR
; ---- which letters: ESC ( x and ESC ) x. 0 is the one with the lines
VTSETS: STC VS,#0
        LDA VTI
        AND #1                  ; (the bracket: $28 or $29)
        ADD #G0S
        LML A
        STI #0
        LDA CH
        XOR #'0'
        JNZ CTSET
        LDA VTI
        AND #1
        ADD #G0S
        LML A
        STI #1
        JMP CTSET
; ---- words that are not for us: a window's title, for instance. They end with BEL, or with ESC \
VTWORD: LDA CH
        XOR #7
        JZ  VTDONE
        XOR #7^27
        JNZ VTWOR9
        STC VS,#4
VTWOR9: RET FROM
VTWOR4: STC VS,#0
        LDA CH
        XOR #$5C                ; (\)
        JZ  VTWOR9
        STC VS,#1               ; (it was another Escape)

; ---- behind Escape
VTESC:  STC VS,#0
        LDA CH
        XOR #'['
        JZ  ESCSI
        XOR #'['^']'
        JZ  ESWORD
        XOR #']'^'P'
        JZ  ESWORD
        XOR #'P'^'X'
        JZ  ESWORD
        XOR #'X'^'^'
        JZ  ESWORD
        XOR #'^'^'_'
        JZ  ESWORD
        XOR #'_'^'('
        JZ  ESSETS
        XOR #'('^')'
        JZ  ESSETS
        XOR #')'^'#'
        JZ  ESHASH
        XOR #'#'^'7'
        JZ  ESSAVE
        XOR #'7'^'8'
        JZ  ESBACK
        XOR #'8'^'D'
        JZ  ESDOWN
        XOR #'D'^'E'
        JZ  ESNEXT
        XOR #'E'^'M'
        JZ  ESUP
        XOR #'M'^'H'
        JZ  ESTAB
        XOR #'H'^'Z'
        JZ  REPDA
        XOR #'Z'^'c'
        JZ  ESNEW
        LDA CH
        SUB #$30
        JNC VTWOR9
        STC VS,#6               ; (a sign like * or %: one more byte comes, and we know none of these)
        RET FROM
ESWORD: STC VS,#3
        RET FROM
ESHASH: STC VS,#7
        RET FROM
ESSETS: LDA CH
        STA VTI
        STC VS,#5
        RET FROM
ESNEW:  CALL VTINIT             ; be as you were when you were switched on
        CALL WIPE
        RET FROM
ESTAB:  LML VC,#>TABS
        STI #1
        RET FROM
ESNEXT: STC VC,#0
ESDOWN: STC WRAP,#0
        CALL DOWN
        RET FROM
ESUP:   STC WRAP,#0
        LDA VR
        XOR TOP
        JZ  ESUP1
        LDA VR
        JZ  VTWOR9
        DEC VR
        CALL RPSET
        RET FROM
ESUP1:  STC N,#1                ; in the first row of the part that scrolls: it all goes down
        LDA TOP
        JMP DOSDN
ESSAVE: LDA VR                  ; the cursor and how it writes, for later
        STA SAVR
        LDA VC
        STA SAVC
        LDA CLR
        STA SAVCL
        LDA STY
        STA SAVST
        LDA G0S
        STA SAVG0
        LDA G1S
        STA SAVG1
        LDA SHIFT
        STA SAVSH
        LDA ORIG
        STA SAVOR
        RET FROM
ESBACK: LDA SAVR
        STA VR
        LDA SAVC
        STA VC
        LDA SAVCL
        STA CLR
        LDA SAVST
        STA STY
        LDA SAVG0
        STA G0S
        LDA SAVG1
        STA G1S
        LDA SAVSH
        STA SHIFT
        LDA SAVOR
        STA ORIG
        STC WRAP,#0
        CALL RPSET
        JMP CTSET
ESCSI:  STC VS,#2
        STC PI,#PAR,#0          ; (and PRIV)
        STC PAR,#0
        RET FROM

; ---- Inside ESC [: numbers with ; between them, and the letter that says what to do. The numbers go to PAR, up to 16 of them, and a larger one than 255 is 255.
;      PRIV: 0, or $80 after ? (the VT100's own modes), or 1 after another sign. Nobody here knows an order with one of those, so it is read to its end, and left
VTCSI:  LDA CH
        SUB #'0'
        JC  CSSIGN
        STA SDT
        SUB #10
        JNC CSMORE
        LML PI                  ; 10 times the number, and the digit
        LDA M+
        SUB #26
        JNC CSBIG
        LML PI
        LDA M+
        STA T
        ADD A
        ADD A
        ADD T
        ADD A
        ADD SDT
        JNC CSPUT
CSBIG:  LDA #$FF
CSPUT:  LML PI
        STA M+
        RET FROM
CSSIGN: STC PRIV,#1             ; (a sign below the digits)
        RET FROM
CSMORE: LDA CH
        XOR #';'
        JZ  CSNEXT
        XOR #';'^':'            ; (some write colors with colons)
        JZ  CSNEXT
        XOR #':'^'?'
        JZ  CSOWN
        LDA CH
        SUB #64
        JNC CSEND
        STC PRIV,#1             ; (< = and >)
        RET FROM
CSOWN:  STC PRIV,#$80
        RET FROM
CSNEXT: LDA PI
        XOR #PAR+15
        JZ  CSNEX9              ; (no more than 16)
        INC PI
        LML PI
        STI #0
CSNEX9: RET FROM
; ---- the letter has come. N = the first number, and at least 1, for so most of them count
CSEND:  STC VS,#0
        LDA PAR
        JNZ CSEND1
        LDA #1
CSEND1: STA N
        LDA PRIV
        JZ  CSEND2
        JNN CSNEX9
        LDA CH
        XOR #'h'
        JZ  CSSET
        XOR #'h'^'l'
        JZ  CSOFF
        RET FROM
CSEND2: LDA CH
        XOR #'m'
        JZ  CSLOOK
        XOR #'m'^'H'
        JZ  CSGO
        XOR #'H'^'K'
        JZ  CSEL
        XOR #'K'^'J'
        JZ  CSED
        XOR #'J'^'A'
        JZ  CSUP
        XOR #'A'^'B'
        JZ  CSDOWN
        XOR #'B'^'e'
        JZ  CSDOWN
        XOR #'e'^'C'
        JZ  CSRT
        XOR #'C'^'a'
        JZ  CSRT
        XOR #'a'^'D'
        JZ  CSLT
        XOR #'D'^'f'
        JZ  CSGO
        XOR #'f'^'r'
        JZ  CSPART
        XOR #'r'^'d'
        JZ  CSROW
        XOR #'d'^'G'
        JZ  CSCOL
        XOR #'G'^'`'
        JZ  CSCOL
        XOR #'`'^'L'
        JZ  CSIL
        XOR #'L'^'M'
        JZ  CSDL
        XOR #'M'^'P'
        JZ  CSDCH
        XOR #'P'^'@'
        JZ  CSICH
        XOR #'@'^'X'
        JZ  CSECH
        XOR #'X'^'S'
        JZ  CSSU
        XOR #'S'^'T'
        JZ  CSSD
        XOR #'T'^'E'
        JZ  CSNL
        XOR #'E'^'F'
        JZ  CSPL
        XOR #'F'^'h'
        JZ  CSMSET
        XOR #'h'^'l'
        JZ  CSMOFF
        XOR #'l'^'n'
        JZ  CSASK
        XOR #'n'^'c'
        JZ  REPDA
        XOR #'c'^'g'
        JZ  CSTAB
        XOR #'g'^'s'
        JZ  ESSAVE
        XOR #'s'^'u'
        JZ  ESBACK
        RET FROM

; ---- the cursor goes somewhere. Up and down stop at the edges of the part that scrolls, if it is inside
CSNL:   STC VC,#0
CSDOWN: STC WRAP,#0
        LDA BOT
        SUB VR
        LDA BOT
        JNC CSDOW1
        LDA #23
CSDOW1: STA T                   ; T = the last row that it may go to
        LDA VR
        ADDS N
        JC  CSDOW2
        SUB T
        JC  CSDOW3
CSDOW2: LDA T
        STA N
CSDOW3: LDA N
CSROWA: STA VR
        CALL RPSET
        RET FROM
CSPL:   STC VC,#0
CSUP:   STC WRAP,#0
        STC T,#0
        LDA VR
        SUB TOP
        JC  CSUP1
        LDA TOP
        STA T
CSUP1:  LDA VR
        SUB N
        JC  CSUP2
        STA N
        SUB T
        JNC CSDOW3
CSUP2:  LDA T
        JMP CSROWA
CSRT:   STC WRAP,#0
        LDA VC
        ADD N
        JC  CSRT1
        JMP CSCOLA
CSLT:   STC WRAP,#0
        LDA VC
        SUB N
        JNC CSCOL9
        LDA #0
        JMP CSCOL9
CSCOL:  STC WRAP,#0
        LDA N
        SUB #1
CSCOLA: STA VC                  ; (no further than the last column)
        SUB #80
        JC  CSCOLB
CSRT1:  LDA #79
CSCOL9: STA VC
CSCOLB: RET FROM
CSGO:   LDA PAR+1               ; ESC [ row ; column H. The second is 0 if it was not said, for nobody has stored it yet: see CSNEXT
        STA T
        LDA PI
        XOR #PAR
        JZ  CSGO1
        LDA T
        JZ  CSGO1
        SUB #1
        JMP CSGO2
CSGO1:  LDA #0
CSGO2:  STA VC
        SUB #80
        JC  CSROW
        STC VC,#79
CSROW:  STC WRAP,#0
        DEC N
        LDA ORIG                ; if the other side has asked for it, rows count from the top of the part that scrolls, and end at its last
        JNZ CSROW2
        STC T,#23
        LDA N
CSROW1: SUB T
        JNC CSUP2
        ADD T
        JMP CSROWA
CSROW2: LDA BOT
        STA T
        LDA TOP
        ADDS N
        JNC CSROW1
        JMP CSUP2
; ---- ESC [ top ; bottom r: only this part scrolls. The cursor goes to the top left
CSPART: LDA PI
        XOR #PAR
        JZ  CSPAR1
        LDA PAR+1
        JNZ CSPAR2
CSPAR1: LDA #24
CSPAR2: SUB #1
        STA T
        SUB #24
        JC  CSPAR3
        STC T,#23
CSPAR3: DEC N
        SUB T
        JNC CSCOLB              ; (it must have two rows at least)
        LDA N
        STA TOP
        LDA T
        STA BOT
CSHOME: STC VC,#0
        STC N,#1
        JMP CSROW

; ---- parts of the screen
CSEL:   STC WRAP,#0
        LDA PAR
        JZ  CSEL0
        XOR #1
        JZ  CSEL1
        XOR #1^2
        JNZ CSCOLB
        STC D,#0,#80            ; all of the row. (D and E: from, and up to)
        JMP CSEL8
CSEL0:  LDA VC                  ; from the cursor on
        STA D
        STC E,#80
        JMP CSEL8
CSEL1:  STC D,#0                ; up to the cursor
        LDA VC
        ADD #1
        STA E
CSEL8:  CALL RUBROW
        RET FROM
CSECH:  STC WRAP,#0             ; N letters, and nothing moves
        LDA VC
        STA D
        ADDS N
        JC  CSEL0
        SUB #80
        JNC CSEL0
        LDA N
        STA E
        JMP CSEL8
CSED:   STC WRAP,#0
        LDA PAR
        JZ  CSED0
        XOR #1
        JZ  CSED1
        XOR #1^2
        JNZ CSCOLB
        CALL WIPE
        RET FROM
CSED1:  STC ROW,#0              ; all rows up to here, and then this one up to the cursor
CSED1A: LDA ROW
        XOR VR
        JZ  CSEL1
        CALL RUBALL
        INC ROW
        JMP CSED1A
CSED0:  LDA VC                  ; from the cursor on. If that is all of it, it is as good as all of it
        OR  VR
        JNZ CSED0A
        CALL WIPE
        RET FROM
CSED0A: LDA VR
        STA ROW
        LDA VC
        STA D
        STC E,#80
        CALL RUBROW
        LDA CLR
        AND #$F0
        XOR #$90
        JNZ CSED0B              ; (in a color the rows below are painted one by one)
        CALL ESC                ; the terminal does them all at once: its cursor is where it has to be
        LDA #'J'
        CALL TTY
CSED0B: INC ROW
        XOR #24
        JZ  CSCOLB
        CALL RUBCOP
        JMP CSED0B
; ---- rows go in and come out, at the cursor or in all of the part that scrolls
CSIL:   LDA VR                  ; (outside of that part these two do nothing)
        SUB TOP
        JC  CSCOLB
        LDA BOT
        SUB VR
        JC  CSCOLB
        STC WRAP,#0
        STC VC,#0
        LDA VR
        JMP DOSDN
CSDL:   LDA VR
        SUB TOP
        JC  CSCOLB
        LDA BOT
        SUB VR
        JC  CSCOLB
        STC WRAP,#0
        STC VC,#0
        LDA VR
        JMP DOSUP
CSSD:   LDA TOP
DOSDN:  STA ST
        CALL ROWSDN
        RET FROM
CSSU:   LDA TOP
DOSUP:  STA ST
        CALL ROWSUP
        RET FROM
; ---- letters go in and come out
CSDCH:  STC WRAP,#0
        LDA VC
        STA D
        ADDS N                  ; (N = where the letters come from)
        JNC CSDCH1
        STC N,#80
CSDCH1: STC DIR,#1
        CALL SLIDE
        RET FROM
CSICH:  STC WRAP,#0
        CALL MAKEGAP
        RET FROM

; ---- how the other side writes from now on: ESC [ 1 ; 33 m. Each number is done by itself
CSLOOK: STC LI,#PAR
CSLOO1: CALL LOOKNO
        LDA LI
        XOR PI
        JZ  CSCOLB
        INC LI
        JMP CSLOO1

; ---- what may be on or off. From here on PRIV is 1 or 0
CSSET:  LDA #1
        JMP CSOWN1
CSOFF:  LDA #0
CSOWN1: STA PRIV
        STC LI,#PAR             ; (there may be more than one number)
CSOWN2: LML LI
        LDA M+
        XOR #1
        JZ  CSDCKM
        XOR #1^7
        JZ  CSAWM
        XOR #7^25
        JZ  CSCUR
        XOR #25^6
        JZ  CSOM
        XOR #6^3
        JNZ CSOWN8
        CALL WIPE               ; 80 or 132 columns: we have 80, but whoever asks counts on an empty screen
        STC TOP,#0,#23          ; (and BOT)
        JMP CSOM1
CSDCKM: LDA PRIV
        STA CKM
        JMP CSOWN8
CSAWM:  LDA PRIV
        STA AWM
        JNZ CSOWN8
        STC WRAP,#0
        JMP CSOWN8
CSOM:   LDA PRIV
        STA ORIG
CSOM1:  STC VC,#0               ; the cursor goes to the first place that it can go to now
        STC WRAP,#0
        LDA ORIG
        JZ  CSOM2
        LDA TOP
CSOM2:  STA VR
        CALL RPSET
        JMP CSOWN8
CSCUR:  LDA PRIV
        STA CURS
        CALL CURSOR
CSOWN8: LDA LI
        XOR PI
        JZ  CSOWN9
        INC LI
        JMP CSOWN2
CSOWN9: RET FROM
CSMSET: LDA #1
        JMP CSMOF1
CSMOFF: LDA #0
CSMOF1: STA PRIV
        LDA PAR
        XOR #20
        JZ  CSLNM
        XOR #20^4
        JNZ CSOWN9
        LDA PRIV
        STA INSM
        RET FROM
CSLNM:  LDA PRIV
        STA LNM
        RET FROM
CSTAB:  LDA PAR
        JZ  CSTAB1
        XOR #3
        JNZ CSOWN9
        LML #0,#>TABS           ; all of them go
        LDA #TENTHS-80
CSTAB2: STI #0
        ADD #1
        JNZ CSTAB2
        RET FROM
CSTAB1: LML VC,#>TABS
        STI #0
        RET FROM

; ---- questions. "Are you well?" "Where is the cursor?" "What are you?" The answers go back as if they were typed
CSASK:  LDA PAR
        XOR #5
        JZ  CSWELL
        XOR #5^6
        JNZ CSOWN9
        LDA #27
        CALL MDTX
        LDA #'['
        CALL MDTX
        LDA ORIG
        JZ  CSASK1
        LDA TOP
CSASK1: STA T
        LDA VR
        SUB T
        JNC CSASK2
        LDA #0                  ; (ESC 8 may have brought it back to a row above that part)
CSASK2: CALL MDTWO
        LDA #';'
        CALL MDTX
        LDA VC
        CALL MDTWO
        LDA #'R'
        CALL MDTX
        RET FROM
CSWELL: STC PL,#<T_WELL,#>T_WELL
        LDA #<T_WELL+4
        JMP REPDA1
REPDA:  STC PL,#<T_DA,#>T_DA
        LDA #<T_DA+7
REPDA1: CALL TNSAY
        RET FROM
; ********************************************************************************************************************************************************

; ---- to the modem: the bytes at P up to place A in the same page. (There are zeros among them, so a 0 can't end them)
        LOOSE
TNSAY:  STA T
TNSAY1: LDA PL+
        LMPA
        CALL MDTX
        INC PL
        XOR T
        JNZ TNSAY1
        RET TNSAY
; ---- and A + 1 in digits
        LOOSE
MDTWO:  ADD #1
        CALL DIGITS
        LDA T2
        JZ  MDTWO3
        ADD #'0'
        CALL MDTX
MDTWO3: LDA T3
        ADD #'0'
        CALL MDTX
        RET MDTWO

; ---- One number of ESC [ ... m, at LI. A color takes more of them: 38 ; 5 ; n is color n of 256, and 38 ; 2 ; red ; green ; blue any at all. We have eight, and light
;      ones of those, which our terminal gets as bold.
;      CLR: the letters' color in the lower half and the ground's in the upper one, each as its number behind 3 or 4 is. So 9 is "what the terminal has without a word"
        LOOSE
LOOKNO: LML LI
        LDA M+
        STA T
        JZ  LOOK0
        XOR #1
        JZ  LOOKB
        XOR #1^4
        JZ  LOOKU
        XOR #4^5
        JZ  LOOKF
        XOR #5^7
        JZ  LOOKR
        XOR #7^22
        JZ  LOOK22
        XOR #22^24
        JZ  LOOK24
        XOR #24^25
        JZ  LOOK25
        XOR #25^27
        JZ  LOOK27
        XOR #27^38
        JZ  LOOK38
        XOR #38^48
        JZ  LOOK48
        LDA T
        SUB #30
        JC  LOOKN9
        SUB #10
        JC  LOOKFG              ; 30 to 39
        SUB #10
        JC  LOOKBG              ; 40 to 49
        SUB #40
        JC  LOOKN9
        SUB #8
        JC  LOOKLT              ; 90 to 97: a light color
        SUB #2
        JC  LOOKN9
        SUB #8
        JNC LOOKN9
        ADD #8                  ; 100 to 107: a light ground. There is only the plain one
        JMP LOOKG1
LOOKLT: ADD #8
LOOKL1: STA T2
        LDA #16                 ; (16: bold because the color is a light one)
        ORS STY
        JMP LOOKF1
LOOKFG: ADD #10
LOOKL0: STA T2
        LDA #255-16
        AND STY
        STA M+
LOOKF1: LDA #$F0
        AND CLR
        STA M+
        LDA T2
        ORS CLR
LOOKN9: RET LOOKNO
LOOKBG: ADD #10
LOOKG1: ADD A
        ADD A
        ADD A
        ADD A
        STA T2
        LDA #$0F
        AND CLR
        STA M+
        LDA T2
        ORS CLR
        RET LOOKNO
LOOK0:  STC CLR,#$99,#0         ; (and STY)
        RET LOOKNO
LOOKB:  LDA #1
        JMP LOOKON
LOOKU:  LDA #2
        JMP LOOKON
LOOKF:  LDA #4
        JMP LOOKON
LOOKR:  LDA #8
LOOKON: ORS STY
        RET LOOKNO
LOOK22: LDA #255-1
        JMP LOOKOF
LOOK24: LDA #255-2
        JMP LOOKOF
LOOK25: LDA #255-4
        JMP LOOKOF
LOOK27: LDA #255-8
LOOKOF: AND STY
        STA M+
        RET LOOKNO
; ---- 38 and 48. T3 = 0 for the letters, 1 for the ground
LOOK38: STC T3,#0
        JMP LOOKX
LOOK48: STC T3,#1
LOOKX:  CALL NEXTNO
        XOR #2
        JZ  LOOKRG
        XOR #2^5
        JNZ LOOKN9
        CALL NEXTNO
        STA T
        SUB #16
        JC  LOOKX8              ; 0 to 15 are the eight, and the eight light ones
        STA T
        SUB #216
        JC  LOOKCU
        SUB #12                 ; 232 to 255: from black to white
        JC  LOOKBL
        LDA #7
        JMP LOOKXD
LOOKBL: LDA #0
        JMP LOOKXD
LOOKX8: LDA T
        AND #7
        STA T2
        LDA T3
        JNZ LOOKX9
        LDA T
        SUB #8
        JC  LOOKX9
        LDA T2
        JMP LOOKL1
LOOKX9: LDA T2
        JMP LOOKXD
; ---- 16 to 231 are a cube: 36 times red, 6 times green, and blue, each from 0 to 5. 3 and more is on
LOOKCU: STC T2,#0
        LDA T
        SUB #108
        JC  LOOKC1
        STA T
        INC T2
LOOKC1: LDA T
        SUB #36
        JC  LOOKC2
        STA T
        JMP LOOKC1
LOOKC2: LDA T
        SUB #18
        JC  LOOKC3
        STA T
        LDA #2
        ORS T2
LOOKC3: LDA T
        SUB #6
        JC  LOOKC4
        STA T
        JMP LOOKC3
LOOKC4: LDA T
        SUB #3
        JC  LOOKX9
        LDA #4
        ORS T2
        JMP LOOKX9
LOOKRG: CALL NEXTNO             ; red, green and blue, each up to 255: its upper bit is what counts
        ADD A
        LDA #0
        ADC A
        STA T2
        CALL NEXTNO
        ADD A
        LDA #0
        ADC A
        ADD A
        ORS T2
        CALL NEXTNO
        ADD A
        LDA #0
        ADC A
        ADD A
        ADD A
        ORS T2
LOOKXD: STA T2
        LDA T3
        JNZ LOOKXG
        LDA T2
        JMP LOOKL0
LOOKXG: LDA T2
        JMP LOOKG1
; ---- A = the next number, or 0 if there is none
        LOOSE
NEXTNO: LDA LI
        XOR PI
        JZ  NEXTN9
        INC LI
        LML LI
        LDA M+
NEXTN9: RET NEXTNO

; ---- as it is when it is switched on
        LOOSE
VTINIT: STC VS,#0
        STC TNS,#0
        STC UTN,#0
        STC CLR,#$99,#0         ; (and STY)
        STC G0S,#0,#0           ; (and G1S)
        STC SHIFT,#0,#0         ; (and DECG)
        STC ORIG,#0,#1          ; (and AWM)
        STC CKM,#0,#0           ; (and LNM)
        STC INSM,#0,#0          ; (and WRAP)
        STC TOP,#0,#23          ; (and BOT)
        STC VR,#0
        STC VC,#0
        STC SAVR,#0,#0          ; (and SAVC)
        STC SAVCL,#$99,#0       ; (and SAVST)
        STC SAVG0,#0,#0         ; (and SAVG1)
        STC SAVSH,#0,#0         ; (and SAVOR)
        STC CURS,#1
        CALL CURSOR
        LML #0,#>TABS           ; a tab stops at every eighth column
        LDA #TENTHS-10
VTINI1: STI #1
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        ADD #1
        JNZ VTINI1
        RET VTINIT
