; ============================================================
;  The two screens: the copy of what the other side has drawn, and our own terminal, which shows it.
;
;  WHY A COPY. Not every terminal can do what a VT100 does: a Picoterm, for one, can't scroll a part of its screen. So our terminal is told only what every one knows, and what
;  it then has to show is worked out here. And the copy brings the screen back after a menu or a look back.
;
;  THE COPY. A row of the screen is a page of RAM:
;       0 to 79         the letters, each as its code in CP437
;       80 to 159       their colors: CLR
;       160 to 239      bold, underlined and so on: STY
;  ROWT is a ring of 256 places that says which page is which row. The screen is the 24 places from RBASE on. To scroll is to add 1 to RBASE: what was the top row is then the
;  youngest of those that have gone by, and looking back is to begin to read a little before RBASE. The new bottom row takes the page of the oldest one.
;  So nothing is ever moved. If only a part scrolls, its places in the ring change, and not its letters.
;
;  OUR TERMINAL. TR and TC are where its cursor is, and TCLR and TSTY how it writes now. It is told to go somewhere, or to write otherwise, only when a letter needs that. So the many
;  words of a BBS that change nothing never go out.
;       TR = $80: nobody knows the row. TC = $FF: nobody knows the column
; ============================================================

; ---- The letter in CH goes where the cursor is, and the cursor moves on. Behind the 80th it waits: only the next letter goes on in the next row. (A VT100 does it so, and
;      a program that fills the last column counts on it)
        LOOSE
PRINT:  LDA WRAP
        JZ  PRINT1
        STC WRAP,#0
        STC VC,#0
        LDA CH                  ; (a new row with a colored ground is painted, and that uses CH)
        STA KCH
        CALL DOWN
        LDA KCH
        STA CH
PRINT1: LDA INSM
        JNZ PRINT5
PRINT2: CALL KEEP
        LDA VR                  ; and now our terminal
        STA GR
        LDA VC
        STA GC
        LDA CLR
        STA NCLR
        LDA STY
        STA NSTY
        CALL CELL
        LDA VC
        XOR #79
        JZ  PRINT3
        INC VC
        RET PRINT
PRINT3: LDA AWM                 ; (if the other side has asked for it, the last column is written again and again)
        STA WRAP
        RET PRINT
PRINT5: LDA CH                  ; each letter pushes the rest of the row to the right
        STA KCH
        STC N,#1
        CALL MAKEGAP
        LDA KCH
        STA CH
        JMP PRINT2
; ---- CH, and how it is written, go into the copy at VC of the page RP.
;      A can't hold what is stored and the page too. So the page is first left in page PARK, and LMH M+ fetches it from there when A has the letter: PUT
        LOOSE
KEEP:   STC DIRTY,#1
        LDA CH
        STA SDT
        LDA VC
        STA X
        LDA RP
        STA X+1
        PUT X
        LDA #80
        ADDS X
        LDA CLR
        STA SDT
        PUT X
        LDA #80
        ADDS X
        LDA STY
        STA SDT
        PUT X
        RET KEEP
; ---- RP = the page of the cursor's row
        LOOSE
RPSET:  LDA VR
        CALL ROWPG
        STA RP
        RET RPSET
; ---- A = the page of row A
        LOOSE
ROWPG:  ADD RBASE
        LML A,#>ROWT
        LDA M+
        RET ROWPG

; ============================================================
;  What goes to our terminal
; ============================================================
; ---- One letter: CH, in the color NCLR and the style NSTY, at row GR and column GC
        LOOSE
CELL:   LDA TC
        XOR GC
        JNZ CELL1
        LDA TR
        XOR GR
        JZ  CELL2
CELL1:  CALL GOTO
CELL2:  LDA TCLR
        XOR NCLR
        JNZ CELL3
        LDA TSTY
        XOR NSTY
        JZ  CELL4
CELL3:  CALL LOOKS
CELL4:  LDA CH
        JN  CELL6
        SUB #32
        JC  CELL6
        LDA CH
        XOR #127
        JZ  CELL6
        LDA CH
        CALL TTY
CELL5:  LDA TC
        XOR #79
        JZ  CELL7
        INC TC
        RET CELL
