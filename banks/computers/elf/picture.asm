; ============================================================
;  The picture chip, the CDP1861, and the time. The ELF and the Studio II have them, and Elf/OS has not. elf.asm takes this file in.
;
;  WHAT THE CHIP DID. It had no memory. 60 times a second it asked the 1802 for an interrupt, and 29 machine cycles later it began to take the picture:
;  128 lines, and for each line 8 bytes by DMA, from where R0 pointed. R0 moved on by itself. Between two lines were 6 cycles, just enough for 3
;  instructions, and with those the program put R0 back, so that a line was shown four times and a dot was about as high as wide. So the picture is
;  what the program does in that time, and not a place in memory. Here it is the same.
;
;  A FRAME IS 3,668 MACHINE CYCLES. T counts them: see $68 in 1802.asm. It is set to 256 less the cycles until the next thing that is due, and when it
;  runs over, the 1802 stops between two instructions and EVENT does that thing. PHASE says which:
;       3   cycle 0         the frame begins. FRAME looks at the keys, sends to the screen what has changed, and rests until 1/60 second is over.
;                           Then the interrupt, if the picture is on
;       0   cycle 29        a line of the picture, 128 times, 14 cycles apart
;       1   cycle 1,821     after the picture, every 256 cycles: the UART gets its next 16 characters
;       2   cycle 3,640     EF1 goes low: "the picture is about to begin"
;       4                   one instruction by itself is over (the key R)
;  If the picture is off it is 3, 1 and 2.
;
;  TWO PAGES HOLD THE PICTURE, 32 rows of 8 bytes each. OLD is what the terminal shows, and DIF is where the new picture is different: a 1 for each
;  dot that has to change. So a line goes into DIF as byte XOR OLD, and a row with nothing but zeros in DIF has nothing to send.
;  Four lines are one row of dots. A program that shows other bytes in the second, third or fourth has more than 32 rows: then a dot is lit if it was lit
;  in any of them, for a terminal has no smaller dots.
; ============================================================
EVENT:  LDA PHASE
        JNZ EVENT1
; ---- PHASE 0: a line. LN counts from $80 up
        LDA LN
        AND #3
        JNZ LINE2
        STC INTW,#0             ; the first of four. (And it is too late for the interrupt)
        LDA #$FE                ; (EF1 was low before the picture, and is high now)
        AND EFS
        STA EFS
        LDA R0L
        STA LASTL
        LDA R0H
        STA LASTH
        STC TL,#8
LINE1:  LDM R0L                 ; A = the byte at R0
        LDA M+
        LMPA
        LML DP,#OLD
        XOR M+
        LML DP,#DIF
        STA M+
        INC DP
        INC R0L
        JNZ LINE1A
        INC R0H
LINE1A: DEC TL
        JNZ LINE1
        LDA LN
        AND #15
        JNZ LINE8
        CALL FEED
        JMP LINE8
        LOOSE
LINE2:  LDA R0L                 ; the second, third and fourth. From the same place as the one before, as nearly always? Then only R0 has to move
        XOR LASTL
        JNZ LINE3
        LDA R0H
        XOR LASTH
        JNZ LINE3
        LDA #8
        ADDS R0L
        JNC LINE8
        INC R0H
        JMP LINE8
        LOOSE
LINE3:  LDA R0L                 ; no: other bytes. They are laid over those in this row
        STA LASTL
        LDA R0H
        STA LASTH
        LDA DP
        SUB #8
        STA DP
        STC TL,#8
LINE4:  LDM R0L
        LDA M+
        LMPA
        STA TH
        LML DP,#DIF             ; what the row has now is DIF XOR OLD
        LDA M+
        LML DP,#OLD
        XOR M+
        OR  TH
        LML DP,#OLD
        XOR M+
        LML DP,#DIF
        STA M+
        INC DP
        INC R0L
        JNZ LINE4A
        INC R0H
LINE4A: DEC TL
        JNZ LINE4
LINE8:  STC IDLE,#0             ; (the DMA wakes an 1802 that sleeps)
        LDA #256-6              ; the 8 cycles of the DMA are over, and the next line is due in 6
        ADDS T
        LDA LN
        XOR #$80+124
        JNZ LINE9
        LDA #1                  ; EF1 is low for the last four lines
        ORS EFS
