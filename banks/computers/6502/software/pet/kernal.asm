; ============================================================
;  The kernal of our PET: the screen and its editor, the keys, the clock and the files, for him who has not got Commodore's ROMs.
;  In front of it is Microsoft's BASIC, from their own source, made for a PET as they made it in 1978. tools/build_pet.py puts the two together,
;  and the file is PETOURS.ROM.
;
;  ALL OF THIS IS WRITTEN NEW. Microsoft's source says which calls it makes ($FFC0 to $FFE7) and which cells it shares with them, and what
;  each has to do. Books about the PET say what its keys do, and which cells programs look at. Nobody has looked into Commodore's ROM for this.
;  So a program that calls routines in the middle of that ROM, by their addresses, does not run here. One that uses the table at
;  the end does. There are four exceptions. Two are $E455 and $E62E: games that have put their own interrupt in front of the PET's go on
;  there. That is known from the games, which say JMP $E455. The other two are for programs in C: see below.
;
;  system.asm is there too, at $9800: the keyboard's wires, and the disk drive.
; ============================================================

; ---- cells that programs know
TIME    EQU     $8D             ; three bytes, the high one first: 60ths of a second since midnight
IRQV    EQU     $90             ; where to go at an interrupt,
BRKV    EQU     $92             ;   at a BRK,
NMIV    EQU     $94             ;   and when the button is pressed that a PET has not got
ST      EQU     $96             ; how it went with a file: 64 is its end, 2 nothing came, 16 VERIFY found a difference, 128 no such device
LSTX    EQU     $97             ; the key that is down, 255 if none (PEEK(151))
SFDX    EQU     $98             ;   and 1 if SHIFT is (PEEK(152))
STKEY   EQU     $9B             ; the row of keys that STOP is in: $EF if it is down
VERCK   EQU     $9D             ; 1: VERIFY, and not LOAD
NDX     EQU     $9E             ; how many keys wait in KEYD (158)
RVS     EQU     $9F             ; not 0: what is printed is in reverse (159)
INDX    EQU     $A1             ; the line that is read: its length,
LXSP    EQU     $A3             ;   and the row and the column where it began
LXCL    EQU     $A4
SROW    EQU     $A5             ; the row of keys that is looked at. (Nobody else may use it: this happens in the middle of everything)
BLNSW   EQU     $A7             ; 0: the cursor flashes (167)
BLNCT   EQU     $A8             ;   how long until it changes,
GDBLN   EQU     $A9             ;   the sign that is under it,
BLNON   EQU     $AA             ;   and 1 if it is to be seen just now
CRSW    EQU     $AC             ; 1: a line has been typed, and is being read
LDTND   EQU     $AE             ; how many files are open
DFLTN   EQU     $AF             ; where input comes from: 0, the keyboard,
DFLTO   EQU     $B0             ;   and where output goes: 3, the screen
LROW    EQU     $B3             ; the row where the cursor's line begins
TMP     EQU     $B4
TMP2    EQU     $B5
SAL     EQU     $B6             ; from a row,
EAL     EQU     $C7             ;   to a row
PNT     EQU     $C4             ; the screen's line that the cursor is in: its address,
PNTR    EQU     $C6             ;   and the column there, 0 to 79 (198)
EAX     EQU     $C9             ; where LOAD and SAVE are
QTSW    EQU     $CD             ; 1: between quotes (205)
FNLEN   EQU     $D1             ; a file: the length of its name,
LA      EQU     $D2             ;   its number,
SA      EQU     $D3             ;   its secondary address,
FA      EQU     $D4             ;   its device,
LNMX    EQU     $D5             ; the last column of the cursor's line: 39, or 79 if it is two rows long
TBLX    EQU     $D8             ; the cursor's row (216)
DATAX   EQU     $D9             ; what is printed just now
FNADR   EQU     $DA             ;   and where its name is
INSRT   EQU     $DC             ; how many signs more go into what INST made room for
LDTB1   EQU     $E0             ; 25 bytes: the high half of each row's address. Bit 7 is off if the row is the second one of its line
LAT     EQU     $0251           ; the open files, 10 at most: their numbers,
FAT     EQU     $025B           ;   devices,
SAT     EQU     $0265           ;   and secondary addresses
KEYD    EQU     $026F           ; the keys that wait, 10 at most
PIA     EQU     $E810           ; the keyboard: which row,
PIAB    EQU     $E812           ;   and its eight keys. A 0 is one that is down
PIAF    EQU     $E813
VIAP    EQU     $E84C

PAST    EQU     $22             ; no code of the 6502's. To the ROM it says: a tick of time, half a thousandth of a second, has gone by

; ---- what system.asm has for us
KEYWAIT EQU     $9809
TALK    EQU     $980C
LISTEN  EQU     $980F
SECOND  EQU     $9812
TKSA    EQU     $9815
CIOUT   EQU     $9818
UNTLK   EQU     $981B
UNLSN   EQU     $981E
ACPTR   EQU     $9821
DSTAT   EQU     $9824
KEYTAB  EQU     $9827

; What comes from Microsoft's source: INIT READY CURLIN CHRGOT CHKCOM GETBYT FRMEVL FRMNUM FRESTR GETADR INDEX CHANNL STKINI ERR ERRFIN STOPB (its
; STOP) FINI LNKPRG STXTPT RESTOR NEWSTT TXTTAB VARTAB LINNUM SNERR STROUT REDDY. tools/build_pet.py hands them over

