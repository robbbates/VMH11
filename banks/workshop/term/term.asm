; ============================================================
;  TERM: a terminal for BBSs and for Linux machines, for a ROM bank of its own. It needs the card with a second UART and a modem: see banks/shared/modem.asm.
;
;  It begins with the phone book, PHONE.TXT on the SD card: a list, the arrows, and Enter calls. During a call every key goes to the other side, Esc too, but for
;  Ctrl-]: that opens the menus. (Telnet has always had that key for it.)
;
;       term.asm        what is where in memory. The start. The call: bytes one way, keys the other. The menus, and what their lines do
;       vt.asm          what the other side says: Telnet, and the VT100's orders
;       screen.asm      the copy of its screen, and what our own terminal is told
;       files.asm       looking back, capture, files to and from the other side, and the web
;       list.asm        our own rows: the phone book, the status line, questions. And the card
;       letters.asm     the tables of the letters: CP437, Unicode, plain ASCII
;       modem.asm       the card and its modem, in banks/shared
;
;  IT IS THE TERMINAL. It does not pass on what comes: it reads all of it, keeps its own copy of the screen, and tells our terminal only what every terminal understands.
;  So a Picoterm shows what it could not do by itself.
;
;  NOTHING IS LOST, and nothing here has to hurry. Each of the two UARTs holds 16 bytes, and says "stop" by itself, by /RTS, when 8 wait. Then the modem holds what
;  comes, and when it is full the other side waits too: that is how the internet works. So this can stop reading whenever it likes: for a menu, or for the card.
;
;  In this ROM X, XN and PL are pointers, each of two cells with the low half first.
; ============================================================

