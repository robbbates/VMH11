; ============================================================
;  The monitor of the Apple 1 in ROM bank 11: 256 bytes, which the ROM puts at $FF00 at every reset.
;
;  It does what WozMon's commands do, and it was written from a description of them and not from
;  WozMon's listing. The places that programs call are where WozMon has them: START, NEXT, PRBYTE,
;  PRHEX and ECHO. ECHO and what is built on it keep X and Y, and ECHO keeps A too.
;
;     300            look at a byte               0300: A9
;     300.31F        look at a range, 8 a line
;     .31F           from the byte after the last one that was looked at
;     300: A9 1 20   put bytes there. What was at $0300 before is shown
;     : EF FF        put more after the last ones
;     300R           run what is at $0300
;     300 310 320    any number of these in one line, up to 127 characters
;  Backspace takes a character back, and shows a _ as an Apple 1 did. Esc drops the line, and so does
;  anything that is none of these: a new \ says so. A line feed is passed over, so a file with CR LF
;  at its line ends can be pasted.
;
;  To assemble it: python3 tools/asm65.py banks/computers/6502/software/apple1/monitor.asm -o banks/computers/6502/software/apple1/monitor.bin
; ============================================================

KEY     EQU     $D010           ; the key, with bit 7 on
KEYCR   EQU     $D011           ; bit 7 on: there is one
SCREEN  EQU     $D012
LINE    EQU     $0200           ; the line that is typed
; The monitor's cells are in the same eight bytes that WozMon uses, so a program that keeps clear of one keeps
; clear of the other
AT      EQU     $24             ; the last address looked at
TO      EQU     $26             ; where the next byte goes
NUM     EQU     $28             ; the number being read
FROM    EQU     $2A             ; where in the line it started
DOING   EQU     $2B             ; 0, or the '.' or the ':' that the next number belongs to

        ORG     $FF00
START:  CLD
        LDA     #'\'
        JSR     ECHO
        BNE     NEXT            ; always: ECHO keeps A and the flags

; One more key, without bit 7. It waits. A line feed is not for us
GETKEY: LDA     KEYCR
        BPL     GETKEY
        LDA     KEY
        AND     #$7F
        CMP     #$0A
        BEQ     GETKEY
        RTS

RUBOUT: DEY                     ; take a character back
        BPL     TYPED
        BMI     NEXT            ; there was nothing to take back
RUN:    JMP     (AT)

        ORG     $FF1F
NEXT:   JSR     CR              ; ---- $FF1F: a new line
        LDY     #0
TYPED:  JSR     GETKEY
        CMP     #$1B
WRONG:  BEQ     START           ; Esc
        JSR     ECHO
        CMP     #'_'
        BEQ     RUBOUT
        STA     LINE,Y
        CMP     #$0D
        BEQ     READ
        INY
        BPL     TYPED
        BMI     START           ; 128 characters: too long

; ---- The line is there. Y is where we are in it, and X stays 0, for (AT,X) and (TO,X)
READ:   LDY     #0
        LDX     #0
READ1:  STX     DOING
ITEM:   LDA     LINE,Y
        INY
        CMP     #$0D
        BEQ     NEXT
        CMP     #'.'
        BCC     ITEM            ; a space, or a comma
        BEQ     MARK
        CMP     #':'
        BNE     ITEM2
MARK:   STA     DOING
        BEQ     ITEM            ; always
ITEM2:  CMP     #'R'
        BEQ     RUN
        DEY                     ; it has to be a number
        STY     FROM
        STX     NUM
        STX     NUM+1
DIGIT:  LDA     LINE,Y
        EOR     #'0'            ; '0' to '9' become 0 to 9,
        CMP     #10
        BCC     DIGIT2
        SBC     #$71            ;   and 'A' to 'F' $71 to $76, which are 0 to 5 now
        CMP     #6
        BCS     NUMBER
        ADC     #10
DIGIT2: LDX     #4
DIGIT3: ASL     NUM
        ROL     NUM+1
        DEX
        BNE     DIGIT3
        ORA     NUM
        STA     NUM
        INY
        BNE     DIGIT           ; always
NUMBER: CPY     FROM
        BEQ     WRONG           ; not one digit: it is nothing we know
        LDA     DOING
        BEQ     LOOK
        CMP     #'.'
        BEQ     RANGE
        LDA     NUM             ; ---- after a ':' each number is a byte to store
        STA     (TO,X)
        INC     TO
        BNE     ITEM
        INC     TO+1
        BCS     ITEM            ; always, from the CMP

LOOK:   LDX     #2              ; ---- a number alone: look there
LOOK1:  LDA     NUM-1,X
        STA     AT-1,X
        STA     TO-1,X
        DEX
        BNE     LOOK1
        JSR     SHOW            ; (and on: a range that ends here)
RANGE:  LDA     AT              ; ---- after a '.': all from the last one looked at up to that number
        CMP     NUM
        LDA     AT+1
        SBC     NUM+1
        BCS     READ1
        JSR     STEP
        BNE     RANGE           ; always: the flags are of the last digit printed

STEP:   INC     AT
        BNE     STEP1
        INC     AT+1
STEP1:  LDA     AT
        AND     #7              ; a new line at every address that ends in 0 or 8
        BNE     SHOW2
SHOW:   JSR     CR              ; ---- the address on a new line, and the byte there
        LDA     AT+1
        JSR     PRBYTE
        LDA     AT
        JSR     PRBYTE
        LDA     #':'
        DB      $03             ; (the ROM's own "print A": one byte, where JSR ECHO is three)
SHOW2:  LDA     #' '            ; ---- only the byte
        DB      $03
        LDA     (AT,X)          ; (and on into PRBYTE)

        IF      *!=$FFDC
        .ERROR  PRBYTE has to be at $FFDC
        ENDIF
PRBYTE: PHA                     ; ---- $FFDC: print A as two hex digits
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        JSR     PRHEX
        PLA
PRHEX:  AND     #$0F            ; ---- $FFE5: print A's low half as one
        CMP     #10
        BCC     PRHEX2
        ADC     #6              ; (and the carry: 7, from '9' to 'A')
PRHEX2: ADC     #'0'
ECHO:   STA     SCREEN          ; ---- $FFEF: print A. The ROM waits until the screen is ready, so nobody
        RTS                     ;      has to look at $D012 first. A program that does finds it ready
CR:     LDA     #$0D
        BNE     ECHO            ; always

        ORG     $FFFA
        DW      $0F00           ; NMI, RESET and IRQ. Nothing on VMH11 pulls NMI or IRQ, but BRK
        DW      START           ;   goes through the last: to $0000, as on an Apple 1
        DW      $0000
