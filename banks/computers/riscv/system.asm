; ============================================================
;  What a program can ask of the machine: ECALL, with the number of the service in a7, and what it wants in a0, a1 and a2. The answer is in a0. A number
;  below 0 is a mistake, and says which, as Linux has them.
;
;  Where Linux has such a service, it has Linux's number here too. 244 to 249 are numbers that Linux leaves to each machine.
;
;       35  unlinkat  a1 = name                     delete a file
;       56  openat    a1 = name, a2 = flags         open a file. a0 = its number, from 3 on, and it is at its start, or at its end with O_APPEND
;       57  close     a0 = file
;       62  lseek     a0 = file, a1 = by how much, a2 = from: 0 the start, 1 here, 2 the end.  a0 = the new place, which is not behind the end
;       63  read      a0 = file, a1 = where to, a2 = how many.  a0 = how many came, 0 at the end. File 0 is the terminal: a line, with what Backspace does done
;       64  write     a0 = file, a1 = from where, a2 = how many.  a0 = the same. 1 and 2 are the terminal. Its \n is sent as CR LF
;       93  exit      a0 = code
;       214 brk       a0 = a new end of what the program uses, or 0 to ask. a0 = the end as it is now. At the start: behind what is zeroed
;       244 key       wait for a key.  a0 = the key. It is not shown
;       245 waits     a0 = 1: a key has been pressed, and not been asked for yet
;       246 entry     a0 = a number from 1 to 255, a1 = where to: 16 bytes of the folder's directory, which docs/sd-card.md has.  a0 = 0: no file has this number
;       247 wait      a0 = how many thousandths of a second
;       248 chance    a0 = a number from 0 to 65,535, by how long all keys so far have taken to come
;       249 copy      a0 = where to, a1 = from where, a2 = how many: bytes, one after the other, the first one first
;
;  A FILE of the card is a place of 128K, and it has one sector in memory at a time, SDBUF, for all files together. BSLOT and BSEC say which one it is. If
;  another is wanted, and this one was written to (BDIRTY), it goes to the card first. File 0 of a folder is its directory, and it comes and goes by the same way.
; ============================================================
E_NOENT = 256-2         ; no such file
E_IO    = 256-5         ; the card does not do what it should
E_BADF  = 256-9         ; no such open file
E_NODEV = 256-19        ; no card
E_INVAL = 256-22
E_MFILE = 256-24        ; too many open files
E_NOSPC = 256-28        ; no room in the folder
E_NAME  = 256-36        ; the name is too long
E_NOSYS = 256-38        ; no such service

        MACRO SDGET             ; what the card's routines ask of this ROM: the next byte to write is the one at A (AL and AH),
        GET AL
        JMP \1
        ENDM
        MACRO SDPUT             ;   a byte that was read goes there too,
        PUT AL
        ENDM
        MACRO SDSTEP            ;   and A moves on after either
        LDA #1
        ADDS AL
        LDA #0
        ADCS AH
        ENDM
        MACRO SDPTR             ;   A is aimed by whoever asks for a sector,
        ENDM
        MACRO SDDPTR            ;   and for a sector of the directory it is aimed at SDBUF
        STC AL,#<SDBUF
        STC AH,#>SDBUF
        ENDM
        MACRO SDFOLDER
        LDA FOLDER
        STA C2
        ENDM

        LOOSE
ECALL:  LDA X+17
        XOR #64
        JZ  S_WRITE
        XOR #64^63
        JZ  S_READ
        XOR #63^249
        JZ  S_COPY
        XOR #249^244
        JZ  S_KEY
        XOR #244^245
        JZ  S_WAITS
        XOR #245^247
        JZ  S_WAIT
        XOR #247^93
        JZ  S_EXIT
        XOR #93^56
        JZ  S_OPEN
        XOR #56^57
        JZ  S_CLOSE
        XOR #57^62
        JZ  S_SEEK
        XOR #62^246
        JZ  S_ENTRY
        XOR #246^35
        JZ  S_UNLINK
        XOR #35^214
        JZ  S_BRK
        XOR #214^248
        JZ  S_CHANCE
        LDA #E_NOSYS
        JMP ANSWER

; ---- back to the program. ANSWER: a0 = A, from -128 to 127.  ANSWER2: a0 = T0 and T1.  ANSWER4: a0 = T
        LOOSE
ANSWER: STA T0
        ADD A
        LDA #0
        SBB #0
        STA T1
        STA T2
        STA T3
        JMP ANSWER4
