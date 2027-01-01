; ============================================================
;  B8Script 1.0 for VMH11. Unchecked build.
;
;  How to read an operand:
;     #n      the next byte of the program. #-2 is the byte that adds as -2 does: $FE
;     #>name  the page of an address, and #<name its low byte
;     name    a cell in page $FE. (docs/cheat-sheet.md has every instruction, its bytes and steps)
;     name+   the same, for a register, one of the first 16 cells. MAR ends on the cell after it, and
;             the line after makes use of that. Without the + MAR stays on the cell, as far
;             as any line can tell: the assembler takes the register's shorter form
;             only where nothing uses MAR afterwards
;     M+      the RAM cell MAR points at; MAR then moves on by one
;     (name)  the cell in page $FE that this cell points at
;     A       the accumulator itself
;
;  LDM cell   point MAR at a cell
;  LML / LMH  load the low / high half of MAR (LML cell also clears the high half).
;             LML x,#p loads both: the low half from x, and the high one is p
;  LMP        load both from a pointer: the high half from the cell MAR is on, the low half
;             from A. So LDA TL+ and LMP point MAR where T points
;  LMPA       LMP, and then LDA M+: A = the byte that the pointer points at. It is one
;             instruction, a byte and a step less than the two
;  NXA IPL    the next character: IP goes up by 1, all 16 bits of it, and A = the byte there. MAR is
;             behind that byte then, and the carry stays as it was
;  STI #n     store a constant at M+. (The assembler makes a row of these one block
;             store, where the row has a 0 to end it, and LDM cell with STI one STC.
;             The bytes stored, MAR and A come out the same: docs/instruction-set.md.)
;  INM        move MAR on by one, leaving everything else alone
;  INC cell   the cell goes up by 1, and A = its new value. MAR ends on the cell after it, and
;             the carry stays as it was: to see whether it went round to 0, use JZ
;  DEC cell   the cell goes down by 1, and A = its new value, and so is MAR's low half:
;             MAR is then where the cell points, if that is in page $FE
;  POP cell   DEC cell, and then A = the byte there. The carry stays as it was
;  STA (cell) store A where the cell points, in page $FE. With INC cell after it, that is a push
;  ADDS cell  A = A + the cell, and the sum goes back into the cell as well. MAR is left
;             on the cell after it. So LDA #-2, ADDS RSP takes 2 from RSP. ADCS, SUBS,
;             SBBS, ORS and XORS do the same with their own sums. (After LDA #-n, ADDS the
;             carry is on when nothing was borrowed: the other way round from SUB.)
;  SHR A      A moves right by a bit. The carry goes in at the top, and gets the bit that fell out
;  Jcc label  a jump inside its own page is a byte and a step less than one to another page. The
;             assembler sees to that. JZ label= is always the long one
;  TWINS      not an instruction: a row of labels that do the same. A jump to the first goes
;             to the one that is in the jump's own page
;  LMPD       MAR = what a pointer says, as LMP does it, and then jump to the place that the byte there
;             names: both halves of a jump from one byte. Its low five bits are the page, and all of
;             it the low byte. MAR is behind that byte then
;  NXD IPL    NXA IPL and LMPD's jump in one, in 6 steps: the next character, and on at its place. If IP
;             has gone into its next page there was no step left for the jump, and it goes on with the
;             line behind it: once in 256 characters
;  PLACE $2B  not an instruction: what follows, up to its first jump away, stands at the place of the
;             character $2B, which is $0B2B. Each of the 256 has such a place, 32 bytes long. What does
;             not fit goes on somewhere else, and the assembler puts the jump in
;  LOOSE      not an instruction. Everything that is at no place is in pieces that are only ever jumped
;             to or called. The assembler puts them into what the places leave unused. The listing
;             shows where each piece went. LOOSE EACH says that any piece may stand anywhere
;  CALL X     call X: one instruction of 6 bytes. The address to come back to goes into
;             X's own two cells, and A is left alone.   CALL X,Y   call X, but have it
;             return to Y. (Which two cells those are, the assembler decides: see RETURNS)
;  RET X      go back to the address in X's two cells: one instruction of 2 bytes
;  A word in capitals that is none of these is a macro: they are just below.
;
;  How the interpreter keeps things, in short (docs/interpreter.md has the rest):
;   - IP points at the character being run, and is stepped BEFORE each fetch. So a
;     return address is kept as "one before where to go on": on the return stack,
;     in a word's cell and in an event's cell. { and } add and take off the one.
;   - T, the top of the data stack, is in two registers. The rest of the stack is in page $FE,
;     each cell with its high byte first, so that POP gives the low one first.
;   - The character is the address of its handler, so no handler is told which one it is: there is one
;     for each letter and each digit. MAR is on the character behind it. It ends with NEXT, written
;     out, the macro DONE, or with JMP NEXT if it is seldom run.
; ============================================================

; ---- page $FE: cells ----
; The first 16 cells are the registers: LDA, STA, INC and ADDS of one of them take one byte and
; a step less. The 16 that the programs use most have them, by a count over the speed runs and
; the games. The first eight have XOR, ADCS and STC too, which is what
; numbers want. The last eight have POP, STA (x) and LML, for pointers. The order counts: a
; pointer or a number has its halves side by side, and RSP comes just after DSP.
TL      = $00           ; T: the top of the data stack
TH      = $01
WL      = $02           ; W: the second operand
WH      = $03
PL      = $04           ; P: a product or a remainder
PH      = $05
CH      = $06           ; scratch: often a character
D       = $07           ; scratch: often a counter
DSP     = $08           ; data stack pointer: the next free byte, in the cells' page
RSP     = $09           ; return stack pointer: the next free byte, in page 7
IPL     = $0A           ; IP: the character being run
IPH     = $0B
KL      = $0C           ; K: where a skip started
KH      = $0D
BK      = $0E           ; counts up to the next look at the break key
XL      = $0F           ; X: a second pointer, for $ and for looking ahead. (XH just misses
XH      = $10           ;   being a register: it has to come after XL)
; ---- the rest are plain cells
SGN     = $11           ; signs, for /
SQ      = $12
HELD    = $13           ; a key that the break check read, kept for the next ?
HPL     = $14           ; the heap's top
HPH     = $15
VL      = $16           ; V: what UDIV divides by
VH      = $17
N       = $18           ; a counter
BP      = $19           ; where the last digit to print went
MSL     = $1A           ; milliseconds left in a wait
MSH     = $1B
LEN     = $1C           ; n~?: characters in the line so far
MAX     = $1D           ;      and the most it may hold
EV0     = $1E           ; the four events' cells: the body, or 0 in the high half
EV1     = $20
EV1H    = $21
EV2     = $22
EV2H    = $23
EV3     = $24
EV3H    = $25
OPN     = $26           ; checked: the closer a skip must end at, or 0 for either
ECODE   = $27           ; checked: an error's letter
; The ways back from the routines. The assembler shares these cells out: two routines that are
; never under way at the same time get the same pair. (The listing says here who has which.)
        RETURNS $28,$3F
STACK   = $40           ; $40 to $BF: the data stack, 64 cells, growing up. An error report has
                        ;   to print a stack that is one cell too full, with T put on top of it:
                        ;   that takes it up to $C3, so nothing else lives there
DIGITS  = $C4           ; $C4 to $C8: the digits of a number being printed
BUFEND  = $C9
SDFLD   = $CA           ; the folder of the card that sd.asm looks in: TXT at the start, and then ours (see start.asm)
                        ; $CB is free
EL      = $D6           ; checked: the place of an error
EH      = $D7
PEL     = $D8           ; checked: the first byte after the program's NUL
PEH     = $D9
MODE    = $E2           ; 0 = a program is running, 1 = the editor has the keyboard, 2 = a typed line
                        ;   is running, 3 = a utility is running, 4 = it is over: clear the letters
