; ============================================================
;  Forth for VMH11: ROM bank 5.
;
;  This file is the part in machine code: the inner loop, the basic words, and the card. The other words are written in Forth,
;  in kernel.fs. tools/forth_rows.py turns those into rows of bytes, in words.asm, and this file takes them in at its end.
;  docs/forth.md says how to use it all, and follows a word through this source step by step.
;
;  docs/cheat-sheet.md has every instruction of the machine. What is good to have in mind here:
;     LDA r+     fetch a register, and leave MAR on the cell after it
;     LMP        MAR's high half = the byte at MAR, and its low half = A. So LDA XL+ and LMP point MAR at the
;                address in XL and XH
;     INC r      the register is one more, and so is A. MAR is on the cell after it, as LMP wants
;     POP DSP    DSP is one less, and A = the byte it points at. The carry stays as it was
;     INM        MAR moves on by one, and nothing else happens
;     DISP       jump to the place that the RAM byte at MAR names, and move MAR on
;     LMPD       LMP and DISP in one. LMPA is LMP and LDA M+ in one. Each is a byte and a step less than the two
;     NXA IPL    IP goes on by one, all 16 bits of it, and A = the byte there. The carry stays as it was. 6 steps
;     NXD IPL    the same, and then DISP by that byte. If IP has gone into its next page, there are no steps left for the DISP: the program
;                goes on behind NXD, with IP right
;     PLACE      the next instruction stands at a place that DISP can reach
;     LOOSE      the piece from here to its first jump away may stand anywhere
;
;  FIVE THINGS HOLD IT UP.
;
;  1. A basic word is one byte, and that byte is where its code is: DISP jumps by it. So a word that you define is a
;     row of such bytes in RAM. IP points at the last byte that was read, and is stepped before the next one is. From one
;     basic word to the next is 6 steps: the macro NEXT.
;
;  2. A word of your own is three bytes in another word's row: CALL, and the address of its row, low half first. EXIT, the
;     byte that ; puts at the end, goes back.
;
;  3. An execution token, the number that ' gives for a word, is the address of its row. For a basic word it is the one
;     byte itself. No row is below address 256, so the high half tells the two apart.
;
;  4. The top of the data stack is not on the stack: it is in two registers, T. The rest is in page $FE, from $20 to
;     $7F, growing up, each cell with its high byte first, so that POP gives the low byte first, where a sum begins.
;     Two cells in registers would be slower, and so would none: docs/forth.md has the counts.
;
;  5. A byte is stored through a page of RAM. To store at the address in TL and TH, A has to hold the byte, so MAR's high half
;     must come from RAM. TH is first put into the page SCR, at the place that TL names. Then, with the byte in A:
;     LML TL,#>SCR and LMH M+, and MAR is TL and TH.
;
;  A line that starts ";: " says how a basic word is called and what it does to the stack. tools/forth_rows.py reads
;  those lines. A name that starts with _ is for kernel.fs only, and is not in the dictionary.
; ============================================================

; ---- where things are in RAM
SCR     = $FF00         ; the page that stores go through. (A store may put a byte at $0000 too)
RL      = $01           ; pages: the return stack's low halves, and its high halves. RSP goes through both
RH      = $02
KVARS   = $0300         ; variables of kernel.fs, which gives them out from here up
THREADS = $0400         ; 128 threads of the dictionary: the newest word of each, or 0
NB      = $0500         ; the name that is looked for: its length, and its letters as capitals
NUMEND  = $05FF         ; <# makes a number's text from here down
KEYS    = $0700         ; a ring of keys that have come and were not asked for yet
SDNAME  = $0600         ; a file's name, with a 0 after it
ROWL    = $0D00         ; where each of the ROM's own rows is, for the short call _ROW: the low halves,
ROWH    = $0E00         ;   and the high halves
DICT    = $1000         ; the dictionary starts here
IMAGE   = $8000         ; at power-on: the words of the ROM, packed
SDBUF   = $FA00         ; a sector of the card, and its two bytes of checksum

; ---- page $FE: the 16 registers. The first eight are for values, the others for pointers
TL      = $00           ; T: the top of the data stack
TH      = $01
WL      = $02           ; W: a second number
WH      = $03
XL      = $04           ; X: an address, or a third number
XH      = $05
LL      = $06           ; the running loop's limit, low half
C       = $07           ; a byte to hand
DSP     = $08           ; the data stack: its next free byte
RSP     = $09           ; the return stack: its next free entry
IPL     = $0A           ; IP: the last byte that was read from the word that runs
IPH     = $0B
IL      = $0C           ; I: the running loop's index
IH      = $0D
BK      = $0E           ; counts up to the next look at the keyboard
ZP      = $0F           ; a pointer into a page
; ---- cells that only one basic word at a time uses. They stand under the data stack: a word that takes more than
;      there is reads these, and does no harm before it is noticed
YL      = $10
YH      = $11
N0      = $12           ; 32 bits
N1      = $13
N2      = $14
N3      = $15
A0      = $16           ; and 32 more
A1      = $17
A2      = $18
A3      = $19
J       = $1A
H       = $1B           ; the hash of the name in NB,
LEN     = $1C           ;   and its length
RR      = $1D
RQ      = $1E
SGN     = $1F
STACK   = $20           ; the data stack, up to $7F: 47 cells, and T
; ---- where the text that is interpreted comes from: 8 cells that IN>R puts on the return stack together
SRCA    = $80           ; SOURCE: its address,
SRCN    = $82           ;   and how many characters
INP     = $84           ; >IN
SRCID   = $86           ; SOURCE-ID: 0 the keyboard, -1 a string, or a file's number
BLKN    = $88           ; BLK
LINE    = $8A           ; the number of the line
FPOS    = $8C           ; where in its file the line starts: 2 cells
; ---- the rest
BASE    = $90
STATE   = $92
DPL     = $94           ; HERE
DPH     = $95
LH      = $96           ; the running loop's limit, high half
HND     = $97           ; where on the return stack the last CATCH left its things
BRKF    = $98           ; not 0: Ctrl-C was typed
KIN     = $99           ; the ring of keys: where the next goes in,
KOUT    = $9A           ;   and where the next comes out
NT      = $9B           ; the word that is being made: where it starts,
NTH     = $9C
THX     = $9D           ;   and its thread
WID     = $9E           ; the word list that is looked through
CUR     = $9F           ; the word list that new words go to
LXT     = $A0           ; the newest word's row
HLD     = $A2           ; <#: where the text starts so far
LWA     = $A4           ; the last word that was read from the text: where,
LWN     = $A6           ;   and how long
TOK     = $A8           ; EXECUTE's basic word
KCH     = $A9           ; the key that has just come
SDTAG   = $AA           ; which sector is in SDBUF: 2 cells. (For kernel.fs)
MAGIC   = $AE           ; $5A and $A5 while the dictionary is good
; ---- the card's cells
SDS     = C             ; sd.asm says what each is for
C0      = $B0
C1      = $B1
C2      = $B2
C3      = $B3
C4      = $B4
C5      = $B5
SDPRE   = C0-40         ; sd.asm says why
SDB     = $B6
SDSEL   = $B7
SDP     = $B8
SDTO    = $B9
SDIDLE  = $BB
SDN     = $BC
SDW     = $BE
SDT     = $BF
SDNB    = $C0
SDQ     = $C1
SDJ     = $C2
SLOT    = $C3
DOFF    = $C4
DSEC    = $C5
JOINL   = $C6           ; for kernel.fs: 2 bytes, where the last number in a row ends. If + comes right behind it, the two are joined
TICK    = $CA           ; counts while KEY waits, 2 bytes
SCAL    = $CC           ; the number that */ divides by, 2 bytes
STAMP   = $C8           ; a sum over all the words of the ROM, 2 bytes: SAVE and RESTORE tell one ROM from another by it
SDFLD   = $CE           ; the folder of the card that sd.asm looks in: FTH, and TXT while _HELP works (see start.asm)
STN     = N0            ; start.asm: the key,
STP     = ZP            ;   and a pointer into its text (two cells: ZP and YL)
        RETURNS $D0,$EF

; ---- the UART. Always store to it by naming its cell: docs/instruction-set.md says why
RBR     = $F8           ; a character in, or out
DLM     = $F9
FCR     = $FA
LCR     = $FB
MCR     = $FC
LSR     = $FD           ; bit 0: a character has come. Bit 5: one may be sent
MSR     = $FE           ; bit 7: the card's data line

; ============================================================
;  Macros
; ============================================================

; ---- The next word. 6 steps. If IP has gone into its next page, NXD does not jump, and the two lines behind it do.
;      A word starts with MAR on the byte after its own
        MACRO NEXT
        NXD IPL
        LDA IPL+
        LMPD
        ENDM
; ---- The same after a word that has \1 - 1 bytes with it which were not read with NXA. 9 steps. A is IPL after ADDS, and MAR is on IPH: so LMPD
;      points MAR at the byte. If there was a carry, IPH is behind. Then LMPD does not jump, and NEXTP puts that right
        MACRO NEXTN
        LDA #\1
        ADDS IPL
        LMPD JNC
        JMP NEXTP
        ENDM
; ---- Go on at the address in IP itself. A = IPL and MAR on IPH, as LDA IPL+ and STA IPL+ leave them
        MACRO GO
        LMPD
        ENDM
; ---- Save T on the data stack. A = DSP afterwards. If that is $80, the stack is full
        MACRO PUSHT
        LDA TH
        STA (DSP)
        INC DSP
        LDA TL
        STA (DSP)
        INC DSP
        JN  FULL
        ENDM
; ---- T = the next cell of the data stack
        MACRO POPT
        POP DSP
        STA TL
        POP DSP
        STA TH
        ENDM
; ---- Two cells, \1 (low) and \2 (high), = the next cell of the data stack
        MACRO POPTO
        POP DSP
        STA \1
        POP DSP
        STA \2
        ENDM
; ---- \1 and \2 go on the return stack
        MACRO PUSHR
        LDA \1
        LML RSP,#RL
        STA M+
        LDA \2
        LML RSP,#RH
        STA M+
        INC RSP
        ENDM
