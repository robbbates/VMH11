; ============================================================
;  ROM bank 8: an RCA 1802, and three machines around it
;
;  The COSMAC ELF of 1976, which you wired yourself, with a hex keypad, two digits, a lamp and a picture chip. Elf/OS, Mike Riley's operating system for
;  his own ELF, with BASIC, Forth, Lisp and more. And the RCA Studio II of 1977, the game machine with the same two chips. docs/elf.md is for whoever uses them.
;
;  The files, each of which begins with what it is about:
;       1802.asm            the processor
;       picture.asm         the picture chip, the time, and what goes to the terminal
;       face.asm            the ELF's screen, its keys, and the panel
;       studio.asm          the Studio II: how a game starts, and its two pads
;       card.asm            programs on the SD card
;       bios.asm            what Elf/OS wants from the machine
;       software/           the 1802 code that the ROM puts into RAM, and what goes on the card
;
;  THE 1802'S MEMORY IS VMH11'S, and the same addresses. What the ROM itself needs is at the top:
;
;       The ELF, the Studio II          Elf/OS
;       $0000   the program             $0000   Elf/OS and its programs
;       $F400   MAP                     $F400   MAP
;       $F500   RING                    $F500   the 1802 part of the BIOS
;       $F600   DIF
;       $F700   OLD
;       $F800   MISC
;       $F900   SCR                     $F900   SCR
;       $FA00   SDBUF, 514 bytes        $FA00   SDBUF
;       $FD00   LINE                    $FD00   LINE
;       $FE00   our registers and cells, and the 1802's 16 registers
;       $FF00   free                    $FF00   where Elf/OS finds its BIOS
;
;  A program for the ELF or the Studio II cannot write up there: see MAPS. Elf/OS's can, above $F500, but it is told that memory ends before.
; ============================================================

; ---- The pages
MAP     = $F4                   ; where the stores to each page go: MAPS
RING    = $F5                   ; what waits for the terminal. picture.asm
DIF     = $F6                   ; where the picture is different from what the terminal shows
OLD     = $F7                   ; what it shows
MISC    = $F8                   ; the state of the keys, and some tables: the names below
SCR     = $F9                   ; one byte of it at a time, for a moment: see STORE in 1802.asm
SDBUF   = $FA00                 ; a sector, and its two bytes of checksum. (The rest of page $FC is free)
SDNAME  = $FD00                 ; the name of a file that is looked for
LINE    = $FD                   ; what SAY says
MEMTOP  = MAP-1                   ; the last page that an Elf/OS program may have
FILE    = $2000                 ; a Studio II's game, as it comes from the card. Its machine has no memory there

; ---- In MISC
PADS0   = $00                   ; 16: who holds which key of the Studio II's pads. studio.asm
WASK    = $10                   ; 24: which of the panel's keys are down
RKEYS   = $28                   ; 10: the letters of the right pad
SEGM    = $38                   ; 9 and
SEGT    = $48                   ; 16: how a digit is drawn. face.asm
NAME    = $58                   ; 16: a file's name

; ---- How much of a frame the 1802 and the lines take, in 512 steps: 240 is a whole one. tools/test_elf.py measures it
WORK    = 134                   ; without the picture
WORKE   = 164                   ; with it, on the ELF
WORKS   = 130                   ;   and on the Studio II
KEYW    = 4                      ; and the keys