KEYC    = $E3           ; the key that ended the line
CUR     = $E8           ; the editor: where the cursor is in the line, counted from 0
ENL     = $E9           ;   the number of the line that Ctrl-E brought in, or 0
ENH     = $EA
UL      = $EB           ;   U: the program's NUL, which a utility's text comes after
UH      = $EC
KEEP    = $ED           ;   reset: 0 if this ROM's mark was still in RAM
ALL     = $EE           ;   not 0 while a whole line is being shown
; The card's cells. Most share the cells of things that only a running program uses: the
; events, the heap's top, V and a sign.
C0      = EV0           ; a command to the card: its first byte, four of argument (C3 and
C1      = EV0+1         ;   C4 are the low half of a sector's number), and its checksum
C2      = EV1
C3      = EV1H
C4      = EV2
C5      = EV2H
SDW     = EV3           ; 0 to read a sector, 7 to write one
SDNB    = EV3H          ; where in the line the name to look for starts
SDQ     = OPN           ; while two names are held together: where in the entry,
SDJ     = ECODE         ;   and where in the name
SLOT    = HPL           ; the directory entry being looked at: its number,
DOFF    = HPH           ;   where it is in its sector,
DSEC    = VL            ;   and which sector that is
SDT     = D             ; the byte that came from the card
SDPRE   = C0+216        ; (C0 less 40, as a byte)
SDS     = $EF           ; the byte going out and coming in
SDB     = MSL           ; counts its bits. (This and the rest are cells of a running program's that
SDSEL   = MSH           ;   the editor never reads, and that a run sets before it reads them)
                        ; SDSEL: $2F while the card is held, $27 while it is let go
SDP     = MAX           ; a pointer along the command, and a counter
SDTO    = EL            ; counts a wait (two cells)
SDIDLE  = SQ            ; the byte that a wait waits to see the end of
SDN     = PEL           ; counts the bytes of a sector (two cells)
                        ; $F0 to $F7 are no cells: they are the expansion header's
RBR     = $F8           ; UART: character in, or out. With the speed switch on: the divisor,
DLM     = $F9           ;   low half here and high half here
FCR     = $FA           ; the UART's FIFOs: room for 16 characters each way
LCR     = $FB           ; bit 7 is the speed switch
MCR     = $FC           ; flow control: the UART's own, on RTS and CTS
LSR     = $FD           ; bit 0 = a character is waiting, bit 5 = ready to send
MSR     = $FE           ; bit 7 = the card's data line, upside down
; ---- page 1: two bytes, this ROM's mark. The rest of it is free, and so is page 2
MARK    = $0100
; ---- page 3: $82 to $B5 the words A to Z, $C2 to $F5 the variables a to z, at 2 x the letter
LET     = $0382
; ---- page 3, below the letters: what the editor says about the card
CARDTXT = $0301
; ---- page 4: scratch, for storing through a pointer
; ---- page 5: the skip cache: 64 entries of 4 bytes
; ---- page 6: the line that n~? reads, then four NULs that events and undefined
;              words return to, then the text of the console escapes
LINEBUF = $0600
STUBS   = $0680         ; break, idle, end, undefined word
TEXTS   = $0684
S_CLS   = $84           ; where each escape's text starts in page 6
S_EOL   = $8B
S_SHOW  = $8F
S_HIDE  = $96
S_CSI   = $9D
        IF CHECKED
S_ERR   = $A0           ; the texts of the error report: each is as long as it is at POWERON,
S_AT    = S_ERR+7       ;   with its NUL
S_D     = S_AT+4
S_DOTS  = S_D+5
S_R     = S_DOTS+5
S_BIG   = S_R+5         ; the editor's own texts
        ELSE
S_BIG   = $A0
        ENDIF
S_MENU  = S_BIG+10
LINEMAX = 125           ; the editor's line: room is left after it for CR, LF and NUL
UTILTOP = $F9           ; a utility needs the program's NUL to be below this page (see EDUT1)
PAIRS   = $FF00         ; while a utility is unpacked: the pairs of characters it is packed with
; ---- page 7: the return stack, growing up. 64 entries and room to spare
RSTK    = 7
RLIMIT  = $C0           ; checked: more than 96 entries is an overflow
; ---- page 8 up: the program text, its NUL, and then the heap
PROG    = $0800
HEAPLIM = $FE00         ; the first address the heap may not reach
SDBUF   = $FB00         ; the card: a sector of its directory, and two bytes more, which must not
                        ;   run on into the cells in page $FE. It is near the top
                        ;   of the heap, which the editor does not use. (See PEND.)
SDNAME  = LINEBUF       ; the card: a file's name is the line that was typed
        IF CHECKED
VFLAGS  = $0071         ; version 0, CPU 7 (this machine), checked
        ELSE
VFLAGS  = $0070         ; version 0, CPU 7 (this machine), unchecked
        ENDIF

; How long a millisecond is. WAIT1 looks at the keyboard MSLOOP times, and each look takes 30
; steps. (The = after the labels of its three jumps keeps them long. A short jump is a step less,
; and which jumps are short changes with every byte that is put in before them.) The rest of
; a millisecond of n? takes 40. At 7.3728 MHz there are 7,373 steps in a millisecond:
; (7373 - 40) / 30 = 244. That was checked by measuring.
; If the oscillator changes, change this and the UART's divisor, at POWERON.
MSLOOP  = 244

; ---- macros ----
; How a command ends. There are three ways:
;    DONE           IP is on the command: to the next character. 6 steps
;    PAST           the character behind the command is done too, as @ in x@. 9 steps
;    JUMPED         IP was set anew, by a word call or a loop. 7 steps
; Why JUMPED is not DONE: an LMPD with a condition listens. It does not jump while somebody knocks at the
; machine's /IRQ, on the expansion header. NXD does not listen. So PAST listens and JUMPED listens, and every
; loop has one of them. Nothing knocks yet: NEXTP takes it that IP went into its next page.
        MACRO DONE
        NXD IPL
        LDA IPL+                ; once in 256 times: IP is right, and only the jump is left to do
        LMPD
        ENDM
        MACRO PAST
        LDA #2
        ADDS IPL                ; (A = IPL now, and MAR is on the cell after it, which is IPH)
        LMPD JNC
        JMP NEXTP
        ENDM
        MACRO JUMPED
        INC IPL                 ; (the same)
        LMPD JNZ
        JMP NEXTP
        ENDM
; A checked build looks whether a stack is too full where a command has put something on it, and nowhere else: what a + does can't
; fill one. The same with the return stack, and with taking from it when it is empty. Each of these looks at one pointer, and if
; it is past its limit, NEXTS says what is wrong. IP is on the command still, so the report has the right place.
;    DTEST    just after a PUSHT, which leaves A = DSP. T should have its new value already, for the report shows it
;    RTEST    A = RSP, after a push or in the middle of a pop: a 0 that went down to $FF is past the limit too
        IF CHECKED
        MACRO DTEST
        SUB #STACK+$81
        JNC NEXTS
        ENDM
        MACRO RTEST
        SUB #RLIMIT+1
        JNC NEXTS
        ENDM
        ELSE
        MACRO DTEST
        ENDM
        MACRO RTEST
        ENDM
        ENDIF
; The data stack grows up, and DSP is where its next free byte is. A cell's high byte is
; pushed first, so its low byte is on top of it and comes off first: the byte that adding
; and subtracting start with.
        MACRO PUSHT             ; save T on the data stack. It leaves A = DSP, and MAR on the cell
        LDA TH                  ;   after DSP, which is RSP
        STA (DSP)
        INC DSP
        LDA TL
        STA (DSP)
        INC DSP
        ENDM
; A checked build tests the data stack where a command takes from it, and nowhere else:
; a command that takes nothing pays nothing. NEED1 and NEED2 stand first in a command that
; takes one cell or two. (After them MAR is no longer on the character behind the command. None
; of those commands looks at it.) In an unchecked build they are nothing.
        IF CHECKED
        MACRO NEED1
        LDA DSP
        SUB #STACK+2
        JC  UNDER
        ENDM
        MACRO NEED2
        LDA DSP
        SUB #STACK+4
        JC  UNDER
        ENDM
        ELSE
        MACRO NEED1
        ENDM
        MACRO NEED2
        ENDM
        ENDIF
; POP DSP is an instruction: DSP goes down by one, and A = the byte it then points at. It
; leaves the carry alone, so a sum can go on from the low byte to the high one.
        MACRO POPT              ; refill T from the data stack
        POP DSP
        STA TL
        POP DSP
        STA TH
        ENDM
        MACRO POPW              ; the same, into W
        POP DSP
        STA WL
        POP DSP
        STA WH
        ENDM
        MACRO PUSHIP            ; push IP on the return stack. It leaves A = RSP
        LDA IPL
        LML RSP,#RSTK
        STA M+
        INC RSP
        LDA IPH
        LML RSP,#RSTK
        STA M+
        INC RSP
        ENDM
        MACRO POPIP             ; and pop it. DEC RSP leaves MAR low = RSP, and only the page is wrong
        DEC RSP
        IF CHECKED
        RTEST                   ; (this leaves MAR alone)
        ENDIF
        LMH #RSTK
        LDA M+
        STA IPH
        DEC RSP
        LMH #RSTK
        LDA M+
        STA IPL
        ENDM

        LOOSE EACH              ; (every piece that is at no place may stand anywhere)

; ============================================================
;  The inner loop
; ============================================================
        PLACE $3B               ; ; : drop. Six other commands end with a drop and come here for
H_SEMI: NEED1                   ;   it (. ' # { and the like)
H_DROP: POPT
NEXT:   DONE
; Checked: what moves both stacks, or is seldom run, comes here. Each pointer must be below the same limit, $C1. If the two ORed
; together are below it, then each one is: so one test does for both. If they are not, NEXTS looks at
; them one at a time, for the OR of two good pointers can be past the limit too.
NEXTT:
        IF CHECKED
        LDA DSP+                ; (MAR goes on to the cell after DSP, which is RSP)
        OR  M+
        SUB #STACK+$81
        JNC NEXTS
        ENDIF
NEXTF:  DONE
NEXTP:  INC IPH                 ; IP's low half went round to 0, or past it
        LDA IPL+                ; (X+ is the register's own form: MAR ends on the cell after X)
        LMPD

; What does nothing: a space, and the ends of lines. These have their own, for programs are full of them
        PLACE $20
        DONE
        PLACE $0A
        DONE
        PLACE $0D
        DONE
        OTHERS $01,$7F,H_NOP    ; every other character up to $7F that is no command
        IF CHECKED
        OTHERS $80,$FF,H_X      ; and a byte from $80 up is an error
        ELSE
        OTHERS $80,$FF,H_NOP
        ENDIF
H_NOP:  DONE

; Two pieces that every handler can jump to, and hardly ever does. Each page has its own way to
; them, so that those jumps are short: TWINS has the assembler take the one that is in the
; jump's own page.
        IF CHECKED
UNDER:  LDM DSP         ; a command wants more cells than there are. The report shows the data
        STI #STACK      ;   stack as empty
        LDA #'s'
        JMP ERR
        MACRO WAYSTO            ; \1 is the page. (The characters ! to / are in pages 1 to 15, : to ? in 26 to 31)
        TWINS UNDER,UNDER\1
        TWINS NEXTS,NEXTS\1
        LOOSE $\1
UNDER\1:
        JMP UNDER=
        LOOSE $\1
NEXTS\1:
        JMP NEXTS=
        ENDM
        WAYSTO 00
        WAYSTO 01
        WAYSTO 02
        WAYSTO 03
        WAYSTO 04
        WAYSTO 05
        WAYSTO 06
        WAYSTO 07
        WAYSTO 08
        WAYSTO 09
        WAYSTO 0A
        WAYSTO 0B
        WAYSTO 0C
        WAYSTO 0D
        WAYSTO 0E
        WAYSTO 0F
        WAYSTO 1A
        WAYSTO 1B
        WAYSTO 1C
        WAYSTO 1D
        WAYSTO 1E
        WAYSTO 1F
        ENDIF

        LOOSE
PUSH:   PUSHT           ; and the push
        RET PUSH
        LOOSE
POPTEST:
        LDA TL+         ; drop T, and leave A = 0 if it was 0
        OR  M+          ; (MAR is on TH)
        STA CH
        POPT
        LDA CH
        RET POPTEST

; ============================================================
;  0 to 9. Each digit has its own handler, which looks at the character behind it: MAR is there.
;  Most numbers have one digit, and it is written out here.
; ============================================================
        MACRO DIGIT             ; \1 its place, \2 the digit
        PLACE \1
        LDA M+                  ; is a digit behind it too?
        SUB #'0'
        SUB #10                 ; this borrows only from 0 to 9: from a digit
        JC  TWO\2
        PUSHT                   ; no: T = this one
        STC TL,#\2,#0           ; (that leaves A alone)
        DTEST
        DONE
        LOOSE
TWO\2:  ADD #10*\2+10            ; yes: A = the two of them. (A was the second one less 10)
        JMP NUM
        ENDM
        DIGIT $30,0
        DIGIT $31,1
        DIGIT $32,2
        DIGIT $33,3
        DIGIT $34,4
        DIGIT $35,5
        DIGIT $36,6
        DIGIT $37,7
        DIGIT $38,8
        DIGIT $39,9
        LOOSE WHOLE
NUM:    STA CH
        PUSHT
        LDA CH
        STA TL+                 ; (MAR goes on to TH)
        STI #0
NUM1:   NXA IPL                 ; IP goes to the digit that T has already. And behind it?
        LDA M+
        SUB #'0'
        SUB #10
        JC  NUMD
        IF CHECKED
        LDA DSP
        DTEST
        ENDIF
        DONE
        LOOSE WHOLE
NUMD:   ADD #10                 ; one more digit of the number that T holds
        STA CH
        LDA TL          ; Most numbers are small. If T is below 25, then 10 T + digit is 249
        SUB #25         ;   at the most, and one byte is all there is to work out
        LDA TH
        SBB #0
        JNC NUMBIG
        LDA TL
        ADD A
        STA WL          ; 2 T
        ADD A
        ADD A           ; 8 T
        ADD WL
        ADD CH
        STA TL
        JMP NUM1
NUMBIG: LDA TL          ; T = 10 T + digit.  First W = T = 2 T
        ADDS TL
        STA WL
        LDA TH
        ADCS TH
        STA WH
        LDA TL          ; T = 4 T
        ADDS TL
        LDA TH
        ADCS TH
        LDA TL          ; T = 8 T
        ADDS TL
        LDA TH
        ADCS TH
        LDA WL          ; T = 8 T + 2 T
        ADDS TL
        LDA WH
        ADCS TH
        LDA CH          ; and the digit
        ADDS TL
        JNC NUM1
        INC TH
        JMP NUM1

; ============================================================
;  a to z: the address of a variable. Nearly always @, ! or ^ comes next, so look: doing the
;  pair at once saves a push, a pop and a trip round the inner loop. Every letter has its own
;  handler, which knows its cell: page 3, at 2 x the letter. x@ is written out in each of
;  them, for it is what programs do most. The rest is done at VAR, for all 26.
; ============================================================
        MACRO VARIABLE          ; \1 the letter
        PLACE \1
        LDA M+                  ; the character behind the letter: MAR is there
        STC CH,#2*\1            ; (that leaves A alone)
        XOR #'@'
        JNZ VAR
        PUSHT                   ; x@ : T = the variable
        IF CHECKED
        SUB #STACK+$81          ; (A is DSP: is that push one too many?)
        JNC V_ALONE1
        ENDIF
        LML CH,#>LET
        LDA M+
        STA TL
        LML #2*\1+1,#>LET
        LDA M+
        STA TH
        PAST
        ENDM
        VARIABLE $61            ; a
        VARIABLE $62
        VARIABLE $63
        VARIABLE $64
        VARIABLE $65
        VARIABLE $66
        VARIABLE $67
        VARIABLE $68
        VARIABLE $69
        VARIABLE $6A
        VARIABLE $6B
        VARIABLE $6C
        VARIABLE $6D
        VARIABLE $6E
        VARIABLE $6F
        VARIABLE $70
        VARIABLE $71
        VARIABLE $72
        VARIABLE $73
        VARIABLE $74
        VARIABLE $75
        VARIABLE $76
        VARIABLE $77
        VARIABLE $78
        VARIABLE $79
        VARIABLE $7A            ; z
        LOOSE WHOLE
VAR:    XOR #'^'^'@'            ; (XOR twice with '@' takes it out again: A is 0 if it is a ^)
        JZ  V_UPD
        XOR #'!'^'^'
        JZ  V_STO
        PUSHT                   ; none of them: just the address
        LDA CH
        STA TL+
        STI #>LET
        IF CHECKED
        LDA DSP
        DTEST
        ENDIF
        DONE

; ============================================================
;  The other busy ones: two words of arithmetic, the copy, a byte of memory, comparisons
; ============================================================
        PLACE $2B               ; +
H_ADD:  NEED2
        POP DSP         ; the low byte
        ADDS TL
        POP DSP         ; and the high one (POP leaves the carry alone)
        ADCS TH
        DONE
        PLACE $3A               ; :
H_DUP:  NEED1
        PUSHT
        DTEST
        DONE
        PLACE $2D               ; -
H_SUB:  NEED2
        POP DSP
        SUBS TL
        POP DSP
        SBBS TH
        DONE
        PLACE $2C               ; ,
H_BAT:  NEED1
        LDA TL+         ; ,  one byte (MAR goes on to TH)
        LMPA            ; MAR = T
        STA TL+
        STI #0
        DONE
; ---- comparisons leave -1 or 0 ----
        PLACE $3C               ; <
H_LT:   NEED2
        LDA #$80        ; flipping both sign bits makes an unsigned compare
        XORS TH         ;   give the signed answer
        POP DSP
        SUB TL
        POP DSP
        XOR #$80
        SBB TH
        JMP FLAG        ; (the carry is on if it borrowed)
        PLACE $3E               ; >
H_GT:   NEED2           ; a > b, where b is T and a is under it: a + (NOT b) runs past 65,535
        LDA #$FF        ;   only if a > b. So flip every bit of T. But then the two sign bits
        XORS TL         ;   have to be flipped as well, as in < : T's, flipped twice, stays
        LDA #$7F
        XORS TH
        POP DSP
        ADD TL
        POP DSP
        XOR #$80
        ADC TH
        JMP FLAG
        PLACE $3D               ; =
H_EQ:   NEED2
        POP DSP
        XOR TL
        STA CH
        POP DSP
        XOR TH
        OR  CH
        SUB #1          ; (it borrows only from a 0: only when all the bits were the same)
FLAG:   LDA #0          ; the carry becomes the answer: 0 - 0 - carry is 0, or $FF if it is on
        SBB #0
        STA TL
        STA TH
        DONE
; Checked: a pair is done at once only where the two commands, done one after the other,
; would have passed every test. Where one would not, the letter is done by itself, as it
; was before pairs: its address goes on the stack, and
; NEXTS says what is wrong, or finds that nothing is and fetches the second command again.
        IF CHECKED
V_ALONE:
        CALL PUSH       ; the letter by itself: its address. (IP is on the letter still)
V_ALONE1:
        LDA CH
        STA TL+
        STI #>LET
        JMP NEXTS
        ENDIF

; ---- ( and ) ----
        PLACE $29               ; )
H_CLOSE:                ; )
        NEED1
        LDA TL+
        OR  M+          ; (MAR is on TH)
        JZ  CLOSEF
        POPT
        LDA RSP         ; true: back to the start of the block, which stays on the stack
        SUB #2
        IF CHECKED
        JC  RUNDER      ; (there is none)
        ENDIF
        LML A,#RSTK
        LDA M+
        STA IPL
        LDA RSP
        SUB #1
        LML A,#RSTK
        LDA M+
        STA IPH
        POLLING
CLOSEF: POPT            ; false: the block has completed
        LDA #-2
        ADDS RSP
        IF CHECKED
        JNC NEXTS       ; (there was none: RSP went round)
        ENDIF
PASS:   NXA IPL         ; pass over every block written directly after it
        XOR #'('
        JZ  PASS1
        LDA IPL+        ; anything else is the next command, and IP is on it
        LMPD
PASS1:
        IF CHECKED
        LDM OPN
        STI #')'
        ENDIF
        CALL SKIP,PASS
        PLACE $28               ; (
H_OPEN: NEED1           ; (
        LDA TL+
        OR  M+          ; (MAR is on TH)
        JZ  OPENF
        POPT
ENTER:  PUSHIP          ; true: push IP, the start of the block
        RTEST
        DONE
OPENF:  POPT
        IF CHECKED
        LDM OPN
        STI #')'
        ENDIF
        CALL SKIP       ; false: to the matching )
ELSE:   NXA IPL         ; and if a ( follows directly, that block runs
        XOR #'('
        JZ  ENTER
        LDA IPL+        ; anything else is the next command, and IP is on it
        LMPD
        PLACE $5C               ; \
H_BREAK:                ; \
        NEED1
        CALL POPTEST
        JZ  NEXT
        IF CHECKED
        LDM OPN         ; \ takes either closer
        STI #0
        ENDIF
        CALL SKIP
        LDA IPH         ; which closer did it find?
        LML IPL
        LMH A
        LDA M+
        SUB #')'
        JNZ H_RET       ; ] : return
        LDA #-2         ; ) : leave the block, and a ( that follows directly runs
        ADDS RSP
        IF CHECKED
        JNC NEXTS
        ENDIF
        JMP ELSE


; ---- x! and x^ ----
        MACRO VTEST             ; checked, x! and x^: would the address have been one cell too
        IF CHECKED              ;   many, and is a cell there for the command to take?
        LDA DSP                 ; DSP has to be from STACK+2 to STACK+$7E. Take STACK+2 away, and that is 0 to $7C. What is less
        SUB #STACK+2            ;   goes round to a high number, so one comparison finds both
        SUB #$7D
        JNC V_ALONE             ; (with no cell there the letter is done by itself, and the ! finds it out, so that the report shows the !)
        ENDIF
        ENDM
        LOOSE
V_STO:  VTEST                   ; x!
        LDA TL
        LML CH,#>LET
        STA M+
        LDA TH
        LML CH,#>LET
        INM
        STA M+
        POPT
        PAST
V_UPD:  VTEST
        LML CH,#>LET    ; x^  T = the cell + T, and that goes back in the cell
        LDA M+
        ADDS TL
        LML CH,#>LET
        STA M+          ; the low half is back. MAR goes on to the cell's high half,
        LDA M+          ;   so that can be read at once
        ADCS TH
        LML CH,#>LET
        INM
        STA M+
        PAST            ; (DSP is as it was)

; ============================================================
;  A to Z: call a word.  ] returns
; ============================================================
; ---- the break key: looked at one time in 256, at a word call and a true )
        MACRO POLLING
        INC BK
        JZ  POLLK
        JUMPED
        ENDM
        MACRO WORDCALL          ; \1 the letter. Each has its own handler, as the variables do
        PLACE \1
        PUSHIP
        RTEST
        LML #2*\1,#>LET         ; IP = the word's cell
        LDA M+
        STA IPL
        LML #2*\1+1,#>LET
        LDA M+
        STA IPH
        POLLING
        ENDM
        WORDCALL $41            ; A
        WORDCALL $42
        WORDCALL $43
        WORDCALL $44
        WORDCALL $45
        WORDCALL $46
        WORDCALL $47
        WORDCALL $48
        WORDCALL $49
        WORDCALL $4A
        WORDCALL $4B
        WORDCALL $4C
        WORDCALL $4D
        WORDCALL $4E
        WORDCALL $4F
        WORDCALL $50
        WORDCALL $51
        WORDCALL $52
        WORDCALL $53
        WORDCALL $54
        WORDCALL $55
        WORDCALL $56
        WORDCALL $57
        WORDCALL $58
        WORDCALL $59
        WORDCALL $5A            ; Z
