; ============================================================
;  What made a 6502 a KIM-1: six digits and a keypad behind the port at $1740, two timers, and a monitor from $1800 to $1FFF.
;  The digits and keys are on the panel, ../../shared/panel.asm. With no panel the terminal is the panel. docs/kim1.md says how to use it.
;  6502.asm takes this file in.
;
;  The monitor is 6502 code, monitor.asm in the folder software/kim1. This ROM puts it into RAM at every reset, and does for
;  it what needs time to be right or wires to be moved: the codes $B3 to $F3 and $0B to $7B, below.
;
;  THREE THINGS ARE DIFFERENT FROM A REAL ONE, and most of this file is about them.
;
;  1. TIME. There is no clock to read on this machine, and no interrupt. So a program's own way through its code is the
;     clock. Every loop has a jump backwards in it, by a branch or a JMP: at each of them the length of the way back, in
;     bytes, is taken from the cell T. A byte of 6502 code takes about two of a KIM-1's microseconds, there and here. (A JMP that goes
;     back by 256 or more counts 8: nobody has run through all of that.) An RTS counts RETS, which is 12, for the call and what it
;     called. When T runs out, 512 microseconds have gone by: that is a TICK. 65c02.asm says what this costs, and
;     docs/kim1.md what the other ways would have. The PET has its interrupts from the same ticks.
;
;     The timers count ticks, and T. SCANDS and the other routines that light digits wait, by counting steps, for as long
;     as they took on a KIM-1, and count the ticks for it.
;
;  2. THE DIGITS. A KIM-1 lights one digit at a time, and the program goes round them so fast that all seem to be lit. The
;     panel's chip holds all eight by itself, and to tell it something takes 553 steps. So a store to the port is
;     not passed on. EVENT looks, at each of them, whether time went by since the one before. If so, that digit was
;     lit like that long enough to be seen: then it is passed on, if it is not lit like that already. And a digit that
;     nobody has lit again for 50 thousandths of a second goes dark.
;
;  3. ST AND SST. On a KIM-1 the key ST, and the switch SST after every instruction, stop the processor with
;     an NMI. Here every 32nd tick looks at the keys, and STOP does what an NMI would. For SST the monitor's way back into a
;     program puts a code that calls the ROM behind the next instruction, and takes it away again: STEP. So neither costs
;     a running program anything more.
; ============================================================

; ---- the 6502's memory
SAD     = $40           ; the port A of the digits and keys, at $1740: segments out, and a row of keys in
SBD     = $42           ;   and its port B: which digit, or which row
EXTRA   = $1400         ; code that did not fit into the monitor's 2K. On a KIM-1 there is nothing here
MONITOR = $1800
RST     = $1C22         ;   where it starts after a reset
TABLE   = $E7           ;   and its table of what to light for 0 to F, at $1FE7

; ---- page $FE: the KIM-1's own cells
; time. T, what is left of this tick, is in 6502.asm: 256 of them are one, and each is 2 microseconds
CLK     = $2A           ; ticks, round and round
RLO     = $2B           ; the timer: how long until it is at 0, in the same twos. Three bytes, and T is still to be added.
RMID    = $2C           ;   Below 0 it has run out
RHI     = $2D
TDIV    = $2E           ;   0 to 3: it counts 1, 8, 64 or 1024 microseconds at a time
JIT     = $2F           ; chance: it stops counting when a key is typed
; the digits
SEG     = $5A           ; the segments that are lit just now
DIG     = $5B           ; twice the number of the digit: 0 to 10. 12 and up is none
LASTD   = $5C           ;   and the one before
LIT     = $5D           ; not 0: LASTD has been lit since it was chosen
EVT     = $5E           ; T and CLK as they were at the last store to the port
EVC     = $5F
IX      = $60
; the keys
KEYC    = $61           ; the panel's key as it was
KEYT    = $62           ;   when CLK was this
VKEY    = $63           ; the key that is held down on the terminal, or $FF. A terminal does not say when one is let go:
VTIM    = $64           ;   so it is down for this many turns, and then up for some
PREVK   = $65           ; the key at the last turn
STOPQ   = $66           ; not 0: ST has been pressed
SST     = $67           ; not 0: the switch SST is on
TTY     = $68           ; not 0: the terminal is a teletype. 0: it is the panel, or there is a real one
SEEN    = $69           ; not 0: a program saw that a character is coming, but has not read it
; the panel on the terminal
DD      = $6A           ; twice the number of the digit that is looked at next
DROW    = $6B           ; the line of it that is drawn next: 1 to 3. 0: none
DSEG    = $6C           ; what it shows
DTEN    = $6D           ; the column: tens, and ones
DONE    = $6E
SPIN    = $6F
;         $70                   ; PNSH: 16 cells for what each digit shows, and the lamps. (Each digit has every second cell)
DRAWN   = $80           ;   the same: what of it is drawn on the terminal
AGE     = $90           ;   the same: how many turns until it goes dark. 0: it is dark
; SST
OPC     = $A0           ; the instruction that is next
TRON    = $A1           ; how many codes that call the ROM stand in the program: 0, 1 or 2
T1L     = $A2           ;   where, and what was there
T1H     = $A3
T1B     = $A4
T2L     = $A5
T2H     = $A6
T2B     = $A7
TRAPB   = $A8
ROW     = $A9           ; for the keys

