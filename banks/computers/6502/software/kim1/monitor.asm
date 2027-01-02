; ============================================================
;  The KIM-1's monitor, for ROM bank 11. The ROM puts this at $1800 to $1FFF at every reset, and extra.asm at $1400.
;
;  It was written for this ROM, from what the KIM-1 User Manual says that the monitor does and from what the
;  programs in The First Book of KIM do with it. MOS Technology's own has "All Rights Reserved" on it: none of it is here,
;  and it was not looked at. What had to be the same is where the routines are, what they take, and what they leave. Many
;  stand so close together that there is only one short way to write them.
;
;  What takes time, or moves wires, the ROM does, for these codes. No 6502 has them as instructions:
OUT     EQU     $3B             ; print A
IN      EQU     $2B             ; A = the next character that is typed
MONKEY  EQU     $0B             ; A = the key that is down on the keypad: 0 to 24, or $FF
SCAN    EQU     $7B             ; light the six digits for $FB, $FA and $F9: 3 thousandths of a second
DIGIT   EQU     $B3             ; light A in the digit X: half a thousandth
ANYKEY  EQU     $C3             ; A = 0 if no key is down
WHICH   EQU     $D3             ; A = the key that is down, 0 to $14, or $15
STRAP   EQU     $1B             ; A = 0: the keypad. Not 0: the teletype
SETSTRAP EQU    $4B             ;   from now on it is what A says
SWITCH  EQU     $6B             ; the switch SST to its other side
RESUME  EQU     $F3             ; RTI, and with SST on for one instruction only
CARD    EQU     $33             ; start the card
READ    EQU     $43             ;   get ready to read from sector A (high), X (low)
GET     EQU     $53             ;   A = the next byte. A sector runs on into the next one
WRITE   EQU     $63             ;   get ready to write there
PUT     EQU     $73             ;   A is the next byte
DONE    EQU     $93             ;   finish the sector: read the rest of it, or fill it up with zeros
;
;  To assemble it: python3 tools/build_kim1.py rom
; ============================================================

; ---- The page of zeros, as a KIM-1's monitor uses it
PCL     EQU     $EF             ; the program's registers while it is stopped
PCH     EQU     $F0
PREG    EQU     $F1
SPUSER  EQU     $F2
ACC     EQU     $F3
YREG    EQU     $F4
XREG    EQU     $F5
CHKH    EQU     $F6             ; a sum over what is read or written
CHKL    EQU     $F7
INL     EQU     $F8             ; what is being typed
INH     EQU     $F9             ;   (and what SCANDS shows in the last two digits)
POINTL  EQU     $FA             ; the address on show
POINTH  EQU     $FB
TEMP    EQU     $FC
TMPX    EQU     $FD
CHAR    EQU     $FE
MODE    EQU     $FF             ; 0: digits go into the byte. Not 0: into the address
; ---- and page $17
SADD    EQU     $1740
PADD    EQU     $1741
SBD     EQU     $1742
VEB     EQU     $17EC
SAL     EQU     $17F5           ; what to save: from here
EAL     EQU     $17F7           ;   to the byte before this one
ID      EQU     $17F9           ;   and the file's number
NMIV    EQU     $17FA
IRQV    EQU     $17FE

; ============================================================
;  The tape, which is the card: docs/kim1.md, "The card is the tape". A file has a paper tape's lines in it, as
;  the manual's Appendix F describes them, and its name starts with its number: 04WUMPUS.PTP is file $04
; ============================================================
        ORG     $1800
        JMP     SAVEF           ; $1800: save

; ---- GBYTE: A = the next two characters of a paper tape, as a byte. It is added to the sum. The carry is on if they are no such thing
GBYTE:  JSR     HEX2
        BCS     GBYTE1
        PHA
        JSR     CHK
        PLA
        CLC
GBYTE1: RTS
HEX2:   JSR     HEX1
        BCS     GBYTE1
        ASL     A
        ASL     A
        ASL     A
        ASL     A
        STA     TEMP
        JSR     HEX1
        BCS     GBYTE1
        ORA     TEMP            ; (the carry stays off)
        RTS