; ============================================================
;  The cells, in page $FE
; ============================================================
DD      = $00                   ; the 1802's D
VEC     = $01                   ; the place to go to after each instruction: $C4, or $68 and how time is counted. There are three. 1802.asm says why
DF      = $03                   ; the 1802's DF: $00 or $FF
;         $04                   ; (the second VEC)
TL      = $06                   ; for a moment
TH      = $07
PP      = $08                   ; where the 1802's program counter is: its low half's cell, and its high half's
PPH     = $09
;         $0A                   ; (the third VEC)
XP      = $0C                   ; the same for the register that is X
XPH     = $0D
T       = $0E                   ; machine cycles. When it runs over, something is due
IXR     = $0F                   ; bios.asm: which register
R0L     = $10                   ; the 1802's 16 registers
R0H     = $11
R1L     = $12
R1H     = $13
R2L     = $14
R2H     = $15
R3L     = $16
R3H     = $17
R4L     = $18
R4H     = $19
R5L     = $1A
R5H     = $1B
R6L     = $1C
R6H     = $1D
R7L     = $1E
R7H     = $1F
R8L     = $20
R8H     = $21
R9L     = $22
R9H     = $23
RAL     = $24
RAH     = $25
RBL     = $26
RBH     = $27
RCL     = $28
RCH     = $29
RDL     = $2A
RDH     = $2B
REL     = $2C
REH     = $2D
RFL     = $2E
RFH     = $2F
VECL    = $30                   ; where an instruction of 3 cycles goes on. Two bytes
TT      = $32                   ; the 1802's T
IE      = $33                   ; 1: interrupts may come
QQ      = $34                   ; 1: Q is on
EFS     = $35                   ; the four flag lines, EF1 in bit 0. 1: it is low
OPC     = $36                   ; the next code, while every cycle is counted
KEYS    = $37                   ; the last two hex keys: INP 4
DIGS    = $38                   ; what the two digits show: OUT 4
VIDEO   = $39                   ; 1: the picture chip is on
TXN     = $3A                   ; bios.asm: how many more characters the UART takes
CH      = $3B
CH2     = $3C
KB      = $3D                   ; a key that f_brktest has found
KBF     = $3E
CNT     = $3F
SDJOB   = $40                   ; Elf/OS and the card. bios.asm
SDRW    = $41
SDTRY   = $42
SDUP    = $43
DPL     = $44                   ; where a sector goes to, or comes from
DPH     = $45
SDS     = $46                   ; sd.asm's own, to $5C
SDB     = $47
SDSEL   = $48
SDP     = $49
SDTO    = $4A
SDIDLE  = $4C
SDN     = $4D
SDW     = $4F
SDT     = $50
SDNB    = $51
SDQ     = $52
SDJ     = $53
SLOT    = $54
DOFF    = $55
DSEC    = $56
C0      = $57
C1      = $58
C2      = $59
C3      = $5A
C4      = $5B
C5      = $5C
SDPRE   = C0-40
ELFDISK = $0C                   ; where Elf/OS's disk begins on the card: sector $0C0000. docs/sd-card.md
SAYN    = $60
PHASE   = $61                   ; what is due when T runs over. picture.asm, to $6E
LN      = $62                   ; the line of the picture, from $80 on
CHUNKS  = $63
EXACT   = $64                   ; 1: NOP's cycles count too
LASTL   = $65                   ; where the line before this one began
LASTH   = $66
IDLE    = $67                   ; 1: the 1802 has done IDL, and sleeps
INTW    = $68                   ; 1: the picture chip asks for an interrupt
RUNS    = $69                   ; 0: no program runs. 1: one does. 2: one instruction
FACE    = $6A                   ; 0: the ELF. 1: the Studio II. 2: Elf/OS
HEAD    = $6B                   ; RING: where the next character goes in,
TAIL    = $6C                   ;   and where the next one comes out
FEEDN   = $6D
DP      = $6E                   ; the picture's next byte
        RETURNS $70,$A0
SHOWN   = $A1                   ; SHOW, to $AE
SROW    = $A2
SCOL    = $A3
SAT     = $A4
DUP     = $A5
DLOW    = $A6
DMASK   = $A7
SX      = $A8
CURC    = $A9                   ; where the terminal's cursor is, if it is in the picture: its column,
CURR    = $AA                   ;   and 16 times the row. $FF: somewhere else
GR      = $AB                   ; GOTO's row and column
GC      = $AC
BUSY    = $AD                   ; for REST: how many rows had something new
HEADS   = $AE
CMD     = $AF                   ; the key that was typed
HOLDL   = $B0                   ; how many frames the left pad's key is still down, or IN. And the right one's
HOLDR   = $B1
LEFTK   = $B2                   ; which it is
RIGHTK  = $B3
BEEP    = $B4
REST1N  = $B5
PKEY    = $B6                   ; the panel's keys
PBITS   = $B7
PNOW    = $B8
BARD    = $B9                   ; 1: the ELF's top line has changed
LINED   = $BA                   ; 1: the line with the address has
LOCK    = $BB                   ; 1: the memory is locked
STATE   = $BC                   ; RUN, STOP or LOAD
CSET    = $BD                   ; which characters make the dots
ADL     = $BE                   ; the address on show
ADH     = $BF
LOOK    = $C0                   ; the four characters: none, upper dot, lower dot, both
PNB     = $C4                   ; panel.asm's own
PNN     = $C5
PNC     = $C6
PNK     = $C7
PNP     = $C8
PNON    = $C9
PNSH    = $CA
PNA0    = $C0-PNSH+256            ; ($C0 less PNSH)
SDIGS   = $DA                   ; which digits are on the screen, and whether Q is
SQ      = $DB
SEG     = $DC
SEGN    = $DD
LATCH   = $DF                   ; the Studio II's OUT 2: the key that is asked about
SLEPT   = $EB                   ; how many cycles of this frame the 1802 has slept through. Two bytes
PEX     = $E0                   ; three letters behind a name's dot
WORKOF  = $ED                   ; WORK, WORKE or WORKS
PICKN   = $E3                   ; the entry that was chosen
SECS    = $E4
PAGE1   = $E5
PAGE2   = $E6
LENL    = $E7
LENH    = $E8
OWN     = $E9                   ; $E1 and $F0: the memory has an ELF's program in it

