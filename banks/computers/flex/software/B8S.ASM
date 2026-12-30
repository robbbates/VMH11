* B8S: B8Script's own 6809 interpreter, run under FLEX.
*
*        B8S NAME        runs NAME.B8S (or NAME.TXT, or any NAME.EXT given)
*
* The interpreter is B8Script-interpreters/6809 in B8Script's repository, as it is
* built there, unchanged: one piece of code at ROM ($F000, or $E000 for the fast
* build) that finds its program at $8300, ending in a 0, and reaches the machine
* by JSR to seven addresses at $FF03-$FF17. tools/build_flex.py puts its bytes in
* B8S.CMD beside these: this file is only what is around it.
*
* What this file does:
*   1. The command (at $C100, where FLEX's commands go): it reads the program's
*      file into $8300 and puts a 0 after it. Then it keeps a copy of FLEX
*      ($C000-$DFFF) at $6000-$7FFF, since the program's heap may grow over FLEX,
*      and starts the interpreter.
*   2. The machine's seven addresses ($FF03-$FF17), each a JMP.
*   3. What they jump to ($F600 up, above every build of the interpreter and below
*      the ROM's own RAM at $FA00): send a character, read a key, the screen's
*      four ANSI sequences, and the way back: FLEX put back from its copy, and
*      FLEX's warm start.
*
* B8Script uses $8000-$82FF for its stacks and letters, $8300 up for the program
* and its heap, and nothing below $8000: so $6000-$7FFF is free for FLEX's copy.
*
* A ROM call is the code $01 and a byte after it, which says what the ROM is to
* do (6809.asm): 0 send A, 1 wait for a key and put it in A, 2 Z off if a
* key has come and on if not. Nothing else is changed by them.

ROM     EQU $F000       the interpreter's first byte, where it starts: $E000 for the fast build
PROG    EQU $8300       where it finds the program's text
TOP     EQU $BFFF       the text and its 0 must end below FLEX
COPY    EQU $6000       FLEX's copy: $6000-$7FFF
FLEXLO  EQU $C000       FLEX: $C000-$DFFF
FLEXHI  EQU $E000

WARMS   EQU $CD03       FLEX's warm start: its prompt again
PSTRNG  EQU $CD1E       CR LF, then the text at X up to a 4
GETFIL  EQU $CD2D       the next name on the command line into the FCB at X: carry set if none
RPTERR  EQU $CD3F       the error in the FCB at X, in words
FMS     EQU $D406       the file system: the job in the FCB at X; Z off on an error
ESC     EQU $1B

* ---------------------------------------------------------------- 1. the command
        ORG $C100
B8S     CLR FCB+12      (GETFIL leaves the extension alone if none is given)
        LDX #FCB
        JSR GETFIL      the name
        BCS USAGE
        LDA FCB+12      no extension given: .B8S
        BNE B8S1
        LDD #$4238      'B' '8'
        STD FCB+12
        LDA #'S
        STA FCB+14
B8S1    LDA #1          1: open the file to read it
        STA FCB
        JSR FMS
        BNE FAIL
        CLR FCB         0: the next byte, each time
        LDY #PROG
B8S2    JSR FMS         a byte of the file in A
        BNE B8S3        the end of the file, or an error
        TSTA
        BEQ B8S4        a 0 ends the text too
        STA ,Y+
        CMPY #TOP
        BNE B8S2
        LDX #BIG        no room left
        JSR PSTRNG
        JMP WARMS
B8S3    LDA FCB+1       the error: 8 is the end of the file
        CMPA #8
        BNE FAIL
B8S4    CLR ,Y          the 0 after the text
        LDA #4          4: close the file
        STA FCB
        JSR FMS
        BNE FAIL
        LDX #FLEXLO     FLEX's copy
        LDY #COPY
B8S5    LDD ,X++
        STD ,Y++
        CMPX #FLEXHI
        BNE B8S5
        LDA #13         CR and LF: the program's first line starts on a line of its own
        JSR SEND        (sent by the ROM: FLEX's own would look for a key, to pause)
        LDA #10
        JSR SEND
        JMP ROM         the interpreter

FAIL    JSR RPTERR      (X is the FCB still)
        JMP WARMS
USAGE   LDX #USE
        JSR PSTRNG
        JMP WARMS

USE     FCC /Use: B8S NAME, to run NAME.B8S/
        FCB 4
BIG     FCC /The program does not fit below $C000/
        FCB 4
FCB     RMB 320         the file's control block: FLEX's to use

* ---------------------------------------------------------------- 2. the seven addresses
        ORG $FF03
        JMP SEND        CONOUT: send A
        JMP KEY         KEY: a key in A if one has come, or A = 0
        JMP EXIT        EXIT: the program has ended
        JMP CLS         CONCLS: clear the screen, the cursor to the top left
        JMP EOL         CONEOL: clear to the end of the line
        JMP CUR         CONCUR: show the cursor if A is not 0, hide it if A = 0
        JMP AT          CONAT: the cursor to row X, column D, both from 0

* ---------------------------------------------------------------- 3. what they do
* SEND and KEY keep B, X, Y, U and DP. The four screen routines may change A, B, X
* and CC, and keep Y, U and DP.
        ORG $F600
SEND    FCB 1,0         ROM call 0: send A
        RTS

KEY     FCB 1,2         ROM call 2: has a key come?
        BNE KEY1
        CLRA            no: A = 0, and Z on
        RTS
KEY1    FCB 1,1         ROM call 1: the key, in A
        TSTA            Z as A says
        RTS

* The program has ended: FLEX as it was, and its prompt
EXIT    LDX #COPY
        LDY #FLEXLO
EXIT1   LDD ,X++
        STD ,Y++
        CMPY #FLEXHI
        BNE EXIT1
        JMP WARMS

CLS     LDX #TCLS
        BRA SAY
EOL     LDX #TEOL
        BRA SAY
CUR     LDX #TSHOW
        TSTA
        BNE SAY
        LDX #THIDE
        BRA SAY

* ESC [ row ; column H, both counted from 1
AT      ADDD #1         the column, from 1
        PSHS D
        TFR X,D         the row, from 1
        ADDD #1
        PSHS D
        LDX #TAT
        BSR SAY         ESC [
        PULS D
        BSR NUMBER
        LDA #';
        JSR SEND
        PULS D
        BSR NUMBER
        LDA #'H
        JMP SEND

* Send the text at X, up to a 0
SAY     LDA ,X+
        BEQ SAY1
        JSR SEND
        BRA SAY
SAY1    RTS

* Send D in decimal, with no 0s in front. Changes A, B and X
NUMBER  LDX #TENS
        CLR SEEN        no digit sent yet
NUM1    CLR DIGIT
NUM2    CMPD ,X         one more of this power of ten in D?
        BLO NUM3
        SUBD ,X
        INC DIGIT
        BRA NUM2
NUM3    TST DIGIT       a 0 in front is not sent: but the last digit always is
        BNE NUM4
        TST SEEN
        BNE NUM4
        CMPX #TENS+8
        BNE NUM5
NUM4    INC SEEN
        PSHS D
        LDA DIGIT
        ADDA #'0
        JSR SEND
        PULS D
NUM5    LEAX 2,X
        CMPX #TENS+10
        BNE NUM1
        RTS

TENS    FDB 10000,1000,100,10,1
DIGIT   FCB 0
SEEN    FCB 0
TCLS    FCB ESC
        FCC /[2J/
        FCB ESC
        FCC /[H/
        FCB 0
TEOL    FCB ESC
        FCC /[K/
        FCB 0
TSHOW   FCB ESC
        FCC /[?25h/
        FCB 0
THIDE   FCB ESC
        FCC /[?25l/
        FCB 0
TAT     FCB ESC
        FCC /[/
        FCB 0

        END B8S
