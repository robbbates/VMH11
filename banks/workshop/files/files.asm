; ============================================================
;  FILES: a file manager for the SD card, for a ROM bank of its own.
;  It lists the card, takes files from a PC over the serial line and sends them back.
;
;       F BAS           go to the folder BAS. The prompt always says which folder you are in. F alone: what folders there are
;       L               list the folder's files
;       R NAME          receive a file by XMODEM, and keep it as NAME
;       R               receive any number of files by YMODEM: the PC says what they are called
;       S NAME          send a file by XMODEM
;       D NAME          delete a file
;
;  A name with an ending that has a folder of its own, as GAME.BAS has, is looked for and kept there, wherever you are. Any other
;  name is one of the folder that you are in.
;
;  XMODEM in short. The file goes in blocks of 128 bytes, or of 1,024. A block is
;
;       SOH (128) or STX (1,024),  its number,  255 less its number,  the bytes,  two of CRC
;
;  The receiver starts it, by sending C ("send me blocks with a CRC") every three seconds. It
;  answers each block: ACK, good, go on. NAK, bad, send that one again. After the last block the
;  sender sends EOT. CAN from either side stops it all.
;
;  A block is always full, so the last one is filled up with Ctrl-Z. XMODEM does not say how long
;  the file really is. YMODEM is the same but for one block more before the file, number 0,
;  with its name and its length in it. And after the last file comes one with no name.
;
;  A file is written to a free place on the card, and gets its name only when all of it is
;  there. So a transfer that breaks off leaves an older file of that name as it was.
;
;  In this ROM X, S and B are pointers, each of two cells with the low half first.
; ============================================================

; ---- page $FE: cells. The first 16 are the registers: 0 to 7 for values, 8 to 15 for pointers
CRCL    = $00           ; the CRC of a block
CRCH    = $01
SDT     = $02           ; a byte on its way somewhere
SDS     = $03           ; the card: the byte going out and coming in,
SDB     = $04           ;   and the count of its bits
CNTL    = $05           ; counts the bytes of a block, up to 0
CNTH    = $06
CH      = $07           ; the byte that TX sends
XL      = $08           ; X: where in memory the card's bytes go to or come from
XH      = $09
SL      = $0A           ; S: where in SBUF the file has got to
SH      = $0B
BL      = $0C           ; B: a place in BBUF
BH      = $0D
TP      = $0E           ; a text, or a digit's place
SDP     = $0F           ; the card: a pointer along its command
; ---- the rest are plain cells
C0      = $10           ; C0 to C5: the card's command
C1      = $11
C2      = $12
C3      = $13
C4      = $14
C5      = $15
SDPRE   = C0+216        ; (C0 less 40, as a byte)
SDSEL   = $16
SDTO    = $17           ; (two)
SDIDLE  = $19
SDN     = $1A           ; (two)
SDW     = $1C
SDNB    = $1D
SDQ     = $1E
SDJ     = $1F
SLOT    = $20
DOFF    = $21
DSEC    = $22
FSLOT   = $23           ; the entry that the file being received will have
SEC     = $24           ; which sector of the file is in SBUF
WRAP    = $25           ; 1 when all 256 sectors have been filled
NEED    = $26           ; sending: SBUF has to be read again before the next block
ENDL    = $27           ; receiving: SL, SH, SEC and WRAP as they were just after the last byte that
ENDH    = $28           ;   was not Ctrl-Z
ENDSEC  = $29
ENDW    = $2A
L0      = $2B           ; a file's length
L1      = $2C
L2      = $2D
N0      = $2E           ; a number to print, or one that is being read
N1      = $2F
N2      = $30
REM     = $31           ; what is left when it is divided by 10
KNOWN   = $32           ; YMODEM said how long the file is
BATCH   = $33           ; the names come from the PC
HEAD    = $34           ; this file had a block 0
BLK     = $35           ; the number of the next block
BNO     = $36           ; the number that came, and what came after it
BNC     = $37
KBLOCK  = $38           ; this block has 1,024 bytes
ASK     = $39           ; what to send to be sent a block: C, or NAK once they are coming
TRIES   = $3A
CRCMODE = $3B           ; sending: the other side wants a CRC, and not a plain sum
SUM     = $3C
PHASE   = $3D           ; what waits for a byte: 0 receiving, 1 to 3 sending (see TIMEOUT)
T0      = $3E           ; the clock of a wait
T1      = $3F
T2      = $40
LIMIT   = $41           ; how long RX waits
BUSY    = $42           ; a transfer is under way: the PC has to be told if it is given up
MSG     = $43
LEN     = $44           ; how long the typed line is
CNTB    = $45           ; counts the bits of a byte in the CRC
KEEP    = $46
ACROSS  = $47           ; L: how many more names this line takes,
DOWN    = $48           ;   how many more lines this screen takes,
WIDTH   = $49           ;   and the room that a length has, counted up to 0
HERE_   = $4A           ; the folder that you are in
FOLDER  = $4B           ; the one that this command is about
FI      = $4C           ; places in FOLDT, and in a name: see folder-of.asm
FE      = $4D
FP      = $4E
FQ      = $4F
        RETURNS $50,$6F
