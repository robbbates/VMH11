; ============================================================
;  The list of the card's programs, and what comes before and after one: power on, loading it from the card or from the PC, its end, and what went wrong.
;
;  While the list is there no program is, so its memory is free for the list, and for what the ROM has to say: PRINT puts a text there and sends it.
; ============================================================
CMDLINE = STACK0        ; what was typed, for the program: 64 bytes above its stack
HDR     = $00F0         ; The file begins with 16 bytes that say what it is, and then comes the code. It is read to here, so the code is at $0100
TXT     = $0200         ; what PRINT sends
MSGT    = $0300         ; what the line under the list says
LIST    = $1000         ; 16 bytes for each program: its name and a 0, and as the last its number in the folder. A .RV stands there without its ending, and a .C with it
ROWS    = 18            ; so many are in a column,
WIDE    = 15            ;   and a column is so wide. There are five
ONPAGE  = 90
XSBUF   = $F200         ; XMODEM's: a sector of the file,
BBUF    = $F400         ;   and a block, and its CRC

        MACRO PRINT
        LML #<TXT,#>TXT
        TEXT \1
        CALL SAY
        ENDM
        LOOSE
SAY:    STC SL,#<TXT
        STC SH,#>TXT
SAY1:   GET SL
        JZ  SAY2
        CALL OUT
        INC SL
        JMP SAY1
SAY2:   RET SAY
; ---- A in decimal
        LOOSE
NUM:    STA NU
        STC NZ,#0
        STC NDIV,#100
NUM1:   STC CH,#'0'
NUM2:   LDA NU
        SUB NDIV
        JC  NUM3
        STA NU
        INC CH
        JMP NUM2
NUM3:   LDA CH                  ; (no zeros in front)
        XOR #'0'
        OR  NZ
        JZ  NUM4
        STA NZ
        LDA CH
        CALL OUT
NUM4:   LDA NDIV
        XOR #100
        JNZ NUM5
        STC NDIV,#10
        JMP NUM1
NUM5:   LDA NU
        ADD #'0'
        CALL OUT
        RET NUM
; ---- A in two hex digits
        LOOSE
HEX:    STA NU
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        CALL HEXD
        LDA NU
        AND #15
        CALL HEXD
        RET HEX
        LOOSE
HEXD:   SUB #10
        JC  HEXD1
        ADD #7
HEXD1:  ADD #'0'+10
        CALL OUT
        RET HEXD
; ---- the cursor to ROW and COL
        LOOSE
GOXY:   LDA #27
        CALL OUT
        LDA #'['
        CALL OUT
        LDA ROW
        CALL NUM
        LDA #$3B                ; ;
        CALL OUT
        LDA COL
        CALL NUM
        LDA #'H'
        CALL OUT
        RET GOXY

; ============================================================
;  Power on
; ============================================================
POWER:  STC QIN,#$80,#$80       ; (and QOUT)
        STC OUTN,#0
        STC MODE,#0
        STC BDIRTY,#0
        STC SEL,#0,#0           ; (and TOP)
        STC STFL,#0
        STC MSG,#0,#0           ; (and OLDMSG)
; ---- read the card. MSG says already what the line under the list is to say, or is 0
LISTNEW: STC FOLDER,#F_C
        STC NP,#0
        STC TLEN,#0
        STC WANTC,#0
        LDA MSG
        STA OLDMSG
; ---- twice through the folder: first for the .RV, and then for the .C, which C4 compiles
LISTN0: CALL MOUNT
LISTN1: LDA DOFF                ; does this entry's name end like that?
        STA SDQ
LISTN2: LML SDQ,#>SDBUF
        LDA M+
        JZ  LISTN9
        XOR #'.'
        JZ  LISTN3
        INC SDQ
        JMP LISTN2
LISTN3: LML SDQ,#>SDBUF
        INM
        LDA M+
        CALL UPPER
        STA SDT
        LDA WANTC
        JZ  LISTN6
        LDA SDT                 ; .C, and nothing behind it
        XOR #'C'
        JNZ LISTN9
        LML SDQ,#>SDBUF
        INM
        INM
        LDA M+
        JNZ LISTN9
        JMP LISTN7
