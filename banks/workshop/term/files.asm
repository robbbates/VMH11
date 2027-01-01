; ============================================================
;  Files: the menu File, and looking back.
;
;       C  capture: what goes by on the other side's screen is written to the card, as a text
;       R  receive a file by XMODEM or YMODEM, and S send one
;       W  get a file from the web: the modem fetches it
;
;  The receiver itself is banks/shared/xmodem.asm, the same as the file manager's. Here is what it asks for, and the other direction.
;
;  During a transfer our terminal shows the other side's screen as it was, and the bottom line counts. The transfer's cells are in part the same as those of an order
;  that has just begun (PAR and so on): so such an order is forgotten. See XEND.
;
;  The card can be written for as long as it likes: the modem waits, and so does everybody behind it. See NOTHING IS LOST in term.asm.
; ============================================================

; ============================================================
;  Look back: the rows that have gone by are still in memory, and LAYROW shows them, LBK rows further up
; ============================================================
DOLOOK: SAYS T_LOOK
        STC VIEW,#2
        STC LBK,#0
DOLOO1: STC CROW,#23,#0         ; (and CCOL)
        STC DRAWN,#0
DOLOO2: CALL NEXTK
        LDA CH
        XOR #$C1                ; up and PgUp,
        JZ  LBUP1
        XOR #$C1^$B5
        JZ  LBUP22
        XOR #$B5^$C2            ;   down and PgDn,
        JZ  LBDN1
        XOR #$C2^$B6
        JZ  LBDN22
        XOR #$B6^$C8            ;   and Home and End
        JZ  LBHOME
        XOR #$C8^$C6
        JZ  LBEND
        LDA CONN                ; any other ends it
        JNZ TOCALL
        SAYS M_HELP
        JMP BOOK
LBUP1:  LDA #1
        JMP LBUP
LBUP22: LDA #22
LBUP:   ADD LBK
        STA T
        LDA BACKN               ; no further than there is something
        SUB T
        JC  LBHOME
        LDA T
        JMP LBSET
LBHOME: LDA BACKN
LBSET:  STA LBK
        JMP DOLOO1
LBDN1:  LDA #1
        JMP LBDN
LBDN22: LDA #22
LBDN:   STA T
        LDA LBK
        SUB T
        JNC LBSET
LBEND:  LDA #0
        JMP LBSET

; ============================================================
;  Capture. Not each letter is written as it comes, but each row when it goes by: see NEWROW. Then everything in it is where it belongs, whatever moved the cursor, and no codes
;  are in it. What a letter costs does not change. A row that is empty is written only if something follows, and several as one, for a page of a BBS may end in twenty of them.
;  The letters are plain ASCII, so that every editor can read them.
;
;  The file's entry is made at the start, with a length of 0, so that no other file can take its place on the card. Its true length goes there at the end
; ============================================================
DOCAPT: LDA CAP
        JNZ DOCAP1
        LDA CONN
        XOR #1
        JNZ NOCALL
        STC VIEW,#0
        SAYS Q_CAP
        CALL PROMPT
        JZ  BACK
        CALL NAMED
        STC SDWHY,#5
        CALL ENTRY
        JNZ CAPFUL
        LDA SLOT
        STA CSLOT
        STC LEN0,#0,#0          ; (and LEN1)
        STI #0
        CALL ENTLEN             ; (there may have been a file of that name, and now it is empty)
        STC CAPL,#<CAPBUF,#>CAPBUF
        STC CSEC,#0
        STC CEMP,#0
        STC CAP,#1
        JMP BACK
DOCAP1: STC SDWHY,#5
        CALL CAPEND
        SAYS M_CAPOF
        JMP SAYANY
CAPFUL: SAYS M_FULL
        JMP SAYANY