; ---- \1 and \2 come off the return stack. DEC leaves A = RSP
        MACRO POPR
        DEC RSP
        LML A,#RL
        LDA M+
        STA \1
        LML RSP,#RH
        LDA M+
        STA \2
        ENDM
; ---- T = \1 as a flag: \1 is 0 or 255
        MACRO FLAG
        STC TL,#\1
        STC TH,#\1
        ENDM
; ---- The number \1, 0 to 255
        MACRO NUMBER
        PUSHT
        STC TL,#\1
        STC TH,#0
        NEXT
        ENDM
; ---- Are there \1 numbers on the stack? Every word that takes some asks first, 7 steps, and so nothing below the stack is ever
;      read or written: the 16 registers are only 16 bytes under it. T counts as one, so \1 numbers are 2 x \1 bytes above STACK
        MACRO NEED
        LDA DSP
        SUB #STACK+\1+\1
        JC  UNDER
        ENDM

; ============================================================
;  The first byte of the ROM, and the inner loop's rare way
; ============================================================
        JMP POWERON
        LOOSE
NEXTP:  INC IPH
NEXTC:  LDA IPL+
        GO
        LOOSE
FULL:   LDA #-3                 ; the data stack is full
        JMP ERR
        LOOSE
UNDER:  LDA #-4                 ; more was taken from the data stack than there was
        JMP ERR
        LOOSE
RFULL:  LDA #-5
        JMP ERR
        LOOSE
BYZERO: LDA #-10
        JMP ERR
; ---- An error in the middle of a basic word: A is its number, less than 0. It is a THROW, which is a word of kernel.fs.
;      The number itself is one on the stack: if that was empty, or is full, there is only the number on it now. (THROW looks too,
;      whether there is one. Without this it would find none, and that is an error, and so on for ever)
        LOOSE
ERR:    STA TL
        STC TH,#$FF
        LDA DSP
        JN  ERR1                ; full
        SUB #STACK+2
        JNC ERR2
ERR1:   LDM DSP
        STI #STACK+2
ERR2:   STC BRKF,#0
        LDM IPL
        STI #<X_THROW
        STI #>X_THROW
        LDA IPL+
        GO

; ============================================================
;  Calling and going back
; ============================================================
; ---- CALL lo hi. The address after it goes on the return stack. That is IP + 3, for IP is still on CALL
;: _CALL ( -- ) 2
        PLACE
P_CALL: LDA M+
        STA WL
        LDA IPL
        ADD #3
        LML RSP,#RL
        STA M+
        LDA IPH
        ADC #0
        LML RSP,#RH
        STA M+
        INC RSP
        LDA #2                  ; on to the high half
        ADDS IPL
        JC  CALL3
CALL1:  LMPA
        STA IPH
        INC BK                  ; once in 16 times: is all else well?
        JZ  CALL4
CALL2:  LDA WL
        STA IPL+
        GO
        LOOSE
CALL3:  INC IPH
        LDA IPL+
        JMP CALL1
        LOOSE
CALL4:  CALL CHECK,CALL2
; ---- The words of kernel.fs call each other with two bytes in place of three: which row it is, and ROWL and ROWH say where. It
;      saves 400 bytes of ROM. It is slower than CALL, so the compiler does not use it for your words
;: _ROW ( -- ) 1
        PLACE
P_ROW:  LDA M+
        STA ZP
        LML A,#>ROWL
        LDA M+
        STA WL
        LML ZP,#>ROWH
        LDA M+
        STA WH
        LDA #2
        JMP CALLW
;: EXIT ( -- ) C
        PLACE
P_EXIT: DEC RSP
        LML A,#RH
        LDA M+
        STA IPH
        LML RSP,#RL
        LDA M+
        STA IPL+
        GO
; ---- One time in 16 at a call or a jump back: is the return stack running away? Was Ctrl-C typed?
        LOOSE
CHECK:  LDM BK
        STI #-16
        LDA RSP
        JN  RFULL               ; 128 entries, and there is room for as many again
        CALL POLL
        LDA BRKF
        JNZ BREAK
        RET CHECK
        LOOSE
BREAK:  LDA #-28
        JMP ERR
;: EXECUTE ( i*x xt -- j*x )
        PLACE
P_EXECUTE: NEED 1
        LDA TH
        JZ  EXEC1
        STA WH                  ; a row: the same as CALL, but one byte long
        LDA TL
        STA WL
        POPT
        LDA #1
CALLW:  ADD IPL                 ; call the row at W. A is how many bytes the call has
        LML RSP,#RL
        STA M+
        LDA IPH
        ADC #0
        LML RSP,#RH
        STA M+
        INC RSP
        JMP TOW
EXEC1:  LDA TL                  ; a basic word: DISP needs its byte in RAM. It goes on after EXECUTE by itself
        STA TOK
        POPT
        LDM TOK
        DISP
        LOOSE
TOW:    LDA WH                  ; IP = W, and go on there
        STA IPH
        LDA WL
        STA IPL+
        LMPD JNZ                ; (with a condition it listens: it does not jump while somebody knocks at the machine's /IRQ. NXD and GO do not listen,
        LDA IPL+                ;   so the jumps back do. Nothing knocks yet)
        GO
; ---- What a word made by CREATE starts with: it pushes the address after these 3 bytes, and goes back
;: _DOVAR ( -- addr ) 2
        PLACE
P_DOVAR: PUSHT
        CALL BODY,P_EXIT
        LOOSE
BODY:   LDA IPL
        ADD #3
        STA TL
        LDA IPH
        ADC #0
        STA TH
        RET BODY
; ---- The same after DOES>: the two bytes are where the words after DOES> are, and it goes on there
;: _DODOES ( -- addr ) 2
        PLACE
P_DODOES: NXA IPL
        STA WL
        NXA IPL
        STA WH
        PUSHT
        LDA IPL
        ADD #1
        STA TL
        LDA IPH
        ADC #0
        STA TH
        JMP TOW
; ---- A CONSTANT, or a VALUE: the two bytes are the number
;: _DOCON ( -- x ) 2
        PLACE
P_DOCON: PUSHT
        NXA IPL
        STA TL
        NXA IPL
        STA TH
        JMP P_EXIT
        LOOSE
WTOT:   LDA WL
        STA TL
        LDA WH
        STA TH
        RET WTOT
;: _DOVAL ( -- x ) 2
        PLACE
P_DOVAL: JMP P_DOCON
; ---- A DEFERred word: the two bytes are the word that it does now. A basic one has to go back afterwards, so
;      IP is first put to one before where it came from
;: _DODEFER ( i*x -- j*x ) 2
        PLACE
P_DODEFER: NXA IPL
        STA WL
        NXA IPL
        STA WH
        JNZ TOW
        POPR IPL,IPH
        LDA #-1
        ADDS IPL
        JC  DEFER1
        DEC IPH
DEFER1: LDA WL
        STA TOK
        LDM TOK
        DISP

; ============================================================
;  Numbers in a row, and jumps
; ============================================================
;: _LIT8 ( -- x ) 1
        PLACE
P_LIT8: PUSHT
        NXA IPL
        STA TL
        STC TH,#0
        NEXT
;: _LIT ( -- x ) 2
        PLACE
P_LIT:  PUSHT
        NXA IPL
        STA TL
        NXA IPL
        STA TH
        NEXT
; ---- A number and + after it, in one: FLAGS + is that, and so is 3 +. It is the most frequent pair in whole programs. COMPILE, in
;      kernel.fs makes it of the two. It saves putting the number on the stack and taking it off again: more than half
;: _+LIT8 ( n1 -- n2 ) 1
        PLACE
P_PLIT8: NEED 1
        NXA IPL
        ADDS TL
        JNC PLIT81
        INC TH
PLIT81: NEXT
;: _+LIT ( n1 -- n2 ) 2
        PLACE
P_PLIT: NEED 1
        NXA IPL
        ADDS TL
        NXA IPL                 ; (the carry stays as it is until ADCS)
        ADCS TH
        NEXT
; ---- Two more short ones for kernel.fs: the address of a cell in page $FE, and of one of its variables
;: _CELL ( -- addr ) 1
        PLACE
P_CELL: PUSHT
        NXA IPL
        STA TL
        STC TH,#$FE
        NEXT
;: _VAR ( -- addr ) 1
        PLACE
P_VAR:  PUSHT
        NXA IPL
        STA TL
        STC TH,#>KVARS
        NEXT
;: 0 ( -- 0 )
        PLACE
P_0:    NUMBER 0
;: 1 ( -- 1 )
        PLACE
P_1:    NUMBER 1
;: 2 ( -- 2 )
        PLACE
P_2:    NUMBER 2
;: BL ( -- 32 )
        PLACE
P_BL:   NUMBER 32
;: TRUE ( -- -1 )
        PLACE
P_TRUE: PUSHT
        FLAG $FF
        NEXT
; ---- A text: its length, and its characters. It is left where it is
;: _SLIT ( -- addr u ) S
        PLACE
P_SLIT: LDA M+
        STA C                   ; the length
        PUSHT
        LDA IPL
        ADD #2
        STA TL
        LDA IPH
        ADC #0
        STA TH
        PUSHT
        LDA C
        STA TL
        STC TH,#0
        ADD #1                  ; IP = its last character. (C is 255 at the most, and NEXT steps once more)
        JC  SLIT1
        ADDS IPL
        JNC SLIT2
SLIT1:  INC IPH                 ; (length 255: 256 more, which is a page)
SLIT2:  NEXT
; ---- Jumps. Ahead: two bytes follow. For a jump of less than 256 the first is how far, from the jump itself, and the other is
;      not used. For a longer one they are the address, and it is another basic word. Back: one byte, 256 less how far,
;      or again the address. THEN, UNTIL and so on choose
;: _BRANCH ( -- ) 2
        PLACE
P_BRANCH: LDA M+
        ADDS IPL
        LMPD JNC
        JMP NEXTP
;: _BACK ( -- ) 1
        PLACE
P_BACK: LDA M+
        ADDS IPL
        JNC BACK2
