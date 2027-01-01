; ============================================================
;  The screen
; ============================================================
;
; Each row is laid out in ROWBUF as it should be, and held against SCR, a copy of what the terminal shows. Only what is different is sent. So going from one layout to another does not
; flicker, and a key sends a few dozen letters and not 1,920.
; A letter with $80 added is dark on light. What is bold is said by BROW and BCOL: one row, from one column on. Bold is only there to please. A terminal
; that does not know it shows the same letters, and nothing has to be read from it.

NUMEND  = 77            ; the last column of the values at the right
MID     = 46            ;   and where their names begin

; ---- The layout is another one, or PRO's base: the buttons have to be drawn too, and another row is bold
        LOOSE
FRESH:  STC BTND,#1
        CALL FORGET
        LDA LAY
        XOR #1
        JZ  FRESH1
        XOR #1^2
        JZ  FRESH2
        STC BCOL,#31
        LDA BASE                ; the row of PRO's base
        XOR #10
        JZ  FRESH3
        XOR #10^16
        JZ  FRESH4
        XOR #16^8
        JZ  FRESH5
        LDA #5
        JMP FRESH9
FRESH3: LDA #1
        JMP FRESH9
FRESH4: LDA #3
        JMP FRESH9
FRESH5: LDA #4
        JMP FRESH9
FRESH1: STC BCOL,#42
        LDA #6
        JMP FRESH9
FRESH2: STC BCOL,#MID+2
        LDA #5
FRESH9: STA BROW
        CALL FORGET
        RET FRESH
; ---- row BROW is sent anew, for what was bold is to be plain, or the other way round. A 0 in SCR is no letter that could be wanted
        LOOSE
FORGET: CALL POLL
        LDA BROW
        ADD #>SCR
        STA QH
        STC QL,#0
FORGE1: LDA QH
        LML QL,#PARK
        STA M+
        LML QL,#PARK
        LMH M+
        STI #0
        INC QL
        XOR #80
        JNZ FORGE1
        RET FORGET
; ---- the terminal was just cleared. So each row of SCR is blank. (They lie a page apart: then the column is the low byte)
        LOOSE
CLRSCR: STC ROW,#23
CLRSC1: LDA ROW
        ADD #>SCR
        LMH A
        LML #0
        LDA #TENTHS-80
CLRSC2: STI #' '
        ADD #1
        JNZ CLRSC2
        DEC ROW
        JNN CLRSC1
        STC TR,#$FF
        STC ATT,#0,#0           ; (and BROW)
        RET CLRSCR

; ---- Row DRAWN is made right
        LOOSE
DRAW:   LDA DRAWN
        STA ROW
        SUB #8
        JC  DRAW1
        LDA BTND                ; the lower half changes only if the buttons do
        JNZ DRAW1
        STC DRAWN,#24
        JMP DRAW9
DRAW1:  CALL LAYROW
        CALL SENDR
        INC DRAWN
        XOR #24
        JNZ DRAW9
        STC BTND,#0
DRAW9:  RET DRAW
        LOOSE
SENDR:  CALL POLL
        STC COL,#0
        LDA ROW
        ADD #>SCR
        STA QH
SENDR1: LML COL,#ROWBUF
        LDA M+
        JNZ SENDR2
        LDA #' '                ; (what nobody has written to is 0)
SENDR2: STA CH
        LDA COL
        LDM QH
        LMPA
        XOR CH
        JZ  SENDR9
        LDA QH
        LML COL,#PARK
        STA M+
        LDA CH
        LML COL,#PARK
        LMH M+
        STA M+
        LDA TR                  ; is the cursor there already?
        XOR ROW
        JNZ SENDR3
        LDA TC
        XOR COL
        JZ  SENDR4
SENDR3: LDA COL
        CALL GOTO
SENDR4: CALL SENDC
SENDR9: INC COL
        XOR #80
        JNZ SENDR1
        RET SENDR
; ---- the cursor goes to row ROW and column A
        LOOSE