HEX1:   JSR     GETC
        BCS     GBYTE1
TOHEX:  CMP     #'0'            ; A = the number that the character stands for, or the carry is on
        BCC     NOHEX
        CMP     #'9'+1
        BCC     TOHEX1
        AND     #$DF
        CMP     #'A'
        BCC     NOHEX
        CMP     #'F'+1
        BCS     NOHEX
        SBC     #'A'-11         ; (the carry is off: so one more is taken)
TOHEX1: AND     #15
        CLC
        RTS
NOHEX:  SEC
        RTS
; ---- PBYTE: A as two characters to the paper tape, and to the sum
PBYTE:  PHA
        JSR     CHK
        PLA
PHEX:   PHA
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        JSR     PHEX1
        PLA
PHEX1:  AND     #15
        CMP     #10
        BCC     PHEX2
        ADC     #6
PHEX2:  ADC     #'0'
        JMP     PUTC

        ORG     $1873
        JMP     LOADF           ; $1873: load

; ---- READPT: read a paper tape, from the terminal or from a file. The carry is on if it is wrong
READPT: JSR     GETC            ; everything before a ; is nothing
        BCS     READP9
        CMP     #';'
        BNE     READPT
        LDA     #0
        STA     CHKL
        STA     CHKH
        JSR     GBYTE           ; how many bytes?
        BCS     READP9
        STA     COUNTB
        JSR     GBYTE           ; and where to
        BCS     READP9
        STA     TMPX
        JSR     GBYTE
        BCS     READP9
        LDX     COUNTB
        BEQ     READP4          ; none: it is the last line, and that was how many lines there were
        LDX     ID              ; number $FF: not where the file says, but one after the other from SAL on
        INX
        BEQ     READP2
        STA     POINTL
        LDA     TMPX
        STA     POINTH
READP2: LDA     POINTH          ; page $FE is the machine's own
        CMP     #$FE
        BEQ     READP8
        JSR     GBYTE
        BCS     READP9
        LDY     #0
        STA     (POINTL),Y
        JSR     INCPT
        DEC     COUNTB
        BNE     READP2
        JSR     READP5
        BCC     READPT
READP9: RTS
READP4: LDA     TMPX
READP5: JSR     HEX2            ; is the sum right?
        BCS     READP9
        CMP     CHKH
        BNE     READP8
        JSR     HEX2
        BCS     READP9
        CMP     CHKL
        BNE     READP8
        CLC
        RTS
READP8: SEC
        RTS
; ---- GETC: A = the next character of the paper tape. The carry is on after the last of a file
GETC:   BIT     DEVICE
        BPL     BYTE
        DB      IN
        CLC
        RTS

        ORG     $1925
        LDA     #0              ; $1925: it went well. The digits show 0000
        BEQ     ENDS
        LDA     #$FF            ; $1929: it did not: FFFF
ENDS:   STA     POINTL
        STA     POINTH
        JMP     START

; ---- BYTE: A = the next byte of the file. If there are no more, the carry is on
BYTE:   JSR     COUNT1
        BEQ     BYTE2
        DB      GET
        RTS                     ; (the carry is on if the card did not do it)
BYTE2:  SEC
        RTS
; ---- One more byte. Z is on if COUNT, of three bytes, comes to 0
COUNT1: INC     COUNT
        BNE     COUNT2
        INC     COUNT+1
        BNE     COUNT2
        INC     COUNT+2
COUNT2: RTS

; ---- LOADF: load the file whose number is in ID. 00 is the first there is
;      And FF, which on a KIM-1 means "not to where the tape says, but to where SAL says", is the file whose number is in EAL: a load has
;      no other use for that. Afterwards VEB+1 has the address after the last byte, as it does there: BASIC wants to know
LOADF:  CLD
        LDA     #0
        STA     DEVICE
        LDA     ID
        CMP     #$FF
        BNE     LOADF0
        LDA     EAL
LOADF0: JSR     FIND
        BCS     LOADF9
        LDA     SAL             ; (for number $FF)
        STA     POINTL
        LDA     SAL+1
        STA     POINTH
        LDX     #0              ; COUNT = - 1 - the file's length: so it is 0 when the bytes are gone
