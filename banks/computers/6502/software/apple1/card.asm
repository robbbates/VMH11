; ============================================================
;  The card, for the Apple 1 in ROM bank 11. The ROM puts this at $C100 at every reset, where an Apple 1
;  had its cassette interface.
;
;  C100R prints a * and waits for a line:
;     (nothing)          lists the files that can be used here: the Apple 1's own folder, and B8Script's
;     NAME               loads NAME.A1, and says what to type to run it
;     NAME.B8S           loads a B8Script program to where B8Script looks for one
;     300.3FF NAME       saves those bytes as NAME.A1
;  A * typed in front of any of these is passed over.
;
;  An .A1 file is two bytes of where it goes, two of where it starts, the low half first in both, and
;  then its bytes. Where the files lie on the card, docs/sd-card.md says.
;
;  The ROM does the card's own signals, a byte at a time, for these codes. No 6502 has them as instructions.
;  They leave the carry on if the card did not do it:
CARD    EQU     $33             ;     start the card
READ    EQU     $43             ;     get ready to read from sector A (high), X (low)
GET     EQU     $53             ;     A = the next byte. A sector runs on into the next one
WRITE   EQU     $63             ;     get ready to write there
PUT     EQU     $73             ;     A is the next byte
DONE    EQU     $93             ;     finish the sector: read the rest of it, or fill it up with zeros
TOP     EQU     $83             ;     A goes to page $FF, at Y. That page is ROM: a store does nothing there
FOLDER  EQU     $A3             ;     from now on the sectors are those of the folder A
;
;  At a reset this looks for WOZMON.A1 first, and for that it must not touch the RAM of a program that is
;  there. So its cells are its own, after the code, and an address to load to is written into the instruction
;  that stores.
;
;  To assemble it: python3 tools/asm65.py banks/computers/6502/software/apple1/card.asm -o banks/computers/6502/software/apple1/card.bin
; ============================================================

KEY     EQU     $D010
KEYCR   EQU     $D011
NEXTLN  EQU     $FF1F           ; the monitor's
PRBYTE  EQU     $FFDC
ECHO    EQU     $FFEF
TEXTAT  EQU     $0500           ; where B8Script looks for its program,
B8START EQU     $E000           ;   and where B8Script itself starts

        ORG     $C100
        JMP     TYPED           ; $C100
        JMP     BOOT            ; $C103: where the ROM starts the 6502
; For a program that keeps files of its own, as BASIC does. It puts a name, with a CR after it, where LINEAT says, and
; calls one of these. The carry is on if it could not be done, and then the reason has been printed
        JMP     SAVES           ; $C106: save the bytes from FROM to NUM
        JMP     LOADS           ; $C109: load. Afterwards HEAD has the file's first four bytes, and the
LINEAT: DW      LINE            ; $C10C    address that ENDAT points at is the one after its last byte
FROM:   DW      0               ; $C10E
NUM:    DW      0               ; $C110
ENDAT:  DW      STORE+1         ; $C112
HEAD:   DW      0,0             ; $C114: where it goes, and where it starts

; ---- At a reset: WOZMON.A1 over our monitor if there is one. Then the monitor, whichever it is
BOOT:   JSR     LOAD
        JMP     ($FFFC)

; ---- C100R
TYPED:  LDA     #$0D
        JSR     ECHO
        LDA     #'*'
        JSR     ECHO
        LDX     #0
        STX     QUIET
TYPE1:  LDA     KEYCR
        BPL     TYPE1
        LDA     KEY
        AND     #$7F
        CMP     #$0A            ; a line feed is not for us
        BEQ     TYPE1
        CMP     #$1B            ; Esc: a new line
        BEQ     TYPED
        JSR     ECHO
        CMP     #'_'
        BEQ     TYPE2
        STA     LINE,X
        INX
        CPX     #40
        BCS     TYPED           ; too long
        CMP     #$0D
        BNE     TYPE1
        JSR     DO
        JMP     NEXTLN