GOTO:   STA TC
        LDA ROW
        STA TR
        CALL ESC
        LDA TR
        CALL DEC2
        LDA #59                 ; (a semicolon)
        CALL TX
        LDA TC
        CALL DEC2
        LDA #'H'
        CALL TX
        RET GOTO
; ---- A and 1, in decimal digits
        LOOSE
DEC2:   ADD #1
        STC T2,#0
DEC2A:  SUB #10
        JC  DEC2B
        STA T
        INC T2
        LDA T
        JMP DEC2A
DEC2B:  ADD #10+'0'
        STA T
        LDA T2
        JZ  DEC2C
        ADD #'0'
        CALL TX
DEC2C:  LDA T
        CALL TX
        RET DEC2
        LOOSE
ESC:    LDA #27
        CALL TX
        LDA #'['
        CALL TX
        RET ESC
; ---- send CH, as it has to be written
        LOOSE
SENDC:  LDA CH
        AND #$80
        JNZ SENDC2
        LDA ROW
        XOR BROW
        JNZ SENDC1
        LDA COL
        SUB BCOL
        JC  SENDC1
        LDA #1
        JMP SENDC2
SENDC1: LDA #0
SENDC2: STA T
        XOR ATT
        JZ  SENDC4
        LDA T
        STA ATT
        CALL ESC                ; ESC [ 0 m first: there is no other way back that all terminals have
        LDA #'0'
        CALL TX
        LDA #'m'
        CALL TX
        LDA ATT
        JZ  SENDC4
        CALL ESC
        LDA ATT
        JN  SENDC3
        LDA #'1'
        JMP SENDCM
SENDC3: LDA #'7'
SENDCM: CALL TX
        LDA #'m'
        CALL TX
SENDC4: LDA CH
        AND #$7F
        CALL TX
        INC TC
        XOR #80
        JNZ SENDC9
        STC TR,#$FF             ; behind the last column no two terminals have the cursor in the same place
SENDC9: RET SENDC
; ---- all is drawn: the cursor waits behind the value
        LOOSE
CURSOR: LDA BROW
        STA ROW
        XOR TR
        JNZ CURSO1
        LDA TC
        XOR #NUMEND+1
        JZ  CURSO9
CURSO1: LDA #NUMEND+1
        CALL GOTO
CURSO9: RET CURSOR

; ============================================================
;  What belongs in row ROW
; ============================================================
        MACRO PRINT             ; PRINT column,"text"
        LML #\1,#ROWBUF
        TEXT \2
        STI #0
        ENDM
        MACRO ITEM              ; the next one in the bar at the top: ITEM how many columns,"text"
        LML COL,#ROWBUF
        TEXT \2
        STI #0
        LDA #\1
        ADDS COL
        ENDM
        LOOSE
LAYROW: STC XI,#0
LAYRO0: LDA #0
        LML XI,#ROWBUF
        STA M+
        INC XI
        XOR #80
        JNZ LAYRO0
        LDA ROW
        JZ  ROWTOP
        XOR #8
        JZ  ROWDAS
        XOR #8^23
        JZ  ROWBOT
        LDA ROW
        SUB #9
        JNC ROWBTN
        LDA LAY
        XOR #1
        JZ  ROWSCI
        XOR #1^2
        JZ  ROWRPN
        JMP ROWPRO
LAYRO9: RET LAYROW

        LOOSE
ROWDAS: LDA #'-'
        JMP ROWDA1
ROWBA0: LDA #$80                ; the two bars are dark
ROWDA1: STA T
        STC XI,#0
ROWDA2: LDA T
        LML XI,#ROWBUF
        OR  M+
        JNN ROWDA3
        AND #$7F
        JNZ ROWDA4
        LDA #' '
ROWDA4: OR  #$80
ROWDA3: LML XI,#ROWBUF
        STA M+
        INC XI
        XOR #80
        JNZ ROWDA2
        JMP LAYRO9
; ---- the bar at the bottom
        LOOSE
ROWBOT: LDA LAY
        XOR #4
        JZ  ROWBO4
        PRINT 2,"Shift: the upper one of two"
        LDA LAY
        XOR #1
        JZ  ROWBO1
        PRINT 35,"~ with parentheses"
        PRINT 56,"` programmer's"
        JMP ROWBA0
ROWBO1: PRINT 35,"~ RPN"
        PRINT 46,"` programmer's"
        JMP ROWBA0
ROWBO4: PRINT 2,"The marked line is what you type in"
        PRINT 43,"` back"
        JMP ROWBA0
; ---- and the one at the top
        LOOSE
ROWTOP: PRINT 1,"CALCULATOR"
        STC COL,#14
        LDA LAY
        XOR #4
        JZ  ROWTO8
        LDA LAY
        XOR #2
        JNZ ROWTO1
        ITEM 6,"RPN"
ROWTO1: LDA ANG
        XOR #K_90
        JZ  ROWTO2
        XOR #K_90^K_PI2
        JZ  ROWTO3
        ITEM 6,"GRD"
        JMP ROWTO4
ROWTO2: ITEM 6,"DEG"
        JMP ROWTO4
ROWTO3: ITEM 6,"RAD"
ROWTO4: LDA DMODE
        JZ  ROWTO5
        XOR #1
        JZ  ROWTO6
        XOR #1^2
        JZ  ROWTO7
        ITEM 5,"SI"
        JMP ROWTOA
ROWTO5: ITEM 7,"NORM"
        JMP ROWTOA
ROWTO6: ITEM 6,"SCI"
        JMP ROWTOA
ROWTO7: ITEM 6,"ENG"
ROWTOA: LDA HYP
        JZ  ROWTOB
        ITEM 6,"HYP"
ROWTOB: LML #MEM,#KEEP          ; (the first byte of a number is 0 only if the number is)
        LDA M+
        JZ  ROWBA0
        ITEM 1,"M"
        JMP ROWBA0
ROWTO8: ITEM 6,"PRO"
        LDA WBY
        XOR #1
        JZ  ROWTO9
        XOR #1^2
        JZ  ROWTOC
        ITEM 10,"32 BITS"
        JMP ROWTOD
ROWTO9: ITEM 9,"8 BITS"
        JMP ROWTOD
ROWTOC: ITEM 10,"16 BITS"
ROWTOD: LDA SGND
        JZ  ROWTOE
        ITEM 1,"SIGNED"
        JMP ROWBA0
ROWTOE: ITEM 1,"UNSIGNED"
        JMP ROWBA0

; ---- The top half with parentheses. At the left are the last five sums, at the right M, the second answer, the sum and the value
        LOOSE
ROWSCI: LDA ROW
        XOR #1
        JZ  RSCI1
        XOR #1^7
        JZ  LAYRO9
        LDA ROW                 ; rows 2 to 6: 40 letters from HIST, so from 40 times (ROW - 2) on. That is 8 times 5 times it
        SUB #2
        STA T
        ADD A
        ADD A
        ADD T
        ADD A
        ADD A
        ADD A
        STA XI
        STC YI,#1
RSCI2:  LML XI,#HIST
        LDA M+
        LML YI,#ROWBUF
        STA M+
        INC XI
        INC YI
        XOR #1+HROW
        JNZ RSCI2
        LDA ROW
        XOR #2
        JZ  RSCI3
        XOR #2^4
        JZ  RSCI4
        XOR #4^5
        JZ  ROWSUM
        XOR #5^6
        JZ  ROWVAL
        JMP LAYRO9
RSCI1:  PRINT 1,"Before"
        JMP LAYRO9
RSCI3:  LML #MEM,#KEEP          ; M, if it isn't 0
        LDA M+
        JZ  LAYRO9
        PRINT MID,"M"
        LDA #MEM
        JMP ROWNUM
RSCI4:  LDA SECF                ; the second answer of >P and >R
        JZ  LAYRO9
        XOR #1
        JZ  RSCI5
        PRINT MID,"y:"
        JMP RSCI6
RSCI5:  PRINT MID,"Angle:"
RSCI6:  LDA #S_2
        CALL LOADV
        JMP ROWNU1
; ---- the sum: as much of its end as there is room for
        LOOSE
ROWSUM: STC D1,#NUMEND-41       ; (so many letters: it begins behind HIST's rows)
        LDA LAY
        XOR #4
        JNZ ROWSU1
        STC D1,#NUMEND
ROWSU1: LDA TE
        JZ  LAYRO9
        STA XI
        SUB #1                  ; (a blank at the end, as behind nCr, is not wanted)
        LML A,#TXT
        LDA M+
        XOR #' '
        JNZ ROWSU2
        DEC XI
ROWSU2: LDA #NUMEND
        STA YI
ROWSU3: DEC XI
        LML XI,#TXT
        LDA M+
        LML YI,#ROWBUF
        STA M+
        DEC YI
        LDA XI
        JZ  LAYRO9
        DEC D1
        JNZ ROWSU3
        LDA YI                  ; there is more of it: .. says so
        ADD #1
        LML A,#ROWBUF
        STI #'.'
        STI #'.'
        JMP LAYRO9
; ---- the value, or what is wrong, or the number as it is being typed
        LOOSE
ROWVAL: LDA MSG
        JNZ ROWMSG
        LDA STATE
        XOR #TYPING
        JZ  ROWTYP
        LDA #X
ROWNUM: CALL LOADV/LOADVK
ROWNU1: STC ENDC,#NUMEND
ROWNU2: CALL WRITE
        JMP ROWNU3
ROWNU3: CALL RIGHT
        JMP LAYRO9
ROWTYP: LDA OPST
        STA XI
        LDA TE
        SUB OPST
        STA NBL
        LDA #NUMEND+1
        SUB NBL
        STA YI
ROWTY1: LML XI,#TXT
        LDA M+
        LML YI,#ROWBUF
        STA M+
        INC XI
        INC YI
        XOR #NUMEND+1
        JNZ ROWTY1
        JMP LAYRO9
        LOOSE
ROWMSG: XOR #M_DOM
        JZ  ROWMS1
        XOR #M_DOM^M_BIG
        JZ  ROWMS2
        XOR #M_BIG^M_ZERO
        JZ  ROWMS3
        PRINT NUMEND-10,"Too complex"
        JMP LAYRO9
ROWMS1: PRINT NUMEND-11,"Domain error"
        JMP LAYRO9
ROWMS2: PRINT NUMEND-7,"Overflow"
        JMP LAYRO9
ROWMS3: PRINT NUMEND-13,"Divide by zero"
        JMP LAYRO9
; ---- NB goes to ROWBUF, and ends at column ENDC
        LOOSE
RIGHT:  LDA NBS
        STA XI
        LDA ENDC
        ADD #1
        SUB NBL
        STA YI
RIGHT1: LML XI,#ROWBUF
        LDA M+
        LML YI,#ROWBUF
        STA M+
        INC XI
        INC YI
        DEC NBL
        JNZ RIGHT1
        RET RIGHT

; ---- The top half in RPN: the stack at the right, M and LASTx at the left
        LOOSE
ROWRPN: LDA ROW
        XOR #2
        JZ  RRPN2
        XOR #2^3
        JZ  RRPN3
        XOR #3^4
        JZ  RRPN4
        XOR #4^5
        JZ  RRPN5
        JMP LAYRO9
RRPN2:  LML #MEM,#KEEP
        LDA M+
        JZ  RRPN2A
        PRINT 1,"M"
        LDA #MEM
        CALL LEFT
RRPN2A: PRINT MID,"T"
        LDA #TT
        JMP ROWNUM
RRPN3:  PRINT 1,"LASTx"
        LDA #LASTX
        CALL LEFT
        PRINT MID,"Z"
        LDA #Z
        JMP ROWNUM
RRPN4:  PRINT MID,"Y"
        LDA #Y
        JMP ROWNUM
RRPN5:  PRINT MID,"X"
        JMP ROWVAL
; ---- the slot at A, at the left
        LOOSE
LEFT:   CALL LOADV/LOADVK
        STC ENDC,#HROW
        CALL WRITE
        CALL RIGHT
        RET LEFT

; ============================================================
;  The buttons: rows 9 to 22. For each row of buttons one with the upper names, one with the buttons, and one that is blank
; ============================================================
        LOOSE
ROWBTN: LDA ROW                 ; which row of buttons (1 to 5, and 16 times that), and which row of those three?
        SUB #9
        STC D2,#$10
ROWBT1: STA D1
        SUB #3
        JC  ROWBT2
        STA D1
        LDA #$10
        ADDS D2
        LDA D1
        JMP ROWBT1
ROWBT2: LDA D1
        XOR #2
        JZ  LAYRO9
        STC PL,#<BUTTS-1,#>BUTTS-1
ROWBT3: CALL POLL
        NXA PL                  ; see FIND
        JZ  LAYRO9
        STA BPLACE
        NXA PL
        AND LAY
        STA CY
        NXA PL
        STA BKEY
        NXA PL
        NXA PL
        STA KCL
        NXA PL
        NXA PL
        LDA BPLACE
        AND #$F0
        XOR D2
        JNZ ROWBT4
        LDA CY
        JNZ ROWBT5
ROWBT4: NXA PL                  ; not in this row, or not in this layout
        JNZ ROWBT4
        JMP ROWBT3
ROWBT5: LDA BPLACE              ; it begins at 7 times its column, and 1, or 2 at the right
        AND #15
        STA T
        SUB #6                  ; (the carry is 1 at the left)
        LDA #2
        SBB #0
        ADD T
        ADD T
        ADD T
        ADD T
        ADD T
        ADD T
        ADD T
        STA FACE
        STC WIDTH,#5
        LDA BKEY
        XOR #CRK
        JNZ ROWBT6
        STC WIDTH,#19
ROWBT6: CALL LABEL
        LDA D1
        JNZ ROWBT8
        LDA T2                  ; its upper name. Is there one?
        JZ  ROWBT3
        CALL LABEL
ROWBT7: CALL CENTER
        JMP ROWBT3
ROWBT8: LDA T2
        JZ  ROWB8A
        CALL SKIPLB
ROWB8A: LDA NLEN                ; the key beside it, if the name isn't just that
        XOR #1
        JNZ ROWB8B
        LML #NB,#ROWBUF
        LDA M+
        XOR BKEY
        JZ  ROWB8C
ROWB8B: CALL SHOWK
ROWB8C: CALL CENTER
        LDA KCL                 ; a digit that the base does not have is not dark
        XOR #@K_DIG
        JNZ ROWB8D
        LDA LAY
        XOR #4
        JNZ ROWB8D
        LDA BKEY
        STA KOP
        CALL DIGVAL
        LDA D1
        STC D1,#1
        SUB BASE
        JNC ROWBT3
ROWB8D: LDA WIDTH
        XOR #19
        JNZ ROWB8E
        DEC WIDTH               ; (the widest one leaves a column for Ent)
ROWB8E: LML FACE,#ROWBUF
        LDA M+
        JNZ ROWB8F
        LDA #' '
ROWB8F: OR  #$80
        LML FACE,#ROWBUF
        STA M+
        INC FACE
        DEC WIDTH
        JNZ ROWB8E
        JMP ROWBT3
; ---- the next name, up to a : or a 0, goes to NB. NLEN = how long it is, and T2 = what ended it
        LOOSE
LABEL:  STC YI,#NB
LABEL1: NXA PL
        STA T2
        JZ  LABEL2
        XOR #':'
        JZ  LABEL2
        LDA T2
        LML YI,#ROWBUF
        STA M+
        INC YI
        JMP LABEL1
LABEL2: LDA YI
        SUB #NB
        STA NLEN
        RET LABEL
        LOOSE
SKIPLB: NXA PL
        JNZ SKIPLB
        RET SKIPLB
; ---- NB goes in the middle of WIDTH columns from FACE on
        LOOSE
CENTER: LDA WIDTH
        SUB NLEN                ; (that is never below 0, so the carry is 0)
        SHR A
        ADD FACE
        STA YI
        STC XI,#NB
CENTE1: LML XI,#ROWBUF
        LDA M+
        LML YI,#ROWBUF
        STA M+
        INC YI
        INC XI
        DEC NLEN
        JNZ CENTE1
        RET CENTER
; ---- the key's name behind the button
        LOOSE
SHOWK:  LDA BKEY
        XOR #ESCK
        JZ  SHOWK1
        XOR #ESCK^BSK
        JZ  SHOWK2
        XOR #BSK^CRK
        JZ  SHOWK3
        LDA FACE
        ADD WIDTH
        STA YI
        LDA BKEY
        LML YI,#ROWBUF
        STA M+
        JMP SHOWK9
SHOWK1: PRINT 77,"Esc"
        JMP SHOWK9
SHOWK2: PRINT 77,"BS"
        JMP SHOWK9
SHOWK3: PRINT 76,"Ent"
SHOWK9: RET SHOWK

; ============================================================
;  Before: the sums that were
; ============================================================
; ---- The sum is done. It is laid out as a row of 40 letters, and waits behind the other five: it still stands at the right.
;      If it is too long its end goes, for the answer is what counts
        LOOSE
LOG:    VX
        CALL WRITE
        STC YI,#HLAST
LOG1:   LDA #0
        LML YI,#HIST
        STA M+
        INC YI
        XOR #HLAST+HROW
        JNZ LOG1
        LDA #HLAST+HROW         ; the answer, at the right
        SUB NBL
        STA YI
        STA T2
        LDA NBS
        STA XI
LOG2:   LML XI,#ROWBUF
        LDA M+
        LML YI,#HIST
        STA M+
        INC XI
        INC YI
        XOR #HLAST+HROW
        JNZ LOG2
        DEC T2                  ; (there is a blank between)
        STC XI,#0
        STC YI,#HLAST
LOG3:   LDA XI
        XOR TE
        JZ  LOG5
        LDA YI
        XOR T2
        JZ  LOG4
        LML XI,#TXT
        LDA M+
        LML YI,#HIST
        STA M+
        INC XI
        INC YI
        JMP LOG3
LOG4:   LDA T2                  ; no room for all of it
        SUB #2
        LML A,#HIST
        STI #'.'
        STI #'.'
LOG5:   STC PEND,#1
        RET LOG
; ---- A new sum begins: now that one goes to the others, and the oldest goes. And so does a second answer
        LOOSE
FLUSH:  STC SECF,#0
        LDA PEND
        JZ  FLUSH9
        STC PEND,#0
        STC XI,#0
FLUSH1: CALL POLL
        LDA XI
        ADD #HROW
        LML A,#HIST
        LDA M+
        LML XI,#HIST
        STA M+
        INC XI
        XOR #HLAST
        JNZ FLUSH1
FLUSH9: RET FLUSH

; ============================================================
;  A number as it is written
; ============================================================
; ---- WRITEX: X, as it goes into the text of the sum
        LOOSE
WRITEX: VX
        LDA LAY
        XOR #4
        JZ  WRITX4
        CALL WRITE
        JMP WRITX9
WRITX4: CALL WRITEP
WRITX9: RET WRITEX
; ---- V goes to NB: NBS is where it begins, and NBL how long it is.
;      It has 12 digits at the most, and no zeros at the end. PNT digits stand before the point, and EXPO is what stands behind the e
;
;       NORM    from 0.0001 up to 999999999999 as it is, and the others as SCI
;       SCI     one digit before the point
;       ENG     one to three, so that EXPO can be divided by 3
;       SI      the same, with a letter in place of the e: 4.7k. Where there is no letter, as ENG
        LOOSE
WRITE:  CALL ROUND
        STC YI,#NB
        STC NBS,#NB
        STC EXPO,#0
        LDA FS
        JZ  WRIT1
        LDA #'-'
        CALL PUTN
WRIT1:  LDA FA
        JNZ WRIT2
        LDA #'0'
        CALL PUTN
        JMP WRIT9
WRIT2:  LDA DP                  ; NZ: how many digits are there, without the zeros at the end?
        ADD #SHOWN
        STA XI
WRIT3:  DEC XI
        LML XI
        LDA M+
        JZ  WRIT3
        LDA XI
        ADD #1
        SUB DP
        STA NZ
        LDA DMODE
        JZ  WRITN
        XOR #1
        JZ  WRITS
        LDA DX                  ; ENG and SI: EXPO = DX, less what is left of it by 3
        ADD #126                ; (that is 42 times 3, so that it is not below 0)
WRIT4:  SUB #3
        JNC WRIT4
        ADD #3
        STA PNT
        LDA DX
        SUB PNT
        STA EXPO
        INC PNT
        JMP WRIT5
WRITN:  LDA DX
        ADD #4
        SUB #4+SHOWN
        JNC WRITS
        LDA DX
        ADD #1
        STA PNT
        JMP WRIT5
WRITS:  LDA DX
        STA EXPO
        STC PNT,#1
; ---- the digits, and the point
WRIT5:  LDA DP
        STA XI
        LDA PNT
        JZ  WRIT6
        JNN WRIT7
WRIT6:  LDA #'0'                ; 0.00123: PNT is -2
        CALL PUTN
        LDA #'.'
        CALL PUTN
WRIT6A: LDA PNT
        JZ  WRIT6B
        LDA #'0'
        CALL PUTN
        INC PNT
        JMP WRIT6A
WRIT6B: DEC PNT                 ; (there has been a point)
WRIT7:  LML XI
        LDA M+
        ADD #'0'
        CALL PUTN
        INC XI
        LDA NZ
        JZ  WRIT7A
        DEC NZ
WRIT7A: LDA PNT
        JN  WRIT8
        DEC PNT
        JNZ WRIT7               ; (a digit before the point, and perhaps a 0 that belongs there)
        LDA NZ
        JZ  WRITE1
        DEC PNT
        LDA #'.'
        CALL PUTN
        JMP WRIT7
WRIT8:  LDA NZ
        JNZ WRIT7
; ---- and what stands behind it
WRITE1: LDA EXPO
        JZ  WRIT9
        LDA DMODE
        XOR #3
        JNZ WRITE4
        LDA EXPO                ; a letter for -12 to 9
        ADD #12
        STA T
        SUB #22
        JNC WRITE4
        LDA T
        JZ  WRITLP
        SUB #3
        JZ  WRITLN
        SUB #3
        JZ  WRITLU
        SUB #3
        JZ  WRITLM
        SUB #6
        JZ  WRITLK
        SUB #3
        JZ  WRITLB
        LDA #'G'
        JMP WRITE3
WRITLP: LDA #'p'
        JMP WRITE3
WRITLN: LDA #'n'
        JMP WRITE3
WRITLU: LDA #'u'
        JMP WRITE3
WRITLM: LDA #'m'
        JMP WRITE3
WRITLK: LDA #'k'
        JMP WRITE3
WRITLB: LDA #'M'
WRITE3: CALL PUTN
        JMP WRIT9
WRITE4: LDA #'e'
        CALL PUTN
        LDA EXPO
        JNN WRITE5
        XOR #$FF
        ADD #1
        STA EXPO
        LDA #'-'
        CALL PUTN
        LDA EXPO
WRITE5: STC T2,#0
WRITE6: SUB #10
        JC  WRITE7
        STA T
        INC T2
        LDA T
        JMP WRITE6
WRITE7: ADD #10+'0'
        STA T
        LDA T2
        JZ  WRITE8
        ADD #'0'
        CALL PUTN
WRITE8: LDA T
        CALL PUTN
WRIT9:  LDA YI
        SUB NBS
        STA NBL
        RET WRITE
        LOOSE
PUTN:   LML YI,#ROWBUF
        STA M+
        INC YI
        RET PUTN
