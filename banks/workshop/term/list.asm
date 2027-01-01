; ============================================================
;  Our own rows: the list (the phone book, or the networks), the status line, the bottom line, and what is typed there. And what is kept on the card.
;
;  To draw is to lay out each row as it should be, to hold it against what the terminal shows there, and to send only what is different. SHOW has the page that each of its rows
;  shows. So it is the same work whether a list, a menu or the other side's screen is to be seen, and after a menu the screen comes back by itself.
; ============================================================

; ---- The list
BOOK:   STC VIEW,#1             ; read the phone book, every time: it may have been changed in the editor
        LDA LKIND
        JZ  BOOK0
        STC LKIND,#0,#0         ; (and IA)
        STC LK,#0,#0            ; (and LTOP)
BOOK0:  STC SDWHY,#1
        JMP BOOKGET
BOOK2:  STC VIEW,#1
BOOK1:  LDA VIEW                ; (a question during a call goes back to the call)
        JZ  TOCALL
        STC BARS,#1
        STC QUEST,#0
        STC DRAWN,#0
BOOK3:  CALL NEXTK
        JZ  BOOK3
        SAYS M_HELP             ; what was said has been read
        STC TAIL,#0
        STC DRAWN,#0
        LDA CH
        XOR #27
        JZ  LESC
        XOR #27^29
        JZ  MENUS2
        XOR #29^13
        JZ  LENTER
        XOR #13^12
        JZ  LANEW
        XOR #12^$C2
        JZ  LDOWN
        XOR #$C2^$C1
        JZ  LUP
        XOR #$C1^$B6
        JZ  LPGDN
        XOR #$B6^$B5
        JZ  LPGUP
        XOR #$B5^$C8
        JZ  LHOME
        XOR #$C8^$C6
        JZ  LEND
        LDA KSP
        JNZ BOOK3
; ---- a letter: the next name that begins so
        LDA NI
        JZ  BOOK3
        STA CNT
        LDA CH
        CALL UPPER
        STA CH
        LDA LK
        STA I
LFIND:  INC I
        XOR NI
        JNZ LFIND1
        STC I,#0
LFIND1: LDA I
        CALL FIRST
        CALL UPPER
        XOR CH
        JZ  LFIND2
        DEC CNT
        JNZ LFIND
        JMP BOOK3
LFIND2: LDA I
        JMP LGO
LESC:   LDA CONN                ; Esc: back to the call, if there is one. Else the menus
        JNZ TOCALL
        LDA LKIND               ; (and from the networks to the phone book)
        JNZ BOOK
        JMP MENUS2
LANEW:  CALL ANEW
        JMP BOOK3
LDOWN:  LDA #1
        JMP LFWD
LPGDN:  LDA #LINES-1
LFWD:   STC DIR,#1
        ADD LK
        JC  LEND
        STA T
        SUB NI
        JNC LEND
        LDA T
        JMP LGO
LUP:    LDA #1
        JMP LBACK
LPGUP:  LDA #LINES-1
LBACK:  STA T
        STC DIR,#$FF
        LDA LK
        SUB T
        JNC LGO
LHOME:  STC DIR,#1
        LDA #0
        JMP LGO
LEND:   STC DIR,#$FF
        LDA NI
        JZ  BOOK3
        SUB #1
LGO:    STA LK
        CALL SEE
        JMP BOOK3
; ---- LK is to be a line that can be chosen: no heading. It goes on in the direction DIR, and at an end it turns round, once. And LTOP is set so that LK is on the screen
        LOOSE
SEE:    STC CNT,#TENTHS-2
SEE1:   LDA LK
        CALL FIRST
        XOR #'#'
        JNZ SEE3
        LDA DIR
        ADDS LK
        SUB NI                  ; (before the first line is 255: that is beyond the last one too)
        JC  SEE1
        LDA DIR                 ; turn round: back onto the line that it came from
        XOR #$FF
        ADD #1
        STA DIR
        ADDS LK
        INC CNT
        JNZ SEE1
SEE3:   LDA LTOP
        SUB LK
        JC  SEE4
        LDA LK                  ; it is the first one on the screen, or before that: show the one above too. It may be its heading
        JZ  SEE5
        SUB #1
SEE5:   STA LTOP
        RET SEE