; ---- page $FE: cells. The first 16 are the registers: 0 to 7 for values, 8 to 15 for pointers
CH      = $00           ; the byte that came, or a letter on its way
T       = $01
SDT     = $02           ; a byte on its way somewhere
SDS     = $03           ; the card: the byte going out and coming in,
SDB     = $04           ;   and the count of its bits
N       = $05           ; how many
CLR     = $06           ; how the other side writes: the colors, and bold and so on
STY     = $07
VC      = $08           ; the column of its cursor,
RP      = $09           ;   and the page of the row that it is in
XN      = $0A           ; (two)
X       = $0C           ; (two)
PL      = $0E           ; a text
PH      = $0F
MDP     = PL
; ---- the rest are plain cells
D       = $10           ; columns: from, and up to
E       = $11
VR      = $12           ; the row of its cursor
WRAP    = $13           ; 1: behind the last column. The next letter goes on in the next row
TOP     = $14           ; the part that scrolls
BOT     = $15
TR      = $16           ; our terminal: where its cursor is,
TC      = $17
TCLR    = $18           ;   and how it writes
TSTY    = $19
NCLR    = $1A           ; how the next letter is to be written,
NSTY    = $1B
GR      = $1C           ;   and where
GC      = $1D
RBASE   = $1E           ; where in ROWT the top row is
BACKN   = $1F           ; how many rows have gone by
DIRTY   = $20           ; 1: something was written since the screen was wiped
PG      = $21
OLDP    = $22
ST      = $23           ; the top of what scrolls now
HIGH    = $24
CNT     = $25
KD      = $26
KCH     = $27
DIR     = $28
T2      = $29
T3      = $2A
OPEN    = $2B
PV      = $2C
TXC     = $2D
ROOM    = $2E           ; so many bytes may go to our terminal without asking
ROWS30  = $2F           ; 1: it has more than 24 rows, and can't be told to use only those
OURS    = $30           ; which letters it has: 0 plain ASCII, 1 CP437, 2 UTF-8
UH      = $31           ; a letter's number in Unicode: the upper half first
UL      = $32
UTN     = $33           ; so many bytes of it are still to come
UBIG    = $34
CSET    = $35           ; the other side's letters: 0 CP437, 1 UTF-8
VS      = $36           ; in the middle of which order
VTI     = $37
PI      = $38
PRIV    = $39
LI      = $3A
TNS     = $3B           ; Telnet
TNV     = $3C
TNA     = $3D
TNB     = $3E
TELN    = $3F           ; 1: the other side speaks it
G0S     = $40           ; the two sets of letters: 1 is the one with the lines
G1S     = $41
SHIFT   = $42           ; which of the two is in use,
DECG    = $43           ;   and whether it is the one with the lines
ORIG    = $44           ; rows count from the top of the part that scrolls
AWM     = $45           ; it goes on in the next row by itself
CKM     = $46           ; the arrows are ESC O A
LNM     = $47           ; a LF is a CR too, and Enter sends both
INSM    = $48           ; letters push the others to the right. (WRAP is set to 0 with it, by its own line)
CURS    = $49           ; the cursor is seen
SAVR    = $4A           ; what ESC 7 keeps
SAVC    = $4B
SAVCL   = $4C
SAVST   = $4D
SAVG0   = $4E
SAVG1   = $4F
SAVSH   = $50
SAVOR   = $51
PAR     = $52           ; the numbers of an order: 16 cells, up to $61
; ---- the card
C0      = $62           ; C0 to C5: the card's command
C1      = $63
C2      = $64
C3      = $65
C4      = $66
C5      = $67
SDPRE   = C0-40          ; (sd.asm asks for it)
SDSEL   = $68
SDTO    = $69           ; (two)
SDIDLE  = $6B
SDN     = $6C           ; (two)
SDW     = $6E
SDNB    = $6F
SDQ     = $70
SDJ     = $71
SLOT    = $72
DOFF    = $73
DSEC    = $74
SDP     = $75
SDWHY   = $76           ; what the card was needed for
; ---- the modem
MDC     = $77
MDT     = $78           ; (three)
MDROOM  = $7B
MDLIM   = $7C
MDTRY   = $7D
MDNUM   = $7E
MODEM   = $7F           ; 0: no card. 1: a card, but its modem does not answer. 2: it does
CONN    = $80           ; 1: there is a call. 2: somebody talks to the modem by hand
NEWCS   = $82           ; the letters of the one that is called
; ---- the time of the call: see TICKS
CK0     = $83
CK1     = $84
CK2     = $85
MINS    = $86
HOURS   = $87
IDL     = $88
GONE    = $89
; ---- the keys
HELD    = $8A           ; a key that came too close behind Esc. It is next
KLEN    = $8B           ; the bytes that it came as are in KBUF: so many
KSP     = $8C           ; 1: it is an arrow or the like, and CH is its letter or digit with bit 7 on
KV      = $8D
; ---- our own rows, and the menus
MNU     = $8E           ; which menu, from 0 on
MLIN    = $8F           ;   and which of its lines
MKEY    = $90           ;   the key, or what is to be done,
MIN     = $91           ;   and, if not 0: a letter means a line, and not a menu
MC      = $92           ; the column where it starts
MEND    = $93           ;   where its name ends,
MLET    = $94           ;   and a letter
COL     = $95
ROW     = $96
I       = $97
CROW    = $98           ; where the cursor belongs
CCOL    = $99
DRAWN   = $9A           ; 1: the screen is as it should be
VIEW    = $9B           ; what is on it: 0 the other side's screen, 1 a list
BARS    = $9C           ; how many rows at the bottom are ours now: 0, 1, or 2 with the status line
MSGL    = $9D           ; what the bottom line says. (Two)
MSGH    = $9E
TAIL    = $9F           ; 1: and behind it what the modem said
QUEST   = $A0           ; 1: it is a question, and behind it stands what has been typed
LEN     = $A1
NI      = $A2           ; the list: how many lines,
LK      = $A3           ;   which is chosen,
LTOP    = $A4           ;   and which is the first on the screen
LKIND   = $A5           ; what it is a list of: 0 the phone book, 1 networks
IA      = $A6           ; a line of it in LINEB: where its address begins,
IE      = $A7           ;   and where its name ends
ICS     = $A8           ;   1: utf8 stands between the two,
IB      = $A9           ;   and where the name begins
LEN0    = $AA           ; a file's length: three
LEN1    = $AB
LEN2    = $AC
FV      = $AD
KROW    = $AE
        RETURNS $B0,$CF