; ---- Two doors into the middle of a PET's ROM that games know. One that has an interrupt of its own does its work, and then jumps to where the
;      vector at $90 pointed when the PET was switched on. But many do not look there, and have the address in them. It is $E455 in the PET of 1980,
;      with BASIC 4, and $E62E in the one before. Three bytes further on the clock has been counted, and who has done that himself comes in there.
;      The games say so, not the ROM: their JMPs go to $E455 and $E631
        ORG     $E455
IRQ:    JSR     UDTIM
        JMP     IRQ0
        ORG     $E62E
        JSR     UDTIM
        JMP     IRQ0

; ---- And two for programs in C. The library of cc65 opens and closes a file there, for the PET has no jump for it that leaves BASIC out. Which PET
;      it is the library sees at $FFFB, and $FD is the one of 1980. All of that is from cc65's own files, libsrc/pet/kopen.s and kclose.s, and
;      petfall is such a program: it prints the score at its end, and for that it opens the screen as a file. The doors are $F563 and $F2E2, in the
;      middle of the code below

        ORG     $F000
; ============================================================
;  The start
; ============================================================
RESET:  SEI
        CLD
        LDX     #$FF
        TXS
        LDA     #0
        TAX
RESET1: STA     $00,X
        STA     $0200,X
        STA     $0300,X
        INX
        BNE     RESET1
        LDX     #5
RESET2: LDA     VECT,X
        STA     IRQV,X
        DEX
        BPL     RESET2
        LDA     #$0F            ; four wires out, for the row of keys
        STA     PIA+1
        STA     PIA
        LDA     #$0C
        STA     VIAP
        LDA     #3
        STA     DFLTO
        LDA     #$FF
        STA     LSTX
        STA     STKEY
        LDA     #20
        STA     BLNCT
        STA     BLNSW           ; (no cursor while nobody waits for a key)
        JSR     CLEAR
        LDA     PIAB            ; an interrupt from before is forgotten
        LDA     #$3D
        STA     PIAF
        CLI
        JMP     INIT
VECT:   DW      IRQ,READY,READY

; ============================================================
;  60 times a second
; ============================================================
IRQHDL: PHA                     ; the 6502 comes here by way of $FFFE, for BRK as well
        PHX
        PHY
        TSX
        LDA     $0104,X
        AND     #$10
        BNE     IRQH1
        JMP     (IRQV)
IRQH1:  JMP     (BRKV)

IRQ0:   LDA     BLNSW           ; the cursor: every 20 of them it is turned into its reverse, and back
        BNE     IRQ2
        DEC     BLNCT
        BNE     IRQ2
        LDA     #20
        STA     BLNCT
        LDY     PNTR
        LDA     (PNT),Y
        LDX     BLNON
        BNE     IRQ1
        STA     GDBLN
IRQ1:   EOR     #$80
        STA     (PNT),Y
        TXA
        EOR     #1
        STA     BLNON
IRQ2:   LDA     PIAB            ; (reading the port says that the interrupt has been seen)
        JSR     SCNKEY
        PLY
        PLX
        PLA
        RTI

; ---- UDTIM: the clock. At midnight it is 0 again
UDTIM:  INC     TIME+2
        BNE     UDTIM1
        INC     TIME+1
        BNE     UDTIM1
        INC     TIME
UDTIM1: LDA     TIME+2          ; 5,184,000 is $4F1A00
        BNE     UDTIM2
        LDA     TIME+1
        CMP     #$1A
        BNE     UDTIM2
        LDA     TIME
        CMP     #$4F
        BNE     UDTIM2
        STZ     TIME
        STZ     TIME+1
UDTIM2: RTS

; ---- SCNKEY: which key is down? Ten rows of eight, and the first that is found counts. Its character goes into KEYD, once
SCNKEY: LDX     #9              ; nearly always there is none at all: a quick look at all ten rows
SCN0:   STX     PIA
        LDA     PIAB
        CMP     #$FF
        BNE     SCN00
        DEX
        BPL     SCN0
        STA     LSTX            ; (A is $FF: no key, and no STOP)
        STA     STKEY
        STZ     SFDX
        RTS
SCN00:  LDY     #0              ; SHIFT comes first: one is in row 8 at the left, one at the right
        LDA     #8
        STA     PIA
        LDA     PIAB
        EOR     #$FF
        AND     #$21
        BEQ     SCN1
        INY
SCN1:   STY     SFDX
        LDX     #0
        STX     SROW             ; the row
SCN2:   LDA     SROW
        STA     PIA
        LDA     PIAB
        LDY     #8
SCN3:   LSR     A
        BCS     SCN4
        PHA
        LDA     KEYTAB,X
        CMP     #2              ; (1 is SHIFT, and $FF nothing at all)
        BCC     SCN5
        CMP     #$80
        BCC     SCN6
SCN5:   PLA
SCN4:   INX
        DEY
        BNE     SCN3
        INC     SROW
        LDA     SROW
        CMP     #10
        BNE     SCN2
        LDA     #$FF            ; none
        STA     LSTX
        BNE     SCN8
SCN6:   PLY                     ; A is the key
        CMP     LSTX
        BEQ     SCN8            ; it was down before
        STA     LSTX
        LDX     SFDX
        BEQ     SCN7
        ORA     #$80
SCN7:   LDX     NDX
        CPX     #10
        BCS     SCN8
        STA     KEYD,X
        INC     NDX