DIGITS  = $80           ; the digits of a number, up from here

; ---- the UART
RBR     = $F8
DLM     = $F9
FCR     = $FA
LCR     = $FB
MCR     = $FC
LSR     = $FD
MSR     = $FE

; ---- memory
TXT     = $0200         ; what this ROM says
LINE    = $0300         ; the line that was typed
SDNAME  = $0310         ; the name out of it, and a 0 as its 13th byte
PARK    = 7             ; a page where PUT leaves the high half of a pointer
SBUF    = $0400         ; a sector of the file, and its two bytes of checksum
SDBUF   = $0800         ; a sector of the directory, and its two
FOLDT   = $0C00         ; the folders' names
BBUF    = $1000         ; a block, and its CRC

SOH     = 1
STX     = 2
CTRLC   = 3
EOT     = 4
ACK     = 6
NAK     = 21
CAN     = 24
CTRLZ   = 26
TENTHS  = 256           ; a wait of n tenths of a second is TENTHS-n

        INCLUDE ../../shared/folders.asm

; ---- macros
        MACRO GET               ; A = the byte that a pointer points at: GET X's low half
        LDA \1+
        LMP
        LDA M+
        ENDM
        MACRO PUT               ; store SDT where a pointer points: PUT low half,high half
        LDA \2                  ;   A cannot hold the page and the byte at once. So the page is first
        LML \1,#PARK            ;   left in page PARK, where LMH M+ can fetch it
        STA M+
        LDA SDT
        LML \1,#PARK
        LMH M+
        STA M+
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
        FOLDERS
        LDM HERE_
        STI #F_TXT              ; (as the editor starts)
        AT   TXT                ; (together they are 252 characters, and there is room for 256: PRINT stays in this page)
M_HI    = HERE
        TEXT "\r\nVMH11 FILES\r\n"
M_HELP  = HERE
        TEXT "F [BAS] folder  L list  R [name] receive  S name send  D name delete\r\n\0"
M_MORE  = HERE
        TEXT "-- more, or Esc --\0"
M_ASK   = HERE
        TEXT "> \0"
M_NC    = HERE
        TEXT "No card\0"
M_OLD   = HERE
        TEXT "Card too old\0"
M_FAIL  = HERE
        TEXT "Card error\0"
M_NOT   = HERE
        TEXT "Not formatted\0"
M_FULL  = HERE
        TEXT "Card full\0"
M_NOF   = HERE
        TEXT "Not found\0"
M_BIG   = HERE
        TEXT "Too big\0"
M_LOST  = HERE
        TEXT "Gave up\0"
M_STOP  = HERE
        TEXT "Stopped\0"
M_NAME  = HERE
        TEXT "Needs a name\0"
M_GO    = HERE
        TEXT "Start it on the PC (Ctrl-C stops)\r\n\0"
M_DONE  = HERE
        TEXT "Done\0"
        LDA #<M_HI
        CALL PRINT

; ============================================================
;  The line, and what it asks for
; ============================================================
MAIN:   LDM BUSY
        STI #0
        CALL CRLF
        LDA HERE_
        STA FOLDER
        CALL FOLDAT
        CALL FNAME              ; the folder's name
        LDA #<M_ASK
        CALL PRINT
        LDM LEN
        STI #0