SEE4:   LDA LK
        SUB LTOP
        SUB #LINES
        JC  SEE9
        LDA LK
        SUB #LINES-1
        STA LTOP
SEE9:   RET SEE
; ---- A = the first letter of line A
        LOOSE
FIRST:  CALL LINEAT
        GET PL
        RET FIRST
; ---- P = where line A begins
        LOOSE
LINEAT: STA T
        LML T,#>LPL
        LDA M+
        STA PL
        LML T,#>LPH
        LDA M+
        STA PH
        RET LINEAT
; ---- Enter
LENTER: LDA NI
        JZ  BOOK3
        LDA LK
        CALL ITEM
        LDA LKIND
        JNZ JOIN
        LML #0,#>LINEB
        LDA M+
        XOR #'#'
        JZ  BOOK3
        JMP DIAL

; ---- Line A goes to LINEB, and is taken apart: a name, perhaps cp437 or utf8, and behind the last blank an address. IB and IE = where the name begins and ends, IA = where
;      the address begins, ICS = 1 for utf8. One word alone is an address, and its own name
        LOOSE
ITEM:   CALL LINEAT
        STC D,#0
ITEM1:  GET PL
        SUB #32
        JC  ITEM2
        LDA D
        XOR #120                ; (the rest of a very long line is left out)
        JZ  ITEM2
        GET PL
        LML D,#>LINEB
        STA M+
        INC D
        INC PL
        JNZ ITEM1
        INC PH
        JMP ITEM1
ITEM2:  LML D,#>LINEB
        STI #0
ITEM3:  STC ICS,#0,#0           ; (and IB. From here on for a line that was typed)
        STC D,#0
ITEM4:  LML D,#>LINEB           ; to its end,
        LDA M+
        JZ  ITEM5
        INC D
        JMP ITEM4
ITEM5:  CALL TRIM               ;   and back over blanks there
        LML D,#>LINEB
        STI #0
        LDA D
        STA IE
        STA KD
        CALL WORD
        LDA D
        STA IA
        JZ  ITEM9
        CALL TRIM
        LDA D
        STA IE
        CALL WORD               ; the word before it
        LDA IE
        SUB D
        XOR #4
        JZ  ITEM6
        XOR #4^5
        JNZ ITEM9
        LDA #'C'                ; cp437?
        JMP ITEM7
ITEM6:  LDA #'U'                ; utf8?
ITEM7:  STA T
        LML D,#>LINEB
        LDA M+
        AND #$DF
        XOR T
        JNZ ITEM9
        LDA IE
        SUB #1
        LML A,#>LINEB
        LDA M+
        XOR #'7'
        JZ  ITEM8
        XOR #'7'^'8'
        JNZ ITEM9
        INC ICS
ITEM8:  CALL TRIM
        LDA D
        STA IE
        JNZ ITEM9
        LDA IA                  ; (and no name at all: then it is the address)
        STA IB
        LDA KD
        STA IE
ITEM9:  RET ITEM
; ---- D goes back over the blanks before it
        LOOSE
TRIM:   LDA D
        JZ  TRIM9
        SUB #1
        LML A,#>LINEB
        LDA M+
        XOR #' '
        JNZ TRIM9
        DEC D
        JMP TRIM
TRIM9:  RET TRIM
; ---- and over the word before it
        LOOSE
WORD:   LDA D
        JZ  WORD9
        SUB #1
        LML A,#>LINEB
        LDA M+
        XOR #' '
        JZ  WORD9
        DEC D
        JMP WORD
WORD9:  RET WORD


; ============================================================
;  The card: PHONE.TXT, and TERM.SET, which has one letter: what our terminal has. Both are in the folder TXT
; ============================================================
; ---- Look for the file SDNAME in the folder TXT. A = 0: SLOT and DOFF say where its entry is. (No routine: if the card does not answer, this is left by a jump, and a
;      routine that is left so could be called again while it is still under way)
        MACRO FINDF
        CALL SDMNT
        STC SDNB,#<SDNAME
        CALL SDFND
        ENDM
; ---- The phone book is read into LIST, and then it is shown. No more than 10K of it
BOOKGET: STC NI,#0
        LML #<SDNAME,#>SDNAME
        TEXT "PHONE.TXT\0\0\0\0"
        FINDF
        JNZ NOBOOK
        LDA DOFF                ; its length: the last three bytes of its entry
        ADD #13
        LML A,#>SDBUF
        LDA M+
        STA LEN0
        LDA DOFF
        ADD #14
        LML A,#>SDBUF
        LDA M+
        STA LEN1
        LDA DOFF
        ADD #15
        LML A,#>SDBUF
        LDA M+
        JNZ BOOKG1
        LDA LEN1
        SUB #>LISTN-LIST
        JC  BOOKG2