BACK1:  INC BK
        JZ  BACK3
        LDA IPL+
        LMPD JNZ                ; (it listens: see TOW)
        LDA IPL+
        GO
BACK2:  DEC IPH
        JMP BACK1
        LOOSE
BACK3:  CALL CHECK
        LDA IPL+
        GO
;: _JUMP ( -- ) 2
        PLACE
P_JUMP: NXA IPL
        STA WL
        NXA IPL
        STA WH
        INC BK
        JNZ TOW
        CALL CHECK,TOW
;: _0BRANCH ( x -- ) 2
        PLACE
P_0BRANCH: NEED 1
        LDA TL+
        OR  M+
        JZ  ZBR1
        POPT
        NEXTN 3
ZBR1:   POPT
        LDA IPL+
        LMP
        INM
        LDA M+
        ADDS IPL
        LMPD JNC
        JMP NEXTP
; ---- IF in kernel.fs, where no jump is long: one byte in place of two
;: _0SKIP ( x -- ) 1
        PLACE
P_0SKIP: NEED 1
        LDA TL+
        OR  M+
        JZ  ZBR1
        JMP ZBK2
;: _0BACK ( x -- ) 1
        PLACE
P_0BACK: NEED 1
        LDA TL+
        OR  M+
        JZ  ZBK1
ZBK2:   POPT
        NEXTN 2
ZBK1:   POPT
        LDA IPL+
        LMP
        INM
        LDA M+
        ADDS IPL
        JC  BACK1
        JMP BACK2
;: _0JUMP ( x -- ) 2
        PLACE
P_0JUMP: NEED 1
        LDA TL
        OR  TH
        STA C
        POPT
        LDA C
        JNZ SKIP2
        JMP P_JUMP
        LOOSE
SKIP2:  NEXTN 3
; ---- OF: ( x y -- | x ) if they are the same both go. If not, y goes, and it jumps
;: _OF ( x1 x2 -- | x1 ) 2
        PLACE
P_OF:   NEED 2
        LDA TL
        STA WL
        LDA TH
        STA WH
        POPT
        LDA TL
        XOR WL
        JNZ P_JUMP
        LDA TH
        XOR WH
        JNZ P_JUMP
        POPT
        JMP SKIP2

; ============================================================
;  Counted loops. I and the limit of the loop that runs are in registers. DO puts those of the loop around it on the
;  return stack, and the end of the loop fetches them back
; ============================================================
;: _DO ( limit start -- )
        PLACE
P_DO:   NEED 2
        CALL DODO
        NEXT
        LOOSE
DODO:   PUSHR LL,LH
        PUSHR IL,IH
        LDA TL
        STA IL
        LDA TH
        STA IH
        POPTO LL,LH
        POPT
        RET DODO
;: _?DO ( limit start -- ) 2
        PLACE
P_QDO:  NEED 2
        CALL DODO
        LDA IL
        XOR LL
        JNZ SKIP2
        LDA IH
        XOR LH
        JNZ SKIP2
        CALL DROPL,P_JUMP       ; none at all
        LOOSE
DROPL:  POPR IL,IH              ; the loop around this one is the one that runs
        POPR LL,LH
        RET DROPL
;: UNLOOP ( -- ) C
        PLACE
P_UNLOOP: CALL DROPL
        NEXT
; ---- LOOP. Nearly always the low half of I + 1 is not the low half of the limit, and that is all there is to see
;: _LOOP ( -- ) 1
        PLACE
P_LOOP: LDA M+
        STA WL                  ; how far back
        INC IL
        JZ  LOOP3
LOOP1:  XOR LL
        JZ  LOOP4
LOOP2:  LDA WL
        ADDS IPL
        LMP
        DISP JC                 ; (no DISP listens. CHECK in LOOP3 is the place for that, once in 256 turns)
        DEC IPH
        LDA IPL+
        GO
        LOOSE
LOOP3:  INC IH                  ; once in 256 turns: was Ctrl-C typed?
        CALL CHECK
        LDA IL
        JMP LOOP1
        LOOSE
LOOP4:  LDA IH
        XOR LH
        JNZ LOOP2
        CALL DROPL
        NEXTN 2
;: _LOOPJ ( -- ) 2
        PLACE
P_LOOPJ: INC IL
        JNZ LOOPJ1
        INC IH
        CALL CHECK
LOOPJ1: LDA IL
        XOR LL
        JNZ P_JUMP
        LDA IH
        XOR LH
        JNZ P_JUMP
LOOPX:  CALL DROPL,SKIP2
; ---- +LOOP. I less the limit is a number on a circle of 65,536. The loop ends where that goes past 0: going up there is a
;      carry then, and going down there is none
;: _+LOOP ( n -- ) 2
        PLACE
P_PLOOP: NEED 1
        LDA IL
        SUB LL
        STA WL
        LDA IH
        SBB LH
        STA WH
        LDA TL
        ADDS IL
        LDA TH
        ADCS IH
        LDA TL
        ADD WL
        LDA TH
        ADC WH
        LDA #0
        ADC #0                  ; A = the carry
        STA WL
        LDA TH
        ADD A                   ; the carry = n's sign
        LDA WL
        ADC #0                  ; 1: only one of the two: the end. 0 or 2: go on
        STA WL
        POPT
        LDA WL
        XOR #1
        JZ  LOOPX
        JMP P_JUMP
;: I ( -- x ) C
        PLACE
P_I:    PUSHT
        LDA IL
        STA TL
        LDA IH
        STA TH
        NEXT
; ---- J: the I of the loop around this one is the newest on the return stack
;: J ( -- x ) C
        PLACE
P_J:    PUSHT
        LDA RSP
        SUB #1
        JMP RTOT
        LOOSE
RTOT:   STA ZP                  ; T = entry A of the return stack
        LML ZP,#RL
        LDA M+
        STA TL
        LML ZP,#RH
        LDA M+
        STA TH
        NEXT

; ============================================================
;  The return stack
; ============================================================
;: >R ( x -- ) C
        PLACE
P_TOR:  NEED 1
        PUSHR TL,TH
        POPT
        NEXT
;: R> ( -- x ) C
        PLACE
P_RFROM: PUSHT
        POPR TL,TH
        NEXT
;: R@ ( -- x ) C
        PLACE
P_RFETCH: PUSHT
        LDA RSP
        SUB #1
        JMP RTOT
;: _RDROP ( -- )
        PLACE
P_RDROP: DEC RSP
        NEXT
;: 2>R ( x1 x2 -- ) C
        PLACE
P_2TOR: NEED 2
        POPTO WL,WH
        PUSHR WL,WH
        JMP P_TOR
;: 2R> ( -- x1 x2 ) C
        PLACE
P_2RFROM: PUSHT
        POPR WL,WH
        POPR TL,TH
PUSHW:  PUSHT
        CALL WTOT
        NEXT
;: _RSP@ ( -- n )
        PLACE
P_RSPAT: PUSHT
        LDA RSP
        STA TL
        STC TH,#0
        NEXT
; ---- The place that the text is read from, 8 cells, on the return stack and off it
;: _IN>R ( -- )
        PLACE
P_INTOR: LDM ZP
        STI #SRCA
INTOR1: LML ZP
        LDA M+
        LML RSP,#RL
        STA M+
        INC ZP
        LML A
        LMH #$FE
        LDA M+
        LML RSP,#RH
        STA M+
        INC RSP
        INC ZP
        XOR #SRCA+16
        JNZ INTOR1
        NEXT
;: _R>IN ( -- )
        PLACE
P_RTOIN: CALL RIN
        NEXT
        LOOSE
RIN:    LDM ZP
        STI #SRCA+14
RIN1:   DEC RSP
        LML A,#RL
        LDA M+
        STA (ZP)
        INC ZP
        LML RSP,#RH
        LDA M+
        STA (ZP)
        LDA #-3
        ADDS ZP
        XOR #SRCA-2
        JNZ RIN1
        RET RIN

; ============================================================
;  The data stack
; ============================================================
;: DUP ( x -- x x )
        PLACE
P_DUP:  NEED 1
        PUSHT
        NEXT
;: DROP ( x -- )
        PLACE
P_DROP: NEED 1
        POPT
        NEXT
;: SWAP ( x1 x2 -- x2 x1 )
        PLACE
P_SWAP: NEED 2
        POP DSP                 ; the low halves change places, and then the high ones
        STA WL
        LDA TL
        STA (DSP)
        LDA WL
        STA TL
        POP DSP
        STA WL
        LDA TH
        STA (DSP)
        LDA WL
        STA TH
        LDA #2
        ADDS DSP
        NEXT
;: OVER ( x1 x2 -- x1 x2 x1 )
        PLACE
P_OVER: NEED 2
        PUSHT
        SUB #4                  ; (A is DSP)
        LML A
        LDA M+
        STA TH
        LDA DSP
        SUB #3
        LML A
        LDA M+
        STA TL
        NEXT
;: NIP ( x1 x2 -- x2 )
        PLACE
P_NIP:  NEED 2
        LDA #-2
        ADDS DSP
        NEXT
;: ROT ( x1 x2 x3 -- x2 x3 x1 )
        PLACE
P_ROT:  NEED 3
        POPTO WL,WH             ; x2
        POPTO XL,XH             ; x1
        LDA WH
        STA (DSP)
        INC DSP
        LDA WL
        STA (DSP)
        INC DSP
        PUSHT
XTOT:   LDA XL
        STA TL
        LDA XH
        STA TH
        NEXT
;: -ROT ( x1 x2 x3 -- x3 x1 x2 )
        PLACE
P_NROT: NEED 3
        POPTO WL,WH             ; x2
        POPTO XL,XH             ; x1
        PUSHT
        LDA XL
        STA TL
        LDA XH
        STA TH
        JMP PUSHW
;: ?DUP ( x -- 0 | x x )
        PLACE
P_QDUP: NEED 1
        LDA TL
        OR  TH
        JNZ P_DUP
        NEXT
;: 2DUP ( x1 x2 -- x1 x2 x1 x2 )
        PLACE