; ---- STOKIM: a store to page $17, where the KIM-1 has its ports, its timers and 236 bytes of RAM. VV is the byte, and TL the low half.
;      Whatever is stored is also kept in the RAM byte with that address. So a port reads back as it was set,
;      and INC $1742, which some programs use to go from digit to digit, needs nothing of its own
        LOOSE
STOKIM: LDA TL
        AND #$B4
        XOR #$04
        JZ  TIMSET              ; $1704 to $1707, $170C to $170F, and the same from $1744: start a timer
        LDA TL
        SUB #$40
        AND #$FC
        JNZ STO3                ; the vectors, or RAM, or the port that nothing is on
        CALL EVENT              ; $1740 to $1743. What has been lit until now, and for how long?
        JMP STO3

; ============================================================
;  Time
; ============================================================

; ---- TICKIM: a tick is over, and the 6502 is between two instructions. Is it to stop?
        LOOSE
TICKIM: CALL TICK
        LDA STOPQ
        JNZ STOP1
        JMP GO
        LOOSE
STOP1:  LDA PCH                 ; ST does not stop inside the monitor. But if a program called it, that is not forgotten: with T at 0
        AND #$F8                ;   the next jump backwards asks again
        XOR #$18
        JNZ NMI
        LDA PCH
        XOR #$1C                ; here the monitor itself waits for a key: there is nothing to stop
        JZ  STOP2
        STC T,#0
        JMP GO
        LOOSE
STOP2:  STC STOPQ,#0
        JMP GO
; ---- TICK: 512 microseconds have gone by. It leaves TL, TH and VV alone, for some instructions are in the middle of
;      something when they call it.
;      Every tick: the timer, and whether the terminal has sent something. Every 32nd is a TURN: the digits and the keys.
;      The others may draw a piece of a digit
        LOOSE
TICK:   INC CLK
        LDA RMID                ; 256 less in the timer
        SUB #1
        STA RMID
        JNC TICK1
        DEC RHI
        XOR #$80                ; it ran out long ago: do not let it come round again
        JNZ TICK1
        STC RHI,#$C0
TICK1:  CALL POLL
        LDA CLK
        AND #31
        JZ  TURN
        LDA PNON                ; with no panel, and if the terminal is not a teletype: draw
        OR  TTY
        JNZ TICK9
        CALL DRAW
TICK9:  RET TICK

; ---- WAIT: a tick's time, 3,775 steps, less some 360 for what goes on around it: SCANDS is six of these, six digits, and a look at the keys.
;      As long as nobody has typed a key on the terminal, JIT counts too: so where it stops is chance
        LOOSE
WAIT:   STC SPIN,#256-155
WAIT1:  LDA LSR
        AND #1
        OR  KR
        JNZ WAIT2
        INC JIT
WAIT2:  INC SPIN
        JNZ WAIT1
        CALL TICK
        RET WAIT

; ---- TIMSET: a store to a timer. VV is the count, and TL AND 3 says of what: 1, 8, 64 or 1024 microseconds. RHI, RMID
;      and RLO become the count times half of that, less T
        LOOSE
TIMSET: LDA VV
        STA RLO
        STC RMID,#0,#0          ; (and RHI)
        LDA TL
        AND #3
        STA TDIV
        JNZ TIMS1
        LDA RLO                 ; 1: half of the count
        SHR A
        AND #$7F                ; (SHR takes the carry in at the top)
        STA RLO
        JMP TIMS3
        LOOSE
TIMS1:  STC IX,#256-2           ; 8: times 4, which is 2 places to the left
        XOR #1
        JZ  TIMS2
        STC IX,#256-5           ; 64: 5 places
        LDA TDIV
        XOR #2
        JZ  TIMS2
        STC IX,#256-9           ; 1024: 9 places
TIMS2:  LDA RLO
        ADD A
        STA RLO
        LDA RMID
        ADC A
        STA RMID
        LDA RHI
        ADC A
        STA RHI
        INC IX
        JNZ TIMS2
TIMS3:  LDA RLO
        SUB T
        STA RLO
        LDA RMID
        SBB #0
        STA RMID
        LDA RHI
        SBB #0
        STA RHI
        JMP STO3                ; (and the byte itself goes into RAM)

; ============================================================
;  Reading from page $17
; ============================================================

; ---- PIAKIM: a load from page $17. TL is the low half
        LOOSE
PIAKIM: LDA TL
        AND #4
        JNZ TIMGET              ; $1704 to $1707, or $1744 to $1747. ($1714 and $1754 too: IOMASK lets them pass)
        LDA TL
        XOR #SAD
        JZ  SADGET
        JMP PIAR9               ; or it is only RAM: and a port that was stored to is that too

; ---- TIMGET: a read of a timer. At an odd address: $80 if it has run out, or 0. At an even one: how far it is.
;      A program that waits for it reads it again and again, and is slower here than on a KIM-1. So a read counts as 6 more of T:
;      then a pause is as long as it was
        LOOSE
TIMGET: LDA #256-6
        ADDS T
        JC  TIMG1
        CALL TICK