BOOKG1: STC LEN0,#$FF,#>LISTN-LIST-256    ; (and LEN1)
BOOKG2: STC LEN2,#0             ; (here it counts the sectors)
BOOKG3: LDA LEN2                ; sector n goes to LIST, and 512 n further on
        ADD A
        ADD #>LIST
        STA X+1
        STC X,#0
        LDA SLOT
        STA C3
        LDA LEN2
        STA C4
        LDA #0
        CALL SDIO
        INC LEN2                ; (so many pages are there now. Is the end in them?)
        ADD A
        STA T
        LDA LEN1
        SUB T
        JNC BOOKG3
        LDA LEN1                ; a 0 behind it
        ADD #>LIST
        LML LEN0,#0
        LMH A
        STI #0
        CALL INDEX
        JMP BOOK1
NOBOOK: LDA MODEM               ; (that there is no modem is worse news, and it is there already)
        XOR #2
        JNZ BOOK1
        SAYS M_NOBOO
        JMP BOOK1
; ---- The text at LIST: where does each of its lines begin? Empty ones, and those with a ; in front, are none. Then a line is chosen that can be
        LOOSE
INDEX:  STC NI,#0
        STC PL,#<LIST,#>LIST
INDEX1: GET PL                  ; blanks in front, and the end of the line before
        JZ  INDEX8
        SUB #33
        JNC INDEX2
        CALL PON
        JMP INDEX1
INDEX2: GET PL
        XOR #';'
        JZ  INDEX3
        LML NI,#>LPL
        LDA PL
        LML NI,#>LPL
        STA M+
        LDA PH
        LML NI,#>LPH
        STA M+
        INC NI
        XOR #250                ; (no more than that)
        JZ  INDEX8
INDEX3: GET PL
        JZ  INDEX8
        SUB #32
        JC  INDEX1
        CALL PON
        JMP INDEX3
INDEX8: STC DIR,#1
        LDA LK                  ; (there may be fewer lines than before)
        SUB NI
        JC  INDEX9
        STC LK,#0,#0            ; (and LTOP)
INDEX9: LDA NI
        JZ  INDE10
        CALL SEE
INDE10: RET INDEX
; ---- P goes on by one
        LOOSE
PON:    INC PL
        JNZ PON1
        INC PH
PON1:   RET PON
; ---- which letters our terminal has: at the start, and when it is chosen
        LOOSE
SETNAM: LML #<SDNAME,#>SDNAME
        TEXT "TERM.SET\0\0\0\0\0"
        RET SETNAM
SETGET: CALL SETNAM
        FINDF
        JNZ START4
        LDA SLOT
        STA C3
        STC C4,#0
        STC X,#<SDBUF,#>SDBUF
        LDA #0
        CALL SDIO
        LML #0,#>SDBUF
        LDA M+
        XOR #'P'
        JZ  START4
        XOR #'P'^'C'
        JZ  SETGE1
        XOR #'C'^'U'
        JNZ START4
        INC OURS
SETGE1: INC OURS
        CALL ANEW
        JMP START4
; ---- SLOT = the entry of the file SDNAME in the folder TXT. If there is none, it gets the first that is free, and its length is 0. A = 1: none is free
        LOOSE
ENTRY:  FINDF
        JZ  SETPU2
        CALL SDMNT/SDDIR
        STC SDNB,#<SDNAME+12
        CALL SDFND
        JNZ SETPU8
        STC D,#<SDNAME          ; its name,
        LDA DOFF
        STA E
SETPU1: LML D,#>SDNAME
        LDA M+
        LML E,#>SDBUF
        STA M+
        INC E
        INC D
        XOR #<SDNAME+13
        JNZ SETPU1
        LML E,#>SDBUF           ;   and its length
        STI #0
        STI #0
        STI #0
        LDA #7
        CALL SDDIO