LISTN6: LDA SDT
        XOR #'R'
        JNZ LISTN9
        LML SDQ,#>SDBUF
        INM
        INM
        LDA M+
        CALL UPPER
        XOR #'V'
        JNZ LISTN9
        LML SDQ,#>SDBUF
        INM
        INM
        INM
        LDA M+
        JNZ LISTN9
LISTN7: LDA NP
        XOR #$FF                ; (255 files, and there is no more in the folder)
        JZ  LISTN9
        LDA NP
        CALL ENTRY
        LDA DOFF
        STA SDQ
LISTN4: LML SDQ,#>SDBUF
        LDA M+
        JZ  LISTN5              ; (behind .C)
        STA SDT
        XOR #'.'
        OR  WANTC
        JZ  LISTN5
        PUT AL
        INC AL
        INC SDQ
        JMP LISTN4
LISTN5: STC SDT,#0
        PUT AL
        LDA SLOT
        STA SDT
        LDA AL
        OR  #15
        STA AL
        PUT AL
        INC NP
LISTN9: CALL SDNXT
        JNZ LISTN1
        LDA WANTC
        JNZ LISTN8
        STC WANTC,#1
        JMP LISTN0
LISTN8:
        STC BSEC,#$FF           ; (the directory has moved on in SDBUF)
        LDA OLDMSG
        STA MSG
        STC OLDMSG,#0
        JMP DRAW
; ---- The card said no, and MSG says what. If there was something else to say before that, then that
LISTBAD: LDA OLDMSG
        JZ  LISTB1
        STA MSG
        STC OLDMSG,#0
LISTB1: LDA MSG
        XOR #M_NC
        JNZ DRAW
        STC NP,#0               ; (no card, and no programs)
        JMP DRAW
; ---- A (AL and AH) = where in LIST program A is
        LOOSE
ENTRY:  STA CH
        ADD A
        ADD A
        ADD A
        ADD A
        STA AL
        LDA CH
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        ADD #>LIST
        STA AH
        RET ENTRY

; ============================================================
;  The screen
; ============================================================
DRAW:   LDA #27                 ; the terminal as it is when it is switched on: a program may have left it in any way (clean.asm)
        CALL OUT
        PRINT "cVMH11 RISC-V\0"
        LDA SEL                 ; (the card may be another one)
        SUB NP
        JC  DRAW0
        STC SEL,#0,#0
DRAW0:  LDA TOP
        STA K
DRAW1:  LDA K
        XOR NP
        JZ  DRAW3
        LDA K
        SUB TOP
        SUB #ONPAGE
        JNC DRAW3
        LDA K
        CALL SPOT
        LDA #' '
        CALL OUT
        LDA K
        CALL ENTRY
DRAW2:  GET AL
        JZ  DRAW2A
        CALL OUT
        INC AL
        JMP DRAW2
DRAW2A: INC K
        JMP DRAW1
DRAW3:  LDA NP
        JNZ DRAW4
        STC ROW,#3
        STC COL,#3
        CALL GOXY
        PRINT "No programs on the card: no .RV, and no .C\0"
DRAW4:  STC ROW,#22
        STC COL,#3
        CALL GOXY
        CALL SAYMSG
        STC ROW,#23
        STC COL,#1
        CALL GOXY
        PRINT "  A name or the arrows, and Enter. Ctrl-R receive from the PC. Esc help\0"
        LDA #'>'
        CALL MARK
ASK_:   CALL PROMPT             ; the line that is typed
; ---- the next key
LISTK:  CALL KEY
        STA CH
        XOR #13
        JZ  GO
        XOR #13^27
        JZ  ESCAPE
        XOR #27^18
        JZ  RECEIVE
        XOR #18^3
        JZ  LISTNEW             ; Ctrl-C: look at the card again
        XOR #3^8
        JZ  LBACK
        XOR #8^127
        JZ  LBACK
        LDA CH
        SUB #' '
        JC  LISTK
        LDA TLEN
        XOR #50
        JZ  LISTK
        JMP LETTER
