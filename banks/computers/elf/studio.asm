; ============================================================
;  The Studio II, RCA's game machine of 1977: an 1802 with the picture chip, two pads of ten keys and a beeper. elf.asm takes this file in.
;
;  The picture, the time and the beeper are in picture.asm and face.asm. Here is how a game starts, and the pads. What RCA's own ROM did for a game is done
;  by a little 1802 code of our own: software/console.a18.
; ============================================================

; ---- A game: entry PICKN of the list in DIF. It is a .ST2 file: 256 bytes of header, and then pages of 256. Byte 4 of the header says how many pages
;      there are, with itself, and from byte 64 on it says where each of them goes. The file is loaded behind the machine's memory, to $2000, and then
;      its pages are put in their places
STUDIO: STC OWN,#0              ; (the ELF's memory is gone)
STUD1:  STC FACE,#0             ; (the list wants hex keys, from the panel too)
        STC RUNS,#0
        STC PEX,#'S',#'T'
        STC PEX+2,#'2'
        CALL PICK
        JZ  MENU                ; (Esc)
        LDA #0                  ; the machine's memory is $0000 to $0FFF, and there is a 0 wherever nothing else is
        STA PAGE1
STUD2:  LDA PAGE1
        CALL ZERO
        INC PAGE1
        XOR #$10
        JNZ STUD2
        STC DPL,#0,#>FILE
        CALL READF
        STC PAGE1,#64           ; (the place in the header)
        STC PAGE2,#>FILE+256
STUD3:  LML #4,#>FILE
        LDA M+
        ADD #63
        XOR PAGE1
        JZ  STUD4
        LML PAGE1,#>FILE
        LDA M+
        CALL COPY
        INC PAGE1
        INC PAGE2
        JMP STUD3
        LOOSE
STUD4:  STC TL,#0               ; page 0 is full of any old bytes first: one game takes its chances from there. Each is five times the one before, and $35:
STUD5:  LDA TH                  ;   so all 256 come, each once
        ADD A
        ADD A
        ADD TH
        ADD #$35
        STA TH
        LML TL
        LMH #0
        STA M+
        INC TL
        JNZ STUD5
        IMAGE $0000,software/console.low
        IMAGE $0210,software/console.dig
; ---- From the start: the key G comes here too
AGAIN:  STC FACE,#1             ; now the panel's keys are the pads
        CALL QUIET
        LDA #$FF
        CALL WIPE
        CALL STUDSC
        LDA #$08                ; (its two pages of memory)
        CALL ZERO
        LDA #$09
        CALL ZERO
        CALL MAPNO              ; and everything else is ROM,
        LML #8,#MAP
        STI #8
        STI #9
        LDA #$68
        CALL MODE               ; the 1802 has 0 in all of its registers
        STC DD,#0
        STC DF,#0
        STC CNT,#R0L
AGAIN1: LML CNT,#$FE
        STI #0
        INC CNT
        XOR #R0L+32
        JNZ AGAIN1
        STC R1L,#$04,#$00       ; the interrupt is at $0004,
        STC R2L,#$CC,#$08       ;   the stack begins below the three bytes that count,
        STC PP,#R3L,#R3H
        STC XP,#R2L,#R2H
        LML #0,#4               ;   and the game where the first two bytes of its page 4 say: high half first
        LDA M+
        STA R3H
        LML #1,#4
        LDA M+
        STA R3L
        STC IE,#1
        STC VIDEO,#1
        STC LATCH,#0
        STC RUNS,#1
        STC T,#0
        CALL LOOKS
        JMP GO
; ---- Page PAGE2 goes to page A
        LOOSE
COPY:   STA TH
        STC TL,#0
COPY1:  LDA PAGE2
        LML TL
        LMH A
        LDA M+
        STA CH
        LDA TH
        LML TL,#SCR             ; (as STORE in 1802.asm)
        STA M+
        LDA CH
        LML TL,#SCR
        LMH M+
        STA M+
        INC TL
        JNZ COPY1
        RET COPY

; ---- The screen
        LOOSE
STUDSC: CALL EDGES
        SAY "^1;2HSTUDIO II   \0"
        STC CNT,#NAME           ; (its name, without .ST2)
STUDS1: LML CNT,#MISC
        LDA M+
        JZ  STUDS2
        XOR #'.'
        JZ  STUDS2
        XOR #'.'
        CALL OUTC
        INC CNT
        JMP STUDS1
STUDS2: SAY "}^3;68HLeft pad^5;69H1 2 3^6;69H4 5 6^7;69H7 8 9^8;71H0\0"
        SAY "^11;68HRight pad^13;69HQ W E^14;69HA S D^15;69HZ X C^16;71HV\0"
        SAY "^19;2HAlone: the arrows are 2, 4, 6 and 8, and the space bar is 0, on both pads.\0"
        SAY "^21;2H{  G  } again  {  L  } games  {  M  } menu   { Tab } dots\0"
        RET STUDSC

; ---- A key. Each pad has one key down at a time, as far as the terminal is concerned: for 1/7 second, and a key that repeats goes on
        LOOSE