SETPU2: LDA #0
SETPU8: RET ENTRY
; ---- the settings: a letter, CR and LF
SETPUT: CALL SETNAM
        CALL ENTRY
        JNZ SETPU9
        STC D,#0
        LDA OURS
        JZ  SETPU3
        XOR #1
        JZ  SETPU4
        LDA #'U'
        JMP SETPU5
SETPU3: LDA #'P'
        JMP SETPU5
SETPU4: LDA #'C'
SETPU5: LML D,#>SDBUF
        STA M+
        STI #13
        STI #10
        STI #0
        LDA SLOT
        STA C3
        STC C4,#0
        STC X,#<SDBUF,#>SDBUF
        LDA #7
        CALL SDIO
        LDA CSLOT               ; (a capture may be under way, and that cell is its)
        STA T
        LDA SLOT
        STA CSLOT
        STC LEN0,#3,#0          ; (and LEN1)
        STI #0
        CALL ENTLEN
        LDA T
        STA CSLOT
SETPU9: JMP BACK
; ---- what sd.asm asks for
        MACRO SDGET
        LDA X+
        LMPA
        JMP \1
        ENDM
        MACRO SDPUT
        PUT X
        ENDM
        MACRO SDSTEP
        INC X
        JNZ SDSTE1
        INC X+1
SDSTE1:
        ENDM
        MACRO SDPTR
        ENDM
        MACRO SDDPTR
        STC X,#<SDBUF,#>SDBUF
        ENDM
        MACRO SDFOLDER
        LDA FOLDER              ; (TXT, but for a file that is received or sent)
        STA C2
        ENDM
; ---- No card, or it does not answer. At the start that is nothing to talk about. The phone book is empty then, and one can still call an address
SDNC:
SDOLD:
SDFAIL:
SDNOT:  LDA SDWHY
        JZ  START4
        XOR #1
        JZ  SDNOT2
        SAYS M_NOSD             ; (GIVEUP says it too, and in that case it is the same page)
        LDA SDWHY
        XOR #4
        JNZ SDNOT1
        LDA #<M_NOSD
        JMP GIVEUP
SDNOT1: XOR #4^3
        JNZ SAYANY
        STC CAP,#0              ; the capture is over, and in the middle of a row that went by: so all of the screen is drawn anew
        CALL ANEW
        JMP SAYANY
SDNOT2: LDA MODEM
        XOR #2
        JNZ BOOK1
        SAYS M_NOSD
        JMP BOOK1

; ============================================================
;  Questions
; ============================================================
; ---- The bottom line asks what MSGL says. What is typed is in INP, with a 0 behind it, and A = how long it is. 0: nothing, or Esc
        LOOSE
PROMPT: STC QUEST,#1
        STC LEN,#0
PROMP1: LML LEN,#>INP
        STI #0
        STC DRAWN,#0
PROMP2: CALL NEXTK
        XOR #13
        JZ  PROMP9
        XOR #13^27
        JZ  PROMP8
        XOR #27^8
        JZ  PROMP6
        XOR #8^127
        JZ  PROMP6
        LDA KSP
        JNZ PROMP2
        LDA CH
        SUB #' '
        JC  PROMP2
        LDA LEN
        XOR #56
        JZ  PROMP2
        LDA CH
        LML LEN,#>INP
        STA M+
        INC LEN
        JMP PROMP1
PROMP6: LDA LEN
        JZ  PROMP2
        DEC LEN
        JMP PROMP1
PROMP8: STC LEN,#0
PROMP9: STC QUEST,#0
        SAYS M_HELP
        LDA LEN
        RET PROMPT
; ---- a letter in A, as a capital
        LOOSE
UPPER:  STA T
        SUB #'a'
        JC  UPPER1
        SUB #26
        JNC UPPER1
        LDA T
        SUB #32
        RET UPPER
UPPER1: LDA T
        RET UPPER

; ============================================================
;  The networks: the modem looks for them, and they are a list like the phone book
; ============================================================
DOWIFI: STC VIEW,#1
        LDA CONN
        JNZ INCALL
        LDA MODEM
        XOR #2
        JNZ NOMOD
        SAYS M_SCAN
        CALL DRAW
        STC MDLIM,#TENTHS-150
        LDA #<T_ATW
        CALL MDCMD
        JZ  DIALNO
        STC X,#<LIST,#>LIST