NOCALL: SAYS M_NOCAL
; ---- what MSGL says, and "Any key goes on"
SAYANY: STC TAIL,#3
        LDA CONN                ; (during a call, over the call's screen)
        JZ  SAYAN1
        STC VIEW,#0
SAYAN1: STC BARS,#1
        STC DRAWN,#0
        CALL NEXTK
        STC TAIL,#0
        SAYS M_HELP
        LDA VIEW
        JZ  TOCALL
        JMP BOOK                ; (the list is read again: a transfer needs its memory)

; ---- Stop it, if it is on: what is on the screen goes to the file too, and then the file gets its end and its length
        LOOSE
CAPEND: LDA CAP
        JZ  CAPEN9
        CALL SDMNT
        STC ROW,#0
CAPEN1: LDA ROW
        CALL ROWPG
        CALL CAPROW
        INC ROW
        XOR #24
        JNZ CAPEN1
        LDA CAP                 ; (it may have become full with that)
        JZ  CAPEN9
        STC SDT,#0
        PUT CAPL
        CALL CAPSEC
        LDA CAPL                ; the length: 512 for each sector, and the place in this one
        STA LEN0
        LDA CSEC
        ADD A
        STA LEN1
        LDA #0
        ADC A
        STA LEN2
        LDA CAPH
        SUB #>CAPBUF
        ADDS LEN1
        CALL ENTLEN
        STC CAP,#0
CAPEN9: RET CAPEND
; ---- the page A is a row that goes by
        LOOSE
CAPROW: STA CPG
        STA X+1
        STC X,#79               ; where is its last letter?
CAPRO1: GET X
        XOR #' '
        JNZ CAPRO2
        DEC X
        XOR #$FF
        JNZ CAPRO1
        STC CEMP,#1             ; it has none
        RET CAPROW
CAPRO2: LDA X
        STA CEND
        LDA CEMP
        JZ  CAPRO3
        STC CEMP,#0
        CALL CAPNL
CAPRO3: STC CCOLM,#0
CAPRO4: LDA CPG
        STA X+1
        LDA CCOLM
        STA X
        GET X
        STA T
        SUB #32                 ; a letter that is not ASCII: what is most like it
        JC  CAPRO5
        LDA T
        JN  CAPRO5
        XOR #127
        JZ  CAPRO5
        LDA T
        JMP CAPRO6
CAPRO5: LML T,#>AP
        LDA M+
CAPRO6: CALL CAPB
        LDA CCOLM
        XOR CEND
        JZ  CAPRO7
        INC CCOLM
        JMP CAPRO4
CAPRO7: CALL CAPNL
        RET CAPROW
        LOOSE
CAPNL:  LDA #13
        CALL CAPB
        LDA #10
        CALL CAPB
        RET CAPNL
; ---- the byte in A goes to CAPBUF, and that to the card whenever it is full
        LOOSE
CAPB:   STA SDT
        PUT CAPL
        INC CAPL
        JNZ CAPB9
        INC CAPH
        XOR #>CAPBUF+512
        JNZ CAPB9
        CALL CAPSEC
        STC CAPL,#<CAPBUF,#>CAPBUF
        INC CSEC
        JNZ CAPB9
        STC LEN0,#0,#0          ; 128K: no file can have more
        STI #2
        CALL ENTLEN
        STC CAP,#0
CAPB9:  RET CAPB
        LOOSE
CAPSEC: STC SDWHY,#3
        STC C2,#F_TXT           ; (a transfer may have gone to another folder)
        LDA CSLOT
        STA C3
        LDA CSEC
        STA C4
        STC X,#<CAPBUF,#>CAPBUF
        LDA #7
        CALL SDIO
        RET CAPSEC
; ---- the entry CSLOT of the folder TXT gets the length LEN0 to LEN2. Entry n is in sector n / 16, at 16 times what is left, and its length is 13 further on
        LOOSE
ENTLEN: STC C2,#F_TXT
        LDA CSLOT
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        STA DSEC
        LDA CSLOT
        ADD A
        ADD A
        ADD A
        ADD A
        ADD #13
        STA DOFF
        CALL SDDIO/SDDRD
        LDA LEN0
        LML DOFF,#>SDBUF
        STA M+
        INC DOFF
        LDA LEN1
        LML DOFF,#>SDBUF
        STA M+
        INC DOFF
        LDA LEN2
        LML DOFF,#>SDBUF
        STA M+
        LDA #7
        CALL SDDIO
        RET ENTLEN

; ============================================================
;  Receive
; ============================================================
DORECV: LDA CONN
        XOR #1
        JNZ NOCALL
        STC VIEW,#0
        SAYS Q_RECV
        CALL PROMPT
        LDA CH
        XOR #27
        JZ  BACK
        CALL NAMED
        STC BATCH,#0,#0         ; (and HEAD)
        LDA LEN
        JNZ DOREC1
        INC BATCH               ; no name was typed: YMODEM says it
DOREC1: SAYS M_RECV
        CALL XSTART
        CALL SDMNT
        JMP RFILE
        INCLUDE ../../shared/xmodem.asm
DONE:   LDA #<M_DONE
        JMP XEND

; ============================================================
;  Send. YM says by what, and how far it is: 0: XMODEM, blocks of 128. For YMODEM 1: block 0, the name and the length. 2: the file, in blocks of 1,024 as long as it has so many.
;  3: one more block 0, with no name: that was the last file
; ============================================================
DOSEND: LDA CONN
        XOR #1
        JNZ NOCALL
        STC VIEW,#0
        SAYS Q_SEND
        CALL PROMPT
        JZ  BACK
        CALL NAMED
        SAYS Q_XY
        STC DRAWN,#0
        CALL NEXTK
        CALL UPPER
        STA CH
        STC YM,#0
        LDA CH
        XOR #'X'
        JZ  DOSEN1
        XOR #'X'^'Y'
        JNZ BACK
        INC YM
DOSEN1: SAYS M_SEND
        CALL XSTART
        CALL SDMNT
        STC SDNB,#<SDNAME
        CALL SDFND
        JNZ NOFILE
        LDA SLOT
        STA FSLOT
        LDA DOFF                ; N counts down what is still to send
        ADD #13
        LML A,#>SDBUF
        LDA M+
        STA N0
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
        CALL START
        STC BUSY,#1
        CALL QUIET              ; (more than one C may lie there: it has been asking while the name was typed. It asks again)
; ---- the other side starts it, and by what it says it chooses: C for a CRC, NAK for a plain sum
SEND1:  STC PHASE,#1
        STC LIMIT,#TENTHS-100
SEND2:  CALL RX
        STA CH
        XOR #CAN
        JZ  STOPPED
        STC CRCMODE,#0
        LDA CH
        XOR #NAK
        JZ  SEND3
        LDA CH
        XOR #'C'
        JNZ SEND2
        INC CRCMODE
SEND3:  LDA YM
        XOR #1
        JZ  HEADBL
        XOR #1^3
        JNZ FILL
; ---- block 0: 128 zeros, and in front the name, a 0, and the length in digits
HEADBL: STC BLK,#0
        STC KBLOCK,#0
        CALL AIM
        STC SDT,#0
HEADB1: PUT BL
        INC BL
        INC CNTL
        JNZ HEADB1
        LDA YM
        XOR #3
        JZ  SENDB
        STC BL,#<BBUF,#>BBUF
        STC D,#<SDNAME
HEADB2: LML D,#>SDNAME
        LDA M+
        JZ  HEADB3
        STA SDT
        PUT BL
        INC BL
        INC D
        JMP HEADB2
HEADB3: INC BL
        LDA N0
        STA L0
        LDA N1
        STA L1
        LDA N2
        STA L2
        STC D,#16               ; the last digit comes first: they go backwards into MDLINE
HEADB4: CALL DIV10
        DEC D
        LDA REM
        ADD #'0'
        LML D,#>MDLINE
        STA M+
        LDA L0
        OR  L1
        OR  L2
        JNZ HEADB4
HEADB5: LML D,#>MDLINE
        LDA M+
        STA SDT
        PUT BL
        INC BL
        INC D
        XOR #16
        JNZ HEADB5
        JMP SENDB
; ---- the next block of the file goes into BBUF
FILL:   STC TRIES,#0
        LDA N0
        OR  N1
        OR  N2
        JZ  SENDEOT
        STC KBLOCK,#0
        LDA YM
        JZ  FILL1
        LDA N2
        JNZ FILLK
        LDA N1
        SUB #4
        JC  FILL1
FILLK:  INC KBLOCK
FILL1:  CALL AIM
FILL2:  STC SDT,#CTRLZ          ; past the end: Ctrl-Z
        LDA N0
        OR  N1
        OR  N2
        JZ  FILL5
        LDA NEED                ; SBUF is used up: the next sector
        JZ  FILL3
        LDA #0
        CALL SECTOR
        INC SEC
        STC NEED,#0
        STC SL,#<SBUF,#>SBUF
FILL3:  GET SL
        STA SDT
        INC SL
        JNZ FILL4
        INC SH
        XOR #>SBUF+512
        JNZ FILL4
        INC NEED
FILL4:  CALL NDOWN
FILL5:  PUT BL
        INC BL
        JNZ FILL6
        INC BH
FILL6:  INC CNTL
        JNZ FILL2
        INC CNTH
        JNZ FILL2
; ---- send it, or send it again
SENDB:  STC PHASE,#2
        CALL AIM
        LDA #SOH
        ADD KBLOCK              ; (STX is one more)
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
        JNZ SENDB2
        INC BH
SENDB2: INC CNTL
        JNZ SENDB1
        INC CNTH
        JNZ SENDB1
        LDA CRCMODE
        JNZ SENDB3
        LDA SUM
        CALL TX,SENDB4
SENDB3: LDA CRCH
        CALL TX
        LDA CRCL
        CALL TX
SENDB4: STC LIMIT,#TENTHS-100   ; and what does it say?
SENDB5: CALL RX
        STA CH
        XOR #ACK
        JZ  SENT
        LDA CH
        XOR #CAN
        JZ  STOPPED
        LDA CH
        XOR #NAK
        JZ  RESEND
        LDA CH
        XOR #'C'
        JNZ SENDB5
        LDA PHASE               ; a C behind the end of the file: it has it, and asks for the next one. Only its ACK was lost on the way
        XOR #3
        JZ  SENT
        LDA BLK                 ; who asked with a C says "once more" with a C too, until the first block has come
        SUB #2
        JC  RESEND
        JMP SENDB5
RESEND: INC TRIES               ; ten times, and each wait is ten seconds
        XOR #10
        JZ  LOST
        LDA YM                  ; the last, empty block: the file is over there already. If nobody answers three times, the other side has it and is gone, and only its ACK was lost
        XOR #3
        JNZ RESEN1
        LDA TRIES
        XOR #3
        JZ  DONE
RESEN1: LDA PHASE               ; what was it that did not get through?
        XOR #2
        JZ  SENDB               ; a block
        XOR #2^3
        JZ  SENDEOT
        LDA YM                  ; nothing has begun yet. But if only the last, empty block was to come, then the file is over there, and that is what counts
        XOR #3
        JZ  DONE
        JMP SEND1
SENDEOT:
        STC PHASE,#3
        LDA #EOT
        CALL TX,SENDB4
SENT:   STC TRIES,#0
        LDA PHASE
        XOR #3
        JZ  SENT3
        LDA YM
        XOR #1
        JZ  SENT1
        XOR #1^3
        JZ  DONE
        INC BLK
        JMP FILL
SENT1:  INC YM                  ; the name was taken: now the file, when the other side asks for it
        STC BLK,#1
        JMP SEND1
SENT3:  LDA YM
        JZ  DONE
        STC YM,#3
        LDA CH
        XOR #'C'                ; (it has asked already)
        JZ  HEADBL
        JMP SEND1
NOFILE: LDA #<M_NOFIL
        JMP GIVEUP
; ---- N = N - 1
        LOOSE
NDOWN:  LDA N0
        SUB #1
        STA N0
        LDA N1
        SBB #0
        STA N1
        LDA N2
        SBB #0
        STA N2
        RET NDOWN
; ---- L = L / 10, and REM = what is left: as one divides on paper, but by bits. 24 times L moves left, its top bit goes into REM, and if REM is 10 or more, 10 goes off and a 1 goes in
        LOOSE
DIV10:  STC REM,#0
        STC CNTB,#TENTHS-24
DIV101: LDA L0
        ADDS L0
        LDA L1
        ADCS L1
        LDA L2
        ADCS L2
        LDA REM
        ADC A
        STA REM
        SUB #10
        JC  DIV102
        STA REM
        INC L0
DIV102: INC CNTB
        JNZ DIV101
        RET DIV10

; ============================================================
;  The web. ATS45=3 tells Zimodem to pass a file on while it comes: otherwise it keeps all of it first, and it has room for little. AT&G"address" gets it, and the answer is
;  [ 0 12345 ], then so many bytes, and OK. It says ERROR if the site does not say beforehand how long the file is: many pages that are made on the spot do not
; ============================================================
DOWEB:  STC VIEW,#1
        LDA CONN
        JNZ INCALL
        LDA MODEM
        XOR #2
        JNZ NOMOD
        SAYS Q_WEB
        CALL PROMPT
        JZ  BACK
        STC D,#0
DOWEB1: LML D,#>INP
        LDA M+
        STA T
        LDA D
        ADD #<ADDR
        STA E
        LDA T
        LML E,#>ADDR
        STA M+
        INC D
        LDA T
        JNZ DOWEB1
        SAYS Q_KEEP
        CALL PROMPT
        JZ  BACK
        CALL NAMED
        STC TELN,#0             ; (what comes is the modem's, and no Telnet)
        SAYS M_WEB
        CALL XSTART
        CALL SDMNT
        CALL PLACEF
        CALL START
        STC MDLIM,#TENTHS-20
        LDA #<T_S45
        CALL MDCMD
        XOR #'O'
        JNZ WEBNO
        STC MDLIM,#0            ; 25 seconds: it has to look for the site, and with https there is much to calculate
        STC MDP,#<T_ATG,#>T_ATG
        CALL MDSAY
        STC MDP,#<ADDR,#>ADDR
        CALL MDSAY
        LDA #'"'
        CALL MDTX
        CALL MDCMD/MDASK
        XOR #'['
        JNZ WEBNO
        CALL MDRX               ; (the LF behind that line)
        STC BL,#4,#>MDLINE
        CALL DIGITS3
        LDA KNOWN
        JZ  WEBNO
        LDA L2
        SUB #2
        JNC WEBBIG
        LDA L0
        STA N0
        LDA L1
        STA N1
        LDA L2
        STA N2
        STC MDLIM,#TENTHS-100
WEB1:   LDA N0
        OR  N1
        OR  N2
        JZ  WEB3
        CALL MDRX
        JZ  WEBLOST
        LDA MDC
        STA SDT
        PUT SL
        CALL NDOWN
        INC SL
        JNZ WEB1
        INC SH
        XOR #>SBUF+512
        JNZ WEB1
        LDA #7
        CALL SECTOR
        STC SL,#<SBUF,#>SBUF
        INC SEC
        JMP WEB1
WEB3:   CALL MDCMD/MDNEXT       ; its OK
        CALL KEEPIT
        LDA #<M_DONE
        JMP WEBEND
WEBNO:  LDA #<M_WEBNO
        JMP WEBEND
WEBBIG: LDA #<M_BIG
        JMP WEBBAD
WEBLOST: LDA #<M_LOST
WEBBAD: STA MSGL
        STC TRIES,#TENTHS-10    ; the modem does not stop: what it still sends is thrown away, until it has been still for a second. Or until a key
WEBBA1: CALL QUIET
        LDA LSR
        AND #1
        JNZ WEBBA2
        INC TRIES
        JNZ WEBBA1
        JMP WEBBA3
WEBBA2: CALL NEXTK/KEY
WEBBA3: LDA MSGL
WEBEND: STA MSGL                ; ATS45=0: as it was. (Nothing of this is kept with &W)
        STC MDLIM,#TENTHS-5
        LDA #<T_S450
        CALL MDCMD
        LDA MSGL
        JMP XEND

; ============================================================
;  What all of them need
; ============================================================
; ---- what was typed becomes a name: 12 capitals at the most, and zeros up to the 13th
        LOOSE
NAMED:  STC D,#<INP
        STC E,#<SDNAME
NAMED1: LML D,#>INP
        LDA M+
        JZ  NAMED2
        CALL UPPER
        LML E,#>SDNAME
        STA M+
        INC D
        INC E
        XOR #<SDNAME+12
        JNZ NAMED1
NAMED2: LML E,#>SDNAME
        STI #0
        INC E
        XOR #<SDNAME+13
        JNZ NAMED2
        RET NAMED
; ---- Before a transfer. The name says which folder: GAME.BAS goes to BASIC's, and all that has no folder of its own goes to TXT.
;      If the other side speaks Telnet: "I WILL send all 8 bits, and DO so too". Without that some may put a 0 behind each CR
        LOOSE
XSTART: STC FOLDER,#F_TXT
        STC HERE_,#F_TXT
        CALL FOLDOF
        LDA VC                  ; (S is in the same cells as the place of the other side's cursor)
        STA XVC
        STC SDWHY,#4
        STC PHASE,#0
        STC BUSY,#0
        STC SEC,#0
        STC TAIL,#2
        STC BARS,#1
        CALL DRAW
        LDA TELN
        XOR #2
        JNZ XSTAR9
        STC PL,#<T_8BITS,#>T_8BITS
        LDA #<T_8BITS+6
        CALL TNSAY
XSTAR9: RET XSTART
; ---- A transfer is over, and A says how: a text in page TX6. GIVEUP: badly. If one was under way, CAN tells the other side. It is sent five times, for one alone may be noise
GIVEUP: STA MSGL
        LDA BUSY
        JZ  GIVEU2
        STC BUSY,#0             ; (if the modem takes nothing at all, TX comes here again with the next Esc)
        CALL QUIET
        STC TRIES,#TENTHS-5
GIVEU1: LDA #CAN
        CALL TX
        INC TRIES
        JNZ GIVEU1
        CALL QUIET
GIVEU2: LDA MSGL
XEND:   STA MSGL
        STC MSGH,#>TX6
        STC FOLDER,#F_TXT
        STC VS,#0
        STC UTN,#0
        LDA XVC
        STA VC
        CALL RPSET
        JMP SAYANY
; ---- a byte to the other side. Telnet wants $FF twice
        LOOSE
TX:     STA CH
        CALL TXW
        LDA CH
        XOR #$FF
        JNZ TX9
        LDA TELN
        XOR #2
        JNZ TX9
        CALL TXW
TX9:    RET TX
; ---- Send CH. MDTX drops a byte if the modem says "stop" for half a second. Here that would break a block, so first this waits as long as it takes. Esc ends that too, and
;      so does the end of the call
        LOOSE
TXW:    LDA MDROOM
        JNZ TXW2
        LDA MLSR
        AND #$20
        JNZ TXW2
        LDA MMSR
        JNN LOST
        LDA LSR
        AND #1
        JZ  TXW
        LDA CH
        STA RXC                 ; (KEY uses CH, and nobody receives now)
        CALL NEXTK/KEY
        XOR #27
        JZ  STOPPED
        LDA RXC
        STA CH
        JMP TXW
TXW2:   LDA CH
        CALL MDTX
        RET TXW
; ---- A byte from the other side, without Telnet's own words. Only if it has said one before: TELN is 2. If not, a $FF is a $FF
        LOOSE
RX:     CALL RXRAW
        STA RXC
        XOR #$FF
        JNZ RX9
        LDA TELN
        XOR #2
        JNZ RX9
        CALL RXRAW
        XOR #$FF
        JZ  RX9
        XOR #$FF
        SUB #251                ; WILL, WON'T, DO or DON'T: one more belongs to it
        JC  RX
        CALL RXRAW,RX
RX9:    LDA RXC
        RET RX
; ---- It waits as long as LIMIT says, and then goes to whoever waits. Esc or Ctrl-C stops all of it, and so does the end of the call
        LOOSE
RXRAW:  LDA LIMIT
        STA W2
RXRAW1: LDA MLSR
        AND #1
        JNZ RXRAW4
        INC W0                  ; (65,536 times round is a tenth of a second)
        JNZ RXRAW1
        LDA LSR
        AND #1
        OR  HELD
        JNZ RXKEY
RXRAW2: INC W1
        JNZ RXRAW1
        LDA MMSR
        JNN LOST
        INC W2
        JNZ RXRAW1
        LDA PHASE
        JZ  AGAIN
        JMP RESEND
RXKEY:  CALL NEXTK/KEY
        XOR #27
        JZ  STOPPED
        XOR #27^CTRLC
        JZ  STOPPED
        JMP RXRAW2
RXRAW4: LDA MRBR
        RET RXRAW
; ---- the same, and it goes where B points, and B moves on
        LOOSE
RXPUT:  CALL RX
        STA SDT
        PUT BL
        INC BL
        JNZ RXPUT1
        INC BH
RXPUT1: RET RXPUT
; ---- drop what comes, until nothing has for a tenth of a second. (Or until a key, if it never ends)
        LOOSE
QUIET:  STC W0,#0,#0            ; (and W1)
QUIET1: LDA MLSR
        AND #1
        JNZ QUIET2
        INC W0
        JNZ QUIET1
        INC W1
        JNZ QUIET1
QUIET9: RET QUIET
QUIET2: LDA MRBR
        LDA LSR
        AND #1
        JZ  QUIET
        JMP QUIET9
; ---- Sector SEC of the file FSLOT: A = 0 to read it into SBUF, 7 to write it from there. Then the bottom line says how far it is. Drawing uses B's cells, so B is kept
        LOOSE
SECTOR: STA SDW
        LDA SDT
        STA KEEPB
        LDA BL
        STA KBL
        LDA BH
        STA KBH
        LDA FSLOT
        STA C3
        LDA SEC
        STA C4
        STC X,#<SBUF,#>SBUF
        LDA SDW
        CALL SDIO
        STC ROW,#23
        CALL LAYROW
        CALL ROWOUT
        LDA KBL
        STA BL
        LDA KBH
        STA BH
        LDA KEEPB
        STA SDT
        RET SECTOR
; ---- two pieces of xmodem.asm that are wanted here more than once
        LOOSE
KEEPIT: KEEPFILE
        RET KEEPIT
        LOOSE
DIGITS3: READDIGS
        RET DIGITS3
        LOOSE
        INCLUDE ../../shared/xmodem-block.asm
        INCLUDE ../../shared/folder-of.asm