; ---- where on the screen program A is: the cursor goes there
        LOOSE
SPOT:   SUB TOP
        STC COL,#2
SPOT1:  STA ROW
        SUB #ROWS
        JC  SPOT2
        STA ROW
        LDA #WIDE
        ADDS COL
        LDA ROW
        JMP SPOT1
SPOT2:  LDA #3
        ADDS ROW
        CALL GOXY
        RET SPOT
; ---- A goes before the program that is chosen
        LOOSE
MARK:   STA MCH
        LDA NP
        JZ  MARK1
        LDA SEL
        CALL SPOT
        LDA MCH
        CALL OUT
MARK1:  RET MARK
; ---- the last row, with what has been typed
        LOOSE
PROMPT: STC ROW,#24
        STC COL,#1
        CALL GOXY
        PRINT "> \0"
        STC K,#0
PROM1:  LDA K
        XOR TLEN
        JZ  PROM2
        LDA K
        ADD #<TYPED
        LML A,#>TYPED
        LDA M+
        CALL OUT
        INC K
        JMP PROM1
PROM2:  LDA #27                 ; (what stood behind it goes)
        CALL OUT
        LDA #'['
        CALL OUT
        LDA #'K'
        CALL OUT
        RET PROMPT

; ---- An Escape alone, or the beginning of an arrow? An arrow's next character comes within a thousandth of a second. We wait for 40
ESCAPE: STC CNTL,#0
        STC CNTH,#$60
ESC1:   CALL TAKE
        LDA QIN
        XOR QOUT
        JNZ ESC2
        INC CNTL
        JNZ ESC1
        INC CNTH
        JNZ ESC1
        JMP HELP
ESC2:   CALL KEY
        XOR #'['
        JZ  ESC3
        XOR #'['^'O'
        JNZ LISTK
ESC3:   CALL KEY
        XOR #'A'
        JZ  UP
        XOR #'A'^'B'
        JZ  DOWN
        XOR #'B'^'C'
        JZ  RIGHT
        XOR #'C'^'D'
        JNZ LISTK
        LDA #ROWS               ; left
        JMP LESS
UP:     LDA #1
LESS:   STA CH
        LDA SEL
        SUB CH
        JC  LISTK
        JMP CHOOSE
RIGHT:  LDA #ROWS
        JMP MORE
DOWN:   LDA #1
MORE:   ADD SEL
        JC  LISTK
        STA CH
        SUB NP
        JNC LISTK
        LDA CH
CHOOSE: STA NEWSEL              ; an arrow: what was typed is forgotten
        STC TLEN,#0
        CALL CHANGE,ASK_
; ---- SEL = NEWSEL, on the screen too
        LOOSE
CHANGE: LDA #' '
        CALL MARK
        LDA NEWSEL
        STA SEL
CHAN1:  LDA SEL                 ; is it on this page?
        SUB TOP
        JC  CHAN2
        SUB #ONPAGE
        JNC CHAN3
        LDA #'>'
        CALL MARK
        RET CHANGE
CHAN2:  LDA TOP
        SUB #ONPAGE
        STA TOP
        JMP DRAW
CHAN3:  LDA #ONPAGE
        ADDS TOP
        JMP DRAW

; ---- A letter. Up to the first space they are a program's name, and the first program that begins so is chosen. A letter that fits none is not taken.
;      What comes behind the space is for the program
LETTER: LDA TLEN
        ADD #<TYPED
        STA SL
        LDA CH
        LML SL,#>TYPED
        STA M+
        CALL SPACE              ; is there one?
        JZ  LETT9
        LDA CH
        XOR #' '
        JZ  LETT9
        STC NEWSEL,#0
LETT1:  LDA NEWSEL
        XOR NP
        JZ  LISTK               ; none
        LDA NEWSEL
        CALL ENTRY
        STC SL,#<TYPED
        LDA TLEN
        ADD #<TYPED+1
        STA K
