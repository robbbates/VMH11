; ============================================================
;  A Sinclair ZX81 with 16K of memory, for VMH11: ROM bank 15.
;
;  A ZX81 was four chips, and one of them was a Z80 that did everything: it ran the BASIC, it looked at the keys, and it made the
;  television picture, line by line. The program for all that is the ZX81's own ROM, 8K. It is not in this ROM: it comes from
;  the card, ZX81.ROM in the folder P, and is put in RAM at address 0, where a ZX81 has it. Here is the Z80 that runs it
;  (banks/shared/z80.asm, the one of ROM bank 9), and what was around the Z80: the keys, the picture, the time and the tape.
;  docs/zx81.md says how to use it, and follows one frame, and one key, from beginning to end.
;
;  THE ZX81'S ROM IS NOT CHANGED TO FIT, but for the tape and one byte. It says itself what it wants, by five instructions:
;     OUT ($FE)   the program may go on now, until the picture is due again       NMIS, in ports.asm
;     OUT ($FD)   and now not                                                     ports.asm
;     EI, JP (HL) this is the place for the picture. HL is the screen             SHOW
;     IN          which keys are down?                                            PORTIN
;     HALT        wait for the end of a line                                      nothing to do
;  LOAD and SAVE would listen to a tape. So where the ROM begins to do that, there are two bytes of ours: see PATCH, and one more there.
;
;  ONE FRAME, a 50th of a second, 147,456 steps:
;     1. SHOW. It first waits until the time has come. The serial line is the clock: in a 50th of a second it carries
;        230 characters, and SHOW puts just that many into the RING every time. So when the ring is empty, a
;        frame has gone by. The line is never idle, and what is not needed for changes on the screen
;        sends the screen again, bit by bit: so what a disturbance spoiled is right again after a moment
;     2. The ZX81's ROM ends the picture, and does OUT ($FE): the program gets SHARE, half of what a ZX81 has for it in a frame
;     3. When that is used up, FRAME breaks in, as the last NMI did. The ROM looks at the keys and counts the frame
;     4. and it gives the program the other half. Then FRAME again, and EI, JP (HL): the next picture
;  What is left over of the time is the wait in 1. In FAST there is no 2 to 4: the program runs as fast as it can.
;
;  HOW MUCH OF ITS SHARE A PROGRAM HAS USED is reckoned at each jump that it takes: see JUMPED.
; ============================================================

; ---- the RAM. The ZX81 has $0000 to $7FFF: its ROM, nothing for 8K, and 16K of RAM. What is above is ours
DFILE   = $400C         ; the ZX81's own cells: where its screen is,
LASTK   = $4025         ;   the key it saw last,
ZXFLAGS = $4001         ;   bit 7: it runs a command or a program,
DEBOUNCE = $4027        ;   how long it takes no new one,
CDFLAG  = $403B         ;   and bit 7: this is SLOW. Bit 0: a key has come
ELINE   = $4014         ; where the program and its variables end
SHADOW  = $8000         ; what the terminal shows: 24 rows of 32 of the ZX81's characters
SHADOWE = $8300
RING    = $8300         ; characters on their way to the UART
CHL     = $8400         ; for each of the ZX81's characters: the left one of its two on the terminal,
CHR     = $8500         ;   the right one,
CHV     = $8600         ;   and 1 if they are in reverse
KEYQ    = $8700         ; keys typed ahead
SDBUF   = $8800         ; a sector of the card, and its checksum
SDNAME  = $8B00         ; the name of the file that is wanted
TXT     = $8C00         ; tables, and what this ROM says: three pages
TX2     = $8D00
TX3     = $8E00
PICKT   = $8F00         ; LOAD "": which file has which letter
SCR     = $FD00         ; the page that stores go through
PTAB    = $FF00         ; the Z80's flags for every byte

; ---- page $FE: the cells. $00 to $34, $49, $4A and $76 to $85 are z80.asm's. These are ours:
TLO     = $35           ; the program's share of this half frame, counted up to 0: low, high
THI     = $36
START   = $37           ; the low half of the address that the program jumped to last
NMION   = $38           ; not 0: the program has a share
HEAD    = $39           ; where the next character goes into RING, and which is the next to go out
TAIL    = $3A
GOAL    = $3B           ; where HEAD has to be when this frame's characters are all in
BURST   = $3D
OCH     = $3E
CH      = $3F           ; a key that came
PORTH   = $40           ; the high half of a port's address
PORTV   = $41           ;   and what is read there
; which keys are down. A key is a line of the address (ROW: one bit is 1) and a line of the answer (COL: one bit is 0)
ROW1    = $42           ; the last key that was pressed: these three in this order,
COL1    = $43
LEFT1   = $44           ;   and for how many frames more it is down. 0: until something else happens
ROW2    = $45           ; the one before
COL2    = $46
LEFT2   = $47
COL0    = $48           ; SHIFT: $FE if it is down, else $FF
        RETURNS $4B,$75         ; the ways back from the routines. The assembler shares them out