SCN8:   LDA     #9              ; and the row with STOP, for STOP
        STA     PIA
        LDA     PIAB
        STA     STKEY
        RTS

; ============================================================
;  The screen. A line of BASIC's may be two rows long: then LDTB1 says so, and LNMX is 79
; ============================================================

; ---- SETPNT: the cursor is in the row TBLX, in the column A of the screen, 0 to 39. Find the line, and its address
SETPNT: LDX     TBLX
        LDY     LDTB1,X
        BMI     SETP1
        ADC     #40             ; (the carry is off: it comes from no addition)
        DEX
SETP1:  STA     PNTR
        STX     LROW
        LDA     LDTB2,X
        STA     PNT
        LDA     LDTB1,X
        STA     PNT+1
        LDY     #39
        CPX     #24
        BEQ     SETP2
        LDA     LDTB1+1,X
        BMI     SETP2
        LDY     #79
SETP2:  STY     LNMX
        RTS
; ---- COLUMN: A = the screen's column that the cursor is in. The carry is off afterwards
COLUMN: LDA     PNTR
        CMP     #40
        BCC     COLUM1
        SBC     #40
        CLC
COLUM1: RTS
LDTB2:  DB      <$8000,<$8028,<$8050,<$8078,<$80A0,<$80C8,<$80F0,<$8118,<$8140,<$8168,<$8190,<$81B8,<$81E0
        DB      <$8208,<$8230,<$8258,<$8280,<$82A8,<$82D0,<$82F8,<$8320,<$8348,<$8370,<$8398,<$83C0
LDTB1H: DB      $80,$80,$80,$80,$80,$80,$80,$81,$81,$81,$81,$81,$81,$82,$82,$82,$82,$82,$82,$82,$83,$83,$83,$83,$83

CLEAR:  LDX     #24
CLEAR1: LDA     LDTB1H,X
        STA     LDTB1,X
        DEX
        BPL     CLEAR1
        LDX     #0
        LDA     #' '
CLEAR2: STA     $8000,X
        STA     $8100,X
        STA     $8200,X
        STA     $82E8,X
        INX
        BNE     CLEAR2
HOME:   STZ     TBLX
        LDA     #0
        CLC
        JMP     SETPNT

; ---- BSOUT, $FFD2: A is printed, or goes to a file. A, X and Y are kept
BSOUT:  PHA
        LDA     DFLTO
        CMP     #3
        BNE     BSOUT1
        PLA
        PHA
        PHX
        PHY
        JSR     PRT
        PLY
        PLX
        PLA
        CLC
        RTS
BSOUT1: PLA
        JMP     CIOUT

; ---- PRT: A goes onto the screen, or moves the cursor
PRT:    STA     DATAX
        CMP     #0
        BMI     PRTHI
        CMP     #$20
        BCC     PRTCTL
        CMP     #$60            ; $20 to $5F, and $60 to $7F are $C0 to $DF once more
        BCC     PRT1
        AND     #$5F
        BNE     PRT2
PRT1:   AND     #$3F
PRT2:   JSR     QUOTE
PRTSGN: LDX     RVS
        BEQ     PRT3
PRTREV: ORA     #$80
PRT3:   LDX     INSRT
        BEQ     PRT4
        DEC     INSRT
PRT4:   LDY     PNTR
        STA     (PNT),Y
        JMP     ADVANCE
PRTHI:  CMP     #$FF            ; pi has two codes
        BNE     PRTH1
        LDA     #$DE
PRTH1:  AND     #$7F
        CMP     #$20
        BCC     PRTCTH
        ORA     #$40
        BNE     PRTSGN
; control characters from $80 on
PRTCTH: LDA     DATAX
        CMP     #$8D
        BEQ     NEWLINE
        CMP     #$94
        BNE     PRTC1
        JMP     INSERT
PRTC1:  LDX     QTSW            ; between quotes they are only signs, in reverse
        BNE     PRTC2
        LDX     INSRT
        BEQ     PRTC3
PRTC2:  AND     #$1F
        ORA     #$40
        BNE     PRTREV
PRTC3:  CMP     #$91
        BNE     PRTC11
        JMP     UP
PRTC11: CMP     #$9D
        BNE     PRTC12
        JMP     LEFT
PRTC12: CMP     #$93
        BNE     PRTC4
        JMP     CLEAR
PRTC4:  CMP     #$92
        BNE     PRTC5
        STZ     RVS
PRTC5:  CMP     #$8E
        BNE     PRTC6
        LDA     #$0C            ; capitals and graphics
        STA     VIAP
PRTC6:  RTS
; and those below $20
PRTCTL: CMP     #13
        BEQ     NEWLINE
        LDX     INSRT
        BNE     PRTC7
        CMP     #$14
        BNE     PRTC8
        JMP     DELETE
PRTC8:  LDX     QTSW
        BEQ     PRTC9
PRTC7:  CMP     #10             ; (a line feed is nothing here, ever)
        BEQ     PRTC6
        BNE     PRTREV
PRTC9:  CMP     #$11
        BEQ     DOWN
        CMP     #$1D
        BEQ     RIGHT
        CMP     #$13
        BNE     PRTC13
        JMP     HOME
PRTC13: CMP     #$12
        BNE     PRTC10
        STA     RVS
PRTC10: CMP     #$0E
        BNE     PRTC6
        STA     VIAP            ; small letters and capitals
        RTS