LETT2:  GET AL
        CALL UPPER
        STA T0
        LML SL,#>TYPED
        LDA M+
        CALL UPPER
        XOR T0
        JNZ LETT3
        INC AL
        INC SL
        XOR K
        JNZ LETT2
        LDA NEWSEL              ; it does
        XOR SEL
        JZ  LETT9
        INC TLEN
        CALL CHANGE,ASK_
LETT9:  INC TLEN
        JMP ASK_
LETT3:  INC NEWSEL
        JMP LETT1
LBACK:  LDA TLEN
        JZ  LISTK
        DEC TLEN
        JMP ASK_
; ---- A = 0: there is a space among what was typed before this letter. K = where the first one is, or TLEN
        LOOSE
SPACE:  STC K,#0
SPACE1: LDA K
        XOR TLEN
        JZ  SPACE2
        LDA K
        ADD #<TYPED
        LML A,#>TYPED
        LDA M+
        XOR #' '
        JZ  SPACE3
        INC K
        JMP SPACE1
SPACE2: LDA #1
SPACE3: RET SPACE
; ---- a small letter in A becomes a capital
        LOOSE
UPPER:  STA UCH
        SUB #'a'
        JC  UPPER1
        SUB #26
        JNC UPPER1
        LDA UCH
        SUB #32
        RET UPPER
UPPER1: LDA UCH
        RET UPPER

; ============================================================
;  A program from the card
; ============================================================
GO:     LDA NP
        JZ  LISTK
        LDA SEL                 ; its number in the folder is its file's place on the card. (The card may be another one by now: then it says that this is no program)
        CALL ENTRY
GOC1:   GET AL                  ; has its name a dot? Then it is a .C
        JZ  GO0
        XOR #'.'
        JZ  GOC2
        INC AL
        JMP GOC1
; ---- C4 is what runs then, and the name goes to it: C4 GAME.C
GOC2:   STA K                   ; (0) where is C4?
GOC3:   LDA K
        XOR NP
        JZ  GOC5
        LDA K
        CALL ENTRY
        GET AL
        CALL UPPER
        XOR #'C'
        JNZ GOC4
        INC AL
        GET AL
        XOR #'4'
        JNZ GOC4
        INC AL
        GET AL
        JZ  GOC6
GOC4:   INC K
        JMP GOC3
GOC5:   STC MSG,#M_NOC4
        JMP DRAW
GOC6:   LDA AL
        OR  #15
        STA AL
        GET AL
        STA KEEPS
        LML #<CMDLINE,#>CMDLINE
        TEXT "C4 "
        STC SL,#<CMDLINE+3
        LDA SEL
        CALL ENTRY
        LDA KEEPS
        STA SLOT
        JMP GO3
GO0:    LDA SEL
        CALL ENTRY
        LDA AL
        OR  #15
        STA AL
        GET AL
        STA SLOT
        STA KEEPS
        STC SL,#<CMDLINE        ; what was typed for it: its name, and what stands from the first space on. (Now, for the program will lie where the list is)
        LDA AL
        AND #$F0
        STA AL
GO3:    GET AL
        JZ  GO4
        LML SL,#>CMDLINE
        STA M+
        INC SL
        INC AL
        JMP GO3
GO4:    CALL SPACE
GO5:    LDA K
        XOR TLEN
        JZ  GO6
        LDA K
        ADD #<TYPED
        LML A,#>TYPED
        LDA M+
        LML SL,#>CMDLINE
        STA M+
        INC SL
        INC K
        JMP GO5
GO6:    LML SL,#>CMDLINE
        STI #0
        CALL SDMNT
        STC NP,#0               ; (the list is gone from here on)
        LDA KEEPS
        STA C3
        STC C4,#0
        STC AL,#<HDR
        STC AH,#>HDR
GO1:    LDA #0
        CALL SDIO
        LDA AL                  ; (two bytes too far: the checksum)
        SUB #2
        STA AL
        LDA AH
        SBB #0
        STA AH
        LDA C4
        JNZ GO2
        CALL SIZES