P_2DUP: NEED 2
        PUSHT                   ; x2 goes to its place in memory, and stays in T too. So only x1 has to be copied: it is
        SUB #4                  ;   four bytes under DSP now, and goes to DSP, a byte at a time. (A is DSP)
        LML A
        LDA M+
        STA (DSP)
        INC DSP
        SUB #4
        LML A
        LDA M+
        STA (DSP)
        INC DSP
        JN  FULL
        NEXT
;: 2DROP ( x1 x2 -- )
        PLACE
P_2DROP: NEED 2
        LDA #-2
        ADDS DSP
        POPT
        NEXT
;: PICK ( xu ... x0 u -- xu ... x0 xu )
        PLACE
P_PICK: NEED 1
        LDA TL                  ; its low half is 2 u + 1 bytes under DSP
        ADD A
        STA WL
        LDA DSP
        SUB WL
        SUB #1
        STA ZP
        LML ZP
        LDA M+
        STA TL
        LDA ZP
        SUB #1
        LML A
        LDA M+
        STA TH
        NEXT
;: DEPTH ( -- n )
        PLACE
P_DEPTH: PUSHT
        SUB #STACK+2            ; (A is DSP, one cell more than it was)
        STC TH,#0
        JNC DEPTH1
        STC TH,#$FF
DEPTH1: ADD #0
        SHR A
        STA TL
        NEXT
; ---- The data stack is so many bytes above its start. For ABORT, and after a mistake
;: _RSP0 ( -- )
        PLACE
P_RSP0: LDM RSP
        STI #0
        LDM HND
        STI #0
        NEXT
;: _DSP! ( n -- )
        PLACE
P_DSPSTORE: LDA TL
        ADD #STACK
        STA DSP
        NEXT

; ============================================================
;  Memory. A cell has its low byte first
; ============================================================
;: @ ( addr -- x )
        PLACE
P_FETCH: NEED 1
        LDA TL+
        LMPA
        STA WL
        INC TL
        JZ  FET2
FET1:   LMPA
        STA TH
        LDA WL
        STA TL
        NEXT
        LOOSE
FET2:   INC TH
        LDA TL+
        JMP FET1
;: C@ ( addr -- char )
        PLACE
P_CFETCH: NEED 1
        LDA TL+
        LMPA
        STA TL
        STC TH,#0
        NEXT
;: ! ( x addr -- )
        PLACE
P_STORE: NEED 2
        POPTO WL,WH
        CALL PUTW
        POPT
        NEXT
;: 2! ( x1 x2 addr -- )
        PLACE
P_2STORE: NEED 3               ; x2 goes there, and x1 behind it
        POPTO WL,WH
        CALL PUTW
        INC TL
        JNZ P_STORE
        INC TH
        JMP P_STORE
;: 2@ ( addr -- x1 x2 )
        PLACE
P_2FETCH: NEED 1
        LDA TL                  ; x1, which is the second in memory, goes on the stack in memory. X = where it is
        ADD #2
        STA XL
        LDA TH
        ADC #0
        STA XH
        LDA XL+
        LMPA
        STA WL
        INC XL
        JNZ TWOF1
        INC XH
TWOF1:  LDA XL+
        LMPA                    ; the high half comes first on the stack
        STA (DSP)
        INC DSP
        LDA WL
        STA (DSP)
        INC DSP
        JN  FULL
        JMP P_FETCH             ; and x2 is what T points at
; ---- W goes to the cell that T points at. T is moved on by one
        LOOSE
PUTW:   LDA TH
        LML TL,#>SCR
        STA M+
        LDA WL
        LML TL,#>SCR
        LMH M+
        STA M+
        INC TL
        JNZ PUTW1
        INC TH
PUTW1:  LDA TH
        LML TL,#>SCR
        STA M+
        LDA WH
        LML TL,#>SCR
        LMH M+
        STA M+
        RET PUTW
;: C! ( char addr -- )
        PLACE
P_CSTORE: NEED 2
        LDA TH
        LML TL,#>SCR
        STA M+
        POP DSP
        LML TL,#>SCR
        LMH M+
        STA M+
        DEC DSP
        POPT
        NEXT
;: +! ( n addr -- )
        PLACE
P_PSTORE: NEED 2
        LDA TL+                 ; W = the cell + n
        LMPA
        STA WL
        LDA TL+
        LMP
        INM
        LDA M+
        STA WH
        POP DSP
        ADDS WL
        POP DSP
        ADCS WH
        CALL PUTW
        POPT
        NEXT
;: COUNT ( addr -- addr+1 char )
        PLACE
P_COUNT: NEED 1
        LDA TL+
        LMPA
        STA C
        INC TL
        JNZ COUNT1
        INC TH
COUNT1: PUSHT
        LDA C
        STA TL
        STC TH,#0
        NEXT
; ---- X = the address on the data stack, W = the address under it, and T is how many. A = 0 if that is none
        LOOSE
THREE:  POPTO XL,XH
        POPTO WL,WH
        LDA TL
        OR  TH
        RET THREE
; ---- C goes to X, and X moves on
        LOOSE
PUTX:   LDA XH
        LML XL,#>SCR
        STA M+
        LDA C
        LML XL,#>SCR
        LMH M+
        STA M+
        INC XL
        JNZ PUTX1
        INC XH
PUTX1:  RET PUTX
; ---- One less in T. A = 0: none are left
        LOOSE
LESST:  LDA TL
        JNZ LESST1
        DEC TH
LESST1: DEC TL
        OR  TH
        RET LESST
;: FILL ( addr u char -- )
        PLACE
P_FILL: NEED 3
        LDA TL
        STA C
        POPT                    ; T = how many
        POPTO XL,XH
        LDA TL
        OR  TH
        JZ  P_DROP
FILL1:  CALL PUTX
        CALL LESST
        JNZ FILL1
        JMP P_DROP
;: CMOVE ( from to u -- )
        PLACE
P_CMOVE: NEED 3
        CALL THREE
        JZ  P_DROP
CMOVE1: LDA WL+
        LMPA
        STA C
        INC WL
        JNZ CMOVE2
        INC WH
CMOVE2: CALL PUTX
        CALL LESST
        JNZ CMOVE1
        JMP P_DROP
;: CMOVE> ( from to u -- )
        PLACE
P_CMOVEUP: NEED 3
        CALL THREE
        JZ  P_DROP
        LDA TL                  ; both start at their ends
        ADDS WL
        LDA TH
        ADCS WH
        LDA TL
        ADDS XL
        LDA TH
        ADCS XH
CMUP1:  LDA WL
        JNZ CMUP2
        DEC WH
CMUP2:  DEC WL
        LDA XL
        JNZ CMUP3
        DEC XH
CMUP3:  DEC XL
        LDA WL+
        LMPA
        STA C
        CALL PUTX               ; (X is one too far then)
        LDA XL
        JNZ CMUP4
        DEC XH
CMUP4:  DEC XL
        CALL LESST
        JNZ CMUP1
        JMP P_DROP
; ---- How many characters are there before the first char? u1 if there is none
;: _SCAN ( addr u1 char -- u2 )
        PLACE
P_SCAN: NEED 3
        LDA TL
        STA J
        POPTO WL,WH
        POPTO XL,XH
        STC TL,#0
        STC TH,#0
SCAN1:  LDA WL
        OR  WH
        JZ  SCAN4
        LDA XL+
        LMPA
        XOR J
        JZ  SCAN4
        INC TL
        JNZ SCAN2
        INC TH
SCAN2:  INC XL
        JNZ SCAN3
        INC XH
SCAN3:  LDA WL
        JNZ SCAN5
        DEC WH
SCAN5:  DEC WL
        JMP SCAN1
SCAN4:  NEXT
; ---- Compare T characters at two addresses: -1, 0 or 1
;: _COMP ( addr1 addr2 u -- n )
        PLACE
P_COMP: NEED 3
        CALL THREE
        JZ  COMP3
COMP1:  LDA XL+
        LMPA
        STA C
        LDA WL+
        LMPA
        SUB C
        JC  COMP4
        JNZ COMP5
        INC XL
        JNZ COMP2
        INC XH
COMP2:  INC WL
        JNZ COMP2A
        INC WH
COMP2A: CALL LESST
        JNZ COMP1
COMP3:  FLAG 0
        NEXT
COMP4:  FLAG $FF
        NEXT
COMP5:  STC TL,#1
        STC TH,#0
        NEXT

; ============================================================
;  Sums, bits and comparing
; ============================================================
;: + ( n1 n2 -- n3 )
        PLACE
P_ADD:  NEED 2
        POP DSP
        ADDS TL
        POP DSP
        ADCS TH
        NEXT
;: - ( n1 n2 -- n3 )
        PLACE
P_SUB:  NEED 2
        POP DSP
        SUBS TL
        POP DSP
        SBBS TH
        NEXT
;: AND ( x1 x2 -- x3 )
        PLACE
P_AND:  NEED 2
        POP DSP
        AND TL
        STA TL
        POP DSP
        AND TH
        STA TH
        NEXT
;: OR ( x1 x2 -- x3 )
        PLACE
P_OR:   NEED 2
        POP DSP
        ORS TL
        POP DSP
        ORS TH
        NEXT
;: XOR ( x1 x2 -- x3 )
        PLACE
P_XOR:  NEED 2
        POP DSP
        XORS TL
        POP DSP
        XORS TH
        NEXT
;: INVERT ( x1 -- x2 )
        PLACE
P_INVERT: NEED 1
        LDA #$FF
        XORS TL
        LDA #$FF
        XORS TH
        NEXT
        LOOSE
NEGT:   LDA #0                  ; T = 0 - T
        SUBS TL
        LDA #0
        SBBS TH
        RET NEGT
;: NEGATE ( n1 -- n2 )
        PLACE
P_NEGATE: NEED 1
        CALL NEGT
        NEXT
;: ABS ( n -- u )
        PLACE
P_ABS:  NEED 1
        LDA TH
        JN  P_NEGATE
        NEXT
;: 1+ ( n1 -- n2 )
        PLACE
P_1PLUS: NEED 1
        INC TL
        JNZ ONEP1
        INC TH
ONEP1:  NEXT
;: 1- ( n1 -- n2 )
        PLACE