ANSWER2: STC T2,#0
        STC T3,#0
ANSWER4: STC RD,#X+10
        PUTT
        NEXT

; ---- U = a1, and N = a2. (Nobody can want more than 64K)
        LOOSE
ARGS:   LDA X+11
        STA UL
        LML #X+11,#>P1
        LDA M+
        STA UH
        LDA X+12
        STA NL
        LML #X+12,#>P1
        LDA M+
        STA NH
        RET ARGS

; ============================================================
;  Keys and the screen
; ============================================================
; ---- A key has come while the program jumped. PC is where it jumped to already
        LOOSE
KEYJ:   CALL TAKE
        LDA PCL+
        LMPD
; ---- Take a key from the UART, if there is one, and put it into KEYQ: a row of 128 that goes round. Ctrl-C ends the program. If the row is full, the key
;      stays in the UART, and that tells the terminal to wait
        LOOSE
TAKE:   LDA LSR
        AND #1
        JZ  TAKE9
        LDA QIN
        ADD #1
        OR  #$80
        XOR QOUT
        JZ  TAKE9
        LDA RBR
        STA KCH
        XOR #3
        JNZ TAKE1
        LDA MODE
        JNZ BREAK
TAKE1:  LDA KCH
        CALL TYPE
TAKE9:  RET TAKE
; ---- A goes into KEYQ, as if it had been typed
        LOOSE
TYPE:   LML QIN,#>KEYQ
        STA M+
        LDA QIN
        ADD #1
        OR  #$80
        STA QIN
        RET TYPE
; ---- A = the next key. How long it takes is where the random numbers come from
        LOOSE
KEY:    LDA QIN
        XOR QOUT
        JNZ KEY1
        INC RNDL
        JNZ KEY0
        INC RNDH
KEY0:   CALL TAKE,KEY
KEY1:   LML QOUT,#>KEYQ
        LDA M+
        STA KCH
        LDA QOUT
        ADD #1
        OR  #$80
        STA QOUT
        LDA KCH
        RET KEY
; ---- Send A. The UART takes 16 at a time
        LOOSE
OUT:    STA OCH
        LDA OUTN
        JNZ OUT2
OUT1:   LDA LSR
        AND #$20
        JZ  OUT1
        STC OUTN,#16
OUT2:   DEC OUTN
        LDA OCH
        STA RBR
        RET OUT
; ---- a new line
        LOOSE
CRLF:   LDA #13
        CALL OUT
        LDA #10
        CALL OUT
        RET CRLF

S_KEY:  CALL KEY
        STA T0
        STC T1,#0
        JMP ANSWER2
S_WAITS: CALL TAKE
        LDA QIN
        XOR QOUT
        JZ  ANSWER
        LDA #1
        JMP ANSWER
S_CHANCE: LDA RNDL
        STA T0
        LDA RNDH
        STA T1
        JMP ANSWER2

; ---- Wait: 7,373 steps are a thousandth of a second. Each time round the small loop takes 6
S_WAIT: LDA X+10
        STA NL
        LML #X+10,#>P1
        LDA M+
        STA NH
S_WAIT1: LDA NL
        OR  NH
        JZ  ANSWER
        CALL LESSN
        CALL TAKE
        STC CNTL,#$45,#$FB      ; -1,211
S_WAIT2: INC CNTL
        JNZ S_WAIT2
        INC CNTH
        JNZ S_WAIT2
        JMP S_WAIT1
; ---- N = N - 1
        LOOSE
LESSN:  LDA NL
        JNZ LESSN1
        DEC NH
LESSN1: DEC NL
        RET LESSN

; ---- write to the terminal
S_WRITE: CALL ARGS
        LDA X+10
        SUB #3
        JNC FWRITE
        LDA NL
        STA T0
        LDA NH
        STA T1
        LDA UL
        STA AL
        LDA UH
        STA AH
S_WR1:  LDA NL
        OR  NH
        JZ  ANSWER2
        CALL LESSN
        GET AL
        STA CH
        INC AL
        JNZ S_WR2
        INC AH
S_WR2:  LDA CH
        XOR #10
        JNZ S_WR3
        LDA #13
        CALL OUT
S_WR3:  LDA CH
        CALL OUT,S_WR1

; ---- Read from the terminal: what is left of the line that was typed last, or a new one
S_READ: CALL ARGS
        LDA X+10
        JNZ FREAD
        LDA LPOS
        XOR LLEN
        JNZ S_RD1
        CALL LINE