POLLK:  CALL KEY
        JZ  NEXT
        STA HELD        ; a key: keep it for the next ?
        SUB #3
        JNZ NEXT
        LDM HELD        ; but Ctrl-C is never kept
        STI #0
SEENBRK:
        LDA EV1H        ; Ctrl-C. With no break event, the program stops
        JZ  STOPPED
        LDM MSL         ; with one: wait a quarter of a second for a second key
        STI #250
SB1:    CALL WAIT1
        JNZ SB2
        DEC MSL
        JNZ SB1
        JMP RUNBRK
        LOOSE
SB2:    SUB #3          ; a second Ctrl-C always stops it
        JZ  STOPPED
        ADD #3
        STA HELD        ; any other key is kept
        JMP RUNBRK
        IF CHECKED
STOPPED = ERRB          ; a checked build says where it was stopped
        ELSE
STOPPED = ENDING
        ENDIF

; ---- NUL: the end of the program, or an event's body coming back ----
        PLACE $00               ; NUL
H_END:  LDA LCR         ; a reset comes here too, for PC is 0 then. It clears the UART's line control register,
        JZ  POWERON     ;   and from POWERON on that is never 0
        IF EDITOR
        LDA MODE        ; the editor ran a line to have its number read
        SUB #1
        JZ  EDNUM
        ENDIF
        LDA IPH
        SUB #>STUBS
        JNZ ENDING
        LDA IPL
        SUB #<STUBS
        JZ  BRKRET
        SUB #1
        JZ  IDLERET
        IF CHECKED
        SUB #2
        JZ  UNDEFD
        ENDIF
ENDING: LDA EV2H        ; every ending comes here. Is the end event set?
        JZ  EXIT
        LDA EV2         ; yes: run it once, with both stacks empty
        STA IPL
        LDA EV2H
        STA IPH
        LDM EV1H        ; the break and end events are cleared
        STI #0
        STI #0
        STI #0
        LDM DSP
        STI #STACK
        STI #2          ; one entry on the return stack: back to the end stub
        LML #0,#RSTK
        STI #<STUBS+1
        STI #>STUBS+1
        JMP NEXT
        IF EDITOR
EXIT:   LDA #S_SHOW     ; the program is over: the cursor shows again, in case the program
        CALL PSEQ       ;   hid it, and the editor starts on a new line
        CALL CRLF
        LDA MODE
        SUB #3
        JNZ EDIT
        LDM MODE        ; It was a utility. Its words point into text that is no program
        STI #4          ;   now, so the words and the variables are cleared, as they are
        JMP STARTU      ;   before any run. Only the program text is kept
        ELSE
EXIT:   JMP LOADER      ; the program is over
        ENDIF

        IF CHECKED
; ============================================================
;  Errors. A = the letter. The place is IP, unless EL, EH hold it (ERRP).
; ============================================================
        LOOSE
NEXTS:  LDA DSP         ; a test found one stack to be past its limit, or both to be good
        SUB #STACK+$81  ;   after all: look at them one at a time. The data stack,
        JNC OVER
        LDA RSP         ;   and the return stack
        SUB #RLIMIT+1
        JC  NEXTF
        SUB #$20        ; a little past the limit is too many, a lot is too few
        LDA #'R'
        JC  ERR
RUNDER: LDM RSP         ; too few: the report shows the return stack as empty
        STI #0
        LDA #'r'
        JMP ERR
        LOOSE
OVER:   LDA #'S'
        JMP ERR
H_X:    LDA #'X'        ; a byte from $80 up, outside a string
        JMP ERR
        LOOSE
ERRZ:   LDA #'Z'
        JMP ERR
        LOOSE
ERRW:   LDA #'W'
        JMP ERR
        LOOSE
ERRH:   LDA #'H'
        JMP ERR
        LOOSE
ERRO:   LDA #'O'
        JMP ERR
        LOOSE
ERRB:
        IF EDITOR
        LDA MODE        ; Ctrl-C in a utility: back to the editor, with no report
        SUB #3
        JZ  ENDING
        ENDIF
        LDA #'B'
        JMP ERR
        LOOSE
UNDEFD: CALL RPOPW      ; an undefined word was called: the place is the call,
        LDA WL          ;   which is what the call left on the return stack
        STA EL
        LDA WH
        STA EH
        LDA #'U'
        JMP ERRP
        LOOSE
ERRN:   LDA #')'        ; a skip went wrong: the place is its opener. A skip from (
        SUB OPN         ;   starts at the opener, and one from [ a character after it
        LDA KL
        SBB #0
        STA EL
        LDA KH
        SBB #0
        STA EH
        LDA #'N'
        JMP ERRP
        LOOSE
ERRQ:   LDA #'Q'
        JMP ERRP
ERR:    STA ECODE
        LDA IPL
        STA EL
        LDA IPH
        STA EH
        JMP ERR1
ERRP:   STA ECODE
ERR1:   LDA ECODE       ; the error event runs first, if it is set, unless this is a
        SUB #'B'        ;   break, or the error is in the event's own text
        JZ  REPORT
        LDA EV0+1
        JZ  REPORT
        LDA EV0         ; where does its text end? Skip from its start
        STA IPL
        LDA EV0+1
        STA IPH
        LDM OPN
        STI #0
        CALL SKIP
        LDA EV0         ; the place is outside if it is not after the start,
        SUB EL
        LDA EV0+1
        SBB EH
        JNC ERRGO
        LDA IPL         ;   or is after the end
        SUB EL
        LDA IPH
        SBB EH
        JNC REPORT
ERRGO:  LDM DSP         ; run it: both stacks empty, then the place and the letter
        STI #STACK+4
        STI #2
        LDA EH
        STA STACK+2
        LDA EL
        STA STACK+3
        LDA ECODE
        STA TL
        LDM TH
        STI #0
        LML #0,#RSTK    ; its ] goes to the end stub
        STI #<STUBS+1
        STI #>STUBS+1
        LDA EV0
        STA IPL
        LDA EV0+1
        STA IPH
        JMP NEXT
; ---- The report, in the spec's full form:
;           Err Z @ 4,16        the letter, and the line and column of the place
;           D:3: 1 2 42         the data stack: how many, and the top 8, the top last
;           R:1                 the return stack: how many
REPORT: LDA #S_ERR      ; (the report starts on a new line)
        CALL PSEQ
        LDA ECODE
        STA CH
        CALL EMIT
        LDA #S_AT
        CALL PSEQ
        LDM WL          ; W = the line and X = the column. A place below the program is in a
        STI #0          ;   line that was typed, or that n~? read. That is line 0, and the
        STI #0          ;   column is how far the place is into the line buffer, from 1:
        LDA EL          ;   X = E - (LINEBUF - 1)
        SUB #<LINEBUF-1
        STA XL
        LDA EH
        SBB #>LINEBUF-1
        STA XH
        LDA EH
        SUB #>PROG
        JC  RPT4
        LDM IPL         ; A place in the program: read the text from its start up to the
        STI #<PROG-1    ;   place, counting. IP is free for this: the run is over
        STI #>PROG-1
RPT1:   INC WL          ; a line starts here: one more line, and no columns yet
        JNZ RPT9
        INC WH
RPT9:   LDM XL
        STI #0
        STI #0
RPT2:   NXA IPL
        STA D
        INC XL          ; one more column
        JNZ RPT10
        INC XH
RPT10:  LDA IPL         ; is this the place?
        XOR EL
        JNZ RPT3
        LDA IPH
        XOR EH
        JZ  RPT4
RPT3:   LDA D
        SUB #10
        JZ  RPT1        ; a line feed: the next character starts a line
        JMP RPT2
RPT4:   CALL PNUM/PN1   ; the line, (PN1 prints W with no sign)
        LDM CH
        STI #','
        CALL EMIT
        LDA XL
        STA WL
        LDA XH
        STA WH
        CALL PNUM/PN1   ; and the column
        LDA #S_D        ; a new line, and D:
        CALL PSEQ
        CALL PUSH       ; T joins the rest of the data stack in RAM. The cells are then at
        LDA DSP         ;   STACK+2, STACK+4 and so on up to DSP, so there are
        SUB #STACK+2    ;   (DSP - STACK - 2) / 2 of them. (SHR A halves A: the subtract
        SHR A           ;   left the carry clear, so a 0 comes in at the top.)
        STA WL
        LDM WH
        STI #0
        CALL PNUM/PN1
        LDM CH
        STI #':'
        CALL EMIT
        LDA DSP         ; more than 8 cells?
        SUB #STACK+2+17
        JC  RPT5
        LDA #S_DOTS     ; yes: three dots, and the top 8, which start 16 bytes below DSP
        CALL PSEQ
        LDA DSP
        SUB #16
        JMP RPT6
