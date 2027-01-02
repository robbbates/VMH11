; ============================================================
;  What did not fit into the monitor's 2K: at $1400, where a KIM-1 has nothing. It is assembled
;  together with monitor.asm.
; ============================================================
        ORG     $1400

; ---- HELLO: what is printed after RS, and when Tab changes what the terminal is
HELLO:  DB      STRAP
        BNE     HELLO3
        DB      PANEL
        BNE     HELLO2
        LDX     #5              ; without a panel the digits are at the top: lines 2 to 4
HELLO1: LDA     #$0D
        DB      PRINT
        LDA     #$0A
        DB      PRINT
        DEX
        BNE     HELLO1
HELLO2: LDX     #M_KEYS-TEXTS
        BNE     SAY             ; always: X is not 0
HELLO3: LDX     #M_KIM-TEXTS
; ---- SAY the message at X. A # in it is a new line, and the last character has bit 7 on
SAY:    LDA     TEXTS,X
        AND     #$7F
        CMP     #'#'
        BNE     SAY1
        LDA     #$0D
        DB      PRINT
        LDA     #$0A
SAY1:   DB      PRINT
        LDA     TEXTS,X
        BMI     SAY9
        INX
        BNE     SAY
SAY9:   RTS
PRINT   EQU     $03             ; print A, whatever the terminal is just now
PANEL   EQU     $5B             ; A = 0: there is no panel

SAYSST: BNE     SAYSS1
        LDX     #M_OFF-TEXTS
        BNE     SAY
SAYSS1: LDX     #M_ON-TEXTS
        BNE     SAY

TEXTS:
M_KIM:  DB      '#T files, R step, P PC, Tab digits#KI','M'+$80
M_KEYS: DB      '#KIM-1#0-9 A-F, or:#N  AD, address#V  DA, data#+  next    -  back#G  GO'
        DB      '#S  ST, stop#P  PC, where it stopped#R  SST, one step at a time#Tab  teletype','#'+$80
M_ON:   DB      ' SST O','N'+$80
M_OFF:  DB      ' SST OF','F'+$80
M_ERR:  DB      ' ER','R'+$80
M_CARD: DB      '#NO CAR','D'+$80

; ---- The teletype's L: load a paper tape that is typed, or sent by the terminal's program. And Q: print one, from the address on show to the
;      one at EAL, with that one too
TAPEIN: LDA     #$80
        STA     DEVICE
        LDA     #0              ; (not $FF: to where the tape says)
        STA     ID
        JSR     READPT
        BCC     TAPE1
        LDX     #M_ERR-TEXTS
        JSR     SAY
TAPE1:  JMP     START
TAPEOUT: LDA    #$80
        STA     DEVICE
        LDA     EAL
        STA     ENDL
        LDA     EAL+1
        STA     ENDL+1
        INC     ENDL
        BNE     TAPE2
        INC     ENDL+1
TAPE2:  JSR     CRLF
        JSR     WRITEPT
        JMP     START

; ---- cells
DEVICE  EQU     $15C0           ; $80: the paper tape is the terminal. 0: it is a file
COUNTB  EQU     $15C1           ; how many bytes are left in a line
ENDL    EQU     $15C2
LINES   EQU     $15C4
COUNT   EQU     $15C6           ; how many characters: 3
WANT    EQU     $15C9
FILE    EQU     $15CB
FREE    EQU     $15CC
NUMBER  EQU     $15CD
ENTRY   EQU     $15D0           ; an entry of the directory: the name and a 0, 13 bytes, and the length, 3
BUFFER  EQU     $1600           ; half a sector of the directory: 256