TIMG1:  LDA RLO                 ; ROW, IX and A = the three bytes, with T
        ADD T
        STA ROW
        LDA RMID
        ADC #0
        STA IX
        LDA RHI
        ADC #0
        JN  TIMG5
        STA OPC
        LDA TL
        AND #1
        JNZ TIMG0
        LDA TDIV                ; how far: the same way back. 0: times 2
        JZ  TIMG6
        XOR #3
        JZ  TIMG4               ; 1024: 9 places to the right. That is the middle byte, and 1 more
        XOR #2                  ; (3 XOR 2 = 1, which is TDIV 2)
        JZ  TIMG3
        LDA IX                  ; 8: 2 places
        CALL TIMR
        CALL TIMR
        LDA ROW
        RET PIAR
        LOOSE
TIMG3:  CALL TIMR               ; 64: 5 places
        CALL TIMR
        CALL TIMR
        CALL TIMR
        CALL TIMR
        LDA ROW
        RET PIAR
        LOOSE
TIMG4:  LDA OPC
        ADD #$FF                ; the carry = bit 0 of the high byte, which is 0 or 1
        LDA IX
        SHR A
        RET PIAR
        LOOSE
TIMG0:  LDA #0
        RET PIAR
        LOOSE
TIMG5:  LDA TL                  ; it has run out
        AND #1
        JZ  TIMG6
        LDA #$80
        RET PIAR
        LOOSE
TIMG6:  LDA ROW                 ; it counts single microseconds, and goes on doing that after it has run out. Here is where programs
        ADD A                   ;   get their dice from: so chance is added
        ADD JIT
        RET PIAR
        LOOSE
TIMR:   LDA IX                  ; ROW and IX one place to the right
        ADD #0                  ; (the carry off)
        SHR A
        STA IX
        LDA ROW
        SHR A
        STA ROW
        RET TIMR

; ---- SADGET: a read of $1740. Which row of keys is asked for, $1742 says: 1, 3 and 5 are the three rows, of seven keys each, 
;      and a key that is down is a 0: the first of a row in bit 6. Row 7 is the jumper for the teletype, in bit 0, and
;      bit 7 the teletype's line, which is 0 while a character comes. A bit that is set to be an output reads as it was stored
        LOOSE
SADGET: STC ROW,#$FF
        LML #SBD,#KIM
        LDA M+
        AND #$1E
        JZ  SADG1
        XOR #2
        JZ  SADG2
        XOR #6                  ; (4 XOR 2)
        JZ  SADG3
        XOR #2                  ; (6 XOR 4)
        JNZ SADG6
        LDA TTY
        JZ  SADG6
        STC ROW,#$FE
        JMP SADG6
        LOOSE
SADG3:  LDA #7
SADG2:  ADD #7
SADG1:  STA IX                  ; the first key of the row
        CALL KEYNOW
        SUB IX
        JC  SADG6
        STA IX
        SUB #7
        JNC SADG6
        CALL PLACEK
        XOR #$FF
        STA ROW
SADG6:  LDA TTY
        JZ  SADG7
        LDA KR
        JZ  SADG7
        LDA SEEN
        JNZ SADG8
        STC SEEN,#1
SADG8:  LDA ROW
        AND #$7F
        STA ROW
SADG7:  LML #SAD+1,#KIM         ; which bits are outputs
        LDA M+
        XOR #$FF
        AND ROW
        STA ROW                 ; those that are not
        LML #SAD,#KIM
        LDA M+
        AND M+
        OR  ROW
        RET PIAR

; ---- PLACEK: A = the bit of a key in its row, whose number in the row is in IX: bit 6 for the first, 0. And one place to the right for each
;      after it
        LOOSE
PLACEK: STC DIG,#$40
PLACK1: LDA IX
        JZ  PLACK2
        DEC IX
        LDA DIG
        ADD #0                  ; (the carry off)
        SHR A
        STA DIG
        JMP PLACK1
        LOOSE
PLACK2: LDA DIG
        RET PLACEK

; ============================================================
;  The digits
; ============================================================

; ---- EVENT: a program is about to store to the port of the digits. How it has been until now, was that long enough
;      to be seen? It was if there was a loop since the last store. If a digit was lit, it is lit on the panel. And if a
;      digit was chosen all that time and nothing was lit in it, it is dark: a program that writes "HI" does that.
;      Some programs store the next digit's segments first and then choose the digit, or the other way round: in
;      between there is no loop, and so nothing is seen of it
        LOOSE
EVENT:  LDA T
        XOR EVT
        JNZ EV1
        LDA CLK
        XOR EVC
        JZ  EV9
EV1:    LDA T
        STA EVT
        LDA CLK
        STA EVC
        LML #SAD,#KIM
        LDA M+                  ; $1740: the segments,
        AND M+                  ; $1741: as far as they are outputs
        STA SEG
        LML #SBD,#KIM
        LDA M+                  ; $1742: 9, 11, 13 ... 19 are the digits
        AND #$1E
        SUB #8
        STA DIG
        XOR LASTD
        JZ  EV3
        LDA LIT                 ; it is another digit than before. Has the one before been lit?
        JNZ EV2
        LDA LASTD
        SUB #12
        JNC EV2
        LDA LASTD
        ADD #PNSH
        STA PNP
        LDA #0
        CALL PNPUT
EV2:    LDA DIG
        STA LASTD
        STC LIT,#0
EV3:    LDA SEG
        JZ  EV9
        LDA DIG
        SUB #12
        JNC EV9
        STC LIT,#1
        CALL LIGHT
EV9:    RET EVENT

; ---- LIGHT: SEG in the digit DIG, and it stays for 3 to 4 turns
        LOOSE