P_1MINUS: NEED 1
        LDA TL
        JNZ ONEM1
        DEC TH
ONEM1:  DEC TL
        NEXT
;: 2+ ( n1 -- n2 )
        PLACE
P_2PLUS: NEED 1
        LDA #2
        ADDS TL
        JNC TWOP1
        INC TH
TWOP1:  NEXT
;: 2* ( x1 -- x2 )
        PLACE
P_2MUL: NEED 1
        LDA TL
        ADDS TL
        LDA TH
        ADCS TH
        NEXT
;: 2/ ( x1 -- x2 )
        PLACE
P_2DIV: NEED 1
        LDA TH                  ; the carry = the sign, which goes in at the top
        ADD A
        LDA TH
        SHR A
        STA TH
        LDA TL
        SHR A
        STA TL
        NEXT
;: LSHIFT ( x1 u -- x2 )
        PLACE
P_LSHIFT: NEED 2
        CALL SHIFTS
        JZ  LSH2
LSH1:   LDA TL
        ADDS TL
        LDA TH
        ADCS TH
        DEC C
        JNZ LSH1
LSH2:   NEXT
        LOOSE
SHIFTS: LDA TL                  ; C = how many, 16 at the most, and T = what
        STA C
        LDA TH
        JNZ SHIFT1
        LDA C
        SUB #16
        JC  SHIFT2
SHIFT1: LDM C
        STI #16
SHIFT2: POPT
        LDA C
        RET SHIFTS
;: RSHIFT ( x1 u -- x2 )
        PLACE
P_RSHIFT: NEED 2
        CALL SHIFTS
        JZ  LSH2
RSH1:   LDA TH
        ADD #0
        SHR A
        STA TH
        LDA TL
        SHR A
        STA TL
        DEC C
        JNZ RSH1
        NEXT
; ---- Comparing. YES and NO are where every comparison ends that does not jump
        LOOSE
YES:    FLAG $FF
        NEXT
        LOOSE
NO:     FLAG 0
        NEXT
;: = ( x1 x2 -- flag )
        PLACE
P_EQ:   NEED 2
        POPTO WL,WH
        LDA TL
        XOR WL
        JNZ NO
        LDA TH
        XOR WH
        JNZ NO
        JMP YES
;: <> ( x1 x2 -- flag )
        PLACE
P_NE:   NEED 2
        POPTO WL,WH
        LDA TL
        XOR WL
        JNZ YES
        LDA TH
        XOR WH
        JNZ YES
        JMP NO
;: 0= ( x -- flag )
        PLACE
P_0EQ:  NEED 1
        LDA TL+
        OR  M+
        JZ  YES
        FLAG 0
        NEXT
;: 0<> ( x -- flag )
        PLACE
P_0NE:  NEED 1
        LDA TL+
        OR  M+
        JZ  P_0NE1
        FLAG $FF
P_0NE1: NEXT
;: 0< ( n -- flag )
        PLACE
P_0LT:  NEED 1
        LDA TH
        JNN NO
        FLAG $FF
        NEXT
;: 0> ( n -- flag )
        PLACE
P_0GT:  NEED 1
        LDA TH
        JN  NO
        OR  TL
        JZ  NO
        JMP YES
; ---- The carry is on if x1 < x2. With the top bit of both turned round it is a comparison without signs
        LOOSE
LESS:   LDA TH
        XOR #$80
        STA TH
        POPTO WL,WH
        XOR #$80
        STA WH
LESS1:  LDA WL
        SUB TL
        LDA WH
        SBB TH
        RET LESS
;: < ( n1 n2 -- flag )
        PLACE
P_LT:   NEED 2
        CALL LESS
        JC  YES
        JMP NO
;: > ( n1 n2 -- flag )
        PLACE
P_GT:   NEED 2
        CALL LESS
        JC  NO                  ; n1 is less. If it is not, then either they are the same or it is more
        LDA TL
        XOR WL
        JNZ YES
        LDA TH
        XOR WH
        JNZ YES
        JMP NO
;: U< ( u1 u2 -- flag )
        PLACE
P_ULT:  NEED 2
        POPTO WL,WH
        CALL LESS/LESS1
        JC  YES
        JMP NO
;: U> ( u1 u2 -- flag )
        PLACE
P_UGT:  NEED 2
        POPTO WL,WH
        LDA TL
        SUB WL
        LDA TH
        SBB WH
        JC  YES
        JMP NO
;: MIN ( n1 n2 -- n3 )
        PLACE
P_MIN:  NEED 2
        CALL LESS
        JC  MIN1
MIN2:   LDA TH                  ; n2: only its sign has to be put back
        XOR #$80
        STA TH
        NEXT
MIN1:   LDA WL
        STA TL
        LDA WH
        XOR #$80
        STA TH
        NEXT
;: MAX ( n1 n2 -- n3 )
        PLACE
P_MAX:  NEED 2
        CALL LESS
        JC  MIN2
        JMP MIN1

; ============================================================
;  Multiplying and dividing
; ============================================================
; ---- * . X = the product, 16 bits of it. T's bits are taken from the bottom, and it is done when none are left
;: * ( n1 n2 -- n3 )
        PLACE
P_MUL:  NEED 2
        POPTO WL,WH
        STC XL,#0
        STC XH,#0
        LDA TH                  ; most numbers to multiply by are below 256: then there is only one byte to shift
        JZ  MUL4
MUL1:   LDA TH
        ADD #0                  ; (the carry off: SHR A puts it in at the top)
        SHR A
        STA TH
        LDA TL
        SHR A
        STA TL
        JNC MUL2
        LDA WL
        ADDS XL
        LDA WH
        ADCS XH
MUL2:   LDA WL
        ADDS WL
        LDA WH
        ADCS WH
        LDA TL+
        OR  M+
        JNZ MUL1
MUL3:   JMP XTOT
MUL4:   LDA TL
        JZ  MUL3
MUL5:   LDA TL
        ADD #0
        SHR A
        STA TL
        JNC MUL6
        LDA WL
        ADDS XL
        LDA WH
        ADCS XH
        LDA TL                  ; (the last bit that T has is a 1, so only here can it have become 0)
        JZ  MUL3
MUL6:   LDA WL
        ADDS WL
        LDA WH
        ADCS WH
        JMP MUL5
; ---- UM*: all 32 bits. X and W are one row of 32 bits. The number u1 starts in W, and the product comes in from the top: for
;      each bit that falls out at the bottom, T is added to X, and then all is shifted right
;: UM* ( u1 u2 -- ud )
        PLACE
P_UMSTAR: NEED 2
        POPTO WL,WH
        CALL UMUL
        LDA WH                  ; the low half goes under the high one
        STA (DSP)
        INC DSP
        LDA WL
        STA (DSP)
        INC DSP
        JMP XTOT
        LOOSE
UMUL:   STC XL,#0
        STC XH,#0
        STC C,#-16
        LDA WH
        ADD #0
        SHR A
        STA WH
        LDA WL
        SHR A
        STA WL
UMUL1:  JNC UMUL2
        LDA TL
        ADDS XL
        LDA TH
        ADCS XH
UMUL2:  LDA XH                  ; (no jump between here and the sum changes the carry: it goes in at the top)
        SHR A
        STA XH
        LDA XL
        SHR A
        STA XL
        LDA WH
        SHR A
        STA WH
        LDA WL
        SHR A
        STA WL
        INC C
        JNZ UMUL1
        RET UMUL
; ---- UM/MOD: X and W are the 32 bits, and T divides. 16 times: all of it a bit to the left, and if T fits into X take it out
;      and count that in the bit that came in
;: UM/MOD ( ud u1 -- u2 u3 )
        PLACE
P_UMMOD: NEED 3
        POPTO XL,XH
        POPTO WL,WH
        CALL UDIV
        LDA XH                  ; the remainder goes under the quotient
        STA (DSP)
        INC DSP
        LDA XL
        STA (DSP)
        INC DSP
        CALL WTOT
        NEXT
        LOOSE
UDIV:   LDA TL
        OR  TH
        JZ  BYZERO
        STC C,#-16
UDIV1:  LDA WL
        ADDS WL
        LDA WH
        ADCS WH
        LDA XL
        ADCS XL
        LDA XH
        ADCS XH
        JC  UDIV3               ; a 17th bit: it fits for sure
        LDA XL
        SUB TL
        STA RR
        LDA XH
        SBB TH
        JC  UDIV2
        STA XH
        LDA RR
        STA XL
        INC WL
UDIV2:  INC C
        JNZ UDIV1
        RET UDIV
UDIV3:  LDA XL
        SUB TL
        STA XL
        LDA XH
        SBB TH
        STA XH
        INC WL
        JMP UDIV2
; ---- W = W / T and X = what is left, without signs. If T is below 256 then so is what is left, at every turn: it is one
;      byte. W goes through a byte at a time, the high one first, and is not looked at if it is 0
        LOOSE
UDIV16: LDA TL
        OR  TH
        JZ  BYZERO
        STC XL,#0
        STC XH,#0
        LDA TH
        JNZ UDV5
        LDA WH
        JZ  UDV1
        LDA WL
        STA RR
        LDA WH
        STA WL
        CALL DIV8
        LDA WL
        STA WH
        LDA RR
        STA WL
UDV1:   CALL DIV8
        RET UDIV16
UDV5:   LDA WH                  ; T is 256 or more: the quotient is below 256, and W's high byte is less than T, so it
        STA XL                  ;   is left over whole
        STC WH,#0
        STC C,#-8
UDV6:   LDA WL
        ADDS WL
        LDA XL
        ADCS XL
        LDA XH
        ADCS XH
        LDA XL
        SUB TL
        STA RR
        LDA XH
        SBB TH
        JC  UDV7
        STA XH
        LDA RR
        STA XL
        INC WL
UDV7:   INC C
        JNZ UDV6
        RET UDIV16
        LOOSE
DIV8:   STC C,#-8               ; XL and then WL's eight bits, divided by TL
DIV81:  LDA WL
        ADDS WL
        LDA XL
        ADC A
        STA XL
        JC  DIV84
        SUB TL
        JC  DIV83