RPT5:   LDA #STACK+2    ; no: all of them
RPT6:   STA N           ; N = the cell to print next
RPT7:   LDA N
        SUB DSP
        JZ  RPT8
        LDM CH
        STI #' '
        CALL EMIT
        LML N           ; (a cell's high byte comes first)
        LDA M+
        STA WH
        INC N
        LML A
        LDA M+
        STA WL
        CALL PNUM       ; with its sign
        INC N
        JMP RPT7
RPT8:   LDA #S_R        ; a new line, and R: the return stack has RSP / 2 entries
        CALL PSEQ
        LDA RSP
        ADD #0          ; (adding 0 clears the carry)
        SHR A
        STA WL
        LDM WH
        STI #0
        CALL PNUM/PN1
        CALL CRLF
        LDM DSP         ; the run is over, and the data stack is empty
        STI #STACK
        JMP ENDING
; ---- may a store of A + 1 bytes go where T points? Only from LET up to the heap limit
        LOOSE
CHKO:   ADD TL
        LDA TH
        ADC #0
        JC  ERRO        ; it runs off the end of memory
        SUB #>HEAPLIM
        JNC ERRO        ; or into the cells' page, or the one after it
        LDA TL
        SUB #<LET
        LDA TH
        SBB #>LET
        JC  ERRO        ; or it starts below the letters
        RET CHKO
        ENDIF
        LOOSE
CRLF:   LDM CH          ; a new line
        STI #13
        CALL EMIT
        LDM CH
        STI #10
        CALL EMIT
        RET CRLF

BRKRET: CALL RPOPW      ; the break event's body has ended: put it back in its cell
        LDA WL
        STA EV1
        LDA WH
        STA EV1H
        CALL POPTEST    ; it left a flag: 0 ends the program
        JZ  ENDING
        JMP IPBACK
IDLERET:
        CALL RPOPW      ; the idle event's body has ended: put it back
        LDA WL
        STA EV3
        LDA WH
        STA EV3H
IPBACK: CALL RPOPW      ; and carry on where the program was
        LDA WL
        STA IPL
        LDA WH
        STA IPH
        JMP NEXTT

        PLACE $5D               ; ]
H_RET:  POPIP           ; ]
        DONE

; ---- start an event's body ----
        LOOSE
RUNBRK: LDM D           ; D = the stub that the body's ] will return to
        STI #<STUBS-1
        LDA #EV1
        JMP EVGO
RUNIDLE:
        LDM D
        STI #<STUBS
        LDA #EV3
EVGO:   STA CH          ; CH = the event's cell
        LML CH
        LDA M+
        STA XL
        LML CH
        INM
        LDA M+
        STA XH
        LML CH          ; while the body runs, its cell is clear
        INM
        STI #0
        CALL RPSHW/RPSHIP       ; three entries: where to carry on,
        LDA XL          ; the body, to put back in its cell,
        STA WL
        LDA XH
        STA WH
        CALL RPSHW
        LDA D           ; and the stub, which the body's ] returns to
        STA WL
        LDM WH
        STI #>STUBS-1
        CALL RPSHW
        LDA XL
        STA IPL
        LDA XH
        STA IPH
        JMP NEXTT

; ---- the return stack, for the places that are not hot ----
RPSHIP: LDA IPL         ; push IP
        STA WL
        LDA IPH
        STA WH
RPSHW:  LDA WL          ; push W
        LML RSP,#RSTK
        STA M+
        INC RSP
        LDA WH
        LML RSP,#RSTK
        STA M+
        INC RSP
        RET RPSHW
        LOOSE
RPOPW:  DEC RSP         ; pop W, as POPIP pops IP
        LMH #RSTK
        LDA M+
        STA WH
        DEC RSP
        LMH #RSTK
        LDA M+
        STA WL
        RET RPOPW

; ============================================================
;  The rest of arithmetic
; ============================================================
        PLACE $26               ; &
H_AND:  NEED2
        POP DSP
        AND TL
        STA TL
        POP DSP
        AND TH
        STA TH
        JMP NEXT
        PLACE $7C               ; |
H_OR:   NEED2
        POP DSP
        ORS TL
        POP DSP
        ORS TH
        JMP NEXT
        PLACE $7E               ; ~
H_NEG:  NEED1
        CALL NEGT,NEXT
        LOOSE
NEGT:   LDA #0          ; T = 0 - T
        SUBS TL
        LDA #0
        SBBS TH
        RET NEGT
        LOOSE
NEGW:   LDA #0          ; W = 0 - W
        SUBS WL
        LDA #0
        SBBS WH
        RET NEGW

; ---- * : P = W x T, a bit of T at a time ----
        PLACE $2A               ; *
H_MUL:  NEED2
        POPW
        LDM PL
        STI #0
        STI #0
        LDA TH          ; Most numbers to multiply by are below 256: then T's high byte has
        JZ  MULS        ;   no bits to give, and a loop that leaves it alone does
        JMP MUL1
        LOOSE WHOLE
MUL1:   LDA TH          ; shift T right; its lowest bit falls into carry
        ADD #0          ;   (adding 0 clears carry)
        SHR A
        STA TH
        LDA TL
        SHR A
        STA TL
        JNC MUL2
        LDA WL          ; that bit was 1: P = P + W
        ADDS PL
        LDA WH
        ADCS PH
MUL2:   LDA WL          ; W = 2 W
        ADDS WL
        LDA WH
        ADCS WH
        LDA TL+
        OR  M+          ; (MAR is on TH)
        JNZ MUL1        ; until T has no bits left
SETP:   LDA PL          ; T = P
        STA TL
        LDA PH
        STA TH
        DONE
        LOOSE WHOLE
MULS:   LDA TL          ; The same loop, for a T below 256. (T = 0: P is 0 already)
        JZ  SETP
MULS1:  LDA TL          ; shift its low byte right,
        ADD #0
        SHR A
        STA TL
        JNC MULS2
        LDA WL          ;   P = P + W if a 1 fell out. The last bit left in T is a 1,
        ADDS PL
        LDA WH
        ADCS PH
        LDA TL          ;   so this is the only place where T can have become 0
        JZ  SETP
MULS2:  LDA WL          ;   W = 2 W
        ADDS WL
        LDA WH
        ADCS WH
        JMP MULS1

; ---- One byte through a division (UDIV, below, has the rest): WL = P and then WL's eight bits,
;      divided by V, for a V below 256. PL = the remainder. It stands here because a loop is
;      quicker when it does not run over the end of a page
        LOOSE WHOLE
DIV8:   LDM D           ; D counts the turns: up to 0, for INC D is 1 step less than DEC D
        STI #-8
DIV81:  LDA WL          ; shift WL left. Its top bit goes into P, and a 0 comes in below
        ADDS WL
        LDA PL
        ADC A
        STA PL
        JC  DIV84       ; P has a ninth bit: V fits for sure
        SUB VL
        JC  DIV83       ; it does not fit: P stays as it was stored
DIV82:  STA PL          ; it fits: take it out, and count it in the bit that came in
        INC WL
DIV83:  INC D
        JNZ DIV81
        RET DIV8
DIV84:  SUB VL          ; (the ninth bit is not in A, and need not be: what is left is below 256)
        JMP DIV82

; ---- / : ( a b -- q r ), toward zero, the remainder with a's sign ----
        IF CHECKED
        PLACE $2F               ; /
H_DIV:  NEED2
        LDA TL+
        OR  M+          ; (MAR is on TH)
        JZ  ERRZ
        POPW            ; W = a, T = b
        ELSE
        PLACE $2F               ; /
H_DIV:  POPW            ; W = a, T = b
        ENDIF
        LDA WH
        STA SGN         ; the remainder takes a's sign
        XOR TH
        STA SQ          ; the quotient is negative if the signs differ
        LDA SGN
        JNN DIV1
        CALL NEGW
DIV1:   LDA TH
        JNN DIV2
        CALL NEGT
DIV2:   LDA TL
        STA VL
        LDA TH
        STA VH
        LDA TL          ; dividing by 2 is a shift
        SUB #2
        OR  TH
        JNZ DIV3
        LDA WH
        ADD #0
        SHR A
        STA WH
        LDA WL
        SHR A
        STA WL
        LDA #0          ; the bit that fell out is the remainder
        ADC #0
        STA PL
        LDM PH
        STI #0
        JMP DIV4
DIV3:   CALL UDIV       ; W = W / V, P = the remainder
DIV4:
        LDA SQ
        JNN DIV5
        CALL NEGW
DIV5:   LDA WL          ; the quotient goes under the remainder
        STA TL
        LDA WH
        STA TH
        CALL PUSH
        LDA PL
        STA TL
        LDA PH
        STA TH
        LDA SGN
        JNN NEXT
        CALL NEGT,NEXT

; W = W / V, and P = the remainder, unsigned. It is done as on paper, a byte of W at a time:
; DIV8, above, takes one through, eight bits, and what is left over goes on to the next.
        LOOSE WHOLE
UDIV:
        IF CHECKED
        ELSE
        LDA VL          ; An unchecked build divides by 0 without complaint: the quotient has all
        OR  VH          ;   its bits on, and the remainder is W
        JZ  UDIV0
        ENDIF
        LDA VH
        JNZ UDIVV
        LDM PL          ; V is below 256. Then so is what is left over, at every turn: P is one byte
        STI #0
        STI #0
        LDA WH
        JZ  UDIV1       ; (and so is W: its high byte gives 0, and leaves 0)
        LDA WL          ; the high byte first: it changes places with the low one,
        STA CH
        LDA WH
        STA WL
        CALL DIV8
        LDA WL
        STA WH
        LDA CH          ;   and then the low one
        STA WL
UDIV1:  CALL DIV8
        RET UDIV
        IF CHECKED
        ELSE
UDIV0:  LDA WL
        STA PL
        LDA WH
        STA PH
        LDM WL
        STI #$FF
        STI #$FF
        RET UDIV
        ENDIF
; V is 256 or more. Then the quotient is below 256, and W's high byte is less than V: it is
; left over whole. So P starts as that byte, and only the low byte goes through.
        LOOSE WHOLE
UDIVV:  LDA WH
        STA PL+         ; (MAR goes on to PH)
        STI #0
        LDM WH
        STI #0
        LDM D
        STI #-8
UDIVV1: LDA WL          ; shift WL left, its top bit going into P
        ADDS WL
        LDA PL
        ADCS PL
        LDA PH
        ADCS PH
        LDA PL          ; does V fit into P?
        SUB VL
        STA CH
        LDA PH
        SBB VH
        JC  UDIVV2
        STA PH          ; yes: take it out, and count it
        LDA CH
        STA PL
        INC WL
UDIVV2: INC D
        JNZ UDIVV1
        RET UDIV

; ============================================================
;  The data stack
; ============================================================
        PLACE $25               ; %
H_SWAP: NEED2
        POPW
        PUSHT
SETT:   LDA WL          ; T = W
        STA TL
        LDA WH
        STA TH
        DONE
        PLACE $7B               ; {
H_PARK: NEED1
        LDA TL          ; { : the return stack keeps one less than the address
        SUB #1
        STA WL
        LDA TH
        SBB #0
        STA WH
        CALL RPSHW
        POPT
        JMP NEXTT
        PLACE $7D               ; }
H_FETCH:                ; }
        CALL PUSH
        CALL RPOPW
        LDA WL
        ADD #1
        STA TL
        LDA WH
        ADC #0
        STA TH
        JMP NEXTT

; ============================================================
;  Memory
; ============================================================
        PLACE $40               ; @
H_AT:   NEED1
        LDA TL+         ; @  (MAR goes on to TH)
        LMPA            ; MAR = T
        STA WL
        LDA TL+         ; and again, for the high byte
        LMP
        INM
        LDA M+
        STA TH
        LDA WL
        STA TL
        DONE
; Storing through a pointer: A cannot hold the page and the byte at once. So T's
; page number is first left in page 4, at T's low address, where LMH M+ can fetch it.
        PLACE $21               ; !
H_STORE:                ; !
        IF CHECKED
        NEED2
        LDA #1
        CALL CHKO
        ENDIF
        LDA TH
        LML TL,#4
        STA M+
        POP DSP
        LML TL,#4
        LMH M+
        STA M+
        POP DSP
        LML TL,#4
        LMH M+
        INM
        STA M+
        JMP H_DROP
        PLACE $2E               ; .
H_BSTORE:               ; .
        IF CHECKED
        NEED2
        LDA #0
        CALL CHKO
        ENDIF
        POP DSP
        STA D
        DEC DSP         ; (a cell is two bytes: the high one is dropped)
        CALL STOREB,H_DROP
        LOOSE
STOREB: LDA TH          ; store the byte in D where T points
        LML TL,#4
        STA M+
        LDA D
        LML TL,#4
        LMH M+
        STA M+
        RET STOREB
        LOOSE
STINC:  CALL STOREB     ; the same, and T moves on
        INC TL
        JNZ STINC1
        INC TH
STINC1: RET STINC
        PLACE $5E               ; ^
H_ADDTO:                ; ^  add to a cell and fetch
        IF CHECKED
        NEED2
        LDA #1
        CALL CHKO
        ENDIF
        LDA TH
        LML TL,#4
        STA M+
        POPW            ; W = what to add
        LDA TL+         ; (MAR goes on to TH)
        LMPA            ; MAR = T
        ADDS WL
        LML TL,#4
        LMH M+
        STA M+          ; the low half is back. MAR goes on to the cell's high half,
        LDA M+          ;   so that can be read at once
        ADCS WH
        LML TL,#4
        LMH M+
        INM
        STA M+
        JMP SETT
        IF CHECKED
        PLACE $5F               ; _
