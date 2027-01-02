; ============================================================
;  CP/M-65's BIOS for ROM bank 11.
;
;  CP/M-65 is by David Given: https://github.com/davidgiven/cpm65. Like CP/M of 1977 it has three parts. The CCP reads what is typed after A>. The BDOS knows
;  what files are. Both are his, and as he has them. The BIOS is the only part that knows the computer, and this one is ours. It was written by what
;  his README.md and include/cpm65.inc say a BIOS has to do, and RELOCATE and the list of drivers follow his (2-clause BSD: LICENSE.txt).
;
;  On the card boot.asm finds: this, to $0200, and right behind it the BDOS, which tools/cpm65.py has moved to where it is to stand.
;
;       $0000   eight cells of page $00 are this file's. The BDOS takes the next ones, and programs have the rest
;       $0200   this
;       BDOS    the BDOS
;       then    the program, and the CCP at the top, under $FE00. Page $FE is VMH11's own, and in page $FF is boot.asm
;
;  WHO CALLS. A program calls the BDOS, and that calls ENTRY here, with the number of what it wants in Y, and A (low) and X (high) for an address or a number.
;  A carry that is on means that it could not be done.
; ============================================================

; ---- What the ROM does for 6502 code. No 6502 has these codes as instructions
PRINT   EQU     $03             ; print A
KEYWAIT EQU     $13             ; A = the next key. Wait for it
KEYNOW  EQU     $23             ; A = the key that is waiting, or 0
CARD    EQU     $33             ; start the card
FOLDER  EQU     $A3             ; from now on these are the sectors whose highest byte is A
READ    EQU     $43             ; get ready to read from sector A (high), X (low)
GET     EQU     $53             ; A = the next byte
WRITE   EQU     $63             ; get ready to write there
PUT     EQU     $73             ; A is the next byte

; ---- The drive: 4 MB. tools/cpm65.py and the simulator page read it too, and have the same numbers. It is not one of the drives that the Z80's CP/M has, in ROM
;      bank 9: the programs of the one are nothing to the processor of the other
PART    EQU     $07             ; it begins at the card's sector $07C000. boot.asm has said $07 to the ROM already
FIRST   EQU     $C0
TRACK0  EQU     256             ; so many records before the directory: 64 sectors, and CP/M itself is in them
BLOCKS  EQU     2040            ; of 2K. With more the BDOS gives some lengths wrong, and with 16K, which the Z80's drives have, it can't count at all
FILES   EQU     256             ; and so many entries has the directory. The BDOS reads all of it at the start, and again after some programs: some 50 ms for 16 of them

; ---- Page $00
P       EQU     0               ; two pointers,
Q       EQU     2
DMA     EQU     4               ;   where a record goes to or comes from,
T       EQU     6               ;   and a few cells for what is going on just now
COUNT   EQU     7
FREEZP  EQU     8               ; from here on it is the BDOS's, and then the program's

        ORG     $0200
        JMP     START
        DB      TOPAGE          ; (boot.asm: so far to read. tools/cpm65.py says what it is, and where the BDOS begins)

; ============================================================
;  The way in
; ============================================================
ENTRY:  STA     P
        TYA
        ASL     A
        TAY
        LDA     WHAT+1,Y        ; the address less 1 goes on the stack, and RTS goes there
        PHA
        LDA     WHAT,Y
        PHA
        LDA     P
        RTS
WHAT:   DW      CONST-1,CONIN-1,CONOUT-1,SELDSK-1,SETSEC-1,SETDMA-1,RDREC-1,WRREC-1
        DW      RELOC-1,GETTPA-1,SETTPA-1,GETZP-1,SETZP-1,FINE-1,ADDDRV-1,FINDDRV-1

START:  LDX     #0              ; (the first time only)
START1: LDA     HELLO,X
        BEQ     START2
        JSR     SHOW
        INX
        BNE     START1
START2: JSR     TTYIS
        LDA     #<ENTRY
        LDX     #>ENTRY
        JMP     BDOS+7          ; a program begins at its eighth byte. The BDOS makes itself at home, and brings the CCP

; ---- What is free: pages of memory, and bytes of page $00. Who stays in memory, as the BDOS does, moves the lower end up
GETTPA: LDA     MEMLO
        LDX     MEMHI
        BRA     FINE