S_RD1:  LDA LLEN
        SUB LPOS
        STA ML
        STC MH,#0
        CALL CUT
        LDA LPOS
        ADD #<LINEB
        STA SL
        STC SH,#>LINEB
        LDA ML
        ADDS LPOS
        CALL TOU
        CALL COPY
        LDA ML
        STA T0
        LDA MH
        STA T1
        JMP ANSWER2
; ---- D = U
        LOOSE
TOU:    LDA UL
        STA AL
        LDA UH
        STA AH
        RET TOU
; ---- Type a line: LINEB, with \n at its end. Ctrl-D or Ctrl-Z as the first key is the end of all input, and then it has nothing in it
        LOOSE
LINE:   STC LPOS,#0,#0          ; (and LLEN)
LINE1:  CALL KEY
        STA CH
        XOR #13
        JZ  LINE8
        XOR #13^8
        JZ  LINE5
        XOR #8^127
        JZ  LINE5
        XOR #127^4
        JZ  LINE7
        XOR #4^26
        JZ  LINE7
        LDA CH
        SUB #32
        JC  LINE1               ; nothing else that is not a character counts
        LDA LLEN
        XOR #126
        JZ  LINE1
        CALL LINEIN
        LDA CH
        CALL OUT,LINE1
LINE5:  LDA LLEN
        JZ  LINE1
        DEC LLEN
        CALL RUBOUT,LINE1
LINE7:  LDA LLEN
        JNZ LINE1
        RET LINE
LINE8:  STC CH,#10
        CALL LINEIN
        CALL CRLF
        RET LINE
        LOOSE
LINEIN: LDA LLEN
        ADD #<LINEB
        STA SL
        LDA CH
        LML SL,#>LINEB
        STA M+
        INC LLEN
        RET LINEIN
        LOOSE
RUBOUT: LDA #8
        CALL OUT
        LDA #' '
        CALL OUT
        LDA #8
        CALL OUT
        RET RUBOUT

; ============================================================
;  Memory
; ============================================================
; ---- brk. Up to where the stack begins
S_BRK:  LML #X+10,#>P1
        LDA M+
        STA T1
        OR  X+10
        JZ  S_BRK1
        LDA T1
        SUB #>STACK0
        JNC S_BRK1
        LDA T1
        STA BRKH
        LDA X+10
        STA BRKL
S_BRK1: LDA BRKL
        STA T0
        LDA BRKH
        STA T1
        JMP ANSWER2

; ---- M bytes from S to A (AL and AH): 31 steps each
        LOOSE
COPY:   LDA #0                  ; CNT = -M counts up to 0
        SUB ML
        STA CNTL
        LDA #0
        SBB MH
        STA CNTH
        OR  CNTL
        JZ  COPY9
        LDA SL                  ; (NXA moves on first, and then reads)
        SUB #1
        STA SL
        LDA SH
        SBB #0
        STA SH
COPY1:  LDA AH
        LML AL,#>SCR
        STA M+
        NXA SL
        LML AL,#>SCR
        LMH M+
        STA M+
        INC AL
        JNZ COPY2
        INC AH
COPY2:  INC CNTL
        JNZ COPY1
        INC CNTH
        JNZ COPY1
COPY9:  RET COPY
S_COPY: CALL ARGS
        LDA UL
        STA SL
        LDA UH
        STA SH
        LDA NL
        STA ML
        LDA NH
        STA MH
        LDA X+10
        STA AL
        LML #X+10,#>P1
        LDA M+
        STA AH
        CALL COPY
        NEXT                    ; (a0 stays as it was)

; ---- M = the smaller one of M and N
        LOOSE
CUT:    LDA NL
        SUB ML
        LDA NH
        SBB MH
        JNC CUT1
        LDA NL
        STA ML
        LDA NH
        STA MH
CUT1:   RET CUT

; ============================================================
;  Files
; ============================================================
; ---- The record of open file A, 0 to 5, to FS and the seven cells behind it. A = FS: 0 if it is not open
        LOOSE
RECIN:  CALL RECAT
RECIN1: LML SDQ,#>FILES
        LDA M+
        LML SDJ
        STA M+
        INC SDQ
        INC SDJ
        XOR #FS+8
        JNZ RECIN1
        LDA FS
        RET RECIN
; ---- and back
        LOOSE
RECOUT: LDA FREC
        CALL RECAT