TYPE2:  DEX                     ; take one back
        BPL     TYPE1
        BMI     TYPED

; ---- Do what the line says
DO:     TSX                     ; (where FAILED goes back to)
        STX     STACK
        LDX     #$FF
DO1:    INX
        LDA     LINE,X
        CMP     #' '
        BEQ     DO1
        CMP     #'*'
        BEQ     DO1
        CMP     #$0D
        BEQ     LIST
        STX     WHERE           ; is it 300.3FF and a space? If not, it is a name
        JSR     HEX
        CPX     WHERE
        BEQ     DO3
        CMP     #'.'
        BNE     DO3
        LDA     NUM
        STA     FROM
        LDA     NUM+1
        STA     FROM+1
        INX
        JSR     HEX
        CMP     #' '
        BNE     DO3
DO2:    INX
        LDA     LINE,X
        CMP     #' '
        BEQ     DO2
        JSR     NAMED
        JMP     SAVE
DO3:    LDX     WHERE
        JSR     NAMED
        JSR     LOAD1
        LDY     #M_TYPE-TEXTS   ; what to type to run it
        JSR     SAY
        LDA     HEAD+3
        JSR     PRBYTE
        LDA     HEAD+2
        JSR     PRBYTE
        LDA     #'R'
        JMP     ECHO

; ---- For other programs. FAILED goes back to them, too
SAVES:  JSR     ENTER
        JMP     SAVE
LOADS:  JSR     ENTER
        JMP     LOAD1