STUKEY: LDA CMD
        SUB #'0'
        JC  STUK1
        SUB #10
        JNC STUK1
        ADD #10
        CALL LEFT
        JMP FRAME2
STUK1:  LDA CMD
        XOR #' '
        JZ  BOTH
        XOR #' '^$81
        JZ  UP
        XOR #$81^$82
        JZ  DOWN
        XOR #$82^$83
        JZ  RIGHTA
        XOR #$83^$84
        JZ  LEFTA
        XOR #$84^'G'
        JZ  AGAIN
        XOR #'G'^'L'
        JZ  STUD1
        XOR #'L'^'M'
        JZ  MENU
        XOR #'M'^9
        JZ  TAB
        STC CNT,#RKEYS          ; the right pad: where is the letter in that row of ten?
STUK2:  LML CNT,#MISC
        LDA M+
        XOR CMD
        JZ  STUK3
        INC CNT
        XOR #RKEYS+10
        JNZ STUK2
        JMP FRAME2
        LOOSE
STUK3:  LDA CNT
        SUB #RKEYS
        CALL RIGHT
        JMP FRAME2
        LOOSE
UP:     LDA #2
        JMP BOTH
DOWN:   LDA #8
        JMP BOTH
LEFTA:  LDA #4
        JMP BOTH
RIGHTA: LDA #6
BOTH:   STA CNT                 ; (A is 0 for the space bar)
        CALL LEFT
        LDA CNT
        CALL RIGHT
        JMP FRAME2
; ---- Key A of the left pad goes down, and the one before it up. For each number, 0 to 9, MISC has a byte that says who holds that key down: bit 2 the terminal on
;      the left pad and bit 3 on the right, and bits 0 and 1 the panel. So shifting the panel's by two and OR says what the flags want to know
        LOOSE
LEFT:   STA TL
        LML LEFTK,#MISC
        LDA #$FF-4
        AND M+
        LML LEFTK,#MISC
        STA M+
        LDA TL
        STA LEFTK
        LML LEFTK,#MISC
        LDA #4
        OR M+
        LML LEFTK,#MISC
        STA M+
        STC HOLDL,#HELD
        RET LEFT
        LOOSE
RIGHT:  STA TL
        LML RIGHTK,#MISC
        LDA #$FF-8
        AND M+
        LML RIGHTK,#MISC
        STA M+
        LDA TL
        STA RIGHTK
        LML RIGHTK,#MISC
        LDA #8
        OR M+
        LML RIGHTK,#MISC
        STA M+
        STC HOLDR,#HELD
        RET RIGHT
; ---- PANELK in face.asm comes here with each of the panel's keys that went down or came up: PNOW says which, and PKEY is its place in the row. More than
;      one can do so in the same frame, and be down at the same time. 0 to 9 are the left pad. For the right one the keys around E are 2, 4, 6 and 8, as an arrow's, E is 5, S is 0, and N, - and 9's neighbour B are 1, 3 and 9.
;      $90 and up is one of the left pad's, and $A0 and up of the right's. The others are letters, as if they were typed
        LOOSE
PANELS: LML #0,#LINE
        STI #$90
        STI #$91
        STI #$92
        STI #$93
        STI #$94
        STI #$95
        STI #$96
        STI #$97
        STI #$98
        STI #$99
        STI #$A8                ; A
        STI #$A9                ; B
        STI #'M'                ; C
        STI #$A4                ; D
        STI #$A5                ; E
        STI #$A6                ; F
        STI #$A1                ; N
        STI #$A2                ; V
        STI #$A7                ; +
        STI #'G'                ; G
        STI #'L'                ; P
        STI #$A0                ; S
        STI #$A0                ; R
        STI #$A3                ; -
        LDA PKEY
        SUB #WASK
        LML A
        LMH #LINE
        LDA M+
        STA TH
        SUB #$90
        JC  PADK3               ; (a letter)
        AND #$0F
        STA TL                  ; the number on the pad,
        LDA TH
        AND #$20
        JZ  PADK1
        LDA #1
PADK1:  ADD #1
        STA TH                  ;   and the bit of its byte in MISC: 1 is the left pad, 2 the right
        LDA PNOW
        JZ  PADK2
        LDA TH
        LML TL,#MISC
        OR  M+
        LML TL,#MISC
        STA M+
        RET PANELC
        LOOSE
PADK2:  LDA TH
        XOR #$FF
        LML TL,#MISC
        AND M+
        LML TL,#MISC
        STA M+
        RET PANELC
        LOOSE
PADK3:  LDA PNOW
        JZ  PADK4
        LDA TH
        STA CMD
PADK4:  RET PANELC
; ---- OUT 2 says which key the game asks about, and then EF3 is low if it is down on the left pad, and EF4 on the right
        LOOSE
PADS:   LDA LATCH
        AND #$0F
        STA TL
        LML TL,#MISC
        LDA M+
        STA TL
        ADD A
        ADD A
        OR  TL
        AND #12
        STA TL
        LDA EFS
        AND #3
        OR  TL
        STA EFS
        RET PADS