; ---- files.asm: the capture, and looking back
CAP     = $D0           ; 1: what goes by is written to the card,
CAPL    = $D1           ;   by way of CAPBUF, and so far it is full,
CAPH    = $D2
CSLOT   = $D3           ;   to this entry of the folder TXT,
CSEC    = $D4           ;   and this sector of it
CEMP    = $D5           ; 1: the last row was empty
CPG     = $D6           ; a row that goes by: its page,
CCOLM   = $D7           ;   which letter of it,
CEND    = $D8           ;   and which is the last
LBK     = $D9           ; looking back: so many rows further up
; ---- files.asm: a transfer. xmodem.asm says what each of these is
FOLDER  = $DA           ; the folder that the card's routines go to. TXT, but during a transfer
FSLOT   = $DB
SEC     = $DC           ; (SEC, ALL256 and NEED)
ALL256  = $DD
NEED    = $DE
CNTL    = $DF
CNTH    = $E0
CRCL    = $E1
CRCH    = $E2
SUM     = $E3
BLK     = $E4
BNO     = $E5
BNC     = $E6
KBLOCK  = $E7
ASK     = $E8
TRIES   = $E9
CRCMODE = $EA           ; sending: the other side wants a CRC, and not a plain sum
PHASE   = $EB           ; who waits for a byte: 0 the receiver. 1 to 3 the sender: for a start, the answer to a block, and the answer to the end
LIMIT   = $EC
BUSY    = $ED
RXC     = $EE
YM      = $EF           ; sending: see there
;      These are in the cells of an order that has begun, and of the list and the time-outs: nobody needs those meanwhile
ENDL    = PAR
ENDH    = PAR+1
ENDSEC  = PAR+2
ENDW    = PAR+3
L0      = PAR+4         ; L: a file's length, three
L1      = PAR+5
L2      = PAR+6
N0      = PAR+7         ; N: what is still to come, or to go, three
N1      = PAR+8
N2      = PAR+9
KNOWN   = PAR+10
BATCH   = PAR+11        ; (BATCH and HEAD)
HEAD    = PAR+12
CNTB    = PAR+13
KEEPB   = PAR+14
HERE_   = PAR+15
FI      = UTN           ; folder-of.asm
FE      = UBIG
FP      = VTI
FQ      = PI
REM     = PRIV
KBH     = LI
W0      = LEN0          ; the clock of a wait
W1      = LEN1
W2      = LEN2
KBL     = $81
XVC     = $AF
SL      = VC            ; the pointers S, where in SBUF, and B, where in BBUF. And X is the card's
SH      = RP
BL      = XN
BH      = XN+1
XL      = X
XH      = X+1
SOH     = 1
STX     = 2
CTRLC   = 3
EOT     = 4
ACK     = 6
NAK     = 21
CAN     = 24
CTRLZ   = 26

; ---- the UART
RBR     = $F8
DLM     = $F9
FCR     = $FA
LCR     = $FB
MCR     = $FC
LSR     = $FD
MSR     = $FE

