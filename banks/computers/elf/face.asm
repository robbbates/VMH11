; ============================================================
;  The ELF's front, and the Studio II's: the screen, the keys and the panel, 60 times a second. elf.asm takes this file in.
;
;  FRAME does one sixtieth of a second's work. While a 1802 program runs, EVENT calls it at the start of each frame (picture.asm). When none runs, UI
;  calls it, over and over. RUNS says which of the two it is, and FACE who looks out: 0 is the ELF, and 1 the Studio II.
;
;  KEYS come from the terminal and from the panel, and both are made into the same letters: so there is one piece of code for each thing that a key does.
;  A terminal says that a key was pressed, and never that it was let go. So a key that matters while it is down (IN, and all of the Studio II's) counts as
;  down for HELD frames, and a key that repeats goes on. The panel says what is down, and then it is down just as long as you hold it.
; ============================================================
HELD    = 9

; ---- Nothing runs
        LOOSE
UI:     CALL FRAME
        LDA RUNS
        JZ  UI
        XOR #2
        JZ  STEP
        STC T,#0                ; G: a program starts, at the start of a frame
        JMP GO
        LOOSE
STEP:   STC RUNS,#0             ; R: one instruction. It adds 2 to T, and then something is due: STEPPED
        STC PHASE,#4
        STC T,#$FE
        JMP NEXT
        LOOSE
STEPPED: CALL ATPC
        JMP UI
; ---- The address on show is the 1802's next instruction
        LOOSE
ATPC:   STC LINED,#1
        LML PP
        LDA M+
        STA ADL
        LML PPH
        LDA M+
        STA ADH
        RET ATPC

; ============================================================
;  FRAME
; ============================================================
        LOOSE
FRAME:  STC BUSY,#0
        LDA HEAD
        STA HEADS
        STC CMD,#0
        CALL KEYIN
        LDA PNON
        JZ  FRAME1
        CALL PANELK
FRAME1: LDA CMD
        JZ  FRAME2
        LDA FACE
        JZ  ELFKEY
        JMP STUKEY
FRAME2: LDA HOLDL               ; (each key's work ends here.) How long are the keys still down that were typed?
        JZ  FRAME3
        DEC HOLDL
        JNZ FRAME3
        LML LEFTK,#MISC         ; the left pad's is let go
        LDA #$FF-4
        AND M+
        LML LEFTK,#MISC
        STA M+
        LDA #$FF-8              ;   and IN
        AND EFS
        STA EFS
FRAME3: LDA HOLDR
        JZ  FRAME4
        DEC HOLDR
        JNZ FRAME4
        LML RIGHTK,#MISC        ; and the right pad's
        LDA #$FF-8
        AND M+
        LML RIGHTK,#MISC
        STA M+
FRAME4: LDA FACE
        JZ  FRAME5
        CALL PADS               ; ---- the Studio II: what the flags say about the pads,
        LDA QQ                  ;   and Q is its beeper: the terminal's bell, and again every 6 frames while it lasts
        JZ  FRAME6
        LDA BEEP
        JNZ FRAME7
        LDA #7
        CALL OUTC
        LDA #6
FRAME6: STA BEEP                ; (A is 0 if it is silent)
FRAME7: LDA BEEP
        JZ  FRAME8
        DEC BEEP
        JMP FRAME8
FRAME5: CALL FRONT              ; ---- the ELF: its lamp, its digits and the rest
FRAME8: LDA RUNS
        JZ  FRAME9
        LDA VIDEO
        JNZ FRAME9
        CALL DARK
FRAME9: CALL SHOW
        CALL REST
        RET FRAME

; ---- The rest of the frame. There is no clock. But each step takes 135.6 ns, so whoever knows his own steps knows the time. A frame is 122,880 steps,
;      or 240 times 512, and so 512 steps are what is counted here:
;       what the 1802 and the lines of the picture take. That was measured, and is nearly the same in every frame: WORKOF. But what the 1802 has slept through
;           took no time. A cycle is some 22 steps, so 256 of them are 11 of ours
;       what was sent: some 80 steps for a character, and some 700 for a row with something new in it
;      What is left of the 240 is spent here
        LOOSE
REST:   LDA HEAD
        SUB HEADS               ; (how many characters)
        SHR A
        SHR A
        SHR A
        AND #$1F
        ADD BUSY
        ADD BUSY
        ADD #KEYW
        STA REST1N
        LDA RUNS
        JZ  REST1
        LDA SLEPT
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        STA TL
        LDA SLEPT+1
        ADD A
        ADD SLEPT+1
        STA TH                  ; (3 times, and 8 times more)
        LDA SLEPT+1
        ADD A
        ADD A
        ADD A
        ADD TH
        ADD TL
        STA TL
        STC SLEPT,#0,#0
        LDA WORKOF
        SUB TL
        JNC REST1
        LDA #0
REST1:  ADD REST1N
        SUB #240
        JNC REST3
REST2:  STA REST1N              ; (it counts up to 256)
        CALL FEED
        LDM CNT
        STI #256-29
REST2A: INC CNT                 ; 29 times 14, and some 106 around it
        LML #0
        LML #0
        LML #0
        LML #0
        JNZ REST2A=
        INC REST1N
        JNZ REST2
REST3:  RET REST

; ============================================================
;  The keys
; ============================================================
; ---- From the terminal: CMD is the key, as a capital letter, or 0. An arrow is three characters, ESC [ A. It becomes $81 to $84: up, down, right, left
        LOOSE
KEYIN:  CALL NEXTK
        JZ  KEYIN9
        XOR #27
        JNZ KEYIN3
        CALL NEXTK              ; was that the key Esc, or does more come?
        JZ  KEYIN2
        CALL NEXTK
        ADD #64
        JMP KEYIN8
KEYIN2: LDA #27
        JMP KEYIN8
KEYIN3: LDA CH
        SUB #'a'
        JC  KEYIN4
        SUB #26
        JNC KEYIN4
        LDA CH
        SUB #32
        JMP KEYIN8
KEYIN4: LDA CH
KEYIN8: STA CMD
KEYIN9: RET KEYIN
; ---- A and CH = what has come, or 0. After an Esc the next one is on its way already, if there is one: so wait a little, 1 ms
NEXTK:  STC CNT,#0
NEXTK1: LDA LSR
        AND #1
        JNZ NEXTK2
        LDA CH                  ; (only after Esc)
        XOR #27
        JZ  NEXTK3
        XOR #27^'['
        JZ  NEXTK3
        LDA #0
        JMP NEXTK4
NEXTK3: DEC CNT
        JNZ NEXTK1
        LDA #0
        JMP NEXTK4
NEXTK2: LDA RBR
NEXTK4: STA CH
        RET NEXTK
; ---- From the panel: 24 keys. The chip sends four bytes, with six keys in each, in bits 0 to 2 and 4 to 6. WASK is a row of 24 bytes, one for each
;      key: 1 if it was down in the last frame. A key that has come down gives its letter to CMD
        LOOSE
PANELK: LDA #3
        STA PANEL
        LDA #$42                ; "send me the keys"
        CALL PNX
        STC PKEY,#WASK
PANEL1: LDA #$FF
        CALL PNX
        LDA PNB                 ; (bit 3 and bit 7 are nothing: the six close up)
        AND #$70
        SHR A
        STA PBITS
        LDA PNB
        AND #7
        ORS PBITS
        STC PNC,#6
PANEL2: LDA PBITS
        ADD #0                  ; (the carry off)
        SHR A
        STA PBITS
        LDA #0
        ADC #0
        STA PNOW                ; 1: it is down
        LML PKEY,#MISC
        XOR M+
        JZ  PANEL3
        LDA PNOW
        LML PKEY,#MISC
        STA M+
        LDA FACE
        XOR #1
        JZ  PANEL2A
        LDA PNOW
        JZ  PANEL3
PANEL2A: CALL PANELC
PANEL3: INC PKEY
        DEC PNC
        JNZ PANEL2
        LDA PKEY
        XOR #WASK+24
        JNZ PANEL1
        LDA #7
        STA PANEL
        LDA #$40                ; back to "what comes is to be lit", for PNPUT
        CALL PNCMD
        RET PANELK
; ---- Key PKEY has come down: its letter goes to CMD. For the Studio II it may have been let go, too: see PANELS
        LOOSE
PANELC: LDA FACE
        XOR #1
        JZ  PANELS
        LML #0,#LINE
        TEXT "0123456789ABCDEF\rL+GP"
        STI #'S'
        STI #'R'
        STI #'-'
PANELD: LDA PKEY
        SUB #WASK
        LML A
        LMH #LINE
        LDA M+
        STA CMD
        RET PANELC
; ============================================================
;  The ELF
; ============================================================
        LOOSE
ELFKEY: LDA CMD
        SUB #'0'
        JC  ELFK2
        SUB #10
        JC  ELFK1               ; 0 to 9
        SUB #7
        JC  ELFK2
        SUB #6
        JNC ELFK2
        ADD #6                  ; A to F
ELFK1:  ADD #10
        STA CH
        LDA KEYS                ; the last two count
        ADD A
        ADD A
        ADD A
        ADD A
        OR  CH
        STA KEYS
        STC BARD,#1
        LDA RUNS
        JNZ FRAME2
        LDA KEYS
        STA DIGS
        JMP FRAME2
ELFK2:  LDA CMD
        XOR #13
        JZ  INKEY
        XOR #13^'G'
        JZ  GKEY
        XOR #'G'^'S'
        JZ  SKEY
        XOR #'S'^'L'
        JZ  LKEY
        XOR #'L'^'+'
        JZ  PLUS
        XOR #'+'^'-'
        JZ  MINUS
        XOR #'-'^'R'
        JZ  RKEY
        XOR #'R'^'P'
        JZ  PKEYS
        XOR #'P'^'W'
        JZ  WKEY
        XOR #'W'^'T'
        JZ  TKEY
        XOR #'T'^'M'
        JZ  MENU
        XOR #'M'^9
        JZ  TAB
        JMP FRAME2
; ---- IN. While a program runs it pulls EF4. Else the byte goes into memory, and the address moves on. If the memory is locked, the byte that is there
;      comes on the digits
        LOOSE
INKEY:  LDA RUNS
        JZ  INKEY1
        LDA #8
        ORS EFS
        STC HOLDL,#HELD
        JMP FRAME2
INKEY1: LDA LOCK
        JNZ INKEY2
        LDA ADH                 ; (as STORE in 1802.asm)
        LML ADL,#SCR
        STA M+
        LDA KEYS
        LML ADL,#SCR
        LMH M+
        STA M+
INKEY2: CALL PEEK
PLUS:   LDA RUNS
        JNZ FRAME2
        INC ADL
        JNZ MOVED
        INC ADH
        JMP MOVED
        LOOSE
MINUS:  LDA RUNS
        JNZ FRAME2
        DEC ADL
        XOR #$FF
        JNZ MOVED
        DEC ADH
MOVED:  STC LINED,#1
        LDA CMD                 ; (after IN the digits keep the byte that went in)
        XOR #13
        JZ  FRAME2
        CALL PEEK
        JMP FRAME2
        LOOSE
PEEK:   LDM ADL
        LDA M+
        LMPA
        STA DIGS
        RET PEEK
; ---- G: as the switch RUN of the old one: the 1802 starts at 0, with P and X 0
        LOOSE
GKEY:   CALL RESET
        STC RUNS,#1
        JMP FRAME2
SKEY:   LDA RUNS
        JZ  FRAME2
        STC RUNS,#0
        CALL ATPC
        STC STATE,#STOP
        STC BARD,#1
        JMP FRAME2
LKEY:   CALL RESET
        STC RUNS,#0
        CALL ATPC
        STC STATE,#LOAD
        JMP FRAME2
RKEY:   LDA RUNS
        JNZ FRAME2
        STC RUNS,#2
        STC STATE,#STOP
        STC BARD,#1
        JMP FRAME2
PKEYS:  LDA #1
        XORS LOCK
        CALL MAPELF
        STC BARD,#1
        JMP FRAME2
TAB:    INC CSET                ; other characters for the dots
        CALL LOOKS
        JMP FRAME2
        LOOSE
RESET:  STC PP,#R0L,#R0H
        STC XP,#R0L,#R0H
        STC R0L,#0,#0
        STC DD,#0
        STC DF,#0
        STC IE,#1
        STC QQ,#0
        STC VIDEO,#0
        STC IDLE,#0
        STC INTW,#0
        STC STATE,#RUN
        STC BARD,#1
        RET RESET
; ---- The three sets of characters for the dots: none, the upper one, the lower one, both. CHIP-8 has the same: docs/chip8.md
        LOOSE
LOOKS:  LDA CSET
        JZ  LOOKS1
        XOR #1
        JZ  LOOKS2
        STC CSET,#$FF           ; (and INC makes it 0)
        STC LOOK,#' ',#39
        STC LOOK+2,#'.',#':'
        LDA #'G'                ; (ESC G: letters only)
        JMP LOOKS4
LOOKS1: STC LOOK,#' ',#$DF      ; the IBM PC's
        STC LOOK+2,#$DC,#$DB
        JMP LOOKS3
LOOKS2: STC LOOK,#' ',#$95      ; a Picoterm's as it comes
        STC LOOK+2,#$A2,#$A0
LOOKS3: LDA #'F'                ; ESC F: a Picoterm shows all 256 characters from now on. Other terminals know no ESC F
LOOKS4: STA TL
        LDA #27
        CALL OUTC
        LDA TL
        CALL OUTC
        LDA #0                  ; the whole picture once more: as if nothing were on the screen. All that is lit is "different" then
        CALL WIPE
        RET LOOKS

; ---- The right side of the ELF's screen, and its top and bottom lines: whatever has changed since the last frame is drawn again
        LOOSE
FRONT:  LDA PNON
        JZ  FRONT0
        CALL LIGHTS
FRONT0: LDA HEAD                ; (not now, if a lot is waiting for the line already)
        SUB TAIL
        ADD #$80
        JC  FRONT9
        LDA DIGS
        XOR SDIGS
        JZ  FRONT1
        LDA DIGS
        STA SDIGS
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F                ; (SHR takes the carry in at the top)
        CALL SEGS
        STC GC,#69
        CALL DIGIT
        LDA DIGS
        AND #$0F
        CALL SEGS
        STC GC,#74
        CALL DIGIT
FRONT1: LDA QQ
        XOR SQ
        JZ  FRONT3
        LDA QQ
        STA SQ
        SAY "^7;71H\0"
        LDA QQ
        JZ  FRONT2
        SAY "{ ON }\0"
        JMP FRONT3
        LOOSE
FRONT2: SAY " off\0"
FRONT3: LDA BARD
        JZ  FRONT4
        STC BARD,#0
        CALL BAR
FRONT4: LDA LINED
        JZ  FRONT9
        LDA RUNS                ; (while it runs the line stays as it was: it would change all the time)
        JNZ FRONT9
        STC LINED,#0
        CALL BYTES
FRONT9: RET FRONT
; ---- A = 0 to 15, and A = the segments that show it. The table is in MISC: see TABLES
        LOOSE
SEGS:   ADD #SEGT
        STA SEG
        LML SEG,#MISC
        LDA M+
        STA SEG
        RET SEGS
; ---- One digit at column GC, with the segments SEG. It is three rows of three characters, and for each of the nine SEGM says which segment
;      it stands for. Those that lie are drawn with _, and the others with |
        LOOSE
DIGIT:  STC GR,#3
        STC SEGN,#SEGM
DIGIT1: CALL GOTO
DIGIT2: LML SEGN,#MISC
        LDA M+
        STA TL
        AND SEG
        JZ  DIGIT3
        LDA TL                  ; (bit 7: it lies)
        ADD A
        LDA #'|'
        JNC DIGIT4
        LDA #'_'
        JMP DIGIT4
        LOOSE
DIGIT3: LDA #' '
DIGIT4: CALL OUTC
        INC SEGN
        XOR #SEGM+3
        JZ  DIGIT5
        LDA SEGN
        XOR #SEGM+6
        JZ  DIGIT5
        LDA SEGN
        XOR #SEGM+9
        JNZ DIGIT2
        RET DIGIT
        LOOSE
DIGIT5: INC GR
        JMP DIGIT1
; ---- What the top line says
        LOOSE
BAR:    LDA STATE
        JZ  BAR1
        XOR #STOP
        JZ  BAR2
        SAY "^1;15H{LOAD\0"
        JMP BAR3
BAR1:   SAY "^1;15H{RUN \0"
        JMP BAR3
BAR2:   SAY "^1;15H{STOP\0"
BAR3:   SAY "   KEYS \0"
        LDA KEYS
        CALL HEX2
        LDA LOCK
        JZ  BAR4
        SAY "   LOCKED}\0"
        JMP BAR5
BAR4:   SAY "         }\0"
BAR5:   RET BAR
RUN     = 0
STOP    = 1
LOAD    = 2
; ---- The address, and the 16 bytes around it
        LOOSE
BYTES:  SAY "^19;2HAddress \0"
        LDA ADH
        CALL HEX2
        LDA ADL
        CALL HEX2
        SAY "   \0"
        LDA ADH
        CALL HEX2
        LDA ADL
        AND #$F0
        STA SAT
        CALL HEX2
        LDA #':'
        CALL OUTC
BYTES1: LDA #' '
        CALL OUTC
        LDA ADH
        LML SAT
        LMH A
        LDA M+
        CALL HEX2
        INC SAT
        AND #$0F
        JZ  BYTES3
        XOR #8
        JNZ BYTES1
        SAY "  \0"
        JMP BYTES1
        LOOSE
BYTES3: RET BYTES
; ---- The panel has the same, and the address on its first four digits
        LOOSE
LIGHTS: LDA DIGS
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F
        CALL SEGS
        STC PNP,#PNSH+8
        CALL PNPUT
        LDA DIGS
        AND #$0F
        CALL SEGS
        STC PNP,#PNSH+10
        CALL PNPUT
        STC PNP,#PNSH+1         ; (the first lamp)
        LDA QQ
        CALL PNPUT
        LDA ADH
        STA SAT
        STC PNP,#PNSH
        CALL LIGHT2
        LDA ADL
        STA SAT
        CALL LIGHT2
        RET LIGHTS
        LOOSE
LIGHT2: LDA SAT
        SHR A
        SHR A
        SHR A
        SHR A
        CALL LIGHT1
        LDA SAT
        CALL LIGHT1
        RET LIGHT2
LIGHT1: AND #$0F
        CALL SEGS
        LDA RUNS                ; (dark while a program runs)
        JNZ LIGHT0
        LDA SEG
        JMP LIGHT0A
LIGHT0: LDA #0
LIGHT0A: CALL PNPUT
        LDA #2
        ADDS PNP
        RET LIGHT1

; ============================================================
;  Letters on the screen
; ============================================================
; ---- The cursor goes to row GR, column GC
        LOOSE
GOTO:   LDA #27
        CALL OUTC
        LDA #'['
        CALL OUTC
        LDA GR
        CALL NUMBER
        LDA #$3B                ; ;
        CALL OUTC
        LDA GC
        CALL NUMBER
        LDA #'H'
        CALL OUTC
        RET GOTO
; ---- A number from 0 to 99
        LOOSE
NUMBER: STC TH,#'0'
        STA TL
NUMB1:  LDA TL
        SUB #10
        JC  NUMB2
        STA TL
        INC TH
        JMP NUMB1
NUMB2:  LDA TH
        XOR #'0'
        JZ  NUMB3
        LDA TH
        CALL OUTC
NUMB3:  LDA TL
        ADD #'0'
        CALL OUTC
        RET NUMBER
; ---- A, as two hex digits
        LOOSE
HEX2:   STA TH
        SHR A
        SHR A
        SHR A
        SHR A
        CALL HEX1
        LDA TH
        CALL HEX1
        RET HEX2
HEX1:   AND #$0F
        SUB #10
        JC  HEX1A
        ADD #7
HEX1A:  ADD #10+'0'
        CALL OUTC
        RET HEX1

; ---- The whole screen of the ELF, and then its work
        LOOSE
ELF:    STC FACE,#0
        CALL READY              ; (is the memory ours?)
ELF1:   STC RUNS,#0
        STC VIDEO,#0
        LDA #$FF
        CALL WIPE
        CALL ATPC
        CALL PEEK
        STC STATE,#STOP
        CALL MAPELF
        LDA #$68
        CALL MODE
        CALL EDGES
        SAY "^1;2HCOSMAC ELF}^7;68HQ^9;66H{ 1 } { 2 } { 3 } { C }^11;66H{ 4 } { 5 } { 6 } { D }^13;66H{ 7 } { 8 } { 9 } { E }^15;66H{ A } { 0 } { B } { F }\0"
        SAY "^21;2H{  G  } run    {  S  } stop   {  L  } load   {Enter} IN     {  M  } menu   {  +  } next\0"
        SAY "^23;2H{  R  } step   {  P  } lock   {  W  } to SD  {  T  } from SD               {  -  } back\0"
ELF2:   LDA DIGS
        XOR #$FF
        STA SDIGS
        STC SQ,#$FF
        STC BARD,#1
        STC LINED,#1
        CALL LOOKS
        JMP UI
; ---- What both have: an empty screen, the top line, and the lines around the picture. The top line stays upside down: what it says comes next
        LOOSE
EDGES:  SAY "^0m^2J^?25l^18;1H\0"
        STC CNT,#80
EDGES1: LDA #'-'
        CALL OUTC
        DEC CNT
        JNZ EDGES1
        STC GR,#18
        STC GC,#65
        CALL GOTO
        LDA #'+'
EDGES2: CALL OUTC
        DEC GR
        XOR #1
        JZ  EDGES3
        CALL GOTO
        LDA #'|'
        JMP EDGES2
        LOOSE
EDGES3: SAY "^1;1H{\0"
        STC CNT,#80
EDGES4: LDA #' '
        CALL OUTC
        DEC CNT
        JNZ EDGES4
        RET EDGES

; ---- The tables in MISC, the state of the keys there, and cells that want to begin with something
        LOOSE
TABLES: LDA #MISC
        CALL ZERO
        LML #SEGM,#MISC
        STI #0
        STI #$81
        STI #0
        STI #$20
        STI #$C0
        STI #$02
        STI #$10
        STI #$88
        STI #$04
        LML #SEGT,#MISC
        STI #$3F
        STI #$06
        STI #$5B
        STI #$4F
        STI #$66
        STI #$6D
        STI #$7D
        STI #$07
        STI #$7F
        STI #$6F
        STI #$77
        STI #$7C
        STI #$39
        STI #$5E
        STI #$79
        STI #$71
        LML #RKEYS,#MISC
        TEXT "VQWEASDZXC"
        CALL QUIET
        RET TABLES
; ---- No key is down, nothing beeps, and no part of a picture is on its way
        LOOSE
QUIET:  STC CNT,#0
QUIET1: LML CNT,#MISC
        STI #0
        INC CNT
        XOR #16
        JNZ QUIET1
        STC LEFTK,#0
        STC RIGHTK,#0
        STC HOLDL,#0
        STC HOLDR,#0
        STC BEEP,#0
        STC SROW,#0
        STC SCOL,#0
        STC CURR,#$FF
        STC QQ,#0
        STC EFS,#0
        STC IDLE,#0
        STC INTW,#0
        RET QUIET

; ---- OLD gets 0 in every byte. DIF gets what the picture is (A = 0), or 0 as well (A = $FF)
        LOOSE
WIPE:   STA TH
        STC SAT,#0
WIPE1:  LML SAT,#OLD
        LDA M+
        LML SAT,#OLD
        STI #0
        LML SAT,#DIF
        XOR M+
        STA TL
        LDA TH
        XOR #$FF
        AND TL
        LML SAT,#DIF
        STA M+
        INC SAT
        JNZ WIPE1
        STC SROW,#0
        STC SCOL,#0
        STC CURR,#$FF
        RET WIPE