RECOU1: LML SDJ
        LDA M+
        LML SDQ,#>FILES
        STA M+
        INC SDQ
        INC SDJ
        XOR #FS+8
        JNZ RECOU1
        RET RECOUT
        LOOSE
RECAT:  STA FREC
        ADD A
        ADD A
        ADD A
        ADD #<FILES
        STA SDQ
        STC SDJ,#FS
        RET RECAT
; ---- the same for the file whose number is in a0. If there is none, the service is over
        LOOSE
OPENED: LDA X+10
        SUB #3
        JC  BADF
        STA CH
        SUB #NFILES
        JNC BADF
        LDA CH
        CALL RECIN
        JZ  BADF
        RET OPENED
BADF:   LDA #E_BADF
        JMP ANSWER

; ---- The sector of the file FS that FP is in comes to SDBUF. GETSEC/HAVE: its sector WSEC. NOREAD, not 0: what is in it does not matter
        LOOSE
GETSEC: LDA FP2
        SHR A
        LDA FP1
        SHR A
        STA WSEC
HAVE:   LDA FS
        XOR BSLOT
        JNZ HAVE1
        LDA WSEC
        XOR BSEC
        JZ  HAVE9
HAVE1:  CALL FLUSH
        LDA FS
        STA BSLOT
        LDA WSEC
        STA BSEC
        LDA NOREAD
        JNZ HAVE9
        LDA #0
        CALL SECIO
HAVE9:  RET GETSEC
; ---- if it was written to, it goes to the card
        LOOSE
FLUSH:  LDA BDIRTY
        JZ  FLUSH9
        STC BDIRTY,#0
        LDA #7
        CALL SECIO
FLUSH9: RET FLUSH
        LOOSE
SECIO:  STA SDW
        LDA BSLOT
        STA C3
        LDA BSEC
        STA C4
        SDDPTR
        LDA SDW
        CALL SDIO
        RET SECIO
; ---- start the card, which may be another one by now, and have its directory's first sector in SDBUF
        LOOSE
MOUNT:  CALL FLUSH
        STC BSLOT,#0,#$FF       ; (BSEC = $FF: nothing is in there)
        CALL SDMNT
        RET MOUNT
; ---- SDMNT and SDFND have left sector DSEC of the directory there
        MACRO ISDIR
        STC BSLOT,#0
        LDA DSEC
        STA BSEC
        ENDM

; ---- N bytes between the file, from FP on, and the program, from U on. DIR = 0 reads, and 1 writes. FP is behind them afterwards
        LOOSE
XFER:   LDA NL
        OR  NH
        JNZ XFER1
        RET XFER
XFER1:  LDA #0                  ; M = how many up to the sector's end, 512 less where FP is in it. But no more than N
        SUB FP0
        STA ML
        LDA FP1
        AND #1
        STA CH
        LDA #2
        SBB CH
        STA MH
        CALL CUT
        STC NOREAD,#0           ; Writing at the start of a sector, where the file ends: nobody wants what the card has there
        LDA DIR
        JZ  XFER2
        LDA CH
        OR  FP0
        JNZ XFER2
        CALL ATEND
        JC  XFER2
        INC NOREAD
XFER2:  CALL GETSEC
        STC NOREAD,#0
        LDA FP1
        AND #1
        ADD #>SDBUF
        STA CH
        LDA DIR
        JNZ XFER3
        LDA FP0
        STA SL
        LDA CH
        STA SH
        CALL TOU,XFER4
XFER3:  STC BDIRTY,#1
        LDA UL
        STA SL
        LDA UH
        STA SH
        LDA FP0
        STA AL
        LDA CH
        STA AH
XFER4:  CALL COPY
        LDA ML                  ; U, FP and N move on by M
        ADDS UL
        LDA MH
        ADCS UH
        LDA ML
        ADDS FP0
        LDA MH
        ADCS FP1
        LDA #0
        ADCS FP2
        LDA NL
        SUB ML
        STA NL
        LDA NH
        SBB MH
        STA NH
        JMP XFER
; ---- the carry is off if FP is at the file's end, or behind it
        LOOSE
ATEND:  LDA FP0
        SUB FL0
        LDA FP1
        SBB FL1
        LDA FP2
        SBB FL2
        RET ATEND
; ---- N = the smaller one of N and T, a number of three bytes. And NGOT, the answer, is N
        LOOSE
FEWER:  LDA T2
        JNZ FEWER1
        LDA T0
        SUB NL
        LDA T1
        SBB NH
        JNC FEWER1
        LDA T0
        STA NL
        LDA T1
        STA NH