; ---- memory, by pages
ROWT    = $0100         ; which page is which row: a ring of 256
TXT     = $0200         ; what this ROM says. What goes to the modem has to be in here,
MDTXT   = TXT
TX2     = $0300         ;   what the bottom line says,
TX3     = $0400         ;   and more of it
TX4     = $1700
TX5     = $1B00
TX6     = $1F00
TX7     = $1E10
UHI     = $0500         ; the letters: see letters.asm
ULO     = $0600
AP      = $0700
I00     = $0800
I25     = $0900
TABS    = $0A00         ; 80 columns: 1 where a tab stops
KBUF    = $0A80
SHOW    = $0B00         ; which page each row of our terminal shows, while lists or menus are on it
ROWBUF  = $0C           ; the page where a row is laid out
EMPTY   = $0D           ; a row with nothing on it
NONE    = $0E00         ; a page of zeros
PARK    = $0F           ; where PUT leaves the high half of a pointer
LPL     = $1000         ; where each line of the list begins: the low halves,
LPH     = $1100         ;   and the high ones
LINEB   = $1200         ; one line of it
WHO     = $1300         ; the one that is called: the name,
ADDR    = $1380         ;   and the address
INP     = $1400         ; what is typed as an answer
MDLINE  = $1500         ; what the modem said
MENUTAB = $1600         ; the words of the menus
SDBUF   = $1800         ; a sector of the directory, and its two bytes of checksum
SDNAME  = $1A10         ; a file's name, and a 0 as its 13th byte
FOLDT   = $1A40         ; the folders' names: folder-of.asm
CAPBUF  = $1C00         ; a sector of the capture, and two bytes
LIST    = $2000         ; the text of the list
BBUF    = $2000         ; a transfer uses the same memory: a block and its CRC,
SBUF    = $2600         ;   and a sector of the file
LISTN   = $4600         ;   (9.5K, and room for the two bytes of checksum behind its last sector)
OVER    = $48           ; 24 pages: the rows that are ours, as our terminal shows them
ROWPGS  = $60           ; the rows of the other side's screen, and those that have gone by:
PAGES   = 158           ;   so many pages, up to $FD. (The text editor's text begins at $3801. So it is gone when this ROM has run)

LINES   = 22            ; so many rows of the list are on the screen at once
TENTHS  = 256           ; a wait of n tenths of a second is TENTHS-n

        INCLUDE ../../shared/folders.asm

; ---- macros
        MACRO GET               ; A = the byte that a pointer points at
        LDA \1+
        LMPA
        ENDM
        MACRO PUT               ; store SDT where a pointer points
        LDA \1+1                ;   A can't hold the page and the byte at once. So the page is first
        LML \1,#PARK            ;   left in page PARK, where LMH M+ can fetch it
        STA M+
        LDA SDT
        LML \1,#PARK
        LMH M+
        STA M+
        ENDM
        MACRO MDWAITS           ; while the modem is waited for: a key ends that. (It stays where it is, and does then what it always does)
        LDA LSR
        AND #1
        JNZ MDRX9
        ENDM
        MACRO TICK              ; the time goes on: see TICKS
        INC CK0
        JNZ \1
        CALL TICKS
        ENDM
        MACRO SAYS              ; the bottom line says this
        STC MSGL,#<\1,#>\1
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
        STC ROOM,#0             ; (two bytes are on their way already)
        STC OPEN,#0
        STC HELD,#0
        STC MNU,#0,#0           ; (and MLIN)
        STC TCLR,#$99,#0        ; (and TSTY: ESC c has seen to that)
        STC OURS,#0
        STC ROWS30,#1           ; (until the terminal has said how many rows it has, ESC [ S is safe)
        STC CONN,#0
        STC VIEW,#1
        STC LKIND,#0
        STC QUEST,#0
        STC TAIL,#0
        STC BARS,#1
        STC LK,#0
        STC NI,#0
        STC BACKN,#0,#0         ; (and DIRTY)
        STC CAP,#0
        STC FOLDER,#F_TXT
        STC RBASE,#0
        LML #0,#>NONE
        LDA #0
START1: STI #0
        ADD #1
        JNZ START1
        LDA #280-PAGES          ; the rows: the screen has the last 24 of the pages, and the others are in the ring before them
        STA X
        STC T,#ROWPGS
START2: LDA T
        LML X,#>ROWT
        STA M+
        INC X
        INC T
        XOR #ROWPGS+PAGES
        JNZ START2
        INCLUDE letters.asm
        INCLUDE words.asm
        FOLDERS
        STC CLR,#$99,#0         ; (and STY)
        STC PG,#EMPTY
        CALL RUBPG
        STC ROW,#0
START3: LDA ROW
        CALL ROWPG
        STA PG
        CALL RUBPG
        INC ROW
        XOR #24
        JNZ START3
        CALL VTINIT
        CALL ANEW
        SAYS M_LOOK             ; the modem may need two seconds
        CALL DRAW
        STC SDWHY,#0            ; which letters our terminal has: it was kept on the card
        JMP SETGET
START4: CALL SOON               ; our terminal's answer about its rows is read now, for while the modem is waited for, any key ends the wait
        JZ  START5
        CALL NEXTK/KEY
        JMP START4
START5: CALL HELLO
        LDA CONN                ; (only RESET was pressed here, and the call is still on)
        JNZ ONLINE
        JMP BOOK

; ---- Is the card there, and the modem? MODEM says it, and so does the bottom line
        LOOSE
HELLO:  STC MODEM,#0
        CALL MDCARD
        JNZ HELLO1
        STC MODEM,#1
        CALL MDFIND
        JZ  HELLO2
        STC MODEM,#2
        SAYS M_HELP
        LDA MMSR
        JNN HELLO9
        STC CONN,#1
HELLO9: RET HELLO
HELLO1: SAYS M_NOCAR
        RET HELLO
HELLO2: SAYS M_NOMOD
        RET HELLO

; ============================================================
;  A call
; ============================================================
; ---- The list's line LK, or what was typed, is in LINEB, and ITEM has looked at it: call that one
DIAL:   STC X,#<WHO             ; its name, or its address if it has none. 30 letters are enough for the status line
        LDA IB
        STA D
DIAL1:  LML D,#>LINEB
        LDA M+
        LML X,#>WHO
        STA M+
        INC X
        INC D
        XOR IE
        JZ  DIAL2
        LDA X
        XOR #<WHO+30
        JNZ DIAL1
DIAL2:  LML X,#>WHO
        STI #0
        LDA IA
        STA D
        STC X,#<ADDR
DIAL3:  LML D,#>LINEB
        LDA M+
        STA T
        LML X,#>ADDR
        STA M+
        INC D
        INC X
        LDA T
        JNZ DIAL3
        LDA ICS
        STA NEWCS
        LDA CONN
        JNZ INCALL
        SAYS M_CALL             ; "Calling"
        CALL DRAW
        LDA MODEM               ; no modem the last time: it may be there now
        XOR #2
        JZ  DIAL5
        CALL HELLO
        LDA MODEM
        XOR #2
        JNZ BOOK1
DIAL5:  CALL MDHANG             ; (if a call is still on)
        STC MDLIM,#0            ; 256 tenths of a second
        STC MDP,#<T_ATD,#>T_ATD
        CALL MDSAY
        STC MDP,#<ADDR,#>ADDR
        CALL MDSAY
        LDA #'"'
        CALL MDTX
        CALL MDCMD/MDASK
        JZ  DIALNO
        XOR #'C'
        JNZ SAIDNO
; ---- CONNECT
        STC MDLIM,#TENTHS-1     ; the LF behind that line is no part of the call
        CALL MDRX
        STC CONN,#1
ONLINE:  STC TELN,#1
        STC VIEW,#0
        STC CK0,#0,#0
        STC CK2,#0,#0           ; (and MINS)
        STC HOURS,#0
        CALL VTINIT
        CALL WIPE
        LDA NEWCS
        STA CSET
        STC PL,#<M_KEY,#>M_KEY  ; which key is ours: the one line that we write on its screen
        CALL WRITE
        JMP LIVE
DIALNO: SAYS M_QUIET            ; the modem said nothing at all. Or a key was pressed
        JMP BOOK1
SAIDNO: SAYS M_SAYS
        STC TAIL,#1
        JMP BOOK1
INCALL: SAYS M_FIRST            ; hang up first
        JMP BOOK                ; (and the list is read again: a transfer may have used its memory)
; ---- the text at P goes on the other side's screen
        LOOSE
WRITE:  LDA PL+
        LMPA
        JZ  WRITE9
        STA CH
        SUB #32
        JC  WRITE1
        CALL PRINT
WRITE2: INC PL
        JMP WRITE
WRITE1: STC VC,#0               ; (any code is the end of a line)
        CALL DOWN
        JMP WRITE2
WRITE9: RET WRITE

; ---- THE CALL. Bytes from the modem go to FROM. Keys go to KEYOUT. When nothing comes for a moment the cursor is put where it belongs, and when nothing comes for longer:
;      is there still a call?
LIVE:   STC IDL,#0,#0           ; (and GONE)
LIVE1:  LDA MLSR
        AND #1
        JZ  LIVE3
        LDA MRBR
        STA CH
        CALL FROM
        LDA #14                 ; (a letter takes as long as some 14 times round the loop for nothing: see TICKS)
        ADDS CK0
        JNC LIVE2
        CALL TICKS
LIVE2:  STC IDL,#0,#0
        LDA LSR
        AND #1
        JZ  LIVE1
LIVEK:  LDA MDROOM              ; A key. Is there room for it in the modem's UART? If not it waits in ours, and we go on reading. So the two sides can't wait for each other for ever
        SUB #10
        JNC LIVEK1
        LDA MLSR
        AND #$20
        JZ  LIVE1
        STC MDROOM,#16
LIVEK1: CALL NEXTK/KEY
        XOR #29                 ; Ctrl-] is ours
        JZ  MENUS1
        CALL KEYOUT
        JMP LIVE1
LIVE3:  TICK LIVE4
LIVE4:  LDA LSR
        AND #1
        OR  HELD
        JNZ LIVEK
        INC IDL
        XOR #40                 ; some 1,500 steps: two letters' time
        JZ  LIVE5
        LDA IDL
        JNZ LIVE1
        LDA MMSR
        JN  LIVE
        LDA CONN
        XOR #1
        JNZ LIVE1
        INC GONE                ; no call any more. What the modem still has to say comes first: wait for 50 thousandths of a second of silence
        XOR #40
        JNZ LIVE1
        STC CONN,#0
        CALL PLACEC
        CALL HOLD
        STC SDWHY,#5
        CALL CAPEND             ; (a capture ends with the call)
        SAYS M_ENDED
        STC BARS,#1
        CALL DRAW
        CALL NEXTK/IDLE
        JMP BOOK
LIVE5:  CALL PLACEC
        JMP LIVE1
; ---- The time. There is no clock on the board. But a program knows how many steps it takes: once round the loop above is 38, and while it waits for a key or a byte it does
;      nothing else. So it counts those, and adds something for each byte. That is right to some parts in a hundred, and it is only for the status line.
;      7,372,800 steps a second are 194,000 times round, and 256 x 256 x 178 are a minute
        LOOSE
TICKS:  INC CK1
        JNZ TICKS9
        INC CK2
        XOR #178
        JNZ TICKS9
        STC CK2,#0
        INC MINS
        XOR #60
        JNZ TICKS9
        STC MINS,#0
        INC HOURS
TICKS9: RET TICKS

; ---- a key goes to the other side
        LOOSE
KEYOUT: LDA KSP
        JNZ KEYOU5
        LDA CH
        XOR #13
        JZ  KEYOU3
        STC T,#0                ; the bytes that it came as, just as they came
KEYOU1: LDA T
        XOR KLEN
        JZ  KEYOU9
        LDA T
        ADD #<KBUF
        LML A,#>KBUF
        LDA M+
        CALL MDTX
        INC T
        JMP KEYOU1
KEYOU3: LDA #13
        CALL MDTX
        LDA LNM                 ; (if the other side has asked for it)
        JZ  KEYOU9
        LDA #10
        JMP KEYOU8
KEYOU5: LDA #27                 ; an arrow is ESC [ A, or ESC O A if the other side has asked for that. The others are ESC [ 5 ~
        CALL MDTX
        LDA CH
        SUB #$C1
        JC  KEYOU6
        SUB #4
        JNC KEYOU6
        LDA CKM
        JZ  KEYOU4
        LDA #'O'
        JMP KEYOU7
KEYOU4: LDA #'['
KEYOU7: CALL MDTX
        LDA CH
        AND #$7F
        JMP KEYOU8
KEYOU6: LDA #'['
        CALL MDTX
        LDA CH
        XOR #$C8                ; Home is 1, and End is 4
        JZ  KEYHO
        XOR #$C8^$C6
        JZ  KEYEN
        LDA CH
        AND #$7F
        JMP KEYTI
KEYHO:  LDA #'1'
        JMP KEYTI
KEYEN:  LDA #'4'
KEYTI:  CALL MDTX
        LDA #'~'
KEYOU8: CALL MDTX
KEYOU9: RET KEYOUT

; ============================================================
;  The menus: banks/shared/menu.asm has all of it but the words, and how this ROM draws
; ============================================================
MENUS   = 4             ; how many there are
BOX     = 30            ; how wide one is
UPK     = $C1           ; the keys, as KEY gives them
DOWNK   = $C2
RIGHTK  = $C3
LEFTK   = $C4
DELK    = $B3
        MACRO MENUDRAW
        CALL DRAW
        ENDM
        MACRO MENUROW
        CALL SHOWN
        ENDM
        MACRO MENUDARK
        CALL DARK
        ENDM
        MACRO MENUSEND
        LDA #ROWBUF
        CALL ROWOUT
        ENDM
        MACRO MENUASK
        CALL CURSAT
        CALL NEXTK/IDLE
        JZ  MENUK               ; (no key that anybody knows)
        ENDM
        MACRO MENUKEY           ; those with bit 7 on are End, PgUp and the like
        LDA MKEY
        JN  MENUGO
        ENDM
MENUS1: CALL HOLD               ; during a call: first note what our terminal shows
MENUS2: STC BARS,#2
        SAYS T_HOW
        STC TAIL,#0
        STC DRAWN,#0
        JMP MENU
        INCLUDE ../../shared/menu.asm
; ---- What was chosen: from $A0 up. All else only closes the menus. But Ctrl-] in there sends one to the other side
MENUGO: STC DRAWN,#0
        STC BARS,#1
        SAYS M_HELP
        LDA MKEY
        XOR #$A0
        JZ  DOBOOK
        XOR #$A0^$A1
        JZ  DODIAL
        XOR #$A1^$A2
        JZ  DOHANG
        XOR #$A2^$A3
        JZ  DOANEW
        XOR #$A3^$A4
        JZ  DOSET
        XOR #$A4^$A5
        JZ  DOWIFI
        XOR #$A5^$A6
        JZ  DOHAND
        XOR #$A6^$A7
        JZ  DOINFO
        XOR #$A7^$A8
        JZ  DOLOOK
        XOR #$A8^$A9
        JZ  DORECV
        XOR #$A9^$AA
        JZ  DOSEND
        XOR #$AA^$AB
        JZ  DOCAPT
        XOR #$AB^$AC
        JZ  DOWEB
        XOR #$AC^29
        JNZ BACK
        LDA CONN
        JZ  BACK
        LDA #29
        CALL MDTX