LINE1:  LDA LSR
        AND #1
        JZ  LINE1
        LDA RBR
        STA CH
        XOR #13
        JZ  LINE4
        LDA CH
        XOR #8
        JZ  LINE3
        LDA CH
        XOR #127
        JZ  LINE3
        LDA CH
        CALL UPPER
        SUB #' '
        JC  LINE1               ; (other control characters do nothing)
        LDA LEN
        XOR #14                 ; a command, a space, and a name of 12
        JZ  LINE1
        CALL TX/TXCH
        LDA CH
        LML LEN,#>LINE
        STA M+
        INC LEN
        JMP LINE1
LINE3:  LDA LEN                 ; backspace
        JZ  LINE1
        DEC LEN
        LDA #8
        CALL TX
        LDA #' '
        CALL TX
        LDA #8
        CALL TX,LINE1
LINE4:  LML LEN,#>LINE          ; three zeros after it: an empty line has no command, and a command
        STI #0                  ;   alone has no name
        STI #0
        STI #0
        CALL CRLF
        LML #2,#>LINE           ; the name goes to where the card's routines look for one, with a 0 as
        CALL NAME               ;   its 13th byte
        LML #0,#>LINE
        LDA M+
        STA CH
        JZ  MAIN
        XOR #'F'
        JZ  GOTO
        LDA CH
        XOR #'L'
        JZ  LIST
        CALL FOLDOF             ; the three others are about a file: is its folder another one?
        LDA CH
        XOR #'R'
        JZ  RECV
        LDA CH
        XOR #'S'
        JZ  SEND
        LDA CH
        XOR #'D'
        JZ  DELETE
        LDA #<M_HELP
SAY:    CALL PRINT,MAIN

; ---- the name at LINE+2 goes to SDNAME. (Both are in page >LINE)
NAME:   LDM BL
        STI #2
        STI #>LINE
        LDM XL
        STI #<SDNAME
        STI #>SDNAME
NAME1:  GET BL
        STA SDT
        PUT XL,XH
        INC BL
        INC XL
        XOR #<SDNAME+12
        JNZ NAME1
        LML #<SDNAME+12,#>SDNAME
        STI #0
        RET NAME

; ---- F: go to the folder that was named, or say what they are called
GOTO:   LML #<SDNAME,#>SDNAME
        LDA M+
        JZ  GOTO2
        LDM FOLDER
        STI #$FF                ; (no folder has this number)
        LDM FE
        STI #<SDNAME
        LDM FI
        STI #<FOLDT
        CALL FOLDOF/FOLDIS
        LDA FOLDER
        XOR #$FF
        JZ  NOFILE
        LDA FOLDER
        STA HERE_
        JMP MAIN
GOTO2:  LDM FI
        STI #<FOLDT
GOTO3:  CALL FNAME
        LDA #' '
        CALL TX
        LDA #5
        ADDS FI
        XOR #<FOLDTN
        JNZ GOTO3
        JMP MAIN
; ---- print the folder's name that is at FI
FNAME:  LDA FI
        STA FP
FNAME1: LML FP,#>FOLDT
        LDA M+
        JZ  FNAME2
        CALL TX
        INC FP
        JMP FNAME1
FNAME2: RET FNAME

; ---- D
DELETE: CALL FIND
        LML DOFF,#>SDBUF
        STI #0                  ; an entry that starts with a 0 is free
        LDA #7
        CALL SDDIO,DONE
; ---- the file with the name that was typed: SLOT, DSEC and DOFF say where, or it is not there
FIND:   LML #<SDNAME,#>SDNAME
        LDA M+
        JZ  NONAME              ; (a name that is no name would be found: a free entry has that)
        CALL SDMNT
        LDM SDNB
        STI #<SDNAME
        CALL SDFND
        JNZ NOFILE
        RET FIND
NOFILE: LDA #<M_NOF
        JMP GIVEUP

; ---- L: the names of the folder's files and their lengths, three on a line, 26 characters for each. After 22 lines it waits for a key
LIST:   CALL SDMNT
        LDM ACROSS
        STI #3
        STI #22                 ; (DOWN)
LIST1:  LML DOFF,#>SDBUF
        LDA M+
        JZ  LIST5      ; an entry that starts with a 0 is free
        LDA DOFF
        STA BL
        LDM BH
        STI #>SDBUF
        LDM CNTL                ; the name's place is 14 wide,
        STI #TENTHS-14
        LDM WIDTH               ;   and the length's 12
        STI #TENTHS-12