FEWER1: LDA NL
        STA NGOT
        LDA NH
        STA NGOT+1
        RET FEWER

FREAD:  CALL OPENED
        STC DIR,#0
        LDA FL0                 ; no further than to its end
        SUB FP0
        STA T0
        LDA FL1
        SBB FP1
        STA T1
        LDA FL2
        SBB FP2
        STA T2
        CALL FEWER
        CALL XFER
FDONE:  CALL RECOUT
        LDA NGOT
        STA T0
        LDA NGOT+1
        STA T1
        JMP ANSWER2
FWRITE: CALL OPENED
        STC DIR,#1
        LDA #0                  ; no further than 128K
        SUB FP0
        STA T0
        LDA #0
        SBB FP1
        STA T1
        LDA #2
        SBB FP2
        STA T2
        CALL FEWER
        CALL XFER
        STC FM,#1
        CALL ATEND
        JC  FDONE
        CALL ENDHERE,FDONE
        LOOSE
ENDHERE: LDA FP0                ; the file is longer now
        STA FL0
        LDA FP1
        STA FL1
        LDA FP2
        STA FL2
        RET ENDHERE

; ---- SDNAME = the name at U, in capitals: the card's names have no others, and the card's routines mind
        LOOSE
NAMED:  CALL ARGS
        CALL TOU
        STC SDQ,#<SDNAME
NAMED1: GET AL
        CALL UPPER
        LML SDQ,#>SDNAME
        STA M+
        JZ  NAMED2
        INC AL
        JNZ NAMED3
        INC AH
NAMED3: INC SDQ
        XOR #<SDNAME+13
        JNZ NAMED1
        LDA #E_NAME
        JMP ANSWER
NAMED2: CALL MOUNT
        STC SDNB,#<SDNAME
        CALL SDFND              ; A = 0: it is there
        STA CH
        ISDIR
        LDA CH
        RET NAMED

S_OPEN: STC FREC,#0             ; a record that is free
S_OPE1: LDA FREC
        CALL RECIN
        JZ  S_OPE2
        INC FREC
        XOR #NFILES
        JNZ S_OPE1
        LDA #E_MFILE
        JMP ANSWER
S_OPE2: CALL NAMED
        JNZ S_NEW
        LDA DOFF                ; its length
        ADD #13
        LML A,#>SDBUF
        LDA M+
        STA FL0
        INC DOFF
        ADD #13
        LML A,#>SDBUF
        LDA M+
        STA FL1
        INC DOFF
        ADD #13
        LML A,#>SDBUF
        LDA M+
        STA FL2
        STC FM,#0
        LML #X+12,#>P1
        LDA M+
        AND #2                  ; O_TRUNC
        JZ  S_OPE3
        STC FM,#1
        STC FL0,#0,#0
        STC FL2,#0
S_OPE3: LDA SLOT
        STA FS
        STC FP0,#0,#0
        STC FP2,#0
        LML #X+12,#>P1
        LDA M+
        AND #4                  ; O_APPEND
        JZ  S_OPE4
        LDA FL0
        STA FP0
        LDA FL1
        STA FP1
        LDA FL2
        STA FP2
S_OPE4: CALL RECOUT
        LDA FREC
        ADD #3
        JMP ANSWER
; ---- a new file: the first entry that is free
S_NEW:  LDA X+12
        AND #$40                ; O_CREAT
        JZ  NOENT
        CALL SDMNT/SDDIR
        STC SDNB,#<SDNAME+12    ; (see SDFND)
        LML SDNB,#>SDNAME
        STI #0
        CALL SDFND
        STA CH
        ISDIR
        LDA CH
        JNZ NOSPC
        LDA DOFF                ; its name, and no length
        STA SL
        STC SDQ,#<SDNAME
S_NEW1: LML SDQ,#>SDNAME
        LDA M+
        LML SL,#>SDBUF
        STA M+
        INC SL
        INC SDQ
        XOR #<SDNAME+13
        JNZ S_NEW1
        LML SL,#>SDBUF
        STI #0
        STI #0
        STI #0
        STC BDIRTY,#1
        CALL FLUSH
        STC FM,#1
        STC FL0,#0,#0
        STC FL2,#0
        JMP S_OPE3
NOENT:  LDA #E_NOENT
        JMP ANSWER
NOSPC:  LDA #E_NOSPC
        JMP ANSWER

S_CLOSE: CALL OPENED
        CALL CLOSE
        LDA #0
        JMP ANSWER