DIV82:  STA XL
        INC WL
DIV83:  INC C
        JNZ DIV81
        RET DIV8
DIV84:  SUB TL                  ; (the ninth bit is not in A, and need not be: what is left is below 256)
        JMP DIV82
; ---- With signs. The quotient is the next whole number below the true one, and what is left has the divisor's sign: -7 2
;      /MOD gives 1 and -4. That is Forth-83's way and gforth's
        LOOSE
DIVIDE: POPTO WL,WH
        STA SGN                 ; bit 7: the first number's sign
        LDA TH
        STA RQ                  ; bit 7: the divisor's
        JNN DIVS1
        CALL NEGT
DIVS1:  LDA SGN
        JNN DIVS2
        CALL NEGW
DIVS2:  CALL UDIV16
        CALL SIGNS
        RET DIVIDE
        LOOSE
NEGW:   LDA #0
        SUBS WL
        LDA #0
        SBBS WH
        RET NEGW
; ---- The signs, after a division without them. RQ and SGN say in bit 7 which the two numbers had, and T is the divisor
        LOOSE
SIGNS:  LDA SGN
        XOR RQ
        JNN DIVS4
        LDA XL                  ; the signs differ: the quotient is less than 0, and if there is something left it is one
        OR  XH                  ;   more to that side, and what is left is the rest of the divisor
        JZ  DIVS3
        INC WL
        JNZ DIVS5
        INC WH
DIVS5:  LDA TL
        SUB XL
        STA XL
        LDA TH
        SBB XH
        STA XH
DIVS3:  CALL NEGW
DIVS4:  LDA RQ
        JNN DIVS6
        LDA #0
        SUBS XL
        LDA #0
        SBBS XH
DIVS6:  RET SIGNS
; ---- */ multiplies and divides in one go, with 32 bits in between. Programs that have no decimal numbers live on it
        LOOSE
SCALE:  LDA TH
        STA RQ                  ; bit 7: the divisor's sign
        JNN SCALE1
        CALL NEGT
SCALE1: LDA TL
        STA SCAL
        LDA TH
        STA SCAL+1
        POPT
        STA SGN                 ; bit 7: the product's sign
        JNN SCALE2
        CALL NEGT
SCALE2: POPTO WL,WH
        JNN SCALE3
        CALL NEGW
        LDA SGN
        XOR #$80
        STA SGN
SCALE3: CALL UMUL
        LDA SCAL
        STA TL
        LDA SCAL+1
        STA TH
        CALL UDIV
        CALL SIGNS
        RET SCALE
;: */ ( n1 n2 n3 -- n4 )
        PLACE
P_SCALE: NEED 3
        CALL SCALE
        CALL WTOT
        NEXT
;: */MOD ( n1 n2 n3 -- n4 n5 )
        PLACE
P_SCALEMOD: NEED 3
        CALL SCALE,DIVMOD1
;: / ( n1 n2 -- n3 )
        PLACE
P_DIV:  NEED 2
        CALL DIVIDE
        CALL WTOT
        NEXT
;: MOD ( n1 n2 -- n3 )
        PLACE
P_MOD:  NEED 2
        CALL DIVIDE,XTOT
;: /MOD ( n1 n2 -- n3 n4 )
        PLACE
P_DIVMOD: NEED 2
        CALL DIVIDE
DIVMOD1:
        LDA XL
        STA TL
        LDA XH
        STA TH
        JMP PUSHW
; ---- 32 bits. The high half is on top. D+ adds the two low halves first, which are 2 and 6 bytes under T
;: D+ ( d1 d2 -- d3 )
        PLACE
P_DPLUS: NEED 4
        POPTO WL,WH             ; d2's low half
        POPTO XL,XH             ; d1's high half
        POP DSP
        ADDS WL
        POP DSP
        ADCS WH
        LDA XL
        ADCS TL
        LDA XH
        ADCS TH
PUSHWU: LDA WH                  ; W goes under T
        STA (DSP)
        INC DSP
        LDA WL
        STA (DSP)
        INC DSP
        NEXT
;: DNEGATE ( d1 -- d2 )
        PLACE
P_DNEGATE: NEED 2
        POPTO WL,WH
        LDA #0
        SUBS WL
        LDA #0
        SBBS WH
        LDA #0
        SBBS TL
        LDA #0
        SBBS TH
        JMP PUSHWU
;: S>D ( n -- d )
        PLACE
P_STOD: NEED 1
        PUSHT
        LDA TH
        JN  YES
        JMP NO
; ---- What # needs: ud1 divided by BASE, and what is left
;: _UDBASE ( ud1 -- ud2 u )
        PLACE
P_UDBASE: NEED 2
        LDA TL                  ; N = ud1, its high half in N2 and N3
        STA N2
        LDA TH
        STA N3
        POPTO N0,N1
        STC C,#0                ; what is left so far
        LDM ZP
        STI #N3                 ; a byte at a time, from the top. Those that are 0 before the first that is not are done
UDB1:   LML ZP
        LDA M+
        OR  C
        JZ  UDB5
        LML ZP
        LDA M+
        STA WL
        STC J,#-8
UDB2:   LDA WL
        ADDS WL
        LDA C
        ADC A
        STA C
        JC  UDB4
        SUB BASE
        JC  UDB3
UDB4A:  STA C
        INC WL
UDB3:   INC J
        JNZ UDB2
        LDA WL
        STA (ZP)
UDB5:   DEC ZP
        XOR #N0-1
        JNZ UDB1
        LDA N1
        STA (DSP)
        INC DSP
        LDA N0
        STA (DSP)
        INC DSP
        LDA N2
        STA TL
        LDA N3
        STA TH
        PUSHT
        LDA C
        STA TL
        STC TH,#0
        NEXT
        LOOSE
UDB4:   SUB BASE
        JMP UDB4A
; ---- >NUMBER. X walks the text, T counts what is left, and N is the number. A digit: N x BASE + the digit. The product is
;      made as * does it: BASE's bits from the bottom, and A is N, 2 N, 4 N ...
;: >NUMBER ( ud1 addr1 u1 -- ud2 addr2 u2 )
        PLACE
P_TONUMBER: NEED 4
        POPTO XL,XH
        POPTO N2,N3
        POPTO N0,N1
TON1:   LDA TL
        OR  TH
        JZ  TON9
        LDA XL+
        LMPA
        SUB #'0'
        JC  TON9
        SUB #10
        JNC TON2
        ADD #10                 ; 0 to 9
        JMP TON3
TON2:   SUB #7                  ; between 9 and A there are 7 others
        JC  TON9
        SUB #26
        JC  TON2A               ; a capital
        SUB #6                  ; and between Z and a there are 6
        JC  TON9
        SUB #26
        JNC TON9
TON2A:  ADD #36
TON3:   STA C
        SUB BASE
        JNC TON9                ; not a digit in this base
        LDA N0
        STA A0
        LDA N1
        STA A1
        LDA N2
        STA A2
        LDA N3
        STA A3
        LDA C
        STA N0
        LDM N1
        STI #0
        STI #0
        STI #0
        LDA BASE
TON4:   ADD #0
        SHR A
        STA C
        JNC TON5
        LDA A0
        ADDS N0
        LDA A1
        ADCS N1
        LDA A2
        ADCS N2
        LDA A3
        ADCS N3
        LDA C
        JZ  TON6
TON5:   LDA A0
        ADDS A0
        LDA A1
        ADCS A1
        LDA A2
        ADCS A2
        LDA A3
        ADCS A3
        LDA C
        JMP TON4
TON6:   INC XL
        JNZ TON7
        INC XH
TON7:   CALL LESST,TON1
TON9:   LDA N1
        PUSH DSP
        LDA N0
        PUSH DSP
        LDA N3
        PUSH DSP
        LDA N2
        PUSH DSP
        LDA XH
        PUSH DSP
        LDA XL
        PUSH DSP
        NEXT

; ============================================================
;  The terminal
; ============================================================
; ---- Has a key come? Then it goes into the ring, if that is not full. Ctrl-C empties the ring and is noted. A and
;      MAR are used, and nothing else: the card's routines call this at every byte
        LOOSE
POLL:   LDA LSR
        SHR A
        JNC POLL2
        LDA KIN
        ADD #1
        XOR KOUT
        JZ  POLL2               ; full: the key stays in the UART, which tells the terminal to stop
        LDA RBR
        STA KCH
        XOR #3
        JZ  POLL1
        LDA KCH
        LML KIN,#>KEYS
        STA M+
        INC KIN
        RET POLL
POLL1:  LDM BRKF
        STI #1
        LDA KIN
        STA KOUT
POLL2:  RET POLL
; ---- Send C
        LOOSE
SEND:   CALL POLL
EMIT0:  LDA LSR
        AND #$20
        JZ  SEND
        LDA C
        STA RBR
        LDA BRKF
        JNZ BREAK
        RET SEND
;: EMIT ( char -- )
        PLACE
P_EMIT: NEED 1
        LDA TL
        STA C
        CALL SEND,P_DROP
;: TYPE ( addr u -- )
        PLACE
P_TYPE: NEED 2
        POPTO XL,XH
TYPE1:  LDA TL
        OR  TH
        JZ  P_DROP
        LDA XL+
        LMPA
        STA C
        CALL SEND
        INC XL
        JNZ TYPE2
        INC XH
TYPE2:  CALL LESST,TYPE1
;: KEY? ( -- flag )
        PLACE
P_KEYQ: PUSHT
        CALL POLL
        LDA BRKF
        JNZ BREAK
        LDA KIN
        XOR KOUT
        JZ  NO
        JMP YES
;: KEY ( -- char )
        PLACE
P_KEY:  PUSHT
KEY1:   INC TICK                ; how often it looks before a key comes is as good as a die: see TICKS
        JNZ KEY2
        INC TICK+1
KEY2:   CALL POLL
        LDA BRKF
        JNZ BREAK
KEYWAIT: LDA KIN
        XOR KOUT
        JZ  KEY1
        LML KOUT,#>KEYS
        LDA M+
        STA TL
        STC TH,#0
        INC KOUT
        NEXT