; ---- back to where we were: to the call, or to the list
BACK:   LDA VIEW
        JNZ BOOK1
TOCALL: STC VIEW,#0
        STC BARS,#0
        CALL DRAW
        JMP LIVE
; ---- Call: the phone book
DOBOOK: LDA CONN
        XOR #2
        JNZ BOOK
        CALL BYHAND9
        JMP BOOK
; ---- Call: an address
DODIAL: LDA CONN
        JNZ INCAL1
        STC VIEW,#1
        SAYS Q_DIAL
        CALL PROMPT
        JZ  BACK
        STC X,#0                ; what was typed is read as a line of the phone book is. So "utf8 pi.local:23" may be typed too
DODIA1: LML X,#>INP
        LDA M+
        LML X,#>LINEB
        STA M+
        STA T
        INC X
        LDA T
        JNZ DODIA1
        CALL ITEM/ITEM3
        JMP DIAL
INCAL1: STC VIEW,#1
        JMP INCALL
; ---- Call: hang up
DOHANG: LDA CONN
        XOR #1
        JNZ BACK
        SAYS M_HANG
        CALL DRAW
        CALL MDHANG
        STC CONN,#0
        STC SDWHY,#5
        CALL CAPEND
        SAYS M_ENDED1
        JMP BOOK