LINE9:  INC LN
        JNZ RESUME
        STC PHASE,#1            ; that was the last one
        STC CHUNKS,#8
; ---- Back to the 1802
RESUME: LDA IDLE
        JNZ IDLW
        LDA EXACT
        JNZ NEXTX
        JMP NEXT
        LOOSE
EVENT1: SUB #2
        JC  CHUNK
        JZ  BEFORE
        SUB #1
        JNZ STEPPED
        JMP BEGIN
; ---- PHASE 1: another 256 cycles are over
        LOOSE
CHUNK:  LDA #$FE                ; (EF1 is high again after the picture)
        AND EFS
        STA EFS
        LDA #0
        CALL SETX
        CALL FEED
        DEC CHUNKS
        JNZ RESUME
        STC PHASE,#2
        LDA #256-27
        ADDS T
        JMP RESUME
; ---- PHASE 2: 28 cycles before the frame
        LOOSE
BEFORE: STC PHASE,#3
        LDA #256-28
        ADDS T
        LDA VIDEO
        JZ  RESUME
        LDA #1
        ORS EFS
        JMP RESUME
; ---- PHASE 3: a frame begins
        LOOSE
BEGIN:  CALL FRAME
        LDA RUNS
        JZ  UI                  ; (S was typed)
GO:     LDA VIDEO               ; (here a program starts, too)
        JZ  GO1
        STC WORKOF,#WORKS
        LDA FACE                ; while an ELF's picture is sent, every cycle is counted: some programs fill up those 6 with a NOP of 3 cycles.
        XOR #1                  ;   The Studio II's interrupt is ours, and has none. So it does without, and saves the time
        CALL SETX
        JZ  GO0
        STC WORKOF,#WORKE
GO0:    STC PHASE,#0
        STC LN,#$80
        STC DP,#0
        LDA #256-29
        ADDS T
        STC INTW,#1
        LDA IE
        JZ  RESUME
; ---- The interrupt: X and P go to T, then P is 1 and X is 2. It takes a cycle
INTER:  CALL XANDP
        STA TT
        STC PP,#R1L,#R1H
        STC XP,#R2L,#R2H
        STC IE,#0
        STC IDLE,#0
        STC INTW,#0
        INC T
        JNZ RESUME
        JMP EVENT               ; (that was the cycle when something is due)
        LOOSE
GO1:    STC WORKOF,#WORK
        LDA #0
        CALL SETX
        STC PHASE,#1
        STC CHUNKS,#15
        LDA #256-29             ; (so that these end at the same cycle as those behind a picture do)
        ADDS T
        JMP RESUME
; ---- RET has just let interrupts in. Is one waiting?
        LOOSE
IEON:   LDA INTW
        JNZ IEON1
        NXT
        LOOSE
IEON1:  LDA #2                  ; (RET's own two cycles)
        ADDS T
        JC  EVENT
        JMP INTER
; ---- IDL: nothing happens until the next DMA or interrupt. So go to the next thing that is due at once. In Elf/OS nothing is ever due
        LOOSE
IDLW:   LDA VEC
        XOR #$C4
        JZ  IDLW
        LDA T                   ; (REST wants to know how many cycles were slept through)
        XOR #$FF
        ADDS SLEPT
        LDA SLEPT+1
        ADC #0
        STA SLEPT+1
        STC T,#0
        JMP EVENT
; ---- A = 1: count NOP's cycles too. 0: don't
        LOOSE
SETX:   STA EXACT
        STA VEC+1
        STA VEC+4
        STA VEC+10
        RET SETX

; ============================================================
;  What goes to the terminal waits in a ring of 256 bytes, and FEED gives the UART 16 of them whenever it has run out. So nothing has to wait for the line
; ============================================================
OUTC:   STA CH
OUTC1:  LDA HEAD                ; (if the ring is full it does wait)
        ADD #1
        XOR TAIL
        JNZ OUTC2
        CALL FEED
        JMP OUTC1
OUTC2:  LDA CH
        LML HEAD,#RING
        STA M+
        INC HEAD
        RET OUTC
        LOOSE
FEED:   LDA LSR
        AND #$20
        JZ  FEED9
        LDA HEAD
        SUB TAIL
        JZ  FEED9
        STA FEEDN
        SUB #17
        JC  FEED1
        STC FEEDN,#16
