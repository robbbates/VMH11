; ============================================================
;  The screen of the file manager: a list that the arrows go through, the menus, and the bottom line, where it says and asks things.
;
;  To draw is to lay out each row as it should be in ROWBUF, to hold it against SCR, a copy of what the terminal shows, and to send only what is different. So no key
;  has to know what it changes. It sets DRAWN to 0, and that is all. A key that is waiting goes first: DRAW stops at that row, and puts the rest right later.
;  A letter with bit 7 on is a dark one. (The text editor and the spreadsheet do the same. This is the shortest of the three to read.)
;
;  Keys wait in the UART, which holds 16. That is enough here, for nothing takes long but a transfer, and that wants none.
; ============================================================
; ---- The list is read, and it waits for a key
MAIN:   CALL NEXTK
        JZ  MAIN                ; (0: a key that nobody here knows. What the bottom line says stays)
        STC DRAWN,#0
        CALL HELP               ; what was said has been read
; ---- what a key does. (XOR #a and then XOR #b is XOR #a^b: so A is 0 if the key was b)
DOKEY:  LDA CH
        XOR #27
        JZ  ESCAPE
        XOR #27^13              ; Enter: what can be done with this file?
        JZ  ESCAPE
        XOR #13^9
        JZ  PICKF
        XOR #9^12               ; Ctrl-L: draw it all anew
        JZ  ANEW
        XOR #12^$B3             ; Delete
        JZ  DELETE
        XOR #$B3^$C3
        JZ  KRIGHT
        XOR #$C3^$C4
        JZ  KLEFT
        XOR #$C4^$C2
        JZ  KDOWN
        XOR #$C2^$C1
        JZ  KUP
        XOR #$C1^$B6
        JZ  KPGDN
        XOR #$B6^$B5
        JZ  KPGUP
        XOR #$B5^$C8
        JZ  KHOME
        XOR #$C8^$C6
        JZ  KEND
        LDA CH
        JN  MAIN
        CALL UPPER
LETTER: LDA CH
        XOR #'R'
        JZ  RECV
        XOR #'R'^'S'
        JZ  SEND
        XOR #'S'^'D'
        JZ  DELETE
        XOR #'D'^'F'
        JZ  GOTO
        XOR #'F'^'L'            ; look at the card again
        JZ  READ
        JMP MAIN
ANEW:   CALL CLS
        JMP MAIN
; ---- the arrows. LK = the file that is chosen, from 0 on, and three stand in a row
KRIGHT: LDA #1
        JMP KFWD
KDOWN:  LDA #3
        JMP KFWD
KPGDN:  LDA #FILES
KFWD:   ADD LK
        JC  KEND
        STA T
        SUB NF
        JNC KEND
        LDA T
        JMP KGO
KLEFT:  LDA #1
        JMP KBACK
KUP:    LDA #3
        JMP KBACK
KPGUP:  LDA #FILES
KBACK:  STA T
        LDA LK
        SUB T
        JNC KGO
KHOME:  LDA #0
        JMP KGO
KEND:   LDA NF
        JZ  KGO
        SUB #1
KGO:    STA LK
        CALL SEE
        JMP MAIN
; ---- LTOP = the first file on the screen, so that LK is there too. A screen holds FILES
        LOOSE
SEE:    LDA LK
        SUB LTOP
        JC  SEE1
        SUB #FILES
        JC  SEE9
        LDA #FILES
        ADDS LTOP
        JMP SEE
SEE1:   LDA LTOP                ; (LTOP is 0, 63, 126, ... so this ends at 0)
        SUB #FILES
        STA LTOP
        JMP SEE
SEE9:   RET SEE
; ---- Tab: the list of the folders. It is the second menu, and it opens at the folder that we are in
PICKF:  LDA HERE_
        STA FOLDER
        STC MNU,#1,#0           ; (and MLIN)
        FOLDERROW
        STC MKEY,#0,#1          ; (and MIN: a letter means a line)
        STC MSGL,#<T_HOW,#>T_HOW
        STC DRAWN,#0
        JMP MENU1
; ---- F: to the folder that is typed. Nothing is typed: the list
GOTO:   STC WANT,#0
        LDA #<Q_FOLD
        CALL PROMPT
        JZ  GOTO2
        STC FOLDER,#$FF         ; (no folder has this number)
        STC FE,#<SDNAME
        STC FI,#<FOLDT
        CALL FOLDOF/FOLDIS
        LDA FOLDER
        XOR #$FF
        JZ  NOFILE
        LDA FOLDER
        JMP TOFOL1
GOTO2   = PICKF
; ---- to the folder at FI in FOLDT, and TOFOL1: to folder A
TOFOLD: LDA FI
        ADD #4
        LML A,#>FOLDT
        LDA M+
TOFOL1: STA HERE_
        STC LK,#0,#0            ; (and LTOP)

; ============================================================
;  The folder's files go from the card into RAM: LIST. Each has 20 bytes there: 14 for the name, and 6 for the length
; ============================================================
READ:   LDA HERE_
        STA FOLDER
        STC NF,#0
        STC READING,#1          ; (if the card is not there: see SAY)
        STC DRAWN,#0
        CALL SDMNT
READ1:  LML DOFF,#>SDBUF
        LDA M+
        JZ  READ6               ; an entry that starts with a 0 is free
        LDA NF
        CALL ENTRY
        LDA DOFF
        STA TP
        STC CNT,#TENTHS-13
READ2:  LML TP,#>SDBUF          ; the name,
        LDA M+
        JZ  READ3
        STA SDT
        PUT QL
        CALL QON
        INC TP
        INC CNT
        JNZ READ2
READ3:  LDA #TENTHS-7           ; and blanks up to 20
        ADDS CNT
READ4:  STC SDT,#' '
        PUT QL
        CALL QON
        INC CNT
        JNZ READ4
        CALL LENGTH
        CALL DIGITS
        INC NF
READ6:  CALL SDNXT
        JNZ READ1
        STC READING,#0
READ7:  LDA NF                  ; how many there are goes into the top line
        STA N0
        STC N1,#0,#0
        LML #<T_NUM,#>T_NUM
        STI #' '
        STI #' '
        STI #' '
        STC QL,#<T_COUNT,#>T_COUNT
        CALL DIGITS
        FOLDERFIND              ; and the folder's name too. It ends at the first two blanks, or with its line
        STC FQ,#<T_FOLD
        STC CH,#0
READ8:  NXA PL
        JN  READ9
        STA DEST
        XOR #' '
        OR  CH                  ; (CH is 0 if the one before was a blank too)
        JZ  READ9
        LDA DEST
        LML FQ,#>T_FOLD
        STA M+
        INC FQ
        LDA DEST
        XOR #' '
        STA CH
        JMP READ8
READ9:  LML FQ,#>T_FOLD
        STI #' '
        INC FQ
        XOR #<T_FOLD+21
        JNZ READ9
        LDA LK                  ; there may be fewer files than before
        SUB NF
        JC  READ11
        LDA NF
        JZ  READ12
        SUB #1
READ12: STA LK
READ11: CALL SEE
        JMP MAIN
; ---- Q = where file A is in LIST: 20 times A from its start. That is 4 times (4 times A, and A)
        LOOSE
ENTRY:  STA DEST
        STA QL
        STC QH,#0
        CALL TWICE
        CALL TWICE
        LDA DEST
        ADDS QL
        LDA #0
        ADCS QH
        CALL TWICE
        CALL TWICE
        LDA #>LIST
        ADDS QH
        RET ENTRY
; ---- Q is doubled
        LOOSE
TWICE:  LDA QL
        ADDS QL
        LDA QH
        ADCS QH
        RET TWICE
; ---- the number N, up to 131,072, in digits. The last one goes to before Q, and the others before that
        LOOSE
DIGITS: STC REM,#0              ; N, divided by 10 again and again: the digits come last first
        STC CNT,#TENTHS-24
DIGIT1: LDA N0                  ; N and REM move left, a bit at a time,
        ADDS N0
        LDA N1
        ADCS N1
        LDA N2
        ADCS N2
        LDA REM
        ADCS REM
        SUB #10                 ;   and where 10 goes into REM, a 1 goes into N
        JC  DIGIT2
        STA REM
        INC N0
DIGIT2: INC CNT
        JNZ DIGIT1
        LDA REM
        ADD #'0'
        STA SDT
        LDA QL
        JNZ DIGIT3
        DEC QH
DIGIT3: DEC QL
        PUT QL
        LDA N0
        OR  N1
        OR  N2
        JNZ DIGITS
        RET DIGITS

; ============================================================
;  The bottom line
; ============================================================
; ---- Something is to be said: the text at A in page TXT. The list is read again, for it may be another one now. But if it was that which went wrong,
;      there is none, and that is said
SAY:    STA MSGL
        STC MSGH,#>TXT
        STC DRAWN,#0
        STC QUEST,#0
        LDA BUSY
        JZ  SAY1
        CALL CLS                ; the terminal may have shown some of what the two said to each other
        STC BUSY,#0
SAY1:   LDA READING
        JZ  READ
        STC READING,#0
        STC NF,#0
        LDA HERE_
        STA FOLDER
        JMP READ7
; ---- and what it says when there is nothing to say
        LOOSE
HELP:   STC MSGL,#<T_HELP,#>T_HELP
        STC QUEST,#0
        RET HELP
; ---- a transfer begins: say so, all of it, even if a key is waiting
        LOOSE
SAYGO:  STC MSGL,#<M_GO,#>M_GO
        STC QUEST,#0
        STC FORCE,#1
        CALL DRAW
        STC FORCE,#0
        RET SAYGO
; ---- Ask for a name: the question at A in page TX2. If WANT is 1 the name of the chosen file is there already, and Enter takes it. The first letter that is typed
;      puts it away. What is typed is in SDNAME, with zeros up to its 13th byte. A = how long it is, and OWN is 1 if it is the chosen one's still. Esc goes to MAIN
        LOOSE
PROMPT: STA QUEST
        CALL NONE
        LDA WANT
        JZ  PROMP2
        LDA NF
        JZ  PROMP2
        LDA LK
        CALL ENTRY
PROMP1: GET QL                  ; its name, and then the blanks behind it go
        LML LEN,#>SDNAME
        STA M+
        CALL QON
        INC LEN
        XOR #<SDNAME+12
        JNZ PROMP1
        STC OWN,#1
PROMP3: LDA LEN
        SUB #1
        LML A,#>SDNAME
        LDA M+
        XOR #' '
        JNZ PROMP2
        CALL RUBOUT
        JMP PROMP3
PROMP2: STC DRAWN,#0
        CALL NEXTK
        XOR #13
        JZ  PROMP9
        XOR #13^27
        JZ  PROMP8
        XOR #27^3
        JZ  PROMP8
        XOR #3^8
        JZ  PROMP6
        XOR #8^127
        JZ  PROMP6
        XOR #127^$B3
        JZ  PROMP6
        LDA CH
        JN  PROMP2
        SUB #' '
        JC  PROMP2
        JNZ PROMP7
        CALL MINE               ; a blank: none stands before a name. So D NAME may be typed, as it always could be
        LDA LEN
        XOR #<SDNAME
        JZ  PROMP2
PROMP7: CALL MINE
        LDA LEN
        XOR #<SDNAME+12
        JZ  PROMP2
        LDA CH
        CALL UPPER
        LML LEN,#>SDNAME
        STA M+
        INC LEN
        JMP PROMP2
PROMP6: STC OWN,#0
        LDA LEN
        XOR #<SDNAME
        JZ  PROMP2
        CALL RUBOUT
        JMP PROMP2
PROMP8: CALL HELP
        STC DRAWN,#0
        JMP MAIN
PROMP9: CALL HELP               ; (it is answered)
        LDA LEN
        SUB #<SDNAME
        RET PROMPT
; ---- what is typed is the person's own now: the name of the chosen file goes
        LOOSE
MINE:   LDA OWN
        JZ  MINE9
        CALL NONE
MINE9:  RET MINE
; ---- no name: 13 zeros
        LOOSE
NONE:   STC OWN,#0
        STC LEN,#<SDNAME+13
NONE1:  DEC LEN
        LML LEN,#>SDNAME
        STI #0
        LDA LEN
        XOR #<SDNAME
        JNZ NONE1
        RET NONE
; ---- the last letter goes
        LOOSE
RUBOUT: DEC LEN
        LML LEN,#>SDNAME
        STI #0
        RET RUBOUT

; ============================================================
;  Drawing
; ============================================================
        LOOSE
DRAW:   STC ROW,#0
DRAW1:  LDA FORCE
        JNZ DRAW2
        LDA LSR                 ; a key goes first
        AND #1
        JNZ DRAW9
DRAW2:  CALL LAYROW
        CALL ROWOUT
        INC ROW
        XOR #ROWS
        JNZ DRAW1
        CALL PLACEC
        STC DRAWN,#1
DRAW9:  RET DRAW
; ---- ROWBUF = row ROW as it should be
        LOOSE
LAYROW: CALL BLANK
        STC COL,#0
        LDA ROW
        JZ  LAYTOP
        SUB #1
        JZ  LAY9                ; (row 1 is empty)
        XOR #ROWS-2
        JZ  LAYBOT
        LDA ROW                 ; I = the first file of this row: 3 times (ROW - 2) from LTOP on
        SUB #2
        STA T
        ADD T
        ADD T
        ADD LTOP
        JC  LAY9
        STA LI
LAY1:   LDA LI
        SUB NF
        JNC LAY9
        LDA LI
        XOR LK
        JNZ LAY2
        LDA COL                 ; the chosen one has a mark, and there is the cursor
        STA CCOL
        LDA ROW
        STA CROW
        LML COL,#ROWBUF
        STI #'>'
LAY2:   LDA #2
        ADDS COL
        LDA LI
        CALL ENTRY
        STC CNT,#TENTHS-20
LAY3:   GET QL
        LML COL,#ROWBUF
        STA M+
        CALL QON
        INC COL
        INC CNT
        JNZ LAY3
        LDA #4                  ; 26 for each
        ADDS COL
        INC LI
        JZ  LAY9
        LDA COL
        SUB #78
        JC  LAY1
        JMP LAY9
LAYTOP: STC QL,#<T_TITLE,#>T_TITLE
        CALL WORDS
        STC CROW,#0,#0          ; (and CCOL: where the cursor is if there are no files)
        JMP LAY9
LAYBOT: INC COL
        LDA QUEST
        JZ  LAYBO1
        STA QL                  ; a question, and what has been typed
        STC QH,#>TX2
        CALL WORDS
        STC QL,#<SDNAME,#>SDNAME
        CALL WORDS
        LDA ROW
        STA CROW
        LDA COL
        STA CCOL
        JMP LAYBO2
LAYBO1: LDA MSGL
        STA QL
        LDA MSGH
        STA QH
        CALL WORDS
LAYBO2: STC COL,#0              ; all of it is dark
        LDA #WIDE
        CALL DARK
LAY9:   RET LAYROW
; ---- the text at Q goes into ROWBUF from COL on
        LOOSE
WORDS:  GET QL
        JZ  WORDS9
        LML COL,#ROWBUF
        STA M+
        INC QL
        INC COL
        JMP WORDS
WORDS9: RET WORDS
; ---- ROWBUF is all blank
        LOOSE
BLANK:  STC MARL,#0
        LML MARL,#ROWBUF
        LDA #TENTHS-WIDE
BLANK1: STI #' '
        ADD #1
        JNZ BLANK1
        RET BLANK
; ---- ROWBUF is dark from COL up to column A
        LOOSE
DARK:   STA DEST
DARK1:  LML COL,#ROWBUF
        LDA M+
        OR  #$80
        LML COL,#ROWBUF
        STA M+
        INC COL
        XOR DEST
        JNZ DARK1
        RET DARK
; ---- ROWBUF = row ROW as the terminal shows it
        LOOSE
SCRROW: CALL ROWAT
        STC COL,#0
SCRRO1: GET QL
        LML COL,#ROWBUF
        STA M+
        CALL QON
        INC COL
        XOR #WIDE
        JNZ SCRRO1
        RET SCRROW
; ---- send what is in ROWBUF and not in row ROW of the screen
        LOOSE
ROWOUT: CALL ROWAT
        STC COL,#0
ROWOU1: LML COL,#ROWBUF
        LDA M+
        STA SDT
        GET QL
        XOR SDT
        JZ  ROWOU4
        PUT QL
        LDA TR                  ; is the terminal's cursor there already?
        XOR ROW
        JNZ ROWOU2
        LDA TC
        XOR COL
        JZ  ROWOU3
ROWOU2: LDA ROW
        STA TR
        LDA COL
        STA TC
        CALL GOXY
ROWOU3: LDA SDT                 ; dark or not, is the terminal in that already?
        AND #$80
        XOR ATT
        JZ  ROWOU5
        XORS ATT
        CALL ESC                ; ESC [ 7 m, or ESC [ 0 m
        LDA ATT
        JZ  ROWOU6
        LDA #7
ROWOU6: ADD #'0'
        CALL TX
        LDA #'m'
        CALL TX
ROWOU5: LDA SDT
        AND #$7F
        CALL TX
        INC TC
ROWOU4: CALL QON
        INC COL
        XOR #WIDE
        JNZ ROWOU1
        RET ROWOUT
; ---- Q goes on by one
        LOOSE
QON:    INC QL
        JNZ QON1
        INC QH
QON1:   RET QON
; ---- Q = where row ROW is in SCR: 80 times ROW from its start. That is 16 times (5 times ROW), so the upper four bits of that are the page
        LOOSE
ROWAT:  LDA ROW
        ADD A
        ADD A
        ADD ROW
        STA QL
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        ADD #>SCR
        STA QH
        LDA QL
        ADD A
        ADD A
        ADD A
        ADD A
        STA QL
        RET ROWAT
; ---- the cursor goes to where it belongs, CROW and CCOL
        LOOSE
PLACEC: LDA CROW
        STA TR
        LDA CCOL
        STA TC
        CALL GOXY
        RET PLACEC
; ---- the terminal's cursor goes to TR and TC: ESC [ row ; column H, from 1 on
        LOOSE
GOXY:   CALL ESC
        LDA TR
        CALL TWO
        LDA #';'
        CALL TX
        LDA TC
        CALL TWO
        LDA #'H'
        CALL TX
        RET GOXY
; ---- A + 1, up to 80, in two digits
        LOOSE
TWO:    ADD #1
        STC T,#'0'
TWO1:   STA T2ND
        SUB #10
        JC  TWO2
        STA T2ND
        INC T                   ; (that leaves T in A)
        LDA T2ND
        JMP TWO1
TWO2:   LDA T
        CALL TX
        LDA T2ND
        ADD #'0'
        CALL TX
        RET TWO
; ---- ESC [
        LOOSE
ESC:    LDA #27
        CALL TX
        LDA #'['
        CALL TX
        RET ESC
; ---- an empty screen, and SCR says so too
        LOOSE
CLS:    CALL ESC
        LDA #'0'
        CALL TX
        LDA #'m'
        CALL TX
        CALL ESC
        LDA #'2'
        CALL TX
        LDA #'J'
        CALL TX
        CALL EMPTY
        RET CLS
        LOOSE
EMPTY:  STC ROW,#0
EMPTY1: CALL ROWAT
        STC CNT,#TENTHS-80
        STC SDT,#' '
EMPTY2: PUT QL
        CALL QON
        INC CNT
        JNZ EMPTY2
        INC ROW
        XOR #ROWS
        JNZ EMPTY1
        STC TR,#$FF             ; (nobody knows where the cursor is)
        STC ATT,#0
        STC DRAWN,#0
        RET EMPTY

; ============================================================
;  The keys. CH = the next one, and A too. The arrows and those beside them come as ESC [ A or ESC [ 5 ~. They are $C1 to $C8 here, which is the letter with
;  bit 7 on, or $B3 for Delete, $B5 for PgUp and $B6 for PgDn, which is the digit with bit 7 on
; ============================================================
        LOOSE
NEXTK:  LDA DRAWN               ; first the screen. (If a key comes while it is drawn, that stops, and the key waits already)
        JNZ IDLE
        CALL DRAW
IDLE:   LDA HELD
        JNZ KEY
        LDA LSR
        AND #1
        JZ  IDLE
KEY:    CALL TAKE
        XOR #10                 ; some terminals send this behind Enter. It is no key
        JZ  KEYNO
        XOR #10^27
        JNZ KEY9
        CALL SOON               ; Esc, or the start of an arrow?
        JZ  KEY9
        CALL TAKE
        XOR #'['
        JZ  KEY2
        XOR #'['^'O'
        JZ  KEY2
        LDA CH                  ; it was Esc, and another key that came close behind. That one waits
        STA HELD
        STC CH,#27
        JMP KEY9
KEY2:   STC KN,#0
KEY3:   CALL SOON
        JZ  KEYNO
        CALL TAKE
        SUB #64
        JNC KEY5
        LDA KN                  ; a digit. (Two of them: a key that nobody here knows)
        JZ  KEY4
        STC CH,#'9'
KEY4:   LDA CH
        STA KN
        JMP KEY3
KEY5:   LDA CH
        XOR #'~'
        JNZ KEY6
        LDA KN
        XOR #'2'                ; Ins, and F5 and beyond: no keys here
        JZ  KEYNO
        XOR #'2'^'9'
        JZ  KEYNO
        XOR #'9'^'7'            ; Home and End have more than one code each, for terminals do not agree
        JZ  KEYHOM
        XOR #'7'^'1'
        JZ  KEYHOM
        XOR #'1'^'8'
        JZ  KEYEND
        XOR #'8'^'4'
        JZ  KEYEND
        LDA KN
        JMP KEY7
KEYHOM: LDA #'H'
        JMP KEY7
KEYEND: LDA #'F'
        JMP KEY7
KEY6:   LDA CH
        SUB #'I'                ; the keys are A to H
        JNC KEYNO
        LDA CH
KEY7:   OR  #$80
        STA CH
        JMP KEY9
KEYNO:  STC CH,#0
KEY9:   LDA CH
        RET NEXTK
; ---- the byte that waits. (There is one)
        LOOSE
TAKE:   LDA HELD
        JZ  TAKE1
        STA CH
        STC HELD,#0
        LDA CH
        RET TAKE
TAKE1:  LDA RBR
        STA CH
        RET TAKE
; ---- does another byte come within 50 thousandths of a second? A = 0: no. An arrow's bytes follow each other much faster, and a finger much slower
        LOOSE
SOON:   STC T0,#0,#TENTHS-72    ; (72 times 256 times round, and once is 20 steps)
SOON1:  LDA LSR
        AND #1
        JNZ SOON9
        INC T0
        JNZ SOON1
        INC T1
        JNZ SOON1
SOON9:  RET SOON

; ============================================================
;  The menus: banks/shared/menu.asm has all of it but the words, and how this ROM draws
; ============================================================
MENUS   = 2             ; how many there are
BOX     = 28            ; how wide one is
UPK     = $C1           ; the keys, as KEY gives them
DOWNK   = $C2
RIGHTK  = $C3
LEFTK   = $C4
DELK    = $B3
        MACRO MENUDRAW
        CALL DRAW
        ENDM
        MACRO MENUROW
        CALL SCRROW
        ENDM
        MACRO MENUDARK
        STA MARL
        LDA MC
        STA COL
        LDA MARL
        CALL DARK
        ENDM
        MACRO MENUSEND
        CALL ROWOUT
        ENDM
        MACRO MENUASK           ; (the bottom line says how already: see ESCAPE)
        CALL PLACEC
        CALL NEXTK/IDLE
        JZ  MENU1               ; (no key: but it may have stopped the drawing)
        XOR #9                  ; Tab is one down
        JNZ MENUA1
        STC CH,#DOWNK
MENUA1: LDA CH
        ENDM
        MACRO MENUKEY           ; those with bit 7 on are End, PgUp and the like
        LDA MKEY
        JN  MENUKY
        ENDM
ESCAPE: STC MSGL,#<T_HOW,#>T_HOW
        STC DRAWN,#0
        JMP MENU
        INCLUDE ../../shared/menu.asm
; ---- What was chosen: a letter with bit 7 on, as if it had been typed. Or $A0 and more: that folder. All others are keys
MENUGO: LDA MKEY
        JNN MENUKY
        CALL HELP
        STC DRAWN,#0
        LDA MKEY
        SUB #$A0
        SUB #FOLDERN
        JC  MENUF
        LDA MKEY
        AND #$7F
        STA CH
        JMP LETTER
MENUF:  FOLDERPICK
        JMP TOFOLD
MENUKY: CALL HELP
        STC DRAWN,#0
        LDA MKEY
        STA CH
        XOR #27                 ; Esc: only the menu goes
        JZ  MAIN
        JMP DOKEY