; ---- A millisecond is 7,373 steps: 237 looks at the keyboard, of 31 steps each, and 34 around them. tools/test_forth.py measures
;      it. (The loop lies across the end of a page of the ROM now, and there JNZ is a step longer. If it does not any more, after a
;      change somewhere else, a look is 30 steps, and 245 is right)
MSLOOP  = 237
;: MS ( u -- )
        PLACE
P_MS:   NEED 1
MS1:    LDA TL
        OR  TH
        JZ  P_DROP
        STC C,#256-MSLOOP
MS2:    CALL POLL
        LDA BRKF
        JNZ BREAK
        LDA #0                  ; only to pass two steps: without them it would take more turns than a byte can count
        INC C
        JNZ MS2
        CALL LESST,MS1

; ============================================================
;  Reading the text, and the dictionary
;
;  A word in the dictionary:  its length and flags, its word list, a link to the word before it in its thread
;  (2 bytes, low half first), its name in capitals, and then its row. For a basic word, and for one that SYNONYM made, the flag
;  ALIAS is on, and in place of the row there are 2 bytes: the execution token.
; ============================================================
IMMED   = $80           ; the flags: it runs while a word is being made
CONLY   = $40           ;   it can't be used outside one
ALIAS   = $20

; ---- X = where the text goes on, and R = less than 0 by as many characters as are left
        LOOSE
SRCX:   LDA SRCA
        ADD INP
        STA XL
        LDA SRCA+1
        ADC INP+1
        STA XH
        LDA INP
        SUB SRCN
        STA RR
        LDA INP+1
        SBB SRCN+1
        STA RQ
        RET SRCX
; ---- The next character, in A and C. The carry is on if there is none
        LOOSE
GETC:   LDA RR
        OR  RQ
        JZ  GETC3
        LDA XL+
        LMPA
        STA C
        INC XL
        JNZ GETC1
        INC XH
GETC1:  INC RR
        JNZ GETC2
        INC RQ
GETC2:  LDA C
        ADD #0
        RET GETC
GETC3:  SUB #1
        RET GETC
;: PARSE-NAME ( "name" -- addr u )
        PLACE
P_PARSENAME: PUSHT
        CALL SRCX
PN1:    CALL GETC               ; skip what is not above a blank
        JC  PN5
        SUB #33
        JC  PN1
        LDA XL                  ; it starts one back
        SUB #1
        STA LWA
        LDA XH
        SBB #0
        STA LWA+1
        STC J,#32
        JMP PRS1
PN5:    LDA XL
        STA LWA
        LDA XH
        STA LWA+1
        JMP PRS3
;: PARSE ( char "ccc<char>" -- addr u )
        PLACE
P_PARSE: NEED 1
        LDA TL
        STA J
        CALL SRCX
        LDA XL
        STA LWA
        LDA XH
        STA LWA+1
; ---- From LWA up to the character J, or the end. A blank stands for all that is not above it
PRS1:   CALL GETC
        JC  PRS3
        XOR J
        JZ  PRS2
        LDA J
        XOR #32
        JNZ PRS1
        LDA C
        SUB #33
        JNC PRS1
PRS2:   LDA #1                  ; the character that ended it is read, and is not part of it
        JMP PRS4
PRS3:   LDA #0
PRS4:   STA C
        LDA RR                  ; >IN = the length + R
        ADD SRCN
        STA INP
        LDA RQ
        ADC SRCN+1
        STA INP+1
        LDA LWA
        STA TL
        LDA LWA+1
        STA TH
        PUSHT
        LDA XL                  ; how long: X - C - where it started
        SUB C
        STA XL
        LDA XH
        SBB #0
        STA XH
        LDA XL
        SUB LWA
        STA TL
        STA LWN
        LDA XH
        SBB LWA+1
        STA TH
        STA LWN+1
        NEXT
; ---- The name of T characters at X goes to NB in capitals, 31 at the most. H = its hash
        LOOSE
LOADNB: LDA TL
        STA LEN
        LDA TH
        JNZ LNB1
        LDA LEN
        SUB #32
        JC  LNB2
LNB1:   LDM LEN
        STI #31
LNB2:   LML #<NB,#>NB
        LDA LEN
        STA M+
        STA J
        LDM ZP
        STI #<NB+1
        LDM H
        STI #0
LNB3:   LDA J
        JZ  LNB6
        LDA XL+
        LMPA
        STA C
        SUB #'a'
        JC  LNB4
        SUB #26
        JNC LNB4
        ADD #'Z'+1              ; a small letter: 32 less
        STA C
LNB4:   LDA C
        LML ZP,#>NB
        STA M+
        LDA H
        ADD A
        ADC C
        STA H
        INC ZP
        INC XL
        JNZ LNB5
        INC XH
LNB5:   DEC J
        JMP LNB3
LNB6:   RET LOADNB
; ---- Look for the name in NB in word list WID. X = where the word starts, or XH = 0. A = XH
        LOOSE
LOOKUP: LDA H                   ; the thread: 128 of them, 2 bytes each
        XOR WID
        ADD A
        STA RQ
        LML RQ,#>THREADS
        LDA M+
        STA XL
        LML RQ,#>THREADS
        INM
        LDA M+
        STA XH
LKP1:   LDA XH
        JZ  LKP9
        LDA XL+
        LMPA
        AND #31
        XOR LEN
        JNZ LKP5
        LDA XL+
        LMP
        INM
        LDA M+
        XOR WID
        JNZ LKP5
        LDA XL                  ; W = its name
        ADD #4
        STA WL
        LDA XH
        ADC #0
        STA WH
        LDM ZP
        STI #<NB+1
        LDA LEN
        STA J
LKP2:   LDA WL+
        LMPA
        STA C
        LML ZP,#>NB
        LDA M+
        XOR C
        JNZ LKP5
        INC WL
        JNZ LKP3
        INC WH
LKP3:   INC ZP
        DEC J
        JNZ LKP2
        LDA XH
LKP9:   RET LOOKUP
LKP5:   LDA XL+                 ; on to the word before it in the thread
        LMP
        INM
        INM
        LDA M+
        STA C
        LDA XL+
        LMP
        INM
        INM
        INM
        LDA M+
        STA XH
        LDA C
        STA XL
        JMP LKP1
; ---- Look for a name in one word list. nt, the "name token", is where the word starts in the dictionary
;: _LOOKUP ( addr u wid -- nt | 0 )
        PLACE
P_LOOKUP: NEED 3
        LDA TL
        STA WID
        POPT
        POPTO XL,XH
        CALL LOADNB
        CALL LOOKUP
        JZ  NO
        JMP XTOT
; ---- Look through all the word lists of the search order. KVARS has how many there are, and then their numbers, the first
;      to look in first
ORDER   = KVARS
;: FIND-NAME ( addr u -- nt | 0 )
        PLACE
P_FINDNAME: NEED 2
        POPTO XL,XH
        CALL LOADNB
        STC SGN,#<ORDER+1
        LML #<ORDER,#>ORDER
        LDA M+
        STA RR
FNM1:   LDA RR
        JZ  NO
        LML SGN,#>ORDER
        LDA M+
        STA WID
        CALL LOOKUP
        JNZ XTOT
        INC SGN
        DEC RR
        JMP FNM1
; ---- A word's execution token, and its first byte, which has the flags
;: _NT>XT ( nt -- xt flags )
        PLACE
P_NTTOXT: NEED 1
        LDA TL+
        LMPA
        STA C
        AND #31
        ADD #4
        ADDS TL
        JNC NTX1
        INC TH
NTX1:   LDA C
        AND #ALIAS
        JZ  NTX2
        LDA TL+
        LMPA
        STA WL
        LDA TL+
        LMP
        INM
        LDA M+
        STA WH
        CALL WTOT
NTX2:   PUSHT
        LDA C
        STA TL
        STC TH,#0
        NEXT
; ---- A goes to HERE, and HERE moves on
        LOOSE
PUTD:   STA C
        LDA DPH
        LML DPL,#>SCR
        STA M+
        LDA C
        LML DPL,#>SCR
        LMH M+
        STA M+
        INC DPL
        JNZ PUTD1
        INC DPH
PUTD1:  RET PUTD
; ---- Start a word whose name is in NB, with the flags in SGN, in word list CUR. It can't be found before REVEAL
        LOOSE
HEAD:   LDA DPL
        STA NT
        LDA DPH
        STA NTH
        LDA LEN
        OR  SGN
        CALL PUTD
        LDA CUR
        CALL PUTD
        LDA H
        XOR CUR
        ADD A
        STA THX
        LML THX,#>THREADS
        LDA M+
        CALL PUTD
        LML THX,#>THREADS
        INM
        LDA M+
        CALL PUTD
        LDM ZP
        STI #<NB+1
HEAD1:  LML ZP,#>NB
        LDA M+
        CALL PUTD
        INC ZP
        DEC LEN
        JNZ HEAD1
        RET HEAD
        LOOSE
REVEAL: LDA NTH                 ; now it is the newest of its thread
        JZ  REV1
        LML THX,#>THREADS
        LDA NT                  ; (LDA moves MAR)
        LML THX,#>THREADS
        STA M+
        LDA NTH
        LML THX,#>THREADS
        INM
        STA M+
        LDM NTH
        STI #0
REV1:   RET REVEAL
;: _HEADER ( addr u -- )
        PLACE
P_HEADER: NEED 2
        POPTO XL,XH
        CALL LOADNB
        STC SGN,#0
        CALL HEAD
        LDA DPL
        STA LXT
        LDA DPH
        STA LXT+1
        JMP P_DROP
;: _REVEAL ( -- )
        PLACE
P_REVEAL: CALL REVEAL
        NEXT
;: HERE ( -- addr )
        PLACE
P_HERE: PUSHT
        LDA DPL
        STA TL
        LDA DPH
        STA TH
        NEXT
;: , ( x -- )
        PLACE
P_COMMA: NEED 1
        LDA TL
        CALL PUTD
        LDA TH
        CALL PUTD,P_DROP
;: C, ( char -- )
        PLACE