LIGHT:  LDA DIG
        ADD #AGE
        STA IX
        LML IX
        STI #4
        LDA DIG
        ADD #PNSH
        STA PNP
        LDA SEG
        AND #$7F                ; bit 7 is no segment on a KIM-1, and programs leave it on. Here it would be the point
        CALL PNPUT
        RET LIGHT

; ---- TURN: every 32nd tick, which is 61 times a second
        LOOSE
TURN:   CALL EVENT              ; (a digit that is lit and left alone)
        STC IX,#AGE
TURN1:  LML IX                  ; who has not been lit for so long that it is dark now?
        LDA M+
        JZ  TURN2
        SUB #1
        LML IX
        STA M+
        JNZ TURN2
        LDA IX
        SUB #AGE-PNSH
        STA PNP
        LDA #0
        CALL PNPUT
TURN2:  LDA #2
        ADDS IX
        XOR #AGE+12
        JNZ TURN1
        CALL KEYNOW             ; has S or R been pressed on the panel? A turn is longer than a key bounces
        XOR PREVK
        JZ  TURN3
        XOR PREVK
        STA PREVK
        XOR #$FF
        JZ  TURN2A
        STC SDFLD,#0            ; (a key of the panel can be the very first one too. From now on Esc would end what was begun)
TURN2A: LDA PREVK
        CALL SWITCH
TURN3:  LDA TTY
        JZ  TURNK
        LDA SEEN                ; the terminal is a teletype. A character that a program saw coming, and did not read, is over
        JZ  TURN4
        INC SEEN
        XOR #3
        JNZ TURN9
        STC SEEN,#0
        STC KR,#0
        JMP TURN9
        LOOSE
TURN4:  LDA KR
        JZ  TURN9
        LDA KB
        XOR #$1A                ; Ctrl-Z is ST
        JNZ TURN9
        STC KR,#0
        STC STOPQ,#1
TURN9:  RET TICK

; ---- SWITCH: A is a key that has just been pressed. If it is S or R, do it
        LOOSE
SWITCH: XOR #21
        JNZ SWIT1
        STC STOPQ,#1
SWIT9:  RET SWITCH
        LOOSE
SWIT1:  XOR #3                  ; (21 XOR 22)
        JNZ SWIT9
        LDA SST
        XOR #$6D                ; an S: so the last two digits, which a KIM-1 has not, show SS while the switch is on
        STA SST
        CALL SHOWSS
        RET SWITCH
        LOOSE
SHOWSS: STC PNP,#PNSH+12
        LDA SST
        CALL PNPUT
        STC PNP,#PNSH+14
        LDA SST
        CALL PNPUT
        RET SHOWSS

; ---- The terminal is the keypad. A key that is typed is down for 8 turns, an eighth of a second, and then up for 3: there are games
;      that look only ten times in a second. If the same
;      one comes again meanwhile it stays down: so a key that is held, and that the terminal repeats, is held here too
        LOOSE
TURNK:  LDA VTIM
        JZ  TURNK3
        DEC VTIM
        JNZ TURNK1
        LDA VKEY
        XOR #$FF
        JZ  TURN9
        STC VKEY,#$FF
        STC VTIM,#3
        JMP TURN9
        LOOSE
TURNK1: LDA KR
        JZ  TURN9
        LDA VKEY
        XOR #$FF
        JZ  TURN9
        CALL KEYOF
        XOR VKEY
        JNZ TURN9
        STC KR,#0
        STC VTIM,#8
        JMP TURN9
        LOOSE
TURNK3: LDA KR
        JZ  TURN9
        STC KR,#0
        CALL KEYOF
        STA PNK
        CALL SWITCH
        LDA PNK
        JN  TURN9
        XOR #21
        JZ  TURN9
        XOR #3
        JZ  TURN9
        LDA PNK
        STA VKEY
        STC VTIM,#8
        JMP TURN9

        MACRO KEYIS             ; if the character is \1, it is key \2
        STC IX,#\2
        LDA ROW
        XOR #\1
        JZ  KEYOFX
        ENDM
; ---- KEYOF: A = the number of the key that KB stands for, or $FF. 0 to F, and then N V + G P S R - and Tab, as 16 to 24
        LOOSE
KEYOF:  LDA KB
        SUB #'0'
        JC  KEYOF1
        SUB #10
        JNC KEYOF1
        ADD #10
        RET KEYOF
        LOOSE
KEYOF1: LDA KB
        OR  #$20                ; small letters
        SUB #'a'
        JC  KEYOF2
        SUB #6
        JNC KEYOF2
        ADD #16
        RET KEYOF
        LOOSE
KEYOF2: LDA KB
        STA ROW
        XOR #9                  ; Tab
        JZ  KEYOFT
        XOR #4                  ; Return (9 XOR 13) is + too: so a program can be typed as 1 8 Return A 9 Return
        JZ  KEYOFP
        LDA KB
        OR  #$20
        STA ROW
        KEYIS 'n',16            ; AD. The letters are those on the panel: docs/panel.md
        KEYIS 'v',17            ; DA
        KEYIS '+',18
        KEYIS '=',18            ;   (+ without the shift key)
        KEYIS ' ',18
        KEYIS 'g',19            ; GO
        KEYIS 'p',20            ; PC
        KEYIS 's',21            ; ST
        KEYIS 'r',22            ; SST
        KEYIS '-',23            ; one address back, which a KIM-1 has not
        LDA #$FF
        RET KEYOF
        LOOSE