ROWX    = $86           ; the key that is being looked up
COLX    = $87
SHX     = $88
CAPS    = $89           ; it was a capital letter, or an arrow
CODE    = $8A           ; the ZX81's code for it
I       = $8B
T       = $8C
QHEAD   = $8D           ; the ring of keys typed ahead
QTAIL   = $8E
KDN     = $8F           ; the typed key is down for so many frames more
QUIET   = $90           ; for how many frames now the ZX81 has not waited for a key to be typed
GAME    = $91           ; not 0: a program has been running for a while
EDITING = $92           ; not 0: the ZX81 waits for a key to be typed
KUP     = $93           ; not 0: this terminal says when a key is let go
HOLDN   = $94           ; how many frames a key is down that was only pressed once
ESCN    = $95           ; an Escape came, and then what
NUM     = $96           ;   a number in it,
NUM1    = $97           ;   the first one,
SEP     = $98           ;   and what came before this one
TODO    = $99           ; a key that means us and not the ZX81
TOPL    = $9A           ; where the screen's first character is
TOPH    = $9B
OLDTL   = $9C           ;   and where it was the last time
OLDTH   = $9D
SAVSL   = $9E           ; how far the last look at the screen came: in the ZX81's screen, and in SHADOW
SAVSH   = $9F
SAVPL   = $A0
SAVPH   = $A1
ROWSN   = $A2           ; rows still to look at
CURL    = $A3           ; where the terminal's cursor is, as an address in SHADOW. $FF: nobody knows
CURH    = $A4
ATTR    = $A5           ; 1: what is sent now shows in reverse. 2: nobody knows
REFL    = $A6           ; what is to be sent again next
REFH    = $A7
KEEPL   = $A8
KEEPH   = $A9
RUNN    = $AA
VIEW    = $AB           ; 0: 64 columns. Else 32
SET     = $AC           ; which characters stand for the ZX81's blocks: 0 to 2
ROWG    = $AD           ; for GOTOXY
COLG    = $AE
TP      = $AF           ; where the next character of a text is
U       = $B0
BOOTED  = $B1           ; not 0: the ZX81's ROM is there
C0      = $B2           ; a command to the card: six bytes
C1      = $B3
C2      = $B4
C3      = $B5
C4      = $B6
C5      = $B7
SDSEL   = $B8           ; the card's cells: sd.asm says what they are
SDP     = $B9
SDTO    = $BA           ; two
SDIDLE  = $BC
SDN     = $BD           ; two
SDW     = $BF
SDNB    = $C0
SDQ     = $C1
SDJ     = $C2
SLOT    = $C3
DOFF    = $C4
DSEC    = $C5
SDT     = $C6
SDB     = $0E           ; (these two are registers, for speed. The card is only used where the Z80's own do not matter)
SDS     = $07
SDPRE   = C0-40
BUFL    = $C7           ; the next byte in SDBUF
BUFH    = $C8
DSTL    = $C9           ; where a file goes in memory, or comes from,
DSTH    = $CA
LENL    = $CB           ;   and how much of it is left
LENH    = $CC
N       = $CD

SHARE   = $F1C0         ; half of what a program has in a frame of SLOW: 54 lines of 149 clock periods, or 1,829 units of 4.4. Here
                        ;   it is 1,856, which is right for BASIC and games together, as measured: 64, until TLO overflows from $C0,
                        ;   and then 14 times 128. So THI goes from $F1 to 0
FRAMEC  = 229           ; characters on the line in a frame. It would be 230.4, but the line stands still now and then, for
                        ;   longer than PUMP can know. With 229, games were measured to have from 0.99 to 1.02 of the true time a frame

; ---- page $FE: the UART. Always store to it by naming its cell: docs/instruction-set.md says why
RBR     = $F8           ; a character in, or out
DLM     = $F9
FCR     = $FA
LCR     = $FB           ; the line control register. It is 0 after a reset and at no other time
MCR     = $FC           ; flow control, and three pins to the card
LSR     = $FD           ; bit 0: a character has come. Bit 5: sixteen may be sent
MSR     = $FE           ; bit 7: the card's data line

; ============================================================
;  How much has the program done? z80.asm says where these macros stand
; ============================================================
; A ZX81's instructions take from 4 clock periods to 23. To count each would cost 3,500 bytes, and there is no room for that. But a program
; runs in a straight line from where one jump lands to where the next begins. Such a stretch takes 4.4 clock periods a byte,
; near enough, and a jump 13 more, a call 35. So with 4.4 periods as the unit, it is just the bytes, and 3 for a jump, and
; that is all there is to do at a jump. On eleven real games this was between 0.95 and 1.03 of the true time.
;
; When the low half overflows, six thousand times a second, there may be something to do: see AGAIN. Then the
; jump is not done now. It has changed nothing yet, so later the same instruction simply begins again
        MACRO JUMPED
        LDA PCL
        SUB START               ; the bytes since the last landing. (Only the low halves: a stretch is not longer than a page)
        ADD #\1
        ADDS TLO
        JC  AGAIN
        ENDM
        MACRO JUMPEDM
        JUMPED \1
        ATCODE1
        ENDM
        MACRO LANDED
        STA START
        ENDM
        MACRO LANDEDJ
        STA START
        LDA PCL+
        ENDM
        MACRO LANDEDR
        LDA PCL
        STA START
        ENDM
        MACRO BLOCKED           ; LDIR takes 21 clock periods a byte
        LDA #5
        ADDS TLO
        JC  \1
        ENDM
        MACRO PORTBC
        LDA BB
        STA PORTH
        LDA CC
        CALL PORTIN
        ENDM
        INCLUDE ../../shared/z80.asm

; ---- LDIR and LDDR stop before a byte. If C is 0, they had taken one from B: see COUNT
        LOOSE
LDIRX:  LDA CC
        JNZ AGAIN
        INC BB
        JMP AGAIN

; ---- 128 units have gone by. If that was the last of the program's share, the frame goes on. If not, the UART gets its next characters:
;      it has room for 16, and they last 10,240 steps. (TLO overflows after 256, so half of that is put in at once)
        LOOSE
AGAIN:  LDA PCL
        STA START
        LDA #$80
        ORS TLO
        INC THI
        JN  AGAIN2
        LDA NMION
        JNZ FRAME
        LDA THI                 ; no picture is due: this is FAST, or a program that draws in points, with a routine of its own and by
        JNZ AGAIN2              ;   tricks with the hardware that a terminal knows nothing of. IX says which: it has that routine, and the
        LDA IXH                 ;   ZX81's own is at $0281. Say so after a second without a SHOW. (THI is 0 here some 22 times a second)
        XOR #$02
        JZ  AGAIN2
        INC DARK
        XOR #22
        JNZ AGAIN2
        LDA #<M_HIRES
        CALL NOTE
AGAIN2: CALL PUMP,GO

; ---- The program's share is used up. On a ZX81 the last of the NMIs finds A' = 0, and goes to $006F in its ROM. The
;      address where the program was is on the stack then. What is at $006F is EX AF,AF', which undoes the NMI's
;      own. Here nobody did that, so it begins one byte later. The next thing it does is OUT ($FD)
        LOOSE
FRAME:  STC NMION,#0
        SPDOWN FRAME1
FRAME1: PUSHPC 0
        STC PCL,#$70,#$00
        JMP GO

; ============================================================
;  SHOW: the picture
; ============================================================
; It is an EI in the ZX81's ROM, at $02B8, in a routine that a CALL went to. HL is the screen, with bit 15 on. B is how many ends
; of lines there are to show. With B = 1 it is no picture but the empty lines above or below one, in FAST. The hardware goes on with
; interrupts until they are over, and the last one returns from the routine, with HL one further.
; A, B, C, D, E, H, L and the flags are free here: the ZX81's ROM has them on the stack
        LOOSE
SHOW:   LDA BB
        XOR #1
        JNZ SHOW1
        INC LL
        JNZ SHOWN
        INC HH
SHOWN:  STC TLO,#0              ; the RET is a jump too, and if that began again it would be with this EI: so there is
        LDA PCL                 ;   nothing to count now
        STA START
        JMP RETT
        LOOSE
SHOW1:  STC DARK,#0
        LDA HH
        AND #$7F
        STA TOPH
        LDA LL                  ; the screen begins with an end of a line: go past it
        ADD #1
        STA TOPL
        JNZ SHOW2
        INC TOPH
SHOW2:  CALL KEYS
        LDA TODO
        JZ  SHOWW
        CALL OURS
; ---- the time. The ring holds this frame's characters. When only a few are left, the next frame begins. The 16 that the UART has
;      are 10,240 steps, and long before that there are new ones
SHOWW:  CALL PUMP
        LDA HEAD
        SUB TAIL
        SUB #10
        JNC SHOWW
        LDA #FRAMEC             ; so many go in: up to GOAL. If it became a few more the last time, HEAD is
        ADDS GOAL               ;   that much nearer to it now
; ---- Look at the whole screen: which characters are not as SHADOW has them? It goes on where it stopped the last time. So if more changes
;      than the line can take, everything still gets its turn.
;      S = HL is where we are in the ZX81's screen, P = DE is the same place in SHADOW
SCAN:   STC ROWSN,#24
        LDA SAVSL
        STA LL
        LDA SAVSH
        STA HH
        LDA SAVPL
        STA EE
        LDA SAVPH
        STA DD
        LDA TOPL                ; the screen has moved: from the top
        XOR OLDTL
        JNZ SCANT
        LDA TOPH
        XOR OLDTH
        JNZ SCANT
        LDA EE                  ; at the start of a row, there must be the end of a line before it
        AND #31
        JNZ CELL
        LDA LL
        SUB #1
        STA T
        LDA HH
        SBB #0
        LML T
        LMH A
        LDA M+
        XOR #$76
        JZ  CELL
SCANT:  LDA TOPL
        STA OLDTL
        STA LL
        LDA TOPH
        STA OLDTH
        STA HH
        STC EE,#<SHADOW
        STC DD,#>SHADOW
; ---- one character: 30 steps if it is the same, and there are 768
CELL:   LDA EE+
        LMPA
        STA AA                  ; what the terminal shows
        LDA LL+
        LMPA
        XOR AA
        JNZ DIFF
SAME:   INC LL
        JZ  SAMEP
SAME1:  INC EE
        AND #31
        JNZ CELL
        JMP ROWEND
        LOOSE
SAMEP:  INC HH
        JMP SAME1
; ---- it is another. If it is the end of the line, the line is shorter than 32, and the rest of it is empty
        LOOSE
DIFF:   XOR AA                  ; (this gives the new one back)
        STA HX
        XOR #$76
        JNZ DIFF1
        STA HX
        LDA AA
        JZ  SAME1               ; it was empty before. (S stays on the end of the line)
DIFF1:  LDA GOAL                ; is there room in this frame? GOAL - HEAD is 0 or a little less if there is not
        SUB HEAD
        SUB #1
        SUB #239
        JNC FULL
        PLANT DD,EE
        LDA HX
        ATPLANT EE
        STA M+
        CALL SEND
        LDA LL+                 ; is S on the end of the line?
        LMPA
        XOR #$76
        JZ  SAME1
        JMP SAME
; ---- the end of a row. The line has to go on: if there is little in the ring, a bit of the screen goes in again
        LOOSE
ROWEND: LDA LL+
        LMPA
        XOR #$76
        JNZ ROWE1
        INC LL
        JNZ ROWE1
        INC HH
ROWE1:  LDA EE
        JNZ ROWE2
        INC DD
        XOR #>SHADOWE
        JNZ ROWE2
        STC DD,#>SHADOW         ; the last: and the next is the first again
        LDA TOPL
        STA LL
        LDA TOPH
        STA HH
ROWE2:  CALL PUMP
        LDA HEAD
        SUB TAIL
        SUB #20
        JNC ROWE3
        LDA #8
        CALL RESEND
ROWE3:  DEC ROWSN
        JNZ CELL
        LDA #0                  ; all 24: and what is left of this frame's characters is the screen again
        CALL RESEND
FULL:   LDA LL
        STA SAVSL
        LDA HH
        STA SAVSH
        LDA EE
        STA SAVPL
        LDA DD
        STA SAVPH
        JMP SHOWN

; ---- Send A characters of the screen again (0: as many as there is room for in this frame), from where it stopped the last time
        LOOSE
RESEND: STA RUNN
        LDA EE
        STA KEEPL
        LDA DD
        STA KEEPH
        LDA REFL
        STA EE
        LDA REFH
        STA DD
RESEND1:
        LDA GOAL
        SUB HEAD
        SUB #1
        SUB #239
        JNC RESEND9
        LDA EE
        AND #31
        JNZ RESEND2
        STC ATTR,#2             ; (at the start of a row nothing is taken for granted)
RESEND2:
        LDA EE+
        LMPA
        STA HX
        CALL SEND
        INC EE
        AND #15
        JNZ RESEND3
        CALL PUMP
        LDA EE
        JNZ RESEND3
        INC DD
        XOR #>SHADOWE
        JNZ RESEND3
        STC DD,#>SHADOW
RESEND3:
        DEC RUNN
        JNZ RESEND1
RESEND9:
        LDA EE
        STA REFL
        LDA DD
        STA REFH
        LDA KEEPL
        STA EE
        LDA KEEPH
        STA DD
        RET RESEND

; ---- Send the ZX81's character HX to the place P. It is 14 characters at the most: 8 to go there, 4 for reverse or not, and 2
        MACRO RINGIN             ; A goes into the ring. In SHOW there is always room: see SHOWW
        LML HEAD,#>RING
        STA M+
        INC HEAD
        ENDM
        LOOSE
SEND:   LDA EE
        XOR CURL
        JNZ SENDG
        LDA DD
        XOR CURH
        JNZ SENDG
SEND1:  LDA HX
        AND #$BF                ; (bit 6 is not looked at)
        STA HX
        LML A,#>CHV
        LDA M+
        XOR ATTR
        JNZ SENDR
SEND2:  LML HX,#>CHL
        LDA M+
        RINGIN
        LDA VIEW
        JNZ SEND3
        LML HX,#>CHR
        LDA M+
        RINGIN
SEND3:  LDA DD                  ; the cursor is one further. At the end of a row the terminal does as it likes
        STA CURH
        LDA EE
        ADD #1
        STA CURL
        AND #31
        JNZ SEND4
        STC CURH,#$FF
SEND4:  RET SEND
        LOOSE
SENDR:  XOR ATTR                ; (what CHV said)
        STA ATTR
        CALL REVERSE,SEND2
        LOOSE
SENDG:  LDA EE                  ; the row: P is SHADOW + 32 x row + column
        SHR A                   ;   (what the carry puts in at the top is cut off by the AND)
        SHR A
        SHR A
        SHR A
        SHR A
        AND #7
        STA T
        LDA DD
        AND #3
        ADD A
        ADD A
        ADD A
        ADD T
        ADD #1
        STA ROWG
        LDA EE
        AND #31
        STA T
        LDA VIEW
        JNZ SENDG1
        LDA T
        ADDS T
SENDG1: LDA T
        ADD #1
        STA COLG
        CALL GOTOXY,SEND1

; ============================================================
;  To the terminal
; ============================================================

; ---- Give the UART its next 16 characters, if it has none left
        LOOSE
PUMP:   LDA LSR
        AND #$20
        JZ  PUMP9
        LDA LSR
        AND #$40
        JZ  PUMP0
        DEC GOAL                ; the last one has gone too, and the line stood still for about the time of a character: so that
                                ;   is one less for this frame. (On the average. See FRAMEC)
PUMP0:  STC BURST,#$F0
PUMP1:  LDA TAIL
        XOR HEAD
        JZ  PUMP9
        LML TAIL,#>RING
        LDA M+
        STA RBR
        INC TAIL
        INC BURST
        JNZ PUMP1
PUMP9:  RET PUMP

; ---- A = a character to send: into the ring. If that is full, wait until it is not
        LOOSE
OUT:    STA OCH
OUT1:   LDA HEAD
        ADD #1
        XOR TAIL
        JZ  OUT2
        LDA OCH
        RINGIN
        RET OUT
        LOOSE
OUT2:   CALL PUMP,OUT1

; ---- Send the text at TP, in page TX2, up to its 0. TP is behind it afterwards
        LOOSE
SAYA:   STA TP                  ; (CALL SAY/SAYA: the text at A)
SAY:    LML TP,#>TX2
        LDA M+
        STA U
        INC TP
        LDA U
        JZ  SAY1
        CALL OUT,SAY
SAY1:   RET SAY

; ---- The cursor goes to row ROWG, column COLG: ESC [ row ; column H
        LOOSE
GOTOXY: LDA #27
        CALL OUT
        LDA #'['
        CALL OUT
        LDA ROWG
        CALL NUMBER
        LDA #$3B                ; ;
        CALL OUT
        LDA COLG
        CALL NUMBER
        LDA #'H'
        CALL OUT
        RET GOTOXY
; ---- a number from 0 to 99
        LOOSE
NUMBER: STA T
        STC U,#'0'
        SUB #10
        JC  NUMB2
NUMB1:  STA T
        INC U
        LDA T
        SUB #10
        JNC NUMB1
        LDA U
        CALL OUT
NUMB2:  LDA T
        ADD #'0'
        CALL OUT
        RET NUMBER

; ---- What is sent now shows in reverse if ATTR is 1, and if not, not
        LOOSE
REVERSE:
        LDA #27
        CALL OUT
        LDA #'['
        CALL OUT
        LDA ATTR
        JZ  REV1
        LDA #'7'
        CALL OUT
REV1:   LDA #'m'
        CALL OUT
        RET REVERSE

; ---- An empty terminal with our few words at its right side. SHOW will send the ZX81's screen anew
        LOOSE
CLEAR:  LDA #<M_CLEAR
        CALL SAY/SAYA
        LDA #27                 ; ESC F: a Picoterm shows all 256 characters from now on, and so its blocks. Others know no ESC F
        CALL OUT
        LDA #'F'
        CALL OUT
        LDA #0
        STA CURL
        LML #0,#>SHADOW
        LDA #0
CLEAR1: STA M+                  ; (768 bytes, in three pages at once)
        LML CURL,#>SHADOW+256
        STA M+
        LML CURL,#>SHADOW+512
        STA M+
        INC CURL
        LML CURL,#>SHADOW
        JZ  CLEAR2
        LDA #0
        JMP CLEAR1
CLEAR2: STC ROWG,#1
        STC TP,#<M_HELP
CLEAR3: STC COLG,#67
        CALL GOTOXY
        CALL SAY
        INC ROWG
        XOR #HELPN+1
        JNZ CLEAR3
; the terminal's cursor is nowhere that we know of, and from now on the frames count again
SETTLED:
        STC CURH,#$FF
        STC ATTR,#2
        LDA HEAD
        STA GOAL
        STC OLDTH,#0            ; (and SCAN begins at the top)
        RET CLEAR

; ---- A = a text: put it at the right side, in the row under our few words
        LOOSE
NOTE:   STA NOTEA
        LDA #<M_PLAIN
        CALL SAY/SAYA
        STC ROWG,#HELPN+2,#67
        CALL GOTOXY
        LDA NOTEA
        CALL SAY/SAYA
        CALL CLEAR/SETTLED
        RET NOTE

; ============================================================
;  The keys
; ============================================================
; A ZX81 has 40 keys in 8 half rows of 5, and a program sees them as they are: down or not. A terminal sends characters.
; There are two ways from the one to the other:
;   While something is typed, a program line or the answer to an INPUT, a character is one stroke of a key, whatever
;   the clock says. They wait in KEYQ. The ZX81 wants to see a key twice, a frame apart, before it believes it
;   While a program runs, what counts is how long a key is down: see PRESS

; ---- What does the ZX81 read at a port? A = the low half of its address, PORTH the high one
        LOOSE
PORTIN: AND #1
        JNZ PORTNO
        LDA LSR
        AND #1
        JNZ PORTK
PORT2:  STC PORTV,#$7F          ; no key. Bit 6 is on: this is a British one, with 50 frames a second. And no sound from the tape
        LDA PORTH
        AND ROW1                ; a line of the address that is 0 asks for that half row
        JNZ PORT3
        LDA COL1
        AND PORTV
        STA PORTV
PORT3:  LDA PORTH
        AND ROW2
        JNZ PORT4
        LDA COL2
        AND PORTV
        STA PORTV
PORT4:  LDA PORTH
        AND #1                  ; SHIFT is in the first one
        JNZ PORT5
        LDA COL0
        AND PORTV
        STA PORTV
PORT5:  LDA PORTV
        RET PORTIN
        LOOSE
PORTNO: LDA #$FF
        RET PORTIN
        LOOSE
PORTK:  LDA QHEAD               ; a character has come. (If KEYQ is full it stays in the UART, and the terminal waits)
        ADD #1
        XOR QTAIL
        JZ  PORT2
        LDA RBR
        CALL KEYIN,PORT2

; ---- A = a character from the terminal. An Escape begins an arrow, ESC [ A, or a key that is let go, ESC [ 97 ; 1 : 3 u
        LOOSE
KEYIN:  STA CH
        LDA SDFLD               ; is this the very first key since the reset?
        JZ  KEYIN1
        LDA CH
        XOR #27                 ; an Escape: that is the page "how this works", or an arrow. KEYS waits and sees
        JZ  KEYIN1
        STC SDFLD,#0            ; any other: the line goes. SHOW does it, and the key does what it always does
        STC TODO,#1
KEYIN1: LDA ESCN
        JNZ KEYE
        LDA CH
        XOR #27
        JNZ KEYC
        INC ESCN
KEYIN9: RET KEYIN
KEYC:   LDA CH
        XOR #3
        JZ  KEYBRK
        XOR #3
        XOR #9                  ; the four that mean us and not the ZX81
        JZ  KEYO
        XOR #9
        XOR #11
        JZ  KEYO
        XOR #11
        XOR #12
        JZ  KEYO
        XOR #12
        XOR #15
        JZ  KEYO
KEYP:   LDA GAME
        JNZ KEYP1
        LDA CH                  ; it is typed
        LML QHEAD,#>KEYQ
        STA M+
        INC QHEAD
        RET KEYIN
        LOOSE
KEYP1:  CALL FIND
        JZ  KEYIN9
        CALL PRESS,KEYIN9
        LOOSE
KEYBRK: STC ROW1,#$80,#$FE      ; Ctrl-C is BREAK: the space, at once. A program in FAST looks at it too, and has no frames
        STC KDN,#5
        STC LEFT1,#5
        RET KEYIN
KEYO:   LDA CH
        STA TODO
        RET KEYIN
; inside an Escape
        LOOSE
KEYE:   DEC ESCN
        JNZ KEYE2
        STC NUM,#0,#0           ; (NUM1)
        STC SEP,#0
        LDA CH
        XOR #'['
        JNZ KEYC                ; it was the key Escape, and this is another key
        STC ESCN,#2
        RET KEYIN
        LOOSE
KEYE2:  STC ESCN,#2
        LDA CH
        SUB #'0'
        JC  KEYIN9
        SUB #10
        JNC KEYE3
        LDA NUM                 ; a digit: NUM = 10 x NUM + it
        ADD A
        ADD A
        ADD NUM
        ADD A
        ADD CH
        SUB #'0'
        STA NUM
        RET KEYIN
        LOOSE
KEYE3:  LDA SEP                 ; the first number is over
        JNZ KEYE4
        LDA NUM
        STA NUM1
KEYE4:  LDA CH
        SUB #$40
        JNC KEYE5
        LDA CH                  ; ; or :
        STA SEP
        STC NUM,#0
        RET KEYIN
        LOOSE
KEYE5:  STC ESCN,#0             ; and this letter ends it
        LDA CH
        XOR #'u'
        JNZ KEYE6
        LDA NUM1
        STA CH
        JMP KEYE7
KEYE6:  LDA CH                  ; A up, B down, C right, D left. The ZX81's codes are $70, $71, $73, $72
        SUB #'A'
        SUB #4
        JNC KEYIN9
        ADD #4
        STA T
        SHR A                   ; (0, 1, 2, 3 become 0, 1, 3, 2. The carry was on, and goes into bit 7: so this is no character
        XOR T                   ;   but a code of the ZX81's)
        OR  #$F0
        STA CH
KEYE7:  LDA SEP                 ; ESC [ 97 ; 1 : 3 u: the 3 says that it is let go
        XOR #':'
        JNZ KEYP
        LDA NUM
        XOR #3
        JNZ KEYP
        STC KUP,#1              ; so this terminal tells
        CALL FIND
        JZ  KEYIN9
        CALL ISKEY
        JZ  KEYU2
        SUB #1
        JNZ KEYIN9
        STC COL2,#$FF
        RET KEYIN
        LOOSE
KEYU2:  STC COL1,#$FF
        STC COL0,#$FF
        RET KEYIN

; ---- Which key is the character CH? A is not 0 if there is one: ROWX and COLX are the key, and SHX is SHIFT.
;      Its code in the ZX81's own alphabet comes from CHL, which has all that a ZX81 and a PC have both, or from SPECS. And
;      which key has that code on it, the ZX81's ROM says: at $007E it has 39 bytes for its keys, and at $00A5 39 for the same with SHIFT
        LOOSE
FIND:   STC SHX,#$FF,#0         ; (CAPS)
        LDA CH
        JNN FIND1
        AND #$7F                ; an arrow
        STA CODE
        STC CAPS,#2
        JMP FINDK
FIND1:  STC I,#<SPECS
FIND2:  LML I,#>TXT
        LDA M+
        JZ  FIND4
        XOR CH
        JZ  FIND3
        LDA #2
        ADDS I
        JMP FIND2
        LOOSE
FIND3:  LML I,#>TXT
        INM
        LDA M+
        STA CODE
        JMP FINDK
FIND4:  LDA CH                  ; a small letter is the key. A capital is the key with SHIFT
        SUB #'a'
        JC  FIND5
        SUB #26
        JNC FIND9
        LDA CH
        SUB #32
        STA CH
        STC CAPS,#1
FIND5:  STC I,#$0B
FIND6:  LML I,#>CHL
        LDA M+
        XOR CH
        JZ  FIND7
        INC I
        XOR #$40
        JNZ FIND6
FIND9:  LDA #0
        RET FIND
        LOOSE
FIND7:  LDA I
        STA CODE
        SUB #$26                ; a letter?
        JC  FIND8
        LDA CAPS
        XOR #1
        STA CAPS                ; now 1 says: a capital
        JMP FINDK
FIND8:  STC CAPS,#0
FINDK:  STC I,#$7E
FINDK1: LML I,#0
        LDA M+
        XOR CODE
        JZ  FINDK2
        INC I
        XOR #$CC
        JNZ FINDK1
        JMP FIND9
        LOOSE
FINDK2: LDA I
        SUB #$7D                ; 1 to 39 without SHIFT, which is 0
        STA T
        SUB #40
        JC  FINDK3
        ADD #1
        STA T
        STC SHX,#$FE
FINDK3: LDA CAPS
        JZ  FINDK5
        STC SHX,#$FE
        LDA CODE
        SUB #$26
        JNC FINDK5              ; a capital is always the key with SHIFT
        LDA GAME                ; but an arrow is, in a game, only the key that it is painted on
        JZ  FINDK5
        STC SHX,#$FF
FINDK5: STC ROWX,#1             ; five keys to a half row
FINDK6: LDA T
        SUB #5
        JC  FINDK7
        STA T
        LDA ROWX
        ADDS ROWX
        JMP FINDK6
FINDK7: LDA T
        ADD #MASKS
        LML A
        LMH #$FE
        LDA M+                  ; 1, 2, 4, 8 or 16
        XOR #$FF
        STA COLX
        LDA #1
        RET FIND

; ---- Is the key that FIND found down already? A = 0: it is the first, 1: the second, 2: no
        LOOSE
ISKEY:  LDA ROWX
        XOR ROW1
        JNZ ISKEY1
        LDA COLX
        XOR COL1
        JZ  ISKEY9
ISKEY1: LDA ROWX
        XOR ROW2
        JNZ ISKEY2
        LDA COLX
        XOR COL2
        JNZ ISKEY2
        LDA #1
ISKEY9: RET ISKEY
        LOOSE
ISKEY2: LDA #2
        RET ISKEY

; ---- A key is pressed while a program runs. A terminal does not say when it is let go. It sends the letter once, and if the key is held,
;      again and again: but the second one comes only after half a second. So this is the rule, and it is CHIP-8's (ROM bank 17):
;        - A key is down for HOLDN frames
;        - The same letter again while it is still down: those are the repeats. It is down for 6 frames more
;        - The key before stays down for as long as it would have been: so two can be down at once
;      Ctrl-O makes HOLDN 0, and the next time 8 again: 0 is for keys that are down until another comes.
;      A terminal that does say it sends ESC [ 97 ; 1 : 3 u. The simulator page does, and kitty, foot, WezTerm and others, once
;      they were asked to. As soon as one such has come, a key is down until it is let go
        LOOSE
PRESS:  LDA SHX
        STA COL0
        CALL ISKEY
        JZ  PRESS1
        SUB #1
        JZ  PRESS2
        LDA HOLDN               ; a new one. The one before moves to second place, but not if there is only to be one
        JNZ PRESS3
        LDA KUP
        JNZ PRESS3
        STC COL1,#$FF
PRESS3: LDA COL1
        STA COL2
        LDA ROW1
        STA ROW2
        LDA LEFT1
        STA LEFT2
        LDA ROWX
        STA ROW1
        LDA COLX
        STA COL1
        LDA HOLDN
        STA LEFT1
        JMP PRESS4
PRESS1: LDA LEFT1
        JZ  PRESS4
        STC LEFT1,#6
PRESS4: LDA KUP
        JZ  PRESS5
        STC LEFT1,#0
PRESS5: RET PRESS
        LOOSE
PRESS2: LDA LEFT2
        JZ  PRESS5
        STC LEFT2,#6
        RET PRESS

; ---- All keys up
        LOOSE
KEYSUP: STC COL1,#$FF
        STC COL2,#$FF
        STC COL0,#$FF
        RET KEYSUP

; ---- Once a frame, from SHOW: is something being typed, or is a program running? And what is due with the keys.
;      The ZX81 waits for a key at $04CF. In SLOW that is the program, and its address is on the stack under the four pairs that the ROM
;      has put there. In FAST the ROM's own loop shows the pictures, and $04CF is where that will return to
        LOOSE
KEYS:   LDA SDFLD               ; an Escape as the very first key, and nothing behind it for five frames: so it is not an arrow
        JZ  KEYSA
        LDA ESCN
        JZ  KEYSA
        INC STW
        XOR #5
        JNZ KEYSA
        STC SDFLD,#1            ; once more from the beginning, with the page. Nothing is lost, for nothing was typed
        JMP AGAIN1
KEYSA:  LML #<CDFLAG,#>CDFLAG
        LDA M+
        JN  KEYS1
        LDA #2
        JMP KEYS2
KEYS1:  LDA #10
KEYS2:  ADD SPL
        STA T
        LDA SPH
        ADC #0
        LML T
        LMH A
        LDA M+
        SUB #$CF
        SUB #3
        JNC KEYSP
        LDA M+
        XOR #$04
        JNZ KEYSP
        STC EDITING,#1          ; it does
        STC QUIET,#0
        LDA GAME
        JZ  KEYST
        STC GAME,#0             ;   and it did not just now: a program has ended, or asks for something
        STC KUP,#0
        STC KDN,#0
        CALL KEYSUP
        LDA #<M_UPOFF
        CALL SAY/SAYA,KEYST
; it does not wait. After half a second of that, a program is running. But when a line has just been typed the ZX81 may be busy with it for
; a second or two. It says so itself: bit 7 of its FLAGS is on only while it runs something, and off while it lists. So as long as that
; is off, or something is typed ahead, it gets four
        LOOSE
KEYSP:  STC EDITING,#0
        LDA GAME
        JNZ KEYSG
        INC QUIET
        SUB #200
        JNC KEYSP1
        LML #<ZXFLAGS,#>ZXFLAGS
        LDA M+
        JNN KEYST
        LDA QHEAD
        XOR QTAIL
        JNZ KEYST
        LDA QUIET
        SUB #25
        JC  KEYST
KEYSP1: STC GAME,#1
        STC QTAIL,#0
        STC QHEAD,#0
        CALL KEYSUP
        LDA #<M_UPON
        CALL SAY/SAYA,KEYS9
KEYSG:  LDA LEFT1               ; the keys of a game: some come up now
        JZ  KEYSG1
        DEC LEFT1
        JNZ KEYSG1
        STC COL1,#$FF
        STC COL0,#$FF
KEYSG1: LDA LEFT2
        JZ  KEYS9
        DEC LEFT2
        JNZ KEYS9
        STC COL2,#$FF
KEYS9:  RET KEYS
        LOOSE
KEYST:  LDA KDN                 ; what is typed: a key is down for two frames, and then up for one,
        JZ  KEYST1
        DEC KDN
        JNZ KEYS9
        CALL KEYSUP,KEYS9
KEYST1: LDA EDITING             ;   and the next one goes down when the ZX81 waits for it
        JZ  KEYS9
KEYST2: LDA QHEAD
        XOR QTAIL
        JZ  KEYS9
        LML QTAIL,#>KEYQ
        LDA M+
        STA CH
        INC QTAIL
        CALL FIND
        JZ  KEYST2              ; (no key that a ZX81 has)
        LDA ROWX
        STA ROW1
        LDA COLX
        STA COL1
        LDA SHX
        STA COL0
        STC KDN,#2
        LML #<DEBOUNCE,#>DEBOUNCE
        STI #0                  ; the ZX81 waits for five frames without a key before it takes another. Its keys need that, and ours do not
        RET KEYS

; ---- A key that means us
        LOOSE
OURS:   LDA TODO
        STC TODO,#0
        XOR #1                  ; (the first key has come)
        JZ  OURS1
        XOR #1
        XOR #9
        JZ  OURSET
        XOR #9
        XOR #12
        JZ  OURVIEW
        XOR #12
        XOR #15
        JZ  OURHOLD
        CALL PICTURE            ; Ctrl-K: the keyboard
OURS1:  CALL CLEAR
        RET OURS
        LOOSE
OURSET: INC SET                 ; Tab: the next set of characters
        XOR #3
        JNZ OURS2
        STC SET,#0
OURS2:  CALL BUILD,OURS1
        LOOSE
OURVIEW:                        ; Ctrl-L: 64 columns, or 32
        LDA #11
        XORS VIEW
        JMP OURS2
        LOOSE
OURHOLD:                        ; Ctrl-O: how long a key is down
        LDA #8
        XORS HOLDN
        JZ  OURH0
        LDA #<M_H8
OURH1:  CALL NOTE
        RET OURS
OURH0:  LDA #<M_H0
        JMP OURH1

; ---- Ctrl-K: what is on the keys of a ZX81. Ten keys side by side, each eight characters wide, and four lines for each row of keys:
;      the word that it gives while the cursor is a K, the key itself, what it gives with SHIFT, and what after FUNCTION.
;      All that is in the ZX81's ROM already: the codes of the 39 keys but SHIFT at $007E, and with SHIFT at $00A5, and after FUNCTION
;      at $00CC. In all of them a key's place is its place in the wires: SHIFT Z X C V, A to G, Q to T, 1 to 5, 0 to 6, P to Y,
;      NEWLINE to H, space to B. So the right half of a row runs backwards
        LOOSE
PICTURE:
        LDA #<M_CLEAR
        CALL SAY/SAYA
        STC LEFTK,#15,#20+9     ; (RIGHTK) the places of 1 and, nine further than 0 is, of the end of that row
        STC ROWG,#1
PIC1:   STC KLINE,#0
PIC2:   STC COLG,#1
        CALL GOTOXY
        STC KCOL,#0
PIC3:   LDA KCOL
        SUB #5
        JC  PIC4
        LDA RIGHTK
        SUB KCOL
        JMP PIC5
PIC4:   LDA LEFTK
        ADD KCOL
PIC5:   STA KEYI
        STC CODE,#$78           ; (nothing)
        LDA KEYI
        JNZ PIC6
        LDA KLINE               ; SHIFT is in no table
        XOR #1
        JNZ PIC8
        STC CODE,#$7B
        JMP PIC8
PIC6:   LDA KLINE
        JZ  PIC7
        SUB #1
        JZ  PIC7
        SUB #1
        JZ  PIC6A
        LDA #$CC-$A5
PIC6A:  ADD #$A5-1
        ADD KEYI
        LML A,#0
        LDA M+
        STA CODE
        JMP PIC8
PIC7:   LDA #$7E-1              ; the key itself
        ADD KEYI
        LML A,#0
        LDA M+
        JZ  PIC7S
        STA CODE
        LDA KLINE
        JNZ PIC8
        LDA CODE                ; or its word: that is the letter's code and $C0, for the words are in the order of the letters
        ADD #$C0
        STA CODE
        SUB #$E6
        JNC PIC8
        STC CODE,#$78           ; (a digit has none)
        JMP PIC8
PIC7S:  LDA KLINE
        JZ  PIC8
        STC CODE,#$7A
PIC8:   LDA KLINE
        XOR #1
        JNZ PIC9
        STC ATTR,#1
        CALL REVERSE
PIC9:   CALL WORD
        LDA ATTR
        SUB #1
        JNZ PIC10
        STA ATTR
        CALL REVERSE
PIC10:  LDA #$20
        CALL OUT
        DEC WLEN
        JNZ PIC10
        INC KCOL
        XOR #10
        JNZ PIC3
        INC ROWG
        INC KLINE
        XOR #4
        JNZ PIC2
        INC ROWG
        LDA #5
        ADDS RIGHTK
        LDA LEFTK
        SUB #5
        STA LEFTK
        JNC PIC1
        STC TP,#0
PIC11:  LML TP,#>TX3
        LDA M+
        JZ  PIC12
        INC TP                  ; (nothing in there needs A again)
        SUB #1
        LML A,#>TX3
        LDA M+
        CALL OUT,PIC11
PIC12:  CALL KEYW
        RET PICTURE
; ---- Send the word for CODE. The ZX81's ROM has a list of its words from $0111 on, each with bit 7 on in its last letter: ?, then
;      those from $C0 to $FF, then $40 to $42. The names of the keys from $70 to $7B are ours. WLEN = how much of 8 columns is left
        LOOSE
WORD:   STC WLEN,#8
        LDA CODE
        JN  WORDT
        SUB #$70
        JNC WORDN
        ADD #$30
        JN  WORD1
        ADD #$41
        JMP WORDS
WORDT:  AND #$3F
        ADD #1
WORDS:  STC WORDL,#$11,#$01
        JMP WORDS1
WORDN:  STC WORDL,#<NAMES,#>TXT
WORDS1: STA T                   ; so many to go past
WORD2:  LDA T
        JZ  WORD4
        CALL WBYTE
        JNN WORD2
        DEC T
        JMP WORD2
WORD4:  CALL WBYTE
        STA CODE
        AND #$7F
        STA HX
        LDA WORDH
        JN  WORD5
        CALL WCHAR
        LDA CODE
        JNN WORD4
        RET WORD
WORD5:  LDA HX
        CALL OUT
        DEC WLEN
        LDA CODE
        JNN WORD4
        RET WORD
WORD1:  LDA CODE
        STA HX
        CALL WCHAR
        RET WORD
        LOOSE
WCHAR:  LML HX,#>CHL
        LDA M+
        CALL OUT
        DEC WLEN
        RET WCHAR
        LOOSE
WBYTE:  LDA WORDH
        LML WORDL
        LMH A
        LDA M+
        STA U
        INC WORDL
        JNZ WBYTE1
        INC WORDH
WBYTE1: LDA U
        RET WBYTE

; ---- Wait for a key of the terminal, for ourselves: it comes in A
        LOOSE
KEYW:   CALL PUMP
        LDA LSR
        AND #1
        JZ  KEYW
        LDA RBR
        RET KEYW

; ============================================================
;  Tables
; ============================================================
; ---- CHL, CHR and CHV: how the terminal shows each of the ZX81's 128 characters. $00 to $0A are blocks, $0B to $3F are signs, digits
;      and letters, and $80 more is the same in reverse. A block has four quarters: bit 0 of its code is the upper left one, bit 1 the
;      upper right and bit 2 the lower left. The lower right is always white: for a black one there are the codes from $80 up.
;      A terminal has blocks that are half a character: none, upper, lower and both, in this order in SETS. So a block
;      in reverse is number XOR 3, and needs no Escape
        LOOSE
BUILD:  LDA SET                 ; where this set's eight characters are
        ADD A
        ADD A
        ADD A
        ADD #<SETS
        STA N
        STC I,#0
BUILD1: LDA I
        AND #$7F
        ADD #<BLOCKS
        ADD VIEW
        LML A,#>TXT
        LDA M+
        STA U                   ; the left one's number, and the right one's
        SHR A
        SHR A
        SHR A
        SHR A
        CALL GLYPH
        LML I,#>CHL
        STA M+
        LDA U
        CALL GLYPH
        LML I,#>CHR
        STA M+
        LDA T                   ; 1 to be in reverse
        LML I,#>CHV
        STA M+
        INC I
        XOR #$0B
        JZ  BUILD2
        XOR #$80
        JNZ BUILD1
BUILD3: LDA I                   ; the signs. (I is $8B, and then $0B)
        AND #$7F
        SUB #$1C                ; from there on it is 0 to 9 and A to Z
        JC  BUILD5
        ADD #'0'
        SUB #'9'+1
        JC  BUILD6
        ADD #'A'-'9'-1
BUILD6: ADD #'9'+1
        JMP BUILD7
BUILD5: ADD #<SIGNS+17
        LML A,#>TXT
        LDA M+
BUILD7: LML I,#>CHL
        STA M+
        LDA #$20
        LML I,#>CHR
        STA M+
        LDA I
        ADD A
        SBB A
        AND #1
        LML I,#>CHV
        STA M+
        INC I
        AND #$3F
        JNZ BUILD3
        LDA I
        JNN BUILD4
        STC I,#$0B              ; (those in reverse came first)
        JMP BUILD3
BUILD4: RET BUILD
        LOOSE
BUILD2: STC I,#$80
        JMP BUILD1
; ---- A = the character for a half or whole block, its number in the low half of A. T = 1 if it has to be in reverse
        LOOSE
GLYPH:  AND #7
        STA CODE
        STC T,#0
        LDA I
        JNN GLYPH2
        LDA CODE
        SUB #4
        JC  GLYPH1
        STC T,#1                ; one of the greys
        JMP GLYPH2
GLYPH1: LDA CODE
        XOR #3
        STA CODE
GLYPH2: LDA CODE
        ADD N
        LML A,#>TXT
        LDA M+
        RET GLYPH

; ============================================================
;  The card
; ============================================================
; ---- LOAD and SAVE have found out the name when the ZX81's ROM comes here. After LOAD the program is in memory, with the ZX81's own cells
;      from $4009 on, just as SAVE took them: also where the program was, and whether it was SLOW. The ROM goes on at $0207, as after a tape,
;      and so a program that was saved by a line of its own goes on with the line after it
        PLACE $ED,$80           ; LOAD: DE is the name. With bit 15 on it is ""
        LDA DD
        JN  PICK
        CALL NAME
        CALL SDMNT
        STC SDNB,#0
        CALL SDFND
        JNZ NOFILE
LOADIT: STC DSTL,#$09,#$40
        CALL GETFILE
TAPEND: STC PCL,#$07,#$02
        JMP GO
        LOOSE
NOFILE: LDA #<M_NOFILE
        CALL NOTE
REPORTF:
        STC PCL,#$F4,#$02       ; the ZX81's own way to say it: report F, there is something about the name
        JMP GO

        PLACE $ED,$81           ; SAVE: HL is the name
        LDA LL
        STA EE
        LDA HH
        STA DD
        CALL NAME
        CALL SDMNT
        STC SDNB,#0
        CALL SDFND
        JZ  SAVE1               ; there is one of that name: it is written over
        CALL SDMNT/SDDIR
        STC SDNB,#13
        CALL SDFND
        JNZ FULLUP
SAVE1:  LML #<ELINE,#>ELINE     ; from $4009 up to where E_LINE points: that is the length
        LDA M+
        SUB #$09
        STA LENL
        LML #<ELINE+1,#>ELINE
        LDA M+
        SBB #$40
        STA LENH
        STA N
        LDA SLOT
        STA C3
        STC C4,#0
SAVE2:  LDA C4                  ; sector after sector, right out of memory. (The checksum moves BUFL on by two more: so it is set each
        ADD A                   ;   time.) What follows the program in the last sector does not matter
        ADD #$40
        STA BUFH
        STC BUFL,#$09
        LDA #7
        CALL SDIO
        INC C4
        LDA #$FE
        ADDS N
        JC  SAVE2
        CALL SDDIO/SDDRD        ; the directory again, with the name,
        STC TP,#0
        LDA DOFF
        STA I
SAVE3:  LML TP,#>SDNAME
        LDA M+
        STA T
        LML I,#>SDBUF
        STA M+
        INC I
        INC TP
        LDA T
        JNZ SAVE3
        LDA DOFF
        ADD #13
        STA I
        LDA LENL                ;   and the length
        LML I,#>SDBUF
        STA M+
        INC I
        LDA LENH
        LML I,#>SDBUF
        STA M+
        STI #0
        LDA #7
        CALL SDDIO,TAPEND
        LOOSE
FULLUP: LDA #<M_FULL
        CALL NOTE,REPORTF

; ---- The name at DE, in the ZX81's letters, and with bit 7 on in its last one, to SDNAME in ours, with .P after it
        LOOSE
NAME:   STC TP,#0
NAME1:  LDA EE+
        LMPA
        STA CODE
        AND #$3F
        LML A,#>CHL
        LDA M+
        LML TP,#>SDNAME
        STA M+
        INC TP
        XOR #10                 ; (10 and .P are the 12 that a name can have)
        JZ  NAME2
        INC EE
        JNZ NAME3
        INC DD
NAME3:  LDA CODE
        JNN NAME1
NAME2:  LML TP,#>SDNAME
        TEXT ".P\0"
        LML #13,#>SDNAME        ; (the name that no file has: see SDFND)
        STI #0
        RET NAME

; ---- The file that SLOT, DSEC and DOFF say, to memory from DST on. Nothing goes above $7FFF
        LOOSE
GETFILE:
        LDA DOFF
        ADD #13
        LML A,#>SDBUF
        LDA M+
        STA LENL
        LDA DOFF
        ADD #14
        LML A,#>SDBUF
        LDA M+
        STA LENH
        LDA SLOT
        STA C3
        STC C4,#0
GETF1:  LDA LENL
        OR  LENH
        JZ  GETF9
        STC BUFL,#0,#>SDBUF
        LDA #0
        CALL SDIO
        INC C4
        STC BUFL,#0,#>SDBUF
GETF2:  LDA DSTH
        JN  GETF9
        LDA BUFH
        LML BUFL
        LMH A
        LDA M+
        STA T
        PLANT DSTH,DSTL
        LDA T
        ATPLANT DSTL
        STA M+
        INC DSTL
        JNZ GETF3
        INC DSTH
GETF3:  INC BUFL
        JNZ GETF4
        INC BUFH
GETF4:  LESS1 LENL,GETF5
        DEC LENH
GETF5:  LDA LENL
        OR  LENH
        JZ  GETF9
        LDA BUFH
        XOR #>SDBUF+512
        JNZ GETF2
        JMP GETF1
GETF9:  RET GETFILE
; ---- LOAD "": the folder's programs, 20 to a page, each with a letter to choose it
        LOOSE
PICK:   CALL SDMNT
PICK0:  STC N,#0
        LDA #<M_CLEAR
        CALL SAY/SAYA
        LDA #<M_PICK
        CALL SAY/SAYA
PICK1:  LDA DOFF                ; go to the end of the name
        STA I
PICK2:  LML I,#>SDBUF
        LDA M+
        JZ  PICK3
        INC I
        JMP PICK2
PICK3:  LDA I                   ; does it end with .P? (An entry with no file has no name, and does not)
        SUB #2
        LML A,#>SDBUF
        LDA M+
        XOR #'.'
        JNZ PICK5
        LDA M+
        XOR #'P'
        JNZ PICK5
        STC COLG,#1
        LDA N
        ADD #3
        STA ROWG
        CALL GOTOXY
        LDA N
        ADD #'A'
        CALL OUT
        LDA #$20
PICK4A: CALL OUT
        INC DOFF
        SUB #1
        LML A,#>SDBUF
        LDA M+
        JNZ PICK4A
        LDA SLOT                ; (and DOFF as it was)
        ADD A
        ADD A
        ADD A
        ADD A
        STA DOFF
        LDA SLOT
        LML N,#>PICKT
        STA M+
        INC N
        XOR #20
        JZ  PICK6
PICK5:  CALL SDNXT
        JNZ PICK1
PICK6:  CALL KEYW
        STA CH
        XOR #$20
        JZ  PICK8
        LDA CH
        SUB #$20
        JC  PICK9
        LDA CH
        AND #$DF
        SUB #'A'
        JC  PICK6
        STA I
        SUB N
        JNC PICK6
        LML I,#>PICKT           ; this one. Its entry is the SLOTth of 16 bytes, 16 to a sector
        LDA M+
        STA SLOT
        ADD A
        ADD A
        ADD A
        ADD A
        STA DOFF
        LDA SLOT
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F
        STA DSEC
        CALL SDDIO/SDDRD
        CALL CLEAR,LOADIT
PICK8:  LDA SLOT                ; the space: the next page, or the first one again
        JZ  PICK
        CALL SDNXT
        JNZ PICK0
        JMP PICK
PICK9:  CALL CLEAR              ; Enter, or any other such key: none. Report D is what the ZX81 says after BREAK
        STC PCL,#$A6,#$03
        JMP GO

        MACRO SDGET             ; what sd.asm asks of this ROM. The next byte to write is in SDBUF,
        LDA BUFH
        LML BUFL
        LMH A
        LDA M+
        JMP \1
        ENDM
        MACRO SDPUT             ;   and one that was read goes there
        PLANT BUFH,BUFL
        LDA SDT
        ATPLANT BUFL
        STA M+
        ENDM
        MACRO SDSTEP
        INC BUFL
        JNZ SDST1
        INC BUFH
SDST1:  OR  A
        ENDM
        MACRO SDPTR             ;   wherever BUFL and BUFH say. The directory always goes to SDBUF
        ENDM
        MACRO SDDPTR
        STC BUFL,#0,#>SDBUF
        ENDM
        INCLUDE ../../shared/folders.asm
        MACRO SDFOLDER
        STI #F_P
        ENDM
        LOOSE
        INCLUDE ../../shared/sd.asm

; ---- what the card's routines find wrong
        LOOSE
SDNC:   LDA #<M_NOCARD
        JMP BADCARD
        LOOSE
SDOLD:  JMP SDFAIL
        LOOSE
SDNOT:  LDA #<M_NOTOURS         ; the folder has no mark. (A card that was formatted before there was a folder P has none)
        JMP BADCARD
        LOOSE
SDFAIL: LDA #<M_BADCARD
BADCARD:
        STA NOTEA
        LDA BOOTED
        JZ  BADBOOT
        LDA NOTEA
        CALL NOTE,REPORTF
; ---- before the ZX81's ROM is there: say what is wrong, wait for a key, and try again
        LOOSE
BADBOOT:
        LDA NOTEA
        CALL SAY/SAYA
        LDA #<M_BOOT
        CALL SAY/SAYA
        CALL KEYW,COLD

; ============================================================
;  Starting
; ============================================================
        LOOSE
COLD:   LDA #$83                ; 115,200 baud, 8 bits, no parity
        STA LCR
        STA FCR                 ; FIFOs on, and flow control at 8 characters
        LDA #4                  ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        LDA #3
        STA LCR                 ; (and now it is not 0: see NOP)
        LDA #$22                ; flow control on, both ways
        STA MCR
        STC SDFLD,#$18          ; the line "how this works" is to be shown
AGAIN1:
        INCLUDE ../../shared/clean.asm  ; a clean screen
        STC N,#TLO              ; all of our cells start as 0, but for N itself, which counts here
COLD2:  LML N
        STI #0
        INC N
        XOR #N
        JNZ COLD2
        INCLUDE ../../shared/z80-start.asm
        STC HOLDN,#8
        CALL KEYSUP
        CALL TEXTS
        CALL BUILD
        LDA #<M_CLEAR
        CALL SAY/SAYA
        CALL SDMNT              ; the card, and then the page at the start. What is in the ring has to go out before it
COLD3:  CALL PUMP
        LDA HEAD
        XOR TAIL
        JNZ COLD3
        CALL STPAGE
        LDM C2                  ; the ZX81's ROM, from the folder P to address 0
        STI #F_P
        CALL SDMNT/SDDIR
        LML #0,#>SDNAME
        TEXT "ZX81.ROM\0"
        STC SDNB,#0
        CALL SDFND
        JZ  COLD4
        LDA #<M_NOROM
        JMP BADCARD
COLD4:  STC DSTL,#0,#0
        CALL GETFILE
; PATCH: LOAD begins to listen at $0347 and SAVE to send at $02FF. There stands $ED $80 and $ED $81 now, which no Z80 knows: see LOAD
        AT  $0347
        STI #$ED
        STI #$80
        AT  $02FF
        STI #$ED
        STI #$81
; and at $0237, where the ROM counts its frames down, there is an LD B,(HL) that only passes the time. HL is the count. Once in 11 minutes, and
; 5 seconds after a start, that is the address of RBR: a key that had just come would be read there, and be gone. So it is LD B,H now
        AT  $0237
        STI #$44
        STC BOOTED,#1
        STC SAVPH,#>SHADOW
        STC REFL,#0,#>SHADOW
        CALL CLEAR
        STC STW,#0              ; (KEYS counts with it)
        LDA SDFLD
        JZ  COLD5
        AT  SDNAME              ; the line goes to the right, for the rest of the screen is the ZX81's
        BYTES 27
        TEXT "[5;67HEsc: how"
        BYTES 27
        TEXT "[6;67Hthis works\0"
        STC TP,#0
COLD6:  LML TP,#>SDNAME
        LDA M+
        JZ  COLD7
        CALL OUT
        INC TP
        JMP COLD6
COLD7:  CALL CLEAR/SETTLED
COLD5:
        STC IXH,#2              ; the ZX81 first looks at all its memory, and sets IX after that. AGAIN looks at IX before
        STC PCL,#0,#0
        JMP GO

        LOOSE
TEXTS:  AT  TXT
BLOCKS  = HERE                  ; the ZX81's blocks $00 to $0A, by number in the set: left, right
        BYTES $00,$10,$01,$11,$20,$30,$21,$31,$66,$55,$55
        BYTES $00,$10,$10,$10,$20,$40,$60,$30,$60,$50,$50       ;   and where there is only one: 32 columns
SETS    = HERE                  ; three sets of eight: none, upper, lower, both, left, light grey, grey, and one to spare
        BYTES $20,$DF,$DC,$DB,$DD,$B0,$B1,0     ; CP437, the IBM PC's
        BYTES $20,$95,$A2,$A0,$A0,$3A,$25,0     ; NuPetSCII, which is what a new Picoterm has
        BYTES $20,$27,$2E,$23,$23,$3A,$25,0     ; and what every terminal has: ' . # : %
SIGNS   = HERE                  ; $0B to $1B: " £ $ : ? ( ) > < = + - * / ; , . (There is no £ that all terminals have: it is a `)
        BYTES $22,$60,$24,$3A,$3F,$28,$29,$3E,$3C,$3D,$2B,$2D,$2A,$2F,$3B,$2C,$2E
SPECS   = HERE                  ; keys that a PC has for what a ZX81 has on SHIFT, and the ZX81's code for it
        BYTES 13,$76
        BYTES 8,$77,127,$77     ; Backspace is RUBOUT
        BYTES 32,0              ; the space
        BYTES 5,$75,33,$75      ; Ctrl-E and !: EDIT
        BYTES 6,$79             ; Ctrl-F: FUNCTION
        BYTES 7,$74             ; Ctrl-G: GRAPHICS
        BYTES 38,$DA,64,$DA     ; & @: AND
        BYTES 124,$D9           ; |: OR
        BYTES 94,$D8            ; ^: **
        BYTES 35,$DE            ; #: THEN
        BYTES 95,$DF            ; _: TO
        BYTES 37,$E0            ; %: STEP
        BYTES 126,$E3           ; ~: STOP
        BYTES 39,$C0            ; ': ""
        BYTES 91,$DB,93,$DC     ; [ ]: <= >=
        BYTES 123,$DD           ; {: <>
        BYTES 0
NAMES   = HERE                  ; the keys that are no character, from $70: the last letter of each has bit 7 on
        BYTES 'u','p'+128
        BYTES 'd','o','w','n'+128
        BYTES 'l','e','f','t'+128
        BYTES 'r','i','g','h','t'+128
        BYTES 'G','R','A','P','H'+128
        BYTES 'E','D','I','T'+128
        BYTES 'N','E','W','L','I','N','E'+128
        BYTES 'R','U','B','O','U','T'+128
        BYTES $20+128
        BYTES 'F','U','N','C','T'+128
        BYTES 'S','P','A','C','E'+128
        BYTES 'S','H','I','F','T'+128
        AT  TX2
M_CLEAR = HERE
        BYTES 27
        TEXT "[m"
        BYTES 27
        TEXT "[2J"
        BYTES 27
        TEXT "[?25l"
        BYTES 27
        TEXT "[H\0"
M_PLAIN = HERE
        BYTES 27
        TEXT "[m\0"
M_UPON  = HERE                  ; tell us when a key is let go (kitty's keyboard protocol, flag 2), and: do not
        BYTES 27
        TEXT "[=2u\0"
M_UPOFF = HERE
        BYTES 27
        TEXT "[=0u\0"
M_HELP  = HERE                  ; one for each row
        TEXT "^K  keys\0"
        TEXT "^L  64/32\0"
        TEXT "Tab blocks\0"
HELPN   = 3
M_PICK  = HERE
        TEXT "A letter, SPACE more, Enter none\0"
M_NOFILE = HERE
        TEXT "No such file\0"
M_HIRES = HERE
        TEXT "Hi-res: none\0"
M_FULL  = HERE
        TEXT "Folder full \0"
M_NOCARD = HERE
        TEXT "No card     \0"
M_NOTOURS = HERE
        TEXT "No folder P\0"
M_BADCARD = HERE
        TEXT "Card error  \0"
M_NOROM = HERE
        TEXT "No ZX81.ROM in folder P\0"
M_BOOT  = HERE
        TEXT "\r\nSee docs/zx81.md. Press a key\0"
M_H8    = HERE
        TEXT "^O: short   \0"
M_H0    = HERE
        TEXT "^O: stays   \0"
TX2END  = HERE
        AT  TX3                 ; under the picture of the keyboard
        TEXT "\r\n\n^E EDIT  ^F FUNCTION  ^G GRAPHICS  ^C BREAK  Backspace RUBOUT  capital SHIFT\r\n"
        BYTES 39,32,34,34       ; ' ""
        TEXT "  & AND  | OR  # THEN  _ TO  % STEP  ~ STOP  ^ **  [ <=  ] >=  { <>\0"
        RET TEXTS
NOTEA   = $CE
KLINE   = $CF           ; for the picture of the keyboard: which line of a key,
KCOL    = $D0           ;   which key of the row,
KEYI    = $D1           ;   its place in the ZX81's tables,
LEFTK   = $D2           ;   where the row's left half begins there,
RIGHTK  = $D3           ;   and where its right half ends
WORDL   = $D4           ; the next letter of a word
WORDH   = $D5
WLEN    = $D6
DARK    = $D7           ; how long there was no picture, for a program that has its own routine for one

; ============================================================
;  The page at the start, with its text, ZX81.TXT. A number types into KEYQ, and the ZX81 takes its keys from there, one by one
; ============================================================
SDFLD   = $D8           ; what these are, start-disk.asm says
STN     = $D9
STW     = $DA
STP     = PCL           ; (the Z80 has not begun yet)
        MACRO STNAME
        AT  SDNAME
        TEXT "ZX81.TXT\0"
        ENDM
        MACRO STREAD
        STC BUFL,#0,#>SDBUF
        LDA #0
        CALL SDIO
        ENDM
        MACRO STTYPE
        LML QHEAD,#>KEYQ
        STA M+
        INC QHEAD
        ENDM
        INCLUDE ../../shared/start-disk.asm