; ---- the name, and spaces up to 14
LIST2:  GET BL
        JZ  LIST3
        CALL TX
        INC BL
        INC CNTL
        JMP LIST2
LIST3:  LDA #' '
        CALL TX
        INC CNTL
        JNZ LIST3
        CALL LENGTH
LIST4:  LDM REM                 ; print N, divided by 10 again and again: the digits come last first
        STI #0
        LDM CNTL
        STI #TENTHS-24
LIST4A: LDA N0                  ; N and REM move left, a bit at a time,
        ADDS N0
        LDA N1
        ADCS N1
        LDA N2
        ADCS N2
        LDA REM
        ADCS REM
        SUB #10                 ;   and where 10 goes into REM, a 1 goes into N
        JC  LIST4B
        STA REM
        INC N0
LIST4B: INC CNTL
        JNZ LIST4A
        LDA REM
        ADD #'0'
        PUSH TP
        LDA N0
        OR  N1
        OR  N2
        JNZ LIST4
LIST4C: POP TP
        CALL TX
        INC WIDTH
        LDA TP
        XOR #DIGITS
        JNZ LIST4C
; ---- on this line, on the next, or on the next screen?
        DEC ACROSS
        JZ  LIST7
LIST6:  LDA #' '                ; on this one: spaces up to 26
        CALL TX
        INC WIDTH
        JNZ LIST6
        JMP LIST5
LIST7:  CALL CRLF
        LDM ACROSS
        STI #3
        DEC DOWN
        JNZ LIST5
        LDM DOWN
        STI #22
        LDA #<M_MORE            ; the screen is full
        CALL PRINT
LIST8:  LDA LSR
        AND #1
        JZ  LIST8
        LDA RBR
        STA KEEP
        LDM CNTL                ; the question goes away again: over it go 18 spaces
        STI #TENTHS-18
        LDA #13
        CALL TX
LIST9:  LDA #' '
        CALL TX
        INC CNTL
        JNZ LIST9
        LDA #13
        CALL TX
        LDA KEEP
        XOR #27
        JZ  MAIN
        XOR #24                 ; Ctrl-C ends it too: 3 is 24 now, by the XOR above
        JZ  MAIN
LIST5:  CALL SDNXT
        JNZ LIST1
        LDA ACROSS              ; a line that is not full is ended
        XOR #3
        JZ  MAIN
        CALL CRLF,MAIN
; N = the length in the entry that DOFF points at. TP is set to the first digit's place
LENGTH: LDA DOFF
        ADD #13
        LML A,#>SDBUF
        LDA M+
        STA CH
        LDA DOFF
        ADD #14
        LML A,#>SDBUF
        LDA M+
        STA N1
        LDA DOFF
        ADD #15
        LML A,#>SDBUF
        LDA M+
        STA N2
        LDA CH
        STA N0
        LDM TP
        STI #DIGITS
        RET LENGTH

; ============================================================
;  R: receive
; ============================================================
RECV:   LDM PHASE
        STI #0
        LDM BATCH
        STI #0
        LML #<SDNAME,#>SDNAME
        LDA M+
        JNZ RECV1
        INC BATCH               ; no name was typed: they come from the PC
RECV1:  CALL SDMNT
        LDA #<M_GO
        CALL PRINT
; ---- one file
RFILE:  LDA BATCH
        JNZ RFILE1              ; (its name is still to come, and with it its folder: see HEAD5)
        CALL PLACEF
RFILE1: CALL START
        LDM BUSY
        STI #1
        LDM KNOWN
        STI #0
        LDM HEAD
        STI #0
        LDM ENDL
        STI #<SBUF
        STI #>SBUF
        STI #0
        STI #0
        LDM ASK
        STI #'C'
ASKED:  LDA ASK                 ; ask for a block, and wait three seconds for its first byte
        CALL TX
NEXT:   LDM LIMIT
        STI #TENTHS-30
NEXT1:  CALL RX
        STA CH
        XOR #SOH
        JZ  BLOCK
        LDA CH
        XOR #STX
        JZ  BLOCK1K
        LDA CH
        XOR #EOT
        JZ  ENDED
        LDA CH
        XOR #CAN
        JZ  STOPPED
        LDA CH
        XOR #CTRLC
        JNZ NEXT1               ; anything else is noise