GO2:    INC C4
        LDA AL                  ; is all of it here?
        SUB IEL
        LDA AH
        SBB IEH
        JC  GO1
        JMP LAUNCH

; ---- What the file's first 16 bytes say. CE = the end of the code, IE the end of all that the file has, and BRK the end of what is zeroed. If that is too much,
;      or if it is no program, this does not come back
        LOOSE
SIZES:  LML #<HDR,#>HDR
        LDA M+
        XOR #'R'
        JNZ NOPROG
        LDA M+
        XOR #'V'
        JNZ NOPROG
        LML #<HDR+4
        LDA M+                  ; (the code begins at $0100: so only the high byte changes)
        STA CEL
        LML #<HDR+5,#>HDR
        LDA M+
        ADD #>CODE0
        JC  BIG
        STA CEH
        LML #<HDR+6,#>HDR
        LDA M+
        ADD CEL
        STA IEL
        LML #<HDR+7,#>HDR
        LDA M+
        ADC CEH
        JC  BIG
        STA IEH
        LML #<HDR+8,#>HDR
        LDA M+
        ADD IEL
        STA BRKL
        LML #<HDR+9,#>HDR
        LDA M+
        ADC IEH
        JC  BIG
        STA BRKH
        SUB #>STACK0            ; (a stack has to have room too: what is below this page)
        JNC BIG
        RET SIZES
NOPROG: STC MSG,#M_NOPRO
        JMP LISTNEW
BIG:    STC MSG,#M_BIG
        JMP LISTNEW

; ---- It is all in memory. Rewrite it, clear what is to be 0, and go
LAUNCH: CALL REWRITE
        LDA CEL                 ; the first page behind the code
        ADD #$FF
        LDA CEH
        ADC #0
        STA CODEP
        LDA IEL
        STA AL
        LDA IEH
        STA AH
        STC SDT,#0
LAUN1:  LDA AL
        XOR BRKL
        JNZ LAUN2
        LDA AH
        XOR BRKH
        JZ  LAUN3
LAUN2:  PUT AL
        INC AL
        JNZ LAUN1
        INC AH
        JMP LAUN1
LAUN3:  STC SDQ,#X              ; all registers are 0,
LAUN4:  LML SDQ
        STI #0
        LML SDQ,#>P1
        STI #0
        LML SDQ,#>P2
        STI #0
        LML SDQ,#>P3
        STI #0
        INC SDQ
        XOR #X+32
        JNZ LAUN4
        LML #X+2,#>P1           ;   but sp, which begins under what was typed, and goes down,
        STI #>STACK0
        STC X+2,#<STACK0
        LML #X+10,#>P1          ;   and a0, which says where that is
        STI #>CMDLINE
        STC X+10,#<CMDLINE
        STC SDQ,#<FILES         ; no file is open
LAUN5:  LML SDQ,#>FILES
        STI #0
        INC SDQ
        XOR #<FILES+8*NFILES
        JNZ LAUN5
        STC LPOS,#0,#0          ; (and LLEN) No line is typed,
        LDA QIN                 ;   and no key
        STA QOUT
        STC MSG,#0
        LDA #27                 ; a clean screen
        CALL OUT
        LDA #'c'
        CALL OUT
        LML #<HDR+2,#>HDR       ; where it starts
        LDA M+
        STA PCL
        LML #<HDR+3,#>HDR
        LDA M+
        STA PCH
        STC MODE,#1
RUN:    LDA PCL+
        LMPD

; ============================================================
;  Its end
; ============================================================
S_EXIT: LDA X+10
        STA KEEPS
        CALL CLOSEALL
        PRINT "\r\nEnded\0"
        LDA KEEPS
        JZ  ANYKEY
        PRINT ", with \0"
        LDA KEEPS
        CALL NUM
        JMP ANYKEY
BREAK:  CALL CLOSEALL
        PRINT "\r\nStopped\0"
ATPC:   PRINT ", PC=\0"
        LDA PCH
        CALL HEX
        LDA PCL
        AND #$FC
        CALL HEX