SETTPA: STA     MEMLO
        STX     MEMHI
        BRA     FINE
GETZP:  LDA     ZPLO
        LDX     ZPHI
        BRA     FINE
SETZP:  STA     ZPLO
        STX     ZPHI
FINE:   CLC
        RTS
MEMLO:  DB      >BDOS
MEMHI:  DB      $FE
ZPLO:   DB      FREEZP
ZPHI:   DB      $FF

; ---- RELOCATE: a program is written for no address in particular. At its end stands which of its bytes are the high half of an address. To those goes
;      the page that it was loaded to, A. Before that list is another one, of the bytes that are addresses in page $00, and to them goes X.
;      A list is made of halves of a byte: so many bytes on, and there is the next one. 14: so many on, and nothing there. 15: the end
RELOC:  PHA
        STA     P+1
        STZ     P
        LDY     #2
        LDA     (P),Y           ; where the lists are, seen from the program's start
        STA     Q
        INY
        LDA     (P),Y
        CLC
        ADC     P+1
        STA     Q+1
        JSR     REL1            ; the first list, with X
        PLA
        STA     P+1
        STZ     P
        TAX                     ; the second, with the page
REL1:   LDY     #0
        LDA     (Q),Y
        INC     Q
        BNE     REL2
        INC     Q+1
REL2:   PHA
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        JSR     REL3
        PLA
        BCS     REL9
        AND     #15
        JSR     REL3
        BCC     REL1
REL9:   CLC
        RTS
REL3:   CMP     #15             ; one half. The carry is on at the end of the list
        BEQ     REL5
        PHA
        CLC
        ADC     P
        STA     P
        BCC     REL4
        INC     P+1
REL4:   PLA
        CMP     #14
        BEQ     REL6
        LDY     #0
        TXA
        CLC
        ADC     (P),Y
        STA     (P),Y
REL6:   CLC
REL5:   RTS

; ============================================================
;  Drivers. A program can ask for one by its number, and can bring one of its own, which then comes before ours. Each is a little table:
;  its number, where its code is, the next one, and its name
; ============================================================
TTYDRV: DW      1,TTY,0
        DB      'TTY',0
SCRDRV: DW      2,SCREEN,TTYDRV
        DB      'SCREEN',0
DRIVERS:
        DW      SCRDRV          ; the first of them

ADDDRV: STA     P               ; XA is a new one: it goes in front
        STX     P+1
        LDY     #4
        LDA     DRIVERS
        STA     (P),Y
        INY
        LDA     DRIVERS+1
        STA     (P),Y
        LDA     P
        STA     DRIVERS
        STX     DRIVERS+1
TTYIS:  LDA     #1              ; whoever is called TTY now is the one that prints and reads keys
        LDX     #0
        JSR     FINDDRV
        STA     TOTTY+1
        STX     TOTTY+2
        LDA     DRIVERS
        LDX     DRIVERS+1
        CLC
        RTS

FINDDRV:                        ; XA = the code of the driver with the number XA. For 0 it is the first one's table
        STA     Q
        STX     Q+1
        LDA     DRIVERS
        LDX     DRIVERS+1
        LDY     Q
        BNE     FIND1
        LDY     Q+1
        BEQ     FIND8
FIND1:  STA     P
        STX     P+1
        ORA     P+1
        BEQ     FIND9           ; (after the last one)
        LDY     #0
        LDA     (P),Y
        CMP     Q
        BNE     FIND2
        INY
        LDA     (P),Y
        CMP     Q+1
        BEQ     FIND3
FIND2:  LDY     #5
        LDA     (P),Y
        TAX
        DEY
        LDA     (P),Y
        BRA     FIND1
FIND3:  LDY     #3
        LDA     (P),Y
        TAX
        DEY
        LDA     (P),Y
FIND8:  CLC
        RTS
FIND9:  SEC
        RTS

; ============================================================
;  The terminal as a typewriter: the driver TTY. Y = 0: is there a key? 1: wait for it. 2: print A
; ============================================================
CONST:  LDY     #0
        BRA     TOTTY
CONIN:  LDY     #1
        BRA     TOTTY