; ---- Screen: draw it all anew. The terminal may have been switched off and on, or it may be another one now
DOANEW: CALL ANEW
        JMP BACK
; ---- Screen: which letters has our terminal?
DOSET:  SAYS Q_SET
        STC DRAWN,#0
        CALL NEXTK
        CALL UPPER
        STA CH
        XOR #'P'
        JZ  DOSET2
        XOR #'P'^'C'
        JZ  DOSET1
        XOR #'C'^'U'
        JNZ DOSET9
        LDA #2
        JMP DOSET2
DOSET1: LDA #1
DOSET2: STA T
        LDA OURS                ; (away from CP437: ESC G is the way back)
        XOR #1
        JNZ DOSET3
        LDA #27
        CALL TTY
        LDA #'G'
        CALL TTY
DOSET3: LDA T
        STA OURS
        CALL ANEW
        STC SDWHY,#2
        JMP SETPUT
DOSET9: SAYS M_HELP
        JMP BACK
; ---- Modem: talk to it by hand. And what it is set to: then the question is typed for you
DOINFO: LDA #1
        JMP BYHAND
DOHAND: LDA #0
BYHAND: STA NEWCS               ; (that cell is free now)
        LDA CONN
        JNZ INCAL1
        LDA MODEM
        XOR #2
        JNZ NOMOD
        STC MDLIM,#TENTHS-5
        LDA #<T_ATE1            ; (now it has to send back what is typed)
        CALL MDCMD
        STC CONN,#2
        STC TELN,#0
        STC VIEW,#0
        CALL VTINIT
        STC CSET,#1
        CALL WIPE
        STC PL,#<M_HAND,#>M_HAND
        CALL WRITE
        LDA NEWCS
        JZ  LIVE
        STC MDP,#<T_ATI,#>T_ATI
        CALL MDSAY
        JMP LIVE
NOMOD:  CALL HELLO              ; (and if it is there now, the line says what the keys do, and one can ask again)
        JMP BOOK1
        LOOSE
BYHAND9: CALL MDHANG            ; (somebody may have called by hand)
        STC MDLIM,#TENTHS-5
        CALL MDSETS             ; (and all that we need is set again, whatever was typed)
        STC CONN,#0
        RET BYHAND9

        INCLUDE ../../shared/modem.asm
        INCLUDE vt.asm
        INCLUDE screen.asm
        INCLUDE list.asm
        MACRO XMKEEP            ; (xmodem.asm asks for these two)
        CALL KEEPIT
        ENDM
        MACRO XMDIGIT
        CALL DIGITS3
        ENDM
        INCLUDE files.asm
        INCLUDE ../../shared/sd.asm