WIFI1:  LML #0,#>MDLINE         ; each line is a name, and how strong it is: HOME (-52)*. The * says that it has a password. OK alone is the end
        LDA M+
        XOR #'O'
        JNZ WIFI2
        LDA M+
        XOR #'K'
        OR  M+
        JZ  WIFI5
WIFI2:  STC D,#0
WIFI3:  LML D,#>MDLINE
        LDA M+
        STA SDT
        JZ  WIFI4
        PUT X
        INC X
        JNZ WIFI3A
        INC X+1
WIFI3A: INC D
        JMP WIFI3
WIFI4:  STC SDT,#10
        PUT X
        INC X
        JNZ WIFI4A
        INC X+1
WIFI4A: LDA X+1                 ; (no more than there is room for)
        XOR #>LISTN-256
        JZ  WIFI5
        CALL MDCMD/MDNEXT
        JNZ WIFI1
WIFI5:  STC SDT,#0
        PUT X
        STC LKIND,#1
        STC LK,#0,#0
        CALL INDEX
        SAYS M_JOIN
        JMP BOOK1
; ---- Enter: join this one. The name ends at the last blank
JOIN:   LDA KD                  ; (ITEM has left there how long the line is)
        SUB #1
        LML A,#>LINEB
        LDA M+
        STC LEN,#0
        LML #0,#>INP
        STI #0
        XOR #'*'
        JNZ JOIN1
        SAYS Q_PASS
        CALL PROMPT
        JZ  BACK
JOIN1:  SAYS M_JOING
        CALL DRAW
        LDA LK                  ; (drawing the list has used LINEB)
        CALL ITEM
        LDA IE
        LML A,#>LINEB
        STI #0
        STC MDLIM,#0
        STC MDP,#<T_ATWQ,#>T_ATWQ
        CALL MDSAY
        STC MDP,#<LINEB,#>LINEB
        CALL MDSAY
        LDA #','
        CALL MDTX
        STC MDP,#<INP,#>INP
        CALL MDSAY
        LDA #'"'
        CALL MDTX
        CALL MDCMD/MDASK
        JZ  DIALNO
        XOR #'O'
        JNZ SAIDNO
        LDA #<MDKEEP            ; the modem keeps it
        CALL MDCMD
        SAYS M_JOINE
        JMP BOOK

; ============================================================
;  Drawing
; ============================================================
; ---- Our terminal shows the other side's screen now. Note which page each row is, for from here on rows are drawn by what is different
        LOOSE
HOLD:   STC ROW,#0
HOLD1:  LDA ROW
        CALL ROWPG
        LML ROW,#>SHOW
        STA M+
        INC ROW
        XOR #24
        JNZ HOLD1
        STC DRAWN,#0
        RET HOLD