; ---- QUOTE: A is the code of a sign. At a quote, what comes after it is another thing
QUOTE:  CMP     #$22
        BNE     QUOTE1
        PHA
        LDA     QTSW
        EOR     #1
        STA     QTSW
        PLA
QUOTE1: RTS

NEWLINE: STZ    PNTR            ; RETURN: to the start of the next line
        STZ     INSRT
        STZ     QTSW
        STZ     RVS
        LDX     LROW
        LDA     LNMX
        CMP     #40
        BCC     NEWL1
        INX
NEWL1:  STX     TBLX
DOWN:   JSR     COLUMN
DOWN1:  LDX     TBLX
        CPX     #24
        BNE     DOWN2
        PHA
        JSR     SCROLL
        PLA
DOWN2:  INC     TBLX
        CLC
        JMP     SETPNT
UP:     JSR     COLUMN
        LDX     TBLX
        BEQ     UP1
        DEC     TBLX
        JMP     SETPNT
RIGHT:  JSR     COLUMN
        INC     A
        CMP     #40
        BCS     RIGHT1
        JMP     SETPNT
RIGHT1: LDA     #0
        BEQ     DOWN1
LEFT:   JSR     COLUMN
        DEC     A
        BPL     LEFT1
        LDX     TBLX
        BEQ     UP1
        DEC     TBLX
        LDA     #39
LEFT1:  CLC
        JMP     SETPNT
UP1:    RTS

        ORG     $F2E2           ; a door for programs in C: see the doors, above
        TAX                     ; close the file whose number is in A
        JMP     KCLOS0

; ---- ADVANCE: a sign was printed. Behind the 40th the line goes on in the next row, and that one is part of it from now on
ADVANCE: INC    PNTR
        LDA     PNTR
        CMP     #40
        BEQ     ADV1
        CMP     #80
        BNE     UP1
        LDA     #0              ; two rows are all that it can have
        BRA     DOWN1
ADV1:   LDX     TBLX
        CPX     #24
        BNE     ADV2
        JSR     SCROLL
ADV2:   INC     TBLX
        LDA     LNMX
        CMP     #40
        BCS     ADV4            ; it had two already
        LDA     BLNSW           ; while somebody types, the rows below make room for it: BASIC's next line may be there
        BEQ     ADV3
        LDA     CRSW
        BPL     ADV5
ADV3:   LDX     TBLX
        JSR     OPENROW
ADV5:   LDX     TBLX
        LDA     LDTB1,X
        AND     #$7F
        STA     LDTB1,X
ADV4:   LDA     #0
        CLC
        JMP     SETPNT

; ---- SCROLL: all rows go up by one. The cursor is counted up with them
SCROLL: LDX     #39             ; column by column: a loop for each byte would take twice as long
SCRO1:
        LDA     $8000+40,X
        STA     $8000+0,X
        LDA     $8000+80,X
        STA     $8000+40,X
        LDA     $8000+120,X
        STA     $8000+80,X
        LDA     $8000+160,X
        STA     $8000+120,X
        LDA     $8000+200,X
        STA     $8000+160,X
        LDA     $8000+240,X
        STA     $8000+200,X
        LDA     $8000+280,X
        STA     $8000+240,X
        LDA     $8000+320,X
        STA     $8000+280,X
        LDA     $8000+360,X
        STA     $8000+320,X
        LDA     $8000+400,X
        STA     $8000+360,X
        LDA     $8000+440,X
        STA     $8000+400,X
        LDA     $8000+480,X
        STA     $8000+440,X
        LDA     $8000+520,X
        STA     $8000+480,X
        LDA     $8000+560,X
        STA     $8000+520,X
        LDA     $8000+600,X
        STA     $8000+560,X
        LDA     $8000+640,X
        STA     $8000+600,X
        LDA     $8000+680,X
        STA     $8000+640,X
        LDA     $8000+720,X
        STA     $8000+680,X
        LDA     $8000+760,X
        STA     $8000+720,X
        LDA     $8000+800,X
        STA     $8000+760,X
        LDA     $8000+840,X
        STA     $8000+800,X
        LDA     $8000+880,X
        STA     $8000+840,X
        LDA     $8000+920,X
        STA     $8000+880,X
        LDA     $8000+960,X
        STA     $8000+920,X
        DEX
        BMI     SCRO2
        JMP     SCRO1
SCRO2:  LDX     #39
        LDA     #' '
SCRO3:  STA     $83C0,X
        DEX
        BPL     SCRO3
        LDX     #0              ; and which rows belong together moves too
SCRO4:  LDA     LDTB1+1,X
        ASL     A               ; (bit 7 of the one below)
        LDA     LDTB1H,X
        BCS     SCRO5
        AND     #$7F