P_CCOMMA: NEED 1
        LDA TL
        CALL PUTD,P_DROP

; ============================================================
;  CATCH and THROW, as far as they need machine code. kernel.fs has the rest:
;       : CATCH  _IN>R _TRY EXECUTE _UNTRY _REFIB ;
; ============================================================
;: _TRY ( -- )
        PLACE
P_TRY:  PUSHR LL,LH
        PUSHR IL,IH
        PUSHR IPL,IPH
        PUSHR DSP,HND
        LDA RSP
        STA HND
        NEXT
;: _UNTRY ( -- 0 )
        PLACE
P_UNTRY: LDA HND                ; nothing was thrown. The things are dropped, and the text is where it is
        SUB #1
        STA RSP
        LML RSP,#RH
        LDA M+
        STA HND
        LDA #-11
        ADDS RSP
        JMP P_0
; ---- Go back to the last CATCH. T is what is thrown
;: _THROW ( n -- )
        PLACE
P_THROW: LDA HND
        STA RSP
        POPR DSP,HND
        POPR IPL,IPH
        POPR IL,IH
        POPR LL,LH
        CALL RIN
        NEXTN 3                 ; (after _UNTRY)

; ============================================================
;  The card. kernel.fs knows what a file is. Here are only a sector, read or written at any address, and the
;  directory. X walks through the bytes
; ============================================================
        MACRO SDGET             ; the next byte to write
        LDA XL+
        LMPA
        STA SDT
        INC XL
        JNZ \1A
        INC XH
\1A:    LDA SDT
        JMP \1
        ENDM
        MACRO SDPUT             ; a byte that was read
        LDA SDT
        STA C
        CALL PUTX
        ENDM
        MACRO SDSTEP
        ENDM
        MACRO SDPTR
        ENDM
        MACRO SDDPTR            ; a sector of the directory goes to SDBUF
        STC XL,#<SDBUF
        STC XH,#>SDBUF
        ENDM
        INCLUDE ../../shared/folders.asm
        MACRO SDFOLDER          ; (FTH, and TXT while _HELP works)
        LDA SDFLD
        STA C2
        ENDM
        INCLUDE ../../shared/sd.asm
; ---- What can be wrong. The basic word that was running ends here, and its answer is the number of the mistake
        LOOSE
SDNC:   LDA #1                  ; -257: no card
        JMP SDBAD
        LOOSE
SDOLD:  LDA #2
        JMP SDBAD
        LOOSE
SDFAIL: LDA #3
        JMP SDBAD
        LOOSE
SDNOT:  LDA #4
SDBAD:  XOR #$FF                ; (-n - 256 is $FE and 256 - n)
        ADD #1
        STA TL
        LDA SDFLD               ; _HELP only looks for the card: nobody has asked for it, so nothing is wrong
        XOR #F_TXT
        JZ  STNONE
        STC TH,#$FE
        NEXT
; ---- The page that says how this works, if the card has its text and Esc is the first key: see start.asm. again: not 0 if something
;      was shown, and has been wiped away. Then whoever calls this greets once more. (kernel.fs: _COLD and _WARM)
F_OWN   = F_FTH
        MACRO STNAME
        LML #0,#>SDNAME
        TEXT "FORTH.TXT\0"
        STC SDNB,#0
        ENDM
        MACRO STSEND
        CALL PUTCH
        ENDM
        MACRO STKEY             ; the ring's first key, for the card's routines may have put some there already. If it is empty, the UART's
STKEY1: LDA KIN
        XOR KOUT
        JNZ STKEY2
        LDA LSR
        SHR A
        JNC STKEY1
        LDA RBR
        JMP STKEY3
STKEY2: LML KOUT,#>KEYS
        LDA M+
        STA STN
        INC KOUT
        LDA STN
STKEY3:
        ENDM
        MACRO STBACK            ; in front of all that are in the ring
        DEC KOUT
        LDA STN
        LML KOUT,#>KEYS
        STA M+
        ENDM
        MACRO STTYPE            ; and behind them
        LML KIN,#>KEYS
        STA M+
        INC KIN
        ENDM
;: _HELP ( -- again )
        PLACE
P_HELP: PUSHT
        STC SDFLD,#F_TXT
        JMP START0
PUTCH:  STA C                   ; send A. (SEND looks for Ctrl-C, and there is no CATCH here that it could go back to)
PUTCH1: LDA LSR
        AND #$20
        JZ  PUTCH1
        LDA C
        STA RBR
        RET PUTCH
START0:
        INCLUDE ../../shared/start.asm
STOVER: JMP NO
STAGAIN:
        STC BRKF,#0             ; (a Ctrl-C that came while the card worked is over too)
        JMP YES
; ---- Read or write a sector. "slot" is the file's number, and "sector" which of its own. rw: 0 to read, 7 to write
;: _SECTOR ( addr sector slot rw -- ior )
        PLACE
P_SECTOR: NEED 4
        LDA TL
        STA SDW
        POPT
        LDA TL
        STA C3
        POPT
        LDA TL
        STA C4
        POPTO XL,XH
        LDA SDW
        CALL SDIO,NO
; ---- Start the card, and look for the name at SDNAME. n = 0: that name. 12: the first entry that is free. flag: 0 found
;: _SDFIND ( n -- flag ior )
        PLACE
P_SDFIND: NEED 1
        LDA TL
        STA SDNB
        STC TL,#0
        STC TH,#0
        PUSHT
        CALL SDMNT
        CALL SDFND
        JZ  NO
        LDA #-2                 ; not there: the flag under T is 1
        ADDS DSP
        LDA #0
        PUSH DSP
        LDA #1
        PUSH DSP
        JMP NO
; ---- Write the directory's sector that is in SDBUF back to where it came from
;: _SDDIRW ( -- ior )
        PLACE
P_SDDIRW: PUSHT
        LDA #7
        CALL SDDIO,NO
; ---- Start the card, and be at the first entry. Then the next: 0 when there are no more
;: _SDFIRST ( -- ior )
        PLACE
P_SDFIRST: PUSHT
        CALL SDMNT,NO
;: _SDNEXT ( -- n )
        PLACE
P_SDNEXT: PUSHT
        CALL SDNXT
        STA TL
        STC TH,#0
        NEXT

; ---- As at power-on: only the ROM's words
;: COLD ( -- )
        PLACE
P_COLD: LDM MAGIC
        STI #0
        INCLUDE ../../shared/clean.asm
        JMP FRESH               ; (what is typed already stays: it is for the Forth that comes)

; ============================================================
;  Power on, and RESET
; ============================================================
POWERON:
        LDA #$83                ; UART: 115,200 baud, 8 bits, no parity. Always store to it by naming its cell
        STA LCR
        STA FCR                 ; $83 is right here too: FIFOs on, and flow control at 8 characters
        LDA #4                  ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        LDA #$03
        STA LCR
        LDA #$22                ; flow control on: the UART works RTS and minds CTS by itself
        STA MCR
        INCLUDE ../../shared/clean.asm  ; a clean screen
        LDM SDFLD
        STI #F_FTH
        LDM BRKF
        STI #0                  ; BRKF, KIN and KOUT: no keys
        STI #0
        STI #0
FRESH:  STC BK,#-16
        LDM DSP
        STI #STACK
        STI #0                  ; (RSP)
        LDM NTH
        STI #0
; ---- Is it a RESET, and is the dictionary still good? Then nothing is built again. MAGIC is put out until a line has been
;      typed and done: so if what is there stops the machine again, the second RESET starts from nothing
        LDA MAGIC
        XOR #$5A
        JNZ COLD
        LDA MAGIC+1
        XOR #$A5
        JNZ COLD
        LDM MAGIC
        STI #0
        LDM IPL
        STI #<X__WARM
        STI #>X__WARM
        LDA IPL+
        GO
COLD:   LDM STAMP
        STI #0
        STI #0
        LML #0,#>THREADS
        LDA #0
COLD1:  STI #0
        ADD #1
        JNZ COLD1
        LML #0,#>KVARS
COLD2:  STI #0
        ADD #1
        JNZ COLD2
        AT  IMAGE
        INCLUDE words.asm
; ---- The words are in RAM now, packed: a byte with the length of the name and the flags, the name, and then for a basic word
;      its one byte, and for any other the length of its row and the row. A word with no name is one of kernel.fs's own. Two
;      zeros are the end. They get their links, and go where they belong
        LDM DPL
        STI #<DICT
        STI #>DICT
        LDM CUR
        STI #1
        LDM N0
        STI #0
        LDM WL
        STI #<IMAGE
        STI #>IMAGE
UNP1:   CALL GETW
        STA SGN
        AND #31
        JZ  UNP3
        STA TL
        STC TH,#0
        LDA WL
        STA XL
        LDA WH
        STA XH
        CALL LOADNB
        LDA XL
        STA WL
        LDA XH
        STA WH
        LDA SGN
        AND #IMMED+CONLY+ALIAS
        STA SGN
        CALL HEAD
        CALL REVEAL
        LDA SGN
        AND #ALIAS
        JZ  UNP3
        CALL GETW
        CALL PUTD
        LDA #0
        CALL PUTD,UNP1
UNP3:   CALL GETW               ; a row
        STA J
        OR  SGN
        JZ  UNP5
        LDA DPL                 ; where it is goes into the table of rows. Those that kernel.fs calls are the first ones, and there
        LML N0,#>ROWL           ;   are less than 255 of them
        STA M+
        LDA DPH
        LML N0,#>ROWH
        STA M+
        INC N0
        JNZ UNP4
        DEC N0
UNP4:   CALL GETW
        CALL PUTD
        DEC J
        JNZ UNP4
        JMP UNP1
UNP5:   LDM IPL
        STI #<X__COLD
        STI #>X__COLD
        LDA IPL+
        GO
GETW:   LDA WL+                 ; the next byte at W
        LMPA
        STA C
        INC WL
        JNZ GETW1
        INC WH
GETW1:  LDA C
        ADDS STAMP              ; (A is the new sum, and goes into the high half too: so the order of the bytes counts)
        ADCS STAMP+1
        LDA C
        RET GETW