; ---- Our terminal is empty, and it may be another one than before. Tell it how we want it:
;         ESC [ ? 7 l         a letter in the last column does not send the cursor to the next row. Terminals do not agree on when it goes, so it is better that it never does
;         ESC [ 1 ; 24 r      only 24 rows scroll, if it has more. A Picoterm does not know this, and has 30
;         ESC [ 24 H and LF   so now a Picoterm is in row 25, and all others are still in row 24,
;         ESC [ 6 n           and this asks where it is. The answer comes as if it were typed: see KEY
        LOOSE
ANEW:   LDA OURS
        XOR #1
        JNZ ANEW1
        LDA #27
        CALL TTY
        LDA #'F'                ; (the letters of CP437, on the page and on a Picoterm)
        CALL TTY
ANEW1:  STC NCLR,#$99,#0        ; (and NSTY)
        STC TSTY,#$FF           ; (nobody knows: so all of it goes off)
        CALL LOOKS
        STC PL,#<T_BEGIN,#>T_BEGIN
ANEW2:  LDA PL+
        LMPA
        JZ  ANEW3
        CALL TTY
        INC PL
        JMP ANEW2
ANEW3:  CALL CURSOR
        CALL CLS
        STC ROW,#0
ANEW4:  LML ROW,#>SHOW
        STI #EMPTY
        INC ROW
        XOR #24
        JNZ ANEW4
        STC DRAWN,#0
        RET ANEW
; ---- every row as it should be
        LOOSE
DRAW:   STC ROW,#0
DRAW1:  CALL LAYROW
        CALL ROWOUT
        INC ROW
        XOR #24
        JNZ DRAW1
        LDA VIEW
        OR  BARS
        JZ  DRAW2               ; (during a call the cursor is the other side's)
        CALL CURSAT
DRAW2:  STC DRAWN,#1
        RET DRAW
; ---- the cursor goes to CROW and CCOL
        LOOSE
CURSAT: LDA CROW
        STA GR
        LDA CCOL
        STA GC
        CALL GOTO
        RET CURSAT
; ---- Row ROW of the terminal is to show the page A
        LOOSE
ROWOUT: STA PG
        STA XN+1
        LML ROW,#>SHOW
        LDA M+
        STA OLDP
        XOR PG
        JZ  ROWOU9
        LDA ROW
        STA GR
        STC XN,#0
        CALL DIFF
        LDA PG
        XOR #ROWBUF
        JNZ ROWOU1
        LDA ROW                 ; what is in ROWBUF will be another row soon: keep it
        ADD #OVER
        STA PG
        STA XN+1
        STC X,#0,#ROWBUF
        CALL COPY
ROWOU1: LDA PG
        LML ROW,#>SHOW
        STA M+
ROWOU9: RET ROWOUT
; ---- the page at X becomes the page at XN
        LOOSE
COPY:   STC XN,#0
COPY1:  GET X
        STA SDT
        PUT XN
        INC X
        INC XN
        XOR #240
        JNZ COPY1
        RET COPY
; ---- For the menus: ROWBUF = row ROW as the terminal shows it, but where the menu will be it has no color and no style
        LOOSE
SHOWN:  LML ROW,#>SHOW
        LDA M+
        STA X+1
        STC X,#0
        LDM XN+1
        STI #ROWBUF
        CALL COPY
        STC PG,#ROWBUF
        LDA MC
        STA D
        ADD #BOX
        STA E
        CALL RUBPG/RUBBOX
        RET SHOWN
; ---- ROWBUF is all blank
        LOOSE
BLANK:  STC PG,#ROWBUF
        CALL RUBPG/RUBOUR
        RET BLANK
; ---- ROWBUF is dark from MC up to column A
        LOOSE
DARK:   ADD #160
        STA SDT
        LDA MC
        ADD #160
DARK1:  LML A,#ROWBUF
        STI #8
        ADD #1
        XOR SDT
        JZ  DARK9
        XOR SDT
        JMP DARK1
DARK9:  RET DARK

; ---- A = the page of row ROW as it should be. If it is one of ours it is laid out in ROWBUF
        LOOSE
LAYROW: LDA ROW
        XOR #23
        JZ  LAYRO1
        XOR #23^22
        JNZ LAYRO2
        LDA BARS
        XOR #2
        JZ  LAYSTA
        JMP LAYRO2
LAYRO1: LDA BARS
        JNZ LAYBOT
LAYRO2: LDA VIEW
        XOR #1
        JZ  LAYLIS
        XOR #1
        JZ  LAYRO3
        LDA ROW                 ; looking back: so many rows further up
        SUB LBK
        JMP LAYRO4
LAYRO3: LDA ROW
LAYRO4: CALL ROWPG
        RET LAYROW
; ---- the bottom line: what there is to say, or to ask
LAYBOT: CALL BLANK
        STC COL,#1
        LDA MSGL
        STA PL
        LDA MSGH
        STA PH
        CALL WORDS
        LDA TAIL
        JZ  LAYBO1
        XOR #1
        JZ  LAYBO2
        XOR #1^3
        JZ  LAYBO3
        STC PL,#<SDNAME,#>SDNAME        ; a transfer: which file, and how much of it
        CALL WORDS
        INC COL
        LDA SEC
        SHR A
        AND #$7F
        CALL NUMBER
        STC PL,#<T_K,#>T_K
        JMP LAYBO4
LAYBO3: STC PL,#<T_ANY,#>T_ANY
        JMP LAYBO4
LAYBO2: STC PL,#<MDLINE,#>MDLINE
LAYBO4: CALL WORDS
LAYBO1: LDA QUEST
        JZ  LAYDRK
        STC PL,#<INP,#>INP
        CALL WORDS
        LDA ROW
        STA CROW
        LDA COL
        STA CCOL
LAYDRK: STC MC,#0
        LDA #80
        CALL DARK
        LDA #ROWBUF
        RET LAYROW
; ---- the status line: who, how long, which letters, and how many rows have gone by
LAYSTA: CALL BLANK
        STC COL,#1
        LDA CONN
        JNZ LAYST1
        STC PL,#<T_NOCON,#>T_NOCON
        CALL WORDS
        JMP LAYST3
LAYST1: XOR #1
        JZ  LAYST2
        STC PL,#<T_HAND,#>T_HAND
        CALL WORDS
        JMP LAYST3
LAYST2: STC PL,#<WHO,#>WHO
        CALL WORDS
        STC COL,#34             ; hours and minutes
        LDA HOURS
        CALL NUMBER
        LML COL,#ROWBUF
        STI #':'
        INC COL
        LDA MINS
        CALL DIGITS
        CALL NUMBER/NUMBE2
        STC COL,#42
        LDA CSET
        JZ  LAYS2A
        STC PL,#<T_UTF8,#>T_UTF8
        JMP LAYS2B
LAYS2A: STC PL,#<T_CP437,#>T_CP437
LAYS2B: CALL WORDS
        LDA CAP
        JZ  LAYST3
        STC COL,#50
        STC PL,#<T_CAP,#>T_CAP
        CALL WORDS
LAYST3: STC COL,#60
        LDA BACKN
        CALL NUMBER
        STC PL,#<T_BACK,#>T_BACK
        CALL WORDS
        JMP LAYDRK
; ---- a row of the list
LAYLIS: CALL BLANK
        STC COL,#1
        LDA ROW
        JNZ LAYLI1
        LDA LKIND
        JNZ LAYLI0
        STC PL,#<T_TITLE,#>T_TITLE
        JMP LAYLIA
LAYLI0: STC PL,#<T_NETS,#>T_NETS
LAYLIA: CALL WORDS
        STC CROW,#0,#0          ; (and CCOL: where the cursor is if nothing is chosen)
        JMP LAYLI9
LAYLI1: ADD LTOP
        SUB #1
        STA I
        SUB NI
        JNC LAYLI9
        LDA I
        CALL ITEM
        STC D,#0
        LML #0,#>LINEB
        LDA M+
        XOR #'#'
        JNZ LAYLI2
        INC D                   ; a heading, without its #
        CALL LINEOUT
        JMP LAYLI9
LAYLI2: STC COL,#3
        LDA LKIND
        JNZ LAYLI4              ; (a network: all of its line)
        LDA IB
        STA D
        STC CNT,#TENTHS-40      ; the name, and the address in a column of its own
LAYLI3: LDA D
        XOR IE
        JZ  LAYL3A
        LML D,#>LINEB
        LDA M+
        LML COL,#ROWBUF
        STA M+
        INC D
        INC COL
        INC CNT
        JNZ LAYLI3
LAYL3A: STC COL,#45
        LDA IA
        STA D
LAYLI4: CALL LINEOUT
        LDA I
        XOR LK
        JNZ LAYLI9
        LDA ROW                 ; the chosen one is dark, and there is the cursor
        STA CROW
        STC CCOL,#0
        JMP LAYDRK
LAYLI9: LDA #ROWBUF
        RET LAYROW
; ---- what is in LINEB from D on goes into ROWBUF from COL on
        LOOSE
LINEOUT: LML D,#>LINEB
        LDA M+
        JZ  LINEO9
        LML COL,#ROWBUF
        STA M+
        INC D
        INC COL
        XOR #80
        JNZ LINEOUT
LINEO9: RET LINEOUT
; ---- and the text at P
        LOOSE
WORDS:  GET PL
        JZ  WORDS9
        LML COL,#ROWBUF
        STA M+
        INC PL
        INC COL
        XOR #80
        JNZ WORDS
WORDS9: RET WORDS
; ---- and the number A. NUMBE2: always two digits, T2 and T3
        LOOSE
NUMBER: STC KD,#0
NUMBE1: STA T3
        SUB #100
        JC  NUMBE3
        INC KD
        LDA T3
        SUB #100
        JMP NUMBE1
NUMBE3: LDA KD
        JZ  NUMBE4
        CALL DIGIT
        LDA T3
        CALL DIGITS
NUMBE2: LDA T2
        CALL DIGIT
NUMBE5: LDA T3
        CALL DIGIT
        RET NUMBER
NUMBE4: LDA T3
        CALL DIGITS
        LDA T2
        JZ  NUMBE5
        JMP NUMBE2
        LOOSE
DIGIT:  ADD #'0'
        LML COL,#ROWBUF
        STA M+
        INC COL
        RET DIGIT

; ============================================================
;  The keys. CH = the next one, and A too. The arrows and those beside them come as ESC [ A or ESC [ 5 ~. They are $C1 to $C8 here, which is the letter with
;  bit 7 on, or $B3 for Delete, $B5 for PgUp and $B6 for PgDn, which is the digit with bit 7 on, and KSP is 1. CH = 0: a key that is not known here. KBUF has its bytes
; ============================================================
        LOOSE
NEXTK:  LDA DRAWN               ; first the screen
        JNZ IDLE
        CALL DRAW
IDLE:   LDA LSR
        AND #1
        OR  HELD
        JNZ KEY
        LDA CONN                ; (the time goes on. These lines are as long as a round of LIVE1 is)
        LDA CONN
        LDA CONN
        LDA CONN
        LDA CONN
        LDA CONN
        LDA CONN
        TICK IDLE
        JMP IDLE
KEY:    STC KLEN,#0,#0          ; (and KSP)
        CALL TAKE
        XOR #27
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
        STC KLEN,#1
        STC CH,#27
        JMP KEY9
KEY2:   STC KV,#0
KEY3:   CALL SOON
        JZ  KEYNO
        CALL TAKE
        SUB #64
        JNC KEY5
        LDA CH                  ; digits: the number so far, times 10, and this one. (Only the last number is kept, but for ESC [ row ; column R)
        SUB #'0'
        SUB #10
        JNC KEY4
        LDA KV
        ADD A
        ADD A
        ADD KV
        ADD A
        ADD CH
        SUB #'0'
        STA KV
        JMP KEY3
KEY4:   LDA KV                  ; (behind a ; the number begins anew. The one before it is kept)
        STA KROW
        STC KV,#0
        JMP KEY3
KEY5:   LDA CH
        XOR #'~'
        JZ  KEY6
        XOR #'~'^'R'
        JZ  KEYROW
        LDA CH
        SUB #'I'                ; the keys are A to H
        JNC KEYNO
        LDA CH
        JMP KEY7
KEY6:   LDA KV                  ; Home and End have more than one code each, for terminals do not agree
        XOR #1
        JZ  KEYHOM
        XOR #1^7
        JZ  KEYHOM
        XOR #7^4
        JZ  KEYEND
        XOR #4^8
        JZ  KEYEND
        XOR #8^3
        JZ  KEYDIG
        XOR #3^5
        JZ  KEYDIG
        XOR #5^6
        JZ  KEYDIG
KEYNO:  STC CH,#0
        JMP KEY9
KEYDIG: LDA KV
        ADD #'0'
        JMP KEY7
KEYHOM: LDA #'H'
        JMP KEY7
KEYEND: LDA #'F'
KEY7:   OR  #$80
        STA CH
        STC KSP,#1
KEY9:   LDA CH
        RET NEXTK
; ---- ESC [ 24 ; 1 R is no key. It is our terminal's answer to ANEW: in which row is the cursor after a LF in row 24?
KEYROW: LDA KROW
        XOR #24
        JZ  KEYRO1
        XOR #24^25
        JNZ KEYNO               ; (a PC has a key that looks like this, but not with a 24)
        LDA #1
KEYRO1: STA ROWS30
        STC KLEN,#0
        JMP KEYNO
; ---- the byte that waits. (There is one.) It goes into KBUF too
        LOOSE
TAKE:   LDA HELD
        JZ  TAKE1
        STA CH
        STC HELD,#0
        JMP TAKE2
TAKE1:  LDA RBR
        STA CH
TAKE2:  LDA KLEN
        ADD #<KBUF
        STA T
        LDA CH
        LML T,#>KBUF
        STA M+
        LDA KLEN
        XOR #32
        JZ  TAKE3
        INC KLEN
TAKE3:  LDA CH
        RET TAKE
; ---- does another byte come within 50 thousandths of a second? A = 0: no. An arrow's bytes follow each other much faster, and a finger much slower
        LOOSE
SOON:   STC T,#0,#TENTHS-72     ; (and T+1. 72 times 256 times round, and once is 20 steps)
SOON1:  LDA LSR
        AND #1
        JNZ SOON9
        INC T
        JNZ SOON1
        INC T+1
        JNZ SOON1
SOON9:  RET SOON