CELL6:  CALL ODD
        JMP CELL5
CELL7:  STC TC,#$FF             ; behind the last column one terminal waits there, and one with a wide window goes on to the 81st
        RET CELL
; ---- A letter that is not ASCII. OURS says what our terminal has: 0 plain ASCII, 1 CP437, 2 UTF-8
        LOOSE
ODD:    LDA OURS
        JZ  ODD1
        XOR #2
        JZ  ODD2
        LDA CH                  ; (the first 32 are pictures in CP437, but a terminal takes them for codes)
        JNN ODD1
        CALL TTY
        RET ODD
ODD1:   LML CH,#>AP             ; what is most like it
        LDA M+
        CALL TTY
        RET ODD
ODD2:   LML CH,#>UHI            ; its number, U: 1110aaaa 10bbbbcc 10dddddd are 16 bits of it, and 110bbbcc 10dddddd are 11
        LDA M+
        STA UH
        LML CH,#>ULO
        LDA M+
        STA UL
        LDA UH
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F
        JZ  ODD3
        OR  #$E0
        CALL TTY
        LDA #$80
        JMP ODD4
ODD3:   LDA #$C0
ODD4:   STA T
        LDA UL                  ; (the upper two bits of UL, as the lower two)
        ADD A
        LDA #0
        ADC A
        STA T2
        LDA UL
        ADD A
        ADD A
        LDA T2
        ADC A
        STA T2
        LDA UH
        AND #$0F
        ADD A
        ADD A
        OR  T2
        OR  T
        CALL TTY
        LDA UL
        AND #$3F
        OR  #$80
        CALL TTY
        RET ODD
; ---- The terminal's cursor goes to row GR and column GC, in as few bytes as it can. Never with a tab: a Picoterm does nothing for one
        LOOSE
GOTO:   LDA TR
        XOR GR
        JZ  GOTO2
        LDA TR
        ADD #1
        XOR GR
        JNZ GOTO6
        LDA GC                  ; the next row: CR if it begins there, and LF. (This never scrolls: it was not in the last one)
        JZ  GOTO1
        XOR TC
        JNZ GOTO6
        JMP GOTO3
GOTO1:  LDA #13
        CALL TTY
GOTO3:  LDA #10
        JMP GOTO5
GOTO2:  LDA GC                  ; this row: CR, or one back
        JZ  GOTO4
        ADD #1
        XOR TC
        JNZ GOTO6
        LDA #8
        JMP GOTO5
GOTO4:  LDA #13
GOTO5:  CALL TTY
        JMP GOTO9