CONOUT: LDY     #2
TOTTY:  JMP     TTY             ; (TTYIS writes the address)

TTY:    DEY
        BMI     TTYKEY
        BEQ     TTYGET
TTYPUT: CMP     #127            ; to take a character back is to go back, a blank over it, and back once more
        BNE     TTYPUT1
        LDA     #8
        JSR     SHOW
        LDA     #' '
        JSR     SHOW
        LDA     #8
TTYPUT1:                        ; (and goes on into SHOW)

; ---- SHOW: print A, and keep count of where the cursor is then. A program may print through the typewriter and ask the screen where that left it
SHOW:   DB      PRINT
        CMP     #' '
        BCC     SHOW1
        INC     COL
        LDA     COL
        CMP     #80             ; (past the last column: a new line)
        BCC     SHOW9
        STZ     COL
        BRA     SHOW3
SHOW1:  CMP     #13
        BNE     SHOW2
        STZ     COL
SHOW2:  CMP     #8
        BNE     SHOW4
        LDA     COL
        BEQ     SHOW9
        DEC     COL
SHOW4:  CMP     #10
        BNE     SHOW9
SHOW3:  LDA     ROW
        CMP     #23             ; (on the last line the others go up instead)
        BCS     SHOW9
        INC     ROW
SHOW9:  CLC
        RTS
TTYKEY: JSR     KEY
        BEQ     TTYKEY9
        LDA     #$FF
TTYKEY9:
        CLC
        RTS

; ---- KEY: A = the key that is waiting, and it goes on waiting. 0: none
KEY:    LDA     HELD
        BNE     KEY9
        DB      KEYNOW
        STA     HELD
KEY9:   RTS
HELD:   DB      0

; ---- TTYGET: A = the next key. Before we wait for somebody, what has not been written yet goes to the card. So nothing is lost if he then presses RESET
TTYGET: JSR     KEY
        BNE     TTYGET1
        JSR     FLUSH
        LDA     #$FF            ; (and who types may have had the card in a PC meanwhile: so the sector is read again when it is wanted)
        STA     INHI
        DB      KEYWAIT
        CLC
        RTS
TTYGET1:
        STZ     HELD
        CLC
        RTS

; ============================================================
;  The terminal as a screen of 80 x 24: the driver SCREEN, which the editors need. VT100, as all of this computer's ROMs want it
; ============================================================
SCREEN: STA     P
        TYA
        ASL     A
        TAY
        LDA     SWHAT+1,Y
        PHA
        LDA     SWHAT,Y
        PHA
        LDA     P
        RTS
SWHAT:  DW      SVER-1,SSIZE-1,SCLEAR-1,SSETCUR-1,SGETCUR-1,SPUT-1,STEXT-1,SKEY-1,SSHOW-1,SUP-1,SDOWN-1,SEOL-1,SSTYLE-1

SVER:   LDA     #0
        CLC
        RTS
SSIZE:  LDA     #79             ; the last column and the last line
        LDX     #23
        CLC
        RTS
SCLEAR: STZ     COL
        STZ     ROW
        LDX     #E_CLR-ESCS
        BRA     SAY
SEOL:   LDX     #E_EOL-ESCS
        BRA     SAY
SUP:    LDX     #E_UP-ESCS
        BRA     SAY
SDOWN:  LDX     #E_DOWN-ESCS
        BRA     SAY
SSHOW:  LDX     #E_HIDE-ESCS
        CMP     #0
        BEQ     SAY
        LDX     #E_SHOW-ESCS
        BRA     SAY
SSTYLE: LDX     #E_REV-ESCS
        AND     #1
        BNE     SAY
        LDX     #E_PLAIN-ESCS
SAY:    LDA     ESCS,X          ; print what stands at X, up to a 0
        BEQ     SAY9
        DB      PRINT
        INX
        BNE     SAY
SAY9:   CLC
        RTS
ESCS:
E_CLR:  DB      27,'[2J',27,'[H',0
E_EOL:  DB      27,'[K',0
E_UP:   DB      27,'[H',27,'[M',0       ; take the first line out: all go up. (A line feed on line 24 would not do it where there are 30)
E_DOWN: DB      27,'[H',27,'[L',0       ; a new line before the first: all go down
E_HIDE: DB      27,'[?25l',0
E_SHOW: DB      27,'[?25h',0
E_REV:  DB      27,'[7m',0
E_PLAIN:
        DB      27,'[0m',0