LOADF1: LDA     ENTRY+13,X
        EOR     #$FF
        STA     COUNT,X
        INX
        CPX     #3
        BNE     LOADF1
        LDA     FILE
        LDX     #0
        DB      READ
        JSR     READPT
        PHP
        DB      DONE
        PLP
        BCS     LOADF9
        LDA     POINTL
        STA     VEB+1
        LDA     POINTH
        STA     VEB+2
        JMP     $1925
LOADF9: JMP     $1929

; ---- SAVEF: save the bytes from SAL to EAL. A file with that number is written over, and keeps its name
SAVEF:  CLD
        LDA     #0
        STA     DEVICE
        STA     COUNT
        STA     COUNT+1
        STA     COUNT+2
        LDX     ID              ; 00 and FF are no file's number
        BEQ     LOADF9
        INX
        BEQ     LOADF9
        LDA     EAL
        STA     ENDL
        LDA     EAL+1
        STA     ENDL+1
        LDA     SAL
        STA     POINTL
        LDA     SAL+1
        STA     POINTH
        LDA     POINTL          ; is there anything to save?
        CMP     ENDL
        LDA     POINTH
        SBC     ENDL+1
        BCS     LOADF9
        LDA     ID
        JSR     FIND
        BCC     SAVEF3
        LDA     FREE            ; there is none: the first free place, if there is one, and the number and .PTP
        BEQ     LOADF9
        STA     FILE
        LDA     WANT
        STA     ENTRY
        LDA     WANT+1
        STA     ENTRY+1
        LDX     #4
SAVEF2: LDA     KIND,X          ; (.PTP and the 0 after it)
        STA     ENTRY+2,X
        DEX
        BPL     SAVEF2
SAVEF3: LDA     FILE
        LDX     #0
        DB      WRITE
        JSR     WRITEPT
        BCS     LOADF9
        LDA     #0              ; a 0 follows the last byte of every file, and is not counted
        DB      PUT
        BCS     LOADF9
        DB      DONE
        JSR     DIRSEC          ; now its entry. The sector of the directory that it is in comes to BUFFER,
        DB      READ
        LDY     #0
SAVEF4: DB      GET
        BCS     SAVEF9
        STA     BUFFER,Y
        INY
        BNE     SAVEF4
        DB      DONE
        LDA     COUNT
        STA     ENTRY+13
        LDA     COUNT+1
        STA     ENTRY+14
        LDA     COUNT+2
        STA     ENTRY+15
        LDA     FILE            ;   the entry is changed there,
        ASL     A
        ASL     A
        ASL     A
        ASL     A
        TAY
        LDX     #0
SAVEF5: LDA     ENTRY,X
        STA     BUFFER,Y
        INY
        INX
        CPX     #16
        BNE     SAVEF5
        JSR     DIRSEC          ;   and it goes back. Only half a sector is entries, and DONE fills up the rest with zeros
        DB      WRITE
        LDY     #0
SAVEF6: LDA     BUFFER,Y
        DB      PUT
        BCS     SAVEF9
        INY
        BNE     SAVEF6
        DB      DONE
        JMP     $1925
SAVEF9: JMP     $1929
; ---- DIRSEC: A and X = the sector of the directory that FILE's entry is in
DIRSEC: LDA     FILE
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        TAX
        LDA     #0
        RTS

; ---- WRITEPT: the bytes from POINT to ENDL, less one, as a paper tape
WRITEPT:
        LDA     #0
        STA     LINES
        STA     LINES+1
WRITE1: JSR     SEMI
        SEC                     ; how many are left? 24 in a line at the most
        LDA     ENDL
        SBC     POINTL
        TAX
        LDA     ENDL+1
        SBC     POINTH
        BNE     WRITE2
        CPX     #24
        BCC     WRITE3
WRITE2: LDX     #24
WRITE3: STX     COUNTB
        TXA
        BEQ     WRITE6
        JSR     PBYTE
        LDA     POINTH
        JSR     PBYTE
        LDA     POINTL
        JSR     PBYTE
