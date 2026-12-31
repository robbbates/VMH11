; ============================================================
;  What Reversi and chess have in common: the keys, the line that you type, the board on the
;  screen, and the loop that thinks while nobody types. Both ROMs take this file in.
;
;  THE LOOP. Nothing here waits for a key. LOOP looks if one has come, and if none has, it lets the
;  game think: CALL THINK. THINK comes back when a key is there, or when it has found what it was
;  looking for. It leaves everything as it stands, and the next CALL THINK goes on from there. That
;  works because a search here keeps nothing in the middle of a routine: each ply has its own bytes in
;  RAM, and the search is a loop that goes down and up through them.
;
;  So a key does not break a search off. It is put on the screen, and the search goes on. Only a move
;  or a command ends it, and then nothing has to be put back: both games keep the game itself as the
;  list of its moves, and the search has a board of its own, which is set up anew from that list.
;
;  What the ROM that takes this in must give:
;    G_LINE   the line in FLD was ended with Enter: FLDN letters
;    G_CMD    a command, a capital letter or a digit, in CH, typed at the start of a line
;    G_ASKED  Y was the answer to the question that ASK (a cell) stands for
;    THINK    a routine: A = 0, a key is there. A = 1, it is done
;    G_DONE   what then
;    KINDS    a page of RAM: its first bytes are the letter for each kind of piece, 16 at most
;    SHADE    a cell: what fills a dark square, ':' or ' '
;    RANK1, RSTEP, FILE1, FSTEP   cells: the digit beside the top row and what is added for the next,
;             and the letter under the first column and what is added for the next
;    G_MORE   a command that is not among those here
;    TURNUP   a routine to jump to: a move was made, or taken back, or the sides were changed
;    FRESH, NEWGAM   the search starts from nothing, and so does the game
;    YOU, STM, HN, AUTO, OVER, LEVEL, LIMM, LIMH, U, T, PT2    cells: see "The commands", and SIDES, what turns one side into the other
;    M_TITLE, M_ONE, M_TWO, M_K1, M_K6   texts: the game's name, its two sides, and two lines of the list of keys
;    pages    RING, SECS, TIMES, FLD (one page that also holds WANT and SHOWN), GTXT for the texts
;  Its own cells are $90 to $AF.
; ============================================================
RIN     = $90           ; RING: where the next key goes in,
ROUT    = $91           ;   and where the next comes out
TXC     = $92           ; the byte that TX sends
TR      = $93           ; a row and a column of the screen, from 1
TC      = $94
SPL     = $95           ; the text that PUTS sends
SPH     = $96
NV      = $97           ; NUM: the number,
NP      = $98           ;   100 or 10,
ND      = $99           ;   a digit,
NS      = $9A           ;   and not 0 once a digit has gone
CH      = $9B           ; a key
ESCF    = $9C           ; an arrow is coming in: 1 after Escape, 2 after ESC [
FLDN    = $9D           ; how many letters the line has
ASK     = $9E           ; the command that waits for a Y, or 0
BUSY    = $9F           ; 1: there is something to think about
MINE    = $A0           ; 1: it is the machine's own move. 0: it thinks on your time
PLC     = $A1           ; SHOW: a place on the board, 0 to 63, from the top left
WAS     = $A2           ;   and what has to be there
SHC     = $A3           ;   and what fills the square
FRR     = $A4           ; FRAME: a row,
FRC     = $A5           ;   a column,
FRCH    = $A6           ;   and a letter or a digit
SHADE   = $A7
RANK1   = $A8
RSTEP   = $A9
FILE1   = $AA
FSTEP   = $AB
HURRY   = $AC           ; Escape: play now
DICE    = $AD           ; counts while nobody types, so nobody knows what it holds when a key comes

; ---- the UART
RBR     = $F8
DLM     = $F9
FCR     = $FA
LCR     = $FB
MCR     = $FC
LSR     = $FD

; ---- the page with the line and the two pictures of the board, 64 bytes each.
;      A byte of a picture: the low four bits say what stands there (KINDS), MARK puts it in brackets,
;      and LIGHT shows it dark on light
WANT    = $00           ; what the board should look like,
SHOWN   = $40           ; what the terminal shows,
FLD     = $80           ; and the line that is being typed
MARK    = $10
LIGHT   = $80

; ---- where things are on the screen
SAYROW  = 20            ; what the machine says
DEEPROW = 21            ; how deep it has come
LINEROW = 23            ; your line,
LINECOL = 12            ;   which starts here
SIDE    = 58            ; the column of what stands beside the board
MOSTCH  = 8             ; a line has no more letters than this

        MACRO SAY               ; send a text
        LDM SPL
        STI #<\1
        STI #>\1
        CALL PUTS
        ENDM
        MACRO TELL              ; the same on the machine's own row, alone there. Then back to where you type
        LDM SPL
        STI #<\1
        STI #>\1
        CALL TELLIT
        ENDM
        MACRO SEND1             ; send one character
        LDA #\1
        CALL TX
        ENDM
        MACRO ROW               ; go to the start of a row of the screen
        LDA #\1
        CALL ATROW
        ENDM
        MACRO BESIDE            ; go to a row beside the board
        STC TR,#\1
        STC TC,#SIDE
        CALL GOTO
        ENDM

; ============================================================
;  Keys, and the serial line
; ============================================================
; ---- 115,200 baud, 8 bits, no parity, the FIFOs on, and RTS and CTS by itself
        LOOSE
UARTON: LDA #$83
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
        LDM RIN
        STI #0
        STI #0                  ; (ROUT)
        LDM ESCF
        STI #0
        STI #0                  ; (FLDN)
        STI #0                  ; (ASK)
        RET UARTON
; ---- Put what has come from the terminal into RING. The UART holds 16 keys and RING 255 more, and
;      whatever can take long comes by here, so nothing that is typed is lost
        LOOSE
POLL:   LDA LSR
        AND #1
        JZ  POLL9
        LDA RIN
        ADD #1
        XOR ROUT
        JZ  POLL9               ; RING is full: the keys stay in the UART
        LDA RBR
        LML RIN,#RING
        STA M+
        INC RIN
        JMP POLL
        LOOSE
POLL9:  RET POLL
; ---- The next key into A and CH, or A = 0. An arrow is three bytes, ESC [ and a letter, and none of them is a
;      key here. Escape alone means "play now", and so does the first byte of an arrow: it cannot be told yet
        LOOSE
KEYIN:  CALL POLL
        LDA RIN
        XOR ROUT
        JZ  KEYIN9
        LML ROUT,#RING
        LDA M+
        STA CH
        INC ROUT
        LDA ESCF
        JNZ KEYIN3
        LDA CH
        XOR #27
        JNZ KEYIN2
        LDM ESCF
        STI #1
        LDM HURRY
        STI #1
        JMP KEYIN               ; (whatever is no key: on with the next byte. Else what is in RING already would wait there)
        LOOSE
KEYIN9: RET KEYIN
        LOOSE
KEYIN2: LDA CH
        RET KEYIN
        LOOSE
KEYIN3: XOR #1
        JNZ KEYIN4
        LDA CH                  ; after Escape: is this the [ ?
        XOR #'['
        JNZ KEYIN5
        LDM ESCF
        STI #2
        JMP KEYIN
        LOOSE
KEYIN4: LDA CH                  ; after ESC [ : digits, and then a letter or ~ that ends it
        SUB #$40
        JC  KEYIN6
        LDM ESCF
        STI #0
KEYIN6: JMP KEYIN
        LOOSE
KEYIN5: LDM ESCF                ; it was Escape alone, and this is a key of its own
        STI #0
        LDA CH
        RET KEYIN
; ---- send A
        LOOSE
TX:     STA TXC
TX1:    CALL POLL
        LDA LSR
        AND #$20
        JZ  TX1
        LDA TXC
        STA RBR
        RET TX
; ---- send the text at SPL, up to its 0
        LOOSE
PUTS:   LDM SPL
        LDA M+
        LMPA
        JZ  PUTS9
        CALL TX
        INC SPL
        JNZ PUTS
        INC SPH
        JMP PUTS
        LOOSE
PUTS9:  RET PUTS
; ---- send A as a number, 0 to 255
        LOOSE
NUM:    STA NV
        STC NS,#0
        STC NP,#100
        CALL DIG
        STC NP,#10
        CALL DIG
        LDA NV
        ADD #'0'
        CALL TX
        RET NUM
        LOOSE
DIG:    STC ND,#'0'-1           ; how many times does NP go into it?
DIG1:   INC ND
        LDA NV
        SUB NP
        JC  DIG2
        STA NV
        JMP DIG1
        LOOSE
DIG2:   LDA ND
        XOR #'0'
        OR  NS                  ; a 0 in front is not sent
        JZ  DIG9
        STC NS,#1
        LDA ND
        CALL TX
DIG9:   RET DIG

; ============================================================
;  The screen. Only codes that Picoterm and the simulator's page both know: docs/editor.md
; ============================================================
; ---- the cursor to row TR, column TC: ESC [ row ; column H
        LOOSE
GOTO:   SEND1 27
        SEND1 '['
        LDA TR
        CALL NUM
        SEND1 59
        LDA TC
        CALL NUM
        SEND1 'H'
        RET GOTO
        LOOSE
ATROW:  STA TR
        STC TC,#1
        CALL GOTO
        RET ATROW
; ---- blank from here to the end of the row
        LOOSE
EOL:    SAY T_EOL
        RET EOL
; ---- back to where you type. Whoever writes on the screen ends with this
        LOOSE
HOME:   STC TR,#LINEROW
        LDA FLDN
        ADD #LINECOL
        STA TC
        CALL GOTO
        RET HOME
        LOOSE
TELLIT: ROW SAYROW
        CALL PUTS
        CALL EOL
        CALL HOME
        RET TELLIT
; ---- The empty board, 53 columns wide:     +-----+-----+
;                                          8 |     |     |
;      and nothing is on the terminal's picture of it yet
        LOOSE
FRAME:  SAY T_CLS
        STC FRR,#0
        LDA RANK1
        STA FRCH
FRAME1: LDA FRR                 ; the line above row FRR
        ADD A
        ADD #2
        STA TR
        STC TC,#5
        CALL GOTO
        STC FRC,#8
FRAME2: SAY T_EDGE
        DEC FRC
        JNZ FRAME2
        SEND1 '+'
        LDA FRR
        XOR #8
        JZ  FRAME4
        INC TR
        STC TC,#3
        CALL GOTO
        LDA FRCH
        CALL TX
        SEND1 ' '
        LDA RSTEP
        ADDS FRCH
        STC FRC,#8
FRAME3: SAY T_BAR
        DEC FRC
        JNZ FRAME3
        SAY T_BAR
        INC FRR
        JMP FRAME1
        LOOSE
FRAME4: LDA FILE1
        STA FRCH
        LDM TR
        STI #19
        STI #8                  ; (TC)
FRAME5: CALL GOTO
        LDA FRCH
        CALL TX
        LDA FSTEP
        ADDS FRCH
        LDA #6
        ADDS TC
        SUB #56
        JC  FRAME5
        STC PLC,#63
FRAME6: LDA PLC                 ; SHOWN = $FF everywhere: that is no kind of piece, so all will be drawn
        ADD #SHOWN
        LML A,#FLDPG
        STI #$FF
        DEC PLC
        JNN FRAME6
        RET FRAME
; ---- Draw each square whose picture is not what the terminal shows
        LOOSE
SHOW:   STC PLC,#0
SHOW1:  LML PLC,#FLDPG
        LDA M+
        STA WAS
        LDA PLC
        ADD #SHOWN
        LML A,#FLDPG
        LDA M+
        XOR WAS
        JZ  SHOW8
        LDA PLC
        ADD #SHOWN
        STA NP
        LDA WAS
        LML NP,#FLDPG
        STA M+
        LDA PLC                 ; the row is PLC / 8, and there are two rows of the screen for each
        AND #$38
        ADD #0                  ; (this makes the carry 0: a shift brings it in at the top)
        SHR A
        SHR A
        ADD #3
        STA TR
        LDA PLC                 ; the column is what is left, and each is 6 wide
        AND #7
        STA TC
        ADD A
        ADD TC
        ADD A
        ADD #6
        STA TC
        CALL GOTO
        STC SHC,#' '            ; a dark square? That is so if row + column is odd
        LDA PLC
        AND #$08
        JZ  SHOW2
        LDA #1
SHOW2:  XOR PLC
        AND #1
        JZ  SHOW3
        LDA SHADE
        STA SHC
SHOW3:  LDA SHC
        CALL TX
        LDA WAS                 ; dark on light?
        JNN SHOW4
        SAY T_REV
SHOW4:  LDA WAS                 ; in brackets? A piece has a blank on both sides, and an empty square is filled
        AND #MARK
        JZ  SHOW5
        SEND1 '['
        JMP SHOW6
        LOOSE
SHOW5:  CALL BLANK
        CALL TX
SHOW6:  LDA WAS
        AND #15
        JZ  SHOW61
        LML A,#KINDS
        LDA M+
        JMP SHOW62
        LOOSE
SHOW61: LDA SHC
SHOW62: CALL TX
        LDA WAS
        AND #MARK
        JZ  SHOW7
        SEND1 ']'
        JMP SHOW71
        LOOSE
SHOW7:  CALL BLANK
        CALL TX
SHOW71: LDA WAS
        JNN SHOW72
        SAY T_PLAIN
SHOW72: LDA SHC
        CALL TX
SHOW8:  INC PLC
        XOR #64
        JNZ SHOW1
        RET SHOW
        LOOSE
BLANK:  LDA WAS                 ; A = what stands beside a piece, or what fills an empty square
        AND #15
        JZ  BLANK1
        LDA #' '
        RET BLANK
        LOOSE
BLANK1: LDA SHC
        RET BLANK
; ---- "Thinking: depth n", with n in A, and "Ready"
        LOOSE
DEEP:   STA WAS
        ROW DEEPROW
        SAY T_DEEP
        LDA WAS
        CALL NUM
        CALL EOL
        CALL HOME
        RET DEEP
        LOOSE
SAYRDY: ROW DEEPROW
        SAY T_READY
        CALL EOL
        CALL HOME
        RET SAYRDY
; ---- an empty line to type on
        LOOSE
PROMPT: STC FLDN,#0
        ROW LINEROW
        SAY T_YOURS
        CALL EOL
        RET PROMPT

; ============================================================
;  The loop
; ============================================================
        LOOSE
LOOP:   INC DICE
        CALL KEYIN
        JNZ GOTKEY
        LDA BUSY
        JZ  LOOP
        CALL THINK
        JZ  LOOP                ; a key came
        JMP G_DONE
        LOOSE
GOTKEY: LDA ASK                 ; an answer to a question?
        JZ  GOTK1
        LDA CH
        OR  #$20
        XOR #'y'
        JNZ GOTNO
        JMP G_ASKED
        LOOSE
GOTNO:  STC ASK,#0
        ROW SAYROW
        CALL EOL
        CALL PROMPT
        JMP LOOP
        LOOSE
GOTK1:  LDA CH
        XOR #13
        JNZ GOTK2
        LDA FLDN
        JZ  LOOP
        JMP G_LINE
        LOOSE
GOTK2:  LDA CH                  ; Backspace is 8 or 127
        XOR #8
        JZ  GOTBS
        XOR #119                ; (8 XOR 127)
        JNZ GOTK3
GOTBS:  LDA FLDN
        JZ  LOOP
        DEC FLDN
        CALL HOME
        SEND1 ' '
        CALL HOME
        JMP LOOP
        LOOSE
GOTK3:  LDA CH
        SUB #33
        JC  LOOP                ; (no other control key means anything, nor does a space)
        SUB #127-33
        JNC LOOP
        LDA FLDN
        JNZ GOTK4
        LDA CH                  ; At the start of a line a to h begin a move. All else is a command, at once
        OR  #$20
        SUB #'a'
        SUB #8
        JC  GOTK4
        LDA CH
        SUB #'a'
        JC  GOTCMD
        SUB #26
        JNC GOTCMD
        LDA CH
        SUB #32
        STA CH
GOTCMD: JMP G_CMD
        LOOSE
GOTK4:  LDA FLDN
        XOR #MOSTCH
        JZ  LOOP
        LDA CH                  ; capitals are small letters in a move
        SUB #'A'
        JC  GOTK5
        SUB #26
        JNC GOTK5
        LDA #32
        ADDS CH
GOTK5:  CALL HOME
        LDA FLDN
        ADD #FLD
        STA NP
        LDA CH
        LML NP,#FLDPG
        STA M+
        LDA CH
        CALL TX
        INC FLDN
        JMP LOOP

; ============================================================
;  The commands that both games have. YOU is your side, STM the one whose turn it is, HN how many moves there have been,
;  AUTO 1 if the machine plays both sides, OVER 1 if the game is over, LEVEL 1 to 4
; ============================================================
; ---- a command
        LOOSE
G_CMD:  LDA AUTO                ; any key stops it playing itself, and you go on with the side whose turn it is
        JZ  G_CMD1
        STC AUTO,#0
        LDA STM
        STA YOU
        CALL FRESH
        CALL PANEL
        JMP TURNUP
        LOOSE
G_CMD1: LDA CH
        SUB #'1'
        SUB #4
        JC  G_LEV
        LDA CH
        XOR #'N'
        JZ  G_NEW
        LDA CH
        XOR #'T'
        JZ  G_BACK
        LDA CH
        XOR #'S'
        JZ  G_SIDE
        LDA CH
        XOR #'P'
        JZ  G_AUTO
        LDA CH
        XOR #'R'
        JZ  G_GIVE
        JMP G_MORE              ; (each game may have more of them)
        LOOSE
G_LEV:  LDA CH
        SUB #'0'
        STA LEVEL
        CALL LIMITS
        CALL PANEL
        CALL HOME
        JMP LOOP
        LOOSE
G_NEW:  LDA HN
        JZ  NEWGAM
        LDA OVER
        JNZ NEWGAM
        STC ASK,#'N'
        TELL M_ASKN
        JMP LOOP
        LOOSE
G_GIVE: LDA OVER
        JNZ LOOP
        STC ASK,#'R'
        TELL M_ASKR
        JMP LOOP
        LOOSE
G_ASKED: LDA ASK
        STC ASK,#0
        XOR #'N'
        JZ  NEWGAM
        STC OVER,#1
        STC BUSY,#0
        TELL M_GAVE
        ROW DEEPROW
        CALL EOL
        CALL HOME
        JMP LOOP
        LOOSE
G_SIDE: LDA #SIDES
        XORS YOU
        CALL PANEL
        CALL FRESH
        JMP TURNUP
        LOOSE
G_AUTO: LDA OVER
        JNZ LOOP
        STC AUTO,#1
        CALL FRESH
        JMP TURNUP
; ---- you typed a move, and it is not your turn
        LOOSE
NOTNOW: TELL M_WAIT
        JMP LOOP
; ---- LIMH and LIMM = the time that this level has. A search may be waiting, so this touches none of its cells
        LOOSE
LIMITS: LDA LEVEL               ; two bytes for each
        ADD A
        STA PT2
        LML A,#TIMES
        LDA M+
        STA LIMM
        LDA PT2
        ADD #1
        LML A,#TIMES
        LDA M+
        STA LIMH
        RET LIMITS
; ---- T pages of 0s, from page U up. A counts the 256 bytes, for what has to do with A alone leaves MAR where it is
        LOOSE WHOLE
ZERO:   LML #0,#0
        LDM U
        LMH M+
        LML #0
        LDA #0
ZERO1:  STI #0
        ADD #1
        JNZ ZERO1
        INC U
        DEC T
        JNZ ZERO
        RET ZERO


; ---- beside the board: whose side is whose, the level, and the keys
        LOOSE
PANEL:  BESIDE 2
        SAY M_TITLE
        BESIDE 4
        SAY M_YOUARE
        LDA YOU
        JN  PANEL1
        SAY M_ONE
        JMP PANEL2
        LOOSE
PANEL1: SAY M_TWO
PANEL2: CALL EOL
        BESIDE 5
        SAY M_LEVEL
        LDA LEVEL
        CALL NUM
        SAY M_ABOUT
        LML LEVEL,#SECS
        LDA M+
        CALL NUM
        SAY M_SECS
        RET PANEL
        LOOSE
KEYS:   BESIDE 10
        SAY M_K1
        BESIDE 11
        SAY M_K2
        BESIDE 12
        SAY M_K3
        BESIDE 13
        SAY M_K4
        BESIDE 14
        SAY M_K5
        BESIDE 15
        SAY M_K6
        BESIDE 16
        SAY M_K7
        BESIDE 17
        SAY M_K8
        RET KEYS

; ---- STIR: A = a byte of junk, another one each time, for the keys of positions. Four bytes are added, XORed and turned, by turns: with
;      XOR alone the keys of a few squares together would come to 0. SEEDS begins the row. (They stand where NUM has its cells)
        LOOSE
SEEDS:  LDM NV
        BYTES 17,85,201,113
        RET SEEDS
        LOOSE
STIR:   LDA NP
        ADDS NV                 ; a = a + b
        XOR NS                  ; d = d XOR a, turned left by one
        ADD A
        JNC STIR1
        ADD #1
STIR1:  STA NS
        ADDS ND                 ; c = c + d
        XOR NP                  ; b = b XOR c, turned left by one
        ADD A
        JNC STIR2
        ADD #1
STIR2:  STA NP
        RET STIR

; ============================================================
;  The texts
; ============================================================
        LOOSE
TEXTS:  AT   GTXT
T_CLS   = HERE
        STI #27
        TEXT "[2J\0"
T_EOL   = HERE
        STI #27
        TEXT "[K\0"
T_REV   = HERE
        STI #27
        TEXT "[7m\0"
T_PLAIN = HERE
        STI #27
        TEXT "[0m\0"
T_EDGE  = HERE
        TEXT "+-----\0"
T_BAR   = HERE
        TEXT "|     \0"
T_DEEP  = HERE
        TEXT "Thinking: depth \0"
T_READY = HERE
        TEXT "Ready\0"
T_YOURS = HERE
        TEXT "Your move: \0"
M_YOUARE= HERE
        TEXT "You are \0"
M_LEVEL = HERE
        TEXT "Level \0"
M_ABOUT = HERE
        TEXT ": \0"
M_SECS  = HERE
        TEXT " seconds \0"
M_PLAYS = HERE
        TEXT " plays \0"
M_K2    = HERE
        TEXT "1 to 4: level\0"
M_K3    = HERE
        TEXT "T: take back\0"
M_K4    = HERE
        TEXT "N: new game\0"
M_K5    = HERE
        TEXT "S: change sides\0"
M_K7    = HERE
        TEXT "P: it plays itself\0"
M_K8    = HERE
        TEXT "R: give up  Esc: go!\0"
M_NOMOVE= HERE
        TEXT "You cannot go there.\0"
M_WAIT  = HERE
        TEXT "Wait, I am thinking. Esc: I play now\0"
M_ASKN  = HERE
        TEXT "A new game? (Y or N)\0"
M_ASKR  = HERE
        TEXT "Give up? (Y or N)\0"
M_GAVE  = HERE
        TEXT "You give up: I win.\0"
        LML #1,#SECS            ; the levels: 2, 5, 15 and 60 seconds, as they are shown,
        BYTES 2,5,15,60
        LML #2,#TIMES           ;   and in units of 256 x 64 steps, the low byte first
        BYTES $84,$03,$CA,$08,$5E,$1A,$78,$69
        RET TEXTS