KEYOFT: LDA #24
        RET KEYOF
        LOOSE
KEYOFP: STC IX,#18
KEYOFX: LDA IX
        RET KEYOF

; ---- KEYNOW: A = the key that is down, 0 to 24, or $FF. The terminal's if there is one, and else the panel's. To ask the panel takes
;      840 steps and more. So within one tick it is asked once: a program reads three rows of keys, one after the other
        LOOSE
KEYNOW: LDA VKEY
        XOR #$FF
        JNZ KEYN2
        LDA CLK
        XOR KEYT
        JZ  KEYN1
        LDA CLK
        STA KEYT
        CALL PNKEY
        STA KEYC
KEYN1:  LDA KEYC
        RET KEYNOW
        LOOSE
KEYN2:  LDA VKEY
        RET KEYNOW

; ---- DRAW: the digits on the terminal, three lines high. Each call looks at one digit, and if it has changed, the next three calls draw a
;      line of it each: 10 characters, which the UART takes at once when it is empty. So nothing ever waits
        LOOSE
DRAW:   LDA LSR
        AND #$20
        JZ  DRAW9
        LDA DROW
        JNZ DRAW2
        LDA #2                  ; the next digit
        ADDS DD
        AND #$0F
        STA DD
        ADD #PNSH
        STA IX
        LML IX
        LDA M+
        STA DSEG
        LDA DD
        ADD #DRAWN
        STA IX
        LML IX
        LDA M+
        XOR DSEG
        JZ  DRAW9
        LML IX
        LDA DSEG
        LML IX
        STA M+
        LDA DD                  ; its column: 3, and 4 for each digit, and a gap of 2 before the fifth and of 4 before the seventh
        ADD DD
        ADD #3
        STA DONE
        LDA DD
        SUB #8
        JC  DRAW0
        INC DONE
        INC DONE
        LDA DD
        SUB #12
        JC  DRAW0
        LDA #4
        ADDS DONE
DRAW0:  STC DTEN,#'0'
DRAW1:  LDA DONE
        SUB #10
        JC  DRAW2A
        STA DONE
        INC DTEN
        JMP DRAW1
        LOOSE
DRAW2A: STC DROW,#1
DRAW2:  LDA #27                 ; "ESC [ line ; column H" puts the cursor there
        STA RBR
        LDA #'['
        STA RBR
        LDA DROW
        ADD #'1'
        STA RBR
        LDA #';'
        STA RBR
        LDA DTEN
        STA RBR
        LDA DONE
        ADD #'0'
        STA RBR
        LDA #'H'
        STA RBR
        LDA DROW                ; then a line of the digit:     _      a
        XOR #1                  ;                              |_|   f g b
        JNZ DRAW3               ;                              |_|   e d c
        LDA #' '
        STA RBR
        LDA DSEG
        AND #$01
        CALL BAR
        LDA #' '
        STA RBR
        INC DROW
        RET DRAW
        LOOSE
DRAW3:  XOR #3                  ; (1 XOR 2)
        JNZ DRAW4
        LDA DSEG
        AND #$20
        CALL POST
        LDA DSEG
        AND #$40
        CALL BAR
        LDA DSEG
        AND #$02
        CALL POST
        INC DROW
        RET DRAW
        LOOSE
DRAW4:  LDA DSEG
        AND #$10
        CALL POST
        LDA DSEG
        AND #$08
        CALL BAR
        LDA DSEG
        AND #$04
        CALL POST
        STC DROW,#0
DRAW9:  RET DRAW
        LOOSE
BAR:    JZ  BAR0
        LDA #'_'
        STA RBR
        RET BAR
        LOOSE
BAR0:   LDA #' '
        STA RBR
        RET BAR
        LOOSE
POST:   JZ  POST0
        LDA #'|'
        STA RBR
        RET POST
        LOOSE
POST0:  LDA #' '
        STA RBR
        RET POST

; ============================================================
;  What the monitor asks the ROM for. calls.asm has the first eleven codes, and these go on from there
; ============================================================

; ---- The digits. SCANDS lights the six for the three bytes at $FB, $FA and $F9, for as long as on a KIM-1: 3 thousandths of a second
        PLACE $7B
        ONLYKIM
        CALL EVENT              ; (what the program lit before)
        STC ROW,#$FB
        STC DIG,#0
        JMP SCAN1
        LOOSE
SCAN1:  LML ROW,#0
        LDA M+
        STA HX
        SHR A
        SHR A
        SHR A
        SHR A
        CALL FIGURE
        LDA HX
        CALL FIGURE
        DEC ROW
        LDA DIG
        XOR #12
        JNZ SCAN1
        LDA #$13                ; the port is left as if the last digit had been lit, and put out again
        CALL PUTOUT
        STC HX,#256-6
SCAN2:  CALL WAIT
        INC HX
        JNZ SCAN2
        NEXT1
        LOOSE
FIGURE: AND #15                 ; light the figure A, and go on to the next digit
        ADD #TABLE
        LML A,#$1F
        LDA M+
        STA SEG
        CALL LIGHT
        INC DIG
        INC DIG
        RET FIGURE
        LOOSE