WRITE4: LDY     #0
        LDA     (POINTL),Y
        JSR     PBYTE
        JSR     INCPT
        DEC     COUNTB
        BNE     WRITE4
        JSR     SUM
        INC     LINES
        BNE     WRITE1
        INC     LINES+1
        BNE     WRITE1          ; always
WRITE6: JSR     PBYTE           ; the last line: no bytes, and how many lines there were
        LDA     LINES+1
        JSR     PBYTE
        LDA     LINES
        JSR     PBYTE
SUM:    LDA     CHKH            ; the sum, and the end of a line
        JSR     PHEX
        LDA     CHKL
        JSR     PHEX
        LDA     #$0D
        JSR     PUTC
        LDA     #$0A
        BNE     PUTC            ; always
SEMI:   LDA     #0
        STA     CHKL
        STA     CHKH
        LDA     #';'
; ---- PUTC: the character A goes to the paper tape. The carry is on if the card did not take it: only the last time counts, for a card
;      that has failed goes on failing
PUTC:   BIT     DEVICE
        BMI     PUTC1
        DB      PUT
        JMP     COUNT1
PUTC1:  DB      OUT
        CLC
        RTS

; ---- LISTF: the names of the files
LISTF:  JSR     CRLF
        JSR     FIRST
        BCS     LISTF9
LISTF1: JSR     NEXT
        JSR     ISPTP
        BNE     LISTF3
        LDX     #0
LISTF2: LDA     ENTRY,X
        BEQ     LISTF4
        JSR     OUTCH
        INX
        BNE     LISTF2
LISTF4: JSR     CRLF
LISTF3: LDA     FILE
        CMP     #255
        BNE     LISTF1
        DB      DONE
        RTS
LISTF9: LDX     #M_CARD-TEXTS
        JMP     SAY

; ---- FIND the file whose number is A. The carry is off if it is there: then its entry is in ENTRY, and its place in FILE. If not,
;      FREE is the first place that is free, or 0
FIND:   STA     NUMBER
        LDX     #0              ; the number, as the two characters that a name starts with
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        JSR     FIND8
        LDA     NUMBER
        AND     #15
        JSR     FIND8
        JSR     FIRST
        BCS     FIND9
FIND1:  JSR     NEXT
        LDA     ENTRY
        BNE     FIND2
        LDA     FREE
        BNE     FIND4
        LDA     FILE
        STA     FREE
        BNE     FIND4           ; always
FIND2:  JSR     ISPTP
        BNE     FIND4
        LDA     NUMBER          ; 00: any
        BEQ     FIND3
        LDA     ENTRY
        CMP     WANT
        BNE     FIND4
        LDA     ENTRY+1
        CMP     WANT+1
        BNE     FIND4
FIND3:  DB      DONE
        CLC
        RTS
FIND4:  LDA     FILE
        CMP     #255
        BNE     FIND1
        DB      DONE
FIND9:  SEC
        RTS
FIND8:  CMP     #10
        BCC     FIND7
        ADC     #6
FIND7:  ADC     #'0'
        STA     WANT,X
        INX
        RTS

; ---- FIRST: start the card, and see that it is one of ours: the first entry of the directory says so. The carry is on if not
FIRST:  DB      CARD
        BCS     FIRST9
        LDA     #0
        STA     FREE
        LDX     #$FF
        STX     FILE
        TAX
        DB      READ
        JSR     NEXT
        LDA     ENTRY
        CMP     #'B'
        BNE     FIRST8
        LDA     ENTRY+1
        CMP     #'1'
        BNE     FIRST8
        CLC
        RTS
FIRST8: DB      DONE
        SEC
FIRST9: RTS
; ---- NEXT: the next entry to ENTRY, and its place to FILE. There are 16 in a sector, and they fill half of it
NEXT:   INC     FILE
        LDA     FILE
        AND     #15
        BNE     NEXT1
        DB      DONE
NEXT1:  LDX     #0
NEXT2:  DB      GET
        BCS     NEXT4
        CPX     #13
        BCS     NEXT3
        CMP     #'a'            ; small letters in a name are capitals
        BCC     NEXT3
        CMP     #'z'+1
        BCS     NEXT3
        AND     #$DF