E_AT:   DB      27,'[',0

SSETCUR:                        ; to column A, line X, both from 0
        STA     COL
        STX     ROW
        LDX     #E_AT-ESCS
        JSR     SAY
        LDA     ROW
        JSR     NUMBER
        LDA     #';'
        DB      PRINT
        LDA     COL
        JSR     NUMBER
        LDA     #'H'
        DB      PRINT
        CLC
        RTS
NUMBER: LDX     #'0'-1          ; print A + 1, which has two digits at the most
        SEC
        ADC     #0
        SEC
NUM1:   INX
        SBC     #10
        BCS     NUM1
        ADC     #10+'0'
        PHA
        TXA
        DB      PRINT
        PLA
        DB      PRINT
        RTS
SGETCUR:
        LDA     COL
        LDX     ROW
        CLC
        RTS
COL:    DB      0               ; (where it is at the start nobody knows, and nobody asks before he has cleared the screen)
ROW:    DB      0

SPUT    EQU     SHOW
STEXT:  STA     P               ; the text at XA, up to a 0
        STX     P+1
        LDY     #0
STEXT1: LDA     (P),Y
        BEQ     STEXT9
        JSR     SHOW
        INY
        BNE     STEXT1
        INC     P+1
        BRA     STEXT1
STEXT9: CLC
        RTS