STOPPED:
        LDA #<M_STOP
        JMP GIVEUP
; ---- a block. It is taken in whole before it is looked at
BLOCK1K:
        LDA #1
BLOCK:  STA KBLOCK              ; (A is 0 for a short one)
        LDM LIMIT
        STI #TENTHS-10          ; from here on a second without a byte is a fault
        CALL RX
        STA BNO
        CALL RX
        STA BNC
        CALL AIM
BLOCK2: CALL RXPUT
        INC CNTL
        JNZ BLOCK2
        INC CNTH
        JNZ BLOCK2
        CALL RXPUT              ; the CRC, after the bytes
        CALL RXPUT
        LDA BNO                 ; is it a good one?
        XOR BNC
        XOR #$FF
        JNZ BAD
        CALL AIM
BLOCK3: GET BL
        CALL CRC
        INC BL
        JNZ BLOCK4
        INC BH
BLOCK4: INC CNTL
        JNZ BLOCK3
        INC CNTH
        JNZ BLOCK3
        GET BL                  ; B is on the CRC that came, high half first
        XOR CRCH
        JNZ BAD
        INC BL                  ; (the CRC is never at the end of a page)
        LMP
        LDA M+
        XOR CRCL
        JNZ BAD
        LDA BNO                 ; is it the one that is wanted?
        XOR BLK
        JZ  STORE
        LDA BLK
        SUB #1
        XOR BNO
        JNZ LOST                ; one is missing, and nothing can bring it back
        LDA BNO                 ; It is the last one again, whose ACK was lost on the way: say it once
        OR  HEAD                ;   more. Unless it is number 0 and there was none yet
        JZ  HEADER
GOOD:   LDM TRIES
        STI #0
        LDA #ACK
        CALL TX,NEXT
BAD:    CALL QUIET
AGAIN:  INC TRIES               ; ask again, 20 times at the most: a minute at the start
        XOR #20
        JNZ ASKED
LOST:   LDA #<M_LOST
        JMP GIVEUP
FULL:   LDA #<M_FULL
        JMP GIVEUP
TOOBIG: LDA #<M_BIG
        JMP GIVEUP

; ---- the block's bytes go on into SBUF, and from there to the card whenever it is full
STORE:  LDA BATCH
        JZ  STORE0
        LDA HEAD
        JZ  NONAME              ; an XMODEM file, and nobody said what it is called
STORE0: LDA WRAP
        JNZ TOOBIG
        CALL AIM
STORE1: GET BL
        STA SDT
        PUT SL,SH
        INC SL
        JNZ STORE2
        INC SH
        XOR #>SBUF+512
        JNZ STORE2
        LDA #7
        CALL SECTOR
        LDM SL
        STI #<SBUF
        STI #>SBUF
        INC SEC
        JNZ STORE2
        INC WRAP