FEED1:  LML TAIL,#RING
        LDA M+
        STA RBR
        INC TAIL
        DEC FEEDN
        JNZ FEED1
        STC TXN,#0              ; (for PUTC in bios.asm: there is no room now)
FEED9:  RET FEED
; ---- Wait until everything has gone
        LOOSE
FLUSH:  CALL FEED
        LDA HEAD
        XOR TAIL
        JNZ FLUSH
        RET FLUSH

; ============================================================
;  SHOW: DIF goes to the terminal. Once a frame
; ============================================================
; SROW is the row of characters, 16 times its number: the upper row of dots is the 8 bytes from there on, and the lower one the next 8. It begins where it
; stopped the last time. So if there is more than the line can take in 1/60 second, everything still gets its turn
SHOW:   STC SHOWN,#16
SHOW1:  LML SROW,#DIF
        LDA M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        OR  M+
        JZ  SHOW8
        INC BUSY                ; (what this takes: see REST)
SHOW2:  LDA HEAD                ; how much waits? With more than a frame's share there is no hurry
        SUB TAIL
        SUB #FULL
        JNC SHOW9
        LDA SCOL                ; one byte of the upper row, and the one below it
        ADD SROW
        STA SAT
        LML SAT,#DIF            ; (nothing will be different there any more)
        LDA M+
        STA DUP
        LML SAT,#DIF
        STI #0
        LDA SAT
        ADD #8
        STA SAT
        LML SAT,#DIF
        LDA M+
        STA DLOW
        LML SAT,#DIF
        STI #0
        OR  DUP
        JZ  SHOW7
        STA DMASK
        LDA DLOW                ; the new dots, and that is what the terminal shows from now on
        LML SAT,#OLD
        XOR M+
        LML SAT,#OLD
        STA M+
        STA DLOW
        LDA SAT
        SUB #8
        STA SAT
        LDA DUP
        LML SAT,#OLD
        XOR M+
        LML SAT,#OLD
        STA M+
        STA DUP
        LDA SCOL                ; the column of its first dot, from 1
        ADD A
        ADD A
        ADD A
        ADD #1
        STA SX
SHOW3:  LDA DMASK               ; eight dots, and one above and one below is a character. Has this one changed?
        ADD A
        STA DMASK
        JC  SHOW4
        JZ  SHOW7               ;   no, and nor has any behind it
        LDA CURC                ;   no, but another one behind it has. If the cursor is here, sending this again is shorter than
        XOR SX                  ;     telling the cursor where to go
        JNZ SHOW6
        LDA CURR
        XOR SROW
        JNZ SHOW6
SHOW4:  LDA CURC
        XOR SX
        JNZ SHOW4A
        LDA CURR
        XOR SROW
        JZ  SHOW5
SHOW4A: LDA SROW                ; the cursor is somewhere else
        STA CURR
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F                ; (SHR takes the carry in at the top)
        ADD #TOP
        STA GR
        LDA SX
        STA CURC
        STA GC
        CALL GOTO
SHOW5:  LDA DUP                 ; which of four characters: the upper dot is 1, and the lower 2
        ADD A
        LDA #0
        ADC #0
        STA GR
        LDA DLOW
        ADD A
        LDA #0
        ADC #0
        ADD A
        ADD GR
        ADD #LOOK
        LML A
        LMH #$FE
        LDA M+
        CALL OUTC
        INC CURC
SHOW6:  LDA DUP
        ADDS DUP
        LDA DLOW
        ADDS DLOW
        INC SX
        JMP SHOW3
SHOW7:  INC SCOL
        XOR #8
        JNZ SHOW2
        STC SCOL,#0
SHOW8:  LDA #16
        ADDS SROW
        DEC SHOWN
        JNZ SHOW1
SHOW9:  RET SHOW
FULL    = 176                   ; (the line can carry 192 characters in 1/60 second)
TOP     = 2                     ; the picture's first row on the screen
; ---- The picture is off: so all that is on the screen has to go
        LOOSE
DARK:   STC SAT,#0
DARK1:  LML SAT,#OLD
        LDA M+
        LML SAT,#DIF
        STA M+
        INC SAT
        JNZ DARK1
        RET DARK