; ---- The UART
RBR     = $F8                   ; a character: read it here, or write it
DLM     = $F9
FCR     = $FA
LCR     = $FB
MCR     = $FC
LSR     = $FD                   ; bit 0: one has come. Bit 5: there is room for 16
MSR     = $FE

; ---- SAY "text\0". In the text, ^ is Escape and [, the beginning of every command to the terminal. { is "upside down from here on", and } is "as usual". ~ begins a message:
;      the last line of the screen is empty then
        MACRO SAY
        IMAGE LINE*256,\1
        CALL SAYIT
        ENDM

; ============================================================
;  The start, and the menu
; ============================================================
; RESET comes here, and so does the 1802's IDL, for its code is 0 too. The UART can tell them apart: after a reset its LCR is 0
        PLACE $00
COLD:   LDA LCR
        JNZ IDL
        JMP BOOTUP
        LOOSE
IDL:    STC IDLE,#1
        LDA VEC                 ; (in Elf/OS nothing is ever due)
        XOR #$C4
        JZ  IDLW
        LDA #2
        ADDS T
        JC  EVENT
        JMP IDLW
        LOOSE
BOOTUP: LDA #$83                ; 115,200 baud, 8 bits, no parity
        STA LCR
        STA FCR                 ; FIFOs on, and flow control at 8 characters
        LDA #4                  ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        LDA #3
        STA LCR                 ; (and now it is not 0: see COLD)
        LDA #$22
        STA MCR
        INCLUDE ../../shared/clean.asm
        STC SAYN,#0
        STC HEAD,#0,#0
        IF BARE                 ; (for tools/test_elf.py: nothing but the processor)
        STC INTW,#0
        CALL MAPALL
        LDA #$C4
        CALL MODE
        JMP READYN
        LOOSE
        ENDIF
        STC CSET,#0
        STC LOCK,#0
        STC KEYS,#0,#0
        STC ADL,#0,#0
        CALL PNINIT
MENU:   STC RUNS,#0
        STC FACE,#0             ; (so that the panel's keys are hex digits)
        STC KBF,#0
        CALL TABLES
        SAY "^0m^2J^?25l^3;5HAn RCA 1802 of 1976, and what was built around it\0"
        SAY "^6;5H{ 1 }  The COSMAC ELF: hex keys, two digits, a lamp and a picture\0"
        SAY "^8;5H{ 2 }  Elf/OS: BASIC, Forth, Lisp and more, on a disk\0"
        SAY "^10;5H{ 3 }  The RCA Studio II: games\0"
        SAY "^13;5H2 and 3 want the SD card. RESET comes back here.\0"
MENU1:  CALL ASK
        XOR #'1'
        JZ  ELF
        XOR #'1'^'2'
        JZ  ELFOS
        XOR #'2'^'3'
        JZ  STUDM
        JMP MENU1
        LOOSE
STUDM:  SAY "^2J\0"
        JMP STUDIO
        IF BARE
        LOOSE
READYN: JMP NEXT
        ENDIF

; ---- Elf/OS
        LOOSE
ELFOS:  STC FACE,#2
        STC OWN,#0              ; (its memory is not the ELF's any more)
        STC SDUP,#0
        STC EFS,#0              ; nobody holds IN down, and nothing else is on the four flag lines: BASIC stops its program when EF4 is pulled
        SAY "^2J^H^?25h\0"
        CALL FLUSH              ; (RING is where the BIOS goes)
        STC TXN,#0
        CALL MAPALL
        LDA #$C4
        CALL MODE
        IMAGE $F500,software/bios.low
        IMAGE $FF00,software/bios.top
        JMP BOOT

; ---- A = $C4: time does not count. A = $68: it does. See 1802.asm
        LOOSE
MODE:   STA VEC
        STA VEC+3
        STA VEC+9
        STA VECL
        STC VECL+1,#$31
        LDA #0
        CALL SETX
        RET MODE

; ---- MAP: byte n says where a store to page n goes. STORE in 1802.asm looks there, for it has to fetch the page's number from memory anyway.
;      MAPNO: no page can be written. That is the ELF's memory when it is locked: on a real one that switch stopped programs too, and not only the hand.
;             And it is the Studio II's, whose two pages of memory come on top of that. Its games are in a ROM, and one of them does write there by mistake
;      MAPELF: the ELF's: all pages below MAP, if it is not locked. What is above is ours
;      MAPALL: Elf/OS's: every page but MAP itself
        LOOSE
MAPNO:  STC CNT,#0
MAPNO1: LML CNT,#MAP
        STI #SCR
        INC CNT
        JNZ MAPNO1
        RET MAPNO
        LOOSE
MAPELF: CALL MAPNO
        LDA LOCK
        JNZ MAPEL2
MAPEL1: LDA CNT                 ; (0 again)
        LML CNT,#MAP
        STA M+
        INC CNT
        XOR #MAP
        JNZ MAPEL1
MAPEL2: RET MAPELF
        LOOSE
MAPALL: STC CNT,#0
MAPAL1: LDA CNT
        LML CNT,#MAP
        STA M+
        INC CNT
        JNZ MAPAL1
        LML #MAP,#MAP
        STI #SCR
        RET MAPALL

; ---- Is the memory an ELF's? After RESET it is as it was: a program that was typed in is still there. If it is anything else, it gets 0 everywhere
        LOOSE
READY:  LDA OWN
        XOR #$E1
        JNZ READY1
        LDA OWN+1
        XOR #$F0
        JZ  READY2
READY1: CALL EMPTY
        CALL RESET
READY2: STC OWN,#$E1,#$F0
        RET READY
        LOOSE
EMPTY:  STC PAGE1,#0
EMPTY1: LDA PAGE1
        CALL ZERO
        INC PAGE1
        XOR #MAP
        JNZ EMPTY1
        RET EMPTY
; ---- 0 into all of page A. M+ goes round within its page, so 32 times 8 of them do it
        LOOSE
ZERO:   LML #0
        LMH A
        LDA #0
ZERO1:  STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        ADD #8
        JNZ ZERO1
        RET ZERO

; ---- What SAY put into LINE goes out
        LOOSE
SAYIT:  LML SAYN,#LINE
        LDA M+
        JZ  SAYIT9
        XOR #'^'
        JZ  SAYIT1
        XOR #'^'^'{'
        JZ  SAYIT2
        XOR #'{'^'}'
        JZ  SAYIT3
        XOR #'}'^'~'
        JZ  SAYIT5
        XOR #'~'
        CALL OUTC
SAYITN: INC SAYN
        JMP SAYIT
        LOOSE
SAYIT1: LDA #27
        CALL OUTC
        LDA #'['
        CALL OUTC
        JMP SAYITN
        LOOSE
SAYIT2: LDA #'7'
        JMP SAYIT4
SAYIT3: LDA #'0'
SAYIT4: STA TL
        LDA #27
        CALL OUTC
        LDA #'['
        CALL OUTC
        LDA TL
        CALL OUTC
        LDA #'m'
        CALL OUTC
        JMP SAYITN
        LOOSE
SAYIT5: STC GR,#24
        STC GC,#2
        CALL GOTO
        LDA #27
        CALL OUTC
        LDA #'['
        CALL OUTC
        LDA #'K'
        CALL OUTC
        JMP SAYITN
        LOOSE
SAYIT9: STC SAYN,#0
        RET SAYIT
; ---- Nothing goes on, after a message of bios.asm's. A key, and the menu
        LOOSE
HALT:   CALL ASK
        JMP MENU

; ============================================================
;  The 1802's seven ports
; ============================================================
;       OUT 1   the picture chip off            INP 1   on
;       OUT 2   the Studio II: which key?
;       OUT 4   the two digits                  INP 4   the last two hex keys
;  (On some ELFs the same is at other numbers. These are the ones of the articles of 1976 and 1977.)
OUT1:   STC VIDEO,#0
        NXT
        LOOSE
OUT2:   STA LATCH
        LDA FACE
        XOR #1
        JNZ OUT3
        CALL PADS
OUT3:
OUT5:
OUT6:
OUT7:   NXT
        LOOSE
OUT4:   STA DIGS
        NXT
        LOOSE
INP1:   STC VIDEO,#1
INP2:
INP3:
INP5:
INP6:
INP7:   LDA #$FF                ; nobody there
        JMP INPUT
        LOOSE
INP4:   LDA KEYS
        JMP INPUT

        INCLUDE 1802.asm
        INCLUDE picture.asm
        INCLUDE face.asm
        INCLUDE studio.asm
        INCLUDE card.asm
        INCLUDE bios.asm
        INCLUDE ../../shared/panel.asm