ANYKEY: PRINT ". A key goes on\0"
        LDA QIN
        STA QOUT
        CALL KEY
        STC MSG,#0
        JMP LISTNEW
; ---- it went wrong
        LOOSE
BADOP1: CALL CLOSEALL
        PRINT "\r\nNo such instruction\0"
        JMP ATPC
        LOOSE
BADJMP: CALL BADWHERE
        JMP ATPC
        LOOSE
BADRET: STC RA,#X1
        CALL BADWHERE,ANYKEY
        LOOSE
BADWHERE: LDA RA                ; (files want that cell)
        STA KEEPS
        CALL CLOSEALL
        PRINT "\r\nA jump to \0"
        LML KEEPS,#>P3
        LDA M+
        CALL HEX
        LML KEEPS,#>P2
        LDA M+
        CALL HEX
        LML KEEPS,#>P1
        LDA M+
        CALL HEX
        LML KEEPS
        LDA M+
        CALL HEX
        PRINT ", where no code is\0"
        RET BADWHERE

; ---- what MSG says
M_NC    = 1
M_OLD   = 2
M_FAIL  = 3
M_NOT   = 4
M_NOPRO = 5
M_BIG   = 6
M_STOP  = 7
M_LOST  = 8
M_NAME  = 9
M_NOTXT = 10
M_NOC4  = 11
M_FULL  = M_FAIL
        LOOSE
SAYMSG: LDA MSG
        JZ  SAYM9
        LML #<TXT,#>TXT
        XOR #M_NC
        JZ  SAYM1
        XOR #M_NC^M_OLD
        JZ  SAYM2
        XOR #M_OLD^M_FAIL
        JZ  SAYM3
        XOR #M_FAIL^M_NOT
        JZ  SAYM4
        XOR #M_NOT^M_NOPRO
        JZ  SAYM5
        XOR #M_NOPRO^M_BIG
        JZ  SAYM6
        XOR #M_BIG^M_STOP
        JZ  SAYM7
        XOR #M_STOP^M_NOTXT
        JZ  SAYM8
        XOR #M_NOTXT^M_NOC4
        JZ  SAYM10
        TEXT "Gave up\0"
SAYM0:  STC MSG,#0
        CALL SAY
SAYM9:  RET SAYMSG
SAYM10: TEXT "A .C wants C4.RV on the card, which compiles it\0"
        JMP SAYM0
SAYM1:  TEXT "No card\0"
        JMP SAYM0
SAYM2:  TEXT "Card too old\0"
        JMP SAYM0
SAYM3:  TEXT "Card error\0"
        JMP SAYM0
SAYM4:  TEXT "Not formatted, or no folder C\0"
        JMP SAYM0
SAYM5:  TEXT "That is no program for here\0"
        JMP SAYM0
SAYM6:  TEXT "Too big\0"
        JMP SAYM0
SAYM7:  TEXT "Stopped\0"
        JMP SAYM0
SAYM8:  TEXT "No RISCV.TXT in the folder TXT\0"
        JMP SAYM0

; ============================================================
;  A program straight from the PC, by XMODEM or YMODEM: banks/shared/xmodem.asm. What goes to a file there goes to memory here: see SECTOR
; ============================================================
RECEIVE: LDA #27
        CALL OUT
        PRINT "cStart sending it on the PC, by XMODEM. Ctrl-C stops\r\n\0"
        LDA QIN
        STA QOUT
        STC PHASE,#0
        STC BATCH,#0
        STC TLEN,#0
        JMP RFILE1              ; (its first lines look for a place on the card)
        MACRO XMDIGIT           ; how long the file is: that is in the program too
        ENDM
        MACRO XMKEEP            ; It is all here. What is left in SBUF goes to its place
        LDA #7
        CALL SECTOR
        ENDM
SBUF    = XSBUF
        INCLUDE ../../shared/xmodem.asm