PUTOUT: STA VV                  ; $1740 = 0 and $1742 = A, with nothing more to be seen of it
        LML #SAD,#KIM
        STI #0
        LDA VV
        LML #SBD,#KIM
        STA M+
        AND #$1E
        SUB #8
        STA LASTD
        STC LIT,#1
        LDA T
        STA EVT
        LDA CLK
        STA EVC
        RET PUTOUT

; ---- One digit: A is what to light, and X the digit, as $1742 wants it. Half a thousandth of a second
        PLACE $B3
        ONLYKIM
        CALL EVENT
        LDA AA
        STA SEG
        LDA XX
        AND #$1E
        SUB #8
        JMP SHOW1
        LOOSE
SHOW1:  STA DIG
        SUB #12
        JNC SHOW2
        CALL LIGHT              ; (nothing at all may be lit too: a space)
SHOW2:  LDA XX
        CALL PUTOUT
        CALL WAIT
        NEXT1

; ---- Keys. $C3: is one down that a KIM-1 has? A = 0: no
        PLACE $C3
        ONLYKIM
        CALL KEYNOW
        SUB #21
        JNC ANYK9
        ADD #21
ANYK1:  SUB #7                  ; its number in its row
        JNC ANYK1
        ADD #7
        STA IX
        CALL PLACEK
        ANSWER AA
        NEXT1
        LOOSE
ANYK9:  LDA #0
        ANSWER AA
        NEXT1
; ---- $D3: which? A = 0 to $14, or $15 for none
        PLACE $D3
        ONLYKIM
        CALL KEYNOW
        SUB #21
        JC  WHICH1
        LDA #0
WHICH1: ADD #21
        ANSWER AA
        NEXT1
; ---- $0B: the same for the monitor's own keypad: with 23 for - and 24 for Tab, and $FF for none. ST means nothing there
        PLACE $0B
        ONLYKIM
        STC STOPQ,#0
        JMP PADKEY
        LOOSE
PADKEY: LDA PNON                ; the monitor has written on the screen, and waits: now the line "how this works" can come
        JNZ PADKEY1             ;   (with a panel it has written nothing, and the line is still there)
        CALL STLOW
PADKEY1:
        LDA KR                  ; a number on the page at the start types, with the same care: a key is pressed when the last one has been
        OR  VTIM                ;   let go, and the monitor looks for one. So none is lost while a tape is loading
        JNZ PADKEY3
        STTYPED PADKEY2
        JMP PADKEY3
        LOOSE
PADKEY2:
        STA KB
        STC KR,#$80
PADKEY3:
        CALL KEYNOW
        ANSWER AA
        NEXT1

; ---- $1B: A = 0 if the monitor is to use the keypad, and not 0 if the teletype
        PLACE $1B
        ONLYKIM
        LDA TTY
        ANSWER AA
        NEXT1
; ---- $4B: A says which from now on
        PLACE $4B
        ONLYKIM
        LDA AA
        STA TTY
        STC VKEY,#$FF
        CALL SCREEN
        NEXT1
; ---- $6B: the switch SST to its other side. A = 0 if it is off now
        PLACE $6B
        ONLYKIM
        LDA SST
        XOR #$6D
        STA SST
        CALL SHOWSS
        LDA SST
        ANSWER AA
        NEXT1
; ---- $5B: A = $80 if there is a panel
        PLACE $5B
        ONLYKIM
        LDA PNON
        ANSWER AA
        NEXT1

; ---- SCREEN: without a panel, the terminal is cleared when it becomes the panel, and when it stops being that
        LOOSE
SCREEN: LDA PNON
        JNZ SCRE9
        STC DROW,#0
        STC IX,#DRAWN           ; nothing is drawn
SCRE1:  LML IX
        STI #0
        INC IX
        XOR #DRAWN+16
        JNZ SCRE1
        CALL CSI
        LDA #'2'
        CALL EMIT
        LDA #'J'
        CALL EMIT
        CALL CSI
        LDA #'H'
        CALL EMIT
        CALL CSI
        LDA #'?'
        CALL EMIT
        LDA #'2'
        CALL EMIT
        LDA #'5'
        CALL EMIT
        LDA TTY                 ; "h" shows the cursor, and "l" hides it
        JZ  SCRE2
        LDA #'h'
        JMP SCRE3
        LOOSE
SCRE2:  LDA #'l'
SCRE3:  CALL EMIT
SCRE9:  RET SCREEN
        LOOSE
CSI:    LDA #27
        CALL EMIT
        LDA #'['
        CALL EMIT
        RET CSI

; ---- The teletype. $2B: wait for a character, and print it: a teletype's own line did that on a KIM-1. The code is done again and again
;      until there is one. A program that reads or prints is a program for the teletype: if the terminal is the panel, that is over
        PLACE $2B
        ONLYKIM
        CALL TELE
        CALL POLL
        JNZ GETC1
        CALL WAIT
        LDA STOPQ
        JNZ GETC4
        JMP GO
        LOOSE
GETC4:  STC STOPQ,#0            ; Ctrl-Z while a program waits for a character. It called $1E5A: so the way back is on the stack. If that
        LDA SP                  ;   goes into the monitor, the monitor itself is waiting, and there is nothing to stop
        ADD #2
        LML A,#1
        LDA M+
        AND #$F8
        XOR #$18
        JNZ NMI
        JMP GO
        LOOSE