NEXT3:  STA     ENTRY,X
        INX
        CPX     #16
        BNE     NEXT2
        RTS
NEXT4:  LDA     #0              ; the card has failed: that is no entry, and there are no more
        STA     ENTRY
        LDX     #255
        STX     FILE
        RTS
; ---- ISPTP: Z is on if the name in ENTRY ends in .PTP. X = its length then
ISPTP:  LDX     #$FF
ISPTP1: INX
        CPX     #13
        BCS     ISPTP9
        LDA     ENTRY,X
        BNE     ISPTP1
        LDY     #3
        CPX     #4
        BCC     ISPTP9
ISPTP2: LDA     ENTRY-1,X
        CMP     KIND,Y
        BNE     ISPTP9
        DEX
        DEY
        BPL     ISPTP2
        LDA     #0
        RTS
ISPTP9: LDA     #1
        RTS
KIND:   DB      '.PTP',0

; ============================================================
;  Stopping a program, and starting one
; ============================================================
        ORG     $1C00
        STA     ACC             ; $1C00, SAVE: where ST, SST and BRK go. On the stack are the flags and the PC
        PLA
        STA     PREG
        PLA                     ; $1C05: a program that comes here with JSR stops, and shows where
        STA     PCL
        STA     POINTL
        PLA
        STA     PCH
        STA     POINTH
        STY     YREG
        STX     XREG
        TSX
        STX     SPUSER
        CLD
        JMP     START
        ORG     $1C1C
        JMP     (NMIV)          ; $FFFA goes here,
        JMP     (IRQV)          ; $FFFE here,
RESET:  LDX     #$FF            ;   and RS here: $1C22
        TXS
        STX     SPUSER
        STX     MODE
        JSR     INIT1
        DB      STRAP           ; clear the screen, and say hello
        DB      SETSTRAP
        JSR     HELLO
        JMP     START
; ---- Digits typed on the keypad
FIGURE: LDY     #0
        LDX     #4
        BIT     MODE
        BPL     FIGUR0
        JMP     FIGUR2
FIGUR0: PHA
        LDA     (POINTL),Y      ; into the byte
FIGUR1: ASL     A
        DEX
        BNE     FIGUR1
        STA     (POINTL),Y
        PLA
        ORA     (POINTL),Y
        STA     (POINTL),Y
        RTS

        ORG     $1C4F
START:  LDX     SPUSER          ; $1C4F: a program that is done comes here. The stack as the program left it
        TXS
        JSR     INIT1
        DB      STRAP
        BEQ     KEYPAD
        JMP     TELE
        ORG     $1C64
; ---- The keypad. $1C64
KEYPAD: JSR     SCAND           ; wait until every key is up,
        DB      MONKEY
        CMP     #$FF
        BNE     KEYPAD
KEY1:   JSR     SCAND           ;   then until one is down,
        DB      MONKEY
        CMP     #$FF
        BEQ     KEY1
        STA     CHAR
        JSR     SCAND           ;   and still is, 3 thousandths of a second later
        DB      MONKEY
        CMP     CHAR
        BNE     KEY1
        CMP     #16
        BCS     KEY2
        JSR     FIGURE
        JMP     KEYPAD
KEY2:   BNE     KEY3
        LDA     #$FF            ; AD: digits go into the address
        BNE     KEY4
KEY3:   CMP     #17
        BNE     KEY5
        LDA     #0              ; DA: into the byte
KEY4:   STA     MODE
        JMP     KEYPAD
KEY5:   CMP     #18
        BNE     KEY6
        JSR     INCPT           ; +
        JMP     KEYPAD
KEY6:   CMP     #19
        BNE     KEY7
        JMP     GOEXEC          ; GO
KEY7:   CMP     #20
        BNE     KEY8
        JSR     SHOWPC          ; PC
        JMP     KEYPAD
KEY8:   CMP     #23
        BNE     KEY9
        JSR     DECPT           ; -
        JMP     KEYPAD