GOTO6:  CALL ESC                ; ESC [ row ; column H
        LDA GR
        ADD #1
        CALL NUM
        LDA GC
        JZ  GOTO7
        LDA #';'
        CALL TTY
        LDA GC
        ADD #1
        CALL NUM
GOTO7:  LDA #'H'
        CALL TTY
GOTO9:  LDA GR
        STA TR
        LDA GC
        STA TC
        RET GOTO
; ---- The cursor goes where the other side has it. This waits until nothing more comes, for most of its moves are on the way to somewhere else
        LOOSE
PLACEC: LDA VR
        STA GR
        LDA VC
        STA GC
        XOR TC
        JNZ PLACE1
        LDA TR
        XOR GR
        JZ  PLACE9
PLACE1: CALL GOTO
PLACE9: RET PLACEC
; ---- From now on the terminal writes as NCLR and NSTY say. First what it writes with, and then the colors. Not all in one: a Picoterm reads five numbers at the most.
;      To take something away, all of it goes, with 0, and then what stays comes again
        LOOSE
LOOKS:  LDA NSTY
        XOR #$FF
        AND TSTY
        JZ  LOOKS1
        LDA #0
        CALL PARM
        STC TCLR,#$99,#0        ; (and TSTY)
LOOKS1: LDA TSTY
        XOR #$FF
        AND NSTY
        STA T
        AND #1+16               ; (bold, or a light color)
        JZ  LOOKS2
        LDA #1
        CALL PARM
LOOKS2: LDA T
        AND #2
        JZ  LOOKS3
        LDA #4
        CALL PARM
LOOKS3: LDA T
        AND #4
        JZ  LOOKS4
        LDA #5
        CALL PARM
LOOKS4: LDA T
        AND #8
        JZ  LOOKS5
        LDA #7
        CALL PARM
LOOKS5: CALL PARMS
        LDA NSTY
        STA TSTY
        LDA NCLR
        XOR TCLR
        AND #$0F
        JZ  LOOKS6
        LDA NCLR
        AND #$0F
        ADD #30
        CALL PARM
LOOKS6: LDA NCLR
        XOR TCLR
        AND #$F0
        JZ  LOOKS7
        LDA NCLR
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F
        ADD #40
        CALL PARM
LOOKS7: CALL PARMS
        LDA NCLR
        STA TCLR
        RET LOOKS
; ---- one more number: ESC [ before the first, and ; before the others. PARMS: the m behind them, if there were any
        LOOSE
PARM:   STA PV
        LDA OPEN
        JNZ PARM1
        STC OPEN,#1
        CALL ESC
        JMP PARM2
PARM1:  LDA #';'
        CALL TTY
PARM2:  LDA PV
        CALL NUM
        RET PARM
        LOOSE
PARMS:  LDA OPEN
        JZ  PARMS9
        STC OPEN,#0
        LDA #'m'
        CALL TTY
PARMS9: RET PARMS
; ---- Before something is rubbed out or scrolls in: some terminals fill it with the color of the ground that they write on now. So that has to be none
        LOOSE
PLAIN:  LDA TCLR
        AND #$F0
        XOR #$90
        JNZ PLAIN1
        LDA TSTY
        AND #2+4+8
        JZ  PLAIN9
PLAIN1: STC NCLR,#$99,#0        ; (and NSTY)
        CALL LOOKS
PLAIN9: RET PLAIN
; ---- the cursor is seen, or not
        LOOSE
CURSOR: CALL ESC
        LDA #'?'
        CALL TTY
        LDA #25
        CALL NUM
        LDA CURS
        JZ  CURSO1
        LDA #'h'
        JMP CURSO2
CURSO1: LDA #'l'
CURSO2: CALL TTY
        RET CURSOR
; ---- ESC [
        LOOSE
ESC:    LDA #27
        CALL TTY
        LDA #'['
        CALL TTY
        RET ESC
; ---- A, up to 99, in digits
        LOOSE
NUM:    CALL DIGITS
        LDA T2
        JZ  NUM1
        ADD #'0'
        CALL TTY
NUM1:   LDA T3
        ADD #'0'
        CALL TTY
        RET NUM
; ---- A = ten times T2, and T3
        LOOSE
DIGITS: STA T3
        STC T2,#0
DIGIT1: LDA T3
        SUB #10
        JC  DIGIT9
        STA T3
        INC T2
        JMP DIGIT1
DIGIT9: RET DIGITS
; ---- Send A to our terminal. The UART says when its 16 places are all empty, and not how many are. So ROOM counts how many bytes may go without asking again
        LOOSE
TTY:    STA TXC
        LDA ROOM
        JNZ TX2A
TX1:    LDA LSR
        AND #$20
        JZ  TX1
        STC ROOM,#16
TX2A:   DEC ROOM
        LDA TXC
        STA RBR
        RET TTY

; ============================================================
;  Scrolling, and rubbing out
; ============================================================
; ---- one row down. In the last one of the part that scrolls, all of that goes up
        LOOSE
DOWN:   LDA VR
        XOR BOT
        JZ  DOWN1
        LDA VR
        XOR #23
        JZ  DOWN9               ; (below that part nothing scrolls)
        INC VR
        CALL RPSET
        RET DOWN
DOWN1:  LDA TOP
        STA ST
        STC N,#1
        CALL ROWSUP
DOWN9:  RET DOWN
; ---- N = how many rows, but no more than there are from ST to BOT. HIGH = how many those are
        LOOSE
HOWFAR: LDA BOT
        SUB ST
        ADD #1
        STA HIGH
        SUB N
        JNC HOWFA9
        LDA HIGH
        STA N
HOWFA9: RET HOWFAR
; ---- the rows from ST to BOT go up by N. First N come out at the top, and only then go N empty ones in at the bottom. The other way round the terminal would push its
;      last rows down, and a Picoterm has more rows than we use: it would keep them
        LOOSE
ROWSUP: CALL HOWFAR
        LDA HIGH
        XOR #24
        JZ  ALLUP1
        CALL PLAIN
        STC SDT,#'M'
        LDA ST
        CALL ROWSDO
        LDA BOT
        XOR #23
        JZ  ROWSU1              ; (what comes in from below is empty already)
        STC SDT,#'L'
        LDA BOT
        ADD #1
        SUB N
        CALL ROWSDO
ROWSU1: LDA ST                  ; the copy: the page of the top row becomes that of the bottom one, and all others move up by one
        ADD RBASE
        STA X
        LML A,#>ROWT
        LDA M+
        STA PG
ROWSU2: LDA BOT
        ADD RBASE
        XOR X
        JZ  ROWSU3
        LDA X
        ADD #1
        LML A,#>ROWT
        LDA M+
        LML X,#>ROWT
        STA M+
        INC X
        JMP ROWSU2
ROWSU3: LDA PG
        LML X,#>ROWT
        STA M+
        CALL RUBPG
        DEC N
        JNZ ROWSU1
        LDA CLR                 ; a colored ground: the new rows have it
        AND #$F0
        XOR #$90
        JZ  ROWSU9
        CALL PAINTS
ROWSU9: CALL RPSET
        RET ROWSUP
; ---- all 24 rows go up. Most terminals do that by themselves for a LF in the last row, and it is one byte. A Picoterm has 30 rows, and has to be told: ESC [ S. See KEY: 'R'
ALLUP1: CALL PLAIN
        LDA ROWS30
        JNZ ALLUP3
        LDA TR
        XOR #23
        JZ  ALLUP2
        STC GR,#23
        STC GC,#0
        CALL GOTO
ALLUP2: LDA #10
        CALL TTY
        JMP ALLUP4
ALLUP3: CALL ESC
        LDA #'S'
        CALL TTY
ALLUP4: CALL NEWROW
        LDA CLR
        AND #$F0
        XOR #$90
        JZ  ALLUP5
        STC GR,#23
        STC XN,#0
        CALL PAINT
ALLUP5: DEC N
        JNZ ALLUP1
        CALL RPSET
        RET ROWSUP
; ---- The ring goes on by one: the top row is now one that has gone by, and the new bottom row gets the page of the oldest. BACKN = how many have gone by
        LOOSE
NEWROW: LDA CAP                 ; (a capture writes it down: files.asm)
        JZ  NEWRO0
        LDA #0
        CALL ROWPG
        CALL CAPROW
NEWRO0: LDA RBASE
        ADD #24
        STA X
        SUB #PAGES
        LML A,#>ROWT
        LDA M+
        STA PG
        LML X,#>ROWT
        STA M+
        INC RBASE
        LDA BACKN
        XOR #PAGES-24
        JZ  NEWRO1
        INC BACKN
NEWRO1: CALL RUBPG
        RET NEWROW
; ---- the rows from ST to BOT go down by N: as above, with the two ends changed round
        LOOSE
ROWSDN: CALL HOWFAR
        CALL PLAIN
        STC SDT,#'M'
        LDA BOT
        ADD #1
        SUB N
        CALL ROWSDO
        STC SDT,#'L'
        LDA ST
        CALL ROWSDO
ROWSD1: LDA BOT
        ADD RBASE
        STA X
        LML A,#>ROWT
        LDA M+
        STA PG
ROWSD2: LDA ST
        ADD RBASE
        XOR X
        JZ  ROWSD3
        LDA X
        SUB #1
        LML A,#>ROWT
        LDA M+
        LML X,#>ROWT
        STA M+
        DEC X
        JMP ROWSD2
ROWSD3: LDA PG
        LML X,#>ROWT
        STA M+
        CALL RUBPG
        DEC N
        JNZ ROWSD1
        LDA CLR
        AND #$F0
        XOR #$90
        JZ  ROWSD9
        CALL PAINTS
ROWSD9: CALL RPSET
        RET ROWSDN
; ---- at the start of row A: ESC [ N, and the letter in SDT
        LOOSE
ROWSDO: STA GR
        STC GC,#0
        CALL GOTO
        CALL ESC
        LDA N
        XOR #1                  ; (1 need not be said)
        JZ  ROWSDA
        LDA N
        CALL NUM
ROWSDA: LDA SDT
        CALL TTY
        RET ROWSDO
; ---- all rows from ST to BOT are painted: what came in has a color. (Those that only moved are sent again too. It is rare)
        LOOSE
PAINTS: LDA ST
        STA GR
PAINT1: STC XN,#0
        CALL PAINT
        LDA GR
        XOR BOT
        JZ  PAINT9
        INC GR
        JMP PAINT1
PAINT9: RET PAINTS
; ---- The copy from column D up to E, in the page PG, is rubbed out. What is rubbed out has no letters and no style, but it has the color of the ground.
;      Each of the three parts in one run: the store moves MAR on, and A counts up to 0. 6 steps for each
        LOOSE
RUBPG:  STC D,#0,#80            ; all of it
RUBCO:  LDA CLR
        AND #$F0
        OR  #9
        JMP RUBCO0
RUBOUR: STC D,#0,#80            ; all of it, and for a row of our own: the other side's color is not for that
        LDA #$99
        JMP RUBCO0
RUBBOX: LDA #$99                ; the same for a part of one
RUBCO0: STA FV
        LDA D
        STA X
        LDA PG
        LML X,#PARK
        STA M+
        LDA D
        SUB E
        LML X,#PARK
        LMH M+
RUBCO1: STI #' '
        ADD #1
        JNZ RUBCO1
        LDA #160
        ADDS X
        LDA PG
        LML X,#PARK
        STA M+
        LDA D
        SUB E
        LML X,#PARK
        LMH M+
RUBCO2: STI #0
        ADD #1
        JNZ RUBCO2
        LDA #256-80
        ADDS X
        LDA PG
        LML X,#PARK
        STA M+
        LDA D
        SUB E
        LML X,#PARK
        LMH M+
RUBCO3: STI #$99
        ADD #1
        JNZ RUBCO3
        LDA FV
        XOR #$99
        JZ  RUBCO9
        XOR #$99                ; there is a color: once more, and slower
        STA SDT
        LDA D
        SUB E
        STA T
        LDA PG
        STA X+1
RUBCO4: PUT X
        INC X
        INC T
        JNZ RUBCO4
RUBCO9: RET RUBPG
; ---- the cursor's row is rubbed out from column D up to E, on both screens
        LOOSE
RUBROW: LDA RP
        STA PG
        CALL RUBPG/RUBCO
        LDA VR
        STA GR
        LDA D
        STA XN
        LDA CLR
        AND #$F0
        XOR #$90
        JNZ RUBRO1
        LDA E
        XOR #80
        JNZ RUBRO1
        CALL PLAIN
        LDA D
        STA GC
        CALL GOTO
        CALL ESC
        LDA #'K'
        CALL TTY
        RET RUBROW
RUBRO1: CALL PAINT
        RET RUBROW
; ---- all of row ROW, on both screens. RUBCOP: only in the copy, and on the terminal if it has a color
        LOOSE
RUBALL: CALL RUBCOP
        CALL PLAIN
        LDA CLR
        AND #$F0
        XOR #$90
        JNZ RUBAL9
        LDA ROW
        STA GR
        STC GC,#0
        CALL GOTO
        CALL ESC
        LDA #'K'
        CALL TTY
RUBAL9: RET RUBALL
        LOOSE
RUBCOP: LDA ROW
        CALL ROWPG
        STA PG
        CALL RUBPG
        LDA CLR
        AND #$F0
        XOR #$90
        JZ  RUBCP9
        LDA ROW
        STA GR
        STC XN,#0
        CALL PAINT
RUBCP9: RET RUBCOP
; ---- The whole screen is rubbed out. What was on it goes by, as if it had scrolled, so that one can look back at it: most BBSs begin every page so. (If nothing was written
;      since the last time, there is nothing to keep)
        LOOSE
WIPE:   STC WRAP,#0
        STC ROW,#0
WIPE1:  LDA DIRTY
        JZ  WIPE2
        CALL NEWROW
        JMP WIPE3
WIPE2:  LDA ROW
        CALL ROWPG
        STA PG
        CALL RUBPG
WIPE3:  INC ROW
        XOR #24
        JNZ WIPE1
        STC DIRTY,#0
        CALL CLS
        LDA CLR
        AND #$F0
        XOR #$90
        JZ  WIPE9
        STC ROW,#0
WIPE4:  LDA ROW
        STA GR
        STC XN,#0
        CALL PAINT
        INC ROW
        XOR #24
        JNZ WIPE4
WIPE9:  CALL RPSET
        RET WIPE
; ---- our terminal is empty. Where its cursor is then, they do not agree on
        LOOSE
CLS:    CALL PLAIN
        CALL ESC
        LDA #'2'
        CALL TTY
        LDA #'J'
        CALL TTY
        STC TR,#$80,#$FF        ; (and TC)
        RET CLS
; ---- N empty places go in at the cursor, and what was there goes to the right, and out behind column 80
        LOOSE
MAKEGAP:
        LDA N                   ; (more than a row is a row)
        SUB #80
        JC  MAKEG1
        STC N,#80
MAKEG1: STC D,#79               ; backwards: from the last column on, each letter comes from N before it
        LDA #79
        SUB N
        STA N
        STC DIR,#$FF
        CALL SLIDE
        RET MAKEGAP
; ---- The letters of the cursor's row, from the cursor to the last column, are brought from elsewhere in there: that for column D from column N, and then the next pair, in the
;      direction DIR. Where N is no place from the cursor to the last column, it is an empty one. Then the terminal gets all of that part again
        LOOSE
SLIDE:  LDA #80
        SUB VC
        STA HIGH                ; so many places there are
        STA CNT
SLIDE1: LDA N
        SUB VC
        SUB HIGH                ; (N before the cursor is a large number here, so one look is enough for both ends)
        JNC SLIDE2
        LDA N
        STA X
        CALL BRING
        JMP SLIDE3
SLIDE2: LDA RP                  ; an empty one
        STA PG
        LDA D
        STA KD
        ADD #1
        STA E
        CALL RUBPG/RUBCO
        LDA KD
        STA D
SLIDE3: LDA DIR
        ADDS D
        LDA DIR
        ADDS N
        DEC CNT
        JNZ SLIDE1
        LDA VR
        STA GR
        LDA VC
        STA XN
        CALL PAINT
        RET SLIDE
; ---- the letter at column X of page RP, with its color and style, goes to column D too
        LOOSE
BRING:  LDA D
        STA XN
        LDA RP
        STA X+1
        STA XN+1
        STC T,#TENTHS-3
BRING1: GET X
        STA SDT
        PUT XN
        LDA #80
        ADDS X
        LDA #80
        ADDS XN
        INC T
        JNZ BRING1
        RET BRING

; ============================================================
;  Rows that are laid out whole: after a menu, for a look back, and for our own lists
; ============================================================
; ---- Row GR of the copy goes to the terminal from column XN on, whatever is there. It is held against a page that is all zeros, and no letter is a 0
        LOOSE
PAINT:  LDA GR
        CALL ROWPG
        STA XN+1
        STC OLDP,#>NONE
        CALL DIFF
        RET PAINT
; ---- Row GR of the terminal shows the page OLDP, from column XN on. Now it is to show the page XN+1. Only what is different is sent
        LOOSE
DIFF:   LDA XN                  ; the letter,
        LDM OLDP
        LMPA
        STA T
        LDA XN+
        LMPA
        STA CH
        XOR T
        STA SDT
        LDA XN                  ; its color,
        ADD #80
        LDM OLDP
        LMPA
        STA T
        LDA XN+
        ADD #80
        LMPA
        STA NCLR
        XOR T
        ORS SDT
        LDA XN                  ; and its style
        ADD #160
        LDM OLDP
        LMPA
        STA T
        LDA XN+
        ADD #160
        LMPA
        STA NSTY
        XOR T
        OR  SDT
        JZ  DIFF1
        LDA XN
        STA GC
        CALL CELL
DIFF1:  INC XN
        XOR #80
        JNZ DIFF
        RET DIFF