SCRO5:  STA     LDTB1,X
        INX
        CPX     #24
        BNE     SCRO4
        LDA     LDTB1H+24
        STA     LDTB1+24
        LDA     LDTB1           ; (the first row can't be a second one)
        ORA     #$80
        STA     LDTB1
        DEC     TBLX
        DEC     LXSP
        DEC     LROW
        RTS

; ---- OPENROW: the row X and all below it go down by one, and X is empty
OPENROW: STX    TMP
        LDX     #24
OPENR1: CPX     TMP
        BEQ     OPENR3
        LDA     LDTB2,X
        STA     EAL
        LDA     LDTB1H,X
        STA     EAL+1
        LDA     LDTB2-1,X
        STA     SAL
        LDA     LDTB1H-1,X
        STA     SAL+1
        LDY     #39
OPENR2: LDA     (SAL),Y
        STA     (EAL),Y
        DEY
        BPL     OPENR2
        LDA     LDTB1-1,X
        ASL     A
        LDA     LDTB1H,X
        BCS     OPENR4
        AND     #$7F
OPENR4: STA     LDTB1,X
        DEX
        BNE     OPENR1
OPENR3: LDA     LDTB2,X
        STA     EAL
        LDA     LDTB1H,X
        STA     LDTB1,X
        STA     EAL+1
        LDY     #39
        LDA     #' '
OPENR5: STA     (EAL),Y
        DEY
        BPL     OPENR5
        RTS

; ---- DEL: what is right of the cursor moves one to the left
DELETE: LDY     PNTR
        BNE     DEL1
        JSR     LEFT            ; at the start of a line: the last sign of the row above
        LDY     PNTR
        LDA     #' '
        STA     (PNT),Y
        RTS
DEL1:   DEY
DEL2:   INY
        LDA     (PNT),Y
        DEY
        STA     (PNT),Y
        INY
        CPY     LNMX
        BNE     DEL2
        LDA     #' '
        STA     (PNT),Y
        JMP     LEFT
; ---- INST: what is right of the cursor moves one to the right, if there is room at the line's end. A line of one row can get a second
INSERT: LDY     LNMX
        LDA     (PNT),Y
        CMP     #' '
        BEQ     INS2
        CPY     #79
        BEQ     INS9
        LDX     LROW
        CPX     #24
        BNE     INS1
        JSR     SCROLL
        LDX     LROW
INS1:   INX
        PHX
        JSR     OPENROW
        PLX
        LDA     LDTB1,X
        AND     #$7F
        STA     LDTB1,X
        JSR     COLUMN
        JSR     SETPNT
        LDY     LNMX
INS2:   CPY     PNTR
        BEQ     INS3
        DEY
        LDA     (PNT),Y
        INY
        STA     (PNT),Y
        DEY
        BRA     INS2
INS3:   LDA     #' '
        STA     (PNT),Y
        INC     INSRT
INS9:   RTS

; ============================================================
;  The keyboard as a file: BASIC reads a line from it, sign by sign
; ============================================================

; ---- GETIN, $FFE4: A = a key, or 0 if there is none. Or a byte from a file
GETIN:  LDA     DFLTN
        BNE     BASIN2
        LDA     NDX
        BEQ     GETI9
        SEI
GETKEY: PHX                     ; the first of KEYD, and the others move up
        LDA     KEYD
        PHA
        LDX     #0
GETK1:  LDA     KEYD+1,X
        STA     KEYD,X
        INX
        CPX     #9
        BNE     GETK1
        DEC     NDX
        PLA
        PLX
        CLI
        CLC
        ORA     #0              ; (nearly every program asks with BEQ whether there was one)
GETI9:  RTS

; ---- BASIN, $FFCF: A = the next sign of a line that is typed. The first call waits until all of the line is there. What counts is what
;      stands on the screen when RETURN comes, and so every line there can be changed and entered once more. That is all there is to
;      the famous editor: BASIC reads the screen
BASIN:  LDA     DFLTN
        BEQ     BASIN1
        CMP     #3
        BEQ     BASIN1
BASIN2: LDA     ST              ; a file
        BEQ     BASIN3
        LDA     #13             ; (it is at its end)
        CLC
        RTS
BASIN3: JMP     ACPTR
BASIN1: PHX
        PHY
        LDA     CRSW
        BNE     BASRD
        LDA     PNTR            ; where does the line begin? INPUT has printed something before it
        STA     LXCL
        LDA     LROW
        STA     LXSP
        LDA     DFLTN
        BNE     BASEND          ; (from the screen: what is there is there)
BASKEY: JSR     KEYWAIT
        SEI                     ; the cursor goes: what was under it comes back
        LDA     BLNON
        BEQ     BASK1
        LDA     GDBLN
        LDY     PNTR
        STA     (PNT),Y
        STZ     BLNON
BASK1:  LDA     #2              ; (and it comes back soon)
        STA     BLNCT
        JSR     GETKEY
        CMP     #$83            ; SHIFT with STOP is no key here
        BEQ     BASKEY
        CMP     #13
        BEQ     BASEND
        CMP     #$8D
        BEQ     BASEND
        PHA
        LDA     #$80            ; (ADVANCE wants to know that somebody types)
        STA     CRSW
        PLA
        JSR     PRT
        STZ     CRSW
        JMP     BASKEY
BASEND: LDY     LNMX            ; where does it end? The spaces at the end do not count
        LDA     #' '
BASE1:  CMP     (PNT),Y
        BNE     BASE2
        DEY
        BPL     BASE1
BASE2:  INY
        STY     INDX
        STZ     QTSW
        LDY     #0
        LDA     LROW            ; the cursor is still in the line where it began? Then what was there before does not count
        CMP     LXSP
        BNE     BASE3
        LDY     LXCL
BASE3:  STY     PNTR
        LDA     #1
        STA     CRSW
BASRD:  LDY     PNTR
        CPY     INDX
        BCS     BASOVER
        LDA     (PNT),Y
        INC     PNTR
        TAX
        ASL     A               ; the sign's code becomes a character. In reverse it can only be a control character between quotes
        TXA
        BCS     BASRV
        CMP     #$20
        BCC     BASR1           ; 0 to 31: $40 to $5F
        CMP     #$40
        BCC     BASR2           ; 32 to 63: the same
        ORA     #$80            ; 64 to 95: $C0 to $DF, and 96 to 127: $A0 to $BF
        CMP     #$E0
        BCC     BASR3
        AND     #$BF
        BNE     BASR3
BASR1:  ORA     #$40
BASR2:  JSR     QUOTE
BASR3:  PLY
        PLX
        CLC
        RTS
        ORG     $F563           ; the other door for C: open the file that LA, FA, SA, FNLEN and FNADR describe
        JMP     KOPEN1
BASRV:  AND     #$7F
        LDX     QTSW            ; (not between quotes: the sign as it is)
        BEQ     BASRV1
        CMP     #$20
        BCC     BASR3
        CMP     #$40
        BCC     BASR2
        CMP     #$60
        BCS     BASRV1
        AND     #$1F
        ORA     #$80
        BNE     BASR3
BASRV1: ASL     A
        LSR     A
        CMP     #$20
        BCC     BASR1
        CMP     #$40
        BCC     BASR2
        ORA     #$80
        BNE     BASR3
BASOVER: STZ    CRSW            ; the line is over. BASIC itself goes to the next one on the screen, by printing the 13 that it gets, and
        LDA     DFLTN           ;   only if it prints elsewhere just now we do it. From the screen as a file it is over as well
        BNE     BASOV1
        LDA     DFLTO
        CMP     #3
        BEQ     BASOV2
BASOV1: JSR     NEWLINE
BASOV2: LDA     #13
        BNE     BASR3

; ============================================================
;  Files
; ============================================================

; ---- FINDF: where in the three tables is file X? The carry is on if it is not open. If it is, LA, FA and SA are its
FINDF:  TXA
        LDX     LDTND
FINDF1: DEX
        BMI     FINDF2
        CMP     LAT,X
        BNE     FINDF1
        STA     LA
        LDA     FAT,X
        STA     FA
        LDA     SAT,X
        STA     SA
        CLC
        RTS
FINDF2: SEC
        RTS

; ---- CHKIN, $FFC6: input comes from file X from now on. CHKOUT, $FFC9: output goes there. X is kept
CHKIN:  PHX
        JSR     FINDF
        BCS     NOTOPEN
        STZ     ST
        LDA     FA
        CMP     #4
        BCC     CHKIN1
        JSR     TALK
        LDA     SA
        ORA     #$60
        JSR     TKSA
        JSR     THERE
        LDA     FA
CHKIN1: STA     DFLTN
        PLX
        RTS
CHKOUT: PHX
        JSR     FINDF
        BCS     NOTOPEN
        STZ     ST
        LDA     FA
        CMP     #4
        BCC     CHKOU1
        JSR     LISTEN
        LDA     SA
        ORA     #$60
        JSR     SECOND
        JSR     THERE
        LDA     FA
CHKOU1: STA     DFLTO
        PLX
        RTS
NOTOPEN: LDX    #M_NOTO-MSGS
        JMP     KERR
; ---- THERE: is there such a device? If not, that is the end of it
THERE:  LDA     ST
        BMI     THERE1
        RTS
THERE1: LDX     #M_DEV-MSGS
        JMP     KERR

; ---- CLRCH, $FFCC: input comes from the keyboard again, and output goes to the screen
CLRCH:  LDA     DFLTO
        CMP     #4
        BCC     CLRCH1
        JSR     UNLSN
CLRCH1: LDA     DFLTN
        CMP     #4
        BCC     CLRCH2
        JSR     UNTLK
CLRCH2: STZ     DFLTN
        LDA     #3
        STA     DFLTO
        RTS
; ---- CLALL, $FFE7: no file is open any more
CLALL:  STZ     LDTND
        BRA     CLRCH

; ---- OPEN, $FFC0: OPEN file [, device [, secondary address [, "name"]]]
KOPEN:  JSR     FILENR
        BEQ     KOPEN1
        JSR     CHKCOM
        JSR     GETBYT
        STX     FA
        JSR     CHRGOT
        BEQ     KOPEN1
        JSR     CHKCOM
        JSR     GETBYT
        STX     SA
        JSR     CHRGOT
        BEQ     KOPEN1
        JSR     CHKCOM
        JSR     GETNAME
KOPEN1: LDX     LA
        LDA     SA              ; (FINDF puts others there only if it finds one, and then it is all over)
        JSR     FINDF
        BCC     KOPENE
        LDX     LDTND
        CPX     #10
        BCS     KOPENF
        INC     LDTND
        LDA     LA
        STA     LAT,X
        LDA     FA
        STA     FAT,X
        LDA     SA
        STA     SAT,X
        STZ     ST
        LDA     FA
        CMP     #1              ; no cassette
        BEQ     THERE1
        CMP     #4
        BCC     KOPEN9
        LDA     FNLEN
        BNE     SENDNM
        JSR     LISTEN          ; no name: is anybody there?
        JSR     UNLSN
        JMP     THERE
KOPEN9: RTS
KOPENE: LDX     #M_OPEN-MSGS
        JMP     KERR
KOPENF: LDX     #M_MANY-MSGS
        JMP     KERR

; ---- SENDNM: the drive opens the file FNADR, for the secondary address SA
SENDNM: JSR     LISTEN
        JSR     THERE
        LDA     SA
        ORA     #$F0
        JSR     SECOND
        LDY     #0
SENDN1: CPY     FNLEN
        BEQ     SENDN2
        LDA     (FNADR),Y
        JSR     CIOUT
        INY
        BNE     SENDN1
SENDN2: JMP     UNLSN

; ---- FILENR: a file's number for OPEN and CLOSE, and what holds if nothing more is said. Z is on if the statement ends there
FILENR: JSR     GETBYT
        STX     LA
        LDA     #1
        STA     FA
        STZ     SA
        STZ     FNLEN
        JMP     CHRGOT
; ---- GETNAME: a string, and FNLEN and FNADR are its length and its place
GETNAME: JSR    FRMEVL
        JSR     FRESTR
        STA     FNLEN
        LDA     INDEX
        STA     FNADR
        LDA     INDEX+1
        STA     FNADR+1
        RTS

; ---- CLOSE, $FFC3: CLOSE file
KCLOSE: JSR     FILENR
        LDX     LA
KCLOS0: JSR     FINDF
        BCS     KOPEN9          ; (one that is not open is closed already)
        PHX
        LDA     FA
        CMP     #4
        BCC     KCLOS1
        JSR     SHUT
KCLOS1: PLX                     ; the last of the tables takes its place
        DEC     LDTND
        LDY     LDTND
        LDA     LAT,Y
        STA     LAT,X
        LDA     FAT,Y
        STA     FAT,X
        LDA     SAT,Y
        STA     SAT,X
        RTS
; ---- SHUT: the drive closes the file with the secondary address SA
SHUT:   JSR     LISTEN
        LDA     SA
        AND     #$0F
        ORA     #$E0
        JSR     SECOND
        JMP     UNLSN

; ============================================================
;  LOAD, SAVE and VERIFY: NAME [, device]. Without a device it is 8. (On a PET it was 1, the cassette)
; ============================================================
LSNAME: LDA     #8
        STA     FA
        STZ     ST
        JSR     CHRGOT
        BEQ     NONAME
        JSR     GETNAME
        LDA     FNLEN
        BEQ     NONAME
        JSR     CHRGOT
        BEQ     LSNAM9
        JSR     CHKCOM
        JSR     GETBYT
        STX     FA
        JSR     CHRGOT
        BEQ     LSNAM9
        JSR     CHKCOM          ; (a number behind that is what later computers wanted. Nobody needs it here)
        JSR     GETBYT
LSNAM9: LDA     FA
        CMP     #4
        BCS     LSNAM8
        JMP     THERE1
LSNAM8: RTS
NONAME: LDX     #M_NONAM-MSGS
        JMP     KERR

; ---- DIRECT: Z is on if this was typed, and is no program's line. Only then is something said
DIRECT: LDY     CURLIN+1
        INY
        RTS
; ---- SAY the message at X, up to a 0
SAY:    LDA     MSGS,X
        BEQ     SAY9
        JSR     BSOUT
        INX
        BNE     SAY
SAY9:   RTS

KVERIFY: LDA    #1
        DB      $2C             ; (BIT: the next two bytes are skipped)
KLOAD:  LDA     #0
        STA     VERCK
        JSR     LSNAME
        STZ     SA
        JSR     DIRECT
        BNE     KLOAD1
        LDX     #M_SEARCH-MSGS
        JSR     SAY
        LDY     #0
KLOAD0: LDA     (FNADR),Y
        JSR     BSOUT
        INY
        CPY     FNLEN
        BNE     KLOAD0
KLOAD1: JSR     SENDNM
        JSR     TALK
        LDA     #$60
        JSR     TKSA
        JSR     ACPTR           ; the first two bytes say where it goes
        STA     EAX
        LDA     ST
        AND     #2
        BEQ     KLOAD2
        JSR     UNTLK
        JMP     DISKERR
KLOAD2: JSR     ACPTR
        STA     EAX+1
        STA     TMP2
        JSR     DIRECT
        BNE     KLOAD4
        LDX     #M_LOAD-MSGS
        LDA     VERCK
        BEQ     KLOAD3
        LDX     #M_VERIFY-MSGS
KLOAD3: JSR     SAY
KLOAD4: LDY     #0
KLOAD5: LDA     STKEY           ; STOP?
        CMP     #$EF
        BEQ     KLOADS
        JSR     ACPTR
        LDX     VERCK
        BEQ     KLOAD6
        CMP     (EAX),Y
        BEQ     KLOAD7
        LDA     #$10
        ORA     ST
        STA     ST
        BNE     KLOAD7
KLOAD6: STA     (EAX),Y
KLOAD7: INC     EAX
        BNE     KLOAD8
        INC     EAX+1
KLOAD8: BIT     ST              ; its end?
        BVC     KLOAD5
        JSR     UNTLK
        JSR     SHUT
        LDA     VERCK
        BNE     KVER1
        LDA     TMP2            ; a program of BASIC's ends where it ends, and behind it are its variables. One that goes elsewhere leaves
        CMP     TXTTAB+1        ;   BASIC's alone
        BNE     KLOAD9
        LDA     EAX
        STA     VARTAB
        LDA     EAX+1
        STA     VARTAB+1
KLOAD9: JSR     DIRECT
        BNE     KLOADP
        LDA     #<REDDY
        LDY     #>REDDY
        JSR     STROUT
        JMP     FINI            ; (it links the lines, and there are no variables)
KLOADP: JSR     STXTPT          ; a program has loaded the next one: that starts, and keeps the variables
        JSR     LNKPRG
        JSR     RESTOR
        JSR     STKINI
        JMP     NEWSTT
KLOADS: JSR     UNTLK
        JSR     SHUT
        JMP     STOPNOW
KVER1:  LDA     ST
        AND     #$10
        BNE     KVER2
        LDX     #M_OK-MSGS
        JMP     SAY
KVER2:  LDX     #M_VER-MSGS
        JMP     KERR

KSAVE:  JSR     LSNAME
        LDA     #1
        STA     SA
        JSR     DIRECT
        BNE     KSAVE1
        LDX     #M_SAVE-MSGS
        JSR     SAY
KSAVE1: JSR     SENDNM
        JSR     DSTAT           ; did it open?
        CMP     #20
        BCS     DISKERR
        JSR     LISTEN
        LDA     #$61
        JSR     SECOND
        LDA     TXTTAB
        STA     EAX
        JSR     CIOUT
        LDA     TXTTAB+1
        STA     EAX+1
        JSR     CIOUT
        LDY     #0
KSAVE2: LDA     EAX
        CMP     VARTAB
        LDA     EAX+1
        SBC     VARTAB+1
        BCS     KSAVE3
        LDA     (EAX),Y
        JSR     CIOUT
        INC     EAX
        BNE     KSAVE2
        INC     EAX+1
        BNE     KSAVE2
KSAVE3: JSR     UNLSN
        JSR     SHUT
        JSR     DSTAT
        CMP     #20
        BCS     DISKERR
        RTS

; ---- DISKERR: say what the drive says, and that is the end of it
DISKERR: JSR    DSTAT
        CMP     #20
        BCS     DISKE1
        LDX     #M_LOADE-MSGS
        JMP     KERR
DISKE1: STX     FNADR
        STY     FNADR+1
        JSR     ERRSTART
        LDY     #4              ; (behind the number)
DISKE2: LDA     (FNADR),Y
        CMP     #','
        BEQ     KERR1
        JSR     BSOUT
        INY
        BNE     DISKE2
; ---- KERR: ?...  ERROR, with the message at X, and back to BASIC
KERR:   PHX
        JSR     CLRCH
        PLX
        STX     TMP
        JSR     ERRSTART
        LDX     TMP
        JSR     SAY
KERR1:  LDA     #<ERR
        LDY     #>ERR
        JMP     ERRFIN
ERRSTART: PLA                   ; (STKINI throws away what is on the stack, but for the way back to us)
        STA     TMP2
        PLA
        STA     TMP2+1
        JSR     CLRCH
        STZ     CHANNL
        JSR     STKINI
        LDA     #13
        JSR     BSOUT
        LDA     #'?'
        JSR     BSOUT
        LDA     TMP2+1
        PHA
        LDA     TMP2
        PHA
        RTS
MSGS:
M_NOTO: DB      'FILE NOT OPEN',0
M_OPEN: DB      'FILE OPEN',0
M_MANY: DB      'TOO MANY FILES',0
M_DEV:  DB      'DEVICE NOT PRESENT',0
M_NONAM: DB     'FILE NAME',0
M_LOADE: DB     'LOAD',0
M_VER:  DB      'VERIFY',0
M_SEARCH: DB    13,'SEARCHING FOR ',0
M_LOAD: DB      13,'LOADING',0
M_VERIFY: DB    13,'VERIFYING',0
M_SAVE: DB      13,'SAVING',0
M_OK:   DB      13,'OK',0

; ============================================================
;  The rest
; ============================================================
; ---- STOP, $FFE1: is the key STOP down? BASIC asks after every statement. If it is, this does not come back
KSTOP:  DB      PAST       ; (pet.asm says what for)
        LDA     STKEY
        CMP     #$EF
        BNE     KSTOP9
STOPNOW: JSR    CLRCH
        STZ     NDX
        SEC                     ; (for Microsoft's STOP: carry on, and Z on)
        LDA     #0
        JMP     STOPB
KSTOP9: RTS
; ---- SYS, $FFDE: SYS address. The program comes back with RTS
KSYS:   JSR     FRMNUM
        JSR     GETADR
        JMP     (LINNUM)

        IF      * > $FD00
        .ERROR  this runs into page $FD
        ENDIF
        ORG     $FD00           ; (its high byte, at $FFFB, says to a C program that this is BASIC 4)
NOTHING: RTI

; ---- The table that programs call. Each address in it is as it was on a PET
        ORG     $FFC0
        JMP     KOPEN           ; $FFC0
        JMP     KCLOSE          ; $FFC3
        JMP     CHKIN           ; $FFC6
        JMP     CHKOUT          ; $FFC9
        JMP     CLRCH           ; $FFCC
        JMP     BASIN           ; $FFCF
        JMP     BSOUT           ; $FFD2
        JMP     KLOAD           ; $FFD5
        JMP     KSAVE           ; $FFD8
        JMP     KVERIFY         ; $FFDB
        JMP     KSYS            ; $FFDE
        JMP     KSTOP           ; $FFE1
        JMP     GETIN           ; $FFE4
        JMP     CLALL           ; $FFE7
        JMP     UDTIM           ; $FFEA
        ORG     $FFFA
        DW      NOTHING,RESET,IRQHDL