DONE:   STC WAIT2,#TENTHS-10    ; a second for the PC's program to end, or it would take what ours says
DONE1:  CALL QUIET
        INC WAIT2
        JNZ DONE1
        CALL SIZES
        LDA IEH                 ; (XMODEM's own memory was behind this)
        SUB #>SBUF
        JNC BIG
        LML #<CMDLINE,#>CMDLINE
        STI #0
        JMP LAUNCH
        INCLUDE ../../shared/xmodem-block.asm
FOLDOF: RET FOLDOF              ; (for a second file: nobody sends two)
; ---- sector SEC of the file goes to where it belongs
        LOOSE
SECTOR: LDA SEC
        ADD A
        JC  TOOBIG
        STA AH
        SUB #>SBUF
        JNC TOOBIG
        STC AL,#<HDR
        STC SL,#<SBUF
        STC SH,#>SBUF
        STC ML,#<512,#>512
        LDA CNTL                ; (COPY counts in the same two cells as xmodem.asm)
        STA NL
        LDA CNTH
        STA NH
        CALL COPY
        LDA NL
        STA CNTL
        LDA NH
        STA CNTH
        RET SECTOR
TX:     STA CH
        CALL OUT
        RET TX
; ---- wait for a byte, as long as LIMIT says
RX:     LDA LIMIT
        STA WAIT2
RX1:    LDA LSR
        AND #1
        JNZ RX2
        INC WAIT0               ; 65,536 times round is a tenth of a second
        JNZ RX1
        INC WAIT1
        JNZ RX1
        INC WAIT2
        JNZ RX1
        JMP AGAIN
RX2:    LDA RBR
        RET RX
; ---- the same, and it goes where B points, and B moves on
RXPUT:  CALL RX
        STA SDT
        PUT BL
        INC BL
        JNZ RXPUT1
        INC BH
RXPUT1: RET RXPUT
; ---- drop what comes, until nothing has for a tenth of a second
QUIET:  STC WAIT0,#0,#0
QUIET1: LDA LSR
        AND #1
        JNZ QUIET2
        INC WAIT0
        JNZ QUIET1
        INC WAIT1
        JNZ QUIET1
        RET QUIET
QUIET2: LDA RBR
        JMP QUIET
; ---- It is given up. CAN tells the PC, and then it gets a second to end
GIVEUP: STA MSG
        CALL QUIET
        LDA #CAN
        CALL TX
        LDA #CAN
        CALL TX
        LDA #CAN
        CALL TX
        STC WAIT2,#TENTHS-10
GIVE1:  CALL QUIET
        INC WAIT2
        JNZ GIVE1
        JMP LISTNEW             ; (some of the file is where the list was)

; ============================================================
;  The page that Esc shows: RISCV.TXT in the folder TXT. banks/shared/start.asm shows it, and docs/start-pages.md says what such a text looks like. Here Esc is
;  not only for the first key: the list shows it at any time. What is before the page in the text, a line for other ROMs' first screens, is left out
; ============================================================
        MACRO STSEND            ; A goes to the screen. (start.asm sends one more behind it by itself: so each of these waits until the UART is empty)
        STC OUTN,#0
        CALL OUT
        ENDM
        MACRO STKEY
        CALL KEY
        ENDM
        MACRO STTYPE            ; A is typed for him, into the list
        CALL TYPE
        ENDM
        MACRO STREAD
        SDDPTR
        LDA #0
        CALL SDIO
        ENDM
HELP:   STC FOLDER,#F_TXT
        LML #<SDNAME,#>SDNAME
        TEXT "RISCV.TXT\0"
        CALL MOUNT
        STC SDNB,#<SDNAME
        CALL SDFND
        JNZ NOHELP
        LDA SLOT
        STA C3
        STC C4,#$FF             ; the sector before its first one,
        STC STP,#<SDBUF+511,#>SDBUF+511 ; and the last byte of that: so the first STGET reads a sector
HELP1:  CALL STGET
        XOR #'~'
        JNZ HELP1
        LDA #27
        STSEND
        LDA #'c'
        STSEND
        JMP STNEXT
NOHELP: STC MSG,#M_NOTXT
        JMP LISTNEW
STAGAIN: JMP LISTNEW
STOVER: JMP LISTNEW
        LOOSE
        INCLUDE ../../shared/start.asm