GETC1:  STC KR,#0
        STC SEEN,#0
        LDA KB
        AND #$7F
        STA VV
        XOR #$1A
        JZ  GETC4
        LDA VV
        XOR #13
        JZ  GETC2
        LDA VV
        SUB #$20
        JC  GETC3               ; what is not a letter is not printed,
        LDA VV
        XOR #$7F
        JZ  GETC3               ;   nor is Delete
        LDA VV                  ; a small letter becomes a capital: a teletype has no others, and Microsoft's BASIC knows no others
        SUB #'a'
        JC  GETC2
        SUB #26
        JNC GETC2
        LDA VV
        SUB #$20
        STA VV
GETC2:  LDA VV
        CALL EMIT
GETC3:  LDA VV
        ANSWER AA
        NEXT1
; ---- $3B: print A. If a program saw that a character was coming and prints now, it will never read it: that character is lost, as it was
        PLACE $3B
        ONLYKIM
        CALL TELE
        LDA SEEN
        JNZ PUTC2
PUTC1:  LDA AA
        AND #$7F
        CALL EMIT
        NEXT1
        LOOSE
PUTC2:  STC SEEN,#0
        STC KR,#0
        JMP PUTC1
        LOOSE
TELE:   LDA TTY
        JNZ TELE9
        STC TTY,#1
        STC VKEY,#$FF
        CALL SCREEN
TELE9:  RET TELE

; ============================================================
;  ST, and SST
; ============================================================

; ---- NMI: what a 6502 does for one. The way back and the flags go on the stack, and on where $17FA and $17FB say: a KIM-1's
;      monitor goes there from $FFFA with JMP ($17FA)
        LOOSE
NMI:    STC STOPQ,#0
        CALL UNTRAP
        LDA PCH
        PUSHA
        LDA PCL
        PUSHA
        CALL GETP
        AND #$EF                ; (only BRK and PHP push the B on)
        PUSHA
        STC IFL,#4
        LML #$FA,#KIM
        LDA M+
        STA PCL
        LML #$FB,#KIM
        LDA M+
        STA PCH
        JMP GO

; ---- $F3: the monitor goes back into a program: RTI. If the switch SST is on, for one instruction
        PLACE $F3
        ONLYKIM
        PULL
        CALL SETP
        PULL
        STA PCL
        PULL
        STA PCH
        LDA SST
        JNZ STEP
        JMP GO

; ---- STEP: which instruction is it, and what can come after it? There the code $E3 is put, which calls the ROM: then what was there goes
;      back, and STOP. A branch has two ways to go on, and gets two. A real SST does not stop inside the monitor, so JSR SCANDS is one step
;      here as there: the code goes behind the JSR. (An instruction that stores into the one after it, or into itself, is
;      seen by this. A real one is not)
        MACRO PCBYTE            ; A = the byte \1 after PC
        LDA PCL
        ADD #\1
        STA TL
        LDA PCH
        ADC #0
        LML TL,#0
        LMH A
        LDA M+
        ENDM
        MACRO PCPLUS            ; TL and TH = PC and \1
        LDA PCL
        ADD #\1
        STA TL
        LDA PCH
        ADC #0
        STA TH
        ENDM
        LOOSE
STEP:   PCBYTE 0
        STA OPC
        JZ  STEP9               ; BRK goes to the monitor by itself
        XOR #$20
        JZ  STJSR
        XOR #$60                ; ($20 XOR $40)
        JZ  STRTI
        XOR #$20
        JZ  STRTS
        XOR #$E0                ; ($60 XOR $80)
        JZ  STBRA
        LDA OPC
        XOR #$4C
        JZ  STJMP
        XOR #$20
        JZ  STIND
        XOR #$10
        JZ  STINDX
        LDA OPC
        AND #$1F
        XOR #$10
        JZ  STBRA
        JMP STEP1
        LOOSE
STEP9:  JMP GO
        LOOSE
STEP1:  LDA OPC                 ; how long is it? The low half of its code says so
        AND #$0F
        STA ROW
        XOR #$0F
        JZ  STBB
        XOR #$0F                ; back to what it was
        SUB #$0C
        JNC STEP3               ; $xC to $xE: 3 bytes
        LDA ROW
        XOR #$09                ; $x9: 3 if x is odd, and 2 if not
        JZ  STEPX9
        LDA ROW
        AND #$08                ; $x8, $xA, $xB: 1
        JNZ STEPA
        LDA ROW
        XOR #3                  ; $x3: 1. (They call the ROM)
        JZ  STEPA
        JMP STEP2
        LOOSE
STEPX9: LDA OPC
        AND #$10
        JNZ STEP3
STEP2:  PCPLUS 2
        JMP STEPT
        LOOSE
STEPA:  PCPLUS 1
        JMP STEPT
        LOOSE
STEP3:  PCPLUS 3
STEPT:  CALL TRAP
        JMP GO
        LOOSE
STJSR:  PCBYTE 2                ; JSR: into the routine, or behind this if it is one of the monitor's
        AND #$F8
        XOR #$18
        JZ  STEP3
        CALL OPERND
        JMP STEPT
        LOOSE
OPERND: PCBYTE 2                ; TL and TH = the instruction's address
        STA TH
        PCBYTE 1
        STA TL
        RET OPERND
        LOOSE
STRTI:  LDA #2                  ; RTI: past the flags on the stack
        JMP STACK
        LOOSE