KEY9:   CMP     #24
        BNE     KEYPAD          ; (ST and SST: the ROM has done them)
        LDA     #1              ; Tab: the terminal becomes a teletype
OTHER:  DB      SETSTRAP
        JSR     HELLO
        JMP     START
SHOWPC: LDA     PCL
        STA     POINTL
        LDA     PCH
        STA     POINTH
        RTS
DECPT:  LDA     POINTL
        BNE     DECPT1
        DEC     POINTH
DECPT1: DEC     POINTL
        RTS
FIGUR2: ASL     POINTL          ; into the address. What falls out at the top is gone
        ROL     POINTH
        DEX
        BNE     FIGUR2
        ORA     POINTL
        STA     POINTL
        RTS

; ---- The teletype. What is typed goes into INH and INL, until a key says what to do with it
TELE:   JSR     SHOW
TELE1:  LDA     #0
        STA     INL
        STA     INH
TELE2:  JSR     GETCH
        CMP     #$0D            ; Return: the next address
        BEQ     TNEXT
        CMP     #$0A            ; line feed (Ctrl-J): the one before
        BEQ     TBACK
        CMP     #9              ; Tab: back to the digits
        BEQ     TTAB
        CMP     #8              ; Backspace, and Delete, which is what a teletype's RUB OUT sends: forget what was typed
        BEQ     TRUB
        CMP     #$7F
        BEQ     TRUB
        CMP     #' '
        BEQ     TOPEN
        CMP     #'.'
        BEQ     TSTORE
        JSR     PACK
        BEQ     TELE2           ; it was 0 to F
        AND     #$DF
        CMP     #'G'
        BEQ     TGO
        CMP     #'L'
        BEQ     TLOAD
        CMP     #'Q'
        BEQ     TDUMP
        CMP     #'R'
        BEQ     TSTEP
        CMP     #'P'
        BEQ     TPC
        CMP     #'T'
        BNE     TELE2           ; anything else is nothing
        JSR     LISTF
        JMP     TELE
TNEXT:  JSR     INCPT
        JMP     TELE
TBACK:  JSR     DECPT
        JMP     TELE
TTAB:   LDA     #0
        JMP     OTHER
TRUB:   JSR     HELLO
        JMP     TELE
TOPEN:  JSR     OPEN
        JMP     TELE
TSTORE: LDY     #0
        LDA     INL
        STA     (POINTL),Y
        JMP     TNEXT
TGO:    JMP     GOEXEC
TPC:    JSR     SHOWPC
        JMP     TELE
TSTEP:  DB      SWITCH          ; A = 0: it is off now
        JSR     SAYSST
        JMP     TELE
TLOAD:  JMP     TAPEIN
TDUMP:  JMP     TAPEOUT

        ORG     $1DC8
GOEXEC: LDX     SPUSER          ; $1DC8: into the program at POINT, with its registers
        TXS
        LDA     POINTH
        PHA
        LDA     POINTL
        PHA
        LDA     PREG
        PHA
        LDX     XREG
        LDY     YREG
        LDA     ACC
        DB      RESUME

; ---- SHOW: the address and its byte, on a new line
SHOW:   JSR     CRLF
        JSR     PRTPNT
        JSR     OUTSP
        LDY     #0
        LDA     (POINTL),Y
        JSR     PRTBYT
        JMP     OUTSP

; ============================================================
;  Routines that programs call
; ============================================================
        ORG     $1E1E
PRTPNT: LDA     POINTH          ; $1E1E: print the address
        JSR     PRTBYT
        LDA     POINTL
        JMP     PRTBYT
        ORG     $1E2F
CRLF:   LDA     #$0D            ; $1E2F: a new line
        JSR     OUTCH
        LDA     #$0A
        JMP     OUTCH
        ORG     $1E3B
PRTBYT: STA     TEMP            ; $1E3B: print A as two digits. A is as it was afterwards
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        JSR     HEXTA
        LDA     TEMP
        JSR     HEXTA
        LDA     TEMP
        RTS
HEXTA:  AND     #15             ; $1E4C: print the low half of A as a digit
        CMP     #10
        BCC     HEXTA1
        ADC     #6