; ---- SKEY: A = the next key. XA says how long to wait for it, in hundredths of a second, and the carry is on if none came. An arrow comes from the terminal as
;      Esc, [ and a letter, and goes to the program as one byte
SKEY:   STA     WAITLO
        STX     WAITHI
        LDA     HELD
        BNE     SKEY1
        JSR     FLUSH
SKEY1:  JSR     SOON
        BCC     SKEY2
        LDA     WAITLO
        ORA     WAITHI
        BEQ     SKEY9
        LDA     WAITLO
        BNE     SKEY3
        DEC     WAITHI
SKEY3:  DEC     WAITLO
        BRA     SKEY1
SKEY9:  SEC
        RTS
SKEY2:  CMP     #8
        BEQ     SKEYDEL
        CMP     #27
        BNE     SKEY8
        JSR     SOON            ; Esc: is there more behind it?
        BCS     SKEYESC         ; no: it is the key itself
        CMP     #'['
        BEQ     SKEY4
        CMP     #'O'
        BNE     SKEY8
SKEY4:  JSR     SOON
        BCS     SKEYESC
        CMP     #$40            ; (digits and semicolons)
        BCC     SKEY4
        SBC     #'A'
        CMP     #4
        BCS     SKEY1           ; a key that no program here knows
        TAX
        LDA     ARROWS,X
SKEY8:  CLC
        RTS
SKEYDEL:
        LDA     #127
        CLC
        RTS
SKEYESC:
        LDA     #27
        CLC
        RTS
ARROWS: DB      $8B,$8A,$89,$88         ; up, down, right, left
WAITLO: DB      0
WAITHI: DB      0
; ---- SOON: A = the next key if it comes within a hundredth of a second. If not, the carry is on
SOON:   LDY     #LOOKS
SOON1:  JSR     KEY
        BNE     SOON2
        DEY
        BNE     SOON1
        SEC
        RTS
SOON2:  STZ     HELD
        CLC
        RTS

; ============================================================
;  The drive. CP/M counts in records of 128 bytes, and the card in sectors of 512. So a sector is kept here, and most records are only a copy
; ============================================================
SELDSK: TAX                     ; XA = the table of drive A:, which is the only one
        BNE     NODRIVE
        LDA     #<DPH
        LDX     #>DPH
        CLC
        RTS
NODRIVE:
        SEC
        RTS

SETDMA: STA     DMA
        STX     DMA+1
        CLC
        RTS

SETSEC: STA     P               ; XA points at a record's number: 3 bytes, low one first. A drive has 65,536 of them, so the third is 0
        STX     P+1
        LDY     #1
        LDA     (P),Y
        STA     SECHI
        LDA     (P)
        LDX     #0
        STX     HALVES
        LSR     SECHI           ; 4 records in a sector: the number goes to the right, twice, and what falls out says which of the 4
        ROR     A
        ROR     HALVES
        LSR     SECHI
        ROR     A
        ROR     HALVES
        STA     SECLO
        CLC
        RTS
SECHI:  DB      0
SECLO:  DB      0
HALVES: DB      0               ; bit 7: the sector's second half. Bit 6: the second record of that half

RDREC:  JSR     FETCH
        BCS     RDREC9
        LDY     #127
RDREC1: LDA     (P),Y
        STA     (DMA),Y
        DEY
        BPL     RDREC1
RDREC9: RTS

WRREC:  STA     COUNT           ; 1: this is the directory, and goes to the card at once
        JSR     FETCH
        BCS     RDREC9
        LDY     #127
WRREC1: LDA     (DMA),Y
        STA     (P),Y
        DEY
        BPL     WRREC1
        STY     DIRTY           ; (that is $FF)
        LDA     COUNT
        CMP     #1
        BEQ     FLUSH
        CLC
        RTS

; ---- FETCH: the sector SECHI SECLO comes into BUFFER, if it is not there, and P points at the record in it
FETCH:  LDA     SECLO
        CMP     INLO
        BNE     FETCH1
        LDA     SECHI
        CMP     INHI
        BEQ     FETCH5
FETCH1: JSR     FLUSH           ; the old one first, if something in it is new
        BCS     FETCH9
        LDA     #$FF
        STA     INHI            ; (should it go wrong, no sector is here)
        JSR     FIND
        BCC     FETCH2
        DB      CARD            ; (somebody had the card out of its slot: it has to be started again)
        BCS     FETCH9
        LDA     #PART
        DB      FOLDER
        JSR     FIND
        BCS     FETCH9
FETCH2: STA     BUFFER,Y
        DB      GET
        BCS     FETCH9
        INY
        BNE     FETCH2
        BRA     FETCH4
FETCH3: DB      GET
        BCS     FETCH9
FETCH4: STA     BUFFER+256,Y
        INY
        BNE     FETCH3
        LDA     SECLO
        STA     INLO
        LDA     SECHI
        STA     INHI
FETCH5: LDA     #<BUFFER
        LDX     #>BUFFER
        BIT     HALVES
        BPL     FETCH6
        INX
FETCH6: BVC     FETCH7
        CLC
        ADC     #128            ; (BUFFER begins a page, so this can't carry)
FETCH7: STA     P
        STX     P+1
        CLC
FETCH9: RTS
FIND:   LDX     SECLO           ; A = the sector's first byte, and Y = 0
        LDA     SECHI
        ORA     #FIRST
        DB      READ
        LDY     #0
        DB      GET
        RTS
INLO:   DB      0
INHI:   DB      $FF
DIRTY:  DB      0

; ---- FLUSH: write the sector in BUFFER, if something in it is new
FLUSH:  LDA     DIRTY
        BEQ     FLUSH8
        LDX     INLO
        LDA     INHI
        ORA     #FIRST
        DB      WRITE
        LDY     #0
FLUSH1: LDA     BUFFER,Y
        DB      PUT
        BCS     FLUSH9
        INY
        BNE     FLUSH1
FLUSH2: LDA     BUFFER+256,Y
        DB      PUT
        BCS     FLUSH9
        INY
        BNE     FLUSH2
        STZ     DIRTY
FLUSH8: CLC
FLUSH9: RTS

; ---- What the BDOS wants to know of the drive, in its own form
DPH:    DW      0,0,0,0,DIRBUF,DPB,0,USED
DPB:    DW      0
        DB      4,15,0          ; a block is 16 records, which is 2 to the 4th, and an entry of the directory holds 16K
        DW      BLOCKS-1,FILES-1
        DB      $F0,0           ; the directory has the first four blocks
        DW      0,TRACK0

HELLO:  DB      13,10,'CP/M-65 on VMH11',13,10,0

; ---- From here on nothing comes from the card
AFTER:
USED    EQU     AFTER           ; a bit for each block
DIRBUF  EQU     USED+256
BUFFER  EQU     (DIRBUF+128+255) & $FF00
BDOS    EQU     BUFFER+512