STRTS:  LDA #1
STACK:  ADD SP                  ; the address on the stack goes to TL and TH
        STA ROW
        LML ROW,#1
        LDA M+
        STA TL
        INC ROW
        LML ROW,#1
        LDA M+
        STA TH
        LDA OPC
        XOR #$40
        JZ  STEPT
        INC TL                  ; and RTS goes to the one after it
        JNZ STEPT
        INC TH
        JMP STEPT
        LOOSE
STIND:  CALL OPERND             ; JMP (nn)
        JMP STIND1
        LOOSE
STINDX: CALL OPERND             ; JMP (nn,X)
        LDA XX
        ADDS TL
        JNC STIND1
        INC TH
STIND1: LDA TL+
        LMPA
        STA ROW
        LDA TL+
        LMP
        INM
        LDA M+
        STA TH
        LDA ROW
        STA TL
        JMP STJMP1
        LOOSE
STJMP:  CALL OPERND
STJMP1: LDA TH                  ; a jump into the monitor comes back, if it does, to what is on the stack
        AND #$F8
        XOR #$18
        JZ  STRTS
        JMP STEPT
        LOOSE
STBB:   PCPLUS 3                ; BBR and BBS
        PCBYTE 2
        STA ROW
        PCPLUS 3
        JMP STBR1
        LOOSE
STBRA:  PCBYTE 1
        STA ROW
        PCPLUS 2
STBR1:  CALL TRAP               ; not taken
        LDA ROW                 ; taken: the offset is a number from -128 to 127
        JN  STBR2
        ADDS TL
        JNC STEPT
        INC TH
        JMP STEPT
        LOOSE
STBR2:  ADDS TL
        JC  STEPT
        DEC TH
        JMP STEPT

; ---- TRAP: put $E3 at TL and TH, and keep what was there. The second one comes before the first: they go away in that order
        LOOSE
TRAP:   LDA T1L
        STA T2L
        LDA T1H
        STA T2H
        LDA T1B
        STA T2B
        LDA TL
        STA T1L
        LDA TH
        STA T1H
        LDA TL+
        LMPA
        STA T1B
        STC TRAPB,#$E3
        CALL POKE
        INC TRON
        RET TRAP
        LOOSE
UNTRAP: LDA TRON
        JZ  UNTR9
        LDA T1L
        STA TL
        LDA T1H
        STA TH
        LDA T1B
        STA TRAPB
        CALL POKE
        LDA TRON
        XOR #1
        JZ  UNTR8
        LDA T2L
        STA TL
        LDA T2H
        STA TH
        LDA T2B
        STA TRAPB
        CALL POKE
UNTR8:  STC TRON,#0
UNTR9:  RET UNTRAP
; ---- POKE: store TRAPB at TL and TH
        LOOSE
POKE:   STORE TRAPB
        GIVEBACK
        RET POKE

        PLACE $E3               ; the code itself. A program that has it for another reason stops too
        ONLYKIM
        JMP NMI

; ============================================================
;  Starting
; ============================================================
; ---- KIMUP: the start. Has this been a KIM-1 before? Then RS was pressed. If not, there is junk in the cells, and in the vectors
        LOOSE
KIMUP:  IMAGE SDNAME,"KIM1.TXT\0"
        CALL STCARD
        LDA SIG1
        XOR #KIM
        JNZ COLD1
        LDA SIG2
        XOR #KIM^$FF
        JNZ COLD1
        CALL UNTRAP             ; (RS in the middle of a step)
        JMP COLD2
        LOOSE
COLD1:  STC SST,#0
        STC TRON,#0
        LML #$FA,#KIM           ; ST and SST, and BRK, go to the monitor. On a KIM-1 these had to be typed in first
        STI #$00
        STI #$1C
        LML #$FE,#KIM
        STI #$00
        STI #$1C
        LML #$F1,#0             ; and G starts a program with no flag set, so not in decimal mode. On a KIM-1 the book has you type this in too
        STI #0
        JMP COLD2
        LOOSE
COLD2:  STC TTY,#0              ; RS always brings the digits back: a program may have left the terminal a teletype
        STC IX,#AGE             ; no digit is lit
COLD3:  LML IX
        STI #0
        INC IX
        XOR #AGE+16
        JNZ COLD3
        STC CLK,#0
        STC RHI,#$C0            ; no timer is running
        STC TDIV,#0
        STC LASTD,#12,#1        ; (and LIT)
        STC KEYT,#1             ; (not CLK: the panel is to be asked)
        STC VKEY,#$FF
        STC VTIM,#0
        STC PREVK,#$FF
        STC STOPQ,#0
        STC SEEN,#0
        STC DD,#0,#0            ; (and DROW)
        LML #SAD,#KIM           ; the ports are inputs
        STI #0
        STI #0
        LML #SBD,#KIM
        STI #0
        STI #0
        JMP COLD4
; The 6502 code. The RAM below $1400 stays as it was
        LOOSE
COLD4:  IMAGE EXTRA,software/kim1/extra.bin
        IMAGE MONITOR,software/kim1/monitor.bin
        LML #$FA,#$FF           ; what a KIM-1 has at $1FFA, it has at $FFFA too, and every 8K
        STI #$1C
        STI #$1C
        STI #$22
        STI #$1C
        STI #$1F
        STI #$1C
        STC PCL,#<RST
        STC PCH,#>RST
        CALL SHOWSS
        JMP READY