STORE2: LDA SDT                 ; (a sector's last byte is in SBUF still, and SDT is not: see SECTOR)
        XOR #CTRLZ
        JZ  STORE3
        LDA SL                  ; so far the file may end here
        STA ENDL
        LDA SH
        STA ENDH
        LDA SEC
        STA ENDSEC
        LDA WRAP
        STA ENDW
STORE3: INC BL
        JNZ STORE4
        INC BH
STORE4: INC CNTL
        JNZ STORE1
        INC CNTH
        JNZ STORE1
        INC BLK
        LDM ASK
        STI #NAK
        JMP GOOD
NONAME: LDA #<M_NAME
        JMP GIVEUP

; ---- a file that is received gets an entry that is free: one whose name is no name
PLACEF: CALL SDMNT/SDDIR
        LDM SDNB
        STI #<SDNAME+12
        CALL SDFND
        JNZ FULL
        LDA SLOT
        STA FSLOT
        RET PLACEF

; ---- block 0: a name, a 0, and the length in digits
HEADER: CALL AIM
        GET BL
        JZ  LASTFILE            ; no name: there are no more files
        LDM XL
        STI #<SDNAME
        STI #>SDNAME
HEAD1:  GET BL
        CALL UPPER
        STA SDT
        LDA XL                  ; 12 characters at the most, and only if none was typed
        XOR #<SDNAME+12
        JZ  HEAD2
        LDA BATCH
        JZ  HEAD2
        PUT XL,XH
        INC XL
HEAD2:  INC BL
        LDA SDT
        JNZ HEAD1
        LDM L0
        STI #0
        STI #0
        STI #0
HEAD3:  GET BL                  ; L = 10 L + the digit
        SUB #'0'
        JC  HEAD5
        STA N0
        SUB #10
        JNC HEAD5
        LDM N1
        STI #0
        STI #0
        LDM CNTL
        STI #TENTHS-10
HEAD4:  LDA L0
        ADDS N0
        LDA L1
        ADCS N1
        LDA L2
        ADCS N2
        INC CNTL
        JNZ HEAD4
        LDA N0
        STA L0
        LDA N1
        STA L1
        LDA N2
        STA L2
        INC BL
        LDM KNOWN
        STI #1
        JMP HEAD3
HEAD5:  INC HEAD
        LDA BATCH
        JZ  HEAD6
        LDA HERE_               ; now its name is known, and so its folder
        STA FOLDER
        CALL FOLDOF
        LDA FOLDER
        STA C2
        CALL PLACEF
HEAD6:
        LDM TRIES
        STI #0
        LDA #ACK                ; and now the file itself
        CALL TX,ASKED
LASTFILE:
        LDA #ACK
        CALL TX,DONE

; ---- EOT: the file is all here. Give it its end, its length and its name, and only then say ACK
ENDED:  LDA SH                  ; what is left in SBUF
        XOR #>SBUF
        OR  SL
        JZ  ENDED1
        LDA #7
        CALL SECTOR
ENDED1: LDA KNOWN
        JNZ ENDED2
        LDA ENDL                ; the length, from where the last byte that was not Ctrl-Z went:
        STA L0                  ;   512 for each sector before it, and its place in SBUF
        LDA ENDH
        SHR A                   ;   (the carry is 1 in the second half of SBUF)
        LDA ENDSEC
        ADC A
        STA L1
        LDA ENDW
        ADC A
        STA L2
ENDED2: LDA L2                  ; a 0 goes after the last byte: read that sector, and write it again
        SHR A
        JNZ ENDED3              ; (a file of all 128K has no room for one)
        LDA L1
        SHR A
        STA SEC
        LDA #0
        CALL SECTOR
        LDA L1
        AND #1
        ADD #>SBUF
        LML L0,#0
        LMH A
        STI #0
        LDA #7
        CALL SECTOR
ENDED3: CALL SDMNT/SDDIR        ; the older file of that name goes
        LDM SDNB
        STI #<SDNAME
        CALL SDFND
        JNZ ENDED4
        LML DOFF,#>SDBUF
        STI #0
        LDA #7
        CALL SDDIO
ENDED4: LDA FSLOT               ; entry n is in sector n / 16, at 16 times what is left
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        STA DSEC
        LDA FSLOT
        ADD A
        ADD A
        ADD A
        ADD A
        STA DOFF
        CALL SDDIO/SDDRD
        LDA DOFF
        STA XL
        LDM XH
        STI #>SDBUF
        LDM BL
        STI #<SDNAME
        STI #>SDNAME
ENDED5: GET BL                  ; its name, and all 13 bytes of it
        STA SDT
        PUT XL,XH
        INC XL
        INC BL
        XOR #<SDNAME+13
        JNZ ENDED5
        LDA L0
        STA SDT
        PUT XL,XH
        INC XL
        LDA L1
        STA SDT
        PUT XL,XH
        INC XL
        LDA L2
        STA SDT
        PUT XL,XH
        LDA #7
        CALL SDDIO
        LDA #ACK
        CALL TX
        LDM BATCH               ; YMODEM: there may be more, and they have names of their own
        STI #1
        LDA HEAD
        JNZ RFILE
DONE:   LDA #<M_DONE
        JMP GIVEUP1

; ============================================================
;  S: send
; ============================================================
SEND:   CALL FIND
        LDA SLOT
        STA FSLOT
        CALL LENGTH             ; N counts down what is still to send
        CALL START
        LDA #<M_GO
        CALL PRINT
        INC BUSY
        LDM PHASE
        STI #1
SEND1:  LDM LIMIT               ; the other side starts it, and says what it wants
        STI #TENTHS-30
SEND2:  CALL RX
        STA CH
        XOR #CTRLC
        JZ  STOPPED
        LDA CH
        XOR #CAN
        JZ  STOPPED
        LDM CRCMODE
        STI #0
        LDA CH
        XOR #NAK
        JZ  FILL
        INC CRCMODE
        LDA CH
        XOR #'C'
        JNZ SEND2
; ---- the next 128 bytes of the file go into BBUF. Four of those are a sector
FILL:   LDM TRIES
        STI #0
        LDA N0
        OR  N1
        OR  N2
        JZ  SENDEOT
        LDA NEED
        JZ  FILL1
        LDA #0
        CALL SECTOR
        INC SEC
        LDM NEED
        STI #0
        LDM SL
        STI #<SBUF
        STI #>SBUF
FILL1:  LDM KBLOCK
        STI #0
        CALL AIM
FILL2:  LDM SDT
        STI #CTRLZ              ; past the end: Ctrl-Z
        LDA N0
        OR  N1
        OR  N2
        JZ  FILL3
        GET SL
        STA SDT
        INC SL
        JNZ FILL2A
        INC SH
        XOR #>SBUF+512
        JNZ FILL2A
        INC NEED
FILL2A: LDA N0                  ; N = N - 1
        SUB #1
        STA N0
        LDA N1
        SBB #0
        STA N1
        LDA N2
        SBB #0
        STA N2
FILL3:  PUT BL,BH
        INC BL
        INC CNTL
        JNZ FILL2
; ---- send it, or send it again
SENDB:  LDM PHASE
        STI #2
        CALL AIM
        LDA #SOH
        CALL TX
        LDA BLK
        CALL TX
        LDA BLK
        XOR #$FF
        CALL TX
SENDB1: GET BL
        CALL TX
        LDA CH
        ADDS SUM
        LDA CH
        CALL CRC
        INC BL
        INC CNTL
        JNZ SENDB1
        LDA CRCMODE
        JNZ SENDB2
        LDA SUM
        CALL TX,SENDB3
SENDB2: LDA CRCH
        CALL TX
        LDA CRCL
        CALL TX
SENDB3: LDM LIMIT               ; and what did it say?
        STI #TENTHS-100
SENDB4: CALL RX
        STA CH
        XOR #ACK
        JZ  SENT
        LDA CH
        XOR #CAN
        JZ  STOPPED
        LDA CH
        XOR #NAK
        JNZ SENDB4
RESEND: INC TRIES
        XOR #20
        JZ  LOST
        LDA PHASE               ; what was it that did not get through?
        SUB #2
        JC  SEND1               ; 1: nothing yet
        JZ  SENDB               ; 2: a block
SENDEOT:
        LDM PHASE               ; 3: the end
        STI #3
        LDA #EOT
        CALL TX,SENDB3
SENT:   INC BLK
        LDA PHASE
        XOR #2
        JZ  FILL
        JMP DONE

; ============================================================
;  The pieces of both
; ============================================================
; ---- before a file: an empty SBUF, and block 1
START:  LDM SL
        STI #<SBUF
        STI #>SBUF
        LDM SEC
        STI #0
        STI #0                  ; (WRAP)
        STI #1                  ; (NEED)
        LDM BLK
        STI #1
        LDM TRIES
        STI #0
        RET START
; ---- before a block: B is at its first byte, CNT counts them, and there is no CRC and no sum yet
AIM:    LDM BL
        STI #<BBUF
        STI #>BBUF
        LDM CRCL
        STI #0
        STI #0
        LDM SUM
        STI #0
        LDM CNTL
        STI #$80                ; $FF80 is 128 short of 0
        STI #$FF
        LDA KBLOCK
        JZ  AIM1
        LDM CNTL
        STI #0                  ; and $FC00 is 1,024
        STI #$FC
AIM1:   RET AIM
; ---- the byte in A goes into the CRC: the divisor is $11021, highest bit first
CRC:    XORS CRCH
        LDM CNTB
        STI #TENTHS-8
CRC1:   LDA CRCL
        ADDS CRCL
        LDA CRCH
        ADCS CRCH
        JNC CRC2
        LDA #$21
        XORS CRCL
        LDA #$10
        XORS CRCH
CRC2:   INC CNTB
        JNZ CRC1
        RET CRC
; ---- sector SEC of the file FSLOT: A = 0 to read it into SBUF, 7 to write it from there
SECTOR: STA SDW
        LDA SDT                 ; (the card's routines use SDT)
        STA KEEP
        LDA FSLOT
        STA C3
        LDA SEC
        STA C4
        LDM XL
        STI #<SBUF
        STI #>SBUF
        LDA SDW
        CALL SDIO
        LDA KEEP
        STA SDT
        RET SECTOR
; ---- wait for a byte, as long as LIMIT says
RX:     LDA LIMIT
        STA T2
RX1:    LDA LSR
        AND #1
        JNZ RX2
        INC T0                  ; 65,536 times round is a tenth of a second
        JNZ RX1
        INC T1
        JNZ RX1
        INC T2
        JNZ RX1
        LDA PHASE               ; none came. Who was waiting?
        JZ  AGAIN
        JMP RESEND
RX2:    LDA RBR
        RET RX
; ---- the same, and it goes where B points, and B moves on
RXPUT:  CALL RX
        STA SDT
        PUT BL,BH
        INC BL
        JNZ RXPUT1
        INC BH
RXPUT1: RET RXPUT
; ---- drop what comes, until nothing has for a tenth of a second
QUIET:  LDM T0
        STI #0
        STI #0
QUIET1: LDA LSR
        AND #1
        JNZ QUIET2
        INC T0
        JNZ QUIET1
        INC T1
        JNZ QUIET1
        RET QUIET
QUIET2: LDA RBR
        JMP QUIET
; ---- a transfer is over, well or badly. A = what to say about it. If it is badly, and one was under
;      way, CAN tells the PC. Then a second for its program to end, or it would take the words
GIVEUP: STA MSG
        LDA BUSY
        JZ  GIVEUP3
        CALL QUIET
        LDA #CAN
        CALL TX
        LDA #CAN
        CALL TX
        LDA #CAN
        CALL TX
        JMP GIVEUP2
GIVEUP1:
        STA MSG
        LDA BUSY
        JZ  GIVEUP3
GIVEUP2:
        LDM T2
        STI #TENTHS-10
GIVE1:  CALL QUIET
        INC T2
        JNZ GIVE1
GIVEUP3:
        LDA MSG
        JMP SAY
; ---- what the card's routines find wrong
SDNC:   LDA #<M_NC
        JMP GIVEUP
SDOLD:  LDA #<M_OLD
        JMP GIVEUP
SDFAIL: LDA #<M_FAIL
        JMP GIVEUP
SDNOT:  LDA #<M_NOT
        JMP GIVEUP

; ---- X moves on
XON:    INC XL
        JNZ XON1
        INC XH
XON1:   RET XON
; ---- send the byte in A. TX/TXCH: the one in CH
TX:     STA CH
TXCH:   LDA LSR
        AND #$20
        JZ  TXCH
        LDA CH
        STA RBR
        RET TX
; ---- send the text at A, in page TXT
PRINT:  STA TP
PRINT1: LML TP,#>TXT
        LDA M+
        JZ  PRINT2
        CALL TX
        INC TP
        JMP PRINT1
PRINT2: RET PRINT
CRLF:   LDA #13
        CALL TX
        LDA #10
        CALL TX
        RET CRLF
; ---- a small letter in A becomes a capital. CH has it too
UPPER:  STA CH
        SUB #'a'
        JC  UPPER1
        SUB #26
        JNC UPPER1
        LDA CH
        SUB #32
        STA CH
UPPER1: LDA CH
        RET UPPER

; ============================================================
;  The card
; ============================================================
        MACRO SDGET             ; what the card's routines ask of this ROM: the next byte to write
        GET XL                  ;   is the one at X,
        JMP \1
        ENDM
        MACRO SDPUT             ;   a byte that was read goes there too,
        PUT XL,XH
        ENDM
        MACRO SDSTEP            ;   and X moves on after either
        CALL XON
        ENDM
        MACRO SDPTR             ;   X is aimed by whoever asks for a sector,
        ENDM
        MACRO SDDPTR            ;   and for a sector of the directory it is aimed at SDBUF
        LDM XL
        STI #<SDBUF
        STI #>SDBUF
        ENDM
        MACRO SDFOLDER
        LDA FOLDER
        STA C2
        ENDM
        INCLUDE ../../shared/sd.asm
        INCLUDE ../../shared/folder-of.asm