ENTER:  TSX
        INX                     ; (this call's own two bytes do not count)
        INX
        STX     STACK
        LDX     #0
        STX     QUIET
        JMP     NAMED

; ---- List the files that are any use here, those of our own folder and then B8Script's: three on a line, 13 characters for each, for an Apple 1's line has 40
LIST:   LDA     #1
        STA     ACROSS          ; how many still fit on this line, and 1
        LDA     #$FF
        JSR     LIST0
        LDA     #2
LIST0:  STA     KIND
        JSR     FIRST
LIST1:  JSR     NEXT
        LDA     ENTRY
        BEQ     LIST3
        DEC     ACROSS
        BNE     LIST2
        LDA     #3
        STA     ACROSS
        LDA     #$0D
        JSR     ECHO
LIST2:  LDX     #0
LIST4:  LDA     ENTRY,X         ; the name,
        BEQ     LIST5
        JSR     ECHO
        INX
        BNE     LIST4
LIST5:  LDA     #' '            ;   and spaces up to 13
        JSR     ECHO
        INX
        CPX     #13
        BCC     LIST5
LIST3:  LDA     FILE
        CMP     #255
        BNE     LIST1
; ---- FINISH the sector
FINISH: DB      DONE
        BCS     FAILC
        RTS

; ---- What went wrong. X is where its message is
FAILC:  LDX     #M_ERR-TEXTS
FAILED: TXA
        TAY
        LDX     STACK           ; back to whoever called DO or LOAD, however deep we are
        TXS
; ---- SAY the message at Y, on a new line, but not at a reset. The carry is on afterwards
SAY:    LDA     QUIET
        BNE     SAY2
        LDA     #$0D
        JSR     ECHO
SAY1:   LDA     TEXTS,Y
        JSR     ECHO
        INY
        CMP     #$80            ; the last one has bit 7 on
        BCC     SAY1
SAY2:   SEC
        RTS

; ---- LOAD the file whose name is in NAME
LOAD:   TSX
        STX     STACK
LOAD1:  JSR     FIND
        LDX     #M_FILE-TEXTS
        BCS     FAILED
        LDX     #$FD            ; COUNT = - 1 - the file's length: so it is 0 when the bytes are gone. The carry
LOAD2:  LDA     #0              ;   is off, and that is the 1
        SBC     ENTRY+13-$FD,X
        STA     COUNT-$FD,X
        INX
        BNE     LOAD2
        LDA     FILE
        DB      READ
        BCS     FAILC
        LDX     #3              ; a B8Script program has no first four bytes, for it goes to one place always
LOAD3:  LDA     B8HEAD,X
        STA     HEAD,X
        DEX
        BPL     LOAD3
        LDA     KIND
        BPL     LOAD5
        INX                     ; (0)
LOAD4:  JSR     BYTE
        BCS     LOAD9
        STA     HEAD,X
        INX
        CPX     #4
        BNE     LOAD4
LOAD5:  LDA     HEAD
        STA     STORE+1
        LDA     HEAD+1
        STA     STORE+2
LOAD6:  LDA     STORE+2         ; page $FE is not ours to write in, and these pages are in use just now
        CMP     #$FE
        BEQ     LOAD9
        CMP     #>TYPED
        BCC     LOAD7
        CMP     #>LAST+1
        BCC     LOAD9
LOAD7:  JSR     BYTE
        BCS     LOAD8
        JSR     STORE
        INC     STORE+1
        BNE     LOAD7
        INC     STORE+2
        JMP     LOAD6
LOAD8:  LDX     KIND
        BMI     LOAD10
        JSR     STORE           ; a 0 after a B8Script program: BYTE has just left one in A
LOAD10: JMP     FINISH          ; (it turns the carry off)
LOAD9:  JSR     FINISH
        LDX     #M_ROOM-TEXTS
        JMP     FAILED
STORE:  STA     $FFFF           ; (the address is written in here)
        LDY     STORE+2
        INY
        BNE     STORE1
        LDY     STORE+1         ; page $FF, where a WOZMON.A1 goes
        DB      TOP
STORE1: RTS


; ---- BYTE: A = the next byte of the file. If there are no more, A = 0 and the carry is on
BYTE:   JSR     COUNT1
        BEQ     BYTE2
BYTE1:  DB      GET
        BCS     FAILC1
        RTS
BYTE2:  LDA     #0
        SEC
        RTS
FAILC1: JMP     FAILC
; ---- One more byte. Z is on if COUNT, of three bytes, comes to 0
COUNT1: INC     COUNT
        BNE     COUNT2
        INC     COUNT+1
        BNE     COUNT2
        INC     COUNT+2
COUNT2: RTS

; ---- SAVE the bytes FROM to NUM as the file whose name is in NAME
SAVE:   LDX     #M_WHAT-TEXTS
        LDA     KIND            ; only an .A1 has an address in it
        BPL     SAVE9
        LDA     NUM
        CMP     FROM
        LDA     NUM+1
        SBC     FROM+1
        BCC     SAVE9
        JSR     FIND
        LDA     FILE
        BCC     SAVE1           ; it is there: write over it
        LDX     #M_FULL-TEXTS
        LDA     FREE
        STA     FILE
        BEQ     SAVE9
SAVE1:  LDX     #0
        STX     COUNT
        STX     COUNT+1
        STX     COUNT+2
        DB      WRITE
        BCS     FAILC2
        LDX     #2              ; where it goes, and where it starts: the same
SAVE2:  LDA     FROM
        JSR     PUTC
        LDA     FROM+1
        JSR     PUTC
        DEX
        BNE     SAVE2
        LDA     FROM
        STA     FETCH+1
        LDA     FROM+1
        STA     FETCH+2
FETCH:  LDA     $FFFF           ; (the address is written in here)
        JSR     PUTC
        LDA     FETCH+1
        CMP     NUM
        BNE     SAVE3
        LDA     FETCH+2
        CMP     NUM+1
        BEQ     SAVE4
SAVE3:  INC     FETCH+1
        BNE     FETCH
        INC     FETCH+2
        BNE     FETCH           ; always: $FFFF is the last there can be
SAVE9:  JMP     FAILED
FAILC2: JMP     FAILC
SAVE4:  LDA     #0              ; a 0 follows the last byte of every file, and is not counted
        DB      PUT
        BCS     FAILC2
        JSR     FINISH
        JSR     DIRSEC          ; now its entry: the sector of the directory that it is in comes to BUFFER,
        DB      READ
        LDX     #0
SAVE5:  JSR     BYTE1
        STA     BUFFER,X
        INX
        BNE     SAVE5
        JSR     FINISH
        LDA     FILE            ;   the entry is changed there,
        ASL     A
        ASL     A
        ASL     A
        ASL     A
        TAX
        LDY     #0
SAVE6:  LDA     NAME,Y          ;   (the name, and COUNT, which stands after it)
        STA     BUFFER,X
        INX
        INY
        CPY     #16
        BNE     SAVE6
        JSR     DIRSEC          ;   and it goes back. Only half a sector is entries, and FINISH fills up
        DB      WRITE           ;   the rest with zeros
        LDX     #0
SAVE7:  LDA     BUFFER,X
        DB      PUT
        BCS     FAILC2
        INX
        BNE     SAVE7
        JSR     FINISH
        LDY     #M_SAVED-TEXTS
        JSR     SAY
        CLC
        RTS
PUTC:   DB      PUT
        BCS     FAILC2
        JMP     COUNT1

; ---- DIRSEC: A and X = the sector of the directory that FILE's entry is in
DIRSEC: LDA     FILE
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        TAX
        LDA     #0
        RTS

; ---- FIND the file whose name is in NAME. The carry is off if it is there: then its entry is in ENTRY, and
;      its number in FILE. If it is not there, FREE is the first number that is free, or 0
FIND:   JSR     FIRST
FIND1:  JSR     NEXT
        LDX     #0
        LDA     ENTRY
        BNE     FIND2
        LDA     FREE
        BNE     FIND4
        LDA     FILE
        STA     FREE
        BNE     FIND4           ; always
FIND2:  LDA     ENTRY,X
        CMP     NAME,X
        BNE     FIND4
        INX
        CMP     #0              ; the 0 is the last that counts
        BNE     FIND2
        JSR     FINISH
        CLC
        RTS
FIND4:  LDA     FILE
        CMP     #255
        BNE     FIND1
        JSR     FINISH
        SEC
        RTS

; ---- FIRST: start the card, go to the folder that has files of this KIND, and see that it is one of ours: the first entry
;      of its directory says so
FIRST:  DB      CARD
        LDX     #M_CARD-TEXTS
        BCS     FAIL3
        LDA     #0              ; B8Script's folder is 0. Our own is the one that the ROM starts with
        LDY     KIND
        BMI     FIRST2
        DB      FOLDER
FIRST2:
        TAX
        STA     FREE
        STA     FILE
        DEC     FILE
        DB      READ
        BCS     FAILC4
        JSR     NEXT
        LDX     #M_OURS-TEXTS
        LDA     ENTRY
        CMP     #'B'
        BNE     FIRST1
        LDA     ENTRY+1
        CMP     #'1'
        BNE     FIRST1
        RTS
FIRST1: JSR     FINISH          ; (it keeps X)
        BCC     FAIL3           ; always
FAILC4: JMP     FAILC

; ---- NEXT: the next entry to ENTRY, and its number to FILE. There are 16 in a sector, and they fill half of it.
;      The small letters of its name become capitals, as those of everything that is typed do
NEXT:   INC     FILE
        LDA     FILE
        AND     #15
        BNE     NEXT1
        JSR     FINISH
NEXT1:  LDX     #0
NEXT2:  JSR     BYTE1
        CPX     #13
        BCS     NEXT3
        CMP     #'a'
        BCC     NEXT3
        CMP     #'z'+1
        BCS     NEXT3
        AND     #$DF
NEXT3:  STA     ENTRY,X
        INX
        CPX     #16
        BNE     NEXT2
        RTS

; ---- NAMED: the name at LINE,X goes to NAME, with an .A1 after it if it has no point. KIND is what it is
NAMED:  LDY     #0
        STY     DOT
NAMED1: LDA     LINE,X
        CMP     #'!'
        BCC     NAMED3          ; a space or the CR
        CMP     #'.'
        BNE     NAMED2
        STA     DOT
NAMED2: STA     ENTRY,Y
        INX
        INY
        CPY     #13
        BCC     NAMED1
WHAT:   LDX     #M_WHAT-TEXTS
FAIL3:  JMP     FAILED
NAMED3: LDA     DOT
        BNE     NAMED5
        TAX
NAMED4: LDA     KINDS,X
        STA     ENTRY,Y
        INY
        INX
        CPX     #3
        BNE     NAMED4
NAMED5: CPY     #13             ; 12 characters at the most, .A1 and all
        BCS     WHAT
        LDA     #0
        STA     ENTRY,Y
        JSR     KINDOF
        BNE     WHAT
        STY     KIND
        LDX     #12
NAMED6: LDA     ENTRY,X
        STA     NAME,X
        DEX
        BPL     NAMED6
        RTS

; ---- KINDOF: Z is on if the name in ENTRY ends in one of KINDS. Then Y = $FF for an .A1, and 2 for a .B8S
KINDOF: LDX     #$FF
KIND1:  INX
        LDA     ENTRY,X
        BNE     KIND1
        STX     WHERE
        LDY     #2
        JSR     KIND2
        BEQ     KIND3
        LDX     WHERE
        LDY     #6
KIND2:  LDA     ENTRY-1,X       ; from the back to the front, as far as the point
        CMP     KINDS,Y
        BNE     KIND3
        DEX
        DEY
        CMP     #'.'
        BNE     KIND2
KIND3:  RTS

; ---- HEX: NUM = the number at LINE,X. X goes on to what follows it, which is in A
HEX:    LDA     #0
        STA     NUM
        STA     NUM+1
HEX1:   LDA     LINE,X
        EOR     #'0'            ; '0' to '9' become 0 to 9,
        CMP     #10
        BCC     HEX2
        SBC     #$71            ;   and 'A' to 'F' $71 to $76, which are 0 to 5 now
        CMP     #6
        BCS     HEX4
        ADC     #10
HEX2:   LDY     #4
HEX3:   ASL     NUM
        ROL     NUM+1
        DEY
        BNE     HEX3
        ORA     NUM
        STA     NUM
        INX
        BNE     HEX1            ; always
HEX4:   LDA     LINE,X
        RTS

B8HEAD: DW      TEXTAT,B8START  ; what an .A1 file has in front, for a B8Script program
KINDS:  DB      '.A1.B8S'
TEXTS:                          ; the messages. The last character of each has bit 7 on
M_CARD: DB      'NO CAR','D'+$80
M_ERR:  DB      'CARD ERRO','R'+$80
M_OURS: DB      'NOT FORMATTE','D'+$80
M_FILE: DB      'NO FIL','E'+$80
M_ROOM: DB      'CANNOT LOAD I','T'+$80
M_FULL: DB      'CARD FUL','L'+$80
M_WHAT: DB      'WHAT','?'+$80
M_SAVED: DB     'SAVE','D'+$80
M_TYPE: DB      'TYPE',' '+$80
; the cells that a reset gives a value
QUIET:  DB      1               ; not 0: say nothing. At a reset
KIND:   DB      $FF             ; an .A1
ACROSS: DB      0               ; LIST: how many names still fit on the line, and 1
NAME:   DB      'WOZMON.A1',0
; and those that it does not
COUNT   EQU     NAME+13         ; how many bytes: 3. It has to stand after NAME
ENTRY   EQU     COUNT+4         ; an entry of the directory: the name and a 0, 13 bytes, and the length, 3
FILE    EQU     ENTRY+16        ; its number
FREE    EQU     FILE+1
STACK   EQU     FREE+1
WHERE   EQU     STACK+1
DOT     EQU     WHERE+1
LINE    EQU     DOT+1           ; the line that is typed: 40
BUFFER  EQU     LINE+40         ; half a sector of the directory: 256
LAST    EQU     BUFFER+255
