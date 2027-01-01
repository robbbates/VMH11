; ============================================================
;  Receive files by XMODEM and YMODEM, and keep them on the SD card. The file manager and the terminal take this file in. One gets them from a PC, over the line that
;  its keys come by, and the other from a BBS, by way of a modem: so how a byte comes and goes is each ROM's own. files.asm says at its top what XMODEM is.
;
;  It begins at RFILE, and it ends at DONE, or at GIVEUP with a message in A. Between the two it jumps about, and is no routine.
;
;  What the ROM that takes this in must give:
;    cells   SDT, CH, BNO, BNC, ASK, TRIES, KBLOCK, BLK, SUM, PHASE, LIMIT, BUSY, BATCH, HEAD, KNOWN, FSLOT, CNTB, ENDL, ENDH, ENDSEC, ENDW, HERE_ and FOLDER.
;            One after the other: SEC, ALL256 and NEED. CNTL and CNTH. CRCL and CRCH. L0 to L2. N0 to N2. And those of sd.asm
;    X, S, B pointers, each of two cells: XL and XH, SL and SH, BL and BH. GET and PUT are the macros for them
;    SBUF    514 bytes of RAM, and the page that it begins at is an even one: a sector of the file
;    BBUF    1,026 bytes, from the start of a page: a block, and its CRC
;    TX      send the byte in A to the other side, and leave it in CH
;    RXPUT   the next byte from there goes to where B points, and B moves on
;    RX      A = the next byte from there. It waits as long as LIMIT says. If none comes it jumps: to AGAIN if PHASE is 0, for then it is this that waits
;    QUIET   drop what comes, until nothing has for a tenth of a second
;    SECTOR  sector SEC of the file FSLOT: A = 0 reads it into SBUF, and 7 writes it from there
;    UPPER, PLACEF's wishes (SDMNT, SDFND, SDDIO), FOLDOF      as the other shared files have them
;    START, AIM and CRC are in xmodem-block.asm
;    texts   M_STOP, M_LOST, M_FULL, M_BIG and M_NAME: their places in a page
;    XMKEEP  a macro: KEEPFILE, or a call of a routine that has it. And XMDIGIT: READDIGS, or a call of one that has that
; ============================================================
; ---- The file is all here. Give it its end, its length and its name. Until then the card has an older file of that name as it was. KNOWN = 1: L is its length already
        MACRO KEEPFILE
        LDA SH                  ; what is left in SBUF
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
        PUT XL
        INC XL
        INC BL
        XOR #<SDNAME+13
        JNZ ENDED5
        LDA L0
        STA SDT
        PUT XL
        INC XL
        LDA L1
        STA SDT
        PUT XL
        INC XL
        LDA L2
        STA SDT
        PUT XL
        LDA #7
        CALL SDDIO
        ENDM

; ---- L = the number whose digits begin at B. KNOWN = 1 if there is one
        MACRO READDIGS
        LDM L0
        STI #0
        STI #0
        STI #0
HEAD3:  GET BL                  ; L = 10 L + the digit
        SUB #'0'
        JC  HEAD4A
        STA N0
        SUB #10
        JNC HEAD4A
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
HEAD4A:
        ENDM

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
        NXA BL                  ; (the CRC is never at the end of a page)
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
STORE0: LDA ALL256
        JNZ TOOBIG
        CALL AIM
STORE1: GET BL
        STA SDT
        PUT SL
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
        INC ALL256
STORE2: LDA SDT                 ; (a sector's last byte is in SBUF still, and SDT is not: see SECTOR)
        XOR #CTRLZ
        JZ  STORE3
        LDA SL                  ; so far the file may end here
        STA ENDL
        LDA SH
        STA ENDH
        LDA SEC
        STA ENDSEC
        LDA ALL256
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
        PUT XL
        INC XL
HEAD2:  INC BL
        LDA SDT
        JNZ HEAD1
        XMDIGIT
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
ENDED:
        XMKEEP
        LDA #ACK
        CALL TX
        LDM BATCH               ; YMODEM: there may be more, and they have names of their own
        STI #1
        LDA HEAD
        JNZ RFILE