HEXTA1: ADC     #'0'
        JMP     OUTCH
        ORG     $1E5A
GETCH:  DB      IN              ; $1E5A: A = the next character that is typed. X stays
        LDY     #$FF
        RTS
        ORG     $1E88
INITS:  LDX     #1              ; $1E88
        STX     MODE
INIT1:  CLD                     ; $1E8C: the port ready for the teletype, and no decimal mode
        SEI
        LDX     #0              ; $1E8E
        STX     PADD
        LDX     #7
        STX     SBD
        RTS
        ORG     $1E9E
OUTSP:  LDA     #' '            ; $1E9E: print a space
OUTCH:  DB      OUT             ; $1EA0: print A. X stays
        LDY     #$FF
        RTS
        ORG     $1EFE
AK:     DB      ANYKEY          ; $1EFE: is a key down? Z is on if not
        RTS
        ORG     $1F19
SCAND:  LDY     #0              ; $1F19: the address, and the byte that is there, in the digits
        LDA     (POINTL),Y
        STA     INH
SCANDS: LDA     #$7F            ; $1F1F: $FB, $FA and $F9 in the digits. Then as at $1F3D
        STA     PADD
        DB      SCAN
        LDX     #$15
        BNE     DARK            ; always
        ORG     $1F3D
DARK:   STX     SBD             ; $1F3D: the end of a program's own row of digits. X is what comes after the last
KEYIN:  LDA     #0              ; $1F40: the port ready for the keys, and is one down? Z is on if not
        STA     PADD
        DB      ANYKEY
        RTS
        ORG     $1F48
CONVD:  STY     TEMP            ; $1F48: the figure A in the digit X
        TAY
        LDA     TABLE,Y
        DB      DIGIT           ; $1F4E: what A says in the digit X. For half a thousandth of a second
        INX
        INX                     ; X is the next digit,
        LDY     TEMP            ;   and Y as the caller left it in TEMP
        RTS
        ORG     $1F63
INCPT:  INC     POINTL          ; $1F63: the next address
        BNE     INCPT1
        INC     POINTH
INCPT1: RTS
GETKEY: DB      WHICH           ; $1F6A: A = which key is down: 0 to F, AD 10, DA 11, + 12, GO 13, PC 14, and 15 for none
        RTS
        ORG     $1F91
CHK:    CLC                     ; $1F91: A to the sum
        ADC     CHKL
        STA     CHKL
        BCC     CHK1
        INC     CHKH
CHK1:   RTS
        ORG     $1F9D
GETBYT: DB      IN              ; $1F9D: A = two characters that are typed, as a byte. (Not with JSR GETCH: the ROM looks at who
        JSR     PACK            ;   called, to see whether Ctrl-Z has a program to stop)
        DB      IN
        JSR     PACK
        LDA     INL
        RTS
        ORG     $1FAC
PACK:   JSR     TOHEX           ; $1FAC: if A is a digit, 0 to F, it goes into INH and INL from the right, and Z is on
        BCS     PACK2
        LDY     #4
PACK1:  ASL     INL
        ROL     INH
        DEY
        BNE     PACK1
        ORA     INL
        STA     INL
        LDA     #0
PACK2:  ORA     #0              ; (if not: A is what it was, or a small letter as a capital. It is not 0, and Z says so: after
        RTS                     ;   TOHEX alone Z is on for a G, which is one more than F)
        ORG     $1FCC
OPEN:   LDA     INL             ; $1FCC: what was typed becomes the address
        STA     POINTL
        LDA     INH
        STA     POINTH
        RTS

        ORG     $1FE7
TABLE:                          ; $1FE7: what to light for 0 to F. Bit 0 is the top, and then round, and 6 is the middle. Bit 7 is
        DB      $BF,$86,$DB,$CF,$E6,$ED,$FD,$87  ;   on in all of them: these are the numbers of the alphabet in The First Book of KIM
        DB      $FF,$EF,$F7,$FC,$B9,$DE,$F9,$F1
        ORG     $1FFA
        DW      $1C1C           ; NMI: ST and SST
        DW      $1C22           ; RS
        DW      $1C1F           ; BRK