; ---- Close the file in the record. If it was written to, a 0 goes behind its last byte, and its length into its entry
        LOOSE
CLOSE:  LDA FM
        JZ  CLOSE3
        LDA FL0
        STA FP0
        LDA FL1
        STA FP1
        LDA FL2
        STA FP2
        AND #2
        JNZ CLOSE2              ; (128K, and no room for one)
        LDA FP1                 ; a new sector needs no reading
        AND #1
        OR  FP0
        JNZ CLOSE1
        STC NOREAD,#1
CLOSE1: CALL GETSEC
        STC NOREAD,#0
        LDA FP1
        AND #1
        ADD #>SDBUF
        LML FP0,#0
        LMH A
        STI #0
        STC BDIRTY,#1
CLOSE2: LDA FS
        STA CH
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        STA WSEC
        STC FS,#0
        CALL GETSEC/HAVE
        LDA CH
        ADD A
        ADD A
        ADD A
        ADD A
        ADD #13
        STA SL
        LDA FL0
        CALL CLOSEB
        LDA FL1
        CALL CLOSEB
        LDA FL2
        CALL CLOSEB
        STC BDIRTY,#1
        CALL FLUSH
CLOSE3: STC FS,#0
        CALL RECOUT
        RET CLOSE
        LOOSE
CLOSEB: LML SL,#>SDBUF
        STA M+
        INC SL
        RET CLOSEB
; ---- a program is over: close all
        LOOSE
CLOSEALL: STC MODE,#0
        STC FREC,#0
CLOSEA1: LDA FREC
        CALL RECIN
        JZ  CLOSEA2
        CALL CLOSE
CLOSEA2: INC FREC
        XOR #NFILES
        JNZ CLOSEA1
        RET CLOSEALL

S_SEEK: CALL OPENED
        STC T0,#0
        STC T1,#0
        STC T2,#0
        LDA X+12
        JZ  S_SEE2
        XOR #1
        JZ  S_SEE1
        LDA FL0
        STA T0
        LDA FL1
        STA T1
        LDA FL2
        STA T2
        JMP S_SEE2
S_SEE1: LDA FP0
        STA T0
        LDA FP1
        STA T1
        LDA FP2
        STA T2
S_SEE2: LDA X+11
        ADDS T0
        LML #X+11,#>P1
        LDA M+
        ADCS T1
        LML #X+11,#>P2
        LDA M+
        ADCS T2
        LDA FL0                 ; not behind the end. (Before the start is a large number)
        SUB T0
        LDA FL1
        SBB T1
        LDA FL2
        SBB T2
        JC  INVAL
        LDA T0
        STA FP0
        LDA T1
        STA FP1
        LDA T2
        STA FP2
        CALL RECOUT
        STC T3,#0
        JMP ANSWER4
INVAL:  LDA #E_INVAL
        JMP ANSWER

S_UNLINK: CALL NAMED
        JNZ NOENT
        LML DOFF,#>SDBUF
        STI #0
        STC BDIRTY,#1
        CALL FLUSH
        LDA #0
        JMP ANSWER

; ---- An entry of the directory. The first one starts the card
S_ENTRY: CALL ARGS
        LDA X+10
        XOR #1
        JNZ S_ENT1
        CALL MOUNT
        STC BSEC,#0
S_ENT1: LDA X+10
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        STA WSEC
        STC FS,#0
        CALL GETSEC/HAVE
        LDA X+10
        ADD A
        ADD A
        ADD A
        ADD A
        STA SL
        STC SH,#>SDBUF
        STC ML,#16,#0
        LML SL,#>SDBUF
        LDA M+
        STA CH
        CALL TOU
        CALL COPY
        LDA CH
        JZ  ANSWER
        LDA #1
        JMP ANSWER

; ============================================================
;  The card
; ============================================================
        INCLUDE ../../shared/sd.asm
SDNC:   LDA #M_NC
        JMP CARDBAD
SDOLD:  LDA #M_OLD
        JMP CARDBAD
SDFAIL: LDA #M_FAIL
        JMP CARDBAD
SDNOT:  LDA #M_NOT
CARDBAD: STA MSG
        STC BDIRTY,#0
        STC BSLOT,#0,#$FF
        LDA MODE
        JZ  LISTBAD             ; nobody's program asked
        LDA MSG
        XOR #M_NC
        JZ  NODEV
        LDA #E_IO
        JMP ANSWER
NODEV:  LDA #E_NODEV
        JMP ANSWER