H_HEAP: NEED1
        LDA HPL         ; _  W = the heap's top, P = where it would move to
        STA WL
        ADD TL
        STA PL
        LDA HPH
        STA WH
        ADC TH
        STA PH
        LDA TH
        JN  HEAP1
        JC  ERRH        ; up: not past the end of memory,
        LDA PH
        SUB #>HEAPLIM
        JNC ERRH        ;   nor to the limit, or past it
        JMP HEAP2
HEAP1:  JNC ERRH        ; down: not below 0,
        LDA PL
        SUB PEL
        LDA PH
        SBB PEH
        JC  ERRH        ;   nor below the program's end
HEAP2:  LDA PL
        STA HPL
        LDA PH
        STA HPH
        JMP SETT
        ELSE
        PLACE $5F               ; _
H_HEAP: LDA HPL         ; _  W = the heap's top, and the top moves by T
        STA WL
        ADD TL
        STA HPL
        LDA HPH
        STA WH
        ADC TH
        STA HPH
        JMP SETT
        ENDIF

; ============================================================
;  Blocks
; ============================================================
; ---- [ : define a word, a variable, an event, or just give the address ----
        PLACE $5B               ; [
H_DEF:  NXA IPL
        STA D
        LDA IPL         ; X = the address of the body
        ADD #1
        STA XL
        LDA IPH
        ADC #0
        STA XH
        LDA D
        SUB #'0'
        SUB #4
        JC  DEFEV       ; 0 to 3
        LDA D
        OR  #$20
        SUB #'a'
        SUB #26
        JNC DEFANON     ; not a letter: the address goes on the stack
        LDA D
        ADD A
        STA CH          ; the letter's cell
        LDA D
        AND #$20
        JZ  DEFWORD
        LDA XL          ; a variable gets the address itself,
        STA WL
        LDA XH
        STA WH
        JMP DEFPUT
DEFWORD:
        LDA IPL         ; and a word gets one less, as the return stack does
        STA WL
        LDA IPH
        STA WH
DEFPUT: LDA WL
        LML CH,#>LET
        STA M+
        LDA WH
        LML CH,#>LET
        INM
        STA M+
DEFSKIP:
        IF CHECKED
        LDM OPN
        STI #']'
        ENDIF
        CALL SKIP,NEXTT
DEFANON:
        IF CHECKED
        LDA D           ; checked: only a space may stand here
        SUB #' '
        JNZ ERRW
        ENDIF
        CALL PUSH
        LDA XL
        STA TL
        LDA XH
        STA TH
        JMP DEFSKIP
DEFEV:  ADD #4          ; an event: its cell is at EV0 + 2 x the digit
        ADD A
        ADD #EV0
        STA D
        CALL GETX       ; look at the first character of the body
        SUB #']'
        JZ  DEFEV0
        LDA IPL
        LML D
        STA M+
        LDA IPH
        LML D
        INM
        STA M+
        JMP DEFSKIP
        LOOSE
DEFEV0: LML D           ; [d] with nothing in it clears the event
        INM
        STI #0
        JMP DEFSKIP

; ============================================================
;  The skipper. It leaves IP at the closer it found.
;  First it looks in the skip cache: 64 entries of 4 bytes in page 5, the place
;  a skip started and the place it ended. The low 6 bits of the start pick one.
; ============================================================
SKIP:   LDA IPH
        STA KH
        LDA IPL
        STA KL
        ADD A
        ADD A
        STA CH          ; CH = where the entry is in page 5
        LML A,#5
        LDA M+
        XOR KL
        JNZ SKMISS
        LML CH,#5
        INM
        LDA M+
        XOR KH
        JNZ SKMISS
        LML CH,#5       ; it is there: IP = the end it holds
        INM
        INM
        LDA M+
        STA IPL
        LML CH,#5
        INM
        INM
        INM
        LDA M+
        STA IPH
        RET SKIP
SKMISS: LDM D           ; not there: read forward, counting brackets in D
        STI #0
SK1:    NXA IPL
        JZ  SKNUL       ; the text ran out
        SUB #'"'
        JZ  SKSTR
        SUB #6
        JZ  SKOPEN      ; (
        SUB #1
        JZ  SKCLOSE     ; )
        SUB #$32
        JZ  SKOPEN      ; [
        SUB #2
        JNZ SK1         ; ]
SKCLOSE:
        LDA D
        JZ  SKDONE
        SUB #1
        STA M+
        JMP SK1
SKOPEN: INC D
        JMP SK1
SKSTR:  NXA IPL         ; step over a string whole
        IF CHECKED
        JZ  SKNUL
        ENDIF
        SUB #'"'
        JZ  SK1
        SUB #13         ; "/" and the character after it are a pair
        JNZ SKSTR
        IF CHECKED
        NXA IPL
        JNZ SKSTR
SKNUL:  LDA OPN         ; the text ran out. For \ that is the end of the program,
        JZ  ENDING      ;   and for ( and [ it is an error
        JMP ERRN
SKDONE: LDA OPN         ; checked: is it the right kind of closer?
        JZ  SKDONE1
        LDA IPH
        LML IPL
        LMH A
        LDA M+
        SUB OPN
        JNZ ERRN
SKDONE1:
        LDA KH
        ELSE
        NXA IPL
        JMP SKSTR
SKNUL   = ENDING        ; the text ran out: the program ends
SKDONE: LDA KH          ; remember it, if it started in the program text.
        ENDIF
        SUB #>PROG      ;   (A line read by n~? is below it, and changes.)
        JC  SKEND
        LDA KL
        LML CH,#5
        STA M+
        LDA KH
        LML CH,#5
        INM
        STA M+
        LDA IPL
        LML CH,#5
        INM
        INM
        STA M+
        LDA IPH
        LML CH,#5
        INM
        INM
        INM
        STA M+
SKEND:  RET SKIP

; ============================================================
;  The console
; ============================================================
        PLACE $22               ; "
H_QUOTE:                ; " : the address of the text, then step over it
        IF CHECKED
        LDA IPL         ; checked: the place of the quote, in case it is never closed
        STA EL
        LDA IPH
        STA EH
        ENDIF
        CALL PUSH
        LDA IPL
        ADD #1
        STA TL
        LDA IPH
        ADC #0
        STA TH
        JMP STR1
        LOOSE WHOLE     ; (the loops that programs run through often are not to be cut in two)
STR1:   NXA IPL
        IF CHECKED
        JZ  STR3
        ENDIF
        SUB #'"'
        JZ  STR4
        SUB #13
        JNZ STR1
        IF CHECKED
        NXA IPL
        JNZ STR1
STR3:   JMP ERRQ
        ELSE
        NXA IPL
        JMP STR1
        ENDIF
STR4:   JMP NEXTT

        PLACE $27               ; '
H_EMIT: NEED1
        LDA TL          ; ' : send a character
        STA CH
        CALL EMIT,H_DROP
        IF EDITOR
        LOOSE
EMITBS: LDM CH          ; send a backspace
        STI #8
        ENDIF
EMIT:   LDA LSR         ; send the character in CH
        AND #$20
        JZ  EMIT
        LDA CH
        STA RBR
        RET EMIT

        PLACE $23               ; #
H_NUMBER:               ; # : print T as a signed number
        NEED1
        LDA TL
        STA WL
        LDA TH
        STA WH
        CALL PNUM,H_DROP
        LOOSE WHOLE
PNUM:   LDA WH          ; print W as a signed number
        JNN PN1
        LDM CH
        STI #'-'
        CALL EMIT
        CALL NEGW
PN1:    LDM VL
        STI #10
        STI #0
        LDM BP
        STI #BUFEND
PN2:    CALL UDIV       ; peel off the last digit
        DEC BP
        LDA PL
        ADD #'0'
        LML BP
        STA M+
        LDA WL
        OR  WH
        JNZ PN2
PN3:    LML BP          ; now send them, first digit first
        LDA M+
        STA CH
        CALL EMIT
        INC BP
        SUB #BUFEND
        JNZ PN3
        RET PNUM

; ---- $ : print a string, decoding its escapes ----
        PLACE $24               ; $
H_PRINT:
        LDA TL          ; X = the text. T is dropped first: /~ wants what is under it
        STA XL
        IF CHECKED
        STA KL          ; (checked: K keeps the address, for the report of a Q)
        ENDIF
        LDA TH
        STA XH
        IF CHECKED
        STA KH
        ENDIF
        NEED1
        POPT
PR1:    CALL GETX
        IF CHECKED
        JZ  PRNUL
        ENDIF
        SUB #'"'
        JZ  NEXT
        SUB #13
        JZ  PRESC       ; /
PRCH:   LDA LSR         ; send it. (GETX left the character in CH. This is EMIT, written out)
        AND #$20
        JZ  PRCH
        LDA CH
        STA RBR
        JMP PR1
PRESC:  CALL GETX
        SUB #$60
        JC  PRPLAIN     ; below $60
        SUB #$1F
        JNC PRPLAIN     ; DEL and above
        ADD #1          ; now A = the character - $7E
        JZ  PRAT        ; ~
        ADD #1
        JZ  PREOL       ; }
        ADD #1
        JZ  PRSHOW      ; |
        ADD #1
        JZ  PRCLS       ; {
        ADD #27
        JZ  PRHIDE      ; `
        ADD #$60        ; a to z: print that variable, as # does
        ADD A
        STA CH
        LML CH,#>LET
        LDA M+
        STA WL
        LML CH,#>LET
        INM
        LDA M+
        STA WH
        CALL PNUM,PR1
        IF CHECKED
        LOOSE
PRNUL:  CALL PUSH       ; The text ran out with no closing quote. The report shows the
        LDA KL          ;   stack with the string's address back on top, as $ got it
        STA TL
        LDA KH
        STA TH
        LDA #'Q'
        JMP ERR
        ENDIF
        LOOSE
PRPLAIN:
        LDA CH
        SUB #';'
        JNZ PRP1
        CALL CRLF,PR1   ; /; is a new line
        LOOSE
PRP1:   LDA #$BF        ; anything else: the character with bit 6 cleared
        AND CH
        STA M+
        JMP PRCH
        LOOSE
PRCLS:  LDA #S_CLS
        JMP PRSEQ
        LOOSE
PREOL:  LDA #S_EOL
        JMP PRSEQ
        LOOSE
PRSHOW: LDA #S_SHOW
        JMP PRSEQ
        LOOSE
PRHIDE: LDA #S_HIDE
PRSEQ:  CALL PSEQ,PR1
PRAT:
        IF CHECKED
        LDA DSP         ; checked: are the two cells there?
        SUB #STACK+4
        JC  UNDER
        ENDIF
        LDA #S_CSI      ; /~ : ESC [ row+1 ; column+1 H. The column is T, the row under it
        CALL PSEQ
        POPW
        INC WL
        JNZ PRAT1
        INC WH
PRAT1:  CALL PNUM
        LDM CH
        STI #';'
        CALL EMIT
        LDA TL
        ADD #1
        STA WL
        LDA TH
        ADC #0
        STA WH
        CALL PNUM
        POPT
        LDM CH
        STI #'H'
        JMP PRCH
        LOOSE
PSEQ:   STA N           ; send the text in page 6 that starts at A
PSEQ1:  LML N,#>TEXTS
        LDA M+
        JZ  PSEQ2
        STA CH
        CALL EMIT
        INC N
        JMP PSEQ1
PSEQ2:  RET PSEQ
        LOOSE
GETX:   LDA XL+         ; A and CH = the character at X, and X moves on. (MAR goes on to XH)
        LMPA            ; MAR = X
        STA CH
        INC XL
        JNZ GETX1
        INC XH
GETX1:  LDA CH
        RET GETX

; ============================================================
;  The keyboard
; ============================================================
        LOOSE WHOLE     ; (a cut in these two would take time)
KEY:    LDA LSR         ; A = a key that is waiting, or 0. It never waits
        AND #$01
        JZ  KEY1=
        LDA RBR
KEY1:   RET KEY
        LOOSE WHOLE
WAIT1:  LDA HELD        ; A = a key, waiting for it for up to a millisecond; or 0.
        JNZ WAIT3       ;   A key that the break check kept comes first
        LDM N
        STI #MSLOOP
WAIT2:  CALL KEY
        JNZ WAIT4=
        LDA #-1         ;   (DEC N would be 2 steps less, and then a millisecond would be more looks
        ADDS N          ;   than N can count)
        JNZ WAIT2=
        RET WAIT1
WAIT3:  STA CH
        LDM HELD
        STI #0
        LDA CH
WAIT4:  RET WAIT1

; ---- ? : n? waits up to n ms, 0? waits for ever, n~? reads a line ----
        PLACE $3F               ; ?
H_KEYS: NEED1
        LDA TH
        JN  RDLINE
        OR  TL
        JZ  KEY0
        LDA TL          ; n? : the count stays in T until a key comes, so that
        STA MSL         ;   the ? can be run again after a break
        LDA TH
        STA MSH
KEYN:   CALL WAIT1
        JNZ KEYGOT
        LDA #-1         ; a millisecond has gone
        ADDS MSL
        LDA #-1
        ADCS MSH
        OR  MSL
        JNZ KEYN
        LDM TL          ; time is up: no key, and nothing left
        STI #0
        STI #0
        CALL PUSH,NEXTT
KEYGOT: STA CH
        SUB #3
        JZ  KEYBRK
        LDA CH          ; the key, and on top of it the milliseconds that were left
        STA TL
        LDM TH
        STI #0
        CALL PUSH
        LDA MSL
        STA TL
        LDA MSH
        STA TH
        JMP NEXTT
        LOOSE
KEYBRK: LDA #-1         ; Ctrl-C while waiting: IP goes back onto the ?, so that it
        ADDS IPL        ;   runs again if a break event lets the program carry on
        LDA #-1
        ADCS IPH
        JMP SEENBRK
KEY0:   CALL WAIT1      ; 0? : wait with no limit
        JNZ KEY0GOT
        LDA EV3H        ; nothing yet. The idle event runs, if there is one,
        JZ  KEY0
        LDA #-1         ;   and comes back to this ?
        ADDS IPL
        LDA #-1
        ADCS IPH
        JMP RUNIDLE
        LOOSE
KEY0GOT:
        STA CH
        SUB #3
        JZ  KEYBRK
        LDA CH
        STA TL          ; (the high half of T is 0 already: the count was 0)
        JMP NEXT
RDLINE: LDA #0          ; n~? : the most it may hold is -T, and never more than 127
        SUB TL
        STA MAX
        LDA TH
        ADD #1
        JNZ RDL127
        LDA MAX
        JZ  RDL127
        JNN RDL0
RDL127: LDM MAX
        STI #127
RDL0:   CALL RDL
        LDA CH
        SUB #3
        JZ  KEYBRK
        LML LEN,#>LINEBUF ; the line ends with a CR, and T is its address
        STI #13
        LDM TL
        STI #<LINEBUF
        STI #>LINEBUF
        JMP NEXT
; ---- read a line into the line buffer, MAX characters at most. LEN = how many came,
;      and CH = the key that ended it: Enter or Ctrl-C
RDL:    LDM LEN
        STI #0
RDL1:   CALL WAIT1
        JZ  RDL1
        STA CH
        SUB #8
        JZ  RDLBS       ; Backspace
        LDA CH
        SUB #3
        JZ  RDLX
        SUB #10
        JZ  RDLX
        LDA LEN
        SUB MAX
        JNC RDL1        ; full: the key is dropped
        LDA CH
        LML LEN,#>LINEBUF
        STA M+
        INC LEN
        CALL EMIT,RDL1
        LOOSE
RDLBS:  LDA LEN
        JZ  RDL1
        SUB #1
        STA M+
        CALL EMIT,RDL1
RDLX:   RET RDL

; ============================================================
;  ` : load hex digits as bytes where T points. This machine cannot run what is
;  loaded, so ` with no digit after it only drops the address.
; ============================================================
        PLACE $60               ; `
H_GRAVE:
        NEED1
        LDA IPL         ; look at the next character without taking it
        STA XL
        LDA IPH
        STA XH
        CALL GETHEX
        JN  GRNONE
GRAVE1: ADD A
        ADD A
        ADD A
        ADD A
        STA D           ; the high half of a byte
        CALL GETHEX
        JN  GRDONE      ; an odd digit at the end is dropped
        ORS D
        CALL STINC      ; T moves on
        CALL GETHEX
        JNN GRAVE1
GRDONE: LDM D           ; after the last byte goes the byte that would end a routine,
        STI #0          ;   and T is left pointing at it
        CALL STOREB
        LDA IPL+        ; the character that ended the digits is the next command, and IP is on it
        LMPD
        LOOSE
GRNONE: LDA XL
        STA IPL
        LDA XH
        STA IPH
        JMP H_DROP
GETHEX: NXA IPL         ; the next character: A = its value as a hex digit, or $FF if it is not one
        SUB #'0'
        SUB #10
        JC  HEX1        ; 0 to 9
        ADD #10
        AND #$DF        ; a to f become A to F
        SUB #17
        SUB #6
        JC  HEX2
        LDA #$FF
        RET GETHEX
HEX1:   ADD #10
        RET GETHEX
HEX2:   ADD #16
        RET GETHEX

; ============================================================
;  Power on
; ============================================================
POWERON:
        LDA #$83        ; UART: 115,200 baud, 8 bits, no parity. (Always store to the
        STA LCR         ;   UART by naming its cell, never with STI or STA M+.)
        STA FCR         ; $83 is right here too: FIFOs on, and flow control at 8 characters
        LDA #4          ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        LDA #$03        ; 8 bits, no parity, and the speed switch off
        STA LCR
        LDA #$22        ; flow control on: the UART works RTS and minds CTS by itself. With 8
        STA MCR         ;   characters waiting it tells the terminal to stop
        INCLUDE ../../shared/clean.asm  ; a clean screen
        IF EDITOR
; Is this power-on, or a reset with a program in memory? At power-on RAM holds junk. After a
; reset it holds what this ROM left there: two bytes, its mark. KEEP = 0 if they are there.
; Junk gets that right one time in 65,536. The editor reads KEEP, and then looks at the program
; text as well (EDKEEP).
        LML #<MARK,#>MARK
        LDA M+
        XOR #'8'
        STA KEEP
        LML #<MARK+1,#>MARK
        LDA M+
        XOR #'S'
        ORS KEEP
        LML #<MARK,#>MARK
        STI #'8'
        STI #'S'
        ENDIF
        LML #<STUBS,#>STUBS ; ROM cannot be read as data, so the texts go into RAM here:
                        ;   four NULs that events and undefined words return to,
        STI #0
        STI #0
        STI #0
        STI #0
        STI #27         ;   clear the screen: ESC [ H ESC [ J
        STI #'['
        STI #'H'
        STI #27
        STI #'['
        STI #'J'
        STI #0
        STI #27         ;   clear to the end of the line: ESC [ K
        STI #'['
        STI #'K'
        STI #0
        STI #27         ;   show the cursor: ESC [ ? 2 5 h
        STI #'['
        STI #'?'
        STI #'2'
        STI #'5'
        STI #'h'
        STI #0
        STI #27         ;   hide the cursor: ESC [ ? 2 5 l
        STI #'['
        STI #'?'
        STI #'2'
        STI #'5'
        STI #'l'
        STI #0
        STI #27         ;   and the start of "move the cursor": ESC [
        STI #'['
        STI #0
        IF CHECKED      ;   the words of the error report, each with its NUL,
        TEXT "\r\nErr \0 @ \0\r\nD:\0 ...\0\r\nR:\0"
        ENDIF
        IF EDITOR       ;   and what the editor says
        TEXT "Too big\r\n\0"
        TEXT "1 Letters  2 Check  3 Find  4 Monitor\r\n\0"
        AT CARDTXT      ;   and about the card
M_NOT   = HERE
        TEXT "Not formatted\0"
M_NC    = HERE
        TEXT "No card\0"
M_OLD   = HERE
        TEXT "Old card\0"
M_FAIL  = HERE
        TEXT "Card failed\0"
M_NOF   = HERE
        TEXT "No file\0"
M_FULL  = HERE
        TEXT "Card full\0"
        ENDIF

;  How a program gets in: the loader, or the editor
; ============================================================
        IF EDITOR
; ---- The editor. A line that starts with a number changes the stored text: "12 text"
;      puts the text in as line 12, and "12" alone takes line 12 out. Any other line
;      runs at once. A control key ends a line as Enter does, and is a command:
;      Ctrl-G run, Ctrl-L list (from a line, if a number was typed), Ctrl-N new,
;      Ctrl-R read text until Ctrl-Z, Ctrl-W write the text out as it is,
;      a number and Ctrl-E edit that line, Ctrl-P the utilities (a number and Ctrl-P
;      runs one). Esc and Ctrl-C drop the line.
        LDM HELD        ; no key is held, and the data stack is empty
        STI #0
        LDM DSP
        STI #STACK
        LDM SDFLD       ; the card's folder is TXT for now: see START0
        STI #F_TXT
; Keep the program, or clear it? It is kept if this ROM's mark was still in RAM (KEEP,
; from POWERON) and if the text looks like text: every byte up to its NUL is below $80, and
; the NUL comes before the heap limit. The second test is for the other ROM bank, which
; may have left the mark alone and written over the program.
        LDA KEEP
        JNZ EDNEW
        LDM IPL
        STI #<PROG-1
        STI #>PROG-1
EDKEEP: NXA IPL
        JZ  START1      ; the NUL: it stays
        JN  EDNEW       ; a byte from $80 up
        LDA IPH
        XOR #>HEAPLIM
        JNZ EDKEEP
EDNEW:  LML #<PROG,#>PROG ; Ctrl-N, and power-on: no program. The words and the variables go
                        ;   too: a word would point into text that is not there
        STI #0
EDNEW2: LDM MODE        ; (a program from the card comes in here)
        STI #4
        JMP STARTU
; ---- The page that says how this works, if the card has its text and Esc is the first key: see start.asm. The program that was kept
;      is in RAM already, and nothing here touches it: the card's SDBUF is above it, but for a program that is too big for any
;      command of the card. Then there is no page. (Ctrl-N comes here too, and then start.asm sees that all this is over)
START1: LDA IPH         ; (IP is on the program's NUL)
        SUB #UTILTOP
        JC  START0
        LDM SDFLD
        STI #F_OWN
        JMP EDIT
F_OWN   = F_B8S
STAGAIN = EDIT          ; (there is no greeting but the ">")
STOVER  = EDIT
STN     = KEYC
STP     = KL            ; (two cells)
        MACRO STNAME
        LML #0,#>SDNAME
        TEXT "B8SCRIPT.TXT\0"
        STC SDNB,#0
        ENDM
        MACRO STSEND
        STA CH
        CALL EMIT
        ENDM
        MACRO STKEY
STKEY1: CALL WAIT1
        JZ  STKEY1
        ENDM
        MACRO STBACK    ; the editor reads this one first
        LDA STN
        STA HELD
        ENDM
; There is no ring of keys here to put a command in. But the UART can hear itself: with bit 4 of MCR on, what it sends comes back
; into its own receiver, and the terminal sees nothing of it. There the keys wait, as those do that are typed while the card works,
; and the editor finds them. 16 have room, so a line behind a ~ may be that long and no longer.
; One at a time, for the loop cannot stay on: the next character may be in the next sector, and the card's pins are in MCR too. (In the
; loop all of them are high, whatever MCR says: the card is let go, as it is anyway.)
        MACRO STTYPE
        STA CH
STTY1:  LDA LSR         ; nothing may be on its way out when the loop goes on or off: bit 6
        AND #$40
        JZ  STTY1
        LDA #$10        ; the loop, and no flow control: it would stop at 8 characters, and wait for itself
        STA MCR
        LDA CH
        STA RBR
STTY2:  LDA LSR
        AND #$40
        JZ  STTY2       ; (A = $40)
        STA N           ; it has gone out. A moment more, for the way in: N counts on from $40 to 0
STTY3:  INC N
        JNZ STTY3
        LDA #$22
        STA MCR
        ENDM
START0:
        INCLUDE ../../shared/start.asm
        JMP EDIT
EDBIG:  LDA #S_BIG      ; "Too big": a line too long to edit, or no room for a utility
        CALL PSEQ
EDDROP: POPT            ; a command with a number is over: the number comes off the stack
LOADER:
EDIT:   LDM MODE
        STI #1
        LDM CUR         ; the cursor is at the start, and Ctrl-E has brought no line in:
        STI #0          ;   CUR,
        STI #0          ;   ENL
        STI #0          ;   and ENH, which come after it
        LDM LEN
        STI #0
EDIT2:  LDM CH          ; (Ctrl-E comes in here, with its line in the line buffer)
        STI #'>'
        CALL EMIT
        LDM ALL         ; show what the line holds, by moving right as far as it goes
        STI #1
; Right arrow: the cursor moves on by printing the character it is on
EDRIGHT:
        LDA CUR
        SUB LEN
        JZ  EDK0        ; it is at the end
        LML CUR,#>LINEBUF
        LDA M+
        STA CH
        INC CUR
        CALL EMIT
        LDA ALL
        JNZ EDRIGHT
        JMP EDK
EDK0:   LDM ALL
        STI #0
EDK:    CALL WAIT1      ; wait for a key
        JZ  EDK
        STA CH
        SUB #32
        JC  EDCTL       ; a control key
        SUB #95
        JZ  EDBS        ; Delete does what Backspace does
        JNC EDK         ; a byte from $80 up is dropped
; A character goes in at the cursor. It takes the place of the one there, which moves up
; and takes the next one's place, and so on to the end. Each is printed as it is stored,
; and that redraws the line from the cursor on. N is the place, CH the character in hand.
        LDA LEN
        SUB #LINEMAX
        JNC EDK         ; the line is full: the key is dropped
        LDA CUR
        STA N
EDINS1: LML N,#>LINEBUF
        LDA M+
        STA D           ; D = the character that was there
        LDA CH
        LML N,#>LINEBUF
        STA M+
        CALL EMIT
        LDA D
        STA CH
        INC N
        LDA LEN         ; the last one stored goes just past the old end
        SUB N
        JNC EDINS1
        INC LEN
        INC CUR
; The terminal's cursor is now at place N. Backspaces bring it back to CUR.
EDBACK: LDA N
        SUB CUR
        JZ  EDK
        DEC N
        CALL EMIT/EMITBS,EDBACK
; Backspace: the character before the cursor comes out. The cursor moves left, and each
; character from there on is replaced by the one after it, and printed. A space is put
; after the end first, so that the last character on the screen is rubbed out.
EDBS:   LDA CUR
        JZ  EDK         ; nothing is before it
        SUB #1
        STA M+
        STA N
        CALL EMIT/EMITBS
        LML LEN,#>LINEBUF
        STI #' '
EDBS1:  LML N,#>LINEBUF
        INM
        LDA M+
        STA CH
        LML N,#>LINEBUF
        STA M+
        CALL EMIT
        INC N
        SUB LEN
        JNZ EDBS1
        DEC LEN
        JMP EDBACK
EDCTL:  ADD #24         ; (A is now the key - 8)
        JZ  EDBS
        SUB #19
        JNZ EDEND       ; any control key but Backspace and Esc ends the line
; Esc. Alone, it drops the line. But an arrow key sends Esc, [ and a letter, so wait up to
; 5 ms for a second key first.
        LDM D
        STI #5
EDESC1: CALL WAIT1
        JNZ EDESC2
        DEC D
        JNZ EDESC1
        JMP EDEND       ; no key: CH is still Esc, which is no command, so the line is dropped
EDESC2: SUB #'['
        JZ  EDESC3
        ADD #'['        ; some other key. The line is dropped, and the key is held: it is the
        STA HELD        ;   first key of the next line
        JMP EDEND
EDESC3: CALL WAIT1      ; an arrow key. Read on to its letter, past any numbers
        JZ  EDESC3
        SUB #$40
        JC  EDESC3
        SUB #3
        JZ  EDRIGHT     ; C: right
        SUB #1
        JNZ EDK         ; not D: a key the editor has no use for
        LDA CUR         ; D: left, with a backspace
        JZ  EDK
        SUB #1
        STA M+
        CALL EMIT/EMITBS,EDK
; ---- the line is ended: by Enter, or by a control key that is a command
EDEND:  LDA CH
        STA KEYC
        CALL CRLF
        LML LEN,#>LINEBUF ; a NUL ends what was typed
        STI #0
        LDA ENL
        OR  ENH
        JNZ EDPUT       ; it is a line that Ctrl-E brought in
        LML #0,#>LINEBUF
        LDA M+
        SUB #'0'
        SUB #10
        JNC EDCMD
        LDM N           ; it starts with a digit. N = where the number ends
        STI #0
EDSC:   INC N
        LML A,#>LINEBUF
        LDA M+
        SUB #'0'
        SUB #10
        JC  EDSC
        LDA N           ; The interpreter itself reads the number: a NUL goes over the
        LML A,#>LINEBUF ;   character after it, and the line is run. The NUL's handler
                        ;   sees that the editor is at work (MODE is 1), and comes
        STI #0          ;   back to EDNUM with the number in T.
        LDM RSP         ;   (The return stack may be as an error left it.)
        STI #0
GOLINE: LDM IPL
        STI #<LINEBUF-1
        STI #>LINEBUF-1
        JMP NEXT
EDNUM:  LDA KEYC        ; a number, and then:
        SUB #5
        JZ  EDED        ; Ctrl-E: edit that line
        SUB #7
        JZ  EDLS        ; Ctrl-L: list from that line
        SUB #1
        JZ  EDNTR       ; Enter
        SUB #3
        JNZ EDDROP      ; any other key: nothing happens
; ---- Ctrl-P with a number: run that utility. A utility is a B8Script program. Its text
;      is put just after the program's NUL and runs from there, with its own NUL and
;      then the heap after it, so the program itself is not touched.
        LDA TL          ; KEYC = which one: T is wanted for other things
        STA KEYC
        CALL PEND       ; find the program's NUL, and see that there is room after it
        LDA IPL         ; U = the NUL's address. The run will start from there: IP is kept
        STA UL          ;   as one before the next character.
        ADD #1          ; T = U + 1: where the utility's text will go.
        STA TL          ; X = T + 256: where it is stored first, packed
        STA XL
        LDA IPH
        STA UH
        ADC #0
        STA TH
        ADD #1
        STA XH
; The text is stored by a row of instructions that PACK makes from the utility's file,
; utilities/NAME.B8S. To take fewer of them, the commonest pairs of characters in the
; four files are one byte each, from $80 up: tools/asm.py chooses them. So the packed text
; is stored 256 bytes above the place where the utility will be, and then unpacked into
; that place. The pairs go in the last page of RAM, which is above the heap's limit.
        LML #<PAIRS,#>PAIRS ; the second character of each pair, from PAIRS up,
        PAIRS 2
        STI #0          ;   (a 0 after them makes the row one block: nothing else lives in this page)
        LML #<PAIRS+128 ;   and the first character, 128 above it
        PAIRS 1
        STI #0
        LDA XH          ; MAR = X. It goes by way of page 4, as a store through a pointer
        LML XL,#4       ;   does (see H_STORE), so that A is free for the number
        STA M+
        LDA KEYC
        LML XL,#4
        LMH M+
        SUB #1
        JZ  UTIL1
        SUB #1
        JZ  UTIL2
        SUB #1
        JZ  UTIL3
        SUB #1
        JNZ EDDROP      ; there is no such utility
        PACK utilities/MONITOR.B8S
        STI #0          ; a NUL ends it, and ends the block
        JMP UNPACK
UTIL1:  PACK utilities/LETTERS.B8S
        STI #0          ; a NUL ends it, and ends the block
        JMP UNPACK
UTIL2:  PACK utilities/CHECK.B8S
        STI #0          ; a NUL ends it, and ends the block
        JMP UNPACK
UTIL3:  PACK utilities/FIND.B8S
        STI #0          ; a NUL ends it, and ends the block
; Unpack it: from X to T, a byte at a time. A plain character is stored as it is. A byte
; from $80 up is a pair: its first character is in the pairs' page at the byte's own
; number, and its second 128 below that. The packed text stays ahead of the unpacked:
; it starts 256 bytes ahead, and loses one byte of that for each pair. No utility has
; as many as 256 pairs.
UNPACK: CALL GETX       ; (it leaves the byte in CH as well)
        JNN UNPACK1
        LML A,#>PAIRS
        LDA M+
        STA D
        CALL STINC
        LDA CH
        AND #$7F
        LML A,#>PAIRS
        LDA M+
UNPACK1:
        STA D
        CALL STINC
        LDA D
        JNZ UNPACK      ; the NUL is stored too, and ends it
        LDM MODE        ; It runs as a program does, from a clean start: MODE 3 makes the
        STI #3          ;   start-up look for the heap after the utility, and run from U
        JMP STARTU
EDNTR:  LDA N           ; a number and Enter. The number alone takes that line out
        SUB LEN
        JZ  EDDEL
        LDA N           ; K = one before the text. (The character after the number
        STA KL          ;   separates the two, and is not stored.)
        LDM KH
        STI #>LINEBUF
EDINS:  CALL FINDL      ; A line goes in, at line T. The text from there on is copied out
        LDM TL          ;   of the way, to $8000 (so a program can be 30K long),
        STI #0
        STI #$80
        CALL COPYZ
        LML LEN,#>LINEBUF ; then the line, with its CR LF and a NUL, is copied in,
        STI #13
        STI #10
        STI #0
        LDA KL
        STA IPL
        LDA KH
        STA IPH
        LDA XL
        STA TL
        LDA XH
        STA TH
        CALL COPYZ
        LDA #-1         ; and the rest is copied back after it, over that NUL
        ADDS TL
        LDA #-1
        ADCS TH
        LDM IPL
        STI #$FF
        STI #$7F
        CALL COPYZ,EDDROP
EDPUT:  LDA KEYC        ; The line that Ctrl-E brought in is ended. Its number is still on
        SUB #13         ;   the stack. Any key but Enter leaves the stored line as it was.
        JNZ EDDROP
        LDM KL          ; Enter: the stored line comes out (EDDEL), and then the whole of
        STI #<LINEBUF-1 ;   the line buffer goes in at the same number (EDINS, with K one
        STI #>LINEBUF-1 ;   before its first byte)
EDDEL:  CALL FINDL      ; Line T comes out: what follows it is copied down over it
        LDA XL
        STA TL
        LDA XH
        STA TH
EDDEL1: NXA IPL         ; find its end
        JZ  EDDEL2
        SUB #10
        JNZ EDDEL1
        CALL COPYZ,EDDEL3
EDDEL2: LDM D           ; it was the last line, and had no LF: the text ends where it began
        STI #0
        CALL STOREB
EDDEL3: LDA ENL         ; Was that for Ctrl-E? Then T is the line's number again,
        STA TL
        LDA ENH
        STA TH
        OR  ENL
        JNZ EDINS       ;   and the new text goes in
        JMP EDDROP      ; (if not, T is 0 here, and is dropped all the same)
; ---- Ctrl-E: line T goes into the line buffer, to be changed there
EDED:   CALL FINDL
        LDA TL          ; EN = its number: this is how EDEND knows
        STA ENL
        LDA TH
        STA ENH
        LDM LEN
        STI #0
        LDM CUR
        STI #0
EDED1:  NXA IPL         ; copy it, up to its CR or LF, or the NUL after the last line
        JZ  EDED2
        STA CH
        SUB #10
        JZ  EDIT2
        SUB #3
        JZ  EDIT2
        LDA LEN
        SUB #LINEMAX
        JNC EDBIG       ; it is too long for the line buffer: say so, and change nothing
        LDA CH
        LML LEN,#>LINEBUF
        STA M+
        INC LEN
        JMP EDED1
EDED2:  LDA LEN         ; the text ended. If nothing came before that, there is no such line
        JZ  EDDROP
        JMP EDIT2       ; show it, and go on as if it had just been typed
EDCMD:  LDA KEYC        ; a line with no number: what ended it?
        SUB #4
        JZ  EDDIR       ; Ctrl-D
        SUB #3
        JZ  START       ; Ctrl-G
        SUB #4
        JZ  EDKILL      ; Ctrl-K
        SUB #1
        JZ  EDLIST      ; Ctrl-L
        SUB #1
        JZ  EDLINE      ; Enter
        SUB #1
        JZ  EDNEW       ; Ctrl-N
        SUB #1
        JZ  EDLOAD      ; Ctrl-O
        SUB #1
        JZ  EDMENU      ; Ctrl-P
        SUB #2
        JZ  EDRD        ; Ctrl-R
        SUB #1
        JZ  EDSAVE      ; Ctrl-S
        SUB #4
        JNZ EDIT        ; Esc, Ctrl-C and any other: the line is dropped
        LDM IPL         ; Ctrl-W: the text goes out as it is, with nothing added, for the
        STI #<PROG-1    ;   terminal to capture. Ctrl-R reads it back unchanged
        STI #>PROG-1
EDWR1:  NXA IPL
        JZ  EDIT
        STA CH
        CALL EMIT
        CALL KEY        ; Ctrl-C stops it. Any other key is held, as the break check holds
        JZ  EDWR1       ;   one: it is the first key of the next line
        STA HELD
        SUB #3
        JNZ EDWR1
        LDM HELD        ; (Ctrl-C itself is not kept)
        STI #0
        CALL CRLF,EDIT  ; the prompt starts a new line: the text was cut short
        LOOSE
EDMENU: LDA #S_MENU     ; Ctrl-P alone: the utilities and their numbers
        CALL PSEQ,EDIT
; ---- Ctrl-R: text comes in until Ctrl-Z, and replaces the program. T points at where
;      the next byte goes. Terminals differ in what they send at the end of a line: CR,
;      LF, or both. All three are stored as CR LF, which is what the editor's lines end
;      with. A CR is stored with a LF after it. A LF that comes straight after a CR is
;      that CR's own, and is dropped. Any other LF is stored as a CR is. KEYC is the
;      key before this one: it starts as Ctrl-R itself.
;      The text is not shown as it comes. The line runs at one speed both ways, so showing
;      two characters where one came in falls behind, and characters are lost.
EDRD:   LDM TL
        STI #<PROG
        STI #>PROG
EDRD1:  CALL KEY
        JZ  EDRD1
        STA CH
        SUB #26
        JZ  EDRD4       ; Ctrl-Z
        ADD #16
        JNZ EDRD2       ; not a LF
        LDA KEYC        ; a LF: what came before it?
        LDM KEYC        ; (KEYC = LF. Neither of these two changes A)
        STI #10
        SUB #13
        JZ  EDRD1       ; a CR did: drop the LF
        LDM CH          ; make it a CR, which gets its LF below
        STI #13
        JMP EDRD3
EDRD2:  LDA CH
        STA KEYC
EDRD3:  LDA CH          ; store the character
        STA D
        CALL STINC
        LDA CH
        SUB #13
        JNZ EDRD1
        LDM CH          ; it was a CR: now its LF, the same way
        STI #10
        JMP EDRD3
EDRD4:  LDM D           ; a NUL after the text
        STI #0
        CALL STINC,EDIT
        LOOSE
EDLINE: LDM MODE        ; run the line: a start-up, but words, variables and the data
        STI #2          ;   stack are kept
        JMP START2
EDLIST: CALL PUSH       ; list from line 1
        LDM TL
        STI #1
        STI #0
EDLS:   CALL FINDL      ; T counts the lines
LIST1:  NXA IPL         ; is there another line?
        JZ  EDDROP
        STA KL
        LDA TL
        STA WL
        LDA TH
        STA WH
        CALL PNUM/PN1   ; its number, a space,
        LDM CH
        STI #' '
        CALL EMIT
        LDA KL
LIST2:  STA CH          ; and its characters, up to the LF
        CALL EMIT
        LDA CH
        SUB #10
        JZ  LIST3
        NXA IPL
        JNZ LIST2
        JMP EDDROP
LIST3:  INC TL
        JNZ LIST5
        INC TH
LIST5:  CALL KEY        ; a key holds the listing until the next key, and Ctrl-C ends it
        JZ  LIST1
        SUB #3
        JZ  EDDROP
LIST4:  CALL KEY
        JZ  LIST4
        SUB #3
        JNZ LIST1
        JMP EDDROP
; ---- find line T, counting from 1. IP is left one before it, so that NXA IPL reads its
;      first character, and X is its address. Past the last line, it is the NUL
FINDL:  LDA TL
        STA WL
        LDA TH
        STA WH
        LDM IPL
        STI #<PROG-1
        STI #>PROG-1
FINDL1: LDA #-1         ; W lines to go
        ADDS WL
        LDA #-1
        ADCS WH
        OR  WL
        JZ  FINDL4
FINDL2: NXA IPL         ; pass over a line
        JZ  FINDL3
        SUB #10
        JNZ FINDL2
        JMP FINDL1
FINDL3: LDA #-1         ; the text ended: back, so that the NUL is read again
        ADDS IPL
        LDA #-1
        ADCS IPH
FINDL4: LDA IPL
        ADD #1
        STA XL
        LDA IPH
        ADC #0
        STA XH
        RET FINDL
; ---- copy from the character after IP to where T points, up to a NUL and with it
COPYZ:  NXA IPL
        STA D
        CALL STINC
        LDA D
        JNZ COPYZ
        RET COPYZ

; ============================================================
;  The card. A name is typed, and then a key: Ctrl-S saves the program under that name,
;  Ctrl-O loads it and Ctrl-K takes it off the card. Ctrl-D lists the card's files.
;  sd.asm has the card itself, and docs/sd-card.md says how files lie on it.
;
;  A file is the program's text as it is in RAM, with its NUL. So a sector is read
;  straight to its place in the text, and written straight from it.
; ============================================================
        MACRO SDGET     ; what the card's routines ask of this ROM: the next byte to write
        CALL GETX,\1    ;   is the one at X,
        ENDM
        MACRO SDPUT     ;   a byte that was read goes where T points (SDT is D),
        CALL STINC
        ENDM
        MACRO SDSTEP    ;   (both of those move on by themselves,)
        ENDM
        MACRO SDPTR     ;   X and T are aimed by whoever asks for a sector,
        ENDM
        MACRO SDDPTR    ;   and for a sector of the directory they are aimed at SDBUF
        LDM TL
        STI #<SDBUF
        STI #>SDBUF
        LDM XL
        STI #<SDBUF
        STI #>SDBUF
        ENDM
        INCLUDE ../../shared/folders.asm
        MACRO SDFOLDER          ; (folder 0, but at the start it is TXT: see start.asm)
        LDA SDFLD
        STA C2
        ENDM
        INCLUDE ../../shared/sd.asm

; ---- Ctrl-D: the names of the files in B8Script's folder, five on a line
EDDIR:  CALL CARD
        LDM N           ; how far the line is full
        STI #0
EDDIR1: LML DOFF,#>SDBUF
        LDA M+
        JZ  EDDIR2      ; an entry that starts with a 0 is free
        LDA DOFF        ; its name is the text at the entry's start
        STA XL
        LDM XH
        STI #>SDBUF
EDDIR3: CALL GETX
        JZ  EDDIR4
        INC N
        CALL EMIT,EDDIR3
EDDIR4: LDA N           ; was that the fifth of the line, which starts at column 64?
        SUB #64
        JNC EDDIR6
EDDIR5: LDM CH          ; no: spaces, until the column is a multiple of 16
        STI #' '
        CALL EMIT
        INC N
        AND #15
        JNZ EDDIR5
        JMP EDDIR2
EDDIR6: CALL CRLF
        LDM N
        STI #0
EDDIR2: CALL SDNXT
        JNZ EDDIR1
        LDA N           ; the last line is not full: end it
        JZ  EDDROP
        CALL CRLF,EDDROP
; ---- Ctrl-K: the entry's first byte becomes 0, and the entry is free
EDKILL: CALL FNAME
        JNZ EDNOF
        LML DOFF,#>SDBUF
        STI #0
        LDA #7
        CALL SDDIO,EDDROP
; ---- Ctrl-O: the file's sectors are read to where the program's text is. The entry's
;      15th byte is the high half of the file's length, and half of that, rounded down,
;      is the number of its last sector: the one that holds the NUL
EDLOAD: CALL FNAME
        JNZ EDNOF
        LDA DOFF
        ADD #14
        LML A,#>SDBUF
        LDA M+
        SHR A           ; (the carry is 0: nothing went past 255)
        STA N
        SUB #121
        JNC EDBIG       ; more than 121 sectors would not fit
        LDA SLOT        ; a file's sector: the entry's number, and then which of its own
        STA C3
        LDM C4
        STI #0
EDLD1:  LDA C4          ; sector n goes 512 n bytes into the text
        ADD A
        ADD #>PROG
        STA TH
        LDM TL
        STI #0
        LDA #0
        CALL SDIO
        INC C4
        SUB N
        JCZ EDLD1       ; up to and with sector N
        JMP EDNEW2      ; the words and variables go, as they do with Ctrl-N
; ---- Ctrl-S: the program goes to the file of that name, or to the first entry that is
;      free. Then its length and its name are put in the entry
EDSAVE: CALL FNAME
        JZ  EDSV1
        CALL SDMNT/SDDIR
        LDM SDNB
        STI #12
        CALL SDFND
        JNZ EDFULL
EDSV1:  LDA SLOT
        STA C3
        LDM C4
        STI #0
EDSV2:  LDA C4
        ADD A
        ADD #>PROG
        STA XH
        LDM XL
        STI #0
        LDA #7
        CALL SDIO
        INC C4
        ADD A           ; another, while it starts at or before the NUL, which PEND left IP on
        ADD #>PROG
        SUB IPH
        JCZ EDSV2
        CALL SDDIO/SDDRD        ; the entry's sector again: looking for it may have left another
        LDA DOFF        ; T = the entry's 14th byte: the length, low half first
        ADD #13
        STA TL
        LDM TH
        STI #>SDBUF
        LDA IPL
        STA D
        CALL STINC
        LDA IPH
        SUB #>PROG
        STA D
        CALL STINC
        LDM D           ; the length's third byte is 0. (Only a story of Zork's is longer.) T must
        STI #0          ;   not move on past it: in a sector's last entry it is at byte 255 of the
        CALL STOREB     ;   page, TH would go up, and the name below would miss its entry
        LDA DOFF        ; and the name at its start, with its NUL
        STA TL
        LDM IPL
        STI #<LINEBUF-1
        STI #>LINEBUF-1
        CALL COPYZ
        LDA #7
        CALL SDDIO,EDDROP
; ---- The line that was typed is a file's name. One with no dot gets .B8S, and it is cut
;      to 12 characters. Then the card is started and the file looked for: A = 0 if it is there
FNAME:  LDA LEN
        JZ  EDIT        ; no name: nothing is done
        LML #12,#>LINEBUF
        STI #0
        LDM IPL
        STI #<LINEBUF-1
        STI #>LINEBUF-1
FNAME1: NXA IPL
        JZ  FNAME2
        XOR #'.'
        JNZ FNAME1
        JMP FNAME3
FNAME2: LML IPL,#>LINEBUF ; (IP is on the name's NUL)
        TEXT ".B8S\0"
        LML #12,#>LINEBUF
        STI #0
FNAME3: CALL CARD
        LDM SDNB
        STI #0
        CALL SDFND
        RET FNAME
; ---- Every command for the card starts here. T is kept on the stack: the card's routines
;      use it, and every way out of them drops it again (EDDROP)
        LOOSE
CARD:   CALL PUSH
        CALL PEND
        CALL SDMNT
        RET CARD
; ---- what the card's routines find wrong. Each is said, and the editor is back
        LOOSE
SDNC:   LDA #<M_NC
        JMP EDMSG
        LOOSE
SDOLD:  LDA #<M_OLD
        JMP EDMSG
        LOOSE
SDFAIL: LDA #<M_FAIL
        JMP EDMSG
        LOOSE
EDNOF:  LDA #<M_NOF
        JMP EDMSG
        LOOSE
SDNOT:  LDA #<M_NOT     ; the card is not ours: its first two bytes are not our mark. It is not
        JMP EDMSG       ;   written to, and nothing here can format it (see docs/sd-card.md)
        LOOSE
EDFULL: LDA #<M_FULL
EDMSG:  STA XL
        LDA SDFLD       ; at the start the card is only looked for: nobody has asked, so there is nothing to say (see start.asm)
        XOR #F_TXT
        JZ  STNONE
        LDA XL
        CALL PTEXT
        CALL CRLF,EDDROP
; ---- send the card's text that starts at A. PTEXT/PTEXT1: the text that X points at
        LOOSE
PTEXT:  STA XL
        LDM XH
        STI #>CARDTXT
PTEXT1: CALL GETX       ; (it leaves the character in CH, where EMIT wants it)
        JZ  PTEXT2
        CALL EMIT,PTEXT1
PTEXT2: RET PTEXT
; ---- Find the program's NUL: IP is left on it. Is there room after it? A utility needs
;      the NUL to be below page UTILTOP. That leaves 1,280 bytes below the heap's limit, and
;      Letters, which wants the most, takes 351 of text and 768 of heap. The card's SDBUF is
;      in those 1,280 too.
PEND:   LDM IPL
        STI #<PROG-1
        STI #>PROG-1
PEND1:  NXA IPL
        JNZ PEND1
        LDA IPH
        SUB #UTILTOP
        JNC EDBIG
        RET PEND

; ---- run the program
START:  LDM MODE
        STI #0
STARTU:                 ; (a utility starts here, and the letters are cleared from here)
        ELSE
; ---- The loader. It takes text from the UART and puts it in RAM from PROG up, showing
;      each character as it comes, until Ctrl-Z. Then the program runs, and when it is
;      over the loader is back for the next one.
LOADER: LDM CH
        STI #'>'        ; ready
        CALL EMIT
        LDM TL          ; T is free between runs: it points at where the next byte goes
        STI #<PROG
        STI #>PROG
LOAD1:  CALL KEY
        JZ  LOAD1
        STA D
        STA CH
        SUB #26         ; Ctrl-Z ends the text
        JZ  LOAD2
        CALL STINC
        CALL EMIT,LOAD1
LOAD2:  LDM D           ; a NUL after the text
        STI #0
        CALL STOREB
START:
        ENDIF

; ---- start a run: the program text is in RAM at PROG, ending in a NUL ----
        IF CHECKED
        LML #'A'*2,#>LET ; every word starts as "undefined": its cell holds the place of
                        ;   the fourth NUL, where the ending code will find it
        LDA #26
UNDEF:  STI #<STUBS+2
        STI #>STUBS+2
        SUB #1
        JNZ UNDEF
        ELSE
        IF EDITOR
        LML #'A'*2,#>LET ; With the editor, an unchecked build does the same. There the run
                        ;   just ends at that NUL. It is done so that no word still points
        LDA #26         ;   into a utility that is gone
UNDEF:  STI #<STUBS+2
        STI #>STUBS+2
        SUB #1
        JNZ UNDEF
        ENDIF
        ENDIF
        LML #'a'*2,#>LET ; the variables a to z start at 0. The spec does not ask an unchecked
                        ;   build for this, but RAM wakes up full of junk, and a program
        LDA #52         ;   that reads a variable before storing in it would differ each time
ZERO:   STI #0
        SUB #1
        JNZ ZERO
        LDM DSP         ; the data stack is empty
        STI #STACK
        IF EDITOR
        LDA MODE
        SUB #3
        JZ  SCAN        ; a utility: IP is on the program's NUL still, and the search for
        SUB #1          ;   a NUL goes on from there, to the utility's own
        JZ  START0      ; clearing the letters was all there was to do
        ENDIF
START2: LDM IPL         ; (a line typed to the editor starts here: it keeps all of those)
        STI #<PROG-1
        STI #>PROG-1
SCAN:   NXA IPL         ; find the NUL: the heap starts just after it
        JNZ SCAN
        LDA IPL
        ADD #1
        STA HPL
        LDA IPH
        ADC #0
        STA HPH
        LML HPL         ; the two system cells go at the heap's top, which does not move:
        LMH A
        STI #<HEAPLIM   ;   the heap limit,
        STI #>HEAPLIM
        STI #<VFLAGS    ;   and the version and flags
        STI #>VFLAGS
        IF CHECKED
        LDA HPL         ; the heap may not be let go below this
        STA PEL
        LDA HPH
        STA PEH
        ENDIF
        LDM EV0         ; no event is set
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        STI #0
        LML #0,#5       ; the skip cache is empty: no skip starts at address 0
        LDA #0
CLEAR:  STI #0
        SUB #1
        JNZ CLEAR
        LDM RSP         ; the return stack is empty
        STI #0
        LDM BK
        STI #0
        LDM HELD        ; no key is held
        STI #0
        IF EDITOR
        LDA MODE
        JZ  RUNPROG
        SUB #2
        JZ  GOLINE      ; a typed line runs from the line buffer,
        LDA UL          ;   and a utility from just after the program's NUL
        STA IPL
        LDA UH
        STA IPH
        JMP NEXT
RUNPROG:
        ENDIF
        LDM IPL
        STI #<PROG-1
        STI #>PROG-1
        JMP NEXT

